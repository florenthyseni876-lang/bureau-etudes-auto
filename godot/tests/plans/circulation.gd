extends PlansCaptures
## Vues de la circulation (lot 6) : carrefour animé vu de la voiture, piétons au passage, rue vue à pied.


func plans() -> Dictionary:
	return {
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
