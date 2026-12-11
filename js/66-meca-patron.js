'use strict';
/* ─── Mode « Mécanicien » — RÉGLAGES DU PATRON d'un garage à soi : stock, prix, travaux acceptés ───
   Pour un garage dont on est patron ou à son compte (Garage du Coin repris, garages achetés js/52 ; compte du garage js/57) :
   1. STOCK : agrandissements de la réserve (étagères, mezzanine, réserve), payés sur le compte du garage, visibles en 3D
      (rayonnages contre le mur du fond) ; réapprovisionnement automatique réglable (pièces suivies, minimum, quantité visée,
      plafond de budget par commande) : chaque soir à 19 h, ce qui manque est commandé pour le lendemain 9 h (js/59).
   2. PRIX : taux horaire de main-d'œuvre (70 % à 150 % du taux du quartier) et marge sur les pièces (+10 % à +80 %).
      Un indice de prix (1 = prix normaux) règle l'affluence (plus cher : moins de clients ; moins cher : plus, mais plafonné)
      et l'exigence des clients (plus cher : note plus sévère ; moins cher : aucun bonus, pour éviter tout abus).
   3. TRAVAUX ACCEPTÉS : cases par famille de travaux (vidanges et révisions, petits travaux, pneus et suspension, freinage,
      moteur, embrayage, électricité, pannes à diagnostiquer) et préréglages. Les clients du joueur (js/41) comme ceux de
      l'équipe (js/60) ne demandent que ces travaux. Un garage spécialisé reçoit moins de clients, mais pas en proportion :
      sa réputation de spécialiste lui en ramène (affluence × racine de la part des demandes acceptées).
   Hors d'un garage à soi, rien ne change (prix du quartier, tous travaux, affluence normale).

   ═══ API `MWPAT` (aussi `window.__mwpat`) ═══
   MWPAT.G(zid)                  réglages du garage {niv, auto:{on, ids:{id:[min, cible]}, budget}, taux, marge, acc:{famille:bool}}
   MWPAT.mine(zid)               vrai si c'est un garage à soi (patron ou à son compte)
   MWPAT.capPlus(zid)            places de réserve en plus (agrandissements) ; MWPAT.NIVEAUX : [{nom, places, prix}]
   MWPAT.agrandir(zid)           achète l'agrandissement suivant (compte du garage) → {ok, why}
   MWPAT.reappro(zid, force)     commande automatique du soir (force : même hors de 19 h) → {n, cout, ids} ou null
   MWPAT.taux(zid) / MWPAT.marge(zid)   taux horaire facturé, coefficient de prix des pièces (1,3 = +30 %)
   MWPAT.tauxBase(zid)           taux du quartier ; MWPAT.indice(zid) indice de prix (1 = normal)
   MWPAT.flux(zid)               facteur d'affluence (prix × spécialisation), 1 hors d'un garage à soi
   MWPAT.exigence(zid)           étoiles retirées à la note quand les prix sont élevés (0 sinon)
   MWPAT.famille(tpl) / MWPAT.FAMILLES / MWPAT.PRESETS   familles de travaux ; MWPAT.accepte(zid, famille)
   MWPAT.preset(zid, cle)        applique un préréglage ; MWPAT.part(zid) part des demandes acceptées (0 à 1)
   MWPAT.panel(zid, onglet)      panneau « Réglages du garage » ('stock' | 'prix' | 'travaux')
   Données sauvegardées : MW.S.pat = {g:{zid:{niv, auto, taux, marge, acc}}}. À deux, seul l'hôte règle son garage : les clients
   (travaux, prix) naissent dans sa partie ; l'invité n'a pas accès à ce panneau. */
