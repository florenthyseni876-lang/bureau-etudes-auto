# Parité avec la version web — mode « Carrière de mécanicien »

Audit du 23 décembre 2026, repris le 26 décembre pour l'atelier et la carrière (déclencheurs, voir plus bas). Référence : `js/40` à `js/66` et les scénarios `tests/scenarios/10` à `56` (branche `main`, c71bbb4).
Le Bureau d'études (`js/00` à `js/31`) a son propre audit, en fin de fichier.

## Méthode

1. Tous les textes que le web montre au joueur (environ 4 000) sont extraits de `js/40-66` et cherchés dans le code et les données Godot.
   Environ 550 n'ont pas d'équivalent proche : chacun a été lu, et classé « formulation différente », « écart voulu » ou « manque ».
2. Même recherche pour les libellés courts : boutons, points à viser, touches, titres de fenêtres.
3. Les vérifications des scénarios web ont été lues une à une et rapprochées des tests Godot.
4. Les doutes ont été levés en lisant le code Godot ; le premier client, le diagnostic, l'établi et les concessions, en les jouant (sonde).

5. Reprise du 26 décembre : la comparaison des textes ne voit pas une règle écrite mais jamais déclenchée (l'étagère de l'employeur). Tous les
   déclencheurs du web (`MW.on('minute' | 'hour' | 'day' | 'jobDone' | 'jobNew' | 'slept'…)`) de `41` à `43`, `46` à `52`, `55`, `57` à `60`, `65` et `66` ont
   été lus face à leur équivalent, et les fonctions, crochets et signaux de Godot jamais appelés recherchés.

**Limites.** « Fait » veut dire : le code existe et un test Godot (cité) le couvre, ou je l'ai lu dans le code quand la colonne Test dit
« code lu ». Les rendus (carrosseries, décors) n'ont pas été recomparés image par image. Un manque sans texte ni test web a pu m'échapper.

