'use strict';
/* ───────────── Mode « Mécanicien » — RÉGIONS : registre, chargement progressif, routes, limitations, carte, guidage ─────────────
   Le monde est une grande carte : le CENTRE-VILLE (js/40, 45b, 45c) et quatre régions reliées par une autoroute et des nationales :
     · Port-Neuf (est, zone industrielle et portuaire)          js/45r1-meca-region-port.js
     · Les Pins (sud, banlieue pavillonnaire, centre commercial) js/45r2-meca-region-banlieue.js
     · Valcombe (ouest, village et campagne)                     js/45r3-meca-region-campagne.js
     · Corniche du Mistral (nord-est, montagne et côte)          js/45r4-meca-region-montagne.js
   L'autoroute (A1 sud, A2 est, A3 ouest, A4 nord-est) et les nationales RN1 à RN5 sont décrites dans js/45ra-meca-autoroute.js.

   Performance : rien n'est construit au démarrage. Chaque UNITÉ (région, tronçon de route de 260 m, giratoire) est préparée quand le joueur
   s'en approche (à moins de 620 m), en TRANCHES de quelques millisecondes réparties sur plusieurs images (générateur : chaque `yield`
   termine une tranche). Une unité prête est affichée seulement dans la portée du brouillard, masquée au-delà. Les colliders des unités
   proches sont ajoutés à MW.walls et retirés quand elles s'éloignent. Le brouillard s'allonge sur autoroute et en campagne.
   Une unité terminée passe par une FUSION finale (une tranche par groupe) : ses maillages de même couche, même matière et même case de
   130 m sont réunis, si bien que les « yield 'flush' » d'une grande région ne multiplient plus les appels de dessin.
   La grande carte est une carte unique zoomable (js/45rm) ; ce module dessine son fond (MW.mapUnder) et ses noms (MW.mapOver), dont les
   noms des rues des régions en vue proche et l'itinéraire de guidage (MWRM.dessiner).

   ═══ API `MWR` (aussi `window.__mwr`) ═══
   MWR.WORLD                    {x0, x1, z0, z1} limites du monde (m)
   MWR.regions                  [{id, nom, court, box:[x0,z0,x1,z1], cx, cz, col, spawn:{x,z,ry}, fogK, limit}] : 'centre', 'port', 'banlieue',
   'campagne', 'montagne'
   MWR.regionAt(x, z)           région contenant le point ({id:'route', nom:'En route'} hors de toute région)
   MWR.roads                    tous les tronçons : {id, name, cls ('autoroute'|'nationale'|'dep'|'rue'|'chemin'|'bretelle'), limit (km/h), P
   (chemin), len, region}
   MWR.roadAt(x, z)             route sous le point : {edge, s, o, half, cls, name, limit} ou null
   MWR.limitAt(x, z)            limitation de vitesse (km/h) de la route sous le point ; en ville 50 ; null si hors route
   MWR.lanes                    voies de circulation (voir js/45rn) ; MWR.walks : réseaux piétons par région
   MWR.route(x, z, tx, tz)      itinéraire par la route : {nodes:[{x, z, nom}], total (m), via (texte)} ; MWR.nextStep(...) prochaine étape
   MWR.addRegion(def) / MWR.addUnit(def)   enregistrement (voir « Recette : ajouter une région » dans docs/ARCHITECTURE.md) ;
                                def.build = function*(U) { … yield … } ; U.col(x, z, w, d) ajoute un collider ; U.flush() ferme une tranche
   MWR.ensure(x, z, sync)       prépare les unités autour d'un point (sync = true : tout de suite, pour les tests) ; MWR.buildAll() construit tout
   MWR.ready()                  vrai quand plus rien n'est en préparation près du joueur ; MWR.stats() {units, built, building, maxSliceMs, walls}
   MWR.teleport(id)             téléporte le joueur au point d'arrivée d'une région ou d'un lieu de MWR.spots (administrateur, tests)
   MWR.spots                    [{id, nom, x, z, ry}] échangeurs, aire de repos et péage
   MWR.vmFactor()               multiplicateur selon la route (autoroute 1,7 ; nationale 1,3 ; ville 1) ; plus lu par js/40 (vitesse maxi réelle : js/40m)
   MWR.limitText()              « · limite 130 » affiché près du compteur */
