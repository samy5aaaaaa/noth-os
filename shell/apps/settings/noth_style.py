#!/usr/bin/env python3
"""Noth OS — style du système (couleur d'accent, transparence, police à points, thème clair / sombre).

Les réglages sont dans ~/.config/noth-os/style.json. Pour les appliquer, on repart des copies d'origine
préparées par install.sh (~/.local/share/noth-os/build) et on réécrit les fichiers installés :
widgets et dock (~/.local/share/plasma/plasmoids), écran de verrouillage, applis Noth OS.
Les widgets n'étant relus qu'au démarrage du bureau, plasmashell est redémarré si besoin.

Usage : noth-style apply [--no-restart] | noth-style theme-auto | noth-style restore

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
]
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
            if not n.endswith(".qml"):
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
        patch_tree(os.path.join(BUILD, src), dst, style, src)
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
    c = dock.get("cityData")
    if isinstance(c, dict) and {"name", "lat", "lon"} <= c.keys():
        plasma_script('desktops().forEach(function(d){d.widgets().forEach(function(w){'
                      'if(w.type==="org.nothos.column"||w.type==="org.nothos.weather"){w.currentConfigGroup=["General"];'
                      'w.writeConfig("city",%s);w.writeConfig("latitude",%s);w.writeConfig("longitude",%s);}});});'
                      % (json.dumps(c["name"]), json.dumps(str(c["lat"])), json.dumps(str(c["lon"]))))
        done.append("ville " + c["name"])
    return done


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
    if len(argv) > 1 and argv[1] == "restore":
        done = restore()
        print("Réglages remis : " + (", ".join(done) if done else "rien à remettre"))
        return 0
    print(__doc__)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
