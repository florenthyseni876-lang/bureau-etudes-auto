'use strict';
/* ───────────── Mode « Mécanicien » — CARTE UNIQUE : une seule carte continue du monde, zoom et déplacement libres ─────────────
   La grande carte (touche M) n'a plus d'onglets (monde, centre-ville, régions) : c'est une seule carte de tout le monde, qu'on zoome
   à la molette (autour du pointeur), au pincement des doigts ou avec les boutons + et −, et qu'on déplace en la glissant. Le bouton ◎
   la recentre sur le joueur. À l'ouverture, elle est centrée sur le joueur.
   Le niveau de détail suit le zoom (le dessin lui-même est fait par js/40 drawMap et par MW.mapUnder / MW.mapOver de js/45r) :
     · vue lointaine : régions, autoroutes et nationales, échangeurs ;
     · vue moyenne : noms des routes, lieux (garages, magasins…), biens à vendre ;
     · vue proche : noms des rues de la ville et des régions.
   L'itinéraire de guidage vers le repère est tracé en jaune, sur la carte comme sur la mini-carte (mêmes couleurs, même dessin) : il suit
   les rues de la ville (grille), les nationales et l'autoroute (tracés réels des tronçons de MWRN).

   Compatibilité : MW.setMapView(id) recadre la carte sur un lieu prédéfini ('centre' : la ville sur 600 m, 'monde', ou l'id d'une région).

   ═══ API `MWRM` ═══
   MWRM.view                         vue de la carte {cx, cz, span} (centre et largeur visible en mètres) ; MWRM.MIN / MWRM.MAX bornes du zoom
   MWRM.zoom(f, px, py)              multiplie la largeur visible par f, en gardant fixe le point du canevas (px, py) (centre par défaut)
   MWRM.pan(dx, dy)                  déplace la carte de (dx, dy) pixels du canevas ; MWRM.centrer(x, z) centre la carte sur un point
   MWRM.itineraire(x, z, tx, tz)     points [x, z] de l'itinéraire par la route entre deux points (ville, nationales, autoroute) */
