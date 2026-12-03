'use strict';
/* ───────── Mode « Mécanicien » — ATELIER : caméra qui tourne autour de la zone de travail ─────────

   Pourquoi : viser une vis de 1 cm avec le centre de l'écran, à 2 m, est pénible. En appuyant sur E devant un élément mécanique
   (filtre, bouchon, roue, étrier, bougie, batterie, courroie…), le joueur passe en « mode atelier » : la caméra glisse vers un
   cadrage serré, le joueur reste immobile, la souris devient un pointeur libre. On travaille alors à la souris :
     · glisser avec le CLIC DROIT (ou à DEUX DOIGTS) : tourner autour de la zone ; MOLETTE (ou pincement) : s'approcher / s'éloigner ;
     · Z Q S D (ou W A S D, ou les flèches) : passer à la zone voisine (capot, roues, dessous, habitacle…) ; les boutons en bas à
       gauche font la même chose d'un clic ;
     · au survol, la pièce est entourée (halo de js/46), avec son nom et son état ;
     · un CLIC sur une pièce ouvre un petit menu des actions possibles (js/46m) : le geste se fait tout seul, avec le bon outil ;
     · les carrosseries qui cachent la zone deviennent semi-transparentes ;
     · Échap ou E (ou le bouton « Retour ») : retour à la vue à pied. Le mode classique reste dans les réglages des gestes (G).

   Comment ça marche, en cinq morceaux :
   1. LES ZONES : chaque cible du rig (js/46) appartient à une zone (une roue, le dessous, la baie moteur, l'habitacle, le poste
      pont + servante, le sol sous la voiture). Les positions viennent des cibles elles-mêmes : rien n'est écrit en dur, donc cela marche
      sur toutes les voitures, pont levé ou non.
   2. LE CADRAGE : un centre, une distance et deux angles (azimut, élévation). À l'entrée, on essaie plusieurs angles et on garde le
      premier où aucune pièce de carrosserie ne cache les cibles (par-dessous pour le dessous, par-dessus pour la baie moteur).
   3. LA CAMÉRA : js/40 appelle `MW.camHook` juste avant le rendu ; on y mélange la caméra normale du joueur et la caméra d'atelier.
      La sortie rejoint donc toujours la vue du joueur, même s'il a bougé.
   4. LE POINTEUR : sa position donne un rayon à js/46 (`MWG.setAimRay`) qui choisit la cible survolée.
   5. LA TRANSPARENCE : les maillages de carrosserie entre la caméra et le centre sont rendus semi-transparents (clonés, puis rendus).

   ═══ API `MWZ` ═══
   MWZ.enter(cible)        entre en mode atelier, cadré sur une cible du rig (faux si impossible)
   MWZ.leave(immediat)     retour à la vue à pied (immediat = sans animation)
   MWZ.active() / ready()  vrai dès l'entrée jusqu'à la fin du retour / une fois le cadrage atteint
   MWZ.estDirect(cible)    vrai pour les cibles qui gardent le geste direct avec E (servante, pont, capot, portières, bac, noms)
   MWZ.zones()             zones disponibles maintenant : [{cle, nom, ids, centre}] ; MWZ.allerA(cle) : cadre cette zone
   MWZ.projeter(cible)     position écran {x, y, derriere} d'une cible (pixels de la page) ; MWZ.screenOf(id) idem par identifiant
   MWZ.infoHtml()          nom et état de la pièce survolée (affichés par js/46)
   MWZ.tourner(az, el) / MWZ.approcher(facteur)   mêmes effets que la souris (utile aux tests)
   MWZ.state() · cachees() · chevauchements()     états pour les tests
   Réglage : MW.S.gest.zoom (faux = mode classique) ; touche G.
   Points d'accroche : MW.camHook, keyHook, frozen, releaseLock (js/40) ; MWG.setAimRay, aimNow, actsOf, worldOf… (js/46) ;
   MWM.ouvrir / fermer / tick (js/46m : menu d'actions). */
