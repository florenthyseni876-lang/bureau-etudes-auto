#!/usr/bin/env python3
"""Dessine l'icône provisoire du jeu : une roue dentée et une clé, sans rappeler une marque.
Usage : python3 godot/outils/icone.py   → godot/icone.png (Linux, fenêtre) et godot/icone.ico (Windows, de 16 à 256 pixels)"""
import math
import os
from PIL import Image, ImageDraw

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
N = 2048                                   # dessiné en grand, réduit ensuite : bords lisses
FOND, AMBRE, CLAIR = (22, 32, 48, 255), (250, 184, 64, 255), (240, 243, 247, 255)
c = N / 2


def pt(r, a):
    return (c + r * math.cos(a), c + r * math.sin(a))


i = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(i)
d.rounded_rectangle((40, 40, N - 40, N - 40), radius=380, fill=FOND)
dents = 9
for k in range(dents):
    a = k * math.tau / dents - math.pi / 2
    d.polygon([pt(600, a - 0.23), pt(600, a + 0.23), pt(835, a + 0.13), pt(835, a - 0.13)], fill=AMBRE)
d.ellipse((c - 660, c - 660, c + 660, c + 660), fill=AMBRE)
d.ellipse((c - 455, c - 455, c + 455, c + 455), fill=FOND)
# clé plate, en travers de la roue
cle = Image.new("RGBA", (N, N), (0, 0, 0, 0))
k = ImageDraw.Draw(cle)
bord = 46                                  # liseré sombre : la clé se détache de la roue
for grossi, teinte in ((bord, FOND), (0, CLAIR)):
    k.rounded_rectangle((c - 105 - grossi, c - 560, c + 105 + grossi, c + 560), radius=60, fill=teinte)
    for y in (c - 610, c + 610):
        r = 250 + grossi
        k.ellipse((c - r, y - r, c + r, y + r), fill=teinte)
for y, s in ((c - 610, -1), (c + 610, 1)):          # mâchoires ouvertes
    k.polygon([(c - 112, y - s * 60), (c + 112, y - s * 60), (c + 112, y + s * 330), (c - 112, y + s * 330)], fill=FOND)
cle = cle.rotate(-45, resample=Image.BICUBIC)
i.alpha_composite(cle)
masque = Image.new("L", (N, N), 0)
ImageDraw.Draw(masque).rounded_rectangle((40, 40, N - 40, N - 40), radius=380, fill=255)
rien = Image.new("RGBA", (N, N), (0, 0, 0, 0))
i = Image.composite(i, rien, masque)
i.resize((512, 512), Image.LANCZOS).save("icone.png", optimize=True)
i.resize((256, 256), Image.LANCZOS).save("icone.ico", sizes=[(t, t) for t in (16, 24, 32, 48, 64, 128, 256)])
print("icone.png, icone.ico")
