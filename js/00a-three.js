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

window.THREE = THREE;
