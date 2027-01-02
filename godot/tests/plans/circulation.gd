extends PlansCaptures
## Vues de la circulation (lot 6) : carrefour animé vu de la voiture, piétons au passage, rue vue à pied.


func plans() -> Dictionary:
	return {
		"circulation_ronds_phares": [22.5 * 60, _plan_ronds],
		"circulation_carrefour": [11.0 * 60, _plan_carrefour],
		"circulation_pietons": [11.0 * 60, _plan_pietons],
		"circulation_silhouettes": [11.0 * 60, _plan_silhouettes],
		"circulation_visages": [11.0 * 60, _plan_visages],
	}


## Remplit la ville autour d'un point (simulation accélérée, sans attendre le rendu) puis rend la main au jeu.
func _remplir(centre: Vector3, secondes: float) -> Circulation:
	var c := jeu.get_node("Circulation") as Circulation
	c.vider()
	c.corps.finir()      # vrais modèles prêts, comme après la première minute d'une partie
	c.regler_graine(7)
	c.imposer_densite(Circulation.DENSITES[3][0], Circulation.DENSITES[3][1])
	c.auto = false
	c.joueur_fixe = centre
	var t := 0.0
	while t < secondes:
		c.etape(0.05)
		t += 0.05
	c.joueur_fixe = Vector3.INF
	c.auto = true
	return c


## Au volant, arrêté au feu avant le carrefour central : voitures qui traversent, piétons sur les trottoirs.
func _plan_carrefour() -> void:
	jeu.voiture.placer(Vector3(-24.0, 0, Circulation.VOIE), PI * 0.5)
	jeu.camera.changer_mode("poursuite")
	var c := _remplir(Vector3(-24, 0, 3), 90.0)
	c.feux.horloge = 30.0       # rues est-ouest au rouge : la rue nord-sud passe devant nous
	await _attendre(20)


## À pied au coin d'un carrefour : piétons qui attendent et traversent, voitures arrêtées au feu.
func _plan_pietons() -> void:
	await _a_pied()
	jeu.pieton.placer(Vector3(-12.0, Ville.HAUTEUR_TROTTOIR, 12.0), PI * 0.75)
	var c := _remplir(Vector3(-12, 0, 12), 120.0)
	c.feux.horloge = 30.0
	await _attendre(20)


## Passants vus de près : marche de face, de profil et de dos, discussion.
func _plan_silhouettes() -> void:
	await _a_pied()
	var c := jeu.get_node("Circulation") as Circulation
	c.imposer_densite(0, 0)
	c.vider()
	c.auto = false
	c.regler_graine(21)
	jeu.pieton.placer(Vector3(-30.0, Ville.HAUTEUR_TROTTOIR, 8.6), -PI * 0.5)
	# [distance devant, décalage, cap, phase, état]
	var poses := [[2.6, -1.0, PI * 0.5, 0.9, "marche"], [2.9, -0.1, PI, 2.3, "marche"], [3.4, 0.9, PI * 0.85, 1.0, "discute"],
		[3.5, 1.7, -PI * 0.2, 2.0, "discute"], [5.0, -1.3, -PI * 0.5, 4.1, "marche"], [5.6, 0.4, PI * 0.5, 5.4, "marche"], [6.5, -0.4, 0.0, 0.0, "attend"]]
	for q: Array in poses:
		var p := c.poser_pieton(-40.0, 8.5)
		p.x = -30.0 - float(q[0])
		p.z = 8.6 + float(q[1])
		p.ry = q[2]
		p.ph = q[3]
		p.etat = q[4]
		p.v = 1.3 if q[4] == "marche" else 0.0
	jeu.pieton.regarder(Vector3(-34.0, 1.05, 8.7))
	await _attendre(8)


## Une rangée de passants immobiles, tous différents, vus de près.
func _plan_visages() -> void:
	await _a_pied()
	var c := jeu.get_node("Circulation") as Circulation
	c.imposer_densite(0, 0)
	c.vider()
	c.auto = false
	c.regler_graine(8)
	jeu.pieton.placer(Vector3(-30.0, Ville.HAUTEUR_TROTTOIR, 6.0), PI)
	for i in 9:
		var p := c.poser_pieton(-40.0, 8.5)
		p.x = -32.2 + i * 0.55
		p.z = 8.4 + (i % 2) * 0.7
		p.ry = PI
		p.etat = "attend"
		p.v = 0.0
	jeu.pieton.regarder(Vector3(-30.0, 1.25, 8.4))
	await _attendre(8)


