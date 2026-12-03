'use strict';
/* ───────────── Mode « Mécanicien » — HABITACLE de la vue cockpit (touche C au volant, js/40v) ─────────────
   Vu de l'intérieur, la carrosserie de js/44 ne convient pas : coque peinte des deux côtés, montants épais et crénelés,
   vitrage teinté qui voile la vue, intérieur réduit à un bloc. En vue cockpit, ce module masque donc la caisse de la voiture
   du joueur (sauf le capot, qu'on voit devant le pare-brise) et pose à la place un habitacle dessiné à ses cotes :
     · planche de bord galbée, sombre et mate, avec son bloc compteurs (deux cadrans éclairés) derrière le volant ;
     · console centrale avec écran, levier de vitesses ;
     · volant (jante, trois branches, moyeu), tourné selon le braquage ;
     · montants de pare-brise fins, traverse et ciel de toit, rétroviseur intérieur, contre-portes et rebords de vitres ;
     · aucun vitrage : la vue est nette, comme à travers un pare-brise propre vu de l'intérieur.
   Deux appels de dessin (un maillage mat à couleurs par sommet, un maillage non éclairé pour les cadrans et l'écran),
   construits une fois par modèle et réutilisés ; aucune lumière ajoutée. En quittant la vue, la caisse est rendue telle quelle.

   ═══ API `MWCOCK` (aussi `window.__mwcock`) ═══
   MWCOCK.montrer(mesh, braquage)   pose l'habitacle dans la voiture (THREE.Group de MW.carMesh) et masque sa caisse ;
                                    braquage (rad, celui des roues) fait tourner le volant ; à appeler à chaque image en vue cockpit
   MWCOCK.cacher()                  retire l'habitacle et rend la caisse visible
   MWCOCK.oeil(mesh)                position de l'œil du conducteur {x, y, z} dans le repère de la voiture
   MWCOCK.etat()                    {visible, modele, cachees (maillages de caisse masqués), sommets} pour les tests */