const MWPAT=(()=>{
const api={};
/* agrandissements de la réserve : places en plus (cumulées) et prix de chaque étape */
const NIVEAUX=[{nom:'Réserve d\'origine',places:0,prix:0},{nom:'Étagères supplémentaires',places:40,prix:900},
 {nom:'Mezzanine de stockage',places:100,prix:2400},{nom:'Réserve agrandie',places:180,prix:5200}];
const TAUX_MIN=.7,TAUX_MAX=1.5;    /* taux horaire : de 70 % à 150 % du taux du quartier */
const MARGE_MIN=1.1,MARGE_MAX=1.8; /* coefficient sur le prix d'achat des pièces */
const MARGE0=1.3;                  /* marge habituelle (+30 %, js/41) */
const FLUX_MIN=.45,FLUX_MAX=1.5;   /* bornes de l'affluence due aux prix */
const BUDGET0=400;                 /* plafond d'une commande automatique (€) */
api.NIVEAUX=NIVEAUX;
/* familles de travaux : modèles de travaux de js/41 (identifiants) ; les autres sont rangés selon la compétence de leur pièce */
const FAMILLES={
 vidange:{nom:'Vidanges et révisions',tpl:['vidange','revision','rev_c','filtres']},
 petits:{nom:'Petits travaux (essuie-glaces, ampoules, batterie)',tpl:['essuie','ampoule','batterie']},
 pneus:{nom:'Pneus et suspension',tpl:['pneus','amort']},
 freins:{nom:'Freinage',tpl:['plaq_av','plaq_ar','frein_av','liquide']},
 moteur:{nom:'Moteur (bougies, courroies, distribution)',tpl:['bougies','cr_acc','distri','sonde']},
 embrayage:{nom:'Embrayage et transmission',tpl:['embr']},
 electricite:{nom:'Électricité (alternateur, démarreur)',tpl:['alt','dem']},
 pannes:{nom:'Pannes à diagnostiquer (symptômes)',tpl:[]}};
const PAR_COMP={entretien:'vidange',freinage:'freins',liaison:'pneus',moteur:'moteur',transmission:'embrayage',electricite:'electricite'};
api.FAMILLES=FAMILLES;
const PRESETS={
 tout:{nom:'Tout accepter',f:Object.keys(FAMILLES)},
 rapide:{nom:'Entretien rapide seulement',f:['vidange','petits','pneus']},
 vidanges:{nom:'Vidanges seulement',f:['vidange']},
 meca:{nom:'Mécanique générale (sans diagnostic de pannes)',f:['vidange','petits','pneus','freins','moteur','embrayage','electricite']}};
api.PRESETS=PRESETS;

const esc=s=>String(s==null?'':s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const fmt=x=>MW.fmt(Math.round(x));
const r2=x=>Math.round(x*100)/100;
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
const pct=x=>Math.round(x*100)+' %';
const btn=(a,l,cls,dis)=>`<button type="button" class="btn sm${cls?' '+cls:''}" data-mw="${a}"${dis?' disabled':''}>${l}</button>`;
const isGuest=()=>!!(MW.net&&MW.net.live&&MW.net.guest);
const nomLieu=zid=>{try{return MW.zone(zid).nom;}catch(e){return zid;}};

/* ═══════════ État ═══════════ */
function S(){const s=MW.S;if(!s.pat||typeof s.pat!=='object') s.pat={g:{}};if(!s.pat.g) s.pat.g={};return s.pat;}
const DEF_AUTO=()=>({on:false,ids:{},budget:BUDGET0});
api.G=zid=>{
 const e=S();let g=e.g[zid];
 if(!g) g=e.g[zid]={niv:0,auto:DEF_AUTO(),taux:null,marge:MARGE0,acc:{}};
 if(!g.auto) g.auto=DEF_AUTO();
 if(!g.auto.ids) g.auto.ids={};
 if(!g.acc) g.acc={};
 return g;};
/* garage à soi : patron du Garage du Coin, garage acheté, atelier de tuning racheté (mêmes règles que js/60) */
api.mine=zid=>{try{return typeof MWEMP!=='undefined'?MWEMP.canManage(zid):false;}catch(e){return false;}};
const lu=zid=>api.mine(zid)?api.G(zid):null; /* réglages s'ils s'appliquent, sinon null (valeurs du quartier) */

/* ═══════════ Stock ═══════════ */
api.capPlus=zid=>{const g=S().g[zid];return g&&api.mine(zid)?NIVEAUX[Math.min(g.niv||0,NIVEAUX.length-1)].places:0;};
api.agrandir=zid=>{
 if(!api.mine(zid)) return {ok:false,why:"Ce garage n'est pas à vous."};
 if(isGuest()) return {ok:false,why:'Seul votre ami (l\'hôte de la partie) peut agrandir la réserve.'};
 const g=api.G(zid),n=NIVEAUX[g.niv+1];
 if(!n) return {ok:false,why:'La réserve est déjà au plus grand.'};
 const c=typeof MWS!=='undefined'?MWS.get(zid):null;
 if(c&&c.compte<n.prix) return {ok:false,why:`Le compte du garage ne contient que ${fmt(c.compte)} (il faut ${fmt(n.prix)}).`};
 if(c) MWS.charge(zid,n.prix,'Agrandissement de la réserve : '+n.nom.toLowerCase());
 else{if(MW.S.money<n.prix) return {ok:false,why:`Il vous faut ${fmt(n.prix)}.`};MW.money(-n.prix,'Agrandissement de la réserve');}
 g.niv++;decor(zid);
 return {ok:true};};
/* pièces « courantes » (réapprovisionnées chez un employeur) : préréglage du réapprovisionnement automatique */
const courantes=()=>MWJ.PARTS_LIST.filter(p=>MWST.common(p.id)).map(p=>p.id);
api.suivreCourantes=(zid,min,cible)=>{const g=api.G(zid);for(const id of courantes()) g.auto.ids[id]=[min,cible];g.auto.on=true;};
/* commande du soir : pour chaque pièce suivie sous son minimum, de quoi revenir à la quantité visée, dans la limite du budget,
   de la place libre et du solde du compte du garage */
api.reappro=(zid,force)=>{
 if(isGuest()||!api.mine(zid)) return null;
 const g=api.G(zid);if(!g.auto.on&&!force) return null;
 const need={};let cout=0,n=0;const budget=Math.max(0,+g.auto.budget||0);
 let place=MWST.free(zid)-MWST.pending(zid).reduce((a,c)=>a+Object.values(c.items).reduce((s,x)=>s+x,0),0);
 for(const id of Object.keys(g.auto.ids)){
  const [mn,ci]=g.auto.ids[id];if(!MWJ.PARTS[id]) continue;
  const q=MWST.qty(zid,id)+MWST.pendQty(zid,id);if(q>=mn) continue;
  let k=Math.min(Math.max(0,ci-q),place);
  const pu=MWST.wprice(id);
  while(k>0&&cout+pu*k>budget) k--;
  if(k<=0) continue;
  need[id]=k;cout+=pu*k;n+=k;place-=k;}
 if(!n) return {n:0,cout:0,ids:[]};
 const r=MWST.order(zid,need,'next',{payer:'biz'});
 if(!r.ok){MW.toast(`${nomLieu(zid)} : réapprovisionnement automatique impossible (${r.why})`,'warn');return {n:0,cout:0,ids:[],why:r.why};}
 const pl=n>1?'s':'';
 MW.toast(`${nomLieu(zid)} : réapprovisionnement automatique, ${n} pièce${pl} commandée${pl} (${fmt(r.ord.cout)}), livraison demain 9 h.`,'info');
 return {n,cout:r.ord.cout,ids:Object.keys(need)};};
MW.on('hour',h=>{
 if(h!==19||!MW.S||isGuest()) return;
 try{for(const zid of Object.keys(S().g)) if(api.G(zid).auto.on) api.reappro(zid);}catch(e){console.error(e);}});

/* ═══════════ Prix ═══════════ */
api.tauxBase=zid=>{try{return MWJ.noirData.TAUX[zid]||55;}catch(e){return 55;}};
api.taux=zid=>{const g=lu(zid),b=api.tauxBase(zid);return g&&g.taux?clamp(Math.round(g.taux),Math.round(b*TAUX_MIN),Math.round(b*TAUX_MAX)):b;};
api.marge=zid=>{const g=lu(zid);return g?clamp(+g.marge||MARGE0,MARGE_MIN,MARGE_MAX):MARGE0;};
/* indice de prix vu par le client : main-d'œuvre (60 %) et pièces (40 %) ; 1 = prix habituels */
api.indice=zid=>r2(.6*api.taux(zid)/api.tauxBase(zid)+.4*api.marge(zid)/MARGE0);
const fluxPrix=zid=>clamp(Math.pow(api.indice(zid),-2),FLUX_MIN,FLUX_MAX);
/* plus cher que d'habitude : le client juge plus sévèrement (2,5 étoiles de moins pour des prix doublés) ; jamais de bonus */
api.exigence=zid=>lu(zid)?r2(Math.max(0,api.indice(zid)-1)*2.5):0;
api.setPrix=(zid,taux,marge)=>{
 if(isGuest()||!api.mine(zid)) return false;
 const g=api.G(zid),b=api.tauxBase(zid);
 const nb=(x,d)=>isFinite(+x)?+x:d; /* une saisie vide garde la valeur habituelle ; 0 donne la borne basse */
 if(taux!=null) g.taux=clamp(Math.round(nb(taux,b)),Math.round(b*TAUX_MIN),Math.round(b*TAUX_MAX));
 if(marge!=null) g.marge=clamp(r2(nb(marge,MARGE0)),MARGE_MIN,MARGE_MAX);
 return true;};

/* ═══════════ Travaux acceptés ═══════════ */
api.famille=tpl=>{
 const id=Array.isArray(tpl)?tpl[0]:tpl;
 for(const k in FAMILLES) if(FAMILLES[k].tpl.includes(id)) return k;
 const t=MWJ.TPL.find(x=>x[0]===id),p=t&&MWJ.PARTS[t[2][0]];
 return (p&&PAR_COMP[p.comp])||'moteur';};
api.accepte=(zid,fam)=>{const g=lu(zid);return !g||g.acc[fam]!==false;};
api.preset=(zid,cle)=>{
 const P=PRESETS[cle];if(!P||isGuest()||!api.mine(zid)) return false;
 const g=api.G(zid);for(const k in FAMILLES) g.acc[k]=P.f.includes(k);return true;};
api.basculer=(zid,fam)=>{
 if(isGuest()||!api.mine(zid)||!FAMILLES[fam]) return false;
 const g=api.G(zid);g.acc[fam]=g.acc[fam]===false;
 if(!Object.keys(FAMILLES).some(k=>g.acc[k]!==false)) g.acc[fam]=true; /* au moins une famille */
 return true;};
/* part des demandes acceptées : les modèles de travaux (pondérés comme dans js/41) et les pannes (30 % des demandes) */
api.part=zid=>{
 if(!lu(zid)) return 1;
 let tot=0,ok=0;for(const t of MWJ.TPL){tot+=t[3];if(api.accepte(zid,api.famille(t))) ok+=t[3];}
 const travaux=tot?ok/tot:1;
 return r2(.7*travaux+.3*(api.accepte(zid,'pannes')?1:0));};
/* affluence : prix × spécialisation (racine de la part acceptée : un spécialiste attire au-delà de sa part) */
api.flux=zid=>lu(zid)?r2(fluxPrix(zid)*Math.sqrt(Math.max(.05,api.part(zid)))):1;

/* ═══════════ Rayonnages en 3D (agrandissements) ═══════════ */
const RAY={};
function decor(zid){
 try{
  if(!MW.scene||!MW.THREE) return;
  const z=MW.zone(zid);if(!z||!z.loc||!z._d) return;
  const g=S().g[zid],n=g&&api.mine(zid)?g.niv:0;
  if(RAY[zid]){MW.scene.remove(RAY[zid]);RAY[zid]=null;}
  if(!n) return;
  const T=MW.THREE,grp=new T.Group(),mat=new T.MeshLambertMaterial({color:0x3d6fa8}),boite=new T.MeshLambertMaterial({color:0xc98a3a});
  const hx=z._d.w/2,dp=z._d.d,nb=[0,1,2,4][Math.min(n,3)];
  for(let i=0;i<nb;i++){
   const p=z.loc(hx-6.4-i*2.3,dp-.55),r=new T.Group();
   const cadre=new T.Mesh(new T.BoxGeometry(2,2.2,.5),mat);cadre.position.y=1.1;r.add(cadre);
   for(let k=0;k<3;k++){const b=new T.Mesh(new T.BoxGeometry(1.6,.35,.4),boite);b.position.set(0,.45+k*.7,.06);r.add(b);}
   r.position.set(p.x,0,p.z);r.rotation.y=z.ry||0;grp.add(r);}
  MW.scene.add(grp);RAY[zid]=grp;
 }catch(e){console.error(e);}}
MW.on('start',()=>{try{for(const zid of Object.keys(S().g)) decor(zid);}catch(e){console.error(e);}});

/* ═══════════ Panneau « Réglages du garage » ═══════════ */
let vue=null; /* {zid, onglet, retour} */
api.panel=(zid,onglet,retour)=>{vue={zid,onglet:onglet||'stock',retour:retour||(vue&&vue.zid===zid?vue.retour:null)};rendu();};
const onglets=()=>`<div class="mw-btns gst-tabs">${[['stock','Stock'],['prix','Prix'],['travaux','Travaux acceptés']]
 .map(([k,l])=>btn('tab:'+k,l,vue.onglet===k?'':'ghost')).join('')}</div>`;
const row=(a,b)=>`<div class="mw-row"><span>${a}</span><b>${b}</b></div>`;
function rendu(){
 if(!vue) return;
 const zid=vue.zid,ro=isGuest();
 let h=onglets();
 if(ro) h+='<p class="hint">Partie à deux : seul l\'hôte de la partie règle le garage.</p>';
 if(vue.onglet==='stock') h+=stockHTML(zid,ro);
 else if(vue.onglet==='prix') h+=prixHTML(zid,ro);
 else h+=travauxHTML(zid,ro);
 h+=`<div class="mw-btns">${vue.retour?btn('retour','Retour au menu','ghost'):''}${btn('close','Fermer','ghost')}</div>`;
 MW.panel('Réglages du garage · '+nomLieu(zid),h,{wide:true,onClose:()=>{vue=null;},onClick:clic});
 const pn=document.querySelector('.mw-pn');if(pn) pn.classList.add('gst');
 const pb=document.getElementById('mwPb');
 if(pb) pb.querySelectorAll('input[data-pat]').forEach(el=>el.addEventListener('change',()=>saisie(el)));}
function saisie(el){
 const zid=vue.zid,g=api.G(zid),k=el.dataset.pat,v=+el.value;
 if(k==='taux') api.setPrix(zid,v,null);
 else if(k==='marge') api.setPrix(zid,null,1+v/100);
 else if(k==='budget') g.auto.budget=clamp(Math.round(v||0),0,20000);
 else if(k.startsWith('min:')||k.startsWith('ci:')){const id=k.split(':')[1],q=g.auto.ids[id]||[1,2];
  if(k.startsWith('min:')) q[0]=clamp(Math.round(v||0),0,20);else q[1]=clamp(Math.round(v||0),0,40);
  if(q[1]<q[0]) q[1]=q[0];g.auto.ids[id]=q;}
 rendu();}
function clic(a){
 const zid=vue.zid,[k,v]=a.split(':');
 if(k==='tab') vue.onglet=v;
 else if(k==='retour'){const f=vue.retour;vue=null;f();return;}
 else if(k==='agr'){const r=api.agrandir(zid);MW.toast(r.ok?'Réserve agrandie : '+NIVEAUX[api.G(zid).niv].nom.toLowerCase()+'.':r.why,r.ok?'good':'warn');}
 else if(k==='auto'){const g=api.G(zid);g.auto.on=!g.auto.on;if(g.auto.on&&!Object.keys(g.auto.ids).length) api.suivreCourantes(zid,1,3);}
 else if(k==='courantes') api.suivreCourantes(zid,1,3);
 else if(k==='oublier'){const g=api.G(zid);delete g.auto.ids[v];}
 else if(k==='suivre'){const g=api.G(zid);if(!g.auto.ids[v]) g.auto.ids[v]=[1,2];}
 else if(k==='maintenant'){
  const r=api.reappro(zid,true);
  if(r&&!r.n&&!r.why) MW.toast('Rien à commander : les pièces suivies sont au-dessus de leur minimum.','info');}
 else if(k==='normal') api.setPrix(zid,api.tauxBase(zid),MARGE0);
 else if(k==='preset') api.preset(zid,v);
 else if(k==='fam') api.basculer(zid,v);
 else if(k==='site'){vue=null;MWST.site(zid);return;}
 rendu();}

/* — onglet Stock — */
function usage(zid){ /* pièces les plus posées, d'après le registre des voitures rendues (js/65) */
 const n={};
 try{const d=MWGEST.data(zid);if(d) for(const x of d.reg) for(const id of x.travaux||[]) n[id]=(n[id]||0)+1;}catch(e){}
 return n;}
const enCommande=zid=>MWST.pending(zid).reduce((a,c)=>a+Object.values(c.items).reduce((s,x)=>s+x,0),0);
const v=x=>String(x).replace('.',','); /* nombre à la française */
function stockHTML(zid,ro){
 const g=api.G(zid),cap=MWST.cap(zid),tot=MWST.total(zid),nx=NIVEAUX[g.niv+1],u=usage(zid);
 let valeur=0;const rupt=[];
 for(const p of MWJ.PARTS_LIST){const q=MWST.qty(zid,p.id);valeur+=q*MWST.wprice(p.id);if(!q&&(u[p.id]||g.auto.ids[p.id])) rupt.push(p);}
 let h='<div class="gst-kpi">'+kpi('Pièces en réserve',`${tot} / ${cap}`,pct(cap?tot/cap:0)+' de la place')+kpi('Valeur du stock',fmt(valeur),'prix d\'achat')
  +kpi('Ruptures',String(rupt.length),'pièces utiles à 0',rupt.length?'bad':'ok')+kpi('En commande',String(enCommande(zid)),'pièces')+'</div>';
 h+='<div class="mw-card"><b>Agrandir la réserve</b>'+row('Actuellement',esc(NIVEAUX[g.niv].nom)+` (+${NIVEAUX[g.niv].places} places)`);
 if(nx) h+=row('Étape suivante',`${esc(nx.nom)} : +${nx.places} places au total, ${fmt(nx.prix)}`)
  +`<div class="mw-btns">${btn('agr','Agrandir ('+fmt(nx.prix)+', compte du garage)','',ro)}</div>`;
 else h+='<small>La réserve est au plus grand.</small>';
 h+='<small>Plus de place : plus de pièces d\'avance, donc moins de voitures bloquées en attente d\'une livraison.</small></div>';
 const budget=`<input class="mw-in" type="number" min="0" step="50" data-pat="budget" value="${g.auto.budget}" style="width:6em"${ro?' disabled':''}> €`;
 h+='<div class="mw-card"><b>Réapprovisionnement automatique</b>'+row('État',g.auto.on?'activé : commande chaque soir à 19 h':'désactivé')
  +row('Plafond par commande',budget)+'<div class="mw-btns">'+btn('auto',g.auto.on?'Désactiver':'Activer','',ro)
  +btn('courantes','Suivre toutes les pièces courantes (1 mini, 3 visées)','ghost',ro)
  +btn('maintenant','Commander maintenant','ghost',ro||!Object.keys(g.auto.ids).length)+btn('site','Commander à la main','ghost')+'</div>'
  +`<small>Quand une pièce suivie passe sous son minimum, la commande du soir la remonte à la quantité visée (livraison le lendemain
  à 9 h), payée par le compte du garage, sans dépasser le plafond.</small></div>`;
 const ids=MWJ.PARTS_LIST.map(p=>p.id).sort((a,b)=>(u[b]||0)-(u[a]||0)||(+!!g.auto.ids[b])-(+!!g.auto.ids[a]));
 h+='<div class="mw-card"><b>Pièces (les plus posées d\'abord)</b><div class="gst-tab gst-stk"><div class="gst-th"><span>Pièce</span><span>Stock</span>'
  +'<span>Posées</span><span>Mini</span><span>Visé</span><span></span></div>';
 for(const id of ids){
  const p=MWJ.PARTS[id],q=MWST.qty(zid,id),pe=MWST.pendQty(zid,id),s=g.auto.ids[id];
  const inp=(k,x)=>`<input class="mw-in" type="number" min="0" data-pat="${k}:${id}" value="${x}"${ro?' disabled':''}>`;
  const act=s?btn('oublier:'+id,'Ne plus suivre','ghost',ro):btn('suivre:'+id,'Suivre','ghost',ro);
  h+=`<div class="gst-tr"><span>${esc(p.nom)}</span><span class="${q?'':'gst-rupt'}">${q}${pe?` <small>+${pe}</small>`:''}</span><span>${u[id]||0}</span>`
   +`<span>${s?inp('min',s[0]):'—'}</span><span>${s?inp('ci',s[1]):'—'}</span><span>${act}</span></div>`;}
 return h+'</div></div>';}
const kpi=(l,x,s,cls)=>`<div class="gst-k${cls?' '+cls:''}"><small>${esc(l)}</small><b>${x}</b><small>${esc(s||'')}</small></div>`;

/* — onglet Prix — */
function prixHTML(zid,ro){
 const b=api.tauxBase(zid),t=api.taux(zid),m=api.marge(zid),ind=api.indice(zid),fp=fluxPrix(zid),ex=api.exigence(zid);
 const dis=ro?' disabled':'';
 let h='<div class="gst-kpi">'+kpi('Taux horaire',fmt(t)+'/h','quartier : '+fmt(b)+'/h')
  +kpi('Marge sur les pièces','+'+Math.round((m-1)*100)+' %','habituel : +30 %')
  +kpi('Indice de prix',v(ind),'1 = prix habituels',ind>1.05?'bad':ind<.95?'ok':'')
  +kpi('Affluence (prix)','× '+v(r2(fp)),ex?'note −'+v(ex)+' ★':'note normale')+'</div>';
 const champT=`<input class="mw-in" type="number" data-pat="taux" min="${Math.round(b*TAUX_MIN)}" max="${Math.round(b*TAUX_MAX)}" step="1" value="${t}"
 style="width:5.5em"${dis}> €/h`;
 const champM=`+<input class="mw-in" type="number" data-pat="marge" min="10" max="80" step="5" value="${Math.round((m-1)*100)}" style="width:4.5em"${dis}> %`;
 h+='<div class="mw-card"><b>Vos tarifs</b>'+row(`Taux horaire de main-d'œuvre (${fmt(b*TAUX_MIN)} à ${fmt(b*TAUX_MAX)})`,champT)
  +row('Marge sur les pièces (+10 % à +80 %)',champM)+`<div class="mw-btns">${btn('normal','Revenir aux prix habituels','ghost',ro)}</div></div>`;
 h+=`<div class="mw-card"><b>Ce que ça change</b><small>Plus cher : moins de clients (affluence × ${v(r2(Math.pow(1.2,-2)))} à +20 %), et des clients
 plus exigeants (−0,5 étoile à +20 %). Moins cher : plus de clients (jusqu'à × ${v(FLUX_MAX)}), mais moins de marge par voiture, et aucune étoile
 en plus. Les nouveaux prix valent pour les clients qui arrivent ensuite. Vous suivez l'effet dans « Suivi de gestion » (affluence par jour).</small></div>`;
 return h;}

/* — onglet Travaux acceptés — */
function travauxHTML(zid,ro){
 const g=api.G(zid),part=api.part(zid),fl=api.flux(zid);
 let h='<div class="gst-kpi">'+kpi('Demandes acceptées',pct(part),'des clients habituels')+kpi('Affluence totale','× '+v(fl),'prix et spécialité')+'</div>';
 h+='<div class="mw-card"><b>Préréglages</b><div class="mw-btns">'
  +Object.keys(PRESETS).map(k=>btn('preset:'+k,esc(PRESETS[k].nom),'ghost',ro)).join('')+'</div></div>';
 h+='<div class="mw-card"><b>Familles de travaux</b>';
 for(const k of Object.keys(FAMILLES)){const on=g.acc[k]!==false;
  h+=`<div class="mw-row"><span>${esc(FAMILLES[k].nom)}</span>${btn('fam:'+k,on?'✓ Accepté':'✗ Refusé',on?'':'ghost',ro)}</div>`;}
 h+=`</div><div class="mw-card"><b>Ce que ça change</b><small>Les clients qui arrivent (les vôtres comme ceux de l'équipe) ne demandent que
 les travaux acceptés. Un garage spécialisé reçoit moins de clients, mais pas en proportion : sa réputation de spécialiste lui en ramène
 (avec ${pct(part)} des demandes acceptées, l'affluence est × ${v(r2(Math.sqrt(Math.max(.05,part))))}). Les voitures déjà au garage et
 les retours sous garantie ne sont pas concernés.</small></div>`;
 return h;}
api.rayons=zid=>RAY[zid]?RAY[zid].children.length:0; /* rayonnages dessinés (tests) */
api.view=()=>vue;
window.__mwpat=api;
return api;})();
