extends "res://tests/domaines/aide_niveaux.gd"
## La seconde moitié des travaux, à part : les deux se font en même temps.


func tests() -> Array:
	return [["Travaux de niveaux 2 à 5 : l'aide suivie à l'aveugle mène au bout (2e moitié)", _test_niveaux.bind(1)]]
