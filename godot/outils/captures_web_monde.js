'use strict';
// Captures de la VERSION WEB (référence) aux mêmes cadrages que tests/plans/monde.gd (lot 2 : la ville), pour les
// comparaisons web / Godot. Usage (depuis la racine du dépôt) : node godot/outils/captures_web_monde.js
// Avec l'argument « regions » : seulement les vues des régions (lot 11, cadrages de tests/plans/regions.gd).
// Enregistre godot/captures/monde_web_*.png, regions_web_*.png et carte_web_*.png (1280 × 720) ; planches : python3 godot/outils/comparaisons_monde.py
const path = require('path');
const http = require('http');
const fs = require('fs');
const { chromium } = require('playwright');
const { installer } = require('../../tests/outils-monde.js');

const RACINE = path.resolve(__dirname, '../..');
const SORTIE = path.resolve(__dirname, '../captures');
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
const attendre = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  const s = await serveur();
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await nav.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await attendre(1500);
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    if (await page.waitForFunction(() => window.__mw && window.__mw.S, null, { timeout: 45000 }).then(() => true, () => false)) break;
  }
  await attendre(1500);
  await installer(page);
  // cadrages : [nom, minute, point de téléportation, caméra : [garage | null, x, y, z, cible x, y, z]] ;
  // avec un garage, (x, z) sont les coordonnées (u, v) de son repère (z.loc), comme Garage.W dans Godot
  const vues = [
    ['monde_web_rue_jour', 630, 'g1', ['garage1', null, 32, 4.2, -22, 0, 2.0, -6]],
    ['monde_web_rue_nuit', 1350, 'g1', ['garage1', null, 32, 4.2, -22, 0, 2.0, -6]],
    ['monde_web_garage1_exterieur', 570, 'g1', ['garage1', null, 14, 2.4, -30, 0, 2.6, -8]],
    ['monde_web_garage1_interieur', 600, 'g1', ['garage1', null, 10, 1.65, -6, -4, 1.0, 6]],
    ['monde_web_garage1_atelier', 600, 'g1', ['garage1', 'loc', 2, 1.7, 3, -2, 1.4, 19]],
    ['monde_web_garage2_exterieur', 660, 'g2', ['garage2', 'loc', 14, 3.0, -22, -2, 3.2, 0]],
    ['monde_web_garage2_interieur', 660, 'g2', ['garage2', 'loc', 12, 2.0, 2, -8, 1.0, 16]],
    ['monde_web_garage3_exterieur', 990, 'g3', ['garage3', 'loc', -12, 2.6, -20, 2, 3.4, 0]],
    ['monde_web_garage3_interieur', 900, 'g3', ['garage3', 'loc', -13, 2.0, 2.2, 4, 1.0, 10]],
    ['monde_web_ville_haut', 720, [0, 40], [null, null, -30, 25, 60, 20, 2, 0]],
    ['monde_web_ville_rue', 720, [0, 60], [null, null, 3, 2.2, 90, 0, 1.5, 20]],
  ];
  const regions = [
    ['autoroute', 11.5, -6, 3.0, 560, 30, 1.0, 760], ['echangeur', 12, -70, 35, 370, 0, 0, 430],
    ['pins_avenue', 16, 5, 2.2, 1180, -5, 2.0, 1300], ['pins_nuit', 21.5, 5, 2.2, 1180, -5, 2.0, 1300],
    ['port_entree', 10.5, 1700, 2.4, 434, 1850, 4.0, 428], ['port_haut', 15, 1700, 95, 720, 1960, 0, 400],
    ['valcombe_village', 17, -1370, 2.4, 432, -1455, 7.0, 400], ['peage', 11, -6, 2.6, 522, -3, 3.0, 560],
    ['aire', 11, 400, 9, 436, 480, 0, 500], ['sport', 16, -152, 2.4, 780, -120, 3.0, 802],
    ['montagne_corniche', 10.5, 783, 2.4, -1040, 740, 14, -1250], ['montagne_port', 17, 960, 2.4, -1558, 1085, 8, -1620],
    ['campagne_a2', 11, 180, 3.0, 437, 330, 3.0, 432], ['campagne_rn3', 10, -700, 2.4, -2, -800, 3.0, 0],
    ['campagne_hameau', 17, -151, 2.4, 655, -148, 4.0, 760], ['campagne_haut', 15, 420, 90, 760, 180, 0, 480],
  ].map(([nom, h, ...c]) => ['regions_web_' + nom, h * 60, [c[0] + 3, c[2] + 10], [null, null, ...c]]);
  const seulementRegions = process.argv[2] === 'regions';
  for (const [nom, minute, ou, cam] of seulementRegions ? regions : vues) {
    await page.evaluate(([m, ou, cam]) => {
      const [id, mode, x, y, z, cx, cy, cz] = cam;
      let c;
      if (!id) c = [x, y, z, cx, cy, cz];
      else {
        const q = __mw.zone(id);
        if (mode === 'loc') { const a = q.loc(x, z), b = q.loc(cx, cz); c = [a.x, y, a.z, b.x, cy, b.z]; }
        else c = [q.x + x, y, q.z + z, q.x + cx, cy, q.z + cz];
      }
      const t = Array.isArray(ou) ? ou : (() => { const q = __mw.zone({ g1: 'garage1', g2: 'garage2', g3: 'garage3' }[ou]); return [q.porte.x, q.porte.z - 20 * q.n.z]; })();
      __mw.teleport(t[0], t[1], 0);
      __mw.S.min = m;
      if (!id && typeof MWR !== 'undefined') MWR.ensure(x, z, true);
      __monde.camera(c);
    }, [minute, ou, cam]);
    await attendre(2600);
    await page.screenshot({ path: path.join(SORTIE, nom + '.png') });
    console.log('Capture web :', nom);
  }
  // lot 7 : grande carte (M) et mini-carte, joueur sur la Rue Principale, repère sur Maison Aurèle
  if (!process.env.SANS_CARTE && !seulementRegions) {
    await page.evaluate(() => { __monde.camera(null); __mw.teleport(-40, 1.9, Math.PI / 2); __mw.S.min = 600; __mw.setMarker('garage3'); });
    await attendre(2500);
    await page.screenshot({ path: path.join(SORTIE, 'carte_web_minicarte.png') });
    await page.keyboard.press('m');
    await attendre(1500);
    await page.screenshot({ path: path.join(SORTIE, 'carte_web_grande.png') });
    await page.keyboard.press('m');
    console.log('Capture web : carte_web_minicarte, carte_web_grande');
  }
  await nav.close();
  s.close();
})().catch((e) => { console.error(e); process.exit(1); });
