extends Node
## Sauvegarde versionnée (autochargée sous le nom « Sauvegarde ») : un fichier JSON lisible, user://sauvegarde.json.
##
## Format (version 2) :
##   {"version": 2, "partie": {argent, jour, minute, stats}, "sections": {"joueur": {…}, "atelier": {…}, …}}
## Chaque domaine possède SA section : il l'enregistre avec `enregistrer_section(nom, ecrire, lire)`.
##   · ecrire : Callable sans argument → Dictionary (appelé à chaque sauvegarde) ;
##   · lire   : Callable(Dictionary) (appelé au chargement, avec {} si la section n'existe pas encore).
## Une section inconnue (domaine absent de cette version du jeu) est conservée telle quelle à la sauvegarde suivante.
##
## Migrations : quand le format change, on monte VERSION et on ajoute MIGRATIONS[ancienne] = fonction qui transforme
## un dictionnaire de l'ancienne version en la suivante. Les migrations s'enchaînent (1 → 2 → 3…) au chargement.

signal apres_chargement      ## toutes les sections ont été relues
signal apres_sauvegarde

const FICHIER := "user://sauvegarde.json"
const VERSION := 2

## Fichier utilisé par défaut (les tests le remplacent pour ne jamais toucher à la vraie sauvegarde du joueur).
var fichier := FICHIER
var trop_recente := false         ## la partie du disque vient d'une version plus récente : ne pas l'écraser
var retenue := false              ## une sauvegarde demandée attend `relacher()` (état provisoire : geste fait pour l'autre joueur)
var _attendue := false
var _sections := {}               ## nom → [ecrire, lire]
var _sections_inconnues := {}     ## sections lues mais sans domaine pour les relire (conservées)

## version de départ → Callable(Dictionary) -> Dictionary (version + 1)
var MIGRATIONS := {
	1: _migrer_1_vers_2,
}


func enregistrer_section(nom: String, ecrire: Callable, lire: Callable) -> void:
	_sections[nom] = [ecrire, lire]


func retirer_section(nom: String) -> void:
	_sections.erase(nom)


func existe() -> bool:
	return FileAccess.file_exists(fichier) or FileAccess.file_exists(fichier + ".bak")


func effacer() -> void:
	for chemin: String in [fichier, fichier + ".bak"]:
		if FileAccess.file_exists(chemin):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))


## Nouvelle partie : l'ancienne n'est pas perdue, elle est rangée à côté (« …_precedente.json », une seule gardée).
func mettre_de_cote() -> void:
	if existe():
		var a := ProjectSettings.globalize_path(fichier)
		DirAccess.rename_absolute(a, a.get_basename() + "_precedente.json")
	effacer()


