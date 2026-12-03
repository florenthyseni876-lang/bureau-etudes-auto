'use strict';
/* ───────────── Mode « Mécanicien » — RÉGION CORNICHE DU MISTRAL (montagne et côte, au nord-est) ─────────────
   Entrée par l'échangeur Montagne (A4 puis RN5) et la Route de la Corniche (départementale sinueuse, glissières, 80 km/h) qui longe la côte
   jusqu'au petit port de Port-Mistral ; la Route du Col monte vers un belvédère. Massifs à pointe enneigée (décor, avec colliders), pinèdes,
   mer, plage, phare, quai et bateaux. Le relief est décoratif : la conduite reste plane (js/40).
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
  const E = (id, a, b, name, cls, via, fil) => R.push(net.edge(id, a, b, { cls, name, via, fillet: fil, rails: cls !== 'rue' }));
  E('MI_Co1', 'hM_N', 'mi_c', 'Route de la Corniche', 'dep', [[780, -1110], [840, -1170], [780, -1230]], 70);
  E('MI_Co2', 'mi_c', 'mi_p', 'Route de la Corniche', 'dep', [[740, -1380], [850, -1430], [930, -1500]], 60);
  E('MI_Col', 'mi_c', 'mi_b', 'Route du Col', 'dep', [[600, -1340], [520, -1430], [500, -1520]], 60);
  R.push(net.edge('MI_Q', 'mi_p', 'mi_q', { cls: 'rue', name: 'Quai du Mistral' }));

  /* vrai si (x, z) est à moins de m mètres du bord d'une chaussée (distance réelle au tracé : MWRN.nearest ne regarde que les tronçons
     dont la boîte contient le point, il manquait les grands rayons des massifs) */
  const roadNear = (x, z, m) => RN.edges.some(e => x > e.box[0] - m && x < e.box[2] + m && z > e.box[1] - m && z < e.box[3] + m
    && e.P.project(x, z).d < e.c.half + m);
  const zoneNear = (x, z, m) => ZONES.some(q => Math.abs(x - q.x) < q.w / 2 + m && Math.abs(z - q.z) < q.d / 2 + m);

  MWR.addRegion({
    id: 'montagne', nom: 'Corniche du Mistral', court: 'Corniche', box: BOX, col: '#8a9a7a', fogK: 1.25, limit: 80, spawn: { x: 780, z: -1010, ry: 0 },
    mapPolys: [{ col: '#7e8c6a', pts: [[400, -1700], [1010, -1700], [1010, -990], [400, -990]] }, { col: '#c9c4b8', pts: [[400, -1700], [640,
        -1700], [640, -1250], [400, -1250]] },
      { col: '#e8dcae', pts: [[1000, -1700], [1012, -1700], [1012, -990], [1000, -990]] }, { col: '#2f6fa8', pts: [[1012, -1700], [1200, -1700],
          [1200, -990], [1012, -990]] }],
    build: function* (U) {
      const rnd = D.rng(7004), pl = D.B('core', 'plain'), far = D.B('far', 'plain');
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
      /* ── massifs : cônes à facettes, sommets enneigés ; décor lointain (couche « far ») avec colliders ── */
      const peaks = [];
      const peak = (x, z, r, h, col) => {
        if (roadNear(x, z, r + 14) || zoneNear(x, z, r)) return;   /* le pied du cône (rayon r) reste à 14 m des chaussées */
        if (peaks.some(p => Math.hypot(p[0] - x, p[1] - z) < (p[2] + r) * 0.55)) return;
        far.cyl(r * 0.05, r, h, 9, x, h / 2, z, col, 0, 0, rnd() * 3);
        far.cyl(r * 0.02, r * 0.3, h * 0.28, 9, x, h * 0.86, z, 0xf2f4f8, 0, 0, 0);
        U.col(x, z, r * 1.1, r * 1.1);
        peaks.push([x, z, r]);
      };
      for (let i = 0; i < 70; i++) {
        const x = 405 + rnd() * 330, z = -1695 + rnd() * 690, near = Math.hypot(x - 540, z + 1350) < 120;
        peak(x, z, 40 + rnd() * 70, near ? 150 + rnd() * 90 : 90 + rnd() * 120, [0x7a7870, 0x8a8478, 0x6a6e68, 0x7e7a6e][i % 4]);
      }
      yield 'flush';
      /* ── falaises le long de la corniche, côté montagne (ouest) : blocs de roche empilés, à 2 m au moins du bord de la chaussée ── */
      const ROC = [0x8a8478, 0x7a756c, 0x9a9488, 0x6e6a62];
      const rocher = (x, z, r, h, col) => {
        pl.sph(r, h, r * (0.8 + rnd() * 0.4), 0, x, h * 0.45, z, col, rnd() * 3);
        U.col(x, z, r * 1.2, r * 1.2);
      };
      for (const e of R) {
        if (e.cls !== 'dep') continue;
        for (let s = e.trimA + 25; s < e.len - e.trimB - 25; s += 7 + rnd() * 6) {
          const a = e.P.pos(s, 1), b = e.P.pos(s, -1), sd = a[0] < b[0] ? 1 : -1;   /* côté ouest de la route */
          /* le bloc (rayon horizontal jusqu'à 1,2 r) reste à 1,4 m au moins du bord de toute chaussée */
          const r = 3.5 + rnd() * 3.5, o = sd * (e.c.half + 1.6 + r * 1.25 + rnd() * 3), q = e.P.pos(s, o);
          if (zoneNear(q[0], q[1], 6) || roadNear(q[0], q[1], r * 1.2 + 1.4) || peaks.some(p => Math.hypot(p[0] - q[0], p[1] - q[1]) < p[2] * 0.8)) continue;
          rocher(q[0], q[1], r, r * (1.1 + rnd() * 0.7), ROC[Math.floor(rnd() * ROC.length)]);
          const q2 = e.P.pos(s + 2, o + sd * r * 1.1);   /* second bloc, plus haut, en retrait : la falaise monte en gradins */
          if (rnd() < 0.5 && !roadNear(q2[0], q2[1], r + 1.4)) rocher(q2[0], q2[1], r * 1.1, r * (1.6 + rnd() * 0.8), ROC[Math.floor(rnd() * ROC.length)]);
        }
      }
      /* rochers épars dans la pente */
      for (let i = 0; i < 60; i++) {
        const x = 420 + rnd() * 570, z = -1680 + rnd() * 670, r = 0.8 + rnd() * 2.2;
        if (roadNear(x, z, r + 3) || zoneNear(x, z, 8) || x > 995 || peaks.some(p => Math.hypot(p[0] - x, p[1] - z) < p[2] + r)) continue;
        rocher(x, z, r, r * (0.8 + rnd() * 0.6), ROC[i % 4]);
      }
      yield;
      /* ── chalets le long de la Route du Col ── */
      for (const [x, z] of [[585, -1395], [620, -1430], [548, -1470]]) {
        if (roadNear(x, z, 9) || zoneNear(x, z, 8) || peaks.some(p => Math.hypot(p[0] - x, p[1] - z) < p[2] + 8)) continue;
        const o = D.H.randomBuilding({ x, z, w: 10, d: 8, front: 'E', floors: 2 });
        Object.assign(o, { x, z, w: 10, d: 8, front: 'E', wall: 'stone', roof: 'gable', shop: false, floors: 2, H: 6.4, balcony: true, terrace: false,
          tint: 0xffffff,
          shut: 0x6a3a22, rh: 3.2 });
        D.H.building(o);
        U.col(x, z, 10, 8);
        D.B('core', 'wood').box(8, 1.0, 0.3, x + 7, 0.5, z, 0x7a5a3a); U.col(x + 7, z, 8, 0.4);   /* barrière de bois */
      }
      yield;
      /* ── pinèdes ── */
      RT.forest([405, -1695, 1000, -995], 130, rnd, { ok: (x, z) => !roadNear(x, z, 8) && !zoneNear(x, z, 10)
          && !peaks.some(p => Math.hypot(p[0] - x, p[1] - z) < p[2] * 0.9) && !(x > 1000), cols: U.walls, kind: 'c', smin: 1, smax: 1.6 });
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
