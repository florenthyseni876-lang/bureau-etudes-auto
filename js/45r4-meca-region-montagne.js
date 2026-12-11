'use strict';
/* ───────────── Mode « Mécanicien » — RÉGION CORNICHE DU MISTRAL (montagne et côte, au nord-est) ─────────────
   Entrée par l'échangeur Montagne (A4 puis RN5) et la Route de la Corniche (départementale sinueuse, murets de pierre côté mer, 80 km/h)
   qui longe la côte jusqu'au petit port de Port-Mistral ; la Route du Col (glissières, paravalanche) monte vers un belvédère.
   RELIEF : un terrain en hauteurs (cases de 10 m) plat le long des routes et des lieux, qui monte en prés, puis en roche à strates jusqu'aux
   sommets enneigés à l'ouest ; sapins en masse sur les flancs, chalets sur les replats ; mer, plage, phare, quai et bateaux.
   Le relief est décoratif : la conduite reste plane (js/40) ; les cases déjà hautes (plus de 0,6 m aux quatre coins) sont solides.
   Lieux : Garage du Col (garage à vendre), Station du Col, Villa de la Corniche (à vendre). Données : aucune sauvegarde. */
(() => {
  const D = MWD, RT = MWRT, RN = MWRN, A = MWRA, net = A.net, PI = Math.PI;
  const BOX = [400, -1700, 1160, -990];

  const ZONES = [
    { id: 'garage11', nom: 'Garage du Col', court: 'Garage du Col', type: 'garage', x: 815, z: -1060, w: 24, d: 20, side: 'W', H: 5.4,
        wall: 0xc9c0b0, roof: 0x4a5a6a,
      sign: 0x2a6a9a, fg: '#fff', interior: true, np: 2, floor: 0x70746e, immo: 1 },
    { id: 'station_col', nom: 'Station du Col', court: 'Station du Col', type: 'station', x: 745, z: -1060, w: 14, d: 8, side: 'E', H: 4.2,
        wall: 0xe6e6e0, roof: 0x3a3f46,
      sign: 0xd88a20, fg: '#fff' },
    { id: 'loge9', nom: 'Villa de la Corniche', court: 'Villa Corniche', type: 'logement', x: 835, z: -1335, w: 22, d: 16, side: 'W', H: 7.5,
        wall: 0xf4f0e6, roof: 0x9a5a3a,
      sign: 0x1c1c22, fg: '#e6c46a', immo: 1 },
  ];
  MWRA.immo.push({ id: 'garage11', kind: 'garage', nom: 'Garage du Col', prix: 64000, charges: 560, taux: 88, ponts: 2, decote: 0.2, credit: 240,
      req: { rep: 28 },
    clients: 'Clientèle de montagne : 4x4, SUV et voitures de touristes.', signU: -4.3, signY: 2.2, signW: 2.8,
        desc: 'Le garage de la route du col : dépannages, pneus neige et clients de passage.' });
  MWRA.immo.push({ id: 'loge9', kind: 'logement', nom: 'Villa de la Corniche', like: 'loge4', prix: 560000, charges: 640, loyer: 1200, decote: 0.15,
      credit: 300, req: { rep: 55, dipl: 'bts' },
    reveil: 405, stock: 20, parking: 2, prestige: 1, repos: 20, signU: -4.6, signY: 1.9, signW: 2.6,
        desc: 'Une villa avec vue sur la mer, au-dessus de la corniche : calme et prestige.' });
  for (const z of ZONES) MW.addZone(Object.assign({ region: 'montagne' }, z));

  /* ═══ Routes ═══ */
  const nd = (id, x, z, k) => net.node(id, x, z, { kind: k || 'plain' });
  nd('mi_c', 700, -1290); nd('mi_p', 930, -1560); nd('mi_q', 1000, -1560, 'end'); nd('mi_b', 470, -1560, 'end');
  const R = [];
  /* glissières sur la Route du Col seulement ; la corniche a des murets de pierre côté mer (plus bas) */
  const E = (id, a, b, name, cls, via, fil) => R.push(net.edge(id, a, b, { cls, name, via, fillet: fil, rails: id === 'MI_Col' }));
  E('MI_Co1', 'hM_N', 'mi_c', 'Route de la Corniche', 'dep', [[780, -1110], [840, -1170], [780, -1230]], 70);
  E('MI_Co2', 'mi_c', 'mi_p', 'Route de la Corniche', 'dep', [[740, -1380], [850, -1430], [930, -1500]], 60);
  E('MI_Col', 'mi_c', 'mi_b', 'Route du Col', 'dep', [[600, -1340], [520, -1430], [500, -1520]], 60);
  R.push(net.edge('MI_Q', 'mi_p', 'mi_q', { cls: 'rue', name: 'Quai du Mistral' }));
  { const c = R[2], a = c.len * 0.42 - 3, b = c.len * 0.42 + 59; c.railGaps = { 1: [[a, b]], '-1': [[a, b]] }; }   /* pas de glissière sous le paravalanche */

  /* vrai si (x, z) est à moins de m mètres du bord d'une chaussée (distance réelle au tracé : MWRN.nearest ne regarde que les tronçons
     dont la boîte contient le point, il manquait les grands rayons des massifs) */
  const roadNear = (x, z, m) => RN.edges.some(e => x > e.box[0] - m && x < e.box[2] + m && z > e.box[1] - m && z < e.box[3] + m
    && e.P.project(x, z).d < e.c.half + m);
  const zoneNear = (x, z, m) => ZONES.some(q => Math.abs(x - q.x) < q.w / 2 + m && Math.abs(z - q.z) < q.d / 2 + m);

  /* ═══ Relief ═══
     Hauteur du terrain : nulle à moins de 16 m du bord d'une chaussée (au-delà de la diagonale d'une case : aucun triangle du relief ne
     passe au-dessus d'une route), nulle sur les lieux, les chalets, le belvédère, Port-Mistral et la plage ; ailleurs un massif qui monte
     vers l'ouest (sommets jusqu'à 200 m) et des collines basses côté mer. La conduite reste plane : les cases dont les quatre coins
     dépassent 0,6 m sont solides (colliders réunis par rangées). */
  const RELIEF = { x0: 400, x1: 1000, z0: -1700, z1: -990, pas: 10 };
  const CHALETS = [[585, -1395], [620, -1430], [548, -1470]];
  const SOMMETS = [[470, -1450, 150, 125], [520, -1250, 120, 95], [440, -1640, 130, 150], [630, -1110, 90, 55], [690, -1600, 100, 80],
    [430, -1080, 110, 110], [600, -1660, 90, 90]];
  const hash = (i, j) => { const v = Math.sin(i * 127.1 + j * 311.7) * 43758.5453; return v - Math.floor(v); };
  const bruit = (x, z) => {
    const i = Math.floor(x), j = Math.floor(z), fx = x - i, fz = z - j, ux = fx * fx * (3 - 2 * fx), uz = fz * fz * (3 - 2 * fz);
    const a = hash(i, j), b = hash(i + 1, j), c = hash(i, j + 1), d = hash(i + 1, j + 1);
    return a + (b - a) * ux + (c - a) * uz + (a - b - c + d) * ux * uz;
  };
  const fbm = (x, z) => bruit(x / 90, z / 90) * 0.55 + bruit(x / 40 + 7, z / 40 + 3) * 0.3 + bruit(x / 17 + 1, z / 17 + 9) * 0.15;
  const ss = (a, b, v) => { const t = Math.max(0, Math.min(1, (v - a) / (b - a))); return t * t * (3 - 2 * t); };
  /* distance au bord de la chaussée la plus proche (giratoires compris) */
  const distRoute = (x, z) => {
    let d = 1e9;
    for (const e of RN.edges) {
      if (x < e.box[0] - 90 || x > e.box[2] + 90 || z < e.box[1] - 90 || z > e.box[3] + 90) continue;
      d = Math.min(d, e.P.project(x, z).d - e.c.half);
    }
    for (const h of RN.hubs) d = Math.min(d, Math.hypot(x - h.cx, z - h.cz) - h.Ro);
    return d;
  };
  /* facteur « constructible » : 0 sur les lieux et les replats habités, 1 ailleurs */
  const plat = (x, z) => {
    let k = ss(16, 70, distRoute(x, z));
    for (const q of ZONES) k = Math.min(k, ss(8, 40, Math.max(Math.abs(x - q.x) - q.w / 2, Math.abs(z - q.z) - q.d / 2)));
    for (const [cx, cz] of CHALETS) k = Math.min(k, ss(14, 40, Math.hypot(x - cx, z - cz)));
    k = Math.min(k, ss(30, 60, Math.hypot(x - 470, z + 1566)));                                        /* belvédère */
    k = Math.min(k, ss(0, 30, Math.max(860 - x, -1665 - z, z + 1535)));                                  /* Port-Mistral */
    k = Math.min(k, ss(0, 40, 975 - x));                                                                 /* plage */
    return k;
  };
  const hcache = new Map();
  const hauteur = (x, z) => {
    const k = Math.round(x * 2) + ',' + Math.round(z * 2);
    if (hcache.has(k)) return hcache.get(k);
    const p = plat(x, z);
    let h = 0;
    if (p > 0) {
      const ouest = Math.pow(Math.max(0, Math.min(1, (1000 - x) / 560)), 0.9);
      h = 6 + 55 * fbm(x, z) * (0.4 + ouest);
      for (const [cx, cz, r, hh] of SOMMETS) {
        const d = Math.hypot(x - cx, z - cz) / r;
        if (d < 1.6) h += hh * Math.exp(-d * d * 1.6) * (0.7 + 0.5 * fbm(x * 2, z * 2));
      }
      h *= p;
    }
    hcache.set(k, h);
    return h;
  };
  const pente = (x, z) => Math.hypot(hauteur(x + 3, z) - hauteur(x - 3, z), hauteur(x, z + 3) - hauteur(x, z - 3)) / 6;
  /* couleur d'un sommet du relief : prés, pelouses alpines, roche en strates, éboulis, neige */
  const couleur = (h, pt, x, z) => {
    const n = bruit(x / 6, z / 6);
    if (h > 118 + n * 25) return 0xf2f4f8;
    if (pt > 0.85 || h > 55 + n * 20) {
      const bande = Math.floor(h / 5 + n * 1.5) % 3;
      return [0x7c766a, 0x5f5a52, 0x8e877a][bande];
    }
    if (h > 26 + n * 10) return pt > 0.55 ? 0x8f8a72 : 0x7a8f52;
    return h < 1 ? 0x6f9a4a : [0x6a9446, 0x5e8a3e, 0x74984a][Math.floor(n * 3) % 3];
  };
  function* relief(U, rnd) {
    const { x0, x1, z0, z1, pas } = RELIEF, nx = Math.round((x1 - x0) / pas), nz = Math.round((z1 - z0) / pas);
    const H = [];
    /* on rend la main toutes les 8 ms (et non toutes les n rangées) : les rangées de montagne coûtent bien plus que les rangées plates,
       une tranche de rangées hautes dépassait 45 ms */
    let t = performance.now();
    const pause = () => {
      if (performance.now() - t < 8) return false;
      t = performance.now();
      return true;
    };
    for (let i = 0; i <= nx; i++) { H.push([]); for (let j = 0; j <= nz; j++) H[i].push(hauteur(x0 + i * pas, z0 + j * pas)); if (pause()) yield; }
    const B = D.B('core', 'plain'), up = [0, 1, 0], P = (i, j) => [x0 + i * pas, H[i][j] - 0.02, z0 + j * pas];
    for (let i = 0; i < nx; i++) {
      for (let j = 0; j < nz; j++) {
        const h4 = [H[i][j], H[i + 1][j], H[i + 1][j + 1], H[i][j + 1]];
        if (Math.max(...h4) < 0.05) continue;   /* case plate : le sol du monde suffit */
        const a = P(i, j), b = P(i + 1, j), c = P(i + 1, j + 1), d = P(i, j + 1);
        for (const [p, q, r] of [[a, b, c], [a, c, d]]) {
          const hm = (p[1] + q[1] + r[1]) / 3, mx = (p[0] + q[0] + r[0]) / 3, mz = (p[2] + q[2] + r[2]) / 3;
          const pt = Math.hypot(Math.max(p[1], q[1], r[1]) - Math.min(p[1], q[1], r[1])) / pas;
          B.tri(p, q, r, couleur(hm, pt, mx, mz), null, up);
        }
      }
      if (pause()) yield;
    }
    /* colliders : cases dont les quatre coins dépassent 0,6 m, réunies en bandes est-ouest */
    for (let j = 0; j < nz; j++) {
      let deb = -1;
      for (let i = 0; i <= nx; i++) {
        const solide = i < nx && Math.min(H[i][j], H[i + 1][j], H[i + 1][j + 1], H[i][j + 1]) > 0.6;
        if (solide && deb < 0) deb = i;
        if (!solide && deb >= 0) { U.colBox(x0 + deb * pas, z0 + j * pas, x0 + i * pas, z0 + (j + 1) * pas); deb = -1; }
      }
    }
  }
  /* sapin posé à la hauteur y : tronc et trois cônes */
  let sapins = 0;
  function sapin(U, x, z, y, s, col) {
    const pl = D.B('core', 'plain');
    pl.cyl(0.14 * s, 0.22 * s, 2.2 * s, 5, x, y + 1.1 * s, z, 0x5a3e28);
    for (let k = 0; k < 3; k++) { const r = (1.9 - k * 0.5) * s; pl.cyl(0.05 * s, r, 2.4 * s, 7, x, y + (2.4 + k * 1.5) * s, z, k % 2 ? col : 0x2f6a38); }
    sapins++;
  }
  /* paravalanche sur la Route du Col : mur côté montagne, piliers côté vallée, toit de béton à 6 m (au-dessus de tout véhicule) */
  function paravalanche(U, e) {
    if (!e) return;
    const s0 = e.len * 0.42, s1 = s0 + 56, hw = e.c.half;
    const q = e.P.pos((s0 + s1) / 2, 40), q2 = e.P.pos((s0 + s1) / 2, -40), sdM = hauteur(q[0], q[1]) >= hauteur(q2[0], q2[1]) ? 1 : -1;
    const cn = D.B('core', 'conc');
    RT.wall(e.P, sdM * (hw + 0.7), 6.4, 0.8, 0xbab4a6, { s0, s1, mat: 'conc', cols: U.walls, step: 4 });
    for (let st = s0; st <= s1 + 0.1; st += 7) {
      const p = e.P.pos(st, -sdM * (hw + 0.9)), t = e.P.tan(st), ry = Math.atan2(t[0], t[1]);
      cn.box(0.7, 6.0, 0.7, p[0], 3.0, p[1], 0xc4beb0, ry);
      MWRV.rotBox(U.walls, p, 0.8, 0.8, ry);
    }
    for (let st = s0; st < s1; st += 4) {
      const sa = st, sb = Math.min(s1, st + 4), m = e.P.pos((sa + sb) / 2, 0), t = e.P.tan((sa + sb) / 2), ry = Math.atan2(t[0], t[1]);
      cn.box(2 * hw + 3.2, 0.6, sb - sa + 0.05, m[0], 6.4, m[1], 0xb0aa9c, ry);
    }
    for (const w of U.walls) if (w.seg && !w.equip) w.equip = true;
  }

  MWR.addRegion({
    id: 'montagne', nom: 'Corniche du Mistral', court: 'Corniche', box: BOX, col: '#8a9a7a', fogK: 1.25, limit: 80, spawn: { x: 780, z: -1010, ry: 0 },
    mapPolys: [{ col: '#7e8c6a', pts: [[400, -1700], [1010, -1700], [1010, -990], [400, -990]] }, { col: '#c9c4b8', pts: [[400, -1700], [640,
        -1700], [640, -1250], [400, -1250]] },
      { col: '#e8dcae', pts: [[1000, -1700], [1012, -1700], [1012, -990], [1000, -990]] }, { col: '#2f6fa8', pts: [[1012, -1700], [1200, -1700],
          [1200, -990], [1012, -990]] }],
    build: function* (U) {
      const rnd = D.rng(7004), pl = D.B('core', 'plain');
      for (const e of R) { RN.surface(e, 0, e.len, U.walls); }
      RN.nodePatch(net.nodes.get('mi_c'));
      yield;
      /* ── mer, plage, jetée ── */
      pl.box(190, 0.2, 710, 1105, -0.115, -1345, 0x2f6fa8);       /* face haute −0,015 */
      pl.box(12, 0.1, 710, 1002, -0.06, -1345, 0xe6d8a8);         /* plage : face haute −0,01 */
      /* muret de la promenade entre la plage et la mer : c'est lui qui arrête la voiture */
      D.B('core', 'stone').box(0.8, 0.8, 750, 1009.6, 0.4, -1365, 0xd8ccb0);
      U.colBox(1009.2, -1740, 1010, -1561);
      U.colBox(1009.2, -1551, 1010, -990);
      pl.box(60, 1, 8, 1041, 0.4, -1556, 0xb4b2aa); U.colBox(1011, -1560, 1071, -1552);
      /* phare */
      for (let i = 0; i < 4; i++) pl.cyl(2.8 - i * 0.2, 3.2 - i * 0.2, 6, 12, 1085, 3 + i * 6, -1640, i % 2 ? 0xc02a2a : 0xf0f0ea);
      pl.cyl(2, 2, 3, 12, 1085, 27, -1640, 0x3a3f46); D.B('core', 'lamph').box(2.4, 2, 2.4, 1085, 29, -1640, 0xffffff);
      pl.cyl(2.6, 2.6, 1, 12, 1085, 31, -1640, 0xc02a2a);
      pl.box(10, 1, 10, 1085, 0.2, -1640, 0xb4b2aa); U.colBox(1080, -1645, 1090, -1635);
      /* bateaux */
      for (let i = 0; i < 6; i++) { const x = 1090 + (i % 2) * 20, z = -1590 + i * 10; pl.box(4, 1.2, 10, x, 0.2, z, [0xf0f0ea, 0x2a5a9a,
          0xc02a2a][i % 3]); pl.box(0.2, 7, 0.2, x, 4, z, 0xdcdcd4); }
      yield;
      /* ── relief : un terrain en hauteurs (pas de 10 m), plat près des routes et des lieux, qui monte en pentes herbeuses puis en roche
         à strates jusqu'aux sommets enneigés à l'ouest ; collines basses côté mer ; colliders par rangées de cases déjà hautes ── */
      yield* relief(U, rnd);
      yield 'flush';
      /* ── sapins en masse sur les flancs (posés sur le relief) ── */
      const vert = [0x2b5a30, 0x2f6a38, 0x264e2c, 0x356e3a];
      /* pause toutes les 8 ms (300 tentatives d'un coup pouvaient poser une centaine de sapins : plus de 45 ms) ; le tirage au hasard
         ne dépend pas des pauses, la forêt reste la même */
      let t = performance.now();
      for (let i = 0; i < 2600 && sapins < 900; i++) {
        const x = RELIEF.x0 + rnd() * (RELIEF.x1 - RELIEF.x0), z = RELIEF.z0 + rnd() * (RELIEF.z1 - RELIEF.z0), h = hauteur(x, z);
        if (h < 0.8 || h > 85 || pente(x, z) > 1.1) continue;
        sapin(U, x, z, h - 0.4, 0.9 + rnd() * 0.8, vert[i % 4]);
        if (performance.now() - t > 8) {
          yield;
          t = performance.now();
        }
      }
      /* quelques sapins isolés sur les replats, au bord des prés (avec collider : le sol y est plat) */
      for (let i = 0; i < 160; i++) {
        const x = 420 + rnd() * 560, z = -1690 + rnd() * 690;
        if (hauteur(x, z) > 0.01 || roadNear(x, z, 6) || zoneNear(x, z, 10) || x > 975) continue;
        if (x > 860 && z < -1535) continue;
        sapin(U, x, z, 0, 0.9 + rnd() * 0.6, vert[i % 4]);
        U.col(x, z, 0.7, 0.7);
      }
      yield;
      /* ── murets de pierre côté mer le long de la corniche, paravalanche sur la Route du Col ── */
      for (const e of R) {
        if (e.id !== 'MI_Co1' && e.id !== 'MI_Co2') continue;
        let a0 = null;
        const fin = (sa, sb, sd) => {
          if (sb - sa > 6) RT.wall(e.P, sd * (e.c.half + 0.6), 0.8, 0.5, 0xc8bca0, { s0: sa, s1: sb, mat: 'stone', cols: U.walls });
        };
        let sdPrec = 0;
        for (let st = e.trimA + 4; st < e.len - e.trimB - 4; st += 4) {
          const t = e.P.tan(st), sd = Math.abs(t[1]) > 0.45 ? (-t[1] > 0 ? 1 : -1) : 0;   /* côté est (vers la mer) quand la route va nord-sud */
          if (sd !== sdPrec) { if (a0 != null && sdPrec) fin(a0, st, sdPrec); a0 = sd ? st : null; sdPrec = sd; }
        }
        if (a0 != null && sdPrec) fin(a0, e.len - e.trimB - 4, sdPrec);
      }
      for (const w of U.walls) if (w.seg && !w.equip) w.equip = true;   /* murets au bord de la chaussée : équipements de la route */
      paravalanche(U, R.find(e => e.id === 'MI_Col'));
      yield;
      /* ── chalets sur les replats de la Route du Col ── */
      for (const [x, z] of CHALETS) {
        if (roadNear(x, z, 9) || zoneNear(x, z, 8)) continue;
        const o = D.H.randomBuilding({ x, z, w: 10, d: 8, front: 'E', floors: 2 });
        Object.assign(o, { x, z, w: 10, d: 8, front: 'E', wall: 'stone', roof: 'gable', shop: false, floors: 2, H: 6.4, balcony: true, terrace: false,
          tint: 0xffffff, shut: 0x6a3a22, rh: 3.2 });
        D.H.building(o);
        U.col(x, z, 10, 8);
        D.B('core', 'wood').box(8, 1.0, 0.3, x + 7, 0.5, z, 0x7a5a3a); U.col(x + 7, z, 8, 0.4);   /* barrière de bois */
      }
      yield;
      /* ── Port-Mistral : maisons colorées autour du quai ── */
      const TINTS = [0xf0b890, 0xe8d070, 0x90c0e0, 0xe89090, 0xa8d8a0, 0xf4e8d0];
      for (let i = 0; i < 14; i++) {
        const x = 880 + (i % 4) * 30 + rnd() * 6, z = -1640 + Math.floor(i / 4) * 24 + rnd() * 5, w = 11 + rnd() * 3, d = 9 + rnd() * 2;
        if (roadNear(x, z, 10) || zoneNear(x, z, 8) || x + w / 2 > 1000) continue;
        const o = D.H.randomBuilding({ x, z, w, d, front: 'E', floors: 2 });
        Object.assign(o, { x, z, w, d, front: 'E', wall: 'plaster', roof: 'gable', shop: false, floors: 2, H: 6.6, balcony: false,
            tint: TINTS[i % 6], shut: 0x2a5a9a });
        D.H.building(o);
        U.col(x, z, w, d);
      }
      yield;
      /* ── belvédère : aire de stationnement et muret en pierre au bout de la Route du Col ── */
      D.B('core', 'asphB').box(26, 0.04, 18, 470, 0.03, -1566, 0x9a9a98);
      RT.wall(RT.path([[456, -1576], [484, -1576]]), 0, 1.0, 0.5, 0xb8aa90, { mat: 'stone', cols: U.walls });
      yield;
      /* ── lieux ── */
      for (const z of ZONES) {
        const zz = MW.zone(z.id);
        if (z.type === 'garage') {
          if (D.garageOne) D.garageOne(zz, { wall: 'stone', tint: 0xffffff, parapet: 0x2a3a4a, floor: 'epoxy', ftint: 0xd0ccc0, dado: ['plaster',
              0xc8c8c0], upper: ['plaster', 0xf0efe8], stripe: 0x2a6a9a,
            ceil: 0xf0eee6, lift: 0x2a6a9a, chest: 0x9ab8d0, glassFront: false, win: { ww: 1.8, wh: 1.0, sp: 3.8 }, clutter: 1,
            sign: { bg: '#2a6a9a', fg: '#ffffff', t1: 'GARAGE DU COL', t2: 'Montagne · 4x4 · Pneus neige', w: 9, h: 1.8 } });
        } else if (z.type === 'station') A.station(U, zz);
        else A.shell(U, zz, { shop: false, floors: 2, H: z.H, roof: 'gable', tint: 0xffffff });
        yield;
      }
    },
  });
})();