États : **fait** · **partiel** · **absent** · **écart voulu** (choix du portage, à confirmer par le coordinateur s'il est noté « ? »).

## Manques, du plus gênant au moins gênant

### A. Gênent vraiment le joueur

Plus rien (A1 à A5 corrigés).

### B. Se remarquent

| # | Manque | Web | Aujourd'hui dans Godot | Domaine |
|---|---|---|---|---|
Plus rien.

### C. Mineurs

Plus rien.

### Corrigés depuis l'audit

| # | Manque | Correction | Test |
|---|---|---|---|
| D1 | Pièces courantes de l'employeur remises au niveau chaque jour (`59` l. 124 et 189) : règle portée, jamais déclenchée | `atelier.gd` écoute `Partie.nouveau_jour` | atelier : chaque nouveau jour |
| D2 | Une nuit ou un long travail joue toutes ses heures (`40` l. 429 à 433) : jauge de la voisine et demandes au noir (`43` onHour), annonces d'occasion (`48` l. 149) ; une seule comptait | `Partie.heures_passees`, `noir.gd`, `atelier.gd` | carriere : heures sautées |
| D3 | À la fermeture, les clients de la file laissent leurs clés (`41` l. 758) | `atelier.gd` | atelier : file d'attente à la fermeture |
| D4 | Argent de départ : 300 € (`40` l. 368) ; 150 € venait du prototype | `partie.gd` | noyau : sauvegarde |
| D5 | Dividendes : brut et net annoncés (`57` l. 121) | `panneaux_carriere.gd` | code lu |
| B7 | Inspecter et observer en visant la pièce | `noms_pieces.gd` : pièces du moteur, du dessous et des roues nommées, expliquées, inspectées en les visant (atelier) | outillage : nommées, expliquées, inspectées |
| C8 | Portière passager pour le filtre d'habitacle | `portiere_passager.gd` (atelier) | outillage : portière passager |
| C9 | Entonnoir à poser et à retirer | geste de la vidange (atelier) | atelier : vidange par les gestes |
| B1 | Concessions : vendeur, voitures à viser ; les neuves exposées étaient une carrosserie générique | `scripts/carriere/vitrines.gd` : vrais modèles du web avec leur prix, vendeur qui salue, neuves et occasions à viser | concessions |
| B2 | Guidage vers une concession depuis la carte | clic sur n'importe quel lieu (le web : les concessions seulement) et bouton « Concessions… » | concessions : carte |
| B3 | Voiture préparée visible par l'ami | message « voiture » du réseau | reseau : voir marcher et conduire |
| B8 | Enregistrement automatique toutes les 30 s | intégré avec prototype-godot | enregistrement |
| C2 | Du stock du garage au coffre | onglet « Réserve du garage », seulement là où l'on travaille ou chez soi | ma_voiture : réserve |
| C3 | Tuning : commander, repérer, points à viser | menu, carnet, `poste:…` | tuning_clients : commander, viser |
| A1 | Panne à diagnostiquer : aide | `scripts/atelier/pannes/fiche_panne.gd` : ce que dit le client, indices relevés, moyens de chercher par endroit ; « Rendre la voiture » seulement après la cause ; puis étapes, dégâts en chaîne compris | pannes : fiche de diagnostic |
| A2 | Réparer une panne trouvée avec les gestes réels | la cause et ses dégâts en chaîne branchent leurs gestes dès l'inspection ; vidange de l'huile seule ou du filtre seul | gestes : les 59 pannes ; reseau_atelier : l'invité |
| A3 | Plusieurs voitures à la fois dans la même famille de gestes | chaque voiture a les siens ; l'étagère compte les pièces par voiture, un bac de vidange chacune | gestes : deux voitures à la fois |
| A4 | Objectif du premier client qui suit l'avancement | `scripts/carriere/premier_client.gd` : attendre, accueillir, commander, prendre, monter sur le pont, réparer, refermer, rendre | carriere : premier client |
| A5 | Travail automatique continu | `scripts/atelier/travail_continu.gd` : gestes un par un, voiture après voiture, clients suivants, livraisons attendues ; J arrête | atelier : travail automatique continu, d'une voiture |
| C10 | Site de commande : vider le panier, +5, filtres « courantes » et « rares » | onglets « Pièces courantes » et « Pièces rares », +5, « Vider le panier » ; le catalogue garde sa place | atelier : site de commande |
| B4 | Mains et outil visibles à la première personne | servante et `mains_outil.gd` : outil et douille du geste dans les mains (atelier) | outillage : clavier, mains |
| B5 | Guide : pas à pas de chaque travail, diagnostic, astuces | `guide_travaux.gd` : 51 pas à pas tirés des vrais gestes, onglets « Diagnostic » et « Métier » | guide : 249 gestes comparés à ceux du mécanicien |
| B6 | À deux : acheter un garage ensemble, parts, salaires et dividendes acceptés par l'autre | `associes.gd` : apports, parts, salaires, dividendes, revente (Architecte) | reseau_associes |
| C1 | Se baisser (touche X) pour regarder sous la voiture | touche X ou bouton X (monde) | monde : se baisser |
| C6 | Agrandissements de la réserve visibles dans le garage | `reserves_garages.gd` : rayonnages selon l'agrandissement (monde) | monde : réserve agrandie |
| C11 | Choix « voir l'étape suivante » : premiers travaux, toujours, jamais ; choix du mode classique (menus) | réglages « Atelier » du menu : étape suivante, gestes détaillés, outils pris soi-même (atelier) | outillage : réglages, étape suivante |
| C4 | L'automobiliste en panne fait signe | posture « salue » | depannage : batterie à plat |
| C5 | Recherche dans le suivi de gestion | client, plaque, modèle, travail ou personne ; la liste suit la frappe | carriere : suivi de gestion |
| C7 | Portraits sur les CV, les rendez-vous et l'équipe | `scripts/carriere/portrait.gd` : la même personne que celle qui vient à l'entretien | carriere : employés en jeu |
| C12 | Mode administrateur : « Outils » et gestes | bouton « Outils » (établi), « Gestes réels » ou « Tout par les boutons » ; « Finir le travail » prend les pièces et garde l'expérience entière | carriere : administrateur |

## Écarts voulus

| Fonction du web | Choix dans Godot |
|---|---|
| Outils et douilles dans un inventaire de 12 cases, touches 1 à 0, R, V, X ; à prendre à la servante (`41`, `46`, `21-meca-guide`) | Outils à prendre à la servante, d'une seule pression pour tout le travail ; le geste choisit ensuite l'outil et la douille, montrés dans les mains. Un réglage les garde toujours sur soi |
| Clients en file dès la première voiture (`41`) ; facture à arrondir dès la première (`49`) | Tant que la toute première voiture n'est pas rendue, personne n'attend à l'accueil et la facture reste simple |
| Établi : jeter une pièce neuve d'un clic (`41`) | Une question avant : « Jeter » ou « Garder » ; rien pour les pièces usagées |
| Garages des régions : 40 places de réserve, pleines dès l'achat (`59`) ; la file d'attente suit le joueur qui change de garage (`41`) | Même réserve que l'Atelier de la Rue Basse (70 places) ; ceux qui patientaient à l'ancien accueil ne suivent pas |
| Fonder sa marque sans saisir de nom (`42`) ; voiture proposée au départ sans filtre à particules, donc invendable en 2026, et dit à la dernière étape seulement (`22`) ; actualité « Les pionniers » de 1900 lue en 2026 (`21`) ; le terrain reste « à vendre » une fois la marque installée | Un nom est demandé ; la voiture de départ respecte les normes de l'année, une norme oubliée se lit à l'étape où elle se corrige ; époque la plus proche ; panneau, porte et carte au nom de la marque |
| Le fondateur ne touche rien : 0 € en ville, même avec une marque riche (`42`) | Accepté par le joueur : sa marque lui verse 4 000 € par semaine de ville, et à la clôture de chaque année 1 % du bénéfice (150 000 € au plus) moins 30 % ; rien pour une année de perte. Il garde ses garages ou un autre emploi en plus. Rien n'est versé si la marque n'avait plus de quoi payer un trimestre d'usine : la paie ne cause jamais de faillite. Partie de constructeur à part : rien |
| Une marque gagne des dizaines de milliards, même avec une voiture laissée seule (`21`) | Accepté par le joueur, pour la marque de la carrière seulement : les concurrents réagissent au-delà de 0,4 % du marché mondial, les modèles vieillissent deux fois plus vite après deux ans, et après trois ans l'usine petite ou moyenne coûte 2,5 fois plus, avec 5 % de frais sur les ventes. Une marque déjà fondée reçoit ces effets peu à peu, sur trois ans. Le mode Constructeur à part garde les règles du web |
| Le terrain industriel reste nu jusqu'à la fondation (`42`, `45b`) | Accepté par le joueur : on peut le réserver pour 5 000 €, comptés dans les 48 000 € et rendus en entier si l'on renonce. Panneau au nom de la marque, fondations à 50 % de l'apport, charpente à 75 % ; une étape atteinte reste acquise. L'invité voit le chantier de l'hôte |
| Le temps de la marque avance d'un trimestre ou d'un an (`22`) | Accepté par le joueur : en plus, « Prochain événement » passe les trimestres un par un (20 au plus) et s'arrête en disant pourquoi : décision ou course, ventes 15 % sous leur meilleur niveau depuis l'arrêt précédent, concurrent qui passe devant, usine pleine, modèle qui sort ou se retire, argent pour moins de deux trimestres de pertes |
| Clients posés directement sur les ponts, une seule porte (`41`, `45c`) | Les clients arrivent par la rue, on conduit leur voiture sur le pont, chaque pont a sa porte ; mal placée deux fois de suite, la commande du pont propose « Faire placer la voiture », gratuitement (`PlacementPont`) |
| Commandes tactiles, téléphone (`40`, `11`, `54-meca-gestion-telephone`, `52-meca-virage-tactile`) | Jeu Steam : clavier, souris et manette ; interface adaptée au Steam Deck |
| Jeu à deux par PeerJS avec un code de 6 lettres (`56`) | Adresse et code, ou invitation Steam (préparée, jamais essayée avec le vrai Steam) |
| La première infraction amène toujours une patrouille (`62`) | Non : trop de police dès le début |
| Tout contact avec une voiture de la rue à plus de 9 km/h est une infraction (`62`) | Police plus douce (demandée par le joueur) : sous 4 m/s de choc (14 km/h de rapprochement), un accrochage n'ouvre aucune affaire, le conducteur klaxonne seulement ; ville et régions |
| Le compte à rebours du refus d'obtempérer court toujours (`62`) | Accepté par le joueur : il attend pendant qu'on rentre au pas (10 km/h au plus) dans le garage où l'on travaille ou qui est à soi, ou à moins de 4,5 m de ses murs ; 20 s en tout par affaire, jamais pendant une poursuite ; s'arrêter lance le contrôle normal |
| Toucher une patrouille vaut un refus d'obtempérer : 2 250 € et 10 points (`62`) | Sous 5,6 m/s de choc (20 km/h) : accrochage à 135 € et 2 points, sans refus d'obtempérer ; au-delà, comme le web |
| Hors des rues, une voiture de police qui bute contre un mur y reste (`62i`) | Elle recule puis se dégage au ralenti (25 km/h) par où le joueur est passé, sans suivre un joueur qu'elle ne voit plus ; on la sème au moins aussi souvent (37 fuites simulées sur 108, 27 avant, `tests/fuite_police.gd`) |
| Arrêté hors des rues, là où aucune voiture de police n'arrive, le contrôle ne finit jamais (`62`, `62i`) | Accepté par le joueur : au bout de 45 s sans qu'aucune n'approche à moins de 18 m, la police abandonne, comme si elle était semée : amende par courrier, 50 % plus chère. Sur la route (à moins de 9 m d'une voie), rien ne change |
| Dormir ne change rien à une affaire en cours (`62`) | Une nuit ferme une affaire à une étoile, sans courrier ; à deux, chez l'hôte et chez l'invité. À partir de deux étoiles, comme le web |
| Le joueur est fautif même si l'autre voiture lui fonce dessus (`62`) | Non, si l'essentiel du choc vient de l'autre ; et le choc d'une voiture de client n'est jamais le sien |
| Diamètre de braquage calculé (`40p`) | Valeur de la fiche de chaque modèle |
| Panne ou manque de liquide (`63b`, `58`) | Même effet, mais jamais d'immobilisation ni de réparation imposée (règle du joueur) |
| Rendre la voiture d'un automobiliste sans l'avoir réparée (`63`) | Refusé ; on peut renoncer sans pénalité |
| Clients de tuning seulement là où l'on travaille (`58`) | Aussi dans son garage équipé quand on s'y trouve |
| Viser un écrou ou une vis : la fenêtre de l'endroit (« Roues », « Dessous ») gagnait dès 2 degrés d'écart, et parfois visé juste ; un joueur pouvait rester bloqué | Un geste qu'on peut faire gagne sur la fenêtre jusqu'à 8 degrés du regard ; elle s'ouvre en visant le pneu ou plus loin ; sans l'outil, l'écrou visé dit ce qui manque au lieu d'ouvrir la fenêtre ; « Inspecter » et « Observer » se visent vraiment (sous le capot, aucun ne pouvait être atteint) (gestes : viser un écrou ; visee : garage plein, préparateur, carrossier, logement, magasin) |
| « Rendre la voiture » : jusqu'à quatre lignes « Facturer… sans changer la pièce » toujours dépliées (`49`) ; comptoir : chaque devis ligne par ligne (`41`) | Les pièces non changées derrière un bouton qui dit combien sont cochées, ouvert seul si l'une l'est ; à plusieurs clients, demande, total, part et délai, le reste derrière « Détails » ; mêmes règles et mêmes montants |
| Deux clients de tuning veulent la même pièce : une seule est commandée, le deuxième attend une livraison de plus (`58` acceptOrder, takePiece) | Une pièce commandée par client. Défaut du web corrigé (pas une règle soumise au joueur) ; même payeur, même délai (tuning_clients : préparateur) |
| Peinture mate « à rendre brillante » (`58`) | « Polir et contrôler la teinte » |
| Compresseur et triangle s'achètent sans servir (`63b`) | Utiles, jamais nécessaires : pneus gonflés (usure moitié moindre 500 km), pneu crevé regonflé, gestes de roues −40 % chez soi ; triangle posé au bord de la route : pourboire +10 % et +0,4 de réputation (tests ma_voiture et depannage) |

