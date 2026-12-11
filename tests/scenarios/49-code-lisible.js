'use strict';
const fs = require('fs');
const path = require('path');
const { verifier } = require('../outils.js');

// Code lisible (demande du joueur : « qu'un humain puisse comprendre et modifier ») :
// 1. chaque module chargé par index.html commence par un commentaire d'en-tête qui explique son rôle ;
// 2. chaque module du mode Mécanicien qui expose une API la documente (bloc « API `…` ») ;
// 3. les modules écrits au propre ne repassent pas en lignes interminables (160 caractères au plus) ;
// 4. le guide du code (docs/ARCHITECTURE.md) cite chaque module du mode Mécanicien.
// Ce test ne lance pas le jeu : il lit seulement les fichiers.

const RACINE = path.join(__dirname, '..', '..');
const AERES = [
  'js/40m-meca-moteur-boite.js', 'js/40p-meca-physique.js', 'js/40s-meca-ressenti.js', 'js/40e-meca-commandes.js', 'js/40c-meca-cockpit.js', 'js/40v-meca-vitesse.js',
  'js/40w-meca-son-moteur.js', 'js/40x-meca-ambiance.js', 'js/53c-meca-voitures-ville.js', 'js/44b-meca-carrosserie.js',
  'js/46z-meca-zoom.js', 'js/46m-meca-menu-actions.js', 'js/61-meca-plan.js', 'js/62-meca-police.js', 'js/62n-meca-police-routes.js',
  'js/62v-meca-police-voitures.js', 'js/62i-meca-police-ia.js', 'js/07c-boites.js', 'js/44u-meca-dessous.js',
  'js/46u-meca-gestes-dessous.js', 'js/44v-meca-aeration.js', 'js/65-meca-gestion.js', 'js/66-meca-patron.js',
  'js/45rt-meca-regions-outils.js', 'js/45rn-meca-reseau-routes.js', 'js/45r-meca-regions.js', 'js/45ra-meca-autoroute.js', 'js/45r1-meca-region-port.js',
  'js/45r2-meca-region-banlieue.js', 'js/45r3-meca-region-campagne.js', 'js/45r4-meca-region-montagne.js',
  'js/45rv-meca-raccords.js', 'js/45rm-meca-carte.js', 'js/45rd-meca-decor-regions.js', 'js/42d-meca-concession.js', 'js/45k-meca-concessions.js',
];
const LONGUEUR_MAX = 160;

module.exports = async function codeLisible() {
  const index = fs.readFileSync(path.join(RACINE, 'index.html'), 'utf8');
  const modules = [...index.matchAll(/<script defer src="(js\/[^"]+\.js)"><\/script>/g)].map(m => m[1]);
  verifier(modules.length > 50, `liste des modules introuvable dans index.html (${modules.length})`);
  const guide = fs.readFileSync(path.join(RACINE, 'docs', 'ARCHITECTURE.md'), 'utf8');
  const sansEntete = [], sansApi = [], absentsDuGuide = [], tropLongues = [];

  for (const m of modules) {
    const texte = fs.readFileSync(path.join(RACINE, m), 'utf8');
    const debut = texte.split('\n').slice(0, 4).join('\n');
    if (!/\/\*/.test(debut) && m !== 'js/00-outils.js') sansEntete.push(m);
    const estMeca = /-meca-/.test(m);
    const entete = texte.slice(0, texte.indexOf('*/') + 2);
    const apiDecrite = /API|CONTRAT|\bMW[A-Z]*\.[a-zA-Z]+\(/.test(entete);   // bloc « API », contrat, ou liste des fonctions
    if (estMeca && /^const MW[A-Z]*\s*=\s*\(\(\)\s*=>/m.test(texte) && !apiDecrite) sansApi.push(m);
    if (estMeca && !guide.includes(path.basename(m, '.js').replace(/^js\//, ''))) absentsDuGuide.push(m);
  }
  for (const m of AERES) {
    const lignes = fs.readFileSync(path.join(RACINE, m), 'utf8').split('\n');
    lignes.forEach((l, i) => { if (l.length > LONGUEUR_MAX) tropLongues.push(`${m}:${i + 1} (${l.length})`); });
  }

  verifier(!sansEntete.length, `modules sans commentaire d'en-tête : ${sansEntete.join(', ')}`);
  verifier(!sansApi.length, `modules dont l'API n'est pas documentée dans l'en-tête : ${sansApi.join(', ')}`);
  verifier(!absentsDuGuide.length, `modules absents du guide docs/ARCHITECTURE.md : ${absentsDuGuide.join(', ')}`);
  verifier(!tropLongues.length, `lignes de plus de ${LONGUEUR_MAX} caractères : ${tropLongues.slice(0, 8).join(', ')}`);
  return `${modules.length} modules avec en-tête, API documentées, guide complet, ${AERES.length} modules aérés`;
};
module.exports.titre = 'code lisible : en-têtes, API documentées, guide du code à jour';
module.exports.appareil = 'bureau';
