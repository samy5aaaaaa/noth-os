#!/usr/bin/env python3
"""Noth OS — style du système (couleur d'accent, transparence, police à points, thème clair / sombre).

Les réglages sont dans ~/.config/noth-os/style.json. Pour les appliquer, on repart des copies d'origine
préparées par install.sh (~/.local/share/noth-os/build) et on réécrit les fichiers installés :
widgets et dock (~/.local/share/plasma/plasmoids), écran de verrouillage, applis Noth OS.
Les widgets n'étant relus qu'au démarrage du bureau, plasmashell est redémarré si besoin.

Usage : noth-style apply [--no-restart] | noth-style theme-auto | noth-style restore | noth-style relayout L H

« restore » remet les choix de Réglages qui vivent dans Plasma (dock, widgets du bureau, ville de la météo,
fond d'écran, animations) après une réinstallation de la barre du haut et du dock.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
DATA = os.environ.get("XDG_DATA_HOME") or os.path.join(HOME, ".local", "share")
CONF = os.environ.get("XDG_CONFIG_HOME") or os.path.join(HOME, ".config")
STATE = os.path.join(DATA, "noth-os")
BUILD = os.path.join(STATE, "build")
STYLE_FILE = os.path.join(CONF, "noth-os", "style.json")

DEFAULT_ACCENT = "#E3242B"
ACCENTS = [("Rouge", "#E3242B"), ("Blanc", "#F2F2F2"), ("Orange", "#FF6A00"), ("Bleu", "#3D7BFF")]
DEFAULTS = {"accent": DEFAULT_ACCENT, "glass": 40, "dotClock": True, "theme": "dark", "lockWallpaper": False,
            # Choix gardés d'une mise à jour à l'autre : dock et bureau, fond d'écran, animations
            "dock": {}, "wallpaper": "", "animations": True}

# Où se trouvent les copies d'origine et leurs copies installées
TARGETS = [
    # (dossier d'origine dans build, dossier installé)
    ("lockscreen", os.path.join(DATA, "plasma", "shells", "org.nothos.desktop")),
    ("apps/files", os.path.join(STATE, "apps", "files")),
    ("apps/settings", os.path.join(STATE, "apps", "settings")),
    # Thème Kvantum (menus et fenêtres KDE) : l'accent rouge y est aussi remplacé
    ("kvantum", os.path.join(CONF, "Kvantum", "NothOS")),
    # Icônes Noth OS : le point rouge prend aussi l'accent
    ("icons", os.path.join(DATA, "icons", "NothOS")),
]
PATCHED_EXT = (".qml", ".svg", ".kvconfig")
GLASS_RE = re.compile(r"(40 / 255, 40 / 255, 40 / 255, )0\.40?\)")
ACCENT_RE = re.compile(re.escape(DEFAULT_ACCENT), re.IGNORECASE)


def load():
    style = dict(DEFAULTS)
    try:
        with open(STYLE_FILE, encoding="utf-8") as f:
            data = json.load(f)
        if isinstance(data, dict):
            style.update({k: v for k, v in data.items() if k in DEFAULTS})
    except (OSError, ValueError):
        pass
    if not re.fullmatch(r"#[0-9A-Fa-f]{6}", str(style["accent"])):
        style["accent"] = DEFAULT_ACCENT
    try:
        style["glass"] = max(10, min(90, int(style["glass"])))
    except (TypeError, ValueError):
        style["glass"] = 40
    style["dock"] = dict(style["dock"]) if isinstance(style["dock"], dict) else {}
    if not isinstance(style["wallpaper"], str):
        style["wallpaper"] = ""
    style["animations"] = style["animations"] is not False
    return style


def save(style):
    os.makedirs(os.path.dirname(STYLE_FILE), exist_ok=True)
    tmp = STYLE_FILE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(style, f, indent=2)
    os.replace(tmp, STYLE_FILE)


def patch_text(text, rel, style):
    text = ACCENT_RE.sub(style["accent"].upper(), text)
    text = GLASS_RE.sub(lambda m: m.group(1) + f"{style['glass'] / 100:.2f})", text)
    if not style["dotClock"] and rel.endswith(os.path.join("org.nothos.menuclock", "contents", "ui", "main.qml")):
        text = text.replace('font.family: "Doto"', 'font.family: "Space Grotesk"')
        text = text.replace("font.weight: Font.Black", "font.weight: Font.Medium")
    return text


def patch_tree(src, dst, style, label):
    """Réécrit dans dst les fichiers QML de src (copie d'origine) une fois adaptés. Rend True si quelque chose a changé."""
    changed = False
    if not os.path.isdir(src) or not os.path.isdir(dst):
        return False
    for root, _dirs, names in os.walk(src):
        for n in names:
            if not n.endswith(PATCHED_EXT):
                continue
            s = os.path.join(root, n)
            rel = os.path.relpath(s, src)
            d = os.path.join(dst, rel)
            if not os.path.isfile(d):
                continue
            with open(s, encoding="utf-8") as f:
                new = patch_text(f.read(), os.path.join(label, rel), style)
            with open(d, encoding="utf-8") as f:
                old = f.read()
            if new != old:
                with open(d, "w", encoding="utf-8") as f:
                    f.write(new)
                changed = True
    return changed


def run(cmd, **kw):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=kw.pop("timeout", 20), **kw)
    except (OSError, subprocess.SubprocessError):
        return None


