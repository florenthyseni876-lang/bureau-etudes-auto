'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const { attendre, attendreVisible, attendreCondition, cliquer, verifier } = require('../outils.js');

// Ambiance sonore selon le lieu (js/40x, MWAMB) :
//   1. en jeu, après un geste du joueur, le contexte audio tourne ; dans chaque type de lieu (ville, pavillons, campagne, autoroute,
//      zone industrielle, atelier, hall de concession, logement, commissariat), l'ambiance DOMINANTE est la bonne et ses couches jouent ;
//   2. la nuit : grillons, ville plus calme (rumeur de circulation plus faible), plus de tondeuse ni d'oiseaux ;
//   3. fondu entre deux lieux : les poids varient sans saut le long d'un trajet, et le volume d'une couche décroît progressivement
//      après un changement de lieu (pas de coupure) ;
//   4. au volant : l'extérieur est étouffé (passe-bas), et le vent de la vitesse couvre l'ambiance ;
//   5. réglages : curseurs « Volume général » et « Ambiance » dans le menu, mémorisés ; à zéro le son s'arrête ; onglet caché → en veille ;
//   6. bornes : nœuds audio et événements simultanés jamais au-delà de MWAMB.MAX_NOEUDS / MAX_EVENEMENTS ; coût de calcul faible ;
//   7. extraits audio : rendu hors ligne (OfflineAudioContext) de chaque ambiance en .wav dans BEA_CAPTURES (sinon le dossier temporaire,
//      jamais le dépôt), ni silencieux ni saturés.

