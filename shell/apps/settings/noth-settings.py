#!/usr/bin/env python3
"""Noth OS — Réglages

Appli de réglages de Noth OS (maquette « Réglages ») : Wi-Fi, Bluetooth, Appareils (KDE Connect), Affichage,
Son, Fond d'écran, Apparence, Dock et bureau, Notifications, Batterie, Confidentialité, Système.
Chaque section s'appuie sur les outils du système (nmcli, bluetoothctl, kdeconnect-cli, kscreen-doctor,
brightnessctl, pactl, plasma-apply-*, kwriteconfig6, upower, powerprofilesctl…). Interface : Main.qml.

Usage : noth-settings [section]
"""
import fcntl
import glob
import grp
import json
import os
import select
import termios
import time
import platform
import pwd
import re
import shutil
import subprocess
import sys
import threading
import urllib.parse
import urllib.request

from PySide6.QtCore import QObject, Property, QStandardPaths, Qt, QUrl, Signal, Slot
from PySide6.QtGui import QFontDatabase, QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import noth_style  # noqa: E402  (même dossier)

HOME = os.path.expanduser("~")
DATA = noth_style.DATA
CONF = noth_style.CONF
STATE = noth_style.STATE

SECTIONS = [
    ("wifi", "Wi-Fi", "réseau internet sans fil connexion"),
    ("bluetooth", "Bluetooth", "écouteurs casque souris clavier appairer"),
    ("devices", "Appareils", "téléphone kde connect nothing phone sonner"),
    ("display", "Affichage", "écran résolution échelle luminosité veilleuse lumière nuit"),
    ("sound", "Son", "volume haut-parleur micro sortie entrée muet"),
    ("wallpaper", "Fond d’écran", "image arrière-plan verrouillage"),
    ("appearance", "Apparence", "thème sombre clair automatique accent couleur transparence police animations"),
    ("dock", "Dock et bureau", "grossissement masquer widgets météo ville"),
    ("notifications", "Notifications", "ne pas déranger position durée"),
    ("battery", "Batterie", "énergie performance économie profil alimentation"),
    ("privacy", "Confidentialité", "verrouillage écran récents historique sécurité"),
    ("system", "Système", "à propos version mise à jour nom ordinateur avancés"),
]


def run(cmd, timeout=8, input_text=None, env=None):
    """Lance une commande ; rend (code, sortie). Code 127 si la commande n'existe pas."""
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, input=input_text,
                           env={**os.environ, **(env or {})})
        return r.returncode, (r.stdout or "") + ("" if r.returncode == 0 else (r.stderr or ""))
    except FileNotFoundError:
        return 127, ""
    except (OSError, subprocess.SubprocessError) as err:
        return 1, str(err)


