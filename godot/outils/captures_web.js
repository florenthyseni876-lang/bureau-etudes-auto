'use strict';
// Captures de la VERSION WEB (référence) aux mêmes types de vues que le prototype Godot, pour comparer.
// Usage (depuis la racine du dépôt) : node godot/outils/captures_web.js
// Sert le dépôt en local, ouvre le mode « Carrière de mécanicien » dans Chromium (Playwright), règle l'heure,
// place le joueur et la caméra, puis enregistre godot/captures/web_*.png (1280 × 720).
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
  const url = `http://127.0.0.1:${s.address().port}/`;
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await nav.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(url, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await attendre(1500);
  // le bouton « Carrière de mécanicien » ; on réessaie si le mode ne s'ouvre pas (page encore en chargement)
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    const ouvert = await page.waitForFunction(() => window.__mw && window.__mw.S, null, { timeout: 45000 }).then(() => true, () => false);
    if (ouvert) break;
    console.log('Le mode ne s\'est pas ouvert, nouvel essai…');
  }
  await attendre(1500);
  await installer(page);
  const g = await page.evaluate(() => { const z = __mw.zone('garage1'); const c = __mw.playerCar(); return { x: z.x, z: z.z, w: z.w, d: z.d, side: z.side, ponts: z.ponts.map(p => [p.x, p.z, p.ry]), voiture: [c.x, c.z] }; });
  console.log('Garage du Coin (web) :', JSON.stringify(g));
  // vues : [nom, minute du jour, [x, y, z, cible x, cible y, cible z] ou null (caméra du jeu), préparation]
  const gx = g.x, gz = g.z;
  const vues = [
    ['web_rue_jour', 630, [gx + 32, 4.2, gz - 22, gx, 2.0, gz - 6]],
    ['web_rue_nuit', 1350, [gx + 32, 4.2, gz - 22, gx, 2.0, gz - 6]],
    ['web_garage_exterieur', 570, [gx + 14, 2.4, gz - 30, gx, 2.6, gz - 8]],
    ['web_garage_interieur', 600, [gx + 10, 1.65, gz - 6, gx - 4, 1.0, gz + 6]],
    ['web_voiture_poursuite', 900, null, async () => { await page.evaluate(() => { const c = __mw.playerCar(); __mw.teleport(c.x + 2, c.z, 0); }); await page.keyboard.press('f'); }],
  ];
  for (const [nom, minute, cam, prep] of vues) {
    if (prep) await prep();
    await page.evaluate(([m, c]) => { __mw.S.min = m; __monde.camera(c); }, [minute, cam]);
    await attendre(2500);
    await page.screenshot({ path: path.join(SORTIE, nom + '.png') });
    console.log('Capture web :', nom);
  }
  await nav.close();
  s.close();
})().catch((e) => { console.error(e); process.exit(1); });
