'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Concessions (js/42d, js/45k). « Occasions du Marché » : catalogue complet de voitures neuves et d'occasion (citadines, compactes, breaks, berlines
// du bas au haut de gamme, SUV, sportives, utilitaires, électriques) avec prix réalistes et fiches ; achat comptant et à crédit, reprise de
// l'ancienne voiture, essai ; hall d'exposition et parking d'occasions dessinés devant le magasin.
// Concessions de marque (Renault Dacia, Peugeot Citroën, Volkswagen Audi, BMW Mercedes, Alpine Porsche) et garage d'occasions de campagne :
// chacune existe sur la carte et en 3D (hall, exposition, parking, vendeur), son catalogue correspond à son enseigne, ses occasions changent
// avec les jours, on y achète et la voiture achetée est livrée sur son parking ; on peut la choisir comme destination de guidage.
module.exports = async function mecaConcession(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await page.evaluate(() => { try { localStorage.removeItem('bea.meca.v1'); } catch (e) {} });
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && window.__mw.S && typeof MWDEAL !== 'undefined' && typeof MWC !== 'undefined', null, { timeout: 15000 });
  await attendre(500);

  // 1. catalogue : variété des types et des gammes, prix et fiches cohérents
  const cat = await page.evaluate(() => {
    const neuf = MWDEAL.catalog(), occ = MWDEAL.stock(), tout = MWCARS.list, corps = new Set(tout.map(c => c.body));
    const mauvais = [];
    for (const o of neuf.concat(occ)) {
      const f = o.fiche;
      if (!(o.prix >= 800 && o.prix < 400000)) mauvais.push(`${o.id} prix ${o.prix}`);
      if (![f.ch, f.nm, f.mass].every(x => x > 0) || !/^\d+,?\d*$/.test(f.cons) || !f.drive || !f.trans) mauvais.push(`${o.id} fiche`);
    }
    const prix = id => MWDEAL.priceNew(id);
    return {
      neufs: neuf.length, occ: occ.length, corps: [...corps].sort().join(','), voitures: tout.length, mauvais,
      gamme: [prix('p301'), prix('passat8'), prix('bmw520d'), prix('serie7')], break: ['classe_e_break', 'bmw520dt', 'passat8sw'].every(id => MWCARS.get(id)),
      hall: MWDEAL.hall().length, parking: MWDEAL.parking().length,
    };
  });
  verifier(cat.voitures >= 60, `catalogue trop petit (${cat.voitures} voitures)`);
  verifier(cat.neufs >= 15 && cat.occ >= 8, `pas assez d'offres (${cat.neufs} neuves, ${cat.occ} occasions)`);
  for (const c of ['hatch', 'mini', 'sedan', 'wagon', 'suv', 'van', 'coupe']) verifier(cat.corps.includes(c), `aucune carrosserie « ${c} » au catalogue`);
  verifier(!cat.mauvais.length, `offres incohérentes : ${cat.mauvais.slice(0, 4).join(' | ')}`);
  verifier(cat.gamme[0] < cat.gamme[1] && cat.gamme[1] < cat.gamme[2] && cat.gamme[2] < cat.gamme[3], `les berlines ne forment pas une gamme de prix : ${cat.gamme}`);
  verifier(cat.break && cat.hall === 4 && cat.parking === 4, 'breaks, hall ou parking absents');

  // 2. le panneau s'ouvre devant le magasin, avec onglets
  await page.evaluate(() => { const z = __mw.zone('concess'), p = z.accueil || z.porte; __mw.teleport(p.x + 1.3, p.z, -Math.PI / 2); });
  await attendre(400);
  await page.keyboard.press('e');
  await attendreVisible(page, '.mw-pn', "E devant la concession n'ouvre pas de panneau");
  const n1 = await page.evaluate(() => document.querySelectorAll('.mw-pb .mw-row').length);
  verifier(n1 >= 15, `le panneau liste ${n1} voitures neuves seulement`);
  await cliquer(page, '[data-mw="tab:occ"]', "onglet « Occasions » absent");
  const n2 = await page.evaluate(() => document.querySelectorAll('.mw-pb .mw-row').length);
  verifier(n2 >= 8, `le panneau liste ${n2} occasions seulement`);
  await page.evaluate(() => __mw.closePanel());

  // 3. achat comptant d'une occasion avec reprise de la vieille voiture
  const a = await page.evaluate(() => {
    MW.S.money = 100000;
    const o = MWDEAL.stock()[0], avant = MW.S.money, net = Math.max(0, o.prix - MWDEAL.trade());
    const r = MWDEAL.buy(o, 'cash');
    return { ok: r.ok, paye: Math.round(avant - MW.S.money), net, model: MWC.getCar().model, attendu: o.model, vendu: !MWDEAL.stock().some(x => x.id === o.id) };
  });
  verifier(a.ok && a.paye === a.net && a.model === a.attendu && a.vendu, `achat comptant incorrect : ${JSON.stringify(a)}`);

  // 4. achat à crédit : apport de 20 %, le reste est un prêt de la banque ; refus si l'argent manque
  const b = await page.evaluate(() => {
    MW.S.money = 60000;
    const o = MWDEAL.catalog().find(x => x.prix < 30000), dette0 = MWC.owed();
    const r = MWDEAL.buy(o, 'credit');
    return { ok: r.ok, dette: Math.round(MWC.owed() - dette0), prix: o.prix, model: MWC.getCar().model, attendu: o.model, raison: r.raison };
  });
  verifier(b.ok && b.dette > 1000 && b.dette < b.prix && b.model === b.attendu, `achat à crédit incorrect : ${JSON.stringify(b)}`);
  const c = await page.evaluate(() => { MW.S.money = 10; return MWDEAL.buy(MWDEAL.catalog()[5], 'cash').ok; });
  verifier(c === false, "l'achat sans argent n'est pas refusé");

  // 5. essai : la voiture change, puis l'ancienne revient quand on rend les clés
  const e = await page.evaluate(() => {
    const avant = MWC.getCar().model, o = MWDEAL.catalog()[3], ok = MWDEAL.testDrive(o), pendant = MWC.getCar().model;
    MWDEAL.rendre();
    return { ok, avant, pendant, apres: MWC.getCar().model, attendu: o.model };
  });
  verifier(e.ok && e.pendant === e.attendu && e.apres === e.avant, `essai incorrect : ${JSON.stringify(e)}`);

  // 6. 3D : le parking et le hall ont des voitures cuites dans le décor
  const d = await page.evaluate(() => ({ interact: (window.__mw.interacts ? window.__mw.interacts().length : -1) }));
  verifier(d.interact !== 0, 'aucun point d\'interaction à la concession');
  // 7. les concessions de marque : registre, zones, catalogues conformes à l'enseigne, stocks différents
  const reg = await page.evaluate(() => {
    const attendu = { concess_rd: ['Renault', 'Dacia'], concess_pc: ['Peugeot', 'Citroën'], concess2: ['Volkswagen', 'Audi'],
      concess_bm: ['BMW', 'Mercedes-Benz'], concess_sp: ['Alpine', 'Porsche'] };
    const r = { ids: MWDEAL.list().map(c => c.id), absentes: [], mauvais: [], vides: [], val: null, communs: 0 };
    for (const id of Object.keys(attendu).concat(['concess_val'])) if (!__mw.zone(id) || !MWDEAL.get(id)) r.absentes.push(id);
    for (const [id, mk] of Object.entries(attendu)) {
      const neuf = MWDEAL.catalog(id), occ = MWDEAL.stock(id);
      if (neuf.length < 3 || occ.length < 4) r.vides.push(`${id} ${neuf.length}/${occ.length}`);
      for (const o of neuf.concat(occ, MWDEAL.hall(id), MWDEAL.expo(id))) if (!mk.includes(MWCARS.get(o.model).mk)) r.mauvais.push(`${id}:${o.model}`);
      for (const o of occ) if (o.conc !== id || !(o.prix > 0)) r.mauvais.push(`${id}:${o.id}`);
    }
    const v = MWDEAL.get('concess_val');
    r.val = { neuf: MWDEAL.catalog('concess_val').length, occ: MWDEAL.stock('concess_val').length,
      max: Math.max(...MWDEAL.stock('concess_val').map(o => o.prix)), plafond: v.occ.prixMax, ages: MWDEAL.stock('concess_val').map(o => 2025 - o.year) };
    const a = new Set(MWDEAL.catalog('concess_rd').map(o => o.model));
    r.communs = MWDEAL.catalog('concess_bm').filter(o => a.has(o.model)).length;
    return r;
  });
  verifier(!reg.absentes.length, 'concessions absentes : ' + reg.absentes.join(', '));
  verifier(!reg.vides.length, 'catalogue trop maigre : ' + reg.vides.join(', '));
  verifier(!reg.mauvais.length, 'voitures hors enseigne : ' + reg.mauvais.slice(0, 6).join(', '));
  verifier(reg.communs === 0, 'Renault Dacia et BMW Mercedes vendent les mêmes voitures neuves');
  verifier(reg.val.neuf === 0 && reg.val.occ >= 6 && reg.val.max <= reg.val.plafond && reg.val.ages.every(x => x >= 9),
    'garage de campagne : il doit vendre des occasions anciennes et pas chères ' + JSON.stringify(reg.val));

  // 8. les occasions changent avec les jours : chaque matin deux arrivées, deux départs
  const jours = await page.evaluate(() => {
    const j0 = __mw.S.day, ids = () => MWDEAL.stock('concess_pc').map(o => o.id);
    __mw.S.day = 3; const a = ids(); __mw.S.day = 4; const b = ids(); __mw.S.day = j0;
    return { a, b, gardees: a.filter(x => b.includes(x)).length, nouvelles: b.filter(x => !a.includes(x)).length };
  });
  verifier(jours.gardees >= 4 && jours.nouvelles >= 1, `le stock d'occasions ne change pas d'un jour à l'autre : ${JSON.stringify(jours)}`);

  // 9. en 3D : hall, exposition, parking des occasions et vendeur pour chaque concession
  const d3 = await page.evaluate(() => {
    const out = {};
    for (const id of ['concess_rd', 'concess_pc', 'concess2', 'concess_bm', 'concess_val', 'concess_sp']) {
      const L = MWK.lot(id);
      __mwr.ensure(L.porte.x, L.porte.z, true);
      const e = MWK.etat(id), attendu = MWDEAL.hall(id).length + MWDEAL.expo(id).length, occ = MWDEAL.parking(id).filter(Boolean).length;
      out[id] = { ok: e.construit && e.vendeur && e.neuves === attendu && e.occasions === occ && e.places === MWDEAL.get(id).occ.P, e, attendu, occ };
    }
    return out;
  });
  const mal3d = Object.entries(d3).filter(([, v]) => !v.ok);
  verifier(!mal3d.length, 'concessions incomplètes en 3D : ' + JSON.stringify(mal3d).slice(0, 400));

  // 10. le panneau d'une concession de marque s'ouvre à sa porte : accueil du vendeur, voitures de l'enseigne
  await page.evaluate(() => { const z = __mw.zone('concess_bm'); __mw.teleport(z.porte.x, z.porte.z, 0); __mwr.ensure(z.porte.x, z.porte.z, true); });
  await attendre(400);
  await page.keyboard.press('e');
  await attendreVisible(page, '.mw-pn', "E devant la concession BMW Mercedes n'ouvre pas de panneau");
  const pan = await page.evaluate(() => ({ titre: document.querySelector('.mw-pn').textContent.includes('BMW'), vendeur: !!document.querySelector('.mw-pb .mw-vendeur'),
    lignes: document.querySelectorAll('.mw-pb .mw-row').length, attendu: MWDEAL.catalog('concess_bm').length }));
  verifier(pan.titre && pan.vendeur && pan.lignes === pan.attendu, `panneau de la concession BMW Mercedes : ${JSON.stringify(pan)}`);
  await page.evaluate(() => __mw.closePanel());

  // 11. achat d'une occasion chez Volkswagen Audi : payée, livrée sur le parking de la concession, retirée du parking 3D
  const liv = await page.evaluate(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    const z = __mw.zone('concess2'), L = MWK.lot('concess2');
    __mw.teleport(z.porte.x, z.porte.z, 0); __mwr.ensure(z.porte.x, z.porte.z, true);
    MW.S.money = 200000;
    const o = MWDEAL.stock('concess2').find(a => a.slot >= 0), avant = MW.S.money, occ0 = MWK.etat('concess2').occasions;
    const r = MWDEAL.buy(o, 'cash');
    await att(300);
    __mwr.ensure(z.porte.x, z.porte.z, true);   // le parking est refait par les travaux différés (près du joueur) : terminés ici d'un coup
    const c = __mw.S.car, b = L.box;
    return { ok: r.ok, paye: avant - MW.S.money > 0, model: MWC.getCar().model === o.model, dedans: c.x > b[0] && c.x < b[2] && c.z > b[1] && c.z < b[3],
      livraison: Math.hypot(c.x - L.livraison.x, c.z - L.livraison.z) < 0.5, retiree: MWK.etat('concess2').occasions === occ0 - 1, vendue: !MWDEAL.stock('concess2').some(a => a.id === o.id) };
  });
  verifier(Object.values(liv).every(Boolean), `achat chez Volkswagen Audi : ${JSON.stringify(liv)}`);

  // 12. guidage : chaque concession peut être choisie comme destination (liste de la carte, repère et itinéraire)
  const gd = await page.evaluate(async () => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    window.dispatchEvent(new KeyboardEvent('keydown', { key: 'm' })); await att(300);
    const sel = document.querySelector('#mwMap select.mw-concess'), n = sel ? sel.options.length - 1 : 0;
    if (sel) { sel.value = 'concess_val'; sel.dispatchEvent(new Event('change')); }
    const r = { n, marker: __mw.S.marker };
    window.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' })); await att(200);
    return r;
  });
  verifier(gd.n === reg.ids.length && gd.marker === 'concess_val', `guidage vers une concession : ${JSON.stringify(gd)}`);

  return `${cat.voitures} voitures, ${cat.neufs} neuves et ${cat.occ} occasions, gamme de berlines ${cat.gamme.join(' < ')} €, achat comptant et à crédit, reprise, essai ; `
    + `${reg.ids.length} concessions (marques conformes, stocks du jour, 3D, vendeur, livraison sur le parking, guidage)`;
};
module.exports.titre = 'concessions : catalogues par enseigne, neuf et occasion, achat comptant et crédit, reprise, essai, livraison, guidage';
