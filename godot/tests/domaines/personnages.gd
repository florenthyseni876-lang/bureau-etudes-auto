extends SuiteTests
## Tests des personnages (scripts/personnages, scripts/atelier/personnage.gd).


func tests() -> Array:
	return [
		["Apparence : la même personne revient identique, deux personnes diffèrent", _test_apparence],
		["Corps : toutes les variantes, normales et poids corrects, budget de triangles", _test_corps],
		["Marche : le pied posé ne glisse pas, l'arrivée est signalée, pieds au sol dans chaque posture", _test_marche],
		["Un appel de dessin par personne, visage seulement de près, jamais sans corps ; portée selon la qualité, ombre simple", _test_finesse],
		["Maillages gardés : bornés, jamais ceux que quelqu'un porte", _test_gardes],
		["Client de l'atelier : même visage après une sauvegarde", _test_client],
		["Temps : création et animation", _test_temps, MESURE],
	]


func _personne(cle: String, tenue := "ville") -> Personnage:
	var p := Personnage.new()
	p.habiller(ApparencePersonnage.de(cle), tenue)
	jeu.add_child(p)
	p.set_process(false)
	p.corps_pret()
	return p


func _signature(p: Personnage) -> String:
	return str([p._pres.mesh.get_rid(), (p._pres.material_override as ShaderMaterial).get_shader_parameter("couleurs"), p._os.scale])


func _test_apparence() -> Array:
	var vues := {}
	var stables := true
	for i in 60:
		var a := _personne("client %d" % i)
		var b := _personne("client %d" % i)
		stables = stables and _signature(a) == _signature(b)
		vues[_signature(a)] = true
		a.queue_free()
		b.queue_free()
	var genre: bool = ApparencePersonnage.de_client("Mme Morel").fem and not ApparencePersonnage.de_client("M. Morel").fem and ApparencePersonnage.de_client("Sarah Petit").fem
	var faux := 0
	var teints := 0
	for i in 600:
		var ap := ApparencePersonnage.de("cheveux %d" % i)
		if ApparencePersonnage.couleur(ap, "skin", 0).get_luminance() < 0.5 and ApparencePersonnage.cheveux_naturels(ap) in [0xa8793a, 0xc9b37a, 0x7a2a16]:
			teints += 1
	if teints > 12:
		faux += 1
	return [stables and vues.size() == 60 and genre and faux == 0, "60 clients : %d allures différentes, identiques d'une fois à l'autre : %s, civilité respectée : %s ; peaux foncées aux cheveux clairs : %d sur 600" % [vues.size(), stables, genre, teints]]


func _test_corps() -> Array:
	var fautes := []
	var n := 0
	var tri_max := [0, 0]
	for fem: bool in [false, true]:
		for coiffure: String in CorpsPersonnage.COIFFURES_F if fem else CorpsPersonnage.COIFFURES_H:
			for tenue: String in ["travail", "tshirt", "chemise", "pull", "veste", "police"]:
				for coiffe: String in ["", {"travail": "casquette", "police": "police"}.get(tenue, "bonnet")]:
					for fin: bool in [true, false]:
						n += 1
						var q := {"fem": fem, "coiffure": coiffure, "tenue": tenue, "coiffe": coiffe, "lunettes": n % 3 == 0, "manches": tenue != "tshirt"}
						var m := CorpsPersonnage.maillage(q, fin)
						var a := m.surface_get_arrays(0)
						var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
						var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
						var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
						var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
						var i_fin := 0 if fin else 1
						tri_max[i_fin] = maxi(tri_max[i_fin], int(ix.size() / 3.0))
						var bas := INF
						var faux := 0
						for i in v.size():
							bas = minf(bas, v[i].y)
							if not v[i].is_finite() or absf(no[i].length() - 1.0) > 0.02 or absf(w[i * 4] + w[i * 4 + 1] + w[i * 4 + 2] + w[i * 4 + 3] - 1.0) > 0.01:
								faux += 1
						if m.get_surface_count() != 1 or faux > 0 or absf(bas) > 0.002:
							fautes.append("%s %s %s : %d points faux, bas %.3f" % [q.coiffure, tenue, fin, faux, bas])
	return [fautes.is_empty() and tri_max[0] < 16000 and tri_max[1] < 2300, "%d maillages d'une surface ; au plus %d triangles de près, %d au loin%s" % [n, tri_max[0], tri_max[1], "" if fautes.is_empty() else " ; " + str(fautes.slice(0, 4))]]


