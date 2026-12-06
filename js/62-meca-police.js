'use strict';
/* ─────────── Mode « Mécanicien » — POLICE : patrouilles, infractions, interpellation, amende ───────────
   Des voitures de police (blanches à bandes bleues, rampe lumineuse, sirène) patrouillent dans les rues. Elles surveillent la conduite du
   joueur ; quand il commet une infraction qu'une patrouille peut voir (ou qui blesse quelqu'un), la police allume les gyrophares et la
   sirène, le suit et lui demande de se ranger.

   Infractions : excès de vitesse (limitation de la rue, rappelée par des panneaux et par le compteur), feu rouge grillé, choc avec une voiture
   ou un piéton, voiture trop modifiée (contrôle de js/58). Fuir est possible mais aggrave : refus d'obtempérer (amende lourde, points),
   barrage de police, fourrière ; si la police perd le joueur, l'avis arrive par courrier le lendemain, majoré. Pas de violence.

   Interpellation : la voiture de police s'arrête derrière, un policier marche jusqu'à la portière, court dialogue (coopérer / contester /
   s'excuser), amende (montant selon l'infraction, avis de contravention conservé dans « Amendes »), retrait de points du permis (12 points ;
   un point revient après sept jours sans infraction ; à zéro, le permis est invalidé et chaque contrôle devient plus coûteux).

   Réseau routier : lu dynamiquement (MW.roadNet() si un module l'ajoute, sinon la grille de js/40). Limitations : MW.speedLimitAt(x, z) si un
   module l'ajoute (autoroute…), sinon une limite par rue (table ci-dessous). Points d'accroche dans les autres fichiers : js/53 (`MWV.extra` :
   les voitures de la rue évitent les voitures de police) ; les colliders de police sont dans MW.walls (rectangles mobiles `_v`).

   ═══ API `MWPOL` (aussi `window.__mwpol`) ═══
   MWPOL.limiteAt(x, z)                 limitation de vitesse (km/h) à cet endroit
   MWPOL.bareme(infraction)             {montant (€), points, texte} ; infraction = {type:'vitesse'|'feu'|'accident'|'pieton'|'modifie'|'fuite',
                                        exces (km/h, pour la vitesse), motifs (liste, pour modifie)}
   MWPOL.declencher(infraction, opts)   fait constater une infraction (aussi pour les tests) : la patrouille la plus proche (ou, avec
                                        opts.nimporte, n'importe laquelle) se lance à la poursuite → renvoie vrai si une patrouille a démarré
   MWPOL.etat()                         {points, suspendu, affaire, unites, avis, dettes} (lecture)
   MWPOL.unites()                       tableau des voitures de police {x, z, ry, v, etat, lumieres}
   MWPOL.ouvrirAmendes()                panneau « Amendes » (permis à points, avis, dettes)
   MWPOL.hasard                         fonction de tirage (Math.random) : remplaçable pour des tests déterministes
   MWPOL.reglages                       {sommation (s pour se ranger), delai (s entre deux affaires)} : modifiables
   MWPOL.reset()                        retire les voitures de police et l'affaire en cours (nouvelle partie)
   Données sauvegardées : MW.S.police = {pts, avis:[…], dettes:[…], derniere (jour de la dernière infraction), seq}. */
