extends Node
## Écran de démarrage, dans un moteur à part (tests/domaines/demarrage.gd) : -- <part de la barre où fermer la fenêtre, « fin », ou « libre » : sans y toucher>.
## « n-… » : la même chose pour l'écran d'une nouvelle partie, demandée une fois la première bâtie et enregistrée.
## Ne nomme aucune classe du jeu : elles seraient lues avant l'écran, et l'essai ne prouverait rien.

func _ready() -> void:
	Sauvegarde.fichier = "user://tests_demarrage_%s.json" % OS.get_cmdline_user_args()[0].replace(".", "_")
	Sauvegarde.effacer()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_derouler.call_deferred()


func _derouler() -> void:
	var arbre := get_tree()
	var quand := OS.get_cmdline_user_args()[0]
	var parent := get_parent()
	parent.remove_child(self)
	arbre.root.add_child(self)
	arbre.current_scene = null
	arbre.change_scene_to_file("res://scenes/demarrage.tscn")
	await arbre.scene_changed
	var ecran := arbre.current_scene
	print("DEMARRAGE legere %s" % (not ResourceLoader.has_cached("res://scripts/jeu.gd") and not ResourceLoader.has_cached("res://scripts/monde/ville.gd")))
	if quand == "libre":
		return
	if quand.begins_with("n-"):
		while is_instance_valid(ecran):
			await arbre.process_frame
		var premier := arbre.current_scene
		Partie.argent = 4321.0
		Sauvegarde.sauvegarder()
		quand = quand.trim_prefix("n-")
		load("res://scripts/ui/menu_principal.gd").call("_recommencer", premier)
		ecran = arbre.current_scene
	await _suivre(ecran, quand)
	print("DEMARRAGE partie enregistrée %s" % Sauvegarde.existe())
	arbre.root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	print("DEMARRAGE après fermeture %s" % Sauvegarde.existe())


func _suivre(ecran: Node, quand: String) -> void:
	var arbre := get_tree()
	var valeurs: Array[float] = []
	var textes: Array[String] = []
	var pire := 0.0
	var avant := Time.get_ticks_msec()
	while is_instance_valid(ecran):
		var v: float = ecran.barre.value
		if valeurs.is_empty() or v != valeurs[-1]:
			valeurs.append(v)
		if textes.is_empty() or ecran.texte.text != textes[-1]:
			textes.append(ecran.texte.text)
		if quand != "fin" and v >= float(quand):
			print("DEMARRAGE ferme a %.2f (%s)" % [v, textes[-1]])
			return
		await arbre.process_frame
		if Time.get_ticks_msec() - avant > 150 and is_instance_valid(ecran):
			print("DEMARRAGE image de %d ms avant %.2f" % [Time.get_ticks_msec() - avant, ecran.barre.value])
		pire = maxf(pire, Time.get_ticks_msec() - avant)
		avant = Time.get_ticks_msec()
	var jeu := arbre.current_scene
	var croissant := range(1, valeurs.size()).all(func(i: int) -> bool: return valeurs[i] >= valeurs[i - 1])
	print("DEMARRAGE fini jeu=%s pret=%s menu=%s 3d=%s traite=%s croissant=%s argent=%d parties=%d pas=%d pire=%d textes=%s" % [jeu.name, jeu.get("pret"), jeu.has_node("MenuPrincipal"),
		not arbre.root.disable_3d, jeu.process_mode == Node.PROCESS_MODE_INHERIT, croissant, Partie.argent, arbre.root.get_children().filter(func(n: Node) -> bool: return n.has_method("ajouter_voiture")).size(), valeurs.size(), pire, "/".join(textes)])
