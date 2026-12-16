#!/usr/bin/env python3
"""Noth OS — génère les icônes du thème d'icônes « NothOS » (theme/icon-theme/NothOS).

Deux familles, sur une grille de 24 px :
- apps/       : tuile arrondie comme le dock (apps/16 et apps/22 : le dessin seul, pour les menus) (blanche, rouge, noire ou verre) avec le même dessin au trait ;
- places/, preferences/, devices/, mimetypes/ : dessin au trait de la couleur du texte (s'adapte au
  thème clair / sombre grâce à la feuille de style « current-color-scheme » de KDE) et un point rouge.
Ces icônes remplacent les icônes colorées de Fedora / Breeze dans les menus, Dolphin, Réglages KDE…
Usage : python3 tools/gen_icons.py
"""
import os
import shutil

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "theme", "icon-theme", "NothOS")
ACCENT = "#E3242B"   # remplacé par l'accent choisi dans Réglages (noth-style)

# --- Dessins au trait (24 × 24, trait 1.8, bouts ronds) : les mêmes que le dock ---------------------
G = {
    "folder": "M3 6.5A1.5 1.5 0 0 1 4.5 5H9l2 2.5h8.5A1.5 1.5 0 0 1 21 9v9.5a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18.5z",
    "settings": "M9 12a3 3 0 1 0 6 0a3 3 0 1 0-6 0M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9 7 7M17 17l2.1 2.1M4.9 19.1 7 17M17 7l2.1-2.1",
    "music": "M9 18V5l11-2v13M3 18a3 3 0 1 0 6 0a3 3 0 1 0-6 0M14 16a3 3 0 1 0 6 0a3 3 0 1 0-6 0",
    "terminal": "m5 8 4 4-4 4M12 17h7",
    "globe": "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M3 12h18M12 3c2.5 2.8 2.5 15.2 0 18M12 3c-2.5 2.8-2.5 15.2 0 18",
    "doc": "M7 3h10a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 8h6M9 12h6M9 16h3",
    "camera": "M4 8h3l2-3h6l2 3h3v11H4zM8.5 13a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0",
    "bag": "M5 8h14l-1 12H6zM9 8V6a3 3 0 0 1 6 0v2",
    "image": "M4 5h16v14H4zM4 16l5-5 4 4 2.5-2.5L20 17",
    "disk-usage": "M4 12a8 8 0 1 0 16 0a8 8 0 1 0-16 0M12 4v8l6.5 4.5",
    "display": "M3 5h18v11H3zM9 20h6M12 16v4",
    "archive": "M4 8h16v12H4zM3 4h18v4H3zM10 12h4",
    "crop": "M7 3v14h14M3 7h14v14",
    "calculator": "M6 3h12v18H6zM9 7h6M9 12h.01M12 12h.01M15 12h.01M9 16h.01M12 16h.01M15 16h.01",
    "phone": "M8 2h8a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zM11 18h2",
    "pulse": "M3 12h4l3-7 4 14 3-7h4",
    "info": "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M12 11v6",
    "help": "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .9-1 1.7",
    "home": "M3 11l9-7 9 7M5 9.5V20h14V9.5M10 20v-6h4v6",
    "trash": "M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3",
    "harddisk": "M3 13l2.5-8h13L21 13v6H3zM3 13h18",
    "usb": "M7 3h10v7H7zM5 10h14v11H5zM10 6h.01M14 6h.01",
    "optical": "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M10 12a2 2 0 1 0 4 0a2 2 0 1 0-4 0",
    "network": "M9 3h6v5H9zM12 8v4M4 12h16M4 12v4M20 12v4M12 12v4M2 16h4v5H2zM10 16h4v5h-4zM18 16h4v5h-4z",
    "palette": "M12 3a9 9 0 1 0 0 18c1 0 1.5-.8 1.5-1.5 0-.4-.2-.8-.4-1.1-.3-.3-.4-.7-.4-1.1 0-.8.7-1.5 1.5-1.5H16a5 5 0 0 0 5-5c0-4.3-4-7.8-9-7.8zM7.5 11.5h.01M10 7.5h.01M14.5 7.5h.01",
    "bell": "M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 20.5a2 2 0 0 0 4 0",
    "sound": "M4 9h4l5-4v14l-5-4H4zM16 9a4 4 0 0 1 0 6M18.5 6.5a7.5 7.5 0 0 1 0 11",
    "bluetooth": "M7 7l10 10-5 4V3l5 4L7 17",
    "power": "M12 3v9M7 6.3a8 8 0 1 0 10 0",
    "reboot": "M19.5 12a7.5 7.5 0 1 1-2.2-5.3M19.5 4v4h-4",
    "logout": "M10 4H6a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h4M15 8l4 4-4 4M19 12H9",
    "moon": "M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z",
    "wifi": "M2 9a15 15 0 0 1 20 0M5.5 12.5a10 10 0 0 1 13 0M9 16a5 5 0 0 1 6 0",
    "user": "M8 8a4 4 0 1 0 8 0a4 4 0 1 0-8 0M4 21a8 8 0 0 1 16 0",
    "users": "M5 8a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0M2 20a6.5 6.5 0 0 1 13 0M15.5 4.6a3.5 3.5 0 0 1 0 6.8M17.5 13.6A6.5 6.5 0 0 1 22 20",
    "keyboard": "M3 6h18v12H3zM7 10h.01M11 10h.01M15 10h.01M17 10h.01M7 14h10",
    "mouse": "M7 9a5 5 0 0 1 10 0v6a5 5 0 0 1-10 0zM12 4v5",
    "font": "M5 20l7-16 7 16M8 14h8",
    "accessibility": "M5 8l7 2 7-2M12 10v4l-3 7M12 14l3 7",
    "lock": "M6 11h12v10H6zM8.5 11V7.5a3.5 3.5 0 0 1 7 0V11",
    "clock": "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M12 7v5l3.5 2",
    "battery": "M3 8h15v8H3zM21 11v2",
    "printer": "M7 9V3h10v6M5 9h14v8h-3M8 17H5V9M8 14h8v7H8z",
    "window": "M3 5h18v14H3zM3 9h18",
    "video": "M3 6h13v12H3zM16 10l5-3v10l-5-3",
    "download": "M12 4v11M7.5 10.5 12 15l4.5-4.5M5 20h14",
    "grid": "M5 5h.01M12 5h.01M19 5h.01M5 12h.01M12 12h.01M19 12h.01M5 19h.01M12 19h.01M19 19h.01",
}