## Ajouts absents du web

- **Pleins phares** (ajout accepté par le joueur le 1er janvier) : L au clavier, croix ↑ à la manette, la nuit et au volant seulement ; témoin bleu ;
  ni amende ni règle nouvelle. Le web n'a que le croisement automatique.
- **Stick précis** (manette ; décidé par le coordinateur le 2 janvier, à sentir par le joueur) : le regard au stick droit, à pied et au volant, part
  de zéro au bord de la zone morte et atteint la même vitesse qu'avant à fond ; avant, il partait d'un coup à 22 degrés par seconde. Allumé par
  défaut, réglable ; ni la direction, ni les pédales, ni les menus, ni la souris.
- **Autobus en ville** (ajout accepté par le joueur le 1er janvier) : deux lignes de cinq arrêts, un à trois bus selon la qualité, de 5 h 30 à 23 h 30 ;
  aucun si la circulation est coupée. On ne monte pas à bord. Le web n'a pas de bus.
- **Bruit de choc**, **souffle des portes du bus**, **moteurs de la circulation** (trois au plus, les plus proches) et **pas du joueur**, **freinage**, **roulement sur l'herbe et le gravier** : muets sur le web.
- **Rétroviseur intérieur dessiné** : il montre le lieu et les véhicules qui suivent ; sur le web, la glace est grise hors poursuite.

