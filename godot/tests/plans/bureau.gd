extends PlansCaptures
## Vues du mode constructeur (lot 13) : quartier général, pages de gestion, étapes de conception, journal, course.


func plans() -> Dictionary:
	var d := {"bureau_fonder": [10.0 * 60, _plan_fonder], "bureau_journal": [10.0 * 60, _plan_journal], "bureau_course": [10.0 * 60, _plan_course], "bureau_carrosserie_1925": [10.0 * 60, _plan_etape.bind(1, 1925)]}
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
