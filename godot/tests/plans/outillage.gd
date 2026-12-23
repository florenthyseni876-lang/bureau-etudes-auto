extends PlansCaptures
## Captures de l'outillage : la servante à côté de la voiture, chaque outil dans les mains, le réglage dans le guide.


func plans() -> Dictionary:
	var d := {"outillage_servante": [11.0 * 60, _plan_servante], "outillage_reglages": [11.0 * 60, _plan_reglages]}
	for id: String in ["boulonneuse", "cliquet"]:
		d["outillage_" + id] = [11.0 * 60, _plan_outil.bind(id)]
	return d


func _preparer() -> Dictionary:
	Interface.fermer_tout()
	Input.action_release("interagir")
	var a := jeu.atelier
	a.arrivees_automatiques = false
	if jeu.mode == "volant":
		jeu.descendre()
	for o: Dictionary in a.ordres.duplicate():
		if o.get("etat", "") == "travail":
			return o
	var o := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "golf7"}, "garage1")
	a.accepter(o)
	var g: GarageAtelier = a.garages["garage1"]
	var p := g.ponts[0]
	a.voiture_de(o).placer(p.global_position, p.global_rotation.y)
	await _attendre(3)
	return o


func _roue(o: Dictionary) -> Vector3:
	return jeu.atelier.voiture_de(o).carrosserie.to_global(jeu.atelier.voiture_de(o).carrosserie.ancre("hubFL"))


func _pres_roue(o: Dictionary, d := 1.35) -> void:
	var v := jeu.atelier.voiture_de(o)
	var r := _roue(o)
	jeu.pieton.placer(r * Vector3(1, 0, 1) + v.global_transform.basis.x * d, 0.0)
	await _attendre(3)


func _plan_servante() -> void:
	var o := await _preparer()
	var out := Outillage.de(jeu)
	out.ranger_tout()
	await _pres_roue(o, 1.6)
	await _attendre(12)
	var c := out.chariot.global_position
	var v := jeu.atelier.voiture_de(o)
	jeu.pieton.placer(c * Vector3(1, 0, 1) + v.global_transform.basis.z * 2.0 + v.global_transform.basis.x * 0.5, 0.0)
	await _attendre(3)
	jeu.pieton.regarder(c + Vector3(0, 0.85, 0))
	await _attendre(12)


func _plan_outil(id: String) -> void:
	var o := await _preparer()
	var out := Outillage.de(jeu)
	out.prendre_tout()
	await _pres_roue(o)
	jeu.pieton.regarder(_roue(o))
	await _attendre(8)
	if id == "cliquet":
		out.set_process(false)
		out.mains.montrer(true)
		out.mains.prendre(id)
		out.mains.travail = true
	await _attendre(12)
	out.set_process(true)


func _plan_reglages() -> void:
	await _preparer()
	var p := GuideAtelier.ouvrir(jeu.atelier)
	p.montrer_onglet("Réglages")
	await _attendre(6)
