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
	"fourgon": {"uc": 0.14, "hb": 0.555, "hn": 0.47, "capot": 1.0, "uf": 0.262, "vf": 0.978, "crete": 0.62, "ur": 0.945, "vr": 0.972, "ub": 0.966, "hd": 0.58, "hq": 0.57,
		"rb": 0.5, "roofW": 0.9, "cintre": 0.03, "arete": 0.07, "custode": 0.1, "vitre_ar": 4.0, "ceinture_montante": 0.0, "ceinture_galbe": 2.0, "pill": [0.42], "eF": 0.3, "nF": 2.8, "eR": 0.1, "nR": 4.5,
		"pare_chocs": [0.05, 0.42, 0.06, 0.3], "aile": [0.05, 0.014], "pli": 0.005, "pli_monte": 0.0, "epaule": 0.14, "creux": 0.018, "nervure": 0.01, "ailes": 0.02, "protege": 0.17, "becquet": 0.0, "plaque_basse": false},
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
	"centrale": {"uc": 0.285, "hb": 0.68, "hn": 0.6, "capot": 2.3, "uf": 0.5, "vf": 0.985, "crete": 0.54, "ur": 0.62, "vr": 0.96, "ub": 0.73, "hd": 0.695, "hq": 0.68,
		"rb": 0.4, "roofW": 0.72, "cintre": 0.085, "custode": -0.02, "vitre_ar": 0.75, "ceinture_montante": 0.04, "ceinture_galbe": 2.0, "eF": 0.42, "nF": 2.4, "eR": 0.22, "nR": 3.0,
		"pare_chocs": [0.03, 0.3, 0.05, 0.3], "aile": [0.05, 0.014], "pli": 0.01, "pli_monte": 0.05, "epaule": 0.09, "creux": 0.03, "nervure": 0.016, "ailes": 0.045,
		"feux_ar": [0.52, 0.02, 0.03, -0.07, -0.06], "plaque_basse": false},
	# moteur arrière : toit qui coule jusqu'au bout, ailes arrière larges
	"arriere": {"uc": 0.3, "hb": 0.665, "hn": 0.605, "capot": 2.0, "uf": 0.45, "vf": 0.985, "crete": 0.52, "ur": 0.64, "vr": 0.955, "ub": 0.8, "hd": 0.725, "hq": 0.655,
		"rb": 0.45, "roofW": 0.72, "cintre": 0.09, "custode": -0.1, "vitre_ar": 0.65, "ceinture_montante": 0.03, "ceinture_galbe": 2.0, "pill": [], "eF": 0.46, "nF": 2.2, "eR": 0.34, "nR": 2.4,
		"pare_chocs": [0.03, 0.32, 0.045, 0.34], "aile": [0.055, 0.016], "pli": 0.006, "pli_monte": 0.02, "epaule": 0.09, "creux": 0.03, "nervure": 0.012, "ailes": 0.055,
		"feux_ar": [0.5, 0.01, 0.02, -0.06, -0.05], "plaque_basse": false},
}

## Années 1990 et 2000 : arêtes plus carrées, vitres hautes et droites, flancs plats à baguettes, pare-chocs rapportés.
const ANCIENNE := {"roofW": 0.83, "cintre": 0.05, "creux": 0.007, "ailes": 0.014, "pli": 0.004, "pli_monte": 0.01, "epaule": 0.1, "nervure": 0.008, "ceinture_montante": 0.012, "ceinture_galbe": 2.0,
	"vitre_ar": 2.8, "eF": 0.25, "nF": 3.0, "eR": 0.16, "nR": 4.0, "becquet": 0.0, "pare_chocs": [0.065, 0.4, 0.07, 0.36], "aile": [0.032, 0.009]}

