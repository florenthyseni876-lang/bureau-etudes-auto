'use strict';
/* ───────────── Mode « Mécanicien » — RÉSEAU ROUTIER des régions : tronçons, carrefours, giratoires, voies de circulation ─────────────
   Un réseau est un graphe : des NŒUDS (carrefours, bouts de route) reliés par des TRONÇONS (une ligne brisée ou courbe, une classe de route).
   Ce module en tire trois choses, à partir des mêmes données :
     · les SURFACES (chaussée, accotements, marquages, glissières, trottoirs) construites à la demande, tronçon par tronçon (MWRN.surface) ;
     · les VOIES de circulation (une ligne par sens et par file, reliées entre elles par des raccords dans les carrefours), lues par js/53 ;
     · les REQUÊTES (route sous un point, limitation de vitesse, largeur) lues par la conduite, la carte et le guidage.
   Les voies sont calculées au chargement (peu de points) ; la géométrie, elle, n'est fabriquée que quand le joueur approche (js/45r).

   Les chaussées de l'autoroute et des nationales utilisent la matière 'asphB' (décalage de polygone) : sur une route oblique, deux morceaux voisins
   de lots différents ne scintillent pas et le test des surfaces superposées (44) les accepte.
   Classes de route (MWRN.CLS) : autoroute (2×2 voies, terre-plein, glissières, 130 km/h), nationale (1×1, 80), dep (départementale, 1×1, 80),
   rue (50, trottoirs), chemin (piste de terre, 30), bretelle (sens unique, 70), anneau (giratoire, sens unique, 30).

   ═══ API `MWRN` ═══
   MWRN.create(id, region)             nouveau réseau ; net.node(id, x, z, {clear, kind}) ; net.edge(id, a, b, {cls, via:[[x,z]…], name, limit, rails, fillet})
                                       kind = 'plain' (carrefour), 'end' (bout de route), 'arm' (branche d'un giratoire)
   MWRN.hub(net, {id, cx, cz, Ri, Ro, arms:[{ang, node}]})   giratoire : anneau, raccords des branches ; renvoie le hub
   MWRN.armPoint(cx, cz, Ro, ang)      point où se termine une branche (à 3 m de l'anneau extérieur)
   MWRN.edges / MWRN.lanes / MWRN.hubs   toutes les données (lecture) ; MWRN.CLS classes ; MWRN.finish(net) calcule voies, raccords, piétons
   MWRN.surface(edge, s0, s1, cols)    construit la chaussée du tronçon entre les abscisses s0 et s1 (dans les lots du décor, MWD.B) ;
                                       cols : U.walls de l'unité, qui reçoit les colliders des glissières et du muret central
   MWRN.hubSurface(hub)                construit l'anneau, l'îlot et les arbres d'un giratoire ; hub.walls : segments de la bordure de l'îlot
   MWRN.nearest(x, z, marge)           {edge, s, d, o, half, cls} de la route la plus proche (ou null) ; MWRN.limitAt(x, z) limite en km/h ou null
   Voie : {id, edge, kind: 'road'|'conn', pts, len, at(s), limit (km/h), cls, region, next:[voie…], yieldTo:[voie…], node}
   Passage piéton : net.walk = {nodes:[{x,z}], edges:[{a, b, bx, bz}]} (trottoirs, boucles autour des îlots), lu par js/53 */
