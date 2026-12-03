'use strict';
/* ───────────── Mode « Mécanicien » — DÉPANNAGE SUR LA ROUTE (automobilistes en panne) ─────────────
   De temps en temps, une voiture s'arrête sur le bas-côté d'une rue : feux de détresse qui clignotent, triangle posé derrière,
   conducteur debout à côté qui fait signe. On s'approche (E) :
   · dialogue (« Ça ne démarre plus… »), puis diagnostic sur place : écouter / essayer de démarrer, regarder sous le capot, faire le tour
     de la voiture, brancher la valise si on l'a (outil de js/41) ; chaque examen livre un indice de la vraie cause ;
   · réparation selon la panne et l'équipement du COFFRE de sa voiture (js/63b, MWCAR) :
       - PROCÉDURES guidées, où l'ordre des gestes compte : batterie à plat → câbles de démarrage (rouge sur le + de la voiture à plat,
         rouge sur le + de la bonne, noir sur le − de la bonne, noir sur une masse métallique) ; pneu crevé → roue de secours et cric
         (desserrer au sol, lever, déposer, poser, redescendre, serrer en croix) ; panne d'essence → bidon de carburant.
         Une erreur d'ordre coûte du temps et une partie de la récompense.
       - TRAVAUX avec les vrais gestes de js/46 (MWG) : batterie morte, durite percée, courroie de distribution… la voiture devient un
         ordre de travail de la zone « route » (emplacement 1, voir js/63b) ; on la rend à son propriétaire comme au garage.
   · si c'est trop grave, ou faute d'outils : REMORQUER jusqu'à son garage avec la sangle (le conducteur devient un client du garage,
     js/41) ou appeler une dépanneuse (le conducteur paie, petite gratification) ; refuser est toujours possible.
   · récompense : argent (en liquide), réputation, expérience dans la compétence de la panne, parfois un client fidèle qui repasse.
   Les pannes respectent le niveau du joueur : jamais une pièce au-dessus de sa compétence.
   Où : sur n'importe quelle rue. Les emplacements viennent du réseau de trottoirs de js/53 (MWV.edges, lu au moment du tirage, donc
   toute rue ajoutée par une autre région est prise en compte) ; d'autres modules peuvent ajouter des sites avec MWDEP.addSites(fn).
   Une panne n'apparaît qu'après la 1re voiture rendue, au plus une à la fois, toutes les 2 à 6 heures de jeu.

   ═══ API `MWDEP` (aussi `window.__mwdep`) ═══
   MWDEP.state()               MW.S.dep (complété) : {actif, next, stats:{aidees, refus, remorques, dep, gains, fideles}, fideles}
   MWDEP.actif()               la panne en cours {id, nom, x, z, ry, etat, clues, proc, …} ou null
   MWDEP.creer(opts)           fait apparaître une panne : opts {id (panne), x, z, ry (sinon un site du réseau de rues), pres (m, vers le joueur)}
   MWDEP.hasard                faux = plus d'apparition automatique (tests)         MWDEP.PANNES  catalogue des pannes
   MWDEP.addSites(fn)          fn() → [{x, z, ry, out:{x,z}}] : emplacements possibles (autoroute, nouvelles régions…)
   MWDEP.dialogue()            ouvre le dialogue / le panneau de l'automobiliste ; MWDEP.refuser() ; MWDEP.retirer()
   MWDEP.examiner(kind)        'ecoute' | 'capot' | 'tour' | 'valise' : indice de la panne → texte ou null
   MWDEP.proc(id, opts)        lance une procédure guidée ('cables' | 'roue' | 'bidon') ; opts {cible:'dep'|'moi', fin(), titre}
   MWDEP.etape(id)             fait une étape de la procédure en cours (tests) → {ok, msg, fini}
   MWDEP.reparer()             démarre la réparation avec les vrais gestes (travaux) → ordre ou null
   MWDEP.remorquer()           remorque jusqu'au garage (sangle du coffre) → vrai ; MWDEP.depanneuse() appelle une dépanneuse → vrai
   MWDEP.where()               {x, z, dist, cap} de la panne par rapport au joueur, ou null
   MWDEP.geste(c,k,p,m) / MWDEP.canLift(c)   points d'accroche de js/43 pour les ordres de la zone « route »
   Données sauvegardées : MW.S.dep = {v:1, actif, next, stats, fideles}. */
