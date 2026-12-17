extends Node
## État de la partie (autochargé sous le nom « Etat ») : argent, heure du jour, statistiques, sauvegarde.
## La sauvegarde est un fichier JSON lisible : user://sauvegarde.json.

signal argent_change(montant: float)
signal message(texte: String, genre: String)   ## notifications à l'écran : genre = "info", "bien", "attention"
signal avant_sauvegarde    ## juste avant l'écriture : chacun range son état dans `extra`
signal apres_chargement    ## juste après la lecture : chacun relit son état dans `extra`

const FICHIER := "user://sauvegarde.json"
## Fichier utilisé par défaut (les tests le remplacent pour ne jamais toucher à la vraie sauvegarde du joueur).
var fichier := FICHIER
const VERSION := 1
## Vitesse du temps : 1 seconde réelle = 1 minute de jeu (une journée dure 24 minutes).
const MINUTES_PAR_SECONDE := 1.0

var argent := 150.0
var jour := 1
var minute := 8.0 * 60.0      ## minute du jour (0..1440)
var temps_fige := false       ## tests et captures : l'heure ne bouge pas
var stats := {"vidanges": 0, "gains": 0.0, "km": 0.0}
## Données que les autres systèmes ajoutent à la sauvegarde (position de la voiture, travail en cours…).
var extra := {}


func _process(delta: float) -> void:
	if temps_fige or get_tree().paused:
		return
	minute += delta * MINUTES_PAR_SECONDE
	if minute >= 1440.0:
		minute -= 1440.0
		jour += 1


func heure_texte() -> String:
	var m := int(minute)
	return "%02d:%02d" % [m / 60, m % 60]


func gagner(montant: float, raison: String = "") -> void:
	argent += montant
	stats.gains = float(stats.gains) + montant
	argent_change.emit(argent)
	if raison != "":
		message.emit("%s : +%s" % [raison, euros(montant)], "bien")


func depenser(montant: float) -> bool:
	if montant > argent:
		return false
	argent -= montant
	argent_change.emit(argent)
	return true


static func euros(v: float) -> String:
	var entier := int(floor(absf(v)))
	var cents := int(round((absf(v) - entier) * 100.0))
	if cents == 100:
		entier += 1
		cents = 0
	var s := str(entier)
	var groupes := ""
	while s.length() > 3:
		groupes = "\u202f" + s.substr(s.length() - 3) + groupes
		s = s.substr(0, s.length() - 3)
	return "%s%s%s,%02d €" % ["−" if v < 0 else "", s, groupes, cents]


func vers_dictionnaire() -> Dictionary:
	return {"version": VERSION, "argent": argent, "jour": jour, "minute": minute, "stats": stats, "extra": extra}


func depuis_dictionnaire(d: Dictionary) -> void:
	argent = float(d.get("argent", 150.0))
	jour = int(d.get("jour", 1))
	minute = float(d.get("minute", 480.0))
	var s: Variant = d.get("stats", {})
	if s is Dictionary:
		stats.merge(s, true)
	var e: Variant = d.get("extra", {})
	extra = e if e is Dictionary else {}
	argent_change.emit(argent)


## Enregistre la partie (les systèmes qui ont un état à sauver écoutent `avant_sauvegarde`).
func sauvegarder(chemin: String = "") -> bool:
	var fichier_vise := chemin if chemin != "" else fichier
	avant_sauvegarde.emit()
	var f := FileAccess.open(fichier_vise, FileAccess.WRITE)
	if f == null:
		message.emit("Sauvegarde impossible.", "attention")
		return false
	f.store_string(JSON.stringify(vers_dictionnaire(), "\t"))
	f.close()
	message.emit("Partie enregistrée.", "info")
	return true


func charger(chemin: String = "") -> bool:
	var fichier_vise := chemin if chemin != "" else fichier
	if not FileAccess.file_exists(fichier_vise):
		message.emit("Aucune sauvegarde.", "attention")
		return false
	var texte := FileAccess.get_file_as_string(fichier_vise)
	var d: Variant = JSON.parse_string(texte)
	if not d is Dictionary:
		message.emit("Sauvegarde illisible.", "attention")
		return false
	depuis_dictionnaire(d)
	apres_chargement.emit()
	message.emit("Partie chargée.", "info")
	return true


## Nouvelle partie : efface la sauvegarde et repart de zéro (la scène est rechargée par l'appelant).
func nouvelle_partie() -> void:
	if FileAccess.file_exists(fichier):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))
	depuis_dictionnaire({"argent": 150.0, "jour": 1, "minute": 480.0})
	stats = {"vidanges": 0, "gains": 0.0, "km": 0.0}


func sauvegarde_existe() -> bool:
	return FileAccess.file_exists(fichier)
