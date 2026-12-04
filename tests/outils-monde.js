'use strict';
// Outils des scénarios du monde (js/45r…, js/53) : sens de circulation, colliders comparés à la géométrie visible, voies dégagées.
// installer(page) dépose dans la page un objet window.__monde :
//   __monde.sens()                    voies dont le sens ne respecte pas la conduite à droite ou le giratoire anti-horaire (liste de textes)
//   __monde.jonctions()               nœuds où deux chaussées ne se rejoignent pas (trou d'herbe entre elles)
//   __monde.grille()                  indexe les triangles visibles qui dépassent du sol (y > 0,3 m) dans une grille de 4 m
//   __monde.couverture(walls)         pour chaque collider [x0, z0, x1, z1] : part couverte par une géométrie visible et débord (m)
//   __monde.suspects(couverture)      colliders sans maillage visible (part nulle ou faible) ou plus grands que ce qu'on voit (débord)
//   __monde.murs()                    tous les colliders fixes : ville (MW.walls sans les rectangles mobiles) et toutes les unités des régions
//   __monde.voiesBloquees(r)          points des voies où une voiture (cercle de rayon r) touche un collider fixe
//   __monde.obstaclesSurRoutes()      géométrie visible (relief, rochers, arbres, bâtiments…) posée sur une chaussée du réseau des régions
//   __monde.appels(points, qualité)   appels de dessin mesurés à chaque point ; __monde.camera(cam) caméra imposée pour les captures
// Repère du jeu : x vers l'est, z vers le sud. Vu de dessus (nord en haut), un giratoire se parcourt dans le sens anti-horaire :
// l'angle a (x = cx + R·cos a, z = cz + R·sin a) DIMINUE le long de la voie.

