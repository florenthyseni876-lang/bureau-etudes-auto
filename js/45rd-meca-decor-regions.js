'use strict';
/* ───────────── Mode « Mécanicien » — DÉCOR DES ROUTES ET DES CAMPAGNES : autoroute équipée, campagne entre les régions, horizon ─────────────
   Le monde entre la ville et les régions était une pelouse nue. Ce module l'habille, toujours par lots fusionnés (MWD.B) préparés tranche
   par tranche quand le joueur approche (unités de js/45r) :

   · AUTOROUTE (accroche MWRA.tileExtras, appelée par chaque morceau de 260 m de js/45ra) : candélabres doubles sur le terre-plein près des
     échangeurs, portiques de signalisation au-dessus de chaque chaussée 650 m avant l'échangeur, murs antibruit le long des Pins et de la
     ville (colliders en segments), ponts de chemin agricole qui enjambent l'autoroute (piles, tablier, remblais solides).
   · NATIONALES : lignes électriques sur poteaux de bois le long de la route, bornes kilométriques.
   · CAMPAGNE ENTRE LES RÉGIONS : le monde est découpé en cases de 400 m ; chaque case libre (hors ville, régions, routes et échangeurs)
     reçoit un damier de champs (blé, colza, labours, prés), des haies (avec un passage) et des clôtures, des vaches dans les prés,
     parfois une ferme (maison, grange, silo, tracteur, bottes de paille) et un bosquet.
   · HORIZON : une couronne de collines lointaines, teintée par la couleur du brouillard (jour, crépuscule, nuit), suit la caméra juste
     avant la limite de vue : le lointain n'est plus un bord de brouillard plat. Un seul appel de dessin, aucune lumière ajoutée.

   ═══ API `MWRD` ═══
   MWRD.cases                 cases de campagne [{x0, z0, x1, z1}] effectivement habillées
   MWRD.libre(x, z, m)        vrai si le point est à plus de m mètres de toute chaussée, des échangeurs, de la ville et des régions
   MWRD.ponts                 ponts au-dessus de l'autoroute [{edge, s, x, z}]
   MWRD.horizon               maillage de la couronne d'horizon (ou null avant le début de la partie) */
