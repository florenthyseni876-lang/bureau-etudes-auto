'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien (baie « aérée » et dessous lisible), pour chacune des voitures thermiques du catalogue :
//  1. depuis sous la voiture levée, le filtre à huile, le bouchon de vidange du carter et le bouchon de vidange de la boîte se voient
//     (au moins deux des neuf positions accroupies ont un rayon libre : ni moteur, ni boîte, ni protection, ni berceau devant) ;
//  2. la protection sous moteur ne recouvre ni le filtre ni le bouchon de vidange.
//  3. recouvrement à l'écran : rien n'est caché derrière autre chose, vu de dessus (capot ouvert) et de dessous (voiture levée) ; les pièces
//     séparables de la baie sont écartées (js/44v) pour qu'on distingue chacune.
module.exports = async function mecaBaieAeree(page, env) {
  await page.setViewportSize({ width: 1000, height: 600 });
  await page.goto(env.url);
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot');
  await page.waitForFunction(() => window.__mw && __mw.S && window.__mwj && typeof MWUD !== 'undefined', null, { timeout: 15000 });
  await attendre(400);
  const e = (f, a) => page.evaluate(f, a);

  const dessous = await e(() => {
    const err = [], resume = [];
    for (const car of MWCARS.list) {
      if (car.ev) continue;
      const g = MWCARS.build(car, {}), moteur = MWCARS.engineMesh(car, { group: g });
      g.add(moteur); g.userData.bay = moteur;
      const A = moteur.userData.anchors, plaque = MWUD.plaque(g);
      for (const [nom, cle] of [['filtre à huile', 'oilFilterBout'], ['bouchon de vidange', 'oilPlug'], ['vidange de boîte', 'gbVidange']]) {
        if (!A[cle]) { err.push(`${car.id} : pas de repère « ${nom} »`); continue; }
        const v = MWUD.vueDessous(g, A[cle]);
        if (v.libres < 2) err.push(`${car.id} : ${nom} caché (${v.libres}/${v.total} positions)`);
      }
      if (plaque) for (const [nom, cle] of [['le filtre', 'oilFilter'], ['le bouchon', 'oilPlug']]) {
        const p = A[cle], b = plaque.boite;
        if (p && p.x > b.min.x - .1 && p.x < b.max.x + .1 && p.z > b.min.z - .1 && p.z < b.max.z + .1) err.push(`${car.id} : la protection recouvre ${nom}`);
      }
      resume.push(car.id);
      moteur.userData.dispose();
    }
    return { err, n: resume.length };
  });
  if (dessous.err.length) console.log('DETAIL35\n' + dessous.err.join('\n'));
  verifier(!dessous.err.length, `dessous : ${dessous.err.slice(0, 12).join(' | ')}`);
  verifier(dessous.n >= 37, `trop peu de voitures contrôlées (${dessous.n})`);
  // 3. recouvrement à l'écran : aucune pièce nommée de la baie n'est cachée derrière une autre
  //    dessus (capot ouvert) : chaque pièce est vue à au moins SEUIL_DESSUS de ses points depuis au moins une position (au-dessus ou penché) ;
  //    dessous (voiture levée) : la boîte et son carter-pan sont vus à au moins SEUIL_DESSOUS.
  // la courroie est une boucle fine : on voit surtout les poulies ; le carter-pan de la boîte se travaille voiture levée (contrôlé vu de dessous) :
  // sur une propulsion à boîte longitudinale, il est sous le tunnel, derrière le tablier, donc normalement caché capot ouvert
  const SEUIL_DESSUS = .25, SEUIL_DESSOUS = .4, SEUILS_PARTICULIERS = { sp_belt: .12, p_gbPan: 0 };
  const voitures = (process.env.CARS_RECOUVREMENT || 'clio4,bmw320d,p911,tiguan2,a110,mustang').split(',');
  const rec = await e(([voitures, seuilHaut, seuilBas, particuliers]) => {
    const err = [], resume = [];
    for (const id of voitures) {
      const car = MWCARS.get(id), g = MWCARS.build(car, {}), moteur = MWCARS.engineMesh(car, { group: g });
      g.add(moteur); g.userData.bay = moteur;
      const haut = MWAE.recouvrement(g, 'dessus'), bas = MWAE.recouvrement(g, 'dessous');
      for (const k in haut) if (haut[k] < (particuliers[k] != null ? particuliers[k] : seuilHaut)) err.push(`${id} : « ${k.replace(/^(sp_|p_)/, '')} » vue de dessus à ${Math.round(haut[k] * 100)} %`);
      for (const k of ['p_gearbox', 'p_gbPan']) if (bas[k] != null && bas[k] < seuilBas) err.push(`${id} : « ${k.replace(/^p_/, '')} » vue de dessous à ${Math.round(bas[k] * 100)} %`);
      const mini = Math.min(...Object.values(haut));
      resume.push(`${id} ${Math.round(mini * 100)} %`);
      moteur.userData.dispose();
    }
    return { err, resume };
  }, [voitures, SEUIL_DESSUS, SEUIL_DESSOUS, SEUILS_PARTICULIERS]);
  if (rec.err.length) console.log('DETAIL35 recouvrement\n' + rec.err.join('\n'));
  verifier(!rec.err.length, `pièces cachées derrière d'autres : ${rec.err.slice(0, 10).join(' | ')}`);
  return `${dessous.n} voitures : filtre, bouchons de vidange visibles d'en dessous ; pièce la moins visible de dessus : ${rec.resume.join(', ')}`;
};
module.exports.titre = 'mécanicien : filtre à huile et bouchons visibles depuis le dessous (toutes les voitures)';
module.exports.appareil = 'bureau';
