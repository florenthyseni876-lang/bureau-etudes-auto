extends PlansCaptures
## Vues du lot « régions » : sortie de ville par la RN1, autoroute A1, échangeur Centre, Les Pins (avenue, pavillons,
## centre commercial), vue aérienne de l'échangeur Les Pins.


func plans() -> Dictionary:
	return {
		"regions_sortie_ville": [11.0 * 60, func() -> void: await _vue(Vector3(6, 2.4, 250), Vector3(0, 1.5, 420))],
		"regions_autoroute": [11.5 * 60, func() -> void: await _vue(Vector3(-6, 3.0, 560), Vector3(30, 1.0, 760))],
		"regions_echangeur": [12.0 * 60, func() -> void: await _vue(Vector3(-70, 35, 370), Vector3(0, 0, 430))],
		"regions_pins_avenue": [16.0 * 60, func() -> void: await _vue(Vector3(5, 2.2, 1180), Vector3(-5, 2.0, 1300))],
		"regions_pins_haut": [15.0 * 60, func() -> void: await _vue(Vector3(-150, 60, 1150), Vector3(0, 0, 1380))],
		"regions_pins_rue": [15.0 * 60, func() -> void: await _vue(Vector3(-60, 2.2, 1622), Vector3(-160, 2.0, 1622))],
		"regions_pins_concession": [15.0 * 60, func() -> void: await _vue(Vector3(8, 2.4, 1208), Vector3(45, 4.0, 1215))],
		"regions_port_quai": [10.5 * 60, func() -> void: await _vue(Vector3(2012, 2.6, 250), Vector3(2060, 8.0, 420))],
		"regions_port_entree": [10.5 * 60, func() -> void: await _vue(Vector3(1700, 2.4, 434), Vector3(1850, 4.0, 428))],
		"regions_port_haut": [15.0 * 60, func() -> void: await _vue(Vector3(1700, 95, 720), Vector3(1960, 0, 400))],
		"regions_port_docks": [16.0 * 60, func() -> void: await _vue(Vector3(1763, 2.4, 340), Vector3(1730, 3.0, 200))],
		"regions_port_nuit": [21.5 * 60, func() -> void: await _vue(Vector3(1700, 2.4, 434), Vector3(1850, 4.0, 428))],
		"regions_valcombe_route": [10.0 * 60, func() -> void: await _vue(Vector3(-1215, 2.4, 432), Vector3(-1330, 3.0, 425))],
		"regions_valcombe_village": [17.0 * 60, func() -> void: await _vue(Vector3(-1370, 2.4, 432), Vector3(-1455, 7.0, 400))],
		"regions_valcombe_haut": [15.0 * 60, func() -> void: await _vue(Vector3(-1130, 80, 640), Vector3(-1400, 0, 400))],
		"regions_valcombe_occasions": [15.0 * 60, func() -> void: await _vue(Vector3(-1418, 2.4, 486), Vector3(-1450, 2.0, 502))],
		"regions_peage": [11.0 * 60, func() -> void: await _vue(Vector3(-6, 2.6, 522), Vector3(-3, 3.0, 560))],
		"regions_aire": [11.0 * 60, func() -> void: await _vue(Vector3(400, 9, 436), Vector3(480, 0, 500))],
		"regions_sport": [16.0 * 60, func() -> void: await _vue(Vector3(-152, 2.4, 780), Vector3(-120, 3.0, 802))],
		"regions_montagne_corniche": [10.5 * 60, func() -> void: await _vue(Vector3(783, 2.4, -1040), Vector3(740, 14.0, -1250))],
		"regions_montagne_col": [15.0 * 60, func() -> void: await _vue(Vector3(660, 2.4, -1307), Vector3(560, 10.0, -1390))],
		"regions_montagne_port": [17.0 * 60, func() -> void: await _vue(Vector3(960, 2.4, -1558), Vector3(1085, 8.0, -1620))],
		"regions_montagne_haut": [11.0 * 60, func() -> void: await _vue(Vector3(960, 110, -1060), Vector3(640, 20, -1400))],
		"regions_montagne_belvedere": [18.5 * 60, func() -> void: await _vue(Vector3(478, 2.6, -1562), Vector3(560, 12, -1440))],
		"regions_trafic_a1": [17.5 * 60, func() -> void: await _trafic(Vector3(-6, 3.0, 640), Vector3(25, 1.0, 800))],
		"regions_trafic_giratoire": [17.5 * 60, func() -> void: await _trafic(Vector3(-46, 9, 385), Vector3(5, 0, 435))],
		"regions_trafic_nuit": [21.5 * 60, func() -> void: await _trafic(Vector3(-6, 3.0, 640), Vector3(25, 1.0, 800))],
		"regions_camions": [15.0 * 60, func() -> void: await _camions()],
		"regions_campagne_a2": [11.0 * 60, func() -> void: await _vue(Vector3(180, 3.0, 437), Vector3(330, 3.0, 432))],
		"regions_campagne_rn3": [10.0 * 60, func() -> void: await _vue(Vector3(-700, 2.4, -2), Vector3(-800, 3.0, 0))],
		"regions_campagne_hameau": [17.0 * 60, func() -> void: await _vue(Vector3(-151, 2.4, 655), Vector3(-148, 4.0, 760))],
		"regions_campagne_haut": [15.0 * 60, func() -> void: await _vue(Vector3(420, 90, 760), Vector3(180, 0, 480))],
		"regions_campagne_a4": [18.5 * 60, func() -> void: await _vue(Vector3(846, 3.0, -240), Vector3(853, 4.0, -400))],
		"regions_phares_nuit": [22.5 * 60, _plan_phares],
		"arbres_essences": [11.0 * 60, _plan_essences],
		"abords_virage": [11.0 * 60, func() -> void: await _virage(false)],
		"abords_danger": [11.0 * 60, func() -> void: await _virage(true)],
		"abords_rn5": [11.0 * 60, func() -> void: await _route("RN5", 300.0, 1.0)],
		"abords_rn2": [11.0 * 60, func() -> void: await _route("RN2", 330.0, 1.0)],
		"abords_a4": [11.0 * 60, func() -> void: await _route("A4", 760.0, 1.0)],
		"abords_corniche": [11.0 * 60, func() -> void: await _route("MI_Co1", 330.0, -1.0)],
		"abords_rn5_nuit": [21.0 * 60, func() -> void: await _route("RN5", 300.0, 1.0)],
		"abords_rn2_nuit": [21.0 * 60, func() -> void: await _route("RN2", 330.0, 1.0)],
		"abords_a4_nuit": [21.0 * 60, func() -> void: await _route("A4", 760.0, 1.0)],
		"abords_corniche_nuit": [21.0 * 60, func() -> void: await _route("MI_Co1", 330.0, -1.0)],
		"commerces_port": [11.0 * 60, func() -> void: await _vue(Vector3(1690, 2.1, 432.5), Vector3(1640, 2.6, 418))],
		"commerces_port_nuit": [21.0 * 60, func() -> void: await _vue(Vector3(1690, 2.1, 432.5), Vector3(1640, 2.6, 418))],
		"commerces_pins": [11.0 * 60, func() -> void: await _vue(Vector3(4, 2.1, 1400), Vector3(-14, 2.6, 1350))],
		"commerces_pins_nuit": [21.0 * 60, func() -> void: await _vue(Vector3(4, 2.1, 1400), Vector3(-14, 2.6, 1350))],
		"commerces_valcombe": [11.0 * 60, func() -> void: await _vue(Vector3(-1395, 2.1, 431), Vector3(-1445, 2.8, 423))],
		"commerces_valcombe_nuit": [21.0 * 60, func() -> void: await _vue(Vector3(-1395, 2.1, 431), Vector3(-1445, 2.8, 423))],
		"commerces_corniche": [11.0 * 60, func() -> void: await _vue(Vector3(1003, 2.1, -1575), Vector3(982, 2.8, -1612))],
		"commerces_corniche_nuit": [21.0 * 60, func() -> void: await _vue(Vector3(1003, 2.1, -1575), Vector3(982, 2.8, -1612))],
		"commerces_col": [11.0 * 60, func() -> void: await _vue(Vector3(781, 2.1, -1035), Vector3(773, 2.8, -1005))],
		"commerces_hameau": [11.0 * 60, func() -> void: await _vue(Vector3(-690, 2.1, 3), Vector3(-712, 2.6, -14))],
		"commerces_hameau_nuit": [21.0 * 60, func() -> void: await _vue(Vector3(-690, 2.1, 3), Vector3(-712, 2.6, -14))],
		"regions_pins_nuit": [21.5 * 60, func() -> void: await _vue(Vector3(5, 2.2, 1180), Vector3(-5, 2.0, 1300))],
	}