func _cheville(p: Personnage, c: String) -> Vector3:
	return p._os.global_transform * p._os.get_bone_global_pose(CorpsPersonnage.os("pied_" + c)).origin


func _test_marche() -> Array:
	var p := _personne("marcheur")
	var cam := Camera3D.new()          # tout près : chaque image est animée
	jeu.add_child(cam)
	cam.global_position = Vector3(3, 51, 4)
	cam.make_current()
	p.global_position = Vector3(0, 50, 0)
	p.rotation.y = PI * 0.5
	var arrivee := [0]
	p.arrive.connect(func() -> void: arrivee[0] += 1)
	p.aller([Vector3(6, 50, 0)], Vector3(9, 50, 0))
	var glisse := 0.0
	var appuis := 0
	var avant := {"g": Vector3.INF, "d": Vector3.INF}
	var i := 0
	var au_sol := 0.085 * p._os.scale.y
	while p.en_marche() and i < 600:
		p._process(1.0 / 60.0)
		i += 1
		for c: String in ["g", "d"]:
			var o := _cheville(p, c)
			var pose_ := o.y - 50.0 < au_sol + 0.004
			if i > 60 and pose_ and (avant[c] as Vector3).is_finite():
				glisse += Vector2(o.x - avant[c].x, o.z - avant[c].z).length()
				appuis += 1
			avant[c] = o if pose_ else Vector3.INF
	var par_image := glisse / maxi(1, appuis) * 60.0
	# postures : pieds jamais enfoncés, bassin abaissé pour s'asseoir
	var bas := {}
	for pose_: String in ["idle", "capot", "roue", "dessous", "clavier", "assis", "parle", "discute", "menace"]:
		p.pose = pose_
		for k in 90:
			p._process(1.0 / 60.0)
		bas[pose_] = minf(_cheville(p, "g").y, _cheville(p, "d").y) - 50.0
	var enfonce: bool = bas.values().any(func(y: float) -> bool: return y < 0.08 * p._os.scale.y or y > 0.13)
	p.queue_free()
	cam.queue_free()
	return [arrivee[0] == 1 and appuis > 80 and par_image < 0.15 and not enfonce, "6 m en %.1f s, arrivée signalée %d fois ; pied posé : %.2f m/s de glissement (marche à 1,30) sur %d images ; chevilles des postures entre %.3f et %.3f m" % [i / 60.0, arrivee[0], par_image, appuis, bas.values().min(), bas.values().max()]]


func _test_finesse() -> Array:
	var p := _personne("finesse")
	var surfaces := 0
	for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		surfaces += m.mesh.get_surface_count()
	var qualite := Reglages.qualite
	var portees := []
	var bornes := true
	for q in 4:
		Reglages.qualite = q
		p._process(0.016)
		portees.append(p._portee)
		# à toute distance, au moins un des deux corps est montré (le recouvrement dépasse l'écart entre leurs centres)
		bornes = bornes and p._pres.visibility_range_end - p._loin.visibility_range_begin >= 0.05 and p._pres.visibility_range_end_margin == 0.0 and p._loin.visibility_range_begin_margin == 0.0
	Reglages.qualite = qualite
	p._process(0.016)
	bornes = bornes and portees[0] < portees[1] and portees[1] < portees[2] and portees[2] <= 12.0
	var ombre := p._pres.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and p._ombre.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and p._ombre.mesh == p._loin.mesh \
		and p._ombre.visibility_range_end == p._pres.visibility_range_end
	var cam := jeu.get_viewport().get_camera_3d()
	p.global_position = cam.global_position + Vector3(30, 0, 0)
	p._process(0.016)
	var t0 := p._t
	for k in 9:
		p._process(0.016)
	var loin := p._de_pres
	var avance := p._t - t0
	p.queue_free()
	return [surfaces == 3 and bornes and ombre and not loin and absf(avance - 0.144) < 0.02, "un maillage de près, un au loin, qui sert aussi d'ombre ; passage à %s m selon la qualité ; au loin 1 image animée sur 3, %.3f s rattrapées sur 0,144" % [portees, avance]]


