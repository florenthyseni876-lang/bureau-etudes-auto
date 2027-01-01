extends Node
## Sauvegarde versionnée (autochargée sous le nom « Sauvegarde ») : un fichier JSON lisible, user://sauvegarde.json.
##
## Format (version 3 ; la 2 portait les anciens noms de voitures, voir NomsAnciens) :
##   {"version": 3, "partie": {argent, jour, minute, stats}, "sections": {"joueur": {…}, "atelier": {…}, …}}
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
const VERSION := 3

## Fichier utilisé par défaut (les tests le remplacent pour ne jamais toucher à la vraie sauvegarde du joueur).
var fichier := FICHIER
var trop_recente := false         ## la partie du disque vient d'une version plus récente : ne pas l'écraser
var retenue := false              ## une sauvegarde demandée attend `relacher()` (état provisoire : geste fait pour l'autre joueur)
var _attendue := false
var figeant := false             ## l'état est recopié d'un bloc juste après, dans la même image : inutile de le dupliquer (`copie`)
var _tache := -1                   ## écriture en cours dans un fil (enregistrement automatique)
var _differee_par := {}           ## moments où l'on n'enregistre pas tout seul : id d'objet → vrai
var _sections := {}               ## nom → [ecrire, lire]
var _sections_inconnues := {}     ## sections lues mais sans domaine pour les relire (conservées)

## version de départ → Callable(Dictionary) -> Dictionary (version + 1)
var MIGRATIONS := {
	1: _migrer_1_vers_2,
	2: _migrer_2_vers_3,
}


func enregistrer_section(nom: String, ecrire: Callable, lire: Callable) -> void:
	_sections[nom] = [ecrire, lire]


func retirer_section(nom: String) -> void:
	_sections.erase(nom)


func existe() -> bool:
	return FileAccess.file_exists(fichier) or FileAccess.file_exists(fichier + ".bak")


func effacer() -> void:
	terminer_ecriture()
	for chemin: String in [fichier, fichier + ".bak"] + range(1, VERSION).map(func(v: int) -> String: return copie_de_version(fichier, v)):
		if FileAccess.file_exists(chemin):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))


## Nouvelle partie : l'ancienne n'est pas perdue, elle est rangée à côté (« …_precedente.json », une seule gardée).
func mettre_de_cote() -> void:
	terminer_ecriture()
	if existe():
		var a := ProjectSettings.globalize_path(fichier)
		DirAccess.rename_absolute(a if FileAccess.file_exists(fichier) else a + ".bak", a.get_basename() + "_precedente.json")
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


## Partie abîmée, et sa copie aussi : rangées à côté, sinon l'enregistrement automatique de la partie neuve les effacerait.
func _garder_illisible(chemin: String) -> void:
	var vrai := ProjectSettings.globalize_path(chemin)
	for x: String in ["", ".bak"]:
		if FileAccess.file_exists(chemin + x):
			DirAccess.rename_absolute(vrai + x, vrai.get_basename() + "_illisible.json" + x)


## Partie d'avant une conversion : « sauvegarde.json.v2 ». La copie « .bak », elle, est remplacée à chaque enregistrement.
static func copie_de_version(chemin: String, v: int) -> String:
	return "%s.v%d" % [chemin, v]


## Garde la partie telle que l'ancienne version l'a écrite, à l'octet près : une seule par version, jamais écrasée.
func _garder_avant_conversion(chemin: String, v: int) -> bool:
	var garde := copie_de_version(chemin, v)
	if FileAccess.file_exists(garde):
		return true
	for c: String in [chemin, chemin + ".bak"]:          # celui que `lire_fichier` a lu
		var octets := FileAccess.get_file_as_bytes(c) if FileAccess.file_exists(c) else PackedByteArray()
		var json := JSON.new()
		if octets.is_empty() or json.parse(octets.get_string_from_utf8()) != OK or not json.data is Dictionary:
			continue
		var f := FileAccess.open(garde + ".tmp", FileAccess.WRITE)
		if f == null:
			return false
		var ok := f.store_buffer(octets)
		f.close()
		var vrai := ProjectSettings.globalize_path(garde)
		if not ok or FileAccess.get_file_as_bytes(garde + ".tmp") != octets:
			DirAccess.remove_absolute(vrai + ".tmp")
			return false
		return DirAccess.rename_absolute(vrai + ".tmp", vrai) == OK
	return false


