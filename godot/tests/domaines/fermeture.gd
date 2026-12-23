extends SuiteTests
## Partie interrompue pendant la construction d'une région : quitter le jeu, ou « nouvelle partie ». Chaque essai est un
## moteur à part (tests/fermeture.tscn), interrompu à un instant différent de la construction : il doit se fermer avec le
## code 0, sans erreur de script, et ne rien laisser derrière lui.

## [unité, images écoulées depuis le début de la construction, action] ; à l'image 3, la Corniche attend le calcul du relief.
## Balayage complet (quatre régions, tous les instants) : outils/balayer_fermeture.sh.
const ESSAIS: Array[Array] = [["reg-montagne", "3", "quitter"], ["reg-banlieue", "0", "quitter"], ["reg-port", "8", "quitter"],
	["reg-campagne", "12", "quitter"], ["reg-montagne", "3", "nouvelle"]]
const PARALLELE := 4
const LIMITE_MS := 90000
## Signes d'une coroutine restée en vie après la partie (les derniers : ses nœuds et ses ressources ont fui).
const ERREURS := ["handle_crash", "SCRIPT ERROR", "Resumed function", "\"data.tree\" is null", "resources still in use at exit", "RID allocations"]


func tests() -> Array:
	return [
		["Partie libérée pendant la construction : les coroutines abandonnent", _test_abandon],
		["Voitures reparties : points, gestes et réglages vraiment libérés", _test_liberes],
		["Quitter ou recommencer pendant la construction d'une région", _test_interruptions, MESURE],
	]


## Dans le même moteur : la scène est libérée en pleine construction ; aucun nœud ne doit rester hors de la scène.
func _test_abandon() -> Array:
	var erreurs: Array[String] = []
	for essai: Array in ESSAIS.slice(0, 4):
		await _nouveau_jeu()
		var regions := Regions.instance
		var avant := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		var unite: Dictionary = regions.unites.filter(func(u: Dictionary) -> bool: return u.id == essai[0])[0]
		jeu.camera.set_process(false)
		jeu.camera.set_physics_process(false)
		var c := (unite.boite as Rect2).get_center()
		jeu.camera.global_position = Vector3(c.x, 30.0, c.y)
		regions._file.assign([unite])
		for i in 600:
			if unite.etat != "attente":
				break
			await get_tree().process_frame
		for i in int(essai[1]):
			await get_tree().process_frame
		if unite.etat != "construction":
			erreurs.append("%s : %s" % [essai[0], unite.etat])
		jeu.free()
		jeu = null
		await get_tree().process_frame
		var restes := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) - avant
		if restes > 0 or not Regions.ferme():
			erreurs.append("%s : %d nœuds oubliés" % [essai[0], restes])
	return [erreurs.is_empty(), "4 régions interrompues, aucun nœud oublié" if erreurs.is_empty() else " | ".join(erreurs)]



## Un point d'interaction dont une fonction le nomme lui-même se retient pour toujours, avec les gestes et la voiture.
func _test_liberes() -> Array:
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	for k: String in ReglesAtelier.competences() + ["preparation"]:
		a.xp[k] = 5000.0
	var suivis := {}
	var toutes := Catalogues.pieces().map(func(p: Dictionary) -> String: return str(p.id))
	for mdl: String in ["golf7", "p208", "golf4"]:
		var l := toutes.filter(func(id: String) -> bool: return PiecesAuto.applique(mdl, id))
		var o := a.faire_venir_client(true, {"travaux": l, "nom": "Tout", "mdl": mdl, "rend": false})
		a.accepter(o)
		a.voiture_de(o).placer((a.garage_de(o).ponts[0] as PontElevateur).global_position, 0.0)
		jeu.pieton.placer(a.voiture_de(o).global_position + Vector3(1.8, 0, 0), 0.0)
		await _images(6)
		for i: Interactif in jeu.interactions.liste:
			i.est_visible()
			if not suivis.has(i.get_instance_id()):
				suivis[i.get_instance_id()] = [i.nom, weakref(i)]
		for g: GestesTravail in a.familles_de(o):
			suivis[g.get_instance_id()] = [(g.get_script() as GDScript).get_global_name(), weakref(g)]
		a._faire_partir(o)
		await _images(3)
	jeu.free()
	jeu = null
	await get_tree().process_frame
	await get_tree().process_frame
	var restes: Array = suivis.values().filter(func(x: Array) -> bool: return (x[1] as WeakRef).get_ref() != null).map(func(x: Array) -> String: return x[0])
	return [restes.is_empty() and suivis.size() > 200, "%d points et gestes suivis, %d encore là%s" % [suivis.size(), restes.size(), "" if restes.is_empty() else " : " + ", ".join(restes.slice(0, 8))]]


