extends PlansCaptures
## Captures de « Ma voiture » (lot 10) : capot ouvert dans la rue, état, niveaux, coffre.

func plans() -> Dictionary:
	return {
		"ma_voiture_etat": [11.0 * 60, _plan_etat],
		"ma_voiture_niveaux": [11.0 * 60, _plan_niveaux],
		"ma_voiture_travaux": [11.0 * 60, _plan_travaux],
		"ma_voiture_garage": [11.0 * 60, _plan_garage],
		"ma_voiture_rue": [11.0 * 60, _plan_rue],
		"ma_voiture_boutique": [11.0 * 60, _plan_boutique],
	}


func _preparer() -> MaVoiture:
	Interface.fermer_tout()
	var ma := MaVoiture.de(jeu)
	Partie.argent = 640.0
	ma.coffre = {"outils": {"cric": 1, "cables": 1}, "conso": {"huile": 2, "refroid": 1}, "pieces": {}}
	ma.regler({"panne": "", "huile": 22.0, "pneus": 46.0})
	return ma


func _plan_etat() -> void:
	var ma := _preparer()
	ma.regler({"batt": 1.0})
	PanneauxMaVoiture.menu(ma)
	await _attendre(6)


func _plan_niveaux() -> void:
	var ma := _preparer()
	ma.capot = true
	PanneauxMaVoiture.niveaux(ma, 3)
	await _attendre(40)


func _plan_boutique() -> void:
	PanneauxMaVoiture.boutique(_preparer())
	await _attendre(6)


func _plan_travaux() -> void:
	PanneauxMaVoiture.travaux(_preparer())
	await _attendre(6)


## Devant l'Atelier Ventoux : le prix détaillé pour tout refaire.
func _plan_garage() -> void:
	var ma := _preparer()
	Partie.argent = 2400.0
	var z := Monde.zone("garage2")
	jeu.voiture.placer(Vector3((z.porte as Vector2).x + 4.0, 0, (z.porte as Vector2).y + 5.0), 0.0)
	await _attendre(3)
	ma.regler({"plaq": 20.0, "pneus": 25.0})
	var p := PanneauxMaVoiture.menu(ma)
	await _attendre(6)
	p.defiler(900.0)
	await _attendre(6)


## Vidange dans la rue : voiture sur ses chandelles, bac à côté.
func _plan_rue() -> void:
	var ma := _preparer()
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(3.2, 0, -100), 0.0)
	await _attendre(3)
	ma.travailler("vidange")
	jeu.atelier.basculer_pont(ma.travail())
	await _attendre(130)
	jeu.pieton.placer(Vector3(7.6, 0, -96.6), 0.0)
	await _attendre(3)
	jeu.pieton.regarder(jeu.voiture.global_position + Vector3(0, 0.4, 0.4))
	await _attendre(8)
