'use strict';
const os = require('os');
const path = require('path');
const fs = require('fs');
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien (suivi de gestion, js/65) : un garage à soi (Garage du Coin repris en patron), le joueur rend deux voitures,
// trois salariés sont embauchés (un mécanicien solide, un mécanicien lent qui se trompe, une réceptionniste), plusieurs jours
// simulés minute par minute (MWEMP.tickMin / dayStep via les événements du socle). On vérifie :
//  · le registre des voitures rendues : complet (chaque voiture, joueur et employés), champs remplis, sommes recoupées avec le
//    compte du garage (js/57) ; charges par catégorie = charges de l'exercice ;
//  · la rentabilité : le mécanicien lent et fautif apparaît moins rentable, avec plus d'erreurs ; salaire chargé au prorata ;
//    la réceptionniste a une estimation expliquée ;
//  · un retour sous garantie (pièce oubliée) : travail refait gratuitement, coût imputé au fautif ;
//  · les écrans : tableau de bord, filtres et recherche du registre, fiche détaillée, rentabilité et fiche d'un salarié ;
//  · la sauvegarde et le rechargement ; une partie ancienne sans suivi (« suivi à partir d'aujourd'hui »).
// Captures (gestion-*.png) dans BEA_CAPTURES, sinon le dossier temporaire.
module.exports = async function mecaGestion(page, env) {
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  fs.mkdirSync(dossier, { recursive: true });
  const capture = async (nom) => { await page.screenshot({ path: path.join(dossier, `gestion-${nom}.png`) }); };
  const e = (f, a) => page.evaluate(f, a);
  const clic = async (a) => { await cliquer(page, `.mw-pn [data-mw="${a}"]`, `bouton ${a} absent`); await attendre(150); };
  const ouvrir = async () => {
    await page.goto(env.url);
    await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
    await cliquer(page, '#hMeca');
    await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
    await page.waitForFunction(() => window.__mw && __mw.S && window.__mwj && typeof MWEMP !== 'undefined' && typeof MWGEST !== 'undefined', null, { timeout: 20000 });
    await attendre(400);
  };
  await ouvrir();

  // 0. patron du Garage du Coin ; pas de hasard sur les absences et les candidats
  await e(() => {
    MWEMP.cfg.ailleurs = 0; MWEMP.cfg.maladie = 0; MWEMP.cfg.erreurs = 0;
    MWC.hire('patron'); __mw.S.min = 600; __mw.S.flags.coinVu = true; __mwj.clear(); __mw.S.jobs.next = 1e12; __mw.S.rep = 60;
    MWS.ensure('garage1'); MWS.deposit('garage1', 60000, 'test');
    MWST.qty('garage1', 'huile'); __mw.S.reserve.lieux.garage1.p = {}; for (const p of __mwj.PARTS_LIST) MWST.add('garage1', p.id, 1); /* une pièce de chaque : sous la capacité de la réserve */
  });
  const ref = await e(() => { const d = MWGEST.data('garage1'), c = MWS.get('garage1'); return { ca: c.ex.ca, ch: c.ex.ch, depuis: d.depuis.d, reg: d.reg.length }; });
  verifier(ref.reg === 0, 'le registre devrait être vide au départ');

  // 1. le joueur rend deux voitures dans son garage
  const joueur = await e(() => {
    const out = [];
    for (const tpl of ['essuie', 'vidange']) {
      const c = __mwj.spawn({ tpl, silencieux: true }); if (!c) return null;
      c.st.lifted = tpl === 'vidange' ? 1 : 0;
      for (const id of c.ordre) { __mw.S.inv.push({ k: 'neuve', id, src: 'etagere' }); MWJ.L.doDep(c, id); MWJ.L.doPose(c, id); }
      c.st.lifted = 0;
      const pp = id => (c.mdl && typeof MWCARS !== 'undefined' ? MWCARS.partPrice(c.mdl, id, __mwj.PARTS[id].prix) : __mwj.PARTS[id].prix); /* prix catalogue du modèle */
      const prix = c.ordre.reduce((a, id) => a + pp(id), 0);
      const j = MWJ.done(c); out.push({ pay: j.pay, avance: j.avance || 0, prix, id: j.id, plaque: j.plaque });
    }
    return out;
  });
  verifier(joueur && joueur.length === 2, "le joueur n'a pas pu rendre ses deux voitures");
  const r1 = await e(() => MWGEST.data('garage1').reg.map(x => ({ qui: x.qui, enc: x.encaisse, achat: x.achat, plaque: x.plaque, note: x.note, h: x.h })));
  verifier(r1.length === 2 && r1.every(x => /^p:/.test(x.qui)), `les voitures du joueur ne sont pas au registre (${JSON.stringify(r1)})`);
  joueur.forEach((j, i) => {
    verifier(Math.abs(r1[i].enc - (j.pay + j.avance)) < .02, `encaissé faux pour la voiture du joueur (${r1[i].enc} au lieu de ${j.pay})`);
    verifier(Math.abs(r1[i].achat - j.prix) < .02 && r1[i].plaque === j.plaque, `coût des pièces ou plaque faux (${JSON.stringify(r1[i])}, prix ${j.prix})`);
  });

  // 2. embauches : A solide, B lent et fautif (même salaire), R réceptionniste
  const ids = await e(() => {
    const g = MWEMP.G('garage1'), mk = (po, sal) => { const cv = MWEMP.genCV('garage1', po, sal, .8); g.cv.push(cv); return MWEMP.hire('garage1', cv.id, sal); };
    const A = mk('mecanicien', 2100), B = mk('mecanicien', 2100), R = mk('receptionniste', 1800);
    for (const k of Object.keys(A.sk)) if (k !== 'accueil') A.sk[k] = 7;
    for (const k of Object.keys(B.sk)) if (k !== 'accueil') B.sk[k] = 6; /* capable de la plupart des travaux, mais lent (peu motivé) et fautif */
    A.perso.stress = .1; B.perso.stress = .95; A.motiv = 80; B.motiv = 10;
    const z = __mw.zone('garage1'); __mw.teleport(z.x + 400, z.z + 400, 0); /* joueur loin : la simulation tourne sans personnages */
    /* même travail pour tous les clients de l'équipe (A et B savent le faire) : la comparaison ne dépend pas du hasard des demandes ;
       un retour sous garantie garde ses propres travaux */
    const spawn0 = MWEMP.spawnFor; MWEMP.spawnFor = (zid, o) => spawn0(zid, Object.assign({ travaux: ['plaq_av', 'disq_av'] }, o));
    return { A: A.id, B: B.id, R: R.id };
  });
  // simulation de n jours minute par minute : le matin, le stock est regarni et les clients arrivent ; B se trompe sur chaque voiture
  // qu'il rend (erreur forcée seulement à la minute où lui seul termine), A jamais. Répartition équitable : quand les deux sont libres,
  // celui qui a rendu le plus de voitures attend une minute (sinon le premier de la liste prendrait presque tout)
  const simuler = (n) => e(([n, A, B]) => {
    const fin = x => x && x.car && x.plan && !x.plan[x.si];
    const nb = id => MWEMP.staff('garage1').find(x => x.id === id).stats.voitures;
    for (let i = 0; i < n * 1440; i++) {
      if (__mw.S.min === 470) {
        for (const p of __mwj.PARTS_LIST) if (MWST.qty('garage1', p.id) < 1) MWST.add('garage1', p.id, 1);
        for (const id of ['plaq_av', 'disq_av']) MWST.add('garage1', id, Math.max(0, 4 - MWST.qty('garage1', id)));
        MWEMP.G('garage1').next = 0; }
      const l = MWEMP.staff('garage1'), a = l.find(x => x.id === A), b = l.find(x => x.id === B);
      MWEMP.cfg.erreurs = fin(b) && !l.some(x => x !== b && fin(x)) ? 2 : 0;
      const pause = !a.car && !b.car ? (nb(A) > nb(B) ? a : nb(B) > nb(A) ? b : null) : null;
      if (pause) pause.etat = 'absent';
      __mw.addMin(1);
      if (pause) pause.etat = 'libre';
    }
    MWEMP.cfg.erreurs = 0;
  }, [n, ids.A, ids.B]);
  await simuler(4);

  // 3. registre complet et exact
  const bilan = await e(([ids, ref]) => {
    const d = MWGEST.data('garage1'), c = MWS.get('garage1'), st = MWEMP.staff('garage1');
    const nStaff = st.reduce((a, x) => a + x.stats.voitures, 0), regStaff = d.reg.filter(x => !/^p:/.test(x.qui)).length; /* retours sous garantie compris */
    const enc = d.reg.reduce((a, x) => a + x.encaisse, 0), b = MWGEST.bord('garage1', 'tout');
    const champs = d.reg.every(x => x.client && x.voiture && x.plaque && x.km > 0 && x.qui && x.note >= 1 && x.note <= 5 && x.d >= ref.depuis && x.h >= 480 && x.h <= 1140
      && isFinite(x.facture) && isFinite(x.achat) && Math.abs(x.marge - (x.encaisse - x.achat)) < .02 && x.lib && x.cat && x.min >= 0);
    const errB = d.reg.filter(x => x.qui === ids.B && (x.err || x.manque.length || x.inut.length || x.nonResolu)).length; /* retours compris */
    const errA = d.reg.filter(x => x.qui === ids.A && (x.err || x.manque.length || x.inut.length || x.nonResolu)).length;
    return { n: d.reg.length, nStaff, regStaff, enc, caCompte: c.ex.ca - ref.ca, chCompte: c.ex.ch - ref.ch, bCa: b.ca, bAtelier: b.atelier, bCh: b.charges, ch: b.ch,
      champs, errB, errA, nA: d.reg.filter(x => x.qui === ids.A).length, nB: d.reg.filter(x => x.qui === ids.B && !x.garantie).length,
      wA: d.reg.filter(x => x.qui === ids.A).map(x => x.min), statsB: st.find(x => x.id === ids.B).stats };
  }, [ids, ref]);
  verifier(bilan.nA >= 2 && bilan.nB >= 2, `trop peu de voitures rendues par l'équipe en 4 jours (A ${bilan.nA}, B ${bilan.nB})`);
  verifier(bilan.regStaff === bilan.nStaff, `le registre ne contient pas toutes les voitures des employés (${bilan.regStaff} au lieu de ${bilan.nStaff})`);
  verifier(bilan.champs, 'des fiches du registre sont incomplètes ou incohérentes');
  verifier(Math.abs(bilan.enc - bilan.caCompte) < .05 && Math.abs(bilan.bCa - bilan.caCompte) < .05 && Math.abs(bilan.bAtelier - bilan.enc) < .05,
    `les sommes du registre ne recoupent pas le compte du garage (registre ${bilan.enc}, tableau ${bilan.bCa}, compte ${bilan.caCompte})`);
  verifier(Math.abs(bilan.bCh - bilan.chCompte) < .05, `les charges du tableau de bord ne recoupent pas le compte (${bilan.bCh} contre ${bilan.chCompte} : ${JSON.stringify(bilan.ch)})`);
  verifier(bilan.ch.batiment > 0, `charges du bâtiment absentes (${JSON.stringify(bilan.ch)})`);
  verifier(bilan.errB >= 2 && bilan.errA === 0 && bilan.statsB.erreurs === bilan.errB, `erreurs mal relevées (B ${bilan.errB} / compteur ${bilan.statsB.erreurs}, A ${bilan.errA})`);
  verifier(bilan.wA.every(m => m > 0), `temps de travail des employés non relevé (${bilan.wA})`);

  // 4. retour sous garantie d'une pièce oubliée (B) : on laisse passer les jours jusqu'à ce que le client revienne et soit servi
  let gar = null;
  for (let k = 0; k < 6 && !gar; k++) {
    gar = await e(() => { const d = MWGEST.data('garage1'), x = d.reg.find(r => r.garantie); if (!x) return null; const o = d.reg.find(r => r.n === x.garantie);
      return { fac: x.facture, enc: x.encaisse, achat: x.achat, retour: o && o.retour, fautif: o && o.qui }; });
    if (!gar) { const att = await e(() => MWGEST.data('garage1').gar.length + MWGEST.data('garage1').reg.filter(r => r.retour).length); if (!att) break; await simuler(1); }
  }
  // la paie de la semaine (tous les 7 jours) arrive dans la catégorie « personnel », pour le montant prélevé sur le compte
  for (let k = 0; k < 7 && !(await e(() => MWGEST.bord('garage1', 'tout').ch.personnel > 0)); k++) await simuler(1);
  const paie = await e(() => { const c = MWS.get('garage1'), op = c.ops.filter(o => /^Salaires de la semaine/.test(o.motif)).reduce((a, o) => a - o.dx, 0);
    return { cat: MWGEST.bord('garage1', 'tout').ch.personnel, op, annonces: 0 }; });
  verifier(paie.cat > 0 && Math.abs(paie.cat - paie.op) < .05, `salaires mal classés dans les charges (${JSON.stringify(paie)})`);
  const oublis = await e(() => MWGEST.data('garage1').reg.filter(r => r.besoin.length && !r.garantie).length);
  if (oublis) {
    const etat = await e(() => JSON.stringify(MWGEST.data('garage1').gar.map(o => [o.etat, o.due, o.ids])) + ' jour ' + __mw.S.day);
    verifier(gar, `une voiture rendue avec une pièce oubliée n'est jamais revenue sous garantie (${etat})`);
    verifier(gar.fac === 0 && gar.enc === 0 && gar.retour && gar.retour.statut === 'fait' && gar.fautif === ids.B,
      `retour sous garantie mal enregistré (${JSON.stringify(gar)})`);
  }

  // 5. rentabilité : B (lent, erreurs) moins rentable que A ; salaire chargé au prorata ; réceptionniste estimée
  const rent = await e((ids) => {
    const A = MWGEST.rent('garage1', ids.A, 'tout'), B = MWGEST.rent('garage1', ids.B, 'tout'), R = MWGEST.rent('garage1', ids.R, 'tout');
    const jours = __mw.S.day - MWEMP.staff('garage1')[0].jour, jourCout = 2100 / 30 * 1.45;
    return { A: { marge: A.marge, caH: A.caH, tErr: A.tErr, note: A.note, sal: A.sal, v: A.verdict }, B: { marge: B.marge, caH: B.caH, tErr: B.tErr, note: B.note, sal: B.sal, v: B.verdict, gar: B.gar },
      R: { v: R.verdict, est: R.estim, sal: R.sal }, jours, jourCout, eq: MWGEST.equipe('garage1', 'tout').length };
  }, ids);
  // B apparaît moins rentable : verdict moins bon que A, ou même verdict avec une marge plus faible (les travaux tirés au hasard varient)
  const rang = { ok: 3, warn: 2, bad: 1, tot: 0 };
  verifier(rang[rent.B.v.k] < rang[rent.A.v.k] || (rang[rent.B.v.k] === rang[rent.A.v.k] && rent.B.marge < rent.A.marge),
    `le mécanicien lent et fautif devrait apparaître moins rentable (A ${rent.A.v.txt} ${rent.A.marge}, B ${rent.B.v.txt} ${rent.B.marge})`);
  verifier(rent.B.tErr > rent.A.tErr && rent.B.note < rent.A.note, `B devrait avoir plus d'erreurs et une moins bonne note (${JSON.stringify(rent)})`);
  verifier(rent.B.v.k !== 'ok' && rent.B.v.why.length > 10, `B ne devrait pas être jugé « rentable » sans réserve (${JSON.stringify(rent.B.v)})`);
  verifier(rent.A.sal >= (rent.jours - 1) * rent.jourCout - 1 && rent.A.sal <= (rent.jours + 1) * rent.jourCout + 1,
    `coût salarial au prorata faux (${rent.A.sal} pour ${rent.jours} jours à ${rent.jourCout.toFixed(2)})`);
  verifier(rent.R.est && rent.R.est.voitures > 0 && /estim|clients/i.test(rent.R.v.why + JSON.stringify(rent.R.est)) && rent.R.sal > 0,
    `la réceptionniste n'est pas évaluée sur ce qu'elle apporte (${JSON.stringify(rent.R)})`);
  verifier(rent.eq >= 4, `l'équipe (3 salariés et le joueur) n'est pas toute listée (${rent.eq})`);

  // 6. les écrans, depuis l'ordinateur du bureau
  await e(() => { const z = __mw.zone('garage1'); __mw.teleport(z.pc.x, z.pc.z, 0); __mw.S.min = 900; });
  await attendre(500);
  await page.keyboard.press('e');
  await attendreVisible(page, '.mw-pn', "E devant l'ordinateur n'ouvre pas le menu du bureau");
  await clic('gest');
  await attendreVisible(page, '.mw-pn.gst', "le suivi de gestion ne s'ouvre pas depuis l'ordinateur du bureau");
  const t1 = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Chiffre d'affaires/.test(t1) && /Bénéfice/.test(t1) && /Travaux les plus rentables/.test(t1) && /Qui rapporte/.test(t1), 'le tableau de bord est incomplet');
  verifier(await e(() => !!document.querySelector('.mw-pn svg.gst-svg rect.gst-ca')), "le graphique du tableau de bord n'est pas dessiné");
  await clic('per:tout');
  await capture('bureau-tableau-de-bord');
  const debord = () => e(() => { const p = document.querySelector('.mw-pn'); return p.scrollWidth - p.clientWidth; });
  verifier((await debord()) <= 2, 'le tableau de bord déborde horizontalement');

  await clic('tab:reg');
  const nLignes = () => e(() => document.querySelectorAll('#gstList .gst-tr').length);
  const n0 = await nLignes();
  const nReg = await e(() => MWGEST.data('garage1').reg.length);
  verifier(n0 === Math.min(25, nReg), `le registre n'affiche pas les voitures (${n0} lignes pour ${nReg})`);
  await capture('bureau-registre');
  await page.selectOption('.mw-pn select[data-gf="qui"]', ids.B); await attendre(150);
  const nB = await nLignes(), nBattendu = await e((B) => MWGEST.records('garage1', { qui: B }).length, ids.B);
  verifier(nB === Math.min(25, nBattendu) && nBattendu >= 2, `le filtre par personne ne marche pas (${nB} lignes, ${nBattendu} attendues)`);
  await page.check('.mw-pn input[data-gf="err"]'); await attendre(150);
  const nErr = await nLignes();
  const errBnow = await e((B) => MWGEST.records('garage1', { qui: B, err: 1 }).length, ids.B); /* des jours ont passé depuis le bilan */
  verifier(nErr === Math.min(25, errBnow) && errBnow >= bilan.errB, `le filtre « avec erreur » ne montre pas les erreurs de B (${nErr} au lieu de ${errBnow})`);
  await capture('bureau-registre-filtre');
  await page.uncheck('.mw-pn input[data-gf="err"]'); await page.selectOption('.mw-pn select[data-gf="qui"]', '');
  await page.selectOption('.mw-pn select[data-gf="note"]', 'bon'); await attendre(150);
  const notesOk = await e(() => MWGEST.records('garage1', { note: 'bon' }).every(x => x.note >= 4));
  verifier(notesOk && (await nLignes()) === Math.min(25, await e(() => MWGEST.records('garage1', { note: 'bon' }).length)), 'le filtre par note ne marche pas');
  await page.selectOption('.mw-pn select[data-gf="note"]', '');
  await page.selectOption('.mw-pn select[data-gf="tri"]', 'marge'); await attendre(150);
  const tri = await e(() => MWGEST.records('garage1', { tri: 'marge' }).map(x => x.marge));
  verifier(tri.every((m, i) => i === 0 || tri[i - 1] >= m), 'le tri par marge ne marche pas');
  await page.fill('.mw-pn input[data-gf="q"]', joueur[1].plaque); await attendre(150);
  verifier((await nLignes()) === 1, 'la recherche par plaque ne trouve pas la voiture');
  await cliquer(page, '#gstList .gst-tr', 'ligne du registre absente'); await attendre(200);
  const fiche = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(fiche.includes(joueur[1].plaque) && /Coût d'achat des pièces/.test(fiche) && /Temps de travail/.test(fiche) && /Note/.test(fiche), "la fiche détaillée de la voiture est incomplète");
  await capture('bureau-fiche-voiture');
  await clic('back');

  await clic('tab:rent');
  const tr = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Rentable|À surveiller|Coûte plus/.test(tr) && /Marge nette/.test(tr), "l'onglet rentabilité n'affiche pas de verdict");
  await clic('perR:emb');
  await capture('bureau-rentabilite');
  await clic('pers:' + ids.B);
  const tB = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Comparaison avec le reste de l'équipe/.test(tB) && /CA par heure/.test(tB) && /Évolution/.test(tB) && await e(() => !!document.querySelector('.mw-pn svg.gst-spark')),
    "la fiche de rentabilité d'un salarié est incomplète");
  await capture('bureau-salarie');
  await clic('back');
  await clic('pers:' + ids.R);
  verifier(/Estimation/.test(await e(() => document.querySelector('.mw-pn').textContent)), "l'estimation de la réceptionniste n'est pas expliquée");
  await capture('bureau-receptionniste');
  await e(() => __mw.closePanel());

  // accès depuis le panneau « Compte du garage »
  await e(() => MWS.panel('garage1'));
  await clic('gest');
  verifier(await e(() => !!document.querySelector('.mw-pn.gst')), "le suivi ne s'ouvre pas depuis le compte du garage");
  await e(() => __mw.closePanel());

  // 7. sauvegarde et rechargement
  const avant = await e(() => { __mw.save(); const d = MWGEST.data('garage1'); return { n: d.reg.length, j: Object.keys(d.jours).length, enc: d.reg.reduce((a, x) => a + x.encaisse, 0) }; });
  const taille = await e(() => (localStorage.getItem('bea.meca.v1') || '').length);
  await ouvrir();
  const apres = await e(() => { const d = MWGEST.data('garage1'); return { n: d.reg.length, j: Object.keys(d.jours).length, enc: d.reg.reduce((a, x) => a + x.encaisse, 0) }; });
  verifier(apres.n === avant.n && apres.j === avant.j && Math.abs(apres.enc - avant.enc) < .01, `le suivi n'est pas retrouvé après rechargement (${JSON.stringify({ avant, apres })})`);
  await e(() => MWGEST.panel('garage1', { onglet: 'reg' }));
  verifier((await nLignes()) > 0, 'le registre est vide après rechargement');
  await e(() => __mw.closePanel());

  // 8. partie ancienne : pas de suivi dans la sauvegarde → message honnête, compteurs antérieurs à part, registre vide
  // (le socle sauvegarde aussi en quittant la page : on retire le suivi de l'état en mémoire, puis de la sauvegarde)
  await e(() => { delete __mw.S.gest; __mw.save(); const s = JSON.parse(localStorage.getItem('bea.meca.v1')); delete s.gest; localStorage.setItem('bea.meca.v1', JSON.stringify(s)); });
  await ouvrir();
  await e(() => MWGEST.panel('garage1', { onglet: 'reg' }));
  const ancien = await e(() => ({ t: document.querySelector('.mw-pn').textContent, n: MWGEST.data('garage1').reg.length, d: MWGEST.data('garage1').depuis.d, day: __mw.S.day }));
  verifier(ancien.n === 0 && ancien.d === ancien.day && /Suivi à partir du jour \d+/.test(ancien.t) && /aujourd'hui/.test(ancien.t) && /Avant le suivi/.test(ancien.t),
    `partie ancienne : message de début de suivi absent (${ancien.t.slice(0, 200)})`);
  await capture('bureau-partie-ancienne');
  await e(() => __mw.closePanel());

  return `${bilan.n} voitures au registre (joueur 2, A ${bilan.nA}, B ${bilan.nB}), sommes = compte du garage, B : ${bilan.errB} erreurs, marge ${Math.round(rent.B.marge)} € contre ${Math.round(rent.A.marge)} € (« ${rent.B.v.txt} »)${gar ? ', retour sous garantie' : ''}, filtres, fiche, rechargement, partie ancienne (sauvegarde ${Math.round(taille / 1024)} ko)`;
};
module.exports.titre = 'mécanicien (gestion) : registre des voitures rendues, rentabilité des salariés, tableau de bord';
module.exports.delai = 480000;