## Modèle → [catégorie, ancienne, écarts].
const MODELES := {
	# Rivancel : vitres en pointe, ceinture qui monte fort
	"clio4": ["citadine", false, {"poigneesAr": false}],
	"clio5": ["citadine", false, {"uc": 0.25, "hb": 0.69, "hn": 0.63, "capot": 1.7, "uf": 0.44, "crete": 0.55, "ur": 0.89, "vr": 0.945, "vitre_ar": 1.1, "ceinture_montante": 0.1, "ceinture_galbe": 2.6, "custode": 0.24, "becquet": 0.16, "feux_ar": [0.44, 0.05, 0.06, -0.06, -0.04], "plaque_basse": false}],
	"zoe": ["citadine", false, {"uc": 0.2, "hb": 0.71, "hn": 0.65, "capot": 1.05, "uf": 0.385, "vf": 0.97, "crete": 0.53, "ur": 0.86, "vr": 0.925, "hd": 0.74, "vitre_ar": 1.0, "ceinture_montante": 0.06, "becquet": 0.09, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.12], "arete": 0.045}],
	"megane3": ["compacte", false, {"ur": 0.86, "vr": 0.905, "crete": 0.5, "vitre_ar": 0.6, "ceinture_montante": 0.12, "custode": 0.24, "hd": 0.715, "feux_ar": [0.56, 0.05, 0.07, -0.12, -0.05], "plaque_basse": true}],
	"meganers": ["compacte", false, {"uc": 0.285, "hb": 0.67, "hn": 0.58, "uf": 0.45, "ur": 0.84, "vr": 0.885, "crete": 0.5, "vitre_ar": 0.5, "ceinture_montante": 0.13, "custode": 0.26, "pill": [], "becquet": 0.17, "ailes": 0.055, "plaque_basse": true}],
	"captur2": ["suv", false, {"uc": 0.262, "hb": 0.69, "hn": 0.665, "capot": 2.2, "vf": 0.965, "crete": 0.48, "ur": 0.885, "vr": 0.915, "vitre_ar": 1.1, "ceinture_montante": 0.11, "ceinture_galbe": 1.8, "pill": [0.52], "custode": 0.3, "plaque_basse": true}],
	"kangoo2": ["ludospace", true, {"protege": 0.115}],
	"trafic3": ["fourgon", false, {"ub": 0.966}],
	"twingo2": ["mini", true, {"uc": 0.2, "hb": 0.64, "hn": 0.55, "capot": 1.0, "uf": 0.4, "vf": 0.972, "ur": 0.88, "vr": 0.94, "feux_ar": [0.76, 0.05, 0.06, -0.16, -0.16]}],
	# Carpata : lignes droites, ceinture horizontale
	"sandero": ["citadine", false, {"uc": 0.26, "hb": 0.67, "hn": 0.635, "capot": 2.0, "uf": 0.395, "vf": 0.975, "crete": 0.55, "ur": 0.905, "vr": 0.96, "hd": 0.7, "roofW": 0.8, "cintre": 0.06, "vitre_ar": 2.4, "ceinture_montante": 0.025, "custode": 0.22, "pli_monte": 0.02, "becquet": 0.0, "eF": 0.36, "nF": 2.6, "plaque_basse": false}],
	"duster2": ["4x4", false, {}],
	"spring": ["mini", false, {"uc": 0.255, "hb": 0.7, "hn": 0.67, "capot": 3.0, "uf": 0.4, "crete": 0.58, "ur": 0.9, "vr": 0.955, "hd": 0.735, "vitre_ar": 2.4, "ceinture_montante": 0.06, "ceinture_galbe": 4.0, "pill": [0.52], "aile": [0.07, 0.018], "ailes_noires": true, "protege": 0.18, "becquet": 0.1}],
	"jogger": ["monospace", false, {"ailes_noires": true}],
	"logan3": ["berline", false, {"uc": 0.29, "hb": 0.65, "hn": 0.59, "uf": 0.43, "vf": 0.965, "ur": 0.735, "vr": 0.945, "ub": 0.852, "hd": 0.715, "hq": 0.72, "roofW": 0.79, "cintre": 0.06, "vitre_ar": 1.6, "ceinture_montante": 0.02, "custode": 0.02, "pli_monte": 0.02}],
	# Montbel : ceinture droite qui se relève d'un coup au bout
	"p208": ["citadine", false, {"uc": 0.222, "hb": 0.652, "hn": 0.555, "capot": 1.3, "uf": 0.415, "crete": 0.54, "ur": 0.905, "vr": 0.952, "hd": 0.715, "vitre_ar": 2.1, "ceinture_montante": 0.11, "ceinture_galbe": 4.5, "custode": 0.3, "becquet": 0.08, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.05], "plaque_basse": false}],
	"e208": ["citadine", false, {"uc": 0.295, "hb": 0.69, "hn": 0.665, "capot": 2.4, "uf": 0.435, "crete": 0.52, "ur": 0.87, "vr": 0.918, "vitre_ar": 1.5, "ceinture_montante": 0.09, "ceinture_galbe": 3.5, "custode": 0.28, "becquet": 0.17, "feux_ar": [0.44, 0.04, 0.05, -0.06, -0.04]}],
	"p308": ["compacte", false, {"uc": 0.285, "hb": 0.64, "hn": 0.56, "crete": 0.55, "ur": 0.89, "vr": 0.93, "vitre_ar": 1.7, "ceinture_montante": 0.07, "ceinture_galbe": 4.0, "custode": 0.3, "feux_ar": [0.48, 0.05, 0.06, -0.07, -0.05], "plaque_basse": true}],
	"p206": ["citadine", true, {"uc": 0.25, "hb": 0.625, "hn": 0.5, "capot": 1.3, "uf": 0.43, "vf": 0.955, "crete": 0.54, "ur": 0.85, "vr": 0.915, "hd": 0.68, "hq": 0.67, "custode": 0.42, "pill": [], "vitre_ar": 1.5, "ceinture_montante": 0.04, "plaque_basse": false, "feux_ar": [0.66, 0.04, 0.05, -0.14, -0.1]}],
	"p3008": ["suv", false, {"ailes_noires": true, "protege": 0.26, "aile": [0.085, 0.02]}],
	"p2008": ["suv", false, {"uc": 0.275, "hb": 0.7, "hn": 0.685, "capot": 3.6, "uf": 0.415, "crete": 0.55, "ur": 0.905, "vr": 0.95, "vitre_ar": 1.4, "ceinture_montante": 0.1, "ceinture_galbe": 5.0, "pill": [0.52], "custode": 0.3, "ailes_noires": true, "becquet": 0.1}],
	"p508": ["berline", false, {"uc": 0.325, "hb": 0.665, "hn": 0.59, "uf": 0.465, "crete": 0.54, "ur": 0.7, "vr": 0.92, "ub": 0.915, "hd": 0.735, "hq": 0.72, "vitre_ar": 0.65, "ceinture_montante": 0.05, "custode": -0.3, "feux_ar": [0.42, 0.02, 0.03, -0.06, -0.05]}],
	"p301": ["berline", false, {"uc": 0.288, "hb": 0.64, "hn": 0.555, "capot": 1.6, "uf": 0.43, "vf": 0.96, "ur": 0.72, "vr": 0.935, "ub": 0.845, "hd": 0.7, "hq": 0.705, "roofW": 0.78, "vitre_ar": 2.0, "ceinture_montante": 0.04, "ceinture_galbe": 4.0, "custode": 0.08, "becquet": 0.0}],
	"partner2": ["ludospace", true, {"uc": 0.2, "hb": 0.6, "hn": 0.55, "capot": 1.5, "uf": 0.335, "ur": 0.93, "vr": 0.965, "vitre_ar": 2.0, "ceinture_montante": 0.03, "protege": 0.16, "ailes_noires": true}],
	# Javelle : formes en galet
	"c3": ["citadine", false, {"uc": 0.245, "hb": 0.65, "hn": 0.63, "capot": 1.7, "uf": 0.4, "vf": 0.972, "crete": 0.5, "ur": 0.872, "vr": 0.93, "hd": 0.71, "roofW": 0.8, "arete": 0.055, "bombeToit": 0.055, "vitre_ar": 1.7, "ceinture_montante": 0.04, "ceinture_galbe": 2.0, "custode": 0.18, "pli": 0.004, "becquet": 0.06, "eF": 0.5, "nF": 2.1, "feux_ar": [0.68, 0.05, 0.06, -0.13, -0.13], "plaque_basse": false}],
	"c1": ["mini", false, {"uc": 0.21, "hb": 0.64, "hn": 0.575, "capot": 1.5, "uf": 0.38, "vf": 0.97, "crete": 0.56, "ur": 0.915, "vr": 0.96, "vitre_ar": 1.2, "ceinture_montante": 0.1, "ceinture_galbe": 1.6, "pill": [0.52]}],
	"berlingo3": ["ludospace", false, {"uc": 0.2, "hb": 0.6, "hn": 0.575, "capot": 2.0, "uf": 0.335, "vf": 0.97, "ur": 0.925, "vr": 0.965, "vitre_ar": 1.8, "ceinture_montante": 0.09, "ceinture_galbe": 3.0, "creux": 0.028, "ailes": 0.036}],
	# Wolfen : tout à l'horizontale, montants droits
	"golf4": ["compacte", true, {"uc": 0.272, "hb": 0.635, "hn": 0.545, "uf": 0.415, "vf": 0.972, "crete": 0.56, "ur": 0.912, "vr": 0.955, "ub": 0.96, "hd": 0.675, "hq": 0.665, "custode": 0.56, "feux_ar": [0.7, 0.04, 0.05, -0.11, -0.11]}],
	"golf7": ["compacte", false, {"hb": 0.645, "hn": 0.57, "uf": 0.42, "vf": 0.972, "crete": 0.55, "ur": 0.9, "vr": 0.948, "vitre_ar": 2.2, "ceinture_montante": 0.015, "custode": 0.5, "pli_monte": 0.01, "cintre": 0.06, "roofW": 0.79}],
	"golfgti": ["compacte", false, {"hb": 0.655, "hn": 0.58, "uf": 0.435, "vf": 0.968, "crete": 0.52, "ur": 0.9, "vr": 0.93, "vitre_ar": 1.9, "ceinture_montante": 0.03, "custode": 0.46, "pli_monte": 0.01, "becquet": 0.17, "ailes": 0.05, "plaque_basse": true}],
	"polo6": ["citadine", false, {"uc": 0.285, "hb": 0.635, "hn": 0.56, "capot": 2.0, "uf": 0.435, "vf": 0.972, "crete": 0.56, "ur": 0.9, "vr": 0.945, "hd": 0.705, "hq": 0.69, "vitre_ar": 2.2, "ceinture_montante": 0.03, "custode": 0.38, "pli_monte": 0.02, "becquet": 0.1, "feux_ar": [0.56, 0.05, 0.06, -0.09, -0.08], "plaque_basse": false}],
	"passat8": ["berline", false, {"hb": 0.64, "hn": 0.57, "ur": 0.735, "vr": 0.935, "ub": 0.865, "hd": 0.695, "vitre_ar": 1.3, "ceinture_montante": 0.01, "custode": -0.02, "pli_monte": 0.02}],
	"passat8sw": ["break", false, {"vitre_ar": 2.4, "ceinture_montante": 0.01, "ur": 0.925, "vr": 0.95, "pli_monte": 0.02}],
	"tiguan2": ["suv", false, {"hb": 0.695, "hn": 0.675, "uf": 0.405, "crete": 0.55, "ur": 0.915, "vr": 0.955, "ub": 0.96, "hd": 0.72, "roofW": 0.8, "vitre_ar": 2.8, "ceinture_montante": 0.02, "ailes_noires": false}],
	# Bohéma : arêtes vives, toits longs
	"octavia4": ["break", false, {"uc": 0.3, "hb": 0.65, "hn": 0.58, "crete": 0.53, "ur": 0.905, "vr": 0.925, "vitre_ar": 1.0, "ceinture_montante": 0.06, "pli": 0.016, "becquet": 0.17, "plaque_basse": false}],
	"fabia4": ["citadine", false, {"uc": 0.24, "hb": 0.63, "hn": 0.55, "capot": 1.8, "uf": 0.425, "crete": 0.55, "ur": 0.922, "vr": 0.928, "ub": 0.97, "hd": 0.7, "vitre_ar": 1.4, "ceinture_montante": 0.05, "ceinture_galbe": 2.5, "custode": 0.14, "pill": [0.52, 0.79], "pli": 0.016, "becquet": 0.15, "feux_ar": [0.54, 0.05, 0.06, -0.08, -0.05], "plaque_basse": false}],
	# Ringel : toit tendu, arrière court
	"a3_8y": ["compacte", false, {"uc": 0.28, "hb": 0.66, "hn": 0.585, "uf": 0.445, "crete": 0.52, "ur": 0.865, "vr": 0.92, "hd": 0.71, "vitre_ar": 0.9, "ceinture_montante": 0.04, "custode": 0.32}],
	"rs3": ["compacte", false, {"uc": 0.29, "hb": 0.668, "hn": 0.6, "capot": 2.4, "uf": 0.455, "crete": 0.53, "ur": 0.86, "vr": 0.91, "hd": 0.715, "vitre_ar": 0.85, "ceinture_montante": 0.05, "custode": 0.32, "ailes": 0.055, "becquet": 0.16, "plaque_basse": true}],
	"a4b9": ["berline", false, {"uc": 0.32, "uf": 0.46, "ur": 0.712, "vr": 0.92, "ub": 0.862, "vitre_ar": 1.0}],
	"a6c8": ["berline", false, {"uc": 0.31, "hb": 0.655, "hn": 0.59, "uf": 0.445, "crete": 0.53, "ur": 0.735, "vr": 0.905, "ub": 0.895, "hd": 0.72, "hq": 0.715, "vitre_ar": 0.75, "custode": -0.2}],
	"a8d5": ["berline", false, {"uc": 0.3, "hb": 0.66, "hn": 0.61, "capot": 2.6, "uf": 0.43, "vf": 0.96, "crete": 0.54, "ur": 0.752, "vr": 0.93, "ub": 0.88, "hd": 0.72, "hq": 0.72, "vitre_ar": 1.2, "custode": -0.02}],
	# Isarwerk : long capot, cabine reculée
	"bmw320d": ["berline", false, {"uc": 0.332, "hb": 0.645, "hn": 0.58, "capot": 2.5, "uf": 0.475, "crete": 0.575, "ur": 0.735, "vr": 0.925, "ub": 0.868, "vitre_ar": 1.1, "ceinture_montante": 0.02}],
	"m3g80": ["berline", false, {"uc": 0.338, "hb": 0.66, "hn": 0.605, "capot": 2.8, "uf": 0.482, "crete": 0.57, "ur": 0.73, "vr": 0.91, "ub": 0.875, "hd": 0.725, "hq": 0.735, "vitre_ar": 0.95, "ailes": 0.06, "pare_chocs": [0.035, 0.4, 0.055, 0.42]}],
	"bmw520d": ["berline", false, {"uc": 0.325, "hb": 0.635, "hn": 0.57, "capot": 2.6, "uf": 0.46, "crete": 0.56, "ur": 0.742, "vr": 0.935, "ub": 0.878, "hd": 0.69, "hq": 0.695, "vitre_ar": 1.3, "custode": -0.04}],
	"bmw520dt": ["break", false, {"uc": 0.325, "hb": 0.64, "capot": 2.6, "uf": 0.46, "ur": 0.9, "vr": 0.93, "ub": 0.965, "vitre_ar": 1.1, "ceinture_montante": 0.02}],
	"serie7": ["berline", false, {"uc": 0.318, "hb": 0.65, "hn": 0.605, "capot": 3.0, "uf": 0.445, "vf": 0.96, "crete": 0.55, "ur": 0.75, "vr": 0.945, "ub": 0.868, "hd": 0.715, "hq": 0.725, "vitre_ar": 1.7, "custode": 0.04, "ceinture_montante": 0.01}],
	# Sternau : arcs, malle basse
	"classea": ["compacte", false, {"uc": 0.28, "hb": 0.645, "hn": 0.555, "capot": 1.6, "uf": 0.45, "crete": 0.51, "ur": 0.875, "vr": 0.925, "hd": 0.695, "vitre_ar": 0.95, "ceinture_montante": 0.03, "custode": 0.28, "eF": 0.42, "pli_monte": 0.0, "feux_ar": [0.46, 0.04, 0.05, -0.07, -0.06]}],
	"c220d": ["berline", false, {"uc": 0.325, "hb": 0.64, "hn": 0.565, "capot": 1.9, "uf": 0.468, "crete": 0.55, "ur": 0.7, "vr": 0.92, "ub": 0.868, "hd": 0.695, "hq": 0.675, "vitre_ar": 0.7, "ceinture_montante": 0.01, "pli_monte": -0.03}],
	"classe_e": ["berline", false, {"uc": 0.318, "hb": 0.632, "hn": 0.565, "capot": 2.1, "uf": 0.452, "crete": 0.545, "ur": 0.718, "vr": 0.935, "ub": 0.885, "hd": 0.685, "hq": 0.665, "vitre_ar": 0.85, "ceinture_montante": 0.0, "pli_monte": -0.03}],
	"classe_e_break": ["break", false, {"uc": 0.318, "hb": 0.632, "hn": 0.565, "uf": 0.452, "ur": 0.895, "vr": 0.925, "ub": 0.972, "hd": 0.68, "hq": 0.67, "vitre_ar": 0.85, "ceinture_montante": 0.0, "pli_monte": -0.03, "becquet": 0.1}],
	"classe_s": ["berline", false, {"uc": 0.305, "hb": 0.638, "hn": 0.59, "capot": 2.4, "uf": 0.432, "vf": 0.957, "crete": 0.53, "ur": 0.728, "vr": 0.94, "ub": 0.89, "hd": 0.695, "hq": 0.672, "vitre_ar": 1.05, "ceinture_montante": 0.0, "custode": -0.06, "pli_monte": -0.03}],
	# les autres
	"xc60": ["suv", false, {"uc": 0.3, "hb": 0.695, "hn": 0.68, "uf": 0.425, "crete": 0.54, "ur": 0.905, "vr": 0.945, "ub": 0.962, "hd": 0.725, "vitre_ar": 1.6, "ceinture_montante": 0.05, "ceinture_galbe": 4.0, "becquet": 0.18, "feux_ar": [0.8, 0.12, 0.13, -0.26, -0.24], "protege": 0.16}],
	"qashqai3": ["suv", false, {"uc": 0.275, "hb": 0.7, "hn": 0.67, "capot": 2.4, "uf": 0.42, "crete": 0.5, "ur": 0.88, "vr": 0.92, "vitre_ar": 1.2, "ceinture_montante": 0.1, "ceinture_galbe": 2.4, "ailes_noires": true}],
	"fiesta7": ["citadine", false, {"uc": 0.25, "hb": 0.675, "hn": 0.54, "capot": 1.4, "uf": 0.435, "vf": 0.965, "crete": 0.51, "ur": 0.85, "vr": 0.89, "vitre_ar": 0.9, "ceinture_montante": 0.09, "ceinture_galbe": 1.8, "custode": 0.18, "feux_ar": [0.58, 0.05, 0.07, -0.11, -0.08], "plaque_basse": false}],
	"focus4": ["compacte", false, {"uc": 0.262, "hb": 0.64, "hn": 0.56, "uf": 0.435, "crete": 0.5, "ur": 0.87, "vr": 0.92, "vitre_ar": 0.8, "ceinture_montante": 0.08, "ceinture_galbe": 1.6, "custode": 0.24, "becquet": 0.15}],
	"mustang": ["coupe", false, {"uc": 0.365, "hb": 0.66, "hn": 0.64, "capot": 3.4, "uf": 0.505, "ur": 0.72, "vr": 0.93, "ub": 0.915, "hd": 0.735, "hq": 0.74, "pli_monte": 0.03, "becquet": 0.0}],
	"corsa6": ["citadine", false, {"uc": 0.262, "hb": 0.66, "hn": 0.565, "capot": 1.8, "uf": 0.44, "vf": 0.968, "crete": 0.54, "ur": 0.872, "vr": 0.912, "hd": 0.72, "vitre_ar": 1.0, "ceinture_montante": 0.05, "ceinture_galbe": 2.0, "custode": 0.3, "becquet": 0.14, "feux_ar": [0.5, 0.05, 0.06, -0.07, -0.06], "plaque_basse": true}],
	"fiat500": ["mini", false, {"uc": 0.235, "hb": 0.665, "hn": 0.6, "capot": 1.4, "uf": 0.41, "vf": 0.95, "crete": 0.53, "ur": 0.83, "vr": 0.915, "ub": 0.978, "hd": 0.7, "roofW": 0.76, "bombeToit": 0.055, "vitre_ar": 0.9, "ceinture_montante": 0.03, "becquet": 0.05}],
	"yaris3": ["citadine", false, {"uc": 0.2, "hb": 0.685, "hn": 0.6, "capot": 1.1, "uf": 0.37, "vf": 0.97, "crete": 0.54, "ur": 0.895, "vr": 0.952, "hd": 0.73, "vitre_ar": 1.3, "ceinture_montante": 0.08, "ceinture_galbe": 1.3, "custode": 0.26, "feux_ar": [0.62, 0.05, 0.07, -0.13, -0.07], "plaque_basse": false}],
	"gryaris": ["citadine", false, {"uc": 0.275, "hb": 0.68, "hn": 0.595, "capot": 1.8, "uf": 0.455, "vf": 0.968, "crete": 0.52, "ur": 0.85, "vr": 0.885, "hd": 0.735, "vitre_ar": 0.7, "ceinture_montante": 0.1, "custode": 0.3, "pill": [], "ailes": 0.065, "becquet": 0.17}],
	"gr86": ["coupe", false, {"uc": 0.342, "hb": 0.655, "hn": 0.6, "capot": 2.2, "uf": 0.495, "crete": 0.56, "ur": 0.705, "vr": 0.93, "ub": 0.88, "hd": 0.73, "hq": 0.745}],
	"mx5nd": ["coupe", false, {"uc": 0.38, "hb": 0.68, "hn": 0.62, "capot": 2.1, "uf": 0.52, "vf": 0.965, "crete": 0.59, "ur": 0.69, "vr": 0.95, "ub": 0.81, "hd": 0.725, "hq": 0.7, "custode": 0.0, "eF": 0.5}],
	"model3": ["berline", false, {"uc": 0.262, "hb": 0.655, "hn": 0.58, "capot": 1.5, "uf": 0.43, "vf": 0.965, "crete": 0.51, "ur": 0.7, "vr": 0.93, "ub": 0.905, "hd": 0.735, "hq": 0.73, "vitre_ar": 0.7, "ceinture_montante": 0.03, "custode": -0.28, "nervure": 0.008}],
	"p911": ["arriere", false, {}],
	"cayman": ["centrale", false, {"uc": 0.29, "hb": 0.665, "hn": 0.6, "uf": 0.46, "vf": 0.985, "crete": 0.53, "ur": 0.63, "vr": 0.95, "ub": 0.775, "hd": 0.72, "hq": 0.7}],
	"a110": ["centrale", false, {"uc": 0.3, "hb": 0.67, "hn": 0.595, "capot": 1.9, "uf": 0.475, "crete": 0.55, "ur": 0.65, "vr": 0.955, "ub": 0.79, "hd": 0.71, "hq": 0.665, "eF": 0.48, "eR": 0.3}],
	"huracan": ["centrale", false, {}],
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