## À deux : ce que l'invité ne peut pas faire dans l'atelier de l'hôte

| Action | Web | Godot | |
|---|---|---|---|
| Accepter, prendre une voiture, inspecter, valise, démonter, monter, gestes, pont, essai, rendre, tuning, voitures déposées | oui | oui | fait |
| Commander une pièce chez l'employeur, qui paie (`59` l. 109) | oui | oui : l'hôte vérifie et commande ; au compte d'un garage, non | fait |
| Travail automatique, touche J (`55`) | oui | oui : l'hôte exécute chaque geste ; les pièces usagées vont à l'hôte, comme à l'établi | fait |
| Acheter pièces et outils avec son argent, banque, école, concessions | oui | non : son argent reste dans sa propre partie | écart voulu |
| Vendre à la ferraille ou d'occasion | oui | non : l'établi rend ses pièces à l'hôte | écart voulu |
| Embaucher, régler le garage (`60`, `66`) | non | non | pareil |
| Voir le suivi de gestion (`65`) et les parts d'un garage commun (`57`) | oui | oui : copie en lecture, à l'ordinateur d'un garage de l'hôte | fait |

## Tableau par fichier

### Monde, conduite, commandes (`40` à `40x`)

| Fonction du web | Fichier js | État | Fichier Godot | Test |
|---|---|---|---|---|
| Lieux, rues, portes des lieux | `40`, `45b` | fait | `monde/monde.gd`, `ville.gd`, `acces_monde.gd` | monde : zones, rues dégagées |
| Marcher, courir, monter et descendre | `40` | fait | `joueur/pieton.gd`, `jeu.gd` | conduite : descendre, remonter |
| Se baisser | `47` | fait | `joueur/pieton.gd` | monde : se baisser |
| Horloge, nuit, dormir, réveil | `40`, `52` | fait : une fenêtre ouverte arrête l'heure, comme le web (accepté par le joueur le 1er janvier), jamais à deux ; une minute de jeu par seconde (1,6 sur le web) | `noyau/partie.gd`, `entreprise/immobilier.gd` | carriere : chez soi |
| Menu, réglages, retour à l'accueil, nouvelle partie | `40` | fait | `ui/menu.gd`, `ui/menu_principal.gd` | noyau, plateforme |
| Enregistrement automatique | `40` | fait | `noyau/sauvegarde.gd` | enregistrement |
| Livre des mouvements d'argent | `40` | fait | `ui/carnet.gd` | noyau : panneaux |
| Physique, freinage, chocs, aides à la conduite | `40p`, `40e` | fait | `vehicule/physique.gd` | conduite : recette à ±5 % |
| Boîtes et moteurs, boîte manuelle | `40m` | fait | `vehicule/` | conduite : boîte manuelle |
| Compteurs, vues, sensation de vitesse | `40v`, `40s` | fait | `ui/compteur.gd`, `joueur/camera_jeu.gd` | conduite : ressenti, vitesse |
| Cockpit et rétroviseur | `40c` | fait | `vehicule/habitacle.gd` | voitures : habitacle |
| Son du moteur | `40w` | fait | `son/` | son |
| Ambiance selon le lieu et l'heure, volumes | `40x` | fait : ville, pavillons, campagne, montagne, autoroute, port, commissariat, garage, concession, logement ; fontaines, terrasses, chantier | `son/` | son : lieux des régions, répétition |
| Clavier, manette, réattribution des touches | `40e` | fait | `noyau/reglages.gd` | noyau, plateforme |
| Tactile | `40` | écart voulu | — | — |

### Atelier (`41`, `46` à `51b`, `55`, `59`, `61`)

