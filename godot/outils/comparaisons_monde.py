#!/usr/bin/env python3
"""Planches de comparaison « version web | Godot » de la ville (lot 2) dans godot/captures/comparaison_monde_*.png.
Usage : python3 godot/outils/comparaisons_monde.py  (après captures.sh monde_… et node godot/outils/captures_web_monde.js)"""
import os
from PIL import Image, ImageDraw, ImageFont

DOSSIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'captures')
VUES = [
    ('rue_jour', 'Rue Principale, de jour'), ('rue_nuit', 'Rue Principale, de nuit'),
    ('garage1_exterieur', 'Garage du Coin, dehors'), ('garage1_interieur', 'Garage du Coin, atelier'),
    ('garage1_atelier', 'Garage du Coin, vers le fond'),
    ('garage2_exterieur', 'Atelier Ventoux, dehors'), ('garage2_interieur', 'Atelier Ventoux, atelier'),
    ('garage3_exterieur', 'Maison Aurèle, dehors'), ('garage3_interieur', 'Maison Aurèle, atelier'),
    ('ville_haut', 'Ville vue de haut (VUES : ville-haut)'), ('ville_rue', 'Avenue Centrale (VUES : ville-rue)'),
]


def police(taille):
    for chemin in ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/TTF/DejaVuSans-Bold.ttf']:
        if os.path.exists(chemin):
            return ImageFont.truetype(chemin, taille)
    return ImageFont.load_default()


for vue, titre in VUES:
    a = os.path.join(DOSSIER, 'monde_web_' + vue + '.png')
    b = os.path.join(DOSSIER, 'monde_' + vue + '.png')
    if not (os.path.exists(a) and os.path.exists(b)):
        print('manque', a if not os.path.exists(a) else b)
        continue
    w, h = 960, 540
    planche = Image.new('RGB', (w * 2 + 12, h + 60), (18, 20, 24))
    for i, (chemin, nom) in enumerate([(a, 'Version web (three.js)'), (b, 'Godot 4')]):
        planche.paste(Image.open(chemin).convert('RGB').resize((w, h), Image.LANCZOS), (i * (w + 12), 60))
        ImageDraw.Draw(planche).text((i * (w + 12) + 14, 16), nom, font=police(24), fill=(251, 184, 63) if i else (190, 196, 204))
    ImageDraw.Draw(planche).text((w * 2 + 12 - 14, 18), titre, font=police(20), fill=(230, 230, 230), anchor='ra')
    planche.save(os.path.join(DOSSIER, 'comparaison_monde_' + vue + '.png'))
    print('Planche : comparaison_monde_' + vue + '.png')
