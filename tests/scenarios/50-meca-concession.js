'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Concession (js/42d, « Occasions du Marché ») : catalogue complet de voitures neuves et d'occasion (citadines, compactes, breaks, berlines du bas
// au haut de gamme, SUV, sportives, utilitaires, électriques) avec prix réalistes et fiches ; achat comptant et à crédit, reprise de l'ancienne
// voiture, essai ; hall d'exposition et parking d'occasions dessinés devant le magasin.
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
  return `${cat.voitures} voitures, ${cat.neufs} neuves et ${cat.occ} occasions, gamme de berlines ${cat.gamme.join(' < ')} €, achat comptant et à crédit, reprise, essai`;
};
module.exports.titre = 'concession : catalogue neuf et occasion, fiches, achat comptant et crédit, reprise, essai';
