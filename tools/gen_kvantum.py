#!/usr/bin/env python3
"""Noth OS — génère le thème Kvantum « NothOS » (menus, bulles d'aide et fenêtres KDE à la charte).

Base : le thème KvGnomeDark de Kvantum (Tsu Jan, GPL-3, voir theme/kvantum/base/COPYING), assombri
et passé à l'accent rouge. Les menus et les bulles d'aide sont redessinés comme le menu de Fichiers :
verre sombre arrondi, liseré blanc léger, élément survolé en pastille grise arrondie.
Usage : python3 tools/gen_kvantum.py
"""
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "theme", "kvantum")
BASE = os.path.join(ROOT, "base", "KvGnomeDark")
OUT = os.path.join(ROOT, "NothOS")
ACCENT = "#E3242B"          # remplacé par l'accent choisi dans Réglages (noth-style)
BLUES = ["#15539e", "#3daee9", "#3584e4", "#b74aff", "#3a90eb", "#2EB8E6", "#215d9c", "#1c4b80"]

# Menus : rayon 10 (le cadre Kvantum fait la taille du coin), fond #1C1C1C à 96 %, liseré blanc 12 %
MENU_R = 10
ITEM_R = 7
TIP_R = 8


def darken_grays(text):
    """Gris de KvGnomeDark (#353535…) vers les gris de Noth OS (#141414…), sans toucher aux clairs."""
    def sub(m):
        h = m.group(1)
        r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
        if max(r, g, b) - min(r, g, b) <= 6 and max(r, g, b) < 0x70:
            v = round((r + g + b) / 3 * 0.55)
            return "#%02x%02x%02x" % (v, v, v)
        return m.group(0)
    return re.sub(r"#([0-9a-fA-F]{6})\b", sub, text)


def nine(prefix, x, y, r, fill, opacity, line, line_opacity, inner=48):
    """Les 9 éléments d'un cadre arrondi (coins de r px), posés à partir de (x, y)."""
    o = []
    F = f'fill="{fill}" fill-opacity="{opacity}"'
    L = f'fill="#FFFFFF" fill-opacity="{line_opacity}"' if line else None
    x1, y1 = x + r, y + r            # début de l'intérieur
    x2, y2 = x1 + inner, y1 + inner  # fin de l'intérieur

    def corner(name, cx, cy, sx, sy):
        # Coin de r × r posé en (cx, cy), arrondi tourné vers (sx, sy) ; centre de l'arrondi = coin intérieur
        px, py = (cx + r if sx < 0 else cx), (cy + r if sy < 0 else cy)
        a0 = (px + sx * r, py)          # point sur le bord gauche / droit
        a1 = (px, py + sy * r)          # point sur le bord haut / bas
        sw = 1 if sx == sy else 0       # sens de l'arc (y vers le bas)
        g = f'<g id="{prefix}-{name}"><rect x="{cx}" y="{cy}" width="{r}" height="{r}" fill="none"/>'
        g += f'<path d="M{px},{py} L{a0[0]},{a0[1]} A{r},{r} 0 0 {sw} {a1[0]},{a1[1]} Z" {F}/>'
        if L:
            ri = r - 1
            g += (f'<path d="M{a0[0]},{a0[1]} A{r},{r} 0 0 {sw} {a1[0]},{a1[1]} L{px},{py + sy * ri} '
                  f'A{ri},{ri} 0 0 {1 - sw} {px + sx * ri},{py} Z" {L}/>')
        o.append(g + "</g>")
    corner("topleft", x, y, -1, -1)
    corner("topright", x2, y, 1, -1)
    corner("bottomleft", x, y2, -1, 1)
    corner("bottomright", x2, y2, 1, 1)

    def edge(name, ex, ey, w, h, lx, ly, lw, lh):
        g = f'<g id="{prefix}-{name}"><rect x="{ex}" y="{ey}" width="{w}" height="{h}" {F}/>'
        if L:
            g += f'<rect x="{lx}" y="{ly}" width="{lw}" height="{lh}" {L}/>'
        o.append(g + "</g>")
    edge("top", x1, y, inner, r, x1, y, inner, 1)
    edge("bottom", x1, y2, inner, r, x1, y2 + r - 1, inner, 1)
    edge("left", x, y1, r, inner, x, y1, 1, inner)
    edge("right", x2, y1, r, inner, x2 + r - 1, y1, 1, inner)
    o.append(f'<rect id="{prefix}" x="{x1}" y="{y1}" width="{inner}" height="{inner}" {F}/>')
    return "\n".join(o)


