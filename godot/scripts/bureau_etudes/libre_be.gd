class_name LibreBE
extends EntrepriseBE
## Bureau d'études libre (js/22, setMode « libre ») : on conçoit la voiture que l'on veut, sans époque, sans recherche et sans marque. Les
## prix restent en euros d'aujourd'hui. Sert aussi aux missions du Centre technique (`MissionsBE`).
##
## Le projet et ses moteurs enregistrés vivent dans l'état de la carrière : `car.c.libre` = {S, moteurs}, donc dans la sauvegarde. Ouvert
## depuis le menu principal (`hors_partie`), il a son propre fichier : la partie enregistrée n'est ni lue ni touchée.

const FICHIER := "user://bureau_libre.json"

const ANNEE := 2030               ## aucune règle « pas encore inventé » ne s'applique

var hors_partie := false
var _garde: Dictionary


func _init(garde: Dictionary) -> void:
	_garde = garde
	libre = true
	if not _garde.get("moteurs") is Array:
		_garde.moteurs = []
	G = {"y": ANNEE, "q": 0, "techs": ["a_multigrade"], "models": [], "fac": 0, "over": false, "moteurs": _garde.moteurs, "wiz": {"max": (table("STEPS") as Array).size() - 2}}
	charger_conception(_garde.get("S", {}) if _garde.get("S") is Dictionary else {})
	calculer()


## Le projet du menu principal, gardé d'une fois sur l'autre.
static func hors_carriere() -> LibreBE:
	var e := LibreBE.new(Sauvegarde.lire_fichier(FICHIER))
	e.hors_partie = true
	return e


func a_part() -> bool:
	return hors_partie


func enregistrer() -> void:
	if hors_partie:
		Sauvegarde.ecrire_fichier(FICHIER, JSON.stringify(_garde))


func epoque() -> Dictionary:
	return {}


func calculer() -> void:
	super()
	_garde.S = S


## Une des six voitures de base (js/19 applyPreset).
func charger_base(k: String) -> void:
	moteur_neuf()
	S = (table("DEF") as Dictionary).duplicate(true)
	S.merge(((table("PRESETS") as Dictionary)[k].s as Dictionary).duplicate(true), true)
	S.merge({"preset": k, "injSize": 0.0, "ecuIdle": 0.0}, true)
	calculer()


func argent(x: float) -> String:
	return OutilsBE.nombre(OutilsBE.rond(x / 10.0) * 10.0) + " €"


func argent_brut(x: float) -> String:
	return argent(x)


func cout_fabrication() -> float:
	return vehicule.cost
