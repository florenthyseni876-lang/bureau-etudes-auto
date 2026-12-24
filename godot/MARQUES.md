# Noms des marques et des modèles

**Décision du joueur, 24 décembre 2026 : des noms inspirés, pas les vrais.** Aucun nom réel n'est affiché ni livré avec le jeu.
Le choix des noms a été vérifié par une simple recherche ; ce n'est pas un avis juridique. Le jeu web n'est pas concerné.

## Où sont les noms

- `outils/noms_inspires.json` : la table (vrai nom → nom inspiré), avec les moteurs, les boîtes, les concessions et la liste des mots
  interdits. Le dossier `outils/` n'est pas exporté.
- `python3 godot/outils/noms_inspires.py` : applique la table aux données (`donnees/*.json`) et aux références des tests. Lancé à la fin
  de `outils/extraire_donnees.js` ; à relancer après avoir recalculé des références depuis le web. La seconde fois, rien ne change.
- Les identifiants internes (`clio4`, `concess_rd`…) restent : les parties enregistrées, le jeu à deux et les tests en dépendent.
  Ils ne sont jamais montrés. Ils restent en revanche lisibles dans les fichiers du jeu.

## Changer un nom

Le changer dans `outils/noms_inspires.json`, puis relancer le script. Les noms écrits dans les scripts (`monde.gd`, `concessions.gd`,
`visage.gd`, `gmp.gd`, « vieille Noroît IV ») se changent à la main.
Une partie enregistrée depuis le 24 décembre garde alors le nom inspiré qu'elle contenait.

## Anciennes parties

Converties à l'ouverture (version 2 → 3, `scripts/noyau/noms_anciens.gd`) : voitures possédées, clients en cours, historique, registre,
comptes. `donnees/anciens_noms.json` ne contient que des empreintes des anciens textes, illisibles. Les textes écrits par le joueur
(marque, créations du bureau d'études) ne sont jamais touchés.

## Contrôle

Test « Noms inspirés » (domaine `noyau`) : cherche, mots entiers, les marques, modèles et appellations réels dans les scripts, les données et
les textes livrés. Il échoue si l'un revient. Un nom qui n'est pas dans la liste des mots interdits lui échappe : l'y ajouter.

## Ce qui reste, à soumettre à un juriste

- **Les formes** : les carrosseries reprennent les proportions de vrais modèles (`donnees/carrosseries.json`), et `scripts/voitures/visage.gd`
  donne à chaque marque une calandre et des feux dans le style de son modèle d'origine. Changer les noms n'y change rien.
- **Les couleurs des concessions** (`scripts/monde/monde.gd`) rappellent celles des enseignes d'origine.
- **Les noms inspirés eux-mêmes**, volontairement évocateurs et gardés tels quels : Zuffen, Isarwerk, Dearwood et Lingotta rappellent
  des lieux liés aux constructeurs d'origine ; les Montbel (26, 28, 31, 38, 58) et les Ringel (N3 à N8) gardent une numérotation proche.
- **Les identifiants internes**, lisibles pour qui ouvre les fichiers du jeu.
