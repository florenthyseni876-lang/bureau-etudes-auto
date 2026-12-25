# Plan de portage complet vers Godot

## Où en est le jeu (25 décembre 2026, version 0.9.0)

**Les lots 0 à 13 et 15 sont portés** ; les manques relevés par l'audit sont corrigés ([PARITE.md](PARITE.md)). Le jeu se joue de l'embauche
à la carrière de constructeur, seul ou à deux sur le même réseau.

| Fait depuis le portage | Où |
|---|---|
| Noms inspirés à la place des vraies marques, anciennes parties converties | `MARQUES.md`, `scripts/noyau/noms_anciens.gd` |
| Le jeu ne ralentit plus au fil des jours (longue partie de 40 trimestres mesurée) | `outils/longue_seance.sh` |
| Voitures et moteurs en 3D fabriqués sans arrêter l'image | `scripts/voitures/`, `scripts/bureau_etudes/vue_3d_be.gd` |
| Nom, icône provisoire, version avec date et commit | `scripts/plateforme/version_jeu.gd` |
| Essai de fluidité à copier, « Signaler un problème » | `scripts/plateforme/` |

**Reste à faire**

| Quoi | Qui |
|---|---|
| Essai sur un vrai Windows avec carte graphique (GTX 1660 du joueur) : essai de fluidité, son, pare-feu, dossier du signalement | joueur |
| Essai à deux sur deux ordinateurs | joueur |
| Nom du studio, prix, compte Steamworks, avis d'un juriste sur les formes et les noms | joueur |
| Lot 14 : GodotSteam (`plateforme_steam.gd`), dès que l'identifiant d'application existe | architecte |
| Réglages de qualité d'après les vrais chiffres ; configuration minimale et conseillée | architecte |
| Images du magasin, bande-annonce, icône définitive | à répartir |

Le reste de ce document est le plan d'origine, gardé pour l'histoire du portage.

## Plan d'origine

Objectif : porter tout le jeu web (`js/`, ≈ 39 300 lignes) dans Godot 4.7, en lots indépendants confiés à des
spécialistes en parallèle. Règles communes, droits par dossier et méthode de fusion : [ARCHITECTURE.md](ARCHITECTURE.md).

**Ordre** : rendre le jeu jouable le plus tôt possible. Priorité 1 = une ville complète, toutes les voitures, tous les
travaux d'atelier et la carrière de mécanicien. Ensuite la vie de la ville, l'entreprise, la voiture du joueur, la
police, les régions, puis le mode « Bureau d'études » d'origine, Steam et le multijoueur.

