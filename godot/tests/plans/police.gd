extends PlansCaptures
## Vues de la police (lot 12).


func plans() -> Dictionary:
	return {"police_patrouille": [11.0 * 60, _plan_patrouille], "police_panneau": [11.0 * 60, _plan_panneau],
		"police_controle": [21.5 * 60, _plan_controle], "police_dialogue": [15.0 * 60, _plan_dialogue]}


## Une patrouille croise le joueur sur l'avenue.
func _plan_patrouille() -> void:
	await _a_pied()
	var p := jeu.get_node("Police") as Police
	p.auto = false
	p.reinitialiser()
	jeu.pieton.placer(Vector3(-60.5, Ville.HAUTEUR_TROTTOIR, -8.4), PI * 0.6)
	var u := p.nouvelle(Vector2(-65.5, -3.2), -PI * 0.5, "patrouille")
	jeu.pieton.regarder(Vector3(u.x, 0.8, u.z))
	await _attendre(8)


## Panneau de limitation à l'entrée de la rue Principale (50 km/h), vu du trottoir.
func _plan_panneau() -> void:
	await _a_pied()
	var p := jeu.get_node("Police") as Police
	p.auto = false
	p.reinitialiser()
	jeu.pieton.placer(Vector3(9.5, Ville.HAUTEUR_TROTTOIR, 7.6), PI * 0.5)
	jeu.pieton.regarder(Vector3(13.0, 2.2, 9.2))
	await _attendre(8)


## Contrôle de nuit : gyrophares, policier à la portière.
func _plan_controle() -> void:
	var p := jeu.get_node("Police") as Police
	p.reinitialiser()
	p.auto = false
	p.active = true
	jeu.voiture.placer(Vector3(-40, 0, 3.2), PI * 0.5)
	var u := p.nouvelle(Vector2(-47.5, 3.2), PI * 0.5, "patrouille")
	p.lancer_affaire(u, {"type": "vitesse", "exces": 24.0, "limite": 50, "vitesse": 74.0}, "temoin")
	var t := 0.0
	while t < 20.0 and p.affaire.phase != "dialogue":
		p.etape(1.0 / 30.0)
		t += 1.0 / 30.0
		if int(t * 30.0) % 30 == 0:
			await _attendre(1)
	Interface.fermer_tout()
	await _a_pied()
	jeu.pieton.placer(Vector3(-38.0, 0, -2.6), PI)
	jeu.pieton.regarder(Vector3(-43.0, 0.9, 3.0))
	p.hud.alerter("REPÉRÉ", "Gyrophares derrière vous : rangez-vous et arrêtez-vous.")
	p.effets._t = 0.02
	await _attendre(8)


func _plan_dialogue() -> void:
	var p := jeu.get_node("Police") as Police
	p.reinitialiser()
	p.auto = false
	jeu.voiture.placer(Vector3(-40, 0, 3.2), PI * 0.5)
	var u := p.nouvelle(Vector2(-47.5, 3.2), PI * 0.5, "patrouille")
	p.lancer_affaire(u, {"type": "vitesse", "exces": 24.0, "limite": 50, "vitesse": 74.0}, "temoin")
	p.affaire.ajouter({"type": "feu"})
	p.affaire.phase = "dialogue"
	p.affaire._ouvrir_dialogue()
	await _attendre(8)