# Point rouge (cx, cy, r) de chaque dessin au trait : la touche Noth OS
DOT = {
    "image": (15.5, 9, 1.6), "disk-usage": (12, 12, 1.6), "info": (12, 7.5, 1.3), "help": (12, 17, 1.3),
    "wifi": (12, 19.5, 1.4), "harddisk": (17, 16, 1.3), "optical": (12, 12, 0.9), "bell": (17.5, 6, 1.6),
    "user": (18.5, 5, 1.5), "users": (21, 4, 1.3), "settings": (12, 12, 1.2), "palette": (9, 15.5, 1.4),
    "display": (17.5, 8, 1.3), "lock": (12, 16, 1.4), "clock": (12, 12, 1.2), "battery": (6, 12, 1.2),
    "accessibility": (12, 5, 1.6), "power": (19, 4.5, 1.3), "reboot": (12, 12, 1.4), "logout": (6.5, 12, 0), "moon": (18, 5, 1.2), "bluetooth": (18.5, 4.5, 1.2),
    "sound": (20.5, 3.5, 1.2), "keyboard": (20, 3.5, 1.2), "mouse": (12, 6.5, 1.1), "font": (19.5, 4, 1.2),
    "network": (12, 5.5, 1.1), "home": (12, 15.5, 1.3), "trash": (12, 4, 0), "video": (9.5, 12, 1.5),
    "grid": (19, 5, 1.6), "window": (6, 7, 0.9), "printer": (16.5, 12, 1.0), "usb": (12, 15.5, 1.3),
    "download": (19, 4, 1.2), "phone": (12, 6, 1.1), "pulse": (10, 5, 0), "calculator": (15, 16, 1.4),
}

# Petit dessin placé dans le dossier (dossiers spéciaux)
FOLDER_MARK = {
    "documents": "M10 11h4M10 14h4M10 17h2",
    "download": "M12 10.5v6M9.8 14.3 12 16.5l2.2-2.2",
    "music": "M11 17v-6l4-1v5.5M9 17a1 1 0 1 0 2 0a1 1 0 1 0-2 0M13 15.5a1 1 0 1 0 2 0a1 1 0 1 0-2 0",
    "pictures": "M8 17l3-3 2 2 1.5-1.5L16 16",
    "videos": "M10 11v6l5-3z",
    "templates": "M9 11h6v6H9z",
    "publicshare": "M9.5 13.5a1.5 1.5 0 1 0 3 0M12 13.5a1.5 1.5 0 1 0 3 0",
    "desktop": "M8 11h8v4.5H8zM12 15.5v1.5",
    "cloud": "M9.5 16.5h5a2 2 0 0 0 0-4 2.8 2.8 0 0 0-5.4.6 1.7 1.7 0 0 0 .4 3.4z",
    "git": "M10 11v6M10 13a3 3 0 0 0 4 2.8",
    "remote": "M8.5 14h7M12 11c1 .9 1 5.1 0 6M12 11c-1 .9-1 5.1 0 6",
}