func _test_interruptions() -> Array:
	var a_faire := ESSAIS.duplicate()
	var total := a_faire.size()
	var en_cours: Array[Dictionary] = []
	var erreurs: Array[String] = []
	while not a_faire.is_empty() or not en_cours.is_empty():
		while en_cours.size() < PARALLELE and not a_faire.is_empty():
			en_cours.append(_lancer(a_faire.pop_front()))
		for e: Dictionary in en_cours.duplicate():
			_lire(e)
			if OS.is_process_running(e.pid):
				if Time.get_ticks_msec() - int(e.debut) < LIMITE_MS:
					continue
				OS.kill(e.pid)
				erreurs.append("%s : bloqué" % e.nom)
			else:
				var defaut := _defaut(e)
				if defaut != "":
					erreurs.append("%s : %s" % [e.nom, defaut])
			en_cours.erase(e)
		await get_tree().process_frame
		OS.delay_msec(20)
	return [erreurs.is_empty(), "%d fermetures en pleine construction%s" % [total,
		", toutes propres" if erreurs.is_empty() else " ; ERREURS : " + " | ".join(erreurs)]]


func _lancer(essai: Array) -> Dictionary:
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
		"--audio-driver", "Dummy", "res://tests/fermeture.tscn", "--"])
	args.append_array(PackedStringArray(essai))
	var p := OS.execute_with_pipe(OS.get_executable_path(), args, false)
	return {"nom": "_".join(essai), "sorties": [p.stdio, p.stderr], "octets": PackedByteArray(), "pid": p.pid, "debut": Time.get_ticks_msec()}


## Vide les sorties du moteur : elles contiennent aussi ce qu'il écrit tout à la fin (plantage, fuites).
func _lire(e: Dictionary) -> void:
	var octets: PackedByteArray = e.octets
	for f: FileAccess in e.sorties:
		var bloc := f.get_buffer(4096)
		while not bloc.is_empty():
			octets.append_array(bloc)
			bloc = f.get_buffer(4096)
	e.octets = octets


## Ce qui cloche dans un essai terminé, ou "".
func _defaut(e: Dictionary) -> String:
	var code := OS.get_process_exit_code(e.pid)
	if code != 0:
		return "code de sortie %d" % code
	_lire(e)
	var texte := (e.octets as PackedByteArray).get_string_from_utf8()
	if not texte.contains("FERMETURE %s construction" % String(e.nom).get_slice("_", 0)):
		return "la construction n'était pas en cours"
	for m: String in ERREURS:
		if texte.contains(m):
			# les lignes fautives, et ce que le moteur en dit juste après (type des ressources oubliées, pile du script)
			var l := texte.split("\n")
			var dit: Array[String] = []
			for i in l.size():
				if ERREURS.any(func(x: String) -> bool: return l[i].contains(x)) or l[i].begins_with("ERROR") or l[i].contains("Leaked"):
					for k in range(i, mini(i + 3, l.size())):
						dit.append(l[k].strip_edges().left(220))
			print("FERMETURE FAUTIVE %s\n  %s" % [e.nom, "\n  ".join(dit.slice(0, 40))])
			return "%s (%s)" % [m, dit[0] if not dit.is_empty() else ""]
	return ""
