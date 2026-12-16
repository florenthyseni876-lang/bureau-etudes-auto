'use strict';
const os = require('os');
const path = require('path');
const fs = require('fs');
const { attendre, attendreVisible, verifier, verifierTextes, verifierPasDeDebordement } = require('../outils.js');

// Suivi de gestion (js/65) sur téléphone (iPhone 13, interface pivotée) : un garage à soi avec deux mécaniciens et une
// réceptionniste, deux jours simulés ; les trois onglets, une fiche de voiture et une fiche de salarié restent lisibles :
// panneau dans l'écran, aucun débordement horizontal, aucun texte « NaN » ou « undefined », boutons touchés au doigt.
// Captures (gestion-telephone-*.png) dans BEA_CAPTURES, sinon le dossier temporaire.
module.exports = async function mecaGestionTelephone(page, env) {
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  fs.mkdirSync(dossier, { recursive: true });
  const capture = async (nom) => { await page.screenshot({ path: path.join(dossier, `gestion-telephone-${nom}.png`) }); };
  const e = (f, a) => page.evaluate(f, a);
  const toucher = async (a) => { await page.tap(`.mw-pn [data-mw="${a}"]`); await attendre(200); };

  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil du téléphone");
  await attendre(400);
  await page.tap('#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas sur téléphone");
  await page.waitForFunction(() => window.__mw && __mw.S && typeof MWGEST !== 'undefined' && typeof MWEMP !== 'undefined', null, { timeout: 20000 });
  await attendre(800);

  const ids = await e(() => {
    MWEMP.cfg.ailleurs = 0; MWEMP.cfg.maladie = 0; MWEMP.cfg.erreurs = 1;
    MWC.hire('patron'); __mw.S.min = 470; __mw.S.flags.coinVu = true; __mwj.clear(); __mw.S.jobs.next = 1e12; __mw.S.rep = 60;
    MWS.ensure('garage1'); MWS.deposit('garage1', 40000, 'test');
    MWST.qty('garage1', 'huile'); __mw.S.reserve.lieux.garage1.p = {}; for (const p of __mwj.PARTS_LIST) MWST.add('garage1', p.id, 1);
    const g = MWEMP.G('garage1'), mk = (po, sal) => { const cv = MWEMP.genCV('garage1', po, sal, .7); g.cv.push(cv); return MWEMP.hire('garage1', cv.id, sal); };
    const A = mk('mecanicien', 2100), B = mk('mecanicien', 2000); mk('receptionniste', 1700);
    for (const k of Object.keys(A.sk)) if (k !== 'accueil') A.sk[k] = 6;
    for (const k of Object.keys(B.sk)) if (k !== 'accueil') B.sk[k] = 6;
    const z = __mw.zone('garage1'); __mw.teleport(z.x + 400, z.z + 400, 0);
    /* demandes variées (textes longs ou courts : c'est ce qu'on veut voir à l'écran), mais on simule jusqu'à au moins 6 voitures rendues
       (au plus 8 jours) : le nombre de voitures ne dépend plus du hasard */
    for (let i = 0; i < 8 * 1440 && (i < 2 * 1440 || MWGEST.data('garage1').reg.length < 6); i++) {
      if (__mw.S.min === 470) { for (const p of __mwj.PARTS_LIST) if (MWST.qty('garage1', p.id) < 1) MWST.add('garage1', p.id, 1); MWEMP.G('garage1').next = 0; }
      __mw.addMin(1);
    }
    __mw.S.min = 900;
    return { A: A.id, B: B.id, n: MWGEST.data('garage1').reg.length };
  });
  verifier(ids.n >= 6, `trop peu de voitures rendues en huit jours (${ids.n})`);

  const dansEcran = () => e(() => { const r = document.querySelector('.mw-pn').getBoundingClientRect();
    return r.left >= -1 && r.top >= -1 && r.right <= innerWidth + 1 && r.bottom <= innerHeight + 1; });
  const controle = async (nom) => {
    verifier(await dansEcran(), `${nom} : le panneau déborde de l'écran du téléphone`);
    const deb = await e(() => { const b = document.getElementById('mwPb'); return b.scrollWidth - b.clientWidth; });
    verifier(deb <= 2, `${nom} : le contenu déborde horizontalement (${deb} px)`);
    await verifierPasDeDebordement(page, nom);
    await verifierTextes(page, nom);
  };

  await e(() => MWGEST.panel('garage1'));
  await attendreVisible(page, '.mw-pn.gst', "le suivi de gestion ne s'ouvre pas");
  await toucher('per:tout');
  await controle('tableau de bord');
  await capture('tableau-de-bord');
  await e(() => { document.getElementById('mwPb').scrollTop = 1e5; });
  await attendre(150);
  await capture('tableau-de-bord-bas');

  await toucher('tab:reg');
  await controle('registre');
  verifier((await e(() => document.querySelectorAll('#gstList .gst-tr').length)) === Math.min(25, ids.n), "le registre n'affiche pas toutes les voitures");
  await capture('registre');
  // chaque fiche de voiture (jusqu'à 8) : le contenu varie (client, modèle, liste de pièces…), aucune ne doit déborder
  const nFiches = Math.min(8, ids.n);
  for (let i = 0; i < nFiches; i++) {
    await page.tap(`#gstList .gst-tr:nth-child(${i + 2})`); /* 1er enfant : l'en-tête du tableau */
    await attendre(150);
    await controle(`fiche de voiture n° ${i + 1}`);
    if (i === 0) await capture('fiche-voiture');
    await toucher('back');
  }

  // cas extrême déterministe (mise en page seulement) : copie d'une vraie fiche avec des textes très longs (client, modèle, onze pièces,
  // plaque, erreurs) ; elle doit tenir dans l'écran comme les autres
  const nLong = await e(() => {
    const d = MWGEST.data('garage1'), x = JSON.parse(JSON.stringify(d.reg[d.reg.length - 1]));
    Object.assign(x, { n: 99999, client: 'Mme Marie-Antoinette de La Rochefoucauld-Montmorency', voiture: 'Volkswagen Golf VII 2.0 TDI 150 DSG7 Carat Exclusive',
      plaque: 'ZZ-999-ZZ', travaux: __mwj.PARTS_LIST.slice(0, 11).map(p => p.id), manque: ['courroie_dist'], inut: ['filtre_hab'], km: 287654 });
    d.reg.push(x); return x.n; });
  await e(() => MWGEST.panel('garage1', { onglet: 'reg' }));
  await e((n) => { const b = document.querySelector(`#gstList [data-mw="fiche:${n}"]`); b.click(); }, nLong);
  await attendre(150);
  await controle('fiche de voiture aux textes très longs');
  await capture('fiche-voiture-longue');
  await e(() => { const d = MWGEST.data('garage1'); d.reg = d.reg.filter(x => x.n !== 99999); });
  await toucher('back');

  await toucher('tab:rent');
  await controle('rentabilité');
  await capture('rentabilite');
  await toucher('pers:' + ids.B);
  await controle('fiche de salarié');
  verifier(await e(() => /Comparaison avec le reste de l'équipe/.test(document.querySelector('.mw-pn').textContent)), 'la comparaison avec l\'équipe manque sur téléphone');
  await capture('salarie');
  await e(() => { document.getElementById('mwPb').scrollTop = 1e5; });
  await attendre(150);
  await capture('salarie-bas');
  await e(() => __mw.closePanel());

  // réglages du patron (js/66) : stock, prix, travaux acceptés
  await e(() => { MWPAT.agrandir('garage1'); MWPAT.suivreCourantes('garage1', 1, 3); MWPAT.panel('garage1', 'stock'); });
  for (const t of ['garage', 'stock', 'prix', 'travaux']) {
    await toucher('tab:' + t);
    await controle('réglages du garage, ' + t);
    await capture('reglages-' + t);
  }
  await e(() => __mw.closePanel());
  // carrière : un emploi chez Brivio et le garage possédé, les deux statuts
  await e(() => { MWC.hire('brivio'); MWC.panel(); });
  await controle('carrière (emploi et garage)');
  await capture('carriere');
  await e(() => __mw.closePanel());
  return `${ids.n} voitures ; tableau de bord, registre, fiche, rentabilité et fiche de salarié lisibles sur téléphone`;
};
module.exports.titre = 'mécanicien (gestion) sur téléphone : écrans du suivi lisibles, sans débordement';
module.exports.appareil = 'iPhone 13';
module.exports.delai = 300000;