const MWZ=(()=>{
const T=THREE,PI=Math.PI;
const rad=d=>d*PI/180;
const lissage=k=>k*k*(3-2*k);

/* ═══════════ Réglages (modifiables sans risque) ═══════════ */
const DUREE_ENTREE=.42;       /* secondes : glissement vers le cadrage */
const DUREE_SORTIE=.36;       /* secondes : retour à la vue normale */
const RAYON_GROUPE=.38;       /* mètres : cibles voisines de l'élément visé, cadrées avec lui à l'entrée */
const RAYON_VUE=1.5;          /* mètres : cibles autour du centre qui reçoivent une pastille et peuvent être visées */
const RAYON_MIN=.10;          /* mètres : on ne cadre jamais plus serré que cela (une seule vis) */
const RAYON_MIN_ROUE=.24;     /* idem pour une roue ou un frein : ils doivent occuper environ 70 % de la hauteur de l'écran */
const RAYON_MAX=.55;
const RAYON_ZONE_MAX=1.2;     /* mètres : taille maximale d'une zone entière (la baie moteur, le dessous) */
const RAYON_CIBLE_MAX=.14;    /* une cible plus grosse que cela (la roue) compte comme si elle faisait cette taille */
const TOLERANCE_OBSTACLE=.09; /* mètres : un obstacle si près de la cible est la pièce elle-même, pas un écran devant elle */
const DISTANCE_MIN=.26,DISTANCE_MAX=1.9;
const MARGE=1.3;              /* > 1 : de l'air autour du groupe */
const HAUTEUR_MIN_CAMERA=.55; /* la caméra ne descend jamais dans le sol */
const ELEVATION_MAX=rad(85);
const VITESSE_AZIMUT=.006,VITESSE_ELEVATION=.005;   /* radians par pixel de glissement */
const OPACITE_VOILE=.22;      /* opacité des carrosseries qui cachent la zone */
const PASTILLE_MIN=14,PASTILLE_MAX=110,PASTILLE_DISCRETE=9; /* pixels */
const SEUIL_CLIC=6;           /* pixels : en dessous, un appui-relâché est un clic et non un glissement */
/* cibles qui gardent le geste direct avec E hors atelier (une seule action rapide) */
const DIRECTS=/^(servante|lift|hood|door|pdoor|pedal|bac|nm:)/;
/* touches : direction de la zone voisine (par rapport à la voiture) ; les autres touches de marche sont sans effet */
const DIRECTION_TOUCHE={z:'avant',w:'avant',ArrowUp:'avant',s:'arriere',ArrowDown:'arriere',q:'gauche',a:'gauche',ArrowLeft:'gauche',
 d:'droite',ArrowRight:'droite'};
const TOUCHES_MARCHE=Object.keys(DIRECTION_TOUCHE).concat([' ','Shift']);
const ZONES_LARGES=['pont','servante','sol','habitacle','rouesol'];   /* zones dont la cible est petite au milieu d'un grand objet */
const NOMS_ROUES={FL:'Roue avant gauche',FR:'Roue avant droite',RL:'Roue arrière gauche',RR:'Roue arrière droite'};
const NOMS_ZONES={dessous:'Dessous',baie:'Moteur',habitacle:'Habitacle',pont:'Commande du pont',servante:'Servante à outils',sol:'Bac de vidange'};

/* ═══════════ État ═══════════ */
const Z={
 on:false,sortie:false,k:0,       /* ouvert ; retour en cours ; progression 0 (vue normale) → 1 (cadrage atteint) */
 centre:new T.Vector3(),centreCible:new T.Vector3(),   /* point autour duquel la caméra tourne (actuel, souhaité) */
 dist:.6,distCible:.6,az:0,azCible:0,el:0,elCible:0,    /* distance, azimut et élévation (actuels, souhaités) */
 oeil:new T.Vector3(),            /* position des yeux du joueur à l'entrée (côté d'où l'on regarde) */
 zone:null,                       /* clé de la zone cadrée */
 groupe:[],                       /* cibles autour du centre */
 ptr:{x:0,y:0},                   /* pointeur, en pixels de la page */
 doigts:new Map(),                /* pointeurs enfoncés : id → {x, y, x0, y0, t0, bouton, bouge} */
 pincement:0,                     /* distance entre deux doigts à l'image précédente */
 verrou:false,                    /* le pointeur était verrouillé (souris) : on le reverrouille en sortant */
 ui:null,pastilles:new Map(),dessin:[],
 voile:new Map(),                 /* maillage → matériau d'origine, pour les carrosseries rendues transparentes */
 decor:[],                        /* maillages du décor proches de la zone (colonnes du pont…) */
 image:0};
const api={};
const v1=new T.Vector3(),v2=new T.Vector3(),v3=new T.Vector3(),m1=new T.Matrix4();
const rig=()=>MWG.rig();
const lookEl=()=>document.getElementById('mwLook');
const racineEl=()=>document.getElementById('mwRoot');

/* ═══════════ 1. Cibles et zones ═══════════ */
/* une cible est « utilisable » si elle est visible maintenant et a au moins une action */
function utilisable(t){
 const o=typeof t.o==='function'?t.o():t.o;
 if(!o||!MWG.visOf(o.parent||o)) return false;
 const acts=MWG.actsOf(t);
 if(!acts.length) return false;
 /* même règle que la visée de js/46 : une cible cachée (plaquette sortie…) reste visable tant qu'on peut y faire quelque chose */
 return !(t.vis&&!t.vis())||acts.some(a=>!a.why&&!a.insp);}
/* un vrai geste : ni refusé, ni simple inspection */
const estGeste=a=>!!a&&!a.why&&!a.insp;
api.estDirect=t=>DIRECTS.test(t.id);
const RE_ROUE=/^(nut|wheel|bb|cal|disc|gb|pad|piston):(?:\w+:)?(FL|FR|RL|RR)/;
/* roue la plus proche d'une pièce de roue (amortisseur, rotule…) : on regarde la position de ses roues */
function roueProche(t){
 const p=MWG.worldOf(t,new T.Vector3());let meilleure=null,d0=1e9;
 for(const S in rig().wh||{}){
  const d=rig().wh[S].wh.getWorldPosition(v3).distanceTo(p);
  if(d<d0){d0=d;meilleure=S;}}
 return meilleure?'roue:'+meilleure:'dessous';}
/* la roue de ce côté est-elle déposée (posée au sol) ? Elle a alors sa propre zone, le moyeu et les freins gardent la leur */
function roueDeposee(S){
 const g=rig().c.g;
 return !!(g&&g.w&&g.w[S]&&g.w[S].o);}
/* zone d'une cible : 'roue:FL'…, 'dessous', 'baie', 'habitacle', 'pont', 'servante' ou 'sol' (bac) */
function cleDeZone(t){
 const id=t.id,roue=RE_ROUE.exec(id);
 if(roue) return roueDeposee(roue[2])&&roue[1]==='wheel'?'rouesol:'+roue[2]:'roue:'+roue[2];
 if(id==='servante') return 'servante';
 if(id==='lift') return 'pont';
 if(id==='bac') return 'sol';
 if(/^(door|pdoor|pedal)$/.test(id)) return 'habitacle';
 if(id==='plug'||id==='filt'||/^sk:/.test(id)) return 'dessous';
 if(id==='hood'||/^(bp|cr|oilcap|fun|dip|nm):?/.test(id)) return 'baie';
 const m=/^(?:pt|fx|cv):([^:]+)/.exec(id),p=m&&MWJ.PARTS[m[1]];
 if(!p) return 'baie';
 if(p.zone==='dessous') return 'dessous';
 if(p.zone==='cabine') return 'habitacle';
 return p.zone==='roue'?roueProche(t):'baie';}
const nomDeZone=cle=>{
 if(cle.startsWith('roue:')) return NOMS_ROUES[cle.slice(5)];
 if(cle.startsWith('rouesol:')) return NOMS_ROUES[cle.slice(8)]+' (au sol)';
 return NOMS_ZONES[cle]||cle;};
/* type d'angle de vue pour une zone : par-dessous, par-dessus (baie moteur) ou naturel */
const typeDeVue=cle=>cle==='dessous'?'dessous':cle==='baie'?'capot':null;
const rayonDeCible=t=>Math.min(t.r||.05,RAYON_CIBLE_MAX);
/* cibles utilisables proches d'un point (monde) */
function ciblesAutour(point,rayon){
 return rig().tg.filter(t=>{
  const p=MWG.worldOf(t,v1);
  return p&&p.distanceTo(point)<=rayon&&utilisable(t);});}
/* rayon de cadrage d'une roue : proportionnel à la taille de son pneu (une roue de SUV est plus grande que celle d'une citadine) ;
   `cle` est une clé de zone ('roue:FL') ou l'identifiant d'une cible de roue ('nut:FL:2') */
function rayonDeRoue(cle){
 const m=/(FL|FR|RL|RR)/.exec(cle),wh=m&&rig().wh&&rig().wh[m[1]];
 return wh&&wh.rt?Math.max(RAYON_MIN_ROUE,wh.rt*.9):RAYON_MIN_ROUE;}
/* boîte englobante des cibles utilisables d'une liste → {centre, rayon} ; une roue ou ses écrous : cadre plus large */
function boiteDe(liste,rayonMax){
 const boite=new T.Box3();
 for(const t of liste){
  if(!utilisable(t)) continue;
  const p=MWG.worldOf(t,v1);if(!p) continue;
  const r=rayonDeCible(t);
  boite.expandByPoint(v2.copy(p).addScalar(r));
  boite.expandByPoint(v2.copy(p).addScalar(-r));}
 if(boite.isEmpty()) return null;
 const cibleRoue=liste.find(t=>/^(wheel|nut):/.test(t.id));
 const centre=boite.getCenter(new T.Vector3());
 const rayon=Math.min(rayonMax||RAYON_MAX,Math.max(cibleRoue?rayonDeRoue(cibleRoue.id):RAYON_MIN,boite.getSize(v3).length()/2));
 return {centre,rayon};}
/* écarte les cibles très éloignées du reste de la zone (elles ne comptent pas dans le cadrage) */
function sansAberrantes(membres,rayon){
 if(membres.length<3) return membres;
 const pts=membres.map(t=>MWG.worldOf(t,new T.Vector3()));
 const med=axe=>pts.map(p=>p[axe]).sort((a,b)=>a-b)[pts.length>>1];
 const centre=new T.Vector3(med('x'),med('y'),med('z'));
 const gardees=membres.filter((t,i)=>pts[i]&&pts[i].distanceTo(centre)<=rayon);
 return gardees.length?gardees:membres;}
/* zones disponibles maintenant (une zone sans cible utilisable n'existe pas) */
function zonesActuelles(){
 const parCle=new Map();
 for(const t of rig().tg){
  if(!utilisable(t)) continue;
  const cle=cleDeZone(t);
  if(!parCle.has(cle)) parCle.set(cle,[]);
  parCle.get(cle).push(t);}
 const zones=[];
 for(const [cle,membres] of parCle){
  const proches=sansAberrantes(membres,1.1);
  const boite=boiteDe(proches,RAYON_ZONE_MAX);
  if(boite) zones.push({cle,nom:nomDeZone(cle),membres:proches,tous:membres,centre:boite.centre,rayon:boite.rayon});}
 const ordre=['baie','dessous','habitacle','pont','servante','sol'];
 return zones.sort((a,b)=>(ordre.indexOf(a.cle)+1||9)-(ordre.indexOf(b.cle)+1||9)||a.cle.localeCompare(b.cle));}
api.zones=()=>Z.on?zonesActuelles().map(z=>({cle:z.cle,nom:z.nom,ids:z.tous.map(t=>t.id),centre:z.centre.clone()})):[];

/* ═══════════ 2. Le cadrage ═══════════ */
/* distance à laquelle un cercle de rayon `rayon` remplit l'écran (dans la plus petite des deux directions) */
function distanceDeCadrage(rayon){
 const cam=MW.cam,fovV=cam.fov*PI/180,fovH=2*Math.atan(Math.tan(fovV/2)*cam.aspect);
 const d=rayon/Math.sin(Math.min(fovV,fovH)/2)*MARGE;
 return Math.min(DISTANCE_MAX,Math.max(DISTANCE_MIN,d));}
/* ── choix de l'angle de vue ──
   Pièce sous une voiture levée : par-dessous (comme le mécanicien debout sous le pont). Pièce de la baie : au-dessus du moteur, regard
   vers le bas. Sinon : de là où se trouve le joueur. Chaque angle est essayé, du meilleur au moins bon : on garde le premier dont aucune
   pièce de carrosserie ne cache les cibles (sinon celui qui en cache le moins). */
function elevationsPossibles(type,naturelle){
 if(type==='dessous') return [52,70,35,20];
 if(type==='capot') return [-55,-72,-38,-20];
 return [naturelle,-25,10,-50];}
const DECALAGES_AZIMUT=[0,35,-35,70,-70,110,-110];
/* direction (de la caméra vers le centre) pour une élévation et un décalage d'azimut donnés, à partir du côté d'où vient le joueur */
function directionPour(horizontale,elevation,azimut){
 const h=horizontale.clone().applyAxisAngle(v3.set(0,1,0),rad(azimut)).multiplyScalar(Math.cos(rad(elevation)));
 h.y=Math.sin(rad(elevation));
 return h;}
/* maillages de la carrosserie (ni les pièces dessinées par le rig, ni le moteur de la baie) */
/* maillages du décor proches de la zone (colonnes du pont, étagères…) : eux aussi peuvent se mettre entre la caméra et la pièce.
   La liste est calculée à l'entrée et rafraîchie de temps en temps ; les très grands objets (sol, murs, ciel) en sont exclus. */
const RAYON_DECOR=6,TAILLE_DECOR_MAX=8;
function maillagesDecor(){
 const r=rig(),liste=[],sphere=new T.Sphere();
 MW.scene.traverse(o=>{
  if(!o.isMesh||o.isInstancedMesh||o.userData.hl||!o.visible||!o.geometry||!MWG.visOf(o)) return;
  for(let p=o;p;p=p.parent) if(p===r.g||p===r.root||p===r.fl) return;
  if(!o.geometry.boundingSphere) o.geometry.computeBoundingSphere();
  sphere.copy(o.geometry.boundingSphere).applyMatrix4(o.matrixWorld);
  if(sphere.radius<TAILLE_DECOR_MAX&&sphere.center.distanceTo(Z.centre)<RAYON_DECOR+sphere.radius) liste.push(o);});
 return liste;}
function maillagesObstacles(){
 const r=rig(),liste=Z.decor.slice(),baie=r.g.userData.bay;
 r.g.traverse(o=>{
  if(!o.isMesh||o.userData.hl||!MWG.visOf(o)) return;
  for(let p=o;p;p=p.parent) if(p===r.root||p===r.fl||p===baie) return;
  liste.push(o);});
 return liste;}
const RAYON_TEST=new T.Raycaster();
/* intersections de la carrosserie sur le segment `de` → `vers` */
function toucheObstacles(de,vers,obstacles){
 const d=v1.copy(vers).sub(de),L=d.length();
 if(L<1e-4) return [];
 RAYON_TEST.set(de,d.divideScalar(L));RAYON_TEST.near=0;RAYON_TEST.far=L;
 return RAYON_TEST.intersectObjects(obstacles,false);}
/* nombre de points (et centre) qu'une pièce de carrosserie cache depuis cette caméra */
function nbCachees(pos,centre,points,obstacles){
 let n=0;
 for(const p of [centre].concat(points)){
  const h=toucheObstacles(pos,p,obstacles);
  if(h.length&&h[0].distance<pos.distanceTo(p)-TOLERANCE_OBSTACLE) n++;}
 return n;}
/* positions (monde) des cibles sur lesquelles on peut agir ; sinon de toutes les cibles utilisables */
function pointsAVoir(liste){
 const utiles=liste.filter(t=>utilisable(t)),agir=utiles.filter(t=>MWG.actsOf(t).some(estGeste));
 return (agir.length?agir:utiles).map(t=>MWG.worldOf(t,new T.Vector3())).filter(Boolean);}
/* la caméra pour une direction de regard : {pos, dir, cachees} */
function poseDepuis(centre,dir,distance){
 const pos=centre.clone().addScaledVector(dir,-distance);
 pos.y=Math.max(pos.y,HAUTEUR_MIN_CAMERA);
 return {pos,dir:dir.clone(),distance};}
/* côté d'où l'on regarde une zone (vecteur horizontal du centre vers la caméra) : le flanc d'une roue, l'avant pour la baie moteur */
function coteDeZone(cle){
 const r=rig();
 if(!cle) return null;
 if(cle.startsWith('roue:')||cle.startsWith('rouesol:')){
  return new T.Vector3(r.cosr,0,-r.sinr).multiplyScalar(cle.endsWith('L')?-1:1);}
 if(cle==='baie') return new T.Vector3(r.sinr,0,r.cosr).multiplyScalar(-1);
 return null;}
/* essaie les angles dans l'ordre et renvoie le premier dont la vue est dégagée */
function meilleurAngle(oeil,centre,distance,liste,type,cle){
 const h=v1.copy(centre).sub(oeil),naturelle=Math.atan2(h.y,Math.hypot(h.x,h.z))*180/PI;
 h.y=0;
 const cote=coteDeZone(cle);
 if(cote) h.copy(cote);                      /* la zone se regarde depuis son côté de la voiture, pas depuis où le joueur se trouve */
 if(h.lengthSq()<1e-4) h.set(Math.sin(rig().p.ry),0,Math.cos(rig().p.ry));
 const horizontale=h.normalize().clone(),obstacles=maillagesObstacles(),points=pointsAVoir(liste);
 let meilleure=null;
 for(const el of elevationsPossibles(type,naturelle)){
  for(const az of DECALAGES_AZIMUT){
   const essai=poseDepuis(centre,directionPour(horizontale,el,az),distance);
   essai.cachees=nbCachees(essai.pos,centre,points,obstacles);
   if(!meilleure||essai.cachees<meilleure.cachees) meilleure=essai;
   if(!essai.cachees) return meilleure;}}
 return meilleure;}
/* règle les valeurs souhaitées (centre, distance, angles) pour cadrer une liste de cibles ; `tout` = sans glissement (à l'entrée) */
function cadrer(centre,rayon,liste,type,tout,cle){
 const distance=distanceDeCadrage(rayon),pose=meilleurAngle(Z.oeil,centre,distance,liste,type,cle);
 const decalage=pose.dir.clone().negate();                 /* de la cible vers la caméra */
 Z.centreCible.copy(centre);Z.distCible=pose.distance;
 Z.azCible=Math.atan2(decalage.x,decalage.z);Z.elCible=Math.asin(Math.max(-1,Math.min(1,decalage.y)));
 if(tout){Z.centre.copy(centre);Z.dist=Z.distCible;Z.az=Z.azCible;Z.el=Z.elCible;}
 return pose.cachees;}
/* l'angle souhaité le plus court chemin depuis l'angle actuel (évite de faire un tour complet) */
const plusProche=(cible,actuel)=>actuel+Math.atan2(Math.sin(cible-actuel),Math.cos(cible-actuel));
api.allerA=cle=>{
 if(!Z.on) return false;
 const zone=zonesActuelles().find(z=>z.cle===cle);
 if(!zone) return false;
 /* jamais plus serré que lisible : plus large pour une petite cible au milieu d'un grand objet, selon le pneu pour une roue */
 const grande=ZONES_LARGES.some(z=>cle.startsWith(z)),roue=cle.startsWith('roue:');
 const rayon=Math.max(zone.rayon,grande?.6:(roue?rayonDeRoue(cle):.3));
 cadrer(zone.centre,rayon,zone.membres,typeDeVue(cle),false,cle);
 Z.azCible=plusProche(Z.azCible,Z.az);
 Z.zone=cle;
 return true;};

/* ═══════════ 3. La caméra ═══════════ */
/* position et orientation de la caméra d'atelier pour les valeurs actuelles */
function poseOrbite(){
 const c=Math.cos(Z.el),pos=v1.set(Math.sin(Z.az)*c,Math.sin(Z.el),Math.cos(Z.az)*c).multiplyScalar(Z.dist).add(Z.centre);
 pos.y=Math.max(pos.y,HAUTEUR_MIN_CAMERA);
 const haut=Math.abs(Math.sin(Z.el))>.97?v2.set(Math.sin(rig().p.ry),0,Math.cos(rig().p.ry)):v2.set(0,1,0);
 m1.lookAt(pos,Z.centre,haut);
 return {pos,quat:new T.Quaternion().setFromRotationMatrix(m1)};}
/* les valeurs actuelles rattrapent doucement les valeurs souhaitées (mouvements fluides à la souris comme au clavier) */
function suivre(dt){
 const k=1-Math.exp(-10*dt);
 Z.centre.lerp(Z.centreCible,k);
 Z.dist+=(Z.distCible-Z.dist)*k;Z.az+=(Z.azCible-Z.az)*k;Z.el+=(Z.elCible-Z.el)*k;}
/* appelé par js/40 à chaque image, juste avant le rendu : `cam` porte déjà la vue normale du joueur */
function crochetCamera(cam,dt){
 if(!Z.on) return;
 const pas=dt/(Z.sortie?DUREE_SORTIE:DUREE_ENTREE);
 Z.k=Z.sortie?Math.max(0,Z.k-pas):Math.min(1,Z.k+pas);
 if(Z.sortie&&Z.k<=0){terminer();return;}
 suivre(dt);
 const pose=poseOrbite(),e=lissage(Z.k);
 cam.position.lerp(pose.pos,e);
 cam.quaternion.slerp(pose.quat,e);}
api.tourner=(az,el)=>{
 Z.azCible+=az;
 Z.elCible=Math.max(-ELEVATION_MAX,Math.min(ELEVATION_MAX,Z.elCible+el));};
/* facteur < 1 : on s'approche (et le centre glisse un peu vers la pièce survolée) ; facteur > 1 : on s'éloigne */
api.approcher=facteur=>{
 Z.distCible=Math.max(DISTANCE_MIN,Math.min(DISTANCE_MAX,Z.distCible*facteur));
 const vise=MWG.aim();
 if(facteur<1&&vise){
  const p=MWG.worldOf(vise.t,v1);
  if(p) Z.centreCible.lerp(p,.25);}};

/* ═══════════ 4. Le pointeur : survol, clic, rotation, molette, doigts ═══════════ */
/* rayon de visée donné à js/46 : part de la caméra, passe par le pointeur ; seules les cibles autour du centre comptent */
function rayonDuPointeur(){
 const r=lookEl().getBoundingClientRect(),cam=MW.cam;
 const nx=(Z.ptr.x-r.left)/Math.max(1,r.width)*2-1,ny=-((Z.ptr.y-r.top)/Math.max(1,r.height))*2+1;
 const d=v1.set(nx,ny,.5).unproject(cam).sub(cam.position).normalize();
 return {o:cam.position,d,only:Z.groupe};}
function placerPointeur(x,y){
 Z.ptr.x=x;Z.ptr.y=y;
 const r=racineEl().getBoundingClientRect(),style=racineEl().style;
 style.setProperty('--px',(x-r.left)+'px');
 style.setProperty('--py',(y-r.top)+'px');}
const bloquer=e=>{e.stopImmediatePropagation();};
function quandAppui(e){
 bloquer(e);
 if(Z.sortie) return;
 try{lookEl().setPointerCapture(e.pointerId);}catch(err){}
 Z.doigts.set(e.pointerId,{x:e.clientX,y:e.clientY,x0:e.clientX,y0:e.clientY,t0:performance.now(),bouton:e.button,bouge:false});
 placerPointeur(e.clientX,e.clientY);
 Z.pincement=distanceDoigts();}
function distanceDoigts(){
 const d=[...Z.doigts.values()];
 return d.length>=2?Math.hypot(d[0].x-d[1].x,d[0].y-d[1].y):0;}
function quandBouge(e){
 bloquer(e);
 const f=Z.doigts.get(e.pointerId);
 if(!f){placerPointeur(e.clientX,e.clientY);return;}
 const dx=e.clientX-f.x,dy=e.clientY-f.y;
 f.x=e.clientX;f.y=e.clientY;
 if(Math.hypot(e.clientX-f.x0,e.clientY-f.y0)>SEUIL_CLIC) f.bouge=true;
 if(Z.doigts.size>=2) tournerAuxDoigts(dx,dy);
 else if(f.bouton===2&&f.bouge) api.tourner(-dx*VITESSE_AZIMUT,dy*VITESSE_ELEVATION);   /* clic droit enfoncé : on tourne */
 if(Z.doigts.size<2) placerPointeur(e.clientX,e.clientY);}
/* deux doigts : le déplacement moyen tourne, l'écartement approche ou éloigne */
function tournerAuxDoigts(dx,dy){
 api.tourner(-dx*VITESSE_AZIMUT/2,dy*VITESSE_ELEVATION/2);
 const d=distanceDoigts();
 if(Z.pincement>10&&d>10) api.approcher(Z.pincement/d);
 Z.pincement=d;}
function quandRelache(e){
 bloquer(e);
 const f=Z.doigts.get(e.pointerId);
 Z.doigts.delete(e.pointerId);
 if(!f||Z.sortie||e.type==='pointercancel') return;
 const court=performance.now()-f.t0<600,immobile=!f.bouge;
 if(f.bouton===2&&immobile&&court) api.leave();                     /* clic droit simple : retour */
 else if(f.bouton===0&&immobile&&court&&Z.doigts.size===0) cliquer(e.clientX,e.clientY);}
/* clic gauche : la pièce sous le pointeur ouvre son menu d'actions (ou on referme le menu en cliquant dans le vide) */
function cliquer(x,y){
 placerPointeur(x,y);
 MWG.aimNow();                                  /* la visée doit être celle de CE pixel, pas celle de l'image précédente */
 const vise=MWG.aim();
 if(vise&&typeof MWM!=='undefined') MWM.ouvrir(vise.t,x,y);
 else if(typeof MWM!=='undefined') MWM.fermer();}
function quandMolette(e){
 e.preventDefault();bloquer(e);
 api.approcher(Math.exp(Math.max(-300,Math.min(300,e.deltaY))*.0014));}
const sansMenu=e=>{e.preventDefault();bloquer(e);};
const ECOUTEURS=[['pointerdown',quandAppui],['pointermove',quandBouge],['pointerup',quandRelache],['pointercancel',quandRelache],
 ['click',bloquer],['contextmenu',sansMenu],['wheel',quandMolette]];
function brancherPointeur(){for(const [n,f] of ECOUTEURS) lookEl().addEventListener(n,f,{capture:true,passive:false});}
function debrancherPointeur(){for(const [n,f] of ECOUTEURS) lookEl().removeEventListener(n,f,{capture:true});Z.doigts.clear();}

/* ── touches : Échap ferme le menu puis quitte ; E quitte ; Z Q S D changent de zone ; la marche est bloquée ── */
function crochetTouches(k,down){
 if(!Z.on||Z.sortie||MW.paused) return false;
 const menu=typeof MWM!=='undefined'&&MWM.ouvert();
 if(k==='Escape'){
  if(down){if(menu) MWM.fermer();else if(typeof MWM!=='undefined'&&MWM.enCours()) MWM.arreter();else api.leave();}
  return true;}
 if(k==='e'){if(down) api.leave();return true;}
 if(DIRECTION_TOUCHE[k]){if(down) zoneVoisine(DIRECTION_TOUCHE[k]);return true;}
 return TOUCHES_MARCHE.includes(k);}
/* coordonnées d'un point monde dans le repère de la voiture : lx vers la gauche, lz vers l'avant */
function repereVoiture(p){
 const r=rig(),dx=p.x-r.p.x,dz=p.z-r.p.z;
 return {lx:dx*r.cosr-dz*r.sinr,lz:dx*r.sinr+dz*r.cosr};}
const VECTEURS={avant:[0,1],arriere:[0,-1],gauche:[1,0],droite:[-1,0]};
/* zone voisine dans une direction : la plus proche parmi celles qui sont à moins de 60° de cette direction */
function zoneVoisine(direction){
 const zones=zonesActuelles(),actuelle=zones.find(z=>z.cle===Z.zone),[ux,uz]=VECTEURS[direction];
 const o=repereVoiture(actuelle?actuelle.centre:Z.centre);
 let meilleure=null,dMin=1e9;
 for(const z of zones){
  if(z.cle===Z.zone) continue;
  const p=repereVoiture(z.centre),dx=p.lx-o.lx,dz=p.lz-o.lz,d=Math.hypot(dx,dz);
  if(d<.05||(dx*ux+dz*uz)/d<.5) continue;
  if(d<dMin){dMin=d;meilleure=z;}}
 if(meilleure) api.allerA(meilleure.cle);}

/* ═══════════ 5. La transparence des carrosseries qui cachent la zone ═══════════ */
function rendreTransparent(maillage){
 if(Z.voile.has(maillage)) return;
 Z.voile.set(maillage,maillage.material);
 const clone=m=>{const c=m.clone();c.transparent=true;c.opacity=Math.min(m.opacity==null?1:m.opacity,OPACITE_VOILE);c.depthWrite=false;return c;};
 maillage.material=Array.isArray(maillage.material)?maillage.material.map(clone):clone(maillage.material);}
function restaurer(maillage){
 const origine=Z.voile.get(maillage);
 if(!origine) return;
 const faux=Array.isArray(maillage.material)?maillage.material:[maillage.material];
 maillage.material=origine;
 for(const m of faux) if(m&&m.dispose) m.dispose();
 Z.voile.delete(maillage);}
function restaurerTout(){for(const m of [...Z.voile.keys()]) restaurer(m);}
/* les maillages entre la caméra et le centre deviennent transparents ; ceux qui ne gênent plus redeviennent opaques */
function majVoile(){
 const cachants=new Set();
 for(const h of toucheObstacles(MW.cam.position,Z.centre,maillagesObstacles())){
  if(h.distance<MW.cam.position.distanceTo(Z.centre)-TOLERANCE_OBSTACLE) cachants.add(h.object);}
 for(const m of [...Z.voile.keys()]) if(!cachants.has(m)) restaurer(m);
 for(const m of cachants) rendreTransparent(m);}

/* ═══════════ Interface : pastilles, boutons de zone, bouton de retour, aide ═══════════ */
function creerInterface(){
 if(Z.ui&&Z.ui.isConnected) return Z.ui;
 const c=document.createElement('div');
 c.className='mgz';c.hidden=true;
 c.innerHTML='<div class="mgz-pts"></div><button type="button" class="mgz-quit">✕ Retour</button><div class="mgz-zones"></div>'
  +'<div class="mgz-aide">Clic : actions de la pièce · clic droit glissé : tourner · molette : zoom · '
  +'Z Q S D : zone voisine · Échap ou E : retour</div>';
 racineEl().appendChild(c);
 c.querySelector('.mgz-quit').addEventListener('click',()=>api.leave());
 c.querySelector('.mgz-zones').addEventListener('click',e=>{const b=e.target.closest('[data-zone]');if(b) api.allerA(b.dataset.zone);});
 Z.ui=c;Z.pastilles.clear();
 return c;}
let signatureZones='';
/* les boutons de zone suivent les zones disponibles (une roue déposée, un capot ouvert en changent la liste) */
function majBoutonsZones(){
 const zones=zonesActuelles(),sig=zones.map(z=>z.cle).join('|')+'#'+Z.zone;
 if(sig===signatureZones) return;
 signatureZones=sig;
 const bouton=z=>`<button type="button" data-zone="${z.cle}"${z.cle===Z.zone?' class="on"':''}>${esc(z.nom)}</button>`;
 Z.ui.querySelector('.mgz-zones').innerHTML=zones.map(bouton).join('');}
function pastilleDe(t){
 let p=Z.pastilles.get(t.id);
 if(!p){p=document.createElement('i');p.className='mgz-dot';Z.ui.firstChild.appendChild(p);Z.pastilles.set(t.id,p);}
 return p;}
/* une cible est « attendue » quand un geste utile y est possible maintenant (les autres ne sont qu'un petit point discret) */
const attendue=t=>MWG.actsOf(t).some(a=>estGeste(a)&&a.exp);
function tailleNaturelle(t,distance){
 const hauteur=MW.cam.fov*PI/180,px=rayonDeCible(t)*2/Math.max(.05,distance)*(Z.ui.clientHeight/(2*Math.tan(hauteur/2)));
 return Math.max(PASTILLE_MIN,Math.min(PASTILLE_MAX,px));}
function classePastille(t,complete,vise,conseil){
 const possible=MWG.actsOf(t).some(estGeste);
 return 'mgz-dot'+(complete?(possible?' ok':' bloque'):' discret')+(t===conseil?' conseil':'')+(vise&&vise.t===t?' vise':'');}
/* positions écran (pixels de la racine) des cibles du groupe */
function projeterGroupe(racine){
 const liste=[];
 const vise=MWG.aim();
 for(const t of Z.groupe){
  if(!utilisable(t)) continue;
  /* les noms de pièces (« Observer ») ne reçoivent pas de pastille : elles noieraient les vraies cibles */
  if(/^nm:/.test(t.id)&&!(vise&&vise.t===t)) continue;
  const p=MWG.worldOf(t,v1);if(!p) continue;
  const distance=p.distanceTo(MW.cam.position);
  p.project(MW.cam);
  if(p.z>1) continue;                                   /* derrière la caméra */
  liste.push({t,distance,x:(p.x+1)/2*racine.width,y:(1-p.y)/2*racine.height});}
 return liste;}
/* les pastilles pleines ne doivent pas se chevaucher : chacune est limitée à 90 % de la distance à sa voisine pleine la plus proche */
function limiterAuxVoisines(pleines){
 for(const a of pleines){
  let voisine=Infinity;
  for(const b of pleines) if(b!==a) voisine=Math.min(voisine,Math.hypot(a.x-b.x,a.y-b.y));
  a.taille=Math.max(PASTILLE_MIN,Math.min(a.taille,voisine*.9));}}
function majPastilles(){
 const racine=racineEl().getBoundingClientRect(),conseil=MWG.hintTarget(),vise=MWG.aim(),liste=projeterGroupe(racine);
 for(const it of liste){
  it.complete=attendue(it.t)||it.t===conseil||(!!vise&&vise.t===it.t);
  it.taille=it.complete?tailleNaturelle(it.t,it.distance):PASTILLE_DISCRETE;}
 limiterAuxVoisines(liste.filter(it=>it.complete));
 const vus=new Set();
 for(const it of liste){
  const el=pastilleDe(it.t);
  el.className=classePastille(it.t,it.complete,vise,conseil);
  el.style.width=el.style.height=it.taille+'px';
  el.style.left=it.x+'px';el.style.top=it.y+'px';
  el.hidden=false;vus.add(it.t.id);}
 for(const [id,el] of Z.pastilles) if(!vus.has(id)) el.hidden=true;
 Z.dessin=liste.map(it=>({id:it.t.id,x:it.x,y:it.y,r:it.taille/2,complete:it.complete}));}
/* nom et état de la pièce survolée, affichés sous le pointeur par js/46 */
api.infoHtml=()=>{
 const vise=MWG.aim();
 if(!vise) return '';
 const t=vise.t,acts=MWG.actsOf(t),possibles=acts.filter(estGeste),conseil=MWG.hint();
 const nom=typeof t.name==='function'?t.name():t.name;
 let etat;
 if(conseil&&conseil.t===t) etat='Étape conseillée : '+conseil.a.lab;
 else if(possibles.length) etat=possibles.length+(possibles.length>1?' actions possibles':' action possible')+' · clic';
 else etat=(acts.find(a=>a.why)||{}).why||'Rien à faire ici pour l\'instant';
 return `<b>${esc(nom)}</b><span class="s">${esc(etat)}</span>`;};

/* ═══════════ Entrée, sortie, boucle ═══════════ */
api.enter=cible=>{
 if(Z.on||!MWG.rig()||MW.paused||!cible) return false;
 const centre=MWG.worldOf(cible,new T.Vector3());
 if(!centre) return false;
 const proches=ciblesAutour(centre,RAYON_GROUPE),boite=boiteDe(proches)||{centre,rayon:RAYON_MIN};
 Z.oeil.copy(MW.cam.position);
 Z.centre.copy(centre);
 Z.decor=maillagesDecor();
 Z.zone=cleDeZone(cible);
 cadrer(boite.centre,boite.rayon,proches,typeDeVue(Z.zone),true,Z.zone);
 Z.k=0;Z.sortie=false;signatureZones='';
 Z.verrou=!!document.pointerLockElement;
 MWG.clearAux();                                  /* pas de panneau de jauge resté d'un travail précédent */
 if(Z.verrou) MW.releaseLock();                 /* le pointeur redevient visible */
 const r=lookEl().getBoundingClientRect();
 placerPointeur(r.left+r.width/2,r.top+r.height/2);
 creerInterface().hidden=false;
 racineEl().classList.add('mgz-on');
 MW.frozen=true;MW.camHook=crochetCamera;MW.keyHook=crochetTouches;
 MWG.setAimRay(rayonDuPointeur);
 brancherPointeur();
 Z.groupe=ciblesAutour(Z.centre,RAYON_VUE);
 Z.on=true;
 return true;};
api.leave=immediat=>{
 if(!Z.on||Z.sortie) return;
 if(typeof MWM!=='undefined') MWM.fermer(true);
 MWG.cancelHold();
 MWG.setAimRay(null);
 MW.frozen=false;                               /* le joueur peut remarcher tout de suite, la caméra le rejoint en glissant */
 debrancherPointeur();
 restaurerTout();
 if(Z.ui) Z.ui.hidden=true;
 racineEl().classList.remove('mgz-on');
 Z.sortie=true;
 if(immediat){Z.k=0;terminer();}};
function terminer(){
 Z.on=false;Z.sortie=false;Z.k=0;Z.groupe=[];
 if(MW.camHook===crochetCamera) MW.camHook=null;
 if(MW.keyHook===crochetTouches) MW.keyHook=null;
 if(Z.verrou){try{lookEl().requestPointerLock();}catch(e){}Z.verrou=false;}}
api.active=()=>Z.on;
api.ready=()=>Z.on&&!Z.sortie&&Z.k>=1;
/* position écran d'une cible (pixels de la page) */
api.projeter=t=>{
 const p=MWG.worldOf(t,new T.Vector3());
 if(!p) return null;
 p.project(MW.cam);
 const r=lookEl().getBoundingClientRect();
 return {x:r.left+(p.x+1)/2*r.width,y:r.top+(1-p.y)/2*r.height,derriere:p.z>1};};
api.screenOf=id=>{const t=rig()&&rig().tg.find(q=>q.id===id);return t?api.projeter(t):null;};
/* pendant un geste automatique, l'anneau de progression suit la pièce travaillée et non le pointeur */
function placerAnneauSurGeste(){
 const info=typeof MWG.holdInfo==='function'?MWG.holdInfo():null;
 if(!info) return;
 const p=api.projeter(info.t),r=racineEl().getBoundingClientRect();
 if(!p||p.derriere) return;
 racineEl().style.setProperty('--px',(p.x-r.left)+'px');
 racineEl().style.setProperty('--py',(p.y-r.top)+'px');}
MW.on('tick',dt=>{
 if(!Z.on||Z.sortie) return;
 Z.image++;
 if(Z.image%6===0) Z.groupe=ciblesAutour(Z.centre,RAYON_VUE);
 if(Z.image%90===0) Z.decor=maillagesDecor();
 if(Z.image%8===0) majVoile();
 if(Z.image%10===0) majBoutonsZones();
 majPastilles();
 placerAnneauSurGeste();
 if(typeof MWM!=='undefined') MWM.tick(dt);});

/* ── pour les tests ── */
/* une carrosserie cache-t-elle une cible actionnable depuis la caméra d'atelier ? */
api.cachees=()=>{
 if(!Z.on) return null;
 return nbCachees(MW.cam.position,Z.centre,pointsAVoir(Z.groupe),maillagesObstacles().filter(m=>!Z.voile.has(m)));};
api.chevauchements=()=>{
 const p=Z.dessin.filter(d=>d.complete);let n=0;
 for(let i=0;i<p.length;i++) for(let j=i+1;j<p.length;j++) if(Math.hypot(p[i].x-p[j].x,p[i].y-p[j].y)<(p[i].r+p[j].r)*.98) n++;
 return n;};
api.state=()=>({on:Z.on,k:Z.k,sortie:Z.sortie,zone:Z.zone,groupe:Z.groupe.map(t=>t.id),distance:Z.distCible,az:Z.azCible,el:Z.elCible,
 voile:Z.voile.size,pastilles:Z.dessin.length,centre:Z.centre.toArray().map(v=>+v.toFixed(2)),
 camera:MW.cam.position.toArray().map(v=>+v.toFixed(2))});
return api;
})();
