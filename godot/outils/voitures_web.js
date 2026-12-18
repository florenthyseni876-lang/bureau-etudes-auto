'use strict';
// Lot Voitures : références de la VERSION WEB pour comparer avec Godot.
//  1. photos « studio » (profil, 3/4 avant, 3/4 arrière) de quelques modèles, rendues comme tests/scenarios/52-meca-studio.js,
//     assemblées en godot/captures/web_voitures_planche.png (même mise en page que voitures_planche_studio.png) ;
//  2. performances MWPHYS.performances (0-100 km/h, vitesse maxi) de dix modèles → godot/donnees_test/perf_web.json n'existe pas :
//     on les écrit dans godot/captures/voitures_perf_web.json (lues par le test « 0-100 et vmax comparés au web »).
// Usage (racine du dépôt) : node godot/outils/voitures_web.js [id,id,…]   (nécessite Playwright et Pillow pour l'assemblage)
const path = require('path');
const http = require('http');
const fs = require('fs');
const { execFileSync } = require('child_process');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../..');
const SORTIE = path.resolve(__dirname, '../captures');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.webmanifest': 'application/manifest+json' };
const SELECTION = ['clio5', 'twingo2', 'c3', 'golf7', 'p308', 'bmw320d', 'classe_s', 'passat8sw', 'p3008', 'kangoo2', 'a110', 'mustang'];
const PERF = ['clio4', 'clio5', 'golf7', 'p308', 'bmw320d', 'passat8sw', 'p3008', 'xc60', 'zoe', 'm3g80', 'a110', 'mustang'];

function serveur() {
  return new Promise((ok) => {
    const s = http.createServer((req, res) => {
      const p = path.join(RACINE, decodeURIComponent(req.url.split('?')[0]).replace(/\/$/, '/index.html'));
      if (!p.startsWith(RACINE) || !fs.existsSync(p) || fs.statSync(p).isDirectory()) { res.writeHead(404); res.end(); return; }
      res.writeHead(200, { 'Content-Type': TYPES[path.extname(p)] || 'application/octet-stream' });
      fs.createReadStream(p).pipe(res);
    });
    s.listen(0, '127.0.0.1', () => ok(s));
  });
}

(async () => {
  const ids = process.argv[2] ? process.argv[2].split(',') : SELECTION;
  const s = await serveur();
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await nav.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    if (await page.waitForFunction(() => window.__mw && window.__mwcars && window.__mwphys, null, { timeout: 45000 }).then(() => true, () => false)) break;
  }
  const perf = await page.evaluate((liste) => {
    const o = {};
    for (const id of liste) { const p = __mwphys.performances(__mwphys.specModele(id)); o[id] = [+p.t100.toFixed(2), +p.vmax.toFixed(1)]; }
    return o;
  }, PERF);
  fs.writeFileSync(path.join(SORTIE, 'voitures_perf_web.json'), JSON.stringify(perf, null, 1));
  console.log('Performances web :', JSON.stringify(perf));
  const images = await page.evaluate(async (liste) => {
    const T = THREE, W = 800, H = 450;
    const cv = document.createElement('canvas');
    cv.width = W; cv.height = H;
    const R = new T.WebGLRenderer({ canvas: cv, antialias: true, preserveDrawingBuffer: true });
    R.outputColorSpace = T.SRGBColorSpace;
    R.toneMapping = T.ACESFilmicToneMapping;
    const sc = new T.Scene();
    sc.background = new T.Color(0xc9d3dc);
    sc.add(new T.HemisphereLight(0xcfe4ff, 0x6a6a58, 0.9 * Math.PI));
    const sun = new T.DirectionalLight(0xfff0d0, 0.9 * Math.PI);
    sun.position.set(4, 8, 5);
    sc.add(sun);
    const sol = new T.Mesh(new T.PlaneGeometry(60, 60), new T.MeshLambertMaterial({ color: 0x8a8d90 }));
    sol.rotation.x = -Math.PI / 2;
    sc.add(sol);
    const cam = new T.PerspectiveCamera(28, W / H, 0.1, 100);
    const vues = [[1, 0, 0.32], [0.78, 0.62, 0.38], [0.78, -0.62, 0.38]];
    const out = {};
    for (const id of liste) {
      const car = __mwcars.get(id), g = MW.carMesh({ model: id, color: 0x9a1f24, bay: false });
      sc.add(g);
      const d = Math.max(car.L, 3.6) * 1.75;
      out[id] = [];
      for (const v of vues) {
        cam.position.set(v[0] * d, car.H * 0.5 + v[2] * d * 0.35, v[1] * d);
        cam.lookAt(0, car.H * 0.45, 0);
        R.render(sc, cam);
        out[id].push(cv.toDataURL('image/png'));
      }
      sc.remove(g);
    }
    return out;
  }, ids);
  const dossier = fs.mkdtempSync(path.join(require('os').tmpdir(), 'voitures-web-'));
  const fichiers = [];
  for (const id of ids) {
    images[id].forEach((url, k) => {
      const f = path.join(dossier, `${id}-${k}.png`);
      fs.writeFileSync(f, Buffer.from(url.split(',')[1], 'base64'));
      fichiers.push(f);
    });
  }
  // assemblage : 3 vues par ligne, 400 × 225 par vue, bandeau de 26 px (comme la planche Godot)
  const py = `
import sys
from PIL import Image
ids, dossier, sortie = sys.argv[1].split(','), sys.argv[2], sys.argv[3]
lw, lh = 400, 225
pl = Image.new('RGB', (lw * 3, (lh + 26) * len(ids)), (18, 20, 23))
for n, i in enumerate(ids):
    for k in range(3):
        im = Image.open(f'{dossier}/{i}-{k}.png').convert('RGB').resize((lw, lh), Image.LANCZOS)
        pl.paste(im, (k * lw, n * (lh + 26) + 26))
pl.save(sortie)
`;
  execFileSync('python3', ['-c', py, ids.join(','), dossier, path.join(SORTIE, 'web_voitures_planche.png')]);
  console.log('Planche web : web_voitures_planche.png');
  await nav.close();
  s.close();
})().catch((e) => { console.error(e); process.exit(1); });