def current_scheme():
    r = run(["kreadconfig6", "--file", "kdeglobals", "--group", "General", "--key", "ColorScheme"])
    return r.stdout.strip() if r else ""


def apply_theme(style):
    theme = style["theme"]
    if theme == "auto":
        hour = time.localtime().tm_hour
        theme = "light" if 7 <= hour < 19 else "dark"
    scheme = "NothOS" if theme == "dark" else "BreezeLight"
    if current_scheme() != scheme:
        run(["plasma-apply-colorscheme", scheme])
    # Couleur d'accent des applis KDE
    run(["plasma-apply-colorscheme", "--accent-color", style["accent"]])
    # Menus et fenêtres KDE : thème Kvantum Noth OS en sombre, Breeze en clair
    if kvantum_ready():
        want = "kvantum" if theme == "dark" else "Breeze"
        r = run(["kreadconfig6", "--file", "kdeglobals", "--group", "KDE", "--key", "widgetStyle"])
        if not r or r.stdout.strip() != want:
            run(["kwriteconfig6", "--file", "kdeglobals", "--group", "KDE", "--key", "widgetStyle", want])


def kvantum_ready():
    """Le moteur Kvantum (paquet Fedora « kvantum ») et le thème Noth OS sont-ils installés ?"""
    import glob
    engine = any(glob.glob(pattern) for pattern in (
        "/usr/lib64/qt6/plugins/styles/*kvantum*", "/usr/lib/qt6/plugins/styles/*kvantum*",
        "/usr/lib/*/qt6/plugins/styles/*kvantum*"))
    return engine and os.path.isfile(os.path.join(CONF, "Kvantum", "NothOS", "NothOS.kvconfig"))


def set_auto_timer(enabled):
    """Thème automatique : un minuteur systemd vérifie l'heure toutes les 15 minutes."""
    units = os.path.join(CONF, "systemd", "user")
    service = os.path.join(units, "noth-theme-auto.service")
    timer = os.path.join(units, "noth-theme-auto.timer")
    if enabled:
        os.makedirs(units, exist_ok=True)
        tool = os.path.join(HOME, ".local", "bin", "noth-style")
        with open(service, "w", encoding="utf-8") as f:
            f.write(f"[Unit]\nDescription=Noth OS : thème clair le jour, sombre la nuit\n\n"
                    f"[Service]\nType=oneshot\nExecStart={tool} theme-auto\n")
        with open(timer, "w", encoding="utf-8") as f:
            f.write("[Unit]\nDescription=Noth OS : thème automatique\n\n[Timer]\nOnStartupSec=30s\n"
                    "OnCalendar=*:0/15\nPersistent=true\n\n[Install]\nWantedBy=timers.target\n")
        run(["systemctl", "--user", "daemon-reload"])
        run(["systemctl", "--user", "enable", "--now", "noth-theme-auto.timer"])
    else:
        if os.path.exists(timer):
            run(["systemctl", "--user", "disable", "--now", "noth-theme-auto.timer"])
        for p in (service, timer):
            if os.path.exists(p):
                os.remove(p)
        run(["systemctl", "--user", "daemon-reload"])


