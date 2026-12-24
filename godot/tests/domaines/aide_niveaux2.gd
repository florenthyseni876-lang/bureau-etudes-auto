extends "res://tests/domaines/aide_niveaux.gd"
## Seconde moitié des travaux confirmés : un domaine à part, pour rester loin de la durée maximale sur une machine lente.


func tests() -> Array:
	return [
		["Travaux de niveaux 2 à 5 : l'aide suivie à l'aveugle mène au bout (2e moitié)", _test_niveaux.bind(1)],
	]
