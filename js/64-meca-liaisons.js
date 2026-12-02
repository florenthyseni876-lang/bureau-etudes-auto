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
  const MARGE_BORD = 1.6;       /* m entre le centre de la voiture arrêtée et le bord de la plate-forme (glissière) */

  /* Pour chaque point d'une voie, on se décale perpendiculairement vers l'EXTÉRIEUR de la chaussée (le côté où l'on s'éloigne de l'axe
     de la route) jusqu'au bas-côté. Le sens de la voiture se déduit du bas-côté : on roule à droite, donc le bas-côté est à droite du
     sens de marche. Même convention que les pannes de js/63 : out = vers l'extérieur, cap = (out.z, −out.x). */
  function sitesRegions() {
    if (typeof MWRN === 'undefined') return [];
    const liste = [];
    for (const voie of MWR.lanes) {
      if (voie.kind !== 'road' || !voie.edge || !CLASSES_AVEC_PANNES[voie.cls] || voie.region === 'centre') continue;
      for (let s = 25; s < voie.len - 25; s += PAS) {
        const p = voie.at(s);
        const route = MWRN.nearest(p.x, p.z, 0);
        if (!route || route.edge !== voie.edge) continue;
        const decalage = route.half - MARGE_BORD - Math.abs(route.o);
        if (decalage < 0.5) continue;
        /* perpendiculaire à la voie, du côté qui éloigne de l'axe */
        let out = { x: -p.tz, z: p.tx };
        const essai = MWRN.nearest(p.x + out.x * decalage, p.z + out.z * decalage, 2);
        if (!essai || Math.abs(essai.o) < Math.abs(route.o)) out = { x: -out.x, z: -out.z };
        liste.push({ x: p.x + out.x * decalage, z: p.z + out.z * decalage, ry: Math.atan2(out.z, -out.x), out });
      }
    }
    return liste;
  }

  if (typeof MWDEP !== 'undefined') MWDEP.addSites(sitesRegions);
})();
