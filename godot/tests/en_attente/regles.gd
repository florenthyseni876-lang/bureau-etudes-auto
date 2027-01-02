extends SuiteTests
## Essais écrits d'avance pour les règles proposées au joueur : AUCUNE n'est dans le jeu, chacun échoue tant que la sienne n'y est pas.
##   godot … res://tests/lancer.tscn -- --en-attente
## Les fonctions qui n'existent pas encore sont appelées par leur nom (`call`) : ce fichier se charge sans elles.



func tests() -> Array:
	return [
		["« Finir la journée » du préparateur et du carrossier : seulement sans voiture en cours, jamais à deux", _test_finir],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere")


func _absente(quoi: String) -> Array:
	return [false, "EN ATTENTE : %s n'existe pas" % quoi]


func _bilan(r: Dictionary) -> Array:
	var faux := r.keys().filter(func(k: String) -> bool: return not r[k])
	return [faux.is_empty(), "%d vérifications ; faux : %s" % [r.size(), faux]]


func _test_finir() -> Array:
	var car := _car()
	var r := {}
	jeu.descendre()
	for emploi: String in ["prepa", "style"]:
		car.embaucher(emploi)
		Partie.jour = 12
		Partie.minute = 900.0
		jeu.mode = "pieton"
		r[emploi + "_propose"] = FinDeJournee.proposee(car)
		Partie.a_deux = true
		r[emploi + "_pas_a_deux"] = not FinDeJournee.proposee(car)
		Partie.a_deux = false
		Partie.minute = FinDeJournee.SOIR + 1.0
		r[emploi + "_pas_le_soir"] = not FinDeJournee.proposee(car)
	if not r.prepa_propose and not r.style_propose:
		return [false, "EN ATTENTE : le bouton n'est proposé qu'à l'ingénieur"]
	return _bilan(r)      # à compléter avec le code : voiture en cours sur son pont, pas de bouton
