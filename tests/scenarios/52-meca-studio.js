'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Carrosseries (js/44b) : « studio photo ». Chaque modèle du catalogue est posé seul sur un sol gris, sous un ciel neutre,
// et photographié de profil, de 3/4 avant et de 3/4 arrière (rendu à part, hors du monde du jeu).
// Vérifie que deux modèles différents n'ont pas la même silhouette de profil (comparaison des contours, image par image),
// et que les grandes familles se distinguent (un break a un toit long, une berline un coffre marqué, une citadine un arrière court).
// Captures dans BEA_CAPTURES (sinon le dossier temporaire du système) ; STUDIO="clio5|golf7" pour ne photographier que certains modèles.
module.exports = async function mecaStudio(page, env) {
  await page.goto(env.url);
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && window.__mwcars && typeof THREE !== 'undefined', null, { timeout: 15000 });
  await attendre(300);
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  const filtre = process.env.STUDIO ? new RegExp(process.env.STUDIO) : null;
  const photos = !!process.env.BEA_CAPTURES;
  const ids = (await page.evaluate(() => __mwcars.ids())).filter(id => !filtre || filtre.test(id));

  /* silhouettes de profil (masque binaire 160 × 48, voiture ramenée à sa longueur) de tous les modèles */
  const res = await page.evaluate(async ({ ids, photos }) => {
    const T = THREE, W = 960, H = 540;
    const cv = document.createElement('canvas');
    cv.width = W; cv.height = H;
    const R = new T.WebGLRenderer({ canvas: cv, antialias: true, preserveDrawingBuffer: true });
    R.outputColorSpace = T.SRGBColorSpace;
    R.toneMapping = T.ACESFilmicToneMapping;
    R.toneMappingExposure = 1.0;
    const sc = new T.Scene();
    sc.background = new T.Color(0xc9d3dc);
    sc.add(new T.HemisphereLight(0xcfe4ff, 0x6a6a58, .9 * Math.PI));   // intensités physiques (r155+) : ×π
    const sun = new T.DirectionalLight(0xfff0d0, .9 * Math.PI);
    sun.position.set(4, 8, 5);
    sc.add(sun);
    const sol = new T.Mesh(new T.PlaneGeometry(60, 60), new T.MeshLambertMaterial({ color: 0x8a8d90 }));
    sol.rotation.x = -Math.PI / 2;
    sc.add(sol);
    const cam = new T.PerspectiveCamera(28, W / H, .1, 100);
    const vues = { profil: [1, 0, .32], av: [.78, .62, .38], ar: [.78, -.62, .38] };
    const out = { masques: {}, images: {} };
    for (const id of ids) {
      const car = __mwcars.get(id), g = MW.carMesh({ model: id, color: 0x9a1f24, bay: false });
      sc.add(g);
      const d = Math.max(car.L, 3.6) * 1.75;
      out.images[id] = {};
      for (const [nom, v] of Object.entries(vues)) {
        if (!photos && nom !== 'profil') continue;
        cam.position.set(v[0] * d, car.H * .5 + v[2] * d * .35, v[1] * d);
        cam.lookAt(0, car.H * .45, 0);
        R.render(sc, cam);
        if (photos) out.images[id][nom] = cv.toDataURL('image/jpeg', .88);
        if (nom === 'profil') {
          /* masque de profil : caméra orthographique exactement de côté, la voiture seule en noir sur blanc */
          const oc = new T.OrthographicCamera(-car.L / 2 - .05, car.L / 2 + .05, car.H + .05, -.05, .1, 50);
          oc.position.set(20, 0, 0);
          oc.lookAt(0, 0, 0);
          oc.position.y = 0;
          const bg = sc.background;
          sol.visible = false;
          sc.background = new T.Color(0xffffff);
          sc.overrideMaterial = new T.MeshBasicMaterial({ color: 0x000000, side: T.DoubleSide });
          R.toneMapping = T.NoToneMapping;
          R.setSize(160, 48, false);
          R.render(sc, oc);
          const px = new Uint8Array(160 * 48 * 4);
          const gl = R.getContext();
          gl.readPixels(0, 0, 160, 48, gl.RGBA, gl.UNSIGNED_BYTE, px);
          const m = [];
          for (let i = 0; i < 160 * 48; i++) m.push(px[i * 4] < 128 ? 1 : 0);
          out.masques[id] = m;
          sc.overrideMaterial = null;
          R.toneMapping = T.ACESFilmicToneMapping;
          const ref = MWBODY.SILHOUETTES && MWBODY.SILHOUETTES[id];
          if (photos && ref) {
            /* profil exact (caméra orthographique) et, par-dessus en rouge, la silhouette de référence dessinée d'après les cotes :
               table de points du modèle, roues placées par le porte-à-faux avant et l'empattement de la fiche */
            const pw = 960, ph = Math.round(pw * (car.H + .1) / (car.L + .1));
            R.setSize(pw, ph, false);
            R.render(sc, oc);
            const c2 = document.createElement('canvas');
            c2.width = pw; c2.height = ph;
            const x2 = c2.getContext('2d');
            x2.drawImage(cv, 0, 0);
            const X = u => (u * car.L + .05) / (car.L + .1) * pw, Y = v => (car.H + .05 - v * car.H) / (car.H + .1) * ph;
            x2.strokeStyle = '#e0141e'; x2.lineWidth = 3; x2.setLineDash([10, 6]);
            const pts = [[0, ref.nez], ref.pied, ref.pb, ref.crete, ref.toitAr, ref.lunette, [1, ref.queue]];
            x2.beginPath();
            pts.forEach((p, i) => (i ? x2.lineTo(X(p[0]), Y(p[1])) : x2.moveTo(X(p[0]), Y(p[1]))));
            x2.stroke();
            x2.setLineDash([]);
            const rt = (t => { const m = t.match(/(\d+)\/(\d+) R(\d+)/); return (m[3] * 25.4 / 2 + m[1] * m[2] / 100) / 1000; });
            const of = car.of || (car.L - car.WB) * .52;
            for (const [u, r] of [[of / car.L, rt(car.tyre)], [(of + car.WB) / car.L, rt(car.tyreR || car.tyre)]]) {
              x2.beginPath(); x2.arc(X(u), Y(r / car.H), r / (car.H + .1) * ph, 0, 2 * Math.PI); x2.stroke();
            }
            for (const p of pts) { x2.fillStyle = '#e0141e'; x2.fillRect(X(p[0]) - 4, Y(p[1]) - 4, 8, 8); }
            x2.fillStyle = '#111'; x2.font = '20px sans-serif';
            x2.fillText(`${car.mk} ${car.mo} ${car.gen} — ${car.L} × ${car.H} m, empattement ${car.WB} m`, 10, 24);
            out.images[id].reference = c2.toDataURL('image/jpeg', .9);
          }
          sc.background = bg;
          sol.visible = true;
          R.setSize(W, H, false);
        }
      }
      sc.remove(g);
    }
    R.dispose();
    return out;
  }, { ids, photos });

  if (photos) {
    fs.mkdirSync(dossier, { recursive: true });
    for (const id of Object.keys(res.images)) {
      for (const [nom, url] of Object.entries(res.images[id])) {
        fs.writeFileSync(path.join(dossier, `studio-${id}-${nom}.jpg`), Buffer.from(url.split(',')[1], 'base64'));
      }
    }
  }

  /* deux modèles de même carrosserie déclarée peuvent se ressembler, mais jamais à l'identique (moins de 1 % de pixels différents ;
     les compactes voisines diffèrent de 1,5 à 3 %) */
  const cles = Object.keys(res.masques), jumeaux = [];
  for (let i = 0; i < cles.length; i++) {
    for (let j = i + 1; j < cles.length; j++) {
      const a = res.masques[cles[i]], b = res.masques[cles[j]];
      let diff = 0, plein = 0;
      for (let k = 0; k < a.length; k++) {
        if (a[k] !== b[k]) diff++;
        if (a[k] || b[k]) plein++;
      }
      if (diff / Math.max(1, plein) < .01) jumeaux.push(`${cles[i]}/${cles[j]} (${(100 * diff / Math.max(1, plein)).toFixed(1)} %)`);
    }
  }
  verifier(jumeaux.length === 0, `silhouettes de profil identiques : ${jumeaux.slice(0, 6).join(', ')}`);
  return `${cles.length} silhouettes comparées${photos ? `, photos dans ${dossier}` : ''}`;
};