## Écriture sûre : d'abord un fichier provisoire, puis l'échange ; la version d'avant devient « .bak ». Une coupure, un disque
## plein ou une synchronisation en ligne au mauvais moment ne laissent jamais un fichier à moitié écrit.
func ecrire_fichier(chemin: String, texte: String) -> bool:
	var vrai := ProjectSettings.globalize_path(chemin)
	var f := FileAccess.open(chemin + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	var ok := f.store_string(texte)
	f.close()
	if not ok or FileAccess.get_file_as_bytes(chemin + ".tmp").size() != texte.to_utf8_buffer().size():
		DirAccess.remove_absolute(vrai + ".tmp")
		return false
	if FileAccess.file_exists(chemin):
		if FileAccess.file_exists(chemin + ".bak"):
			DirAccess.remove_absolute(vrai + ".bak")
		DirAccess.rename_absolute(vrai, vrai + ".bak")
	return DirAccess.rename_absolute(vrai + ".tmp", vrai) == OK


## Dictionnaire JSON d'un fichier ; s'il est absent ou abîmé, celui de sa copie « .bak » ; {} si les deux manquent.
func lire_fichier(chemin: String) -> Dictionary:
	for c: String in [chemin, chemin + ".bak"]:
		if FileAccess.file_exists(c):
			var json := JSON.new()
			if json.parse(FileAccess.get_file_as_string(c)) == OK and json.data is Dictionary:
				return json.data
	return {}


## Résumé de la partie enregistrée, pour le menu : {jour, argent, date} ou {}.
func resume() -> Dictionary:
	var d := lire_fichier(fichier)
	if d.is_empty():
		return {}
	d = migrer(d)
	var p: Dictionary = d.get("partie", {})
	return {"jour": int(p.get("jour", 1)), "argent": float(p.get("argent", 0.0)), "date": str(d.get("date", ""))}


## Dictionnaire complet de la partie (ce qui est écrit sur le disque).
func vers_dictionnaire() -> Dictionary:
	var sections := _sections_inconnues.duplicate(true)
	for nom: String in _sections:
		var ecrire: Callable = _sections[nom][0]
		if ecrire.is_valid():
			sections[nom] = ecrire.call()
	return {"version": VERSION, "date": Time.get_datetime_string_from_system(false, true), "partie": Partie.vers_dictionnaire(), "sections": sections}


## Fin d'un état provisoire : la sauvegarde demandée entre-temps est faite.
func relacher() -> void:
	retenue = false
	if _attendue:
		_attendue = false
		sauvegarder()


func sauvegarder(chemin: String = "") -> bool:
	if Partie.invite:
		Interface.notifier("Vous jouez chez l'autre joueur : votre propre partie est à l'abri, telle que vous l'avez laissée.", "info")
		return false
	if retenue and chemin == "":
		_attendue = true
		return true
	var vise := chemin if chemin != "" else fichier
	if trop_recente:
		Interface.notifier("Partie non enregistrée : elle vient d'une version plus récente du jeu. Mettez le jeu à jour.", "attention")
		return false
	if not ecrire_fichier(vise, JSON.stringify(vers_dictionnaire(), "\t")):
		Interface.notifier("Sauvegarde impossible : disque plein ou dossier protégé.", "attention")
		return false
	apres_sauvegarde.emit()
	Interface.notifier("Partie enregistrée.", "info")
	return true


func charger(chemin: String = "") -> bool:
	if Partie.invite:
		Interface.notifier("Quittez d'abord la partie à deux.", "attention")
		return false
	var vise := chemin if chemin != "" else fichier
	if not FileAccess.file_exists(vise) and not FileAccess.file_exists(vise + ".bak"):
		Interface.notifier("Aucune sauvegarde.", "attention")
		return false
	var d := lire_fichier(vise)
	if d.is_empty():
		Interface.notifier("Sauvegarde illisible.", "attention")
		return false
	# partie synchronisée depuis un autre ordinateur où le jeu est plus récent : on n'y touche pas
	trop_recente = int(d.get("version", 1)) > VERSION
	if trop_recente:
		Interface.notifier("Cette partie vient d'une version plus récente du jeu : mettez le jeu à jour pour la reprendre.", "attention")
		return false
	appliquer(d)
	Interface.notifier("Partie chargée.", "info")
	return true


## Applique un dictionnaire de sauvegarde (de n'importe quelle version connue).
func appliquer(d: Dictionary) -> void:
	d = migrer(d)
	Partie.depuis_dictionnaire(d.get("partie", {}))
	var sections: Dictionary = d.get("sections", {})
	_sections_inconnues = {}
	for nom: String in sections:
		if not _sections.has(nom):
			_sections_inconnues[nom] = sections[nom]
	for nom: String in _sections:
		var lire: Callable = _sections[nom][1]
		if lire.is_valid():
			var s: Variant = sections.get(nom, {})
			lire.call(s if s is Dictionary else {})
	apres_chargement.emit()


## Fait passer un dictionnaire de sa version à la version courante.
func migrer(d: Dictionary) -> Dictionary:
	var v := int(d.get("version", 1))
	while v < VERSION:
		if not MIGRATIONS.has(v):
			push_error("Sauvegarde : pas de migration depuis la version %d" % v)
			break
		d = (MIGRATIONS[v] as Callable).call(d)
		v = int(d.get("version", v + 1))
	return d


## Version 1 (prototype, jalon 3) : {version, argent, jour, minute, stats, extra:{joueur, atelier}}.
static func _migrer_1_vers_2(d: Dictionary) -> Dictionary:
	var extra: Variant = d.get("extra", {})
	return {
		"version": 2,
		"partie": {"argent": d.get("argent", 150.0), "jour": d.get("jour", 1), "minute": d.get("minute", 480.0), "stats": d.get("stats", {})},
		"sections": extra if extra is Dictionary else {},
	}
