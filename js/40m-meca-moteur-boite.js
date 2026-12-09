'use strict';
/* ───────────── Mode « Mécanicien » — GROUPE MOTOPROPULSEUR de la voiture du joueur (moteur, boîte, embrayage) ─────────────
   Donne à js/40p (MWPHYS) la force motrice réelle de chaque voiture, à partir de sa fiche MWCARS (puissance, couple, régime,
   carburant, suralimentation, boîte, nombre de rapports, pneus, masse) :
     · courbe de couple : plateau de couple (turbo et diesel dès 1 800 tr/min, atmosphérique plus progressif), puis puissance
       maximale jusqu'au régime de puissance, qui retombe un peu jusqu'à la zone rouge ;
     · boîte : rapports étagés calculés pour que la voiture atteigne sa vraie vitesse maxi au régime de puissance sur le dernier
       rapport ; passages automatiques (montée près de la zone rouge pied au plancher, plus tôt en roulant tranquillement,
       rétrogradage au freinage et au rappel) ; temps de passage selon la boîte (manuelle 0,25 s sans force, automatique,
       double embrayage presque sans coupure) ; électrique : un seul rapport ;
     · embrayage au départ : le moteur reste à son régime de décollage tant que les roues tournent moins vite ;
     · inertie : le moteur et les roues qui tournent s'ajoutent à la masse (beaucoup sur le 1er rapport, peu sur le dernier) ;
     · frein moteur quand on lâche l'accélérateur, limiteur de régime et limiteur de vitesse (constructeur ou mode dégradé) ;
     · aérodynamique : traînée (SCx) selon le type de caisse, appui des ailerons (js/58).
   Les régimes (tr/min) et le rapport engagé servent aussi au son du moteur (js/40w) et au compte-tours (js/40v).

   ═══ API `MWGMP` (aussi `window.__mwgmp`) ═══
   MWGMP.creer(fiche, reglages, rRoue)  groupe {ev, diesel, pMax (W), cMax (Nm), ralenti, rpmCouple, rpmPuissance, rouge (tr/min),
                                        rapports (démultiplication globale : rad/s moteur par m/s de la voiture, 1er rapport d'abord),
                                        boite ('man'|'auto'|'dct'|'ev'), passage (s), coupure (part de la force pendant un passage),
                                        inertie (kg·m²), rendement, SCx (m²), vLimite (m/s), vHaut (vitesse maxi visée, m/s)}
                                        reglages = MW.drv (js/58) : {ch, nm, mass, vm (limiteur, m/s), eng (0..1), demul (rapports),
                                        trainee, appui, libre (bridage à 250 km/h supprimé)} — tous facultatifs.
   MWGMP.couple(g, rpm)                 couple maxi du moteur à ce régime (Nm)
   MWGMP.etat()                         état neuf {rapport, rpm, passage, vers, attente}
   MWGMP.force(g, e, u, gaz, h)         fait avancer l'état de h secondes et renvoie {f (N aux roues, frein moteur négatif),
                                        masse (kg ajoutés par l'inertie)} ; e.rpm, e.rapport (1..n, −1 = marche arrière), e.passage
   MWGMP.vitesseMaxi(g, m)              vitesse maxi théorique (m/s) : la puissance égale la traînée et le roulement
   MWGMP.trainee(g, m, u)               résistance de l'air et au roulement (N, positive) */
