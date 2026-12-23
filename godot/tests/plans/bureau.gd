extends PlansCaptures
## Vues du mode constructeur (lot 13) : quartier général, pages de gestion, étapes de conception, journal, course.


func plans() -> Dictionary:
	var d := {"bureau_fonder": [10.0 * 60, _plan_fonder], "bureau_journal": [10.0 * 60, _plan_journal], "bureau_course": [10.0 * 60, _plan_course], "bureau_banc": [10.0 * 60, _plan_banc.bind(0)], "bureau_banc_resistance": [10.0 * 60, _plan_banc.bind(1)], "bureau_usine_siege": [10.0 * 60, _plan_usine_siege], "bureau_galerie_3d": [10.0 * 60, _plan_galerie], "bureau_ponton": [10.0 * 60, _plan_etape.bind(1, 1950)], "bureau_carrosserie_1925": [10.0 * 60, _plan_etape.bind(1, 1925)]}
	for i in 7:
		d["bureau_" + ["siege", "gamme", "recherche", "usine", "marche", "marketing", "competition"][i]] = [10.0 * 60, _plan_page.bind(i)]
		d["bureau_etape_" + ["moteur", "carrosserie", "transmission", "trains", "habitacle", "essais", "vente"][i]] = [10.0 * 60, _plan_etape.bind(i, 1965)]
	return d


func _car() -> Carriere:
	return jeu.get_meta("carriere")


func _marque(y: int, trimestres: int) -> EntrepriseBE:
	Interface.fermer_tout()
	var car := _car()
	var e := EntrepriseBE.new()
	car.marque = e
	car.c.emp = "fondateur"
	car.c.founded = "Automobiles Vallon"
	car.c.foundedIn = {"id": "usine1", "usine": "Usine du Marchand", "fac": 2, "apport": 60000.0, "investisseurs": 180000000.0}
	e.fonder({"co": "Automobiles Vallon", "y": y, "cash": 9e7, "debt": 0.0, "fac": 2, "rep": 46.0})
	e.graine = 11
	if trimestres > 0:
		e.S.name = "Vallon 1100"
		e.S.paint = "#b3261e"
		e.calculer()
		e.lancer_modele("Vallon 1100", ConceptionBE.prix_conseille(e))
		e.rechercher("m_dohc")
		for i in trimestres:
			e.trimestre()
			if not MarketingBE.decision(e).is_empty():
				MarketingBE.decider(e, 0)
		e.G.pendingNews = []
		CompetitionBE.etat(e).show = []
	return e


func _plan_page(i: int) -> void:
	_marque(1960, 22)
	EcranMarque.ouvrir(_car(), i)
	await _attendre(3)


func _plan_etape(i: int, y: int) -> void:
	var e := _marque(y, 0)
	e.concevoir()
	e.S.name = "Vallon Sport"
	e.S.body = "coupe" if y > 1950 else "berline"
	e.calculer()
	e.G.wiz.max = i
	EcranConception.ouvrir(_car())
	await _attendre(3)


func _plan_journal() -> void:
	var e := _marque(1960, 8)
	EcranMarque.ouvrir(_car()).journal(e.G.models[0])
	await _attendre(3)


func _plan_course() -> void:
	var e := _marque(1960, 8)
	var ev: Dictionary = CompetitionBE.calendrier(1962)[2]
	CompetitionBE.engager(e, ev.key, "m1", CompetitionBE.pilotes(1962)[4].n, 2)
	var en: Dictionary = CompetitionBE.etat(e).ent[ev.key]
	var c := CourseBE.ouvrir(EcranMarque.ouvrir(_car()), CompetitionBE.simuler(e, ev, en))
	c._t = 8.0
	await _attendre(3)


func _plan_fonder() -> void:
	Interface.fermer_tout()
	var car := _car()
	car.marque = EntrepriseBE.new()
	Partie.argent = 2000000.0
	jeu.atelier.reputation = 85.0
	jeu.atelier.xp.moteur = 5000.0
	car.c.emp = "ing"
	car.c.grade = 3
	PanneauxImmo.terrain(car)
	await _attendre(3)


## Neuf voitures conçues, une par style, en 3D.
func _plan_galerie() -> void:
	Interface.fermer_tout()
	var p := Panneau.creer("Voitures conçues", "", 1250.0, 700.0)
	var g := GridContainer.new()
	g.columns = 3
	p.corps().add_child(g)
	var l := [["roadster", "hippo", "none", "acet", "none", "#1d4d3a", "steel", "drum"], ["berline", "classique", "chrome", "elec", "aile", "#6a1b2a", "steel", "drum"], ["berline", "profile", "chrome", "rond", "none", "#14213d", "steel", "drum"],
		["break", "ponton", "chrome", "rond", "porte", "#b9bec5", "steel", "drum"], ["coupe", "ailerons", "massif", "rond", "porte", "#b3261e", "steel", "drum"], ["compacte", "tendu", "caout", "halo", "porte", "#f2b705", "alloy", "disc"],
		["berline", "aero", "bouclier", "xenon", "elec", "#1f5fa8", "alloy", "vent"], ["suv", "moderne", "bouclier", "led", "elec", "#e0621a", "alloy", "vent"], ["supercar", "moderne", "carbone", "laser", "camera", "#f1f1ee", "forged", "ccm"]]
	for x: Array in l:
		var s := OutilsBE.conception({"style": x[1], "bumper": x[2], "lights": x[3], "mirrors": x[4], "paint": x[5], "rimType": x[6], "brakeF": x[7], "brakeR": x[7], "wing": "wing" if x[0] == "supercar" else "none"})
		ConceptionBE.choisir("body", x[0], s)
		var v := Vue3dBE.new()
		v.custom_minimum_size = Vector2(395, 178)
		v._zoom = 2.0
		v._angle = [-1.15, 1.0, -2.3][g.get_child_count() % 3]
		g.add_child(v)
		var t := Time.get_ticks_usec()
		v.montrer(s)
		print(x[0], " ", x[1], " : ", (Time.get_ticks_usec() - t) / 1000, " ms")
	Interface.ouvrir(p)
	await _attendre(3)


## Les modèles de la marque au quai d'expédition de son usine.
func _plan_usine_siege() -> void:
	_marque(1960, 8)
	await _a_pied()
	_car().c.foundedIn.id = "usine2"
	var us := _car().usines
	us.entrer("usine2")
	jeu.pieton.placer(us._racine.to_global(Vector3(9.0, 0, 5.5)), 0.0)
	jeu.pieton.regarder(us._racine.to_global(Vector3(16.5, 0.6, 10.5)))
	await _attendre(3)


func _plan_banc(page: int) -> void:
	var e := _marque(1995, 0)
	e.concevoir()
	ConceptionBE.charger_moteur(e.S, 3, 4)
	e.calculer()
	var p := EcranBanc.ouvrir(_car())
	p.banc.point("pw")
	for i in 300:
		p.banc.avancer(0.05)
	p.banc.provoquer("misfire", true)
	p.choisir_onglet(page)
	await _attendre(3)
