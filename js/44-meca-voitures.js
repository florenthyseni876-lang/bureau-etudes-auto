'use strict';
/* ───────────── Mode « Mécanicien » — VOITURES RÉELLES ─────────────
   Catalogue de voitures courantes en France (et quelques sportives / prestigieuses) avec leur VRAI moteur, leur maillage 3D
   (carrosserie lissée propre à chaque modèle, roues détaillées, freins visibles, intérieur sommaire, capot à charnière) et le
   moteur 3D réel dans la baie (construit avec `build3D`, comme l'atelier). Remplace `MW.carMesh` (compatible avec l'ancien appel
   `{color,kind}`) ; s'appuie sur le socle `MW` (js/40) et les modèles de js/07 (moteur 3D), js/03 (computeEngine), js/01-02 (état `S`).
   Aucun logo ni reproduction graphique de marque : silhouettes génériques, désignations en texte simple.

   ═══ API `MWCARS` ═══
   Catalogue
     MWCARS.list                      tableau des voitures (objets « fiche », voir ci-dessous) ; MWCARS.get(id) ; MWCARS.ids()
     MWCARS.byCat(cat)                'pop' (populaires), 'gen' (généralistes récentes), 'prem' (premium), 'sport'
     MWCARS.pool(zoneId)              voitures adaptées au garage : garage1→pop, garage2→gen, garage3→prem, garage4→sport
     MWCARS.pick(cat|zoneId|kind, {rnd, need:[partIds]}) fiche tirée au hasard (kind : citadine|berline|suv|utilitaire|sport)
     MWCARS.tuple(car)                [marque, « modèle + moteur », kind, id] (forme des anciens MODELS de js/41)
     MWCARS.label(car, {year, km})    « Renault Clio IV 1.5 dCi 90 · 2016 · 128 400 km »
     MWCARS.fullName(car)             « Clio IV » (modèle + génération)
     MWCARS.preparer(id)              générateur : calcule la géométrie d'un modèle en deux étapes (carrosserie, puis le reste), pour le
                                      chargement par tranches ; ensuite MW.carMesh de ce modèle ne coûte plus que quelques ms
   Fiche : {id, cat, mk (marque), mo (modèle), gen (génération), y0,y1 (années de production), body ('hatch','mini','sedan','wagon','suv',
     'van','coupe','mid','rear'), kind, doors, L,W,H,WB (m), mass (kg), drive ('fwd'|'rwd'|'awd'), gb ('man'|'auto'|'dct'|'ev'), gears,
     tyre:'195/55 R16' (+ tyreR si pneus différents à l'arrière), brk:{f:'disc'|'vent',fd,r:'drum'|'disc'|'vent',rd} (Ø en mm),
     loc ('front'|'mid'|'rear'), ori ('T' transversal | 'L' longitudinal), ev (électrique), approx (valeurs secondaires approchées),
     eng:{nom ('1.5 dCi 90'), code, fuel ('essence'|'diesel'|'electrique'), n, lay ('I'|'V'|'F'), ang, ccm, bore, stroke (mm), asp ('atmo'|'turbo'|'biturbo'),
          ch, nm, timing ('courroie'|'chaîne'), wet (courroie à bain d'huile), oilL (litres), visc ('5W-30'), valves (soupapes au total), …}}
   Conversion vers le moteur du jeu
     MWCARS.toS(car)                  état de conception compatible `S` (config, alésage/course, angle du V, carburant, suralimentation,
                                      distribution, soupapes…) ; null pour une voiture électrique. Accepte une fiche ou un id.
     MWCARS.checkS(car)               {ok, E:{P,L,n,full}} : calcule le moteur du jeu avec cet état (sans modifier l'état courant)
   Pièces et prix selon la voiture (utilisé par js/41)
     MWCARS.applies(car, partId)      la voiture possède-t-elle cette pièce ? (chaîne → pas de courroie de distribution ; électrique →
                                      pas de vidange ni de bougies ; boîte automatique → pas d'embrayage à changer)
     MWCARS.partName(car, partId)     libellé adapté (« Huile moteur 5W-30 (4,5 l) », « Bougies de préchauffage (×4) », « Pneus 195/55 R16 (×4) »…) ou null
     MWCARS.partPrice(car, partId, prixDeBase)  prix adapté (capacité d'huile, taille de pneus, disques, nombre de cylindres…)
     MWCARS.oilL(car)                 capacité d'huile (l)
   Maillage 3D
     MW.carMesh({model:id, color, plate:'AB-123-CD'})  voiture réelle ; MW.carMesh({color,kind}) : un modèle réel au hasard de ce type.
       Groupe THREE (non ajouté à la scène), x vers la gauche de la voiture, y vers le haut, avant vers +z, pieds à y = 0.
       Enfants nommés : 'wFL','wFR','wRL','wRR' (roues, ordre 'YXZ'), 'hood' (capot ou capot arrière des voitures à moteur arrière/central :
       rotation.x = −1 l'ouvre ; la béquille suit toute seule), 'brakeFL'… (freins, toujours visibles même roue déposée).
       userData : {mdl (id), L, W, H, WB, kind, loc ('front'|'rear'), wheelR, wheelRR, trackF, trackR, hoodLen, bayZ, anchors}.
       Points d'ancrage (Object3D vides, enfants du groupe, coordonnées de la voiture ; `MWCARS.anchor(g,nom)` → Vector3, `anchorWorld(g,nom)`) :
         'bay'      origine du compartiment moteur : milieu du plancher de la baie (x=0), à l'avant (ou à l'arrière si loc≠'front')
         'hubFL','hubFR','hubRL','hubRR'   centres des moyeux          'under'   dessous, au milieu entre les essieux
         'oilPlug'  bouchon de vidange (sous le carter)                'oilFilter'  filtre à huile (à côté du carter, sous la voiture)
         'battery','airbox','exhaust' (sortie du pot),'fuelCap' (trappe à carburant), 'coolant' (vase d'expansion), 'washer' (lave-glace),
         'brakeFluid' (bocal de liquide de frein), 'radiator', 'oilCap' (bouchon de remplissage d'huile), 'dipstick' (jauge),
         'alternator', 'hoodPivot' (charnière), 'cabin' (siège conducteur).
       Les ancres du moteur (oilCap, dipstick, alternator…) sont affinées à la construction du moteur (1re ouverture du capot).
   Moteur réel dans la baie
     MWCARS.engineMesh(car, {group})  construit le moteur 3D de la voiture (build3D), à l'échelle réelle, orienté (transversal / longitudinal),
                                      avec son cache-moteur, boîte à air, batterie, vase d'expansion, lave-glace, liquide de frein, radiateur +
                                      ventilateur, boîte de vitesses…  Renvoie un THREE.Group en coordonnées de la voiture (à ajouter à `group`).
                                      Libération : g.userData.dispose(). userData : {fit:{ok,size,box}, anchors}.
     Automatique : quand le capot d'une voiture posée dans la scène s'ouvre pour la 1re fois (hood.rotation.x < −0,15), le moteur est construit ;
     il est libéré quand la voiture quitte la scène. MWCARS.bayBuilt(g) dit si la baie est construite.
   Points d'accroche dans les autres fichiers (petits, délimités) :
     js/41 : MODELS (clientèles par garage) est remplacé sur place par ce catalogue ; makeCar choisit la voiture d'abord (modelFor) puis le travail (les
             pièces absentes sont marquées `na` : chaîne → pas de kit de distribution…) ; noms et prix des pièces via MWCARS.partName/partPrice (pn, pprice) ;
             nom affiché lbl(c) ; maillage {model, plate} ; dimensions et points d'interaction (MWCARS.pts) ; freins réels (pas de disque générique).
     js/42 : voiture personnelle et vendeur d'occasions (champ `model`) ; applyCar conserve les phares du socle.   js/43 : makeRequest choisit une voiture
             compatible avec le travail (MWJ.modelFor).   js/40 : aucun (MW.carMesh est enveloppé ici, les voitures de la rue passent par {kind}).
   Divers
     MWCARS.setPlate(g, 'AB-123-CD')  change la plaque d'une voiture déjà construite ; MWCARS.stats() : cache, nombre de moteurs construits.
   Données approximatives : `approx:true` (et `ap` = liste des champs) sur les fiches / moteurs dont certaines valeurs secondaires
   (capacité d'huile, diamètre des freins, masse) sont plausibles mais non garanties. */
