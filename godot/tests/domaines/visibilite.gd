extends SuiteTests
## Les gestes du compartiment moteur et du dessous se voient-ils ? (Visibilite, VueAtelier) Sur 10 modèles très différents, chaque point de
## travail : depuis la vue rapprochée, qui choisit son angle, et depuis les yeux du joueur à pied (la liste est donnée, sans faire échouer).

const MODELES := ["golf7", "clio5", "golf4", "bmw320d", "p911", "a110", "mustang", "twingo2", "huracan", "c3"]


func tests() -> Array:
	return [
		["Compartiment et dessous : en vue rapprochée, tout point se voit, au besoin en perçant ce qui le cache (5 modèles)", _test_points.bind(0)],
		["Compartiment et dessous : en vue rapprochée, tout point se voit, au besoin en perçant ce qui le cache (5 autres modèles)", _test_points.bind(1)],
		["Dans le jeu : la vue rapprochée s'ouvre et se recadre là où le geste se voit (alternateur, démarreur)", _test_vue],
	]


## {nom: [zone, points (repère du modèle), pièces d'origine à enlever, pièces du châssis à part]}
func _travaux(mdl: String, m: Dictionary) -> Dictionary:
	var l := {"vidange/bouchon": ["dessous", [m.ancres.oilPlug], [], []], "vidange/filtre": ["dessous", [m.ancres.oilFilter], [], []],
		"vidange/remplissage": ["moteur", [m.ancres.oilCap], [], []], "vidange/jauge": ["moteur", [m.ancres.dipstick], [], []]}
	for id: String in GestesPieces.SPECS.keys() + ["bougies", "courroie_acc"]:
		var zone := str(Catalogues.piece(id).zone)
		if not PiecesAuto.applique(mdl, id) or not zone in ["capot", "dessous"]:
			continue
		var sp: Dictionary = GestesPieces.SPECS.get(id, {"ancre": "coils" if id == "bougies" else "belt", "kind": "", "fix": []})
		var bases: Array = []
		var part := []
		if str(sp.kind) == "chassis":
			for pc: Dictionary in m.chassis.pieces:
				if pc.id == id and int(pc.i) == 0:
					bases = [Vector3(pc.piv)]
					part = ["%s:0" % id]
		else:
			var a: Variant = m.ancres.get(sp.ancre)
			bases = (a if id == "bougies" else [a[0]]) if a is Array else ([a] if a is Vector3 else [])
		if bases.is_empty() or bases[0] == Vector3.INF:
			continue
		var pts := []
		for b: Vector3 in bases:
			pts.append(b + (sp.get("dec", Vector3.ZERO) as Vector3))
		for x: Vector3 in sp.fix:
			pts.append((pts[0] as Vector3) + x)
		l[id] = ["moteur" if zone == "capot" else "dessous", pts, GestesPieces.ORIGINE.get(id, [id]) if id != "embrayage" else [], part]
	return l


func _a_pied(o: Array, m: Dictionary, zone: String, p: Vector3) -> bool:
	var S: FormeCaisse = m.S
	for y: float in ([1.65, 1.35, 1.0] if zone == "moteur" else [1.65 - PontElevateur.HAUT, 1.35 - PontElevateur.HAUT, 1.0 - PontElevateur.HAUT]):
		for i in range(-6, 7):
			for j in range(-6, 7):
				var oeil := Vector3(p.x + i * 0.4, y, p.z + j * 0.4)
				if oeil.distance_to(p) > 2.6 or (zone == "moteur" and absf(oeil.x) < S.hw + 0.3 and oeil.z > S.zr - 0.3 and oeil.z < S.zf + 0.3):
					continue
				if Visibilite.vu(o, oeil, p):
					return true
	return false


