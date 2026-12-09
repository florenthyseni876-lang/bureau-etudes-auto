'use strict';
/* ──────── Mode « Mécanicien » — CONCESSIONS : voitures neuves et d'occasion à acheter ────────
   Remplace le petit vendeur d'occasions de js/42 : de vrais catalogues fondés sur les voitures de MWCARS (js/44), avec prix réalistes,
   fiche technique (puissance, couple, masse, transmission, consommation), essai, achat comptant ou à crédit auto (prêt garanti par la voiture,
   via la banque de js/42) et reprise de l'ancienne voiture.

   Plusieurs CONCESSIONS (registre CONC ci-dessous), chacune avec son enseigne, ses marques, son vendeur et ses stocks :
     · concess      Occasions du Marché (centre-ville) : toutes marques, neuf et occasion (la concession d'origine)
     · concess_rd   Vallon Automobiles · Renault Dacia (centre-ville, Avenue Centrale)
     · concess_pc   Grand Garage Central · Peugeot Citroën (centre-ville, Avenue Centrale)
     · concess2     Auto Plus · Volkswagen Audi (Les Pins, lotissement)
     · concess_bm   Prestige des Pins · BMW Mercedes-Benz (Les Pins, entrée de la zone commerciale)
     · concess_val  Occasions de Valcombe (garage de campagne : petites occasions pas chères, pas de neuf)
     · concess_sp   Sport Autos du Vallon · Alpine Porsche (le long de la RN4, en vue de l'autoroute A1)
   Les bâtiments, les voitures exposées (hall, exposition, parking des occasions), le vendeur 3D et les icônes de carte sont dessinés par
   js/45k à partir des listes de ce module ; les zones (lieux de la carte) y sont aussi déclarées.

   Occasions : chaque concession a sa fenêtre d'annonces tirées au sort avec sa graine. Le jour J, ce sont les annonces k = 2(J−1) … 2(J−1)+n−1 :
   chaque matin deux voitures arrivent et les deux plus anciennes partent. L'annonce k occupe la place (k mod n) du parking (dessinée si
   elle est inférieure au nombre de places P). Une voiture vendue quitte le parking tout de suite.

   Données sauvegardées : MW.S.deal = {sold:[id d'annonces vendues]} (toutes concessions).

   ═══ API `MWDEAL` (aussi `window.__mwdeal`) ═══ — c = id de concession (ou zone), 'concess' par défaut
   MWDEAL.list()                les concessions [{id, nom, court, marques, neuf, occ:{n, P, …}, vendeur:{nom, fem}, couleurs}]
   MWDEAL.get(c)                une concession (par id de concession ou de zone), null sinon
   MWDEAL.open(zone, vue)       ouvre le panneau de la concession de cette zone (appelé par la porte de la zone, js/42) ; vue 'neuf' | 'occ'
   MWDEAL.catalog(c)            voitures neuves à vendre : [{kind:'neuf', id (MWCARS), model, prix, fiche, conc}] (marques de l'enseigne)
   MWDEAL.stock(c)              annonces d'occasion du jour : [{kind:'occ', id (annonce), model, year, km, color, prix, fiche, slot, conc}]
   MWDEAL.parking(c)            les P places du parking des occasions : annonce ou null (place vide : voiture vendue)
   MWDEAL.hall(c) / expo(c)     voitures neuves exposées dans le hall / dehors : [{model, color}]
   MWDEAL.priceNew(car)         prix d'une voiture neuve (€) ; MWDEAL.priceUsed(car, year, km) prix d'occasion
   MWDEAL.fiche(car)            {ch, nm, mass, drive, trans, cons, consUnit, zeroCent, vmax} (texte prêt à afficher ; 0 à 100 et vitesse maxi
                                mesurés sur la physique de conduite js/40p)
   MWDEAL.buy(offre, mode)      achète une offre {kind:'neuf'|'occ', conc, …} ; mode 'cash' | 'credit' ; renvoie {ok, raison, livraison}.
                                La voiture achetée est livrée sur le parking de la concession (place de livraison, voir MWDEAL.livraison)
   MWDEAL.trade()               valeur de reprise de la voiture actuelle (€)
   MWDEAL.testDrive(offre)      prête la voiture 3 minutes de jeu (livrée sur le parking), puis rend l'ancienne ; MWDEAL.rendre() rend les clés
   MWDEAL.livraison             {id de concession: {x, z, ry}} places de livraison (remplies par js/45k)
   MWDEAL.guider(c)             pose le repère de guidage sur la concession
   Événement MW 'dealStock' (id de concession) : une occasion vendue ou un nouveau jour ; js/45k met à jour le parking 3D. */
