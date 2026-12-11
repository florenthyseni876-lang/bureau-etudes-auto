'use strict';
const os = require('os');
const path = require('path');
const fs = require('fs');
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Réglages du patron (js/66, MWPAT) dans le Garage du Coin repris en patron :
//  1. stock : agrandissement payé par le compte du garage (capacité, rayonnages 3D), réapprovisionnement automatique du soir
//     (quantités, plafond de budget, paiement, livraison du lendemain), panneau « Stock » ;
//  2. prix : taux horaire et marge bornés, facture et note du client, affluence mesurée (moins cher : plus de clients ; plus cher : moins) ;
//  3. travaux acceptés : seuls les travaux acceptés arrivent, chez le joueur comme chez l'équipe ; l'affluence baisse moins que la part ;
//  4. rentabilité : un mécanicien MOYEN, réserve suivie, prix normaux, 30 jours simulés : marge nette ≥ 1,5 × son salaire chargé ;
//     un bon mécanicien rapporte davantage.
// Le hasard est fixé (Math.random à graine) pour des résultats reproductibles. Captures (patron-*.png) dans BEA_CAPTURES.
module.exports = async function mecaPatron(page, env) {
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  fs.mkdirSync(dossier, { recursive: true });
  const capture = async (nom) => { await page.screenshot({ path: path.join(dossier, `patron-${nom}.png`) }); };
  const e = (f, a) => page.evaluate(f, a);
  const clic = async (a) => { await cliquer(page, `.mw-pn [data-mw="${a}"]`, `bouton ${a} absent`); await attendre(150); };
  // hasard reproductible : window.__graine(n) remet le générateur à zéro
  await page.addInitScript(() => {
    let s = 1; const f = () => { s = s + 0x6D2B79F5 | 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
    Math.random = f; window.__graine = n => { s = n | 0; };
  });
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && __mw.S && typeof MWPAT !== 'undefined' && typeof MWGEST !== 'undefined', null, { timeout: 20000 });
  await attendre(400);
  await e(() => {
    MWEMP.cfg.ailleurs = 0; MWEMP.cfg.maladie = 0; MWGEST.cfg.garantie = 0;
    MWC.hire('patron'); __mw.S.min = 600; __mw.S.flags.coinVu = true; __mwj.clear(); __mw.S.jobs.next = 1e12; __mw.S.rep = 40;
    MWS.ensure('garage1'); MWS.deposit('garage1', 80000, 'test');
  });
  verifier(await e(() => MWPAT.mine('garage1') && !MWPAT.mine('garage2')), 'le Garage du Coin devrait être à soi, Ventoux non');

  // 1. STOCK : agrandissement
  const ag = await e(() => {
    const c0 = MWST.cap('garage1'), s0 = MWS.solde('garage1'), r = MWPAT.agrandir('garage1');
    return { r, c0, c1: MWST.cap('garage1'), paye: s0 - MWS.solde('garage1'), prix: MWPAT.NIVEAUX[1].prix, places: MWPAT.NIVEAUX[1].places, ray: MWPAT.rayons('garage1') };
  });
  verifier(ag.r.ok && ag.c1 === ag.c0 + ag.places && Math.abs(ag.paye - ag.prix) < .01, `agrandissement de la réserve faux (${JSON.stringify(ag)})`);
  verifier(ag.ray >= 1, 'les étagères supplémentaires ne sont pas dessinées');
  const ag2 = await e(() => { MWPAT.agrandir('garage1'); MWPAT.agrandir('garage1'); const r = MWPAT.agrandir('garage1'); return { r, niv: MWPAT.G('garage1').niv, ray: MWPAT.rayons('garage1') }; });
  verifier(!ag2.r.ok && ag2.niv === 3 && ag2.ray > ag.ray, `les agrandissements suivants ou la limite sont faux (${JSON.stringify(ag2)})`);

  // réapprovisionnement automatique : trois pièces suivies, réserve vide pour elles → commande du soir à 19 h, livrée le lendemain 9 h
  const ra = await e(() => {
    MWST.qty('garage1', 'huile'); /* crée la réserve du garage */
    const L = __mw.S.reserve.lieux.garage1; for (const id of ['huile', 'filtre_huile', 'plaq_av']) delete L.p[id];
    const g = MWPAT.G('garage1'); g.auto = { on: true, budget: 1000, ids: { huile: [2, 5], filtre_huile: [1, 3], plaq_av: [1, 2] } };
    __mw.S.min = 1130; const s0 = MWS.solde('garage1'); for (let i = 0; i < 12; i++) __mw.addMin(1);
    const cmd = MWST.pending('garage1').slice(-1)[0];
    return { s0, s1: MWS.solde('garage1'), cmd: cmd && cmd.items, cout: cmd && cmd.cout, prix: MWST.wprice('huile') * 5 + MWST.wprice('filtre_huile') * 3 + MWST.wprice('plaq_av') * 2 + 6 };
  });
  verifier(ra.cmd && ra.cmd.huile === 5 && ra.cmd.filtre_huile === 3 && ra.cmd.plaq_av === 2, `commande automatique fausse (${JSON.stringify(ra.cmd)})`);
  verifier(Math.abs(ra.cout - ra.prix) < .05 && Math.abs((ra.s0 - ra.s1) - ra.cout) < .05, `commande automatique mal payée par le compte du garage (${JSON.stringify(ra)})`);
  const liv = await e(() => { for (let i = 0; i < 16 * 60; i++) __mw.addMin(1); return { h: MWST.qty('garage1', 'huile'), f: MWST.qty('garage1', 'filtre_huile'), p: MWST.qty('garage1', 'plaq_av') }; });
  verifier(liv.h === 5 && liv.f === 3 && liv.p === 2, `la commande automatique n'est pas livrée le lendemain (${JSON.stringify(liv)})`);
  // plafond de budget : une commande plus petite, jamais au-delà
  const bud = await e(() => {
    const L = __mw.S.reserve.lieux.garage1; delete L.p.huile; const g = MWPAT.G('garage1'); g.auto.budget = 70; g.auto.ids = { huile: [1, 6] };
    const r = MWPAT.reappro('garage1', true); return { r, max: Math.floor(70 / MWST.wprice('huile')) };
  });
  verifier(bud.r.n === bud.max && bud.r.cout <= 70 + 6.01, `le plafond de budget n'est pas respecté (${JSON.stringify(bud)})`);

  // 2. PRIX : bornes, facture, note, affluence
  const px = await e(() => {
    const b = MWPAT.tauxBase('garage1'); MWPAT.setPrix('garage1', 1000, 5); const haut = { t: MWPAT.taux('garage1'), m: MWPAT.marge('garage1') };
    MWPAT.setPrix('garage1', 1, 0); const bas = { t: MWPAT.taux('garage1'), m: MWPAT.marge('garage1') };
    return { b, haut, bas, fluxBas: MWPAT.flux('garage1') };
  });
  verifier(px.haut.t === Math.round(px.b * 1.5) && px.haut.m === 1.8 && px.bas.t === Math.round(px.b * .7) && px.bas.m === 1.1, `bornes des prix fausses (${JSON.stringify(px)})`);
  verifier(px.fluxBas <= 1.5, `l'affluence à bas prix n'est pas plafonnée (${px.fluxBas})`);
  // même voiture, même travail : facture et note selon les prix
  const fac = await e(() => {
    const out = {};
    for (const [k, t, m] of [['normal', 62, 1.3], ['cher', 93, 1.8]]) {
      MWPAT.setPrix('garage1', t, m); __mwj.clear(); window.__graine(7);
      const c = __mwj.spawn({ tpl: 'frein_av', silencieux: true }); for (const id of c.ordre) c.done[id] = 1;
      const ev = __mwj.evalJob(c); out[k] = { facture: ev.facture, note: ev.note, taux: c.taux, nm: c.nm }; __mwj.clear();
    }
    return out;
  });
  verifier(fac.cher.facture > fac.normal.facture * 1.3 && fac.cher.taux === 93 && fac.normal.note === 5 && fac.cher.note < fac.normal.note,
    `les prix du patron ne changent pas la facture ou la note (${JSON.stringify(fac)})`);
  // affluence mesurée : un mécanicien, les voitures repartent aussitôt (l'atelier n'est jamais plein) ; trois jours par réglage
  await e(() => {
    const g = MWEMP.G('garage1'), cv = MWEMP.genCV('garage1', 'mecanicien', 2100, .5); g.cv.push(cv); window.__M = MWEMP.hire('garage1', cv.id, 2100);
    for (const k of Object.keys(__M.sk)) if (k !== 'accueil') __M.sk[k] = 4;
    const z = __mw.zone('garage1'); __mw.teleport(z.x + 400, z.z + 400, 0);
  });
  const aff = await e(() => {
    const n = {}, off = MW.on('jobNew', c => { if (c.staff) { n.k = (n.k || 0) + 1; __mwj.remove(c, true); } });
    const out = {};
    for (const [k, t, m] of [['bas', 43, 1.1], ['normal', 62, 1.3], ['haut', 93, 1.8]]) {
      MWPAT.setPrix('garage1', t, m); window.__graine(11); n.k = 0; __mw.S.min = 470;
      for (let i = 0; i < 3 * 1440; i++) __mw.addMin(1);
      out[k] = n.k;
    }
    off(); MWPAT.setPrix('garage1', 62, 1.3); return out;
  });
  verifier(aff.bas > aff.normal && aff.normal > aff.haut && aff.haut > 0, `l'affluence ne suit pas les prix (${JSON.stringify(aff)})`);
  const bord = await e(() => MWGEST.bord('garage1', 'tout').aff);
  verifier(bord.arr >= aff.bas + aff.normal + aff.haut && bord.indice > 0, `l'affluence n'apparaît pas dans le tableau de bord (${JSON.stringify(bord)})`);

  // 3. TRAVAUX ACCEPTÉS : « Vidanges seulement » puis « Entretien rapide seulement », chez l'équipe et chez le joueur
  const tr = await e(() => {
    const out = {};
    for (const p of ['vidanges', 'rapide']) {
      MWPAT.preset('garage1', p); const fams = MWPAT.PRESETS[p].f, mauvais = [];
      for (let i = 0; i < 40; i++) {
        __mwj.clear(); const c = i % 2 ? MWEMP.spawnFor('garage1', {}) : __mwj.spawn({ silencieux: true });
        if (!c) { mauvais.push('aucun client'); continue; }
        const t = __mwj.TPL.find(x => x[1] === c.nom);
        if (c.symp || !t || !fams.includes(MWPAT.famille(t))) mauvais.push(c.nom);
      }
      out[p] = { mauvais: mauvais.slice(0, 3), n: mauvais.length, part: MWPAT.part('garage1'), flux: MWPAT.flux('garage1') };
    }
    __mwj.clear(); MWPAT.preset('garage1', 'tout'); out.tout = { part: MWPAT.part('garage1'), flux: MWPAT.flux('garage1') };
    return out;
  });
  verifier(tr.vidanges.n === 0 && tr.rapide.n === 0, `des travaux refusés arrivent quand même (${JSON.stringify(tr)})`);
  verifier(tr.tout.part === 1 && tr.vidanges.part < tr.rapide.part && tr.vidanges.flux > tr.vidanges.part && tr.vidanges.flux < 1,
    `l'affluence d'un garage spécialisé est mal équilibrée (${JSON.stringify(tr)})`);

  // 4. RENTABILITÉ : mécanicien moyen (compétence 3,5 ; salaire du marché), pièces courantes suivies, prix normaux, 30 jours
  const rent = await e(() => {
    const res = {};
    for (const [k, sk] of [['moyen', 3.5], ['bon', 6]]) {
      window.__graine(k === 'moyen' ? 101 : 202);
      for (const x of MWEMP.staff('garage1').slice()) MWEMP.fire('garage1', x.id);
      MWS.deposit('garage1', 40000, 'test'); delete __mw.S.gest; __mwj.clear(); __mw.S.min = 470;
      __mw.S.reserve.lieux.garage1 = undefined; MWST.qty('garage1', 'huile'); /* réserve de départ du garage */
      MWPAT.G('garage1').auto = { on: true, budget: 800, ids: {} }; MWPAT.suivreCourantes('garage1', 1, 3);
      const g = MWEMP.G('garage1'), cv = MWEMP.genCV('garage1', 'mecanicien', 2100, .5); g.cv.push(cv); const A = MWEMP.hire('garage1', cv.id, 2100);
      for (const q of Object.keys(A.sk)) if (q !== 'accueil') A.sk[q] = sk; A.perso.stress = .5; A.motiv = 60;
      MWEMP.cfg.erreurs = 1; MWGEST.data('garage1');
      for (let i = 0; i < 30 * 1440; i++) __mw.addMin(1);
      const r = MWGEST.rent('garage1', A.id, 'tout');
      res[k] = { n: r.n, ca: Math.round(r.ca), sal: Math.round(r.sal), marge: Math.round(r.marge), ratio: +(r.marge / r.sal).toFixed(2), v: r.verdict.k, err: +r.tErr.toFixed(3) };
    }
    return res;
  });
  verifier(rent.moyen.marge >= 1.5 * rent.moyen.sal, `un mécanicien moyen devrait rapporter au moins 1,5 fois son salaire chargé (${JSON.stringify(rent.moyen)})`);
  // un bon mécanicien est franchement rentable et se trompe moins (sa marge dépend aussi des travaux tirés : on ne compare pas les montants)
  verifier(rent.moyen.v === 'ok' && rent.bon.v === 'ok' && rent.bon.marge >= 1.5 * rent.bon.sal && rent.bon.err < rent.moyen.err,
    `un bon mécanicien devrait être franchement rentable et faire moins d'erreurs qu'un moyen (${JSON.stringify(rent)})`);

  // 5. ÉCRANS : depuis l'ordinateur du bureau
  await e(() => { const z = __mw.zone('garage1'); __mw.teleport(z.pc.x, z.pc.z, 0); __mw.S.min = 900; MWPAT.preset('garage1', 'rapide'); MWPAT.setPrix('garage1', 70, 1.4); });
  await attendre(400);
  await page.keyboard.press('e');
  await attendreVisible(page, '.mw-pn', "E devant l'ordinateur n'ouvre pas le menu du bureau");
  await clic('pat');
  verifier(/Agrandir la réserve/.test(await e(() => document.querySelector('.mw-pn').textContent)), "l'onglet Stock des réglages ne s'affiche pas");
  await capture('stock');
  await clic('tab:prix');
  await page.fill('.mw-pn input[data-pat="taux"]', '75'); await page.dispatchEvent('.mw-pn input[data-pat="taux"]', 'change'); await attendre(150);
  verifier(await e(() => MWPAT.taux('garage1') === 75), 'la saisie du taux horaire ne change pas le prix');
  await capture('prix');
  await clic('tab:travaux');
  await clic('fam:freins');
  verifier(await e(() => MWPAT.accepte('garage1', 'freins')), 'la case « Freinage » ne bascule pas');
  await capture('travaux');
  await e(() => { __mw.closePanel(); MWGEST.panel('garage1'); });
  verifier(/Prix et affluence/.test(await e(() => document.querySelector('.mw-pn').textContent)), 'les prix et l\'affluence manquent au tableau de bord');
  await capture('tableau-de-bord');
  await e(() => __mw.closePanel());
  return `réserve +${ag.places} places (${ag.prix} €) puis 3 niveaux, commande auto ${JSON.stringify(ra.cmd)}, clients sur 3 jours bas/normal/haut ${aff.bas}/${aff.normal}/${aff.haut}, `
    + `spécialisé : part ${tr.vidanges.part} → affluence × ${tr.vidanges.flux}, 30 jours : moyen ${rent.moyen.marge} € (× ${rent.moyen.ratio} du salaire chargé ${rent.moyen.sal} €), bon ${rent.bon.marge} €`;
};
module.exports.titre = 'mécanicien (patron) : stock agrandi et réapprovisionné, prix et affluence, travaux acceptés, rentabilité d\'un mécanicien moyen';
module.exports.delai = 480000;
