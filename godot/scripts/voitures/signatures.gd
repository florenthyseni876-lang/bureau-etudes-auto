class_name SignaturesVoiture
extends RefCounted
## Signature de chaque marque inventée (outils/noms_inspires.json) : une forme de calandre et un dessin de feux à elle, repris sur
## toute sa gamme. Aucun signe distinctif d'un vrai constructeur : ni emblème, ni calandre, ni signature lumineuse connus.
## Les modèles gardent leurs dimensions (hauteur d'optique, débord sur l'aile, ampleur de calandre) ; la marque donne le dessin.
##
##   modeles  : identifiants internes de la gamme
##   dit      : la signature en une phrase
##   calandre : ouvertures [haut, hauteur, demi-largeur en haut, en bas, garniture, côtés] en parts de la calandre du modèle ;
##              garniture : lames | montants | obliques | nid | lisse ; côtés (facultatif) : une ouverture de chaque côté, à partir
##              de cette part de la largeur
##   cadre    : "chrome", "noir" ou "" ; rayon : arrondi des coins (m)
##   jour, queue : traits lumineux [u0, v0, u1, v1, épaisseur facultative] dans l'optique ; u : intérieur → aile, v : haut → bas
##   anneau   : le feu de jour est un anneau autour du projecteur rond ; barre : un trait relie les deux feux arrière