const MWDEP = (() => {
  const T = MW.THREE;
  const rnd = Math.random;
  const rint = (a, b) => Math.floor(a + rnd() * (b - a + 1));
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const dire = (t, g) => MW.toast(t, g || 'info');
  const btn = (a, t, c, off) => `<button type="button" class="btn ${c || ''}" data-mw="${a}"${off ? ' disabled' : ''}>${t}</button>`;
  const PRENOMS = ['Mme Lambert', 'M. Girard', 'Mme Roux', 'M. Fabre', 'Mme Perrin', 'M. Colas', 'Mme Vidal', 'M. Barbier', 'Mme Noël', 'M. Aubert'];
  const COULEURS = [0xb7c0c9, 0x8d3b36, 0x2f4f7a, 0xd9d3bd, 0x3a6b4b, 0x2a2a2e, 0xc79a2e, 0x6e5a8a];

  /* ═══════════ Catalogue des pannes ═══════════
     mode : 'procedure' (procédure guidée, outils du coffre) | 'job' (vrais gestes de js/46) | 'remorque' (trop grave : garage)
     cle : l'examen qui révèle la cause ; garage : travaux du client une fois remorqué ; gain : [min, max] en euros au niveau 1 */
  const PANNES = [
    { id: 'batterie_plate', mode: 'procedure', proc: 'cables', comp: 'electricite', niv: 1, poids: 30, gain: [30, 55], xp: 6, cle: 'ecoute',
      garage: ['batterie'],
      txt: 'Ça ne démarre plus… j\'ai dû laisser les feux allumés cette nuit.',
      ecoute: 'Vous tournez la clé : un simple clic, les voyants du tableau de bord s\'éteignent. Le démarreur n\'a plus de courant.',
      capot: 'Les bornes sont propres et bien serrées, mais la batterie est à plat : 10,9 V au multimètre.',
      tour: 'Rien d\'anormal autour de la voiture. Les feux de position sont restés allumés.' },
    { id: 'pneu', mode: 'procedure', proc: 'roue', comp: 'liaison', niv: 1, poids: 28, gain: [35, 60], xp: 6, cle: 'tour', garage: ['pneus'],
      txt: 'J\'ai roulé sur quelque chose… la voiture tire et je n\'ose plus avancer.',
      ecoute: 'Le moteur tourne normalement. Le problème n\'est pas là.',
      capot: 'Rien d\'anormal sous le capot.',
      tour: 'Le pneu avant droit est complètement à plat : un clou est planté dans la bande de roulement.' },
    { id: 'seche', mode: 'procedure', proc: 'bidon', comp: 'entretien', niv: 1, poids: 20, gain: [25, 45], xp: 4, cle: 'tour', garage: null,
      txt: 'Elle a calé en roulant, et depuis elle ne repart pas… Je crois que la jauge est tout en bas.',
      ecoute: 'Le démarreur tourne à plein régime, mais le moteur ne prend pas : il n\'arrive plus rien aux injecteurs.',
      capot: 'Batterie et durites sont en bon état. Le problème vient de l\'alimentation.',
      tour: 'Vous regardez le tableau de bord : l\'aiguille est à zéro. C\'est une panne sèche.' },
    { id: 'batterie_hs', mode: 'job', travaux: ['batterie'], comp: 'electricite', poids: 22, gain: [55, 85], xp: 0, cle: 'capot',
      txt: 'Même en poussant la voiture, rien… Un voisin m\'a prêté des câbles et ça n\'a tenu que deux minutes.',
      ecoute: 'Le démarreur ne fait même plus de clic : la batterie ne tient plus la charge.',
      capot: 'Les bornes sont blanches de sulfate et la batterie est gonflée : elle est morte, il faut la remplacer.',
      tour: 'Rien d\'anormal autour de la voiture.' },
    { id: 'durite', mode: 'job', travaux: ['durite'], comp: 'moteur', poids: 14, gain: [80, 120], xp: 0, cle: 'capot', garage: ['durite'],
      txt: 'De la fumée blanche sort de sous le capot et le voyant de température est rouge !',
      ecoute: 'Le moteur tourne mais une odeur sucrée de liquide de refroidissement flotte autour de la voiture.',
      capot: 'Une durite de refroidissement est fendue : le liquide s\'est écoulé sur la route, le moteur a chauffé.',
      tour: 'Une flaque verdâtre s\'étend sous l\'avant de la voiture.' },
    { id: 'courroie', mode: 'remorque', travaux: ['courroie_dist'], comp: 'moteur', poids: 8, gain: [90, 140], xp: 0, cle: 'ecoute', garage: ['courroie_dist'],
      txt: 'J\'ai entendu un claquement sec et le moteur s\'est arrêté net. Depuis, il tourne mais ne démarre pas.',
      ecoute: 'Le démarreur tourne trop facilement, sans compression : on dirait que la distribution a lâché.',
      capot: 'Le carter de distribution est intact en apparence, mais le moteur tourne sans résistance : la courroie a cassé.',
      tour: 'Rien d\'anormal autour de la voiture.' },
  ];
  const parId = id => PANNES.find(p => p.id === id) || null;

  /* ═══════════ Procédures guidées ═══════════
     etapes : l'ordre du tableau est l'ordre à respecter ; ordre d'affichage : mélangé de façon fixe (affich) */
  const PROCS = {
    cables: {
      nom: 'Démarrage aux câbles', besoin: ['cables'], proche: true,
      affich: [5, 2, 0, 6, 3, 1, 7, 4],
      etapes: [
        { id: 'capots', txt: 'Rapprocher les voitures et ouvrir les deux capots', min: 3 },
        { id: 'rouge1', txt: 'Pince rouge sur la borne + de la batterie à plat', min: 1 },
        { id: 'rouge2', txt: 'Pince rouge sur la borne + de votre batterie', min: 1 },
        { id: 'noir1', txt: 'Pince noire sur la borne − de votre batterie', min: 1 },
        { id: 'noir2', txt: 'Pince noire sur une masse métallique de la voiture en panne (loin de la batterie)', min: 1 },
        { id: 'charge', txt: 'Démarrer votre moteur et le laisser charger deux minutes', min: 3 },
        { id: 'demarre', txt: 'Faire démarrer la voiture en panne', min: 1 },
        { id: 'debrancher', txt: 'Débrancher les pinces dans l\'ordre inverse, puis refermer les capots', min: 2 },
      ],
      faux: 'Pas dans cet ordre ! Règle de sécurité : rouge sur le + de la voiture à plat, rouge sur le + de la bonne, noir sur le − de la bonne, '
        + 'et la dernière pince noire sur une masse loin de la batterie (une étincelle près d\'une batterie est dangereuse).',
    },
    roue: {
      nom: 'Changer une roue', besoin: ['roue', 'cric'], proche: false,
      affich: [3, 0, 5, 2, 4, 1],
      etapes: [
        { id: 'desserrer', txt: 'Desserrer les écrous d\'un demi-tour, roue encore au sol', min: 2 },
        { id: 'lever', txt: 'Lever la voiture avec le cric', min: 3 },
        { id: 'deposer', txt: 'Dévisser les écrous et déposer la roue crevée', min: 3 },
        { id: 'poser', txt: 'Poser la roue de secours et visser les écrous à la main', min: 3 },
        { id: 'baisser', txt: 'Redescendre la voiture et retirer le cric', min: 2 },
        { id: 'serrer', txt: 'Serrer les écrous en croix', min: 2 },
      ],
      faux: 'Pas dans cet ordre ! On desserre les écrous AVANT de lever (sinon la roue tourne), on ne serre à fond qu\'une fois la voiture au sol, en croix.',
    },
    bidon: {
      nom: 'Remettre du carburant', besoin: ['bidon'], proche: false,
      affich: [2, 0, 3, 1],
      etapes: [
        { id: 'trappe', txt: 'Ouvrir la trappe à carburant', min: 1 },
        { id: 'verser', txt: 'Verser les 5 L du bidon avec l\'entonnoir', min: 2 },
        { id: 'fermer', txt: 'Refermer la trappe et le bidon', min: 1 },
        { id: 'amorcer', txt: 'Tourner la clé deux fois pour amorcer la pompe, puis démarrer', min: 2 },
      ],
      faux: 'Pas dans cet ordre : trappe ouverte, on verse, on referme, puis on amorce la pompe avant de démarrer.',
    },
  };

  /* ═══════════ État ═══════════ */
  function etat() {
    const S = MW.S;
    if (!S) return null;
    if (!S.dep || typeof S.dep !== 'object') S.dep = {};
    const d = S.dep;
    if (d.actif === undefined) d.actif = null;
    if (typeof d.next !== 'number') d.next = null;
    if (!d.stats) d.stats = {};
    for (const k of ['aidees', 'refus', 'remorques', 'dep', 'gains', 'fideles']) if (typeof d.stats[k] !== 'number') d.stats[k] = 0;
    if (!Array.isArray(d.fideles)) d.fideles = [];
    return d;
  }
  const actif = () => (etat() ? etat().actif : null);
  const absT = () => MWJ.absT();
  const joueur = () => MW.player();

  /* ═══════════ Choix du lieu ═══════════ */
  const fournisseurs = [];
  /* sites du réseau de trottoirs de js/53 : voie de droite, sur le bas-côté (3,4 m de la ligne du trottoir vers la chaussée) */
  function sitesRues() {
    const liste = [];
    if (typeof MWV === 'undefined' || !MWV.edges || !MWV.nodes) return liste;
    for (const e of MWV.edges) {
      if (e.kind !== 'w' || e.len < 40 || !(e.bx || e.bz)) continue;
      const A = MWV.nodes[e.a];
      const t = 14 + rnd() * (e.len - 28);
      const px = A.x + e.ux * t;
      const pz = A.z + e.uz * t;
      const out = e.bx ? { x: Math.sign(e.bx), z: 0 } : { x: 0, z: Math.sign(e.bz) };
      /* circulation à droite : trottoir ouest → voiture vers le sud, trottoir est → vers le nord ; sud → est, nord → ouest */
      const ry = e.bx ? (e.bx < 0 ? 0 : Math.PI) : (e.bz > 0 ? Math.PI / 2 : -Math.PI / 2);
      liste.push({ x: px - out.x * 3.4, z: pz - out.z * 3.4, ry, out });
    }
    return liste;
  }
  const dsJoueur = (x, z) => Math.hypot(x - joueur().x, z - joueur().z);
  function libreDeTout(s) {
    const f = { x: Math.sin(s.ry), z: Math.cos(s.ry) };
    for (const k of [-2.4, 0, 2.4]) {
      if (MW.footHits(s.x + f.x * k, s.z + f.z * k)) return false;
    }
    return true;
  }
  function choisirSite() {
    let tous = sitesRues();
    for (const fn of fournisseurs) {
      try {
        tous = tous.concat(fn() || []);
      } catch (e) { console.error(e); }
    }
    const bons = tous.filter(s => libreDeTout(s));
    const loin = bons.filter(s => dsJoueur(s.x, s.z) > 70 && dsJoueur(s.x, s.z) < 190);
    const liste = loin.length ? loin : bons.filter(s => dsJoueur(s.x, s.z) > 40);
    return liste.length ? liste[Math.floor(rnd() * liste.length)] : null;
  }

  /* ═══════════ Tirage de la panne (selon le niveau du joueur) ═══════════ */
  function niveauRequis(p) {
    if (p.travaux) return Math.max(...p.travaux.map(id => (MWJ.PARTS[id] ? MWJ.PARTS[id].niv : 1)));
    return p.niv || 1;
  }
  const niveauJoueur = p => {
    const comp = p.travaux && MWJ.PARTS[p.travaux[0]] ? MWJ.PARTS[p.travaux[0]].comp : p.comp;
    return MWJ.level(comp);
  };
  const possible = p => {
    const comp = p.travaux && MWJ.PARTS[p.travaux[0]] ? MWJ.PARTS[p.travaux[0]].comp : p.comp;
    return MWJ.level(comp) >= niveauRequis(p) && (!p.travaux || p.travaux.every(id => MWJ.PARTS[id]));
  };
  function tirerPanne() {
    const liste = PANNES.filter(possible);
    const total = liste.reduce((a, p) => a + p.poids, 0);
    let r = rnd() * total;
    for (const p of liste) {
      r -= p.poids;
      if (r <= 0) return p;
    }
    return liste[0];
  }

  /* ═══════════ Scène : voiture arrêtée, conducteur, triangle, feux de détresse ═══════════ */
  let scene = null;
  const matClignote = new T.MeshBasicMaterial({ color: 0xffa000 });
  const matTriangle = new T.MeshLambertMaterial({ color: 0xd32f2f });
  function boite(g, w, h, d, couleur, x, y, z) {
    const m = new T.Mesh(new T.BoxGeometry(w, h, d), new T.MeshLambertMaterial({ color: couleur }));
    m.position.set(x, y, z);
    g.add(m);
    return m;
  }
  function batir(a) {
    retirerScene();
    const g = new T.Group();
    const f = { x: Math.sin(a.ry), z: Math.cos(a.ry) };
    const o = a.out;
    const voitureMesh = MW.carMesh({ color: a.color, kind: a.mod[2], model: a.mod[3], plate: a.plaque });
    voitureMesh.position.set(a.x, 0, a.z);
    voitureMesh.rotation.y = a.ry;
    g.add(voitureMesh);
    const L = (voitureMesh.userData && voitureMesh.userData.L) || 4.2;
    const W = (voitureMesh.userData && voitureMesh.userData.W) || 1.8;
    /* feux de détresse : quatre petits blocs orange qui clignotent (aucune lumière ajoutée à la scène) */
    const feux = [];
    for (const [sx, sz] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) {
      const b = new T.Mesh(new T.BoxGeometry(0.14, 0.1, 0.06), matClignote);
      const lx = Math.cos(a.ry) * sx * (W / 2 - 0.15) + f.x * sz * (L / 2 + 0.03);
      const lz = -Math.sin(a.ry) * sx * (W / 2 - 0.15) + f.z * sz * (L / 2 + 0.03);
      b.position.set(a.x + lx, 0.7, a.z + lz);
      b.rotation.y = a.ry;
      g.add(b);
      feux.push(b);
    }
    /* triangle de signalisation posé 14 m derrière la voiture */
    const tri = new T.Group();
    for (let i = 0; i < 3; i++) {
      const barre = new T.Mesh(new T.BoxGeometry(0.5, 0.05, 0.04), matTriangle);
      barre.position.set(0, 0.28, 0);
      barre.rotation.z = [0, 1.05, -1.05][i];
      barre.position.x = [0, -0.22, 0.22][i];
      barre.position.y = [0.03, 0.28, 0.28][i];
      tri.add(barre);
    }
    tri.position.set(a.x - f.x * (L / 2 + 14), 0.02, a.z - f.z * (L / 2 + 14));
    tri.rotation.y = a.ry;
    g.add(tri);
    /* le conducteur, à côté de la portière côté trottoir, bras levé */
    const homme = new T.Group();
    boite(homme, 0.5, 0.75, 0.3, 0x3a4a63, 0, 0.55, 0);
    boite(homme, 0.2, 0.7, 0.22, 0x2a2a30, -0.13, 0.35, 0);
    boite(homme, 0.2, 0.7, 0.22, 0x2a2a30, 0.13, 0.35, 0);
    boite(homme, 0.3, 0.3, 0.3, 0xe0b090, 0, 1.15, 0);
    const bras = boite(homme, 0.12, 0.62, 0.12, 0x3a4a63, 0.34, 1.0, 0);
    bras.geometry.translate(0, 0.3, 0);
    bras.position.set(0.34, 0.85, 0);
    homme.position.set(a.x + o.x * 2.1 + f.x * (L * 0.12), 0, a.z + o.z * 2.1 + f.z * (L * 0.12));
    homme.rotation.y = Math.atan2(-o.x, -o.z);
    g.add(homme);
    MW.scene.add(g);
    scene = { g, voiture: voitureMesh, feux, tri, homme, bras, hood: voitureMesh.getObjectByName('hood'), cables: null, t: 0, ha: 0, roue: null };
    /* [conduite] caisse poussable par la voiture du joueur (js/40p) */
    const fiche = typeof MWCARS !== 'undefined' && a.mod[3] ? MWCARS.get(a.mod[3]) : null;
    scene.corps = { x: a.x, z: a.z, ry: a.ry, L, W, m: (fiche && fiche.mass) || 1200 };
    scene.ha = a.capotOuvert ? -1 : 0;
    if (scene.hood) scene.hood.rotation.x = scene.ha;
    appliquerPanneVisuelle(a);
  }
  function appliquerPanneVisuelle(a) {
    if (!scene) return;
    if (a.id === 'pneu') {
      const w = scene.voiture.getObjectByName('wFR');
      if (w && !a.pneuRepare) {
        w.scale.y = 0.62;
        w.position.y = w.position.y * 0.78;
        scene.roue = w;
      }
    }
  }
  function retirerScene() {
    if (!scene) return;
    MW.scene.remove(scene.g);
    scene = null;
  }
  /* [conduite] la voiture en panne a été poussée (js/40p) : la caisse et ses feux de détresse suivent, l'interaction aussi */
  function suivreCorps(a) {
    const c = scene.corps;
    const dx = c.x - scene.voiture.position.x;
    const dz = c.z - scene.voiture.position.z;
    scene.voiture.position.set(c.x, 0, c.z);
    scene.voiture.rotation.y = c.ry;
    for (const b of scene.feux) {
      b.position.x += dx;
      b.position.z += dz;
    }
    if (a) {
      a.x = c.x;
      a.z = c.z;
    }
  }
  function animerScene(dt) {
    if (!scene) return;
    const a = actif();
    scene.t += dt;
    if (scene.corps.choc && MWPHYS.avancerChoc) {
      MWPHYS.avancerChoc(scene.corps, dt, false);
      suivreCorps(a);
    }
    const on = Math.sin(scene.t * 7) > 0;
    matClignote.color.setHex(on ? 0xffa000 : 0x331a00);
    scene.bras.rotation.z = -2.5 + Math.sin(scene.t * 5) * 0.45;
    if (a && a.etat === 'aide') scene.bras.rotation.z = -0.3;
    if (scene.hood && a) {
      const cible = a.capotOuvert ? -1 : 0;
      if (Math.abs(scene.ha - cible) > 0.002) {
        scene.ha += Math.max(-dt * 2.5, Math.min(dt * 2.5, cible - scene.ha));
        scene.hood.rotation.x = scene.ha;
      }
    }
  }
  /* câbles de démarrage : deux traits (rouge et noir) entre la voiture en panne et la voiture du joueur */
  function tracerCables(oui) {
    if (!scene) return;
    if (scene.cables) {
      scene.g.remove(scene.cables);
      scene.cables = null;
    }
    const a = actif();
    if (!oui || !a) return;
    const v = MW.playerCar();
    const g = new T.Group();
    for (const [couleur, dy] of [[0xd32f2f, 0.9], [0x111111, 0.8]]) {
      const dx = v.x - a.x;
      const dz = v.z - a.z;
      const len = Math.hypot(dx, dz);
      const m = new T.Mesh(new T.CylinderGeometry(0.025, 0.025, len, 5), new T.MeshLambertMaterial({ color: couleur }));
      m.position.set((a.x + v.x) / 2, dy, (a.z + v.z) / 2);
      m.rotation.order = 'YXZ';
      m.rotation.set(Math.PI / 2, Math.atan2(dx, dz), 0);
      g.add(m);
    }
    scene.cables = g;
    scene.g.add(g);
  }

  /* ═══════════ Apparition ═══════════ */
  function creer(opts) {
    const d = etat();
    opts = opts || {};
    if (!d || d.actif) return null;
    const p = opts.id ? parId(opts.id) : tirerPanne();
    if (!p) return null;
    let site = null;
    if (typeof opts.x === 'number') {
      site = { x: opts.x, z: opts.z, ry: opts.ry || 0, out: opts.out || { x: -Math.cos(opts.ry || 0), z: Math.sin(opts.ry || 0) } };
    } else if (opts.pres) {
      const j = joueur();
      const f = { x: Math.sin(j.ry), z: Math.cos(j.ry) };
      site = { x: j.x + f.x * opts.pres, z: j.z + f.z * opts.pres, ry: j.ry, out: { x: -Math.cos(j.ry), z: Math.sin(j.ry) } };
    } else {
      site = choisirSite();
    }
    if (!site) return null;
    const mod = (p.travaux && MWJ.modelFor('garage1', p.travaux)) || MWJ.modelFor('garage1', []);
    d.actif = {
      id: p.id, nom: PRENOMS[rint(0, PRENOMS.length - 1)], x: site.x, z: site.z, ry: site.ry, out: site.out, mod,
      color: COULEURS[rint(0, COULEURS.length - 1)], plaque: 'DX-' + rint(100, 999) + '-' + String.fromCharCode(65 + rint(0, 25)) + String.fromCharCode(65 + rint(0, 25)),
      etat: 'attend', clues: [], capotOuvert: 0, proc: null, fautes: 0, depuis: absT(), jobId: null,
    };
    batir(d.actif);
    ancrerInteraction();
    dire('Une voiture est en panne ' + (opts.x == null ? 'à ' + Math.round(dsJoueur(site.x, site.z)) + ' m, ' + capVers(site.x, site.z) : 'près de vous')
      + ' : cherchez les feux de détresse et le conducteur qui fait signe.', 'info');
    MW.emit('depPanne', d.actif);
    return d.actif;
  }
  function capVers(x, z) {
    const j = joueur();
    const a = Math.atan2(x - j.x, -(z - j.z));
    const noms = ['au nord', 'au nord-est', 'à l\'est', 'au sud-est', 'au sud', 'au sud-ouest', 'à l\'ouest', 'au nord-ouest'];
    return noms[(Math.round(a / (Math.PI / 4)) + 8) % 8];
  }
  function where() {
    const a = actif();
    if (!a) return null;
    const j = joueur();
    return { x: a.x, z: a.z, dist: Math.round(dsJoueur(a.x, a.z)), cap: capVers(a.x, a.z), dx: a.x - j.x, dz: a.z - j.z };
  }
  function retirer() {
    const d = etat();
    if (!d || !d.actif) return;
    const c = ordre();
    if (c) {
      MWJ.remove(c, true);
    }
    tracerCables(false);
    retirerScene();
    d.actif = null;
    d.next = absT() + rint(120, 360);
    if (MW.S.marker && MW.S.marker.depMarque) MW.setMarker(null);
    MW.closePanel();
  }

  /* ═══════════ Interaction : parler au conducteur ═══════════ */
  let inter = null;
  function ancrerInteraction() {
    const a = actif();
    if (!a || !inter) return;
    const f = { x: Math.sin(a.ry), z: Math.cos(a.ry) };
    inter.x = a.x + a.out.x * 2.1 + f.x * 0.5;
    inter.z = a.z + a.out.z * 2.1 + f.z * 0.5;
  }
  function creerInteraction() {
    inter = MW.addInteract({
      id: 'dep:aider', x: 0, z: 0, r: 3.4,
      label: () => {
        const a = actif();
        if (!a) return '';
        return a.etat === 'attend' ? 'Parler à ' + a.nom + ' (voiture en panne)' : 'Dépannage : ' + a.nom;
      },
      when: () => !!actif() && !MW.player().inCar && !ordre(),
      use: dialogue,
    });
  }

  /* ═══════════ Dialogue et diagnostic ═══════════ */
  const NOM_EXAMEN = { ecoute: 'Essayer de démarrer, écouter', capot: 'Regarder sous le capot', tour: 'Faire le tour de la voiture', valise: 'Brancher la valise' };
  function examiner(kind) {
    const a = actif();
    const p = a && parId(a.id);
    if (!a || !p) return null;
    let texte = null;
    if (kind === 'valise') {
      if (!(MWJ.state().outils || {}).valise) return null;
      texte = p.mode === 'procedure'
        ? 'Valise : aucun code défaut mémorisé. Le problème est ailleurs que dans l\'électronique.'
        : 'Valise : un code défaut est mémorisé. ' + p.capot;
    } else {
      texte = p[kind];
    }
    if (!texte) return null;
    if (kind === 'capot') {
      a.capotOuvert = 1;
      MW.addMin(2);
    } else MW.addMin(1);
    if (!a.clues.some(c => c.k === kind)) a.clues.push({ k: kind, t: texte });
    return texte;
  }
  const diagnostique = a => {
    const p = parId(a.id);
    return a.clues.some(c => c.k === p.cle) || a.clues.length >= 2 || (a.clues.some(c => c.k === 'valise'));
  };
  function dialogue(message) {
    const a = actif();
    if (!a) return;
    const p = parId(a.id);
    if (a.proc && a.proc.id) {
      procPanel();
      return;
    }
    if (a.etat === 'attend') {
      MW.panel('Automobiliste en panne', `<p><b>${esc(a.nom)}</b> vous fait signe : « ${esc(p.txt)} »</p>`
        + `<div class="mw-btns v">${btn('accepter', 'Je m\'en occupe')}${btn('refuser', 'Désolé, je ne peux pas m\'arrêter', 'ghost')}</div>`, {
        onClick: actionDialogue,
      });
      return;
    }
    const J = MWJ.state();
    const examens = ['ecoute', 'capot', 'tour', 'valise'];
    let h = `<p><b>${esc(a.nom)}</b> · ${esc(a.mod[0])} ${esc(a.mod[1])} : « ${esc(p.txt)} »</p>`;
    if (a.clues.length) h += '<ul class="mw-cond">' + a.clues.map(c => `<li class="ok">${esc(c.t)}</li>`).join('') + '</ul>';
    if (message) h += `<p class="hint">${esc(message)}</p>`;
    h += '<h3 class="mw-h3">Diagnostic</h3><div class="mw-btns v">';
    for (const k of examens) {
      if (k === 'valise' && !(J.outils || {}).valise) continue;
      h += btn('x:' + k, NOM_EXAMEN[k], 'ghost sm', a.clues.some(c => c.k === k) || (k !== 'valise' && !p[k]));
    }
    h += '</div><h3 class="mw-h3">Que faire ?</h3><div class="mw-btns v">';
    h += btn('reparer', diagnostique(a) ? reparationNom(p) : 'Réparer (diagnostiquez d\'abord)', '', !diagnostique(a));
    if (p.garage) h += btn('remorquer', 'Remorquer jusqu\'à mon garage (sangle)', 'ghost');
    h += btn('depa', 'Appeler une dépanneuse pour lui', 'ghost');
    h += btn('refuser', 'Le laisser se débrouiller', 'ghost') + '</div>';
    MW.panel('Dépannage : ' + a.nom, h, { onClick: actionDialogue });
  }
  function reparationNom(p) {
    if (p.mode === 'procedure') return 'Réparer : ' + PROCS[p.proc].nom.toLowerCase();
    if (p.mode === 'job') return 'Réparer sur place (vrais gestes)';
    return 'Trop grave pour la route : il faudra le remorquer';
  }
  function actionDialogue(a) {
    const act = actif();
    if (!act) return;
    if (a === 'accepter') {
      act.etat = 'aide';
      dialogue();
    } else if (a === 'refuser') refuser();
    else if (a.startsWith('x:')) {
      const t = examiner(a.slice(2));
      dialogue(t ? '' : 'Rien de plus à observer.');
    } else if (a === 'reparer') {
      const p = parId(act.id);
      if (p.mode === 'procedure') proc(p.proc, { cible: 'dep' });
      else if (p.mode === 'job') reparer();
      else dialogue('C\'est trop grave pour la route : remorquez la voiture jusqu\'à votre garage, ou appelez une dépanneuse.');
    } else if (a === 'remorquer') remorquer();
    else if (a === 'depa') depanneuse();
  }
  function refuser() {
    const d = etat();
    const a = actif();
    if (!a) return;
    d.stats.refus++;
    dire(a.nom + ' fait signe à quelqu\'un d\'autre.', 'info');
    retirer();
  }

  /* ═══════════ Procédures guidées (câbles, roue, bidon) ═══════════ */
  let procLocale = null; /* procédure du joueur sur sa propre voiture (pas sauvegardée) */
  const procCourante = () => {
    const a = actif();
    return procLocale || (a && a.proc && a.proc.id ? a.proc : null);
  };
  /* matériel absent du coffre ; le carburant n'est requis que jusqu'à ce qu'il soit versé */
  function manque(pr, P) {
    const verse = P && pr.etapes.findIndex(e => e.id === 'verser') < P.faits;
    return pr.besoin.filter(id => MWCAR.tool(id) < 1 || (id === 'bidon' && !verse && MWCAR.conso('carb') < 1));
  }
  function proc(id, opts) {
    const pr = PROCS[id];
    opts = opts || {};
    if (!pr) return false;
    const cible = opts.cible || 'dep';
    const nouvelle = { id, cible, faits: 0, fautes: 0, titre: opts.titre || pr.nom };
    if (cible === 'moi') procLocale = Object.assign(nouvelle, { fin: opts.fin });
    else {
      const a = actif();
      if (!a) return false;
      a.proc = nouvelle;
    }
    procPanel();
    return true;
  }
  function etatProc() {
    const P = procCourante();
    return P ? { id: P.id, faits: P.faits, fautes: P.fautes, cible: P.cible, total: PROCS[P.id].etapes.length } : null;
  }
  function procPanel(message) {
    const P = procCourante();
    if (!P) return;
    const pr = PROCS[P.id];
    const manques = manque(pr, P);
    let h = `<p>${esc(P.titre)} : ${P.faits}/${pr.etapes.length} gestes faits. Faites chaque geste <b>dans le bon ordre</b>.</p>`;
    if (manques.length) {
      h += `<p class="mw-need">Il vous manque dans le coffre : ${manques.map(id => esc(MWCAR.OUTILS[id].nom + (id === 'bidon' ? ' (plein)' : ''))).join(', ')}.</p>`;
    }
    const acc = actif();
    if (pr.proche && P.cible === 'dep' && acc && !MWCAR.voitureProche(acc.x, acc.z, 14)) h += '<p class="mw-need">Votre voiture est trop loin : rapprochez-la de l\'autre (F pour monter, puis redescendre).</p>';
    h += '<div class="mw-btns v">';
    for (const i of pr.affich) {
      const e = pr.etapes[i];
      h += btn('s:' + e.id, (i < P.faits ? '✓ ' : '') + esc(e.txt), 'ghost', i < P.faits || !!manques.length);
    }
    h += '</div>';
    if (message) h += `<p class="hint">${esc(message)}</p>`;
    h += '<div class="mw-btns">' + btn('abandon', 'Arrêter', 'ghost') + '</div>';
    MW.panel('Procédure : ' + pr.nom, h, {
      onClick: a => {
        if (a.startsWith('s:')) {
          const r = etape(a.slice(2));
          if (!r.fini) procPanel(r.msg);
        } else if (a === 'abandon') {
          procLocale = null;
          const act = actif();
          if (act) act.proc = null;
          dialogue();
        }
      },
      wide: true,
    });
  }
  function etape(id) {
    const P = procCourante();
    if (!P) return { ok: false, msg: 'Aucune procédure en cours.', fini: false };
    const pr = PROCS[P.id];
    const i = pr.etapes.findIndex(e => e.id === id);
    if (i < 0) return { ok: false, msg: 'Geste inconnu.', fini: false };
    if (manque(pr, P).length) return { ok: false, msg: 'Il manque du matériel dans le coffre.', fini: false };
    if (i < P.faits) return { ok: false, msg: 'C\'est déjà fait.', fini: false };
    const acc = actif();
    if (pr.proche && P.cible === 'dep' && i === 0 && acc && !MWCAR.voitureProche(acc.x, acc.z, 14)) return { ok: false, msg: 'Votre voiture est trop loin.', fini: false };
    if (i !== P.faits) {
      P.fautes++;
      MW.addMin(3);
      dire('Mauvais geste : ' + pr.faux, 'warn');
      return { ok: false, msg: pr.faux, fini: false };
    }
    const e = pr.etapes[i];
    MW.addMin(e.min);
    P.faits++;
    effetEtape(P, e);
    if (P.faits >= pr.etapes.length) {
      terminerProc(P);
      return { ok: true, msg: 'Terminé.', fini: true };
    }
    return { ok: true, msg: e.txt + ' : fait.', fini: false };
  }
  function effetEtape(P, e) {
    const a = actif();
    if (P.cible === 'dep' && a) {
      if (e.id === 'capots') {
        a.capotOuvert = 1;
        MWCAR.capot(true);
      }
      if (e.id === 'rouge2') tracerCables(true);
      if (e.id === 'debrancher') {
        tracerCables(false);
        a.capotOuvert = 0;
        MWCAR.capot(false);
      }
      if (e.id === 'lever' && scene) scene.voiture.position.y = 0.12;
      if (e.id === 'deposer' && scene && scene.roue) scene.roue.visible = false;
      if (e.id === 'poser' && scene && scene.roue) {
        scene.roue.visible = true;
        scene.roue.scale.y = 1;
        scene.roue.position.y = scene.roue.position.y / 0.78;
        a.pneuRepare = 1;
      }
      if (e.id === 'baisser' && scene) scene.voiture.position.y = 0;
    } else if (P.cible === 'moi') {
      const mesh = MW.playerCar().mesh;
      if (e.id === 'lever' && mesh) mesh.position.y = 0.12;
      if (e.id === 'baisser' && mesh) mesh.position.y = 0;
    }
    if (e.id === 'verser') MWCAR.take('conso', 'carb', 1);
  }
  function terminerProc(P) {
    const a = actif();
    if (P.cible === 'moi') {
      procLocale = null;
      MW.closePanel();
      if (P.fin) P.fin();
      return;
    }
    if (a) a.proc = null;
    if (!a) return;
    recompenser(a, P.fautes);
  }

  /* ═══════════ Réparation avec les vrais gestes ═══════════ */
  const ordre = () => MWJ.jobs().find(c => c.zone === 'route' && c.noir && c.noir.ext === 'dep') || null;
  function prixDe(p, fautes) {
    const niv = niveauJoueur(p);
    const base = rint(p.gain[0], p.gain[1]);
    return Math.max(10, Math.round(base * (1 + 0.06 * (niv - 1)) * (1 - 0.12 * (fautes || 0))));
  }
  function reparer() {
    const a = actif();
    const p = a && parId(a.id);
    if (!a || !p || !p.travaux || ordre()) return null;
    const i = MWCAR.creneauLibre();
    if (i < 0) return null;
    const prix = prixDe(p, 0);
    MWCAR.poser(i, a.x, a.z, a.ry);
    const c = MWJ.spawn({
      noir: { zone: 'route', ext: 'dep', extId: a.id, mod: a.mod, color: a.color, client: a.nom, prix, pos: { x: a.x, z: a.z, ry: a.ry },
        msg: a.nom + ' est soulagé : récompense convenue ' + MW.fmt(prix) + ' en liquide.' },
      travaux: p.travaux, km: rint(40000, 160000), silencieux: true,
    });
    if (!c) {
      dire('Impossible de préparer la voiture ici.', 'warn');
      return null;
    }
    a.jobId = c.id;
    c.st.capot = a.capotOuvert ? 1 : 0;
    if (scene) scene.voiture.visible = false;
    MWJ.L.applyVisual(c, true);
    MW.closePanel();
    dire('Même geste qu\'au garage : approchez-vous du capot ou du dessous (cric et chandelles du coffre). La pièce doit être dans votre inventaire.', 'info');
    return c;
  }
  function finOrdre(job) {
    if (!job || job.ext !== 'dep') return;
    const a = actif();
    if (!a) return;
    a.jobId = null;
    const note = job.note || 3;
    recompenser(a, 0, { prixDeja: true, note, pay: job.pay });
  }
  /* les gestes du joueur sur une voiture de la zone « route » : pas de voisine ni de bruit, mais du temps en plus sous la voiture */
  function geste(c, k, p, m) {
    if (!c || !c.noir) return;
    const sous = !!(p && (p.zone === 'dessous' || p.zone === 'roue')) || k === 'roues' || k === 'lever' || k === 'baisser';
    if (sous && m > 0) MW.addMin(Math.round(m * 0.4));
  }
  function canLift() {
    return MWCAR.cricOK();
  }

  /* ═══════════ Remorquage, dépanneuse, récompense ═══════════ */
  function remorquer() {
    const a = actif();
    const p = a && parId(a.id);
    if (!a || !p || !p.garage) {
      dire('Cette voiture ne se remorque pas jusqu\'à un garage.', 'warn');
      return false;
    }
    if (MWCAR.tool('sangle') < 1) {
      dialogue('Il vous faut une sangle de remorquage dans le coffre (Pièces Auto Express, équipement de dépannage).');
      return false;
    }
    if (!MWCAR.voitureProche(a.x, a.z, 14)) {
      dialogue('Rapprochez votre voiture de la sienne pour l\'attacher (F pour monter, puis redescendre).');
      return false;
    }
    const c = MWJ.spawn({ travaux: p.garage, silencieux: false });
    if (!c) {
      dialogue('Vous n\'avez pas de garage où l\'emmener : il faut être embauché (ou avoir un garage) et avoir un pont de libre.');
      return false;
    }
    const z = MW.zone(c.zone);
    const d = etat();
    MW.closePanel();
    MW.addMin(35);
    const r = z && z.ry != null ? z.ry : 0;
    const x = z.porte.x + Math.sin(r) * 6;
    const zz = z.porte.z + Math.cos(r) * 6;
    MW.teleport(x, zz, r + Math.PI);
    MW.S.car.x = x;
    MW.S.car.z = zz;
    MW.S.car.ry = r + Math.PI;
    d.stats.remorques++;
    const gratif = rint(12, 25);
    MW.money(gratif, 'Remorquage de ' + a.nom);
    d.stats.gains += gratif;
    MW.S.rep = Math.max(0, Math.min(100, (MW.S.rep || 0) + 1.5));
    dire(a.nom + ' est remorqué jusqu\'à ' + (z.court || 'votre garage') + ' : sa voiture est maintenant un client du garage. Gratification : ' + MW.fmt(gratif) + '.', 'good');
    nettoyerSans();
    return true;
  }
  function nettoyerSans() {
    const d = etat();
    tracerCables(false);
    retirerScene();
    d.actif = null;
    d.next = absT() + rint(120, 360);
  }
  function depanneuse() {
    const a = actif();
    if (!a) return false;
    const d = etat();
    MW.closePanel();
    MW.addMin(25);
    const gratif = rint(6, 14);
    MW.money(gratif, 'Merci de ' + a.nom);
    d.stats.dep++;
    d.stats.gains += gratif;
    MW.S.rep = Math.max(0, Math.min(100, (MW.S.rep || 0) + 0.5));
    donnerXp(parId(a.id).comp, 2);
    dire('Vous restez avec ' + a.nom + ' jusqu\'à l\'arrivée de la dépanneuse. Il vous laisse ' + MW.fmt(gratif) + ' pour votre aide.', 'good');
    retirer();
    return true;
  }
  function donnerXp(comp, n) {
    if (!comp || !(n > 0)) return;
    const avant = MWJ.level(comp);
    MW.S.xp[comp] = (MW.S.xp[comp] || 0) + n;
    const apres = MWJ.level(comp);
    if (apres > avant) dire('Niveau ' + apres + ' en ' + (MWJ.SK_NOM[comp] || comp).toLowerCase() + ' !', 'good');
  }
  function recompenser(a, fautes, extra) {
    const d = etat();
    const p = parId(a.id);
    const dejaPaye = extra && extra.prixDeja;
    let gain = 0;
    if (!dejaPaye) {
      gain = prixDe(p, fautes);
      MW.money(gain, 'Dépannage : ' + a.nom);
      donnerXp(p.comp, p.xp);
    } else gain = extra.pay || 0;
    d.stats.aidees++;
    d.stats.gains += gain;
    const rep = fautes ? 0.8 : 1.6;
    MW.S.rep = Math.max(0, Math.min(100, (MW.S.rep || 0) + rep));
    let fidele = false;
    if (rnd() < 0.3) {
      fidele = true;
      d.fideles.push({ nom: a.nom, jour: MW.S.day });
      d.stats.fideles++;
    }
    dire(a.nom + ' repart, soulagé : « Merci infiniment ! » ' + (gain ? 'Récompense : ' + MW.fmt(gain) + '. ' : '')
      + (fautes ? 'Quelques erreurs de manipulation ont réduit votre récompense. ' : '')
      + (fidele ? 'Il passera sûrement au garage.' : ''), 'good');
    MW.emit('depFini', a, gain);
    retirer();
  }
  /* un automobiliste dépanné repasse au garage : un client ordinaire */
  function jourNouveau() {
    const d = etat();
    if (!d || !d.fideles.length || rnd() > 0.5) return;
    const f = d.fideles.shift();
    const c = MWJ.spawn({ silencieux: true });
    if (c) dire(f.nom + ', que vous aviez dépanné, repasse au garage avec sa voiture.', 'good');
  }

  /* ═══════════ Cycle de vie ═══════════ */
  const api = {
    hasard: true, PANNES, PROCS, state: etat, actif, creer, where, retirer, refuser, dialogue, examiner, proc, etape, reparer, remorquer, depanneuse,
    geste, canLift, procEtat: etatProc, addSites: fn => fournisseurs.push(fn), ordre,
  };
  function planifier() {
    const d = etat();
    if (d.next == null) d.next = absT() + rint(150, 400);
  }
  function surMinute() {
    const d = etat();
    if (!d || MWJ.state().stats.rendues < 1) return;
    planifier();
    const a = d.actif;
    if (a) {
      const age = absT() - a.depuis;
      if (!ordre() && !procCourante() && ((age > 300) || (age > 90 && dsJoueur(a.x, a.z) > 260))) retirer();
      return;
    }
    if (!api.hasard || absT() < d.next) return;
    if (joueur().zone && MW.zone(joueur().zone) && MW.zone(joueur().zone).interior) return;
    if (!creer()) d.next = absT() + 20;
  }
  function reconstruire() {
    const d = etat();
    if (!d) return;
    scene = null;
    procLocale = null;
    if (d.actif) {
      batir(d.actif);
      ancrerInteraction();
      const c = ordre();
      if (c) {
        MWCAR.poser(c.pont, d.actif.x, d.actif.z, d.actif.ry);
        MWJ.rebuild(c);
        if (scene) scene.voiture.visible = false;
      }
    }
  }
  MW.on('start', () => {
    etat();
    reconstruire();
  });
  MW.on('minute', surMinute);
  MW.on('day', jourNouveau);
  MW.on('jobDone', finOrdre);
  MW.on('tick', dt => {
    if (!MW.S) return;
    animerScene(dt);
    const a = actif();
    if (a && inter) ancrerInteraction();
  });
  creerInteraction();
  /* [conduite] la voiture en panne encaisse les chocs selon sa masse (js/40p) */
  if (MWPHYS.ajouterVehicules) {
    MWPHYS.ajouterVehicules({
      liste: () => (scene && scene.corps ? [scene.corps] : []),
      decrire: (c, d) => Object.assign(d, { x: c.x, z: c.z, ry: c.ry, L: c.L, W: c.W, m: c.m, vx: c.choc ? c.choc.vx : 0, vz: c.choc ? c.choc.vz : 0, absolu: false }),
      apres: () => suivreCorps(actif()),
    });
  }
  window.__mwdep = api;
  return api;
})();
