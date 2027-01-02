# Architecture du jeu Godot

Le jeu « Bureau d'Études Auto » est porté de la version web (three.js, dossier `js/`) vers Godot 4.7 (GDScript), domaine
par domaine, par plusieurs personnes en parallèle. Ce document fixe ce qui est commun et ce que chacun a le droit de
toucher. Le découpage du travail est dans [PLAN.md](PLAN.md) ; le mode d'emploi (jouer, tester, exporter) est dans
[LISEZMOI.md](LISEZMOI.md).

**La version web reste la référence du gameplay** : valeurs, règles, textes. On porte ses règles, pas ses défauts ; tout
écart volontaire est écrit dans le code (commentaire) et dans le rapport du lot.

## Arborescence

```
godot/
├── project.godot             autoloads, actions de base, rendu
├── ARCHITECTURE.md  PLAN.md  LISEZMOI.md
├── donnees/                  catalogues JSON produits par outils/extraire_donnees.js (jamais modifiés à la main)
├── modules/                  un fichier par domaine : <domaine>.gd (ModuleDomaine), découvert et branché par Jeu
├── scenes/demarrage.tscn     premier écran (scripts/ui/demarrage.gd) : titre, barre, lecture du jeu dans un autre fil
├── scenes/jeu.tscn           le jeu (scripts/jeu.gd), bâti par étapes sous cet écran
├── scripts/
│   ├── noyau/                commun à tous : Partie, Sauvegarde, Reglages, Interface, Catalogues, Panneau, ModuleDomaine
│   ├── jeu.gd                assemblage de la partie (monde, voiture du joueur, piéton, caméra, HUD) — propriété du noyau
│   ├── vehicule/             conduite : physique, moteur et boîte, voiture, carrosserie
│   ├── monde/                ville, garage, ciel, outils de construction (Outils3D)
│   ├── joueur/               piéton, caméra, interactions (viser + E)
│   ├── atelier/              atelier : clients, ordres, devis, facture, paie, stock, inventaire, gestes (lot 4a)
│   ├── son/                  sons synthétisés (moteur, ambiance, bruitages)
│   ├── ui/                   HUD, compteur, jauge, menu Échap, carnet
│   └── <domaine>/            un dossier par nouveau domaine (carriere/, police/, entreprise/…)
├── tests/
│   ├── cadre/                SuiteTests, lanceur unique, PlansCaptures
│   ├── domaines/<domaine>.gd suites de tests (découvertes automatiquement)
│   ├── plans/<domaine>.gd    plans de captures (découverts automatiquement)
│   ├── lancer.tscn           scène du lanceur de tests ; captures.tscn : celle des captures
│   └── test_physique.gd      fiche technique calculée (sans scène)
├── captures/                 images 1280 × 720 (et 1366 × 768, 4K), performances.txt, comparaisons web / Godot
└── outils/                   tests.sh, captures.sh, exporter.sh, extraire_donnees.js, captures_web.js, comparaisons.py
```

## Conventions

- **Français partout** : noms de variables, de fonctions, de fichiers, commentaires, messages de commit, textes du jeu.
  Les mots de l'API Godot restent en anglais (`_ready`, `add_child`…). Pas de logo de marque (les noms de modèles réels
  sont permis), pas d'identifiant de modèle d'IA nulle part.
- **GDScript typé** : `var x := 1.0`, `func f(a: float) -> Dictionary`, `for v: Dictionary in liste`. Les avertissements
  de typage sont traités comme des erreurs à corriger.
- **Un domaine = un dossier `scripts/<domaine>/` + un module `modules/<domaine>.gd`** (voir plus bas). Une classe par
  fichier (`class_name` quand d'autres domaines doivent la nommer), des fichiers de moins de ~600 lignes.
- **Signaux plutôt que références croisées** : un domaine ne lit pas les variables d'un autre domaine. Il écoute
  `Partie.evenement` (bus commun) ou appelle l'API publique de l'autre, documentée en tête de son fichier.
- **Tout est généré en code ou en données** : maillages procéduraux (`Outils3D`, SurfaceTool), shaders procéduraux, sons
  synthétisés. Un fichier d'image ou de son n'est ajouté que s'il est créé par nous (licence claire), dans `ressources/<domaine>/`.
- **Performance** : objets répétés en MultiMesh ; décor fixe fusionné (`Outils3D.fusionner`) ; distances d'affichage ;
  ombres seulement là où elles se voient ; sons calculés seulement quand ils s'entendent. Un lot ne doit pas augmenter
  le coût de la logique au-delà de 8 ms par image (test « Coût de la logique par image »).
- **Aucune constante de jeu inventée** quand la version web en a une : on la lit dans `Catalogues` ou on la recopie avec
  la référence (`# js/41 : TAUX garage1`).

## Autoloads communs (`scripts/noyau/`)

| Nom | Rôle | API principale |
|---|---|---|
| `Reglages` | commandes, affichage, qualité, volume | `ACTIONS`, `nom_touche(action)`, `modifier(cle, valeur)`, signal `change`, `vues_retroviseur()` ; actions réattribuables, dont `vue_atelier`, `noir`, `biens` (à pied) |
| `Interface` | thème, notifications, pile de panneaux | `notifier(texte, genre)`, `ouvrir(panneau)`, `fermer()`, `panneau_actif()`, `bloque_le_jeu()`, `theme_jeu`, `style_panneau()`, `descendre_notifications(hauteur)` |
| `Partie` | argent, temps, nuit, statistiques, bus d'événements | `argent`, `jour`, `minute`, `nuit`, `gagner()`, `depenser()` (refuse si l'argent manque), `prelever()` (dû : le solde peut devenir négatif), `euros()`, `heure_texte()`, `emettre(nom, donnees)`, signaux `evenement`, `argent_change`, `nouveau_jour` |
| `Sauvegarde` | fichier JSON versionné, sections par domaine, migrations | `enregistrer_section(nom, ecrire, lire)`, `sauvegarder()`, `charger()`, `existe()`, `effacer()`, `migrer(d)`, `VERSION`, `MIGRATIONS` |
| `Catalogues` | données converties de la version web | `voitures()`, `voiture(id)`, `fiche_physique(id)`, `performances_web(id)`, `boite(id)`, `carrosserie(id)`, `pieces()`, `piece(id)`, `modeles_travaux()`, `taux_horaire(lieu)`, `symptomes()`, `emplois()`, `tuning()`, `stock()` |

**Enregistrement automatique** (`modules/enregistrement.gd`, toutes les 30 s de jeu) : l'état est figé d'un bloc dans une image
(`Sauvegarde.enregistrer_en_fond`, 4 ms au plus, test), mis en texte et écrit dans un fil. Une section peut donc être demandée à tout
moment : `ecrire()` doit rendre un état juste entre deux images. Une suite d'événements qui laisse l'état à moitié changé pendant
plusieurs images appelle `Sauvegarde.differer(noeud)` (fini quand le nœud disparaît). Grosse section : `Sauvegarde.copie(x)` au lieu de
`x.duplicate(true)`. Lire ou déplacer le fichier : `Sauvegarde.terminer_ecriture()` d'abord.

Ordre de chargement : Reglages, Interface, Partie, Sauvegarde, Catalogues.

### Jouer à deux (`scripts/reseau/`, lot 15)

`PartieADeux` (nœud « PartieADeux » du jeu) tient la liaison ; `Transport` est l'interface neutre (`TransportENet` ;
`TransportSteam` prêt, jamais essayé avec Steam, voir STEAM.md) ; `MessagesReseau` est le SEUL endroit où l'on relit ce qui vient du réseau ; `PresenceAmi` montre l'autre joueur
(silhouette, `VoitureAmi`, carte, ligne du HUD) à partir de `SuiviAmi` (lissage). Ouvrir une partie : port UDP 24870.

- **L'hôte fait autorité** (argent, clients, pièces, horloge) ; l'invité envoie des demandes, l'hôte les vérifie et répond.
- **Rien n'est cru** : un message = une ligne dans `MessagesReseau.TYPES` (qui a le droit de l'envoyer, champs, bornes, longueurs).
  JSON seulement : jamais `bytes_to_var_with_objects`, `str_to_var`, RPC ni `Object` venus du réseau. Un message douteux est jeté.
- **Seul, rien** : pas de port, `_process` arrêté, aucun nœud créé. Un domaine ne fait rien de plus tant que `Partie.a_deux` est faux.
- À deux, le menu Échap et les panneaux ne suspendent plus le monde : `Partie.a_deux` neutralise la pause et `arreter_horloge` ;
  `Interface.bloque_le_jeu()` reste vrai (menu compris) et coupe nos commandes. Ne jamais écrire `get_tree().paused = true` sans
  regarder `Partie.a_deux`.
- `AtelierADeux` : l'invité envoie des demandes (`geste` = nom d'un `Interactif`, `action` = fonction d'`Atelier`), l'hôte les rejoue
  avec les mains (`mains`), les outils et l'expérience de l'invité, puis renvoie l'état. Chez l'invité, `Atelier.mandataire` et
  `Interactions.detour` transforment ses actions en demandes : **une nouvelle action d'`Atelier` appelée par un panneau doit commencer
  par `if mandataire.is_valid()`** ; une nouvelle famille de gestes n'a rien à faire (son préfixe de nom va dans `GESTES`).
  `Partie.invite` : ni horloge, ni dépense, ni sauvegarde chez l'invité ; sa partie est sur le disque et revient au départ.
- `TuningADeux` : commandes de tuning chez l'invité (voitures, étapes, gestes « prepa: », accepter, faire, rendre). Les étapes ne voyagent
  pas : `ClientsTuning.etapes_de` et `GestesTuning._ouvrir` doivent donner la même suite de points dans les deux jeux (rien au hasard).
  Refuser, commander et le réglage fin au banc restent à l'hôte. `resp` (« h » ou « g », décidé par l'hôte : le premier qui accepte ou
  travaille) dit qui s'en occupe ; il est effacé au départ de l'invité. L'aide « étape suivante » ne suit que ses propres voitures. Les clients de l'invité sont rangés avec sa partie, rendus au départ.
- `PaiesADeux` : la paie d'une voiture va à qui l'a rendue ; dette notée dans la sauvegarde de l'hôte, reçu de l'invité, identifiant
  par paie : ni perdue ni doublée par une coupure (section « reseau » de la sauvegarde).