async function installer(page) {
  await page.evaluate(() => {
    if (window.__monde) return;
    const hyp = Math.hypot;
    const M = {};

    /* ── sens de circulation ── */
    M.sens = () => {
      const fautes = [];
      for (const L of __mwr.lanes) {
        if (L.len < 2) continue;
        if (L.kind === 'road' && L.edge) {
          for (const u of [0.25, 0.5, 0.75]) {
            const p = L.at(L.len * u), q = L.edge.P.project(p.x, p.z), t = L.edge.P.tan(q.s);
            const memeSens = t[0] * p.tx + t[1] * p.tz > 0;
            const aDroite = memeSens ? q.o > 0.3 : q.o < -0.3;
            if (!aDroite && !L.edge.oneway) { fautes.push(L.edge.id + ' (sens ' + L.dir + ', décalage ' + q.o.toFixed(1) + ' m)'); break; }
            if (L.edge.oneway && !memeSens) { fautes.push(L.edge.id + ' : sens unique parcouru à l\'envers'); break; }
          }
        } else if (L.hub) {
          const h = L.hub;
          for (const u of [0.2, 0.5, 0.8]) {
            const p = L.at(L.len * u), rx = p.x - h.cx, rz = p.z - h.cz;
            if (rx * p.tz - rz * p.tx >= 0) { fautes.push('giratoire ' + h.id + ' parcouru dans le sens horaire'); break; }
          }
        }
        /* continuité : chaque voie suivante commence là où finit celle-ci */
        const fin = L.pts[L.pts.length - 1];
        for (const N of L.next) {
          const d = hyp(N.pts[0][0] - fin[0], N.pts[0][1] - fin[1]);
          if (d > 0.6) fautes.push('raccord rompu ' + L.id + ' → ' + N.id + ' (' + d.toFixed(1) + ' m)');
        }
      }
      /* entrées de giratoire : une voiture qui entre doit tourner à droite (vers les angles décroissants) */
      for (const h of MWRN.hubs) for (const m of h.arms) for (const c of m.entries || []) {
        const a = c.pts[0], b = c.pts[c.pts.length - 1];
        const aa = Math.atan2(a[1] - h.cz, a[0] - h.cx), ab = Math.atan2(b[1] - h.cz, b[0] - h.cx);
        const da = Math.atan2(Math.sin(ab - aa), Math.cos(ab - aa));
        if (da > 0.02) fautes.push('entrée du giratoire ' + h.id + ' (branche ' + m.node + ') vers la gauche');
      }
      return fautes;
    };

    /* jonctions : à un nœud de deux tronçons les chaussées se touchent (marge nulle) ; à un carrefour, la marge de chaque tronçon ne
       dépasse pas le rayon de la placette (MWRN.nodePatch) de plus de 0,2 m : aucun trou d'herbe entre deux chaussées */
    M.jonctions = () => {
      const fautes = [];
      for (const net of MWRN.nets) for (const n of net.nodes.values()) {
        if (n.kind !== 'plain' || n.edges.length < 2) continue;
        for (const e of n.edges) {
          const marge = e.a === n ? e.trimA : e.trimB, max = n.edges.length === 2 ? 0 : (n.clear || 6) + 0.2;
          if (marge > max + 1e-6) fautes.push(n.id + ' (' + e.id + ' : marge ' + marge.toFixed(1) + ' m, au plus ' + max.toFixed(1) + ')');
        }
      }
      return fautes;
    };

    /* ── géométrie visible ── */
    const CELL = 4;
    let G = null;
    const ignorer = o => {
      if (o.name === 'ciel' || o.userData.noCover) return true;
      const m = o.material;
      if (!m || Array.isArray(m)) return !m;
      if (m.visible === false || m.colorWrite === false) return true;
      if (m.transparent && m.opacity < 0.35) return true;
      if (/glow|halo/i.test(o.name || '') || /glow/.test(m.name || '')) return true;
      return false;
    };
    M.grille = () => {
      G = new Map();
      const tri = (ax, ay, az, bx, by, bz, cx, cy, cz) => {
        if (ay < 0.3 && by < 0.3 && cy < 0.3) return;
        const ar = (bx - ax) * (cz - az) - (bz - az) * (cx - ax);
        let t;
        if (Math.abs(ar) < 1e-4) {
          /* face verticale (mur, grillage, panneau) : vue de dessus c'est un trait ; on garde ses deux points les plus écartés */
          const P = [[ax, az], [bx, bz], [cx, cz]];
          let best = [P[0], P[1]], dm = -1;
          for (let i = 0; i < 3; i++) for (let j = i + 1; j < 3; j++) {
            const d = hyp(P[i][0] - P[j][0], P[i][1] - P[j][1]);
            if (d > dm) { dm = d; best = [P[i], P[j]]; }
          }
          if (dm < 0.05) return;
          t = { v: true, a: best[0], b: best[1], y0: Math.max(0.31, Math.min(ay, by, cy)) };
          ax = Math.min(best[0][0], best[1][0]) - 0.2; cx = Math.max(best[0][0], best[1][0]) + 0.2; bx = ax;
          az = Math.min(best[0][1], best[1][1]) - 0.2; cz = Math.max(best[0][1], best[1][1]) + 0.2; bz = az;
        } else t = [ax, az, bx, bz, cx, cz, ar, ay, by, cy];
        const i0 = Math.floor(Math.min(ax, bx, cx) / CELL), i1 = Math.floor(Math.max(ax, bx, cx) / CELL);
        const j0 = Math.floor(Math.min(az, bz, cz) / CELL), j1 = Math.floor(Math.max(az, bz, cz) / CELL);
        if ((i1 - i0 + 1) * (j1 - j0 + 1) > 4000) return;   /* sol, mer : immenses et plats */
        for (let i = i0; i <= i1; i++) for (let j = j0; j <= j1; j++) {
          const k = i * 100003 + j;
          let c = G.get(k);
          if (!c) G.set(k, c = []);
          c.push(t);
        }
      };
      const v = new THREE.Vector3(), mw = new THREE.Matrix4(), mi = new THREE.Matrix4();
      let n = 0;
      MW.scene.updateMatrixWorld(true);
      MW.scene.traverse(o => {
        if (!o.isMesh || ignorer(o)) return;
        if (o.parent && o.parent.userData && o.parent.userData.vie) return;
        const g = o.geometry, pa = g.attributes.position;
        if (!pa) return;
        const ix = g.index ? g.index.array : null, nt = ix ? ix.length / 3 : pa.count / 3;
        const inst = o.isInstancedMesh ? o.count : 1;
        if (o.isInstancedMesh && o.userData.mobile) return;
        const P = new Float32Array(pa.count * 3);
        for (let k = 0; k < inst; k++) {
          mw.copy(o.matrixWorld);
          if (o.isInstancedMesh) { o.getMatrixAt(k, mi); mw.multiply(mi); }
          for (let i = 0; i < pa.count; i++) { v.fromBufferAttribute(pa, i).applyMatrix4(mw); P[i * 3] = v.x; P[i * 3 + 1] = v.y; P[i * 3 + 2] = v.z; }
          for (let t = 0; t < nt; t++) {
            const a = (ix ? ix[t * 3] : t * 3) * 3, b = (ix ? ix[t * 3 + 1] : t * 3 + 1) * 3, c = (ix ? ix[t * 3 + 2] : t * 3 + 2) * 3;
            tri(P[a], P[a + 1], P[a + 2], P[b], P[b + 1], P[b + 2], P[c], P[c + 1], P[c + 2]);
            n++;
          }
        }
      });
      return { triangles: n, cases: G.size };
    };
    /* hauteurs (m) des géométries visibles au-dessus du point (x, z), dans l'ordre de la grille */
    const hauteurs = (x, z) => {
      const c = G.get(Math.floor(x / CELL) * 100003 + Math.floor(z / CELL)), out = [];
      if (!c) return out;
      for (const t of c) {
        if (t.v) {   /* face verticale : couverte à moins de 0,15 m de son trait */
          const ex = t.b[0] - t.a[0], ez = t.b[1] - t.a[1], l2 = ex * ex + ez * ez;
          const u = Math.max(0, Math.min(1, ((x - t.a[0]) * ex + (z - t.a[1]) * ez) / l2));
          if (hyp(x - t.a[0] - ex * u, z - t.a[1] - ez * u) < 0.15) out.push(t.y0);
          continue;
        }
        const [ax, az, bx, bz, cx, cz, ar, ay, by, cy] = t;
        const w1 = ((bx - x) * (cz - z) - (bz - z) * (cx - x)) / ar, w2 = ((cx - x) * (az - z) - (cz - z) * (ax - x)) / ar, w3 = 1 - w1 - w2;
        if (w1 >= -1e-3 && w2 >= -1e-3 && w3 >= -1e-3) out.push(w1 * ay + w2 * by + w3 * cy);
      }
      return out;
    };
    const couvert = (x, z) => hauteurs(x, z).some(y => y > 0.3);
    M.couvert = couvert;
    M.hauteurs = hauteurs;
    /* obstacles visibles sur les chaussées : géométrie entre 0,3 et 4,2 m de haut (sous les portiques et les ponts) sur l'axe de chaque voie,
       et sur l'axe et les bords roulables de chaque tronçon ; renvoie [{route, x, z, y}] */
    M.obstaclesSurRoutes = () => {
      if (!G) M.grille();
      const res = [], vus = new Set();
      const test = (route, x, z) => {
        if (Math.abs(x) < 15 && Math.abs(z - 560) < 8) return;   /* péage de l'A1 : les cabines sont entre les voies, c'est voulu */
        const ys = hauteurs(x, z).filter(y => y > 0.3 && y < 4.2);
        if (!ys.length) return;
        const k = route + Math.round(x / 25) + ',' + Math.round(z / 25);
        if (vus.has(k)) return;
        vus.add(k);
        res.push({ route, x: +x.toFixed(1), z: +z.toFixed(1), y: +Math.min(...ys).toFixed(2) });
      };
      for (const L of __mwr.lanes) for (let s = 0; s <= L.len; s += 2) { const p = L.at(s); test(L.edge ? L.edge.id : 'raccord ' + L.id, p.x, p.z); }
      for (const e of MWRN.edges) {
        const lat = e.cls === 'autoroute' ? [-10.8, -7.85, -4.35, 4.35, 7.85, 10.8] : [-(e.c.half - 1.2), 0, e.c.half - 1.2];
        for (let s = e.trimA; s <= e.len - e.trimB; s += 3) for (const o of lat) { const q = e.P.pos(s, o); test(e.id, q[0], q[1]); }
      }
      return res;
    };
    /* part couverte d'un collider et débord : distance entre chaque bord du collider et les points couverts les plus proches */
    M.couverture = walls => {
      if (!G) M.grille();
      const out = [];
      for (const w of walls) {
        const W = w[2] - w[0], D = w[3] - w[1];
        if (!(W > 0 && D > 0)) continue;
        const mince = Math.min(W, D) < 0.6 && Math.max(W, D) > 2;   /* clôture, lisse : on suit sa ligne médiane */
        if (w.seg || mince) {   /* segment : on suit son tracé */
          const [ax, az, bx, bz] = w.seg || (W > D ? [w[0], (w[1] + w[3]) / 2, w[2], (w[1] + w[3]) / 2] : [(w[0] + w[2]) / 2, w[1], (w[0] + w[2]) / 2, w[3]]);
          const L = hyp(bx - ax, bz - az), n = Math.max(2, Math.ceil(L / 0.25));
          let k = 0;
          for (let i = 0; i <= n; i++) if (couvert(ax + (bx - ax) * i / n, az + (bz - az) * i / n)) k++;
          out.push({ w: [ax, az, bx, bz].map(q => +q.toFixed(1)), reg: w._reg || w._src || 'ville', part: +(k / (n + 1)).toFixed(2), debord: 0,
            seg: true, taille: +L.toFixed(1) });
          continue;
        }
        let pas = Math.max(0.12, Math.min(1, Math.min(W, D) / 4));
        while ((W / pas) * (D / pas) > 900) pas *= 1.4;
        let n = 0, k = 0, bx0 = 1e9, bz0 = 1e9, bx1 = -1e9, bz1 = -1e9;
        for (let x = w[0] + pas / 2; x < w[2]; x += pas) for (let z = w[1] + pas / 2; z < w[3]; z += pas) {
          n++;
          if (!couvert(x, z)) continue;
          k++;
          bx0 = Math.min(bx0, x); bz0 = Math.min(bz0, z); bx1 = Math.max(bx1, x); bz1 = Math.max(bz1, z);
        }
        const part = n ? k / n : 0;
        const debord = k ? Math.max(bx0 - w[0], w[2] - bx1, bz0 - w[1], w[3] - bz1) - pas / 2 : Math.max(W, D);
        out.push({ w: w.map(q => +q.toFixed(1)), reg: w._reg || w._src || 'ville', part: +part.toFixed(2), debord: +debord.toFixed(1),
          taille: +Math.max(W, D).toFixed(1) });
      }
      return out;
    };
    M.suspects = cv => cv.filter(c => c.part === 0 || (c.part < (c.seg ? 0.8 : 0.5) && c.taille > 0.8)
      || c.debord > Math.max(1, 0.03 * c.taille));
    /* colliders fixes : ceux de la ville et ceux de toutes les unités des régions (même éloignées) */
    M.murs = () => {
      const l = MW.walls.filter(w => !w._v && !w._reg && !w._mobile);
      for (const U of __mwr.units) for (const w of U.walls) { w._src = U.id; l.push(w); }
      return l;
    };
    /* points des voies où une voiture (cercle de rayon r autour de l'axe de la voie) touche un collider fixe */
    M.voiesBloquees = (r, murs) => {
      murs = murs || M.murs();
      const res = [], GM = new Map(), C = 16, cle = (i, j) => i * 100003 + j;
      for (const w of murs) for (let i = Math.floor((w[0] - r) / C); i <= Math.floor((w[2] + r) / C); i++)
        for (let j = Math.floor((w[1] - r) / C); j <= Math.floor((w[3] + r) / C); j++) {
          if (!GM.has(cle(i, j))) GM.set(cle(i, j), []);
          GM.get(cle(i, j)).push(w);
        }
      /* voies du centre-ville (js/53) : rues est-ouest (z = RZ) et nord-sud (x = RX), à 3,2 m de l'axe, de −282 à 282 m */
      const ville = [];
      for (const a of [-150, 0, 150]) for (const sd of [-1, 1]) {
        ville.push({ id: 'ville-eo' + a + (sd > 0 ? 'S' : 'N'), len: 564, at: s => ({ x: s - 282, z: a + sd * 3.2 }) });
        ville.push({ id: 'ville-ns' + a + (sd > 0 ? 'E' : 'O'), len: 564, at: s => ({ x: a + sd * 3.2, z: s - 282 }) });
      }
      for (const L of __mwr.lanes.concat(ville)) {
        for (let s = 0; s <= L.len; s += 1.5) {
          const p = L.at(s);
          for (const w of GM.get(cle(Math.floor(p.x / C), Math.floor(p.z / C))) || []) {
            if (p.x < w[0] - r || p.x > w[2] + r || p.z < w[1] - r || p.z > w[3] + r) continue;
            const cx = Math.max(w[0], Math.min(p.x, w[2])), cz = Math.max(w[1], Math.min(p.z, w[3]));
            if (w.seg ? MW.segPush(w, p.x, p.z, r) : hyp(p.x - cx, p.z - cz) < r) {
              res.push({ voie: L.id, route: L.edge ? L.edge.id : (L.hub ? 'giratoire ' + L.hub.id : 'raccord'),
              x: +p.x.toFixed(1), z: +p.z.toFixed(1), mur: w.map(q => +q.toFixed(1)), src: w._src || 'ville' }); s += 30; break; }
          }
        }
      }
      return res;
    };
    /* appels de dessin aux points donnés [[nom, x, z, cap]…], dans la qualité demandée : maximum sur quelques images */
    M.appels = async (points, qualite) => {
      const att = ms => new Promise(r => setTimeout(r, ms));
      const R = __mw.renderer(), out = {};
      if (qualite) MWD.setQuality(qualite, false);
      if (!R.__compte) {
        const rr = R.render.bind(R);
        R.__compte = { max: 0 };
        R.render = (sc, c) => { rr(sc, c); R.__compte.max = Math.max(R.__compte.max, R.info.render.calls); };
      }
      for (const [nom, x, z, ry] of points) {
        __mw.teleport(x, z, ry || 0, 0); __mwr.ensure(x, z, true); await att(700);
        R.__compte.max = 0; await att(600);
        out[nom] = R.__compte.max;
      }
      return out;
    };
    /* caméra imposée pour les captures : [px, py, pz, cx, cy, cz] (position puis point visé) ; null rend la caméra au jeu */
    M.camera = cam => {
      const R = __mw.renderer();
      if (!R.__cam) {
        const rr = R.render.bind(R);
        R.render = (sc, c) => {
          const o = window.__camO;
          if (o) {
            c.position.set(o[0], o[1], o[2]); c.lookAt(o[3], o[4], o[5]); c.updateMatrixWorld();
            const ciel = sc.getObjectByName('ciel');
            if (ciel) ciel.position.copy(c.position);
          }
          rr(sc, c);
        };
        R.__cam = true;
      }
      window.__camO = cam;
    };
    window.__monde = M;
  });
}

