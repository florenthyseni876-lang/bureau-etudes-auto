'use strict';
/* ───────────── Mode « Mécanicien » — AUTOROUTE, NATIONALES, ÉCHANGEURS, AIRE DE REPOS, PÉAGE ─────────────
   Plan des routes (x est, z sud ; la ville occupe ±300 m autour de l'origine) :

        RN5 ─────────────► Échangeur Montagne (780, −950) ─► Route de la Corniche (région Corniche du Mistral)
                                  ▲ A4
     ville ── RN2 ──► Échangeur Est (780, 430) ──A2──► Échangeur Port (1500, 430) ─► Quai Principal (Port-Neuf)
       │  RN1             ▲
   Échangeur Valcombe ◄─A3─ Échangeur Centre (0, 430) ──A1──► Échangeur Les Pins (0, 1050) ─► Avenue des Pins (Les Pins)
       ▲ RN3 (nord)         └── RN4 (ancienne nationale, gratuite, parallèle à l'A1) ──►
   Le péage (facultatif) est sur l'A1 ; la RN4 est l'itinéraire gratuit. L'aire de repos avec station-service est sur l'A2.

   Les carrefours entre l'autoroute et le reste sont des GIRATOIRES (échangeurs de plain-pied) : l'autoroute est une suite de tronçons 2×2 voies
   (terre-plein, glissières, voies de 3,5 m, bande d'arrêt) entre échangeurs, sans croisement : la conduite reste plane (js/40).
   Vitesses : autoroute 130, nationale et départementale 80, ville et rues 50.

   ═══ API `MWRA` ═══
   MWRA.net                     le réseau principal (nœuds et tronçons) ; les régions y ajoutent leurs routes à partir des nœuds d'échangeur
   MWRA.hubNode(hub, côté)      identifiant du nœud d'une branche : hubNode('P', 'E') = 'hP_E' (hubs C, B, E, P, V, M ; côtés N, S, E, W, SW, NW)
   MWRA.hubs                    {C, B, E, P, V, M} : {id, nom, cx, cz, Ri, Ro, arms}
   MWRA.shell(U, z, o)          façade et volume d'un lieu (zone) : bâtiment simple avec enseigne, porte et collider
   MWRA.signDraw(titre, ligne2, fond) fonction de dessin d'un panneau (pour MWRT.sign)
   MWRA.station(U, z)           station-service (auvent, pompes, boutique) pour une zone de type 'station'
   MWRA.seal()                  termine le réseau (voies, raccords, navigation) : appelée au démarrage de la partie
   MWRA.tileExtras(e, s0, s1, U)   accroche (générateur) : équipements d'un morceau de route, définie par js/45rd
   MWRA.hubExtras(hub, U)       accroche : décor de l'îlot d'un échangeur, définie par js/45rd */
