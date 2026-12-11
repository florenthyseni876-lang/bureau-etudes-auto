'use strict';
/* ───────────── Mode « Mécanicien » — RENDU MODERNE (qualités moyenne et haute) ─────────────
   Ce module ajoute au rendu de base (js/45-meca-decor.js) ce qui ne coûte rien en qualité basse, où il ne fait RIEN :

   1. Reflets d'environnement (moyenne, haute) : le ciel du jeu (même matière que le ciel affiché, donc jour, coucher et nuit) est rendu
      dans un petit cube de 64 px avec un sol sombre, puis préfiltré (PMREM) en une carte de reflets nets à flous. Elle est refaite quand le
      ciel a changé (au plus une fois toutes les 2 s, au moins toutes les 30 s), dans la même cible de rendu (pas de nouvelle mémoire).
   2. Matières physiques des voitures (moyenne, haute) : chaque matière brillante d'une voiture (MeshPhongMaterial avec carte
      d'environnement, définie dans js/44) est remplacée par une équivalente physique, sans changer le nombre d'appels de dessin :
        peinture → MeshPhysicalMaterial avec vernis (clearcoat), métallisée ou non selon la couleur (gris, argent, bleus et verts
                   sombres métallisés ; blancs, rouges, jaunes unis) ;
        vitres   → verre teinté réfléchissant ; chrome → métal poli ; jantes et pièces en alu → métal satiné ;
        phares   → verre clair réfléchissant, éclat (emissive) conservé, comme les feux.
      Vitres et vitrines du décor (matières `reflet` de js/45) : même aspect, plus le reflet du ciel (leur éclat la nuit suit js/45).
      Retour à la qualité basse : les matières d'origine sont remises. Les voitures qui apparaissent sont reprises toutes les 30 images.
   3. Exposition jour / nuit (moyenne, haute) : un peu plus forte la nuit et au crépuscule (tone mapping ACES).
   4. Post-traitement léger (haute seulement, chaque effet désactivable par MWRENDU.reglages) : la scène est dessinée une seule fois dans
      une image en couleurs étendues (HDR, avec sa profondeur), puis quatre petites passes plein écran :
        occlusion ambiante d'après la profondeur (demi-résolution : les coins et les pieds des objets s'assombrissent),
        bloom (quart de résolution : halo des phares, lampadaires et fenêtres la nuit),
        composition : occlusion, bloom, exposition, tone mapping ACES et sRGB,
        anticrénelage FXAA (shader de three.js) si l'écran n'a pas de MSAA ; sinon la scène est dessinée avec MSAA.
      Le nombre d'appels de dessin de la scène ne change pas (+5 ou 6 passes de deux triangles). Les mains et le rétroviseur (MW.afterRender)
      se dessinent ensuite à l'écran comme avant.

   Points d'accroche : js/40 appelle MWRENDU.rendre au lieu de R.render (s'il renvoie faux, js/40 dessine normalement) ; js/45 appelle
   MWRENDU.qualite(niveau) à chaque changement de qualité et au chargement (avant la précompilation : les nouveaux programmes sont
   compilés pendant l'écran de chargement), et fournit le ciel (MWD.ciel()).

   ═══ API `MWRENDU` ═══
   MWRENDU.rendre(R, scene, cam)  dessine l'image avec le post-traitement (qualité haute) ; renvoie faux sinon (js/40 dessine alors)
   MWRENDU.qualite(niveau)        applique la qualité 'basse' | 'moyenne' | 'haute' (matières, reflets, post-traitement)
   MWRENDU.reglages               interrupteurs {post, ao, bloom, fxaa} (vrai par défaut) ; MWRENDU.reglages.post = false coupe tout
   MWRENDU.env()                  texture de reflets en cours (ou null) ; MWRENDU.etat() résumé pour les tests (cleEnv : état du ciel
                                  de la dernière carte de reflets ; passes : passes plein écran de la dernière image) */
