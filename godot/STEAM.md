# Préparer la sortie sur Steam

État : tout ce qui se fait sans compte Steamworks est dans le jeu. Ce document dit ce qui reste et les valeurs à recopier.

## À décider avant

- **Nom du studio**, pour les crédits (`scripts/plateforme/panneaux_plateforme.gd`) et la page du magasin.
- **Vraies marques** : le jeu cite des constructeurs et des modèles réels, et des enseignes de concessions portent leur nom. Pour
  un jeu vendu, faire vérifier ce point, ou passer à des noms inventés. Liste complète et façon de tout remplacer par un seul fichier : `MARQUES.md`.
- **Usage d'IA** : Steam demande de le déclarer dans le questionnaire de contenu.

## Quand l'identifiant d'application existe

1. Ajouter GodotSteam (GDExtension) dans `addons/`, vérifier qu'il existe pour la version de Godot du projet.
2. Écrire `scripts/plateforme/plateforme_steam.gd`, qui hérite de `Plateforme` (`debloquer`, `progresser`, `avancer`), et la choisir dans
   `Plateforme.choisir()` seulement si Steam répond. Sans Steam, le jeu doit toujours démarrer.
3. Exporter avec les préréglages « Linux boutique » et « Windows boutique » (`custom_features="boutique"` : pas de mode administrateur).

## Sauvegardes en ligne (Auto-Cloud)

Dossier du jeu : `BureauEtudesAuto` (Windows : `%APPDATA%` ; Linux : `~/.local/share`).

- À synchroniser : `sauvegarde.json`, `succes.json`.
- À ne pas synchroniser : `reglages.cfg` (propre à chaque machine), `*.bak`, `*.tmp`, `*_precedente.json`.

Une partie venue d'une version plus récente du jeu n'est ni chargée ni écrasée.

## Steam Deck

Au premier lancement sur Steam Deck (variable `SteamDeck=1`) : plein écran, qualité Moyenne, interface agrandie de 10 %, boutons de
la manette affichés. Menus et carnet vérifiés à 1280 × 800. Pas encore essayé sur un vrai Steam Deck.

## Succès

Les identifiants sont définitifs : les recopier tels quels dans Steamworks (« API Name »).

| Identifiant | Nom | Description | Palier |
|---|---|---|---|
| `PREMIERE_VOITURE` | Au travail ! | Rendre une première voiture à son propriétaire. | — |
| `PREMIERE_VIDANGE` | Les mains dans l'huile | Faire une vidange complète. | — |
| `CINQ_ETOILES` | Travail soigné | Obtenir cinq étoiles sur cinq pour une réparation. | — |
| `VOITURES_25` | L'habitude vient | Rendre 25 voitures. | 25 |
| `VOITURES_100` | Pilier du garage | Rendre 100 voitures. | 100 |
| `ESSAI_ROUTE` | À l'oreille | Faire un essai sur route pour trouver une panne. | — |
| `MECANICIEN` | Plus apprenti | Devenir mécanicien. | — |
| `GRANDE_MAISON` | Changement d'enseigne | Être embauché ailleurs qu'au Garage du Coin. | — |
| `CAP` | Diplôme en poche | Obtenir le CAP maintenance des véhicules. | — |
| `INGENIEUR` | Bureau d'études | Obtenir le diplôme d'ingénieur automobile. | — |
| `GARAGE` | Chez soi | Posséder un garage. | — |
| `GARAGES_3` | Petit empire | Posséder trois garages en même temps. | 3 |
| `VOITURE` | Au volant de la sienne | Acheter une voiture chez un concessionnaire. | — |
| `OCCASION` | Rien ne se perd | Vendre une pièce d'occasion. | — |
| `EPARGNE` | Bas de laine | Avoir 10 000 € sur soi. | 10000 |
| `KM_100` | Avaleur de bitume | Rouler 100 km avec la même voiture. | 100 |
| `VITESSE_200` | Pied au plancher | Atteindre 200 km/h. | 200 |
| `QUATRE_COINS` | Aux quatre coins | Visiter Les Pins, Port-Neuf, Valcombe et la Montagne. | 4 |
| `CONTROLE` | Vos papiers, s'il vous plaît | Se ranger et coopérer à un contrôle de police. | — |
| `PERMIS_BLANC` | Conduite exemplaire | Tenir 30 jours avec les douze points du permis. | — |
