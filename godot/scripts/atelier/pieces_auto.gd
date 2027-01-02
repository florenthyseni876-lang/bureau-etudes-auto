class_name PiecesAuto
extends RefCounted
## Pièces d'atelier selon la voiture réelle (portage de js/44 MWCARS.applies, partName, partPrice, oilL ; js/51 MWP.applies,
## fuelOK ; js/07c MWBOX.specOf pour l'huile de boîte). Tout est statique : `PiecesAuto.prix("clio4", "huile")`.
## `mdl` est l'identifiant d'une voiture de Catalogues.voitures() ; une chaîne vide = voiture générique (prix de base).

## Pièces de js/51 (pannes réalistes) qui n'existent que sur certaines voitures.
const DIESEL := ["vanne_egr", "fap", "filtre_gazole"]
const ESSENCE := ["bobines"]
const CHASSIS := ["rotule", "roulement", "cardan"]
## Pièces absentes d'une voiture électrique (js/44 applies).
## Pièces de boîte de js/51b (règles propres : type de boîte, transmission).
const PIECES_BOITE := ["huile_boite", "filtre_boite", "cables_boite", "support_boite", "joint_spi_boite", "soufflet_cardan"]
const SANS_ELECTRIQUE := ["huile", "filtre_huile", "filtre_air", "bougies", "courroie_acc", "courroie_dist", "embrayage",
	"alternateur", "demarreur", "injecteurs", "sonde_lambda"]

## Boîtes de vitesses (js/07c FAMILLES, données d'entretien) et cas particuliers par voiture (CAS).
const FAMILLES_BOITE := {
	"man5": {"type": "man", "huileL": 2.0, "vidL": 2.0, "huile": "75W-80"},
	"man6": {"type": "man", "huileL": 2.2, "vidL": 2.2, "huile": "75W-80"},
	"auto": {"type": "auto", "huileL": 8.0, "vidL": 4.5, "huile": "ATF", "filtre": true},
	"dctSec": {"type": "dct", "huileL": 1.7, "vidL": 1.7, "huile": "G 052 529"},
	"dctHum": {"type": "dct", "huileL": 6.8, "vidL": 5.5, "huile": "DCTF", "filtre": true},
	"ev": {"type": "ev", "huileL": 1.1, "vidL": 1.1, "huile": "ATF EV"},
}
const CAS_BOITE := {
	"golf7": "man5", "golf4": "man5", "tiguan2": "dctHum", "octavia4": "dctSec", "p3008": "auto", "xc60": "auto",
	"bmw320d": "auto", "c220d": "auto", "a4b9": "dctHum", "a6c8": "auto", "p911": "dctHum", "a110": "dctHum",
	"rs3": "dctHum", "huracan": "dctHum", "zoe": "ev", "mustang": "man6", "m3g80": "man6",
	"cayman": "man6", "meganers": "man6", "golfgti": "man6", "gryaris": "man6", "clio4": "man5", "p208": "man5",
	"c3": "man5", "sandero": "man5", "kangoo2": "man5", "partner2": "man5", "fiat500": "man5", "p206": "man5", "yaris3": "man5",
}


static func _voiture(mdl: String) -> Dictionary:
	return Catalogues.voiture(mdl) if mdl != "" else {}


static func _moteur(v: Dictionary) -> Dictionary:
	return v.get("eng", {})


static func _electrique(v: Dictionary) -> bool:
	return bool(v.get("ev", false))


static var _pieces_pannes := {}


## Pièce ajoutée par js/51 (MWP.PD) : ses règles d'existence propres s'appliquent (diesel, turbo, châssis…).
static func _est_piece_pannes(id: String) -> bool:
	if _pieces_pannes.is_empty():
		for a: Array in Catalogues.pannes().get("pieces", []):
			_pieces_pannes[str(a[0])] = true
	return _pieces_pannes.has(id)


## La voiture possède-t-elle cette pièce ? (pas de kit de distribution sur une chaîne, pas d'huile sur une électrique…)
static func applique(mdl: String, id: String) -> bool:
	var de_la_voiture: Dictionary = _appliques.get_or_add(mdl, {})
	if not de_la_voiture.has(id):
		de_la_voiture[id] = _applique(mdl, id)
	return de_la_voiture[id]


static var _appliques := {}          ## modèle → {pièce → oui ou non} : le catalogue ne change pas, et un client qui arrive demande tout


