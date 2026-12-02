'use strict';
/* ───────────── Mode « Mécanicien » — LE DESSOUS DE LA VOITURE (repères, formes, visibilité) ─────────────

   Ce module répond à deux besoins quand on est accroupi sous une voiture levée :

   1. Où se trouvent les pièces du dessous ? `MWUD.boites(g)` rend, pour une voiture dont le compartiment moteur est construit
      (js/44, engineMesh), la boîte englobante de chaque grande pièce visible d'en dessous, dans le repère de la voiture :
        moteur, boîte de vitesses (cloche, carter, support, câbles, carter-pan…), berceau avant, traverse de boîte, tunnel, protection.
      Le scénario de test « dessous » s'en sert pour vérifier qu'aucune pièce n'en traverse une autre.

   2. La protection sous moteur (tôle boulonnée sous la partie avant du moteur, que le joueur peut déposer) : sa forme et la
      position de ses vis sont calculées ici (`MWUD.plaque`) ; ses gestes sont dans js/46u.

   ═══ API `MWUD` ═══
   MWUD.moteurPret(g)     vrai si le moteur de la baie est construit (la voiture est levée ou son capot ouvert)
   MWUD.plaque(g)         {boite:Box3, centre:Vector3, taille:[l,h,p], vis:[Vector3 ×4]} ou null (voiture électrique)
   MWUD.boites(g)         {nom: Box3} en repère voiture, avec les noms ci-dessus
   MWUD.vueDessous(g, point)  {libres, total} : combien de positions accroupies voient le point (repère voiture)
   MWUD.contacts(g)       liste des paires de pièces dont les boîtes se traversent (marge 1,5 cm) : [[nomA, nomB, pénétration en mètres]] */