const MWRN = (() => {
  const D = MWD, PI = Math.PI, hyp = Math.hypot;
  const RT = MWRT;
  const api = { edges: [], lanes: [], hubs: [], nets: [] };

  /* ═══════════ Classes de route ═══════════ */
  /* half : demi-largeur totale de la plate-forme (pour savoir si on est « sur la route ») ; lanes : [décalage, sens] (décalage compté vers la droite
     du sens a → b du tronçon : positif pour le sens +1, négatif pour le sens −1, on roule à droite) ; clear : demi-largeur à dégager dans un carrefour */
  const CLS = {
    autoroute: { limit: 130, half: 12.6, clear: 12.6, lanes: [[4.35, 1], [7.85, 1], [-4.35, -1], [-7.85, -1]], nom: 'Autoroute' },
    nationale: { limit: 80, half: 4.4, clear: 4.6, lanes: [[1.7, 1], [-1.7, -1]], nom: 'Route nationale' },
    dep: { limit: 80, half: 3.6, clear: 4.0, lanes: [[1.5, 1], [-1.5, -1]], nom: 'Route départementale' },
    rue: { limit: 50, half: 6.1, clear: 6.1, lanes: [[1.8, 1], [-1.8, -1]], nom: 'Rue' },
    chemin: { limit: 30, half: 2.4, clear: 2.8, lanes: [[1.1, 1], [-1.1, -1]], nom: 'Chemin' },
    bretelle: { limit: 70, half: 4.4, clear: 4.4, lanes: [[0, 1]], nom: 'Bretelle', oneway: true },
    anneau: { limit: 30, half: 6, clear: 6, lanes: [[0, 1]], nom: 'Giratoire', oneway: true },
  };
  api.CLS = CLS;

  /* ═══════════ Construction du graphe ═══════════ */
  function create(id, region) {
    const net = { id, region, nodes: new Map(), edges: [], lanes: [], walk: { nodes: [], edges: [] } };
    net.node = (nid, x, z, o) => {
      const n = Object.assign({ id: nid, x, z, clear: 0, kind: 'plain', edges: [], net }, o || {});
      net.nodes.set(nid, n);
      return n;
    };
    net.edge = (eid, a, b, o) => {
      o = o || {};
      const A = net.nodes.get(a), B = net.nodes.get(b), cls = CLS[o.cls || 'rue'];
      let pts = [[A.x, A.z]].concat(o.via || [], [[B.x, B.z]]);
      if (o.fillet) pts = RT.fillet(pts, o.fillet);
      const P = RT.path(pts);
      const trimA = o.trimA != null ? o.trimA : (A.kind === 'arm' ? 0 : A.clear || cls.clear);
      const trimB = o.trimB != null ? o.trimB : (B.kind === 'arm' ? 0 : B.clear || cls.clear);
      const e = {
        id: eid, a: A, b: B, cls: o.cls || 'rue', c: cls, P, len: P.len, trimA, trimB, name: o.name || cls.nom, limit: o.limit || cls.limit,
        rails: !!o.rails, region, net, lanes: [], oneway: !!(o.oneway || cls.oneway), via: o.via, opt: o,
      };
      /* boîte englobante pour les requêtes */
      let x0 = 1e9, z0 = 1e9, x1 = -1e9, z1 = -1e9;
      for (const p of pts) { x0 = Math.min(x0, p[0]); z0 = Math.min(z0, p[1]); x1 = Math.max(x1, p[0]); z1 = Math.max(z1, p[1]); }
      const m = cls.half + 3;
      e.box = [x0 - m, z0 - m, x1 + m, z1 + m];
      A.edges.push(e); B.edges.push(e);
      net.edges.push(e); api.edges.push(e);
      return e;
    };
    api.nets.push(net);
    return net;
  }
  api.create = create;
  api.armPoint = (cx, cz, Ro, ang) => [cx + (Ro - 3) * Math.cos(ang), cz + (Ro - 3) * Math.sin(ang)];

  /* ═══════════ Voies ═══════════ */
  let laneN = 0;
  function mkLane(net, o) {
    const P = RT.path(o.pts);
    const l = Object.assign({ id: 'v' + (laneN++), kind: 'road', P, pts: o.pts, len: P.len, next: [], yieldTo: [], region: net.region, net }, o);
    l.at = s => P.at(s);
    net.lanes.push(l);
    api.lanes.push(l);
    return l;
  }
  /* voie d'un tronçon : décalage `o` compté vers la droite du sens a → b du tronçon (comme MWRT.pos) ; dir −1 : la voie roule de b vers a.
     Conduite à droite : les voies du sens +1 ont un décalage positif, celles du sens −1 un décalage négatif (à gauche de a → b, donc à droite
     de qui roule de b vers a). Le scénario 52-meca-monde vérifie que chaque voie est à droite de l'axe dans son sens de marche. */
  function edgeLane(net, e, o, dir) {
    const s0 = e.trimA, s1 = e.len - e.trimB;
    if (s1 - s0 < 1) return null;
    const st = RT.stations(e.P, 8, s0, s1), pts = [];
    for (const s of st) pts.push(e.P.pos(s, o));
    if (dir < 0) pts.reverse();
    const l = mkLane(net, { pts, edge: e, dir, limit: e.limit, cls: e.cls, off: o });
    e.lanes.push(l);
    return l;
  }
  const tanEnd = (l, atEnd) => {
    const p = l.pts, n = p.length;
    const a = atEnd ? p[Math.max(0, n - 2)] : p[0], b = atEnd ? p[n - 1] : p[Math.min(1, n - 1)];
    const t = [b[0] - a[0], b[1] - a[1]], k = hyp(t[0], t[1]) || 1;
    return [t[0] / k, t[1] / k];
  };
  /* raccord entre la fin d'une voie et le début d'une autre */
  function connect(net, A, B, o) {
    const p0 = A.pts[A.pts.length - 1], p3 = B.pts[0], t0 = tanEnd(A, true), t1 = tanEnd(B, false);
    const d = hyp(p3[0] - p0[0], p3[1] - p0[1]);
    if (d < 0.05) { A.next.push(B); return A; }
    const k = Math.min(d * 0.42, 22);
    const pts = RT.bez(p0, [p0[0] + t0[0] * k, p0[1] + t0[1] * k], [p3[0] - t1[0] * k, p3[1] - t1[1] * k], p3, Math.max(4, Math.ceil(d / 3)));
    const c = mkLane(net, Object.assign({ pts, kind: 'conn', limit: Math.min(A.limit, B.limit, o && o.limit || 40), cls: A.cls, from: A, to: B }, o || {}));
    A.next.push(c);
    c.next.push(B);
    return c;
  }
  api.connect = connect;

  /* calcule les voies de chaque tronçon et leurs raccords aux carrefours */
  function finish(net) {
    /* simple jonction de deux tronçons (la départementale qui devient la rue du village…) : ce n'est pas un carrefour, les chaussées se
       rejoignent bord à bord au nœud (sans cela il restait un trou d'herbe de la somme des deux marges, une dizaine de mètres) ; une petite
       placette du rayon de la chaussée la plus étroite bouche l'angle quand les deux tronçons ne sont pas alignés (MWRN.nodePatch) */
    for (const n of net.nodes.values()) {
      if (n.kind !== 'plain' || n.edges.length !== 2) continue;
      for (const e of n.edges) {
        if (e.a === n && e.opt.trimA == null) e.trimA = 0;
        if (e.b === n && e.opt.trimB == null) e.trimB = 0;
      }
      n.patch = true;
      n.clear = Math.min(...n.edges.map(e => e.c.half));
      n.jonction = true;
    }
    for (const e of net.edges) {
      for (const [o, dir] of e.c.lanes) if (!(e.oneway && dir < 0)) edgeLane(net, e, o, dir);
    }
    for (const n of net.nodes.values()) {
      if (n.kind === 'arm') continue;   /* raccordé par le giratoire */
      const ins = [], outs = [];
      for (const e of n.edges) {
        for (const l of e.lanes) {
          if (e.b === n && l.dir > 0 || e.a === n && l.dir < 0) ins.push(l);
          if (e.a === n && l.dir > 0 || e.b === n && l.dir < 0) outs.push(l);
        }
      }
      if (n.edges.length < 2) continue;
      for (const li of ins) for (const lo of outs) {
        if (lo.edge === li.edge) continue;   /* pas de demi-tour */
        const ti = tanEnd(li, true), to = tanEnd(lo, false);
        if (ti[0] * to[0] + ti[1] * to[1] < -0.5) continue;
        const c = connect(net, li, lo, { node: n, limit: 30 });
        if (n.edges.length > 2) (n.conns = n.conns || []).push(c);
      }
    }
    walks(net);
  }
  api.finish = finish;

  /* trottoirs des rues : une ligne de chaque côté, jointe aux coins ; les nœuds sont fusionnés par position */
  function walks(net) {
    const W = net.walk, key = {};
    const nodeAt = (x, z) => {
      const k = Math.round(x * 2) + ',' + Math.round(z * 2);
      if (key[k] == null) { key[k] = W.nodes.length; W.nodes.push({ x, z }); }
      return key[k];
    };
    for (const e of net.edges) {
      if (e.cls !== 'rue' || e.len < 14) continue;
      const t0 = Math.max(e.trimA - 1.2, 2), t1 = e.len - Math.max(e.trimB - 1.2, 2);
      for (const side of [-1, 1]) {
        const P0 = e.P.pos(t0, side * 4.95), P1 = e.P.pos(t1, side * 4.95);
        const mid = e.P.pos((t0 + t1) / 2, side * 8);
        const bx = mid[0] - (P0[0] + P1[0]) / 2, bz = mid[1] - (P0[1] + P1[1]) / 2, l = hyp(bx, bz) || 1;
        W.edges.push({ a: nodeAt(P0[0], P0[1]), b: nodeAt(P1[0], P1[1]), bx: bx / l, bz: bz / l, reg: MWR.regionAt(mid[0], mid[1]).id });
      }
    }
  }

  /* ═══════════ Giratoires ═══════════ */
  /* anneau à sens unique : les voitures tournent dans le sens anti-horaire à l'écran (angle décroissant) ; la voie roule au rayon moyen */
  function hub(net, h) {
    h.Rr = (h.Ri + h.Ro) / 2;
    h.net = net;
    h.arms = h.arms.slice().sort((p, q) => p.ang - q.ang);
    const n = h.arms.length, de = 0.2;   /* demi-écart (rad) entre l'axe d'une branche et ses points d'entrée / de sortie sur l'anneau */
    const ringPts = (a0, a1) => RT.arc(h.cx, h.cz, h.Rr, a0, a1, Math.max(4, Math.ceil(Math.abs(a1 - a0) * h.Rr / 4)));
    h.arms.forEach((m, k) => {
      m.nodeObj = net.nodes.get(m.node);
      /* l'entrée et la sortie s'écartent de l'axe de la branche au moins autant que sa voie la plus à droite (autoroute : 7,85 m) :
         la voiture qui entre tourne toujours à droite, jamais à contresens */
      let o = 0;
      for (const e of m.nodeObj.edges) for (const l of e.lanes) o = Math.max(o, Math.abs(l.off || 0));
      const dm = Math.max(de, (o + 1.5) / h.Rr);
      m.thE = m.ang - dm;
      m.thX = m.ang + dm;
    });
    const seg = [];
    for (let k = 0; k < n; k++) {
      const prev = h.arms[(k + n - 1) % n], cur = h.arms[k];
      let a1 = prev.thX;
      if (k === 0) a1 -= 2 * PI;
      seg.push(mkLane(net, { pts: ringPts(cur.thE, a1), kind: 'road', limit: 30, cls: 'anneau', dir: 1, edge: null, hub: h }));
    }
    h.ring = seg;
    h.arms.forEach((m, k) => {
      const entry = seg[k], exitFrom = seg[(k + 1) % n];
      m.entry = entry; m.exitFrom = exitFrom;
      for (const e of m.nodeObj.edges) for (const l of e.lanes) {
        const toHub = (e.b === m.nodeObj && l.dir > 0) || (e.a === m.nodeObj && l.dir < 0);
        if (toHub) {
          const c = connect(net, l, entry, { node: m.nodeObj, limit: 35, hubEntry: h });
          c.yieldTo = [exitFrom];   /* cède le passage aux voitures de l'anneau qui arrivent */
          (m.entries = m.entries || []).push(c);
        } else connect(net, exitFrom, l, { node: m.nodeObj, limit: 35 });
      }
      /* traversée de l'ouverture de la branche : de la fin de l'arc suivant au début de celui-ci */
      connect(net, exitFrom, entry, { node: m.nodeObj, limit: 30 });
    });
    api.hubs.push(h);
    return h;
  }
  api.hub = hub;

  /* ═══════════ Surfaces ═══════════ */
  const WHITE = 0xeeede4, YELLOW = 0xe6c020, LIGHT = 0xd2d2d0;
  const asphBand = (a, b, col, mat) => ({ a, b, mat: mat || 'asph', col: col == null ? 0xffffff : col, y: 0.05 });
  const markBand = (a, b, col) => ({ a, b, mat: 'mark', col, y: 0.06 });

  /* glissières et murets s'arrêtent avant l'anneau d'un giratoire (ils le traversaient) */
  const railRange = (e, s0, s1) => [e.a.kind === 'arm' ? Math.max(s0, 9) : s0, e.b.kind === 'arm' ? Math.min(s1, e.len - 9) : s1];
  function surfAutoroute(e, s0, s1, cols) {
    const P = e.P, o = { s0, s1, step: 10 };
    const bands = [{ a: -2, b: 2, mat: 'grassB', col: 0xbfd7a0, y: 0.03 }];
    for (const sd of [1, -1]) {
      const r = (a, b) => (sd > 0 ? [a, b] : [-b, -a]);
      for (const [a, b, col] of [[2, 2.6, LIGHT], [2.6, 9.6, 0xffffff], [9.6, 12, LIGHT]]) { const [x, y] = r(a, b); bands.push(asphBand(x, y, col, 'asphB')); }
    }
    RT.ribbon(P, bands, o);
    const lines = [];
    for (const sd of [1, -1]) {
      const r = v => sd * v;
      lines.push(markBand(r(2.6) - 0.1, r(2.6) + 0.1, WHITE), markBand(r(9.6) - 0.1, r(9.6) + 0.1, WHITE));
    }
    RT.ribbon(P, lines, o);
    for (const sd of [1, -1]) RT.dashes(P, sd * 6.1, 0.15, 3, 9, WHITE, { s0, s1, phase: 0 });
    const [r0, r1] = railRange(e, s0, s1);
    if (r1 > r0 + 1) RT.wall(P, 0, 0.85, 0.55, 0xc9c9c4, { s0: r0, s1: r1, mat: 'concB', cols });
    /* glissières, interrompues devant l'aire de repos (e.railGaps = {1: [[s0, s1]…], −1: […]} selon le côté) */
    for (const sd of [1, -1]) railSide(e, sd, 12.7, s0, s1, cols);
    /* bornes d'appel d'urgence tous les 2 km environ (orange) : une par tronçon visible, côté droit */
    const m = Math.min(s1 - 20, Math.max(s0 + 20, (s0 + s1) / 2)), q = e.P.pos(m, 11.2);
    D.B('detail', 'plain').box(0.3, 1.1, 0.3, q[0], 0.55, q[1], 0xe8801c);
  }
  /* glissière d'un côté avec trouées (e.railGaps[côté] = [[s0, s1]…]) */
  function railSide(e, sd, off, s0, s1, cols) {
    const P = e.P;
    [s0, s1] = railRange(e, s0, s1);
    if (s1 - s0 < 1) return;
    let a = s0;
    const gaps = ((e.railGaps || {})[sd] || []).filter(g => g[1] > s0 && g[0] < s1).sort((p, q) => p[0] - q[0]);
    for (const g of gaps) { if (g[0] > a + 1) RT.rail(P, sd * off, { s0: a, s1: g[0], cols }); a = Math.max(a, g[1]); }
    if (s1 > a + 1) RT.rail(P, sd * off, { s0: a, s1, cols });
  }
  function surfTwoWay(e, s0, s1, w, sh, cols) {
    const P = e.P, o = { s0, s1, step: 8 };
    RT.ribbon(P, [asphBand(-w, w, 0xffffff, 'asphB'), asphBand(w, w + sh, LIGHT, 'asphB'), asphBand(-w - sh, -w, LIGHT, 'asphB')], o);
    RT.ribbon(P, [markBand(-w + 0.15, -w + 0.27, WHITE), markBand(w - 0.27, w - 0.15, WHITE)], o);
    RT.dashes(P, 0, 0.14, 3, 9, WHITE, { s0, s1 });
    if (e.rails) for (const sd of [1, -1]) railSide(e, sd, w + sh + 0.8, s0, s1, cols);
  }
  function surfRue(e, s0, s1) {
    const P = e.P, o = { s0, s1, step: 12 };
    RT.ribbon(P, [asphBand(-3.5, 3.5),
      { a: 3.75, b: 6.1, mat: 'walk', col: 0xffffff, y: 0.05 }, { a: -6.1, b: -3.75, mat: 'walk', col: 0xffffff, y: 0.05 },
      { a: 3.5, b: 3.75, mat: 'conc', col: 0xcfccc4, y: 0.09 }, { a: -3.75, b: -3.5, mat: 'conc', col: 0xcfccc4, y: 0.09 }], o);
    RT.dashes(P, 0, 0.13, 3, 7, WHITE, { s0, s1 });
  }
  function surfChemin(e, s0, s1) {
    RT.ribbon(e.P, [{ a: -2.1, b: 2.1, mat: 'gravel', col: 0xe8d8b8, y: 0.04 }], { s0, s1, step: 10 });
  }
  function surfBretelle(e, s0, s1, cols) {
    const P = e.P, o = { s0, s1, step: 6 };
    RT.ribbon(P, [asphBand(-3.4, 3.4, 0xffffff, 'asphB'), asphBand(3.4, 4.4, LIGHT, 'asphB'), asphBand(-4.4, -3.4, LIGHT, 'asphB')], o);
    RT.ribbon(P, [markBand(-3.3, -3.15, WHITE), markBand(3.15, 3.3, WHITE)], o);
    for (const sd of [1, -1]) railSide(e, sd, 5.3, s0, s1, cols);
  }
  const SURF = { autoroute: surfAutoroute, nationale: (e, a, b, c) => surfTwoWay(e, a, b, 3.4, 1, c), dep: (e, a, b, c) => surfTwoWay(e, a, b, 3, 0.6, c),
    rue: surfRue, chemin: surfChemin, bretelle: surfBretelle };
  /* cols : U.walls de l'unité qui construit (colliders des glissières et murets) ; e.opt.surfA : début de la chaussée dessinée par un autre module
     (raccord avec la ville, js/45rv) */
  api.surface = (e, s0, s1, cols) => {
    s0 = Math.max(e.trimA, e.opt.surfA || 0, s0 == null ? 0 : s0);
    s1 = Math.min(e.len - e.trimB, s1 == null ? e.len : s1);
    if (s1 - s0 < 0.5 || !SURF[e.cls]) return;
    SURF[e.cls](e, s0, s1, cols || []);
  };
  /* placette de carrefour : disque d'asphalte (matière à décalage de polygone : se superpose aux chaussées des tronçons) */
  api.nodePatch = n => {
    if (n.edges.length < 3 && !n.patch) return;
    const r = n.clear || 6, B = D.B('core', 'asphB'), k = 16, ts = RT.mat('asphB');
    for (let i = 0; i < k; i++) {
      const a0 = i / k * PI * 2, a1 = (i + 1) / k * PI * 2;
      const p = (a, rr) => [n.x + Math.cos(a) * rr, 0.05, n.z + Math.sin(a) * rr];
      const c = [n.x, 0.05, n.z], A = p(a0, r), Bb = p(a1, r);
      B.tri(c, A, Bb, 0xffffff, [[c[0] / ts, c[2] / ts], [A[0] / ts, A[2] / ts], [Bb[0] / ts, Bb[2] / ts]], [0, 1, 0]);
    }
  };

  /* anneau, îlot central et mobilier d'un giratoire */
  api.hubSurface = h => {
    const ring = [];
    for (let i = 0; i <= 72; i++) ring.push([h.cx + h.Rr * Math.cos(-i / 72 * PI * 2), h.cz + h.Rr * Math.sin(-i / 72 * PI * 2)]);
    const P = RT.path(ring);
    const w0 = h.Rr - h.Ri, w1 = h.Ro - h.Rr;   /* à droite de la marche anti-horaire = vers l'extérieur */
    RT.ribbon(P, [asphBand(-w0, w1, 0xffffff, 'asphB')], { step: 6 });
    RT.ribbon(P, [markBand(w1 - 0.6, w1 - 0.45, WHITE), markBand(-w0 + 0.45, -w0 + 0.6, WHITE)], { step: 6 });
    RT.dashes(P, 0, 0.15, 2.5, 5, WHITE, { y: 0.06 });
    /* îlot : bordure, pelouse, buissons et arbres */
    const Ri = h.Ri;
    /* l'îlot est surélevé (bordure de 0,4 m, pelouse bombée) : c'est un obstacle, il doit se voir comme tel */
    RT.ribbon(P, [{ a: -w0 - 1.0, b: -w0, mat: 'conc', col: 0xcfccc4, y: 0.14 }], { step: 6 });
    RT.wall(P, -w0 - 0.75, 0.42, 0.5, 0xd6d3cb, { step: 5 });
    const g = D.B('core', 'grass'), r = Ri - 1.0, ts = RT.mat('grass');
    for (let i = 0; i < 24; i++) {
      const a0 = i / 24 * PI * 2, a1 = (i + 1) / 24 * PI * 2;
      const A = [h.cx + Math.cos(a0) * r, 0.4, h.cz + Math.sin(a0) * r], Bb = [h.cx + Math.cos(a1) * r, 0.4, h.cz + Math.sin(a1) * r], c = [h.cx, 0.9, h.cz];
      g.tri(c, A, Bb, 0xa8cc80, [[c[0] / ts, c[2] / ts], [A[0] / ts, A[2] / ts], [Bb[0] / ts, Bb[2] / ts]], [0, 1, 0]);
    }
    const rnd = D.rng((h.cx * 7 + h.cz * 13) | 0);
    for (let i = 0; i < 7; i++) { const a = i / 7 * PI * 2 + rnd(), d = Ri * 0.45 * rnd(); RT.tree(h.cx + Math.cos(a) * d, h.cz + Math.sin(a) * d,
        0.9 + rnd() * 0.5, rnd() < 0.4 ? 'c' : 'r'); }
    /* lampadaires autour de l'anneau */
    const pl = D.B('core', 'plain'), lh = D.B('core', 'lamph');
    for (let i = 0; i < 8; i++) {
      const a = i / 8 * PI * 2 + 0.4, x = h.cx + Math.cos(a) * (h.Ro + 1.8), z = h.cz + Math.sin(a) * (h.Ro + 1.8);
      if (h.arms.some(m => { const d = Math.abs(((a - m.ang + PI) % (PI * 2) + PI * 2) % (PI * 2) - PI); return d > PI - 0.5; })) continue;
      pl.cyl(0.1, 0.13, 8, 6, x, 4, z, 0x3b4349);
      lh.box(0.5, 0.1, 0.9, x, 8.05, z, 0xffffff, Math.atan2(h.cx - x, h.cz - z));
    }
    /* l'îlot est un obstacle : sa bordure surélevée est un anneau de segments (le contact suit le cercle, rien d'invisible autour) */
    h.walls = [];
    const rb = Ri - 0.75;
    for (let i = 0; i < 36; i++) {
      const a0 = i / 36 * PI * 2, a1 = (i + 1) / 36 * PI * 2;
      RT.segCol(h.walls, [h.cx + Math.cos(a0) * rb, h.cz + Math.sin(a0) * rb], [h.cx + Math.cos(a1) * rb, h.cz + Math.sin(a1) * rb], 0.3).equip = true;
    }
  };

  /* ═══════════ Requêtes ═══════════ */
  api.nearest = (x, z, marge) => {
    let best = null;
    for (const e of api.edges) {
      if (x < e.box[0] || x > e.box[2] || z < e.box[1] || z > e.box[3]) continue;
      const q = e.P.project(x, z), ao = Math.abs(q.o), lim = e.c.half + (marge || 0);
      if (ao > lim) continue;
      if (q.s < e.trimA - 4 || q.s > e.len - e.trimB + 4) { if (ao > e.c.half * 0.9) continue; }
      if (!best || ao < best.ao) best = { edge: e, s: q.s, d: q.d, o: q.o, ao, half: e.c.half, cls: e.cls };
    }
    if (!best) {
      for (const h of api.hubs) {
        const d = hyp(x - h.cx, z - h.cz);
        if (d > h.Ri - 1 && d < h.Ro + 3) return { hub: h, d, half: 6, cls: 'anneau', edge: null, ao: 0 };
      }
    }
    return best;
  };
  api.limitAt = (x, z) => {
    const q = api.nearest(x, z, 1.5);
    if (!q) return null;
    return q.edge ? q.edge.limit : 30;
  };
  return api;
})();