def restart_shell():
    # Cache du code compilé des widgets : vidé pour que les widgets modifiés soient relus
    shutil.rmtree(os.path.join(HOME, ".cache", "plasmashell", "qmlcache"), ignore_errors=True)
    r = run(["systemctl", "--user", "restart", "plasma-plasmashell.service"], timeout=30)
    if r is None or r.returncode != 0:
        subprocess.Popen(["sh", "-c", "kquitapp6 plasmashell; sleep 2; kstart plasmashell"],
                         start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def apply(restart=True, style=None):
    style = style or load()
    widgets_changed = False
    if os.path.isdir(BUILD):
        for name in sorted(os.listdir(BUILD)):
            if name.startswith("org.nothos."):
                if patch_tree(os.path.join(BUILD, name), os.path.join(DATA, "plasma", "plasmoids", name), style, name):
                    widgets_changed = True
    for src, dst in TARGETS:
        if patch_tree(os.path.join(BUILD, src), dst, style, src) and src == "icons":
            # Les applis gardent les icônes en cache : on le vide pour qu'elles prennent le nouvel accent
            try:
                os.remove(os.path.join(HOME, ".cache", "icon-cache.kcache"))
            except OSError:
                pass
    apply_theme(style)
    if widgets_changed and restart:
        restart_shell()
    return widgets_changed


def plasma_script(js):
    return run(["gdbus", "call", "--session", "--dest", "org.kde.plasmashell", "--object-path", "/PlasmaShell",
                "--method", "org.kde.PlasmaShell.evaluateScript", js], timeout=15)


def kwin_effect(name, on):
    run(["gdbus", "call", "--session", "--dest", "org.kde.KWin", "--object-path", "/Effects",
         "--method", "org.kde.kwin.Effects." + ("loadEffect" if on else "unloadEffect"), name])


def restore(style=None):
    """Remet les choix de Réglages après une réinstallation (le bureau doit être démarré)."""
    style = style or load()
    dock = style["dock"]
    done = []
    wp = style["wallpaper"]
    if wp and os.path.exists(wp):
        run(["plasma-apply-wallpaperimage", wp], timeout=20)
        done.append("fond d'écran")
    if not style["animations"]:
        for e in ("magiclamp", "scale"):
            run(["kwriteconfig6", "--file", "kwinrc", "--group", "Plugins", "--key", e + "Enabled", "false"])
            kwin_effect(e, False)
        done.append("animations")
    if "magnification" in dock:
        plasma_script('panels().forEach(function(p){p.widgets("org.nothos.dock").forEach(function(w){'
                      'w.currentConfigGroup=["General"];w.writeConfig("magnification",%s);});});'
                      % ("true" if dock["magnification"] else "false"))
        done.append("grossissement du dock")
    if dock.get("autohide"):
        plasma_script('panels().forEach(function(p){if(p.widgets("org.nothos.dock").length){p.hiding="dodgewindows";}});')
        done.append("masquage du dock")
    if dock.get("widgets") is False:
        clear = os.path.join(STATE, "layout", "noth-clear-desktop.js")
        if os.path.isfile(clear):
            with open(clear, encoding="utf-8") as f:
                plasma_script(f.read())
            done.append("widgets du bureau masqués")
    if restore_city(style):
        done.append("ville " + dock["cityData"]["name"])
    return done


RELAYOUT_STAMP = os.path.join(STATE, "relayout.json")


def relayout(size):
    """Repose les deux colonnes de widgets (appelé par une colonne qui se trouve mal placée).

    Garde-fous : rien si les widgets sont masqués dans Réglages, au plus 3 essais par résolution
    en 10 minutes et un essai toutes les 30 s, pour ne jamais tourner en boucle."""
    style = load()
    if style["dock"].get("widgets") is False:
        return "widgets masqués"
    now = time.time()
    try:
        with open(RELAYOUT_STAMP, encoding="utf-8") as f:
            stamp = json.load(f)
    except (OSError, ValueError):
        stamp = {}
    if now - stamp.get("last", 0) < 30:
        return "déjà fait il y a moins de 30 s"
    tries = stamp.get("tries", 0) if stamp.get("size") == size and now - stamp.get("first", 0) < 600 else 0
    if tries >= 3:
        return "abandon : 3 essais pour cette résolution"
    first = stamp.get("first", now) if tries else now
    os.makedirs(STATE, exist_ok=True)
    with open(RELAYOUT_STAMP, "w", encoding="utf-8") as f:
        json.dump({"size": size, "tries": tries + 1, "first": first, "last": now}, f)
    layout = os.path.join(STATE, "layout")
    scripts = [os.path.join(layout, n) for n in ("noth-clear-desktop.js", "noth-desktop.js")]
    if not all(os.path.isfile(p) for p in scripts):
        return "fichiers de disposition introuvables"
    time.sleep(1)
    for p in scripts:
        with open(p, encoding="utf-8") as f:
            plasma_script(f.read())
        time.sleep(1)
    # La ville de la météo est une option des widgets : on la remet
    restore_city(style)
    return "colonnes reposées"


def restore_city(style):
    c = style["dock"].get("cityData")
    if isinstance(c, dict) and {"name", "lat", "lon"} <= c.keys():
        plasma_script('desktops().forEach(function(d){d.widgets().forEach(function(w){'
                      'if(w.type==="org.nothos.column"||w.type==="org.nothos.weather"){w.currentConfigGroup=["General"];'
                      'w.writeConfig("city",%s);w.writeConfig("latitude",%s);w.writeConfig("longitude",%s);}});});'
                      % (json.dumps(c["name"]), json.dumps(str(c["lat"])), json.dumps(str(c["lon"]))))
        return True
    return False


def main(argv):
    if len(argv) > 1 and argv[1] == "theme-auto":
        style = load()
        if style["theme"] == "auto":
            apply_theme(style)
        return 0
    if len(argv) > 1 and argv[1] == "apply":
        changed = apply(restart="--no-restart" not in argv)
        print("Style Noth OS appliqué" + (" (bureau redémarré)" if changed and "--no-restart" not in argv else ""))
        return 0
    if len(argv) > 1 and argv[1] == "relayout":
        # La colonne qui appelle va être supprimée puis recréée : on travaille détaché d'elle
        if "--now" not in argv:
            subprocess.Popen([sys.executable, os.path.abspath(__file__), *argv[1:], "--now"],
                             start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return 0
        size = "x".join(a for a in argv[2:4] if a.isdigit()) or "?"
        print(relayout(size))
        return 0
    if len(argv) > 1 and argv[1] == "restore":
        done = restore()
        print("Réglages remis : " + (", ".join(done) if done else "rien à remettre"))
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
