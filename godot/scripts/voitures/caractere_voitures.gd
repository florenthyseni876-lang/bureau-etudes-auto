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
	"clio5": {"lampe": {"xi": 0.42, "xo": 0.985, "h": 0.068, "mont": 0.065, "tour": 0.28}, "jonc_vitrage": "bas"},
	# Noroît VII : optiques rectangulaires et horizontales, calandre fine dans leur prolongement
	"golf7": {"lampe": {"xi": 0.33, "h": 0.085, "mont": 0.0, "tour": 0.12}},
	# 38 II : optiques très fines et étirées sur l'aile, jonc chromé tout autour des vitres
	"p308": {"lampe": {"xi": 0.40, "xo": 0.985, "h": 0.058, "mont": 0.07, "tour": 0.27}, "jonc_vitrage": "tour"},
	# Galet II : optiques arrondies, toit blanc, feux arrière dans les ailes
	"c3": {"visage": "std", "airbump": false, "lampe": {"xi": 0.4, "xo": 0.95, "h": 0.105, "mont": 0.02, "tour": 0.12}, "toit_contraste": "#ececea", "queue": "enveloppe", "feuXi": 0.6},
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
	"corsa6": {"lampe": {"h": 0.07, "mont": 0.05, "tour": 0.22}},
	# optiques à fond clair et paraboles : modèles des années 1990 et 2000 (et utilitaires)
	"p206": {"lampe": {"clair": true, "h": 0.11, "tour": 0.24}},
	"golf4": {"lampe": {"clair": true}},
	"kangoo2": {"lampe": {"clair": true}},
	"partner2": {"lampe": {"clair": true}},
	"twingo2": {"sourire": 0.0, "lampe": {"clair": true}},
}

## Familles de phares : la même dans une catégorie ne sert qu'à un modèle ou deux, jamais avec les mêmes feux arrière.
##   etage : filet de lumière en haut, projecteurs dessous · double : deux optiques rondes · les autres : dimensions (VisageVoiture.VISAGES)
const REGARDS := {
	"fin": {"xi": 0.36, "xo": 0.985, "h": 0.052, "mont": 0.05, "tour": 0.3},
	"bandeau": {"xi": 0.3, "xo": 0.97, "h": 0.08, "mont": 0.0, "tour": 0.14},
	"haut": {"xi": 0.54, "xo": 0.965, "h": 0.165, "mont": 0.0, "tour": 0.1},
	"carre": {"xi": 0.66, "xo": 0.955, "h": 0.14, "mont": 0.0, "tour": 0.0},
	"vertical": {"xi": 0.73, "xo": 0.945, "h": 0.22, "mont": 0.015, "tour": 0.06},
	"amande": {"xi": 0.45, "xo": 0.985, "h": 0.13, "mont": 0.085, "tour": 0.32},
	"tombant": {"xi": 0.42, "xo": 0.975, "h": 0.105, "mont": -0.045, "tour": 0.2},
	"rond": {"rond": 0.085, "xi": 0.5, "xo": 0.88, "h": 0.16},
	"double": {"rond": 0.062, "double": true, "xi": 0.42, "xo": 0.98, "h": 0.12},
	"etage": {"etage": true, "xi": 0.4, "xo": 0.985, "h": 0.036, "mont": 0.03, "tour": 0.26},
}

## Familles de feux arrière : feux_ar (GabaritsVoiture), barre d'un feu à l'autre, ou ronds (un ou deux par côté).
const ARRIERES := {
	"fil": {"feux_ar": [0.34, 0.02, 0.03, -0.03, -0.025]},
	"barre": {"feux_ar": [0.5, 0.03, 0.04, -0.05, -0.045], "barre": true},
	"colonne": {"feux_ar": [0.8, 0.07, 0.08, -0.27, -0.25]},
	"pave": {"feux_ar": [0.6, 0.04, 0.05, -0.12, -0.12]},
	"releve": {"feux_ar": [0.5, -0.045, 0.04, -0.045, -0.105]},
	"pointe": {"feux_ar": [0.56, 0.04, 0.07, -0.2, -0.02]},
	"disque": {"feux_ronds": 1},
	"ronds": {"feux_ronds": 2},
}

