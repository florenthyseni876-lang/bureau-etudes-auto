class_name Succes
extends Node
## Succès du jeu (lot 14) : le catalogue, ce qui les débloque (événements de Partie.evenement et état de la partie) et leur
## mémoire, propre au joueur et non à la partie : recommencer ne les efface pas. Une boutique les reçoit par Plateforme.
##
## Les identifiants servent aussi chez Steam (« API Name ») : ne jamais les renommer.
## API : debloquer(id), acquis(id), valeur(id), liste() → [{id, nom, texte, acquis, jour, valeur, objectif}].

const FICHIER := "user://succes.json"
## id → [nom, description, objectif (0 : pas de palier)]
const CATALOGUE := {
	"PREMIERE_VOITURE": ["Au travail !", "Rendre une première voiture à son propriétaire.", 0],
	"PREMIERE_VIDANGE": ["Les mains dans l'huile", "Faire une vidange complète.", 0],
	"CINQ_ETOILES": ["Travail soigné", "Obtenir cinq étoiles sur cinq pour une réparation.", 0],
	"VOITURES_25": ["L'habitude vient", "Rendre 25 voitures.", 25],
	"VOITURES_100": ["Pilier du garage", "Rendre 100 voitures.", 100],
	"ESSAI_ROUTE": ["À l'oreille", "Faire un essai sur route pour trouver une panne.", 0],
	"MECANICIEN": ["Plus apprenti", "Devenir mécanicien.", 0],
	"GRANDE_MAISON": ["Changement d'enseigne", "Être embauché ailleurs qu'au Garage du Coin.", 0],
	"CAP": ["Diplôme en poche", "Obtenir le CAP maintenance des véhicules.", 0],
	"INGENIEUR": ["Bureau d'études", "Obtenir le diplôme d'ingénieur automobile.", 0],
	"GARAGE": ["Chez soi", "Posséder un garage.", 0],
	"GARAGES_3": ["Petit empire", "Posséder trois garages en même temps.", 3],
	"VOITURE": ["Au volant de la sienne", "Acheter une voiture chez un concessionnaire.", 0],
	"OCCASION": ["Rien ne se perd", "Vendre une pièce d'occasion.", 0],
	"EPARGNE": ["Bas de laine", "Avoir 10 000 € sur soi.", 10000],
	"KM_100": ["Avaleur de bitume", "Rouler 100 km avec la même voiture.", 100],
	"VITESSE_200": ["Pied au plancher", "Atteindre 200 km/h.", 200],
	"QUATRE_COINS": ["Aux quatre coins", "Visiter Les Pins, Port-Neuf, Valcombe et la Montagne.", 4],
	"CONTROLE": ["Vos papiers, s'il vous plaît", "Se ranger et coopérer à un contrôle de police.", 0],
	"PERMIS_BLANC": ["Conduite exemplaire", "Tenir 30 jours avec les douze points du permis.", 0],
}

var plateforme := Plateforme.choisir()
var jeu: Jeu
var fichier := FICHIER              ## les tests le remplacent
var essais := false                 ## mode administrateur utilisé dans cette partie : elle ne donne plus de succès
var _etat := {}                     ## id → {"acquis": date ISO ou "", "valeur": int}
var _regions := {}
var _t := 0.0


func _ready() -> void:
	name = "Succes"
	lire()
	Partie.evenement.connect(_evenement)
	Partie.nouveau_jour.connect(_nouveau_jour)
	Sauvegarde.enregistrer_section("plateforme", func() -> Dictionary: return {"essais": partie_d_essai()},
		func(d: Dictionary) -> void: essais = bool(d.get("essais", false)))


func acquis(id: String) -> bool:
	return str(_etat.get(id, {}).get("acquis", "")) != ""


func valeur(id: String) -> int:
	return int(_etat.get(id, {}).get("valeur", 0))


func liste() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for id: String in CATALOGUE:
		var c: Array = CATALOGUE[id]
		l.append({"id": id, "nom": c[0], "texte": c[1], "objectif": c[2], "acquis": acquis(id), "date": str(_etat.get(id, {}).get("acquis", "")), "valeur": valeur(id)})
	return l


## Le mode administrateur donne argent, niveaux et diplômes, qui restent quand on le coupe : la partie reste une partie d'essai.
func partie_d_essai() -> bool:
	if not essais and jeu and jeu.has_meta("carriere") and Admin.actif(jeu.get_meta("carriere") as Carriere):
		essais = true
	return essais


