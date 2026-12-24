class_name CaractereVoitures
extends RefCounted
## Passe « caractère » (ajout Godot, au-delà de la version web) : retouches par modèle pour que les citadines et les
## compactes les plus courantes se reconnaissent au premier coup d'œil — dessin des optiques, calandre, toit de couleur
## contrastée, optiques sur deux étages, jonc chromé du vitrage, feux arrière. Toujours sans logo.
## Ces retouches s'appliquent après celles de carrosseries.json (fusion en profondeur pour lampe, calandre, prise).
##
## Clés propres à Godot :
##   toit_contraste : couleur du toit (« #rrggbb ») — Galet, Escale, 28 Cross
##   lampe.clair    : optique à fond chromé et paraboles, sans feu de jour (avant 2010) ; sinon fond noir et lentilles
##   jonc_vitrage   : "bas" (jonc chromé sous les vitres) ou "tour" (tout autour), même sur les populaires
##   ceinture_montante : le bas des vitres remonte vers l'arrière (m, au bout de la vitre)

const RETOUCHES := {
	# Thalie V : optiques fines et effilées qui pointent vers la calandre, jonc chromé sous les vitres
	"clio5": {"lampe": {"xi": 0.42, "xo": 0.985, "h": 0.068, "mont": 0.065, "tour": 0.28}, "jonc_vitrage": "bas", "ceinture_montante": 0.06},
	# Noroît VII : optiques rectangulaires et horizontales, calandre fine dans leur prolongement
	"golf7": {"lampe": {"xi": 0.33, "h": 0.085, "mont": 0.0, "tour": 0.12}},
	# 38 II : optiques très fines et étirées sur l'aile, jonc chromé tout autour des vitres
	"p308": {"lampe": {"xi": 0.40, "xo": 0.985, "h": 0.058, "mont": 0.07, "tour": 0.27}, "jonc_vitrage": "tour"},
	# Galet II : optiques arrondies, toit blanc, feux arrière dans les ailes
	"c3": {"visage": "std", "airbump": false, "lampe": {"xi": 0.4, "xo": 0.95, "h": 0.105, "mont": 0.02, "tour": 0.12}, "toit_contraste": "#ececea", "queue": "enveloppe", "feuXi": 0.6, "ceinture_montante": 0.03},
	"captur2": {"toit_contraste": "#141518"},
	"p2008": {"toit_contraste": "#141518"},
	# 28 I : grandes optiques en amande qui remontent sur l'aile
	"p208": {"lampe": {"h": 0.09, "mont": 0.07, "tour": 0.3}},
	# Thalie IV : optiques hautes en amande, calandre noire large et basse
	"clio4": {"lampe": {"xi": 0.36, "h": 0.105, "mont": 0.04, "tour": 0.22}, "calandre": {"w": 0.5, "h": 0.06}},
	# Dunara II : optiques hautes et droites, grande calandre chromée
	"sandero": {"lampe": {"h": 0.12, "mont": 0.015, "tour": 0.1}, "calandre": {"w": 0.5, "h": 0.1, "barres": 4, "cadre": true}},
	# Morgane III : optiques en boomerang très remontées
	"megane3": {"lampe": {"h": 0.09, "mont": 0.06, "tour": 0.3}},
	"a6c8": {"hn": 0.59},
	"jogger": {"ub": 0.972},
	"corsa6": {"lampe": {"h": 0.07, "mont": 0.05, "tour": 0.22}},
	# optiques à fond clair et paraboles : modèles des années 1990 et 2000 (et utilitaires)
	"p206": {"lampe": {"clair": true, "h": 0.11, "tour": 0.24}},
	"golf4": {"lampe": {"clair": true}},
	"kangoo2": {"lampe": {"clair": true}},
	"partner2": {"lampe": {"clair": true}},
	"twingo2": {"sourire": 0.0, "lampe": {"clair": true}},
}

