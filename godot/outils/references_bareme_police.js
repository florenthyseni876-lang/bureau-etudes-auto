/* Références du barème de la police : exécute api.bareme de js/62 (version web) et complète tests/domaines/police_references.json.
   Emploi : node outils/references_bareme_police.js [chemin de js/62…] */
const fs = require('fs');
const path = require('path');
const js = path.join(__dirname, '../../js');
const source = process.argv[2] || path.join(js, fs.readdirSync(js).find((f) => /^62-/.test(f)));
const texte = fs.readFileSync(source, 'utf8');
const debut = texte.indexOf('api.bareme = function');
const fin = texte.indexOf('\n  };', debut) + 5;
const api = {};
new Function('api', texte.slice(debut, fin))(api);
const cas = [{ type: 'feu' }, { type: 'accident' }, { type: 'pieton' }, { type: 'fuite' }, { type: 'police' }, { type: 'sanspermis' }, { type: 'autre' }];
for (const exces of [11, 19.6, 20, 29.4, 30, 39, 40, 49, 50, 82]) cas.push({ type: 'vitesse', exces, limite: 50 });
for (const motifs of [[], ['vitres'], ['vitres', 'bruit'], ['vitres', 'bruit', 'pneus']]) {
  for (const o of [{}, { ct: true }, { grave: true }]) cas.push(Object.assign({ type: 'modifie', motifs }, o));
}
const but = path.join(__dirname, '../tests/domaines/police_references.json');
const ref = JSON.parse(fs.readFileSync(but, 'utf8'));
ref.bareme = cas.map((inf) => ({ inf, attendu: api.bareme(inf) }));
fs.writeFileSync(but, JSON.stringify(ref, null, 1) + '\n');
console.log(ref.bareme.length + ' cas écrits');
