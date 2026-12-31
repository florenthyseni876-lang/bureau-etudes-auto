extends PlansCaptures
## Vues du mode constructeur (lot 13) : quartier général, pages de gestion, étapes de conception, journal, course.


func plans() -> Dictionary:
	var d := {"bureau_fonder": [10.0 * 60, _plan_fonder], "bureau_journal": [10.0 * 60, _plan_journal], "bureau_lancement": [10.0 * 60, _plan_lancement], "bureau_course": [10.0 * 60, _plan_course], "bureau_banc": [10.0 * 60, _plan_banc.bind(0)], "bureau_banc_resistance": [10.0 * 60, _plan_banc.bind(2)], "bureau_banc_thermique": [10.0 * 60, _plan_banc.bind(0, true)], "bureau_usine_siege": [10.0 * 60, _plan_usine_siege], "bureau_moteurs_3d": [10.0 * 60, _plan_moteurs.bind(false)], "bureau_moteurs_ecorches": [10.0 * 60, _plan_moteurs.bind(true)], "bureau_galerie_3d": [10.0 * 60, _plan_galerie], "bureau_ponton": [10.0 * 60, _plan_etape.bind(1, 1950)], "bureau_carrosserie_1925": [10.0 * 60, _plan_etape.bind(1, 1925)]}
	for i in 5:
		d["bureau_piste_" + str(PisteBE.DECORS[i][0])] = [10.0 * 60, _plan_piste.bind(i, ["poursuite", "poursuite", "cote", "cockpit", "poursuite"][i])]
	d["bureau_piste_helico"] = [10.0 * 60, _plan_piste.bind(1, "helico")]
	for x: Array in [["bureau_cycle_piston", "I4", 2.0 * PI + 0.35], ["bureau_cycle_admission", "I4", 1.6], ["bureau_cycle_rotatif", "R2", 1.0]]:
		d[x[0]] = [10.0 * 60, _plan_cycle.bind(x[1], x[2])]
	d["bureau_montage"] = [10.0 * 60, _plan_montage.bind(9, false)]
	d["bureau_montage_joueur"] = [10.0 * 60, _plan_montage.bind(3, true)]
	d["bureau_montage_fini"] = [10.0 * 60, _plan_montage.bind(99, false)]
	d["bureau_centre"] = [10.0 * 60, _plan_centre.bind(false)]
	d["bureau_mission"] = [10.0 * 60, _plan_centre.bind(true)]
	d["bureau_endurance"] = [10.0 * 60, _plan_piste.bind(0, "")]
	for x: Array in [["bureau_chiffres_moteur", 0], ["bureau_chiffres_transmission", 2], ["bureau_chiffres_trains", 3]]:
		d[x[0]] = [10.0 * 60, _plan_chiffres.bind(x[1])]
	d["bureau_coupe_moteur"] = [10.0 * 60, _plan_banc.bind(0, false, true)]
	d["bureau_moteurs_connus"] = [10.0 * 60, _plan_moteurs_connus]
	d["bureau_coupes"] = [10.0 * 60, _plan_coupes]
	for v: String in ["profil", "face", "arriere", "dessus", "3d"]:
		d["bureau_vue_" + v] = [10.0 * 60, _plan_vue.bind(v)]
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


func _plan_chiffres(i: int) -> void:
	await _plan_etape(i, 1965)
	var ec := Interface.panneau_actif() as EcranConception
	ec._chiffres.button_pressed = true
	ec._chiffres.pressed.emit()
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


## La liste déroulante des moteurs connus, ouverte.
func _plan_moteurs_connus() -> void:
	await _plan_etape(0, 2015)
	for ob: OptionButton in get_tree().root.find_children("*", "OptionButton", true, false):
		if ob.item_count > 0 and ob.get_item_text(0).begins_with("Choisir un moteur"):
			ob.show_popup()
	await _attendre(6)


func _plan_vue(v: String) -> void:
	await _plan_etape(1, 1965)
	for p: EcranConception in get_tree().root.find_children("*", "", true, false).filter(func(q: Node) -> bool: return q is EcranConception):
		var i := Vue3dBE.ANGLES.keys().find(v)
		(p._outils3d.get_child(0) as OptionButton).select(i)
		(p._outils3d.get_child(0) as OptionButton).item_selected.emit(i)
		if v == "3d":
			p._reperes.select(3)
			p._reperes.item_selected.emit(3)
	await _attendre(6)


func _plan_journal() -> void:
	var e := _marque(1960, 8)
	EcranMarque.ouvrir(_car()).journal(e.G.models[0])
	await _attendre(3)


func _plan_lancement() -> void:
	var e := _marque(1960, 8)
	var l := LancementBE.ouvrir(EcranMarque.ouvrir(_car()), e.G.models[0])
	while l._tache >= 0:
		await _attendre(1)
	l._t = 4.0
	await _attendre(2)
	l.set_process(false)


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
	while not get_tree().get_nodes_in_group("voitures_differees").is_empty():
		await _attendre(1)
	await _attendre(3)


func _plan_coupes() -> void:
	var c := CanvasLayer.new()
	c.layer = 120
	add_child(c)
	var g := GridContainer.new()
	g.columns = 2
	var fond := ColorRect.new()
	fond.color = Color(0.09, 0.1, 0.12)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(fond)
	c.add_child(g)
	for x: Array in [["I6", "atmo", "sohc"], ["V8", "atmo", "ohv"], ["F6", "turbo", "dohc4"], ["W16", "turbo", "dohc4"]]:
		var v := CoupeMoteurBE.new()
		v.custom_minimum_size = Vector2(634, 354)
		g.add_child(v)
		v.montrer(MoteurBE.new(OutilsBE.conception({"config": x[0], "aspiration": x[1], "valvetrain": x[2]})))
		v.angle = 0.9
	await _attendre(4)


