#!/usr/bin/env python3
"""Noth OS — Lanceur (façon Spotlight)

Maquette « 03 · Lanceur » : une barre de recherche au centre de l'écran qui trouve les applications,
les fichiers, les réglages de Noth OS et fait les calculs. Entrée ouvre, ↑ ↓ naviguent, Échap ferme.

Le lanceur reste prêt en arrière-plan (démarré à la connexion) pour s'ouvrir instantanément :
  noth-launcher            ouvre le lanceur (ou le démarre s'il ne tourne pas)
  noth-launcher --daemon   le démarre caché (connexion)
  noth-launcher --quit     l'arrête
"""
import ast
import configparser
import math
import operator
import os
import re
import socket
import subprocess
import sys
import threading
import time
import unicodedata
import xml.etree.ElementTree as ET
from urllib.parse import quote, unquote, urlparse

HERE = os.path.dirname(os.path.abspath(__file__))
HOME = os.path.expanduser("~")
RUNTIME = os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/noth-{os.getuid()}"
SOCKET = os.path.join(RUNTIME, "noth-launcher.sock")


# --- Côté client : prévenir le lanceur déjà en route (sans charger Qt, donc instantané) -----------
def send(command):
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(1.0)
            s.connect(SOCKET)
            token = os.environ.get("XDG_ACTIVATION_TOKEN", "")
            s.sendall(f"{command} {token}\n".encode())
        return True
    except OSError:
        return False


def norm(text):
    """Minuscules sans accents : « Écran » et « ecran » se trouvent l'un l'autre."""
    text = unicodedata.normalize("NFD", text or "")
    return "".join(c for c in text if unicodedata.category(c) != "Mn").lower().strip()


# --- Dessins des icônes : les mêmes que le dock et le thème d'icônes Noth OS ----------------------
GLYPH = {
    "folder": "M3 6.5A1.5 1.5 0 0 1 4.5 5H9l2 2.5h8.5A1.5 1.5 0 0 1 21 9v9.5a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18.5z",
    "settings": "M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9 7 7M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1",
    "music": "M9 18V5l11-2v13M3 18a3 3 0 1 0 6 0a3 3 0 1 0-6 0M14 16a3 3 0 1 0 6 0a3 3 0 1 0-6 0",
    "terminal": "m5 8 4 4-4 4M12 17h7",
    "globe": "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M3 12h18M12 3c2.5 2.8 2.5 15.2 0 18M12 3c-2.5 2.8-2.5 15.2 0 18",
    "notes": "M7 3h10a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 8h6M9 12h6M9 16h3",
    "camera": "M4 8h3l2-3h6l2 3h3v11H4zM8.5 13a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0",
    "bag": "M5 8h14l-1 12H6zM9 8V6a3 3 0 0 1 6 0v2",
    "image": "M4 5h16v14H4zM4 16l5-5 4 4 2.5-2.5L20 17",
    "file": "M7 3h7l5 5v11a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM14 3v5h5",
    "calc": "M6 3h12v18H6zM9 7h6M9 12h.01M12 12h.01M15 12h.01M9 16h.01M12 16h.01M15 16h.01",
    "search": "M4 11a7 7 0 1 0 14 0a7 7 0 1 0-14 0M20 20l-4-4",
    "video": "M3 6h13v12H3zM16 10l5-3v10l-5-3",
    "audio": "M9 18V5l11-2v13M3 18a3 3 0 1 0 6 0a3 3 0 1 0-6 0M14 16a3 3 0 1 0 6 0a3 3 0 1 0-6 0",
    "archive": "M4 8h16v12H4zM3 4h18v4H3zM10 12h4",
    "phone": "M8 2h8a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zM11 18h2",
    "wifi": "M2 9a15 15 0 0 1 20 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0M12 19.5h.01",
    "bluetooth": "M7 7l10 10-5 4V3l5 4L7 17",
    "display": "M3 5h18v11H3zM9 20h6M12 16v4",
    "sound": "M4 9h4l5-4v14l-5-4H4zM16 9a4 4 0 0 1 0 6M18.5 6.5a7.5 7.5 0 0 1 0 11",
    "palette": "M12 3a9 9 0 1 0 0 18c1 0 1.5-.8 1.5-1.5 0-.4-.2-.8-.4-1.1-.3-.3-.4-.7-.4-1.1 0-.8.7-1.5 1.5-1.5H16a5 5 0 0 0 5-5c0-4.3-4-7.8-9-7.8z",
    "dock": "M3 15h18v5H3zM7 17.5h.01M12 17.5h.01M17 17.5h.01",
    "bell": "M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 20.5a2 2 0 0 0 4 0",
    "battery": "M3 8h15v8H3zM21 11v2",
    "lock": "M6 11h12v10H6zM8.5 11V7.5a3.5 3.5 0 0 1 7 0V11",
    "info": "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M12 11v6M12 7.5h.01",
    "user": "M8 8a4 4 0 1 0 8 0a4 4 0 1 0-8 0M4 21a8 8 0 0 1 16 0",
}
TILE = {   # fond, trait, liseré (comme le dock)
    "light": ("#F2F2F2", "#0C0C0C", False),
    "accent": ("#E3242B", "#FFFFFF", False),
    "dark": ("#0C0C0C", "#F2F2F2", True),
    "glass": ("#262626", "#F2F2F2", True),
}