STYLE = ('<style id="current-color-scheme" type="text/css">.ColorScheme-Text{color:#F2F2F2;}'
         '.ColorScheme-Background{color:#141414;}</style>')


def line_icon(path, dot=None, mark=None):
    body = [f'<path class="ColorScheme-Text" d="{path}" fill="none" stroke="currentColor" stroke-width="1.8" '
            f'stroke-linecap="round" stroke-linejoin="round"/>']
    if mark:
        body.append(f'<path class="ColorScheme-Text" d="{mark}" fill="none" stroke="currentColor" stroke-width="1.5" '
                    f'stroke-linecap="round" stroke-linejoin="round"/>')
    if dot and dot[2] > 0:
        body.append(f'<circle cx="{dot[0]}" cy="{dot[1]}" r="{dot[2]}" fill="{ACCENT}"/>')
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
            + STYLE + "".join(body) + "</svg>\n")


# Tuiles d'applis (comme le dock) : fond, couleur du trait, liseré
TILES = {
    "light": ("#F2F2F2", "#0C0C0C", False),
    "accent": (ACCENT, "#FFFFFF", False),
    "dark": ("#0C0C0C", "#F2F2F2", True),
    "glass": ("#262626", "#F2F2F2", True),
}


def tile_icon(glyph, tile, dot=False):
    bg, fg, border = TILES[tile]
    # Tuile 48 × 48, rayon 31 % comme le dock ; dessin de 24 px agrandi à 23 px au centre
    s = 23 / 24
    o = (48 - 24 * s) / 2
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">',
           f'<rect x="1" y="1" width="46" height="46" rx="14.3" fill="{bg}"/>']
    if border:
        out.append('<rect x="1.5" y="1.5" width="45" height="45" rx="13.8" fill="none" stroke="#FFFFFF" '
                   'stroke-opacity="0.16" stroke-width="1"/>')
    out.append(f'<g transform="translate({o:.2f} {o:.2f}) scale({s:.4f})"><path d="{G[glyph]}" fill="none" '
               f'stroke="{fg}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/>')
    if dot and glyph in DOT and DOT[glyph][2] > 0 and tile != "accent":
        cx, cy, r = DOT[glyph]
        out.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{ACCENT}"/>')
    out.append("</g></svg>\n")
    return "".join(out)


# --- Applications : (dessin, tuile, noms d'icônes) ------------------------------------------------
APPS = [
    ("folder", "light", ["system-file-manager", "org.kde.dolphin", "dolphin", "org.gnome.Nautilus", "file-manager"]),
    ("settings", "light", ["preferences-system", "systemsettings", "org.kde.systemsettings", "preferences-other",
                           "configure"]),
    ("music", "accent", ["org.kde.elisa", "elisa", "multimedia-audio-player", "audio-player"]),
    ("terminal", "dark", ["utilities-terminal", "org.kde.konsole", "konsole", "terminal", "org.kde.yakuake"]),
    ("globe", "glass", ["firefox", "org.mozilla.firefox", "web-browser", "internet-web-browser", "chromium",
                        "google-chrome", "org.kde.falkon", "falkon"]),
    ("doc", "glass", ["accessories-text-editor", "org.kde.kwrite", "kwrite", "org.kde.kate", "kate",
                      "text-editor", "org.kde.marknote"]),
    ("camera", "glass", ["org.kde.kamoso", "kamoso", "camera-photo", "org.gnome.Snapshot", "cheese"]),
    ("bag", "glass", ["plasmadiscover", "org.kde.discover", "system-software-install", "system-software-update"]),
    ("image", "glass", ["org.kde.gwenview", "gwenview", "image-viewer", "multimedia-photo-viewer"]),
    ("disk-usage", "glass", ["org.kde.filelight", "filelight"]),
    ("archive", "glass", ["org.kde.ark", "ark", "utilities-archiver"]),
    ("doc", "light", ["org.kde.okular", "okular", "application-pdf-viewer"]),
    ("crop", "glass", ["org.kde.spectacle", "spectacle", "accessories-screenshot", "applets-screenshooter"]),
    ("calculator", "glass", ["org.kde.kcalc", "kcalc", "accessories-calculator", "org.kde.kalk"]),
    ("phone", "glass", ["kdeconnect", "org.kde.kdeconnect.app", "org.kde.kdeconnect-app", "kdeconnect-app"]),
    ("pulse", "glass", ["utilities-system-monitor", "org.kde.plasma-systemmonitor", "ksysguard"]),
    ("info", "glass", ["hwinfo", "org.kde.kinfocenter", "kinfocenter", "help-about"]),
    ("help", "glass", ["help-browser", "org.kde.khelpcenter", "khelpcenter", "system-help"]),
    ("video", "glass", ["org.kde.dragonplayer", "dragonplayer", "multimedia-video-player", "vlc", "org.kde.haruna"]),
    ("grid", "glass", ["applications-other", "applications-all", "start-here-kde", "start-here"]),
    ("harddisk", "glass", ["org.kde.partitionmanager", "partitionmanager", "gnome-disks"]),
    ("printer", "glass", ["printer", "system-config-printer"]),
    ("user", "glass", ["system-users", "user-info", "preferences-desktop-user-password"]),
]

