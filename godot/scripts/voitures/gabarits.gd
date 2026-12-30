class_name GabaritsVoiture
extends RefCounted
## Formes des 66 modèles : un gabarit par catégorie, puis les écarts propres à chaque modèle (toit, ceinture, custode, arrière).
## Les dimensions (longueur, largeur, hauteur, empattement, pneus) viennent du catalogue ; les formes sont inventées.
##
## Profil, en parts de la longueur (u, depuis l'avant) ou de la hauteur :
##   uc, hb pied du pare-brise · hn nez · capot courbe du capot (1 : droit et plongeant, 3 : plat) · uf, vf haut du pare-brise ·
##   crete point haut · ur, vr arrière du toit · ub, hd pied de lunette · hq bout de la malle · rb galbe de la lunette
## Vitres latérales : ceinture_montante (m) et ceinture_galbe (exposant) · custode : fin de la vitre derrière l'arrière du toit (m) ·
##   vitre_ar : pente du bord arrière (0,6 : pointe ; 3 : presque droit) · pill : montants
## Volumes : roofW largeur du toit · cintre rentré du flanc haut · ailes : portes plus étroites que les ailes · creux des portes (m) ·
##   pli, pli_monte arête du flanc (m) · epaule sa distance à la ceinture (m) · nervure plis du capot (m) · eF, nF, eR arrondis des bouts
##   dos : poupe qui descend d'un trait (exposant) · fuite : relevé du bas arrière (m) · ailes_hautes au-dessus du capot (m)
##   bas_face : large | basse | fine | simple | sport (VisageVoiture.prise_d_air) · vitres_avant_seules, tole_arriere : utilitaire tôlé
##   pare_chocs [avancée avant, hauteur, avancée arrière, hauteur] (m) · aile [largeur, relief] (m) · becquet (m)
## Arrière et protections : feux_ar [bord intérieur, puis hauteurs haut-hayon, haut-aile, bas-aile, bas-hayon] · plaque_basse (dans le
##   pare-chocs) · ailes_noires · protege (haut du bas de caisse noir, m)

