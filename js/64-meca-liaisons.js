'use strict';
/* ───────────── Mode « Mécanicien » — LIAISONS entre la grande carte, la police et le dépannage ─────────────
   Ces trois parties ont été écrites séparément ; chacune prévoit un point d'accroche que ce fichier branche :

   · Limitations de vitesse (police, js/62) : la police lit MW.speedLimitAt(x, z) quand il existe. Dans le centre-ville on laisse la police
     appliquer sa propre table (30 / 50 / 70 selon la rue) ; ailleurs on prend la limitation de la route des régions (js/45r : autoroute 130,
     nationale 80, rue de village 50…) ou, hors route, celle de la région.
   · Pannes sur la route (dépannage, js/63) : en plus des rues du centre, un automobiliste peut tomber en panne sur le bas-côté des routes
     des régions (autoroute, nationales, départementales, rues de village) : MWDEP.addSites.

   Rien ici n'est sauvegardé. Si l'un des modules manque, la liaison correspondante est simplement ignorée. */
(() => {
  const regionsPresentes = typeof MWR !== 'undefined';
  if (!regionsPresentes) return;

  /* ── Limitations de vitesse lues par la police ── */
  MW.speedLimitAt = (x, z) => {
    const region = MWR.regionAt(x, z);
    if (region && region.id === 'centre') return null;       /* table des rues de js/62 */
    const surLaRoute = MWR.limitAt(x, z);
    if (surLaRoute) return surLaRoute;
    return region && region.limit ? region.limit : null;
  };

  /* ── Emplacements de panne sur le bas-côté des routes des régions ── */
  const CLASSES_AVEC_PANNES = { autoroute: true, nationale: true, dep: true, rue: true };
  const PAS = 90;               /* m entre deux emplacements possibles le long d'une voie */
  const MARGE_BORD = 1.2;       /* m entre le centre de la voiture arrêtée et le bord de la plate-forme */

  function sitesRegions() {
    if (typeof MWRN === 'undefined') return [];
    const liste = [];
    for (const voie of MWR.lanes) {
      if (voie.kind !== 'road' || !voie.edge || !CLASSES_AVEC_PANNES[voie.cls] || voie.region === 'centre') continue;
      for (let s = 25; s < voie.len - 25; s += PAS) {
        const p = voie.at(s);
        const route = MWRN.nearest(p.x, p.z, 0);
        if (!route || route.edge !== voie.edge) continue;
        /* à droite du sens de circulation (on roule à droite) : vecteur (−tz, tx) */
        const droite = { x: -p.tz, z: p.tx };
        const decalage = route.half - MARGE_BORD - Math.abs(route.o);
        if (decalage < 0.5) continue;
        liste.push({ x: p.x + droite.x * decalage, z: p.z + droite.z * decalage, ry: Math.atan2(p.tx, p.tz), out: droite });
      }
    }
    return liste;
  }

  if (typeof MWDEP !== 'undefined') MWDEP.addSites(sitesRegions);
})();
