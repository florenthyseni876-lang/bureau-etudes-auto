'use strict';
/* ──────── Mode « Mécanicien » — CONCESSIONS 3D : bâtiments, voitures exposées, vendeur, carte et guidage ────────
   Dessine les concessions du registre de js/42d (MWDEAL) et déclare leurs lieux (zones de la carte) :
     · centre-ville, Avenue Centrale : Renault Dacia (concess_rd) et Peugeot Citroën (concess_pc) ;
     · Les Pins : Volkswagen Audi (concess2, dans le lotissement) et BMW Mercedes (concess_bm, à l'entrée de la zone commerciale) ;
     · Valcombe : garage d'occasions de campagne (concess_val), le long de la D45 au sud du village ;
     · le long de la RN4, en vue de l'autoroute A1 : Alpine Porsche (concess_sp).
   La concession d'origine « Occasions du Marché » (concess) reste dessinée par js/45c ; son parking d'occasions passe par MWK.places.

   Une concession « vitrine » occupe un terrain (la zone) : hall vitré au fond (grandes vitrines, bandeau d'enseigne au nom des marques,
   sans logo), atelier des occasions à côté, parking d'exposition devant (voitures neuves face à la rue), places des occasions avec
   leurs lignes, place de livraison, drapeaux et totem au bord de la rue, vendeur debout devant l'entrée. Le garage de campagne est une
   petite maison de village avec une cour de gravier, des fanions et une enseigne peinte.

   Performance : tout est fusionné dans les lots du décor (js/45) ; les voitures neuves d'une concession forment UN groupe (un appel de
   dessin), cuit une voiture par tranche ; chaque occasion est un petit groupe (retiré quand elle est vendue). En ville, les bâtiments
   sont construits au chargement dans les lots de la ville et les voitures sont cuites après le premier rendu (MWD.differer) ; dans les
   régions, chaque concession est une unité de js/45r préparée par tranches quand le joueur approche. Le parking des occasions suit le
   stock du jour (événement 'dealStock' de js/42d) : une voiture changée par image.

   ═══ API `MWK` (aussi `window.__mwk`) ═══
   MWK.LOTS                      terrains [{id, region, x, z, W (le long de la rue), Dp (profondeur), side (côté de la rue), style}]
   MWK.lot(id)                   un terrain, avec ses repères calculés : porte, livraison, vendeur (coordonnées monde)
   MWK.places(cid, places, o)    parking d'occasions d'une concession : places [{x, z, ry}] ; o = {col(x, z, w, d), U (unité) ou null} ;
                                 renvoie une fonction de cuisson par place (à appeler une par tranche) ; ensuite suivi automatique du stock
   MWK.etat(cid)                 {construit, neuves (voitures du groupe des neuves), occasions (voitures posées), places, vendeur} (tests)
   MWK.dessinerIcone(ctx, x, y, r, couleur)   pictogramme de concession (carte, mini-carte, liste de guidage) */
