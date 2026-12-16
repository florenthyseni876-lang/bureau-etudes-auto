'use strict';
/* ─────────── Mode « Mécanicien » — POLICE : règles, affaire, niveau de recherche, interpellation, amende, permis ───────────
   La police est partout : des patrouilles roulent dans la circulation (centre-ville, régions, autoroute), des voitures sont garées
   devant le commissariat de la Porte Est, des contrôles radar et des radars fixes surveillent la vitesse (js/62i, MWPOLIA).

   Infractions : excès de vitesse (limitation de la rue ou de la route, rappelée par des panneaux et par le compteur), feu rouge grillé,
   choc avec une voiture ou un piéton, voiture non conforme (vitres trop teintées, bruit… : une patrouille qui croise la voiture la
   contrôle, seul chemin vers ces amendes), choc contre une voiture de police. Une infraction est
   constatée si une unité la VOIT (portée et ligne de vue), si un TÉMOIN appelle la police (choc), ou si un radar flashe. Les premières
   infraction du joueur donne rapidement une vraie scène : une patrouille surgit derrière lui (ensuite, rarement).

   L'AFFAIRE en cours a un NIVEAU DE RECHERCHE de 1 à 5 (étoiles à l'écran) :
     1  sommation : une voiture, gyrophares et sirène, demande de se ranger ;
     2  refus d'obtempérer : poursuite par la même voiture ;
     3  après 45 s de poursuite, un choc contre la police ou un piéton renversé : deux voitures, un barrage sur l'axe de fuite ;
     4  et 5  trois puis quatre voitures (l'une suit, l'autre coupe la route), deux barrages au niveau 5 ; frais de procédure dès le
              niveau 3. La police n'enlève jamais la voiture du joueur (ni fourrière, ni immobilisation).
   Le joueur sait qu'il est repéré : bandeau « REPÉRÉ », étoiles, liseret rouge et bleu, zone de recherche sur la mini-carte quand la
   police l'a perdu de vue. Hors de vue assez longtemps et hors de la zone, il s'échappe : l'avis arrive par courrier, majoré.

   Interpellation (le joueur s'arrête, ou il est bloqué par les voitures de police) : la voiture de police s'arrête derrière, les
   autres l'entourent, un policier marche jusqu'à la portière, court dialogue (coopérer / contester / s'excuser), amende (avis de
   contravention conservé dans « Amendes »), retrait de points du permis (12 points ; un point revient après sept jours sans infraction ;
   à zéro, le permis est invalidé et chaque contrôle devient plus coûteux). Pas de violence.

   Fichiers : js/62n (graphe routier, MWPOLR), js/62v (voitures, gyrophares, sirène, conduite, MWPOLV), js/62i (présence, regard,
   rôles de poursuite, renforts, barrages, recherche, MWPOLIA), ce fichier (règles et déroulement). Limitations : MW.speedLimitAt(x, z)
   (js/64 : routes des régions) sinon une limite par rue (table ci-dessous). js/53 : `MWV.extra` (les voitures de la rue évitent la
   police) ; les colliders de police sont dans MW.walls (rectangles mobiles `_v`, réserve fixe : la longueur de MW.walls ne change pas).

   ═══ API `MWPOL` (aussi `window.__mwpol`) ═══
   MWPOL.limiteAt(x, z)                 limitation de vitesse (km/h) à cet endroit
   MWPOL.bareme(infraction)             {montant (€), points, texte} ; infraction = {type:'vitesse'|'feu'|'accident'|'pieton'|'modifie'|'fuite'
                                        |'police', exces (km/h, pour la vitesse), motifs, conseils (listes), ct, grave (pour modifie)}
   MWPOL.controleConformite(kmh)        une patrouille proche qui voit la voiture la contrôle-t-elle ? (tests ; même règle qu'en jeu)
   MWPOL.declencher(infraction, opts)   fait constater une infraction (aussi pour les tests) : l'unité libre la plus proche qui peut la voir
                                        (ou, avec opts.nimporte, n'importe laquelle) se lance → vrai si une affaire a démarré ;
                                        opts.niveau : niveau de départ ; pendant une affaire, l'infraction s'y ajoute
   MWPOL.flashRadar(infraction, radar, enAffaire)   un radar a flashé le joueur (js/62i) : avis par courrier, alerte d'une patrouille
   MWPOL.niveau(n)                      impose le niveau de recherche de l'affaire en cours (tests, mode administrateur)
   MWPOL.renfort()                      envoie tout de suite une voiture de plus sur l'affaire en cours (tests, mode administrateur)
   MWPOL.etat()                         {points, suspendu, affaire:{phase, niveau, vu, zone, unites, barrages, infractions, t, origine ('temoin' :
                                        une unité a vu l'infraction, 'scene' : patrouille surgie derrière, 'radar', 'appel', 'choc', 'controle',
                                        'ordre' : MWPOL.declencher)}, unites, avis,
                                        dettes, scenes} (lecture)
   MWPOL.unites()                       voitures de police [{id, x, z, ry, v, etat, role, lumieres}]
   MWPOL.ouvrirAmendes()                panneau « Amendes » (permis à points, avis, dettes) ; aussi à la porte du commissariat
   MWPOL.hasard                         fonction de tirage (Math.random) : remplaçable pour des tests déterministes
   MWPOL.reglages                       {sommation (s pour se ranger), delai (s entre deux affaires), scenes (vrai : premières infractions
                                        mises en scène), actif (la police constate les infractions ; faux par défaut sous automate)}
   MWPOL.reset()                        retire les voitures de police et l'affaire en cours, ferme son dialogue (nouvelle partie)
   Données sauvegardées : MW.S.police = {pts, avis:[…], dettes:[…], derniere (jour de la dernière infraction), seq, scenes}. */
