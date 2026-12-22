extends PlansCaptures
## Vues de la circulation (lot 6) : carrefour animé vu de la voiture, piétons au passage, rue vue à pied.


func plans() -> Dictionary:
	return {
		"circulation_carrefour": [11.0 * 60, _plan_carrefour],
		"circulation_pietons": [11.0 * 60, _plan_pietons],
	}


## Remplit la ville autour d'un point (simulation accélérée, sans attendre le rendu) puis rend la main au jeu.
func _remplir(centre: Vector3, secondes: float) -> Circulation:
	var c := jeu.get_node("Circulation") as Circulation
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
