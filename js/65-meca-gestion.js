'use strict';
/* ─── Mode « Mécanicien » — SUIVI DE GESTION d'un garage à soi : registre, rentabilité des salariés, tableau de bord ───
   Pour chaque garage à soi (Garage du Coin repris en patron, garages achetés js/52, ateliers de tuning rachetés js/58), ce module tient
   des comptes RÉELS, relevés pendant la partie (rien n'est inventé) :
   1. REGISTRE DES VOITURES RENDUES : chaque voiture rendue dans le garage, par le joueur (ou son ami, js/56) ou par un employé (js/60) :
      date et heure de jeu, client, voiture (modèle, plaque, km), travaux faits, qui l'a faite, temps passé, retard, facture, coût d'achat
      des pièces posées, marge, note du client, erreurs (pièce oubliée, pièce inutile, panne non résolue) et retour sous garantie.
      Recherche, filtres (période, personne, type de travail, note, erreurs, retards), tri et fiche détaillée.
   2. RENTABILITÉ DE CHAQUE SALARIÉ sur une période (semaine, mois, exercice, depuis l'embauche) : voitures, chiffre d'affaires, pièces,
      coût salarial chargé (+45 %, au prorata des jours), marge nette, CA par heure de travail, note, erreurs, retards, évolution par semaine,
      comparaison avec l'équipe, et un verdict expliqué (« rentable », « à surveiller », « coûte plus qu'il ne rapporte »).
      Le réceptionniste est jugé sur une ESTIMATION expliquée : avec un accueil, les clients arrivent plus souvent (js/60, clients()) ;
      on lui attribue la part de la marge des voitures accueillies qui vient de ce surcroît, réduite quand l'atelier était déjà plein.
   3. TABLEAU DE BORD : chiffre d'affaires, charges par catégorie (personnel, pièces, bâtiment, prêt, rémunération des associés, impôts,
      autres) relevées sur le compte du garage (js/57, événement 'socOp'), bénéfice par semaine ou par mois (graphique), part du joueur
      et des employés, travaux les plus rentables.
   RETOUR SOUS GARANTIE : une voiture rendue avec une pièce oubliée ou une panne non résolue revient 1 à 3 jours plus tard ; le travail
      est refait gratuitement (facture 0, js/41) et son coût est imputé à celui qui s'était trompé. Sans reprise au bout de 10 jours,
      le client abandonne.
   Partie ancienne : le suivi commence au premier chargement (« suivi à partir du jour N ») ; les compteurs antérieurs des employés sont
   montrés à part, sans être mélangés aux chiffres du suivi.
   À DEUX (js/56) : l'hôte tient les comptes ; l'invité envoie ses voitures rendues (message 'gst', k:'rec') et reçoit une copie à
   l'ouverture du panneau puis toutes les 3 s tant qu'il est ouvert (k:'req' / k:'mir') : il voit exactement les mêmes écrans.

   ═══ API `MWGEST` (aussi `window.__mwgest`) ═══
   MWGEST.panel(zid, o)          ouvre le suivi (o.onglet : 'bord' | 'reg' | 'rent' ; o.retour : fonction du bouton « Retour »)
   MWGEST.data(zid)              données du garage (hôte : MW.S.gest.g[zid] ; invité : copie reçue) ou null
   MWGEST.records(zid, f)        registre filtré et trié ; f = {de, a, qui, cat, note:'bas'|'moyen'|'bon', err, retard, q, tri}
   MWGEST.periode(zid, k)        {de, a, jours, txt} pour k = 'jour' | 'sem' | 'mois' | 'ex' | 'tout'
   MWGEST.rent(zid, qui, k)      rentabilité d'une personne sur la période k (ou 'emb' : depuis l'embauche) → {n, ca, achat, sal, marge, …, verdict}
   MWGEST.equipe(zid, k)         rentabilité de toute l'équipe (salariés puis joueurs)
   MWGEST.bord(zid, k)           tableau de bord : {ca, ch:{…}, charges, benefice, joueur, employes, top:[…], serie,
                                 aff:{arr, parJour, indice, flux} (clients arrivés, prix en vigueur : js/66),
                                 sansVous (bénéfice moins la marge des voitures du joueur)}
   MWGEST.record(job, qui)       inscrit une voiture rendue (appelé par les événements 'jobDone' et 'staffJobDone')
   MWGEST.plein(zid, plein)      relevé de js/60 : un client aurait pu arriver (atelier plein ou non)
   MWGEST.garantieDue(zid)       un retour sous garantie est attendu : js/60 n'accepte pas de nouveau client avant lui
   MWGEST.onNet(m, who, role)    messages 'gst' de js/56          MWGEST.REG_MAX, MWGEST.JOURS_MAX, MWGEST.cfg
   Données sauvegardées : MW.S.gest = {v, g:{zid:{depuis, seq, reg:[…], jours:{d:{p, ch, rx, pl}}, pers, gar:[…], avant, hors}}}. */