def tile(glyph, kind="glass"):
    bg, fg, border = TILE[kind]
    return {"bg": bg, "fg": fg, "border": border, "d": GLYPH[glyph]}


# Applis de Noth OS : nom de la maquette, dessin et tuile. Clé : morceau de l'identifiant .desktop
NOTH_APPS = [
    ("org.nothos.files", "Fichiers", "folder", "light"),
    ("org.nothos.settings", "Réglages", "settings", "light"),
    ("firefox", "Navigateur", "globe", "glass"),
    ("org.kde.elisa", "Musique", "music", "accent"),
    ("org.kde.kwrite", "Notes", "notes", "glass"),
    ("org.nothos.camera", "Appareil photo", "camera", "glass"),
    ("org.kde.konsole", "Terminal", "terminal", "dark"),
    ("org.kde.discover", "Logithèque", "bag", "glass"),
    ("org.kde.gwenview", "Photos", "image", "glass"),
]
FAVORITES = ["Fichiers", "Navigateur", "Musique", "Notes", "Appareil photo", "Terminal"]
# Applis à ne pas proposer (doublons de celles de Noth OS)
HIDDEN_APPS = {"org.kde.dolphin.desktop", "systemsettings.desktop", "org.kde.krunner.desktop",
               "org.nothos.noth-launcher.desktop"}

# Sections de Réglages (noth-settings <section>)
SETTINGS = [
    ("wifi", "Wi-Fi", "wifi", "réseau internet sans fil connexion"),
    ("bluetooth", "Bluetooth", "bluetooth", "écouteurs casque appairer"),
    ("devices", "Appareils", "phone", "téléphone kde connect"),
    ("display", "Affichage", "display", "écran résolution luminosité échelle veilleuse"),
    ("sound", "Son", "sound", "volume audio haut-parleur micro"),
    ("wallpaper", "Fond d'écran", "image", "papier peint image bureau verrouillage"),
    ("appearance", "Apparence", "palette", "thème sombre clair accent couleur transparence"),
    ("dock", "Dock et bureau", "dock", "widgets grossissement masquer météo ville"),
    ("notifications", "Notifications", "bell", "ne pas déranger alertes"),
    ("battery", "Batterie", "battery", "énergie alimentation économie"),
    ("privacy", "Confidentialité", "lock", "verrouillage écran récents mot de passe"),
    ("system", "Système", "info", "à propos version mise à jour nom ordinateur"),
    ("account", "Compte", "user", "utilisateur photo mot de passe e-mail"),
]

FILE_GLYPH = {}
for g, exts in {"image": "png jpg jpeg gif webp bmp svg heic avif", "audio": "mp3 flac ogg opus wav m4a",
                "video": "mp4 mkv webm avi mov", "archive": "zip tar gz tgz bz2 xz zst 7z rar iso",
                "notes": "txt md odt doc docx rtf pdf"}.items():
    for e in exts.split():
        FILE_GLYPH[e] = g


# --- Calculs -----------------------------------------------------------------------------------
OPS = {ast.Add: operator.add, ast.Sub: operator.sub, ast.Mult: operator.mul, ast.Div: operator.truediv,
       ast.FloorDiv: operator.floordiv, ast.Mod: operator.mod, ast.Pow: operator.pow}
UNARY = {ast.UAdd: operator.pos, ast.USub: operator.neg}
FUNCS = {"sqrt": math.sqrt, "racine": math.sqrt, "sin": math.sin, "cos": math.cos, "tan": math.tan,
         "ln": math.log, "log": math.log10, "abs": abs, "round": round, "arrondi": round}
