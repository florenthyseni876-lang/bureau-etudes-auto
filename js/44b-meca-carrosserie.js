'use strict';
/* ───────────── Mode « Mécanicien » — CARROSSERIES LISSES ET GALBÉES ─────────────
   Construit l'extérieur de chaque voiture du catalogue (js/44) : coque, habitacle, vitres, capot, feux, calandre, rétroviseurs,
   poignées, passages de roue… Chaque caisse est un « loft » : une suite de tranches (sections transversales arrondies) balayées de
   l'avant à l'arrière, avec des normales lissées. Une seule géométrie par modèle, partagée par toutes les voitures de ce modèle.
   Aucun logo ni nom de marque : seulement des formes.

   ═══ COMMENT AJOUTER OU RETOUCHER UN MODÈLE ═══
   1. La fiche de la voiture (js/44, tableau RAW) donne les cotes officielles : L, W, H, empattement, pneus, type de caisse `body`.
   2. Le type de caisse choisit un gabarit dans `FAMILLES` (positions du pare-brise, du toit, de la lunette, hauteurs du capot…).
      Toutes les positions sont des fractions : `uc`, `uf`, `ur`, `ub` = distance depuis l'avant ÷ longueur ; `hn`, `hb`, `hd`, `rb`
      = hauteur ÷ H (nez, ceinture de caisse, coffre, arrière du toit).
   3. Pour qu'un modèle ressemble à sa vraie silhouette, ajouter une ligne dans `MODELES` avec seulement ce qui change
      (`{uc:.28, uf:.47, visage:'pointu', queue:'griffes'}`). Les clés inconnues sont ignorées. Mesurer sur une vue de côté
      de la vraie voiture : un pare-brise réel est couché à ≈ 60° de la verticale (uf − uc ≈ 0,13 à 0,19), une compacte a un toit
      qui finit au-dessus du feu (ur ≈ 0,86), une berline une lunette longue et un coffre court (ub − ur ≈ 0,15).
         visage : 'std' | 'pointu' | 'rond' | 'sport' | 'suv' | 'utilitaire' | 'prestige' | 'ferme'  (phares et calandre de face)
         queue  : 'barre' | 'verticale' | 'griffes' | 'trois' | 'rond' | 'enveloppe' | 'c'              (feux arrière)
         signatures : airbump (C3), sourire:0.07 (entrée d'air de la Twingo II), cBas:0.11 (C lumineux qui descend, Clio V),
                      poigneesAr:false (poignées arrière cachées) ; écopes latérales automatiques sur les moteurs centraux
         nF, nR : arrondi du plan à l'avant et à l'arrière (2 = ellipse, 3,5 = presque carré)
         cintre : rétrécissement du flanc vers la vitre ; epaule : hauteur de l'épaulement sous la ceinture (m) ;
         lampe.ronds:2 : deux optiques rondes sous la glace (Golf IV) ;
         ailes : retrait des portes par rapport aux ailes (fraction) ; custode : largeur du montant arrière (m, devant la fin du toit) ;
         bombeToit : bombé du toit en travers (m) ; lampe, calandre, prise : retouches du visage, par exemple
         lampe:{xo:.8,h:.07,tour:.2} (tour : longueur de l'optique qui déborde sur l'aile, voir VISAGES)
   3b. Pour les modèles les plus vus, la silhouette est une table de points nommés relevés sur la vraie voiture (`SILHOUETTES` :
      nez, pied et haut du pare-brise, crête et fin du toit, pied de lunette, poupe) ; elle prime sur le gabarit de famille.
   4. Les tests (tests/scenarios/43-meca-formes.js et 46-meca-lissage.js) vérifient dimensions officielles, lissage et pièces qui se
      traversent ; 52-meca-studio.js photographie chaque modèle (profil, 3/4 avant, 3/4 arrière : BEA_CAPTURES=<dossier>,
      STUDIO="golf7|clio5" pour n'en prendre que quelques-uns ; pour les modèles de `SILHOUETTES`, une vue « reference » superpose
      au profil exact la silhouette dessinée d'après la table et les cotes) et refuse deux modèles à la silhouette identique.
   Les voitures de la circulation (js/53c) reprennent la silhouette de profil donnée ici (MWBODY.forme).

   ═══ API `MWBODY` ═══
     MWBODY.build(car, base)   renvoie tout l'extérieur d'une voiture : listes de géométries par matière (paint, dark, trim, chrome,
                               glass, head, tail, amber), le capot (hoodTop, hoodUnder), les fonctions de profil (top, roofY, sideX…)
                               et les repères (doorZ, plaques, feux…). `base` vient de buildGeo (js/44).
     MWBODY.buildSteps(car, base)  même chose par tranches (générateur, chargement progressif)
    MWBODY.tools              outils de géométrie partagés avec js/44 : tf, bxg, cyg, cyx, cyz, merge, loft, curveFn, sstep, V3
     MWBODY.forme(car)         paramètres de silhouette d'un modèle (gabarit + retouches)
     MWBODY.stats()            {sections, triangles} du dernier modèle construit (pour les tests de lissage) */
