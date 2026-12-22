extends PlansCaptures
## Vues des gestes détaillés (lot 4b) : les pièces démontées se voient, usées ou neuves.
##   gestes_freins_etrier   roue avant déposée au sol, étrier basculé, plaquettes usées sorties
##   gestes_freins_disques  disque rouillé déposé d'un côté, disque neuf posé de l'autre
##   gestes_freins_tambour  tambour arrière déposé, mâchoires à nu
##   gestes_pneus           roues déposées au sol : pneu neuf (noir, rainuré) à côté d'un pneu usé (lisse)


func plans() -> Dictionary:
	return {
		"gestes_freins_etrier": [10.5 * 60, _plan_etrier],
		"gestes_freins_disques": [11.0 * 60, _plan_disques],
		"gestes_freins_tambour": [14.5 * 60, _plan_tambour],
		"gestes_pneus": [15.0 * 60, _plan_pneus],
	}


func _pont() -> PontElevateur:
	return jeu.garage.pont


## Employé mécanicien, client accepté, pièces en main, voiture sur le pont levé.
func _client(tpl: String, mdl: String, pieces: Array) -> Dictionary:
	var a := jeu.atelier
	Interface.fermer_tout()
	# la capture précédente laisse son client : on le renvoie (une famille de gestes n'a qu'une instance)
	for ancien: Dictionary in a.ordres.duplicate():
		for f: GestesTravail in a.familles_de(ancien):
			f.arreter()
			f.queue_free()
		a._gestes.erase(ancien.id)
		a._fin_client(ancien)
	await _attendre(2)
	a.xp = {"freinage": 200.0}
	var m := Catalogues.emploi("meca")
	a.fournisseur_employeur = func() -> Dictionary: return {"id": "meca", "nom": str(m.nom), "lieu": str(m.lieu), "zone": m.zone,
		"part": float(m.part), "paie": str(m.paie), "niveauxAutorises": int(m.niv), "net": bool(m.get("net", false))}
	var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": mdl, "rend": false})
	await _attendre(2)
	a.accepter(o)
	a.client.global_position = a.garages["garage1"].attente_client
	a.client.chemin.clear()
	for id: String in pieces:
		a.inventaire.ajouter({"k": "neuve", "id": id, "src": "etagere"})
	var v := a.voiture_de(o)
	v.placer(_pont().global_position, float((Garage as Script).get_script_constant_map().get("CAP_PONT", PI)))
	await _attendre(4)
	return o


func _famille(o: Dictionary) -> GestesFreins:
	for f: GestesTravail in jeu.atelier.familles_de(o):
		if f is GestesFreins:
			return f
	return null


## Fait une suite de gestes par leur identifiant (comme les tests) ; s'arrête au premier refus.
func _faire(o: Dictionary, noms: Array) -> void:
	for nom: String in noms:
		var plein := "freins:%s:%s" % [o.id, nom]
		for it: Interactif in jeu.interactions.liste:
			if it.nom == plein:
				if it.est_visible() and it.pourquoi_pas() == "":
					it.action.call()
				else:
					push_warning("capture gestes : « %s » refusé : %s" % [nom, it.pourquoi_pas()])
				break
		await _attendre(1)


func _deposer_roues(o: Dictionary, coins: Array) -> void:
	var g := _famille(o)
	var noms := []
	for i: int in coins:
		for j in (g.e.w[i].n as Array).size():
			noms.append("ecrou:%d:%d" % [i, j])
	await _faire(o, noms)   # desserrés au sol
	_pont().regler_hauteur(PontElevateur.HAUT, jeu.atelier.voiture_de(o))
	await _attendre(4)
	for i: int in coins:
		noms.append("roue:%d" % i)
	await _faire(o, noms)   # retirés, puis roues déposées


## Le pont redescend à hauteur de travail ; caméra libre à hauteur d'homme, de biais devant le coin `i`.
func _regarder_coin(o: Dictionary, i: int, recul: float, hauteur: float, devant: float, dessus := 0.35) -> void:
	var v := jeu.atelier.voiture_de(o)
	_pont().regler_hauteur(hauteur, v)
	await _attendre(30)
	await _a_pied()
	var m: Vector3 = v.carrosserie.to_global(v.carrosserie.ancres[GestesFreins.ANCRES[i]])
	var bx := v.global_transform.basis.x
	var cote := bx * signf((m - v.global_position).dot(bx))
	var avant := v.global_transform.basis.z * signf((m - v.global_position).dot(v.global_transform.basis.z))
	# le piéton s'écarte du champ
	jeu.pieton.placer(v.global_position - cote * 4.0, 0.0)
	await _attendre(2)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = m + cote * recul + avant * devant + Vector3.UP * dessus
	jeu.camera.look_at(m + avant * 0.1)
	jeu.camera.fov = 60.0
	await _attendre(4)


func _plan_etrier() -> void:
	var o := await _client("plaq_av", "p208", ["plaq_av"])
	await _deposer_roues(o, [0, 1])
	await _faire(o, ["vis_et:0:0", "vis_et:0:1", "etrier:0", "plaquettes:0"])
	await _regarder_coin(o, 0, 1.3, 0.75, 0.9)


func _plan_disques() -> void:
	var o := await _client("frein_av", "golf7", ["plaq_av", "disq_av"])
	await _deposer_roues(o, [0, 1])
	for i: int in [0, 1]:
		await _faire(o, ["vis_et:%d:0" % i, "vis_et:%d:1" % i, "etrier:%d" % i, "plaquettes:%d" % i, "piston:%d" % i,
			"vis_br:%d:0" % i, "vis_br:%d:1" % i, "disque:%d" % i])
	# côté gauche : disque neuf posé ; côté droit : moyeu nu, disque rouillé déposé
	await _faire(o, ["disque:0", "vis_br:0:0", "vis_br:0:1"])
	await _regarder_coin(o, 0, 1.4, 0.7, 1.1)


func _plan_tambour() -> void:
	var o := await _client("plaq_ar", "clio4", ["plaq_ar"])
	await _deposer_roues(o, [2, 3])
	await _faire(o, ["tambour:2"])
	await _regarder_coin(o, 2, 0.85, 0.75, 0.45, 0.12)


func _plan_pneus() -> void:
	var o := await _client("pneus", "megane3", ["pneus"])
	await _deposer_roues(o, [0, 1, 2, 3])
	await _faire(o, ["pneu:0"])
	var v := jeu.atelier.voiture_de(o)
	_pont().regler_hauteur(1.2, v)
	await _attendre(30)
	await _a_pied()
	var g := _famille(o)
	var r0 := (g._coins[0].roue_sol as Node3D).global_position
	var r1 := (g._coins[1].roue_sol as Node3D).global_position
	var milieu := (r0 + r1) * 0.5
	var avant := v.global_transform.basis.z * signf((milieu - v.global_position).dot(v.global_transform.basis.z))
	jeu.pieton.placer(v.global_position - avant * 5.0, 0.0)
	await _attendre(2)
	jeu.camera.changer_mode("libre")
	# gros plan sur la roue avant gauche (pneu neuf, noir et rainuré) ; la roue arrière (pneu usé, lisse) derrière
	var bx := v.global_transform.basis.x
	var dehors := bx * signf((r0 - v.global_position).dot(bx))
	jeu.camera.global_position = r0 + dehors * 0.9 + avant * 0.75 + Vector3.UP * 0.55
	jeu.camera.look_at(r0 - avant * 0.9 + Vector3.UP * 0.05)
	jeu.camera.fov = 62.0
	await _attendre(4)