## Silhouettes des petites voitures (ajout Godot) : à taille égale, beaucoup de citadines du web ont le même profil.
## Mêmes clés que la table « silhouettes » de carrosseries.json, en parts de la longueur (u, depuis l'avant) ou de la hauteur :
##   uc, hb pied du pare-brise · uf, vf haut du pare-brise · crete point haut · ur, vr arrière du toit · ub, hd bas de la
##   lunette · hn nez · rb galbe de la lunette · custode longueur du panneau plein derrière la vitre · pill montants
const SILHOUETTES := {
	# Piccola : bulle ronde, capot court et haut, toit qui culmine tôt puis plonge en arrondi
	"fiat500": {"hn": 0.59, "uc": 0.27, "hb": 0.68, "uf": 0.435, "vf": 0.955, "crete": 0.52, "ur": 0.79, "vr": 0.925, "ub": 0.985, "hd": 0.66, "rb": 0.6, "custode": 0.16},
	# Puce : museau très court, pare-brise avancé, toit plat jusqu'au hayon vertical, vitre arrière remontante
	"c1": {"hn": 0.52, "uc": 0.215, "hb": 0.65, "uf": 0.395, "vf": 0.965, "crete": 0.62, "ur": 0.89, "vr": 0.965, "ub": 0.975, "hd": 0.71, "rb": 0.5, "custode": 0.15, "ceinture_montante": 0.075, "pill": [0.51]},
	# Spring : petit baroudeur, capot haut et plat, ceinture haute, toit droit
	"spring": {"hn": 0.645, "uc": 0.27, "hb": 0.705, "uf": 0.43, "vf": 0.975, "crete": 0.58, "ur": 0.885, "vr": 0.965, "ub": 0.965, "hd": 0.72, "rb": 0.56, "custode": 0.21, "pill": [0.51]},
	# Rumba II : monocorps, capot dans le prolongement du pare-brise
	"twingo2": {"hn": 0.5, "uc": 0.2, "hb": 0.655, "uf": 0.41, "vf": 0.975, "crete": 0.6, "ur": 0.85, "vr": 0.95, "ub": 0.985, "hd": 0.66, "rb": 0.66, "custode": 0.12},
	# Hana III : cabine avancée, ceinture en coin, arrière court et haut
	"yaris3": {"hn": 0.53, "uc": 0.235, "hb": 0.675, "uf": 0.42, "vf": 0.965, "crete": 0.56, "ur": 0.875, "vr": 0.935, "ub": 0.98, "hd": 0.72, "rb": 0.62, "ceinture_montante": 0.08, "custode": 0.2},
	# Hana Rallye : trois portes, toit plongeant de coupé, vitre courte, hayon incliné
	"gryaris": {"hn": 0.57, "uc": 0.285, "hb": 0.68, "uf": 0.465, "vf": 0.985, "crete": 0.54, "ur": 0.8, "vr": 0.885, "ub": 0.965, "hd": 0.72, "rb": 0.42, "custode": 0.35, "ceinture_montante": 0.09},
	# Feria VII : toit en arc tendu, vitres en pointe vers l'arrière
	"fiesta7": {"hn": 0.565, "uc": 0.27, "hb": 0.645, "uf": 0.475, "vf": 0.965, "crete": 0.53, "ur": 0.82, "vr": 0.89, "ub": 0.968, "hd": 0.69, "rb": 0.5, "custode": 0.1, "ceinture_montante": 0.125},
	# Sprinta F : longue et basse, capot plat, toit fuyant, lunette très inclinée
	"corsa6": {"hn": 0.575, "uc": 0.305, "hb": 0.655, "uf": 0.5, "vf": 0.985, "crete": 0.59, "ur": 0.81, "vr": 0.925, "ub": 0.955, "hd": 0.7, "rb": 0.26, "custode": 0.27},
	# Brise VI : lignes droites, toit long et plat, montant arrière large, hayon presque vertical
	"polo6": {"hn": 0.57, "uc": 0.29, "hb": 0.665, "uf": 0.455, "vf": 0.985, "crete": 0.58, "ur": 0.87, "vr": 0.96, "ub": 0.952, "hd": 0.7, "rb": 0.46, "custode": 0.35},
	# Claudia IV : presque un break, troisième vitre, porte-à-faux arrière long
	"fabia4": {"hn": 0.535, "uc": 0.305, "hb": 0.64, "uf": 0.47, "vf": 0.97, "crete": 0.62, "ur": 0.905, "vr": 0.95, "ub": 0.97, "hd": 0.665, "rb": 0.34, "custode": 0.08},
	# Noroît IV : deux volumes anguleux, custode très épaisse, vitres basses
	"golf4": {"hn": 0.53, "uc": 0.3, "hb": 0.64, "uf": 0.455, "vf": 0.985, "crete": 0.55, "ur": 0.865, "vr": 0.955, "ub": 0.945, "hd": 0.67, "rb": 0.4, "custode": 0.53},
	# 26 : capot plongeant, pare-brise couché, arrière tombant
	"p206": {"hn": 0.48, "uc": 0.265, "hb": 0.64, "uf": 0.475, "vf": 0.96, "crete": 0.58, "ur": 0.81, "vr": 0.9, "ub": 0.955, "hd": 0.67, "rb": 0.48, "custode": 0.31},
	# Éva II : goutte d'eau haute, capot très court, ceinture haute
	"zoe": {"hn": 0.55, "uc": 0.24, "hb": 0.7, "uf": 0.435, "vf": 0.955, "crete": 0.57, "ur": 0.83, "vr": 0.925, "ub": 0.975, "hd": 0.72, "rb": 0.5, "custode": 0.19, "ceinture_montante": 0.05},
	# 28 Électrique : capot long et haut, cabine reculée, toit bas à l'arrière
	"e208": {"hn": 0.615, "uc": 0.335, "hb": 0.69, "uf": 0.5, "vf": 0.975, "crete": 0.6, "ur": 0.835, "vr": 0.905, "ub": 0.968, "hd": 0.71, "rb": 0.46, "custode": 0.21, "ceinture_montante": 0.045},
	# 28 I : nez court, pavillon arqué, vitre arrière qui remonte
	"p208": {"hn": 0.54, "uc": 0.25, "uf": 0.45, "vf": 0.965, "crete": 0.56, "ur": 0.855, "vr": 0.935, "ub": 0.972, "hd": 0.68, "rb": 0.56, "custode": 0.24, "ceinture_montante": 0.05},
	# Galet II : optiques arrondies, toit blanc, feux arrière dans les ailes
	"c3": {"hn": 0.585, "uc": 0.27, "hb": 0.655, "uf": 0.52, "vf": 0.985, "crete": 0.65, "ur": 0.875, "vr": 0.955, "ub": 0.985, "hd": 0.67, "rb": 0.68, "custode": 0.12},
	# Dunara II : haute et droite, grandes vitres, toit horizontal
	"sandero": {"hn": 0.58, "uc": 0.28, "hb": 0.645, "uf": 0.445, "vf": 0.98, "crete": 0.6, "ur": 0.885, "vr": 0.97, "ub": 0.968, "hd": 0.66, "rb": 0.6, "custode": 0.15},
	# Thalie IV : épaules hautes, custode pleine, lunette courte et inclinée
	"clio4": {"hn": 0.55, "uc": 0.27, "hb": 0.675, "uf": 0.44, "vf": 0.965, "crete": 0.57, "ur": 0.805, "vr": 0.925, "ub": 0.952, "hd": 0.72, "rb": 0.3, "custode": 0.35, "ceinture_montante": 0.03},
	# Thalie V : plus basse et plus longue de capot, vitres fines
	"clio5": {"hn": 0.53, "uc": 0.3, "hb": 0.665, "uf": 0.485, "vf": 0.98, "crete": 0.61, "ur": 0.845, "vr": 0.935, "ub": 0.962, "hd": 0.685, "rb": 0.32, "custode": 0.23},
}