func _vue(pos: Vector3, cible: Vector3) -> void:
	Interface.fermer_tout()
	if jeu.mode == "volant":
		# derrière la caméra, sur la même route : le compteur affiche la bonne limitation
		var vers := (cible - pos) * Vector3(1, 0, 1)
		jeu.voiture.placer(Vector3(pos.x, 0, pos.z) - vers.normalized() * 12.0, atan2(vers.x, vers.z))
	jeu.camera.changer_mode("libre")
	jeu.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	jeu.camera.global_position = pos
	jeu.camera.look_at(cible)
	jeu.camera.fov = 70.0
	await Regions.instance.preparer_autour(pos.x, pos.z, true)
	await _attendre(4)


## Même vue après 40 s de circulation.
func _trafic(pos: Vector3, cible: Vector3) -> void:
	await _vue(pos, cible)
	var t: TraficRegions = jeu.get_node("TraficRegions")
	t.vider()
	t.imposer(TraficRegions.PAR_QUALITE[3])
	for i in 60 * 40:
		t.etape(1.0 / 60.0)
	await _attendre(3)


## Autoroute : une semi-remorque et un porteur sur la file de droite, une voiture qui double.
func _camions() -> void:
	await _vue(Vector3(853, 2.6, -330), Vector3(850, 1.5, -400))
	var t: TraficRegions = jeu.get_node("TraficRegions")
	t.set_process(false)
	t.imposer(0)
	t.vider()
	var ici := Vector2(853, -330)
	for i: int in t._file_gauche:
		var q := t._projeter(i, ici)
		var sens: Vector2 = t._au(i, q[0])[1]
		if absf(q[1]) < 12.0 and sens.dot(Vector2(0, -1)) > 0.5:
			t.poser(i, float(q[0]) + 24.0, 20.0, t._legers + 1)
			t.poser(i, float(q[0]) + 62.0, 20.0, t._legers)
			t.poser(t._file_gauche[i], float(q[0]) + 34.0, 28.0)
	t._dessiner()
	await _attendre(3)


