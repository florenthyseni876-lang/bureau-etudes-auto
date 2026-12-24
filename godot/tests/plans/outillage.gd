extends PlansCaptures
## Captures de l'outillage : la servante à côté de la voiture, chaque outil dans les mains, le réglage dans le guide.


func plans() -> Dictionary:
	var d := {"outillage_servante": [11.0 * 60, _plan_servante], "outillage_reglages": [11.0 * 60, _plan_reglages], "outillage_portiere": [11.0 * 60, _plan_portiere], "outillage_noms": [11.0 * 60, _plan_noms]}
	for id: String in ["boulonneuse", "cliquet"]:
		d["outillage_" + id] = [11.0 * 60, _plan_outil.bind(id)]
	return d


func _preparer(tpl := "plaq_av") -> Dictionary:
	Interface.fermer_tout()
	Input.action_release("interagir")
	var a := jeu.atelier
	a.arrivees_automatiques = false
	if jeu.mode == "volant":
		jeu.descendre()
	for o: Dictionary in a.ordres.duplicate():
		if o.get("etat", "") == "travail" and str(o.get("tpl", "")) == tpl:
			return o
	a._vider()
	await _attendre(2)
	var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": "golf7"}, "garage1")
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


func _plan_portiere() -> void:
	var o := await _preparer("filtres")
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	var g: GestesPieces = jeu.atelier.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesPieces)[0]
	g.e.pdoor = true
	g.e.s.filtre_hab.f = [0, 0]
	var v := jeu.atelier.voiture_de(o)
	var b := v.global_transform.basis
	jeu.pieton.placer(v.global_position - b.x * 1.9 + b.z * -0.55, 0.0)
	await _attendre(4)
	jeu.pieton.regarder(v.global_position - b.x * 0.5 + b.z * 0.55 + Vector3(0, 0.75, 0))
	await _attendre(25)


func _plan_noms() -> void:
	var o := await _preparer("filtres")
	o.st.capot = 1
	var v := jeu.atelier.voiture_de(o)
	var b := v.global_transform.basis
	var p := v.carrosserie.suspendu.to_global(v.carrosserie.ancre("alternator"))
	jeu.pieton.placer(p * Vector3(1, 0, 1) + b.z * 1.0 + b.x * 0.5, 0.0)
	await _attendre(6)
	jeu.pieton.regarder(p)
	await _attendre(6)
	for i in jeu.interactions.liste:
		if i.nom.ends_with(":alternator"):
			jeu.interactions.agir(i)
	await _attendre(8)