const MWPOL = (() => {
  const T = THREE;
  const api = { hasard: Math.random };
  /* réglages modifiables (tests, équilibrage) : durée de la sommation (s) et délai entre deux affaires (s) */
  api.reglages = { sommation: 12, delai: 80 };
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const fmt = (x) => MW.fmt(x);

  /* ═══════════ Règles ═══════════ */
  const KMH = 3.6;
  const VOIE = 3.2;                 /* décalage de la voie par rapport à l'axe de la rue (comme js/53) */
  const TOLERANCE = 10;             /* km/h au-dessus de la limite avant qu'on s'en aperçoive */
  const PORTEE_VUE = 75;            /* m : une patrouille voit les infractions à cette distance */
      const LIMITES = {
    'Rue des Ateliers': 30, 'Rue du Commerce': 30, 'Rue Principale': 50, 'Avenue Centrale': 50, 'Avenue du Vallon': 50,
    "Avenue de l'Esplanade": 70,
  };
  const LIMITE_DEFAUT = 50;
  const POINTS_MAX = 12;
  const FRAIS_FOURRIERE = 150;
  const FOURRIERE = { x: -150 + VOIE, z: 70, ry: 0, nom: 'la fourrière municipale (avenue du Vallon)' };

  api.bareme = function (inf) {
    switch (inf.type) {
      case 'vitesse': {
        const e = inf.exces || 0;
        const texte = `Excès de vitesse de ${Math.round(e)} km/h (limite ${inf.limite || '?'} km/h)`;
        if (e < 20) return { montant: 68, points: 1, texte };
        if (e < 30) return { montant: 135, points: 2, texte };
        if (e < 40) return { montant: 180, points: 3, texte };
        if (e < 50) return { montant: 375, points: 4, texte };
        return { montant: 1500, points: 6, texte };
      }
      case 'feu': return { montant: 135, points: 4, texte: 'Feu rouge non respecté' };
      case 'accident': return { montant: 135, points: 2, texte: 'Collision avec un véhicule (défaut de maîtrise)' };
      case 'pieton': return { montant: 450, points: 4, texte: 'Piéton percuté par un véhicule' };
      case 'modifie': {
        const n = (inf.motifs || []).length || 1;
        const motifs = (inf.motifs || []).join(' ; ') || 'modifications non homologuées';
        return { montant: 90 + 45 * n, points: Math.min(2, n), texte: 'Véhicule non conforme : ' + motifs };
      }
      case 'fuite': return { montant: 1500, points: 6, texte: "Refus d'obtempérer (fuite devant la police)" };
      case 'sanspermis': return { montant: 500, points: 0, texte: 'Conduite avec un permis invalidé' };
      default: return { montant: 68, points: 1, texte: 'Infraction au code de la route' };
    }
  };

  /* ═══════════ Données sauvegardées ═══════════ */
  function donnees() {
    const S = MW.S;
    if (!S.police || typeof S.police !== 'object') {
      S.police = {};
    }
    const p = S.police;
    if (typeof p.pts !== 'number') p.pts = POINTS_MAX;
    if (!Array.isArray(p.avis)) p.avis = [];
    if (!Array.isArray(p.dettes)) p.dettes = [];
    if (typeof p.derniere !== 'number') p.derniere = S.day || 1;
    if (typeof p.seq !== 'number') p.seq = 0;
    return p;
  }

  /* ═══════════ Réseau routier et limitations ═══════════ */
  function reseau() {
    try {
      if (typeof MW.roadNet === 'function') {
        const r = MW.roadNet();
        if (r && r.x && r.z) return r;
      }
    } catch (e) {
      /* repli sur la grille de js/40 */
    }
    return { x: [-150, 0, 150], z: [-150, 0, 150], limite: 280 };
  }

  /* rue dont l'axe est le plus proche : {axe: 'x' (rue est-ouest) | 'z', ligne, indice} ou null */
  function rueProche(x, z, marge) {
    const r = reseau();
    let meilleure = null;
    r.z.forEach((c, i) => {
      const d = Math.abs(z - c);
      if (d <= marge && Math.abs(x) <= r.limite + 10 && (!meilleure || d < meilleure.d)) meilleure = { axe: 'x', ligne: c, indice: i, d };
    });
    r.x.forEach((c, i) => {
      const d = Math.abs(x - c);
      if (d <= marge && Math.abs(z) <= r.limite + 10 && (!meilleure || d < meilleure.d)) meilleure = { axe: 'z', ligne: c, indice: i, d };
    });
    return meilleure;
  }

  api.limiteAt = function (x, z) {
    try {
      if (typeof MW.speedLimitAt === 'function') {
        const v = MW.speedLimitAt(x, z);
        if (typeof v === 'number' && v > 0) return v;
      }
    } catch (e) {
      /* repli sur la table des rues */
    }
    const rue = rueProche(x, z, 9);
    if (!rue || !MW.streets) return LIMITE_DEFAUT;
    const noms = rue.axe === 'x' ? MW.streets.ew : MW.streets.ns;
    return LIMITES[noms[rue.indice]] || LIMITE_DEFAUT;
  };

  /* ═══════════ Panneaux de limitation ═══════════ */
  function texturePanneau(valeur) {
    const c = document.createElement('canvas');
    c.width = c.height = 128;
    const x = c.getContext('2d');
    x.fillStyle = '#ffffff';
    x.beginPath();
    x.arc(64, 64, 62, 0, 7);
    x.fill();
    x.fillStyle = '#c4161c';
    x.beginPath();
    x.arc(64, 64, 62, 0, 7);
    x.arc(64, 64, 47, 0, 7, true);
    x.fill();
    x.fillStyle = '#111';
    x.font = 'bold 54px Arial,sans-serif';
    x.textAlign = 'center';
    x.textBaseline = 'middle';
    x.fillText(String(valeur), 64, 68);
    const t = new T.CanvasTexture(c);
    t.encoding = T.sRGBEncoding;
    return t;
  }

  function placerPanneaux() {
    if (!MW.scene || !MW.streets) return;
    const r = reseau();
    const parLimite = { 30: [], 50: [], 70: [] };
    const ajouter = (limite, x, z, ry) => {
      if (parLimite[limite]) parLimite[limite].push([x, z, ry]);
    };
    /* un panneau après chaque carrefour, à droite de la voie, dans chaque sens */
    for (const axe of ['x', 'z']) {
      const lignes = axe === 'x' ? r.z : r.x;
      const croisements = axe === 'x' ? r.x : r.z;
      lignes.forEach((c, i) => {
        const limite = LIMITES[(axe === 'x' ? MW.streets.ew : MW.streets.ns)[i]] || LIMITE_DEFAUT;
        for (const k of croisements) {
          for (const dir of [1, -1]) {
            const along = k + dir * 13;
            const lateral = c + (axe === 'x' ? dir : -dir) * 9.2;
            if (axe === 'x') ajouter(limite, along, lateral, dir > 0 ? -Math.PI / 2 : Math.PI / 2);
            else ajouter(limite, lateral, along, dir > 0 ? Math.PI : 0);
          }
        }
      });
    }
    const matPoteau = new T.MeshLambertMaterial({ color: 0x6a7076 });
    const geoPoteau = new T.CylinderGeometry(0.04, 0.04, 2.5, 6).translate(0, 1.25, 0);
    const geoFace = new T.CircleGeometry(0.34, 20);
    const groupe = new T.Group();
    groupe.name = 'panneaux-limite';
    for (const limite of Object.keys(parLimite)) {
      const liste = parLimite[limite];
      if (!liste.length) continue;
      const faces = new T.InstancedMesh(geoFace, new T.MeshBasicMaterial({ map: texturePanneau(limite), side: T.DoubleSide }), liste.length);
      const poteaux = new T.InstancedMesh(geoPoteau, matPoteau, liste.length);
      const m = new T.Matrix4();
      const q = new T.Quaternion();
      const axeY = new T.Vector3(0, 1, 0);
      liste.forEach(([x, z, ry], i) => {
        q.setFromAxisAngle(axeY, ry);
        m.compose(new T.Vector3(x, 2.35, z), q, new T.Vector3(1, 1, 1));
        faces.setMatrixAt(i, m);
        m.compose(new T.Vector3(x, 0, z), q, new T.Vector3(1, 1, 1));
        poteaux.setMatrixAt(i, m);
      });
      groupe.add(faces, poteaux);
    }
    MW.scene.add(groupe);
    api.panneaux = groupe;
  }

  /* ═══════════ Voiture de police ═══════════ */
  const MODELES_POLICE = ['focus4', 'octavia4', 'p308', 'golf7'];
  const COULEUR = { blanc: 0xf1f3f5, bleu: 0x1d4fa8, noir: 0x1a1c20 };

  function ajouterBoite(lot, couleur, x0, x1, y0, y1, z0, z1) {
    const c = new T.Color(couleur).convertSRGBToLinear();
    const p = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]];
    const faces = [[0, 3, 2, 1, 0, 0, -1], [4, 5, 6, 7, 0, 0, 1], [0, 4, 7, 3, -1, 0, 0], [1, 2, 6, 5, 1, 0, 0], [3, 7, 6, 2, 0, 1, 0], [0, 1, 5, 4, 0, -1, 0]];
    for (const f of faces) {
      const base = lot.pos.length / 3;
      for (let i = 0; i < 4; i++) {
        lot.pos.push(...p[f[i]]);
        lot.nor.push(f[4], f[5], f[6]);
        lot.col.push(c.r, c.g, c.b);
      }
      lot.idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
    }
  }

  function geometrieDe(lot) {
    const g = new T.BufferGeometry();
    g.setAttribute('position', new T.Float32BufferAttribute(lot.pos, 3));
    g.setAttribute('normal', new T.Float32BufferAttribute(lot.nor, 3));
    g.setAttribute('color', new T.Float32BufferAttribute(lot.col, 3));
    g.setIndex(lot.idx);
    return g;
  }

  /* matériaux et géométrie partagés par toutes les voitures de police (seuls les feux de la rampe clignotent chacun à son rythme) */
  const MAT_DETAILS = new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide });
  const GEO_FEU = new T.BoxGeometry(0.4, 0.12, 0.24);

  /* un véhicule de police : carrosserie blanche du modèle, bandes bleues, roues, rampe lumineuse (deux blocs, rouge et bleu) */
  function creerVoiture(idModele) {
    const spec = MWVC.spec(idModele);
    const g = new T.Group();
    const corps = new T.Mesh(MWVC.merged(spec), MWVC.material());
    g.add(corps);
    const detail = { pos: [], nor: [], col: [], idx: [] };
    const hw = spec.W / 2;
    const yb = 0.52;
    for (const s of [-1, 1]) {
      ajouterBoite(detail, COULEUR.bleu, s * (hw + 0.005) - 0.01, s * (hw + 0.005) + 0.01, yb, yb + 0.22, -spec.L * 0.36, spec.L * 0.36);
    }
    ajouterBoite(detail, COULEUR.noir, -0.45, 0.45, spec.H, spec.H + 0.03, -0.3, 0.3);
    g.add(new T.Mesh(geometrieDe(detail), MAT_DETAILS));
    const roues = { pos: [], nor: [], col: [], idx: [] };
    for (const [x, y, z] of MWVC.wheelPositions(spec)) {
      ajouterBoite(roues, 0x131315, x - 0.12, x + 0.12, y - spec.wheelR, y + spec.wheelR, z - spec.wheelR, z + spec.wheelR);
    }
    g.add(new T.Mesh(geometrieDe(roues), MAT_DETAILS));
    const lampes = [];
    for (const s of [-1, 1]) {
      const m = new T.MeshBasicMaterial({ color: s < 0 ? 0xff1818 : 0x1c50ff });
      const bloc = new T.Mesh(GEO_FEU, m);
      bloc.position.set(s * 0.25, spec.H + 0.1, 0);
      g.add(bloc);
      lampes.push(m);
    }
    g.userData = { L: spec.L, W: spec.W, spec };
    return { g, spec, lampes };
  }

  /* ═══════════ Voitures de police en circulation ═══════════ */
  const unites = [];
  let affaire = null;                 /* poursuite ou interpellation en cours */
  let attenteAffaire = 0;
  let chronoUnite = 0;
  let idUnite = 0;
  /* Voitures déjà construites, mises de côté quand une patrouille quitte le jeu (par modèle). On les réutilise : construire
     une voiture neuve en pleine partie envoie de nouvelles géométries à la carte graphique (petite saccade) et l'ancienne
     n'était jamais libérée (la mémoire grossissait au fil des patrouilles). */
  const reserve = {};

  function nouvelleUnite(x, z, ry, etat) {
    const modele = MODELES_POLICE[Math.floor(api.hasard() * MODELES_POLICE.length)];
    const v = (reserve[modele] && reserve[modele].pop()) || creerVoiture(modele);
    v.g.visible = true;
    const u = {
      id: ++idUnite, modele, g: v.g, spec: v.spec, lampes: v.lampes, x, z, ry, v: 0, etat, lumieres: false,
      axe: 'x', ligne: 0, dir: 1, decide: null, rect: [1e6, 1e6, 1e6 + 1, 1e6 + 1], phase: 0, attente: 0,
    };
    u.rect._v = true;
    if (MW.walls) MW.walls.push(u.rect);
    MW.scene.add(u.g);
    unites.push(u);
    return u;
  }

  function retirerUnite(u) {
    MW.scene.remove(u.g);
    (reserve[u.modele] = reserve[u.modele] || []).push({ g: u.g, spec: u.spec, lampes: u.lampes });
    const i = unites.indexOf(u);
    if (i >= 0) unites.splice(i, 1);
    const j = MW.walls ? MW.walls.indexOf(u.rect) : -1;
    if (j >= 0) MW.walls.splice(j, 1);
    if (affaire && affaire.unite === u) {
      affaire = null;
      MW.hud('police', '');
    }
  }

  /* place une patrouille sur une voie de la grille, à bonne distance du joueur */
  function lancerPatrouille(centre) {
    const r = reseau();
    for (let essai = 0; essai < 30; essai++) {
      const axe = api.hasard() < 0.5 ? 'x' : 'z';
      const lignes = axe === 'x' ? r.z : r.x;
      const ligne = lignes[Math.floor(api.hasard() * lignes.length)];
      const dir = api.hasard() < 0.5 ? 1 : -1;
      const distance = 85 + api.hasard() * 70;
      const sens = api.hasard() < 0.5 ? 1 : -1;
      const along = (axe === 'x' ? centre.x : centre.z) + sens * distance;
      if (Math.abs(along) > r.limite - 15) continue;
      const lateral = ligne + (axe === 'x' ? dir : -dir) * VOIE;
      const x = axe === 'x' ? along : lateral;
      const z = axe === 'x' ? lateral : along;
      if (Math.hypot(x - centre.x, z - centre.z) < 70) continue;
      const u = nouvelleUnite(x, z, axe === 'x' ? (dir > 0 ? Math.PI / 2 : -Math.PI / 2) : (dir > 0 ? 0 : Math.PI), 'patrouille');
      Object.assign(u, { axe, ligne, dir, v: 9 });
      return u;
    }
    return null;
  }

  /* ═══════════ Conduite des voitures de police ═══════════ */
  const angleEcart = (a, b) => {
    let d = (a - b) % (Math.PI * 2);
    if (d > Math.PI) d -= Math.PI * 2;
    if (d < -Math.PI) d += Math.PI * 2;
    return d;
  };

  /* cap vers un point, accélération vers une vitesse cible */
  function mener(u, dt, cibleX, cibleZ, vitesse, virage) {
    const cap = Math.atan2(cibleX - u.x, cibleZ - u.z);
    const ecart = angleEcart(cap, u.ry);
    const vitesseAngle = (virage || 2.4) * clamp(0.35 + u.v / 8, 0.35, 1);
    u.ry += clamp(ecart, -vitesseAngle * dt, vitesseAngle * dt);
    const reduite = vitesse * (1 - 0.6 * clamp(Math.abs(ecart) / 1.2, 0, 1));
    const dv = reduite - u.v;
    u.v += clamp(dv, -9 * dt, 3.6 * dt);
    u.x += Math.sin(u.ry) * u.v * dt;
    u.z += Math.cos(u.ry) * u.v * dt;
  }

  /* repousse la voiture hors des murs fixes (les voitures de la rue et de police, marquées _v, sont ignorées) */
  function repousser(u) {
    const r = 1.0;
    /* [monde] seulement les colliders proches (grille de js/40), glissières en segments comprises */
    const proches = [];
    if (MW.wallsNear) MW.wallsNear(u.x, u.z, r + 0.5, w => proches.push(w)); else proches.push(...(MW.walls || []));
    for (const w of proches) {
      if (w._v || u.x < w[0] - r || u.x > w[2] + r || u.z < w[1] - r || u.z > w[3] + r) continue;
      if (w.seg && MW.segPush) {
        const q = MW.segPush(w, u.x, u.z, r);
        if (q) { u.x = q[0]; u.z = q[1]; u.v *= 0.8; }
        continue;
      }
      const cx = clamp(u.x, w[0], w[2]);
      const cz = clamp(u.z, w[1], w[3]);
      const dx = u.x - cx;
      const dz = u.z - cz;
      const d = Math.hypot(dx, dz);
      if (d < r && d > 1e-6) {
        u.x += dx / d * (r - d);
        u.z += dz / d * (r - d);
        u.v *= 0.8;
      }
    }
  }

  /* patrouille : suit sa voie, choisit sa route à chaque carrefour */
  function patrouiller(u, dt) {
    const r = reseau();
    const cible = u.axe === 'x' ? u.x : u.z;
    const croisements = u.axe === 'x' ? r.x : r.z;
    for (const k of croisements) {
      const passe = (cible - k) * u.dir;
      if (Math.abs(passe) < 3 && u.decide !== k) {
        u.decide = k;
        const tirage = api.hasard();
        if (tirage < 0.4) {
          u.axe = u.axe === 'x' ? 'z' : 'x';
          u.ligne = k;
          u.dir = api.hasard() < 0.5 ? 1 : -1;
        }
      }
    }
    if (Math.abs(cible) > r.limite - 8 && cible * u.dir > 0) {
      u.dir = -u.dir;
    }
    const lateral = u.ligne + (u.axe === 'x' ? u.dir : -u.dir) * VOIE;
    const avance = (u.axe === 'x' ? u.x : u.z) + u.dir * 9;
    const aX = u.axe === 'x' ? avance : lateral;
    const aZ = u.axe === 'x' ? lateral : avance;
    mener(u, dt, aX, aZ, 9.5, 2.0);
    if (Math.abs(u.axe === 'x' ? u.z - lateral : u.x - lateral) > 4) {
      u.decide = null;
    }
  }

  function mettreAJourRect(u) {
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

  /* ═══════════ Sirène et gyrophares ═══════════ */
  let audio = null;
  function preparerSirene() {
    try {
      const Contexte = window.AudioContext || window.webkitAudioContext;
      if (!Contexte) return null;
      const ctx = new Contexte();
      const osc = ctx.createOscillator();
      osc.type = 'triangle';
      const lfo = ctx.createOscillator();
      lfo.frequency.value = 0.55;
      const profondeur = ctx.createGain();
      profondeur.gain.value = 260;
      lfo.connect(profondeur);
      profondeur.connect(osc.frequency);
      osc.frequency.value = 900;
      const gain = ctx.createGain();
      gain.gain.value = 0;
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start();
      lfo.start();
      return { ctx, gain };
    } catch (e) {
      return null;
    }
  }

  let volumeSirene = 0;
  function sirene(dt, distance) {
    const cible = distance != null && !MW.paused ? clamp(1 - distance / 220, 0, 1) : 0;
    volumeSirene += (cible - volumeSirene) * (1 - Math.exp(-6 * dt));
    api.volumeSirene = volumeSirene;
    if (volumeSirene < 0.01 && !audio) return;
    if (!audio) audio = preparerSirene();
    if (!audio) return;
    if (audio.ctx.state === 'suspended') audio.ctx.resume().catch(() => {});
    audio.gain.gain.value = volumeSirene * 0.08;
  }

  function clignoter(u, t) {
    const phase = Math.floor(t * 4.5) % 2;
    const clair = u.lumieres;
    u.lampes[0].color.setHex(clair ? (phase ? 0xff2a2a : 0x330606) : 0x330606);
    u.lampes[1].color.setHex(clair ? (phase ? 0x0a1c55 : 0x2c6bff) : 0x0a1235);
  }

  /* ═══════════ Poursuite et interpellation ═══════════ */
  let tempsJeu = 0;

  function joueur() {
    return MW.playerCar();
  }

  function enVoiture() {
    return MW.player().inCar;
  }

  function lancerAffaire(unite, infractions, opts) {
    const o = opts || {};
    affaire = {
      unite, infractions: infractions.slice(), niveau: 1, t: 0, phase: 'sommation', sommation: api.reglages.sommation, agent: null, barrage: [],
      perdu: 0, vu: tempsJeu, fourriere: false, lieu: o.lieu || null,
    };
    unite.etat = 'poursuite';
    unite.lumieres = true;
    MW.toast('Police : gyrophares derrière vous ! Rangez-vous sur le bord de la route et arrêtez-vous.', 'crit');
  }

  function ajouterInfraction(inf) {
    if (!affaire) return false;
    const deja = affaire.infractions.some((i) => i.type === inf.type);
    if (!deja) affaire.infractions.push(inf);
    return !deja;
  }

  function uniteLaPlusProche(portee) {
    const p = joueur();
    let meilleure = null;
    for (const u of unites) {
      if (u.etat !== 'patrouille' && u.etat !== 'repart') continue;
      const d = Math.hypot(u.x - p.x, u.z - p.z);
      if (d <= portee && (!meilleure || d < meilleure.d)) meilleure = { u, d };
    }
    return meilleure && meilleure.u;
  }

  api.declencher = function (infraction, opts) {
    const o = opts || {};
    if (affaire) return ajouterInfraction(infraction);
    const unite = uniteLaPlusProche(o.nimporte ? 1e9 : PORTEE_VUE);
    if (!unite) return false;
    lancerAffaire(unite, [infraction]);
    return true;
  };

  /* Point où la police doit aller pour s'arrêter 5,5 m DERRIÈRE le joueur : si elle arrive de devant, elle le contourne d'abord par le côté
     (vers l'intérieur de la voie de gauche) au lieu de traverser sa voiture. */
  function pointArret(u, p, dist) {
    const fx = Math.sin(p.ry);
    const fz = Math.cos(p.ry);
    const lx = Math.cos(p.ry);
    const lz = -Math.sin(p.ry);
    const avant = (u.x - p.x) * fx + (u.z - p.z) * fz;
    if (avant > -1.5) {
      return { x: p.x + lx * 4.5 - fx * 2, z: p.z + lz * 4.5 - fz * 2, contourne: true };
    }
    return { x: p.x - fx * dist, z: p.z - fz * dist, contourne: false };
  }

  /* Point à viser pour rejoindre le joueur en restant sur les rues : si les deux sont sur la même rue, tout droit ; sinon on roule jusqu'au
     carrefour qui mène à la rue du joueur (puis on tourne, au carrefour suivant, vers sa position). Le réseau est lu dynamiquement. */
  function croisementProche(valeurs, x) {
    let meilleur = valeurs[0];
    for (const v of valeurs) if (Math.abs(v - x) < Math.abs(meilleur - x)) meilleur = v;
    return meilleur;
  }

  function viseeRues(u, p) {
    const r = reseau();
    const ru = rueProche(u.x, u.z, 9);
    const rp = rueProche(p.x, p.z, 9);
    if (!ru) return { x: croisementProche(r.x, u.x), z: croisementProche(r.z, u.z) };
    if (rp && rp.axe === ru.axe && rp.ligne === ru.ligne) return { x: p.x, z: p.z };
    const versX = (axe, ligne) => (rp && rp.axe === 'z' ? rp.ligne : croisementProche(r.x, p.x));
    const versZ = (axe, ligne) => (rp && rp.axe === 'x' ? rp.ligne : croisementProche(r.z, p.z));
    let visee;
    if (ru.axe === 'x') visee = { x: versX(), z: ru.ligne };
    else visee = { x: ru.ligne, z: versZ() };
    if (Math.hypot(visee.x - u.x, visee.z - u.z) < 14) {
      /* au carrefour : on prend la rue perpendiculaire vers le joueur */
      if (ru.axe === 'x') visee = { x: visee.x, z: versZ() };
      else visee = { x: versX(), z: visee.z };
    }
    return visee;
  }

  function suivre(u, dt) {
    const p = joueur();
    const fx = Math.sin(p.ry);
    const fz = Math.cos(p.ry);
    const distance = Math.hypot(p.x - u.x, p.z - u.z);
    const vitesseJoueur = Math.abs(p.speed);
    let cx = p.x;
    let cz = p.z;
    let vitesse = 19;
    if (distance < 22) {
      const arret = pointArret(u, p, 5.5);
      cx = arret.x;
      cz = arret.z;
      vitesse = Math.max(vitesseJoueur + 2, 3) * clamp(distance / 7, 0.2, 1.4);
      if (vitesseJoueur < 1.5) vitesse = arret.contourne ? 5 : clamp(Math.hypot(cx - u.x, cz - u.z), 0, 6);
    } else {
      const visee = viseeRues(u, p);
      cx = visee.x;
      cz = visee.z;
    }
    mener(u, dt, cx, cz, vitesse, 3.0);
    repousser(u);
    return distance;
  }

  /* l'agent : un petit personnage qui marche de la voiture de police à la portière du conducteur */
  function creerAgent() {
    if (typeof MWPUP === 'undefined') return null;
    try {
      const ap = MWPUP.genAp(api.hasard, { fem: api.hasard() < 0.35 });
      ap.work = 0x1b2a4a;
      const pup = MWPUP.make(ap, { tenue: 'travail' });
      MW.scene.add(pup.g);
      return pup;
    } catch (e) {
      return null;
    }
  }

  function placerAgent(a) {
    if (!a.agent) return;
    a.agent.place(a.ax, a.az, a.ary);
  }

  function interpeller(dt) {
    const u = affaire.unite;
    const p = joueur();
    const fx = Math.sin(p.ry);
    const fz = Math.cos(p.ry);
    const lx = Math.cos(p.ry);
    const lz = -Math.sin(p.ry);
    /* la voiture de police s'arrête 5,5 m derrière */
    const arret = pointArret(u, p, 5.5);
    const derriere = Math.hypot(arret.x - u.x, arret.z - u.z);
    mener(u, dt, arret.x, arret.z, arret.contourne ? 4 : clamp((derriere - 0.4) * 0.9, 0, 8), 3);
    repousser(u);
    if (affaire.phase === 'arret') {
      if (!arret.contourne && derriere < 3.2 && u.v < 1.6) {
        affaire.phase = 'marche';
        affaire.ax = u.x + Math.cos(u.ry) * 1.5;
        affaire.az = u.z - Math.sin(u.ry) * 1.5;
        affaire.ary = u.ry;
        affaire.agent = creerAgent();
        if (affaire.agent) affaire.agent.set('walk');
      }
      return;
    }
    if (affaire.phase === 'marche') {
      const but = { x: p.x + lx * (p.W / 2 + 0.55) + fx * 0.4, z: p.z + lz * (p.W / 2 + 0.55) + fz * 0.4 };
      const dx = but.x - affaire.ax;
      const dz = but.z - affaire.az;
      const d = Math.hypot(dx, dz);
      if (d < 0.4 || affaire.t > 14) {
        if (affaire.agent) affaire.agent.set('parle');
        affaire.phase = 'dialogue';
        ouvrirDialogue();
      } else {
        affaire.ary = Math.atan2(dx, dz);
        affaire.ax += dx / d * Math.min(1.6 * dt, d);
        affaire.az += dz / d * Math.min(1.6 * dt, d);
        placerAgent(affaire);
        if (affaire.agent) affaire.agent.update(dt);
      }
    }
    if (affaire.phase === 'retour') {
      const dx = u.x - affaire.ax;
      const dz = u.z - affaire.az;
      const d = Math.hypot(dx, dz);
      if (d < 1.4) {
        finirAffaire();
      } else {
        affaire.ary = Math.atan2(dx, dz);
        affaire.ax += dx / d * 1.8 * dt;
        affaire.az += dz / d * 1.8 * dt;
        placerAgent(affaire);
        if (affaire.agent) {
          affaire.agent.set('walk');
          affaire.agent.update(dt);
        }
      }
    }
  }

  /* ═══════════ Dialogue, amende, points ═══════════ */
  function totalAffaire() {
    let montant = 0;
    let points = 0;
    const lignes = [];
    for (const inf of affaire.infractions) {
      const b = api.bareme(inf);
      montant += b.montant;
      points += b.points;
      lignes.push({ ...b, inf });
    }
    const d = donnees();
    if (d.pts <= 0 && !affaire.infractions.some((i) => i.type === 'sanspermis')) {
      const b = api.bareme({ type: 'sanspermis' });
      montant += b.montant;
      lignes.push({ ...b, inf: { type: 'sanspermis' } });
    }
    if (affaire.fourriere) montant += FRAIS_FOURRIERE;
    return { montant, points, lignes };
  }

  function texteAffaire() {
    const t = totalAffaire();
    const points = (n) => (n ? `, ${n} point${n > 1 ? 's' : ''}` : '');
    const items = t.lignes.map((l) => `<li>${esc(l.texte)} — <b>${fmt(l.montant)}</b>${points(l.points)}</li>`).join('');
    return `<ul class="mw-cond">${items}</ul>${affaire.fourriere ? `<p><b>Mise en fourrière</b> : ${fmt(FRAIS_FOURRIERE)} de frais.</p>` : ''}`
      + `<p>Total : <b>${fmt(t.montant)}</b> · ${t.points} point${t.points > 1 ? 's' : ''} du permis (il vous en reste ${donnees().pts}).</p>`;
  }

  function ouvrirDialogue() {
    const grave = affaire.niveau > 1;
    const intro = grave
      ? "« Vous avez refusé de vous arrêter, Monsieur. Permis et carte grise. »"
      : '« Bonjour, contrôle de police. Vous avez commis une infraction. Voici ce que j\'ai constaté : »';
    MW.panel('Contrôle de police', `<p><i>${esc(intro)}</i></p>${texteAffaire()}
      <div class="mw-btns v">
       <button type="button" class="btn" data-mw="coop">Coopérer : « Vous avez raison, je paie. »</button>
       <button type="button" class="btn ghost" data-mw="contest">Contester : « Je n'étais pas en infraction. »</button>
       <button type="button" class="btn ghost" data-mw="excuse">S'excuser : « Pardon, je n'ai pas fait attention. »</button>
      </div>`, {
      onClick: (a) => choisir(a),
      onClose: () => {
        if (affaire && affaire.phase === 'dialogue' && !affaire.choisi) setTimeout(ouvrirDialogue, 60);
      },
    });
  }

  function choisir(action) {
    if (!affaire || affaire.phase !== 'dialogue') return;
    affaire.choisi = true;
    const t = totalAffaire();
    let montant = t.montant;
    let points = t.points;
    let phrase = '« Très bien. Voici votre avis de contravention. »';
    if (action === 'contest') {
      const chance = affaire.niveau > 1 ? 0 : t.lignes.every((l) => l.inf.type === 'vitesse' && l.inf.exces < 15) ? 0.4 : 0.15;
      if (api.hasard() < chance) {
        montant = 0;
        points = 0;
        phrase = "« Hmm. Vérification faite, je vous accorde le bénéfice du doute. Circulez, mais soyez prudent. »";
      } else {
        montant = Math.round(montant * 1.3);
        phrase = "« Les faits sont clairs. Contester ne change rien : l'amende est majorée de 30 %. »";
      }
    } else if (action === 'excuse') {
      if (affaire.niveau > 1) {
        phrase = "« Trop tard pour les excuses : vous avez fui. »";
      } else {
        const leger = t.montant <= 150;
        montant = Math.round(montant * (leger ? 0.8 : 0.9));
        if (leger && points > 1) points -= 1;
        phrase = '« Bon, je note votre bonne foi. Je réduis l\'amende, mais restez attentif. »';
      }
    }
    appliquer(montant, points, phrase, t);
  }

  function appliquer(montant, points, phrase, total) {
    const d = donnees();
    d.seq++;
    const numero = 'PV-' + String(d.seq).padStart(4, '0');
    const motifs = total.lignes.map((l) => l.texte);
    if (montant > 0) MW.money(-montant, 'Amende : ' + motifs[0]);
    d.pts = Math.max(0, d.pts - points);
    if (montant > 0 || points > 0) d.derniere = MW.S.day;
    const avis = {
      no: numero, jour: MW.S.day, heure: MW.timeStr(), motifs, montant, points, lieu: lieuDe(), statut: montant > 0 ? 'payée' : 'classée',
    };
    d.avis.unshift(avis);
    if (d.avis.length > 30) d.avis.pop();
    const fourriere = affaire.fourriere;
    affaire.resultat = { avis, phrase, fourriere };
    MW.panel('Avis de contravention', avisHtml(avis, phrase, fourriere), {
      onClick: () => MW.closePanel(),
      onClose: () => terminerDialogue(fourriere),
    });
  }

  function lieuDe() {
    const p = joueur();
    const rue = rueProche(p.x, p.z, 12);
    if (rue && MW.streets) {
      const noms = rue.axe === 'x' ? MW.streets.ew : MW.streets.ns;
      return noms[rue.indice] || 'en ville';
    }
    return 'en ville';
  }

  function avisHtml(a, phrase, fourriere) {
    return `<p><i>${esc(phrase)}</i></p>
      <div class="mw-prt"><div class="mw-prt-h"><b>Avis de contravention ${esc(a.no)}</b>
      <span class="mw-tag${a.montant ? ' warn' : ' ok'}">${esc(a.statut)}</span></div>
      <small>${esc(a.heure)} · ${esc(a.lieu)}</small>
      <ul class="mw-cond">${a.motifs.map((m) => `<li>${esc(m)}</li>`).join('')}</ul>
      <p>Montant : <b>${fmt(a.montant)}</b> · retrait de <b>${a.points}</b> point${a.points > 1 ? 's' : ''}
      · solde du permis : <b>${donnees().pts}/${POINTS_MAX}</b></p>
      ${fourriere ? `<p>Votre voiture est mise en fourrière : elle vous est rendue à ${esc(FOURRIERE.nom)}.</p>` : ''}</div>
      <div class="mw-btns"><button type="button" class="btn" data-mw="ok">Prendre l'avis</button></div>`;
  }

  function terminerDialogue(fourriere) {
    if (!affaire) return;
    affaire.phase = 'retour';
    if (fourriere) {
      MW.teleport(FOURRIERE.x, FOURRIERE.z, FOURRIERE.ry);
      affaire.unite.x = FOURRIERE.x - 6;
      affaire.unite.z = FOURRIERE.z - 6;
      affaire.ax = affaire.unite.x;
      affaire.az = affaire.unite.z;
    }
  }

  function finirAffaire() {
    const u = affaire.unite;
    if (affaire.agent) {
      MW.scene.remove(affaire.agent.g);
      if (affaire.agent.dispose) affaire.agent.dispose();
    }
    for (const b of affaire.barrage) retirerUnite(b);
    u.etat = 'repart';
    u.lumieres = false;
    u.attente = 0;
    attenteAffaire = api.reglages.delai;
    affaire = null;
    MW.hud('police', '');
  }

  /* barrage : trois voitures en travers de la route, 110 m devant le joueur */
  function poserBarrage() {
    const p = joueur();
    const axe = Math.abs(Math.sin(p.ry)) > Math.abs(Math.cos(p.ry)) ? 'x' : 'z';
    const dir = (axe === 'x' ? Math.sin(p.ry) : Math.cos(p.ry)) > 0 ? 1 : -1;
    const rue = rueProche(p.x, p.z, 12);
    if (!rue || rue.axe !== axe) return;
    const r = reseau();
    const croisements = axe === 'x' ? r.x : r.z;
    let devant = (axe === 'x' ? p.x : p.z) + dir * 110;
    /* pas dans un carrefour : on recule jusqu'au milieu d'un îlot */
    for (const k of croisements) {
      if (Math.abs(devant - k) < 16) devant = k - dir * 17;
    }
    for (const decalage of [-4.6, 0, 4.6]) {
      const x = axe === 'x' ? devant : rue.ligne + decalage;
      const z = axe === 'x' ? rue.ligne + decalage : devant;
      const b = nouvelleUnite(x, z, axe === 'x' ? 0 : Math.PI / 2, 'barrage');
      b.lumieres = true;
      affaire.barrage.push(b);
    }
    MW.toast('Police : un barrage vous attend plus loin !', 'crit');
  }

  /* ═══════════ Boucle d'une affaire ═══════════ */
  function afficherHud() {
    if (!affaire) return;
    let html;
    if (affaire.phase === 'sommation') {
      html = `<b>🚔 Police</b> · rangez-vous et arrêtez-vous (${Math.max(0, Math.ceil(affaire.sommation))} s)`;
    } else if (affaire.niveau > 1 && (affaire.phase === 'poursuite' || affaire.phase === 'sommation')) {
      html = `<b>🚨 Poursuite</b> · niveau ${affaire.niveau} : arrêtez-vous !`;
    } else if (affaire.phase === 'poursuite') {
      html = `<b>🚨 Poursuite</b> · niveau ${affaire.niveau} : arrêtez-vous !`;
    } else {
      html = '<b>🚔 Contrôle de police</b>';
    }
    MW.hud('police', html);
  }

  function escalade() {
    if (!affaire || affaire.niveau > 1) return;
    affaire.niveau = 2;
    affaire.phase = 'poursuite';
    ajouterInfraction({ type: 'fuite' });
    MW.toast("Refus d'obtempérer ! La police vous poursuit : arrêtez-vous.", 'crit');
  }

  function gererAffaire(dt) {
    const u = affaire.unite;
    const p = joueur();
    affaire.t += dt;
    afficherHud();
    if (!enVoiture() && affaire.phase !== 'dialogue' && affaire.phase !== 'retour' && affaire.phase !== 'marche') {
      /* le joueur est descendu de voiture : la police s'arrête à côté et le contrôle commence */
      affaire.phase = 'arret';
    }
    if (affaire.phase === 'sommation' || affaire.phase === 'poursuite') {
      const distance = suivre(u, dt);
      const lent = Math.abs(p.speed) < 1.2;
      if (lent && distance < 16) {
        affaire.phase = 'arret';
        return;
      }
      if (affaire.phase === 'sommation') {
        affaire.sommation -= dt;
        if (affaire.sommation <= 0 && !lent) escalade();
        else if (affaire.sommation <= 0) affaire.sommation = Math.min(3, api.reglages.sommation);
      }
      if (affaire.niveau > 1) {
        if (!affaire.barrage.length && affaire.t > 22) poserBarrage();
        if (affaire.t > 42) affaire.fourriere = true;
      }
      /* la police perd le joueur : avis par courrier, majoré */
      if (distance > 165) affaire.perdu += dt;
      else affaire.perdu = 0;
      if (affaire.perdu > 10) echapper();
    } else {
      interpeller(dt);
    }
  }

  function echapper() {
    const d = donnees();
    const t = totalAffaire();
    const montant = Math.round(t.montant * 1.5);
    d.dettes.push({ montant, motifs: t.lignes.map((l) => l.texte), points: t.points, jour: MW.S.day });
    MW.toast('Vous avez semé la police… mais votre plaque a été relevée : un avis arrivera par courrier.', 'warn');
    for (const b of affaire.barrage) retirerUnite(b);
    affaire.unite.etat = 'repart';
    affaire.unite.lumieres = false;
    attenteAffaire = api.reglages.delai;
    affaire = null;
    MW.hud('police', '');
  }

  /* ═══════════ Détection des infractions ═══════════ */
  const suivi = { exces: 0, feuRouge: false, dansCarrefour: false, controleT: 0, contact: 0, avertiVitesse: 0 };

  function signalRouge(axe) {
    try {
      const s = window.__mwvie && __mwvie.sig ? __mwvie.sig() : null;
      return s ? s[axe === 'x' ? 0 : 1] === 2 : false;
    } catch (e) {
      return false;
    }
  }

  function dansCarrefour(x, z) {
    const r = reseau();
    return r.x.some((a) => Math.abs(x - a) < 7) && r.z.some((b) => Math.abs(z - b) < 7);
  }

  function detecter(dt) {
    if (!enVoiture() || affaire || attenteAffaire > 0 || MW.paused) {
      suivi.exces = 0;
      return;
    }
    const p = joueur();
    const kmh = Math.abs(p.speed) * KMH;
    const limite = api.limiteAt(p.x, p.z);
    /* excès de vitesse */
    if (kmh > limite + TOLERANCE) suivi.exces += dt;
    else suivi.exces = Math.max(0, suivi.exces - dt);
    if (suivi.exces > 1.2) {
      const unite = uniteLaPlusProche(PORTEE_VUE);
      if (unite) {
        suivi.exces = 0;
        lancerAffaire(unite, [{ type: 'vitesse', exces: kmh - limite, limite, vitesse: kmh }]);
        return;
      }
    }
    /* feu rouge grillé : on entre dans le carrefour pendant que le feu de sa rue est rouge */
    const dedans = dansCarrefour(p.x, p.z);
    if (dedans && !suivi.dansCarrefour && Math.abs(p.speed) > 2.5) {
      const axe = Math.abs(Math.sin(p.ry)) > Math.abs(Math.cos(p.ry)) ? 'x' : 'z';
      if (signalRouge(axe)) {
        const unite = uniteLaPlusProche(PORTEE_VUE + 20);
        if (unite) lancerAffaire(unite, [{ type: 'feu' }]);
      }
    }
    suivi.dansCarrefour = dedans;
    if (affaire) return;
    /* choc avec un piéton ou une voiture de la rue */
    const choc = chocAvecTiers();
    if (choc) {
      const unite = uniteLaPlusProche(PORTEE_VUE) || uniteLaPlusProche(400);
      if (unite) lancerAffaire(unite, [{ type: choc }]);
      return;
    }
    /* contrôle d'une voiture trop modifiée, quand une patrouille croise le joueur de près */
    const proche = uniteLaPlusProche(22);
    if (proche && kmh < 70) {
      suivi.controleT += dt;
      if (suivi.controleT > 1.5) {
        suivi.controleT = -25;
        const motifs = infractionsMods();
        if (motifs.length && api.hasard() < 0.5) lancerAffaire(proche, [{ type: 'modifie', motifs }]);
      }
    } else {
      suivi.controleT = Math.min(0, suivi.controleT);
    }
  }

  function infractionsMods() {
    try {
      if (typeof MWTUNE === 'undefined' || !MWTUNE.status) return [];
      const st = MWTUNE.status();
      return (st.legal || []).filter((l) => !l.soft).map((l) => l.txt);
    } catch (e) {
      return [];
    }
  }

  /* contact entre la voiture du joueur et un piéton ou une voiture de la rue (hors police) */
  function chocAvecTiers() {
    if (!window.__mwvie || typeof MWPHYS === 'undefined') return null;
    const p = joueur();
    if (Math.abs(p.speed) < 2.5) return null;
    const rect = MWPHYS.rectangle({ x: p.x, z: p.z, ry: p.ry }, { L: p.L || 4, W: p.W || 1.8 }, 0);
    for (const q of __mwvie.peds) {
      if (q.on && Math.abs(q.x - p.x) < 4 && Math.abs(q.z - p.z) < 4 && MWPHYS.distanceRectangle(rect, q.x, q.z) < 0.42) return 'pieton';
    }
    for (const c of __mwvie.cars) {
      if (!c.on || Math.abs(c.x - p.x) > 6 || Math.abs(c.z - p.z) > 6) continue;
      if (MWPHYS.distanceRectangle(rect, c.x, c.z) < Math.min(c.W / 2 + 0.2, 1.2) + 0.9 && c.hold > 0) return 'accident';
    }
    return null;
  }

  /* ═══════════ Compteur : limite de la rue ═══════════ */
  function afficherLimite() {
    const el = document.getElementById('mwSpeed');
    if (!el || el.hidden || !enVoiture()) return;
    const p = joueur();
    const limite = api.limiteAt(p.x, p.z);
    const kmh = Math.abs(p.speed) * KMH;
    el.textContent = `${Math.round(kmh)} km/h · limite ${limite}`;
    el.style.color = kmh > limite + TOLERANCE ? '#ff8a7a' : '';
  }

  /* ═══════════ Amendes, permis, courrier ═══════════ */
  api.ouvrirAmendes = function () {
    const d = donnees();
    const avis = d.avis.map((a) => `<div class="mw-prt"><div class="mw-prt-h"><b>${esc(a.no)} · jour ${a.jour}</b>
      <span class="mw-tag${a.montant ? ' warn' : ' ok'}">${esc(a.statut)}</span></div>
      <small>${esc(a.lieu)}</small><ul class="mw-cond">${a.motifs.map((m) => `<li>${esc(m)}</li>`).join('')}</ul>
      <p>${fmt(a.montant)} · ${a.points} point${a.points > 1 ? 's' : ''}</p></div>`).join('') || '<p class="hint">Aucun avis de contravention.</p>';
    const dus = d.dettes.reduce((somme, x) => somme + x.montant, 0);
    const dettes = d.dettes.length ? `<p class="mw-soon">${d.dettes.length} avis à recevoir par courrier : ${fmt(dus)}.</p>` : '';
    const permis = d.pts <= 0 ? '<p><b>Permis invalidé</b> : chaque contrôle sera plus lourd. Un point revient après sept jours sans infraction.</p>' : '';
    MW.panel('Amendes et permis', `<p>Permis à points : <b>${d.pts}/${POINTS_MAX}</b></p>${permis}${dettes}${avis}`, { onClick: () => MW.closePanel() });
  };

  function courrier(jour) {
    const d = donnees();
    if (d.dettes.length) {
      let total = 0;
      let points = 0;
      for (const dette of d.dettes) {
        total += dette.montant;
        points += dette.points;
        d.seq++;
        d.avis.unshift({
          no: 'PV-' + String(d.seq).padStart(4, '0'), jour, heure: MW.timeStr(), motifs: dette.motifs, montant: dette.montant, points: dette.points,
          lieu: 'avis reçu par courrier', statut: 'payée',
        });
      }
      d.dettes.length = 0;
      MW.money(-total, 'Amendes reçues par courrier');
      d.pts = Math.max(0, d.pts - points);
      d.derniere = jour;
      MW.toast(`Courrier : amende de ${fmt(total)} (majorée) et ${points} point(s) en moins.`, 'warn');
    }
    if (jour - d.derniere >= 7 && d.pts < POINTS_MAX) {
      d.pts++;
      d.derniere = jour - 0;
      MW.toast(`Permis : un point récupéré (${d.pts}/${POINTS_MAX}).`, 'good');
    }
  }

  /* ═══════════ Boucle générale ═══════════ */
  function voulues() {
    const niveau = typeof MWD !== 'undefined' && MWD.Q ? MWD.Q.level : 'moyenne';
    const nuit = MW.isNight();
    return nuit || niveau === 'basse' ? 1 : 2;
  }

  /* Dans un bâtiment (garage, atelier, logement) ou loin : on masque panneaux et voitures de police pour ne pas ajouter d'appels de dessin.
     On regarde où est le joueur lui-même : à pied, sa voiture peut être garée dehors pendant qu'il travaille à l'atelier. */
  function masquerHorsDeVue(voiture) {
    const pieton = MW.player();
    const p = pieton.inCar ? voiture : pieton;
    const dedans = (MW.zones || []).some((z) => Math.abs(p.x - z.x) <= z.w / 2 && Math.abs(p.z - z.z) <= z.d / 2);
    if (api.panneaux) api.panneaux.visible = !dedans;
    for (const u of unites) u.g.visible = !dedans && Math.hypot(u.x - p.x, u.z - p.z) < 170;
  }

  function onTick(dt) {
    if (!MW.isOpen() || !MW.S) return;
    const pas = Math.min(dt, 0.05);
    if (MW.paused) {
      sirene(pas, null);
      return;
    }
    tempsJeu += pas;
    if (attenteAffaire > 0) attenteAffaire -= pas;
    const p = joueur();
    masquerHorsDeVue(p);
    /* maintien du nombre de patrouilles */
    chronoUnite += pas;
    if (chronoUnite > 2) {
      chronoUnite = 0;
      const patrouilles = unites.filter((u) => u.etat === 'patrouille' || u.etat === 'repart').length;
      if (patrouilles < voulues() && unites.length < 8) lancerPatrouille(p);
      for (const u of unites.slice()) {
        const loin = Math.hypot(u.x - p.x, u.z - p.z) > 240;
        if (loin && (u.etat === 'patrouille' || u.etat === 'repart')) retirerUnite(u);
      }
    }
    for (const u of unites.slice()) {
      if (u.etat === 'patrouille' || u.etat === 'repart') {
        if (u.etat === 'repart') {
          u.attente += pas;
          if (u.attente > 2) u.etat = 'patrouille';
        }
        patrouiller(u, pas);
        repousser(u);
      }
      if (u.choc && MWPHYS.avancerChoc) MWPHYS.avancerChoc(u, pas, false);   /* [conduite] voiture poussée par un choc (js/40p) */
      mettreAJourRect(u);
      clignoter(u, tempsJeu);
    }
    if (affaire) gererAffaire(pas);
    detecter(pas);
    /* sirène : la poursuite la plus proche */
    let proche = null;
    for (const u of unites) if (u.lumieres) proche = Math.min(proche == null ? 1e9 : proche, Math.hypot(u.x - p.x, u.z - p.z));
    sirene(pas, proche);
    afficherLimite();
    /* hook de js/53 : les voitures de la rue évitent les voitures de police */
    if (window.__mwvie) {
      __mwvie.extra.length = 0;
      for (const u of unites) __mwvie.extra.push({ x: u.x, z: u.z, ry: u.ry, L: u.spec.L, W: u.spec.W, v: u.v });
    }
  }

  api.etat = () => ({
    points: donnees().pts,
    suspendu: donnees().pts <= 0,
    affaire: affaire && { phase: affaire.phase, niveau: affaire.niveau, infractions: affaire.infractions.map((i) => i.type), t: affaire.t },
    unites: unites.length,
    avis: donnees().avis.length,
    dettes: donnees().dettes.length,
  });
  api.unites = () => unites.map((u) => ({ x: u.x, z: u.z, ry: u.ry, v: u.v, etat: u.etat, lumieres: u.lumieres }));
  api.reset = function () {
    for (const u of unites.slice()) retirerUnite(u);
    if (affaire && affaire.agent) MW.scene.remove(affaire.agent.g);
    affaire = null;
    attenteAffaire = 0;
    MW.hud('police', '');
  };

  /* ═══════════ Démarrage ═══════════ */
  MW.on('start', () => {
    api.reset();
    donnees();
    if (!api.panneaux) placerPanneaux();
    MW.addButton('police', 'Amendes', api.ouvrirAmendes);
  });
  MW.on('day', (jour) => courrier(jour));
  MW.on('tick', onTick);
  MW.on('close', () => {
    sirene(0.1, null);
  });
  /* [conduite] les voitures de police encaissent les chocs selon leur masse (js/40p) */
  if (MWPHYS.ajouterVehicules) {
    MWPHYS.ajouterVehicules({
      liste: () => unites,
      decrire: (u, d) => Object.assign(d, {
        x: u.x, z: u.z, ry: u.ry, L: u.spec.L, W: u.spec.W, m: 1550, absolu: false,
        vx: Math.sin(u.ry) * u.v + (u.choc ? u.choc.vx : 0), vz: Math.cos(u.ry) * u.v + (u.choc ? u.choc.vz : 0),
      }),
      apres: (u) => mettreAJourRect(u),
    });
  }
  return api;
})();
window.__mwpol = MWPOL;