/* vues des captures du monde : [nom, joueur [x, z], caméra [px, py, pz, cx, cy, cz]] */
const VUES = [
  ['ville-haut', [0, 40], [-30, 25, 60, 20, 2, 0]],
  ['ville-rue', [0, 60], [3, 2.2, 90, 0, 1.5, 20]],
  ['porte-sud', [0, 300], [3, 9, 255, -3, 0, 340]],
  ['porte-sud-sol', [-3.2, 290], [-3.2, 1.6, 262, -3.2, 1.2, 340]],
  ['porte-est', [300, 0], [255, 9, 3, 340, 0, -3]],
  ['porte-ouest', [-300, 0], [-255, 9, -3, -340, 0, 3]],
  ['porte-nord', [0, -300], [-3, 9, -255, 3, 0, -340]],
  ['echangeur-centre', [0, 400], [-50, 30, 380, 0, 0, 430]],
  ['autoroute-a2', [300, 434], [250, 1.8, 434.35, 320, 1.2, 434.35]],
  ['port', [1720, 420], [1700, 30, 380, 1800, 0, 450]],
  ['port-quai', [2010, 320], [2000, 8, 300, 2050, 2, 330]],
  ['pins', [0, 1280], [-30, 20, 1250, 30, 0, 1310]],
  ['pins-rue', [5, 1400], [5, 1.7, 1380, 5, 1.4, 1440]],
  ['campagne', [-1360, 410], [-1300, 25, 380, -1400, 0, 430]],
  ['campagne-champs', [-1240, 260], [-1200, 15, 300, -1300, 0, 200]],
  ['montagne', [780, -1040], [760, 30, -1000, 800, 0, -1080]],
  ['corniche', [930, -1480], [900, 20, -1450, 1000, 0, -1550]],
  ['rn5', [60, -415], [30, 1.8, -385, 110, 1.2, -440]],
  ['entre-deux', [-560, 250], [-500, 30, 200, -650, 0, 300]],
  ['autoroute-a4', [860, -250], [860, 2, -200, 860, 1, -300]],
  ['valcombe-jonction', [-1330, 430], [-1300, 14, 450, -1350, 0, 425]],
  ['rn3-route', [-520, -2], [-500, 1.6, -1.7, -600, 1.2, -1.7]],
  ['rn4-route', [-150, 700], [-151.7, 1.6, 650, -151.7, 1.2, 760]],
  ['corniche-route', [790, -1150], [782, 1.8, -1100, 800, 1.4, -1190]],
  ['montagne-col', [560, -1420], [600, 22, -1370, 520, 0, -1480]],
  ['hameau-saint-aubin', [-150, 700], [-151.7, 1.6, 620, -151.7, 1.4, 720]],
  ['hameau-tilleuls', [-630, -2], [-560, 9, -20, -660, 0, 6]],
  ['rond-point-valcombe', [-1050, 470], [-1030, 14, 480, -1050, 0, 430]],
];
/* prend les captures de VUES dans `dossier` avec le préfixe donné */
async function captures(page, dossier, prefixe, attendre, filtre) {
  const path = require('path');
  for (const [nom, p, cam] of VUES) {
    if (filtre && !new RegExp(filtre).test(nom)) continue;
    await page.evaluate(([p, cam]) => { __mw.teleport(p[0], p[1], 0, 0); __mwr.ensure(p[0], p[1], true); __monde.camera(cam); }, [p, cam]);
    await attendre(1400);
    await page.screenshot({ path: path.join(dossier, prefixe + nom + '.png') });
  }
  await page.evaluate(() => __monde.camera(null));
}

module.exports = { installer, captures, VUES };