func _test_gardes() -> Array:
	CorpsPersonnage._maillages.clear()
	CorpsPersonnage._calculs.clear()
	var porte := _personne("quelqu'un")
	var sien := porte._pres.mesh
	var n := 0
	for fem: bool in [false, true]:
		for coiffure: String in CorpsPersonnage.COIFFURES_F if fem else CorpsPersonnage.COIFFURES_H:
			for tenue: String in ["travail", "tshirt", "chemise", "pull", "veste"]:
				for lunettes: bool in [false, true]:
					CorpsPersonnage.maillage({"fem": fem, "coiffure": coiffure, "tenue": tenue, "coiffe": "", "lunettes": lunettes, "manches": tenue != "tshirt"}, false)
					n += 1
	var garde: bool = CorpsPersonnage._maillages.values().has(sien) and porte._pres.mesh == sien
	var taille := CorpsPersonnage._maillages.size()
	porte.queue_free()
	return [n >= 90 and taille <= CorpsPersonnage.GARDES and garde, "%d variantes demandées, %d gardées, celle qui est portée est toujours là : %s" % [n, taille, garde]]


func _test_client() -> Array:
	var a := jeu.atelier
	var o: Dictionary = a.faire_venir_client(true, {"tpl": "vidange"}, "garage1")
	await _images(3)
	a._client_descend(o) if a._scene[o.id].get("client") == null else null
	(a._scene[o.id].client as Personnage).corps_pret()
	var avant := _signature(a._scene[o.id].client)
	var d: Dictionary = JSON.parse_string(JSON.stringify(a.ecrire()))
	a.lire(d)
	await _images(3)
	var c: Personnage = a._scene[a._scene.keys()[0]].get("client")
	if c:
		c.corps_pret()
	var apres := _signature(c) if c else "absent"
	return [avant == apres, "%s, avant et après rechargement : %s" % [o.client, "même personne" if avant == apres else "différente (%s)" % ("absente" if c == null else "autre allure")]]


func _test_temps() -> Array:
	CorpsPersonnage._maillages.clear()
	CorpsPersonnage._calculs.clear()
	var t := Time.get_ticks_usec()
	var p := _personne("chrono")
	var neuf := (Time.get_ticks_usec() - t) / 1000.0
	var connu := INF                    # la meilleure de cinq : une pause du système ne compte pas
	for i in 5:
		t = Time.get_ticks_usec()
		var q := _personne("chrono")
		connu = minf(connu, (Time.get_ticks_usec() - t) / 1000.0)
		q.queue_free()
	t = Time.get_ticks_usec()
	for i in 600:
		p._animer(0.016)
	var anim := (Time.get_ticks_usec() - t) / 600.0
	p.queue_free()
	CorpsPersonnage._maillages.clear()
	CorpsPersonnage._calculs.clear()
	var r := Personnage.new()
	t = Time.get_ticks_usec()
	r.habiller(ApparencePersonnage.de("chrono"))
	var fil := (Time.get_ticks_usec() - t) / 1000.0
	r.free()
	return [fil < 5.0 and neuf < 120.0 and connu < 3.0 and anim < 120.0, "première personne d'un modèle %.1f ms (dans un autre fil : l'image n'en porte que %.2f), suivante %.2f ms, animation %.0f µs par image" % [neuf, fil, connu, anim]]