def spawn(cmd):
    try:
        subprocess.Popen(cmd, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        return True
    except OSError:
        return False


def has(cmd):
    return shutil.which(cmd) is not None


def kread(file, group, key, default=""):
    groups = []
    for g in group.split("]["):
        groups += ["--group", g]
    code, out = run(["kreadconfig6", "--file", file, *groups, "--key", key, "--default", str(default)])
    return out.strip() if code == 0 else str(default)


def kwrite(file, group, key, value=None, delete=False):
    groups = []
    for g in group.split("]["):
        groups += ["--group", g]
    cmd = ["kwriteconfig6", "--file", file, *groups, "--key", key]
    cmd += ["--delete"] if delete else (["--type", "bool", "true" if value else "false"] if isinstance(value, bool) else [str(value)])
    return run(cmd)[0] == 0


def split_nmcli(line):
    """nmcli -t sépare par « : » et protège les « : » des valeurs par « \\: »."""
    out, cur, esc = [], "", False
    for ch in line:
        if esc:
            cur += ch
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == ":":
            out.append(cur)
            cur = ""
        else:
            cur += ch
    out.append(cur)
    return out


def change_password(current, new):
    """Change le mot de passe avec passwd, dans un pseudo-terminal (passwd lit le terminal, pas un fichier).
    Les mots de passe ne passent jamais par la ligne de commande."""
    master, slave = os.openpty()

    def as_terminal():
        os.setsid()
        fcntl.ioctl(slave, termios.TIOCSCTTY, 0)

    try:
        proc = subprocess.Popen(["passwd"], stdin=slave, stdout=slave, stderr=slave, close_fds=True,
                                preexec_fn=as_terminal, env={**os.environ, "LC_ALL": "C", "LANG": "C"})
    except OSError:
        os.close(master)
        os.close(slave)
        return "Commande passwd introuvable"
    os.close(slave)
    output, sent_current, sent_new, deadline = "", False, 0, time.monotonic() + 30
    try:
        while time.monotonic() < deadline:
            ready, _w, _x = select.select([master], [], [], 0.5)
            if ready:
                try:
                    chunk = os.read(master, 1024).decode("utf-8", "replace")
                except OSError:
                    break
                if not chunk:
                    break
                output += chunk
                low = output.lower()
                if "bad password" in low:
                    proc.kill()
                    reason = output[low.rindex("bad password"):].split("\n")[0].split(":", 1)[-1].strip()
                    return "Mot de passe refusé (trop simple)" + (f" : {reason}" if reason else "")
                tail = low.rstrip()[-60:]
                if not sent_current and "current" in tail and tail.endswith(":"):
                    os.write(master, (current + "\n").encode())
                    sent_current, output = True, ""
                elif "new password" in tail and tail.endswith(":") and sent_new < 2:
                    os.write(master, (new + "\n").encode())
                    sent_new, output = sent_new + 1, ""
            if proc.poll() is not None:
                break
        else:
            proc.kill()
            return "passwd ne répond pas"
        proc.wait(timeout=5)
    finally:
        os.close(master)
    if proc.returncode == 0:
        return "Mot de passe changé"
    if "authentication" in output.lower() or "failure" in output.lower() or not sent_new:
        return "Mot de passe actuel incorrect"
    return "Changement refusé"


def plasma_script(js):
    return run(["gdbus", "call", "--session", "--dest", "org.kde.plasmashell", "--object-path", "/PlasmaShell",
                "--method", "org.kde.PlasmaShell.evaluateScript", js], timeout=15)


class Settings(QObject):
    stateChanged = Signal()
    busyChanged = Signal()
    message = Signal(str)
    _workDone = Signal(str, str)

    def __init__(self, section):
        super().__init__()
        self._state = {}
        self._busy = ""
        self._style = noth_style.load()
        self._section = section if section in [s[0] for s in SECTIONS] + ["account"] else "appearance"
        self._workDone.connect(self._finish, Qt.QueuedConnection)

    # --- Généralités ---------------------------------------------------------------
    @Property("QVariantList", constant=True)
    def sections(self):
        return [{"id": i, "label": l, "keywords": k} for i, l, k in SECTIONS]

    @Property(str, constant=True)
    def startSection(self):
        return self._section

    @Property("QVariantMap", notify=stateChanged)
    def state(self):
        return self._state

    @Property(str, notify=busyChanged)
    def busy(self):
        return self._busy

    @Property("QVariantMap", notify=stateChanged)
    def account(self):
        p = pwd.getpwuid(os.getuid())
        name = (p.pw_gecos.split(",")[0] or p.pw_name).strip()
        return {"name": name, "login": p.pw_name, "icon": self._user_icon()}

    # --- Compte (AccountsService pour le nom et la photo, passwd pour le mot de passe) ---------
    def _user_path(self):
        login = pwd.getpwuid(os.getuid()).pw_name
        code, out = run(["busctl", "--system", "--json=short", "call", "org.freedesktop.Accounts",
                         "/org/freedesktop/Accounts", "org.freedesktop.Accounts", "FindUserByName", "s", login])
        try:
            return json.loads(out)["data"][0] if code == 0 else ""
        except (ValueError, KeyError, IndexError):
            return ""

    def _user_icon(self):
        path = self._user_path()
        if path:
            code, out = run(["busctl", "--system", "--json=short", "get-property", "org.freedesktop.Accounts",
                             path, "org.freedesktop.Accounts.User", "IconFile"])
            try:
                icon = json.loads(out)["data"] if code == 0 else ""
            except (ValueError, KeyError):
                icon = ""
            if icon and os.path.isfile(icon) and os.access(icon, os.R_OK):
                return icon
        for face in (os.path.join(HOME, ".face.icon"), os.path.join(HOME, ".face")):
            if os.path.isfile(face):
                return face
        return ""

    def _load_account(self):
        p = pwd.getpwuid(os.getuid())
        admin = any(p.pw_name in g.gr_mem for g in grp.getgrall() if g.gr_name in ("wheel", "sudo", "admin"))
        pics = QStandardPaths.writableLocation(QStandardPaths.PicturesLocation)
        if not os.path.isdir(pics):
            pics = os.path.join(HOME, "Images")
        photos = [f for f in sorted(glob.glob(os.path.join(pics, "*")), key=lambda f: -os.path.getmtime(f))
                  if f.lower().endswith((".png", ".jpg", ".jpeg", ".webp"))][:11]
        me = self._user_path()
        info = self._user_props(me) if me else {}
        others = []
        code, out = run(["busctl", "--system", "--json=short", "call", "org.freedesktop.Accounts",
                         "/org/freedesktop/Accounts", "org.freedesktop.Accounts", "ListCachedUsers"])
        try:
            paths = json.loads(out)["data"][0] if code == 0 else []
        except (ValueError, KeyError, IndexError):
            paths = []
        for path in paths:
            if path == me:
                continue
            u = self._user_props(path)
            if u.get("login"):
                u["path"] = path
                others.append(u)
        return {"login": p.pw_name, "admin": admin, "home": p.pw_dir, "shell": os.path.basename(p.pw_shell),
                "photos": photos, "accounts": has("busctl") and bool(me), "email": info.get("email", ""),
                "others": sorted(others, key=lambda u: u["name"].casefold())}

    def _user_props(self, path):
        props = ["UserName", "RealName", "AccountType", "IconFile", "Email", "Uid"]
        code, out = run(["busctl", "--system", "--json=short", "get-property", "org.freedesktop.Accounts", path,
                         "org.freedesktop.Accounts.User", *props])
        values = []
        for line in out.splitlines():
            try:
                values.append(json.loads(line)["data"])
            except (ValueError, KeyError):
                pass
        if code != 0 or len(values) != len(props):
            return {}
        d = dict(zip(props, values))
        icon = d["IconFile"] if d["IconFile"] and os.path.isfile(d["IconFile"]) and os.access(d["IconFile"], os.R_OK) else ""
        return {"login": d["UserName"], "name": d["RealName"] or d["UserName"], "admin": int(d["AccountType"]) == 1,
                "icon": icon, "email": d["Email"], "uid": int(d["Uid"])}

    def _accounts(self, *args, timeout=90):
        return run(["busctl", "--system", "call", "org.freedesktop.Accounts", *args], timeout=timeout)

    @Slot(str)
    def setEmail(self, email):
        email = email.strip()
        if email and not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
            self.message.emit("Adresse e-mail invalide")
            return
        self._background("account", lambda: "Adresse e-mail enregistrée" if self._accounts_call("SetEmail", email)
                         else "Changement refusé", "account")

    @Slot(str, bool)
    def setAccountType(self, path, admin):
        if path == self._user_path():
            self.message.emit("Ton propre type de compte ne se change pas ici (tu pourrais perdre tes droits)")
            return
        self._background("account", lambda: "Type de compte changé" if self._accounts(
            path, "org.freedesktop.Accounts.User", "SetAccountType", "i", "1" if admin else "0")[0] == 0
            else "Changement refusé", "account")

    @Slot(int, bool)
    def deleteUser(self, uid, remove_files):
        if uid == os.getuid():
            return
        self._background("account", lambda: ("Utilisateur supprimé" + (" avec ses fichiers" if remove_files else ""))
                         if self._accounts("/org/freedesktop/Accounts", "org.freedesktop.Accounts", "DeleteUser", "xb",
                                           str(uid), "true" if remove_files else "false")[0] == 0
                         else "Suppression refusée", "account")

    @Slot(str, str, str, str, bool)
    def createUser(self, real_name, login, password, confirm, admin):
        real_name, login = " ".join(real_name.split()), login.strip()
        if not real_name or any(c in real_name for c in ",:"):
            self.message.emit("Nom complet invalide")
            return
        if not re.fullmatch(r"[a-z_][a-z0-9_-]{0,31}", login):
            self.message.emit("Nom d'utilisateur : minuscules, chiffres, - et _ (sans espace ni accent)")
            return
        if len(password) < 8:
            self.message.emit("Mot de passe trop court (8 caractères au moins)")
            return
        if password != confirm:
            self.message.emit("Les deux mots de passe sont différents")
            return

        def work():
            code, out = self._accounts("/org/freedesktop/Accounts", "org.freedesktop.Accounts", "CreateUser", "ssi",
                                       login, real_name, "1" if admin else "0")
            if code != 0:
                return "Création refusée" + (" (ce nom existe déjà)" if "exists" in out.lower() else "")
            path = out.split()[-1].strip('"') if out.split() else ""
            # Mot de passe chiffré par openssl (lu sur l'entrée standard, jamais sur la ligne de commande)
            code, hashed = run(["openssl", "passwd", "-6", "-stdin"], input_text=password + "\n")
            if code != 0 or not hashed.strip().startswith("$6$") or not path:
                return "Utilisateur créé, mais sans mot de passe : définis-le avec l'outil KDE"
            ok = self._accounts(path, "org.freedesktop.Accounts.User", "SetPassword", "ss", hashed.strip(), "")[0] == 0
            return f"Utilisateur « {login} » créé" + ("" if ok else " (mot de passe non enregistré)")
        self._background("account", work, "account")

    def _accounts_call(self, method, value):
        path = self._user_path()
        if not path:
            return False
        return run(["busctl", "--system", "call", "org.freedesktop.Accounts", path, "org.freedesktop.Accounts.User",
                    method, "s", value], timeout=90)[0] == 0

    @Slot(str)
    def setRealName(self, name):
        name = " ".join(name.split())
        if not name or any(c in name for c in ",:\n"):
            self.message.emit("Nom invalide")
            return
        self._background("account", lambda: "Nom changé" if self._accounts_call("SetRealName", name)
                         else "Changement refusé", "account")

    @Slot(str)
    def setAvatar(self, path):
        if path and not os.path.isfile(path):
            return
        def work():
            ok = self._accounts_call("SetIconFile", path)
            # KDE lit aussi ~/.face.icon (écran de verrouillage, menu)
            face = os.path.join(HOME, ".face.icon")
            try:
                if os.path.islink(face) or os.path.isfile(face):
                    os.remove(face)
                if path:
                    shutil.copyfile(path, face)
            except OSError:
                pass
            return ("Photo changée" if path else "Photo retirée") if ok or path == "" else "Photo enregistrée pour KDE seulement"
        self._background("account", work, "account")

    @Slot(str, str, str)
    def changePassword(self, current, new, confirm):
        if not current or not new:
            self.message.emit("Remplis les trois champs")
            return
        if new != confirm:
            self.message.emit("Les deux nouveaux mots de passe sont différents")
            return
        self._background("account", lambda: change_password(current, new), "account")

    @Property("QVariantMap", notify=stateChanged)
    def style(self):
        return dict(self._style)

    @Property("QVariantList", constant=True)
    def accents(self):
        return [{"name": n, "color": c} for n, c in noth_style.ACCENTS]

    def _background(self, label, work, refresh):
        if self._busy:
            self.message.emit("Une opération est déjà en cours…")
            return
        self._busy = label
        self.busyChanged.emit()

        def go():
            try:
                text = work() or ""
            except Exception as err:  # noqa: BLE001 : toute erreur est montrée à l'utilisateur
                text = "Erreur : " + str(err)
            self._workDone.emit(refresh, text)

        threading.Thread(target=go, daemon=True).start()

    def _finish(self, refresh, text):
        self._busy = ""
        self.busyChanged.emit()
        if text:
            self.message.emit(text)
        if refresh:
            self.load(refresh)

    @Slot(str)
    def load(self, section):
        loader = getattr(self, "_load_" + section, None)
        data = loader() if loader else {}
        self._state = {**self._state, section: data}
        self.stateChanged.emit()

    # --- Wi-Fi -----------------------------------------------------------------------
    def _load_wifi(self):
        if not has("nmcli"):
            return {"available": False}
        _c, radio = run(["nmcli", "-t", "radio", "wifi"])
        enabled = radio.strip() == "enabled"
        nets, seen, current = [], set(), ""
        if enabled:
            _c, out = run(["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list"], timeout=10)
            for line in out.splitlines():
                f = split_nmcli(line)
                if len(f) < 4 or not f[1] or f[1] in seen:
                    continue
                seen.add(f[1])
                inuse = f[0].strip() == "*"
                if inuse:
                    current = f[1]
                nets.append({"ssid": f[1], "signal": int(f[2] or 0), "secure": f[3] not in ("", "--"), "active": inuse})
            nets.sort(key=lambda n: (not n["active"], -n["signal"]))
        _c, dev = run(["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"])
        wired = ""
        for line in dev.splitlines():
            f = split_nmcli(line)
            if len(f) >= 3 and f[0] == "ethernet" and f[1].startswith("connected"):
                wired = f[2] or "Câble"
        return {"available": True, "enabled": enabled, "current": current, "networks": nets[:30], "wired": wired}

    @Slot(bool)
    def wifiPower(self, on):
        self._background("wifi", lambda: (run(["nmcli", "radio", "wifi", "on" if on else "off"]), "")[1], "wifi")

    @Slot()
    def wifiScan(self):
        self._background("wifi", lambda: (run(["nmcli", "device", "wifi", "rescan"], timeout=20), "")[1], "wifi")

    @Slot(str, str)
    def wifiConnect(self, ssid, password):
        def work():
            if password:
                # Le mot de passe passe par l'entrée standard, pas par la ligne de commande
                code, out = run(["nmcli", "--ask", "device", "wifi", "connect", ssid], timeout=45, input_text=password + "\n")
            else:
                code, out = run(["nmcli", "device", "wifi", "connect", ssid], timeout=45)
            if code == 0:
                return f"Connecté à « {ssid} »"
            if "password" in out.lower() or "secrets" in out.lower() or "802-11-wireless-security" in out:
                return "Mot de passe requis ou incorrect"
            return "Connexion impossible"
        self._background("wifi", work, "wifi")

    @Slot()
    def wifiDisconnect(self):
        def work():
            _c, dev = run(["nmcli", "-t", "-f", "DEVICE,TYPE,STATE", "device"])
            for line in dev.splitlines():
                f = split_nmcli(line)
                if len(f) >= 3 and f[1] == "wifi" and f[2].startswith("connected"):
                    run(["nmcli", "device", "disconnect", f[0]])
            return "Wi-Fi déconnecté"
        self._background("wifi", work, "wifi")

    # --- Bluetooth -----------------------------------------------------------------------
    def _bt_list(self, kind):
        _c, out = run(["bluetoothctl", "devices", kind] if kind else ["bluetoothctl", "devices"])
        devs = []
        for line in out.splitlines():
            m = re.match(r"Device ([0-9A-F:]{17}) (.*)", line.strip())
            if m:
                devs.append({"mac": m.group(1), "name": m.group(2)})
        return devs

    def _load_bluetooth(self):
        if not has("bluetoothctl"):
            return {"available": False}
        code, show = run(["bluetoothctl", "show"])
        if code != 0 or "Controller" not in show:
            return {"available": False}
        powered = "Powered: yes" in show
        paired = self._bt_list("Paired") if powered else []
        connected = {d["mac"] for d in self._bt_list("Connected")} if powered else set()
        for d in paired:
            d["connected"] = d["mac"] in connected
        return {"available": True, "enabled": powered, "paired": paired, "found": self._state.get("bluetooth", {}).get("found", [])}

    @Slot(bool)
    def btPower(self, on):
        self._background("bluetooth", lambda: (run(["bluetoothctl", "power", "on" if on else "off"]), "")[1], "bluetooth")

    @Slot()
    def btScan(self):
        def work():
            before = {d["mac"] for d in self._bt_list("Paired")}
            run(["bluetoothctl", "--timeout", "10", "scan", "on"], timeout=20)
            found = [d for d in self._bt_list("") if d["mac"] not in before and not re.fullmatch(r"[0-9A-F-]{17}", d["name"])]
            bt = dict(self._state.get("bluetooth", {}))
            bt["found"] = found
            self._state = {**self._state, "bluetooth": bt}
            return f"{len(found)} appareil" + ("s" if len(found) > 1 else "") + " trouvé" + ("s" if len(found) > 1 else "")
        self._background("bluetooth", work, "bluetooth")

    @Slot(str)
    def btPair(self, mac):
        def work():
            code, _o = run(["bluetoothctl", "pair", mac], timeout=40)
            run(["bluetoothctl", "trust", mac])
            run(["bluetoothctl", "connect", mac], timeout=20)
            return "Appareil associé" if code == 0 else "Association impossible (l'appareil est-il en mode appairage ?)"
        self._background("bluetooth", work, "bluetooth")

    @Slot(str, bool)
    def btConnect(self, mac, on):
        def work():
            code, _o = run(["bluetoothctl", "connect" if on else "disconnect", mac], timeout=25)
            return ("Connecté" if on else "Déconnecté") if code == 0 else "L'appareil ne répond pas"
        self._background("bluetooth", work, "bluetooth")

    @Slot(str)
    def btRemove(self, mac):
        self._background("bluetooth", lambda: (run(["bluetoothctl", "remove", mac]), "Appareil oublié")[1], "bluetooth")

    # --- Appareils (KDE Connect) ---------------------------------------------------------
    def _load_devices(self):
        if not has("kdeconnect-cli"):
            return {"available": False}
        _c, names = run(["kdeconnect-cli", "-l", "--id-name-only"])
        _c, reach = run(["kdeconnect-cli", "-a", "--id-only"])
        _c, paired = run(["kdeconnect-cli", "-l", "--paired", "--id-only"])
        reachable = set(reach.split())
        paired_ids = set(paired.split())
        devs = []
        for line in names.splitlines():
            if " " not in line:
                continue
            dev_id, name = line.split(" ", 1)
            battery = -1
            if dev_id in reachable:
                code, out = run(["gdbus", "call", "--session", "--dest", "org.kde.kdeconnect",
                                 "--object-path", f"/modules/kdeconnect/devices/{dev_id}/battery",
                                 "--method", "org.freedesktop.DBus.Properties.Get",
                                 "org.kde.kdeconnect.device.battery", "charge"])
                m = re.search(r"<(-?\d+)>", out)
                battery = int(m.group(1)) if code == 0 and m else -1
            devs.append({"id": dev_id, "name": name, "reachable": dev_id in reachable,
                         "paired": dev_id in paired_ids, "battery": battery})
        return {"available": True, "devices": devs}

    @Slot(str, str)
    def deviceAction(self, dev_id, action):
        flags = {"ring": "--ring", "ping": "--ping", "pair": "--pair", "unpair": "--unpair"}
        if action == "app":
            spawn(["kdeconnect-app"])
            return
        if action not in flags:
            return
        texts = {"ring": "Le téléphone sonne", "ping": "Ping envoyé", "pair": "Demande d'association envoyée", "unpair": "Appareil dissocié"}
        self._background("devices", lambda: texts[action] if run(["kdeconnect-cli", flags[action], "-d", dev_id], timeout=15)[0] == 0
                         else "L'appareil ne répond pas", "devices")

    # --- Affichage -------------------------------------------------------------------------
    def _load_display(self):
        outputs = []
        if has("kscreen-doctor"):
            code, out = run(["kscreen-doctor", "-j"], timeout=10)
            try:
                for o in json.loads(out).get("outputs", []) if code == 0 else []:
                    if not o.get("connected"):
                        continue
                    # Une entrée par taille : le mode actuel s'il a cette taille, sinon la fréquence la plus haute
                    cur, by_size = str(o.get("currentModeId")), {}
                    for md in o.get("modes", []):
                        key = (md["size"]["width"], md["size"]["height"])
                        best = by_size.get(key)
                        if best is None or str(md["id"]) == cur or (str(best["id"]) != cur and md.get("refreshRate", 0) > best.get("refreshRate", 0)):
                            by_size[key] = md
                    modes = [{"id": str(md["id"]), "label": f"{w} × {h}", "current": str(md["id"]) == cur}
                             for (w, h), md in sorted(by_size.items(), key=lambda kv: -kv[0][0] * kv[0][1])]
                    outputs.append({"name": o.get("name", ""), "enabled": o.get("enabled", True),
                                    "scale": round(float(o.get("scale", 1)) * 100), "modes": modes[:8]})
            except (ValueError, KeyError, TypeError):
                pass
        brightness = -1
        if has("brightnessctl"):
            code, out = run(["brightnessctl", "-m", "--class=backlight"])
            m = re.search(r",(\d+)%,", out)
            if code == 0 and m:
                brightness = int(m.group(1))
        night = kread("kwinrc", "NightColor", "Active", "false") == "true"
        return {"outputs": outputs, "brightness": brightness, "night": night}

    @Slot(str, int)
    def setScale(self, output, percent):
        self._background("display", lambda: "Échelle appliquée" if run(["kscreen-doctor", f"output.{output}.scale.{percent / 100:g}"], timeout=15)[0] == 0
                         else "Échelle refusée par l'écran", "display")

    @Slot(str, str)
    def setMode(self, output, mode_id):
        self._background("display", lambda: "Résolution appliquée" if run(["kscreen-doctor", f"output.{output}.mode.{mode_id}"], timeout=15)[0] == 0
                         else "Résolution refusée par l'écran", "display")

    @Slot(int)
    def setBrightness(self, percent):
        run(["brightnessctl", "--class=backlight", "set", f"{max(1, min(100, percent))}%"])

    @Slot(bool)
    def setNight(self, on):
        kwrite("kwinrc", "NightColor", "Active", on)
        kwrite("kwinrc", "NightColor", "Mode", "Constant")
        run(["gdbus", "call", "--session", "--dest", "org.kde.KWin", "--object-path", "/KWin", "--method", "org.kde.KWin.reconfigure"])
        self.load("display")

    # --- Son ------------------------------------------------------------------------------
    def _pactl_list(self, kind):
        code, out = run(["pactl", "-f", "json", "list", kind])
        try:
            return json.loads(out) if code == 0 else []
        except ValueError:
            return []

    def _load_sound(self):
        if not has("pactl"):
            return {"available": False}

        def volume(target):
            _c, out = run(["pactl", f"get-{target}-volume", f"@DEFAULT_{target.upper()}@"])
            m = re.search(r"(\d+)%", out)
            return int(m.group(1)) if m else 0

        def muted(target):
            _c, out = run(["pactl", f"get-{target}-mute", f"@DEFAULT_{target.upper()}@"])
            return "yes" in out.lower() or "oui" in out.lower()

        _c, dsink = run(["pactl", "get-default-sink"])
        _c, dsource = run(["pactl", "get-default-source"])
        sinks = [{"name": s.get("name", ""), "label": s.get("description", s.get("name", "")),
                  "current": s.get("name") == dsink.strip()} for s in self._pactl_list("sinks")]
        sources = [{"name": s.get("name", ""), "label": s.get("description", s.get("name", "")),
                    "current": s.get("name") == dsource.strip()} for s in self._pactl_list("sources")
                   if not s.get("name", "").endswith(".monitor")]
        return {"available": True, "out": volume("sink"), "outMuted": muted("sink"), "in": volume("source"),
                "inMuted": muted("source"), "sinks": sinks, "sources": sources}

    @Slot(str, int)
    def setVolume(self, target, percent):
        run(["pactl", f"set-{target}-volume", f"@DEFAULT_{target.upper()}@", f"{max(0, min(150, percent))}%"])

    @Slot(str)
    def toggleMute(self, target):
        run(["pactl", f"set-{target}-mute", f"@DEFAULT_{target.upper()}@", "toggle"])
        self.load("sound")

    @Slot(str, str)
    def setDefault(self, target, name):
        run(["pactl", f"set-default-{target}", name])
        self.load("sound")

    # --- Fond d'écran ----------------------------------------------------------------------
    def _current_wallpaper(self):
        rc = os.path.join(CONF, "plasma-org.kde.plasma.desktop-appletsrc")
        try:
            with open(rc, encoding="utf-8") as f:
                text = f.read()
        except OSError:
            return ""
        m = re.findall(r"\[Wallpaper\]\[org\.kde\.image\]\[General\]\n(?:[^\[\n].*\n)*?Image=(.*)", text)
        return urllib.parse.unquote(m[-1].replace("file://", "")) if m else ""

    def _load_wallpaper(self):
        cands = []
        noth = os.path.join(DATA, "wallpapers", "NothOS", "contents", "images")
        for p in sorted(glob.glob(os.path.join(noth, "*.png")), key=os.path.getsize, reverse=True)[:1]:
            cands.append({"path": p, "label": "Noth OS"})
        pics = QStandardPaths.writableLocation(QStandardPaths.PicturesLocation)
        if not os.path.isdir(pics):
            pics = os.path.join(HOME, "Images")
        for p in sorted(glob.glob(os.path.join(pics, "*")), key=lambda p: -os.path.getmtime(p))[:18]:
            if p.lower().endswith((".png", ".jpg", ".jpeg", ".webp")):
                cands.append({"path": p, "label": os.path.splitext(os.path.basename(p))[0]})
        for d in sorted(glob.glob("/usr/share/wallpapers/*/contents/images")):
            imgs = sorted(glob.glob(os.path.join(d, "*")), key=os.path.getsize, reverse=True)
            if imgs and len(cands) < 36:
                cands.append({"path": imgs[0], "label": d.split("/")[4]})
        current = self._current_wallpaper()
        for c in cands:
            c["current"] = bool(current) and (os.path.realpath(c["path"]) == os.path.realpath(current)
                                              or os.path.dirname(os.path.dirname(c["path"])) in current)
        return {"items": cands, "lock": self._style.get("lockWallpaper", False)}

    @Slot(str)
    def setWallpaper(self, path):
        # Gardé dans style.json : remis après une mise à jour de Noth OS
        self._style["wallpaper"] = path
        noth_style.save(self._style)

        def work():
            if run(["plasma-apply-wallpaperimage", path], timeout=20)[0] != 0:
                return "Impossible d'appliquer ce fond"
            if self._style.get("lockWallpaper"):
                self._copy_lock(path)
            return "Fond d'écran appliqué"
        self._background("wallpaper", work, "wallpaper")

    def _copy_lock(self, path):
        os.makedirs(STATE, exist_ok=True)
        shutil.copyfile(path, os.path.join(STATE, "lock-wallpaper"))

    @Slot(bool)
    def setLockWallpaper(self, on):
        self._style["lockWallpaper"] = on
        noth_style.save(self._style)
        lock = os.path.join(STATE, "lock-wallpaper")
        if on:
            cur = self._current_wallpaper()
            if cur and os.path.isfile(cur):
                self._copy_lock(cur)
        elif os.path.exists(lock):
            os.remove(lock)
        self.load("wallpaper")

    # --- Apparence ---------------------------------------------------------------------------
    def _load_appearance(self):
        return {"theme": self._style["theme"],
                "animations": kread("kwinrc", "Plugins", "magiclampEnabled", "true") == "true"}

    def _set_style(self, restart_needed, **changes):
        self._style.update(changes)
        noth_style.save(self._style)
        self.stateChanged.emit()
        style = dict(self._style)

        def work():
            if noth_style.apply(restart=restart_needed, style=style) and restart_needed:
                return "Bureau redémarré pour appliquer le style"
            return ""
        self._background("appearance", work, "appearance")

    @Slot(str)
    def setTheme(self, theme):
        if theme in ("dark", "light", "auto"):
            noth_style.set_auto_timer(theme == "auto")
            self._set_style(False, theme=theme)

    @Slot(str)
    def setAccent(self, color):
        self._set_style(True, accent=color)

    @Slot(int)
    def setGlass(self, value):
        self._set_style(True, glass=max(10, min(90, int(value))))

    @Slot(bool)
    def setDotClock(self, on):
        self._set_style(True, dotClock=on)

    @Slot(bool)
    def setAnimations(self, on):
        self._style["animations"] = bool(on)
        noth_style.save(self._style)
        kwrite("kwinrc", "Plugins", "magiclampEnabled", on)
        kwrite("kwinrc", "Plugins", "scaleEnabled", on)
        run(["gdbus", "call", "--session", "--dest", "org.kde.KWin", "--object-path", "/KWin", "--method", "org.kde.KWin.reconfigure"])
        for e in ("magiclamp", "scale"):
            run(["gdbus", "call", "--session", "--dest", "org.kde.KWin", "--object-path", "/Effects",
                 "--method", "org.kde.kwin.Effects." + ("loadEffect" if on else "unloadEffect"), e])
        self.load("appearance")

    # --- Dock et bureau -------------------------------------------------------------------------
    def _load_dock(self):
        dock = self._style.get("dock", {})
        return {"magnification": dock.get("magnification", True), "autohide": dock.get("autohide", False),
                "widgets": dock.get("widgets", True), "city": dock.get("city", "Paris")}

    def _save_dock(self, **changes):
        d = dict(self._style.get("dock", {}))
        d.update(changes)
        self._style["dock"] = d
        noth_style.save(self._style)

    @Slot(bool)
    def setMagnification(self, on):
        self._save_dock(magnification=on)
        js = ('panels().forEach(function(p){p.widgets("org.nothos.dock").forEach(function(w){'
              'w.currentConfigGroup=["General"];w.writeConfig("magnification",%s);});});' % ("true" if on else "false"))
        self._background("dock", lambda: "" if plasma_script(js)[0] == 0 else "Réglage non appliqué", "dock")

    @Slot(bool)
    def setAutohide(self, on):
        self._save_dock(autohide=on)
        js = ('panels().forEach(function(p){if(p.widgets("org.nothos.dock").length){p.hiding="%s";}});'
              % ("dodgewindows" if on else "none"))
        self._background("dock", lambda: "" if plasma_script(js)[0] == 0 else "Réglage non appliqué", "dock")

    @Slot(bool)
    def setDesktopWidgets(self, on):
        self._save_dock(widgets=on)
        layout = os.path.join(STATE, "layout")

        def work():
            clear = os.path.join(layout, "noth-clear-desktop.js")
            add = os.path.join(layout, "noth-desktop.js")
            if not os.path.isfile(clear):
                return "Fichiers de disposition introuvables : relance install.sh"
            with open(clear, encoding="utf-8") as f:
                plasma_script(f.read())
            if on:
                with open(add, encoding="utf-8") as f:
                    plasma_script(f.read())
                city = self._style.get("dock", {}).get("cityData")
                if city:
                    self._apply_city(city)
            return "Widgets affichés" if on else "Widgets masqués"
        self._background("dock", work, "dock")

    def _apply_city(self, c):
        js = ('desktops().forEach(function(d){d.widgets().forEach(function(w){'
              'if(w.type==="org.nothos.column"||w.type==="org.nothos.weather"){w.currentConfigGroup=["General"];'
              'w.writeConfig("city",%s);w.writeConfig("latitude",%s);w.writeConfig("longitude",%s);}});});'
              % (json.dumps(c["name"]), json.dumps(str(c["lat"])), json.dumps(str(c["lon"]))))
        return plasma_script(js)[0] == 0

    @Slot(str)
    def setCity(self, name):
        name = name.strip()
        if not name:
            return

        def work():
            url = ("https://geocoding-api.open-meteo.com/v1/search?count=1&language=fr&format=json&name="
                   + urllib.parse.quote(name))
            try:
                with urllib.request.urlopen(url, timeout=10) as r:
                    res = json.load(r).get("results") or []
            except (OSError, ValueError):
                return "Pas de connexion : ville non trouvée"
            if not res:
                return f"Ville « {name} » introuvable"
            c = {"name": res[0]["name"], "lat": round(res[0]["latitude"], 4), "lon": round(res[0]["longitude"], 4)}
            self._save_dock(city=c["name"], cityData=c)
            return f"Météo : {c['name']}" if self._apply_city(c) else "Ville enregistrée (widgets introuvables)"
        self._background("dock", work, "dock")

    # --- Notifications -----------------------------------------------------------------------
    def _load_notifications(self):
        until = kread("plasmanotifyrc", "DoNotDisturb", "Until", "")
        pos = kread("plasmanotifyrc", "Notifications", "PopupPosition", "0")
        timeout = kread("plasmanotifyrc", "Notifications", "PopupTimeout", "5000")
        return {"dnd": bool(until) and until > "2026", "position": int(pos or 0), "timeout": int(timeout or 5000) // 1000}

    @Slot(bool)
    def setDnd(self, on):
        if on:
            kwrite("plasmanotifyrc", "DoNotDisturb", "Until", "2099-12-31T23:59:00")
        else:
            kwrite("plasmanotifyrc", "DoNotDisturb", "Until", delete=True)
        self.load("notifications")

    @Slot(int)
    def setPopupPosition(self, pos):
        kwrite("plasmanotifyrc", "Notifications", "PopupPosition", pos)
        self.load("notifications")

    @Slot(int)
    def setPopupTimeout(self, seconds):
        kwrite("plasmanotifyrc", "Notifications", "PopupTimeout", int(seconds) * 1000)
        self.load("notifications")

    # --- Batterie -------------------------------------------------------------------------------
    def _load_battery(self):
        info = {"present": False}
        if has("upower"):
            _c, devs = run(["upower", "-e"])
            bat = next((d for d in devs.split() if "BAT" in d), "")
            if bat:
                _c, out = run(["upower", "-i", bat])
                pct = re.search(r"percentage:\s*([\d.,]+)%", out)
                st = re.search(r"state:\s*(\S+)", out)
                tte = re.search(r"time to (empty|full):\s*(.+)", out)
                states = {"charging": "En charge", "discharging": "Sur batterie", "fully-charged": "Chargée",
                          "pending-charge": "Branchée", "unknown": "Inconnu"}
                info = {"present": True, "percent": int(float(pct.group(1).replace(",", "."))) if pct else 0,
                        "state": states.get(st.group(1), st.group(1)) if st else "",
                        "time": (("Vide dans " if tte.group(1) == "empty" else "Pleine dans ")
                                 + tte.group(2).strip().replace("hours", "h").replace("hour", "h").replace("minutes", "min")
                                 .replace("minute", "min").replace(".", ",")) if tte else ""}
        profiles, current = [], ""
        if has("powerprofilesctl"):
            _c, cur = run(["powerprofilesctl", "get"])
            current = cur.strip()
            _c, lst = run(["powerprofilesctl", "list"])
            found = re.findall(r"^\*?\s*([a-z-]+):\s*$", lst, re.M)
            labels = {"power-saver": "Économie", "balanced": "Équilibré", "performance": "Performance"}
            profiles = [{"id": p, "label": labels.get(p, p)} for p in ("power-saver", "balanced", "performance") if p in found]
        return {**info, "profiles": profiles, "profile": current}

    @Slot(str)
    def setProfile(self, profile):
        run(["powerprofilesctl", "set", profile])
        self.load("battery")

    # --- Confidentialité ------------------------------------------------------------------------
    def _load_privacy(self):
        return {"autolock": kread("kscreenlockerrc", "Daemon", "Autolock", "true") == "true",
                "timeout": int(kread("kscreenlockerrc", "Daemon", "Timeout", "5") or 5),
                "lockOnResume": kread("kscreenlockerrc", "Daemon", "LockOnResume", "true") == "true"}

    @Slot(bool)
    def setAutolock(self, on):
        kwrite("kscreenlockerrc", "Daemon", "Autolock", on)
        self.load("privacy")

    @Slot(int)
    def setLockTimeout(self, minutes):
        kwrite("kscreenlockerrc", "Daemon", "Timeout", int(minutes))
        self.load("privacy")

    @Slot(bool)
    def setLockOnResume(self, on):
        kwrite("kscreenlockerrc", "Daemon", "LockOnResume", on)
        self.load("privacy")

    @Slot()
    def clearRecent(self):
        xbel = os.path.join(DATA, "recently-used.xbel")
        try:
            with open(xbel, "w", encoding="utf-8") as f:
                f.write('<?xml version="1.0" encoding="UTF-8"?>\n<xbel version="1.0"\n'
                        '      xmlns:bookmark="http://www.freedesktop.org/standards/desktop-bookmarks"\n'
                        '      xmlns:mime="http://www.freedesktop.org/standards/shared-mime-info"\n></xbel>\n')
            self.message.emit("Historique des fichiers récents effacé")
        except OSError:
            self.message.emit("Impossible d'effacer l'historique")

    # --- Système ----------------------------------------------------------------------------------
    def _load_system(self):
        def read(path):
            try:
                with open(path, encoding="utf-8") as f:
                    return f.read()
            except OSError:
                return ""
        osr = dict(re.findall(r'^(\w+)="?([^"\n]*)"?', read("/etc/os-release"), re.M))
        cpu = re.search(r"model name\s*:\s*(.+)", read("/proc/cpuinfo"))
        mem = re.search(r"MemTotal:\s*(\d+)", read("/proc/meminfo"))
        _c, plasma = run(["plasmashell", "--version"])
        version = read(os.path.join(STATE, "version")).strip() or "—"
        try:
            du = shutil.disk_usage(HOME)
            disk = f"{round(du.used / 1e9)} Go utilisés sur {round(du.total / 1e9)} Go"
        except OSError:
            disk = "—"
        rows = [["Noth OS", version],
                ["Système", osr.get("PRETTY_NAME", platform.system())],
                ["Bureau", "Plasma " + plasma.strip().split()[-1] if plasma.strip() else "Plasma"],
                ["Noyau", platform.release()],
                ["Processeur", re.sub(r"\s+", " ", cpu.group(1)).strip() if cpu else platform.machine()],
                ["Mémoire", f"{round(int(mem.group(1)) / 1024 / 1024, 1)} Go".replace(".", ",") if mem else "—"],
                ["Stockage", disk]]
        return {"rows": rows, "hostname": platform.node()}

    @Slot(str)
    def openTool(self, tool):
        tools = {
            "advanced": ["systemsettings"],
            "users": ["systemsettings", "kcm_users"],
            "updates": ["plasma-discover", "--mode", "update"],
            "update-noth": ["konsole", "--hold", "-e", "bash", "-lc",
                            "if [ -x ~/.local/bin/noth-update ]; then ~/.local/bin/noth-update; "
                            "else cd ~/noth-os && git pull && bash install.sh; fi"],
            "kdeconnect": ["kdeconnect-app"],
            "printers": ["systemsettings", "kcm_printer_manager"],
            "datetime": ["systemsettings", "kcm_clock"],
            "keyboard": ["systemsettings", "kcm_keyboard"],
        }
        if tool in tools and not spawn(tools[tool]):
            self.message.emit("Outil introuvable")

    @Slot(str)
    def setHostname(self, name):
        name = name.strip()
        if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9-]{0,62}", name):
            self.message.emit("Nom invalide (lettres, chiffres et tirets)")
            return
        self._background("system", lambda: "Nom de l'ordinateur changé" if run(["hostnamectl", "set-hostname", name], timeout=60)[0] == 0
                         else "Changement refusé", "system")


def main():
    os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("Réglages")
    app.setOrganizationName("Noth OS")
    app.setDesktopFileName("org.nothos.settings")
    app.setWindowIcon(QIcon.fromTheme("preferences-system"))

    fonts = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(HERE))), "theme", "fonts")
    if os.path.isdir(fonts):
        for root, _dirs, names in os.walk(fonts):
            for n in names:
                if n.endswith(".ttf"):
                    QFontDatabase.addApplicationFont(os.path.join(root, n))

    engine = QQmlApplicationEngine(app)   # créé en premier : détruit avant la logique
    settings = Settings(sys.argv[1] if len(sys.argv) > 1 else "")
    settings.setParent(app)
    engine.rootContext().setContextProperty("settings", settings)
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, "Main.qml")))
    if not engine.rootObjects():
        return 1
    code = app.exec()
    engine.deleteLater()
    return code


if __name__ == "__main__":
    sys.exit(main())
