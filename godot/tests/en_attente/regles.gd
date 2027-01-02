extends SuiteTests
## Essais écrits d'avance pour les règles proposées au joueur : AUCUNE n'est dans le jeu, chacun échoue tant que la sienne n'y est pas.
##   godot … res://tests/lancer.tscn -- --en-attente
## Les fonctions qui n'existent pas encore sont appelées par leur nom (`call`) : ce fichier se charge sans elles.

const Banc := preload("res://tests/reglages_marque.gd")


func tests() -> Array:
	return [
		["« Finir la journée » du préparateur et du carrossier : seulement sans voiture en cours, jamais à deux", _test_finir],
		["Marque moins riche : seule, elle finit par perdre ; bien menée, elle prospère ; personne ne tombe avant deux ans", _test_richesse],
		["Marque du mode Constructeur : rien n'y change", _test_constructeur],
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


## Le banc d'essai sans aucun réglage joue les vraies règles : il doit trouver d'elles ce qu'il trouvait du mélange.
func _test_richesse() -> Array:
	var banc: Node = Banc.new()
	var r := {}
	var vu := []
	for usine: int in [2, 4]:
		for g in [1, 2, 3]:
			var seule: Dictionary = banc._partie({}, "seule", g, usine, 15)
			var moyen: Dictionary = banc._partie({}, "moyen", g, usine, 15)
			var bon: Dictionary = banc._partie({}, "bon", g, usine, 15)
			var debutant: Dictionary = banc._partie({}, "debutant", g, usine, 15)
			var cle := "%d_%d" % [usine, g]
			r["seule_perd_" + cle] = str(seule.faillite) != "-" and int(seule.faillite) > 8 or str(seule.faillite) == "-" and float(seule.dernier) < 0.0
			r["bon_prospere_" + cle] = str(bon.faillite) == "-" and float(bon.fin) > 10000.0 and float(bon.fin) < 35000.0
			r["debout_" + cle] = str(moyen.faillite) == "-" and str(debutant.faillite) == "-"
			vu.append("%s/%s" % [seule.dernier, bon.fin])
	banc.free()
	var b := _bilan(r)
	return [b[0], "%s ; seule (dernière année) / bon (caisse), M€ : %s" % [b[1], " ".join(vu)]]


## Le mélange mettrait en faillite débutants et joueurs moyens partis de 1900, 1920 ou 1950 : il reste à la marque de la carrière. Passe déjà.
func _test_constructeur() -> Array:
	var banc: Node = Banc.new()
	var vu := []
	for y: int in [1900, 1920, 1950]:
		for j: String in ["moyen", "debutant"]:
			var x: Dictionary = banc._partie({"annee": y}, j, 1, 0, 20)
			vu.append([y, j, x.faillite, x.c10])
	banc.free()
	# valeurs d'aujourd'hui (2 janvier 2027)
	var attendu := [[1900, "moyen", "-", 23], [1900, "debutant", "-", 0], [1920, "moyen", "-", 43], [1920, "debutant", "-", 2], [1950, "moyen", "-", 1117], [1950, "debutant", "-", 594]]
	return [vu == attendu, str(vu)]