const MWCARS=(()=>{
const T=THREE,PI=Math.PI,TAU=PI*2;
const rndf=Math.random;

/* ═══════════ 1. Moteurs réels ═══════════ */
/* id: {nom, code, fuel, n, lay, ang, ccm, bore, stroke, asp, ch, nm, timing, wet, oilL, visc, valves, vt, fs, cr, blk, rpm, bar, ap} */
const ENG={
 k9k90:{nom:'1.5 dCi 90',code:'K9K',fuel:'diesel',n:4,lay:'I',ccm:1461,bore:76,stroke:80.5,asp:'turbo',ch:90,nm:220,timing:'courroie',oilL:4.5,visc:'5W-30',valves:8,vt:'sohc',fs:'cr',cr:15.7,blk:'iron',rpm:5000,bar:.9,ap:'oilL'},
 k9k110:{nom:'1.5 dCi 110',code:'K9K',fuel:'diesel',n:4,lay:'I',ccm:1461,bore:76,stroke:80.5,asp:'turbo',ch:110,nm:260,timing:'courroie',oilL:4.5,visc:'5W-30',valves:8,vt:'sohc',fs:'cr',cr:15.7,blk:'iron',rpm:5000,bar:1.1,ap:'oilL'},
 k9k115:{nom:'1.5 Blue dCi 115',code:'K9K',fuel:'diesel',n:4,lay:'I',ccm:1461,bore:76,stroke:80.5,asp:'turbo',ch:115,nm:260,timing:'courroie',oilL:4.5,visc:'5W-30',valves:8,vt:'sohc',fs:'cr',cr:15.7,blk:'iron',rpm:5000,bar:1.15,ap:'oilL'},
 eb2_82:{nom:'1.2 VTi 82',code:'EB2',fuel:'essence',n:3,lay:'I',ccm:1199,bore:75,stroke:90.5,asp:'atmo',ch:82,nm:118,timing:'courroie',wet:true,oilL:3.75,visc:'5W-30',valves:12,vt:'dohc4',fs:'mpi',cr:11,blk:'alu',rpm:6500,ap:'oilL'},
 eb2_82pt:{nom:'1.2 PureTech 82',code:'EB2',fuel:'essence',n:3,lay:'I',ccm:1199,bore:75,stroke:90.5,asp:'atmo',ch:82,nm:118,timing:'courroie',wet:true,oilL:3.75,visc:'5W-30',valves:12,vt:'dohc4',fs:'mpi',cr:11,blk:'alu',rpm:6500,ap:'oilL'},
 eb2dt110:{nom:'1.2 PureTech 110',code:'EB2DT',fuel:'essence',n:3,lay:'I',ccm:1199,bore:75,stroke:90.5,asp:'turbo',ch:110,nm:205,timing:'courroie',wet:true,oilL:3.75,visc:'5W-30',valves:12,vt:'dohc4',fs:'di',cr:10.5,blk:'alu',rpm:6200,bar:.8,ap:'oilL'},
 eb2dt100:{nom:'1.2 Turbo 100',code:'EB2DT',fuel:'essence',n:3,lay:'I',ccm:1199,bore:75,stroke:90.5,asp:'turbo',ch:100,nm:205,timing:'courroie',wet:true,oilL:3.75,visc:'5W-30',valves:12,vt:'dohc4',fs:'di',cr:10.5,blk:'alu',rpm:6200,bar:.75,ap:'oilL'},
 h4bt90:{nom:'0.9 TCe 90',code:'H4Bt',fuel:'essence',n:3,lay:'I',ccm:898,bore:72.2,stroke:73.1,asp:'turbo',ch:90,nm:140,timing:'chaîne',oilL:4.0,visc:'5W-30',valves:12,vt:'dohc4',fs:'mpi',cr:9.5,blk:'alu',rpm:6000,bar:.8,ap:'oilL'},
 h4dt100:{nom:'1.0 TCe 100',code:'H4Dt',fuel:'essence',n:3,lay:'I',ccm:999,bore:72.2,stroke:81.3,asp:'turbo',ch:100,nm:160,timing:'chaîne',oilL:4.2,visc:'5W-30',valves:12,vt:'dohc4',fs:'di',cr:10,blk:'alu',rpm:6000,bar:.85,ap:'oilL,timing'},
 h5ht140:{nom:'1.3 TCe 140',code:'H5Ht',fuel:'essence',n:4,lay:'I',ccm:1305,bore:72.2,stroke:79.7,asp:'turbo',ch:140,nm:240,timing:'chaîne',oilL:4.4,visc:'0W-30',valves:16,vt:'dohc4',fs:'di',cr:10.5,blk:'alu',rpm:6200,bar:1.0,ap:'oilL,timing'},
 tdi16:{nom:'1.6 TDI 105',code:'EA288',fuel:'diesel',n:4,lay:'I',ccm:1598,bore:79.5,stroke:80.5,asp:'turbo',ch:105,nm:250,timing:'courroie',oilL:3.8,visc:'5W-30',valves:16,vt:'dohc4',fs:'cr',cr:16.2,blk:'iron',rpm:4800,bar:1.1,ap:'oilL'},
 tdi20:{nom:'2.0 TDI 150',code:'EA288',fuel:'diesel',n:4,lay:'I',ccm:1968,bore:81,stroke:95.5,asp:'turbo',ch:150,nm:340,timing:'courroie',oilL:4.6,visc:'5W-30',valves:16,vt:'dohc4',fs:'cr',cr:16.2,blk:'iron',rpm:4800,bar:1.4,ap:'oilL'},
 tsi15:{nom:'1.5 TSI 150',code:'EA211 evo',fuel:'essence',n:4,lay:'I',ccm:1498,bore:74.5,stroke:85.9,asp:'turbo',ch:150,nm:250,timing:'courroie',oilL:4.0,visc:'0W-20',valves:16,vt:'dohc4',fs:'di',cr:12.5,blk:'alu',rpm:6500,bar:.9,ap:'oilL'},
 ea888_245:{nom:'2.0 TSI 245',code:'EA888',fuel:'essence',n:4,lay:'I',ccm:1984,bore:82.5,stroke:92.8,asp:'turbo',ch:245,nm:370,timing:'chaîne',oilL:5.7,visc:'5W-30',valves:16,vt:'dohc4',fs:'dual',cr:9.6,blk:'alu',rpm:6700,bar:1.1,ap:'oilL'},
 ea888_190:{nom:'2.0 TFSI 190',code:'EA888',fuel:'essence',n:4,lay:'I',ccm:1984,bore:82.5,stroke:92.8,asp:'turbo',ch:190,nm:320,timing:'chaîne',oilL:5.7,visc:'0W-30',valves:16,vt:'dohc4',fs:'dual',cr:11.7,blk:'alu',rpm:6500,bar:.9,ap:'oilL'},
 rs3:{nom:'2.5 TFSI 400',code:'DNWA',fuel:'essence',n:5,lay:'I',ccm:2480,bore:82.5,stroke:92.8,asp:'turbo',ch:400,nm:500,timing:'chaîne',oilL:6.2,visc:'0W-30',valves:20,vt:'dohc4',fs:'dual',cr:10,blk:'alu',rpm:7000,bar:1.3,ap:'oilL'},
 fire12:{nom:'1.2 8V 69',code:'FIRE',fuel:'essence',n:4,lay:'I',ccm:1242,bore:70.8,stroke:78.9,asp:'atmo',ch:69,nm:102,timing:'courroie',oilL:3.1,visc:'5W-30',valves:8,vt:'sohc',fs:'mpi',cr:11.1,blk:'iron',rpm:6000,ap:'oilL'},
 nr133:{nom:'1.33 VVT-i 100',code:'1NR-FE',fuel:'essence',n:4,lay:'I',ccm:1329,bore:72.5,stroke:80.5,asp:'atmo',ch:99,nm:125,timing:'chaîne',oilL:3.7,visc:'0W-20',valves:16,vt:'dohc4',fs:'mpi',cr:11.5,blk:'alu',rpm:6500,ap:'oilL'},
 eco100:{nom:'1.0 EcoBoost 100',code:'EcoBoost',fuel:'essence',n:3,lay:'I',ccm:999,bore:71.9,stroke:82,asp:'turbo',ch:100,nm:170,timing:'courroie',wet:true,oilL:4.1,visc:'5W-20',valves:12,vt:'dohc4',fs:'di',cr:10,blk:'iron',rpm:6200,bar:.9,ap:'oilL'},
 eco125:{nom:'1.0 EcoBoost 125',code:'EcoBoost',fuel:'essence',n:3,lay:'I',ccm:999,bore:71.9,stroke:82,asp:'turbo',ch:125,nm:170,timing:'courroie',wet:true,oilL:4.1,visc:'5W-20',valves:12,vt:'dohc4',fs:'di',cr:10,blk:'iron',rpm:6200,bar:1.0,ap:'oilL'},
 dv6:{nom:'1.6 HDi 92',code:'DV6',fuel:'diesel',n:4,lay:'I',ccm:1560,bore:75,stroke:88.3,asp:'turbo',ch:92,nm:230,timing:'courroie',oilL:3.75,visc:'5W-30',valves:8,vt:'sohc',fs:'cr',cr:16.5,blk:'iron',rpm:4800,bar:1.0,ap:'oilL'},
 dv4:{nom:'1.4 HDi 70',code:'DV4',fuel:'diesel',n:4,lay:'I',ccm:1398,bore:73.7,stroke:82,asp:'turbo',ch:68,nm:160,timing:'courroie',oilL:3.25,visc:'5W-30',valves:8,vt:'sohc',fs:'cr',cr:17.9,blk:'iron',rpm:4600,bar:.9,ap:'oilL'},
 dv5:{nom:'1.5 BlueHDi 130',code:'DV5',fuel:'diesel',n:4,lay:'I',ccm:1499,bore:75,stroke:84.8,asp:'turbo',ch:130,nm:300,timing:'courroie',oilL:4.25,visc:'0W-30',valves:16,vt:'dohc4',fs:'cr',cr:16.5,blk:'iron',rpm:4800,bar:1.3,ap:'oilL'},
 b47:{nom:'2.0 d 190 (B47)',code:'B47',fuel:'diesel',n:4,lay:'I',ccm:1995,bore:84,stroke:90,asp:'turbo',ch:190,nm:400,timing:'chaîne',oilL:5.0,visc:'5W-30',valves:16,vt:'dohc4',fs:'cr',cr:16.5,blk:'alu',rpm:5000,bar:1.5,ap:'oilL'},
 om651:{nom:'2.1 220 d (OM651)',code:'OM651',fuel:'diesel',n:4,lay:'I',ccm:2143,bore:83,stroke:99,asp:'biturbo',ch:170,nm:400,timing:'chaîne',oilL:6.3,visc:'5W-30',valves:16,vt:'dohc4',fs:'cr',cr:16.2,blk:'alu',rpm:4800,bar:1.4,ap:'oilL'},
 d4:{nom:'2.0 D4 190',code:'Drive-E',fuel:'diesel',n:4,lay:'I',ccm:1969,bore:82,stroke:93.2,asp:'biturbo',ch:190,nm:400,timing:'chaîne',oilL:5.4,visc:'0W-30',valves:16,vt:'dohc4',fs:'cr',cr:15.8,blk:'alu',rpm:5000,bar:1.5,ap:'oilL,timing'},
 v6tdi:{nom:'3.0 V6 TDI 231',code:'EA897',fuel:'diesel',n:6,lay:'V',ang:90,ccm:2967,bore:83,stroke:91.4,asp:'turbo',ch:231,nm:500,timing:'chaîne',oilL:7.2,visc:'5W-30',valves:24,vt:'dohc4',fs:'cr',cr:16,blk:'alu',rpm:5000,bar:1.6,ap:'oilL'},
 p911:{nom:'3.0 flat-6 biturbo 385',code:'MA1',fuel:'essence',n:6,lay:'F',ccm:2981,bore:91,stroke:76.4,asp:'biturbo',ch:385,nm:450,timing:'chaîne',oilL:9.0,visc:'0W-40',valves:24,vt:'dohc4',fs:'di',cr:10.2,blk:'alu',rpm:7500,bar:1.0,ap:'oilL'},
 cay718:{nom:'2.0 flat-4 turbo 300',code:'MA1',fuel:'essence',n:4,lay:'F',ccm:1988,bore:91,stroke:76.4,asp:'turbo',ch:300,nm:380,timing:'chaîne',oilL:7.5,visc:'0W-40',valves:16,vt:'dohc4',fs:'di',cr:9.5,blk:'alu',rpm:7500,bar:1.1,ap:'oilL'},
 a110:{nom:'1.8 turbo 252',code:'M5P',fuel:'essence',n:4,lay:'I',ccm:1798,bore:79.7,stroke:90.1,asp:'turbo',ch:252,nm:320,timing:'chaîne',oilL:5.4,visc:'5W-30',valves:16,vt:'dohc4',fs:'di',cr:9.5,blk:'alu',rpm:6800,bar:1.1,ap:'oilL'},
 s58:{nom:'3.0 biturbo 480 (S58)',code:'S58',fuel:'essence',n:6,lay:'I',ccm:2993,bore:84,stroke:90,asp:'biturbo',ch:480,nm:550,timing:'chaîne',oilL:6.5,visc:'0W-30',valves:24,vt:'dohc4',fs:'dual',cr:9.3,blk:'alu',rpm:7200,bar:1.3,ap:'oilL'},
 f4rt:{nom:'2.0 turbo 265',code:'F4Rt',fuel:'essence',n:4,lay:'I',ccm:1998,bore:82.7,stroke:93,asp:'turbo',ch:265,nm:360,timing:'chaîne',oilL:5.4,visc:'5W-40',valves:16,vt:'dohc4',fs:'di',cr:8.6,blk:'alu',rpm:6500,bar:1.1,ap:'oilL'},
 coyote:{nom:'5.0 V8 450',code:'Coyote',fuel:'essence',n:8,lay:'V',ang:90,ccm:4951,bore:92.2,stroke:92.7,asp:'atmo',ch:450,nm:529,timing:'chaîne',oilL:8.5,visc:'5W-20',valves:32,vt:'dohc4',fs:'dual',cr:12,blk:'alu',rpm:7400,ap:'oilL'},
 gr16:{nom:'1.6 turbo 261',code:'G16E-GTS',fuel:'essence',n:3,lay:'I',ccm:1618,bore:87.5,stroke:89.7,asp:'turbo',ch:261,nm:360,timing:'chaîne',oilL:5.2,visc:'0W-20',valves:12,vt:'dohc4',fs:'dual',cr:10.5,blk:'alu',rpm:7000,bar:1.6,ap:'oilL'},
 v10:{nom:'5.2 V10 610',code:'EA824',fuel:'essence',n:10,lay:'V',ang:90,ccm:5204,bore:84.5,stroke:92.8,asp:'atmo',ch:610,nm:560,timing:'chaîne',oilL:10.0,visc:'5W-40',valves:40,vt:'dohc4',fs:'dual',cr:12.7,blk:'alu',rpm:8500,ap:'oilL'},
 vti68:{nom:'1.0 VVT-i 72',code:'1KR-FE',fuel:'essence',n:3,lay:'I',ccm:998,bore:71,stroke:84,asp:'atmo',ch:72,nm:93,timing:'chaîne',oilL:3.5,visc:'0W-20',valves:12,vt:'dohc4',fs:'mpi',cr:10.5,blk:'alu',rpm:6000,ap:'oilL'},
 tsi10:{nom:'1.0 TSI 95',code:'EA211',fuel:'essence',n:3,lay:'I',ccm:999,bore:74.5,stroke:76.4,asp:'turbo',ch:95,nm:175,timing:'courroie',oilL:3.9,visc:'0W-20',valves:12,vt:'dohc4',fs:'di',cr:10.5,blk:'alu',rpm:6000,bar:.8,ap:'oilL'},
 m282:{nom:'1.3 turbo 163',code:'M282',fuel:'essence',n:4,lay:'I',ccm:1332,bore:72.2,stroke:81.3,asp:'turbo',ch:163,nm:250,timing:'chaîne',oilL:5.0,visc:'0W-30',valves:16,vt:'dohc4',fs:'di',cr:10.5,blk:'alu',rpm:6500,bar:1.1,ap:'oilL'},
 dci20:{nom:'2.0 dCi 145',code:'M9R',fuel:'diesel',n:4,lay:'I',ccm:1996,bore:84,stroke:90,asp:'turbo',ch:145,nm:360,timing:'chaîne',oilL:5.5,visc:'5W-30',valves:16,vt:'dohc4',fs:'cr',cr:15.6,blk:'alu',rpm:4600,bar:1.4,ap:'oilL'},
 f4_24:{nom:'2.4 flat-4 235',code:'FA24',fuel:'essence',n:4,lay:'F',ccm:2387,bore:94,stroke:86,asp:'atmo',ch:235,nm:250,timing:'chaîne',oilL:5.4,visc:'0W-20',valves:16,vt:'dohc4',fs:'dual',cr:12.5,blk:'alu',rpm:7400,ap:'oilL'},
 sky20:{nom:'2.0 atmo 184',code:'PE-VPR',fuel:'essence',n:4,lay:'I',ccm:1998,bore:83.5,stroke:91.2,asp:'atmo',ch:184,nm:205,timing:'chaîne',oilL:4.5,visc:'0W-20',valves:16,vt:'dohc4',fs:'dual',cr:13,blk:'alu',rpm:7000,ap:'oilL'},
 m3ev:{nom:'Propulsion électrique 208 kW',code:'RWD',fuel:'electrique',n:0,lay:'',ccm:0,bore:0,stroke:0,asp:'',ch:283,nm:420,timing:'',oilL:0,visc:'',valves:0,ap:''},
 e208ev:{nom:'Moteur électrique 100 kW',code:'EP6',fuel:'electrique',n:0,lay:'',ccm:0,bore:0,stroke:0,asp:'',ch:136,nm:260,timing:'',oilL:0,visc:'',valves:0,ap:''},
 springev:{nom:'Moteur électrique 33 kW',code:'MS',fuel:'electrique',n:0,lay:'',ccm:0,bore:0,stroke:0,asp:'',ch:45,nm:125,timing:'',oilL:0,visc:'',valves:0,ap:''},
 d4f75:{nom:'1.2 16V 75',code:'D4F',fuel:'essence',n:4,lay:'I',ccm:1149,bore:69,stroke:76.8,asp:'atmo',ch:75,nm:107,timing:'chaîne',oilL:3.5,visc:'5W-30',valves:16,vt:'sohc',fs:'mpi',cr:9.8,blk:'alu',rpm:6000,ap:'oilL'},
 asv:{nom:'1.9 TDI 110',code:'ASV',fuel:'diesel',n:4,lay:'I',ccm:1896,bore:79.5,stroke:95.5,asp:'turbo',ch:110,nm:235,rpmNm:1900,timing:'courroie',oilL:4.3,visc:'5W-40',valves:8,vt:'sohc',fs:'idi',cr:19.5,blk:'iron',rpm:4800,bar:1.0,inj:'pompe distributrice VP37 à gestion électronique',ap:'oilL'},
 zoe:{nom:'R135 électrique 100 kW',code:'R135',fuel:'electrique',n:0,lay:'',ccm:0,bore:0,stroke:0,asp:'',ch:136,nm:245,timing:'',oilL:0,visc:'',valves:0,ap:''}};
for(const k in ENG){ENG[k].id=k;ENG[k].diesel=ENG[k].fuel==='diesel';ENG[k].ev=ENG[k].fuel==='electrique';}

/* ═══════════ 2. Catalogue ═══════════ */
/* [id, cat, marque, modèle, génération, an début, an fin, carrosserie, kind, L, W, H, WB, masse, transmission, boîte, moteur, pneus, freins, options] */
const BR=(f,fd,r,rd)=>({f,fd,r,rd});
const RAW=[
['clio4','pop','Renault','Clio','IV',2012,2019,'hatch','citadine',4.062,1.732,1.448,2.589,1100,'fwd','man','k9k90','195/55 R16',BR('disc',280,'drum',203),{rim:'a5',ap:'mass,brk'}],
['p208','pop','Peugeot','208','I',2012,2019,'hatch','citadine',3.962,1.739,1.460,2.538,975,'fwd','man','eb2_82','185/65 R15',BR('disc',266,'drum',203),{rim:'steel',ap:'brk'}],
['p308','pop','Peugeot','308','II',2013,2021,'hatch','berline',4.253,1.804,1.457,2.620,1160,'fwd','man','eb2dt110','205/55 R16',BR('disc',283,'disc',268),{rim:'a10',ap:'mass,brk'}],
['c3','pop','Citroën','C3','II',2016,2023,'hatch','citadine',3.996,1.749,1.474,2.540,1000,'fwd','man','eb2_82pt','195/65 R15',BR('disc',266,'drum',203),{rim:'steel',ap:'mass,brk'}],
['sandero','pop','Dacia','Sandero','II',2012,2020,'hatch','citadine',4.068,1.733,1.518,2.589,1010,'fwd','man','h4bt90','185/65 R15',BR('disc',258,'drum',203),{rim:'steel',ap:'mass,brk'}],
['megane3','pop','Renault','Mégane','III',2008,2016,'hatch','berline',4.302,1.808,1.471,2.641,1300,'fwd','man','k9k110','205/55 R16',BR('disc',280,'disc',260),{rim:'a5',ap:'mass,brk'}],
['golf7','pop','Volkswagen','Golf','VII',2012,2019,'hatch','berline',4.255,1.799,1.452,2.637,1270,'fwd','man','tdi16','205/55 R16',BR('disc',288,'disc',253),{rim:'a5',ap:'mass,brk'}],
['yaris3','pop','Toyota','Yaris','III',2011,2020,'hatch','citadine',3.885,1.695,1.510,2.510,1010,'fwd','man','nr133','175/65 R15',BR('disc',255,'drum',200),{rim:'steel',ap:'mass,brk'}],
['fiesta7','pop','Ford','Fiesta','VII',2017,2023,'hatch','citadine',4.040,1.735,1.476,2.493,1100,'fwd','man','eco100','195/55 R16',BR('disc',278,'drum',203),{rim:'a5',ap:'mass,brk'}],
['corsa6','pop','Opel','Corsa','F',2019,2024,'hatch','citadine',4.060,1.765,1.433,2.538,1090,'fwd','man','eb2dt100','195/55 R16',BR('disc',266,'drum',203),{rim:'a5',ap:'mass,brk'}],
['kangoo2','pop','Renault','Kangoo','II',2008,2021,'van','utilitaire',4.213,1.829,1.834,2.697,1235,'fwd','man','k9k90','195/65 R15',BR('disc',280,'drum',228),{rim:'steel',ap:'mass,brk',gc:.16}],
['partner2','pop','Peugeot','Partner','II',2008,2018,'van','utilitaire',4.380,1.810,1.801,2.728,1330,'fwd','man','dv6','195/65 R15',BR('disc',283,'drum',228),{rim:'steel',ap:'mass,brk',gc:.16}],
['fiat500','pop','Fiat','500','II',2007,2024,'mini','citadine',3.546,1.627,1.488,2.300,865,'fwd','man','fire12','185/55 R15',BR('disc',240,'drum',185),{rim:'a5',ap:'mass,brk',doors:3}],
['p206','pop','Peugeot','206','',1998,2009,'hatch','citadine',3.835,1.652,1.432,2.443,1000,'fwd','man','dv4','185/60 R14',BR('disc',266,'drum',180),{rim:'steel',ap:'mass,brk',doors:3}],
['clio5','gen','Renault','Clio','V',2019,2025,'hatch','citadine',4.053,1.798,1.440,2.583,1100,'fwd','man','h4dt100','195/55 R16',BR('disc',280,'drum',203),{rim:'a10',ap:'mass,brk'}],
['captur2','gen','Renault','Captur','II',2019,2025,'suv','suv',4.227,1.797,1.576,2.639,1290,'fwd','man','h5ht140','215/60 R17',BR('disc',280,'disc',258),{rim:'a10',ap:'mass,brk',gc:.17}],
['p3008','gen','Peugeot','3008','II',2016,2024,'suv','suv',4.447,1.841,1.624,2.675,1400,'fwd','auto','dv5','225/55 R18',BR('disc',283,'disc',268),{rim:'a10',ap:'mass,brk',gc:.18}],
['focus4','gen','Ford','Focus','IV',2018,2025,'hatch','berline',4.378,1.825,1.454,2.700,1300,'fwd','man','eco125','215/50 R17',BR('disc',278,'disc',253),{rim:'a5',ap:'mass,brk'}],
['tiguan2','gen','Volkswagen','Tiguan','II',2016,2024,'suv','suv',4.486,1.839,1.675,2.681,1600,'fwd','dct','tdi20','215/65 R17',BR('disc',312,'disc',272),{rim:'a10',ap:'mass,brk',gc:.19}],
['octavia4','gen','Škoda','Octavia Combi','IV',2020,2025,'wagon','berline',4.689,1.829,1.468,2.686,1350,'fwd','dct','tsi15','205/55 R16',BR('disc',288,'disc',253),{rim:'a5',ap:'mass,brk'}],
['duster2','gen','Dacia','Duster','II',2018,2024,'suv','suv',4.341,1.804,1.693,2.676,1300,'fwd','man','k9k115','215/65 R16',BR('disc',280,'drum',228),{rim:'a5',ap:'mass,brk',gc:.21}],
['zoe','gen','Renault','Zoe','II',2019,2024,'hatch','citadine',4.087,1.787,1.562,2.588,1502,'fwd','ev','zoe','195/55 R16',BR('disc',280,'drum',228),{rim:'a5',ap:'mass,brk',gears:1}],
['berlingo3','gen','Citroën','Berlingo','III',2018,2025,'van','utilitaire',4.403,1.848,1.796,2.785,1400,'fwd','man','dv5','205/60 R16',BR('disc',283,'disc',268),{rim:'a5',ap:'mass,brk',gc:.17}],
['bmw320d','prem','BMW','Série 3','G20',2019,2025,'sedan','berline',4.709,1.827,1.435,2.851,1540,'rwd','auto','b47','225/50 R17',BR('vent',330,'vent',320),{rim:'a10',ap:'mass,brk',of:.88}],
['c220d','prem','Mercedes-Benz','Classe C','W205',2014,2021,'sedan','berline',4.686,1.810,1.442,2.840,1500,'rwd','auto','om651','225/50 R17',BR('vent',322,'vent',300),{rim:'a5',ap:'mass,brk',of:.86}],
['a4b9','prem','Audi','A4','B9',2015,2024,'sedan','berline',4.726,1.842,1.427,2.820,1420,'fwd','dct','ea888_190','225/50 R17',BR('vent',314,'vent',300),{rim:'a5',ap:'mass,brk',of:.9,ori:'L'}],
['xc60','prem','Volvo','XC60','II',2017,2025,'suv','suv',4.688,1.902,1.658,2.865,1800,'awd','auto','d4','235/60 R18',BR('vent',345,'vent',320),{rim:'a10',ap:'mass,brk',gc:.2,of:.9,ori:'T'}],
['a6c8','prem','Audi','A6','C8',2018,2025,'sedan','berline',4.939,1.886,1.457,2.924,1830,'awd','auto','v6tdi','245/45 R18',BR('vent',345,'vent',330),{rim:'a10',ap:'mass,brk',of:.95}],
['p911','sport','Porsche','911 Carrera','992',2019,2025,'rear','sport',4.519,1.852,1.298,2.450,1505,'rwd','dct','p911','235/40 R19',BR('vent',330,'vent',330),{rim:'a5',rimC:'graph',loc:'rear',ori:'L',tyreR:'295/35 R20',ap:'mass,brk',of:.78,gears:8}],
['a110','sport','Alpine','A110','',2017,2025,'mid','sport',4.178,1.798,1.252,2.419,1103,'rwd','dct','a110','205/40 R18',BR('vent',320,'vent',320),{rim:'a10',rimC:'graph',loc:'mid',ori:'T',tyreR:'235/40 R18',ap:'mass,brk',of:.78,doors:2,gears:7}],
['rs3','sport','Audi','RS3 Sportback','8Y',2021,2025,'hatch','sport',4.389,1.851,1.436,2.631,1575,'awd','dct','rs3','235/35 R19',BR('vent',375,'vent',310),{rim:'a5',rimC:'graph',ap:'mass,brk',gears:7}],
['m3g80','sport','BMW','M3','G80',2021,2025,'sedan','sport',4.794,1.903,1.433,2.857,1730,'rwd','man','s58','275/40 R18',BR('vent',380,'vent',370),{rim:'a5',rimC:'graph',ap:'mass,brk',of:.9,gears:6}],
['meganers','sport','Renault','Mégane RS','III',2009,2017,'coupe','sport',4.299,1.848,1.435,2.636,1387,'fwd','man','f4rt','235/40 R18',BR('vent',340,'vent',290),{rim:'a10',rimC:'graph',ap:'mass,brk',doors:3,gears:6}],
['golfgti','sport','Volkswagen','Golf GTI Performance','VII',2017,2020,'hatch','sport',4.268,1.799,1.442,2.631,1370,'fwd','man','ea888_245','225/40 R18',BR('vent',340,'vent',310),{rim:'a5',rimC:'graph',ap:'mass,brk',gears:6}],
['mustang','sport','Ford','Mustang GT','S550',2015,2023,'coupe','sport',4.784,1.916,1.381,2.720,1720,'rwd','man','coyote','255/40 R19',BR('vent',355,'vent',330),{rim:'a10',rimC:'graph',ap:'mass,brk',of:.95,doors:2,tyreR:'275/40 R19',gears:6}],
['cayman','sport','Porsche','718 Cayman','982',2016,2025,'mid','sport',4.379,1.801,1.295,2.475,1335,'rwd','man','cay718','235/45 R18',BR('vent',330,'vent',299),{rim:'a5',rimC:'graph',loc:'mid',ori:'L',tyreR:'265/45 R18',ap:'mass,brk',of:.8,doors:2,gears:6}],
['gryaris','sport','Toyota','GR Yaris','',2020,2025,'hatch','sport',3.995,1.805,1.455,2.558,1280,'awd','man','gr16','225/40 R18',BR('vent',356,'vent',297),{rim:'a5',rimC:'graph',ap:'mass,brk',doors:3,gears:6}],
['huracan','sport','Lamborghini','Huracán','LP610-4',2014,2019,'mid','sport',4.459,1.924,1.165,2.620,1422,'awd','dct','v10','245/30 R20',BR('vent',380,'vent',356),{rim:'a10',rimC:'graph',loc:'mid',ori:'L',tyreR:'305/30 R20',ap:'mass,brk',of:.82,doors:2,gears:7}],
/* ── ajouts de la concession (js/42d) : voitures récentes inspirées de modèles réels, cotes officielles ── */
['c1','pop','Citroën','C1','II',2014,2022,'mini','citadine',3.466,1.615,1.460,2.340,840,'fwd','man','vti68','165/60 R15',BR('disc',247,'drum',180),{rim:'steel',ap:'mass,brk',doors:5}],
['spring','pop','Dacia','Spring','',2021,2025,'mini','citadine',3.734,1.622,1.516,2.423,985,'fwd','ev','springev','165/70 R14',BR('disc',240,'drum',180),{rim:'steel',ap:'mass,brk',gears:1,gc:.15,doors:5}],
['fabia4','pop','Škoda','Fabia','IV',2021,2025,'hatch','citadine',4.108,1.780,1.460,2.564,1090,'fwd','man','tsi10','185/65 R15',BR('disc',256,'drum',203),{rim:'steel',ap:'mass,brk'}],
['jogger','pop','Dacia','Jogger','',2022,2025,'wagon','berline',4.547,1.784,1.680,2.897,1250,'fwd','man','tsi10','205/60 R16',BR('disc',280,'drum',228),{rim:'a5',ap:'mass,brk',gc:.17}],
['polo6','gen','Volkswagen','Polo','VI',2017,2025,'hatch','citadine',4.053,1.751,1.461,2.548,1160,'fwd','man','tsi10','195/55 R16',BR('disc',276,'disc',232),{rim:'a5',ap:'mass,brk'}],
['p2008','gen','Peugeot','2008','II',2019,2025,'suv','suv',4.300,1.770,1.550,2.605,1250,'fwd','man','eb2dt110','205/60 R16',BR('disc',283,'disc',268),{rim:'a5',ap:'mass,brk',gc:.17}],
['qashqai3','gen','Nissan','Qashqai','III',2021,2025,'suv','suv',4.425,1.838,1.625,2.666,1430,'fwd','man','h5ht140','215/60 R17',BR('disc',296,'disc',292),{rim:'a10',ap:'mass,brk',gc:.18}],
['e208','gen','Peugeot','e-208','',2019,2025,'hatch','citadine',4.055,1.745,1.430,2.540,1530,'fwd','ev','e208ev','205/45 R17',BR('disc',283,'disc',268),{rim:'a5',ap:'mass,brk',gears:1}],
['p508','gen','Peugeot','508','II',2018,2025,'sedan','berline',4.750,1.859,1.403,2.793,1450,'fwd','auto','dv5','225/45 R17',BR('vent',330,'disc',290),{rim:'a10',ap:'mass,brk'}],
['trafic3','gen','Renault','Trafic','III',2014,2025,'van','utilitaire',5.080,1.956,1.971,3.098,1800,'fwd','man','dci20','215/65 R16',BR('disc',300,'disc',280),{rim:'steel',ap:'mass,brk',gc:.17,of:.91}],
['classea','prem','Mercedes-Benz','Classe A','W177',2018,2025,'hatch','berline',4.419,1.796,1.440,2.729,1385,'fwd','dct','m282','225/45 R17',BR('vent',312,'disc',290),{rim:'a10',ap:'mass,brk'}],
['a3_8y','prem','Audi','A3 Sportback','8Y',2020,2025,'hatch','berline',4.343,1.816,1.425,2.636,1350,'fwd','dct','tsi15','225/45 R17',BR('vent',312,'disc',272),{rim:'a10',ap:'mass,brk'}],
['model3','prem','Tesla','Model 3','',2019,2025,'sedan','berline',4.694,1.849,1.443,2.875,1800,'rwd','ev','m3ev','235/45 R18',BR('vent',320,'vent',325),{rim:'a10',ap:'mass,brk',gears:1,of:.9}],
['mx5nd','sport','Mazda','MX-5','ND',2015,2025,'coupe','sport',3.915,1.735,1.235,2.310,1060,'rwd','man','sky20','205/45 R17',BR('vent',280,'disc',280),{rim:'a10',rimC:'graph',ap:'mass,brk',doors:2,gears:6}],
['gr86','sport','Toyota','GR86','',2021,2025,'coupe','sport',4.265,1.775,1.310,2.575,1270,'rwd','man','f4_24','215/45 R17',BR('vent',294,'vent',290),{rim:'a5',rimC:'graph',ap:'mass,brk',doors:2,gears:6,of:.96}],
['golf4','pop','Volkswagen','Golf','IV',1998,2003,'hatch','berline',4.149,1.735,1.444,2.511,1250,'fwd','man','asv','195/65 R15',BR('vent',280,'disc',232),{rim:'steel',ap:'mass,brk,rapports',gears:5}],
['twingo2','pop','Renault','Twingo','II',2007,2014,'mini','citadine',3.687,1.654,1.470,2.367,960,'fwd','man','d4f75','165/65 R14',BR('disc',258,'drum',180),{rim:'steel',ap:'mass,brk'}],
['p301','pop','Peugeot','301','',2012,2022,'sedan','berline',4.442,1.748,1.466,2.652,1070,'fwd','man','eb2_82pt','185/65 R15',BR('disc',266,'drum',203),{rim:'steel',ap:'mass,brk'}],
['logan3','pop','Dacia','Logan','III',2021,2025,'sedan','berline',4.396,1.848,1.499,2.639,1030,'fwd','man','h4bt90','185/65 R15',BR('disc',258,'drum',203),{rim:'steel',ap:'mass,brk,dim'}],
['passat8','gen','Volkswagen','Passat','B8',2014,2023,'sedan','berline',4.767,1.832,1.456,2.791,1500,'fwd','dct','tdi20','215/55 R17',BR('vent',312,'disc',272),{rim:'a5',ap:'mass,brk'}],
['passat8sw','gen','Volkswagen','Passat Variant','B8',2014,2023,'wagon','berline',4.767,1.832,1.516,2.791,1560,'fwd','dct','tdi20','215/55 R17',BR('vent',312,'disc',272),{rim:'a5',ap:'mass,brk'}],
['bmw520d','prem','BMW','Série 5','G30',2017,2023,'sedan','berline',4.936,1.868,1.466,2.975,1700,'rwd','auto','b47','225/55 R17',BR('vent',348,'vent',330),{rim:'a10',ap:'mass,brk',of:.95}],
['bmw520dt','prem','BMW','Série 5 Touring','G31',2017,2023,'wagon','berline',4.943,1.868,1.498,2.975,1780,'rwd','auto','b47','225/55 R17',BR('vent',348,'vent',330),{rim:'a10',ap:'mass,brk',of:.95}],
['classe_e','prem','Mercedes-Benz','Classe E','W213',2016,2023,'sedan','berline',4.923,1.852,1.468,2.939,1750,'rwd','auto','om651','225/55 R17',BR('vent',345,'vent',320),{rim:'a5',ap:'mass,brk',of:.95}],
['classe_e_break','prem','Mercedes-Benz','Classe E Break','S213',2016,2023,'wagon','berline',4.933,1.852,1.465,2.939,1800,'rwd','auto','om651','225/55 R17',BR('vent',345,'vent',320),{rim:'a5',ap:'mass,brk',of:.95}],
['serie7','prem','BMW','Série 7','G11',2015,2022,'sedan','berline',5.098,1.902,1.467,3.070,1950,'rwd','auto','v6tdi','245/50 R18',BR('vent',374,'vent',345),{rim:'a10',ap:'mass,brk',of:1.0}],
['classe_s','prem','Mercedes-Benz','Classe S','W222',2013,2020,'sedan','berline',5.116,1.899,1.496,3.035,1990,'rwd','auto','v6tdi','245/50 R18',BR('vent',360,'vent',345),{rim:'a5',ap:'mass,brk',of:1.0}],
['a8d5','prem','Audi','A8','D5',2017,2025,'sedan','berline',5.172,1.945,1.473,2.998,2050,'awd','auto','v6tdi','255/45 R19',BR('vent',375,'vent',350),{rim:'a10',ap:'mass,brk',of:1.05}]];
const COLS_CAT={pop:[0xb03030,0x2f5da8,0xd4d4d0,0x2a2a2e,0x3f8a4a,0x7a7f88,0xc86a1c,0xc4c4c0,0x6a3a8a],gen:[0xd8d8d4,0x2a2a2e,0x3d6fb4,0x8a1f2c,0x7a7f88,0xd8d8d0,0x2f5d3a,0xc86a1c],
 prem:[0x15161a,0xd0d0cc,0x5a6068,0x1b2e4f,0x7c7f86,0x4a1f28,0xc9c4b4],sport:[0xc4281c,0xe0b81c,0x1b4fa8,0x15161a,0xd0d0cc,0x3d7f3a,0xe86a1c,0x7a1c8a]};
const CARS=[],BY={};
for(const r of RAW){
 const o=r[19]||{},e=ENG[r[16]];
 const ap=[o.ap||'',e.ap||''].filter(Boolean).join(',');
 const c={id:r[0],cat:r[1],mk:r[2],mo:r[3],gen:r[4],y0:r[5],y1:r[6],body:r[7],kind:r[8],L:r[9],W:r[10],H:r[11],WB:r[12],mass:r[13],drive:r[14],gb:r[15],eng:e,tyre:r[17],brk:r[18],
  doors:o.doors||(r[7]==='coupe'||r[7]==='mid'?2:r[7]==='van'?4:5),rim:o.rim||'a5',rimC:o.rimC||'silver',loc:o.loc||'front',ori:o.ori||(r[14]==='fwd'?'T':'L'),tyreR:o.tyreR||r[17],gc:o.gc||(r[8]==='sport'?.11:r[8]==='suv'?.18:.14),
  of:o.of||0,ev:!!e.ev,gears:o.gears||(r[15]==='auto'?8:r[15]==='dct'?7:r[15]==='ev'?1:(r[16]==='k9k90'||r[16]==='eb2_82'||r[16]==='eb2_82pt'||r[16]==='dv4')?5:6),ap:ap,approx:!!ap};
 if(!c.of) c.of=(c.L-c.WB)*.52;
 if(c.ev) c.ori='T';
 CARS.push(c);BY[c.id]=c;}
/* porte-à-faux avant réels (m, nez → axe des roues avant) des modèles les plus vus : chaque voiture a ses proportions,
   au lieu d'une répartition commune (52 % du porte-à-faux total à l'avant) */
const PAF_AV={golf4:.88,p206:.80,p208:.82,clio4:.84,clio5:.84,golf7:.87,p308:.86,c3:.80,sandero:.82,twingo2:.70,megane3:.89,logan3:.84,
 captur2:.86,p3008:.92,classe_s:.96,a110:.87,p508:.89,bmw520d:.86,classe_e:.87};
for(const id in PAF_AV) if(BY[id]) BY[id].of=PAF_AV[id];
/* étagement réel de la boîte (rapports, puis pont) quand il est connu : js/40m s'en sert au lieu d'un étagement calculé.
   Golf IV 1.9 TDI 110 : boîte 02J à 5 rapports (valeurs approchées, ap:'rapports'). */
const ETAGEMENT={golf4:{rapports:[3.78,2.12,1.36,.97,.76],pont:3.39}};
for(const id in ETAGEMENT) if(BY[id]) Object.assign(BY[id],ETAGEMENT[id]);
const POOL={garage1:'pop',garage2:'gen',garage3:'prem',garage4:'sport',cour:'pop'};
const GET=id=>typeof id==='string'?BY[id]||null:id||null;
const byCat=cat=>CARS.filter(c=>c.cat===cat);
const pool=z=>byCat(POOL[z]||z);
function pick(a,o){
 o=o||{};const r=o.rnd||rndf;let l=CARS;
 if(typeof a==='string'){l=POOL[a]||['pop','gen','prem','sport'].includes(a)?pool(a):CARS.filter(c=>c.kind===a);if(!l.length) l=CARS;}
 else if(Array.isArray(a)) l=a;
 if(o.need&&o.need.length){const f=l.filter(c=>o.need.every(p=>applies(c,p)));l=f.length?f:CARS.filter(c=>o.need.every(p=>applies(c,p)));}
 if(o.not){const f=l.filter(c=>!o.not.includes(c.id));if(f.length) l=f;}
 return l[Math.floor(r()*l.length)];}
const fullName=c=>`${c.mo}${c.gen?' '+c.gen:''}`;
const label=(c,o)=>{c=GET(c);o=o||{};let s=`${c.mk} ${fullName(c)} ${c.eng.nom}`;if(o.year) s+=' · '+o.year;if(o.km!=null) s+=' · '+(typeof nf==='function'?nf(o.km):o.km)+' km';return s;};
const tuple=c=>{c=GET(c);return [c.mk,`${fullName(c)} ${c.eng.nom}`,c.kind,c.id];};

/* ═══════════ 3. Conversion vers l'état de conception `S` ═══════════ */
const cfgOf=e=>e.lay==='I'?'I'+e.n:e.lay==='F'?'F'+e.n:'V'+e.n;
function toS(car){
 car=GET(car);if(!car||car.ev) return null;
 const e=car.eng,diesel=e.diesel,cfg=cfgOf(e),turbo=e.asp!=='atmo',sport=car.cat==='sport';
 const base=(typeof DEF!=='undefined')?DEF:{};
 const rim=parseInt((car.tyre.match(/R(\d+)/)||[0,16])[1],10);
 return Object.assign({},base,{
  name:`${car.mk} ${car.mo}`,config:cfg,bore:e.bore,stroke:e.stroke,vAngle:(e.lay==='V'&&e.ang&&typeof CFG!=='undefined'&&CFG[cfg]&&CFG[cfg].ang!==e.ang)?e.ang:0,
  blockMat:e.blk||'alu',headMat:'alu',internals:sport?'forged':'cast',valvetrain:e.vt||'dohc4',timing:e.timing==='courroie'?'belt':'chain',cam:diesel?20:sport?55:32,
  vvt:!diesel,vvl:false,limiter:e.rpm||6500,fuelSys:e.fs||(diesel?'cr':'mpi'),fuel:diesel?'diesel':(sport?'sp98':'sp95'),cr:e.cr||(diesel?16:10.5),lambda:diesel?1:.95,
  aspiration:e.asp==='biturbo'?'biturbo':turbo?'turbo':'na',boost:e.bar||(turbo?.9:0),turboSize:diesel?34:sport?40:30,intercooler:turbo?'air':'none',turboType:diesel?'vgt':'wg',
  manifold:sport?'tub':'cast',cat:(!diesel&&(e.fs==='di'||e.fs==='dual'))?'gpf':'tri',muffler:sport?'sport':'std',oilGrade:/^0W-?20$/i.test(e.visc)?'0w20':/40$/.test(e.visc)?'5w40':'5w30',
  sump:'wet',liner:diesel?'cast':'alusil',intake:sport?'vario':'std',
  gearbox:car.gb==='auto'?'auto':car.gb==='dct'?'dct':'man',gears:car.gears||6,drive:car.drive,enginePos:car.loc==='front'?(car.ori==='T'?'FT':'FL'):car.loc==='mid'?'MR':'RR',
  body:car.kind==='sport'?(car.loc==='front'?'coupe':'supercar'):car.kind==='suv'?'suv':car.kind==='citadine'?'citadine':car.body==='wagon'?'break':'berline',
  seats:car.doors===2?2:5,rim:rim,tireW:parseInt(car.tyre,10),profile:parseInt(car.tyre.split('/')[1],10)});}
/* calcule le moteur du jeu avec cet état, sans rien modifier de l'état courant */
function checkS(car){
 car=GET(car);const s=toS(car);if(!s) return {ok:true,ev:true};
 const keep=Object.assign({},S),ek=M.E,ck=M.C;
 try{
  Object.assign(S,s);sanitize();
  if(!S.injSize||!S.ecuIdle){const E0=computeEngine(Object.assign({},S,{injSize:1e6,ecuIdle:0,fuelPress:3}));S.injSize=clamp(Math.round(E0.injNeed*1.25/10)*10,60,3000);S.ecuIdle=E0.idle0;}
  const E=computeEngine(S);
  const ok=!!(E&&isFinite(E.peakP)&&isFinite(E.L)&&E.c&&E.c.n===car.eng.n&&Math.abs(E.L*1000-car.eng.ccm)<car.eng.ccm*.02);
  return {ok,E:{P:E.peakP,L:E.L,n:E.c.n,full:E.c.full},S:Object.assign({},S)};
 }catch(err){return {ok:false,err:String(err&&err.message||err)};}
 finally{for(const k in S) if(!(k in keep)) delete S[k];Object.assign(S,keep);M.E=ek;M.C=ck;}}

/* ═══════════ 4. Pièces selon la voiture ═══════════ */
function applies(car,id){
 car=GET(car);if(!car) return true;const e=car.eng;
 if(car.ev) return !['huile','filtre_huile','filtre_air','bougies','courroie_acc','courroie_dist','embrayage','alternateur','demarreur','injecteurs','sonde_lambda'].includes(id);
 if(id==='courroie_dist') return e.timing==='courroie';
 if(id==='embrayage') return car.gb==='man';
 return true;}
const fm=x=>String(Math.round(x*100)/100).replace('.',',');
function partName(car,id){
 car=GET(car);if(!car) return null;const e=car.eng,b=car.brk;
 switch(id){
  case 'huile': return car.ev?null:`Huile moteur ${e.visc} (${fm(e.oilL)} l)`;
  case 'bougies': return e.diesel?`Bougies de préchauffage (×${e.n})`:`Bougies d'allumage (×${e.n})`;
  case 'courroie_dist': return e.wet?"Kit de distribution (courroie à bain d'huile)":'Kit de distribution (courroie)';
  case 'pneus': return car.tyreR&&car.tyreR!==car.tyre?`Pneus ${car.tyre} AV / ${car.tyreR} AR (×4)`:`Pneus ${car.tyre} (×4)`;
  case 'plaq_ar': return b.r==='drum'?'Garnitures de frein arrière (mâchoires)':'Plaquettes arrière';
  case 'disq_ar': return b.r==='drum'?'Tambours de frein arrière':`Disques arrière (Ø ${b.rd} mm)`;
  case 'disq_av': return `Disques avant (Ø ${b.fd} mm)`;
  case 'injecteurs': return `Injecteurs (×${e.n})`;
  case 'huile_boite':{const sp=typeof MWBOX!=='undefined'?MWBOX.specOf(car):null;return sp?`Huile de boîte ${sp.huile} (${fm(sp.vidL)} l)`:null;}
  case 'filtre_boite': return 'Filtre et joint de carter de boîte automatique';
 }
 return null;}
function partPrice(car,id,base){
 car=GET(car);if(!car) return base;const e=car.eng,b=car.brk;let f=1;
 switch(id){
  case 'huile': f=e.oilL/5;break;
  case 'pneus':{const m=t=>{const w=parseInt(t,10),rm=+(t.match(/R(\d+)/)||[0,16])[1];return (w/195)*Math.pow(rm/16,1.4);};f=clamp((m(car.tyre)+m(car.tyreR||car.tyre))/2,.6,3.4);break;}
  case 'plaq_av': case 'disq_av': f=Math.pow(b.fd/280,1.6);break;
  case 'plaq_ar': case 'disq_ar': f=Math.pow(b.rd/260,1.6)*(b.r==='drum'?.8:1);break;
  case 'bougies': f=e.n/4*(e.diesel?1.3:1);break;
  case 'injecteurs': f=e.n/4*(e.diesel?1.6:1);break;
  case 'huile_boite':{const sp=typeof MWBOX!=='undefined'?MWBOX.specOf(car):null;f=sp?clamp(sp.vidL/2,.8,3.2)*(sp.type==='auto'||sp.fam==='dctHum'?1.6:1):1;break;}
  case 'courroie_dist': f=(1+.12*(e.n-4))*(e.wet?1.3:1);break;
  case 'embrayage': f=clamp(e.nm/250,.8,2.6);break;
  case 'amort': f=Math.pow(car.mass/1300,.8);break;
  case 'batterie': f=car.ev?.8:(e.ccm>3000?1.5:1);break;
  case 'filtre_huile': f=e.n>=6?1.3:1;break;
 }
 return base*f;}

/* ═══════════ 5. Géométrie : outils ═══════════ */
const {V3,sstep,tf,bxg,cyg,cyx,cyz,merge,loft,curveFn}=MWBODY.tools;   /* outils de géométrie : js/44b-meca-carrosserie.js */
/* idem, avec couleur par sommet : list = [{g, color (hex), rough, metal}] ; regroupe par classe de rugosité et de métal, d'où très peu de maillages */
/* groupes de pièces regroupés par rugosité / métal ; seul=true : un seul lot (petites pièces amovibles : un appel de dessin au lieu de plusieurs) */
function mergeVC(list,mul,seul){
 const cls=new Map(),c=new T.Color();
 for(const it of list){
  const r=it.rough==null?.6:it.rough,m=it.metal||0,rk=seul?.6:r<.5?.5:r<.7?.6:.8,mk=seul?.08:m>=.6?.2:m>=.3?.1:.02,key=rk+'|'+mk;
  let b=cls.get(key);if(!b){b={rough:rk,metal:mk,list:[]};cls.set(key,b);}
  const g=it.g,n=g.attributes.position.count,col=new Float32Array(n*3);c.setHex(it.color).multiplyScalar(mul||1);
  for(let i=0;i<n;i++){col[3*i]=c.r;col[3*i+1]=c.g;col[3*i+2]=c.b;}
  g.setAttribute('color',new T.BufferAttribute(col,3));b.list.push(g);}
 const out=[];
 for(const b of cls.values()){
  const pos=[],nor=[],cl=[],idx=[];let off=0;
  for(const g of b.list){const p=g.attributes.position.array,n=g.attributes.normal?g.attributes.normal.array:null,cc=g.attributes.color.array,cnt=g.attributes.position.count;
   for(let i=0;i<p.length;i++){pos.push(p[i]);nor.push(n?n[i]:0);cl.push(cc[i]);}
   if(g.index){const a=g.index.array;for(let i=0;i<a.length;i++) idx.push(a[i]+off);}else for(let i=0;i<cnt;i++) idx.push(off+i);
   off+=cnt;g.dispose();}
  const o=new T.BufferGeometry();o.setAttribute('position',new T.Float32BufferAttribute(pos,3));o.setAttribute('normal',new T.Float32BufferAttribute(nor,3));o.setAttribute('color',new T.Float32BufferAttribute(cl,3));
  o.setIndex(new T.BufferAttribute(off>65000?new Uint32Array(idx):new Uint16Array(idx),1));out.push({g:o,color:0xffffff,rough:b.rough,metal:b.metal,vc:true});}
 return out;}
function parseTyre(s){
 const m=s.match(/(\d+)\/(\d+)\s*R(\d+)/),w=+m[1]/1000,a=+m[2],rim=+m[3],rimR=rim*.0254/2,rt=rimR+w*a/100;
 return {w,a,rim,rimR,rt};}

/* matériaux partagés */
const MT=new Map();
function mat(key,mk){let m=MT.get(key);if(!m){m=mk();MT.set(key,m);}return m;}
/* une peinture blanche réelle réfléchit environ 85 % : on plafonne la clarté pour ne pas saturer sous la baladeuse */
/* teinte sRGB (nuancier) → valeur linéaire attendue par le rendu */
const lin=c=>new T.Color(c).convertSRGBToLinear();
const softPaint=c=>{const r=c>>16&255,g=c>>8&255,b=c&255,mx=Math.max(r,g,b);if(mx<=222) return c;const k=222/mx;return (Math.round(r*k)<<16)|(Math.round(g*k)<<8)|Math.round(b*k);};
/* ciel et sol peints sur 6 petites faces : carte d'environnement unique, partagée par toutes les voitures (reflets de la peinture et des vitres) */
function envCube(){
 return mat('env',()=>{
  const faces=[];
  for(let i=0;i<6;i++){
   const cv=document.createElement('canvas');cv.width=cv.height=32;const x=cv.getContext('2d'),gr=x.createLinearGradient(0,0,0,32);
   if(i===2){gr.addColorStop(0,'#5d84b2');gr.addColorStop(1,'#8fb0d2');}            /* dessus : ciel */
   else if(i===3){gr.addColorStop(0,'#2e2c2a');gr.addColorStop(1,'#3d3b38');}       /* dessous : sol */
   else{gr.addColorStop(0,'#6f96c4');gr.addColorStop(.46,'#c4d0da');gr.addColorStop(.54,'#4a4743');gr.addColorStop(1,'#2e2c2a');}   /* côtés : ciel, horizon, sol */
   x.fillStyle=gr;x.fillRect(0,0,32,32);faces.push(cv);}
  const t=new T.CubeTexture(faces);t.needsUpdate=true;return t;});}
/* peinture vernie : la teinte du nuancier est en sRGB, le rendu calcule en linéaire (sortie sRGB) : sans conversion, un rouge
   sombre ressort rose pâle. Reflet net du ciel (vernis), éclat serré. */
/* Deux matières dans un seul maillage (un appel de dessin de moins par voiture) : les sommets dont l'attribut aMix vaut 1 prennent
   la couleur `col2` et l'éclat `emi2` au lieu de ceux du matériau. Phares + chromes, feux arrière + clignotants. Le matériau garde
   sa couleur propre (le tuning, js/58, retrouve phares et feux par leur couleur et peut les remplacer). */
function seconde(m,col2,emi2){
 const u={uCol2:{value:new T.Color(col2)},uEmi2:{value:new T.Color(emi2)}};
 m.userData.emi2=new T.Color(emi2);
 m.onBeforeCompile=sh=>{
  sh.uniforms.uCol2=u.uCol2;sh.uniforms.uEmi2=u.uEmi2;
  u.uEmi2.value.copy(m.userData.emi2).multiplyScalar(m.emissiveIntensity);
  m.userData.u=u;
  sh.vertexShader='attribute float aMix;\nvarying float vMix;\n'+sh.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvMix=aMix;');
  sh.fragmentShader='uniform vec3 uCol2;\nuniform vec3 uEmi2;\nvarying float vMix;\n'+sh.fragmentShader
   .replace('vec4 diffuseColor = vec4( diffuse, opacity );','vec4 diffuseColor = vec4( mix( diffuse, uCol2, vMix ), opacity );')
   .replace('vec3 totalEmissiveRadiance = emissive;','vec3 totalEmissiveRadiance = mix( emissive, uEmi2, vMix );');
 };
 m.customProgramCacheKey=()=>'seconde';
 return m;
}
/* fond deux géométries (la seconde reçoit aMix = 1) */
function fondre(a,b){
 const na=a.attributes.position.count,g=merge([a,b]),n=g.attributes.position.count,mix=new Float32Array(n);
 for(let i=na;i<n;i++) mix[i]=1;
 g.setAttribute('aMix',new T.BufferAttribute(mix,1));
 return g;
}
const paintMat=c=>mat('p'+c,()=>new T.MeshPhongMaterial({envMap:envCube(),reflectivity:.14,combine:T.MixOperation,
 color:new T.Color(softPaint(c)).convertSRGBToLinear().multiplyScalar(1.1),shininess:140,specular:0x7a7a7a,side:T.DoubleSide}));
const MATS={
 glass:()=>mat('glass',()=>new T.MeshPhongMaterial({envMap:envCube(),reflectivity:.26,combine:T.MixOperation,color:0x020406,shininess:180,specular:0x8899aa,transparent:true,opacity:.9,depthWrite:false,side:T.DoubleSide,polygonOffset:true,polygonOffsetFactor:-4,polygonOffsetUnits:-4})),
 dark:()=>mat('dark',()=>new T.MeshLambertMaterial({color:0x17181b,side:T.DoubleSide})),
 trim:()=>mat('trim',()=>new T.MeshPhongMaterial({color:lin(0x2a2c30),shininess:30,specular:0x262626,side:T.DoubleSide})),
 chrome:()=>mat('chrome',()=>new T.MeshPhongMaterial({envMap:envCube(),reflectivity:.6,combine:T.MixOperation,color:lin(0x9ea4ac),shininess:120,specular:0xeeeeee})),
 rubber:()=>mat('rubber',()=>new T.MeshPhongMaterial({color:lin(0x232427),shininess:12,specular:0x161616})),
 alu:()=>mat('alu',()=>new T.MeshPhongMaterial({envMap:envCube(),reflectivity:.3,combine:T.MixOperation,color:lin(0xb4b9c0),shininess:110,specular:0xbbbbbb,side:T.DoubleSide})),
 graph:()=>mat('graph',()=>new T.MeshPhongMaterial({color:lin(0x4a4d53),shininess:70,specular:0x666666,side:T.DoubleSide})),
 steelw:()=>mat('steelw',()=>new T.MeshPhongMaterial({envMap:envCube(),reflectivity:.22,combine:T.MixOperation,color:lin(0x8e949c),shininess:60,specular:0x777777,side:T.DoubleSide})),
 disc:()=>mat('disc',()=>new T.MeshPhongMaterial({color:0xa4aab2,shininess:95,specular:0xbbbbbb})),
 drum:()=>mat('drum',()=>new T.MeshLambertMaterial({color:0x6a5f55})),
 caliperD:()=>mat('calD',()=>new T.MeshPhongMaterial({color:0x55585d,shininess:40,specular:0x444444})),
 caliperB:()=>mat('calB',()=>new T.MeshPhongMaterial({color:0x2a2c30,shininess:60,specular:0x444444})),
 caliperR:()=>mat('calR',()=>new T.MeshLambertMaterial({color:0xc0201c})),
 under:()=>mat('under',()=>new T.MeshLambertMaterial({color:0x5b564f,side:T.DoubleSide})),
 sub:()=>mat('sub',()=>new T.MeshPhongMaterial({color:0x26282d,shininess:35,specular:0x2a2a2a,side:T.DoubleSide})),
 steel:()=>mat('steel',()=>new T.MeshPhongMaterial({color:0x80868e,shininess:55,specular:0x555555})),
 head:()=>mat('head',()=>{const m=new T.MeshPhongMaterial({color:0xdfe7ee,shininess:100,specular:0xffffff,emissive:0xfff3c8,envMap:envCube(),
  reflectivity:.3,combine:T.MixOperation});m.emissiveIntensity=.12;return seconde(m,lin(0x9ea4ac),0x000000);}),
 tail:()=>mat('tail',()=>{const m=new T.MeshPhongMaterial({color:0x9a1018,shininess:80,specular:0x886666,emissive:0xff2020});m.emissiveIntensity=.2;
  return seconde(m,new T.Color(0xd98a10),0xffa000);}),
 amber:()=>mat('amber',()=>{const m=new T.MeshPhongMaterial({color:0xd98a10,shininess:60,emissive:0xffa000});m.emissiveIntensity=.15;return m;}),
 inter:()=>mat('inter',()=>new T.MeshLambertMaterial({color:lin(0x3e3b37),side:T.DoubleSide})),
 hoodUnder:()=>mat('hoodU',()=>new T.MeshLambertMaterial({color:0x4b4f56,emissive:0x0c0d0f,side:T.DoubleSide})),
 cast:()=>mat('cast',()=>new T.MeshPhongMaterial({color:0xaeb4bb,shininess:60,specular:0x777777})),
 exh:()=>mat('exh',()=>new T.MeshPhongMaterial({color:0x8a5a3c,shininess:25,specular:0x2a2a2a}))};
/* éclairage de nuit : les feux sont émissifs quand il fait nuit */
let nightOn=null;
function setNight(n){if(n===nightOn) return;nightOn=n;
 for(const m of MT.values()){if(m&&m.isMaterial&&m.envMap){if(m.userData.refl0==null) m.userData.refl0=m.reflectivity;m.reflectivity=m.userData.refl0*(n?.2:1);}}   /* la nuit, le ciel ne se reflète presque plus */
 const h=MATS.head(),t=MATS.tail(),a=MATS.amber();h.emissiveIntensity=n?.95:.12;t.emissiveIntensity=n?.7:.2;a.emissiveIntensity=n?.3:.15;
 for(const m of [h,t]) if(m.userData.u) m.userData.u.uEmi2.value.copy(m.userData.emi2).multiplyScalar(m.emissiveIntensity*(m===t?.5:1));}

/* ═══════════ 6. Roues, freins ═══════════ */
const GEO={};
/* rayon de jante effilé (large côté bord, fin côté moyeu), légèrement bombé : de r0 à r1 dans le plan de la jante (axe de la roue = y) */
function rayonJante(r0,r1,w0,w1,ep,y0,y1,angle){
 const d=V3(Math.cos(angle),0,Math.sin(angle)),t=V3(-Math.sin(angle),0,Math.cos(angle));
 const c=[];
 for(const [r,w,y] of [[r0,w0,y0],[r1,w1,y1]]){
  for(const sw of [-1,1]) for(const se of [-1,1]){
   c.push(d.clone().multiplyScalar(r).addScaledVector(t,sw*w/2).add(V3(0,y+se*ep/2,0)));
  }
 }
 const pos=[];
 for(const p of c) pos.push(p.x,p.y,p.z);
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 g.setIndex([0,1,3,0,3,2,4,6,7,4,7,5,0,4,5,0,5,1,2,3,7,2,7,6,0,2,6,0,6,4,1,5,7,1,7,3]);
 g.computeVertexNormals();
 return g;
}
/* dessins de jante : nombre de rayons, largeurs au moyeu et au bord, épaisseur, jumelage (paires de rayons), maillage */
const JANTES={
 enjo:{n:14,w0:.02,w1:.034,ep:.012},
 a5:{n:5,w0:.05,w1:.085,ep:.026},
 a7:{n:7,w0:.036,w1:.058,ep:.024},
 a10:{n:10,w0:.022,w1:.034,ep:.022,fin:true},
 tw5:{n:5,w0:.02,w1:.03,ep:.024,paire:.13},
 mesh:{n:18,w0:.013,w1:.016,ep:.018,anneau:true},
};
function rayons(parts,style,R,hubR,yo){
 const J=JANTES[style]||JANTES.a5;
 for(let i=0;i<J.n;i++){
  const a=i/J.n*TAU;
  const angles=J.paire?[a-J.paire,a+J.paire]:[a];
  for(const an of angles) parts.push(rayonJante(hubR,R*.96,J.w0,J.w1,J.ep,yo+.012,yo-.006,an));
  if(J.fin) parts.push(rayonJante(hubR+.01,R*.9,.012,.014,.012,yo+.006,yo-.012,a+TAU/(2*J.n)));
 }
 if(J.anneau) parts.push(cyg(R*.62,R*.62,.014,32,0,yo-.004,0));
 if(J.paire) parts.push(cyg(hubR+.03,hubR+.03,.02,24,0,yo+.004,0));
}
/* pneu : flanc arrondi, épaulement, deux sillons de bande de roulement */
function pneu(t,w,rimR){
 const P=(r,y)=>new T.Vector2(r,y),{rt}=t,sw=rt-rimR;
 const prof=[P(rimR+.002,-w*.36),P(rimR+sw*.2,-w*.485),P(rimR+sw*.5,-w*.514),P(rimR+sw*.54,-w*.5195),P(rimR+sw*.66,-w*.5195),P(rimR+sw*.7,-w*.514),P(rt-.022,-w*.47),P(rt-.007,-w*.41),P(rt-.0015,-w*.34),
  P(rt,-w*.3),P(rt,-w*.12),P(rt-.0035,-w*.1),P(rt-.0035,-w*.06),P(rt,-w*.04),P(rt,w*.04),P(rt-.0035,w*.06),P(rt-.0035,w*.1),P(rt,w*.12),
  P(rt,w*.3),P(rt-.0015,w*.34),P(rt-.007,w*.41),P(rt-.022,w*.47),P(rimR+sw*.7,w*.514),P(rimR+sw*.66,w*.5195),P(rimR+sw*.54,w*.5195),P(rimR+sw*.5,w*.514),P(rimR+sw*.2,w*.485),P(rimR+.002,w*.36),
  P(rimR-.004,w*.3),P(rimR-.004,-w*.3),P(rimR+.002,-w*.36)];
 const g=new T.LatheGeometry(prof,qSeg(30,15));
 g.rotateZ(-PI/2);
 return g;
}
/* roue : pneu + jante (tonneau + rayons), axe x, face vers +x */
function wheelGeo(t,style,rimC,nn){
 nn=nn||5;
 const key=[t.w,t.a,t.rim,style,rimC,nn,qSeg(30,15)].join('|');
 if(GEO[key]) return GEO[key];
 const {w,rimR}=t,R=rimR-.004;
 const P=(r,y)=>new T.Vector2(r,y);
 const tire=pneu(t,w,rimR);
 const rw=Math.min(w*.82,.28),yo=rw/2-.03,hubR=.052,parts=[];
 const barrel=new T.LatheGeometry([P(R*.78,-rw/2),P(R*.96,-rw/2+.012),P(R,-rw/2+.03),P(R,rw/2-.02),P(R*.995,rw/2-.006),P(R*.97,rw/2)],qSeg(28,14));
 parts.push(barrel);
 if(style==='steel'){
  parts.push(cyg(R*.93,R*.93,.012,28,0,rw/2-.09,0));
  parts.push(cyg(R*.55,R*.55,.01,24,0,rw/2-.083,0));
  for(let i=0;i<6;i++){
   const a=i/6*TAU;
   parts.push(cyg(.012,.012,.014,8,Math.cos(a)*R*.74,rw/2-.083,Math.sin(a)*R*.74));
  }
  parts.push(cyg(.062,.07,.03,20,0,rw/2-.07,0));
  rayons(parts,'enjo',R*.93,.07,rw/2-.075);   /* enjoliveur à fentes radiales */
 }else{
  rayons(parts,style,R,hubR,yo);
  parts.push(cyg(hubR+.012,hubR+.016,.042,20,0,yo+.004,0));
  parts.push(cyg(.012,.012,.036,8,0,yo+.01,0));
 }
 /* écrous : au même endroit que ceux du geste de dépose (js/46) ; le maillage « rimBare » en est dépourvu (js/46 le pose pendant qu'on travaille sur la voiture) */
 const bare=merge(parts.map(g=>g.clone()));
 bare.rotateZ(-PI/2);
 for(let i=0;i<nn;i++){
  const a=i/nn*TAU+.31;
  parts.push(cyg(.0145,.0145,.026,6,Math.cos(a)*.056,yo+.038,Math.sin(a)*.056));
 }
 if(style!=='steel') parts.push(cyg(.007,.007,.03,6,Math.cos(TAU*.62)*(R*.9),yo-.02,Math.sin(TAU*.62)*(R*.9)));   /* valve */
 const rim=merge(parts);
 rim.rotateZ(-PI/2);
 return (GEO[key]={tire,rim,rimBare:bare,rw,style});
}
/* dessin de jante selon la gamme : tôle (populaires), 5 ou 7 rayons, jumelés (premium), maillage fin (sportives) */
function styleJante(car){
 if(car.rim==='steel') return 'steel';
 if(car.cat==='sport') return car.rim==='a10'?'mesh':'tw5';
 if(car.cat==='prem') return car.rim==='a10'?'tw5':'a7';
 return car.rim;
}
function brakeGeo(car,front){
 const b=car.brk,d=(front?b.fd:b.rd)/2000,kind=front?b.f:b.r,key='brk|'+kind+'|'+d+'|'+(car.cat==='sport'?1:0);if(GEO[key]) return GEO[key];
 const disc=[],cal=[];
 if(kind==='drum'){disc.push(cyx(d*.98,.075,22,0,0,0));disc.push(cyx(d*.8,.01,20,-.044,0,0));disc.push(cyx(.06,.03,12,.04,0,0));}
 else{disc.push(cyx(d,.026,28,0,0,0));disc.push(cyx(d*.36,.05,20,.03,0,0));disc.push(cyx(d*.97,.02,28,-.004,0,0));
  if(kind==='vent') for(let i=0;i<16;i++){const a=i/16*TAU;disc.push(cyx(.007,.03,6,.0,Math.cos(a)*d*.78,Math.sin(a)*d*.78));}
  const ca=.9,rc=d*.86;cal.push(bxg(.08,.1,.15,0,Math.sin(ca)*rc,Math.cos(ca)*rc*-1,0,0,0));cal.push(bxg(.085,.024,.17,0,Math.sin(ca)*rc+.06,-Math.cos(ca)*rc,0,0,0));}
 return (GEO[key]={disc:merge(disc),cal:cal.length?merge(cal):null,d});}

/* géométrie vide : la matière « dark » est fusionnée dans « trim » (un appel de dessin de moins) */
function vide(){
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute([],3));
 return g;
}
/* carrosserie calculée d'avance par preparer() (moitié du coût d'un modèle neuf), reprise puis oubliée par buildGeo */
const CORPS={};
function carrosserie(car){
 if(CORPS[car.id]) return CORPS[car.id];
 const L=car.L,W=car.W,H=car.H,WB=car.WB,hw=W/2,zf=L/2,zr=-L/2,gc=car.gc;
 const tF=parseTyre(car.tyre),tR=parseTyre(car.tyreR||car.tyre);
 const afz=zf-car.of,arz=afz-WB;
 return (CORPS[car.id]=MWBODY.build(car,{L,W,H,WB,hw,zf,zr,gc,tF,tR,afz,arz}));}
/* [chargement] prépare la géométrie d'un modèle en deux temps (carrosserie, puis dessous, intérieur et fusion) : le chargement
   par tranches (js/40) fait chaque moitié dans sa propre tranche au lieu d'une seule étape de 50 à 150 ms */
function* preparer(id){
 const car=GET(id);if(!car||GEO[car.id]) return;
 carrosserie(car);yield;
 buildGeo(car);}
function buildGeo(car){
 if(GEO[car.id]) return GEO[car.id];
 const L=car.L,W=car.W,H=car.H,WB=car.WB,hw=W/2,zf=L/2,zr=-L/2,gc=car.gc;
 const tF=parseTyre(car.tyre),tR=parseTyre(car.tyreR||car.tyre);
 const afz=zf-car.of,arz=afz-WB;
 /* extérieur (coque, habitacle, vitres, feux, calandre, rétroviseurs, capot…) : js/44b-meca-carrosserie.js */
 const B=carrosserie(car);delete CORPS[car.id];
 const S=B.S,{top,yb,yfl,endF,roofY,gz,zc,zrb,zRf,zRr,hb,hn,sill,doorTop,dz0,dRear,ybw,winTop,sideX,zS,zE,handleZ}=S;
 const {lidLo,lidHi,pivY,hLen,rearLid,fuelX,fuelZ,exX,headPos,tailPos,wiperPos,plateF,plateR}=S;
 const {paint,dark,trim,chrome,glass,head,tail,amber}=B,inter=[],steel=[],ubel=[];
 /* dessous sombre (plancher, voûtes de roues) : paroi verticale côté intérieur du passage de roue (on y voit l'amortisseur et le ressort) */
 /* le plancher central s'interrompt sous le compartiment moteur (zone du capot) : on y voit le moteur et la boîte par en dessous (MWUD, js/44u) */
 {const zs=S.zs,row=(z,sel)=>{const {wf}=endF(z),y=yb(z)-.002,yF=yfl(z)+.108,a=.86*hw*wf,m=.62*hw*wf,all=[[-a,y],[-m,y],[-m,yF],[m,yF],[m,y],[a,y]];return {z,pts:sel(all),closed:false};};
  ubel.push(loft(zs.map(z=>row(z,p=>p.slice(0,3)))));ubel.push(loft(zs.map(z=>row(z,p=>p.slice(3)))));
  for(const run of [zs.filter(z=>z<=lidLo+.0005),zs.filter(z=>z>=lidHi-.0005)]) if(run.length>1) ubel.push(loft(run.map(z=>row(z,p=>p.slice(2,4)))));}
 /* dessous (échappement, réservoir, trains, boîte…) : js/44c, un seul maillage coloré par sommet */
 /* intérieur sommaire */
 const zSeat=zc-(car.loc==='front'?.86:.55)-(car.body==='mid'?.35:0),sx=.36;
 /* sièges plus bas dans une voiture basse : l'appui-tête reste sous le toit (MX-5, 911…) */
 const sy=clamp(.4-Math.max(0,.4+.76-(roofY(zSeat-.31)-.07)),.22,.4);
 const seat=(x,z)=>{inter.push(bxg(.5,.13,.5,x,sy,z));inter.push(bxg(.5,.55,.12,x,sy+.33,z-.27,-.18,0,0));inter.push(bxg(.22,.14,.09,x,sy+.68,z-.31,-.18,0,0));};
 seat(sx,zSeat);seat(-sx,zSeat);
 if(car.doors>2&&car.body!=='mid'&&car.body!=='rear'){inter.push(bxg(1.2,.13,.5,0,sy,zSeat-.86));inter.push(bxg(1.2,.5,.12,0,sy+.3,zSeat-1.12,-.18,0,0));}
 const dashY=hb-.12;inter.push(bxg(W-.34,.2,.3,0,dashY,zc-.2));inter.push(bxg(.26,.22,.5,0,sy+.1,zSeat+.2));
 const wheelCt=V3(sx,dashY+.1,zc-.62);
 const sw=new T.TorusGeometry(.17,.016,8,18);tf(sw,sx,dashY+.12,zc-.66,-.35,0,0);inter.push(sw);inter.push(bxg(.02,.02,.16,sx,dashY+.04,zc-.62));
 inter.push(bxg(W-.32,.02,Math.max(1,zc-zrb-.6),0,.27,(zc+zrb)/2-.1));
 /* [habitacle] combiné, aérateurs, autoradio, console, levier, pédalier, contre-portes, ceintures, ciel de toit */
 const cardP=[],bar=(arr,x1,y1,z1,x2,y2,z2,w,h)=>{const dx=x2-x1,dy=y2-y1,dz=z2-z1,len=Math.hypot(dx,dy,dz)||.01;arr.push(bxg(w,h,len,(x1+x2)/2,(y1+y2)/2,(z1+z2)/2,-Math.asin(dy/len),Math.atan2(dx,dz),0));};
 const zDash=zc-.36;
 inter.push(bxg(.4,.12,.14,sx,dashY+.13,zc-.4));inter.push(bxg(.3,.07,.012,sx,dashY+.12,zc-.475));       /* visière et cadran du combiné */
 for(const k of [-.5,-.2,.2,.5]) inter.push(bxg(.1,.04,.02,k*hw,dashY+.07,zDash));                          /* aérateurs */
 inter.push(bxg(.24,.13,.03,0,dashY-.03,zDash-.005));inter.push(bxg(.18,.06,.03,0,dashY-.13,zDash-.005));  /* autoradio et commandes de ventilation */
 inter.push(bxg(.09,.075,.035,sx,dashY+.12,zc-.665,-.35,0,0));bar(inter,sx,dashY+.08,zc-.62,sx,dashY-.02,zc-.45,.05,.05);   /* moyeu du volant et colonne */
 inter.push(bxg(.06,.03,.1,sx+.14,dashY+.12,zc-.58));                                                          /* commodo */
 bar(inter,0,sy+.2,zSeat+.3,0,sy+.4,zSeat+.28,.025,.025);inter.push(bxg(.05,.05,.05,0,sy+.43,zSeat+.28));   /* levier de vitesses */
 bar(inter,0,sy+.2,zSeat+.02,0,sy+.28,zSeat-.2,.02,.03);                                                       /* frein à main */
 inter.push(bxg(W-.4,.012,Math.max(.4,zRr-zRf-.2),0,H-.1,(zRf+zRr)/2));                                                                 /* ciel de toit */
 {const pz=zSeat+.42;inter.push(bxg(.06,.14,.02,sx-.14,.3,pz,-.5,0,0));inter.push(bxg(.08,.14,.02,sx+.14,.3,pz+.02,-.5,0,0));}   /* accélérateur et embrayage (le frein est mobile) */
 for(const sg of [-1,1]){const zm=(dz0+dRear)/2;
  const A=sg<0?cardP:inter;                                                                                    /* contre-porte passager : variante, elle suit la portière quand on l'ouvre */
  A.push(bxg(.04,.34,Math.abs(dz0-dRear)-.1,sg*(hw-.07),(sill+hb)/2-.06,zm));                                /* contre-porte */
  A.push(bxg(.07,.04,.36,sg*(hw-.09),hb-.12,zm-.05));                                                        /* accoudoir */
  const bx0=sg*sx;bar(inter,bx0+sg*.3,sy+.7,zSeat-.34,bx0-sg*.16,sy+.1,zSeat+.1,.05,.006);                    /* ceinture */
  inter.push(bxg(.05,.06,.05,bx0-sg*.2,sy+.08,zSeat+.06));}
 /* ancres (coordonnées de la voiture) */
 const bayZ=(lidLo+lidHi)/2,eZ=car.loc==='front'?(afz+zc)/2-.02:bayZ,anchors={
  bay:[0,gc+.1,bayZ],hubFL:[hw-tF.w/2-.015,tF.rt,afz],hubFR:[-(hw-tF.w/2-.015),tF.rt,afz],hubRL:[hw-tR.w/2-.015,tR.rt,arz],hubRR:[-(hw-tR.w/2-.015),tR.rt,arz],
  under:[0,gc,(afz+arz)/2],oilPlug:[0,gc-.02,eZ],oilFilter:[.2,gc+.0,eZ],battery:[.55,.55,bayZ+(car.loc==='front'?.35:0)],airbox:[-.5,.62,bayZ+.3],exhaust:[exX,.14,zr+.02],fuelCap:[fuelX,hb-.2,fuelZ],
  coolant:[.3,.8,bayZ-.2],washer:[-.6,.55,bayZ+.35],brakeFluid:[.36,.78,lidLo+.06],radiator:[0,.5,lidHi-.1],oilCap:[0,.95,bayZ],dipstick:[.2,.8,bayZ],alternator:[.3,.4,bayZ+.1],
  hoodPivot:[0,pivY,lidLo],cabin:[sx,.95,zSeat],headL:headPos,tailL:tailPos,wiperD:wiperPos.slice(0,3)};
 const eZc=car.loc==='front'?(car.ori==='T'?zc+.3:zc+.5):bayZ;
 const CH=MWCH.build(car,{topF:Math.max(top(afz),Math.min(top(afz)+.3,S.gdz(afz))),gc,hw,W,L,tF,tR,afz,arz,zf,zr,wxF:hw-tF.w/2-.015,wxR:hw-tR.w/2-.015,eZ:eZc,exX,zc,fuelZ,ubel});
 for(const k in CH.anchors) anchors[k]=CH.anchors[k];
 const interX=merge(inter),interF=merge(inter.concat(cardP)),trimX=merge(trim.concat(dark,B.wiper)),trimF=merge(trim.concat(dark,B.wiper,B.bladeD)),doorZ=[dz0,dRear];
 return (GEO[car.id]={S,nTranches:S.nTranches,ch:CH,paint:merge(paint),dark:vide(),trim:trimF,trimX,interX,chrome:merge(chrome),glass:merge(glass),head:fondre(merge(head),merge(chrome.map(c=>c.clone()))),
  tail:fondre(merge(tail),merge(amber.map(c=>c.clone()))),amber:merge(amber),inter:interF,
  hoodTop:B.hoodTop,hoodUnder:B.hoodUnder,hLen,lidLo,lidHi,pivY,anchors,plateF,plateR,wx:{F:hw-tF.w/2-.015,R:hw-tR.w/2-.015},afz,arz,tF,tR,hw,zf,zr,top,roofY,zc,zrb,rearLid,bayZ,sx,gc,hb,hn,
  doorZ,sill,doorTop,ybw,winTop,sideX,zS,zE,zSeat,dashY,sy,handleZ,wiperTh:S.wiperTh,lw:.2,fuelZ});}

/* ═══════════ 7. Instances de voitures ═══════════ */
const PLATES=new Map();
function plateText(){const L=()=>String.fromCharCode(65+Math.floor(rndf()*23)).replace(/[IOU]/,'A'),N=()=>Math.floor(rndf()*10);return L()+L()+'-'+N()+N()+N()+'-'+L()+L();}
/* voitures sans plaque imposée (rue, décor) : 16 plaques tirées au hasard, pour ne pas multiplier les textures */
const PPOOL=[];
const plateFromPool=()=>{if(PPOOL.length<16){const t=plateText();PPOOL.push(t);return t;}return PPOOL[Math.floor(rndf()*PPOOL.length)];};
function plateMat(text){
 let m=PLATES.get(text);if(m){PLATES.delete(text);PLATES.set(text,m);return m;}
 const cv=document.createElement('canvas');cv.width=512;cv.height=110;const x=cv.getContext('2d');
 x.fillStyle='#f4f4f0';x.fillRect(0,0,512,110);x.strokeStyle='#14213d';x.lineWidth=5;x.strokeRect(3,3,506,104);
 x.fillStyle='#1c3f94';x.fillRect(6,6,50,98);x.fillRect(456,6,50,98);
 x.fillStyle='#f4d03f';for(let i=0;i<12;i++){const a=i/12*TAU;x.beginPath();x.arc(31+Math.cos(a)*14,40+Math.sin(a)*14,2,0,TAU);x.fill();}
 x.fillStyle='#fff';x.font='bold 22px Arial,sans-serif';x.textAlign='center';x.fillText('F',31,86);
 x.fillStyle='#fff';x.font='bold 14px Arial,sans-serif';x.fillText('FR',481,92);
 x.fillStyle='#15171c';x.font='bold 80px "Barlow Condensed","Arial Narrow",Arial,sans-serif';x.textBaseline='middle';x.fillText(text,256,58);
 const t=new T.CanvasTexture(cv);t.anisotropy=2;m=new T.MeshLambertMaterial({map:t});PLATES.set(text,m);
 if(PLATES.size>40){const k=PLATES.keys().next().value,o=PLATES.get(k);PLATES.delete(k);if(o.map) o.map.dispose();o.dispose();}
 return m;}
const GEOM_PLATE=new T.PlaneGeometry(.52,.11),GEOM_ROD=new T.BoxGeometry(.014,.014,1);
const mesh=(g,m)=>new T.Mesh(g,m);
/* les deux plaques d'un modèle dans une seule géométrie (même matériau : un appel de dessin) */
function plaquesGeo(G){
 if(G.plaques) return G.plaques;
 const pose=(pl,ry)=>{const g=GEOM_PLATE.clone(),m=new T.Matrix4();
  m.compose(V3(pl.x,pl.y,pl.z),new T.Quaternion().setFromEuler(new T.Euler(pl.rx||0,ry,0,'XYZ')),V3(1,1,1));g.applyMatrix4(m);return g;};
 const a=pose(G.plateF,0),b=pose(G.plateR,PI),o=new T.BufferGeometry();
 for(const k of ['position','normal','uv']) o.setAttribute(k,new T.Float32BufferAttribute([...a.attributes[k].array,...b.attributes[k].array],a.attributes[k].itemSize));
 const n=a.attributes.position.count;o.setIndex([...a.index.array,...Array.from(b.index.array,i=>i+n)]);a.dispose();b.dispose();
 return (G.plaques=o);
}
function setPlate(g,text){const u=g.userData;if(!u||!u.plates) return;const m=plateMat(text);for(const p of u.plates) p.material=m;u.plate=text;}
function anchorOf(g,n){return g.userData&&g.userData.anchors?g.userData.anchors[n]||null:null;}
const anchor=(g,n)=>{const a=anchorOf(g,n);return a?a.position.clone():null;};
const anchorWorld=(g,n)=>{const a=anchorOf(g,n);if(!a) return null;g.updateMatrixWorld(true);return a.getWorldPosition(new T.Vector3());};
function makeCar(car,o){
 const G=buildGeo(car),g=new T.Group();g.name='car_'+car.id;
 const pal=COLS_CAT[car.cat]||COLS_CAT.pop,color=o.color!=null?o.color:pal[Math.floor(rndf()*pal.length)],pm=paintMat(color);
 g.add(mesh(G.paint,pm));g.add(mesh(G.trim,MATS.trim()));g.add(mesh(G.glass,MATS.glass()));
 g.add(mesh(G.head,MATS.head()));g.add(mesh(G.tail,MATS.tail()));const inter=mesh(G.inter,MATS.inter());inter.userData.lodFar=true;g.add(inter);const under=mesh(G.ch.full,MWCH.mat());under.name='dessous';g.add(under);
 /* capot (charnière à l'arrière du capot) */
 const hood=new T.Group();hood.name='hood';hood.position.set(0,G.pivY,G.lidLo);hood.add(mesh(G.hoodTop,pm));const hoodUnder=mesh(G.hoodUnder,MATS.hoodUnder());hood.add(hoodUnder);g.add(hood);
 /* plaques */
 const text=o.plate||plateFromPool(),pmat=plateMat(text),pl=mesh(plaquesGeo(G),pmat);g.add(pl);   /* plaques avant et arrière : un maillage */
 /* roues et freins */
 const nn=(car.cat==='pop'&&car.body!=='sedan'&&car.kind==='citadine')?4:5;   /* nombre d'écrous par roue (comme js/46) */
 const wg=(front,s)=>{const t=front?G.tF:G.tR,wgo=wheelGeo(t,styleJante(car),car.rimC,nn);return {t,wgo};};
 const rimMat=car.rim==='steel'?MATS.steelw():car.rimC==='graph'?MATS.graph():MATS.alu(),brakes={};
 for(const [n,fr,sg] of [['FL',1,1],['FR',1,-1],['RL',0,1],['RR',0,-1]]){
  const {t,wgo}=wg(fr),w=new T.Group();w.name='w'+n;w.rotation.order='YXZ';
  const wx=sg*(fr?G.wx.F:G.wx.R),wz=fr?G.afz:G.arz;w.position.set(wx,t.rt,wz);
  const tire=mesh(wgo.tire,MATS.rubber()),rim=mesh(wgo.rim,rimMat);if(sg<0){tire.rotation.y=PI;rim.rotation.y=PI;}
  w.userData.geo=wgo;w.add(tire,rim);g.add(w);
  const bg=brakeGeo(car,!!fr),b=new T.Group();b.name='brake'+n;b.position.set(wx,t.rt,wz);if(sg<0) b.rotation.y=PI;
  const d=mesh(bg.disc,bg.d?(car.brk[fr?'f':'r']==='drum'?MATS.drum():MATS.disc()):MATS.disc());d.position.x=-.05;b.add(d);
  if(bg.cal){const c=mesh(bg.cal,car.cat==='sport'?MATS.caliperR():car.cat==='prem'?MATS.caliperB():MATS.caliperD());c.position.x=-.05;b.add(c);}
  g.add(b);brakes[n]=b;}
 /* ancres */
 const anchors={};
 for(const k in G.anchors){const a=new T.Object3D();a.name='@'+k;a.position.set(G.anchors[k][0],G.anchors[k][1],G.anchors[k][2]);g.add(a);anchors[k]=a;}
 /* béquille de capot */
 const rod=mesh(GEOM_ROD,MATS.steel());rod.visible=false;g.add(rod);
 g.userData={mdl:car.id,L:car.L,W:car.W,H:car.H,WB:car.WB,kind:car.kind,loc:car.loc,wheelR:G.tF.rt,wheelRR:G.tR.rt,trackF:2*G.wx.F,trackR:2*G.wx.R,hoodLen:G.hLen,bayZ:G.bayZ,anchors,
  plates:[pl],plate:text,hood,hoodUnderMesh:hoodUnder,rod,brakes,under,color,car,bay:null,_age:0,_seen:false,_ang:99,G};
 if(o.bay!==false) LIVE.add(g);
 return g;}

/* ═══════════ 8. Suivi des voitures : capot ouvert → moteur construit ; voiture partie → moteur libéré ═══════════ */
const LIVE=new Set();let built=0,freed=0;
/* Compile les programmes de TOUT ce qui est caché dans un groupe (baie, dessous du capot, pièces cachées…) : on les rend visibles le
   temps d'un renderer.compile() sur la vraie scène (mêmes lumières, donc mêmes programmes), puis on remet chaque objet comme avant. */
function precompileHidden(root){
 const R=MW.renderer&&MW.renderer();
 if(!R||!MW.scene||!MW.cam||!root) return;
 const caches=[];
 root.traverse(o=>{if(!o.visible){caches.push(o);o.visible=true;}});
 try{R.compile(MW.scene,MW.cam);}catch(e){/* compilation anticipée facultative */}
 for(const o of caches) o.visible=false;}
function release(g){const u=g.userData;if(u.bay){try{u.bay.userData.dispose();}catch(e){}g.remove(u.bay);u.bay=null;freed++;}}
function updateRod(g){
 const u=g.userData,G=u.G,h=u.hood,a=h.rotation.x;if(Math.abs(a-u._ang)<.002) return;u._ang=a;
 if(a>-.55){u.rod.visible=false;return;}
 const lx=G.hw*.5,ly=-.045,lz=G.hLen*.55,c=Math.cos(a),s=Math.sin(a);
 const top=V3(lx,G.pivY+ly*c-lz*s,G.lidLo+ly*s+lz*c),foot=V3(lx,G.pivY-.13,top.z);
 const d=top.clone().sub(foot),len=d.length();u.rod.visible=true;u.rod.position.copy(foot).addScaledVector(d,.5);u.rod.scale.set(1,1,len);u.rod.quaternion.setFromUnitVectors(V3(0,0,1),d.normalize());}
/* voiture à moins de 40 m du joueur : son moteur est préparé à l'avance (les voitures de la circulation ne le sont jamais) */
function near(g){const p=MW.player&&MW.player();return !!p&&Math.hypot(g.position.x-p.x,g.position.z-p.z)<40;}
/* Capot ouvert : toute la baie. Voiture levée capot fermé : seulement le moteur, la boîte et leurs pièces (le reste de la baie, panneaux,
   radiateur, bocaux, masquerait le châssis vu d'en dessous). */
const SOUS_VOITURE=/^(engine|sp_|p_gearbox|p_gb)/;
function afficherBaie(u,capotOuvert,levee){
 const mode=capotOuvert?2:levee?1:0;
 if(u._modeBaie===mode) return;
 u._modeBaie=mode;
 u.bay.visible=mode>0;
 for(const ch of u.bay.children) ch.visible=mode===2||SOUS_VOITURE.test(ch.name);}
/* construit le moteur de la baie d'une voiture (une seule fois) ; appelé à l'ouverture du capot et par js/46 quand la voiture est prise en charge */
function buildBay(g){
 const u=g.userData;
 if(u.bay||u.noBay||!u.car) return;
 try{
  const e=engineMesh(u.car,{group:g});
  g.add(e);u.bay=e;built++;
  for(const k in e.userData.anchors) if(u.anchors[k]) u.anchors[k].position.copy(e.userData.anchors[k]);
  precompileHidden(e); /* programmes des parties encore cachées compilés tout de suite (pas de saccade plus tard) */
 }catch(err){u.noBay=true;console.error('moteur de baie',err);}}
/* niveau de détail selon la distance à la caméra (le dessous de caisse, ≈ 14 000 triangles, n'est dessiné que voiture levée ou à moins de 9 m) :
   moins de 9 m : tout ; 9 à 14 m : sans dessous ; 14 à 25 m : sans dessous ni freins ; au-delà de 25 m : sans freins, intérieur, dessous de capot */
function lodUnder(g,u){
 if(!u.under) u.under=g.getObjectByName('dessous');
 if(!u.lodHidden) u.lodHidden=g.children.filter(o=>o.isMesh&&o.userData.lodFar);
 if(!u.under) return;
 const cam=MW.cam;
 if(!cam){
  u.under.visible=true;
  return;
 }
 const dx=g.position.x-cam.position.x,dz=g.position.z-cam.position.z,d2=dx*dx+dz*dz,lifted=g.position.y>.35;
 u.under.visible=lifted||d2<81;
 const proche=lifted||d2<196,loin=!lifted&&d2>625;
 for(const n of ['FL','FR','RL','RR']) if(u.brakes[n]) u.brakes[n].visible=proche;
 for(const o of u.lodHidden) o.visible=!loin;
 if(u.hood&&u.hoodUnderMesh) u.hoodUnderMesh.visible=u.hood.rotation.x<-.05;
}
function track(){
 for(const g of LIVE){const u=g.userData;
  if(!u._seen){if(g.parent) u._seen=true;else if(++u._age>600) LIVE.delete(g);continue;}
  if(!g.parent){release(g);LIVE.delete(g);continue;}
  lodUnder(g,u);
  const h=u.hood;if(!h) continue;
  if(!u.bay&&!u.noBay&&!u.prep&&u.car&&u.car.eng&&near(g)){u.prep=true;warmOn=true;prepare(u.car);}
  if(h.rotation.x<-.15) buildBay(g);
  /* le moteur n'est dessiné que capot ouvert ou voiture levée (sinon il serait invisible : on économise les appels de dessin) */
  if(u.bay) afficherBaie(u,h.rotation.x<-.15,g.position.y>.3);
  /* voûtes et tourelles de la baie : seulement capot ouvert (voiture levée capot fermé, elles masqueraient les amortisseurs et les roues) */
  if(u.bay&&u.bay.userData.parts&&u.bay.userData.parts.arches) u.bay.userData.parts.arches.visible=h.rotation.x<-.15;
  updateRod(g);
  for(const n of ['FL','FR']){const w=g.getObjectByName('w'+n);if(w&&u.brakes[n]) u.brakes[n].rotation.y=w.rotation.y+(n==='FR'?PI:0);}}}

/* ═══════════ 9. Moteur réel dans la baie ═══════════ */
const ECACHE={};let engBuilt=0;
const SKIP_PART=/Ligne d'échappement|Catalyseur|Huile moteur|Filtre à huile|Sonde lambda/;
const SEPK=[[/^Alternateur/,'alternator'],[/^Démarreur/,'starter'],[/^Courroie d'accessoires/,'belt'],[/Carter de distribution/,'timingCover'],[/^Bobines|préchauffage/,'coils'],[/injecteurs|^Injecteur|Rampe/,'inj'],
 [/^Vanne EGR/,'egr'],[/^Turbocompresseur/,'turbo'],[/^Boîtier de thermostat/,'thermo'],[/^Pompe à eau/,'wpump'],[/^Débitmètre/,'maf'],[/^Capteur de régime/,'ckp'],[/^Capteur d'arbre à cames/,'cmp'],[/^Sonde de température/,'ect'],[/^Couvre-culasse/,'valveCover']];
/* repères de chaque pièce du moteur (clé → nom de pièce de js/07) : servent de cibles aux gestes de js/46, posées sur la pièce réellement dessinée */
const SPOTK=[['alternator',/^Alternateur/],['starter',/^Démarreur/],['coils',/^Bobines|préchauffage|^Allumeur/],['timing',/Carter de distribution/],['intake',/^Collecteur d'admission/],['turbo',/^Turbocompresseur/],
 ['inj',/injecteurs|^Injecteur|Rampe/],['egr',/^Vanne EGR/],['thermo',/^Boîtier de thermostat/],['wpump',/^Pompe à eau/],['tens',/^Galet tendeur/],['belt',/^Courroie d'accessoires/],['maf',/^Débitmètre/],['ckp',/^Capteur de régime/],
 ['cmp',/^Capteur d'arbre à cames/],['ect',/^Sonde de température/],['knock',/^Capteur de cliquetis/],['mapS',/^Capteur de pression d'admission/],['hp',/^Pompe haute pression|^Pompe d'injection/],['ac',/^Compresseur de climatisation/],
 ['pulley',/^Poulie de vilebrequin/],['valveCover',/^Couvre-culasse/],['dip',/^Jauge/],['oilCap',/^Bouchon de remplissage/],['breather',/^Durite de reniflard/],['oilP',/^Capteur de pression d'huile/],['ic',/^Échangeur/],['throttle',/^Boîtier papillon|^Entrée d'air/],['pipe',/^Tuyau d'air/],['harness',/^Faisceau/],['exman',/^Collecteurs? d'échappement/],['block',/^Bloc-cylindres/]];
const SPOTD=[[0,1,0,1.6],[1,1,0,1],[-1,1,0,1],[0,1,1,1],[0,1,-1,1],[0,0,1,.7],[0,0,-1,.7],[-1,0,0,.7],[1,0,0,.7]];
/* pour chaque pièce : rayons lancés sur elle depuis le haut puis les côtés ; on garde un point réellement visible (rien devant), au milieu de la partie visible */
function* partSpotsG(root,parts){
 const T=THREE,rc=new T.Raycaster(),occ=[];rc.far=6000;
 root.traverse(o=>{if(o.isMesh&&!o.userData.hid&&o.material&&!o.material.transparent) occ.push(o);});
 /* boîte englobante de chaque maillage : le lancer de rayon écarte tout de suite les pièces que le rayon ne traverse pas */
 for(const m of occ) if(!m.geometry.boundingBox) m.geometry.computeBoundingBox();
 const all=new T.Box3().setFromObject(root),ec=all.getCenter(new T.Vector3());
 /* yeux virtuels (repère du moteur, mm) : au-dessus et en biais, comme un joueur penché sur le capot */
 const eyes=[[0,1100,0],[900,900,0],[-900,900,0],[0,900,900],[0,900,-900],[600,700,600],[-600,700,-600]].map(a=>ec.clone().add(new T.Vector3(a[0],a[1],a[2])));
 const spots={},bb=new T.Box3(),sz=new T.Vector3(),o=new T.Vector3(),d=new T.Vector3(),u=new T.Vector3(),v=new T.Vector3(),dd2=new T.Vector3();
 for(const [k,re] of SPOTK){
  const ps=parts.filter(p=>re.test(p.name)&&!SKIP_PART.test(p.name)&&p.meshes.length);if(!ps.length) continue;
  const mine=new Set();bb.makeEmpty();for(const p of ps) for(const me of p.meshes){if(!me.isMesh) continue;mine.add(me);bb.expandByObject(me);}
  if(bb.isEmpty()) continue;bb.getSize(sz);
  const cand=[],c0=bb.getCenter(new T.Vector3());
  for(const dd of SPOTD){
   d.set(dd[0],dd[1],dd[2]).normalize();u.crossVectors(d,Math.abs(d.z)>.9?new T.Vector3(1,0,0):new T.Vector3(0,0,1)).normalize();v.crossVectors(d,u).normalize();
   const ext=Math.abs(d.x)*sz.x+Math.abs(d.y)*sz.y+Math.abs(d.z)*sz.z,su=Math.abs(u.x)*sz.x+Math.abs(u.y)*sz.y+Math.abs(u.z)*sz.z,sv=Math.abs(v.x)*sz.x+Math.abs(v.y)*sz.y+Math.abs(v.z)*sz.z,N=3;
   for(let i=0;i<N;i++) for(let j=0;j<N;j++){
    o.copy(c0).addScaledVector(d,ext/2+60).addScaledVector(u,(i+.5)/N*su-su/2).addScaledVector(v,(j+.5)/N*sv-sv/2);
    rc.set(o,d.clone().negate());const h=rc.intersectObjects(occ,false);
    if(h.length&&mine.has(h[0].object)) cand.push({p:h[0].point.clone(),d:d.clone(),w:dd[3]});}
   yield;}
  if(!cand.length) continue;
  /* on teste d'abord les candidats vus du dessus ; chacun est noté par le nombre d'yeux qui le voient */
  cand.sort((a,b)=>b.w-a.w);const step=Math.max(1,Math.ceil(cand.length/16));let best=null;
  for(let ci=0;ci<cand.length;ci+=step){const q=cand[ci];let vis=0;
   for(const e of eyes){dd2.subVectors(q.p,e);const L=dd2.length();dd2.normalize();rc.set(e,dd2);rc.far=L+1;const h=rc.intersectObjects(occ,false);if(h.length&&h[0].distance>L-6) vis++;}
   const score=vis+q.w*.2-q.p.distanceTo(c0)/Math.max(50,sz.length())*.1;
   if(!best||score>best.score) best={score,p:q.p,d:q.d,vis};
   if((ci/step|0)%3===0) yield;}
  spots[k]={p:best.p.clone().addScaledVector(best.d,7),d:best.d,n:best.vis,box:bb.clone(),name:ps[0].name,desc:ps[0].desc||''};}
 /* dessous : bouchon de vidange (point le plus bas du carter, sous son centre) et filtre à huile (pied et axe du cylindre) */
 {const pan=parts.filter(p=>/^Carter d'huile/.test(p.name)&&p.meshes.length);
  if(pan.length){const mine=new Set(),b=new T.Box3();for(const p of pan) for(const me of p.meshes){mine.add(me);b.expandByObject(me);}
   const c=b.getCenter(new T.Vector3());rc.set(new T.Vector3(c.x,b.min.y-80,c.z),new T.Vector3(0,1,0));rc.far=400;
   const h=rc.intersectObjects([...mine],false);spots.oilPlug={p:h.length?h[0].point.clone():new T.Vector3(c.x,b.min.y,c.z),d:new T.Vector3(0,-1,0),name:'Carter d\'huile',desc:''};}
  const fl=parts.find(p=>/^Filtre à huile/.test(p.name)&&p.meshes.length);
  if(fl){const me=fl.meshes.find(m=>m.isMesh&&m.geometry.parameters&&m.geometry.parameters.height);
   if(me){me.updateWorldMatrix(true,false);const ax=new T.Vector3(0,1,0).applyQuaternion(me.getWorldQuaternion(new T.Quaternion())).normalize(),h2=me.geometry.parameters.height;
    spots.oilFilter={p:me.getWorldPosition(new T.Vector3()).addScaledVector(ax,-h2/2),d:ax,name:fl.name,desc:fl.desc||''};}}}
 return spots;}
function partSpots(root,parts){const g=partSpotsG(root,parts);let r;do{r=g.next();}while(!r.done);return r.value;}
/* construit (ou réutilise) la géométrie du moteur du jeu pour ce moteur : fusionnée par matériau, en mm, centrée */
function* engineJob(car){
 const e=car.eng;let c=ECACHE[e.id];if(c){c.refs++;return c;}
 const s=toS(car),snap=Object.assign({},S),keepE=M.E,keepC=M.C,keepE3=E3,keepSel=ui.sel,keepView=ui.eview;let root,parts;
 try{
  Object.assign(S,s);sanitize();
  if(!S.injSize||!S.ecuIdle){const E0=computeEngine(Object.assign({},S,{injSize:1e6,ecuIdle:0,fuelPress:3}));S.injSize=clamp(Math.round(E0.injNeed*1.25/10)*10,60,3000);S.ecuIdle=E0.idle0;}
  M.E=computeEngine(S);if(!S.oilInt){S.oilInt=M.E.oilRec;M.E=computeEngine(S);}
  ui.eview='3d';
  E3={scene:new T.Scene(),root:null,parts:[],anim:null,sig:'',R:600,hl:new T.MeshStandardMaterial({color:0xffb800}),shown:[],pinEls:[],cv:null,renderer:null,w:0,h:0};
  window.__sansAretes=true;try{build3D();}finally{window.__sansAretes=false;}root=E3.root;parts=E3.parts;root.updateMatrixWorld(true);
 }finally{for(const k in S) if(!(k in snap)) delete S[k];Object.assign(S,snap);M.E=keepE;M.C=keepC;E3=keepE3;ui.sel=keepSel;ui.eview=keepView;}
 yield;/* la construction du moteur est faite : le reste (repères, fusion) est découpé en tranches */
 const anchors={},names=[[/^Alternateur/,'alternator'],[/Bouchon de remplissage/,'oilCap'],[/Bobines|préchauffage|Allumeur/,'coils'],[/Carter de distribution/,'timing'],[/Collecteur d'admission/,'intake'],[/Turbocompresseur/,'turbo'],
  [/^Démarreur/,'starter'],[/Carter d'huile/,'oilPan'],[/^Courroie d'accessoires/,'belt'],[/Couvre-culasse/,'valveCover']];
 let cover=null,plenum=null;const sep={},coilPts=[];
 for(const p of parts){
  if(SKIP_PART.test(p.name)){for(const me of p.meshes){me.userData.skip=true;me.userData.hid=true;}continue;}
  if(/Couvre-culasse/.test(p.name)){const b=new T.Box3();for(const me of p.meshes) b.expandByObject(me);cover=cover?cover.union(b):b;}
  if(/Collecteur d'admission/.test(p.name)){const b=new T.Box3();for(const me of p.meshes) b.expandByObject(me);plenum=plenum?plenum.union(b):b;}
  for(const [re,k] of names) if(re.test(p.name)&&p.pin&&!anchors[k]) anchors[k]=root.localToWorld(p.pin.clone());
  /* [MWG] pièces mobiles : maillages mis à part (js/46 les dépose réellement) ; les bobines / bougies de préchauffage ne donnent que leurs positions */
  {const sk=SEPK.find(a=>a[0].test(p.name));
   if(sk){const L=sep[sk[1]]||(sep[sk[1]]=[]);
    for(const me of p.meshes){if(!me.isMesh) continue;me.userData.skip=true;
     if(sk[1]==='coils'){const gp=me.geometry.parameters;if(gp&&gp.radiusTop!=null&&(gp.radiusTop===13||gp.radiusTop===6)) coilPts.push({p:me.getWorldPosition(new T.Vector3()),a:new T.Vector3(0,1,0).applyQuaternion(me.getWorldQuaternion(new T.Quaternion())),r:gp.radiusTop,h:gp.height});continue;}
     const gg=me.geometry.clone();gg.applyMatrix4(me.matrixWorld);if(!gg.attributes.normal) gg.computeVertexNormals();const m=me.material;L.push({g:gg,color:m.color.getHex(),rough:m.roughness,metal:m.metalness});}
    continue;}}
  }
 let spots={};try{spots=yield* partSpotsG(root,parts);}catch(err){console.error('repères du moteur',err);}
 const items=[];
 root.traverse(o=>{if(!o.isMesh||o.userData.skip||!o.material||o.material.transparent) return;
  const m=o.material,g=o.geometry.clone();g.applyMatrix4(o.matrixWorld);if(!g.attributes.normal) g.computeVertexNormals();items.push({g,color:m.color.getHex(),rough:m.roughness,metal:m.metalness});});
 const buckets=mergeVC(items,.55),bb=new T.Box3();
 for(const b of buckets){b.g.computeBoundingBox();bb.union(b.g.boundingBox);}
 for(const k in sep) sep[k]=mergeVC(sep[k],.55,true);
 root.traverse(o=>{if(o.geometry) o.geometry.dispose();});
 c=ECACHE[e.id]={buckets,bb,anchors,cover,plenum,refs:1,n:car.eng.n,lay:car.eng.lay,sep,coilPts,spots};engBuilt++;return c;}
/* version synchrone : termine le travail en cours pour ce moteur (préparé à l'avance si possible, voir PREP) */
function engineParts(car){
 const id=car.eng.id,job=PREP.get(id)||engineJob(car);PREP.delete(id);
 let r;do{r=job.next();}while(!r.done);
 return r.value;}
/* préparation à l'avance des moteurs des voitures présentes : un travail par moteur, avancé de quelques millisecondes par image */
const PREP=new Map();
function prepare(car){
 const id=car&&car.eng&&car.eng.id;if(!id||ECACHE[id]||PREP.has(id)) return;
 PREP.set(id,engineJob(car));}
let warmOn=false;
/* la précompilation commence dès l'ouverture du mode (un matériau par image, en tâche de fond) : sinon elle n'avait lieu qu'en
   approchant d'une voiture, et la toute première ouverture de capot de la partie saccadait (≈ 0,5 s mesurées) */
MW.on('open',()=>{warmOn=true;});MW.on('start',()=>{warmOn=true;});
/* précompilation des programmes de la baie (matières standard à couleurs de sommets, plastiques, bocaux…) : un matériau par image,
   dans la vraie scène (même éclairage, donc mêmes programmes), pour qu'aucune compilation ne tombe à l'ouverture du capot */
const WARM={list:null,i:0,grp:null};
function warmStep(){
 const R=MW.renderer&&MW.renderer();if(!R||!MW.scene||!MW.cam) return;
 if(!WARM.list){
  const tex=new T.CanvasTexture(document.createElement('canvas')),ms=[];
  for(const k in BAYM) ms.push(BAYM[k]());
  ms.push(emat({color:0x808080,rough:.6,metal:0}),emat({color:0x808080,rough:.6,metal:0,vc:true}),aoMat(),new T.MeshStandardMaterial({map:tex,roughness:.6,metalness:.1}));
  WARM.list=ms;WARM.grp=new T.Group();WARM.grp.visible=false;WARM.grp.name='prechauffe';MW.scene.add(WARM.grp);WARM.g=new T.BufferGeometry();
  WARM.g.setAttribute('position',new T.Float32BufferAttribute([0,0,0,0,0,.001,0,.001,0],3));WARM.g.setAttribute('normal',new T.Float32BufferAttribute([1,0,0,1,0,0,1,0,0],3));
  WARM.g.setAttribute('uv',new T.Float32BufferAttribute([0,0,0,0,0,0],2));WARM.g.setAttribute('color',new T.Float32BufferAttribute([1,1,1,1,1,1,1,1,1],3));}
 if(WARM.i>=WARM.list.length){if(WARM.grp){MW.scene.remove(WARM.grp);WARM.grp=null;}return;}
 WARM.grp.add(new T.Mesh(WARM.g,WARM.list[WARM.i++]));
 try{R.compile(MW.scene,MW.cam);}catch(err){WARM.i=1e9;}}
function pumpPrep(dt){
 const PREP_MS=Math.min(40,Math.max(5,(dt||0)*300));/* 30 % d'une image lente, 5 ms au minimum */
 if(!PREP.size){if(WARM.i<1e9&&(WARM.list===null||WARM.i<WARM.list.length||WARM.grp)&&warmOn) warmStep();return;}
 const t0=performance.now();
 for(const [id,job] of PREP){
  let r;
  do{try{r=job.next();}catch(err){console.error('préparation du moteur',err);PREP.delete(id);break;}
   if(r.done){PREP.delete(id);uploadEngine(r.value);break;}
  }while(performance.now()-t0<PREP_MS);
  if(performance.now()-t0>=PREP_MS) break;}}
/* Envoie à l'avance les géométries du moteur préparé à la carte graphique, par un rendu hors écran dans une cible de 1 × 1 pixel.
   Sans cela, c'est le premier affichage de la baie, à l'ouverture du capot, qui le faisait pendant l'image : la toute première
   ouverture de capot de la partie saccadait (≈ 0,5 s mesurées en rendu logiciel). Les géométries sont partagées : rien n'est copié. */
let UPL=null;
function uploadEngine(c){
 const R=MW.renderer&&MW.renderer();
 if(!R||!MW.cam||!c||!c.buckets) return;
 if(!UPL) UPL={scene:new T.Scene(),rt:new T.WebGLRenderTarget(1,1),mat:new T.MeshBasicMaterial({vertexColors:true})};
 const ms=[];
 for(const b of c.buckets) ms.push(new T.Mesh(b.g,UPL.mat));
 for(const k in c.sep) for(const b of c.sep[k]) ms.push(new T.Mesh(b.g,UPL.mat));
 for(const m of ms){m.frustumCulled=false;UPL.scene.add(m);}
 const avant=R.getRenderTarget();
 try{R.setRenderTarget(UPL.rt);R.render(UPL.scene,MW.cam);}catch(e){/* envoi anticipé facultatif */}
 finally{R.setRenderTarget(avant);}
 for(const m of ms) UPL.scene.remove(m);}
function engineRelease(id){const c=ECACHE[id];if(!c) return;if(--c.refs>0) return;for(const b of c.buckets) b.g.dispose();for(const k in c.sep) for(const b of c.sep[k]) b.g.dispose();delete ECACHE[id];}
const EMAT=new Map();
const emat=b=>{const k=b.color+'|'+b.rough+'|'+b.metal+(b.vc?'v':'');let m=EMAT.get(k);if(!m){m=new T.MeshStandardMaterial(b.vc?{vertexColors:true,roughness:Math.max(.5,b.rough),metalness:Math.min(.2,b.metal)}:{color:new T.Color(b.color).multiplyScalar(1.7),roughness:Math.max(.5,b.rough),metalness:Math.min(.2,b.metal)});EMAT.set(k,m);}return m;};
/* palette de la baie : tablier noir, baie gris foncé, plastiques noirs mats, durites noires, bocaux translucides à liquide coloré */
const tankMat=(key,col,emi)=>mat(key,()=>new T.MeshLambertMaterial({color:col,emissive:emi,transparent:true,opacity:.86,side:T.DoubleSide}));
/* fusion des matières de la baie : couleur (+ éclat propre) de chaque matériau recopiée dans les sommets */
const BOCAUX=/^(coolant|washer|brakeFluid)$/;
const opaqueVC=m=>!m.transparent&&!m.map&&!m.vertexColors&&(m.isMeshLambertMaterial||m.isMeshPhongMaterial);
const bayVC=()=>mat('bayVC',()=>new T.MeshPhongMaterial({vertexColors:true,shininess:40,specular:0x333333,side:T.DoubleSide}));
function fondreVC(par){
 const list=[];
 for(const k in par){
  const m=BAYM[k](),c=m.color.clone();if(m.emissive) c.add(m.emissive);
  for(const g of par[k]){const n=g.attributes.position.count,col=new Float32Array(n*3);
   for(let i=0;i<n;i++){col[3*i]=c.r;col[3*i+1]=c.g;col[3*i+2]=c.b;}g.setAttribute('color',new T.BufferAttribute(col,3));list.push(g);}
 }
 const cols=[];for(const g of list) cols.push(...g.attributes.color.array);
 const o=merge(list);o.setAttribute('color',new T.Float32BufferAttribute(cols,3));
 return o;
}
const BAYM={
 plas:()=>mat('bplas',()=>new T.MeshLambertMaterial({color:0x2a2d32,emissive:0x0b0c0e})),blk:()=>mat('bblk',()=>new T.MeshLambertMaterial({color:0x16171a,emissive:0x070708,side:T.DoubleSide})),
 grey:()=>mat('bgrey',()=>new T.MeshPhongMaterial({color:0x474c53,shininess:35,specular:0x333333})),alu:()=>mat('balu',()=>new T.MeshPhongMaterial({color:0xaab1b9,shininess:60,specular:0x666666})),
 gbx:()=>mat('bgbx',()=>new T.MeshPhongMaterial({color:0x7c838b,shininess:30,specular:0x3a3a3a})),
 tank:()=>tankMat('btank',0xe6ecdf,0x000000),tankC:()=>tankMat('btankC',0xe0587f,0x40101e),tankW:()=>tankMat('btankW',0x3f86dc,0x0c2244),tankB:()=>tankMat('btankB',0xdc9a2c,0x3a2608),
 capY:()=>mat('bcapy',()=>new T.MeshLambertMaterial({color:0xe8b820})),
 capB:()=>mat('bcapb',()=>new T.MeshLambertMaterial({color:0x2a62c8})),red:()=>mat('bred',()=>new T.MeshLambertMaterial({color:0xc02a20})),
 rad:()=>mat('brad',()=>new T.MeshLambertMaterial({color:0x23282e,side:T.DoubleSide})),
 floor:()=>mat('bfloor',()=>new T.MeshLambertMaterial({color:0x2b2e34,side:T.DoubleSide})),
 tabl:()=>mat('btabl',()=>new T.MeshLambertMaterial({color:0x101114,side:T.DoubleSide})),
 batt:()=>mat('bbatt',()=>new T.MeshLambertMaterial({color:0x1e252e})),lead:()=>mat('blead',()=>new T.MeshPhongMaterial({color:0xa4a8ae,shininess:70,specular:0x777777})),
 labl:()=>mat('blabl',()=>new T.MeshLambertMaterial({color:0xcfd2cc})),abox:()=>mat('babox',()=>new T.MeshLambertMaterial({color:0x3b3f45})),abl:()=>mat('babl',()=>new T.MeshLambertMaterial({color:0x4b5058})),
 clip:()=>mat('bclip',()=>new T.MeshPhongMaterial({color:0xc2c6cc,shininess:80,specular:0x888888})),cabR:()=>mat('bcabR',()=>new T.MeshLambertMaterial({color:0xb01f18})),filt:()=>mat('bfilt',()=>new T.MeshLambertMaterial({color:0xe6dfc8})),
 hose:()=>mat('bhose',()=>new T.MeshLambertMaterial({color:0x1a1b1e})),orange:()=>mat('borg',()=>new T.MeshLambertMaterial({color:0xe07a10}))};
/* petite ombre de contact : tache sombre et floue, un seul maillage fusionné par baie */
function aoTex(){let t=MT.get('aoTex');if(t) return t;
 const cv=document.createElement('canvas');cv.width=cv.height=64;const x=cv.getContext('2d'),gr=x.createRadialGradient(32,32,2,32,32,31);
 gr.addColorStop(0,'rgba(0,0,0,.62)');gr.addColorStop(.55,'rgba(0,0,0,.3)');gr.addColorStop(1,'rgba(0,0,0,0)');x.fillStyle=gr;x.fillRect(0,0,64,64);
 t=new T.CanvasTexture(cv);MT.set('aoTex',t);return t;}
const aoMat=()=>mat('bao',()=>new T.MeshBasicMaterial({map:aoTex(),transparent:true,depthWrite:false,polygonOffset:true,polygonOffsetFactor:-2,polygonOffsetUnits:-2,side:T.DoubleSide}));
/* tache posée à plat à la hauteur y, centrée en (x,z), de dimensions w × d */
function aoQuad(x,y,z,w,d){const g=new T.PlaneGeometry(w,d);g.rotateX(-PI/2);g.translate(x,y,z);return g;}
function coverTex(car){
 const k='cov'+car.eng.id;let t=MT.get(k);if(t) return t;
 const cv=document.createElement('canvas');cv.width=512;cv.height=256;const x=cv.getContext('2d');
 const gr=x.createLinearGradient(0,0,0,256);gr.addColorStop(0,'#33373d');gr.addColorStop(1,'#1d2024');x.fillStyle=gr;x.fillRect(0,0,512,256);
 x.strokeStyle='rgba(255,255,255,.07)';x.lineWidth=3;for(let i=1;i<9;i++){x.beginPath();x.moveTo(i*56,8);x.lineTo(i*56,248);x.stroke();}
 x.fillStyle='#e4e7ea';x.font='bold 62px "Barlow Condensed","Arial Narrow",Arial,sans-serif';x.textAlign='center';x.textBaseline='middle';
 let f=62;const nm=car.eng.nom.replace(/\s*\(.*\)/,'');x.font='bold '+f+'px "Barlow Condensed","Arial Narrow",Arial,sans-serif';while(x.measureText(nm).width>440&&f>22){f-=2;x.font='bold '+f+'px "Barlow Condensed","Arial Narrow",Arial,sans-serif';}
 x.fillText(nm,256,118);x.fillStyle='#9aa1a9';x.font='500 30px "Barlow Condensed","Arial Narrow",Arial,sans-serif';x.fillText(car.eng.code+(car.eng.fuel==='diesel'?' · diesel':''),256,184);
 const tx=new T.CanvasTexture(cv);tx.anisotropy=4;t=new T.MeshStandardMaterial({map:tx,roughness:.6,metalness:.1});MT.set(k,t);return t;}

/* baie électrique : moteur, onduleur, chargeur */
function evParts(add,cz,gc){
 add('grey',cyx(.15,.42,20,-.1,gc+.3,cz));add('alu',cyx(.155,.06,20,.14,gc+.3,cz));add('alu',bxg(.3,.2,.3,-.38,gc+.28,cz));
 add('orange',bxg(.46,.16,.32,.08,gc+.62,cz-.02));add('alu',bxg(.3,.1,.26,-.4,gc+.5,cz-.05));
 for(const sg of [-1,1]) add('orange',tf(new T.TubeGeometry(new T.CatmullRomCurve3([V3(.08,gc+.62,cz+.1*sg),V3(.22,gc+.5,cz+.18*sg),V3(.3,gc+.32,cz+.12*sg)]),8,.014,6,false),0,0,0));}

/* Pose la boîte de vitesses contre le volant moteur. Renvoie {c, ax, L, e} (centre, axe, longueur, point de la bride) pour js/46.
   Remplit aussi ud.gbxAncres (points des bouchons, du support, des câbles… en repère voiture) et ud.gbxBoites (boîtes englobantes). */
function placeGearbox(car,ud,pt,ctx){
 const {fw,trans,bb,bc,front}=ctx,spec=MWBOX.specOf(car);
 const bride=trans?V3(fw.x>0?bb.max.x:bb.min.x,bc.y-.02,bc.z):V3(bc.x,bc.y-.04,fw.z>0?bb.max.z:bb.min.z);
 bride.addScaledVector(fw,.03);   /* baie aérée : un petit espace entre le moteur et la boîte (le capteur de vilebrequin et le volant restent visibles) */
 const angle=Math.atan2(-fw.z,fw.x),inv=-angle,pare=V3(0,0,front?-1:1).applyAxisAngle(V3(0,1,0),inv);
 const loc=pare.toArray(),rad=pare.clone().negate().toArray();
 const g=MWBOX.build(spec,{versPareFeu:loc,versRadiateur:rad});
 /* pièces démontables : support, câbles, carter-pan ; le reste forme le groupe « gearbox » */
 const GROUPE={support:'gbSupport',cables:'gbCables',pan:'gbPan'};
 for(const pc of g.pieces){pc.geo.rotateY(angle);pc.geo.translate(bride.x,bride.y,bride.z);pt(GROUPE[pc.nom]||'gearbox',pc.cle,pc.geo);}
 ud.gbxSpec=spec;ud.gbxAncres={};ud.gbxBoites={};ud.gbxOrg=bride.clone();
 for(const k in g.ancres) if(g.ancres[k]) ud.gbxAncres[k]=MWBOX.placer(g.ancres[k],angle,bride);
 ud.gbxAngle=angle;
 for(const k in g.boites) ud.gbxBoites[k]=MWBOX.placerBoite(g.boites[k],angle,bride);
 return {c:bride.clone().addScaledVector(fw,g.longueur/2),ax:fw.clone(),L:g.longueur,e:bride.clone()};}

function engineMesh(car,o){
 car=GET(car);o=o||{};const grp=o.group,G=(grp&&grp.userData.G)||buildGeo(car),g=new T.Group();g.name='bay';
 const hw=G.hw,front=!G.rearLid,lidLo=G.lidLo,lidHi=G.lidHi,gc=G.gc;
 const ud={anchors:{},fit:null,eng:null,dispose:null};g.userData=ud;
 const moves={};   /* déplacements (mm, repère du moteur) des pièces écartées, par clé de repère */
 const acc={};const add=(k,geo)=>{(acc[k]||(acc[k]=[])).push(geo);};
 const PT={},pt=(n,k,geo)=>{(PT[n]||(PT[n]=[])).push([k,geo]);}; /* [MWG] pièces amovibles : maillages à part (js/46) */
 const th=car.ev?PI:car.loc==='front'?(car.ori==='T'?PI:PI/2):car.loc==='rear'?-PI/2:(car.ori==='T'?PI:PI/2);
 const fw=V3(Math.cos(th),0,-Math.sin(th)),trans=Math.abs(fw.x)>.5;
 let eg=null,bb=new T.Box3(),parts=null;
 const topAt=z=>G.top(z);
 const zMin=lidLo+.05,zMax=front?lidHi-.2:lidHi-.04;
 const minTop=Math.min(topAt(zMin),topAt(zMax),topAt((zMin+zMax)/2));
 const availY=minTop-.05-(gc+.13),availZ=zMax-zMin,gbL=trans&&!car.ev?(MWBOX.specOf(car).longueur+.02):trans?.34:0,availX=2*(hw-(front?.3:.26))-gbL;
 let fit={ok:true,f:1};
 if(!car.ev){
  parts=engineParts(car);ud.eng=parts;eg=new T.Group();eg.rotation.y=th;
  for(const b of parts.buckets) eg.add(mesh(b.g,emat(b)));
  /* baie aérée (js/44v) : chaque pièce séparable est écartée du bloc, vers la direction d'où on la voit */
  for(const k in parts.sep){
   if(k==='coils') continue;
   const sg=new T.Group();sg.name='sp_'+k;
   for(const b of parts.sep[k]) sg.add(mesh(b.g,emat(b)));
   const dep=MWAE.deplacement(k,parts.spots);
   if(dep){sg.position.copy(dep);moves[MWAE.cleRepere(k)]=dep;}
   eg.add(sg);}
  eg.scale.setScalar(.001);eg.updateMatrixWorld(true);bb.setFromObject(eg);
  const sz=bb.getSize(V3(0,0,0)),sx=sz.x,sy=sz.y,sz2=sz.z;
  const f=Math.max(.55,Math.min(1,availX/sx,availY/sy,availZ/sz2));
  eg.scale.setScalar(.001*f);eg.updateMatrixWorld(true);bb.setFromObject(eg);
  const c0=bb.getCenter(V3(0,0,0)),s2=bb.getSize(V3(0,0,0));
  let tx=0,tz;
  if(trans){tx=-fw.x*gbL/2;tz=zMin+s2.z/2;}else{tz=zMin+Math.max(0,(availZ-s2.z))*(front?.45:.5)+s2.z/2;}
  const ty=gc+.13+s2.y/2;
  eg.position.set(tx-c0.x,ty-c0.y,tz-c0.z);eg.updateMatrixWorld(true);bb.setFromObject(eg);
  fit={ok:false,f};
 }else{evParts(add,zMin+.3,gc);bb.set(V3(-.55,gc+.12,zMin+.05),V3(.4,gc+.72,zMin+.55));fit={ok:true,f:1};}
 /* position (car coords) d'un point du moteur en mm */
 const ep=v=>v.clone().multiplyScalar(.001*(fit.f||1)).applyAxisAngle(V3(0,1,0),th).add(eg?eg.position:V3(0,0,0));
 const bc=bb.getCenter(V3(0,0,0)),bs=bb.getSize(V3(0,0,0));
 const lx=hw-.4,zF=lidHi-.12;
 /* boîte de vitesses : modèle de js/07c (manuelle, automatique, double embrayage), posée contre le volant moteur */
 if(!car.ev) ud.gear=placeGearbox(car,ud,pt,{fw,trans,bb,bc,front});
 /* plancher, tablier, traverse, charnières */
 /* plancher de la baie : deux bandes latérales seulement, le dessous du moteur reste dégagé (vue par en dessous) */
 for(const sg of [-1,1]){const x0=sg>0?bb.max.x+.04:-(hw-.12),x1=sg>0?hw-.12:bb.min.x-.04;if(x1-x0>.04) add('floor',bxg(x1-x0,.02,lidHi-lidLo,(x0+x1)/2,gc+.1,(lidLo+lidHi)/2));}
 add('tabl',bxg(2*(hw-.1),Math.max(.2,minTop-gc),.03,0,gc+(minTop-gc)/2,lidLo+.012));
 for(const sg of [-1,1]) add('grey',bxg(.07,.05,.07,sg*hw*.5,G.pivY-.02,lidLo+.02));
 if(front){add('floor',bxg(2*(hw-.1),.3,.05,0,gc+.28,lidHi-.02));add('floor',bxg(2*(hw-.12),.06,.06,0,topAt(lidHi)-.05,lidHi-.03));}
 /* radiateur + ventilateur (à l'avant uniquement) */
 if(front){
  const rz=lidHi-.065;add('rad',bxg(2*(hw-.3),.4,.045,0,gc+.4,rz));for(let i=-4;i<=4;i++) add('grey',bxg(.012,.38,.048,i*(hw-.3)/4.5,gc+.4,rz));
  add('hose',cyz(.17,.07,22,trans?-fw.x*.2:0,gc+.4,rz-.075));add('blk',bxg(.36,.36,.07,trans?-fw.x*.2:0,gc+.4,rz-.075));
  for(let i=0;i<7;i++){const a=i/7*TAU;add('plas',bxg(.14,.012,.05,Math.cos(a)*.08+(trans?-fw.x*.2:0),gc+.4+Math.sin(a)*.08,rz-.115,0,0,a));}
  /* tourelles de suspension et passages de roues */
  for(const sg of [-1,1]){pt('arches','grey',cyg(.07,.09,.2,14,sg*(hw-.34),.78,G.afz));pt('arches','rad',tf(new T.CylinderGeometry(G.tF.rt+.07,G.tF.rt+.07,.3,26,1,true,0,PI),sg*(hw-.15),G.tF.rt,G.afz,0,0,PI/2));}}
 /* boîte à air, batterie, vase d'expansion, lave-glace, liquide de frein */
 const sx2=bb.max.x+.1,sx1=bb.min.x-.1;
 const bx=Math.min(hw-.3,Math.max(sx2+.1,lx*.8)),ax=-Math.min(hw-.3,Math.max(-sx1+.1,lx*.8));
 const batZ=front?zF-.2:(lidLo+lidHi)/2+.2,batY=Math.max(gc+.16,front?.58:gc+.2);
 add('floor',bxg(.3,.025,.24,bx,batY-.1,batZ));   /* plateau de batterie */
 pt('battery','batt',bxg(.24,.18,.17,bx,batY,batZ));pt('battery','plas',bxg(.245,.012,.175,bx,batY+.09,batZ));
 pt('battery','labl',bxg(.12,.1,.004,bx,batY-.01,batZ+.087));pt('battery','red',bxg(.045,.03,.004,bx-.035,batY+.02,batZ+.0875));
 for(const sg of [-1,1]){pt('battery','lead',cyg(.011,.011,.03,10,bx+sg*.08,batY+.105,batZ-.04));pt('battery',sg<0?'cabR':'blk',bxg(.034,.026,.04,bx+sg*.08,batY+.118,batZ-.04));pt('battery','lead',cyg(.004,.004,.04,6,bx+sg*.08+.012,batY+.118,batZ-.04));}
 pt('battery','lead',bxg(.28,.012,.025,bx,batY+.1,batZ+.02));pt('battery','lead',cyg(.005,.005,.2,6,bx+.125,batY,batZ+.02));pt('battery','lead',cyg(.005,.005,.2,6,bx-.125,batY,batZ+.02));
 pt('battery','cabR',tf(new T.TubeGeometry(new T.CatmullRomCurve3([V3(bx-.08,batY+.125,batZ-.04),V3(bx-.08,batY+.15,batZ-.12),V3(bx*.5,batY+.1,batZ-.2)]),10,.008,6,false),0,0,0));
 pt('battery','blk',tf(new T.TubeGeometry(new T.CatmullRomCurve3([V3(bx+.08,batY+.125,batZ-.04),V3(bx+.1,batY+.08,batZ-.12),V3(bx+.06,batY,batZ-.2)]),10,.008,6,false),0,0,0));
 const abZ=front?zF-.22:(lidLo+lidHi)/2-.2,abY=front?.62:Math.min(minTop-.22,gc+.42);
 if(!car.ev){add('floor',bxg(.38,.025,.28,ax,abY-.1,abZ));pt('airbox','abox',bxg(.32,.17,.22,ax,abY,abZ));pt('airbox','abl',bxg(.325,.02,.225,ax,abY+.085,abZ));
  for(const sx of [-.13,.13]) for(const sz of [-.09,.09]) pt('airbox','clip',bxg(.03,.022,.022,ax+sx,abY+.098,abZ+sz));
  for(const sz of [-.06,0,.06]) pt('airbox','abl',bxg(.26,.008,.012,ax,abY+.097,abZ+sz));
  pt('airbox','hose',tf(new T.CylinderGeometry(.045,.045,.34,12),ax+.04,abY,abZ+.22,PI/2,0,0));pt('airbox','abox',cyz(.055,.04,14,ax+.04,abY,abZ+.4));pt('airbox','clip',bxg(.05,.012,.012,ax+.04,abY+.056,abZ+.4));}
 if(!car.ev){const ip=parts&&parts.anchors.intake?ep(parts.anchors.intake):V3(bc.x,bb.max.y-.05,bc.z);
  const cv=new T.CatmullRomCurve3([V3(ax,abY+.02,abZ-.1),V3((ax+ip.x)/2,abY+.08,abZ-.1),V3(ip.x,Math.min(ip.y,minTop-.08),ip.z)]);add('hose',new T.TubeGeometry(cv,12,.032,8,false));}
 const vz=front?lidLo+.14:(lidLo+lidHi)/2,vx=front?Math.min(hw-.45,Math.max(.25,bb.max.x*.0+.3)):-.4;
 pt('coolant','tankC',bxg(.17,.17,.12,vx,minTop-.17,vz));pt('coolant','capY',cyg(.03,.03,.025,12,vx,minTop-.065,vz));
 const hoseC=new T.CatmullRomCurve3([V3(vx,minTop-.24,vz),V3(vx*.6,gc+.5,vz+.15),V3(bc.x*.5,bc.y+.1,bc.z)]);add('hose',new T.TubeGeometry(hoseC,10,.012,6,false));
 const wz=front?zF-.02:(lidLo+lidHi)/2-.05;add('floor',bxg(.2,.025,.22,-(hw-.34),(front?.5:gc+.2)-.1,wz));pt('washer','tankW',bxg(.14,.2,.16,-(hw-.34),front?.5:gc+.2,wz));pt('washer','capB',cyg(.028,.028,.03,12,-(hw-.34),(front?.5:gc+.2)+.115,wz));
 const bfx=Math.min(hw-.12,Math.max(.36,bb.max.x+.1)),bfy=Math.min(minTop-.1,.78);add('hose',cyz(.1,.12,18,.32,bfy-.12,lidLo+.1));pt('brakeFluid','tankB',bxg(.09,.09,.07,bfx,bfy,lidLo+.1));pt('brakeFluid','capY',cyg(.02,.02,.02,10,bfx,bfy+.055,lidLo+.1));
 /* cache-moteur et bouchons */
 let covBox=null;
 if(!car.ev&&parts){
  const src=parts.lay==='F'?null:(parts.lay==='V'&&parts.plenum?parts.plenum:parts.cover);
  if(src){const pts=[];for(const x of [src.min.x,src.max.x]) for(const y of [src.min.y,src.max.y]) for(const z of [src.min.z,src.max.z]) pts.push(ep(V3(x,y,z)));covBox=new T.Box3().setFromPoints(pts);}
  if(covBox&&moves.valveCover) covBox.translate(ep(moves.valveCover).sub(ep(V3(0,0,0))));   /* le cache-moteur monte avec le couvre-culasse */
  ud.cover=covBox;
  if(covBox){const cs=covBox.getSize(V3(0,0,0)),cc=covBox.getCenter(V3(0,0,0)),topY=covBox.max.y+.008;
   const w=Math.max(.2,cs.x*.92),d=Math.max(.16,Math.min(cs.z*.9,.34));add('plas',bxg(w,.014,d,cc.x,topY,cc.z));
   const pl=new T.Mesh(new T.PlaneGeometry(w*.9,d*.88),coverTex(car));pl.rotation.x=-PI/2;pl.position.set(cc.x,topY+.0085,cc.z);pl.name='cover';g.add(pl);ud.coverPlate=pl;}}
 const A=ud.anchors,setA=(k,v)=>{A[k]=v.clone();};
 const ocp=parts&&parts.anchors.oilCap?ep(parts.anchors.oilCap):V3(bc.x,bb.max.y,bc.z);
 if(covBox) ocp.y=Math.max(ocp.y,covBox.max.y+.02);   /* le bouchon dépasse du cache-moteur (sinon il serait enterré sous la plaque) */
 setA('oilCap',ocp);if(!car.ev) pt('oilCap','capY',cyg(.034,.034,.022,14,ocp.x,ocp.y+.012,ocp.z));
 /* jauge : c'est celle du moteur (js/07), tige et anneau jaune ; son anneau sert de cible */
 setA('dipstick',ocp.clone().add(V3(.0,-.02,front?.1:-.1)));
 setA('alternator',parts&&parts.anchors.alternator?ep(parts.anchors.alternator):V3(bb.min.x,bc.y,bc.z));
 setA('coils',parts&&parts.anchors.coils?ep(parts.anchors.coils):bc);setA('timing',parts&&parts.anchors.timing?ep(parts.anchors.timing):bc);
 /* repères visibles de chaque pièce du moteur : cibles des gestes (js/46) ; ud.dirs = direction d'où la pièce se voit (repère de la voiture) */
 ud.dirs={};ud.names={};
 if(parts&&parts.spots) for(const k in parts.spots){const q=parts.spots[k];if(k==='coils'||k==='oilCap') continue;A[k]=ep(moves[k]?q.p.clone().add(moves[k]):q.p);ud.names[k]=[q.name,q.desc];ud.dirs[k]=q.d.clone().applyAxisAngle(V3(0,1,0),th);}
 if(A.dip) A.dipstick=A.dip.clone();
 if(ud.gbxAncres){
  const NOMS={vidange:'gbVidange',remplissage:'gbRemplissage',support:'gbSupport',cables:'gbCables',sortieCardan:'gbSortie',joint:'gbJoint',refroidisseur:'gbRefroid',filtre:'gbFiltre',selection:'gbSelection'};
  for(const k in NOMS) if(ud.gbxAncres[k]) A[NOMS[k]]=ud.gbxAncres[k].clone();
  if(A.oilFilter&&ud.dirs.oilFilter) A.oilFilterBout=A.oilFilter.clone().addScaledVector(ud.dirs.oilFilter,.1);   /* bout du filtre : le point le plus exposé */
  ud.dirs.gbVidange=V3(0,-1,0);ud.dirs.gbFiltre=V3(0,-1,0);ud.dirs.gbSupport=V3(0,1,0);
  ud.dirs.gbRemplissage=V3(Math.sin(ud.gbxAngle||0),0,Math.cos(ud.gbxAngle||0));}
 if(!car.ev&&!A.maf){const mp=V3(ax+.04,abY+.052,abZ+(front?.2:.3));A.maf=mp;pt('maf','grey',bxg(.07,.04,.075,mp.x,mp.y-.012,mp.z));pt('maf','blk',bxg(.03,.028,.03,mp.x,mp.y+.03,mp.z));pt('maf','clip',bxg(.07,.008,.012,mp.x,mp.y+.01,mp.z+.045));}
 if(!A.egr&&A.throttle) A.egr=A.throttle.clone();
 setA('battery',V3(bx,batY,batZ));setA('airbox',V3(ax,abY,abZ));setA('coolant',V3(vx,minTop-.17,vz));setA('washer',V3(-(hw-.34),front?.5:gc+.2,wz));setA('brakeFluid',V3(bfx,bfy,lidLo+.1));
 setA('bay',V3(0,gc+.06,G.bayZ));setA('hoodPivot',V3(0,G.pivY,lidLo));
 if(front){setA('radiator',V3(0,gc+.4,lidHi-.065));setA('fan',V3(trans?-fw.x*.2:0,gc+.4+.15,lidHi-.065-.115));}
 A.coolHose=hoseC.getPoint(.3);
 /* petites ombres de contact : sous le moteur, la boîte, les plateaux,  */
 {const ao=[],fy=gc+.113;
  const q=(x,y,z,w,d,vert)=>{const g=new T.PlaneGeometry(w,d);if(!vert) g.rotateX(-PI/2);g.translate(x,y,z);ao.push(g);};
  if(!car.ev){q(bc.x,fy,bc.z,bs.x*1.15+.1,bs.z*1.15+.1);}
  q(bx,batY-.085,batZ,.46,.38);if(!car.ev) q(ax,abY-.085,abZ,.52,.42);q(-(hw-.34),(front?.5:gc+.2)-.085,wz,.34,.36);
  const pos=[],uv=[],idx=[];let off=0;
  for(const g of ao){const pa=g.attributes.position.array,ua=g.attributes.uv.array,ia=g.index.array;for(let i=0;i<pa.length;i++) pos.push(pa[i]);for(let i=0;i<ua.length;i++) uv.push(ua[i]);for(let i=0;i<ia.length;i++) idx.push(ia[i]+off);off+=pa.length/3;g.dispose();}
  const og=new T.BufferGeometry();og.setAttribute('position',new T.Float32BufferAttribute(pos,3));og.setAttribute('uv',new T.Float32BufferAttribute(uv,2));og.setIndex(idx);
  const am=mesh(og,aoMat());am.name='bay_ao';am.renderOrder=2;am.raycast=()=>{};g.add(am);}
 /* regroupe par matériau */
 /* appels de dessin : toutes les matières opaques et sans texture d'un même ensemble (panneaux fixes, puis chaque pièce amovible)
    sont fondues en un seul maillage à couleurs par sommet ; les bocaux (transparents, couleur du liquide lue par le test 28) restent à part */
 const fixes={};
 for(const k in acc){if(opaqueVC(BAYM[k]())) fixes[k]=acc[k];else{const m=mesh(merge(acc[k]),BAYM[k]());m.name='bay_'+k;g.add(m);}}
 if(Object.keys(fixes).length){const m=mesh(fondreVC(fixes),bayVC());m.name='bay_fixe';g.add(m);}
 ud.parts={};for(const n in PT){const gr=new T.Group();gr.name='p_'+n;{const by={},vc={};for(const [k,geo] of PT[n]) (by[k]||(by[k]=[])).push(geo);
  for(const k in by){if(!BOCAUX.test(n)&&opaqueVC(BAYM[k]())) vc[k]=by[k];else gr.add(mesh(by[k].length>1?merge(by[k]):by[k][0],BAYM[k]()));}
  const nk=Object.keys(vc).length;
  if(nk===1){const k=Object.keys(vc)[0];gr.add(mesh(vc[k].length>1?merge(vc[k]):vc[k][0],BAYM[k]()));}
  else if(nk>1) gr.add(mesh(fondreVC(vc),bayVC()));}
  g.add(gr);ud.parts[n]=gr;}
 ud.ep=ep;ud.th=th;ud.fw=fw;ud.bbox=bb;ud.coils=parts?(parts.coilPts||[]).map(q=>({p:ep(q.p),a:q.a.clone().applyAxisAngle(V3(0,1,0),th).normalize(),r:q.r*.001*(fit.f||1),h:q.h*.001*(fit.f||1)})):[];ud.sepKeys=parts?Object.keys(parts.sep||{}):[];ud.minTop=minTop;
 if(eg){eg.name='engine';g.add(eg);}
 /* tient-il dans la baie ? */
 const zb0=lidLo,zb1=lidHi,xb=hw-.1;
 fit.box={min:{x:bb.min.x,y:bb.min.y,z:bb.min.z},max:{x:bb.max.x,y:bb.max.y,z:bb.max.z}};fit.bay={x0:-xb,x1:xb,y0:gc,y1:minTop,z0:zb0,z1:zb1};
 fit.size={x:bs.x,y:bs.y,z:bs.z};
 if(!car.ev) fit.ok=bb.min.x>=-xb-.001&&bb.max.x<=xb+.001&&bb.min.y>=gc-.001&&bb.max.y<=minTop+.001&&bb.min.z>=zb0-.001&&bb.max.z<=zb1+.001;
 ud.fit=fit;
 ud.dispose=()=>{for(const n in ud.parts) ud.parts[n].traverse(m=>{if(m.isMesh&&m.geometry) m.geometry.dispose();});g.traverse(m=>{if(m.isMesh&&m.parent===g&&m.geometry&&m.name.indexOf('bay_')===0) m.geometry.dispose();if(m.name==='cover'&&m.geometry) m.geometry.dispose();});if(!car.ev) engineRelease(car.eng.id);if(g.parent) g.parent.remove(g);};
 return g;}
const bayBuilt=g=>!!(g&&g.userData&&g.userData.bay);

/* ═══════════ 10. Branchement sur le socle ═══════════ */
const oldCarMesh=MW.carMesh;
MW.carMesh=function(o){
 o=o||{};
 try{
  let car=o.model?GET(o.model):null;
  if(!car) car=pick(o.kind&&['citadine','berline','suv','utilitaire','sport'].includes(o.kind)?o.kind:'berline');
  const g=makeCar(car,o);if(nightOn===null) setNight(!!(MW.isNight&&MW.isNight()));return g;
 }catch(err){console.error('MWCARS.carMesh',err);return oldCarMesh(o);}};
/* js/41 : les clientèles des garages (MODELS, tuples [marque, modèle + moteur, kind, id]) deviennent des voitures réelles, mises à jour sur place */
try{const D=window.__mwj&&window.__mwj.noirData&&window.__mwj.noirData.MODELS;
 if(D) for(const z of ['garage1','garage2','garage3','garage4']){if(!D[z]) D[z]=[];D[z].length=0;for(const c of pool(z)) D[z].push(tuple(c));}}catch(err){console.error('MWCARS.MODELS',err);}
let nf0=0;
/* niveau de détail des voitures : au-delà de 28 m de la caméra, les freins (cachés derrière les jantes) ne sont plus dessinés ;
   une voiture dont le capot est ouvert (moteur de baie) garde tout. */
const LOD_D2=28*28;
function lodCars(){
 const cam=MW.cam,sc=MW.scene;if(!cam||!sc) return;
 for(const g of sc.children){
  const u=g.userData;if(!u||!u.brakes||!u.mdl) continue;
  const dx=g.position.x-cam.position.x,dz=g.position.z-cam.position.z,far=!u.bay&&dx*dx+dz*dz>LOD_D2;
  if(u.lodFar===far) continue;u.lodFar=far;
  /* on ne rend visibles que les freins que ce niveau de détail a lui-même cachés (js/46 en masque d'autres lors des gestes) */
  if(far){u.lodHid=[];for(const k in u.brakes){const b=u.brakes[k];if(b&&b.visible){b.visible=false;u.lodHid.push(b);}}}
  else if(u.lodHid){for(const b of u.lodHid) b.visible=true;u.lodHid=null;}}}
MW.on('tick',dt=>{if(++nf0%3===0) track();if(nf0%6===0) lodCars();pumpPrep(dt);});
MW.on('minute',()=>{try{setNight(!!MW.isNight());}catch(e){}});
MW.on('start',()=>{try{setNight(!!MW.isNight());}catch(e){}});

const api={list:CARS,ENG,get:GET,ids:()=>CARS.map(c=>c.id),byCat,pool,pick,tuple,label,toS,checkS,applies,partName,partPrice,oilL:c=>GET(c).eng.oilL,
 fullName,engineMesh,buildBay,bayBuilt,anchor,anchorWorld,setPlate,build:makeCar,geo:buildGeo,preparer,POOL,
 dims:c=>{c=GET(c);return c?{L:c.L,W:c.W,H:c.H,WB:c.WB}:null;},
 /* termine tout de suite la préparation à l'avance (moteurs des voitures proches, programmes de la baie) : outil de test, le jeu la fait image par image */
 prechauffer:()=>{for(const [id,job] of [...PREP]){let r;do{r=job.next();}while(!r.done);PREP.delete(id);}
  if(warmOn){let n=0;while(n++<200&&(WARM.list===null||WARM.i<WARM.list.length||WARM.grp)&&WARM.i<1e9) warmStep();}return true;},
 precompileHidden,stats:()=>({prep:PREP.size,warm:WARM.i,warmOn,geo:Object.keys(GEO).length,engines:Object.keys(ECACHE),built,freed,live:LIVE.size,engBuilt}),
 track,
 /* points d'interaction du capot, de la cabine et des roues autour de la voiture posée (décalages locaux {x,z} : x = côté gauche, z = avant) */
 pts(c){c=GET(c);const G=buildGeo(c),hw=G.hw;
  return {capot:{x:0,z:G.rearLid?G.lidLo-.9:G.lidHi+.9},cabine:{x:hw+.8,z:G.sx*0+(G.afz+G.arz)/2},dessous:{x:0,z:(G.afz+G.arz)/2},FL:{x:hw+.8,z:G.afz},FR:{x:-(hw+.8),z:G.afz},RL:{x:hw+.8,z:G.arz},RR:{x:-(hw+.8),z:G.arz}};}};
window.__mwcars=api;
return api;
})();
