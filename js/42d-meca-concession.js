'use strict';
/* ───────────── Mode « Mécanicien » — CONCESSION : voitures neuves et d'occasion à acheter ─────────────
   Remplace le petit vendeur d'occasions de js/42 : un vrai catalogue fondé sur toutes les voitures de MWCARS (js/44), avec prix réalistes,
   fiche technique (puissance, couple, masse, transmission, consommation), essai, achat comptant ou à crédit auto (prêt garanti par la voiture, via la banque de js/42) et reprise de
   l'ancienne voiture. Les voitures sont aussi exposées en 3D à « Occasions du Marché » : un hall d'exposition (4 voitures neuves) et un parking
   (4 occasions), dessinés par js/45c à partir des listes de ce module.

   Données sauvegardées : MW.S.deal = {sold:[id d'annonces vendues]}. Les annonces d'occasion sont tirées au sort
   avec une graine fixe : le même parking à chaque partie, jusqu'à ce qu'une voiture soit vendue.

   ═══ API `MWDEAL` ═══
   MWDEAL.open(zone, vue)       ouvre le panneau de la concession (appelé par js/42 quand on entre dans « Occasions du Marché »)
   MWDEAL.catalog()             voitures neuves à vendre : [{id (MWCARS), prix, fiche}] (les modèles encore fabriqués)
   MWDEAL.stock()               annonces d'occasion : [{id (annonce), model, year, km, color, prix, fiche, slot (place du parking 0 à 3, ou -1)}]
   MWDEAL.hall()                les 4 voitures neuves exposées dans le hall : [{model, color}]
   MWDEAL.priceNew(car)         prix d'une voiture neuve (€) ; MWDEAL.priceUsed(car, year, km) prix d'occasion
   MWDEAL.fiche(car)            {ch, nm, mass, drive, trans, cons, consUnit, zeroCent, vmax} (texte prêt à afficher ; 0 à 100 et vitesse maxi
                                mesurés sur la physique de conduite js/40p)
   MWDEAL.buy(offre, mode)      achète une offre {kind:'neuf'|'occ', …} ; mode 'cash' | 'credit' ; renvoie {ok, raison}
   MWDEAL.trade()               valeur de reprise de la voiture actuelle (€)
   MWDEAL.testDrive(offre)      prête la voiture 3 minutes de jeu, puis rend l'ancienne
   MWDEAL.attach(slot, entry, x, z, ry)  appelé par js/45c pour chaque voiture d'occasion dessinée : permet de la retirer quand elle est vendue */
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

/* ═══════════ 2. Neuves et occasions ═══════════ */
/* neuves : les modèles encore fabriqués */
function catalog(){
 return MWCARS.list.filter(c=>c.y1>=2022).map(c=>({kind:'neuf',id:c.id,model:c.id,prix:priceNew(c),fiche:fiche(c)}))
  .sort((a,b)=>a.prix-b.prix);
}

/* générateur pseudo-aléatoire à graine (mulberry32) : même parking à chaque partie */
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

/* annonces d'occasion : 8 sur le parking (places 0 à 7) puis les arrivages suivants (sans place) */
function creerAnnonce(i){
 const r=rng(9000+i*7919),cars=MWCARS.list,c=cars[Math.floor(r()*cars.length)];
 const maxA=Math.min(ANNEE-1,c.y1),year=Math.max(c.y0,maxA-Math.floor(r()*Math.min(8,maxA-c.y0+1)));
 const km=Math.round((ANNEE-year)*(9000+r()*9000)/500)*500+Math.round(r()*8)*500;
 return {kind:'occ',id:'occ'+i,model:c.id,year,km,color:COULEURS[Math.floor(r()*COULEURS.length)],prix:priceUsed(c,year,km),fiche:fiche(c)};
}
const donnees=()=>{
 if(!MW.S) return {sold:[],arrivages:0,essai:null};
 if(!MW.S.deal) MW.S.deal={sold:[],arrivages:0,essai:null};
 return MW.S.deal;
};
/* annonces en vente : les 8 premières non vendues (les places 0 à 7 du parking gardent leur voiture d'origine, les arrivages suivants n'ont pas de place) */
function stock(){
 const d=donnees(),out=[];
 for(let i=0;out.length<8&&i<80;i++){
  if(d.sold.includes('occ'+i)) continue;
  const a=creerAnnonce(i);
  a.slot=i<4?i:-1;
  out.push(a);
 }
 return out;
}
/* parking dessiné par js/45c : toujours les 4 premières annonces, vendues ou non (on retire ensuite celles qui sont parties) */
function parking(){return Array.from({length:4},(_,i)=>creerAnnonce(i));}

