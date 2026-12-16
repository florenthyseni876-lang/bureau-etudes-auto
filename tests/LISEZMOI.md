# Tests automatiques

Une seule commande lance tous les tests :

```bash
node tests/lancer.js            # suite rapide (par défaut)
node tests/lancer.js rapide     # idem
node tests/lancer.js complet    # suite complète
```

Le lanceur démarre lui-même un serveur local sur `127.0.0.1` (port libre entre 8900 et 8999),
ouvre Chromium, exécute les scénarios un par un et affiche un rapport en français :
une ligne par scénario (« OK » ou « ÉCHEC : raison »), puis le total. Le rapport est aussi écrit
dans `tests/dernier-rapport.txt` (fichier ignoré par git). Le code de sortie vaut 1 s'il y a au moins un échec.

Prérequis : Node.js, le paquet `playwright` et un Chromium installé pour Playwright
(`npx playwright install chromium`). Aucune autre installation n'est nécessaire.

## Les deux suites

| Suite | Contenu | Durée indicative |
|---|---|---|
| `rapide` | tous les scénarios, sauf la carrière longue | environ 40 minutes |
| `complet` | tous les scénarios ; l'atelier monte la voiture entière | plusieurs minutes |

## Les scénarios

Chaque scénario est un fichier de `tests/scenarios/`, lancé dans un navigateur neuf
(pas de sauvegarde partagée entre deux scénarios).

| Fichier | Ce qu'il vérifie |
|---|---|
| `01-accueil.js` | La page d'accueil s'affiche sans erreur. |
| `02-mode-libre.js` | Les 6 onglets du mode libre s'affichent ; aucun texte « NaN », « undefined » ou « Infinity » ; les vues du moteur et le banc à inertie fonctionnent. |
| `03-voitures-moteurs.js` | Les 6 voitures de base et tous les moteurs tout prêts donnent des valeurs finies. |
| `04-essais.js` | L'essai 400 m et l'essai d'endurance de 150 000 km vont au bout et rendent un bilan. |
| `05-carriere.js` | Fonder l'entreprise, concevoir une voiture en 7 étapes, la lancer ; le journal de presse s'ouvre puis se ferme. |
| `06-carriere-longue.js` | 40 ans simulés (160 trimestres) sans aucune valeur non finie. **Ignoré en mode rapide.** |
| `07-atelier.js` | Enregistrer un moteur, prendre la place de l'ingénieur, saisir une pièce avec la touche E, la poser. En mode complet, le montage entier est terminé. |
| `08-telephone.js` | iPhone 13 : interface pivotée en paysage, défilement au doigt, aucun débordement horizontal. |
| `46-meca-lissage.js` | Carrosseries lissées (js/44b) : assez de tranches, angle moyen faible entre normales voisines, aucune pièce (feux, vitres, roues…) enfoncée dans la tôle. |
| `52-meca-studio.js` | Carrosseries : « studio photo » de chaque modèle (profil, 3/4 avant, 3/4 arrière dans `BEA_CAPTURES`, filtre `STUDIO`) ; deux modèles n'ont jamais la même silhouette de profil. |

