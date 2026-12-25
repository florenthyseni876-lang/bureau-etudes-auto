extends SuiteReseau
## Visites de salles à deux (logements, usines) : chacun cache la surface chez lui, jamais l'autre joueur ; à la sortie, tout est à
## la place et dans l'état où l'autre l'a laissé.


func tests() -> Array:
	return [
		["À deux dans la même salle, puis l'un ressort : chacun voit l'autre où il est, la ville ne revient que pour celui qui sort", _test_ensemble],
		["Rejoindre depuis une salle : l'invité en sort avant d'être mené au garage, la ville est là", _test_rejoindre],
		["L'ami resté dehors déplace sa voiture et celle d'un client pendant ma visite : justes à ma sortie", _test_dehors],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere") as Carriere


func _salle(b: Partenaire, condition: Callable) -> bool:
	var patience := Partenaire.patience(12.0)
	while patience.call():
		var d: Variant = await b.dire("salle", ["?"])
		if d is Dictionary and condition.call(d):
			return true
	return false


func _test_ensemble() -> Array:
	var r := {}
	var b := Partenaire.new()
	r.uni = await _debut(b)
	if not r.uni:
		b.queue_free()
		return _bilan(r)
	jeu.descendre()
	await _pied(b, Vector3(-40, 0, 8))
	r.entre = _car().logis.entrer("appart") == ""
	var d: Dictionary = await b.dire("salle", ["appart"])
	r.lui_aussi = d.refus == "" and d.dedans == "appart" and not d.ville
	var p := _s().presence
	# son arrivée dans la cour du garage peut passer après notre demande (machine chargée) : il en est alors ressorti, il y retourne
	if not await _jusqua(func() -> bool: return p.silhouette.position.y < -20.0, 3.0):
		await b.dire("salle", ["appart"])
	# même salle : il est à côté de moi, sous la ville, visible ; et lui me voit
	r.je_le_vois = await _jusqua(func() -> bool: return p.silhouette.is_visible_in_tree() and p.silhouette.global_position.distance_to(jeu.pieton.global_position) < 6.0)
	r.il_me_voit = await _salle(b, func(x: Dictionary) -> bool: return x.ami and absf(x.ami_y - x.y) < 1.0)
	r.cachee = not jeu.ville.visible and not jeu.voiture.visible
	# il ressort : la ville revient chez lui, pas chez moi, et il n'est plus dans la salle
	d = await b.dire("salle", [""])
	r.ville_chez_lui = d.ville and d.dedans == ""
	r.il_est_dehors = await _jusqua(func() -> bool: return p.silhouette.position.y > -1.0)
	r.pas_chez_moi = not jeu.ville.visible and jeu.ciel.sous_terre and _car().logis.dedans == "appart"
	_car().logis.sortir()
	r.ville_chez_moi = jeu.ville.visible and jeu.voiture.visible and not jeu.ciel.sous_terre
	r.toujours_la = p.silhouette.is_visible_in_tree()
	b.queue_free()
	return _bilan(r)


func _test_rejoindre() -> Array:
	var r := {}
	var b := Partenaire.new()
	add_child(b)
	await b.lancer()
	# à pied dans son studio, tout seul, puis il rejoint
	await b.dire("a_pied", [-40.0, 8.0, 0.0])
	var d: Dictionary = await b.dire("salle", ["appart"])
	r.dedans = d.dedans == "appart" and not d.ville and d.y < -20.0
	r.uni = await _a_deux(b)
	r.sorti = await _salle(b, func(x: Dictionary) -> bool: return x.dedans == "" and x.ville and x.y > -1.0)
	b.queue_free()
	return _bilan(r)


func _test_dehors() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	if not r.uni:
		b.queue_free()
		return _bilan(r)
	var o := await _client({"tpl": "vidange", "rend": false})
	a.accepter(o)
	var id: String = o.id
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id) and x.ordres[id].etat == "travail")
	# sa voiture est montrée chez moi
	await b.dire("conduire", [0.0])
	var p := _s().presence
	r.sa_voiture = await _jusqua(func() -> bool: return p.voiture != null and p.etat.get("vo", false))
	jeu.descendre()
	r.entre = _car().logis.entrer("appart") == ""
	r.cachees = not p.voiture.visible and not a.voiture_de(o).visible
	# pendant ma visite : il roule, puis il change le dessin de sa voiture (rebâtie chez moi), puis il mène celle du client
	var avant := Vector2(p.voiture.position.x, p.voiture.position.z)
	await b.dire("conduire", [1.0])
	r.roule = await _jusqua(func() -> bool: return Vector2(p.voiture.position.x, p.voiture.position.z).distance_to(avant) > 8.0)
	await b.dire("conduire", [-1.0])
	await _jusqua(func() -> bool: return p.voiture.vitesse_kmh() < 5.0)
	await b.dire("conduire", [0.0])
	await b.dire("agir", ["style", "", ""])
	r.rebatie = await _jusqua(func() -> bool: return p.voiture != null and p.voiture.carrosserie.find_child("Personnalisation", true, false) != null)
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["reclamer", id, ""])
	await _jusqua(func() -> bool: return o.resp == "g", 5.0)
	var v := a.voiture_de(o)
	var but := v.position + Vector3(0, 0, -6.0 if v.position.z > 0.0 else 6.0)
	r.au_volant = await b.dire("mener", [id, but.x, but.z, v.physique.ry])
	r.menee = await _jusqua(func() -> bool: return Vector2(v.position.x - but.x, v.position.z - but.z).length() < 1.0)
	r.toujours_dedans = not jeu.ville.visible and _car().logis.dedans == "appart"
	_car().logis.sortir()
	await _images(3)
	var lu: Dictionary = await b.dire("lire")
	r.sienne_visible = p.voiture.is_visible_in_tree() and Vector2(p.voiture.position.x - float(lu.vx), p.voiture.position.z - float(lu.vz)).length() < 1.5
	r.client_visible = v.is_visible_in_tree() and Vector2(v.position.x - but.x, v.position.z - but.z).length() < 1.0
	r.ville = jeu.ville.visible
	b.queue_free()
	return _bilan(r)
