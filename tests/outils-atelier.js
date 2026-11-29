'use strict';
const os = require('os');
const path = require('path');
const { attendre, attendreVisible, attendreCondition, cliquer, verifier } = require('./outils.js');

// Aides des scénarios du mode atelier (js/46z, js/46m) : ouvrir la carrière, préparer une voiture, entrer en atelier, puis travailler
// uniquement à la souris (clic sur une pièce, clic sur une ligne du menu) en suivant l'aide du jeu.
module.exports = async function preparerAtelier(page, env) {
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
    const notes = [];
    for (let essai = 0; essai < 6; essai++) {
      const pos = await e(id => MWZ.screenOf(id), id);
      verifier(pos, `la cible « ${id} » est introuvable`);
      notes.push(`pos ${Math.round(pos.x)},${Math.round(pos.y)}${pos.derriere ? ' derrière' : ''} ${JSON.stringify(await e(id => { const st = MWZ.state(), w = new THREE.Vector3(); MWG.worldOf(MWG.rig().tg.find(t => t.id === id), w); return { z: st.zone, c: st.centre, cam: st.camera, d: st.distance, w: w.toArray().map(v => +v.toFixed(2)) }; }, id))}`);
      if (pos.derriere || pos.x < 20 || pos.x > 1260 || pos.y < 20 || pos.y > 780) {   // hors champ : on recadre la zone entière, puis on s'éloigne
        const cle = await e(id => MWZ.zones().find(z => z.ids.includes(id)).cle, id);
        await e(([c, n]) => { MWZ.allerA(c); if (n) MWZ.approcher(1.3); }, [cle, essai > 0]);
        await attendre(1000);
        continue;
      }
      // un bouton de l'interface (Carte, Menu…) peut recouvrir la cible : on fait tourner la caméra pour la dégager
      if (!(await e(([x, y]) => (document.elementFromPoint(x, y) || {}).id === 'mwLook', [pos.x, pos.y]))) {
        await e(n => MWZ.tourner(.35 * n, 0), essai + 1);
        await attendre(700);
        continue;
      }
      await page.mouse.move(pos.x, pos.y);
      await attendre(120);
      notes.push('vise ' + await e(() => (MWG.aim() ? MWG.aim().t.id : 'rien')));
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
    throw new Error(`impossible de cliquer sur « ${id} » (${notes.join(' ; ')})`);
  };
  const attendreFin = (raison) => attendreCondition(page, () => !MWM.enCours() && !MWG.holding2(), raison, 90000);
  const attendreLevage = (haut) => attendreCondition(page, h => { const y = __mwj.meshY(__mwj.jobs()[0]); return h ? y > 1.6 : y < .3; },
    'le pont ne monte / ne descend pas', 60000, haut);
  // suit l'aide, à la souris. `avant(h)` : vrai pour s'arrêter avant de faire l'étape h
  const travailler = async (avant) => {
    const cles = [];
    let derniere = '', memes = 0;
    for (let n = 0; n < 90; n++) {
      const h = await e(() => { MWG.skip(); return MWG.nextHint(); });
      if (!h || h.key === 'door' || (avant && avant(h))) break;
      if (h.key === derniere) { if (++memes > 3) throw new Error(`étape bloquée « ${h.lab} » (${h.key}) : ${cles.join(' ')}`); } else memes = 0;
      derniere = h.key;
      const t0 = Date.now();
      await agir(h.id, h.key);
      await attendreFin(`le geste « ${h.lab} » ne se termine pas`);
      cles.push(h.key);
      if (process.env.BEA_TRACE) process.stderr.write(`  [atelier] ${h.key} ${h.id} ${Date.now() - t0} ms\n`);
      if (h.key === 'raise') await attendreLevage(true);
      if (h.key === 'lower') await attendreLevage(false);
    }
    return cles;
  };
  // fait vite (sans souris) les étapes de l'aide jusqu'à `avant(h)`, pour reprendre un travail à mi-parcours
  const avancer = async (avant) => {
    for (let n = 0; n < 90; n++) {
      const h = await e(() => { MWG.skip(); return MWG.nextHint(); });
      if (!h || h.key === 'door' || avant(h)) return;
      const refus = await e(([id, key]) => MWG.run(id, key), [h.id, h.key]);
      verifier(!refus, `avance rapide : étape « ${h.lab} » refusée : ${refus}`);
      if (h.key === 'raise') await attendreLevage(true);
      if (h.key === 'lower') await attendreLevage(false);
    }
  };
  return { e, photo, accueillir, pres, entrerAtelier, quitter, allerZone, agir, travailler, avancer, attendreFin, attendreLevage, nbCliques };
};