CONSTS = {"pi": math.pi, "e": math.e}
CALC_CHARS = re.compile(r"^[\d\s.,+\-*/()^%×÷xa-z²]+$")


def _eval(node):
    if isinstance(node, ast.Expression):
        return _eval(node.body)
    if isinstance(node, ast.Constant) and isinstance(node.value, (int, float)):
        return node.value
    if isinstance(node, ast.Name) and node.id in CONSTS:
        return CONSTS[node.id]
    if isinstance(node, ast.BinOp) and type(node.op) in OPS:
        a, b = _eval(node.left), _eval(node.right)
        if isinstance(node.op, ast.Pow) and (abs(b) > 100 or abs(a) > 1e6):
            raise ValueError("trop grand")
        return OPS[type(node.op)](a, b)
    if isinstance(node, ast.UnaryOp) and type(node.op) in UNARY:
        return UNARY[type(node.op)](_eval(node.operand))
    if (isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id in FUNCS
            and len(node.args) == 1 and not node.keywords):
        return FUNCS[node.func.id](_eval(node.args[0]))
    raise ValueError("expression refusée")


def calculate(text):
    """« 12*3+4 », « 2^10 », « 15% de 80 » (→ 12), « sqrt(2) »… ou None si ce n'est pas un calcul."""
    q = text.strip().lower()
    if not q or not re.search(r"\d", q):
        return None
    m = re.match(r"^([\d.,]+)\s*%\s*(?:de|of)\s*([\d.,]+)$", q)
    if m:
        q = f"{m.group(1)}/100*{m.group(2)}"
    if not CALC_CHARS.match(q) or not re.search(r"[+\-*/^%×÷²(]|\d\s*x\s*\d|sqrt|racine|sin|cos|tan|ln|log", q):
        return None
    if re.search(r"[a-z]", q.replace("x", "").replace("sqrt", "").replace("racine", "").replace("sin", "")
                 .replace("cos", "").replace("tan", "").replace("ln", "").replace("log", "").replace("pi", "")
                 .replace("abs", "").replace("arrondi", "").replace("round", "").replace("e", "")):
        return None
    expr = (q.replace(",", ".").replace("×", "*").replace("÷", "/").replace("^", "**").replace("²", "**2"))
    expr = re.sub(r"(?<=[\d)])\s*x\s*(?=[\d(])", "*", expr)
    expr = re.sub(r"(?<=\d)[\s\u202f]+(?=\d{3}(?!\d))", "", expr)   # « 10 000 » → 10000
    expr = re.sub(r"(\d+(?:\.\d+)?)%", r"(\1/100)", expr)
    try:
        value = _eval(ast.parse(expr, mode="eval"))
    except (SyntaxError, ValueError, TypeError, ZeroDivisionError, OverflowError, RecursionError):
        return None
    if isinstance(value, float) and (math.isnan(value) or math.isinf(value)):
        return None
    if isinstance(value, float) and value.is_integer() and abs(value) < 1e15:
        value = int(value)
    if isinstance(value, int):
        return f"{value:,}".replace(",", " ")
    s = f"{value:.10g}"
    if "e" in s:
        return s.replace(".", ",")
    whole, _, frac = s.partition(".")
    neg = whole.startswith("-")
    whole = f"{abs(int(whole)):,}".replace(",", " ")
    return ("-" if neg else "") + whole + ("," + frac if frac else "")