**Tailles** (lignes web à porter, effort indicatif d'un spécialiste) : **S** < 800 lignes (2-3 jours) · **M** 800-2 000
(1 semaine) · **L** 2 000-3 500 (2 semaines) · **XL** > 3 500 ou forte part 3D (3 semaines ou plus, découpable).

**Recette de chaque lot** : ses tests (dans `tests/domaines/<domaine>.gd`) passent avec tous les autres ; captures
1280 × 720 dans `captures/<domaine>_*.png` aux mêmes types de vues que la version web (`outils/captures_web.js` à
compléter) ; coût de la logique toujours < 8 ms par image ; rapport avec SHA, valeurs mesurées, écarts à la référence.

## Vue d'ensemble

| Lot | Domaine | Références web (lignes) | Taille | Dépend de | Vague |
|---|---|---|---|---|---|
| 0 | Fondations (fait) | — | — | — | 0 |
| 1 | Voitures : 66 modèles 3D | 44, 44b, 44c, 44h, 44u, 44v (3 559) | XL | 0 | 1 |
| 2 | Monde : la ville complète | 40, 45, 45b, 45c, 45g, 45k, 45p (3 855) | XL | 0 | 1 |
| 3 | Conduite complète | 40p, 40m, 40s, 40v, 40c, 40e, 40w, 07c (2 334 + 266) | M | 0 (1 pour les cockpits) | 1 |
| 4a | Atelier : travaux, clients, stock | 41, 59, 55, 50 (1 329) | M | 0 (1, 2 pour les lieux) | 1 |
| 4b | Atelier : gestes et vue rapprochée | 46, 46m, 46u, 46z, 47 (2 512) | L | 1, 4a | 2 |
| 4c | Pannes et diagnostic | 51, 51b (346) + parties de 41 et 46 | S | 4a, 4b | 2 |
| 5 | Carrière de mécanicien | 42, 42d, 43, 48, 49 (1 903) | M | 4a | 2 |
| 6 | Circulation et piétons | 53, 53c, 60b (1 250) | M | 1, 2 | 2 |
| 7 | Carte et mini-carte | 45rm, 61 (410) | S | 2 | 2 |
| 8 | Ambiance sonore | 40x (2 471) | M | 2 | 2 |
| 9 | Entreprise et immobilier | 52, 52a, 52u, 57, 60, 65, 66, 54 (3 168) | L | 5 | 3 |
| 10 | Ma voiture, dépannage, tuning | 63, 63b, 58 (2 923) | L | 1, 3, 4b | 3 |
| 11 | Régions et autoroute | 45r, 45r1-4, 45ra, 45rd, 45rn, 45rt, 45rv, 64 (3 196) | XL | 2, 6 | 3 |
| 12 | Police | 62, 62i, 62n, 62v (3 528) | L | 6, 10 | 4 |
| 13 | Bureau d'études (mode d'origine) | 01-31, 07b (5 827) | XL | 0 ; lien avec 5 | 4 |
| 14 | Steam | — | M | toutes les vagues jouables | 4 |
| 15 | Multijoueur (Steam Networking) | 56 (498) + règles à deux dans 41, 42, 57 | L | 14, 5, 9 | 5 |

Vague 1 : quatre lots en parallèle (1, 2, 3, 4a). À la fin de la vague 2, le jeu est **jouable de bout en bout** :
ville complète, toutes les voitures, tous les travaux d'atelier avec leurs gestes, pannes, carrière de mécanicien,
circulation, carte et sons. Vague 3 : la vie d'entrepreneur et la voiture du joueur. Vague 4-5 : le reste.

## Lot 0 — Fondations (fait, architecte)

Autoloads `Partie`, `Sauvegarde` (versionnée, migrations), `Reglages`, `Interface` (thème, notifications, panneaux),
`Catalogues` ; `Panneau` générique ; `ModuleDomaine` (modules découverts) ; données converties
(`outils/extraire_donnees.js` → `donnees/` : voitures, carrosseries, pièces, travaux, pannes, tuning, emplois, stock) ;
lanceur unique des tests et des captures ; workflow d'exports. Tests : `tests/domaines/noyau.gd`.

## Lot 1 — Voitures : les 66 modèles en 3D

- **Références** : `js/44-meca-voitures.js` (fiches, moteurs, points d'ancrage, capacités), `js/44b-meca-carrosserie.js`
  (carrosseries par familles et silhouettes, lissage), `js/44c` (châssis, suspensions, freins réels), `js/44h` (habitacle),
  `js/44u` (dessous : carter, échappement, boîte), `js/44v` (aérations, calandres).
- **Godot** : `scripts/voitures/` — générateur de carrosserie à partir de `Catalogues.carrosserie(id)` (remplace la
  silhouette unique de `vehicule/carrosserie.gd`), habitacle et dessous par modèle, points d'ancrage (bouchon de vidange,
  filtre, capot, roues…) au même nom que `MWCARS.anchor`, LOD (2 niveaux) et cache de maillages par modèle.
  `Voiture` reçoit `modele_id` et prend sa physique dans `Catalogues.fiche_physique(id)`.
- **Recette** : les 66 modèles se construisent sans erreur ; aucune silhouette identique (même test que `52-meca-studio.js`) ;
  pièces pas enfoncées dans la tôle (`46-meca-lissage.js`) ; capture « studio » profil + 3/4 de chaque modèle ;
  temps de construction d'un modèle < 30 ms (cache) ; 0-100 et vmax de 10 modèles comparés aux fiches web (`MWPHYS.performances`).
