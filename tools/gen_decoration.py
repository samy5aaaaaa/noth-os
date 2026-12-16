#!/usr/bin/env python3
"""Noth OS — génère le thème de cadre de fenêtre (Aurorae, SVG) dans theme/window-decoration/NothOS.

Boutons ronds à gauche (fermer rouge plein, réduire / agrandir en cercles creux), coins hauts arrondis,
barre de titre sombre et liseré blanc très léger, comme la maquette du terminal.
Usage : python3 tools/gen_decoration.py
"""
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "theme", "window-decoration", "NothOS")
BG = "#0E0E0E"
R = 18          # rayon des coins hauts (le même que les applis Fichiers et Réglages)
C = 20          # taille des coins (éléments 9 parties)
LINE_ACTIVE = 0.10
LINE_INACTIVE = 0.06


def svg(body, w=100, h=100):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n{body}</svg>\n'


def frame(prefix, x0, line, rounded=True, border=True):
    """Les 9 éléments d'un cadre, posés côte à côte à partir de x0 (Plasma les lit par id)."""
    L = f'fill="#FFFFFF" fill-opacity="{line}"' if border else 'fill="none"'
    o = []
    y = 0

    def g(name, x, inner):
        o.append(f'  <g id="{prefix}-{name}" transform="translate({x},{y})">{inner}</g>')
        # Plasma (FrameSvg) a besoin d'un rectangle qui donne la taille exacte de l'élément
    # coins hauts
    if rounded:
        tl = (f'<rect width="{C}" height="{C}" fill="none"/>'
              f'<path d="M0,{C} V{R} A{R},{R} 0 0 1 {R},0 H{C} V{C} Z" fill="{BG}"/>'
              + (f'<path d="M0,{C} V{R} A{R},{R} 0 0 1 {R},0 H{C} V1 H{R} A{R - 1},{R - 1} 0 0 0 1,{R} V{C} Z" '
                 f'fill="#FFFFFF" fill-opacity="{line}"/>' if border else ''))
        tr = (f'<rect width="{C}" height="{C}" fill="none"/>'
              f'<path d="M{C},{C} V{R} A{R},{R} 0 0 0 {C - R},0 H0 V{C} Z" fill="{BG}"/>'
              + (f'<path d="M{C},{C} V{R} A{R},{R} 0 0 0 {C - R},0 H0 V1 H{C - R} A{R - 1},{R - 1} 0 0 1 {C - 1},{R} V{C} Z" '
                 f'fill="#FFFFFF" fill-opacity="{line}"/>' if border else ''))
    else:
        tl = f'<rect width="{C}" height="{C}" fill="{BG}"/>' + (
            f'<rect width="{C}" height="1" {L}/><rect width="1" height="{C}" {L}/>' if border else '')
        tr = f'<rect width="{C}" height="{C}" fill="{BG}"/>' + (
            f'<rect width="{C}" height="1" {L}/><rect x="{C - 1}" width="1" height="{C}" {L}/>' if border else '')
    g("topleft", x0, tl)
    g("top", x0 + 24, f'<rect width="1" height="{C}" fill="{BG}"/>' + (f'<rect width="1" height="1" {L}/>' if border else ''))
    g("topright", x0 + 30, tr)
    y = 24
    g("left", x0, f'<rect width="{C}" height="1" fill="{BG}"/>' + (f'<rect width="1" height="1" {L}/>' if border else ''))
    g("center", x0 + 24, f'<rect width="1" height="1" fill="{BG}"/>')
    g("right", x0 + 30, f'<rect width="{C}" height="1" fill="{BG}"/>' + (f'<rect x="{C - 1}" width="1" height="1" {L}/>' if border else ''))
    y = 30
    g("bottomleft", x0, f'<rect width="{C}" height="{C}" fill="{BG}"/>' + (
        f'<rect width="1" height="{C}" {L}/><rect y="{C - 1}" width="{C}" height="1" {L}/>' if border else ''))
    g("bottom", x0 + 24, f'<rect width="1" height="{C}" fill="{BG}"/>' + (f'<rect y="{C - 1}" width="1" height="1" {L}/>' if border else ''))
    g("bottomright", x0 + 30, f'<rect width="{C}" height="{C}" fill="{BG}"/>' + (
        f'<rect x="{C - 1}" width="1" height="{C}" {L}/><rect y="{C - 1}" width="{C}" height="1" {L}/>' if border else ''))
    return "\n".join(o)