const MWDEAL=(()=>{
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const fmt=x=>MW.fmt(x);
const say=(t,g)=>{try{MW.toast(t,g);}catch(e){}};
const btn=(a,l,cls,dis)=>`<button type="button" class="btn${cls?' '+cls:''}" data-mw="${a}"${dis?' disabled':''}>${l}</button>`;
const ANNEE=2025;

/* ═══════════ 1. Prix et fiches ═══════════ */
/* coefficient de gamme : une citadine populaire coûte moins qu'une berline premium à puissance égale */
const GAMME={pop:.9,gen:1,prem:1.35,sport:1.5};
const DRIVE={fwd:'Traction',rwd:'Propulsion',awd:'4x4 (transmission intégrale)'};
const BOITE={man:'Manuelle',auto:'Automatique',dct:'Double embrayage',ev:'Réducteur unique (électrique)'};

/* prix catalogue neuf (€) : formule simple en puissance et masse, majorée pour l'électrique et les supercars, arrondie à 100 € */
function priceNew(car){
 car=MWCARS.get(car);
 let p=6000+85*car.eng.ch+4*car.mass;
 p*=GAMME[car.cat]||1;
 if(car.ev) p+=7000;
 if(car.eng.ch>500) p*=2.2;
 if(car.L>5) p*=1.45;   /* limousines de luxe */
 return Math.round(p/100)*100;
}

/* valeur d'occasion : −12 % par an, moins l'usure kilométrique, jamais sous 12 % du neuf */
function priceUsed(car,year,km){
 car=MWCARS.get(car);
 const age=Math.max(0,ANNEE-year),v=priceNew(car)*Math.pow(.88,age)*(1-km/420000);
 return Math.max(Math.round(priceNew(car)*.12/50)*50,Math.round(v/50)*50);
}

const PERF={};
function perfModele(id){
 if(typeof MWPHYS==='undefined'||!MWPHYS.performances) return null;
 if(!PERF[id]){try{PERF[id]=MWPHYS.performances(MWPHYS.specModele(id));}catch(e){return null;}}
 return PERF[id];}

/* consommation : litres aux 100 km (ou kWh/100 km pour une électrique) estimés d'après la masse et la puissance */
function fiche(car){
 car=MWCARS.get(car);
 const e=car.eng,ch=e.ch;
 const cons=car.ev?11+car.mass*.0042:clamp(2.6+car.mass*.0021+ch*.011-(e.diesel?.9:0),3.4,15);
 /* [conduite] 0 à 100 et vitesse maxi mesurés sur la physique de conduite (js/40p + js/40m), la même qu'au volant */
 const perf=perfModele(car.id),zero=perf?perf.t100:clamp(1.52*Math.pow(car.mass/ch,.834),2.6,20);
 return {ch,nm:e.nm,mass:car.mass,drive:DRIVE[car.drive]||'Traction',trans:BOITE[car.gb]||'Manuelle',
  cons:(Math.round(cons*10)/10).toString().replace('.',','),consUnit:car.ev?'kWh/100 km':'l/100 km',
  zeroCent:(Math.round(zero*10)/10).toString().replace('.',','),vmax:perf?Math.round(perf.vmax):null,carb:car.ev?'Électrique':e.diesel?'Diesel':'Essence'};
}

/* ═══════════ 2. Les concessions ═══════════ */
/* marques : null = toutes ; neuf : vend du neuf (modèles encore fabriqués en 2022 et après) ; occ : n annonces par jour, P places dessinées,
   mode 'libre' (tout âge, comme l'ancien vendeur) ou 'recent' (âge entre age[0] et age[1] ans), prixMax (€), km (multiplicateur d'usure) */
const CONC=[
 {id:'concess',nom:'Occasions du Marché',court:'Occasions du Marché',marques:null,neuf:true,graine:9000,
  occ:{n:8,P:4,mode:'libre'},vendeur:{nom:'Patrick Roux',fem:false},couleurs:{fond:'#6a2a90',texte:'#ffffff'},
  hall:[['polo6',0x2f5da8],['e208',0xd8d8d4],['qashqai3',0x8a1f2c],['gr86',0xe0b81c]],expo:[]},
 {id:'concess_rd',nom:'Vallon Automobiles · Renault Dacia',court:'Renault Dacia',marques:['Renault','Dacia'],neuf:true,graine:11003,
  occ:{n:8,P:5,mode:'recent',age:[1,7]},vendeur:{nom:'Sophie Marchand',fem:true},couleurs:{fond:'#f2c200',texte:'#1c1c1c',bande:0x2a2c30},
  hall:[['clio5',0xe8a020],['captur2',0xe9e9e4],['spring',0x3a7a9a]],expo:[['duster2',0x3a6a3a],['jogger',0x8a8f98],['zoe',0x2a4a8a],['logan3',0xd4d4d0]]},
 {id:'concess_pc',nom:'Grand Garage Central · Peugeot Citroën',court:'Peugeot Citroën',marques:['Peugeot','Citroën'],neuf:true,graine:12007,
  occ:{n:8,P:5,mode:'recent',age:[1,7]},vendeur:{nom:'Karim Benali',fem:false},couleurs:{fond:'#16285a',texte:'#ffffff',bande:0x16285a},
  hall:[['e208',0xd8a020],['p508',0x202428],['p3008',0x9a2a2a]],expo:[['p2008',0x2a5a9a],['c3',0xc02a2a],['berlingo3',0xe0e0e0],['p301',0x8a8f98]]},
 {id:'concess2',nom:'Auto Plus · Volkswagen Audi',court:'Volkswagen Audi',marques:['Volkswagen','Audi'],neuf:true,graine:13001,
  occ:{n:8,P:5,mode:'recent',age:[1,7]},vendeur:{nom:'Julie Lefèvre',fem:true},couleurs:{fond:'#13305e',texte:'#ffffff',bande:0x2a2c30},
  hall:[['a3_8y',0xd8d8d4],['tiguan2',0x2a4a7a],['a6c8',0x202428]],expo:[['polo6',0xc02a2a],['passat8sw',0x8a8f98],['a4b9',0xe0e0e0],['rs3',0x3a6a9a]]},
 {id:'concess_bm',nom:'Prestige des Pins · BMW Mercedes-Benz',court:'BMW Mercedes',marques:['BMW','Mercedes-Benz'],neuf:true,graine:14009,
  occ:{n:8,P:5,mode:'recent',age:[1,6]},vendeur:{nom:'Antoine de Vries',fem:false},couleurs:{fond:'#1c1e22',texte:'#e8e8ea',bande:0x1c1e22},
  hall:[['bmw320d',0x2a4a8a],['classe_e',0xd8d8d4],['m3g80',0x5a8a3a]],
  expo:[['classea',0xe0e0e0],['bmw520dt',0x202428],['classe_e_break',0x8a8f98],['serie7',0x1a1a1e]]},
 {id:'concess_val',nom:'Occasions de Valcombe',court:'Occasions Valcombe',marques:null,neuf:false,graine:15013,
  occ:{n:9,P:7,mode:'recent',age:[9,22],prixMax:7000,km:1.35},vendeur:{nom:'Marcel Bonnet',fem:false},couleurs:{fond:'#2f6a32',texte:'#fff6d0'},
  hall:[],expo:[]},
 {id:'concess_sp',nom:'Sport Autos du Vallon · Alpine Porsche',court:'Alpine Porsche',marques:['Alpine','Porsche'],neuf:true,graine:16001,
  occ:{n:6,P:4,mode:'recent',age:[1,8]},vendeur:{nom:'Léa Castelli',fem:true},couleurs:{fond:'#0e1014',texte:'#ffffff',bande:0x1d4fa0},
  hall:[['a110',0x1d4fa0],['p911',0xe0e0e0],['cayman',0xd8a020]],expo:[['a110',0xe8e8e4],['p911',0x202428],['cayman',0xc02a2a]]}];
const byId={};for(const c of CONC) byId[c.id]=c;
const conc=c=>c&&typeof c==='object'?(byId[c.id]||byId[c.conc]||byId.concess):byId[c]||byId.concess;
const deMarque=(c,car)=>!c.marques||c.marques.includes(car.mk);

/* neuves : les modèles des marques de l'enseigne encore fabriqués */
function catalog(c){
 c=conc(c);
 if(!c.neuf) return [];
 return MWCARS.list.filter(car=>car.y1>=2022&&deMarque(c,car)).map(car=>({kind:'neuf',id:car.id,model:car.id,prix:priceNew(car),fiche:fiche(car),conc:c.id}))
  .sort((a,b)=>a.prix-b.prix);
}

/* générateur pseudo-aléatoire à graine (mulberry32) : même annonce k d'une partie à l'autre */
function rng(seed){
 let a=seed>>>0;
 return ()=>{
  a=(a+0x6D2B79F5)>>>0;
  let t=Math.imul(a^a>>>15,1|a);
  t=t+Math.imul(t^t>>>7,61|t)^t;
  return((t^t>>>14)>>>0)/4294967296;
 };
}
const COULEURS=[0xc02a2a,0x2a4a8a,0xe0e0e0,0x202428,0x3a7a4a,0xd8a020,0x8a8f98,0x6a2a5a,0xd4d4d0,0x7a7f88];
const idAnnonce=(c,k)=>c.id==='concess'?'occ'+k:c.id+'-'+k;

/* annonce d'occasion numéro k d'une concession (déterministe : graine de la concession + k) */
function creerAnnonce(c,k){
 const o=c.occ,r=rng(c.graine+k*7919),pool=MWCARS.list.filter(car=>deMarque(c,car));
 let best=null;
 for(let essai=0;essai<14&&pool.length;essai++){
  const car=pool[Math.floor(r()*pool.length)];
  let year;
  if(o.mode==='libre'){
   const maxA=Math.min(ANNEE-1,car.y1);
   year=Math.max(car.y0,maxA-Math.floor(r()*Math.min(8,maxA-car.y0+1)));
  }else{
   const y0=Math.max(car.y0,ANNEE-o.age[1]),y1=Math.min(car.y1,ANNEE-o.age[0]);
   if(y1<y0) continue;
   year=y1-Math.floor(r()*(y1-y0+1));
  }
  const km=Math.round(((ANNEE-year)*(9000+r()*9000)*(o.km||1))/500)*500+Math.round(r()*8)*500;
  const color=COULEURS[Math.floor(r()*COULEURS.length)];
  const a={kind:'occ',id:idAnnonce(c,k),k,model:car.id,year,km,color,prix:priceUsed(car,year,km),conc:c.id};
  if(!best||a.prix<best.prix) best=a;
  if(!o.prixMax||a.prix<=o.prixMax) {best=a;break;}
 }
 return best;
}
const donnees=()=>{
 if(!MW.S) return {sold:[],arrivages:0,essai:null};
 if(!MW.S.deal) MW.S.deal={sold:[],arrivages:0,essai:null};
 return MW.S.deal;
};
/* première annonce du jour : deux arrivées par jour */
const debut=()=>2*Math.max(0,((MW.S&&MW.S.day)||1)-1);
const CACHE=new Map();
/* copie de l'annonce ; sa fiche (0 à 100 mesuré sur la physique, ≈ 15 ms la première fois par modèle) n'est calculée qu'à la lecture */
function annonce(c,k){const key=c.id+':'+k;let a=CACHE.get(key);if(a===undefined){a=creerAnnonce(c,k);CACHE.set(key,a);}if(!a) return null;
 const o=Object.assign({},a);Object.defineProperty(o,'fiche',{get:()=>fiche(o.model),enumerable:true,configurable:true});return o;}
/* annonces en vente aujourd'hui (les n de la fenêtre du jour, moins celles déjà vendues) */
function stock(c){
 c=conc(c);
 const d=donnees(),k0=debut(),out=[];
 for(let k=k0;k<k0+c.occ.n;k++){
  if(d.sold.includes(idAnnonce(c,k))) continue;
  const a=annonce(c,k);
  if(!a) continue;
  const p=k%c.occ.n;a.slot=p<c.occ.P?p:-1;
  out.push(a);
 }
 return out;
}
/* places du parking dessinées par js/45k : la place p accueille l'annonce du jour dont k mod n = p (null si elle est vendue) */
function parking(c){
 c=conc(c);
 const d=donnees(),k0=debut(),out=new Array(c.occ.P).fill(null);
 for(let k=k0;k<k0+c.occ.n;k++){
  const p=k%c.occ.n;
  if(p>=c.occ.P||d.sold.includes(idAnnonce(c,k))) continue;
  const a=annonce(c,k);
  if(a){a.slot=p;out[p]=a;}
 }
 return out;
}
const vitrine=l=>l.map(([model,color])=>({model,color}));
const hall=c=>vitrine(conc(c).hall);
const expo=c=>vitrine(conc(c).expo);
MW.on('day',()=>{for(const c of CONC) try{MW.emit('dealStock',c.id);}catch(e){}});

/* ═══════════ 3. Reprise, achat, crédit ═══════════ */
function carActuelle(){return typeof MWC!=='undefined'?MWC.getCar():null;}
/* reprise : 80 % de la valeur d'occasion estimée ; la vieille voiture de départ vaut 600 € */
function trade(){
 const cur=carActuelle();
 if(!cur||cur.id==='vieille') return 600;
 const car=MWCARS.get(cur.model);
 if(!car) return 0;
 return Math.round(priceUsed(car,Math.max(car.y0,ANNEE-5),60000)*.8/50)*50;
}
const nomOffre=o=>{
 const c=MWCARS.get(o.model);
 return `${c.mk} ${MWCARS.fullName(c)} ${c.eng.nom}`+(o.kind==='occ'?` · ${o.year} · ${typeof nf==='function'?nf(o.km):o.km} km`:' · neuve');
};
/* places de livraison sur le parking de chaque concession (remplies par js/45k) */
const livraison={};
/* la voiture (achetée ou d'essai) attend le joueur sur la place de livraison de la concession, s'il est à pied */
function livrer(cid){
 const p=livraison[cid];
 if(!p||!MW.S||!MW.S.car) return null;
 try{if(MW.player&&MW.player().inCar) return null;}catch(e){}
 MW.S.car.x=p.x;MW.S.car.z=p.z;MW.S.car.ry=p.ry;
 return {x:p.x,z:p.z,ry:p.ry};
}

/* achat : mode 'cash' (tout de suite) ou 'credit' (20 % d'apport, le reste emprunté à la banque, remboursé chaque jour) */
function buy(o,mode,garder){
 const net=Math.max(0,o.prix-trade());
 const prix=garder?o.prix:net;
 if(mode==='credit'){
  const apport=Math.round(prix*.2),emprunt=prix-apport;
  if(MW.S.money<apport) return {ok:false,raison:'Apport insuffisant'};
  /* crédit auto garanti par la voiture : hors plafond de prêt personnel (comme le crédit immobilier), sur 18 mois de jeu */
  if(!MWC.takeLoan(emprunt,540,true)) return {ok:false,raison:'La banque refuse ce prêt'};
 }else if(MW.S.money<prix) return {ok:false,raison:'Pas assez d\'argent'};
 if(garder){
  if(!(MWI&&MWI.parkFree&&MWI.parkFree()>0)||!MWI.parkAdd(MWC.getCar())) return {ok:false,raison:'Aucune place dans vos garages'};
 }
 const c=conc(o.conc);
 MW.money(-prix,'Achat : '+nomOffre(o));
 MWC.setCar({id:'achat:'+o.id,nom:nomOffre(o),kind:MWCARS.get(o.model).kind,color:o.color!=null?o.color:0xd8d8d4,model:o.model});
 if(o.kind==='occ'){
  donnees().sold.push(o.id);
  try{MW.emit('dealStock',c.id);}catch(e){}
 }
 const liv=livrer(c.id);
 try{MW.emit('carBought',o);}catch(e){}
 return {ok:true,livraison:liv};
}

/* essai : on prête la voiture, l'ancienne revient au bout de 3 minutes de jeu ou quand on rend les clés */
let essai=null;
function testDrive(o){
 if(essai) return false;
 essai={avant:MWC.getCar(),reste:180};
 MWC.setCar({id:'essai',nom:'Essai : '+nomOffre(o),kind:MWCARS.get(o.model).kind,color:o.color!=null?o.color:0xd8d8d4,model:o.model});
 livrer(conc(o.conc).id);
 say('Essai de la voiture : 3 minutes, bon trajet ! Elle vous attend sur le parking.','info');
 return true;
}
function rendre(){
 if(!essai) return;
 const a=essai.avant;
 essai=null;
 MWC.setCar(a);
 say('Vous rendez les clés : votre voiture est de retour.','info');
}
MW.on('tick',dt=>{
 if(!essai||MW.paused) return;
 essai.reste-=dt;
 if(essai.reste<=0) rendre();
});

/* ═══════════ 4. Panneau ═══════════ */
let onglet='neuf';
function ligne(o){
 const f=o.fiche,nom=nomOffre(o);
 const net=Math.max(0,o.prix-trade());
 return `<div class="mw-row"><span>${esc(nom)}<br><small>${f.ch} ch · ${f.nm} Nm · ${f.mass} kg · ${esc(f.drive)} · ${esc(f.trans)} · `+
  `${f.cons} ${f.consUnit} · 0 à 100 km/h en ${f.zeroCent} s${f.vmax?' · '+f.vmax+' km/h':''}<br>`+
  `<b>${esc(fmt(o.prix))}</b>${trade()?' · reprise déduite : '+esc(fmt(net)):''}</small></span>`+
  `${btn('essai:'+o.id,'Essai','sm ghost')}${btn('cash:'+o.id,'Acheter','sm',MW.S.money<net)}${btn('credit:'+o.id,'À crédit','sm ghost')}</div>`;
}
const accueil=c=>{
 const v=c.vendeur,role=v.fem?'conseillère commerciale':'conseiller commercial';
 if(c.id==='concess_val') return `« Bonjour ! Moi c'est ${v.nom}. Ici, que des occasions pas chères, révisées à l'atelier. `+
  'Faites le tour, je ne bouge pas. »';
 return `« Bonjour et bienvenue ! Je suis ${v.nom}, ${role}${c.marques?' '+c.marques.join(' et '):''}. Une voiture neuve, une occasion, un essai ? »`;
};
const vus={};
function open(z,vue){
 const c=conc(z?z.id:'concess');
 if(vue) onglet=vue;
 if(!c.neuf) onglet='occ';
 const cur=carActuelle(),courant=cur?cur.nom:'';
 const neufs=catalog(c),occs=stock(c),liste=onglet==='neuf'?neufs:occs;
 const h=`<p class="mw-vendeur"><b>${esc(c.vendeur.nom)}</b> ${esc(accueil(c))}</p>`+
  `<p>Votre voiture : <b>${esc(courant)}</b> · reprise estimée : <b>${esc(fmt(trade()))}</b>. `+
  'Achat comptant, ou à crédit avec 20 % d\'apport (le reste est emprunté à la banque).</p>'+
  `<div class="mw-btns">${c.neuf?btn('tab:neuf','Voitures neuves ('+neufs.length+')',onglet==='neuf'?'sm':'sm ghost'):''}`+
  `${btn('tab:occ','Occasions ('+occs.length+')',onglet==='occ'?'sm':'sm ghost')}`+
  `${essai?btn('rendre','Rendre les clés de l\'essai','sm'):''}</div>`+
  `<div class="mw-card">${liste.length?liste.map(o=>ligne(o)).join(''):'<p>Plus rien pour aujourd\'hui : de nouvelles voitures arrivent chaque matin.</p>'}`+
  '</div>'+
  '<p class="hint">Les voitures exposées sont visibles sur le parking et dans le hall. Les occasions changent chaque jour. '+
  'La voiture achetée vous attend sur la place de livraison. Le crédit est remboursé chaque jour de jeu (voir la banque).</p>';
 vus[c.id]=true;
 MW.panel(z?z.nom:c.nom,h,{wide:true,onClick:a=>{
  if(a.startsWith('tab:')){onglet=a.slice(4);open(z);return;}
  if(a==='rendre'){rendre();open(z);return;}
  const i=a.indexOf(':'),cmd=a.slice(0,i),id=a.slice(i+1),o=neufs.concat(stock(c)).find(q=>q.id===id);
  if(!o) return;
  if(cmd==='essai'){if(testDrive(o)) MW.closePanel();return;}
  const r=buy(o,cmd==='credit'?'credit':'cash');
  if(!r.ok) say(r.raison,'bad');
  else say(r.livraison?'Belle voiture ! Elle vous attend sur la place de livraison, devant la concession.':'Belle voiture ! Félicitations.','good');
  open(z);
 }});
}
/* repère de guidage sur une concession */
function guider(c){
 c=conc(c);
 const z=MW.zone&&MW.zone(c.id);
 if(!z) return false;
 MW.setMarker(c.id,z.nom);
 return true;
}
/* les portes des concessions ouvrent leur panneau (la porte d'origine, 'concess', est réglée par js/42) */
MW.on('start',()=>{for(const c of CONC) if(c.id!=='concess') MW.setDoor(c.id,z=>open(z));});

const api={list:()=>CONC.slice(),get:c=>c&&(byId[c]||byId[c.id])||null,open,catalog,stock,parking,hall,expo,priceNew,priceUsed,fiche,buy,trade,
 testDrive,rendre,nomOffre,livraison,guider};
window.__mwdeal=api;
return api;
})();
