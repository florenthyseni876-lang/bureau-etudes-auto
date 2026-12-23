# Bureau d'Études Auto — version Godot

> Portage complet en cours : voir [ARCHITECTURE.md](ARCHITECTURE.md) (règles communes, autoloads, panneaux, modules,
> tests) et [PLAN.md](PLAN.md) (lots de portage). Ce qui suit décrit le prototype de départ et le mode d'emploi.

Tranche verticale du mode « Carrière de mécanicien » de Bureau d'Études Auto, refaite dans **Godot 4** (GDScript)
pour la comparer avec la version web (three.js) avant de décider d'un portage complet et d'une sortie sur Steam.

La version web reste la **référence du gameplay** : la physique de conduite, le moteur, la boîte, les gestes de la vidange,
les prix et la paie viennent de ses fichiers (voir « Correspondance avec la version web » plus bas).

## Contenu

- **Un morceau de ville** autour du Garage du Coin : rue principale (deux voies et stationnement), carrefour avec passages
  piétons et feux, rue transversale, trottoirs, immeubles, arbres, lampadaires, voitures garées. Jour et nuit (fenêtres et
  lampadaires allumés la nuit), ambiance sonore de rue (rumeur de la circulation, oiseaux le jour, grillons la nuit).
- **La voiture du joueur** : une compacte générique type Golf, sans logo (1.4 turbo 125 ch, 1 250 kg, boîte 6). Physique et
  boîte portées de la version web : 0-100 km/h en 9,3 s, freinage 100-0 en 43,7 m, braquage de 11,1 m entre trottoirs.
  La caisse plonge au freinage et prend du roulis. Son moteur synthétisé (régime, charge, limiteur, vent, roulement, klaxon).
  Caméra poursuite douce et vue intérieure (habitacle complet : tableau de bord et aiguilles qui bougent, montants fins,
  rétroviseur, sièges), au clavier et à la manette.
- **À pied** : vue à la première personne, marche et course, monter et descendre de voiture (F), agir (E).
- **Le Garage du Coin** : pont élévateur à deux colonnes, porte sectionnelle, sol en béton taché d'huile, carrelage, établi,
  servante, étagère des fournitures, un peu de désordre (chiffons, cric, cartons, tuyau d'air), lumière du jour par la porte ;
  accueil avec comptoir, fenêtres sur la rue, tableau des tarifs, horloge à l'heure du jeu, chaises d'attente, plante, café.
- **Une boucle de jeu complète** : un client arrive en voiture pour une vidange, on l'accueille au comptoir, on monte sa voiture
  sur le pont (aide au placement), on lève, on fait les gestes (bac, bouchon, écoulement de l'huile, filtre, remontage au couple,
  remplissage en maintenant E avec la jauge qui monte, contrôle à la jauge), on rend la voiture dans la cour, on est payé
  (facture 83,17 €, part du mécanicien 20 €, pourboire si le travail est parfait).
- **Interface en français** : argent, heure, compteur (vitesse, régime, rapport), fiche de travail, invites d'action,
  menu Échap (réglages : résolution, plein écran, qualité graphique Basse / Moyenne / Haute / Ultra, volume, sensibilité,
  aides à la conduite, touches, lettres affichées, compteur de performances).
- **Compteur de performances** (F3 ou case « Afficher les performances ») : images par seconde, temps d'image, carte graphique,
  rendu, qualité active et appels de rendu, pour savoir si le jeu est fluide sur un PC donné.
- **Qualité Ultra** (PC puissants, rendu Forward+) : ombres plus fines (atlas 4096, filtre doux élevé) et portées à 140 m,
  SSAO et éclairage indirect SSIL, reflets d'écran (SSR), brouillard volumétrique léger, MSAA ×4 et TAA.
- **Jouer à deux** (menu Échap ou menu principal) : l'un ouvre sa partie et donne son adresse et un code, l'autre la rejoint, sur
  le même réseau local (UDP 24870). Les clients et le stock
  sont ceux de l'hôte ; chacun touche la paie des voitures qu'il rend et garde son expérience, et la partie de l'invité l'attend intacte.
- **Menu principal** au lancement (continuer, nouvelle partie, réglages, succès, crédits) ; `-- --sans-menu` pour aller droit au jeu.
- **Sauvegarde** dans `user://sauvegarde.json` (fichier JSON lisible), y compris un travail en cours ; la partie est
  enregistrée à chaque voiture rendue, toutes les 30 secondes de jeu, et reprise au lancement.

## Essayer à deux, sur deux ordinateurs Windows

Il faut la **même version du jeu** sur les deux ordinateurs, branchés à la **même box** (câble ou Wi-Fi, pas le Wi-Fi « invité »).

1. Sur les deux : copier le dossier du jeu, lancer le jeu, commencer ou continuer une partie.
2. Ordinateur A : Échap → **Jouer à deux** → prénom → **Ouvrir ma partie**.
   Windows demande une autorisation la première fois : cocher **Réseaux privés**, puis **Autoriser l'accès**. (La fenêtre peut être cachée
   derrière le jeu : Alt+Tab.)