static func _applique(mdl: String, id: String) -> bool:
	var v := _voiture(mdl)
	var e := _moteur(v)
	# js/44 MWCARS.applies
	if not v.is_empty():
		if _electrique(v):
			if id in SANS_ELECTRIQUE:
				return false
		elif id == "courroie_dist" and e.get("timing", "") != "courroie":
			return false
		elif id == "embrayage" and v.get("gb", "") != "man":
			return false
	# js/51b : pièces de boîte
	if id in PIECES_BOITE:
		if v.is_empty():
			return id in ["huile_boite", "support_boite", "joint_spi_boite"]
		if _electrique(v):
			return false
		var t := str(boite(mdl).get("type", v.get("gb", "man")))
		if id == "filtre_boite":
			return t == "auto" or bool(boite(mdl).get("filtre", false))
		if id == "cables_boite":
			return t == "man" or t == "auto"
		if id == "soufflet_cardan":
			return v.get("drive", "") != "rwd"
		return true
	# js/51 MWP.applies (seulement pour ses propres pièces)
	if not _est_piece_pannes(id):
		return true
	if v.is_empty():
		return not (id in DIESEL or id in ESSENCE or id == "turbo" or id == "volant_bimasse" or id == "fap")
	if _electrique(v):
		return id in CHASSIS
	var asp := str(e.get("asp", ""))
	if id in DIESEL:
		return e.get("fuel", "") == "diesel"
	if id in ESSENCE:
		return e.get("fuel", "") == "essence"
	if id == "turbo":
		return asp != "" and asp != "atmo"
	if id == "volant_bimasse":
		return v.get("gb", "") == "man" and (e.get("fuel", "") == "diesel" or (asp != "" and asp != "atmo"))
	if id == "cardan":
		return v.get("drive", "") != "rwd"
	return true


## Symptôme compatible avec le carburant de la voiture (js/51 fuelOK) : un symptôme « f: diesel » ne touche qu'un diesel.
static func carburant_ok(mdl: String, symptome: Dictionary) -> bool:
	var v := _voiture(mdl)
	if symptome.is_empty() or v.is_empty():
		return true
	if str(symptome.get("f", "")) != "" and _moteur(v).get("fuel", "") != symptome.f:
		return false
	# js/51b : un symptôme de boîte (g : man, auto, dct) ne touche que ce type de boîte
	return str(symptome.get("g", "")) == "" or str(boite(mdl).get("type", v.get("gb", ""))) == symptome.g


## Fiche d'entretien de la boîte de vitesses (js/07c specOf) : {fam, type, huileL, vidL, huile}.
static func boite(mdl: String) -> Dictionary:
	var v := _voiture(mdl)
	if v.is_empty():
		return {}
	var fam: String = CAS_BOITE.get(v.id, "")
	if fam == "":
		var gb := str(v.get("gb", "man"))
		if _electrique(v) or gb == "ev":
			fam = "ev"
		elif gb == "auto":
			fam = "auto"
		elif gb == "dct":
			fam = "dctHum" if float(_moteur(v).get("nm", 0)) > 300.0 else "dctSec"
		else:
			fam = "man6" if int(v.get("gears", 5)) >= 6 else "man5"
	var s: Dictionary = FAMILLES_BOITE[fam].duplicate()
	s["fam"] = fam
	if float(v.get("mass", 0)) > 1700.0 and s.type != "ev":
		s.huileL = snappedf(float(s.huileL) * 1.15, 0.1)
	return s


## Capacité d'huile moteur (litres).
static func huile_l(mdl: String) -> float:
	var v := _voiture(mdl)
	return float(_moteur(v).get("oilL", v.get("huile_l", 4.0))) if not v.is_empty() else 4.0


## Nombre « à la française » : 4,5 ; 3,75 ; 2.
static func _fm(x: float) -> String:
	var r := snappedf(x, 0.01)
	var s := str(r)
	if s.ends_with(".0"):
		s = s.left(-2)
	return s.replace(".", ",")


