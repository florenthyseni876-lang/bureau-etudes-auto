'use strict';
const { attendre, attendreVisible, cliquer, verifier } = require('../outils.js');

// Mode Mécanicien — rémunération des salariés (js/42, js/41) : plus le garage est prestigieux, plus le joueur gagne sur la main-d'œuvre.
//  1. hiérarchie : part en € par heure facturée ET total par heure de travail (salaire fixe compris) strictement croissants
//     Coin (mécanicien) < Ventoux < Aurèle < Brivio, avec des écarts nets (au moins +20 % d'un poste au suivant pour la part) ;
//  2. MWC.payFor (ce que le joueur touche vraiment à la remise d'une voiture) suit la même hiérarchie sur une heure facturée ;
//  3. affichage : taux du garage, part, salaire et estimation « par voiture type » dans la Carrière ; « Votre part : Y € (Z % … ) »
//     à la remise d'une voiture.
module.exports = async function mecaRemuneration(page, env) {
  await page.goto(env.url);
  await attendreVisible(page, '#hMeca', "le bouton « Carrière de mécanicien » est absent de l'accueil");
  await cliquer(page, '#hMeca');
  await attendreVisible(page, '#mwRoot', "le mode Mécanicien ne s'ouvre pas");
  await page.waitForFunction(() => window.__mw && __mw.S && typeof MWC !== 'undefined' && typeof MWJ !== 'undefined', null, { timeout: 15000 });
  await attendre(300);
  const e = (f, a) => page.evaluate(f, a);

  const postes = ['meca', 'ventoux', 'aurele', 'brivio'];
  const t = await e((postes) => postes.map(id => {
    MWC.hire(id);
    const i = MWC.paieInfo(id), taux = i.taux;
    // une heure de main-d'œuvre facturée, sans pièces : ce que le joueur touche à la remise
    const pay = MWC.payFor({ facture: taux, mainOeuvre: taux });
    return { id, taux, part: i.part, sem: i.sem, partH: i.partParHeure, salH: i.salaireParHeure, totalH: i.totalParHeure, parVoiture: i.parVoiture, pay };
  }), postes);
  const ligne = t.map(x => `${x.id} ${x.taux} €/h × ${Math.round(x.part * 100)} % = ${x.partH.toFixed(1)} €/h + ${x.salH.toFixed(1)} → ${x.totalH.toFixed(1)} €/h (≈ ${Math.round(x.parVoiture)} €/voiture)`).join(' | ');
  verifier(t.every(x => x.taux > 0), `taux horaire manquant : ${ligne}`);
  for (let k = 1; k < t.length; k++) {
    verifier(t[k].taux > t[k - 1].taux, `les tarifs ne montent pas avec le prestige : ${ligne}`);
    verifier(t[k].partH >= t[k - 1].partH * 1.2, `la part en €/h n'augmente pas nettement (${t[k - 1].id} → ${t[k].id}) : ${ligne}`);
    verifier(t[k].totalH > t[k - 1].totalH, `le total par heure de travail n'augmente pas (${t[k - 1].id} → ${t[k].id}) : ${ligne}`);
    verifier(t[k].pay > t[k - 1].pay, `la paie réelle d'une heure facturée n'augmente pas (${t[k - 1].id} → ${t[k].id}) : ${t.map(x => x.pay)}`);
    verifier(t[k].parVoiture > t[k - 1].parVoiture, `l'estimation par voiture type ne monte pas : ${ligne}`);
  }
  verifier(t.every(x => Math.abs(x.pay - Math.round(x.partH)) <= 1), `payFor ne correspond pas à la part annoncée : ${t.map(x => x.pay + '/' + x.partH.toFixed(1))}`);

  // affichage dans la Carrière : taux, part, salaire, estimation par voiture type (au poste de Ventoux)
  await e(() => { MWC.hire('ventoux'); MWC.panel(); });
  await attendreVisible(page, '.mw-pn', 'le panneau Carrière ne s\'ouvre pas');
  const txt = await e(() => document.querySelector('.mw-pn').innerText);
  verifier(/facturant 88/.test(txt) && /50 % de la main-d'œuvre/.test(txt) && /par voiture type/.test(txt) && /par heure de travail/.test(txt),
    `la Carrière n'affiche pas taux, part et estimation par voiture type : ${txt.slice(0, 300)}`);
  await e(() => MW.closePanel());

  // message de remise d'une voiture
  const msg = await e(() => MWJ.partTxt({ pay: 44, partPct: 50 }));
  verifier(/Votre part/.test(msg) && /50 % de la main-d'œuvre/.test(msg), `message de remise : ${msg}`);
  verifier(/en liquide/.test(await e(() => MWJ.partTxt({ pay: 40, noir: true }))), 'message du travail au noir');
  return ligne;
};

module.exports.titre = 'mécanicien (rémunération) : plus le garage est prestigieux, plus la part et le total par heure montent';
module.exports.appareil = 'bureau';
