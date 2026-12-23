extends PlansCaptures
## Captures du métier de dépanneur (lot 10) : automobiliste en panne, câbles, travail sur place, dialogue, carte.

func plans() -> Dictionary:
	return {
		"depannage_scene": [18.8 * 60, _plan_scene],
		"depannage_cables": [11.0 * 60, _plan_cables],
		"depannage_roue": [11.0 * 60, _plan_roue],
		"depannage_dialogue": [11.0 * 60, _plan_dialogue],
		"depannage_diagnostic": [11.0 * 60, _plan_diagnostic],
		"depannage_carte": [11.0 * 60, _plan_carte],
	}


func _preparer(id: String) -> Depannage:
	Interface.fermer_tout()
	var d := Depannage.de(jeu)
	d.hasard = false
	d._tout_retirer()
	Tuning.de(jeu).lire({})        # restes d'un autre plan
	Partie.argent = 640.0
	d.ma.coffre = {"outils": {"cric": 1, "cables": 1, "roue": 1, "sangle": 1}, "conso": {}, "pieces": {}}
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(5.4, 0, -99), 0.0)
	d._rng.seed = 7
	d.creer({"id": id, "pos": Vector3(5.4, 0, -88), "cap": PI})
	d.actif.etat = "aide"
	await _attendre(3)
	return d


func _regard(de_ou: Vector3, vers: Vector3) -> void:
	jeu.pieton.placer(de_ou, 0.0)
	await _attendre(3)
	jeu.pieton.regarder(vers)
	await _attendre(8)


func _plan_scene() -> void:
	var d := await _preparer("batterie_plate")
	d.set_process(false)
	d._feux.emission_energy_multiplier = 3.0
	await _regard(Vector3(1.5, 0, -78.5), Vector3(5.0, 0.7, -88))


func _plan_cables() -> void:
	var d := await _preparer("batterie_plate")
	d.set_process(true)
	jeu.voiture.placer(Vector3(5.4, 0, -94.5), 0.0)
	d.examiner("ecoute")
	d.reparer()
	for i in 6:
		d.procedure.geste(i)
	Interface.fermer_tout()
	await _attendre(60)
	await _regard(Vector3(1.9, 0, -90.4), Vector3(5.3, 0.75, -91.4))


func _plan_roue() -> void:
	var d := await _preparer("pneu")
	await _regard(Vector3(7.6, 0, -92.6), Vector3(5.7, 0.35, -89.4))


func _plan_dialogue() -> void:
	var d := await _preparer("durite")
	d.actif.etat = "attend"
	PanneauxDepannage.dialogue(d)
	await _attendre(6)


func _plan_diagnostic() -> void:
	var d := await _preparer("durite")
	d.examiner("tour")
	d.examiner("capot")
	PanneauxDepannage.dialogue(d)
	await _attendre(6)


func _plan_carte() -> void:
	await _preparer("pneu")
	await _regard(Vector3(7.5, 0, -62), Vector3(5, 0.7, -88))