## Hauteur de la calandre (m, avant le dessin de la marque).
const BOUCHES := {"grande": 0.185, "petite": 0.05}

## Modèle → regard, bouche, arrière, jante (RouesVoiture.JANTES ; sans jante : celle de sa gamme) et toit contrasté.
const TRAITS := {
	"clio4": {"regard": "amande", "arriere": "pave", "jante": "a5"},
	"clio5": {"regard": "fin", "bouche": "petite", "arriere": "barre", "jante": "a10"},
	"zoe": {"regard": "rond", "bouche": "petite", "arriere": "disque", "jante": "turbine", "toit_contraste": "#ececea"},
	"sandero": {"regard": "haut", "bouche": "grande", "arriere": "colonne"},
	"p208": {"regard": "etage", "bouche": "petite", "arriere": "pointe", "jante": "enjo", "toit_contraste": "#141518"},
	"e208": {"regard": "bandeau", "arriere": "fil", "jante": "etoile5", "toit_contraste": "#141518"},
	"p206": {"regard": "tombant", "arriere": "pave"},
	"c3": {"regard": "double", "bouche": "petite", "arriere": "releve", "jante": "enjo", "toit_contraste": "#ececea"},
	"polo6": {"regard": "haut", "bouche": "grande", "arriere": "fil", "jante": "a7"},
	"fabia4": {"regard": "carre", "arriere": "pointe"},
	"fiesta7": {"regard": "tombant", "bouche": "grande", "arriere": "colonne", "jante": "a10"},
	"corsa6": {"regard": "fin", "bouche": "petite", "arriere": "releve", "jante": "etoile5", "toit_contraste": "#141518"},
	"yaris3": {"regard": "vertical", "bouche": "petite", "arriere": "pave"},
	"gryaris": {"regard": "double", "arriere": "ronds", "jante": "tw5", "toit_contraste": "#141518"},
	"megane3": {"regard": "tombant", "bouche": "grande", "arriere": "releve", "jante": "a5"},
	"meganers": {"regard": "fin", "arriere": "barre", "jante": "tw5", "toit_contraste": "#141518"},
	"p308": {"regard": "haut", "bouche": "grande", "arriere": "pointe", "jante": "a10"},
	"golf4": {"regard": "carre", "arriere": "pave"},
	"golf7": {"regard": "haut", "bouche": "petite", "arriere": "fil", "jante": "a7"},
	"golfgti": {"regard": "etage", "arriere": "colonne", "jante": "etoile5"},
	"a3_8y": {"regard": "amande", "bouche": "petite", "arriere": "releve", "jante": "multi10"},
	"rs3": {"regard": "carre", "arriere": "ronds", "jante": "tw5"},
	"classea": {"regard": "bandeau", "bouche": "petite", "arriere": "fil", "jante": "concave"},
	"focus4": {"regard": "vertical", "bouche": "grande", "arriere": "colonne", "jante": "a5"},
	"captur2": {"regard": "etage", "bouche": "grande", "arriere": "barre", "jante": "a10", "toit_contraste": "#141518"},
	"p3008": {"regard": "carre", "arriere": "fil", "jante": "turbine"},
	"p2008": {"regard": "amande", "bouche": "petite", "arriere": "pointe", "jante": "a5", "toit_contraste": "#141518"},
	"tiguan2": {"regard": "bandeau", "bouche": "grande", "arriere": "releve", "jante": "a7"},
	"xc60": {"regard": "haut", "arriere": "pave", "jante": "a10"},
	"qashqai3": {"regard": "fin", "arriere": "pave", "jante": "multi10"},
	"duster2": {"regard": "rond", "bouche": "petite", "arriere": "pave", "jante": "rally"},
	"kangoo2": {"regard": "haut", "bouche": "grande", "arriere": "colonne"},
	"partner2": {"regard": "carre", "arriere": "colonne", "jante": "enjo"},
	"berlingo3": {"regard": "amande", "bouche": "grande", "arriere": "pave", "jante": "etoile5", "toit_contraste": "#7d8288"},
	"twingo2": {"arriere": "colonne"},
	"c1": {"regard": "vertical", "bouche": "petite", "arriere": "pointe", "jante": "enjo", "toit_contraste": "#141518"},
	"spring": {"regard": "bandeau", "bouche": "petite", "arriere": "fil"},
	"fiat500": {"jante": "a10", "toit_contraste": "#ececea"},
	"trafic3": {"regard": "haut", "bouche": "grande", "arriere": "colonne"},
	"jogger": {"regard": "vertical", "bouche": "grande", "arriere": "colonne", "jante": "a5"},
	"logan3": {"regard": "haut", "bouche": "grande", "arriere": "pave"},
	"p508": {"regard": "fin", "arriere": "fil", "jante": "a10"},
	"p301": {"regard": "tombant", "bouche": "grande", "arriere": "pointe", "jante": "enjo"},
	"passat8": {"regard": "bandeau", "bouche": "petite", "arriere": "colonne", "jante": "a7"},
	"a4b9": {"regard": "carre", "bouche": "petite", "arriere": "releve", "jante": "multi10"},
	"a6c8": {"regard": "etage", "bouche": "grande", "arriere": "fil", "jante": "tw5"},
	"a8d5": {"regard": "fin", "arriere": "pave", "jante": "concave"},
	"bmw320d": {"regard": "amande", "bouche": "petite", "arriere": "pave", "jante": "etoile5"},
	"m3g80": {"regard": "tombant", "arriere": "fil", "jante": "tw5"},
	"bmw520d": {"regard": "haut", "bouche": "grande", "arriere": "pointe", "jante": "a10"},
	"serie7": {"regard": "etage", "arriere": "barre", "jante": "turbine"},
	"c220d": {"regard": "fin", "bouche": "petite", "arriere": "releve", "jante": "a5"},
	"classe_e": {"regard": "carre", "bouche": "grande", "arriere": "fil", "jante": "a7"},
	"classe_s": {"regard": "amande", "bouche": "grande", "arriere": "pointe", "jante": "multi10"},
	"model3": {"regard": "bandeau", "jante": "concave"},
	"passat8sw": {"regard": "bandeau", "bouche": "grande", "arriere": "pointe", "jante": "a7"},
	"octavia4": {"regard": "carre", "bouche": "grande", "arriere": "barre", "jante": "a10"},
	"bmw520dt": {"regard": "fin", "arriere": "pave", "jante": "etoile5"},
	"classe_e_break": {"regard": "tombant", "arriere": "releve", "jante": "a5"},
	"mustang": {"regard": "carre", "bouche": "grande", "arriere": "pave", "jante": "rally"},
	"gr86": {"regard": "amande", "bouche": "grande", "arriere": "releve", "jante": "tw5"},
	"mx5nd": {"regard": "fin", "bouche": "petite", "arriere": "fil", "jante": "etoile5"},
}