const MWUD=(()=>{
const T=THREE;
const MARGE=.015;

const baie=g=>(g&&g.userData&&g.userData.bay)||null;
const moteurPret=g=>!!baie(g);

/* Emplacement de la protection sous moteur. Elle ne doit jamais recouvrir le bouchon de vidange ni le filtre à huile : on essaie le côté
   avant puis le côté arrière du moteur, plus ou moins profond, puis des bandes latérales, et on garde le premier emplacement qui laisse
   un rayon de 12 cm autour de chacun de ces deux points. */
const MARGE_PIECES=.12;
function emplacementPlaque(bb,avant,points){
 const cx=(bb.min.x+bb.max.x)/2,demi=Math.min(.26,(bb.max.x-bb.min.x)/2-.04),zl=bb.max.z-bb.min.z;
 const libre=r=>points.every(p=>p.x<r.x0-MARGE_PIECES||p.x>r.x1+MARGE_PIECES||p.z<r.z0-MARGE_PIECES||p.z>r.z1+MARGE_PIECES);
 const candidats=[];
 for(const largeur of [demi,Math.min(demi,.18)]) for(const cote of [avant,-avant]) for(const part of [.34,.26,.2,.15]){
  const prof=zl*part;
  candidats.push({x0:cx-largeur,x1:cx+largeur,z0:cote>0?bb.max.z-prof:bb.min.z,z1:cote>0?bb.max.z:bb.min.z+prof});}
 const xs=points.map(p=>p.x),zmil=(bb.min.z+bb.max.z)/2;
 if(xs.length){
  candidats.push({x0:bb.min.x+.03,x1:Math.min(...xs)-MARGE_PIECES-.005,z0:zmil-zl*.2,z1:zmil+zl*.2,lat:1});
  candidats.push({x0:Math.max(...xs)+MARGE_PIECES+.005,x1:bb.max.x-.03,z0:zmil-zl*.2,z1:zmil+zl*.2,lat:1});}
 for(const r of candidats) if(r.x1-r.x0>=(r.lat?.1:.18)&&r.z1-r.z0>=.14&&libre(r)) return r;   /* une bande latérale peut être plus étroite (moteurs courts) */
 return {x0:bb.max.x-.2,x1:bb.max.x-.02,z0:bb.min.z+.02,z1:bb.min.z+.18};}

/* Protection sous moteur : tôle sous le moteur, entre le moteur et le berceau. */
function plaque(g){
 const b=baie(g);
 if(!b||!b.userData.bbox||g.userData.car.ev) return null;
 const bb=b.userData.bbox,avant=!g.userData.G.rearLid?1:-1,A=b.userData.anchors;
 const points=[A.oilPlug,A.oilFilter].filter(Boolean);
 const r=emplacementPlaque(bb,avant,points),yBas=bb.min.y-.036,epaisseur=.012;
 const boite=new T.Box3(new T.Vector3(r.x0,yBas,r.z0),new T.Vector3(r.x1,yBas+epaisseur,r.z1));
 const vis=[];
 for(const x of [r.x0+.03,r.x1-.03]) for(const z of [r.z0+.03,r.z1-.03]) vis.push(new T.Vector3(x,yBas-.004,z));
 return {boite,centre:boite.getCenter(new T.Vector3()),taille:[r.x1-r.x0,epaisseur,r.z1-r.z0],vis};}

/* Berceau avant (deux longerons et deux traverses, pas un bloc plein : le moteur passe entre les longerons), tunnel, traverse de boîte.
   Mêmes cotes que js/44c (ysub, positions, épaisseurs). Le tunnel lit ses extrémités calculées par js/44c (ancres tunnelZ0 et tunnelZ1). */
function structure(g){
 const G=g.userData.G,gc=G.gc,ysub=gc+.055,afz=G.afz,boites={},V=(x,y,z)=>new T.Vector3(x,y,z);
 const h=.0325+.03;   /* demi-hauteur : barre de .065 et têtes de vis de fixation */
 for(const sg of [-1,1]) boites['berceau.longeron'+(sg>0?'D':'G')]=new T.Box3(V(sg*.3-.0375,ysub-.0325,afz-.43),V(sg*.3+.0375,ysub+h,afz+.43));
 boites['berceau.traverseAv']=new T.Box3(V(-.34,ysub-.03,afz+.4-.0425),V(.34,ysub+.03,afz+.4+.0425));
 boites['berceau.traverseAr']=new T.Box3(V(-.34,ysub-.03,afz-.42-.0425),V(.34,ysub+.03,afz-.42+.0425));
 const A=g.userData.G.ch.anchors,z0=A.tunnelZ0?A.tunnelZ0[2]:null,z1=A.tunnelZ1?A.tunnelZ1[2]:null;
 if(z0!=null&&z1!=null) boites.tunnel=new T.Box3(V(-.15,gc+.08,z0),V(.15,gc+.15,z1));
 const car=g.userData.car;
 if(A.traverseZ) boites.traverseBoite=new T.Box3(V(-.275,gc-.0025,A.traverseZ[2]-.04),V(.275,gc+.0675,A.traverseZ[2]+.04));
 return boites;}

function boites(g){
 const b=baie(g);
 if(!b) return {};
 const u=b.userData,res={};
 if(u.bbox) res.moteur=u.bbox.clone();
 for(const k in (u.gbxBoites||{})) res['boite.'+k]=u.gbxBoites[k].clone();
 const s=structure(g);
 for(const k in s) res[k]=s[k];
 const p=plaque(g);
 if(p) res.protection=p.boite;
 return res;}

/* Paires de pièces qui se traversent. Une pièce qui touche sa voisine (bride contre bride) n'est pas une collision : on tolère 1,5 cm.
   Les sous-pièces d'une même boîte sont dessinées pour s'emboîter (cloche et carter, support sur le carter) : on ne les compare pas entre elles. */
function contacts(g){
 const bx=boites(g),noms=Object.keys(bx),res=[];
 const famille=n=>n.split('.')[0];
 const memeBoite=(a,c)=>famille(a)===famille(c)&&a.indexOf('.')>0;
 for(let i=0;i<noms.length;i++) for(let j=i+1;j<noms.length;j++){
  const a=noms[i],c=noms[j];
  if(memeBoite(a,c)) continue;
  const A=bx[a],B=bx[c];
  const dx=Math.min(A.max.x,B.max.x)-Math.max(A.min.x,B.min.x);
  const dy=Math.min(A.max.y,B.max.y)-Math.max(A.min.y,B.min.y);
  const dz=Math.min(A.max.z,B.max.z)-Math.max(A.min.z,B.min.z);
  const pen=Math.min(dx,dy,dz);
  if(dx>0&&dy>0&&dz>0&&pen>MARGE) res.push([a,c,+pen.toFixed(3)]);}
 return res;}

/* ═══════════ Visibilité d'un point depuis le dessous ═══════════
   Un joueur accroupi sous la voiture levée regarde le point depuis plusieurs endroits ; le rayon est « libre » s'il ne rencontre ni une pièce
   dessinée du moteur ou de la boîte, ni la protection, ni le berceau, ni le tunnel avant d'arriver. Le repère est celui de la voiture (le
   groupe de la voiture est supposé à l'origine, comme dans les tests). */
const SOUS_VOITURE=/^(engine|sp_|p_gearbox|p_gb)/;
const YEUX_DESSOUS=[[0,0],[.35,0],[-.35,0],[0,.45],[0,-.45],[.7,.3],[-.7,.3],[.7,-.3],[-.7,-.3]];
const HAUTEUR_YEUX_DESSOUS=-.5;
const TOLERANCE=.06;   /* le point visé est posé sur la pièce : les 6 derniers centimètres du rayon ne comptent pas comme un obstacle */
function pieces(g){
 const b=baie(g),res=[];
 if(!b) return res;
 for(const ch of b.children) if(SOUS_VOITURE.test(ch.name)) ch.traverse(m=>{if(m.isMesh) res.push(m);});
 return res;}
function vueDessous(g,point,ignorer){
 g.updateMatrixWorld(true);
 const meshes=pieces(g),rc=new T.Raycaster(),boites=structure(g),p=plaque(g);
 if(p) boites.protection=p.boite;
 const cotes=[];
 for(const k in boites) if(!(ignorer&&ignorer.test(k))) cotes.push(boites[k]);
 const cotesMat=[];
 for(const m of meshes){cotesMat.push([m.material,m.material.side]);m.material.side=T.DoubleSide;}
 let libres=0;
 for(const [dx,dz] of YEUX_DESSOUS){
  const oeil=new T.Vector3(point.x+dx,HAUTEUR_YEUX_DESSOUS,point.z+dz),d=point.clone().sub(oeil),L=d.length();
  d.normalize();
  rc.set(oeil,d);rc.far=L-TOLERANCE;
  let bloque=rc.intersectObjects(meshes,false).length>0;
  const rayon=new T.Ray(oeil,d),pt=new T.Vector3();
  for(const c of cotes){if(bloque) break;if(rayon.intersectBox(c,pt)&&pt.distanceTo(oeil)<L-TOLERANCE) bloque=true;}
  if(!bloque) libres++;}
 for(const [mat,side] of cotesMat) mat.side=side;
 return {libres,total:YEUX_DESSOUS.length};}

return {moteurPret,plaque,boites,contacts,structure,vueDessous,MARGE};
})();
window.__mwud=MWUD;
