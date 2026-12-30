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
## flanc : famille de flancs (FLANCS)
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

## Familles de flancs : hauteur de l'arête sous la ceinture (epaule), sa saillie (pli), sa pente vers l'arrière (pli_monte), creux des portes,
## ailes plus larges que les portes. Mêmes points de section pour toutes : pas un triangle de plus.
const FLANCS := {
	"haut": {"epaule": 0.075, "pli": 0.018, "pli_monte": 0.015, "creux": 0.028, "ailes": 0.03},          # arête vive juste sous les vitres
	"bas": {"epaule": 0.27, "pli": 0.016, "pli_monte": 0.02, "creux": 0.01, "ailes": 0.026},             # arête à mi-porte, haut de caisse qui rentre
	"montant": {"epaule": 0.19, "pli": 0.016, "pli_monte": 0.2, "creux": 0.026, "ailes": 0.034},         # coup de sabre qui monte vers l'arrière
	"lisse": {"epaule": 0.13, "pli": 0.0, "pli_monte": 0.0, "creux": 0.004, "ailes": 0.012},             # flanc plat, sans arête
	"gonfle": {"epaule": 0.14, "pli": 0.001, "pli_monte": 0.03, "creux": 0.045, "ailes": 0.065},         # portes creusées entre deux ailes larges
}

## Années 1990 et 2000 : arêtes plus carrées, vitres hautes et droites, flancs plats à baguettes, pare-chocs rapportés.
const ANCIENNE := {"roofW": 0.83, "cintre": 0.05, "creux": 0.007, "ailes": 0.014, "pli": 0.004, "pli_monte": 0.01, "epaule": 0.1, "nervure": 0.008, "ceinture_montante": 0.012, "ceinture_galbe": 2.0,
	"vitre_ar": 2.8, "eF": 0.25, "nF": 3.0, "eR": 0.16, "nR": 4.0, "becquet": 0.0, "pare_chocs": [0.065, 0.4, 0.07, 0.36], "aile": [0.032, 0.009], "bas_face": "simple"}

