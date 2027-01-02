extends SuiteTests
## Essais écrits d'avance pour les règles proposées au joueur : AUCUNE n'est dans le jeu, chacun échoue tant que la sienne n'y est pas.
##   godot … res://tests/lancer.tscn -- --en-attente
## Les fonctions qui n'existent pas encore sont appelées par leur nom (`call`) : ce fichier se charge sans elles.

const Banc := preload("res://tests/reglages_marque.gd")


func tests() -> Array:
	return [
		["Terrain réservé : 5 000 €, comptés dans les 48 000 €, rendus si l'on renonce, gardés dans la partie", _test_terrain],
		["« Finir la journée » du préparateur et du carrossier : seulement sans voiture en cours, jamais à deux", _test_finir],
		["Police : à l'arrêt et hors d'atteinte, elle abandonne au bout de 45 s, sans amende ; jamais pendant une poursuite", _test_police],
		["« Jusqu'au prochain événement » : s'arrête dès qu'il y a quelque chose à voir, et dit pourquoi", _test_prochain],
		["Marque moins riche : seule, elle finit par perdre ; bien menée, elle prospère ; personne ne tombe avant deux ans", _test_richesse],
		["Marque du mode Constructeur : rien n'y change", _test_constructeur],
		["Paie du fondateur : 4 000 € par semaine en ville, 1 % du bénéfice au plus 150 000 €, moins 30 %, rien l'année d'une perte", _test_paie],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere")


func _absente(quoi: String) -> Array:
	return [false, "EN ATTENTE : %s n'existe pas" % quoi]


func _bilan(r: Dictionary) -> Array:
	var faux := r.keys().filter(func(k: String) -> bool: return not r[k])
	return [faux.is_empty(), "%d vérifications ; faux : %s" % [r.size(), faux]]


func _test_terrain() -> Array:
	var car := _car()
	for f: String in ["reserver_terrain", "renoncer_terrain"]:
		if not car.has_method(f):
			return _absente("Carriere." + f)
	var r := {}
	Partie.argent = 4000.0
	r.trop_pauvre = not bool(car.call("reserver_terrain")) and Partie.argent == 4000.0
	Partie.argent = 20000.0
	r.reserve = bool(car.call("reserver_terrain")) and Partie.argent == 15000.0
	r.une_fois = not bool(car.call("reserver_terrain")) and Partie.argent == 15000.0
	r.renonce = bool(car.call("renoncer_terrain")) and Partie.argent == 20000.0
	r.pas_deux_fois = not bool(car.call("renoncer_terrain")) and Partie.argent == 20000.0
	# 43 000 € en poche et 5 000 € réservés : les 48 000 € y sont, et la marque les reçoit en entier
	jeu.atelier.reputation = 80.0
	car.embaucher("ing")
	car.c.grade = 1
	Partie.argent = 47999.0
	car.call("reserver_terrain")
	r.il_manque_un_euro = not car.peut_fonder(48000.0)
	Partie.argent = 43000.0
	r.compte = car.peut_fonder(48000.0)
	var attendu := 48000.0 + car.investisseurs()
	r.fondee = car.fonder_marque("Essai") and absf(float(car.marque.G.cash) - attendu) < 1.0
	r.plus_de_remboursement = not bool(car.call("renoncer_terrain"))
	return _bilan(r)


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


func _test_police() -> Array:
	var p := jeu.get_node("Police") as Police
	var r := {}
	for niveau: int in [1, 2]:
		p.reinitialiser()
		p.dossier.lire({})
		p.active = false                  # le temps de l'affaire est mené d'ici : la voiture de police reste à 30 m, comme derrière un mur
		jeu.voiture.placer(Vector3(-100.0, 0, 3.2), PI * 0.5)
		var u := p.nouvelle(Vector2(-130.0, 3.2), PI * 0.5, "patrouille")
		var argent := Partie.argent
		var points := p.dossier.points
		p.affaire = AffairePolice.new(p, u, {"type": "vitesse", "exces": 12.0, "limite": 50, "vitesse": 62.0}, "vu", {"niveau": niveau})
		var fin := -1.0
		for i in 600:
			u.x = -130.0
			u.z = 3.2
			p.affaire.etape(0.1)
			if p.affaire == null:
				fin = (i + 1) * 0.1
				break
		r["niveau_%d" % niveau] = (fin > 44.0 and fin < 47.0) if niveau == 1 else fin < 0.0
		r["rien_a_payer_%d" % niveau] = Partie.argent == argent and p.dossier.points == points
		if niveau == 1 and fin < 0.0:
			p.reinitialiser()
			return [false, "EN ATTENTE : après 60 s, la police est toujours là"]
	p.reinitialiser()
	return _bilan(r)


func _marque() -> EntrepriseBE:
	var e := EntrepriseBE.new()
	e.graine = 7920
	e.fonder({"co": "Essai", "y": 2026, "cash": 1.2e8, "debt": 0.0, "fac": 2, "rep": 42.0})
	e.lancer_modele("Modèle 1", ConceptionBE.prix_conseille(e))
	e.G.wiz = null
	return e


## `EntrepriseBE.jusqu_au_prochain() -> String` : passe les trimestres (20 au plus) et rend la raison de l'arrêt, en clair.
func _test_prochain() -> Array:
	var e := _marque()
	if not e.has_method("jusqu_au_prochain"):
		return _absente("EntrepriseBE.jusqu_au_prochain")
	var r := {}
	var passes := 0
	var trop := 0
	var muets := 0
	var sautees := 0
	for i in 40:
		var avant := e.trimestre_absolu()
		var raison := str(e.call("jusqu_au_prochain"))
		var n := e.trimestre_absolu() - avant
		passes += n
		trop += 1 if n < 1 or n > 20 else 0
		muets += 1 if raison.strip_edges() == "" and n < 20 else 0
		if not MarketingBE.decision(e).is_empty():
			MarketingBE.decider(e, int(MarketingBE.decision(e).get("def", 0)))
		elif (e.G.mk.log as Array).size() > 0 and int(e.G.mk.log[0].y) * 4 + int(e.G.mk.log[0].q) > avant:
			sautees += 1                  # une décision prise sans le joueur
		e.G.pendingNews = []
		CompetitionBE.etat(e).show = []
		if e.G.over:
			break
	r.avance = trop == 0
	r.toujours_dit_pourquoi = muets == 0
	r.aucune_decision_sautee = sautees == 0
	# bientôt à court d'argent : il s'arrête tout de suite
	e = _marque()
	e.G.cash = 1.0
	var t0 := e.trimestre_absolu()
	e.call("jusqu_au_prochain")
	r.manque_d_argent = e.trimestre_absolu() - t0 == 1
	return _bilan(r)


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


func _test_paie() -> Array:
	var car := _car()
	if not car.has_method("part_fondateur"):
		return _absente("Carriere.part_fondateur")
	var r := {}
	for x: Array in [[47e6, 105000.0], [5e6, 35000.0], [0.0, 0.0], [-3e6, 0.0]]:      # bénéfice de l'année → ce qui arrive en poche
		r["part_%d" % int(x[0])] = absf(float(car.call("part_fondateur", x[0])) - float(x[1])) < 1.0
	jeu.atelier.reputation = 80.0
	car.embaucher("ing")
	car.c.grade = 1
	Partie.argent = 60000.0
	r.fondee = car.fonder_marque("Essai")
	Partie.argent = 0.0
	car.c.payFrom = 1
	var total := 0.0
	for d in range(2, 16):
		var avant := Partie.argent
		car.nouveau_jour(d)
		total += Partie.argent - avant
	r.deux_semaines = absf(total - 8000.0) < 1.0
	return _bilan(r)
