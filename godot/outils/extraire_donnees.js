'use strict';
// Conversion des DONNÉES de la version web (référence) en fichiers JSON pour Godot : godot/donnees/*.json.
// À relancer après toute modification des données web :   node godot/outils/extraire_donnees.js
//
// Méthode : le jeu web est servi en local et ouvert dans Chromium (Playwright) ; on lit les données telles que le jeu les
// a chargées (catalogues complétés par les fichiers d'extension, champs calculés comme la capacité d'huile). Les quelques
// constantes non exportées (emplois, capacités des stocks…) sont lues dans le source : ce sont des littéraux simples.
// Les fonctions et les objets three.js sont ignorés : seules les données pures sont écrites.
const path = require('path');
const http = require('http');
const fs = require('fs');
const vm = require('vm');
const { chromium } = require('playwright');

const RACINE = path.resolve(__dirname, '../..');
const SORTIE = path.resolve(__dirname, '../donnees');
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

/* Lit le littéral `const NOM=…;` d'un fichier js/ (objet ou tableau sans appel de fonction) et l'évalue à part. */
function litteral(fichier, nom) {
  const src = fs.readFileSync(path.join(RACINE, 'js', fichier), 'utf8');
  const m = new RegExp(`const ${nom}\\s*=\\s*([\\[{])`).exec(src);
  if (!m) throw new Error(`${nom} introuvable dans ${fichier}`);
  let i = m.index + m[0].length - 1;
  const ouvrant = src[i];
  const fermant = ouvrant === '{' ? '}' : ']';
  let profondeur = 0;
  let chaine = null;
  const debut = i;
  for (; i < src.length; i++) {
    const c = src[i];
    if (chaine) {
      if (c === '\\') { i++; continue; }
      if (c === chaine) chaine = null;
      continue;
    }
    if (c === '"' || c === "'" || c === '`') { chaine = c; continue; }
    if (c === '/' && src[i + 1] === '*') { i = src.indexOf('*/', i + 2) + 1; continue; }
    if (c === ouvrant) profondeur++;
    else if (c === fermant && --profondeur === 0) break;
  }
  return vm.runInNewContext('(' + src.slice(debut, i + 1) + ')');
}

function ecrire(nom, source, donnees) {
  const contenu = {
    _source: source,
    _extrait_par: 'godot/outils/extraire_donnees.js (ne pas modifier à la main : relancer le script)',
    ...donnees,
  };
  fs.writeFileSync(path.join(SORTIE, nom + '.json'), JSON.stringify(contenu, null, 1) + '\n', 'utf8');
  const taille = fs.statSync(path.join(SORTIE, nom + '.json')).size;
  console.log(`  ${nom}.json (${(taille / 1024).toFixed(0)} Ko)`);
}

