#!/usr/bin/env python3
"""Noth OS — Fichiers

Gestionnaire de fichiers de Noth OS (maquette « Fichiers ») : en-tête FICHIERS, recherche, favoris,
espace disque, tuiles à icônes en points. Interface en QML (Main.qml), logique ici en Python.

Usage : noth-files [dossier]
"""
import configparser
import locale
import os
import shutil
import stat
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET
import zipfile
from urllib.parse import unquote, urlparse

from PySide6.QtCore import (QAbstractListModel, QByteArray, QFileSystemWatcher, QModelIndex, QObject, Property,
                            QStandardPaths, Qt, QTimer, QUrl, Signal, Slot)
from PySide6.QtGui import QDesktopServices, QFontDatabase, QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine

HERE = os.path.dirname(os.path.abspath(__file__))
HOME = os.path.expanduser("~")

try:
    locale.setlocale(locale.LC_COLLATE, "")
except locale.Error:
    pass

# --- Types de fichiers (choix de l'icône en points) ------------------------------
EXT_KIND = {}
for kind, exts in {
    "image": "png jpg jpeg gif webp bmp svg tif tiff heic avif ico raw cr2 nef",
    "audio": "mp3 flac ogg opus wav m4a aac wma",
    "video": "mp4 mkv webm avi mov wmv m4v flv",
    "archive": "zip tar gz tgz bz2 xz zst 7z rar iso rpm deb",
    "doc": "txt md pdf doc docx odt rtf xls xlsx ods ppt pptx odp csv json xml html htm py js qml sh c cpp h",
}.items():
    for e in exts.split():
        EXT_KIND[e] = kind


def kind_of(path, is_dir):
    if is_dir:
        return "folder"
    ext = os.path.splitext(path)[1].lower().lstrip(".")
    return EXT_KIND.get(ext, "doc")


def human_size(n):
    for unit in ("octets", "Ko", "Mo", "Go", "To"):
        if n < 1024 or unit == "To":
            if unit == "octets":
                return f"{n} octet" + ("s" if n > 1 else "")
            return f"{n:.1f} {unit}".replace(".", ",").replace(",0 ", " ")
        n /= 1024
    return ""


def name_key(entry):
    return locale.strxfrm(entry["name"].casefold())


SORTS = {
    "name": lambda e: (not e["isDir"], name_key(e)),
    "date": lambda e: (not e["isDir"], -e.get("mtime", 0), name_key(e)),
    "type": lambda e: (not e["isDir"], e["kind"], os.path.splitext(e["name"])[1].lower(), name_key(e)),
    "size": lambda e: (not e["isDir"], -e.get("size", 0), name_key(e)),
}

ARCHIVE_EXTS = (".zip", ".tar", ".tar.gz", ".tgz", ".tar.bz2", ".tbz2", ".tar.xz", ".txz")

# Modèles de « Nouveau » intégrés : (libellé, nom du fichier, contenu, exécutable)
NEW_FILES = {
    "text": ("Document texte", "Nouveau document texte.txt", "", False),
    "markdown": ("Document Markdown", "Nouveau document.md", "# Titre\n\n", False),
    "script": ("Script shell", "Nouveau script.sh", "#!/usr/bin/env bash\n\n", True),
}


def xdg_user_dir(key, default):
    """Lit ~/.config/user-dirs.dirs (ex. TEMPLATES → ~/Modèles)."""
    conf = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.join(HOME, ".config"), "user-dirs.dirs")
    try:
        with open(conf, encoding="utf-8") as f:
            for line in f:
                if line.startswith(f"XDG_{key}_DIR="):
                    return os.path.expandvars(line.split("=", 1)[1].strip().strip('"'))
    except OSError:
        pass
    return os.path.join(HOME, default)


