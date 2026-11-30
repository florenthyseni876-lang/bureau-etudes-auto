'use strict';
/* ───────────── Mode « Mécanicien » — RÉGION PORT-NEUF (zone industrielle et portuaire, à l'est) ─────────────
   Entrée par l'échangeur Port-Neuf (A2, x = 1500) puis le Quai Principal. Entrepôts, parc à conteneurs, cuves, usine et cheminée, quai avec
   portiques et cargo, mer à l'est. Lieux : Garage Poids Lourds du Port (garage à vendre), Pièces Utilitaires du Port (magasin de pièces),
   Station du Port, Logement de docker (à vendre). Rues : Quai Principal, Avenue des Docks, Quai Est, Rue du Fret (50 km/h).
   Les colliders sont ajoutés à MW.walls seulement quand le joueur est proche (voir js/45r). Données : aucune sauvegarde. */
(() => {
  const D = MWD, RT = MWRT, RN = MWRN, A = MWRA, net = A.net, PI = Math.PI;
  const BOX = [1540, 80, 2240, 800];

  /* ═══ Lieux ═══ */
  const ZONES = [
    { id: 'garage9', nom: 'Garage Poids Lourds du Port', court: 'Garage du Port', type: 'garage', x: 1650, z: 470, w: 30, d: 22, side: 'N', H: 6,
        wall: 0xb8b8b0, roof: 0x4a5a6a,
      sign: 0x1a6a9a, fg: '#fff', interior: true, np: 2, floor: 0x70746e, immo: 1 },
    { id: 'pieces2', nom: 'Pièces Utilitaires du Port', court: 'Pièces Port', type: 'magasin', x: 1650, z: 395, w: 22, d: 16, side: 'S', H: 6,
        wall: 0xe3d9b0, roof: 0x8a3030,
      sign: 0xd88a20, fg: '#fff' },
    { id: 'station_port', nom: 'Station du Port', court: 'Station du Port', type: 'station', x: 1880, z: 395, w: 16, d: 10, side: 'S', H: 4.2,
        wall: 0xe6e6e0, roof: 0x3a3f46,
      sign: 0xc01818, fg: '#fff' },
    { id: 'loge7', nom: 'Logement de docker', court: 'Logement docker', type: 'logement', x: 1725, z: 520, w: 12, d: 10, side: 'E', H: 6,
        wall: 0xc9b8a0, roof: 0x7a4a3a,
      sign: 0x3a5a7a, fg: '#fff', immo: 1 },
  ];
  MWRA.immo.push({ id: 'garage9', kind: 'garage', nom: 'Garage Poids Lourds du Port', prix: 52000, charges: 480, taux: 82, ponts: 2, decote: 0.2,
      credit: 240, req: { rep: 22 },
    clients: 'Clientèle professionnelle : utilitaires, camionnettes et berlines de service.', signU: -4.3, signY: 2.2, signW: 2.8,
        desc: 'Un garage de dockers à deux ponts, près des quais : beaucoup d’utilitaires et de clients pressés.' });
  MWRA.immo.push({ id: 'loge7', kind: 'logement', nom: 'Logement de docker', like: 'loge1', prix: 44000, charges: 60, loyer: 110, decote: 0.15,
      credit: 300, req: { rep: 5 },
    reveil: 405, stock: 20, parking: 2, prestige: 1, repos: 20, signU: -4.6, signY: 1.9, signW: 2.6,
        desc: 'Un petit logement d’ouvrier près des quais : bruyant, bon marché, à deux pas du travail.' });
  for (const z of ZONES) MW.addZone(Object.assign({ region: 'port' }, z));

  /* ═══ Routes ═══ */
  const nd = (id, x, z, k) => net.node(id, x, z, { kind: k || 'plain' });
  nd('pt_q1', 1760, 430); nd('pt_q2', 2010, 430); nd('pt_d0', 1760, 120, 'end'); nd('pt_d3', 1760, 640); nd('pt_d4', 1760, 770, 'end');
  nd('pt_k0', 2010, 140, 'end'); nd('pt_k3', 2010, 640); nd('pt_k4', 2010, 770, 'end');
  const E = (id, a, b, name) => net.edge(id, a, b, { cls: 'rue', name });
  const eQ1 = E('PT_Q1', 'hP_E', 'pt_q1', 'Quai Principal'), eQ2 = E('PT_Q2', 'pt_q1', 'pt_q2', 'Quai Principal');
  const eD1 = E('PT_D1', 'pt_d0', 'pt_q1', 'Avenue des Docks'), eD2 = E('PT_D2', 'pt_q1', 'pt_d3', 'Avenue des Docks'), eD3 = E('PT_D3', 'pt_d3',
      'pt_d4', 'Avenue des Docks');
  const eK1 = E('PT_K1', 'pt_k0', 'pt_q2', 'Quai Est'), eK2 = E('PT_K2', 'pt_q2', 'pt_k3', 'Quai Est'), eK3 = E('PT_K3', 'pt_k3', 'pt_k4', 'Quai Est');
  const eF = E('PT_F', 'pt_d3', 'pt_k3', 'Rue du Fret');
  const ROADS = [eQ1, eQ2, eD1, eD2, eD3, eK1, eK2, eK3, eF];

  MWR.addRegion({
    id: 'port', nom: 'Port-Neuf', court: 'Port-Neuf', box: BOX, col: '#8a8f98', fogK: 1.0, limit: 50, spawn: { x: 1600, z: 424, ry: Math.PI / 2 },
    mapPolys: [{ col: '#9aa0a8', pts: [[1540, 80], [2050, 80], [2050, 800], [1540, 800]] }, { col: '#2f6fa8', pts: [[2050, 80], [2280, 80], [2280,
        800], [2050, 800]] }],
    build: function* (U) {
      const pl = D.B('core', 'plain'), cn = D.B('core', 'conc');
      const rnd = D.rng(7001);
      /* ── routes, carrefours, lampadaires ── */
      for (const e of ROADS) { RN.surface(e, 0, e.len); A.lamps(e, 38); }
      for (const n of ['pt_q1', 'pt_q2', 'pt_d3', 'pt_k3']) RN.nodePatch(net.nodes.get(n));
      yield;
      /* ── entrepôts ── */
      const WH = [[1600, 150, 60, 40, 10, 0xc9c4b8], [1600, 215, 60, 40, 10, 0xb8c4cc], [1685, 150, 50, 40, 9, 0xd2c2a8], [1685, 215, 50, 40, 9, 0xc4cab8],
        [1625, 295, 70, 45, 11, 0xbcc2c8], [1705, 300, 40, 45, 9, 0xd0c8b8], [1600, 560, 60, 45, 10, 0xc4c0b6], [1600, 640, 60, 45, 10, 0xb6c0c8],
            [1685, 725, 50, 40, 9, 0xc8c0b0],
        [1950, 150, 60, 50, 12, 0xa8b0b8]];
      for (const [x, z, w, d, h, c] of WH) A.bloc(U, x, z, w, d, h, c, x < 1760 ? 'E' : 'W');
      pl.cyl(2.5, 3, 45, 10, 1915, 22.5, 125, 0xa8483a);   /* cheminée de l'usine */
      pl.cyl(1.2, 1.2, 14, 8, 1915, 50, 125, 0xc8c8c0);
      U.col(1915, 125, 6, 6);
      yield;
      /* ── cuves et silos ── */
      for (const [x, z] of [[1830, 175], [1872, 175], [1914, 205], [1830, 700], [1872, 700], [1914, 700], [1956, 700], [1830, 740], [1872, 740]]) {
        pl.cyl(9, 9, 14, 20, x, 7, z, 0xdad8d0);
        cn.cyl(9.2, 9.2, 0.6, 20, x, 14.3, z, 0x8a8f96);
        U.col(x, z, 18, 18);
      }
      yield 'flush';
      /* ── parc à conteneurs : piles de 1 à 3 niveaux, allées de 4 m ── */
      const COL = [0xb83a2a, 0x2a5a9a, 0x3a8a4a, 0xd89a20, 0x7a7a82, 0x8a3a7a, 0xe0e0d8];
      for (const [x0, z0, x1, z1] of [[1795, 252, 1990, 410], [1795, 458, 1995, 620]]) {
        for (let x = x0 + 7; x < x1 - 7; x += 15) {
          const hh = 1 + Math.floor(rnd() * 3);
          for (let z = z0 + 3; z < z1 - 3; z += 3.3) {
            const n = 1 + Math.floor(rnd() * hh), c = COL[Math.floor(rnd() * COL.length)];
            for (let k = 0; k < n; k++) pl.box(12.2, 2.5, 2.45, x, 1.25 + k * 2.5, z, COL[(Math.floor(rnd() * 7)) % 7] || c);
          }
          U.colBox(x - 6.2, z0 + 1, x + 6.2, z1 - 1);
        }
      }
      cn.box(200, 0.12, 160, 1895, 0.04, 335, 0x9a9a96); cn.box(200, 0.12, 160, 1895, 0.04, 539, 0x9a9a96);   /* dallage du parc */
      yield;
      /* ── quai, mer, portiques, cargo ── */
      D.B('core', 'conc').box(24, 1.0, 720, 2038, 0.4, 440, 0xb4b2aa);   /* quai : face haute à 0,9 m */
      D.B('core', 'plain').box(240, 0.2, 720, 2170, -0.115, 440, 0x2f6fa8);   /* mer : face haute à −0,015 m */
      U.colBox(2048, 80, 2064, 800);
      for (const z of [190, 330, 575]) {
        for (const dz of [-6, 6]) for (const dx of [0, 14]) pl.box(1.4, 28, 1.4, 2032 + dx, 14, z + dz, 0xd8801c);
        pl.box(20, 1.6, 16, 2039, 28, z, 0xd8801c);
        pl.box(60, 1.6, 4, 2065, 28, z, 0xc8701c);   /* flèche au-dessus de l'eau */
        pl.box(5, 4, 5, 2050, 25, z, 0x30363c);
        U.col(2032, z, 3, 14);
      }
      pl.box(18, 9, 120, 2100, 3.5, 450, 0x2a3a5a); pl.box(14, 5, 110, 2100, 11, 450, 0xe0e0d8); pl.box(10, 8, 12, 2098, 16, 500, 0xf0f0ea);
      for (let i = 0; i < 12; i++) pl.box(2.4, 2.4, 6, 2100, 15, 410 + i * 8, COL[i % 7]);
      U.colBox(2090, 390, 2110, 510);
      yield;
      /* ── lieux ── */
      for (const z of ZONES) {
        const zz = MW.zone(z.id);
        if (z.type === 'garage') {
          if (D.garageOne) D.garageOne(zz, { wall: 'plaster', tint: 0xdfdfd8, parapet: 0x1a6a9a, floor: 'epoxy', ftint: 0xd0ccc0, dado: ['plaster',
              0xc8c8c0], upper: ['plaster', 0xf0efe8], stripe: 0x1a6a9a,
            ceil: 0xf0eee6, lift: 0x1a6a9a, chest: 0x9ab8d0, glassFront: false, win: { ww: 2.0, wh: 1.0, sp: 4.0 },
            sign: { bg: '#1a6a9a', fg: '#ffffff', t1: 'GARAGE DU PORT', t2: 'Poids lourds · Utilitaires', w: 10, h: 1.9 } });
        } else if (z.type === 'station') A.station(U, zz);
        else A.shell(U, zz, { shop: z.type === 'magasin', floors: z.type === 'logement' ? 2 : 1, H: z.H });
        yield;
      }
    },
  });
})();