- Garage acheté à deux : règles dans `Associes` (carriere/), échanges dans `AssociesADeux`. L'apport de l'invité est d'abord mis de côté
  dans SA partie (`engages`), l'hôte achète, note l'identifiant et enregistre (`traites`), puis répond ; redemander donne la même réponse.
  Une fois le garage acheté, l'invité garde la trace de son apport (`fait`) et redemande à chaque rencontre : si l'hôte a repris une
  partie d'avant l'achat ou recommencé (reconnu par `Reglages.poste`), l'apport est rendu, une fois ; revendu, la trace s'efface.
  Ce qui revient à l'associé passe par `PaiesADeux` (événement « carriere:associe_paye »), même en son absence.
- Responsable d'une voiture : `ordre.resp`, `Atelier.prendre_en_charge / a_ami / mes_ordres / etiquette`.
- `SommeilADeux` : passer une nuit = `PanneauxImmo.coucher(car, faire)`, jamais `Immobilier.dormir` directement depuis un panneau.
- Voiture de l'hôte (`Atelier.a_moi`) : l'invité peut aider, avec les pièces et les outils de l'hôte ; chez lui l'ordre porte
  `noir.ext = "ami"`. La rendre est refusé : aucun paiement possible. Essai sur route de l'invité : second `EssaiRoute` chez l'hôte ; il croit une position si elle est atteignable depuis la DERNIÈRE crue (temps écoulé, pas une image) et compte le chemin vraiment fait.
- Faire agir un point : `jeu.interactions.agir(i)` / `agir_continu` / `relacher`, jamais `i.action.call()` directement.
- Messages courts : touche T (`message`) ou fenêtre « Jouer à deux » ; `PartieADeux.dire(texte)`.
- Tests : `Partenaire` (tests/cadre) lance un vrai deuxième jeu et le pilote ; les ordres sont les méthodes de `second_joueur.gd`.

### Événements (`Partie.evenement`)

Nom `"domaine:quoi"`, données dans un dictionnaire. Chaque domaine documente les siens ici (à compléter par chaque lot) :