const PROFONDES := ["lampe", "calandre", "prise"]


## Fusionne les retouches d'un modèle dans ses paramètres de forme.
static func appliquer(f: Dictionary, id: String) -> void:
	var g := GabaritsVoiture.de(id)
	if not g.is_empty():
		f.merge(g, true)
		f["toit_en_arc"] = true
	var r: Dictionary = RETOUCHES.get(id, {})
	for k: String in r:
		if PROFONDES.has(k) and f.get(k) is Dictionary:
			var d: Dictionary = (f[k] as Dictionary).duplicate()
			d.merge(r[k], true)
			f[k] = d
		else:
			f[k] = r[k]
	var t: Dictionary = TRAITS.get(id, {})
	if t.has("regard"):
		var l: Dictionary = {"rond": 0.0}
		if (f.get("lampe", {}) as Dictionary).get("clair", false):
			l["clair"] = true
		l.merge(REGARDS[t.regard], true)
		f["lampe"] = l
	if t.has("arriere"):
		for k: String in ["feux_ar", "queue"]:
			f.erase(k)
		f.merge(ARRIERES[t.arriere], true)
	if t.has("bouche"):
		var cal: Dictionary = (f.get("calandre", {}) as Dictionary).duplicate()
		cal.merge({"h": BOUCHES[t.bouche]}, true)
		f["calandre"] = cal
	if t.has("toit_contraste"):
		f["toit_contraste"] = t.toit_contraste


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
