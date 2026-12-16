'use strict';
/* ───────────── Mode « Mécanicien » — SON DE LA VOITURE DU JOUEUR (moteur, boîte, vent, roulement), synthétisé en Web Audio ─────────────
   Aucun fichier son : tout est fabriqué en direct à partir du régime et du rapport de js/40m (MW.carDyn) :
     · moteur thermique : fréquence d'allumage = régime / 60 × cylindres / 2 (un 4 cylindres à 3 000 tr/min chante à 100 Hz) ;
       trois oscillateurs (fondamentale, sous-harmonique « grondement », harmonique 2) saturés puis filtrés : le filtre s'ouvre avec
       le régime et la charge (pied au plancher, le son devient plus rauque) ; un bruit filtré donne le grain de la combustion ;
       diesel : plus de claquement, filtre plus fermé ; échappement sport (js/58, fx.snd) : plus grave, plus fort ;
     · passages de rapport : la charge tombe pendant le passage, le régime chute puis reprend (la boîte de js/40m le fait déjà) ;
       double embrayage : petit claquement d'échappement ; limiteur de régime : coupure hachée ;
     · électrique : sifflement aigu du moteur, proportionnel à la vitesse, et léger bourdonnement d'onduleur ;
     · vent (bruit filtré qui monte avec le carré de la vitesse) et roulement des pneus (grave, proportionnel à la vitesse).
     · panne en mode dégradé (js/63b) : ratés du moteur, sifflement de vapeur (surchauffe), battement d'un pneu crevé.
   Le son ne démarre qu'au volant (le navigateur exige une touche pressée avant tout son), se coupe en pause et à pied.
   Remplace le petit son de moteur de js/58 (qui garde son API MWTUNE.sound() pour les tests).

   ═══ API `MWSON` (aussi `window.__mwson`) ═══
   MWSON.etat()            {actif, frequence (Hz du moteur), filtre (Hz), charge (0..1), vent (gain), roulement (gain), limiteur (vrai/faux),
                           panne (cause du mode dégradé entendue : 'huile' | 'surchauffe' | 'crevaison' | 'batterie' | '')}
   MWSON.volume(v)         volume général (0..1, 0,55 par défaut), mémorisé dans localStorage (« bea.meca.volume ») ; sans argument, le renvoie */