3. Ordinateur B : Échap → **Jouer à deux** → prénom, **adresse** et **code** affichés sur l'écran de A → **Rejoindre**.
4. À essayer : se voir marcher et conduire ; T pour écrire ; accueillir un client et finir sa voiture à deux ; rendre la voiture depuis B
   (la paie arrive chez B) ; à partir de 19 h, dormir tous les deux (E à la porte du studio).
5. Coupures : couper le Wi-Fi de B (A est prévenu en 10 à 15 s et continue), puis rejoindre de nouveau ; enfin quitter B. En relançant B
   seul, on retrouve sa propre partie, avec la paie et l'expérience gagnées.

**Si B n'arrive pas à rejoindre** (« Pas de réponse ») :

- sur A, plusieurs adresses sont affichées : essayer la suivante ;
- sur A : Paramètres → Réseau et Internet → propriétés de la connexion → **Réseau privé** ;
- sur A, si l'autorisation a été refusée : menu Démarrer → « Autoriser une application via le pare-feu Windows » → Modifier les paramètres →
  cocher le jeu dans la colonne **Privé** ;
- un antivirus avec son propre pare-feu doit aussi laisser passer le jeu (port **UDP 24870**).

Par Internet, il faut ouvrir le port UDP 24870 sur la box de A et donner son adresse publique : l'invitation par Steam évitera cela.

## Ouvrir le projet dans l'éditeur Godot

1. Télécharger **Godot 4.7.2 stable** (ou plus récent), version standard (pas « .NET ») :
   <https://github.com/godotengine/godot/releases/tag/4.7.2-stable>.
2. Lancer Godot, cliquer sur **Importer**, choisir le fichier `godot/project.godot` de ce dépôt, puis **Importer et modifier**.
3. Appuyer sur **F5** (ou le bouton ▶ en haut à droite) pour jouer.

Le projet utilise le rendu **Forward+** sur ordinateur. Pour les petites cartes graphiques, le mode **Compatibility**
(OpenGL) fonctionne aussi : `godot --path godot --rendering-method gl_compatibility`.

## Commandes

Les touches sont des touches **physiques** : sur un clavier AZERTY, ce sont Z Q S D ; en QWERTY, W A S D. L'écran affiche les
lettres du clavier du joueur (détecté automatiquement ; sinon, menu Échap → Réglages → « Lettres affichées » : AZERTY ou QWERTY).
Toutes les touches se changent dans le même menu.

| Action | Clavier | Manette |
|---|---|---|
| Accélérer / avancer | Z (ou ↑) | gâchette droite / stick gauche |
| Freiner, marche arrière / reculer | S (ou ↓) | gâchette gauche / stick gauche |
| Tourner | Q D (ou ← →) | stick gauche |
| Frein à main | Espace | X |
| Monter / descendre de voiture | F | Y |
| Agir (appuyer ou maintenir) | E | A |
| Changer de vue (poursuite / intérieur) | C | B |
| Courir | Maj | clic du stick gauche |
| Klaxon | H | clic du stick droit |
| Regarder | souris | stick droit |
| Menu | Échap | Start |
| Carnet (argent, voitures, pièces, tarifs) | Tab | Select |
| Onglet précédent / suivant (panneaux) | Page préc. / Page suiv. | LB / RB |
| Afficher les performances | F3 | — |

## Tests automatiques

Une seule commande lance tous les tests, sans fenêtre et sans intervention :

```bash
GODOT=/chemin/vers/Godot_v4.7.2-stable_linux.x86_64 godot/outils/tests.sh
```

