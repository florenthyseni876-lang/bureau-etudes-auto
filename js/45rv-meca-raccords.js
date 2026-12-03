'use strict';
/* ───────────── Mode « Mécanicien » — RACCORDS : entrées de ville, bouts de route, limites du monde ─────────────
   Ce module soigne les endroits où deux parties du monde se touchent :

   · ENTRÉES DE VILLE. Les quatre nationales (RN1 sud, RN2 est, RN3 ouest, RN5 nord) partent des quatre avenues du centre-ville, qui ont
     une chaussée de 14 m bordée de trottoirs. Sur leurs 40 premiers mètres (e.opt.surfA = 40, voir js/45ra), la chaussée s'y resserre
     progressivement jusqu'à la nationale (2 × 3,4 m et accotements) : les lignes de rive convergent, la ligne médiane continue, le trottoir
     se termine par une bordure, des massifs plantés et des lampadaires marquent l'entrée. Panneaux : entrée et sortie d'agglomération,
     limitation à 50 en entrant, à 80 en sortant, panneau de direction vers les échangeurs et les régions.
     Les quatre entrées sont une seule unité (js/45r) : une dizaine d'appels de dessin pour les quatre.
   · BOUTS DE ROUTE. Chaque route des régions qui s'arrête en pleine nature (nœud 'end') finit par une barrière rouge et blanche,
     un panneau « voie sans issue » et un collider qui suit la barrière (segment, MWRT.segCol).
   · LIMITES DU MONDE. MW.setBounds arrête la voiture au bord de la carte : ce bord est désormais visible. Une clôture de bois et une lisière
     d'arbres longent tout le pourtour (collider mince le long de la clôture, à 12 m des limites), et des collines ferment l'horizon au-delà.

   ═══ API `MWRV` ═══
   MWRV.GATES                  entrées de ville [{id, edge, nom}] (tronçon de nationale qui part de la ville)
   MWRV.panneau(lignes, o)     fonction de dessin d'un panneau de direction : lignes = [{t, bg, fg}] (texte, fond, encre), o = {fleche}
   MWRV.agglo(nom, fin)        fonction de dessin d'un panneau d'entrée (ou de sortie, barré) d'agglomération
   MWRV.limite(kmh)            fonction de dessin d'un panneau de limitation de vitesse
   MWRV.belt                   ligne de la clôture du pourtour {x0, x1, z0, z1} (m)
   MWRV.rotBox(cols, q, w, d, ry)   colliders (quatre segments) d'une boîte w × d tournée de ry, centrée en q = [x, z] */
