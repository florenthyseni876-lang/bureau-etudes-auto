'use strict';
/* ───────────── Mode « Mécanicien » — MENU D'ACTIONS de l'atelier (clic sur une pièce) ─────────────

   En mode atelier (js/46z), un clic sur une pièce ouvre ici un petit menu : toutes les actions que la pièce propose maintenant (dévisser,
   déposer, poser la neuve, placer l'entonnoir, inspecter…). Choisir une ligne lance le geste TOUT SEUL (js/46 : `MWG.autoAct`) :
   le bon outil et la bonne douille sont pris automatiquement, une jauge de progression se remplit sur la pièce, la vis tourne et
   sort pendant le geste. Une action refusée reste dans le menu, grisée, avec la raison (« Levez le pont », « Placez d'abord le bac »…).

   SÉRIES : quand d'autres pièces de la même famille proposent la même action (les quatre vis d'une batterie, les cinq écrous d'une
   roue, les quatre bougies…), le menu ajoute « … — tous (N) » : le jeu enchaîne le même geste sur chacune, l'une après l'autre, avec
   la même animation. Échap interrompt une série. La famille d'une cible est son identifiant sans le numéro final
   (« nut:FL:3 » → « nut:FL: »).

   ═══ API `MWM` ═══
   MWM.ouvrir(cible, x, y)   ouvre le menu de la cible, à la position écran (pixels de la page)
   MWM.fermer(arreter)       ferme le menu (arreter = coupe aussi une série en cours)
   MWM.ouvert()              vrai si le menu est affiché ; MWM.enCours() : vrai si une série ou un geste automatique est en cours
   MWM.arreter()             interrompt la série en cours
   MWM.entrees(cible)        lignes du menu pour une cible : [{lab, possible, why, outil, conseille, serie}] (pour les tests)
   MWM.lancer(cible, cle, enSerie)  lance l'action de clé `cle` de la cible, comme un clic sur sa ligne (pour les tests)
   MWM.tick(dt)              appelé à chaque image par js/46z : anime la vis pendant le geste */
