'use strict';
const os = require('os');
const path = require('path');
const { attendre, attendreVisible, attendreCondition, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien — atelier (js/46z et js/46m) : E devant un élément mécanique fait glisser la caméra, qui tourne ensuite autour de la zone
// (clic droit glissé, molette, Z Q S D, boutons de zone). Un clic sur une pièce ouvre un menu d'actions ; le geste se fait tout seul.
// Le scénario fait une vidange COMPLÈTE (pont, bac, bouchon, filtre, capot, entonnoir, remplissage, jauge) puis des plaquettes avant
// (écrous, roue, étrier, plaquettes), uniquement à la souris une fois dans l'atelier : clics réels sur la page. Captures dans
// BEA_CAPTURES (sinon le dossier temporaire du système).
module.exports = async function mecaAtelier(page, env) {
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  const photo = nom => page.screenshot({ path: path.join(dossier, `atelier-${nom}.png`) });
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && __mw.S && window.__mwj && typeof MWG !== 'undefined' && typeof MWZ !== 'undefined'
    && typeof MWM !== 'undefined' && window.__mwcars, null, { timeout: 15000 });
  await attendre(300);
  const e = (f, a) => page.evaluate(f, a);

  await e(() => {
    MWC.hire('meca');
    __mw.S.min = 600; __mw.S.flags.coinVu = true; __mwj.clear(); __mw.S.jobs.next = 1e12;
    for (const k of ['entretien', 'moteur', 'freinage', 'liaison']) __mw.S.xp[k] = 900;
    for (const k in MWJ.OUTILS) __mw.S.jobs.outils[k] = 1;   // tout l'outillage acheté
    MWG.set({ aide: 'on', classic: false, zoom: true });
    window.__g = [];                                           // gestes réussis, dans l'ordre
    MW.on('geste', (c, key) => window.__g.push(key));
  });

  // ── aides ──
  const accueillir = async (tpl) => {
    await e(() => { MWG.release(); __mwj.clear(); __mw.S.inv.length = 0; });
    const ok = await e((tpl) => {
      __mwj.clear(); __mwj.spawn({ tpl, force: true, rend: false });
      const c = __mwj.jobs()[0];
      if (!c) return false;
      for (const id of c.ordre) __mw.S.inv.push({ k: 'neuve', id, src: 'etagere' });
      for (const t of ['cliquet', 'cle_filtre', 'cle_dyn', 'bidon', 'entonnoir', 'bac', 'boulonneuse', 'presse']) MWJ.toolTake(t);
      return true;
    }, tpl);
    verifier(ok, 'aucune voiture pour ' + tpl);
  };
  const pres = () => e(() => {   // près du pont, regard vers la voiture
    const c = __mwj.jobs()[0], p = __mw.zone(c.zone).ponts[c.pont];
    const x = p.x + Math.cos(p.ry) * 1.6, z = p.z - Math.sin(p.ry) * 1.6;
    __mw.teleport(x, z, Math.atan2(p.x - x, p.z - z), .1);
    MWG.ensure(c);
  });
  // à côté d'une cible, caméra braquée dessus, puis E : entrée en atelier
  const entrerAtelier = async (motif) => {
    for (let essai = 0; essai < 3; essai++) {
      const id = await e(m => MWG.rig().tg.find(t => new RegExp(m).test(t.id)).id, motif);
      await e((id) => {
        const r = MWG.rig(), t = r.tg.find(q => q.id === id), v = new THREE.Vector3(), o = t.o;
        o.getWorldPosition(v);
        const p = r.p, side = new THREE.Vector3(Math.cos(p.ry), 0, -Math.sin(p.ry));
        const x = v.x + side.x * .9, z = v.z + side.z * .9, dx = v.x - x, dz = v.z - z;
        __mw.teleport(x, z, Math.atan2(dx, dz), Math.atan2(v.y - 1.7, Math.hypot(dx, dz)));
      }, id);
      await attendreCondition(page, id => MWG.aim() && MWG.aim().t.id === id, `la cible « ${id} » n'est pas visée`, 20000, id);
      await attendre(150);
      await page.keyboard.press('e');
      if (await page.waitForFunction(() => MWZ.active(), null, { timeout: 4000 }).then(() => true, () => false)) break;
    }
    await attendreCondition(page, () => MWZ.ready(), "la caméra d'atelier ne s'installe pas", 30000);
    await attendre(300);
  };
  const quitter = async () => {
    await page.keyboard.press('e');
    await attendreCondition(page, () => !MWZ.active(), "E ne ramène pas la vue à pied", 20000);
  };
  // va dans la zone qui contient la cible (bouton de zone), puis laisse la caméra glisser
  const allerZone = async (id) => {
    const cle = await e(id => { const z = MWZ.zones().find(z => z.ids.includes(id)); return z ? z.cle : null; }, id);
    verifier(cle, `aucune zone ne contient « ${id} »`);
    if (await e(c => MWZ.state().zone !== c, cle)) await page.click(`.mgz-zones [data-zone="${cle}"]`);
    await attendre(1100);
  };
  const nbCliques = { n: 0, series: 0 };
  // clic sur la cible, puis sur la ligne du menu dont l'action a la clé voulue (de préférence en série quand elle existe)
  const agir = async (id, cle) => {
    await allerZone(id);
    for (let essai = 0; essai < 4; essai++) {
      const pos = await e(id => MWZ.screenOf(id), id);
      verifier(pos && !pos.derriere, `la cible « ${id} » est derrière la caméra`);
      if (pos.x < 20 || pos.x > 1260 || pos.y < 20 || pos.y > 780) { await e(() => MWZ.approcher(1.25)); await attendre(500); continue; }
      await page.mouse.move(pos.x, pos.y);
      await attendre(120);
      await page.mouse.click(pos.x, pos.y);
      await attendreVisible(page, '.mgm', `le clic sur « ${id} » n'ouvre pas de menu`, 5000);
      const lignes = await e(() => MWG.aim() && MWM.entrees(MWG.aim().t).map(l => ({ key: l.key, possible: l.possible, serie: l.serie, lab: l.lab })));
      const cibleOk = await e(id => MWG.aim() && MWG.aim().t.id === id, id);
      if (!cibleOk) { await page.keyboard.press('Escape'); await attendre(200); await e(() => MWZ.approcher(.85)); await attendre(500); continue; }
      const candidates = lignes.map((l, i) => ({ ...l, i })).filter(l => l.key === cle && l.possible);
      verifier(candidates.length, `« ${id} » : pas d'action « ${cle} » possible dans le menu (${lignes.map(l => l.key + (l.possible ? '' : '!')).join(' ')})`);
      const choix = candidates.find(l => l.serie > 0) || candidates[0];
      if (choix.serie > 0) nbCliques.series++;
      await page.click(`.mgm [data-i="${choix.i}"]`);
      nbCliques.n++;
      return;
    }
    throw new Error(`impossible de cliquer sur « ${id} » (hors écran ou masquée par une cible voisine)`);
  };
  const attendreFin = (raison) => attendreCondition(page, () => !MWM.enCours() && !MWG.holding2(), raison, 90000);
  const attendreLevage = (haut) => attendreCondition(page, h => { const y = __mwj.meshY(__mwj.jobs()[0]); return h ? y > 1.6 : y < .3; },
    'le pont ne monte / ne descend pas', 60000, haut);
  // fait tout le travail en suivant l'aide, à la souris
  const travailler = async (arret) => {
    const cles = [];
    let derniere = '', memes = 0;
    for (let n = 0; n < 90; n++) {
      const h = await e(() => { MWG.skip(); return MWG.nextHint(); });
      if (!h || h.key === 'door') break;
      if (h.key === derniere) { if (++memes > 3) throw new Error(`étape bloquée « ${h.lab} » (${h.key}) : ${cles.join(' ')}`); } else memes = 0;
      derniere = h.key;
      await agir(h.id, h.key);
      await attendreFin(`le geste « ${h.lab} » ne se termine pas`);
      cles.push(h.key);
      if (h.key === 'raise') await attendreLevage(true);
      if (h.key === 'lower') await attendreLevage(false);
      if (arret && arret(h)) break;
    }
    return cles;
  };

  // ═══ 1. Entrée en atelier, caméra qui tourne, zones, retour ═══
  await accueillir('vidange'); await pres();
  await attendre(500);
  await entrerAtelier('^nut:FL:0');
  const avant = await e(() => ({ x: __mw.player().x, z: __mw.player().z }));
  const q1 = await e(() => ({ st: MWZ.state(), zones: MWZ.zones().map(z => z.cle), gele: __mw.frozen, cachees: MWZ.cachees(), chev: MWZ.chevauchements() }));
  verifier(q1.st.on && q1.gele, `entrée en atelier anormale (${JSON.stringify(q1.st)})`);
  verifier(['pont', 'servante', 'baie', 'roue:FL', 'roue:FR'].every(z => q1.zones.includes(z)), `zones manquantes : ${q1.zones}`);
  verifier(q1.cachees === 0 && q1.chev === 0, `cadrage : ${q1.cachees} point(s) caché(s), ${q1.chev} pastille(s) qui se chevauchent`);
  await photo('1-roue');
  // clic droit glissé : la caméra tourne ; molette : la distance change
  const az0 = q1.st.az;
  await page.mouse.move(640, 400);
  await page.mouse.down({ button: 'right' });
  await page.mouse.move(760, 430, { steps: 6 });
  await page.mouse.up({ button: 'right' });
  await attendre(300);
  verifier(Math.abs((await e(() => MWZ.state().az)) - az0) > .3, 'le clic droit glissé ne fait pas tourner la caméra');
  verifier(await e(() => MWZ.active()), 'le clic droit glissé a fermé le mode atelier');
  const d0 = await e(() => MWZ.state().distance);
  await page.mouse.wheel(0, -400);
  await attendre(300);
  verifier((await e(() => MWZ.state().distance)) < d0 - .05, 'la molette ne rapproche pas la caméra');
  // Z Q S D : zone voisine ; Échap ferme le menu puis quitte
  const z0 = await e(() => MWZ.state().zone);
  await page.keyboard.press('z');
  await attendre(300);
  const z1 = await e(() => MWZ.state().zone);
  verifier(z1 !== z0, `Z ne passe pas à la zone voisine (reste « ${z0} »)`);
  await page.keyboard.press('Escape');
  await attendreCondition(page, () => !MWZ.active(), 'Échap ne ramène pas la vue à pied', 20000);
  verifier(await e(([x, z]) => Math.hypot(__mw.player().x - x, __mw.player().z - z) < .01, [avant.x, avant.z]), 'le joueur a bougé pendant l\'atelier');

  // ═══ 2. VIDANGE COMPLÈTE À LA SOURIS ═══
  await pres();
  await attendre(400);
  await entrerAtelier('^nut:FL:0');
  const cles1 = await travailler();
  await photo('2-vidange-fin');
  const bil = await e(() => { const c = __mwj.jobs()[0]; return { done: c.done, bloc: MWG.blocage(c), g: window.__g.slice() }; });
  verifier(bil.done.huile === 1 && bil.done.filtre_huile === 1, `vidange incomplète : ${JSON.stringify(bil.done)} ${cles1.join(' ')}`);
  verifier(bil.bloc.length === 0, `la voiture ne peut pas être rendue : ${bil.bloc.join(', ')}`);
  for (const k of ['raise', 'bacon', 'pl1', 'f1', 'fg', 'fs', 'pl2', 'bacoff', 'lower', 'hopen', 'co', 'fu', 'pour', 'dp']) {
    verifier(cles1.includes(k), `étape « ${k} » absente de la vidange à la souris : ${cles1.join(' ')}`);
  }
  verifier(!cles1.some(k => ['pl0', 'pl3', 'f0'].includes(k)), `des étapes supprimées reviennent : ${cles1.join(' ')}`);
  await quitter();

  // ═══ 3. PLAQUETTES AVANT À LA SOURIS (écrous en série, roue, étrier, plaquettes) ═══
  await accueillir('plaq_av'); await pres();
  await attendre(500);
  await entrerAtelier('^nut:FL:0');
  const n0 = nbCliques.series;
  const cles2 = await travailler();
  const bil2 = await e(() => { const c = __mwj.jobs()[0]; return { done: c.done, bloc: MWG.blocage(c) }; });
  verifier(bil2.done.plaq_av === 1, `plaquettes incomplètes : ${JSON.stringify(bil2.done)} ${cles2.join(' ')}`);
  verifier(bil2.bloc.length === 0, `la voiture ne peut pas être rendue : ${bil2.bloc.join(', ')}`);
  verifier(nbCliques.series > n0, 'aucune série (« tous ») utilisée pour les écrous ou les vis');
  await photo('3-plaquettes-fin');
  await quitter();

  // ═══ 4. RÉGLAGE : mode classique, E fait le geste sans atelier ═══
  await accueillir('vidange'); await pres();
  await attendre(400);
  await e(() => { MWG.set({ zoom: false }); MWG.run('lift', 'raise'); });
  await attendreLevage(true);
  await e(() => MWG.run('bac', 'bacon'));
  await e(() => {
    const r = MWG.rig(), t = r.tg.find(q => q.id === 'plug'), v = new THREE.Vector3();
    t.o.getWorldPosition(v);
    const p = r.p, side = new THREE.Vector3(Math.cos(p.ry), 0, -Math.sin(p.ry));
    const x = v.x + side.x * .9, z = v.z + side.z * .9, dx = v.x - x, dz = v.z - z;
    __mw.teleport(x, z, Math.atan2(dx, dz), Math.atan2(v.y - 1.7, Math.hypot(dx, dz)));
  });
  await attendreCondition(page, () => MWG.aim() && MWG.aim().t.id === 'plug', "le bouchon n'est pas visé (mode classique)", 20000);
  await page.keyboard.down('e');
  await attendreCondition(page, () => __mwj.jobs()[0].g.o.plug === 0, 'mode classique : maintenir E ne dévisse pas le bouchon', 60000);
  await page.keyboard.up('e');
  verifier(await e(() => !MWZ.active()), "mode classique : l'atelier s'est ouvert malgré le réglage");
  return `atelier : vidange complète (${cles1.length} gestes) et plaquettes (${cles2.length} gestes) à la souris, ${nbCliques.series} série(s), rotation, molette, zones`;
};

module.exports.titre = 'mécanicien (atelier) : vidange complète et plaquettes à la souris, caméra qui tourne, menu d\'actions, séries';
module.exports.appareil = 'bureau';
