extends Node
## Lanceur unique des tests automatiques : découvre toutes les suites de tests/domaines/*.gd (classe SuiteTests),
## donne une partie neuve à chaque test, chronomètre, écrit le bilan.
##
##   godot --headless --path godot --fixed-fps 60 --audio-driver Dummy res://tests/lancer.tscn            # tout
##   godot … res://tests/lancer.tscn -- atelier                # un domaine
##   godot … res://tests/lancer.tscn -- atelier:2 noyau        # le 2e test d'atelier et tout le noyau
##   godot … -- regions --sans-mesures   |   godot … -- --mesures   # sans, ou seulement, les tests marqués MESURE
## (ou simplement godot/outils/tests.sh, qui lance aussi la fiche technique de la physique).
## Résultats : console et godot/tests/resultats.txt (ignoré par git). Ligne de bilan : « N test(s), M échec(s) ».

const DOSSIER := "res://tests/domaines/"
## Règles proposées au joueur et pas encore dans le jeu : leurs essais sont écrits d'avance, et échouent tant que la règle n'y est pas.
## Jamais dans la suite ; `… lancer.tscn -- --en-attente` les lance seuls. Une règle acceptée : son essai passe dans tests/domaines/.
const ATTENTE := "res://tests/en_attente/"
const ECOUTENT := ["son", "zz_ecoute"]        ## domaines qui ont besoin des sons d'ambiance ; les mesures aussi, pour en compter le coût

var resultats: Array[String] = []
var echecs := 0


func _ready() -> void:
	Partie.temps_fige = true
	PrechauffageVoitures.attendre = false
	Sauvegarde.fichier = "user://tests_sauvegarde.json"   # jamais la vraie sauvegarde du joueur
	var demandes := Array(OS.get_cmdline_user_args())
	var domaines := demandes.filter(func(a: String) -> bool: return a != "" and not a.begins_with("--")).map(func(a: String) -> String: return a.get_slice(":", 0))
	Ambiance.calcul = domaines.is_empty() or "--mesures" in demandes or domaines.any(func(d: String) -> bool: return d in ECOUTENT)
	_lancer.call_deferred()


## Suites trouvées : [[nom du domaine, SuiteTests]], dans l'ordre alphabétique (noyau inclus).
func _suites() -> Array:
	var noms: Array[String] = []
	var dossier := ATTENTE if "--en-attente" in OS.get_cmdline_user_args() else DOSSIER
	for f in DirAccess.get_files_at(dossier):
		if f.ends_with(".gd"):
			noms.append(f.get_basename())
	noms.sort()
	var suites := []
	for n in noms:
		var script: GDScript = load(dossier + n + ".gd")
		if script == null or not script.can_instantiate():
			push_error("%s : script illisible (erreur de syntaxe ?)" % n)
			echecs += 1
			resultats.append("ÉCHEC [%s] la suite ne se charge pas (erreur de syntaxe)" % n)
			continue
		var s: Variant = script.new()
		if s is SuiteTests:
			suites.append([n, s])
		else:
			push_warning("%s n'hérite pas de SuiteTests : ignoré" % n)
	return suites


func _choisi(domaine: String, numero: int, filtres: Array) -> bool:
	if filtres.is_empty():
		return true
	for f: String in filtres:
		if f == domaine or f == "%s:%d" % [domaine, numero]:
			return true
	return false


func _lancer() -> void:
	var options := OS.get_cmdline_user_args()
	var filtres := Array(options).filter(func(a: String) -> bool: return a != "" and not a.begins_with("--"))
	var total := 0
	for paire: Array in _suites():
		var domaine: String = paire[0]
		var suite: SuiteTests = paire[1]
		add_child(suite)
		var liste: Array = suite.tests()
		for i in liste.size():
			if not _choisi(domaine, i + 1, filtres):
				continue
			var mesure: bool = liste[i].size() > 2 and liste[i][2] == SuiteTests.MESURE
			if options.has("--mesures" if not mesure else "--sans-mesures"):
				continue
			total += 1
			Partie.temps_fige = true            # un essai qui a remis l'heure en marche ne la laisse pas tourner pour le suivant
			await suite._nouveau_jeu()
			var debut := Time.get_ticks_msec()
			var res: Array = await (liste[i][1] as Callable).call()
			if res.size() < 2:       # le test s'est arrêté sur une erreur de script : un échec, pas un blocage
				res = [false, "erreur de script, voir le journal"]
			var ok: bool = res[0]
			var ligne := "%s [%s] %s : %s (%.1f s)" % ["OK   " if ok else "ÉCHEC", domaine, liste[i][0], res[1], (Time.get_ticks_msec() - debut) / 1000.0]
			print(ligne)
			resultats.append(ligne)
			if not ok:
				echecs += 1
		# libère la scène et la suite avant la suivante (sons synthétisés, voitures)
		if suite.jeu:
			suite.jeu.queue_free()
			suite.jeu = null
		Interface.fermer_tout()
		suite.queue_free()
		await get_tree().process_frame
	var bilan := "%d test(s), %d échec(s)" % [total, echecs]
	print(bilan)
	resultats.append(bilan)
	var f := FileAccess.open("res://tests/resultats.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(resultats) + "\n")
		f.close()
	for k in 5:
		await get_tree().process_frame
	Fermeture.quitter(get_tree(), 1 if echecs > 0 else 0)
