# Bureau d'Études Auto

De l'apprenti mécanicien au constructeur : réparer, conduire, acheter des garages, préparer et concevoir des voitures. Jeu en français pour
Windows et Linux, fait avec **Godot 4.7.2** (GDScript). C'est le portage complet du jeu web de ce dépôt (`js/`), qui reste la référence des règles.

| Document | Ce qu'on y trouve |
|---|---|
| [PLAN.md](PLAN.md) | où en est le jeu, ce qui reste ; les lots du portage |
| [PARITE.md](PARITE.md) | comparaison avec la version web, écarts voulus |
| [STEAM.md](STEAM.md) | ce qui reste à faire pour vendre le jeu sur Steam, et par qui |
| [MARQUES.md](MARQUES.md) | noms inspirés, risques à faire vérifier par un juriste |
| [ARCHITECTURE.md](ARCHITECTURE.md) | règles communes du code, modules, panneaux, tests |

## Ce qu'on fait dans le jeu

- **Mécanicien** : embauche, clients, diagnostic des pannes, commandes de pièces, gestes à la main sur la voiture (ou travail automatique),
  facture, paie, diplômes, changement de garage, travail au noir.
- **Patron** : acheter des garages (seul ou à deux), employés, réserve, crédit, comptes, concession, usines.
- **Au volant** : 66 modèles, ville, autoroute et quatre régions (Les Pins, Port-Neuf, Valcombe, la Montagne), circulation, piétons, police,
  dépannages, sa propre voiture à entretenir, préparation (tuning) pour soi ou pour des clients.
- **Bureau d'études** : concevoir moteur, boîte, châssis et voiture, passer au banc, vendre et courir (mode libre ou carrière de constructeur).
- **À deux** : l'un ouvre sa partie, l'autre la rejoint sur le même réseau.

La partie s'enregistre toutes les 30 secondes et à chaque voiture rendue. Une partie faite avec une ancienne version est convertie, et
l'originale est gardée à côté.

## Fluidité et problèmes

- **F3** affiche les images par seconde. **Réglages → Essai de fluidité** (1 min 15) promène la caméra dans quatre lieux chargés et donne un
  résultat à copier : moyenne, centième le plus lent, pire image, carte graphique, réglages. La partie n'est pas touchée.
- La qualité (Basse, Moyenne, Haute, Ultra) est choisie selon la carte graphique au premier lancement.
- **Signaler un problème** (menu principal ou Échap) prépare une copie à joindre à un message : journal, partie, réglages, machine, sans nom
  d'utilisateur, dossier personnel, prénom ni adresse. Rien n'est envoyé. Après un arrêt brutal, le jeu le propose une fois.
- Dossier du joueur (partie, réglages, journaux, copies) : Windows `%APPDATA%\BureauEtudesAuto`, Linux `~/.local/share/BureauEtudesAuto`.

## Ouvrir le projet dans l'éditeur Godot

1. Télécharger **Godot 4.7.2 stable** (ou plus récent), version standard (pas « .NET ») :
   <https://github.com/godotengine/godot/releases/tag/4.7.2-stable>.
2. Lancer Godot, cliquer sur **Importer**, choisir le fichier `godot/project.godot` de ce dépôt, puis **Importer et modifier**.
3. Appuyer sur **F5** (ou le bouton ▶ en haut à droite) pour jouer.

Le projet utilise le rendu **Forward+** sur ordinateur. Pour les petites cartes graphiques, le mode **Compatibility**
(OpenGL) fonctionne aussi : `godot --path godot --rendering-method gl_compatibility`.

## Commandes

Les touches sont des touches **physiques** : sur un clavier AZERTY, ce sont Z Q S D ; en QWERTY, W A S D. L'écran affiche les lettres du
clavier du joueur, ou les boutons de la manette dès qu'on s'en sert. Presque tout se change dans Échap → Réglages.

