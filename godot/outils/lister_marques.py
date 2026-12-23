#!/usr/bin/env python3
"""Écrit godot/MARQUES.md : tous les noms de marques et de modèles réels du jeu, où ils se voient et d'où ils viennent.
Emploi : python3 godot/outils/lister_marques.py"""
import collections
import glob
import json
import os
import re

RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.chdir(RACINE)
MARQUES = ("Alfa Romeo|Alpine|Aston Martin|Audi|Bentley|BMW|Bosch|Brembo|Bugatti|Castrol|Chevrolet|Citroën|Cosworth|Cupra|Dacia|Dodge|"
           "Ferrari|Fiat|Ford|Garrett|Getrag|Honda|Hyundai|Jaguar|Kia|Koenigsegg|Lamborghini|Lancia|Lexus|Lotus|Maserati|Mazda|McLaren|"
           "Mercedes-Benz|Mercedes|Michelin|Mitsubishi|Nissan|Opel|Pagani|Peugeot|Porsche|PSA|Renault|Seat|Smart|Subaru|Tesla|Toyota|"
           "Volkswagen|Volvo|Škoda|Aisin|ZF")
MOTIF = re.compile(r"(?<!\w)(" + MARQUES + r")(?!\w)")
MODELES = re.compile(r"(?<!\w)(Golf|Clio|Mégane)(?!\w)")


def chaines(x):
    if isinstance(x, dict):
        for k, v in x.items():
            if not str(k).startswith("_"):
                yield from chaines(v)
    elif isinstance(x, list):
        for v in x:
            yield from chaines(v)
    elif isinstance(x, str):
        yield x


voitures = json.load(open("donnees/voitures.json", encoding="utf-8"))["voitures"]
l = ["# Marques et modèles réels dans le jeu", "",
     "Liste produite par `python3 godot/outils/lister_marques.py` (la relancer après un ajout). Rien n'est remplacé : le joueur décide.",
     "Ce document décrit ce que contient le jeu ; il ne remplace pas l'avis d'un juriste.", ""]

l += ["## 1. Façades, enseignes et carte", "",
      "Aucun logo : du texte. Origine : `scripts/monde/monde.gd` (enseigne, carte) et `scripts/carriere/concessions.gd` (panneaux).", "",
      "| Concession | Nom affiché | Où |", "|---|---|---|"]
for m in re.finditer(r'\{"id": "(concess\w*)", "nom": "([^"]+)", "court": "([^"]+)"', open("scripts/monde/monde.gd", encoding="utf-8").read()):
    if MOTIF.search(m.group(2) + m.group(3)):
        l.append("| `%s` | %s (carte : %s) | façade, porte, carte, annonces de vente |" % m.groups())

par = collections.defaultdict(list)
for v in voitures:
    par[v["mk"]].append(v["nom_complet"])
l += ["", "## 2. Voitures : %d modèles de %d marques" % (len(voitures), len(par)), "",
      "Origine : `donnees/voitures.json` (`mk` marque, `mo` et `gen` modèle, `nom_complet`, `libelle`). Vus dans le carnet, les clients de",
      "l'atelier, les concessions, les occasions, le garage du joueur. Copie des noms dans `donnees/travaux.json` (`modeles_clients`).", "",
      "| Marque | Modèles |", "|---|---|"]
for k in sorted(par, key=lambda k: (-len(par[k]), k)):
    l.append("| %s | %s |" % (k, ", ".join(sorted(par[k]))))

noms = sorted({v["eng"]["nom"] for v in voitures if re.search(r"dCi|TCe|HDi|TDI|TSI|TFSI|PureTech|EcoBoost|VTi|VVT|\(\w+\)", v["eng"]["nom"])})
l += ["", "## 3. Appellations de moteurs des constructeurs", "", "Origine : `donnees/voitures.json` (`eng.nom`).", "", ", ".join(noms) + "."]

be = sorted({s for s in chaines(json.load(open("donnees/bureau_etudes.json", encoding="utf-8"))) if MOTIF.search(s)})
l += ["", "## 4. Bureau d'études : moteurs et boîtes connus", "",
      "Origine : `donnees/bureau_etudes.json`. %d textes, proposés comme points de départ d'une conception." % len(be), ""] + ["- " + s for s in be]

l += ["", "## 5. Textes écrits dans les scripts", "", "| Fichier | Texte |", "|---|---|"]
for f in sorted(glob.glob("scripts/**/*.gd", recursive=True) + glob.glob("modules/*.gd")):
    if f.endswith(("monde.gd", "visage.gd", "gmp.gd")):
        continue
    vus = set()
    for ligne in open(f, encoding="utf-8"):
        if ligne.lstrip().startswith("#"):
            continue
        for s in re.findall(r'"([^"]*)"', ligne):
            if (MOTIF.search(s) or MODELES.search(s)) and s not in vus:
                vus.add(s)
                l.append("| `%s` | %s |" % (f, s.replace("|", "/")))

l += ["", "## 6. Formes", "",
      "Changer les noms ne suffit pas forcément : les carrosseries reprennent les proportions des vrais modèles",
      "(`donnees/carrosseries.json`) et `scripts/voitures/visage.gd` donne à chaque marque une calandre et des feux dans son style",
      "(par exemple « verticale » pour BMW, « lames » pour Mercedes-Benz). À soumettre aussi au juriste.", "",
      "## 7. Proposition : tout remplacer par un seul fichier", "",
      "`donnees/noms_affiches.json`, absent par défaut : le jeu reste tel qu'il est. S'il existe, il est lu une fois par `Catalogues` :", "",
      "```json", "{",
      '  "marques": {"Renault": "Nom inventé"},',
      '  "modeles": {"clio4": "Nom inventé IV"},',
      '  "moteurs": {"1.5 dCi 90": "1.5 diesel 90"},',
      '  "lieux": {"concess_rd": {"nom": "Vallon Automobiles", "court": "Vallon Auto"}},',
      '  "textes": {"BMW B58 3.0 · 6 en ligne twin-scroll": "3.0 · 6 en ligne double entrée"}', "}", "```", "",
      "- Les identifiants (`clio4`, `concess_rd`) et le champ `mk` ne changent pas : sauvegardes, calculs, tests comparés au web et style",
      "  des calandres continuent de marcher. Seuls les noms affichés changent.",
      "- À modifier dans le code : `Catalogues` (réécrit `nom_complet`, `libelle`, `eng.nom`, ajoute `marque_affichee`), les affichages qui",
      "  lisent `mk` (carnet, `pieces_auto.gd`, `concessions.gd`), les enseignes de `monde.gd`, les textes de la partie 5.",
      "- Un test refuserait alors toute marque de cette liste dans un texte affiché : rien ne pourrait être oublié.",
      "- Limite : les parties déjà enregistrées gardent les anciens noms dans leur historique.", ""]
open("MARQUES.md", "w", encoding="utf-8").write("\n".join(l))
print("MARQUES.md : %d voitures, %d marques, %d textes du bureau d'études" % (len(voitures), len(par), len(be)))