const CATEGORIES := {
	# courte et haute, capot court qui plonge, pare-brise avancé, vitres en pointe
	"citadine": {"uc": 0.225, "hb": 0.665, "hn": 0.575, "capot": 1.15, "uf": 0.4, "vf": 0.962, "crete": 0.5, "ur": 0.875, "vr": 0.928, "ub": 0.966, "hd": 0.735, "hq": 0.71,
		"rb": 0.5, "roofW": 0.76, "cintre": 0.075, "custode": 0.2, "vitre_ar": 0.75, "ceinture_montante": 0.13, "ceinture_galbe": 1.5, "pill": [0.52], "eF": 0.46, "nF": 2.25, "eR": 0.24, "nR": 3.2,
		"pare_chocs": [0.045, 0.42, 0.05, 0.42], "aile": [0.05, 0.016], "pli": 0.012, "pli_monte": 0.1, "epaule": 0.12, "creux": 0.03, "nervure": 0.02, "ailes": 0.045, "becquet": 0.12,
		"feux_ar": [0.66, 0.06, 0.08, -0.16, -0.1], "plaque_basse": true},
	# très courte, presque une bulle : roues aux coins, vitres hautes
	"mini": {"uc": 0.215, "hb": 0.65, "hn": 0.58, "capot": 1.3, "uf": 0.385, "vf": 0.965, "crete": 0.52, "ur": 0.9, "vr": 0.95, "ub": 0.97, "hd": 0.71, "hq": 0.7,
		"rb": 0.5, "roofW": 0.8, "cintre": 0.06, "arete": 0.05, "custode": 0.14, "vitre_ar": 1.5, "ceinture_montante": 0.05, "ceinture_galbe": 2.0, "pill": [], "eF": 0.42, "nF": 2.2, "eR": 0.22, "nR": 2.6,
		"pare_chocs": [0.04, 0.4, 0.04, 0.38], "aile": [0.045, 0.014], "pli": 0.006, "pli_monte": 0.03, "epaule": 0.11, "creux": 0.018, "nervure": 0.012, "ailes": 0.03, "becquet": 0.07,
		"feux_ar": [0.72, 0.05, 0.06, -0.14, -0.12], "plaque_basse": false},
	# deux volumes posés, montant arrière épais
	"compacte": {"uc": 0.272, "hb": 0.65, "hn": 0.565, "capot": 1.9, "uf": 0.43, "vf": 0.968, "crete": 0.53, "ur": 0.885, "vr": 0.938, "ub": 0.96, "hd": 0.7, "hq": 0.685,
		"rb": 0.5, "roofW": 0.77, "cintre": 0.07, "custode": 0.4, "vitre_ar": 1.2, "ceinture_montante": 0.06, "ceinture_galbe": 2.0, "pill": [0.51], "eF": 0.36, "nF": 2.5, "eR": 0.2, "nR": 3.4,
		"pare_chocs": [0.045, 0.42, 0.05, 0.38], "aile": [0.05, 0.014], "pli": 0.01, "pli_monte": 0.05, "epaule": 0.12, "creux": 0.026, "nervure": 0.018, "ailes": 0.036, "becquet": 0.1,
		"feux_ar": [0.5, 0.05, 0.06, -0.09, -0.07], "plaque_basse": false},
	# trois volumes, arc de toit continu jusqu'à la malle
	"berline": {"uc": 0.312, "hb": 0.648, "hn": 0.575, "capot": 2.1, "uf": 0.452, "vf": 0.952, "crete": 0.555, "ur": 0.722, "vr": 0.925, "ub": 0.872, "hd": 0.705, "hq": 0.71,
		"rb": 0.42, "roofW": 0.75, "cintre": 0.075, "custode": -0.12, "vitre_ar": 0.8, "ceinture_montante": 0.03, "ceinture_galbe": 2.0, "pill": [0.53], "eF": 0.38, "nF": 2.5, "eR": 0.24, "nR": 3.2,
		"pare_chocs": [0.045, 0.42, 0.05, 0.38], "aile": [0.05, 0.013], "pli": 0.012, "pli_monte": 0.05, "epaule": 0.12, "creux": 0.028, "nervure": 0.022, "ailes": 0.034, "becquet": 0.0,
		"feux_ar": [0.5, 0.03, 0.04, -0.08, -0.06], "plaque_basse": false},
	# toit long, troisième vitre, hayon incliné
	"break": {"uc": 0.31, "hb": 0.645, "hn": 0.57, "capot": 2.1, "uf": 0.45, "vf": 0.96, "crete": 0.55, "ur": 0.915, "vr": 0.94, "ub": 0.968, "hd": 0.7, "hq": 0.69,
		"rb": 0.5, "roofW": 0.77, "cintre": 0.07, "custode": 0.16, "vitre_ar": 1.4, "ceinture_montante": 0.04, "ceinture_galbe": 2.0, "pill": [0.53, 0.78], "eF": 0.38, "nF": 2.5, "eR": 0.2, "nR": 3.4,
		"pare_chocs": [0.045, 0.42, 0.05, 0.38], "aile": [0.05, 0.013], "pli": 0.012, "pli_monte": 0.04, "epaule": 0.12, "creux": 0.028, "nervure": 0.02, "ailes": 0.034, "becquet": 0.14,
		"feux_ar": [0.52, 0.05, 0.06, -0.08, -0.05], "plaque_basse": false},
	# haut sur roues, deux tiers de tôle, capot haut et plat
	"suv": {"uc": 0.285, "hb": 0.715, "hn": 0.69, "capot": 3.0, "uf": 0.41, "vf": 0.97, "crete": 0.52, "ur": 0.9, "vr": 0.94, "ub": 0.955, "hd": 0.74, "hq": 0.725,
		"rb": 0.5, "roofW": 0.77, "cintre": 0.065, "custode": 0.2, "vitre_ar": 2.2, "ceinture_montante": 0.06, "ceinture_galbe": 3.0, "pill": [0.52, 0.77], "eF": 0.3, "nF": 2.8, "eR": 0.18, "nR": 3.4,
		"pare_chocs": [0.05, 0.46, 0.06, 0.4], "aile": [0.07, 0.018], "pli": 0.012, "pli_monte": 0.05, "epaule": 0.14, "creux": 0.035, "nervure": 0.03, "ailes": 0.045, "protege": 0.2, "becquet": 0.15,
		"feux_ar": [0.42, 0.045, 0.06, -0.06, -0.035], "plaque_basse": false},
	# tout-terrain : caisse droite, capot horizontal, vitres droites, protections partout
	"4x4": {"uc": 0.29, "hb": 0.69, "hn": 0.69, "capot": 4.0, "uf": 0.395, "vf": 0.98, "crete": 0.55, "ur": 0.925, "vr": 0.965, "ub": 0.962, "hd": 0.715, "hq": 0.705,
		"rb": 0.5, "roofW": 0.83, "cintre": 0.045, "custode": 0.18, "vitre_ar": 3.2, "ceinture_montante": 0.05, "ceinture_galbe": 6.0, "pill": [0.52, 0.77], "eF": 0.24, "nF": 3.2, "eR": 0.15, "nR": 4.0,
		"pare_chocs": [0.07, 0.42, 0.07, 0.36], "attaque": 0.12, "aile": [0.09, 0.024], "pli": 0.006, "pli_monte": 0.0, "epaule": 0.13, "creux": 0.022, "nervure": 0.034, "ailes": 0.05, "protege": 0.27, "ailes_noires": true, "becquet": 0.06,
		"feux_ar": [0.74, 0.04, 0.05, -0.17, -0.15], "plaque_basse": false},
	# cube vitré, capot très court, arrière vertical
	"ludospace": {"uc": 0.185, "hb": 0.585, "hn": 0.54, "capot": 1.2, "uf": 0.32, "vf": 0.975, "crete": 0.5, "ur": 0.94, "vr": 0.975, "ub": 0.963, "hd": 0.61, "hq": 0.595,
		"rb": 0.5, "roofW": 0.88, "cintre": 0.035, "arete": 0.06, "custode": 0.12, "vitre_ar": 3.0, "ceinture_montante": 0.06, "ceinture_galbe": 5.0, "pill": [0.5, 0.76], "eF": 0.32, "nF": 2.7, "eR": 0.12, "nR": 4.0,
		"pare_chocs": [0.045, 0.42, 0.05, 0.34], "aile": [0.055, 0.015], "pli": 0.007, "pli_monte": 0.02, "epaule": 0.12, "creux": 0.022, "nervure": 0.016, "ailes": 0.03, "protege": 0.15, "becquet": 0.08, "plaque_basse": false},
	# utilitaire : nez en coin, pare-brise dans le prolongement du capot, flancs pleins
	"fourgon": {"uc": 0.135, "hb": 0.575, "hn": 0.53, "capot": 1.0, "uf": 0.245, "vf": 0.972, "crete": 0.6, "ur": 0.948, "vr": 0.985, "ub": 0.966, "hd": 0.6, "hq": 0.59,
		"rb": 0.5, "roofW": 0.91, "cintre": 0.025, "arete": 0.07, "custode": 0.1, "vitre_ar": 5.0, "ceinture_montante": 0.0, "ceinture_galbe": 2.0, "pill": [0.36], "vitres_avant_seules": true, "tole_arriere": true, "eF": 0.26, "nF": 3.0, "eR": 0.1, "nR": 4.5,
		"pare_chocs": [0.05, 0.42, 0.06, 0.3], "aile": [0.05, 0.014], "pli": 0.005, "pli_monte": 0.0, "epaule": 0.14, "creux": 0.018, "nervure": 0.01, "ailes": 0.02, "protege": 0.17, "becquet": 0.0, "plaque_basse": false, "bas_face": "simple"},
	# familiale haute : capot dans la ligne du pare-brise, trois vitres, toit long
	"monospace": {"uc": 0.225, "hb": 0.62, "hn": 0.56, "capot": 1.3, "uf": 0.385, "vf": 0.965, "crete": 0.52, "ur": 0.925, "vr": 0.945, "ub": 0.968, "hd": 0.665, "hq": 0.655,
		"rb": 0.5, "roofW": 0.82, "cintre": 0.05, "arete": 0.045, "custode": 0.12, "vitre_ar": 2.0, "ceinture_montante": 0.05, "ceinture_galbe": 2.5, "pill": [0.5, 0.77], "eF": 0.36, "nF": 2.5, "eR": 0.17, "nR": 3.6,
		"pare_chocs": [0.045, 0.42, 0.05, 0.38], "aile": [0.06, 0.016], "pli": 0.008, "pli_monte": 0.03, "epaule": 0.12, "creux": 0.026, "nervure": 0.018, "ailes": 0.034, "protege": 0.17, "becquet": 0.1,
		"feux_ar": [0.74, 0.05, 0.06, -0.2, -0.17], "plaque_basse": false},
	# basse et large, long capot, cabine reculée, toit fuyant
	"coupe": {"uc": 0.35, "hb": 0.665, "hn": 0.61, "capot": 2.4, "uf": 0.5, "vf": 0.97, "crete": 0.58, "ur": 0.725, "vr": 0.93, "ub": 0.9, "hd": 0.72, "hq": 0.72,
		"rb": 0.42, "roofW": 0.72, "cintre": 0.085, "custode": -0.06, "vitre_ar": 0.7, "ceinture_montante": 0.03, "ceinture_galbe": 2.0, "pill": [], "eF": 0.42, "nF": 2.4, "eR": 0.24, "nR": 3.0,
		"pare_chocs": [0.035, 0.36, 0.05, 0.36], "aile": [0.055, 0.016], "pli": 0.012, "pli_monte": 0.04, "epaule": 0.1, "creux": 0.034, "nervure": 0.028, "ailes": 0.05, "becquet": 0.0,
		"feux_ar": [0.5, 0.02, 0.03, -0.08, -0.06], "plaque_basse": false},
	# moteur central : capot et ailes d'une nappe au-dessus des grandes roues, cabine avancée
	"centrale": {"uc": 0.232, "hb": 0.665, "hn": 0.565, "capot": 1.7, "uf": 0.435, "vf": 0.985, "crete": 0.49, "ur": 0.575, "vr": 0.965, "ub": 0.735, "hd": 0.79, "hq": 0.63, "dos": 1.15,
		"rb": 0.36, "roofW": 0.68, "cintre": 0.1, "custode": 0.0, "vitre_ar": 0.75, "ceinture_montante": 0.06, "ceinture_galbe": 2.0, "eF": 0.46, "nF": 2.2, "eR": 0.26, "nR": 2.8,
		"pare_chocs": [0.03, 0.3, 0.05, 0.3], "fuite": 0.13, "aile": [0.05, 0.014], "pli": 0.01, "pli_monte": 0.12, "epaule": 0.09, "creux": 0.035, "nervure": 0.016, "ailes": 0.075,
		"feux_ar": [0.52, -0.01, 0.0, -0.09, -0.08], "plaque_basse": false, "bas_face": "sport"},
	# moteur arrière : toit qui coule jusqu'au bout, ailes arrière larges
	"arriere": {"uc": 0.275, "hb": 0.655, "hn": 0.565, "capot": 1.6, "uf": 0.435, "vf": 0.985, "crete": 0.49, "ur": 0.57, "vr": 0.97, "ub": 0.775, "hd": 0.775, "hq": 0.585, "dos": 1.35, "ailes_hautes": 0.045,
		"rb": 0.4, "roofW": 0.7, "cintre": 0.09, "custode": -0.12, "vitre_ar": 0.6, "ceinture_montante": 0.05, "ceinture_galbe": 2.0, "pill": [], "eF": 0.48, "nF": 2.2, "eR": 0.4, "nR": 2.3,
		"pare_chocs": [0.03, 0.32, 0.045, 0.34], "fuite": 0.12, "aile": [0.055, 0.016], "pli": 0.004, "pli_monte": 0.04, "epaule": 0.09, "creux": 0.03, "nervure": 0.01, "ailes": 0.065,
		"feux_ar": [0.5, -0.01, 0.0, -0.08, -0.07], "plaque_basse": false, "bas_face": "sport"},
}

