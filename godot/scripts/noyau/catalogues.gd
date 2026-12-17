extends Node
## Catalogues de données (autochargés sous le nom « Catalogues ») : lus dans godot/donnees/*.json, fichiers produits
## par `node godot/outils/extraire_donnees.js` à partir de la version web (référence). On ne les modifie jamais à la main.
##
##   Catalogues.voitures() / voiture(id)          66 modèles (js/44) : dimensions, masse, moteur (eng), boîte, pneus, freins…
##   Catalogues.carrosserie(id)                   paramètres de carrosserie du modèle (js/44b), famille, défauts
##   Catalogues.pieces() / piece(id)              pièces d'atelier (js/41 + js/51 + js/51b) : prix, main-d'œuvre, zone, outil…
##   Catalogues.modeles_travaux()                 travaux proposés aux clients : [id, nom, [pièces], poids]
##   Catalogues.taux_horaire(lieu)                €/h facturé par l'atelier (garage1 = Garage du Coin : 62 €/h)
##   Catalogues.symptomes() / pannes()            pannes et symptômes à diagnostiquer (js/51, js/51b)
##   Catalogues.emplois() / emploi(id)            postes de la carrière (js/42), diplômes, compétences
##   Catalogues.tuning()                          pièces, peintures, jantes de préparation (js/58)
##   Catalogues.stock()                           capacités et quantités cibles des réserves (js/59)
##   Catalogues.fiche_physique(id)                fiche prête pour PhysiqueVoiture.creer() (voir vehicule/physique.gd)
## Chaque fichier n'est lu qu'une fois, à la première demande.

const DOSSIER := "res://donnees/"

var _cache := {}
var _voitures_par_id := {}
var _pieces_par_id := {}


func donnees(nom: String) -> Dictionary:
	if not _cache.has(nom):
		var chemin := DOSSIER + nom + ".json"
		var d: Variant = null
		if FileAccess.file_exists(chemin):
			d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		if not d is Dictionary:
			push_error("Catalogue illisible : " + chemin)
			d = {}
		_cache[nom] = d
	return _cache[nom]


# ═══════════ Voitures ═══════════

func voitures() -> Array:
	return donnees("voitures").get("voitures", [])


func voiture(id: String) -> Dictionary:
	if _voitures_par_id.is_empty():
		for v: Dictionary in voitures():
			_voitures_par_id[v.id] = v
	return _voitures_par_id.get(id, {})


## Voitures d'une catégorie : "pop" (populaires), "gen" (généralistes), "prem" (premium), "sport".
func voitures_de(categorie: String) -> Array:
	return voitures().filter(func(v: Dictionary) -> bool: return v.get("cat", "") == categorie)


func carrosserie(id: String) -> Dictionary:
	var c := donnees("carrosseries")
	return c.get("modeles", {}).get(id, {})


## Fiche au format de PhysiqueVoiture.creer() (portage de MWPHYS.spec : masse, moteur, boîte, pneus, traction).
func fiche_physique(id: String) -> Dictionary:
	var v := voiture(id)
	if v.is_empty():
		return {}
	var e: Dictionary = v.get("eng", {})
	return {
		"nom": "%s %s" % [v.get("mk", ""), v.get("nom_complet", v.get("mo", ""))],
		"L": v.get("L", 4.2), "W": v.get("W", 1.75), "H": v.get("H", 1.45), "WB": v.get("WB", 2.6),
		"mass": v.get("mass", 1250), "drive": v.get("drive", "fwd"), "gb": v.get("gb", "man"), "gears": v.get("gears", 5),
		"kind": v.get("kind", "berline"), "tyre": v.get("tyreR", v.get("tyre", "195/65 R15")),
		"ch": e.get("ch", 90), "nm": e.get("nm", 150), "rpm": e.get("rpm", 6000), "ccm": e.get("ccm", 1600),
		"fuel": e.get("fuel", "essence"), "turbo": str(e.get("asp", "")).contains("turbo"),
		"huile_l": v.get("huile_l", 4.0),
	}


# ═══════════ Atelier ═══════════

func pieces() -> Array:
	return donnees("pieces").get("pieces", [])


func piece(id: String) -> Dictionary:
	if _pieces_par_id.is_empty():
		for p: Dictionary in pieces():
			_pieces_par_id[p.id] = p
	return _pieces_par_id.get(id, {})


func modeles_travaux() -> Array:
	return donnees("travaux").get("modeles", [])


func taux_horaire(lieu: String) -> float:
	return float(donnees("travaux").get("taux_horaire", {}).get(lieu, 62.0))


func symptomes() -> Array:
	return donnees("pannes").get("symptomes", [])


func pannes() -> Dictionary:
	return donnees("pannes")


# ═══════════ Carrière, tuning, stock ═══════════

func emplois() -> Dictionary:
	return donnees("emplois").get("emplois", {})


func emploi(id: String) -> Dictionary:
	return emplois().get(id, {})


func tuning() -> Dictionary:
	return donnees("tuning")


func stock() -> Dictionary:
	return donnees("stock")
