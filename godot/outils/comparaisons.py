#!/usr/bin/env python3
"""Assemble les planches de comparaison « version web | prototype Godot » (mêmes types de vues) dans godot/captures/.
Usage : python3 godot/outils/comparaisons.py   (après outils/captures.sh et outils/captures_web.js ; nécessite Pillow)"""
import os
from PIL import Image, ImageDraw, ImageFont

DOSSIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'captures')
PAIRES = [
    ('comparaison_rue_jour', 'web_rue_jour', 'rue_jour', 'Rue, de jour'),
    ('comparaison_rue_nuit', 'web_rue_nuit', 'rue_nuit', 'Rue, de nuit'),
    ('comparaison_garage_exterieur', 'web_garage_exterieur', 'garage_exterieur', 'Garage du Coin, dehors'),
    ('comparaison_garage_interieur', 'web_garage_interieur', 'garage_interieur', 'Garage du Coin, atelier'),
    ('comparaison_poursuite', 'web_voiture_poursuite', 'voiture_poursuite', 'Voiture, caméra poursuite'),
]


def police(taille):
    for chemin in ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/TTF/DejaVuSans-Bold.ttf']:
        if os.path.exists(chemin):
            return ImageFont.truetype(chemin, taille)
    return ImageFont.load_default()


for sortie, web, godot, titre in PAIRES:
    a = os.path.join(DOSSIER, web + '.png')
    b = os.path.join(DOSSIER, godot + '.png')
    if not (os.path.exists(a) and os.path.exists(b)):
        print('manque', web, 'ou', godot)
        continue
    w, h = 960, 540
    planche = Image.new('RGB', (w * 2 + 12, h + 60), (18, 20, 24))
    for i, (chemin, nom) in enumerate([(a, 'Version web (three.js)'), (b, 'Prototype Godot 4')]):
        planche.paste(Image.open(chemin).convert('RGB').resize((w, h), Image.LANCZOS), (i * (w + 12), 60))
        ImageDraw.Draw(planche).text((i * (w + 12) + 14, 16), nom, font=police(24), fill=(251, 184, 63) if i else (190, 196, 204))
    ImageDraw.Draw(planche).text((w * 2 + 12 - 14, 18), titre, font=police(20), fill=(230, 230, 230), anchor='ra')
    planche.save(os.path.join(DOSSIER, sortie + '.png'))
    print('Planche :', sortie + '.png')