## Années 1990 et 2000 : arêtes plus carrées, vitres hautes et droites, flancs plats à baguettes, pare-chocs rapportés.
const ANCIENNE := {"roofW": 0.83, "cintre": 0.05, "creux": 0.007, "ailes": 0.014, "pli": 0.004, "pli_monte": 0.01, "epaule": 0.1, "nervure": 0.008, "ceinture_montante": 0.012, "ceinture_galbe": 2.0,
	"vitre_ar": 2.8, "eF": 0.25, "nF": 3.0, "eR": 0.16, "nR": 4.0, "becquet": 0.0, "pare_chocs": [0.065, 0.4, 0.07, 0.36], "aile": [0.032, 0.009], "bas_face": "simple"}

## Modèle → [catégorie, ancienne, écarts].
const MODELES := {
	# Rivancel : vitres en pointe, ceinture qui monte fort
	"clio4": ["citadine", false, {"capot": 1.866, "hq": 0.682, "hd": 0.739, "ub": 0.968, "vr": 0.943, "ur": 0.862, "crete": 0.534, "uf": 0.369, "hn": 0.512, "hb": 0.639, "uc": 0.184, "bas_face": "large", "poigneesAr": false, "custode": 0.171, "vitre_ar": 0.5, "roofW": 0.755}],
	"clio5": ["citadine", false, {"hq": 0.712, "hd": 0.745, "ub": 0.951, "bas_face": "basse", "uc": 0.247, "hb": 0.732, "hn": 0.69, "capot": 1.536, "uf": 0.462, "crete": 0.613, "ur": 0.907, "vr": 0.952, "vitre_ar": 0.952, "ceinture_montante": 0.114, "ceinture_galbe": 2.6, "custode": 0.231, "becquet": 0.16, "feux_ar": [0.44, 0.05, 0.06, -0.06, -0.04], "plaque_basse": false, "roofW": 0.755}],
	"zoe": ["citadine", false, {"hq": 0.712, "ub": 0.953, "bas_face": "fine", "uc": 0.155, "hb": 0.734, "hn": 0.686, "capot": 1.0, "uf": 0.384, "vf": 0.97, "crete": 0.522, "ur": 0.823, "vr": 0.929, "hd": 0.737, "vitre_ar": 0.802, "ceinture_montante": 0.054, "becquet": 0.09, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.12], "arete": 0.045, "custode": 0.171, "roofW": 0.755}],
	"megane3": ["compacte", false, {"capot": 1.176, "hq": 0.635, "ub": 0.956, "uf": 0.393, "hn": 0.5, "hb": 0.676, "uc": 0.221, "bas_face": "basse", "ur": 0.88, "vr": 0.922, "crete": 0.5, "vitre_ar": 0.5, "ceinture_montante": 0.13, "custode": 0.186, "hd": 0.683, "feux_ar": [0.56, 0.05, 0.07, -0.12, -0.05], "plaque_basse": true, "roofW": 0.766}],
	"meganers": ["compacte", false, {"capot": 1.285, "hq": 0.703, "hd": 0.727, "ub": 0.978, "bas_face": "sport", "uc": 0.329, "hb": 0.646, "hn": 0.536, "uf": 0.433, "ur": 0.784, "vr": 0.889, "crete": 0.503, "vitre_ar": 0.5, "ceinture_montante": 0.13, "custode": 0.216, "pill": [], "becquet": 0.17, "ailes": 0.055, "plaque_basse": true, "roofW": 0.766}],
	"captur2": ["suv", false, {"hq": 0.67, "hd": 0.73, "ub": 0.975, "uf": 0.385, "bas_face": "large", "uc": 0.205, "hb": 0.625, "hn": 0.53, "capot": 1.05, "vf": 0.965, "crete": 0.46, "ur": 0.79, "vr": 0.895, "vitre_ar": 0.7, "ceinture_montante": 0.12, "ceinture_galbe": 1.8, "pill": [0.52], "custode": 0.2, "plaque_basse": true, "roofW": 0.768}],
	"kangoo2": ["ludospace", true, {"protege": 0.115, "uc": 0.176, "hb": 0.58, "hn": 0.533, "capot": 1.1, "uf": 0.316, "crete": 0.496, "ur": 0.947, "vr": 0.985, "ub": 0.967, "hd": 0.605, "hq": 0.593, "ceinture_montante": 0.0, "vitre_ar": 3.1, "roofW": 0.822}],
	"trafic3": ["fourgon", false, {"ub": 0.966}],
	"twingo2": ["mini", true, {"uc": 0.188, "hb": 0.629, "hn": 0.526, "capot": 1.0, "uf": 0.401, "vf": 0.972, "ur": 0.879, "vr": 0.939, "feux_ar": [0.76, 0.05, 0.06, -0.16, -0.16], "crete": 0.515, "ub": 0.969, "hd": 0.708, "ceinture_montante": 0.0, "vitre_ar": 3.287, "roofW": 0.846}],
	# Carpata : lignes droites, ceinture horizontale
	"sandero": ["citadine", false, {"hq": 0.715, "ub": 0.981, "bas_face": "simple", "uc": 0.256, "hb": 0.681, "hn": 0.648, "capot": 2.313, "uf": 0.375, "vf": 0.975, "crete": 0.522, "ur": 0.938, "vr": 0.955, "hd": 0.703, "roofW": 0.815, "cintre": 0.06, "vitre_ar": 2.902, "ceinture_montante": 0.002, "custode": 0.201, "pli_monte": 0.02, "becquet": 0.0, "eF": 0.36, "nF": 2.6, "plaque_basse": false}],
	"duster2": ["4x4", false, {"bas_face": "large"}],
	"spring": ["mini", false, {"bas_face": "basse", "uc": 0.27, "hb": 0.719, "hn": 0.69, "capot": 3.638, "uf": 0.41, "crete": 0.596, "ur": 0.909, "vr": 0.961, "hd": 0.746, "vitre_ar": 2.688, "ceinture_montante": 0.065, "ceinture_galbe": 4.0, "pill": [0.52], "aile": [0.07, 0.018], "ailes_noires": true, "protege": 0.18, "becquet": 0.1, "ub": 0.969, "hq": 0.702, "roofW": 0.801}],
	"jogger": ["monospace", false, {"bas_face": "large", "ailes_noires": true}],
	"logan3": ["berline", false, {"uc": 0.262, "hb": 0.615, "hn": 0.6, "capot": 3.8, "uf": 0.36, "vf": 0.975, "crete": 0.55, "ur": 0.71, "vr": 0.97, "ub": 0.775, "hd": 0.64, "hq": 0.65, "roofW": 0.83, "cintre": 0.055, "vitre_ar": 2.8, "ceinture_montante": 0.0, "custode": -0.02, "pli_monte": 0.0, "fuite": 0.03, "bas_face": "simple"}],
	# Montbel : ceinture droite qui se relève d'un coup au bout
	"p208": ["citadine", false, {"hq": 0.699, "ub": 0.957, "bas_face": "basse", "uc": 0.194, "hb": 0.634, "hn": 0.518, "capot": 1.11, "uf": 0.406, "crete": 0.546, "ur": 0.927, "vr": 0.951, "hd": 0.691, "vitre_ar": 2.452, "ceinture_montante": 0.129, "ceinture_galbe": 4.5, "custode": 0.321, "becquet": 0.08, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.05], "plaque_basse": false, "roofW": 0.755}],
	"e208": ["citadine", false, {"bas_face": "fine", "uc": 0.319, "hb": 0.703, "hn": 0.69, "capot": 2.745, "uf": 0.444, "crete": 0.513, "ur": 0.865, "vr": 0.913, "vitre_ar": 1.552, "ceinture_montante": 0.099, "ceinture_galbe": 3.5, "custode": 0.291, "becquet": 0.17, "feux_ar": [0.44, 0.04, 0.05, -0.06, -0.04], "ub": 0.965, "hd": 0.742, "hq": 0.712, "roofW": 0.755}],
	"p308": ["compacte", false, {"capot": 3.114, "hq": 0.656, "hd": 0.7, "ub": 0.969, "uf": 0.388, "bas_face": "large", "uc": 0.284, "hb": 0.638, "hn": 0.619, "crete": 0.529, "ur": 0.93, "vr": 0.898, "vitre_ar": 1.89, "ceinture_montante": 0.076, "ceinture_galbe": 4.0, "custode": 0.276, "feux_ar": [0.48, 0.05, 0.06, -0.07, -0.05], "plaque_basse": true, "roofW": 0.766}],
	"p206": ["citadine", true, {"uc": 0.251, "hb": 0.606, "hn": 0.5, "capot": 1.095, "uf": 0.436, "vf": 0.955, "crete": 0.543, "ur": 0.835, "vr": 0.908, "hd": 0.659, "hq": 0.652, "custode": 0.501, "pill": [], "vitre_ar": 1.552, "ceinture_montante": 0.024, "plaque_basse": false, "feux_ar": [0.66, 0.04, 0.05, -0.14, -0.1], "ub": 0.965, "roofW": 0.86}],
	"p3008": ["suv", false, {"capot": 4.0, "hq": 0.695, "hd": 0.7, "ub": 0.958, "vr": 0.968, "ur": 0.925, "crete": 0.56, "uf": 0.395, "hn": 0.7, "hb": 0.7, "uc": 0.3, "bas_face": "large", "ailes_noires": true, "protege": 0.26, "aile": [0.085, 0.02], "ceinture_montante": 0.0, "custode": 0.16, "vitre_ar": 3.2, "roofW": 0.83, "vf": 0.975, "cintre": 0.045}],
	"p2008": ["suv", false, {"hq": 0.775, "hd": 0.785, "ub": 0.955, "bas_face": "basse", "uc": 0.315, "hb": 0.735, "hn": 0.71, "capot": 3.8, "uf": 0.42, "crete": 0.55, "ur": 0.9, "vr": 0.935, "vitre_ar": 1.8, "ceinture_montante": 0.05, "ceinture_galbe": 3.0, "pill": [0.52], "custode": 0.6, "ailes_noires": true, "becquet": 0.1, "roofW": 0.768, "vf": 0.975}],
	"p508": ["berline", false, {"capot": 1.25, "uc": 0.3, "hb": 0.64, "hn": 0.47, "uf": 0.475, "crete": 0.55, "ur": 0.67, "vr": 0.945, "ub": 0.93, "hd": 0.79, "hq": 0.785, "vitre_ar": 0.6, "ceinture_montante": 0.13, "custode": -0.36, "feux_ar": [0.42, 0.0, 0.01, -0.07, -0.06], "fuite": 0.07, "bas_face": "fine", "roofW": 0.747, "vf": 0.95, "ceinture_galbe": 1.3, "rb": 0.3}],
	"p301": ["berline", false, {"uc": 0.253, "hb": 0.631, "hn": 0.523, "capot": 1.009, "uf": 0.414, "vf": 0.958, "crete": 0.499, "ur": 0.689, "vr": 0.933, "ub": 0.79, "hd": 0.694, "hq": 0.714, "roofW": 0.792, "vitre_ar": 2.118, "ceinture_montante": 0.063, "ceinture_galbe": 4.0, "custode": 0.149, "fuite": 0.08, "bas_face": "large"}],
	"partner2": ["ludospace", true, {"hq": 0.603, "hd": 0.614, "ub": 0.989, "crete": 0.478, "uc": 0.224, "hb": 0.616, "hn": 0.58, "capot": 1.527, "uf": 0.328, "ur": 0.95, "vr": 0.934, "vitre_ar": 1.9, "ceinture_montante": 0.023, "protege": 0.16, "ailes_noires": true, "roofW": 0.822}],
	# Javelle : formes en galet
	"c3": ["citadine", false, {"hq": 0.735, "ub": 0.98, "bas_face": "fine", "uc": 0.265, "hb": 0.625, "hn": 0.614, "capot": 1.661, "uf": 0.369, "vf": 0.972, "crete": 0.452, "ur": 0.891, "vr": 0.892, "hd": 0.73, "roofW": 0.815, "arete": 0.055, "bombeToit": 0.055, "vitre_ar": 1.852, "ceinture_montante": 0.024, "ceinture_galbe": 2.0, "custode": 0.141, "pli": 0.004, "becquet": 0.06, "eF": 0.5, "nF": 2.1, "feux_ar": [0.68, 0.05, 0.06, -0.13, -0.13], "plaque_basse": false}],
	"c1": ["mini", false, {"bas_face": "simple", "uc": 0.202, "hb": 0.629, "hn": 0.563, "capot": 1.387, "uf": 0.371, "vf": 0.97, "crete": 0.56, "ur": 0.925, "vr": 0.96, "vitre_ar": 0.887, "ceinture_montante": 0.125, "ceinture_galbe": 1.6, "pill": [0.52], "ub": 0.971, "hd": 0.708, "roofW": 0.801}],
	"berlingo3": ["ludospace", false, {"hq": 0.599, "hd": 0.635, "ub": 0.93, "crete": 0.564, "bas_face": "basse", "uc": 0.21, "hb": 0.588, "hn": 0.554, "capot": 1.575, "uf": 0.346, "vf": 0.97, "ur": 0.892, "vr": 0.933, "vitre_ar": 1.6, "ceinture_montante": 0.113, "ceinture_galbe": 3.0, "creux": 0.028, "ailes": 0.036, "roofW": 0.897}],
	# Wolfen : tout à l'horizontale, montants droits
	"golf4": ["compacte", true, {"capot": 1.504, "uc": 0.302, "hb": 0.622, "hn": 0.5, "uf": 0.406, "vf": 0.972, "crete": 0.608, "ur": 0.889, "vr": 0.958, "ub": 0.933, "hd": 0.67, "hq": 0.67, "custode": 0.56, "feux_ar": [0.7, 0.04, 0.05, -0.11, -0.11], "ceinture_montante": 0.0, "vitre_ar": 3.54, "roofW": 0.856}],
	"golf7": ["compacte", false, {"capot": 1.0, "hq": 0.671, "hd": 0.722, "ub": 0.98, "uc": 0.235, "bas_face": "fine", "hb": 0.644, "hn": 0.511, "uf": 0.373, "vf": 0.972, "crete": 0.574, "ur": 0.928, "vr": 0.96, "vitre_ar": 2.64, "ceinture_montante": 0.0, "custode": 0.56, "pli_monte": 0.01, "cintre": 0.06, "roofW": 0.796}],
	"golfgti": ["compacte", false, {"capot": 2.418, "hq": 0.695, "hd": 0.665, "ub": 0.97, "uc": 0.262, "bas_face": "sport", "hb": 0.691, "hn": 0.623, "uf": 0.453, "vf": 0.968, "crete": 0.557, "ur": 0.95, "vr": 0.967, "vitre_ar": 2.19, "ceinture_montante": 0.016, "custode": 0.516, "pli_monte": 0.01, "becquet": 0.17, "ailes": 0.05, "plaque_basse": true, "roofW": 0.766}],
	"polo6": ["citadine", false, {"ub": 0.986, "bas_face": "large", "uc": 0.298, "hb": 0.606, "hn": 0.59, "capot": 1.895, "uf": 0.469, "vf": 0.972, "crete": 0.563, "ur": 0.916, "vr": 0.955, "hd": 0.673, "hq": 0.675, "vitre_ar": 2.602, "ceinture_montante": 0.009, "custode": 0.441, "pli_monte": 0.02, "becquet": 0.1, "feux_ar": [0.56, 0.05, 0.06, -0.09, -0.08], "plaque_basse": false, "roofW": 0.755}],
	"passat8": ["berline", false, {"capot": 1.244, "uc": 0.263, "hb": 0.629, "hn": 0.5, "uf": 0.406, "crete": 0.554, "ur": 0.806, "vr": 0.941, "ub": 0.839, "hd": 0.646, "hq": 0.66, "vitre_ar": 1.968, "ceinture_montante": 0.003, "custode": 0.089, "pli_monte": 0.0, "fuite": 0.05, "bas_face": "fine", "roofW": 0.747}],
	"passat8sw": ["break", false, {"capot": 1.516, "hq": 0.694, "hd": 0.718, "ub": 0.97, "crete": 0.586, "uf": 0.427, "hn": 0.516, "hb": 0.632, "uc": 0.291, "bas_face": "fine", "vitre_ar": 2.931, "ceinture_montante": 0.038, "ur": 0.95, "vr": 0.951, "pli_monte": 0.02}],
	"tiguan2": ["suv", false, {"capot": 1.7, "hq": 0.68, "uc": 0.215, "bas_face": "fine", "hb": 0.655, "hn": 0.575, "uf": 0.345, "crete": 0.55, "ur": 0.93, "vr": 0.95, "ub": 0.972, "hd": 0.69, "roofW": 0.82, "vitre_ar": 2.8, "ceinture_montante": 0.0, "ailes_noires": false, "custode": 0.12, "vf": 0.972, "pill": [0.5, 0.77]}],
	# Bohéma : arêtes vives, toits longs
	"octavia4": ["break", false, {"capot": 1.371, "hq": 0.687, "hd": 0.725, "ub": 0.989, "uf": 0.419, "bas_face": "basse", "uc": 0.257, "hb": 0.66, "hn": 0.634, "crete": 0.533, "ur": 0.86, "vr": 0.906, "vitre_ar": 0.831, "ceinture_montante": 0.076, "pli": 0.016, "becquet": 0.17, "plaque_basse": false}],
	"fabia4": ["citadine", false, {"hq": 0.691, "bas_face": "basse", "uc": 0.263, "hb": 0.6, "hn": 0.502, "capot": 2.64, "uf": 0.428, "crete": 0.545, "ur": 0.94, "vr": 0.939, "ub": 0.989, "hd": 0.703, "vitre_ar": 1.401, "ceinture_montante": 0.045, "ceinture_galbe": 2.5, "custode": 0.111, "pill": [0.52, 0.79], "pli": 0.016, "becquet": 0.15, "feux_ar": [0.54, 0.05, 0.06, -0.08, -0.05], "plaque_basse": false, "roofW": 0.757}],
	# Ringel : toit tendu, arrière court
	"a3_8y": ["compacte", false, {"capot": 1.807, "hq": 0.649, "ub": 0.987, "bas_face": "basse", "uc": 0.235, "hb": 0.694, "hn": 0.675, "uf": 0.471, "crete": 0.532, "ur": 0.812, "vr": 0.889, "hd": 0.68, "vitre_ar": 0.69, "ceinture_montante": 0.031, "custode": 0.306, "roofW": 0.766}],
	"rs3": ["compacte", false, {"hq": 0.7, "ub": 0.952, "bas_face": "sport", "uc": 0.324, "hb": 0.689, "hn": 0.599, "capot": 1.495, "uf": 0.481, "crete": 0.566, "ur": 0.878, "vr": 0.918, "hd": 0.757, "vitre_ar": 0.733, "ceinture_montante": 0.048, "custode": 0.313, "ailes": 0.055, "becquet": 0.16, "plaque_basse": true, "roofW": 0.768}],
	"a4b9": ["berline", false, {"uc": 0.289, "hb": 0.671, "hn": 0.631, "capot": 3.167, "uf": 0.468, "crete": 0.613, "ur": 0.663, "vr": 0.944, "ub": 0.799, "hd": 0.674, "hq": 0.704, "vitre_ar": 0.918, "fuite": 0.1, "bas_face": "basse", "ceinture_montante": 0.033, "custode": -0.121, "roofW": 0.747}],
	"a6c8": ["berline", false, {"uc": 0.259, "hb": 0.638, "hn": 0.578, "capot": 3.181, "uf": 0.45, "vf": 0.965, "crete": 0.503, "ur": 0.693, "vr": 0.936, "ub": 0.969, "hd": 0.772, "hq": 0.755, "vitre_ar": 0.5, "custode": -0.301, "fuite": 0.09, "bas_face": "large", "ceinture_montante": 0.033, "roofW": 0.747}],
	"a8d5": ["berline", false, {"uc": 0.254, "hb": 0.68, "hn": 0.66, "capot": 3.712, "uf": 0.417, "vf": 0.96, "crete": 0.565, "ur": 0.728, "vr": 0.908, "ub": 0.882, "hd": 0.745, "hq": 0.692, "pill": [0.5, 0.745], "vitre_ar": 1.068, "custode": -0.121, "fuite": 0.09, "bas_face": "large", "ceinture_montante": 0.033, "roofW": 0.747}],
	# Isarwerk : long capot, cabine reculée
	"bmw320d": ["berline", false, {"uc": 0.4, "hb": 0.69, "hn": 0.665, "capot": 3.8, "uf": 0.498, "crete": 0.62, "ur": 0.75, "vr": 0.95, "ub": 0.865, "hd": 0.715, "hq": 0.72, "vitre_ar": 1.4, "ceinture_montante": 0.0, "fuite": 0.07, "bas_face": "basse", "roofW": 0.749, "vf": 0.955, "custode": -0.04}],
	"m3g80": ["berline", false, {"uc": 0.35, "hb": 0.645, "hn": 0.555, "capot": 1.7, "uf": 0.475, "crete": 0.53, "ur": 0.655, "vr": 0.92, "ub": 0.9, "hd": 0.735, "hq": 0.765, "vitre_ar": 0.75, "ailes": 0.065, "pare_chocs": [0.035, 0.4, 0.055, 0.42], "fuite": 0.13, "bas_face": "sport", "ceinture_montante": 0.08, "custode": -0.2, "roofW": 0.747, "vf": 0.95}],
	"bmw520d": ["berline", false, {"uc": 0.349, "hb": 0.596, "hn": 0.547, "capot": 2.203, "uf": 0.469, "crete": 0.613, "ur": 0.789, "vr": 0.93, "ub": 0.838, "hd": 0.683, "hq": 0.662, "vitre_ar": 1.443, "custode": 0.029, "fuite": 0.04, "bas_face": "fine", "ceinture_montante": 0.033, "roofW": 0.747}],
	"bmw520dt": ["break", false, {"hq": 0.69, "hd": 0.72, "crete": 0.603, "hn": 0.593, "bas_face": "fine", "uc": 0.351, "hb": 0.662, "capot": 2.494, "uf": 0.488, "ur": 0.91, "vr": 0.904, "ub": 0.944, "vitre_ar": 0.981, "ceinture_montante": 0.016}],
	"serie7": ["berline", false, {"uc": 0.361, "hb": 0.659, "hn": 0.573, "capot": 2.536, "uf": 0.465, "vf": 0.965, "crete": 0.596, "ur": 0.785, "vr": 0.962, "ub": 0.888, "hd": 0.727, "hq": 0.755, "pill": [0.5, 0.745], "vitre_ar": 1.968, "custode": 0.029, "ceinture_montante": 0.003, "fuite": 0.04, "bas_face": "basse", "roofW": 0.747}],
	# Sternau : arcs, malle basse
	"classea": ["compacte", false, {"hq": 0.649, "ub": 0.941, "bas_face": "basse", "uc": 0.256, "hb": 0.655, "hn": 0.506, "capot": 1.0, "uf": 0.496, "crete": 0.575, "ur": 0.921, "vr": 0.91, "hd": 0.688, "vitre_ar": 0.765, "ceinture_montante": 0.016, "custode": 0.246, "eF": 0.42, "pli_monte": 0.0, "feux_ar": [0.46, 0.04, 0.05, -0.07, -0.06], "roofW": 0.766}],
	"c220d": ["berline", false, {"uc": 0.285, "hb": 0.61, "hn": 0.49, "capot": 1.15, "uf": 0.45, "crete": 0.53, "ur": 0.655, "vr": 0.935, "ub": 0.875, "hd": 0.665, "hq": 0.56, "dos": 1.6, "vitre_ar": 0.7, "custode": -0.16, "ceinture_montante": 0.0, "pli_monte": -0.03, "fuite": 0.1, "bas_face": "basse", "roofW": 0.744, "vf": 0.94, "bombeToit": 0.055}],
	"classe_e": ["berline", false, {"uc": 0.334, "hb": 0.589, "hn": 0.569, "capot": 1.0, "uf": 0.444, "crete": 0.545, "ur": 0.647, "vr": 0.903, "ub": 0.843, "hd": 0.665, "hq": 0.626, "dos": 1.6, "vitre_ar": 0.918, "ceinture_montante": 0.0, "pli_monte": -0.04, "fuite": 0.05, "bas_face": "large", "custode": -0.121, "roofW": 0.747}],
	"classe_e_break": ["break", false, {"capot": 1.759, "crete": 0.576, "bas_face": "large", "uc": 0.323, "hb": 0.614, "hn": 0.563, "uf": 0.439, "ur": 0.881, "vr": 0.949, "ub": 0.986, "hd": 0.657, "hq": 0.655, "vitre_ar": 0.606, "ceinture_montante": 0.0, "pli_monte": -0.03, "becquet": 0.1}],
	"classe_s": ["berline", false, {"uc": 0.272, "hb": 0.607, "hn": 0.565, "capot": 1.184, "uf": 0.397, "vf": 0.955, "crete": 0.557, "ur": 0.753, "vr": 0.981, "ub": 0.904, "hd": 0.634, "hq": 0.585, "dos": 1.7, "pill": [0.5, 0.745], "vitre_ar": 0.843, "ceinture_montante": 0.0, "custode": -0.151, "pli_monte": -0.04, "fuite": 0.07, "bas_face": "fine", "roofW": 0.747}],
	# les autres
	"xc60": ["suv", false, {"capot": 3.6, "hq": 0.715, "bas_face": "fine", "uc": 0.37, "hb": 0.685, "hn": 0.65, "uf": 0.485, "crete": 0.57, "ur": 0.78, "vr": 0.955, "ub": 0.98, "hd": 0.72, "vitre_ar": 0.8, "ceinture_montante": 0.03, "ceinture_galbe": 4.0, "becquet": 0.18, "feux_ar": [0.8, 0.12, 0.13, -0.26, -0.24], "protege": 0.16, "custode": 0.16, "roofW": 0.769, "vf": 0.965}],
	"qashqai3": ["suv", false, {"becquet": 0.08, "hq": 0.7, "hd": 0.72, "ub": 0.962, "bas_face": "basse", "uc": 0.225, "hb": 0.645, "hn": 0.525, "capot": 1.0, "uf": 0.43, "crete": 0.545, "ur": 0.845, "vr": 0.92, "vitre_ar": 0.9, "ceinture_montante": 0.09, "ceinture_galbe": 2.4, "ailes_noires": true, "custode": 0.26, "roofW": 0.768, "vf": 0.955, "bombeToit": 0.055}],
	"fiesta7": ["citadine", false, {"hq": 0.697, "hd": 0.728, "ub": 0.983, "bas_face": "large", "uc": 0.245, "hb": 0.69, "hn": 0.5, "capot": 1.0, "uf": 0.436, "vf": 0.965, "crete": 0.498, "ur": 0.819, "vr": 0.889, "vitre_ar": 0.652, "ceinture_montante": 0.099, "ceinture_galbe": 1.8, "custode": 0.141, "feux_ar": [0.58, 0.05, 0.07, -0.11, -0.08], "plaque_basse": false, "roofW": 0.755}],
	"focus4": ["compacte", false, {"capot": 2.359, "hq": 0.718, "hd": 0.728, "ub": 0.983, "bas_face": "basse", "uc": 0.289, "hb": 0.62, "hn": 0.601, "uf": 0.445, "crete": 0.506, "ur": 0.825, "vr": 0.897, "vitre_ar": 0.54, "ceinture_montante": 0.091, "ceinture_galbe": 1.6, "custode": 0.186, "becquet": 0.15, "roofW": 0.766}],
	"mustang": ["coupe", false, {"uc": 0.362, "hb": 0.647, "hn": 0.633, "capot": 3.54, "uf": 0.498, "crete": 0.593, "ur": 0.701, "vr": 0.953, "ub": 0.908, "hd": 0.685, "hq": 0.664, "dos": 1.0, "vitre_ar": 0.85, "pli_monte": 0.05, "ailes": 0.06, "bas_face": "basse", "fuite": 0.09, "custode": -0.07}],
	"corsa6": ["citadine", false, {"hq": 0.755, "ub": 0.954, "bas_face": "fine", "uc": 0.302, "hb": 0.637, "hn": 0.518, "capot": 1.526, "uf": 0.48, "vf": 0.968, "crete": 0.573, "ur": 0.833, "vr": 0.914, "hd": 0.751, "vitre_ar": 0.802, "ceinture_montante": 0.039, "ceinture_galbe": 2.0, "custode": 0.321, "becquet": 0.14, "feux_ar": [0.5, 0.05, 0.06, -0.07, -0.06], "plaque_basse": true, "roofW": 0.755}],
	"fiat500": ["mini", false, {"bas_face": "simple", "uc": 0.24, "hb": 0.667, "hn": 0.601, "capot": 1.237, "uf": 0.416, "vf": 0.95, "crete": 0.53, "ur": 0.824, "vr": 0.901, "ub": 0.981, "hd": 0.69, "roofW": 0.741, "bombeToit": 0.055, "vitre_ar": 0.5, "ceinture_montante": 0.02, "becquet": 0.05, "hq": 0.693}],
	"yaris3": ["citadine", false, {"hq": 0.684, "ub": 0.968, "bas_face": "basse", "uc": 0.208, "hb": 0.7, "hn": 0.57, "capot": 1.244, "uf": 0.33, "vf": 0.97, "crete": 0.512, "ur": 0.922, "vr": 0.955, "hd": 0.74, "vitre_ar": 1.252, "ceinture_montante": 0.084, "ceinture_galbe": 1.3, "custode": 0.261, "feux_ar": [0.62, 0.05, 0.07, -0.13, -0.07], "plaque_basse": false, "roofW": 0.755}],
	"gryaris": ["citadine", false, {"hq": 0.734, "ub": 0.962, "bas_face": "sport", "uc": 0.271, "hb": 0.689, "hn": 0.607, "capot": 2.309, "uf": 0.46, "vf": 0.968, "crete": 0.548, "ur": 0.824, "vr": 0.894, "hd": 0.744, "vitre_ar": 0.7, "ceinture_montante": 0.1, "custode": 0.3, "pill": [], "ailes": 0.065, "becquet": 0.17}],
	"gr86": ["coupe", false, {"uc": 0.313, "hb": 0.647, "hn": 0.565, "capot": 1.732, "uf": 0.466, "crete": 0.529, "ur": 0.617, "vr": 0.956, "ub": 0.944, "hd": 0.72, "hq": 0.69, "dos": 1.3, "vitre_ar": 0.55, "bas_face": "sport", "fuite": 0.12, "custode": -0.07}],
	"mx5nd": ["coupe", false, {"uc": 0.37, "hb": 0.67, "hn": 0.573, "capot": 1.433, "uf": 0.506, "vf": 0.965, "crete": 0.586, "ur": 0.68, "vr": 0.949, "ub": 0.789, "hd": 0.66, "hq": 0.585, "dos": 1.6, "custode": 0.02, "eF": 0.5, "eR": 0.34, "nR": 2.4, "bas_face": "sport", "fuite": 0.13}],
	"model3": ["berline", false, {"uc": 0.211, "hb": 0.673, "hn": 0.583, "capot": 1.0, "uf": 0.373, "vf": 0.968, "crete": 0.475, "ur": 0.569, "vr": 0.945, "ub": 0.928, "hd": 0.77, "hq": 0.717, "vitre_ar": 0.5, "ceinture_montante": 0.033, "custode": -0.36, "nervure": 0.008, "fuite": 0.06, "bas_face": "fine", "roofW": 0.747}],
	"p911": ["arriere", false, {}],
	"cayman": ["centrale", false, {"capot": 2.169, "uc": 0.273, "hb": 0.638, "hn": 0.558, "uf": 0.417, "vf": 0.98, "crete": 0.501, "ur": 0.56, "vr": 0.958, "ub": 0.767, "hd": 0.768, "hq": 0.585, "dos": 1.4, "roofW": 0.725, "ceinture_montante": 0.02, "ailes": 0.06, "aile": [0.05, 0.012], "vitre_ar": 0.775}],
	"a110": ["centrale", false, {"uc": 0.29, "hb": 0.643, "hn": 0.554, "capot": 1.0, "uf": 0.475, "crete": 0.512, "ur": 0.635, "vr": 0.933, "ub": 0.855, "hd": 0.689, "hq": 0.636, "dos": 1.8, "eF": 0.5, "eR": 0.34, "nR": 2.4, "vitre_ar": 0.55, "roofW": 0.74, "ailes": 0.05, "pli_monte": 0.02, "ceinture_montante": 0.065}],
	"huracan": ["centrale", false, {"capot": 2.446, "hq": 0.662, "hd": 0.806, "ub": 0.722, "vr": 0.947, "ur": 0.569, "crete": 0.465, "uf": 0.415, "hn": 0.558, "hb": 0.679, "uc": 0.194, "ceinture_montante": 0.065, "vitre_ar": 0.775}],
}


## Paramètres de forme d'un modèle ({} s'il n'a pas de gabarit).
static func de(id: String) -> Dictionary:
	if not MODELES.has(id):
		return {}
	var m: Array = MODELES[id]
	var f: Dictionary = (CATEGORIES[m[0]] as Dictionary).duplicate(true)
	if m[1]:
		f.merge(ANCIENNE, true)
	f.merge(m[2], true)
	return f
