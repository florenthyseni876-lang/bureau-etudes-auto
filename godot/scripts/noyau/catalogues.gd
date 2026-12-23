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
##   Catalogues.performances_web(id)              0-100, vmax, freinage… calculés par la version web (recette de la conduite)
##   Catalogues.boite(id)                         boîte de vitesses du modèle (js/07c) : type, nom, code, huile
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


## Fiche prête pour PhysiqueVoiture.creer() : c'est la fiche du catalogue elle-même (format web), copiée.
func fiche_physique(id: String) -> Dictionary:
	return voiture(id).duplicate(true)


## Performances calculées par la version web (MWPHYS.performances) : recette de la conduite.
func performances_web(id: String) -> Dictionary:
	for p: Dictionary in donnees("performances_web").get("performances", []):
		if p.id == id:
			return p
	return {}


## Boîte de vitesses du modèle (MWBOX.specOf, js/07c) : {type, nom, code, huile_l, huile}.
func boite(id: String) -> Dictionary:
	for b: Dictionary in donnees("boites").get("boites", []):
		if b.id == id:
			return b
	return {}


# ═══════════ Atelier ═══════════

func pieces() -> Array:
	return donnees("pieces").get("pieces", [])


const TUNE := "tune:"          ## préfixe des pièces de personnalisation dans les stocks (js/59 register)


## Pièces de personnalisation, telles que les stocks les voient : absentes des réparations.
func pieces_tuning() -> Array:
	return tuning().pieces.map(func(p: Dictionary) -> Dictionary: return piece(TUNE + str(p.id)))


func piece(id: String) -> Dictionary:
	if id.begins_with(TUNE) and not _pieces_par_id.has(id):
		for p: Dictionary in tuning().pieces:
			_pieces_par_id[TUNE + str(p.id)] = {"id": TUNE + str(p.id), "nom": p.nom, "zone": "capot", "ax": "", "comp": "preparation", "niv": int(p.niv), "prix": p.prix,
				"mo": 30, "outil": "cles", "hid": false, "vie": 0, "tune": true}
	if not _pieces_par_id.has("huile"):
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
