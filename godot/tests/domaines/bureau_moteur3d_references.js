'use strict';
// Valeurs de RÉFÉRENCE du moteur en 3D (js/07, 07b) : pièces, explications et encombrement de chacune.
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_moteur3d_references.js
// Écrit godot/tests/domaines/bureau_moteur3d_references.json, lu par tests/domaines/bureau.gd : pour chaque moteur, la liste de ses pièces
// [nom, explication, genre, boîte englobante en mm].
const path = require('path');
const http = require('http');
const fs = require('fs');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../../..');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png', '.svg': 'image/svg+xml', '.webmanifest': 'application/manifest+json' };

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
  const s = await serveur();
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await nav.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    const ouvert = await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwj, null, { timeout: 45000 }).then(() => true, () => false);
    if (ouvert) break;
  }
  await new Promise((r) => setTimeout(r, 1000));
  const d = await page.evaluate(() => {
    const garde = JSON.parse(JSON.stringify(S)), MO = ENGINES.flatMap(([, l]) => l), cas = [];
    const keep = { E: M.E, C: M.C, E3, sel: ui.sel, v: ui.eview };
    const T = window.THREE || THREE, essais = MO.filter((_, i) => i % 2 === 0).map((x) => x[1]);
    const tous = Object.keys(CFG);
    for (const c of tous) {
      essais.push({ config: c, fuelSys: 'carb', valvetrain: 'ohv', manifold: 'cast', cat: 'none' });
      essais.push({ config: c, aspiration: 'biturbo', boost: 1.1, intercooler: 'water', valvetrain: 'dohc4', manifold: 'race' });
      essais.push({ config: c, aspiration: 'sc', scType: 'roots', boost: 0.5, valvetrain: 'sohc', sump: 'dry' });
    }
    for (const x of essais) {
      Object.assign(S, DEF, ENG_BASE, x); sanitize();
      M.E = computeEngine(S); ui.eview = '3d';
      E3 = { scene: new T.Scene(), root: null, parts: [], anim: null, sig: '', R: 600, hl: new T.MeshStandardMaterial({ color: 0xffb800 }), shown: [], pinEls: [], cv: { clientWidth: 100, clientHeight: 100 }, cam: new T.PerspectiveCamera(), renderer: { setSize() {}, render() {} }, w: 0, h: 0 };
      window.__sansAretes = true; build3D(); window.__sansAretes = false;
      engTheta = 0.7; draw3D();   // place les pièces mobiles
      E3.root.position.set(0, 0, 0); E3.root.updateMatrixWorld(true);
      const pieces = E3.parts.map((p) => {
        const bb = new T.Box3();
        for (const me of p.meshes) me.traverse((o) => {
          if (!o.isMesh) return;
          const a = o.geometry.attributes.position, v = new T.Vector3();
          for (let i = 0; i < a.count; i++) bb.expandByPoint(v.fromBufferAttribute(a, i).applyMatrix4(o.matrixWorld));
        });
        const f = (v) => [v.x, v.y, v.z].map((q) => Math.round(q * 10) / 10);
        return [p.name, p.desc, p.shell ? 'shell' : p.inner ? 'inner' : p.keep ? 'keep' : '', bb.isEmpty() ? null : [f(bb.min), f(bb.max)]];
      });
      cas.push({ S: JSON.parse(JSON.stringify(S)), pieces });
    }
    for (const k in S) if (!(k in garde)) delete S[k];
    Object.assign(S, garde); M.E = keep.E; M.C = keep.C; E3 = keep.E3; ui.sel = keep.sel; ui.eview = keep.v;
    return cas;
  });
  const sortie = path.join(__dirname, 'bureau_moteur3d_references.json');
  const DEF = JSON.parse(fs.readFileSync(path.resolve(__dirname, '../../donnees/bureau_etudes.json'), 'utf8')).DEF;
  for (const c of d) c.S = Object.fromEntries(Object.entries(c.S).filter(([k, v]) => JSON.stringify(v) !== JSON.stringify(DEF[k])));
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/07, 07b), calculé par godot/tests/domaines/bureau_moteur3d_references.js', cas: d }) + '\n');
  console.log(`${d.length} moteurs, ${d.reduce((n, c) => n + c.pieces.length, 0)} pièces → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
