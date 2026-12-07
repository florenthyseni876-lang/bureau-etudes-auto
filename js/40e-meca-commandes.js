'use strict';
/* ───────────── Mode « Mécanicien » — COMMANDES DE CONDUITE : pédales tactiles et manette ─────────────
   Au clavier, accélérer (Z ou flèche haut) et braquer (Q / D ou flèches) sont des touches séparées. Au tactile, en revanche, le
   joystick de js/40 servait à la fois de volant et d'accélérateur : poussé à fond sur le côté pour braquer, il ne donnait plus
   de gaz (et au mieux 70 % de gaz et 70 % de volant en diagonale). Ce module donne au conducteur :
     · au tactile : deux pédales à droite de l'écran (accélérateur et frein, avec un appui long sur le frein à l'arrêt pour
       reculer comme au clavier), utilisables en même temps que le joystick (chaque doigt est suivi séparément : multi-touch) ;
       dès qu'une pédale est enfoncée, le joystick ne sert plus que de volant (un pouce qui glisse vers le bas ne freine pas) ;
     · à la manette (API Gamepad, disposition standard) : stick gauche = volant, gâchette droite = accélérateur,
       gâchette gauche = frein / marche arrière, B = frein à main, bouton « vue » (Select / Back) = vue suivante (comme C).
   Les commandes arrivent dans js/40 par MW.entreeConduite {volant, gaz, frein, frainMain} (ajoutées au clavier et au joystick).

   ═══ API `MWCMD` (aussi `window.__mwcmd`) ═══
   MWCMD.etat()                 {pedales: {gaz, frein}, manette: {connectee, nom, volant, gaz, frein}, entree: copie de MW.entreeConduite}
   MWCMD.pedale(nom, appuye)    appuie ou relâche une pédale ('gaz' | 'frein') sans toucher l'écran (tests)
   MWCMD.manetteTest(pad)       remplace navigator.getGamepads par une manette factice {axes, buttons:[{value, pressed}]} (tests) ;
                                null rend la vraie */
const MWCMD = (() => {
  const api = {};
  const clamp = (v, a, b) => (v < a ? a : v > b ? b : v);
  const ZONE_MORTE = 0.12;

  const pedales = { gaz: 0, frein: 0 };
  const doigts = { gaz: new Set(), frein: new Set() };
  const manette = { connectee: false, nom: '', volant: 0, gaz: 0, frein: 0, frainMain: false, vue: false };
  let manetteFactice = null;
  let annoncee = false;

  /* ═══════════ Pédales tactiles ═══════════ */
  let boutons = null;
  function creerPedales() {
    const zone = document.getElementById('mwTouch');
    if (!zone) {
      return null;
    }
    const bloc = document.createElement('div');
    bloc.className = 'mw-pedales';
    const fabriquer = (nom, texte, titre) => {
      const b = document.createElement('button');
      b.type = 'button';
      b.className = 'mw-pedale ' + nom;
      b.textContent = texte;
      b.setAttribute('aria-label', titre);
      const lacher = (e) => {
        doigts[nom].delete(e.pointerId);
        pedales[nom] = doigts[nom].size ? 1 : 0;
        b.classList.toggle('on', pedales[nom] > 0);
      };
      b.addEventListener('pointerdown', (e) => {
        e.preventDefault();
        doigts[nom].add(e.pointerId);
        try {
          b.setPointerCapture(e.pointerId);
        } catch (err) { /* capture impossible : on suit quand même le doigt */ }
        pedales[nom] = 1;
        b.classList.add('on');
      });
      b.addEventListener('pointerup', lacher);
      b.addEventListener('pointercancel', lacher);
      b.addEventListener('lostpointercapture', lacher);
      b.addEventListener('contextmenu', (e) => e.preventDefault());
      bloc.appendChild(b);
      return b;
    };
    const frein = fabriquer('frein', 'Frein', 'Frein (appui long à l\'arrêt : marche arrière)');
    const gaz = fabriquer('gaz', 'Gaz', 'Accélérateur');
    zone.appendChild(bloc);
    return { bloc, frein, gaz };
  }

  api.pedale = function (nom, appuye) {
    if (nom !== 'gaz' && nom !== 'frein') {
      return;
    }
    pedales[nom] = appuye ? 1 : 0;
    doigts[nom].clear();
  };

  /* ═══════════ Manette (API Gamepad) ═══════════ */
  function lireManette() {
    let pads = [];
    try {
      pads = manetteFactice ? [manetteFactice] : (navigator.getGamepads ? Array.from(navigator.getGamepads()) : []);
    } catch (e) {
      pads = [];
    }
    const pad = pads.find((p) => p && p.connected !== false && p.axes && p.buttons);
    if (!pad) {
      manette.connectee = false;
      manette.volant = manette.gaz = manette.frein = 0;
      manette.frainMain = false;
      return;
    }
    if (!annoncee && !manetteFactice) {
      annoncee = true;
      MW.toast('Manette détectée : stick gauche pour braquer, gâchette droite pour accélérer, gauche pour freiner, B frein à main.',
        'info', 'manette');
    }
    const bouton = (i) => {
      const b = pad.buttons[i];
      if (!b) {
        return 0;
      }
      return typeof b === 'object' ? b.value || (b.pressed ? 1 : 0) : +b;
    };
    const x = pad.axes[0] || 0;
    /* zone morte puis courbe douce : précis au centre, braquage complet en butée */
    const utile = Math.max(0, Math.abs(x) - ZONE_MORTE) / (1 - ZONE_MORTE);
    manette.connectee = true;
    manette.nom = pad.id || 'manette';
    manette.volant = Math.sign(x) * Math.pow(utile, 1.4);
    manette.gaz = clamp(bouton(7), 0, 1);
    manette.frein = clamp(bouton(6), 0, 1);
    manette.frainMain = bouton(1) > 0.5;
    const vue = bouton(8) > 0.5;
    if (vue && !manette.vue && MW.player().inCar && typeof MWVIT !== 'undefined') {
      MWVIT.changerVue();
    }
    manette.vue = vue;
  }

  api.manetteTest = function (pad) {
    manetteFactice = pad || null;
  };

  /* ═══════════ Boucle : tout est additionné dans MW.entreeConduite ═══════════ */
  MW.on('tick', () => {
    if (!MW.isOpen() || !MW.entreeConduite) {
      return;
    }
    if (!boutons) {
      boutons = creerPedales();
    }
    lireManette();
    const e = MW.entreeConduite;
    const auVolant = MW.player().inCar && !MW.paused;
    e.volant = auVolant ? manette.volant : 0;
    e.gaz = auVolant ? clamp(pedales.gaz + manette.gaz, 0, 1) : 0;
    e.frein = auVolant ? clamp(pedales.frein + manette.frein, 0, 1) : 0;
    e.frainMain = auVolant && manette.frainMain;
    e.pedale = auVolant && (pedales.gaz > 0 || pedales.frein > 0);
  });

  api.etat = () => ({
    pedales: Object.assign({}, pedales),
    manette: { connectee: manette.connectee, nom: manette.nom, volant: manette.volant, gaz: manette.gaz, frein: manette.frein },
    entree: Object.assign({}, MW.entreeConduite),
  });
  return api;
})();
window.__mwcmd = MWCMD;