const MWSON = (() => {
  const api = {};
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const CLE_VOLUME = 'bea.meca.volume';
  let volume = 0.55;
  try {
    const memo = parseFloat(localStorage.getItem(CLE_VOLUME));
    if (memo >= 0 && memo <= 1) {
      volume = memo;
    }
  } catch (e) { /* stockage indisponible */ }

  let A = null;          /* graphe audio, créé au premier passage au volant */
  let essaye = false;
  const etat = { actif: false, frequence: 0, filtre: 0, charge: 0, vent: 0, roulement: 0, limiteur: false, panne: '' };
  let charge = 0;
  let passagePrecedent = 0;
  let hache = 0;
  let claque = 0;
  let rates = 0;
  let tourRoue = 0;

  function bruitBlanc(ctx, secondes) {
    const n = Math.round(ctx.sampleRate * secondes);
    const tampon = ctx.createBuffer(1, n, ctx.sampleRate);
    const d = tampon.getChannelData(0);
    for (let i = 0; i < n; i++) {
      d[i] = Math.random() * 2 - 1;
    }
    const src = ctx.createBufferSource();
    src.buffer = tampon;
    src.loop = true;
    return src;
  }

  /* courbe de saturation douce (grain du moteur) */
  function saturation(k) {
    const n = 1024;
    const c = new Float32Array(n);
    for (let i = 0; i < n; i++) {
      const x = i * 2 / n - 1;
      c[i] = (1 + k) * x / (1 + k * Math.abs(x));
    }
    return c;
  }

  function creer() {
    essaye = true;
    try {
      const Contexte = window.AudioContext || window.webkitAudioContext;
      if (!Contexte) {
        return null;
      }
      const ctx = new Contexte();
      const maitre = ctx.createGain();
      maitre.gain.value = 0;
      maitre.connect(ctx.destination);
      /* moteur : oscillateurs → saturation → filtre passe-bas → gain moteur */
      const moteur = ctx.createGain();
      moteur.gain.value = 0;
      const filtre = ctx.createBiquadFilter();
      filtre.type = 'lowpass';
      filtre.Q.value = 2.2;
      const sature = ctx.createWaveShaper();
      sature.curve = saturation(3);
      const oscs = [['sawtooth', 1, 0.5], ['triangle', 0.5, 0.55], ['square', 2, 0.12]].map(([type, rapport, niveau]) => {
        const o = ctx.createOscillator();
        o.type = type;
        const g = ctx.createGain();
        g.gain.value = niveau;
        o.connect(g);
        g.connect(sature);
        o.start();
        return { o, g, rapport, niveau };
      });
      sature.connect(filtre);
      filtre.connect(moteur);
      moteur.connect(maitre);
      /* grain de combustion (et claquement du diesel) : bruit passe-bande */
      const grain = bruitBlanc(ctx, 2);
      const grainFiltre = ctx.createBiquadFilter();
      grainFiltre.type = 'bandpass';
      grainFiltre.Q.value = 1.2;
      const grainGain = ctx.createGain();
      grainGain.gain.value = 0;
      grain.connect(grainFiltre);
      grainFiltre.connect(grainGain);
      grainGain.connect(maitre);
      grain.start();
      /* électrique : sifflement */
      const sifflet = ctx.createOscillator();
      sifflet.type = 'sine';
      const siffletGain = ctx.createGain();
      siffletGain.gain.value = 0;
      sifflet.connect(siffletGain);
      siffletGain.connect(maitre);
      sifflet.start();
      /* vent et roulement : un même bruit, deux filtres */
      const souffle = bruitBlanc(ctx, 3);
      const vent = ctx.createBiquadFilter();
      vent.type = 'bandpass';
      vent.Q.value = 0.5;
      const ventGain = ctx.createGain();
      ventGain.gain.value = 0;
      const route = ctx.createBiquadFilter();
      route.type = 'lowpass';
      route.frequency.value = 170;
      const routeGain = ctx.createGain();
      routeGain.gain.value = 0;
      souffle.connect(vent);
      vent.connect(ventGain);
      ventGain.connect(maitre);
      souffle.connect(route);
      route.connect(routeGain);
      routeGain.connect(maitre);
      souffle.start();
      return { ctx, maitre, moteur, filtre, oscs, grainFiltre, grainGain, sifflet, siffletGain, vent, ventGain, routeGain };
    } catch (e) {
      return null;
    }
  }

  function regler(param, valeur, temps) {
    param.setTargetAtTime(valeur, A.ctx.currentTime, temps);
  }

  function silence() {
    etat.actif = false;
    if (!A) {
      return;
    }
    regler(A.maitre.gain, 0, 0.08);
    if (A.ctx.state === 'running') {
      clearTimeout(A.veille);
      A.veille = setTimeout(() => {
        if (!etat.actif && A.ctx.state === 'running') {
          A.ctx.suspend().catch(() => {});
        }
      }, 600);
    }
  }

  function jouer(dt, dyn) {
    if (!A && !essaye) {
      A = creer();
    }
    if (!A) {
      return;
    }
    if (A.ctx.state === 'suspended') {
      A.ctx.resume().catch(() => {});
    }
    etat.actif = true;
    const spec = MW.carSpec();
    const g = spec.gmp;
    const fiche = (typeof MWCARS !== 'undefined' && spec && MW.playerCar().mesh) ? MWCARS.get(MW.playerCar().mesh.userData.mdl) : null;
    const cylindres = (fiche && fiche.eng && fiche.eng.n) || 4;
    let sport = 0;
    try {
      sport = typeof MWTUNE !== 'undefined' ? Math.min(1, MWTUNE.status().fx.snd || 0) : 0;
    } catch (e) {
      sport = 0;
    }
    const v = Math.abs(dyn.u);
    /* charge : pied sur l'accélérateur, coupée pendant un passage de rapport */
    const pied = clamp(dyn.gaz, 0, 1) * (dyn.passage > 0 ? 0.15 : 1);
    charge += (pied - charge) * Math.min(1, dt * 14);
    etat.charge = charge;
    /* limiteur de régime : coupure hachée */
    const limiteur = !g.ev && dyn.gaz > 0.5 && dyn.rpm > g.rouge * 0.985;
    etat.limiteur = limiteur;
    hache += dt * 22;
    let coupe = limiteur && Math.sin(hache * Math.PI * 2) > 0 ? 0.35 : 1;
    /* panne en mode dégradé (js/63b, MW.drv.degrade) : ratés du moteur, vapeur qui siffle, pneu crevé qui bat */
    const deg = MW.drv && MW.drv.degrade;
    const cause = deg ? deg.cause : '';
    etat.panne = cause === 'plaquettes' ? '' : cause;
    rates -= dt;
    if (rates < -0.06) rates = 0.12 + Math.random() * 0.35;
    if ((cause === 'huile' || cause === 'surchauffe' || cause === 'batterie') && rates < 0) coupe *= 0.25;
    tourRoue += dt * v / 1.95;
    /* claquement d'échappement au passage d'une boîte à double embrayage (ou pied levé à haut régime d'une sportive) */
    if (passagePrecedent === 0 && dyn.passage > 0 && !g.ev) {
      claque = 1;
    }
    claque *= Math.exp(-dt * 16);
    passagePrecedent = dyn.passage;
    regler(A.maitre.gain, volume, 0.08);
    if (g.ev) {
      const f = 180 + v * 38;
      etat.frequence = f;
      A.sifflet.frequency.setTargetAtTime(f, A.ctx.currentTime, 0.05);
      regler(A.siffletGain.gain, 0.012 + 0.03 * charge * Math.min(1, v / 6), 0.06);
      regler(A.moteur.gain, 0, 0.1);
      regler(A.grainGain.gain, 0.006 * charge, 0.1);
      A.grainFiltre.frequency.setTargetAtTime(3200, A.ctx.currentTime, 0.1);
    } else {
      const f = Math.max(20, dyn.rpm / 60 * cylindres / 2) * (1 - 0.18 * sport);
      etat.frequence = f;
      const t = A.ctx.currentTime;
      for (const o of A.oscs) {
        o.o.frequency.setTargetAtTime(f * o.rapport, t, 0.025);
      }
      A.oscs[1].g.gain.setTargetAtTime(0.55 + 0.4 * sport, t, 0.1);
      const filtre = (g.diesel ? 220 : 320) + dyn.rpm * (g.diesel ? 0.12 : 0.2) + charge * (g.diesel ? 500 : 1300) - sport * 160;
      etat.filtre = filtre;
      A.filtre.frequency.setTargetAtTime(filtre, t, 0.04);
      const fort = (0.05 + 0.07 * charge + 0.03 * dyn.rpm / g.rouge) * (1 + 0.7 * sport) * coupe;
      regler(A.moteur.gain, fort, 0.03);
      A.grainFiltre.frequency.setTargetAtTime(g.diesel ? 2400 : f * 4, t, 0.05);
      const vapeur = cause === 'surchauffe' ? 0.03 : 0;
      regler(A.grainGain.gain, (g.diesel ? 0.035 : 0.012) * (0.4 + charge) * coupe + claque * (0.12 + 0.2 * sport) + vapeur, 0.02);
      if (vapeur) A.grainFiltre.frequency.setTargetAtTime(4200, t, 0.05);
      regler(A.siffletGain.gain, 0, 0.1);
    }
    /* vent et roulement */
    const vent = 0.11 * Math.min(1.4, (v / 45) * (v / 45));
    const battement = cause === 'crevaison' ? 1 + 2.5 * Math.pow(Math.max(0, Math.sin(tourRoue * Math.PI * 2)), 6) : 1;
    const roulement = 0.07 * Math.min(1, v / 30) * battement;
    etat.vent = vent;
    etat.roulement = roulement;
    A.vent.frequency.setTargetAtTime(350 + v * 22, A.ctx.currentTime, 0.2);
    regler(A.ventGain.gain, vent, 0.2);
    regler(A.routeGain.gain, roulement, 0.2);
  }

  MW.on('tick', (dt) => {
    if (!MW.isOpen() || !MW.carDyn) {
      return;
    }
    const dyn = MW.carDyn();
    if (!dyn.inCar || MW.paused || document.hidden) {
      if (etat.actif) {
        silence();
      }
      return;
    }
    jouer(Math.min(dt, 0.05), dyn);
  });
  MW.on('close', () => silence());

  api.etat = () => Object.assign({}, etat);
  api.volume = function (v) {
    if (v == null) {
      return volume;
    }
    volume = clamp(+v || 0, 0, 1);
    try {
      localStorage.setItem(CLE_VOLUME, String(volume));
    } catch (e) { /* rien */ }
    return volume;
  };
  return api;
})();
window.__mwson = MWSON;
