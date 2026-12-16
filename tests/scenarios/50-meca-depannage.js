'use strict';
const os = require('os');
const path = require('path');
const { attendre, attendreVisible, cliquer, verifier, attendreCondition } = require('../outils.js');

// Mode Mécanicien (dépannage, js/63 et js/63b) : la voiture du joueur s'ouvre et se soigne en pleine rue (capot, jauge d'huile, appoint,
// coffre, travail avec les vrais gestes et le cric), elle s'use et tombe en panne ; des automobilistes en panne attendent sur le bas-côté
// (batterie à plat réparée aux câbles dans le bon ordre, pneu crevé changé, panne sèche), le remorquage jusqu'au garage crée un client,
// la dépanneuse, le refus, la récompense et le respect du niveau. Les captures vont dans BEA_CAPTURES (sinon le dossier temporaire).
module.exports = async function mecaDepannage(page, env) {
  const dossier = process.env.BEA_CAPTURES || os.tmpdir();
  const capture = nom => page.screenshot({ path: path.join(dossier, `depannage-${nom}.png`) }).catch(() => {});
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && __mw.S && window.__mwj && window.__mwcar && window.__mwdep, null, { timeout: 15000 });
  await attendre(400);
  const e = (f, a) => page.evaluate(f, a);
  const pres = async (x, z, ry) => { await e(([x, z, ry]) => __mw.teleport(x, z, ry), [x, z, ry || 0]); await attendre(350); };

  // mise en place : employé au Garage du Coin, une voiture déjà rendue (les pannes n'arrivent qu'ensuite), pas de hasard
  await e(() => {
    MWC.hire('meca');
    __mw.S.min = 600; __mw.S.flags.coinVu = true; __mw.S.money = 5000;
    __mwj.clear(); __mw.S.jobs.next = 1e12; __mw.S.inv.length = 0; __mw.S.jobs.stats.rendues = 1;
    __mwdep.hasard = false;
    if (typeof MWTUNE !== 'undefined') MWTUNE.hasard = false;
  });

  // 1. ma voiture garée en pleine rue : E au capot ouvre le menu, le capot s'ouvre, la jauge d'huile se lit, l'appoint remonte le niveau
  const rue = { x: 3.2, z: -100, ry: 0 };
  await e(r => { __mw.S.car.x = r.x; __mw.S.car.z = r.z; __mw.S.car.ry = r.ry; __mw.S.player.inCar = false; }, rue);
  await e(() => { __mwcar.set({ huile: 22, refroid: 60 }); __mwcar.give('conso', 'huile', 2); __mwcar.give('conso', 'refroid', 1); });
  const L = await e(() => __mw.playerCar().L || 4);
  await pres(rue.x, rue.z + L / 2 + 1.6, Math.PI);
  await page.keyboard.press('e');
  await attendreVisible(page, '.mw-pn', "E devant le capot de ma voiture n'ouvre pas le menu");
  verifier(/Ma voiture/.test(await e(() => document.querySelector('.mw-pn').textContent)), 'le menu « Ma voiture » est absent');
  await cliquer(page, '[data-mw="capot"]', 'bouton « Ouvrir le capot » absent');
  verifier(await e(() => __mwcar.capotOuvert()), 'le capot ne s\'ouvre pas');
  await attendre(900);
  const angle = await e(() => { const h = __mw.playerCar().mesh.getObjectByName('hood'); return h ? h.rotation.x : 0; });
  verifier(angle < -0.5, `le capot n'est pas ouvert à l'image (angle ${angle})`);
  await cliquer(page, '[data-mw="niveaux"]', 'bouton « Contrôler les niveaux » absent');
  for (let i = 0; i < 3; i++) await cliquer(page, '[data-mw="jauge"]', 'étape de la jauge absente');
  verifier(await e(() => !!document.querySelector('.mwc-jauge')), 'la jauge d\'huile ne s\'affiche pas');
  await capture('jauge');
  const h0 = await e(() => __mwcar.state().huile);
  await cliquer(page, '[data-mw="app:huile"]', 'bouton « Verser 1 L d\'huile » absent');
  const h1 = await e(() => __mwcar.state().huile);
  verifier(h1 > h0 + 20, `l'appoint d'huile ne remonte pas le niveau (${h0} → ${h1})`);
  verifier((await e(() => __mwcar.conso('huile'))) === 1, 'l\'appoint ne consomme pas l\'huile du coffre');
  await cliquer(page, '[data-mw="app:refroid"]', 'appoint de refroidissement absent');
  verifier((await e(() => __mwcar.state().refroid)) > 80, 'liquide de refroidissement non rempli');
  const sans = await e(() => __mwcar.appoint('lave'));
  verifier(!sans.ok && /coffre/.test(sans.msg), 'un appoint sans bouteille dans le coffre doit être refusé');
  await e(() => __mw.closePanel());

  // 2. coffre : l'achat au magasin range l'équipement, le coffre se ferme et s'ouvre
  const ach = await e(() => { const a = __mwcar.buy('outil', 'cables'); const b = __mwcar.buy('outil', 'cric'); return [a, b, __mwcar.buy('outil', 'cables')]; });
  verifier(ach[0] && ach[1] && !ach[2], 'achat des câbles et du cric (un seul exemplaire de chaque outil)');
  for (const o of ['roue', 'sangle', 'triangle', 'compresseur']) await e(id => __mwcar.give('outil', id), o);
  await e(() => { __mwcar.give('outil', 'bidon'); __mwcar.give('conso', 'carb', 1); });
  await pres(rue.x, rue.z - L / 2 - 1.6, 0);
  await page.keyboard.press('e');
  await attendreVisible(page, '.mw-pn', "E devant le coffre n'ouvre pas le coffre");
  verifier(/Câbles de démarrage/.test(await e(() => document.querySelector('.mw-pn').textContent)), 'le coffre ne liste pas les câbles');
  await capture('coffre');
  await e(() => __mw.closePanel());

  // 3. travail dans la rue avec les vrais gestes : le cric du coffre remplace le pont
  await e(() => { __mwcar.take('outil', 'cric'); });
  verifier((await e(() => __mwcar.travail('vidange'))) === null, 'la vidange doit exiger le cric et les chandelles');
  await e(() => __mwcar.give('outil', 'cric'));
  await pres(rue.x + 3, rue.z, -Math.PI / 2);
  const ordre = await e(() => { const c = __mwcar.travail('vidange'); return c ? { id: c.id, zone: c.zone, ext: c.noir.ext, lev: __mwj.L.togPont(c) } : null; });
  verifier(ordre && ordre.zone === 'route' && ordre.ext === 'moi', 'la vidange dans la rue ne crée pas d\'ordre de travail « route »');
  verifier(ordre.lev, 'le cric du coffre ne permet pas de lever la voiture');
  verifier(await e(() => !__mw.playerCar().mesh.visible), 'ma voiture devrait être remplacée par la voiture de l\'ordre');
  await attendre(500);
  await capture('vidange-dessous');
  await e(() => __mwcar.arreterTravail());
  verifier(await e(() => __mw.playerCar().mesh.visible && !__mwcar.travailEnCours()), 'l\'arrêt du travail ne rend pas la voiture');

  // 4. usure et panne de ma voiture : négligée, elle tombe en panne, mais ne s'arrête JAMAIS (demande du joueur) : mode dégradé
  //    (moins de puissance, vitesse plafonnée, voyant, ratés), réparation sur place (appoint, câbles d'un passant) ; plus de dépanneuse
  await e(() => { __mwcar.set({ huile: 90, pneus: 100, batt: 100, refroid: 100 }); __mwcar.addKm(1000); });
  verifier((await e(() => __mwcar.state().km)) >= 1000, 'le kilométrage ne progresse pas');
  await e(() => __mwcar.set({ huile: 3 }));
  verifier((await e(() => __mwcar.panne() && __mwcar.panne().id)) === 'huile', 'plus d\'huile : la voiture devrait tomber en panne');
  await attendre(300);
  const degrade = await e(() => {
    const d = __mwcar.degrade();
    const spec = __mw.carSpec();
    return { d, eng: __mw.drv.eng, vLimite: spec.gmp.vLimite * 3.6, pMax: spec.gmp.pMax, voyant: document.body.textContent.includes('Voyant d\'huile') };
  });
  verifier(degrade.d && degrade.d.eng < 1 && degrade.eng > 0 && degrade.vLimite <= 51 && degrade.pMax > 0,
    `une voiture en panne doit rouler en mode dégradé, pas s'arrêter (${JSON.stringify(degrade)})`);
  verifier(degrade.voyant, 'le voyant de la panne n\'est pas affiché');
  // la voiture roule vraiment : au volant, pied au plancher, elle avance (plafonnée à 50 km/h)
  const voitureH = await e(() => ({ x: __mw.S.car.x, z: __mw.S.car.z, ry: __mw.S.car.ry }));
  await pres(voitureH.x + Math.cos(voitureH.ry) * 2.4, voitureH.z - Math.sin(voitureH.ry) * 2.4, voitureH.ry);
  await page.keyboard.press('f');
  await attendreCondition(page, () => __mw.player().inCar, 'on ne monte pas dans sa voiture en panne', 8000);
  await e(() => { __mw.teleport(-26, -20, Math.PI, 0); });
  await page.keyboard.down('z');
  // attente sur la vitesse et non sur une durée fixe : sur une machine lente, le temps du jeu avance moins vite que l'horloge
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) * 3.6 > 9, 'en panne d\'huile, la voiture n\'avance pas', 10000)
    .catch(() => {});
  const roule = await e(() => ({ v: Math.abs(__mw.playerCar().speed) * 3.6, son: window.__mwson ? __mwson.etat().panne : 'huile' }));
  await page.keyboard.up('z');
  await page.keyboard.down('s');
  await attendreCondition(page, () => Math.abs(__mw.playerCar().speed) < 0.5, 'la voiture ne s\'arrête pas au freinage', 20000);
  await page.keyboard.up('s');
  verifier(roule.v > 8 && roule.v < 52, `en panne d'huile, la voiture doit avancer en mode dégradé (${roule.v.toFixed(0)} km/h)`);
  verifier(roule.son === 'huile', `le son du moteur ne trahit pas la panne (${roule.son})`);
  await page.keyboard.press('f');
  await attendreCondition(page, () => !__mw.player().inCar, 'on ne descend pas de sa voiture', 8000);
  await e(() => { __mwcar.capot(true); __mwcar.give('conso', 'huile', 1); return __mwcar.appoint('huile'); });
  verifier(!(await e(() => __mwcar.panne())), 'l\'appoint d\'huile ne remet pas la voiture en route');
  await attendre(200);
  verifier(!(await e(() => __mwcar.degrade())), 'la voiture réparée reste en mode dégradé');
  // batterie à plat : un passant la relance aux câbles, sur place (sans câbles dans le coffre : quelques euros) ; ni voiture ni joueur déplacés
  await e(() => { __mwcar.capot(false); if (__mwcar.tool('cables') > 0) __mwcar.take('outil', 'cables', __mwcar.tool('cables')); __mwcar.declarerPanne('batterie'); });
  await attendre(200);
  const avantC = await e(() => ({ argent: __mw.S.money, car: { x: __mw.S.car.x, z: __mw.S.car.z }, p: { x: __mw.player().x, z: __mw.player().z } }));
  const menuPanne = await e(() => { __mwcar.menu(); const t = document.querySelector('#mwPb').innerHTML; __mw.closePanel(); return t; });
  verifier(/data-mw="cables"/.test(menuPanne) && !/dépanneuse/i.test(menuPanne), 'le menu de la voiture doit proposer les câbles, plus la dépanneuse');
  const cables = await e(() => __mwcar.coupDeCables());
  const apresC = await e(() => ({
    argent: __mw.S.money, car: { x: __mw.S.car.x, z: __mw.S.car.z }, p: { x: __mw.player().x, z: __mw.player().z }, panne: __mwcar.panne(),
  }));
  verifier(cables.ok && !apresC.panne && avantC.argent - apresC.argent === 20,
    `le coup de câbles d'un passant ne remet pas la voiture en route (${JSON.stringify(cables)})`);
  const bougeC = Math.hypot(apresC.car.x - avantC.car.x, apresC.car.z - avantC.car.z);
  const bougeP = Math.hypot(apresC.p.x - avantC.p.x, apresC.p.z - avantC.p.z);
  verifier(bougeC < 0.01 && bougeP < 0.01, 'le dépannage aux câbles ne doit déplacer ni la voiture ni le joueur');
  // ancienne sauvegarde : un remorquage en cours est annulé, la voiture reste à sa place
  const migre = await e(() => {
    __mw.S.ma.remorquage = { arrivee: 99999, garage: 'Garage du Coin', x: 0, z: 0, ry: 0 };
    const x = __mw.S.car.x;
    const st = __mwcar.state();
    return { reste: st.remorquage !== undefined, bouge: __mw.S.car.x !== x };
  });
  verifier(!migre.reste && !migre.bouge, `une sauvegarde avec remorquage en cours n'est pas remise d'aplomb (${JSON.stringify(migre)})`);

  // 5. automobiliste en panne : apparition, voiture arrêtée, conducteur, dialogue
  await e(() => { __mw.S.car.x = 3.2; __mw.S.car.z = -100; __mw.S.car.ry = 0; });
  await pres(-3, -100, 0);
  const pan = await e(() => { const a = __mwdep.creer({ id: 'batterie_plate', x: 3.2, z: -88, ry: Math.PI }); return a && { id: a.id, nom: a.nom }; });
  verifier(pan && pan.id === 'batterie_plate', 'impossible de faire apparaître une panne');
  await pres(7.8, -88, -Math.PI / 2);
  await attendre(700);
  await capture('automobiliste');
  await page.keyboard.press('e');
  await attendreVisible(page, '.mw-pn', 'E près de l\'automobiliste n\'ouvre pas le dialogue');
  verifier(/ne démarre plus/.test(await e(() => document.querySelector('.mw-pn').textContent)), 'le client ne dit pas sa panne');
  await cliquer(page, '[data-mw="accepter"]', 'bouton « Je m\'en occupe » absent');
  await cliquer(page, '[data-mw="x:ecoute"]', 'examen « démarrer / écouter » absent');
  verifier(/clic/.test(await e(() => document.querySelector('.mw-pn').textContent)), 'l\'indice du diagnostic ne s\'affiche pas');
  verifier(await e(() => !document.querySelector('[data-mw="reparer"]').disabled), 'le diagnostic de la clé devrait débloquer la réparation');
  await cliquer(page, '[data-mw="x:capot"]', 'examen « sous le capot » absent');
  await attendre(900);
  verifier(await e(() => __mwdep.actif().capotOuvert === 1), 'le capot de la voiture en panne ne s\'ouvre pas');
  await capture('capot-panne');

  // 5b. câbles : mauvais ordre puis bon ordre ; la voiture du joueur doit être près de l'autre
  await e(() => { __mwcar.take('outil', 'cables'); });
  await cliquer(page, '[data-mw="reparer"]', 'bouton de réparation absent');
  verifier(/manque/.test(await e(() => document.querySelector('.mw-pn').textContent)), 'sans câbles, la procédure doit signaler le matériel manquant');
  await e(() => __mwcar.give('outil', 'cables'));
  await e(() => { __mw.S.car.x = 3.2; __mw.S.car.z = -96; __mw.S.car.ry = Math.PI; });
  const argent0 = await e(() => __mw.S.money);
  const rep0 = await e(() => __mw.S.rep);
  const faux = await e(() => __mwdep.etape('noir2'));
  verifier(!faux.ok && /ordre/.test(faux.msg), 'un geste dans le mauvais ordre doit être refusé');
  for (const id of ['capots', 'rouge1', 'rouge2', 'noir1', 'noir2', 'charge', 'demarre']) {
    const r = await e(i => __mwdep.etape(i), id);
    verifier(r.ok, `étape « ${id} » refusée : ${r.msg}`);
    if (id === 'rouge2') await capture('cables');
  }
  const fin = await e(() => __mwdep.etape('debrancher'));
  verifier(fin.ok && fin.fini, 'la dernière étape ne termine pas la procédure');
  verifier((await e(() => __mw.S.money)) > argent0, 'aucune récompense en argent après le dépannage');
  verifier((await e(() => __mw.S.rep)) > rep0, 'aucune réputation gagnée');
  verifier(!(await e(() => __mwdep.actif())), 'l\'automobiliste devrait repartir');
  verifier((await e(() => __mwdep.state().stats.aidees)) === 1, 'le compteur de dépannages ne progresse pas');

  // 6. pneu crevé : roue de secours et cric, dans l'ordre
  await e(() => { __mw.S.car.x = 3.2; __mw.S.car.z = -104; __mw.S.car.ry = 0; __mwdep.creer({ id: 'pneu', x: 3.2, z: -88, ry: Math.PI }); });
  await pres(7.8, -88, -Math.PI / 2);
  const roueOK = await e(() => {
    __mwdep.actif().etat = 'aide';
    __mwdep.proc('roue', { cible: 'dep' });
    const ordreOK = ['desserrer', 'lever', 'deposer', 'poser', 'baisser', 'serrer'];
    const rs = ordreOK.map(id => __mwdep.etape(id));
    return rs.every(r => r.ok) && rs[rs.length - 1].fini;
  });
  verifier(roueOK, 'le changement de roue dans le bon ordre ne se termine pas');
  verifier(!(await e(() => __mwdep.actif())), 'après la roue changée, l\'automobiliste doit repartir');

  // 7. panne d'essence : le bidon plein est consommé
  await e(() => { __mwdep.creer({ id: 'seche', x: 3.2, z: -88, ry: Math.PI }); __mwdep.actif().etat = 'aide'; __mwdep.proc('bidon', { cible: 'dep' }); });
  const carb0 = await e(() => __mwcar.conso('carb'));
  const bid = await e(() => ['trappe', 'verser', 'fermer', 'amorcer'].map(id => __mwdep.etape(id)).every(r => r.ok));
  verifier(bid, 'la panne sèche n\'est pas réparée avec le bidon');
  verifier((await e(() => __mwcar.conso('carb'))) === carb0 - 1, 'le carburant du bidon n\'est pas consommé');

  // 8. voiture à réparer avec les vrais gestes (batterie morte) : ordre de la zone « route », payé à la fin
  await e(() => { __mwdep.creer({ id: 'batterie_hs', x: 3.2, z: -88, ry: Math.PI }); __mwdep.actif().etat = 'aide'; });
  const c = await e(() => { const o = __mwdep.reparer(); return o && { id: o.id, zone: o.zone, prix: o.noir.prix, ext: o.noir.ext }; });
  verifier(c && c.zone === 'route' && c.ext === 'dep' && c.prix > 0, 'la panne « batterie morte » ne devient pas un ordre de travail sur la route');
  await capture('travail-sur-place');
  // gestes réels de js/46 : on pose la batterie neuve (prise dans l'inventaire), puis on rend la voiture
  await e(() => { __mwj.L.invAdd({ k: 'neuve', id: 'batterie', src: 'coffre' }); __mwj.state().outils.cles = 1; });
  const pres2 = () => e(() => {
    const o = __mwj.jobs().find(j => j.zone === 'route'), p = __mw.zone('route').ponts[o.pont];
    const x = p.x + Math.cos(p.ry) * 1.6, z = p.z - Math.sin(p.ry) * 1.6;
    __mw.teleport(x, z, Math.atan2(p.x - x, p.z - z), .1);
    MWG.ensure(o);
  });
  const argent1 = await e(() => __mw.S.money);
  await pres2();
  for (let n = 0; n < 80; n++) {
    const h = await e(() => { MWG.skip(); return MWG.nextHint(); });
    if (!h || h.key === 'door') break;
    const r = await e(([h]) => MWG.run(h.id, h.key), [h]);
    verifier(!r, `geste refusé sur la route « ${h.lab} » : ${r}`);
    await pres2();
  }
  const rendu = await e(() => { const o = __mwj.jobs().find(j => j.zone === 'route'); return o && !!o.done.batterie; });
  verifier(rendu, 'la batterie n\'a pas été posée avec les gestes sur la route');
  await e(() => { __mwj.done(__mwj.jobs().find(j => j.zone === 'route')); });
  verifier((await e(() => __mw.S.money)) > argent1, 'rendre la voiture de l\'automobiliste ne rapporte rien');
  verifier(!(await e(() => __mwdep.actif())) && !(await e(() => __mwj.jobs().some(j => j.zone === 'route'))), 'après la remise, la voiture doit être repartie');

  // 9. remorquage jusqu'au garage : le conducteur devient un client du garage
  await e(() => { __mwj.clear(); __mw.S.car.x = 3.2; __mw.S.car.z = -96; __mwdep.creer({ id: 'courroie', x: 3.2, z: -88, ry: Math.PI }); __mwdep.actif().etat = 'aide'; });
  const sansSangle = await e(() => { __mwcar.take('outil', 'sangle'); return __mwdep.remorquer(); });
  verifier(sansSangle === false, 'le remorquage sans sangle doit être refusé');
  await e(() => { __mwcar.give('outil', 'sangle'); __mw.S.xp.moteur = 4000; __mw.S.xp.entretien = 4000; });
  const tow = await e(() => ({ ok: __mwdep.remorquer(), jobs: __mwj.jobs().filter(j => j.zone !== 'route').length, remorques: __mwdep.state().stats.remorques }));
  verifier(tow.ok && tow.jobs === 1 && tow.remorques === 1, `le remorquage ne crée pas de client au garage (${JSON.stringify(tow)})`);
  verifier(!(await e(() => __mwdep.actif())), 'après le remorquage, la voiture ne doit plus être sur la route');

  // 10. dépanneuse et refus
  await e(() => { __mwdep.creer({ id: 'pneu', x: 3.2, z: -88, ry: Math.PI }); });
  const gDep = await e(() => { const m = __mw.S.money; __mwdep.depanneuse(); return __mw.S.money - m; });
  verifier(gDep > 0, 'la dépanneuse appelée pour l\'automobiliste doit rapporter une petite gratification');
  await e(() => { __mwdep.creer({ id: 'seche', x: 3.2, z: -88, ry: Math.PI }); __mwdep.refuser(); });
  verifier((await e(() => __mwdep.state().stats.refus)) === 1 && !(await e(() => __mwdep.actif())), 'refuser doit congédier l\'automobiliste');

  // 11. niveau du joueur : jamais de panne au-dessus de sa compétence ; sites tirés du réseau de rues
  const niveaux = await e(() => {
    for (const k of Object.keys(__mw.S.xp)) __mw.S.xp[k] = 0;
    const vus = new Set();
    for (let i = 0; i < 300; i++) {
      const a = __mwdep.creer({ x: 0, z: -200, ry: 0 });
      vus.add(a.id);
      __mwdep.retirer();
    }
    const trop = [...vus].filter(id => { const p = __mwdep.PANNES.find(q => q.id === id); return p.travaux && p.travaux.some(t => __mwj.PARTS[t].niv > __mwj.level(__mwj.PARTS[t].comp)); });
    return { vus: [...vus], trop };
  });
  verifier(!niveaux.trop.length, `des pannes au-dessus du niveau du joueur apparaissent : ${niveaux.trop.join(', ')}`);
  const site = await e(() => { __mw.teleport(0, 0, 0); const a = __mwdep.creer({ id: 'pneu' }); const r = a && { x: a.x, z: a.z, d: Math.hypot(a.x, a.z) }; __mwdep.retirer(); return r; });
  verifier(site && site.d > 40, 'le site tiré dans le réseau de rues doit être à bonne distance du joueur');

  // 12. sauvegarde : une panne en cours se retrouve après rechargement de l'état
  const sauve = await e(() => {
    const a = __mwdep.creer({ id: 'pneu', x: 3.2, z: -88, ry: Math.PI });
    const js = JSON.stringify(__mw.S.dep);
    __mwdep.retirer();
    return js.length > 20 && !!a;
  });
  verifier(sauve, 'l\'état de dépannage n\'est pas sérialisable');
  return 'capot et jauge, appoint, coffre, vidange au cric, usure et pannes, câbles, roue, bidon, travaux, remorquage, dépanneuse, refus, niveau';
};
module.exports.titre = 'dépannage : ma voiture partout, automobilistes en panne, remorquage et récompenses';
module.exports.appareil = 'bureau';
