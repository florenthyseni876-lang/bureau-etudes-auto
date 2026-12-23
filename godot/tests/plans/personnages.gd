extends PlansCaptures
## Personnages (scripts/personnages) : six apparences devant le garage, de près, à 5 m, en marche, au travail ; et ce qu'ils coûtent.

const RANG := Vector3(-58.0, 0.0, 1.5)

var _gens: Array[Personnage] = []


func plans() -> Dictionary:
	return {"personnages_5m": [11.0 * 60, _plan_groupe], "personnages_pres": [11.0 * 60, _plan_pres], "personnages_marche": [11.0 * 60, _plan_marche],
		"personnages_travail": [11.0 * 60, _plan_travail], "personnages_police": [15.0 * 60, _plan_police], "personnages_voisine": [16.5 * 60, _plan_voisine]}


func _creer(i: int, tenue: String) -> Personnage:
	var rng := RandomNumberGenerator.new()
	rng.seed = 46 + i
	var ap := ReglesEmployes.apparence(func() -> float: return rng.randf(), i % 2 == 1)
	var p := Personnage.new()
	var c := func(k: String) -> Color: return Color.hex((int(ap[k]) << 8) | 0xff)
	var t := tenue == "travail"
	if p.has_method("habiller"):
		p.call("habiller", ap, tenue)
	else:
		p.construire(c.call("work" if t else "shirt"), c.call("work" if t else "pants"), c.call("skin"), c.call("hair"), t)
		p.scale = Vector3.ONE * float(ap.h) / 1.75
	if p.has_method("corps_pret"):
		p.call("corps_pret")
	jeu.add_child(p)
	_gens.append(p)
	return p


func _rangee(n: int, pas: float, regard: Vector3) -> void:
	for p in _gens:
		if is_instance_valid(p):
			p.queue_free()
	_gens.clear()
	jeu.mode = "libre"
	jeu.hud.visible = false
	for i in n:
		var p := _creer(i, "travail" if i % 3 == 2 else "ville")
		p.global_position = RANG + Vector3((i - (n - 1) * 0.5) * pas, 0.0, 0)
		p.regard = regard
		p.rotation.y = PI


func _cadrer(pos: Vector3, vers: Vector3, champ: float) -> void:
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = pos
	jeu.camera.look_at(vers)
	jeu.camera.fov = champ


func _mesurer(nom: String) -> void:
	await _attendre(3)
	var avec := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var tri := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var t := Time.get_ticks_usec()
	for k in 20:
		for p in _gens:
			p._process(0.016)
	var cpu := (Time.get_ticks_usec() - t) / 20.0 / _gens.size()
	for p in _gens:
		p.visible = false
	await _attendre(3)
	print("PERSONNAGES %s : %.1f appels de dessin et %d triangles chacun, animation %.0f µs" % [nom, (avec - Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)) / _gens.size(),
		int((tri - Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / _gens.size()), cpu])
	for p in _gens:
		p.visible = true
	await _attendre(2)


func _plan_groupe() -> void:
	_rangee(6, 0.95, RANG + Vector3(0, 1, -6))
	_cadrer(RANG + Vector3(0.6, 1.55, -5.0), RANG + Vector3(0, 0.95, 0), 48.0)
	await _attendre(12)
	await _mesurer("à 5 m")
	_cadrer(RANG + Vector3(0.6, 1.55, -25.0), RANG + Vector3(0, 0.95, 0), 48.0)
	await _mesurer("à 25 m")
	_cadrer(RANG + Vector3(0.6, 1.55, -5.0), RANG + Vector3(0, 0.95, 0), 48.0)
	await _attendre(3)


func _plan_pres() -> void:
	_rangee(3, 0.62, RANG + Vector3(0, 1.5, -1.6))
	_cadrer(RANG + Vector3(0.1, 1.62, -1.35), RANG + Vector3(0, 1.47, 0), 46.0)
	await _attendre(12)


func _plan_marche() -> void:
	_rangee(4, 1.5, RANG)
	for i in _gens.size():
		var p := _gens[i]
		p.global_position += Vector3(-1.2, 0, (i % 2) * 0.9)
		p.rotation.y = PI * 0.5
		p.set_process(false)          # le rendu logiciel est trop lent pour les suivre : on avance leur marche à la main
		var but: Array[Vector3] = [p.global_position + Vector3(12, 0, 0)]
		p.aller(but, but[0])
	_cadrer(RANG + Vector3(0.4, 1.4, -4.6), RANG + Vector3(0.4, 0.9, 0), 50.0)
	for k in 48:
		for i in _gens.size():
			_gens[i]._process(1.0 / 60.0 + i * 0.0006)
	await _attendre(12)


func _plan_travail() -> void:
	_rangee(6, 1.15, RANG + Vector3(0, 1, -6))
	var poses := ["capot", "roue", "dessous", "clavier", "assis", "parle"]
	for i in _gens.size():
		_gens[i].pose = poses[i]
		_gens[i].regard = _gens[i].global_position + Vector3(-3, 0, -3)
	_cadrer(RANG + Vector3(0.0, 1.5, -5.4), RANG + Vector3(0, 0.85, 0), 52.0)
	await _attendre(40)


func _plan_police() -> void:
	_rangee(0, 1.0, RANG)
	for i in 3:
		var a := AgentPolice.new()
		jeu.add_child(a)
		a.placer(Vector2(RANG.x + (i - 1) * 0.85, RANG.z), PI if i < 2 else -0.4, jeu.ville)
		if i == 1:
			a.parler(Vector2(a.position.x, a.position.z - 3.0))
	_cadrer(RANG + Vector3(0.0, 1.6, -3.0), RANG + Vector3(0, 1.15, 0), 46.0)
	await _attendre(30)


func _plan_voisine() -> void:
	_rangee(0, 1.0, RANG)
	var cour := jeu.find_children("*", "CourNoir", true, false)[0] as CourNoir
	cour._voisine.visible = true
	cour._voisine.pose = "menace"
	cour._voisine.humeur = -1.0
	cour._vitre_allumee.visible = true
	cour.set_process(false)
	var v := cour._voisine.global_position
	_cadrer(v + Vector3(-3.6, 0.6, -1.4), v + Vector3(0, 1.0, 0), 46.0)
	await _attendre(30)
