extends PlansCaptures
## Vues de la police (lot 12).


func plans() -> Dictionary:
	return {"police_patrouille": [11.0 * 60, _plan_patrouille], "police_panneau": [11.0 * 60, _plan_panneau],
		"police_controle": [21.5 * 60, _plan_controle], "police_dialogue": [15.0 * 60, _plan_dialogue],
		"police_poursuite": [21.0 * 60, _plan_poursuite], "police_commissariat": [15.0 * 60, _plan_commissariat],
		"police_amendes": [15.0 * 60, _plan_amendes], "police_radar": [15.0 * 60, _plan_radar],
		"police_barrage": [16.0 * 60, _plan_barrage]}


## Les vraies carrosseries sont prêtes, comme après la première demi-minute d'une partie.
func _carrosseries(p: Police) -> void:
	for id: String in UnitePolice.MODELES:
		FabriqueVoitures.modele(id)
	p.preparation.finir()


## Une patrouille croise le joueur sur l'avenue.
func _plan_patrouille() -> void:
	await _a_pied()
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.auto = false
	p.reinitialiser()
	jeu.pieton.placer(Vector3(-60.5, Ville.HAUTEUR_TROTTOIR, -8.4), PI * 0.6)
	var u := p.nouvelle(Vector2(-65.5, -3.2), -PI * 0.5, "patrouille")
	jeu.pieton.regarder(Vector3(u.x, 0.8, u.z))
	await _attendre(8)


## Panneau de limitation à l'entrée de la rue Principale (50 km/h), vu du trottoir.
func _plan_panneau() -> void:
	await _a_pied()
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.auto = false
	p.reinitialiser()
	jeu.pieton.placer(Vector3(9.5, Ville.HAUTEUR_TROTTOIR, 7.6), PI * 0.5)
	jeu.pieton.regarder(Vector3(13.0, 2.2, 9.2))
	await _attendre(8)


## Contrôle de nuit : gyrophares, policier à la portière.
func _plan_controle() -> void:
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.reinitialiser()
	p.auto = false
	p.active = true
	jeu.voiture.placer(Vector3(-40, 0, 3.2), PI * 0.5)
	var u := p.nouvelle(Vector2(-47.5, 3.2), PI * 0.5, "patrouille")
	p.lancer_affaire(u, {"type": "vitesse", "exces": 24.0, "limite": 50, "vitesse": 74.0}, "temoin")
	var t := 0.0
	while t < 20.0 and p.affaire.phase != "dialogue":
		p.etape(1.0 / 30.0)
		t += 1.0 / 30.0
		if int(t * 30.0) % 30 == 0:
			await _attendre(1)
	Interface.fermer_tout()
	await _a_pied()
	jeu.pieton.placer(Vector3(-38.0, 0, -2.6), PI)
	jeu.pieton.regarder(Vector3(-43.0, 0.9, 3.0))
	p.hud.alerter("REPÉRÉ", "Gyrophares derrière vous : rangez-vous et arrêtez-vous.")
	p.effets._t = 0.02
	await _attendre(8)


func _plan_dialogue() -> void:
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.reinitialiser()
	p.auto = false
	jeu.voiture.placer(Vector3(-40, 0, 3.2), PI * 0.5)
	var u := p.nouvelle(Vector2(-47.5, 3.2), PI * 0.5, "patrouille")
	p.lancer_affaire(u, {"type": "vitesse", "exces": 24.0, "limite": 50, "vitesse": 74.0}, "temoin")
	p.affaire.ajouter({"type": "feu"})
	p.affaire.phase = "dialogue"
	p.affaire._ouvrir_dialogue()
	await _attendre(8)


## Poursuite de nuit : étoiles, liseret, rétroviseur, police sur la mini-carte.
func _plan_poursuite() -> void:
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.reinitialiser()
	p.auto = false
	jeu.voiture.placer(Vector3(40, 0, 3.2), PI * 0.5)
	var u := p.nouvelle(Vector2(29, 3.2), PI * 0.5, "patrouille")
	p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": 2})
	p.affaire.poursuite.monter("la poursuite se prolonge")
	var v := p.nouvelle(Vector2(18, 0.2), PI * 0.5, "patrouille")
	p.affaire.engager(v)
	for q: UnitePolice in [u, v]:
		q.poser()
	p.effets._t = 0.02
	await _attendre(14)


## Barrage : deux voitures en travers.
func _plan_barrage() -> void:
	await _a_pied()
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.reinitialiser()
	p.auto = false
	for k: Array in [[0.0, -0.2], [4.8, 0.25]]:
		var u := p.nouvelle(Vector2(60.0, 3.2 - k[0]), PI + k[1], "barrage")
		u.lumieres = true
	jeu.pieton.placer(Vector3(48.0, 0, 3.0), PI * 0.5)
	jeu.pieton.regarder(Vector3(60.0, 0.8, 1.0))
	p.effets._t = 0.02
	await _attendre(8)


## Carnet, onglet « Amendes ».
func _plan_amendes() -> void:
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.dossier.sanctionner(["Excès de vitesse de 24 km/h (limite 50 km/h)"], 135.0, 2, "Rue Principale", "payée")
	p.dossier.sanctionner(["Feu rouge non respecté", "Refus d'obtempérer (vous ne vous êtes pas arrêté)"], 1635.0, 6, "Avenue Centrale", "payée")
	p.dossier.dettes.append({"montant": 68.0, "points": 1, "jour": 1, "motifs": ["Excès"]})
	var c := Carnet.ouvrir(jeu)
	for i in c.nombre_onglets():
		c.choisir_onglet(i)
		if c._onglets.get_tab_title(i) == "Amendes":
			break
	await _attendre(8)


## Contrôle radar au bord de l'avenue, vu en arrivant trop vite (limitation au compteur).
func _plan_radar() -> void:
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.reinitialiser()
	p.auto = false
	p.nouvelle(Vector2(-103, 5.7), PI * 0.5, "radar")
	jeu.voiture.placer(Vector3(-118, 0, 3.2), PI * 0.5)
	jeu.voiture.set_physics_process(false)
	jeu.voiture.physique.u = 21.0
	await _attendre(12)


## Commissariat de la Porte Est, vu de la nationale.
func _plan_commissariat() -> void:
	await _a_pied()
	var p := jeu.get_node("Police") as Police
	_carrosseries(p)
	p.reinitialiser()
	p.auto = false
	for q: Vector2 in Commissariat.PLACES:
		p.nouvelle(q, Commissariat.CAP, "garee")
	jeu.pieton.placer(Vector3(326, 0, -4), 0.6)
	await Regions.instance.preparer_autour(345.0, 0.0, true)
	jeu.pieton.regarder(Vector3(344, 3.0, 18))
	await _attendre(8)