# --- Applications -------------------------------------------------------------------------------
def app_dirs():
    data = os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local", "share")
    dirs = [data] + (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    dirs += [os.path.join(data, "flatpak", "exports", "share"), "/var/lib/flatpak/exports/share"]
    seen, out = set(), []
    for d in dirs:
        p = os.path.join(d, "applications")
        if p not in seen and os.path.isdir(p):
            seen.add(p)
            out.append(p)
    return out


def localized(sec, key):
    lang = (os.environ.get("LANG") or "fr_FR").split(".")[0]
    for k in (f"{key}[{lang}]", f"{key}[{lang.split('_')[0]}]", key):
        if k in sec and sec[k].strip():
            return sec[k].strip()
    return ""


def load_apps():
    apps, seen = [], set()
    desktop = os.environ.get("XDG_CURRENT_DESKTOP", "KDE").split(":")
    for d in app_dirs():
        for root, _dirs, names in os.walk(d):
            for n in sorted(names):
                if not n.endswith(".desktop"):
                    continue
                rel = os.path.relpath(os.path.join(root, n), d).replace(os.sep, "-")
                if rel in seen:
                    continue
                seen.add(rel)
                path = os.path.join(root, n)
                cp = configparser.ConfigParser(interpolation=None, strict=False)
                cp.optionxform = str
                try:
                    cp.read(path, encoding="utf-8")
                    sec = cp["Desktop Entry"]
                except (configparser.Error, KeyError, UnicodeDecodeError, OSError):
                    continue
                if (sec.get("Type") != "Application" or sec.get("NoDisplay", "").lower() == "true"
                        or sec.get("Hidden", "").lower() == "true" or rel in HIDDEN_APPS):
                    continue
                only = [x for x in sec.get("OnlyShowIn", "").split(";") if x]
                nots = [x for x in sec.get("NotShowIn", "").split(";") if x]
                if (only and not set(only) & set(desktop)) or set(nots) & set(desktop):
                    continue
                name = localized(sec, "Name")
                if not name:
                    continue
                app = {"id": rel, "path": path, "name": name, "real": name, "icon": sec.get("Icon", ""),
                       "generic": localized(sec, "GenericName"), "keywords": localized(sec, "Keywords"),
                       "comment": localized(sec, "Comment"), "style": None}
                for key, noth, glyph, kind in NOTH_APPS:
                    if key in rel.lower():
                        app["name"], app["style"] = noth, tile(glyph, kind)
                        break
                app["search"] = [norm(x) for x in (app["name"], app["real"], app["generic"], app["keywords"],
                                                   os.path.splitext(rel)[0].split(".")[-1])]
                apps.append(app)
    return apps


def score_app(app, q):
    name, real, generic, keywords, short = app["search"]
    best = 0
    for text, full, start, word, part in ((name, 100, 92, 80, 60), (real, 95, 88, 76, 56),
                                          (short, 70, 66, 60, 45), (generic, 0, 50, 46, 35),
                                          (keywords, 0, 44, 40, 30)):
        if not text:
            continue
        if full and text == q:
            best = max(best, full)
        elif text.startswith(q):
            best = max(best, start)
        elif any(w.startswith(q) for w in re.split(r"[\s;,\-]+", text)):
            best = max(best, word)
        elif len(q) > 2 and q in text:
            best = max(best, part)
    return best


# --- Fichiers ----------------------------------------------------------------------------------
SKIP_DIRS = {"node_modules", "__pycache__", "venv", ".venv", "site-packages", "build", "dist", "target"}


def nice_place(path):
    """« Documents › Factures » pour ~/Documents/Factures/x.pdf."""
    parent = os.path.dirname(path)
    if parent == HOME:
        return "Dossier personnel"
    if parent.startswith(HOME + os.sep):
        parts = os.path.relpath(parent, HOME).split(os.sep)
        if len(parts) > 3:
            parts = [parts[0], "…"] + parts[-2:]
        return " › ".join(parts)
    return parent


def recent_files(limit=3):
    xbel = os.path.join(os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local", "share"),
                        "recently-used.xbel")
    try:
        root = ET.parse(xbel).getroot()
    except (OSError, ET.ParseError):
        return []
    found = []
    for b in root.iter("bookmark"):
        url = urlparse(b.get("href", ""))
        if url.scheme == "file":
            p = unquote(url.path)
            if os.path.isfile(p):
                found.append((b.get("visited") or b.get("modified") or "", p))
    found.sort(reverse=True)
    out, seen = [], set()
    for _w, p in found:
        if p not in seen:
            seen.add(p)
            out.append(p)
        if len(out) >= limit:
            break
    return out


class FileIndex:
    """Liste des fichiers du dossier personnel (sans les dossiers cachés), refaite en arrière-plan."""

    def __init__(self):
        self.entries = []          # (nom normalisé, chemin, dossier ?)
        self.built = 0
        self.lock = threading.Lock()
        self.running = False

    def refresh(self, max_age=120):
        if self.running or time.time() - self.built < max_age:
            return
        self.running = True
        threading.Thread(target=self._build, daemon=True).start()

    def _build(self):
        out = []
        try:
            for root, dirs, names in os.walk(HOME):
                depth = root[len(HOME):].count(os.sep)
                dirs[:] = [d for d in dirs if not d.startswith(".") and d not in SKIP_DIRS] if depth < 6 else []
                for d in dirs:
                    out.append((norm(d), os.path.join(root, d), True))
                for n in names:
                    if not n.startswith("."):
                        out.append((norm(n), os.path.join(root, n), False))
                if len(out) > 60000:
                    break
        finally:
            with self.lock:
                self.entries = out
                self.built = time.time()
            self.running = False

    def search(self, q, limit=5):
        with self.lock:
            entries = self.entries
        starts, contains = [], []
        for name, path, is_dir in entries:
            if name.startswith(q):
                starts.append((len(name), path, is_dir))
            elif len(q) > 2 and q in name:
                contains.append((len(name), path, is_dir))
            if len(starts) >= limit * 4:
                break
        starts.sort()
        contains.sort()
        return [(p, d) for _l, p, d in (starts + contains)[:limit]]


def file_item(path, is_dir):
    ext = os.path.splitext(path)[1].lower().lstrip(".")
    glyph = "folder" if is_dir else FILE_GLYPH.get(ext, "file")
    return {"type": "item", "kind": "file", "title": os.path.basename(path) or path,
            "subtitle": nice_place(path), "style": tile(glyph), "icon": "", "target": path}


def detach(cmd):
    try:
        subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL)
        return True
    except OSError:
        return False