| Action | Clavier | Manette |
|---|---|---|
| Accélérer / avancer | Z (ou ↑) | RT / stick gauche |
| Freiner, marche arrière / reculer | S (ou ↓) | LT / stick gauche |
| Tourner | Q D (ou ← →) | stick gauche |
| Frein à main | Espace | X |
| Rapport suivant / précédent (boîte manuelle) | Maj / Ctrl | RB / LB |
| Monter / descendre de voiture | F | Y |
| Agir (appuyer ou maintenir) | E | A |
| Regarder | souris | stick droit |
| Changer de vue (au volant) | C | B |
| Courir / se baisser (à pied) | Maj / X | clic du stick gauche / X |
| Klaxon (au volant) / guide de l'atelier (à pied) | H | clic du stick droit / LB |
| Vue rapprochée d'une pièce | clic droit | croix ↑ |
| Travail automatique | J | RB |
| Carte | M | croix ↓ |
| Carnet (argent, voitures, pièces, tarifs) | Tab | Select |
| Ma carrière / mes biens / travail au noir (à pied) | C / B / N | B / croix → / croix ← |
| Message à l'autre joueur | T | — |
| Onglet précédent / suivant (panneaux) | Page préc. / Page suiv. | LB / RB |
| Menu | Échap | Start |
| Afficher les performances | F3 | — |

Regard à la manette : « Stick précis » (Échap → Réglages, allumé par défaut) tourne lentement pour une petite poussée, pour viser un écrou. Mesuré
avec un joueur simulé seulement : il reste à le sentir sur une vraie manette.

## Essayer à deux, sur deux ordinateurs Windows

Il faut la **même version du jeu** sur les deux ordinateurs (sinon le jeu dit lequel des deux est à mettre à jour), branchés à la **même box** (câble ou Wi-Fi, pas le Wi-Fi « invité »).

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

Par Internet, il faut ouvrir le port UDP 24870 sur la box de A et donner son adresse publique : l'invitation par Steam évitera cela (écrite, à essayer avec un compte Steamworks : [STEAM.md](STEAM.md)).

## Tests automatiques

```bash
GODOT=/chemin/vers/Godot_v4.7.2-stable_linux.x86_64 godot/outils/tests.sh
```

Plus de 400 tests, sans fenêtre, en 15 à 25 minutes : ils pilotent la vraie scène du jeu et n'écrivent jamais dans la partie du joueur. Les suites
sont dans `tests/domaines/` ; un domaine seul : `… res://tests/lancer.tscn -- atelier` ; un seul test : `-- atelier:2`. Le domaine
`affichage` demande un écran : il se lance avec `xvfb-run` s'il est installé, sinon il est annoncé « ignoré ». Résultat dans `tests/resultats.txt`
(ignoré par git), code de sortie 0 si tout passe.

| Outil | À quoi il sert |
|---|---|
| `outils/premier_quart.sh clavier\|manette [promotion\|voiture\|patron\|panne]` | joue un passage de la carrière comme un joueur, avec les vraies touches |
| `outils/longue_seance.sh [--jours=30] [--trimestres=40]` | longue partie : le jeu ralentit-il, la mémoire monte-t-elle ? |
| `outils/longue_a_deux.sh [--jours=5] [--metier=meca\|patron] [--theme=travail\|garage\|tuning\|police] [--reseau=degrade]` | deux vrais jeux, cinq jours ensemble, départs, fermetures et coupures : disent-ils la même chose, chaque paie arrive-t-elle une seule fois ? « degrade » : 150 ms, 3 % de pertes, paquets en désordre (11 min) |
| `outils/fin_de_jeu.sh terrain\|usine1\|usine2\|garages\|1900\|…\|2000 [graine] [trimestres]` | la fin du jeu d'un bout à l'autre : fonder sa marque, la diriger par les vrais écrans, enregistrer et reprendre, puis trente jours en ville (1 à 3 min) |
| `outils/reglages_marque.sh [ans] [courbes] [poche]` | essais de règles qui ne sont pas dans le jeu : marque moins riche (concurrents, vieillissement, coûts) et argent de poche du fondateur, quatre façons de jouer, deux usines, trois graines (1 à 2 min) |
| `godot … res://tests/lancer.tscn -- --en-attente` | essais écrits d'avance des règles proposées au joueur (`tests/en_attente/`) : chacun échoue tant que la règle n'est pas dans le jeu ; jamais dans la suite |
| `outils/longue_a_deux.sh --theme=reprise --parties=DOSSIER` | deux parties d'une version précédente (`hote/`, `invite/`) : relues sans rien perdre, puis reprises à deux |
| `outils/bilan_patron.sh` | comptes d'un patron sur une semaine (jours 5 à 12) |
| `outils/balayer_fermeture.sh` | ferme le jeu dans beaucoup de situations : il doit toujours se fermer |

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
`linux/BureauEtudesAuto.x86_64` et `windows/BureauEtudesAuto.exe`, plus la version « boutique » (Steam), sans mode administrateur.
Le script écrit la date et le commit dans la version du jeu. Le script lance ensuite l'export Linux sans fenêtre pour
vérifier qu'il démarre et dit la bonne version. Dans l'éditeur : **Projet → Exporter**, préréglages de `export_presets.cfg`.