const MARQUES := {
	"Rivancel": {"modeles": ["clio4", "megane3", "kangoo2", "clio5", "captur2", "zoe", "meganers", "trafic3", "twingo2"],
		"dit": "calandre en marche d'escalier, large fente au-dessus d'une plus courte, et feux en équerre tournée vers l'aile",
		"calandre": [[0.0, 0.42, 1.0, 1.0, "lames"], [0.56, 0.44, 0.58, 0.5, "lames"]], "cadre": "noir", "rayon": 0.012,
		"jour": [[0.04, 0.13, 0.95, 0.13], [0.95, 0.13, 0.95, 0.72]], "queue": [[0.05, 0.22, 0.94, 0.22], [0.94, 0.22, 0.94, 0.85]]},
	"Carpata": {"modeles": ["sandero", "duster2", "spring", "jogger", "logan3"],
		"dit": "trois fentes empilées de plus en plus courtes, et deux tirets parallèles dans chaque feu",
		"calandre": [[0.0, 0.26, 1.0, 1.0, "lisse"], [0.37, 0.26, 0.8, 0.8, "lisse"], [0.74, 0.26, 0.6, 0.6, "lisse"]], "cadre": "noir", "rayon": 0.01,
		"jour": [[0.05, 0.16, 0.42, 0.16], [0.05, 0.84, 0.42, 0.84]], "queue": [[0.06, 0.25, 0.62, 0.25], [0.06, 0.75, 0.62, 0.75], [0.8, 0.5, 0.95, 0.5, 0.05]]},
	"Montbel": {"modeles": ["p208", "p308", "partner2", "p206", "p3008", "p2008", "e208", "p508", "p301"],
		"dit": "calandre en éventail refermé, large en haut et étroite en bas, et feux en coche : un trait oblique qui file en bas de l'optique",
		"calandre": [[0.0, 1.0, 1.0, 0.62, "lames"]], "cadre": "noir", "rayon": 0.02,
		"jour": [[0.03, 0.14, 0.2, 0.86], [0.2, 0.86, 0.96, 0.86]], "queue": [[0.05, 0.18, 0.24, 0.82], [0.24, 0.82, 0.95, 0.82]]},
	"Javelle": {"modeles": ["c3", "berlingo3", "c1"],
		"dit": "formes en galet : calandre en gélule cerclée de chrome, optiques très arrondies et feu de jour en sourcil",
		"calandre": [[0.12, 0.62, 0.86, 0.86, "lames"]], "cadre": "chrome", "rayon": 0.06,
		"jour": [[0.06, 0.5, 0.22, 0.24], [0.22, 0.24, 0.5, 0.13], [0.5, 0.13, 0.94, 0.16]], "queue": [[0.07, 0.4, 0.25, 0.7], [0.25, 0.7, 0.55, 0.82], [0.55, 0.82, 0.94, 0.78]]},
	"Wolfen": {"modeles": ["golf7", "tiguan2", "golfgti", "polo6", "golf4", "passat8", "passat8sw"],
		"dit": "tout à l'horizontale : une fente fine d'une optique à l'autre au-dessus d'une grille basse, et un seul trait de lumière en bas du feu",
		"calandre": [[0.0, 0.26, 1.0, 1.0, "lisse"], [0.42, 0.58, 0.92, 0.88, "lames"]], "cadre": "", "rayon": 0.008,
		"jour": [[0.04, 0.87, 0.96, 0.87]], "queue": [[0.05, 0.5, 0.95, 0.5, 0.032]]},
	"Bohéma": {"modeles": ["octavia4", "fabia4"],
		"dit": "calandre à lames obliques qui s'ouvrent depuis le milieu, et trois facettes carrées dans chaque feu",
		"calandre": [[0.0, 1.0, 0.8, 0.95, "obliques"]], "cadre": "noir", "rayon": 0.015,
		"jour": [[0.07, 0.2, 0.13, 0.2, 0.02], [0.25, 0.2, 0.31, 0.2, 0.02], [0.43, 0.2, 0.49, 0.2, 0.02]], "queue": [[0.08, 0.5, 0.26, 0.5, 0.06], [0.4, 0.5, 0.58, 0.5, 0.06], [0.72, 0.5, 0.9, 0.5, 0.06]]},
	"Ringel": {"modeles": ["a4b9", "a6c8", "rs3", "a3_8y", "a8d5"],
		"dit": "deux ouvertures à nid d'abeille séparées par une traverse peinte, et feux en escalier de trois marches",
		"calandre": [[0.0, 0.34, 0.8, 0.8, "nid"], [0.5, 0.5, 1.0, 0.86, "nid"]], "cadre": "chrome", "rayon": 0.012,
		"jour": [[0.04, 0.16, 0.34, 0.16], [0.34, 0.48, 0.64, 0.48], [0.64, 0.82, 0.95, 0.82]], "queue": [[0.05, 0.2, 0.35, 0.2, 0.024], [0.35, 0.5, 0.65, 0.5, 0.024], [0.65, 0.8, 0.95, 0.8, 0.024]]},
	"Isarwerk": {"modeles": ["bmw320d", "m3g80", "bmw520d", "bmw520dt", "serie7"],
		"dit": "une seule bouche basse et large à montants verticaux, et feux en T couché dont la barre longe l'aile",
		"calandre": [[0.2, 0.7, 1.0, 1.0, "montants"]], "cadre": "chrome", "rayon": 0.025,
		"jour": [[0.04, 0.5, 0.94, 0.5], [0.94, 0.13, 0.94, 0.87]], "queue": [[0.05, 0.5, 0.92, 0.5, 0.022], [0.92, 0.12, 0.92, 0.88, 0.022]]},
	"Sternau": {"modeles": ["c220d", "classea", "classe_e", "classe_e_break", "classe_s"],
		"dit": "calandre en arche, resserrée en haut, à lames fines, et feux dessinés d'un fil qui en suit le contour",
		"calandre": [[0.0, 1.0, 0.7, 0.98, "lames"]], "cadre": "chrome", "rayon": 0.045,
		"jour": [[0.05, 0.14, 0.62, 0.14], [0.62, 0.14, 0.95, 0.42]], "queue": [[0.06, 0.16, 0.94, 0.16, 0.012], [0.94, 0.16, 0.94, 0.84, 0.012], [0.94, 0.84, 0.06, 0.84, 0.012], [0.06, 0.84, 0.06, 0.16, 0.012]]},
	"Zuffen": {"modeles": ["p911", "cayman"],
		"dit": "face lisse sans calandre, un trait de lumière au milieu de l'optique et un feu arrière terminé par un point",
		"calandre": [], "cadre": "", "rayon": 0.02,
		"jour": [[0.05, 0.5, 0.95, 0.5]], "queue": [[0.05, 0.5, 0.72, 0.5, 0.014], [0.84, 0.5, 0.94, 0.5, 0.045]]},
	"Skarvik": {"modeles": ["xc60"],
		"dit": "deux lèvres sombres, une longue et fine au-dessus d'une plus courte qui s'évase, et feux entre deux rails de lumière",
		"calandre": [[0.0, 0.18, 0.95, 0.95, "lisse"], [0.55, 0.45, 0.5, 0.74, "nid"]], "cadre": "noir", "rayon": 0.01,
		"jour": [[0.04, 0.13, 0.95, 0.13], [0.04, 0.87, 0.95, 0.87]], "queue": [[0.66, 0.08, 0.66, 0.92, 0.026], [0.88, 0.08, 0.88, 0.92, 0.026]]},
	"Dearwood": {"modeles": ["fiesta7", "focus4", "mustang"],
		"dit": "mâchoire : fente courte sur une large ouverture à nid d'abeille, et feux en deux pavés",
		"calandre": [[0.0, 0.22, 0.66, 0.66, "lisse"], [0.36, 0.64, 1.0, 0.84, "nid"]], "cadre": "noir", "rayon": 0.016,
		"jour": [[0.95, 0.12, 0.95, 0.87], [0.55, 0.87, 0.95, 0.87]], "queue": [[0.06, 0.5, 0.44, 0.5, 0.065], [0.56, 0.5, 0.94, 0.5, 0.065]]},
	"Hessler": {"modeles": ["corsa6"],
		"dit": "fente lisse prolongée de deux ailettes chromées, et feux en trait brisé",
		"calandre": [[0.2, 0.6, 0.72, 0.72, "lisse"]], "cadre": "", "rayon": 0.01, "ailettes": true,
		"jour": [[0.04, 0.18, 0.44, 0.18], [0.44, 0.18, 0.56, 0.84], [0.56, 0.84, 0.95, 0.84]], "queue": [[0.05, 0.78, 0.42, 0.78], [0.42, 0.78, 0.58, 0.24], [0.58, 0.24, 0.95, 0.24]]},
	"Lingotta": {"modeles": ["fiat500"],
		"dit": "petite bouche en gélule cerclée de chrome et feux ronds bordés d'un anneau de lumière",
		"calandre": [[0.2, 0.75, 0.66, 0.66, "lames"]], "cadre": "chrome", "rayon": 0.05, "anneau": true, "jour": [], "queue": []},
	"Toraldi": {"modeles": ["huracan"],
		"dit": "nez fermé et feux en lance : un trait oblique qui monte vers l'aile à l'avant, descend à l'arrière",
		"calandre": [], "cadre": "", "rayon": 0.008,
		"jour": [[0.05, 0.84, 0.95, 0.18]], "queue": [[0.05, 0.2, 0.95, 0.8, 0.02]]},
	"Izoard": {"modeles": ["a110"],
		"dit": "fente unique très fine et feux à double filet, comme deux lacets de route",
		"calandre": [[0.0, 0.42, 0.9, 0.9, "lisse"]], "cadre": "noir", "rayon": 0.012,
		"jour": [[0.05, 0.3, 0.95, 0.3], [0.05, 0.7, 0.95, 0.7]], "queue": [[0.05, 0.34, 0.95, 0.34, 0.014], [0.05, 0.66, 0.95, 0.66, 0.014]]},
	"Koroma": {"modeles": ["yaris3", "gryaris", "gr86"],
		"dit": "filet fin au-dessus d'une bouche qui s'évase vers le bas, et feux en crochet du côté du capot",
		"calandre": [[0.0, 0.2, 1.0, 1.0, "lisse"], [0.4, 0.6, 0.68, 1.0, "lames"]], "cadre": "noir", "rayon": 0.015,
		"jour": [[0.05, 0.87, 0.05, 0.14], [0.05, 0.14, 0.45, 0.14]], "queue": [[0.07, 0.85, 0.07, 0.2, 0.024], [0.07, 0.2, 0.6, 0.2, 0.024]]},
	"Kanawa": {"modeles": ["qashqai3"],
		"dit": "six petites fentes en pointillé, reprises dans les feux",
		"calandre": [[0.3, 0.4, 0.3, 0.3, "lisse", 0.05], [0.3, 0.4, 0.64, 0.64, "lisse", 0.39], [0.3, 0.4, 0.98, 0.98, "lisse", 0.73]], "cadre": "noir", "rayon": 0.015,
		"jour": [[0.05, 0.86, 0.17, 0.86], [0.24, 0.86, 0.36, 0.86], [0.43, 0.86, 0.55, 0.86], [0.62, 0.86, 0.74, 0.86], [0.81, 0.86, 0.93, 0.86]],
		"queue": [[0.05, 0.5, 0.17, 0.5, 0.035], [0.24, 0.5, 0.36, 0.5, 0.035], [0.43, 0.5, 0.55, 0.5, 0.035], [0.62, 0.5, 0.74, 0.5, 0.035], [0.81, 0.5, 0.93, 0.5, 0.035]]},
	"Hirosei": {"modeles": ["mx5nd"],
		"dit": "bouche en éventail ouvert vers la route, et feux en coup de pinceau qui se relève sur l'aile",
		"calandre": [[0.0, 1.0, 0.5, 0.95, "obliques"]], "cadre": "noir", "rayon": 0.03,
		"jour": [[0.05, 0.86, 0.66, 0.86], [0.66, 0.86, 0.95, 0.2]], "queue": [[0.06, 0.2, 0.62, 0.2], [0.62, 0.2, 0.94, 0.8]]},
	"Voltane": {"modeles": ["model3"],
		"dit": "nez plein sans calandre, sourcil de lumière en haut du phare et feux arrière reliés d'un trait sur toute la largeur",
		"calandre": [], "cadre": "", "rayon": 0.02, "barre": true,
		"jour": [[0.05, 0.13, 0.95, 0.13]], "queue": [[0.0, 0.3, 0.95, 0.3, 0.018]]},
}

## Voiture conçue au bureau d'études ou modèle sans marque.
const DEFAUT := {"calandre": [[0.0, 1.0, 1.0, 0.94, "lames"]], "cadre": "noir", "rayon": 0.02, "jour": [[0.05, 0.86, 0.95, 0.86]], "queue": [[0.05, 0.5, 0.95, 0.5, 0.03]]}

static var _par_modele := {}
static var _verrou := Mutex.new()


## Nom de la marque inventée d'un modèle ("" s'il n'en a pas).
static func marque(id: String) -> String:
	_verrou.lock()
	if _par_modele.is_empty():
		for nom: String in MARQUES:
			for m: String in MARQUES[nom].modeles:
				_par_modele[m] = nom
	var r: String = _par_modele.get(id, "")
	_verrou.unlock()
	return r


static func de(id: String) -> Dictionary:
	return MARQUES.get(marque(id), DEFAUT)
