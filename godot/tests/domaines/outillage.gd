extends SuiteTests
## Tests de l'outillage (scripts/atelier/outillage.gd, mains_outil.gd) : servante, outil et douille du geste, mains visibles, réglages.


func tests() -> Array:
	return [
		["Au clavier : le geste nomme l'outil, une pression à la servante, le geste se fait, l'outil est dans les mains", _test_clavier],
		["Chaque travail : les outils proposés suffisent à tous ses gestes", _test_suffisants],
		["Panne : pas d'outils tant que la cause est inconnue, puis ceux de la réparation", _test_panne],
		["Réglages du guide : outils toujours sur soi, gestes coupés puis rallumés", _test_reglages],
		["Mains : tous les outils, quatre appels de dessin au plus, cachées au volant et dans les panneaux", _test_mains],
		["Sauvegarde : outils et réglages retrouvés ; servante jamais dans un mur", _test_sauvegarde],
	]


func _ordre(tpl: String, mdl := "golf7", panne := false) -> Dictionary:
	var a := jeu.atelier
	a.arrivees_automatiques = false
	Partie.minute = 600.0
	if jeu.mode == "volant":
		jeu.descendre()
	var o := a.faire_venir_client(true, {"symp" if panne else "tpl": tpl, "mdl": mdl}, "garage1")
	a.accepter(o)
	var p: PontElevateur = (a.garages["garage1"] as GarageAtelier).ponts[0]
	var v := a.voiture_de(o)
	v.placer(p.global_position, p.global_rotation.y)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 2.0, 0.0)
	await _images(40)
	return o


func _outils() -> Outillage:
	return Outillage.de(jeu)


func _point(o: Dictionary, fin: String) -> Interactif:
	for i in jeu.interactions.liste:
		if i.nom.contains(":%s:" % o.id) and i.nom.contains(fin):
			return i
	return null


func _test_clavier() -> Array:
	var o := await _ordre("plaq_av")
	var out := _outils()
	var ecrou := _point(o, "ecrou:0:0")
	var refus := ecrou.pourquoi_pas()
	var c := out.chariot.global_position
	var pres := c.distance_to(jeu.atelier.voiture_de(o).global_position)
	await _viser_point(c + Vector3(0, 0.85, 0), jeu.atelier.voiture_de(o).global_transform.basis.z)
	var cible := _nom_cible()
	await _appuyer("interagir")
	await _images(3)
	var pris := out.pris.duplicate()
	var v := jeu.atelier.voiture_de(o)
	jeu.pieton.placer(ecrou.position() * Vector3(1, 0, 1) + v.global_transform.basis.x * 0.9, 0.0)
	await _images(2)
	jeu.pieton.regarder(ecrou.position())
	await _images(4)
	var vise := jeu.interactions.cible == ecrou
	Input.action_press("interagir")
	await _images(15)
	var travaille := out.mains.travail and out.mains.visible and out.mains.outil == "boulonneuse"
	await _images(30)
	Input.action_release("interagir")
	await _images(2)
	var g := jeu.atelier.familles_de(o)[0] as GestesFreins
	var fait: bool = int(g.e.w[0].n[0]) == 1
	return [refus.contains("boulonneuse (douille de") and cible == "outils:servante" and pris.has("boulonneuse") and vise and travaille and fait and pres < 4.5,
		"avant : « %s » ; servante à %.1f m, prise d'un coup : %s ; écrou desserré %s, outil en main pendant le geste %s" % [refus, pres, ", ".join(pris), fait, travaille]]


func _viser_point(p: Vector3, cote: Vector3) -> void:
	jeu.pieton.placer(p * Vector3(1, 0, 1) + cote * Vector3(1, 0, 1) * 1.2, 0.0)
	await _images(2)
	jeu.pieton.regarder(p)
	await _images(4)


## Pour chaque pièce prise en charge par les gestes : tout outil demandé par un de ses points fait partie de ce que propose la servante.
func _test_suffisants() -> Array:
	var fautes := []
	var n := 0
	for tpl: String in ["plaq_av", "frein_av", "plaq_ar", "pneus", "vidange", "bougies", "batterie", "filtres", "cr_acc", "amort", "embr", "distri"]:
		if not Catalogues.modeles_travaux().any(func(t: Array) -> bool: return t[0] == tpl):
			continue
		var o := await _ordre(tpl)
		var out := _outils()
		out._chercher()
		var propose := out.necessaires()
		for i in jeu.interactions.liste:
			if not i.nom.contains(":%s:" % o.id):
				continue
			if tpl in ["pneus", "amort"] and i.nom.get_slice(":", 2) in ["vis_et", "vis_br", "piston"]:
				continue        # les freins ne se démontent pas pour des pneus ou des amortisseurs
			var d := OutilsGeste.demande(i, str(o.mdl))
			n += 1
			if not d.is_empty() and Outillage.NOMS.has(d[0]) and not propose.has(d[0]):
				fautes.append("%s : %s demande %s" % [tpl, i.nom.get_slice(":", 2), d[0]])
		jeu.atelier._vider()
		await _images(3)
	return [fautes.is_empty() and n > 100, "%d gestes vérifiés%s" % [n, "" if fautes.is_empty() else " ; " + str(fautes.slice(0, 5))]]


