'use strict';
/* ───────────── Mode « Mécanicien » — PHYSIQUE DE CONDUITE de la voiture du joueur ─────────────
   Modèle « bicyclette » à deux essieux, simple mais fidèle dans ses effets, réglé comme un jeu de course arcade-simulation
   (permissif mais crédible) :
     · force motrice réelle : moteur, boîte et embrayage de js/40m (MWGMP) ; 0 à 100 km/h et vitesse maxi proches des chiffres
       constructeur ; plus de vitesse plafonnée par le jeu (seuls les limiteurs constructeur et le mode dégradé d'une panne) ;
     · inertie : la voiture garde sa vitesse, sa dérive et sa rotation d'une image à l'autre ; les pièces qui tournent
       (moteur sur les petits rapports, roues) s'ajoutent à la masse en ligne droite ;
     · adhérence : chaque essieu transmet une force latérale qui sature (tanh) selon l'adhérence des pneus (largeur des pneus de série,
       pneus de js/58) ; le cercle d'adhérence est respecté (freiner ou accélérer fort réduit la force latérale disponible) ;
       en ligne droite, les pneus transmettent un peu plus (motricité) ; l'appui des ailerons charge les pneus à haute vitesse ;
     · transfert de charge : au freinage l'avant s'alourdit, à l'accélération l'arrière ; en virage, la charge latérale
       réduit un peu l'adhérence totale ;
     · freinage : couple réparti sur les essieux, limité par l'adhérence (pas de blocage) ;
     · braquage : au clavier, le volant tourne progressivement (et revient vite) ; angle limité à haute vitesse ;
     · frein à main : l'essieu arrière perd l'essentiel de son adhérence (dérive) ;
     · chocs : la caisse est un rectangle (longueur × largeur du modèle) approché par trois cercles contre les murs ; rebond doux
       (restitution 0,2) ; contre les autres véhicules (circulation, police, voiture en panne), choc entre deux rectangles orientés :
       impulsion répartie selon les masses, rotation si le choc est décentré, glissade freinée de la voiture percutée.

   Conventions (repère de js/40) : x vers l'est, z vers le sud ; le cap `ry` est l'angle de l'avant (sin ry, cos ry) ;
   la gauche de la voiture est (cos ry, −sin ry). `u` = vitesse vers l'avant (m/s), `w` = vitesse latérale vers la gauche (m/s),
   `r` = vitesse de rotation du cap (rad/s, positive vers la gauche). Le braquage est positif vers la gauche.

   ═══ API `MWPHYS` (aussi `window.__mwphys`) ═══
   MWPHYS.spec(userData, drv)          gabarit physique d'une voiture : userData = celui de MW.carMesh ({L, W, H, WB, mdl, kind}),
                                        drv = réglages de MW.drv (js/58, tuning) : {vm (limiteur, m/s ; 0 = constructeur), acc, brk, turn, eng}
                                        et, si présents, {mass (kg), ch, nm, grip (adhérence des pneus, 1 = série), trac (autobloquant),
                                        gc (garde au sol en cm), demul (rapports), trainee, appui, libre (bridage supprimé),
                                        degrade (mode dégradé d'une panne : {eng, vm (m/s), grip, brk} multiplicateurs, js/63b)}
                                        → {m (kg), puissance (W), gmp (groupe js/40m), L, W, WB, a, b, Iz, h, vm, brk, mu, appui, traction, lsd, …}
   MWPHYS.specModele(id, drv)          même chose pour un modèle du catalogue MWCARS, sans voiture construite
   MWPHYS.state(x, z, ry)              état initial {x, z, ry, u, w, r, steer, volant, ax, ay, slip, gmp:{rapport, rpm, passage}}
   MWPHYS.step(s, p, entree, dt)       fait avancer l'état de dt secondes ; entree = {gaz (−1..1), volant (−1..1, droite positive),
                                        frein (frein à main, vrai/faux), aides (vrai par défaut)} ; s.slip (0..1+) = glissement des pneus
                                        à la limite. Aides à la conduite (désactivables dans le menu du jeu) : anti-patinage (l'essieu moteur
                                        ne reçoit que l'adhérence que le virage demandé lui laisse : on accélère en courbe, jamais de blocage),
                                        correcteur de trajectoire (un couple de lacet ramène la voiture vers la trajectoire voulue) et freinage
                                        stable en ligne droite (ABS). Sans aides, la propulsion survire à la limite et se rattrape au
                                        contre-braquage.
   MWPHYS.performances(p)              {t100, t50 (s), vmax (km/h)} mesurés en ligne droite (fiches de js/42d, banc de js/58, tests)
   MWPHYS.cercles(s, p)                3 cercles {x, z} de rayon p.W / 2 qui recouvrent le rectangle de la caisse
   MWPHYS.collisions(s, p, pousser)    repousse la voiture hors des obstacles fixes ; pousser(x, z, r) → {x, z, hit} (comme pushOut de js/40) ;
                                        applique le rebond ; renvoie {hit, vitesse (vitesse d'approche de l'impact le plus fort)}
   MWPHYS.ajouterVehicules(f)          inscrit des véhicules poussables : f = {liste(), decrire(v, d), apres(v, choc)} (voir la section
                                        « Chocs entre véhicules ») ; MWPHYS.retirerVehicules(f) ; MWPHYS.nombreFournisseurs()
   MWPHYS.chocsVehicules(s, p)         chocs de la voiture du joueur contre tous les véhicules inscrits (js/40, avant les murs) → vitesse d'impact
   MWPHYS.avancerChoc(v, dt, absolu)   fait vivre l'écart de choc v.choc d'un véhicule poussé (glissade, rotation, retour sur la voie) ;
                                        renvoie vrai tant que son conducteur doit rester arrêté (plus de 30 s après un choc fort)
   MWPHYS.pousser(v, choc, absolu)     applique un choc {dvx, dvz, dr, sx, sz, vitesse} à un véhicule inscrit
   MWPHYS.chocVoiture(s, p, autre)     ancien choc ponctuel avec une voiture {x, z, vx, vz, m} (gardé pour js/53) → {dvx, dvz, vitesse} ou null
   MWPHYS.rectangle(s, p, marge)       rectangle orienté de la caisse {cx, cz, fx, fz, lx, lz, demiL, demiW}
   MWPHYS.distanceRectangle(rect, x, z) distance d'un point à la caisse (0 à l'intérieur)
   MWPHYS.repousserPoint(rect, x, z, r) repousse un disque (le joueur à pied) hors de la caisse → {x, z, hit}
   MWPHYS.simulerFreinage(p, v0)       distance (m) pour passer de v0 (m/s) à l'arrêt, plein frein, ligne droite
   MWPHYS.simulerRayon(p, v)           rayon (m) du cercle décrit à vitesse constante v (m/s), volant à fond */