Le script importe le projet, affiche la fiche technique calculée (`tests/test_physique.gd`), puis lance le lanceur unique
(`tests/lancer.tscn`) : il découvre toutes les suites de `tests/domaines/` et pilote la vraie scène du jeu (une image =
1/60 s simulée, aussi vite que possible). Un domaine seul : `… res://tests/lancer.tscn -- atelier` ; un test : `-- atelier:2`. Le résultat est écrit dans
`godot/tests/resultats.txt` (fichier ignoré par git : le dépôt reste propre). Code de sortie 0 si tout passe. Les tests n'écrivent
jamais dans la vraie sauvegarde du joueur.

| Test | Ce qui est vérifié |
|---|---|
| Accélération 0-100 km/h | pied au plancher sur la rue : temps (7 à 12 s), trajectoire tenue |
| Freinage 100-0 km/h | distance (34 à 50 m) |
| Diamètre de braquage | volant à fond à 10 km/h : 10 à 11,8 m entre trottoirs |
| Coût de la logique par image | scripts, physique et sons synthétisés : moins de 8 ms par image |
| Descendre, marcher, remonter (F) | sortie côté conducteur, vitesse de marche, remonter dans la voiture |
| Entrer au garage et lever le pont (E) | placement sur le pont, commande visée, montée, passage sous la voiture, descente |
| Vidange complète | arrivée du client, comptoir, étagère, conduite sur le pont, chaque geste avec E, remplissage, jauge, cour, paiement |
| Sauvegarde et chargement | argent, heure, voiture du joueur, travail en cours (voiture du client sur le pont levé, état de la vidange) |
| Menu Échap et réglages | pause, heure figée, qualité enregistrée et appliquée, touche réattribuée, reprise, lettres AZERTY (Z Q S D), Ultra, F3 |
| Migration de sauvegarde | une sauvegarde de la version 1 est migrée en version 2 et relue ; section inconnue conservée |
| Catalogues | 66 voitures, pièces, travaux, symptômes, emplois, tuning ; une voiture du catalogue roule avec la vraie physique |
| Panneaux | carnet (Tab) : 4 onglets, cartes, commandes du jeu bloquées, onglet suivant au clavier et à la manette, Échap |

Suites actuelles : `conduite` (5 tests), `atelier` (2), `noyau` (5 : sauvegarde, menu, migration, catalogues, panneaux).

## Captures d'écran

```bash
GODOT=… godot/outils/captures.sh                 # toutes les captures (affichage virtuel Xvfb si besoin)
GODOT=… godot/outils/captures.sh rue_nuit        # une seule
RENDU=gl_compatibility GODOT=… godot/outils/captures.sh rue_nuit   # en mode Compatibility
node godot/outils/captures_web.js                # mêmes vues dans la version web (Playwright), pour comparer
python3 godot/outils/comparaisons.py             # planches côte à côte « version web | prototype Godot »
```

