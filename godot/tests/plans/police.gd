extends PlansCaptures
## Vues de la police (lot 12).


func plans() -> Dictionary:
	return {"police_patrouille": [11.0 * 60, _plan_patrouille], "police_panneau": [11.0 * 60, _plan_panneau]}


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