const MWK = (() => {
  const D = MWD, T = THREE, PI = Math.PI, hyp = Math.hypot;
  const api = {};
  const hex = s => parseInt(String(s).replace('#', ''), 16);
  const prixTxt = v => (typeof nf === 'function' ? nf(v) : String(Math.round(v))) + ' €';   /* prix exact sur les étiquettes */

  /* ═══════════ 1. Terrains ═══════════ */
  /* side : côté de la rue (la porte du terrain y donne) ; W : largeur le long de la rue ; Dp : profondeur */
  const LOTS = [
    { id: 'concess_rd', region: 'centre', x: -27, z: -85, W: 44, Dp: 33, side: 'E', style: 'vitrine' },
    { id: 'concess_pc', region: 'centre', x: 27, z: 78, W: 44, Dp: 33, side: 'W', style: 'vitrine' },
    { id: 'concess2', region: 'banlieue', x: -95, z: 1474, W: 44, Dp: 34, side: 'N', style: 'vitrine' },
    { id: 'concess_bm', region: 'banlieue', x: 40, z: 1215, W: 44, Dp: 33, side: 'W', style: 'vitrine' },
    { id: 'concess_val', region: 'campagne', x: -1447, z: 500, W: 32, Dp: 28, side: 'E', style: 'campagne' },
    { id: 'concess_sp', region: null, x: -121.5, z: 798, W: 44, Dp: 33, side: 'W', style: 'vitrine' },
  ];
  api.LOTS = LOTS;
  const SIDES = { N: [0, 1], S: [0, -1], E: [-1, 0], W: [1, 0] };   /* vers l'intérieur du terrain (comme js/40 makeZone) */

  /* repère local d'un terrain : origine au milieu du bord de rue, +z local vers le fond, +x local le long de la rue */
  function repere(L) {
    const n = SIDES[L.side], ry = Math.atan2(n[0], n[1]), C = Math.cos(ry), S = Math.sin(ry);
    const fx = L.x - n[0] * L.Dp / 2, fz = L.z - n[1] * L.Dp / 2;
    const w = (lx, lz) => [fx + lx * C + lz * S, fz - lx * S + lz * C];
    return { ry, C, S, fx, fz, w, out: ry + PI };
  }
  /* plan d'une concession vitrine (coordonnées locales) */
  function plan(L) {
    if (L.style === 'campagne') {
      const bx0 = -L.W / 2 + 1, bx1 = bx0 + 12, bz0 = L.Dp - 10, bz1 = L.Dp - 1;
      return { bx0, bx1, bz0, bz1, porte: [(bx0 + bx1) / 2, bz0], livraison: [L.W / 2 - 4.5, 12.5], vendeur: [(bx0 + bx1) / 2 + 2.4, bz0 - 1.4] };
    }
    const Bd = 15, zb0 = L.Dp - Bd - 1, zb1 = L.Dp - 1, Sw = Math.round(L.W * 0.6), sx0 = -L.W / 2 + 1, sx1 = sx0 + Sw, ax1 = L.W / 2 - 1;
    const pl = { Bd, zb0, zb1, Sw, sx0, sx1, ax0: sx1, ax1, Hs: 6.6, Ha: 5 };
    pl.porte = [(sx0 + sx1) / 2, zb0];
    pl.livraison = [sx1 - 3.2, zb0 - 4.4];
    pl.vendeur = [(sx0 + sx1) / 2 + 2.3, zb0 - 1.2];
    return pl;
  }
  /* zones de la carte : le terrain entier (les bâtiments de la ville l'évitent) ; la porte est celle du hall */
  const byId = {};
  for (const L of LOTS) {
    byId[L.id] = L;
    const c = MWDEAL.get(L.id), ew = L.side === 'E' || L.side === 'W';
    const z = MW.addZone({ id: L.id, nom: c.nom, court: c.court, type: 'occasion', x: L.x, z: L.z, w: ew ? L.Dp : L.W, d: ew ? L.W : L.Dp, side: L.side,
      H: 6.6, wall: 0xe8e8e4, roof: 0x3a3d42, sign: hex(c.couleurs.fond), fg: c.couleurs.texte, region: L.region || 'route' });
    const R = repere(L), P = plan(L);
    L.R = R; L.P = P;
    const pt = (lx, lz) => { const q = R.w(lx, lz); return { x: q[0], z: q[1] }; };
    z.door = pt(P.porte[0], P.porte[1]);
    z.porte = pt(P.porte[0], P.porte[1] - 1.3);
    const lv = pt(P.livraison[0], P.livraison[1]);
    MWDEAL.livraison[L.id] = { x: lv.x, z: lv.z, ry: R.out };
    L.porte = z.porte; L.livraison = MWDEAL.livraison[L.id]; L.vendeur = pt(P.vendeur[0], P.vendeur[1]);
    const a = R.w(-L.W / 2, 0), b = R.w(L.W / 2, L.Dp);
    L.box = [Math.min(a[0], b[0]), Math.min(a[1], b[1]), Math.max(a[0], b[0]), Math.max(a[1], b[1])];
    if (!L.region && typeof MWRD !== 'undefined') MWRD.reserves.push([L.box[0] - 6, L.box[1] - 6, L.box[2] + 6, L.box[3] + 6]);
  }
  api.lot = id => byId[id] || null;
  /* Occasions du Marché (js/45c) : la voiture achetée attend au bout du parking des occasions */
  { const z = MW.zone('concess'); if (z) MWDEAL.livraison.concess = { x: z.x + 15.5, z: z.z + z.d / 2 + 7, ry: PI }; }

  /* ═══════════ 2. Enseignes (atlas de panneaux de js/45) ═══════════ */
  const police = (x, px, poids) => { x.font = (poids || 'bold') + ' ' + px + 'px "Barlow Condensed","Arial Narrow",Arial,sans-serif'; };
  const ajuste = (x, t, px, maxW, poids) => {
    police(x, px, poids);
    while (x.measureText(t).width > maxW && px > 10) { px -= 2; police(x, px, poids); }
    return px;
  };
  /* bandeau horizontal : titre (les marques) et sous-titre (le nom du garage) */
  const bandeau = (t1, t2, bg, fg) => (x, w, h) => {
    x.fillStyle = bg; x.fillRect(0, 0, w, h);
    x.fillStyle = fg; x.textAlign = 'center'; x.textBaseline = 'middle';
    ajuste(x, t1, h * (t2 ? 0.52 : 0.66), w * 0.92); x.fillText(t1, w / 2, t2 ? h * 0.38 : h * 0.52);
    if (t2) { ajuste(x, t2, h * 0.24, w * 0.9, '600'); x.fillText(t2, w / 2, h * 0.78); }
  };
  /* totem vertical : les marques l'une sous l'autre */
  const totem = (mots, bas, bg, fg) => (x, w, h) => {
    x.fillStyle = bg; x.fillRect(0, 0, w, h);
    x.strokeStyle = fg; x.lineWidth = w * 0.03; x.strokeRect(w * 0.06, w * 0.06, w * 0.88, h - w * 0.12);
    x.fillStyle = fg; x.textAlign = 'center'; x.textBaseline = 'middle';
    mots.forEach((m, i) => { ajuste(x, m, w * 0.3, w * 0.82); x.fillText(m, w / 2, h * (0.16 + i * 0.16)); });
    if (bas) { ajuste(x, bas, w * 0.13, w * 0.8, '600'); x.fillText(bas, w / 2, h * 0.86); }
  };
  /* enseigne peinte du garage de campagne */
  const peinte = (t1, t2) => (x, w, h) => {
    x.fillStyle = '#f2e6c4'; x.fillRect(0, 0, w, h);
    x.fillStyle = '#2f6a32'; x.textAlign = 'center'; x.textBaseline = 'middle';
    ajuste(x, t1, h * 0.5, w * 0.92); x.fillText(t1, w / 2, h * 0.38);
    x.fillStyle = '#7a2a1a'; ajuste(x, t2, h * 0.24, w * 0.9, '600'); x.fillText(t2, w / 2, h * 0.78);
  };
  /* étiquette de prix : marque, modèle, état, prix */
  const etiquette = (car, etat, prix, coul) => (x, w, h) => {
    x.fillStyle = '#ffffff'; x.fillRect(0, 0, w, h);
    x.fillStyle = coul; x.fillRect(0, 0, w, h * 0.2);
    x.textAlign = 'center'; x.textBaseline = 'middle';
    x.fillStyle = '#ffffff'; ajuste(x, car.mk.toUpperCase(), h * 0.13, w * 0.9); x.fillText(car.mk.toUpperCase(), w / 2, h * 0.1);
    x.fillStyle = '#1c1c1c'; const nom = MWCARS.fullName(car); ajuste(x, nom, h * 0.15, w * 0.9); x.fillText(nom, w / 2, h * 0.34);
    x.fillStyle = '#5a5f66'; ajuste(x, etat, h * 0.11, w * 0.9, '600'); x.fillText(etat, w / 2, h * 0.52);
    x.fillStyle = '#c0121c'; ajuste(x, prix, h * 0.17, w * 0.92); x.fillText(prix, w / 2, h * 0.76);
  };
  const ardoise = (lignes) => (x, w, h) => {
    x.fillStyle = '#23272b'; x.fillRect(0, 0, w, h);
    x.fillStyle = '#f4f0d8'; x.textAlign = 'center'; x.textBaseline = 'middle';
    lignes.forEach((t, i) => { ajuste(x, t, h * 0.2, w * 0.86, i ? '600' : 'bold'); x.fillText(t, w / 2, h * (0.22 + i * 0.28)); });
  };

  /* ═══════════ 3. Voitures : groupe des neuves, places des occasions ═══════════ */
  const ETAT = {};
  const etat = cid => ETAT[cid] || (ETAT[cid] = { construit: false, neuves: 0, occasions: 0, places: [] });
  api.etat = cid => {
    const e = etat(cid);
    return { construit: e.construit, neuves: e.neuves, occasions: e.places.filter(p => p.entry).length, places: e.places.length,
      vendeur: VENDEURS.some(v => v.id === cid) };
  };
  const garer = (e, g, x, z, U) => {
    const entry = { g, x, z, layer: 'core' };
    (D.parked || (D.parked = [])).push(entry);
    if (U && U.root) U.root.add(g);
    return entry;
  };
  /* collider d'une voiture posée après coup : dans MW.walls (ville) ou dans les murs de l'unité (régions, actifs seulement près du joueur) */
  const mur = (pl, x, z, ry) => {
    const ax = Math.abs(Math.sin(ry)) > 0.5, r = ax ? [x - 2.4, z - 1.05, x + 2.4, z + 1.05] : [x - 1.05, z - 2.4, x + 1.05, z + 2.4];
    if (pl.U) { pl.U.walls.push(r); if (pl.U.active) { r._reg = pl.U.id; MW.walls.push(r); } } else MW.walls.push(r);
    return r;
  };
  const oterMur = (pl, r) => {
    if (!r) return;
    const enlever = a => { const i = a.indexOf(r); if (i >= 0) a.splice(i, 1); };
    enlever(MW.walls);
    if (pl.U) enlever(pl.U.walls);
  };
  /* pose sur la place p la voiture d'occasion prévue aujourd'hui (ou rien si la place est vide) */
  function poser(cid, i) {
    const pl = etat(cid).places[i];
    if (!pl) return;
    const o = MWDEAL.parking(cid)[i] || null;
    if (pl.entry) {
      const g = pl.entry.g;
      if (g.parent) g.parent.remove(g);
      const k = D.parked ? D.parked.indexOf(pl.entry) : -1;
      if (k >= 0) D.parked.splice(k, 1);
      oterMur(pl, pl.wall);
      pl.entry = null; pl.wall = null;
    }
    pl.cur = o ? o.id : null;
    try { if (etat(cid).etiquette) etat(cid).etiquette(i, o); } catch (err) { /* canevas indisponible */ }
    if (!o) return;
    const lot = D.groupLot(), g = D.H.cuireVoiture(lot.B('car'), { model: o.model, color: o.color }, pl.x, pl.z, pl.ry), gr = lot.finish();
    if (!g) return;
    pl.entry = garer(etat(cid), gr, pl.x, pl.z, pl.U);
    if (!pl.U && pl.construit) { const p = pl.parent(); if (p) p.add(gr); }
    pl.wall = mur(pl, pl.x, pl.z, pl.ry);
  }
  /* étiquettes des occasions : une texture partagée par concession (une case par place), redessinée quand la voiture change ;
     un seul maillage (un appel de dessin), posé sur un pied devant le capot de chaque voiture */
  const EW = 128, EH = 166;
  function etiquettesOcc(cid, e, U) {
    const n = e.places.length, cv = document.createElement('canvas');
    cv.width = EW * n; cv.height = EH;
    const tex = new T.CanvasTexture(cv);
    tex.encoding = T.sRGBEncoding; tex.anisotropy = 4;
    const pos = [], nor = [], uv = [], idx = [], pied = D.B('detail', 'plain');
    e.places.forEach((pl, i) => {
      const fx = Math.sin(pl.ry), fz = Math.cos(pl.ry), tx = Math.cos(pl.ry), tz = -Math.sin(pl.ry);
      const cx = pl.x + fx * 2.75, cz = pl.z + fz * 2.75, w = 0.31, y0 = 0.82, y1 = 1.62, b = pos.length / 3;
      for (const [u, y] of [[-1, y0], [1, y0], [1, y1], [-1, y1]]) {
        pos.push(cx + tx * u * w + fx * 0.03, y, cz + tz * u * w + fz * 0.03);
        nor.push(fx, 0, fz);
      }
      uv.push(i / n, 0, (i + 1) / n, 0, (i + 1) / n, 1, i / n, 1);
      idx.push(b, b + 1, b + 2, b, b + 2, b + 3);
      pied.box(0.05, 0.85, 0.05, cx, 0.42, cz, 0x55595e);
      pied.box(0.68, 0.86, 0.03, cx, 1.22, cz, 0x30343a, pl.ry);
    });
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute(pos, 3)); g.setAttribute('normal', new T.Float32BufferAttribute(nor, 3));
    g.setAttribute('uv', new T.Float32BufferAttribute(uv, 2)); g.setIndex(idx); g.computeBoundingSphere();
    const mesh = new T.Mesh(g, D.signMat(tex)), grp = new T.Group();
    mesh.name = 'concession-etiquettes'; grp.add(mesh);
    const p0 = e.places[0];
    garer(e, grp, p0.x, p0.z, U);
    const x = cv.getContext('2d'), coul = (MWDEAL.get(cid) || { couleurs: { fond: '#6a2a90' } }).couleurs.fond;
    e.etiquette = (i, a) => {
      const ox = i * EW;
      x.save(); x.translate(ox, 0); x.beginPath(); x.rect(0, 0, EW, EH); x.clip();
      x.fillStyle = a ? '#ffffff' : '#30343a'; x.fillRect(0, 0, EW, EH);
      if (a) {
        const car = MWCARS.get(a.model), h = EH;
        x.fillStyle = coul; x.fillRect(0, 0, EW, h * 0.2);
        x.textAlign = 'center'; x.textBaseline = 'middle';
        x.fillStyle = '#ffffff'; ajuste(x, 'OCCASION', h * 0.13, EW * 0.9); x.fillText('OCCASION', EW / 2, h * 0.1);
        x.fillStyle = '#1c1c1c'; const nom = car.mk + ' ' + MWCARS.fullName(car); ajuste(x, nom, h * 0.14, EW * 0.92); x.fillText(nom, EW / 2, h * 0.32);
        x.fillStyle = '#5a5f66'; const ak = a.year + ' · ' + (typeof nf === 'function' ? nf(a.km) : a.km) + ' km';
        ajuste(x, ak, h * 0.11, EW * 0.92, '600'); x.fillText(ak, EW / 2, h * 0.5);
        x.fillStyle = '#c0121c'; const pr = prixTxt(a.prix); ajuste(x, pr, h * 0.17, EW * 0.92); x.fillText(pr, EW / 2, h * 0.74);
      }
      x.restore();
      tex.needsUpdate = true;
    };
  }
  api.places = (cid, places, o) => {
    o = o || {};
    const e = etat(cid);
    e.places = places.map(p => ({ x: p.x, z: p.z, ry: p.ry, cur: null, entry: null, wall: null, U: o.U || null, construit: false,
      parent: () => (o.U ? o.U.root : D.groups && D.groups() ? D.groups().core : null) }));
    etiquettesOcc(cid, e, o.U || null);
    const z = MW.zone(cid);
    e.places.forEach((pl, i) => {
      MW.addInteract({ id: 'deal:' + cid + ':occ' + i, x: pl.x + Math.sin(pl.ry) * 3.6, z: pl.z + Math.cos(pl.ry) * 3.6, r: 2.4,
        label: () => { const a = MWDEAL.parking(cid)[i]; return a ? 'Occasion · ' + MWDEAL.nomOffre(a) + ' · ' + MW.fmt(a.prix) : ''; },
        when: () => !!(pl.entry && MWDEAL.parking(cid)[i]), use: () => MWDEAL.open(z, 'occ') });
    });
    /* f.modele() : modèle de l'occasion du jour, pour préparer sa géométrie avant (js/45b H.preparerVoiture) */
    return e.places.map((pl, i) => Object.assign(() => { poser(cid, i); pl.construit = true; },
      { modele: () => { const a = MWDEAL.parking(cid)[i]; return a ? a.model : null; } }));
  };
  /* suivi du stock : une place mise à jour par image */
  const file = [];
  const rafraichir = cid => {
    const e = ETAT[cid];
    if (!e) return;
    const par = MWDEAL.parking(cid);
    e.places.forEach((pl, i) => {
      if (pl.construit && (par[i] ? par[i].id : null) !== pl.cur && !file.some(f => f[0] === cid && f[1] === i)) file.push([cid, i]); });
  };
  MW.on('dealStock', cid => rafraichir(cid));
  MW.on('start', () => { for (const cid in ETAT) rafraichir(cid); });

  /* ═══════════ 4. Construction d'une concession ═══════════ */
  /* ctx : {col(x, z, w, d), U (unité de région) ou null} */
  function* construire(L, ctx) {
    const c = MWDEAL.get(L.id), R = L.R, P = L.P, z = MW.zone(L.id);
    const fond = hex(c.couleurs.fond), bande = c.couleurs.bande != null ? c.couleurs.bande : fond;
    const Lc = (mat, lay) => D.L(D.B(lay || 'core', mat), R.fx, R.fz, R.ry, 0);
    const colL = (lx0, lz0, lx1, lz1) => {
      const a = R.w(lx0, lz0), b = R.w(lx1, lz1), x0 = Math.min(a[0], b[0]), x1 = Math.max(a[0], b[0]), z0 = Math.min(a[1], b[1]), z1 = Math.max(a[1], b[1]);
      ctx.col((x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0);
    };
    const plaque = (w, h, lx, y, lz, ry, draw, tw) => { const q = R.w(lx, lz); D.plaque(w, h, q[0], y, q[1], ry, draw, tw || 512); };
    const marques = c.marques ? c.marques.map(m => m.toUpperCase()) : [];
    const sous = c.nom.split(' · ')[0];
    const pl = Lc('plain'), dp = Lc('plain', 'detail');
    const W2 = L.W / 2;

    if (L.style === 'campagne') {
      /* ── garage d'occasions de campagne : maison de village, cour de gravier, fanions ── */
      Lc('gravel').box(L.W, 0.08, L.Dp - 0.6, 0, 0.03, L.Dp / 2, 0xffffff);
      const q = R.w((P.bx0 + P.bx1) / 2, (P.bz0 + P.bz1) / 2), ew = L.side === 'E' || L.side === 'W';
      const b = D.H.randomBuilding({ x: q[0], z: q[1], w: ew ? 9 : 12, d: ew ? 12 : 9, front: L.side });
      Object.assign(b, { x: q[0], z: q[1], w: ew ? 9 : 12, d: ew ? 12 : 9, front: L.side, floors: 1, H: 4.4, wall: 'plaster', tint: 0xeadcc0, shop: false,
        roof: 'gable', roofTint: 0xc87050, noSign: true, sign: 0, balcony: false, terrace: false, doorCol: 0x2f6a32, shut: 0x2f6a32 });
      D.H.building(b);
      colL(P.bx0, P.bz0, P.bx1, P.bz1);
      plaque(9, 1.5, (P.bx0 + P.bx1) / 2, 3.55, P.bz0 - 0.12, R.out, peinte('OCCASIONS DE VALCOMBE', 'Garage Bonnet · achat · vente · reprise'), 1024);
      { let gap = 0;   /* chemin de gravier jusqu'à la route */
        for (let k = 0; k <= 24; k += 0.5) { const q = R.w(4, -k); if (MWR.roadAt(q[0], q[1])) { gap = k; break; } }
        if (gap > 1) Lc('gravel').box(7, 0.08, gap - 0.2, 4, 0.03, -(gap - 0.2) / 2, 0xffffff); }
      /* ardoise des prix et fanions au bord de la route */
      dp.box(0.08, 1.2, 0.08, W2 - 2.6, 0.6, 1.6, 0x5a4a3a);
      plaque(1.6, 1.1, W2 - 2.6, 1.55, 1.52, R.out, ardoise(['PRIX CHOC', 'dès 1 500 €', 'reprise possible']));
      for (const s of [-1, 1]) dp.cyl(0.05, 0.05, 4, 6, s * (W2 - 0.6), 2, 0.8, 0x6a5a4a);
      dp.box(L.W - 1.2, 0.03, 0.03, 0, 3.9, 0.8, 0x333333);
      const FAN = [0xc02a2a, 0xf2c600, 0x2a5db0, 0xffffff, 0x2a7a3a];
      for (let i = 0; i < 18; i++) dp.box(0.4, 0.4, 0.02, -W2 + 1.6 + i * (L.W - 3.2) / 17, 3.66, 0.8, FAN[i % 5]);
      yield { p: 0.72, t: 'Concessions : ' + c.court };
    } else {
      /* ── sol : dalle claire devant le hall, enrobé devant l'atelier des occasions ── */
      Lc('concB').box(P.ax0 + W2, 0.11, P.zb0, (-W2 + P.ax0) / 2, 0.045, P.zb0 / 2, 0xe4e2dc);
      Lc('asphB').box(W2 - P.ax0, 0.11, P.zb0, (P.ax0 + W2) / 2, 0.045, P.zb0 / 2, 0xffffff);
      const mk = Lc('mark');
      const nP = c.occ.P, pas = (P.ax1 - P.ax0) / nP;
      for (let i = 0; i <= nP; i++) mk.quad(0.12, 5.2, P.ax0 + i * pas, 0.106, 8.2, 0xf4f4f0, null, -PI / 2);
      mk.quad(5.4, 0.14, P.livraison[0], 0.106, P.livraison[1] - 2.6, 0xf2c600, null, -PI / 2);
      mk.quad(5.4, 0.14, P.livraison[0], 0.106, P.livraison[1] + 2.6, 0xf2c600, null, -PI / 2);
      /* ── hall d'exposition : vitrines sur la façade et le pignon, bandeau d'enseigne, toit plat ── */
      const { Sw, sx0, sx1, zb0, zb1, Bd, Hs, Ha } = P, cx = (sx0 + sx1) / 2, cz = (zb0 + zb1) / 2;
      Lc('floortile').box(Sw, 0.16, Bd, cx, 0.08, cz, 0xf2f2f0);
      pl.box(Sw, 0.3, Bd, cx, Hs - 0.15, cz, 0x2e3136);                                   /* toit */
      Lc('plaster').box(Sw - 0.4, Hs - 0.5, 0.25, cx, (Hs - 0.5) / 2 + 0.16, zb1 - 0.15, 0xdedcd8);   /* mur du fond */
      pl.box(Sw - 0.6, 1.3, 0.06, cx, 3.4, zb1 - 0.3, bande);                             /* bande colorée au fond du hall */
      Lc('plaster').box(0.3, Hs - 0.3, Bd, sx1 - 0.15, (Hs - 0.3) / 2, cz, 0xdedcd8);       /* cloison avec l'atelier */
      const vit = D.B('core', 'glass');
      { const q = R.w(cx, zb0 + 0.05); vit.quad(Sw - 0.4, 5.1, q[0], 2.75, q[1], R.ry, 0x9cc8e0, null, 0, true); }
      { const q = R.w(sx0 + 0.05, cz); vit.quad(Bd - 0.4, 5.1, q[0], 2.75, q[1], R.ry + PI / 2, 0x9cc8e0, null, 0, true); }
      for (let u = sx0; u <= sx1 + 0.01; u += Sw / 8) pl.box(0.14, 5.3, 0.14, u, 2.8, zb0, 0x30343a);       /* montants de façade */
      for (let v = zb0; v <= zb1 + 0.01; v += Bd / 5) pl.box(0.14, 5.3, 0.14, sx0, 2.8, v, 0x30343a);       /* montants du pignon */
      pl.box(Sw, 0.18, 0.18, cx, 5.4, zb0, 0x30343a); pl.box(0.18, 0.18, Bd, sx0, 5.4, cz, 0x30343a);
      pl.box(Sw, 0.22, 0.22, cx, 0.27, zb0, 0x30343a); pl.box(0.22, 0.22, Bd, sx0, 0.27, cz, 0x30343a);
      pl.box(Sw + 0.4, 1.3, 0.5, cx, Hs - 0.6, zb0 - 0.05, bande);                          /* bandeau d'enseigne */
      pl.box(0.5, 1.26, Bd + 0.4, sx0 - 0.05, Hs - 0.62, cz, bande);                          /* (plus bas de 2 cm : pas de faces confondues au coin) */
      const titre = marques.join(' · ') || c.court.toUpperCase(), cf = c.couleurs.fond, ct = c.couleurs.texte;
      plaque(Math.min(Sw - 2, 18), 1.05, cx, Hs - 0.6, zb0 - 0.32, R.out, bandeau(titre, null, cf, ct), 1024);
      {
        const q = R.w(sx0 - 0.32, cz), d = bandeau(sous.toUpperCase(), null, cf, ct);
        D.plaque(Math.min(Bd - 2, 12), 1.05, q[0], Hs - 0.6, q[1], R.ry - PI / 2, d, 1024);
      }
      /* entrée : encadrement sombre et petite marquise */
      pl.box(3, 0.25, 0.3, P.porte[0], 2.9, zb0 - 0.1, 0x30343a);
      pl.box(3.6, 0.12, 1.6, P.porte[0], 3.3, zb0 - 0.8, 0xe8e8e4);
      /* intérieur : comptoir d'accueil, plafonniers (allumés la nuit) */
      pl.box(2.6, 1.05, 0.8, sx1 - 3.2, 0.68, zb1 - 3.2, 0xf4f4f0); pl.box(2.7, 0.06, 0.9, sx1 - 3.2, 1.23, zb1 - 3.2, 0x2a2c30);
      const lh = Lc('lamph');
      Lc('ceil').box(Sw - 0.4, 0.05, Bd - 0.4, cx, Hs - 0.33, cz, 0xf4f4f2);                 /* faux plafond clair */
      for (let k = 0; k < 3; k++) lh.box(2.2, 0.06, 0.5, sx0 + Sw * (k + 0.5) / 3, Hs - 0.38, cz, 0xffffff);
      /* ── atelier des occasions et du service ── */
      const ax0 = P.ax0, ax1 = P.ax1, acx = (ax0 + ax1) / 2;
      Lc('plaster').box(ax1 - ax0, Ha - 0.22, Bd, acx, (Ha - 0.22) / 2, cz, 0xcfd2d6);
      Lc('conc').box(ax1 - ax0 + 0.2, 0.22, Bd + 0.2, acx, Ha - 0.11, cz, 0x8a8f96);
      pl.box(4.4, 3.6, 0.08, acx, 1.8 + 0.02, zb0 - 0.04, 0x9aa0a8);                        /* porte roulante */
      for (let k = 1; k < 9; k++) dp.box(4.4, 0.03, 0.03, acx, 0.2 + k * 0.4, zb0 - 0.09, 0x7a8088);
      plaque(Math.min(ax1 - ax0 - 1.5, 9), 0.9, acx, 4.2, zb0 - 0.1, R.out, bandeau('OCCASIONS · ATELIER', null, c.couleurs.fond, c.couleurs.texte));
      colL(sx0 - 0.3, zb0 - 0.2, ax1, zb1);
      yield { p: 0.72, t: 'Concessions : ' + c.court };
      /* ── bord de rue : drapeaux, totem, bornes ── */
      const coulD = [fond, 0xffffff, bande, fond];
      for (let k = 0; k < 4; k++) {
        const lx = -W2 + 2 + k * 3.4;
        pl.cyl(0.06, 0.07, 8, 8, lx, 4, 1.2, 0xd8dadc);
        Lc('plain').quad(1.7, 1.05, lx + 0.88, 7.3, 1.2, coulD[k], null, 0, true);
        colL(lx - 0.15, 1.05, lx + 0.15, 1.35);
      }
      for (let k = 0; k < 2; k++) {                                                          /* oriflammes */
        const lx = -W2 + 17 + k * 2.4;
        dp.cyl(0.03, 0.03, 3, 6, lx, 1.5, 0.9, 0x55595e);
        Lc('plain').quad(0.6, 2.2, lx + 0.32, 1.9, 0.9, k ? 0xffffff : fond, null, 0, true);
      }
      const tx = W2 - 1.4;
      pl.box(1.6, 6.2, 0.5, tx, 3.1, 1.4, fond);
      const dessinTotem = totem(marques.length ? marques : [c.court.toUpperCase()], 'neuf · occasion', c.couleurs.fond, c.couleurs.texte);
      plaque(1.4, 5.6, tx, 3.25, 1.14, R.out, dessinTotem, 128);
      plaque(1.4, 5.6, tx, 3.25, 1.66, R.ry, dessinTotem, 128);
      colL(tx - 0.85, 1.1, tx + 0.85, 1.7);
      /* entrée : dans les régions, un bout d'enrobé relie la route au parking (en ville, le trottoir longe déjà le terrain) */
      if (L.region !== 'centre') {
        let gap = 0;
        for (let k = 0; k <= 24; k += 0.5) { const q = R.w(4, -k); if (MWR.roadAt(q[0], q[1])) { gap = k; break; } }
        if (gap > 1) Lc('asphB').box(9, 0.11, gap - 0.2, 4, 0.045, -(gap - 0.2) / 2, 0xffffff);
      }
      /* panneau « livraison » */
      dp.box(0.07, 1.6, 0.07, P.livraison[0] + 3.1, 0.8, P.livraison[1] - 2.4, 0x55595e);
      plaque(1.2, 0.5, P.livraison[0] + 3.1, 1.7, P.livraison[1] - 2.44, R.out, bandeau('LIVRAISON', null, '#f2c600', '#1c1c1c'), 256);
    }
    yield { p: 0.72, t: 'Concessions : ' + c.court };

    /* ── vendeur : debout devant l'entrée, il salue de la main ── */
    if (typeof MWPUP !== 'undefined') {
      try {
        let s = 0; for (const ch of L.id) s = (s * 31 + ch.charCodeAt(0)) >>> 0;
        const rnd = D.rng(s % 100000), ap = MWPUP.genAp(rnd, { fem: c.vendeur.fem }), p = MWPUP.make(ap, { tenue: 'ville' });
        p.update(0);
        p.arms[1].rotation.z = 2.5;
        p.place(L.vendeur.x, L.vendeur.z, R.out);
        D.H.cuireObjet(D.B('core', 'plain'), p.g, false);
      } catch (e) { console.error('Concession : vendeur ' + e); }
    }
    ctx.col(L.vendeur.x, L.vendeur.z, 0.6, 0.6);
    MW.addInteract({ id: 'deal:' + L.id + ':vendeur', x: L.vendeur.x, z: L.vendeur.z, r: 2.6, label: 'Parler à ' + c.vendeur.nom + ' (vendeur)',
      use: () => MWDEAL.open(z) });
    VENDEURS.push({ id: L.id, x: L.vendeur.x, z: L.vendeur.z, vu: false });

    yield { p: 0.72, lourd: true, t: 'Concessions : ' + c.court + ' (vendeur)' };
    /* ── voitures neuves (hall et exposition, un seul groupe) et occasions : le décor autour (estrades, étiquettes, colliders, points
       d'interaction) est posé tout de suite ; les voitures elles-mêmes sont préparées et cuites par le générateur `voitures`, tout de
       suite dans une unité de région, après le premier rendu en ville (ctx.differer : MWD.differer, une étape par image) ── */
    const e = etat(L.id), jobs = [];
    const hall = MWDEAL.hall(L.id), expo = MWDEAL.expo(L.id);
    if (L.style !== 'campagne') {
      const { sx0, Sw, zb0, Bd } = P;
      for (let i = 0; i < hall.length; i++) {
        const lx = sx0 + Sw * (i + 0.5) / hall.length, lz = zb0 + Bd / 2 + (i % 2 ? 1 : -1);
        pl.cyl(2.75, 2.75, 0.14, 28, lx, 0.23, lz, 0xdadadf);                              /* estrade */
        const q = R.w(lx, lz);
        jobs.push([hall[i], q[0], q[1], R.out + (i % 2 ? -0.6 : 0.6)]);
      }
      for (let i = 0; i < expo.length; i++) {
        const lx = sx0 + Sw * (i + 0.5) / expo.length, lz = 6.6, q = R.w(lx, lz);
        jobs.push([expo[i], q[0], q[1], R.out]);
        colL(lx - 1.05, lz - 2.4, lx + 1.05, lz + 2.4);
        /* étiquette de prix sur pied, lisible depuis le parking (atlas de panneaux : pas d'appel de dessin en plus) */
        dp.box(0.06, 0.8, 0.06, lx + 1.6, 0.4, lz - 2.1, 0x55595e); pl.box(0.74, 0.94, 0.04, lx + 1.6, 1.22, lz - 2.1, 0x30343a);
        const et = etiquette(MWCARS.get(expo[i].model), 'NEUVE', prixTxt(MWDEAL.priceNew(expo[i].model)), c.couleurs.fond);
        plaque(0.68, 0.88, lx + 1.6, 1.22, lz - 2.13, R.out, et, 160);
        const car = MWCARS.get(expo[i].model), o = { kind: 'neuf', model: expo[i].model };
        const ip = R.w(lx, lz - 3.4);
        MW.addInteract({ id: 'deal:' + L.id + ':neuf' + i, x: ip[0], z: ip[1], r: 2.6,
          label: () => 'Voiture neuve · ' + MWDEAL.nomOffre(o) + ' · ' + MW.fmt(MWDEAL.priceNew(car)), use: () => MWDEAL.open(z, 'neuf') });
      }
    }
    /* occasions : une place par annonce dessinée */
    const places = [];
    if (L.style === 'campagne') {
      for (let i = 0; i < c.occ.P; i++) {
        const row = i < 4 ? 0 : 1, col = row ? i - 4 : i, lx = -W2 + 3 + col * 3.6 + (row ? 1.5 : 0), lz = row ? 12.5 : 5.2, q = R.w(lx, lz);
        places.push({ x: q[0], z: q[1], ry: R.out });
      }
    } else {
      const pas = (P.ax1 - P.ax0) / c.occ.P;
      for (let i = 0; i < c.occ.P; i++) { const q = R.w(P.ax0 + pas * (i + 0.5), 8.2); places.push({ x: q[0], z: q[1], ry: R.out }); }
    }
    const fonctions = api.places(L.id, places, { U: ctx.U });
    const t = 'Concessions : ' + c.court;
    function* voitures() {
      const lot = D.groupLot(), b = lot.B('car');
      for (const [v, x, zz, ry] of jobs) {
        yield* D.H.preparerVoiture(v.model, t + ' (géométrie)');
        if (D.H.cuireVoiture(b, v, x, zz, ry)) e.neuves++;
        yield { p: 0.72, lourd: true, t: t + ' (voitures neuves)' };
      }
      const gN = lot.finish();
      if (gN.children.length) garer(e, gN, L.x, L.z, ctx.U);
      for (const f of fonctions) {
        yield* D.H.preparerVoiture(f.modele(), t + ' (géométrie)');
        f();
        yield { p: 0.72, lourd: true, t: t + ' (occasions)' };
      }
      e.construit = true;
    }
    if (ctx.differer) D.differer(voitures()); else yield* voitures();
  }

  /* concessions de la ville : bâtiments construits au chargement dans les lots fusionnés de la ville (aucun appel de dessin en plus),
     après les garages de js/45c ; leurs voitures sont cuites après le premier rendu (MWD.differer) */
  const etapes0 = MWD.garagesSteps;
  MWD.garagesSteps = function* (ctx, D2) {
    if (etapes0) yield* etapes0(ctx, D2);
    for (const L of LOTS) if (L.region === 'centre') yield* construire(L, { col: ctx.addCol, U: null, differer: true });
  };
  /* concessions des régions : une unité chacune (préparée quand le joueur approche) */
  for (const L of LOTS) if (L.region !== 'centre') {
    MWR.addUnit({ id: 'concession-' + L.id, region: L.region || 'route', box: [L.box[0] - 4, L.box[1] - 4, L.box[2] + 4, L.box[3] + 4],
      build: function* (U) { yield* construire(L, { col: U.col, U }); } });
  }
  /* préparation synchrone (tests, administrateur) : les voitures différées sont cuites tout de suite */
  const ensure0 = MWR.ensure;
  MWR.ensure = (x, z, sync) => { if (sync && D.differesFinir) D.differesFinir(); return ensure0(x, z, sync); };
  const tout0 = MWR.buildAll;
  MWR.buildAll = () => { if (D.differesFinir) D.differesFinir(); return tout0(); };

  /* ═══════════ 5. Le vendeur accueille le client ═══════════ */
  const VENDEURS = [];
  let tAcc = 0;
  MW.on('tick', dt => {
    /* une étape par image : préparation de la géométrie (trois tranches), puis la voiture posée */
    if (file.length) {
      const t = file[0];
      try {
        if (!t[2]) { const a = MWDEAL.parking(t[0])[t[1]]; t[2] = D.H.preparerVoiture(a ? a.model : null); }
        if (t[2].next().done) { file.shift(); poser(t[0], t[1]); }
      } catch (err) { file.shift(); console.error('Concession : ' + err); }
    }
    tAcc += dt;
    if (tAcc < 0.5 || !MW.S) return;
    tAcc = 0;
    const p = MW.player();
    for (const v of VENDEURS) {
      const d = hyp(p.x - v.x, p.z - v.z);
      if (d > 30) v.vu = false;
      else if (d < 8 && !v.vu && !p.inCar) {
        v.vu = true;
        const c = MWDEAL.get(v.id);
        const t = c.vendeur.nom + ' : « Bonjour, bienvenue chez ' + c.nom.split(' · ')[0] + ' ! Je vous montre nos voitures ? »';
        try { MW.toast(t, 'info'); } catch (e) { /* toast absent */ }
      }
    }
  });

  /* ═══════════ 6. Carte, mini-carte et guidage ═══════════ */
  /* pictogramme : pastille à la couleur de l'enseigne, silhouette de voiture blanche */
  api.dessinerIcone = (x, px, py, r, coul) => {
    x.save();
    x.fillStyle = coul; x.strokeStyle = '#ffffff'; x.lineWidth = Math.max(1.2, r * 0.16);
    x.beginPath(); x.arc(px, py, r, 0, 7); x.fill(); x.stroke();
    x.fillStyle = '#ffffff';
    const s = r * 0.62;
    x.beginPath();
    x.moveTo(px - s, py + s * 0.25); x.lineTo(px - s, py - s * 0.1); x.lineTo(px - s * 0.55, py - s * 0.18); x.lineTo(px - s * 0.3, py - s * 0.55);
    x.lineTo(px + s * 0.35, py - s * 0.55); x.lineTo(px + s * 0.65, py - s * 0.15); x.lineTo(px + s, py - s * 0.08); x.lineTo(px + s, py + s * 0.25);
    x.closePath(); x.fill();
    x.fillStyle = coul;
    for (const k of [-0.55, 0.55]) { x.beginPath(); x.arc(px + s * k, py + s * 0.3, s * 0.24, 0, 7); x.fill(); }
    x.restore();
  };
  const zonesConc = () => MWDEAL.list().map(c => ({ c, z: MW.zone(c.id) })).filter(o => o.z);
  const over0 = MW.mapOver;
  MW.mapOver = mc => {
    if (over0) over0(mc);
    const { x, X, Y, sc, W, H: Hc, mini, fs } = mc;
    const mk = MW.S && MW.S.marker;
    for (const { c, z } of zonesConc()) {
      const px = X(z.x), py = Y(z.z);
      if (px < -20 || px > W + 20 || py < -20 || py > Hc + 20) continue;
      const r = mini ? 6 : Math.max(7, Math.min(11, fs * 0.75));
      api.dessinerIcone(x, px, py, r, c.couleurs.fond);
      /* le nom : sur la grande carte quand js/40 ne l'écrit pas déjà (vue lointaine), sur la mini-carte au-delà de 80 m */
      const ecrit = mini ? hyp(z.x - mc.cx, z.z - mc.cz) <= 80 : sc >= 0.6;
      if (ecrit || mk === c.id || (!mini && sc < 0.05)) continue;
      x.save();
      x.font = 'bold ' + (mini ? 9 : Math.max(10, fs - 1)) + 'px sans-serif'; x.textAlign = 'left'; x.textBaseline = 'middle';
      x.lineWidth = 3; x.strokeStyle = 'rgba(10,20,35,.9)'; x.strokeText(c.court, px + r + 3, py); x.fillStyle = '#fff'; x.fillText(c.court, px + r + 3, py);
      x.restore();
    }
  };
  /* liste de guidage dans la barre de la grande carte et clic sur une icône */
  const guider = id => {
    if (!MWDEAL.guider(id)) return;
    const c = MWDEAL.get(id);
    try { MW.toast('Repère posé : ' + c.nom + '. Suivez l\'itinéraire jaune.', 'info'); } catch (e) { /* toast absent */ }
    try { MW.setMapView('carte'); } catch (e) { /* carte fermée */ }
  };
  api.guider = guider;
  let branche = false;
  function brancher() {
    const map = document.getElementById('mwMap'), cv = document.getElementById('mwBig');
    if (!map || !cv || !map.querySelector('.mw-zoom')) return false;
    /* liste déroulante dans la barre de la carte : choisir une concession pose le repère et trace l'itinéraire */
    const sel = document.createElement('select');
    sel.className = 'mw-concess';
    sel.setAttribute('aria-label', 'Guider vers une concession');
    sel.innerHTML = '<option value="">Concessions…</option>' + MWDEAL.list().map(c => '<option value="' + c.id + '">' +
      c.court.replace(/&/g, '&amp;').replace(/</g, '&lt;') + '</option>').join('');
    const barre = map.querySelector('.mw-zoom'), ph = map.querySelector('.mw-ph');
    if (barre && barre.parentNode) barre.parentNode.insertBefore(sel, barre); else if (ph) ph.appendChild(sel); else return false;
    sel.addEventListener('change', () => { if (sel.value) guider(sel.value); sel.value = ''; });
    let d0 = null;
    cv.addEventListener('pointerdown', ev => { d0 = [ev.clientX, ev.clientY]; });
    cv.addEventListener('click', ev => {
      if (!d0 || hyp(ev.clientX - d0[0], ev.clientY - d0[1]) > 6 || typeof MWRM === 'undefined') return;
      const rc = cv.getBoundingClientRect(), v = MWRM.view, s = rc.width / v.span;
      const wx = v.cx + (ev.clientX - rc.left - rc.width / 2) / s, wz = v.cz + (ev.clientY - rc.top - rc.height / 2) / s;
      let best = null, bd = 16 / s;
      for (const { c, z } of zonesConc()) { const d = hyp(z.x - wx, z.z - wz); if (d < bd) { bd = d; best = c.id; } }
      if (best) guider(best);
    });
    return true;
  }
  MW.on('tick', () => { if (!branche) branche = brancher(); });

  window.__mwk = api;
  return api;
})();