const MWGMP = (() => {
  const G = 9.81;
  const RHO = 1.2;
  const ROULEMENT = 0.012;
  const RAD = Math.PI / 30;   /* tr/min → rad/s */
  const api = {};
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const lisse = (a, b, x) => {
    const t = clamp((x - a) / (b - a), 0, 1);
    return t * t * (3 - 2 * t);
  };

  /* surface frontale × coefficient de traînée (m²) selon le type de caisse */
  const SCX = { citadine: 0.66, berline: 0.62, suv: 0.84, utilitaire: 0.95, sport: 0.6 };

  /* marques dont les voitures ne sont pas bridées à 250 km/h */
  const SANS_LIMITEUR = ['Porsche', 'Lamborghini', 'Ferrari', 'McLaren'];

  /* temps de passage (s) et part de la force qui passe pendant le passage */
  const BOITES = {
    man: { passage: 0.25, coupure: 0 },
    auto: { passage: 0.24, coupure: 0.45 },
    dct: { passage: 0.12, coupure: 0.8 },
    ev: { passage: 0, coupure: 1 },
  };

  /* rayon de roulement (m) d'après la taille des pneus « 195/55 R16 » */
  api.rayon = function (taille) {
    const m = /(\d+)\/(\d+)\s*Z?R\s*(\d+)/.exec(taille || '');
    if (!m) {
      return 0.31;
    }
    return (+m[3] * 25.4 / 2 + +m[1] * +m[2] / 100) / 1000 * 0.97;
  };

  api.trainee = function (g, m, u) {
    const v = Math.abs(u);
    return ROULEMENT * m * G * Math.min(1, v / 0.3) + 0.5 * RHO * g.SCx * v * v;
  };

  api.vitesseMaxi = function (g, m) {
    let bas = 1;
    let haut = 150;
    for (let i = 0; i < 40; i++) {
      const v = (bas + haut) / 2;
      if (g.pMax * g.rendement > api.trainee(g, m, v) * v) {
        bas = v;
      } else {
        haut = v;
      }
    }
    return bas;
  };

  api.couple = function (g, rpm) {
    if (g.ev) {
      /* électrique : couple plein dès l'arrêt, puis puissance constante */
      return Math.min(g.cMax, g.pMax / Math.max(1, rpm * RAD));
    }
    const suralimente = g.turbo || g.diesel;
    const base = suralimente ? 0.5 : 0.7;
    const montee = suralimente ? lisse(g.ralenti, 1850, rpm) : lisse(g.ralenti, 0.62 * g.rpmPuissance, rpm);
    const plateau = g.cMax * (base + (1 - base) * montee);
    /* au-delà du régime de puissance, la puissance retombe d'environ 12 % à la zone rouge */
    const auDela = Math.max(0, (rpm - g.rpmPuissance) / Math.max(1, g.rouge - g.rpmPuissance));
    const forme = suralimente ? 1 : 0.8 + 0.2 * clamp(rpm / g.rpmPuissance, 0, 1);
    const puissance = g.pMax * forme * (1 - 0.12 * auDela * auDela);
    return Math.max(0, Math.min(plateau, puissance / Math.max(1, rpm * RAD)));
  };

  api.creer = function (fiche, reglages, rRoue) {
    const f = fiche || {};
    const e = f.eng || {};
    const r = reglages || {};
    const ev = !!(f.ev || e.fuel === 'electrique');
    const diesel = e.fuel === 'diesel';
    const ch = r.ch || e.ch || 90;
    const masse = r.mass || f.mass || 1250;
    const rpmFiche = e.rpm || (diesel ? 4800 : 6000);
    const g = {
      ev,
      diesel,
      turbo: /turbo/.test(e.asp || ''),
      pMax: ch * 735.5 * clamp(r.eng == null ? 1 : r.eng, 0, 1.5),
      cMax: (r.nm || e.nm || ch * 1.7) * clamp(r.eng == null ? 1 : r.eng, 0, 1.5),
      ralenti: ev ? 0 : diesel ? 800 : 850,
      rpmPuissance: ev ? 14000 : diesel ? rpmFiche * 0.82 : rpmFiche,
      rouge: ev ? 16000 : diesel ? rpmFiche : rpmFiche + 500,
      boite: ev ? 'ev' : BOITES[f.gb] ? f.gb : 'man',
      rendement: ev ? 0.92 : f.drive === 'awd' ? 0.84 : 0.88,
      SCx: (SCX[f.kind] || 0.64) * (1 + 3 * (r.trainee || 0)),
      appui: r.appui || 0,
      rRoue: rRoue || api.rayon(f.tyre),
    };
    g.rpmCouple = e.rpmNm || (g.diesel || g.turbo ? 1850 : 0.62 * g.rpmPuissance);   /* régime de couple maxi de la fiche s'il est connu */
    g.passage = BOITES[g.boite].passage;
    g.coupure = BOITES[g.boite].coupure;
    g.inertie = ev ? 0.06 : clamp(0.12 * Math.pow((e.ccm || 1600) / 1600, 0.7), 0.07, 0.3) * (r.volantAllege ? 0.75 : 1);
    /* limiteur : 250 km/h chez la plupart des constructeurs, aucun chez les marques de supercars ;
       électriques : vitesse maxi bridée selon la puissance du moteur */
    const libre = SANS_LIMITEUR.indexOf(f.mk) >= 0 || !!r.libre;   /* r.libre : moteur reprogrammé, bridage supprimé (js/58) */
    const limiteur = ev ? Math.min(230, 118 + 0.0013 * ch * ch) / 3.6 : libre ? 360 / 3.6 : 250 / 3.6;
    g.vLimite = Math.min(limiteur, r.vm || Infinity);
    g.vHaut = Math.min(api.vitesseMaxi(g, masse), limiteur * (ev ? 1.04 : 1.25));   /* une voiture bridée garde des rapports longs */
    /* rapports : le dernier atteint la vitesse maxi au régime de puissance, le 1er monte à environ 45 à 60 km/h */
    const n = ev ? 1 : clamp(f.gears || 5, 4, 8);
    const demul = r.demul || 1;
    const dernier = g.rpmPuissance * RAD / g.vHaut / demul;
    if (ev) {
      g.rapports = [g.rouge * RAD / (g.vHaut * 1.02)];
      return g;
    }
    if (f.rapports && f.pont && f.rapports.length === n) {
      /* étagement réel de la fiche (js/44) : démultiplication globale = rapport × pont ÷ rayon de roue */
      g.rapports = f.rapports.map(k => k * f.pont / g.rRoue / demul);
      return g;
    }
    const premier = g.rouge * RAD / (g.vHaut * g.rouge / g.rpmPuissance * (n >= 7 ? 0.2 : 0.22)) / demul;
    g.rapports = [];
    for (let k = 0; k < n; k++) {
      const t = Math.pow(k / (n - 1), 0.88);
      g.rapports.push(premier * Math.pow(dernier / premier, t));
    }
    return g;
  };

  api.etat = () => ({ rapport: 1, rpm: 0, passage: 0, vers: 1, attente: 0 });

  /* régime que les roues imposent au moteur sur un rapport */
  const rpmRoues = (g, k, u) => Math.abs(u) * g.rapports[k - 1] / RAD;

  /* choix automatique du rapport (boîte robotisée « intelligente ») */
  function choisirRapport(g, e, u, gaz) {
    const n = g.rapports.length;
    if (n === 1 || e.passage > 0 || e.attente > 0) {
      return e.rapport;
    }
    const k = e.rapport;
    const rpm = rpmRoues(g, k, u);
    const plein = gaz > 0.6;
    /* montée : près de la zone rouge pied au plancher, vers le régime de couple en roulant tranquillement */
    const seuilMontee = plein ? g.rouge * 0.97 : gaz > 0.05 ? g.rpmCouple * 1.25 + 500 : g.rpmCouple * 1.05;
    if (k < n && rpm > seuilMontee && rpmRoues(g, k + 1, u) > g.ralenti * 1.3) {
      return k + 1;
    }
    /* descente : pour ne pas caler, ou pour relancer pied au plancher (sans dépasser la zone rouge en dessous) */
    if (k > 1) {
      const enDessous = rpmRoues(g, k - 1, u);
      const trop = enDessous > g.rouge * 0.9;
      if (rpm < g.ralenti * 1.15 && !trop) {
        return k - 1;
      }
      if (plein && rpm < g.rpmPuissance * 0.62 && !trop && enDessous < g.rpmPuissance * 1.02) {
        return k - 1;
      }
    }
    return k;
  }

  api.force = function (g, e, u, gaz, h) {
    const n = g.rapports.length;
    const v = Math.abs(u);
    /* marche arrière : le 1er rapport, sans boîte à piloter */
    if (u < -0.3 || (gaz < -0.05 && v < 0.4)) {
      e.rapport = -1;
    } else if (e.rapport < 1) {
      e.rapport = 1;
    }
    const k = Math.max(1, e.rapport);
    /* passage de rapport en cours */
    if (e.passage > 0) {
      e.passage = Math.max(0, e.passage - h);
      if (e.passage === 0) {
        e.rapport = e.vers;
        e.attente = 0.35;
      }
    } else {
      e.attente = Math.max(0, e.attente - h);
      const choix = e.rapport >= 1 ? choisirRapport(g, e, u, gaz) : e.rapport;
      if (choix !== e.rapport) {
        e.vers = choix;
        if (g.passage > 0) {
          e.passage = g.passage;
        } else {
          e.rapport = choix;
        }
      }
    }
    const rapport = g.rapports[k - 1];
    const accel = clamp(gaz, 0, 1);
    /* régime : imposé par les roues, ou tenu au régime de décollage par l'embrayage qui patine */
    const roues = v * rapport / RAD;
    const decollage = g.ev ? 0 : g.ralenti + (Math.max(g.rpmCouple, 0.45 * g.rpmPuissance) - g.ralenti) * accel;
    let cible = Math.max(roues, g.ev ? 0 : g.ralenti, k === 1 ? decollage : 0);
    if (e.passage > 0) {
      /* pendant le passage, le régime rejoint celui du rapport suivant */
      const suivant = v * g.rapports[e.vers - 1] / RAD;
      cible = Math.max(g.ralenti, suivant + (cible - suivant) * (e.passage / g.passage));
    }
    e.rpm += (Math.min(cible, g.rouge * 1.01) - e.rpm) * Math.min(1, h * 25);
    let f = 0;
    if (accel > 0.02) {
      const rpmUtile = Math.max(roues, k === 1 ? decollage : g.ralenti);
      f = api.couple(g, rpmUtile) * accel * rapport * g.rendement;
      if (g.boite === 'auto' && k === 1 && roues < decollage) {
        /* convertisseur de couple : il multiplie le couple tant qu'il patine (jusqu'à × 1,8 à l'arrêt) */
        f *= 1 + 0.8 * (1 - roues / decollage);
      }
      if (e.passage > 0) {
        f *= g.coupure;
      }
      /* limiteur de régime (coupure d'injection) et limiteur de vitesse */
      f *= clamp((g.rouge * 1.01 - roues) / 120, 0, 1);
      f *= clamp((g.vLimite - v) / 0.8, 0, 1);
    } else if (v > 1 && e.rapport >= 1) {
      /* frein moteur (récupération d'énergie pour une électrique) */
      const frottement = g.ev ? g.cMax * 0.12 : g.cMax * (0.04 + 0.09 * e.rpm / g.rouge);
      f = -frottement * rapport * g.rendement * Math.min(1, v / 3) * (e.passage > 0 ? 0.3 : 1);
    }
    /* masse ajoutée par l'inertie des quatre roues, et du moteur quand il est lié aux roues (embrayage fermé, rapport engagé) */
    const lie = e.passage === 0 && !(k === 1 && roues < decollage);
    const masse = (lie ? g.inertie * rapport * rapport : 0) + 4 * 0.9 / (g.rRoue * g.rRoue);
    return { f, masse };
  };

  return api;
})();
window.__mwgmp = MWGMP;
