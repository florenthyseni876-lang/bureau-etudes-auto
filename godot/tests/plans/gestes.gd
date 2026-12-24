extends PlansCaptures
## Vues des gestes détaillés (lot 4b) : les pièces démontées se voient, usées ou neuves.
##   gestes_freins_etrier   roue avant déposée au sol, étrier basculé, plaquettes usées sorties
##   gestes_freins_disques  disque rouillé déposé d'un côté, disque neuf posé de l'autre
##   gestes_freins_tambour  tambour arrière déposé, mâchoires à nu
##   gestes_pneus           roues déposées au sol : pneu neuf (noir, rainuré) à côté d'un pneu usé (lisse)
##   gestes_batterie        capot ouvert : batterie usée (bornes sulfatées) posée au sol, emplacement vide
##   gestes_bougies         bobines crayon sorties, bougies usées dehors, bougie neuve vissée
##   gestes_embrayage       pont levé, boîte de vitesses déposée : embrayage neuf posé


func plans() -> Dictionary:
	return {
		"gestes_freins_etrier": [10.5 * 60, _plan_etrier],
		"gestes_freins_disques": [11.0 * 60, _plan_disques],
		"gestes_freins_tambour": [14.5 * 60, _plan_tambour],
		"gestes_ecrous_enjoliveur": [15.0 * 60, _plan_ecrous],
		"gestes_pneus": [15.0 * 60, _plan_pneus],
		"gestes_batterie": [15.5 * 60, _plan_batterie],
		"gestes_bougies": [16.0 * 60, _plan_bougies],
		"gestes_embrayage": [16.5 * 60, _plan_embrayage],
		"gestes_amortisseur": [10.0 * 60, _plan_amortisseur],
		"gestes_refroidissement": [11.0 * 60, _plan_refroidissement],
		"gestes_vue_roue": [10.0 * 60, _plan_vue_roue],
		"gestes_vue_manette": [10.5 * 60, _plan_vue_manette],
		"gestes_vue_percee": [11.0 * 60, _plan_vue_cachee.bind("alt", "mustang", -1)],
		"gestes_vue_tournee": [11.0 * 60, _plan_vue_cachee.bind("dem", "mustang", 1)],
		"gestes_vue_alternateur": [11.0 * 60, _plan_vue_cachee.bind("alt", "p911", 0)],
		"gestes_vue_moteur": [11.0 * 60, _plan_vue_moteur],
		"gestes_protection": [14.0 * 60, _plan_protection],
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
	a.xp = {"freinage": 200.0, "moteur": 200.0, "entretien": 200.0, "electricite": 200.0, "liaison": 200.0, "transmission": 5000.0}
	a.inventaire.outils["cle_dyn"] = 1
	if jeu.has_meta("carriere"):
		(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	if tpl in ["embr", "amort", "pompe_eau", "cata", "alt", "dem"]:
		a.xp = {"liaison": 5000.0, "moteur": 5000.0, "transmission": 5000.0}
		var em: Dictionary = a.fournisseur_employeur.call()
		em.niveauxAutorises = 5
		a.fournisseur_employeur = func() -> Dictionary: return em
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
		var plein := ("pieces:%s:%s" % [o.id, nom.substr(2)]) if nom.begins_with("p/") else "freins:%s:%s" % [o.id, nom]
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


## Écrous des gestes sur un enjoliveur : au sol, deux déjà desserrés.
func _plan_ecrous() -> void:
	var o := await _client("plaq_av", "p208", ["plaq_av"])
	await _faire(o, ["ecrou:0:0", "ecrou:0:1"])
	await _regarder_coin(o, 0, 0.62, 0.0, 0.22, 0.1)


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


func _pieces(o: Dictionary) -> GestesPieces:
	for f: GestesTravail in jeu.atelier.familles_de(o):
		if f is GestesPieces:
			return f
	return null


## Caméra libre qui regarde un point du repère de la carrosserie, depuis un décalage (repère de la carrosserie aussi).
func _cadrer(o: Dictionary, cible: Vector3, depuis: Vector3, fov := 60.0) -> void:
	var v := jeu.atelier.voiture_de(o)
	await _a_pied()
	jeu.pieton.placer(v.global_position - v.global_transform.basis.z * 5.0, 0.0)
	await _attendre(2)
	var c := v.carrosserie
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = c.to_global(cible + depuis)
	jeu.camera.look_at(c.to_global(cible))
	jeu.camera.fov = fov
	await _attendre(6)


func _plan_batterie() -> void:
	var o := await _client("batterie", "c3", ["batterie"])
	jeu.atelier.basculer_capot(o)
	await _attendre(30)
	await _faire(o, ["p/fix:batterie:0", "p/fix:batterie:1", "p/fix:batterie:2"])   # la dernière fixation libère la batterie : emplacement vide
	var c := jeu.atelier.voiture_de(o).carrosserie
	var b := c.ancre("battery")
	await _cadrer(o, b + Vector3(0, -0.1, 0.1), Vector3(0.45 * signf(b.x), 1.0, 0.75))


func _plan_bougies() -> void:
	var o := await _client("bougies", "p308", ["bougies"])
	jeu.atelier.basculer_capot(o)
	await _attendre(30)
	var g := _pieces(o)
	var n := (g.e.bp.st as Array).size()
	# bobine 1 sortie, bougie usée dehors ; bobine 2 sortie ; les autres en place
	for i in n:
		var pas := 3 if i == 0 else (2 if i == 1 else 0)
		for _k in pas:
			await _faire(o, ["p/bougie:%d" % i])
	var c := jeu.atelier.voiture_de(o).carrosserie
	var pts: Array = c.ancres.coils
	var milieu: Vector3 = (pts[0] + pts[pts.size() - 1]) * 0.5
	await _cadrer(o, milieu, Vector3(0.25, 0.55, 0.75), 55.0)


func _plan_embrayage() -> void:
	var o := await _client("embr", "clio4", ["embrayage"])
	_pont().regler_hauteur(PontElevateur.HAUT, jeu.atelier.voiture_de(o))
	await _attendre(4)
	var noms := []
	for i in 5:
		noms.append("p/fix:embrayage:%d" % i)
	noms.append_array(["p/cv:embrayage", "p/piece:embrayage", "p/piece:embrayage"])
	await _faire(o, noms)
	var v := jeu.atelier.voiture_de(o)
	await _attendre(30)   # pont tout en haut : la baladeuse est allumée
	var gb := v.carrosserie.ancre("bellhousing")
	await _cadrer(o, gb, Vector3(0.45, -0.75, -0.55), 64.0)


## Amortisseur avant gauche déposé (couché au sol), le ressort manque dans le passage de roue.
func _plan_amortisseur() -> void:
	var o := await _client("amort", "golf7", ["amort"])
	await _deposer_roues(o, [0, 1])
	await _faire(o, ["amort:0"])
	await _regarder_coin(o, 0, 1.9, 0.75, 1.5, 0.3)
	# vise plus bas : l'amortisseur usé est couché au sol, devant la roue
	var u := (_famille(o)._liaison["amort:0"].usee as Node3D).global_position
	var v := jeu.atelier.voiture_de(o)
	jeu.camera.global_position += v.global_transform.basis.z * 0.5
	jeu.camera.look_at(u.lerp(v.carrosserie.to_global(v.carrosserie.ancre("hubFL")), 0.45))
	await _attendre(4)


## Pompe à eau : vis au bac, pompe usée au sol, pompe neuve posée.
func _plan_refroidissement() -> void:
	var o := await _client("pompe_eau", "p308", ["pompe_eau"])
	jeu.atelier.basculer_capot(o)
	await _attendre(30)
	await _faire(o, ["p/fix:pompe_eau:0", "p/fix:pompe_eau:1", "p/fix:pompe_eau:2", "p/fix:pompe_eau:3", "p/piece:pompe_eau"])
	await _cadrer(o, jeu.atelier.voiture_de(o).carrosserie.ancre("wpump"), Vector3(0.45, 0.6, 0.5), 60.0)


## Dessous de la voiture : protection sous moteur (deux vis retirées), catalyseur déposé, baladeuse.
func _plan_protection() -> void:
	var o := await _client("cata", "p308", ["catalyseur"])
	_pont().regler_hauteur(PontElevateur.HAUT, jeu.atelier.voiture_de(o))
	await _attendre(4)
	await _faire(o, ["p/protection_vis:0", "p/protection_vis:1", "p/fix:catalyseur:0", "p/fix:catalyseur:1", "p/fix:catalyseur:2"])
	await _attendre(30)
	var g := _pieces(o)
	await _cadrer(o, g._protection.position, Vector3(-0.5, -0.85, -0.75), 66.0)


func _point(o: Dictionary, nom: String) -> Interactif:
	for it: Interactif in jeu.interactions.liste:
		if it.nom == nom % o.id:
			return it
	return null


## Vue rapprochée sur un frein : menu ouvert sur une vis de l'étrier.
func _plan_vue_roue() -> void:
	var o := await _client("plaq_av", "p208", ["plaq_av"])
	await _deposer_roues(o, [0, 1])
	await _a_pied()
	jeu.pieton.placer(jeu.atelier.voiture_de(o).global_position + jeu.atelier.voiture_de(o).global_transform.basis.x * 2.6, 0.0)
	var it := _point(o, "freins:%s:vis_et:0:0")
	var vue := VueAtelier.entrer(jeu, it)
	await _attendre(60)
	vue._ouvrir_menu(it, vue._ecran(it) + Vector2(24, 0))
	await _attendre(3)


## La même vue à la manette : curseur au stick sur le disque, aide de la manette.
func _plan_vue_manette() -> void:
	await _plan_vue_roue()
	var vue := Interface.panneau_actif() as VueAtelier
	vue._fermer_menu()
	vue._manette = true
	vue._curseur = vue.size * Vector2(0.46, 0.44)
	await _attendre(6)


## Vue rapprochée sur le moteur : série de bougies en cours.
func _plan_vue_moteur() -> void:
	Interface.fermer_tout()
	var o := await _client("bougies", "p308", ["bougies"])
	jeu.atelier.basculer_capot(o)
	await _attendre(30)
	await _a_pied()
	jeu.pieton.placer(jeu.atelier.voiture_de(o).global_position + jeu.atelier.voiture_de(o).global_transform.basis.z * 3.2, 0.0)
	var it := _point(o, "pieces:%s:bougie:0")
	var vue := VueAtelier.entrer(jeu, it)
	await _attendre(60)
	vue.lancer(it, true)
	await _attendre(12)


## Fixation cachée par d'autres pièces : la vue rapprochée tourne jusqu'à la voir, ou perce ce qui l'enferme.
func _plan_vue_cachee(tpl: String, mdl: String, n: int) -> void:
	Interface.fermer_tout()
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	var o := await _client(tpl, mdl, [{"alt": "alternateur", "dem": "demarreur"}[tpl]])
	if int(o.st.capot) == 0:
		jeu.atelier.basculer_capot(o)
	await _attendre(30)
	await _a_pied()
	var v := jeu.atelier.voiture_de(o)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.z * (3.0 if mdl != "p911" else -3.0), 0.0)
	await _attendre(20)
	var nom: String = "pieces:%s:fix:" + {"alt": "alternateur", "dem": "demarreur"}[tpl] + ":"
	var vue := VueAtelier.entrer(jeu, _point(o, nom + str(maxi(0, n))))
	await _attendre(50)
	for k in (3 if n < 0 else 0):        # la première fixation qui demande de percer
		vue._approcher(_point(o, nom + str(k)))
		await _attendre(30)
		if vue._percee:
			break
	if vue == null:
		push_error("vue non ouverte")
