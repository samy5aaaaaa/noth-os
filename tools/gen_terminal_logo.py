#!/usr/bin/env python3
"""Noth OS — génère le logo du terminal (fastfetch) : 3 × 3 vrais ronds, celui du centre en rouge.

Le logo est une image envoyée à Konsole par le protocole graphique « kitty » (données PNG dans la séquence,
seul mode que Konsole accepte). Konsole la redimensionne exactement à COLS colonnes × ROWS lignes, en comptant
l'interligne : les ronds restent donc calés sur la grille du texte, quelle que soit la taille de la police.

Sortie : theme/fastfetch/noth-logo.raw (lu par fastfetch en mode « image-raw »).
Usage : python3 tools/gen_terminal_logo.py
"""
import base64
import io
import os

from PIL import Image, ImageDraw

COLS, ROWS = 22, 8          # place occupée dans le terminal
CELL_W, CELL_H = 9, 24      # case de Konsole (Space Mono 11 pt + interligne 2 px), pour les proportions
SCALE = 4                   # suréchantillonnage pour des bords bien lisses
WHITE, RED = (242, 242, 242, 255), (227, 36, 43, 255)

OUT = os.path.join(os.path.dirname(__file__), "..", "theme", "fastfetch", "noth-logo.raw")


def png_bytes():
    w, h = COLS * CELL_W * SCALE, ROWS * CELL_H * SCALE
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    diameter = 44 * SCALE
    # Mêmes emplacements que les points en caractères : blocs de 6 colonnes × 2 lignes,
    # tous les 8 colonnes et toutes les 3 lignes (72 px entre deux centres dans les deux sens)
    for r in range(3):
        for c in range(3):
            cx = (c * 8 + 3) * CELL_W * SCALE
            cy = (r * 3 + 1) * CELL_H * SCALE
            color = RED if (r, c) == (1, 1) else WHITE
            d.ellipse((cx - diameter / 2, cy - diameter / 2, cx + diameter / 2, cy + diameter / 2), fill=color)
    img = img.resize((w // 2, h // 2), Image.LANCZOS)  # 2 × la taille réelle : net même sur grand écran
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


def kitty_sequence(data):
    """Séquence « APC G » : a=T (afficher), f=100 (PNG), t=d (données directes), c/r (taille en cases),
    q=2 (pas de réponse), envoyée par morceaux de 4096 caractères."""
    b64 = base64.standard_b64encode(data).decode("ascii")
    chunks = [b64[i:i + 4096] for i in range(0, len(b64), 4096)]
    out = []
    for i, chunk in enumerate(chunks):
        more = 1 if i < len(chunks) - 1 else 0
        if i == 0:
            head = f"a=T,f=100,t=d,c={COLS},r={ROWS},q=2,m={more}"
        else:
            head = f"m={more}"
        out.append(f"\x1b_G{head};{chunk}\x1b\\")
    return "".join(out)


def main():
    seq = kitty_sequence(png_bytes())
    with open(OUT, "w", encoding="ascii", newline="") as f:
        f.write(seq)
    print(f"ok : {OUT} ({len(seq)} octets)")


if __name__ == "__main__":
    main()