## Nationale sans lampadaire, vue de conduite : la route doit se lire à la lumière des phares.
func _plan_phares() -> void:
	Interface.fermer_tout()
	await Regions.instance.preparer_autour(-430.0, 2.0, true)
	jeu.voiture.placer(Vector3(-430.0, 0, 2.0), -PI * 0.5)
	jeu.camera.changer_mode("poursuite")
	await _attendre(40)


## Un arbre de chaque essence, côte à côte, au nord de la promenade de Port-Mistral.
func _plan_essences() -> void:
	await _vue(Vector3(1008, 2.4, -1702), Vector3(988, 3.7, -1702))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for e: int in Arbres.TEINTES:
		Outils3D.multimesh(jeu, Arbres.maillage(e), [Transform3D(Basis(), Vector3(990, 0, -1702.0 - (e - 4) * 3.6))], Arbres.materiau(), [Arbres.teinte(e, rng)])


## Vue de conduite sur la file de droite d'un tronçon, à l'abscisse s.
func _route(id: String, s: float, sens: float) -> void:
	var e := Regions.instance.reseau.troncon_id(id)
	var ch: Chemin = e.chemin
	var o: float = (5.5 if e.classe == "autoroute" else 1.6) * sens
	var p := ch.pos(s, o)
	var q := ch.pos(s + 45.0 * sens, o)
	await _vue(Vector3(p.x, 2.0, p.y), Vector3(q.x, 1.4, q.y))


## Premier virage serré des nationales et des départementales : ses chevrons, ou le panneau qui l'annonce.
func _virage(annonce: bool) -> void:
	for e in Regions.instance.reseau.troncons:
		if not e.classe in ["nationale", "dep"]:
			continue
		var ch: Chemin = e.chemin
		var l := float(e.longueur)
		var s := 140.0
		while s < l - 120.0:
			if annonce and absf(AbordsRoute._courbure(ch, s, l)) <= 0.16 and absf(AbordsRoute._courbure(ch, s + 62.0, l)) > 0.3 \
					and absf(AbordsRoute._courbure(ch, s + 48.0, l)) <= 0.3 and AbordsRoute._libre(e, s, 5.7, Regions.instance, 0.4):
				await _route(e.id, s - 9.0, 1.0)
				return
			if not annonce and absf(AbordsRoute._courbure(ch, s, l)) > 0.42 and AbordsRoute._libre(e, s, 6.0, Regions.instance) and AbordsRoute._libre(e, s, -6.0, Regions.instance):
				await _route(e.id, s - 24.0, 1.0)
				return
			s += 7.0
