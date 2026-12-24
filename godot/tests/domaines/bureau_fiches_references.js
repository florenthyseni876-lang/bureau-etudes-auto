'use strict';
// Valeurs de RÉFÉRENCE des fiches chiffrées de chaque étape de conception (js/16 : engineData, stageData, gearData), lues dans la page web.
// Usage (depuis la racine du dépôt) : node godot/tests/domaines/bureau_fiches_references.js
// Écrit godot/tests/domaines/bureau_fiches_references.json, lu par tests/domaines/bureau.gd (voitures de bureau_vehicules_references.json).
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
  const cas = JSON.parse(fs.readFileSync(path.join(__dirname, 'bureau_vehicules_references.json'), 'utf8')).cas.slice(0, 26);
  const d = await page.evaluate((cas) => {
    const S = (0, eval)('S'), M = (0, eval)('M'), ui = (0, eval)('ui'), garde = JSON.parse(JSON.stringify(S)), sortie = [];
    let trace = null; const dessiner = window.lineChart;
    window.lineChart = (o) => { trace = o.pts; return dessiner(o); };
    const texte = (n) => n.textContent.replace(/\s+/g, ' ').trim();
    const lire = (html) => {
      const b = document.createElement('div'); b.innerHTML = html;
      const dl = b.querySelector('dl.facts'), me = b.querySelector('.meters');
      return { faits: [...dl.children].map((x) => { const u = x.querySelector('small'), v = x.querySelector('dd').cloneNode(true); if (u) v.querySelector('small').remove(); return [texte(x.querySelector('dt')), texte(v), u ? texte(u) : '']; }),
        notes: me ? [...me.children].map((x) => [texte(x.querySelector('.m-l')), texte(x.querySelector('.m-v'))]) : [], table: [...b.querySelectorAll('tbody tr')].map((x) => [...x.children].map(texte)), b };
    };
    for (const c of cas) {
      Object.assign(S, DEF, c.S); M.E = computeEngine(S); M.C = computeCar(S, M.E);
      const r = { nom: c.nom, S: c.S, etapes: {} };
      for (const t of ['moteur', 'carrosserie', 'transmission', 'trains', 'habitacle']) {
        ui.tab = t; const l = lire(t === 'moteur' ? engineData() : stageData());
        const equilibre = l.b.querySelector('.gauge'); delete l.b;
        if (t === 'moteur') l.table = l.table.filter((x) => x.length === 3);
        if (t === 'transmission') l.trace = trace;
        if (equilibre) l.equilibre = equilibre.getAttribute('aria-label').split(' : ')[1];
        r.etapes[t] = l;
      }
      sortie.push(r);
    }
    window.lineChart = dessiner; Object.assign(S, garde); return sortie;
  }, cas);
  const sortie = path.join(__dirname, 'bureau_fiches_references.json');
  fs.writeFileSync(sortie, JSON.stringify({ _source: 'version web (js/16), lu par godot/tests/domaines/bureau_fiches_references.js', cas: d }) + '\n');
  console.log(`${d.length} voitures → ${sortie} (${Math.round(fs.statSync(sortie).size / 1024)} Ko)`);
  await nav.close();
  s.close();
})();