const MWRA = (() => {
  const D = MWD, PI = Math.PI, RT = MWRT, RN = MWRN, hyp = Math.hypot;
  const api = { hubs: {}, immo: [] };   /* immo : biens à vendre des régions, lus par js/52 (MWI) et js/52a (MWL) */
  const net = RN.create('A', 'route');
  api.net = net;
  const Ri = 26, Ro = 38;

  /* ═══════════ Échangeurs ═══════════ */
  const HUBS = {
    C: { nom: 'Échangeur Centre', cx: 0, cz: 430, arms: { N: -PI / 2, E: 0, S: PI / 2, SW: 3 * PI / 4, W: PI } },
    B: { nom: 'Échangeur Les Pins', cx: 0, cz: 1050, arms: { N: -PI / 2, NW: -3 * PI / 4, S: PI / 2 } },
    E: { nom: 'Échangeur Est', cx: 780, cz: 430, arms: { W: PI, E: 0, N: -PI / 2, NW: -3 * PI / 4 } },
    P: { nom: 'Échangeur Port-Neuf', cx: 1500, cz: 430, arms: { W: PI, E: 0 } },
    V: { nom: 'Échangeur Valcombe', cx: -1050, cz: 430, arms: { E: 0, W: PI, N: -PI / 2 } },
    M: { nom: 'Échangeur Montagne', cx: 780, cz: -950, arms: { S: PI / 2, N: -PI / 2, W: PI } },
  };
  api.hubNode = (h, s) => 'h' + h + '_' + s;
  const armPt = (h, s) => RN.armPoint(HUBS[h].cx, HUBS[h].cz, Ro, HUBS[h].arms[s]);
  for (const k in HUBS) {
    const H = HUBS[k];
    for (const s in H.arms) { const p = armPt(k, s); net.node(api.hubNode(k, s), p[0], p[1], { kind: 'arm' }); }
    api.hubs[k] = Object.assign({ id: k, Ri, Ro }, H);
  }
  const N = (id, x, z, o) => net.node(id, x, z, o);
  N('cityS', 0, 300, { kind: 'end' }); N('cityE', 300, 0, { kind: 'end' }); N('cityW', -300, 0, { kind: 'end' }); N('cityN', 0, -300, { kind: 'end' });

  /* ═══════════ Tronçons ═══════════ */
  const E = (id, a, b, o) => net.edge(id, a, b, o);
  const hn = api.hubNode;
  E('A1', hn('C', 'S'), hn('B', 'N'), { cls: 'autoroute', name: 'A1', via: [[0, 650], [50, 760], [50, 860], [0, 960]], fillet: 280 });
  E('A2a', hn('C', 'E'), hn('E', 'W'), { cls: 'autoroute', name: 'A2' });
  E('A2b', hn('E', 'E'), hn('P', 'W'), { cls: 'autoroute', name: 'A2' });
  E('A3', hn('C', 'W'), hn('V', 'E'), { cls: 'autoroute', name: 'A3', via: [[-400, 430], [-600, 500], [-800, 500], [-900, 430]], fillet: 250 });
  E('A4', hn('E', 'N'), hn('M', 'S'), { cls: 'autoroute', name: 'A4', via: [[780, 100], [850, -120], [850, -520], [780, -740]], fillet: 400 });
  /* surfA : les 40 premiers mètres (entrée de ville) sont dessinés par js/45rv, qui raccorde la chaussée de 14 m de la ville à la nationale */
  E('RN1', 'cityS', hn('C', 'N'), { cls: 'nationale', name: 'RN1', trimA: 0, surfA: 40 });
  E('RN2', 'cityE', hn('E', 'NW'), { cls: 'nationale', name: 'RN2', via: [[560, 0], [680, 120], [700, 300], [730, 380]], fillet: 120, trimA: 0, surfA: 40 });
  E('RN3', 'cityW', hn('V', 'N'), { cls: 'nationale', name: 'RN3', via: [[-900, 0], [-1050, 150]], fillet: 150, trimA: 0, surfA: 40 });
  E('RN4', hn('C', 'SW'), hn('B', 'NW'), { cls: 'nationale', name: 'RN4', via: [[-90, 520], [-150, 600], [-150, 880], [-90, 960]], fillet: 80 });
  /* la RN5 sort de la ville tout droit vers le nord (comme les autres nationales) avant de tourner vers l'échangeur Montagne */
  E('RN5', 'cityN', hn('M', 'W'), { cls: 'nationale', name: 'RN5', via: [[0, -360], [70, -420], [160, -455], [260, -480], [300, -620], [450, -700],
    [520, -860], [620, -950]], fillet: 60, rails: true, trimA: 0, surfA: 40 });

  net.edges.find(q => q.id === 'RN5').railGaps = { 1: [[0, 70]], '-1': [[0, 70]] };   /* pas de glissière à l'entrée de la ville */

  /* ═══════════ Panneaux ═══════════ */
  api.signDraw = (t1, t2, bg) => (x, w, h) => {
    x.fillStyle = bg || '#1d3f7a'; x.fillRect(0, 0, w, h);
    x.strokeStyle = '#fff'; x.lineWidth = Math.max(3, h * 0.03); x.strokeRect(h * 0.03, h * 0.03, w - h * 0.06, h - h * 0.06);
    x.fillStyle = '#fff'; x.textAlign = 'center'; x.textBaseline = 'middle';
    let f = h * 0.34; x.font = 'bold ' + f + 'px Arial,sans-serif';
    while (x.measureText(t1).width > w * 0.9 && f > 12) { f -= 2; x.font = 'bold ' + f + 'px Arial,sans-serif'; }
    x.fillText(t1, w / 2, t2 ? h * 0.36 : h * 0.5);
    if (t2) { x.font = (h * 0.24) + 'px Arial,sans-serif'; x.fillStyle = '#ffd24a'; x.fillText(t2, w / 2, h * 0.72); }
  };
  /* indications portées par les tronçons : [pour l'extrémité b, pour l'extrémité a] */
  const DIR = {
    A1: ['Les Pins', 'Centre · Est · Ouest'], A2a: ['Est · Port-Neuf', 'Centre · Ouest'], A2b: ['Port-Neuf', 'Est · Centre'], A3: ['Valcombe',
        'Centre · Les Pins'],
    A4: ['Corniche du Mistral', 'Est · Centre'],
  };
  const signsOf = (e, s, rev) => {
    const d = DIR[e.id]; if (!d) return;
    const txt = rev ? d[1] : d[0], ra = rev ? -1 : 1;
    const sd = rev ? -1 : 1;                       /* le sens inverse roule sur le côté gauche de l'axe */
    const q = e.P.pos(s, sd * 14.2), t = e.P.tan(s), ry = Math.atan2(-t[0] * ra, -t[1] * ra);   /* le panneau regarde les voitures qui arrivent */
    RT.sign(q[0], q[1], ry, 5.2, 2.0, api.signDraw(e.name + ' ▸ ' + txt, Math.round((rev ? s : e.len - s) / 100) / 10 + ' km', '#1d3f7a'), { y: 3.6,
        texW: 512 });
  };

  /* ═══════════ Unités de construction ═══════════ */
  /* sol du monde : un grand plan d'herbe sous tout (sa face haute est à −0,12 m : sous le sol de la ville) */
  MWR.addUnit({
    id: 'monde', box: [-1800, -1750, 2290, 1840], big: true, cityHidden: true,
    build: function* (U) {
      const W = MWR.WORLD;
      D.B('core', 'grass').box(W.x1 - W.x0 + 100, 0.2, W.z1 - W.z0 + 100, (W.x0 + W.x1) / 2, -0.22, (W.z0 + W.z1) / 2, 0xc8e0a8);
      yield;
    },
  });
  /* tronçons : un lot par morceau de 260 m ; les nationales et l'autoroute des régions ne portent que le nom du premier */
  const TILE = 260;
  for (const e of net.edges) {
    const n = Math.max(1, Math.ceil(e.len / TILE));
    for (let k = 0; k < n; k++) {
      const s0 = k * e.len / n, s1 = (k + 1) * e.len / n;
      const pts = e.P.sub(s0, s1).pts;
      let x0 = 1e9, z0 = 1e9, x1 = -1e9, z1 = -1e9;
      for (const p of pts) { x0 = Math.min(x0, p[0]); z0 = Math.min(z0, p[1]); x1 = Math.max(x1, p[0]); z1 = Math.max(z1, p[1]); }
      MWR.addUnit({
        id: 'route-' + e.id + '-' + k, box: [x0 - 20, z0 - 20, x1 + 20, z1 + 20], region: 'route',
        build: function* (U) {
          RN.surface(e, s0, s1, U.walls);
          yield;
          if (e.cls === 'autoroute') {
            /* portique et panneaux, 150 m avant chaque échangeur, dans les deux sens */
            if (e.len - 160 >= s0 && e.len - 160 < s1) signsOf(e, e.len - 160, false);
            if (160 >= s0 && 160 < s1) signsOf(e, 160, true);
          }
          /* équipements (candélabres, portiques, murs antibruit, ponts, lignes électriques) : js/45rd */
          if (api.tileExtras) yield* api.tileExtras(e, s0, s1, U);
          /* arbres le long de la route, hors chaussée */
          const rnd = D.rng((s0 * 31 + e.len) | 0);
          for (let s = s0 + 20; s < s1 - 10; s += 22 + rnd() * 26) {
            const side = rnd() < 0.5 ? -1 : 1, off = (e.c.half + 5 + rnd() * 14) * side, q = e.P.pos(s, off);
            if (Math.abs(q[0]) < 340 && Math.abs(q[1]) < 340) continue;   /* pas d'arbre sur les rues de la ville */
            if (MWRN.nearest(q[0], q[1], 8) && MWRN.nearest(q[0], q[1], 8).edge !== e) continue;
            RT.tree(q[0], q[1], 0.9 + rnd() * 0.7, rnd() < 0.35 ? 'c' : 'r');
            U.col(q[0], q[1], 0.6, 0.6);
          }
          yield;
        },
      });
    }
  }
  /* échangeurs : anneau, îlot, panneaux d'approche */
  for (const k in HUBS) {
    const H = api.hubs[k];
    MWR.addUnit({
      id: 'echangeur-' + k, box: [H.cx - 70, H.cz - 70, H.cx + 70, H.cz + 70], region: 'route',
      build: function* (U) {
        RN.hubSurface(H.hubObj);
        if (api.hubExtras) api.hubExtras(H.hubObj, U);   /* îlot décoré : js/45rd */
        for (const w of H.hubObj.walls) U.walls.push(w);
        yield;
      },
    });
  }

  /* ═══════════ Façades des lieux (zones des régions) ═══════════ */
  /* bâtiment simple : volume, fenêtres, porte, toit et enseigne lumineuse ; o = {tint, floors, H, shop, noSign, roof} */
  api.shell = (U, z, o) => {
    o = o || {};
    const d = z._d, front = z.side === 'N' ? 'S' : z.side === 'S' ? 'N' : z.side === 'E' ? 'W' : 'E';
    const b = D.H.randomBuilding({ x: z.x, z: z.z, w: d.w, d: d.d, front: z.side === 'N' ? 'S' : z.side === 'S' ? 'N' : z.side === 'E' ? 'W' : 'E' });
    const spec = Object.assign(b, { floors: o.floors || 1, H: o.H || d.H, wall: o.wall || 'plaster', tint: o.tint == null ? d.wall : o.tint,
        shop: !!o.shop, shopH: o.shopH || 3.9,
      roof: o.roof || 'flat', roofTint: d.roof, sign: o.sign == null ? 3 : o.sign, noSign: !!o.noSign, balcony: false, doorCol: d.sign });
    D.H.building(spec);
    U.col(z.x, z.z, d.w, d.d);
    /* enseigne : panneau lumineux au-dessus de la porte */
    const n = z.n, out = { x: -n.x, z: -n.z }, ry = Math.atan2(out.x, out.z), sw = Math.min(d.w - 1.5, 9), sh = sw / 4;
    D.plaque(sw, sh, z.door.x + out.x * 0.35, d.H - 1.0, z.door.z + out.z * 0.35, ry, api.signDraw(d.nom, '', '#' + d.sign.toString(16).padStart(6, '0')), 512);
  };
  /* station-service : auvent sur poteaux, quatre pompes, boutique */
  api.station = (U, z) => {
    const d = z._d, pl = D.B('core', 'plain'), cn = D.B('core', 'conc');
    api.shell(U, z, { shop: false, floors: 1, H: 4.2 });
    const n = z.n, ox = -n.x, oz = -n.z;       /* vers l'extérieur */
    const cx = z.x + ox * (d.d / 2 + 9) * Math.abs(oz) , cz = z.z + oz * (d.d / 2 + 9);
    const ccx = oz ? z.x : z.x + ox * (d.w / 2 + 9), ccz = oz ? cz : z.z;
    pl.box(oz ? 20 : 10, 0.5, oz ? 10 : 20, ccx, 5.6, ccz, d.sign);
    cn.box(oz ? 20.4 : 10.4, 0.2, oz ? 10.4 : 20.4, ccx, 5.2, ccz, 0xe6e6e0);
    for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
      const px = ccx + sx * (oz ? 8 : 3.5), pz = ccz + sz * (oz ? 3.5 : 8);
      pl.cyl(0.25, 0.25, 5.2, 8, px, 2.6, pz, 0xd8d8d2);
    }
    for (const k of [-1, 1]) {
      const px = ccx + (oz ? k * 4 : 0), pz = ccz + (oz ? 0 : k * 4);
      cn.box(0.9, 0.16, 0.9, px, 0.08 + 0.15, pz, 0xb8b8b2);
      pl.box(0.7, 1.5, 0.45, px, 0.9, pz, 0xd02a2a);
      U.col(px, pz, 1, 1);
    }
  };

  /* ═══════════ Éléments communs aux régions ═══════════ */
  /* lampadaires (têtes lumineuses la nuit) des deux côtés d'un tronçon, tous les `pas` mètres */
  api.lamps = (e, pas, off) => {
    const pl = D.B('core', 'plain'), lh = D.B('core', 'lamph');
    off = off || e.c.half + 1.2;
    for (let s = e.trimA + 12, k = 0; s < e.len - e.trimB - 8; s += pas, k++) {
      const sd = k % 2 ? 1 : -1, q = e.P.pos(s, sd * off), t = e.P.tan(s), ry = Math.atan2(t[0], t[1]);
      pl.cyl(0.1, 0.13, 7, 6, q[0], 3.5, q[1], 0x3b4349);
      lh.box(0.4, 0.1, 1.0, q[0] - sd * Math.cos(ry) * 0.5, 7.05, q[1] + sd * Math.sin(ry) * 0.5, 0xffffff, ry);
    }
  };
  /* bloc de bâtiment industriel : murs, toit-terrasse, portail roulant sur la face `front` ('N'|'S'|'E'|'W') ; collider ajouté */
  api.bloc = (U, x, z, w, d, h, col, front, o) => {
    o = o || {};
    D.B('core', o.mat || 'conc').box(w, h - 0.1, d, x, (h - 0.1) / 2, z, col);
    D.B('core', 'roofflat').box(w + 0.3, 0.3, d + 0.3, x, h + 0.05, z, 0xb0b0aa);
    const f = { N: [0, -1], S: [0, 1], W: [-1, 0], E: [1, 0] }[front || 'S'], ry = Math.atan2(f[0], f[1]);
    const px = x + f[0] * (f[0] ? w / 2 : 0) + 0, pz = z + f[1] * (f[1] ? d / 2 : 0);
    const nd = Math.max(1, Math.floor((f[0] ? d : w) / 14));
    for (let i = 0; i < nd; i++) {
      const u = ((i + 0.5) / nd - 0.5) * (f[0] ? d : w);
      const qx = px + (f[0] ? 0 : u) + f[0] * 0.05, qz = pz + (f[1] ? 0 : u) + f[1] * 0.05;
      D.B('core', 'plain').box(4.2, 4.2, 0.12, qx + f[0] * 0.06, 2.1, qz + f[1] * 0.06, o.door || 0x4a5a6a, ry);
    }
    U.col(x, z, w, d);
  };

  /* ═══════════ Aire de repos du Vallon (A2, entre l'échangeur Centre et l'échangeur Est) ═══════════ */
  const A2A = net.edges.find(q => q.id === 'A2a');
  A2A.railGaps = { 1: [[350, 565]], '-1': [[390, 520]] };
  const AIRE = [{ id: 'station_aire', nom: "Station de l'aire du Vallon", court: 'Station Aire A2', type: 'station', x: 490, z: 527, w: 18, d: 10,
      side: 'N', H: 4.2, wall: 0xe6e6e0,
    roof: 0x3a3f46, sign: 0x1a6a9a, fg: '#fff', region: 'route' }];
  for (const z of AIRE) MW.addZone(z);
  MWR.addUnit({
    id: 'aire-a2', box: [370, 380, 610, 545], region: 'route',
    build: function* (U) {
      const T = (pts, hw) => RT.path(pts);
      const taper = pts => RT.ribbon(RT.path(pts), [{ a: -3.2, b: 3.2, mat: 'asphB', col: 0xffffff, y: 0.05 }], { step: 5 });
      taper([[383, 441.2], [402, 450], [422, 462]]); taper([[558, 462], [578, 450], [597, 441.2]]);
      const lot = (x0, z0, x1, z1) => {
        D.B('core', 'asphB').box(x1 - x0, 0.04, z1 - z0, (x0 + x1) / 2, 0.03, (z0 + z1) / 2, 0x9a9a98);
        for (let x = x0 + 5; x < x1 - 3; x += 3.2) D.B('core', 'mark').box(0.12, 0.01, 5, x, 0.07, z0 + 3.2, 0xeeede4);
      };
      lot(420, 462, 560, 505);
      yield;
      /* côté nord (sens ouest) : petit parking et tables de pique-nique */
      const nt = pts => RT.ribbon(RT.path(pts), [{ a: -3.2, b: 3.2, mat: 'asphB', col: 0xffffff, y: 0.05 }], { step: 5 });
      nt([[538, 419], [522, 410]]); nt([[438, 410], [425, 419]]);
      lot(440, 388, 520, 410);
      const pl = D.B('core', 'plain'), rnd = D.rng(7050);
      for (let i = 0; i < 4; i++) { pl.box(2.2, 0.08, 0.8, 462 + i * 12, 0.8, 380, 0x8a6a44); pl.box(2.2, 0.08, 0.5, 462 + i * 12, 0.5, 381.2,
          0x8a6a44); U.col(462 + i * 12, 380.4, 2.4, 2); }
      for (let i = 0; i < 8; i++) { RT.tree(445 + i * 10 + rnd() * 3, 372 + rnd() * 5, 1 + rnd() * 0.4); }
      yield;
      /* services : restaurant, sanitaires, pylône de prix, lampadaires */
      api.bloc(U, 430, 527, 22, 12, 4.6, 0xd8cdb8, 'N', { mat: 'plaster', door: 0x2a4a6a });
      api.bloc(U, 545, 527, 10, 8, 3.6, 0xc8c4bc, 'N', { mat: 'plaster', door: 0x5a6a7a });
      pl.cyl(0.3, 0.35, 12, 8, 410, 6, 470, 0x7a7f86); D.plaque(5, 2.4, 410, 11, 470 + 0.4, 0, api.signDraw('AIRE DU VALLON',
          'Station · Restaurant', '#1d3f7a'), 512);
      U.col(410, 470, 0.7, 0.7);
      for (let x = 430; x < 560; x += 28) { pl.cyl(0.1, 0.13, 7, 6, x, 3.5, 508, 0x3b4349); D.B('core', 'lamph').box(0.5, 0.1, 1, x, 7.05, 507.4, 0xffffff); }
      yield;
      const zz = MW.zone('station_aire');
      api.station(U, zz);
      yield;
    },
  });

  /* ═══════════ Péage de l'A1 (facultatif : la RN4 est gratuite) ═══════════ */
  const A1 = net.edges.find(q => q.id === 'A1'), TZ = 560, PRIX = 3.4;
  MWR.addUnit({
    id: 'peage-a1', box: [-40, TZ - 40, 40, TZ + 40], region: 'route',
    build: function* (U) {
      const pl = D.B('core', 'plain'), cn = D.B('core', 'conc');
      pl.box(30, 0.6, 12, 0, 6.2, TZ, 0xdadad2);
      for (const x of [-14, -6.1, 0, 6.1, 14]) { pl.box(0.7, 6, 0.7, x, 3, TZ, 0x9a9fa6); }
      /* la cabine arrête la voiture ; l'îlot bas se franchit */
      for (const x of [-11, -6.1, 6.1, 11]) { cn.box(1.6, 0.25, 8, x, 0.125, TZ, 0xc8c8c0); pl.box(1.0, 2.4, 3, x, 1.2, TZ, 0xe8e8e2); U.col(x, TZ, 1.1, 3.2); }
      for (const x of [-4.35, -7.85, 4.35, 7.85]) { pl.box(0.12, 0.12, 3.4, x - 0.3, 1.0, TZ - 4.2, 0xc02a2a); }
      D.plaque(6, 1.8, 0, 5.3, TZ + 6.05, 0, api.signDraw('PÉAGE', PRIX.toFixed(2).replace('.', ',') + ' €', '#1d3f7a'), 512);
      D.plaque(6, 1.8, 0, 5.3, TZ - 6.05, Math.PI, api.signDraw('PÉAGE', PRIX.toFixed(2).replace('.', ',') + ' €', '#1d3f7a'), 512);
      yield;
    },
  });
  let tollZ = null;
  MW.on('tick', () => {
    if (!MW.isOpen() || !MW.S) return;
    const p = MW.player();
    if (!p.inCar || Math.abs(p.x) > 14) { tollZ = null; return; }
    if (tollZ != null && (tollZ - TZ) * (p.z - TZ) < 0) {
      MW.money(-PRIX, 'Péage A1');
      MW.toast('Péage de l\'A1 : ' + MW.fmt(PRIX) + '. (Itinéraire gratuit : la RN4.)', 'info');
    }
    tollZ = p.z;
  });

  /* ═══════════ Portes des lieux des régions ═══════════ */
  const stationDoor = z => {
    const row = (a, t, px) => '<button type="button" class="btn" data-mw="' + a + '">' + t + ' — ' + MW.fmt(px) + '</button>';
    MW.panel(z.nom, '<p>Pompes, lavage et petite boutique. Le jeu ne gère pas le carburant : ' +
      'la station sert à se détendre et à entretenir l’extérieur.</p><div class="mw-btns">' +
      row('plein', 'Faire le plein', 45) + row('lavage', 'Lavage de la voiture', 12) + row('cafe', 'Café et sandwich (15 min)', 5) + '</div>', {
      onClick: a => {
        const px = { plein: 45, lavage: 12, cafe: 5 }[a];
        if (!px) return;
        if (MW.S.money < px) return MW.toast('Pas assez d’argent.', 'warn');
        MW.money(-px, 'Station');
        if (a === 'cafe') MW.addMin(15);
        MW.toast(a === 'plein' ? 'Plein fait.' : a === 'lavage' ? 'Voiture lavée : elle brille.' : 'Une pause bien méritée.', 'good');
      },
    });
  };
  const mallDoor = z => {
    MW.panel(z.nom, '<p>Supermarché, boutiques et café. Rien d’indispensable, mais on y trouve de tout.</p>' +
      '<div class="mw-btns"><button type="button" class="btn" data-mw="courses">Faire les courses — ' + MW.fmt(35) + '</button></div>', {
      onClick: a => { if (a !== 'courses') return; if (MW.S.money < 35) return MW.toast('Pas assez d’argent.', 'warn'); MW.money(-35, 'Courses');
          MW.toast('Courses faites.', 'good'); },
    });
  };
  const share = (id, src) => { const f = MW.getDoor(src); if (f) MW.setDoor(id, z => f(z)); };
  MW.on('start', () => {
    for (const id of ['pieces2', 'pieces3', 'casse']) share(id, 'pieces');
    share('concess2', 'concess');
    MW.setDoor('cc_pins', mallDoor);
    for (const id of ['station_port', 'station_pins', 'station_val', 'station_col', 'station_aire']) MW.setDoor(id, stationDoor);
  });

  /* points d'arrivée de l'administrateur (sur la route, voiture dans le sens de la marche) */
  for (const k in HUBS) { const H = HUBS[k]; MWR.spots.push({ id: 'hub' + k, nom: H.nom, x: H.cx, z: H.cz + (k === 'M' ? 60 : -60), ry: k === 'M'
      ? Math.PI : 0 }); }
  MWR.spots.push({ id: 'aire', nom: 'Aire du Vallon', x: 490, z: 480, ry: 0 }, { id: 'peage', nom: 'Péage A1', x: 7.8, z: 520, ry: 0 });

  /* ═══════════ Navigation ═══════════ */
  api.seal = () => {
    if (api.sealed) return;
    api.sealed = true;
    RN.finish(net);
    if (typeof MWV !== 'undefined') MWV.addWalk(net.walk);
    for (const k in api.hubs) {
      const H = api.hubs[k];
      H.hubObj = RN.hub(net, { id: k, nom: H.nom, cx: H.cx, cz: H.cz, Ri, Ro, arms: Object.keys(H.arms).map(s => ({ ang: H.arms[s], node: hn(k, s) })) });
    }
    const id = {};
    const nv = (k, x, z, nom) => { id[k] = MWR.navNode(k, x, z, nom); };
    nv('C', 0, 430, 'Échangeur Centre'); nv('B', 0, 1050, 'Échangeur Les Pins'); nv('E', 780, 430, 'Échangeur Est'); nv('P', 1500, 430, 'Échangeur Port-Neuf');
    nv('V', -1050, 430, 'Échangeur Valcombe'); nv('M', 780, -950, 'Échangeur Montagne');
    nv('vS', 0, 300, 'Centre-ville (sud)'); nv('vE', 300, 0, 'Centre-ville (est)'); nv('vW', -300, 0, 'Centre-ville (ouest)'); nv('vN', 0, -300,
        'Centre-ville (nord)');
    const L = [['C', 'B', 'A1'], ['C', 'E', 'A2'], ['E', 'P', 'A2'], ['C', 'V', 'A3'], ['E', 'M', 'A4'], ['vS', 'C', 'RN1'], ['vE', 'E', 'RN2'],
        ['vW', 'V', 'RN3'],
      ['C', 'B', 'RN4'], ['vN', 'M', 'RN5']];
    for (const [a, b, nm] of L) {
      const len = net.edges.filter(q => q.name === nm).reduce((t, q) => t + q.len, 0);
      MWR.navLink(id[a], id[b], nm, nm === 'A2' ? hyp(HUBS[a].cx - HUBS[b].cx, HUBS[a].cz - HUBS[b].cz) : len / (nm === 'A2' ? 1 : 1) || undefined);
    }
    /* trajets dans la ville : les quatre portes sont reliées entre elles (grille de rues) */
    for (const [a, b] of [['vS', 'vE'], ['vS', 'vW'], ['vS', 'vN'], ['vE', 'vN'], ['vW', 'vN'], ['vE', 'vW']]) MWR.navLink(id[a], id[b], 'Centre-ville');
  };
  MW.on('start', () => api.seal());
  return api;
})();
window.__mwra = MWRA;
