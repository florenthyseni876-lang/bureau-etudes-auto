extends "res://tests/domaines/aide.gd"
## Suite du domaine « aide » (à part : longue) : les travaux des mécaniciens confirmés.


func tests() -> Array:
	return [
		["Travaux de niveaux 2 à 5 : l'aide suivie à l'aveugle mène au bout (1re moitié)", _test_niveaux.bind(0)],
		["Travaux de niveaux 2 à 5 : l'aide suivie à l'aveugle mène au bout (2e moitié)", _test_niveaux.bind(1)],
	]


func _test_niveaux(moitie: int) -> Array:
	var l := Catalogues.modeles_travaux().filter(func(x: Array) -> bool: return (x[2] as Array).any(func(id: String) -> bool: return int(Catalogues.piece(id).niv) > 1))
	return await _essais(l.filter(func(x: Array) -> bool: return l.find(x) % 2 == moitie).map(func(x: Array) -> Array: return [x[0], {"expert": true, "mdl": {"vid_boite_auto": "bmw320d", "bobines": "clio5"}.get(x[0], "golf7")}]))