const MWRENDU = (() => {
  const T = THREE;
  const api = {};
  const reglages = { post: true, ao: true, bloom: true, fxaa: true };
  api.reglages = reglages;

  let niveau = 'basse';
  let R = null;
  const renderer = () => R || (R = MW.renderer && MW.renderer());

  /* ═══════════ 1. Reflets d'environnement tirés du ciel ═══════════ */
  const env = { scene: null, sol: null, cube: null, camCube: null, pmrem: null, cible: null, cle: '', quand: -1e9 };

  function preparerEnv() {
    const ciel = typeof MWD !== 'undefined' && MWD.ciel && MWD.ciel();
    if (env.scene || !ciel || !renderer()) return !!env.scene;
    env.scene = new T.Scene();
    const sphere = new T.Mesh(ciel.mesh.geometry, ciel.mesh.material);   // même matière : mêmes uniformes que le ciel affiché
    sphere.frustumCulled = false;
    env.scene.add(sphere);
    /* sol sombre sous l'horizon : sans lui, le bas des carrosseries refléterait le ciel */
    env.sol = new T.Mesh(new T.CircleGeometry(400, 24), new T.MeshBasicMaterial({ color: 0x202020, side: T.DoubleSide, fog: false }));
    env.sol.rotation.x = -Math.PI / 2;
    env.sol.position.y = -3;
    env.scene.add(env.sol);
    env.cube = new T.WebGLCubeRenderTarget(64, { type: T.HalfFloatType });
    env.camCube = new T.CubeCamera(1, 1000, env.cube);
    env.pmrem = new T.PMREMGenerator(R);
    env.pmrem.compileCubemapShader();
    return true;
  }

  /* refait la carte si le ciel a changé (nuit, crépuscule, position du soleil) ; force : tout de suite */
  function majEnv(force) {
    if (niveau === 'basse' || !preparerEnv()) return;
    const u = MWD.ciel().uniforms, k = u.uK.value, s = u.uSun.value;
    const cle = [k.x, k.y, s.x, s.y].map(v => Math.round(v * 25)).join(',');
    const maintenant = performance.now(), age = maintenant - env.quand;
    if (!force && (age < 2000 || (cle === env.cle && age < 30000))) return;
    env.cle = cle;
    env.quand = maintenant;
    const fog = MW.scene && MW.scene.fog;
    if (fog) env.sol.material.color.copy(fog.color).multiplyScalar(0.35);
    /* ces passes ne comptent pas dans les appels de dessin de l'image : compteurs remis comme avant */
    const ir = R.info.render, avant = { calls: ir.calls, triangles: ir.triangles, points: ir.points, lines: ir.lines };
    env.camCube.update(R, env.scene);
    env.cible = env.pmrem.fromCubemap(env.cube.texture, env.cible);
    Object.assign(ir, avant);
    for (const m of variantes) if (m.envMap !== env.cible.texture) m.envMap = env.cible.texture;
  }
  api.env = () => (env.cible && niveau !== 'basse' ? env.cible.texture : null);

  /* ═══════════ 2. Matières physiques des voitures ═══════════ */
  const versVariante = new WeakMap();    // matière d'origine → variante physique
  const versOrigine = new WeakMap();     // variante → matière d'origine
  const variantes = new Set();

  const hsl = { h: 0, s: 0, l: 0 };
  const _c = new T.Color();
  /* métallisé selon la couleur : gris, argent et teintes froides sombres métallisés ; blancs et couleurs vives unies */
  function metalPeinture(couleur) {
    _c.copy(couleur).convertLinearToSRGB().getHSL(hsl);
    if (hsl.s < 0.16 && hsl.l > 0.22 && hsl.l < 0.8) return 0.75;
    if (hsl.h > 0.3 && hsl.h < 0.75 && hsl.l < 0.45) return 0.5;
    if (hsl.l < 0.12) return 0.2;
    return 0.05;
  }

  /* variante physique d'une matière brillante de voiture (Phong avec carte d'environnement), ou null si elle n'en a pas besoin */
  function creerVariante(m) {
    if (m.isMeshLambertMaterial && m.userData && m.userData.reflet) return varianteVitre(m);
    if (!m.isMeshPhongMaterial || !m.envMap) return null;
    const commun = {
      color: m.color.clone(), side: m.side, transparent: m.transparent, opacity: m.opacity, depthWrite: m.depthWrite,
      polygonOffset: m.polygonOffset, polygonOffsetFactor: m.polygonOffsetFactor, polygonOffsetUnits: m.polygonOffsetUnits,
      vertexColors: m.vertexColors, map: m.map,
    };
    const eclat = m.emissive && (m.emissive.r + m.emissive.g + m.emissive.b) > 0.01;
    let v;
    if (m.transparent && m.opacity < 1) {
      v = new T.MeshPhysicalMaterial({ ...commun, metalness: 0, roughness: 0.05, envMapIntensity: 1.4 });           // vitres
    } else if (eclat) {
      v = new T.MeshPhysicalMaterial({ ...commun, metalness: 0, roughness: 0.15, clearcoat: 1, clearcoatRoughness: 0.05,
        emissive: m.emissive.clone(), emissiveIntensity: m.emissiveIntensity });                                         // phares
    } else if (m.reflectivity >= 0.5) {
      v = new T.MeshStandardMaterial({ ...commun, metalness: 1, roughness: 0.12 });                                     // chrome
    } else if (m.reflectivity >= 0.2) {
      v = new T.MeshStandardMaterial({ ...commun, metalness: 0.85, roughness: m.reflectivity >= 0.28 ? 0.3 : 0.42 });   // alu, acier
    } else {
      const metal = metalPeinture(m.color);
      v = new T.MeshPhysicalMaterial({ ...commun, metalness: metal, roughness: metal > 0.3 ? 0.38 : 0.5,
        clearcoat: 1, clearcoatRoughness: 0.04 });                                                                      // peinture
    }
    /* deux matières dans un maillage (phares + chromes, feux + clignotants : js/44 `seconde`) : même modification du programme */
    if (m.onBeforeCompile && m.customProgramCacheKey) {
      v.onBeforeCompile = m.onBeforeCompile;
      v.customProgramCacheKey = m.customProgramCacheKey;
    }
    v.userData = { ...m.userData, lin: 1, rendu: 'variante' };
    v.name = (m.name || 'voiture') + ' (physique)';
    if (env.cible) v.envMap = env.cible.texture;
    return v;
  }

  /* vitres et vitrines du décor (matières de js/45 marquées `reflet`) : même aspect, plus le reflet du ciel. Leur éclat la nuit et leur
     opacité restent pilotés par js/45 sur la matière d'origine : recopiés à chaque image (suivreOrigines) */
  function varianteVitre(m) {
    const v = new T.MeshStandardMaterial({
      color: m.color.clone(), map: m.map, vertexColors: m.vertexColors, side: m.side, transparent: m.transparent, opacity: m.opacity,
      depthWrite: m.depthWrite, polygonOffset: m.polygonOffset, polygonOffsetFactor: m.polygonOffsetFactor,
      polygonOffsetUnits: m.polygonOffsetUnits, emissive: m.emissive.clone(), emissiveMap: m.emissiveMap,
      emissiveIntensity: m.emissiveIntensity, metalness: 0, roughness: 0.12, envMapIntensity: 0.9,
    });
    v.userData = { ...m.userData, rendu: 'variante' };
    v.name = 'vitre (reflets)';
    if (env.cible) v.envMap = env.cible.texture;
    return v;
  }

  function suivreOrigines() {
    for (const v of variantes) {
      const o = versOrigine.get(v);
      if (v.emissiveIntensity !== o.emissiveIntensity) v.emissiveIntensity = o.emissiveIntensity;
      if (v.opacity !== o.opacity) v.opacity = o.opacity;
    }
  }

  function variante(m) {
    let v = versVariante.get(m);
    if (v === undefined) {
      v = creerVariante(m);
      versVariante.set(m, v);
      if (v) {
        versOrigine.set(v, m);
        variantes.add(v);
      }
    }
    return v;
  }

  /* remplace (ou remet) les matières des voitures de la scène ; renvoie le nombre de maillages changés */
  function convertir(scene) {
    if (!scene) return 0;
    const physique = niveau !== 'basse';
    let n = 0;
    scene.traverse(o => {
      if (!o.isMesh || !o.material || Array.isArray(o.material)) return;
      const m = o.material;
      if (physique) {
        if (versOrigine.has(m)) return;   // déjà une variante
        const v = variante(m);
        if (v) {
          o.material = v;
          n++;
        }
      } else if (versOrigine.has(m)) {
        o.material = versOrigine.get(m);
        n++;
      }
    });
    return n;
  }

  /* ═══════════ 3. Exposition jour / nuit ═══════════ */
  function exposition() {
    if (niveau === 'basse' || typeof MWD === 'undefined' || !MWD.ciel || !MWD.ciel()) return 1;
    const k = MWD.ciel().uniforms.uK.value;   // x : nuit, y : crépuscule
    return 1 + 0.18 * k.x + 0.06 * k.y;
  }

  /* ═══════════ 4. Post-traitement (haute) ═══════════ */
  const post = { passes: 0, pret: false, scene: null, quad: null, cam: null, rt: null, ao: null, b1: null, b2: null, mats: null, taille: new T.Vector2() };

  const VERTEX = 'varying vec2 vUv;\nvoid main() { vUv = uv; gl_Position = vec4( position.xy, 0.0, 1.0 ); }';

  /* occlusion d'après la profondeur seule : l'inverse de la profondeur varie linéairement le long d'un plan à l'écran ; un point
     plus loin que la moyenne de deux voisins symétriques est au fond d'un creux (coin, pied d'un mur, dessous d'une voiture) */
  const FRAG_AO = `
    #include <packing>
    uniform sampler2D tProf;
    uniform float near, far, rayon;
    uniform vec2 px;
    varying vec2 vUv;
    float invProf( vec2 uv ) {
      float z = perspectiveDepthToViewZ( texture2D( tProf, uv ).x, near, far );
      return -1.0 / z;
    }
    void main() {
      float w0 = invProf( vUv );
      float zc = 1.0 / w0;
      float r = clamp( rayon / zc, 2.0, 28.0 );
      float occ = 0.0;
      for ( int i = 0; i < 8; i++ ) {
        float a = float( i ) * 0.3927 + 0.2;
        float k = i < 4 ? 1.0 : 0.5;
        vec2 o = vec2( cos( a ), sin( a ) ) * r * k * px;
        float w1 = invProf( vUv + o ), w2 = invProf( vUv - o );
        float rel = ( 0.5 * ( w1 + w2 ) - w0 ) / w0;
        occ += smoothstep( 0.004, 0.05, rel ) * ( 1.0 - smoothstep( 0.25, 0.6, rel ) );
      }
      float fond = step( 0.9999, texture2D( tProf, vUv ).x );
      gl_FragColor = vec4( vec3( 1.0 - ( occ / 8.0 ) * ( 1.0 - fond ) ), 1.0 );
    }`;

  /* bloom : réduction au quart en gardant ce qui dépasse le seuil (très haut le jour : le ciel clair ne doit pas voiler l'image) */
  const FRAG_SEUIL = `
    uniform sampler2D tScene;
    uniform vec2 px;
    uniform float seuil;
    varying vec2 vUv;
    void main() {
      vec3 c = 0.25 * ( texture2D( tScene, vUv + px * vec2( -1.0, -1.0 ) ).rgb + texture2D( tScene, vUv + px * vec2( 1.0, -1.0 ) ).rgb
        + texture2D( tScene, vUv + px * vec2( -1.0, 1.0 ) ).rgb + texture2D( tScene, vUv + px * vec2( 1.0, 1.0 ) ).rgb );
      float l = max( c.r, max( c.g, c.b ) );
      gl_FragColor = vec4( c * max( 0.0, l - seuil ) / max( l, 1e-4 ), 1.0 );
    }`;

  const FRAG_FLOU = `
    uniform sampler2D tSrc;
    uniform vec2 dir;
    varying vec2 vUv;
    void main() {
      vec3 c = texture2D( tSrc, vUv ).rgb * 0.227;
      c += ( texture2D( tSrc, vUv + dir * 1.385 ).rgb + texture2D( tSrc, vUv - dir * 1.385 ).rgb ) * 0.316;
      c += ( texture2D( tSrc, vUv + dir * 3.231 ).rgb + texture2D( tSrc, vUv - dir * 3.231 ).rgb ) * 0.070;
      gl_FragColor = vec4( c, 1.0 );
    }`;

  /* composition : occlusion, bloom, exposition, ACES (même ajustement que three.js) et sRGB */
  const FRAG_COMPO = `
    uniform sampler2D tScene, tAO, tBloom;
    uniform vec2 px, pxAO;
    uniform float expo, forceAO, forceBloom;
    varying vec2 vUv;
    vec3 RRTAndODTFit( vec3 v ) {
      vec3 a = v * ( v + 0.0245786 ) - 0.000090537;
      vec3 b = v * ( 0.983729 * v + 0.4329510 ) + 0.238081;
      return a / b;
    }
    vec3 aces( vec3 color ) {
      const mat3 ACESInputMat = mat3( vec3( 0.59719, 0.07600, 0.02840 ), vec3( 0.35458, 0.90834, 0.13383 ), vec3( 0.04823, 0.01566, 0.83777 ) );
      const mat3 ACESOutputMat = mat3( vec3( 1.60475, -0.10208, -0.00327 ), vec3( -0.53108, 1.10813, -0.07276 ), vec3( -0.07367, -0.00605, 1.07602 ) );
      color *= expo / 0.6;
      color = ACESInputMat * color;
      color = RRTAndODTFit( color );
      color = ACESOutputMat * color;
      return clamp( color, 0.0, 1.0 );
    }
    vec3 versSRGB( vec3 c ) {
      return mix( c * 12.92, pow( c, vec3( 0.41666 ) ) * 1.055 - 0.055, step( 0.0031308, c ) );
    }
    float occlusion( vec2 uv ) {
      float a = texture2D( tAO, uv + pxAO * vec2( 0.5, 0.5 ) ).r + texture2D( tAO, uv + pxAO * vec2( -0.5, 0.5 ) ).r
        + texture2D( tAO, uv + pxAO * vec2( 0.5, -0.5 ) ).r + texture2D( tAO, uv + pxAO * vec2( -0.5, -0.5 ) ).r;
      return mix( 1.0, a * 0.25, forceAO );
    }
    vec3 image( vec2 uv ) {
      vec3 c = texture2D( tScene, uv ).rgb * occlusion( uv ) + texture2D( tBloom, uv ).rgb * forceBloom;
      return versSRGB( aces( c ) );
    }
    void main() {
      gl_FragColor = vec4( image( vUv ), 1.0 );
    }`;

  /* anticrénelage FXAA sur l'image finale (sRGB) : shader de three.js (examples/jsm/shaders/FXAAShader.js, licence MIT :
     algorithme NVIDIA, version C# de Jasper Flick, portage GLSL de Dave Hoskins), recopié tel quel sauf le flou des sous-pixels */
  const FRAG_FXAA = `
    // FXAA algorithm from NVIDIA, C# implementation by Jasper Flick, GLSL port by Dave Hoskins
    // http://developer.download.nvidia.com/assets/gamedev/files/sdk/11/FXAA_WhitePaper.pdf
    // https://catlikecoding.com/unity/tutorials/advanced-rendering/fxaa/

    uniform sampler2D tDiffuse;
    uniform vec2 resolution;
    varying vec2 vUv;

    #define EDGE_STEP_COUNT 6
    #define EDGE_GUESS 8.0
    #define EDGE_STEPS 1.0, 1.5, 2.0, 2.0, 2.0, 4.0
    const float edgeSteps[EDGE_STEP_COUNT] = float[EDGE_STEP_COUNT]( EDGE_STEPS );

    float _ContrastThreshold = 0.0312;
    float _RelativeThreshold = 0.063;
    float _SubpixelBlending = 0.6;   // moins de flou sur les textes des enseignes

    vec4 Sample( sampler2D  tex2D, vec2 uv ) {

      return texture( tex2D, uv );

    }

    float SampleLuminance( sampler2D tex2D, vec2 uv ) {

      return dot( Sample( tex2D, uv ).rgb, vec3( 0.3, 0.59, 0.11 ) );

    }

    float SampleLuminance( sampler2D tex2D, vec2 texSize, vec2 uv, float uOffset, float vOffset ) {

      uv += texSize * vec2(uOffset, vOffset);
      return SampleLuminance(tex2D, uv);

    }

    struct LuminanceData {

      float m, n, e, s, w;
      float ne, nw, se, sw;
      float highest, lowest, contrast;

    };

    LuminanceData SampleLuminanceNeighborhood( sampler2D tex2D, vec2 texSize, vec2 uv ) {

      LuminanceData l;
      l.m = SampleLuminance( tex2D, uv );
      l.n = SampleLuminance( tex2D, texSize, uv,  0.0,  1.0 );
      l.e = SampleLuminance( tex2D, texSize, uv,  1.0,  0.0 );
      l.s = SampleLuminance( tex2D, texSize, uv,  0.0, -1.0 );
      l.w = SampleLuminance( tex2D, texSize, uv, -1.0,  0.0 );

      l.ne = SampleLuminance( tex2D, texSize, uv,  1.0,  1.0 );
      l.nw = SampleLuminance( tex2D, texSize, uv, -1.0,  1.0 );
      l.se = SampleLuminance( tex2D, texSize, uv,  1.0, -1.0 );
      l.sw = SampleLuminance( tex2D, texSize, uv, -1.0, -1.0 );

      l.highest = max( max( max( max( l.n, l.e ), l.s ), l.w ), l.m );
      l.lowest = min( min( min( min( l.n, l.e ), l.s ), l.w ), l.m );
      l.contrast = l.highest - l.lowest;
      return l;

    }

    bool ShouldSkipPixel( LuminanceData l ) {

      float threshold = max( _ContrastThreshold, _RelativeThreshold * l.highest );
      return l.contrast < threshold;

    }

    float DeterminePixelBlendFactor( LuminanceData l ) {

      float f = 2.0 * ( l.n + l.e + l.s + l.w );
      f += l.ne + l.nw + l.se + l.sw;
      f *= 1.0 / 12.0;
      f = abs( f - l.m );
      f = clamp( f / l.contrast, 0.0, 1.0 );

      float blendFactor = smoothstep( 0.0, 1.0, f );
      return blendFactor * blendFactor * _SubpixelBlending;

    }

    struct EdgeData {

      bool isHorizontal;
      float pixelStep;
      float oppositeLuminance, gradient;

    };

    EdgeData DetermineEdge( vec2 texSize, LuminanceData l ) {

      EdgeData e;
      float horizontal =
        abs( l.n + l.s - 2.0 * l.m ) * 2.0 +
        abs( l.ne + l.se - 2.0 * l.e ) +
        abs( l.nw + l.sw - 2.0 * l.w );
      float vertical =
        abs( l.e + l.w - 2.0 * l.m ) * 2.0 +
        abs( l.ne + l.nw - 2.0 * l.n ) +
        abs( l.se + l.sw - 2.0 * l.s );
      e.isHorizontal = horizontal >= vertical;

      float pLuminance = e.isHorizontal ? l.n : l.e;
      float nLuminance = e.isHorizontal ? l.s : l.w;
      float pGradient = abs( pLuminance - l.m );
      float nGradient = abs( nLuminance - l.m );

      e.pixelStep = e.isHorizontal ? texSize.y : texSize.x;

      if (pGradient < nGradient) {

        e.pixelStep = -e.pixelStep;
        e.oppositeLuminance = nLuminance;
        e.gradient = nGradient;

      } else {

        e.oppositeLuminance = pLuminance;
        e.gradient = pGradient;

      }

      return e;

    }

    float DetermineEdgeBlendFactor( sampler2D  tex2D, vec2 texSize, LuminanceData l, EdgeData e, vec2 uv ) {

      vec2 uvEdge = uv;
      vec2 edgeStep;
      if (e.isHorizontal) {

        uvEdge.y += e.pixelStep * 0.5;
        edgeStep = vec2( texSize.x, 0.0 );

      } else {

        uvEdge.x += e.pixelStep * 0.5;
        edgeStep = vec2( 0.0, texSize.y );

      }

      float edgeLuminance = ( l.m + e.oppositeLuminance ) * 0.5;
      float gradientThreshold = e.gradient * 0.25;

      vec2 puv = uvEdge + edgeStep * edgeSteps[0];
      float pLuminanceDelta = SampleLuminance( tex2D, puv ) - edgeLuminance;
      bool pAtEnd = abs( pLuminanceDelta ) >= gradientThreshold;

      for ( int i = 1; i < EDGE_STEP_COUNT && !pAtEnd; i++ ) {

        puv += edgeStep * edgeSteps[i];
        pLuminanceDelta = SampleLuminance( tex2D, puv ) - edgeLuminance;
        pAtEnd = abs( pLuminanceDelta ) >= gradientThreshold;

      }

      if ( !pAtEnd ) {

        puv += edgeStep * EDGE_GUESS;

      }

      vec2 nuv = uvEdge - edgeStep * edgeSteps[0];
      float nLuminanceDelta = SampleLuminance( tex2D, nuv ) - edgeLuminance;
      bool nAtEnd = abs( nLuminanceDelta ) >= gradientThreshold;

      for ( int i = 1; i < EDGE_STEP_COUNT && !nAtEnd; i++ ) {

        nuv -= edgeStep * edgeSteps[i];
        nLuminanceDelta = SampleLuminance( tex2D, nuv ) - edgeLuminance;
        nAtEnd = abs( nLuminanceDelta ) >= gradientThreshold;

      }

      if ( !nAtEnd ) {

        nuv -= edgeStep * EDGE_GUESS;

      }

      float pDistance, nDistance;
      if ( e.isHorizontal ) {

        pDistance = puv.x - uv.x;
        nDistance = uv.x - nuv.x;

      } else {

        pDistance = puv.y - uv.y;
        nDistance = uv.y - nuv.y;

      }

      float shortestDistance;
      bool deltaSign;
      if ( pDistance <= nDistance ) {

        shortestDistance = pDistance;
        deltaSign = pLuminanceDelta >= 0.0;

      } else {

        shortestDistance = nDistance;
        deltaSign = nLuminanceDelta >= 0.0;

      }

      if ( deltaSign == ( l.m - edgeLuminance >= 0.0 ) ) {

        return 0.0;

      }

      return 0.5 - shortestDistance / ( pDistance + nDistance );

    }

    vec4 ApplyFXAA( sampler2D  tex2D, vec2 texSize, vec2 uv ) {

      LuminanceData luminance = SampleLuminanceNeighborhood( tex2D, texSize, uv );
      if ( ShouldSkipPixel( luminance ) ) {

        return Sample( tex2D, uv );

      }

      float pixelBlend = DeterminePixelBlendFactor( luminance );
      EdgeData edge = DetermineEdge( texSize, luminance );
      float edgeBlend = DetermineEdgeBlendFactor( tex2D, texSize, luminance, edge, uv );
      float finalBlend = max( pixelBlend, edgeBlend );

      if (edge.isHorizontal) {

        uv.y += edge.pixelStep * finalBlend;

      } else {

        uv.x += edge.pixelStep * finalBlend;

      }

      return Sample( tex2D, uv );

    }

    void main() {

      gl_FragColor = ApplyFXAA( tDiffuse, resolution.xy, vUv );

    }`;

  function matiere(frag, uniforms, defines) {
    return new T.ShaderMaterial({ vertexShader: VERTEX, fragmentShader: frag, uniforms, defines: defines || {},
      depthTest: false, depthWrite: false, toneMapped: false });
  }

  /* MSAA de la cible si l'écran est anticrénelé (ordinateur), sinon FXAA dans la composition (téléphone, tablette) */
  function echantillons() {
    const gl = R.getContext();
    return gl.getContextAttributes().antialias ? Math.min(4, R.capabilities.maxSamples || 0) : 0;
  }

  function preparerPost() {
    if (post.pret || !renderer()) return;
    const n = echantillons();
    const half = { type: T.HalfFloatType };
    post.rt = new T.WebGLRenderTarget(4, 4, { ...half, samples: n, depthTexture: new T.DepthTexture(4, 4) });
    post.ao = new T.WebGLRenderTarget(2, 2);
    post.b1 = new T.WebGLRenderTarget(1, 1, half);
    post.b2 = new T.WebGLRenderTarget(1, 1, half);
    post.ldr = new T.WebGLRenderTarget(1, 1);   // image finale avant FXAA
    const v2 = () => ({ value: new T.Vector2() });
    post.mats = {
      ao: matiere(FRAG_AO, { tProf: { value: post.rt.depthTexture }, near: { value: 0.1 }, far: { value: 100 }, rayon: { value: 30 }, px: v2() }),
      seuil: matiere(FRAG_SEUIL, { tScene: { value: post.rt.texture }, px: v2(), seuil: { value: 3 } }),
      flou: matiere(FRAG_FLOU, { tSrc: { value: null }, dir: v2() }),
      compo: matiere(FRAG_COMPO, {
        tScene: { value: post.rt.texture }, tAO: { value: post.ao.texture }, tBloom: { value: post.b2.texture },
        px: v2(), pxAO: v2(), expo: { value: 1 }, forceAO: { value: 0.55 }, forceBloom: { value: 0.6 },
      }),
      fxaa: matiere(FRAG_FXAA, { tDiffuse: { value: post.ldr.texture }, resolution: v2() }),
    };
    post.fxaa = !n;
    post.quad = new T.Mesh(new T.PlaneGeometry(2, 2), post.mats.compo);
    post.quad.frustumCulled = false;
    post.scene = new T.Scene();
    post.scene.add(post.quad);
    post.cam = new T.OrthographicCamera(-1, 1, 1, -1, 0, 1);
    post.pret = true;
  }

  /* compile les programmes du post-traitement tout de suite (pendant le chargement) */
  function compilerPost() {
    preparerPost();
    for (const m of Object.values(post.mats)) {
      post.quad.material = m;
      R.compile(post.scene, post.cam);
      const p = R.properties.get(m).currentProgram;
      if (p && p.getUniforms) p.getUniforms();
    }
  }

  function passe(m, cible) {
    post.passes++;
    post.quad.material = m;
    R.setRenderTarget(cible);
    R.render(post.scene, post.cam);
  }

  function ajusterTailles() {
    R.getDrawingBufferSize(post.taille);
    const w = Math.max(1, post.taille.x), h = Math.max(1, post.taille.y);
    if (post.rt.width === w && post.rt.height === h) return;
    post.rt.setSize(w, h);
    post.ao.setSize(Math.ceil(w / 2), Math.ceil(h / 2));
    post.b1.setSize(Math.ceil(w / 4), Math.ceil(h / 4));
    post.b2.setSize(Math.ceil(w / 4), Math.ceil(h / 4));
    post.ldr.setSize(w, h);
  }

  api.rendre = function (r, scene, cam) {
    R = r;
    const actif = niveau === 'haute' && reglages.post;
    if (!actif) {
      r.toneMappingExposure = exposition();
      return false;
    }
    preparerPost();
    ajusterTailles();
    const M = post.mats, nuit = MWD.ciel ? MWD.ciel().uniforms.uK.value.x : 0;
    const avant = R.getRenderTarget(), ar = R.info.autoReset;
    post.passes = 0;
    /* la scène, une seule fois, en couleurs linéaires étendues (three.js n'applique pas le tone mapping dans une cible) */
    R.setRenderTarget(post.rt);
    R.render(scene, cam);
    R.info.autoReset = false;   // les passes s'ajoutent aux compteurs de l'image (appels, triangles)
    const w = post.rt.width, h = post.rt.height;
    if (reglages.ao) {
      M.ao.uniforms.near.value = cam.near;
      M.ao.uniforms.far.value = cam.far;
      M.ao.uniforms.px.value.set(1 / w, 1 / h);
      M.ao.uniforms.rayon.value = 0.55 * h / (2 * Math.tan(cam.fov * Math.PI / 360));   // 0,55 m à l'écran, en pixels
      passe(M.ao, post.ao);
    }
    if (reglages.bloom) {
      M.seuil.uniforms.px.value.set(1 / w, 1 / h);
      M.seuil.uniforms.seuil.value = 6 - 4.8 * nuit;   // le jour, seuls les reflets du soleil ; la nuit, phares et lampes
      passe(M.seuil, post.b1);
      M.flou.uniforms.tSrc.value = post.b1.texture;
      M.flou.uniforms.dir.value.set(1 / post.b1.width, 0);
      passe(M.flou, post.b2);
      M.flou.uniforms.tSrc.value = post.b2.texture;
      M.flou.uniforms.dir.value.set(0, 1 / post.b1.height);
      passe(M.flou, post.b1);
      M.compo.uniforms.tBloom.value = post.b1.texture;
    }
    const U = M.compo.uniforms;
    U.px.value.set(1 / w, 1 / h);
    U.pxAO.value.set(1 / post.ao.width, 1 / post.ao.height);
    U.expo.value = exposition();
    U.forceAO.value = reglages.ao ? 0.55 : 0;
    U.forceBloom.value = reglages.bloom ? 0.15 + 0.6 * nuit : 0;
    if (reglages.fxaa && post.fxaa) {
      passe(M.compo, post.ldr);
      M.fxaa.uniforms.resolution.value.set(1 / w, 1 / h);
      passe(M.fxaa, avant);
    } else {
      passe(M.compo, avant);
    }
    R.info.autoReset = ar;
    return true;
  };

  /* ═══════════ Qualité, suivi image par image ═══════════ */
  let applique = '';
  api.qualite = function (lv) {
    niveau = lv === 'haute' || lv === 'moyenne' ? lv : 'basse';
    if (!renderer() || applique === niveau) return;   // la résolution dynamique rappelle setQuality sans changer de niveau
    applique = niveau;
    if (niveau !== 'basse') majEnv(true);
    convertir(MW.scene);
    if (niveau === 'haute' && reglages.post) compilerPost();
    if (niveau === 'basse') R.toneMappingExposure = 1;
  };

  let images = 0;
  MW.on('tick', () => {
    if (niveau === 'basse' || !renderer()) return;
    majEnv(false);
    suivreOrigines();
    /* voitures apparues depuis (clients, circulation de la concession, voiture du joueur après un changement) */
    if (++images % 30 === 0) convertir(MW.scene);
  });

  api.etat = () => ({ niveau, post: niveau === 'haute' && reglages.post && post.pret, env: !!api.env(), variantes: variantes.size,
    fxaa: !!post.fxaa, cleEnv: env.cle, passes: post.passes });
  return api;
})();