| Fonction du web | Fichier js | État | Fichier Godot | Test |
|---|---|---|---|---|
| Clients, file d'attente, patience ; les clients de l'ancien garage repartent sans reproche, aussi quand le nouvel emploi n'a pas de garage (préparateur, carrossier, ingénieur : défaut de Godot seul, corrigé) | `41` onMinute | fait | `atelier/atelier.gd` | atelier : file d'attente ; tuning_clients : préparateur |
| Devis, facture, note, paie, réputation, expérience | `41` | fait | `atelier/regles_atelier.gd` | atelier : identiques au web |
| Inspecter, démonter, monter par le panneau | `41` | fait | `atelier/panneaux_atelier.gd` | atelier : plaquettes par les panneaux |
| Inventaire des pièces | `41` | fait | `atelier/inventaire_atelier.gd` | atelier |
| Outils en main, servante, douilles | `41`, `46` | fait, sans les 12 cases (écart voulu) | `atelier/outillage.gd`, `gestes/outils_geste.gd` | outillage |
| Valise et codes défaut | `41`, `51` | fait | `atelier/pannes/diagnostic.gd` | pannes, atelier : scénario 12 |
| Essai sur route | `41` | fait | `atelier/pannes/` | pannes : essai conduit |
| 35 symptômes, fausses pistes, dégâts en chaîne | `51`, `51b` | fait | `donnees/`, `atelier/pannes/` | pannes : chaque symptôme |
| Réparer une panne avec les gestes réels | `46` | fait | `atelier.gd` (`_brancher_gestes`), `gestes_travail.gd` | gestes : les 59 pannes |
| Étapes affichées d'un travail | `61` | fait | `panneaux_atelier.gd` (`_fiche_ordres`), `pannes/fiche_panne.gd` | pannes : fiche de diagnostic |
| Replier la liste des étapes (touche I, réglable ; aussi dans les réglages) | `61` | fait | `panneaux_atelier.gd` (`replier`), `reglages.gd` (`fiche_repliee`) | atelier : valise et fiche |
| Rappel de la valise à la première panne, une fois | `41` | fait | `atelier.gd` (`_rappel_valise`) | atelier : valise et fiche |
| Gestes : vidange, roues, freins, tambours, pneus | `46` | fait | `gestes_vidange.gd`, `gestes/gestes_freins.gd` | gestes |
| Gestes : batterie, filtres, bougies, courroies, embrayage, liaison au sol | `46`, `46u` | fait | `gestes/gestes_pieces.gd` | gestes : pièces à la suite, trois architectures |
| Protection sous moteur | `46u` | fait | `gestes_pieces.gd` | gestes : protection |
| Plusieurs voitures avec gestes en même temps | `46` | fait | `atelier.gd` | gestes : deux voitures à la fois |
| Portière passager, entonnoir, inspection au geste, noms des pièces | `46`, `44h` | fait | `gestes/noms_pieces.gd`, `portiere_passager.gd`, `gestes_vidange.gd` | outillage, atelier |
| Vue rapprochée, menu d'actions, séries « tous » | `46z`, `46m` | fait | `gestes/vue_atelier.gd` | gestes : vue, souris, manette ; manette : vues rapprochées (atelier, tuning) |
| Mains et outils visibles | `47` | fait | `gestes/mains_outil.gd` | outillage : mains |
| Baladeuse | `47` | fait | `gestes_pieces.gd` | code lu |
| Guide du mécanicien (H) | `50` | fait | `atelier/guide_atelier.gd` | atelier : touches H et J |
| Travail automatique d'une voiture (J) | `55` | fait | `atelier.gd` (`travail_auto`) | atelier : travail automatique |
| Mode automatique continu | `55` | fait | `atelier/travail_continu.gd` | atelier : travail automatique continu |
| Étagère, ordinateur, livraisons, payeurs | `59` | fait | `atelier/stock_atelier.gd` | atelier : stock, scénario 43 |
| Confort du site de commande | `59` | fait | `panneaux_atelier.gd` | atelier : site de commande |
| Ferraille, occasion, remise en état | `48` | fait | `atelier/occasion_pieces.gd` | atelier : revente = web |

### Voitures et décor (`44` à `45v`, `53`, `60b`)

| Fonction du web | Fichier js | État | Fichier Godot | Test |
|---|---|---|---|---|
| 66 modèles, carrosseries, châssis, habitacle, dessous | `44`, `44b`, `44c`, `44h`, `44u`, `44v` | fait | `scripts/voitures/` | voitures |
| Garages de la ville, équipements | `45c`, `45g` | fait | `monde/garage.gd`, `garage_amenagement.gd` | monde : garages |
| Places de la cour des garages à trois places : on remplit d'abord devant la porte, puis après elle ; la place de derrière ne sert qu'en dernier et recule de 3 m (2 m au Garage du Port) : aucune voiture ne se touche en arrivant ou en repartant. Même nombre de places qu'avant | `45c`, `45r` | écart voulu | `monde/garage.gd`, `garage_atelier.gd` | cour |
| Départ du client quand sa voiture a le nez vers le garage (sur un pont, ou ressortie en marche arrière) : elle recule en tournant, puis prend la rue ; derrière la circulation arrêtée, un client attend au lieu d'être posé à sa place | `41` | écart voulu | `manoeuvre_auto.gd`, `conducteur_auto.gd`, `atelier.gd` | sorties |
| Concessions : bâtiments, halls, parkings | `45k` | fait | `monde/concession.gd` | carriere : concessions |
| Vendeur, voitures neuves exposées, voitures à viser | `45k` | fait | `carriere/vitrines.gd` | concessions |
| Qualité graphique | `45p` | fait | `noyau/reglages.gd` | noyau : réglages |
| Régions, autoroutes, péage, aires, stations | `45r` à `45rv` | fait | `scripts/regions/` | regions |
| Carte, mini-carte, repère, itinéraire | `45rm` | fait | `scripts/carte/` | carte |
| Guidage depuis la carte vers une concession | `45k` | fait | `carte/carte.gd` | concessions : carte |
| Circulation, piétons, feux | `53`, `53c` | fait | `scripts/circulation/` | circulation |
| Personnages articulés | `60b` | fait | `atelier/personnage.gd` | code lu |

### Carrière, noir, entreprise (`42`, `43`, `49`, `52`, `54`, `57`, `60`, `65`, `66`)

