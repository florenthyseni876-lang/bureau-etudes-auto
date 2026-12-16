'use strict';
const { attendre, attendreVisible, cliquer, verifier, attendreCondition } = require('../outils.js');

// Mode Mécanicien (police, js/62, 62n, 62v, 62i) :
//  1. règles : limitations par rue, panneaux, barème, permis à 12 points ;
//  2. présence : patrouilles qui roulent en ville et sur les routes des régions, commissariat avec voitures garées, radars ; densité
//     maximale (au plus une voiture à moins de 150 m en moyenne en ville, presque aucune à la campagne) ;
//  3. graphe routier : itinéraire du centre-ville vers une nationale, prédiction de trajectoire, axes de fuite hors des carrefours ;
//  4. contrôle simple : sommation, le joueur se range, policier à la portière, dialogue, amende de 135 €, 2 points ;
//  5. SÉQUENCE DE POURSUITE (captures) : excès de vitesse sans patrouille en vue → une patrouille surgit derrière (« REPÉRÉ »),
//     gyrophares et rétroviseur, refus d'obtempérer (niveau 2), renforts et rôles (suiveur, intercepteur), niveau 4 et barrage,
//     le joueur s'arrête → plusieurs voitures autour, policier qui marche jusqu'à la portière, amende lourde et frais de procédure, la
//     voiture reste au joueur (plus de fourrière) ;
//  5 bis. contrôle de conformité (vitres trop teintées) : plus aucun contrôle tiré au hasard (js/58) ; une patrouille qui croise la voiture
//     la contrôle (motif affiché), policier à la portière, amende, rien d'enlevé, pas de nouveau contrôle tout de suite ;
//  6. perte de vue : zone de recherche sur la carte, puis fuite réussie (avis par courrier) ; le joueur percute une voiture de police
//     arrêtée : elle est poussée (chocs selon les masses, js/40p) et le choc est verbalisé ;
//  7. appels de dessin raisonnables avec plusieurs voitures de police.
// Captures (BEA_CAPTURES, sinon le dossier temporaire) : police-*.png.
module.exports = async function mecaPolice(page, env) {
  const os = require('os');
  const path = require('path');
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  const capture = (nom) => page.screenshot({ path: path.join(dossier, `police-${nom}.png`) });
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && window.__mw.S && window.__mwpol && window.__mwvie && window.__mwpolia, null, { timeout: 15000 });
  await attendre(1000);
  const e = (f, a) => page.evaluate(f, a);
  await e(() => { __mwpol.reglages.actif = true; });   // sous automate, la police ne verbalise que si un test l'active

  // 1. barème, limitations, panneaux
  const b = await e(() => {
    const P = __mwpol;
    return {
      lim: [P.limiteAt(-60, 0), P.limiteAt(-60, -150), P.limiteAt(150, -60), P.limiteAt(0, 80)],
      amendes: [P.bareme({ type: 'vitesse', exces: 12 }).montant, P.bareme({ type: 'vitesse', exces: 27 }).montant, P.bareme({ type: 'vitesse', exces: 55 }).montant,
        P.bareme({ type: 'feu' }).points, P.bareme({ type: 'fuite' }).montant, P.bareme({ type: 'police' }).montant],
      panneaux: __mw.scene.getObjectByName('panneaux-limite') ? __mw.scene.getObjectByName('panneaux-limite').children.length : 0,
      points: P.etat().points,
    };
  });
  verifier(b.lim.join() === '50,30,70,50', `limitations par rue inattendues : ${b.lim.join(', ')} (attendu 50, 30, 70, 50)`);
  verifier(b.amendes[0] < b.amendes[1] && b.amendes[1] < b.amendes[2] && b.amendes[4] >= 1000 && b.amendes[5] > 300, `barème incohérent : ${b.amendes.join(', ')}`);
  verifier(b.panneaux >= 6, `panneaux de limitation absents (${b.panneaux} maillages)`);
  verifier(b.points === 12, `le permis ne démarre pas à 12 points (${b.points})`);

  // 2. présence : patrouilles qui roulent, commissariat, radars (en ville, une patrouille un peu plus d'une fois sur deux : le tirage de
  // présence est forcé pour le test)
  await e(() => { __mwpol.hasard = () => 0.05; MWPOLIA.nouveauTirage(); });
  await attendreCondition(page, () => __mwpol.unites().filter(u => u.etat === 'patrouille').length >= 1, 'aucune patrouille en ville', 60000);
  const u0 = await e(() => __mwpol.unites().filter(u => u.etat === 'patrouille'));
  await attendre(2500);
  const u1 = await e(() => __mwpol.unites());
  const bouge = u0.some(a => { const c = u1.find(q => q.id === a.id); return c && Math.hypot(c.x - a.x, c.z - a.z) > 3; });
  verifier(u0.every(u => !u.lumieres) && bouge, `les patrouilles devraient rouler sans gyrophares (${JSON.stringify(u0)})`);
  const pres = await e(() => ({
    voulues: MWPOLIA.voulues(), radars: MWPOLIA.radars.length, com: !!__mw.zone('commissariat'),
    garees: __mwpol.unites().filter(u => u.etat === 'garee').length, dCom: Math.hypot(MWPOLIA.commissariat.x + 26, MWPOLIA.commissariat.z - 9),
    ville: MWPOLIA.presence(0, 0), campagne: MWPOLIA.presence(MWR.regions.find(r => r.id === 'campagne').cx, MWR.regions.find(r => r.id === 'campagne').cz),
  }));
  verifier(pres.voulues >= 1 && pres.radars >= 3 && pres.com, `présence insuffisante (${JSON.stringify(pres)})`);
  verifier(pres.garees === 2 || pres.dCom > 400, `deux voitures garées devant le commissariat attendues (${JSON.stringify(pres)})`);
  await e(() => { __mwpol.hasard = Math.random; });
  // 2 bis. densité maximale (demande du joueur : « trop de police partout ») : en roulant en ville, en moyenne au plus une voiture de
  // police à moins de 150 m ; à la campagne, presque jamais
  verifier(pres.voulues <= 3 && pres.ville <= 0.7 && pres.campagne <= 0.15, `trop de patrouilles voulues (${JSON.stringify(pres)})`);
  const densite = async (filtre, n) => e(async ({ f, n }) => {
    const att = ms => new Promise(r => setTimeout(r, ms));
    const V = MWPOLR.voies().filter(v => v.genre === 'rue' && v.len > 80 && new Function('v', 'return ' + f)(v));
    let voie = V[Math.floor(V.length / 3)], s = 5, somme = 0, max = 0;
    for (let i = 0; i < n; i++) {
      const q = MWPOLR.avancer(voie, s, MWPOLR.vitesse(voie) * 0.5);
      voie = q.voie; s = q.s;
      __mw.teleport(q.x, q.z, Math.atan2(q.tx, q.tz), 0);
      await att(500);
      const k = MWPOLIA.unites.filter(u => u.etat !== 'garee' && Math.hypot(u.x - q.x, u.z - q.z) < 150).length;
      somme += k; max = Math.max(max, k);
    }
    return { moyenne: somme / n, max };
  }, { f: filtre, n });
  const dVille = await densite('v.centre', 40);
  verifier(dVille.moyenne <= 1, `trop de police en ville : ${dVille.moyenne.toFixed(2)} voiture(s) à moins de 150 m en moyenne (max ${dVille.max})`);
  const dCampagne = await densite("!v.centre && MWR.regionAt(v.pts[0][0], v.pts[0][1]).id === 'campagne'", 30);
  verifier(dCampagne.moyenne <= 0.3, `trop de police à la campagne : ${dCampagne.moyenne.toFixed(2)} voiture(s) à moins de 150 m en moyenne`);
  // sur l'autoroute, on en croise parfois (le tirage de présence est forcé pour le test)
  await e(() => {
    __mwpol.hasard = () => 0.05;
    const v = MWPOLR.voies().find(q => q.cls === 'autoroute' && q.genre === 'rue' && q.len > 300);
    const p = MWPOLR.at(v, v.len / 2);
    __mw.teleport(p.x - p.tz * 12, p.z + p.tx * 12, 0, 0);
  });
  await attendreCondition(page, () => __mwpol.unites().some(u => u.etat === 'patrouille' && MWPOLR.proche(u.x, u.z, null, 6)
    && !MWPOLR.proche(u.x, u.z, null, 6).voie.centre), "aucune patrouille sur les routes des régions", 40000);
  await e(() => { __mwpol.hasard = Math.random; });
  await capture('01-patrouille-region');

  // 3. graphe routier
  const g = await e(() => {
    const V = MWPOLR.voies();
    const a = MWPOLR.proche(-100, 3.2, Math.PI / 2, 5);
    const cible = V.find(v => v.cls === 'nationale' && v.genre === 'rue' && Math.hypot(v.pts[0][0] - 300, v.pts[0][1]) < 20);
    const ch = a && cible ? MWPOLR.itineraire(a.voie, a.s, cible, 30) : null;
    const pr = MWPOLR.prevoir(-100, 3.2, Math.PI / 2, 14, 3);
    const fu = MWPOLR.fuites(-100, 3.2, Math.PI / 2, 120);
    const horsCarrefour = fu.every(p => ![-150, 0, 150].some(k => Math.abs(p.x - k) < 9) || ![-150, 0, 150].some(k => Math.abs(p.z - k) < 9));
    return { n: V.length, ch: ch ? ch.length : 0, pr: pr && [Math.round(pr.x), Math.round(pr.z)], fu: fu.length, horsCarrefour };
  });
  verifier(g.n > 300 && g.ch >= 3, `pas d'itinéraire du centre-ville vers la RN2 (${JSON.stringify(g)})`);
  verifier(g.pr && Math.abs(g.pr[0] + 58) < 4 && Math.abs(g.pr[1] - 3) < 2, `prédiction de trajectoire fausse (${JSON.stringify(g)})`);
  verifier(g.fu >= 2 && g.horsCarrefour, `axes de fuite absents ou dans un carrefour (${JSON.stringify(g)})`);
  // une patrouille appelée « derrière » apparaît vraiment derrière le joueur, sur la chaussée, dans son sens de marche
  // (en pleine rue, au milieu d'un carrefour et au bout d'une rue)
  const derr = await e(() => {
    const out = [];
    for (const [x, z] of [[-100, 3.2], [-150, 3.2], [-230, 3.2]]) {
      for (const u of MWPOLIA.unites.slice()) if (u.etat !== 'garee') MWPOLIA.retirer(u);
      __mw.teleport(x, z, Math.PI / 2, 0);
      const p = MWPOLIA.joueur(), u = MWPOLIA.envoyer(x, z, { derriere: true });
      if (!u) { out.push({ x, absent: true }); continue; }
      const fx = Math.sin(p.ry), fz = Math.cos(p.ry), q = MWPOLR.proche(u.x, u.z, null, 3);
      out.push({ x, derriere: -((u.x - x) * fx + (u.z - z) * fz), sens: Math.sin(u.ry) * fx + Math.cos(u.ry) * fz, route: !!q });
      MWPOLIA.retirer(u);
    }
    return out;
  });
  verifier(derr.every(d => d.derriere > 25 && d.sens > 0.3 && d.route), `patrouille « derrière » mal placée (${JSON.stringify(derr)})`);

  // 4. contrôle simple : le joueur se range
  await e(() => { __mwvie.setWant(0, 0); __mwvie.clear(); const c = __mw.playerCar(); __mw.teleport(c.x - 2.5, c.z, 0, 0); });
  await page.keyboard.press('f');
  await attendreCondition(page, () => __mw.player().inCar, 'on ne monte pas dans la voiture', 8000);
  await e(() => { __mw.teleport(-100, 3.2, Math.PI / 2, 0); __mwpol.reglages.sommation = 4; __mwpol.hasard = () => .9; });
  await attendre(1500);
  const argent0 = await e(() => __mw.S.money);
  // une patrouille arrive derrière le joueur arrêté (sur une machine lente, une unité lointaine mettrait trop longtemps)
  const lance = await e(() => { for (const u of MWPOLIA.unites.slice()) if (u.etat !== 'garee') MWPOLIA.retirer(u);
    MWPOLIA.envoyer(-100, 3.2, { derriere: true }); return __mwpol.declencher({ type: 'vitesse', exces: 27, limite: 50 }, { nimporte: true }); });
  verifier(lance, "aucune voiture de police ne se lance après un excès de vitesse");
  const s1 = await e(() => ({ a: __mwpol.etat().affaire, l: __mwpol.unites().some(u => u.lumieres), hud: document.body.textContent.includes('Police') }));
  verifier(s1.a && s1.a.phase === 'sommation' && s1.a.niveau === 1 && s1.l && s1.hud, `gyrophares et sommation attendus (${JSON.stringify(s1)})`);
  await attendreCondition(page, () => { const a = __mwpol.etat().affaire; return a && a.agent; }, "le policier ne descend pas de voiture", 150000);
  await capture('02-policier-a-la-portiere');
  await attendreVisible(page, '.mw-pn [data-mw="coop"]', "pas de dialogue d'interpellation", 60000);
  const bouton = await e(() => ['coop', 'contest', 'excuse'].map(a => !!document.querySelector(`.mw-pn [data-mw="${a}"]`)));
  verifier(bouton.every(Boolean), `les trois choix (coopérer, contester, s'excuser) ne sont pas tous proposés : ${bouton.join()}`);
  const texte = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Excès de vitesse de 27 km\/h/.test(texte) && /135/.test(texte), `le dialogue ne décrit pas l'infraction et le montant : ${texte.slice(0, 160)}`);
  await cliquer(page, '.mw-pn [data-mw="coop"]', 'bouton Coopérer absent');
  await attendreVisible(page, '.mw-pn [data-mw="ok"]', "pas d'avis de contravention après avoir coopéré", 8000);
  const avis = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/PV-0001/.test(avis) && /Montant/.test(avis), `avis de contravention incomplet : ${avis.slice(0, 160)}`);
  await cliquer(page, '.mw-pn [data-mw="ok"]', "bouton de l'avis absent");
  await attendreCondition(page, () => !__mwpol.etat().affaire, "la police ne repart pas après l'amende", 60000);
  const apres = await e(() => ({ argent: __mw.S.money, pts: __mwpol.etat().points, avis: __mwpol.etat().avis, lum: __mwpol.unites().some(u => u.lumieres) }));
  verifier(Math.round(argent0 - apres.argent) === 135, `amende de 135 € attendue, argent débité : ${argent0 - apres.argent}`);
  verifier(apres.pts === 10 && apres.avis === 1 && !apres.lum, `2 points retirés, un avis, gyrophares éteints attendus (${JSON.stringify(apres)})`);

  // 5. séquence de poursuite : la police surgit, poursuit, bloque, arrête
  await e(() => {
    __mwpol.reglages.delai = 0; __mwpol.reglages.sommation = 3; __mwpol.hasard = Math.random;
    __mw.S.police.scenes = 0;   // la toute première infraction est mise en scène
    for (const u of MWPOLIA.unites.slice()) if (u.etat !== 'garee') MWPOLIA.retirer(u);
    __mw.teleport(-200, 3.2, Math.PI / 2, 0);
  });
  await attendre(800);
  await page.keyboard.down('z');
  await attendreCondition(page, () => !!__mwpol.etat().affaire, "un excès de vitesse sans patrouille en vue ne donne lieu à aucune scène", 30000);
  await attendreCondition(page, () => /★/.test((document.querySelector('[data-h="police"]') || {}).textContent || ''), 'pas d\'étoiles dans le HUD', 5000);
  const scene = await e(() => {
    const p = __mw.playerCar(), u = __mwpol.unites().find(q => q.lumieres);
    const derriere = u ? -((u.x - p.x) * Math.sin(p.ry) + (u.z - p.z) * Math.cos(p.ry)) : null;
    const distance = u ? Math.hypot(u.x - p.x, u.z - p.z) : null;
    const bandeau = document.querySelector('.mw-pol-alerte');
    return { a: __mwpol.etat().affaire, derriere, distance, bandeau: bandeau && bandeau.style.display !== 'none' && bandeau.textContent, hud: (document.querySelector('[data-h="police"]') || {}).textContent };
  });
  // deux façons légitimes : aucune patrouille ne voit l'infraction → une patrouille surgit DERRIÈRE le joueur (« scène ») ; ou une patrouille
  // arrivée entre-temps (par exemple au carrefour, pour un feu grillé) la voit et se lance (« témoin »)
  verifier(scene.a.infractions.includes('vitesse') || scene.a.infractions.includes('feu'), `infraction inattendue (${JSON.stringify(scene)})`);
  if (scene.a.origine === 'scene') verifier(scene.derriere > 20, `la patrouille devrait surgir derrière le joueur (${JSON.stringify(scene)})`);
  else verifier(scene.a.origine === 'temoin' && scene.distance < 140, `scène lancée sans témoin ni patrouille derrière (${JSON.stringify(scene)})`);
  verifier(/REPÉRÉ/.test(scene.bandeau || '') && /★/.test(scene.hud || ''), `alerte « REPÉRÉ » et étoiles attendues (${JSON.stringify(scene)})`);
  await capture('03-repere');
  // le joueur fuit : refus d'obtempérer, renforts, rôles
  await attendreCondition(page, () => { const a = __mwpol.etat().affaire; return a && a.niveau >= 2 && a.infractions.includes('fuite'); },
    "ne pas s'arrêter n'aggrave pas l'affaire (refus d'obtempérer)", 40000);
  await attendre(1500);
  await capture('04-poursuite');
  // niveau 4 : trois voitures coordonnées et un barrage. Les renforts arrivent normalement un par un (toutes les 9 s) ; pour que le test
  // ne dépende pas de la vitesse de la machine, les deux renforts sont appelés tout de suite (MWPOL.renfort)
  await e(() => { __mwpol.niveau(4); for (let k = 0; k < 4 && __mwpol.etat().affaire && __mwpol.etat().affaire.unites < 3; k++) __mwpol.renfort(); });
  const vus = { roles: new Set(), max: 0, barrage: 0, retro: false, sirene: 0 };
  // rétroviseur, vérifié dès le début de la poursuite (le joueur roule) : une voiture de police allumée est placée à 25 m derrière lui
  // et la vue arrière doit s'afficher ; sans cela, voir passer une voiture juste derrière dépendrait du hasard de la poursuite
  await e(() => {
    const p = __mw.playerCar(), u = MWPOLIA.unites.find(q => q.etat === 'poursuite' && q.lumieres);
    if (!u) return;
    u.x = p.x - Math.sin(p.ry) * 25; u.z = p.z - Math.cos(p.ry) * 25; u.ry = p.ry; u.v = Math.abs(p.speed);
    MWPOLV.physique(u); MWPOLIA.majRect(u);
  });
  try {
    await attendreCondition(page, () => { const r = document.querySelector('.mw-pol-retro'); return !!r && r.style.display !== 'none'; },
      'rétroviseur', 10000);
    vus.retro = true;
  } catch (err) { /* vérifié plus bas */ }
  // au moins 14 relevés ; on prolonge (jusqu'à 40) tant que tout n'a pas été vu : sur une machine lente, le temps de jeu avance moins vite
  for (let i = 0; i < 40; i++) {
    if (i >= 14 && vus.max >= 3 && vus.barrage >= 1 && vus.retro && vus.sirene > 0.3 && vus.roles.size >= 2) break;
    await attendre(1200);
    const s = await e(() => {
      const a = __mwpol.etat().affaire, r = document.querySelector('.mw-pol-retro');
      return { a, retro: !!r && r.style.display !== 'none', sirene: __mwpolv.volume() };
    });
    if (!s.a) break;
    // un renfort peut ne pas trouver de place (ou une voiture coincée être remplacée) : on en rappelle tant qu'il n'y en a pas trois
    if (s.a.unites < 3) await e(() => __mwpol.renfort());
    s.a.roles.forEach(r => r && vus.roles.add(r));
    vus.max = Math.max(vus.max, s.a.unites);
    vus.barrage = Math.max(vus.barrage, s.a.barrages);
    vus.retro = vus.retro || s.retro;
    vus.sirene = Math.max(vus.sirene, s.sirene);
    if (i % 3 === 1) await capture(`05-poursuite-${i}`);
    if (i === 6) await page.keyboard.up('z');
    if (i === 8) await page.keyboard.down('z');
  }
  await page.keyboard.up('z');
  verifier(vus.max >= 3 && vus.roles.has('suiveur') && (vus.roles.has('intercepteur') || vus.roles.has('flanc')),
    `plusieurs voitures coordonnées attendues (${JSON.stringify({ ...vus, roles: [...vus.roles] })})`);
  verifier(vus.barrage >= 1, `pas de barrage au niveau 4 (${JSON.stringify({ ...vus, roles: [...vus.roles] })})`);
  verifier(vus.sirene > 0.3, `sirène inaudible (${vus.sirene})`);
  verifier(vus.retro, 'le rétroviseur ne montre jamais la police qui suit le joueur');
  // le joueur s'arrête : interpellation avec plusieurs voitures
  // freinage par petites pressions : la touche maintenue ferait repartir la voiture en marche arrière une fois arrêtée
  let arretee = false;
  for (let i = 0; i < 120 && !arretee; i++) {
    const v = await e(() => __mw.playerCar().speed);
    if (Math.abs(v) < .8) arretee = true;
    else {
      const touche = v > 0 ? 's' : 'z';
      await page.keyboard.down(touche);
      await attendre(150);
      await page.keyboard.up(touche);
    }
  }
  verifier(arretee, 'la voiture ne freine pas');
  await attendreCondition(page, () => { const a = __mwpol.etat().affaire; return a && a.agent; }, "le policier ne descend pas après la poursuite", 150000);
  // les autres voitures viennent entourer le joueur pendant que le policier marche (jusqu'au dialogue, qui met le jeu en pause)
  let autour = 0;
  for (let i = 0; i < 60; i++) {
    autour = await e(() => { const p = __mw.playerCar(); return __mwpol.unites().filter(u => u.lumieres && Math.hypot(u.x - p.x, u.z - p.z) < 100).length; });
    if (autour >= 2 || await e(() => !!document.querySelector('.mw-pn [data-mw="coop"]'))) break;
    await attendre(250);
  }
  await capture('06-interpellation');
  await attendreVisible(page, '.mw-pn [data-mw="coop"]', "pas de dialogue après la poursuite", 60000);
  await capture('07-dialogue');
  verifier(autour >= 2, `plusieurs voitures de police attendues autour du joueur arrêté (${autour})`);
  const argent1 = await e(() => __mw.S.money);
  const pArret = await e(() => [__mw.playerCar().x, __mw.playerCar().z]);
  await cliquer(page, '.mw-pn [data-mw="coop"]', 'bouton Coopérer absent');
  await attendreVisible(page, '.mw-pn [data-mw="ok"]', "pas d'avis après la poursuite", 8000);
  const avis2 = await e(() => document.querySelector('.mw-pn').textContent);
  await cliquer(page, '.mw-pn [data-mw="ok"]', "bouton de l'avis absent");
  const fin = await e(() => ({ argent: __mw.S.money, pts: __mwpol.etat().points, p: [__mw.playerCar().x, __mw.playerCar().z] }));
  verifier(argent1 - fin.argent >= 1500, `le refus d'obtempérer devrait coûter au moins 1 500 € (débité : ${argent1 - fin.argent})`);
  verifier(fin.pts <= 4, `les points du permis devraient tomber à 4 ou moins (reste ${fin.pts})`);
  // niveau 3 et plus : frais de procédure sur l'avis, mais la voiture reste au joueur, là où il s'est arrêté (plus de fourrière)
  verifier(/Frais de procédure/.test(avis2) && !/fourrière/i.test(avis2),
    `niveau 3 : frais de procédure attendus sur l'avis, sans fourrière (${avis2.replace(/\s+/g, ' ').slice(40, 400)})`);
  const deplace = Math.hypot(fin.p[0] - pArret[0], fin.p[1] - pArret[1]);
  verifier(deplace < 3, `niveau 3 : la voiture doit rester là où le joueur s'est arrêté (déplacée de ${deplace.toFixed(1)} m)`);
  await attendreCondition(page, () => !__mwpol.etat().affaire, "la police ne repart pas après la poursuite", 60000);

  // 6. perte de vue : zone de recherche, puis fuite réussie
  const dettes0 = await e(() => __mwpol.etat().dettes);
  await e(() => {
    for (const u of MWPOLIA.unites.slice()) if (u.etat !== 'garee') MWPOLIA.retirer(u);
    __mw.teleport(-100, 3.2, Math.PI / 2, 0);
    MWPOLIA.envoyer(-100, 3.2, { derriere: true });
    __mwpol.declencher({ type: 'feu' }, { nimporte: true });
  });
  await attendre(800);
  await e(() => __mw.teleport(146.8, 250, 0, 0));   // loin de la zone et des renforts qui y arrivent
  await attendreCondition(page, () => { const a = __mwpol.etat().affaire; return a && !a.vu && a.zone; }, "la police ne perd pas le joueur de vue", 20000);
  const carte = await e(() => {
    const z = __mwpol.etat().affaire.zone, c = document.createElement('canvas'); c.width = c.height = 200; const x = c.getContext('2d');
    __mw.mapExtra(x, v => 100 + (v - z.x) * 0.3, v => 100 + (v - z.z) * 0.3, true, 8);
    return x.getImageData(0, 0, 200, 200).data.some((v, i) => i % 4 === 3 && v > 0);
  });
  verifier(carte, 'la zone de recherche et les voitures de police ne sont pas dessinées sur la mini-carte');
  try {
    await attendreCondition(page, () => !__mwpol.etat().affaire, "on ne s'échappe jamais quand la police a perdu le joueur", 90000);
  } catch (err) {
    await capture('erreur-fuite');
    const diag = await e(() => ({ pause: __mw.paused, panneau: (document.querySelector('.mw-pn') || {}).textContent, a: __mwpol.etat().affaire,
      p: [__mw.playerCar().x, __mw.playerCar().z] }));
    throw new Error(`${err.message} (${JSON.stringify(diag).slice(0, 400)})`);
  }
  const dettes1 = await e(() => __mwpol.etat().dettes);
  verifier(dettes1 === dettes0 + 1, `un avis par courrier attendu après la fuite (${dettes0} → ${dettes1})`);

  // 6 bis. le joueur percute une voiture de police arrêtée : elle est poussée (chocs selon les masses, js/40p) et le choc est verbalisé
  const cible = await e(() => {
    __mw.teleport(146.8, 230, 0, 0);
    const u = MWPOLIA.nouvelle(146.8, 246, Math.PI / 2, 'radar');
    return { id: u.id, x: u.x, z: u.z };
  });
  await page.keyboard.down('z');
  await attendreCondition(page, (id) => { const u = MWPOLIA.unites.find(q => q.id === id); return !u || u.heurt || !!__mwpol.etat().affaire; },
    "la voiture du joueur ne percute pas la voiture de police (elle la traverse ?)", 20000, cible.id);
  await page.keyboard.up('z');
  await attendre(1200);
  const choc = await e((c) => {
    const u = MWPOLIA.unites.find(q => q.id === c.id), a = __mwpol.etat().affaire;
    return { pousse: u ? Math.hypot(u.x - c.x, u.z - c.z) : null, infractions: a ? a.infractions : [], pj: __mw.playerCar().z };
  }, cible);
  verifier(choc.pj < 246 && choc.pousse > 0.2, `la voiture de police n'est pas poussée par le choc (${JSON.stringify(choc)})`);
  verifier(choc.infractions.includes('police'), `percuter une voiture de police n'est pas verbalisé (${JSON.stringify(choc)})`);
  await e(() => __mwpol.reset());

  // 6 ter. contrôle de conformité : vitres trop teintées
  await e(() => {
    __mwpol.reset(); __mwpol.reglages.delai = 0;
    const k = __mwt.keyOf(), c = __mwt.cfg(k);
    __mwt.setCfg(k, Object.assign({}, c, { p: Object.assign({}, c.p, { tint: 'tn3' }) }));
  });
  const conf = await e(() => MWTUNE.conformite());
  verifier(conf.inf.some(x => /Vitres/.test(x.txt)), `les vitres noires ne sont pas une infraction de conformité (${JSON.stringify(conf)})`);
  // plus aucun contrôle tiré au hasard par js/58 : on roule, les minutes passent, aucun panneau de contrôle, aucune affaire
  await e(() => __mw.teleport(-200, 3.2, Math.PI / 2, 0));
  await attendre(800);
  await page.keyboard.down('z');
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) > 4, "la voiture n'avance pas", 15000);
  const hasard = await e(() => {
    for (const u of MWPOLIA.unites.slice()) if (u.etat !== 'garee') MWPOLIA.retirer(u);
    // panneau visible seulement (un panneau fermé reste dans la page, caché)
    const panneau = () => {
      const pn = document.querySelector('.mw-pn');
      return !!pn && pn.offsetParent !== null && /Contrôle de police/.test(pn.textContent);
    };
    let vu = false;
    for (let i = 0; i < 150; i++) { __mw.emit('minute'); vu = vu || panneau(); }
    return { panneau: vu, affaire: !!__mwpol.etat().affaire };
  });
  await page.keyboard.up('z');
  verifier(!hasard.panneau && !hasard.affaire, `un contrôle de conformité a lieu sans patrouille (${JSON.stringify(hasard)})`);
  // une patrouille arrêtée au bord de la route, à 14 m devant le joueur : elle voit la voiture et la contrôle
  const avantCtl = await e(() => {
    __mw.teleport(-100, 3.2, Math.PI / 2, 0);   // la téléportation arrête aussi la voiture
    for (const u of MWPOLIA.unites.slice()) if (u.etat !== 'garee') MWPOLIA.retirer(u);
    __mwpol.hasard = () => 0.1;
    const u = MWPOLIA.nouvelle(-86, 6.6, -Math.PI / 2, 'radar');
    return { id: u.id, argent: __mw.S.money, p: [__mw.playerCar().x, __mw.playerCar().z] };
  });
  await attendreCondition(page, () => { const a = __mwpol.etat().affaire; return a && a.infractions.includes('modifie'); },
    "une patrouille qui croise une voiture aux vitres noires ne la contrôle pas", 20000);
  await attendre(600);
  const ctl = await e(() => ({ a: __mwpol.etat().affaire, bandeau: (document.querySelector('.mw-pol-alerte') || {}).textContent || '',
    hud: (document.querySelector('[data-h="police"]') || {}).textContent || '' }));
  verifier(/Vitres/.test(ctl.a.motif || '') && /CONTRÔLE/.test(ctl.bandeau) && /Vitres/.test(ctl.hud),
    `le motif du contrôle (vitres) n'est pas affiché (${JSON.stringify(ctl)})`);
  await capture('08-controle-vitres');
  await attendreCondition(page, () => { const a = __mwpol.etat().affaire; return a && a.agent; },
    "le policier ne vient pas à la portière (contrôle)", 90000);
  await attendre(1500);
  await capture('09-policier-vitres');
  await attendreVisible(page, '.mw-pn [data-mw="coop"]', 'pas de dialogue de contrôle', 60000);
  const dlg = await e(() => document.querySelector('.mw-pn').textContent);
  verifier(/Vitres avant trop teintées/.test(dlg), `le dialogue ne nomme pas les vitres : ${dlg.slice(0, 200)}`);
  await capture('10-dialogue-vitres');
  await cliquer(page, '.mw-pn [data-mw="coop"]', 'bouton Coopérer absent');
  await attendreVisible(page, '.mw-pn [data-mw="ok"]', "pas d'avis après le contrôle", 8000);
  const avisCtl = await e(() => document.querySelector('.mw-pn').textContent);
  await capture('11-avis-vitres');
  await cliquer(page, '.mw-pn [data-mw="ok"]', "bouton de l'avis absent");
  const apresCtl = await e(() => ({ argent: __mw.S.money, p: [__mw.playerCar().x, __mw.playerCar().z], eng: __mw.drv.eng,
    ban: !!__mw.S.tune.ban[__mwt.keyOf()] }));
  verifier(/Vitres avant trop teintées/.test(avisCtl) && /À faire/.test(avisCtl) && apresCtl.argent < avantCtl.argent,
    `avis de contrôle incomplet ou sans amende : ${avisCtl.slice(0, 200)}`);
  verifier(apresCtl.eng > 0 && !apresCtl.ban && Math.hypot(apresCtl.p[0] - avantCtl.p[0], apresCtl.p[1] - avantCtl.p[1]) < 3,
    `la voiture a été immobilisée ou déplacée après le contrôle (${JSON.stringify(apresCtl)})`);
  await attendreCondition(page, () => !__mwpol.etat().affaire, 'la police ne repart pas après le contrôle', 60000);
  // pas de nouveau contrôle tout de suite, même avec une autre patrouille juste à côté
  const recontrole = await e(() => { MWPOLIA.nouvelle(-90, 6.6, -Math.PI / 2, 'radar'); return __mwpol.controleConformite(20); });
  verifier(!recontrole, 'la voiture est recontrôlée tout de suite');
  await e(() => {
    __mwpol.hasard = Math.random; __mwpol.reset();
    const k = __mwt.keyOf(), c = __mwt.cfg(k);
    const sans = Object.assign({}, c.p); delete sans.tint;
    __mwt.setCfg(k, Object.assign({}, c, { p: sans }));
  });

  // 7. appels de dessin avec plusieurs voitures de police
  const n = await e(() => new Promise(res => { __mw.teleport(-26, 9, -1.57, 0); setTimeout(() => res(__mw.renderer().info.render.calls), 900); }));
  verifier(n < 300, `trop d'appels de dessin avec la police : ${n}`);
  return `patrouilles en ville et sur l'autoroute, ${pres.radars} radars, commissariat ; scène surgie derrière, jusqu'à ${vus.max} voitures `
    + `(${[...vus.roles].join(', ')}), ${vus.barrage} barrage(s), arrestation (frais, sans fourrière) ; ` +
    `contrôle des vitres teintées ; fuite réussie ; permis ${fin.pts}/12 ; ${n} appels de dessin`;
};
module.exports.titre = 'mécanicien (police) : présence, graphe routier, contrôle, poursuite à plusieurs, barrage, arrestation, perte de vue';
module.exports.appareil = 'bureau';
