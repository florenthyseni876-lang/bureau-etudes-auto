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
      for (const e of ROADS) { RN.surface(e, 0, e.len, U.walls); A.lamps(e, 38); }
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
      /* ── parc à conteneurs : blocs de 4 × 6 emplacements, piles de 1 à 4, allées de 6 à 9 m, portiques sur pneus (RTG) ──
         Chaque bloc a son collider exact ; le parc est clos d'un grillage (colliders minces) avec une entrée sur le Quai Principal. */
      const COL = [0xb83a2a, 0x2a5a9a, 0x3a8a4a, 0xd89a20, 0x7a7a82, 0x8a3a7a, 0xe0e0d8, 0x1a6a6a, 0xc86a2a];
      const grillage = D.B('core', 'fence');
      const cloture = (x0, z0, x1, z1) => {
        const L = Math.hypot(x1 - x0, z1 - z0), ang = Math.atan2(x1 - x0, z1 - z0) + PI / 2;
        grillage.quad(L, 2.2, (x0 + x1) / 2, 1.1, (z0 + z1) / 2, ang, null, [0, 0, L / 1.2, 2.2 / 1.2], 0, true);
        for (let t = 0; t <= L; t += 3) pl.cyl(0.05, 0.05, 2.3, 6, x0 + (x1 - x0) * t / L, 1.15, z0 + (z1 - z0) * t / L, 0x6a7076);
        U.colBox(Math.min(x0, x1) - 0.12, Math.min(z0, z1) - 0.12, Math.max(x0, x1) + 0.12, Math.max(z0, z1) + 0.12);
      };
      for (const [x0, z0, x1, z1, gate] of [[1795, 252, 1990, 410, 413], [1795, 458, 1995, 620, 455]]) {
        const ny = 6, nb = Math.floor((z1 - z0 - 20) / (ny * 2.5 + 9) + 0.2);
        for (let bx = 0; bx < 3; bx++) for (let bz = 0; bz < nb; bz++) {
          const cx0 = x0 + 6 + bx * 61, cz0 = z0 + 10 + bz * (ny * 2.5 + 9);
          for (let i = 0; i < 4; i++) for (let j = 0; j < ny; j++) {
            const hh = 1 + Math.floor(rnd() * 4), x = cx0 + 6.1 + i * 12.25, z = cz0 + 1.25 + j * 2.5;
            for (let k = 0; k < hh; k++) {
              const c = COL[Math.floor(rnd() * COL.length)];
              pl.box(12.1, 2.55, 2.42, x, 1.3 + k * 2.6, z, c);
              pl.box(0.06, 2.3, 2.2, x + 6.06, 1.3 + k * 2.6, z, 0x30343a);   /* portes */
            }
          }
          U.colBox(cx0, cz0, cx0 + 49.1, cz0 + ny * 2.5);
          /* portique sur pneus au-dessus d'un bloc sur trois */
          if ((bx + bz) % 3 === 0) {
            const gx = cx0 + 8 + rnd() * 33;
            for (const gz of [cz0 - 1.6, cz0 + ny * 2.5 + 1.6]) {
              for (const dx of [-3, 3]) {
                pl.box(0.8, 17, 0.8, gx + dx, 8.9, gz, 0xd8c020); pl.box(1.1, 1.1, 1.6, gx + dx, 0.55, gz, 0x1a1a1c);
                U.col(gx + dx, gz, 1.2, 1.7);
              }
              pl.box(7.6, 1.2, 1.0, gx, 17.6, gz, 0xd8c020);
            }
            pl.box(1.2, 1.2, ny * 2.5 + 4.2, gx - 3, 17.7, cz0 + ny * 1.25, 0xd8c020);   /* 10 cm plus haut : pas de face confondue */
            pl.box(1.2, 1.2, ny * 2.5 + 4.2, gx + 3, 17.7, cz0 + ny * 1.25, 0xd8c020);
            pl.box(3, 2.2, 3, gx, 16, cz0 + ny * 1.25, 0x3a3f46);
          }
        }
        /* grillage du parc, entrée de 16 m sur le Quai Principal */
        const zr = gate > z0 ? z1 + 3 : z0 - 3, zf = gate > z0 ? z0 - 3 : z1 + 3;
        cloture(x0 - 3, zr, 1880, zr); cloture(1896, zr, x1 + 3, zr);
        cloture(x0 - 3, zf, x1 + 3, zf);
        cloture(x0 - 3, Math.min(zr, zf), x0 - 3, Math.max(zr, zf)); cloture(x1 + 3, Math.min(zr, zf), x1 + 3, Math.max(zr, zf));
        /* mâts d'éclairage */
        for (let x = x0 + 20; x < x1; x += 65) for (const z of [z0 + 4, z1 - 4]) {
          pl.cyl(0.25, 0.4, 24, 8, x, 12, z, 0x8a9098); D.B('core', 'lamph').box(2.4, 0.4, 2.4, x, 24.2, z, 0xffffff); U.col(x, z, 0.8, 0.8);
        }
      }
      cn.box(200, 0.12, 160, 1895, 0.04, 335, 0x9a9a96); cn.box(200, 0.12, 160, 1895, 0.04, 539, 0x9a9a96);   /* dallage du parc */
      yield 'flush';
      /* ── quai, mer, portiques de quai, navires ── */
      D.B('core', 'conc').box(24, 1.0, 720, 2038, 0.4, 440, 0xb4b2aa);   /* quai : face haute à 0,9 m */
      D.B('core', 'plain').box(240, 0.2, 720, 2170, -0.115, 440, 0x2f6fa8);   /* mer : face haute à −0,015 m */
      /* bord du quai : chasse-roue en béton et bollards d'amarrage (le collider suit ce qu'on voit, il ne déborde plus sur la mer) */
      D.B('core', 'conc').box(0.9, 0.45, 720, 2049.4, 1.12, 440, 0xd8d4c8);
      for (let z = 95; z < 800; z += 18) pl.cyl(0.28, 0.34, 0.6, 10, 2048.6, 1.2, z, 0x2a2e33);
      U.colBox(2048.9, 80, 2050.1, 800);
      /* rails des portiques de quai */
      for (const x of [2029, 2045]) pl.box(0.25, 0.08, 716, x, 0.94, 440, 0x5a5e64);
      /* enrochements aux deux bouts de la darse (la mer ne s'atteint pas par la pelouse) */
      for (const zb of [80, 800]) {
        for (let x = 2052; x < 2270; x += 2.6) pl.sph(1.5 + rnd() * 0.6, 0.9 + rnd() * 0.5, 1.4 + rnd() * 0.5, 0, x, 0.3, zb + (rnd() - 0.5) * 1.2,
          [0x8a8680, 0x6e6a64, 0x9a958c][Math.floor(rnd() * 3)], rnd() * 3);
        U.colBox(2050, zb - 1.2, 2272, zb + 1.2);
      }
      /* portiques de quai (STS) : quatre pieds, entretoises, salle des machines, flèche au-dessus de l'eau */
      for (const z of [190, 330, 575]) {
        for (const dz of [-7, 7]) {
          for (const x of [2029, 2045]) {
            pl.box(1.3, 30, 1.3, x, 15.9, z + dz, 0xd8801c); pl.box(1.6, 1.4, 3, x, 1.6, z + dz, 0x3a3f46);
            U.col(x, z + dz, 1.6, 3);
          }
          pl.box(17.3, 1.0, 1.0, 2037, 12, z + dz, 0xd8801c);
          pl.box(0.6, 22.6, 0.6, 2037, 21, z + dz, 0xd8801c, 0, 0, Math.atan2(16, 18));
        }
        for (const x of [2029, 2045]) pl.box(1.0, 1.0, 15, x, 30.5, z, 0xd8801c);
        pl.box(20, 4, 9, 2037, 33, z, 0xe8e4da);                  /* salle des machines */
        pl.box(96, 1.8, 3.2, 2083, 34.5, z, 0xd8801c);            /* flèche */
        pl.box(2.4, 2.6, 2.8, 2072, 32.4, z, 0x30363c);            /* chariot */
        pl.box(0.12, 12, 0.12, 2072, 25.5, z, 0x2a2a2a);           /* câbles et spreader */
        pl.box(2.6, 0.5, 12.2, 2072, 19.2, z, 0xd8c020);
        pl.box(0.3, 14, 0.3, 2040, 41, z, 0xd8801c);              /* haubans */
        pl.box(0.12, 40, 0.12, 2061, 37, z, 0x9a9a92, 0, 0, -1.2);
      }
      /* cargo porte-conteneurs : coque, étrave effilée, château à l'arrière, conteneurs en rangées sur le pont */
      {
        const z0 = 390, z1 = 510, x = 2100;
        pl.box(20, 9, 104, x, 3.5, (z0 + z1) / 2 + 8, 0x2a3a5a);
        pl.box(20, 1.2, 104, x, -0.3, (z0 + z1) / 2 + 8, 0x8a2a2a);   /* ligne de flottaison */
        for (let k = 0; k < 5; k++) pl.box(20 - k * 3.8, 9, 3.4, x, 3.5, z0 + 6 - k * 3.2, 0x2a3a5a);   /* étrave */
        pl.box(16, 9, 11, x, 12.5, z1 - 8, 0xf0f0ea); pl.box(18, 1.2, 6, x, 17.6, z1 - 10, 0xe8e8e2);
        for (let k = 0; k < 4; k++) pl.box(16.2, 0.9, 0.1, x, 9.6 + k * 2.1, z1 - 13.56, 0x3a5a78);
        pl.cyl(1.4, 1.6, 8, 10, x, 21, z1 - 6, 0xc02a2a);
        for (let r = 0; r < 9; r++) for (let c = -2; c <= 2; c++) {
          const n = 1 + Math.floor(rnd() * 4);
          for (let k = 0; k < n; k++) pl.box(2.4, 2.5, 12, x + c * 3.2, 9.3 + k * 2.55, z0 + 18 + r * 9.4, COL[Math.floor(rnd() * COL.length)]);
        }
        U.colBox(2089, z0 - 6, 2111, z1);
        /* remorqueur au large */
        pl.box(6, 2.4, 14, 2150, 0.9, 640, 0x1a1a1c); pl.box(6.2, 0.6, 14.2, 2150, 2.3, 640, 0xc02a2a);
        pl.box(4, 3, 5, 2150, 3.8, 642, 0xf0f0ea); pl.cyl(0.6, 0.6, 3, 8, 2150, 6, 644, 0x1a1a1c);
      }
      yield;
      /* ── camions et remorques garés devant les entrepôts ── */
      for (const [x, z] of [[1735, 150], [1735, 215], [1735, 290], [1735, 560], [1735, 645]]) {
        const Lc = D.L(pl, x, z, PI / 2, 0), c = COL[Math.floor(rnd() * COL.length)];
        Lc.box(2.5, 2.9, 2.3, 0, 1.8, 5.6, [0xf0f0ea, 0x2a5a9a, 0xc02a2a][Math.floor(rnd() * 3)]);
        Lc.box(2.4, 0.9, 2.2, 0, 2.1, 6.75, 0x2a3440);
        Lc.box(2.5, 2.7, 12, 0, 2.5, -1.8, c);
        for (const lz of [6, 3.6, -5.5, -6.8]) for (const sx of [-1, 1]) Lc.rcyl(0.5, 0.5, 0.35, 10, sx * 1.1, 0.5, lz, 0x1a1a1c, 0, PI / 2);
        U.col(x - 0.45, z, 14.8, 2.7);
      }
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
