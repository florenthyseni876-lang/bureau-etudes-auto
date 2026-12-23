#!/usr/bin/env python3
# Dessine l'image montrée pendant le démarrage (project.godot, boot_splash) : à relancer si le nom du jeu change.
# Usage : python3 godot/outils/image_demarrage.py godot/demarrage.png
from PIL import Image, ImageDraw, ImageFont
import glob,sys
f=[x for x in glob.glob('/usr/share/fonts/**/*.ttf',recursive=True)]
gras=next((x for x in f if x.endswith('DejaVuSans-Bold.ttf')),f[0]); norm=next((x for x in f if x.endswith('DejaVuSans.ttf')),f[0])
i=Image.new('RGB',(1280,720),(10,12,17)); d=ImageDraw.Draw(i)
d.text((640,318),"Bureau d'Études Auto",font=ImageFont.truetype(gras,52),fill=(240,242,246),anchor='mm')
d.rectangle((590,372,690,376),fill=(250,184,64))
d.text((640,416),"La ville se construit…",font=ImageFont.truetype(norm,22),fill=(150,156,168),anchor='mm')
i.save(sys.argv[1],optimize=True)