## Modèle → [catégorie, ancienne, écarts].
const MODELES := {
	# Rivancel : vitres en pointe, ceinture qui monte fort
	"clio4": ["citadine", false, {"capot": 1.2, "hq": 0.75, "hd": 0.765, "ub": 0.962, "vr": 0.925, "ur": 0.885, "crete": 0.53, "uf": 0.43, "hn": 0.485, "hb": 0.645, "uc": 0.235, "bas_face": "large", "poigneesAr": false, "custode": 0.26, "vitre_ar": 0.7, "roofW": 0.755, "vf": 0.96, "ceinture_montante": 0.15, "ceinture_galbe": 1.3, "flanc": "montant"}],
	"clio5": ["citadine", false, {"hq": 0.665, "hd": 0.675, "ub": 0.968, "bas_face": "basse", "uc": 0.335, "hb": 0.645, "hn": 0.61, "capot": 3.0, "uf": 0.46, "crete": 0.575, "ur": 0.855, "vr": 0.945, "vitre_ar": 1.3, "ceinture_montante": 0.03, "ceinture_galbe": 2.6, "custode": 0.14, "becquet": 0.16, "feux_ar": [0.44, 0.05, 0.06, -0.06, -0.04], "plaque_basse": false, "roofW": 0.755, "vf": 0.97, "flanc": "haut"}],
	"zoe": ["citadine", false, {"hq": 0.7, "ub": 0.968, "bas_face": "fine", "uc": 0.185, "hb": 0.635, "hn": 0.515, "capot": 1.0, "uf": 0.415, "vf": 0.965, "crete": 0.54, "ur": 0.82, "vr": 0.92, "hd": 0.72, "vitre_ar": 0.9, "ceinture_montante": 0.07, "becquet": 0.09, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.12], "arete": 0.045, "custode": 0.2, "roofW": 0.755, "bombeToit": 0.055, "flanc": "lisse"}],
	"megane3": ["compacte", false, {"capot": 1.15, "hq": 0.75, "ub": 0.955, "uf": 0.425, "hn": 0.47, "hb": 0.66, "uc": 0.235, "bas_face": "basse", "ur": 0.79, "vr": 0.885, "crete": 0.5, "vitre_ar": 0.6, "ceinture_montante": 0.13, "custode": 0.24, "hd": 0.765, "feux_ar": [0.56, 0.05, 0.07, -0.12, -0.05], "plaque_basse": true, "roofW": 0.766, "vf": 0.95, "flanc": "montant"}],
	"meganers": ["compacte", false, {"capot": 1.8, "hq": 0.755, "hd": 0.765, "ub": 0.958, "bas_face": "sport", "uc": 0.315, "hb": 0.66, "hn": 0.565, "uf": 0.465, "ur": 0.685, "vr": 0.93, "crete": 0.51, "vitre_ar": 0.5, "ceinture_montante": 0.11, "custode": -0.05, "pill": [], "becquet": 0.17, "plaque_basse": true, "roofW": 0.766, "vf": 0.955, "flanc": "gonfle"}],
	"captur2": ["suv", false, {"hq": 0.67, "hd": 0.73, "ub": 0.975, "uf": 0.385, "bas_face": "large", "uc": 0.205, "hb": 0.625, "hn": 0.53, "capot": 1.05, "vf": 0.965, "crete": 0.46, "ur": 0.79, "vr": 0.895, "vitre_ar": 0.7, "ceinture_montante": 0.12, "ceinture_galbe": 1.8, "pill": [0.52], "custode": 0.2, "plaque_basse": true, "roofW": 0.768, "flanc": "gonfle"}],
	"kangoo2": ["ludospace", true, {"protege": 0.115, "uc": 0.185, "hb": 0.6, "hn": 0.52, "capot": 1.0, "uf": 0.325, "crete": 0.55, "ur": 0.94, "vr": 0.975, "ub": 0.963, "hd": 0.63, "hq": 0.615, "ceinture_montante": 0.0, "vitre_ar": 3.4, "roofW": 0.822, "vf": 0.975, "custode": 0.12, "flanc": "lisse"}],
	"trafic3": ["fourgon", false, {"ub": 0.966, "flanc": "bas"}],
	"twingo2": ["mini", true, {"uc": 0.19, "hb": 0.6, "hn": 0.5, "capot": 1.0, "uf": 0.38, "vf": 0.975, "ur": 0.88, "vr": 0.955, "feux_ar": [0.76, 0.05, 0.06, -0.16, -0.16], "crete": 0.52, "ub": 0.965, "hd": 0.64, "ceinture_montante": 0.03, "vitre_ar": 1.6, "roofW": 0.846, "hq": 0.63, "custode": 0.16, "flanc": "lisse"}],
	# Carpata : lignes droites, ceinture horizontale
	"sandero": ["citadine", false, {"hq": 0.64, "ub": 0.96, "bas_face": "simple", "uc": 0.27, "hb": 0.62, "hn": 0.6, "capot": 3.6, "uf": 0.37, "vf": 0.978, "crete": 0.54, "ur": 0.925, "vr": 0.952, "hd": 0.645, "roofW": 0.83, "cintre": 0.06, "vitre_ar": 3.0, "ceinture_montante": 0.0, "custode": 0.16, "becquet": 0.0, "eF": 0.36, "nF": 2.6, "plaque_basse": false, "flanc": "bas"}],
	"duster2": ["4x4", false, {"bas_face": "large", "flanc": "gonfle"}],
	"spring": ["mini", false, {"bas_face": "basse", "uc": 0.28, "hb": 0.71, "hn": 0.69, "capot": 3.4, "uf": 0.4, "crete": 0.57, "ur": 0.92, "vr": 0.965, "hd": 0.745, "vitre_ar": 2.8, "ceinture_montante": 0.02, "ceinture_galbe": 4.0, "pill": [0.52], "aile": [0.07, 0.018], "ailes_noires": true, "protege": 0.18, "becquet": 0.1, "ub": 0.955, "hq": 0.74, "roofW": 0.801, "vf": 0.972, "custode": 0.14, "flanc": "bas"}],
	"jogger": ["monospace", false, {"bas_face": "large", "ailes_noires": true, "flanc": "haut"}],
	"logan3": ["berline", false, {"uc": 0.27, "hb": 0.625, "hn": 0.605, "capot": 3.2, "uf": 0.385, "vf": 0.97, "crete": 0.55, "ur": 0.705, "vr": 0.955, "ub": 0.825, "hd": 0.645, "hq": 0.64, "roofW": 0.82, "cintre": 0.055, "vitre_ar": 2.2, "ceinture_montante": 0.0, "custode": -0.02, "fuite": 0.03, "bas_face": "simple", "flanc": "lisse"}],
	# Montbel : ceinture droite qui se relève d'un coup au bout
	"p208": ["citadine", false, {"hq": 0.75, "ub": 0.962, "bas_face": "basse", "uc": 0.28, "hb": 0.655, "hn": 0.565, "capot": 1.7, "uf": 0.455, "crete": 0.545, "ur": 0.72, "vr": 0.915, "hd": 0.76, "vitre_ar": 0.7, "ceinture_montante": 0.1, "ceinture_galbe": 4.5, "custode": 0.0, "becquet": 0.08, "feux_ar": [0.6, 0.05, 0.07, -0.1, -0.05], "plaque_basse": false, "roofW": 0.755, "vf": 0.955, "flanc": "gonfle"}],
	"e208": ["citadine", false, {"bas_face": "fine", "uc": 0.305, "hb": 0.73, "hn": 0.7, "capot": 3.6, "uf": 0.425, "crete": 0.54, "ur": 0.875, "vr": 0.915, "vitre_ar": 1.8, "ceinture_montante": 0.05, "ceinture_galbe": 3.5, "custode": 0.5, "becquet": 0.17, "feux_ar": [0.44, 0.04, 0.05, -0.06, -0.04], "ub": 0.955, "hd": 0.79, "hq": 0.775, "roofW": 0.755, "vf": 0.965, "flanc": "haut"}],
	"p308": ["compacte", false, {"capot": 3.4, "hq": 0.765, "hd": 0.78, "ub": 0.958, "uf": 0.415, "bas_face": "large", "uc": 0.29, "hb": 0.725, "hn": 0.69, "crete": 0.54, "ur": 0.89, "vr": 0.915, "vitre_ar": 2.0, "ceinture_montante": 0.05, "ceinture_galbe": 4.0, "custode": 0.5, "feux_ar": [0.48, 0.05, 0.06, -0.07, -0.05], "plaque_basse": true, "roofW": 0.766, "vf": 0.965, "flanc": "haut"}],
	"p206": ["citadine", true, {"uc": 0.245, "hb": 0.585, "hn": 0.455, "capot": 1.4, "uf": 0.405, "vf": 0.955, "crete": 0.5, "ur": 0.81, "vr": 0.925, "hd": 0.62, "hq": 0.6, "custode": 0.34, "pill": [], "vitre_ar": 1.6, "ceinture_montante": 0.03, "plaque_basse": false, "feux_ar": [0.66, 0.04, 0.05, -0.14, -0.1], "ub": 0.955, "roofW": 0.86, "flanc": "lisse"}],
	"p3008": ["suv", false, {"capot": 4.0, "hq": 0.695, "hd": 0.7, "ub": 0.958, "vr": 0.968, "ur": 0.925, "crete": 0.56, "uf": 0.395, "hn": 0.7, "hb": 0.7, "uc": 0.3, "bas_face": "large", "ailes_noires": true, "protege": 0.26, "aile": [0.085, 0.02], "ceinture_montante": 0.0, "custode": 0.16, "vitre_ar": 3.2, "roofW": 0.83, "vf": 0.975, "cintre": 0.045, "flanc": "bas"}],
	"p2008": ["suv", false, {"hq": 0.775, "hd": 0.785, "ub": 0.955, "bas_face": "basse", "uc": 0.315, "hb": 0.735, "hn": 0.71, "capot": 3.8, "uf": 0.42, "crete": 0.55, "ur": 0.9, "vr": 0.935, "vitre_ar": 1.8, "ceinture_montante": 0.05, "ceinture_galbe": 3.0, "pill": [0.52], "custode": 0.6, "ailes_noires": true, "becquet": 0.1, "roofW": 0.768, "vf": 0.975, "flanc": "haut"}],
	"p508": ["berline", false, {"capot": 1.25, "uc": 0.3, "hb": 0.64, "hn": 0.47, "uf": 0.475, "crete": 0.55, "ur": 0.67, "vr": 0.945, "ub": 0.93, "hd": 0.79, "hq": 0.785, "vitre_ar": 0.6, "ceinture_montante": 0.13, "custode": -0.36, "feux_ar": [0.42, 0.0, 0.01, -0.07, -0.06], "fuite": 0.07, "bas_face": "fine", "roofW": 0.747, "vf": 0.95, "ceinture_galbe": 1.3, "rb": 0.3, "flanc": "montant"}],
	"p301": ["berline", false, {"uc": 0.25, "hb": 0.66, "hn": 0.56, "capot": 2.2, "uf": 0.385, "vf": 0.965, "crete": 0.5, "ur": 0.72, "vr": 0.965, "ub": 0.84, "hd": 0.735, "hq": 0.74, "roofW": 0.792, "vitre_ar": 1.6, "ceinture_montante": 0.05, "ceinture_galbe": 4.0, "custode": -0.04, "fuite": 0.08, "bas_face": "large", "flanc": "bas"}],
	"partner2": ["ludospace", true, {"hq": 0.64, "hd": 0.645, "ub": 0.975, "crete": 0.48, "uc": 0.235, "hb": 0.64, "hn": 0.615, "capot": 2.6, "uf": 0.335, "ur": 0.94, "vr": 0.945, "vitre_ar": 2.4, "ceinture_montante": 0.02, "protege": 0.16, "ailes_noires": true, "roofW": 0.822, "vf": 0.975, "custode": 0.2, "flanc": "bas"}],
	# Javelle : formes en galet
	"c3": ["citadine", false, {"hq": 0.69, "ub": 0.972, "bas_face": "fine", "uc": 0.215, "hb": 0.665, "hn": 0.635, "capot": 2.4, "uf": 0.345, "vf": 0.975, "crete": 0.46, "ur": 0.87, "vr": 0.955, "hd": 0.7, "roofW": 0.83, "arete": 0.055, "bombeToit": 0.055, "vitre_ar": 1.7, "ceinture_montante": 0.02, "ceinture_galbe": 2.0, "custode": 0.2, "becquet": 0.06, "eF": 0.5, "nF": 2.1, "feux_ar": [0.68, 0.05, 0.06, -0.13, -0.13], "plaque_basse": false, "flanc": "bas"}],
	"c1": ["mini", false, {"bas_face": "simple", "uc": 0.215, "hb": 0.64, "hn": 0.545, "capot": 1.3, "uf": 0.39, "vf": 0.96, "crete": 0.66, "ur": 0.945, "vr": 0.97, "vitre_ar": 1.1, "ceinture_montante": 0.15, "ceinture_galbe": 1.4, "pill": [0.52], "ub": 0.97, "hd": 0.765, "roofW": 0.801, "hq": 0.75, "custode": 0.2, "flanc": "montant"}],
	"berlingo3": ["ludospace", false, {"hq": 0.68, "hd": 0.7, "ub": 0.955, "crete": 0.52, "bas_face": "basse", "uc": 0.175, "hb": 0.62, "hn": 0.53, "capot": 1.0, "uf": 0.345, "vf": 0.97, "ur": 0.85, "vr": 0.935, "vitre_ar": 1.4, "ceinture_montante": 0.11, "ceinture_galbe": 3.0, "roofW": 0.897, "custode": 0.16, "flanc": "haut"}],
	# Wolfen : tout à l'horizontale, montants droits
	"golf4": ["compacte", true, {"capot": 2.2, "uc": 0.285, "hb": 0.6, "hn": 0.53, "uf": 0.39, "vf": 0.975, "crete": 0.54, "ur": 0.915, "vr": 0.949, "ub": 0.94, "hd": 0.63, "hq": 0.625, "custode": 0.5, "feux_ar": [0.7, 0.04, 0.05, -0.11, -0.11], "ceinture_montante": 0.0, "vitre_ar": 3.0, "roofW": 0.856, "flanc": "lisse"}],
	"golf7": ["compacte", false, {"capot": 2.8, "hq": 0.685, "hd": 0.69, "ub": 0.955, "uc": 0.265, "bas_face": "fine", "hb": 0.655, "hn": 0.62, "uf": 0.39, "vf": 0.972, "crete": 0.56, "ur": 0.925, "vr": 0.965, "vitre_ar": 2.6, "ceinture_montante": 0.0, "custode": 0.45, "cintre": 0.06, "roofW": 0.796, "flanc": "bas"}],
	"golfgti": ["compacte", false, {"capot": 1.3, "hq": 0.69, "hd": 0.7, "ub": 0.972, "uc": 0.25, "bas_face": "sport", "hb": 0.62, "hn": 0.49, "uf": 0.43, "vf": 0.955, "crete": 0.66, "ur": 0.945, "vr": 0.955, "vitre_ar": 1.6, "ceinture_montante": 0.07, "custode": 0.38, "becquet": 0.17, "plaque_basse": true, "roofW": 0.766, "flanc": "montant"}],
	"polo6": ["citadine", false, {"ub": 0.952, "bas_face": "large", "uc": 0.285, "hb": 0.655, "hn": 0.62, "capot": 2.6, "uf": 0.415, "vf": 0.972, "crete": 0.54, "ur": 0.935, "vr": 0.948, "hd": 0.69, "hq": 0.685, "vitre_ar": 2.8, "ceinture_montante": 0.01, "custode": 0.36, "becquet": 0.1, "feux_ar": [0.56, 0.05, 0.06, -0.09, -0.08], "plaque_basse": false, "roofW": 0.82, "flanc": "haut"}],
	"passat8": ["berline", false, {"capot": 2.2, "uc": 0.285, "hb": 0.605, "hn": 0.55, "uf": 0.415, "crete": 0.58, "ur": 0.8, "vr": 0.955, "ub": 0.865, "hd": 0.62, "hq": 0.625, "vitre_ar": 1.8, "ceinture_montante": 0.0, "custode": 0.02, "fuite": 0.05, "bas_face": "fine", "roofW": 0.747, "vf": 0.96, "flanc": "lisse"}],
	"passat8sw": ["break", false, {"capot": 1.7, "hq": 0.64, "hd": 0.645, "ub": 0.968, "crete": 0.58, "uf": 0.425, "hn": 0.535, "hb": 0.615, "uc": 0.29, "bas_face": "fine", "vitre_ar": 2.6, "ceinture_montante": 0.0, "ur": 0.955, "vr": 0.965, "vf": 0.958, "custode": 0.12, "flanc": "bas"}],
	"tiguan2": ["suv", false, {"capot": 1.7, "hq": 0.68, "uc": 0.215, "bas_face": "fine", "hb": 0.655, "hn": 0.575, "uf": 0.345, "crete": 0.55, "ur": 0.93, "vr": 0.95, "ub": 0.972, "hd": 0.69, "roofW": 0.82, "vitre_ar": 2.8, "ceinture_montante": 0.0, "ailes_noires": false, "custode": 0.12, "vf": 0.972, "pill": [0.5, 0.77], "flanc": "lisse"}],
	# Bohéma : arêtes vives, toits longs
	"octavia4": ["break", false, {"capot": 1.8, "hq": 0.73, "hd": 0.745, "ub": 0.985, "uf": 0.43, "bas_face": "basse", "uc": 0.26, "hb": 0.655, "hn": 0.59, "crete": 0.53, "ur": 0.855, "vr": 0.905, "vitre_ar": 0.9, "ceinture_montante": 0.08, "becquet": 0.17, "plaque_basse": false, "vf": 0.955, "custode": 0.2, "flanc": "montant"}],
	"fabia4": ["citadine", false, {"hq": 0.67, "bas_face": "basse", "uc": 0.25, "hb": 0.615, "hn": 0.53, "capot": 1.8, "uf": 0.42, "crete": 0.7, "ur": 0.95, "vr": 0.956, "ub": 0.985, "hd": 0.68, "vitre_ar": 1.4, "ceinture_montante": 0.05, "ceinture_galbe": 2.5, "custode": 0.12, "pill": [0.52, 0.79], "becquet": 0.15, "feux_ar": [0.54, 0.05, 0.06, -0.08, -0.05], "plaque_basse": false, "roofW": 0.757, "vf": 0.945, "flanc": "montant"}],
	# Ringel : toit tendu, arrière court
	"a3_8y": ["compacte", false, {"capot": 2.6, "hq": 0.65, "ub": 0.965, "bas_face": "basse", "uc": 0.295, "hb": 0.65, "hn": 0.605, "uf": 0.445, "crete": 0.54, "ur": 0.8, "vr": 0.935, "hd": 0.67, "vitre_ar": 0.95, "ceinture_montante": 0.01, "custode": 0.24, "roofW": 0.766, "vf": 0.96, "flanc": "haut"}],
	"rs3": ["compacte", false, {"hq": 0.75, "ub": 0.958, "bas_face": "sport", "uc": 0.34, "hb": 0.695, "hn": 0.66, "capot": 3.4, "uf": 0.47, "crete": 0.575, "ur": 0.865, "vr": 0.935, "hd": 0.755, "vitre_ar": 1.0, "ceinture_montante": 0.04, "custode": 0.36, "becquet": 0.16, "plaque_basse": true, "roofW": 0.768, "vf": 0.96, "flanc": "gonfle"}],
	"a4b9": ["berline", false, {"uc": 0.3, "hb": 0.68, "hn": 0.64, "capot": 3.2, "uf": 0.45, "crete": 0.55, "ur": 0.665, "vr": 0.94, "ub": 0.86, "hd": 0.7, "hq": 0.705, "vitre_ar": 1.0, "fuite": 0.1, "bas_face": "basse", "ceinture_montante": 0.02, "custode": -0.16, "roofW": 0.747, "vf": 0.955, "flanc": "haut"}],
	"a6c8": ["berline", false, {"uc": 0.27, "hb": 0.63, "hn": 0.52, "capot": 1.5, "uf": 0.455, "vf": 0.955, "crete": 0.54, "ur": 0.72, "vr": 0.93, "ub": 0.95, "hd": 0.74, "hq": 0.735, "vitre_ar": 0.7, "custode": -0.22, "fuite": 0.09, "bas_face": "large", "ceinture_montante": 0.08, "roofW": 0.747, "flanc": "montant"}],
	"a8d5": ["berline", false, {"uc": 0.25, "hb": 0.63, "hn": 0.59, "capot": 2.8, "uf": 0.39, "vf": 0.968, "crete": 0.55, "ur": 0.73, "vr": 0.945, "ub": 0.9, "hd": 0.68, "hq": 0.67, "pill": [0.5, 0.745], "vitre_ar": 1.4, "custode": -0.08, "fuite": 0.09, "bas_face": "large", "ceinture_montante": 0.01, "roofW": 0.747, "flanc": "bas"}],
	# Isarwerk : long capot, cabine reculée
	"bmw320d": ["berline", false, {"uc": 0.415, "hb": 0.7, "hn": 0.675, "capot": 4.0, "uf": 0.515, "crete": 0.62, "ur": 0.765, "vr": 0.92, "ub": 0.855, "hd": 0.705, "hq": 0.705, "vitre_ar": 1.4, "ceinture_montante": 0.0, "fuite": 0.07, "bas_face": "basse", "roofW": 0.749, "vf": 0.94, "custode": -0.02, "flanc": "haut"}],
	"m3g80": ["berline", false, {"uc": 0.365, "hb": 0.675, "hn": 0.615, "capot": 2.4, "uf": 0.485, "crete": 0.57, "ur": 0.715, "vr": 0.925, "ub": 0.875, "hd": 0.745, "hq": 0.785, "vitre_ar": 1.0, "pare_chocs": [0.035, 0.4, 0.055, 0.42], "fuite": 0.13, "bas_face": "sport", "ceinture_montante": 0.06, "custode": -0.1, "roofW": 0.747, "vf": 0.95, "flanc": "gonfle"}],
	"bmw520d": ["berline", false, {"uc": 0.365, "hb": 0.6, "hn": 0.595, "capot": 3.0, "uf": 0.465, "crete": 0.6, "ur": 0.755, "vr": 0.96, "ub": 0.855, "hd": 0.665, "hq": 0.67, "vitre_ar": 1.6, "custode": -0.02, "fuite": 0.04, "bas_face": "fine", "ceinture_montante": 0.0, "roofW": 0.747, "vf": 0.955, "flanc": "bas"}],
	"bmw520dt": ["break", false, {"hq": 0.705, "hd": 0.71, "crete": 0.6, "hn": 0.65, "bas_face": "fine", "uc": 0.36, "hb": 0.685, "capot": 3.4, "uf": 0.485, "ur": 0.895, "vr": 0.93, "ub": 0.955, "vitre_ar": 1.2, "ceinture_montante": 0.01, "vf": 0.955, "custode": 0.18, "flanc": "haut"}],
	"serie7": ["berline", false, {"uc": 0.35, "hb": 0.69, "hn": 0.665, "capot": 3.6, "uf": 0.455, "vf": 0.96, "crete": 0.59, "ur": 0.785, "vr": 0.965, "ub": 0.88, "hd": 0.71, "hq": 0.715, "pill": [0.5, 0.745], "vitre_ar": 2.0, "custode": 0.0, "ceinture_montante": 0.0, "fuite": 0.04, "bas_face": "basse", "roofW": 0.747, "flanc": "haut"}],
	# Sternau : arcs, malle basse
	"classea": ["compacte", false, {"hq": 0.62, "ub": 0.955, "bas_face": "basse", "uc": 0.215, "hb": 0.625, "hn": 0.53, "capot": 1.2, "uf": 0.44, "crete": 0.54, "ur": 0.855, "vr": 0.93, "hd": 0.665, "vitre_ar": 0.9, "ceinture_montante": 0.01, "custode": 0.2, "eF": 0.42, "feux_ar": [0.46, 0.04, 0.05, -0.07, -0.06], "roofW": 0.766, "vf": 0.955, "flanc": "lisse"}],
	"c220d": ["berline", false, {"uc": 0.285, "hb": 0.61, "hn": 0.49, "capot": 1.15, "uf": 0.45, "crete": 0.53, "ur": 0.655, "vr": 0.935, "ub": 0.875, "hd": 0.665, "hq": 0.56, "dos": 1.6, "vitre_ar": 0.7, "custode": -0.16, "ceinture_montante": 0.0, "fuite": 0.1, "bas_face": "basse", "roofW": 0.744, "vf": 0.94, "bombeToit": 0.055, "flanc": "lisse"}],
	"classe_e": ["berline", false, {"uc": 0.31, "hb": 0.625, "hn": 0.58, "capot": 1.8, "uf": 0.44, "crete": 0.53, "ur": 0.7, "vr": 0.945, "ub": 0.85, "hd": 0.655, "hq": 0.62, "dos": 1.6, "vitre_ar": 0.9, "ceinture_montante": 0.0, "fuite": 0.05, "bas_face": "large", "custode": -0.1, "roofW": 0.747, "vf": 0.95, "flanc": "gonfle"}],
	"classe_e_break": ["break", false, {"capot": 1.2, "crete": 0.54, "bas_face": "large", "uc": 0.31, "hb": 0.605, "hn": 0.5, "uf": 0.44, "ur": 0.85, "vr": 0.93, "ub": 0.975, "hd": 0.65, "hq": 0.62, "vitre_ar": 0.8, "ceinture_montante": 0.0, "becquet": 0.1, "vf": 0.945, "custode": 0.15, "flanc": "gonfle"}],
	"classe_s": ["berline", false, {"uc": 0.26, "hb": 0.6, "hn": 0.5, "capot": 1.15, "uf": 0.42, "vf": 0.95, "crete": 0.57, "ur": 0.755, "vr": 0.93, "ub": 0.92, "hd": 0.64, "hq": 0.57, "dos": 1.7, "pill": [0.5, 0.745], "vitre_ar": 0.9, "ceinture_montante": 0.0, "custode": -0.14, "fuite": 0.07, "bas_face": "fine", "roofW": 0.747, "flanc": "montant"}],
	# les autres
	"xc60": ["suv", false, {"capot": 3.6, "hq": 0.715, "bas_face": "fine", "uc": 0.37, "hb": 0.685, "hn": 0.65, "uf": 0.485, "crete": 0.57, "ur": 0.78, "vr": 0.955, "ub": 0.98, "hd": 0.72, "vitre_ar": 0.8, "ceinture_montante": 0.03, "ceinture_galbe": 4.0, "becquet": 0.18, "feux_ar": [0.8, 0.12, 0.13, -0.26, -0.24], "protege": 0.16, "custode": 0.16, "roofW": 0.769, "vf": 0.965, "flanc": "montant"}],
	"qashqai3": ["suv", false, {"becquet": 0.08, "hq": 0.7, "hd": 0.72, "ub": 0.962, "bas_face": "basse", "uc": 0.225, "hb": 0.645, "hn": 0.525, "capot": 1.0, "uf": 0.43, "crete": 0.545, "ur": 0.845, "vr": 0.92, "vitre_ar": 0.9, "ceinture_montante": 0.09, "ceinture_galbe": 2.4, "ailes_noires": true, "custode": 0.26, "roofW": 0.768, "vf": 0.955, "bombeToit": 0.055, "flanc": "bas"}],
	"fiesta7": ["citadine", false, {"hq": 0.62, "hd": 0.68, "ub": 0.97, "bas_face": "large", "uc": 0.215, "hb": 0.625, "hn": 0.51, "capot": 1.1, "uf": 0.4, "vf": 0.965, "crete": 0.45, "ur": 0.775, "vr": 0.885, "vitre_ar": 0.9, "ceinture_montante": 0.06, "ceinture_galbe": 1.8, "custode": 0.14, "feux_ar": [0.58, 0.05, 0.07, -0.11, -0.08], "plaque_basse": false, "roofW": 0.755, "flanc": "gonfle"}],
	"focus4": ["compacte", false, {"capot": 2.0, "hq": 0.755, "hd": 0.765, "ub": 0.968, "bas_face": "basse", "uc": 0.27, "hb": 0.635, "hn": 0.56, "uf": 0.41, "crete": 0.51, "ur": 0.86, "vr": 0.905, "vitre_ar": 0.8, "ceinture_montante": 0.15, "ceinture_galbe": 1.6, "custode": 0.16, "becquet": 0.15, "roofW": 0.766, "vf": 0.965, "flanc": "bas"}],
	"mustang": ["coupe", false, {"uc": 0.362, "hb": 0.647, "hn": 0.633, "capot": 3.54, "uf": 0.498, "crete": 0.593, "ur": 0.701, "vr": 0.953, "ub": 0.908, "hd": 0.685, "hq": 0.664, "dos": 1.0, "vitre_ar": 0.85, "bas_face": "basse", "fuite": 0.09, "custode": -0.07, "flanc": "gonfle"}],
	"corsa6": ["citadine", false, {"hq": 0.66, "ub": 0.95, "bas_face": "fine", "uc": 0.31, "hb": 0.665, "hn": 0.53, "capot": 1.3, "uf": 0.47, "vf": 0.96, "crete": 0.57, "ur": 0.84, "vr": 0.915, "hd": 0.7, "vitre_ar": 1.0, "ceinture_montante": 0.09, "ceinture_galbe": 2.0, "custode": 0.44, "becquet": 0.14, "feux_ar": [0.5, 0.05, 0.06, -0.07, -0.06], "plaque_basse": true, "roofW": 0.755, "flanc": "montant"}],
	"fiat500": ["mini", false, {"bas_face": "simple", "uc": 0.245, "hb": 0.67, "hn": 0.6, "capot": 1.5, "uf": 0.42, "vf": 0.95, "crete": 0.5, "ur": 0.77, "vr": 0.9, "ub": 0.975, "hd": 0.7, "roofW": 0.741, "bombeToit": 0.055, "vitre_ar": 0.9, "ceinture_montante": 0.02, "becquet": 0.05, "hq": 0.66, "custode": 0.16, "flanc": "gonfle"}],
	"yaris3": ["citadine", false, {"hq": 0.73, "ub": 0.975, "bas_face": "basse", "uc": 0.19, "hb": 0.665, "hn": 0.57, "capot": 1.1, "uf": 0.355, "vf": 0.975, "crete": 0.5, "ur": 0.9, "vr": 0.96, "hd": 0.75, "vitre_ar": 1.2, "ceinture_montante": 0.1, "ceinture_galbe": 1.3, "custode": 0.22, "feux_ar": [0.62, 0.05, 0.07, -0.13, -0.07], "plaque_basse": false, "roofW": 0.755, "flanc": "bas"}],
	"gryaris": ["citadine", false, {"hq": 0.765, "ub": 0.955, "bas_face": "sport", "uc": 0.3, "hb": 0.7, "hn": 0.625, "capot": 2.4, "uf": 0.475, "vf": 0.96, "crete": 0.52, "ur": 0.7, "vr": 0.9359999999999999, "hd": 0.775, "vitre_ar": 0.6, "ceinture_montante": 0.08, "custode": -0.02, "pill": [], "becquet": 0.17, "flanc": "gonfle"}],
	"gr86": ["coupe", false, {"uc": 0.313, "hb": 0.647, "hn": 0.565, "capot": 1.732, "uf": 0.466, "crete": 0.529, "ur": 0.617, "vr": 0.956, "ub": 0.944, "hd": 0.72, "hq": 0.69, "dos": 1.3, "vitre_ar": 0.55, "bas_face": "sport", "fuite": 0.12, "custode": -0.07, "flanc": "montant"}],
	"mx5nd": ["coupe", false, {"uc": 0.37, "hb": 0.67, "hn": 0.573, "capot": 1.433, "uf": 0.506, "vf": 0.965, "crete": 0.586, "ur": 0.68, "vr": 0.949, "ub": 0.789, "hd": 0.66, "hq": 0.585, "dos": 1.6, "custode": 0.02, "eF": 0.5, "eR": 0.34, "nR": 2.4, "bas_face": "sport", "fuite": 0.13, "flanc": "lisse"}],
	"model3": ["berline", false, {"uc": 0.215, "hb": 0.64, "hn": 0.535, "capot": 1.35, "uf": 0.42, "vf": 0.96, "crete": 0.5, "ur": 0.62, "vr": 0.945, "ub": 0.915, "hd": 0.75, "hq": 0.7, "vitre_ar": 0.7, "ceinture_montante": 0.05, "custode": -0.3, "nervure": 0.008, "fuite": 0.06, "bas_face": "fine", "roofW": 0.747, "flanc": "lisse"}],
	"p911": ["arriere", false, {"flanc": "gonfle"}],
	"cayman": ["centrale", false, {"capot": 2.169, "uc": 0.273, "hb": 0.638, "hn": 0.558, "uf": 0.417, "vf": 0.98, "crete": 0.501, "ur": 0.56, "vr": 0.958, "ub": 0.767, "hd": 0.768, "hq": 0.585, "dos": 1.4, "roofW": 0.725, "ceinture_montante": 0.02, "aile": [0.05, 0.012], "vitre_ar": 0.775, "flanc": "lisse"}],
	"a110": ["centrale", false, {"uc": 0.29, "hb": 0.643, "hn": 0.554, "capot": 1.0, "uf": 0.475, "crete": 0.512, "ur": 0.635, "vr": 0.933, "ub": 0.855, "hd": 0.689, "hq": 0.636, "dos": 1.8, "eF": 0.5, "eR": 0.34, "nR": 2.4, "vitre_ar": 0.55, "roofW": 0.74, "ceinture_montante": 0.065, "flanc": "haut"}],
	"huracan": ["centrale", false, {"capot": 2.446, "hq": 0.662, "hd": 0.806, "ub": 0.722, "vr": 0.947, "ur": 0.569, "crete": 0.465, "uf": 0.415, "hn": 0.558, "hb": 0.679, "uc": 0.194, "ceinture_montante": 0.065, "vitre_ar": 0.775, "flanc": "montant"}],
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
	f.merge(FLANCS.get(f.get("flanc", ""), {}), true)
	return f
