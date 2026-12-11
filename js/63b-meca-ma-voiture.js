'use strict';
/* ───────────── Mode « Mécanicien » — MA VOITURE : capot, niveaux, coffre, usure, pannes ─────────────
   La voiture du joueur peut être soignée PARTOUT, sans pont élévateur : garée dans la rue, sur un parking ou devant chez soi,
   on s'approche de son capot (E « Ma voiture ») ou de son coffre (E « Coffre »).

   · Capot : il s'ouvre pour de vrai sur le maillage de la voiture ; on contrôle les niveaux (huile à la jauge : tirer, essuyer, remettre,
     lire ; liquide de refroidissement, lave-glace, liquide de frein) et on fait l'appoint avec ce qu'on a dans le coffre.
   · Atelier de rue : vidange, batterie, ampoules, essuie-glaces, plaquettes… avec les VRAIS GESTES de js/46 (MWG) : la voiture devient
     un ordre de travail de la zone « route » (comme la cour de js/43, sans pont : la vidange et le dessous demandent le cric et les
     chandelles du coffre). La voiture du joueur est alors remplacée par la voiture de l'ordre, au même endroit ; si le joueur remonte
     au volant, le travail est interrompu.
   · Coffre : outils de dépannage (câbles, cric et chandelles, bidon de carburant, compresseur, triangle, roue de secours, sangle),
     consommables (huile, lave-glace, liquide de refroidissement, liquide de frein) et pièces. Les achats se font au magasin
     « Pièces Auto Express » (E devant la vitrine) ; les pièces se rangent depuis l'inventaire, ou depuis le stock du lieu où l'on est
     (js/59, MWST). Les pièces du coffre passent dans l'inventaire au début d'un travail.
   · Usure : kilométrage (1 m conduit = 0,025 km), huile, pneus, plaquettes, ampoules, essuie-glaces, batterie, liquides. Négligée, la
     voiture tombe en panne (huile, surchauffe, crevaison, batterie à plat) : le moteur se coupe (MW.drv.eng = 0) jusqu'au dépannage.
   La zone « route » (emplacements 0 = ma voiture, 1 = automobiliste en panne de js/63) est partagée avec MWDEP.
   S'appuie sur MW (40), MWJ (41), MWC (42, voiture du joueur) ; MWCARS, MWTUNE, MWST, MWDEP sont facultatifs.

   ═══ API `MWCAR` (aussi `window.__mwcar`) ═══
   MWCAR.state()                  MW.S.ma (complété) : {km, kmHuile, huile, refroid, lave, frein, pneus, plaq, ampoules, essuie, batt, capot, panne, coffre}
   MWCAR.menu() / .coffre() / .boutique()   ouvrent les panneaux (menu de la voiture, coffre, magasin d'équipement)
   MWCAR.capot(ouvrir)            ouvre / ferme le capot de la voiture garée (animation) ; MWCAR.capotOuvert()
   MWCAR.addKm(km)                fait vieillir la voiture (tests) ; MWCAR.set(patch) règle des champs de l'état (tests)
   MWCAR.tool(id) / .conso(id) / .piece(id)   quantités dans le coffre ; MWCAR.give(genre,id,n) range, MWCAR.take(genre,id,n) retire → vrai si possible
   MWCAR.OUTILS / .CONSO          catalogues {id:{nom,prix,txt}} ; MWCAR.buy(genre,id) achète au prix du catalogue (hors de portée du magasin aussi : tests)
   MWCAR.appoint(kind)            verse un consommable du coffre dans la voiture (huile | refroid | lave | frein) → {ok, msg}
   MWCAR.travail(kind)            commence un travail avec les vrais gestes (vidange | batterie | ampoules | essuie | plaquettes | freins) → ordre ou null
   MWCAR.travailEnCours()         ordre de travail de ma voiture (zone route, emplacement 0) ou null ; MWCAR.arreterTravail()
   MWCAR.panne() / .depanneuse()  panne en cours {id,nom,txt} ou null ; appel d'une dépanneuse → vrai si acceptée (coûte de l'argent ;
                                  seulement voiture arrêtée, joueur à pied et à plus de MWCAR.DISTANCE_DEPANNEUSE m ; la voiture seule
                                  arrive devant le garage après MWCAR.DELAI_DEPANNEUSE minutes de jeu, le joueur n'est pas déplacé)
   MWCAR.peutRemorquer()          {ok, raison} : la dépanneuse est-elle possible maintenant ? MWCAR.depanneuseVue() : panneau (fiche U)
   MWCAR.reparerPanne(id)         remet la voiture en route (tests ; le jeu passe par appoint, roue de secours…)
   MWCAR.zone                     zone « route » {id, ponts:[{x,z,ry}], libres} ; MWCAR.poser(i,x,z,ry) déplace un emplacement
   Données sauvegardées : MW.S.ma = {v:1, km, kmHuile, huile, refroid, lave, frein, pneus, plaq, ampoules, essuie, batt, capot, panne,
   remorquage ({arrivee (minute absolue), garage, x, z, ry} pendant que la dépanneuse emmène la voiture, sinon null),
   coffre:{outils:{id:n}, conso:{id:n}, pieces:{id:n}}, avert:{}} (toutes les jauges sont en % ; une ancienne sauvegarde reçoit des valeurs neuves). */
