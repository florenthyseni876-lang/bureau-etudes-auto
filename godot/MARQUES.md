# Marques et modèles réels dans le jeu

Liste produite par `python3 godot/outils/lister_marques.py` (la relancer après un ajout). Rien n'est remplacé : le joueur décide.
Ce document décrit ce que contient le jeu ; il ne remplace pas l'avis d'un juriste.

## 1. Façades, enseignes et carte

Aucun logo : du texte. Origine : `scripts/monde/monde.gd` (enseigne, carte) et `scripts/carriere/concessions.gd` (panneaux).

| Concession | Nom affiché | Où |
|---|---|---|
| `concess_rd` | Vallon Automobiles · Renault Dacia (carte : Renault Dacia) | façade, porte, carte, annonces de vente |
| `concess_pc` | Grand Garage Central · Peugeot Citroën (carte : Peugeot Citroën) | façade, porte, carte, annonces de vente |
| `concess2` | Auto Plus · Volkswagen Audi (carte : Volkswagen Audi) | façade, porte, carte, annonces de vente |
| `concess_bm` | Prestige des Pins · BMW Mercedes-Benz (carte : BMW Mercedes) | façade, porte, carte, annonces de vente |
| `concess_sp` | Sport Autos du Vallon · Alpine Porsche (carte : Alpine Porsche) | façade, porte, carte, annonces de vente |

## 2. Voitures : 66 modèles de 20 marques

Origine : `donnees/voitures.json` (`mk` marque, `mo` et `gen` modèle, `nom_complet`, `libelle`). Vus dans le carnet, les clients de
l'atelier, les concessions, les occasions, le garage du joueur. Copie des noms dans `donnees/travaux.json` (`modeles_clients`).

| Marque | Modèles |
|---|---|
| Peugeot | 2008 II, 206, 208 I, 3008 II, 301, 308 II, 508 II, Partner II, e-208 |
| Renault | Captur II, Clio IV, Clio V, Kangoo II, Mégane III, Mégane RS III, Trafic III, Twingo II, Zoe II |
| Volkswagen | Golf GTI Performance VII, Golf IV, Golf VII, Passat B8, Passat Variant B8, Polo VI, Tiguan II |
| Audi | A3 Sportback 8Y, A4 B9, A6 C8, A8 D5, RS3 Sportback 8Y |
| BMW | M3 G80, Série 3 G20, Série 5 G30, Série 5 Touring G31, Série 7 G11 |
| Dacia | Duster II, Jogger, Logan III, Sandero II, Spring |
| Mercedes-Benz | Classe A W177, Classe C W205, Classe E Break S213, Classe E W213, Classe S W222 |
| Citroën | Berlingo III, C1 II, C3 II |
| Ford | Fiesta VII, Focus IV, Mustang GT S550 |
| Toyota | GR Yaris, GR86, Yaris III |
| Porsche | 718 Cayman 982, 911 Carrera 992 |
| Škoda | Fabia IV, Octavia Combi IV |
| Alpine | A110 |
| Fiat | 500 II |
| Lamborghini | Huracán LP610-4 |
| Mazda | MX-5 ND |
| Nissan | Qashqai III |
| Opel | Corsa F |
| Tesla | Model 3 |
| Volvo | XC60 II |

## 3. Appellations de moteurs des constructeurs

Origine : `donnees/voitures.json` (`eng.nom`).

0.9 TCe 90, 1.0 EcoBoost 100, 1.0 EcoBoost 125, 1.0 TCe 100, 1.0 TSI 95, 1.0 VVT-i 72, 1.2 PureTech 110, 1.2 PureTech 82, 1.2 VTi 82, 1.3 TCe 140, 1.33 VVT-i 100, 1.4 HDi 70, 1.5 Blue dCi 115, 1.5 BlueHDi 130, 1.5 TSI 150, 1.5 dCi 110, 1.5 dCi 90, 1.6 HDi 92, 1.6 TDI 105, 1.9 TDI 110, 2.0 TDI 150, 2.0 TFSI 190, 2.0 TSI 245, 2.0 d 190 (B47), 2.0 dCi 145, 2.1 220 d (OM651), 2.5 TFSI 400, 3.0 V6 TDI 231, 3.0 biturbo 480 (S58).

