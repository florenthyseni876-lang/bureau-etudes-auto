class_name CaractereVoitures
extends RefCounted
## Passe « caractère » (ajout Godot, au-delà de la version web) : retouches par modèle pour que les citadines et les
## compactes les plus courantes se reconnaissent au premier coup d'œil — dessin des optiques, calandre, toit de couleur
## contrastée, optiques sur deux étages, jonc chromé du vitrage, feux arrière. Toujours sans logo.
## Ces retouches s'appliquent après celles de carrosseries.json (fusion en profondeur pour lampe, calandre, prise).
##
## Clés propres à Godot :
##   toit_contraste : couleur du toit (« #rrggbb ») — C3, Captur, 2008
##   lampe.etage    : optiques sur deux étages, le feu de jour fin en haut, le phare `etage` m plus bas (C3)
##   lampe.clair    : optique à fond chromé et paraboles, sans feu de jour (avant 2010) ; sinon fond noir et lentilles
##   jonc_vitrage   : "bas" (jonc chromé sous les vitres) ou "tour" (tout autour), même sur les populaires
##   ceinture_montante : le bas des vitres remonte vers l'arrière (m, au bout de la vitre)

const RETOUCHES := {
	# Clio V : optiques fines et effilées qui pointent vers la calandre, jonc chromé sous les vitres
	"clio5": {"lampe": {"xi": 0.42, "xo": 0.985, "h": 0.068, "mont": 0.065, "tour": 0.28}, "jonc_vitrage": "bas", "ceinture_montante": 0.06},
	# Golf VII : optiques rectangulaires et horizontales, calandre fine dans leur prolongement
	"golf7": {"lampe": {"xi": 0.33, "h": 0.085, "mont": 0.0, "tour": 0.12}},
	# 308 II : optiques très fines et étirées sur l'aile, jonc chromé tout autour des vitres
	"p308": {"lampe": {"xi": 0.40, "xo": 0.985, "h": 0.058, "mont": 0.07, "tour": 0.27}, "jonc_vitrage": "tour"},
	# C3 II : feu de jour fin sous le capot, phares un étage plus bas, toit blanc, feux arrière dans les ailes
	"c3": {"lampe": {"etage": 0.09, "xi": 0.42, "xo": 0.95, "h": 0.07, "mont": 0.0, "tour": 0.08}, "toit_contraste": "#ececea", "queue": "enveloppe", "feuXi": 0.6, "ceinture_montante": 0.03},
	"captur2": {"toit_contraste": "#141518"},
	"p2008": {"toit_contraste": "#141518"},
	# 208 I : grandes optiques en amande qui remontent sur l'aile
	"p208": {"lampe": {"h": 0.09, "mont": 0.07, "tour": 0.3}},
	# Clio IV : optiques hautes en amande, calandre noire large et basse
	"clio4": {"lampe": {"xi": 0.36, "h": 0.105, "mont": 0.04, "tour": 0.22}, "calandre": {"w": 0.5, "h": 0.06}},
	# Sandero II : optiques hautes et droites, grande calandre chromée
	"sandero": {"lampe": {"h": 0.12, "mont": 0.015, "tour": 0.1}, "calandre": {"w": 0.5, "h": 0.1, "barres": 4, "cadre": true}},
	# Mégane III : optiques en boomerang très remontées
	"megane3": {"lampe": {"h": 0.09, "mont": 0.06, "tour": 0.3}},
	"corsa6": {"lampe": {"h": 0.07, "mont": 0.05, "tour": 0.22}},
	# optiques à fond clair et paraboles : modèles des années 1990 et 2000 (et utilitaires)
	"p206": {"lampe": {"clair": true, "h": 0.11, "tour": 0.24}},
	"golf4": {"lampe": {"clair": true}},
	"kangoo2": {"lampe": {"clair": true}},
	"partner2": {"lampe": {"clair": true}},
	"twingo2": {"lampe": {"clair": true}},
}

