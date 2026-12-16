# Guide du code — Bureau d'Études Auto

Ce guide explique comment le jeu est construit, où se trouve chaque chose et comment le modifier sans rien casser.
Il s'adresse à une personne qui ouvre le projet pour la première fois.

Chaque fichier `js/*.js` commence par un **en-tête** qui décrit son rôle, son fonctionnement et son API. Quand ce guide
renvoie à un fichier, lisez d'abord son en-tête : c'est la référence à jour.

---

## 1. Vue d'ensemble

Le jeu est une **application web sans serveur** : une page (`index.html`), une feuille de style (`css/style.css`) et
des scripts JavaScript classiques chargés dans l'ordre. Pas de framework, pas de compilation : on modifie un fichier,
on recharge la page.

- **3D** : three.js r170, embarqué dans `vendor/three.module.min.js` (module ES), publié en objet global `THREE` par `js/00a-three.js`
  (voir § 2.1 bis).
- **Sauvegarde** : `localStorage` du navigateur (rien n'est envoyé ailleurs).
- **Mise en ligne** : GitHub Pages, automatiquement à chaque envoi sur la branche `main`.
- **Hors connexion** : `sw.js` (généré par `outils/build.py`) garde tous les fichiers en cache.

Le jeu a deux parties :

| Partie | Fichiers | Ce que c'est |
|---|---|---|
| **Bureau d'études et carrière de constructeur** | `js/00` à `js/31`, `js/19` | Concevoir un moteur et une voiture, banc d'essai, piste, carrière de constructeur de 1900 à nos jours |
| **Carrière de mécanicien** (monde 3D) | `js/40` à `js/61` | Ville en 3D, garages, réparations geste par geste, carrière, immobilier, tuning, jeu à deux… |

---

## 2. Comment les modules se parlent

### 2.1 Ordre de chargement

`index.html` charge les scripts entre les marqueurs `<!-- app:start -->` et `<!-- app:end -->`, **dans l'ordre de la liste**
(et non dans l'ordre des numéros : par exemple `51` est chargé avant `41`, car `41` utilise ses données). Un module ne peut
utiliser que ce qui a été chargé **avant** lui, sauf à l'intérieur de fonctions appelées plus tard (événements, clics).

### 2.1 bis three.js (module) et scripts différés

three.js n'existe plus en script global depuis r160. `index.html` déclare une **carte d'import** (« three » → `vendor/three.module.min.js`),
puis le module `js/00a-three.js` importe three.js et le publie en `window.THREE`. Les scripts de l'application sont marqués **`defer`** :
le navigateur exécute modules et scripts différés dans l'ordre du document, une fois la page lue, donc `THREE` est toujours prêt avant eux.
Pas de chargeur, pas d'outil de compilation ; `sw.js` garde les deux fichiers hors connexion et `dist/` charge la même version depuis le CDN
(carte d'import vers jsdelivr, code de l'application en module en ligne). Tout nouveau script s'ajoute avec `<script defer src="js/…"></script>`.

Règles de rendu héritées de r128 et conservées (voir l'en-tête de `js/00a-three.js`) :
- **Couleurs** : `THREE.ColorManagement.enabled = false` — les couleurs hexadécimales sont prises telles quelles ; le monde les convertit
  lui-même en linéaire (`MWD.fix`, `lin()`), la sortie est en sRGB (`renderer.outputColorSpace = THREE.SRGBColorSpace`) et les textures
  peintes se déclarent `texture.colorSpace = THREE.SRGBColorSpace` (l'ancien `encoding` n'existe plus).
- **Intensités** : physiques depuis r155. Toute intensité de lumière s'écrit `valeur * LUM` (`LUM = π`, js/00-outils.js) pour garder les
  réglages faits en r128. Lumières ponctuelles et projecteurs : `decay` 0 et portée courte (l'ancienne décroissance linéaire n'existe plus).
- **Passe unique** : une matière transparente à deux faces reste dessinée en une seule passe (`forceSinglePass`), sinon chaque vitre coûterait
  un appel de dessin de plus.
- `Raycaster.intersectObject(s)` est récursif par défaut depuis r13x : passez toujours le second argument (`false` en général).
- Chargement (`MWD.precompileSteps`, js/45) : r170 ne vérifie un programme qu'à sa première utilisation ; la précompilation force cette
  vérification lot par lot (`getUniforms()`), sinon toutes les compilations se payaient d'un coup au premier appel synchrone. Les canvas sont
  envoyés en deux tranches (image prête `createImageBitmap`, puis envoi) : r170 envoie un canvas plus lentement que r128.
- Une unité de région n'est marquée prête qu'après `MWD.prepareSteps(racine)` (programmes et textures par tranches, js/45r). Un objet
  ajouté en cours de partie hors de ces unités est rattrapé par l'envoi de fond de js/45 (toutes les 40 images, une texture par image).
  Une page d'atlas modifiée par `MWD.plaque` est marquée `userData.sale` au lieu de `needsUpdate` : elle est renvoyée en arrière-plan.
- Lire les sommets d'une géométrie par `fromBufferAttribute` / `getX` est lent en r170 : dans les boucles des fusions du décor, lire le
  tableau `attribut.array` directement (voir `Batch.add` dans js/45). `computeBoundingSphere` / `computeBoundingBox` sont remplacées par une boucle directe dans
  js/00a-three.js (même résultat).
- Dans une cible de rendu (`WebGLRenderTarget`), three.js n'applique plus le tone mapping : il s'applique en recopiant l'image à l'écran
  (voir le rétroviseur de js/62v).

### 2.1 ter Rendu selon la qualité

| Qualité | Rendu |
|---|---|
| basse | Lambert / Phong éclairés, tone mapping ACES, pas d'ombre portée : le rendu le plus léger (téléphone modeste) |
| moyenne | + reflets du ciel préfiltrés (PMREM) sur les voitures et les vitres du décor, peinture vernie et métallisée, exposition jour / nuit (js/45p) |
| haute | + ombres douces de 2 048 px calées sur les texels autour du regard (js/45), post-traitement : occlusion d'après la profondeur, bloom la nuit, FXAA ou MSAA (js/45p) |

Le rendu moderne ne change pas le nombre d'appels de dessin de la scène : il remplace des matières (variantes physiques, remises en basse) et
ajoute en haute 5 ou 6 passes plein écran. Ses programmes sont compilés pendant l'écran de chargement (MWD.precompileSteps).

### 2.2 Un objet global par module

Chaque module du mode Mécanicien expose **un seul objet global** (son API), construit par une fonction immédiate :

```js
const MWJ = (() => {
  // … tout le reste est privé …
  return { spawn, done, jobs, … };   // seulement ce que les autres modules ont le droit d'utiliser
})();
```

Pour savoir ce qu'un autre module peut appeler, il suffit de lire le bloc « ═══ API ═══ » de son en-tête.
Quand un module en utilise un autre **facultatif**, il vérifie qu'il existe :
`if (typeof MWST !== 'undefined') { … }`.

### 2.3 Le socle `MW` (js/40-meca-monde.js)

Tout passe par `MW` :

- **État sauvegardé** : `MW.S` (argent, heure, jour, expérience, inventaire…). Chaque module range ses données dans son propre
  sous-objet (`MW.S.jobs`, `MW.S.career`, `MW.S.soc`…), qu'il crée s'il manque (anciennes sauvegardes).
  ⚠️ `MW.S` est un nouvel objet à chaque partie chargée : toujours relire `MW.S`, ne jamais garder une ancienne référence.
- **Événements** : `MW.on('start' | 'open' | 'close' | 'tick' | 'minute' | 'hour' | 'day' | 'key' | …, fonction)`
  et `MW.emit(nom, …)` pour les siens. Exemple : `MW.on('day', payerLesSalaires)`.
- **Interface** : `MW.panel(titre, html, {onClick})` (panneaux), `MW.toast(texte, genre)` (messages),
  `MW.hud(id, html)` (encadrés à gauche), `MW.addButton(id, libellé, fonction)` (barre de boutons).
- **Monde** : `MW.scene`, `MW.cam`, `MW.teleport(x, z, cap, inclinaison)`, `MW.zone(id)` (lieux : garages, magasin…),
  `MW.player()`, `MW.money(montant, motif)`, `MW.addMin(minutes)`.

Repère : x vers l'est, z vers le sud, y vers le haut, en mètres. Un cap `ry` vise `(sin ry, cos ry)`.

**Démarrage progressif.** La première ouverture du mode construit le monde par tranches d'environ 20 ms derrière un écran de chargement
(`startLoading` dans js/40) : `buildWorld` est un générateur, le décor aussi (`MWD.buildSteps` → `MWD.citySteps` de js/45b,
`MWD.garagesSteps` de js/45c, puis la fusion lot par lot et la précompilation des programmes et des textures, `MWD.precompileSteps`).
Le clic rend la main tout de suite ; 'start' et 'open' sont émis à la fin du chargement. Tout nouveau morceau de décor de la ville doit
rendre la main (`yield`) entre deux gros calculs : aucune tâche ne doit dépasser 100 ms (le scénario `52-meca-monde` le mesure).

---

## 3. Carte des modules du mode Mécanicien

### Monde, conduite, décor

| Fichier | API | Rôle |
|---|---|---|
| `40-meca-monde.js` | `MW` | Socle : ville, joueur, horloge, argent, sauvegarde, interface |
| `40m-meca-moteur-boite.js` | `MWGMP` | Groupe motopropulseur : courbe de couple, boîte et passages de rapports, embrayage au départ, inertie, frein moteur, limiteurs, traînée |
| `40p-meca-physique.js` | `MWPHYS` | Physique de conduite : masse, traction / propulsion / 4×4, adhérence, freinage, aides (anti-patinage, correcteur de trajectoire, ABS), chocs contre les murs et entre véhicules (circulation, police, voiture en panne), performances (0 à 100, vitesse maxi) |
| `40s-meca-ressenti.js` | `MWFEEL` | Roulis, tangage, crissement, traces de pneus |
| `40e-meca-commandes.js` | `MWCMD` | Commandes de conduite : pédales tactiles (multi-touch avec le joystick qui sert alors de volant), manette (stick, gâchettes, frein à main, vue) |
| `40c-meca-cockpit.js` | `MWCOCK` | Habitacle de la vue cockpit : planche de bord, bloc compteurs, console, volant, montants, ciel de toit, rétroviseur (la caisse est masquée dans cette vue) |
| `40v-meca-vitesse.js` | `MWVIT` | Sensation de vitesse : caméra de conduite (champ de vision, recul, tremblement), vues poursuite / capot / cockpit (touche C au volant), lignes de vitesse, compte-tours et compteur à aiguille |
| `40w-meca-son-moteur.js` | `MWSON` | Son de la voiture du joueur synthétisé en Web Audio : moteur selon le régime et la charge, passages de rapport, limiteur, électrique, vent, roulement |
| `40x-meca-ambiance.js` | `MWAMB` | Ambiance sonore selon le lieu, synthétisée en Web Audio : ville, pavillons, campagne, autoroute, industrie, commissariat, atelier, hall de concession, logement ; jour et nuit, fondus selon la distance, sources spatialisées (fontaines, terrasses, portes de garage, chantier), étouffement au volant, curseur « Ambiance » du menu, extraits .wav hors ligne |
| `45-meca-decor.js` | `MWD` | Socle graphique : matières, textures, qualité graphique, éclairage, ombres |
| `45p-meca-rendu.js` | `MWRENDU` | Rendu moderne (moyenne et haute ; rien en basse) : reflets du ciel préfiltrés (PMREM), peinture vernie et métallisée, vitres, chromes et alu physiques, vitres du décor qui reflètent le ciel, exposition jour / nuit ; en haute, post-traitement (occlusion d'après la profondeur, bloom la nuit, FXAA), chaque effet désactivable (`MWRENDU.reglages`) |
| `45b-meca-ville.js` | | Rues, bâtiments, arbres, mobilier urbain, voitures garées |
| `45c-meca-garages.js` | | Garages : bâtiments, intérieurs, enseignes, ponts élévateurs |
| `45g-meca-ateliers.js` | | Équipements et ambiance propres à chaque garage |
| `45rt-meca-regions-outils.js` | `MWRT` | Outils des régions : chemins, rubans de route, glissières, arbres, panneaux, portiques |
| `45rn-meca-reseau-routes.js` | `MWRN` | Réseau routier : tronçons et carrefours, classes de route, giratoires, voies de circulation, requêtes (route sous un point, limite) |
| `45r-meca-regions.js` | `MWR` | Régions : registre, chargement progressif par tranches, colliders, brouillard, limites, carte du monde, guidage entre régions |
| `45ra-meca-autoroute.js` | `MWRA` | Autoroute A1 à A4, nationales RN1 à RN5, six échangeurs giratoires, aire de repos, péage, stations, façades des lieux |
| `45r1-meca-region-port.js` | | Région Port-Neuf (zone industrielle et portuaire) |
| `45r2-meca-region-banlieue.js` | | Région Les Pins (banlieue, centre commercial) |
| `45r3-meca-region-campagne.js` | | Région Valcombe (village, champs, départementales) |
| `45r4-meca-region-montagne.js` | | Région Corniche du Mistral (montagne et côte) : relief en hauteurs (prés, roche à strates, neige), sapins, murets de pierre, paravalanche |
| `45rv-meca-raccords.js` | `MWRV` | Raccords : entrées de ville (chaussée qui se resserre, trottoirs, massifs, panneaux d'agglomération, de limitation et de direction), barrières des routes sans issue, clôture et collines du bord du monde |
| `45rm-meca-carte.js` | `MWRM` | Carte unique : zoom (molette, pincement, + / −), déplacement en glissant, recentrage, itinéraire de guidage tracé sur la carte et la mini-carte |
| `45rd-meca-decor-regions.js` | `MWRD` | Décor des routes et des campagnes : candélabres, portiques, murs antibruit et ponts de l'autoroute, platanes, haies, lieux-dits, abribus et hameaux traversés (Saint-Aubin, Les Tilleuls) sur les nationales, ronds-points décorés, lignes électriques, champs, haies, prés vallonnés, fermes et bosquets entre les régions, couronne de collines à l'horizon |
| `45k-meca-concessions.js` | `MWK` | Concessions en 3D et sur la carte : zones (terrains), hall vitré, bandeau d'enseigne et totem au nom des marques (sans logo), drapeaux, exposition, parking des occasions suivi au jour le jour, vendeur qui accueille, place de livraison ; garage de campagne ; icônes de la carte et de la mini-carte, liste de guidage (construites au chargement en ville, en unités de js/45r dans les régions) |
| `53-meca-vie.js` | `MWV` | Piétons et circulation (instanciés, une quinzaine d'appels de dessin) |
| `53c-meca-voitures-ville.js` | `MWVC` | Carrosserie simplifiée de chaque modèle pour la circulation (profil tiré de `MWBODY.forme`) |
| `62n-meca-police-routes.js` | `MWPOLR` | Police : graphe routier unique (grille du centre + voies des régions), itinéraires A*, prédiction de la trajectoire du joueur, axes de fuite |
| `62v-meca-police-voitures.js` | `MWPOLV` | Police : voitures (réserve), gyrophares instanciés (rampes, halos, reflets au sol, sans lumière ajoutée), sirène spatialisée, rétroviseur, conduite physique (MWPHYS) |
| `62i-meca-police-ia.js` | `MWPOLIA` | Police : présence dosée par région (ville surtout, routes parfois, campagne presque jamais ; commissariat, contrôles radar rares, radars fixes), regard, rôles de poursuite (suiveur, intercepteur, flanc), renforts, barrages, zone de recherche, carte |
| `62-meca-police.js` | `MWPOL` | Police : règles, limitations et panneaux, infractions, témoins, niveau de recherche 1 à 5 (étoiles, bandeau « REPÉRÉ »), contrôle de conformité par une patrouille (vitres, bruit…), interpellation, amende, permis à points ; jamais de fourrière ni d'immobilisation |

### Voitures

| Fichier | API | Rôle |
|---|---|---|
| `44-meca-voitures.js` | `MWCARS` | Catalogue des voitures réelles (cotes officielles), maillages, baie moteur, ancres |
| `44b-meca-carrosserie.js` | `MWBODY` | Carrosseries lisses (loft de sections) — **l'en-tête explique comment ajouter ou retoucher un modèle** |
| `44c-meca-chassis.js` | `MWCH` | Dessous : berceau, bras, freins, échappement, réservoir |
| `44h-meca-habitacle.js` | `MWHAB` | Portière, boîte à gants, pédales (voiture en cours de travail seulement) |
| `44u-meca-dessous.js` | `MWUD` | Repères du dessous (moteur et boîte vus d'en bas) |
| `44v-meca-aeration.js` | `MWAE` | Baie aérée : pièces séparables écartées du moteur, mesure de ce qu'un joueur voit de chaque pièce |
| `07-moteur-3d.js`, `07b`, `07c-boites.js` | | Moteur 3D et boîtes de vitesses (partagés avec le bureau d'études) |

### Réparations

| Fichier | API | Rôle |
|---|---|---|
| `51-meca-pannes.js` | `MWP` | **Données** : pièces supplémentaires, modèles de travaux, symptômes à diagnostiquer |
| `51b-meca-boites-donnees.js` | | **Données** : pièces, travaux et pannes des boîtes de vitesses |
| `41-meca-travaux.js` | `MWJ` | Clients, ordres, pièces, inventaire, étagère, facture, note, expérience |
| `46-meca-gestes.js` | `MWG` | Gestes réalistes : visée, outils, actions de chaque pièce (`SPECS`) |
| `46u-meca-gestes-dessous.js` | | Gestes du dessous (protection sous moteur) |
| `46z-meca-zoom.js` | `MWZ` | Atelier : la caméra tourne autour de la zone de travail (clic droit, molette, Z Q S D), survol et transparence |
| `46m-meca-menu-actions.js` | `MWM` | Menu d'actions au clic sur une pièce ; gestes automatiques et séries (« tous ») |
| `47-meca-finition.js` | `MWF` | Mains, outils en main, s'accroupir, lampe de travail |
| `61-meca-plan.js` | `MWPLAN` | Encadré « Étapes » (repliable, touche I) |
| `63b-meca-ma-voiture.js` | `MWCAR` | Ma voiture partout : capot, niveaux, appoint, coffre (outils, consommables, pièces), atelier de rue avec les vrais gestes, usure et pannes |
| `63-meca-depannage.js` | `MWDEP` | Automobilistes en panne sur les routes : diagnostic, câbles / roue / bidon, vrais gestes, remorquage, dépanneuse, récompenses |
| `64-meca-liaisons.js` | — | Liaisons : limitations des régions lues par la police (hors centre-ville), pannes possibles sur le bas-côté des routes des régions |
| `55-meca-auto.js` | `MWAUTO` | Travail automatique (touche J), débloqué au niveau 2 de chaque compétence |
| `50-meca-guide.js` | `MWGD` | Guide du mécanicien (touche H) |

### Carrière et économie

| Fichier | API | Rôle |
|---|---|---|
| `42-meca-carriere.js` | `MWC` | Emplois, diplômes, banque, ingénieur, fondation de sa marque |
| `42d-meca-concession.js` | `MWDEAL` | Concessions (registre : Occasions du Marché, Renault Dacia, Peugeot Citroën, Volkswagen Audi, BMW Mercedes, Alpine Porsche, occasions de Valcombe) : catalogues par enseigne, occasions du jour (deux arrivées par matin), fiches, vendeur, essai, crédit, reprise, livraison sur le parking, guidage |
| `43-meca-noir.js` | `MWN` | Clients au noir, voisine, dénonciation |
| `48-meca-occasion.js` | `MWO` | Revente des pièces usagées |
| `49-meca-arnaque.js` | `MWA` | Factures gonflées, honnêteté et réputation |
| `52-meca-immo.js` | `MWI` | Immobilier : maisons, garages, usines à acheter |
| `52a-meca-logements.js`, `52u-meca-usines.js` | | Intérieurs des logements et des usines |
| `57-meca-societe.js` | `MWS` | Société d'un garage : compte, associés, salaires et dividendes taxés |
| `59-meca-stock.js` | `MWST` | Stock de pièces par lieu, commande en ligne, livraison |
| `58-meca-tuning.js` | `MWTUNE` | Tuning : ateliers, pièces de performance et de style, clients |
| `60-meca-employes.js`, `60b-meca-personnages.js` | `MWEMP`, `MWPUP` | Employés : CV, entretiens, équipe au travail |
| `65-meca-gestion.js` | `MWGEST` | Suivi de gestion d'un garage à soi : registre des voitures rendues, rentabilité de chaque salarié, tableau de bord, retours sous garantie |
| `66-meca-patron.js` | `MWPAT` | Réglages du patron d'un garage à soi : agrandissement et réapprovisionnement automatique de la réserve, taux horaire et marge sur les pièces (effet sur l'affluence et la note), travaux acceptés |

### Divers

| Fichier | API | Rôle |
|---|---|---|
| `54-meca-admin.js` | `MWADM` | Mode administrateur (argent illimité, niveaux au maximum) pour tester |
| `56-meca-reseau.js` | `MWNET` | Jeu à deux en ligne (WebRTC via PeerJS, chargé seulement à l'ouverture du menu) |

### Suivi de gestion d'un garage à soi (js/65)

Le module ne fait que **relever** ce que le jeu produit ; il ne calcule aucune facture lui-même :

- **voitures rendues** : `MWJ.done` (js/41) ajoute à chaque voiture rendue un objet `job.suivi` (séjour, retard, pièces oubliées
  ou inutiles, coût d'achat des pièces posées, erreur de l'employé `c.errK` posée par js/60) ; les événements `jobDone` (joueur) et
  `staffJobDone` (employé) l'inscrivent au registre (`MW.S.gest.g[zid].reg`, 150 voitures au plus) et dans les agrégats du jour
  (`jours[d].p[qui]`, gardés 400 jours) ;
- **temps et présence** : à chaque minute de jeu, minutes passées par chaque employé sur sa voiture, présence et occupation ;
- **salaires** : chaque matin, le salaire chargé de la veille (`salaire / 30 × 1,45`, comme la paie de js/60) ;
- **charges et recettes** : `MWS` (js/57) émet `MW.emit('socOp', zid, dx, motif, cat)` à chaque mouvement du compte du garage ;
  le motif est rangé en catégorie (personnel, pièces, bâtiment, prêt, associés, impôts, autres) ;
- **réceptionniste** : js/60 note `c.acc` (client accueilli) et appelle `MWGEST.plein(zid, plein)` à chaque client possible ;
- **retour sous garantie** : une pièce oubliée ou une panne non résolue fait revenir le client (`MWJ.spawn({garantie})`, facture 0) ;
- **à deux** : message `gst` de js/56 (l'invité envoie ses voitures rendues, demande une copie quand le panneau est ouvert).

Le panneau s'ouvre depuis l'ordinateur du bureau (bouton « Suivi de gestion »), depuis le panneau « Compte du garage » et
depuis « Mon équipe » (« Rentabilité de chacun »).

### Propriété et emploi (js/42)

Posséder un garage et y travailler sont deux choses distinctes :
- **propriété** : `MWC.owns(zid)` (Garage du Coin : `career.coin` ; garages achetés : `MWI.owned`, js/52). C'est elle que testent
  `MWEMP.canManage` (js/60), `MWS.ensure` (js/57), `MWPAT.mine` (js/66) et le suivi de gestion (js/65) ;
- **emploi** : `MWC.employer()` (où l'on travaille ; `patron` / `proprio` = dans son propre garage).
On peut donc être mécanicien chez Brivio et patron d'un garage que ses salariés font tourner : la paie arrive sur l'argent personnel,
les factures du garage sur son compte ; le loyer du Garage du Coin est dû tant qu'on le possède. Démissionner ne fait pas perdre le
garage ; le revendre ne fait pas perdre le poste. Une ancienne sauvegarde de patron reçoit `coin = true` au chargement.

### Réglages du patron (js/66) et équilibrage des employés (js/60)

- **Stock** : `MWST.cap` ajoute les places des agrandissements (`MWPAT.capPlus`) ; la commande automatique part chaque soir à 19 h
  (événement `hour`) pour les pièces suivies sous leur minimum, dans la limite du plafond de budget et de la place libre.
- **Prix** : `MWJ.spawn` fixe sur la voiture le taux horaire (`c.taux`), la marge sur les pièces (`c.pm`) et l'exigence du client
  (`c.nm`, étoiles retirées si les prix sont élevés) ; l'affluence `MWPAT.flux` divise l'intervalle entre deux clients (joueur :
  `nextGap`, équipe : `clients()` de js/60).
- **Travaux acceptés** : `chooseJob` (js/41) ne choisit que des modèles de travaux de familles acceptées (`MWPAT.famille`) et des
  pannes si « Pannes à diagnostiquer » est accepté ; sans travail possible, aucun client n'arrive.
- **Équilibrage des employés** : les constantes `MARCHE`, `DUREE` et `ERREUR` en tête de js/60 règlent la marche dans l'atelier, la durée
  de chaque pièce selon l'écart de niveau et la probabilité d'erreur ; une pièce manquante est commandée en express (avant 17 h).
  Le test `55-meca-patron` vérifie qu'un mécanicien moyen rapporte au moins 1,5 fois son salaire chargé sur 30 jours.
- **Vie du patron** (onglet « Garage » de « Mon garage ») : réputation du garage (0 à 100, étoiles ; +0,2 par client content, −1,5 par
  client mécontent, −2 par retour sous garantie) qui augmente l'affluence (× 0,8 à × 1,3) et la tolérance aux prix élevés ; 8 objectifs
  avec récompense (réputation, bonus d'affluence permanent, primes de contrat) ; contrats de flotte (28 voitures par mécanicien en
  7 jours, 25 € de prime par voiture) ; récapitulatif de chaque semaine ; formation d'un employé (js/60, `MWEMP.former` : 1 200 €,
  2 jours, +1 dans chaque compétence d'atelier).

---

## 4. Recettes : modifier le jeu pas à pas

Après **toute** modification : `python3 outils/build.py` (met à jour `sw.js` et `dist/`), puis lancer les tests (§ 5).

### 4.1 Ajouter une pièce

1. Dans `js/51-meca-pannes.js`, tableau `PD`, ajouter une ligne au format décrit juste au-dessus du tableau :
   `[id, nom, abrégé, zone, essieu, compétence, niveau, prix, minutes, outil, invisible, durée de vie (km), essai, indice d'essai, état d'usure, code valise]`.
   - `zone` : `'capot'`, `'dessous'`, `'roue'` ou `'cabine'` (où l'on travaille).
   - `compétence` : `entretien`, `freinage`, `liaison`, `moteur`, `transmission`, `electricite` ou `diagnostic`.
   - `niveau` : 1 à 10. Un client ne demande jamais une pièce au-dessus du niveau du joueur.
2. Si la pièce n'existe que sur certaines voitures (diesel, turbo…), compléter `MWP.applies` dans le même fichier.
3. Pour des gestes détaillés, ajouter une entrée dans `SPECS` (`js/46-meca-gestes.js`) en copiant une pièce voisine.
   Sans entrée, la pièce utilise les gestes génériques (fixations, dépose, pose).

### 4.2 Ajouter un travail type (ce que demandent les clients)

Dans `js/51-meca-pannes.js`, tableau `TPL` : `[id, libellé, [pièces], poids]`. Le poids règle la fréquence.

### 4.3 Ajouter une panne à diagnostiquer

Dans `js/51-meca-pannes.js`, tableau `SYMP` (format dans l'en-tête) : phrase du client, pièce coupable, fausses pistes,
textes d'inspection et d'essai, codes de la valise, dégâts en chaîne éventuels. L'encadré « Étapes » (`js/61`) affiche la
réparation dès que le joueur a identifié la pièce coupable.

### 4.4 Ajouter ou retoucher une voiture

1. Fiche (cotes officielles, moteur, transmission, masse) : tableau `RAW` de `js/44-meca-voitures.js`.
2. Silhouette : suivre « COMMENT AJOUTER OU RETOUCHER UN MODÈLE » en tête de `js/44b-meca-carrosserie.js`, puis vérifier au
   « studio photo » : `BEA_CAPTURES=<dossier> STUDIO="monid" SCENARIOS=52 node tests/lancer.js` (profil, 3/4 avant, 3/4 arrière).
3. Les tests `43-meca-formes` et `46-meca-lissage` vérifient cotes, lissage et pièces qui se traversent.

### 4.5 Ajouter un lieu, un bâtiment, un objet dans la ville

- Bâtiment ou décor : `js/45b-meca-ville.js` (ville) ou `js/45c-meca-garages.js` (garages).
- Lieu où l'on entre (porte, panneau E) : zones de `js/40-meca-monde.js` (`MW.zones`), puis `MW.setDoor(id, fonction)`.
- Le test `40-meca-routes-libres` refuse tout objet posé sur la chaussée : placez-le sur un trottoir ou un terrain.
- Ne créez pas de lumière en cours de partie : ajouter une lumière à la scène fait recompiler tout le décor (saccade).
- Police : la poursuite se règle dans `js/62i` (rôles, niveau → nombre de voitures, barrages), la conduite dans `js/62v` (pilote sur la
  physique de `js/40p`), le graphe dans `js/62n`. Les gyrophares sont trois maillages instanciés pour toutes les voitures : n'ajoutez
  pas de lumière. Une route nouvelle des régions (MWR.lanes) est reprise automatiquement par la police au premier besoin.
  Sous automate (tests), la police circule mais ne verbalise pas d'elle-même (`MWPOL.reglages.actif`) : un test qui l'étudie l'active.
  Créez-la au démarrage, éteinte (voir la lampe de travail dans `js/47-meca-finition.js`).

### 4.4 bis Régler la conduite d'une voiture

- Les performances viennent de la fiche MWCARS (puissance, couple, régime, carburant, boîte, nombre de rapports, pneus, masse) :
  `js/40m-meca-moteur-boite.js` calcule la courbe de couple et les rapports, `js/40p-meca-physique.js` le reste. Aucun chiffre de
  performance n'est saisi à la main : `MWPHYS.performances(MWPHYS.specModele(id))` donne le 0 à 100 et la vitesse maxi, repris par la
  fiche de la concession (js/42d) et le tuning (js/58). Le scénario `52-meca-performances` les compare aux chiffres constructeur.
- Un module qui a des véhicules mobiles les rend poussables avec `MWPHYS.ajouterVehicules({liste, decrire, apres})` et appelle
  `MWPHYS.avancerChoc(v, dt, absolu)` chaque image (voir js/53, js/62, js/63 : quelques lignes marquées `[conduite]`).

### 4.5 bis Ajouter une panne d'automobiliste, un outil de coffre

- Panne sur la route : tableau `PANNES` de `js/63-meca-depannage.js` (mode `procedure`, `job` ou `remorque`, textes d'indices, gain). Une
  procédure guidée se décrit dans `PROCS` (étapes dans l'ordre exact, ordre d'affichage mélangé). Les pannes de mode `job` utilisent les
  pièces de `js/51` et les gestes de `js/46` : la voiture est un ordre de la zone « route » (comme la cour de `js/43`). Elle n'apparaît
  jamais au-dessus du niveau du joueur (calculé sur le niveau de la pièce).
- Outil ou consommable du coffre : `OUTILS` / `CONSO` de `js/63b-meca-ma-voiture.js` (prix et texte), puis l'utiliser par `MWCAR.tool(id)`.
- Autoroute, nouvelle région : `MWDEP.addSites(() => [{x, z, ry, out:{x,z}}])` ajoute des lieux d'apparition (le réseau de rues de `js/53`
  est lu à chaque tirage).

### 4.5 ter Ajouter un son d'ambiance

Tout est dans `js/40x-meca-ambiance.js` (en-tête : fonctionnement et API `MWAMB`). Un bruit ponctuel : une fonction dans `EV` puis une ligne dans
`EVENEMENTS` (cadence par minute dans chaque lieu, facteur selon l'heure, gain). Un fond continu : une entrée dans `COUCHES` et son volume dans
`VOLUMES`. Une source placée dans le monde : un type dans `SOURCES` et sa position dans `listerSources`. Pour écouter le résultat sans jouer :
`await MWAMB.enregistrer({lieu:'ville', seul:'pigeon'})` (wav en base64) ; le scénario `54-meca-ambiance` écrit tous les extraits dans
`BEA_CAPTURES/ambiances`. Gardez les bornes (`MAX_EVENEMENTS`, `MAX_NOEUDS`) et rien ne se calcule à chaque image.

### 4.6 Ajouter une touche ou un bouton

`MW.on('key', k => { if (k === 'i') … })` et `MW.addButton(id, libellé, fonction)`. Touches déjà prises :
`E F M H G J U B C T X V R I N`, `Tab`, `Échap`, `1` à `0`, `)` et `=` (inventaire). Au volant, `C` change de vue (js/40v) au lieu d'ouvrir la carrière.

### 4.7 Ajouter une région

Le monde est le centre-ville (±300 m) entouré de quatre régions reliées par l'autoroute (voir l'en-tête de `js/45ra-meca-autoroute.js` pour le plan,
et celui de `js/45r-meca-regions.js` pour l'API : `MWR.regions`, `MWR.roadAt`, `MWR.limitAt`, `MWR.lanes`, `MWR.route`, `MWR.teleport`).
Rien n'est construit au démarrage : chaque région se prépare en tranches de quelques millisecondes quand le joueur approche (< 700 m).

1. Créer `js/45rN-meca-region-nom.js` (en-tête : rôle, lieux, API) et l'ajouter à `index.html` après les autres régions.
2. Déclarer les **lieux** avec `MW.addZone({id, nom, court, type, x, z, w, d, side, H, wall, roof, sign, fg, region:'id', …})`
   (`interior:true, np:2` pour un garage ; `immo:1` pour un bien à vendre, avec une fiche `MWRA.immo.push({…})` au format de `MWI.CAT`).
3. Déclarer les **routes** dans le réseau commun : `MWRA.net.node(id, x, z, {kind})`, `MWRA.net.edge(id, a, b, {cls, name, via, fillet})`
   (classes : `autoroute`, `nationale`, `dep`, `rue`, `chemin`) ; la région se raccorde à un nœud d'échangeur (`MWRA.hubNode('P','E')`).
   Les voies de circulation, les trottoirs et les limitations de vitesse en découlent. **On roule à droite** : dans `MWRN.CLS`, une voie
   du sens +1 a un décalage positif (à droite du sens a → b), une voie du sens −1 un décalage négatif ; les giratoires tournent dans le
   sens anti-horaire vu de dessus (angle décroissant, puisque z pointe vers le sud). À un nœud qui ne relie que deux tronçons, les chaussées
   se rejoignent bord à bord (marge nulle) ; à un carrefour, la placette (`MWRN.nodePatch`) couvre les marges.
4. Enregistrer la région : `MWR.addRegion({id, nom, court, box:[x0,z0,x1,z1], spawn, fogK, mapPolys, build: function*(U){ … yield; … }})`.
   Dans `build`, dessiner avec `MWRN.surface(edge, 0, edge.len)`, les lots du décor (`MWD.B`), `MWD.H.building(…)`, `MWRA.shell / station / bloc`,
   poser les colliders avec `U.col(x, z, w, d)` et **`yield`** entre deux gros morceaux (une tranche ne doit pas dépasser quelques ms).
   Passez `U.walls` à `MWRN.surface(e, s0, s1, U.walls)` : les glissières et murets y ajoutent leurs colliders en **segments**
   (`MWRT.segCol`, contact exact par `MW.segPush` de js/40) ; pour un objet tourné, `MWRV.rotBox(U.walls, q, w, d, ry)`. Un collider doit
   toujours correspondre à quelque chose de visible et ne pas en déborder. Après une région, ses maillages sont réunis par matière
   (fusion finale de js/45r) : les `yield 'flush'` ne coûtent plus d'appels de dessin.
5. Ajouter les limites du monde si besoin (`MWR.WORLD`), le nœud de navigation (`MWR.navNode / navLink` dans `MWRA.seal`) et les portes des lieux
   (`MW.setDoor`, ou `MW.getDoor('pieces')` pour réutiliser un comptoir existant).
6. Vérifier : scénario `50-meca-regions` (carte, autoroute, circulation, appels de dessin), `40-meca-routes-libres` (rien sur la chaussée),
   `44-meca-textures` (pas de faces confondues : deux chaussées qui se recouvrent doivent utiliser la matière `asphB`) et `52-meca-monde`
   (sens de circulation, aucun collider sans géométrie visible, aucune voie bloquée, aucun relief ni rocher sur les chaussées, appels de dessin).

---

## 5. Tests

```bash
node tests/lancer.js rapide                       # toute la suite (≈ 40 minutes)
SCENARIOS="^(41|47)" node tests/lancer.js rapide  # seulement certains scénarios (expression régulière sur le nom du fichier)
```

- Un scénario = un fichier de `tests/scenarios/` qui pilote le jeu dans Chromium (Playwright) et vérifie le résultat.
  Voir `tests/LISEZMOI.md`.
- Chaque nouvelle fonctionnalité arrive avec son scénario. Une version n'est mise en ligne que si toute la suite passe.
- Les tests de performance (`29-meca-perf`) mesurent les appels de dessin et le temps par image : ne lancez rien d'autre
  en même temps, sinon les mesures sont faussées.
- Les captures d'écran des tests vont dans un dossier temporaire, jamais dans le dépôt.

---

## 6. Règles d'écriture

- Tout est en **français** : textes du jeu, commentaires, messages de commit.
- Un **en-tête** par fichier : rôle, fonctionnement, API, données sauvegardées. Le mettre à jour quand on change l'API.
- Le nouveau code est **aéré** : une instruction par ligne, fonctions courtes, noms explicites, commentaires qui
  expliquent le *pourquoi*, pas de ligne de plus de 160 caractères. Les fichiers plus anciens sont plus compacts :
  quand on les modifie, on garde le style des lignes voisines, et on aère ce qu'on réécrit.
- Un module ne touche pas aux données d'un autre : il passe par son API.
- Anciennes sauvegardes : toute nouvelle donnée de `MW.S` doit être créée si elle manque, sans rien effacer.
- Aucun logo ni nom de marque dessiné sur les voitures.
