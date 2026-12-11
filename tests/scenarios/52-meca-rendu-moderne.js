'use strict';
const path = require('path');
const os = require('os');
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien : rendu moderne (js/45p-meca-rendu.js).
//   basse   : rien de plus qu'avant (pas de reflets, pas de matière physique, pas de post-traitement) ;
//   moyenne : reflets d'environnement tirés du ciel, peinture vernie et vitres physiques, mais pas de post-traitement ;
//   haute   : en plus, post-traitement (occlusion, bloom, FXAA si besoin), chaque effet désactivable sans erreur ;
//   retour en basse : les matières d'origine reviennent. Le post-traitement n'ajoute que ses passes plein écran (8 appels au plus).
//   Le jour, la nuit et le coucher de soleil changent la carte de reflets. Captures `rendu-*.png` dans BEA_CAPTURES (sinon le dossier
//   temporaire du système).
module.exports = async function mecaRenduModerne(page, env) {
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.goto(env.url);
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && __mw.S && window.__mwj && typeof MWG !== 'undefined' && typeof MWRENDU !== 'undefined', null,
    { timeout: 30000 });
  await attendre(800);
  const e = (f, a) => page.evaluate(f, a);
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();

  // une voiture de client dans le garage, capot ouvert, le joueur devant
  await e(() => {
    MWC.hire('meca'); __mw.S.min = 600; __mw.S.flags.coinVu = true; __mwj.clear(); __mw.S.jobs.next = 1e12;
    const c = __mwj.spawn({ tpl: 'vidange', force: true, rend: false }), p = __mw.zone(c.zone).ponts[c.pont];
    __mw.teleport(p.x + Math.sin(p.ry) * 4.2 + Math.cos(p.ry) * 1.2, p.z + Math.cos(p.ry) * 4.2 - Math.sin(p.ry) * 1.2, p.ry + Math.PI - 0.25, -0.3);
    MWG.ensure(c);
  });
  await attendre(1200);
  await e(() => MWG.run('hood', 'hopen'));

  /* matières physiques présentes dans la scène, appels de dessin de la dernière image */
  const mesure = () => e(() => {
    let physiques = 0, vitres = 0;
    __mw.scene.traverse(o => {
      if (!o.isMesh || !o.material || Array.isArray(o.material)) return;
      if (o.material.userData.rendu === 'variante') {
        if (o.material.isMeshPhysicalMaterial) physiques++;
        if (o.material.name === 'vitre (reflets)') vitres++;
      }
    });
    return { ...MWRENDU.etat(), physiques, vitres, appels: __mw.renderer().info.render.calls };
  });
  const qualite = async n => {
    await e(n => { MWD.Q.auto = false; MWD.setQuality(n, false); }, n);
    await attendre(1800);
    return mesure();
  };

  const basse = await qualite('basse');
  verifier(!basse.env && !basse.post && basse.physiques === 0 && basse.vitres === 0,
    `qualité basse : le rendu moderne ne doit rien ajouter (${JSON.stringify(basse)})`);

  const moyenne = await qualite('moyenne');
  verifier(moyenne.env, 'qualité moyenne : pas de carte de reflets');
  verifier(!moyenne.post, 'qualité moyenne : le post-traitement ne doit pas être actif');
  verifier(moyenne.physiques > 0, 'qualité moyenne : aucune peinture ni vitre physique sur la voiture');
  verifier(moyenne.vitres > 0, 'qualité moyenne : les vitres du décor ne reflètent pas le ciel');
  await page.screenshot({ path: path.join(dossier, 'rendu-moyenne-garage.png') });

  const haute = await qualite('haute');
  verifier(haute.env && haute.post, `qualité haute : reflets ou post-traitement absents (${JSON.stringify(haute)})`);
  // le post-traitement n'ajoute que ses passes plein écran (les budgets du jeu sont mesurés par 29-meca-perf)
  await e(() => { MWRENDU.reglages.post = false; });
  await attendre(600);
  const sansPost = await mesure();
  await e(() => { MWRENDU.reglages.post = true; });
  await attendre(600);
  const avecPost = await mesure();
  verifier(avecPost.appels - sansPost.appels <= 8,
    `le post-traitement ajoute ${avecPost.appels - sansPost.appels} appels de dessin (${sansPost.appels} → ${avecPost.appels})`);
  await page.screenshot({ path: path.join(dossier, 'rendu-haute-garage.png') });

  // chaque effet se coupe et se remet sans erreur
  for (const r of [{ ao: false }, { bloom: false }, { fxaa: false }, { post: false }, {}]) {
    await e(r => Object.assign(MWRENDU.reglages, { post: true, ao: true, bloom: true, fxaa: true }, r), r);
    await attendre(400);
  }

  // la carte de reflets suit le ciel : jour, coucher, nuit (captures de la rue)
  const cles = new Set();
  for (const [nom, h] of [['jour', 12], ['coucher', 18.85], ['nuit', 23]]) {
    await e(h => { __mw.S.min = Math.round(h * 60); __mw.teleport(-26, 8, -1.57, 0); }, h);
    await attendre(3200);
    cles.add(await e(() => MWRENDU.env() && MWRENDU.etat().cleEnv));
    await page.screenshot({ path: path.join(dossier, `rendu-haute-rue-${nom}.png`) });
  }
  verifier(cles.size === 3, 'la carte de reflets ne suit pas le ciel');

  const retour = await qualite('basse');
  verifier(!retour.post && retour.physiques === 0 && retour.vitres === 0, `retour en basse : matières d'origine non remises (${JSON.stringify(retour)})`);

  return `moyenne : ${moyenne.physiques} matières physiques, ${moyenne.vitres} vitres ; haute : post-traitement${haute.fxaa ? ' + FXAA' : ' + MSAA'}, `
    + `${sansPost.appels} → ${avecPost.appels} appels ; retour en basse propre`;
};
module.exports.titre = 'mécanicien : rendu moderne (reflets du ciel, peinture vernie, post-traitement en haute, rien en basse)';
module.exports.appareil = 'bureau';
