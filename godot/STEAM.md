# Préparer la sortie sur Steam

État : le code qui se fait sans compte Steamworks est dans le jeu. Ce document dit ce qui reste, qui doit le faire, et les valeurs à recopier.

## Reste à faire : par le joueur

Personne d'autre ne peut le faire : ces étapes demandent une identité, un paiement ou une décision.

**À décider** (bloque le reste)

- [ ] **Nom du studio**, pour les crédits (`scripts/plateforme/panneaux_plateforme.gd`) et la page du magasin.
- [ ] **Nom du jeu** définitif : le projet s'appelle encore « Bureau d'Études Auto — Carrière de mécanicien (prototype) ».
- [x] **Marques** : décidé le 24 décembre 2026, noms inspirés à la place des vrais. Reste à faire vérifier par un juriste les formes des
      carrosseries, les couleurs des concessions et les noms choisis : `MARQUES.md`.
- [ ] **Prix**, langue (français seulement aujourd'hui), date ; sortie complète ou accès anticipé.

**Compte Steamworks** (chiffres lus dans la documentation de Steam en décembre 2026, à revérifier au moment de s'inscrire)

- [ ] S'inscrire comme éditeur : identité, banque, impôts. Steam annonce 15 à 30 jours pour les papiers et la vérification.
- [ ] Payer les frais du jeu : 100 dollars, non remboursables, récupérables après 1 000 dollars de ventes. On reçoit l'identifiant d'application.
- [ ] Prévoir les délais : au moins 21 jours entre ce paiement et la sortie (30 jours dans une version plus ancienne de la page), et une
      page « bientôt disponible » publique au moins deux semaines avant. Steam contrôle aussi la page et le jeu avant de les accepter.
- [ ] Remplir le questionnaire de contenu : âge conseillé (travail au noir, poursuites de police), **usage d'IA** à déclarer.

**Essais que seuls de vrais appareils permettent**

- [ ] Un ordinateur Windows ordinaire : fluidité, son, pare-feu au premier « Jouer à deux ».
- [ ] Deux ordinateurs, puis deux connexions Internet, pour le jeu à deux.
- [ ] Un vrai Steam Deck : lisibilité, fluidité, autonomie, clavier à l'écran (Steam + X) pour le prénom, les messages et l'adresse.

## Reste à faire : par nous

**Sans attendre le compte**

- [ ] Si le nom change : refaire l'image de démarrage (`outils/image_demarrage.py`).
- [ ] Icône du jeu et numéro de version : aucun des deux n'existe encore dans le projet ni dans les exports.
- [ ] Appliquer les noms choisis (studio, jeu) ; retirer « Prototype » du nom et de la description des exports.
- [ ] Images du magasin : 920 × 430, 462 × 174, 1232 × 706, 748 × 896 ; bibliothèque : 600 × 900, 3840 × 1240, logo de 1280 de large, 920 × 430 ;
      icônes 256 × 256 et 184 × 184. Le nom du jeu doit y être lisible.
- [ ] Captures d'au moins 1920 × 1080 (celles du dossier `captures/` sont trop petites), bande-annonce, texte de la page.
- [ ] Configuration minimale et conseillée : à mesurer sur de vraies machines, nos mesures viennent d'un rendu logiciel.
- [ ] Images des succès (une débloquée, une verrouillée par succès).

**Avec l'identifiant d'application** : les trois sections suivantes (GodotSteam, jeu à deux, sauvegardes en ligne), puis un envoi d'essai sur
une branche privée, installé et lancé par Steam sur Windows et sur Steam Deck.

## Quand l'identifiant d'application existe

1. Ajouter GodotSteam (GDExtension) dans `addons/`, vérifier qu'il existe pour la version de Godot du projet.
2. Écrire `scripts/plateforme/plateforme_steam.gd`, qui hérite de `Plateforme` (`debloquer`, `progresser`, `avancer`), et la choisir dans
   `Plateforme.choisir()` seulement si Steam répond. Sans Steam, le jeu doit toujours démarrer.
3. Exporter avec les préréglages « Linux boutique » et « Windows boutique » (`custom_features="boutique"` : pas de mode administrateur).

## Jouer à deux par Steam

Écrit et testé avec un **faux Steam** : `scripts/reseau/transport_steam.gd` (salon réservé aux amis, invitation, messages). Il se
branche au même endroit que le réseau local, sans aucune règle de jeu en plus. Il s'active tout seul quand l'objet « Steam » de GodotSteam
est là **et** qu'il a les fonctions attendues ; sinon le jeu garde le réseau local et écrit dans le journal ce qui diffère.

**Pas encore essayé avec Steam.** Les noms des fonctions et des signaux, leur nombre d'arguments et les champs des messages
(`identity`, `payload`) ont été comparés au code source de GodotSteam de juillet 2025 (proposition n° 873). Si la version choisie
diffère, `TransportSteam.manques(Engine.get_singleton("Steam"))` donne la liste des écarts, à corriger en tête du fichier. Ce contrôle
porte sur les noms et le nombre d'arguments, pas sur leur ordre ni leur sens.

**Ne peut être essayé qu'avec l'identifiant d'application**, deux comptes Steam et deux ordinateurs :

- démarrage de Steam (à faire dans `plateforme_steam.gd`, avant que le module « reseau » se branche : priorité 95, puis 96) ;
- ouverture du salon, fenêtre d'invitation, ami qui accepte en jeu (`join_requested`) ;
- ami qui accepte jeu fermé (`+connect_lobby` sur la ligne de commande ; à autoriser dans Steamworks) ;
- messages à travers deux connexions Internet : délai, pertes, positions fluides ;
- départ, coupure du réseau, mise en veille, fermeture de Steam pendant la partie ;
- fenêtre de Steam par-dessus le jeu, et sur Steam Deck.

En dehors d'une partie à deux, c'est `Plateforme.avancer()` qui doit appeler `run_callbacks` : sans cela, les invitations n'arrivent pas.

## Sauvegardes en ligne (Auto-Cloud)

Dossier du jeu : `BureauEtudesAuto` (Windows : `%APPDATA%` ; Linux : `~/.local/share`).

- À synchroniser : `sauvegarde.json`, `succes.json`, `constructeur.json` (carrière de constructeur), `bureau_libre.json` (mode libre).
- À ne pas synchroniser : `reglages.cfg` (propre à chaque machine), `*.bak`, `*.tmp`, `*.v2` (partie d'avant une conversion), `*_precedente.json`.

Une partie venue d'une version plus récente du jeu n'est ni chargée ni écrasée.

## Steam Deck

Au premier lancement sur Steam Deck (variable `SteamDeck=1`) : plein écran, qualité Moyenne, interface agrandie de 10 %, boutons de
la manette affichés. Vérifiés à 1280 × 800, à la manette seule (tests « manette » et « plateforme ») : menus, carnet, concessions, carte,
personnalisation, achat à deux. Pas encore essayé sur un vrai Steam Deck.

Demandent un clavier (sur Steam Deck : Steam + X) : le prénom, un message libre (des phrases toutes prêtes existent), l'adresse et le code
d'une partie en réseau local. L'invitation par Steam n'en demande pas.

## Licences à fournir avec le jeu

Affichées dans le menu, « Crédits » :

- Godot Engine (MIT) et ses composants libres : textes donnés par le moteur lui-même.
- DejaVu Sans, police des symboles : `ressources/noyau/symboles_licence.txt`. Vente permise avec le jeu, pas de la police seule.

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

## Sources

[Inscription](https://partner.steamgames.com/doc/gettingstarted/onboarding) ·
[Frais](https://partner.steamgames.com/doc/gettingstarted/appfee) ·
[Programme](https://partner.steamgames.com/steamdirect) ·
[Images du magasin](https://partner.steamgames.com/doc/store/assets/standard) ·
[Images de la bibliothèque](https://partner.steamgames.com/doc/store/assets/libraryassets)