## Libellé de la pièce pour cette voiture (« Huile moteur 5W-30 (4,5 l) », « Pneus 195/55 R16 (×4) »…).
static func nom(mdl: String, id: String) -> String:
	var base := str(Catalogues.piece(id).get("nom", id))
	var v := _voiture(mdl)
	if v.is_empty():
		return base
	var e := _moteur(v)
	var b: Dictionary = v.get("brk", {})
	var n := int(e.get("n", 4))
	match id:
		"huile":
			return base if _electrique(v) else "Huile moteur %s (%s l)" % [e.get("visc", "5W-30"), _fm(float(e.get("oilL", 4.0)))]
		"bougies":
			return ("Bougies de préchauffage (×%d)" if e.get("diesel", false) else "Bougies d'allumage (×%d)") % n
		"courroie_dist":
			return "Kit de distribution (courroie à bain d'huile)" if e.get("wet", false) else "Kit de distribution (courroie)"
		"pneus":
			var t := str(v.get("tyre", ""))
			var tr := str(v.get("tyreR", t))
			return "Pneus %s AV / %s AR (×4)" % [t, tr] if tr != "" and tr != t else "Pneus %s (×4)" % t
		"plaq_ar":
			return "Garnitures de frein arrière (mâchoires)" if b.get("r", "") == "drum" else "Plaquettes arrière"
		"disq_ar":
			return "Tambours de frein arrière" if b.get("r", "") == "drum" else "Disques arrière (Ø %s mm)" % _fm(float(b.get("rd", 0)))
		"disq_av":
			return "Disques avant (Ø %s mm)" % _fm(float(b.get("fd", 0)))
		"injecteurs":
			return "Injecteurs (×%d)" % n
		"huile_boite":
			var sp := boite(mdl)
			return "Huile de boîte %s (%s l)" % [sp.huile, _fm(float(sp.vidL))] if not sp.is_empty() else base
		"filtre_boite":
			return "Filtre et joint de carter de boîte automatique"
	return base


## Taille relative d'un pneu (js/44 : largeur / 195 × (jante / 16)^1,4).
static func _taille_pneu(t: String) -> float:
	var largeur := float(t.split("/")[0].to_int()) if t != "" else 195.0
	var jante := 16.0
	var rx := RegEx.create_from_string("R(\\d+)")
	var m := rx.search(t)
	if m:
		jante = float(m.get_string(1))
	return (largeur / 195.0) * pow(jante / 16.0, 1.4)


## Prix catalogue de la pièce pour cette voiture (capacité d'huile, taille des pneus, disques, cylindres…).
static func prix(mdl: String, id: String) -> float:
	var base := float(Catalogues.piece(id).get("prix", 0.0))
	var v := _voiture(mdl)
	if v.is_empty():
		return base
	var e := _moteur(v)
	var b: Dictionary = v.get("brk", {})
	var f := 1.0
	var n := float(e.get("n", 4))
	match id:
		"huile":
			f = float(e.get("oilL", 5.0)) / 5.0
		"pneus":
			var t := str(v.get("tyre", "195/65 R15"))
			f = clampf((_taille_pneu(t) + _taille_pneu(str(v.get("tyreR", t)))) / 2.0, 0.6, 3.4)
		"plaq_av", "disq_av":
			f = pow(float(b.get("fd", 280)) / 280.0, 1.6)
		"plaq_ar", "disq_ar":
			f = pow(float(b.get("rd", 260)) / 260.0, 1.6) * (0.8 if b.get("r", "") == "drum" else 1.0)
		"bougies":
			f = n / 4.0 * (1.3 if e.get("diesel", false) else 1.0)
		"injecteurs":
			f = n / 4.0 * (1.6 if e.get("diesel", false) else 1.0)
		"huile_boite":
			var sp := boite(mdl)
			f = clampf(float(sp.vidL) / 2.0, 0.8, 3.2) * (1.6 if (sp.type == "auto" or sp.fam == "dctHum") else 1.0) if not sp.is_empty() else 1.0
		"courroie_dist":
			f = (1.0 + 0.12 * (n - 4.0)) * (1.3 if e.get("wet", false) else 1.0)
		"embrayage":
			f = clampf(float(e.get("nm", 250)) / 250.0, 0.8, 2.6)
		"amort":
			f = pow(float(v.get("mass", 1300)) / 1300.0, 0.8)
		"batterie":
			f = 0.8 if _electrique(v) else (1.5 if float(e.get("ccm", 0)) > 3000.0 else 1.0)
		"filtre_huile":
			f = 1.3 if n >= 6.0 else 1.0
	return base * f


## « Marque Modèle Génération Moteur » et type (citadine, berline…) : le tuple des clientèles de js/41 [marque, modèle, kind, id].
static func tuple(mdl: String) -> Array:
	var v := _voiture(mdl)
	if v.is_empty():
		return ["", "", "berline", ""]
	return [str(v.mk), "%s %s" % [v.get("nom_complet", v.get("mo", "")), _moteur(v).get("nom", "")], str(v.kind), str(v.id)]
