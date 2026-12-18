'use strict';
// Captures des PANNEAUX DE L'ATELIER dans la version web (référence), dans les mêmes situations que les plans Godot
// (tests/plans/atelier.gd), puis planches de comparaison côte à côte (web à gauche, Godot à droite).
// Usage (depuis la racine du dépôt, après godot/outils/captures.sh atelier_…) : node godot/tests/domaines/atelier_captures_web.js
// Écrit godot/captures/web_atelier_*.png et godot/captures/comparaison_atelier_*.png (python3 + Pillow pour l'assemblage).
const path = require('path');
const http = require('http');
const fs = require('fs');
const { execFileSync } = require('child_process');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../../..');
const SORTIE = path.resolve(__dirname, '../../captures');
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

// [nom, capture Godot, titre, préparation dans la page]
const VUES = [
  ['panneau_roues', 'atelier_panneau_roues', 'Roues avant : plaquettes démontées (Peugeot 308)', () => {
    const J = __mwj; J.clear(); __mw.S.xp.freinage = 210;
    const c = J.spawn({ tpl: 'frein_av', silencieux: true }); const t = MWCARS.tuple('p308');
    Object.assign(c, { marque: t[0], modele: t[1], kind: t[2], mdl: 'p308' }); c.st.lifted = 1; c.st.av = 1; c.insp.disq_av = 1;
    J.L.doDep(c, 'plaq_av'); __mw.S.inv.push({ k: 'neuve', id: 'plaq_av', src: 'etagere' }); J.openPoint(c.id, 'FL'); }],
  ['facture', 'atelier_facture', 'Rendre la voiture : facture (Golf VII, révision)', () => {
    const J = __mwj; J.clear(); const c = J.spawn({ tpl: 'revision', silencieux: true }); const t = MWCARS.tuple('golf7');
    Object.assign(c, { marque: t[0], modele: t[1], kind: t[2], mdl: 'golf7', fp: 1.2, rend: false, promis: 1e9 });
    for (const id of c.ordre) c.done[id] = 1; J.rendre(c); }],
  ['etagere', 'atelier_etagere', 'Étagère de pièces (révision complète)', () => {
    const J = __mwj; J.clear(); __mw.S.inv.length = 0; J.spawn({ tpl: 'rev_c', silencieux: true });
    while (MWST.qty('garage1', 'liquide_frein') > 0) MWST.take('garage1', 'liquide_frein'); J.etagere('garage1'); }],
  ['ordinateur', 'atelier_ordinateur', 'Commande en ligne (Pièces Auto Express)', () => { MWST.order('garage1', { courroie_dist: 1 }, 'next'); MWST.site('garage1'); }],
  ['carnet', 'atelier_carnet', "Carnet d'atelier", () => { __mw.S.xp = { entretien: 130, freinage: 60, liaison: 20 }; __mwj.openCarnet(); }],
];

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
    if (await page.waitForFunction(() => window.__mw && __mw.S && window.__mwj, null, { timeout: 45000 }).then(() => true, () => false)) break;
  }
  await attendre(1500);
  await page.evaluate(() => { MWC.hire('meca'); __mw.S.min = 600; __mw.S.flags.coinVu = true; __mw.S.jobs.next = 1e12; if (typeof MWG !== 'undefined') MWG.set({ classic: true });
    const z = __mw.zone('garage1'); __mw.teleport(z.x, z.z, 0); });
  await attendre(800);
  for (const [nom, godot, titre, prep] of VUES) {
    await page.evaluate(() => __mw.closePanel && __mw.closePanel());
    await page.evaluate(prep);
    await attendre(700);
    const web = path.join(SORTIE, `web_atelier_${nom}.png`);
    await page.screenshot({ path: web });
    const g = path.join(SORTIE, `${godot}.png`);
    const sortie = path.join(SORTIE, `comparaison_atelier_${nom}.png`);
    if (fs.existsSync(g)) {
      execFileSync('python3', ['-I', '-c', `
import sys
from PIL import Image, ImageDraw, ImageFont
try:
    f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 15)
except OSError:
    f = ImageFont.load_default()
a, b = Image.open(sys.argv[1]).convert('RGB'), Image.open(sys.argv[2]).convert('RGB')
W = Image.new('RGB', (1280, 360 + 34), (18, 20, 24))
W.paste(a.resize((640, 360)), (0, 34)); W.paste(b.resize((640, 360)), (640, 34))
d = ImageDraw.Draw(W)
d.text((10, 8), 'Version web (référence)', fill=(230, 230, 230), font=f); d.text((650, 8), 'Godot · ' + sys.argv[4], fill=(250, 190, 70), font=f)
W.save(sys.argv[3])`, web, g, sortie, titre]);
      console.log('Comparaison :', sortie);
    } else console.log('Capture Godot absente :', g);
  }
  await nav.close();
  s.close();
})();