const MWCAR = (() => {
  const T = MW.THREE;
  const KM_PAR_METRE = 0.025;
  const COFFRE_PIECES_MAX = 10;

  /* usure en points de pourcentage par km conduit */
  const USURE = {
    huile: 1 / 120, pneus: 1 / 450, plaq: 1 / 350, ampoules: 1 / 1200, essuie: 1 / 260,
    batt: 1 / 1800, refroid: 1 / 800, lave: 1 / 500, frein: 1 / 1500,
  };

  /* ═══════════ Catalogues du coffre ═══════════ */
  const OUTILS = {
    cables: { nom: 'Câbles de démarrage', prix: 25, txt: 'Faire repartir une voiture à la batterie à plat.' },
    cric: { nom: 'Cric rouleur et chandelles', prix: 80, txt: 'Lever la voiture hors garage : vidange, roues, dessous.' },
    compresseur: { nom: 'Compresseur 12 V', prix: 35, txt: 'Regonfler un pneu.' },
    triangle: { nom: 'Triangle de signalisation', prix: 12, txt: 'Signaler une voiture arrêtée (et la vôtre).' },
    roue: { nom: 'Roue de secours', prix: 60, txt: 'Remplacer un pneu crevé.' },
    sangle: { nom: 'Sangle de remorquage', prix: 22, txt: 'Remorquer une voiture jusqu\'à votre garage.' },
    bidon: { nom: 'Bidon de carburant vide', prix: 15, txt: 'Se range dans le coffre ; se remplit avec un bidon de carburant (5 L).' },
  };
  const CONSO = {
    carb: { nom: 'Carburant (5 L)', prix: 12, txt: 'Dépanner une panne sèche (il faut un bidon).' },
    huile: { nom: 'Huile moteur (1 L)', prix: 9, txt: 'Appoint d\'huile : 1 L remonte le niveau de 25 %.' },
    refroid: { nom: 'Liquide de refroidissement (1 L)', prix: 8, txt: 'Appoint du vase d\'expansion.' },
    lave: { nom: 'Lave-glace (1 L)', prix: 4, txt: 'Appoint du réservoir de lave-glace.' },
    frein: { nom: 'Liquide de frein (0,5 L)', prix: 10, txt: 'Appoint du réservoir de frein.' },
  };

  /* travaux possibles dans la rue, avec les gestes de js/46 */
  const TRAVAUX = {
    vidange: { nom: 'Vidange et filtre à huile', ids: ['huile', 'filtre_huile'], cric: true },
    batterie: { nom: 'Remplacer la batterie', ids: ['batterie'], cric: false },
    ampoules: { nom: 'Changer une ampoule', ids: ['ampoules'], cric: false },
    essuie: { nom: 'Changer les essuie-glaces', ids: ['essuie'], cric: false },
    plaquettes: { nom: 'Plaquettes avant', ids: ['plaq_av'], cric: true },
    freins: { nom: 'Liquide de frein (purge)', ids: ['liquide_frein'], cric: false },
  };
  /* ce que remet à neuf chaque pièce posée */
  const REMISE = { huile: 'huile', filtre_huile: 'huile', batterie: 'batt', ampoules: 'ampoules', essuie: 'essuie', plaq_av: 'plaq', plaq_ar: 'plaq',
    pneus: 'pneus', liquide_frein: 'frein' };

  /* ═══════════ Zone « route » : emplacements de travail posés n'importe où ═══════════ */
  const zone = {
    id: 'route', nom: 'Bord de route', court: 'Route', type: 'route', x: 0, z: 0, w: 8, d: 8, side: 'N', interior: true, ry: 0, n: { x: 0, z: -1 },
    door: { x: 0, z: 0 }, porte: { x: 0, z: 0 }, col: 0x55585c,
    ponts: [{ x: 0, z: 0, ry: 0 }, { x: 0, z: 0, ry: 0 }], libres: 2,
  };
  const zoneAvant = MW.zone;
  MW.zone = id => (id === 'route' ? zone : zoneAvant(id));
  MWJ.regPoints(zone);

  function poser(i, x, z, ry) {
    zone.ponts[i].x = x;
    zone.ponts[i].z = z;
    zone.ponts[i].ry = ry;
  }

  /* ═══════════ État ═══════════ */
  /* état de la vieille voiture de départ : 287 000 km, vidange à faire bientôt, pneus et plaquettes à mi-vie, balais fatigués */
  const VIEILLE = { km: 287400, kmHuile: 11800, huile: 58, refroid: 88, lave: 35, frein: 72, pneus: 46, plaq: 41, ampoules: 92, essuie: 28, batt: 61 };
  function etat() {
    const S = MW.S;
    if (!S) return null;
    if (!S.ma || typeof S.ma !== 'object') S.ma = {};
    const m = S.ma;
    const neuf = { km: 0, kmHuile: 0, huile: 90, refroid: 100, lave: 100, frein: 100, pneus: 100, plaq: 100, ampoules: 100, essuie: 100, batt: 100, capot: 0 };
    /* nouvelle partie avec la voiture de départ (Golf IV de 2001) : gros kilométrage et usure d'une vieille diesel bien roulée.
       Une partie sauvegardée garde ses propres valeurs (seuls les champs absents sont remplis). */
    let depart = false;
    try { depart = typeof m.km !== 'number' && MWC.getCar().id === 'vieille'; } catch (e) { depart = false; }
    if (depart) Object.assign(neuf, VIEILLE);
    for (const k in neuf) if (typeof m[k] !== 'number') m[k] = neuf[k];
    if (m.panne === undefined) m.panne = null;
    if (!m.coffre) m.coffre = {};
    for (const k of ['outils', 'conso', 'pieces']) if (!m.coffre[k]) m.coffre[k] = {};
    if (!m.avert) m.avert = {};
    return m;
  }
  const arrondi = x => Math.round(x * 10) / 10;
  const bornes = x => Math.max(0, Math.min(100, x));
  const dire = (t, g, cle) => MW.toast(t, g || 'info', cle);
  const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));

  /* ═══════════ Coffre ═══════════ */
  const genres = { outil: 'outils', conso: 'conso', piece: 'pieces' };
  function quantite(genre, id) {
    const m = etat();
    return m ? m.coffre[genres[genre]][id] || 0 : 0;
  }
  const tool = id => quantite('outil', id);
  const conso = id => quantite('conso', id);
  const piece = id => quantite('piece', id);
  function nbPieces() {
    const m = etat();
    return Object.values(m.coffre.pieces).reduce((a, b) => a + b, 0);
  }
  function give(genre, id, n) {
    const m = etat();
    n = n || 1;
    if (!m) return false;
    if (genre === 'piece' && nbPieces() + n > COFFRE_PIECES_MAX) return false;
    if (genre === 'outil' && id !== 'bidon' && (m.coffre.outils[id] || 0) >= 1) return false;
    const rang = m.coffre[genres[genre]];
    rang[id] = (rang[id] || 0) + n;
    return true;
  }
  function take(genre, id, n) {
    const m = etat();
    n = n || 1;
    if (!m || quantite(genre, id) < n) return false;
    const rang = m.coffre[genres[genre]];
    rang[id] -= n;
    if (rang[id] <= 0) delete rang[id];
    return true;
  }
  function buy(genre, id) {
    const cat = genre === 'outil' ? OUTILS : CONSO;
    const art = cat[id];
    if (!art) return false;
    if (MW.S.money < art.prix) {
      dire('Pas assez d\'argent.', 'warn');
      return false;
    }
    if (!give(genre, id, 1)) {
      dire(genre === 'outil' ? 'Vous avez déjà cet outil dans le coffre.' : 'Le coffre est plein.', 'warn');
      return false;
    }
    MW.money(-art.prix, 'Équipement : ' + art.nom);
    return true;
  }

  /* ═══════════ La voiture garée : maillage, capot ═══════════ */
  const voiture = () => MW.playerCar();
  function maillage() {
    const v = voiture();
    return v && v.mesh;
  }
  let capotAng = 0;
  function capot(ouvrir) {
    const m = etat();
    if (!m) return;
    if (MW.player().inCar) ouvrir = false;
    m.capot = ouvrir ? 1 : 0;
    const c = travailEnCours();
    if (c && !!c.st.capot !== !!ouvrir) {
      c.st.capot = ouvrir ? 1 : 0;
      MWJ.L.applyVisual(c);
    }
  }
  function animerCapot(dt) {
    const m = etat();
    const mesh = maillage();
    if (!m || !mesh) return;
    const capotMesh = mesh.getObjectByName('hood');
    if (!capotMesh) return;
    const cible = m.capot ? -1 : 0;
    if (Math.abs(capotAng - cible) > 0.002) {
      capotAng += Math.max(-dt * 2.5, Math.min(dt * 2.5, cible - capotAng));
      capotMesh.rotation.x = capotAng;
    }
  }

  /* ═══════════ Usure et pannes ═══════════ */
  const PANNES = {
    huile: { nom: 'Plus d\'huile', txt: 'Le voyant d\'huile est rouge : le moteur s\'est coupé avant la casse. Faites l\'appoint d\'huile.' },
    surchauffe: { nom: 'Surchauffe', txt: 'De la vapeur sort du capot : le moteur a surchauffé. Laissez refroidir, puis refaites le niveau de liquide de refroidissement.' },
    crevaison: { nom: 'Pneu crevé', txt: 'Un pneu est à plat. Il faut changer la roue (roue de secours et cric) ou appeler une dépanneuse.' },
    batterie: { nom: 'Batterie à plat', txt: 'Le démarreur ne tourne plus : la batterie est vide. Il faut des câbles et une autre voiture, ou une dépanneuse.' },
  };
  let derniere = null;
  function suivreKm() {
    const m = etat();
    const v = voiture();
    if (!m || !v) return;
    const p = { x: v.x, z: v.z };
    if (derniere && MW.player().inCar) {
      const d = Math.hypot(p.x - derniere.x, p.z - derniere.z);
      if (d > 0 && d < 40) ajouterKm(d * KM_PAR_METRE);
    }
    derniere = p;
  }
  function ajouterKm(km) {
    const m = etat();
    if (!m || !(km > 0)) return;
    m.km = arrondi(m.km + km);
    m.kmHuile = arrondi(m.kmHuile + km);
    for (const k in USURE) m[k] = bornes(m[k] - km * USURE[k]);
    verifierPanne();
  }
  function verifierPanne() {
    const m = etat();
    if (!m || m.panne) return;
    const seuils = [['huile', 'huile', 4], ['refroid', 'surchauffe', 4], ['pneus', 'crevaison', 3], ['batt', 'batterie', 2]];
    for (const [jauge, id, seuil] of seuils) {
      if (m[jauge] <= seuil) {
        declarerPanne(id);
        return;
      }
    }
    avertir('huile', 25, 'Le niveau d\'huile est bas : pensez à contrôler la jauge (capot, E).');
    avertir('refroid', 25, 'Le liquide de refroidissement baisse : pensez à vérifier le vase d\'expansion.');
    avertir('plaq', 15, 'Les plaquettes de frein sont presque usées : le freinage s\'en ressent.');
    avertir('pneus', 20, 'Vos pneus sont très usés : une crevaison est possible.');
  }
  function avertir(jauge, seuil, texte) {
    const m = etat();
    if (m[jauge] <= seuil && !m.avert[jauge]) {
      m.avert[jauge] = 1;
      dire(texte, 'warn');
    }
    if (m[jauge] > seuil + 10) delete m.avert[jauge];
  }
  function declarerPanne(id) {
    const m = etat();
    m.panne = { id, nom: PANNES[id].nom, txt: PANNES[id].txt, jour: MW.S.day };
    dire('Panne : ' + PANNES[id].nom + '. ' + PANNES[id].txt, 'crit');
    MW.emit('maPanne', m.panne);
  }
  function reparerPanne(id) {
    const m = etat();
    if (!m || !m.panne || (id && m.panne.id !== id)) return false;
    const p = m.panne.id;
    if (p === 'huile') m.huile = Math.max(m.huile, 60);
    if (p === 'surchauffe') m.refroid = Math.max(m.refroid, 80);
    if (p === 'crevaison') m.pneus = Math.max(m.pneus, 70);
    if (p === 'batterie') m.batt = Math.max(m.batt, 60);
    m.panne = null;
    refaireMoteur();
    dire('Votre voiture redémarre.', 'good');
    return true;
  }
  function refaireMoteur() {
    if (typeof MWTUNE !== 'undefined' && MWTUNE.refreshDrv) MWTUNE.refreshDrv();
  }
  /* à chaque image : une voiture en panne ne démarre pas ; des plaquettes usées freinent mal */
  function appliquerConduite() {
    const m = etat();
    const D = MW.drv;
    if (!m || !D) return;
    if (m.panne) D.eng = 0;
    else if (m.plaq < 12 && D.brk > 0) D.brk = D.brk * (0.55 + m.plaq / 30);
  }

  /* ═══════════ Appoints ═══════════ */
  const APPOINTS = {
    huile: { jauge: 'huile', conso: 'huile', gain: 25, nom: 'huile' },
    refroid: { jauge: 'refroid', conso: 'refroid', gain: 30, nom: 'liquide de refroidissement' },
    lave: { jauge: 'lave', conso: 'lave', gain: 40, nom: 'lave-glace' },
    frein: { jauge: 'frein', conso: 'frein', gain: 30, nom: 'liquide de frein' },
  };
  function appoint(kind) {
    const m = etat();
    const a = APPOINTS[kind];
    if (!m || !a) return { ok: false, msg: 'Appoint inconnu.' };
    if (!m.capot) return { ok: false, msg: 'Ouvrez d\'abord le capot.' };
    if (conso(a.conso) < 1) return { ok: false, msg: 'Il n\'y a pas de ' + a.nom + ' dans le coffre : achetez-en chez Pièces Auto Express.' };
    if (m[a.jauge] >= 98) return { ok: false, msg: 'Le niveau est déjà au maximum : n\'en rajoutez pas.' };
    take('conso', a.conso, 1);
    const avant = m[a.jauge];
    m[a.jauge] = Math.min(100, m[a.jauge] + a.gain);
    MW.addMin(2);
    if (kind === 'huile' && m.panne && m.panne.id === 'huile') reparerPanne('huile');
    if (kind === 'refroid' && m.panne && m.panne.id === 'surchauffe') {
      MW.addMin(30);
      reparerPanne('surchauffe');
    }
    return { ok: true, msg: 'Appoint de ' + a.nom + ' : ' + Math.round(avant) + ' % → ' + Math.round(m[a.jauge]) + ' %.' };
  }

  /* ═══════════ Atelier de rue : les vrais gestes de js/46 sur ma voiture ═══════════ */
  const travailEnCours = () => MWJ.jobs().find(c => c.zone === 'route' && c.noir && c.noir.ext === 'moi') || null;
  const cheminDe = () => {
    try {
      return MWC.getCar();
    } catch (e) {
      return { id: 'vieille', model: 'golf4', kind: 'berline', color: 0x2b3a5c, nom: 'Votre voiture' };
    }
  };
  function modeleTuple() {
    const cc = cheminDe();
    try {
      if (typeof MWCARS !== 'undefined' && MWCARS.get(cc.model)) return MWCARS.tuple(cc.model);
    } catch (e) { /* modèle absent du catalogue : repli ci-dessous */ }
    return ['Votre', cc.nom || 'voiture', cc.kind || 'citadine', null];
  }
  function creneauLibre() {
    for (let i = 0; i < zone.libres; i++) {
      if (!MWJ.jobs().some(c => c.zone === 'route' && c.pont === i)) return i;
    }
    return -1;
  }
  function travail(kind) {
    const m = etat();
    const t = TRAVAUX[kind];
    if (!m || !t) return null;
    if (MW.player().inCar) {
      dire('Descendez de la voiture (F) pour travailler dessus.', 'warn');
      return null;
    }
    if (travailEnCours()) {
      dire('Un travail est déjà en cours sur votre voiture.', 'warn');
      return null;
    }
    if (t.cric && tool('cric') < 1) {
      dire('Ce travail passe sous la voiture : il faut le cric et les chandelles (Pièces Auto Express, équipement de dépannage).', 'warn');
      return null;
    }
    const i = creneauLibre();
    if (i < 0) return null;
    const v = voiture();
    poser(i, v.x, v.z, v.ry);
    const cc = cheminDe();
    const c = MWJ.spawn({
      noir: { zone: 'route', ext: 'moi', extId: kind, mod: modeleTuple(), color: cc.color, client: 'Vous', prix: 0, pos: { x: v.x, z: v.z, ry: v.ry },
        msg: 'C\'est votre propre voiture : aucun paiement, mais elle est en bon état.' },
      travaux: t.ids, km: Math.max(500, Math.round(m.km) + 20000), silencieux: true,
    });
    if (!c) return null;
    for (const id of t.ids) {
      if (piece(id) > 0 && MWJ.L.invAdd({ k: 'neuve', id, src: 'coffre' })) take('piece', id, 1);
    }
    c.st.capot = m.capot ? 1 : 0;
    cacherVoiture(true);
    MWJ.L.applyVisual(c, true);
    dire(t.nom + ' : approchez-vous de la voiture (capot, dessous, roues). Les pièces du coffre sont dans votre inventaire.', 'info');
    return c;
  }
  function cacherVoiture(oui) {
    const mesh = maillage();
    if (mesh) mesh.visible = !oui;
  }
  function arreterTravail() {
    const c = travailEnCours();
    if (!c) return;
    const m = etat();
    m.capot = c.st.capot ? 1 : 0;
    MWJ.remove(c, true);
    cacherVoiture(false);
    capotAng = m.capot ? -1 : 0;
    const mesh = maillage();
    const cm = mesh && mesh.getObjectByName('hood');
    if (cm) cm.rotation.x = capotAng;
  }
  function travailRendu(job) {
    if (!job || job.ext !== 'moi') return;
    const m = etat();
    for (const id of job.travaux || []) {
      const j = REMISE[id];
      if (j) m[j] = 100;
      if (id === 'huile') {
        m.kmHuile = 0;
        m.huile = 100;
      }
    }
    if (m.panne) {
      const reparable = { huile: ['huile'], crevaison: ['pneus'], batterie: ['batterie'] }[m.panne.id] || [];
      if (reparable.some(id => (job.travaux || []).includes(id))) reparerPanne();
    }
    cacherVoiture(false);
    m.capot = 0;
    capotAng = 0;
    const mesh = maillage();
    const cm = mesh && mesh.getObjectByName('hood');
    if (cm) cm.rotation.x = 0;
    verifierPanne();
  }
  /* gestes de js/43 déléguées par MWDEP : la voiture du joueur n'a pas de voisine ni de bruit */
  function cricOK() {
    if (tool('cric') > 0) return true;
    dire('Pas de pont ici : il faut le cric et les chandelles dans le coffre (Pièces Auto Express).', 'warn');
    return false;
  }

  /* ═══════════ Dépanneuse : remorque la voiture (seule) devant un garage ═══════════
     Demande du joueur : ce n'est pas une téléportation. On ne l'appelle que si la voiture est arrêtée, que le joueur n'est pas au
     volant et qu'il est loin d'elle (à côté, il la répare lui-même : coffre, roue de secours, câbles…). La voiture arrive devant le
     garage après un délai (minutes de jeu) ; le joueur reste où il est, un repère sur la carte lui montre où aller la chercher. */
  const PRIX_DEPANNEUSE = 90;
  const DISTANCE_DEPANNEUSE = 30;      /* m : en deçà, on est « à côté » de sa voiture */
  const DELAI_DEPANNEUSE = 40;         /* minutes de jeu entre l'appel et l'arrivée de la voiture au garage */
  const minuteAbsolue = () => MW.S.day * 1440 + MW.S.min;
  /* garage de destination : un garage du joueur s'il en a un (« À vous » sur la carte), sinon le plus proche de la voiture */
  function garageProche() {
    const v = voiture();
    let meilleur = null;
    let dist = 1e9;
    for (const z of MW.zones) {
      if (z.type !== 'garage' || !z.porte) continue;
      const d = Math.hypot(z.porte.x - v.x, z.porte.z - v.z) - (z.mapTag === 'À vous' ? 1e6 : 0);
      if (d < dist) {
        dist = d;
        meilleur = z;
      }
    }
    return meilleur;
  }
  /* peut-on appeler la dépanneuse pour sa voiture ? → {ok, raison} */
  function peutRemorquer() {
    const m = etat();
    const v = voiture();
    if (!m || !v) return { ok: false, raison: 'Pas de voiture.' };
    if (m.remorquage) return { ok: false, raison: 'La dépanneuse est déjà en route.' };
    if (travailEnCours()) return { ok: false, raison: 'Un travail est en cours sur la voiture : terminez-le d\'abord.' };
    const p = MW.player();
    if (p.inCar || Math.abs(v.speed || 0) > 0.3) {
      return { ok: false, raison: 'Arrêtez la voiture et éloignez-vous : la dépanneuse vient la chercher quand vous n\'êtes pas avec elle.' };
    }
    if (Math.hypot(p.x - v.x, p.z - v.z) < DISTANCE_DEPANNEUSE) {
      return { ok: false, raison: 'Vous êtes à côté : réparez-la vous-même (coffre, roue de secours, câbles…).' };
    }
    if (MW.S.money < PRIX_DEPANNEUSE) return { ok: false, raison: 'Une dépanneuse coûte ' + MW.fmt(PRIX_DEPANNEUSE) + ' : vous n\'avez pas assez.' };
    return { ok: true, raison: '' };
  }
  /* appel : l'argent est débité tout de suite, la voiture arrive au garage après DELAI_DEPANNEUSE minutes de jeu */
  function depanneuse() {
    const verdict = peutRemorquer();
    if (!verdict.ok) {
      dire(verdict.raison, 'warn');
      return false;
    }
    const z = garageProche();
    if (!z) return false;
    MW.money(-PRIX_DEPANNEUSE, 'Dépanneuse');
    const r = z.ry != null ? z.ry : 0;
    etat().remorquage = {
      arrivee: minuteAbsolue() + DELAI_DEPANNEUSE, garage: z.court || z.nom,
      x: z.porte.x + Math.sin(r) * 5, z: z.porte.z + Math.cos(r) * 5, ry: r + Math.PI,
    };
    dire('Dépanneuse appelée : elle emmène votre voiture devant ' + (z.court || z.nom) + ' (environ ' + DELAI_DEPANNEUSE + ' min).', 'info', 'depanneuse');
    return true;
  }
  /* arrivée : la voiture seule est posée devant le garage, la panne réparée, un repère montre où elle est */
  function suivreRemorquage() {
    const m = etat();
    const q = m && m.remorquage;
    if (!q || minuteAbsolue() < q.arrivee) return;
    m.remorquage = null;
    if (MW.player().inCar) return;   /* le joueur est revenu la chercher et l'a déjà reprise : on annule */
    MW.S.car.x = q.x;
    MW.S.car.z = q.z;
    MW.S.car.ry = q.ry;
    if (m.panne) reparerPanne();
    MW.setMarker({ x: q.x, z: q.z }, 'Ma voiture');
    dire('Votre voiture est devant ' + q.garage + ', remise en route : allez la chercher (repère sur la carte).', 'good', 'depanneuse');
  }
  /* petit panneau, ouvert depuis la fiche « Ma voiture » (touche U, js/58) : marche même loin de la voiture */
  function depanneuseVue() {
    const m = etat();
    if (!m) return;
    const verdict = peutRemorquer();
    const v = voiture();
    const p = MW.player();
    const loin = Math.round(Math.hypot(p.x - v.x, p.z - v.z));
    let h = m.panne ? `<p class="mw-need"><b>${esc(m.panne.nom)}</b> — ${esc(m.panne.txt)}</p>` : '<p>Votre voiture n\'est pas en panne.</p>';
    h += `<p>Votre voiture est à ${loin} m. La dépanneuse (${MW.fmt(PRIX_DEPANNEUSE)}) l'emmène devant le garage le plus proche ; vous allez la chercher.</p>`;
    if (m.remorquage) h += `<p class="hint">En route vers ${esc(m.remorquage.garage)}.</p>`;
    else if (!verdict.ok) h += `<p class="hint">${esc(verdict.raison)}</p>`;
    h += '<div class="mw-btns">' + btn('depa', 'Appeler la dépanneuse', '', !verdict.ok || !m.panne) + btn('close', 'Fermer', 'ghost') + '</div>';
    MW.panel('Dépanneuse', h, {
      onClick: (a) => {
        if (a === 'depa') {
          MW.closePanel();
          depanneuse();
        } else MW.closePanel();
      },
    });
  }

  /* ═══════════ Panneaux ═══════════ */
  const vue = { nom: 'menu', jauge: 0 };
  function css() {
    if (document.getElementById('mwCarCss')) return;
    const s = document.createElement('style');
    s.id = 'mwCarCss';
    s.textContent = '.mwc-bar{height:12px;border-radius:6px;background:#2a2d34;position:relative;margin:4px 0 8px;overflow:hidden}'
      + '.mwc-bar i{display:block;height:100%;border-radius:6px;background:#4aa86a}.mwc-bar.bas i{background:#d4a017}.mwc-bar.crit i{background:#c0392b}'
      + '.mwc-jauge{height:22px;border-radius:4px;position:relative;margin:8px 0;background:linear-gradient(90deg,#c0392b 0 25%,#d4a017 25% 40%,#4aa86a 40% 100%)}'
      + '.mwc-jauge b{position:absolute;top:-4px;width:4px;height:30px;background:#fff;border-radius:2px}'
      + '.mwc-etat{display:grid;grid-template-columns:1fr 1fr;gap:2px 14px}.mwc-etat small{display:block;opacity:.8}';
    document.head.appendChild(s);
  }
  const btn = (a, t, c, off) => `<button type="button" class="btn ${c || ''}" data-mw="${a}"${off ? ' disabled' : ''}>${t}</button>`;
  function barre(titre, v, aide) {
    const classe = v < 12 ? 'crit' : v < 30 ? 'bas' : '';
    return `<div><span>${esc(titre)} <b>${Math.round(v)} %</b></span><div class="mwc-bar ${classe}"><i style="width:${Math.round(v)}%"></i></div>${aide ? '<small>' + esc(aide) + '</small>' : ''}</div>`;
  }
  const voitureProche = (x, z, r) => {
    const v = voiture();
    return !!v && Math.hypot(v.x - x, v.z - z) <= r;
  };

  function menu() {
    const m = etat();
    if (!m) return;
    css();
    vue.nom = 'menu';
    const cc = cheminDe();
    const c = travailEnCours();
    let h = `<p><b>${esc(cc.nom || 'Votre voiture')}</b> · ${Math.round(m.km).toLocaleString('fr-FR')} km · capot ${m.capot ? 'ouvert' : 'fermé'}</p>`;
    if (m.panne) h += `<p class="mw-need"><b>${esc(m.panne.nom)}</b> — ${esc(m.panne.txt)}</p>`;
    h += '<div class="mwc-etat">' + barre('Pneus', m.pneus) + barre('Plaquettes', m.plaq) + barre('Batterie', m.batt)
      + barre('Ampoules', m.ampoules) + barre('Essuie-glaces', m.essuie) + `<div><span>Huile : <b>${Math.round(m.kmHuile)} km</b> depuis la vidange</span>`
      + '<small>À vidanger tous les 15 000 km.</small></div></div>';
    h += '<div class="mw-btns v">';
    h += btn('capot', m.capot ? 'Fermer le capot' : 'Ouvrir le capot', '', !!c);
    h += btn('niveaux', 'Contrôler les niveaux…', 'ghost', !m.capot || !!c);
    h += btn('travail', 'Atelier de rue (vrais gestes)…', 'ghost', !!c);
    h += btn('coffre', 'Ouvrir le coffre…', 'ghost');
    if (c) h += btn('fin', 'Terminer / reprendre la voiture', 'ghost');
    if (m.panne && m.panne.id === 'crevaison' && typeof MWDEP !== 'undefined') {
      h += btn('roue', 'Changer la roue (roue de secours et cric)', '', tool('roue') < 1 || tool('cric') < 1);
    }
    if (m.panne) {
      const verdict = peutRemorquer();
      h += btn('depa', 'Appeler une dépanneuse (' + MW.fmt(PRIX_DEPANNEUSE) + ')', '', !verdict.ok);
      if (!verdict.ok) h += `<p class="hint">${esc(verdict.raison)}</p>`;
    }
    h += btn('close', 'Fermer', 'ghost') + '</div>';
    MW.panel('Ma voiture', h, { onClick: actionMenu });
  }
  function actionMenu(a) {
    if (a === 'capot') {
      capot(!etat().capot);
      MW.addMin(1);
      menu();
    } else if (a === 'niveaux') niveaux();
    else if (a === 'travail') choixTravail();
    else if (a === 'coffre') coffreVue();
    else if (a === 'fin') {
      arreterTravail();
      menu();
    } else if (a === 'roue') {
      MWDEP.proc('roue', { cible: 'moi', titre: 'Changer la roue de ma voiture', fin: () => reparerPanne('crevaison') });
    } else if (a === 'depa') {
      MW.closePanel();
      depanneuse();
    }
  }

  function niveaux(message) {
    const m = etat();
    css();
    vue.nom = 'niveaux';
    const txtJauge = ['Tirez la jauge d\'huile.', 'Essuyez-la avec un chiffon.', 'Remettez-la à fond, puis ressortez-la pour lire.', ''][vue.jauge];
    const lecture = vue.jauge >= 3 ? `<div class="mwc-jauge"><b style="left:${Math.round(m.huile * 0.96)}%"></b></div>`
      + `<small>Entre les repères MIN (rouge/orange) et MAX (vert, à droite) : ${m.huile < 25 ? 'sous le minimum !' : m.huile < 40 ? 'juste au-dessus du minimum.' : 'niveau correct.'}</small>` : '';
    let h = `<p>Capot ouvert. Appoints disponibles dans le coffre : huile ${conso('huile')}, refroidissement ${conso('refroid')}, lave-glace ${conso('lave')}, frein ${conso('frein')}.</p>`;
    h += `<h3 class="mw-h3">Huile moteur</h3><p>${vue.jauge < 3 ? esc(txtJauge) : 'Lecture de la jauge :'}</p>${lecture}`;
    h += '<div class="mw-btns">' + (vue.jauge < 3 ? btn('jauge', ['Tirer la jauge', 'Essuyer', 'Remettre et relire'][vue.jauge]) : btn('app:huile', 'Verser 1 L d\'huile', '', conso('huile') < 1)) + '</div>';
    h += '<h3 class="mw-h3">Liquides</h3>';
    for (const [k, nom] of [['refroid', 'Liquide de refroidissement (vase d\'expansion)'], ['lave', 'Lave-glace'], ['frein', 'Liquide de frein']]) {
      h += barre(nom, m[k]) + '<div class="mw-btns">' + btn('app:' + k, 'Faire l\'appoint', 'ghost sm', conso(APPOINTS[k].conso) < 1) + '</div>';
    }
    if (message) h += `<p class="hint">${esc(message)}</p>`;
    h += '<div class="mw-btns">' + btn('retour', 'Retour', 'ghost') + '</div>';
    MW.panel('Niveaux', h, {
      onClick: a => {
        if (a === 'jauge') {
          vue.jauge++;
          if (vue.jauge === 3) MW.addMin(1);
          niveaux();
        } else if (a.startsWith('app:')) {
          const r = appoint(a.slice(4));
          niveaux(r.msg);
        } else if (a === 'retour') {
          vue.jauge = 0;
          menu();
        }
      },
    });
  }

  function choixTravail() {
    css();
    vue.nom = 'travail';
    let h = '<p>Les mêmes gestes qu\'au garage, mais sans pont : le dessous demande le cric et les chandelles du coffre. Les pièces du coffre passent dans l\'inventaire.</p>';
    h += '<div class="mw-btns v">';
    for (const k in TRAVAUX) {
      const t = TRAVAUX[k];
      const manque = t.ids.filter(id => piece(id) < 1).map(id => MWJ.PARTS[id] ? MWJ.PARTS[id].nom : id);
      const note = (t.cric ? ' · cric et chandelles' : '') + (manque.length ? ' · pièces à prévoir : ' + manque.join(', ') : ' · pièces dans le coffre');
      h += btn('t:' + k, esc(t.nom) + '<small>' + esc(note) + '</small>', 'ghost', t.cric && tool('cric') < 1);
    }
    h += btn('retour', 'Retour', 'ghost') + '</div>';
    MW.panel('Atelier de rue', h, {
      onClick: a => {
        if (a.startsWith('t:')) {
          MW.closePanel();
          travail(a.slice(2));
        } else if (a === 'retour') menu();
      },
    });
  }

  function coffreVue(message) {
    const m = etat();
    css();
    vue.nom = 'coffre';
    let h = '<h3 class="mw-h3">Outils de dépannage</h3><ul class="mw-cond">';
    for (const id in OUTILS) {
      const n = tool(id);
      h += `<li class="${n ? 'ok' : 'no'}">${esc(OUTILS[id].nom)} : <b>${n ? 'dans le coffre' : 'absent'}</b>${id === 'bidon' && n ? ' · ' + conso('carb') + ' × 5 L de carburant' : ''}<br><small>${esc(OUTILS[id].txt)}</small></li>`;
    }
    h += '</ul><h3 class="mw-h3">Consommables</h3><ul class="mw-cond">';
    for (const id in CONSO) h += `<li>${esc(CONSO[id].nom)} : <b>${conso(id)}</b></li>`;
    h += `</ul><h3 class="mw-h3">Pièces (${nbPieces()}/${COFFRE_PIECES_MAX})</h3><ul class="mw-cond">`;
    const ids = Object.keys(m.coffre.pieces);
    h += ids.length ? ids.map(id => `<li>${esc(MWJ.PARTS[id] ? MWJ.PARTS[id].nom : id)} × ${m.coffre.pieces[id]} ${btn('prendre:' + id, 'Prendre', 'ghost sm')}</li>`).join('') : '<li>Aucune pièce.</li>';
    h += '</ul>';
    const inv = MWJ.inv ? MW.S.inv : [];
    const rangeables = inv.map((it, i) => ({ it, i })).filter(x => x.it && x.it.k === 'neuve');
    if (rangeables.length) {
      h += '<h3 class="mw-h3">Ranger depuis l\'inventaire</h3><div class="mw-btns">';
      h += rangeables.map(x => btn('ranger:' + x.i, esc(MWJ.PARTS[x.it.id] ? MWJ.PARTS[x.it.id].nom : x.it.id), 'ghost sm')).join('') + '</div>';
    }
    const lieu = lieuStock();
    if (lieu) {
      h += `<h3 class="mw-h3">Stock : ${esc(lieu.nom)}</h3><div class="mw-btns">`;
      h += lieu.ids.map(id => btn('stock:' + id, esc((MWJ.PARTS[id] ? MWJ.PARTS[id].nom : id) + ' (' + MWST.qty(lieu.id, id) + ')'), 'ghost sm')).join('') + '</div>';
    }
    if (message) h += `<p class="hint">${esc(message)}</p>`;
    h += '<div class="mw-btns">' + btn('retour', 'Retour', 'ghost') + btn('close', 'Fermer', 'ghost') + '</div>';
    MW.panel('Coffre de la voiture', h, { onClick: actionCoffre, wide: true });
  }
  /* le stock (js/59) du lieu où l'on se trouve : garage de l'atelier ou studio, s'il a des pièces utiles au dépannage */
  function lieuStock() {
    if (typeof MWST === 'undefined') return null;
    const z = MW.player().zone;
    const p = MW.player();
    const proches = MW.zones.filter(q => q.porte && Math.hypot(q.porte.x - p.x, q.porte.z - p.z) < 14 && /^(garage|appart|loge)/.test(q.id));
    const lieu = z && /^(garage|appart|loge)/.test(z) ? z : proches.length ? proches[0].id : null;
    if (!lieu) return null;
    let ids = [];
    try {
      const st = MWST.get(lieu);
      ids = Object.keys(st.parts || {}).filter(id => st.parts[id] > 0 && ['huile', 'filtre_huile', 'batterie', 'ampoules', 'essuie', 'plaq_av', 'pneus', 'liquide_frein'].includes(id));
    } catch (e) {
      return null;
    }
    return ids.length ? { id: lieu, nom: MW.zone(lieu) ? MW.zone(lieu).nom : lieu, ids } : null;
  }
  function actionCoffre(a) {
    const m = etat();
    if (a === 'retour') menu();
    else if (a.startsWith('prendre:')) {
      const id = a.slice(8);
      if (MW.S.inv.length >= MWJ.INV_MAX) coffreVue('Inventaire plein.');
      else if (take('piece', id, 1)) {
        MWJ.L.invAdd({ k: 'neuve', id, src: 'coffre' });
        coffreVue('Pièce prise : elle est dans l\'inventaire.');
      }
    } else if (a.startsWith('ranger:')) {
      const i = +a.slice(7);
      const it = MW.S.inv[i];
      if (it && it.k === 'neuve' && give('piece', it.id, 1)) {
        MW.S.inv.splice(i, 1);
        MWJ.invUI();
        coffreVue('Pièce rangée dans le coffre.');
      } else coffreVue('Le coffre est plein.');
    } else if (a.startsWith('stock:')) {
      const lieu = lieuStock();
      const id = a.slice(6);
      if (lieu && nbPieces() < COFFRE_PIECES_MAX && MWST.take(lieu.id, id, 1)) {
        give('piece', id, 1);
        coffreVue('Pièce prise au stock et rangée dans le coffre.');
      } else coffreVue('Impossible : coffre plein ou rupture de stock.');
    }
    return m;
  }

  /* magasin d'équipement (devant « Pièces Auto Express ») */
  function boutique(message) {
    css();
    vue.nom = 'boutique';
    let h = `<p>Équipement pour le coffre de votre voiture. Vous avez ${MW.fmt(MW.S.money)}.</p><div class="mw-btns v">`;
    for (const id in OUTILS) {
      const a = OUTILS[id];
      h += btn('o:' + id, `${esc(a.nom)} · ${MW.fmt(a.prix)}<small>${esc(a.txt)}</small>`, 'ghost', id !== 'bidon' && tool(id) > 0);
    }
    for (const id in CONSO) {
      const a = CONSO[id];
      h += btn('c:' + id, `${esc(a.nom)} · ${MW.fmt(a.prix)}<small>${esc(a.txt)}</small>`, 'ghost');
    }
    if (message) h += `<p class="hint">${esc(message)}</p>`;
    h += btn('close', 'Fermer', 'ghost') + '</div>';
    MW.panel('Équipement de dépannage', h, {
      onClick: a => {
        if (a.startsWith('o:')) boutique(buy('outil', a.slice(2)) ? 'Acheté : rangé dans le coffre.' : '');
        else if (a.startsWith('c:')) boutique(buy('conso', a.slice(2)) ? 'Acheté : rangé dans le coffre.' : '');
      },
      wide: true,
    });
  }

  /* ═══════════ Points d'interaction autour de la voiture garée ═══════════ */
  const interactions = {};
  function ancrerInteractions() {
    const v = voiture();
    if (!v) return;
    const f = { x: Math.sin(v.ry), z: Math.cos(v.ry) };
    const L = v.L || 4;
    interactions.capot.x = v.x + f.x * (L / 2 + 0.9);
    interactions.capot.z = v.z + f.z * (L / 2 + 0.9);
    interactions.coffre.x = v.x - f.x * (L / 2 + 0.9);
    interactions.coffre.z = v.z - f.z * (L / 2 + 0.9);
  }
  const libre = () => !!MW.S && !MW.player().inCar && Math.abs(voiture().speed || 0) < 0.5;
  function creerInteractions() {
    interactions.capot = MW.addInteract({
      id: 'ma:capot', x: 0, z: 0, r: 1.7, label: () => (travailEnCours() ? 'Ma voiture (travail en cours)' : 'Ma voiture : capot et niveaux'),
      when: libre, use: menu,
    });
    interactions.coffre = MW.addInteract({ id: 'ma:coffre', x: 0, z: 0, r: 1.7, label: 'Coffre de ma voiture', when: libre, use: () => coffreVue() });
    const pz = MW.zone('pieces');
    if (pz && pz.porte) {
      MW.addInteract({
        id: 'ma:boutique', x: pz.porte.x - 3.6, z: pz.porte.z, r: 1.8, label: 'Équipement de dépannage (coffre)',
        when: () => !!MW.S && !MW.player().inCar, use: () => boutique(),
      });
    }
  }

  /* ═══════════ Cycle de vie ═══════════ */
  function reposerApresChargement() {
    for (const c of MWJ.jobs()) {
      if (c.zone !== 'route' || !c.noir || !c.noir.pos) continue;
      poser(c.pont, c.noir.pos.x, c.noir.pos.z, c.noir.pos.ry);
      MWJ.rebuild(c);
    }
  }
  MW.on('start', () => {
    const m = etat();
    derniere = null;
    capotAng = m ? (m.capot ? -1 : 0) : 0;
    reposerApresChargement();
    if (travailEnCours()) cacherVoiture(true);
    else cacherVoiture(false);
  });
  MW.on('tick', dt => {
    if (!MW.S || !voiture()) return;
    const m = etat();
    if (!m) return;
    const c = travailEnCours();
    if (MW.player().inCar) {
      if (c) arreterTravail();
      if (m.capot) capot(false);
    }
    suivreKm();
    suivreRemorquage();
    animerCapot(dt);
    appliquerConduite();
    if (interactions.capot) ancrerInteractions();
  });
  MW.on('jobDone', job => travailRendu(job));
  creerInteractions();

  const api = {
    state: etat, menu, coffre: coffreVue, boutique, capot, capotOuvert: () => !!(etat() && etat().capot),
    addKm: ajouterKm, set: patch => { Object.assign(etat(), patch); verifierPanne(); },
    tool, conso, piece, give, take, buy, OUTILS, CONSO, appoint, travail, travailEnCours, arreterTravail,
    panne: () => (etat() ? etat().panne : null), depanneuse, peutRemorquer, depanneuseVue, reparerPanne, zone, poser,
    DISTANCE_DEPANNEUSE, DELAI_DEPANNEUSE, PRIX_DEPANNEUSE,
    cricOK, creneauLibre, declarerPanne, voitureProche, TRAVAUX, USURE, KM_PAR_METRE,
  };
  window.__mwcar = api;
  return api;
})();