| Événement | Données | Émis par |
|---|---|---|
| `joueur:monte` / `joueur:descend` | `voiture` | jeu.gd |
| `conduite:modele` | `voiture`, `id` | vehicule/voiture.gd (`changer_modele`) |
| `conduite:choc` | `voiture`, `autre`, `vitesse` (m/s) | vehicule/voiture.gd (choc entre deux voitures) |
| `conduite:degrade` | `voiture`, `degrade` ({} = réparée) | vehicule/voiture.gd (`regler_panne`, `regler_degrade`) |
| `atelier:client_arrive` | `ordre` | atelier/atelier.gd |
| `atelier:travail_accepte` | `client`, `travail`, `ordre` | atelier/atelier.gd |
| `atelier:piece_posee` | `ordre`, `piece` | atelier/atelier.gd |
| `atelier:voiture_rendue` | job de js/41 `done` : `id`, `client`, `voiture`, `plaque`, `km`, `travaux`, `facture`, `pieces`, `mainOeuvre` (= `main_oeuvre`), `pay` (pourboire compris), `part`, `partPct`, `pourboire`, `avance`, `note`, `rep`, `competences`, `employeur`, `zone`, `jour`, `heure`, `resolu`, `lignes`, `remarques` | atelier/atelier.gd |
| `atelier:client_parti` | `ordre`, `raison` | atelier/atelier.gd |
| `pannes:essai` | `ordre`, `indices`, `metres` | atelier/pannes/essai_route.gd (fin d'un essai sur route) |
| `carriere:emploi` | `id` (poste) | carriere/carriere.gd (embauche, démission, promotion) |
| `carriere:mission` | `titre`, `note` (sur 20) | bureau_etudes/missions_be.gd (mission d'ingénieur validée) |
| `carriere:diplome` | `id` | carriere/carriere.gd |
| `carriere:paie` | `montant` | carriere/carriere.gd (paie à la semaine) |
| `carriere:operation` | `zone`, `dx`, `motif`, `cat` | carriere/societe.gd (mouvement du compte d'un garage) |
| `carriere:voiture_achetee` | `offre` | carriere/carriere.gd (achat en concession) |
| `atelier:voiture_equipe` | job (comme `atelier:voiture_rendue`, plus `staff`, `emp`) | atelier/atelier.gd (voiture rendue par un salarié) |
| `monde:entre_zone` / `monde:quitte_zone` | `zone` (id de Monde) | monde/acces_monde.gd |
| `carte:repere` | `cible` (id de zone, Vector2/Vector3 ou null), `etiquette` | carte/carte.gd |

### Atelier (`jeu.atelier`, classe `Atelier`, lot 4a)

Règles chiffrées sans scène dans `ReglesAtelier` (devis = `MWJ.quote`, `evaluer` = `evalJob`, `paie` = `MWC.payFor`, mêmes
arrondis que le web), pièces selon la voiture dans `PiecesAuto` (`nom`, `prix`, `applique`, `huile_l`, `boite`).

| API | Rôle |
|---|---|
| `faire_venir_client(instantane, options, zone)` → ordre | un client arrive (`{tpl}`, `{travaux, nom}`, `{symp}`, `{mdl}`, `{km}`, `{client}`, `{rend}`) |
| `accepter(ordre)`, `rendre(ordre)` → job, `evaluer(ordre)`, `pret_a_rendre(ordre)` → raison | cycle d'un ordre |
| `ordres`, `ordres_de(zone)`, `ordre_courant()`, `voiture_de(ordre)`, `ordre_de_voiture(v)`, `garage_de(ordre)` | ordres en cours (dictionnaires JSON) |
| `employeur()`, `fournisseur_employeur` (Callable du lot carrière) | `{id, nom, lieu, zone, part, paie, niveauxAutorises, net}` ; par défaut : mécanicien du Garage du Coin |
| `xp`, `niveau(comp)`, `ajouter_xp(comp, n)`, `reputation`, `stats`, `hist` | expérience, réputation, bilan |
| `stock` (`StockAtelier` : `qte`, `prendre`, `ajouter`, `commander`, `livrer`, `reapprovisionner`), `inventaire` (`InventaireAtelier`) | réserves par garage, commandes, 12 places |
| `enregistrer_garage(GarageAtelier)`, `garage_depuis_monde(garage, id, nom)` | un garage de plus (lot monde) : ponts, comptoir, étagère, établi, ordinateur, cour, places, chemins |
| `enregistrer_gestes(classe)` | une famille de gestes détaillés (lot 4b) : classe héritant de `GestesTravail` (voir son en-tête) ; `GestesVidange` en est le premier exemple |
| `familles_de(ordre)`, `gestes_de(ordre)`, `pieces_par_gestes(ordre)`, `pieces_fournies(ordre)` | plusieurs familles de gestes par ordre : malus, remarques, blocages et étapes additionnés |
| `rapporter_neuves(zone)`, `ranger_achats(zone)`, `prendre_besoins(zone)`, `besoins(zone)` | étagère : pièces des ordres, rangement au stock |
| `travail_auto(ordre, rendre)` | travail automatique (js/55) ; touches J (`travail_auto`) et H (`guide`) lues à pied par `modules/atelier.gd` |
| `avancer_minutes(m)` | une action fait avancer l'horloge (js/40 `MW.addMin`) |

Revente des pièces usagées (js/48, `OccasionPieces`, `atelier.occasion`, enregistrée avec l'atelier) : `ferraille(it)` selon la
matière, `valeur_occasion(it)`, `mettre_en_vente`, `remettre_en_etat`, `heure_de_marche` (de 8 h à 20 h) ; onglet « Revendre » de
l'établi ; événement `atelier:occasion_vendue {annonce, prix}`.

Pannes (lot 4c, `scripts/atelier/pannes/`) : `Diagnostic.indices(ordre, situation)`, `codes(ordre)`, `inspection(ordre, piece)`,
`moyens(ordre)` (inspection / valise / essai), `situations()` ; `jeu.atelier.essai` (`EssaiRoute` : l'essai commence quand
le joueur conduit hors du garage une voiture confiée et remontée, et se termine quand il en descend).

Carrière (lot 5, `scripts/carriere/`, `jeu.get_meta("carriere")`, classe `Carriere`) : `employeur()` (format de js/42
`MWC.employer`, branché sur `Atelier.fournisseur_employeur`), `embaucher(id)`, `demissionner()`, `possede(zone)`,
`garages_possedes()`, `reprendre_garage()`, `revendre_garage()`, `travailler_au_coin()`, `societe(zone)` (`Societe` : compte,
salaire, dividendes, impôt, `jour_suivant`), `mouvement(dx, motif)` / `disponible()` (caisse de l'atelier : `Atelier.caisse`,
`Atelier.solde_caisse`), `emprunter(x)`, `inscrire_diplome(id)`, `inscrire_stage(comp)`, `objectif_courant()` (repère sur la
carte du lot 7), `nouveau_jour(d)`. Panneaux : `PanneauxCarriere.carriere / ecole / banque / compte_garage / entretien`,
cartes du comptoir par le crochet `Atelier.cartes_comptoir` ; ligne d'objectif par `Atelier.textes_fiche`. Touche C à pied
(action « vue », libre à pied) : « Ma carrière ».
Patron (js/66, `car.patron`, classe `Patron`, état dans la section carrière) : `taux / marge / indice / flux / exigence(zone)`,
`fixer_prix`, `famille(tpl)`, `accepte / preset / basculer / part`, `agrandir` (réserve, `cap_plus` branché sur
`StockAtelier.places_en_plus`), `reappro(zone, force)` (19 h), `reputation / etoiles`, `rendue(job, qui)`, `objectifs`,
`proposer / accepter / refuser / fin_contrat` (flotte), `bord(zone, periode)` et `recap` (js/65), `effectif` (crochet des
employés). L'atelier lit `Atelier.reglages_patron(zone)` → `{taux, pm, nm, flux, accepte, famille}` pour les clients qui
arrivent. Panneau : `PanneauxPatron.ouvrir(car, zone, onglet)` (« Mon garage », bouton du comptoir).
Employés (js/60, `car.employes`, classe `Employes`, règles `ReglesEmployes`, état dans la section carrière) : `publier`,
`arrivees(zone, force)` (CV du matin), `convoquer`, `embaucher(zone, cv, salaire)`, `licencier`, `former` (1 200 €, 2 jours,
+1), `augmenter`, `jour_suivant(d)` (salaires +45 % le 7e jour, humeur, démissions, maladies), `minute()` (salariés au
travail, clients de l'équipe, rendez-vous), `animer()` (personnages en bleu de travail), `rnd` (hasard injectable : mêmes CV
que le web avec la même suite). Entretien : `Entretien.ouvrir(eq, zone, rdv)`, `choisir(i)`, `conclure(dec)`. L'atelier
offre `client_equipe(zone, options, equipe)`, `rendre_equipe(o, emp)` (événement `atelier:voiture_equipe`, encaissé par la
carrière sur le compte du garage), `retirer_equipe`, `pont_equipe_lever`, `ponts_libres`, et les crochets `bureau(zone)` /
`garage_a_soi(zone)` (ordinateur du bureau → `PanneauxEmployes.bureau`). Les voitures de l'équipe (`ordre.staff`) sont
enregistrées avec l'atelier (chaque salarié reprend la sienne au chargement) et ne sont pas montrées dans la fiche du joueur.
`trajet(zone, a, b)` contourne voitures et colonnes ; `ReglesEmployes.accord(personne, texte)` accorde « embauché(e) ».
Suivi de gestion (js/65, `car.gestion`, classe `Gestion`, données dans `pat.gest`, panneaux `PanneauxGestion`) : `inscrire(job)`
(registre, à partir de `job.suivi` = `Atelier.suivi_de`), `rentabilite`, `equipe`, `verdict`, `bord`, `registre(zone, filtre)`,
`retours()` / `garantie_due` (retours sous garantie : ordre avec `garantie {rec}`, facture nulle).
Concessions (js/42d, `Concessions` statique, panneau `PanneauxConcession.ouvrir(car, id)` sur la porte de chaque concession) :
`prix_neuf`, `prix_occasion`, `fiche` (0 à 100 et vitesse maxi de `Catalogues.performances_web`), `catalogue(id)`,
`annonce(id, k)` / `stock(id, jour, vendues)` / `parking(...)` (mulberry32, mêmes annonces que le web), `reprise(voiture)`.
Voiture du joueur (js/42 getCar/setCar) : `car.voiture_joueur()`, `changer_voiture(v)`, `acheter(offre, "cash"|"credit")`,
`essayer(offre)` / `rendre_essai()`, `maj_parkings()` (occasions exposées sur `Concession.places_occasions`, sans
physique) ; événement `carriere:voiture_achetee`. Au départ, le joueur conduit la vieille Noroît IV (`golf4`).
Travail au noir (js/43, `scripts/carriere/noir/`, `car.noir`, classe `Noir`, état dans la section carrière) : jauge de la
voisine (`gauge`, `mult`, `bruit`, `geste` branché sur `Atelier.geste_noir`), `demande(o)` / `accepter` / `refuser`,
`minute()` (rendez-vous : `Atelier.client_noir` pose la voiture sur un emplacement de la cour), `paie` (`Atelier.paie_noir`,
liquide), `rendue`, `denoncer` / `controle` / `mairie`, `heure_suivante`, `jour_suivant`, matériel, annonces, voisine,
auto-entrepreneur. La cour (`CourNoir`) est déclarée à l'atelier comme garage « cour » sans comptoir, ses emplacements sont
des `Chandelles` (sous-classe de `PontElevateur` : 45 cm, méta « haut » lue par `Atelier.leve`) ; `Atelier.levage_noir`
exige le cric et les chandelles. Panneaux `PanneauxNoir` (touche N, porte de Pièces Auto Express : matériel du noir). Les
voitures au noir sont enregistrées avec l'atelier.
Magasins (js/41 shop) : `PanneauxMagasin.ouvrir(car, zone, onglet)`, porte « pieces » (et pieces2, pieces3, casse par
`AccesMonde.MEME_PORTE`) : pièces, outils, ferraille, matériel du noir, petites annonces. Régions : l'atelier enregistre les garages
sur `monde:garage_construit`, la carrière expose les occasions sur `monde:concession_construite` (une voiture par image).
Immobilier (js/52, `scripts/entreprise/immobilier.gd`, `car.immo`, classe `Immobilier`, état `c.immo`, catalogue
`donnees/immobilier.json`) : `a(id)`, `titre(id)`, `raison_achat` / `acheter(id, "cash" | "credit" | "rent")`, `vendre(id)`,
`places_libres()`, `garer(voiture)`, `prendre(i)`, coffre (`ranger` / `reprendre`), `dormir(id)`, charges chaque semaine
(`nouveau_jour`), panneaux « À VENDRE » et drapeau `immo` des zones de la carte (`maj_monde`). Un garage acheté a sa société ;
`car.travailler_a(zone)` y travaille à son compte (emploi « proprio »). `car.acheter(offre, mode, garder)` : l'ancienne voiture
est reprise, ou rangée au garage privé. Fenêtres `PanneauxImmo` (touche B : mes biens). `Atelier.accueil_garage` ouvre la fiche
à l'accueil d'un garage où l'on ne travaille pas. Événement `carriere:immo {bien}`.
Intérieurs des logements (js/52a, `scripts/entreprise/logements.gd`, `car.logis`, classe `Logements`, plans
`donnees/logements.json`, meubles `Meubles`) : `entrer(id)` / `sortir()` / `dedans`. Bâti à l'entrée, retiré à la sortie, posé à
y = −30 sous le bâtiment ; pendant la visite `pieton.sol` rend cette hauteur, la ville est cachée et `ciel.dedans` vaut 1.
`StockAtelier.coffre_de` : une commande en ligne passée chez soi est livrée au coffre.
Usines (js/52u, `scripts/entreprise/usines.gd`, `car.usines`, classe `Usines`) : `entrer(id)` (même avant l'achat), `sortir()`,
`info(id)`, `lancer_banc()`. `Logements` et `Usines` héritent de `Interieur` (salle sous la ville, sol, lumière, brume, retour
devant la porte).
Mode administrateur (js/54, `scripts/entreprise/admin.gd`, classe `Admin`, état `c.admin`) : bouton du menu Échap ;
`regler(car, oui)`, `appliquer(car)`, `faire_venir(car, options)`, `aller(car, zone)`.
Bureau d'études (lot 13, `scripts/bureau_etudes/`) : tables `donnees/bureau_etudes.json` lues par `OutilsBE.t(table, clé)` ; une
conception est un dictionnaire JSON (`OutilsBE.conception(o)`, mêmes clés que js/01 DEF). `MoteurBE.new(conception, pannes)` (js/03)
calcule tout le moteur ; les résultats gardent les noms courts du web (`peakP`, `rel`, `fails`…).
`VehiculeBE.new(conception, moteur)` (js/04) calcule la voiture (`temps.t100`, `vmax`, `costs`, `seg`, `controles`…) ;
`OutilsBE.corriger(conception)` (js/02 sanitize) remplace les choix incompatibles. Compter 18 ms par voiture : ne pas recalculer à
chaque image.
`EntrepriseBE` (js/21) : la marque ; état JSON `G` (noms du web), conception en cours `S`, `fonder(o)`, `trimestre()`, `lancer_modele`,
`rechercher`, `agrandir_usine`, `ecrire()` / `lire(d)`. Règles autour, en fonctions statiques : `EpoquesBE` (js/20, choix verrouillés),
`RivauxBE` (js/29), `CompetitionBE` (js/30), `MarketingBE` (js/31). Test : 7 parties complètes identiques au web.
La marque du joueur : `car.marque` (`EntrepriseBE`, `G` vide tant qu'elle n'est pas fondée), `car.fonder_marque(nom, usine)`,
`car.peut_fonder(capital)`, `car.investisseurs()`, `car.siege(usine)`, `car.clore_marque()` ; événement `carriere:marque` {nom, usine}.
Écrans : `EcranMarque.ouvrir(car, page)` (quartier général, sept pages ; le temps de la marque ne passe que là, ville en pause),
`EcranConception.ouvrir(car)` (sept étapes, réglages de la table `UI`, règles dans `ConceptionBE`), `CourseBE`. Base commune `EcranBE` ;
banc d'essai `EcranBanc.ouvrir(car)` sur le modèle `BancBE` (js/08, 12, 14 : températures, pannes, fatigue, casse, vue des quatre temps `CycleBE` (js/10, 13) ; identique au web sur
40 moteurs) ; moteurs enregistrés `MesMoteursBE` (js/27, dans `G.moteurs`). Un `EcranBE` met la ville en pause et la relance à la fermeture
du dernier écran empilé : ne pas utiliser `pause_jeu` avec lui ; voiture conçue en 3D : `Voiture3dBE.creer(conception)` (js/24, 60 à 110 ms, à garder plutôt qu'à refaire), plateau tournant `Vue3dBE`,
moteur en 3D : `Moteur3dBE.creer(moteur)` (js/07 et 07b, 55 ms en moyenne ; `pieces`, `poser(angle)`, `ecorcher`, `chauffer(T, thermique, casse)`, `designer(i)` ; pièces comparées au web sur 79 moteurs) et ses commandes `VueMoteurBE`,
mode libre `EcranConception.ouvrir_libre(car)` (projet `LibreBE` : ni époque ni marque, gardé dans `c.libre` ; depuis le menu principal, `ouvrir_libre(car, true)`, gardé dans `user://bureau_libre.json` sans toucher à la partie) ; carrière de constructeur à part, depuis le menu principal : `ConstructeurBE.menu(car)` (fondée de 1900 à 2000, `user://constructeur.json`, jamais la partie du mécanicien ;
`e.a_part()` vrai, `e.enregistrer()` après chaque trimestre, à chaque écran fermé et toutes les 30 s ; un écran reçoit toujours `e`, jamais `car.marque`) ;
aide lisible sans souris : `EcranBE.zone_aide(lignes)` dans l'écran, puis un simple `tooltip_text` sur l'élément ou sur le réglage qui le contient ; missions d'ingénieur du Centre technique `MissionsBE` (js/42 : `centre(car)`, `evaluer`, `soumettre` ; état `c.mission`, `c.grade`),
essais de la voiture `EcranEssais.ouvrir(car)` (js/11, 17, 25, 26) sur le modèle `EssaisBE` (départ arrêté, vitesse stabilisée, endurance, fiche technique ; identiques au web sur 40 voitures) atelier de montage `EcranMontage.ouvrir(car, projet, nom)` (js/28 : règles `MontageBE`, hall 3D `AtelierMontageBE`, première personne au clavier, à la souris ou à la manette),
et la piste en 3D `PisteBE` (cinq décors, quatre vues), son en direct `SonEssaiBE`,
fatigue, casse et pannes provoquées communes au banc et à la piste : `EntrepriseBE.usure`,
roues à part pour les faire tourner : `Voiture3dBE.creer(conception, true)`,
modèles en vente exposés au quai de l'usine siège ; dessins `DessinVoitureBE` (profil 2D) et `GrapheBE` (courbes, barres). Accès : bureau d'études ou porte de l'usine siège, terrain industriel. Marque fondée sur le terrain : `SiegeMarque` (scripts/entreprise/siege_marque.gd) y pose l'usine à son nom, tenue à jour par `Immobilier._terrain` ; message `siege` à deux.
Honnêteté (js/49, `scripts/carriere/arnaque.gd`, `car.arnaque`, classe `Arnaque`, état `c.arn`) : facture arrondie
(`ordre.fraud` = {neuf, mo, fant}, `ReglesAtelier.evaluer(…).fraude` = {kinds, gain, vol}), `risque(genres)`, `au_comptoir(ordre)`
avant la facture, `apres(ordre, job, ev)`, `vol_de_stock`, `jour_suivant`. Crochets de l'atelier : `au_comptoir`, `apres_rendu`,
`facturation` (carte de l'écran de rendu), `vol_de_stock`, `textes_carnet`. Événement
`carriere:arnaque_decouverte {client, genres, comptoir}`. Sans objet pour les voitures au noir.

Panneaux : `PanneauxAtelier.comptoir / point / rendre / voiture_rendue / etagere / etabli / ordinateur / carnet / auto / auto_garage`,
`GuideAtelier.ouvrir`. Points d'interaction : `atelier:<garage>:comptoir|etagere|etabli|ordinateur`,
`atelier:<ordre>:capot|habitacle|dessous|roue_av|roue_ar`, gestes `vidange:<ordre>:…`.
Gestes du lot 4b (`scripts/atelier/gestes/`, module `gestes`) : `GestesFreins` (roues, freins, pneus : `freins:<ordre>:ecrou:<coin>:<n>|roue:<coin>|pneu:<coin>|vis_et|etrier|plaquettes|piston|vis_br|disque|tambour|machoires:<coin>…|pedale`)
et `GestesPieces` (filtres, batterie, alternateur, démarreur, injecteurs, distribution, embrayage, sonde lambda, ampoules,
essuie-glaces, bougies, courroie d'accessoires : `pieces:<ordre>:fix:<pièce>:<n>|cv:<pièce>|piece:<pièce>|bougie:<n>|courroie:courroie|courroie:tendeur`).
Vue rapprochée (js/46z, 46m) : `VueAtelier.entrer(jeu, interactif)` (clic droit ou croix haut devant une pièce), panneau de
l'Interface ; `zones()`, `aller(zone)`, `entrees(cible)`, `lancer(cible, en_serie)`, `occupe()`, `quitter()`. Les séries comparent
le nom sans numéro final (`freins:<ordre>:ecrou:0:`) et le libellé sans chiffres : garder cette forme pour de nouveaux points.
Moteur et dessous : `Visibilite` cherche un angle d'où le geste se voit (rayons contre `Carrosserie.obstacles()`, calculé dans le fil de
`BaieDetaillee`) ; s'il est enfermé, `Carrosserie.percer(point)` ouvre un trou net dans la mécanique. Test : domaine `visibilite`.
Peinture : `Carrosserie.peindre(couleur, finition)` (`MateriauxVoiture.FINITIONS`, noms de `donnees/tuning.json` ; "" = finition
d'usine) ; le décor reflété est dessiné par `scripts/voitures/peinture.gdshader` et suit le jour (`regler_decor`).
Pièces séparées sur la voiture en réparation : `Carrosserie.separer_baie()` / `reunir_baie()`, `separer_chassis(ids)` / `reunir_chassis()`.
Ancres de la baie utilisées : `coils` (tableau, un par cylindre), `gearbox`, `bellhousing`, `starter`, `timing`, `inj`, `belt`, `tens`, `lambda`.

### Outillage (`Outillage`, `MainsOutil`, `EtapeSuivante`, `scripts/atelier/`, module `outillage`)

Les outils se prennent à la servante, posée à côté de la voiture en cours. Un geste branché par `Outillage.garder(jeu, point, modele)` refuse
en nommant l'outil (`OutilsGeste.demande` → [outil, douille, précision, nom]) tant qu'il n'est pas sur le joueur ; une pression à la servante
prend tout. `MainsOutil` : gants et outil devant la caméra, sans deuxième passe de rendu. `EtapeSuivante` : anneau vert sur le prochain
geste, donné par `GestesTravail.suivant()`. L'avancement du travail (comptoir, pièces, pont, réparation, refermer, cour, rendre) vient de `PremierClient.phase`,
commun à l'objectif et à l'aide : ils disent la même chose. Panne : l'aide dit où
chercher (valise, endroits à inspecter, pièces voisines), jamais la cause. Tests : domaines `aide`, `aide_niveaux`, `aide_niveaux_2`, `aide_pannes`
(plusieurs voitures : `aide_journee`, `EtapeSuivante.suivie` ne change que si la voiture est finie, bloquée, ou si le joueur passe à une autre)
(l'aide suivie à l'aveugle donne 5 étoiles ; `PANNES=toutes` pour les 59 pannes). Réglages (`Reglages`, section « Atelier » du menu) : `outils_soi_meme`, `gestes_detailles`,
`etape_suivante`. Un nouveau test qui fait des gestes sans passer à la servante remplit d'abord `Outillage.de(jeu).pris`.

### Gestes de tuning (`GestesTuning`, `scripts/atelier/gestes/gestes_tuning.gd`, module `gestes_tuning`)

Les étapes de `ClientsTuning` faites à la main, sans rien changer à ce module : pour l'étape en cours de chaque commande au poste, des
points `prepa:<commande>:<zone>:<geste>` sur la voiture, par rangs ; le dernier appelle `ClientsTuning.etape`. Onze familles : roues,
pneus, freins, suspension (sur chandelles), échappement (dessous), turbo, admission (capot ouvert), cartographie (valise, sangles),
peinture (ponçage, apprêt, deux couches, cuisson, polissage), film, et fixations pour le reste. Même vue rapprochée que l'atelier.
Le bouton « Faire : … » du panneau reste ; `atelier.gestes_detailles = false` retire les points. L'aspect de la voiture se déduit de
l'étape : gestes et boutons se mélangent. Les gestes faits d'une étape entamée restent dans la commande (`faits` : étape,
numéros des points) : elle reprend où elle en était après un chargement. Les pièces d'origine déposées quittent le châssis
(`Carrosserie.retirer_du_chassis`, annulé par `reunir_chassis`). Peinture et film : `PanneauxPeinture`, panneau par panneau
(`par_panneau` de `peinture.gdshader`).

### Personnages (`Personnage`, `scripts/personnages/`)

Clients, salariés, candidats, conducteurs, contrôleur, voisine, ingénieur, autre joueur, policier (`AgentPolice`) : tous des `Personnage`.

- `habiller(ap, tenue)` : `ap` est une apparence (`ReglesEmployes.apparence`, ou stable : `ApparencePersonnage.de(cle)`,
  `.de_client(nom, plaque)`) ; `tenue` = « ville », « travail », « police ». Clés en plus : `habit` (tshirt, chemise, pull, veste),
  `coiffe` (casquette, bonnet, police), `casque` (sa couleur). Même apparence → même personne, y compris après une sauvegarde.
  `construire(couleurs…)` reste possible. Un modèle nouveau est bâti dans un autre fil : la personne paraît quelques images après
  (`corps_pret()` pour attendre).
- `pose` : idle, capot, roue, dessous, clavier, assis, parle, discute, menace ; `humeur` (−1 … 1), `parle`, `bras_tendus`, `yeux()`.
- `CorpsPersonnage` : un squelette, deux maillages d'une surface par variante (partagés) ; couleurs dans le matériau, morphologie dans
  l'échelle des os « v_… ». De près : visage, doigts, boutons (15 000 triangles) ; au-delà de `Personnage.PORTEES`
  (3,5 m en qualité basse, 7 m en moyenne, 12 m sinon) : 2 200 au plus. L'ombre est toujours celle du maillage simple.
- Passants (`MaillagePieton`, `pieton.gdshader`) : le même corps, version légère, toutes variantes dans un seul maillage (4 700 triangles) ;
  la foule reste un `MultiMesh`, un appel de dessin. Si `CorpsPersonnage.REPOS` change, recopier les pivots dans le shader.
- Coût par personne, ombres comprises : 3 appels de dessin à 5 m (30 avant), 1,8 à 25 m (24 avant) ; animation 15 à 30 µs, une image
  sur trois au loin.

### Monde (`Monde`, `Ville`, `Garage`, `AccesMonde`) — lot 2

- `Monde` (données pures, js/40 : ZD, makeZone) : `Monde.zone(id)`, `zones()`, `zones_du_type(type)`, `zone_en(x, z)`,
  `loc(zone, u, v)`, `emprise(zone)`, `RX`, `RZ`, `RUES`, `ETENDUE_RUES`. Champs d'une zone : `id nom court type x z w d cote H
  interieur np immo tune n entree porte ry` ; garages : `ponts` [{x, z, ry, u}], `etabli`, `etagere`, `accueil` (Vector2).
- `Ville` (jeu.ville) : `hauteur_sol(x, z)`, `garages` (id → Garage), `VOIE`, `STATIONNEMENT`, `HAUTEUR_TROTTOIR`, `emprises`.
- `Garage` (un par zone garage ; jeu.garage = Garage du Coin) : `Garage.de_zone(id)`, `pont`, `ponts`, `cap_pont()`, `comptoir`,
  `place_client`, `etabli`, `etagere`, `ordinateur`, `rangement_bac`, `cour`, `place_client_garee`, `cap_client_gare`,
  `places_clients`, `depart_client`, `cap_depart_client`, `chemin_arrivee()`, `chemin_depart(p)`, `chemin_vers_pont(i)`,
  `approche_pont(i)`, `attente_client`, `W(u, v, y)` (repère web → monde), `contient(p)`.
- `Concession` (jeu.ville.concessions[id], js/45k : concess_rd, concess_pc ; zones de type « occasion », champ `concession`) :
  `places_occasions` [{position, cap}], `livraison`, `vendeur` ; `Monde.plan_concession(c)`, `Monde.local_concession(c, x, z)`.
- `AccesMonde.definir_porte(id, fonction(zone))` : remplace l'action de la porte d'un lieu (js/40 : MW.setDoor) ;
  interactions `monde:porte:<id>` et `monde:pont:<garage>:<i>`.

### Carte (`Carte.instance`, `scripts/carte/`) — lot 7

- `definir_repere(cible, etiquette)` (MW.setMarker : id de zone, Vector3 / Vector2 (x, z), ou null), `repere_position()`,
  `nom_repere()`, `itineraire()` (points x, z par les rues), `ouvrir_grande_carte()` ; `Itineraire.calculer(a, b)`,
  `Itineraire.longueur(pts)` ; `PlanCarte` (dessin réutilisable ; un autre domaine y dessine avec un nœud du groupe « dessins_carte » qui a la méthode `dessiner_carte(plan)`). Sauvegarde : section « carte ». Touche : action « carte »
  (M ; ajoutée par le module tant qu'elle n'est pas dans Reglages.ACTIONS).

  Hors de la ville, `Itineraire.calculer` prend le trajet le plus rapide par le réseau des régions (moins de 1 ms) ;
  mini-carte et grande carte dessinent `Reseau` et `Regions.regions` : une région enregistrée y apparaît d'elle-même.

### Régions (`Regions.instance`, `scripts/regions/`) — lot 11
- `Reseau.principal()` (données seules) : `noeuds`, `troncons` ({id, a, b, classe, chemin: Chemin, longueur, limite…}), `giratoires`,
  `plus_proche(x, z, marge)`, `limite(x, z)` (km/h, −1 hors route) ; voies par classe : `Reseau.CLASSES[classe].voies`
  ([[décalage à droite, sens]…]). `Chemin` : `pos(s, o)`, `tangente(s)`, `projeter(p)`.
- `Regions` construit à l'approche (620 m) par tranches de quelques ms : `ajouter_region({id, nom, court, boite, limite, construire})`,
  `ajouter_unite(id, boite, construire)` ; le constructeur est une coroutine qui appelle `await Regions.instance.tranche()` entre
  deux petits travaux. `preparer_autour(x, z, true)` construit tout de suite (tests, téléportation), `pret()`, `stats()`, `hauteur_sol(x, z)`.
  Règle des constructions : n'attendre que `tranche()`, `image_suivante()` ou une autre construction, et sortir si la partie
  se ferme (`if not await regions.tranche(): return` ; `if Regions.ferme(): return` après un appel). À la fermeture, `Regions`
  réveille une dernière fois la construction en cours : rien ne reste suspendu sur une scène libérée (`tests/domaines/fermeture.gd`).
- Une région = un fichier `region_<nom>.gd` : `ZONES` (lieux, ajoutés à `Monde`), `routes(reseau)`, `enregistrer(regions)`,
  `construire(unite, regions)`. Décor commun : `DecorRegion` ; chaussées : `RouteMaillage`.
- `TraficRegions` (nœud `TraficRegions` du jeu) : voitures sur les files des régions quand la caméra sort de la ville ; `imposer(n)`,
  `poser(voie, s, v)`, `vider()`, `etape(dt)`, `stats()`. Un choc avec le joueur émet « circulation:choc », comme en ville.
  Autoroute : camions (`PoidsLourds`, 88 km/h, file de droite, semi-remorque articulée) et dépassements ; `_file_libre` décide d'un
  changement de file (marges plus grandes pour le joueur). Un camion ne quitte pas l'autoroute.
  Portes de la ville : `Circulation` et `TraficRegions` se passent les voitures (`vers_regions`, `accueillir`) ; aucune n'apparaît ni
  ne disparaît à vue à moins de `Circulation.A_VUE` (150 m). Les bouts de rue sans suite ne sont parcourus que vers la ville.
- `VoiesRegions.liste()` : files de circulation des régions et leurs raccords, au format de `RoutesPolice.ajouter_voies()`.
- Événements : « monde:garage_construit », « monde:concession_construite » ({zone}) quand un lieu d'une région vient d'être bâti ;
  « regions:peage » ({montant}).
- `RegionMontagne.hauteur(x, z)` : relief de la Corniche (calculé dans un fil d'arrière-plan, données seules).
- `Regions.sols` : surfaces en relief ([Rect2, hauteur]) lues par `hauteur_sol` (quai de Port-Neuf).
- `Garage` et `Concession` : `progressif = true` avant l'ajout à la scène pour une construction étalée (signal `fini`).

### Ambiance sonore (`jeu.ambiance`, classe `Ambiance`, `scripts/son/`) — lot 8

- `analyser(x, z, o)` → {poids (`LIEUX` : ville, pavillons, campagne, autoroute, industrie, commissariat, atelier, concession, logement), int, nuit,
  trafic, travail, dominant, radio, montagne, moments (facteurs selon l'heure), sources (bruits ponctuels), continues (fontaine, terrasse)} ; `etat()` ; `niveau` (0..1, réglage « Ambiance ») ; `jouer(nom, db, bus)` (événement ponctuel) ;
  `enregistrer(lieu, secondes, chemin)` (WAV hors ligne). Bus créés au lancement : « Ambiance » → Master,
  « AmbianceExterieur » (passe-bas) et « AmbianceInterieur » (réverbération) → Ambiance. Sons : `SyntheAmbiance`.
- En pause, la ville continue à 0,4 (`_niveau_pause`) et se tait sous un écran du Bureau d'études. Limiteur à la sortie (Master) : plusieurs sons forts
  ensemble ne saturent pas. `Ambiance.son(nom)` : son déjà calculé pour un lecteur placé ailleurs (souffle des portes du bus, `BusVille._souffler`).
- `SonMoteur` : `a_bord` (réglé par `CameraJeu` : même force que dehors, étouffé), `choquer(vitesse)` (choc de tôle, appelé par `Voiture`). `charge` tombe à 0,15 pendant un passage de rapport,
  `frein` (0 à 1, par `Voiture`), `sol` (« dur », « herbe », « gravier », par `PasJoueur.surface`), `cogner(marche, vitesse)` (trottoir,
  appelé par `Voiture._suivre_sol`), `manuelle` (levier, à bord).
  Un bruit continu s'établit et retombe en quelques millisecondes, jamais d'un coup.
- Sons des lieux hors du centre : `SyntheLieux`, second lot calculé après ceux de la ville (`_complet_lieux`). Un événement nouveau : une ligne dans
  `EVENEMENTS` (cadence par lieu, moment, volume) et une fonction du même nom. Jamais deux fois de suite la même variante ; une boucle dérive lentement.
- `Ambiance.variantes(nom)` : six pour les bruits fréquents (`NOMBREUX`), trois pour les autres ; 24 Mo de sons en tout, 13 s de calcul dans le fil.
- `SonsTrafic` : moteurs de la circulation, trois lecteurs sur les plus proches (ville, bus, police, régions), boucles calculées d'avance, Doppler.
- `PasJoueur` : un pas à chaque creux du balancement de la tête, selon `sol(p)` (« dur », « herbe », « atelier »).
- **Mesurer le son** : `outils/ecoute.sh <dossier>` enregistre la sortie en temps réel dans une soixantaine de situations (`tests/ecoute/ecoute.gd`) et donne
  niveaux, spectre et ruptures, avec un .wav par situation. À relancer après tout changement de son.

### Conduite (`Voiture`, `scripts/vehicule/voiture.gd`) — lot 3

Les fiches sont **au format du catalogue web** (`Catalogues.voiture(id)`) ; `PhysiqueVoiture.creer(fiche, reglages)` et
`GroupeMotopropulseur.creer` sont les portages exacts de MWPHYS.spec et MWGMP.creer (0-100 et vmax des 66 modèles
identiques à `donnees/performances_web.json`, vérifié par le test « Recette »).

| API | Rôle |
|---|---|
| `fiche`, `modele_id`, `nom_affiche` | modèle conduit (« compacte » = voiture générique de départ, `vehicule/fiche_compacte.gd`) |
| `changer_modele(id) -> bool` | physique et son du modèle (la carrosserie propre au modèle : lot Voitures) |
| `regler_panne(cause)` | mode dégradé (js/63b) : `huile` 0,4 × puissance / 50 km/h, `surchauffe` 0,5 / 60, `crevaison` 40 km/h et adhérence × 0,8, `batterie` 0,75 / 70 ; `""` = réparée. Le moteur ne cale jamais |
| `regler_degrade({eng, vm (km/h), grip, brk, cle})` | mode dégradé brut (MW.drv.degrade), p. ex. plaquettes usées : `{brk: 0.6, cle: "plaquettes"}` |
| `regler_reglages(r)` | réglages de conduite du tuning (MW.drv : ch, nm, mass, vm, acc, brk, turn, grip, trac, demul, trainee, appui…) |
| `Voiture.PANNES` | catalogue des pannes ci-dessus |
| `gmp.manuel`, `gmp.demander(±1)` | boîte séquentielle (option `Reglages.boite_manuelle`, actions `rapport_plus` Maj/RB, `rapport_moins` Ctrl/LB) ; rétrogradage refusé au-delà de la zone rouge |
| `PhysiqueVoiture.choc_deux_voitures(a, b, n, ra, rb)` | choc entre voitures : masses, inerties de lacet, quantité de mouvement conservée ; événement `conduite:choc` |
| `modules/circulation.gd`, `scripts/circulation/` | lot 6 : voitures de la ville et piétons (`Circulation` : `stats()`, `imposer_densite`, `poser_voiture`, `poser_pieton`, `regler_graine`, `feux`) ; événement `circulation:choc` ; passants : un maillage (`MaillagePieton`) habillé et animé par `pieton.gdshader`, un appel de rendu |
| `modules/police.gd`, `scripts/police/` | lot 12 : `RoutesPolice` (graphe des voies, A*, barrages ; `ajouter_voies` pour les régions), `Police` (`etape`, `unites`, `voit`, `temoin`, `voulues`, `nouvelle`), `UnitePolice` ; `envoyer` ; `Infractions` (excès, feu, accrochage, piéton : vus, mis en scène ou signalés par un témoin ; événement `police:infraction` : `unite`, `infraction`, `origine`), `Limitations.en(p)` (km/h) et panneaux, `BaremePolice.calculer(inf)`, `DossierPolice` (points, avis ; section « police ») ; `Police.lancer_affaire(unite, infraction, origine, options)`, `AffairePolice` (sommation, contrôle, dialogue, refus, police semée ; événement `police:avis`), `PoursuitePolice` (niveaux 1 à 5, renforts, rôles, barrages), `ConduitePolice` (conduite physique), `RetroPolice` (rétroviseur), `RadarsPolice` (radars fixes), `Commissariat` (Porte Est ; voitures garées), routes des régions (`VoiesRegions.liste()`), `flasher(infraction)`, courrier du matin, `EffetsPolice`, `SirenePolice`, `HudPolice`, `AgentPolice` ; jamais de fourrière ni d'immobilisation ; événement `police:choc` (`vitesse`, `unite`, `faute`) ; `circulation:choc` donne aussi `allure` ; obstacles pour la circulation : `Circulation.supplement` ; `Circulation.supplement_regions` (même format, rempli par le trafic des régions) : obstacles pour la police. Référence web de la présence : `outils/mesurer_police_web.js` |
| `modules/conduite.gd` | traces de pneus (`TracesPneus`, js/40s) et lignes de vitesse / vignettage (`LignesVitesse`, js/40v) |
| `CameraJeu.VUES`, `vue_suivante()` | poursuite vivante (champ 64→84°, recul, glisse, tremblement, secousse de choc), capot, intérieur (C) |
| `Habitacle` (`vehicule/habitacle.gd`) | habitacle détaillé, compteurs gradués selon la fiche, `regler_eclairage` (allumé par la caméra en vue intérieure) |
| `MiroirDessine` (`vehicule/miroir_dessine.gd`, `.gdshader`) | rétroviseur intérieur dessiné dans la glace, sans deuxième vue de la scène, à toutes les qualités : ajouté par `Habitacle.regler_eclairage(true)`, retiré sinon. `decor(jeu, p, cap)` (ville, route, autoroute, garage, terrain), `immeubles` (volumes de `Cachant`), `vehicules` (six au plus : ville, bus, police, régions ; gabarit, feux, gyrophares). Coût : deux appels. La vue de la police (`RetroPolice`) n'en dépend pas |
| `GarnituresHabitacle` (`vehicule/garnitures_habitacle.gd`) | sièges, portes, volant, console, bloc central et autoradio en trois niveaux (`niveau(fiche)` : ancienne, courante, haut de gamme) ; une pièce nouvelle prend un matériau de l'habitacle, sinon elle coûte un appel de rendu. Écran : `ecran_habitacle.gdshader`, mis à jour par `Habitacle._afficher` |
| `carrosserie.oeil_conducteur`, `carrosserie.rayon_roue` | interface avec le lot Voitures : vue intérieure et rotation des roues ; `construire_modele(id, couleur)` est appelé par `changer_modele` s'il existe |
| `son.carburant` / `son.panne` | son synthétisé : essence, diesel (claquement, filtre fermé), électrique (onduleur) ; ratés, vapeur, pneu qui bat |

### Vrais modèles dans la circulation
`CorpsVille` (nœud de `Circulation`) prépare la flotte de la partie en trois finesses (corps simplifié du modèle, plus léger, puis
`SilhouetteVille`, ≈ 1 000 triangles), une surface chacune, dessinées par lots avec `voiture_ville.gdshader`. `NOMBRES` : combien et
jusqu'où selon la qualité (0 en Basse ; en Haute et Ultra le corps léger va jusqu'au bout de la vue) ; au-delà, ou tant que le modèle n'est pas prêt, `CarrosseriesVille`. L'affichage seul change : la
simulation ignore tout cela. `OmbresVille` : une tache douce au sol par voiture jusqu'à 90 m (un appel, toutes qualités, plus légère la
nuit) et l'ombre du soleil pour les 4 (Haute) ou 8 (Ultra) plus proches, portée par une caisse simple invisible (un lot). `LotsVrais` dessine ces
vrais modèles pour une liste de voitures ; `GareesRegions` (nœud `Garees` de `Regions`) s'en sert pour les voitures garées des régions, avec
ses propres `NOMBRES` : la caisse remplacée reste dans son lot fixe, invisible sauf pour l'ombre (INSTANCE_CUSTOM.a = `CACHEE`).
`TraficRegions` fait de même (`NOMBRES`, `ombres`) ; ses camions ont leur propre dessinateur (`lourds`, `NOMBRES_LOURDS`)
et leurs formes dans `CorpsLourds` (deux finesses, deux faces de cabine, quatre remorques ; `DecorRegion.camion_gare` pour ceux
qui sont garés) ; leur ombre du soleil vient de boîtes (`OmbresVille`). Les routes des régions sont à plat : tout y
roule à `Y_ROUTE`, un essai le vérifie dans le relief.

La nuit, tout le bloc optique d'un vrai modèle s'éclaire (rôles `BLOC_AVANT`, `BLOC_ARRIERE` : sombres le jour) et `LotsVrais` ajoute un halo
par feu (un appel, `HALOS`). `CarrosseriesVille.ECLATS` et voiture_ville.gdshader portent les mêmes forces : changer les deux ensemble. L'essai
« La nuit : phares… » compare chaque corps des 66 modèles à la caisse simple.

Couche d'éclairage : tout ce qui est voiture (joueur, clients, police, ville, régions, camions) est affiché sur `Carrosserie.COUCHE_VOITURES` ;
créer ses maillages par `Carrosserie.maille()`. Les deux phares d'une voiture éclairent tout le reste ; une troisième lumière, douce, n'éclaire
que cette couche : la voiture qui précède garde sa couleur. Les glissières et murets des routes (`RouteMaillage`) y sont aussi. Une lampe ordinaire (masque par défaut) éclaire les deux.

Rien d'invisible n'est dessiné : `DecorRegion.halo_de_nuit(g)` pour toute lueur au sol (cachée le jour) ; une voiture s'arrête à `FIN_VOITURE`, ses roues
à `FIN_ROUES`.

Pleins phares : action `pleins_phares` (L, croix ↑), `Voiture.pleins_phares` ; `Jeu` ne les garde que feux allumés. `Carrosserie.regler_pleins_phares`
règle les projecteurs et le témoin. À deux : champ « pp » de « pos ». De jour : simple appel (`appel_phares`). `LotsVrais.eblouir` : réponse d'en face.

Ronds des phares au sol : `LotsVrais._poser_ronds`, derniers du lot des halos (rayon négatif : carré posé au sol), deux par file, douze par lot, rien en Basse.

Autobus : `BusVille` (nœud `Bus` de `Circulation`, avancé par `etape`), corps `CorpsBus` (trois finesses, rôles .64 et .69 : intérieur et vitres
éclairés la nuit), arrêts et lignes dans `ArretsBus` (Monde). Chaque `Ligne` est une boucle de droites et de virages à gauche, l'abscisse `s` est
celle de l'essieu avant. Les autres les voient par `obstacles()` ; au carrefour `tourne_au` et `tourne_vers` leur réservent le passage. Un bus
ne s'arrête que là où il ne bouche rien (`_sans_boucher`, `_bout_de_file`, `_sortie_libre`, `_passage_pris`) ; `contourner` passe la voiture laissée
dans la voie ; bloqué 45 s hors de vue, il est remplacé. `impose` fixe leur nombre dans un essai.
`ouverture` (0 à 1) : portes avant et du milieu, ouvertes à l'arrêt, fermées avant le départ ; `LotsVrais.etat` la passe à `voiture_ville.gdshader`, qui fait
pivoter les vantaux (rôles .80 et .86) : ni objet ni appel de plus. Toute règle nouvelle se vérifie par les dix
minutes simulées de `tests/domaines/bus.gd`.

Pneus : sculptures, nervures et dimension du flanc viennent de `pneu.gdshader` ; `RouesVoiture.pneu` lui passe largeur, flanc et jante dans la couleur
des sommets. Un pneu sans cette couleur (roue lointaine) reste uni.

### Voitures de police
`UnitePolice` a un modèle visible (`MODELES`, `POSTES` selon l'état) et une conduite (`MECANIQUES`, même rang). Près du joueur :
`CarrosseriePolice` (vrai modèle, 17 appels de rendu, `animer`) ; au loin, la caisse simple. `LivreePolice` dessine bandes, lettres, rampe et
plaques ; `PreparationPolice` la calcule dans un fil quand le préchauffage a fini le modèle : d'ici là, l'unité reste en caisse simple.

### Ce qui se pose sur les carrosseries
`tests/domaines/pieces_posees.gd` mesure sur les 66 modèles, contre les triangles dessinés, kits, plaques, rétroviseurs, essuie-glaces, capot
ouvert, dessous, appuis du pont et des chandelles, bandes de police (`LIMITES` ; `DETAIL=1` affiche le tableau). Une nouvelle pièce posée y
ajoute son contrôle. `Carrosserie.points_de_levage()` : les quatre appuis sous les longerons ; `PontElevateur` y règle ses bras et tampons.

### Personnalisation (lot 10, `scripts/tuning/`)

- `Tuning.de(jeu)` : `cfg()`, `bilan()`, `capacites(zone)`, `offre(it, zone)`, `poser(it, zone)`, `deposer(emplacement)`,
  `controle_technique()`, `conformite(voiture)` ; une configuration par voiture du joueur (clé : `voiture_joueur().id`).
  Événement `tuning:change` ({cle}). Section de sauvegarde « tuning ». Un élément : `{k: "part", id}`, `{k: "paint", c, f, c2}`,
  `{k: "wrap", t, c}` ou `{k: "wheels", m, i, c}`.
- `ReglesTuning` (fonctions pures, js/58) : `bilan(modele, cfg)` → puissance, 0 à 100, fiabilité, bruit, infractions et `drv` pour
  `Voiture.regler_reglages` ; identique au web (références : `node godot/outils/tuning_web.js`).
- `RenduTuning.appliquer(carrosserie, cfg)` / `retirer(carrosserie)` : utilisable sur n'importe quelle `Carrosserie` (clients, occasions).
- `Carrosserie.regler_peintures(caisse, capot)`, `regler_hauteur(dy)`.
- `PanneauxTuning.accueil / menu / banc` ; `ApercuVoiture` : aperçu 3D d'une voiture dans un panneau.

### Ma voiture (lot 10, `scripts/ma_voiture/`)

- `MaVoiture.de(jeu)` : `etat()` (usure en % de la voiture actuelle, une fiche par voiture), `regler(champs)`, `ajouter_km(km)`,
  `appoint(quoi)`, `declarer(panne)` / `reparer(panne)`, coffre (`outil`, `conso`, `piece`, `ranger`, `prendre`, `acheter`).
  Événements `ma_voiture:panne` et `ma_voiture:reparee` ({id}). Section de sauvegarde « ma_voiture ». Pannes : `Voiture.PANNES`.
- Remise à neuf : `travailler(quoi)` (vrais gestes sur la voiture du joueur : `Atelier.ouvrir_a_moi`, ordre dont `noir.ext` vaut « moi »,
  test `Atelier.a_moi(ordre)` ; jamais enregistré ni payé ; `terminer`, `arreter_travail`) ou `devis_garage(zone)` puis `confier(zone)`.
- `ProcedureGuidee.lancer(ma, id, fin)` : gestes à faire dans l'ordre (`cables`, `roue`, `bidon`).

### Conformité (lot 10 → police)

`(jeu.get_node("Police") as Police).infractions.conformite = func(v: Voiture) -> Dictionary` renvoie
`{inf: [{txt, fix, g}], ct_jours}` (js/58 : MWTUNE.conformite ; `txt` constat, `fix` conseil, `g` gravité, `ct_jours` > 0 :
contrôle technique valable). Une patrouille qui voit la voiture de près la contrôle rarement ; l'amende n'existe que si le
joueur est arrêté. L'événement `police:avis` donne l'avis (`montant`, `points`, `motifs`…).

### Plateforme (lot 14, `scripts/plateforme/`)

- `Plateforme` : interface neutre vers la boutique (`debloquer`, `progresser`, `avancer`) ; sans boutique elle ne fait rien. La
  version Steam en héritera et sera choisie dans `Plateforme.choisir()`.
- `Plateforme.version_publique()` : vrai dans un export dont le préréglage a `custom_features="boutique"` ; le mode administrateur
  y est absent. Les exports actuels ne l'ont pas : le mode reste disponible.
- `Succes` (nœud `Succes` de Jeu) : `CATALOGUE` (identifiants définitifs, repris chez Steam), `debloquer(id)`, `progresser(id, v)`,
  `acquis(id)`, `liste()`. Ajouter un succès : une ligne au catalogue et sa condition dans `_evenement` ou `mesurer`.
- Fichiers à synchroniser en ligne : `user://sauvegarde.json`, `succes.json`, `constructeur.json`, `bureau_libre.json`. À ne pas synchroniser : `reglages.cfg`
  (propre à chaque ordinateur), `*.bak`, `*.tmp`, `*.v2` (partie d'avant une conversion, une par version), `*_precedente.json`.
- Écrire un fichier du joueur : `Sauvegarde.ecrire_fichier(chemin, texte)` (provisoire, échange, copie `.bak`) ; le lire :
  `Sauvegarde.lire_fichier(chemin)`.
- `MenuPrincipal` : ouvert au lancement (pas dans les tests ; `-- --sans-menu` pour l'éviter), jeu en pause dessous.
- Manette : `Reglages.nom_touche(action)` donne le bouton quand le joueur se sert de la manette ; `nom_clavier`, `nom_bouton`.
  Axe : `Reglages.axe(JOY_AXIS_…)`, jamais la manette 0 seule. A et B sont reliés aux fenêtres dans `appliquer_touches` (Godot ne le fait pas).
  Une touche du jeu qui ouvre une fenêtre teste `Interface.touches_libres()` : sinon B ferme et rouvre dans la même image.
  La croix ne ferme jamais une fenêtre (`Panneau._input`). Nouvel écran : l'ajouter à `tests/domaines/manette.gd`, `_test_parcours`.

### Démarrage

Environ 3 s jusqu'au menu dans la version exportée (4 s avant), écrit dans le journal : « prêt en … s ». L'image `demarrage.png` couvre
l'attente. La voiture du joueur se bâtit dans un autre fil pendant la ville (`Jeu._preparer_ma_voiture`). `Outils3D.fusionner` travaille par
tableaux entiers : ne pas y remettre de boucle par sommet. Les deux tiers du temps restant sont la lecture des scripts et la ville.

### Longue séance

`outils/longue_seance.sh` (7 min) : 30 jours de carrière et 40 trimestres de constructeur dans une seule ouverture du jeu ; relève chaque jour
objets, nœuds, mémoire, temps par image, compare la partie avant et après rechargement. À lancer avant une version publiée.

### Le premier quart d'heure

`outils/premier_quart.sh clavier|manette` joue une partie neuve de bout en bout (menu, embauche, premier client, vidange en suivant l'aide,
paie, première voiture) avec de vrais appuis, et garde une image par étape dans `captures/quart/` (non suivies). À relancer et à regarder
après tout changement de texte ou d'aide ; le journal signale les textes coupés, les boutons absents ou inatteignables, les attentes.
Bouton à choisir d'office dans une carte : quatrième valeur `true` ; il ne doit jamais engager d'argent. « (s) » s'accorde seul (`Interface.accorder`).

### Quitter le jeu

Toujours `Fermeture.quitter(get_tree())`, jamais `get_tree().quit()` (un test le vérifie) : Godot 4.7.2 peut ne plus se fermer si
des tâches de fond attendent leur tour, les nôtres ou la compilation des matériaux par le moteur (voir `noyau/fermeture.gd`).

Sans affichage (`--headless`, donc les tests), ne jamais créer de maillage, de matériau ni d'autre ressource de `RenderingServer` hors du
fil principal : le faux rendu de Godot 4.7.2 n'est pas protégé, deux créations en même temps perdent une ressource (« RID allocations …
leaked at exit »), prouvé par un projet minimal. En fond : les points et les calculs ; sur le fil principal : la ressource (`CorpsPersonnage`).

### Accroches par groupe (sans référence entre domaines)

- `dessins_carte` : `dessiner_carte(plan: PlanCarte)` est appelée à la fin de chaque dessin de la carte.
- `onglets_carnet` : `remplir_carnet(panneau: Panneau)` est appelée à l'ouverture du carnet (ajouter un onglet : `panneau.onglet(nom)`).
- `Compteur.limite` (km/h, 0 = cachée) : limitation affichée au compteur, écrite par la police.

### Sauvegarde

`user://sauvegarde.json`, format version 2 : `{"version", "partie", "sections": {"<domaine>": {...}}}`. Chaque domaine
déclare **sa** section dans son module (`Sauvegarde.enregistrer_section("carriere", _ecrire, _lire)`), écrit un
dictionnaire JSON simple (pas d'objets), et accepte `{}` au chargement (nouvelle partie ou ancienne sauvegarde). Une
section inconnue est conservée. Si un domaine change le format de sa section, il gère lui-même la compatibilité dans `lire`
(champ `"v"` dans sa section) ; si le format **global** change, on monte `Sauvegarde.VERSION` et on ajoute une
migration dans `MIGRATIONS` (lot « noyau » seulement), avec un test.

### Panneaux (`Panneau`, `scripts/noyau/panneau.gd`)

Toutes les fenêtres du jeu (comptoir, carrière, concession, stock, banque, carte…) se font avec `Panneau`, comme les
panneaux de la version web : titre, sous-titre, onglets, cartes (titre, lignes « libellé … valeur », boutons), texte
BBCode, boutons de pied. Souris, clavier (Tab, flèches, Entrée, Échap, Page préc./suiv.) et manette (A, B, LB/RB). La
base 1280 × 720 est mise à l'échelle : lisible de 1366 × 768 à la 4K (captures `carnet_voitures*.png`).

```gdscript
var p := Panneau.creer("Concession", "Occasions du jour")
var o := p.onglet("Voitures")
p.carte(o, "Rivancel Thalie IV", "2016 · 128 400 km", [["Prix", Partie.euros(7900)]], [["Acheter", func(): acheter("clio4")]])
p.bouton_pied("Fermer", p.fermer, true)
Interface.ouvrir(p)
```

Pendant qu'un panneau est ouvert, `Interface.bloque_le_jeu()` est vrai : la conduite, la marche et les interactions
s'arrêtent (la partie continue de tourner, sauf `p.pause_jeu = true`).

Moins de 30 ms par image, sinon le joueur sent un à-coup. Le contenu des cartes se bâtit au fil des images et celui d'un onglet caché
attend qu'on le montre :
- `carte(…, complement)` : ce qu'on ajoute soi-même dans la carte va dans `complement` ; `carte_prete` la remplit tout de suite (à éviter).
- `plus_tard(onglet, remplir)` : onglet long à calculer, rempli quand on le montre.
- `terminer(zone)` ou `boutons()` avant de chercher un bouton dans le contenu.
- `Panneau.immediat` (vrai sans affichage) : tout d'un coup, pour les tests ; `manette` compare les deux façons de bâtir.
- Mesure de chaque écran : `godot --headless --path . --audio-driver Dummy res://tests/ecrans.tscn` (`-- --dun-coup` : comme avant).

### Interactions à pied

`jeu.interactions.ajouter(Interactif.creer(nom, noeud, libelle, action, maintien))` : le joueur vise le point, voit
« E action » (ou la raison grisée qui l'empêche), appuie ou maintient E. Préfixer les noms par le domaine
(`"police:amende"`) ; `retirer_par_nom("police:")` les enlève d'un coup.

### Voitures (lot 1 : `scripts/voitures/`, `vehicule/carrosserie.gd`)

Les 66 modèles de la version web sont générés en code (portage de js/44, 44b, 44c) : loft de sections lissées pour la
coque et l'habitacle, vitres, visage (optiques, calandres, signatures de marque **sans logo**), feux, flancs, roues, freins,
dessous, habitacle et compartiment moteur simplifié. Une construction par modèle (≈ 250 ms), mise en cache : les voitures
suivantes du même modèle coûtent ≈ 1 ms.

| API | Rôle |
|---|---|
| `Voiture.modele_id` | modèle du catalogue (vide : l'ancienne compacte) ; la physique vient de `Catalogues.fiche_physique(id)` |
| `Carrosserie.construire_modele(id, couleur)` | instancie le modèle (le contrat `suspendu`, `roues`, `jantes`, `voie`, `rayon_roue`, `oeil_conducteur`, `animer`, `regler_capot`, `points` est inchangé) |
| `Carrosserie.ancre(nom)` / `.ancres` | points d'ancrage aux noms de `MWCARS.anchor` (hubFL…hubRR, oilPlug, oilFilter, oilCap, dipstick, bay, hoodPivot, cabin, battery, coolant, washer, brakeFluid, radiator, alternator, airbox, exhaust, fuelCap, headL, tailL, wiperD, under, cata, lambda, pump…), repère de la carrosserie (origine au milieu des essieux) |
| `FabriqueVoitures.modele(id)` | maillages et repères du modèle (cache) : caisse, capot, intérieur, baie, dessous, roues, niveau lointain, `chassis.pieces` (pièces amovibles de js/44c) |
| `ChassisVoiture.piece(ch, id, i, usee)` | géométrie d'une pièce amovible du dessous (amortisseur, rotule, roulement, cardan, catalyseur, FAP, sonde lambda, pompe), neuve ou usée, centrée sur son pivot |

Niveaux de détail : complet jusqu'à 38 m (habitacle 14 m, dessous et baie 12-14 m, freins 25 m), puis un maillage lointain
(coque et habitacle allégés, vitres) et des roues simplifiées.

## Brancher un domaine : `modules/<domaine>.gd`

```gdscript
extends ModuleDomaine
## Module « carriere » : emplois, promotions, paie (js/42).

func brancher() -> void:
	priorite = 50                       # facultatif : le monde (10) avant les métiers (50) avant l'interface (90)
	var c := Carriere.new()             # classe de scripts/carriere/
	jeu.add_child(c)
	Sauvegarde.enregistrer_section("carriere", c.ecrire, c.lire)
	Partie.evenement.connect(c.sur_evenement)
```

`Jeu` découvre seul les fichiers de `modules/` (aussi dans un jeu exporté) : **aucun domaine ne modifie `jeu.gd`**.
Exemple réel : `modules/carnet.gd`.

## Ce que chaque domaine a le droit de toucher

| Fichiers | Qui |
|---|---|
| `scripts/<domaine>/`, `modules/<domaine>.gd`, `tests/domaines/<domaine>.gd`, `tests/plans/<domaine>.gd`, `ressources/<domaine>/`, captures `captures/<domaine>_*.png` | le lot du domaine, librement |
| `scripts/noyau/`, `scripts/jeu.gd`, `project.godot`, `tests/cadre/`, `outils/`, `.github/workflows/` | lot « noyau » (architecte) ; les autres demandent un ajout précis au coordinateur |
| `donnees/*.json` | seulement en relançant `node godot/outils/extraire_donnees.js` (on peut y ajouter un catalogue : modifier le script) |
| dossiers déjà existants (`vehicule/`, `monde/`, `joueur/`, `atelier/`, `son/`, `ui/`) | le lot qui en hérite dans PLAN.md (conduite, monde, joueur, atelier…) |
| ARCHITECTURE.md | chaque lot complète la table des événements et la liste des API qu'il expose |

Modules branchés aujourd'hui : `carnet` (Tab), `atelier` (priorité 50 : crée l'`Atelier` et renseigne `jeu.atelier`).
Actions par domaine : conduite `rapport_plus` / `rapport_moins` (Maj / Ctrl, RB / LB) ; atelier `travail_auto` (J),
`guide` (H, ouvre GuideAtelier à pied ; au volant H est le klaxon).
Autres actions : `carte` (M, touche logique, contexte « jeu »), `carriere` (C, à pied ; au volant C change de vue).
Réglage `Reglages.ambiance` (0,8 par défaut) → `jeu.ambiance.niveau`. Horloge : `Partie.arreter_horloge(qui)` /
`reprendre_horloge(qui)`. Toute fenêtre (`Panneau.arrete_horloge`, vrai par défaut) arrête l'heure, comme le web ; le moteur tourne. Jamais à deux.
Fiche d'objectifs du HUD : sous la mini-carte (`Hud.HAUT_FICHE`).
Chaque action déclare son contexte dans `Reglages.CONTEXTES` (« volant », « pieton », « panneau », sinon partout) :
deux actions de contextes disjoints peuvent partager une touche ; `Reglages.conflits(action)` liste les vrais conflits
(affichés dans le menu des touches), `Reglages.active_en(action, ctx)` dit si une action sert dans un contexte. Le carnet a un onglet « Atelier » qui ouvre
`PanneauxAtelier.carnet`.

Une nouvelle **action de commande** (touche) s'ajoute dans `Reglages.ACTIONS` : c'est un ajout d'une ligne au noyau,
à demander dans le rapport du lot.

## Variables statiques

Une partie peut être recommencée sans relancer le moteur : aucun nœud ni `Callable` de la partie ne doit rester dans une
variable statique. Les caches statiques gardent des ressources (`ArrayMesh`, `PackedScene`, textures) ou des valeurs ;
un registre de nœuds se vide dans `_exit_tree` (`Garage.par_zone`, `Carte.instance`, `AccesMonde`, `Qcm.courant`).
Le test noyau « Recommencer la partie 5 fois » le vérifie : y ajouter tout nouveau registre statique.

## Tests et captures

- **Ajouter un test** : créer ou compléter `tests/domaines/<domaine>.gd` (`extends SuiteTests`, fonction `tests()` qui
  renvoie `[["Nom", _test_x]]`, chaque test renvoie `[ok, "message avec les valeurs mesurées"]`). Le lanceur le trouve seul.
  Outils : `jeu`, `_images(n)`, `_appuyer(action)`, `_maintenir(action, s)`, `_viser(noeud)`, `_geste(noeud, nom, maintien)`,
  `_conduire(voiture, points)`, `_evenement_action(action)`. Chaque test reçoit une partie neuve.
- **Tout lancer** : `GODOT=/chemin/vers/godot godot/outils/tests.sh` (fiche physique + tous les domaines, trois moteurs
  en parallèle). Quelques domaines : `tests.sh atelier carriere` ; un seul test : `… res://tests/lancer.tscn -- atelier:2`.
  Un plantage du moteur, même à la fermeture, fait échouer le domaine.
  Un test qui limite un temps de calcul à quelques millisecondes se marque `MESURE` (`["Nom", _test_x, MESURE]`) : il passe
  seul, après les autres, car en parallèle il serait faussé. Même marque pour un test qui lance lui-même plusieurs moteurs.
- **Variables statiques** : jamais de `Callable` ni de nœud gardés après la partie (les vider dans `_exit_tree`).
- **Sons calculés en direct** : toujours `FluxGenere.obtenir(freq, duree)`, jamais `AudioStreamGenerator.new()` (sinon le fil audio peut
  boucler sans fin et le jeu ne se ferme plus : défaut de Godot, expliqué dans `scripts/son/flux_genere.gd`).
- **Démarrage** : `scripts/ui/demarrage.gd` et les autoloads sont lus avant la première image. Ils ne nomment jamais une classe du jeu
  (`Jeu`, `Atelier`…) : une seule suffit pour que Godot lise les 280 scripts avant d'afficher quoi que ce soit (essai `demarrage`).
  « Nouvelle partie » passe par le même écran (`EcranDemarrage.par_dessus`). « Charger la partie » non : relire une sauvegarde sur place prend
  quelques dizaines de millisecondes. La lecture se fait dans un `Thread` à nous, jamais par `ResourceLoader.load_threaded_request` : Godot
  4.7.2 y perd des objets et échoue si l'on quitte pendant ce temps. Aucune étape ne doit dépasser une demi-seconde : la couper par `etape`.
  Une étape longue de `Jeu._ready` ou `Ville._ready` se coupe par `if etape.is_valid(): await etape.call(…)` ; sans écran, tout se
  bâtit d'un trait, comme dans les tests.
- **`GardeAudio`** (autoload) : prend et rend le verrou du son à chaque image. Ne pas le retirer : sans lui, Godot 4.7.2 peut libérer
  les réglages d'une lecture pendant que le fil du son les lit (plantage « signal 11 », prouvé le 23 décembre 2026).
- **Ajouter une capture** : `tests/plans/<domaine>.gd` (`extends PlansCaptures`, `plans()` → `{"nom": [minute, _plan_x]}`),
  puis `godot/outils/captures.sh nom` (Xvfb ; `RESOLUTION=3840x2160`, `RENDU=gl_compatibility`, `CLAVIER=qwerty` au besoin).
- Le workflow GitHub `prototype-godot.yml` lance **tous** les tests avant d'exporter : un test rouge bloque les exports.

## Fusion

- Branche d'intégration `godot` (créée depuis `prototype-godot`). Chaque spécialiste travaille sur `godot-<domaine>`,
  partie de `godot` à jour, et fusionne `godot` dans sa branche avant de rendre son lot.
- Le coordinateur fusionne `godot-<domaine>` dans `godot` quand : tous les tests passent (`tests.sh`), les captures du lot
  sont à jour, ARCHITECTURE.md est complété (événements, API), aucun fichier hors du périmètre n'est modifié (sinon, le
  rapport dit pourquoi).
- Conflits : les fichiers partagés sont rares par construction (modules découverts, sections de sauvegarde, tests
  découverts). Un conflit dans `scripts/noyau/` se règle par le lot « noyau ».
- La version web sur `main` reste en ligne et inchangée pendant le portage.
