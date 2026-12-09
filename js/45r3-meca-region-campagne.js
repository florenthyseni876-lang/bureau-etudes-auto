'use strict';
/* ───────────── Mode « Mécanicien » — RÉGION VALCOMBE (village de campagne, à l'ouest) ─────────────
   Entrée par l'échangeur Valcombe (A3, x = −1050) puis la départementale D12 (80 km/h). Village de pierre (rue de l'Église, église, maisons),
   départementale D45 vers le nord et le sud, chemins de terre, champs en damier (blé, prairie, labours), fermes avec granges et silos,
   moulin, éoliennes, haies. Lieux : Garage de Valcombe (garage à vendre), Station de Valcombe, Casse Auto Valcombe (pièces d'occasion),
   Longère de campagne (à vendre). Données : aucune sauvegarde. */
(() => {
  const D = MWD, RT = MWRT, RN = MWRN, A = MWRA, net = A.net, PI = Math.PI;
  const BOX = [-1750, 100, -1090, 760];

  const ZONES = [
    { id: 'garage10', nom: 'Garage de Valcombe', court: 'Garage Valcombe', type: 'garage', x: -1380, z: 470, w: 24, d: 20, side: 'N', H: 5.4,
        wall: 0xc2b8a0, roof: 0x6a4a3a,
      sign: 0xb03a2a, fg: '#fff', interior: true, np: 2, floor: 0x70746e, immo: 1 },
    { id: 'station_val', nom: 'Station de Valcombe', court: 'Station Valcombe', type: 'station', x: -1290, z: 398, w: 14, d: 8, side: 'S', H: 4.2,
        wall: 0xe6e6e0, roof: 0x3a3f46,
      sign: 0x2f7a3a, fg: '#fff' },
    { id: 'casse', nom: 'Casse Auto Valcombe', court: 'Casse Auto', type: 'magasin', x: -1320, z: 490, w: 20, d: 14, side: 'N', H: 5,
        wall: 0xb8b0a0, roof: 0x6a5a4a,
      sign: 0xd88a20, fg: '#fff' },
    { id: 'loge8', nom: 'Longère de campagne', court: 'Longère', type: 'logement', x: -1480, z: 395, w: 14, d: 11, side: 'S', H: 6, wall: 0xd8c8a8,
        roof: 0x8a4a3a,
      sign: 0x3a5a7a, fg: '#fff', immo: 1 },
  ];
  MWRA.immo.push({ id: 'garage10', kind: 'garage', nom: 'Garage de Valcombe', prix: 36000, charges: 360, taux: 66, ponts: 2, decote: 0.2,
      credit: 240, req: { rep: 15 },
    clients: 'Clientèle rurale : vieilles berlines, utilitaires et petits tracteurs.', signU: -4.3, signY: 2.2, signW: 2.8,
        desc: 'Le garage du village : peu de charges, une clientèle fidèle et beaucoup de vieilles voitures.' });
  MWRA.immo.push({ id: 'loge8', kind: 'logement', nom: 'Longère de campagne', like: 'loge3', prix: 85000, charges: 110, loyer: 160, decote: 0.15,
      credit: 300, req: { rep: 15 },
    reveil: 405, stock: 20, parking: 2, prestige: 1, repos: 20, signU: -4.6, signY: 1.9, signW: 2.6,
        desc: 'Une longère en pierre avec grange, au calme, à deux pas du village.' });
  for (const z of ZONES) MW.addZone(Object.assign({ region: 'campagne' }, z));

  /* ═══ Routes ═══ */
  const nd = (id, x, z, k) => net.node(id, x, z, { kind: k || 'plain' });
  nd('va_e', -1330, 430); nd('va_c', -1420, 430); nd('va_w', -1510, 430); nd('va_we', -1740, 430, 'end');
  nd('va_n', -1420, 110, 'end'); nd('va_s', -1420, 750, 'end');
  nd('va_t1', -1200, 430); nd('va_t1n', -1200, 230, 'end'); nd('va_t1s', -1200, 640, 'end'); nd('va_t2', -1420, 230); nd('va_t2w', -1640, 230, 'end');
  const R = [];
  const E = (id, a, b, name, cls, via) => R.push(net.edge(id, a, b, { cls: cls || 'dep', name, via }));
  E('VA_D12a', 'hV_W', 'va_t1', 'D12', 'dep'); E('VA_D12b', 'va_t1', 'va_e', 'D12', 'dep');
  E('VA_Eg1', 'va_e', 'va_c', "Rue de l'Église", 'rue'); E('VA_Eg2', 'va_c', 'va_w', "Rue de l'Église", 'rue');
  E('VA_D12c', 'va_w', 'va_we', 'D12', 'dep');
  E('VA_D45n', 'va_c', 'va_t2', 'D45', 'dep'); E('VA_D45n2', 'va_t2', 'va_n', 'D45', 'dep'); E('VA_D45s', 'va_c', 'va_s', 'D45', 'dep');
  E('VA_T1n', 'va_t1', 'va_t1n', 'Chemin des Blés', 'chemin'); E('VA_T1s', 'va_t1', 'va_t1s', 'Chemin des Blés', 'chemin');
  E('VA_T2', 'va_t2', 'va_t2w', 'Chemin du Moulin', 'chemin');

  const roadNear = (x, z, m) => !!RN.nearest(x, z, m);
  /* lieux de la région, y compris la concession d'occasions de js/45k */
  const zoneNear = (x, z, m) => MW.zones.some(q => q.region === 'campagne' && Math.abs(x - q.x) < q.w / 2 + m && Math.abs(z - q.z) < q.d / 2 + m);

  MWR.addRegion({
    id: 'campagne', nom: 'Valcombe', court: 'Valcombe', box: BOX, col: '#9ab86a', fogK: 1.25, limit: 80, spawn: { x: -1130, z: 424, ry: -PI / 2 },
    mapPolys: [{ col: '#a9c477', pts: [[-1750, 100], [-1090, 100], [-1090, 760], [-1750, 760]] }, { col: '#d8c870', pts: [[-1650, 120], [-1460,
        120], [-1460, 330], [-1650, 330]] },
      { col: '#b89a6a', pts: [[-1370, 520], [-1130, 520], [-1130, 720], [-1370, 720]] }, { col: '#d8c870', pts: [[-1370, 120], [-1130, 120], [-1130,
          320], [-1370, 320]] }],
    build: function* (U) {
      const rnd = D.rng(7003), pl = D.B('core', 'plain');
      for (const e of R) { RN.surface(e, 0, e.len, U.walls); if (e.cls !== 'chemin') A.lamps(e, 60); }
      for (const n of ['va_e', 'va_c', 'va_w', 'va_t1', 'va_t2']) RN.nodePatch(net.nodes.get(n));
      yield;
      /* ── champs : un damier de 100 à 160 m, jamais sur une route, ni dans le village ── */
      const FC = [0xd8c060, 0x6aa040, 0x8a6a46, 0xc8b050, 0x7ab050];
      let k = 0;
      for (let x = -1740; x < -1100; x += 130) for (let z = 110; z < 750; z += 120) {
        const w = 118, d = 108, cx = x + 65, cz = z + 60;
        if (Math.abs(cx + 1420) < 95 && Math.abs(cz - 430) < 95) continue;    /* village */
        const bad = [[-w / 2, -d / 2], [w / 2, -d / 2], [-w / 2, d / 2], [w / 2, d / 2], [0, 0], [0, -d / 2], [0, d / 2], [-w / 2, 0], [w / 2,
            0]].some(([a, b]) => roadNear(cx + a, cz + b, 5) || zoneNear(cx + a, cz + b, 8));
        if (bad || cx + w / 2 > -1096) continue;
        const col = FC[k++ % FC.length];
        pl.box(w, 0.08, d, cx, -0.052, cz, col);    /* face haute à −0,012 m */
        if (col === 0x8a6a46 || col === 0xc8b050) for (let s = -d / 2 + 4; s < d / 2 - 2; s += 4) D.B('core', 'mark').box(w - 6, 0.01, 0.6, cx,
            -0.007, cz + s, col === 0x8a6a46 ? 0x6a4a2c : 0xa89030);
        /* haie sur un côté */
        for (let t = -w / 2; t < w / 2; t += 9) if (rnd() < 0.8) { RT.tree(cx + t, cz - d / 2 - 1.5, 0.7 + rnd() * 0.3, 'r'); }
      }
      yield;
      /* ── village : maisons de pierre le long de la rue de l'Église ── */
      const placed = [];
      for (const e of [R[2], R[3]]) {
        for (let s = e.trimA + 12; s < e.len - e.trimB - 10; s += 17) for (const sd of [-1, 1]) {
          const q = e.P.pos(s, sd * 15);
          if (zoneNear(q[0], q[1], 6) || roadNear(q[0], q[1], 9) || Math.abs(q[0] + 1420) < 16) continue;
          const w = 10 + rnd() * 5, d = 8 + rnd() * 3, front = sd > 0 ? 'N' : 'S', fl = 1 + Math.floor(rnd() * 2);
          if (placed.some(p => Math.abs(p[0] - q[0]) < (p[2] + w) / 2 + 1 && Math.abs(p[1] - q[1]) < (p[3] + d) / 2 + 1)) continue;
          const o = D.H.randomBuilding({ x: q[0], z: q[1], w, d, front, floors: fl });
          Object.assign(o, { x: q[0], z: q[1], w, d, front, wall: 'stone', roof: 'gable', shop: false, floors: fl, H: fl * 3 + 0.6, balcony: false,
              tint: 0xffffff, shut: 0x3a5a4a });
          D.H.building(o);
          U.col(q[0], q[1], w, d);
          placed.push([q[0], q[1], w, d]);
        }
      }
      yield 'flush';
      /* ── église : nef, clocher et flèche ── */
      {
        const x = -1452, z = 362, st = D.B('core', 'stone'), tl = D.B('core', 'tiles');
        st.box(10, 9, 22, x, 4.5, z, 0xe6dcc4); st.box(6, 22, 6, x, 11, z + 14, 0xe6dcc4);
        tl.cyl(0, 4.6, 10, 4, x, 27, z + 14, 0x6a7a8a, 0, 0, PI / 4);
        D.B('core', 'roofflat').box(10.6, 0.5, 22.6, x, 9.25, z, 0x7a7a74);
        pl.box(0.3, 3, 0.3, x, 33.5, z + 14, 0x8a7a30);
        U.col(x, z, 10, 22);       /* nef */
        U.col(x, z + 14, 6, 6);    /* clocher */
      }
      /* ── fermes : maison, grange, silo, bottes de paille ── */
      for (const [fx, fz, ry] of [[-1250, 180, 0], [-1560, 650, 0], [-1240, 610, 0]]) {
        A.bloc(U, fx, fz, 26, 14, 8, 0x9a6a4a, 'S', { door: 0x6a4a3a });
        A.bloc(U, fx + 22, fz + 16, 12, 9, 5.5, 0xc8b898, 'S', { mat: 'plaster', door: 0x5a3a2a });
        pl.cyl(3, 3, 14, 12, fx - 18, 7, fz + 8, 0xc0c4c8); U.col(fx - 18, fz + 8, 6.4, 6.4);
        for (let i = 0; i < 5; i++) { pl.cyl(1.1, 1.1, 1.4, 10, fx - 4 + i * 3.4, 0.7, fz + 22, 0xd8c060, 0, PI / 2); U.col(fx - 4 + i * 3.4,
            fz + 22, 2.2, 2.2); }
      }
      yield;
      /* ── moulin et éoliennes ── */
      {
        const x = -1640, z = 270;
        pl.cyl(2.2, 4, 14, 10, x, 7, z, 0xe0d6c0); D.B('core', 'tiles').cyl(0, 4.6, 4, 10, x, 16, z, 0x6a4a3a);
        for (let i = 0; i < 4; i++) { const a = i * PI / 2 + 0.3; pl.box(1.2, 9, 0.2, x + Math.sin(a) * 0, 14 + Math.cos(a) * 4.5, z - 4.1, 0xe8e0d0, 0, a); }
        U.col(x, z, 8, 8);
        for (const [wx, wz] of [[-1180, 140], [-1180, 330], [-1250, 720]]) {
          pl.cyl(0.35, 0.7, 42, 8, wx, 21, wz, 0xe8e8e8); pl.box(2, 2, 5, wx, 42, wz, 0xdadada);
          for (let i = 0; i < 3; i++) { const a = i * PI * 2 / 3 + 0.4; pl.box(0.5, 16, 0.2, wx, 42 + Math.cos(a) * 8, wz + 3 + Math.sin(a) * 0,
              0xf0f0f0, 0, a); }
          U.col(wx, wz, 2, 2);
        }
      }
      yield;
      /* ── clôtures de bois le long des départementales (colliders en segments), sauf dans le village et aux carrefours ── */
      const bois = D.B('core', 'wood');
      for (const e of R) {
        if (e.cls !== 'dep') continue;
        for (const sd of [1, -1]) {
          let prev = null;
          for (let s = e.trimA + 18; s < e.len - e.trimB - 18; s += 3) {
            const q = e.P.pos(s, sd * (e.c.half + 2.6));
            const libre = !(Math.abs(q[0] + 1420) < 105 && Math.abs(q[1] - 430) < 105) && !zoneNear(q[0], q[1], 4);
            if (!libre) { prev = null; continue; }
            bois.box(0.14, 1.15, 0.14, q[0], 0.57, q[1], 0x6a4e34);
            if (prev) {
              const l = Math.hypot(q[0] - prev[0], q[1] - prev[1]), ry = Math.atan2(q[0] - prev[0], q[1] - prev[1]);
              for (const y of [0.55, 0.95]) bois.box(0.07, 0.12, l, (q[0] + prev[0]) / 2, y, (q[1] + prev[1]) / 2, 0x8a6a48, ry);
              RT.segCol(U.walls, prev, q, 0.1);
            }
            prev = q;
          }
        }
      }
      yield;
      /* ── poteaux électriques le long de la D12, vaches dans les prés ── */
      {
        let prev = null;
        for (const e of [R[0], R[1]]) for (let s = e.trimA + 20; s < e.len - e.trimB - 10; s += 42) {
          const q = e.P.pos(s, -(e.c.half + 6.5));
          pl.cyl(0.13, 0.17, 8.5, 6, q[0], 4.25, q[1], 0x6a4e34); pl.box(0.14, 0.14, 1.8, q[0], 8.1, q[1], 0x6a4e34);
          U.col(q[0], q[1], 0.4, 0.4);
          if (prev) for (const k of [-0.8, 0, 0.8]) {
            const l = Math.hypot(q[0] - prev[0], q[1] - prev[1]);
            pl.box(0.035, 0.035, l, (q[0] + prev[0]) / 2, 7.95, (q[1] + prev[1]) / 2 + k, 0x2a2a2a, Math.atan2(q[0] - prev[0], q[1] - prev[1]));
          }
          prev = q;
        }
        for (const [cx, cz] of [[-1300, 690], [-1600, 170], [-1290, 260]]) for (let i = 0; i < 5; i++) {
          const x = cx + (rnd() - 0.5) * 50, z = cz + (rnd() - 0.5) * 40;
          if (roadNear(x, z, 4) || zoneNear(x, z, 6)) continue;
          const Lv = D.L(pl, x, z, rnd() * PI * 2, 0), robe = rnd() < 0.5 ? 0xf2f0ea : 0x8a5a3a;
          Lv.box(0.8, 0.75, 1.7, 0, 1.0, 0, robe); Lv.box(0.9, 0.4, 0.6, 0, 1.15, 0.2, 0x2a2a2a); Lv.box(0.45, 0.45, 0.55, 0, 1.25, 1.05, robe);
          for (const [a, b] of [[-0.3, -0.6], [0.3, -0.6], [-0.3, 0.6], [0.3, 0.6]]) Lv.box(0.14, 0.65, 0.14, a, 0.32, b, robe);
          U.col(x, z, 1.4, 1.4);
        }
      }
      yield;
      /* ── bosquets ── */
      RT.forest([-1740, 110, -1100, 750], 90, rnd, { ok: (x, z) => !roadNear(x, z, 10) && !zoneNear(x, z, 12) && !(Math.abs(x + 1420) < 100
          && Math.abs(z - 430) < 70), cols: U.walls, smin: 0.9, smax: 1.5 });
      yield;
      /* ── lieux ── */
      for (const z of ZONES) {
        const zz = MW.zone(z.id);
        if (z.type === 'garage') {
          if (D.garageOne) D.garageOne(zz, { wall: 'plaster', tint: 0xdcd0b8, parapet: 0x6a3a2a, floor: 'floorconc', ftint: 0xa0a29c, dado: ['conc',
              0x6a4a3a], upper: ['plaster', 0xe8dcc4], stripe: 0xb03a2a,
            ceil: 0xd4d4cc, lift: 0x8a3a2a, chest: 0xffffff, glassFront: false, win: { ww: 1.6, wh: 0.9, sp: 3.6 }, clutter: 1,
            sign: { bg: '#b03a2a', fg: '#ffffff', t1: 'GARAGE DE VALCOMBE', t2: 'Mécanique · Agricole · Auto', w: 9.5, h: 1.8 } });
        } else if (z.type === 'station') A.station(U, zz);
        else A.shell(U, zz, { shop: false, floors: z.type === 'logement' ? 1 : 1, H: z.H, wall: 'stone', roof: 'gable', tint: 0xffffff });
        yield;
      }
      /* épaves devant la casse */
      for (let i = 0; i < 6; i++) { const x = -1345 + (i % 3) * 3.4, z = 506 + Math.floor(i / 3) * 6; pl.box(1.7, 1.2, 4, x, 0.7, z, [0x8a5a3a,
          0x6a6a70, 0x7a4a4a][i % 3]); U.col(x, z, 1.9, 4.2); }
      yield;
    },
  });
})();