const MWPHYS = (() => {
  const G = 9.81;
  const MOTRICITE = 1.15;
  const COUPURE_MAXI = 0.35;   /* l'anti-patinage ne retire jamais plus de 35 % de la demande du pied */
  const VIRAGE_VISE = 0.88;    /* volant à fond, la voiture tire 88 % de son adhérence latérale (au-delà des 25 km/h environ) */
  const api = {};
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const lerp = (a, b, t) => a + (b - a) * t;
  const lisse = (a, b, x) => {
    const t = clamp((x - a) / (b - a), 0, 1);
    return t * t * (3 - 2 * t);
  };

  /* ═══════════ Gabarit physique ═══════════ */
  const PARAMETRES_DEFAUT = { L: 4.2, W: 1.75, H: 1.45, WB: 2.6 };

  /* part de la masse sur l'essieu avant selon l'architecture */
  function partAvant(fiche) {
    if (!fiche) {
      return 0.58;
    }
    if (fiche.loc === 'rear') {
      return 0.40;
    }
    if (fiche.loc === 'mid') {
      return 0.44;
    }
    return fiche.drive === 'rwd' ? 0.53 : 0.60;
  }

  /* adhérence de série selon la largeur des pneus : 0,95 pour un 195, environ 1,1 pour un 275 de sportive */
  function adherencePneus(fiche) {
    const m = /^(\d+)\//.exec((fiche && (fiche.tyreR || fiche.tyre)) || '');
    const largeur = m ? +m[1] : 195;
    return clamp(0.95 + (largeur - 195) * 0.002, 0.92, 1.12);
  }

  api.spec = function (userData, drv) {
    const ud = Object.assign({}, PARAMETRES_DEFAUT, userData || {});
    const reglages = Object.assign({ vm: 0, acc: 1, brk: 1, turn: 1, eng: 1 }, drv || {});
    let fiche = null;
    try {
      fiche = ud.mdl ? MWCARS.get(ud.mdl) : null;
    } catch (e) {
      fiche = null;
    }
    /* mode dégradé d'une panne (js/63b) : moins de puissance, vitesse plafonnée, adhérence ou freinage réduits ; les réglages
       de base ne sont pas touchés, la voiture est intacte une fois réparée */
    const deg = reglages.degrade;
    if (deg) {
      reglages.eng = reglages.eng * (deg.eng == null ? 1 : deg.eng);
      if (deg.vm > 0) reglages.vm = reglages.vm > 0 ? Math.min(reglages.vm, deg.vm) : deg.vm;
      reglages.brk = reglages.brk * (deg.brk == null ? 1 : deg.brk);
    }
    const masse = reglages.mass || (fiche && fiche.mass) || 1250;
    const chevaux = reglages.ch || (fiche && fiche.eng && fiche.eng.ch) || 90;
    const avant = partAvant(fiche);
    const WB = ud.WB || ud.L * 0.62;
    const a = WB * (1 - avant);
    const b = WB - a;
    const traction = fiche && fiche.drive ? fiche.drive : 'fwd';
    /* adhérence : celle des pneus (js/58, 1 = pneus de série) ; à défaut, déduite des multiplicateurs de braquage et de freinage */
    const serie = adherencePneus(fiche) * (deg && deg.grip ? deg.grip : 1);
    const mu = reglages.grip
      ? clamp(serie * reglages.grip, 0.7, 1.6)
      : clamp(serie * (1 + 0.22 * (reglages.turn - 1) + 0.1 * (reglages.brk - 1)), 0.7, 1.5);
    /* centre de gravité : plus bas si la caisse est abaissée (js/58) */
    const gcFiche = fiche && fiche.gc ? fiche.gc * 100 : null;
    const decalageGc = reglages.gc != null && gcFiche != null ? (reglages.gc - gcFiche) / 100 : 0;
    /* groupe motopropulseur réel (js/40m) ; sans fiche (anciens tests), une voiture moyenne de cette puissance */
    const ficheGmp = fiche || { mass: masse, eng: { ch: chevaux, nm: chevaux * 1.7, rpm: 6000, fuel: 'essence' }, gb: 'man', gears: 5, kind: ud.kind };
    const reglagesGmp = Object.assign({}, reglages, { ch: chevaux, mass: masse, eng: reglages.eng * (reglages.ch ? 1 : reglages.acc) });
    const gmp = MWGMP.creer(ficheGmp, reglagesGmp, null);
    return {
      m: masse,
      puissance: gmp.pMax,
      rapportPuissance: chevaux / (masse / 1000),
      gmp,
      L: ud.L,
      W: ud.W,
      H: ud.H,
      WB,
      a,
      b,
      Iz: masse * (ud.L * ud.L + ud.W * ud.W) / 12 * 1.15,
      h: clamp(Math.max(0.45, ud.H * 0.34) + decalageGc, 0.35, 0.8),
      vm: gmp.vLimite,
      brk: reglages.brk,
      mu,
      appui: reglages.appui || 0,
      lsd: clamp(reglages.trac || 0, 0, 0.3),
      raideur: 11 * clamp(reglages.turn, 0.7, 1.8),
      sousVirage: 1.18,   /* l'essieu arrière est un peu plus raide : la voiture sous-vire (stable) à la limite */
      traction,
      deltaMax: Math.atan(WB / clamp(1.25 + 1.4 * WB, 4.6, 5.3)),   /* rayon de braquage mesuré au pas : 5 à 5,6 m, comme les vraies */
    };
  };

  /* gabarit d'un modèle du catalogue, sans voiture construite (tests, fiches de la concession, banc de js/58) */
  api.specModele = function (id, drv) {
    const f = MWCARS.get(id);
    return api.spec({ L: f.L, W: f.W, H: f.H, WB: f.WB, mdl: f.id, kind: f.kind }, drv);
  };

  api.state = (x, z, ry) => ({ x, z, ry, u: 0, w: 0, r: 0, steer: 0, ax: 0, ay: 0, slip: 0, volant: 0, gmp: MWGMP.etat(), fyAv: 0, fyAr: 0 });

  /* ═══════════ Efforts des pneus ═══════════ */
  /* force latérale d'un essieu : saturante, avec cercle d'adhérence (la part déjà prise par l'effort longitudinal est retirée) */
  function forceLaterale(raideur, fz, glissement, fx, mu) {
    const limite = mu * fz;
    const reste = Math.sqrt(Math.max(1, limite * limite - fx * fx));
    return -reste * Math.tanh(raideur * fz * glissement / reste);
  }

  /* correcteur de trajectoire (type ESP) : accélération angulaire de rappel quand la voiture tourne autrement que le volant ne le demande,
     ou dérive trop de côté ; au freinage en ligne droite, le lacet est amorti (ABS stable) */
  function correctionLacet(s, p, delta, vitesseAbs, freine) {
    const rVoulue = s.u * Math.tan(delta) / (p.WB * (1 + 0.0009 * s.u * s.u));
    const ecart = s.r - rVoulue;
    const exces = Math.abs(ecart) - 0.12;
    let correction = 0;
    if (exces > 0) {
      correction -= Math.sign(ecart) * Math.min(exces * 7, 2.6);
    }
    if (Math.abs(s.w) > 1.2) {
      /* la voiture glisse de côté : on tourne le nez vers la direction du glissement (w > 0 : glissement vers la gauche) */
      correction += Math.sign(s.w) * Math.sign(s.u) * Math.min((Math.abs(s.w) - 1.2) * 1.5, 1.5);
    }
    if (freine && Math.abs(delta) < 0.03) {
      correction -= 4 * s.r;
    }
    return correction;
  }

  /* volant : au clavier (−1, 0 ou 1), il tourne progressivement comme dans un jeu de course ; il revient et contre-braque plus vite */
  function suivreVolant(s, entree, h) {
    const cible = clamp(entree.volant, -1, 1);
    const actuel = s.volant || 0;
    const revient = Math.abs(cible) < Math.abs(actuel) || cible * actuel < 0;
    const vitesse = revient ? 9 : 6;   /* pleine butée en 0,17 s au clavier, retour en 0,11 s */
    s.volant = actuel + clamp(cible - actuel, -vitesse * h, vitesse * h);
  }

  /* force motrice demandée aux roues (N) : groupe motopropulseur de js/40m, ou marche arrière */
  function forceMotrice(s, p, entree, h) {
    const u = s.u;
    if (!s.gmp) {
      s.gmp = MWGMP.etat();
    }
    const res = MWGMP.force(p.gmp, s.gmp, u, entree.gaz, h);
    if (entree.gaz > 0.05 && u > -0.3) {
      return { f: res.f, masse: res.masse, moteur: true };
    }
    if (entree.gaz < -0.05 && u <= 0.4) {
      /* marche arrière : lente, limitée à une vingtaine de km/h */
      const f = -p.m * 2.6 * -entree.gaz * (1 - Math.min(1, Math.abs(Math.min(u, 0)) / 6));
      return { f, masse: res.masse, moteur: true };
    }
    /* pied levé : frein moteur, seulement en avançant et sans frein de service */
    return { f: entree.gaz < -0.05 ? 0 : res.f, masse: res.masse, moteur: false };
  }

  /* anti-patinage (aides) : l'essieu moteur ne reçoit que l'adhérence que le virage lui laisse (cercle d'adhérence) ;
     on accélère donc en courbe tant que les pneus ont de la marge, et toujours au moins un peu (aucun blocage) */
  function plafondAntiPatinage(limite, fyDemande, demande, glisse) {
    const reste = Math.sqrt(Math.max(0, limite * limite - fyDemande * fyDemande));
    /* tant que les pneus de l'essieu tiennent, l'aide ne retire jamais plus de 35 % de ce que les roues peuvent passer ;
       elle ne coupe davantage que si l'essieu glisse vraiment (glisse 0 → 1 au-delà de l'angle de saturation) */
    const plancher = (1 - COUPURE_MAXI) * Math.min(demande, limite) * (1 - glisse);
    return Math.max(reste * 0.98, plancher);
  }
  /* glisse réelle d'un essieu : 0 tant que l'angle de dérive reste sous la saturation des pneus, 1 bien au-delà */
  const glisseEssieu = (alpha, raideur, mu) => clamp((Math.abs(alpha) * raideur / mu - 1) / 0.6, 0, 1);

  /* angle maxi des roues (rad) à la vitesse v (m/s) : minimum doux entre la butée et l'angle « au bord de l'adhérence » */
  function angleBraquage(p, v) {
    const ayVise = VIRAGE_VISE * p.mu * G;
    const k = VIRAGE_VISE;
    /* écart de dérive avant − arrière au virage visé (pneus en tanh : α = μ/raideur · atanh(k)) */
    const ecartDerive = p.mu / p.raideur * 0.5 * Math.log((1 + k) / (1 - k)) * (1 - 1 / p.sousVirage);
    const auBord = p.WB * ayVise / Math.max(0.5, v * v) + ecartDerive;
    return Math.pow(Math.pow(p.deltaMax, -4) + Math.pow(auBord, -4), -0.25);
  }

  /* un sous-pas d'intégration (h court : 4 ms) */
  function sousPas(s, p, entree, h) {
    const u = s.u;
    const vitesseAbs = Math.abs(u);
    const sens = u >= -0.2 ? 1 : -1;
    const aides = entree.aides !== false;

    /* braquage : pleine butée géométrique (rayon réel) tant qu'elle reste sous l'adhérence (jusque vers 25 km/h), puis l'angle
       qui donne VRAIMENT ≈ 88 % de l'adhérence en virage : celui de la trajectoire (WB / R) plus l'écart de dérive des pneus
       avant et arrière (le sous-virage) ; sans cet écart, à 80 km/h la voiture ne tirait que 0,55 g volant à fond */
    const deltaMax = angleBraquage(p, vitesseAbs);
    suivreVolant(s, entree, h);
    const cible = -s.volant * deltaMax;
    const pas = (Math.abs(cible) < Math.abs(s.steer) ? 4.5 : 3) * h / (1 + vitesseAbs / 25);
    s.steer += clamp(cible - s.steer, -pas, pas);
    const delta = s.steer;

    /* charges sur les essieux : transfert longitudinal (frein, accélération), appui des ailerons, réduction d'adhérence en virage */
    const appui = 1 + p.appui * 2.2 * Math.min(1.6, (u * u) / 1600);
    const fzAvant0 = p.m * G * p.b / p.WB;
    const fzArriere0 = p.m * G * p.a / p.WB;
    const transfert = p.m * s.ax * p.h / p.WB;
    const fzAvant = clamp(fzAvant0 - transfert, 0.15 * fzAvant0, 2 * fzAvant0) * appui;
    const fzArriere = clamp(fzArriere0 + transfert, 0.15 * fzArriere0, 2 * fzArriere0) * appui;
    const chargeLaterale = Math.min(1, Math.abs(s.ay) / (p.mu * G));
    const muEffectif = p.mu * (1 - 0.08 * chargeLaterale * chargeLaterale);
    const muArriere = muEffectif * (entree.frein ? 0.32 : 1);

    /* angles de dérive des pneus ; en dessous de 1,5 m/s le modèle cinématique prend le relais (voir plus bas) */
    const uRef = sens * Math.max(vitesseAbs, 1.5);
    const alphaAvant = Math.atan2(s.w + p.a * s.r, Math.abs(uRef)) * sens - delta * sens;
    const alphaArriere = Math.atan2(s.w - p.b * s.r, Math.abs(uRef)) * sens;

    /* efforts longitudinaux */
    let fxAvant = 0;
    let fxArriere = 0;
    const moteur = forceMotrice(s, p, entree, h);
    if (moteur.f !== 0) {
      /* répartition : traction (avant), propulsion (arrière), quatre roues motrices (40 / 60) */
      const rep = p.traction === 'awd' ? [0.4, 0.6] : p.traction === 'rwd' ? [0, 1] : [1, 0];
      /* autobloquant : la roue intérieure patine moins → meilleure motricité de l'essieu moteur */
      /* les pneus transmettent un peu plus d'effort en ligne droite qu'en dérive (glissement optimal ≈ 10 %) */
      const motricite = MOTRICITE * (1 + p.lsd * 1.5);
      let plafondAv = motricite * muEffectif * fzAvant;
      let plafondAr = motricite * muArriere * fzArriere;
      if (aides && moteur.f > 0) {
        /* adhérence latérale nécessaire : celle du virage demandé par le volant, ou celle déjà utilisée si elle est plus grande ;
           à très basse vitesse (manœuvre), seul le virage demandé compte : la dérive des pneus n'y a pas de sens */
        const ayVoulue = u * u * Math.abs(Math.tan(delta)) / (p.WB * (1 + 0.0009 * u * u));
        const dynamique = lisse(1.5, 4, vitesseAbs);
        const fyAv = Math.max(dynamique * Math.abs(forceLaterale(p.raideur, fzAvant, alphaAvant, 0, muEffectif)), p.m * ayVoulue * p.b / p.WB);
        const fyAr = Math.max(dynamique * Math.abs(forceLaterale(p.raideur * p.sousVirage, fzArriere, alphaArriere, 0, muArriere)),
          p.m * ayVoulue * p.a / p.WB);
        const glisseAv = dynamique * glisseEssieu(alphaAvant, p.raideur, muEffectif);
        const glisseAr = dynamique * glisseEssieu(alphaArriere, p.raideur * p.sousVirage, muArriere);
        plafondAv = Math.min(plafondAv, motricite * plafondAntiPatinage(muEffectif * fzAvant, fyAv, Math.abs(moteur.f) * rep[0] / motricite, glisseAv));
        plafondAr = Math.min(plafondAr, motricite * plafondAntiPatinage(muArriere * fzArriere, fyAr, Math.abs(moteur.f) * rep[1] / motricite, glisseAr));
      }
      const signe = Math.sign(moteur.f);
      fxAvant = signe * Math.min(Math.abs(moteur.f) * rep[0], plafondAv);
      fxArriere = signe * Math.min(Math.abs(moteur.f) * rep[1], plafondAr);
    }
    if (entree.gaz < -0.05 && u > 0.4) {
      const aFrein = 10.2 * p.brk * Math.pow(1250 / p.m, 0.3) * -entree.gaz;   /* les gros freins d'une voiture lourde fatiguent plus vite */
      const demande = p.m * aFrein;
      fxAvant = -Math.min(demande * 0.62, muEffectif * fzAvant);
      fxArriere = -Math.min(demande * 0.38, muArriere * fzArriere);
    }
    if (entree.frein) {
      fxArriere -= Math.sign(u) * Math.min(p.m * 6, 0.9 * fzArriere) * Math.min(1, vitesseAbs / 0.5);
    }
    /* résistance au roulement et à l'air (traînée réelle de la caisse, js/40m) */
    const resistance = MWGMP.trainee(p.gmp, p.m, u) * Math.sign(u) * Math.min(1, vitesseAbs / 0.3);

    s.slip = Math.max(Math.abs(alphaAvant), Math.abs(alphaArriere)) / (muEffectif / p.raideur);
    const fyAvant = forceLaterale(p.raideur, fzAvant, alphaAvant, fxAvant, muEffectif);
    const fyArriere = forceLaterale(p.raideur * p.sousVirage, fzArriere, alphaArriere, fxArriere, muArriere);

    const cd = Math.cos(delta);
    const sd = Math.sin(delta);
    /* à l'arrêt et en manœuvre, les roues braquées roulent sans dériver : leur force latérale ne doit pas freiner la voiture
       (sinon, volant à fond, une traction ne démarre pas) */
    const freinDerive = lisse(1, 4, vitesseAbs);
    const forceAvantX = fxAvant * cd - fyAvant * sd * freinDerive;
    const forceAvantY = fyAvant * cd + fxAvant * sd;
    /* inertie des pièces qui tournent : elle freine les changements de vitesse, pas les virages */
    const masseLongi = p.m + (moteur.moteur || entree.gaz >= -0.05 ? moteur.masse : 0);
    const accU = (forceAvantX + fxArriere - resistance) / masseLongi + s.w * s.r;
    const accW = (forceAvantY + fyArriere) / p.m - u * s.r;
    let accR = (p.a * forceAvantY - p.b * fyArriere) / p.Iz;
    if (aides && vitesseAbs > 4) {
      accR += correctionLacet(s, p, delta, vitesseAbs, entree.gaz < -0.05);
    }
    s.ax += (accU - s.ax) * Math.min(1, h * 12);       /* accélération lissée pour le transfert de charge */
    s.ay += ((accW + u * s.r) - s.ay) * Math.min(1, h * 12);

    s.u += accU * h;
    s.w += accW * h;
    s.r += accR * h;

    /* arrêt propre : sans gaz, la résistance ne fait pas repartir la voiture en arrière */
    if (Math.abs(s.u) < 0.05 && entree.gaz === 0 && Math.abs(fxAvant + fxArriere) < 1) {
      s.u = 0;
    }

    /* mélange avec le modèle cinématique à basse vitesse (stabilité) */
    const poids = lisse(1.5, 4, vitesseAbs);
    if (poids < 1) {
      const rCine = s.u * Math.tan(delta) / p.WB;
      s.r = lerp(rCine, s.r, poids);
      s.w = lerp(rCine * p.b, s.w, poids);
    }

    /* déplacement dans le monde */
    const sin = Math.sin(s.ry);
    const cos = Math.cos(s.ry);
    s.x += (s.u * sin + s.w * cos) * h;
    s.z += (s.u * cos - s.w * sin) * h;
    s.ry += s.r * h;
  }

  api.step = function (s, p, entree, dt) {
    const n = Math.max(1, Math.ceil(dt / 0.004));
    const h = dt / n;
    for (let i = 0; i < n; i++) {
      sousPas(s, p, entree, h);
    }
  };

  /* ═══════════ Caisse et collisions ═══════════ */
  api.rectangle = function (s, p, marge) {
    const m = marge || 0;
    return {
      cx: s.x, cz: s.z,
      fx: Math.sin(s.ry), fz: Math.cos(s.ry),
      lx: Math.cos(s.ry), lz: -Math.sin(s.ry),
      demiL: p.L / 2 + m, demiW: p.W / 2 + m,
    };
  };

  api.distanceRectangle = function (rect, x, z) {
    const dx = x - rect.cx;
    const dz = z - rect.cz;
    const longi = Math.abs(dx * rect.fx + dz * rect.fz) - rect.demiL;
    const lat = Math.abs(dx * rect.lx + dz * rect.lz) - rect.demiW;
    const ex = Math.max(longi, 0);
    const ez = Math.max(lat, 0);
    if (longi < 0 && lat < 0) {
      return 0;
    }
    return Math.hypot(ex, ez);
  };

  /* repousse un disque de rayon r (le joueur à pied) hors de la caisse ; renvoie {x, z, hit} */
  api.repousserPoint = function (rect, x, z, r) {
    const dx = x - rect.cx;
    const dz = z - rect.cz;
    const longi = dx * rect.fx + dz * rect.fz;
    const lat = dx * rect.lx + dz * rect.lz;
    const pl = clamp(longi, -rect.demiL, rect.demiL);
    const pw = clamp(lat, -rect.demiW, rect.demiW);
    let nl = longi - pl;
    let nw = lat - pw;
    let d = Math.hypot(nl, nw);
    if (d >= r) {
      return { x, z, hit: false };
    }
    if (d < 1e-6) {
      /* centre dans la caisse : sortie par la face la plus proche */
      const sortieL = rect.demiL - Math.abs(longi);
      const sortieW = rect.demiW - Math.abs(lat);
      if (sortieL < sortieW) {
        nl = Math.sign(longi || 1);
        nw = 0;
      } else {
        nl = 0;
        nw = Math.sign(lat || 1);
      }
      d = 1;
    }
    const k = (r - Math.hypot(longi - pl, lat - pw)) / d;
    const poussL = nl * k;
    const poussW = nw * k;
    return { x: x + rect.fx * poussL + rect.lx * poussW, z: z + rect.fz * poussL + rect.lz * poussW, hit: true };
  };

  api.cercles = function (s, p) {
    const e = Math.max(0, p.L / 2 - p.W / 2);
    const fx = Math.sin(s.ry);
    const fz = Math.cos(s.ry);
    return [-e, 0, e].map((o) => ({ x: s.x + fx * o, z: s.z + fz * o }));
  };

  /* impulsion d'un choc de normale n (de l'obstacle vers la voiture) au point rc (relatif au centre de gravité) */
  function impulsion(s, p, n, rc, restitution) {
    const sin = Math.sin(s.ry);
    const cos = Math.cos(s.ry);
    let vx = s.u * sin + s.w * cos;
    let vz = s.u * cos - s.w * sin;
    const contactX = vx + s.r * rc.z;
    const contactZ = vz - s.r * rc.x;
    const vn = contactX * n.x + contactZ * n.z;
    if (vn >= 0) {
      return 0;
    }
    const bras = rc.z * n.x - rc.x * n.z;
    const j = -(1 + restitution) * vn / (1 / p.m + bras * bras / p.Iz);
    vx += j * n.x / p.m;
    vz += j * n.z / p.m;
    s.r = clamp(s.r + j * bras / p.Iz, -3.5, 3.5);
    /* frottement contre l'obstacle : on perd un peu de la vitesse tangentielle */
    const tx = -n.z;
    const tz = n.x;
    const vt = vx * tx + vz * tz;
    vx -= vt * 0.12 * tx;
    vz -= vt * 0.12 * tz;
    s.u = vx * sin + vz * cos;
    s.w = vx * cos - vz * sin;
    return -vn;
  }

  /* choc entre deux voitures : impulsion répartie selon les masses ; la voiture s est modifiée, la variation de vitesse de l'autre est renvoyée */
  api.chocVoiture = function (s, p, autre) {
    const dx = s.x - autre.x;
    const dz = s.z - autre.z;
    const d = Math.hypot(dx, dz);
    if (d < 1e-6) {
      return null;
    }
    const n = { x: dx / d, z: dz / d };
    const fx = Math.sin(s.ry);
    const fz = Math.cos(s.ry);
    const lx = Math.cos(s.ry);
    const lz = -Math.sin(s.ry);
    const portee = p.L / 2 * Math.abs(n.x * fx + n.z * fz) + p.W / 2 * Math.abs(n.x * lx + n.z * lz);
    const rc = { x: -n.x * portee, z: -n.z * portee };
    const vx = s.u * fx + s.w * lx;
    const vz = s.u * fz + s.w * lz;
    const relX = vx + s.r * rc.z - autre.vx;
    const relZ = vz - s.r * rc.x - autre.vz;
    const vn = relX * n.x + relZ * n.z;
    if (vn >= 0) {
      return null;
    }
    const bras = rc.z * n.x - rc.x * n.z;
    const j = -(1 + 0.25) * vn / (1 / p.m + 1 / autre.m + bras * bras / p.Iz);
    const nvx = vx + j * n.x / p.m;
    const nvz = vz + j * n.z / p.m;
    s.u = nvx * fx + nvz * fz;
    s.w = nvx * lx + nvz * lz;
    s.r = clamp(s.r + j * bras / p.Iz, -3.5, 3.5);
    return { dvx: -j * n.x / autre.m, dvz: -j * n.z / autre.m, vitesse: -vn };
  };

  api.collisions = function (s, p, pousser) {
    let meilleur = 0;
    let touche = false;
    for (let essai = 0; essai < 2; essai++) {
      const cercles = api.cercles(s, p);
      for (const c of cercles) {
        const res = pousser(c.x, c.z, p.W / 2);
        if (!res.hit) {
          continue;
        }
        const dx = res.x - c.x;
        const dz = res.z - c.z;
        const longueur = Math.hypot(dx, dz);
        s.x += dx;
        s.z += dz;
        touche = true;
        if (longueur < 1e-6) {
          continue;
        }
        const n = { x: dx / longueur, z: dz / longueur };
        const v = impulsion(s, p, n, { x: c.x - s.x, z: c.z - s.z }, 0.2);
        meilleur = Math.max(meilleur, v);
      }
    }
    return { hit: touche, vitesse: meilleur };
  };

  /* ═══════════ Chocs entre véhicules (circulation, police, voitures en panne) ═══════════ */
  /* Les modules qui ont des véhicules mobiles s'inscrivent avec MWPHYS.ajouterVehicules({liste, decrire, apres}) :
       liste()            tableau de leurs véhicules (objets à eux) ;
       decrire(v, d)      remplit d = {x, z, ry, L, W, m, vx, vz, absolu} (vitesse dans le monde, m/s ; absolu : la position du véhicule
                          est recalculée à chaque image depuis sa voie, le choc est alors un ÉCART ajouté par-dessus) ;
       apres(v)           appelé après un choc (mettre à jour son collider et son maillage).
     Chaque image, le module appelle MWPHYS.avancerChoc(v, dt, absolu) après avoir placé son véhicule : la voiture percutée glisse,
     freine, tourne si le choc était décentré, puis son conducteur repart (ou reste arrêté si le choc était fort). */
  const fournisseurs = [];
  const desc = { x: 0, z: 0, ry: 0, L: 4, W: 1.8, m: 1200, vx: 0, vz: 0, absolu: false };
  const ARRET_FORT = 8.5;   /* m/s (≈ 30 km/h) : au-delà, le conducteur percuté s'arrête pour de bon (constat) */
  const RESTITUTION_VEHICULES = 0.35;   /* pare-chocs : un choc entre voitures rebondit un peu */

  api.ajouterVehicules = function (f) {
    fournisseurs.push(f);
  };
  api.retirerVehicules = function (f) {
    const i = fournisseurs.indexOf(f);
    if (i >= 0) {
      fournisseurs.splice(i, 1);
    }
  };
  api.nombreFournisseurs = () => fournisseurs.length;

  /* plus petite pénétration entre deux rectangles orientés (axes séparateurs) → {nx, nz (de b vers a), p (m)} ou null */
  function penetration(a, b) {
    const axes = [[Math.sin(a.ry), Math.cos(a.ry)], [Math.cos(a.ry), -Math.sin(a.ry)], [Math.sin(b.ry), Math.cos(b.ry)], [Math.cos(b.ry), -Math.sin(b.ry)]];
    const dx = a.x - b.x;
    const dz = a.z - b.z;
    let meilleur = null;
    for (const [ax, az] of axes) {
      const projection = (r) => r.L / 2 * Math.abs(Math.sin(r.ry) * ax + Math.cos(r.ry) * az) + r.W / 2 * Math.abs(Math.cos(r.ry) * ax - Math.sin(r.ry) * az);
      const d = dx * ax + dz * az;
      const p = projection(a) + projection(b) - Math.abs(d);
      if (p <= 0) {
        return null;
      }
      if (!meilleur || p < meilleur.p) {
        meilleur = { nx: ax * Math.sign(d || 1), nz: az * Math.sign(d || 1), p };
      }
    }
    return meilleur;
  }

  /* point de contact approché : le coin de chaque caisse le plus enfoncé dans l'autre, moyenné */
  function pointContact(a, b, n) {
    const coin = (r, sx, sz) => {
      const fx = Math.sin(r.ry);
      const fz = Math.cos(r.ry);
      const lx = Math.cos(r.ry);
      const lz = -Math.sin(r.ry);
      const coins = [];
      for (const l of [-1, 1]) {
        for (const w of [-1, 1]) {
          const x = r.x + fx * l * r.L / 2 + lx * w * r.W / 2;
          const z = r.z + fz * l * r.L / 2 + lz * w * r.W / 2;
          coins.push({ x, z, d: (x - r.x) * sx + (z - r.z) * sz });
        }
      }
      /* les coins presque aussi avancés comptent ensemble : un choc de face bien centré ne fait pas tourner */
      const dMax = Math.max(...coins.map((c) => c.d));
      const retenus = coins.filter((c) => c.d > dMax - 0.08);
      return { x: retenus.reduce((t, c) => t + c.x, 0) / retenus.length, z: retenus.reduce((t, c) => t + c.z, 0) / retenus.length };
    };
    const ca = coin(a, -n.nx, -n.nz);
    const cb = coin(b, n.nx, n.nz);
    return { x: (ca.x + cb.x) / 2, z: (ca.z + cb.z) / 2 };
  }

  /* choc entre la voiture du joueur (s, p) et un véhicule décrit d ; renvoie l'impulsion à appliquer à l'autre ou null */
  function chocCaisses(s, p, d) {
    const a = { x: s.x, z: s.z, ry: s.ry, L: p.L, W: p.W };
    const n = penetration(a, d);
    if (!n) {
      return null;
    }
    const c = pointContact(a, d, n);
    const fx = Math.sin(s.ry);
    const fz = Math.cos(s.ry);
    const lx = Math.cos(s.ry);
    const lz = -Math.sin(s.ry);
    const vx = s.u * fx + s.w * lx;
    const vz = s.u * fz + s.w * lz;
    const rax = c.x - s.x;
    const raz = c.z - s.z;
    const rbx = c.x - d.x;
    const rbz = c.z - d.z;
    const Ib = d.m * (d.L * d.L + d.W * d.W) / 12 * 1.15;
    /* vitesses au point de contact (rotation positive vers la gauche : ω × r = (r·z, −r·x) dans ce repère) */
    const vaX = vx + s.r * raz;
    const vaZ = vz - s.r * rax;
    const vbX = d.vx + (d.r || 0) * rbz;
    const vbZ = d.vz - (d.r || 0) * rbx;
    const vn = (vaX - vbX) * n.nx + (vaZ - vbZ) * n.nz;
    /* séparation des positions selon les masses (le plus léger bouge le plus) */
    const partA = d.m / (p.m + d.m);
    const sep = { ax: n.nx * n.p * partA, az: n.nz * n.p * partA, bx: -n.nx * n.p * (1 - partA), bz: -n.nz * n.p * (1 - partA) };
    s.x += sep.ax;
    s.z += sep.az;
    if (vn >= 0) {
      return { dvx: 0, dvz: 0, dr: 0, sx: sep.bx, sz: sep.bz, vitesse: 0 };
    }
    const brasA = raz * n.nx - rax * n.nz;
    const brasB = rbz * n.nx - rbx * n.nz;
    const j = -(1 + RESTITUTION_VEHICULES) * vn / (1 / p.m + 1 / d.m + brasA * brasA / p.Iz + brasB * brasB / Ib);
    const nvx = vx + j * n.nx / p.m;
    const nvz = vz + j * n.nz / p.m;
    s.u = nvx * fx + nvz * fz;
    s.w = nvx * lx + nvz * lz;
    s.r = clamp(s.r + j * brasA / p.Iz, -3.5, 3.5);
    return { dvx: -j * n.nx / d.m, dvz: -j * n.nz / d.m, dr: clamp(-j * brasB / Ib, -3, 3), sx: sep.bx, sz: sep.bz, vitesse: -vn };
  }

  /* applique un choc à un véhicule inscrit (écart de position, vitesse, rotation) */
  api.pousser = function (v, imp, absolu) {
    const o = v.choc || (v.choc = { dx: 0, dz: 0, dr: 0, vx: 0, vz: 0, r: 0, arret: 0, fort: false, vitesse: 0 });
    o.vx += imp.dvx;
    o.vz += imp.dvz;
    o.r += imp.dr;
    v.x += imp.sx;
    v.z += imp.sz;
    if (absolu) {
      o.dx += imp.sx;
      o.dz += imp.sz;
    }
    o.vitesse = Math.max(o.vitesse, imp.vitesse);
    if (imp.vitesse > ARRET_FORT) {
      o.fort = true;
    }
    o.arret = Math.max(o.arret, o.fort ? 30 : 1.5 + imp.vitesse * 0.5);
  };

  /* fait vivre l'écart de choc d'un véhicule ; renvoie vrai tant que son conducteur doit rester arrêté */
  api.avancerChoc = function (v, dt, absolu) {
    const o = v.choc;
    if (!o) {
      return false;
    }
    /* glissade : les pneus frottent et le conducteur freine (≈ 0,7 g), la rotation s'amortit */
    const vitesse = Math.hypot(o.vx, o.vz);
    const perte = Math.min(vitesse, 7 * dt);
    if (vitesse > 1e-4) {
      o.vx -= o.vx / vitesse * perte;
      o.vz -= o.vz / vitesse * perte;
    }
    o.r *= Math.exp(-2.5 * dt);
    if (Math.abs(o.r) < 0.01) {
      o.r = 0;
    }
    o.arret = Math.max(0, o.arret - dt);
    if (absolu) {
      o.dx += o.vx * dt;
      o.dz += o.vz * dt;
      o.dr += o.r * dt;
      /* le conducteur reprend sa voie en roulant : l'écart se résorbe doucement */
      if (o.arret === 0 && vitesse < 0.05) {
        const d = Math.hypot(o.dx, o.dz);
        const k = d > 1e-4 ? Math.max(0, d - 1.2 * dt) / d : 0;
        o.dx *= k;
        o.dz *= k;
        o.dr -= clamp(o.dr, -0.6 * dt, 0.6 * dt);
      }
      v.x += o.dx;
      v.z += o.dz;
      v.ry += o.dr;
      if (o.arret === 0 && vitesse < 0.05 && Math.hypot(o.dx, o.dz) < 0.01 && Math.abs(o.dr) < 0.005) {
        v.choc = null;
      }
    } else {
      v.x += o.vx * dt;
      v.z += o.vz * dt;
      v.ry += o.r * dt;
      if (o.arret === 0 && vitesse < 0.05 && o.r === 0) {
        v.choc = null;
      }
    }
    return o.arret > 0;
  };

  /* chocs de la voiture du joueur contre tous les véhicules inscrits (appelé par js/40 avant les murs fixes) ;
     renvoie la plus forte vitesse d'impact */
  api.chocsVehicules = function (s, p) {
    let pire = 0;
    for (const f of fournisseurs) {
      const liste = f.liste() || [];
      for (const v of liste) {
        f.decrire(v, desc);
        if (Math.abs(desc.x - s.x) > 7 || Math.abs(desc.z - s.z) > 7) {
          continue;
        }
        desc.r = v.choc ? v.choc.r : 0;
        const imp = chocCaisses(s, p, desc);
        if (!imp) {
          continue;
        }
        api.pousser(v, imp, desc.absolu);
        if (f.apres) {
          f.apres(v, imp);
        }
        pire = Math.max(pire, imp.vitesse);
      }
    }
    return pire;
  };

  /* ═══════════ Simulations pour les tests ═══════════ */
  api.simulerFreinage = function (p, v0) {
    const s = api.state(0, 0, 0);
    s.u = v0;
    let distance = 0;
    let t = 0;
    while (s.u > 0.05 && t < 20) {
      const avant = s.z;
      api.step(s, p, { gaz: -1, volant: 0, frein: false }, 0.02);
      distance += s.z - avant;
      t += 0.02;
    }
    return distance;
  };

  api.simulerRayon = function (p, v) {
    const s = api.state(0, 0, 0);
    s.u = v;
    const entree = { gaz: 0.0, volant: 1, frein: false };
    let t = 0;
    while (t < 8) {
      /* gaz juste assez pour garder la vitesse */
      entree.gaz = s.u < v ? 0.5 : 0;
      api.step(s, p, entree, 0.01);
      t += 0.01;
    }
    const vitesse = Math.hypot(s.u, s.w);
    return Math.abs(s.r) > 1e-4 ? vitesse / Math.abs(s.r) : Infinity;
  };

  /* 0 à 100 km/h (s), 0 à 50 km/h (s) et vitesse maxi (km/h) en ligne droite, pied au plancher, aides actives */
  api.performances = function (p) {
    const s = api.state(0, 0, 0);
    let t = 0;
    let t50 = null;
    while (s.u < 100 / 3.6 && t < 40) {
      api.step(s, p, { gaz: 1, volant: 0, frein: false }, 0.02);
      t += 0.02;
      if (t50 == null && s.u >= 50 / 3.6) {
        t50 = t;
      }
    }
    /* vitesse maxi : la plus grande vitesse où un rapport donne encore plus de force que la traînée */
    const g = p.gmp;
    let vmax = 0;
    for (let v = 5; v <= g.vLimite + 0.01; v += 0.25) {
      let meilleure = 0;
      for (const k of g.rapports) {
        const rpm = v * k * 30 / Math.PI;
        if (rpm <= g.rouge * 1.005) {
          meilleure = Math.max(meilleure, MWGMP.couple(g, rpm) * k * g.rendement);
        }
      }
      if (meilleure > MWGMP.trainee(g, p.m, v)) {
        vmax = v;
      }
    }
    return { t100: t, t50: t50 == null ? t : t50, vmax: Math.min(vmax, g.vLimite) * 3.6 };
  };

  return api;
})();
window.__mwphys = MWPHYS;
