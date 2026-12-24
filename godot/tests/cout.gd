extends Node
## Ce que coûte chaque morceau du jeu à chaque image, sur une partie enregistrée : les _process et _physics_process de chaque nœud sont
## chronométrés un par un, puis additionnés par script. Indépendant de la vitesse de l'affichage, peu sensible au bruit de la machine.
##   godot --headless --path . --audio-driver Dummy res://tests/cout.tscn -- <partie.json> [--images=N]

const TOURS := 40


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_derouler.call_deferred()


func _derouler() -> void:
	var images := 600
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--images="):
			images = int(x.get_slice("=", 1))
		else:
			DirAccess.copy_absolute(x, ProjectSettings.globalize_path("user://cout.json"))
	Sauvegarde.fichier = "user://cout.json"
	MenuPrincipal.passer = true
	var jeu := (load("res://scenes/jeu.tscn") as PackedScene).instantiate() as Jeu
	add_child(jeu)
	for i in images:
		await get_tree().process_frame
	Sauvegarde.fichier = "user://cout_rien.json"
	var par := {}
	var total := 0.0
	for n: Node in jeu.find_children("*", "", true, false) + [jeu]:
		if not is_instance_valid(n) or n.get_script() == null:
			continue
		for f: Array in [["_process", n.is_processing()], ["_physics_process", n.is_physics_processing()]]:
			if not f[1] or not n.has_method(f[0]):
				continue
			var l := []
			for i in TOURS:
				var t := Time.get_ticks_usec()
				n.call(f[0], 1.0 / 60.0)
				l.append(Time.get_ticks_usec() - t)
			var ms: float = l.reduce(func(a: float, b: int) -> float: return a + b, 0.0) / TOURS / 1000.0
			var cle := "%s.%s" % [(n.get_script() as Script).resource_path.get_file().get_basename(), f[0]]
			var p: Array = par.get_or_add(cle, [0.0, 0])
			p[0] += ms
			p[1] += 1
			total += ms
	var noms := par.keys()
	noms.sort_custom(func(a: String, b: String) -> bool: return par[a][0] > par[b][0])
	print("COÛT jour %d %s · %.2f ms par image · voitures %d · ordres %d · actifs %d" % [Partie.jour, Partie.heure_texte(), total, jeu.voitures.size(), jeu.atelier.ordres.size(), par.size()])
	for k: String in noms.slice(0, 14):
		print("COÛT   %6.2f ms  ×%d  %s" % [par[k][0], par[k][1], k])
	Fermeture.quitter(get_tree())