const MWM=(()=>{
const T=THREE,PI=Math.PI;
const MAX_SERIE=60;                  /* garde-fou : une série ne dépasse jamais ce nombre de gestes */
const SONS_VISSAGE=['ratchet','impact','screw'];   /* gestes pendant lesquels la vis tourne */
const COURSE_VIS=.014;               /* mètres : de combien la vis sort pendant le geste */
const TOURS_VIS=5;                   /* tours de la vis pendant le geste */
let menu=null;                       /* élément du menu ouvert */
let serie=null;                      /* série en cours : {fam, lab, n} */
let anim=null;                       /* vis en train de tourner : {t, o, pos, quat, axe} */
const api={};
const racine=()=>document.getElementById('mwRoot');
const nomDe=t=>typeof t.name==='function'?t.name():t.name;
const objetDe=t=>typeof t.o==='function'?t.o():t.o;

/* ═══════════ Les lignes du menu ═══════════ */
const famille=id=>id.replace(/\d+$/,'');
/* l'action de même libellé, possible maintenant, sur une autre cible de la même famille (ou null) */
function memeAction(cible,lab){
 if(cible.vis&&!cible.vis()) return null;
 return MWG.actsOf(cible).find(x=>x.lab===lab&&!x.why&&!x.insp)||null;}
function semblables(t,a){
 const fam=famille(t.id);
 if(fam===t.id) return [];                               /* pas de numéro : pas de famille */
 return MWG.rig().tg.filter(q=>q!==t&&famille(q.id)===fam&&memeAction(q,a.lab));}
function ligne(t,a,conseil){
 return {t,a,lab:a.lab,possible:!a.why,why:a.why||'',serie:0,
  outil:a.tool&&a.tool!=='main'?MWG.toolName(a.tool,a.sock):'',
  conseille:!!conseil&&conseil.t===t&&conseil.a.key===a.key};}
/* les actions d'abord, les inspections ensuite ; l'étape conseillée par l'aide en tête ; « tous » juste après chaque action en série */
function entreesDe(t){
 const conseil=MWG.hint(),acts=MWG.actsOf(t),liste=[];
 for(const a of acts.filter(x=>!x.insp).concat(acts.filter(x=>x.insp))){
  const l=ligne(t,a,conseil);
  liste.push(l);
  const n=l.possible&&!a.insp?semblables(t,a).length:0;
  if(n>0) liste.push(Object.assign({},l,{lab:`${a.lab} — tous (${n+1})`,serie:n+1,conseille:false}));}
 return liste.sort((x,y)=>(y.conseille?1:0)-(x.conseille?1:0));}
api.entrees=t=>entreesDe(t).map(l=>({lab:l.lab,key:l.a.key,possible:l.possible,why:l.why,outil:l.outil,conseille:l.conseille,serie:l.serie}));

/* ═══════════ Ouverture et fermeture ═══════════ */
function htmlLigne(l,i){
 const classes='mgm-l'+(l.possible?'':' off')+(l.conseille?' reco':'')+(l.a.insp?' insp':'');
 const outil=l.outil?`<small>${esc(l.outil)}</small>`:'';
 const raison=!l.possible?`<small class="w">${esc(l.why)}</small>`:'';
 return `<button type="button" class="${classes}" data-i="${i}">${esc(l.lab)}${outil}${raison}</button>`;}
function placer(el,x,y){
 const r=racine().getBoundingClientRect(),w=el.offsetWidth,h=el.offsetHeight;
 el.style.left=Math.max(4,Math.min(r.width-w-4,x-r.left+10))+'px';
 el.style.top=Math.max(4,Math.min(r.height-h-4,y-r.top+10))+'px';}
api.ouvrir=(t,x,y)=>{
 api.fermer();
 const lignes=entreesDe(t);
 const el=document.createElement('div');
 el.className='mgm';
 el.innerHTML=`<h4>${esc(nomDe(t))}</h4>`+(lignes.length?lignes.map(htmlLigne).join(''):'<p>Rien à faire ici.</p>');
 el.addEventListener('click',e=>{
  const b=e.target.closest('[data-i]');
  if(!b) return;
  const l=lignes[+b.dataset.i];
  if(l.possible) lancer(l);
  else MW.toast(l.why,'warn');});
 racine().appendChild(el);
 placer(el,x,y);
 menu=el;};
api.fermer=arreter=>{
 if(menu){menu.remove();menu=null;}
 if(arreter) api.arreter();};
api.ouvert=()=>!!menu;
api.enCours=()=>!!serie||!!MWG.holdInfo();
api.arreter=()=>{serie=null;};

/* ═══════════ Lancer un geste, ou une série de gestes ═══════════ */
function lancer(l){
 api.fermer();
 serie=l.serie?{fam:famille(l.t.id),lab:l.a.lab,n:0}:null;
 const ok=MWG.autoAct(l.t,l.a,apresGeste);
 if(!ok) serie=null;                                 /* refus : le message est déjà affiché par js/46 */
 return ok;}
api.lancer=(t,cle,enSerie)=>{
 const a=MWG.actsOf(t).find(x=>x.key===cle);
 if(!a) return false;
 return lancer(Object.assign(ligne(t,a,null),{serie:enSerie?2:0}));};
/* après chaque geste d'une série : on enchaîne sur la pièce suivante de la famille qui propose la même action */
function apresGeste(){
 if(!serie) return;
 if(++serie.n>MAX_SERIE){serie=null;return;}
 const suivant=prochaine();
 if(!suivant||!MWG.autoAct(suivant.t,suivant.a,apresGeste)) serie=null;}
function prochaine(){
 for(const q of MWG.rig().tg){
  if(famille(q.id)!==serie.fam) continue;
  const a=memeAction(q,serie.lab);
  if(a) return {t:q,a};}
 return null;}

/* ═══════════ Animation : la vis tourne et sort pendant le geste ═══════════ */
const AXE_Y=new T.Vector3(0,1,0),tourQ=new T.Quaternion();
/* seules les petites pièces (vis, écrous, bougies) tournent, et seulement pour un geste de vissage */
const animable=(t,a)=>(t.r||0)<=.05&&SONS_VISSAGE.includes(a.snd)&&!!objetDe(t);
function demarrerAnim(t){
 const o=objetDe(t);
 anim={t,o,pos:o.position.clone(),quat:o.quaternion.clone(),axe:AXE_Y.clone().applyQuaternion(o.quaternion)};}
function finirAnim(){
 if(!anim) return;
 anim.o.position.copy(anim.pos);
 anim.o.quaternion.copy(anim.quat);
 anim=null;}
function animer(info){
 if(!anim||anim.t!==info.t){finirAnim();demarrerAnim(info.t);}
 const p=Math.max(0,Math.min(1,info.p));
 anim.o.position.copy(anim.pos).addScaledVector(anim.axe,p*COURSE_VIS);
 anim.o.quaternion.copy(anim.quat).multiply(tourQ.setFromAxisAngle(AXE_Y,p*TOURS_VIS*2*PI));}
api.tick=dt=>{
 const info=MWG.holdInfo();
 if(info&&animable(info.t,info.a)) animer(info);
 else finirAnim();};
return api;
})();
