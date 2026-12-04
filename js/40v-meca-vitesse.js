'use strict';
/* ───────────── Mode « Mécanicien » — SENSATION DE VITESSE au volant : caméra, vues, lignes de vitesse, compteurs ─────────────
   Ce que font les jeux de course pour que la vitesse se sente, sans rien ajouter à la scène 3D (aucun appel de dessin, aucune lumière) :
     · caméra de poursuite vivante : elle recule et s'abaisse avec la vitesse, le champ de vision s'élargit (64° à l'arrêt, 84° vers
       250 km/h), elle est repoussée à l'accélération et avancée au freinage, suit le cap avec un léger retard (on voit la voiture
       tourner et glisser) et tremble un peu à haute vitesse et lors d'un choc ;
     · trois vues sur la touche C (au volant) : poursuite, capot, cockpit (yeux du conducteur, habitacle de js/40c) ; le choix est
       mémorisé ; une seule bulle annonce la vue (elle remplace la précédente) ;
     · lignes de vitesse : traits discrets qui filent depuis le point de fuite au-delà de 90 km/h, et vignettage léger
       (canevas 2D posé sur la vue 3D) ;
     · compteurs à aiguille : compte-tours (zone rouge, rapport engagé, témoin de passage) et compteur de vitesse, dessinés
       sur un petit canevas 2D (le texte « km/h · limite » de js/40 et js/62 reste affiché au centre).
   Lit l'état de la voiture du joueur : MW.carDyn() (vitesse, accélérations, régime, rapport, choc) et MW.carSpec() (groupe js/40m).
   S'accroche à js/40 par MW.camVoiture (caméra au volant).

   ═══ API `MWVIT` (aussi `window.__mwvit`) ═══
   MWVIT.vue()                 vue actuelle : 'poursuite' | 'capot' | 'cockpit'
   MWVIT.changerVue(nom)       change de vue (sans argument : la suivante, comme la touche C)
   MWVIT.etat()                {fov, distance, hauteur, tremblement, lignes (opacité 0..1), compteurs (affichés ?)} pour les tests
   Données : la vue choisie est gardée dans localStorage (« bea.meca.vue »). */