- **Dépend de** : lot 0. Les lots 3, 4b, 6 et 10 utiliseront ses points d'ancrage.

## Lot 2 — Monde : la ville complète

- **Références** : `js/40-meca-monde.js` (zones, joueur, murs, téléportations, horaires), `js/45-meca-decor.js`,
  `js/45b-meca-ville.js` (quartiers, rues), `js/45c-meca-garages.js` (garages 1 à 7, ponts, établis, étagères),
  `js/45g-meca-ateliers.js` (ateliers de préparation), `js/45k-meca-concessions.js`, `js/45p-meca-rendu.js` (qualité,
  lumières, ombres).
- **Godot** : `scripts/monde/` (hérite de la ville du prototype) — plan de la ville de la version web (coordonnées des
  zones, rues, places), tous les garages avec leurs ponts (classe `PontElevateur` réutilisée), concessions, appartement,
  banque, école, magasin de pièces ; `Ville.hauteur_sol`, murs ; API `Monde.zone(id)` (équivalent `MW.zone`).
  Même niveau visuel que la rue du prototype (meilleure que le web) et atelier au niveau de la remarque du joueur.
- **Recette** : toutes les zones de `MW.zones` existent (test comme `10-meca-monde.js`) ; aucune rue bloquée par un mur
  (test « voies dégagées ») ; garages : nombre de ponts, établi, étagère ; captures web / Godot des vues de
  `tests/outils-monde.js` (VUES) ; rue de jour < 600 appels de rendu en qualité haute.
- **Dépend de** : lot 0.

## Lot 3 — Conduite complète

- **Références** : `js/40p` et `js/40m` (déjà portés : à compléter par chocs entre véhicules, mode dégradé de panne,
  limiteur constructeur, réglages de tuning), `js/40s` (ressenti : secousses, vibrations, caméra), `js/40v` (compteurs),
  `js/40c` (cockpit par modèle), `js/40e` (commandes, aides), `js/40w` (son moteur : diesel, électrique, double embrayage,
  pannes), `js/07c-boites.js` (spécifications des boîtes, MWBOX).
- **Godot** : `scripts/vehicule/` — `GroupeMotopropulseur` avec MWBOX (auto, DCT, électrique), sons par carburant,
  cockpit par modèle (avec le lot 1), réglages de conduite (aides, sensibilité, manette : retour de force si possible).
- **Recette** : `MWPHYS.performances` de 10 modèles (0-100, vmax, freinage, braquage) à ±5 % de la version web ;
  sons enregistrés (WAV) diesel / essence / électrique ; tests de la conduite actuels toujours verts.
- **Dépend de** : lot 0 ; lot 1 pour les cockpits par modèle.

## Lot 4a — Atelier : travaux, clients, stock

- **Références** : `js/41-meca-travaux.js` (clients, fiches, devis, facture, note, paie, inventaire, outils),
  `js/59-meca-stock.js` (réserves, commandes, livraisons), `js/55-meca-auto.js` (travail automatique), `js/50-meca-guide.js` (guide).
- **Godot** : `scripts/atelier/` (reprend `scripts/travaux/atelier.gd` du prototype, généralisé) : file de clients par
  garage, tous les modèles de travaux de `Catalogues.modeles_travaux()`, devis et facture en `Panneau`, stock du garage et
  commandes, outils et inventaire, note et réputation, travail automatique. La vidange du prototype devient un cas du
  système général.
- **Recette** : pour chaque modèle de travaux, un client arrive, le devis et la facture égalent ceux de `MWJ.quote`
  (mêmes entrées) ; stock : commande, livraison le lendemain, capacité ; scénarios de `12-meca-travaux.js` portés.
- **Dépend de** : lot 0 ; lot 2 pour les autres garages (au début, le Garage du Coin suffit).

## Lot 4b — Gestes et vue rapprochée