const MWRD = (() => {
  const D = MWD, RT = MWRT, RN = MWRN, A = MWRA, PI = Math.PI, hyp = Math.hypot;
  const api = { cases: [], ponts: [], horizon: null };

  /* ═══════════ Distances ═══════════ */
  /* distance réelle au bord de la chaussée la plus proche (MWRN.nearest ne voit que les tronçons dont la boîte contient le point) */
  const bordRoute = (x, z, m) => {
    for (const e of RN.edges) {
      if (x < e.box[0] - m || x > e.box[2] + m || z < e.box[1] - m || z > e.box[3] + m) continue;
      if (e.P.project(x, z).d < e.c.half + m) return true;
    }
    for (const h of RN.hubs) if (hyp(x - h.cx, z - h.cz) < h.Ro + m) return true;
    return false;
  };
  const AIRES = [[370, 360, 615, 550], [-45, 515, 45, 605]];   /* aire de repos de l'A2, péage de l'A1 ; + remblais des ponts (plus bas) */
  api.libre = (x, z, m) => {
    if (Math.abs(x) < 345 + m && Math.abs(z) < 345 + m) return false;
    for (const r of MWR.regions) if (r.id !== 'centre' && x > r.box[0] - m && x < r.box[2] + m && z > r.box[1] - m && z < r.box[3] + m) return false;
    for (const b of AIRES) if (x > b[0] - m && x < b[2] + m && z > b[1] - m && z < b[3] + m) return false;
    const belt = MWRV.belt;
    if (x < belt.x0 + 20 + m || x > belt.x1 - 20 - m || z < belt.z0 + 20 + m || z > belt.z1 - 20 - m) return false;
    return !bordRoute(x, z, m);
  };
  /* base des objets : la ville a son propre sol (face haute à 0, 1 400 m de côté) ; ailleurs le sol du monde est à −0,12 m, mais comme
     les bâtiments des régions on pose tout à −0,01 m (rien d'enfoui sous −0,02 m : test 44-meca-textures) */
  const sol = (x, z) => (Math.abs(x) < 698 && Math.abs(z) < 698 ? 0 : -0.01);

  /* ═══════════ Autoroute ═══════════ */
  const BLEU = { bg: '#1d4f9a', fg: '#fff' };
  const DEST = {
    A1: ['Les Pins', 'Centre · Est · Ouest'], A2a: ['Est · Port-Neuf', 'Centre · Ouest'], A2b: ['Port-Neuf', 'Est · Centre'],
    A3: ['Valcombe', 'Centre · Les Pins'], A4: ['Corniche du Mistral', 'Est · Centre'],
  };
  const ANTIBRUIT = { A2a: [[40, 220]], A1: [[-260, -60]], A2b: [[-330, -50]] };   /* abscisses (négatives : depuis la fin du tronçon) */
  const PONTS = { A2a: 270, A3: 260, A4: 520, A1: 200 };
  /* repère du tronçon : point, tangente t, droite r = (−tz, tx), cap */
  const rep = (e, s) => { const p = e.P.at(s), t = e.P.tan(s); return { x: p.x, z: p.z, t, r: [-t[1], t[0]], ry: Math.atan2(t[0], t[1]) }; };

  /* portique au-dessus de la chaussée du côté sd (+1 : sens a → b) : deux montants, poutre treillis, deux panneaux face aux voitures */
  function portique(e, s, sd, txt, U) {
    const R = rep(e, s), pl = D.B('core', 'plain'), ryFace = sd > 0 ? R.ry + PI : R.ry;
    const at = o => [R.x + R.r[0] * o * sd, R.z + R.r[1] * o * sd];
    for (const o of [1.5, 13.9]) {
      const q = at(o);
      pl.box(0.45, 7.2, 0.45, q[0], 3.6, q[1], 0x9aa0a8, R.ry); pl.box(0.9, 0.3, 0.9, q[0], 0.15, q[1], 0xb8b8b0, R.ry);
      MWRV.rotBox(U.walls, q, 0.5, 0.5, R.ry);
      for (let i = U.walls.length - 4; i < U.walls.length; i++) U.walls[i].equip = true;   /* pied dans le terre-plein : équipement de la route */
    }
    const m = at(7.7);
    for (const y of [6.5, 7.4]) pl.box(0.25, 0.25, 12.8, m[0], y, m[1], 0x9aa0a8, R.ry + PI / 2);
    for (let k = 0; k < 7; k++) { const q = at(1.8 + k * 1.95); pl.box(0.1, 0.9, 0.1, q[0], 6.95, q[1], 0x9aa0a8, R.ry); }
    const panneaux = [[4.35, [{ t: e.name + '  ' + txt, ...BLEU }]], [9.2, [{ t: 'Sortie  ' + (txt.split(' · ')[0]), ...BLEU }, { t: '1 000 m', ...BLEU }]]];
    for (const [o, lignes] of panneaux) {
      const q = at(o), off = sd > 0 ? -0.25 : 0.25;
      const qx = q[0] + R.t[0] * off, qz = q[1] + R.t[1] * off;
      pl.box(4.3, 1.9, 0.08, qx, 6.85, qz, 0x2a3a52, R.ry + PI / 2 + PI / 2);
      D.plaque(4.2, 1.8, qx + R.t[0] * off * 0.3, 6.85, qz + R.t[1] * off * 0.3, ryFace, MWRV.panneau(lignes), 512);
    }
  }
  /* candélabre double sur le terre-plein central */
  function candelabre(e, s) {
    const R = rep(e, s), pl = D.B('core', 'plain'), lh = D.B('core', 'lamph');
    pl.cyl(0.13, 0.2, 12, 8, R.x, 6, R.z, 0x8a9098);
    for (const sd of [1, -1]) {
      const q = [R.x + R.r[0] * sd * 1.7, R.z + R.r[1] * sd * 1.7];
      pl.box(0.12, 0.12, 3.4, (R.x + q[0]) / 2, 11.9, (R.z + q[1]) / 2, 0x8a9098, R.ry + PI / 2);
      lh.box(0.5, 0.14, 1.1, R.x + R.r[0] * sd * 3.3, 11.8, R.z + R.r[1] * sd * 3.3, 0xffffff, R.ry + PI / 2);
    }
  }
  /* mur antibruit à droite (sd = +1) ou à gauche du tronçon, entre s0 et s1 : poteaux, panneaux de bois et soubassement béton */
  function antibruit(e, s0, s1, sd, cols, dernier) {
    const off = sd * 15.4;
    /* entre deux poteaux : soubassement de béton (0 à 1 m) et panneau de bois posé dessus (1,02 à 3,82 m) ; leurs bouts sont pris dans
       les poteaux, plus larges : aucune face confondue */
    const wd = D.B('core', 'wood'), pl = D.B('core', 'plain'), cn = D.B('core', 'conc'), n = Math.max(1, Math.ceil((s1 - s0) / 4));
    for (let i = 0; i < n; i++) {
      const sa = s0 + (s1 - s0) * i / n, sb = s0 + (s1 - s0) * (i + 1) / n, a = e.P.pos(sa, off), b = e.P.pos(sb, off);
      const l = hyp(b[0] - a[0], b[1] - a[1]), ry = Math.atan2(b[0] - a[0], b[1] - a[1]);
      cn.box(0.3, 1.0, l - 0.36, (a[0] + b[0]) / 2, 0.5, (a[1] + b[1]) / 2, 0xbab6ac, ry);
      wd.box(0.18, 2.8, l - 0.36, (a[0] + b[0]) / 2, 2.42, (a[1] + b[1]) / 2, 0x8a6a4a, ry);
      RT.segCol(cols, a, b, 0.2);
      pl.box(0.38, 4.0, 0.38, a[0], 2.03, a[1], 0x5a6068, ry);
      if (i === n - 1 && dernier) pl.box(0.38, 4.0, 0.38, b[0], 2.03, b[1], 0x5a6068, ry);   /* le dernier poteau (pas à une coupure de tuile) */
    }
  }
  /* pont de chemin agricole au-dessus de l'autoroute : tablier à 6,8 m, piles, remblais en gradins (solides) */
  function pont(e, s, U) {
    const R = rep(e, s), pl = D.B('core', 'plain'), cn = D.B('core', 'conc'), gr = D.B('core', 'grass');
    const ryR = Math.atan2(R.r[0], R.r[1]);   /* axe local z le long de la droite r (travers de l'autoroute) */
    const at = (o, u) => [R.x + R.r[0] * o + R.t[0] * (u || 0), R.z + R.r[1] * o + R.t[1] * (u || 0)];
    const H = 6.8;
    cn.box(8.4, 1.0, 46, R.x, H, R.z, 0xc8c4bc, ryR);
    pl.box(7.0, 0.08, 46, R.x, H + 0.54, R.z, 0x4a4d52, ryR);
    for (const u of [-4, 4]) { const q = at(0, u); cn.box(0.35, 1.0, 46, q[0], H + 1.0, q[1], 0xd4d0c6, ryR); }
    for (const o of [0, -15.6, 15.6]) {
      const q = at(o);
      cn.box(o ? 6.4 : 1.1, H - 0.5, o ? 1.3 : 1.1, q[0], (H - 0.5) / 2, q[1], 0xbab6ac, ryR);
      if (o) MWRV.rotBox(U.walls, q, 6.4, 1.3, ryR);
    }
    /* remblai : prisme en pente douce (talus engazonné, chemin de terre sur le dessus) */
    const P3 = (o, u, y) => { const q = at(o, u); return [q[0], y, q[1]]; }, up = [0, 1, 0];
    for (const sd of [1, -1]) {
      const o0 = sd * 23, o1 = sd * 50, hw = 5;
      const uv = (...ps) => ps.map(p => [(p[0] + p[1]) / 6, (p[2] + p[1]) / 6]);   /* projection monde (comme les autres pelouses) */
      const ta = P3(o0, -hw, H + 0.5), tb = P3(o0, hw, H + 0.5), tc = P3(o1, hw, 0), td = P3(o1, -hw, 0);
      gr.quadP(ta, tb, tc, td, 0x8ab060, uv(ta, tb, tc, td), up);
      for (const u of [-hw, hw]) {
        const p0 = P3(o0, u, H + 0.5), p1 = P3(o1, u, 0), p2 = P3(o0, u, -0.2);
        gr.tri(p0, p1, p2, 0x7aa050, uv(p0, p1, p2), [R.t[0] * Math.sign(u), 0, R.t[1] * Math.sign(u)]);
      }
      pl.quadP(P3(o0, -3.5, H + 0.56), P3(o0, 3.5, H + 0.56), P3(o1, 3.5, 0.06), P3(o1, -3.5, 0.06), 0x8a7a60, null, up);
      MWRV.rotBox(U.walls, at(sd * 35), 9.6, 24, ryR);   /* le collider s'arrête où le talus rejoint le sol */
      const b = at(sd * 22.3);
      cn.box(9, H + 0.5, 1.6, b[0], (H + 0.5) / 2 - 0.25, b[1], 0xbab6ac, ryR);
    }
    api.ponts.push({ edge: e.id, s, x: R.x, z: R.z });
  }

  /* les remblais des ponts (±50 m de part et d'autre de l'autoroute) sont réservés : pas de champ dessus */
  for (const id in PONTS) {
    const e = RN.edges.find(q => q.id === id);
    if (!e) continue;
    const R = rep(e, PONTS[id]);
    AIRES.push([R.x - 55, R.z - 55, R.x + 55, R.z + 55]);
  }

  A.tileExtras = function* (e, s0, s1, U) {
    const dans = s => s >= s0 && s < s1;
    if (e.cls === 'autoroute') {
      for (let s = 30; s < e.len - 30; s += 45) if (dans(s) && (s < 480 || s > e.len - 480)) candelabre(e, s);
      const d = DEST[e.id];
      if (d && e.len > 900) {
        if (dans(e.len - 650)) portique(e, e.len - 650, 1, d[0], U);
        if (dans(650)) portique(e, 650, -1, d[1], U);
      }
      for (const [a, b] of ANTIBRUIT[e.id] || []) {
        const sa = Math.max(s0, a < 0 ? e.len + a : a), sb = Math.min(s1, b < 0 ? e.len + b : b);
        if (sb - sa > 4) for (const sd of [1, -1]) antibruit(e, sa, sb, sd, U.walls, sb === (b < 0 ? e.len + b : b));
      }
      if (PONTS[e.id] != null && dans(PONTS[e.id])) pont(e, PONTS[e.id], U);
      yield;
    }
    if (e.cls === 'nationale') {
      /* ligne électrique : poteaux de bois tous les 45 m d'un seul côté, trois fils entre les têtes */
      const pl = D.B('core', 'plain'), sd = e.id === 'RN5' ? -1 : 1, off = sd * (e.c.half + 7.5);
      let prev = null;
      for (let s = Math.ceil(Math.max(s0, 60) / 45) * 45; s < Math.min(s1, e.len - 50); s += 45) {
        const q = e.P.pos(s, off), t = e.P.tan(s), ry = Math.atan2(t[0], t[1]);
        if (!api.libre(q[0], q[1], 0) && Math.abs(q[0]) < 345 && Math.abs(q[1]) < 345) { prev = null; continue; }
        pl.cyl(0.14, 0.18, 9, 6, q[0], 4.5, q[1], 0x6a4e34);
        pl.box(2.2, 0.14, 0.14, q[0], 8.6, q[1], 0x6a4e34, ry);   /* traverse : en travers de la route */
        U.col(q[0], q[1], 0.4, 0.4);
        if (prev) {
          for (const k of [-1, 0, 1]) {
            const a = [prev[0] + Math.cos(prev[2]) * k, prev[1] - Math.sin(prev[2]) * k], b = [q[0] + Math.cos(ry) * k, q[1] - Math.sin(ry) * k];
            const l = hyp(b[0] - a[0], b[1] - a[1]);
            pl.box(0.035, 0.035, l, (a[0] + b[0]) / 2, 8.45, (a[1] + b[1]) / 2, 0x2a2a2a, Math.atan2(b[0] - a[0], b[1] - a[1]));
          }
        }
        prev = [q[0], q[1], ry];
      }
      /* bornes kilométriques (blanches à tête rouge) tous les 200 m */
      for (let s = Math.ceil(s0 / 200) * 200 + 100; s < s1; s += 200) {
        const q = e.P.pos(s, -sd * (e.c.half + 0.6));
        if (Math.abs(q[0]) < 345 && Math.abs(q[1]) < 345) continue;
        pl.box(0.32, 0.7, 0.18, q[0], 0.35, q[1], 0xf2f2ee); pl.box(0.33, 0.22, 0.19, q[0], 0.81, q[1], 0xc4161c);
      }
      yield;
    }
  };

  /* ═══════════ Campagne entre les régions ═══════════ */
  const CASE = 400, W = MWR.WORLD;
  const CHAMPS = [
    { col: 0xd8c060, sillon: 0xb89c40 }, { col: 0x7ab050 }, { col: 0x8a6a46, sillon: 0x6a4a2c }, { col: 0xe8d640, sillon: 0xc8b420 },
    { col: 0x9cc070, pre: true }, { col: 0xa8c878, pre: true }, { col: 0xc8b050, sillon: 0xa89030 },
  ];
  /* haie le long d'un côté (axe x ou z), avec un passage de 8 m au milieu : buissons, quelques arbres, collider mince de part et d'autre */
  function haie(U, x0, z0, x1, z1, rnd) {
    const pl = D.B('core', 'plain'), L = hyp(x1 - x0, z1 - z0), ux = (x1 - x0) / L, uz = (z1 - z0) / L, mid = L / 2;
    const GR = [0x3f7a2a, 0x4a8a30, 0x2f6a2c, 0x58963a];
    const y0 = sol(x0, z0);
    for (let t = 1.2; t < L - 1; t += 2.4) {
      if (Math.abs(t - mid) < 4) continue;
      const x = x0 + ux * t, z = z0 + uz * t;
      pl.sph(1.3 + rnd() * 0.4, 0.9 + rnd() * 0.4, 1.3 + rnd() * 0.4, 0, x, y0 + 0.8, z, GR[Math.floor(rnd() * 4)], rnd() * 3);
      if (rnd() < 0.06) { RT.tree(x, z, 0.9 + rnd() * 0.5, rnd() < 0.3 ? 'c' : 'r'); }
    }
    for (const [a, b] of [[0.6, mid - 4], [mid + 4, L - 0.6]]) {
      if (b - a < 1) continue;
      const p = [x0 + ux * a, z0 + uz * a], q = [x0 + ux * b, z0 + uz * b];
      U.colBox(Math.min(p[0], q[0]) - 0.5, Math.min(p[1], q[1]) - 0.5, Math.max(p[0], q[0]) + 0.5, Math.max(p[1], q[1]) + 0.5);
    }
  }
  /* clôture de pré : piquets de bois et trois fils (collider mince le long de la clôture, avec un portail ouvert) */
  function cloture(U, x0, z0, x1, z1) {
    const pl = D.B('core', 'plain'), L = hyp(x1 - x0, z1 - z0), ux = (x1 - x0) / L, uz = (z1 - z0) / L, ry = Math.atan2(ux, uz), y0 = sol(x0, z0);
    for (let t = 0; t <= L; t += 3) pl.box(0.12, 1.2, 0.12, x0 + ux * t, y0 + 0.6, z0 + uz * t, 0x7a5a3a);
    for (const y of [0.45, 0.8, 1.1]) pl.box(0.04, 0.04, L, (x0 + x1) / 2, y0 + y, (z0 + z1) / 2, 0x9a9a92, ry);
    U.colBox(Math.min(x0, x1) - 0.15, Math.min(z0, z1) - 0.15, Math.max(x0, x1) + 0.15, Math.max(z0, z1) + 0.15);
  }
  function vache(U, x, z, ry, rnd) {
    const L = D.L(D.B('core', 'plain'), x, z, ry, sol(x, z)), robe = rnd() < 0.5 ? 0xf2f0ea : 0x8a5a3a, tache = rnd() < 0.5 ? 0x2a2a2a : 0x6a3a22;
    L.box(0.8, 0.75, 1.7, 0, 1.0, 0, robe); L.box(0.82, 0.4, 0.6, 0, 1.15, 0.2, tache);
    L.box(0.45, 0.45, 0.55, 0, 1.25, 1.05, robe); L.box(0.3, 0.2, 0.15, 0, 1.15, 1.35, 0xe8b8a8);
    for (const [a, b] of [[-0.3, -0.6], [0.3, -0.6], [-0.3, 0.6], [0.3, 0.6]]) L.box(0.14, 0.65, 0.14, a, 0.32, b, robe);
    U.col(x, z, 1.4, 1.4);
  }
  function ferme(U, x, z, rnd) {
    const y0 = sol(x, z), pl = D.B('core', 'plain'), front = rnd() < 0.5 ? 'S' : 'N';
    const o = D.H.randomBuilding({ x, z, w: 14, d: 10, front, floors: 2 });
    Object.assign(o, { x, z, w: 14, d: 10, front, wall: 'stone', roof: 'gable', shop: false, floors: 2, H: 6.6, balcony: false, terrace: false, tint: 0xffffff,
      shut: [0x3a5a4a, 0x7a2a2a, 0x2a4a7a][Math.floor(rnd() * 3)] });
    D.H.building(o);
    U.col(x, z, 14, 10);
    A.bloc(U, x + 22, z - 2, 16, 12, 6.5, 0x9a6a4a, front, { door: 0x6a4a3a });
    pl.cyl(2.6, 2.6, 12, 12, x - 13, y0 + 6, z - 4, 0xc0c4c8); pl.cyl(0.3, 2.7, 1.4, 12, x - 13, y0 + 12.7, z - 4, 0x8a9098);
    U.col(x - 13, z - 4, 5.4, 5.4);
    for (let i = 0; i < 4; i++) {   /* bottes de paille rondes */
      const bx = x + 14 + i * 2.5, bz = z + 9;
      pl.cyl(0.8, 0.8, 1.2, 10, bx, y0 + 0.8, bz, 0xd8c060, 0, PI / 2); U.col(bx, bz, 1.3, 1.6);
    }
    /* tracteur : châssis, cabine, grandes roues arrière */
    const T = D.L(pl, x + 6, z + 12, PI / 2, y0);
    T.box(1.4, 0.9, 3.2, 0, 1.2, 0, 0x2a7a3a); T.box(1.2, 1.3, 1.3, 0, 2.2, -0.6, 0x2a7a3a); T.box(1.05, 0.9, 1.15, 0, 2.3, -0.6, 0x2a3440);
    for (const sx of [-1, 1]) {
      T.rcyl(0.85, 0.85, 0.5, 12, sx * 0.95, 0.85, -0.9, 0x1a1a1c, 0, PI / 2);
      T.rcyl(0.5, 0.5, 0.35, 10, sx * 0.85, 0.5, 1.1, 0x1a1a1c, 0, PI / 2);
    }
    U.col(x + 6, z + 12, 3.6, 2.4);
    /* cour en gravier */
    D.B('core', 'gravel').quad(44, 30, x + 6, y0 + 0.03, z + 3, 0, 0xffffff, [0, 0, 44 / 3, 10], -PI / 2);
  }
  /* rectangle entièrement libre : grille de points tous les 10 m au plus (bords compris) */
  function rectLibre(x0, z0, x1, z1, m) {
    const nx = Math.ceil((x1 - x0) / 10), nz = Math.ceil((z1 - z0) / 10);
    for (let i = 0; i <= nx; i++) for (let j = 0; j <= nz; j++) if (!api.libre(x0 + (x1 - x0) * i / nx, z0 + (z1 - z0) * j / nz, m)) return false;
    return true;
  }
  function habiller(U, x0, z0, rnd) {
    const pl = D.B('core', 'plain');
    const n = 2 + Math.floor(rnd() * 2), m = 2 + Math.floor(rnd() * 2);
    let fermeFaite = rnd() > 0.35, bois = rnd() < 0.7;
    for (let i = 0; i < n; i++) for (let j = 0; j < m; j++) {
      const fx0 = x0 + i * CASE / n + 4, fx1 = x0 + (i + 1) * CASE / n - 4, fz0 = z0 + j * CASE / m + 4, fz1 = z0 + (j + 1) * CASE / m - 4;
      if (!rectLibre(fx0 - 2, fz0 - 2, fx1 + 2, fz1 + 2, 6)) continue;
      const cx = (fx0 + fx1) / 2, cz = (fz0 + fz1) / 2, w = fx1 - fx0, d = fz1 - fz0, y0 = sol(cx, cz);
      if (!fermeFaite) { fermeFaite = true; ferme(U, cx, cz, rnd); continue; }
      if (bois) {   /* bosquet */
        bois = false;
        RT.forest([fx0 + 6, fz0 + 6, fx1 - 6, fz1 - 6], 26, rnd, { cols: U.walls, smin: 0.9, smax: 1.6 });
        continue;
      }
      const C = CHAMPS[Math.floor(rnd() * CHAMPS.length)];
      pl.quad(w, d, cx, y0 + 0.012, cz, 0, C.col, null, -PI / 2);   /* champ : une face à plat, rien dessous */
      if (C.sillon) {
        const along = rnd() < 0.5;
        for (let t = (along ? -d : -w) / 2 + 3; t < (along ? d : w) / 2 - 2; t += 3.2) {
          if (along) D.B('core', 'mark').quad(w - 4, 0.7, cx, y0 + 0.02, cz + t, 0, C.sillon, null, -PI / 2);
          else D.B('core', 'mark').quad(0.7, d - 4, cx + t, y0 + 0.02, cz, 0, C.sillon, null, -PI / 2);
        }
      }
      /* bordure : haie au nord ou au sud, clôture autour des prés */
      if (C.pre) {
        cloture(U, fx0 + 1, fz0 + 1, fx1 - 1, fz0 + 1); cloture(U, fx0 + 1, fz1 - 1, fx1 - 1, fz1 - 1);
        cloture(U, fx0 + 1, fz0 + 1, fx0 + 1, cz - 4); cloture(U, fx1 - 1, cz + 4, fx1 - 1, fz1 - 1);
        const nv = 3 + Math.floor(rnd() * 5);
        for (let k = 0; k < nv; k++) vache(U, fx0 + 8 + rnd() * (w - 16), fz0 + 8 + rnd() * (d - 16), rnd() * PI * 2, rnd);
      } else if (rnd() < 0.75) {
        if (rnd() < 0.5) haie(U, fx0 + 1, fz0 - 1.5, fx1 - 1, fz0 - 1.5, rnd); else haie(U, fx0 - 1.5, fz0 + 1, fx0 - 1.5, fz1 - 1, rnd);
      }
    }
  }
  for (let x0 = W.x0; x0 < W.x1; x0 += CASE) for (let z0 = W.z0; z0 < W.z1; z0 += CASE) {
    const c = { x0, z0, x1: x0 + CASE, z1: z0 + CASE };
    MWR.addUnit({
      id: 'campagne-' + x0 + '_' + z0, box: [x0, z0, x0 + CASE, z0 + CASE], region: 'route',
      build: function* (U) {
        const rnd = D.rng((x0 * 7 + z0 * 13) | 0);
        habiller(U, x0, z0, rnd);
        if (U.walls.length) api.cases.push(c);
        yield;
      },
    });
  }

  /* ═══════════ Horizon ═══════════ */
  /* couronne de rayon 1 (mise à l'échelle de la limite de vue) : deux rangées de collines, la plus proche plus sombre */
  function couronne() {
    const pos = [], col = [], idx = [], N = 180, rnd = D.rng(4401);
    const rangs = [{ r: 1, h0: 0.025, h1: 0.075, c: 0.9 }, { r: 0.97, h0: 0.008, h1: 0.045, c: 0.78 }];
    for (const R of rangs) {
      const base = pos.length / 3, hs = [];
      let h = R.h0;
      for (let i = 0; i <= N; i++) { h += (rnd() - 0.5) * 0.012; h = Math.max(R.h0 * 0.4, Math.min(R.h1, h)); hs.push(h); }
      hs[N] = hs[0];
      for (let i = 0; i <= N; i++) {
        const a = i / N * PI * 2, x = Math.cos(a) * R.r, z = Math.sin(a) * R.r;
        pos.push(x, -0.02, z, x, hs[i], z);
        col.push(R.c * 0.92, R.c * 0.95, R.c, R.c, R.c, R.c);
      }
      for (let i = 0; i < N; i++) { const a = base + i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2); }
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
    g.setIndex(idx);
    const m = new THREE.MeshBasicMaterial({ vertexColors: true, fog: false, depthWrite: false, side: THREE.DoubleSide });
    m.userData.lin = 1;
    const mesh = new THREE.Mesh(g, m);
    mesh.name = 'ciel-horizon';   /* fait partie du ciel (les tests d'obstacles ignorent le ciel) */
    mesh.renderOrder = -999;
    mesh.frustumCulled = false;
    mesh.userData.noCover = true;
    return mesh;
  }
  const teinte = new THREE.Color(), gris = new THREE.Color(0x6f7f90);
  MW.on('start', () => {
    if (!api.horizon) api.horizon = couronne();
    if (api.horizon.parent !== MW.scene) MW.scene.add(api.horizon);
  });
  MW.on('tick', () => {
    const h = api.horizon, sc = MW.scene;
    if (!h || !sc || !sc.fog) return;
    const c = MW.cam, r = c.far * 0.9;
    h.position.set(c.position.x, Math.min(0, c.position.y - 2), c.position.z);
    h.scale.set(r, r, r);
    /* teinte : couleur du brouillard (donc du ciel à l'horizon), un peu plus sombre et bleutée : perspective aérienne */
    teinte.copy(sc.fog.color).lerp(gris, 0.25).multiplyScalar(0.86);
    h.material.color.copy(teinte);
  });
  return api;
})();
