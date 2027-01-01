extends "res://tests/plans/circulation.gd"
## Vues des autobus de la ville : à l'arrêt de jour et de nuit, les deux lignes, dans un virage.


func plans() -> Dictionary:
	return {
		"bus_arret_jour": [11.0 * 60, _a_l_arret.bind(Vector3(49.5, 0.15, 9.0), Vector3(41, 1.5, 5.0))],
		"bus_arret_nuit": [21.5 * 60, _a_l_arret.bind(Vector3(47.5, 0.15, 10.6), Vector3(40, 1.5, 5.0))],
		"bus_passagers_nuit": [21.5 * 60, _a_l_arret.bind(Vector3(38.0, 0.15, 9.3), Vector3(36.5, 1.5, 5.0))],
		"bus_ligne_1_jour": [15.0 * 60, _ligne_1],
		"bus_virage_jour": [15.0 * 60, _au_virage],
	}


## Fait avancer la ville jusqu'à ce que `fin` soit vraie pour le bus posé à l'abscisse de `p`, puis rend la main.
func _jusqua(ligne: int, p: Vector2, centre: Vector3, fin: Callable) -> Dictionary:
	await _a_pied()
	jeu.pieton.placer(centre, 0.0)
	(jeu.get_node("Police") as Police).active = false
	(jeu.get_node("Police") as Police).reinitialiser()
	var c := _remplir(centre, 60.0)
	c.auto = false
	c.joueur_fixe = centre
	c.bus.vider()
	c.bus.impose = 1
	for v in c.voitures:                # la place de le poser
		if v.on and Vector2(v.x, v.z).distance_to(p) < 20.0:
			c._retirer_voiture(v)
	var b := c.bus.poser(ligne, c.bus.lignes[ligne].projeter(p, 3.0))
	for i in 20 * 200:
		c.etape(0.05)
		if b.is_empty() or fin.call(b):
			break
	for q in c.pietons:                # personne juste devant l'appareil
		if q.on and Vector2(q.x - centre.x, q.z - centre.z).length() < 6.0:
			c._retirer_pieton(q)
	c.joueur_fixe = Vector3.INF
	return b


func _a_l_arret(ou: Vector3, regard: Vector3) -> void:
	var b := await _jusqua(1, Vector2(12.0, 3.2), ou, func(q: Dictionary) -> bool: return q.a_l_arret and q.t < 6.0)
	jeu.pieton.regarder(regard)
	await _attendre(20)
	if b.is_empty():
		push_error("pas de bus")


## L'autre ligne, vue du trottoir d'en face, côté conducteur.
func _ligne_1() -> void:
	var ou := Vector3(-47.0, 0.15, 141.6)
	await _jusqua(0, Vector2(-90.0, 153.2), ou, func(q: Dictionary) -> bool: return q.a_l_arret and q.t < 6.0)
	jeu.pieton.regarder(Vector3(-52.5, 1.5, 154.0))
	await _attendre(20)


func _au_virage() -> void:
	var ou := Vector3(140.5, 0.15, -8.6)
	await _jusqua(1, Vector2(100.0, 3.2), ou, func(q: Dictionary) -> bool: return q.x > 148.5)
	jeu.pieton.regarder(Vector3(152.5, 1.2, -2.0))
	await _attendre(20)