const MWBODY=(()=>{
const T=THREE,PI=Math.PI,TAU=PI*2;

/* ═══════════ 1. Outils de géométrie ═══════════ */
const V3=(x,y,z)=>new T.Vector3(x,y,z);
const sstep=(a,b,x)=>{
 const t=clamp((x-a)/(b-a),0,1);
 return t*t*(3-2*t);
};

/* applique une translation puis une rotation (ordre YXZ) à une géométrie */
function tf(g,x,y,z,rx,ry,rz){
 const m=new T.Matrix4();
 m.compose(V3(x||0,y||0,z||0),new T.Quaternion().setFromEuler(new T.Euler(rx||0,ry||0,rz||0,'YXZ')),V3(1,1,1));
 g.applyMatrix4(m);
 return g;
}
const bxg=(w,h,d,x,y,z,rx,ry,rz)=>tf(new T.BoxGeometry(w,h,d),x,y,z,rx,ry,rz);
const cyg=(r1,r2,h,seg,x,y,z,rx,ry,rz)=>tf(new T.CylinderGeometry(r1,r2,h,seg||12),x,y,z,rx,ry,rz);
const cyx=(r,h,seg,x,y,z)=>cyg(r,r,h,seg,x,y,z,0,0,PI/2);   /* cylindre d'axe x */
const cyz=(r,h,seg,x,y,z)=>cyg(r,r,h,seg,x,y,z,PI/2,0,0);   /* cylindre d'axe z */

/* ellipsoïde (rétroviseur, bosse, projecteur) : rayons rx, ry, rz, centré en (x,y,z), tourné de `yaw` autour de y */
function ellipsoide(rx,ry,rz,x,y,z,yaw,seg){
 const g=new T.SphereGeometry(1,seg||12,Math.max(6,Math.round((seg||12)*.7)));
 g.scale(rx,ry,rz);
 return tf(g,x,y,z,0,yaw||0,0);
}

/* fusionne des géométries (avec ou sans index) en une seule */
function merge(list){
 const pos=[],nor=[],idx=[];
 let off=0;
 for(const g of list){
  if(!g) continue;
  const p=g.attributes.position.array;
  const n=g.attributes.normal?g.attributes.normal.array:null;
  const cnt=g.attributes.position.count;
  for(let i=0;i<p.length;i++) pos.push(p[i]);
  if(n) for(let i=0;i<n.length;i++) nor.push(n[i]);
  else for(let i=0;i<p.length;i++) nor.push(0);
  if(g.index){
   const a=g.index.array;
   for(let i=0;i<a.length;i++) idx.push(a[i]+off);
  }else{
   for(let i=0;i<cnt;i++) idx.push(off+i);
  }
  off+=cnt;
  g.dispose();
 }
 const o=new T.BufferGeometry();
 o.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 o.setAttribute('normal',new T.Float32BufferAttribute(nor,3));
 o.setIndex(new T.BufferAttribute(off>65000?new Uint32Array(idx):new Uint16Array(idx),1));
 return o;
}

/* surface lissée : anneaux de points (x,y) successifs le long de z. `closed` : l'anneau se referme (sinon « U » ouvert) ;
   `saut` : indices des tronçons à ne pas dessiner (le fond de la caisse reste ouvert : on voit le châssis par en dessous) */
function loft(rings){
 const K=rings[0].pts.length,pos=[],idx=[];
 for(const r of rings) for(const p of r.pts) pos.push(p[0],p[1],r.z);
 for(let i=0;i<rings.length-1;i++){
  const a=i*K,b=(i+1)*K,ferme=rings[i].closed&&rings[i+1].closed;
  for(let j=0;j<K-(ferme?0:1);j++){
   if((rings[i].saut&&rings[i].saut.includes(j))||(rings[i+1].saut&&rings[i+1].saut.includes(j))) continue;   /* tronçon volontairement absent */
   const j2=(j+1)%K;
   idx.push(a+j,b+j,a+j2,b+j,b+j2,a+j2);
  }
 }
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 g.setIndex(idx);
 g.computeVertexNormals();
 return g;
}

/* courbe y(z) lissée (Catmull-Rom centripète) échantillonnée finement ; pts = [[z,y],…] */
function curveFn(pts){
 const c=new T.CatmullRomCurve3(pts.map(p=>V3(p[0],p[1],0)),false,'centripetal');
 const sm=c.getPoints(240);
 sm.sort((a,b)=>a.x-b.x);
 return z=>{
  if(z<=sm[0].x) return sm[0].y;
  const n=sm.length;
  if(z>=sm[n-1].x) return sm[n-1].y;
  let lo=0,hi=n-1;
  while(hi-lo>1){
   const m=(lo+hi)>>1;
   if(sm[m].x<=z) lo=m;
   else hi=m;
  }
  const a=sm[lo],b=sm[hi];
  return a.y+(b.y-a.y)*(z-a.x)/Math.max(1e-9,b.x-a.x);
 };
}

/* courbe lisse passant par des points clés [[x,y],…] : renvoie `n` points par tronçon (Catmull-Rom centripète) */
function lisser(cles,n){
 const c=new T.CatmullRomCurve3(cles.map(p=>V3(p[0],p[1],0)),false,'centripetal');
 const out=[];
 const segs=cles.length-1;
 for(let i=0;i<=segs*n;i++){
  const p=c.getPoint(i/(segs*n));
  out.push([p.x,p.y]);
 }
 return out;
}

/* surface paramétrée (nu × nv carreaux) : fn(s,t) → [x,y,z] ; `vers` = direction vers laquelle les normales doivent regarder */
function nappe(nu,nv,fn,vers){
 const pos=[],idx=[];
 for(let i=0;i<=nu;i++){
  for(let j=0;j<=nv;j++){
   const p=fn(i/nu,j/nv);
   pos.push(p[0],p[1],p[2]);
  }
 }
 for(let i=0;i<nu;i++){
  for(let j=0;j<nv;j++){
   const a=i*(nv+1)+j,b=(i+1)*(nv+1)+j;
   idx.push(a,b,a+1,b,b+1,a+1);
  }
 }
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 g.setIndex(idx);
 g.computeVertexNormals();
 if(vers) orienter(g,vers);
 return g;
}

/* retourne une surface dont la somme des normales regarde à l'opposé de `vers` */
function orienter(g,vers){
 const n=g.attributes.normal.array;
 let s=0;
 for(let i=0;i<n.length;i+=3) s+=n[i]*vers[0]+n[i+1]*vers[1]+n[i+2]*vers[2];
 if(s>=0) return;
 const a=g.index.array;
 for(let i=0;i<a.length;i+=3){
  const t=a[i+1];
  a[i+1]=a[i+2];
  a[i+2]=t;
 }
 g.computeVertexNormals();
}

/* tube de section polygonale suivant une ligne brisée de points V3 (joints de portes, baguettes, arceaux) */
function tube(pts,rayon,cotes,vers){
 const pos=[],idx=[],K=cotes||4,N=pts.length;
 const haut=V3(0,1,0),cote=V3(1,0,0);
 for(let i=0;i<N;i++){
  const a=pts[Math.max(0,i-1)],b=pts[Math.min(N-1,i+1)];
  const t=b.clone().sub(a).normalize();
  let u=new T.Vector3().crossVectors(t,Math.abs(t.y)>.9?cote:haut).normalize();
  const v=new T.Vector3().crossVectors(t,u).normalize();
  if(vers&&u.dot(V3(vers[0],vers[1],vers[2]))<0) u=u.negate();
  for(let k=0;k<K;k++){
   const an=k/K*TAU,c=Math.cos(an)*rayon,s=Math.sin(an)*rayon;
   pos.push(pts[i].x+u.x*c+v.x*s,pts[i].y+u.y*c+v.y*s,pts[i].z+u.z*c+v.z*s);
  }
 }
 for(let i=0;i<N-1;i++){
  for(let k=0;k<K;k++){
   const k2=(k+1)%K,a=i*K+k,b=(i+1)*K+k,c=(i+1)*K+k2,d=i*K+k2;
   idx.push(a,b,d,b,c,d);
  }
 }
 const g=new T.BufferGeometry();
 g.setAttribute('position',new T.Float32BufferAttribute(pos,3));
 g.setIndex(idx);
 g.computeVertexNormals();
 return g;
}

const outils={tf,bxg,cyg,cyx,cyz,merge,loft,curveFn,sstep,V3,ellipsoide,nappe,tube,lisser};

/* ═══════════ 2. Silhouettes : gabarits par type de caisse, retouches par modèle ═══════════ */
/* positions : fractions de la longueur depuis l'avant (uc bas du pare-brise, uf avant du toit, ur arrière du toit, ub bas de la lunette)
   hauteurs : fractions de H (hn nez, hb ceinture, hd coffre, rb arrière du toit, fb bombé du pare-brise)
   autres : pill montants de porte, cp prolongement de la vitre latérale, roofW largeur du toit ÷ ceinture, lidR longueur du capot arrière */
const DEFAUT={
 uc:.275,uf:.465,ur:.745,ub:.955,hn:.55,hb:.645,hd:.665,rb:.35,fb:.46,pill:[.50],cp:.04,roofW:.80,
 nF:2.5,nR:3.2,eF:.34,eR:.26,nezBas:.02,capot:1.9,descend:0,cintre:.055,epaule:.10,ailes:.014,taille:0,bombe:.008,
 tuck:.07,arete:.035,bombeToit:.042,deckDrop:.03,rampe:.3,custode:.12,
 visage:'std',queue:'barre',
};
const FAMILLES={
 /* compacte à hayon (Golf, 308, Clio) : toit long qui finit au-dessus du feu, hayon presque droit */
 hatch:{custode:.40,uc:.29,uf:.475,ur:.865,ub:.965,hn:.545,hb:.655,hd:.675,rb:.42,fb:.40,pill:[.50],cp:.03,roofW:.80,descend:.03,capot:2.0,eR:.16,nR:3.4},
 /* petite citadine monocorps (Twingo, 500, C1) : capot court, long pare-brise couché, hayon vertical */
 mini:{custode:.30,uc:.235,uf:.43,ur:.88,ub:.98,hn:.52,hb:.64,hd:.65,rb:.55,fb:.42,pill:[],cp:.04,roofW:.82,nF:2.2,nR:2.6,eR:.14,visage:'rond',capot:2.5},
 /* berline trois volumes : pare-brise couché (≈ 60° de la verticale), toit en arc, lunette inclinée, coffre plat et court */
 sedan:{custode:.10,uc:.315,uf:.452,ur:.715,ub:.87,hn:.565,hb:.655,hd:.685,rb:.40,fb:.34,pill:[.535],cp:.06,roofW:.80,eR:.16,nR:4,deckDrop:0,rampe:.10},
 /* break : le toit file jusqu'au bout, hayon presque vertical */
 wagon:{custode:.16,uc:.32,uf:.462,ur:.915,ub:.985,hn:.565,hb:.655,hd:.68,rb:.80,fb:.36,pill:[.535,.79],cp:.02,roofW:.82,eR:.12,nR:4,deckDrop:0},
 suv:{custode:.24,uc:.29,uf:.455,ur:.895,ub:.975,hn:.62,hb:.69,hd:.70,rb:.70,fb:.40,pill:[.50,.75],cp:.03,roofW:.80,visage:'suv',cintre:.04,eR:.14,nR:3.4},
 van:{uc:.20,uf:.37,ur:.93,ub:.995,hn:.50,hb:.575,hd:.60,rb:.9,fb:.42,pill:[.50],cp:.03,roofW:.84,visage:'utilitaire',queue:'verticale',
  nF:3,nR:3.4,cintre:.03},
 coupe:{uc:.32,uf:.50,ur:.76,ub:.95,hn:.47,hb:.615,hd:.63,rb:.3,fb:.40,pill:[],cp:.12,roofW:.76,visage:'sport'},
 mid:{uc:.32,uf:.50,ur:.63,ub:.72,hn:.47,hb:.60,hd:.575,rb:.4,fb:.46,pill:[],cp:.12,roofW:.76,lidR:.945,visage:'sport',queue:'enveloppe',
  cintre:.08,ailes:.02},
 rear:{uc:.33,uf:.52,ur:.62,ub:.80,hn:.53,hb:.60,hd:.585,rb:.3,fb:.46,pill:[],cp:.12,roofW:.78,lidR:.935,visage:'rond',queue:'rond',
  cintre:.07,ailes:.02},
};
/* retouches par voiture, d'après les profils réels (positions mesurées sur les vues de côté : base et haut du pare-brise, fin du toit,
   bas de la lunette ; hauteurs du nez, de la ceinture et du coffre) */
const MODELES={
 /* citadines et compactes */
 clio4:{visage:'std',queue:'enveloppe',uc:.285,uf:.465,ur:.82,ub:.95,hb:.66,hd:.69,rb:.32,hn:.53},
 clio5:{calandre:{w:.42,h:.09},capot:2.6,bombe:.02,embleme:'losange',ailes:.024,cBas:.11,poigneesAr:false,visage:'pointu',queue:'c',uc:.295,uf:.475,
  ur:.83,ub:.955,hb:.65,hd:.675,rb:.34,hn:0.535},
 p208:{visage:'pointu',queue:'griffes',uc:.28,uf:.465,ur:.855,ub:.966,hb:.665,hn:.55,roofW:.78,rb:.44},
 p308:{lampe:{h:.07,mont:.055,tour:.24},crocs:.15,calandre:{w:.5,h:.14,evase:1.2,barres:4},visage:'pointu',queue:'griffes',uc:.30,uf:.485,ur:.86,
  ub:.965,rb:.40,hb:.645,hn:0.54},
 c3:{airbump:true,visage:'rond',queue:'barre',uc:.28,uf:.46,ur:.87,ub:.97,rb:.58,hb:.675,hn:0.55,roofW:.85,lampe:{h:.09}},
 sandero:{visage:'std',queue:'barre',uc:.29,uf:.465,ur:.875,ub:.97,rb:.55,hb:.665,roofW:.83},
 megane3:{visage:'std',queue:'enveloppe',uc:.28,uf:.475,ur:.83,ub:.95,rb:.32,hb:.66},
 golf7:{feuXi:.3,calandre:{w:.40,h:.05,barres:2},lampe:{xi:.36,xo:.97,h:.1,mont:0,tour:.14},joncNoir:true,custode:.56,visage:'std',queue:'barre',
  uc:.29,uf:.475,ur:.88,ub:.968,rb:.46,hb:.655,hd:.685,roofW:.82,descend:.02,hn:0.545},
 polo6:{uc:.285,uf:.465,ur:.885,ub:.972,rb:.52,hb:.66,hd:.69,hn:.555},
 fabia4:{uc:.29,uf:.47,ur:.87,ub:.965,rb:.44,hb:.65},
 yaris3:{uc:.25,uf:.45,ur:.87,ub:.975,visage:'pointu',calandre:{w:.36,h:.05,barres:1},rb:.55,hb:.665},
 fiesta7:{visage:'std',queue:'barre',uc:.28,uf:.47,ur:.85,ub:.96,rb:.40,hb:.65},
 corsa6:{visage:'pointu',queue:'barre',uc:.28,uf:.475,ur:.83,ub:.955,rb:.32,hb:.645,hn:.55},
 e208:{uc:.30,uf:.485,ur:.835,ub:.958,hb:.655,hn:.555,rb:.34,visage:'pointu',queue:'griffes'},
 zoe:{visage:'ferme',queue:'barre',uc:.27,uf:.46,ur:.86,ub:.965,rb:.5,hb:.66},
 kangoo2:{uc:.20,uf:.37,lampe:{h:.17}},
 partner2:{uc:.21,uf:.375,lampe:{h:.15}},
 fiat500:{uc:.265,uf:.43,ur:.86,ub:.98,visage:'rond',queue:'rond',hb:.64,rb:.6},
 c1:{uc:.25,uf:.44,ur:.87,ub:.975,visage:'rond',rb:.6},
 spring:{uc:.25,uf:.44,ur:.88,ub:.975,rb:.62,hn:.56,hb:.67,visage:'suv'},
 /* Golf IV : toit très arrondi, énorme montant arrière, phares en amande à deux optiques rondes, calandre fine à une barre,
    feux arrière rectangulaires dans les ailes seulement, jantes tôle à enjoliveur */
 golf4:{visage:'std',queue:'barre',marque:'',custode:.6,bombeToit:.055,arete:.05,feuXi:.64,calandre:{w:.40,h:.065,barres:1},
  lampe:{xi:.40,xo:.96,h:.12,mont:.025,tour:.12,ronds:2}},
 p206:{uc:.26,uf:.45,ur:.82,ub:.95,visage:'std',queue:'enveloppe',rb:.4},
 /* SUV */
 captur2:{uc:.285,uf:.46,ur:.86,ub:.965,visage:'suv',queue:'enveloppe',roofW:.82,rb:.5},
 p2008:{uc:.285,uf:.46,ur:.87,ub:.97,visage:'suv',queue:'griffes',rb:.55},
 p3008:{uc:.30,uf:.48,ur:.88,ub:.97,visage:'suv',queue:'griffes',rb:.6},
 qashqai3:{uc:.285,uf:.465,ur:.865,ub:.965,rb:.5,hb:.68,hd:.69,custode:.3},
 duster2:{uc:.29,uf:.46,ur:.905,ub:.98,queue:'barre',roofW:.84,rb:.78},
 tiguan2:{uc:.30,uf:.475,ur:.90,ub:.98,queue:'barre',rb:.72},
 xc60:{uc:.32,uf:.49,ur:.89,ub:.975,visage:'prestige',queue:'verticale',rb:.62},
 focus4:{visage:'pointu',queue:'barre',uc:.31,uf:.50,ur:.85,ub:.96,rb:.36,hb:.635,hn:.53},
 octavia4:{uc:.315,uf:.465,ur:.91,ub:.98,visage:'std'},
 jogger:{queue:'y',uc:.27,uf:.44,ur:.93,ub:.985,rb:.85,hb:.62},
 berlingo3:{uc:.22,uf:.38,lampe:{h:.15}},
 /* berlines */
 bmw320d:{visage:'prestige',queue:'barre',uc:.345,uf:.475,ur:0.72,ub:0.872,hn:0.57,rb:.42},
 c220d:{visage:'prestige',queue:'barre',uc:.335,uf:.47,ur:0.715,ub:0.868,rb:.46},
 a4b9:{visage:'prestige',queue:'barre',uc:.33,uf:.465,ur:0.715,ub:0.868,rb:.40},
 a6c8:{visage:'prestige',uc:.335,uf:.465,ur:0.72,ub:0.868,rb:.40},
 model3:{uc:.29,uf:.47,ur:.70,ub:.87,hn:.47,hb:.64,rb:.30,visage:'ferme'},
 p301:{visage:'std',queue:'barre',uc:.31,uf:.45,ur:0.695,ub:0.845,roofW:.84,rb:.50,hb:.645},
 logan3:{visage:'std',queue:'y',uc:.31,uf:.45,ur:0.7,ub:0.85,hb:.645,hd:.68,roofW:.85,rb:.50},
 p508:{visage:'pointu',queue:'griffes',uc:.32,uf:.46,ur:0.69,ub:0.93,hn:0.54,hb:.655,hd:.70,rb:.22,roofW:.78},
 passat8:{visage:'prestige',queue:'barre',uc:.32,uf:.452,ur:0.71,ub:0.862,rb:.42},
 passat8sw:{visage:'prestige',queue:'barre',uc:.32,uf:.455,ur:.92,ub:.985,rb:.82},
 bmw520d:{visage:'prestige',queue:'barre',uc:.35,uf:.48,ur:0.725,ub:0.872,hn:0.57,rb:.42},
 bmw520dt:{visage:'prestige',queue:'barre',uc:.35,uf:.48,ur:.915,ub:.982,hn:0.57,rb:.72},
 classe_e:{visage:'prestige',queue:'barre',uc:.34,uf:.47,ur:0.72,ub:0.865,rb:.55},
 classe_e_break:{visage:'prestige',queue:'barre',uc:.34,uf:.47,ur:.912,ub:.985,rb:.68},
 serie7:{visage:'prestige',queue:'barre',uc:.345,uf:.47,ur:0.735,ub:0.876,hn:0.57,hb:.65,rb:.45},
 classe_s:{visage:'prestige',queue:'barre',uc:.335,uf:.462,ur:0.735,ub:0.875,hn:0.57,hb:.65,rb:.58},
 a8d5:{visage:'prestige',queue:'barre',uc:.33,uf:.458,ur:0.74,ub:0.878,hn:0.57,hb:.65,rb:.40},
 /* sportives */
 mustang:{uc:.43,uf:.60,ur:.72,ub:.87,hn:.50,hb:.66,hd:.67,visage:'sport',queue:'trois',nF:3.2},
 m3g80:{visage:'sport',uc:.345,uf:.475,ur:0.72,ub:0.872,rb:.42},
 gryaris:{uc:.29,uf:.48,ur:.76,ub:.94,visage:'sport'},
 meganers:{uc:.30,uf:.50,ur:.80,ub:.95,visage:'sport'},
 golfgti:{uc:.29,uf:.475,ur:.875,ub:.966,rb:.46,hb:.65,descend:.02,visage:'sport'},
 rs3:{uc:.29,uf:.48,ur:.86,ub:.965,rb:.42,visage:'sport'},
 huracan:{hb:0.6,uc:.30,uf:.52,ur:.60,ub:.70,visage:'sport',lampe:{xo:.78,h:.06,mont:.02},calandre:{w:.3,h:.04}},
 a110:{lampe:{rond:.072,xi:.46,xo:.84},uc:.30,uf:.49,ur:.62,ub:.74,hd:.58,hb:0.62,rb:.35,visage:'rond',queue:'enveloppe'},
 cayman:{uc:.30,uf:.49,ur:.62,ub:.72,hd:.60,hb:0.62,rb:.4,visage:'rond'},
 twingo2:{lampe:{rond:.092,xi:.40,xo:.86},sourire:.07,visage:'rond',queue:'barre',uc:.215,uf:.42,ur:.86,ub:.98,rb:.62,hb:.66,hn:.50,
  roofW:.76,descend:.03,capot:2.8,nF:2.0,nR:2.4},
 a3_8y:{uc:.30,uf:.48,ur:.875,ub:.97,rb:.48,hb:.645,hn:.54,visage:'prestige'},
 classea:{uc:.31,uf:.49,ur:.86,ub:.965,rb:.38,hb:.64,hn:.54,visage:'prestige'},
 mx5nd:{uc:.40,uf:.52,ur:0.655,ub:0.755,hb:0.64,hd:.64,rb:.5,custode:.08,visage:'pointu'},
 gr86:{hb:0.63,uc:.30,uf:.475,ur:.66,ub:.86,hd:.64,rb:.25,visage:'sport'},
 p911:{uc:.31,uf:.51,ur:.63,ub:.81,hd:.575,rb:.30,hb:.61,hn:.48,visage:'rond',queue:'enveloppe'},
};
/* ── Silhouettes de référence des 20 modèles les plus vus en jeu (voiture de départ, concession, circulation) ──
   Points relevés sur la vue de côté de la vraie voiture, à partir de ses cotes officielles. Chaque point est [u, v] :
   u = distance depuis le nez ÷ longueur, v = hauteur ÷ hauteur totale H.
     nez     hauteur du bord avant du capot (v seul)
     pied    pied du pare-brise (fin du capot, ligne de ceinture)
     pb      haut du pare-brise (début du toit)
     crete   point le plus haut du toit
     toitAr  fin du toit (haut de la lunette ou du hayon)
     lunette pied de la lunette (haut du coffre ou du hayon)
     queue   haut de la poupe (v seul) ; galbe : bombé de la lunette (0,25 = droite, plus = bombée)
   Ces tables remplacent, pour ces modèles, les positions du gabarit de famille ; le test 52 superpose la silhouette
   dessinée d'après ces points à la photo de profil du modèle. */
const SILHOUETTES={
 golf4:{nez:.51,pied:[.28,.645],pb:[.47,.965],crete:[.6,1],toitAr:[.87,.95],lunette:[.96,.69],queue:.665,galbe:.52},
 p206:{nez:.52,pied:[.27,.64],pb:[.47,.965],crete:[.62,1],toitAr:[.83,.92],lunette:[.95,.68],queue:.66,galbe:.4},
 p208:{nez:.55,pied:[.28,.665],pb:[.465,.975],crete:[.6,1],toitAr:[.855,.94],lunette:[.966,.69],queue:.67,galbe:.42},
 clio4:{nez:.53,pied:[.285,.66],pb:[.465,.97],crete:[.6,1],toitAr:[.82,.92],lunette:[.95,.69],queue:.67,galbe:.32},
 clio5:{nez:.53,pied:[.29,.65],pb:[.475,.97],crete:[.6,1],toitAr:[.83,.93],lunette:[.955,.675],queue:.66,galbe:.34},
 golf7:{nez:.54,pied:[.285,.655],pb:[.465,.975],crete:[.62,1],toitAr:[.875,.955],lunette:[.965,.685],queue:.66,galbe:.46},
 p308:{nez:.53,pied:[.30,.645],pb:[.485,.975],crete:[.63,1],toitAr:[.86,.95],lunette:[.962,.675],queue:.655,galbe:.4},
 c3:{nez:.56,pied:[.28,.675],pb:[.46,.98],crete:[.6,1],toitAr:[.87,.96],lunette:[.97,.70],queue:.68,galbe:.58},
 sandero:{nez:.55,pied:[.29,.665],pb:[.465,.975],crete:[.62,1],toitAr:[.875,.955],lunette:[.97,.69],queue:.67,galbe:.55},
 twingo2:{nez:.50,pied:[.215,.64],pb:[.43,.97],crete:[.62,1],toitAr:[.86,.94],lunette:[.98,.66],queue:.64,galbe:.62},
 megane3:{nez:.53,pied:[.29,.66],pb:[.48,.97],crete:[.62,1],toitAr:[.84,.93],lunette:[.955,.69],queue:.67,galbe:.32},
 logan3:{nez:.56,pied:[.31,.645],pb:[.45,.975],crete:[.58,1],toitAr:[.70,.94],lunette:[.85,.68],queue:.68,galbe:.5},
 captur2:{nez:.60,pied:[.285,.675],pb:[.46,.975],crete:[.6,1],toitAr:[.865,.94],lunette:[.965,.70],queue:.69,galbe:.5},
 p3008:{nez:.63,pied:[.30,.69],pb:[.48,.98],crete:[.62,1],toitAr:[.88,.95],lunette:[.97,.71],queue:.70,galbe:.6},
 bmw320d:{nez:.56,pied:[.34,.655],pb:[.47,.975],crete:[.57,1],toitAr:[.72,.93],lunette:[.87,.69],queue:.685,galbe:.42},
 classe_s:{nez:.57,pied:[.335,.65],pb:[.462,.975],crete:[.56,1],toitAr:[.745,.94],lunette:[.875,.69],queue:.685,galbe:.6},
 a110:{nez:.46,pied:[.30,.62],pb:[.45,.97],crete:[.53,1],toitAr:[.62,.92],lunette:[.80,.66],queue:.62,galbe:.3},
 p508:{nez:.54,pied:[.32,.655],pb:[.46,.975],crete:[.57,1],toitAr:[.69,.93],lunette:[.93,.70],queue:.69,galbe:.22},
 bmw520d:{nez:.57,pied:[.35,.655],pb:[.48,.975],crete:[.58,1],toitAr:[.725,.93],lunette:[.872,.69],queue:.685,galbe:.42},
 classe_e:{nez:.56,pied:[.34,.655],pb:[.47,.975],crete:[.57,1],toitAr:[.72,.93],lunette:[.865,.69],queue:.685,galbe:.55},
};
/* table de silhouette → paramètres de forme (positions du pare-brise, du toit, de la lunette ; hauteurs) */
function depuis_silhouette(t){
 if(!t) return {};
 return {hn:t.nez,uc:t.pied[0],hb:t.pied[1],uf:t.pb[0],vf:t.pb[1],crete:t.crete[0],ur:t.toitAr[0],vr:t.toitAr[1],
  ub:t.lunette[0],hd:t.lunette[1],hq:t.queue,rb:t.galbe};
}
function forme(car){
 return Object.assign({},DEFAUT,FAMILLES[car.body]||FAMILLES.hatch,MODELES[car.id]||{},depuis_silhouette(SILHOUETTES[car.id]),car.sh||{});
}

/* ═══════════ 3. Mise en place : profil, plan, bas de caisse ═══════════ */
/* Renvoie l'objet S (état de la construction) : cotes, positions clés et fonctions de profil partagées par tous les éléments. */
function mise_en_place(car,base){
 const sh=forme(car);
 const S=Object.assign({car,sh},base);
 const {L,H,zf,zr,gc}=S;
 S.hn=(sh.hn-sh.nezBas)*H;
 S.hb=sh.hb*H;
 S.hd=sh.hd*H;
 S.uz=u=>zf-u*L;
 S.zc=S.uz(sh.uc);
 S.zRf=S.uz(sh.uf);
 S.zRr=S.uz(sh.ur);
 S.zrb=S.uz(sh.ub);
 S.wheels=[[S.afz,S.tF],[S.arz,S.tR]];
 S.rearLid=car.loc!=='front';
 S.archR=t=>t.rt+.045;   /* jour du passage de roue (les élargisseurs du tuning, js/58, sont calés dessus) */
 S.guard=t=>2*t.rt+.085;
 profil_central(S);
 plan_et_dessous(S);
 return S;
}

/* ligne médiane : capot, ceinture, coffre */
function profil_central(S){
 const {sh,hn,hb,hd,L,zf}=S;
 S.top=z=>{
  const u=(zf-z)/L;
  if(u<sh.uc){
   const t=clamp((sh.uc-u)/(sh.uc-.03),0,1);
   return hb-(hb-hn)*Math.pow(t,sh.capot);   /* le capot plonge vers le nez */
  }
  const t=clamp((u-sh.ub)/(1-sh.ub),0,1);
  if(sh.hq!=null){
   /* silhouette de référence : la ceinture monte vers le pied de lunette (hd), puis le coffre ou le hayon file vers la poupe (hq) */
   if(u<sh.ub) return lerp(hb,hd,sstep(sh.ub-.1,sh.ub,u));
   return lerp(hd,sh.hq*S.H,sstep(0,1,t));
  }
  if(u<sh.ub) return hb;
  return lerp(hb,hd,sstep(0,sh.rampe,t))-sh.deckDrop*sstep(.7,1,t);
 };
 /* hauteur minimale de l'aile au droit d'une roue : elle doit recouvrir le pneu */
 S.gdz=z=>{
  let g=0;
  for(const [z0,t] of S.wheels){
   const dz=Math.abs(z-z0),R=S.archR(t);
   g=Math.max(g,S.guard(t)*(1-sstep(R*.85,R+.26,dz)));
  }
  return g;
 };
}

/* plan (largeur selon la position), dessous (garde au sol, passages de roue), arrondi des extrémités */
function plan_et_dessous(S){
 const {sh,hw,zf,zr,gc}=S;
 const bosse=z=>{
  let b=0;
  for(const [z0,t] of S.wheels) b=Math.max(b,1-sstep(0,S.archR(t)+.55,Math.abs(z-z0)));
  return b;
 };
 S.bosseRoue=bosse;
 S.yfl=z=>{
  const d=Math.min(zf-z,z-zr);
  /* le dessous remonte aux deux bouts (angles d'attaque et de fuite) ; à l'arrière plus doucement : pas de « baignoire » */
  if(zf-z<z-zr) return gc+(d<.85?.2*Math.pow(1-d/.85,2):0);
  return gc+(d<.7?.12*Math.pow(1-d/.7,2):0);
 };
 S.yb=z=>{
  let y=S.yfl(z);
  for(const [z0,t] of S.wheels){
   const dz=Math.abs(z-z0),R=S.archR(t);
   if(dz<R) y=Math.max(y,t.rt+Math.sqrt(R*R-dz*dz)*.97);
  }
  return y;
 };
 /* arrondi des extrémités : wf = largeur relative, vf = hauteur relative (superellipses de plan et de profil) */
 S.endF=z=>{
  const dF=zf-z,dR=z-zr,front=dF<dR,d=front?dF:dR;
  const E=front?sh.eF:sh.eR,n=front?sh.nF:sh.nR,EV=front?.09:.07;   /* nez arrondi en plan ; face presque droite en profil */
  let wf=1,vf=1;
  if(d<E) wf=Math.pow(1-Math.pow(1-d/E,n),1/n);
  if(d<EV) vf=Math.pow(1-Math.pow(1-d/EV,3),1/3);
  return {wf,vf,d};
 };
 /* demi-largeur de la caisse : élargie aux ailes, plus étroite entre les roues */
 S.halfW=z=>S.hw*S.endF(z).wf*(1-sh.taille*(1-bosse(z)));
}

/* ═══════════ 4. Section transversale ═══════════ */
/* demi-section (x ≥ 0) de la caisse à l'abscisse z, du centre du fond au centre du dessus, points lissés.
   Le flanc d'une voiture moderne : bas de caisse rentrant, porte légèrement galbée, épaulement net (le point le plus large, à
   hauteur constante de l'optique au feu : `epaule` m sous la ceinture), puis la tôle rentre vers la vitre (cintre).
   Les hauteurs sont absolues (et non relatives à la hauteur de la section) : l'épaulement reste droit au-dessus des roues.
   Au droit des roues, les ailes sont au plus large (W officielle) ; entre les roues, la porte est en retrait de `ailes`. */
function demi_section(S,z){
 const {sh,gc}=S;
 const {wf,vf}=S.endF(z);
 const wfc=Math.max(wf,.07),vfc=Math.max(vf,.07);
 const w=(S.hw-.012)*wfc;
 const bo=S.bosseRoue(z),we=w*(1-sh.ailes*(1-bo));
 const yB=S.yb(z),ytc=S.top(z);
 const ytf=Math.max(ytc,Math.min(ytc+.3,S.gdz(z)));
 const yS=ytf-.006;
 const tuck=sh.tuck,cin=sh.cintre;
 /* hauteurs clés, ramenées dans [yB, yS] et toujours croissantes */
 const ep=Math.min(S.hb-sh.epaule,yS-.045);
 const bas=Math.min(gc+.2,ep-.12);
 const ys=[yB,yB+.002,yB+.03,bas,lerp(bas,ep,.55),ep-.022,ep,ep+.012,lerp(ep,yS,.55),yS-.014,yS];
 for(let i=1;i<ys.length;i++) ys[i]=Math.max(ys[i],ys[i-1]+.004);
 const cles=[
  [.5*w,ys[0]],
  [w*(1-tuck)-.01,ys[1]],
  [w*(1-tuck*.55),ys[2]],
  [we*(1-tuck*.2),ys[3]],
  [we*(1-.006),ys[4]],
  [we-.002,ys[5]],
  [we+.002,ys[6]],
  [we-.004,ys[7]],
  [w*(1-cin*.72),ys[8]],
  [w*(1-cin)+.002,ys[9]],
  [w*(1-cin)-.006,ys[10]],
  [w*(1-cin)-.03,yS+.2*(ytc-yS)],
  [w*(.9-cin),yS+.55*(ytc-yS)+.002],
  [.62*w,ytc],
 ];
 const pts=lisser(cles,2);
 const ym=(yB+ytc)/2;
 const sx=wf/wfc,sy=vf/vfc;
 return pts.map(p=>[p[0]*sx,ym+(p[1]-ym)*sy]);
}

/* anneau complet (gauche → droite) pour le loft ; `ouvert` : le dessus (capot) est laissé libre */
function anneau(S,z,ouvert){
 const r=demi_section(S,z);
 const pts=[];
 for(let i=r.length-1;i>=0;i--) pts.push([-r[i][0],r[i][1]]);
 for(let i=0;i<r.length;i++) pts.push(r[i]);
 return {z,pts,closed:!ouvert,saut:[r.length-1]};
}

/* ═══════════ 5. Coque ═══════════ */
function zone_capot(S){
 const {zf,zr,L,sh}=S;
 S.lidLo=S.rearLid?zr+L*(1-(sh.lidR||.93)):S.zc;
 S.lidHi=S.rearLid?S.zrb-.02:zf-.13;
}

/* abscisses des tranches de la coque : régulières (plus serrées aux extrémités) + autour des passages de roue et du capot */
function tranches(S){
 const {L,zr,zf}=S;
 const zset=new Set(),N=Math.round(L*18);
 for(let i=0;i<=N;i++) zset.add(+(zr+L*(.5-.5*Math.cos(PI*i/N))).toFixed(4));
 for(const [z0,t] of S.wheels){
  const R=S.archR(t);
  for(const s of [-1,1]) for(const e of [-.004,0,.004,.03,.06]) zset.add(+(z0+s*(R+e)).toFixed(4));
 }
 for(const e of [-.003,0,.003]){
  zset.add(+(S.lidLo+e).toFixed(4));
  zset.add(+(S.lidHi+e).toFixed(4));
 }
 /* pas de tranche à moins de 5 mm du bout : le premier triangle serait un plan parfait, confondu avec n'importe quelle pièce plaquée dessus */
 return [...zset].filter(z=>z>=zr&&z<=zf&&(z-zr<.0001||zf-z<.0001||(z-zr>.005&&zf-z>.005))).sort((a,b)=>a-b);
}

function coque(S){
 zone_capot(S);
 S.zs=tranches(S);
 S.nTranches=S.zs.length;
 const rings=S.zs.map(z=>anneau(S,z,z>=S.lidLo-.0005&&z<=S.lidHi+.0005));
 const g=loft(rings);
 redresser_les_bouts(g,rings.length,rings[0].pts.length);
 return g;
}

/* aux deux extrémités la section se réduit à un point : sa normale est mal définie, on la met à l'horizontale (vers l'avant ou l'arrière) */
function redresser_les_bouts(g,nRings,K){
 const nor=g.attributes.normal;
 for(let r=0;r<1;r++){
  const k=1;
  for(const [ring,sens] of [[r,-1],[nRings-1-r,1]]){
   for(let j=0;j<K;j++){
    const i=ring*K+j;
    const nx=nor.getX(i)*(1-k),ny=nor.getY(i)*(1-k),nz=nor.getZ(i)*(1-k)+sens*k,l=Math.hypot(nx,ny,nz)||1;
    nor.setXYZ(i,nx/l,ny/l,nz/l);
   }
  }
 }
 nor.needsUpdate=true;
}

/* abscisse x de la surface latérale à la hauteur y (côté +x), pour poser joints et poignées sur la tôle */
function x_flanc(S,z,y){
 const r=demi_section(S,z);
 let best=0;
 for(let i=0;i<r.length-1;i++){
  const a=r[i],b=r[i+1];
  if((y>=a[1]&&y<=b[1])||(y<=a[1]&&y>=b[1])){
   const t=(y-a[1])/(b[1]-a[1]||1);
   return a[0]+(b[0]-a[0])*t;
  }
  best=Math.max(best,a[0]);
 }
 return best;
}

/* ═══════════ 6. Capot (ou capot arrière) ═══════════ */
/* panneau bombé dont le bord rejoint la coque : coordonnées locales à la charnière (z − lidLo, y − pivY) */
function capot(S){
 const {sh,hw}=S;
 const hLen=S.lidHi-S.lidLo,pivY=S.top(S.lidLo);
 const ks=[-1,-.78,-.55,-.4,-.25,0,.25,.4,.55,.78,1];
 const forme_k=(z,dy,largeur)=>{
  const {wf}=S.endF(z),w=.62*S.hw*wf*largeur,y0=S.top(z)+dy-pivY;
  /* deux nervures longitudinales qui s'estompent vers la charnière et vers le nez */
  const t=(z-S.lidLo)/Math.max(.1,hLen),fond=sstep(.05,.3,t)*(1-sstep(.8,1,t));
  const nervure=k=>.011*fond*Math.exp(-Math.pow((Math.abs(k)-.4)/.09,2));
  return {z:z-S.lidLo,closed:false,pts:ks.map(k=>[k*w,y0+.005+sh.bombe*(1-k*k)-.012*Math.pow(Math.abs(k),4)+nervure(k)])};
 };
 const lz=[];
 for(let i=0;i<=16;i++) lz.push(S.lidLo+hLen*(i/16));
 const dessus=lz.map(z=>forme_k(z,0,1));
 const dernier=forme_k(S.lidHi,0,1);
 dessus.push({z:dernier.z+.002,closed:false,pts:dernier.pts.map(p=>[p[0]*.985,p[1]-.05])});
 const dessous=lz.map(z=>forme_k(z,-.035,.9));
 S.hLen=hLen;
 S.pivY=pivY;
 return {hoodTop:loft(dessus),hoodUnder:loft(dessous)};
}

/* ═══════════ 7. Habitacle (toit, montants) ═══════════ */
/* ligne de toit y(z) et fonction de largeur de l'habitacle ; le toit s'élargit puis se resserre (cintre) selon sa hauteur */
function ligne_de_toit(S){
 const {sh,H,hw}=S;
 const pts=[
  [S.zrb,S.top(S.zrb)],
  [lerp(S.zrb,S.zRr,.25),lerp(S.top(S.zrb),H,sh.rb)],
  [S.zRr,sh.vr?sh.vr*H:H-.03-sh.descend],
  [sh.crete?S.uz(sh.crete):lerp(S.zRr,S.zRf,sh.descend>0?.62:.5),H],
  [S.zRf,sh.vf?Math.min(H-.012,sh.vf*H):H-.012],
  [lerp(S.zRf,S.zc,.55),lerp(H-.012,S.top(S.zc),.4+sh.fb*.2)],
  [S.zc,S.top(S.zc)],
 ];
 S.roofY=curveFn(pts);
 S.rayon_toit=sh.arete;
 S.gz=z=>{
  const {wf}=S.endF(z);
  const y0=S.top(z)-.015;
  const yR=Math.max(S.roofY(z),S.top(z));
  const wg=((hw-.012)*(1-sh.cintre)-.01)*wf;   /* dans le prolongement de l'arête de l'aile : pas de marche à la ceinture */
  const h=yR-y0;
  const wt=wg*lerp(1,sh.roofW,sstep(0,.3,h));
  const cc=Math.min(S.rayon_toit,Math.max(.002,h)*.35);
  const sag=Math.min(sh.bombeToit,h*.4);
 /* yW : haut du flanc, là où commence l'arrondi du toit (le bord du toit est plus bas que son milieu, bombé) */
 return {y0,yR,wg,wt,h,cc,sag,yW:yR-sag-cc};
 };
 /* hauteur du dessus du toit à la distance x de l'axe : légèrement bombé en travers */
 S.toitY=(g,x)=>g.yR-g.sag*Math.pow(x/Math.max(.1,g.wt),2);
}

/* x de la paroi latérale de l'habitacle à la hauteur y (flanc convexe) */
function x_habitacle(S,g,y){
 const t=clamp((y-g.y0)/Math.max(1e-4,g.yW-g.y0),0,1);
 return g.wg+(g.wt-g.wg)*t+.012*Math.sin(PI*t);
}

/* anneau fermé de l'habitacle (flanc, arrondi d'arête, dessus bombé) */
/* hauteurs des 6 points du flanc : pied, ceinture, bas puis haut de la vitre, deux points avant l'arrondi du toit */
function hauteurs_du_flanc(S,g){
 const haut=g.yW;
 if(haut<S.ybw+.08) return {ys:[0,1,2,3,4,5].map(k=>g.y0+Math.max(.002,haut-g.y0)*k/5),vitre:false};
 const yw=clamp(S.winTop(z_de(g)),S.ybw+.03,haut-.003);
 return {ys:[g.y0,S.ybw,yw,lerp(yw,haut,.4),lerp(yw,haut,.75),haut],vitre:true};
}
const z_de=g=>g.z;

/* tronçons du pourtour à ne pas dessiner : les baies vitrées (côtés, pare-brise, lunette) sont de vrais trous dans la tôle,
   on voit l'intérieur à travers le verre. Les montants entre deux vitres restent pleins. */
function baies(S,z,L,vitreOk){
 const saut=[L-1];
 if(!vitreOk) return saut;
 const dansBaie=(z>S.zE+.01&&z<S.zS-.01)&&!S.pilierZ.some(b=>Math.abs(z-b)<.055);
 if(dansBaie) saut.push(L+1,L-3);
 const toit=(z>S.zRf+.04&&z<S.zc-.04)||(z>S.zrb+.04&&z<S.zRr-.04);
 if(toit){
  for(let i=8;i<=L-2;i++) saut.push(L+i,L-2-i);
  saut.push(2*L-1);
 }
 return saut;
}

function anneau_habitacle(S,z){
 const g=S.gz(z),demi=[];
 g.z=z;
 const fl=hauteurs_du_flanc(S,g);
 for(const y of fl.ys) demi.push([x_habitacle(S,g,y),y]);
 const xc=g.wt-g.cc;
 for(let k=1;k<=6;k++){
  const a=k/6*PI/2;
  const x=xc+g.cc*Math.cos(a);
  demi.push([x,S.toitY(g,Math.min(x,g.wt))-g.cc*(1-Math.sin(a))]);
 }
 for(let k=1;k<=3;k++){
  const x=xc*(1-k/4);
  demi.push([x,S.toitY(g,x)]);
 }
 /* de la gauche vers la droite en passant par le toit */
 const pts=[];
 for(let i=demi.length-1;i>=0;i--) pts.push([-demi[i][0],demi[i][1]]);
 for(let i=0;i<demi.length;i++) pts.push(demi[i]);
 return {z,pts,closed:true,saut:baies(S,z,demi.length,fl.vitre)};
}

function habitacle(S){
 const rings=[],N=60;
 for(let i=0;i<=N;i++) rings.push(anneau_habitacle(S,S.zrb+(S.zc-S.zrb)*(.5-.5*Math.cos(PI*i/N))));
 return loft(rings);
}

/* ═══════════ 8. Vitres : pare-brise, lunette, vitres latérales, joints noirs ═══════════ */
/* bande de verre bombée suivant le toit : de za (bas) à zb (haut), largeur 2·a(z), décalée de `ecart` au-dessus de la tôle */
function verre_axial(S,za,zb,ecart,marge){
 const n=14,m=8;
 return nappe(n,m,(s,t)=>{
  const z=za+(zb-za)*s,g=S.gz(z);
  const reduc=sstep(0,.25,g.h);
  const a=Math.max(.08,lerp(g.wg-.07,g.wt-.055,reduc)+marge);
  const x=a*(2*t-1);
  const pente=(S.roofY(z+.01)-S.roofY(z-.01))/.02,k=Math.sqrt(1+pente*pente);   /* décalage mesuré selon la normale du toit */
  return [x,S.toitY(g,Math.min(Math.abs(x),g.wt))+(ecart+.0045)*k,z];
 },[0,1,0]);
}

/* vitre latérale (grille régulière suivant la courbure de l'habitacle) ; `marge` agrandit pour faire le joint noir */
function verre_lateral(S,za,zb,sg,ecart,marge){
 const nz=Math.max(4,Math.round((za-zb)/.05)),ny=5;
 return nappe(nz,ny,(s,t)=>{
  const z=za+(zb-za)*s,g=S.gz(z);
  const yb=S.ybw-marge,yt=Math.min(S.winTop(z)+marge,S.roofY(z)-.02+marge*.3);
  const y=yb+(yt-yb)*t;
  const zz=z+(s<.5?marge:-marge)*0;
  return [sg*(x_habitacle(S,g,y)+ecart),y,zz];
 },[sg,0,0]);
}

/* cadre sombre (joint de vitre et montants noirs) : anneau de largeur `marge` autour d'une vitre, sans panneau au milieu
   (sinon l'intérieur de la voiture ne se verrait pas à travers le verre). `cote(cote, u, m)` donne le point [x,y,z] d'un côté. */
function anneau_de_cadre(cote,vers,pasParCote){
 const N=pasParCote,total=4*(N+1);
 return nappe(total,1,(s,t)=>{
  const i=Math.min(total-1,Math.round(s*total)),k=Math.floor(i/(N+1)),u=(i%(N+1))/N;
  return cote(k,u,t);
 },vers);
}

function cadre_axial(S,za,zb,ecart,marge){
 const dir=Math.sign(za-zb)||1;
 const ar=z=>{const g=S.gz(z);return Math.max(.08,lerp(g.wg-.07,g.wt-.055,sstep(0,.25,g.h)));};
 const pt=(x,z)=>{
  const g=S.gz(z),pente=(S.roofY(z+.01)-S.roofY(z-.01))/.02,k=Math.sqrt(1+pente*pente);
  return [x,S.toitY(g,Math.min(Math.abs(x),g.wt))+(ecart+.0045)*k,z];
 };
 const cote=(k,u,t)=>{
  const m=marge*t;
  if(k===0){const z=za+dir*m,a=ar(za)+m;return pt(a*(2*u-1),z);}
  if(k===1){const z=lerp(za+dir*m,zb-dir*m,u);return pt(ar(clamp(z,Math.min(za,zb),Math.max(za,zb)))+m,z);}
  if(k===2){const z=zb-dir*m,a=ar(zb)+m;return pt(a*(1-2*u),z);}
  const z=lerp(zb-dir*m,za+dir*m,u);
  return pt(-(ar(clamp(z,Math.min(za,zb),Math.max(za,zb)))+m),z);
 };
 return anneau_de_cadre(cote,[0,1,0],8);
}

function cadre_lateral(S,za,zb,sg,ecart,marge){
 const dir=Math.sign(za-zb)||1;
 const pt=(z,y)=>[sg*(x_habitacle(S,S.gz(z),y)+ecart),y,z];
 const haut=z=>Math.min(S.winTop(z),S.roofY(z)-.03);
 const cote=(k,u,t)=>{
  const m=marge*t;
  if(k===0){const z=lerp(za,zb,u);return pt(z,S.ybw-m);}
  if(k===1){return pt(zb-dir*m,lerp(S.ybw,haut(zb),u));}
  if(k===2){const z=lerp(zb,za,u);return pt(z,haut(z)+m*.5);}
  return pt(za+dir*m,lerp(haut(za),S.ybw,u));
 };
 return anneau_de_cadre(cote,[sg,0,0],Math.max(6,Math.round((za-zb)/.06)));
}

/* position des vitres (hauteur de ceinture, début et fin de la vitre latérale, montants de porte) : doit être connue avant la construction de l'habitacle */
function zone_vitree(S){
 const {sh,car,hb}=S;
 ligne_de_toit(S);
 S.ybw=hb+.028;
 S.winTop=z=>Math.max(S.roofY(z)-sh.bombeToit-.05,S.ybw+.03);
 S.sideX=(z,y)=>x_habitacle(S,S.gz(z),y)+.0135;
 let zS=S.zc;
 while(zS>S.zRf&&S.roofY(zS)<S.ybw+.15) zS-=.01;
 zS-=.04;
 let zE=S.zrb;
 while(zE<S.zRr&&S.roofY(zE)<S.ybw+.15) zE+=.01;
 zE+=sh.cp;
 /* custode : la vitre latérale s'arrête `custode` m en avant de la fin du toit (gros montant arrière d'une Golf, fin d'un break) */
 zE=Math.max(zE,S.zRr+sh.custode);
 S.zS=zS;
 S.zE=zE;
 const pill=car.doors<=3?[]:sh.pill;
 S.pilierZ=pill.map(u=>S.uz(u));
}

function vitres(S,sortie){
 const {sh,car}=S,zS=S.zS,zE=S.zE;
 sortie.glass.push(verre_axial(S,S.zc-.03,S.zRf+.025,.0105,0));
 sortie.glass.push(verre_axial(S,S.zRr-.025,S.zrb+.03,.0105,0));
 sortie.dark.push(cadre_axial(S,S.zc-.012,S.zRf+.04,.0035,.025));
 sortie.dark.push(cadre_axial(S,S.zRr-.04,S.zrb+.012,.0035,.025));
 const bz=S.pilierZ,pw=.11,segs=[];
 let cur=zS;
 for(const b of bz){
  segs.push([cur,b+pw/2]);
  cur=b-pw/2;
 }
 segs.push([cur,zE]);
 for(const sg of [-1,1]){
  sortie.dark.push(cadre_lateral(S,zS+.02,zE-.015,sg,.0085,.03));
  for(let i=0;i<segs.length-1;i++) sortie.dark.push(verre_lateral(S,segs[i][1],segs[i+1][0],sg,.0085,0));   /* montants noirs entre les vitres */
  for(const s of segs){
   if(s[0]-s[1]>.12) sortie.glass.push(verre_lateral(S,s[0],s[1],sg,.0135,0));
  }
 }
}

/* ═══════════ 8b. Mesures pour les tests : lissage des normales, enfoncement des pièces ═══════════ */
/* angle moyen (degrés) entre les normales de deux sommets reliés par une arête, sur la coque et l'habitacle ; + nombre de tranches */
function lissage(S){
 let somme=0,n=0,pire=0;
 for(const g of [coque(S),habitacle(S)]){
  const nor=g.attributes.normal.array,pos=g.attributes.position.array,ix=g.index.array,vu=new Set();
  for(let i=0;i<ix.length;i+=3){
   for(let k=0;k<3;k++){
    const a=ix[i+k],b=ix[i+(k+1)%3],cle=a<b?a*1e6+b:b*1e6+a;
    if(vu.has(cle)) continue;
    vu.add(cle);
    /* une arête de longueur nulle (sommets doublés exprès) ne sépare pas deux points de la surface */
    if(Math.hypot(pos[3*a]-pos[3*b],pos[3*a+1]-pos[3*b+1],pos[3*a+2]-pos[3*b+2])<1e-6) continue;
    const d=nor[3*a]*nor[3*b]+nor[3*a+1]*nor[3*b+1]+nor[3*a+2]*nor[3*b+2];
    const ang=Math.acos(clamp(d,-1,1))*180/PI;
    if(!isFinite(ang)) continue;
    somme+=ang;
    n++;
    pire=Math.max(pire,ang);
   }
  }
  g.dispose();
 }
 return {moyenne:somme/Math.max(1,n),pire,tranches:S.nTranches};
}

/* profondeur (m) dont le point (x,y,z) s'enfonce dans la coque ou dans l'habitacle ; 0 s'il est dehors.
   Le capot (zone ouverte au-dessus de ±62 % de la demi-largeur) n'est pas compté : on y voit le moteur. */
function profondeur(S,x,y,z){
 const xa=Math.abs(x);
 let pr=0;
 if(z<S.zf&&z>S.zr){
  const demi=demi_section(S,z),row={demi,bas:demi[0][1],haut:demi[demi.length-1][1]};
  const m=marge_section(row,xa,y);
  const sousCapot=z>=S.lidLo&&z<=S.lidHi&&xa<.62*S.halfW(z)&&y>S.top(z)-.1;
  if(m>0&&!sousCapot) pr=m;
 }
 if(y>S.hb&&z<S.zc&&z>S.zrb){
  const g=S.gz(z),dehors=x_habitacle(S,g,y);
  if(y<S.toitY(g,Math.min(xa,g.wt))-.001&&xa<g.wt-g.cc&&y>g.y0+.01) pr=Math.max(pr,S.toitY(g,Math.min(xa,g.wt))-y);
  else if(y>g.y0+.02&&y<g.yW&&xa<dehors) pr=Math.max(pr,dehors-xa);
 }
 return pr;
}

/* ═══════════ 9. Surface de la coque aux extrémités : où poser feux, calandre, plaque ═══════════ */
/* table de sections espacées de 4 mm depuis le bout de la voiture (avant ou arrière) : sert à projeter un point (x,y) sur la face */
function table_bout(S,front){
 const cle=front?'_tabAv':'_tabAr';
 if(S[cle]) return S[cle];
 const E=(front?S.sh.eF:S.sh.eR)+.06,pas=.004,tab=[];
 for(let d=0;d<=E;d+=pas){
  const z=front?S.zf-d:S.zr+d;
  const demi=demi_section(S,z);
  tab.push({d,demi,bas:demi[0][1],haut:demi[demi.length-1][1]});
 }
 S[cle]=tab;
 return tab;
}

/* marge (m) d'un point (xa,y) à l'intérieur de la section : positive = le point est dans la tôle */
function marge_section(row,xa,y){
 if(y<row.bas||y>row.haut) return Math.min(y-row.bas,row.haut-y);
 const r=row.demi;
 let x=0;
 for(let i=0;i<r.length-1;i++){
  const a=r[i],b=r[i+1];
  if((y>=a[1]&&y<=b[1])||(y<=a[1]&&y>=b[1])){
   x=a[0]+(b[0]-a[0])*(y-a[1])/((b[1]-a[1])||1);
   break;
  }
 }
 return Math.min(x-xa,y-row.bas,row.haut-y);
}

/* z de la surface (face avant ou arrière) au point (xa = |x|, y) : première section qui contient ce point */
function z_bout(S,front,xa,y){
 const tab=table_bout(S,front);
 let lo=0,hi=tab.length-1;
 if(marge_section(tab[hi],xa,y)<0) return front?S.zf-tab[hi].d:S.zr+tab[hi].d;
 while(hi-lo>1){
  const m=(lo+hi)>>1;
  if(marge_section(tab[m],xa,y)>=0) hi=m;
  else lo=m;
 }
 const a=marge_section(tab[lo],xa,y),b=marge_section(tab[hi],xa,y);
 const t=b-a>1e-9?clamp(-a/(b-a),0,1):1;
 const d=lerp(tab[lo].d,tab[hi].d,t);
 return front?S.zf-d:S.zr+d;
}

/* hauteur de la tôle à la distance xa de l'axe (partie haute de la section) */
function haut_a(row,xa){
 const r=row.demi;
 for(let i=r.length-1;i>0;i--){
  if(r[i-1][0]>=xa&&r[i][0]<=xa){
   const t=(xa-r[i][0])/((r[i-1][0]-r[i][0])||1);
   return r[i][1]+(r[i-1][1]-r[i][1])*t;
  }
 }
 return row.haut;
}

/* ramène (xa,y) à l'intérieur de la section pleine (loin du bout), pour qu'un feu ne déborde jamais de la caisse */
function dans_la_tole(S,front,xa,y){
 const tab=table_bout(S,front),row=tab[tab.length-1];
 let xmax=0;
 const r=row.demi;
 for(let i=0;i<r.length;i++) xmax=Math.max(xmax,r[i][0]);
 const yc=clamp(y,row.bas+.01,haut_a(row,Math.min(xa,xmax))-.012);
 let x=0;
 for(let i=0;i<r.length-1;i++){
  const a=r[i],b=r[i+1];
  if((yc>=a[1]&&yc<=b[1])||(yc<=a[1]&&yc>=b[1])){
   x=a[0]+(b[0]-a[0])*(yc-a[1])/((b[1]-a[1])||1);
   break;
  }
 }
 return [Math.min(xa,Math.max(0.02,x-.012)),yc];
}

/* plaque en relief posée sur la face : fn(s,t) → [x,y] ; `relief` = hauteur (m) au-dessus de la tôle, mesurée selon la normale de la tôle
   (sinon, sur les coins arrondis, la plaque serait presque dans le plan de la tôle) ; renvoie une géométrie */
function applique(S,front,fn,nu,nv,relief){
 const dir=front?1:-1;
 /* une maille tous les 3 cm au plus, pour que la plaque épouse la courbure de la tôle sans la traverser */
 const a=fn(0,0),b=fn(1,0),c=fn(0,1);
 nu=Math.min(40,Math.max(nu,Math.ceil(Math.hypot(b[0]-a[0],b[1]-a[1])/.03)));
 nv=Math.min(40,Math.max(nv,Math.ceil(Math.hypot(c[0]-a[0],c[1]-a[1])/.03)));
 return nappe(nu,nv,(s,t)=>{
  const p=fn(s,t),sg=p[0]<0?-1:1;
  const q=dans_la_tole(S,front,Math.abs(p[0]),p[1]);
  const xa=q[0],y=q[1],z=z_bout(S,front,xa,y);
  const e=.02,xl=Math.max(0,xa-e);
  const zx=sg*(z_bout(S,front,xa+e,y)-z_bout(S,front,xl,y))/(xa+e-xl);
  const zy=(z_bout(S,front,xa,y+e)-z_bout(S,front,xa,y-e))/(2*e);
  const nx=front?-zx:zx,ny=front?-zy:zy,nz=dir,n=Math.hypot(nx,ny,nz);
  return [sg*xa+nx/n*relief,y+ny/n*relief,z+nz/n*relief];
 },[0,0,dir]);
}

/* quadrilatère de coins c = [[x,y] × 4] (haut-intérieur, haut-extérieur, bas-extérieur, bas-intérieur), interpolation bilinéaire */
function quad(c){
 return (s,t)=>{
  const hx=lerp(c[0][0],c[1][0],s),hy=lerp(c[0][1],c[1][1],s);
  const bx=lerp(c[3][0],c[2][0],s),by=lerp(c[3][1],c[2][1],s);
  return [lerp(hx,bx,t),lerp(hy,by,t)];
 };
}
const disque=(cx,cy,r)=>(s,t)=>[cx+r*s*Math.cos(t*TAU),cy+r*s*Math.sin(t*TAU)];
/* même quadrilatère, agrandi de m (mètres) tout autour : pour les cerclages sombres */
function elargi(c,m){
 const cx=(c[0][0]+c[1][0]+c[2][0]+c[3][0])/4,cy=(c[0][1]+c[1][1]+c[2][1]+c[3][1])/4;
 return c.map(p=>[p[0]+Math.sign(p[0]-cx)*m,p[1]+Math.sign(p[1]-cy)*m]);
}

/* ═══════════ 10. Visage : phares, calandre, prises d'air ═══════════ */
/* visages : lampe = {xi,xo (fractions de la demi-largeur), h (m), pente (m : le coin extérieur est plus bas), rond (rayon)},
   calandre = {w (fraction de hw), h (m), bas (m sous le phare), cadre (chrome), barres}, prise = {w, h}, drl = 'ligne' | 'c' | 'trois' */
const VISAGES={
 std:{lampe:{xi:.34,xo:.97,h:.115,mont:.035,tour:.16},calandre:{w:.46,h:.08,bas:.07,cadre:false,barres:3},prise:{w:.80,h:.14},drl:'ligne'},
 pointu:{lampe:{xi:.38,xo:.98,h:.095,mont:.05,tour:.22},calandre:{w:.42,h:.07,bas:.06,cadre:false,barres:2},prise:{w:.78,h:.14},drl:'c'},
 rond:{lampe:{xi:.44,xo:.82,h:.11,mont:0,rond:.075},calandre:{w:.36,h:.065,bas:.08,cadre:false,barres:0},prise:{w:.62,h:.11},drl:'ligne'},
 sport:{lampe:{xi:.40,xo:.98,h:.085,mont:.045,tour:.2},calandre:{w:.60,h:.07,bas:.06,cadre:false,barres:3},prise:{w:.96,h:.17},drl:'trois'},
 suv:{lampe:{xi:.44,xo:.96,h:.10,mont:.035,tour:.18},calandre:{w:.62,h:.13,bas:.04,cadre:true,barres:3},prise:{w:.74,h:.13},drl:'c'},
 utilitaire:{lampe:{xi:.40,xo:.97,h:.15,mont:0,tour:.1},calandre:{w:.50,h:.09,bas:.09,cadre:false,barres:2},prise:{w:.78,h:.10},drl:'ligne'},
 prestige:{lampe:{xi:.42,xo:.98,h:.10,mont:.04,tour:.2},calandre:{w:.52,h:.12,bas:.02,cadre:true,barres:5},prise:{w:.90,h:.15},drl:'ligne'},
 ferme:{lampe:{xi:.40,xo:.98,h:.09,mont:.045,tour:.2},calandre:{w:.30,h:.05,bas:.07,cadre:false,barres:0},prise:{w:.64,h:.12},drl:'ligne'},
};

/* niveaux de relief au-dessus de la tôle (m) : deux pièces de matières différentes sont toujours séparées d'au moins 8 mm,
   sinon leurs faces seraient quasi confondues (scintillement et « faces superposées ») */
const NIV={fond:.008,bord:.018,verre:.028,saillie:.038};

function lampe_avant(S,o,v,yh,sg){
 const hw=S.hw,L=v.lampe;
 const xi=sg*hw*L.xi,xo=sg*hw*L.xo;
 const c=[[xi,yh],[xo,yh+L.mont],[xo,yh-L.h+L.mont*.5],[xi,yh-L.h]];   /* l'optique monte sur l'aile */
 if(L.rond){
  const cx=sg*hw*(L.xi+L.xo)/2,cy=yh-L.h*.5;
  o.dark.push(applique(S,true,disque(cx,cy,L.rond*1.22),2,20,NIV.fond));
  o.chrome.push(applique(S,true,disque(cx,cy,L.rond*1.08),2,20,NIV.bord));
  o.glass.push(applique(S,true,disque(cx,cy,L.rond),3,20,NIV.verre));
  o.head.push(applique(S,true,disque(cx,cy,L.rond*.42),2,14,NIV.saillie));
  return c;
 }
 o.dark.push(applique(S,true,quad(elargi(c,.012)),5,5,NIV.fond));
 o.chrome.push(applique(S,true,quad(c),6,3,NIV.bord));
 o.glass.push(applique(S,true,quad(c),8,4,NIV.verre));
 if(L.ronds===2) deux_ronds(S,o,c,L);
 else projecteurs(S,o,c,L);
 if(L.tour>0) phare_sur_aile(S,o,c,L,sg);
 return c;
}

/* pièce posée sur le flanc (côté sg) : fn(s,t) → [z,y] ; relief mesuré vers l'extérieur */
function applique_flanc(S,sg,fn,nu,nv,relief){
 return nappe(nu,nv,(s,t)=>{
  const p=fn(s,t);
  return [sg*(x_flanc(S,p[0],p[1])+relief),p[1],p[0]];
 },[sg,0,0]);
}

/* l'optique déborde sur l'aile (comme presque toutes les voitures depuis 2000) : son coin extérieur se prolonge vers l'arrière
   sur `tour` m, en s'effilant (le haut descend, le bas remonte) */
function phare_sur_aile(S,o,c,L,sg){
 const yT=c[1][1],yB=c[2][1],z0=z_bout(S,true,Math.abs(c[1][0])*.92,(yT+yB)/2)-.002,lg=L.tour;   /* raccord sans jour avec l'optique */
 const forme=(m,rel)=>applique_flanc(S,sg,(s,t)=>{
  const z=z0-s*lg,haut=lerp(yT+m,lerp(yT,yB,.55)+m*.5,Math.pow(s,1.3)),bas=lerp(yB-m,lerp(yT,yB,.8)-m*.5,s*s);
  return [z,lerp(haut,bas,t)];
 },8,3,rel);
 o.dark.push(forme(.01,NIV.fond));
 o.chrome.push(forme(0,NIV.bord));
 o.glass.push(forme(0,NIV.verre));
 /* fil lumineux (feu de jour) le long du haut de l'optique */
 o.head.push(applique_flanc(S,sg,(s,t)=>{
  const z=z0-s*lg*.75,y=lerp(yT,lerp(yT,yB,.55),Math.pow(s,1.3))-.012-t*.011;
  return [z,y];
 },8,1,NIV.saillie));
}

/* un projecteur rond (couronne chromée, cœur sombre, point lumineux) côté extérieur de l'optique, et un réflecteur à lamelles côté intérieur */
function projecteurs(S,o,c,L){
 const cy=(c[0][1]+c[3][1])/2-.004,r=Math.min(.042,L.h*.36);
 const cx=lerp(c[0][0],c[1][0],.66);
 o.chrome.push(applique(S,true,disque(cx,cy,r),2,16,NIV.verre+.006));
 o.dark.push(applique(S,true,disque(cx,cy,r*.74),2,14,NIV.saillie+.004));
 o.head.push(applique(S,true,disque(cx+Math.sign(cx)*r*.12,cy,r*.3),2,10,NIV.saillie+.014));
 const x0=lerp(c[0][0],c[1][0],.12),x1=lerp(c[0][0],c[1][0],.4);
 for(let k=0;k<3;k++){
  const y=cy+(k-1)*L.h*.22;
  o.dark.push(applique(S,true,quad([[x0,y+.005],[x1,y+.005],[x1,y-.005],[x0,y-.005]]),6,1,NIV.saillie+.004));
 }
}

/* deux optiques rondes côte à côte sous la même glace (Golf IV) : couronne chromée, cœur sombre, ampoule */
function deux_ronds(S,o,c,L){
 const cy=(c[0][1]+c[3][1])/2-.003,r=Math.min(.045,L.h*.4);
 for(const t of [.3,.7]){
  const cx=lerp(c[0][0],c[1][0],t);
  o.chrome.push(applique(S,true,disque(cx,cy,r),2,16,NIV.verre+.006));
  o.dark.push(applique(S,true,disque(cx,cy,r*.72),2,14,NIV.saillie+.004));
  o.head.push(applique(S,true,disque(cx,cy,r*.32),2,10,NIV.saillie+.014));
 }
}

function feux_de_jour(S,o,v,c,sg){
 const a=c[0],b=c[1],d=c[3],e=c[2];
 if(v.drl==='ligne'){
  const bas=[[d[0],d[1]-.012],[e[0],e[1]-.012],[e[0],e[1]-.026],[d[0],d[1]-.026]];
  o.head.push(applique(S,true,quad(bas),8,2,NIV.verre));
 }else if(v.drl==='c'){
  const q=[[a[0],a[1]+.004],[b[0],b[1]+.004],[b[0],b[1]-.012],[a[0],a[1]-.012]];
  o.head.push(applique(S,true,quad(q),8,2,NIV.saillie));
 }else{
  for(let k=0;k<3;k++){
   const x0=lerp(a[0],b[0],.15+k*.28),x1=lerp(a[0],b[0],.15+k*.28+.2);
   const y=a[1]-.02-k*.002;
   o.head.push(applique(S,true,quad([[x0,y],[x1,y],[x1,y-.03],[x0,y-.03]]),3,2,NIV.saillie));
  }
 }
 const ia=[[sg*S.hw*.88,c[2][1]+.05],[sg*S.hw*.97,c[2][1]+.055],[sg*S.hw*.97,c[2][1]+.012],[sg*S.hw*.88,c[2][1]+.012]];
 o.amber.push(applique(S,true,quad(ia),4,2,NIV.bord));
}

function calandre(S,o,v,yh){
 const g=v.calandre,hw=S.hw;
 if(g.w<=0) return;
 const yt=yh-.01,yb=yt-g.h;
 const w=Math.min(hw*g.w,hw*v.lampe.xi-.035);
 const wb=w*(g.evase||.94);   /* evase > 1 : calandre trapézoïdale, plus large en bas (308) */
 o.dark.push(applique(S,true,quad([[-w,yt],[w,yt],[wb,yb],[-wb,yb]]),12,3,NIV.fond));
 for(let k=0;k<g.barres;k++){
  const y=yt-(k+.5)*g.h/g.barres;
  o.trim.push(applique(S,true,quad([[-w*.96,y+.004],[w*.96,y+.004],[w*.96,y-.004],[-w*.96,y-.004]]),12,1,NIV.bord));
 }
 if(!g.cadre&&g.w>0){
  o.chrome.push(applique(S,true,quad([[-w-.008,yb-.002],[w+.008,yb-.002],[w+.008,yb-.01],[-w-.008,yb-.01]]),12,1,NIV.verre));
 }
 if(g.cadre){
  o.chrome.push(applique(S,true,quad([[-w-.01,yt+.012],[w+.01,yt+.012],[w+.01,yt+.002],[-w-.01,yt+.002]]),12,1,NIV.verre));
  o.chrome.push(applique(S,true,quad([[-w*.95-.01,yb-.002],[w*.95+.01,yb-.002],[w*.95+.01,yb-.012],[-w*.95-.01,yb-.012]]),12,1,NIV.verre));
 }
 S.calandreBas=yb;
}

/* bas du bouclier avant : grande entrée d'air centrale (grille sombre à lames) et deux écopes d'angle verticales,
   avec antibrouillard ; c'est cette partie, plus que la calandre, qui donne sa largeur et son assise à une face moderne */
function prise_d_air(S,o,v){
 const p=v.prise,hw=S.hw,y0=S.gc+.13,y1=y0+p.h;
 const w=Math.min(hw*p.w,hw*.66);
 if(S.sh.sourire){
  /* Twingo II : entrée d'air en sourire, coins relevés vers les phares ronds */
  const ws=hw*.78,yc=y0+.05,ep=.075,k=S.sh.sourire;
  const arc=(m,ep2)=>(s2,t)=>{const x=-ws+2*ws*s2,yb=yc+k*Math.pow(x/ws,2);return [x*(1+m),yb-m*.5+t*ep2];};
  o.dark.push(applique(S,true,arc(.0,ep),24,3,NIV.fond));
  o.trim.push(applique(S,true,arc(.0,.012),24,1,NIV.bord));
  o.trim.push(applique(S,true,quad([[-hw*.9,y0-.03],[hw*.9,y0-.03],[hw*.9,y0-.065],[-hw*.9,y0-.065]]),16,1,NIV.bord));
  return;
 }
 o.dark.push(applique(S,true,quad([[-w,y1],[w,y1],[w*.92,y0],[-w*.92,y0]]),14,3,NIV.fond));
 for(const sg of [-1,1]){
  const xi=sg*(w+.05),xo=sg*hw*.95,cy=y0+p.h*.55;
  o.dark.push(applique(S,true,quad([[xi,y1+.03],[xo,y1+.06],[xo,y0+.01],[xi+sg*.03,y0]]),6,4,NIV.fond));
  o.trim.push(applique(S,true,quad([[xi,y1+.038],[xo,y1+.068],[xo,y1+.052],[xi,y1+.022]]),6,1,NIV.bord));
  o.head.push(applique(S,true,disque(lerp(xi,xo,.55),cy,.03),2,12,NIV.bord));
 }
 o.trim.push(applique(S,true,quad([[-hw*.9,y0-.02],[hw*.9,y0-.02],[hw*.9,y0-.055],[-hw*.9,y0-.055]]),16,1,NIV.bord));
 for(let k=1;k<=3;k++){
  const y=lerp(y0,y1,k/4),l=w*lerp(.9,1,k/4)*.8;
  o.trim.push(applique(S,true,quad([[-l,y+.004],[l,y+.004],[l,y-.004],[-l,y-.004]]),14,1,NIV.bord));
 }
}

/* bas de pare-chocs en plastique noir sur toute la largeur : donne au visage deux tons, comme sur les voitures réelles */
function jupe(S,o,front,y0,h){
 const hw=S.hw*.97;
 o.trim.push(applique(S,front,quad([[-hw,y0+h],[hw,y0+h],[hw,y0],[-hw,y0]]),24,2,NIV.fond));
}

/* ── signatures de marque (sans logo) : forme de calandre et dessin des feux de jour ── */
const MARQUES={'BMW':'haricot','Mercedes-Benz':'etoile','Audi':'hexa','Peugeot':'griffe','Renault':'renault','Dacia':'dacia','Volkswagen':'horiz',
 'Škoda':'horiz','Opel':'horiz','Citroën':'chevrons','Nissan':'v','Ford':'ford'};

/* cadre chromé fin autour d'un quadrilatère (4 baguettes) */
function cadre_chrome(S,o,c,e){
 const [a,b,d,f]=[c[0],c[1],c[2],c[3]];
 const seg=(p,q)=>[[p[0],p[1]+e],[q[0],q[1]+e],[q[0],q[1]-e],[p[0],p[1]-e]];
 o.chrome.push(applique(S,true,quad(seg(a,b)),8,1,NIV.verre));
 o.chrome.push(applique(S,true,quad(seg(f,d)),8,1,NIV.verre));
 const vert=(p,q)=>[[p[0]-e,p[1]],[p[0]+e,p[1]],[q[0]+e,q[1]],[q[0]-e,q[1]]];
 o.chrome.push(applique(S,true,quad(vert(a,f)),1,6,NIV.verre));
 o.chrome.push(applique(S,true,quad(vert(b,d)),1,6,NIV.verre));
}

/* double haricot : deux grandes ouvertures contiguës, cadre chromé, quatre barres verticales chacune */
function haricot(S,o,yt){
 const hw=S.hw,yb=yt-.125;
 for(const sg of [-1,1]){
  const c=[[sg*.014,yt],[sg*hw*.21,yt],[sg*hw*.185,yb],[sg*.014,yb]];
  o.dark.push(applique(S,true,quad(c),10,4,NIV.fond));
  cadre_chrome(S,o,c,.006);
  for(let k=1;k<=4;k++){
   const x=lerp(sg*.014,sg*hw*.2,k/5);
   o.trim.push(applique(S,true,quad([[x+.004,yt-.01],[x-.004,yt-.01],[x-.004,yb+.01],[x+.004,yb+.01]]),1,4,NIV.bord));
  }
 }
}

/* grande calandre chromée large et basse, à lames horizontales chromées */
function etoile(S,o,yt){
 const hw=S.hw,w=hw*.5,yb=yt-.115,c=[[-w,yt],[w,yt],[w*.93,yb],[-w*.93,yb]];
 o.dark.push(applique(S,true,quad(c),16,4,NIV.fond));
 cadre_chrome(S,o,c,.008);
 for(let k=1;k<=4;k++){
  const y=lerp(yt,yb,k/5);
  o.chrome.push(applique(S,true,quad([[-w*.95,y+.004],[w*.95,y+.004],[w*.95,y-.004],[-w*.95,y-.004]]),16,1,NIV.bord));
 }
}

/* calandre hexagonale unique, large, cadre chromé et lames verticales */
function hexa(S,o,yt){
 const hw=S.hw,rx=hw*.3,ry=.058,cy=yt-ry-.005;
 o.dark.push(applique(S,true,(s,t)=>[rx*s*Math.cos(t*TAU),cy+ry*s*Math.sin(t*TAU)],2,6,NIV.fond));
 o.chrome.push(applique(S,true,(s,t)=>[rx*(.9+.1*s)*Math.cos(t*TAU),cy+ry*(.9+.1*s)*Math.sin(t*TAU)],1,6,NIV.verre));
 for(let k=-4;k<=4;k++){
  const x=rx*k/5;
  o.trim.push(applique(S,true,quad([[x+.004,cy+ry*.8],[x-.004,cy+ry*.8],[x-.004,cy-ry*.8],[x+.004,cy-ry*.8]]),1,4,NIV.bord));
 }
}

/* griffes : trois traits lumineux obliques sous chaque optique */
function griffes(S,o,c,sg){
 const yb=c[3][1],xi=c[3][0],xo=c[2][0];
 for(let k=0;k<3;k++){
  const x=lerp(xi,xo,.5+k*.15);
  o.head.push(applique(S,true,quad([[x,yb+.004],[x+sg*.014,yb+.004],[x+sg*.02,yb-.075],[x+sg*.006,yb-.075]]),1,4,NIV.saillie));
 }
}

/* C lumineux : feu de jour en forme de C le long du bord intérieur de l'optique */
function c_lumineux(S,o,c,sg){
 const a=c[0],d=c[3],e=c[2],w=.014,x=a[0];
 o.head.push(applique(S,true,quad([[x,a[1]-.004],[x+sg*w,a[1]-.004],[x+sg*w,d[1]+.004],[x,d[1]+.004]]),1,6,NIV.saillie));
 const lx=lerp(a[0],e[0],.45);
 o.head.push(applique(S,true,quad([[x,a[1]-.004],[lx,a[1]-.004],[lx,a[1]-.018],[x,a[1]-.018]]),4,1,NIV.saillie));
 o.head.push(applique(S,true,quad([[x,d[1]+.018],[lx,d[1]+.018],[lx,d[1]+.004],[x,d[1]+.004]]),4,1,NIV.saillie));
 /* Clio V : la branche extérieure du C descend dans le bouclier, sous l'optique */
 if(S.sh.cBas){
  const xo=e[0]-sg*.03;
  o.head.push(applique(S,true,quad([[xo-sg*.016,e[1]-.004],[xo,e[1]-.004],[xo-sg*.01,e[1]-S.sh.cBas],[xo-sg*.026,e[1]-S.sh.cBas]]),1,6,NIV.saillie));
 }
}

/* trait chromé horizontal qui traverse la calandre et les optiques */
function trait_horizontal(S,o,yt,xo){
 const y=yt-.035;
 o.chrome.push(applique(S,true,quad([[-xo,y+.005],[xo,y+.005],[xo,y-.005],[-xo,y-.005]]),30,1,NIV.verre+.01));
}

/* 308 : « crocs » de feux de jour, deux traits verticaux qui tombent de l'optique dans le bouclier */
function crocs(S,o,c,sg){
 const yb=c[3][1],h=S.sh.crocs;
 for(const k of [0,1]){
  const x=lerp(c[3][0],c[2][0],.22+k*.16);
  o.head.push(applique(S,true,quad([[x,yb-.006],[x+sg*.016,yb-.006],[x+sg*.012,yb-h],[x-sg*.004,yb-h]]),1,5,NIV.saillie));
 }
}

/* Golf : jonc noir brillant qui traverse la calandre fine et les deux optiques */
function jonc_noir(S,o,yh,xo){
 const y=yh-.03;
 o.dark.push(applique(S,true,quad([[-xo,y+.011],[xo,y+.011],[xo,y-.011],[-xo,y-.011]]),30,1,NIV.verre+.012));
}

/* support d'emblème en losange, en relief au centre de la calandre (Clio V) : la forme seule, sans logo */
function losange(S,o,y){
 const r=.065,f=(m,rel)=>applique(S,true,(s2,t)=>{
  const a=s2*Math.PI*2,k=1/(Math.abs(Math.cos(a))+Math.abs(Math.sin(a)));
  return [Math.cos(a)*k*(r+m)*t*.82,y+Math.sin(a)*k*(r+m)*t];
 },16,2,rel);
 o.dark.push(f(.012,NIV.verre));
 o.chrome.push(f(0,NIV.saillie+.006));
}

/* trait lumineux ou chromé posé sur la face, de p à q ([x,y]), épaisseur e (m) */
function trait(S,o,liste,front,p,q,e,niv){
 const dx=q[0]-p[0],dy=q[1]-p[1],l=Math.hypot(dx,dy)||1,nx=-dy/l*e/2,ny=dx/l*e/2;
 liste.push(applique(S,front,quad([[p[0]+nx,p[1]+ny],[q[0]+nx,q[1]+ny],[q[0]-nx,q[1]-ny],[p[0]-nx,p[1]-ny]]),Math.max(2,Math.round(l/.03)),1,niv));
}

/* Y couché dans un bloc optique (Dacia) : la tige part du bord intérieur, les deux bras filent vers les coins extérieurs */
function y_lumineux(S,o,liste,front,c,niv){
 const m=[lerp(c[0][0],c[1][0],.45),lerp((c[0][1]+c[3][1])/2,(c[1][1]+c[2][1])/2,.45)];
 trait(S,o,liste,front,[lerp(c[0][0],c[1][0],.1),(c[0][1]+c[3][1])/2],m,.014,niv);
 trait(S,o,liste,front,m,[lerp(c[0][0],c[1][0],.92),lerp(c[1][1],c[2][1],.18)],.014,niv);
 trait(S,o,liste,front,m,[lerp(c[0][0],c[1][0],.92),lerp(c[1][1],c[2][1],.82)],.014,niv);
}

/* faces de marque sans logo : forme de la calandre et signature lumineuse ; renvoie vrai si la marque dessine sa calandre */
function face_de_marque(S,o,v,yh,marque,cotes){
 const hw=S.hw,vv=g=>Object.assign({},v,{calandre:Object.assign({},v.calandre,g)});
 if(marque==='renault'){
  /* calandre basse et horizontale, support de losange en relief au centre, signature en C dans les optiques */
  calandre(S,o,vv({w:.44,h:.055,bas:.07,cadre:false,barres:2,evase:.96}),yh);
  losange(S,o,yh-.04);
  return true;
 }
 if(marque==='dacia'){
  /* barre chromée horizontale qui traverse la calandre jusqu'aux optiques, Y lumineux dans chaque optique */
  calandre(S,o,vv({w:.42,h:.075,bas:.06,cadre:false,barres:0}),yh);
  const xo=Math.abs(cotes[0][0][0]);
  o.chrome.push(applique(S,true,quad([[-xo,yh-.034],[xo,yh-.034],[xo,yh-.05],[-xo,yh-.05]]),30,1,NIV.verre+.01));
  for(const c of cotes) y_lumineux(S,o,o.head,true,c,NIV.saillie);
  return true;
 }
 if(marque==='chevrons'){
  /* deux chevrons chromés qui s'étirent jusqu'aux feux de jour (Citroën) */
  calandre(S,o,vv({w:.40,h:.06,barres:0}),yh);
  const xo=Math.abs(cotes[0][1][0])*.98;
  for(const k of [0,1]){
   const y0=yh-.012-k*.03;
   trait(S,o,o.chrome,true,[-xo,y0],[0,y0+.03],.016,NIV.verre+.012);
   trait(S,o,o.chrome,true,[0,y0+.03],[xo,y0],.016,NIV.verre+.012);
  }
  return true;
 }
 if(marque==='v'){
  /* « V » chromé qui encadre la calandre (Nissan) */
  calandre(S,o,vv({w:.42,h:.12,barres:4,evase:.6}),yh);
  const w=Math.min(hw*.42,hw*v.lampe.xi-.035);
  trait(S,o,o.chrome,true,[-w-.01,yh-.005],[0,yh-.15],.02,NIV.verre+.01);
  trait(S,o,o.chrome,true,[0,yh-.15],[w+.01,yh-.005],.02,NIV.verre+.01);
  return true;
 }
 if(marque==='ford'){
  /* grande calandre trapézoïdale, plus large en bas, cerclée de chrome (Ford) */
  const w=Math.min(hw*.44,hw*v.lampe.xi-.035),yt=yh-.012,yb=yt-.12;
  calandre(S,o,vv({w:.44,h:.12,barres:3,evase:1.18}),yh);
  cadre_chrome(S,o,[[-w,yt],[w,yt],[w*1.18,yb],[-w*1.18,yb]],.006);
  return true;
 }
 return false;
}

function visage(S,o){
 const base=VISAGES[S.sh.visage]||VISAGES.std;
 const v={lampe:Object.assign({},base.lampe,S.sh.lampe),calandre:Object.assign({},base.calandre,S.sh.calandre),
  prise:Object.assign({},base.prise,S.sh.prise),drl:S.sh.drl||base.drl};
 const yh=Math.min(Math.max(S.gc+.46,S.hn-.07),S.hn-.04);
 S.yPhare=yh;
 const cotes=[1,-1].map(sg=>lampe_avant(S,o,v,yh,sg));
 [1,-1].forEach((sg,i)=>feux_de_jour(S,o,v,cotes[i],sg));
 const marque=S.sh.marque||MARQUES[S.car.mk]||'';
 if(marque==='haricot') haricot(S,o,yh-.01);
 else if(marque==='etoile') etoile(S,o,yh-.01);
 else if(marque==='hexa') hexa(S,o,yh-.01);
 else if(!face_de_marque(S,o,v,yh,marque,cotes)) calandre(S,o,v,yh);
 [1,-1].forEach((sg,i)=>{
  if(S.sh.crocs) crocs(S,o,cotes[i],sg);
  else if(marque==='griffe') griffes(S,o,cotes[i],sg);
  else if(marque==='c'||marque==='renault') c_lumineux(S,o,cotes[i],sg);
 });
 if(S.sh.joncNoir) jonc_noir(S,o,yh,S.hw*v.lampe.xo*.97);
 else if(marque==='horiz') trait_horizontal(S,o,yh-.01,S.hw*v.lampe.xo*.92);
 if(S.sh.embleme==='losange'&&marque!=='renault') losange(S,o,yh-.01-v.calandre.h*.5);
 jupe(S,o,true,S.gc+.1,.1);
 prise_d_air(S,o,v);
 const c=cotes[0];
 S.headPos=[(c[0][0]+c[1][0])/2*.8,yh-v.lampe.h*.5,z_bout(S,true,Math.abs(c[0][0]),yh-v.lampe.h*.5)+NIV.verre];
}

/* ═══════════ 11. Arrière : feux, plaque, bouclier, échappement ═══════════ */
function colonnes_de_feu(S,o,sg,n,xi,xo,yt,h,pente,ecart){
 for(let k=0;k<n;k++){
  const a=lerp(xi,xo,k/n+(k?ecart:0)),b=lerp(xi,xo,(k+1)/n-(k<n-1?ecart:0));
  const c=[[sg*a,yt],[sg*b,yt-pente*(k+1)/n],[sg*b,yt-h-pente*(k+1)/n],[sg*a,yt-h]];
  o.tail.push(applique(S,false,quad(c),3,3,NIV.saillie));   /* griffes en relief, au-dessus du fond sombre du bloc */
 }
}

/* fentes sombres en travers du feu : donne l'aspect d'un bloc à segments lumineux */
function fentes_de_feu(S,o,sg,c){
 for(const t of [.25,.5,.75]){
  const x=lerp(c[0][0],c[1][0],t),yt=lerp(c[0][1],c[1][1],t),yb=lerp(c[3][1],c[2][1],t);
  o.dark.push(applique(S,false,quad([[x+.004,yt-.012],[x-.004,yt-.012],[x-.004,yb+.012],[x+.004,yb+.012]]),1,3,NIV.verre));
 }
}

/* le feu arrière se prolonge sur l'aile arrière (vu de côté, on le voit) : `lg` m vers l'avant, en s'effilant */
function feu_sur_aile(S,o,sg,yT,yB,lg,xo){
 const z0=z_bout(S,false,S.hw*xo*.985,(yT+yB)/2)+.004;
 const forme=(m,rel)=>applique_flanc(S,sg,(s,t)=>{
  const z=z0+s*lg,haut=lerp(yT+m,lerp(yT,yB,.35)+m*.5,s*s),bas=lerp(yB-m,lerp(yT,yB,.75)-m*.5,Math.pow(s,1.2));
  return [z,lerp(haut,bas,t)];
 },7,3,rel);
 o.dark.push(forme(.01,NIV.fond));
 o.tail.push(forme(0,NIV.bord));
}

function feux_arriere(S,o){
 const hw=S.hw,q=S.sh.queue;
 const ty=Math.min(S.top(S.zr+.01)-.07,S.hd-.07);
 S.yFeu=ty;
 for(const sg of [-1,1]){
  if(q==='verticale'){
   const c=[[sg*hw*.84,ty+.06],[sg*hw*.97,ty+.06],[sg*hw*.97,ty-.38],[sg*hw*.84,ty-.38]];
   o.dark.push(applique(S,false,quad(elargi(c,.012)),3,4,NIV.fond));
   o.tail.push(applique(S,false,quad(c),4,6,NIV.bord));
  }else if(q==='c'){
   /* feu en C ouvert vers l'intérieur (Clio V) : barre haute, branche extérieure, barre basse */
   const xi=sg*hw*.52,xo=sg*hw*.95,yt=ty+.05,yb=ty-.09,e=.026;
   o.dark.push(applique(S,false,quad(elargi([[xi,yt],[xo,yt],[xo,yb],[xi,yb]],.006)),5,3,NIV.fond));
   o.tail.push(applique(S,false,quad([[xi,yt],[xo,yt],[xo,yt-e],[xi,yt-e]]),6,1,NIV.bord));
   o.tail.push(applique(S,false,quad([[xo-sg*e*1.3,yt],[xo,yt],[xo,yb],[xo-sg*e*1.3,yb]]),1,4,NIV.bord));
   o.tail.push(applique(S,false,quad([[lerp(xi,xo,.3),yb+e],[xo,yb+e],[xo,yb],[lerp(xi,xo,.3),yb]]),5,1,NIV.bord));
  }else if(q==='y'){
   /* feux en Y (Logan III, Jogger) : fond sombre, Y rouge en relief */
   const c=[[sg*hw*.55,ty+.05],[sg*hw*.95,ty+.05],[sg*hw*.95,ty-.09],[sg*hw*.55,ty-.09]];
   o.dark.push(applique(S,false,quad(elargi(c,.008)),5,3,NIV.fond));
   y_lumineux(S,o,o.tail,false,c,NIV.bord);
  }else if(q==='rond'){
   const cx=sg*hw*.72,cy=ty-.02;
   o.dark.push(applique(S,false,disque(cx,cy,.082),2,18,NIV.fond));
   o.tail.push(applique(S,false,disque(cx,cy,.07),3,18,NIV.bord));
   o.amber.push(applique(S,false,disque(cx,cy-.09,.03),2,12,NIV.bord));
  }else if(q==='trois'){
   const c=[[sg*hw*.5,ty+.05],[sg*hw*.92,ty+.05],[sg*hw*.92,ty-.1],[sg*hw*.5,ty-.1]];
   o.dark.push(applique(S,false,quad(elargi(c,.012)),4,3,NIV.fond));
   colonnes_de_feu(S,o,sg,3,hw*.5,hw*.92,ty+.05,.15,0,.06);
  }else if(q==='griffes'){
   const c=[[sg*hw*.48,ty+.04],[sg*hw*.95,ty+.05],[sg*hw*.95,ty-.1],[sg*hw*.48,ty-.08]];
   o.dark.push(applique(S,false,quad(elargi(c,.012)),4,3,NIV.fond));
   colonnes_de_feu(S,o,sg,3,hw*.5,hw*.94,ty+.04,.11,-.015,.07);
  }else{
   const xi=hw*(S.sh.feuXi||.5);   /* feuXi : bord intérieur du feu (Golf : bande horizontale qui file vers la plaque) */
   const haut=q==='enveloppe'?.06:.04,c=[[sg*xi,ty+.04],[sg*hw*.95,ty+haut],[sg*hw*.95,ty-.07],[sg*xi,ty-.07]];
   o.dark.push(applique(S,false,quad(elargi(c,.012)),5,3,NIV.fond));
   o.tail.push(applique(S,false,quad(c),8,3,NIV.bord));
   fentes_de_feu(S,o,sg,c);
  }
  /* retour sur l'aile (sauf feux ronds et feux verticaux d'utilitaire) */
  if(q!=='rond'&&q!=='verticale') feu_sur_aile(S,o,sg,ty+.045,ty-.075,q==='enveloppe'?.2:.15,.95);
  const yr=S.gc+.3;
  o.head.push(applique(S,false,quad([[sg*hw*.55,yr+.03],[sg*hw*.7,yr+.03],[sg*hw*.7,yr],[sg*hw*.55,yr]]),3,2,NIV.bord));
  o.amber.push(applique(S,false,quad([[sg*hw*.85,yr+.04],[sg*hw*.95,yr+.04],[sg*hw*.95,yr+.005],[sg*hw*.85,yr+.005]]),3,2,NIV.bord));
 }
 if(S.car.cat!=='pop'&&S.car.body!=='van'){   /* pas de garniture sur un hayon d'utilitaire : le bas du feu est dans le chambranle */
  o.chrome.push(applique(S,false,quad([[-hw*.46,ty+.012],[hw*.46,ty+.012],[hw*.46,ty-.008],[-hw*.46,ty-.008]]),14,1,NIV.bord));
 }
 S.tailPos=[hw*.68,ty,z_bout(S,false,hw*.68,ty)-.02];
 const base=S.gc+.22;
 jupe(S,o,false,S.gc+.1,.1);
 o.dark.push(applique(S,false,quad([[-hw*.9,base+.03],[hw*.9,base+.03],[hw*.84,base-.06],[-hw*.84,base-.06]]),14,2,NIV.fond));
 o.trim.push(applique(S,false,quad([[-hw*.88,base-.07],[hw*.88,base-.07],[hw*.88,base-.1],[-hw*.88,base-.1]]),14,1,NIV.bord));
}

/* sortie d'échappement : embout chromé visible sous le pare-chocs (sportives et premium) */
function echappement(S,o){
 const {car,hw}=S;
 S.exX=hw*.42;
 const double=car.cat==='sport'||car.cat==='prem';
 const xs=double?[-S.exX,S.exX]:[S.exX];
 for(const x of xs){
  const y=S.yfl(S.zr+.04)-.05;
  o.chrome.push(cyz(.04,.07,14,x,y,S.zr+.005));
  o.dark.push(cyz(.03,.08,12,x,y,S.zr+.006));
 }
}

/* plaques d'immatriculation : emplacement sur la face, avec leur cadre sombre */
function plaques(S,o){
 const {gc}=S;
 const pyF=gc+.33;
 const pyR=(S.top(S.zr+.12)+S.yb(S.zr+.12))/2+.03;
 /* inclinaison : la plaque suit la pente de la tôle à cet endroit (rotation autour de x, en radians) */
 const pente=(front,y)=>Math.atan((z_bout(S,front,.1,y+.05)-z_bout(S,front,.1,y-.05))/.1);
 /* la plaque est plane : on la pose devant le point le plus avancé de la tôle sous son emprise */
 const devant=(front,y)=>{
  let z=front?-9:9;
  for(let x=0;x<=.27;x+=.045) for(const dy of [-.06,0,.06]) z=front?Math.max(z,z_bout(S,true,x,y+dy)):Math.min(z,z_bout(S,false,x,y+dy));
  return z;
 };
 S.plateF={x:0,y:pyF,z:devant(true,pyF)+NIV.fond,rx:pente(true,pyF)};
 S.plateR={x:0,y:pyR,z:devant(false,pyR)-NIV.fond,rx:pente(false,pyR)};
 o.dark.push(applique(S,true,quad([[-.29,pyF+.07],[.29,pyF+.07],[.29,pyF-.07],[-.29,pyF-.07]]),4,2,NIV.fond/2));
 o.dark.push(applique(S,false,quad([[-.29,pyR+.07],[.29,pyR+.07],[.29,pyR-.07],[-.29,pyR-.07]]),4,2,NIV.fond/2));
}

/* ═══════════ 12. Flancs : portes, poignées, rétroviseurs, bas de caisse, ailes ═══════════ */
function reperes_de_portes(S){
 const {car,gc,hb}=S;
 S.sill=gc+.26;
 S.doorTop=hb-.02;
 S.dz0=S.afz-S.archR(S.tF)-.1;
 const bz=S.pilierZ;
 S.dRear=car.doors>3?(bz.length?bz[0]:S.zc-S.L*.34):Math.max(S.zrb+.3,S.dz0-1.15);
 S.coupes=[S.dz0,S.dRear];
 for(const b of bz) S.coupes.push(b);
 if(car.doors>3) S.coupes.push(S.arz+S.archR(S.tR)+.12);
 S.poignees=[];
 if(car.doors<=3||!bz.length) S.poignees.push(S.zc-.78);
 else S.poignees.push(bz[0]+.2,bz[0]-.1);
}

/* point 3D de la tôle du côté sg à (z,y), décalé de `dx` vers l'extérieur */
const surface_flanc=(S,sg,z,y,dx)=>V3(sg*(x_flanc(S,z,y)+(dx||0)),y,z);

function joints_de_portes(S,o){
 for(const z of S.coupes){
  for(const sg of [-1,1]){
   const pts=[];
   for(let k=0;k<=6;k++) pts.push(surface_flanc(S,sg,z,S.sill+(S.doorTop-S.sill)*k/6,.0065));
   o.dark.push(tube(pts,.0028,3,[sg,0,0]));
  }
 }
 for(const sg of [-1,1]){
  const pts=[];
  for(let k=0;k<=10;k++) pts.push(surface_flanc(S,sg,lerp(S.dz0,S.dRear,k/10),S.sill,.0065));
  o.dark.push(tube(pts,.0028,3,[sg,0,0]));
 }
}

function poignees(S,o){
 const y=S.hb-.09,chic=S.car.cat==='prem'||S.car.cat==='sport';
 const liste=S.sh.poigneesAr===false?S.poignees.slice(0,1):S.poignees;
 for(const z of liste){
  for(const sg of [-1,1]){
   const x=x_flanc(S,z,y);
   o.dark.push(ellipsoide(.006,.03,.1,sg*(x+.0005),y,z,0,10));
   (chic?o.chrome:o.trim).push(cyz(.0085,.13,8,sg*(x+.0065),y,z));
  }
 }
 S.handleZ=S.poignees[0];
}

/* rétroviseurs : coque peinte en forme de goutte posée sur l'angle avant de la porte, au pied de la vitre (pas sur le capot),
   miroir sombre côté arrière, répétiteur de clignotant orange sous la coque, pied court vers la porte */
function retroviseurs(S,o){
 const mz=S.zS-.045,my=S.ybw+.075;
 for(const sg of [-1,1]){
  const xb=S.sideX(mz,S.ybw+.02)-.008,xc=xb+.115;
  o.paint.push(ellipsoide(.098,.058,.05,sg*xc,my,mz,0,16));
  o.paint.push(ellipsoide(.06,.035,.035,sg*(xb+.035),S.ybw+.035,mz+.005,0,10));   /* pied, fondu dans la porte */
  o.dark.push(ellipsoide(.086,.047,.012,sg*(xc+.004),my+.002,mz-.04,0,14));
  o.amber.push(ellipsoide(.05,.007,.014,sg*(xc+.03),my-.05,mz+.012,0,8));
 }
}

/* C3 II : « Airbump » sur le bas des portes : panneau souple sombre à bulles carrées */
function airbumps(S,o){
 if(!S.sh.airbump) return;
 const y0=S.sill+.07,y1=S.sill+.22;
 for(const sg of [-1,1]){
  for(const [za,zb] of [[S.dz0-.06,S.dRear+.06],[S.dRear-.06,S.coupes[S.coupes.length-1]+.08]]){
   if(za-zb<.3) continue;
   o.trim.push(applique_flanc(S,sg,(s2,t)=>[lerp(za,zb,s2),lerp(y0,y1,t)],10,3,.006));
   const n=Math.floor((za-zb-.1)/.12);
   for(let k=0;k<n;k++){
    const zc=za-.08-k*.12;
    o.dark.push(applique_flanc(S,sg,(s2,t)=>[zc-s2*.07,lerp(y0+.04,y1-.04,t)],1,1,.014));
   }
  }
 }
}

/* moteur central (A110, Cayman, Huracán) : écope d'air sombre sur le flanc, devant la roue arrière */
function ecopes(S,o){
 if(S.car.body!=='mid') return;
 const z1=S.arz+S.archR(S.tR)+.06,z0=z1+.42,yh=S.hb-.07,yl=S.hb-.27;
 for(const sg of [-1,1]){
  o.dark.push(applique_flanc(S,sg,(s2,t)=>{
   const z=lerp(z0,z1,s2);
   return [z,lerp(lerp(yh-.1,yh,s2),lerp(yl+.08,yl,s2),t)];
  },8,3,.006));
 }
}

function bas_de_caisse(S,o){
 const za=S.dz0+.05,zb=S.dRear-.05,y0=S.gc+.05,y1=S.gc+.115;
 for(const sg of [-1,1]){
  const g=nappe(14,3,(s,t)=>{
   const z=lerp(za,zb,s),y=lerp(y0,y1,t);
   return [sg*(x_flanc(S,z,y)+.004),y,z];
  },[sg,0,0]);
  o.trim.push(g);
 }
 const hautPlastique=S.car.body==='suv'||S.car.body==='van';
 S.jupeHaute=hautPlastique;
}

/* ourlet d'aile autour de chaque passage de roue : peint, ou noir sur les SUV et utilitaires */
function ourlets_de_roue(S,o){
 const noir=S.car.body==='suv'||S.car.body==='van',cible=noir?o.trim:o.paint;
 for(const [z0,t] of S.wheels){
  const R=S.archR(t);
  for(const sg of [-1,1]){
   const pts=[];
   for(let k=0;k<=24;k++){
    const dz=-R+2*R*k/24,y=t.rt+Math.sqrt(Math.max(0,R*R-dz*dz))*.97;
    pts.push(surface_flanc(S,sg,z0+dz,y-.004,.0015));
   }
   cible.push(tube(pts,noir?.014:.008,6,[sg,0,0]));
  }
 }
}

/* baguette de protection le long des portes (citadines et généralistes) */
function baguette_de_porte(S,o){
 const {car}=S;
 if(car.cat==='sport'||car.cat==='prem') return;
 const y=S.sill+.2;
 for(const sg of [-1,1]){
  const pts=[];
  for(let k=0;k<=12;k++) pts.push(surface_flanc(S,sg,lerp(S.dz0-.05,S.dRear+.05,k/12),y,.0035));
  o.trim.push(tube(pts,.011,5,[sg,0,0]));
 }
}

function trappe_carburant(S,o){
 const {hb,hw}=S;
 const z=Math.max(S.zr+.4,S.arz-S.archR(S.tR)-.2),y=hb-.2;
 const x=-x_flanc(S,z,y);
 S.fuelX=x;
 S.fuelZ=z;
 o.dark.push(cyx(.074,.014,20,x+.001,y,z));
 o.paint.push(cyx(.066,.01,20,x-.017,y,z));
 o.trim.push(bxg(.012,.012,.03,x-.034,y,z-.04));
}

function baguettes(S,o){
 const {car}=S;
 if(car.cat==='pop') return;
 for(const sg of [-1,1]){
  const pts=[];
  for(let k=0;k<=16;k++){
   const z=lerp(S.zS+.02,S.zE-.02,k/16);
   pts.push(V3(sg*(x_habitacle(S,S.gz(z),S.ybw-.01)+.011),S.ybw-.01,z));
  }
  o.chrome.push(tube(pts,.004,4,[sg,0,0]));
  /* haut de gamme : le jonc chromé fait tout le tour du haut des vitres (Classe E, Série 5, A8) */
  if(car.cat!=='prem') continue;
  const haut=[];
  for(let k=0;k<=24;k++){
   const z=lerp(S.zS+.03,S.zE-.03,k/24),y=Math.min(S.winTop(z),S.roofY(z)-.03)+.02;
   haut.push(V3(sg*(x_habitacle(S,S.gz(z),y)+.011),y,z));
  }
  o.chrome.push(tube(haut,.0045,4,[sg,0,0]));
 }
}

/* barres de toit des familiales, SUV et utilitaires */
function barres_de_toit(S,o){
 const {car}=S;
 if(car.body!=='wagon'&&car.body!=='suv') return;
 for(const sg of [-1,1]){
  const pts=[];
  for(let k=0;k<=14;k++){
   const z=lerp(S.zRf+.04,S.zRr+.06,k/14),g=S.gz(z),bout=Math.min(k,14-k)<1?0:1;
   pts.push(V3(sg*g.wt*.8,S.toitY(g,g.wt*.8)+.008+.016*bout,z));   /* les deux bouts plongent dans leur pied */
  }
  o.trim.push(tube(pts,.012,6));
 }
}

/* essuie-glaces : bras et balais posés sur le pare-brise ; le balai côté conducteur est amovible */
function essuie_glaces(S,o){
 const wiper=[],bladeD=[];
 const wz=S.zc-.03+(S.zRf+.025-(S.zc-.03))*.1,g=S.gz(wz);
 const th=-Math.atan((S.roofY(wz+.02)-S.roofY(wz-.02))/.04);
 const aw=g.wt*.9,len=aw*.78;
 o.dark.push(bxg(aw*2,.014,.1,0,S.top(S.zc)+.014,S.zc));
 for(const sg of [-1,1]){
  const cx=sg*aw*.5,arr=sg>0?bladeD:wiper,wy=S.toitY(g,Math.abs(cx))+.024;
  arr.push(bxg(len,.012,.022,cx,wy,wz,th,0,0));
  arr.push(bxg(len*.96,.006,.01,cx,wy+.008,wz,th,0,0));
  wiper.push(tube([V3(cx-sg*len*.32,S.top(S.zc+.04)+.012,S.zc+.04),V3(cx,wy+.012,wz)],.008,4));
  S.wiperPos=[aw*.5,wy+.004,wz,th];
 }
 S.wiperTh=th;
 if(S.car.body!=='sedan'&&S.car.body!=='coupe'&&S.car.body!=='mid'&&S.car.body!=='rear'){
  const rz=S.zRr-.025+(S.zrb+.03-(S.zRr-.025))*.35,gr=S.gz(rz);
  const ry=S.toitY(gr,0)+.024,rt=-Math.atan((S.roofY(rz+.02)-S.roofY(rz-.02))/.04);
  wiper.push(bxg(.36,.012,.02,0,ry,rz,rt,0,0));
  wiper.push(tube([V3(0,ry,rz-.03),V3(.1,ry,rz)],.007,4));
 }
 o.wiper=wiper;
 o.bladeD=bladeD;
}

/* ═══════════ 9. Assemblage ═══════════ */
/* [chargement] même construction en tranches (générateur, renvoie le même résultat que build) : la première carrosserie de la partie
   coûte ≈ 45 ms d'un seul tenant (compilation à la volée) ; découpée pièce par pièce, chaque tranche ne coûte que quelques ms */
function* buildSteps(car,base){
 const S=mise_en_place(car,base);
 const o={paint:[],dark:[],trim:[],chrome:[],glass:[],head:[],tail:[],amber:[],wiper:[],bladeD:[]};
 zone_vitree(S);
 yield;
 o.paint.push(coque(S));
 yield;
 o.paint.push(habitacle(S));
 yield;
 vitres(S,o);
 yield;
 const c=capot(S);
 yield;
 reperes_de_portes(S);
 yield;
 visage(S,o);
 yield;
 feux_arriere(S,o);
 yield;
 echappement(S,o);
 yield;
 plaques(S,o);
 yield;
 joints_de_portes(S,o);
 yield;
 poignees(S,o);
 yield;
 retroviseurs(S,o);
 yield;
 bas_de_caisse(S,o);
 yield;
 airbumps(S,o);
 yield;
 ecopes(S,o);
 yield;
 baguette_de_porte(S,o);
 yield;
 ourlets_de_roue(S,o);
 yield;
 trappe_carburant(S,o);
 yield;
 baguettes(S,o);
 yield;
 barres_de_toit(S,o);
 yield;
 essuie_glaces(S,o);
 yield;
 return Object.assign(o,{S,hoodTop:c.hoodTop,hoodUnder:c.hoodUnder});
}
function build(car,base){const it=buildSteps(car,base);let r;do{r=it.next();}while(!r.done);return r.value;}

return {tools:outils,forme,build,buildSteps,lissage,profondeur,DEFAUT,FAMILLES,MODELES,SILHOUETTES,
 _i:{mise_en_place,coque,habitacle,capot,x_flanc,demi_section}};
})();
