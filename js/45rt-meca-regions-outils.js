'use strict';
/* ───────────── Mode « Mécanicien » — RÉGIONS : outils de construction (chemins, rubans de route, glissières, arbres) ─────────────
   Boîte à outils partagée par les régions (js/45r1 à 45r4), l'autoroute (js/45ra) et le réseau routier (js/45rn).
   Tout passe par les lots fusionnés du décor (MWD.B) : une région entière tient en quelques appels de dessin.

   Conventions : repère de js/40 (x est, z sud, y haut). Un chemin est une suite de points [x, z] ; son abscisse `s` est la longueur
   parcourue (m). Le décalage latéral `o` se compte positivement vers la DROITE du sens de parcours (vers le sud quand on roule vers l'est).

   ═══ API `MWRT` ═══
   MWRT.path(pts)                       chemin : {pts, len, at(s) → {x, z, tx, tz}, pos(s, o) → [x, z], project(x, z) → {s, d, o, x, z},
                                        sub(s0, s1), rev(), offset(o) → nouveau chemin décalé de o}
   MWRT.arc(cx, cz, r, a0, a1, n)       points d'un arc (angle a : x = cx + r·cos a, z = cz + r·sin a) ; a décroissant = sens anti-horaire à l'écran
   MWRT.bez(p0, p1, p2, p3, n)          courbe de Bézier cubique ; MWRT.fillet(pts, r) arrondit les angles d'une ligne brisée
   MWRT.ribbon(P, bandes, o)            ruban de route le long de P ; bandes = [{a, b, mat, col, y}] (décalages a < b, matière du décor, couleur,
                                        hauteur) ; o = {step, s0, s1, layer}. Les marquages sont des bandes de matière 'mark'.
   MWRT.line(P, off, larg, col, o)      trait continu ; MWRT.dashes(P, off, larg, trait, vide, col, o) trait discontinu
   MWRT.rail(P, off, o)                 glissière métallique (rail + poteaux) ; MWRT.wall(P, off, h, larg, col, o) muret ou barrière en béton ;
                                        o.cols = liste de colliders (U.walls) : la glissière ou le muret y ajoute ses segments
   MWRT.segCol(cols, a, b, t)           collider en segment épais [x0,z0,x1,z1] + w.seg = [ax, az, bx, bz, t] (contact exact, js/40 MW.segPush)
   MWRT.trees(pts, o) / MWRT.tree(x, z, s, kind)   arbres (les mêmes que ceux de la ville) ; MWRT.forest(box, n, rnd, o)
   MWRT.sign(x, z, ry, w, h, draw, o)   panneau sur deux poteaux, dessiné par draw(ctx, largeur, hauteur) ; MWRT.portal(P, s, larg, panneaux, o) portique
   MWRT.box(B, x, z, w, d, h, col, ry)  raccourci : boîte posée au sol, centrée en x, z
   MWRT.mat(nom)                        échelle de texture d'une matière (m par motif) */