func _test_panne() -> Array:
	var o := await _ordre("plaq_metal", "p208", true)
	var out := _outils()
	var avant := out.manquants()
	o.insp[str(o.symp.c)] = 1
	jeu.atelier._brancher_gestes(o)
	await _images(30)
	var ensuite := out.manquants()
	var tous := OutilsGeste.pour_piece(str(o.symp.c)).all(func(id: String) -> bool: return ensuite.has(id))
	return [avant.is_empty() and tous and ensuite.size() >= 4 and out.chariot.visible, "avant : %s ; cause %s trouvée : %s" % [avant, o.symp.c, ", ".join(ensuite)]]


func _test_reglages() -> Array:
	var o := await _ordre("plaq_av")
	var out := _outils()
	var ecrou := _point(o, "ecrou:0:0")
	var avant := ecrou.pourquoi_pas() != ""
	jeu.atelier.qui = "g"                   # à deux : le geste de l'invité, joué chez l'hôte qui n'a rien pris
	var ami := ecrou.pourquoi_pas() == ""
	jeu.atelier.qui = "h"
	GuideAtelier.ouvrir(jeu.atelier)
	await _images(2)
	var p := Interface.panneau_actif() as Panneau
	p.montrer_onglet("Réglages")
	out.a_la_servante = false
	Interface.fermer_tout()
	await _images(30)
	var libre := ecrou.pourquoi_pas() == "" and not out.chariot.visible
	jeu.atelier.regler_gestes(false)
	var boutons := jeu.atelier.pieces_par_gestes(o).is_empty() and _point(o, "ecrou:0:0") == null
	jeu.atelier.regler_gestes(true)
	var revenus := _point(o, "ecrou:0:0") != null
	# une roue touchée : le travail se termine à la main
	jeu.interactions.agir(_point(o, "ecrou:0:0"))
	jeu.atelier.regler_gestes(false)
	var garde := _point(o, "ecrou:0:0") != null
	jeu.atelier.regler_gestes(true)
	return [avant and ami and libre and boutons and revenus and garde, "outils sur soi : plus de refus ni de servante %s ; invité jamais bloqué %s ; gestes coupés %s, rallumés %s ; travail entamé gardé à la main %s" % [libre, ami, boutons, revenus, garde]]


func _test_mains() -> Array:
	var o := await _ordre("plaq_av")
	var out := _outils()
	await _images(5)
	var a_pied := out.mains.visible
	var pire := 0
	for id: String in MainsOutil.PLACE:
		out.mains.prendre(id)
		var n := 0
		for m: MeshInstance3D in out.mains.find_children("*", "MeshInstance3D", true, false):
			n += m.mesh.get_surface_count()
		pire = maxi(pire, n)
	GuideAtelier.ouvrir(jeu.atelier)
	await _images(3)
	var panneau := not out.mains.visible
	Interface.fermer_tout()
	jeu.pieton.placer(jeu.atelier.voiture_de(o).global_position + Vector3(0, 0, 40), 0.0)
	await _images(40)
	var loin := not out.mains.visible and not out.chariot.visible
	return [a_pied and pire <= 4 and panneau and loin, "%d outils, %d surfaces au plus ; visibles près de la voiture %s, cachées derrière un panneau %s et loin du travail %s" % [MainsOutil.PLACE.size(), pire, a_pied, panneau, loin]]


func _test_sauvegarde() -> Array:
	var o := await _ordre("vidange")
	var out := _outils()
	out.prendre_tout()
	var avant := out.pris.duplicate()
	out.a_la_servante = true
	var d: Dictionary = JSON.parse_string(JSON.stringify(out.ecrire()))
	out.ranger_tout()
	out.lire(d)
	var c := out.chariot.global_position
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.8, 1.0, 0.5)
	q.shape = b
	q.collision_mask = Outils3D.COUCHE_MURS
	q.transform = Transform3D(Basis(Vector3.UP, out.chariot.global_rotation.y), c + Vector3(0, 0.8, 0))
	var libre := jeu.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
	return [out.pris == avant and avant.size() >= 4 and libre and out.a_la_servante and not o.is_empty(), "%s retrouvés ; servante à une place libre %s" % [", ".join(avant), libre]]
