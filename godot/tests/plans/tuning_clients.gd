extends PlansCaptures
## Captures des clients de la personnalisation : commande, poste au banc, cabine, cartographie, garage à soi équipé.

func plans() -> Dictionary:
	return {
		"tuning_client_cour": [11.0 * 60, _plan_cour],
		"tuning_client_banc": [11.0 * 60, _plan_banc],
		"tuning_client_manoeuvre": [11.0 * 60, _plan_manoeuvre],
		"tuning_client_poste": [11.0 * 60, _plan_poste],
		"tuning_client_cartographie": [11.0 * 60, _plan_carto],
		"tuning_client_rendue": [11.0 * 60, _plan_rendue],
		"tuning_client_cabine": [11.0 * 60, _plan_cabine],
		"tuning_garage_equipe": [11.0 * 60, _plan_garage],
		"tuning_garage_equipe_petit": [11.0 * 60, _plan_petit],
		"tuning_embauche": [11.0 * 60, _plan_embauche],
	}


func _preparer(emploi: String) -> Tuning:
	Interface.fermer_tout()
	var t := Tuning.de(jeu)
	t.clients.hasard = false
	jeu.atelier.arrivees_automatiques = false
	t.clients._rng.seed = 11
	t.lire({})
	jeu.atelier.xp = {"preparation": 450.0, "moteur": 900.0, "liaison": 900.0, "entretien": 900.0}
	jeu.atelier.reputation = 40.0
	Partie.argent = 60000.0
	t.carriere.embaucher(emploi)
	if jeu.mode == "volant":
		jeu.descendre()
	await _attendre(3)
	return t


func _regard(p: Vector3, vers: Vector3) -> void:
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	await _attendre(4)
	jeu.pieton.regarder(vers)
	await _attendre(10)


func _commande(t: Tuning, zone: String, tpl: String, mdl: String, couleur: int) -> Dictionary:
	var o := t.clients.creer({"zone": zone, "tpl": tpl, "model": mdl, "color": couleur, "instantane": true})
	await _attendre(4)
	return o


func _faire(t: Tuning, o: Dictionary, n: int) -> void:
	t.clients.accepter(o)
	for s: Dictionary in o.steps:
		if s.has("piece"):
			jeu.atelier.stock.ajouter(o.zone, Catalogues.TUNE + str(s.piece))
	for i in n:
		t.clients.etape(o, i)
	await _attendre(4)


func _plan_cour() -> void:
	var t := await _preparer("prepa")
	var o := await _commande(t, "tune1", "stage1x", "golfgti", 0xb03030)
	var p: Vector3 = t.clients._scene[o.id].point.global_position
	var v := t.clients.voiture_de(o).global_position
	await _regard(p + (p - v).normalized() * 2.4 + Vector3(1.5, 0, 0), v.lerp(p, 0.5) + Vector3(0, -0.2, 0))


func _plan_banc() -> void:
	var t := await _preparer("prepa")
	var o := await _commande(t, "tune1", "stage1x", "golfgti", 0xb03030)
	await _faire(t, o, 4)
	var g := Garage.de_zone("tune1")
	await _regard(g.W(3.6, 12.6), t.clients.voiture_de(o).global_position + Vector3(0, 0.6, 0))


## Un collègue rentre la voiture du client par la porte de l'atelier.
func _plan_manoeuvre() -> void:
	var t := await _preparer("prepa")
	var o := await _commande(t, "tune1", "stage1x", "golfgti", 0xb03030)
	var g := Garage.de_zone("tune1")
	jeu.pieton.placer(g.W(1.0, 12.0), 0.0)
	t.clients._scene[o.id].direct = false
	t.clients.accepter(o)
	var v := t.clients.voiture_de(o)
	for i in 3000:
		if g.to_local(v.global_position).z > 1.5 or not t.clients.en_manoeuvre(o):
			break
		await _attendre(1)
	jeu.pieton.regarder(v.global_position + Vector3(0, 0.6, 0))
	await _attendre(3)


func _plan_poste() -> void:
	var t := await _preparer("prepa")
	var o := await _commande(t, "tune1", "stage1x", "golfgti", 0xb03030)
	await _faire(t, o, 2)
	PanneauxClientsTuning.poste(t.clients, o)
	await _attendre(6)


func _plan_carto() -> void:
	var t := await _preparer("prepa")
	var o := await _commande(t, "tune1", "stage1x", "golfgti", 0xb03030)
	await _faire(t, o, 6)
	var p := PanneauxClientsTuning.cartographie(t.clients, o)
	(p.find_child("Reglage0", true, false) as HSlider).value = 62
	p.appuyer("Lancer un essai au banc")
	await _attendre(6)


func _plan_rendue() -> void:
	var t := await _preparer("prepa")
	var o := await _commande(t, "tune1", "stage1x", "golfgti", 0xb03030)
	await _faire(t, o, 6)
	PanneauxClientsTuning.rendue(t.clients.rendre(o))
	await _attendre(6)


func _plan_cabine() -> void:
	var t := await _preparer("style")
	var o := await _commande(t, "tune2", "nacre", "mustang", 0x7a7f88)
	await _faire(t, o, 4)
	var g := Garage.de_zone("tune2")
	await _regard(g.W(2.4, 11.6), t.clients.voiture_de(o).global_position + Vector3(0, 0.7, 0))


func _plan_garage() -> void:
	var t := await _preparer("patron")
	t.equiper("garage1", "banc")
	t.equiper("garage1", "cabine")
	var o := await _commande(t, "garage1", "admexh", "clio5", 0xd8b22a)
	await _faire(t, o, 2)
	var g := Garage.de_zone("garage1")
	await _regard(g.W(0.4, 7.4), g.W(0.0, 15.0) + Vector3(0, 0.8, 0))


func _plan_petit() -> void:
	await _preparer("aucun")
	EquipementsTuning.postes(jeu, "garage5", {"banc": 1, "cabine": 1})
	var g := Garage.de_zone("garage5")
	await _regard(g.W(0.4, 6.4), g.W(1.0, 14.0) + Vector3(0, 0.9, 0))


func _plan_embauche() -> void:
	var t := await _preparer("patron")
	PanneauxTuning.accueil(t, "tune1")
	await _attendre(6)
