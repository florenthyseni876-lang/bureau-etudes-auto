'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien (baie « aérée » et dessous lisible), pour chacune des voitures thermiques du catalogue :
//  1. depuis sous la voiture levée, le filtre à huile, le bouchon de vidange du carter et le bouchon de vidange de la boîte se voient
//     (au moins deux des neuf positions accroupies ont un rayon libre : ni moteur, ni boîte, ni protection, ni berceau devant) ;
//  2. la protection sous moteur ne recouvre ni le filtre ni le bouchon de vidange.
// Les mesures de recouvrement à l'écran (vue de dessus capot ouvert, vue de dessous) sont dans la suite de ce fichier.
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
  return `${dessous.n} voitures : filtre, bouchons de vidange visibles d'en dessous`;
};
module.exports.titre = 'mécanicien : filtre à huile et bouchons visibles depuis le dessous (toutes les voitures)';
module.exports.appareil = 'bureau';