func debloquer(id: String) -> void:
	if not CATALOGUE.has(id) or acquis(id) or partie_d_essai():
		return
	_etat[id] = {"acquis": Time.get_date_string_from_system(), "valeur": CATALOGUE[id][2]}
	plateforme.debloquer(id)
	Interface.notifier("Succès : %s" % CATALOGUE[id][0], "bien")
	ecrire()


## Meilleure valeur atteinte pour un succès à palier ; débloqué quand l'objectif est atteint.
func progresser(id: String, v: int) -> void:
	if acquis(id) or v <= valeur(id) or partie_d_essai():
		return
	var objectif: int = CATALOGUE[id][2]
	if v >= objectif:
		debloquer(id)
		return
	var dixieme := maxi(1, objectif / 10)
	var palier: bool = v / dixieme != valeur(id) / dixieme
	_etat[id] = {"acquis": "", "valeur": v}
	if palier:
		plateforme.progresser(id, v, objectif)
		ecrire()


# ═══════════ Ce qui les débloque ═══════════

func _evenement(nom: String, d: Dictionary) -> void:
	match nom:
		"atelier:voiture_rendue":
			debloquer("PREMIERE_VOITURE")
			if "huile" in d.get("travaux", []):
				debloquer("PREMIERE_VIDANGE")
			if int(d.get("note", 0)) >= 5:
				debloquer("CINQ_ETOILES")
			for id: String in ["VOITURES_25", "VOITURES_100"]:
				if not acquis(id):
					progresser(id, valeur(id) + 1)
		"pannes:essai":
			debloquer("ESSAI_ROUTE")
		"carriere:emploi":
			if d.id in ["meca", "patron"]:
				debloquer("MECANICIEN")
			elif not d.id in ["aucun", "apprenti", "proprio", "fondateur"]:
				debloquer("GRANDE_MAISON")
			_garages()
		"carriere:diplome":
			if d.id in ["cap", "bts", "ing"]:
				debloquer("CAP")
			if d.id == "ing":
				debloquer("INGENIEUR")
		"carriere:immo":
			_garages()
		"carriere:voiture_achetee":
			debloquer("VOITURE")
		"atelier:occasion_vendue":
			debloquer("OCCASION")
		"police:avis":
			if d.get("coopere", false):
				debloquer("CONTROLE")


func _garages() -> void:
	var car: Variant = jeu.get_meta("carriere") if jeu and jeu.has_meta("carriere") else null
	if car is Carriere:
		var n := (car as Carriere).garages_possedes().size()
		if n > 0:
			debloquer("GARAGE")
		progresser("GARAGES_3", n)


func _nouveau_jour(_jour: int) -> void:
	_garages()
	var police := jeu.get_node_or_null("Police") as Police if jeu else null
	if police and police.dossier.points == BaremePolice.POINTS_MAX and Partie.jour - police.dossier.derniere >= 30:
		debloquer("PERMIS_BLANC")


## Mesures suivies une fois par seconde.
func _process(delta: float) -> void:
	plateforme.avancer()
	_t -= delta
	if _t > 0.0 or jeu == null or get_tree().paused:
		return
	_t = 1.0
	mesurer()


func mesurer() -> void:
	progresser("EPARGNE", int(Partie.argent))
	var v := jeu.voiture_conduite
	if jeu.mode != "volant" or v == null:
		return
	progresser("KM_100", int(v.kilometres))
	progresser("VITESSE_200", int(absf(v.vitesse_kmh())))
	if Regions.instance:
		var r: String = Regions.instance.region_en(v.global_position.x, v.global_position.z).id
		if not r in ["centre", "route"] and not _regions.has(r):
			_regions[r] = true
			progresser("QUATRE_COINS", _regions.size())


# ═══════════ Fichier ═══════════

func ecrire() -> void:
	Sauvegarde.ecrire_fichier(fichier, JSON.stringify({"version": 1, "succes": _etat, "regions": _regions.keys()}, "\t"))


## Relit les succès et redit à la boutique ceux qui sont acquis (obtenus sans connexion, ou avant elle).
func lire() -> void:
	var d := Sauvegarde.lire_fichier(fichier)
	var e: Variant = d.get("succes", {})
	_etat = e if e is Dictionary else {}
	_regions = {}
	for r: Variant in d.get("regions", []):
		_regions[str(r)] = true
	for id: String in CATALOGUE:
		if acquis(id):
			plateforme.debloquer(id)
