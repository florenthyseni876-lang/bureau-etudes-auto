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
	"clio4": ["citadine", false, {"capot": 1.814, "hq": 0.689, "hd": 0.733, "ub": 0.968, "vr": 0.938, "ur": 0.868, "crete": 0.534, "uf": 0.385, "hn": 0.535, "hb": 0.647, "uc": 0.205, "bas_face": "large", "poigneesAr": false}],
	"clio5": ["citadine", false, {"hq": 0.71, "hd": 0.737, "ub": 0.957, "bas_face": "basse", "uc": 0.247, "hb": 0.709, "hn": 0.67, "capot": 1.594, "uf": 0.447, "crete": 0.596, "ur": 0.898, "vr": 0.944, "vitre_ar": 1.1, "ceinture_montante": 0.1, "ceinture_galbe": 2.6, "custode": 0.24, "becquet": 0.16, "feux_ar": [0.44, 0.05, 0.06, -0.06, -0.04], "plaque_basse": false}],
	"zoe": ["citadine", false, {"hq": 0.71, "ub": 0.958, "bas_face": "fine", "uc": 0.186, "hb": 0.714, "hn": 0.651, "capot": 1.0, "uf": 0.395, "vf": 0.97, "crete": 0.526, "ur": 0.842, "vr": 0.929, "hd": 0.732, "vitre_ar": 1.0, "ceinture_montante": 0.06, "becquet": 0.09, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.12], "arete": 0.045}],
	"megane3": ["compacte", false, {"capot": 1.336, "hq": 0.649, "ub": 0.958, "uf": 0.406, "hn": 0.51, "hb": 0.67, "uc": 0.239, "bas_face": "basse", "ur": 0.88, "vr": 0.921, "crete": 0.515, "vitre_ar": 0.6, "ceinture_montante": 0.12, "custode": 0.24, "hd": 0.69, "feux_ar": [0.56, 0.05, 0.07, -0.12, -0.05], "plaque_basse": true}],
	"meganers": ["compacte", false, {"capot": 1.409, "hq": 0.694, "hd": 0.719, "ub": 0.973, "bas_face": "sport", "uc": 0.311, "hb": 0.65, "hn": 0.547, "uf": 0.425, "ur": 0.807, "vr": 0.89, "crete": 0.517, "vitre_ar": 0.5, "ceinture_montante": 0.13, "custode": 0.26, "pill": [], "becquet": 0.17, "ailes": 0.055, "plaque_basse": true}],
	"captur2": ["suv", false, {"hq": 0.69, "hd": 0.757, "ub": 0.979, "uf": 0.387, "bas_face": "large", "uc": 0.24, "hb": 0.705, "hn": 0.63, "capot": 1.605, "vf": 0.965, "crete": 0.471, "ur": 0.87, "vr": 0.896, "vitre_ar": 1.1, "ceinture_montante": 0.11, "ceinture_galbe": 1.8, "pill": [0.52], "custode": 0.3, "plaque_basse": true}],
	"kangoo2": ["ludospace", true, {"protege": 0.115}],
	"trafic3": ["fourgon", false, {"ub": 0.966}],
	"twingo2": ["mini", true, {"uc": 0.2, "hb": 0.64, "hn": 0.55, "capot": 1.0, "uf": 0.4, "vf": 0.972, "ur": 0.88, "vr": 0.94, "feux_ar": [0.76, 0.05, 0.06, -0.16, -0.16]}],
	# Carpata : lignes droites, ceinture horizontale
	"sandero": ["citadine", false, {"hq": 0.716, "ub": 0.977, "bas_face": "simple", "uc": 0.253, "hb": 0.675, "hn": 0.626, "capot": 2.112, "uf": 0.389, "vf": 0.975, "crete": 0.526, "ur": 0.928, "vr": 0.955, "hd": 0.709, "roofW": 0.8, "cintre": 0.06, "vitre_ar": 2.4, "ceinture_montante": 0.025, "custode": 0.22, "pli_monte": 0.02, "becquet": 0.0, "eF": 0.36, "nF": 2.6, "plaque_basse": false}],
	"duster2": ["4x4", false, {"bas_face": "large"}],
	"spring": ["mini", false, {"bas_face": "basse", "uc": 0.255, "hb": 0.7, "hn": 0.67, "capot": 3.0, "uf": 0.4, "crete": 0.58, "ur": 0.9, "vr": 0.955, "hd": 0.735, "vitre_ar": 2.4, "ceinture_montante": 0.06, "ceinture_galbe": 4.0, "pill": [0.52], "aile": [0.07, 0.018], "ailes_noires": true, "protege": 0.18, "becquet": 0.1}],
	"jogger": ["monospace", false, {"bas_face": "large", "ailes_noires": true}],
	"logan3": ["berline", false, {"uc": 0.263, "hb": 0.639, "hn": 0.569, "capot": 2.994, "uf": 0.398, "vf": 0.965, "crete": 0.593, "ur": 0.751, "vr": 0.94, "ub": 0.86, "hd": 0.734, "hq": 0.715, "roofW": 0.8, "cintre": 0.055, "vitre_ar": 2.2, "ceinture_montante": 0.02, "custode": 0.06, "pli_monte": 0.0, "fuite": 0.03, "bas_face": "simple"}],
	# Montbel : ceinture droite qui se relève d'un coup au bout
	"p208": ["citadine", false, {"hq": 0.701, "ub": 0.957, "bas_face": "basse", "uc": 0.212, "hb": 0.644, "hn": 0.539, "capot": 1.31, "uf": 0.41, "crete": 0.546, "ur": 0.917, "vr": 0.951, "hd": 0.701, "vitre_ar": 2.1, "ceinture_montante": 0.11, "ceinture_galbe": 4.5, "custode": 0.3, "becquet": 0.08, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.05], "plaque_basse": false}],
	"e208": ["citadine", false, {"bas_face": "fine", "uc": 0.295, "hb": 0.69, "hn": 0.665, "capot": 2.4, "uf": 0.435, "crete": 0.52, "ur": 0.87, "vr": 0.918, "vitre_ar": 1.5, "ceinture_montante": 0.09, "ceinture_galbe": 3.5, "custode": 0.28, "becquet": 0.17, "feux_ar": [0.44, 0.04, 0.05, -0.06, -0.04]}],
	"p308": ["compacte", false, {"capot": 2.628, "hq": 0.663, "hd": 0.701, "ub": 0.967, "uf": 0.402, "bas_face": "large", "uc": 0.281, "hb": 0.645, "hn": 0.612, "crete": 0.534, "ur": 0.913, "vr": 0.905, "vitre_ar": 1.7, "ceinture_montante": 0.07, "ceinture_galbe": 4.0, "custode": 0.3, "feux_ar": [0.48, 0.05, 0.06, -0.07, -0.05], "plaque_basse": true}],
	"p206": ["citadine", true, {"uc": 0.25, "hb": 0.625, "hn": 0.5, "capot": 1.3, "uf": 0.43, "vf": 0.955, "crete": 0.54, "ur": 0.85, "vr": 0.915, "hd": 0.68, "hq": 0.67, "custode": 0.42, "pill": [], "vitre_ar": 1.5, "ceinture_montante": 0.04, "plaque_basse": false, "feux_ar": [0.66, 0.04, 0.05, -0.14, -0.1]}],
	"p3008": ["suv", false, {"capot": 2.779, "hq": 0.688, "hd": 0.734, "ub": 0.973, "vr": 0.916, "ur": 0.925, "crete": 0.519, "uf": 0.416, "hn": 0.664, "hb": 0.734, "uc": 0.272, "bas_face": "large", "ailes_noires": true, "protege": 0.26, "aile": [0.085, 0.02]}],
	"p2008": ["suv", false, {"hq": 0.678, "hd": 0.732, "ub": 0.953, "bas_face": "basse", "uc": 0.288, "hb": 0.718, "hn": 0.685, "capot": 3.879, "uf": 0.415, "crete": 0.508, "ur": 0.87, "vr": 0.949, "vitre_ar": 1.4, "ceinture_montante": 0.1, "ceinture_galbe": 5.0, "pill": [0.52], "custode": 0.3, "ailes_noires": true, "becquet": 0.1}],
	"p508": ["berline", false, {"capot": 1.625, "uc": 0.313, "hb": 0.68, "hn": 0.592, "uf": 0.463, "crete": 0.536, "ur": 0.637, "vr": 0.925, "ub": 0.947, "hd": 0.752, "hq": 0.727, "vitre_ar": 0.62, "ceinture_montante": 0.05, "custode": -0.36, "feux_ar": [0.42, 0.0, 0.01, -0.07, -0.06], "fuite": 0.07, "bas_face": "fine"}],
	"p301": ["berline", false, {"uc": 0.27, "hb": 0.635, "hn": 0.54, "capot": 1.4, "uf": 0.425, "vf": 0.958, "crete": 0.52, "ur": 0.695, "vr": 0.935, "ub": 0.82, "hd": 0.7, "hq": 0.71, "roofW": 0.78, "vitre_ar": 1.8, "ceinture_montante": 0.05, "ceinture_galbe": 4.0, "custode": 0.06, "fuite": 0.08, "bas_face": "large"}],
	"partner2": ["ludospace", true, {"hq": 0.603, "hd": 0.616, "ub": 0.982, "crete": 0.479, "uc": 0.217, "hb": 0.609, "hn": 0.572, "capot": 1.485, "uf": 0.324, "ur": 0.95, "vr": 0.94, "vitre_ar": 2.0, "ceinture_montante": 0.03, "protege": 0.16, "ailes_noires": true}],
	# Javelle : formes en galet
	"c3": ["citadine", false, {"hq": 0.725, "ub": 0.976, "bas_face": "fine", "uc": 0.259, "hb": 0.638, "hn": 0.613, "capot": 1.677, "uf": 0.373, "vf": 0.972, "crete": 0.452, "ur": 0.887, "vr": 0.904, "hd": 0.727, "roofW": 0.8, "arete": 0.055, "bombeToit": 0.055, "vitre_ar": 1.7, "ceinture_montante": 0.04, "ceinture_galbe": 2.0, "custode": 0.18, "pli": 0.004, "becquet": 0.06, "eF": 0.5, "nF": 2.1, "feux_ar": [0.68, 0.05, 0.06, -0.13, -0.13], "plaque_basse": false}],
	"c1": ["mini", false, {"bas_face": "simple", "uc": 0.21, "hb": 0.64, "hn": 0.575, "capot": 1.5, "uf": 0.38, "vf": 0.97, "crete": 0.56, "ur": 0.915, "vr": 0.96, "vitre_ar": 1.2, "ceinture_montante": 0.1, "ceinture_galbe": 1.6, "pill": [0.52]}],
	"berlingo3": ["ludospace", false, {"hq": 0.599, "hd": 0.635, "ub": 0.941, "crete": 0.545, "bas_face": "basse", "uc": 0.208, "hb": 0.59, "hn": 0.555, "capot": 1.517, "uf": 0.34, "vf": 0.97, "ur": 0.886, "vr": 0.939, "vitre_ar": 1.8, "ceinture_montante": 0.09, "ceinture_galbe": 3.0, "creux": 0.028, "ailes": 0.036}],
	# Wolfen : tout à l'horizontale, montants droits
	"golf4": ["compacte", true, {"capot": 1.555, "uc": 0.293, "hb": 0.634, "hn": 0.514, "uf": 0.409, "vf": 0.972, "crete": 0.587, "ur": 0.885, "vr": 0.945, "ub": 0.943, "hd": 0.681, "hq": 0.672, "custode": 0.56, "feux_ar": [0.7, 0.04, 0.05, -0.11, -0.11]}],
	"golf7": ["compacte", false, {"capot": 1.063, "hq": 0.673, "hd": 0.716, "ub": 0.974, "uc": 0.248, "bas_face": "fine", "hb": 0.649, "hn": 0.53, "uf": 0.393, "vf": 0.972, "crete": 0.564, "ur": 0.912, "vr": 0.946, "vitre_ar": 2.2, "ceinture_montante": 0.015, "custode": 0.5, "pli_monte": 0.01, "cintre": 0.06, "roofW": 0.79}],
	"golfgti": ["compacte", false, {"capot": 2.164, "hq": 0.697, "hd": 0.675, "ub": 0.966, "uc": 0.266, "bas_face": "sport", "hb": 0.68, "hn": 0.605, "uf": 0.446, "vf": 0.968, "crete": 0.553, "ur": 0.94, "vr": 0.951, "vitre_ar": 1.9, "ceinture_montante": 0.03, "custode": 0.46, "pli_monte": 0.01, "becquet": 0.17, "ailes": 0.05, "plaque_basse": true}],
	"polo6": ["citadine", false, {"ub": 0.98, "bas_face": "large", "uc": 0.281, "hb": 0.625, "hn": 0.587, "capot": 1.833, "uf": 0.452, "vf": 0.972, "crete": 0.563, "ur": 0.906, "vr": 0.955, "hd": 0.689, "hq": 0.685, "vitre_ar": 2.2, "ceinture_montante": 0.03, "custode": 0.38, "pli_monte": 0.02, "becquet": 0.1, "feux_ar": [0.56, 0.05, 0.06, -0.09, -0.08], "plaque_basse": false}],
	"passat8": ["berline", false, {"capot": 1.557, "uc": 0.277, "hb": 0.634, "hn": 0.516, "uf": 0.42, "crete": 0.557, "ur": 0.773, "vr": 0.94, "ub": 0.832, "hd": 0.668, "hq": 0.674, "vitre_ar": 1.7, "ceinture_montante": 0.01, "custode": 0.02, "pli_monte": 0.0, "fuite": 0.05, "bas_face": "fine"}],
	"passat8sw": ["break", false, {"capot": 1.606, "hq": 0.69, "hd": 0.714, "ub": 0.96, "crete": 0.583, "uf": 0.432, "hn": 0.536, "hb": 0.635, "uc": 0.296, "bas_face": "fine", "vitre_ar": 2.4, "ceinture_montante": 0.035, "ur": 0.939, "vr": 0.943, "pli_monte": 0.02}],
	"tiguan2": ["suv", false, {"capot": 3.849, "hq": 0.755, "uc": 0.254, "bas_face": "fine", "hb": 0.709, "hn": 0.678, "uf": 0.378, "crete": 0.602, "ur": 0.907, "vr": 0.922, "ub": 0.948, "hd": 0.731, "roofW": 0.8, "vitre_ar": 2.8, "ceinture_montante": 0.02, "ailes_noires": false}],
	# Bohéma : arêtes vives, toits longs
	"octavia4": ["break", false, {"capot": 1.509, "hq": 0.685, "hd": 0.724, "ub": 0.989, "uf": 0.427, "bas_face": "basse", "uc": 0.273, "hb": 0.654, "hn": 0.621, "crete": 0.544, "ur": 0.874, "vr": 0.913, "vitre_ar": 1.0, "ceinture_montante": 0.06, "pli": 0.016, "becquet": 0.17, "plaque_basse": false}],
	"fabia4": ["citadine", false, {"hq": 0.694, "bas_face": "basse", "uc": 0.26, "hb": 0.613, "hn": 0.518, "capot": 2.454, "uf": 0.426, "crete": 0.543, "ur": 0.928, "vr": 0.937, "ub": 0.989, "hd": 0.707, "vitre_ar": 1.4, "ceinture_montante": 0.05, "ceinture_galbe": 2.5, "custode": 0.14, "pill": [0.52, 0.79], "pli": 0.016, "becquet": 0.15, "feux_ar": [0.54, 0.05, 0.06, -0.08, -0.05], "plaque_basse": false}],
	# Ringel : toit tendu, arrière court
	"a3_8y": ["compacte", false, {"capot": 1.757, "hq": 0.658, "ub": 0.979, "bas_face": "basse", "uc": 0.248, "hb": 0.682, "hn": 0.645, "uf": 0.458, "crete": 0.53, "ur": 0.828, "vr": 0.889, "hd": 0.688, "vitre_ar": 0.9, "ceinture_montante": 0.04, "custode": 0.32}],
	"rs3": ["compacte", false, {"hq": 0.695, "ub": 0.954, "bas_face": "sport", "uc": 0.314, "hb": 0.683, "hn": 0.593, "capot": 1.527, "uf": 0.471, "crete": 0.562, "ur": 0.878, "vr": 0.918, "hd": 0.747, "vitre_ar": 0.85, "ceinture_montante": 0.05, "custode": 0.32, "ailes": 0.055, "becquet": 0.16, "plaque_basse": true}],
	"a4b9": ["berline", false, {"uc": 0.294, "hb": 0.662, "hn": 0.612, "capot": 2.839, "uf": 0.461, "crete": 0.597, "ur": 0.667, "vr": 0.942, "ub": 0.826, "hd": 0.687, "hq": 0.703, "vitre_ar": 1.0, "fuite": 0.1, "bas_face": "basse"}],
	"a6c8": ["berline", false, {"uc": 0.274, "hb": 0.64, "hn": 0.577, "capot": 2.848, "uf": 0.449, "vf": 0.965, "crete": 0.523, "ur": 0.698, "vr": 0.937, "ub": 0.939, "hd": 0.752, "hq": 0.749, "vitre_ar": 0.7, "custode": -0.24, "fuite": 0.09, "bas_face": "large"}],
	"a8d5": ["berline", false, {"uc": 0.271, "hb": 0.668, "hn": 0.639, "capot": 3.202, "uf": 0.427, "vf": 0.96, "crete": 0.564, "ur": 0.721, "vr": 0.918, "ub": 0.881, "hd": 0.734, "hq": 0.695, "pill": [0.5, 0.745], "vitre_ar": 1.1, "custode": -0.12, "fuite": 0.09, "bas_face": "large"}],
	# Isarwerk : long capot, cabine reculée
	"bmw320d": ["berline", false, {"uc": 0.37, "hb": 0.632, "hn": 0.597, "capot": 3.153, "uf": 0.503, "crete": 0.613, "ur": 0.773, "vr": 0.938, "ub": 0.879, "hd": 0.713, "hq": 0.723, "vitre_ar": 1.1, "ceinture_montante": 0.02, "fuite": 0.07, "bas_face": "basse"}],
	"m3g80": ["berline", false, {"uc": 0.362, "hb": 0.67, "hn": 0.602, "capot": 2.972, "uf": 0.494, "crete": 0.557, "ur": 0.719, "vr": 0.92, "ub": 0.87, "hd": 0.72, "hq": 0.75, "vitre_ar": 0.95, "ailes": 0.065, "pare_chocs": [0.035, 0.4, 0.055, 0.42], "fuite": 0.13, "bas_face": "sport"}],
	"bmw520d": ["berline", false, {"uc": 0.334, "hb": 0.612, "hn": 0.556, "capot": 2.196, "uf": 0.462, "crete": 0.596, "ur": 0.762, "vr": 0.933, "ub": 0.852, "hd": 0.693, "hq": 0.675, "vitre_ar": 1.35, "custode": -0.02, "fuite": 0.04, "bas_face": "fine"}],
	"bmw520dt": ["break", false, {"hq": 0.687, "hd": 0.715, "crete": 0.593, "hn": 0.588, "bas_face": "fine", "uc": 0.336, "hb": 0.655, "capot": 2.258, "uf": 0.473, "ur": 0.907, "vr": 0.912, "ub": 0.953, "vitre_ar": 1.1, "ceinture_montante": 0.02}],
	"serie7": ["berline", false, {"uc": 0.342, "hb": 0.654, "hn": 0.574, "capot": 2.418, "uf": 0.453, "vf": 0.965, "crete": 0.585, "ur": 0.759, "vr": 0.954, "ub": 0.885, "hd": 0.722, "hq": 0.741, "pill": [0.5, 0.745], "vitre_ar": 1.7, "custode": -0.02, "ceinture_montante": 0.01, "fuite": 0.04, "bas_face": "basse"}],
	# Sternau : arcs, malle basse
	"classea": ["compacte", false, {"hq": 0.658, "ub": 0.934, "bas_face": "basse", "uc": 0.262, "hb": 0.656, "hn": 0.527, "capot": 1.0, "uf": 0.477, "crete": 0.565, "ur": 0.907, "vr": 0.913, "hd": 0.693, "vitre_ar": 0.95, "ceinture_montante": 0.03, "custode": 0.28, "eF": 0.42, "pli_monte": 0.0, "feux_ar": [0.46, 0.04, 0.05, -0.07, -0.06]}],
	"c220d": ["berline", false, {"uc": 0.351, "hb": 0.642, "hn": 0.53, "capot": 1.522, "uf": 0.503, "crete": 0.587, "ur": 0.642, "vr": 0.971, "ub": 0.934, "hd": 0.721, "hq": 0.682, "dos": 1.5, "vitre_ar": 0.6, "custode": -0.24, "ceinture_montante": 0.02, "pli_monte": -0.03, "fuite": 0.1, "bas_face": "basse"}],
	"classe_e": ["berline", false, {"uc": 0.324, "hb": 0.607, "hn": 0.573, "capot": 1.255, "uf": 0.445, "crete": 0.551, "ur": 0.667, "vr": 0.915, "ub": 0.855, "hd": 0.681, "hq": 0.651, "dos": 1.6, "vitre_ar": 1.0, "ceinture_montante": 0.0, "pli_monte": -0.04, "fuite": 0.05, "bas_face": "large"}],
	"classe_e_break": ["break", false, {"capot": 1.768, "crete": 0.575, "bas_face": "large", "uc": 0.317, "hb": 0.623, "hn": 0.568, "uf": 0.437, "ur": 0.885, "vr": 0.942, "ub": 0.981, "hd": 0.67, "hq": 0.665, "vitre_ar": 0.85, "ceinture_montante": 0.0, "pli_monte": -0.03, "becquet": 0.1}],
	"classe_s": ["berline", false, {"uc": 0.283, "hb": 0.619, "hn": 0.568, "capot": 1.517, "uf": 0.414, "vf": 0.955, "crete": 0.559, "ur": 0.738, "vr": 0.967, "ub": 0.896, "hd": 0.655, "hq": 0.615, "dos": 1.7, "pill": [0.5, 0.745], "vitre_ar": 0.95, "ceinture_montante": 0.0, "custode": -0.14, "pli_monte": -0.04, "fuite": 0.07, "bas_face": "fine"}],
	# les autres
	"xc60": ["suv", false, {"capot": 3.595, "hq": 0.701, "bas_face": "fine", "uc": 0.318, "hb": 0.68, "hn": 0.624, "uf": 0.431, "crete": 0.539, "ur": 0.933, "vr": 0.915, "ub": 0.973, "hd": 0.755, "vitre_ar": 1.6, "ceinture_montante": 0.05, "ceinture_galbe": 4.0, "becquet": 0.18, "feux_ar": [0.8, 0.12, 0.13, -0.26, -0.24], "protege": 0.16}],
	"qashqai3": ["suv", false, {"becquet": 0.08, "hq": 0.752, "hd": 0.751, "ub": 0.937, "bas_face": "basse", "uc": 0.305, "hb": 0.691, "hn": 0.613, "capot": 2.0, "uf": 0.445, "crete": 0.548, "ur": 0.854, "vr": 0.892, "vitre_ar": 1.2, "ceinture_montante": 0.1, "ceinture_galbe": 2.4, "ailes_noires": true}],
	"fiesta7": ["citadine", false, {"hq": 0.7, "hd": 0.726, "ub": 0.978, "bas_face": "large", "uc": 0.246, "hb": 0.681, "hn": 0.517, "capot": 1.142, "uf": 0.43, "vf": 0.965, "crete": 0.501, "ur": 0.839, "vr": 0.889, "vitre_ar": 0.9, "ceinture_montante": 0.09, "ceinture_galbe": 1.8, "custode": 0.18, "feux_ar": [0.58, 0.05, 0.07, -0.11, -0.08], "plaque_basse": false}],
	"focus4": ["compacte", false, {"capot": 2.125, "hq": 0.704, "hd": 0.72, "ub": 0.976, "bas_face": "basse", "uc": 0.284, "hb": 0.633, "hn": 0.601, "uf": 0.441, "crete": 0.516, "ur": 0.843, "vr": 0.904, "vitre_ar": 0.8, "ceinture_montante": 0.08, "ceinture_galbe": 1.6, "custode": 0.24, "becquet": 0.15}],
	"mustang": ["coupe", false, {"uc": 0.358, "hb": 0.65, "hn": 0.629, "capot": 3.105, "uf": 0.495, "crete": 0.585, "ur": 0.689, "vr": 0.953, "ub": 0.896, "hd": 0.687, "hq": 0.661, "dos": 1.0, "vitre_ar": 0.8, "pli_monte": 0.05, "ailes": 0.06, "bas_face": "basse", "fuite": 0.09}],
	"corsa6": ["citadine", false, {"hq": 0.741, "ub": 0.959, "bas_face": "fine", "uc": 0.284, "hb": 0.646, "hn": 0.539, "capot": 1.587, "uf": 0.459, "vf": 0.968, "crete": 0.56, "ur": 0.84, "vr": 0.919, "hd": 0.741, "vitre_ar": 1.0, "ceinture_montante": 0.05, "ceinture_galbe": 2.0, "custode": 0.3, "becquet": 0.14, "feux_ar": [0.5, 0.05, 0.06, -0.07, -0.06], "plaque_basse": true}],
	"fiat500": ["mini", false, {"bas_face": "simple", "uc": 0.235, "hb": 0.665, "hn": 0.6, "capot": 1.4, "uf": 0.41, "vf": 0.95, "crete": 0.53, "ur": 0.83, "vr": 0.915, "ub": 0.978, "hd": 0.7, "roofW": 0.76, "bombeToit": 0.055, "vitre_ar": 0.9, "ceinture_montante": 0.03, "becquet": 0.05}],
	"yaris3": ["citadine", false, {"hq": 0.69, "ub": 0.968, "bas_face": "basse", "uc": 0.221, "hb": 0.688, "hn": 0.574, "capot": 1.399, "uf": 0.359, "vf": 0.97, "crete": 0.519, "ur": 0.912, "vr": 0.955, "hd": 0.734, "vitre_ar": 1.3, "ceinture_montante": 0.08, "ceinture_galbe": 1.3, "custode": 0.26, "feux_ar": [0.62, 0.05, 0.07, -0.13, -0.07], "plaque_basse": false}],
	"gryaris": ["citadine", false, {"hq": 0.734, "ub": 0.962, "bas_face": "sport", "uc": 0.271, "hb": 0.689, "hn": 0.607, "capot": 2.309, "uf": 0.46, "vf": 0.968, "crete": 0.548, "ur": 0.824, "vr": 0.894, "hd": 0.744, "vitre_ar": 0.7, "ceinture_montante": 0.1, "custode": 0.3, "pill": [], "ailes": 0.065, "becquet": 0.17}],
	"gr86": ["coupe", false, {"uc": 0.325, "hb": 0.65, "hn": 0.575, "capot": 1.9, "uf": 0.475, "crete": 0.54, "ur": 0.63, "vr": 0.955, "ub": 0.92, "hd": 0.715, "hq": 0.675, "dos": 1.3, "vitre_ar": 0.6, "bas_face": "sport", "fuite": 0.12}],
	"mx5nd": ["coupe", false, {"uc": 0.365, "hb": 0.665, "hn": 0.58, "capot": 1.7, "uf": 0.505, "vf": 0.965, "crete": 0.58, "ur": 0.675, "vr": 0.95, "ub": 0.8, "hd": 0.67, "hq": 0.6, "dos": 1.6, "custode": 0.0, "eF": 0.5, "eR": 0.34, "nR": 2.4, "bas_face": "sport", "fuite": 0.13}],
	"model3": ["berline", false, {"uc": 0.242, "hb": 0.663, "hn": 0.58, "capot": 1.238, "uf": 0.398, "vf": 0.968, "crete": 0.504, "ur": 0.615, "vr": 0.943, "ub": 0.912, "hd": 0.751, "hq": 0.712, "vitre_ar": 0.7, "ceinture_montante": 0.03, "custode": -0.3, "nervure": 0.008, "fuite": 0.06, "bas_face": "fine"}],
	"p911": ["arriere", false, {}],
	"cayman": ["centrale", false, {"capot": 2.038, "uc": 0.266, "hb": 0.643, "hn": 0.56, "uf": 0.416, "vf": 0.98, "crete": 0.498, "ur": 0.56, "vr": 0.954, "ub": 0.769, "hd": 0.766, "hq": 0.596, "dos": 1.4, "roofW": 0.72, "ceinture_montante": 0.03, "ailes": 0.06, "aile": [0.05, 0.012]}],
	"a110": ["centrale", false, {"uc": 0.277, "hb": 0.646, "hn": 0.555, "capot": 1.067, "uf": 0.461, "crete": 0.502, "ur": 0.618, "vr": 0.937, "ub": 0.828, "hd": 0.713, "hq": 0.65, "dos": 1.8, "eF": 0.5, "eR": 0.34, "nR": 2.4, "vitre_ar": 0.6, "roofW": 0.73, "ailes": 0.05, "pli_monte": 0.02}],
	"huracan": ["centrale", false, {"capot": 2.223, "hq": 0.652, "hd": 0.806, "ub": 0.722, "vr": 0.947, "ur": 0.574, "crete": 0.474, "uf": 0.421, "hn": 0.557, "hb": 0.67, "uc": 0.213}],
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