const MWR = (() => {
  const T = THREE, D = MWD, PI = Math.PI, hyp = Math.hypot;
  const api = { WORLD: { x0: -1790, x1: 2280, z0: -1740, z1: 1830 }, regions: [], units: [], walks: [] };
  const LOAD = 620, SLICE_MS = 5;
  const FOG = { basse: [28, 150], moyenne: [50, 250], haute: [60, 330] };   /* mêmes valeurs que MWD.setQuality */
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

  /* ═══════════ Régions ═══════════ */
  api.regions.push({ id: 'centre', nom: 'Centre-ville', court: 'Centre-ville', box: [-310, -310, 310, 310], cx: 0, cz: 0, col: '#6f9a4a', fogK: 1, limit: 50,
    spawn: { x: 0, z: 40, ry: 0 } });
  api.addRegion = def => {
    const r = Object.assign({ fogK: 1.1, limit: 50, col: '#7a9a5a' }, def);
    r.cx = (r.box[0] + r.box[2]) / 2; r.cz = (r.box[1] + r.box[3]) / 2;
    api.regions.push(r);
    if (def.build) api.addUnit({ id: 'reg-' + r.id, box: r.box, region: r.id, build: def.build, big: true });
    return r;
  };
  api.regionAt = (x, z) => {
    for (const r of api.regions) if (x >= r.box[0] && x <= r.box[2] && z >= r.box[1] && z <= r.box[3]) return r;
    return ROUTE;
  };
  const ROUTE = { id: 'route', nom: 'En route', court: 'En route', box: [0, 0, 0, 0], fogK: 1.25, limit: 80 };

  /* ═══════════ Unités : construction par tranches ═══════════ */
  const queue = [];
  let sliceMax = 0, sliceAcc = 0;
  api.addUnit = def => {
    const U = Object.assign({ state: 'idle', walls: [], root: null, active: false, shown: false }, def);
    U.box = def.box;
    U.col = (x, z, w, d) => { U.walls.push([x - w / 2, z - d / 2, x + w / 2, z + d / 2]); };
    U.colBox = (x0, z0, x1, z1) => { U.walls.push([x0, z0, x1, z1]); };
    /* ferme une tranche : les lots fusionnés du décor deviennent des maillages rattachés à l'unité */
    U.flush = () => {
      const g = D.finish();
      for (const k of ['core', 'detail', 'far']) {
        g[k].name = 'reg-' + U.id + '-' + k;
        if (g[k].children.length) U.root.add(g[k]);
      }
    };
    api.units.push(U);
    return U;
  };
  const distBox = (b, x, z) => hyp(Math.max(b[0] - x, 0, x - b[2]), Math.max(b[1] - z, 0, z - b[3]));
  function start(U) {
    U.state = 'building';
    U.root = new T.Group();
    U.root.name = 'reg-' + U.id;
    U.root.visible = false;
    MW.scene.add(U.root);
    U.gen = (function* () { yield* U.build(U); yield 'flush'; yield* fuse(U); })();
    queue.push(U);
  }
  /* Fusion finale d'une unité : chaque « yield 'flush' » a produit ses propres maillages (un par matière) ; une fois l'unité prête, on réunit
     ceux de même couche, même matière et même case de 130 m en un seul maillage, un groupe par tranche. Sans cela une région bâtie en vingt
     tranches coûtait vingt fois plus d'appels de dessin (Les Pins : plus de 400 en qualité haute). */
  const FUSE_CELL = 130;
  function fuseGeos(list) {
    let nv = 0, ni = 0;
    for (const m of list) { nv += m.geometry.attributes.position.count; ni += m.geometry.index.count; }
    const P = new Float32Array(nv * 3), N = new Float32Array(nv * 3), Uv = new Float32Array(nv * 2), C = new Float32Array(nv * 3);
    const I = nv > 65535 ? new Uint32Array(ni) : new Uint16Array(ni);
    let ov = 0, oi = 0;
    for (const m of list) {
      const g = m.geometry, a = g.attributes, n = a.position.count, ix = g.index.array;
      P.set(a.position.array, ov * 3); N.set(a.normal.array, ov * 3); Uv.set(a.uv.array, ov * 2); C.set(a.color.array, ov * 3);
      for (let i = 0; i < ix.length; i++) I[oi + i] = ix[i] + ov;
      ov += n; oi += ix.length;
      g.dispose();
    }
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.BufferAttribute(P, 3)); g.setAttribute('normal', new T.BufferAttribute(N, 3));
    g.setAttribute('uv', new T.BufferAttribute(Uv, 2)); g.setAttribute('color', new T.BufferAttribute(C, 3));
    g.setIndex(new T.BufferAttribute(I, 1));
    D.sphere(g);   // boucle directe : computeBoundingSphere de r170 est lent sur les gros lots
    return g;
  }
  function* fuse(U) {
    const keep = {}, sets = new Map();
    for (const grp of U.root.children.slice()) {
      const lay = (grp.name.match(/-(core|detail|far)$/) || [])[1];
      if (!lay) continue;
      if (!keep[lay]) keep[lay] = grp;
      for (const m of grp.children) {
        const g = m.geometry;
        if (!m.isMesh || m.isInstancedMesh || !g.index || !g.attributes.uv || !g.attributes.color || !g.boundingSphere) continue;
        const c = g.boundingSphere.center;
        const k = lay + '|' + m.material.uuid + '|' + m.castShadow + '|' + m.receiveShadow + '|' + m.renderOrder + '|'
          + Math.floor(c.x / FUSE_CELL) + ',' + Math.floor(c.z / FUSE_CELL);
        if (!sets.has(k)) sets.set(k, { lay, list: [] });
        sets.get(k).list.push(m);
      }
    }
    for (const { lay, list } of sets.values()) {
      if (list.length < 2) continue;
      const m0 = list[0], m = new T.Mesh(fuseGeos(list), m0.material);
      m.name = m0.name; m.castShadow = m0.castShadow; m.receiveShadow = m0.receiveShadow; m.renderOrder = m0.renderOrder;
      for (const o of list) o.parent.remove(o);
      keep[lay].add(m);
      yield;
    }
    for (const grp of U.root.children.slice()) if (/-(core|detail|far)$/.test(grp.name) && !grp.children.length) U.root.remove(grp);
  }
  /* avance la file de construction pendant au plus `ms` millisecondes ; renvoie vrai s'il reste du travail */
  function pump(ms) {
    const t0 = performance.now();
    while (queue.length) {
      const U = queue[0];
      let r;
      try { r = U.gen.next(); if (r.done || r.value === 'flush') U.flush(); } catch (e) { console.error('Région ' + U.id + ' : ' + (e && e.stack
          ? e.stack : e)); U.state = 'ready'; queue.shift(); continue; }
      if (r.done && !U.prepare && D.prepareSteps) {
        /* avant de montrer l'unité : programmes compilés et textures envoyées par tranches (sinon la première image qui la dessine
           compile et envoie tout d'un coup, plus de 100 ms avec three.js r170) */
        U.root.updateMatrixWorld(true);
        D.fix(U.root);
        U.prepare = true;
        U.gen = D.prepareSteps(U.root, 0, 1);
        continue;
      }
      if (r.done) {
        U.state = 'ready';
        queue.shift();
        U.root.updateMatrixWorld(true);
        D.fix(U.root);
      }
      if (performance.now() - t0 >= ms) break;
      /* une étape annoncée lourde (envoi d'une texture : {lourd: true}, voir MWD.prepareSteps) commence une nouvelle tranche */
      if (r.value && r.value.lourd) break;
    }
    const dt = performance.now() - t0;
    if (dt > sliceMax) sliceMax = dt;
    return queue.length > 0;
  }
  let walkNextMs = 0;
  /* choisit les unités à démarrer selon la distance au joueur, puis fait avancer la file */
  function schedule(px, pz, sync) {
    const need = [];
    /* portée de préparation : 620 m au plus, mais pas beaucoup plus loin que le brouillard (en qualité basse on ne voit qu'à 150 m :
       inutile de préparer la campagne à 600 m, ce travail pesait sur chaque image en ville) */
    const fg = MW.scene && MW.scene.fog, L = Math.min(LOAD, (fg ? fg.far : farD) + 220);
    for (const U of api.units) if (U.state === 'idle') {
      const d = distBox(U.box, px, pz);
      if (d < (U.big ? L + 80 : L)) need.push([d, U]);
    }
    need.sort((a, b) => a[0] - b[0]);
    for (const [, U] of need) start(U);
    /* ce qui est encore loin (au-delà du brouillard) se prépare plus lentement : 2 ms par image au lieu de 5 */
    const proche = queue.length && distBox(queue[0].box, px, pz) < (fg ? fg.far : farD);
    if (sync) while (pump(1e9)); else pump(proche ? SLICE_MS : 2);
  }
  api.ensure = (x, z, sync) => schedule(x, z, !!sync);
  api.buildAll = () => { for (const U of api.units) if (U.state === 'idle') start(U); while (pump(1e9)); updateUnits(MW.player().x, MW.player().z, true); };
  api.ready = () => !queue.length;

  /* visibilité et colliders des unités prêtes */
  let farD = 330;
  function updateUnits(px, pz, all) {
    for (const U of api.units) {
      if (U.state !== 'ready' && U.state !== 'building') continue;
      const d = distBox(U.box, px, pz);
      let vis = U.state === 'ready' && (all || d < farD + 90);
      /* le sol du monde est inutile dans la ville (son propre sol de 1 400 m couvre toute la vue) : un appel de dessin de moins */
      if (U.cityHidden && !all && Math.abs(px) < 340 && Math.abs(pz) < 340) vis = false;
      if (U.root && U.root.visible !== vis) U.root.visible = vis;
      const act = U.state === 'ready' && d < 260;
      if (act && !U.active) { U.active = true; for (const w of U.walls) { w._reg = U.id; MW.walls.push(w); } if (U.walls.length) MW.walls.length; }
      else if (!act && U.active && d > 340) {
        U.active = false;
        for (let i = MW.walls.length - 1; i >= 0; i--) if (MW.walls[i]._reg === U.id) MW.walls.splice(i, 1);
      }
    }
  }

  /* petits détails (haies, mobilier) : lots masqués au-delà d'un rayon qui dépend de la qualité, comme dans la ville (js/45) */
  let detN = 0;
  function updateDetails(px, pz) {
    if ((detN = (detN + 1) % 6) !== 0) return;
    const lv = (D.Q && D.Q.level) || 'moyenne', R = lv === 'haute' ? 190 : lv === 'moyenne' ? 130 : 0;
    for (const U of api.units) {
      if (U.state !== 'ready' || !U.root.visible) continue;
      for (const g of U.root.children) {
        if (!/-detail$/.test(g.name)) continue;
        for (const m of g.children) {
          if (!m.isMesh) continue;
          const bs = m.geometry.boundingSphere;
          if (!bs || !R) { m.visible = !!bs && !!R; continue; }
          const dx = Math.max(0, Math.abs(bs.center.x - px) - bs.radius), dz = Math.max(0, Math.abs(bs.center.z - pz) - bs.radius);
          m.visible = dx * dx + dz * dz < R * R;
        }
      }
    }
  }

  /* ═══════════ Routes : requêtes ═══════════ */
  api.roads = MWRN.edges;
  api.lanes = MWRN.lanes;
  api.roadAt = (x, z) => {
    const q = MWRN.nearest(x, z, 1.5);
    if (!q) return null;
    return { edge: q.edge, s: q.s, o: q.o, half: q.half, cls: q.cls, name: q.edge ? q.edge.name : 'Giratoire', limit: q.edge ? q.edge.limit : 30, hub: q.hub };
  };
  api.limitAt = (x, z) => {
    const r = api.regionAt(x, z), q = MWRN.nearest(x, z, 1.5);
    if (q) return q.edge ? q.edge.limit : 30;
    return r.id === 'centre' ? 50 : null;
  };

  /* ═══════════ Conduite, brouillard, affichage ═══════════ */
  let cur = ROUTE, vmF = 1, fogK = 1, camFar = 0, limitTxt = '', roadT = 0;
  api.vmFactor = () => vmF;
  api.limitText = () => limitTxt;
  const FACT = { autoroute: 1.7, nationale: 1.3, dep: 1.2, bretelle: 1.2, anneau: 1, rue: 1, chemin: 1 };
  function tickRoad(dt, p) {
    roadT -= dt;
    if (roadT > 0) return;
    roadT = 0.25;
    cur = api.regionAt(p.x, p.z);
    const q = MWRN.nearest(p.x, p.z, 1);
    const lim = q ? (q.edge ? q.edge.limit : 30) : (cur.id === 'centre' ? 50 : null);
    const f = q ? (FACT[q.cls] || 1) : 1;
    vmF += clamp(f - vmF, -0.15, 0.15);   /* la vitesse maxi change progressivement (pas de saut quand on entre sur l'autoroute) */
    vmF = Math.round(vmF * 20) / 20;
    limitTxt = lim ? ' · limite ' + lim : '';
    if (p.inCar && lim) api.over = Math.abs(MW.playerCar().speed) * 3.6 > lim + 8;
  }
  function tickFog(dt, p) {
    const lv = (D.Q && D.Q.level) || 'moyenne', base = FOG[lv] || FOG.moyenne;
    const open = lv === 'basse' ? 1 : (cur.id === 'route' ? 1.25 : cur.fogK);
    fogK += (open - fogK) * Math.min(1, dt * 0.6);
    const sc = MW.scene, fg = sc.fog;
    if (!fg) return;
    fg.near = base[0] * fogK; fg.far = base[1] * fogK;
    farD = fg.far;
    const far = fg.far + 25;
    if (Math.abs(MW.cam.far - far) > 4) { MW.cam.far = far; MW.cam.updateProjectionMatrix(); camFar = far; }
  }

  /* ═══════════ Boucle ═══════════ */
  let lastPos = null;
  MW.on('tick', dt => {
    if (!MW.isOpen() || !MW.S) return;
    const p = MW.player();
    if (!MW.decor || !MWD.groups || !MWD.groups()) return;   /* le décor de la ville doit exister (D.H) */
    schedule(p.x, p.z, false);
    updateUnits(p.x, p.z, false);
    updateDetails(p.x, p.z);
    tickRoad(dt, p);
    tickFog(dt, p);
    if (api.on) api.on(p);
  });

  /* ═══════════ Limites du monde, carte, guidage ═══════════ */
  MW.setBounds(api.WORLD);
  MW.vmFactor = api.vmFactor; MW.limitText = api.limitText;
  MW.miniSpan = () => (cur.id === 'centre' ? 200 : 300);

  /* cadrages prédéfinis (monde, ville, régions) : js/45rm les remplace par sa vue unique et s'en sert pour MW.setMapView(id) */
  api.mapViewsInit = () => {
    const W = api.WORLD, span = Math.max(W.x1 - W.x0, W.z1 - W.z0) + 60;
    const vs = [{ id: 'monde', nom: 'Monde', cx: (W.x0 + W.x1) / 2, cz: (W.z0 + W.z1) / 2, span }];
    /* centre-ville : 600 m, la carte d'origine de la ville */
    for (const r of api.regions) {
      const span = r.id === 'centre' ? 600 : Math.max(r.box[2] - r.box[0], r.box[3] - r.box[1]) + 80;
      vs.push({ id: r.id, nom: r.court, cx: r.cx, cz: r.cz, span });
    }
    MW.mapViews = vs;
    MW.mapViewId = 'monde';
  };

  /* dessin des cartes : fond (terrains, mer, routes) puis noms */
  MW.mapUnder = c => {
    const { x, X, Y, sc, W, H, mini } = c;
    const vis = (a, b, cx2, cz2) => X(cx2 + a) > -50 && X(cx2 - a) < W + 50 && Y(cz2 + b) > -50 && Y(cz2 - b) < H + 50;
    for (const r of api.regions) {
      if (r.id === 'centre' || !r.mapPolys) continue;
      for (const pg of r.mapPolys) {
        x.fillStyle = pg.col;
        x.beginPath();
        pg.pts.forEach((q, i) => { if (i) x.lineTo(X(q[0]), Y(q[1])); else x.moveTo(X(q[0]), Y(q[1])); });
        x.closePath(); x.fill();
      }
    }
    x.lineCap = 'round'; x.lineJoin = 'round';
    const draw = (e, w, col) => {
      if (e.box[2] < c.cx - W / sc / 2 || e.box[0] > c.cx + W / sc / 2 || e.box[3] < c.cz - H / sc / 2 || e.box[1] > c.cz + H / sc / 2) return;
      x.strokeStyle = col; x.lineWidth = Math.max(1, w * sc);
      x.beginPath();
      e.P.pts.forEach((q, i) => { if (i) x.lineTo(X(q[0]), Y(q[1])); else x.moveTo(X(q[0]), Y(q[1])); });
      x.stroke();
    };
    const min = v => (mini ? v : Math.max(v, mini ? 0 : 0));
    for (const e of api.roads) if (e.cls === 'rue' || e.cls === 'chemin') draw(e, e.cls === 'rue' ? 11 : 3, e.cls === 'rue' ? '#d9d6cc' : '#c9b48a');
    for (const e of api.roads) if (e.cls === 'dep' || e.cls === 'bretelle') draw(e, 8, '#e8e4d0');
    for (const e of api.roads) if (e.cls === 'nationale') { draw(e, 12, '#3a3a3a'); draw(e, 8, '#f2d65a'); }
    for (const e of api.roads) if (e.cls === 'autoroute') { draw(e, Math.max(30, 4 / sc), '#10233d'); draw(e, Math.max(22, 3 / sc), '#ff8a1c'); }
    for (const h of MWRN.hubs) {
      x.fillStyle = '#4a4d52'; x.beginPath(); x.arc(X(h.cx), Y(h.cz), Math.max(3, h.Ro * sc), 0, 7); x.fill();
    }
    min(0);
  };
  MW.mapOver = c => {
    const { x, X, Y, sc, W, H, mini, fs } = c;
    if (typeof MWRM !== 'undefined') MWRM.dessiner(c);   /* itinéraire de guidage (carte unique, js/45rm) */
    if (mini) return;
    /* vue proche : noms des rues et des routes des régions, le long de leur tracé */
    if (sc >= 0.9) {
      x.save(); x.textAlign = 'center'; x.textBaseline = 'middle'; x.font = 'bold ' + Math.max(9, Math.round(fs * 0.8)) + 'px sans-serif';
      for (const e of api.roads) {
        if (e.cls !== 'rue' && e.cls !== 'dep' && e.cls !== 'chemin') continue;
        const q = e.P.at(e.len / 2), px = X(q.x), py = Y(q.z);
        if (px < 30 || px > W - 30 || py < 20 || py > H - 20 || e.len * sc < x.measureText(e.name).width + 10) continue;
        let a = Math.atan2(q.tz, q.tx);
        if (a > Math.PI / 2) a -= Math.PI; else if (a < -Math.PI / 2) a += Math.PI;
        x.save(); x.translate(px, py); x.rotate(a);
        x.lineWidth = 3; x.strokeStyle = 'rgba(10,20,35,.85)'; x.strokeText(e.name, 0, 0); x.fillStyle = '#f4f1d8'; x.fillText(e.name, 0, 0);
        x.restore();
      }
      x.restore();
    }
    x.save(); x.textAlign = 'center'; x.textBaseline = 'middle';
    const lab = (t, px, py, f, col) => {
      x.font = 'bold ' + f + 'px sans-serif'; x.lineWidth = 4; x.strokeStyle = 'rgba(10,20,35,.9)'; x.strokeText(t, px, py); x.fillStyle = col;
          x.fillText(t, px, py);
    };
    const world = sc < 0.6;
    if (world) {
      for (const r of api.regions) lab(r.nom, X(r.cx), Y(r.cz), Math.round(fs * 1.5), '#fff');
    }
    for (const e of api.roads) if ((e.cls === 'autoroute' || e.cls === 'nationale') && e.len > 250 && e.label !== false) {
      const q = e.P.at(e.len / 2), px = X(q.x), py = Y(q.z);
      if (px < 20 || px > W - 20 || py < 20 || py > H - 20) continue;
      lab(e.name.replace(/ .*/, '') === 'Autoroute' ? e.name : e.name, px, py, Math.max(9, Math.round(fs * (world ? 0.9 : 1.1))),
          e.cls === 'autoroute' ? '#ffb347' : '#f2e08a');
    }
    for (const h of MWRN.hubs) if (h.nom) { const px = X(h.cx), py = Y(h.cz); if (px > 10 && px < W - 10 && py > 10 && py < H - 10 && (!world
        || sc > 0.2)) lab(h.nom, px, py - h.Ro * sc - 8, Math.max(9, Math.round(fs * 0.85)), '#cfe8ff'); }
    x.restore();
  };

  /* ═══════════ Itinéraire par la route (guidage entre régions) ═══════════ */
  const NAV = { nodes: [], edges: [] };
  api.navNode = (id, x, z, nom) => { NAV.nodes.push({ id, x, z, nom, adj: [] }); return NAV.nodes.length - 1; };
  api.navLink = (a, b, nom, len) => {
    const A = typeof a === 'string' ? NAV.nodes.findIndex(n => n.id === a) : a, B = typeof b === 'string' ? NAV.nodes.findIndex(n => n.id === b) : b;
    if (A < 0 || B < 0) return;
    const l = len || hyp(NAV.nodes[A].x - NAV.nodes[B].x, NAV.nodes[A].z - NAV.nodes[B].z);
    NAV.nodes[A].adj.push({ to: B, len: l, nom }); NAV.nodes[B].adj.push({ to: A, len: l, nom });
  };
  /* plus court chemin : le départ et l'arrivée se rattachent à tous les nœuds par la ligne droite (pénalisée, pour préférer la route) */
  api.route = (x, z, tx, tz) => {
    const N = NAV.nodes, n = N.length, direct = hyp(tx - x, tz - z);
    if (!n) return { nodes: [], total: direct, via: '' };
    const rs = api.regionAt(x, z).id, rt = api.regionAt(tx, tz).id;
    if (rs === rt && rs !== 'route') return { nodes: [], total: direct, via: '' };
    const dist = new Array(n).fill(1e12), prev = new Array(n).fill(-1), done = new Array(n).fill(false), how = new Array(n).fill('');
    for (let i = 0; i < n; i++) { dist[i] = hyp(N[i].x - x, N[i].z - z) * 1.6; }
    for (let k = 0; k < n; k++) {
      let u = -1;
      for (let i = 0; i < n; i++) if (!done[i] && (u < 0 || dist[i] < dist[u])) u = i;
      done[u] = true;
      for (const e of N[u].adj) if (dist[u] + e.len < dist[e.to]) { dist[e.to] = dist[u] + e.len; prev[e.to] = u; how[e.to] = e.nom; }
    }
    let best = -1, bd = 1e12;
    for (let i = 0; i < n; i++) { const d = dist[i] + hyp(N[i].x - tx, N[i].z - tz) * 1.6; if (d < bd) { bd = d; best = i; } }
    if (bd >= direct * 1.6) return { nodes: [], total: direct, via: '' };
    const out = [];
    for (let i = best; i >= 0; i = prev[i]) out.unshift({ x: N[i].x, z: N[i].z, nom: N[i].nom, via: how[i] });
    let tot = hyp(out[0].x - x, out[0].z - z);
    for (let i = 1; i < out.length; i++) tot += hyp(out[i].x - out[i - 1].x, out[i].z - out[i - 1].z) * 1.05;
    tot += hyp(tx - out[out.length - 1].x, tz - out[out.length - 1].z);
    return { nodes: out, total: tot, via: '' };
  };
  /* étape suivante pour la flèche de guidage : le premier nœud encore à plus de 45 m */
  MW.guideHook = (x, z, tx, tz) => {
    const r = api.route(x, z, tx, tz);
    if (!r.nodes.length) return null;
    let k = 0;
    while (k < r.nodes.length - 1 && hyp(r.nodes[k].x - x, r.nodes[k].z - z) < 45) k++;
    const n = r.nodes[k];
    if (k === r.nodes.length - 1 && hyp(n.x - x, n.z - z) < 45) return { x: tx, z: tz, total: r.total, via: '' };
    return { x: n.x, z: n.z, total: r.total, via: (n.via || 'Route') + ' → ' + n.nom };
  };
  api.nextStep = MW.guideHook;

  /* ═══════════ Téléportation, arrivée, début de partie ═══════════ */
  api.spots = [];   /* points d'arrivée supplémentaires : {id, nom, x, z, ry} (échangeurs, aire de repos, péage), ajoutés par js/45ra */
  api.teleport = id => {
    const r = api.regions.find(q => q.id === id) || api.spots.find(q => q.id === id);
    if (!r) return false;
    const s = r.spawn || (r.cx != null ? { x: r.cx, z: r.cz, ry: 0 } : r);   /* un lieu de MWR.spots porte directement x, z, ry */
    api.ensure(s.x, s.z, false);
    MW.teleport(s.x, s.z, s.ry || 0, 0);
    return true;
  };
  MW.on('start', () => { MW.setBounds(api.WORLD); api.mapViewsInit(); });
  api.stats = () => ({
    units: api.units.length, built: api.units.filter(u => u.state === 'ready').length, building: queue.length, maxSliceMs: +sliceMax.toFixed(1),
    walls: MW.walls.length, region: cur.id,
  });
  api.resetSlice = () => { sliceMax = 0; };
  window.__mwr = api;
  return api;
})();
