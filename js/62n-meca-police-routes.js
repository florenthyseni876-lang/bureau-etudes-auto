'use strict';
/* ─────────── Mode « Mécanicien » — POLICE : GRAPHE ROUTIER (itinéraires, interception, barrages) ───────────
   La police roule partout où le joueur peut rouler : dans la grille du centre-ville (js/40, js/53) et sur toutes les routes des
   régions (autoroute, nationales, départementales, rues de village : voies de js/45rn, MWR.lanes). Ce module réunit les deux dans un
   seul graphe de VOIES orientées (une voie = une file dans un sens, une ligne brisée), relié par des RACCORDS dans les carrefours :
     · centre-ville : une voie par rue, par sens et par îlot (on roule à droite, à 3,2 m de l'axe, comme js/53), des raccords dans
       chaque carrefour (tout droit, à gauche, à droite) et un demi-tour au bout des rues en impasse ;
     · régions : les voies de MWR.lanes telles quelles (leur sens est lu dans leurs points : si js/45rn corrige un sens, la police suit) ;
     · coutures : là où une rue du centre débouche sur une nationale, un raccord relie le bout d'une voie au début de l'autre.
   Le graphe est construit une fois, au premier besoin (quelques millisecondes). Un index spatial (cases de 40 m) répond aux requêtes.

   Recherche d'itinéraire : A* sur les voies (coût = temps de parcours à la vitesse de la route, plus vite sur l'autoroute), limité
   en nombre d'étapes pour ne jamais bloquer une image. Prédiction : depuis la voie du joueur, on avance de la distance qu'il parcourra,
   en prenant à chaque carrefour la sortie la plus dans l'axe (le plus probable) ; on obtient aussi les AXES DE FUITE (toutes les
   sorties du prochain carrefour) pour poser des barrages.

   ═══ API `MWPOLR` (aussi `window.__mwpolr`) ═══
   MWPOLR.voies()                    toutes les voies {id, pts:[[x,z]…], len, next:[voie], prev:[voie], limit (km/h), cls, genre
                                     ('rue'|'raccord'|'demi'), centre (vrai : grille du centre)} ; construit le graphe au premier appel
   MWPOLR.at(voie, s)                {x, z, tx, tz} : point et tangente unitaire à l'abscisse s (m)
   MWPOLR.projeter(voie, x, z)       {s, d, lat} : abscisse du point le plus proche, distance, côté (lat > 0 : à gauche du sens de marche)
   MWPOLR.proche(x, z, ry, rayon, f) {voie, s, d} : voie la plus proche (si ry est donné, dans le sens de ry ; f(voie) filtre), ou null
   MWPOLR.longueur(chemin, s0, s1)   longueur (m) d'un itinéraire, de l'abscisse s0 sur sa première voie à s1 sur la dernière
   MWPOLR.itineraire(a, sa, b, sb)   A* de (voie a, abscisse sa) à (voie b, abscisse sb) → [voie…] (a en tête, b en queue) ou null
   MWPOLR.avancer(voie, s, d, choix) {voie, s, x, z, tx, tz, chemin:[voie…]} : point situé d frontières de voies plus loin (choix(voie) choisit
                                     la suivante ; par défaut la plus dans l'axe) ; d < 0 recule (voies précédentes)
   MWPOLR.prevoir(x, z, ry, v, t)    position probable du joueur dans t secondes (même format), ou null hors route
   MWPOLR.fuites(x, z, ry, d)        points d'appui des barrages : un par sortie du prochain carrefour, à d mètres devant → [{voie, s, x, z, tx, tz}]
   MWPOLR.points(x, z, rmin, rmax, n, filtre)  n points pris au hasard sur les voies (genre 'rue') dans la couronne rmin..rmax
   MWPOLR.vitesse(voie)              vitesse de croisière (m/s) de la voie
   MWPOLR.hasard                     fonction de tirage (Math.random), remplaçable pour les tests */