def desktop_file(app_id):
    """Chemin d'une entrée .desktop d'après son identifiant."""
    dirs = [os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local", "share")]
    dirs += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    for d in dirs:
        p = os.path.join(d, "applications", app_id)
        if os.path.isfile(p):
            return p
    return ""


def desktop_name(path):
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        cp.read(path, encoding="utf-8")
        entry = cp["Desktop Entry"]
    except (configparser.Error, KeyError, UnicodeDecodeError):
        return ""
    if entry.get("NoDisplay", "false").lower() == "true" or entry.get("Hidden", "false").lower() == "true":
        return ""
    return entry.get("Name[fr]") or entry.get("Name[fr_FR]") or entry.get("Name", "")


def mime_of(path):
    try:
        out = subprocess.run(["xdg-mime", "query", "filetype", path], capture_output=True, text=True, timeout=5).stdout.strip()
        if out:
            return out
    except (OSError, subprocess.SubprocessError):
        pass
    import mimetypes
    return mimetypes.guess_type(path)[0] or "application/octet-stream"


def is_archive(path):
    low = path.lower()
    return os.path.isfile(path) and low.endswith(ARCHIVE_EXTS)


def archive_stem(name):
    low = name.lower()
    for ext in sorted(ARCHIVE_EXTS, key=len, reverse=True):
        if low.endswith(ext):
            return name[: -len(ext)]
    return name


def copy_name(folder, name, is_dir):
    """« nom - Copie.ext », comme Windows, sans écraser l'existant."""
    stem, ext = (name, "") if is_dir else os.path.splitext(name)
    candidate = os.path.join(folder, f"{stem} - Copie{ext}")
    i = 2
    while os.path.lexists(candidate):
        candidate = os.path.join(folder, f"{stem} - Copie ({i}){ext}")
        i += 1
    return candidate


def unique_name(folder, base):
    candidate = os.path.join(folder, base)
    if not os.path.exists(candidate):
        return candidate
    stem, ext = os.path.splitext(base)
    if os.path.isdir(candidate):
        stem, ext = base, ""
    i = 2
    while True:
        candidate = os.path.join(folder, f"{stem} ({i}){ext}")
        if not os.path.exists(candidate):
            return candidate
        i += 1


# --- Modèle des éléments affichés ------------------------------------------------
class ItemsModel(QAbstractListModel):
    ROLES = ["name", "path", "isDir", "kind", "hidden", "size"]

    def __init__(self):
        super().__init__()
        self._items = []

    def roleNames(self):
        return {Qt.UserRole + i: QByteArray(r.encode()) for i, r in enumerate(self.ROLES)}

    def rowCount(self, parent=QModelIndex()):
        return 0 if parent.isValid() else len(self._items)

    def data(self, index, role=Qt.DisplayRole):
        if not index.isValid() or not 0 <= index.row() < len(self._items):
            return None
        key = self.ROLES[role - Qt.UserRole] if role >= Qt.UserRole else "name"
        return self._items[index.row()].get(key)

    def set_items(self, items):
        self.beginResetModel()
        self._items = items
        self.endResetModel()

    def items(self):
        return self._items


# --- Logique ----------------------------------------------------------------------
class Files(QObject):
    changed = Signal()
    busyChanged = Signal()
    message = Signal(str)
    renameRequested = Signal(str)

    def __init__(self, start):
        super().__init__()
        self._model = ItemsModel()
        self._path = ""
        self._recent = False
        self._filter = ""
        self._show_hidden = False
        self._back = []
        self._forward = []
        self._clipboard = []
        self._clip_cut = False
        self._busy = False
        self._sort = "name"
        self._all = []
        self._watcher = QFileSystemWatcher()
        self._watcher.directoryChanged.connect(lambda _p: self._reload_soon.start())
        self._reload_soon = QTimer(singleShot=True, interval=250)
        self._reload_soon.timeout.connect(self.reload)
        self._places = self._make_places()
        self._navigate(start, remember=False)

    # Favoris : Récents puis les dossiers personnels (noms donnés par le système, en français sur Fedora)
    def _make_places(self):
        places = [{"name": "Récents", "path": "recent:"}]
        for loc, fallback in ((QStandardPaths.DocumentsLocation, "Documents"),
                              (QStandardPaths.PicturesLocation, "Images"),
                              (QStandardPaths.MusicLocation, "Musique"),
                              (QStandardPaths.DownloadLocation, "Téléchargements")):
            p = QStandardPaths.writableLocation(loc)
            if p and p != HOME:
                places.append({"name": fallback, "path": p})
        places.append({"name": "Dossier perso", "path": HOME})
        return places

    # --- Propriétés lues par l'interface
    @Property(QObject, constant=True)
    def model(self):
        return self._model

    @Property("QVariantList", constant=True)
    def places(self):
        return self._places

    @Property(str, notify=changed)
    def path(self):
        return "recent:" if self._recent else self._path

    @Property(str, notify=changed)
    def title(self):
        if self._recent:
            return "Récents"
        if self._path == HOME:
            return "Dossier perso"
        return os.path.basename(self._path.rstrip("/")) or "/"

    @Property(str, notify=changed)
    def location(self):
        if self._recent:
            return "Fichiers ouverts récemment"
        p = self._path
        return "~" + p[len(HOME):] if p == HOME or p.startswith(HOME + "/") else p

    @Property(int, notify=changed)
    def count(self):
        return self._model.rowCount()

    @Property(bool, notify=changed)
    def canGoBack(self):
        return bool(self._back)

    @Property(bool, notify=changed)
    def canGoForward(self):
        return bool(self._forward)

    @Property(bool, notify=changed)
    def canPaste(self):
        return bool(self._clipboard) and not self._recent

    @Property(bool, notify=changed)
    def showHidden(self):
        return self._show_hidden

    @Property(bool, notify=busyChanged)
    def busy(self):
        return self._busy

    @Property(str, notify=changed)
    def sortMode(self):
        return self._sort

    @Slot(str)
    def sortBy(self, mode):
        if mode in SORTS:
            self._sort = mode
            self.reload()

    # Modèles de l'utilisateur (~/Modèles) proposés dans « Nouveau »
    @Slot(result="QVariantList")
    def templates(self):
        folder = xdg_user_dir("TEMPLATES", "Modèles")
        out = []
        try:
            for e in sorted(os.scandir(folder), key=lambda e: e.name.casefold()):
                if e.is_file() and not e.name.startswith("."):
                    out.append({"label": os.path.splitext(e.name)[0], "path": e.path})
        except OSError:
            pass
        return out

    @Slot(str, result=bool)
    def isArchive(self, path):
        return is_archive(path)

    @Slot(str, result=bool)
    def isDir(self, path):
        return os.path.isdir(path)

    @Property(str, notify=changed)
    def storageText(self):
        try:
            u = shutil.disk_usage(HOME)
        except OSError:
            return ""
        return f"{round(u.used / 1e9)} Go sur {round(u.total / 1e9)} Go"

    @Property(float, notify=changed)
    def storageRatio(self):
        try:
            u = shutil.disk_usage(HOME)
            return u.used / u.total if u.total else 0.0
        except OSError:
            return 0.0

    # --- Navigation
    def _navigate(self, path, remember=True):
        recent = path == "recent:"
        if not recent:
            path = os.path.abspath(os.path.expanduser(path))
            if not os.path.isdir(path):
                self.message.emit("Ce dossier n'existe pas")
                return
            if not os.access(path, os.R_OK | os.X_OK):
                self.message.emit("Accès refusé à ce dossier")
                return
        if remember and (self.path != (path if not recent else "recent:")):
            self._back.append(self.path)
            self._forward.clear()
        self._recent = recent
        if not recent:
            self._path = path
        self._filter = ""
        dirs = self._watcher.directories()
        if dirs:
            self._watcher.removePaths(dirs)
        if not recent:
            self._watcher.addPath(path)
        self.reload()

    @Slot(str)
    def go(self, path):
        self._navigate(path)

    @Slot()
    def goBack(self):
        if self._back:
            self._forward.append(self.path)
            self._navigate(self._back.pop(), remember=False)

    @Slot()
    def goForward(self):
        if self._forward:
            self._back.append(self.path)
            self._navigate(self._forward.pop(), remember=False)

    @Slot()
    def goUp(self):
        if self._recent:
            return
        parent = os.path.dirname(self._path.rstrip("/")) or "/"
        if parent != self._path:
            self._navigate(parent)

    @Slot()
    def reload(self):
        self._all = self._list_recent() if self._recent else self._list_dir(self._path)
        self._apply_filter()

    def _list_dir(self, path):
        items = []
        try:
            with os.scandir(path) as it:
                for e in it:
                    try:
                        is_dir = e.is_dir()
                        st = e.stat()
                        size, mtime = (0 if is_dir else st.st_size), st.st_mtime
                    except OSError:
                        is_dir, size, mtime = False, 0, 0
                    items.append({"name": e.name, "path": e.path, "isDir": is_dir, "kind": kind_of(e.name, is_dir),
                                  "hidden": e.name.startswith("."), "size": size, "mtime": mtime})
        except OSError as err:
            self.message.emit(f"Lecture impossible : {err.strerror}")
        items.sort(key=SORTS.get(self._sort, SORTS["name"]))
        return items

    def _list_recent(self):
        """Fichiers récents d'après ~/.local/share/recently-used.xbel (écrit par KDE et les autres applis)."""
        xbel = os.path.join(QStandardPaths.writableLocation(QStandardPaths.GenericDataLocation), "recently-used.xbel")
        found = []
        try:
            root = ET.parse(xbel).getroot()
        except (OSError, ET.ParseError):
            return []
        for b in root.iter("bookmark"):
            url = urlparse(b.get("href", ""))
            if url.scheme != "file":
                continue
            p = unquote(url.path)
            if os.path.exists(p):
                found.append((b.get("visited") or b.get("modified") or "", p))
        found.sort(reverse=True)
        items, seen = [], set()
        for _when, p in found:
            if p in seen:
                continue
            seen.add(p)
            is_dir = os.path.isdir(p)
            items.append({"name": os.path.basename(p), "path": p, "isDir": is_dir, "kind": kind_of(p, is_dir),
                          "hidden": False, "size": 0 if is_dir else os.path.getsize(p)})
            if len(items) >= 60:
                break
        return items

    def _apply_filter(self):
        f = self._filter.casefold()
        shown = [i for i in self._all
                 if (self._show_hidden or not i["hidden"]) and (not f or f in i["name"].casefold())]
        self._model.set_items(shown)
        self.changed.emit()

    @Slot(str)
    def setFilter(self, text):
        self._filter = text
        self._apply_filter()

    @Slot()
    def toggleHidden(self):
        self._show_hidden = not self._show_hidden
        self._apply_filter()

    # --- Ouvrir
    @Slot(str)
    def open(self, path):
        if os.path.isdir(path):
            self._navigate(path)
        elif os.path.exists(path):
            QDesktopServices.openUrl(QUrl.fromLocalFile(path))
        else:
            self.message.emit("Ce fichier n'existe plus")
            self.reload()

    @Slot()
    def openTerminal(self):
        self.openTerminalAt(self._path if not self._recent else HOME)

    # --- Informations sur la sélection
    @Slot("QVariantList", result=str)
    def describe(self, paths):
        paths = [p for p in paths if p]
        if not paths:
            n = self.count
            return f"{n} élément" + ("s" if n > 1 else "")
        size, files = 0, 0
        for p in paths:
            if os.path.isfile(p):
                files += 1
                try:
                    size += os.path.getsize(p)
                except OSError:
                    pass
        text = f"{len(paths)} élément" + ("s" if len(paths) > 1 else "") + " sélectionné" + ("s" if len(paths) > 1 else "")
        return text + (f" · {human_size(size)}" if files else "")

    # --- Actions sur les fichiers
    @Slot(str, str)
    def rename(self, path, new_name):
        new_name = new_name.strip()
        if not new_name or new_name == os.path.basename(path):
            return
        if "/" in new_name or new_name in (".", ".."):
            self.message.emit("Nom invalide")
            return
        target = os.path.join(os.path.dirname(path), new_name)
        if os.path.exists(target):
            self.message.emit("Un élément porte déjà ce nom")
            return
        try:
            os.rename(path, target)
        except OSError as err:
            self.message.emit(f"Impossible de renommer : {err.strerror}")
        self.reload()

    @Slot()
    def newFolder(self):
        if self._recent:
            return
        target = unique_name(self._path, "Nouveau dossier")
        try:
            os.mkdir(target)
        except OSError as err:
            self.message.emit(f"Impossible de créer le dossier : {err.strerror}")
            return
        self.reload()
        self.renameRequested.emit(target)

    @Slot(str)
    def newFile(self, key):
        """Nouveau fichier : « text », « markdown », « script », ou chemin d'un modèle de ~/Modèles."""
        if self._recent:
            return
        if key in NEW_FILES:
            _label, name, content, executable = NEW_FILES[key]
            target = unique_name(self._path, name)
            try:
                with open(target, "x", encoding="utf-8") as f:
                    f.write(content)
                if executable:
                    os.chmod(target, os.stat(target).st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
            except OSError as err:
                self.message.emit(f"Impossible de créer le fichier : {err.strerror}")
                return
        elif os.path.isfile(key):
            target = unique_name(self._path, os.path.basename(key))
            try:
                shutil.copy2(key, target)
            except OSError as err:
                self.message.emit(f"Impossible de créer le fichier : {err.strerror}")
                return
        else:
            return
        self.reload()
        self.renameRequested.emit(target)

    @Slot("QVariantList")
    def duplicate(self, paths):
        done = 0
        for p in [p for p in paths if p and os.path.lexists(p)]:
            target = copy_name(os.path.dirname(p), os.path.basename(p), os.path.isdir(p))
            try:
                if os.path.isdir(p) and not os.path.islink(p):
                    shutil.copytree(p, target, symlinks=True)
                else:
                    shutil.copy2(p, target, follow_symlinks=False)
                done += 1
            except (OSError, shutil.Error):
                self.message.emit("Impossible de dupliquer " + os.path.basename(p))
        if done:
            self.message.emit(f"{done} élément" + ("s" if done > 1 else "") + " dupliqué" + ("s" if done > 1 else ""))
        self.reload()

    @Slot("QVariantList")
    def copyPath(self, paths):
        text = "\n".join(p for p in paths if p)
        if text:
            QGuiApplication.clipboard().setText(text)
            self.message.emit("Chemin copié" if "\n" not in text else "Chemins copiés")

    def _in_background(self, work, done_message):
        self._set_busy(True)

        def run():
            try:
                work()
                self._finished.emit(done_message)
            except Exception as err:  # noqa: BLE001 : toute erreur est montrée à l'utilisateur
                self._finished.emit("Erreur : " + str(err))

        threading.Thread(target=run, daemon=True).start()

    _finished = Signal(str)

    def finish_background(self, text):
        self._set_busy(False)
        self.message.emit(text)
        self.reload()

    @Slot("QVariantList")
    def compress(self, paths):
        paths = [p for p in paths if p and os.path.lexists(p)]
        if not paths or self._busy:
            return
        folder = os.path.dirname(paths[0])
        base = os.path.basename(paths[0]) if len(paths) == 1 else "Archive"
        if len(paths) == 1 and not os.path.isdir(paths[0]):
            base = os.path.splitext(base)[0]
        target = unique_name(folder, base + ".zip")

        def work():
            with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
                for p in paths:
                    if os.path.isdir(p) and not os.path.islink(p):
                        for root, _dirs, names in os.walk(p):
                            rel_root = os.path.relpath(root, folder)
                            z.write(root, rel_root)
                            for n in names:
                                full = os.path.join(root, n)
                                z.write(full, os.path.relpath(full, folder))
                    else:
                        z.write(p, os.path.basename(p))

        self._in_background(work, "Archive créée : " + os.path.basename(target))

    @Slot(str)
    def extract(self, path):
        if not is_archive(path) or self._busy:
            return
        folder = os.path.dirname(path)
        target = unique_name(folder, archive_stem(os.path.basename(path)))

        def work():
            os.makedirs(target)
            try:
                unpack()
            except Exception:
                shutil.rmtree(target, ignore_errors=True)   # uniquement le dossier créé juste au-dessus
                raise

        def unpack():
            if path.lower().endswith(".zip"):
                with zipfile.ZipFile(path) as z:
                    for member in z.namelist():   # refuse les chemins qui sortiraient du dossier
                        dest = os.path.realpath(os.path.join(target, member))
                        if not dest.startswith(os.path.realpath(target) + os.sep) and dest != os.path.realpath(target):
                            raise ValueError("archive dangereuse (chemin hors du dossier)")
                    z.extractall(target)
            else:
                shutil.unpack_archive(path, target, filter="data") if sys.version_info >= (3, 12) \
                    else shutil.unpack_archive(path, target)

        self._in_background(work, "Extrait dans « " + os.path.basename(target) + " »")

    @Slot(str, result="QVariantList")
    def appsFor(self, path):
        """Applications capables d'ouvrir ce fichier (d'après « gio mime »), l'appli par défaut en premier."""
        mime = mime_of(path)
        try:
            out = subprocess.run(["gio", "mime", mime], capture_output=True, text=True, timeout=5,
                                 env={**os.environ, "LC_ALL": "C"}).stdout
        except (OSError, subprocess.SubprocessError):
            out = ""
        default, ids = "", []
        for line in out.splitlines():
            if ":" in line and not line.startswith("\t") and line.rstrip().endswith(".desktop"):
                default = line.rsplit(":", 1)[1].strip()
            elif line.startswith("\t"):
                ids.append(line.strip())
        if default:
            ids.insert(0, default)
        apps, seen = [], set()
        for app_id in ids:
            if app_id in seen or app_id == "org.nothos.files.desktop":
                continue
            seen.add(app_id)
            f = desktop_file(app_id)
            name = desktop_name(f) if f else ""
            if name:
                apps.append({"label": name + (" (par défaut)" if app_id == default else ""), "id": app_id})
            if len(apps) >= 10:
                break
        return apps

    @Slot(str, str)
    def openWith(self, app_id, path):
        f = desktop_file(app_id)
        if not f:
            self.message.emit("Application introuvable")
            return
        try:
            subprocess.Popen(["gio", "launch", f, path], start_new_session=True,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError:
            self.message.emit("Impossible de lancer l'application")

    @Slot(str)
    def openTerminalAt(self, path):
        try:
            subprocess.Popen(["konsole", "--workdir", path], start_new_session=True)
        except OSError:
            self.message.emit("Terminal introuvable")

    @Slot(str, result="QVariantMap")
    def properties(self, path):
        """Propriétés d'un fichier ou d'un dossier (taille d'un dossier : 50 000 éléments au plus)."""
        try:
            st = os.lstat(path)
        except OSError:
            return {"name": os.path.basename(path), "rows": [["État", "Introuvable"]]}
        is_dir = os.path.isdir(path)
        rows = []
        kinds = {"doc": "Document", "image": "Image", "audio": "Audio", "video": "Vidéo", "archive": "Archive"}
        if os.path.islink(path):
            kind_text = "Lien symbolique"
        elif is_dir:
            kind_text = "Dossier"
        else:
            kind_text = kinds.get(kind_of(path, False), "Fichier") + " · " + mime_of(path)
        rows.append(["Type", kind_text])
        loc = os.path.dirname(path)
        rows.append(["Emplacement", "~" + loc[len(HOME):] if loc == HOME or loc.startswith(HOME + "/") else loc])
        if is_dir:
            total, files, dirs, cut = 0, 0, 0, False
            for root, dnames, fnames in os.walk(path):
                dirs += len(dnames)
                for n in fnames:
                    files += 1
                    try:
                        total += os.lstat(os.path.join(root, n)).st_size
                    except OSError:
                        pass
                if files + dirs > 50000:
                    cut = True
                    break
            rows.append(["Taille", ("plus de " if cut else "") + human_size(total)])
            rows.append(["Contenu", f"{files} fichier" + ("s" if files > 1 else "") + f", {dirs} dossier" + ("s" if dirs > 1 else "")])
        else:
            rows.append(["Taille", human_size(st.st_size) + (f" ({st.st_size:,} octets)".replace(",", " ") if st.st_size >= 1024 else "")])
        rows.append(["Modifié", time.strftime("%d/%m/%Y à %H:%M", time.localtime(st.st_mtime))])
        rows.append(["Droits", stat.filemode(st.st_mode)])
        return {"name": os.path.basename(path.rstrip("/")) or "/", "rows": rows}

    @Slot("QVariantList")
    def trash(self, paths):
        paths = [p for p in paths if p and os.path.lexists(p)]
        if not paths:
            return
        try:
            r = subprocess.run(["gio", "trash", "--", *paths], capture_output=True, text=True, timeout=60)
            ok = r.returncode == 0
        except (OSError, subprocess.SubprocessError):
            ok = False
        if ok:
            n = len(paths)
            self.message.emit(f"{n} élément" + ("s" if n > 1 else "") + " mis à la corbeille")
        else:
            self.message.emit("Impossible de mettre à la corbeille")
        self.reload()

    @Slot("QVariantList", bool)
    def copy(self, paths, cut):
        self._clipboard = [p for p in paths if p]
        self._clip_cut = cut
        n = len(self._clipboard)
        if n:
            self.message.emit(f"{n} élément" + ("s" if n > 1 else "") + (" coupé" if cut else " copié") + ("s" if n > 1 else ""))
        self.changed.emit()

    def _set_busy(self, value):
        self._busy = value
        self.busyChanged.emit()

    @Slot()
    def paste(self):
        if not self._clipboard or self._recent or self._busy:
            return
        sources, cut, dest = list(self._clipboard), self._clip_cut, self._path
        for s in sources:
            if os.path.isdir(s) and (dest == s or dest.startswith(s.rstrip("/") + "/")):
                self.message.emit("Impossible de coller un dossier dans lui-même")
                return
        if cut:
            self._clipboard = []
        self._set_busy(True)

        def work():
            errors = 0
            for s in sources:
                try:
                    if cut and os.path.dirname(s) == dest:
                        continue
                    target = unique_name(dest, os.path.basename(s))
                    if cut:
                        shutil.move(s, target)
                    elif os.path.isdir(s) and not os.path.islink(s):
                        shutil.copytree(s, target, symlinks=True)
                    else:
                        shutil.copy2(s, target, follow_symlinks=False)
                except (OSError, shutil.Error):
                    errors += 1
            self._done.emit(errors)

        threading.Thread(target=work, daemon=True).start()

    _done = Signal(int)

    def finish_paste(self, errors):
        self._set_busy(False)
        if errors:
            self.message.emit(f"{errors} élément" + ("s n'ont" if errors > 1 else " n'a") + " pas pu être collé" + ("s" if errors > 1 else ""))
        self.reload()


def main():
    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Fichiers")
    app.setOrganizationName("Noth OS")
    app.setDesktopFileName("org.nothos.files")
    app.setWindowIcon(QIcon.fromTheme("system-file-manager"))

    # Polices de Noth OS (installées par install.sh) ; sinon celles du dépôt
    fonts = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))), "theme", "fonts")
    if os.path.isdir(fonts):
        for root, _dirs, names in os.walk(fonts):
            for n in names:
                if n.endswith(".ttf"):
                    QFontDatabase.addApplicationFont(os.path.join(root, n))

    start = sys.argv[1] if len(sys.argv) > 1 else ""
    if start.startswith("file://"):
        start = QUrl(start).toLocalFile()
    if not start or not os.path.isdir(os.path.expanduser(start)):
        start = QStandardPaths.writableLocation(QStandardPaths.DocumentsLocation) or HOME
        if not os.path.isdir(start):
            start = HOME

    # L'application détruit ses enfants dans l'ordre de création : l'interface (créée en premier)
    # disparaît donc avant la logique, qu'elle ne lit plus une fois détruite
    engine = QQmlApplicationEngine(app)
    files = Files(start)
    files.setParent(app)
    files._done.connect(files.finish_paste, Qt.QueuedConnection)
    files._finished.connect(files.finish_background, Qt.QueuedConnection)
    engine.rootContext().setContextProperty("files", files)
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, "Main.qml")))
    if not engine.rootObjects():
        return 1
    code = app.exec()
    engine.deleteLater()
    return code


if __name__ == "__main__":
    sys.exit(main())