## Silhouettes des petites voitures (ajout Godot) : à taille égale, beaucoup de citadines du web ont le même profil.
## Mêmes clés que la table « silhouettes » de carrosseries.json, en parts de la longueur (u, depuis l'avant) ou de la hauteur :
##   uc, hb pied du pare-brise · uf, vf haut du pare-brise · crete point haut · ur, vr arrière du toit · ub, hd bas de la
##   lunette · hn nez · rb galbe de la lunette · custode longueur du panneau plein derrière la vitre · pill montants
const SILHOUETTES := {
	# Fiat 500 : bulle ronde, capot court et haut, toit qui culmine tôt puis plonge en arrondi
	"fiat500": {"hn": 0.59, "uc": 0.27, "hb": 0.68, "uf": 0.435, "vf": 0.955, "crete": 0.52, "ur": 0.79, "vr": 0.925, "ub": 0.985, "hd": 0.66, "rb": 0.6, "custode": 0.16},
	# C1 : museau très court, pare-brise avancé, toit plat jusqu'au hayon vertical, vitre arrière remontante
	"c1": {"hn": 0.52, "uc": 0.215, "hb": 0.65, "uf": 0.395, "vf": 0.965, "crete": 0.62, "ur": 0.89, "vr": 0.965, "ub": 0.975, "hd": 0.71, "rb": 0.5, "custode": 0.15, "ceinture_montante": 0.075, "pill": [0.51]},
	# Spring : petit baroudeur, capot haut et plat, ceinture haute, toit droit
	"spring": {"hn": 0.645, "uc": 0.27, "hb": 0.705, "uf": 0.43, "vf": 0.975, "crete": 0.58, "ur": 0.885, "vr": 0.965, "ub": 0.965, "hd": 0.72, "rb": 0.56, "custode": 0.21, "pill": [0.51]},
	# Twingo II : monocorps, capot dans le prolongement du pare-brise
	"twingo2": {"hn": 0.5, "uc": 0.2, "hb": 0.655, "uf": 0.41, "vf": 0.975, "crete": 0.6, "ur": 0.85, "vr": 0.95, "ub": 0.985, "hd": 0.66, "rb": 0.66, "custode": 0.12},
	# Yaris III : cabine avancée, ceinture en coin, arrière court et haut
	"yaris3": {"hn": 0.53, "uc": 0.235, "hb": 0.675, "uf": 0.42, "vf": 0.965, "crete": 0.56, "ur": 0.875, "vr": 0.935, "ub": 0.98, "hd": 0.72, "rb": 0.62, "ceinture_montante": 0.08, "custode": 0.2},
	# GR Yaris : trois portes, toit plongeant de coupé, vitre courte, hayon incliné
	"gryaris": {"hn": 0.57, "uc": 0.285, "hb": 0.68, "uf": 0.465, "vf": 0.985, "crete": 0.54, "ur": 0.8, "vr": 0.885, "ub": 0.965, "hd": 0.72, "rb": 0.42, "custode": 0.35, "ceinture_montante": 0.09},
	# Fiesta VII : toit en arc tendu, vitres en pointe vers l'arrière
	"fiesta7": {"hn": 0.565, "uc": 0.27, "hb": 0.645, "uf": 0.475, "vf": 0.965, "crete": 0.53, "ur": 0.82, "vr": 0.89, "ub": 0.968, "hd": 0.69, "rb": 0.5, "custode": 0.1, "ceinture_montante": 0.125},
	# Corsa F : longue et basse, capot plat, toit fuyant, lunette très inclinée
	"corsa6": {"hn": 0.575, "uc": 0.305, "hb": 0.655, "uf": 0.5, "vf": 0.985, "crete": 0.59, "ur": 0.81, "vr": 0.925, "ub": 0.955, "hd": 0.7, "rb": 0.26, "custode": 0.27},
	# Polo VI : lignes droites, toit long et plat, montant arrière large, hayon presque vertical
	"polo6": {"hn": 0.57, "uc": 0.29, "hb": 0.665, "uf": 0.455, "vf": 0.985, "crete": 0.58, "ur": 0.87, "vr": 0.96, "ub": 0.952, "hd": 0.7, "rb": 0.46, "custode": 0.35},
	# Fabia IV : presque un break, troisième vitre, porte-à-faux arrière long
	"fabia4": {"hn": 0.535, "uc": 0.305, "hb": 0.64, "uf": 0.47, "vf": 0.97, "crete": 0.62, "ur": 0.905, "vr": 0.95, "ub": 0.97, "hd": 0.665, "rb": 0.34, "custode": 0.08},
	# Golf IV : deux volumes anguleux, custode très épaisse, vitres basses
	"golf4": {"hn": 0.53, "uc": 0.3, "hb": 0.64, "uf": 0.455, "vf": 0.985, "crete": 0.55, "ur": 0.865, "vr": 0.955, "ub": 0.945, "hd": 0.67, "rb": 0.4, "custode": 0.53},
	# 206 : capot plongeant, pare-brise couché, arrière tombant
	"p206": {"hn": 0.48, "uc": 0.265, "hb": 0.64, "uf": 0.475, "vf": 0.96, "crete": 0.58, "ur": 0.81, "vr": 0.9, "ub": 0.955, "hd": 0.67, "rb": 0.48, "custode": 0.31},
	# Zoe II : goutte d'eau haute, capot très court, ceinture haute
	"zoe": {"hn": 0.55, "uc": 0.24, "hb": 0.7, "uf": 0.435, "vf": 0.955, "crete": 0.57, "ur": 0.83, "vr": 0.925, "ub": 0.975, "hd": 0.72, "rb": 0.5, "custode": 0.19, "ceinture_montante": 0.05},
	# e-208 : capot long et haut, cabine reculée, toit bas à l'arrière
	"e208": {"hn": 0.615, "uc": 0.335, "hb": 0.69, "uf": 0.5, "vf": 0.975, "crete": 0.6, "ur": 0.835, "vr": 0.905, "ub": 0.968, "hd": 0.71, "rb": 0.46, "custode": 0.21, "ceinture_montante": 0.045},
	# 208 I : nez court, pavillon arqué, vitre arrière qui remonte
	"p208": {"hn": 0.54, "uc": 0.25, "uf": 0.45, "vf": 0.965, "crete": 0.56, "ur": 0.855, "vr": 0.935, "ub": 0.972, "hd": 0.68, "rb": 0.56, "custode": 0.24, "ceinture_montante": 0.05},
	# C3 II : pare-brise remontant loin dans le toit, dos rond
	"c3": {"hn": 0.585, "uc": 0.27, "hb": 0.655, "uf": 0.52, "vf": 0.985, "crete": 0.65, "ur": 0.875, "vr": 0.955, "ub": 0.985, "hd": 0.67, "rb": 0.68, "custode": 0.12},
	# Sandero II : haute et droite, grandes vitres, toit horizontal
	"sandero": {"hn": 0.58, "uc": 0.28, "hb": 0.645, "uf": 0.445, "vf": 0.98, "crete": 0.6, "ur": 0.885, "vr": 0.97, "ub": 0.968, "hd": 0.66, "rb": 0.6, "custode": 0.15},
	# Clio IV : épaules hautes, custode pleine, lunette courte et inclinée
	"clio4": {"hn": 0.55, "uc": 0.27, "hb": 0.675, "uf": 0.44, "vf": 0.965, "crete": 0.57, "ur": 0.805, "vr": 0.925, "ub": 0.952, "hd": 0.72, "rb": 0.3, "custode": 0.35, "ceinture_montante": 0.03},
	# Clio V : plus basse et plus longue de capot, vitres fines
	"clio5": {"hn": 0.53, "uc": 0.3, "hb": 0.665, "uf": 0.485, "vf": 0.98, "crete": 0.61, "ur": 0.845, "vr": 0.935, "ub": 0.962, "hd": 0.685, "rb": 0.32, "custode": 0.23},
}

const PROFONDES := ["lampe", "calandre", "prise"]


## Fusionne les retouches d'un modèle dans ses paramètres de forme.
static func appliquer(f: Dictionary, id: String) -> void:
	if SILHOUETTES.has(id):
		f.merge(SILHOUETTES[id], true)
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