## 4. Bureau d'études : moteurs et boîtes connus

Origine : `donnees/bureau_etudes.json`. 71 textes, proposés comme points de départ d'une conception.

- Aisin TF-80SC · 6 rapports (PSA, Volvo, Ford)
- Alfa Romeo Busso 3.2 · V6 24v GTA
- Audi 2.5 TFSI · 5 cylindres RS3
- Audi 4.2 FSI · V8 RS4 B7
- BMW B58 3.0 · 6 en ligne twin-scroll
- BMW M57 3.0d · 6 en ligne
- BMW N54 3.0 · 6 en ligne biturbo
- BMW N57S 3.0d · 6 en ligne triturbo M550d
- BMW S54 3.2 · 6 en ligne M3
- BMW S85 5.0 · V10 M5
- Bentley W12 6.0 · biturbo Continental GT
- Bugatti EB110 3.5 · V12 quadriturbo
- Bugatti W16 8.0 · Veyron
- Chevrolet LS3 6.2 · V8 culbuté
- Chevrolet LT1 5.7 · V8 Corvette C4
- Dodge Hellcat 6.2 · V8 culbuté compresseur
- Ferrari Colombo 3.0 · V12 250 GT
- Ferrari F136 4.5 · V8 de 458 Italia
- Fiat FIRE 1.2 · 8 soupapes
- Ford Coyote 5.0 · V8 4 ACT
- Ford EcoBoost 1.0 · 3 cylindres turbo
- Ford-GM 10R80 · 10 rapports
- Getrag 7DCL750 · 7 rapports (Ferrari 458)
- Getrag robotisée 5 rapports (Smart)
- Honda F20C 2.0 · S2000
- Honda K20A 2.0 VTEC · Civic Type R
- Jaguar AJ133 5.0 · V8 compresseur
- Jaguar XK 4.2 · 6 en ligne E-Type
- Lamborghini 6.5 · V12 Aventador
- Lexus 1LR-GUE 4.8 · V10 de LFA
- Mazda 13B-MSP Renesis 1.3 · birotor RX-8
- Mazda 13B-REW 1.3 · birotor biturbo RX-7
- Mazda 20B-REW 2.0 · trirotor biturbo Cosmo
- Mazda R26B 2.6 · quadrirotor 787B du Mans
- Mazda Skyactiv-G 2.0 · MX-5 ND
- Mercedes 7G-Tronic · 7 rapports
- Mercedes 9G-Tronic · 9 rapports
- Mercedes M113K 5.4 · V8 compresseur AMG
- Mercedes M139 2.0 · A45 AMG
- Mercedes M156 6.2 · V8 AMG
- Mercedes M266 1.5 · 4 cylindres A150
- Mercedes OM602 2.5 · 5 cylindres turbo IDI
- Mercedes OM642 3.0 CDI · V6
- Mercedes OM654 2.0d · 4 cylindres E220d 194 ch
- Mitsubishi 4G63 2.0 · Lancer Evo
- Nissan RB26DETT 2.6 · 6 en ligne biturbo
- Nissan VR38DETT 3.8 · V6 biturbo GT-R
- PSA DW10 2.0 HDi · 4 cylindres 16v
- PSA ETG6 · robotisée 6 rapports
- Peugeot EP6 THP 1.6 · 208 GTi
- Peugeot TU3 1.4 · 8 soupapes
- Porsche 3.6 · 6 à plat 911
- Porsche Mezger 3.6 · 6 à plat 911 Turbo
- Porsche PDK · 7 rapports
- Renault 1.5 dCi · K9K
- Renault Cléon-Fonte 1.1 · culbuté à carburateur
- Renault F4R 2.0 16v · Clio RS
- Subaru EJ25 2.5 · boxer turbo
- Toyota 1HD-FT 4.2 · 6 en ligne Land Cruiser
- Toyota 1KD-FTV 3.0 · 4 cylindres D-4D
- Toyota 2JZ-GTE 3.0 · 6 en ligne biturbo
- Toyota 3S-GTE 2.0 · Celica GT-Four
- Toyota 4A-GE 1.6 · 16 soupapes AE86
- Volkswagen 1.8T 20v · AUQ Golf GTI
- Volkswagen 1.9 TDI
- Volkswagen DSG DQ250 · 6 rapports (équivalents)
- Volkswagen EA888 2.0 TSI · Golf GTI
- Volkswagen Type 1 1.6 · 4 à plat refroidi par air
- Volkswagen W8 4.0 · Passat W8
- ZF 6HP · 6 rapports
- ZF 8HP · 8 rapports (BMW, Audi, Jaguar…)

