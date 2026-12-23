extends PlansCaptures
## Carrière de constructeur et écrans récents, à la manette, taille du Steam Deck : fondation, conception avec l'aide, carte, tuning.


func plans() -> Dictionary:
	return {"constructeur_menu": [11.0 * 60, _plan_menu], "constructeur_fondation": [11.0 * 60, _plan_fondation], "constructeur_conception": [11.0 * 60, _plan_conception],
		"manette_carte": [11.0 * 60, _plan_carte]}


func _manette() -> Carriere:
	Reglages.manette_active = true
	get_window().content_scale_factor = Reglages.ECHELLES[1]
	return jeu.get_meta("carriere") as Carriere


func _plan_menu() -> void:
	_manette()
	MenuPrincipal.ouvrir(jeu)
	await _attendre(6)


func _plan_fondation() -> void:
	ConstructeurBE.fondation(_manette())
	await _attendre(6)


func _plan_conception() -> void:
	var car := _manette()
	var e := ConstructeurBE.new()
	e.nouvelle({"y": 1900, "diff": "nor", "co": "Voitures Lebrun"})
	e.accorder()
	e.concevoir()
	ConstructeurBE.fichier = "user://captures_constructeur.json"
	var c := EcranConception.ouvrir(car, e)
	await _attendre(6)
	for b: Control in c._onglets.get_current_tab_control().find_children("*", "Button", true, false):
		if (b as Button).disabled and b.tooltip_text != "":
			b.grab_focus()
			break
	await _attendre(6)


func _plan_carte() -> void:
	_manette()
	Carte.instance.ouvrir_grande_carte()
	Carte.instance.grande.centre = Monde.zone("tune1").porte
	await _attendre(6)