# --- Dessins au trait : (dessin, contexte, noms, petit dessin de dossier) --------------------------
LINES = [
    ("folder", "places", ["folder", "inode-directory", "folder-blue", "folder-open", "folder-grey",
                          "folder-black", "folder-red", "folder-root", "folder-visiting", "folder-new"], None),
    ("home", "places", ["user-home", "folder-home", "go-home"], None),
    ("folder", "places", ["user-desktop", "folder-desktop"], "desktop"),
    ("folder", "places", ["folder-documents", "folder-text"], "documents"),
    ("folder", "places", ["folder-download", "folder-downloads"], "download"),
    ("folder", "places", ["folder-music", "folder-sound"], "music"),
    ("folder", "places", ["folder-pictures", "folder-image", "folder-images", "folder-screenshots"], "pictures"),
    ("folder", "places", ["folder-videos", "folder-video"], "videos"),
    ("folder", "places", ["folder-templates"], "templates"),
    ("folder", "places", ["folder-publicshare", "folder-public"], "publicshare"),
    ("folder", "places", ["folder-cloud", "folder-onedrive", "folder-dropbox"], "cloud"),
    ("folder", "places", ["folder-git", "folder-development"], "git"),
    ("folder", "places", ["folder-network", "folder-remote", "network-workgroup", "network-server"], "remote"),
    ("trash", "places", ["user-trash", "user-trash-full", "trash-empty"], None),
    ("network", "places", ["network-workgroup-symbolic", "network"], None),
    ("harddisk", "devices", ["drive-harddisk", "drive-harddisk-root", "drive-harddisk-system", "drive-multidisk",
                             "drive-harddisk-solidstate", "drive-ssd", "drive-partition", "computer", "computer-laptop"], None),
    ("usb", "devices", ["drive-removable-media", "drive-removable-media-usb", "media-flash",
                        "drive-removable-media-usb-pendrive", "media-removable"], None),
    ("optical", "devices", ["media-optical", "drive-optical", "media-optical-cd", "media-optical-dvd"], None),
    ("phone", "devices", ["smartphone", "phone", "pda"], None),
    ("display", "devices", ["video-display", "monitor"], None),
    ("folder", "mimetypes", ["inode-directory"], None),
    # Préférences (icônes en couleur de Breeze dans les menus et Réglages KDE)
    ("image", "preferences", ["preferences-desktop-wallpaper", "background", "preferences-desktop-plasma",
                              "user-desktop-symbolic", "preferences-desktop"], None),
    ("display", "preferences", ["preferences-desktop-display", "preferences-desktop-display-randr",
                                "preferences-desktop-display-color", "video-display-symbolic",
                                "preferences-desktop-screensaver", "preferences-desktop-virtual"], None),
    ("palette", "preferences", ["preferences-desktop-theme", "preferences-desktop-theme-global",
                                "preferences-desktop-color", "preferences-desktop-theme-applications",
                                "preferences-desktop-theme-windowdecorations", "preferences-desktop-emoticons",
                                "preferences-desktop-icons", "preferences-desktop-cursors"], None),
    ("font", "preferences", ["preferences-desktop-font", "preferences-desktop-font-installer"], None),
    ("bell", "preferences", ["preferences-desktop-notification", "preferences-desktop-notification-bell",
                             "preferences-system-notifications"], None),
    ("sound", "preferences", ["preferences-desktop-sound", "audio-card", "preferences-desktop-multimedia",
                              "audio-speakers"], None),
    ("bluetooth", "preferences", ["preferences-system-bluetooth", "bluetooth", "preferences-system-bluetooth-activated"], None),
    ("power", "preferences", ["preferences-system-power-management", "preferences-system-power", "system-shutdown",
                              "application-exit"], None),
    # Menu Noth : redémarrer (flèche qui tourne), se déconnecter (porte), veille (lune)
    ("reboot", "preferences", ["system-reboot", "system-restart", "view-refresh-symbolic"], None),
    ("logout", "preferences", ["system-log-out", "system-switch-user"], None),
    ("moon", "preferences", ["system-suspend", "system-suspend-hibernate", "system-hibernate"], None),
    ("wifi", "preferences", ["preferences-system-network", "preferences-system-network-wireless",
                             "network-wireless", "preferences-system-network-sharing"], None),
    ("user", "preferences", ["preferences-desktop-user", "user-identity", "preferences-system-users",
                             "preferences-desktop-personal"], None),
    ("users", "preferences", ["system-users-symbolic", "preferences-system-users-group", "kuser"], None),
    ("keyboard", "preferences", ["preferences-desktop-keyboard", "input-keyboard",
                                 "preferences-desktop-keyboard-shortcut", "preferences-desktop-text-to-speech"], None),
    ("mouse", "preferences", ["preferences-desktop-mouse", "input-mouse", "input-touchpad",
                              "preferences-desktop-touchpad", "input-tablet", "preferences-desktop-gaming"], None),
    ("globe", "preferences", ["preferences-desktop-locale", "preferences-desktop-locale-symbolic",
                              "preferences-web-browser-shortcuts", "preferences-system-network-proxy"], None),
    ("accessibility", "preferences", ["preferences-desktop-accessibility", "preferences-desktop-accessibility-symbolic"], None),
    ("lock", "preferences", ["preferences-desktop-user-password", "preferences-system-privacy",
                             "preferences-desktop-screensaver-symbolic", "preferences-security",
                             "preferences-system-login", "system-lock-screen-symbolic"], None),
    ("clock", "preferences", ["preferences-system-time", "preferences-system-date-time",
                              "preferences-system-session-services"], None),
    ("battery", "preferences", ["preferences-system-battery", "battery"], None),
    ("window", "preferences", ["preferences-system-windows", "preferences-system-windows-actions",
                               "preferences-system-windows-behavior", "preferences-system-windows-effect",
                               "preferences-system-tabbox", "preferences-desktop-effects",
                               "preferences-system-windows-effect-desktopgrid", "preferences-desktop-activities"], None),
    ("grid", "preferences", ["preferences-desktop-launch-feedback", "preferences-desktop-default-applications",
                             "preferences-desktop-filetype-association", "preferences-plugin",
                             "preferences-kde-connect", "preferences-system-startup", "applications-system"], None),
    ("printer", "preferences", ["preferences-devices-printer"], None),
    ("harddisk", "preferences", ["preferences-system-disks", "drive-removable-media-symbolic",
                                 "preferences-desktop-removable-media"], None),
    ("info", "preferences", ["preferences-system-details", "documentinfo"], None),
    ("download", "preferences", ["system-software-update-symbolic", "update-none", "update-low"], None),
]

