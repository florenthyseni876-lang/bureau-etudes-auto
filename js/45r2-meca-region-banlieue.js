'use strict';
/* ───────────── Mode « Mécanicien » — RÉGION LES PINS (banlieue pavillonnaire et centre commercial, au sud) ─────────────
   Entrée par l'échangeur Les Pins (A1, z = 1050) puis l'Avenue des Pins. Quadrillage de rues (50 km/h) bordées de pavillons avec haies
   et arbres, centre commercial avec grand parking, concession, garage, station-service. La RN4 (ancienne nationale, gratuite) arrive aussi à l'échangeur.
   Lieux : Garage des Pins (à vendre), Pièces Auto Discount (magasin de pièces), Station des Pins,
   Pavillon des Pins et Maison du lotissement (à vendre).
   Les concessions Auto Plus (Volkswagen Audi) et Prestige des Pins (BMW Mercedes) sont déclarées et construites par js/45k ; les pavillons
   évitent tous les lieux de la région (MW.zones). Données : aucune sauvegarde. */
(() => {
  const D = MWD, RT = MWRT, RN = MWRN, A = MWRA, net = A.net;
  const BOX = [-350, 1090, 350, 1790];
  const XS = [-170, 0, 170], ZS = [1260, 1440, 1620];

  const ZONES = [
    { id: 'garage8', nom: 'Garage des Pins', court: 'Garage des Pins', type: 'garage', x: -250, z: 1475, w: 26, d: 20, side: 'N', H: 5.6,
        wall: 0xc9c0b0, roof: 0x6a4a2a,
      sign: 0x2f8a4a, fg: '#fff', interior: true, np: 2, floor: 0x70746e, immo: 1 },
    { id: 'pieces3', nom: 'Pièces Auto Discount', court: 'Pièces Discount', type: 'magasin', x: 30, z: 1300, w: 22, d: 14, side: 'S', H: 5.5,
        wall: 0xe3d9b0, roof: 0x8a3030,
      sign: 0xf0c020, fg: '#1a1a1a' },
    { id: 'station_pins', nom: 'Station des Pins', court: 'Station des Pins', type: 'station', x: -40, z: 1292, w: 16, d: 10, side: 'N', H: 4.2,
        wall: 0xe6e6e0, roof: 0x3a3f46,
      sign: 0x1a6a9a, fg: '#fff' },
    { id: 'cc_pins', nom: 'Centre commercial des Pins', court: 'Centre commercial', type: 'magasin', x: 105, z: 1295, w: 80, d: 34, side: 'S', H: 8,
        wall: 0xdcd6c8, roof: 0x4a4f5a,
      sign: 0xc02a2a, fg: '#fff' },
    { id: 'loge5', nom: 'Pavillon des Pins', court: 'Pavillon des Pins', type: 'logement', x: -40, z: 1475, w: 14, d: 11, side: 'N', H: 6,
        wall: 0xf0e6d0, roof: 0x9a5a3a,
      sign: 0x2f7a5a, fg: '#fff', immo: 1 },
    { id: 'loge6', nom: 'Maison du lotissement', court: 'Maison lotissement', type: 'logement', x: 60, z: 1478, w: 14, d: 11, side: 'N', H: 6.5,
        wall: 0xe9d8b8, roof: 0x8a4a3a,
      sign: 0x3a5a7a, fg: '#fff', immo: 1 },
  ];
  MWRA.immo.push({ id: 'garage8', kind: 'garage', nom: 'Garage des Pins', prix: 44000, charges: 420, taux: 74, ponts: 2, decote: 0.2, credit: 240,
      req: { rep: 20 },
    clients: 'Clientèle de banlieue : citadines, familiales et monospaces.', signU: -4.3, signY: 2.2, signW: 2.8,
        desc: 'Un garage de lotissement à deux ponts, sur la grande avenue des Pins.' });
  MWRA.immo.push({ id: 'loge5', kind: 'logement', nom: 'Pavillon des Pins', like: 'loge3', prix: 118000, charges: 160, loyer: 190, decote: 0.15,
      credit: 300, req: { rep: 20 },
    reveil: 405, stock: 20, parking: 2, prestige: 1, repos: 20, signU: -4.6, signY: 1.9, signW: 2.6,
        desc: 'Un pavillon de lotissement avec jardin, atelier et garage double.' });
  MWRA.immo.push({ id: 'loge6', kind: 'logement', nom: 'Maison du lotissement', like: 'loge3', prix: 96000, charges: 130, loyer: 170, decote: 0.15,
      credit: 300, req: { rep: 15 },
    reveil: 405, stock: 20, parking: 2, prestige: 1, repos: 20, signU: -4.6, signY: 1.9, signW: 2.6,
        desc: 'Une maison simple dans un lotissement calme, avec un grand garage.' });
  for (const z of ZONES) MW.addZone(Object.assign({ region: 'banlieue' }, z));

  /* ═══ Routes : grille 3 × 3 autour de l'Avenue des Pins ═══ */
  const nd = (id, x, z, k) => net.node(id, x, z, { kind: k || 'plain' });
  const nid = (i, j) => 'bl_' + i + '_' + j;
  XS.forEach((x, i) => ZS.forEach((z, j) => nd(nid(i, j), x, z)));
  nd('bl_wW0', -330, 1260, 'end'); nd('bl_eE0', 330, 1260, 'end'); nd('bl_wW1', -330, 1440, 'end'); nd('bl_eE1', 330, 1440, 'end');
  nd('bl_wW2', -330, 1620, 'end'); nd('bl_eE2', 330, 1620, 'end'); nd('bl_s', 0, 1780, 'end');
  const R = [];
  const E = (id, a, b, name) => R.push(net.edge(id, a, b, { cls: 'rue', name }));
  E('BL_Av0', 'hB_S', nid(1, 0), 'Avenue des Pins');
  E('BL_Av1', nid(1, 0), nid(1, 1), 'Avenue des Pins'); E('BL_Av2', nid(1, 1), nid(1, 2), 'Avenue des Pins'); E('BL_Av3', nid(1, 2), 'bl_s', 'Avenue des Pins');
  const NOMS = ['Rue des Tilleuls', 'Boulevard du Centre commercial', 'Rue des Lilas'];
  ZS.forEach((z, j) => {
    E('BL_R' + j + 'a', 'bl_wW' + j, nid(0, j), NOMS[j]); E('BL_R' + j + 'b', nid(0, j), nid(1, j), NOMS[j]);
    E('BL_R' + j + 'c', nid(1, j), nid(2, j), NOMS[j]); E('BL_R' + j + 'd', nid(2, j), 'bl_eE' + j, NOMS[j]);
  });
  [0, 2].forEach(i => { E('BL_N' + i + 'a', nid(i, 0), nid(i, 1), i ? 'Rue des Acacias' : 'Rue des Érables'); E('BL_N' + i + 'b', nid(i, 1), nid(i,
      2), i ? 'Rue des Acacias' : 'Rue des Érables'); });

  /* lieux de la région, y compris ceux d'autres modules (concessions de js/45k) : lus au moment de la construction */
  const inCell = (x, z) => MW.zones.some(q => q.region === 'banlieue' && Math.abs(x - q.x) < q.w / 2 + 12 && Math.abs(z - q.z) < q.d / 2 + 14);

  MWR.addRegion({
    id: 'banlieue', nom: 'Les Pins', court: 'Les Pins', box: BOX, col: '#8ab06a', fogK: 1.05, limit: 50, spawn: { x: 0, z: 1130, ry: Math.PI },
    mapPolys: [{ col: '#9cc07a', pts: [[-350, 1090], [350, 1090], [350, 1790], [-350, 1790]] }, { col: '#b8b8b2', pts: [[10, 1330], [160, 1330],
        [160, 1432], [10, 1432]] }],
    build: function* (U) {
      const rnd = D.rng(7002), cn = D.B('core', 'conc'), pl = D.B('core', 'plain');
      for (const e of R) { RN.surface(e, 0, e.len, U.walls); A.lamps(e, 40); }
      for (const n of net.nodes.values()) if (n.id.startsWith('bl_') && n.edges.length >= 3) RN.nodePatch(n);
      yield;
      /* parking du centre commercial : dalle de béton à la surface 0,03 m, places peintes */
      const PK = [18, 1338, 158, 1428];
      D.B('core', 'asphB').box(PK[2] - PK[0], 0.04, PK[3] - PK[1], (PK[0] + PK[2]) / 2, 0.03, (PK[1] + PK[3]) / 2, 0x9a9a98);
      for (let x = PK[0] + 6; x < PK[2] - 4; x += 3) D.B('core', 'mark').box(0.12, 0.01, 4.8, x, 0.07, PK[1] + 3, 0xeeede4);
      for (let x = PK[0] + 6; x < PK[2] - 4; x += 3) D.B('core', 'mark').box(0.12, 0.01, 4.8, x, 0.07, PK[3] - 3, 0xeeede4);
      for (let k = 0; k < 14; k++) {
        const x = PK[0] + 10 + rnd() * (PK[2] - PK[0] - 20), z = rnd() < 0.5 ? PK[1] + 3 : PK[3] - 3;
        pl.box(1.7, 1.3, 4, x, 0.75, z, [0xb03030, 0x2a4a8a, 0xe0e0e0, 0x202428, 0x3a7a4a][k % 5]);
        U.col(x, z, 1.9, 4.2);
      }
      yield;
      /* pavillons le long des rues : deux files par rue, recul de 15 m */
      const placed = [];
      const free = (x, z, hw, hd) => {
        if (inCell(x, z) || Math.hypot(x, z - 1050) < 60) return false;
        if (x > PK[0] - 8 && x < PK[2] + 8 && z > 1270 && z < 1440) return false;
        for (const p of placed) if (Math.abs(x - p[0]) < hw + p[2] + 2 && Math.abs(z - p[1]) < hd + p[3] + 2) return false;
        const q = RN.nearest(x, z, 13);
        return !q;
      };
      const house = (x, z, front) => {
        const w = 9 + rnd() * 3, d = 8 + rnd() * 2;
        if (!free(x, z, w / 2, d / 2)) return;
        const o = D.H.randomBuilding({ x, z, w, d, front, floors: 1 + (rnd() < 0.4 ? 1 : 0) });
        Object.assign(o, { x, z, w, d, front, roof: 'gable', shop: false, floors: o.floors, H: o.floors * 3 + 0.8, balcony: false, tint: [0xf0e2c4,
            0xe8cfa8, 0xf2d8d0, 0xd8e4ec, 0xdde8d0][Math.floor(rnd() * 5)] });
        D.H.building(o);
        U.col(x, z, w, d);
        placed.push([x, z, w / 2, d / 2]);
        const f = { N: [0, -1], S: [0, 1], E: [1, 0], W: [-1, 0] }[front];
        if (rnd() < 0.7) D.H.hedge(x - f[1] * 3.5 + f[0] * (w / 2 + 2), z + f[0] * 3.5 + f[1] * (d / 2 + 2), 5, f[0] ? Math.PI / 2 : 0);
        if (rnd() < 0.8) { const tx = x + (rnd() - 0.5) * 6 - f[0] * 8, tz = z + (rnd() - 0.5) * 6 - f[1] * 8; if (!RN.nearest(tx, tz,
            8)) { RT.tree(tx, tz, 0.8 + rnd() * 0.5); U.col(tx, tz, 0.6, 0.6); } }
      };
      let n = 0;
      for (const e of R) {
        const hz = Math.abs(e.b.z - e.a.z) < 1;       /* rue est-ouest */
        for (let s = e.trimA + 9; s < e.len - e.trimB - 9; s += 17.5) {
          for (const sd of [-1, 1]) {
            const q = e.P.pos(s, sd * 17), front = hz ? (sd > 0 ? 'N' : 'S') : (sd > 0 ? 'W' : 'E');
            house(q[0], q[1], front);
            if (++n % 10 === 0) { /* on rend la main toutes les dix maisons : tranches courtes */ }
          }
          if (Math.floor(s / 17.5) % 4 === 0) yield 'flush';
        }
      }
      yield;
      /* ── lieux ── */
      for (const z of ZONES) {
        const zz = MW.zone(z.id);
        if (z.type === 'garage') {
          if (D.garageOne) D.garageOne(zz, { wall: 'plaster', tint: 0xdcd8c8, parapet: 0x3a5a40, floor: 'floorconc', ftint: 0xa0a29c, dado: ['conc',
              0x3f6a4a], upper: ['plaster', 0xe4e4d8], stripe: 0x2f8a4a,
            ceil: 0xd4d4cc, lift: 0x3a6a4a, chest: 0xffffff, glassFront: false, win: { ww: 1.6, wh: 0.9, sp: 3.6 }, clutter: 1,
            sign: { bg: '#2f8a4a', fg: '#ffffff', t1: 'GARAGE DES PINS', t2: 'Entretien · Pneus · Vidange', w: 9, h: 1.7 } });
        } else if (z.type === 'station') A.station(U, zz);
        else A.shell(U, zz, { shop: z.type === 'magasin' && z.id !== 'cc_pins', floors: z.type === 'logement' ? 2 : 1, H: z.H });
        yield;
      }
      /* centre commercial : enseigne géante sur mât et chariots */
      pl.cyl(0.4, 0.5, 18, 8, 150, 9, 1456, 0x7a7f86);
      D.plaque(7, 3.2, 150, 17, 1454.6, 0, A.signDraw('LES PINS', 'Centre commercial', '#c02a2a'), 512);
      D.plaque(7, 3.2, 150, 17, 1457.4, Math.PI, A.signDraw('LES PINS', 'Centre commercial', '#c02a2a'), 512);
      U.col(150, 1456, 1, 1);
      yield;
    },
  });
})();
