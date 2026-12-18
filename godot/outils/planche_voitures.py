#!/usr/bin/env python3
"""Lot Voitures : titre la planche studio Godot et assemble la comparaison web / Godot (profil et 3/4 avant).
Usage : python3 godot/outils/planche_voitures.py  (après captures.sh voitures_planche et node godot/outils/voitures_web.js)"""
import os
from PIL import Image, ImageDraw, ImageFont

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'captures')
LW, LH = 400, 225


def police(t):
    p = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
    return ImageFont.truetype(p, t) if os.path.exists(p) else ImageFont.load_default()


titres = open(os.path.join(D, 'voitures_planche_studio.txt'), encoding='utf-8').read().strip().split('\n')
g = Image.open(os.path.join(D, 'voitures_planche_studio.png')).convert('RGB')
d = ImageDraw.Draw(g)
for i, t in enumerate(titres):
    d.rectangle((0, i * (LH + 26), g.size[0], i * (LH + 26) + 25), fill=(18, 20, 23))
    d.text((10, i * (LH + 26) + 5), t, font=police(15), fill=(230, 230, 230))
g.save(os.path.join(D, 'voitures_planche_studio.png'))
web = os.path.join(D, 'web_voitures_planche.png')
if os.path.exists(web):
    w = Image.open(web).convert('RGB')
    n = min(len(titres), w.size[1] // (LH + 26))
    out = Image.new('RGB', (LW * 4, (LH + 30) * n + 40), (18, 20, 23))
    d = ImageDraw.Draw(out)
    for k, t in enumerate(['Version web : profil', 'Godot : profil', 'Version web : 3/4 avant', 'Godot : 3/4 avant']):
        d.text((k * LW + 10, 12), t, font=police(15), fill=(251, 184, 63) if k % 2 else (190, 196, 204))
    for i in range(n):
        y0, Y = i * (LH + 26) + 26, 40 + i * (LH + 30)
        d.text((10, Y + 4), titres[i], font=police(15), fill=(230, 230, 230))
        for k, (im, v) in enumerate([(w, 0), (g, 0), (w, 1), (g, 1)]):
            out.paste(im.crop((v * LW, y0, v * LW + LW, y0 + LH)), (k * LW, Y + 28))
    out.save(os.path.join(D, 'voitures_comparaison_web.png'))
p66 = os.path.join(D, 'voitures_planche_66_studio.png')
if os.path.exists(p66):
    im = Image.open(p66).convert('RGB')
    d = ImageDraw.Draw(im)
    for l in open(os.path.join(D, 'voitures_planche_66_studio.txt'), encoding='utf-8').read().strip().split('\n'):
        x, y, t = l.split('|', 2)
        d.text((int(x) + 8, int(y) + 4), t, font=police(14), fill=(230, 230, 230))
    im.save(p66)
print('Planches : voitures_planche_studio.png, voitures_comparaison_web.png')