### Version à installer (GitHub Actions)

Le workflow `.github/workflows/prototype-godot.yml` se lance à chaque push sur la branche `prototype-godot` (ou à la main :
onglet **Actions** → « Prototype Godot » → **Run workflow**). Il télécharge Godot 4.7.2 et ses modèles d'export officiels
(empreintes SHA-512 vérifiées), lance `tests.sh` en trois parts sur trois machines (`PARTIE=1/3`…), exporte si tout passe, puis dépose les artefacts téléchargeables pendant 30 jours :
`BureauEtudesAuto-Windows` (l'exe, à lancer directement) et `BureauEtudesAuto-Linux` (archive `.tar.gz` à décompresser,
puis lancer `./BureauEtudesAuto.x86_64`), et `BureauEtudesAuto-Boutique`. Les résultats des tests sont dans les artefacts `resultats-tests-1` à `-3`.

## Organisation du code

| Dossier | Rôle |
|---|---|
| `scenes/demarrage.tscn`, `scripts/ui/demarrage.gd` | premier écran : titre et barre de chargement |
| `scenes/jeu.tscn`, `scripts/jeu.gd` | le jeu |
| `modules/` | un fichier par domaine, découvert et branché tout seul |
| `scripts/noyau/` | argent et heure, sauvegarde, réglages, interface, panneaux, catalogues, fermeture |
| `scripts/atelier/`, `carriere/`, `entreprise/` | clients, gestes, pannes ; emplois, diplômes ; garages, employés, usines |
| `scripts/vehicule/`, `voitures/`, `ma_voiture/`, `tuning/` | conduite ; modèles 3D ; voiture du joueur ; préparation |
| `scripts/monde/`, `regions/`, `carte/` | ville, régions et autoroute, carte |
| `scripts/circulation/`, `personnages/`, `police/`, `joueur/` | voitures et piétons, personnages, police, joueur et caméra |
| `scripts/bureau_etudes/` | le mode Bureau d'études |
| `scripts/reseau/`, `plateforme/` | jeu à deux ; succès, version, essai de fluidité, signalement |
| `scripts/son/`, `ui/` | sons synthétisés ; menus et compteur |
| `donnees/` | catalogues (voitures, pièces, travaux, pannes, emplois…) tirés de la version web |
| `tests/`, `outils/` | tests, captures, export, mesures |

Les modèles 3D, les décors et les sons sont fabriqués par le code. Seuls fichiers extérieurs : la police des symboles (DejaVu, licence dans
`ressources/noyau/`), l'icône et l'image de démarrage.

**Écart volontaire** : le braquage maxi est réglé sur un diamètre constructeur de **10,9 m entre trottoirs** (champ `braquage`
de la fiche) ; la règle web donne ≈ 10,4 m au centre de la voiture, soit ≈ 12,9 m entre trottoirs, moins maniable dans un garage.
Sans ce champ, la règle web s'applique.

## Limites connues

- Jamais essayé ici : une vraie carte graphique, un vrai Windows, un vrai Steam Deck, deux vrais ordinateurs, Steam. Nos captures et nos
  mesures d'images viennent d'un rendu logiciel ; seul le coût de la logique du jeu est mesuré pour de bon.
- L'icône est provisoire et le nom du studio n'est pas choisi.