const MWCOCK = (() => {
  const T = THREE;
  const api = {};
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);

  /* couleurs (sRGB) : planche mate sombre, ciel de toit clair, cuir du volant */
  const C = {
    planche: 0x2a2c30, planchePeau: 0x34363b, console: 0x18191c, porte: 0x2a2c31, rebord: 0x141518, montant: 0x34363c,
    ciel: 0x6d6b67, volant: 0x111214, moyeu: 0x2b2e34, retro: 0x1a1b1e, miroir: 0x9fb2c4, levier: 0x0e0f11, plancher: 0x111214,
  };
  const matMat = new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide });
  const matLumineux = new T.MeshBasicMaterial({ vertexColors: true, side: T.DoubleSide });

  const cache = {};          /* habitacle construit par modèle : {groupe, volant, sommets} */
  let courant = null;        /* {mesh, habitacle, cachees:[maillages masqués]} */

  /* ═══════════ Petite fabrique de géométrie (triangles non indexés, couleur par sommet) ═══════════ */
  function Lot() {
    return { p: [], c: [] };
  }
  const couleur = new T.Color();
  function triangle(lot, a, b, c, hex) {
    couleur.setHex(hex).convertSRGBToLinear();
    for (const v of [a, b, c]) {
      lot.p.push(v[0], v[1], v[2]);
      lot.c.push(couleur.r, couleur.g, couleur.b);
    }
  }
  function quad(lot, a, b, c, d, hex) {
    triangle(lot, a, b, c, hex);
    triangle(lot, a, c, d, hex);
  }
  /* pavé aligné sur les axes */
  function pave(lot, x0, x1, y0, y1, z0, z1, hex) {
    const P = (x, y, z) => [x, y, z];
    quad(lot, P(x0, y1, z0), P(x0, y1, z1), P(x1, y1, z1), P(x1, y1, z0), hex);
    quad(lot, P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1), hex);
    quad(lot, P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1), hex);
    quad(lot, P(x0, y0, z0), P(x0, y1, z0), P(x1, y1, z0), P(x1, y0, z0), hex);
    quad(lot, P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1), P(x1, y0, z1), hex);
    quad(lot, P(x0, y0, z0), P(x0, y0, z1), P(x0, y1, z1), P(x0, y1, z0), hex);
  }
  /* barre entre deux points (section carrée de côté e) */
  function barre(lot, a, b, e, hex) {
    const d = new T.Vector3(b[0] - a[0], b[1] - a[1], b[2] - a[2]);
    const u = new T.Vector3(0, 1, 0).cross(d).normalize();
    if (u.lengthSq() < 1e-6) {
      u.set(1, 0, 0);
    }
    const v = d.clone().cross(u).normalize();
    u.multiplyScalar(e / 2);
    v.multiplyScalar(e / 2);
    const coins = (p) => [[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([i, j]) => [p[0] + u.x * i + v.x * j, p[1] + u.y * i + v.y * j, p[2] + u.z * i + v.z * j]);
    const A = coins(a);
    const B = coins(b);
    for (let k = 0; k < 4; k++) {
      const n = (k + 1) % 4;
      quad(lot, A[k], A[n], B[n], B[k], hex);
    }
  }
  /* profil (z, y) extrudé en largeur de x0 à x1 : planche de bord galbée */
  function extrusion(lot, profil, x0, x1, hex, hexDessus, ouvert) {
    for (let i = 0; i < profil.length - 1; i++) {
      const [za, ya] = profil[i];
      const [zb, yb] = profil[i + 1];
      quad(lot, [x0, ya, za], [x1, ya, za], [x1, yb, zb], [x0, yb, zb], i === 0 && hexDessus ? hexDessus : hex);
    }
    /* joues aux deux bouts (sauf pour une coque ouverte, comme la casquette des compteurs) */
    for (const x of ouvert ? [] : [x0, x1]) {
      for (let i = 1; i < profil.length - 1; i++) {
        triangle(lot, [x, profil[0][1], profil[0][0]], [x, profil[i][1], profil[i][0]], [x, profil[i + 1][1], profil[i + 1][0]], hex);
      }
    }
  }
  /* géométrie three.js existante (tore, cylindre…) ajoutée au lot après une transformation */
  function ajouterGeometrie(lot, geo, matrice, hex) {
    const g = geo.index ? geo.toNonIndexed() : geo;
    g.applyMatrix4(matrice);
    const pos = g.attributes.position.array;
    for (let i = 0; i < pos.length; i += 9) {
      triangle(lot, [pos[i], pos[i + 1], pos[i + 2]], [pos[i + 3], pos[i + 4], pos[i + 5]], [pos[i + 6], pos[i + 7], pos[i + 8]], hex);
    }
    g.dispose();
    geo.dispose();
  }
  function maillage(lot, materiau) {
    const geo = new T.BufferGeometry();
    geo.setAttribute('position', new T.Float32BufferAttribute(lot.p, 3));
    geo.setAttribute('color', new T.Float32BufferAttribute(lot.c, 3));
    geo.computeVertexNormals();
    const m = new T.Mesh(geo, materiau);
    m.frustumCulled = false;
    return m;
  }

  /* ═══════════ Cotes de l'habitacle, tirées de la voiture ═══════════ */
  api.oeil = function (mesh) {
    const ud = mesh.userData || {};
    const siege = ud.anchors && ud.anchors.cabin && ud.anchors.cabin.position;
    return siege ? { x: siege.x * 0.92, y: siege.y + 0.28, z: siege.z - 0.12 } : { x: 0.36, y: 1.2, z: -0.2 };
  };

  /* haut du capot (m) : boîte englobante du capot dans le repère de la voiture */
  function hautCapot(mesh) {
    const capot = mesh.getObjectByName('hood');
    const boite = new T.Box3();
    if (capot) {
      capot.updateMatrix();
      capot.traverse((o) => {
        if (o.isMesh && o.geometry) {
          if (!o.geometry.boundingBox) {
            o.geometry.computeBoundingBox();
          }
          o.updateMatrix();
          const m = new T.Matrix4().multiplyMatrices(capot.matrix, o === capot ? new T.Matrix4() : o.matrix);
          boite.union(o.geometry.boundingBox.clone().applyMatrix4(m));
        }
      });
    }
    const H = (mesh.userData && mesh.userData.H) || 1.45;
    return boite.isEmpty() ? H * 0.7 : boite.max.y;
  }

  /* ═══════════ Construction de l'habitacle d'un modèle ═══════════ */
  function construire(mesh) {
    const ud = mesh.userData || {};
    const L = ud.L || 4.2;
    const W = ud.W || 1.75;
    const H = ud.H || 1.45;
    const oeil = api.oeil(mesh);
    const demi = W / 2 - 0.09;                                   /* largeur intérieure (contre-portes comprises) */
    const zPB = L / 2 - (ud.hoodLen || 1);                       /* bas du pare-brise */
    const yPB = clamp(hautCapot(mesh) + 0.06, oeil.y - 0.2, oeil.y - 0.15);   /* haut de la planche, juste sous le regard */
    const yToit = Math.min(H - 0.06, oeil.y + 0.3);             /* ciel de toit */
    const zToit = Math.max(oeil.z + 0.62, Math.min(zPB - (yToit - yPB) * 1.25, oeil.z + 0.8));   /* haut du pare-brise */
    const zPlanche = Math.min(oeil.z + 0.58, zPB - 0.25);        /* bord de la planche côté conducteur */
    const mat = Lot();
    const lum = Lot();

    /* planche de bord : dessus qui plonge vers le pare-brise, nez arrondi, face qui descend vers les genoux */
    const profil = [
      [zPB + 0.02, yPB - 0.05], [zPB - 0.2, yPB], [zPlanche + 0.16, yPB - 0.01], [zPlanche + 0.04, yPB - 0.05],
      [zPlanche, yPB - 0.12], [zPlanche + 0.03, yPB - 0.24], [zPlanche + 0.12, yPB - 0.36], [zPlanche + 0.2, 0.42],
    ];
    extrusion(mat, profil, -demi, demi, C.planche, C.planchePeau);
    /* dessous de planche, tablier et plancher : on ne voit jamais la route sous la planche */
    pave(mat, -demi, demi, 0.28, yPB - 0.3, zPlanche + 0.18, zPB, C.plancher);
    quad(mat, [-demi, 0.3, zPB], [demi, 0.3, zPB], [demi, 0.3, oeil.z - 1.1], [-demi, 0.3, oeil.z - 1.1], C.plancher);
    /* bloc compteurs (casquette) derrière le volant */
    const xc = oeil.x;
    const casquette = [[zPlanche + 0.32, yPB], [zPlanche + 0.24, yPB + 0.08], [zPlanche + 0.06, yPB + 0.095], [zPlanche + 0.02, yPB + 0.08]];
    extrusion(mat, casquette, xc - 0.19, xc + 0.19, C.planchePeau, null, true);
    pave(mat, xc - 0.19, xc + 0.19, yPB - 0.02, yPB + 0.005, zPlanche + 0.02, zPlanche + 0.3, C.planche);
    /* les deux cadrans éclairés, sous la casquette, tournés vers le conducteur */
    for (const dx of [-0.085, 0.085]) {
      const cadran = new T.CircleGeometry(0.05, 20);
      const m = new T.Matrix4().makeRotationX(-0.25).premultiply(new T.Matrix4().makeRotationY(Math.PI))
        .premultiply(new T.Matrix4().makeTranslation(xc + dx, yPB + 0.03, zPlanche + 0.16));
      ajouterGeometrie(lum, cadran, m, 0x283548);
      const bague = new T.RingGeometry(0.044, 0.05, 20);
      ajouterGeometrie(lum, bague, m.clone().premultiply(new T.Matrix4().makeTranslation(0, 0, -0.002)), 0x9fb8d6);
      const aiguille = new T.PlaneGeometry(0.004, 0.04).translate(0, 0.018, 0);
      ajouterGeometrie(lum, aiguille, new T.Matrix4().makeRotationZ(0.9).premultiply(m).premultiply(new T.Matrix4().makeTranslation(0, 0, -0.004)), 0xff6a3d);
    }
    /* console centrale avec écran et levier */
    pave(mat, -0.13, 0.13, 0.32, yPB - 0.16, zPlanche - 0.6, zPlanche + 0.18, C.console);
    const ecran = new T.PlaneGeometry(0.2, 0.12);
    ajouterGeometrie(lum, ecran, new T.Matrix4().makeRotationX(-0.2).premultiply(new T.Matrix4().makeRotationY(Math.PI))
      .premultiply(new T.Matrix4().makeTranslation(0, yPB - 0.08, zPlanche + 0.015)), 0x1c2c40);
    barre(mat, [0, yPB - 0.42, zPlanche - 0.3], [0, yPB - 0.3, zPlanche - 0.33], 0.03, C.levier);
    /* contre-portes et rebords de vitres */
    for (const s of [-1, 1]) {
      pave(mat, s > 0 ? demi : -demi - 0.08, s > 0 ? demi + 0.08 : -demi, 0.4, yPB - 0.04, oeil.z - 1.1, zPlanche + 0.25, C.porte);
      pave(mat, s > 0 ? demi - 0.02 : -demi - 0.06, s > 0 ? demi + 0.06 : -demi + 0.02, yPB - 0.06, yPB - 0.02, oeil.z - 1.1, zPB - 0.05, C.rebord);
      /* montant de pare-brise fin, puis montant de porte vers l'arrière */
      barre(mat, [s * (demi + 0.03), yPB - 0.03, zPB - 0.02], [s * (demi - 0.02), yToit, zToit], 0.04, C.montant);
      barre(mat, [s * (demi + 0.03), yToit - 0.01, zToit], [s * (demi + 0.03), yToit - 0.01, oeil.z - 1.1], 0.035, C.montant);
    }
    /* traverse de pare-brise et ciel de toit */
    barre(mat, [-demi + 0.02, yToit, zToit], [demi - 0.02, yToit, zToit], 0.035, C.montant);
    /* ciel de toit : tissu clair dans l'ombre (non éclairé par le soleil, qui tape sur le toit) */
    quad(lum, [-demi, yToit + 0.01, zToit], [demi, yToit + 0.01, zToit], [demi, yToit + 0.01, oeil.z - 1.1], [-demi, yToit + 0.01, oeil.z - 1.1], C.ciel);
    /* rétroviseur intérieur : pied et boîtier, miroir tourné vers le conducteur */
    barre(mat, [0, yToit, zToit - 0.02], [0, yToit - 0.05, zToit - 0.05], 0.018, C.retro);
    pave(mat, -0.1, 0.1, yToit - 0.1, yToit - 0.05, zToit - 0.08, zToit - 0.05, C.retro);
    ajouterGeometrie(lum, new T.PlaneGeometry(0.18, 0.04), new T.Matrix4().makeRotationY(Math.PI)
      .premultiply(new T.Matrix4().makeTranslation(0, yToit - 0.075, zToit - 0.082)), C.miroir);

    /* volant : un groupe à part, qui tourne avec le braquage */
    const volant = Lot();
    ajouterGeometrie(volant, new T.TorusGeometry(0.165, 0.017, 8, 36), new T.Matrix4(), C.volant);
    ajouterGeometrie(volant, new T.CylinderGeometry(0.05, 0.055, 0.05, 16), new T.Matrix4().makeRotationX(Math.PI / 2), C.moyeu);
    for (const a of [Math.PI / 2 + 0.1, -Math.PI / 2 - 0.1, -Math.PI / 2]) {
      const b = Lot();
      barre(b, [0, 0, 0], [Math.cos(a + Math.PI / 2) * 0.155, Math.sin(a + Math.PI / 2) * 0.155, 0], 0.028, C.moyeu);
      volant.p.push(...b.p);
      volant.c.push(...b.c);
    }
    const groupeVolant = new T.Group();
    groupeVolant.add(maillage(volant, matMat));
    groupeVolant.position.set(xc, yPB - 0.12, zPlanche - 0.14);
    groupeVolant.rotation.set(0.42, 0, 0, 'XYZ');   /* colonne inclinée : le haut de la jante penche vers le pare-brise */
    const roue = groupeVolant.children[0];

    const groupe = new T.Group();
    groupe.name = 'cockpit';
    groupe.add(maillage(mat, matMat));
    groupe.add(maillage(lum, matLumineux));
    groupe.add(groupeVolant);
    return { groupe, roue, sommets: (mat.p.length + lum.p.length + volant.p.length) / 3 };
  }

  /* ═══════════ Montrer / cacher ═══════════ */
  api.montrer = function (mesh, braquage) {
    if (!mesh) {
      return;
    }
    if (courant && courant.mesh !== mesh) {
      api.cacher();
    }
    const id = (mesh.userData && mesh.userData.mdl) || 'defaut';
    if (!cache[id]) {
      cache[id] = construire(mesh);
    }
    const h = cache[id];
    if (!courant) {
      /* la caisse (coque, vitrage, intérieur sommaire, dessous) est masquée ; le capot, les roues et le tuning restent */
      const cachees = [];
      for (const o of mesh.children) {
        if (o.isMesh && o.visible) {
          o.visible = false;
          cachees.push(o);
        }
      }
      mesh.add(h.groupe);
      courant = { mesh, habitacle: h, cachees };
    }
    /* d'autres modules (niveau de détail, dessous) rallument certains maillages : on les garde éteints */
    for (const o of mesh.children) {
      if (o.isMesh && o.visible) {
        o.visible = false;
        if (courant.cachees.indexOf(o) < 0) {
          courant.cachees.push(o);
        }
      }
    }
    /* volant : environ 14 fois l'angle des roues, comme une vraie direction */
    h.roue.rotation.z = clamp(-(braquage || 0) * 14, -4, 4);
  };

  api.cacher = function () {
    if (!courant) {
      return;
    }
    courant.mesh.remove(courant.habitacle.groupe);
    for (const o of courant.cachees) {
      o.visible = true;
    }
    courant = null;
  };

  api.etat = () => ({
    visible: !!courant,
    modele: courant ? courant.mesh.userData.mdl : null,
    cachees: courant ? courant.cachees.length : 0,
    sommets: courant ? courant.habitacle.sommets : 0,
  });
  return api;
})();
window.__mwcock = MWCOCK;