def decoration():
    parts = [
        frame("decoration", 0, LINE_ACTIVE),
        frame("decoration-inactive", 60, LINE_INACTIVE),
        frame("decoration-maximized", 120, 0, rounded=False, border=False),
        frame("decoration-maximized-inactive", 180, 0, rounded=False, border=False),
    ]
    return svg("\n".join(parts) + "\n", 240, 60)


S = 14  # taille d'un bouton
CX = S / 2


def ring(color, opacity=1):
    return f'<circle cx="{CX}" cy="{CX}" r="{CX - 0.85}" fill="none" stroke="{color}" stroke-opacity="{opacity}" stroke-width="1.4"/>'


def dot(color):
    return f'<circle cx="{CX}" cy="{CX}" r="{CX - 0.15}" fill="{color}"/>'


GLYPHS = {
    "x": f'<path d="M4.6,4.6 L9.4,9.4 M9.4,4.6 L4.6,9.4" stroke="#0E0E0E" stroke-width="1.5" stroke-linecap="round"/>',
    "-": f'<path d="M4.2,7 H9.8" stroke="#0E0E0E" stroke-width="1.5" stroke-linecap="round"/>',
    "+": f'<path d="M4.2,7 H9.8 M7,4.2 V9.8" stroke="#0E0E0E" stroke-width="1.5" stroke-linecap="round"/>',
    "r": f'<rect x="4.6" y="4.6" width="4.8" height="4.8" rx="1" fill="none" stroke="#0E0E0E" stroke-width="1.4"/>',
}


def button(normal, hover, pressed, glyph):
    """Un fichier de bouton Aurorae : un élément « <état>-center » par état."""
    g = GLYPHS[glyph]
    states = {
        "active": normal,
        "hover": dot(hover) + g,
        "pressed": dot(pressed) + g,
        "deactivated": ring("#FFFFFF", 0.18),
        "inactive": ring("#FFFFFF", 0.28),
        "hover-inactive": dot(hover) + g,
        "pressed-inactive": dot(pressed) + g,
        "deactivated-inactive": ring("#FFFFFF", 0.18),
    }
    body = []
    for i, (name, inner) in enumerate(states.items()):
        body.append(f'  <g id="{name}-center" transform="translate({i * (S + 4)},0)">'
                    f'<rect width="{S}" height="{S}" fill="none"/>{inner}</g>')
    return svg("\n".join(body) + "\n", len(states) * (S + 4), S)


THEMERC = """# Noth OS — cadre de fenêtre (Aurorae). Généré par tools/gen_decoration.py
[General]
ActiveTextColor=242,242,242
InactiveTextColor=110,110,110
TitleAlignment=Right
TitleVerticalAlignment=Center
UseTextShadow=false
Animation=120
DecorationPosition=0

[Layout]
BorderLeft=1
BorderRight=1
BorderBottom=1
TitleEdgeTop=0
TitleEdgeBottom=0
TitleEdgeLeft=16
TitleEdgeRight=20
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=16
TitleEdgeRightMaximized=20
TitleBorderLeft=12
TitleBorderRight=0
TitleHeight=40
ButtonWidth=14
ButtonHeight=14
ButtonSpacing=8
ButtonMarginTop=13
ButtonMarginTopMaximized=13
ExplicitButtonSpacer=10
PaddingTop=0
PaddingBottom=0
PaddingLeft=0
PaddingRight=0
"""

METADATA = """[Desktop Entry]
Name=Noth OS
Comment=Cadre de fenêtre Noth OS : boutons ronds, coins arrondis
X-KDE-PluginInfo-Author=Noth OS
X-KDE-PluginInfo-Name=NothOS
X-KDE-PluginInfo-Version=0.5
X-KDE-PluginInfo-License=GPL-3.0
X-KDE-PluginInfo-Category=
"""


def main():
    os.makedirs(OUT, exist_ok=True)
    files = {
        "decoration.svg": decoration(),
        "close.svg": button(dot("#E3242B"), "#FF4A50", "#B81C22", "x"),
        "minimize.svg": button(ring("#BDBDBD"), "#F2F2F2", "#B4B4B4", "-"),
        "maximize.svg": button(ring("#BDBDBD"), "#F2F2F2", "#B4B4B4", "+"),
        "restore.svg": button(ring("#BDBDBD"), "#F2F2F2", "#B4B4B4", "r"),
        "NothOSrc": THEMERC,
        "metadata.desktop": METADATA,
    }
    for name, content in files.items():
        with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
            f.write(content)
    print("ok :", ", ".join(files))


if __name__ == "__main__":
    main()
