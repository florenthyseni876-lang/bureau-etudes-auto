#!/usr/bin/env python3
"""Remplace tous les noms réels (marques, modèles, moteurs, boîtes, concessions) par les noms inspirés choisis par le joueur.
Table : outils/noms_inspires.json (jamais livrée avec le jeu). Rejouable : la seconde fois, rien ne change.
Emploi, après une nouvelle extraction du web :  python3 godot/outils/noms_inspires.py
Écrit aussi donnees/anciens_noms.json : empreintes (illisibles) des anciens noms → nouveaux, pour convertir les anciennes parties."""
import glob
import hashlib
import json
import os
import re

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
TABLE = "outils/noms_inspires.json"
T = json.load(open(TABLE, encoding="utf-8"))
MK = T["marques"]


def lire(f):
    brut = open(f, encoding="utf-8").read()
    return brut, json.loads(brut)


def ecrire(f, brut, d):
    """Garde la mise en forme du fichier (une ligne, ou une espace par niveau)."""
    texte = json.dumps(d, ensure_ascii=False, indent=1) if "\n" in brut.strip() else json.dumps(d, ensure_ascii=False, separators=(",", ":"))
    texte = re.sub(r"(\d)e-0(\d)", r"\1e-\2", texte) + ("\n" if brut.endswith("\n") else "")
    if texte != brut:
        open(f, "w", encoding="utf-8").write(texte)
        print("écrit", f)


def moteur(nom, eng, modele):
    """« 1.5 dCi 90 » → « 1.5 diesel 90 » : cylindrée, architecture utile, énergie ou suralimentation, puissance."""
    if eng.get("ev"):
        kw = re.search(r"\d+ kW", nom).group(0)
        return kw if "lectrique" in modele else "électrique " + kw
    m = re.match(r"([\d.]+)( V\d+)?( flat)?", nom)
    ch = re.search(r" (\d{2,3})( \(\w+\))?$", nom)              # la puissance annoncée ; « 220 d » n'en est pas une
    genre = "diesel" if eng["fuel"] == "diesel" else {"turbo": "turbo", "biturbo": "biturbo"}.get(eng["asp"], "" if m.group(2) or m.group(3) else "essence")
    return " ".join(x for x in [m.group(1), (m.group(2) or "").strip(), "à plat" if m.group(3) else "", genre, ch.group(1) if ch else str(eng["ch"])] if x)


# ─── voitures : la table garde les anciens noms (pour les parties enregistrées et les références) ───
brut, V = lire("donnees/voitures.json")
anciens = T.setdefault("anciens", {})
for v in V["voitures"]:
    if v["mk"] in MK:                                 # noms réels : extraction toute fraîche
        anciens[v["id"]] = {"mk": v["mk"], "mo": v["mo"], "nom": v["nom_complet"], "eng": v["eng"]["nom"], "neuf": moteur(v["eng"]["nom"], v["eng"], T["modeles"][v["id"]])}
    a = anciens[v["id"]]
    nom = T["modeles"][v["id"]]
    g = re.match(r"(.*) ([IVX]+)$", nom)
    v["mk"] = MK[a["mk"]]
    v["mo"], v["gen"] = (g.group(1), g.group(2)) if g else (nom, "")
    v["nom_complet"] = nom
    v["eng"]["nom"] = a["neuf"]
    v["eng"].pop("code", None)                        # code usine : jamais affiché
    v["libelle"] = "%s %s %s" % (v["mk"], nom, a["neuf"])
ecrire("donnees/voitures.json", brut, V)
neufs = {v["id"]: v for v in V["voitures"]}

brut, B = lire("donnees/boites.json")
for b in B["boites"]:
    b.pop("code", None)
ecrire("donnees/boites.json", brut, B)

# ─── textes entiers : ancien → nouveau ───
textes = dict(T["textes"])
textes.update(MK)
for i, a in anciens.items():
    n = neufs[i]
    mo = T["modeles"][i].rsplit(" ", 1)[0] if n["gen"] else T["modeles"][i]
    for x, y in [(a["nom"], n["nom_complet"]), (a["mk"] + " " + a["nom"], n["mk"] + " " + n["nom_complet"]), (a["mk"] + " " + a["mo"], n["mk"] + " " + mo),
                 (a["nom"] + " " + a["eng"], n["nom_complet"] + " " + a["neuf"]), (a["mk"] + " " + a["nom"] + " " + a["eng"], n["libelle"]), (a["eng"], a["neuf"])]:
        if x != y:
            textes[x] = y


def convertir(x):
    if isinstance(x, dict):
        return {k: (v if k.startswith("_") else convertir(v)) for k, v in x.items()}
    if isinstance(x, list):
        # modèle d'un client : [marque, « modèle moteur », genre, identifiant]
        if len(x) == 4 and isinstance(x[3], str) and x[3] in neufs and isinstance(x[0], str):
            n = neufs[x[3]]
            return [n["mk"], n["nom_complet"] + " " + n["eng"]["nom"], x[2], x[3]]
        return [convertir(v) for v in x]
    if isinstance(x, str):
        y = x if x.isdigit() else textes.get(x, x)          # « 206 » seul : une vitesse ou une masse, pas une voiture
        for p, q in T["phrases"].items():
            y = y.replace(p, q)
        return y
    return x


for f in sorted(glob.glob("donnees/*.json")) + sorted(glob.glob("tests/domaines/*_references.json")):
    if os.path.basename(f) in ("voitures.json", "boites.json", "anciens_noms.json"):
        continue
    brut, d = lire(f)
    n = convertir(d)
    if n != d:
        ecrire(f, brut, n)

# ─── parties enregistrées : empreinte de l'ancien nom → nouveau nom (aucun nom réel lisible n'est livré) ───
for z, l in T["lieux"].items():
    for x, y in T["anciens_lieux"][z].items():
        textes[x] = l[y]
table = {hashlib.md5(k.encode()).hexdigest()[:12]: v for k, v in sorted(textes.items(), key=lambda e: e[1]) if k != v}
sortie = json.dumps({"_role": "Conversion des parties d'avant les noms inspirés : empreinte md5 (12 signes) d'un ancien texte → nouveau texte. Écrit par outils/noms_inspires.py.",
                     "debuts": sorted({hashlib.md5(k.split(" ")[0].encode()).hexdigest()[:12] for k, v in textes.items() if k != v}),
                     "noms": table}, ensure_ascii=False, indent=1) + "\n"
if not os.path.exists("donnees/anciens_noms.json") or open("donnees/anciens_noms.json", encoding="utf-8").read() != sortie:
    open("donnees/anciens_noms.json", "w", encoding="utf-8").write(sortie)
    print("écrit donnees/anciens_noms.json", len(table))
json.dump(T, open(TABLE, "w", encoding="utf-8"), ensure_ascii=False, indent="\t")