- **Références** : `js/46-meca-gestes.js` (tous les gestes : roues, freins, distribution, embrayage, boîte…),
  `js/46m` (menu d'actions), `js/46u` (gestes sous la voiture), `js/46z` (vue rapprochée, caméra autour de la zone),
  `js/47-meca-finition.js` (contrôle final, essai).
- **Godot** : `scripts/atelier/gestes/` — un fichier par famille de gestes, sur les points d'ancrage du lot 1 ; vue
  rapprochée (caméra orbitale, menu d'actions au clic ou à la manette) ; la vidange du prototype refaite dans ce cadre.
- **Recette** : scénarios `16-meca-gestes.js`, `46-meca-zoom*.js` portés (vidange, plaquettes complètes à la souris et à la
  manette) ; chaque geste a sa durée de maintien web ; captures de chaque famille de gestes.
- **Dépend de** : lots 1 et 4a.

## Lot 4c — Pannes et diagnostic

- **Références** : `js/51-meca-pannes.js`, `js/51b-meca-boites-donnees.js`, diagnostic dans `js/41` et `js/46` (essai
  routier, valise, inspection).
- **Godot** : `scripts/atelier/pannes/` — symptômes (`Catalogues.symptomes()`), essais routiers, valise de diagnostic,
  pièces « réellement » usées, client mécontent si la panne n'est pas résolue.
- **Recette** : chaque symptôme a une cause trouvable ; note et paie identiques à la version web pour 5 scénarios types.
- **Dépend de** : 4a, 4b.

## Lot 5 — Carrière de mécanicien

- **Références** : `js/42-meca-carriere.js` (emplois, compétences, diplômes, promotions, prêts, missions, fondation de
  la marque), `js/42d-meca-concession.js`, `js/43-meca-noir.js` (travail au noir), `js/48-meca-occasion.js`,
  `js/49-meca-arnaque.js`.
- **Godot** : `scripts/carriere/` — `Catalogues.emplois()`, paie par travail et par semaine, expérience par compétence,
  diplômes, concession (achat et vente), occasions, arnaques ; tous les écrans en `Panneau`.
- **Recette** : scénarios `13-meca-carriere.js`, `14-meca-noir.js`, `19-meca-occasion.js`, `20-meca-arnaque.js` portés ;
  paie par poste identique à `MWC.paieInfo`.
- **Dépend de** : 4a.

## Lot 6 — Circulation et piétons

- **Références** : `js/53-meca-vie.js`, `js/53c-meca-voitures-ville.js`, `js/60b-meca-personnages.js`.
- **Godot** : `scripts/circulation/` — voitures de ville sur un graphe de voies (poursuite de points comme
  `ConducteurAuto`, priorités, feux), piétons articulés (remplace la silhouette du client : tronc, bras, jambes, vêtements),
  MultiMesh et LOD pour tenir 50 voitures et 80 piétons.
- **Recette** : 10 minutes simulées sans accident entre voitures de l'IA ; pas de voiture bloquée plus de 30 s ;
  coût < 3 ms par image avec la densité maximale.
- **Dépend de** : 1, 2.

## Lot 7 — Carte et mini-carte (S)

`js/45rm-meca-carte.js`, `js/61-meca-plan.js` → `scripts/carte/` : mini-carte (viewport vu de dessus ou plan dessiné),
grande carte en `Panneau`, repères des lieux et de la mission. Recette : chaque zone apparaît à la bonne place. Dépend de 2.

## Lot 8 — Ambiance sonore (M)

`js/40x-meca-ambiance.js` (2 471 lignes) → `scripts/son/` : sons de ville, atelier (compresseur, outils), météo,
intérieurs, voisinage ; mixage par bus Godot (`Master`, `Moteur`, `Ambiance`, `Interface`) ; réglages de volume par bus.
Recette : enregistrements WAV de 5 ambiances ; coût audio < 1 ms par image. Dépend de 2.

## Lot 9 — Entreprise et immobilier (L)

`js/52-meca-immo.js`, `js/52a-meca-logements.js`, `js/52u-meca-usines.js`, `js/57-meca-societe.js`,
`js/60-meca-employes.js`, `js/65-meca-gestion.js`, `js/66-meca-patron.js`, `js/54-meca-admin.js` → `scripts/entreprise/` :
achat de garages et logements, société (prêts, charges, dividendes), employés et leur IA de travail, registre de
gestion, réglages du patron. Recette : scénarios `42-meca-societe.js`, `54-meca-gestion.js`, `55-meca-patron.js`,
`56-meca-cumul.js` portés (hasard fixé, sommes recoupées). Dépend de 5.

## Lot 10 — Ma voiture, dépannage, tuning (L)

`js/63-meca-depannage.js`, `js/63b-meca-ma-voiture.js`, `js/58-meca-tuning.js` → `scripts/ma_voiture/`, `scripts/tuning/` :
usure et pannes de la voiture du joueur (mode dégradé), dépanneuse, ateliers de préparation, pièces de tuning
(`Catalogues.tuning()`), peinture, jantes, banc de puissance, contrôle technique. Recette : scénario `43-meca-tuning.js`
porté ; gains de puissance et d'accélération mesurés identiques à la version web. Dépend de 1, 3, 4b.

## Lot 11 — Régions et autoroute (XL)

`js/45r*` (port, banlieue, campagne, montagne, raccords, réseau de routes, décor), `js/45ra-meca-autoroute.js`,
`js/64-meca-liaisons.js` → `scripts/regions/` : chargement par secteurs (streaming), relief, routes et raccords,
autoroute ; décor procédural en MultiMesh. Recette : tests de `tests/outils-monde.js` portés (sens de circulation,
jonctions, voies dégagées, obstacles) ; captures des VUES ; mémoire < 1,5 Go en Ultra. Dépend de 2, 6.

## Lot 12 — Police (L)

`js/62-meca-police.js`, `js/62i` (IA), `js/62n` (routes), `js/62v` (voitures) → `scripts/police/` : patrouilles,
contrôles, amendes, poursuites, conformité des voitures (avec le tuning). Recette : scénarios de police de la version web
portés (contrôle, amende, poursuite, interpellation). Dépend de 6, 10.

## Lot 13 — Bureau d'études, le mode d'origine (XL)

`js/01` à `js/31` (conception de moteurs, combustion, banc, boîtes, essais, endurance, carrosserie, carrière
d'ingénieur, concurrents, compétition, marketing) → `scripts/bureau_etudes/` : écrans en `Panneau`, moteur 3D
(`07-moteur-3d.js`), graphiques (courbes de couple), essais en scène. Lien avec la carrière de mécanicien : la
fondation de sa marque (`MWC.foundBrand`) ouvre ce mode. Recette : scénarios `02` à `07` et `09` portés ; valeurs
moteur identiques à `js/03-moteur.js` pour les moteurs tout prêts. Dépend de 0 (peut commencer tôt, en parallèle).

## Lot 14 — Steam (M)

GodotSteam (GDExtension) dans `addons/`, `steam_appid.txt` pour le développement ; `scripts/steam/` : initialisation,
succès (premières étapes de chaque lot : première vidange, premier garage acheté…), Steam Cloud (Auto-Cloud sur
`user://` = dossier `BureauEtudesAuto`), Steam Input (configuration par défaut), écran à 1280 × 800 (Steam Deck),
dépôts SteamPipe pour Linux et Windows. Le jeu doit toujours démarrer sans Steam (tests, exports hors Steam).
Dépend des vagues jouables. Page du magasin : textes et captures fournis à partir de `captures/`.

## Lot 15 — Multijoueur (L)

`js/56-meca-reseau.js` (PeerJS dans le web) → `scripts/reseau/` sur Steam Networking (GodotSteam, lobbies, invitations
d'amis) avec repli ENet pour les tests en local : présence de l'autre joueur, clients et gestes à deux, argent commun,
messages. Recette : scénario `41-meca-deux-joueurs.js` porté avec deux instances locales. Dépend de 14, 5, 9.

## Suivi

Le coordinateur tient ce tableau à jour (lot, branche, état, SHA fusionné). Chaque lot met à jour la table des
événements et des API dans ARCHITECTURE.md et ajoute ses captures de comparaison web / Godot.