Les scénarios `46-meca-zoom*.js` couvrent le mode atelier (js/46z : caméra qui tourne autour de la zone, js/46m : menu d'actions au clic), avec de vrais clics de souris sur la page et des aides communes dans `tests/outils-atelier.js`. `46-meca-zoom.js` : entrée avec E, rotation au clic droit glissé, molette, Z Q S D et boutons de zone, vérification par raycast que rien ne cache le cadrage et que les pastilles ne se chevauchent pas, puis une vidange COMPLÈTE à la souris (pont, bac, bouchon, filtre, capot, entonnoir, remplissage, jauge). `46-meca-zoom-plaquettes.js` : écrous desserrés et retirés « tous » en série, roues et étriers démontés, puis le réglage « vue rapprochée désactivée » (E fait le geste direct). `46-meca-zoom-plaquettes-fin.js` : reprend après démontage (avance rapide) et termine les plaquettes, le remontage et le serrage en étoile à la souris. Les captures vont dans `BEA_CAPTURES` (sinon le dossier temporaire) ; `BEA_TRACE=1` affiche la durée de chaque geste.

Le scénario `41-meca-deux-joueurs.js` ouvre **deux pages** du même navigateur, reliées par BroadcastChannel (le serveur de rencontre PeerJS n'est pas
joignable pendant les tests ; la bibliothèque est remplacée par un faux fichier). Il y vérifie le menu, la connexion par code, la vue de l'autre qui bouge,
les clients à deux, les gestes à deux sur une même voiture, le refus d'une même pièce en même temps, l'argent commun, le sommeil à deux, les messages et
la déconnexion. Les captures vont dans le dossier donné par la variable d'environnement `BEA_CAPTURES` (sinon le dossier temporaire du système, jamais le dépôt).

Le scénario `42-meca-societe.js` couvre la société d'un garage acheté (joueur seul) : prêt de la société, factures et pièces sur le compte du garage, charges, salaire et dividendes taxés, bilan annuel, ancienne sauvegarde, revente. Le scénario 41 y ajoute les deux salaires distincts, l'achat à deux avec apports, la facture de l'invité dans le compte commun, et les propositions de salaire et de dividendes acceptées ou refusées.

Le scénario `43-meca-tuning.js` couvre le tuning (js/58) : les deux ateliers de préparation sur la carte et la mini-carte, l'achat et la pose d'une pièce sur sa voiture (argent, temps, niveau requis, prérequis), l'effet mesuré sur l'accélération et la vitesse maxi, le son, le banc de puissance (ch et Nm avant/après), l'aperçu 3D (jantes, aileron, peinture, kits) sur huit voitures sans faces qui se chevauchent, la fiabilité, les pannes et leur réparation, le contrôle technique et la police, le garage racheté puis équipé, un client de tuning de bout en bout (embauche, commande, étapes, facture, note, expérience, peinture en cabine, client oublié) et la voiture modifiée vue par l'autre joueur. Les captures vont dans `BEA_CAPTURES` (sinon le dossier temporaire).

Le scénario `54-meca-gestion.js` couvre le suivi de gestion (js/65) : Garage du Coin repris en patron, deux voitures rendues par le joueur, trois salariés (un mécanicien solide, un mécanicien lent qui se trompe, une réceptionniste), plusieurs jours simulés minute par minute ; registre complet et exact (sommes recoupées avec le compte du garage, charges par catégorie, paie de la semaine), erreurs relevées, retour sous garantie imputé au fautif, rentabilité (le mécanicien fautif est moins rentable, salaire au prorata, estimation expliquée de la réceptionniste), écrans (tableau de bord, filtres, tri, recherche, fiche de voiture, fiche de salarié), accès depuis l'ordinateur du bureau et le compte du garage, sauvegarde et rechargement, partie ancienne sans suivi. `54-meca-gestion-telephone.js` vérifie les mêmes écrans sur iPhone 13 (dans l'écran, sans débordement). Le scénario 41 vérifie qu'une voiture rendue par l'invité est inscrite chez l'hôte et que l'invité voit le même registre. Captures `gestion-*.png` dans `BEA_CAPTURES`.

Le scénario `55-meca-patron.js` couvre les réglages du patron (js/66) : agrandissements de la réserve (prix, capacité, rayonnages 3D), réapprovisionnement automatique du soir (quantités, paiement par le compte, livraison du lendemain, plafond de budget), bornes des prix, facture et note selon les prix, affluence mesurée (prix bas, normaux, hauts), travaux acceptés respectés chez le joueur et chez l'équipe, affluence d'un garage spécialisé, et la rentabilité sur 30 jours simulés d'un mécanicien moyen (au moins 1,5 fois son salaire chargé) et d'un bon. Le hasard y est fixé (graine) pour des résultats reproductibles. Captures `patron-*.png`.