## 5. Textes écrits dans les scripts

| Fichier | Texte |
|---|---|
| `scripts/carriere/carriere.gd` | Votre vieille Golf IV |
| `scripts/carriere/concessions.gd` | Volkswagen Golf IV 1.9 TDI 110 (2001, votre vieille voiture) |
| `scripts/carriere/concessions.gd` | Vallon Automobiles · Renault Dacia |
| `scripts/carriere/concessions.gd` | Renault Dacia |
| `scripts/carriere/concessions.gd` | Renault |
| `scripts/carriere/concessions.gd` | Dacia |
| `scripts/carriere/concessions.gd` | Grand Garage Central · Peugeot Citroën |
| `scripts/carriere/concessions.gd` | Peugeot Citroën |
| `scripts/carriere/concessions.gd` | Peugeot |
| `scripts/carriere/concessions.gd` | Citroën |
| `scripts/carriere/concessions.gd` | Auto Plus · Volkswagen Audi |
| `scripts/carriere/concessions.gd` | Volkswagen Audi |
| `scripts/carriere/concessions.gd` | Volkswagen |
| `scripts/carriere/concessions.gd` | Audi |
| `scripts/carriere/concessions.gd` | Prestige des Pins · BMW Mercedes-Benz |
| `scripts/carriere/concessions.gd` | BMW Mercedes |
| `scripts/carriere/concessions.gd` | BMW |
| `scripts/carriere/concessions.gd` | Mercedes-Benz |
| `scripts/carriere/concessions.gd` | Sport Autos du Vallon · Alpine Porsche |
| `scripts/carriere/concessions.gd` | Alpine Porsche |
| `scripts/carriere/concessions.gd` | Alpine |
| `scripts/carriere/concessions.gd` | Porsche |
| `scripts/entreprise/logements.gd` | Place libre : garer %s (vous reprenez la vieille Golf IV) |
| `scripts/entreprise/panneaux_immo.gd` | La garer et reprendre la vieille Golf IV |

## 6. Formes

Changer les noms ne suffit pas forcément : les carrosseries reprennent les proportions des vrais modèles
(`donnees/carrosseries.json`) et `scripts/voitures/visage.gd` donne à chaque marque une calandre et des feux dans son style
(par exemple « verticale » pour BMW, « lames » pour Mercedes-Benz). À soumettre aussi au juriste.

## 7. Proposition : tout remplacer par un seul fichier

`donnees/noms_affiches.json`, absent par défaut : le jeu reste tel qu'il est. S'il existe, il est lu une fois par `Catalogues` :

```json
{
  "marques": {"Renault": "Nom inventé"},
  "modeles": {"clio4": "Nom inventé IV"},
  "moteurs": {"1.5 dCi 90": "1.5 diesel 90"},
  "lieux": {"concess_rd": {"nom": "Vallon Automobiles", "court": "Vallon Auto"}},
  "textes": {"BMW B58 3.0 · 6 en ligne twin-scroll": "3.0 · 6 en ligne double entrée"}
}
```

- Les identifiants (`clio4`, `concess_rd`) et le champ `mk` ne changent pas : sauvegardes, calculs, tests comparés au web et style
  des calandres continuent de marcher. Seuls les noms affichés changent.
- À modifier dans le code : `Catalogues` (réécrit `nom_complet`, `libelle`, `eng.nom`, ajoute `marque_affichee`), les affichages qui
  lisent `mk` (carnet, `pieces_auto.gd`, `concessions.gd`), les enseignes de `monde.gd`, les textes de la partie 5.
- Un test refuserait alors toute marque de cette liste dans un texte affiché : rien ne pourrait être oublié.
- Limite : les parties déjà enregistrées gardent les anciens noms dans leur historique.