| Fonction du web | Fichier js | État | Fichier Godot | Test |
|---|---|---|---|---|
| Emplois, promotion, paie, rémunération comparée | `42` | fait | `carriere/carriere.gd` | carriere : postes = web |
| Entretien d'embauche, diplômes, stages | `42` | fait | `carriere/qcm.gd` | carriere |
| Prêts | `42` | fait | `carriere.gd` | carriere : prêts = web |
| Tutoriel et objectifs | `42` | fait | `carriere.gd` (`tutoriel`), `premier_client.gd` | carriere : premier client |
| Ingénieur, missions, fondation de la marque | `42` | fait | `bureau_etudes/` | bureau : missions, fondation |
| Cumuler un emploi et son garage | `42`, `56-meca-cumul` | fait | `carriere.gd` | carriere : trente jours chez Brivio |
| Achat, crédit, reprise, essai d'une voiture | `42d` | fait | `carriere/concessions.gd` | carriere : concession en jeu |
| Travail au noir, voisine, contrôles, auto-entrepreneur | `43` | fait | `carriere/noir/` | carriere : noir = web |
| Arnaques et honnêteté | `49` | fait | `carriere/arnaque.gd` | carriere : arnaques = web |
| Logements, garages, usines : achat, location, revente | `52` | fait | `entreprise/immobilier.gd` | carriere : immobilier = web |
| Achat à deux | `52` | fait | `reseau/associes_a_deux.gd` | reseau_associes |
| Intérieurs des logements et des usines | `52a`, `52u` | fait | `entreprise/logements.gd`, `usines.gd` | carriere : intérieurs, usines |
| Société, salaire, dividendes, impôt | `57` | fait | `carriere/societe.gd` | carriere : société = web |
| Décisions de la société à deux | `57` | fait | `reseau/associes_a_deux.gd` | reseau_associes |
| Annonces, CV, entretiens, équipe | `60` | fait | `carriere/employes.gd`, `entretien.gd` | carriere : employés |
| Portraits sur les CV | `60` | fait | `carriere/portrait.gd` | carriere : employés en jeu |
| Tableau de bord, registre, rentabilité | `65` | fait | `carriere/gestion.gd` | carriere : suivi = web |
| Recherche dans le registre | `65` | fait | `carriere/panneaux_gestion.gd` | carriere : suivi de gestion |
| Prix, affluence, travaux acceptés, contrat de flotte | `66` | fait | `carriere/patron.gd` | carriere : réglages = web |
| Réserve agrandie visible | `66` | fait | `reserves_garages.gd` | monde : réserve agrandie |
| Mode administrateur | `54` | fait | `entreprise/admin.gd` | carriere : administrateur |

### Ma voiture, dépannage, tuning, police, à deux (`56`, `58`, `62` à `64`)

| Fonction du web | Fichier js | État | Fichier Godot | Test |
|---|---|---|---|---|
| Niveaux, usure, pannes, réparations dans la rue, coffre | `63b` | fait | `scripts/ma_voiture/` | ma_voiture |
| Prendre au stock du garage vers le coffre | `63b` | fait | `ma_voiture/ma_voiture.gd` | ma_voiture : réserve |
| Automobilistes en panne, remorquage, dépanneuse | `63` | fait | `ma_voiture/depannage.gd` | depannage |
| Conducteur qui fait signe | `63` | fait | `ma_voiture/depannage.gd` | depannage |
| Tuning : pièces, prix, conduite, aperçu, banc | `58` | fait | `scripts/tuning/` | tuning : identique au web |
| Clients de tuning, emplois, pannes, révision | `58` | fait | `tuning/clients_tuning.gd` | tuning_clients : valeurs du web |
| Commandes de tuning faites à la main, reprise après chargement, peinture par panneau | (nouveau) | fait | `gestes/gestes_tuning.gd`, `gestes/panneaux_peinture.gd` | gestes_tuning, reseau_tuning |
| Commander, repérer, points à viser | `58` | fait | `tuning/menu_tuning.gd`, `clients_tuning.gd` | tuning_clients |
| Conformité et contrôle technique | `58`, `62` | fait | `tuning/tuning.gd` | tuning, police |
| Patrouilles, contrôles, poursuites, radars, amendes, permis | `62`, `62i`, `62n`, `62v` | fait | `scripts/police/` | police |
| Rejoindre, se voir, messages, dormir à deux | `56` | fait | `scripts/reseau/` | reseau |
| Travailler à deux sur les voitures, chacun sa paie | `56` | fait | `reseau/atelier_a_deux.gd` | reseau : atelier à deux |
| Voiture préparée de l'ami | `56`, `58` | fait | `reseau/presence_ami.gd` | reseau |
| Enchaînement des modules | `64` | sans objet | `modules/` | — |

## Scénarios web et leur équivalent

| Scénarios | Équivalent Godot |
|---|---|
| 10, 35, 36, 40-routes-libres, 50-regions, 52-monde | monde, regions, carte |
| 12, 19, 39, 43-stock | atelier (mode continu de 39 : A5, corrigé) |
| 13, 14, 20, 26, 30, 37, 38, 42, 45-employes, 50-concession, 54-gestion, 55, 56 | carriere, concessions |
| 15, 28, 32, 33, 34-chassis, 35-baie, 43-formes, 44-textures, 46-lissage, 52-studio | voitures, monde (se baisser), outillage (portière passager) |
| 16, 22, 23, 24, 34-boites, 34-roue-deposee, 40-ecrous, 46-zoom* | gestes, outillage |
| 18, 21 | outillage ; guide : pas à pas manquants (B5) ; touches d'inventaire : écart voulu |
| 25, 47-niveaux-plan | pannes, gestes (les 59 pannes) |
| 27, 46-voitures-ville | circulation |
| 40-blocages | atelier et gestes ; la fiche de diagnostic dit où acheter la valise |
| 41 | reseau, reseau_atelier, reseau_associes |
| 43-tuning, 44-tuning-atelier | tuning, tuning_clients, reseau |
| 47-physique, 48, 50-aides, 52-chocs, 52-performances | conduite |
| 50-depannage | depannage, ma_voiture |
| 51 | police |
| 54-ambiance | son |
| 11, 54-gestion-telephone, 52-virage-tactile | écart voulu (tactile) |
| 17, 28, 29, 52-rendu-moderne | rendu et performances : tests propres à Godot (monde, circulation, regions) |

---

# Bureau d'études et constructeur (`js/00` à `js/31`, scénarios 01 à 09)

