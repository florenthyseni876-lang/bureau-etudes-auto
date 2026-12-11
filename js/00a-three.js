/* ───────────── Chargement de three.js (module) ─────────────
   three.js r170 n'existe plus en script global (les fichiers « three.min.js » ont disparu après r159) : il est chargé ici comme
   module ES, puis exposé en `window.THREE` pour les scripts de l'application, qui restent des scripts classiques.

   Ordre de chargement (index.html) :
     1. la carte d'import (`<script type="importmap">`) associe « three » à vendor/three.module.min.js ;
     2. ce module (`<script type="module">`) importe three.js et le publie en `window.THREE` ;
     3. les scripts de l'application sont marqués `defer` : le navigateur exécute les scripts différés ET les modules dans l'ordre
        du document, une fois la page lue. Ils trouvent donc `THREE` prêt, sans chargeur ni outil de compilation.
   La version en un seul fichier (dist/, outils/build.py) suit le même ordre avec des scripts en ligne.

   Gestion des couleurs : depuis r152, three.js convertit lui-même les couleurs hexadécimales (sRGB) en linéaire. Le jeu fait déjà
   cette conversion à sa façon (MWD.fix dans js/45-meca-decor.js, `lin()` des voitures dans js/44) : la conversion automatique est
   donc désactivée ici, avant la création de la moindre couleur, pour garder exactement le rendu d'avant la mise à niveau.

   Passe unique : depuis r150, une matière transparente à deux faces est dessinée en deux passes (faces arrière, puis faces avant),
   soit un appel de dessin de plus par objet (vitres, bocaux, halos…). Le jeu compte ses appels de dessin (moins de 300 par image) et
   n'a pas besoin de ce tri : `forceSinglePass` vaut toujours vrai, comme le comportement de r128.

   Sphères et boîtes englobantes : en r170, computeBoundingSphere / computeBoundingBox lisent chaque sommet par fonction
   (fromBufferAttribute), plusieurs fois plus lent que r128. three.js les appelle au premier dessin d'un objet (test de visibilité) :
   une voiture qui apparaissait coûtait une image de près de 100 ms. Elles sont remplacées par une boucle directe sur le tableau des
   positions, au résultat identique (centre de la boîte, rayon jusqu'au sommet le plus loin) ; les cas particuliers (attribut entrelacé,
   normalisé, morphing) gardent la version de three.js.

   ═══ API ═══
   window.THREE   l'espace de noms complet de three.js r170 (objet en lecture seule : n'y ajoutez rien) */
import * as THREE from 'three';

THREE.ColorManagement.enabled = false;

/* le constructeur de Material écrit `forceSinglePass = false` : une propriété calculée du prototype l'ignore */
Object.defineProperty(THREE.Material.prototype, 'forceSinglePass', {
  get() {
    return true;
  },
  set() {},
  configurable: true,
});

const sphereLente = THREE.BufferGeometry.prototype.computeBoundingSphere;
const boiteLente = THREE.BufferGeometry.prototype.computeBoundingBox;

/* tableau brut des positions si la boucle directe s'applique, sinon null */
function positionsSimples(g) {
  const a = g.attributes.position;
  if (!a || !a.array || a.isInterleavedBufferAttribute || a.normalized || a.itemSize !== 3) return null;
  if (g.morphAttributes && g.morphAttributes.position) return null;
  return a.array;
}

/* boîte [x0, y0, z0, x1, y1, z1] des sommets de p */
function bornes(p) {
  let x0 = Infinity, y0 = Infinity, z0 = Infinity, x1 = -Infinity, y1 = -Infinity, z1 = -Infinity;
  for (let i = 0; i < p.length; i += 3) {
    const x = p[i], y = p[i + 1], z = p[i + 2];
    if (x < x0) x0 = x;
    if (x > x1) x1 = x;
    if (y < y0) y0 = y;
    if (y > y1) y1 = y;
    if (z < z0) z0 = z;
    if (z > z1) z1 = z;
  }
  return [x0, y0, z0, x1, y1, z1];
}

THREE.BufferGeometry.prototype.computeBoundingBox = function () {
  const p = positionsSimples(this);
  if (!p || !p.length) return boiteLente.call(this);
  const b = bornes(p);
  if (this.boundingBox === null) this.boundingBox = new THREE.Box3();
  this.boundingBox.min.set(b[0], b[1], b[2]);
  this.boundingBox.max.set(b[3], b[4], b[5]);
};

THREE.BufferGeometry.prototype.computeBoundingSphere = function () {
  const p = positionsSimples(this);
  if (!p || !p.length) return sphereLente.call(this);
  const b = bornes(p);
  const cx = (b[0] + b[3]) / 2, cy = (b[1] + b[4]) / 2, cz = (b[2] + b[5]) / 2;
  let r2 = 0;
  for (let i = 0; i < p.length; i += 3) {
    const dx = p[i] - cx, dy = p[i + 1] - cy, dz = p[i + 2] - cz, d = dx * dx + dy * dy + dz * dz;
    if (d > r2) r2 = d;
  }
  if (this.boundingSphere === null) this.boundingSphere = new THREE.Sphere();
  this.boundingSphere.center.set(cx, cy, cz);
  this.boundingSphere.radius = Math.sqrt(r2);
};

window.THREE = THREE;