const MWPOLR = (() => {
  const api = { hasard: Math.random };
  const KMH = 3.6;
  const CASE = 40;
  const VOIE = 3.2;                          /* décalage des files du centre (comme js/53) */
  const AXES = [-150, 0, 150];               /* axes des rues du centre (js/40) */
  const BOUT = 284;                          /* fin des rues en impasse du centre */
  const SORTIE = 300;                        /* les rues qui continuent en nationale vont jusqu'au bord du centre */
  const DEMI_CARREFOUR = 9;
  const hyp = Math.hypot;

  let voies = null;
  let grille = null;
  let numero = 0;

  /* ═══════════ Lignes brisées ═══════════ */
  function voieDe(pts, o) {
    const cum = [0];
    for (let i = 1; i < pts.length; i++) cum.push(cum[i - 1] + hyp(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]));
    const v = Object.assign({ id: 'p' + numero++, pts, cum, len: cum[cum.length - 1], next: [], prev: [], limit: 50, cls: 'rue', genre: 'rue' }, o);
    let x0 = 1e9, z0 = 1e9, x1 = -1e9, z1 = -1e9;
    for (const p of pts) {
      x0 = Math.min(x0, p[0]); z0 = Math.min(z0, p[1]); x1 = Math.max(x1, p[0]); z1 = Math.max(z1, p[1]);
    }
    v.bb = [x0, z0, x1, z1];
    return v;
  }

  api.at = function (v, s) {
    const p = v.pts;
    const c = v.cum;
    if (s <= 0 || p.length < 2) {
      const l = hyp(p[1][0] - p[0][0], p[1][1] - p[0][1]) || 1;
      return { x: p[0][0], z: p[0][1], tx: (p[1][0] - p[0][0]) / l, tz: (p[1][1] - p[0][1]) / l };
    }
    let lo = 0;
    let hi = c.length - 1;
    if (s >= v.len) lo = hi - 1;
    else {
      while (hi - lo > 1) {
        const m = (lo + hi) >> 1;
        if (c[m] <= s) lo = m;
        else hi = m;
      }
    }
    const a = p[lo];
    const b = p[lo + 1];
    const l = c[lo + 1] - c[lo] || 1;
    const k = Math.min(1, (s - c[lo]) / l);
    return { x: a[0] + (b[0] - a[0]) * k, z: a[1] + (b[1] - a[1]) * k, tx: (b[0] - a[0]) / l, tz: (b[1] - a[1]) / l };
  };

  api.projeter = function (v, x, z) {
    const p = v.pts;
    let best = { s: 0, d: 1e9, lat: 0 };
    for (let i = 0; i < p.length - 1; i++) {
      const ax = p[i][0], az = p[i][1], dx = p[i + 1][0] - ax, dz = p[i + 1][1] - az;
      const l2 = dx * dx + dz * dz || 1;
      const k = Math.max(0, Math.min(1, ((x - ax) * dx + (z - az) * dz) / l2));
      const qx = ax + dx * k, qz = az + dz * k, d = hyp(x - qx, z - qz);
      if (d < best.d) {
        const l = Math.sqrt(l2);
        /* gauche du sens de marche (tx, tz) : (tz, −tx) en repère du jeu (x est, z sud) */
        best = { s: v.cum[i] + k * l, d, lat: ((x - qx) * dz - (z - qz) * dx) / l };
      }
    }
    return best;
  };

  /* courbe de Bézier quadratique p0 → p2 (contrôle p1), n segments */
  function bezier(p0, p1, p2, n) {
    const out = [];
    for (let i = 0; i <= n; i++) {
      const t = i / n, u = 1 - t;
      out.push([u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0], u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1]]);
    }
    return out;
  }

  /* raccord entre la fin de la voie a et le début de la voie b (courbe tangente aux deux) */
  function raccorder(a, b, genre) {
    const e = a.pts[a.pts.length - 1];
    const d = b.pts[0];
    const ta = api.at(a, a.len);
    const tb = api.at(b, 0);
    const dist = hyp(d[0] - e[0], d[1] - e[1]);
    let pts;
    const croise = ta.tx * tb.tz - ta.tz * tb.tx;
    if (genre === 'demi') {
      const k = 4.5;
      pts = bezier(e, [e[0] + ta.tx * k * 2 + (d[0] - e[0]) / 2, e[1] + ta.tz * k * 2 + (d[1] - e[1]) / 2], d, 10);
    } else if (Math.abs(croise) < 0.2) {
      pts = [e, d];
    } else {
      /* contrôle = intersection des deux tangentes */
      const den = ta.tx * tb.tz - ta.tz * tb.tx;
      const k = ((d[0] - e[0]) * tb.tz - (d[1] - e[1]) * tb.tx) / den;
      const c = k > 0 && k < dist * 1.5 ? [e[0] + ta.tx * k, e[1] + ta.tz * k] : [(e[0] + d[0]) / 2, (e[1] + d[1]) / 2];
      pts = bezier(e, c, d, 8);
    }
    const r = voieDe(pts, { genre: genre || 'raccord', limit: Math.min(a.limit, b.limit, 40), cls: a.cls, centre: a.centre && b.centre });
    a.next.push(r);
    r.prev.push(a);
    r.next.push(b);
    b.prev.push(r);
    return r;
  }

  /* ═══════════ Grille du centre-ville ═══════════ */
  function centre(liste) {
    const entrees = [];      /* voies qui arrivent dans un carrefour : {voie, cle} */
    const sorties = [];      /* voies qui en partent */
    const bouts = [];
    for (const horiz of [true, false]) {
      for (const c of AXES) {
        const sortieLibre = c === 0;     /* l'axe 0 continue en nationale aux deux bouts */
        const lim = sortieLibre ? SORTIE : BOUT;
        const arrets = [-lim].concat(AXES, [lim]);
        for (const dir of [1, -1]) {
          const lat = horiz ? c + dir * VOIE : c - dir * VOIE;
          for (let i = 0; i < arrets.length - 1; i++) {
            const a = arrets[i] + (i === 0 ? 0 : DEMI_CARREFOUR);
            const b = arrets[i + 1] - (i === arrets.length - 2 ? 0 : DEMI_CARREFOUR);
            const de = dir > 0 ? a : b;
            const vers = dir > 0 ? b : a;
            const p0 = horiz ? [de, lat] : [lat, de];
            const p1 = horiz ? [vers, lat] : [lat, vers];
            const v = voieDe([p0, p1], { limit: 50, cls: 'rue', centre: true, axe: horiz ? 'x' : 'z', ligne: c, dir });
            liste.push(v);
            const kDebut = dir > 0 ? arrets[i] : arrets[i + 1];
            const kFin = dir > 0 ? arrets[i + 1] : arrets[i];
            if (Math.abs(kFin) < 200) entrees.push({ voie: v, cle: horiz ? kFin + '|' + c : c + '|' + kFin });
            else bouts.push({ voie: v, fin: true, sortieLibre });
            if (Math.abs(kDebut) < 200) sorties.push({ voie: v, cle: horiz ? kDebut + '|' + c : c + '|' + kDebut });
            else bouts.push({ voie: v, fin: false, sortieLibre });
          }
        }
      }
    }
    /* carrefours : chaque entrée vers chaque sortie, sauf le demi-tour */
    for (const e of entrees) {
      for (const s of sorties) {
        if (s.cle !== e.cle) continue;
        const te = api.at(e.voie, e.voie.len);
        const ts = api.at(s.voie, 0);
        if (te.tx * ts.tx + te.tz * ts.tz < -0.5) continue;
        liste.push(raccorder(e.voie, s.voie, 'raccord'));
      }
    }
    /* impasses : demi-tour au bout (pas aux sorties vers les nationales, raccordées plus loin) */
    for (const b of bouts) {
      if (!b.fin || b.sortieLibre) continue;
      const v = b.voie;
      const fin = v.pts[v.pts.length - 1];
      const retour = liste.find((w) => w.centre && w.genre === 'rue' && w.axe === v.axe && w.ligne === v.ligne && w.dir === -v.dir
        && hyp(w.pts[0][0] - fin[0], w.pts[0][1] - fin[1]) < VOIE * 2 + 1);
      if (retour) liste.push(raccorder(v, retour, 'demi'));
    }
  }

  /* ═══════════ Voies des régions ═══════════ */
  function regions(liste) {
    if (typeof MWR === 'undefined' || !MWR.lanes) return;
    const parSource = new Map();
    for (const l of MWR.lanes) {
      if (!l.pts || l.pts.length < 2) continue;
      const v = voieDe(l.pts.map((p) => [p[0], p[1]]), {
        limit: l.limit || 50, cls: l.cls || 'rue', genre: l.kind === 'conn' ? 'raccord' : 'rue', source: l, centre: false,
      });
      parSource.set(l, v);
      liste.push(v);
    }
    for (const [l, v] of parSource) {
      for (const n of l.next || []) {
        const w = parSource.get(n);
        if (w && !v.next.includes(w)) {
          v.next.push(w);
          w.prev.push(v);
        }
      }
    }
  }

  /* coutures entre les bouts des rues du centre et les nationales qui en partent */
  function coudre(liste) {
    const bouts = liste.filter((v) => v.genre === 'rue' && !v.next.length);
    const debuts = liste.filter((v) => v.genre === 'rue' && !v.prev.length);
    for (const a of bouts) {
      const e = a.pts[a.pts.length - 1];
      if (Math.abs(e[0]) > 360 || Math.abs(e[1]) > 360) continue;
      const ta = api.at(a, a.len);
      let best = null;
      for (const b of debuts) {
        if (b.centre === a.centre || b === a) continue;
        const d = b.pts[0];
        const dist = hyp(d[0] - e[0], d[1] - e[1]);
        if (dist > 30) continue;
        const tb = api.at(b, 0);
        if (ta.tx * tb.tx + ta.tz * tb.tz < 0.3) continue;
        if (!best || dist < best.dist) best = { b, dist };
      }
      if (best) liste.push(raccorder(a, best.b, 'raccord'));
    }
  }

  function indexer(liste) {
    grille = new Map();
    for (const v of liste) {
      const p = v.pts;
      for (let i = 0; i < p.length - 1; i++) {
        const n = Math.max(1, Math.ceil(hyp(p[i + 1][0] - p[i][0], p[i + 1][1] - p[i][1]) / (CASE / 2)));
        for (let k = 0; k <= n; k++) {
          const x = p[i][0] + (p[i + 1][0] - p[i][0]) * k / n;
          const z = p[i][1] + (p[i + 1][1] - p[i][1]) * k / n;
          const cle = Math.floor(x / CASE) + '|' + Math.floor(z / CASE);
          let c = grille.get(cle);
          if (!c) grille.set(cle, (c = []));
          if (c[c.length - 1] !== v) c.push(v);
        }
      }
    }
  }

  api.voies = function () {
    if (voies) return voies;
    const liste = [];
    centre(liste);
    regions(liste);
    coudre(liste);
    indexer(liste);
    voies = liste;
    return voies;
  };

  /* ═══════════ Requêtes ═══════════ */
  function autour(x, z, r, f) {
    api.voies();
    const vus = new Set();
    const n = Math.ceil(r / CASE);
    const cx = Math.floor(x / CASE);
    const cz = Math.floor(z / CASE);
    for (let i = -n; i <= n; i++) {
      for (let k = -n; k <= n; k++) {
        const c = grille.get((cx + i) + '|' + (cz + k));
        if (!c) continue;
        for (const v of c) {
          if (vus.has(v)) continue;
          vus.add(v);
          f(v);
        }
      }
    }
  }

  api.proche = function (x, z, ry, rayon, filtre) {
    let best = null;
    const fx = ry == null ? 0 : Math.sin(ry);
    const fz = ry == null ? 0 : Math.cos(ry);
    autour(x, z, rayon || 20, (v) => {
      if (filtre && !filtre(v)) return;
      const q = api.projeter(v, x, z);
      if (q.d > (rayon || 20)) return;
      let score = q.d + (v.genre === 'demi' ? 6 : 0);
      if (ry != null) {
        const t = api.at(v, q.s);
        const alignement = t.tx * fx + t.tz * fz;
        if (alignement < -0.2) return;
        score += (1 - alignement) * 6;
      }
      if (!best || score < best.score) best = { voie: v, s: q.s, d: q.d, score };
    });
    return best;
  };

  api.longueur = function (ch, s0, s1) {
    if (!ch || !ch.length) return 1e9;
    if (ch.length === 1) return Math.max(0, s1 - s0);
    let L = ch[0].len - s0 + s1;
    for (let i = 1; i < ch.length - 1; i++) L += ch[i].len;
    return L;
  };

  api.vitesse = (v) => Math.max(6, Math.min(v.limit, 130) / KMH);

  /* tas binaire minimal pour A* */
  function Tas() {
    const a = [];
    return {
      vide: () => !a.length,
      mettre(o) {
        a.push(o);
        let i = a.length - 1;
        while (i > 0) {
          const p = (i - 1) >> 1;
          if (a[p].f <= a[i].f) break;
          [a[p], a[i]] = [a[i], a[p]];
          i = p;
        }
      },
      prendre() {
        const top = a[0];
        const fin = a.pop();
        if (a.length) {
          a[0] = fin;
          let i = 0;
          for (;;) {
            const l = 2 * i + 1, r = l + 1;
            let m = i;
            if (l < a.length && a[l].f < a[m].f) m = l;
            if (r < a.length && a[r].f < a[m].f) m = r;
            if (m === i) break;
            [a[m], a[i]] = [a[i], a[m]];
            i = m;
          }
        }
        return top;
      },
    };
  }

  api.itineraire = function (a, sa, b, sb) {
    if (!a || !b) return null;
    if (a === b && sb >= sa - 1) return [a];
    const cible = api.at(b, sb);
    const VMAX = 130 / KMH;
    const cout = new Map();
    const parent = new Map();
    const tas = Tas();
    const depart = (a.len - sa) / api.vitesse(a);
    cout.set(a, depart);
    tas.mettre({ v: a, g: depart, f: depart });
    let etapes = 0;
    while (!tas.vide() && etapes++ < 6000) {
      const n = tas.prendre();
      if (n.g > cout.get(n.v) + 1e-6) continue;
      for (const w of n.v.next) {
        const demi = w.genre === 'demi' ? 8 : 0;
        if (w === b) {
          const g = n.g + sb / api.vitesse(w);
          if (!cout.has(b) || g < cout.get(b) || b === a) {
            cout.set(b, g);
            parent.set(b, n.v);
            tas.mettre({ v: b, g, f: g, fin: true });
          }
          continue;
        }
        const g = n.g + w.len / api.vitesse(w) + demi;
        if (cout.has(w) && cout.get(w) <= g) continue;
        cout.set(w, g);
        parent.set(w, n.v);
        const e = w.pts[w.pts.length - 1];
        tas.mettre({ v: w, g, f: g + hyp(e[0] - cible.x, e[1] - cible.z) / VMAX });
      }
      if (parent.has(b) && tas.vide()) break;
      if (parent.has(b) && n.f >= cout.get(b)) break;
    }
    if (!parent.has(b)) return null;
    /* on remonte les parents jusqu'au départ (si a = b, le chemin fait une boucle : on part du parent de b) */
    const chemin = [b];
    let v = parent.get(b);
    let garde = 0;
    while (v && v !== a && garde++ < 2000) {
      chemin.unshift(v);
      v = parent.get(v);
    }
    if (v !== a) return null;
    chemin.unshift(a);
    return chemin;
  };

  /* voie suivante la plus dans l'axe (le conducteur va le plus souvent tout droit) */
  function toutDroit(v) {
    if (!v.next.length) return null;
    const t = api.at(v, v.len);
    let best = null;
    for (const w of v.next) {
      const u = api.at(w, Math.min(w.len, 12));
      const fin = w.genre === 'raccord' && w.next[0] ? api.at(w.next[0], 4) : u;
      const score = t.tx * fin.tx + t.tz * fin.tz - (w.genre === 'demi' ? 3 : 0);
      if (!best || score > best.score) best = { w, score };
    }
    return best.w;
  }

  api.avancer = function (voie, s, d, choix) {
    let v = voie;
    let pos = s + d;
    const chemin = [v];
    let garde = 0;
    while (pos > v.len && garde++ < 80) {
      const w = (choix || toutDroit)(v);
      if (!w) {
        pos = v.len;
        break;
      }
      pos -= v.len;
      v = w;
      chemin.push(v);
    }
    while (pos < 0 && garde++ < 80) {
      /* en arrière, jamais par un demi-tour (on se retrouverait sur l'autre file, devant) */
      const w = v.prev.find((p) => p.genre !== 'demi');
      if (!w) {
        pos = 0;
        break;
      }
      v = w;
      pos += v.len;
      chemin.unshift(v);
    }
    return Object.assign({ voie: v, s: pos, chemin }, api.at(v, pos));
  };

  api.prevoir = function (x, z, ry, v, t) {
    const q = api.proche(x, z, ry, 16);
    if (!q) return null;
    return api.avancer(q.voie, q.s, Math.max(0, v) * t);
  };

  api.fuites = function (x, z, ry, d) {
    const q = api.proche(x, z, ry, 16);
    if (!q) return [];
    /* on avance jusqu'au prochain carrefour (voie qui a plusieurs suivantes) */
    let v = q.voie;
    let reste = v.len - q.s;
    let garde = 0;
    while (v.next.length === 1 && garde++ < 40 && reste < 400) {
      v = v.next[0];
      reste += v.len;
    }
    const out = [];
    for (const w of v.next) {
      if (w.genre === 'demi') continue;
      /* au-delà du raccord, sur la voie qui suit (jamais au milieu du carrefour) */
      const route = w.genre === 'raccord' && w.next[0] ? w.next[0] : w;
      const d0 = Math.max(25, d - reste - (route === w ? 0 : w.len));
      const p = api.avancer(route, 0, Math.min(d0, Math.max(25, route.len - 15)));
      if (p.voie.genre === 'rue' && p.s > 12) out.push(p);
    }
    return out;
  };

  api.points = function (x, z, rmin, rmax, n, filtre) {
    const candidates = [];
    autour(x, z, rmax, (v) => {
      if (v.genre !== 'rue' || v.len < 25) return;
      if (filtre && !filtre(v)) return;
      candidates.push(v);
    });
    const out = [];
    for (let essai = 0; essai < n * 12 && out.length < n && candidates.length; essai++) {
      const v = candidates[Math.floor(api.hasard() * candidates.length)];
      const s = 8 + api.hasard() * (v.len - 16);
      const p = api.at(v, s);
      const d = hyp(p.x - x, p.z - z);
      if (d < rmin || d > rmax) continue;
      out.push(Object.assign({ voie: v, s }, p));
    }
    return out;
  };

  return api;
})();
window.__mwpolr = MWPOLR;
