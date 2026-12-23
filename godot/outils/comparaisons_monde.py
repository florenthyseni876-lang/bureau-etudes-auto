#!/usr/bin/env python3
"""Planches de comparaison « version web | Godot » de la ville (lot 2) et des régions (lot 11) dans
godot/captures/comparaison_monde_*.png et comparaison_regions_*.png.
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

VUES = [('monde', v, t) for v, t in VUES] + [('regions', v, t) for v, t in [
    ('autoroute', 'Autoroute A1'), ('echangeur', 'Échangeur Centre'), ('pins_avenue', 'Avenue des Pins'),
    ('pins_nuit', 'Avenue des Pins, de nuit'), ('port_entree', 'Entrée de Port-Neuf'), ('port_haut', 'Port-Neuf vu de haut'),
    ('valcombe_village', 'Valcombe'), ('peage', "Péage de l'A1"), ('aire', "Aire de repos de l'A2"), ('sport', 'Concession sport'),
    ('montagne_corniche', 'Route de la Corniche'), ('montagne_port', 'Port-Mistral'), ('campagne_a2', 'A2, murs antibruit et pont'),
    ('campagne_rn3', 'RN3, platanes'), ('campagne_hameau', 'Hameau de Saint-Aubin'), ('campagne_haut', 'Campagne vue de haut')]]


def police(taille):
    for chemin in ['/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', '/usr/share/fonts/TTF/DejaVuSans-Bold.ttf']:
        if os.path.exists(chemin):
            return ImageFont.truetype(chemin, taille)
    return ImageFont.load_default()


for lot, vue, titre in VUES:
    a = os.path.join(DOSSIER, lot + '_web_' + vue + '.png')
    b = os.path.join(DOSSIER, lot + '_' + vue + '.png')
    if not (os.path.exists(a) and os.path.exists(b)):
        print('manque', a if not os.path.exists(a) else b)
        continue
    w, h = 960, 540
    planche = Image.new('RGB', (w * 2 + 12, h + 60), (18, 20, 24))
    for i, (chemin, nom) in enumerate([(a, 'Version web (three.js)'), (b, 'Godot 4')]):
        planche.paste(Image.open(chemin).convert('RGB').resize((w, h), Image.LANCZOS), (i * (w + 12), 60))
        ImageDraw.Draw(planche).text((i * (w + 12) + 14, 16), nom, font=police(24), fill=(251, 184, 63) if i else (190, 196, 204))
    ImageDraw.Draw(planche).text((w * 2 + 12 - 14, 18), titre, font=police(20), fill=(230, 230, 230), anchor='ra')
    planche.save(os.path.join(DOSSIER, 'comparaison_' + lot + '_' + vue + '.png'))
    print('Planche : comparaison_' + lot + '_' + vue + '.png')