Le scénario `56-meca-cumul.js` couvre le cumul d'un emploi et d'un garage à soi (js/42, js/66) : vieille sauvegarde de patron migrée, patron du Garage du Coin embauché chez Brivio pendant que son mécanicien fait tourner le garage (30 jours simulés : paie personnelle et bénéfice du garage qui s'additionnent, loyer payé par le compte, « ce que le garage rapporte sans vous »), réputation, objectifs, récapitulatifs de la semaine, contrat de flotte réglé, formation d'un employé, panneaux (carrière avec les deux statuts, comptoir du propriétaire, « Mon garage », tableau de bord), démission sans perte du garage, retour au travail dans son garage, revente sans perte du poste, garage acheté avec un emploi ailleurs. Hasard fixé. Captures `cumul-*.png`.

Le scénario `50-meca-depannage.js` couvre le dépannage (js/63 et js/63b) : E au capot de sa voiture garée en pleine rue (menu, capot qui s'ouvre, jauge d'huile en quatre gestes, appoint d'huile et de liquide de refroidissement pris dans le coffre, refus sans bouteille), le coffre et l'achat d'équipement, la vidange avec cric et chandelles (refusée sans cric), l'usure au kilomètre, la panne de sa voiture et sa remise en route (appoint, dépanneuse), un automobiliste en panne (apparition, dialogue, diagnostic par l'oreille et sous le capot), la batterie à plat réparée aux câbles dans le bon ordre (mauvais ordre refusé), le pneu crevé changé (roue de secours et cric), la panne sèche (bidon), une batterie morte remplacée avec les vrais gestes de js/46 sur la zone « route » puis payée, le remorquage jusqu'au garage (le client arrive au garage), la dépanneuse, le refus, la récompense, le niveau du joueur (jamais de panne au-dessus de sa compétence) et la sérialisation de l'état. Les captures vont dans `BEA_CAPTURES` (sinon le dossier temporaire).

Le scénario `51-meca-police.js` couvre la police (js/62, 62n, 62v, 62i) : limitations et barème ; patrouilles qui roulent en ville et sur l'autoroute, commissariat avec voitures garées, radars ; densité maximale (en roulant, au plus une voiture de police à moins de 150 m en moyenne en ville, presque aucune à la campagne) ; graphe routier (itinéraire du centre vers une nationale, prédiction de trajectoire, axes de fuite hors des carrefours) ; contrôle simple (policier à la portière, dialogue, amende) ; puis une SÉQUENCE DE POURSUITE : excès de vitesse sans patrouille en vue → une patrouille surgit derrière (« REPÉRÉ », étoiles), refus d'obtempérer, renforts et rôles (suiveur, intercepteur, flanc), sirène, rétroviseur, niveau 3 et barrage, arrêt entouré de plusieurs voitures, amende lourde et frais de procédure, sans fourrière ; contrôle de conformité (vitres noires : aucun contrôle tiré au hasard, une patrouille qui croise la voiture la contrôle, motif affiché, policier à la portière, avis avec ce qu'il faut corriger, voiture ni immobilisée ni déplacée, pas de recontrôle immédiat) ; enfin la perte de vue (zone de recherche sur la carte, avis par courrier), une voiture de police percutée par le joueur (poussée selon les masses, choc verbalisé) et les appels de dessin. Captures `police-*.png` dans `BEA_CAPTURES` (sinon le dossier temporaire).

Le scénario `50-meca-regions.js` couvre les régions (js/45r…) : régions, lieux, biens à vendre et limitations de vitesse présents ; démarrage sans rien construire ; carte unique (zoom à la molette et au bouton +, déplacement en glissant, cadrages du monde et de chaque région) et mini-carte ; guidage entre régions ; téléportation de l'administrateur ; autoroute A2 puis A1 (avec péage) parcourues en voiture par un pilote automatique qui presse les touches ; aucune tranche de préparation de plus de 60 ms ni image dépassant de 100 ms les images normales ; voitures à 130, 80 et 50 km/h selon la route, circulation spontanée sur les voies, piétons des Pins ; appels de dessin sous 300 dans chaque région. Il affiche aussi le temps de démarrage et la mémoire. Les scénarios `40-meca-routes-libres` et `44-meca-textures` construisent d'abord toutes les régions (`MWR.buildAll()`) : rien sur leurs chaussées, pas de faces confondues.

Le scénario `52-meca-monde.js` mesure d'abord le démarrage du mode (depuis le clic : premier rendu jouable en moins de 3 s, aucune tâche longue de 100 ms ou plus pendant le chargement progressif), puis vérifie le monde (js/45r…, 53) après avoir construit toutes les régions : sens de circulation de chaque voie (à droite, giratoires dans le sens anti-horaire, entrées de giratoire vers la droite, raccords sans trou ; en ville, une voiture par rue et par sens), aucun mur invisible (chaque collider de la ville et des régions est comparé à la géométrie visible au-dessus du sol, faces verticales comprises : il doit être couvert et ne pas déborder), aucune voie touchée par un collider, aucun relief, rocher, arbre ou bâtiment sur les chaussées, sorties de ville par la RN1 et la RN5 en voiture, glissière de l'A2 qui arrête la voiture, clôture du bord du monde, appels de dessin sous 300 aux entrées de ville, sur l'autoroute, dans la campagne et dans chaque région (qualités basse et haute). Les outils d'analyse sont dans `tests/outils-monde.js` ; les captures (préfixe `monde-`) vont dans `BEA_CAPTURES`.

Le scénario `52-meca-rendu-moderne.js` couvre le rendu moderne (js/45p) : rien de plus en qualité basse ; en moyenne, reflets du ciel, peinture et vitres physiques, vitres du décor qui reflètent le ciel ; en haute, post-traitement (occlusion, bloom, FXAA), chaque effet coupé puis remis sans erreur, quelques passes seulement de plus que sans post-traitement ; carte de reflets qui suit le jour, le coucher et la nuit ; retour en basse propre. Captures `rendu-*.png` dans `BEA_CAPTURES`.

Les scénarios de conduite : `47-meca-physique` (freinage, braquage, rebond, collision exacte), `48-meca-conduite` (masse, puissance, transmission, tuning,
roulis), `50-meca-aides` (aides à la conduite, accélérer en virage de série et préparé), `52-meca-performances` (0 à 100 et vitesse maxi de cinq voitures
comparés aux chiffres constructeur, boîte, compteurs, son, champ de vision, lignes de vitesse, vues de la touche C, accélérer en braquant après préparation,
au clavier) et `52-meca-chocs` (le joueur pousse une citadine arrêtée de la circulation qui glisse puis repart, tape un utilitaire lourd, rotation d'un
choc décentré, choc fort qui arrête le conducteur). `52-meca-virage-tactile` (sur téléphone : 206 de série, Golf 7 et propulsion pied au plancher
et volant à fond depuis 0, 20 et 50 km/h, rayon de braquage au pas, puis en jeu depuis l'arrêt au tactile avec deux doigts — joystick et pédale —,
au clavier et à la manette). Les captures vont dans `BEA_CAPTURES`.

Le scénario `54-meca-ambiance.js` couvre l'ambiance sonore (js/40x, MWAMB) : démarrage après un geste du joueur, ambiance dominante juste en ville, aux Pins, à la campagne, sur l'autoroute, au port, dans un atelier, dans le hall d'une concession, au studio et devant le commissariat ; la nuit (grillons, ville plus calme, trafic réduit) ; fondus (poids continus le long d'un trajet, couche qui décroît progressivement) ; étouffement au volant et ambiance couverte par la vitesse ; curseurs « Volume général » et « Ambiance » du menu, mémorisés, son coupé à zéro et onglet caché ; nombre de nœuds et d'événements bornés, coût de calcul ; enfin il rend hors ligne un extrait .wav de chaque ambiance dans `BEA_CAPTURES/ambiances` (sinon le dossier temporaire).

Un scénario échoue dès qu'une erreur JavaScript (`pageerror`) ou une erreur de console apparaît,
même si ses étapes ont réussi.

## Ajouter un scénario

Créer `tests/scenarios/NN-nom.js` qui exporte une fonction `async (page, env)`. Elle lève une erreur
(message en français) en cas d'échec, et peut renvoyer une chaîne, affichée après « OK ».
Propriétés facultatives :

- `titre` : le libellé du rapport ;
- `appareil` : `'bureau'` (défaut) ou un nom de `devices` de Playwright, par exemple `'iPhone 13'` ;
- `lourd: true` : scénario ignoré en mode rapide.

Les aides communes (attendre un élément, vérifier les textes, le débordement, démarrer une carrière…)
sont dans `tests/outils.js`.
