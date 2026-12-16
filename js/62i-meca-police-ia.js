'use strict';
/* ─────────── Mode « Mécanicien » — POLICE : INTELLIGENCE (présence, regard, poursuite, recherche) ───────────
   Présence : des patrouilles roulent dans la circulation sur le graphe de MWPOLR, surtout en ville ; sur les routes et l'autoroute on en
   croise parfois, à la campagne et en montagne presque jamais (MWPOLIA.presence). Leur nombre suit aussi la qualité graphique, l'heure
   et la fluidité mesurée (moins de patrouilles si les images ralentissent). Le COMMISSARIAT de la Porte Est (sortie est du centre,
   le long de la RN2) a deux voitures garées devant, qui
   partent en renfort. Des CONTRÔLES RADAR (une voiture arrêtée sur le bas-côté) et des RADARS FIXES (autoroute, nationales)
   flashent les excès de vitesse.

   Regard : une unité voit le joueur à moins de 95 m le jour (75 m la nuit), si aucun bâtiment ne coupe la ligne de vue (MWPOLV.vue).

   Poursuite (MWPOLIA.poursuivre, appelée par js/62 pour l'affaire en cours) : chaque unité engagée reçoit un RÔLE, revu deux fois
   par seconde :
     · « suiveur »     la plus proche : rejoint le joueur par les routes (A*), puis le serre de près ; quand il roule, elle le double
                       par la gauche et se rabat devant lui en ralentissant (elle lui coupe la route) ;
     · « intercepteur » vise le point où le joueur sera dans quelques secondes (MWPOLR.prevoir) en choisissant l'horizon qui lui
                       permet d'y arriver AVANT lui, et s'y arrête en travers de la voie ;
     · « flanc »       une seconde voiture qui serre le joueur par l'arrière à droite (il ne peut plus se dégager latéralement) ;
     · « recherche »   le joueur est hors de vue : les unités quadrillent la ZONE DE RECHERCHE (cercle autour du dernier point
                       connu, qui s'agrandit avec le temps), chacune vers un point différent ;
     · « barrage »     deux voitures en travers de la route, gyrophares allumés, posées hors de vue sur les axes de fuite
                       (MWPOLR.fuites : chaque sortie du prochain carrefour) à partir du niveau 3.
   Renforts : le nombre d'unités voulu dépend du NIVEAU DE RECHERCHE (1 à 5) ; elles partent du commissariat s'il est proche,
   sinon elles arrivent par la route, hors du champ de vision, sirènes hurlantes.

   ═══ API `MWPOLIA` (aussi `window.__mwpolia`) ═══
   MWPOLIA.unites                    tableau des unités {id, x, z, ry, v, etat ('patrouille'|'garee'|'radar'|'poursuite'|'barrage'|'repart'),
                                     role, lumieres, spec, g, voie, s, chemin…} ; MWPOLIA.nouvelle(x, z, ry, etat) / MWPOLIA.retirer(u)
   MWPOLIA.voit(u, x, z)             vrai si l'unité u voit le point (portée, ligne de vue)
   MWPOLIA.temoin(x, z)              une unité libre (patrouille, garée, radar) qui voit le point, ou null
   MWPOLIA.envoyer(x, z, o)          fait venir une unité près de (x, z) : réserve du commissariat, sinon par la route, hors de vue
                                     (o.derriere : arrive derrière le joueur ; o.renfort : renfort d'une poursuite, qui peut dépasser
                                     le nombre maximal de voitures de trois) → l'unité ou null
   MWPOLIA.poursuivre(a, dt)         tactique de l'affaire a (niveau, vu, zone, unités, barrages) : voir plus haut
   MWPOLIA.encercler(a, dt)          pendant le contrôle : les autres unités s'arrêtent autour du joueur, gyrophares allumés
   MWPOLIA.liberer(a)                fin d'affaire : gyrophares éteints, les unités repartent (barrages retirés)
   MWPOLIA.tick(dt, a)               population, radars, conduite des patrouilles, effets, sirène, masquage
   MWPOLIA.voulues()                 nombre de patrouilles voulu (qualité, fluidité, heure, présence de l'endroit) ; MWPOLIA.nouveauTirage()
   MWPOLIA.presence(x, z)            présence de la police à cet endroit (ville 0,6, routes, Port-Neuf et Les Pins 0,4, campagne 0,1)
   MWPOLIA.commissariat              {x, z, places:[{x, z, ry}]} ; MWPOLIA.radars : radars fixes [{x, z, ry, limite}]
   MWPOLIA.dessinerCarte(ctx, X, Y, mini, a)  unités et zone de recherche sur les cartes
   MWPOLIA.reset()                   retire toutes les unités
   Chocs : les unités sont inscrites auprès de MWPHYS.ajouterVehicules (le joueur les percute et les pousse selon les masses) ;
   u.heurt = {vitesse, faute (du joueur), t} après un choc avec la voiture du joueur ; MWPOLIA.absorberChoc(u) */