func _test_points(moitie: int) -> Array:
	var caches: Array[String] = []
	var jamais := {}
	var gestes := GestesPieces.new()
	var tournes := 0
	var perces := 0
	var n := 0
	for mdl: String in MODELES.slice(moitie * 5, moitie * 5 + 5):
		var m := FabriqueVoitures.modele(mdl)
		var d := CompartimentMoteur.construire(m.baie_params)
		var ch := ChassisVoiture.construire(m.car, m.chassis_params, true)
		var travaux := _travaux(mdl, m)
		for id: String in travaux:
			var x: Array = travaux[id]
			var absentes := {}
			for q: String in x[2]:
				absentes[q] = true
			var voiture := Visibilite.obstacles(m, CompartimentMoteur.assembler(d, absentes), ChassisVoiture.assembler(ch, x[3], []))
			# et la pièce que dessinent les gestes : elle peut cacher ses propres vis
			var piece: Array = []
			var genre := str(GestesPieces.SPECS.get(id, {}).get("kind", ""))
			if genre != "" and genre != "chassis":
				var dessin: Node3D
				if id in GestesPieces.VRAIES and (d.pieces as Dictionary).has(id):      # dessinée avec la vraie géométrie
					var mi := MeshInstance3D.new()
					mi.set_meta("geo", CompartimentMoteur.piece(d, id, x[1][0], false))
					dessin = mi
				else:
					dessin = gestes._maillage(genre, false)
				dessin.position = x[1][0]
				var tm := Visibilite.de_la_piece(dessin)
				if tm:
					piece = [tm]
				dessin.free()
			var sol := 0.2 if x[0] == "moteur" else 0.2 - PontElevateur.HAUT
			for p: Vector3 in x[1]:
				n += 1
				var o: Array = voiture + (piece if p != x[1][0] else [])      # une pièce ne se cache pas elle-même
				var pres: Array = (x[1] as Array).filter(func(q: Vector3) -> bool: return q.distance_to(p) < 0.45)
				var c := Vector3.ZERO
				for q: Vector3 in pres:
					c += q / pres.size()
				var r := 0.12
				for q: Vector3 in pres:
					r = maxf(r, q.distance_to(c))
				var a := VueAtelier.angle_de_depart(x[0], c - Vector3(0, 0, m.centre_essieux), Vector3.RIGHT, Vector3.BACK)
				var v := Visibilite.cadrer(o, p, pres, c, a.x, a.y, VueAtelier.distance_pour(r), sol, VueAtelier.DISTANCE_MIN)
				if not v.but_vu:                 # enfermé entre d'autres pièces : on les perce, la tôle reste
					perces += 1
					if not Visibilite.cadrer([voiture[1]], p, pres, c, a.x, a.y, VueAtelier.distance_pour(r), sol, VueAtelier.DISTANCE_MIN, voiture).but_vu:
						caches.append("%s %s %s" % [mdl, id, p.snapped(Vector3.ONE * 0.01)])
				elif v.azimut != a.x or v.elevation != a.y:
					tournes += 1
				if not _a_pied(o, m, x[0], p):
					jamais[id] = jamais.get(id, []) + ([mdl] if not (jamais.get(id, []) as Array).has(mdl) else [])
		await _images(1)
	gestes.free()
	return [caches.is_empty() and n > 200, "%d points : %d sous l'angle habituel, %d sous un autre angle, %d en perçant ce qui les enferme ; cachés : %s ; jamais visibles à pied : %s" % [n, n - tournes - perces, tournes, perces, "aucun" if caches.is_empty() else "%d : %s" % [caches.size(), " | ".join(caches)],
		", ".join(jamais.keys().map(func(k: String) -> String: return "%s (%s)" % [k, " ".join(jamais[k])]))]]


func _test_vue() -> Array:
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	var a := jeu.atelier
	a.arrivees_automatiques = false
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 90000.0
	var em: Dictionary = a.employeur().duplicate()
	em.niveauxAutorises = 5
	a.fournisseur_employeur = func() -> Dictionary: return em
	if jeu.mode == "volant":
		jeu.descendre()
	var dit: Array[String] = []
	var bon := true
	for cas: Array in [["alt", "p911"], ["dem", "mustang"], ["alt", "golf7"]]:
		var o := a.faire_venir_client(true, {"tpl": cas[0], "mdl": cas[1]}, "garage1")
		a.accepter(o)
		var v := a.voiture_de(o)
		var pont: PontElevateur = a.garages["garage1"].ponts[0]
		v.placer(pont.global_position, pont.global_rotation.y)
		jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 2.0, 0.0)
		await _images(5)
		var fixes := func() -> Array: return jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with("pieces:%s:fix" % o.id) and i.est_visible())
		if fixes.call().is_empty():
			a.basculer_capot(o)
		await _images(5)
		if fixes.call().is_empty():          # la pièce se prend par en dessous
			pont.regler_hauteur(PontElevateur.HAUT, v)
			await _images(5)
		var l: Array = fixes.call()
		if l.is_empty():
			return [false, "%s : aucune fixation proposée" % [cas]]
		var vue := VueAtelier.entrer(jeu, l[0])
		for k in 600:
			await get_tree().process_frame
			if not v.carrosserie.obstacles().is_empty() and not vue._a_degager and vue._t >= 1.0:
				break
		var vus := 0
		for i: Interactif in l:
			vue._approcher(i)
			await _images(40)
			var e := vue._ecran(i)
			if not v.carrosserie.obstacles().is_empty() and vue.se_voit(i) and e != Vector2.INF and Rect2(Vector2.ZERO, vue.size).has_point(e):
				vus += 1
		bon = bon and vus == l.size()
		dit.append("%s %s : %d/%d" % [cas[0], cas[1], vus, l.size()])
		vue.quitter()
		await _images(3)
		a._vider()
		await _images(3)
	return [bon, "fixations visibles dans la vue : " + ", ".join(dit)]