## Volumes par catégorie : proportions (mêmes clés que SILHOUETTES) et reliefs.
##   pare_chocs : [avancée avant, hauteur au-dessus du bas de caisse, avancée arrière, hauteur] (m) · aile : [largeur, relief] (m)
##   pli : arête du flanc (m) · nervure : pli du capot (m) · protege : haut du bas de caisse noir (m)
## Pour l'instant, cinq modèles témoins seulement (un par catégorie).
const VOLUMES := {
	# citadine : courte et haute, capot court qui plonge, hayon presque droit
	"clio4": {"uc": 0.225, "hb": 0.665, "hn": 0.575, "capot": 1.15, "uf": 0.4, "vf": 0.962, "crete": 0.5, "ur": 0.875, "vr": 0.928, "ub": 0.966, "hd": 0.735, "hq": 0.71,
		"rb": 0.5, "roofW": 0.76, "cintre": 0.075, "custode": 0.2, "vitre_ar": 0.75, "ceinture_montante": 0.13, "ceinture_galbe": 1.5, "pill": [0.52], "eF": 0.46, "nF": 2.25, "eR": 0.24,
		"pare_chocs": [0.045, 0.42, 0.05, 0.42], "aile": [0.05, 0.016], "pli": 0.012, "pli_monte": 0.1, "epaule": 0.12, "creux": 0.03, "nervure": 0.02, "ailes": 0.045, "becquet": 0.12,
		"feux_ar": [0.66, 0.06, 0.08, -0.16, -0.1], "plaque_basse": true, "poigneesAr": false},
	# compacte : deux volumes nets, montant arrière épais
	"golf4": {"uc": 0.275, "hb": 0.645, "hn": 0.545, "capot": 1.8, "uf": 0.415, "vf": 0.968, "crete": 0.57, "ur": 0.915, "vr": 0.955, "ub": 0.962, "hd": 0.675, "hq": 0.665,
		"rb": 0.5, "roofW": 0.86, "custode": 0.55, "eF": 0.26, "eR": 0.18, "bombeToit": 0.045, "pare_chocs": [0.05, 0.4, 0.055, 0.34], "aile": [0.045, 0.012], "pli": 0.006, "nervure": 0.016, "ailes": 0.018},
	# berline : trois volumes, capot long et malle détachée
	"c220d": {"uc": 0.325, "hb": 0.65, "hn": 0.575, "capot": 2.0, "uf": 0.462, "vf": 0.965, "crete": 0.57, "ur": 0.685, "vr": 0.935, "ub": 0.838, "hd": 0.7, "hq": 0.695,
		"rb": 0.42, "roofW": 0.83, "custode": 0.14, "pill": [0.52], "eF": 0.3, "eR": 0.2, "pare_chocs": [0.045, 0.42, 0.05, 0.36], "aile": [0.05, 0.013], "pli": 0.01, "nervure": 0.02, "ailes": 0.022},
	# SUV : haut sur roues, capot haut et plat, bas de caisse et ailes protégés
	"p3008": {"uc": 0.285, "hb": 0.715, "hn": 0.69, "capot": 3.0, "uf": 0.41, "vf": 0.97, "crete": 0.52, "ur": 0.9, "vr": 0.94, "ub": 0.955, "hd": 0.74, "hq": 0.725,
		"rb": 0.5, "roofW": 0.77, "cintre": 0.065, "custode": 0.2, "vitre_ar": 2.2, "ceinture_montante": 0.06, "ceinture_galbe": 3.0, "pill": [0.52, 0.77], "eF": 0.3, "nF": 2.8, "eR": 0.18,
		"pare_chocs": [0.05, 0.46, 0.06, 0.4], "aile": [0.085, 0.02], "pli": 0.012, "pli_monte": 0.05, "epaule": 0.14, "creux": 0.035, "nervure": 0.03, "ailes": 0.045, "protege": 0.26, "becquet": 0.15,
		"feux_ar": [0.42, 0.045, 0.06, -0.06, -0.035]},
	# ludospace : cube vitré, capot très court, arrière vertical
	"kangoo2": {"uc": 0.19, "hb": 0.59, "hn": 0.545, "capot": 1.2, "uf": 0.315, "vf": 0.982, "crete": 0.5, "ur": 0.935, "vr": 0.982, "ub": 0.963, "hd": 0.6, "hq": 0.585,
		"rb": 0.5, "roofW": 0.92, "cintre": 0.025, "arete": 0.06, "eF": 0.26, "eR": 0.1, "pare_chocs": [0.045, 0.4, 0.05, 0.32], "aile": [0.05, 0.013], "pli": 0.005, "nervure": 0.014, "ailes": 0.014},
	# moteur central : capot et ailes d'une seule nappe au-dessus des grandes roues, cabine avancée
	"huracan": {"uc": 0.285, "hb": 0.68, "hn": 0.6, "capot": 2.3, "uf": 0.5, "vf": 0.985, "crete": 0.54, "ur": 0.62, "vr": 0.96, "ub": 0.73, "hd": 0.695, "hq": 0.68,
		"rb": 0.4, "eF": 0.4, "eR": 0.2, "pare_chocs": [0.03, 0.3, 0.05, 0.3], "aile": [0.05, 0.014], "pli": 0.008, "nervure": 0.016, "ailes": 0.03},
}

