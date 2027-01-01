extends "res://tests/plans/circulation.gd"
## Vues des autobus de la ville : à l'arrêt de jour et de nuit, dans la rue, dans un virage.


func plans() -> Dictionary:
	return {
		"bus_arret_jour": [11.0 * 60, _a_l_arret.bind(Vector3(58.0, 0.15, 9.6), Vector3(40, 1.3, 6.0))],
		"bus_arret_nuit": [21.5 * 60, _a_l_arret.bind(Vector3(58.0, 0.15, 9.6), Vector3(40, 1.3, 6.0))],
		"bus_portes_nuit": [21.5 * 60, _a_l_arret.bind(Vector3(47.5, 0.15, 10.6), Vector3(40, 1.5, 5.0))],
		"bus_rue_jour": [15.0 * 60, _dans_la_rue],
		"bus_virage_jour": [15.0 * 60, _au_virage],
	}


## Fait avancer la ville jusqu'à ce que `fin` soit vraie pour le bus posé à l'abscisse de `p`, puis rend la main.
func _jusqua(ligne: int, p: Vector2, centre: Vector3, fin: Callable) -> Dictionary:
	await _a_pied()
	(jeu.get_node("Police") as Police).active = false
	(jeu.get_node("Police") as Police).reinitialiser()
	var c := _remplir(centre, 60.0)
	c.auto = false
	c.joueur_fixe = centre
	c.bus.vider()
	c.bus.impose = 1
	var b := c.bus.poser(ligne, c.bus.lignes[ligne].projeter(p, 3.0))
	for i in 20 * 90:
		c.etape(0.05)
		if fin.call(b):
			break
	c.joueur_fixe = Vector3.INF
	return b


func _a_l_arret(ou: Vector3, regard: Vector3) -> void:
	jeu.pieton.placer(ou, 0.0)
	var b := await _jusqua(1, Vector2(12.0, 3.2), ou, func(q: Dictionary) -> bool: return q.a_l_arret and q.t < 6.0)
	jeu.pieton.regarder(regard)
	await _attendre(20)
	if b.is_empty():
		push_error("pas de bus")


func _dans_la_rue() -> void:
	var ou := Vector3(-36.0, 0.15, -9.0)
	jeu.pieton.placer(ou, 0.0)
	await _jusqua(1, Vector2(-120.0, 3.2), ou, func(q: Dictionary) -> bool: return q.x > -52.0)
	jeu.pieton.regarder(Vector3(-50.0, 1.3, 1.0))
	await _attendre(20)


func _au_virage() -> void:
	var ou := Vector3(138.0, 0.15, -12.5)
	jeu.pieton.placer(ou, 0.0)
	await _jusqua(1, Vector2(100.0, 3.2), ou, func(q: Dictionary) -> bool: return q.x > 146.5)
	jeu.pieton.regarder(Vector3(150.0, 1.0, 0.0))
	await _attendre(20)