/* hall d'exposition : 4 voitures neuves de gammes différentes */
function hall(){
 const ids=['polo6','e208','qashqai3','gr86'];
 return ids.map((id,i)=>({model:id,color:[0x2f5da8,0xd8d8d4,0x8a1f2c,0xe0b81c][i]}));
}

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
 MW.money(-prix,'Achat : '+nomOffre(o));
 MWC.setCar({id:'achat:'+o.id,nom:nomOffre(o),kind:MWCARS.get(o.model).kind,color:o.color!=null?o.color:0xd8d8d4,model:o.model});
 if(o.kind==='occ'){
  donnees().sold.push(o.id);
  retirer(o.id);
 }
 try{MW.emit('carBought',o);}catch(e){}
 return {ok:true};
}

/* essai : on prête la voiture, l'ancienne revient au bout de 3 minutes de jeu ou quand on rend les clés */
let essai=null;
function testDrive(o){
 if(essai) return false;
 essai={avant:MWC.getCar(),reste:180};
 MWC.setCar({id:'essai',nom:'Essai : '+nomOffre(o),kind:MWCARS.get(o.model).kind,color:o.color!=null?o.color:0xd8d8d4,model:o.model});
 say('Essai de la voiture : 3 minutes, bon trajet !','info');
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

/* ═══════════ 4. Parking 3D ═══════════ */
const places=[];   /* [{id d'annonce, entry (groupe dessiné de js/45c), x, z, ry}] */
function attach(slot,entry,x,z,ry){
 places[slot]={id:'occ'+slot,entry,x,z,ry};
 if(donnees().sold.includes('occ'+slot)) retirer('occ'+slot);
}
/* retire du décor la voiture vendue */
function retirer(id){
 const p=places.find(q=>q&&q.id===id);
 if(!p||!p.entry||p.retiree) return;
 p.retiree=true;
 try{
  const g=p.entry.g;
  g.visible=false;
  if(g.parent) g.parent.remove(g);
 }catch(e){}
}

/* ═══════════ 5. Panneau ═══════════ */
let onglet='neuf';
function ligne(o,courant){
 const f=o.fiche,nom=nomOffre(o);
 const net=Math.max(0,o.prix-trade());
 return `<div class="mw-row"><span>${esc(nom)}<br><small>${f.ch} ch · ${f.nm} Nm · ${f.mass} kg · ${esc(f.drive)} · ${esc(f.trans)} · ${f.cons} ${f.consUnit} · 0 à 100 km/h en ${f.zeroCent} s${f.vmax?' · '+f.vmax+' km/h':''}<br>`+
  `<b>${esc(fmt(o.prix))}</b>${trade()?' · reprise déduite : '+esc(fmt(net)):''}</small></span>`+
  `${btn('essai:'+o.id,'Essai','sm ghost')}${btn('cash:'+o.id,'Acheter','sm',MW.S.money<net)}${btn('credit:'+o.id,'À crédit','sm ghost')}</div>`;
}
const toutes=()=>catalog().concat(stock());
const trouver=id=>toutes().find(o=>o.id===id)||null;

function open(z,vue){
 if(vue) onglet=vue;
 const cur=carActuelle(),courant=cur?cur.nom:'';
 const liste=onglet==='neuf'?catalog():stock();
 const h=`<p>Votre voiture : <b>${esc(courant)}</b> · reprise estimée : <b>${esc(fmt(trade()))}</b>. Achat comptant, ou à crédit avec 20 % d'apport (le reste est emprunté à la banque).</p>`+
  `<div class="mw-btns">${btn('tab:neuf','Voitures neuves ('+catalog().length+')',onglet==='neuf'?'sm':'sm ghost')}${btn('tab:occ','Occasions ('+stock().length+')',onglet==='occ'?'sm':'sm ghost')}`+
  `${essai?btn('rendre','Rendre les clés de l\'essai','sm'):''}</div>`+
  `<div class="mw-card">${liste.map(o=>ligne(o)).join('')}</div>`+
  `<p class="hint">Les modèles du hall d'exposition et du parking sont visibles devant le magasin. Le crédit est remboursé chaque jour de jeu (voir la banque).</p>`;
 MW.panel(z?z.nom:'Occasions du Marché',h,{wide:true,onClick:a=>{
  if(a.startsWith('tab:')){onglet=a.slice(4);open(z);return;}
  if(a==='rendre'){rendre();open(z);return;}
  const [cmd,id]=a.split(':'),o=trouver(id);
  if(!o) return;
  if(cmd==='essai'){if(testDrive(o)) MW.closePanel();return;}
  const r=buy(o,cmd==='credit'?'credit':'cash');
  if(!r.ok) say(r.raison,'bad');
  else say('Belle voiture ! Elle vous attend devant le magasin.','good');
  open(z);
 }});
}

const api={open,catalog,stock,hall,parking,priceNew,priceUsed,fiche,buy,trade,testDrive,attach,rendre,nomOffre};
window.__mwdeal=api;
return api;
})();