const MWRM = (() => {
  const hyp = Math.hypot, W = MWR.WORLD;
  const api = {};
  api.MIN = 90;
  api.MAX = Math.max(W.x1 - W.x0, W.z1 - W.z0) + 200;
  const view = { id: 'carte', nom: 'Carte', cx: 0, cz: 0, span: 900 };
  api.view = view;

  /* ═══════════ Vue ═══════════ */
  let canvas = null, redraw = null, touche = false;
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const borne = () => {
    view.span = clamp(view.span, api.MIN, api.MAX);
    view.cx = clamp(view.cx, W.x0 - 100, W.x1 + 100);
    view.cz = clamp(view.cz, W.z0 - 100, W.z1 + 100);
  };
  const dessiner = () => { borne(); if (redraw) redraw('carte'); };
  /* pixel du canevas (coordonnées CSS) → point du monde */
  const versMonde = (px, py) => {
    const r = canvas.getBoundingClientRect(), sc = r.width / view.span;
    return [view.cx + (px - r.width / 2) / sc, view.cz + (py - r.height / 2) / sc];
  };
  api.zoom = (f, px, py) => {
    touche = true;
    if (!canvas || px == null) { view.span *= f; dessiner(); return; }
    const avant = versMonde(px, py);
    view.span = clamp(view.span * f, api.MIN, api.MAX);
    const apres = versMonde(px, py);
    view.cx += avant[0] - apres[0];
    view.cz += avant[1] - apres[1];
    dessiner();
  };
  api.pan = (dx, dy) => {
    touche = true;
    const r = canvas ? canvas.getBoundingClientRect() : { width: 600 }, sc = r.width / view.span;
    view.cx -= dx / sc;
    view.cz -= dy / sc;
    dessiner();
  };
  api.centrer = (x, z) => { view.cx = x; view.cz = z; dessiner(); };
  const preset = id => {
    if (id === 'centre' || id === 'ville') return { cx: 0, cz: 0, span: 600 };
    if (id === 'monde') return { cx: (W.x0 + W.x1) / 2, cz: (W.z0 + W.z1) / 2, span: api.MAX };
    const r = MWR.regions.find(q => q.id === id);
    return r ? { cx: r.cx, cz: r.cz, span: Math.max(r.box[2] - r.box[0], r.box[3] - r.box[1]) + 80 } : null;
  };

  /* ═══════════ Interface : boutons, molette, glisser, pincer ═══════════ */
  function brancher() {
    canvas = document.getElementById('mwBig');
    const map = document.getElementById('mwMap'), onglets = document.getElementById('mwMapV');
    if (!canvas || !map || canvas.dataset.carte) return !!canvas;
    canvas.dataset.carte = '1';
    if (onglets) onglets.hidden = true;
    const barre = document.createElement('div');
    barre.className = 'mw-zoom';
    barre.innerHTML = '<button type="button" data-z="moins" aria-label="Dézoomer">−</button><button type="button" data-z="plus" aria-label="Zoomer">+</button>'
      + '<button type="button" data-z="moi" aria-label="Centrer sur moi">◎</button>';
    map.querySelector('.mw-ph').insertBefore(barre, document.getElementById('mwMapX'));
    barre.addEventListener('click', e => {
      const b = e.target.closest('[data-z]');
      if (!b) return;
      if (b.dataset.z === 'plus') api.zoom(1 / 1.5);
      else if (b.dataset.z === 'moins') api.zoom(1.5);
      else { const p = MW.player(); api.centrer(p.x, p.z); }
    });
    const leg = map.querySelector('.mw-leg');
    if (leg) leg.textContent = 'Molette, pincement ou + / − : zoom · glisser : déplacer · ◎ : revenir sur vous · jaune : repère et itinéraire · '
      + 'flèche blanche : vous · point bleu : votre voiture · pastilles vertes : biens à vendre · N = nord';
    canvas.style.touchAction = 'none';
    canvas.style.cursor = 'grab';
    canvas.addEventListener('wheel', e => {
      e.preventDefault();
      const r = canvas.getBoundingClientRect();
      api.zoom(Math.pow(1.0015, e.deltaY), e.clientX - r.left, e.clientY - r.top);
    }, { passive: false });
    const doigts = new Map();
    let pince = 0;
    canvas.addEventListener('pointerdown', e => {
      doigts.set(e.pointerId, { x: e.clientX, y: e.clientY });
      try { canvas.setPointerCapture(e.pointerId); } catch (err) { /* pointeur déjà relâché */ }
      canvas.style.cursor = 'grabbing';
      if (doigts.size === 2) { const [a, b] = [...doigts.values()]; pince = hyp(a.x - b.x, a.y - b.y); }
    });
    canvas.addEventListener('pointermove', e => {
      const d = doigts.get(e.pointerId);
      if (!d) return;
      if (doigts.size === 1) api.pan(e.clientX - d.x, e.clientY - d.y);
      d.x = e.clientX; d.y = e.clientY;
      if (doigts.size === 2) {
        const [a, b] = [...doigts.values()], l = hyp(a.x - b.x, a.y - b.y), r = canvas.getBoundingClientRect();
        if (pince > 0 && l > 0) api.zoom(pince / l, (a.x + b.x) / 2 - r.left, (a.y + b.y) / 2 - r.top);
        pince = l;
      }
    });
    const lacher = e => { doigts.delete(e.pointerId); pince = 0; canvas.style.cursor = 'grab'; };
    canvas.addEventListener('pointerup', lacher);
    canvas.addEventListener('pointercancel', lacher);
    /* à chaque ouverture : centrée sur le joueur (si on ne l'a pas déplacée depuis la dernière fermeture) */
    new MutationObserver(() => {
      if (map.hidden) { touche = false; return; }
      if (!touche) { const p = MW.player(); view.cx = p.x; view.cz = p.z; dessiner(); }
    }).observe(map, { attributes: true, attributeFilter: ['hidden'] });
    return true;
  }

  MW.on('start', () => {
    MW.mapViews = [view];
    MW.mapViewId = 'carte';
    if (!redraw) redraw = MW.setMapView;
    MW.setMapView = id => {
      const p = preset(id);
      if (p) { Object.assign(view, p); touche = true; }
      dessiner();
    };
    const p = MW.player();
    view.cx = p.x; view.cz = p.z;
  });
  let branche = false;
  MW.on('tick', () => { if (!branche) branche = brancher(); });

  /* ═══════════ Itinéraire ═══════════ */
  const RX = [-150, 0, 150], CE = 300;
  const enVille = (x, z) => Math.abs(x) <= CE + 5 && Math.abs(z) <= CE + 5;
  /* point de rue le plus proche (axes x = RX ou z = RZ de la ville) */
  function surRue(x, z) {
    let best = null;
    for (const a of RX) {
      const zz = clamp(z, -CE, CE), d = hyp(x - a, z - zz);
      if (!best || d < best.d) best = { x: a, z: zz, d, v: true, a };
      const xx = clamp(x, -CE, CE), d2 = hyp(x - xx, z - a);
      if (d2 < best.d) best = { x: xx, z: a, d: d2, v: false, a };
    }
    return best;
  }
  /* trajet dans la grille des rues : de A à B (points de rue), par les carrefours (plus court chemin sur 9 carrefours + 2 points) */
  function grille(A, B) {
    const N = [];
    for (const x of RX) for (const z of RX) N.push({ x, z });
    N.push(A, B);
    const ia = N.length - 2, ib = N.length - 1;
    const memeRue = (p, q) => (Math.abs(p.x - q.x) < 0.5 && RX.includes(Math.round(p.x))) || (Math.abs(p.z - q.z) < 0.5 && RX.includes(Math.round(p.z)));
    const dist = N.map(() => 1e9), prev = N.map(() => -1), fait = N.map(() => false);
    dist[ia] = 0;
    for (let k = 0; k < N.length; k++) {
      let u = -1;
      for (let i = 0; i < N.length; i++) if (!fait[i] && (u < 0 || dist[i] < dist[u])) u = i;
      if (u < 0 || dist[u] >= 1e9) break;
      fait[u] = true;
      for (let v = 0; v < N.length; v++) {
        if (v === u || !memeRue(N[u], N[v])) continue;
        const d = dist[u] + hyp(N[u].x - N[v].x, N[u].z - N[v].z);
        if (d < dist[v]) { dist[v] = d; prev[v] = u; }
      }
    }
    const out = [];
    for (let i = ib; i >= 0; i = prev[i]) out.unshift([N[i].x, N[i].z]);
    return out[0] && out[0][0] === A.x && out[0][1] === A.z ? out : [[A.x, A.z], [B.x, B.z]];
  }
  const tronconEntre = (a, b, nom) => {
    let best = null;
    for (const e of MWRN.edges) {
      if (nom && e.name !== nom) continue;
      const p0 = e.P.pts[0], p1 = e.P.pts[e.P.pts.length - 1];
      const d1 = hyp(p0[0] - a.x, p0[1] - a.z) + hyp(p1[0] - b.x, p1[1] - b.z), d2 = hyp(p1[0] - a.x, p1[1] - a.z) + hyp(p0[0] - b.x, p0[1] - b.z);
      const d = Math.min(d1, d2);
      if (d < 140 && (!best || d < best.d)) best = { d, pts: d1 <= d2 ? e.P.pts : e.P.pts.slice().reverse() };
    }
    return best ? best.pts : [[a.x, a.z], [b.x, b.z]];
  };
  api.itineraire = (x, z, tx, tz) => {
    const pts = [[x, z]];
    const r = MWR.route(x, z, tx, tz);
    let cur = { x, z };
    const relier = (a, b, via) => {
      if (enVille(a.x, a.z) && enVille(b.x, b.z)) {
        const A = surRue(a.x, a.z), B = surRue(b.x, b.z);
        pts.push(...grille(A, B));
      } else if (via && via !== 'Centre-ville') pts.push(...tronconEntre(a, b, via));
      pts.push([b.x, b.z]);
    };
    for (const n of r.nodes) { relier(cur, n, n.via); cur = n; }
    relier(cur, { x: tx, z: tz });
    return pts;
  };

  /* tracé sur la carte et la mini-carte : appelé par MW.mapOver (js/45r) avant le joueur et le repère */
  let cache = { k: '', pts: null, t: 0 };
  api.dessiner = c => {
    const S = MW.S, m = S && S.marker;
    if (!m) return;
    const z = typeof m === 'string' ? MW.zone(m) : null, cible = z ? z.porte : (typeof m.x === 'number' ? m : null);
    if (!cible) return;
    const p = MW.player(), k = Math.round(p.x / 15) + ',' + Math.round(p.z / 15) + '>' + Math.round(cible.x) + ',' + Math.round(cible.z);
    if (k !== cache.k || performance.now() - cache.t > 4000) cache = { k, pts: api.itineraire(p.x, p.z, cible.x, cible.z), t: performance.now() };
    const { x, X, Y, sc, mini } = c;
    x.save();
    x.lineJoin = 'round'; x.lineCap = 'round';
    const kz = Math.min(1, sc * 2), traits = [[mini ? 5 : Math.max(6, 9 * kz), 'rgba(10,20,35,.55)'], [mini ? 3 : Math.max(3.5, 5 * kz), '#ffc820']];
    for (const [w, col] of traits) {
      x.strokeStyle = col; x.lineWidth = w;
      x.beginPath();
      cache.pts.forEach((q, i) => { if (i) x.lineTo(X(q[0]), Y(q[1])); else x.moveTo(X(q[0]), Y(q[1])); });
      x.stroke();
    }
    x.restore();
  };
  window.__mwrm = api;
  return api;
})();