DIRS = ["apps", "places", "devices", "mimetypes", "preferences"]
CONTEXT = {"apps": "Applications", "places": "Places", "devices": "Devices", "mimetypes": "MimeTypes",
           "preferences": "Categories"}   # KDE ignore un dossier au contexte inconnu (« Preferences »)


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    written = {}
    for glyph, tile, names in APPS:
        svg = tile_icon(glyph, tile, dot=True)
        small = line_icon(G[glyph], DOT.get(glyph))   # petites tailles (menus) : le dessin seul, lisible
        for n in names:
            written[("apps", n)] = svg
            written[("apps-small", n)] = small
    for glyph, ctx, names, mark in LINES:
        svg = line_icon(G[glyph], DOT.get(glyph), FOLDER_MARK.get(mark) if mark else None)
        if mark:   # le point rouge du dossier laisse la place au petit dessin
            svg = line_icon(G[glyph], None, FOLDER_MARK[mark])
        for n in names:
            written.setdefault((ctx, n), svg)
    for (ctx, name), svg in written.items():
        if ctx == "apps-small":
            for size in ("16", "22"):
                d = os.path.join(OUT, "apps", size)
                os.makedirs(d, exist_ok=True)
                with open(os.path.join(d, name + ".svg"), "w", encoding="utf-8") as f:
                    f.write(svg)
            continue
        d = os.path.join(OUT, ctx, "scalable")
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, name + ".svg"), "w", encoding="utf-8") as f:
            f.write(svg)
    print(f"ok : {len(written)} icônes dans theme/icon-theme/NothOS ({', '.join(DIRS)})")


if __name__ == "__main__":
    main()
