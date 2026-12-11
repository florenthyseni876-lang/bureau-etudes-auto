'use strict';
/* ─────────── Mode « Mécanicien » — POLICE : VOITURES (carrosserie, gyrophares, sirène, conduite) ───────────
   Une voiture de police : la carrosserie d'un modèle du catalogue (js/53c, peinte en blanc), des bandes bleues, un bandeau
   « POLICE » noir, des roues et une rampe lumineuse. Les voitures sont construites une fois et gardées dans une RÉSERVE quand
   elles quittent le jeu : construire en pleine partie envoie de nouvelles géométries à la carte graphique (saccade).

   Gyrophares, sans aucune lumière ajoutée à la scène (une lumière de plus ferait recompiler tous les matériaux) :
     · les deux blocs de la rampe (rouge et bleu) de TOUTES les voitures forment un seul maillage instancié qui clignote ;
     · un HALO (disque lumineux toujours tourné vers la caméra, mélange additif) au-dessus de chaque bloc allumé : on voit
       les gyrophares de loin, surtout la nuit ;
     · un REFLET COLORÉ SUR LE SOL (tache rouge puis bleue, additive) sous chaque voiture gyrophares allumés.
   Trois appels de dessin pour toutes les voitures ; chaque voiture coûte deux appels (carrosserie, détails).

   Sirène : le deux-tons (435 / 580 Hz) d'un oscillateur, SPATIALISÉ (Web Audio, PannerNode) à la position des deux voitures
   allumées les plus proches, avec un léger effet Doppler (plus aigu quand la voiture approche). L'écouteur suit la caméra.

   Conduite : en poursuite, la voiture suit la physique du joueur (js/40p, modèle bicyclette, adhérence, freinage, inertie) ;
   un pilote calcule volant et pédales vers un point visé, freine avant les virages (vitesse limitée par l'adhérence), freine
   derrière un obstacle (voiture de la rue, piéton, autre voiture de police, joueur), recule s'il est coincé et est repoussé
   par les murs (jamais à travers un bâtiment). En patrouille, la voiture suit sa voie (MWPOLR) à la vitesse de la route.

   ═══ API `MWPOLV` (aussi `window.__mwpolv`) ═══
   MWPOLV.prendre(modele)            voiture {g, spec, ps (gabarit physique)} : réserve ou neuve (le groupe n'est pas ajouté à la scène)
   MWPOLV.rendre(voiture)            remet la voiture dans la réserve
   MWPOLV.MODELES                    modèles des voitures de police (catalogue MWCARS)
   MWPOLV.effets(unites, t, nuit)    met à jour rampes, halos et reflets au sol de toutes les unités ({x, z, ry, spec, lumieres, g.visible})
   MWPOLV.sirene(dt, unites, cam)    sons des sirènes (unités dont lumieres et sirene sont vrais) ; cam = caméra (écouteur)
   MWPOLV.muet()                     coupe les sirènes (menu, fermeture)
   MWPOLV.prechauffer(R)             compile une fois les matériaux de la police (au démarrage, pas en pleine partie)
   MWPOLV.retroviseur(R, actif, v)   vue arrière en haut de l'écran (appelée après le rendu principal) ; v = voiture du joueur {x, z, ry, L}
   MWPOLV.physique(u)                prépare l'état physique de l'unité à partir de sa position et de sa vitesse (u.phys)
   MWPOLV.piloter(u, dt, cx, cz, v, o)  conduit l'unité vers (cx, cz) à la vitesse voulue v (m/s) avec la physique ; o = {arret (s'arrêter
                                     au point), vmax, ignore (objet à ne pas éviter)} ; met à jour u.x, u.z, u.ry, u.v, u.bloque (s)
   MWPOLV.viser(u, d, decalage)      point situé d mètres plus loin sur l'itinéraire u.chemin (u.ic : voie courante), décalé vers la
                                     gauche de `decalage` m ; avance u.ic ; renvoie {x, z, virage (vitesse max du virage), fin (reste, m)}
   MWPOLV.rouler(u, dt, vitesse)     patrouille : suit u.voie / u.s et enchaîne les voies (u.choisir(voie) choisit la suivante)
   MWPOLV.obstacleDevant(u, portee, largeur)  {d, v} : obstacle le plus proche dans le couloir devant l'unité (voitures, piétons, joueur)
   MWPOLV.vue(ax, az, bx, bz)        vrai si aucun bâtiment (collider fixe) ne coupe le segment */