const MWPOL = (() => {
  const T = THREE;
  const api = { hasard: Math.random };
  /* réglages modifiables (tests, équilibrage) */
  /* actif : la police constate les infractions. Sous automate (navigateur piloté par les tests), elle circule et s'affiche mais ne
     verbalise pas d'elle-même : les autres tests roulent vite sans être arrêtés ; le test de la police (51) la réactive. */
  api.reglages = { sommation: 12, delai: 60, scenes: true, actif: !(typeof navigator !== 'undefined' && navigator.webdriver) };
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
  const fmt = (x) => MW.fmt(x);

  /* ═══════════ Règles ═══════════ */
  const KMH = 3.6;
  const VOIE = 3.2;                 /* décalage de la voie par rapport à l'axe de la rue (comme js/53) */
  const TOLERANCE = 10;             /* km/h au-dessus de la limite avant qu'on s'en aperçoive */
  const LIMITES = {
    'Rue des Ateliers': 30, 'Rue du Commerce': 30, 'Rue Principale': 50, 'Avenue Centrale': 50, 'Avenue du Vallon': 50,
    "Avenue de l'Esplanade": 70,
  };
  const LIMITE_DEFAUT = 50;
  const POINTS_MAX = 12;
  const FRAIS_POURSUITE = 150;      /* frais de procédure ajoutés à l'avis après une poursuite (niveau 3 et plus) : plus de fourrière */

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
        /* contrôle de conformité (js/58) : réduit de moitié, sans point, avec un contrôle technique valable ; majoré d'une moitié si la
           voiture est très modifiée sans contrôle technique */
        const n = (inf.motifs || []).length || 1;
        const motifs = (inf.motifs || []).join(' ; ') || 'modifications non homologuées';
        const k = inf.ct ? 0.5 : inf.grave ? 1.5 : 1;
        const precision = inf.ct ? ' (contrôle technique valable : amende réduite)' : inf.grave ? ' (voiture très modifiée : amende majorée)' : '';
        return { montant: Math.round((90 + 45 * n) * k), points: inf.ct ? 0 : Math.min(2, n), texte: 'Véhicule non conforme : ' + motifs + precision };
      }
      case 'fuite': return { montant: 1500, points: 6, texte: "Refus d'obtempérer (fuite devant la police)" };
      case 'police': return { montant: 750, points: 4, texte: 'Collision avec un véhicule de police' };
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
    if (typeof p.scenes !== 'number') p.scenes = 0;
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
    t.colorSpace = T.SRGBColorSpace;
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


  /* ═══════════ Affaire en cours ═══════════ */
  let affaire = null;                 /* poursuite ou interpellation en cours */
  let finAffaire = -1e9;              /* instant (temps de jeu) de la fin de la dernière affaire */
  const enAttente = () => tempsJeu - finAffaire < api.reglages.delai;
  let tempsJeu = 0;
  const NOMS_NIVEAU = ['', 'Sommation', 'Refus d\'obtempérer', 'Poursuite', 'Poursuite dangereuse', 'Alerte générale'];

  function joueur() {
    return MW.playerCar();
  }

  function enVoiture() {
    return MW.player().inCar;
  }

  /* lance une affaire : unite (peut être null si le joueur est seulement recherché), infractions, opts = {niveau, recherche:{x, z, r}} */
  function lancerAffaire(unite, infractions, opts) {
    const o = opts || {};
    const p = MWPOLIA.joueur();
    affaire = {
      unite, infractions: infractions.slice(), niveau: o.niveau || 1, t: 0, tNiveau: 0, phase: o.niveau > 1 ? 'poursuite' : 'sommation',
      sommation: api.reglages.sommation, agent: null, engagees: [], barrages: [], perdu: 0, vu: true, vuUneFois: true, zone: null,
      derniere: { x: p.x, z: p.z, ry: p.ry, v: p.v, t: 0 }, frais: false, lent: 0, origine: o.origine || 'ordre',
    };
    if (unite) MWPOLIA.engager(affaire, unite);
    /* l'unité qui a constaté est loin (voiture garée, radar, patrouille lointaine) : une patrouille surgit derrière le joueur et mène
       le contrôle, l'autre suit en renfort ; sinon, sur une machine lente, le joueur arrêté attendrait longtemps */
    if (unite && !o.recherche && Math.hypot(unite.x - p.x, unite.z - p.z) > 150) {
      const proche = MWPOLIA.envoyer(p.x, p.z, { derriere: true });
      if (proche) {
        MWPOLIA.engager(affaire, proche);
        affaire.unite = proche;
      }
    }
    if (o.recherche) {
      affaire.vu = false;
      affaire.vuUneFois = false;
      affaire.derniere = { x: o.recherche.x, z: o.recherche.z, ry: p.ry, v: 0, t: 0 };
      affaire.zone = { x: o.recherche.x, z: o.recherche.z, r: o.recherche.r || 90 };
    }
    if (affaire.niveau > 1 && !affaire.infractions.some((i) => i.type === 'fuite')) affaire.infractions.push({ type: 'fuite' });
    donnees().scenes++;
    if (o.recherche) {
      alerte('RECHERCHÉ', o.message || 'La police vous recherche dans le secteur.');
    } else {
      const ctl = affaire.infractions.find((i) => i.type === 'modifie');
      if (ctl) {
        affaire.motif = ctl.motifs.join(' ; ');
        alerte('CONTRÔLE', `${affaire.motif} : rangez-vous et arrêtez-vous.`);
        MW.toast(`Police : contrôle de votre voiture (${affaire.motif}). Rangez-vous sur le bord de la route et arrêtez-vous.`, 'crit');
      } else {
        alerte('REPÉRÉ', affaire.niveau > 1 ? 'La police vous poursuit : arrêtez-vous !' : 'Gyrophares derrière vous : rangez-vous et arrêtez-vous.');
        MW.toast('Police : gyrophares derrière vous ! Rangez-vous sur le bord de la route et arrêtez-vous.', 'crit');
      }
    }
  }

  function ajouterInfraction(inf) {
    if (!affaire) return false;
    const deja = affaire.infractions.some((i) => i.type === inf.type);
    if (!deja) affaire.infractions.push(inf);
    return !deja;
  }

  /* l'unité libre la plus proche qui voit le joueur (ou la plus proche tout court) */
  function uniteLibre(nimporte) {
    const p = MWPOLIA.joueur();
    if (!nimporte) return MWPOLIA.temoin(p.x, p.z);
    let best = null;
    for (const u of MWPOLIA.unites) {
      if (u.etat !== 'patrouille' && u.etat !== 'repart' && u.etat !== 'garee' && u.etat !== 'radar') continue;
      const d = Math.hypot(u.x - p.x, u.z - p.z);
      if ((u.etat === 'garee' || u.etat === 'radar') && d > 120) continue;   /* une voiture arrêtée ne part que si elle est proche */
      if (!best || d < best.d) best = { u, d };
    }
    return best && best.u;
  }

  api.declencher = function (infraction, opts) {
    const o = opts || {};
    if (affaire) return ajouterInfraction(infraction);
    const unite = uniteLibre(!!o.nimporte);
    if (!unite) return false;
    lancerAffaire(unite, [infraction], Object.assign({ origine: 'ordre' }, o));
    return true;
  };

  /* monte d'un niveau (au plus 5) */
  function monter(raison) {
    if (!affaire || affaire.niveau >= 5) return;
    affaire.niveau++;
    affaire.tNiveau = 0;
    if (affaire.niveau >= 3) affaire.frais = true;
    MW.toast(`Niveau de recherche ${affaire.niveau} : ${raison}`, 'crit');
    alerte('★'.repeat(affaire.niveau), NOMS_NIVEAU[affaire.niveau]);
  }

  api.niveau = function (n) {
    if (!affaire) return false;
    while (affaire.niveau < n) monter('ordre du centre de commandement');
    if (affaire.niveau > 1 && affaire.phase === 'sommation') affaire.phase = 'poursuite';
    return true;
  };

  /* renfort immédiat (tests, mode administrateur) : une voiture arrive par la route, derrière le joueur si possible ; le rythme normal
     des renforts (un toutes les 9 s, selon le niveau) n'est pas changé */
  api.renfort = function () {
    if (!affaire) return false;
    const p = MWPOLIA.joueur();
    const u = MWPOLIA.envoyer(p.x, p.z, { derriere: true, renfort: true }) || MWPOLIA.envoyer(p.x, p.z, { renfort: true });
    if (!u) return false;
    MWPOLIA.engager(affaire, u);
    return true;
  };

  function escalade() {
    if (!affaire || affaire.niveau > 1) return;
    affaire.niveau = 2;
    affaire.tNiveau = 0;
    affaire.phase = 'poursuite';
    ajouterInfraction({ type: 'fuite' });
    MW.toast("Refus d'obtempérer ! La police vous poursuit : arrêtez-vous.", 'crit');
    alerte('★★', "Refus d'obtempérer : renforts demandés");
  }

  /* ═══════════ Alertes à l'écran : bandeau, liseret rouge et bleu ═══════════ */
  let bandeau = null;
  let liseret = null;
  let finBandeau = 0;
  function preparerAlertes() {
    const racine = document.getElementById('mwRoot');
    if (!racine) return false;
    if (bandeau && bandeau.isConnected) return true;
    bandeau = document.createElement('div');
    bandeau.className = 'mw-pol-alerte';
    bandeau.setAttribute('role', 'alert');
    Object.assign(bandeau.style, {
      position: 'absolute', left: '50%', top: '27%', transform: 'translateX(-50%)', padding: '10px 26px', borderRadius: '6px',
      font: '800 30px/1.1 "Barlow Condensed","Arial Narrow",Arial,sans-serif', letterSpacing: '2px', color: '#fff', textAlign: 'center',
      textShadow: '0 2px 6px rgba(0,0,0,.6)', pointerEvents: 'none', zIndex: 40, display: 'none', whiteSpace: 'nowrap',
    });
    liseret = document.createElement('div');
    liseret.className = 'mw-pol-liseret';
    Object.assign(liseret.style, { position: 'absolute', inset: '0', pointerEvents: 'none', zIndex: 39, display: 'none' });
    racine.appendChild(liseret);
    racine.appendChild(bandeau);
    return true;
  }

  function alerte(titre, texte) {
    if (!preparerAlertes()) return;
    bandeau.innerHTML = `${esc(titre)}<div style="font:600 16px/1.3 sans-serif;letter-spacing:0;margin-top:4px">${esc(texte)}</div>`;
    bandeau.style.display = 'block';
    finBandeau = tempsJeu + 3;
  }

  function animerAlertes() {
    if (!bandeau) return;
    const flash = Math.floor(tempsJeu * 4) % 2 === 0;
    if (bandeau.style.display !== 'none') {
      if (tempsJeu > finBandeau || MW.paused) bandeau.style.display = 'none';
      else bandeau.style.background = flash ? 'rgba(200,24,24,.9)' : 'rgba(24,60,200,.9)';
    }
    const actif = affaire && (affaire.phase === 'poursuite' || affaire.phase === 'sommation') && affaire.vu && !MW.paused;
    liseret.style.display = actif ? 'block' : 'none';
    if (actif) {
      const force = 0.18 + 0.06 * affaire.niveau;
      liseret.style.boxShadow = `inset 0 0 90px rgba(${flash ? '255,30,30' : '40,80,255'},${force})`;
    }
  }

  /* ═══════════ Niveau de recherche : étoiles et état ═══════════ */
  function afficherHud() {
    if (!affaire) return;
    const n = affaire.niveau;
    const etoiles = `<span style="color:#ffd24a;letter-spacing:1px">${'★'.repeat(n)}</span><span style="opacity:.35">${'★'.repeat(5 - n)}</span>`;
    const unites = affaire.engagees.length + affaire.barrages.length * 2;
    let txt;
    if (affaire.phase === 'sommation' && affaire.vu) {
      txt = `${affaire.motif ? 'contrôle (' + esc(affaire.motif) + ') : ' : ''}rangez-vous et arrêtez-vous (${Math.max(0, Math.ceil(affaire.sommation))} s)`;
    } else if (affaire.phase === 'sommation' || affaire.phase === 'poursuite') {
      if (!affaire.vu) {
        const z = affaire.zone;
        const p = MWPOLIA.joueur();
        const dedans = z && Math.hypot(p.x - z.x, p.z - z.z) < z.r;
        txt = dedans ? 'hors de vue : quittez la zone de recherche' : `hors de vue : restez caché (${Math.max(0, Math.ceil(delaiFuite() - affaire.perdu))} s)`;
      } else txt = `${NOMS_NIVEAU[n]} · ${unites} voiture${unites > 1 ? 's' : ''}`;
    } else txt = affaire.motif ? 'contrôle : ' + esc(affaire.motif) : 'contrôle de police';
    MW.hud('police', `<b>🚨 Police</b> ${etoiles} · ${txt}`);
  }

  function delaiFuite() {
    return 10 + 4 * (affaire ? affaire.niveau : 1);
  }

  /* ═══════════ Déroulement d'une affaire ═══════════ */
  const SEUILS = [0, 0, 45, 60, 75];   /* s de poursuite vue avant de passer au niveau suivant (depuis le niveau 2, 3, 4) */

  function gererAffaire(dt) {
    const p = joueur();
    const pj = MWPOLIA.joueur();
    affaire.t += dt;
    afficherHud();
    if (!enVoiture() && (affaire.phase === 'sommation' || affaire.phase === 'poursuite')) {
      /* le joueur est descendu de voiture : la voiture de police la plus proche s'arrête à côté et le contrôle commence */
      const u = plusProche(pj);
      if (u && u.d < 40) arreter(u.u);
    }
    if (affaire.phase === 'sommation' || affaire.phase === 'poursuite') {
      MWPOLIA.poursuivre(affaire, dt);
      if (!affaire) return;
      if (affaire.retrouve) {
        affaire.retrouve = false;
        alerte('REPÉRÉ', 'La police vous a retrouvé !');
      }
      const vitesse = Math.abs(p.speed);
      const proche = plusProche(pj);
      /* niveau : il monte avec la durée de la poursuite, les chocs contre la police, les piétons renversés */
      if (affaire.vu && affaire.niveau >= 2) {
        affaire.tNiveau += dt;
        if (affaire.niveau < 5 && affaire.tNiveau > SEUILS[affaire.niveau]) monter('la poursuite se prolonge');
      }
      for (const u of affaire.engagees) {
        if (heurtRecent(u)) {
          if (ajouterInfraction({ type: 'police' }) || affaire.t - (affaire.tChoc || -9) > 6) {
            affaire.tChoc = affaire.t;
            if (affaire.niveau < 2) escalade();
            else monter('vous avez percuté une voiture de police');
          }
        }
      }
      /* sommation */
      if (affaire.phase === 'sommation' && affaire.vu) {
        affaire.sommation -= dt;
        if (affaire.sommation <= 0) {
          if (vitesse > 1.2) escalade();
          else affaire.sommation = Math.min(3, api.reglages.sommation);
        }
      }
      /* arrêt : le joueur s'arrête près d'une voiture de police, ou il est bloqué par elles */
      if (proche && affaire.vu) {
        if (vitesse < 1.2 && proche.d < 18) {
          arreter(proche.u);
          return;
        }
        if (vitesse < 2.5 && proche.d < 9) affaire.lent += dt;
        else affaire.lent = Math.max(0, affaire.lent - dt);
        if (affaire.lent > 2.5) {
          MW.toast('Vous êtes bloqué par la police.', 'warn');
          arreter(proche.u);
          return;
        }
      }
      /* perte de vue : on s'échappe si on reste caché assez longtemps, hors de la zone de recherche */
      if (!affaire.vu) {
        const z = affaire.zone;
        const dehors = !z || Math.hypot(pj.x - z.x, pj.z - z.z) > z.r;
        if ((affaire.perdu > delaiFuite() && dehors) || affaire.perdu > 75) echapper();
      }
    } else {
      MWPOLIA.encercler(affaire, dt);
      interpeller(dt);
    }
  }

  /* le joueur vient de percuter cette voiture de police, par sa faute (js/62i, u.heurt) ; le choc est consommé */
  function heurtRecent(u) {
    const h = u.heurt;
    if (!h) return false;
    u.heurt = null;
    return h.faute && performance.now() - h.t < 1500;
  }

  function plusProche(pj) {
    let best = null;
    for (const u of affaire.engagees) {
      const d = Math.hypot(u.x - pj.x, u.z - pj.z);
      if (!best || d < best.d) best = { u, d };
    }
    return best;
  }

  function arreter(u) {
    affaire.unite = u;
    affaire.phase = 'arret';
    affaire.tArret = 0;
    if (affaire.niveau >= 3) affaire.frais = true;
  }

  /* Point où la police doit s'arrêter : 6,5 m DERRIÈRE le joueur si elle arrive par l'arrière ; si elle l'a déjà dépassé (elle lui a
     coupé la route), elle reste où elle est, devant lui, et le policier descend de là. */
  function pointArret(u, p, dist) {
    const fx = Math.sin(p.ry);
    const fz = Math.cos(p.ry);
    const avant = (u.x - p.x) * fx + (u.z - p.z) * fz;
    if (avant > -2.5) return { x: u.x + Math.sin(u.ry) * 0.5, z: u.z + Math.cos(u.ry) * 0.5, devant: true };
    return { x: p.x - fx * dist, z: p.z - fz * dist, devant: false };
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
    if (a.agent) a.agent.place(a.ax, a.az, a.ary);
  }

  function interpeller(dt) {
    const u = affaire.unite;
    const pj = MWPOLIA.joueur();
    const fx = Math.sin(pj.ry);
    const fz = Math.cos(pj.ry);
    const lx = Math.cos(pj.ry);
    const lz = -Math.sin(pj.ry);
    affaire.tArret = (affaire.tArret || 0) + dt;
    /* le joueur repart pendant que la police s'approche : c'est une fuite */
    if ((affaire.phase === 'arret' || affaire.phase === 'marche') && enVoiture() && Math.abs(joueur().speed) > 5 && u.dJoueur > 14) {
      retirerAgent();
      affaire.phase = 'poursuite';
      if (affaire.niveau < 2) escalade();
      else monter('vous êtes reparti pendant le contrôle');
      return;
    }
    /* la voiture de police s'arrête derrière */
    const arret = pointArret(u, pj, 6.5);
    const derriere = Math.hypot(arret.x - u.x, arret.z - u.z);
    if (affaire.phase === 'arret' && !arret.devant) MWPOLV.piloter(u, dt, arret.x, arret.z, 8, { arret: true, ignore: 'joueur' });
    else MWPOLV.piloter(u, dt, u.x + Math.sin(u.ry), u.z + Math.cos(u.ry), 0, { arret: true, ignore: 'joueur' });
    if (affaire.phase === 'arret') {
      /* arrêtée derrière, ou immobile près du joueur depuis 2 s (gênée par une autre voiture) : le policier descend */
      affaire.tImmobile = Math.abs(u.v) < 0.6 && u.dJoueur < 22 ? (affaire.tImmobile || 0) + dt : 0;
      if ((derriere < 3.5 && Math.abs(u.v) < 1.2) || affaire.tImmobile > 1.2 || (affaire.tArret > 14 && Math.abs(u.v) < 1)) {
        affaire.phase = 'marche';
        affaire.ax = u.x + Math.cos(u.ry) * 1.4;
        affaire.az = u.z - Math.sin(u.ry) * 1.4;
        affaire.ary = u.ry;
        affaire.tMarche = 0;
        affaire.agent = creerAgent();
        if (affaire.agent) affaire.agent.set('walk');
      }
      return;
    }
    if (affaire.phase === 'marche') {
      affaire.tMarche += dt;
      const demiL = enVoiture() ? (joueur().W || 1.8) / 2 + 0.55 : 1.1;
      const but = { x: pj.x + lx * demiL + fx * 0.4, z: pj.z + lz * demiL + fz * 0.4 };
      const dx = but.x - affaire.ax;
      const dz = but.z - affaire.az;
      const d = Math.hypot(dx, dz);
      if (d < 0.4 || affaire.tMarche > 14) {
        if (affaire.agent) affaire.agent.set('parle');
        affaire.ary = Math.atan2(pj.x - affaire.ax, pj.z - affaire.az);
        placerAgent(affaire);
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
      if (d < 1.4 || !affaire.agent) {
        finirAffaire();
      } else {
        affaire.ary = Math.atan2(dx, dz);
        affaire.ax += dx / d * 1.8 * dt;
        affaire.az += dz / d * 1.8 * dt;
        placerAgent(affaire);
        affaire.agent.set('walk');
        affaire.agent.update(dt);
      }
    }
  }

  function retirerAgent() {
    if (affaire && affaire.agent) {
      MW.scene.remove(affaire.agent.g);
      if (affaire.agent.dispose) affaire.agent.dispose();
      affaire.agent = null;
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
    if (affaire.frais) montant += FRAIS_POURSUITE;
    return { montant, points, lignes };
  }

  function texteAffaire() {
    const t = totalAffaire();
    const points = (n) => (n ? `, ${n} point${n > 1 ? 's' : ''}` : '');
    const items = t.lignes.map((l) => `<li>${esc(l.texte)} — <b>${fmt(l.montant)}</b>${points(l.points)}</li>`).join('');
    return `<ul class="mw-cond">${items}</ul>${affaire.frais ? `<p><b>Frais de procédure</b> (poursuite) : ${fmt(FRAIS_POURSUITE)}.</p>` : ''}`
      + `<p>Total : <b>${fmt(t.montant)}</b> · ${t.points} point${t.points > 1 ? 's' : ''} du permis (il vous en reste ${donnees().pts}).</p>`;
  }

  function ouvrirDialogue() {
    const grave = affaire.niveau > 1;
    const intro = grave
      ? "« Vous avez refusé de vous arrêter. Permis de conduire et carte grise, s.v.p. »"
      : affaire.motif
        ? '« Bonjour, contrôle de police. Votre véhicule n\'est pas conforme, voici ce que j\'ai constaté : »'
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
    if (affaire.frais && montant > 0) motifs.push(`Frais de procédure (poursuite) : ${fmt(FRAIS_POURSUITE)}`);
    if (montant > 0) MW.money(-montant, 'Amende : ' + motifs[0]);
    d.pts = Math.max(0, d.pts - points);
    if (montant > 0 || points > 0) d.derniere = MW.S.day;
    const avis = {
      no: numero, jour: MW.S.day, heure: MW.timeStr(), motifs, montant, points, lieu: lieuDe(), statut: montant > 0 ? 'payée' : 'classée',
    };
    d.avis.unshift(avis);
    if (d.avis.length > 30) d.avis.pop();
    const conseils = conseilsAffaire();
    affaire.resultat = { avis, phrase };
    if (montant > 0 && affaire.infractions.some((i) => i.type === 'modifie') && typeof MWTUNE !== 'undefined' && MWTUNE.compterAmende) {
      MWTUNE.compterAmende(montant);
    }
    MW.panel('Avis de contravention', avisHtml(avis, phrase, conseils), {
      onClick: () => MW.closePanel(),
      onClose: () => terminerDialogue(),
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

  /* ce qu'il faut corriger sur la voiture (contrôle de conformité) */
  function conseilsAffaire() {
    const inf = affaire.infractions.find((i) => i.type === 'modifie');
    return inf && inf.conseils ? inf.conseils : [];
  }

  function avisHtml(a, phrase, conseils) {
    return `<p><i>${esc(phrase)}</i></p>
      <div class="mw-prt"><div class="mw-prt-h"><b>Avis de contravention ${esc(a.no)}</b>
      <span class="mw-tag${a.montant ? ' warn' : ' ok'}">${esc(a.statut)}</span></div>
      <small>${esc(a.heure)} · ${esc(a.lieu)}</small>
      <ul class="mw-cond">${a.motifs.map((m) => `<li>${esc(m)}</li>`).join('')}</ul>
      <p>Montant : <b>${fmt(a.montant)}</b> · retrait de <b>${a.points}</b> point${a.points > 1 ? 's' : ''}
      · solde du permis : <b>${donnees().pts}/${POINTS_MAX}</b></p>
      ${conseils.length ? `<p><b>À faire</b> : ${conseils.map(esc).join(' ')} Un contrôle technique valable réduit l'amende.</p>` : ''}</div>
      <div class="mw-btns"><button type="button" class="btn" data-mw="ok">Prendre l'avis</button></div>`;
  }


  /* le policier retourne à sa voiture ; le joueur garde toujours la sienne (plus de fourrière) */
  function terminerDialogue() {
    if (!affaire) return;
    affaire.phase = 'retour';
  }

  function finirAffaire() {
    retirerAgent();
    MWPOLIA.liberer(affaire);
    finAffaire = tempsJeu;
    affaire = null;
    MW.hud('police', '');
  }

  /* la police a perdu le joueur : avis par courrier, majoré */
  function echapper() {
    const d = donnees();
    const t = totalAffaire();
    const montant = Math.round(t.montant * 1.5);
    d.dettes.push({ montant, motifs: t.lignes.map((l) => l.texte), points: t.points, jour: MW.S.day });
    MW.toast('Vous avez semé la police… mais votre plaque a été relevée : un avis arrivera par courrier.', 'warn');
    alerte('SEMÉE', 'Plaque relevée : avis par courrier');
    retirerAgent();
    MWPOLIA.liberer(affaire);
    finAffaire = tempsJeu;
    affaire = null;
    MW.hud('police', '');
  }

  /* ═══════════ Radars ═══════════ */
  let flashEl = null;
  function flashBlanc() {
    const racine = document.getElementById('mwRoot');
    if (!racine) return;
    if (!flashEl || !flashEl.isConnected) {
      flashEl = document.createElement('div');
      Object.assign(flashEl.style, { position: 'absolute', inset: '0', background: '#fff', opacity: '0', pointerEvents: 'none', zIndex: 41,
        transition: 'opacity .5s ease-out' });
      racine.appendChild(flashEl);
    }
    flashEl.style.transition = 'none';
    flashEl.style.opacity = '0.85';
    requestAnimationFrame(() => requestAnimationFrame(() => {
      flashEl.style.transition = 'opacity .6s ease-out';
      flashEl.style.opacity = '0';
    }));
  }

  /* un radar fixe a flashé : avis par courrier ; un gros excès alerte une patrouille qui recherche le joueur */
  api.flashRadar = function (inf, radar, enAffaire) {
    if (!api.reglages.actif) return;
    flashBlanc();
    const b = api.bareme(inf);
    const p = MWPOLIA.joueur();
    if (enAffaire) {
      ajouterInfraction(inf);
      return;
    }
    if (inf.exces >= 30 && !enAttente()) {
      const u = MWPOLIA.envoyer(p.x, p.z, {});
      if (u) {
        MW.toast(`Flashé à ${Math.round(inf.vitesse)} km/h (limite ${inf.limite}) : le radar a prévenu une patrouille !`, 'crit');
        lancerAffaire(u, [inf], { origine: 'radar', recherche: { x: p.x, z: p.z, r: 110 }, message: 'Le radar a transmis votre plaque à une patrouille.' });
        return;
      }
    }
    const d = donnees();
    d.dettes.push({ montant: b.montant, motifs: [b.texte + ' (radar automatique)'], points: b.points, jour: MW.S.day });
    MW.toast(`Flashé par un radar : ${Math.round(inf.vitesse)} km/h (limite ${inf.limite}). Avis par courrier.`, 'warn');
  };

  /* ═══════════ Détection des infractions ═══════════ */
  const suivi = { exces: 0, dansCarrefour: false, controleT: 0, prochainControle: 0, prochaineScene: 0, appel: null };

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

  /* une unité voit l'infraction : elle se lance ; sinon, pour les premières infractions, une patrouille surgit derrière le joueur */
  function constater(inf) {
    const p = MWPOLIA.joueur();
    const u = MWPOLIA.temoin(p.x, p.z);
    if (u) {
      if (u.etat === 'radar') flashBlanc();
      lancerAffaire(u, [inf], { origine: 'temoin' });
      return true;
    }
    if (!api.reglages.scenes || tempsJeu < suivi.prochaineScene) return false;
    const d = donnees();
    /* seule la toute première infraction est mise en scène à coup sûr ; ensuite, rarement (10 % au plus, moins hors de la ville),
       et pas plus d'une fois toutes les deux minutes : la police ne doit pas être partout */
    const premiere = d.scenes < 1;
    suivi.prochaineScene = tempsJeu + (premiere ? 6 : 120);
    if (!premiere && api.hasard() > 0.1 * MWPOLIA.presence(p.x, p.z)) return false;
    const v = MWPOLIA.envoyer(p.x, p.z, { derriere: true });
    if (!v) return false;
    lancerAffaire(v, [inf], { origine: 'scene' });
    return true;
  }

  function detecter(dt) {
    if (!api.reglages.actif || !enVoiture() || affaire || enAttente() || MW.paused) {
      suivi.exces = 0;
      return;
    }
    const p = joueur();
    const kmh = Math.abs(p.speed) * KMH;
    const limite = api.limiteAt(p.x, p.z);
    /* excès de vitesse (tenu plus d'une seconde) */
    if (kmh > limite + TOLERANCE) suivi.exces += dt;
    else suivi.exces = Math.max(0, suivi.exces - dt);
    if (suivi.exces > 1.0) {
      suivi.exces = 0;
      if (constater({ type: 'vitesse', exces: kmh - limite, limite, vitesse: kmh })) return;
    }
    /* feu rouge grillé : on entre dans le carrefour pendant que le feu de sa rue est rouge */
    const dedans = dansCarrefour(p.x, p.z);
    if (dedans && !suivi.dansCarrefour && Math.abs(p.speed) > 2.5) {
      const axe = Math.abs(Math.sin(p.ry)) > Math.abs(Math.cos(p.ry)) ? 'x' : 'z';
      if (signalRouge(axe) && constater({ type: 'feu' })) {
        suivi.dansCarrefour = dedans;
        return;
      }
    }
    suivi.dansCarrefour = dedans;
    /* choc avec un piéton ou une voiture de la rue : une unité le voit, sinon un témoin appelle la police */
    const choc = chocAvecTiers();
    if (choc) {
      const pj = MWPOLIA.joueur();
      const u = MWPOLIA.temoin(pj.x, pj.z);
      if (u) {
        lancerAffaire(u, [{ type: choc }], { origine: 'temoin' });
        return;
      }
      if (!suivi.appel) suivi.appel = { inf: { type: choc }, t: 4 + api.hasard() * 3, x: pj.x, z: pj.z };
    }
    if (controleConformite(dt, kmh)) return;
    /* choc contre une voiture de police (hors affaire) */
    for (const u of MWPOLIA.unites) {
      if (!affaire && heurtRecent(u)) {
        lancerAffaire(u, [{ type: 'police' }], { niveau: 2, origine: 'choc' });
        return;
      }
    }
  }

  /* appel d'un témoin : quelques secondes après le choc, une patrouille est envoyée sur les lieux */
  function appelTemoin(dt) {
    const a = suivi.appel;
    if (!a) return;
    a.t -= dt;
    if (a.t > 0) return;
    suivi.appel = null;
    if (affaire) {
      ajouterInfraction(a.inf);
      return;
    }
    const u = MWPOLIA.envoyer(a.x, a.z, {});
    if (!u) return;
    const quoi = a.inf.type === 'pieton' ? 'un piéton renversé' : 'un accrochage';
    MW.toast(`Un témoin a appelé la police (${quoi}) : une patrouille arrive.`, 'crit');
    lancerAffaire(u, [a.inf], { origine: 'appel', recherche: { x: a.x, z: a.z, r: 90 }, message: `Un témoin a signalé ${quoi}.` });
  }

  /* Contrôle de conformité (vitres trop teintées, échappement trop bruyant, pneus, puissance…, js/58) : c'est le SEUL chemin vers ces
     amendes. Une patrouille qui croise la voiture de près (moins de 25 m, en la voyant, plus d'une seconde) peut la contrôler : 80 % des
     cas, 25 % seulement avec un contrôle technique valable. Une même patrouille ne contrôle qu'une fois, et pas plus d'un contrôle toutes
     les quatre minutes de jeu : le joueur n'est pas harcelé. Ensuite : sommation, le joueur se range, policier à la portière, amende. */
  function controleConformite(dt, kmh) {
    if (tempsJeu < suivi.prochainControle || kmh > 90) {
      suivi.controleT = 0;
      return false;
    }
    const pj = MWPOLIA.joueur();
    const proche = MWPOLIA.unites.find((u) => (u.etat === 'patrouille' || u.etat === 'radar' || u.etat === 'repart') && !u.controle
      && Math.hypot(u.x - pj.x, u.z - pj.z) < 25 && MWPOLIA.voit(u, pj.x, pj.z));
    if (!proche) {
      suivi.controleT = 0;
      return false;
    }
    suivi.controleT += dt;
    if (suivi.controleT < 1) return false;
    suivi.controleT = 0;
    proche.controle = true;
    const c = conformite();
    if (!c || !c.inf.length) return false;
    suivi.prochainControle = tempsJeu + 240;
    if (api.hasard() > (c.ctJours > 0 ? 0.25 : 0.8)) return false;
    const n = c.inf.reduce((a, x) => a + (x.g || 1), 0);
    const inf = {
      type: 'modifie', motifs: c.inf.map((l) => l.txt), conseils: c.inf.map((l) => l.fix).filter(Boolean), ct: c.ctJours > 0,
      grave: n >= 4 && !(c.ctJours > 0),
    };
    lancerAffaire(proche, [inf], { origine: 'controle' });
    return true;
  }
  api.controleConformite = (kmh) => controleConformite(10, kmh || 0);

  function conformite() {
    try {
      if (typeof MWTUNE === 'undefined') return null;
      if (MWTUNE.conformite) return MWTUNE.conformite();
      const st = MWTUNE.status();
      return { inf: (st.legal || []).filter((l) => !l.soft), ctJours: 0 };
    } catch (e) {
      return null;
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
  let carteBranchee = false;
  function brancherCarte() {
    if (carteBranchee) return;
    carteBranchee = true;
    const avant = MW.mapExtra;
    MW.mapExtra = (x, X, Y, mini, fs) => {
      if (avant) {
        try {
          avant(x, X, Y, mini, fs);
        } catch (e) {
          /* le dessin de l'ami (js/56) ne doit pas empêcher celui de la police */
        }
      }
      MWPOLIA.dessinerCarte(x, X, Y, mini, affaire);
    };
    /* rétroviseur : après l'image principale (et après la passe des mains de js/47) */
    const passe = MW.afterRender;
    MW.afterRender = (R) => {
      if (passe) passe(R);
      MWPOLV.retroviseur(R, retroActif, retroActif && joueur());
    };
  }

  /* une voiture de police allumée suit le joueur de près : le rétroviseur s'affiche */
  let retroActif = false;
  function majRetro() {
    retroActif = false;
    if (!affaire || MW.paused || !enVoiture() || (affaire.phase !== 'poursuite' && affaire.phase !== 'sommation' && affaire.phase !== 'arret')) return;
    const p = joueur();
    const fx = Math.sin(p.ry);
    const fz = Math.cos(p.ry);
    for (const u of affaire.engagees) {
      const dx = u.x - p.x;
      const dz = u.z - p.z;
      const derriere = -(dx * fx + dz * fz);
      if (u.lumieres && u.g.visible && derriere > 2 && derriere < 65 && Math.abs(dx * fz - dz * fx) < derriere * 0.6 + 4) retroActif = true;
    }
  }

  function onTick(dt) {
    if (!MW.isOpen() || !MW.S) return;
    const pas = Math.min(dt, 0.05);
    animerAlertes();
    if (MW.paused) {
      MWPOLV.muet();
      retroActif = false;
      return;
    }
    tempsJeu += pas;
    MWPOLIA.tick(pas, affaire);
    if (affaire) {
      /* un piéton renversé pendant la poursuite fait monter le niveau */
      if ((affaire.phase === 'poursuite' || affaire.phase === 'sommation') && enVoiture()) {
        const choc = chocAvecTiers();
        if (choc === 'pieton' && affaire.t - (affaire.tPieton || -9) > 5) {
          affaire.tPieton = affaire.t;
          ajouterInfraction({ type: 'pieton' });
          if (affaire.niveau < 2) escalade();
          else monter('un piéton a été renversé');
        }
      }
      gererAffaire(pas);
    }
    majRetro();
    detecter(pas);
    appelTemoin(pas);
    afficherLimite();
  }

  api.etat = () => ({
    points: donnees().pts,
    suspendu: donnees().pts <= 0,
    affaire: affaire && {
      phase: affaire.phase, niveau: affaire.niveau, vu: affaire.vu, origine: affaire.origine, motif: affaire.motif || null,
      zone: affaire.zone && Object.assign({}, affaire.zone),
      unites: affaire.engagees.length, barrages: affaire.barrages.length, infractions: affaire.infractions.map((i) => i.type), t: affaire.t,
      roles: affaire.engagees.map((u) => u.role), agent: !!affaire.agent,
    },
    unites: MWPOLIA.unites.length,
    avis: donnees().avis.length,
    dettes: donnees().dettes.length,
    scenes: donnees().scenes,
  });
  api.unites = () => MWPOLIA.unites.map((u) => ({ id: u.id, x: u.x, z: u.z, ry: u.ry, v: u.v, etat: u.etat, role: u.role, lumieres: u.lumieres }));
  api.reset = function () {
    retirerAgent();
    if (affaire) MWPOLIA.liberer(affaire);
    MWPOLIA.reset();
    const dialogue = affaire && affaire.phase === 'dialogue';
    affaire = null;
    if (dialogue) MW.closePanel();   /* le panneau du contrôle en cours ne doit pas rester ouvert */
    finAffaire = -1e9;
    suivi.appel = null;
    suivi.prochainControle = 0;
    MW.hud('police', '');
  };

  /* ═══════════ Démarrage ═══════════ */
  MW.on('start', () => {
    api.reset();
    donnees();
    if (!api.panneaux) placerPanneaux();
    brancherCarte();
    MW.addButton('police', 'Amendes', api.ouvrirAmendes);
  });
  MW.on('day', (jour) => courrier(jour));
  MW.on('tick', onTick);
  MW.on('close', () => MWPOLV.muet());
  return api;
})();
window.__mwpol = MWPOL;