const MWRV = (() => {
  const D = MWD, RT = MWRT, RN = MWRN, PI = Math.PI, hyp = Math.hypot;
  const api = {};
  const sm = t => (t <= 0 ? 0 : t >= 1 ? 1 : t * t * (3 - 2 * t));
  const lerp = (a, b, t) => a + (b - a) * t;

  /* ═══════════ Panneaux (dessinés dans l'atlas des plaques, js/45) ═══════════ */
  api.agglo = (nom, fin) => (x, w, h) => {
    x.fillStyle = '#f4f4f0'; x.fillRect(0, 0, w, h);
    x.strokeStyle = '#c4161c'; x.lineWidth = h * 0.09; x.strokeRect(h * 0.07, h * 0.07, w - h * 0.14, h - h * 0.14);
    x.fillStyle = '#111'; x.textAlign = 'center'; x.textBaseline = 'middle';
    let f = h * 0.36;
    x.font = 'bold ' + f + 'px Arial,sans-serif';
    while (x.measureText(nom).width > w * 0.82 && f > 10) { f -= 2; x.font = 'bold ' + f + 'px Arial,sans-serif'; }
    x.fillText(nom, w / 2, h / 2);
    if (fin) {   /* sortie d'agglomération : barre rouge en diagonale */
      x.strokeStyle = '#c4161c'; x.lineWidth = h * 0.1;
      x.beginPath(); x.moveTo(w * 0.1, h * 0.85); x.lineTo(w * 0.9, h * 0.15); x.stroke();
    }
  };
  api.limite = kmh => (x, w, h) => {
    x.fillStyle = '#5a6068'; x.fillRect(0, 0, w, h);
    x.fillStyle = '#c4161c'; x.beginPath(); x.arc(w / 2, h / 2, w * 0.48, 0, 7); x.fill();
    x.fillStyle = '#f4f4f0'; x.beginPath(); x.arc(w / 2, h / 2, w * 0.36, 0, 7); x.fill();
    x.fillStyle = '#111'; x.textAlign = 'center'; x.textBaseline = 'middle'; x.font = 'bold ' + (h * 0.38) + 'px Arial,sans-serif';
    x.fillText(String(kmh), w / 2, h * 0.53);
  };
  /* panneau de direction : une bande par destination (bleu : autoroute, vert : grand itinéraire, blanc : localité) et une flèche */
  api.panneau = (lignes, o) => (x, w, h) => {
    o = o || {};
    const n = lignes.length, bh = h / n;
    lignes.forEach((l, i) => {
      const y = i * bh;
      x.fillStyle = l.bg; x.fillRect(0, y, w, bh);
      x.strokeStyle = l.fg; x.lineWidth = Math.max(2, bh * 0.05); x.strokeRect(bh * 0.06, y + bh * 0.06, w - bh * 0.12, bh - bh * 0.12);
      x.fillStyle = l.fg; x.textAlign = 'left'; x.textBaseline = 'middle';
      let f = bh * 0.46;
      x.font = 'bold ' + f + 'px Arial,sans-serif';
      while (x.measureText(l.t).width > w * 0.74 && f > 8) { f -= 1; x.font = 'bold ' + f + 'px Arial,sans-serif'; }
      x.fillText(l.t, bh * 0.3, y + bh * 0.54);
      /* flèche vers le haut (tout droit) ou en biais */
      const ax = w - bh * 0.62, ay = y + bh / 2, r = bh * 0.28;
      x.save(); x.translate(ax, ay); x.rotate(l.ang || o.ang || 0);
      x.beginPath(); x.moveTo(0, -r); x.lineTo(r * 0.8, 0); x.lineTo(r * 0.3, 0); x.lineTo(r * 0.3, r); x.lineTo(-r * 0.3, r); x.lineTo(-r * 0.3, 0);
      x.lineTo(-r * 0.8, 0); x.closePath(); x.fill(); x.restore();
    });
  };
  const BLEU = { bg: '#1d4f9a', fg: '#fff' }, VERT = { bg: '#1f6b3a', fg: '#fff' }, BLANC = { bg: '#f4f4f0', fg: '#111' };
  const L = (t, c, ang) => Object.assign({ t, ang }, c);

  /* ═══════════ Entrées de ville ═══════════ */
  api.GATES = [
    { id: 'RN1', nom: 'CENTRE-VILLE', dir: [L('A1  Les Pins', BLEU), L('A2  Port-Neuf', BLEU), L('A3  Valcombe', BLEU), L('RN4  Les Pins (gratuit)', VERT)] },
    { id: 'RN2', nom: 'CENTRE-VILLE', dir: [L('A2  Port-Neuf', BLEU), L('A4  Corniche du Mistral', BLEU), L('RN2  Échangeur Est', VERT)] },
    { id: 'RN3', nom: 'CENTRE-VILLE', dir: [L('RN3  Valcombe', VERT), L('A3  Les Pins · Port-Neuf', BLEU)] },
    { id: 'RN5', nom: 'CENTRE-VILLE', dir: [L('RN5  Corniche du Mistral', VERT), L('Port-Mistral · Col', BLANC)] },
  ];
  const LG = 40;                                     /* longueur du raccord (m) */
  const asphHalf = s => lerp(7, 3.4, sm(s / LG));     /* demi-largeur de la chaussée blanche */
  const shoulder = s => sm(s / LG) * 1.0;             /* accotement clair de la nationale */
  const rive = s => lerp(6.35, 3.21, sm(s / LG));     /* axe de la ligne de rive */

  /* bande à décalages variables le long de P : a(s) < b(s) */
  function band(P, s0, s1, a, b, mat, col, y, step) {
    const B = D.B('core', mat), ts = mat === 'mark' ? 1 : RT.mat(mat);
    const uv = q => [q[0] / ts, q[1] / ts], v = (q, yy) => [q[0], yy, q[1]];
    const n = Math.max(1, Math.ceil((s1 - s0) / (step || 2)));
    for (let i = 0; i < n; i++) {
      const sa = s0 + (s1 - s0) * i / n, sb = s0 + (s1 - s0) * (i + 1) / n;
      const p0 = P.pos(sa, a(sa)), p1 = P.pos(sa, b(sa)), p2 = P.pos(sb, b(sb)), p3 = P.pos(sb, a(sb));
      B.quadP(v(p0, y), v(p1, y), v(p2, y), v(p3, y), col, [uv(p0), uv(p1), uv(p2), uv(p3)], [0, 1, 0]);
    }
  }
  /* dalle en relief (trottoir, bordure) : une boîte par pas de 2 m, entre les décalages a(s) et b(s) */
  function slab(P, s0, s1, a, b, h, mat, col) {
    const B = D.B('core', mat), n = Math.max(1, Math.ceil((s1 - s0) / 2));
    for (let i = 0; i < n; i++) {
      const sa = s0 + (s1 - s0) * i / n, sb = s0 + (s1 - s0) * (i + 1) / n, sm2 = (sa + sb) / 2;
      const o0 = a(sm2), o1 = b(sm2), q = P.pos(sm2, (o0 + o1) / 2), t = P.tan(sm2);
      B.box(o1 - o0, h, sb - sa + 0.02, q[0], h / 2, q[1], col, Math.atan2(t[0], t[1]));
    }
  }
  /* repère local du raccord : point à l'abscisse s et au décalage o, cap de la route (vers l'extérieur de la ville) */
  const at = (P, s, o) => P.pos(s, o);
  const capOut = (P, s) => { const t = P.tan(s); return Math.atan2(t[0], t[1]); };

  function* buildGate(G, U) {
    const e = MWRN.edges.find(q => q.id === G.id);
    if (!e) return;
    const P = e.P, pl = D.B('core', 'plain'), WH = 0xeeede4, LIGHT = 0xd2d2d0;
    /* chaussée : bande principale, accotements clairs qui naissent, lignes de rive convergentes, ligne médiane */
    band(P, 0, LG, s => -asphHalf(s), s => asphHalf(s), 'asphB', 0xffffff, 0.05);
    band(P, 0, LG, s => asphHalf(s), s => asphHalf(s) + shoulder(s) + 0.001, 'asphB', LIGHT, 0.05);
    band(P, 0, LG, s => -asphHalf(s) - shoulder(s) - 0.001, s => -asphHalf(s), 'asphB', LIGHT, 0.05);
    for (const sd of [1, -1]) band(P, 0, LG, s => sd * rive(s) - 0.065, s => sd * rive(s) + 0.065, 'mark', WH, 0.06);
    RT.dashes(P, 0, 0.14, 3, 9, WH, { s0: 2, s1: LG });
    /* îlot peint au milieu de l'entrée (hachures) : il annonce le rétrécissement */
    for (let s = 6; s < 22; s += 2) band(P, s, s + 0.7, () => -0.5, () => 0.5, 'mark', WH, 0.061, 1);
    yield;
    /* trottoirs : ils prolongent ceux de la ville (bordure 7,0–7,25 m, dalle jusqu'à 10 m) puis s'arrêtent à 16 m */
    const io = s => asphHalf(s) + shoulder(s);   /* bord de la chaussée */
    for (const sd of [1, -1]) {
      const de = (u, v) => (sd > 0 ? [s => io(s) + u, s => io(s) + v] : [s => -io(s) - v, s => -io(s) - u]);
      slab(P, 0, 16, ...de(0, 0.25), 0.18, 'conc', 0xcfccc4);
      slab(P, 0, 16, ...de(0.25, 3), 0.15, 'walk', 0xffffff);
      /* massif planté : muret de pierre, pelouse surélevée, fleurs et deux arbres, nom de la ville sur le muret */
      const om = sd * 12.5, sMid = 27, q = at(P, sMid, om), ry = capOut(P, sMid);
      D.B('core', 'stone').box(8, 0.55, 14, q[0], 0.275, q[1], 0xd8ccb0, ry);
      D.B('core', 'grass').box(7.2, 0.1, 13.2, q[0], 0.56, q[1], 0x9cc870, ry);
      const rnd = D.rng((q[0] * 7 + q[1] * 3) | 0), FL = [0xe04a5a, 0xf2c230, 0xf08a30, 0xd070c0, 0xf4f0f0];
      for (let i = 0; i < 26; i++) {
        const u = (rnd() - 0.5) * 6.2, w = (rnd() - 0.5) * 12, c = Math.cos(ry), sn = Math.sin(ry);
        pl.sph(0.32, 0.25, 0.32, 0, q[0] + c * u + sn * w, 0.7, q[1] - sn * u + c * w, FL[i % FL.length]);
      }
      for (const w of [-4, 4]) { const t = at(P, sMid + w, om); RT.tree(t[0], t[1], 0.9, 'r'); }
      rotBox(U.walls, q, 8, 14, ry);
      /* nom sur le flanc du muret, tourné vers la chaussée : la droite de la route est (−tz, tx), la face regarde −sd × droite */
      const pw = at(P, sMid, om - sd * 4.05);
      D.plaque(5, 0.42, pw[0], 0.3, pw[1], ry + (sd > 0 ? PI / 2 : -PI / 2), api.agglo(G.nom, false), 512);
      /* lampadaires du raccord, crosse vers la chaussée */
      for (const s of [6, 22, 38]) {
        const o = sd * (io(s) + (s < 16 ? 2.6 : 1.4)), lq = at(P, s, o), t = P.tan(s), vx = t[1] * sd, vz = -t[0] * sd;
        pl.cyl(0.1, 0.13, 7, 6, lq[0], 3.5, lq[1], 0x3b4349);
        D.B('core', 'lamph').box(0.4, 0.1, 1.0, lq[0] + vx * 0.6, 7.05, lq[1] + vz * 0.6, 0xffffff, Math.atan2(vx, vz));
      }
    }
    yield;
    /* panneaux : sortie (côté droit en sortant), entrée et 50 (côté droit en entrant), direction, 80 */
    const ryIn = capOut(P, 0);   /* regarde vers l'extérieur : face aux voitures qui arrivent */
    const ryOut = ryIn + PI;     /* regarde vers la ville : face aux voitures qui sortent */
    let q = at(P, 36, 6.4);
    RT.sign(q[0], q[1], ryOut, 1.9, 0.75, api.agglo(G.nom, true), { y: 2.1, texW: 384 });
    q = at(P, 36, -6.4);
    RT.sign(q[0], q[1], ryIn, 1.9, 0.75, api.agglo(G.nom, false), { y: 2.1, texW: 384 });
    q = at(P, 30, -6.4);
    RT.sign(q[0], q[1], ryIn, 0.8, 0.8, api.limite(50), { y: 2.0, texW: 128 });
    q = at(P, 52, 6.0);
    RT.sign(q[0], q[1], ryOut, 0.8, 0.8, api.limite(80), { y: 2.0, texW: 128 });
    q = at(P, 9, 11.2);
    RT.sign(q[0], q[1], ryOut, 4.4, 0.62 * G.dir.length, api.panneau(G.dir), { y: 2.2 + 0.31 * G.dir.length, texW: 512 });
    q = at(P, 48, -6.2);
    RT.sign(q[0], q[1], ryIn, 3.4, 0.62 * 2, api.panneau([L('Centre-ville', BLANC), L('Garages · Pièces auto', BLANC)]), { y: 2.6, texW: 512 });
  }
  /* collider d'une boîte tournée (massif) : ses quatre côtés en segments, rien d'invisible autour */
  function rotBox(cols, q, w, d, ry) {
    const c = Math.cos(ry), s = Math.sin(ry), pts = [[-w / 2, -d / 2], [w / 2, -d / 2], [w / 2, d / 2], [-w / 2, d / 2]].map(([u, v]) => [q[0] + c * u + s * v,
      q[1] - s * u + c * v]);
    for (let i = 0; i < 4; i++) RT.segCol(cols, pts[i], pts[(i + 1) % 4], 0.25);
  }
  api.rotBox = rotBox;

  MWR.addUnit({
    id: 'entrees-ville', box: [-345, -345, 345, 345], region: 'centre',
    build: function* (U) {
      for (const G of api.GATES) yield* buildGate(G, U);
    },
  });

  /* ═══════════ Bouts de route : barrière, panneau, collider ═══════════ */
  const SANS_BARRIERE = { cityS: 1, cityE: 1, cityW: 1, cityN: 1, mi_b: 1, mi_q: 1 };   /* ville ; belvédère et quai (muret existant) */
  const sansIssue = (x, w, h) => {
    x.fillStyle = '#1d4f9a'; x.fillRect(0, 0, w, h);
    x.fillStyle = '#f4f4f0'; x.fillRect(w * 0.12, h * 0.1, w * 0.76, h * 0.8);
    x.fillStyle = '#1d4f9a'; x.fillRect(w * 0.42, h * 0.32, w * 0.16, h * 0.5);
    x.fillStyle = '#c4161c'; x.fillRect(w * 0.3, h * 0.18, w * 0.4, h * 0.16);
  };
  {
    for (const net of MWRN.nets) for (const n of net.nodes.values()) {
      if (n.kind !== 'end' || SANS_BARRIERE[n.id] || n.edges.length !== 1) continue;
      const e = n.edges[0], atB = e.b === n, s = atB ? e.len - 0.8 : 0.8;   /* au-delà du bout des voies (trimB ≥ 2,8 m) */
      const p = e.P.at(s);
      MWR.addUnit({
        id: 'bout-' + n.id, box: [p.x - 30, p.z - 30, p.x + 30, p.z + 30], region: MWR.regionAt(p.x, p.z).id,
        build: function* (U) {
          const hw = Math.min(e.c.half - 0.2, 6.5), pl = D.B('core', 'plain'), t = e.P.tan(s), ry = Math.atan2(t[0], t[1]);
          const a = e.P.pos(s, -hw), b = e.P.pos(s, hw), n2 = Math.max(2, Math.round(hw * 2 / 1.2));
          for (let i = 0; i < n2; i++) {   /* lisse rouge et blanche */
            const u0 = i / n2, u1 = (i + 1) / n2, x = a[0] + (b[0] - a[0]) * (u0 + u1) / 2, z = a[1] + (b[1] - a[1]) * (u0 + u1) / 2;
            pl.box(hw * 2 / n2, 0.28, 0.08, x, 0.95, z, i % 2 ? 0xf2f2ee : 0xc4161c, ry);
          }
          for (const q of [a, b]) pl.box(0.12, 1.1, 0.12, q[0], 0.55, q[1], 0x5a5f66, ry);
          RT.segCol(U.walls, a, b, 0.15).equip = true;   /* barrière de fin de route : sur la chaussée, après le bout des voies */
          const sg = e.P.pos(atB ? s - 4 : s + 4, (atB ? 1 : -1) * (hw + 0.8));
          RT.sign(sg[0], sg[1], atB ? ry + PI : ry, 0.8, 0.8, sansIssue, { y: 2.0, texW: 128 });
          /* buissons derrière la barrière */
          const rnd = D.rng((p.x * 3 + p.z) | 0), tq = atB ? 1 : -1;
          for (let i = 0; i < 7; i++) {
            const q = e.P.pos(s, (rnd() - 0.5) * hw * 2.2);
            const x = q[0] + t[0] * tq * (2.5 + rnd() * 5), z = q[1] + t[1] * tq * (2.5 + rnd() * 5);
            pl.sph(1.1 + rnd() * 0.6, 0.9 + rnd() * 0.4, 1.1 + rnd() * 0.6, 0, x, 0.6, z, [0x3f7a2a, 0x4a8a30, 0x2f6a2c][i % 3]);
          }
          yield;
        },
      });
    }
  }

  /* ═══════════ Limites du monde : clôture, lisière, collines ═══════════ */
  const W = MWR.WORLD, IN = 12;
  const belt = { x0: W.x0 + IN, x1: W.x1 - IN, z0: W.z0 + IN, z1: W.z1 - IN };
  api.belt = belt;
  const enMer = (x, z) => (x > 2040 && z > 70 && z < 810);   /* la mer de Port-Neuf touche le bord est : pas de clôture dans l'eau */
  const COTES = [
    { a: [belt.x0, belt.z0], b: [belt.x1, belt.z0], out: [0, -1] },   /* nord */
    { a: [belt.x1, belt.z0], b: [belt.x1, belt.z1], out: [1, 0] },    /* est */
    { a: [belt.x1, belt.z1], b: [belt.x0, belt.z1], out: [0, 1] },    /* sud */
    { a: [belt.x0, belt.z1], b: [belt.x0, belt.z0], out: [-1, 0] },   /* ouest */
  ];
  const TUILE = 400;
  COTES.forEach((C, ci) => {
    const len = hyp(C.b[0] - C.a[0], C.b[1] - C.a[1]), n = Math.ceil(len / TUILE), ux = (C.b[0] - C.a[0]) / len, uz = (C.b[1] - C.a[1]) / len;
    for (let k = 0; k < n; k++) {
      const t0 = k * len / n, t1 = (k + 1) * len / n;
      const A = [C.a[0] + ux * t0, C.a[1] + uz * t0], B = [C.a[0] + ux * t1, C.a[1] + uz * t1];
      const bx = [Math.min(A[0], B[0]) - 140, Math.min(A[1], B[1]) - 140, Math.max(A[0], B[0]) + 140, Math.max(A[1], B[1]) + 140];
      MWR.addUnit({
        id: 'bord-' + ci + '-' + k, box: bx, region: 'route',
        build: function* (U) {
          const pl = D.B('core', 'plain'), wd = D.B('core', 'wood'), far = D.B('far', 'grass'), rnd = D.rng(ci * 1000 + k * 37 + 5);   /* collines : sol */
          const ox = C.out[0], oz = C.out[1], ry = Math.atan2(ux, uz);
          /* clôture : piquets tous les 3 m, deux lisses ; un collider mince par morceau hors de la mer */
          let runA = null;
          const fin = t => {
            if (runA == null) return;
            const p0 = [C.a[0] + ux * runA, C.a[1] + uz * runA], p1 = [C.a[0] + ux * t, C.a[1] + uz * t], l = t - runA;
            if (l > 1) {
              const mx = (p0[0] + p1[0]) / 2, mz = (p0[1] + p1[1]) / 2;
              for (const y of [0.55, 1.0]) wd.box(0.1, 0.14, l, mx, y, mz, 0x8a6a48, ry);
              U.colBox(Math.min(p0[0], p1[0]) - 0.15, Math.min(p0[1], p1[1]) - 0.15, Math.max(p0[0], p1[0]) + 0.15, Math.max(p0[1], p1[1]) + 0.15);
            }
            runA = null;
          };
          for (let t = t0; t <= t1 + 0.01; t += 3) {
            const x = C.a[0] + ux * t, z = C.a[1] + uz * t;
            if (enMer(x, z)) { fin(t); continue; }
            if (runA == null) runA = t;
            wd.box(0.14, 1.25, 0.14, x, 0.62, z, 0x7a5a3a);
          }
          fin(Math.min(t1, len));
          yield;
          /* lisière : arbres variés juste derrière la clôture */
          for (let t = t0 + rnd() * 6; t < t1; t += 5 + rnd() * 7) {
            const d = 3 + rnd() * 8, x = C.a[0] + ux * t + ox * d, z = C.a[1] + uz * t + oz * d;
            if (enMer(x, z)) continue;
            RT.tree(x, z, 0.9 + rnd() * 0.7, rnd() < 0.35 ? 'c' : rnd() < 0.2 ? 'p' : 'r');
          }
          yield;
          /* collines au-delà du bord : elles ferment l'horizon (couche lointaine, sans ombre) */
          const GREENS = [0x5f8a44, 0x6a9450, 0x557d3e, 0x7a9a58];
          for (let t = t0 + rnd() * 40; t < t1; t += 45 + rnd() * 50) {
            const d = 50 + rnd() * 70, r = 40 + rnd() * 50, h = 14 + rnd() * 30;
            const x = C.a[0] + ux * t + ox * (d + IN), z = C.a[1] + uz * t + oz * (d + IN);
            far.sph(r, h, r * (0.8 + rnd() * 0.4), 1, x, -2, z, GREENS[Math.floor(rnd() * 4)], rnd() * 3);
          }
          yield;
        },
      });
    }
  });
  return api;
})();