const MWPOLV = (() => {
  const T = THREE;
  const api = {};
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const hyp = Math.hypot;
  const MAX = 14;                         /* voitures de police affichées en même temps, au plus */
  api.MODELES = ['focus4', 'octavia4', 'p308', 'golf7'];
  const COULEUR = { bleu: 0x1d4fa8, noir: 0x1a1c20, pneu: 0x131315 };

  /* ═══════════ Carrosserie ═══════════ */
  function ajouterBoite(lot, couleur, x0, x1, y0, y1, z0, z1) {
    const c = new T.Color(couleur).convertSRGBToLinear();
    const p = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]];
    const faces = [[0, 3, 2, 1, 0, 0, -1], [4, 5, 6, 7, 0, 0, 1], [0, 4, 7, 3, -1, 0, 0], [1, 2, 6, 5, 1, 0, 0], [3, 7, 6, 2, 0, 1, 0],
      [0, 1, 5, 4, 0, -1, 0]];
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

  const MAT_DETAILS = new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide });

  /* carrosserie blanche du modèle + un seul maillage de détails (bandes, bandeau, roues, socle de la rampe) */
  function construire(modele) {
    const spec = MWVC.spec(modele);
    const g = new T.Group();
    g.name = 'voiture-police';
    g.add(new T.Mesh(MWVC.merged(spec), MWVC.material()));
    const lot = { pos: [], nor: [], col: [], idx: [] };
    const hw = spec.W / 2;
    const yb = 0.52;
    for (const s of [-1, 1]) {
      ajouterBoite(lot, COULEUR.bleu, s * (hw + 0.005) - 0.01, s * (hw + 0.005) + 0.01, yb, yb + 0.22, -spec.L * 0.36, spec.L * 0.36);
      ajouterBoite(lot, COULEUR.bleu, s * (hw + 0.005) - 0.01, s * (hw + 0.005) + 0.01, yb + 0.26, yb + 0.3, -spec.L * 0.3, spec.L * 0.3);
    }
    ajouterBoite(lot, COULEUR.noir, -0.5, 0.5, spec.H, spec.H + 0.04, -0.16, 0.16);
    for (const [x, y, z] of MWVC.wheelPositions(spec)) {
      ajouterBoite(lot, COULEUR.pneu, x - 0.12, x + 0.12, y - spec.wheelR, y + spec.wheelR, z - spec.wheelR, z + spec.wheelR);
    }
    g.add(new T.Mesh(geometrieDe(lot), MAT_DETAILS));
    /* userData : la voiture est reconnue comme un véhicule (tests de chaussée libre, js/40) */
    g.userData = { L: spec.L, W: spec.W, mdl: modele, voiture: true, police: true };
    const ps = MWPHYS.spec({ L: spec.L, W: spec.W, H: spec.H, WB: spec.WB, mdl: modele }, { vm: 46, acc: 1.25, brk: 1.1, turn: 1.15, eng: 1.5 });
    return { g, spec, ps, modele };
  }

  const reserve = {};
  api.prendre = function (modele) {
    const v = (reserve[modele] && reserve[modele].pop()) || construire(modele);
    v.g.visible = true;
    return v;
  };
  api.rendre = function (v) {
    (reserve[v.modele] = reserve[v.modele] || []).push(v);
  };

  /* ═══════════ Gyrophares : rampes, halos, reflets au sol (trois maillages instanciés) ═══════════ */
  function textureHalo() {
    const c = document.createElement('canvas');
    c.width = c.height = 64;
    const x = c.getContext('2d');
    const d = x.createRadialGradient(32, 32, 0, 32, 32, 32);
    d.addColorStop(0, 'rgba(255,255,255,1)');
    d.addColorStop(0.25, 'rgba(255,255,255,.55)');
    d.addColorStop(0.6, 'rgba(255,255,255,.12)');
    d.addColorStop(1, 'rgba(255,255,255,0)');
    x.fillStyle = d;
    x.fillRect(0, 0, 64, 64);
    return new T.CanvasTexture(c);
  }

  let fx = null;
  function preparerEffets() {
    if (fx || !MW.scene) return fx;
    const tex = textureHalo();
    const additif = (o) => new T.MeshBasicMaterial(Object.assign({
      map: tex, transparent: true, depthWrite: false, blending: T.AdditiveBlending, toneMapped: false,
    }, o));
    const rampes = new T.InstancedMesh(new T.BoxGeometry(0.46, 0.15, 0.27), new T.MeshBasicMaterial({ toneMapped: false }), MAX * 2);
    const halos = new T.InstancedMesh(new T.PlaneGeometry(1, 1), additif({ side: T.DoubleSide }), MAX * 2);
    const sol = new T.InstancedMesh(new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2), additif({
      polygonOffset: true, polygonOffsetFactor: -4, polygonOffsetUnits: -4,
    }), MAX);
    for (const m of [rampes, halos, sol]) {
      m.frustumCulled = false;
      m.instanceMatrix.setUsage(T.DynamicDrawUsage);
      /* la couleur d'instance est créée à la taille de `count` : avant de le remettre à zéro */
      m.setColorAt(0, new T.Color(0));
      m.instanceColor.setUsage(T.DynamicDrawUsage);
      m.count = 0;
      MW.scene.add(m);
    }
    rampes.name = 'police-rampes';
    halos.name = 'police-halos';
    sol.name = 'police-reflets';
    halos.renderOrder = 6;
    sol.renderOrder = 4;
    fx = {
      rampes, halos, sol, m: new T.Matrix4(), q: new T.Quaternion(), p: new T.Vector3(), e: new T.Vector3(), c: new T.Color(), un: new T.Vector3(1, 1, 1),
    };
    return fx;
  }

  const ROUGE = [1, 0.06, 0.04];
  const BLEU = [0.08, 0.22, 1];
  api.effets = function (unites, t, nuit) {
    const f = preparerEffets();
    if (!f) return;
    let nr = 0;
    let nh = 0;
    let ns = 0;
    const cam = MW.cam;
    for (const u of unites) {
      if (!u.g || !u.g.visible || nr >= MAX * 2) continue;
      const s = Math.sin(u.ry);
      const c = Math.cos(u.ry);
      const y = u.spec.H + 0.11;
      /* rythme propre à chaque voiture : trois éclats rouges, trois éclats bleus */
      const phase = (t * 2.2 + (u.id || 0) * 0.37) % 1;
      const cote = phase < 0.5 ? 0 : 1;
      const eclat = Math.floor(phase * 12) % 2 === 0;
      for (let k = 0; k < 2; k++) {
        const lx = (k === 0 ? -0.25 : 0.25);
        f.p.set(u.x + c * lx, y, u.z - s * lx);
        f.q.setFromAxisAngle(f.e.set(0, 1, 0), u.ry);
        f.m.compose(f.p, f.q, f.un);
        f.rampes.setMatrixAt(nr, f.m);
        const allume = u.lumieres && cote === k && eclat;
        const base = k === 0 ? ROUGE : BLEU;
        const i = allume ? 2 : 0.16;
        f.c.setRGB(base[0] * i, base[1] * i, base[2] * i);
        f.rampes.setColorAt(nr, f.c);
        nr++;
        if (allume) {
          const taille = nuit ? 4.6 : 3.2;
          f.p.y += 0.05;
          f.m.compose(f.p, cam.quaternion, f.e.set(taille, taille, taille));
          f.halos.setMatrixAt(nh, f.m);
          const ih = nuit ? 1 : 0.75;
          f.c.setRGB(base[0] * ih, base[1] * ih, base[2] * ih);
          f.halos.setColorAt(nh, f.c);
          nh++;
        }
      }
      if (u.lumieres && ns < MAX) {
        const base = cote === 0 ? ROUGE : BLEU;
        const is = (nuit ? 0.8 : 0.42) * (eclat ? 1 : 0.45);
        f.p.set(u.x, 0.1, u.z);
        f.m.compose(f.p, f.q.setFromAxisAngle(f.e.set(0, 1, 0), u.ry), f.e.set(u.spec.W + 6.5, 1, u.spec.L + 6.5));
        f.sol.setMatrixAt(ns, f.m);
        f.c.setRGB(base[0] * is, base[1] * is, base[2] * is);
        f.sol.setColorAt(ns, f.c);
        ns++;
      }
    }
    for (const [m, n] of [[f.rampes, nr], [f.halos, nh], [f.sol, ns]]) {
      m.count = n;
      m.visible = n > 0;
      m.instanceMatrix.needsUpdate = true;
      if (m.instanceColor) m.instanceColor.needsUpdate = true;
    }
  };

  /* Préchauffage : les matériaux de la police (gyrophares, rétroviseur, carrosserie) sont compilés une fois, au démarrage, et non
     au premier gyrophare allumé en pleine partie (une compilation de programme fait sauter une image). */
  let prechauffe = false;
  api.prechauffer = function (R) {
    if (prechauffe || !R || !MW.scene) return;
    const f = preparerEffets();
    const r = preparerRetro();
    if (!f) return;
    prechauffe = true;
    const loin = new T.Matrix4().makeTranslation(0, -500, 0);
    for (const m of [f.rampes, f.halos, f.sol]) {
      m.setMatrixAt(0, loin);
      m.instanceMatrix.needsUpdate = true;
      m.count = 1;
      m.visible = true;
    }
    const v = api.prendre(api.MODELES[0]);
    v.g.position.set(0, -500, 0);
    MW.scene.add(v.g);
    try {
      R.compile(MW.scene, MW.cam);
      if (r) R.compile(r.scene, r.ortho);
    } catch (e) {
      /* rien de grave : la compilation se fera au premier affichage */
    }
    MW.scene.remove(v.g);
    api.rendre(v);
    for (const m of [f.rampes, f.halos, f.sol]) {
      m.count = 0;
      m.visible = false;
    }
  };

  /* ═══════════ Sirène spatialisée ═══════════ */
  let audio = null;
  function preparerAudio() {
    try {
      const Contexte = window.AudioContext || window.webkitAudioContext;
      if (!Contexte) return null;
      const ctx = new Contexte();
      const maitre = ctx.createGain();
      maitre.gain.value = 0;
      maitre.connect(ctx.destination);
      const voix = [0, 1].map((i) => {
        const osc = ctx.createOscillator();
        osc.type = 'sawtooth';
        const filtre = ctx.createBiquadFilter();
        filtre.type = 'lowpass';
        filtre.frequency.value = 2300;
        const lfo = ctx.createOscillator();
        lfo.type = 'square';
        lfo.frequency.value = 0.92 + i * 0.07;
        const profondeur = ctx.createGain();
        profondeur.gain.value = 72;
        lfo.connect(profondeur);
        profondeur.connect(osc.frequency);
        osc.frequency.value = 507;
        const gain = ctx.createGain();
        gain.gain.value = 0;
        const panner = ctx.createPanner();
        panner.panningModel = 'equalpower';
        panner.distanceModel = 'inverse';
        panner.refDistance = 14;
        panner.maxDistance = 600;
        panner.rolloffFactor = 1.1;
        osc.connect(filtre);
        filtre.connect(gain);
        gain.connect(panner);
        panner.connect(maitre);
        osc.start();
        lfo.start();
        return { osc, gain, panner, niveau: 0, base: 507 + i * 9, unite: null };
      });
      return { ctx, maitre, voix };
    } catch (e) {
      return null;
    }
  }

  function poser(param, valeur, ctx) {
    if (param && param.setTargetAtTime) param.setTargetAtTime(valeur, ctx.currentTime, 0.04);
  }

  let volume = 0;
  api.volume = () => volume;
  api.sirene = function (dt, unites, cam) {
    const actives = unites.filter((u) => u.lumieres && u.sirene !== false).sort((a, b) => a.dJoueur - b.dJoueur).slice(0, 2);
    const muet = MW.paused || (typeof SFX !== 'undefined' && SFX && SFX.on === false);
    const voulu = actives.length && !muet ? 1 : 0;
    volume += (voulu - volume) * (1 - Math.exp(-5 * dt));
    if (volume < 0.01 && !audio) return;
    if (!audio) audio = preparerAudio();
    if (!audio) return;
    const ctx = audio.ctx;
    if (ctx.state === 'suspended') ctx.resume().catch(() => {});
    audio.maitre.gain.value = volume * 0.11;
    /* écouteur = caméra */
    const L = ctx.listener;
    const avant = new T.Vector3(0, 0, -1).applyQuaternion(cam.quaternion);
    if (L.positionX) {
      L.positionX.value = cam.position.x; L.positionY.value = cam.position.y; L.positionZ.value = cam.position.z;
      L.forwardX.value = avant.x; L.forwardY.value = avant.y; L.forwardZ.value = avant.z;
      L.upX.value = 0; L.upY.value = 1; L.upZ.value = 0;
    } else if (L.setPosition) {
      L.setPosition(cam.position.x, cam.position.y, cam.position.z);
      L.setOrientation(avant.x, avant.y, avant.z, 0, 1, 0);
    }
    audio.voix.forEach((v, i) => {
      const u = actives[i];
      const cible = u ? 1 : 0;
      v.niveau += (cible - v.niveau) * (1 - Math.exp(-6 * dt));
      v.gain.gain.value = v.niveau;
      if (!u) return;
      const p = v.panner;
      if (p.positionX) {
        p.positionX.value = u.x; p.positionY.value = 1.6; p.positionZ.value = u.z;
      } else if (p.setPosition) p.setPosition(u.x, 1.6, u.z);
      /* Doppler : vitesse de rapprochement de la voiture vers la caméra */
      const dx = cam.position.x - u.x;
      const dz = cam.position.z - u.z;
      const d = hyp(dx, dz) || 1;
      const vr = (Math.sin(u.ry) * dx + Math.cos(u.ry) * dz) / d * (u.v || 0);
      const f = v.base * clamp(343 / (343 - clamp(vr, -60, 60)), 0.85, 1.2);
      poser(v.osc.frequency, f, ctx);
    });
  };
  api.muet = function () {
    volume = 0;
    if (audio) audio.maitre.gain.value = 0;
  };

  /* ═══════════ Rétroviseur ═══════════
     Quand une voiture de police gyrophares allumés suit le joueur, une petite vue arrière s'affiche en haut de l'écran : la caméra
     de conduite regarde devant, et sans elle on ne verrait jamais la poursuite. La vue arrière est rendue dans une texture huit fois
     par seconde seulement (le décor fusionné n'est pas élagué par champ : le redessiner à chaque image doublerait les appels de
     dessin) ; à chaque image, un simple rectangle texturé la recopie en haut de l'écran (un appel). Compteurs de dessin cumulés. */
  let retro = null;
  function preparerRetro() {
    if (retro) return retro;
    const racine = document.getElementById('mwRoot');
    if (!racine) return null;
    const cadre = document.createElement('div');
    cadre.className = 'mw-pol-retro';
    Object.assign(cadre.style, {
      position: 'absolute', left: '50%', top: '8px', transform: 'translateX(-50%)', border: '3px solid #20242a', borderRadius: '10px',
      boxShadow: '0 2px 10px rgba(0,0,0,.5)', pointerEvents: 'none', zIndex: 38, display: 'none', boxSizing: 'content-box',
    });
    racine.appendChild(cadre);
    const cible = new T.WebGLRenderTarget(384, 128);
    const quad = new T.Mesh(new T.PlaneGeometry(2, 2), new T.MeshBasicMaterial({ map: cible.texture, depthTest: false, depthWrite: false }));
    /* depuis r153, three.js n'applique plus le tone mapping dans une cible de rendu : il est appliqué ici, en recopiant l'image à l'écran */
    quad.frustumCulled = false;
    const scene = new T.Scene();
    scene.add(quad);
    retro = {
      cadre, cible, scene, ortho: new T.OrthographicCamera(-1, 1, 1, -1, 0, 1), cam: new T.PerspectiveCamera(48, 3, 0.6, 150),
      taille: new T.Vector2(), visible: false, prochain: 0,
    };
    return retro;
  }

  /* dessine la vue arrière si `actif` ; voiture = {x, z, ry, L} du joueur */
  api.retroviseur = function (R, actif, voiture) {
    const r = preparerRetro();
    if (!r) return;
    if (!actif || !voiture) {
      if (r.visible) r.cadre.style.display = 'none';
      r.visible = false;
      return;
    }
    R.getSize(r.taille);
    const w = Math.round(Math.min(420, r.taille.x * 0.3));
    const h = Math.round(w / 3);
    const x = Math.round((r.taille.x - w) / 2);
    const y = r.taille.y - h - 11;
    const autoClear = R.autoClear;
    const autoReset = R.info.autoReset;
    R.info.autoReset = false;
    const maintenant = performance.now();
    if (!r.visible || maintenant >= r.prochain) {
      r.prochain = maintenant + 125;
      if (r.cible.width !== w * 2) {
        r.cible.setSize(w * 2, h * 2);
        r.cible.texture.colorSpace = R.outputColorSpace;
      }
      const fx = Math.sin(voiture.ry);
      const fz = Math.cos(voiture.ry);
      const arriere = (voiture.L || 4.2) / 2 + 0.3;
      r.cam.position.set(voiture.x - fx * arriere, 1.35, voiture.z - fz * arriere);
      r.cam.lookAt(voiture.x - fx * 40, 0.9, voiture.z - fz * 40);
      r.cam.aspect = w / h;
      r.cam.updateProjectionMatrix();
      const fog = MW.scene.fog;
      const loin = fog ? fog.far : 0;
      if (fog) fog.far = Math.min(fog.far, 150);
      R.setRenderTarget(r.cible);
      R.autoClear = true;
      R.render(MW.scene, r.cam);
      R.setRenderTarget(null);
      if (fog) fog.far = loin;
    }
    if (!r.visible || r.w !== w) {
      Object.assign(r.cadre.style, { width: w + 'px', height: h + 'px', display: 'block' });
      r.w = w;
    }
    r.visible = true;
    R.autoClear = false;
    R.setViewport(x, y, w, h);
    R.render(r.scene, r.ortho);
    R.setViewport(0, 0, r.taille.x, r.taille.y);
    R.autoClear = autoClear;
    R.info.autoReset = autoReset;
  };

  /* ═══════════ Murs : index spatial des colliders fixes ═══════════ */
  const CASE = 16;
  let murs = null;
  let mursN = -1;
  function indexMurs() {
    const W = MW.walls || [];
    if (murs && W.length === mursN) return murs;
    mursN = W.length;
    murs = new Map();
    for (const w of W) {
      if (w._v || !isFinite(w[0])) continue;
      if (w[2] - w[0] > 400 || w[3] - w[1] > 400) continue;
      for (let i = Math.floor(w[0] / CASE); i <= Math.floor(w[2] / CASE); i++) {
        for (let k = Math.floor(w[1] / CASE); k <= Math.floor(w[3] / CASE); k++) {
          const cle = i * 100003 + k;
          let c = murs.get(cle);
          if (!c) murs.set(cle, (c = []));
          c.push(w);
        }
      }
    }
    return murs;
  }

  function mursPres(x, z) {
    return indexMurs().get(Math.floor(x / CASE) * 100003 + Math.floor(z / CASE)) || [];
  }

  /* segment [a, b] contre les rectangles fixes (méthode des dalles) */
  api.vue = function (ax, az, bx, bz) {
    const idx = indexMurs();
    const dx = bx - ax;
    const dz = bz - az;
    const n = Math.max(1, Math.ceil(hyp(dx, dz) / (CASE * 0.5)));
    const vus = new Set();
    for (let i = 0; i <= n; i++) {
      const x = ax + dx * i / n;
      const z = az + dz * i / n;
      const c = idx.get(Math.floor(x / CASE) * 100003 + Math.floor(z / CASE));
      if (!c) continue;
      for (const w of c) {
        if (vus.has(w)) continue;
        vus.add(w);
        if (w[3] - w[1] < 0.6 && w[2] - w[0] < 0.6) continue;   /* poteaux, bornes : n'arrêtent pas le regard */
        if (w.seg) continue;                                     /* glissières et murets : trop bas pour cacher une voiture */
        let t0 = 0;
        let t1 = 1;
        let coupe = true;
        for (const [o, d, lo, hi] of [[ax, dx, w[0], w[2]], [az, dz, w[1], w[3]]]) {
          if (Math.abs(d) < 1e-9) {
            if (o < lo || o > hi) coupe = false;
          } else {
            let ta = (lo - o) / d;
            let tb = (hi - o) / d;
            if (ta > tb) [ta, tb] = [tb, ta];
            t0 = Math.max(t0, ta);
            t1 = Math.min(t1, tb);
            if (t0 > t1) coupe = false;
          }
          if (!coupe) break;
        }
        if (coupe && t1 > 0.02 && t0 < 0.98) return false;
      }
    }
    return true;
  };

  /* pousse un cercle hors des murs, du joueur, des autres voitures (pour MWPHYS.collisions) */
  function pousseur(u) {
    return (x, z, r) => {
      let hit = false;
      for (const w of mursPres(x, z)) {
        if (x < w[0] - r || x > w[2] + r || z < w[1] - r || z > w[3] + r) continue;
        /* glissières et murets en courbe : collider en segment (w.seg), le rectangle n'en est que la boîte englobante */
        if (w.seg && typeof MW.segPush === 'function') {
          const q = MW.segPush(w, x, z, r);
          if (q) {
            x = q[0];
            z = q[1];
            hit = true;
          }
          continue;
        }
        const cx = clamp(x, w[0], w[2]);
        const cz = clamp(z, w[1], w[3]);
        const dx = x - cx;
        const dz = z - cz;
        const d2 = dx * dx + dz * dz;
        if (d2 >= r * r) continue;
        hit = true;
        if (d2 > 1e-8) {
          const d = Math.sqrt(d2);
          x += dx / d * (r - d);
          z += dz / d * (r - d);
        } else {
          const m = Math.min(x - w[0], w[2] - x, z - w[1], w[3] - z);
          if (m === x - w[0]) x = w[0] - r;
          else if (m === w[2] - x) x = w[2] + r;
          else if (m === z - w[1]) z = w[1] - r;
          else z = w[3] + r;
        }
      }
      /* voiture du joueur */
      const pl = MW.player();
      if (pl.inCar && typeof MWPHYS !== 'undefined') {
        const pc = MW.playerCar();
        if (Math.abs(pc.x - x) < 5 && Math.abs(pc.z - z) < 5) {
          const rect = MWPHYS.rectangle({ x: pc.x, z: pc.z, ry: pc.ry }, { L: pc.L || 4.2, W: pc.W || 1.8 }, 0);
          const q = MWPHYS.repousserPoint(rect, x, z, r);
          if (q.hit) {
            hit = true;
            x = q.x;
            z = q.z;
          }
        }
      }
      /* autres voitures (rue et police) : cercles */
      for (const o of voisins) {
        if (o.ref === u) continue;
        const dx = x - o.x;
        const dz = z - o.z;
        const rr = r + o.r;
        const d2 = dx * dx + dz * dz;
        if (d2 >= rr * rr || d2 < 1e-8) continue;
        const d = Math.sqrt(d2);
        x += dx / d * (rr - d);
        z += dz / d * (rr - d);
        hit = true;
      }
      return { x, z, hit };
    };
  }

  /* ═══════════ Obstacles mobiles (rafraîchis à chaque image par MWPOLV.obstacles) ═══════════ */
  let voisins = [];       /* {x, z, r, vx, vz, ref, genre} */
  api.obstacles = function (unites) {
    voisins = [];
    const vie = window.__mwvie;
    if (vie && vie.cars) {
      for (const c of vie.cars) {
        if (!c.on) continue;
        const s = Math.sin(c.ry);
        const k = Math.cos(c.ry);
        const e = Math.max(0, c.L / 2 - c.W / 2);
        for (const o of [-e, 0, e]) voisins.push({ x: c.x + s * o, z: c.z + k * o, r: c.W / 2, vx: s * c.v, vz: k * c.v, ref: c, genre: 'voiture' });
      }
      for (const p of vie.peds || []) {
        if (p.on) voisins.push({ x: p.x, z: p.z, r: 0.35, vx: 0, vz: 0, ref: p, genre: 'pieton' });
      }
    }
    for (const u of unites) {
      if (!u.spec) continue;
      const s = Math.sin(u.ry);
      const k = Math.cos(u.ry);
      const e = Math.max(0, u.spec.L / 2 - u.spec.W / 2);
      for (const o of [-e, 0, e]) voisins.push({ x: u.x + s * o, z: u.z + k * o, r: u.spec.W / 2, vx: s * u.v, vz: k * u.v, ref: u, genre: 'police' });
    }
  };

  /* obstacle le plus proche dans le couloir devant l'unité (largeur = demi-largeur du couloir) */
  api.obstacleDevant = function (u, portee, largeur, ignore) {
    const hx = Math.sin(u.ry);
    const hz = Math.cos(u.ry);
    let best = null;
    const tester = (x, z, r, vx, vz, genre) => {
      const rx = x - u.x;
      const rz = z - u.z;
      const f = rx * hx + rz * hz;
      if (f < 0 || f > portee + r) return;
      const lat = rx * hz - rz * hx;
      if (Math.abs(lat) > largeur + r) return;
      const d = f - u.spec.L / 2 - r;
      if (!best || d < best.d) best = { d, v: Math.max(0, vx * hx + vz * hz), genre };
    };
    for (const o of voisins) {
      if (o.ref === u || o.ref === ignore) continue;
      tester(o.x, o.z, o.r, o.vx, o.vz, o.genre);
    }
    const pl = MW.player();
    if (ignore !== 'joueur') {
      if (pl.inCar) {
        const pc = MW.playerCar();
        tester(pc.x, pc.z, (pc.W || 1.8) / 2 + 0.6, Math.sin(pc.ry) * pc.speed, Math.cos(pc.ry) * pc.speed, 'joueur');
      } else tester(pl.x, pl.z, 0.4, 0, 0, 'pieton');
    }
    return best;
  };

  /* ═══════════ Conduite physique ═══════════ */
  api.physique = function (u) {
    if (!u.phys) u.phys = MWPHYS.state(u.x, u.z, u.ry);
    const p = u.phys;
    p.x = u.x; p.z = u.z; p.ry = u.ry; p.u = u.v || 0; p.w = 0; p.r = 0; p.steer = 0; p.volant = 0;
    u.bloque = 0;
    u.recul = 0;
    return p;
  };

  const angleEcart = (a, b) => {
    let d = (a - b) % (Math.PI * 2);
    if (d > Math.PI) d -= Math.PI * 2;
    if (d < -Math.PI) d += Math.PI * 2;
    return d;
  };
  api.angleEcart = angleEcart;

  api.piloter = function (u, dt, cx, cz, vVoulue, o) {
    const opt = o || {};
    const s = u.phys || api.physique(u);
    const ps = u.ps;
    const v = s.u;
    const dx = cx - s.x;
    const dz = cz - s.z;
    const dist = hyp(dx, dz);
    const cap = Math.atan2(dx, dz);
    let ecart = angleEcart(cap, s.ry);
    let vise = Math.min(vVoulue, opt.vmax || 60);
    /* s'arrêter au point : vitesse qui permet de freiner à temps */
    if (opt.arret) vise = Math.min(vise, Math.sqrt(2 * 5.5 * Math.max(0, dist - 0.5)));
    /* virage : la courbure demandée (poursuite pure) limite la vitesse à ce que permet l'adhérence (≈ 7,5 m/s²) */
    const courbure = Math.abs(2 * Math.sin(ecart) / Math.max(4, dist));
    if (courbure > 1e-4) vise = Math.min(vise, Math.max(4, Math.sqrt(7.5 / courbure)));
    /* obstacle devant : on freine pour garder ses distances */
    const ob = api.obstacleDevant(u, 8 + Math.abs(v) * 1.9, u.spec.W / 2 + 0.25, opt.ignore);
    if (ob) {
      const marge = ob.genre === 'pieton' ? 3 : opt.contact && ob.genre === 'joueur' ? 0.6 : 2;
      const vs = Math.sqrt(ob.v * ob.v + 2 * 7 * Math.max(0, ob.d - marge));
      if (vs < vise) vise = vs;
    }
    u.obstacle = ob;
    /* coincé : on recule en braquant à l'opposé */
    if (u.recul > 0) {
      u.recul -= dt;
      MWPHYS.step(s, ps, { gaz: -0.8, volant: ecart > 0 ? 0.9 : -0.9, frein: false }, dt);
    } else {
      /* poursuite pure : courbure vers le point visé */
      const avance = Math.max(4, dist);
      const k = 2 * Math.sin(ecart) / avance;
      const delta = Math.atan(k * ps.WB);
      const deltaMax = ps.deltaMax * ps.mu / (1 + Math.pow(Math.abs(v) / 7, 2));
      let volant = clamp(-delta / Math.max(0.05, deltaMax), -1, 1);
      if (Math.abs(ecart) > 1.6 && Math.abs(v) < 4) volant = ecart > 0 ? -1 : 1;
      let gaz;
      if (v < vise - 0.3) gaz = clamp((vise - v) * 0.35 + 0.25, 0.15, 1);
      else if (v > vise + 0.4) gaz = -clamp((v - vise) * 0.22, 0.12, 1);
      else gaz = 0.04;
      if (vise < 0.2 && Math.abs(v) < 0.3) gaz = 0;
      MWPHYS.step(s, ps, { gaz, volant, frein: false }, dt);
      /* bloqué : on veut avancer mais on n'avance pas */
      if (vise > 2 && Math.abs(s.u) < 0.6 && !(ob && ob.d < 3)) {
        u.bloque += dt;
        if (u.bloque > 1.4) {
          /* chaque nouvel essai recule un peu plus longtemps */
          u.essais = (u.essais || 0) + 1;
          u.recul = Math.min(3, 1.1 + 0.6 * u.essais);
          u.bloque = 0;
        }
      } else {
        u.bloque = Math.max(0, u.bloque - dt);
        if (Math.abs(s.u) > 4) u.essais = 0;
      }
    }
    const choc = MWPHYS.collisions(s, ps, pousseur(u));
    u.impact = choc && choc.hit ? choc.vitesse : 0;   /* contre un mur (u.choc appartient à js/40p : chocs entre véhicules) */
    if (!isFinite(s.x) || !isFinite(s.z)) api.physique(u);
    u.x = s.x;
    u.z = s.z;
    u.ry = s.ry;
    u.v = s.u;
    ecart = 0;
    return dist;
  };

  /* point d'appui sur l'itinéraire u.chemin, d mètres devant la position actuelle */
  api.viser = function (u, d, decalage) {
    const ch = u.chemin;
    if (!ch || !ch.length) return null;
    let i = clamp(u.ic || 0, 0, ch.length - 1);
    let q = MWPOLR.projeter(ch[i], u.x, u.z);
    /* on passe à la voie suivante quand on est au bout de la courante (ou plus près de la suivante) */
    while (i < ch.length - 1) {
      const q2 = MWPOLR.projeter(ch[i + 1], u.x, u.z);
      if (q.s > ch[i].len - 1.5 || q2.d < q.d - 0.5) {
        i++;
        q = q2;
      } else break;
    }
    u.ic = i;
    let reste = d;
    let k = i;
    let s = q.s;
    while (k < ch.length - 1 && s + reste > ch[k].len) {
      reste -= ch[k].len - s;
      s = 0;
      k++;
    }
    const sp = Math.min(ch[k].len, s + reste);
    const p = MWPOLR.at(ch[k], sp);
    /* reste du chemin jusqu'au bout */
    let fin = ch[i].len - q.s;
    for (let j = i + 1; j < ch.length; j++) fin += ch[j].len;
    /* virage à venir : écart de cap entre ici et 20 m plus loin → vitesse permise par l'adhérence */
    const t0 = MWPOLR.at(ch[i], q.s);
    let r2 = 20;
    let k2 = i;
    let s2 = q.s;
    while (k2 < ch.length - 1 && s2 + r2 > ch[k2].len) {
      r2 -= ch[k2].len - s2;
      s2 = 0;
      k2++;
    }
    const t1 = MWPOLR.at(ch[k2], Math.min(ch[k2].len, s2 + r2));
    const dCap = Math.abs(angleEcart(Math.atan2(t1.tx, t1.tz), Math.atan2(t0.tx, t0.tz)));
    const rayon = dCap > 0.02 ? 20 / dCap : 1e4;
    const virage = Math.sqrt(7.2 * rayon);
    const dec = decalage || 0;
    return { x: p.x + p.tz * dec, z: p.z - p.tx * dec, virage, fin, ecartVoie: q.d };
  };

  /* patrouille : avance le long de la voie, à la vitesse de la route, et freine derrière un obstacle */
  api.rouler = function (u, dt, vitesse) {
    let vise = vitesse;
    const ob = api.obstacleDevant(u, 10 + u.v * 2, u.spec.W / 2 + 0.2);
    if (ob) vise = Math.min(vise, Math.sqrt(ob.v * ob.v + 2 * 4.5 * Math.max(0, ob.d - 2.5)));
    const suivante = u.suivante || (u.suivante = u.choisir ? u.choisir(u.voie) : u.voie.next[0]);
    if (suivante && suivante.limit < u.voie.limit) {
      const vn = MWPOLR.vitesse(suivante) * 0.8;
      vise = Math.min(vise, Math.sqrt(vn * vn + 2 * 3 * Math.max(0, u.voie.len - u.s - 3)));
    }
    if (u.v < vise) u.v = Math.min(vise, u.v + 3 * dt);
    else u.v = Math.max(vise, u.v - 8 * dt);
    if (u.v < 0.05) u.v = 0;
    u.s += u.v * dt;
    let garde = 0;
    while (u.s > u.voie.len && garde++ < 8) {
      const w = u.suivante;
      if (!w) {
        u.s = u.voie.len;
        u.v = 0;
        u.auBout = true;
        break;
      }
      u.s -= u.voie.len;
      u.voie = w;
      u.suivante = u.choisir ? u.choisir(w) : w.next[0];
    }
    const p = MWPOLR.at(u.voie, u.s);
    u.x = p.x;
    u.z = p.z;
    /* cap lissé (pas de saut aux raccords) */
    const cap = Math.atan2(p.tx, p.tz);
    u.ry += angleEcart(cap, u.ry) * Math.min(1, dt * 10);
  };

  return api;
})();
window.__mwpolv = MWPOLV;