Audit du 23 décembre 2026, même méthode : environ 1 400 textes du web cherchés dans Godot (74 sans équivalent proche, tous lus), libellés de
boutons et de titres, puis lecture des écrans web page par page face aux écrans Godot. Les calculs (moteur, véhicule, banc, essais, marché,
presse, rivaux, marketing, courses) sont comparés au web par `tests/domaines/bureau.gd` : aucun écart connu.

**Limites.** Lu dans le code et sur les captures existantes, pas rejoué de bout en bout ; les dessins (piste, montage, moteurs) n'ont pas été
recomparés image par image.

## Manques, du plus gênant au moins gênant

Les douze manques relevés (E1 à E12) sont corrigés.

### Corrigés depuis l'audit

| # | Manque | Correction | Test |
|---|---|---|---|
| E2 | Fiche chiffrée de chaque étape | bouton « Chiffres » : `fiches_etape_be.gd`, mêmes grandeurs et arrondis que le web | bureau : fiches (26 voitures, 1 922 valeurs) |
| E3 | Étagement de la boîte | diagramme en dents de scie à l'étape Transmission, tableau des rapports dans « Chiffres » | bureau : fiches |
| E6 | Lire une courbe point par point, tableau des valeurs | souris, ou flèches quand la courbe a le focus ; tableau du moteur dans « Chiffres » | bureau : fiches |
| E1 | Carrière de constructeur à part, fondée en 1900, 1920, 1950, 1980 ou 2000, avec trois difficultés, nom et partie propre | menu principal « Carrière de constructeur » : `constructeur_be.gd` (Architecte) | constructeur |
| E4 | Explications des réglages lisibles sans souris | `EcranBE.zone_aide` : l'aide du réglage choisi s'affiche en bas, sans souris (Architecte) | constructeur ; manette |
| E5 | Lancement d'un modèle : scène de présentation, puis journal en double page avec articles complets | `lancement_be.gd` (pénombre, projecteur, sons), `journal_be.gd` (double page, articles complets) | bureau : marque jouée ; manette |
| E7 | Vues de face, d'arrière et de dessus cotées ; repérer un élément sur la voiture en 3D | `Vue3dBE.choisir_vue` : vraie voiture en vue droite, cotes en millimètres ; « Repérer un élément » : onze éléments en jaune | bureau : vues cotées |
| E8 | Taper un prix exact | `EcranBE.saisie_prix` dans la gamme et à la mise en vente | bureau : marque jouée |
| E9 | Mesures : 80 à 120 km/h, poids par cheval, CO₂, autonomie | étape Essais : 80 à 120 km/h, kg/ch, CO₂, autonomie | bureau : mesures et engagements |
| E10 | Compétition : liste « Mes engagements » (voiture, pilote, préparation, payé), pilotes et talent hors inscription | page Compétition : « Mes engagements » et « Pilotes disponibles » | bureau : mesures et engagements |
| E11 | Coupe 2D animée du moteur entier | banc : « Dessin en coupe », `coupe_moteur_be.gd` ; pour un rotatif, le dessin reste celui de la page Quatre temps | bureau : moteur en coupe |
| E12 | Enregistrer un moteur ouvre l'atelier de montage | enregistrer un moteur ouvre l'atelier de montage | bureau : marque jouée |

## Écarts voulus

| Fonction du web | Choix dans Godot |
|---|---|
| Couper le son ou les animations dans chaque page | Réglages généraux du jeu |
| Carrosserie et moteur en dessins ou en 3D au choix | 3D d'abord, dessin de profil là où il sert |
| Installation sur téléphone, mise à jour, commandes tactiles | Sans objet sur Steam |
| Promotion d'apprenti à mécanicien au Garage du Coin : 6 voitures et entretien niveau 4 | 6 voitures et entretien niveau 3 (`ReglesCarriere.PROMOTION_NIVEAU`), décidé par le joueur |
| Embauche chez Ventoux : entretien niveau 5 et freinage niveau 5 (avec réputation 35 et CAP) | Entretien niveau 4, freinage niveau 3 (`ReglesCarriere.NIVEAUX_EMBAUCHE`), réputation et CAP inchangés, décidé par le joueur |
| L'équipe d'un garage à soi peut occuper tous les ponts (`js/60`) | Un pont reste réservé au joueur quand il est patron de ce garage, présent ou non, s'il y a au moins deux ponts (`Employes.pont_reserve`) ; employé ailleurs, l'équipe garde tout, sauf la règle suivante. Décidé par le joueur |
| L'équipe prend un client dès qu'un pont est libre (`js/60`) | Patron employé ailleurs, avec une voiture déposée qui l'attend : sur le dernier pont libre, l'équipe ne prend qu'une voiture qu'elle pense finir avant 19 h (`Employes.dernier_pont`). Les retours sous garantie n'attendent pas. Accepté par le joueur le 31 décembre |
| Aide « étape suivante » pour les quatre premières voitures (`js/46`) | Les quatre premières, puis la première fois de chaque travail (`EtapeSuivante.nouveau`) ; une phrase dit quand elle s'arrête et où la remettre |
| Ligne des touches toujours entière (`js/40`) | Au clavier : entière au début, puis trois touches au plus quand le joueur s'est servi des essentielles (`LigneTouches`) ; réglage « Toujours montrer toutes les touches ». Manette : inchangée |
| Comptoir : poste, promotion et file à chaque visite (`js/42`) | Poste et promotion en entier la première fois, puis en petit, seulement si les nombres ont changé ; la file en petit sous les choix |
| Entretien d'embauche : sept échanges puis la décision (`js/60`) | Accueil, deux questions techniques et salaire, puis la décision ou « Continuer l'entretien » (parcours, mise en situation, motivation) ; mêmes questions, mêmes réponses, même règle d'embauche |
| Chaque écrou de roue se fait à la main, sur chaque roue (`js/46`) | La première roue touchée se fait écrou par écrou ; sur les autres roues de la même voiture, un geste fait d'un coup tous les écrous qui en sont au même point, dans le temps d'un seul (`GestesFreins._geste_ecrou`) : 32 gestes d'écrou au lieu de 80 pour quatre pneus ; le temps de l'horloge suit. Expérience et facture inchangées. Accepté par le joueur le 1er janvier |
| Tout retard coûte une demi-étoile par demi-heure, deux au plus (`js/41`) | Pas de retard compté la première fois de chaque travail (`Atelier.sans_delai`) ; pour une panne, à partir du moment où la cause est trouvée. L'écran dit « première fois : prenez votre temps ». À deux, chacun a ses premières fois ; les salariés et le travail au noir ne sont pas concernés ; dans une partie ancienne, ce qui a déjà rapporté de l'expérience est connu. Accepté par le joueur le 1er janvier |
| Le délai court dès l'arrivée du client (`js/41`) | Il court à partir de la prise en charge (`Atelier.promesse`) : l'attente à l'accueil ne met pas en retard ; la patience du client, elle, ne change pas. Une voiture déjà en travail garde son heure. Accepté par le joueur le 1er janvier |
| Fiche de travail entière dès la première voiture (`js/41`) | Quatre premières voitures : le titre, l'étape en cours et la suivante ; la touche de la fiche montre tout (`PanneauxAtelier._courte`) |
| « Tout faire refaire » sa voiture au comptoir (`js/53`), proposition de travail au noir dite à la première paie (`js/43`) | Mêmes choses, plus tard : la carte après 4 voitures rendues, ou tout de suite si sa voiture est en panne ; la phrase après 5. Le panneau d'annonces, lui, s'ouvre toujours à la première paie |
| Missions d'ingénieur à volonté ; la note qui compte pour la promotion est 12, 13 puis 14 selon le grade (`js/42`) | Une mission par jour, note de 15, 16 puis 17, et 10 jours au moins à chaque grade (`MissionsBE.NOTE_GRADE`, `JOURS_GRADE`). Un grade déjà obtenu est gardé ; une partie enregistrée avant n'attend pas les 10 jours. Accepté par le joueur le 31 décembre |

