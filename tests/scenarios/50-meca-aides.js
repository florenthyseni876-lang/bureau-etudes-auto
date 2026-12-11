'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien (aides à la conduite) : avec les aides (par défaut), slalom et virage à 50 et 90 km/h au clavier simulé sans perte de
// contrôle, freinage stable en ligne droite ; sans aides, une propulsion puissante glisse mais se rattrape ; le réglage est dans le menu.
// Avec les aides, on accélère en virage (l'anti-patinage ne retire que l'adhérence que le virage demande), de série et après préparation.
module.exports = async function mecaAides(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwphys && window.__mw.aides, null, { timeout: 15000 });
  await attendre(800);

  const r = await page.evaluate(() => {
    const P = __mwphys;
    const specDe = (id, traction) => {
      const f = MWCARS.get(id);
      const p = P.spec({ L: f.L, W: f.W, H: f.H, WB: f.WB, mdl: id }, { vm: 40 });
      if (traction) {
        const avant = traction === 'fwd' ? .4 : .47;
        Object.assign(p, { traction, a: p.WB * avant, b: p.WB * (1 - avant) });
      }
      return p;
    };
    // le clavier : le volant est tout à gauche ou tout à droite (jamais progressif), on change de côté toutes les secondes
    const slalom = (p, kmh, aides) => {
      const s = P.state(0, 0, 0);
      s.u = kmh / 3.6;
      let wMax = 0, rMax = 0, fini = true;
      for (let t = 0; t < 12; t += .01) {
        const volant = Math.floor(t / (kmh < 60 ? 1 : 1.6)) % 2 ? 1 : -1;
        P.step(s, p, { gaz: s.u < kmh / 3.6 ? .6 : 0, volant, frein: false, aides }, .01);
        wMax = Math.max(wMax, Math.abs(s.w));
        rMax = Math.max(rMax, Math.abs(s.r));
        if (![s.x, s.z, s.ry, s.u, s.w, s.r].every(Number.isFinite)) fini = false;
      }
      return { wMax, rMax, fini, uFinal: s.u };
    };
    const virage = (p, kmh, aides) => {
      const s = P.state(0, 0, 0);
      s.u = kmh / 3.6;
      let wMax = 0;
      for (let t = 0; t < 4; t += .01) {
        P.step(s, p, { gaz: s.u < kmh / 3.6 ? .6 : 0, volant: 1, frein: false, aides }, .01);
        wMax = Math.max(wMax, Math.abs(s.w));
      }
      return { wMax, rayon: Math.hypot(s.u, s.w) / Math.max(1e-6, Math.abs(s.r)) };
    };
    const freinage = (p, aides) => {
      const s = P.state(0, 0, 0);
      s.u = 25;
      let lacet = 0, distance = 0;
      while (s.u > .1) {
        P.step(s, p, { gaz: -1, volant: 0, frein: false, aides }, .01);
        lacet = Math.max(lacet, Math.abs(s.w), Math.abs(s.r) * 2);
        distance += s.u * .01;
      }
      return { lacet, distance };
    };
    const voitures = { traction: specDe('clio4'), propulsion: specDe('bmw320d'), integrale: specDe('xc60'), puissante: specDe('m3g80') };
    const aides = {};
    for (const nom of Object.keys(voitures)) {
      aides[nom] = {};
      for (const kmh of [50, 90]) {
        aides[nom][kmh] = { slalom: slalom(voitures[nom], kmh, true), virage: virage(voitures[nom], kmh, true) };
      }
      aides[nom].frein = freinage(voitures[nom], true);
    }
    // sans aides : la propulsion de 480 ch part en glisse à pleine accélération en virage, et se rattrape au contre-braquage
    const m3 = voitures.puissante;
    const pleinGaz = (aides) => {
      const e = P.state(0, 0, 0);
      e.u = 10;
      let wMax = 0;
      for (let t = 0; t < 4; t += .01) {
        P.step(e, m3, { gaz: 1, volant: .8, frein: false, aides }, .01);
        wMax = Math.max(wMax, Math.abs(e.w));
      }
      return { wMax };
    };
    const sans = pleinGaz(false);
    const avec = pleinGaz(true);
    const s = P.state(0, 0, 0);
    s.u = 10;
    let reaction = null;
    for (let t = 0; t < 8; t += .01) {
      let volant = .8, gaz = 1;
      if (reaction == null && Math.abs(s.w) > 1.5) reaction = t + .25;
      if (reaction != null && t >= reaction) {
        volant = (s.r < 0 ? -.5 : .5) * Math.min(1, Math.abs(s.w) / 3);
        gaz = .15;
      }
      P.step(s, m3, { gaz, volant, frein: false, aides: false }, .01);
    }
    // accélérer en virage (comme dans un jeu de course) : pied au plancher et volant au clavier tout d'un côté, depuis 30 km/h,
    // la voiture prend de la vitesse ET tourne, de série et préparée (+40 % de puissance, semi-slicks, allègement, autobloquant)
    const enVirage = (id, prepa) => {
      const f = MWCARS.get(id);
      const drv = prepa ? { ch: f.eng.ch * 1.4, nm: f.eng.nm * 1.35, mass: f.mass - 90, grip: 1.32, trac: .1, turn: 1.37, brk: 1.5 } : {};
      const p = P.specModele(id, drv);
      const e = P.state(0, 0, 0);
      e.u = 30 / 3.6;
      let wMax = 0;
      for (let t = 0; t < 3; t += .01) {
        P.step(e, p, { gaz: 1, volant: 1, frein: false, aides: true }, .01);
        wMax = Math.max(wMax, Math.abs(e.w));
      }
      return { kmh: e.u * 3.6, cap: Math.abs(e.ry) * 180 / Math.PI, wMax };
    };
    const virages = {};
    for (const id of ['clio4', 'golfgti', 'bmw320d', 'm3g80', 'xc60', 'zoe']) {
      virages[id] = { serie: enVirage(id, false), prepa: enVirage(id, true) };
    }
    return { aides, sans, avec, rattrape: Math.abs(s.w), reaction, virages };
  });

  for (const nom of Object.keys(r.aides)) {
    for (const kmh of [50, 90]) {
      const a = r.aides[nom][kmh];
      verifier(a.slalom.fini && a.slalom.wMax < 2.2 && a.slalom.rMax < 1.2 && a.slalom.uFinal > kmh / 3.6 * .85,
        `${nom} à ${kmh} km/h : perte de contrôle dans le slalom avec les aides (dérive ${a.slalom.wMax.toFixed(1)} m/s)`);
      verifier(a.virage.wMax < 2.2, `${nom} à ${kmh} km/h : perte de contrôle dans le virage avec les aides (dérive ${a.virage.wMax.toFixed(1)} m/s)`);
    }
    verifier(r.aides[nom].frein.lacet < .3, `${nom} : le freinage de 90 km/h à 0 dévie (${r.aides[nom].frein.lacet.toFixed(2)})`);
  }
  verifier(r.sans.wMax > 5, `sans aides, la propulsion de 480 ch devrait glisser (dérive ${r.sans.wMax.toFixed(1)} m/s)`);
  verifier(r.avec.wMax < 3, `avec les aides, la même voiture reste contrôlable (dérive ${r.avec.wMax.toFixed(1)} m/s)`);
  verifier(r.reaction != null && r.rattrape < 1.5, `sans aides, le contre-braquage ne rattrape pas la glisse (dérive finale ${r.rattrape.toFixed(1)} m/s)`);

  for (const id of Object.keys(r.virages)) {
    for (const k of ['serie', 'prepa']) {
      const v = r.virages[id][k];
      // volant à fond, la voiture tourne franchement (≈ 88 % de l'adhérence) : elle gagne moins de vitesse qu'avec l'ancien braquage
      // timide (45 km/h, 60° en 3 s), mais elle accélère toujours et tourne deux fois plus (plus de 90°)
      verifier(v.kmh > 33 && v.cap > 90 && v.wMax < 2.2,
        `${id} (${k}) : pied au plancher en braquant, la voiture doit accélérer et tourner (${v.kmh.toFixed(0)} km/h après 3 s, cap ${v.cap.toFixed(0)}°)`);
    }
  }

  // le réglage du menu : aides activées par défaut, désactivables, mémorisées
  verifier(await page.evaluate(() => __mw.aides.on), 'les aides à la conduite ne sont pas activées par défaut');
  await page.keyboard.press('Escape');
  await attendreVisible(page, '.mw-pn [data-mw="aides"]', "le menu n'a pas de réglage des aides à la conduite");
  await cliquer(page, '.mw-pn [data-mw="aides"]', 'bouton des aides absent');
  await attendreVisible(page, '.mw-pn [data-mw="aides"]', 'le menu ne revient pas');
  const apres = await page.evaluate(() => ({ on: __mw.aides.on, memo: localStorage.getItem('bea.meca.aides'), texte: document.querySelector('.mw-pn [data-mw="aides"]').textContent }));
  verifier(apres.on === false && apres.memo === '0' && /désactivées/.test(apres.texte), `le réglage des aides ne se désactive pas (${JSON.stringify(apres)})`);
  await cliquer(page, '.mw-pn [data-mw="aides"]', 'bouton des aides absent');
  await attendreVisible(page, '.mw-pn [data-mw="aides"]', 'le menu ne revient pas');
  verifier(await page.evaluate(() => __mw.aides.on && localStorage.getItem('bea.meca.aides') === '1'), 'le réglage des aides ne se réactive pas');
  const pire = Math.max(...Object.values(r.aides).map(a => Math.max(a[50].slalom.wMax, a[90].slalom.wMax, a[50].virage.wMax, a[90].virage.wMax)));
  return `slalom et virages à 50 et 90 km/h sans perte de contrôle (dérive max ${pire.toFixed(1)} m/s), sans aides : glisse de ${r.sans.wMax.toFixed(0)} m/s rattrapée`;
};
module.exports.titre = 'mécanicien (aides à la conduite) : slalom, virages, freinage stable, réglage du menu';
module.exports.appareil = 'bureau';
