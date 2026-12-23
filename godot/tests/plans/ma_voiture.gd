extends PlansCaptures
## Captures de « Ma voiture » (lot 10) : capot ouvert dans la rue, état, niveaux, coffre.

func plans() -> Dictionary:
	return {
		"ma_voiture_etat": [11.0 * 60, _plan_etat],
		"ma_voiture_niveaux": [11.0 * 60, _plan_niveaux],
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