const PROFONDES := ["lampe", "calandre", "prise"]


## Fusionne les retouches d'un modèle dans ses paramètres de forme.
static func appliquer(f: Dictionary, id: String) -> void:
	if SILHOUETTES.has(id):
		f.merge(SILHOUETTES[id], true)
		f["toit_en_arc"] = true
	if VOLUMES.has(id):
		f.merge(VOLUMES[id], true)
		f["toit_en_arc"] = true
	var r: Dictionary = RETOUCHES.get(id, {})
	for k: String in r:
		if PROFONDES.has(k) and f.get(k) is Dictionary:
			var d: Dictionary = (f[k] as Dictionary).duplicate()
			d.merge(r[k], true)
			f[k] = d
		else:
			f[k] = r[k]


## Toit de couleur contrastée : panneau posé sur le toit (entre le haut du pare-brise et le haut de la lunette).
static func toit(S: FormeCaisse) -> GeoVoiture:
	var za := S.zRf - 0.02
	var zb := S.zRr + 0.02
	var fn := func(s: float, t: float) -> Vector3:
		var z := lerpf(za, zb, s)
		var g := S.gz(z)
		# jusqu'au bord du toit : la partie extérieure suit l'arrondi d'arête (le toit contrasté se voit de côté)
		var x := (g.wt + 0.004) * (2.0 * t - 1.0)
		var y := S.dessus_y(g, x) + 0.005
		return Vector3(x, y, z)
	return GeoVoiture.nappe(24, 20, fn, Vector3.UP)
