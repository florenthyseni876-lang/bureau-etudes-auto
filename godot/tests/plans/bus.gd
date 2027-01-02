extends "res://tests/plans/circulation.gd"
## Vues des autobus de la ville : à l'arrêt de jour et de nuit, les deux lignes, dans un virage.


var _finesse := "pres"


func plans() -> Dictionary:
	return {
		"bus_arret_jour": [11.0 * 60, _a_l_arret.bind(Vector3(49.5, 0.15, 9.0), Vector3(41, 1.5, 5.0))],
		"bus_arret_nuit": [21.5 * 60, _a_l_arret.bind(Vector3(47.5, 0.15, 10.6), Vector3(40, 1.5, 5.0))],
		"bus_passagers_nuit": [21.5 * 60, _a_l_arret.bind(Vector3(38.0, 0.15, 9.3), Vector3(36.5, 1.5, 5.0))],
		"bus_portes_jour": [11.0 * 60, _portes],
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


## Planche : portes fermées à l'approche, qui s'ouvrent, ouvertes pendant la montée, puis la finesse moyenne et la légère, portes ouvertes.
func _portes() -> void:
	var ou := Vector3(44.6, 0.15, 9.9)
	var vignette := Vector2i(640, 360)
	var planche := Image.create(vignette.x * 2, vignette.y * 3, false, Image.FORMAT_RGB8)
	var b := await _jusqua(1, Vector2(12.0, 3.2), ou, func(q: Dictionary) -> bool: return q.a_l_arret)
	var c := jeu.get_node("Circulation") as Circulation
	jeu.hud.visible = false
	var n := 0
	for cas: Array in [[0.0, "pres"], [0.45, "pres"], [1.0, "pres"], [1.0, "pres"], [1.0, "moyen"], [1.0, "leger"]]:
		if n == 3:                       # quelqu'un passe la porte
			for i in 200:
				c.etape(0.05)
				c.habitues.ecrire(0.05)
				if c.habitues.gens.any(func(p: Dictionary) -> bool: return p.on and not p.route.is_empty() and absf(c.habitues._dans_le_bus(b, p).x + 1.35) < 0.15):
					break
		b.ouverture = cas[0]
		jeu.pieton.regarder(Vector3(b.x + 1.6 * sin(b.ry), 1.3, b.z + 1.6 * cos(b.ry)))
		_finesse = cas[1]
		await _attendre(12)
		if _finesse != "pres":          # le même bus, dans une finesse qu'on ne voit d'habitude que de loin
			for cle: String in c.bus.lots.lots:
				(c.bus.lots.lots[cle] as MultiMeshInstance3D).multimesh.mesh = CorpsVille.corps("bus")[_finesse]
			await _attendre(3)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(vignette.x, vignette.y, Image.INTERPOLATE_LANCZOS)
		planche.blit_rect(im, Rect2i(Vector2i.ZERO, vignette), Vector2i(n % 2, n / 2) * vignette)
		n += 1
	planche.save_png("res://captures/bus_portes_planche.png")
	for cle: String in c.bus.lots.lots:
		(c.bus.lots.lots[cle] as MultiMeshInstance3D).multimesh.mesh = CorpsVille.corps("bus")[cle.get_slice("|", 0)]
	jeu.hud.visible = true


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
