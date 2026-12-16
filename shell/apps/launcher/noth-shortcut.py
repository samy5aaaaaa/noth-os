#!/usr/bin/env python3
"""Noth OS — donne Méta+Espace et Alt+Espace au lanceur, tout de suite et pour de bon.

Le service des raccourcis de KDE (kglobalaccel, dans KWin) garde les raccourcis en mémoire et réécrit
kglobalshortcutsrc à la déconnexion : modifier le fichier ne suffit donc pas. On passe par son
interface D-Bus, comme le module « Raccourcis » des réglages KDE :
  1. le composant « org.nothos.noth-launcher.desktop » (fichier dans ~/.local/share/applications :
     KDE ne lance que les .desktop rangés dans un dossier d'applications) est enregistré ;
  2. les touches sont retirées à l'action qui les tient (KRunner) ;
  3. elles sont données au lanceur. kglobalaccel les enregistre lui-même dans sa configuration.
Usage : noth-shortcut.py [--remove]   (--remove : rend Alt+Espace à KRunner)
"""
import ast
import re
import subprocess
import sys

DEST = ["--session", "--dest", "org.kde.kglobalaccel", "--object-path", "/kglobalaccel"]
IFACE = "org.kde.KGlobalAccel."
OURS = ["org.nothos.noth-launcher.desktop", "_launch", "Lanceur", "Ouvrir le lanceur"]
# Ancienne entrée (v0.10.1, rangée dans ~/.local/share/kglobalaccel : refusée au lancement par KDE)
OLD = ["org.nothos.launcher.desktop", "_launch", "Lanceur", "Ouvrir le lanceur"]
KRUNNER = ["org.kde.krunner.desktop", "_launch", "KRunner", "KRunner"]
ALT, META, SPACE = 0x08000000, 0x10000000, 0x20
KEYS = [META | SPACE, ALT | SPACE]


def gdbus(method, *args):
    r = subprocess.run(["gdbus", "call", *DEST, "--method", IFACE + method, *args],
                       capture_output=True, text=True, timeout=10)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip() or method)
    return parse(r.stdout)


def parse(text):
    """Texte GVariant de gdbus → valeurs Python (« @as [] », « uint32 2 »… simplifiés)."""
    text = re.sub(r"@[a-z(){}]+ ", "", text.strip())
    text = re.sub(r"\b(?:u?int(?:16|32|64)|byte|objectpath|signature) ", "", text)
    text = text.replace("true", "True").replace("false", "False")
    return ast.literal_eval(text) if text else ()


def gv_strings(items):
    return "[" + ", ".join("'" + s.replace("\\", "\\\\").replace("'", "\\'") + "'" for s in items) + "]"


def gv_keys(keys):
    """Liste de raccourcis a(ai) : chaque raccourci est une suite de 4 touches (0 = rien)."""
    return "[" + ", ".join("([%d, 0, 0, 0],)" % k for k in keys) + "]" if keys else "@a(ai) []"


def holder(key):
    out = gdbus("actionList", "([%d, 0, 0, 0],)" % key)
    ids = out[0] if out else []
    return list(ids) if ids and ids[0] else None


def keys_of(action):
    out = gdbus("shortcutKeys", gv_strings(action))
    return [seq[0][0] for seq in (out[0] if out else []) if seq and seq[0] and seq[0][0]]


def forget_old():
    """Retire l'ancienne entrée : ses touches, puis l'entrée elle-même."""
    try:
        if keys_of(OLD):
            gdbus("setForeignShortcutKeys", gv_strings(OLD), gv_keys([]))
        gdbus("unregister", OLD[0], OLD[1])
    except RuntimeError:
        pass


def main(argv):
    remove = "--remove" in argv
    forget_old()
    if remove:
        gdbus("setForeignShortcutKeys", gv_strings(OURS), gv_keys([]))
        current = keys_of(KRUNNER)
        if ALT | SPACE not in current:
            gdbus("setForeignShortcutKeys", gv_strings(KRUNNER), gv_keys([ALT | SPACE] + current))
        print("Alt+Espace rendu à KRunner")
        return 0
    gdbus("doRegister", gv_strings(OURS))                  # crée le composant s'il n'existe pas
    for key in KEYS:
        other = holder(key)
        if other and other[0] != OURS[0]:
            rest = [k for k in keys_of(other) if k not in KEYS]
            gdbus("setForeignShortcutKeys", gv_strings(other), gv_keys(rest))
            print(f"Touche retirée à : {other[2] or other[0]}")
    gdbus("setForeignShortcutKeys", gv_strings(OURS), gv_keys(KEYS))
    got = keys_of(OURS)
    ok = all(k in got for k in KEYS)
    print("Méta+Espace et Alt+Espace ouvrent le lanceur" if ok else f"Raccourcis obtenus : {got}")
    return 0 if ok else 2


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv))
    except (RuntimeError, OSError, subprocess.SubprocessError, ValueError, SyntaxError) as e:
        print(f"Service des raccourcis injoignable : {e}", file=sys.stderr)
        sys.exit(1)