Les captures sont prises avec les lettres AZERTY (`CLAVIER=qwerty` pour l'autre) : l'affichage virtuel Xvfb ne transmet pas
la disposition du clavier à Godot, elle est donc choisie comme le ferait le joueur dans les réglages.

Les images (1280 × 720) vont dans `godot/captures/` ; `captures/performances.txt` donne pour chaque vue les appels de rendu,
les primitives et la mémoire vidéo. `captures/son_moteur.wav` est un enregistrement du son moteur synthétisé
(`godot --headless --path godot --script res://tests/enregistrer_son.gd`).

## Exporter (Linux et Windows)

1. Installer les modèles d'export de la même version : dans l'éditeur, **Éditeur → Gérer les modèles d'export → Télécharger**
   (ou décompresser `Godot_v4.7.2-stable_export_templates.tpz` des releases GitHub dans
   `~/.local/share/godot/export_templates/4.7.2.stable/`).
2. Exporter :

```bash
GODOT=… godot/outils/exporter.sh
```

Les exécutables (un seul fichier chacun, données intégrées) vont dans `godot/exports/` (ignoré par git) :
`linux/BureauEtudesAuto.x86_64` et `windows/BureauEtudesAuto.exe`. Le script lance ensuite l'export Linux sans fenêtre pour
vérifier qu'il démarre. Dans l'éditeur : **Projet → Exporter**, préréglages « Linux » et « Windows » (`export_presets.cfg`).

### Version à installer (GitHub Actions)

Le workflow `.github/workflows/prototype-godot.yml` se lance à chaque push sur la branche `prototype-godot` (ou à la main :
onglet **Actions** → « Prototype Godot » → **Run workflow**). Il télécharge Godot 4.7.2 et ses modèles d'export officiels
(empreintes SHA-512 vérifiées), lance `tests.sh`, exporte, puis dépose les artefacts téléchargeables pendant 30 jours :
`BureauEtudesAuto-Windows` (l'exe, à lancer directement) et `BureauEtudesAuto-Linux` (archive `.tar.gz` à décompresser,
puis lancer `./BureauEtudesAuto.x86_64`). Les résultats des tests sont dans l'artefact `resultats-tests`.

## Organisation du code

| Dossier / fichier | Rôle |
|---|---|
| `scenes/jeu.tscn`, `scripts/jeu.gd` | scène principale : monde, voitures, joueur, caméra, interface, sauvegarde |
| `scripts/autoload/etat.gd` | argent, heure, statistiques, sauvegarde JSON (`Etat`) |
| `scripts/autoload/reglages.gd` | commandes (clavier, manette), affichage, qualité, volume (`Reglages`) |
| `scripts/vehicule/gmp.gd` | moteur, boîte, embrayage (portage de `js/40m-meca-moteur-boite.js`) |
| `scripts/vehicule/physique.gd` | modèle de conduite à deux essieux (portage de `js/40p-meca-physique.js`) |
| `scripts/vehicule/voiture.gd`, `carrosserie.gd`, `fiche_compacte.gd` | voiture : collisions, suspension visible, maillage généré, fiche technique |
| `scripts/monde/ville.gd`, `sol.gdshader`, `facade.gdshader` | la ville (sol et façades dessinés par shader) |
| `scripts/monde/garage.gd`, `pont_elevateur.gd`, `ciel.gd` | le Garage du Coin, le pont élévateur, jour et nuit |
| `scripts/joueur/` | piéton, caméra, système d'interaction (viser, appuyer ou maintenir E) |
| `scripts/atelier/` | clients, ordres, devis, facture, paie, stock, inventaire, panneaux, gestes de la vidange (`js/41`, `js/42`, `js/46`, `js/55`, `js/59`) |
| `scripts/atelier/conducteur_auto.gd`, `personnage.gd` | pilote automatique des clients, client à pied |
| `scripts/son/` | son moteur (`js/40w`), ambiance de rue (`js/40x`), bruitages de l'atelier : tout est synthétisé |
| `scripts/ui/` | interface : compteur, jauge d'huile, menu Échap |
| `tests/`, `outils/` | tests automatiques, captures, export |

Aucun fichier d'image, de modèle 3D ou de son n'est nécessaire : tout est généré en code (le projet pèse moins de 1 Mo hors captures).

## Optimisation

- Tous les immeubles forment **un seul maillage** (un appel de rendu) ; fenêtres, vitrines et enseignes sont dessinées par
  le shader de façade. Le sol entier (chaussée, marquages, passages piétons, cour) est un seul plan avec un shader.
- Arbres, lampadaires, potelets, bidons, pneus : **MultiMesh**, avec une distance d'affichage.
- Habitacle et petits détails des voitures : distance d'affichage (14 m et 70 m).
- Ombres du soleil limitées en distance (55 à 90 m selon la qualité) ; lampadaires sans ombres, effacés au loin, allumés seulement la nuit ;
  sonde d'ambiance dans l'atelier.
- Sons synthétisés seulement quand ils s'entendent (une voiture garée ne calcule rien).
- Décor fixe du garage et pièces fixes de chaque voiture **fusionnés** en un maillage par matériau au chargement
  (`Outils3D.fusionner`) : à décor égal, la rue de jour est passée de 587 à 303 appels de rendu.
- Pas de sonde de reflets dans l'atelier (elle coûtait ≈ 470 Mo de mémoire vidéo) : quand la caméra entre, l'ambiance passe en
  douceur de la lumière du ciel à celle des néons. Ombres : seuls les deux projecteurs au-dessus du pont et le jour par la porte
  en portent (projecteurs : une passe d'ombre, au lieu de six pour une lumière omnidirectionnelle).
- Ombres de l'atelier calculées seulement quand la caméra est dans le garage ou devant.
- Mesures (qualité haute) : logique complète **0,6 ms par image** (test) ; rue de jour 419 appels de rendu et 113 000 primitives,
  de nuit 186 ; atelier 533 (ombres des projecteurs et du jour comprises) ; mémoire vidéo 115 à 148 Mo (47 Mo en Compatibility)
  (`captures/performances.txt`). La qualité « moyenne » coupe les ombres des néons, la « basse » toutes les ombres. Les captures sont faites ici en rendu logiciel (≈ 4 images/s) : elles ne mesurent pas les FPS réels.

## Correspondance avec la version web

| Version web | Prototype Godot |
|---|---|
| `js/40p-meca-physique.js` (MWPHYS) | `scripts/vehicule/physique.gd` : mêmes équations, mêmes constantes |
| `js/40m-meca-moteur-boite.js` (MWGMP) | `scripts/vehicule/gmp.gd` |
| `js/40-meca-monde.js` (marche 3,3 m/s, course 6,2 m/s, F, E) | `scripts/joueur/pieton.gd`, `scripts/jeu.gd` |
| `js/41-meca-travaux.js` (vidange : huile 35 €, filtre 12 €, 35 min, 62 €/h) | `scripts/atelier/regles_atelier.gd`, `pieces_auto.gd` |
| `js/42-meca-carriere.js` (mécanicien du Garage du Coin : 55 % de la main-d'œuvre, pourboire 10 % à 5 étoiles) | `scripts/atelier/regles_atelier.gd` (`paie`) |
| `js/46-meca-gestes.js` (buildVidange : bac, bouchon 2 s, écoulement 9 s, filtre, 0,55 l/s, MINI/MAXI) | `scripts/atelier/gestes_vidange.gd` |
| `js/40w`, `js/40x` (sons synthétisés) | `scripts/son/` |

**Écart volontaire** : le braquage maxi est réglé sur un diamètre constructeur de **10,9 m entre trottoirs** (champ `braquage`
de la fiche) ; la règle web donne ≈ 10,4 m au centre de la voiture, soit ≈ 12,9 m entre trottoirs, moins maniable dans un garage.
Sans ce champ, la règle web s'applique.

## Ce qui manque pour Steam

- **Steamworks** : un compte Steamworks (frais de 100 $ par jeu), un numéro d'application (App ID), la page du magasin
  (descriptions, captures, capsules), la classification d'âge, le prix.
- **GodotSteam** (<https://godotsteam.com>) : extension GDExtension pour Godot 4 qui donne l'API Steamworks en GDScript.
  À ajouter dans `addons/`, avec le Steamworks SDK et le fichier `steam_appid.txt` pendant le développement.
  Puis : `Steam.steamInitEx()` au démarrage, `Steam.run_callbacks()` à chaque image.
- **Succès** : à déclarer dans Steamworks (par exemple « Première vidange », « Vidange parfaite », « 10 voitures rendues »),
  puis `Steam.setAchievement("PREMIERE_VIDANGE")` et `Steam.storeStats()` au moment voulu (les statistiques existent déjà dans
  `Etat.stats`).
- **Steam Cloud** : le plus simple est l'**Auto-Cloud** de Steamworks, pointé sur le dossier `user://` du jeu, qui a déjà un nom
  stable (`BureauEtudesAuto`) : Windows `%APPDATA%\BureauEtudesAuto\`, Linux `~/.local/share/BureauEtudesAuto/` ;
  fichiers `sauvegarde.json` et `reglages.cfg`.
- **Manette et Steam Deck** : les commandes manette sont déjà là ; il faudra une configuration Steam Input par défaut,
  vérifier l'interface à 1280 × 800 et le texte lisible sur 7 pouces.
- **Dépôts** : envoyer les exports Linux et Windows avec SteamPipe (`steamcmd`, scripts `app_build`) ; signer l'exe Windows
  (facultatif mais conseillé) ; icône de l'application (aujourd'hui l'icône par défaut de Godot).
- **Contenu** : ce prototype ne couvre qu'une vidange. Le portage complet demanderait les autres travaux, la carrière,
  les autres garages, la circulation, les régions, l'interface complète de la version web.

## Limites connues du prototype

- L'exécutable Windows a été produit et ses données vérifiées (elles se chargent et tournent avec le moteur Godot), mais il n'a pas
  pu être lancé tel quel dans le conteneur de développement (Wine y plante à sa propre initialisation) : à essayer sur un vrai Windows.
- Pas de circulation : seuls les clients roulent (pilote automatique simple).
- Une seule voiture (la compacte) et un seul travail (la vidange).
