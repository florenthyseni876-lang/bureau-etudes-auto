'use strict';
/* ───────── Mode « Mécanicien » — AMBIANCE SONORE selon le lieu (ville, pavillons, campagne, autoroute, usines, atelier…) ─────────
   Tout est synthétisé en Web Audio (aucun fichier, fonctionne hors ligne). Deux parties bien séparées :

   1. L'ANALYSE DU LIEU (4 fois par seconde, jamais à chaque image) : à partir de la position du joueur, elle calcule un POIDS (0..1)
      pour chaque lieu sonore, avec des transitions douces selon la distance (aucune coupure) :
        · extérieurs : ville (centre), pavillons (Les Pins, hameaux), campagne (Valcombe, montagne, routes entre les régions),
          autoroute (selon la distance à l'autoroute ; une nationale compte à moitié), industrie (Port-Neuf, usines de la ville),
          commissariat (abords du bâtiment) ;
        · intérieurs : atelier (garages et usines), concession (hall vitré), logement (js/52a). Le poids « int » (0..1) dit à quel point on
          est à l'intérieur : il se fond au passage de la porte.
      S'y ajoutent l'heure (nuit, aube, trafic, heures de travail), la voiture (au volant, vitesse) et les SOURCES PONCTUELLES proches.

   2. LE MOTEUR AUDIO (creerMoteur) : il ne connaît que ces poids. Il mélange :
        · des COUCHES continues (bruits colorés filtrés, bourdonnements, musiques) dont le volume suit les poids en fondu (≈ 1,5 s) ;
          chaque couche n'existe que tant qu'elle est audible (créée à la demande, détruite après quelques secondes de silence) et ses
          réglages dérivent lentement au hasard (aucune boucle audible : bruits de 8 à 10 s, lus à deux vitesses différentes) ;
        · des ÉVÉNEMENTS tirés au hasard (processus de Poisson, cadence par minute selon le lieu et l'heure) : oiseaux, pigeons, chien,
          klaxon lointain, voitures qui passent (effet Doppler), pas et voix de passants, tondeuse, vaches, tracteur, grillons, chouette,
          presse et chocs métalliques, mouettes, compresseur, clé à chocs, cliquet, radio de police, portières… ;
        · des SOURCES SPATIALISÉES (PannerNode, position dans le monde) : fontaines des hameaux, terrasses de café de la ville, portes
          des garages (outils des mécaniciens au loin), chantier du terrain industriel, commissariat ;
        · un bus EXTÉRIEUR (passe-bas d'étouffement : au volant, à l'intérieur ; le vent de la vitesse couvre l'ambiance), un bus
          INTÉRIEUR et une RÉVERBÉRATION (convolution, réponse synthétique) pour la résonance des locaux.
      Le nombre d'événements simultanés et de nœuds est borné (MAX_EVENEMENTS, MAX_NOEUDS) ; le moteur fonctionne aussi dans un
      OfflineAudioContext (MWAMB.enregistrer : extraits .wav pour écouter et analyser chaque ambiance).

   Le son ne démarre qu'après un geste du joueur (règle des navigateurs), se coupe quand l'onglet est caché, quand le mode est fermé ou
   quand le réglage « Ambiance » est à zéro, et baisse en pause. Volume final = volume général (MWSON.volume, « bea.meca.volume ») × réglage
   « Ambiance » (« bea.meca.ambiance », 0,8 par défaut). Les deux curseurs sont dans le menu (Échap), sous « Son ».
   Le moteur de la voiture (js/40w, MWSON) a son propre contexte : il n'est jamais étouffé.

   Données lues (toutes facultatives) : MWR.regions, MWRN.edges (autoroute, nationales), MW.zones (garages), MWK.LOTS (halls),
   MWL.inside() / MWU.inside() (logements, usines), MWRD.hameaux (fontaines), MWD.terrasses (cafés, js/45b), MWPOLIA.commissariat.

   ═══ API `MWAMB` (aussi `window.__mwamb`) ═══
   MWAMB.LIEUX                       noms des lieux sonores : ville, pavillons, campagne, autoroute, industrie, commissariat, atelier,
                                     concession, logement
   MWAMB.niveau(v)                   réglage « Ambiance » (0..1, mémorisé) ; sans argument, le renvoie
   MWAMB.analyser(x, z, o)           analyse d'un point : {poids:{lieu: 0..1}, int, nuit, aube, trafic, travail, vent, mer, dominant,
                                     sources:[{id, type, x, z, d}]} ; o = {heure, auVolant, vitesse} (par défaut : l'état du jeu)
   MWAMB.etat()                      {actif, contexte ('running'|'suspended'|…), volume, dominant, poids, int, nuit, couches:{nom: volume
                                     visé}, gains:{nom: volume actuel (fondu en cours)}, evenements (en cours), noeuds (nœuds audio vivants),
                                     sources (actives), etouffement:{frequence, gain}, coutMs:{max, moyen} (temps de calcul d'une étape),
                                     temps (horloge du contexte audio, s), analyses (nombre d'analyses du lieu), analyseA:{x, z, minute} (position et heure de la dernière),
                                     etapeA (idem pour la dernière analyse appliquée au son)}
   MWAMB.enregistrer(o)              Promise → {wav (base64, 16 bits stéréo), secondes, rms, crete} : rendu hors ligne d'une ambiance ;
                                     o = {lieu ('ville'… ou 'fondu' : ville → campagne), nuit, auVolant, vitesse, secondes (20), graine,
                                     seul (nom d'une couche, d'un événement ou d'un type de source : l'écouter seul)}
   MWAMB.htmlReglages() / MWAMB.brancherReglages(racine)   curseurs « Volume général » et « Ambiance » (menu de js/40)
   MWAMB.MAX_EVENEMENTS, MWAMB.MAX_NOEUDS   bornes du moteur */