## Dictionnaire JSON d'un fichier ; s'il est absent ou abîmé, celui de sa copie « .bak », puis celui d'une écriture coupée juste avant
## l'échange (« .tmp », s'il est entier) ; {} sinon.
func lire_fichier(chemin: String) -> Dictionary:
	for c: String in [chemin, chemin + ".bak", chemin + ".tmp"]:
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


# ═══════════ Enregistrement automatique (js/40 : toutes les 30 s, voir modules/enregistrement.gd) ═══════════

## Pas d'enregistrement automatique tant que `qui` existe (nuit qui passe, scène dont l'état change sur plusieurs images) ; il
## reprend quand `qui` disparaît ou appelle `ne_plus_differer`.
func differer(qui: Object) -> void:
	_differee_par[qui.get_instance_id()] = true


func ne_plus_differer(qui: Object) -> void:
	_differee_par.erase(qui.get_instance_id())


func differee() -> bool:
	for id: int in _differee_par.keys():
		if is_instance_id_valid(id):
			return true
		_differee_par.erase(id)
	return false


## Enregistre sans à-coup et sans message : l'état est figé d'un bloc, dans cette image (jamais à cheval sur deux instants), puis
## mis en texte et écrit dans un fil. Faux si ce n'est pas le moment.
func enregistrer_en_fond() -> bool:
	if Partie.invite or retenue or trop_recente or differee():
		return false
	if _tache >= 0 and not WorkerThreadPool.is_task_completed(_tache):
		return false                    # disque très lent : la précédente n'est pas finie
	terminer_ecriture()
	figeant = true
	var etat := var_to_bytes(vers_dictionnaire())      # copie complète : le fil ne partage rien avec le jeu
	figeant = false
	_tache = WorkerThreadPool.add_task(_ecrire_en_fond.bind(etat, fichier), true, "Enregistrement automatique")
	return true


## Copie d'une liste ou d'un dictionnaire pour une section : profonde, sauf si l'état est justement en train d'être figé.
func copie(x: Variant) -> Variant:
	return x.duplicate(not figeant)


func _ecrire_en_fond(etat: PackedByteArray, chemin: String) -> void:
	if ecrire_fichier(chemin, JSON.stringify(bytes_to_var(etat), "\t")):
		apres_sauvegarde.emit.call_deferred()
	else:
		push_warning("Enregistrement automatique impossible : disque plein ou dossier protégé.")


## Attend la fin de l'écriture en cours : on ne lit ni n'écrit le fichier en même temps qu'elle.
func terminer_ecriture() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1


func _exit_tree() -> void:
	terminer_ecriture()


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
	terminer_ecriture()
	if not ecrire_fichier(vise, JSON.stringify(vers_dictionnaire(), "\t")):
		Interface.notifier("Sauvegarde impossible : disque plein ou dossier protégé.", "attention")
		return false
	apres_sauvegarde.emit()
	Interface.signaler("✓ Partie enregistrée")
	return true


func charger(chemin: String = "") -> bool:
	if Partie.invite:
		Interface.notifier("Quittez d'abord la partie à deux.", "attention")
		return false
	terminer_ecriture()
	var vise := chemin if chemin != "" else fichier
	if not FileAccess.file_exists(vise) and not FileAccess.file_exists(vise + ".bak"):
		Interface.notifier("Aucune sauvegarde.", "attention")
		return false
	var d := lire_fichier(vise)
	if d.is_empty():
		_garder_illisible(vise)
		Interface.notifier("Votre partie enregistrée est abîmée et ne peut pas être lue. Ses fichiers sont gardés à côté (« …_illisible.json »), rien n'est effacé.", "attention")
		return false
	# partie synchronisée depuis un autre ordinateur où le jeu est plus récent : on n'y touche pas
	trop_recente = int(d.get("version", 1)) > VERSION
	if trop_recente:
		Interface.notifier("Cette partie vient d'une version plus récente du jeu : mettez le jeu à jour pour la reprendre.", "attention")
		return false
	var v := int(d.get("version", 1))
	if v < VERSION and not _garder_avant_conversion(vise, v):
		push_warning("Copie de la partie d'avant conversion impossible : disque plein ou dossier protégé.")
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


## Version 2 : mêmes sections, avec les noms de voitures d'avant (js/44).
static func _migrer_2_vers_3(d: Dictionary) -> Dictionary:
	var n: Dictionary = NomsAnciens.convertir(d.duplicate(true))
	n.version = 3
	return n