# --- Interface (Qt) ----------------------------------------------------------------------------
def run_app(show):
    from PySide6.QtCore import Property, QObject, Qt, QUrl, Signal, Slot
    from PySide6.QtGui import QFontDatabase, QGuiApplication, QIcon, QPixmap
    from PySide6.QtNetwork import QLocalServer
    from PySide6.QtQml import QQmlApplicationEngine
    from PySide6.QtQuick import QQuickImageProvider

    class IconProvider(QQuickImageProvider):
        """image://icon/<nom> : icône du thème (pour les applis que Noth OS ne dessine pas)."""

        def __init__(self):
            super().__init__(QQuickImageProvider.Pixmap)

        def requestPixmap(self, name, size, requested):
            w = requested.width() if requested.width() > 0 else 64
            icon = QIcon(name) if name.startswith("/") else QIcon.fromTheme(name)
            if icon.isNull():
                icon = QIcon.fromTheme("application-x-executable")
            pm = icon.pixmap(w, w)
            if size is not None:
                size.setWidth(pm.width())
                size.setHeight(pm.height())
            return pm

    class Launcher(QObject):
        resultsChanged = Signal()
        showRequested = Signal()
        hideRequested = Signal()

        def __init__(self):
            super().__init__()
            self._results = []
            self._apps = []
            self._apps_at = 0
            self.files = FileIndex()
            self.query = ""

        def reload_apps(self, force=False):
            if force or time.time() - self._apps_at > 60:
                self._apps = load_apps()
                self._apps_at = time.time()

        @Property("QVariantList", notify=resultsChanged)
        def results(self):
            return self._results

        def app_item(self, app):
            sub = "Application" if app["name"] == app["real"] else app["real"]
            return {"type": "item", "kind": "app", "title": app["name"], "subtitle": sub,
                    "style": app["style"], "icon": app["icon"], "target": app["path"]}

        @Slot(str)
        def search(self, text):
            self.query = text
            q = norm(text)
            out = []

            def section(title, items):
                if items:
                    out.append({"type": "header", "title": title})
                    out.extend(items)

            if not q:
                by_name = {a["name"]: a for a in self._apps}
                section("APPLICATIONS", [self.app_item(by_name[n]) for n in FAVORITES if n in by_name])
                section("FICHIERS RÉCENTS", [file_item(p, False) for p in recent_files(3)])
            else:
                result = calculate(text)
                if result is not None:
                    section("CALCUL", [{"type": "item", "kind": "calc", "title": "= " + result,
                                        "subtitle": "Copier", "style": tile("calc", "accent"), "icon": "",
                                        "target": result.replace(" ", "")}])
                scores = {a["path"]: score_app(a, q) for a in self._apps}
                apps = [a for a in self._apps if scores[a["path"]] > 0]
                apps.sort(key=lambda a: (-scores[a["path"]], len(a["name"]), a["name"]))
                section("APPLICATIONS", [self.app_item(a) for a in apps[:6]])
                sets = []
                for sid, title, glyph, words in SETTINGS:
                    hay = norm(title + " " + words)
                    if norm(title).startswith(q) or any(w.startswith(q) for w in hay.split()):
                        sets.append({"type": "item", "kind": "settings", "title": title, "subtitle": "Réglages",
                                     "style": tile(glyph), "icon": "", "target": sid})
                section("RÉGLAGES", sets[:3])
                section("FICHIERS", [file_item(p, d) for p, d in self.files.search(q, 5)])
                section("WEB", [{"type": "item", "kind": "web", "title": f"Rechercher « {text.strip()} »",
                                 "subtitle": "Sur le web", "style": tile("search"), "icon": "",
                                 "target": text.strip()}])
            self._results = out
            self.resultsChanged.emit()

        @Slot(int)
        def activate(self, index):
            if not (0 <= index < len(self._results)):
                return
            item = self._results[index]
            kind, target = item.get("kind"), item.get("target", "")
            if kind == "calc":
                QGuiApplication.clipboard().setText(target)
            elif kind == "app":
                if not detach(["gio", "launch", target]):
                    detach(["kioclient", "exec", target])
            elif kind == "file":
                detach(["xdg-open", target])
            elif kind == "settings":
                detach([os.path.join(HOME, ".local", "bin", "noth-settings"), target])
            elif kind == "web":
                detach(["xdg-open", "https://duckduckgo.com/?q=" + quote(target)])
            self.hideRequested.emit()

        @Slot()
        def prepare(self):
            """Juste avant l'affichage : applis et fichiers à jour, liste de départ de la maquette."""
            self.reload_apps()
            self.files.refresh()
            self.search("")

    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Lanceur")
    app.setOrganizationName("Noth OS")
    app.setDesktopFileName("org.nothos.launcher")
    app.setQuitOnLastWindowClosed(False)

    fonts = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))), "theme", "fonts")
    if os.path.isdir(fonts):
        for root, _dirs, names in os.walk(fonts):
            for n in names:
                if n.endswith(".ttf"):
                    QFontDatabase.addApplicationFont(os.path.join(root, n))

    engine = QQmlApplicationEngine(app)
    engine.addImageProvider("icon", IconProvider())
    launcher = Launcher()
    launcher.setParent(app)
    launcher.reload_apps(force=True)
    launcher.files.refresh(0)
    engine.rootContext().setContextProperty("launcher", launcher)
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, "Main.qml")))
    if not engine.rootObjects():
        return 1

    # Les prochains « noth-launcher » passent par ce point de contact au lieu de se relancer
    server = QLocalServer(app)
    QLocalServer.removeServer(SOCKET)
    os.makedirs(RUNTIME, exist_ok=True)
    server.listen(SOCKET)

    def on_connection():
        conn = server.nextPendingConnection()
        if conn is None:
            return

        def read():
            line = bytes(conn.readAll()).decode(errors="replace").strip()
            cmd, _sp, token = line.partition(" ")
            if token:
                os.environ["XDG_ACTIVATION_TOKEN"] = token   # Wayland : le droit de prendre la main
            if cmd == "quit":
                app.quit()
            elif cmd in ("show", "toggle"):
                launcher.showRequested.emit()
            conn.disconnectFromServer()
        conn.readyRead.connect(read)
    server.newConnection.connect(on_connection)

    if show:
        launcher.showRequested.emit()
    shot = os.environ.get("NOTH_LAUNCHER_SHOT")   # tests : capture d'écran puis fin
    if shot:
        from PySide6.QtCore import QTimer
        win = engine.rootObjects()[0]

        def capture():
            query = os.environ.get("NOTH_LAUNCHER_QUERY", "")
            if query:
                win.findChild(QObject, "search").setProperty("text", query)
            QTimer.singleShot(400, lambda: (win.grabWindow().save(shot), app.quit()))
        QTimer.singleShot(int(os.environ.get("NOTH_LAUNCHER_WAIT", "1200")), capture)
    code = app.exec()
    server.close()
    engine.deleteLater()
    return code


def main(argv):
    if "--quit" in argv:
        return 0 if send("quit") else 1
    daemon = "--daemon" in argv
    if send("toggle" if not daemon else "ping"):
        return 0
    if not daemon:
        # Pas encore en route : on le démarre détaché (et affiché) et on rend la main tout de suite,
        # pour que la barre du haut ou le raccourci ne restent pas accrochés à lui
        if os.environ.get("NOTH_LAUNCHER_SHOT"):
            return run_app(show=True)
        detach([sys.executable, os.path.abspath(__file__), "--daemon", "--show"])
        return 0
    try:
        import PySide6.QtQuick  # noqa: F401
    except ImportError:
        # Sans PySide6 : la recherche de KDE
        detach(["krunner"])
        return 0
    return run_app(show="--show" in argv)


if __name__ == "__main__":
    sys.exit(main(sys.argv))