const MWPOLIA = (() => {
  const T = THREE;
  const api = { unites: [] };
  const unites = api.unites;
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const hyp = Math.hypot;
  const hasard = () => (typeof MWPOL !== 'undefined' ? MWPOL.hasard() : Math.random());
  const KMH = 3.6;
  const PORTEE_JOUR = 95;
  const PORTEE_NUIT = 75;

  /* ═══════════ Unités ═══════════ */
  let idUnite = 0;
  /* Rectangles mobiles (`_v`) des voitures de police dans MW.walls : une réserve fixe, ajoutée une seule fois. Changer la LONGUEUR de
     MW.walls fait reconstruire leur grille aux modules qui l'indexent (js/53 : plus de 10 000 colliders avec les régions) ; une
     patrouille qui apparaît ou disparaît ne fait donc que prendre ou rendre un rectangle (garé loin, hors du monde, quand il est libre). */
  const rectsLibres = [];
  function prendreRect() {
    if (!rectsLibres.length) {
      for (let i = 0; i < 16; i++) {
        const r = [1e6, 1e6, 1e6 + 1, 1e6 + 1];
        r._v = true;
        rectsLibres.push(r);
        if (MW.walls) MW.walls.push(r);
      }
    }
    return rectsLibres.pop();
  }
  function rendreRect(r) {
    r[0] = r[1] = 1e6;
    r[2] = r[3] = 1e6 + 1;
    rectsLibres.push(r);
  }
  api.nouvelle = function (x, z, ry, etat) {
    const modele = MWPOLV.MODELES[Math.floor(hasard() * MWPOLV.MODELES.length)];
    const v = MWPOLV.prendre(modele);
    const u = {
      id: ++idUnite, voiture: v, modele, g: v.g, spec: v.spec, ps: v.ps, x, z, ry, v: 0, etat, role: null, lumieres: false,
      rect: prendreRect(), voie: null, s: 0, suivante: null, chemin: null, ic: 0, dJoueur: 1e9, t: 0,
    };
    u.choisir = choisirPatrouille;
    MW.scene.add(u.g);
    unites.push(u);
    majRect(u);
    return u;
  };

  api.retirer = function (u) {
    MW.scene.remove(u.g);
    MWPOLV.rendre(u.voiture);
    const i = unites.indexOf(u);
    if (i >= 0) unites.splice(i, 1);
    rendreRect(u.rect);
    if (u.place) u.place.unite = null;
    u.retiree = true;
  };

  function majRect(u) {
    const s = Math.abs(Math.sin(u.ry));
    const c = Math.abs(Math.cos(u.ry));
    const ex = (s * u.spec.L + c * u.spec.W) / 2;
    const ez = (c * u.spec.L + s * u.spec.W) / 2;
    u.rect[0] = u.x - ex;
    u.rect[1] = u.z - ez;
    u.rect[2] = u.x + ex;
    u.rect[3] = u.z + ez;
    u.g.position.set(u.x, 0, u.z);
    u.g.rotation.y = u.ry;
  }

  /* à chaque carrefour : au hasard, rarement un demi-tour, plutôt la même classe de route */
  function choisirPatrouille(v) {
    const n = v.next.filter((w) => w.genre !== 'demi');
    if (!n.length) return v.next[0] || null;
    const memes = n.filter((w) => w.cls === v.cls && w.cls !== 'chemin');
    const liste = memes.length && hasard() < 0.6 ? memes : n;
    return liste[Math.floor(hasard() * liste.length)];
  }

  /* ═══════════ Joueur, champ de vision, fluidité ═══════════ */
  function joueur() {
    const pl = MW.player();
    if (pl.inCar) {
      const c = MW.playerCar();
      return { x: c.x, z: c.z, ry: c.ry, v: c.speed, enVoiture: true, L: c.L || 4.2, W: c.W || 1.8 };
    }
    return { x: pl.x, z: pl.z, ry: pl.ry, v: 0, enVoiture: false, L: 0.6, W: 0.6 };
  }
  api.joueur = joueur;

  const frustum = new T.Frustum();
  const matrice = new T.Matrix4();
  const point = new T.Vector3();
  function majFrustum() {
    const cam = MW.cam;
    cam.updateMatrixWorld();
    matrice.multiplyMatrices(cam.projectionMatrix, cam.matrixWorldInverse);
    frustum.setFromProjectionMatrix(matrice);
  }
  function dansLeChamp(x, z) {
    point.set(x, 1, z);
    return frustum.containsPoint(point);
  }

  let moyenneDt = 1 / 60;
  /* Présence de la police selon l'endroit (demande du joueur : « trop de police partout ») : la ville est surveillée, les routes un peu,
     la campagne et la montagne presque jamais. Multiplie le nombre de patrouilles voulu en ville. */
  const PRESENCE = { centre: 0.6, route: 0.4, port: 0.4, banlieue: 0.4, campagne: 0.1, montagne: 0.1 };
  api.presence = function (x, z) {
    const r = typeof MWR !== 'undefined' && MWR.regionAt ? MWR.regionAt(x, z) : null;
    const f = r ? PRESENCE[r.id] : 1;
    return f == null ? 0.4 : f;
  };
  /* nombre de patrouilles voulu autour du joueur (demande du joueur : « encore moins de police ») : 1 (2 en qualité haute), un peu moins
     la nuit ou si les images ralentissent, multiplié par la présence de l'endroit (en ville : une patrouille un peu plus d'une fois sur
     deux) ; la partie fractionnaire est tirée au sort toutes les 45 s (MWPOLIA.nouveauTirage() le refait, pour les tests) */
  let tirage = { t: 0, f: 0, lieu: '' };
  api.nouveauTirage = () => { tirage.t = 0; };
  api.voulues = function () {
    const niveau = typeof MWD !== 'undefined' && MWD.Q ? MWD.Q.level : 'moyenne';
    let n = niveau === 'haute' ? 2 : 1;
    if (moyenneDt > 1 / 28) n *= 0.7;
    if (MW.isNight()) n *= 0.6;
    const p = joueur();
    const cible = Math.max(0, n) * api.presence(p.x, p.z);
    const lieu = String(api.presence(p.x, p.z));
    if (tirage.t <= 0 || tirage.lieu !== lieu) tirage = { t: 45, f: hasard(), lieu };
    return Math.floor(cible) + (tirage.f < cible - Math.floor(cible) ? 1 : 0);
  };
  function maxUnites() {
    const niveau = typeof MWD !== 'undefined' && MWD.Q ? MWD.Q.level : 'moyenne';
    const n = { basse: 6, moyenne: 7, haute: 9 }[niveau] || 7;
    return moyenneDt > 1 / 24 ? n - 2 : n;
  }

  /* ═══════════ Regard ═══════════ */
  api.voit = function (u, x, z) {
    const d = hyp(x - u.x, z - u.z);
    if (d < 14) return true;
    /* en poursuite, l'équipage a le joueur en ligne de mire et la radio : il le garde de vue plus loin */
    const portee = (MW.isNight() ? PORTEE_NUIT : PORTEE_JOUR) * (u.etat === 'poursuite' ? 1.4 : 1);
    if (d > portee) return false;
    return MWPOLV.vue(u.x, u.z, x, z);
  };

  api.temoin = function (x, z) {
    let best = null;
    for (const u of unites) {
      if (u.etat !== 'patrouille' && u.etat !== 'garee' && u.etat !== 'radar' && u.etat !== 'repart') continue;
      if (!u.g.visible && hyp(u.x - x, u.z - z) > 30) continue;
      const d = hyp(u.x - x, u.z - z);
      if ((!best || d < best.d) && api.voit(u, x, z)) best = { u, d };
    }
    return best && best.u;
  };

  /* ═══════════ Population : patrouilles ═══════════ */
  /* emplacement libre sur une voie, hors du champ de vision de préférence */
  function emplacement(cx, cz, rmin, rmax, filtre, horsVue, garde) {
    const pts = MWPOLR.points(cx, cz, rmin, rmax, 10, filtre);
    let secours = null;
    for (const p of pts) {
      if (garde && !garde(p)) continue;
      if (unites.some((u) => hyp(u.x - p.x, u.z - p.z) < 25)) continue;
      const vie = window.__mwvie;
      if (vie && vie.cars && vie.cars.some((c) => c.on && hyp(c.x - p.x, c.z - p.z) < 12)) continue;
      const pl = joueur();
      const vu = dansLeChamp(p.x, p.z) && hyp(p.x - pl.x, p.z - pl.z) < 170;
      if (!vu) return p;
      if (!horsVue) secours = secours || p;
    }
    return secours;
  }

  function lancerPatrouille(p) {
    /* en ville, assez près pour qu'on les croise ; ailleurs plus loin (elles passent, elles ne tournent pas autour du joueur) */
    const enVille = api.presence(p.x, p.z) >= 0.6;
    const e = emplacement(p.x, p.z, enVille ? 110 : 150, enVille ? 260 : 320, (v) => v.cls !== 'chemin', true);
    if (!e) return null;
    const u = api.nouvelle(e.x, e.z, Math.atan2(e.tx, e.tz), 'patrouille');
    u.voie = e.voie;
    u.s = e.s;
    u.suivante = choisirPatrouille(e.voie);
    u.v = MWPOLR.vitesse(e.voie) * 0.7;
    return u;
  }

  function conduirePatrouille(u, dt) {
    const vit = MWPOLR.vitesse(u.voie) * (u.voie.cls === 'autoroute' ? 0.88 : 0.82);
    MWPOLV.rouler(u, dt, vit);
    if (u.auBout) {
      u.auBout = false;
      u.voie = null;
    }
  }

  /* ═══════════ Commissariat de la Porte Est ═══════════ */
  const COM = {
    x: 345, z: 23, w: 24, d: 11, nom: 'Commissariat de la Porte Est',
    places: [{ x: 339, z: 11.4, ry: Math.PI }, { x: 351, z: 11.4, ry: Math.PI }],
  };
  api.commissariat = COM;

  function textureEnseigne() {
    const c = document.createElement('canvas');
    c.width = 512;
    c.height = 96;
    const x = c.getContext('2d');
    x.fillStyle = '#1d3f8a';
    x.fillRect(0, 0, 512, 96);
    x.fillStyle = '#fff';
    x.font = 'bold 58px Arial,sans-serif';
    x.textAlign = 'center';
    x.textBaseline = 'middle';
    x.fillText('POLICE NATIONALE', 256, 50);
    const t = new T.CanvasTexture(c);
    t.colorSpace = T.SRGBColorSpace;
    return t;
  }

  function construireCommissariat() {
    if (COM.g || !MW.scene) return;
    const lot = { pos: [], nor: [], col: [], idx: [] };
    const boite = (couleur, x0, x1, y0, y1, z0, z1) => {
      const c = new T.Color(couleur).convertSRGBToLinear();
      const p = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]];
      const faces = [[0, 3, 2, 1, 0, 0, -1], [4, 5, 6, 7, 0, 0, 1], [0, 4, 7, 3, -1, 0, 0], [1, 2, 6, 5, 1, 0, 0], [3, 7, 6, 2, 0, 1, 0]];
      for (const f of faces) {
        const b = lot.pos.length / 3;
        for (let i = 0; i < 4; i++) {
          lot.pos.push(...p[f[i]]);
          lot.nor.push(f[4], f[5], f[6]);
          lot.col.push(c.r, c.g, c.b);
        }
        lot.idx.push(b, b + 1, b + 2, b, b + 2, b + 3);
      }
    };
    const x0 = COM.x - COM.w / 2;
    const x1 = COM.x + COM.w / 2;
    const z0 = COM.z - COM.d / 2;
    const z1 = COM.z + COM.d / 2;
    /* parking (enrobé, lignes), bâtiment (deux niveaux), auvent, vitres, mâts */
    boite(0x3b3e42, x0 - 1, x1 + 1, 0, 0.06, 7.6, z0);
    for (const p of COM.places) {
      boite(0xe8e6dc, p.x - 4.1, p.x - 3.95, 0.06, 0.075, 8, 15.6);
      boite(0xe8e6dc, p.x + 3.95, p.x + 4.1, 0.06, 0.075, 8, 15.6);
    }
    boite(0xd9d4c7, x0, x1, 0, 7.4, z0, z1);
    boite(0x5c6066, x0 - 0.3, x1 + 0.3, 7.4, 7.8, z0 - 0.3, z1 + 0.3);
    boite(0x1d3f8a, x0, x1, 3.45, 3.75, z0 - 0.02, z0);
    for (let i = 0; i < 6; i++) {
      const xa = x0 + 1.6 + i * 3.6;
      boite(0x23303d, xa, xa + 2.2, 1.0, 2.7, z0 - 0.03, z0);
      boite(0x23303d, xa, xa + 2.2, 4.4, 6.4, z0 - 0.03, z0);
    }
    boite(0x2f3d4c, COM.x - 1.4, COM.x + 1.4, 0, 2.6, z0 - 0.05, z0);
    boite(0xbfc3c7, COM.x - 2.6, COM.x + 2.6, 2.9, 3.1, z0 - 2.2, z0);
    boite(0x8a8f95, x1 + 1.5, x1 + 1.65, 0, 7, z0 + 1, z0 + 1.15);
    boite(0x1d3f8a, x1 + 1.65, x1 + 2.85, 5.6, 6.4, z0 + 1.05, z0 + 1.1);
    const geo = new T.BufferGeometry();
    geo.setAttribute('position', new T.Float32BufferAttribute(lot.pos, 3));
    geo.setAttribute('normal', new T.Float32BufferAttribute(lot.nor, 3));
    geo.setAttribute('color', new T.Float32BufferAttribute(lot.col, 3));
    geo.setIndex(lot.idx);
    const g = new T.Group();
    g.name = 'commissariat';
    g.add(new T.Mesh(geo, new T.MeshLambertMaterial({ vertexColors: true })));
    const enseigne = new T.Mesh(new T.PlaneGeometry(9, 1.6), new T.MeshBasicMaterial({ map: textureEnseigne() }));
    enseigne.position.set(COM.x, 5.0, z0 - 0.05);
    enseigne.rotation.y = Math.PI;
    g.add(enseigne);
    MW.scene.add(g);
    COM.g = g;
    COM.mur = [x0, z0, x1, z1];
    if (MW.walls) MW.walls.push(COM.mur);
    if (MW.addZone) {
      COM.zone = MW.addZone({
        id: 'commissariat', nom: COM.nom, court: 'Commissariat', type: 'lieu', x: COM.x, z: COM.z, w: COM.w, d: COM.d, side: 'N', H: 7.4,
        wall: 0xd9d4c7, roof: 0x5c6066, sign: 0x1d3f8a, fg: '#fff', region: 'route',
      });
      if (MW.setDoor && typeof MWPOL !== 'undefined') MW.setDoor('commissariat', () => MWPOL.ouvrirAmendes());
    }
  }

  /* voitures garées devant le commissariat quand le joueur approche (hors de vue) */
  function garerAuCommissariat(p) {
    const d = hyp(p.x - COM.x, p.z - COM.z);
    if (COM.g) COM.g.visible = d < 420 && !masqueDedans;
    for (const pl of COM.places) {
      if (pl.unite && pl.unite.retiree) pl.unite = null;
      if (pl.unite) {
        if (pl.unite.etat === 'garee' && d > 460) api.retirer(pl.unite);
        continue;
      }
      if (d > 400 || d < 40 || (dansLeChamp(pl.x, pl.z) && d < 200) || unites.length >= maxUnites()) continue;
      const u = api.nouvelle(pl.x, pl.z, pl.ry, 'garee');
      u.place = pl;
      pl.unite = u;
    }
  }

  /* ═══════════ Radars fixes et contrôles radar ═══════════ */
  api.radars = [];
  let radarsMaille = null;
  function poserRadars() {
    if (radarsMaille || typeof MWRN === 'undefined' || !MW.scene) return;
    const voies = MWPOLR.voies().filter((v) => v.genre === 'rue' && !v.centre && (v.cls === 'autoroute' || v.cls === 'nationale') && v.len > 220);
    voies.sort((a, b) => a.pts[0][0] - b.pts[0][0] || a.pts[0][1] - b.pts[0][1]);
    const pris = [];
    for (const v of voies) {
      if (pris.length >= 10) break;
      const p = MWPOLR.at(v, v.len * 0.5);
      if (pris.some((r) => hyp(r.x - p.x, r.z - p.z) < 500)) continue;
      const q = MWRN.nearest(p.x, p.z, 0);
      if (!q || !q.edge) continue;
      /* à droite du sens de marche, sur l'accotement (droite = (−tz, tx)) */
      const rx = -p.tz;
      const rz = p.tx;
      let ecart = q.half + 0.9 - Math.abs(q.o);
      const essai = MWRN.nearest(p.x + rx * 1, p.z + rz * 1, 0);
      if (essai && Math.abs(essai.o) < Math.abs(q.o)) ecart = q.half + 0.9 + Math.abs(q.o);
      const x = p.x + rx * ecart;
      const z = p.z + rz * ecart;
      if (MWRN.nearest(x, z, -0.5)) continue;
      pris.push({ x, z, ry: Math.atan2(p.tx, p.tz), voie: v, limite: v.limit, flash: 0 });
    }
    api.radars = pris;
    const n = Math.max(1, pris.length);
    const poteau = new T.InstancedMesh(new T.CylinderGeometry(0.07, 0.07, 2.4, 6).translate(0, 1.2, 0),
      new T.MeshLambertMaterial({ color: 0x8a8f95 }), n);
    const boitier = new T.InstancedMesh(new T.BoxGeometry(0.55, 0.75, 0.6).translate(0, 2.7, 0), new T.MeshLambertMaterial({ color: 0xc9cdd1 }), n);
    const m = new T.Matrix4();
    const q = new T.Quaternion();
    pris.forEach((r, i) => {
      q.setFromAxisAngle(new T.Vector3(0, 1, 0), r.ry + Math.PI);
      m.compose(new T.Vector3(r.x, 0, r.z), q, new T.Vector3(1, 1, 1));
      poteau.setMatrixAt(i, m);
      boitier.setMatrixAt(i, m);
    });
    poteau.count = boitier.count = pris.length;
    radarsMaille = new T.Group();
    radarsMaille.name = 'radars';
    radarsMaille.add(poteau, boitier);
    for (const o of [poteau, boitier]) o.frustumCulled = false;
    MW.scene.add(radarsMaille);
  }

  function surveillerRadars(dt, p, a) {
    if (!p.enVoiture) return;
    for (const r of api.radars) {
      r.flash = Math.max(0, r.flash - dt);
      if (Math.abs(p.x - r.x) > 40 || Math.abs(p.z - r.z) > 40 || r.flash > 0) continue;
      /* le joueur passe devant le radar (moins de 25 m), dans le sens de la voie */
      const fx = Math.sin(r.ry);
      const fz = Math.cos(r.ry);
      const devant = (r.x - p.x) * fx + (r.z - p.z) * fz;
      const alignement = Math.sin(p.ry) * fx + Math.cos(p.ry) * fz;
      if (devant < 0 || devant > 25 || alignement < 0.5) continue;
      const kmh = Math.abs(p.v) * KMH;
      const limite = MWPOL.limiteAt(p.x, p.z);
      if (kmh > limite + 5) {
        r.flash = 20;
        MWPOL.flashRadar({ type: 'vitesse', exces: kmh - limite, limite, vitesse: kmh, radar: true }, r, !!a);
      }
    }
  }

  /* contrôle radar : une voiture arrêtée sur le bas-côté (ou sur la file de stationnement en ville) */
  let chronoRadar = 90;
  function poserControleRadar(p) {
    if (unites.some((u) => u.etat === 'radar')) return;
    const e = emplacement(p.x, p.z, 140, 260, (v) => v.cls !== 'chemin' && v.cls !== 'anneau' && v.len > 60, true);
    if (!e) return;
    /* décalage à droite de la voie, sur le bas-côté */
    const rx = -e.tz;
    const rz = e.tx;
    let ecart = 2.5;
    if (!e.voie.centre && typeof MWRN !== 'undefined') {
      const q = MWRN.nearest(e.x, e.z, 0);
      if (!q || !q.edge) return;
      ecart = Math.max(1.6, q.half - 1.2 - Math.abs(q.o));
    }
    const x = e.x + rx * ecart;
    const z = e.z + rz * ecart;
    if (MW.carHits && MW.carHits(x, z, Math.atan2(e.tx, e.tz))) return;
    const u = api.nouvelle(x, z, Math.atan2(e.tx, e.tz), 'radar');
    u.voie = e.voie;
    u.s = e.s;
  }

  /* ═══════════ Renforts ═══════════ */
  api.envoyer = function (x, z, o) {
    const opt = o || {};
    /* 1. une voiture garée au commissariat, s'il est assez près (elle n'ajoute aucune voiture) */
    const garee = unites.find((u) => u.etat === 'garee' && hyp(u.x - x, u.z - z) < 500);
    if (garee && !opt.derriere) {
      garee.place.unite = null;
      garee.place = null;
      return garee;
    }
    /* trop de voitures : on recycle une voiture libre lointaine hors de vue (patrouille, contrôle radar, voiture garée) ; un renfort
       d'une poursuite a droit à trois voitures de plus (les barrages en prennent deux), sinon il n'arriverait jamais */
    if (unites.length >= maxUnites() + (opt.renfort ? 3 : 0)) {
      const loin = unites.filter((u) => (u.etat === 'patrouille' || u.etat === 'repart' || u.etat === 'radar'
        || (u.etat === 'garee' && u.dJoueur > 150)) && !u.affaire && !dansLeChamp(u.x, u.z))
        .sort((a, b) => b.dJoueur - a.dJoueur)[0];
      if (!loin) return null;
      api.retirer(loin);
    }
    /* 2. par la route, hors du champ de vision */
    let e = null;
    if (opt.derriere) {
      const p = joueur();
      const q = MWPOLR.proche(p.x, p.z, p.ry, 18);
      if (q) {
        for (const d of [-90, -120, -70, -150]) {
          const c = MWPOLR.avancer(q.voie, q.s, d);
          const derriere = -((c.x - p.x) * Math.sin(p.ry) + (c.z - p.z) * Math.cos(p.ry));
          const memeSens = c.tx * Math.sin(p.ry) + c.tz * Math.cos(p.ry) > 0.3;
          if (derriere > 30 && memeSens && !unites.some((u) => hyp(u.x - c.x, u.z - c.z) < 15)) {
            e = c;
            break;
          }
        }
      }
    }
    if (!e && opt.derriere) {
      /* pas de place sur la voie du joueur (bout de rue) : une autre voie, mais derrière lui */
      const p = joueur();
      const fx = Math.sin(p.ry);
      const fz = Math.cos(p.ry);
      e = emplacement(x, z, 60, 180, (v) => v.cls !== 'chemin', true, (q) => (q.x - p.x) * fx + (q.z - p.z) * fz < -30);
    }
    if (!e) e = emplacement(x, z, 110, 240, (v) => v.cls !== 'chemin', true) || emplacement(x, z, 150, 300, null, false);
    if (!e) return null;
    const u = api.nouvelle(e.x, e.z, Math.atan2(e.tx, e.tz), 'patrouille');
    u.voie = e.voie;
    u.s = e.s;
    u.v = Math.min(18, MWPOLR.vitesse(e.voie));
    return u;
  };

  /* ═══════════ Conduite en poursuite ═══════════ */
  function vitessePoursuite() {
    const vm = (MW.drv && MW.drv.vm) || 22;
    const f = MW.vmFactor ? MW.vmFactor() : 1;
    return clamp(vm * f * 1.12 + 3, 24, 50);
  }

  /* Itinéraire d'une unité vers (voie, s) : dans son sens de marche, ou après un DEMI-TOUR si c'est bien plus court (une voiture de
     police en intervention fait demi-tour plutôt qu'un détour de deux kilomètres). */
  function itineraire(u, cible) {
    const route = (v) => v.genre !== 'demi';
    const devant = MWPOLR.proche(u.x, u.z, u.ry, 25, route) || MWPOLR.proche(u.x, u.z, null, 40, route);
    const derriere = MWPOLR.proche(u.x, u.z, u.ry + Math.PI, 18, route);
    let best = null;
    for (const [ici, penalite] of [[devant, 0], [derriere, 45 + Math.abs(u.v) * 3]]) {
      if (!ici) continue;
      const ch = MWPOLR.itineraire(ici.voie, ici.s, cible.voie, cible.s);
      if (!ch) continue;
      const L = MWPOLR.longueur(ch, ici.s, cible.s) + penalite;
      if (!best || L < best.L) best = { ch, L };
    }
    return best ? best.ch : null;
  }

  /* roule vers (voie, s) par les routes ; recalcule l'itinéraire régulièrement */
  function allerPar(u, dt, cible, vitesse, o) {
    const opt = o || {};
    u.tChemin = (u.tChemin || 0) - dt;
    if (!u.chemin || u.tChemin <= 0 || u.cibleVoie !== cible.voie) {
      u.tChemin = 1.2 + hasard() * 0.4;
      u.chemin = itineraire(u, cible);
      u.ic = 0;
      u.cibleVoie = cible.voie;
    }
    if (!u.chemin) {
      /* hors du graphe (ou pas d'itinéraire) : tout droit vers la cible */
      return MWPOLV.piloter(u, dt, cible.x, cible.z, Math.min(vitesse, 14), { arret: opt.arret, ignore: opt.ignore });
    }
    /* dépassement : un obstacle lent devant → on se décale à gauche si la voie de gauche est libre */
    const ob = u.obstacle;
    if (ob && ob.genre !== 'joueur' && ob.d < 22 && ob.v < u.v - 2) u.depasse = 3.6;
    else if (u.depasse > 0) u.depasse = Math.max(0, u.depasse - dt * 1.2);
    const regard = clamp(6 + Math.abs(u.v) * 0.45, 6, 26);
    const pt = MWPOLV.viser(u, regard, u.depasse || 0);
    if (!pt) return MWPOLV.piloter(u, dt, cible.x, cible.z, vitesse, opt);
    const arret = opt.arret && pt.fin < 40;
    const v = Math.min(vitesse, pt.virage, arret ? Math.sqrt(2 * 5 * Math.max(0, pt.fin - 2)) : 1e9);
    MWPOLV.piloter(u, dt, pt.x, pt.z, v, { ignore: opt.ignore, contact: opt.contact });
    return pt.fin;
  }

  /* point de la route juste devant le joueur (pour y aller par les routes) */
  function cibleJoueur(p, avance) {
    /* une voie de rue, pas un raccord de carrefour (sinon, au milieu d'un carrefour, la police prendrait le virage) */
    const q = MWPOLR.proche(p.x, p.z, p.enVoiture && Math.abs(p.v) > 1 ? p.ry : null, 22, (v) => v.genre === 'rue')
      || MWPOLR.proche(p.x, p.z, null, 22);
    if (!q) return null;
    return MWPOLR.avancer(q.voie, q.s, avance || 0);
  }

  function suivre(u, dt, a, p) {
    const d = hyp(p.x - u.x, p.z - u.z);
    const fx = Math.sin(p.ry);
    const fz = Math.cos(p.ry);
    const lx = Math.cos(p.ry);
    const lz = -Math.sin(p.ry);
    const vp = Math.abs(p.v);
    const vmax = vitessePoursuite();
    if (d < 45 && u.voitJoueur) {
      /* contact visuel proche : on serre le joueur, sans jamais l'emboutir (il reste un obstacle pour le pilote) */
      if (vp < 1.5) {
        const devant = (u.x - p.x) * fx + (u.z - p.z) * fz;
        const pt = devant > -2 ? { x: p.x + lx * 4.5 - fx * 2, z: p.z + lz * 4.5 - fz * 2 } : { x: p.x - fx * 6.5, z: p.z - fz * 6.5 };
        MWPOLV.piloter(u, dt, pt.x, pt.z, 9, { arret: devant <= -2 });
        return;
      }
      const rel = (u.x - p.x) * fx + (u.z - p.z) * fz;
      if (a.niveau >= 2 && d < 26 && vp > 5 && u.role === 'suiveur') {
        if (rel < 1.5) {
          /* on remonte à sa hauteur, par la gauche */
          const pt = { x: p.x + fx * 7 + lx * 3.6, z: p.z + fz * 7 + lz * 3.6 };
          MWPOLV.piloter(u, dt, pt.x, pt.z, Math.min(vmax, vp + 7));
        } else {
          /* devant lui : on se rabat dans sa voie et on ralentit (on lui coupe la route) */
          const pt = { x: p.x + fx * 13, z: p.z + fz * 13 };
          MWPOLV.piloter(u, dt, pt.x, pt.z, Math.max(0, vp - 5));
        }
        return;
      }
      if (u.role === 'flanc' && d < 30) {
        const pt = { x: p.x - fx * 5 - lx * 3.2, z: p.z - fz * 5 - lz * 3.2 };
        MWPOLV.piloter(u, dt, pt.x, pt.z, Math.min(vmax, vp + 5));
        return;
      }
      /* dans son sillage, en anticipant sa position ; plus vite s'il est loin, à sa vitesse quand on est collé */
      const k = clamp(d / 25, 0.2, 1.2);
      const pt = { x: p.x + fx * p.v * k - fx * 5, z: p.z + fz * p.v * k - fz * 5 };
      MWPOLV.piloter(u, dt, pt.x, pt.z, Math.min(vmax, vp + clamp((d - 9) * 0.6, -3, 10)));
      return;
    }
    const c = cibleJoueur(p, Math.min(25, vp * 1.2));
    if (c) allerPar(u, dt, c, vmax);
    else MWPOLV.piloter(u, dt, p.x, p.z, Math.min(vmax, 16));
  }

  /* intercepteur : vise le point où le joueur sera, à un horizon qu'il peut tenir */
  function intercepter(u, dt, a, p) {
    const vp = Math.abs(p.v);
    const vmax = vitessePoursuite();
    u.tInter = (u.tInter || 0) - dt;
    if (u.tInter <= 0 || !u.inter) {
      u.tInter = 1.0;
      u.inter = null;
      if (vp > 4) {
        const ici = MWPOLR.proche(u.x, u.z, u.ry, 25) || MWPOLR.proche(u.x, u.z, null, 40);
        for (const t of [3, 5, 7, 10, 14]) {
          const P = MWPOLR.prevoir(p.x, p.z, p.ry, vp, t);
          if (!P || !ici) break;
          const ch = itineraire(u, P);
          if (!ch) continue;
          const L = MWPOLR.longueur(ch, MWPOLR.projeter(ch[0], u.x, u.z).s, P.s);
          if (L / (vmax * 0.85) < t) {
            u.inter = P;
            u.chemin = ch;
            u.ic = 0;
            u.cibleVoie = P.voie;
            u.tChemin = 1.5;
            break;
          }
        }
      }
    }
    const d = hyp(p.x - u.x, p.z - u.z);
    /* le joueur est passé (ou rien à intercepter) : on le suit */
    const fx = Math.sin(p.ry);
    const fz = Math.cos(p.ry);
    const passe = ((u.x - p.x) * fx + (u.z - p.z) * fz) < -4;
    if (!u.inter || (passe && d < 40) || vp < 4) {
      suivre(u, dt, a, p);
      return;
    }
    const fin = allerPar(u, dt, u.inter, vmax, { arret: true });
    u.enPlace = fin < 6 && Math.abs(u.v) < 2;
  }

  /* Recherche : les unités se partagent le travail. Une va au DERNIER POINT CONNU (jusque hors de la route s'il le faut), une autre file
     dans la DIRECTION DE FUITE (là où le joueur allait), les autres quadrillent la zone, chacune vers le point le plus éloigné des
     points déjà pris. */
  function pointDeRecherche(u, a) {
    const z = a.zone;
    const d = a.derniere;
    const pris = (genre) => a.engagees.some((o) => o !== u && o.pointRecherche && o.pointRecherche.genre === genre);
    if (d && !pris('dernier') && !u.dernierVu) {
      u.dernierVu = true;
      /* d'abord le point de route le plus proche, puis (fin) le point exact */
      const q = MWPOLR.proche(d.x, d.z, null, 40, (v) => v.genre === 'rue');
      const bord = q ? MWPOLR.at(q.voie, q.s) : { x: d.x, z: d.z };
      return { x: bord.x, z: bord.z, voie: q ? q.voie : null, s: q ? q.s : 0, fin: { x: d.x, z: d.z }, genre: 'dernier' };
    }
    if (d && !pris('suite')) {
      const suite = MWPOLR.prevoir(d.x, d.z, d.ry, Math.max(10, Math.abs(d.v)), 5);
      if (suite) return Object.assign(suite, { genre: 'suite' });
    }
    const pts = MWPOLR.points(z.x, z.z, 0, Math.max(40, z.r), 4, (v) => v.cls !== 'chemin');
    let best = null;
    for (const q of pts) {
      let m = 1e9;
      for (const o of a.engagees) if (o !== u && o.pointRecherche) m = Math.min(m, hyp(o.pointRecherche.x - q.x, o.pointRecherche.z - q.z));
      if (!best || m > best.m) best = { q, m };
    }
    return best ? Object.assign(best.q, { genre: 'zone' }) : { x: z.x, z: z.z, voie: null, genre: 'zone' };
  }

  function chercher(u, dt, a) {
    if (!a.zone) return;
    u.tRecherche = (u.tRecherche || 0) - dt;
    let c = u.pointRecherche;
    const arrive = c && hyp(c.x - u.x, c.z - u.z) < 12;
    if (c && arrive && c.fin) {
      /* au bord de la route, près du dernier point connu : on va voir de plus près, hors de la route */
      c = u.pointRecherche = { x: c.fin.x, z: c.fin.z, voie: null, genre: 'dernier' };
      u.tRecherche = 10;
    } else if (!c || u.tRecherche <= 0 || arrive) {
      c = u.pointRecherche = pointDeRecherche(u, a);
      u.tRecherche = c.genre === 'zone' ? 18 : 14;
    }
    if (c.voie) allerPar(u, dt, c, 17);
    else MWPOLV.piloter(u, dt, c.x, c.z, 8, { arret: true });
  }

  /* ═══════════ Barrages ═══════════ */
  function poserBarrage(a, p) {
    const pts = MWPOLR.fuites(p.x, p.z, p.ry, 150 + hasard() * 50);
    let pose = false;
    for (const e of pts) {
      if (a.barrages.length >= barragesVoulus(a)) break;
      const d = hyp(e.x - p.x, e.z - p.z);
      if (d < 90 || (dansLeChamp(e.x, e.z) && d < 140)) continue;
      if (a.barrages.some((b) => hyp(b.x - e.x, b.z - e.z) < 60)) continue;
      if (unites.length + 2 > maxUnites() + 5) break;   /* même marge que les renforts d'une poursuite (+3), plus les deux voitures */
      /* deux voitures en travers : une sur la file du joueur, une sur l'autre file */
      const travers = Math.atan2(e.tx, e.tz) + Math.PI / 2;
      const voitures = [];
      for (const dec of [0, 3.4]) {
        const x = e.x + e.tz * dec;
        const z = e.z - e.tx * dec;
        const u = api.nouvelle(x, z, travers + (dec ? 0.25 : -0.2), 'barrage');
        u.lumieres = true;
        u.sirene = false;
        u.affaire = a;
        voitures.push(u);
      }
      a.barrages.push({ x: e.x, z: e.z, voitures });
      pose = true;
    }
    if (pose) MW.toast('Police : un barrage vous attend plus loin !', 'crit');
    return pose;
  }

  function barragesVoulus(a) {
    return a.niveau >= 5 ? 2 : a.niveau >= 3 ? 1 : 0;
  }

  function retirerBarrages(a, tous) {
    const p = joueur();
    a.barrages = a.barrages.filter((b) => {
      const d = hyp(b.x - p.x, b.z - p.z);
      const loin = d > 380 || (tous && (d > 120 || !dansLeChamp(b.x, b.z)));
      if (!loin && !tous) return true;
      if (tous && !loin) {
        /* encore en vue : les voitures du barrage repartent normalement */
        for (const u of b.voitures) liberer(u);
        return false;
      }
      for (const u of b.voitures) if (!u.retiree) api.retirer(u);
      return false;
    });
  }

  /* ═══════════ Poursuite ═══════════ */
  /* voitures engagées selon le niveau de recherche (hors barrages) : la poursuite monte progressivement */
  const NOMBRE_PAR_NIVEAU = [1, 1, 2, 3, 4];

  function engager(a, u) {
    if (u.etat === 'garee' || u.etat === 'radar' || u.etat === 'patrouille' || u.etat === 'repart' || u.etat === 'barrage') {
      u.etat = 'poursuite';
      u.affaire = a;
      u.lumieres = true;
      u.sirene = true;
      u.chemin = null;
      u.voie = null;
      MWPOLV.physique(u);
      absorberChoc(u);
    }
    if (!a.engagees.includes(u)) a.engagees.push(u);
  }
  api.engager = engager;

  api.poursuivre = function (a, dt) {
    const p = joueur();
    a.engagees = a.engagees.filter((u) => !u.retiree);
    a.barrages = a.barrages || [];
    if (a.unite && !a.engagees.includes(a.unite) && !a.unite.retiree) engager(a, a.unite);
    /* regard : toutes les 0,25 s */
    a.tRegard = (a.tRegard || 0) - dt;
    if (a.tRegard <= 0) {
      a.tRegard = 0.25;
      let vu = false;
      for (const u of a.engagees) {
        u.voitJoueur = api.voit(u, p.x, p.z);
        if (u.voitJoueur) vu = true;
      }
      for (const b of a.barrages) for (const u of b.voitures) if (api.voit(u, p.x, p.z)) vu = true;
      /* une patrouille libre qui croise le joueur rejoint la poursuite */
      const t = api.temoin(p.x, p.z);
      if (t && a.niveau >= 2) {
        engager(a, t);
        vu = true;
      }
      const etaitVu = a.vu;
      a.vu = vu;
      if (vu) {
        a.derniere = { x: p.x, z: p.z, ry: p.ry, v: p.v, t: a.t };
        a.perdu = 0;
        a.zone = null;
        if (!etaitVu && a.vuUneFois) a.retrouve = true;
        a.vuUneFois = true;
      } else {
        a.perdu += 0.25;
        const d = a.derniere || { x: p.x, z: p.z, ry: p.ry, v: 0 };
        const glisse = Math.min(a.perdu, 4) * Math.abs(d.v) * 0.6;
        a.zone = {
          x: d.x + Math.sin(d.ry) * glisse, z: d.z + Math.cos(d.ry) * glisse,
          r: clamp(45 + 18 * a.niveau + 4 * a.perdu, 50, 280),
        };
      }
    }
    /* renforts */
    a.tRenfort = (a.tRenfort || 0) - dt;
    const voulues = NOMBRE_PAR_NIVEAU[clamp(a.niveau, 1, 5) - 1];
    if (a.engagees.length < voulues && a.tRenfort <= 0) {
      a.tRenfort = 9;
      const c = a.vu ? p : a.zone || p;
      const u = api.envoyer(c.x, c.z, { renfort: true });
      if (u) {
        engager(a, u);
        if (a.engagees.length > 1) MW.toast(`Police : renfort en route (${a.engagees.length} voitures).`, 'warn');
      }
    }
    /* rôles : deux fois par seconde */
    a.tRoles = (a.tRoles || 0) - dt;
    if (a.tRoles <= 0) {
      a.tRoles = 0.5;
      const tri = a.engagees.slice().sort((u, w) => hyp(u.x - p.x, u.z - p.z) - hyp(w.x - p.x, w.z - p.z));
      tri.forEach((u, i) => {
        if (!a.vu) u.role = 'recherche';
        else if (i === 0 || a.niveau < 2) u.role = 'suiveur';
        else if (i === 1) u.role = 'intercepteur';
        else if (i === 2) u.role = 'flanc';
        else u.role = i % 2 ? 'intercepteur' : 'suiveur';
        if (u.role !== 'recherche') {
          u.pointRecherche = null;
          u.dernierVu = false;
        }
      });
    }
    /* barrages */
    a.tBarrage = (a.tBarrage || 0) - dt;
    if (a.tBarrage <= 0) {
      a.tBarrage = 4;
      retirerBarrages(a, false);
      if (a.vu && a.barrages.length < barragesVoulus(a) && p.enVoiture && Math.abs(p.v) > 6) {
        if (poserBarrage(a, p)) a.tBarrage = 12;
      }
    }
    /* une voiture coincée longtemps (contre un mur, un trottoir) et hors de vue est remplacée par un renfort */
    for (const u of a.engagees.slice()) {
      u.coince = Math.abs(u.v) < 1 && u.dJoueur > 20 ? (u.coince || 0) + dt : 0;
      if (u.coince > 7 && !dansLeChamp(u.x, u.z)) {
        api.retirer(u);
        a.engagees.splice(a.engagees.indexOf(u), 1);
        a.tRenfort = 0;
      }
    }
    /* conduite */
    for (const u of a.engagees) {
      if (u.role === 'recherche') chercher(u, dt, a);
      else if (u.role === 'intercepteur') intercepter(u, dt, a, p);
      else suivre(u, dt, a, p);
    }
  };

  /* pendant le contrôle : les autres voitures s'arrêtent autour, gyrophares allumés */
  api.encercler = function (a, dt) {
    const p = joueur();
    let k = 0;
    for (const u of a.engagees) {
      if (u === a.unite || u.retiree) continue;
      k++;
      const ang = p.ry + Math.PI + (k % 2 ? 0.7 : -0.7) * Math.ceil(k / 2);
      const dist = 9 + 3 * Math.floor((k - 1) / 2);
      const x = p.x + Math.sin(ang) * dist;
      const z = p.z + Math.cos(ang) * dist;
      if (hyp(x - u.x, z - u.z) < 2.5 && Math.abs(u.v) < 0.5) continue;
      /* une voiture encore loin rejoint vite, puis approche au pas */
      MWPOLV.piloter(u, dt, x, z, hyp(x - u.x, z - u.z) > 40 ? 14 : 8, { arret: true, ignore: 'joueur' });
    }
  };

  function liberer(u) {
    u.etat = 'repart';
    u.lumieres = false;
    u.affaire = null;
    u.role = null;
    u.chemin = null;
    u.inter = null;
    u.pointRecherche = null;
    u.tRepart = 0;
    const q = MWPOLR.proche(u.x, u.z, u.ry, 30) || MWPOLR.proche(u.x, u.z, null, 40);
    if (q) {
      const fin = MWPOLR.avancer(q.voie, q.s, 160 + hasard() * 120, choisirPatrouille);
      u.chemin = fin.chemin;
      u.ic = 0;
    }
  }

  api.liberer = function (a) {
    for (const u of a.engagees) if (!u.retiree) liberer(u);
    retirerBarrages(a, true);
    a.engagees = [];
  };

  /* unité qui repart : roule doucement jusqu'au bout de son itinéraire, puis reprend la patrouille sur sa voie */
  function repartir(u, dt) {
    u.tRepart += dt;
    if (u.chemin) {
      const pt = MWPOLV.viser(u, clamp(6 + u.v * 0.45, 6, 20), 0);
      if (pt && pt.fin > 8) {
        MWPOLV.piloter(u, dt, pt.x, pt.z, Math.min(13, pt.virage));
        return;
      }
      const v = u.chemin[u.chemin.length - 1];
      const q = MWPOLR.projeter(v, u.x, u.z);
      if (q.d < 3) {
        u.voie = v;
        u.s = q.s;
        u.suivante = choisirPatrouille(v);
        u.etat = 'patrouille';
        u.chemin = null;
        return;
      }
    }
    MWPOLV.piloter(u, dt, u.x, u.z, 0, { arret: true });
    if (u.tRepart > 6 && !dansLeChamp(u.x, u.z)) api.retirer(u);
  }

  /* ═══════════ Chocs avec la voiture du joueur (js/40p, MWPHYS.ajouterVehicules) ═══════════
     Le joueur percute une voiture de police et la pousse selon les masses. Une voiture conduite par la physique (poursuite, départ)
     reçoit l'impulsion dans son propre état physique (une seule intégration) ; une voiture garée, arrêtée ou en patrouille sur sa
     voie glisse avec MWPHYS.avancerChoc. u.heurt garde la trace du choc pour js/62 (faute du joueur ou non). */
  const MASSE = 1550;
  const physiquePilote = (u) => !!u.phys && (u.etat === 'poursuite' || u.etat === 'repart');

  /* passe l'écart de choc (u.choc, js/40p) dans l'état physique de l'unité */
  function absorberChoc(u) {
    const o = u.choc;
    const s = u.phys;
    if (!o || !s) return;
    s.x = u.x;
    s.z = u.z;
    const fx = Math.sin(s.ry);
    const fz = Math.cos(s.ry);
    s.u += o.vx * fx + o.vz * fz;
    s.w = (s.w || 0) + o.vx * fz - o.vz * fx;
    s.r = (s.r || 0) + o.r;
    u.choc = null;
  }
  api.absorberChoc = absorberChoc;

  if (typeof MWPHYS !== 'undefined' && MWPHYS.ajouterVehicules) {
    MWPHYS.ajouterVehicules({
      liste: () => unites,
      decrire: (u, d) => {
        const fx = Math.sin(u.ry);
        const fz = Math.cos(u.ry);
        let vx = fx * u.v;
        let vz = fz * u.v;
        if (physiquePilote(u)) {
          vx += fz * (u.phys.w || 0);
          vz -= fx * (u.phys.w || 0);
        } else if (u.choc) {
          vx += u.choc.vx;
          vz += u.choc.vz;
        }
        return Object.assign(d, { x: u.x, z: u.z, ry: u.ry, L: u.spec.L, W: u.spec.W, m: MASSE, absolu: u.etat === 'patrouille', vx, vz });
      },
      apres: (u, imp) => {
        /* faute du joueur : l'essentiel de la vitesse de rapprochement venait de lui, pas de la voiture de police */
        const p = MW.playerCar();
        const dx = p.x - u.x;
        const dz = p.z - u.z;
        const d = Math.hypot(dx, dz) || 1;
        const versJoueur = (Math.sin(u.ry) * dx + Math.cos(u.ry) * dz) / d * u.v;
        const vitesse = imp ? imp.vitesse : 0;
        u.heurt = { vitesse, faute: vitesse > 3 && versJoueur < vitesse * 0.5, t: performance.now() };
        if (physiquePilote(u)) absorberChoc(u);
        majRect(u);
      },
    });
  }

  /* ═══════════ Boucle ═══════════ */
  let chronoPopulation = 0;
  let tEffets = 0;

  /* dans un bâtiment ou loin (brouillard) : on masque les voitures pour ne pas ajouter d'appels de dessin */
  let masqueDedans = false;
  function masquer(p) {
    const pl = MW.player();
    const ici = pl.inCar ? p : pl;
    const dedans = (MW.zones || []).some((z) => z.interior && Math.abs(ici.x - z.x) <= z.w / 2 && Math.abs(ici.z - z.z) <= z.d / 2);
    masqueDedans = dedans;
    const loin = MW.scene.fog ? MW.scene.fog.far + 15 : 260;
    for (const u of unites) {
      u.dJoueur = hyp(u.x - p.x, u.z - p.z);
      u.g.visible = !dedans && u.dJoueur < loin;
    }
    if (radarsMaille) radarsMaille.visible = !dedans;
    if (COM.g && dedans) COM.g.visible = false;   /* dans un bâtiment : pas d'appels de dessin en plus */
    return dedans;
  }

  api.tick = function (dt, a) {
    moyenneDt += (dt - moyenneDt) * 0.02;
    const p = joueur();
    majFrustum();
    construireCommissariat();
    poserRadars();
    MWPOLV.prechauffer(MW.renderer && MW.renderer());
    /* population */
    chronoPopulation -= dt;
    if (chronoPopulation <= 0) {
      chronoPopulation = 1.5;
      tirage.t -= 1.5;
      garerAuCommissariat(p);
      const libres = unites.filter((u) => u.etat === 'patrouille' || u.etat === 'repart');
      if (libres.length < api.voulues() && unites.length < maxUnites()) lancerPatrouille(p);
      for (const u of unites.slice()) {
        const d = hyp(u.x - p.x, u.z - p.z);
        const libre = u.etat === 'patrouille' || u.etat === 'radar' || (u.etat === 'repart' && !u.affaire);
        if (libre && d > 380 && !dansLeChamp(u.x, u.z)) api.retirer(u);
        else if (libre && d > 520) api.retirer(u);
        else if (u.etat === 'patrouille' && !u.voie && !u.chemin) api.retirer(u);
      }
      chronoRadar -= 1.5;
      if (chronoRadar <= 0 && !a) {
        /* contrôle radar : rare (une chance sur six toutes les cinq minutes), jamais en campagne ni en montagne */
        chronoRadar = 300;
        if (hasard() < 0.15 && api.presence(p.x, p.z) >= 0.4) poserControleRadar(p);
      }
    }
    surveillerRadars(dt, p, a);
    MWPOLV.obstacles(unites);
    for (const u of unites) {
      u.t += dt;
      if (u.etat === 'patrouille' && u.voie) conduirePatrouille(u, dt);
      else if (u.etat === 'repart') repartir(u, dt);
      /* voiture poussée par un choc (glisse, puis son conducteur repart) ; la patrouille reste arrêtée après un choc fort */
      if (u.choc && !physiquePilote(u) && MWPHYS.avancerChoc) {
        if (MWPHYS.avancerChoc(u, dt, u.etat === 'patrouille') && u.etat === 'patrouille') u.v = 0;
      }
      majRect(u);
    }
    const dedans = masquer(p);
    tEffets += dt;
    MWPOLV.effets(unites, tEffets, MW.isNight());
    MWPOLV.sirene(dt, dedans ? [] : unites, MW.cam);
    /* hook de js/53 : les voitures de la rue évitent les voitures de police */
    if (window.__mwvie && __mwvie.extra) {
      __mwvie.extra.length = 0;
      for (const u of unites) if (u.dJoueur < 170) __mwvie.extra.push({ x: u.x, z: u.z, ry: u.ry, L: u.spec.L, W: u.spec.W, v: u.v });
    }
  };

  api.majRect = majRect;
  api.dansLeChamp = (x, z) => dansLeChamp(x, z);

  /* ═══════════ Cartes ═══════════ */
  api.dessinerCarte = function (x, X, Y, mini, a) {
    const t = performance.now() / 1000;
    const flash = Math.floor(t * 4) % 2 === 0;
    if (a && a.zone && !a.vu) {
      const z = a.zone;
      const r = Math.abs(X(z.x + z.r) - X(z.x));
      x.save();
      x.fillStyle = flash ? 'rgba(220,40,40,.22)' : 'rgba(40,90,240,.22)';
      x.strokeStyle = flash ? 'rgba(255,70,70,.9)' : 'rgba(80,140,255,.9)';
      x.lineWidth = 2;
      x.setLineDash([6, 4]);
      x.beginPath();
      x.arc(X(z.x), Y(z.z), r, 0, 7);
      x.fill();
      x.stroke();
      x.restore();
    }
    if (!mini) {
      x.fillStyle = '#f3d34a';
      for (const r of api.radars) x.fillRect(X(r.x) - 3, Y(r.z) - 3, 6, 6);
    }
    for (const u of unites) {
      const px = X(u.x);
      const py = Y(u.z);
      const rr = mini ? 3.6 : 4.5;
      x.beginPath();
      x.arc(px, py, rr, 0, 7);
      x.fillStyle = u.lumieres ? ((flash + u.id) % 2 ? '#ff3b3b' : '#3b6bff') : '#1d3f8a';
      x.fill();
      x.lineWidth = 1.4;
      x.strokeStyle = '#fff';
      x.stroke();
    }
  };

  api.reset = function () {
    for (const u of unites.slice()) api.retirer(u);
    for (const pl of COM.places) pl.unite = null;
    MWPOLV.muet();
  };

  return api;
})();
window.__mwpolia = MWPOLIA;