## Tableau par page

| Fonction du web | Fichier js | État | Fichier Godot | Test |
|---|---|---|---|---|
| Calcul du moteur et du véhicule, contrôles | `01` à `04`, `07c`, `13` | fait | `moteur_be.gd`, `vehicule_be.gd` | bureau : 2 tests = web |
| Dessin de la voiture | `05`, `24` | fait | `dessin_voiture_be.gd`, `vue_3d_be.gd` | captures |
| Moteur en 3D, écorché, pièces expliquées | `06`, `07`, `07b` | fait | `moteur_3d_be.gd`, `vue_moteur_be.gd` | bureau : moteur en 3D |
| Banc, températures, pannes, résistance, durée de vie, son | `08`, `09`, `12`, `14` | fait | `ecran_banc.gd`, `banc_be.gd` | bureau : banc = web |
| Chambre de combustion, quatre temps, rotor | `10`, `13` | fait | `cycle_be.gd` | bureau : quatre temps |
| Graphiques et planches chiffrées | `15`, `16` | fait | `graphe_be.gd`, `fiches_etape_be.gd` | bureau : fiches |
| Piste, 400 m, 1 000 m, vitesse stabilisée, décors et vues | `11`, `17`, `25` | fait | `ecran_essais.gd`, `piste_be.gd` | bureau : écran des essais |
| Endurance | `26` | fait | `ecran_essais.gd` | bureau : essais = web |
| Réglages des sept étapes | `18`, `19` | fait | `ecran_conception.gd` | bureau : marque jouée |
| Époques, technologies, normes, monnaies | `20` | fait | `epoques_be.gd`, `entreprise_be.gd` | bureau : 7 parties = web |
| Siège, gamme, recherche, usine, banque, marché, historique | `21`, `22` | fait | `ecran_marque.gd` | bureau : entreprise, vingt ans |
| Lancement, journal, sons | `22`, `23` | fait | `lancement_be.gd`, `journal_be.gd` | bureau : marque jouée |
| Mode libre, voitures de base | `19`, `22` | fait | `libre_be.gd` | bureau : mode libre |
| Mes moteurs | `27` | fait | `mes_moteurs_be.gd` | bureau |
| Montage du moteur, par l'ingénieur ou par le joueur | `28` | fait | `ecran_montage.gd`, `atelier_montage_be.gd` | bureau : montage |
| Constructeurs rivaux | `29` | fait | `rivaux_be.gd` | bureau : entreprise = web |
| Compétition et course vue du dessus | `30` | fait | `competition_be.gd`, `course_be.gd` | bureau : marque jouée |
| Publicité, réseau, salons, décisions | `31` | fait | `marketing_be.gd` | bureau : entreprise = web |
| Usine de la marque sur le terrain industriel (nouveau : le web n'y montre qu'un panneau) | — | fait | `siege_marque.gd` | bureau : marque installée ; reseau : usine de l'hôte |
| Objectif de l'ingénieur du Centre technique : sa promotion ; le web lui proposait encore les places de mécanicien chez Aurèle et Brivio | `42` | écart voulu | `carriere.gd` | carriere : ingénieur |
| « Finir la journée » au Centre technique, une fois la mission du jour rendue, avant 19 h, seul : accepté par le joueur le 1er janvier 2027 (nouveau : le web n'a rien). Chaque minute est jouée pour ses garages : ni plus ni moins que d'attendre | — | nouveau | `fin_de_journee.gd` | bureau : finir la journée |
| Accueil : nouvelle carrière, continuer | `22` | fait | `constructeur_be.gd` | constructeur |