module.exports = async function mecaAmbiance(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');                                     // clic = geste du joueur : le son est autorisé
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && __mw.S && window.__mwamb && window.__mwr, null, { timeout: 20000 });
  await attendre(800);
  const e = (f, a) => page.evaluate(f, a);
  await e(() => {
    if (window.__mwvie) { __mwvie.setWant(0, 0); __mwvie.clear(); }
    if (window.__mwt) __mwt.hasard = false;
    if (window.__mwdep) __mwdep.hasard = false;
    __mw.timeScale = 0;   // horloge arrêtée : l'heure ne change que quand le test la règle
    __mw.S.min = 10 * 60 + 30;
    window.__ambMax = { noeuds: 0, evts: 0 };
    __mw.on('tick', () => {
      const s = __mwamb.etat();
      __ambMax.noeuds = Math.max(__ambMax.noeuds, s.noeuds);
      __ambMax.evts = Math.max(__ambMax.evts, s.evenements.length);
    });
  });
  await page.mouse.click(640, 360);
  await page.keyboard.press('Escape').catch(() => {});
  await e(() => { if (__mw.paused) __mw.closePanel(); });
  await attendreCondition(page, () => __mwamb.etat().actif && __mwamb.etat().dominant, "l'ambiance ne démarre pas après un geste du joueur", 15000);

  // lieux types (coordonnées lues dans le monde)
  const lieux = await e(() => {
    const reg = id => __mwr.regions.find(r => r.id === id).spawn;
    const g = __mw.zone('garage1').ponts[0];
    const L = MWK.lot('concess_rd'), P = L.P, q = L.R.w((P.sx0 + P.sx1) / 2, (P.zb0 + P.zb1) / 2);
    const A = __mwr.roads.find(r => r.id === 'A2b').P.pos(60, 16);
    const c = MWPOLIA.commissariat;
    return {
      ville: { x: 0, z: 40 }, pavillons: reg('banlieue'), campagne: reg('campagne'), industrie: reg('port'),
      autoroute: { x: A[0], z: A[1] }, atelier: { x: g.x + 2.5, z: g.z }, concession: { x: q[0], z: q[1] },
      commissariat: { x: c.x, z: c.z + c.d / 2 + 6 },
    };
  });
  // attend que le son ait été recalculé pour la position et l'heure ACTUELLES du joueur (deux étapes de suite, la seconde
  // après au moins une analyse de plus) : jamais de délai fixe, la machine de test peut être très lente
  const aJour = async (raison) => {
    const n0 = await e(() => __mwamb.etat().analyses);
    await attendreCondition(page, (n0) => {
      const s = __mwamb.etat(), P = __mw.player(), a = s.etapeA;
      return s.actif && s.analyses >= n0 + 2 && a && Math.abs(a.x - P.x) < 1.5 && Math.abs(a.z - P.z) < 1.5 && a.minute === __mw.S.min;
    }, `${raison} : l'ambiance n'a pas été recalculée pour la position du joueur en 30 s`, 30000, n0);
    return e(() => Object.assign(__mwamb.etat(), { pos: [Math.round(__mw.player().x), Math.round(__mw.player().z)] }));
  };
  // téléporte le joueur (horloge arrêtée pendant la mesure), attend le recalcul, puis laisse jouer `attente` ms
  const aller = async (p, attente, nom) => {
    await e(p => { __mw.teleport(p.x, p.z, 0, 0); __mwr.ensure(p.x, p.z, true); }, p);
    await aJour(nom || 'déplacement');
    if (attente) {
      await attendre(attente);
    }
    return aJour(nom || 'déplacement');
  };

  // 1. ambiance dominante dans chaque lieu, de jour
  const vus = [];
  for (const nom of ['ville', 'pavillons', 'campagne', 'autoroute', 'industrie', 'atelier', 'concession', 'commissariat']) {
    const s = await aller(lieux[nom], 800, nom);
    verifier(s.actif, `${nom} : le contexte audio ne tourne pas (${s.contexte})`);
    verifier(s.dominant === nom, `${nom} : ambiance dominante « ${s.dominant} » en ${s.pos} (poids ${JSON.stringify(s.poids)})`);
    const couches = Object.keys(s.couches).filter(k => s.couches[k] > 0.002);
    verifier(couches.length >= 1, `${nom} : aucune couche ne joue`);
    vus.push(`${nom} [${couches.join('+')}${s.sources.length ? ' ; sources ' + s.sources.join(',') : ''}]`);
  }
  const atelier = await aller(lieux.atelier, 300, 'atelier');
  verifier(atelier.int > 0.9 && atelier.couches.radio > 0 && atelier.couches.local > 0, `atelier : intérieur ${atelier.int}, couches ${JSON.stringify(atelier.couches)}`);
  verifier(atelier.etouffement.frequence < 1000, `atelier : la rue n'est pas étouffée (${atelier.etouffement.frequence} Hz)`);
  // logement : on entre dans le studio
  await e(() => MWL.enter('appart'));
  await aJour('logement');
  const logement = await aJour('logement');
  verifier(logement.dominant === 'logement' && logement.couches.frigo > 0, `logement : dominante « ${logement.dominant} », couches ${JSON.stringify(logement.couches)}`);
  verifier(logement.etouffement.frequence < 1000, `logement : la rue n'est pas étouffée (${logement.etouffement.frequence} Hz)`);
  vus.push(`logement [${Object.keys(logement.couches).join('+')}]`);
  await e(() => MWL.leave());

  // 2. jour / nuit (même lieu, heure changée)
  const jourNuit = async (nom) => {
    await e(() => { __mw.S.min = 10 * 60 + 30; });
    const j = await aller(lieux[nom], 300, nom + ' (jour)');
    await e(() => { __mw.S.min = 23 * 60; });
    const n = await aJour(nom + ' (nuit)');
    return { j, n };
  };
  const pav = await jourNuit('pavillons');
  verifier(pav.n.nuit > 0.9 && pav.j.nuit < 0.1, `pavillons : nuit ${pav.j.nuit} → ${pav.n.nuit}`);
  verifier(pav.n.couches.grillons > 0 && !(pav.j.couches.grillons > 0.0015), `pavillons : grillons jour ${pav.j.couches.grillons}, nuit ${pav.n.couches.grillons}`);
  const v = await jourNuit('ville');
  verifier(v.n.cibles.rumeur < v.j.cibles.rumeur * 0.6, `ville : la nuit n'est pas plus calme (rumeur ${v.j.cibles.rumeur} → ${v.n.cibles.rumeur})`);
  const cadences = await e(() => {
    const a = __mwamb.analyser(0, 40, { heure: 23 }), b = __mwamb.analyser(0, 40, { heure: 10.5 });
    return { nuit: a.trafic, jour: b.trafic, travail: a.travail };
  });
  verifier(cadences.nuit < cadences.jour * 0.5 && cadences.travail === 0, `nuit : trafic ${cadences.nuit} (jour ${cadences.jour}), travail ${cadences.travail}`);
  await e(() => { __mw.S.min = 10 * 60 + 30; });

  // 3. fondu : poids continus le long d'un trajet ville → campagne (sortie ouest par la RN), et décroissance progressive en jeu
  const trajet = await e(() => {
    let max = 0, prec = null;
    const lieux = __mwamb.LIEUX;
    for (let x = -200; x >= -700; x -= 5) {
      const a = __mwamb.analyser(x, 40, { heure: 10.5 });
      if (prec) for (const l of lieux) max = Math.max(max, Math.abs(a.poids[l] - prec.poids[l]));
      prec = a;
    }
    return { max, debut: __mwamb.analyser(-200, 40).dominant, fin: __mwamb.analyser(-700, 40).dominant };
  });
  verifier(trajet.max < 0.2, `fondu : saut de poids de ${trajet.max.toFixed(2)} en 5 m`);
  verifier(trajet.debut === 'ville' && trajet.fin !== 'ville', `fondu : ${trajet.debut} → ${trajet.fin}`);
  await aller(lieux.ville, 3500, 'ville');
  const avant = await e(() => __mwamb.etat().gains.rumeur || 0);
  // après le changement de lieu, on relève le volume réel de la rumeur et l'horloge du contexte audio pendant le fondu ;
  // les relevés peuvent être très espacés sur une machine lente : on mesure donc la DURÉE du fondu en temps audio
  const fondu = await e(async (p) => {
    const releves = [[+(__mwamb.etat().gains.rumeur || 0).toFixed(4), __mwamb.etat().temps]];   // instant du départ
    __mw.teleport(p.x, p.z, 0, 0);
    const t0 = performance.now();
    while (performance.now() - t0 < 30000) {
      await new Promise(r => setTimeout(r, 100));
      const s = __mwamb.etat(), g = s.gains.rumeur || 0;
      releves.push([+g.toFixed(4), s.temps]);
      if (releves.length > 5 && g < releves[0][0] * 0.1) break;
    }
    return releves;
  }, lieux.campagne);
  // dernier relevé encore au-dessus de 90 % (au pire l'instant du départ : le fondu ne commence pas avant)
  const haut = fondu.filter(r => r[0] >= avant * 0.9).pop() || fondu[0];
  const bas = fondu.find(r => r[0] < avant * 0.2);
  const pendant = (fondu.find(r => r[0] < avant * 0.95) || [0])[0];
  const duree = haut && bas ? bas[1] - haut[1] : 0;
  const apres = { gains: { rumeur: fondu[fondu.length - 1][0] } };
  verifier(avant > 0.01 && duree >= 1, `fondu : la rumeur passe de 90 % à moins de 20 % en ${duree.toFixed(2)} s d'horloge audio ` +
    `(attendu au moins 1 s ; relevés ${fondu.slice(0, 10).map(r => r.join('@')).join(', ')}…)`);
  verifier((apres.gains.rumeur || 0) < avant * 0.25, `fondu : la rumeur reste à ${apres.gains.rumeur} après 30 s à la campagne`);

  // 4. au volant : étouffement, puis le vent de la vitesse couvre l'ambiance
  const aPied = await aller(lieux.autoroute, 1200);
  await e((p) => {
    const R = __mwr.roads.find((q) => q.id === 'A2b').P, pos = R.pos(60, 4.35), t = R.tan(60), c = __mw.S.car;
    c.x = pos[0]; c.z = pos[1]; c.ry = Math.atan2(t[0], t[1]);
    __mw.teleport(pos[0], pos[1], c.ry, 0);
  });
  await page.keyboard.press('f');
  await attendreCondition(page, () => __mw.player().inCar, 'on ne monte pas dans la voiture', 8000);
  await attendreCondition(page, () => { const a = __mwamb.etat().etouffement; return a.frequence <= 800; },
    "au volant : l'extérieur n'est pas étouffé après 30 s", 30000);
  const arret = await aJour('au volant');
  verifier(arret.etouffement.frequence <= 800 && arret.etouffement.gain < aPied.etouffement.gain * 0.7,
    `au volant : extérieur non étouffé (${JSON.stringify(arret.etouffement)}, à pied ${JSON.stringify(aPied.etouffement)})`);
  await page.keyboard.down('z');
  // la Golf TDI de départ met une dizaine de secondes de jeu pour atteindre 90 km/h ; sur le rendu logiciel de test, le temps du jeu
  // avance deux à trois fois moins vite que l'horloge : on laisse donc 60 s
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) > 25, "la voiture n'atteint pas 90 km/h", 60000);
  // la voiture roule : on attend que l'étape suivante ait vu la vitesse (au plus 30 s)
  await page.waitForFunction(g => __mwamb.etat().etouffement.gain < g * 0.6 && Math.abs(__mw.playerCar().speed) > 25,
    arret.etouffement.gain, { timeout: 30000 }).catch(() => {});
  const vite = await e(() => ({ s: __mwamb.etat(), v: __mw.playerCar().speed }));
  await page.keyboard.up('z');
  verifier(vite.s.etouffement.gain < arret.etouffement.gain * 0.6,
    `à ${(vite.v * 3.6).toFixed(0)} km/h, l'ambiance n'est pas couverte (gain ${vite.s.etouffement.gain}, à l'arrêt ${arret.etouffement.gain})`);
  await page.keyboard.press('f');
  await attendre(800);

  // 5. réglages : curseurs du menu, mémorisés ; à zéro → contexte en veille ; onglet caché → en veille
  await e(() => __mw.menu());
  await attendreVisible(page, '#mwRoot input[data-son="ambiance"]', 'curseur « Ambiance » absent du menu');
  verifier(await page.locator('#mwRoot input[data-son="general"]').count() === 1, 'curseur « Volume général » absent du menu');
  const regler = (id, v) => page.$eval(`#mwRoot input[data-son="${id}"]`, (el, v) => {
    el.value = String(v);
    el.dispatchEvent(new Event('input', { bubbles: true }));
  }, v);
  await regler('ambiance', 50);
  await regler('general', 40);
  const memo = await e(() => ({ n: __mwamb.niveau(), g: __mwson.volume(), ln: localStorage.getItem('bea.meca.ambiance'),
    lg: localStorage.getItem('bea.meca.volume'), voulu: __mwamb.etat().volumeVoulu, txt: document.querySelector('[data-son-val="ambiance"]').textContent }));
  verifier(memo.n === 0.5 && memo.ln === '0.5' && memo.g === 0.4 && memo.lg === '0.4', `réglages non mémorisés : ${JSON.stringify(memo)}`);
  verifier(Math.abs(memo.voulu - 0.4 * 0.5 * 0.4) < 0.005, `volume en pause : ${memo.voulu} (attendu 0,08 = 0,4 × 0,5 × 0,4)`);
  verifier(/50\s*%/.test(memo.txt), `affichage du curseur : « ${memo.txt} »`);
  await regler('ambiance', 0);
  await attendreCondition(page, () => __mwamb.etat().contexte === 'suspended', "réglage « Ambiance » à zéro : le son ne s'arrête pas", 5000);
  await regler('ambiance', 80);
  await regler('general', 55);
  await e(() => __mw.closePanel());
  await attendreCondition(page, () => __mwamb.etat().actif, "l'ambiance ne reprend pas", 5000);
  await e(() => {
    Object.defineProperty(document, 'hidden', { configurable: true, get: () => true });
    document.dispatchEvent(new Event('visibilitychange'));
  });
  await attendreCondition(page, () => __mwamb.etat().contexte === 'suspended', "onglet caché : l'ambiance continue", 5000);
  await e(() => {
    delete document.hidden;
    document.dispatchEvent(new Event('visibilitychange'));
  });
  await attendreCondition(page, () => __mwamb.etat().actif, "onglet de nouveau visible : l'ambiance ne reprend pas", 5000);

  // 6. bornes et coût
  await aller(lieux.atelier, 4000);
  const bornes = await e(() => ({ max: window.__ambMax, MAXN: __mwamb.MAX_NOEUDS, MAXE: __mwamb.MAX_EVENEMENTS, cout: __mwamb.etat().coutMs }));
  verifier(bornes.max.noeuds <= bornes.MAXN, `nœuds audio : ${bornes.max.noeuds} (borne ${bornes.MAXN})`);
  verifier(bornes.max.evts <= bornes.MAXE, `événements simultanés : ${bornes.max.evts} (borne ${bornes.MAXE})`);
  verifier(bornes.cout.moyen < 2 && bornes.cout.max < 30, `coût d'une étape d'ambiance : ${JSON.stringify(bornes.cout)} ms`);

  // 7. extraits audio hors ligne (.wav) : un par ambiance, jour et nuit, fondu, au volant
  const dossier = path.join(process.env.BEA_CAPTURES || os.tmpdir(), 'ambiances');
  fs.mkdirSync(dossier, { recursive: true });
  const extraits = ['ville', 'ville-nuit', 'pavillons', 'pavillons-nuit', 'campagne', 'campagne-nuit', 'autoroute', 'industrie', 'atelier',
    'concession', 'logement', 'commissariat', 'fondu', 'ville-volant'];
  const niveaux = [];
  for (const nom of extraits) {
    const [lieu, opt] = nom.split('-');
    const r = await e(o => __mwamb.enregistrer(o), { lieu, nuit: opt === 'nuit', auVolant: opt === 'volant', vitesse: opt === 'volant' ? 14 : 0,
      secondes: +(process.env.BEA_AMBIANCE_S || 20) });
    fs.writeFileSync(path.join(dossier, nom + '.wav'), Buffer.from(r.wav, 'base64'));
    verifier(r.rms > 0.003, `extrait ${nom} : presque silencieux (rms ${r.rms})`);
    verifier(r.crete < 0.95, `extrait ${nom} : saturé (crête ${r.crete})`);
    verifier(r.maxNoeuds <= bornes.MAXN && r.maxEvts <= bornes.MAXE, `extrait ${nom} : ${r.maxNoeuds} nœuds, ${r.maxEvts} événements`);
    niveaux.push(`${nom} ${(20 * Math.log10(r.rms)).toFixed(0)} dB`);
  }

  return `${vus.join(' · ')} | nuit : grillons, rumeur ${v.j.cibles.rumeur.toFixed(3)} → ${v.n.cibles.rumeur.toFixed(3)} | ` +
    `fondu ${avant.toFixed(3)} → ${pendant.toFixed(3)} → (90→20 % en ${duree.toFixed(1)} s) ${(apres.gains.rumeur || 0).toFixed(3)} | volant ${arret.etouffement.frequence} Hz, ` +
    `gain ${aPied.etouffement.gain} → ${arret.etouffement.gain} → ${vite.s.etouffement.gain} à ${(vite.v * 3.6).toFixed(0)} km/h | ` +
    `max ${bornes.max.noeuds} nœuds, ${bornes.max.evts} événements, étape ${bornes.cout.moyen} ms (max ${bornes.cout.max}) | ` +
    `extraits dans ${dossier} : ${niveaux.join(', ')}`;
};
module.exports.titre = 'mécanicien : ambiance sonore selon le lieu (ville, pavillons, campagne, autoroute, usines, atelier, concession, logement), jour et nuit, fondus, volant, réglages';
module.exports.appareil = 'bureau';