const MWVIT = (() => {
  const T = THREE;
  const api = {};
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const VUES = ['poursuite', 'capot', 'cockpit'];
  const NOMS = { poursuite: 'Vue de poursuite', capot: 'Vue capot', cockpit: 'Vue cockpit' };
  const CLE_VUE = 'bea.meca.vue';
  const FOV_ARRET = 64;
  const FOV_MAXI = 84;
  const V_REF = 70;   /* m/s (≈ 250 km/h) : vitesse où les effets sont au maximum */

  let vue = 'poursuite';
  try {
    const memo = localStorage.getItem(CLE_VUE);
    if (VUES.indexOf(memo) >= 0) {
      vue = memo;
    }
  } catch (e) { /* stockage indisponible : vue par défaut */ }

  /* état lissé de la caméra */
  const cam = { cap: 0, distance: 7, hauteur: 2.8, fov: FOV_ARRET, recul: 0, secousse: 0, t: 0, fovPieton: null };
  const etat = { fov: FOV_ARRET, distance: 7, hauteur: 2.8, tremblement: 0, lignes: 0, compteurs: false };
  const vCible = new T.Vector3();
  const vRegard = new T.Vector3();

  /* angle le plus court entre deux caps */
  const ecartAngle = (a, b) => Math.atan2(Math.sin(a - b), Math.cos(a - b));

  /* bruit doux (somme de sinus) pour le tremblement */
  const bruit = (t, graine) => Math.sin(t * 13.1 + graine) * 0.5 + Math.sin(t * 23.7 + graine * 2.3) * 0.3 + Math.sin(t * 41.3 + graine * 0.7) * 0.2;

  /* ═══════════ Caméra au volant ═══════════ */
  function cameraVoiture(camera, dt, dejaPlacee) {
    const voiture = MW.playerCar();
    const dyn = MW.carDyn();
    const mesh = voiture.mesh;
    if (!mesh) {
      return false;
    }
    if (cam.fovPieton == null) {
      cam.fovPieton = camera.fov;
    }
    const v = Math.abs(dyn.u);
    const k = clamp(v / V_REF, 0, 1);
    cam.t += dt;
    /* secousse : choc (vitesse d'impact) et vibrations à haute vitesse */
    if (dyn.choc > 1.5) {
      cam.secousse = Math.min(1, Math.max(cam.secousse, dyn.choc / 12));
    }
    cam.secousse *= Math.exp(-5 * dt);
    const tremble = 0.018 * Math.pow(clamp((v - 25) / 45, 0, 1), 1.5) + 0.12 * cam.secousse;
    etat.tremblement = tremble;
    const fovCible = vue === 'poursuite' ? FOV_ARRET + (FOV_MAXI - FOV_ARRET) * Math.pow(k, 1.2) : (vue === 'capot' ? 66 : 58) + 14 * Math.pow(k, 1.2);
    cam.fov += (fovCible - cam.fov) * Math.min(1, dt * 3);
    if (Math.abs(camera.fov - cam.fov) > 0.05) {
      camera.fov = cam.fov;
      camera.updateProjectionMatrix();
    }
    etat.fov = cam.fov;
    const sx = bruit(cam.t, 1) * tremble;
    const sy = bruit(cam.t, 4) * tremble;
    /* vue cockpit : habitacle dessiné à la place de la caisse (js/40c) */
    if (vue === 'cockpit') {
      MWCOCK.montrer(mesh, dyn.steer);
    } else {
      MWCOCK.cacher();
    }
    if (vue === 'poursuite') {
      placerPoursuite(camera, dt, dejaPlacee, voiture, dyn, k, sx, sy);
    } else {
      placerABord(camera, mesh, sx, sy);
    }
    return true;
  }

  function placerPoursuite(camera, dt, dejaPlacee, voiture, dyn, k, sx, sy) {
    /* la caméra suit le cap avec retard, et regarde un peu dans le sens de la glisse */
    const glisse = Math.abs(dyn.u) > 3 ? clamp(Math.atan2(-dyn.w, Math.abs(dyn.u)), -0.5, 0.5) * 0.45 : 0;
    const capVoulu = voiture.ry + glisse * Math.sign(dyn.u || 1);
    if (!dejaPlacee) {
      cam.cap = capVoulu;
    }
    cam.cap += ecartAngle(capVoulu, cam.cap) * Math.min(1, dt * 4.5);
    /* recul : repoussée à l'accélération, avancée au freinage */
    cam.recul += (clamp(-dyn.ax * 0.09, -0.7, 0.9) - cam.recul) * Math.min(1, dt * 3);
    const distance = 6.4 + 1.9 * k - cam.recul;
    const hauteur = 2.75 - 0.75 * k;
    cam.distance = distance;
    cam.hauteur = hauteur;
    etat.distance = distance;
    etat.hauteur = hauteur;
    const fx = Math.sin(cam.cap);
    const fz = Math.cos(cam.cap);
    vCible.set(voiture.x - fx * distance + fz * sx, hauteur + sy, voiture.z - fz * distance - fx * sx);
    if (!dejaPlacee) {
      camera.position.copy(vCible);
    } else {
      camera.position.lerp(vCible, Math.min(1, dt * 12));
    }
    const avance = 5 + 4 * k;
    vRegard.set(voiture.x + fx * avance, 1.15 - 0.15 * k, voiture.z + fz * avance);
    camera.up.set(0, 1, 0);
    camera.lookAt(vRegard);
  }

  /* vue capot ou cockpit : la caméra est attachée à la caisse (elle suit donc le roulis et le tangage de js/40s) */
  function placerABord(camera, mesh, sx, sy) {
    const ud = mesh.userData || {};
    const L = ud.L || 4.2;
    const H = ud.H || 1.45;
    if (vue === 'capot') {
      vCible.set(0, H * 0.86, L / 2 - (ud.hoodLen || 1) - 0.05);
    } else {
      /* yeux du conducteur (js/40c, d'après l'ancre « cabin » de js/44) */
      const oeil = MWCOCK.oeil(mesh);
      vCible.set(oeil.x, oeil.y, oeil.z);
    }
    vCible.x += sx * 0.3;
    vCible.y += sy * 0.3;
    vRegard.set(vCible.x * 0.3, vCible.y - 0.35, vCible.z + 20);
    mesh.updateMatrixWorld();
    mesh.localToWorld(vCible);
    mesh.localToWorld(vRegard);
    camera.position.copy(vCible);
    camera.up.set(0, 1, 0);
    camera.lookAt(vRegard);
    etat.distance = 0;
    etat.hauteur = vCible.y;
  }

  /* à pied : on rend son champ de vision à la caméra */
  function rendreCamera() {
    if (cam.fovPieton != null && MW.cam) {
      MW.cam.fov = cam.fovPieton;
      MW.cam.updateProjectionMatrix();
      cam.fovPieton = null;
    }
  }

  api.vue = () => vue;
  api.changerVue = function (nom) {
    const i = VUES.indexOf(vue);
    vue = VUES.indexOf(nom) >= 0 ? nom : VUES[(i + 1) % VUES.length];
    try {
      localStorage.setItem(CLE_VUE, vue);
    } catch (e) { /* rien */ }
    MW.toast(NOMS[vue] + ' (C pour changer)', 'info', 'vue');   /* une seule bulle, remplacée à chaque appui */
    return vue;
  };
  api.etat = () => Object.assign({}, etat);

  /* ═══════════ Superpositions 2D : lignes de vitesse, vignettage, compteurs ═══════════ */
  let couche = null;
  const NB_LIGNES = 46;
  const lignes = [];

  function creerCouche() {
    const racine = document.getElementById('mwRoot');
    if (!racine) {
      return null;
    }
    const vitesse = document.createElement('canvas');
    vitesse.className = 'mw-vitesse';
    vitesse.setAttribute('aria-hidden', 'true');
    const vignette = document.createElement('div');
    vignette.className = 'mw-vignette';
    vignette.setAttribute('aria-hidden', 'true');
    const compteurs = document.createElement('canvas');
    compteurs.className = 'mw-compteurs';
    compteurs.setAttribute('aria-label', 'Compte-tours et compteur de vitesse');
    const cv = racine.querySelector('#mwCv');
    racine.insertBefore(vignette, cv ? cv.nextSibling : racine.firstChild);
    racine.insertBefore(vitesse, vignette);
    racine.appendChild(compteurs);
    for (let i = 0; i < NB_LIGNES; i++) {
      lignes.push({ angle: Math.random() * Math.PI * 2, r: Math.random(), v: 0.6 + Math.random() * 0.8, l: 0.05 + Math.random() * 0.1 });
    }
    return { vitesse, vignette, compteurs, cx: vitesse.getContext('2d'), cc: compteurs.getContext('2d'), w: 0, h: 0, vide: true, tDessin: 0 };
  }

  function dessinerLignes(dt, intensite) {
    const c = couche;
    const cv = c.vitesse;
    const w = Math.max(2, Math.round(cv.clientWidth / 2));
    const h = Math.max(2, Math.round(cv.clientHeight / 2));
    if (c.w !== w || c.h !== h) {
      cv.width = w;
      cv.height = h;
      c.w = w;
      c.h = h;
    }
    const ctx = c.cx;
    if (intensite < 0.01) {
      if (!c.vide) {
        ctx.clearRect(0, 0, w, h);
        c.vide = true;
      }
      return;
    }
    c.vide = false;
    ctx.clearRect(0, 0, w, h);
    const ox = w / 2;
    const oy = h * 0.46;
    const rMax = Math.hypot(w, h) * 0.55;
    ctx.lineCap = 'round';
    for (const l of lignes) {
      l.r += dt * l.v * (0.8 + 2.2 * intensite);
      if (l.r > 1) {
        l.r = 0.25 + Math.random() * 0.1;
        l.angle = Math.random() * Math.PI * 2;
      }
      /* les traits restent sur les bords : rien au centre de la vue */
      const r0 = rMax * l.r;
      const r1 = rMax * Math.min(1.1, l.r + l.l * (0.6 + intensite));
      const ca = Math.cos(l.angle);
      const sa = Math.sin(l.angle) * 0.7;
      ctx.strokeStyle = `rgba(235,242,255,${(0.05 + 0.22 * intensite) * Math.min(1, (l.r - 0.25) * 4)})`;
      ctx.lineWidth = 0.6 + 1.2 * l.r;
      ctx.beginPath();
      ctx.moveTo(ox + ca * r0, oy + sa * r0);
      ctx.lineTo(ox + ca * r1, oy + sa * r1);
      ctx.stroke();
    }
  }

  /* un cadran : arc de graduations de a0 à a1 (rad), valeur 0..1, zone rouge à partir de rouge (0..1) */
  function cadran(ctx, x, y, r, valeur, graduations, rouge, etiquette) {
    const a0 = Math.PI * 0.75;
    const a1 = Math.PI * 2.25;
    ctx.fillStyle = 'rgba(8,14,24,.78)';
    ctx.beginPath();
    ctx.arc(x, y, r + 6, 0, Math.PI * 2);
    ctx.fill();
    if (rouge < 1) {
      ctx.strokeStyle = '#d8402f';
      ctx.lineWidth = 5;
      ctx.beginPath();
      ctx.arc(x, y, r - 3, a0 + (a1 - a0) * rouge, a1);
      ctx.stroke();
    }
    ctx.strokeStyle = '#cfd8e6';
    ctx.fillStyle = '#cfd8e6';
    ctx.font = `600 ${Math.round(r * 0.2)}px "Barlow Condensed", sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const n = graduations.length - 1;
    for (let i = 0; i <= n * 2; i++) {
      const a = a0 + (a1 - a0) * i / (n * 2);
      const grand = i % 2 === 0;
      ctx.lineWidth = grand ? 2 : 1;
      ctx.beginPath();
      ctx.moveTo(x + Math.cos(a) * r, y + Math.sin(a) * r);
      ctx.lineTo(x + Math.cos(a) * (r - (grand ? 9 : 5)), y + Math.sin(a) * (r - (grand ? 9 : 5)));
      ctx.stroke();
      if (grand) {
        ctx.fillText(graduations[i / 2], x + Math.cos(a) * (r - 19), y + Math.sin(a) * (r - 19));
      }
    }
    ctx.font = `500 ${Math.round(r * 0.15)}px "Barlow Condensed", sans-serif`;
    ctx.fillStyle = '#8b98ac';
    ctx.fillText(etiquette, x, y + r * 0.62);
    const a = a0 + (a1 - a0) * clamp(valeur, 0, 1.02);
    ctx.strokeStyle = '#ff6a3d';
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.moveTo(x - Math.cos(a) * 8, y - Math.sin(a) * 8);
    ctx.lineTo(x + Math.cos(a) * (r - 6), y + Math.sin(a) * (r - 6));
    ctx.stroke();
    ctx.fillStyle = '#26303d';
    ctx.beginPath();
    ctx.arc(x, y, 6, 0, Math.PI * 2);
    ctx.fill();
  }

  function dessinerCompteurs(dyn) {
    const c = couche;
    const cv = c.compteurs;
    const echelle = window.devicePixelRatio > 1 ? 2 : 1;
    const w = Math.round(cv.clientWidth * echelle);
    const h = Math.round(cv.clientHeight * echelle);
    if (w < 10 || h < 10) {
      return;
    }
    if (cv.width !== w || cv.height !== h) {
      cv.width = w;
      cv.height = h;
    }
    const ctx = c.cc;
    ctx.setTransform(echelle, 0, 0, echelle, 0, 0);
    const lw = w / echelle;
    const lh = h / echelle;
    ctx.clearRect(0, 0, lw, lh);
    const spec = MW.carSpec();
    const g = spec.gmp;
    const r = Math.min(lh / 2 - 8, lw / 4 - 8);
    const kmh = Math.abs(dyn.u) * 3.6;
    /* compte-tours (ou puissance pour une électrique) */
    if (g.ev) {
      /* part de la puissance maximale utilisée : couple disponible × vitesse de rotation × accélérateur */
      const omega = dyn.rpm * Math.PI / 30;
      const part = clamp(Math.max(0, dyn.gaz) * MWGMP.couple(g, dyn.rpm) * omega / g.pMax, 0, 1);
      cadran(ctx, r + 8, lh / 2, r, part, ['0', '25', '50', '75', '100'], 1, 'puissance %');
    } else {
      const maxi = Math.ceil((g.rouge + 400) / 1000);
      const grad = [];
      for (let i = 0; i <= maxi; i++) {
        grad.push(String(i));
      }
      cadran(ctx, r + 8, lh / 2, r, dyn.rpm / (maxi * 1000), grad, g.rouge / (maxi * 1000), 'tr/min × 1000');
    }
    /* rapport engagé et témoin de passage */
    const rapport = dyn.rapport < 0 ? 'R' : g.ev ? 'D' : dyn.passage > 0 ? '–' : String(dyn.rapport);
    const alerte = !g.ev && dyn.rpm > g.rouge * 0.93;
    ctx.fillStyle = alerte ? '#ff5a3a' : '#f2f5fa';
    ctx.font = `700 ${Math.round(r * 0.42)}px "Barlow Condensed", sans-serif`;
    ctx.fillText(rapport, r + 8, lh / 2 + r * 0.3);
    /* compteur de vitesse */
    /* graduations rondes : de 20 en 20 jusqu'à 200 km/h, de 40 en 40 au-delà */
    const vVoulue = Math.max(160, spec.gmp.vLimite * 3.6 + 10);
    const pas = vVoulue <= 200 ? 20 : vVoulue <= 320 ? 40 : 50;
    const nb = Math.ceil(vVoulue / pas);
    const vMax = nb * pas;
    const grad = [];
    for (let i = 0; i <= nb; i++) {
      grad.push(String(Math.round(i * pas)));
    }
    cadran(ctx, lw - r - 8, lh / 2, r, kmh / vMax, grad, 1, 'km/h');
    ctx.fillStyle = '#f2f5fa';
    ctx.font = `700 ${Math.round(r * 0.34)}px "Barlow Condensed", sans-serif`;
    ctx.fillText(String(Math.round(kmh)), lw - r - 8, lh / 2 + r * 0.3);
  }

  /* ═══════════ Boucle ═══════════ */
  MW.camVoiture = cameraVoiture;
  MW.on('tick', (dt) => {
    if (!MW.isOpen() || !MW.carDyn) {
      return;
    }
    if (!couche) {
      couche = creerCouche();
      if (!couche) {
        return;
      }
    }
    const dyn = MW.carDyn();
    const auVolant = dyn.inCar;
    if (!auVolant) {
      rendreCamera();
      MWCOCK.cacher();
    }
    const v = auVolant ? Math.abs(dyn.u) : 0;
    const intensite = auVolant && !MW.paused ? clamp((v - 25) / 40, 0, 1) : 0;
    etat.lignes += (intensite - etat.lignes) * Math.min(1, dt * 4);
    dessinerLignes(MW.paused ? 0 : dt, etat.lignes);
    couche.vignette.style.opacity = (etat.lignes * 0.8).toFixed(2);
    couche.compteurs.hidden = !auVolant;
    etat.compteurs = auVolant;
    couche.tDessin += dt;
    if (auVolant && couche.tDessin > 1 / 30) {
      couche.tDessin = 0;
      dessinerCompteurs(dyn);
    }
  });

  /* touche C au volant : vue suivante (à pied, C reste le panneau de carrière de js/42) */
  MW.on('key', (k) => {
    if (k === 'c' && MW.player().inCar) {
      api.changerVue();
    }
  });

  return api;
})();
window.__mwvit = MWVIT;