const MWAMB = (() => {
  const api = {};

  /* ═══════════ 1. Réglages ═══════════ */
  const CLE_NIVEAU = 'bea.meca.ambiance';
  const MAX_EVENEMENTS = 18;          /* événements simultanés au plus */
  const MAX_NOEUDS = 260;             /* nœuds audio vivants au plus (couches + événements + sources) */
  const AVANCE = 0.6;                 /* les événements sont programmés jusqu'à 0,6 s à l'avance */
  const PAS_ANALYSE = 0.25;           /* analyse du lieu : 4 fois par seconde */
  const PAS_AUDITEUR = 0.1;           /* position de l'oreille (sources spatialisées) : 10 fois par seconde */
  const FONDU = 1.4;                  /* constante de temps des fondus de couches (s) */
  const MAX_SOURCES = 4;              /* sources ponctuelles actives au plus */
  const LIEUX = ['ville', 'pavillons', 'campagne', 'autoroute', 'industrie', 'commissariat', 'atelier', 'concession', 'logement'];
  const INTERIEURS = { atelier: 1, concession: 1, logement: 1 };
  api.LIEUX = LIEUX;
  api.MAX_EVENEMENTS = MAX_EVENEMENTS;
  api.MAX_NOEUDS = MAX_NOEUDS;

  let niveau = 0.8;
  try {
    const memo = parseFloat(localStorage.getItem(CLE_NIVEAU));
    if (memo >= 0 && memo <= 1) {
      niveau = memo;
    }
  } catch (e) { /* stockage indisponible */ }

  /* ═══════════ 2. Petits outils ═══════════ */
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  /* transition douce de 0 (x ≤ a) à 1 (x ≥ b) ; marche aussi avec a > b (décroissante) */
  const lisse = (a, b, x) => {
    const t = clamp((x - a) / (b - a), 0, 1);
    return t * t * (3 - 2 * t);
  };
  const hz = n => 440 * Math.pow(2, (n - 69) / 12);   /* note MIDI → fréquence */

  /* générateur pseudo-aléatoire à graine (rendus hors ligne reproductibles) */
  function graine(s) {
    let a = s >>> 0;
    return () => {
      a = (a + 0x6D2B79F5) >>> 0;
      let t = a;
      t = Math.imul(t ^ (t >>> 15), t | 1);
      t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  /* ═══════════ 3. Le moteur audio (indépendant du jeu : marche aussi hors ligne) ═══════════ */
  function creerMoteur(ctx, alea) {
    const R = alea || Math.random;
    const rr = (a, b) => a + R() * (b - a);
    const choix = t => t[Math.floor(R() * t.length)];
    const m = { ctx, couches: {}, evts: [], sources: {}, tPlan: 0, noeudsFixes: 0, poids: {}, cible: {} };

    /* ── tampons de bruit (créés à la demande, une fois par contexte) ── */
    const tampons = {};
    function tampon(type) {
      if (tampons[type]) {
        return tampons[type];
      }
      const sr = ctx.sampleRate;
      const canaux = type === 'blanc' ? 1 : 2;
      const secondes = type === 'blanc' ? 3 : type === 'rose' ? 9.7 : 8.3;
      const n = Math.round(sr * secondes);
      const b = ctx.createBuffer(canaux, n, sr);
      for (let c = 0; c < canaux; c++) {
        const d = b.getChannelData(c);
        let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0, brun = 0;
        for (let i = 0; i < n; i++) {
          const w = Math.random() * 2 - 1;
          if (type === 'blanc') {
            d[i] = w;
          } else if (type === 'rose') {
            /* bruit rose (méthode de P. Kellet) : autant d'énergie par octave, comme le vent ou la rumeur */
            b0 = 0.99886 * b0 + w * 0.0555179; b1 = 0.99332 * b1 + w * 0.0750759; b2 = 0.969 * b2 + w * 0.153852;
            b3 = 0.8665 * b3 + w * 0.3104856; b4 = 0.55 * b4 + w * 0.5329522; b5 = -0.7616 * b5 - w * 0.016898;
            d[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.11;
            b6 = w * 0.115926;
          } else {
            /* bruit brun : grave et sourd (grondement lointain) */
            brun = (brun + 0.02 * w) / 1.02;
            d[i] = brun * 3.5;
          }
        }
        /* fondu des deux bouts sur 50 ms : la boucle ne claque pas */
        const f = Math.round(sr * 0.05);
        for (let i = 0; i < f; i++) {
          const k = i / f;
          d[n - 1 - i] = d[n - 1 - i] * k + d[i] * (1 - k);
        }
      }
      tampons[type] = b;
      return b;
    }
    function bruit(type, vitesse) {
      const s = ctx.createBufferSource();
      s.buffer = tampon(type);
      s.loop = true;
      s.playbackRate.value = vitesse || 1;
      return s;
    }
    const demarrer = (s, t) => s.start(t, R() * s.buffer.duration * 0.9);
    /* préparation d'un tampon à l'avance (en jeu : un par image, pour ne jamais faire de tâche longue) */
    m.preparer = type => {
      tampon(type);
    };

    /* ── formes d'onde douces (oiseaux, moineaux) ── */
    const ondes = {};
    function onde(nom, harmoniques) {
      if (!ondes[nom]) {
        const reel = new Float32Array(harmoniques.length);
        ondes[nom] = ctx.createPeriodicWave(reel, new Float32Array(harmoniques));
      }
      return ondes[nom];
    }

    /* ── réverbération : réponse impulsionnelle synthétique (1,5 s, plus sombre avec le temps) ── */
    function reponse() {
      const sr = ctx.sampleRate, n = Math.round(sr * 1.5);
      const b = ctx.createBuffer(2, n, sr);
      for (let c = 0; c < 2; c++) {
        const d = b.getChannelData(c);
        let lp = 0;
        for (let i = 0; i < n; i++) {
          const t = i / sr;
          const k = 0.75 - 0.6 * (t / 1.5);          /* filtre passe-bas qui se ferme : les aigus meurent plus vite */
          lp += k * ((Math.random() * 2 - 1) - lp);
          d[i] = lp * Math.exp(-t / 0.24) * (t < 0.008 ? t / 0.008 : 1);
        }
        for (const [ms, g] of [[11, 0.5], [19, 0.35], [31, 0.25], [47, 0.18]]) {   /* premières réflexions */
          d[Math.round(sr * (ms + c * 3) / 1000)] += g;
        }
      }
      return b;
    }

    /* ── graphe fixe : maître, bus extérieur (étouffement), bus intérieur, réverbération ── */
    m.maitre = ctx.createGain();
    m.maitre.connect(ctx.destination);
    m.extEtouffe = ctx.createBiquadFilter();
    m.extEtouffe.type = 'lowpass';
    m.extEtouffe.frequency.value = 16000;
    m.extEtouffe.Q.value = 0.5;
    m.extGain = ctx.createGain();
    m.ext = ctx.createGain();
    m.ext.connect(m.extEtouffe);
    m.extEtouffe.connect(m.extGain);
    m.extGain.connect(m.maitre);
    m.int = ctx.createGain();
    m.int.connect(m.maitre);
    m.rev = ctx.createGain();
    m.convolution = ctx.createConvolver();
    m.convolution.buffer = reponse();
    m.rev.connect(m.convolution);
    m.convolution.connect(m.maitre);
    /* la part extérieure de la réverbération (écho des rues) passe aussi par l'étouffement */
    m.revExt = ctx.createGain();
    m.revExt.connect(m.rev);
    m.noeudsFixes = 10;

    /* ── sorties d'un événement : panoramique stéréo (ou source spatialisée) + envoi de réverbération ── */
    function sortie(bus, p, noeuds) {
      const g = ctx.createGain();
      g.gain.value = p.g == null ? 1 : p.g;
      noeuds.push(g);
      if (p.vers) {
        g.connect(p.vers);
      } else if (ctx.createStereoPanner) {
        const pan = ctx.createStereoPanner();
        pan.pan.value = clamp(p.pan == null ? rr(-0.8, 0.8) : p.pan, -1, 1);
        g.connect(pan);
        pan.connect(bus === 'int' ? m.int : m.ext);
        noeuds.push(pan);
      } else {
        g.connect(bus === 'int' ? m.int : m.ext);
      }
      if (p.rev) {
        const s = ctx.createGain();
        s.gain.value = p.rev;
        g.connect(s);
        s.connect(bus === 'int' ? m.rev : m.revExt);
        noeuds.push(s);
      }
      return g;
    }
    /* enregistre un événement : ses sources s'arrêtent à tFin, puis tous ses nœuds sont débranchés */
    function finir(nom, noeuds, sources, tFin) {
      const e = { nom, fin: tFin, n: noeuds.length + sources.length };
      m.evts.push(e);
      let restants = sources.length;
      for (const s of sources) {
        s.onended = () => {
          restants--;
          if (restants > 0) {
            return;
          }
          for (const x of noeuds) {
            try { x.disconnect(); } catch (er) { /* déjà débranché */ }
          }
          for (const x of sources) {
            try { x.disconnect(); } catch (er) { /* idem */ }
          }
        };
        s.stop(tFin);
      }
      return e;
    }
    /* enveloppe simple : 0 → niveau en `a` s, tenue, retour à 0 en `r` s */
    function enveloppe(param, t, a, niv, tenue, r) {
      param.setValueAtTime(0, t);
      param.linearRampToValueAtTime(niv, t + a);
      param.setValueAtTime(niv, t + a + tenue);
      param.linearRampToValueAtTime(0, t + a + tenue + r);
      return t + a + tenue + r;
    }
    /* percussion : montée de 2 ms puis décroissance exponentielle */
    function frappe(param, t, niv, decroit) {
      param.setValueAtTime(0, t);
      param.linearRampToValueAtTime(niv, t + 0.002);
      param.setTargetAtTime(0, t + 0.002, decroit);
    }
    /* filtre biquad prêt à l'emploi */
    function filtre(type, f, q, noeuds) {
      const x = ctx.createBiquadFilter();
      x.type = type;
      x.frequency.value = f;
      if (q != null) {
        x.Q.value = q;
      }
      noeuds.push(x);
      return x;
    }

    /* ═══ 3.1 Voix humaines (murmure : syllabes à formants, jamais de mots) ═══ */
    const VOYELLES = [[750, 1250], [450, 1900], [400, 2100], [300, 2250], [470, 850], [330, 1850], [330, 800], [620, 1100], [550, 1600]];
    function creerVoix(vers, noeuds, sources) {
      const v = {};
      v.osc = ctx.createOscillator();
      v.osc.type = 'sawtooth';
      v.f1 = filtre('bandpass', 500, 5, noeuds);
      v.f2 = filtre('bandpass', 1500, 7, noeuds);
      v.g2 = ctx.createGain();
      v.g2.gain.value = 0.55;
      v.env = ctx.createGain();
      v.env.gain.value = 0;
      v.osc.connect(v.f1);
      v.osc.connect(v.f2);
      v.f2.connect(v.g2);
      v.f1.connect(v.env);
      v.g2.connect(v.env);
      /* consonnes : souffle aigu au début de certaines syllabes */
      v.souffle = bruit('blanc', rr(0.9, 1.1));
      v.hp = filtre('highpass', 3200, 0.7, noeuds);
      v.cons = ctx.createGain();
      v.cons.gain.value = 0;
      v.souffle.connect(v.hp);
      v.hp.connect(v.cons);
      v.env.connect(vers);
      v.cons.connect(vers);
      noeuds.push(v.g2, v.env, v.cons);
      sources.push(v.osc, v.souffle);
      return v;
    }
    /* une phrase : syllabes, intonation qui retombe en fin de phrase ; renvoie l'instant de fin */
    function phrase(v, t0, duree, f0, vol) {
      let t = t0;
      const fin = t0 + duree;
      while (t < fin) {
        const syl = rr(0.08, 0.2);
        const vo = choix(VOYELLES);
        const k = (t - t0) / duree;
        const f = f0 * (1 + 0.12 * Math.sin(k * 3 + rr(-0.5, 0.5)) - 0.15 * k * k) * rr(0.96, 1.05);
        v.osc.frequency.setTargetAtTime(f, t, 0.03);
        v.f1.frequency.setTargetAtTime(vo[0] * rr(0.9, 1.1), t, 0.025);
        v.f2.frequency.setTargetAtTime(vo[1] * rr(0.9, 1.1), t, 0.025);
        if (R() < 0.45) {
          v.cons.gain.setTargetAtTime(vol * 0.5, t, 0.004);
          v.cons.gain.setTargetAtTime(0, t + 0.03, 0.01);
        }
        v.env.gain.setTargetAtTime(vol * rr(0.55, 1), t + 0.02, 0.02);
        v.env.gain.setTargetAtTime(0, t + syl * 0.85, 0.025);
        t += syl + (R() < 0.13 ? rr(0.18, 0.45) : rr(0.01, 0.05));
      }
      return t;
    }

    /* ═══ 3.2 Événements ponctuels ═══
       Chaque fonction reçoit (t, bus, p) : t instant de départ, bus 'ext'|'int', p = {g (gain), pan, vers (source spatialisée), rev}.
       Elle crée ses nœuds, programme le son et renvoie l'événement enregistré par finir(). */
    const EV = {};

    /* oiseaux : un oscillateur aux glissés rapides (le chant d'un oiseau est presque une sinusoïde pure, ce sont les glissés
       et le rythme qui le rendent naturel) */
    function oiseau(nom, t, bus, p, notes, harm) {
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.setPeriodicWave(onde(nom, harm));
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.12 }, p), n));
      n.push(g);
      s.push(o);
      let fin = t;
      for (const [debut, duree, fa, fb, niv, fc] of notes) {
        const a = t + debut;
        o.frequency.setValueAtTime(fa, a);
        if (fc) {
          o.frequency.exponentialRampToValueAtTime(fb, a + duree * 0.5);
          o.frequency.exponentialRampToValueAtTime(fc, a + duree);
        } else {
          o.frequency.exponentialRampToValueAtTime(fb, a + duree);
        }
        g.gain.setValueAtTime(0, a);
        g.gain.linearRampToValueAtTime(niv, a + Math.min(0.012, duree * 0.3));
        g.gain.setValueAtTime(niv * 0.8, a + duree * 0.7);
        g.gain.linearRampToValueAtTime(0, a + duree);
        fin = Math.max(fin, a + duree);
      }
      o.start(t);
      return finir(nom, n, s, fin + 0.05);
    }
    EV.pinson = (t, bus, p) => {
      /* pinson : série descendante qui accélère, puis fioriture finale */
      const notes = [];
      let d = 0;
      const f0 = rr(4800, 5800);
      const n1 = 4 + Math.floor(R() * 4);
      for (let i = 0; i < n1; i++) {
        notes.push([d, 0.055, f0 * (1 - i * 0.03), f0 * 0.72 * (1 - i * 0.03), rr(0.6, 1)]);
        d += 0.125 - i * 0.008;
      }
      for (let i = 0; i < 3; i++) {
        notes.push([d, 0.07, 4100, 3100, 0.9]);
        d += 0.09;
      }
      notes.push([d + 0.03, 0.28, 2900, 5200, 0.8, 3300]);
      return oiseau('pinson', t, bus, p, notes, [0, 1, 0.06, 0.02]);
    };
    EV.merle = (t, bus, p) => {
      /* merle : notes flûtées graves et lentes, un léger vibrato, puis un gazouillis aigu */
      const notes = [];
      let d = 0;
      const nb = 3 + Math.floor(R() * 4);
      for (let i = 0; i < nb; i++) {
        const du = rr(0.14, 0.34), f = rr(1350, 2700), sens = R() < 0.5 ? rr(0.7, 0.9) : rr(1.1, 1.3);
        notes.push([d, du, f, f * sens, rr(0.6, 1), f * rr(0.95, 1.05)]);
        d += du + rr(0.04, 0.13);
      }
      for (let i = 0; i < 3 + Math.floor(R() * 4); i++) {
        notes.push([d, 0.04, rr(4000, 6200), rr(3000, 5000), 0.45]);
        d += 0.055;
      }
      return oiseau('merle', t, bus, p, notes, [0, 1, 0.1, 0.03]);
    };
    EV.moineau = (t, bus, p) => {
      /* moineau : « tchip » répétés irrégulièrement, montée puis descente brève, timbre plus rêche */
      const notes = [];
      let d = 0;
      for (let i = 0; i < 3 + Math.floor(R() * 6); i++) {
        const f = rr(2900, 3600);
        notes.push([d, rr(0.06, 0.1), f, f * 1.35, rr(0.5, 1), f * 0.95]);
        d += rr(0.17, 0.42);
      }
      return oiseau('moineau', t, bus, p, notes, [0, 1, 0.35, 0.18, 0.07]);
    };
    EV.mesange = (t, bus, p) => {
      /* mésange charbonnière : « ti-tu ti-tu » */
      const notes = [];
      let d = 0;
      const a = rr(4800, 5600), b = rr(3200, 3800);
      for (let i = 0; i < 3 + Math.floor(R() * 4); i++) {
        notes.push([d, 0.08, a, a * 0.93, 0.8]);
        notes.push([d + 0.11, 0.1, b, b * 0.97, 0.9]);
        d += rr(0.29, 0.34);
      }
      return oiseau('mesange', t, bus, p, notes, [0, 1, 0.05]);
    };
    EV.rougegorge = (t, bus, p) => {
      /* rouge-gorge : cascade de notes aiguës variées, sans rythme fixe */
      const notes = [];
      let d = 0;
      for (let i = 0; i < 12 + Math.floor(R() * 12); i++) {
        const du = rr(0.04, 0.12), f = rr(2600, 7000);
        notes.push([d, du, f, f * rr(0.75, 1.3), rr(0.35, 0.9)]);
        d += du + rr(0.0, 0.06);
      }
      return oiseau('rougegorge', t, bus, p, notes, [0, 1, 0.04]);
    };
    EV.pigeon = (t, bus, p) => {
      /* pigeon : « rrou-rrouuu » grave et chevrotant (modulation d'amplitude rapide) */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'triangle';
      const lp = filtre('lowpass', 950, 0.7, n);
      const am = ctx.createGain();
      am.gain.value = 0.6;
      const lfo = ctx.createOscillator();
      lfo.frequency.value = rr(11, 16);
      const prof = ctx.createGain();
      prof.gain.value = 0.4;
      lfo.connect(prof);
      prof.connect(am.gain);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(lp);
      lp.connect(am);
      am.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.15 }, p), n));
      n.push(am, prof, g);
      s.push(o, lfo);
      const f = rr(300, 380);
      let d = t;
      for (let k = 0; k < 1 + Math.floor(R() * 3); k++) {
        o.frequency.setValueAtTime(f * 0.92, d);
        o.frequency.linearRampToValueAtTime(f * 1.06, d + 0.3);
        enveloppe(g.gain, d, 0.08, 0.5, 0.18, 0.08);
        o.frequency.setValueAtTime(f, d + 0.42);
        o.frequency.linearRampToValueAtTime(f * 0.88, d + 1.05);
        enveloppe(g.gain, d + 0.42, 0.1, 0.7, 0.4, 0.15);
        d += rr(1.4, 2.2);
      }
      o.start(t);
      lfo.start(t);
      return finir('pigeon', n, s, d);
    };
    EV.chien = (t, bus, p) => {
      /* chien au loin : aboiements rauques (dent de scie qui chute + souffle), formant, écho */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'sawtooth';
      const souffle = bruit('blanc');
      const sg = ctx.createGain();
      sg.gain.value = 0.35;
      const bp = filtre('bandpass', rr(800, 1050), 1.3, n);
      const lp = filtre('lowpass', 1500, 0.7, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(bp);
      souffle.connect(sg);
      sg.connect(bp);
      bp.connect(lp);
      lp.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.4 }, p), n));
      n.push(sg, g);
      s.push(o, souffle);
      const f = rr(380, 520);
      let d = t;
      const nb = 1 + Math.floor(R() * 4);
      for (let i = 0; i < nb; i++) {
        o.frequency.setValueAtTime(f, d);
        o.frequency.exponentialRampToValueAtTime(f * 0.6, d + 0.13);
        g.gain.setValueAtTime(0, d);
        g.gain.linearRampToValueAtTime(1, d + 0.008);
        g.gain.setTargetAtTime(0, d + 0.06, 0.04);
        d += rr(0.28, 0.6);
      }
      o.start(t);
      demarrer(souffle, t);
      return finir('chien', n, s, d + 0.4);
    };
    EV.klaxon = (t, bus, p) => {
      /* klaxon lointain : deux notes (tierce majeure), filtrées par la distance, beaucoup d'écho de rue */
      const n = [], s = [];
      const lp = filtre('lowpass', rr(900, 1300), 0.8, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      lp.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.7 }, p), n));
      n.push(g);
      const f = rr(380, 450);
      for (const k of [1, 1.26]) {
        const o = ctx.createOscillator();
        o.type = 'sawtooth';
        o.frequency.value = f * k;
        o.connect(lp);
        o.start(t);
        s.push(o);
      }
      let fin = enveloppe(g.gain, t, 0.015, 0.25, rr(0.12, 0.45), 0.06);
      if (R() < 0.35) {
        fin = enveloppe(g.gain, fin + 0.12, 0.015, 0.25, 0.1, 0.05);
      }
      return finir('klaxon', n, s, fin + 0.05);
    };
    /* véhicule qui passe : roulement (bruit rose dont le filtre s'ouvre à l'approche) + moteur (effet Doppler) ; panoramique qui
       traverse ; o = {v (m/s), d0 (distance au plus près), moteur (Hz), part du moteur, lourd} */
    function passage(nom, t, bus, p, o) {
      const n = [], s = [];
      const roule = bruit('rose', rr(0.9, 1.1));
      const lp = filtre('lowpass', 500, 0.6, n);
      const gr = ctx.createGain();
      gr.gain.value = 0;
      const mot = ctx.createOscillator();
      mot.type = 'sawtooth';
      const mlp = filtre('lowpass', o.lourd ? 260 : 420, 1, n);
      const gm = ctx.createGain();
      gm.gain.value = 0;
      const g = sortie(bus, Object.assign({ rev: 0.18, pan: 0 }, p), n);
      const pan = n.find(x => x.pan);
      roule.connect(lp);
      lp.connect(gr);
      gr.connect(g);
      mot.connect(mlp);
      mlp.connect(gm);
      gm.connect(g);
      n.push(gr, gm);
      s.push(roule, mot);
      const v = o.v, d0 = o.d0, demi = Math.min(9, 90 / v), cote = R() < 0.5 ? -1 : 1, pas = 0.08;
      for (let tau = -demi; tau <= demi + 1e-6; tau += pas) {
        const tt = t + demi + tau, x = v * tau, d = Math.sqrt(d0 * d0 + x * x);
        const proche = 12 / (d + 12);
        const amp = Math.pow(proche, 1.6);
        lp.frequency.linearRampToValueAtTime(350 + 5200 * proche * proche, tt);
        gr.gain.linearRampToValueAtTime(amp * (o.lourd ? 1.4 : 1), tt);
        gm.gain.linearRampToValueAtTime(amp * o.part, tt);
        mot.frequency.linearRampToValueAtTime(o.moteur * 343 / (343 + v * x / d), tt);
        if (pan) {
          pan.pan.linearRampToValueAtTime(cote * clamp(x / (d + 4), -0.95, 0.95), tt);
        }
      }
      roule.start(t, R() * 8);
      mot.start(t);
      return finir(nom, n, s, t + 2 * demi + 0.1);
    }
    EV.voiture = (t, bus, p) => passage('voiture', t, bus, p, { v: rr(8, 14), d0: rr(6, 25), moteur: rr(70, 110), part: 0.05 });
    EV.scooter = (t, bus, p) => passage('scooter', t, bus, p, { v: rr(9, 14), d0: rr(6, 20), moteur: rr(110, 150), part: 0.22 });
    EV.voitureRapide = (t, bus, p) => passage('voitureRapide', t, bus, p, { v: rr(30, 37), d0: rr(14, 70), moteur: rr(90, 130), part: 0.035 });
    EV.camion = (t, bus, p) => passage('camion', t, bus, p, { v: rr(23, 26), d0: rr(14, 60), moteur: rr(42, 55), part: 0.12, lourd: true });
    EV.voitureRoute = (t, bus, p) => passage('voitureRoute', t, bus, p, { v: rr(18, 24), d0: rr(10, 50), moteur: rr(80, 120), part: 0.04 });

    /* pas : talon puis pointe, bruit filtré ; le passant traverse le champ */
    function pas(nom, t, bus, p, clair) {
      const n = [], s = [];
      const src = bruit('blanc', rr(0.8, 1.2));
      const bp = filtre('bandpass', clair ? rr(2800, 3800) : rr(1400, 2300), clair ? 1.6 : 0.9, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      src.connect(bp);
      bp.connect(g);
      const out = sortie(bus, Object.assign({ rev: clair ? 0.35 : 0.1, pan: 0 }, p), n);
      g.connect(out);
      n.push(g);
      s.push(src);
      const pan = n.find(x => x.pan);
      const nb = 8 + Math.floor(R() * 12), periode = rr(0.48, 0.58), sens = R() < 0.5 ? -1 : 1;
      for (let i = 0; i < nb; i++) {
        const a = t + i * periode + rr(-0.015, 0.015), k = i / (nb - 1), proche = Math.sin(Math.PI * k);
        const niv = (0.25 + 0.75 * proche) * rr(0.7, 1);
        frappe(g.gain, a, niv, clair ? 0.012 : 0.018);
        frappe(g.gain, a + 0.035, niv * 0.4, 0.02);
        if (pan) {
          pan.pan.linearRampToValueAtTime(sens * (k * 1.6 - 0.8), a);
        }
      }
      demarrer(src, t);
      return finir(nom, n, s, t + nb * periode + 0.2);
    }
    EV.pas = (t, bus, p) => pas('pas', t, bus, p, false);
    EV.pasCarrelage = (t, bus, p) => pas('pasCarrelage', t, bus, p, true);

    /* voix : une ou deux personnes qui parlent (conversation), filtrées par la distance */
    function voix(nom, t, bus, p, o) {
      const n = [], s = [];
      const lp = filtre('lowpass', o.lp || 2200, 0.7, n);
      const g = sortie(bus, Object.assign({ rev: 0.2 }, p), n);
      lp.connect(g);
      const a = creerVoix(lp, n, s);
      let fin = t, tt = t;
      const deux = R() < 0.6;
      const b = deux ? creerVoix(lp, n, s) : null;
      const fa = R() < 0.5 ? rr(100, 140) : rr(180, 235), fb = R() < 0.5 ? rr(100, 140) : rr(180, 235);
      for (let i = 0; i < (deux ? 2 + Math.floor(R() * 3) : 1); i++) {
        const qui = i % 2 === 0 || !b ? a : b;
        fin = phrase(qui, tt, rr(0.9, 2.6), qui === a ? fa : fb, o.vol || 0.5);
        tt = fin + rr(0.15, 0.6);
      }
      for (const x of s) {
        if (x.buffer) {
          demarrer(x, t);
        } else {
          x.start(t);
        }
      }
      return finir(nom, n, s, fin + 0.3);
    }
    EV.voix = (t, bus, p) => voix('voix', t, bus, p, { lp: 1800, vol: 0.5 });
    EV.voixAtelier = (t, bus, p) => voix('voixAtelier', t, bus, Object.assign({ rev: 0.55 }, p), { lp: 2400, vol: 0.55 });
    EV.voixHall = (t, bus, p) => voix('voixHall', t, bus, Object.assign({ rev: 0.6 }, p), { lp: 2600, vol: 0.4 });
    EV.voisin = (t, bus, p) => voix('voisin', t, bus, Object.assign({ rev: 0.1 }, p), { lp: 380, vol: 0.9 });

    EV.tondeuse = (t, bus, p) => {
      /* tondeuse d'un voisin : moteur deux-temps (dent de scie ≈ 55 Hz) qui force dans l'herbe, va et vient pendant une minute */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'sawtooth';
      const bp = filtre('bandpass', 520, 0.9, n);
      const lp = filtre('lowpass', 1400, 0.7, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(bp);
      bp.connect(lp);
      lp.connect(g);
      const out = sortie(bus, Object.assign({ rev: 0.15 }, p), n);
      g.connect(out);
      n.push(g);
      s.push(o);
      const duree = rr(40, 80), f = rr(50, 58);
      o.frequency.setValueAtTime(f * 0.5, t);
      o.frequency.linearRampToValueAtTime(f, t + 1.2);
      g.gain.setValueAtTime(0, t);
      g.gain.linearRampToValueAtTime(0.5, t + 1.5);
      for (let d = 1.5; d < duree - 2; d += rr(0.6, 1.4)) {
        const aller = 0.55 + 0.45 * Math.sin(d / rr(5, 7));     /* la tondeuse s'approche et s'éloigne */
        o.frequency.linearRampToValueAtTime(f * (R() < 0.2 ? rr(0.88, 0.94) : rr(0.98, 1.02)), t + d);
        g.gain.linearRampToValueAtTime(0.5 * aller, t + d);
      }
      o.frequency.linearRampToValueAtTime(f * 0.3, t + duree);
      g.gain.linearRampToValueAtTime(0, t + duree);
      o.start(t);
      return finir('tondeuse', n, s, t + duree + 0.1);
    };
    EV.vache = (t, bus, p) => {
      /* vache au loin : « meuh » (voix grave, la bouche s'ouvre : formant qui monte puis retombe) */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'sawtooth';
      const f1 = filtre('bandpass', 300, 3, n);
      const lp = filtre('lowpass', 1100, 0.7, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(f1);
      f1.connect(lp);
      lp.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.35 }, p), n));
      n.push(g);
      s.push(o);
      const f = rr(105, 135), du = rr(1.4, 2.3);
      o.frequency.setValueAtTime(f * 0.85, t);
      o.frequency.linearRampToValueAtTime(f * 1.15, t + du * 0.35);
      o.frequency.linearRampToValueAtTime(f * 0.95, t + du);
      f1.frequency.setValueAtTime(280, t);
      f1.frequency.linearRampToValueAtTime(rr(600, 750), t + du * 0.4);
      f1.frequency.linearRampToValueAtTime(350, t + du);
      enveloppe(g.gain, t, 0.25, 0.9, du - 0.6, 0.35);
      o.start(t);
      return finir('vache', n, s, t + du + 0.1);
    };
    EV.tracteur = (t, bus, p) => {
      /* tracteur au loin : diesel lent (« teuf-teuf »), qui traverse lentement le paysage */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'square';
      const lp = filtre('lowpass', 240, 1.2, n);
      const am = ctx.createGain();
      const lfo = ctx.createOscillator();
      lfo.type = 'sine';
      const prof = ctx.createGain();
      prof.gain.value = 0.35;
      am.gain.value = 0.65;
      lfo.connect(prof);
      prof.connect(am.gain);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(lp);
      lp.connect(am);
      am.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.2, pan: 0 }, p), n));
      const pan = n.find(x => x.pan);
      n.push(am, prof, g);
      s.push(o, lfo);
      const duree = rr(25, 45), f = rr(36, 44);
      o.frequency.value = f;
      lfo.frequency.value = f / 2;
      enveloppe(g.gain, t, duree * 0.4, 0.7, duree * 0.2, duree * 0.4);
      for (let d = 0; d < duree; d += 3) {
        o.frequency.linearRampToValueAtTime(f * rr(0.93, 1.07), t + d);
      }
      if (pan) {
        const sens = R() < 0.5 ? -1 : 1;
        pan.pan.setValueAtTime(-0.8 * sens, t);
        pan.pan.linearRampToValueAtTime(0.8 * sens, t + duree);
      }
      o.start(t);
      lfo.start(t);
      return finir('tracteur', n, s, t + duree + 0.1);
    };
    EV.grillon = (t, bus, p) => {
      /* grillon : trains de 3 ou 4 impulsions à ≈ 4,5 kHz, répétés deux fois par seconde pendant quelques secondes */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.frequency.value = rr(4200, 5000);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.2 }, p), n));
      n.push(g);
      s.push(o);
      const duree = rr(3, 9), periode = rr(0.42, 0.62), nbi = 3 + Math.floor(R() * 2), niv = rr(0.5, 1);
      for (let d = 0; d < duree; d += periode * rr(0.97, 1.03)) {
        for (let i = 0; i < nbi; i++) {
          const a = t + d + i * 0.032;
          g.gain.setValueAtTime(0, a);
          g.gain.linearRampToValueAtTime(niv, a + 0.006);
          g.gain.linearRampToValueAtTime(0, a + 0.022);
        }
      }
      o.start(t);
      return finir('grillon', n, s, t + duree + 0.2);
    };
    EV.hibou = (t, bus, p) => {
      /* chouette hulotte : « hou… hou-hou-houuu » doux, vibrato sur la dernière note */
      const n = [], s = [];
      const o = ctx.createOscillator();
      const lp = filtre('lowpass', 900, 0.7, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(lp);
      lp.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.5 }, p), n));
      n.push(g);
      s.push(o);
      const f = rr(390, 440);
      o.frequency.setValueAtTime(f, t);
      enveloppe(g.gain, t, 0.08, 0.8, 0.4, 0.15);
      let d = t + 1.6;
      for (let i = 0; i < 3; i++) {
        o.frequency.setValueAtTime(f * 0.97, d);
        enveloppe(g.gain, d, 0.04, 0.6, 0.06, 0.06);
        d += 0.2;
      }
      o.frequency.setValueAtTime(f * 0.98, d);
      for (let k = 0; k < 8; k++) {
        o.frequency.linearRampToValueAtTime(f * (k % 2 ? 0.94 : 0.99), d + k * 0.08);
      }
      enveloppe(g.gain, d, 0.06, 0.75, 0.5, 0.2);
      o.start(t);
      return finir('hibou', n, s, d + 0.9);
    };
    /* choc métallique : quelques modes inharmoniques qui s'éteignent à des vitesses différentes (synthèse modale) */
    function metal(nom, t, bus, p, f0, duree, rev) {
      const n = [], s = [];
      const out = sortie(bus, Object.assign({ rev }, p), n);
      for (const [k, a, dk] of [[1, 1, 1], [2.76, 0.6, 0.7], [5.4, 0.35, 0.45], [8.93, 0.2, 0.3]]) {
        const o = ctx.createOscillator();
        o.frequency.value = f0 * k * rr(0.98, 1.02);
        const g = ctx.createGain();
        g.gain.value = 0;
        frappe(g.gain, t, a, duree * dk / 4);
        o.connect(g);
        g.connect(out);
        n.push(g);
        o.start(t);
        s.push(o);
      }
      return finir(nom, n, s, t + duree);
    }
    EV.metal = (t, bus, p) => metal('metal', t, bus, p, rr(280, 900), rr(0.6, 1.6), 0.5);
    EV.marteau = (t, bus, p) => {
      /* chantier : série de coups de marteau (modes courts + choc sourd) */
      let e = null;
      const nb = 3 + Math.floor(R() * 6), f = rr(700, 1100);
      for (let i = 0; i < nb; i++) {
        e = metal('marteau', t + i * rr(0.45, 0.6), bus, Object.assign({}, p, { g: (p.g || 1) * rr(0.6, 1) }), f, 0.35, 0.3);
      }
      return e;
    };
    EV.presse = (t, bus, p) => {
      /* presse ou marteau-pilon : coups sourds réguliers (sinusoïde qui chute + bruit grave) */
      const n = [], s = [];
      const o = ctx.createOscillator();
      const b = bruit('brun');
      const lp = filtre('lowpass', 500, 0.8, n);
      const go = ctx.createGain();
      const gb = ctx.createGain();
      go.gain.value = 0;
      gb.gain.value = 0;
      o.connect(go);
      b.connect(lp);
      lp.connect(gb);
      const out = sortie(bus, Object.assign({ rev: 0.45 }, p), n);
      go.connect(out);
      gb.connect(out);
      n.push(go, gb);
      s.push(o, b);
      const nb = 4 + Math.floor(R() * 6), periode = rr(1.8, 3.2);
      for (let i = 0; i < nb; i++) {
        const a = t + i * periode;
        o.frequency.setValueAtTime(70, a);
        o.frequency.exponentialRampToValueAtTime(38, a + 0.25);
        frappe(go.gain, a, 0.9, 0.12);
        frappe(gb.gain, a, 0.6, 0.06);
      }
      o.start(t);
      demarrer(b, t);
      return finir('presse', n, s, t + nb * periode + 0.5);
    };
    EV.mouette = (t, bus, p) => {
      /* goéland : « kiaou » répétés, glissés vers l'aigu puis le grave, timbre nasal */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'sawtooth';
      const bp = filtre('bandpass', 1700, 1.4, n);
      const lp = filtre('lowpass', 3500, 0.7, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(bp);
      bp.connect(lp);
      lp.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.35 }, p), n));
      n.push(g);
      s.push(o);
      let d = t;
      const f = rr(700, 900);
      for (let i = 0; i < 3 + Math.floor(R() * 5); i++) {
        const du = i === 0 ? 0.45 : rr(0.2, 0.3);
        o.frequency.setValueAtTime(f, d);
        o.frequency.linearRampToValueAtTime(f * 1.5, d + du * 0.3);
        o.frequency.linearRampToValueAtTime(f * 0.85, d + du);
        enveloppe(g.gain, d, 0.02, 0.6, du * 0.6, du * 0.3);
        d += du + rr(0.05, 0.15);
      }
      o.start(t);
      return finir('mouette', n, s, d);
    };
    EV.compresseur = (t, bus, p) => {
      /* compresseur d'atelier : moteur qui démarre, pistons (battement), puis purge « pschhh » à l'arrêt */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'sawtooth';
      const lp = filtre('lowpass', 180, 1.5, n);
      const am = ctx.createGain();
      am.gain.value = 0.7;
      const lfo = ctx.createOscillator();
      const prof = ctx.createGain();
      prof.gain.value = 0.3;
      lfo.connect(prof);
      prof.connect(am.gain);
      const g = ctx.createGain();
      g.gain.value = 0;
      const purge = bruit('blanc');
      const hp = filtre('highpass', 2600, 0.7, n);
      const gp = ctx.createGain();
      gp.gain.value = 0;
      o.connect(lp);
      lp.connect(am);
      am.connect(g);
      purge.connect(hp);
      hp.connect(gp);
      const out = sortie(bus, Object.assign({ rev: 0.45 }, p), n);
      g.connect(out);
      gp.connect(out);
      n.push(am, prof, g, gp);
      s.push(o, lfo, purge);
      const duree = rr(14, 30), f = rr(24, 29);
      o.frequency.setValueAtTime(6, t);
      o.frequency.linearRampToValueAtTime(f, t + 0.9);
      lfo.frequency.setValueAtTime(3, t);
      lfo.frequency.linearRampToValueAtTime(f / 2, t + 0.9);
      g.gain.setValueAtTime(0, t);
      g.gain.linearRampToValueAtTime(1, t + 0.6);
      o.frequency.setValueAtTime(f, t + duree);
      o.frequency.linearRampToValueAtTime(4, t + duree + 1.2);
      g.gain.setValueAtTime(1, t + duree);
      g.gain.linearRampToValueAtTime(0, t + duree + 1.2);
      gp.gain.setValueAtTime(0, t + duree + 0.2);
      gp.gain.linearRampToValueAtTime(0.35, t + duree + 0.25);
      gp.gain.setTargetAtTime(0, t + duree + 0.3, 0.25);
      o.start(t);
      lfo.start(t);
      demarrer(purge, t);
      return finir('compresseur', n, s, t + duree + 2);
    };
    EV.cleChocs = (t, bus, p) => {
      /* clé à chocs : « brrrt » (bruit frappé ≈ 25 fois par seconde) + sifflement du moteur à air ; 2 à 5 rafales (une roue) */
      const n = [], s = [];
      const b = bruit('blanc');
      const bp = filtre('bandpass', rr(1800, 2800), 1.6, n);
      const am = ctx.createGain();
      am.gain.value = 0;
      const hache = ctx.createOscillator();
      hache.type = 'square';
      hache.frequency.value = rr(22, 28);
      const prof = ctx.createGain();
      prof.gain.value = 0.5;
      hache.connect(prof);
      const g = ctx.createGain();
      g.gain.value = 0;
      const sif = ctx.createOscillator();
      sif.type = 'triangle';
      const gs = ctx.createGain();
      gs.gain.value = 0;
      b.connect(bp);
      bp.connect(am);
      prof.connect(am.gain);
      am.connect(g);
      sif.connect(gs);
      const out = sortie(bus, Object.assign({ rev: 0.5 }, p), n);
      g.connect(out);
      gs.connect(out);
      n.push(am, prof, g, gs);
      s.push(b, hache, sif);
      let d = t;
      for (let i = 0; i < 2 + Math.floor(R() * 4); i++) {
        const du = rr(0.35, 1.3), fs = rr(1700, 2300);
        am.gain.setValueAtTime(0.5, d);
        g.gain.setValueAtTime(0, d);
        g.gain.linearRampToValueAtTime(0.8, d + 0.03);
        g.gain.setValueAtTime(0.8, d + du);
        g.gain.linearRampToValueAtTime(0, d + du + 0.06);
        sif.frequency.setValueAtTime(fs * 0.7, d);
        sif.frequency.linearRampToValueAtTime(fs, d + 0.15);
        gs.gain.setValueAtTime(0, d);
        gs.gain.linearRampToValueAtTime(0.05, d + 0.1);
        gs.gain.setValueAtTime(0.05, d + du);
        gs.gain.linearRampToValueAtTime(0, d + du + 0.2);
        d += du + rr(0.7, 2.2);
      }
      demarrer(b, t);
      hache.start(t);
      sif.start(t);
      return finir('cleChocs', n, s, d);
    };
    EV.cliquet = (t, bus, p) => {
      /* clé à cliquet : petits clics rapides, par séries (un mécanicien qui serre) */
      const n = [], s = [];
      const b = bruit('blanc');
      const hp = filtre('bandpass', rr(3500, 5000), 2, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      b.connect(hp);
      hp.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.45 }, p), n));
      n.push(g);
      s.push(b);
      let d = t;
      for (let k = 0; k < 2 + Math.floor(R() * 4); k++) {
        const nb = 5 + Math.floor(R() * 10), per = rr(0.045, 0.07);
        for (let i = 0; i < nb; i++) {
          frappe(g.gain, d + i * per, rr(0.5, 0.9), 0.004);
        }
        d += nb * per + rr(0.25, 0.6);
      }
      demarrer(b, t);
      return finir('cliquet', n, s, d);
    };
    EV.radioPolice = (t, bus, p) => {
      /* radio de police : souffle d'ouverture, voix nasillarde (bande étroite, saturée), souffle de fin */
      const n = [], s = [];
      const bp = filtre('bandpass', 1400, 1.1, n);
      const sat = ctx.createWaveShaper();
      const c = new Float32Array(256);
      for (let i = 0; i < 256; i++) {
        const x = i / 128 - 1;
        c[i] = Math.tanh(x * 3);
      }
      sat.curve = c;
      const g = sortie(bus, Object.assign({ rev: 0.25 }, p), n);
      bp.connect(sat);
      sat.connect(g);
      n.push(sat);
      const v = creerVoix(bp, n, s);
      const sq = bruit('blanc');
      const gq = ctx.createGain();
      gq.gain.value = 0;
      sq.connect(gq);
      gq.connect(bp);
      n.push(gq);
      s.push(sq);
      enveloppe(gq.gain, t, 0.005, 0.35, 0.09, 0.02);
      const fin = phrase(v, t + 0.15, rr(1.2, 3), rr(110, 150), 0.9);
      enveloppe(gq.gain, fin + 0.05, 0.005, 0.3, 0.12, 0.02);
      for (const x of s) {
        if (x.buffer) {
          demarrer(x, t);
        } else {
          x.start(t);
        }
      }
      return finir('radioPolice', n, s, fin + 0.3);
    };
    EV.portiere = (t, bus, p) => {
      /* portière qui claque : choc sourd + loquet */
      const n = [], s = [];
      const o = ctx.createOscillator();
      const b = bruit('blanc');
      const lp = filtre('lowpass', 1100, 0.7, n);
      const go = ctx.createGain();
      const gb = ctx.createGain();
      go.gain.value = 0;
      gb.gain.value = 0;
      o.connect(go);
      b.connect(lp);
      lp.connect(gb);
      const out = sortie(bus, Object.assign({ rev: 0.35 }, p), n);
      go.connect(out);
      gb.connect(out);
      n.push(go, gb);
      s.push(o, b);
      o.frequency.setValueAtTime(95, t);
      o.frequency.exponentialRampToValueAtTime(45, t + 0.15);
      frappe(go.gain, t, 0.9, 0.05);
      frappe(gb.gain, t, 0.5, 0.025);
      frappe(gb.gain, t + 0.06, 0.15, 0.01);
      o.start(t);
      demarrer(b, t);
      return finir('portiere', n, s, t + 0.6);
    };
    EV.scie = (t, bus, p) => {
      /* chantier : scie circulaire au loin (sifflement qui monte, coupe, redescend), très filtrée */
      const n = [], s = [];
      const o = ctx.createOscillator();
      o.type = 'sawtooth';
      const bp = filtre('bandpass', 1800, 2, n);
      const lp = filtre('lowpass', 2600, 0.7, n);
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(bp);
      bp.connect(lp);
      lp.connect(g);
      g.connect(sortie(bus, Object.assign({ rev: 0.3 }, p), n));
      n.push(g);
      s.push(o);
      const du = rr(1.5, 3.5);
      o.frequency.setValueAtTime(150, t);
      o.frequency.exponentialRampToValueAtTime(420, t + 0.6);
      o.frequency.setValueAtTime(420, t + 0.9);
      o.frequency.linearRampToValueAtTime(rr(330, 370), t + 1.1);
      o.frequency.setValueAtTime(380, t + du);
      o.frequency.exponentialRampToValueAtTime(90, t + du + 1.2);
      enveloppe(g.gain, t, 0.4, 0.25, du, 1);
      o.start(t);
      return finir('scie', n, s, t + du + 1.5);
    };

    /* ═══ 3.3 Couches continues ═══
       Chaque couche : {bus, rev (envoi de réverbération), creer() → {sortie (gain de la couche), noeuds, sources, moduler(t0, t1)}}.
       Le volume de la couche (sortie.gain) est réglé par le moteur selon les poids ; moduler() programme les dérives lentes. */
    const COUCHES = {};
    /* dérive aléatoire d'un paramètre : nouvelle valeur tous les `periode` s environ, glissée doucement */
    function derive(etat, param, t0, t1, bas, haut, periode) {
      if (etat.t == null) {
        etat.t = t0;
      }
      while (etat.t < t1) {
        param.setTargetAtTime(rr(bas, haut), Math.max(etat.t, t0), periode * 0.4);
        etat.t += periode * rr(0.6, 1.4);
      }
    }
    function nouvelleCouche() {
      return { sortie: ctx.createGain(), noeuds: [], sources: [], derives: [] };
    }
    COUCHES.air = {
      /* fond d'air extérieur : bruit rose doux, jamais de silence numérique */
      bus: 'ext', rev: 0,
      creer() {
        const c = nouvelleCouche();
        const lp = filtre('lowpass', 1200, 0.5, c.noeuds);
        const hp = filtre('highpass', 70, 0.5, c.noeuds);
        const gm = ctx.createGain();
        c.noeuds.push(gm);
        for (const v of [1, 0.913]) {
          const b = bruit('rose', v);
          b.connect(lp);
          c.sources.push(b);
        }
        lp.connect(hp);
        hp.connect(gm);
        gm.connect(c.sortie);
        const d1 = {}, d2 = {};
        c.moduler = (t0, t1) => {
          derive(d1, gm.gain, t0, t1, 0.12, 0.22, 4);
          derive(d2, lp.frequency, t0, t1, 800, 1600, 5);
        };
        return c;
      },
    };
    COUCHES.rumeur = {
      /* rumeur de la circulation de la ville : grave, qui enfle et retombe au rythme des feux */
      bus: 'ext', rev: 0.15,
      creer() {
        const c = nouvelleCouche();
        const lp = filtre('lowpass', 320, 0.6, c.noeuds);
        const pk = filtre('peaking', 110, 1, c.noeuds);
        pk.gain.value = 5;
        const gm = ctx.createGain();
        c.noeuds.push(gm);
        for (const v of [1, 0.871]) {
          const b = bruit('brun', v);
          b.connect(lp);
          c.sources.push(b);
        }
        const r = bruit('rose', 0.95);
        const lpr = filtre('lowpass', 900, 0.5, c.noeuds);
        const gr = ctx.createGain();
        gr.gain.value = 0.6;
        r.connect(lpr);
        lpr.connect(gr);
        gr.connect(gm);
        c.noeuds.push(gr);
        c.sources.push(r);
        lp.connect(pk);
        pk.connect(gm);
        gm.connect(c.sortie);
        const d1 = {}, d2 = {};
        c.moduler = (t0, t1) => {
          derive(d1, gm.gain, t0, t1, 0.55, 1, 3.5);
          derive(d2, lp.frequency, t0, t1, 240, 420, 4.5);
        };
        return c;
      },
    };
    COUCHES.feuillage = {
      /* vent dans les arbres : souffle large par rafales + bruissement aigu des feuilles qui suit les rafales */
      bus: 'ext', rev: 0,
      creer() {
        const c = nouvelleCouche();
        const bp = filtre('bandpass', 700, 0.6, c.noeuds);
        const hp = filtre('highpass', 3600, 0.6, c.noeuds);
        const gv = ctx.createGain();
        const gf = ctx.createGain();
        c.noeuds.push(gv, gf);
        const a = bruit('rose', 1), b = bruit('rose', 0.887);
        a.connect(bp);
        b.connect(hp);
        bp.connect(gv);
        hp.connect(gf);
        gv.connect(c.sortie);
        gf.connect(c.sortie);
        c.sources.push(a, b);
        const etat = { t: null };
        c.moduler = (t0, t1) => {
          if (etat.t == null) {
            etat.t = t0;
          }
          while (etat.t < t1) {
            const rafale = Math.pow(R(), 1.6);   /* surtout des souffles calmes, de temps en temps une rafale */
            const tt = Math.max(etat.t, t0), tc = rr(0.8, 2.2);
            gv.gain.setTargetAtTime(0.25 + 0.75 * rafale, tt, tc);
            gf.gain.setTargetAtTime(0.08 + 0.5 * rafale * rafale, tt + 0.2, tc);
            bp.frequency.setTargetAtTime(450 + 700 * rafale, tt, tc);
            etat.t += rr(1.5, 5);
          }
        };
        return c;
      },
    };
    COUCHES.flot = {
      /* flot de l'autoroute : souffle continu des pneus et grondement des camions */
      bus: 'ext', rev: 0,
      creer() {
        const c = nouvelleCouche();
        const bp = filtre('bandpass', 700, 0.5, c.noeuds);
        const lp = filtre('lowpass', 150, 0.7, c.noeuds);
        const gs = ctx.createGain();
        const gg = ctx.createGain();
        gg.gain.value = 0.8;
        c.noeuds.push(gs, gg);
        const a = bruit('rose', 1), b = bruit('brun', 0.93);
        a.connect(bp);
        b.connect(lp);
        bp.connect(gs);
        lp.connect(gg);
        gs.connect(c.sortie);
        gg.connect(c.sortie);
        c.sources.push(a, b);
        const d1 = {}, d2 = {};
        c.moduler = (t0, t1) => {
          derive(d1, gs.gain, t0, t1, 0.6, 1, 2.5);
          derive(d2, bp.frequency, t0, t1, 550, 950, 3);
        };
        return c;
      },
    };
    COUCHES.machines = {
      /* zone industrielle : grondement des machines, bourdonnement électrique (50 et 100 Hz), ventilation */
      bus: 'ext', rev: 0.25,
      creer() {
        const c = nouvelleCouche();
        const lp = filtre('lowpass', 140, 0.8, c.noeuds);
        const bp = filtre('bandpass', 520, 1.1, c.noeuds);
        const gv = ctx.createGain();
        gv.gain.value = 0.7;
        const gh = ctx.createGain();
        gh.gain.value = 0.05;
        c.noeuds.push(gv, gh);
        const a = bruit('brun', 1), b = bruit('rose', 0.91);
        a.connect(lp);
        b.connect(bp);
        lp.connect(c.sortie);
        bp.connect(gv);
        gv.connect(c.sortie);
        for (const [f, k] of [[50, 1], [100, 0.5], [150, 0.15]]) {
          const o = ctx.createOscillator();
          o.frequency.value = f;
          const g = ctx.createGain();
          g.gain.value = k;
          o.connect(g);
          g.connect(gh);
          c.noeuds.push(g);
          c.sources.push(o);
        }
        gh.connect(c.sortie);
        c.sources.push(a, b);
        const d1 = {}, d2 = {};
        c.moduler = (t0, t1) => {
          derive(d1, gv.gain, t0, t1, 0.5, 0.9, 6);
          derive(d2, bp.frequency, t0, t1, 420, 640, 8);
        };
        return c;
      },
    };
    COUCHES.grillons = {
      /* chœur de grillons lointains, la nuit : bruit étroit vers 4,7 kHz, battu ≈ 28 fois par seconde */
      bus: 'ext', rev: 0.2,
      creer() {
        const c = nouvelleCouche();
        const bp = filtre('bandpass', 4700, 14, c.noeuds);
        const am = ctx.createGain();
        am.gain.value = 0.5;
        const lfo = ctx.createOscillator();
        lfo.frequency.value = 28;
        const prof = ctx.createGain();
        prof.gain.value = 0.5;
        lfo.connect(prof);
        prof.connect(am.gain);
        const gm = ctx.createGain();
        c.noeuds.push(am, prof, gm);
        const b = bruit('rose', 1);
        b.connect(bp);
        bp.connect(am);
        am.connect(gm);
        gm.connect(c.sortie);
        c.sources.push(b, lfo);
        const d1 = {}, d2 = {};
        c.moduler = (t0, t1) => {
          derive(d1, gm.gain, t0, t1, 0.5, 1, 3);
          derive(d2, lfo.frequency, t0, t1, 24, 31, 7);
        };
        return c;
      },
    };
    COUCHES.local = {
      /* résonance d'un grand local (atelier, hall) : grondement sourd du bâtiment et souffle de l'air, envoyés dans la réverbération */
      bus: 'int', rev: 0.5,
      creer() {
        const c = nouvelleCouche();
        const lp = filtre('lowpass', 220, 0.6, c.noeuds);
        const bp = filtre('bandpass', 1800, 0.5, c.noeuds);
        const ga = ctx.createGain();
        ga.gain.value = 0.12;
        c.noeuds.push(ga);
        const a = bruit('brun', 1), b = bruit('rose', 0.93);
        a.connect(lp);
        b.connect(bp);
        lp.connect(c.sortie);
        bp.connect(ga);
        ga.connect(c.sortie);
        c.sources.push(a, b);
        const d1 = {};
        c.moduler = (t0, t1) => derive(d1, lp.frequency, t0, t1, 170, 280, 6);
        return c;
      },
    };
    COUCHES.frigo = {
      /* logement : ronronnement du réfrigérateur qui démarre et s'arrête, silence feutré de la pièce */
      bus: 'int', rev: 0.05,
      creer() {
        const c = nouvelleCouche();
        const gm = ctx.createGain();
        gm.gain.value = 0;
        c.noeuds.push(gm);
        for (const [f, k] of [[50, 0.5], [100, 0.35], [150, 0.12], [200, 0.05]]) {
          const o = ctx.createOscillator();
          o.frequency.value = f;
          const g = ctx.createGain();
          g.gain.value = k;
          o.connect(g);
          g.connect(gm);
          c.noeuds.push(g);
          c.sources.push(o);
        }
        gm.connect(c.sortie);
        const b = bruit('brun', 1);
        const lp = filtre('lowpass', 260, 0.5, c.noeuds);
        const gp = ctx.createGain();
        gp.gain.value = 0.12;
        b.connect(lp);
        lp.connect(gp);
        gp.connect(c.sortie);
        c.noeuds.push(gp);
        c.sources.push(b);
        const etat = { t: null, marche: R() < 0.5 };
        c.moduler = (t0, t1) => {
          if (etat.t == null) {
            etat.t = t0;
          }
          while (etat.t < t1) {
            const tt = Math.max(etat.t, t0);
            gm.gain.setTargetAtTime(etat.marche ? 0.16 : 0, tt, etat.marche ? 0.4 : 0.15);
            etat.t += etat.marche ? rr(25, 50) : rr(30, 70);
            etat.marche = !etat.marche;
          }
        };
        return c;
      },
    };

    /* ── musiques : instruments « en réserve » (oscillateurs permanents dont on programme les notes : aucun nœud créé par note) ── */
    function instrument(c, type, vers, niveau) {
      const o = ctx.createOscillator();
      o.type = type;
      const g = ctx.createGain();
      g.gain.value = 0;
      o.connect(g);
      g.connect(vers);
      c.noeuds.push(g);
      c.sources.push(o);
      return { o, g, niveau };
    }
    function note(ins, t, f, duree, decroit) {
      ins.o.frequency.setValueAtTime(f, t);
      ins.g.gain.setValueAtTime(0, t);
      ins.g.gain.linearRampToValueAtTime(ins.niveau, t + 0.008);
      ins.g.gain.setTargetAtTime(0, t + 0.01, decroit);
      ins.g.gain.setValueAtTime(0, t + duree);
    }
    const PROGRESSIONS = [[0, 7, 9, 5], [0, 5, 7, 5], [9, 5, 0, 7], [0, 9, 5, 7], [2, 7, 0, 0]];
    COUCHES.radio = {
      /* radio de l'atelier : chansons de variétés et animateur, par un petit haut-parleur (bande étroite, légère saturation) */
      bus: 'int', rev: 0.35,
      creer() {
        const c = nouvelleCouche();
        const hp = filtre('highpass', 320, 0.7, c.noeuds);
        const lp = filtre('lowpass', 3300, 0.9, c.noeuds);
        const pk = filtre('peaking', 1100, 1, c.noeuds);
        pk.gain.value = 5;
        const sat = ctx.createWaveShaper();
        const courbe = new Float32Array(256);
        for (let i = 0; i < 256; i++) {
          courbe[i] = Math.tanh((i / 128 - 1) * 1.8);
        }
        sat.curve = courbe;
        const entree = ctx.createGain();
        c.noeuds.push(sat, entree);
        entree.connect(hp);
        hp.connect(lp);
        lp.connect(pk);
        pk.connect(sat);
        sat.connect(c.sortie);
        const kick = instrument(c, 'sine', entree, 0.45);
        const basse = instrument(c, 'triangle', entree, 0.55);
        const accords = [0, 1, 2].map(() => instrument(c, 'sawtooth', entree, 0.09));
        const chant = instrument(c, 'square', entree, 0.06);
        const bc = bruit('blanc');
        const hph = filtre('highpass', 6500, 0.7, c.noeuds);
        const hat = ctx.createGain();
        hat.gain.value = 0;
        const bpc = filtre('bandpass', 1900, 0.8, c.noeuds);
        const caisse = ctx.createGain();
        caisse.gain.value = 0;
        bc.connect(hph);
        hph.connect(hat);
        hat.connect(entree);
        bc.connect(bpc);
        bpc.connect(caisse);
        caisse.connect(entree);
        c.noeuds.push(hat, caisse);
        c.sources.push(bc);
        const animateur = creerVoix(entree, c.noeuds, c.sources);
        const morceau = { t: null, mesure: 0, mesures: 0 };
        function nouveauMorceau() {
          morceau.tempo = rr(92, 124);
          morceau.ton = 55 + Math.floor(R() * 7);
          morceau.prog = choix(PROGRESSIONS);
          morceau.mesure = 0;
          morceau.mesures = 24 + 8 * Math.floor(R() * 3);
        }
        nouveauMorceau();
        function mesure(t) {
          const temps = 60 / morceau.tempo;
          const deg = morceau.prog[morceau.mesure % 4], racine = morceau.ton + deg, mineur = deg === 9 || deg === 2;
          for (const b of [0, 2]) {
            kick.o.frequency.setValueAtTime(120, t + b * temps);
            kick.o.frequency.exponentialRampToValueAtTime(45, t + b * temps + 0.12);
            frappe(kick.g.gain, t + b * temps, kick.niveau, 0.07);
            note(basse, t + b * temps, hz(racine - 24), temps * 1.8, 0.3);
          }
          for (const b of [1, 3]) {
            frappe(caisse.gain, t + b * temps, 0.5, 0.05);
          }
          for (let k = 0; k < 8; k++) {
            frappe(hat.gain, t + k * temps / 2, k % 2 ? 0.25 : 0.4, 0.015);
          }
          const intervalles = [0, mineur ? 3 : 4, 7];
          for (const b of [0.5, 1.5, 2.5, 3.5]) {
            accords.forEach((a, i) => note(a, t + b * temps, hz(racine + intervalles[i]), temps * 0.45, 0.07));
          }
          const gamme = [0, 2, 4, 7, 9];
          for (let k = 0; k < 8; k++) {
            if (R() < 0.45) {
              note(chant, t + k * temps / 2, hz(morceau.ton + 12 + choix(gamme)), temps * 0.45, 0.12);
            }
          }
          return 4 * temps;
        }
        c.moduler = (t0, t1) => {
          if (morceau.t == null) {
            morceau.t = t0;
          }
          while (morceau.t < t1) {
            if (morceau.mesure >= morceau.mesures) {
              /* entre deux chansons : l'animateur parle quelques secondes */
              const fin = phrase(animateur, morceau.t + 0.3, rr(4, 8), rr(105, 135), 0.4);
              morceau.t = fin + 0.5;
              nouveauMorceau();
              continue;
            }
            morceau.t += mesure(morceau.t);
            morceau.mesure++;
          }
        };
        return c;
      },
    };
    COUCHES.musique = {
      /* hall de concession : musique d'ambiance douce (accords tenus, piano électrique en arpèges, basse ronde), très réverbérée */
      bus: 'int', rev: 0.7,
      creer() {
        const c = nouvelleCouche();
        const lp = filtre('lowpass', 1800, 0.6, c.noeuds);
        lp.connect(c.sortie);
        const nappe = [0, 1, 2, 3].map(() => instrument(c, 'triangle', lp, 0.07));
        const piano = [0, 1].map(() => instrument(c, 'sine', lp, 0.16));
        const basse = instrument(c, 'sine', lp, 0.3);
        const mor = { t: null, k: 0 };
        const ACC = [[0, 4, 7, 11], [5, 9, 12, 16], [2, 5, 9, 12], [7, 11, 14, 17]];
        const ton = 50 + Math.floor(R() * 6);
        c.moduler = (t0, t1) => {
          if (mor.t == null) {
            mor.t = t0;
          }
          while (mor.t < t1) {
            const duree = rr(3.6, 4.4), acc = ACC[mor.k % 4], t = mor.t;
            nappe.forEach((ins, i) => {
              ins.o.frequency.setValueAtTime(hz(ton + acc[i]) * rr(0.997, 1.003), t);
              ins.g.gain.setTargetAtTime(ins.niveau, t, 0.6);
              ins.g.gain.setTargetAtTime(ins.niveau * 0.5, t + duree - 0.8, 0.4);
            });
            note(basse, t, hz(ton + acc[0] - 12), duree, 1.2);
            for (let k = 0; k < 6; k++) {
              if (R() < 0.7) {
                note(piano[k % 2], t + k * duree / 6, hz(ton + 12 + acc[Math.floor(R() * 4)]), duree / 3, 0.5);
              }
            }
            mor.t += duree;
            mor.k++;
          }
        };
        return c;
      },
    };
    /* sources ponctuelles continues (spatialisées) */
    COUCHES.eau = {
      /* fontaine : ruissellement (bruit filtré) + petites gouttes et bulles (glissés brefs vers l'aigu) */
      bus: 'src', rev: 0.15,
      creer() {
        const c = nouvelleCouche();
        const hp = filtre('highpass', 500, 0.5, c.noeuds);
        const pk = filtre('peaking', 2400, 0.8, c.noeuds);
        pk.gain.value = 6;
        const gr = ctx.createGain();
        gr.gain.value = 0.35;
        c.noeuds.push(gr);
        const b = bruit('rose', 1.2);
        b.connect(hp);
        hp.connect(pk);
        pk.connect(gr);
        gr.connect(c.sortie);
        c.sources.push(b);
        const gouttes = [0, 1].map(() => instrument(c, 'sine', c.sortie, 0.25));
        const etat = { t: null, k: 0 };
        c.moduler = (t0, t1) => {
          if (etat.t == null) {
            etat.t = t0;
          }
          while (etat.t < t1) {
            const ins = gouttes[etat.k++ % 2], f = rr(700, 2200), tt = Math.max(etat.t, t0);
            ins.o.frequency.setValueAtTime(f, tt);
            ins.o.frequency.exponentialRampToValueAtTime(f * rr(1.3, 1.8), tt + 0.04);
            frappe(ins.g.gain, tt, ins.niveau * rr(0.3, 1), 0.012);
            etat.t += rr(0.02, 0.12);
          }
        };
        return c;
      },
    };
    COUCHES.terrasse = {
      /* terrasse de café : murmure de plusieurs tables, tasses et cuillères */
      bus: 'src', rev: 0.25,
      creer() {
        const c = nouvelleCouche();
        const lp = filtre('lowpass', 2600, 0.6, c.noeuds);
        lp.connect(c.sortie);
        const voixs = [0, 1, 2].map(() => creerVoix(lp, c.noeuds, c.sources));
        const tasse = instrument(c, 'sine', c.sortie, 0.12);
        const etat = { t: [null, null, null], tt: null };
        c.moduler = (t0, t1) => {
          voixs.forEach((v, i) => {
            if (etat.t[i] == null) {
              etat.t[i] = t0 + rr(0, 2);
            }
            while (etat.t[i] < t1) {
              const f = R() < 0.5 ? rr(100, 140) : rr(180, 230);
              etat.t[i] = phrase(v, etat.t[i], rr(0.8, 2.4), f, rr(0.25, 0.45)) + rr(0.3, 2.5);
            }
          });
          if (etat.tt == null) {
            etat.tt = t0;
          }
          while (etat.tt < t1) {
            const f = rr(2400, 4800);
            tasse.o.frequency.setValueAtTime(f, etat.tt);
            frappe(tasse.g.gain, etat.tt, tasse.niveau * rr(0.4, 1), 0.05);
            etat.tt += rr(0.6, 4);
          }
        };
        return c;
      },
    };

    /* ── création et destruction des couches ── */
    function creerCouche(nom, t, vers, rev) {
      const def = COUCHES[nom];
      const c = def.creer();
      c.nom = nom;
      c.sortie.gain.value = 0;
      c.sortie.connect(vers || (def.bus === 'int' ? m.int : m.ext));
      if (def.rev && (rev == null || rev)) {
        const s = ctx.createGain();
        s.gain.value = def.rev;
        c.sortie.connect(s);
        s.connect(def.bus === 'int' ? m.rev : m.revExt);
        c.noeuds.push(s);
      }
      for (const s of c.sources) {
        if (s.buffer) {
          demarrer(s, t);
        } else {
          s.start(t);
        }
      }
      c.silence = 0;
      return c;
    }
    function detruireCouche(c, t) {
      for (const s of c.sources) {
        try { s.stop(t + 0.05); } catch (e) { /* déjà arrêtée */ }
      }
      const tous = c.noeuds.concat(c.sources, [c.sortie]);
      const s0 = c.sources[0];
      if (s0) {
        s0.onended = () => {
          for (const x of tous) {
            try { x.disconnect(); } catch (e) { /* rien */ }
          }
        };
      }
    }
    const tailleCouche = c => c.noeuds.length + c.sources.length + 1;

    /* ═══ 3.4 Qui joue où : volumes des couches et cadence des événements selon les poids ═══ */
    /* volume cible de chaque couche (E : résultat de l'analyse) */
    const W = (E, l) => E.poids[l] || 0;
    const ext = (E, l) => W(E, l);
    const VOLUMES = {
      air: E => 0.25 * (0.9 * ext(E, 'ville') + 1.1 * ext(E, 'pavillons') + 1.3 * ext(E, 'campagne') + 0.5 * ext(E, 'autoroute') +
        0.6 * ext(E, 'industrie') + 0.8 * ext(E, 'commissariat')) * (1 - 0.3 * E.nuit),
      rumeur: E => 0.13 * (ext(E, 'ville') + 0.7 * ext(E, 'commissariat') + 0.35 * ext(E, 'industrie') + 0.25 * ext(E, 'pavillons')) *
        (0.25 + 0.75 * E.trafic),
      feuillage: E => 0.3 * (ext(E, 'campagne') * (0.7 + 0.8 * E.vent) + 0.45 * ext(E, 'pavillons') + 0.1 * ext(E, 'ville')),
      flot: E => 0.34 * ext(E, 'autoroute') * (0.3 + 0.7 * E.trafic),
      machines: E => 0.19 * ext(E, 'industrie') * (0.45 + 0.55 * E.travail),
      grillons: E => 0.4 * E.nuit * (ext(E, 'campagne') + 0.8 * ext(E, 'pavillons') + 0.15 * ext(E, 'ville')),
      local: E => 0.045 * W(E, 'atelier') + 0.02 * W(E, 'concession') + 0.01 * W(E, 'logement'),
      radio: E => 0.11 * W(E, 'atelier'),
      musique: E => 0.15 * W(E, 'concession'),
      frigo: E => 0.06 * W(E, 'logement'),
    };
    /* événements : cadence par minute dans chaque lieu (poids 1), facteur selon l'heure, gain */
    const oiseaux = E => (1 - E.nuit) * (0.7 + 1.3 * E.aube);
    const EVENEMENTS = {
      voiture: { lieux: { ville: 7, pavillons: 1.4, industrie: 2, commissariat: 3, campagne: 0.3 }, heure: E => E.trafic, g: 0.9 },
      scooter: { lieux: { ville: 1.2, pavillons: 0.2 }, heure: E => E.trafic, g: 0.35 },
      voitureRapide: { lieux: { autoroute: 34 }, heure: E => 0.2 + 0.8 * E.trafic, g: 2.2 },
      camion: { lieux: { autoroute: 7, industrie: 1.5 }, heure: E => 0.4 + 0.6 * E.trafic, g: 1.8 },
      voitureRoute: { lieux: { campagne: 0.8 }, heure: E => E.trafic, g: 1 },
      klaxon: { lieux: { ville: 0.7, commissariat: 0.3 }, heure: E => E.trafic * (1 - 0.8 * E.nuit), g: 0.12 },
      pas: { lieux: { ville: 6, pavillons: 0.7, commissariat: 2, campagne: 0.15 }, heure: E => 1 - 0.75 * E.nuit, g: 0.33 },
      voix: { lieux: { ville: 5, pavillons: 0.6, commissariat: 1.5 }, heure: E => 1 - 0.7 * E.nuit, g: 0.3 },
      pigeon: { lieux: { ville: 2.2, industrie: 0.6, commissariat: 0.8 }, heure: E => 1 - E.nuit, g: 0.1 },
      moineau: { lieux: { ville: 4, pavillons: 5, campagne: 3 }, heure: oiseaux, g: 0.1 },
      pinson: { lieux: { pavillons: 4, campagne: 6, ville: 0.5 }, heure: oiseaux, g: 0.09 },
      merle: { lieux: { pavillons: 4, campagne: 4, ville: 1 }, heure: oiseaux, g: 0.1 },
      mesange: { lieux: { pavillons: 3, campagne: 4 }, heure: oiseaux, g: 0.07 },
      rougegorge: { lieux: { pavillons: 2, campagne: 3 }, heure: oiseaux, g: 0.07 },
      chien: { lieux: { pavillons: 0.8, campagne: 0.5, ville: 0.25 }, heure: E => 0.6 + 0.7 * E.nuit, g: 0.07 },
      tondeuse: { lieux: { pavillons: 0.35 }, heure: E => E.jardin, g: 0.05, seul: true },
      vache: { lieux: { campagne: 1.1 }, heure: E => 1 - 0.7 * E.nuit, g: 0.09 },
      tracteur: { lieux: { campagne: 0.35 }, heure: E => E.travail, g: 0.1, seul: true },
      grillon: { lieux: { pavillons: 9, campagne: 13, ville: 1 }, heure: E => E.nuit, g: 0.035 },
      hibou: { lieux: { campagne: 0.5, pavillons: 0.15 }, heure: E => E.nuit, g: 0.05 },
      presse: { lieux: { industrie: 1.5 }, heure: E => 0.25 + 0.75 * E.travail, g: 0.12 },
      metal: { lieux: { industrie: 4, atelier: 4 }, heure: E => 0.35 + 0.65 * E.travail, g: 0.05 },
      mouette: { lieux: { industrie: 3 }, heure: E => E.mer * (1 - 0.8 * E.nuit), g: 0.05 },
      compresseur: { lieux: { atelier: 1.1 }, heure: () => 1, g: 0.35, seul: true },
      cleChocs: { lieux: { atelier: 3.5 }, heure: () => 1, g: 0.4 },
      cliquet: { lieux: { atelier: 5 }, heure: () => 1, g: 0.3 },
      voixAtelier: { lieux: { atelier: 2.5 }, heure: () => 1, g: 0.25 },
      pasCarrelage: { lieux: { concession: 3 }, heure: () => 1, g: 0.08 },
      voixHall: { lieux: { concession: 1.6 }, heure: () => 1, g: 0.2 },
      voisin: { lieux: { logement: 0.5 }, heure: E => 1 - 0.6 * E.nuit, g: 0.2 },
      radioPolice: { lieux: { commissariat: 3 }, heure: () => 1, g: 0.12 },
      portiere: { lieux: { commissariat: 1, ville: 0.6, pavillons: 0.4 }, heure: E => 0.3 + 0.7 * E.trafic, g: 0.2 },
    };
    /* sources ponctuelles : couche continue et/ou événements (cadence par minute), heures d'activité */
    const SOURCES = {
      fontaine: { couche: 'eau', g: 0.7, rayon: 32 },
      terrasse: { couche: 'terrasse', g: 1.5, rayon: 26, heure: E => 1 - E.nuit },
      garage: { evts: { cleChocs: 2.5, cliquet: 3, metal: 2, compresseur: 0.5 }, g: 1.6, rayon: 45, heure: E => E.travail },
      chantier: { evts: { marteau: 5, scie: 1.2, metal: 1 }, g: 2.2, rayon: 80, heure: E => E.travail },
      commissariat: { evts: { radioPolice: 3, portiere: 0.6 }, g: 1.4, rayon: 40, heure: () => 1 },
    };

    /* ═══ 3.5 Une étape du moteur (appelée 4 fois par seconde en jeu ; en boucle pour un rendu hors ligne) ═══ */
    function compterNoeuds() {
      let n = m.noeudsFixes;
      for (const k in m.couches) {
        n += tailleCouche(m.couches[k]);
      }
      for (const e of m.evts) {
        n += e.n;
      }
      for (const k in m.sources) {
        n += 2 + (m.sources[k].couche ? tailleCouche(m.sources[k].couche) : 0);
      }
      return n;
    }
    m.compterNoeuds = compterNoeuds;
    function lancer(nom, t, bus, p) {
      if (m.evts.length >= MAX_EVENEMENTS || compterNoeuds() > MAX_NOEUDS - 24) {
        return false;
      }
      if (EVENEMENTS[nom] && EVENEMENTS[nom].seul && m.evts.some(e => e.nom === nom)) {
        return false;
      }
      EV[nom](t, bus, p);
      return true;
    }
    m.lancer = lancer;

    m.etape = (t, E) => {
      m.E = E;
      /* 1. les événements terminés quittent la liste */
      m.evts = m.evts.filter(e => e.fin > t);
      /* 2. étouffement de l'extérieur : à l'intérieur, au volant ; le vent de la vitesse couvre l'ambiance */
      let f = 16000;
      if (E.int > 0) {
        f = Math.exp(Math.log(16000) + (Math.log(420) - Math.log(16000)) * E.int);
      }
      if (E.auVolant) {
        f = Math.min(f, 700);
      }
      const masque = 1 / (1 + Math.pow((E.vitesse || 0) / 24, 2));
      const gExt = (1 - 0.6 * E.int) * (E.auVolant ? 0.55 : 1) * masque;
      m.extEtouffe.frequency.setTargetAtTime(f, t, 0.35);
      m.extGain.gain.setTargetAtTime(gExt, t, 0.35);
      m.int.gain.setTargetAtTime(masque, t, 0.35);
      m.revExt.gain.setTargetAtTime(gExt * (E.int > 0.5 ? 0.2 : 1), t, 0.35);
      m.etouffement = { frequence: Math.round(f), gain: +gExt.toFixed(3) };
      /* 3. couches : volume cible, création à la demande, destruction après 6 s de silence */
      for (const nom in VOLUMES) {
        const v = m.seul && m.seul !== nom ? 0 : Math.max(0, VOLUMES[nom](E));
        m.cible[nom] = v;
        let c = m.couches[nom];
        if (v > 0.0015 && !c && compterNoeuds() < MAX_NOEUDS - 30) {
          c = m.couches[nom] = creerCouche(nom, t);
        }
        if (!c) {
          continue;
        }
        c.sortie.gain.setTargetAtTime(v, t, FONDU);
        c.niveau = v;
        if (v <= 0.0015) {
          c.silence += PAS_ANALYSE;
          if (c.silence > 6) {
            detruireCouche(c, t);
            delete m.couches[nom];
            continue;
          }
        } else {
          c.silence = 0;
        }
        c.moduler(Math.max(t, m.tPlan), t + AVANCE);
      }
      /* 4. événements tirés au hasard dans la fenêtre [tPlan, t + AVANCE] */
      const t0 = Math.max(t, m.tPlan), t1 = t + AVANCE, dt = t1 - t0;
      if (dt > 0) {
        for (const nom in EVENEMENTS) {
          const d = EVENEMENTS[nom], h = d.heure(E);
          if (h <= 0 || (m.seul && m.seul !== nom)) {
            continue;
          }
          for (const lieu in d.lieux) {
            const w = W(E, lieu);
            if (w <= 0.01) {
              continue;
            }
            /* les sons d'un extérieur se font plus rares quand on est à l'intérieur (on les entend moins) */
            const k = INTERIEURS[lieu] ? 1 : 1 - 0.5 * E.int;
            const p = d.lieux[lieu] * w * h * k * dt / 60;
            if (R() < p) {
              lancer(nom, rr(t0, t1), INTERIEURS[lieu] ? 'int' : 'ext', { g: d.g * rr(0.6, 1.1) });
            }
          }
        }
      }
      /* 5. sources ponctuelles spatialisées */
      const voulues = {};
      for (const s of E.sources || []) {
        voulues[s.id] = s;
      }
      for (const id in m.sources) {
        const S = m.sources[id];
        if (!voulues[id]) {
          S.gain.gain.setTargetAtTime(0, t, 0.6);
          S.silence = (S.silence || 0) + PAS_ANALYSE;
          if (S.silence > 3) {
            if (S.couche) {
              detruireCouche(S.couche, t);
            }
            setTimeout(() => {
              try { S.panner.disconnect(); S.gain.disconnect(); } catch (e) { /* rien */ }
            }, 200);
            delete m.sources[id];
          }
        }
      }
      for (const id in voulues) {
        const s = voulues[id], def = SOURCES[s.type];
        if (m.seul && m.seul !== s.type) {
          continue;
        }
        let S = m.sources[id];
        const h = def.heure ? def.heure(E) : 1;
        if (!S) {
          if (h <= 0.02 || compterNoeuds() > MAX_NOEUDS - 40) {
            continue;
          }
          S = m.sources[id] = { type: s.type };
          S.panner = ctx.createPanner();
          S.panner.panningModel = 'equalpower';
          S.panner.distanceModel = 'inverse';
          S.panner.refDistance = 5;
          S.panner.rolloffFactor = 1.1;
          S.panner.maxDistance = 200;
          S.gain = ctx.createGain();
          S.gain.gain.value = 0;
          S.gain.connect(S.panner);
          S.panner.connect(m.ext);
          placer(S.panner, s.x, s.y || 1.5, s.z, t);
          if (def.couche) {
            S.couche = creerCouche(def.couche, t, S.gain, false);
            S.couche.sortie.gain.value = 1;
          }
        }
        S.silence = 0;
        S.gain.gain.setTargetAtTime(def.g * h, t, 0.8);
        if (S.couche) {
          S.couche.moduler(t0, t1);
        }
        if (def.evts && dt > 0) {
          for (const nom in def.evts) {
            if (R() < def.evts[nom] * h * dt / 60) {
              lancer(nom, rr(t0, t1), 'ext', { g: EVENEMENTS[nom] ? EVENEMENTS[nom].g : 0.1, vers: S.gain });
            }
          }
        }
      }
      m.tPlan = t1;
    };
    /* position d'un nœud dans l'espace (API récente ou ancienne) */
    function placer(nd, x, y, z, t) {
      if (nd.positionX) {
        nd.positionX.setTargetAtTime(x, t, 0.05);
        nd.positionY.setTargetAtTime(y, t, 0.05);
        nd.positionZ.setTargetAtTime(z, t, 0.05);
      } else if (nd.setPosition) {
        nd.setPosition(x, y, z);
      }
    }
    /* oreille du joueur : position et direction du regard */
    m.auditeur = (t, x, y, z, fx, fy, fz) => {
      const L = ctx.listener;
      if (L.positionX) {
        placer(L, x, y, z, t);
        L.forwardX.setTargetAtTime(fx, t, 0.05);
        L.forwardY.setTargetAtTime(fy, t, 0.05);
        L.forwardZ.setTargetAtTime(fz, t, 0.05);
        L.upX.value = 0;
        L.upY.value = 1;
        L.upZ.value = 0;
      } else if (L.setPosition) {
        L.setPosition(x, y, z);
        L.setOrientation(fx, fy, fz, 0, 1, 0);
      }
    };
    return m;
  }

  /* ═══════════ 4. Analyse du lieu (lit le monde du jeu) ═══════════ */
  const CARTE_REGIONS = { centre: 'ville', banlieue: 'pavillons', campagne: 'campagne', montagne: 'campagne', port: 'industrie' };

  /* routes rapides : points tous les 15 m rangés dans une grille de 100 m (construite une fois, au premier besoin) */
  let grilleRoutes = null;
  function routesRapides() {
    if (grilleRoutes) {
      return grilleRoutes;
    }
    grilleRoutes = new Map();
    if (typeof MWRN === 'undefined') {
      return grilleRoutes;
    }
    for (const e of MWRN.edges) {
      const classe = e.cls === 'autoroute' || e.cls === 'bretelle' ? 1 : e.cls === 'nationale' ? 2 : 0;
      if (!classe || !e.P || !e.P.pos) {
        continue;
      }
      for (let s = 0; s <= e.len; s += 15) {
        const q = e.P.pos(s, 0);
        const cle = Math.floor(q[0] / 100) + ',' + Math.floor(q[1] / 100);
        if (!grilleRoutes.has(cle)) {
          grilleRoutes.set(cle, []);
        }
        grilleRoutes.get(cle).push(q[0], q[1], classe);
      }
    }
    return grilleRoutes;
  }
  /* distances à l'autoroute et à la nationale la plus proches (au plus 300 m) */
  function distancesRoutes(x, z) {
    const g = routesRapides();
    let da = 300, dn = 300;
    const cx = Math.floor(x / 100), cz = Math.floor(z / 100);
    for (let i = -3; i <= 3; i++) {
      for (let j = -3; j <= 3; j++) {
        const l = g.get((cx + i) + ',' + (cz + j));
        if (!l) {
          continue;
        }
        for (let k = 0; k < l.length; k += 3) {
          const d = Math.hypot(l[k] - x, l[k + 1] - z);
          if (l[k + 2] === 1) {
            da = Math.min(da, d);
          } else {
            dn = Math.min(dn, d);
          }
        }
      }
    }
    return { da, dn };
  }

  /* sources ponctuelles du monde (fontaines, terrasses, portes de garage, chantier, commissariat), relues toutes les 10 s */
  let sourcesMonde = [];
  let sourcesLues = -99;
  function listerSources(maintenant) {
    if (maintenant - sourcesLues < 10) {
      return sourcesMonde;
    }
    sourcesLues = maintenant;
    const l = [];
    if (typeof MW !== 'undefined' && MW.zones) {
      for (const z of MW.zones) {
        if (z.type === 'garage' && z.interior && z.door) {
          l.push({ id: 'garage-' + z.id, type: 'garage', x: z.door.x, z: z.door.z, y: 1.8, zone: z.id });
        }
      }
      const terrain = MW.zone && MW.zone('terrain');
      if (terrain) {
        l.push({ id: 'chantier', type: 'chantier', x: terrain.x, z: terrain.z, y: 1.5 });
      }
    }
    if (typeof MWRD !== 'undefined' && MWRD.hameaux) {
      for (const H of MWRD.hameaux) {
        if (!H.edge) {
          continue;
        }
        const q = H.edge.P.pos(H.place, H.edge.c.half + 12);
        l.push({ id: 'fontaine-' + H.id, type: 'fontaine', x: q[0], z: q[1], y: 1 });
        const c = H.edge.P.pos(H.place - 10, H.edge.c.half + 9);
        l.push({ id: 'cafe-' + H.id, type: 'terrasse', x: c[0], z: c[1], y: 1.2 });
      }
    }
    if (typeof MWD !== 'undefined' && MWD.terrasses) {
      MWD.terrasses.forEach((q, i) => l.push({ id: 'terrasse-' + i, type: 'terrasse', x: q.x, z: q.z, y: 1.2 }));
    }
    if (typeof MWPOLIA !== 'undefined' && MWPOLIA.commissariat) {
      const c = MWPOLIA.commissariat;
      l.push({ id: 'commissariat', type: 'commissariat', x: c.x, z: c.z, y: 2 });
    }
    sourcesMonde = l;
    return l;
  }

  /* profondeur d'un point dans un rectangle (positive dedans, négative dehors) */
  const profondeur = (x, z, x0, z0, x1, z1) => Math.min(x - x0, x1 - x, z - z0, z1 - z);

  /* intérieurs : garages, halls de concession, logements, usines → {lieu, w} */
  function interieur(x, z) {
    let best = { lieu: null, w: 0 };
    const prendre = (lieu, w) => {
      if (w > best.w) {
        best = { lieu, w };
      }
    };
    try {
      if (typeof MWL !== 'undefined' && MWL.inside && MWL.inside()) {
        return { lieu: 'logement', w: 1 };
      }
      if (typeof MWU !== 'undefined' && MWU.inside && MWU.inside()) {
        return { lieu: 'atelier', w: 1 };
      }
    } catch (e) { /* module absent */ }
    if (typeof MW !== 'undefined' && MW.zones) {
      for (const zn of MW.zones) {
        if (zn.type !== 'garage' || !zn.interior) {
          continue;
        }
        if (Math.abs(x - zn.x) > zn.w / 2 + 3 || Math.abs(z - zn.z) > zn.d / 2 + 3) {
          continue;
        }
        const p = profondeur(x, z, zn.x - zn.w / 2, zn.z - zn.d / 2, zn.x + zn.w / 2, zn.z + zn.d / 2);
        prendre('atelier', lisse(-1.5, 2.5, p));
      }
    }
    if (typeof MWK !== 'undefined' && MWK.LOTS) {
      for (const L of MWK.LOTS) {
        if (!L.R || !L.P || !L.box) {
          continue;
        }
        if (x < L.box[0] - 4 || x > L.box[2] + 4 || z < L.box[1] - 4 || z > L.box[3] + 4) {
          continue;
        }
        /* repère local du terrain (inverse de MWK : origine au bord de la rue) */
        const dx = x - L.R.fx, dz = z - L.R.fz;
        const lx = dx * L.R.C - dz * L.R.S, lz = dx * L.R.S + dz * L.R.C;
        const P = L.P;
        const r = P.sx0 != null ? [P.sx0, P.zb0, P.sx1, P.zb1] : [P.bx0, P.bz0, P.bx1, P.bz1];
        prendre('concession', lisse(-2, 2, profondeur(lx, lz, r[0], r[1], r[2], r[3])));
      }
    }
    return best;
  }

  /* l'heure : nuit (0..1), aube (chœur des oiseaux), trafic, heures de travail, jardinage */
  function horaires(h) {
    const nuit = Math.max(lisse(19.5, 21.5, h), 1 - lisse(5, 6.8, h));
    const aube = lisse(5.3, 6.5, h) * (1 - lisse(7.5, 9, h)) + 0.5 * lisse(18.5, 19.5, h) * (1 - lisse(20.3, 21.3, h));
    /* trafic : creux de nuit, pointes du matin et du soir */
    const pointe = Math.exp(-Math.pow((h - 8.2) / 1.2, 2)) + Math.exp(-Math.pow((h - 17.8) / 1.5, 2));
    const jour = lisse(5.5, 8, h) * (1 - lisse(20, 23.5, h));
    const trafic = clamp(0.2 + 0.6 * jour + 0.25 * pointe, 0, 1);
    const travail = lisse(7.5, 8.2, h) * (1 - lisse(18.5, 19.3, h));
    const jardin = lisse(9, 9.8, h) * (1 - lisse(18.5, 19.5, h));
    return { nuit, aube, trafic, travail, jardin };
  }

  function analyser(x, z, o) {
    o = o || {};
    const h = o.heure != null ? o.heure : (typeof MW !== 'undefined' && MW.hourF ? MW.hourF() : 12);
    const E = Object.assign({ poids: {}, int: 0, vent: 0, mer: 0, auVolant: !!o.auVolant, vitesse: o.vitesse || 0, sources: [] }, horaires(h));
    const P = E.poids;
    for (const l of LIEUX) {
      P[l] = 0;
    }
    /* 1. régions : poids selon la profondeur dans la boîte (fondu sur 60 m de part et d'autre du bord) */
    let somme = 0;
    if (typeof MWR !== 'undefined') {
      for (const r of MWR.regions) {
        const lieu = CARTE_REGIONS[r.id];
        if (!lieu) {
          continue;
        }
        const w = lisse(-60, 60, profondeur(x, z, r.box[0], r.box[1], r.box[2], r.box[3]));
        if (w > 0) {
          P[lieu] += w;
          somme += w;
          if (r.id === 'montagne') {
            E.vent = Math.max(E.vent, w);
          }
          if (r.id === 'port') {
            E.mer = Math.max(E.mer, w);
          }
        }
      }
      /* entre les régions : la campagne */
      if (somme < 1) {
        P.campagne += 1 - somme;
      }
    } else {
      P.ville = 1;
    }
    /* 2. hameaux traversés par les nationales : village de campagne */
    if (typeof MWRD !== 'undefined' && MWRD.hameaux) {
      for (const H of MWRD.hameaux) {
        if (!H.box) {
          continue;
        }
        const w = lisse(-30, 20, profondeur(x, z, H.box[0], H.box[1], H.box[2], H.box[3]));
        if (w > 0) {
          P.pavillons += 0.5 * w * P.campagne;
          P.campagne *= 1 - 0.4 * w;
        }
      }
    }
    /* 3. usines de la ville : un peu d'industrie autour */
    if (typeof MW !== 'undefined' && MW.zones) {
      for (const zn of MW.zones) {
        if (zn.type !== 'usine' || zn.region) {
          continue;
        }
        const p = profondeur(x, z, zn.x - zn.w / 2, zn.z - zn.d / 2, zn.x + zn.w / 2, zn.z + zn.d / 2);
        const w = 0.8 * lisse(-70, -15, p);
        if (w > P.industrie) {
          const k = (1 - w) / Math.max(1e-6, 1 - P.industrie);
          for (const l of ['ville', 'pavillons', 'campagne']) {
            P[l] *= k;
          }
          P.industrie = w;
        }
      }
    }
    /* 4. abords du commissariat */
    if (typeof MWPOLIA !== 'undefined' && MWPOLIA.commissariat) {
      const c = MWPOLIA.commissariat;
      const w = 0.7 * lisse(55, 15, Math.hypot(x - c.x, z - c.z));
      if (w > 0) {
        for (const l of ['ville', 'pavillons', 'campagne', 'industrie']) {
          P[l] *= 1 - w;
        }
        P.commissariat = w;
      }
    }
    /* 5. autoroute (et nationales, à moitié) : le flot couvre le reste */
    const dr = distancesRoutes(x, z);
    const wa = Math.max(1 - lisse(30, 230, dr.da), 0.45 * (1 - lisse(12, 110, dr.dn)));
    if (wa > 0) {
      for (const l of ['ville', 'pavillons', 'campagne', 'industrie', 'commissariat']) {
        P[l] *= 1 - 0.65 * wa;
      }
      P.autoroute = wa;
    }
    E.distances = { autoroute: Math.round(dr.da), nationale: Math.round(dr.dn) };
    /* 6. intérieurs */
    const I = interieur(x, z);
    if (I.lieu) {
      P[I.lieu] = I.w;
      E.int = I.w;
    }
    /* 7. lieu dominant (ce qu'on entend le plus) */
    let dom = null, max = -1;
    for (const l of LIEUX) {
      const w = INTERIEURS[l] ? P[l] : P[l] * (1 - 0.85 * E.int);
      if (w > max) {
        max = w;
        dom = l;
      }
    }
    E.dominant = dom;
    /* 8. sources ponctuelles proches (les plus proches d'abord, au plus MAX_SOURCES) */
    const proches = [];
    for (const s of listerSources(performance.now() / 1000)) {
      const d = Math.hypot(s.x - x, s.z - z);
      const rayon = s.type === 'garage' ? 45 : s.type === 'chantier' ? 80 : s.type === 'commissariat' ? 40 : 30;
      if (d < rayon && !(s.type === 'garage' && E.int > 0.5)) {
        proches.push(Object.assign({ d }, s));
      }
    }
    proches.sort((a, b) => a.d - b.d);
    E.sources = proches.slice(0, MAX_SOURCES);
    return E;
  }
  api.analyser = (x, z, o) => {
    const E = analyser(x, z, o);
    const P = {};
    for (const l of LIEUX) {
      P[l] = +E.poids[l].toFixed(3);
    }
    return Object.assign({}, E, { poids: P, sources: E.sources.map(s => ({ id: s.id, type: s.type, x: s.x, z: s.z, d: +s.d.toFixed(1) })) });
  };

  /* ═══════════ 5. En jeu : contexte audio, geste du joueur, onglet caché, volume ═══════════ */
  let ctx = null, M = null, geste = false, cumulAnalyse = 0, cumulOreille = 0, dernierE = null;
  let aPreparer = ['blanc', 'rose', 'brun'];
  const cout = { max: 0, moyen: 0, n: 0 };
  let nbAnalyses = 0;
  const dir = { x: 0, y: 0, z: -1 };

  function volumeFinal() {
    const general = typeof MWSON !== 'undefined' && MWSON.volume ? MWSON.volume() : 0.55;
    return general * niveau * (MW.paused ? 0.4 : 1);
  }
  function doitJouer() {
    return geste && niveau > 0 && !document.hidden && typeof MW !== 'undefined' && MW.isOpen && MW.isOpen();
  }
  function demarrer() {
    if (M) {
      return true;
    }
    try {
      const Contexte = window.AudioContext || window.webkitAudioContext;
      if (!Contexte) {
        return false;
      }
      /* 24 kHz suffisent pour des ambiances (aigus jusqu'à 12 kHz) et divisent par deux le calcul du fil audio */
      try {
        ctx = new Contexte({ latencyHint: 'playback', sampleRate: 24000 });
      } catch (e) {
        ctx = new Contexte({ latencyHint: 'playback' });
      }
      M = creerMoteur(ctx);
      M.maitre.gain.value = 0;
      M.tPlan = ctx.currentTime;
      return true;
    } catch (e) {
      ctx = null;
      M = null;
      return false;
    }
  }
  function mettreEnVeille() {
    if (ctx && ctx.state === 'running') {
      ctx.suspend().catch(() => {});
    }
  }
  /* geste du joueur (clic, touche, doigt) : le navigateur autorise alors le son */
  function surGeste() {
    geste = true;
    if (ctx && ctx.state === 'suspended' && doitJouer()) {
      ctx.resume().catch(() => {});
    }
  }
  for (const ev of ['pointerdown', 'keydown', 'touchend']) {
    window.addEventListener(ev, surGeste, { capture: true, passive: true });
  }
  document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
      mettreEnVeille();
    } else if (ctx && doitJouer()) {
      ctx.resume().catch(() => {});
    }
  });

  function etatJeu() {
    const P = MW.player();
    const voiture = P.inCar && MW.playerCar ? MW.playerCar() : null;
    const E = analyser(P.x, P.z, { auVolant: !!P.inCar, vitesse: voiture ? Math.abs(voiture.speed || 0) : 0 });
    E.x = P.x;
    E.z = P.z;
    E.minute = MW.S ? MW.S.min : 0;
    return E;
  }

  MW.on('tick', (dt) => {
    if (!doitJouer()) {
      if (ctx && ctx.state === 'running') {
        mettreEnVeille();
      }
      return;
    }
    if (!M && !demarrer()) {
      return;
    }
    /* l'analyse du lieu se fait même quand le son n'a pas encore repris : l'état reste juste (tests, reprise) */
    cumulAnalyse += dt;
    const analyse = cumulAnalyse >= PAS_ANALYSE || !dernierE;
    if (analyse) {
      cumulAnalyse = 0;
      dernierE = etatJeu();
      nbAnalyses++;
    }
    if (ctx.state === 'suspended') {
      ctx.resume().catch(() => {});
      return;
    }
    if (aPreparer.length) {
      M.preparer(aPreparer.shift());   /* un tampon de bruit par image avant le premier son */
      return;
    }
    const debut = performance.now();
    const t = ctx.currentTime;
    cumulOreille += dt;
    /* oreille : 10 fois par seconde (seulement si des sources spatialisées jouent) */
    if (cumulOreille >= PAS_AUDITEUR && Object.keys(M.sources).length) {
      cumulOreille = 0;
      const c = MW.cam;
      if (c && c.matrixWorld) {
        const e = c.matrixWorld.elements;
        dir.x = -e[8];
        dir.y = -e[9];
        dir.z = -e[10];
        M.auditeur(t, e[12], e[13], e[14], dir.x, dir.y, dir.z);
      }
    }
    if (!analyse) {
      return;
    }
    M.maitre.gain.setTargetAtTime(volumeFinal(), t, 0.3);
    M.etape(t, dernierE);
    const duree = performance.now() - debut;
    cout.max = Math.max(cout.max, duree);
    cout.moyen += (duree - cout.moyen) / Math.min(++cout.n, 50);
  });
  MW.on('close', () => mettreEnVeille());

  /* ═══════════ 6. Réglages : curseurs du menu ═══════════ */
  api.niveau = function (v) {
    if (v == null) {
      return niveau;
    }
    niveau = clamp(+v || 0, 0, 1);
    try {
      localStorage.setItem(CLE_NIVEAU, String(niveau));
    } catch (e) { /* rien */ }
    if (M && ctx) {
      M.maitre.gain.setTargetAtTime(volumeFinal(), ctx.currentTime, 0.1);
    }
    return niveau;
  };
  const pourcent = v => Math.round(v * 100) + ' %';
  api.htmlReglages = () => {
    const general = typeof MWSON !== 'undefined' ? MWSON.volume() : 0.55;
    const curseur = (id, libelle, v) => `<label class="mw-son-l"><span>${libelle}</span>` +
      `<input type="range" min="0" max="100" step="5" value="${Math.round(v * 100)}" data-son="${id}" aria-label="${libelle}">` +
      `<output data-son-val="${id}">${pourcent(v)}</output></label>`;
    return `<fieldset class="mw-son"><legend>Son</legend>${curseur('general', 'Volume général', general)}` +
      `${curseur('ambiance', 'Ambiance', niveau)}</fieldset>`;
  };
  api.brancherReglages = (racine) => {
    if (!racine) {
      return;
    }
    for (const el of racine.querySelectorAll('input[data-son]')) {
      el.addEventListener('input', () => {
        const v = (+el.value || 0) / 100;
        if (el.dataset.son === 'general' && typeof MWSON !== 'undefined') {
          MWSON.volume(v);
        } else if (el.dataset.son === 'ambiance') {
          api.niveau(v);
        }
        if (M && ctx) {
          M.maitre.gain.setTargetAtTime(volumeFinal(), ctx.currentTime, 0.1);
        }
        const o = racine.querySelector(`[data-son-val="${el.dataset.son}"]`);
        if (o) {
          o.textContent = pourcent(v);
        }
      });
    }
  };

  /* ═══════════ 7. État (tests) ═══════════ */
  api.etat = () => {
    const E = dernierE;
    const couches = {}, gains = {};
    if (M) {
      for (const k in M.couches) {
        couches[k] = +(M.couches[k].niveau || 0).toFixed(4);
        gains[k] = +M.couches[k].sortie.gain.value.toFixed(4);
      }
    }
    const P = {};
    if (E) {
      for (const l of LIEUX) {
        P[l] = +E.poids[l].toFixed(3);
      }
    }
    return {
      actif: !!(M && ctx && ctx.state === 'running'),
      contexte: ctx ? ctx.state : 'aucun',
      volume: M ? +M.maitre.gain.value.toFixed(3) : 0,
      volumeVoulu: +(typeof MW !== 'undefined' && MW.S ? volumeFinal() : 0).toFixed(3),
      niveau,
      dominant: E ? E.dominant : null,
      poids: P,
      int: E ? +E.int.toFixed(3) : 0,
      nuit: E ? +E.nuit.toFixed(3) : 0,
      trafic: E ? +E.trafic.toFixed(3) : 0,
      temps: ctx ? +ctx.currentTime.toFixed(3) : 0,
      analyses: nbAnalyses,
      analyseA: E ? { x: Math.round(E.x), z: Math.round(E.z), minute: E.minute } : null,
      /* dernière étape du moteur (volumes des couches, étouffement) : position et heure de l'analyse qu'elle a appliquée */
      etapeA: M && M.E && M.E.x != null ? { x: Math.round(M.E.x), z: Math.round(M.E.z), minute: M.E.minute } : null,
      couches,
      gains,
      coutMs: { max: +cout.max.toFixed(2), moyen: +cout.moyen.toFixed(3) },
      cibles: M ? Object.assign({}, M.cible) : {},
      evenements: M ? M.evts.map(e => e.nom) : [],
      noeuds: M ? M.compterNoeuds() : 0,
      sources: M ? Object.keys(M.sources) : [],
      etouffement: M && M.etouffement ? Object.assign({}, M.etouffement) : { frequence: 16000, gain: 1 },
    };
  };

  /* ═══════════ 8. Rendu hors ligne (extraits .wav) ═══════════ */
  /* état simulé d'un lieu type (sans le monde du jeu) */
  function etatType(lieu, o, k) {
    const E = Object.assign({ poids: {}, int: 0, vent: 0, mer: 0, auVolant: !!o.auVolant, vitesse: o.vitesse || 0, sources: [] },
      horaires(o.nuit ? 23 : (o.heure != null ? o.heure : 10.5)));
    for (const l of LIEUX) {
      E.poids[l] = 0;
    }
    if (lieu === 'fondu') {
      /* de la ville à la campagne en traversant les pavillons */
      E.poids.ville = 1 - lisse(0.15, 0.6, k);
      E.poids.pavillons = lisse(0.15, 0.5, k) * (1 - lisse(0.55, 0.9, k));
      E.poids.campagne = lisse(0.5, 0.9, k);
    } else {
      E.poids[lieu] = 1;
    }
    if (INTERIEURS[lieu]) {
      E.int = 1;
      E.poids.ville = 0.6;   /* la rue, étouffée, derrière les murs */
    }
    if (lieu === 'industrie') {
      E.mer = 1;
    }
    /* quelques sources ponctuelles typiques, placées autour de l'oreille (immobile, regard vers −z) */
    if (lieu === 'ville') {
      E.sources = [{ id: 'terrasse-0', type: 'terrasse', x: 9, y: 1.2, z: -6 }];
    } else if (lieu === 'campagne' && !o.nuit) {
      E.sources = [{ id: 'fontaine-0', type: 'fontaine', x: -7, y: 1, z: -9 }];
    } else if (lieu === 'commissariat') {
      E.sources = [{ id: 'commissariat', type: 'commissariat', x: 6, y: 2, z: -14 }];
    } else if (lieu === 'industrie') {
      E.sources = [{ id: 'chantier', type: 'chantier', x: -30, y: 1.5, z: -40 }];
    }
    return E;
  }
  function wavBase64(buf) {
    const n = buf.length, c = buf.numberOfChannels, octets = 44 + n * c * 2;
    const ab = new ArrayBuffer(octets), v = new DataView(ab);
    const ecrire = (p, s) => {
      for (let i = 0; i < s.length; i++) {
        v.setUint8(p + i, s.charCodeAt(i));
      }
    };
    ecrire(0, 'RIFF');
    v.setUint32(4, octets - 8, true);
    ecrire(8, 'WAVEfmt ');
    v.setUint32(16, 16, true);
    v.setUint16(20, 1, true);
    v.setUint16(22, c, true);
    v.setUint32(24, buf.sampleRate, true);
    v.setUint32(28, buf.sampleRate * c * 2, true);
    v.setUint16(32, c * 2, true);
    v.setUint16(34, 16, true);
    ecrire(36, 'data');
    v.setUint32(40, n * c * 2, true);
    const canaux = [];
    for (let k = 0; k < c; k++) {
      canaux.push(buf.getChannelData(k));
    }
    let p = 44;
    for (let i = 0; i < n; i++) {
      for (let k = 0; k < c; k++) {
        v.setInt16(p, Math.round(clamp(canaux[k][i], -1, 1) * 32767), true);
        p += 2;
      }
    }
    const u8 = new Uint8Array(ab);
    let s = '';
    for (let i = 0; i < u8.length; i += 0x8000) {
      s += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000));
    }
    return btoa(s);
  }
  api.enregistrer = async (o) => {
    o = o || {};
    const secondes = o.secondes || 20, sr = 44100;
    const Hors = window.OfflineAudioContext || window.webkitOfflineAudioContext;
    const oc = new Hors(2, Math.round(sr * secondes), sr);
    const moteur = creerMoteur(oc, graine(o.graine || 7));
    moteur.seul = o.seul || null;
    moteur.maitre.gain.value = o.volume != null ? o.volume : 1;
    moteur.auditeur(0, 0, 1.7, 0, 0, 0, -1);
    let maxNoeuds = 0, maxEvts = 0;
    for (let t = 0; t < secondes; t += PAS_ANALYSE) {
      moteur.etape(t, etatType(o.lieu || 'ville', o, t / secondes));
      maxNoeuds = Math.max(maxNoeuds, moteur.compterNoeuds());
      maxEvts = Math.max(maxEvts, moteur.evts.length);
    }
    const buf = await oc.startRendering();
    let somme = 0, crete = 0;
    for (let k = 0; k < buf.numberOfChannels; k++) {
      const d = buf.getChannelData(k);
      for (let i = 0; i < d.length; i++) {
        somme += d[i] * d[i];
        crete = Math.max(crete, Math.abs(d[i]));
      }
    }
    const rms = Math.sqrt(somme / (buf.length * buf.numberOfChannels));
    return { wav: wavBase64(buf), secondes, rms: +rms.toFixed(5), crete: +crete.toFixed(4), maxNoeuds, maxEvts };
  };

  return api;
})();
window.__mwamb = MWAMB;