## Ronds de lumière des phares au sol, avant (à gauche) et après : rue de la ville, file au feu, nationale droite, Corniche, et notre voiture face à une autre.
func _plan_ronds() -> void:
	Interface.fermer_tout()
	var vignette := Vector2i(800, 450)
	var planche := Image.create(vignette.x * 2, vignette.y * 5, false, Image.FORMAT_RGB8)
	var c := jeu.get_node("Circulation") as Circulation
	var t := jeu.get_node("TraficRegions") as TraficRegions
	(jeu.get_node("Police") as Police).active = false
	c.corps.finir()
	jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
	c.bus.impose = 0
	t.set_process(false)
	t.vrais.regler_nuit(1.0)
	t._materiau.set_shader_parameter("nuit", 1.0)
	jeu.hud.visible = false
	var ch: Chemin = Regions.instance.reseau.troncon_id("MI_Co1").chemin
	for k in 5:
		c.vider()
		c.imposer_densite(0, 0)
		c.set_process(false)
		t.vider()
		var oeil := Vector3(18, 1.7, -1.6)
		var vise := Vector3(-30, 0.4, 2.5)
		var lot := c.vrais
		if k < 2:      # la vraie circulation du soir : en marche, puis arrêtée au feu rouge
			if k == 1:
				oeil = Vector3(-3, 2.4, -2.5)
				vise = Vector3(-26, 0.0, 2.8)
			_remplir(Vector3(-20, 0, 3), 40.0)
			c.auto = false
			for i in 20 * 25:
				if k == 1 or i > 20 * 10:
					c.feux.horloge = 30.0 if k == 1 else 8.0
				c.etape(0.05)
				if k == 0 and i > 20 * 12 and c.voitures.any(func(v: Dictionary) -> bool: return v.on and v.ry > 0.5 and absf(v.z - 3.2) < 1.0 and absf(v.x + 9.0) < 2.0):
					break
		else:
			lot = t.vrais
			if k == 4:
				jeu.voiture.placer(Vector3(-437, 0, 2.0), -PI * 0.5)
				if not jeu.voiture_conduite:
					jeu.monter(jeu.voiture)
				jeu.voiture.phares_allumes = true
			if k != 3:
				oeil = Vector3(-430, 1.7 if k == 2 else 3.0, 2.0)
				vise = Vector3(-500, 0.6, -1.0)
			else:
				oeil = Vector3(ch.pos(330.0, 2.0).x, 1.7, ch.pos(330.0, 2.0).y)
				vise = Vector3(ch.pos(375.0, 0.0).x, 0.6, ch.pos(375.0, 0.0).y)
			await Regions.instance.preparer_autour(oeil.x, oeil.z, true)
			for q: Array in [[16.0 if k != 4 else 30.0, -1.0, 0], [44.0, -1.0, 2], [22.0 if k != 4 else 60.0, 1.0, 3]]:
				var v := t.poser(0, 0.0, 0.0, q[2])
				var sur: Vector2 = Vector2(-430.0 - q[0], 2.0 * q[1]) if k != 3 else ch.pos(330.0 + q[0], 2.0 * q[1])
				var cap: Vector2 = Vector2(-1, 0) if k != 3 else ch.tangente(330.0 + q[0])
				v.x = sur.x
				v.z = sur.y
				v.ry = atan2(cap.x * q[1], cap.y * q[1])
		jeu.camera.changer_mode("libre")
		jeu.camera.global_position = oeil
		jeu.camera.look_at(vise)
		jeu.camera.fov = 60.0
		await _attendre(30)
		var modeles: Array[String] = []
		for v in t.voitures:
			if v.on:
				modeles.append(v.modele.id)
		c.corps.demander(modeles)
		c.corps.finir()
		for v in c.voitures + t.voitures:
			v.attend = false
		for i in 40:      # le fondu d'entrée
			if k < 2:
				c._ecrire_instances()
			else:
				t._dessiner()
			await _attendre(1)
		for apres: int in [1, 0]:
			if apres == 0:
				lot._halos.multimesh.visible_instance_count -= lot.ronds
			await _attendre(3)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			print("## vue ", k, " après ", apres, " ronds ", lot.ronds, " appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
			im.resize(vignette.x, vignette.y, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(Vector2i.ZERO, vignette), Vector2i(apres, k) * vignette)
	planche.save_png("res://captures/ronds_phares_planche.png")
	jeu.hud.visible = true