const MWRT = (() => {
  const D = MWD, PI = Math.PI;
  const api = {};
  const SIGNY = 0.06;
  const hyp = Math.hypot;

  /* ═══════════ Chemins ═══════════ */
  function path(pts) {
    const cum = [0];
    for (let i = 1; i < pts.length; i++) cum.push(cum[i - 1] + hyp(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
    const len = cum[cum.length - 1];
    const P = { pts, cum, len };
    /* segment contenant l'abscisse s (recherche dichotomique) */
    const seg = s => {
      let a = 0, b = pts.length - 2;
      if (b < 0) return 0;
      while (a < b) {
        const m = (a + b + 1) >> 1;
        if (cum[m] <= s) a = m; else b = m - 1;
      }
      return a;
    };
    P.at = s => {
      s = s < 0 ? 0 : s > len ? len : s;
      const i = seg(s), A = pts[i], B = pts[Math.min(i + 1, pts.length - 1)], l = cum[i + 1] - cum[i] || 1;
      const u = (s - cum[i]) / l, tx = (B[0] - A[0]) / l, tz = (B[1] - A[1]) / l;
      return { x: A[0] + (B[0] - A[0]) * u, z: A[1] + (B[1] - A[1]) * u, tx, tz };
    };
    /* tangente lissée (bissectrice aux sommets) : sert à décaler un point sans casser les virages */
    P.tan = s => {
      const e = 0.6, a = P.at(Math.max(0, s - e)), b = P.at(Math.min(len, s + e));
      let tx = b.x - a.x, tz = b.z - a.z;
      const l = hyp(tx, tz) || 1;
      return [tx / l, tz / l];
    };
    P.pos = (s, o) => {
      const p = P.at(s), t = P.tan(s);
      /* a = demi-angle de la brisure : on agrandit le décalage pour garder la largeur constante */
      const c = Math.max(0.55, t[0] * p.tx + t[1] * p.tz);
      const k = o / c;
      return [p.x - t[1] * k, p.z + t[0] * k];
    };
    P.project = (x, z) => {
      let best = null;
      for (let i = 0; i < pts.length - 1; i++) {
        const A = pts[i], B = pts[i + 1], l = cum[i + 1] - cum[i];
        if (l < 1e-6) continue;
        const ux = (B[0] - A[0]) / l, uz = (B[1] - A[1]) / l;
        const t = Math.max(0, Math.min(l, (x - A[0]) * ux + (z - A[1]) * uz));
        const px = A[0] + ux * t, pz = A[1] + uz * t, d = hyp(x - px, z - pz);
        if (!best || d < best.d) best = { s: cum[i] + t, d, o: -(x - px) * uz + (z - pz) * ux, x: px, z: pz };
      }
      return best || { s: 0, d: hyp(x - pts[0][0], z - pts[0][1]), o: 0, x: pts[0][0], z: pts[0][1] };
    };
    P.sub = (s0, s1) => {
      s0 = Math.max(0, s0); s1 = Math.min(len, s1);
      const out = [];
      const a = P.at(s0);
      out.push([a.x, a.z]);
      for (let i = 1; i < pts.length - 1; i++) if (cum[i] > s0 + 0.01 && cum[i] < s1 - 0.01) out.push(pts[i]);
      const b = P.at(s1);
      out.push([b.x, b.z]);
      return path(out);
    };
    P.rev = () => path(pts.slice().reverse());
    P.offset = o => {
      const out = [], st = stations(P, 6);
      for (const s of st) out.push(P.pos(s, o));
      return path(out);
    };
    return P;
  }
  /* abscisses d'échantillonnage : au plus `step` mètres entre deux, et un échantillon à chaque sommet */
  function stations(P, step, s0, s1) {
    s0 = s0 || 0; s1 = s1 == null ? P.len : s1;
    const out = [s0];
    let cur = s0;
    const cuts = P.cum.filter(c => c > s0 + 0.01 && c < s1 - 0.01).concat([s1]);
    for (const c of cuts) {
      const n = Math.max(1, Math.ceil((c - cur) / step));
      for (let k = 1; k <= n; k++) out.push(cur + (c - cur) * k / n);
      cur = c;
    }
    return out;
  }
  api.path = path; api.stations = stations;

  api.arc = (cx, cz, r, a0, a1, n) => {
    n = n || Math.max(4, Math.ceil(Math.abs(a1 - a0) * r / 5));
    const out = [];
    for (let i = 0; i <= n; i++) {
      const a = a0 + (a1 - a0) * i / n;
      out.push([cx + r * Math.cos(a), cz + r * Math.sin(a)]);
    }
    return out;
  };
  api.bez = (p0, p1, p2, p3, n) => {
    n = n || 12;
    const out = [];
    for (let i = 0; i <= n; i++) {
      const t = i / n, u = 1 - t;
      const a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t;
      out.push([a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]]);
    }
    return out;
  };
  /* arrondit les angles d'une ligne brisée avec des arcs de rayon r (limité par la longueur des côtés) */
  api.fillet = (pts, r) => {
    if (pts.length < 3) return pts.slice();
    const out = [pts[0]];
    for (let i = 1; i < pts.length - 1; i++) {
      const A = pts[i - 1], B = pts[i], C = pts[i + 1];
      const l1 = hyp(B[0] - A[0], B[1] - A[1]), l2 = hyp(C[0] - B[0], C[1] - B[1]);
      const u1 = [(A[0] - B[0]) / l1, (A[1] - B[1]) / l1], u2 = [(C[0] - B[0]) / l2, (C[1] - B[1]) / l2];
      const cosT = Math.max(-1, Math.min(1, u1[0] * u2[0] + u1[1] * u2[1])), th = Math.acos(cosT);
      if (th > PI - 0.02 || th < 0.02) { out.push(B); continue; }
      let t = r / Math.tan(th / 2);
      t = Math.min(t, l1 * 0.48, l2 * 0.48);
      const P0 = [B[0] + u1[0] * t, B[1] + u1[1] * t], P3 = [B[0] + u2[0] * t, B[1] + u2[1] * t];
      const k = t * 0.55;
      out.push(...api.bez(P0, [P0[0] - u1[0] * k, P0[1] - u1[1] * k], [P3[0] - u2[0] * k, P3[1] - u2[1] * k], P3, 8));
    }
    out.push(pts[pts.length - 1]);
    return out;
  };

  /* ═══════════ Rubans ═══════════ */
  const tsOf = {};
  api.mat = nom => {
    if (tsOf[nom] == null) tsOf[nom] = (D.mat(nom).userData.ts) || 4;
    return tsOf[nom];
  };
  /* ruban : pour chaque pas, un quadrilatère par bande. Les UV sont la projection monde (continuité avec le reste du décor). */
  api.ribbon = (P, bandes, o) => {
    o = o || {};
    const st = stations(P, o.step || 10, o.s0, o.s1), layer = o.layer || 'core';
    const rows = st.map(s => ({ s, p: bandes.map(b => [P.pos(s, b.a), P.pos(s, b.b)]) }));
    for (let i = 0; i < rows.length - 1; i++) {
      for (let k = 0; k < bandes.length; k++) {
        const b = bandes[k], y = b.y == null ? 0.05 : b.y, ts = b.mat === 'mark' ? 1 : api.mat(b.mat);
        const r0 = rows[i].p[k], r1 = rows[i + 1].p[k];
        const v = (q, yy) => [q[0], yy, q[1]];
        const uv = q => [q[0] / ts, q[1] / ts];
        D.B(layer, b.mat).quadP(v(r0[0], y), v(r0[1], y), v(r1[1], y), v(r1[0], y), b.col == null ? null : b.col,
          [uv(r0[0]), uv(r0[1]), uv(r1[1]), uv(r1[0])], [0, 1, 0]);
      }
    }
  };
  /* trait continu de largeur larg centré sur le décalage off */
  api.line = (P, off, larg, col, o) => {
    o = o || {};
    api.ribbon(P, [{ a: off - larg / 2, b: off + larg / 2, mat: 'mark', col, y: o.y || SIGNY }], Object.assign({ step: 12 }, o));
  };
  /* trait discontinu : `trait` mètres tracés puis `vide` mètres vides */
  api.dashes = (P, off, larg, trait, vide, col, o) => {
    o = o || {};
    const s1 = o.s1 == null ? P.len : o.s1;
    for (let s = (o.s0 || 0) + (o.phase || 0); s < s1 - 0.5; s += trait + vide) {
      api.ribbon(P, [{ a: off - larg / 2, b: off + larg / 2, mat: 'mark', col, y: o.y || SIGNY }],
        { step: 6, s0: s, s1: Math.min(s1, s + trait), layer: o.layer });
    }
  };
  /* élément linéaire fait de boîtes orientées (glissière, muret) : une boîte par pas */
  function lineBoxes(P, off, o, fn) {
    const st = stations(P, o.step || 4, o.s0, o.s1);
    for (let i = 0; i < st.length - 1; i++) {
      const a = P.pos(st[i], off), b = P.pos(st[i + 1], off);
      const l = hyp(b[0] - a[0], b[1] - a[1]);
      if (l < 0.05) continue;
      fn((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, l, Math.atan2(b[0] - a[0], b[1] - a[1]), a, b);
    }
  }
  /* collider en SEGMENT épais de a à b (demi-épaisseur t), ajouté à la liste `cols` (U.walls d'une unité) : sa boîte englobante sert de
     premier tri, le contact suit le segment (MW.segPush, js/40) ; une glissière en courbe arrête la voiture sans mur invisible à côté */
  api.segCol = (cols, a, b, t) => {
    const w = [Math.min(a[0], b[0]) - t, Math.min(a[1], b[1]) - t, Math.max(a[0], b[0]) + t, Math.max(a[1], b[1]) + t];
    w.seg = [a[0], a[1], b[0], b[1], t];
    cols.push(w);
    return w;
  };
  /* glissière ; o.cols : liste où ajouter ses colliders (segments) */
  api.rail = (P, off, o) => {
    o = o || {};
    const layer = o.layer || 'core', pl = D.B(layer, 'plain'), dt = D.B(o.postLayer || layer, 'plain');
    lineBoxes(P, off, Object.assign({ step: 4 }, o), (x, z, l, ry, a, b) => {
      pl.box(0.12, 0.32, l + 0.02, x, 0.62, z, o.col == null ? 0xb9bdc2 : o.col, ry);
      dt.box(0.1, 0.62, 0.1, a[0], 0.31, a[1], 0x5a5f66, ry);
      if (o.cols) api.segCol(o.cols, a, b, 0.1).equip = true;   /* équipement de la route (voir 40-meca-routes-libres) */
    });
  };
  /* muret ; o.cols : liste où ajouter ses colliders (segments) */
  api.wall = (P, off, h, larg, col, o) => {
    o = o || {};
    const pl = D.B(o.layer || 'core', o.mat || 'conc');
    lineBoxes(P, off, Object.assign({ step: 6 }, o), (x, z, l, ry, a, b) => {
      pl.box(larg, h, l + 0.04, x, h / 2, z, col == null ? 0xc9c9c4 : col, ry);
      if (o.cols) api.segCol(o.cols, a, b, larg / 2).equip = true;
    });
  };

  /* ═══════════ Végétation ═══════════ */
  api.tree = (x, z, s, kind) => D.H.tree(x, z, s, kind);
  api.trees = (pts, o) => { for (const p of pts) api.tree(p[0], p[1], (o && o.s) || 1, o && o.kind); };
  /* forêt : n arbres dans la boîte [x0, z0, x1, z1] hors des zones données par `ok(x, z)` */
  api.forest = (box, n, rnd, o) => {
    o = o || {};
    let k = 0, tries = 0;
    while (k < n && tries++ < n * 8) {
      const x = box[0] + rnd() * (box[2] - box[0]), z = box[1] + rnd() * (box[3] - box[1]);
      if (o.ok && !o.ok(x, z)) continue;
      api.tree(x, z, (o.smin || 0.8) + rnd() * ((o.smax || 1.5) - (o.smin || 0.8)), o.kind || (rnd() < 0.3 ? 'c' : 'r'));
      if (o.cols) o.cols.push([x - 0.4, z - 0.4, x + 0.4, z + 0.4]);
      k++;
    }
  };

  /* ═══════════ Panneaux ═══════════ */
  api.box = (B, x, z, w, d, h, col, ry) => B.box(w, h, d, x, h / 2, z, col, ry || 0);
  /* panneau routier sur deux poteaux, tourné de ry (face vers (sin ry, cos ry)) ; draw(ctx, w, h) dessine l'image */
  api.sign = (x, z, ry, w, h, draw, o) => {
    o = o || {};
    const y = o.y || 2.6, layer = o.layer || 'core', c = Math.cos(ry), s = Math.sin(ry);
    const pl = D.B(layer, 'plain');
    for (const k of [-1, 1]) pl.cyl(0.06, 0.06, y + h / 2, 6, x + c * k * (w / 2 - 0.3), (y + h / 2) / 2, z - s * k * (w / 2 - 0.3), 0x6a7076);
    pl.box(w + 0.12, h + 0.12, 0.05, x - s * 0.04, y, z - c * 0.04, 0x3a3f46, ry);
    D.plaque(w, h, x + s * 0.01, y, z + c * 0.01, ry, draw, o.texW || 384);
  };
  /* portique : deux montants de part et d'autre du chemin à l'abscisse s, poutre et panneaux dessinés sur la poutre */
  api.portal = (P, s, larg, panneaux, o) => {
    o = o || {};
    const p = P.at(s), t = P.tan(s), ry = Math.atan2(t[0], t[1]), c = Math.cos(ry), sn = Math.sin(ry);
    const pl = D.B('core', 'plain'), h = o.h || 6.2;
    const side = k => [p.x + c * k * larg / 2, p.z - sn * k * larg / 2];
    for (const k of [-1, 1]) { const q = side(k); pl.box(0.5, h, 0.5, q[0], h / 2, q[1], 0x8a8f96, ry); }
    pl.box(larg + 0.5, 0.5, 0.5, p.x, h - 0.1, p.z, 0x8a8f96, ry);
    const n = panneaux.length, pw = Math.min(5.5, (larg - 2) / n);
    panneaux.forEach((pn, i) => {
      const u = (i - (n - 1) / 2) * (pw + 0.4);
      const x = p.x + c * u + sn * 0.3, z = p.z - sn * u + c * 0.3;
      pl.box(pw + 0.1, 2.3, 0.06, x - sn * 0.04, h - 1.55, z - c * 0.04, 0x1d3f7a, ry);
      D.plaque(pw, 2.2, x + sn * 0.0, h - 1.55, z + c * 0.0, ry, pn, 512);
    });
  };
  return api;
})();