def build_svg():
    with open(BASE + ".svg", encoding="utf-8") as f:
        s = f.read()
    for b in BLUES:
        s = re.sub(re.escape(b), ACCENT, s, flags=re.IGNORECASE)
    s = darken_grays(s)
    # Anciens menus / bulles : renommés (plus utilisés) ; on dessine les nôtres plus bas
    s = re.sub(r'id="((?:menu-normal|menu-shadow|menuitem-pressed|menuitem-toggled|menuitem-focused|'
               r'tooltip-normal|tooltip-shadow)[^"]*)"', r'id="kvgnome-\1"', s)
    w = int(re.search(r'<svg[^>]*\bwidth="(\d+)"', s).group(1))
    h = int(re.search(r'<svg[^>]*\bheight="(\d+)"', s).group(1))
    y0 = h + 20
    parts = [
        nine("menu-normal", 0, y0, MENU_R, "#1C1C1C", 0.96, True, 0.12),
        nine("tooltip-normal", 100, y0, TIP_R, "#1C1C1C", 0.96, True, 0.12),
    ]
    # Élément de menu survolé / ouvert : pastille #2A2A2A arrondie (comme Fichiers)
    for i, state in enumerate(("pressed", "toggled", "focused")):
        parts.append(nine("menuitem-" + state, 200 + i * 80, y0, ITEM_R, "#FFFFFF", 0.09, False, 0))
    # Séparateur : trait blanc à 8 % au milieu (comme Fichiers)
    parts.append(f'<g id="menuitem-separator"><rect x="0" y="{y0 + 70}" width="48" height="9" fill="none"/>'
                 f'<rect x="0" y="{y0 + 74}" width="48" height="1" fill="#FFFFFF" fill-opacity="0.08"/></g>')
    add = "\n".join(parts)
    s = re.sub(r'(<svg[^>]*\bheight=")\d+(")', lambda m: f"{m.group(1)}{y0 + 100}{m.group(2)}", s, count=1)
    s = s.replace("</svg>", add + "\n</svg>")
    return s


GENERAL = {
    "comment": "Noth OS — verre sombre, accent rouge (d'après KvGnomeDark de Tsu Jan)",
    "composite": "true",
    "menu_shadow_depth": "0",
    "tooltip_shadow_depth": "0",
    "popup_blurring": "true",
    "menu_blur_radius": str(MENU_R),
    "tooltip_blur_radius": str(TIP_R),
    "spread_menuitems": "false",
    "menu_separator_height": "9",
    "submenu_overlap": "2",
    "submenu_delay": "150",
    "reduce_menu_opacity": "0",
}
COLORS = {
    "window.color": "#141414", "inactive.window.color": "#141414",
    "base.color": "#101010", "inactive.base.color": "#121212",
    "alt.base.color": "#181818", "inactive.alt.base.color": "#181818",
    "button.color": "#1E1E1E", "light.color": "#2E2E2E", "mid.light.color": "#262626",
    "dark.color": "#0A0A0A", "mid.color": "#1C1C1C",
    "highlight.color": ACCENT, "inactive.highlight.color": ACCENT,
    "text.color": "#F2F2F2", "inactive.text.color": "#F2F2F2C8",
    "window.text.color": "#F2F2F2", "inactive.window.text.color": "#F2F2F2A0",
    "button.text.color": "#F2F2F2", "disabled.text.color": "#6E6E6E",
    "tooltip.text.color": "#F2F2F2", "highlight.text.color": "#FFFFFF",
    "link.color": ACCENT, "link.visited.color": "#B0B0B0",
    "progress.indicator.text.color": "#F2F2F2",
}
SECTIONS = {
    "Menu": {"frame.top": MENU_R, "frame.bottom": MENU_R, "frame.left": MENU_R, "frame.right": MENU_R,
             "text.normal.color": "#F2F2F2"},
    "MenuItem": {"frame.top": ITEM_R, "frame.bottom": ITEM_R, "frame.left": ITEM_R, "frame.right": ITEM_R,
                 "text.margin.top": 1, "text.margin.bottom": 1, "text.margin.left": 8, "text.margin.right": 6,
                 "text.normal.color": "#F2F2F2", "text.focus.color": "#FFFFFF", "text.press.color": "#FFFFFF",
                 "text.toggle.color": "#FFFFFF", "min_height": 30},
    "ToolTip": {"frame.top": TIP_R, "frame.bottom": TIP_R, "frame.left": TIP_R, "frame.right": TIP_R,
                "text.normal.color": "#F2F2F2"},
    "MenuBarItem": {"text.focus.color": "#FFFFFF"},
}


def build_kvconfig():
    with open(BASE + ".kvconfig", encoding="utf-8") as f:
        text = f.read()
    for b in BLUES:
        text = re.sub(re.escape(b), ACCENT, text, flags=re.IGNORECASE)
    text = darken_grays(text)
    out, section = [], None
    done = set()

    def flush_missing(sec):
        extra = {"%General": GENERAL, "GeneralColors": COLORS}.get(sec) or SECTIONS.get(sec) or {}
        for k, v in extra.items():
            if (sec, k) not in done:
                out.append(f"{k}={v}")
                done.add((sec, k))
    for line in text.splitlines():
        m = re.match(r"\[(.+)\]\s*$", line)
        if m:
            if section is not None:
                # avant une ligne vide de fin de section, on ajoute les clés manquantes
                while out and out[-1] == "":
                    out.pop()
                flush_missing(section)
                out.append("")
            section = m.group(1)
            out.append(line)
            continue
        kv = re.match(r"([^=]+)=(.*)", line)
        if kv and section:
            k = kv.group(1).strip()
            table = {"%General": GENERAL, "GeneralColors": COLORS}.get(section) or SECTIONS.get(section) or {}
            if k in table:
                out.append(f"{k}={table[k]}")
                done.add((section, k))
                continue
        out.append(line)
    flush_missing(section)
    return "\n".join(out).replace("author=Tsu Jan", "author=Tsu Jan (base KvGnomeDark), Noth OS") + "\n"


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "NothOS.svg"), "w", encoding="utf-8") as f:
        f.write(build_svg())
    with open(os.path.join(OUT, "NothOS.kvconfig"), "w", encoding="utf-8") as f:
        f.write(build_kvconfig())
    print("ok : theme/kvantum/NothOS (NothOS.svg, NothOS.kvconfig)")


if __name__ == "__main__":
    main()