(async () => {
  fs.mkdirSync(SORTIE, { recursive: true });
  const s = await serveur();
  const nav = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await nav.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('pageerror', (e) => console.log('Erreur de la page :', e.message));
  await page.goto(`http://127.0.0.1:${s.address().port}/`, { waitUntil: 'load' });
  await page.waitForSelector('#hMeca', { state: 'visible', timeout: 60000 });
  await new Promise((r) => setTimeout(r, 1500));
  for (let essai = 0; essai < 4; essai++) {
    await page.click('#hMeca');
    const ouvert = await page.waitForFunction(() => window.__mw && window.__mw.S, null, { timeout: 45000 }).then(() => true, () => false);
    if (ouvert) break;
  }

  /* lecture dans la page : copie « pure » (sans fonctions ni objets three.js, sans références circulaires) */
  const d = await page.evaluate(() => {
    const pur = (v, vus = new WeakSet()) => {
      if (v === null || typeof v === 'number' || typeof v === 'string' || typeof v === 'boolean') return v;
      if (typeof v !== 'object') return undefined;
      if (vus.has(v)) return undefined;
      if (v.isObject3D || v.isMaterial || v.isBufferGeometry || v.isVector3 || v.isColor) return undefined;
      vus.add(v);
      if (Array.isArray(v)) {
        const l = v.map((x) => pur(x, vus)).filter((x) => x !== undefined);
        vus.delete(v);   /* liste partagée par deux catalogues (clientèles des garages) : seules les vraies boucles sont coupées */
        return l;
      }
      const o = {};
      for (const k of Object.keys(v)) {
        const x = pur(v[k], vus);
        if (x !== undefined) o[k] = x;
      }
      vus.delete(v);
      return o;
    };
    const voitures = MWCARS.list.map((c) => Object.assign(pur(c), {
      huile_l: MWCARS.oilL(c), nom_complet: MWCARS.fullName(c), libelle: MWCARS.label(c, {}),
    }));
    return {
      voitures,
      carrosseries: { defaut: pur(MWBODY.DEFAUT), familles: pur(MWBODY.FAMILLES), modeles: pur(MWBODY.MODELES), silhouettes: pur(MWBODY.SILHOUETTES) },
      pieces: pur(MWJ.PARTS_LIST),
      travaux: { modeles: pur(MWJ.TPL), taux_horaire: pur(MWJ.TAUX || (MWJ.noirData && MWJ.noirData.TAUX)), outils: pur(MWJ.OUTILS),
        competences: pur(MWJ.SKILLS), noms_competences: pur(MWJ.SK_NOM), essais: pur(MWJ.ESS_NOM),
        kilometrage_facteurs: pur(MWJ.KFAC || (MWJ.noirData && MWJ.noirData.KFAC)), inventaire_max: MWJ.INV_MAX,
        modeles_clients: pur(MWJ.noirData && MWJ.noirData.MODELS), noms_clients: pur(MWJ.noirData && MWJ.noirData.NOMS) },
      pannes: { pieces: pur(MWP.PD), modeles: pur(MWP.TPL), outils: pur(MWP.TOOLS), essais: pur(MWP.ESS), symptomes: pur(MWP.SYMP) },
      performances: MWCARS.list.map((c) => {
        const sp = MWPHYS.specModele(c.id);
        const perf = MWPHYS.performances(sp);
        const g = sp.gmp;
        return { id: c.id, t100: perf.t100, t50: perf.t50, vmax: perf.vmax,
          freinage_100: MWPHYS.simulerFreinage(sp, 100 / 3.6), rayon_5kmh: MWPHYS.simulerRayon(sp, 5 / 3.6),
          masse: sp.m, mu: sp.mu, a: sp.a, b: sp.b, h: sp.h, delta_max: sp.deltaMax, traction: sp.traction,
          gmp: { p_max: g.pMax, c_max: g.cMax, ralenti: g.ralenti, rpm_puissance: g.rpmPuissance, rpm_couple: g.rpmCouple, rouge: g.rouge,
            boite: g.boite, rendement: g.rendement, scx: g.SCx, r_roue: g.rRoue, inertie: g.inertie, v_limite: g.vLimite, v_haut: g.vHaut,
            rapports: g.rapports, ev: g.ev, diesel: g.diesel, turbo: g.turbo } };
      }),
      boites: MWCARS.list.map((c) => { const b = MWBOX.specOf(c); return { id: c.id, type: b.type, nom: b.nom, code: b.code || '', huile_l: b.huileL, huile: b.huile }; }),
      tuning: { emplacements: pur(MWTUNE.SLOTS), pieces: pur(MWTUNE.LIST), peintures: pur(MWTUNE.PAINTS), films: pur(MWTUNE.WRAPS),
        jantes: pur(MWTUNE.WHEELS), couleurs: pur(MWTUNE.COLORS), equipements: pur(MWTUNE.EQUIP), modeles: pur(MWTUNE.TPLS) },
      logements: Object.fromEntries(Object.entries(MWL.lay).filter(([k]) => MWL.IDS.indexOf(k) < 5).map(([k, L]) => [k, pur(L)])),
      bureau: Object.fromEntries(('CFG VTR BANKFIRE VT FS TIMING BLOCK LINER SUMP VALVE SPRING INTAKE FNEED NT STAGE TURBO BEAR SCT GEARSETS OIL FUEL EXH BODY POS DRV CHAS PANEL GMAT GTEETH GSYNC CLUTCH GTYPE_K STYLE BUMPER LIGHTS MIRROR CAMF VANG_SM GBX SUSP TYRE BRK TRIM MEDIA PASS STEER PAINTS ENG_BASE ENGINES DEF PRESETS FAILS DMG '
        + 'DOMS TECHS TECH LOCK YEAR_LOCK ERA_BASE ERA_FB ERA_CAP GEAR_Y ERA MARKET SHOCK NCOMP REF ECO_IMP SAF_IMP PROD_EXP DEVF BASECOST SEGS FIT FAC REGS FX FX2 FX3 POP MAGS MAG_W LAB HIST DEFECTS STY_ORDER STY_W START FIRST_CAR ENG_KEYS '
        + 'RIV_POS RIVALS RIV_NOMS RIV_GEN ROMAN MK_CH MK_NET MK_NETW MK_SALONS COMP_TYPES COMP_TPL COMP_PREPS COMP_MOIS COMP_PAIX COMP_BRANDS COMP_NOMS COMP_PRENOMS COMP_COLS COMP_SHARE COMP_WHY CTABS STEPS STEP_CHK STEP_BLOCK STEP_HELP ART UI STY_SHAPE').split(' ')
        .map((n) => [n, pur((0, eval)(n))])),
      immobilier: { biens: MWI.CAT.map((p) => { const i = p.kind === 'logement' ? MWL.info(p.id) : null; return Object.assign(pur(p), i ? { surface: i.surface, nb_pieces: i.pieces } : {}); }) },
    };
  });
  await nav.close();
  s.close();

  console.log('Écriture dans godot/donnees/ :');
  ecrire('voitures', 'js/44-meca-voitures.js (MWCARS.list ; huile_l, nom_complet et libelle calculés par MWCARS)', { voitures: d.voitures });
  ecrire('carrosseries', 'js/44b-meca-carrosserie.js (MWBODY : DEFAUT, FAMILLES, MODELES, SILHOUETTES)', d.carrosseries);
  ecrire('pieces', 'js/41-meca-travaux.js (MWJ.PARTS_LIST, pièces de js/51 et js/51b comprises)', { pieces: d.pieces });
  ecrire('travaux', 'js/41-meca-travaux.js (MWJ : TPL, TAUX, OUTILS, SKILLS…)', d.travaux);
  ecrire('pannes', 'js/51-meca-pannes.js et js/51b-meca-boites-donnees.js (MWP)', d.pannes);
  ecrire('tuning', 'js/58-meca-tuning.js (MWTUNE)', d.tuning);
  ecrire('immobilier', 'js/52-meca-immo.js (MWI.CAT, biens des régions de js/45r* compris ; surface et nombre de pièces : js/52a MWL.info)', d.immobilier);
  ecrire('logements', 'js/52a-meca-logements.js (MWL.lay : plans des intérieurs, en mètres, porte en x = 0, z = 0)', d.logements);
  ecrire('bureau_etudes', 'js/01-donnees.js, js/14-resistance.js, js/20-epoques.js, js/21-carriere.js, js/22-carriere-ui.js, js/27-mes-moteurs.js, js/29-concurrents.js, js/30-competition.js, js/31-marketing.js (tables du bureau d\'études, mêmes noms)', d.bureau);
  ecrire('performances_web', 'js/40p-meca-physique.js et js/40m (MWPHYS.performances(MWPHYS.specModele(id)) : recette de la conduite)', { performances: d.performances });
  ecrire('boites', 'js/07c-boites.js (MWBOX.specOf : famille, nom, code, huile)', { boites: d.boites });
  ecrire('emplois', 'js/42-meca-carriere.js (EMP, COMPS, DIPL, GRADES, PROMO, ING_REQ, OWN, FOUND, BANK, LOAN_STEPS)', {
    emplois: litteral('42-meca-carriere.js', 'EMP'),
    competences: litteral('42-meca-carriere.js', 'COMPS'),
    diplomes: litteral('42-meca-carriere.js', 'DIPL'),
    grades_ingenieur: litteral('42-meca-carriere.js', 'GRADES'),
    promotion: litteral('42-meca-carriere.js', 'PROMO'),
    ingenieur_requis: litteral('42-meca-carriere.js', 'ING_REQ'),
    reprise_garage: litteral('42-meca-carriere.js', 'OWN'),
    fondation: litteral('42-meca-carriere.js', 'FOUND'),
    qcm: litteral('42-meca-carriere.js', 'BANK'),
    prets: litteral('42-meca-carriere.js', 'LOAN_STEPS'),
  });
  ecrire('stock', 'js/59-meca-stock.js (CAP, NIV, NOM, FRAIS)', {
    capacites: litteral('59-meca-stock.js', 'CAP'),
    quantites_cibles: litteral('59-meca-stock.js', 'NIV'),
    lieux: litteral('59-meca-stock.js', 'NOM'),
    frais_livraison: litteral('59-meca-stock.js', 'FRAIS'),
  });
  // Les vrais noms du jeu web ne sont jamais livrés : la table des noms inspirés est appliquée aussitôt (MARQUES.md).
  require('child_process').execFileSync('python3', [path.join(__dirname, 'noms_inspires.py')], { stdio: 'inherit' });
})().catch((e) => { console.error(e); process.exit(1); });
