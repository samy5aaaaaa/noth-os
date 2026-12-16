#!/usr/bin/env python3
"""Noth OS — dernière notification du téléphone (KDE Connect), pour l'écran de verrouillage.

Sortie (une ligne) : « none », ou « id<TAB>application<TAB>expéditeur<TAB>appareil ».
Le contenu du message n'est jamais lu : il reste masqué jusqu'au déverrouillage.
"""
import json
import shutil
import subprocess


def run(args):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=4).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def busctl(*args):
    out = run(["busctl", "--user", "--json=short", *args])
    try:
        return json.loads(out)["data"]
    except (ValueError, KeyError, TypeError):
        return None


def clean(text):
    return " ".join(str(text or "").replace("\t", " ").split())


def main():
    if not shutil.which("kdeconnect-cli") or not shutil.which("busctl"):
        return "none"
    for line in run(["kdeconnect-cli", "-a", "--id-name-only"]).splitlines():
        if " " not in line:
            continue
        dev_id, dev_name = line.split(" ", 1)
        base = f"/modules/kdeconnect/devices/{dev_id}/notifications"
        ids = busctl("call", "org.kde.kdeconnect", base, "org.kde.kdeconnect.device.notifications", "activeNotifications")
        if not ids or not ids[0]:
            continue
        nid = ids[0][-1]
        iface = "org.kde.kdeconnect.device.notifications.notification"
        path = f"{base}/{nid}"
        app = busctl("get-property", "org.kde.kdeconnect", path, iface, "appName")
        title = busctl("get-property", "org.kde.kdeconnect", path, iface, "title")
        return "\t".join([clean(nid), clean(app), clean(title), clean(dev_name)])
    return "none"


if __name__ == "__main__":
    print(main())
