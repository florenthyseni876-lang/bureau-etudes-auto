'use strict';
/* ───────────── Mode « Mécanicien » — BAIE AÉRÉE : pièces écartées pour qu'on distingue chacune ─────────────

   Dans une vraie voiture, le moteur est entouré de pièces collées les unes aux autres. Pour le jeu, on écarte un peu les pièces séparables
   (alternateur, démarreur, rampe d'injection, vanne EGR, turbo, thermostat, pompe à eau, capteurs, couvre-culasse, carter de distribution)
   en les poussant vers la direction d'où on les voit : chacune se détache du bloc, avec un espace visible autour d'elle. Ce n'est pas
   une représentation exacte de la réalité, c'est une aide à la lecture. Les cibles de gestes (js/46) suivent la pièce déplacée.

   Le module sert aussi à MESURER le résultat : `MWAE.recouvrement(g, vue)` compte, pour chaque pièce nommée de la baie, la part de ses points
   qu'un joueur voit réellement depuis une position donnée (rien d'autre devant). Le test 35 s'en sert pour vérifier que rien n'est caché
   derrière autre chose, capot ouvert (vue de dessus) comme voiture levée (vue de dessous).

   ═══ API `MWAE` ═══
   MWAE.ECART                 écart (mm, dans le repère du moteur) appliqué à chaque pièce séparable, par clé de pièce
   MWAE.cleRepere(cleSep)     clé du repère de js/44 (spots) qui correspond à une pièce séparable (ex. timingCover → timing)
   MWAE.deplacement(cleSep, spots)   vecteur de déplacement (THREE.Vector3, mm) ou null : direction de visibilité × écart
   MWAE.parties(g, vue)       {nom: [maillages]} des pièces nommées de la baie construite (moteur, boîte, bocaux, batterie…)
   MWAE.recouvrement(g, vue)  {nom: part visible 0..1} pour 'dessus' (capot ouvert) ou 'dessous' (voiture levée) ; meilleure des positions */