const MWGEST=(()=>{
const api={};
const REG_MAX=150;            /* voitures gardées en détail dans le registre (les plus anciennes ne restent que dans les agrégats par jour) */
const JOURS_MAX=400;          /* jours d'agrégats gardés (plus qu'un exercice de 360 jours) */
const CHARGES_SAL=.45;        /* charges patronales sur les salaires des employés (comme js/60) */
const PART_ACCUEIL=1-.8/1.1;  /* js/60 : intervalle entre clients × 0,8 avec accueil, × 1,1 sans → part des voitures « en plus » ≈ 27 % */
const GAR_DELAI=[1,3];        /* jours avant le retour sous garantie */
const GAR_ABANDON=10;         /* jours après lesquels le client renonce */
api.REG_MAX=REG_MAX;
api.JOURS_MAX=JOURS_MAX;
api.cfg={garantie:1};         /* 0 : pas de retour sous garantie (tests) */

/* ═══════════ Outils ═══════════ */
const esc=s=>String(s==null?'':s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const r2=x=>Math.round(x*100)/100;
const fmt=x=>MW.fmt(Math.round(x));
const fmtS=x=>(x>0?'+':x<0?'−':'')+MW.fmt(Math.abs(Math.round(x)));
const nt=x=>Number(x).toLocaleString('fr-FR',{maximumFractionDigits:1})+'/5'; /* note moyenne, à la française */
const pct=x=>isFinite(x)?Math.round(x*100)+' %':'—';
const hm=m=>String(Math.floor(m/60)%24).padStart(2,'0')+' h '+String(m%60).padStart(2,'0');
const dur=m=>m>=60?Math.floor(m/60)+' h '+String(Math.round(m%60)).padStart(2,'0'):Math.round(m)+' min';
const btn=(a,l,cls,dis)=>`<button type="button" class="btn sm${cls?' '+cls:''}" data-mw="${a}"${dis?' disabled':''}>${l}</button>`;
const isGuest=()=>!!(MW.net&&MW.net.live&&MW.net.guest);
const isHost=()=>!!(MW.net&&MW.net.live&&!MW.net.guest);
const NET=()=>typeof MWNET!=='undefined'?MWNET:null;
const today=()=>MW.S.day;
const CAT={entretien:'Entretien',freinage:'Freinage',liaison:'Liaison au sol',moteur:'Moteur',transmission:'Transmission',
 electricite:'Électricité',diagnostic:'Diagnostic',preparation:'Préparation'};
const CH={personnel:'Salaires des employés (charges comprises), recrutement',pieces:'Achats de pièces',batiment:'Bâtiment (loyer, charges)',
 pret:'Remboursement du prêt',associes:'Rémunération des associés',impots:'Impôts',autres:'Autres (outillage, équipement…)'};
const pn=id=>MWJ.PARTS[id]?MWJ.PARTS[id].nom.toLowerCase():id;

/* ═══════════ État ═══════════ */
function S(){
 const s=MW.S;
 if(!s.gest||typeof s.gest!=='object') s.gest={v:1,g:{}};
 if(!s.gest.g) s.gest.g={};
 return s.gest;}
const managed=zid=>{
 try{return !!zid&&((typeof MWEMP!=='undefined'&&MWEMP.canManage(zid))||(typeof MWS!=='undefined'&&!!MWS.get(zid)));}
 catch(e){return false;}};
/* données d'un garage ; à la création, on note les compteurs déjà acquis (partie ancienne) sans les mêler au suivi */
function G(zid){
 const e=S();let g=e.g[zid];
 if(!g){
  g=e.g[zid]={depuis:{d:today(),min:MW.S.min},seq:0,reg:[],jours:{},pers:{},gar:[],hors:0,avant:null};
  const av={staff:[],ca:0};
  try{
   for(const x of MWEMP.staff(zid)) if(x.stats&&x.stats.voitures){
    av.staff.push({id:x.id,nom:x.nom,n:x.stats.voitures,ca:r2(x.stats.ca),note:r2(x.stats.note/x.stats.voitures),err:x.stats.erreurs||0});}
  }catch(err){}
  try{const c=MWS.get(zid);if(c&&c.ex){av.ca=r2(c.ex.ca);av.ch=r2(c.ex.ch);av.exDebut=c.ex.debut;}}catch(err){}
  if(av.staff.length||av.ca) g.avant=av;}
 for(const k of ['reg','gar']) if(!Array.isArray(g[k])) g[k]=[];
 if(!g.jours) g.jours={};
 if(!g.pers) g.pers={};
 return g;}
/* agrégats d'un jour : par personne (p), charges (ch) et recettes (rx) du compte, clients possibles avec l'atelier plein ou non (pl) */
const J=(g,d)=>g.jours[d]||(g.jours[d]={p:{},ch:{},rx:{},pl:[0,0]});
const P0=()=>({n:0,ca:0,achat:0,gar:0,min:0,note:0,err:0,late:0,pres:0,occ:0,sal:0,an:0,aca:0,am:0});
const P=(j,qui)=>j.p[qui]||(j.p[qui]=P0());
/* les données vues : celles de l'hôte, ou la copie reçue par l'invité */
let mirror=null;
api.data=zid=>isGuest()?(mirror&&mirror[zid])||null:(S().g[zid]||(managed(zid)?G(zid):null));
let mirVer=0;
const bump=()=>{mirVer++;};

/* ═══════════ Qui ═══════════ */
const pidOf=()=>{try{return MWS.pid();}catch(e){return 'p';}};
const myNom=()=>{
 let n='';
 try{n=NET()&&NET().myName?NET().myName():'';}catch(e){}
 if(!n){try{n=localStorage.getItem('bea.meca.prenom')||'';}catch(e){}}
 return n||'Vous';};
const isPlayer=q=>/^p:/.test(q);
function nomDe(d,q){
 const p=d&&d.pers&&d.pers[q];
 if(isPlayer(q)&&q==='p:'+pidOf()) return p&&p.nom&&p.nom!=='Vous'?p.nom+' (vous)':'Vous';
 return p?p.nom:'?';}
const posteDe=(d,q)=>{const p=d&&d.pers&&d.pers[q];return p?p.poste:'';};
const PNOM=po=>(typeof MWEMP!=='undefined'&&MWEMP.POSTES[po]&&MWEMP.POSTES[po].nom)||(po==='patron'?'Patron':po==='associe'?'Associé':po||'');
const isRecep=(d,q)=>{const po=posteDe(d,q);return !!(typeof MWEMP!=='undefined'&&MWEMP.POSTES[po]&&MWEMP.POSTES[po].accueil);};

/* ═══════════ Inscription d'une voiture rendue ═══════════ */
/* type de travail : la compétence de la pièce la plus longue à poser */
const mainCat=ids=>{let best=null,mo=-1;for(const id of ids){const p=MWJ.PARTS[id];if(p&&p.mo>mo){mo=p.mo;best=p.comp;}}return best||'entretien';};
const libOf=(su,ids)=>{
 if(su.garantie) return 'Retour sous garantie';
 if(su.type!=='symptome') return su.nom||'Travaux';
 const id=ids.find(x=>MWJ.PARTS[x]&&MWJ.PARTS[x].comp===mainCat(ids))||ids[0];
 return 'Panne : '+(MWJ.PARTS[id]?pn(id):'diagnostic');};
/* job : voiture rendue de js/41 (avec job.suivi) ; qui : 'p:<pid>' pour un joueur, identifiant de l'employé sinon */
api.record=(job,quiIn)=>{
 if(!job||!job.suivi||job.noir||isGuest()) return null;
 const zid=job.zone;if(!managed(zid)) return null;
 const g=G(zid),su=job.suivi,d=today(),staff=!!job.staff,moi='p:'+pidOf(),qui=quiIn||(staff?job.emp||'?':moi);
 if(!g.pers[qui]){
  if(staff){const e=(MWEMP.G(zid).staff||[]).find(x=>x.id===qui);g.pers[qui]={nom:e?e.nom:'Employé',poste:e?e.poste:'mecanicien'};}
  else g.pers[qui]={nom:qui===moi?myNom():'Associé',poste:qui===moi?'patron':'associe'};}
 /* encaissé par le garage : facture (employé) ou paie + pièces avancées (joueur à son compte, pourboire compris) ; garantie : rien */
 const encaisse=su.garantie?0:staff?r2(job.facture||0):r2((job.pay||0)+(job.avance||0));
 const t1=first[job.id]!=null?first[job.id]:su.t1!=null?su.t1:su.ot0,ids=job.travaux||[];
 const min=staff?(work[job.id]||0):Math.max(0,su.fin-t1);
 delete work[job.id];delete first[job.id];
 const rec={n:++g.seq,id:job.id,d,h:MW.S.min,client:job.client,voiture:job.voiture,marque:su.marque,modele:su.modele,an:su.an,
  plaque:job.plaque,km:job.km,type:su.type,lib:libOf(su,ids),cat:mainCat(ids.concat(su.besoin||[])),travaux:ids.slice(),qui,
  min:Math.round(min),sejour:Math.max(0,su.fin-su.ot0),retard:su.retardMin||0,facture:su.garantie?0:r2(job.facture||0),encaisse,
  pieces:r2(job.pieces||0),mo:r2(job.mainOeuvre||0),achat:su.achat||0,marge:r2(encaisse-(su.achat||0)),note:job.note||0,
  manque:su.manque||[],inut:su.inut||[],besoin:su.besoin||[],err:su.err||null,nonResolu:job.resolu===false,
  garantie:su.garantie||null,acc:su.acc||null,retour:null};
 g.reg.push(rec);
 while(g.reg.length>REG_MAX){g.reg.shift();g.hors++;}
 /* agrégats du jour (conservés au-delà du registre) */
 const j=J(g,d),p=P(j,qui);
 p.n++;p.ca=r2(p.ca+encaisse);p.min+=rec.min;p.note+=rec.note;
 if(rec.err||rec.manque.length||rec.inut.length||rec.nonResolu) p.err++;
 if(rec.retard>0) p.late++;
 if(su.garantie){ /* le coût du retour est imputé à celui qui s'était trompé */
  const o=g.gar.find(x=>x.n===su.garantie),orig=g.reg.find(x=>x.n===su.garantie),fautif=(o&&o.qui)||(orig&&orig.qui)||qui;
  P(j,fautif).gar=r2(P(j,fautif).gar+rec.achat);
  if(orig) orig.retour={statut:'fait',d,n:rec.n,cout:rec.achat,min:rec.min,qui};
  g.gar=g.gar.filter(x=>x.n!==su.garantie);}
 else p.achat=r2(p.achat+rec.achat);
 if(rec.acc){const a=P(j,rec.acc);a.an++;a.aca=r2(a.aca+encaisse);a.am=r2(a.am+rec.marge);}
 /* pièce oubliée ou panne non résolue : le client reviendra sous garantie */
 if(api.cfg.garantie&&!su.garantie&&rec.besoin.length){
  const due=d+GAR_DELAI[0]+Math.floor(Math.random()*(GAR_DELAI[1]-GAR_DELAI[0]+1));
  g.gar.push({n:rec.n,qui,due,ids:rec.besoin.slice(),client:rec.client,plaque:rec.plaque,km:rec.km,
   mod:[su.marque,su.modele,su.kind,su.mdl],etat:'prevu'});
  rec.retour={statut:'prevu',d:due};}
 bump();return rec;};
/* temps de travail : minutes passées par un employé sur la voiture ; premier geste du joueur (minutes d'ouverture) */
const work={},first={};
MW.on('inspected',c=>{if(c&&!c.staff&&first[c.id]==null) first[c.id]=MWJ.openT();});
MW.on('partFitted',c=>{if(c&&!c.staff&&first[c.id]==null) first[c.id]=MWJ.openT();});
MW.on('staffJobDone',job=>{try{api.record(job);}catch(e){console.error(e);}});
MW.on('jobDone',job=>{
 try{
  if(!job||job.noir||!job.suivi) return;
  if(!isGuest()){api.record(job);return;}
  /* l'invité envoie sa voiture rendue à l'hôte, qui tient le registre */
  if(NET()) NET().sendTo({t:'gst',k:'rec',nom:myNom(),job:{id:job.id,zone:job.zone,client:job.client,voiture:job.voiture,plaque:job.plaque,
   km:job.km,travaux:job.travaux,facture:job.facture,pieces:job.pieces,mainOeuvre:job.mainOeuvre,note:job.note,pay:job.pay,
   avance:job.avance,resolu:job.resolu,suivi:Object.assign({},job.suivi,{t1:first[job.id]})}});
 }catch(e){console.error(e);}});

/* ═══════════ Relevés minute par minute, jour par jour, compte du garage ═══════════ */
/* garages à soi qui ont une équipe (« à soi » est vérifié une fois par jour : la liste est relue à chaque minute) */
let canC={},canD=-1;
const owned=()=>{
 if(canD!==today()){canD=today();canC={};}
 const g=(MW.S.emp&&MW.S.emp.g)||{},l=[];
 for(const zid in g){
  if(!g[zid].staff||!g[zid].staff.length) continue;
  if(canC[zid]==null){try{canC[zid]=MWEMP.canManage(zid);}catch(e){canC[zid]=false;}}
  if(canC[zid]) l.push(zid);}
 return l;};
const isOpen=()=>MW.S.min>=480&&MW.S.min<1140;
const gpend=()=>{const s=MW.S.gest;if(!s) return false;for(const z in s.g) if(s.g[z].gar&&s.g[z].gar.length) return true;return false;};
/* présence et occupation des employés, minutes de travail par voiture ; retours sous garantie toutes les 10 minutes */
MW.on('minute',()=>{
 if(!MW.S||isGuest()) return;
 try{
  const l=owned();if(!l.length&&!gpend()) return;
  const open=isOpen();if(!open) return;
  for(const zid of l){
   const j=J(G(zid),today());
   for(const e of MWEMP.staff(zid)){
    if(e.etat==='absent') continue;
    const p=P(j,e.id);p.pres++;
    if(e.car){p.occ++;work[e.car]=(work[e.car]||0)+1;}}}
  if(MW.S.min%10===0) garantieTick();
 }catch(e){console.error(e);}});
/* chaque matin : salaire chargé de la veille (le même que celui que js/60 met de côté pour la paie), noms des employés, ménage */
MW.on('day',d=>{
 if(!MW.S||isGuest()) return;
 try{
  for(const zid of Object.keys((MW.S.emp&&MW.S.emp.g)||{})){
   if(!managed(zid)) continue;
   const l=MWEMP.staff(zid);if(!l.length) continue;
   const g=G(zid),j=J(g,d-1);
   for(const e of l){
    P(j,e.id).sal=r2(P(j,e.id).sal+e.salaire/30*(1+CHARGES_SAL));
    g.pers[e.id]={nom:e.nom,poste:e.poste,jour:e.jour,salaire:e.salaire};}}
  for(const zid in S().g){const g=S().g[zid];for(const k of Object.keys(g.jours)) if(+k<d-JOURS_MAX) delete g.jours[k];}
  bump();
 }catch(e){console.error(e);}});
/* compte du garage (js/57) : chaque mouvement est rangé dans une catégorie */
function catOf(dx,motif,cat){
 const m=String(motif||'');
 if(cat==='ca') return /^Voiture rendue/.test(m)?['rx','atelier']:['rx','autres'];
 if(cat==='is'||/Impôt/.test(m)) return ['ch','impots'];
 if(cat!=='ch') return null; /* dividendes, apports, revente : hors exploitation */
 if(/^Salaires de la semaine|^Indemnité de licenciement|^Annonce d'embauche|^Formation/.test(m)) return ['ch','personnel'];
 if(/^Salaire de /.test(m)) return ['ch','associes'];
 if(/prêt/i.test(m)) return ['ch','pret'];
 if(/^Charges du garage|^Loyer/.test(m)) return ['ch','batiment'];
 if(/[Pp]ièce/.test(m)) return ['ch','pieces'];
 return ['ch','autres'];}
MW.on('socOp',(zid,dx,motif,cat)=>{
 if(!MW.S||isGuest()||!dx) return;
 try{
  const k=catOf(dx,motif,cat);if(!k) return;
  const j=J(G(zid),today()),v=k[0]==='rx'?dx:-dx;
  j[k[0]][k[1]]=r2((j[k[0]][k[1]]||0)+v);
 }catch(e){console.error(e);}});
/* affluence (js/66) : clients arrivés chaque jour, avec l'indice de prix et le facteur d'affluence en vigueur à leur arrivée */
MW.on('jobNew',c=>{
 try{
  if(!c||c.noir||c.garantie||isGuest()||!managed(c.zone)) return;
  const j=J(G(c.zone),today()),PA=typeof MWPAT!=='undefined'?MWPAT:null;
  j.arr=(j.arr||0)+1;
  if(PA){j.ix=r2((j.ix||0)+PA.indice(c.zone));j.fx=r2((j.fx||0)+PA.flux(c.zone));}
 }catch(e){console.error(e);}});
api.plein=(zid,pl)=>{try{if(isGuest()) return;J(G(zid),today()).pl[pl?0:1]++;}catch(e){}};
MW.on('start',()=>{try{mirror=null;if(isGuest()) return;for(const z of (MW.zones||[])) if(managed(z.id)) G(z.id);}catch(e){console.error(e);}});

/* ═══════════ Retours sous garantie ═══════════ */
function garantieTick(){
 const d=today();
 for(const zid in S().g){
  const g=S().g[zid];if(!g.gar.length) continue;
  for(const o of g.gar.slice()){
   const orig=g.reg.find(x=>x.n===o.n);
   const fin=statut=>{if(orig) orig.retour={statut,d};g.gar=g.gar.filter(x=>x!==o);bump();};
   if(o.etat==='encours'){if(!MWJ.jobs().some(c=>c.id===o.car)) fin('abandon');continue;} /* reparti sans être servi */
   if(d<o.due) continue;
   if(d>o.due+GAR_ABANDON||!managed(zid)){fin('abandon');continue;}
   const opt={travaux:o.ids,nom:'Retour sous garantie : '+o.ids.map(pn).join(', '),
    garantie:{client:o.client,plaque:o.plaque,km:o.km,mod:o.mod,rec:o.n}};
   let c=null;
   try{c=MWEMP.spawnFor(zid,opt);}catch(e){c=null;}                                   /* l'équipe s'en charge… */
   if(!c){try{const e=MWC.employer();if(e&&e.zone===zid) c=MWJ.spawn(opt);}catch(e){c=null;}} /* …ou le joueur, s'il travaille là */
   if(!c) continue;                                                                       /* pas de pont libre : on réessaie */
   o.etat='encours';o.car=c.id;
   if(orig) orig.retour={statut:'encours',d};
   bump();
   MW.toast(`${o.client} revient avec sa ${o.mod[0]} ${o.mod[1]} : retour sous garantie (le travail est refait gratuitement).`,'warn');}}}
api.garantieTick=garantieTick;
/* vrai si un client revient sous garantie aujourd'hui : js/60 lui garde un pont (il passe avant un nouveau client) */
api.garantieDue=zid=>{ /* priorité pendant deux jours au plus */
 const g=MW.S.gest&&MW.S.gest.g[zid];
 return !!g&&g.gar.some(o=>o.etat==='prevu'&&o.due<=today()&&today()<=o.due+1);};

/* ═══════════ Périodes et sommes ═══════════ */
const PER_TXT={jour:"aujourd'hui",sem:'7 derniers jours',mois:'30 derniers jours',ex:'exercice en cours',tout:'depuis le début du suivi'};
api.periode=(zid,k)=>{
 const d=api.data(zid),t=today(),dep=d?d.depuis.d:t;let de=dep;
 if(k==='jour') de=t;else if(k==='sem') de=t-6;else if(k==='mois') de=t-29;
 else if(k==='ex'){try{const c=MWS.get(zid);if(c&&c.ex) de=c.ex.debut;}catch(e){}}
 de=Math.max(de,dep);
 return {de,a:t,jours:t-de+1,txt:PER_TXT[k]||''};};
/* part de la journée écoulée depuis 6 h (le salaire du jour n'est compté que le lendemain matin : il est ajouté au prorata) */
const fracJour=()=>{const m=MW.S.min;return Math.max(0,Math.min(1,((m<360?m+1440:m)-360)/1440));};
function sumP(d,qui,de,a){
 const s=P0();if(!d) return s;
 for(const k in d.jours){const x=+k;if(x<de||x>a) continue;const p=d.jours[k].p[qui];if(p) for(const f in s) s[f]+=p[f]||0;}
 if(a===today()&&!isPlayer(qui)){const st=(d.staffNow||[]).find(e=>e.id===qui);if(st) s.sal+=st.salaire/30*(1+CHARGES_SAL)*fracJour();}
 for(const f in s) s[f]=r2(s[f]);
 return s;}
function sumG(d,de,a){
 const s={ch:{},rx:{},pl:[0,0],arr:0,ix:0,fx:0};if(!d) return s;
 for(const k in d.jours){
  const x=+k;if(x<de||x>a) continue;const j=d.jours[k];
  for(const c in j.ch) s.ch[c]=r2((s.ch[c]||0)+j.ch[c]);
  for(const c in j.rx) s.rx[c]=r2((s.rx[c]||0)+j.rx[c]);
  s.pl[0]+=j.pl[0];s.pl[1]+=j.pl[1];s.arr+=j.arr||0;s.ix+=j.ix||0;s.fx+=j.fx||0;}
 return s;}
const partPlein=pl=>pl[0]+pl[1]?pl[0]/(pl[0]+pl[1]):0;
/* salariés actuels (l'hôte les lit dans js/60 ; l'invité dans la copie), ajoutés aux données vues */
function staffNow(zid){
 if(isGuest()){const d=api.data(zid);return (d&&d.staffNow)||[];}
 try{return MWEMP.staff(zid).map(e=>({id:e.id,nom:e.nom,poste:e.poste,salaire:e.salaire,jour:e.jour,etat:e.etat}));}catch(e){return [];}}
function withStaff(zid){
 const d=api.data(zid);
 if(d&&!isGuest()){
  d.staffNow=staffNow(zid);
  for(const e of d.staffNow) d.pers[e.id]=Object.assign(d.pers[e.id]||{},{nom:e.nom,poste:e.poste,jour:e.jour,salaire:e.salaire});}
 return d;}
/* personnes à montrer : salariés actuels, anciens salariés et joueurs présents dans les comptes de la période */
function quiList(d,de,a){
 const l=new Set((d.staffNow||[]).map(e=>e.id));
 for(const k in d.jours){const x=+k;if(x<de||x>a) continue;for(const q in d.jours[k].p) l.add(q);}
 return [...l];}

/* ═══════════ Rentabilité ═══════════ */
/* une personne sur la période k ('sem' | 'mois' | 'ex' | 'tout' | 'emb') ; team = moyenne des mécaniciens (comparaison) */
function rentOf(zid,qui,k,team){
 const d=withStaff(zid);if(!d) return null;
 let per=api.periode(zid,k==='emb'?'tout':k);
 const st=(d.staffNow||[]).find(e=>e.id===qui),pi=d.pers[qui]||{};
 if(k==='emb'){
  const emb=st?st.jour:pi.jour;
  if(emb!=null){const de=Math.max(emb,d.depuis.d);
   per={de,a:today(),jours:today()-de+1,txt:'depuis l\'embauche'+(emb<d.depuis.d?` (suivi depuis le jour ${d.depuis.d})`:'')};}}
 const s=sumP(d,qui,per.de,per.a),recep=isRecep(d,qui),player=isPlayer(qui);
 const r={qui,nom:nomDe(d,qui),poste:player?(posteDe(d,qui)||'patron'):posteDe(d,qui),present:!!st||player,per,s,recep,player,
  n:s.n,ca:s.ca,achat:r2(s.achat+s.gar),gar:s.gar,sal:s.sal,note:s.n?r2(s.note/s.n):0,
  tErr:s.n?s.err/s.n:0,tLate:s.n?s.late/s.n:0,occ:s.pres?s.occ/s.pres:0};
 if(recep){ /* estimation : la part « en plus » de la marge des voitures accueillies, sauf quand l'atelier était plein */
  const tp=partPlein(sumG(d,per.de,per.a).pl),k2=PART_ACCUEIL*(1-tp);
  r.estim={voitures:s.an,ca:s.aca,marge:s.am,plein:tp,apport:r2(k2*s.am),caApport:r2(k2*s.aca)};
  r.ca=r.estim.caApport;r.brut=r.estim.apport;}
 else r.brut=r2(s.ca-s.achat-s.gar);
 r.marge=r2(r.brut-s.sal);
 r.pctCA=r.ca>0?r.marge/r.ca:NaN;
 r.ratio=s.sal>0?r.brut/s.sal:NaN;
 r.caH=s.min>0?s.ca/(s.min/60):0;
 r.serie=serie(d,qui);
 r.verdict=verdict(r,team);
 return r;}
/* pas des graphiques selon l'ancienneté du suivi : par jour (moins de 3 semaines), par semaine, puis par 30 jours */
function pas(d){
 const n=today()-d.depuis.d+1;
 if(n<=21) return {len:1,nb:Math.min(14,n),nom:'jour'};
 if(n<=120) return {len:7,nb:Math.min(8,Math.ceil(n/7)),nom:'semaine'};
 return {len:30,nb:Math.min(6,Math.ceil(n/30)),nom:'période de 30 jours'};}
/* « 14 derniers jours », « 2 dernières semaines », « dernière période de 30 jours »… */
const derniers=st=>{
 const fem=st.len!==1,pl=st.nb>1,nom=st.len===1?'jour':st.len===7?'semaine':'période';
 return (pl?st.nb+' ':'')+(fem?'dernière':'dernier')+(pl?'s ':' ')+nom+(pl?'s':'')+(st.len===30?' de 30 jours':'');};
const labOf=(st,i,nb,a)=>st.len===1?'J'+a:i===nb-1?(st.len===7?'cette sem.':'en cours'):'−'+(nb-1-i);
/* marge nette d'une personne, pas à pas (petit graphique) */
function serie(d,qui){
 const out=[],t=today(),st=pas(d);
 for(let i=st.nb-1;i>=0;i--){
  const a=t-st.len*i,de=a-st.len+1,s=sumP(d,qui,de,a);
  const b=isRecep(d,qui)?PART_ACCUEIL*(1-partPlein(sumG(d,de,a).pl))*s.am:s.ca-s.achat-s.gar;
  out.push({de:Math.max(de,d.depuis.d),a,v:r2(b-s.sal),actif:a>=d.depuis.d,lab:labOf(st,st.nb-1-i,st.nb,a)});}
 out.pas=st;return out;}
/* verdict expliqué : « rentable », « à surveiller », « coûte plus qu'il ne rapporte » (ou « trop tôt pour juger ») */
const V_OK='Rentable',V_WARN='À surveiller',V_BAD="Coûte plus qu'il ne rapporte",V_TOT='Trop tôt pour juger';
function verdict(r,team){
 if(r.player) return {k:'patron',txt:'Le patron',why:'Votre propre travail : sa marge revient directement au garage.'};
 if(r.sal<=0&&r.n===0) return {k:'tot',txt:V_TOT,why:'Aucune journée complète ni voiture sur cette période.'};
 const raisons=[];
 if(r.recep){
  const e=r.estim;
  if(r.marge>=0) return {k:'ok',txt:V_OK,
   why:`Les clients accueillis rapportent environ ${fmt(e.apport)} de marge en plus, pour ${fmt(r.sal)} de salaire chargé.`};
  if(e.plein>.5) raisons.push(`l'atelier était plein ${pct(e.plein)} du temps : un accueil n'amène pas de clients en plus si les ponts sont occupés`);
  else if(e.voitures===0) raisons.push('aucun client accueilli sur la période');
  else raisons.push(`l'apport estimé (${fmt(e.apport)}) ne couvre pas son salaire chargé (${fmt(r.sal)})`);
  const why=raisons.join(' ; ')+'.';
  return r.marge>-.25*r.sal?{k:'warn',txt:V_WARN,why}:{k:'bad',txt:V_BAD,why};}
 if(r.n===0){
  const why=r.occ<.15&&r.s.pres>0?"Aucune voiture rendue : l'atelier n'a presque pas eu de travail pour lui (ce n'est pas forcément sa faute)."
   :'Aucune voiture rendue sur la période.';
  return r.sal>0?{k:'bad',txt:V_BAD,why}:{k:'tot',txt:V_TOT,why};}
 if(team&&team.caH>0&&r.caH<team.caH*.75) raisons.push(`plus lent que l'équipe (${fmt(r.caH)}/h contre ${fmt(team.caH)}/h)`);
 if(r.tErr>=.2) raisons.push(`erreurs fréquentes (${pct(r.tErr)} des voitures${r.gar?', '+fmt(r.gar)+' de retours sous garantie':''})`);
 if(r.note&&r.note<3.5) raisons.push(`clients peu satisfaits (note ${nt(r.note)})`);
 if(r.tLate>=.3) raisons.push(`retards fréquents (${pct(r.tLate)} des voitures)`);
 if(r.occ<.35&&r.s.pres>120) raisons.push(`peu de travail à l'atelier (occupé ${pct(r.occ)} du temps)`);
 const liste=raisons.length?' : '+raisons.join(' ; '):'';
 if(r.marge>0&&!raisons.length){
  const fois=isFinite(r.ratio)?r2(r.ratio).toLocaleString('fr-FR')+' fois son salaire chargé':'pas encore de salaire compté';
  return {k:'ok',txt:V_OK,why:`Rapporte ${fmt(r.marge)} de plus que ce qu'il coûte (${fois}).`};}
 if(r.marge>0) return {k:'warn',txt:V_WARN,why:`Rentable (${fmtS(r.marge)}) mais${liste}.`};
 const grave=r.tErr>=.4||(r.note&&r.note<3);
 if(!grave&&r.marge>-.25*Math.max(1,r.sal)) return {k:'warn',txt:V_WARN,why:`Couvre presque son coût (${fmtS(r.marge)})${liste}.`};
 return {k:'bad',txt:V_BAD,why:`${fmtS(r.marge)} sur la période${liste}.`};}
/* CA par heure de travail des mécaniciens (comparaison) */
const teamOf=l=>{let ca=0,min=0;for(const r of l) if(!r.player&&!r.recep){ca+=r.s.ca;min+=r.s.min;}return {caH:min>0?ca/(min/60):0};};
api.equipe=(zid,k)=>{
 const d=withStaff(zid);if(!d) return [];
 const per=api.periode(zid,k==='emb'?'tout':k),ids=quiList(d,per.de,per.a);
 let ca=0,min=0;
 for(const q of ids){if(isPlayer(q)||isRecep(d,q)) continue;const s=sumP(d,q,per.de,per.a);ca+=s.ca;min+=s.min;}
 const team={caH:min>0?ca/(min/60):0};
 const l=ids.map(q=>rentOf(zid,q,k,team)).filter(r=>r&&(r.present||r.n||r.sal));
 l.sort((a,b)=>(a.player-b.player)||(b.marge-a.marge));
 return l;};
api.rent=(zid,qui,k)=>rentOf(zid,qui,k,teamOf(api.equipe(zid,k==='emb'?'tout':k)));

/* ═══════════ Tableau de bord ═══════════ */
api.bord=(zid,k)=>{
 const d=withStaff(zid);if(!d) return null;
 const per=api.periode(zid,k),g=sumG(d,per.de,per.a);
 const joueur={n:0,ca:0},employes={n:0,ca:0};
 for(const q of quiList(d,per.de,per.a)){const s=sumP(d,q,per.de,per.a),o=isPlayer(q)?joueur:employes;o.n+=s.n;o.ca=r2(o.ca+s.ca);}
 const ca=r2((g.rx.atelier||0)+(g.rx.autres||0)),charges=r2(Object.values(g.ch).reduce((a,b)=>a+b,0));
 /* travaux les plus rentables : marge totale par type de demande, sur les voitures du registre */
 const recs=d.reg.filter(x=>x.d>=per.de&&x.d<=per.a),tr={};
 /* le garage sans le joueur : bénéfice moins ce que ses propres voitures ont rapporté (encaissé − pièces posées) */
 const margeJoueur=recs.filter(x=>isPlayer(x.qui)).reduce((a,x)=>a+x.marge,0);
 for(const x of recs){
  if(x.garantie) continue;
  const t=tr[x.lib]||(tr[x.lib]={lib:x.lib,n:0,ca:0,marge:0,min:0});
  t.n++;t.ca+=x.encaisse;t.marge+=x.marge;t.min+=x.min;}
 const top=Object.values(tr).map(t=>Object.assign(t,{ca:r2(t.ca),marge:r2(t.marge),mH:t.min>0?t.marge/(t.min/60):0}))
  .sort((a,b)=>b.marge-a.marge).slice(0,6);
 const premier=d.reg.length?d.reg[0].d:null;
 const aff={arr:g.arr,parJour:r2(g.arr/Math.max(1,per.jours)),indice:g.arr?r2(g.ix/g.arr):null,flux:g.arr?r2(g.fx/g.arr):null};
 return {sansVous:r2(ca-charges-margeJoueur),aff,
  per,ca,atelier:g.rx.atelier||0,autresRx:g.rx.autres||0,ch:g.ch,charges,benefice:r2(ca-charges),joueur,employes,top,
  vide:Object.keys(d.jours).length===0&&!d.reg.length,tronque:!!d.hors&&premier!=null&&premier>per.de,nRec:recs.length,serie:barres(d)};};
/* recettes, charges et bénéfice, pas à pas (graphique) */
function barres(d){
 const out=[],t=today(),st=pas(d);
 for(let i=st.nb-1;i>=0;i--){
  const a=t-st.len*i,de=a-st.len+1,g=sumG(d,de,a);
  const ca=(g.rx.atelier||0)+(g.rx.autres||0),ch=Object.values(g.ch).reduce((x,y)=>x+y,0);
  out.push({de,a,ca:r2(ca),ch:r2(ch),b:r2(ca-ch),actif:a>=d.depuis.d,lab:labOf(st,st.nb-1-i,st.nb,a)});}
 out.pas=st;return out;}

/* ═══════════ Registre filtré ═══════════ */
const errOf=x=>{
 const l=[];
 for(const id of x.manque||[]) l.push('pièce oubliée : '+pn(id));
 for(const id of x.inut||[]) l.push('pièce inutile : '+pn(id));
 if(x.nonResolu) l.push('panne non résolue');
 /* erreur de l'employé que l'évaluation du client ne voit pas (pièce usée changée en plus, facturée) */
 if(x.err&&!l.length) l.push(x.err==='oublie'?'pièce oubliée':'pièce changée sans qu\'on le demande');
 return l;};
const NOTE_OK={bas:n=>n<=2,moyen:n=>n===3,bon:n=>n>=4};
const TRI={date:(a,b)=>b.n-a.n,marge:(a,b)=>b.marge-a.marge,margeAsc:(a,b)=>a.marge-b.marge,facture:(a,b)=>b.facture-a.facture,
 note:(a,b)=>a.note-b.note||b.n-a.n,temps:(a,b)=>b.min-a.min};
api.records=(zid,f)=>{
 const d=api.data(zid);if(!d) return [];
 f=f||{};const q=String(f.q||'').trim().toLowerCase();
 const l=d.reg.filter(x=>(f.de==null||x.d>=f.de)&&(f.a==null||x.d<=f.a)&&(!f.qui||x.qui===f.qui)&&(!f.cat||x.cat===f.cat)
  &&(!f.note||!NOTE_OK[f.note]||NOTE_OK[f.note](x.note))&&(!f.err||errOf(x).length)&&(!f.retard||x.retard>0)
  &&(!f.gar||x.garantie||x.retour)&&(!q||[x.client,x.plaque,x.voiture,x.lib,nomDe(d,x.qui)].join(' ').toLowerCase().includes(q)));
 return l.sort(TRI[f.tri]||TRI.date);};

/* ═══════════ À deux ═══════════ */
function snapshot(){const o={};for(const zid in S().g) if(managed(zid)) o[zid]=withStaff(zid);return o;}
let lastSent=-1,poll=0;
api.onNet=(m,who,role)=>{
 try{
  if(role==='host'){
   if(m.k==='rec'&&m.job&&managed(m.job.zone)&&who&&who.pid){ /* voiture rendue par l'invité */
    const qui='p:'+who.pid;
    G(m.job.zone).pers[qui]={nom:String(m.nom||who.name||'Associé').slice(0,24),poste:'associe'};
    api.record(m.job,qui);}
   if(m.k==='req'&&(m.force||lastSent!==mirVer)){ /* l'invité a le panneau ouvert : copie si quelque chose a changé */
    lastSent=mirVer;
    NET().sendTo({t:'gst',k:'mir',s:JSON.parse(JSON.stringify(snapshot())),v:mirVer});}}
  else if(m.k==='mir'){mirror=m.s||{};if(view&&MW.S) render();}
 }catch(e){console.error(e);}};

/* ═══════════ Panneau ═══════════ */
let view=null; /* {zid, onglet, per, perR, f (filtres du registre), lim, fiche, qui, retour} */
api.panel=(zid,o)=>{
 o=o||{};
 view={zid,onglet:o.onglet||'bord',per:'mois',perR:'mois',lim:25,fiche:null,qui:null,retour:o.retour||null,
  f:{per:'tout',qui:'',cat:'',note:'',err:0,retard:0,q:'',tri:'date'}};
 if(isGuest()&&NET()){
  NET().sendTo({t:'gst',k:'req',force:1});
  clearInterval(poll);
  poll=setInterval(()=>{if(!view||!isGuest()){clearInterval(poll);return;}NET().sendTo({t:'gst',k:'req'});},3000);}
 render();};
const ONGLETS=[['bord','Tableau de bord'],['reg','Voitures rendues'],['rent','Rentabilité des salariés']];
const PER_BTN={jour:"Aujourd'hui",sem:'Semaine',mois:'Mois',ex:'Exercice',tout:'Tout',emb:"Depuis l'embauche"};
const onglets=()=>`<div class="mw-btns gst-tabs">${ONGLETS.map(([k,l])=>btn('tab:'+k,l,view.onglet===k?'':'ghost')).join('')}</div>`;
const perBtns=(a,cur,ks)=>`<div class="mw-btns gst-per">${ks.map(k=>btn(a+':'+k,PER_BTN[k],cur===k?'':'ghost')).join('')}</div>`;
/* rappel honnête du début du suivi (partie ancienne : compteurs antérieurs des employés à part) */
function bandeau(d){
 const auj=d.depuis.d===today()?" (aujourd'hui)":'';
 const hors=d.hors?` ; ${d.hors} voiture${d.hors>1?'s plus anciennes ne restent':' plus ancienne ne reste'} que dans les totaux par jour`:'';
 let h=`<p class="hint gst-depuis">Suivi à partir du jour ${d.depuis.d} à ${hm(d.depuis.min)}${auj} : seules les voitures rendues depuis
 sont dans le registre${hors}.</p>`;
 if(d.avant&&d.avant.staff&&d.avant.staff.length){
  const l=d.avant.staff.map(s=>`${esc(s.nom)} ${s.n} voiture${s.n>1?'s':''}, ${fmt(s.ca)}`).join(' · ');
  h+=`<p class="hint">Avant le suivi (compteurs des employés, non détaillés) : ${l}.</p>`;}
 return h;}
function render(){
 if(!view) return;
 const zid=view.zid,d=withStaff(zid);
 let nom=zid;try{nom=MW.zone(zid).nom;}catch(e){}
 const titre='Suivi de gestion · '+nom;
 if(!d){
  const msg=isGuest()?'Chargement des comptes de votre ami…':'Ce garage n\'est pas à vous.';
  MW.panel(titre,`<p class="hint">${msg}</p><div class="mw-btns">${btn('close','Fermer','ghost')}</div>`,{wide:true,onClose:close,onClick:click});
  return;}
 let h=onglets();
 if(view.fiche!=null) h+=ficheHTML(d,view.fiche);
 else if(view.qui) h+=persHTML(zid,d,view.qui);
 else if(view.onglet==='bord') h+=bordHTML(zid,d);
 else if(view.onglet==='reg') h+=regHTML(zid,d);
 else h+=rentHTML(zid,d);
 h+='<div class="mw-btns">'+(view.fiche!=null||view.qui?btn('back','Retour','ghost'):'')+(view.retour?btn('menu','Retour au menu','ghost'):'')
  +(typeof MWS!=='undefined'&&MWS.get(zid)?btn('compte','Compte du garage','ghost'):'')+btn('close','Fermer','ghost')+'</div>';
 const pb=document.getElementById('mwPb'),st=pb&&document.querySelector('.mw-pn.gst')?pb.scrollTop:0;
 MW.panel(titre,h,{wide:true,onClose:close,onClick:click});
 const pn2=document.querySelector('.mw-pn');if(pn2) pn2.classList.add('gst');
 const q=document.getElementById('mwPb');if(q&&st) q.scrollTop=st;
 wire();}
function close(){view=null;clearInterval(poll);}
function click(a){
 if(!view) return;
 const [k,v]=a.split(':'),zid=view.zid;
 if(k==='tab'){view.onglet=v;view.fiche=null;view.qui=null;}
 else if(k==='per') view.per=v;
 else if(k==='perR') view.perR=v;
 else if(k==='fiche') view.fiche=+v;
 else if(k==='pers') view.qui=a.slice(5);
 else if(k==='back'){if(view.fiche!=null) view.fiche=null;else view.qui=null;}
 else if(k==='plus') view.lim+=25;
 else if(k==='menu'){const f=view.retour;close();f();return;}
 else if(k==='compte'){close();MWS.panel(zid);return;}
 else if(k==='voirReg'){view.onglet='reg';view.qui=null;view.f.qui=a.slice(8);}
 render();}
/* filtres du registre : listes déroulantes et recherche (seule la liste est redessinée : la saisie garde le curseur) */
function wire(){
 const pb=document.getElementById('mwPb');if(!pb||!view) return;
 pb.querySelectorAll('[data-gf]').forEach(el=>{
  const ev=el.tagName==='INPUT'&&el.type==='search'?'input':'change';
  el.addEventListener(ev,()=>{
   view.f[el.dataset.gf]=el.type==='checkbox'?(el.checked?1:0):el.value;view.lim=25;
   const L=document.getElementById('gstList'),d=api.data(view.zid);
   if(L&&d) L.innerHTML=listHTML(view.zid,d);});});}

/* — graphiques (SVG, sans bibliothèque) — */
function barChart(s){
 const W=640,H=170,pad=52,n=s.length,bw=(W-pad-6)/n;
 const mx=Math.max(1,...s.map(x=>Math.max(x.ca,x.ch,Math.abs(x.b)))),y=v=>H-18-(v/mx)*(H-30);
 let g=`<line x1="${pad}" y1="${y(0)}" x2="${W}" y2="${y(0)}" class="gst-ax"/>`;
 s.forEach((x,i)=>{
  const X=pad+i*bw+bw*.12,w=bw*.36;
  if(x.actif){
   g+=`<rect x="${X}" y="${y(x.ca)}" width="${w}" height="${Math.max(0,y(0)-y(x.ca))}" class="gst-ca"><title>Recettes ${fmt(x.ca)}</title></rect>`;
   g+=`<rect x="${X+w+1}" y="${y(x.ch)}" width="${w}" height="${Math.max(0,y(0)-y(x.ch))}" class="gst-ch"><title>Charges ${fmt(x.ch)}</title></rect>`;
   g+=`<circle cx="${X+w}" cy="${x.b>=0?y(x.b):y(0)}" r="3.2" class="${x.b>=0?'gst-bp':'gst-bn'}"><title>Bénéfice ${fmtS(x.b)}</title></circle>`;}
  g+=`<text x="${X+w}" y="${H-4}" class="gst-lab">${esc(x.lab)}</text>`;});
 g+=`<text x="2" y="${y(mx)+4}" class="gst-lab gst-l0">${fmt(mx)}</text>`;
 g+=`<line x1="${pad-4}" y1="${y(mx)}" x2="${W}" y2="${y(mx)}" class="gst-ax gst-grid"/>`;
 return `<svg class="gst-svg" viewBox="0 0 ${W} ${H}" role="img" aria-label="Recettes, charges et bénéfice par période">${g}</svg>`;}
function spark(s){
 const W=420,H=64,n=s.length,bw=W/n,mx=Math.max(1,...s.map(x=>Math.abs(x.v))),y0=H/2;
 let g=`<line x1="0" y1="${y0}" x2="${W}" y2="${y0}" class="gst-ax"/>`;
 s.forEach((x,i)=>{
  if(!x.actif) return;
  const hh=Math.abs(x.v)/mx*(H/2-3);
  g+=`<rect x="${i*bw+bw*.15}" y="${x.v>=0?y0-hh:y0}" width="${bw*.7}" height="${Math.max(1,hh)}" class="${x.v>=0?'gst-pos':'gst-neg'}">`
   +`<title>${esc(x.lab)} : ${fmtS(x.v)}</title></rect>`;});
 return `<svg class="gst-spark" viewBox="0 0 ${W} ${H}" role="img" aria-label="Marge nette, pas à pas">${g}</svg>`;}
const row=(a,b,cls)=>`<div class="mw-row${cls?' '+cls:''}"><span>${a}</span><b>${b}</b></div>`;
const tagV=v=>`<span class="gst-v ${v.k}">${esc(v.txt)}</span>`;
const kpi=(l,v,s,cls)=>`<div class="gst-k${cls?' '+cls:''}"><small>${esc(l)}</small><b>${v}</b><small>${esc(s||'')}</small></div>`;
const voit=n=>`${n} voiture${n>1?'s':''}`;
/* ligne de tableau : un bouton quand elle ouvre une fiche (attr = ' data-mw="…"'), sinon un simple bloc */
const ligneTab=(cls,cols,attr)=>{const t=attr?'button':'div';
 return `<${t}${attr?' type="button"':''} class="${cls}"${attr||''}>${cols.map(c=>`<span>${c}</span>`).join('')}</${t}>`;};

/* — tableau de bord — */
function bordHTML(zid,d){
 const b=api.bord(zid,view.per);
 let h=bandeau(d)+perBtns('per',view.per,['jour','sem','mois','ex','tout']);
 if(b.vide) return h+`<div class="mw-card"><b>Rien à montrer pour l'instant.</b><small>Le suivi a commencé
 ${d.depuis.d===today()?"aujourd'hui":'le jour '+d.depuis.d} :
 les chiffres apparaîtront dès la première voiture rendue ou la première dépense du garage.</small></div>`;
 const soc=typeof MWS!=='undefined'&&MWS.get(zid);
 h+='<div class="gst-kpi">'+kpi("Chiffre d'affaires",fmt(b.ca),b.per.txt)+kpi('Charges',fmt(b.charges),soc?'compte du garage':'pas de compte de société')
  +kpi('Bénéfice',fmtS(b.benefice),b.benefice>=0?'':'perte',b.benefice>=0?'ok':'bad')+kpi('Voitures rendues',String(b.joueur.n+b.employes.n),'')+'</div>';
 h+='<div class="gst-2"><div class="mw-card"><b>Recettes et charges</b>';
 h+=row('Voitures rendues (atelier)',fmt(b.atelier))+(b.autresRx?row('Autres recettes',fmt(b.autresRx)):'');
 for(const k of Object.keys(CH)) if(b.ch[k]) h+=row(CH[k],'−\u00a0'+fmt(b.ch[k]));
 if(!b.charges) h+='<small>Aucune charge sur la période.</small>';
 h+=row('<b>Bénéfice</b>',fmtS(b.benefice),'gst-tot')+'</div>';
 const tot=b.joueur.ca+b.employes.ca,pj=tot>0?b.joueur.ca/tot:0,ami=isGuest()||isHost()?' et votre ami':'';
 h+=`<div class="mw-card"><b>Qui rapporte ?</b><div class="gst-part" title="Part du chiffre d'affaires"><i style="width:${(pj*100).toFixed(1)}%"></i></div>`
  +row('<span class="gst-dot j"></span>Vous'+ami,`${fmt(b.joueur.ca)} · ${voit(b.joueur.n)} · ${pct(pj)}`)
  +row('<span class="gst-dot e"></span>Les employés',`${fmt(b.employes.ca)} · ${voit(b.employes.n)} · ${tot>0?pct(1-pj):'—'}`)
  +row('<b>Ce que le garage rapporte sans vous</b>',fmtS(b.sansVous),'gst-tot')
  +'<small>Bénéfice du garage moins la marge de vos propres voitures : ce qu\'il gagne quand vous travaillez ailleurs.</small></div></div>';
 const ser=b.serie;
 h+=prixHTML(zid,b);
 h+=`<div class="mw-card"><b>Par ${ser.pas.nom} (${derniers(ser.pas)})</b>${barChart(ser)}<small class="gst-leg"><span class="gst-dot ca"></span>Recettes
 <span class="gst-dot ch"></span>Charges <span class="gst-dot bp"></span>Bénéfice (rouge : perte)</small></div>`;
 h+='<div class="mw-card"><b>Travaux les plus rentables</b>'+(b.tronque?`<small>Sur les ${b.nRec} voitures encore détaillées dans le registre.</small>`:'');
 if(b.top.length){
  h+='<div class="gst-tab gst-top">'+ligneTab('gst-th',['Travail','Voitures','CA','Marge','Marge/h']);
  for(const t of b.top) h+=ligneTab('gst-tr',[esc(t.lib),t.n,fmt(t.ca),fmtS(t.marge),t.min?fmt(t.mH)+'/h':'—']);
  h+='</div>';}
 else h+='<small>Aucune voiture rendue sur la période.</small>';
 h+=`</div><p class="hint">Marge d'une voiture = ce qui est encaissé − coût d'achat des pièces posées. Les charges sont celles du compte du garage
 (les achats de pièces y comptent à la commande).</p>`;
 return h;}

/* prix du patron (js/66) et affluence mesurée : clients arrivés par jour, indice de prix moyen à leur arrivée */
function prixHTML(zid,b){
 const PA=typeof MWPAT!=='undefined'?MWPAT:null;if(!PA||!PA.mine(zid)) return '';
 const v=x=>String(x).replace('.',','),a=b.aff;
 let h='<div class="mw-card"><b>Prix et affluence</b>'+row('Taux horaire',`${fmt(PA.taux(zid))}/h (quartier : ${fmt(PA.tauxBase(zid))}/h)`)
  +row('Marge sur les pièces','+'+Math.round((PA.marge(zid)-1)*100)+' %')
  +row('Indice de prix actuel · affluence prévue',`${v(PA.indice(zid))} · × ${v(PA.flux(zid))}`)
  +row('Clients arrivés sur la période',a.arr?`${a.arr} (${v(a.parJour)} par jour) · indice moyen ${v(a.indice)}`:'aucun');
 return h+'<small>L\'affluence prévue tient compte des prix et des travaux acceptés (« Mon garage »).</small></div>';}

/* — registre — */
function regHTML(zid,d){
 const f=view.f,ppl=Object.keys(d.pers);
 const opt=(v,l,cur)=>`<option value="${esc(v)}"${String(cur)===String(v)?' selected':''}>${esc(l)}</option>`;
 const sel=(k,lab,opts)=>`<label>${lab} <select data-gf="${k}">${opts.map(([v,l])=>opt(v,l,f[k])).join('')}</select></label>`;
 const ck=(k,lab)=>`<label class="gst-ck"><input type="checkbox" data-gf="${k}"${f[k]?' checked':''}> ${lab}</label>`;
 const h=bandeau(d)+'<div class="gst-f">'
  +sel('per','Période',[['tout','Tout'],['jour',"Aujourd'hui"],['sem','7 jours'],['mois','30 jours'],['ex','Exercice']])
  +sel('qui','Qui',[['','Tout le monde']].concat(ppl.map(q=>[q,nomDe(d,q)])))
  +sel('cat','Travail',[['','Tous']].concat(Object.keys(CAT).map(k=>[k,CAT[k]])))
  +sel('note','Note',[['','Toutes'],['bas','1 à 2 ★'],['moyen','3 ★'],['bon','4 à 5 ★']])
  +sel('tri','Tri',[['date','Plus récentes'],['marge','Meilleure marge'],['margeAsc','Plus faible marge'],['facture','Plus grosse facture'],
   ['note','Moins bonne note'],['temps','Plus longues']])
  +ck('err','Avec erreur')+ck('retard','En retard')
  +`<label class="gst-q">Recherche <input type="search" data-gf="q" value="${esc(f.q)}" placeholder="client, plaque, modèle…"></label></div>`;
 return h+`<div id="gstList">${listHTML(zid,d)}</div>`;}
function listHTML(zid,d){
 const f=view.f,per=api.periode(zid,f.per),l=api.records(zid,Object.assign({},f,{de:per.de,a:per.a}));
 if(!l.length) return `<p class="hint">${d.reg.length?'Aucune voiture ne correspond à ces filtres.':'Aucune voiture rendue depuis le début du suivi.'}</p>`;
 const tot={ca:0,achat:0,marge:0,note:0};
 for(const x of l){tot.ca+=x.encaisse;tot.achat+=x.achat;tot.marge+=x.marge;tot.note+=x.note;}
 let h=`<p class="gst-sum">${voit(l.length)} · encaissé ${fmt(tot.ca)} · pièces ${fmt(tot.achat)} · marge ${fmtS(tot.marge)}
 · note moyenne ${nt(r2(tot.note/l.length))}</p>`;
 h+='<div class="gst-tab gst-reg">'+ligneTab('gst-th',['Date','Client · voiture','Travaux','Par','Facture','Marge','Note']);
 for(const x of l.slice(0,view.lim)){
  const tags=(errOf(x).length?' <i class="gst-bad">erreur</i>':'')+(x.retard?' <i class="gst-warn">retard</i>':'')
   +(x.garantie?' <i class="gst-warn">garantie</i>':'')
   +(x.retour?' <i class="gst-warn">'+(x.retour.statut==='fait'?'revenue':'retour '+(x.retour.statut==='abandon'?'abandonné':'prévu'))+'</i>':'');
  h+=ligneTab('gst-tr',[`J${x.d} · ${hm(x.h)}`,`<b>${esc(x.client)}</b><small>${esc(x.voiture)} · ${esc(x.plaque)}</small>`,esc(x.lib)+tags,
   esc(nomDe(d,x.qui)),fmt(x.facture),x.marge<0?`<em class="gst-bad">${fmtS(x.marge)}</em>`:fmtS(x.marge),
   '★'.repeat(x.note)+`<small class="gst-n">${x.note}/5</small>`],` data-mw="fiche:${x.n}"`);}
 h+='</div>';
 if(l.length>view.lim) h+=`<div class="mw-btns">${btn('plus',`Afficher plus (${l.length-view.lim} de plus)`,'ghost')}</div>`;
 return h;}
function ficheHTML(d,n){
 const x=d.reg.find(r=>r.n===n);if(!x) return '<p class="hint">Cette voiture n\'est plus dans le registre.</p>';
 const e=errOf(x),po=posteDe(d,x.qui);
 let h=`<div class="mw-card"><b>${esc(x.client)} · ${esc(x.voiture)}${x.an?' ('+x.an+')':''}</b>
 <small>Plaque ${esc(x.plaque)} · ${Number(x.km||0).toLocaleString('fr-FR')} km · rendue le jour ${x.d} à ${hm(x.h)}</small></div>`;
 h+='<div class="gst-2"><div class="mw-card"><b>Travail</b>'+row('Demande',esc(x.lib))+row('Type',esc(CAT[x.cat]||x.cat))
  +row('Pièces posées',esc(x.travaux.map(pn).join(', ')||'aucune'))+row('Fait par',esc(nomDe(d,x.qui))+(po?' · '+esc(PNOM(po)):''))
  +row('Temps de travail',dur(x.min))+row("Temps à l'atelier (heures d'ouverture)",dur(x.sejour))+row('Retard',x.retard?dur(x.retard):'à l\'heure')
  +(x.acc?row('Accueilli par',esc(nomDe(d,x.acc))):'')+'</div>';
 h+='<div class="mw-card"><b>Argent</b>'+row('Pièces facturées',fmt(x.pieces))+row("Main-d'œuvre facturée",fmt(x.mo))+row('Facture',fmt(x.facture))
  +row('Encaissé par le garage',fmt(x.encaisse)+(x.encaisse>x.facture?' (pourboire compris)':''))+row("Coût d'achat des pièces",'−\u00a0'+fmt(x.achat))
  +row('<b>Marge</b>',fmtS(x.marge),'gst-tot')+'</div></div>';
 h+='<div class="mw-card"><b>Client</b>'+row('Note',`${'★'.repeat(x.note)}${'☆'.repeat(5-x.note)} (${x.note}/5)`)
  +row('Erreurs',e.length?esc(e.join(' ; ')):'aucune');
 if(x.garantie) h+=row('Retour sous garantie','de la voiture n° '+x.garantie+' : travail refait gratuitement');
 const R=x.retour;
 if(R) h+=row('Retour sous garantie',R.statut==='fait'?`revenue le jour ${R.d} : ${fmt(R.cout)} de pièces et ${dur(R.min)} de travail perdus`
  :R.statut==='abandon'?`le client n'est pas revenu (jour ${R.d})`:R.statut==='encours'?'la voiture est revenue à l\'atelier':`attendue vers le jour ${R.d}`);
 return h+'</div>';}

/* — rentabilité — */
function rentHTML(zid,d){
 const k=view.perR;
 let h=bandeau(d)+perBtns('perR',k,['sem','mois','ex','emb']);
 const l=api.equipe(zid,k==='emb'?'tout':k).map(r=>k==='emb'?api.rent(zid,r.qui,'emb'):r);
 if(!l.length) return h+'<p class="hint">Personne dans l\'équipe et aucune voiture rendue sur la période : embauchez depuis l\'ordinateur du bureau.</p>';
 h+='<div class="gst-tab gst-rent">'+ligneTab('gst-th',['Personne','Voitures','CA','Coût salarial','Marge nette','CA/h','Note','Verdict']);
 for(const r of l){
  const m=r.player?r.brut:r.marge;
  h+=ligneTab('gst-tr',[`<b>${esc(r.nom)}</b><small>${esc(PNOM(r.poste))}${r.present?'':' · parti(e)'}</small>`,
   r.recep?r.estim.voitures+' accueillies':r.n,fmt(r.ca)+(r.recep?'<small>estimé</small>':''),r.player?'—':fmt(r.sal),
   m<0?`<em class="gst-bad">${fmtS(m)}</em>`:fmtS(m),r.recep||!r.s.min?'—':fmt(r.caH)+'/h',r.n?nt(r.note):'—',tagV(r.verdict)],
   ` data-mw="pers:${esc(r.qui)}"`);}
 h+=`</div><p class="hint">Marge nette = chiffre d'affaires − pièces posées (et retours sous garantie) − salaire chargé (+45 %) au prorata
 de la période. Touchez une ligne pour le détail.</p>`;
 return h;}
function persHTML(zid,d,qui){
 const k=view.perR,r=api.rent(zid,qui,k);if(!r) return '';
 const l=api.equipe(zid,k==='emb'?'tout':k),autres=l.filter(x=>x.qui!==qui&&!x.player&&!x.recep),team=teamOf(l);
 let h=perBtns('perR',k,['sem','mois','ex','emb'])+`<div class="mw-card"><b>${esc(r.nom)} · ${esc(PNOM(r.poste))}</b>
 <small>${esc(r.per.txt)} (jours ${r.per.de} à ${r.per.a})</small>${tagV(r.verdict)}<small>${esc(r.verdict.why)}</small></div>`;
 h+='<div class="gst-2"><div class="mw-card"><b>Ce qu\'il rapporte</b>';
 if(r.recep){
  const e=r.estim;
  h+=row('Clients accueillis (voitures rendues)',String(e.voitures))+row("Chiffre d'affaires de ces voitures",fmt(e.ca))
   +row('Marge de ces voitures',fmtS(e.marge))+row('Atelier plein quand un client aurait pu venir',pct(e.plein))
   +row('<b>Marge apportée (estimation)</b>',fmtS(e.apport),'gst-tot')
   +`<small>Estimation : avec un accueil, les clients arrivent environ 1,4 fois plus souvent (intervalle × 0,8 au lieu de × 1,1).
   Environ ${pct(PART_ACCUEIL)} des voitures accueillies sont donc des clients « en plus » ; on lui attribue cette part de leur marge,
   réduite du temps où l'atelier était déjà plein (aucun client de plus possible).</small>`;}
 else h+=row('Voitures rendues',String(r.n))+row("Chiffre d'affaires",fmt(r.ca))+row('Pièces posées','−\u00a0'+fmt(r.achat-r.gar))
  +(r.gar?row('Retours sous garantie (pièces)','−\u00a0'+fmt(r.gar)):'')+row('Marge brute',fmtS(r.brut));
 if(!r.player) h+=row('Coût salarial chargé (au prorata)','−\u00a0'+fmt(r.sal));
 h+=row('<b>'+(r.player?'Marge':'Marge nette')+'</b>',fmtS(r.player?r.brut:r.marge),'gst-tot');
 if(!r.player&&r.ca>0) h+=row('Rentabilité',`${pct(r.pctCA)} du CA${isFinite(r.ratio)?' · '+r2(r.ratio).toLocaleString('fr-FR')+' × son coût':''}`);
 h+=`</div><div class="mw-card"><b>${r.recep?'Accueil':'Qualité du travail'}</b>`;
 if(!r.recep) h+=row('Heures de travail sur les voitures',dur(r.s.min))+row('CA par heure de travail',r.s.min?fmt(r.caH)+'/h':'—')
  +row('Note moyenne',r.n?nt(r.note):'—')+row('Voitures avec erreur',r.n?`${r.s.err} (${pct(r.tErr)})`:'—')
  +row('Voitures en retard',r.n?`${r.s.late} (${pct(r.tLate)})`:'—');
 if(!r.player&&!r.recep) h+=row('Occupation (temps passé sur une voiture)',r.s.pres?pct(r.occ):'—');
 if(r.recep) h+=row('Présence (heures d\'ouverture)',dur(r.s.pres));
 h+='</div></div>';
 const sp=r.serie.pas;
 h+=`<div class="mw-card"><b>Évolution : marge nette par ${sp.nom}</b>${spark(r.serie)}
 <small>${derniers(sp)} (vert : gagne de l'argent, rouge : en perd ; ${esc(r.serie[0].lab)} à gauche).</small></div>`;
 if(!r.recep&&!r.player&&autres.length){
  const ligne=(o,moi)=>ligneTab('gst-tr'+(moi?' gst-moi':''),[esc(o.nom),o.n,o.s.min?fmt(o.caH)+'/h':'—',o.n?nt(o.note):'—',o.n?pct(o.tErr):'—',
   o.marge<0?`<em class="gst-bad">${fmtS(o.marge)}</em>`:fmtS(o.marge)]);
  const moy=team.caH?fmt(team.caH)+' de chiffre d\'affaires par heure de travail':'pas encore d\'heures comptées';
  h+='<div class="mw-card"><b>Comparaison avec le reste de l\'équipe</b><div class="gst-tab gst-cmp">'
   +ligneTab('gst-th',['Mécanicien','Voit.','CA/h','Note','Erreurs','Marge nette'])+ligne(r,1)+autres.map(o=>ligne(o,0)).join('')
   +`</div><small>Moyenne des mécaniciens : ${moy}.</small></div>`;}
 if(!r.recep) h+=`<div class="mw-btns">${btn('voirReg:'+qui,'Voir ses voitures dans le registre','ghost')}</div>`;
 return h;}

api.view=()=>view;
window.__mwgest=api;
return api;})();