func _plan_banc(page: int, thermique := false, coupe := false) -> void:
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
	if coupe:
		p._vue.montrer_coupe(true)
	if thermique:
		p.banc.casse = {"k": "rods", "rpm": 8400.0}
		p.banc.marche = false
		p._vue.regler_thermique(true)
		p._vue.ecorcher(true)
	await _attendre(20)


## Six moteurs d'architectures différentes, habillés ou écorchés.
func _plan_moteurs(ecorche: bool) -> void:
	Interface.fermer_tout()
	var p := Panneau.creer("Moteurs en 3D", "", 1250.0, 700.0)
	var g := GridContainer.new()
	g.columns = 3
	p.corps().add_child(g)
	for x: Array in [{"config": "I4", "fuelSys": "carb", "valvetrain": "ohv", "blockMat": "iron", "headMat": "iron", "manifold": "cast", "cat": "none", "gearbox": "man"}, {"config": "I6", "aspiration": "turbo", "boost": 0.9, "intercooler": "air", "valvetrain": "dohc4", "manifold": "tub"},
			{"config": "V8", "valvetrain": "dohc4", "aspiration": "biturbo", "boost": 0.9, "intercooler": "water", "manifold": "race"}, {"config": "F6", "valvetrain": "dohc4", "manifold": "race"}, {"config": "I4", "fuel": "diesel", "fuelSys": "cr", "cr": 16.0, "aspiration": "turbo", "turboType": "vgt", "boost": 1.4, "intercooler": "air", "limiter": 4800.0},
			{"config": "R2", "bore": 105.0, "stroke": 80.0, "aspiration": "turbo", "boost": 0.7}].map(func(d: Dictionary) -> Array: return [d]):
		var s := OutilsBE.conception(x[0])
		OutilsBE.corriger(s)
		var v := Vue3dBE.new()
		v.custom_minimum_size = Vector2(395, 270)
		v._zoom = 1.75
		v._angle = -0.85
		v._haut = 0.32
		g.add_child(v)
		var t := Time.get_ticks_usec()
		var m := v.montrer_moteur(MoteurBE.new(s))
		m.ecorcher(ecorche)
		m.poser(0.6)
		print(s.config, " : ", (Time.get_ticks_usec() - t) / 1000, " ms, ", m.pieces.size(), " pièces")
	Interface.ouvrir(p)
	await _attendre(3)


## Essais : 1 000 m départ arrêté vu dans un décor, ou bilan d'une endurance.
func _plan_piste(i: int, vue: String) -> void:
	var e := _marque(1998, 0)
	e.concevoir()
	e.S.name = "Vallon Sport"
	e.S.body = "coupe"
	e.calculer()
	var p := EcranEssais.ouvrir(_car())
	if vue == "":
		p.choisir_onglet(1)
		p.lancer_endurance()
		p._endu.t = EcranEssais.DUREE_ENDURANCE
		await _attendre(4)
		return
	p.regler_decor(PisteBE.DECORS[i][0])
	p.regler_vue(vue)
	p.depart(1000)
	p.course.t = 9.0
	await _attendre(6)


## Centre technique : la mission en cours, ou son projet dans le bureau d'études libre.
func _plan_centre(projet: bool) -> void:
	Interface.fermer_tout()
	var car := _car()
	car.c.emp = "ing"
	car.c.grade = 1
	car.c.missions = 4
	car.c.qual = 1
	car.c.mission = {"titre": MissionsBE.LISTE[3][1], "grade": 1, "cahier": MissionsBE.LISTE[3][2], "essais": 1}
	if projet:
		var p := EcranConception.ouvrir_libre(car)
		(p.e as LibreBE).charger_base("roadster")
		p._refaire()
		p._demander_conseil()
		while p._conseiller.disabled:
			await _attendre(1)
	else:
		MissionsBE.centre(car)
	await _attendre(6)


## Quatre temps d'un cylindre, ou cycle du rotatif, à l'angle donné.
func _plan_cycle(config: String, angle: float) -> void:
	Interface.fermer_tout()
	var e := LibreBE.new({})
	e.S.config = config
	e.calculer()
	var b := EcranBanc.ouvrir(_car(), e)
	b.banc.point("tq")
	b.choisir_onglet(1)
	b._cycle.lecture = false
	b._cycle.angle = angle
	await _attendre(6)


## Atelier de montage après `n` étapes : l'ingénieur au travail, ou le joueur à sa place.
func _plan_montage(n: int, joueur: bool) -> void:
	Interface.fermer_tout()
	var e := LibreBE.new({})
	var p := EcranMontage.ouvrir(_car(), e, "Prototype")
	p.atelier.vitesse = 4.0
	for i in 4000:
		if p.atelier.regles.etape < n and not p.atelier.regles.fini():
			p.atelier.avancer(0.05)
	p.atelier.vitesse = 1.0
	if joueur:
		p._changer_de_place()
		var r := p.atelier.regles
		for q: int in [r.etape, r.etape + 3, r.etape + 6]:
			r.saisir(q)
		r.choisir(0)
		p.atelier._montrer_en_main()
		p.atelier.change.emit("« Pistons » en main : visez la zone jaune du moteur.")
		p.atelier.pos = Vector3(-0.35, 1.65, 1.35)
		p.atelier.lacet = -0.2
		p.atelier.tangage = -0.38
	elif n < 99:
		for i in 25:
			p.atelier.avancer(0.05)
	await _attendre(6)