const MWAE=(()=>{
const T=THREE;

/* Écart des pièces séparables, en millimètres du moteur (le moteur est ensuite réduit à l'échelle de la voiture, environ 0,8). */
const ECART={alternator:75,starter:65,inj:90,egr:60,turbo:120,thermo:70,wpump:75,maf:55,ckp:100,cmp:70,ect:85,valveCover:36,timingCover:90};
const CLE_REPERE={timingCover:'timing'};
/* Le carter de distribution est une plaque devant la courroie : poussé vers l'avant il la recouvrirait, on le monte au-dessus d'elle. */
const DIR_FORCEE={timingCover:[0,1,0]};
const cleRepere=cleSep=>CLE_REPERE[cleSep]||cleSep;

/* Le déplacement suit la direction d'où la pièce se voit (face visible calculée par js/44 partSpots) : elle s'écarte vers le joueur.
   Une pièce qu'on voit par le dessus (face tournée vers le haut) serait poussée à travers ce qui la surmonte (collecteur, cache) : on la
   pousse alors de côté, en s'éloignant du bloc, avec une légère montée. */
function direction(cleSep,spots){
 const s=spots[cleRepere(cleSep)];
 if(!s||!s.d) return null;
 if(DIR_FORCEE[cleSep]) return new T.Vector3(...DIR_FORCEE[cleSep]);
 const dir=s.d.clone(),bloc=spots.block;
 if(Math.abs(dir.y)>.7&&bloc&&s.box&&bloc.box){
  const h=s.box.getCenter(new T.Vector3()).sub(bloc.box.getCenter(new T.Vector3()));
  h.y=0;
  if(h.lengthSq()>1e-4) return h.normalize().multiplyScalar(.9).add(new T.Vector3(0,.45,0)).normalize();}
 return dir;}

function deplacement(cleSep,spots){
 const mm=ECART[cleSep];
 if(!mm||!spots) return null;
 const d=direction(cleSep,spots);
 return d?d.multiplyScalar(mm):null;}

/* ═══════════ Mesure du recouvrement ═══════════ */
const NOMMEES=/^(sp_|p_)/;   /* pièces nommées (le moteur lui-même, « engine », est l'écran derrière lequel on mesure) */
const POINTS_PAR_PIECE=40;
const POSITIONS={
 /* [décalage x, décalage z, hauteur au-dessus du plancher de la baie] : au-dessus, puis penché depuis les quatre côtés */
 dessus:[[0,.55,1.1],[.5,.3,1.0],[-.5,.3,1.0],[0,-.5,1.0],[.9,0,.4],[-.9,0,.4],[0,.9,.4],[0,-.9,.4]],
 dessous:[[0,0,-.5],[.35,0,-.5],[-.35,0,-.5],[0,.45,-.5],[0,-.45,-.5],[.7,.3,-.5],[-.7,-.3,-.5]]};

const SOUS_VOITURE=/^(engine|sp_|p_gearbox|p_gb)/;
/* maillages de la baie regroupés par enfant direct (le nom de l'enfant est le nom de la pièce) ; vue de dessous : seulement ce qui reste
   affiché voiture levée capot fermé (js/44 afficherBaie) */
function enfants(g,vue){
 const b=g&&g.userData&&g.userData.bay,res={};
 if(!b) return res;
 const ajouter=(nom,noeud)=>{
  const m=[];
  noeud.traverse(o=>{if(o.isMesh) m.push(o);});
  if(m.length) res[nom]=(res[nom]||[]).concat(m);};
 for(const ch of b.children){
  if(vue==='dessous'&&!SOUS_VOITURE.test(ch.name)) continue;
  if(ch.name==='cover'){ajouter('sp_valveCover',ch);continue;}   /* plaque du cache-moteur : fait corps avec le couvre-culasse */
  if(ch.name!=='engine'){ajouter(ch.name||'?',ch);continue;}
  /* le moteur : chaque pièce séparable (sp_alternator…) est une pièce à part, le reste est « engine » */
  for(const sous of ch.children){
   if(/^sp_/.test(sous.name)) ajouter(sous.name,sous);
   else ajouter('engine',sous);}
 }
 return res;}
function parties(g,vue){
 const tout=enfants(g,vue||'dessus'),res={};
 for(const n in tout) if(NOMMEES.test(n)) res[n]=tout[n];
 return res;}

/* points d'un ensemble de maillages, en repère du monde (au plus POINTS_PAR_PIECE, régulièrement espacés) */
function echantillon(meshes){
 const v=[],pos=new T.Vector3();
 let n=0;
 for(const m of meshes) n+=m.geometry.attributes.position.count;
 const pas=Math.max(1,Math.floor(n/POINTS_PAR_PIECE));
 let i=0;
 for(const m of meshes){
  const a=m.geometry.attributes.position;
  for(let k=0;k<a.count;k++,i++) if(i%pas===0){pos.fromBufferAttribute(a,k).applyMatrix4(m.matrixWorld);v.push(pos.clone());}}
 return v;}

/* Pour chaque pièce, part des points visibles (le premier maillage touché par le rayon appartient à la pièce) depuis la meilleure position. */
function recouvrement(g,vue){
 g.updateMatrixWorld(true);
 const pieces=parties(g,vue),noms=Object.keys(pieces),tout=enfants(g,vue),tous=[],propri=new Map();
 for(const n in tout) for(const m of tout[n]){tous.push(m);propri.set(m,n);}
 const b=g.userData.bay,bb=new T.Box3().setFromObject(b),c=bb.getCenter(new T.Vector3());
 const rc=new T.Raycaster(),res={},sides=[];
 for(const m of tous){sides.push([m.material,m.material.side]);m.material.side=T.DoubleSide;}
 const yBase=vue==='dessus'?bb.min.y:0;
 for(const n of noms){
  const pts=echantillon(pieces[n]);
  let meilleur=0;
  for(const [dx,dz,h] of POSITIONS[vue]){
   const oeil=new T.Vector3(c.x+dx,vue==='dessus'?yBase+h+.4:h,c.z+dz);
   let vus=0;
   for(const p of pts){
    const d=p.clone().sub(oeil),L=d.length();
    d.normalize();rc.set(oeil,d);rc.far=L+.05;
    const hit=rc.intersectObjects(tous,false)[0];
    if(hit&&propri.get(hit.object)===n) vus++;}
   meilleur=Math.max(meilleur,vus/Math.max(1,pts.length));}
  res[n]=+meilleur.toFixed(2);}
 for(const [mat,side] of sides) mat.side=side;
 return res;}

return {ECART,cleRepere,deplacement,parties,recouvrement};
})();
window.__mwae=MWAE;
