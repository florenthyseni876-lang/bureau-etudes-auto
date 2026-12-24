extends Node
## Mesure : combien de temps chaque écran fige l'image à son ouverture, puis à chaque onglet.
##   godot --headless … res://tests/ecrans.tscn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_derouler.call_deferred()


func _derouler() -> void:
	Panneau.immediat = "--dun-coup" in OS.get_cmdline_user_args()
	Sauvegarde.fichier = "user://ecrans.json"
	ConstructeurBE.fichier = "user://ecrans_constructeur.json"
	var jeu := (load("res://scenes/jeu.tscn") as PackedScene).instantiate() as Jeu
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	Partie.argent = 200000.0
	var car := jeu.get_meta("carriere") as Carriere
	car.embaucher("patron")
	Societe.op(car.societe("garage1"), 50000.0, "Apport", "cap")
	for i in 3:
		jeu.atelier.faire_venir_client(true)
	var e := ConstructeurBE.fonder_a_part({"y": 1980, "diff": "nor", "co": "Mesure"})
	e.G.spd = 0.0
	e.concevoir()
	e.G.wiz.max = 6
	# les modèles de voitures finissent de se préparer : ils fausseraient la mesure
	for i in 1200:
		await get_tree().process_frame
		if i > 300 and FabriqueVoitures.en_cours() == 0 and FabriqueVoitures.nb_calcules() == 0:
			break
	var cid: String = Vitrines.liste()[0].id
	var ecrans := {
		"carnet": func() -> void: Carnet.ouvrir(jeu),
		"carte": func() -> void: Carte.instance.ouvrir_grande_carte(),
		"carrière": func() -> void: PanneauxCarriere.carriere(car),
		"biens": func() -> void: PanneauxImmo.mes_biens(car),
		"comptoir": func() -> void: PanneauxAtelier.comptoir(jeu.atelier, "garage1"),
		"concession": func() -> void: PanneauxConcession.ouvrir(car, cid),
		"magasin": func() -> void: PanneauxMagasin.ouvrir(car),
		"tuning": func() -> void: PanneauxTuning.menu(Tuning.de(jeu), "tune1"),
		"gestion": func() -> void: PanneauxGestion.ouvrir(car, "garage1"),
		"patron": func() -> void: PanneauxPatron.ouvrir(car, "garage1"),
		"école": func() -> void: PanneauxCarriere.ecole(car),
		"conception": func() -> void: EcranConception.ouvrir(car, e),
		"siège": func() -> void: EcranMarque.ouvrir(car, 0, e),
		"menu": func() -> void: jeu.menu.ouvrir(),
	}
	for passe in 2:
		print("ÉCRANS · %s passage (ms) : construction, puis pire image suivante ; onglets : pire image de chacun" % ["premier", "deuxième"][passe])
		for nom: String in ecrans:
			var t := Time.get_ticks_usec()
			ecrans[nom].call()
			var bati := (Time.get_ticks_usec() - t) / 1000.0
			var pire := await _pire(12)
			var onglets: Array[String] = []
			var p := Interface.panneau_actif() as Panneau
			for i in range(1, p.nombre_onglets() if p else 0):
				t = Time.get_ticks_usec()
				p.choisir_onglet(i)
				onglets.append("%.0f" % maxf((Time.get_ticks_usec() - t) / 1000.0, await _pire(6)))
			print("  %-11s %6.1f  %6.1f   %s" % [nom, bati, pire, " ".join(onglets)])
			Interface.fermer_tout()
			jeu.menu.fermer()
			await _pire(8)
	Fermeture.quitter(get_tree())


func _pire(n: int) -> float:
	var pire := 0.0
	for i in n:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		pire = maxf(pire, (Time.get_ticks_usec() - t) / 1000.0)
	return pire
