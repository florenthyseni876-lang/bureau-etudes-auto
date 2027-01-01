extends SuiteTests
## Tests de l'outillage (scripts/atelier/outillage.gd, mains_outil.gd) : servante, outil et douille du geste, mains visibles, réglages.


func tests() -> Array:
	return [
		["Au clavier : le geste nomme l'outil, une pression à la servante, le geste se fait, l'outil est dans les mains", _test_clavier],
		["Chaque travail : les outils proposés suffisent à tous ses gestes", _test_suffisants],
		["Panne : pas d'outils tant que la cause est inconnue, puis ceux de la réparation", _test_panne],
		["Fiche de travail : toujours entière dans l'écran, un seul rappel des outils", _test_fiche],
		["Réglages du guide : outils toujours sur soi, gestes coupés puis rallumés", _test_reglages],
		["Mains : tous les outils, quatre appels de dessin au plus, cachées au volant et dans les panneaux", _test_mains],
		["Sauvegarde : outils et réglages retrouvés ; servante jamais dans un mur", _test_sauvegarde],
		["Étape suivante : l'anneau mène de l'arrivée de la voiture au dernier geste, sur dix travaux", _test_etape_suivante],
		["Étape suivante : réglage et quatre premières voitures", _test_etape_reglage],
		["Pièces du moteur, du dessous et des roues : nommées, expliquées, inspectées ; jamais devant un geste", _test_noms],
		["Portière passager : la tôle se découpe sans trou ni perte et la voiture revient intacte, sur neuf modèles", _test_portiere],
		["Mains : le centre de l'écran reste dégagé pendant chaque geste, pour chaque outil", _test_centre],
	]


func _ordre(tpl: String, mdl := "golf7", panne := false) -> Dictionary:
	var a := jeu.atelier
	a.arrivees_automatiques = false
	a.stats.rendues = 1
	a.xp = {"freinage": 900.0, "moteur": 900.0, "entretien": 900.0, "electricite": 900.0, "liaison": 5000.0, "transmission": 900.0}
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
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


func _test_fiche() -> Array:
	(jeu.get_meta("carriere") as Carriere).c.stats.jobs = 1        # au tout premier client, l'objectif remplace l'aide (tests « decouverte »)
	var o := await _ordre("plaq_av")
	jeu.atelier.stock.ajouter("garage1", "plaq_av")
	jeu.atelier.prendre_besoins("garage1")      # les pièces d'abord ; ensuite, l'aide parle des outils
	await _images(30)
	var fiche := PanneauxAtelier.fiche(jeu.atelier)
	var une_fois := fiche.count("chariot rouge") == 1 and "Étape suivante" in fiche
	var bas := []
	var fenetre := get_window()
	var taille := fenetre.size
	fenetre.size = Vector2i(1280, 720)
	await get_tree().process_frame
	var longue := fiche + "\n[color=#7fe08a]✓[/color] [color=#9aa0a8]Étape déjà faite, plutôt longue à lire[/color]".repeat(12)
	for texte: String in [fiche, longue, fiche]:
		jeu.hud.regler_fiche(texte)
		await get_tree().process_frame
		var r := jeu.hud.panneau_fiche.get_global_rect()
		bas.append(roundi(r.end.y))
	var haut := roundi(jeu.hud.panneau_fiche.get_viewport_rect().size.y)
	fenetre.size = taille
	return [not o.is_empty() and une_fois and bas.max() <= haut and bas[2] == bas[0], "bas de la fiche %s pour un écran de %d ; outils rappelés une fois %s" % [bas, haut, une_fois]]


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
	Reglages.modifier("outils_soi_meme", false)
	Interface.fermer_tout()
	await _images(30)
	var libre := ecrou.pourquoi_pas() == "" and not out.chariot.visible
	Reglages.modifier("gestes_detailles", false)
	var boutons := jeu.atelier.pieces_par_gestes(o).is_empty() and _point(o, "ecrou:0:0") == null
	Reglages.modifier("gestes_detailles", true)
	var revenus := _point(o, "ecrou:0:0") != null
	# une roue touchée : le travail se termine à la main
	jeu.interactions.agir(_point(o, "ecrou:0:0"))
	jeu.atelier.regler_gestes(false)
	var garde := _point(o, "ecrou:0:0") != null
	jeu.atelier.regler_gestes(true)
	Reglages.modifier("outils_soi_meme", true)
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
	Partie.invite = true
	await _images(30)
	var ami := out.mains.visible and not out.chariot.visible and out.manquants().is_empty()
	Partie.invite = false
	await _images(30)
	jeu.pieton.placer(jeu.atelier.voiture_de(o).global_position + Vector3(0, 0, 40), 0.0)
	await _images(40)
	var loin := not out.mains.visible and not out.chariot.visible
	return [a_pied and pire <= 4 and panneau and loin and ami, "%d outils, %d surfaces au plus ; visibles près de la voiture %s, cachées derrière un panneau %s et loin du travail %s ; chez l'invité, les mains sans servante %s" % [MainsOutil.PLACE.size(), pire, a_pied, panneau, loin, ami]]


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
	return [out.pris == avant and avant.size() >= 4 and libre and not o.is_empty(), "%s retrouvés ; servante à une place libre %s" % [", ".join(avant), libre]]


## Suit l'anneau aveuglément : à chaque fois, on fait ce qu'il montre. Le travail doit se finir tout seul.
func _test_etape_suivante() -> Array:
	var dit: Array[String] = []
	var ok := true
	var achat := ""
	var jete := false
	for cas: String in ["plaq_av", "frein_av", "plaq_ar", "vidange", "vidange sans filtre_huile", "vidange sans huile", "filtres", "batterie", "bougies", "cr_acc", "pneus", "amort"]:
		var tpl := cas.get_slice(" sans ", 0)
		var o := await _ordre(tpl)
		var a := jeu.atelier
		if cas != tpl:                       # une panne peut ne demander que l'huile, ou que le filtre
			(o.ordre as Array).erase(cas.get_slice(" sans ", 1))
		for id: String in o.ordre:
			a.stock.ajouter("garage1", id)
		if tpl == "amort":
			var em: Dictionary = a.fournisseur_employeur.call()      # poste sans limite de niveau
			em.niveauxAutorises = 5
			a.fournisseur_employeur = func() -> Dictionary: return em
			a.inventaire.outils.erase("cle_dyn")
		var e := jeu.get_node("EtapeSuivante") as EtapeSuivante
		var n := 0
		var bloque := ""
		while n < 160:
			for k in 2400:
				await _images(1)
				e._chercher()
				var pt := a.pont_de(a.voiture_de(o))
				var coule: bool = a.familles_de(o).any(func(f: GestesTravail) -> bool: return f is GestesVidange and bool((f as GestesVidange).e.coule))
				if k > 20 and e.cible == null and not coule and not (pt and pt.en_mouvement()):
					break
				if k > 1 and e.cible != null and e.cible.pourquoi_pas() == "" and not (a.pont_de(a.voiture_de(o)) and a.pont_de(a.voiture_de(o)).en_mouvement()):
					break
			e._chercher()
			if e.cible == null and tpl == "amort" and achat == "":      # outil à acheter : la fiche le dit, puis on l'achète
				achat = e.phrase
				a.inventaire.outils["cle_dyn"] = 1
				continue
			if e.cible == null:
				break
			var i := e.cible
			var avant := i.texte()
			if i.continu:
				for k in 900:
					if not i.est_visible() or float((a.familles_de(o)[0] as GestesVidange).e.verse) >= (a.familles_de(o)[0] as GestesVidange).capacite * 0.98:
						break
					jeu.interactions.agir_continu(i, 1.0 / 60.0)
				jeu.interactions.relacher(i)
			else:
				if i.nom.ends_with("etagere"):
					a.prendre_besoins("garage1")
				elif i.nom.ends_with("etabli"):       # inventaire plein : on jette les pièces usagées
					jete = true
					a.inventaire.objets = a.inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "neuve")
				else:
					jeu.interactions.agir(i)
			if Interface.panneau_actif():
				Interface.fermer_tout()
			n += 1
			bloque = avant
		var reste := a.manque(o)
		var fait: bool = (o.ordre as Array).all(func(id: String) -> bool: return o.done.has(id))
		ok = ok and fait
		dit.append("%s : %d gestes suivis, %s%s" % [cas, n, "travail fini" if fait else "PAS fini (dernier : « %s »)" % bloque, "" if reste == "" else ", reste « %s »" % reste])
		a._vider()
		await _images(3)
	return [ok and jete and "clé dynamométrique (en vente" in achat, "%s ; outil à acheter : « %s » ; inventaire vidé en route : %s" % [" ; ".join(dit), achat, jete]]


func _test_etape_reglage() -> Array:
	(jeu.get_meta("carriere") as Carriere).c.stats.jobs = 1        # au tout premier client, l'objectif remplace l'aide (tests « decouverte »)
	var o := await _ordre("plaq_av")
	var e := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var l := []
	for r: Array in [[0, 0], [0, 4], [1, 9], [2, 0], [0, 9]]:
		Reglages.etape_suivante = r[0]
		jeu.atelier.stats.rendues = r[1]
		jeu.atelier.stats.faits = {"plaq_av": 1} if l.size() < 4 else {}      # au dernier essai, un travail jamais fait
		e._chercher()
		l.append(e.cible != null and e.texte_fiche() != "")
	Reglages.etape_suivante = 0
	return [l == [true, false, true, false, true] and not o.is_empty(), "débutant %s, après 4 voitures %s, toujours %s, jamais %s, travail nouveau %s" % l]


func _test_noms() -> Array:
	var o := await _ordre("batterie")
	var a := jeu.atelier
	var voir := func() -> Array: return jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with("voir:%s:" % o.id) and i.est_visible())
	var ferme: int = voir.call().size()
	o.st.capot = 1
	var ouvert: Array = voir.call()
	var tous := ouvert.all(func(i: Interactif) -> bool: return i.secondaire)
	var alt := _point(o, ":alternator")
	var minute := Partie.minute
	jeu.interactions.agir(alt)
	var inspecte: bool = o.insp.has("alternateur") and Partie.minute > minute
	# la cosse de batterie passe avant « Inspecter · Batterie », même si on vise la batterie
	_outils().pris.assign(Outillage.NOMS.keys())
	var bat := _point(o, ":battery")
	var v := a.voiture_de(o)
	jeu.pieton.placer(bat.position() * Vector3(1, 0, 1) + v.global_transform.basis.z * 1.1, 0.0)
	await _images(2)
	jeu.pieton.regarder(bat.position())
	await _images(3)
	var cible := _nom_cible()
	a.voiture_de(o)
	return [ferme == 4 and ouvert.size() > 14 and tous and alt.texte() == "Inspecter · Alternateur" and inspecte and cible.contains(":fix:batterie:"),
		"capot fermé : %d points (pneus), ouvert : %d ; alternateur inspecté %s ; en visant la batterie : %s" % [ferme, ouvert.size(), inspecte, cible]]


func _test_portiere() -> Array:
	var fautes := []
	var pire := 0.0
	var n := 0
	for mdl: String in ["golf7", "p208", "clio4", "bmw320d", "c3", "megane3", "golfgti", "p308", "kangoo", "tiguan"]:
		if Catalogues.voiture(mdl).is_empty():
			continue
		n += 1
		var v := jeu.ajouter_voiture(Color(0.6, 0.1, 0.1), Vector3(-58, 0, 1.5), 0.0)
		v.changer_modele(mdl)
		await _images(2)
		var c := v.carrosserie
		var avant := c.caisse.mesh
		var p := PortierePassager.creer(v)
		var aire := _aire(avant)
		p.ouvrir(true)
		var coupee := _aire(c.caisse.mesh)
		var battant := _aire(p._parts[0].battant)
		var ecart := absf(coupee + battant - aire) / aire
		pire = maxf(pire, ecart)
		if ecart > 0.002 or battant < 0.4 or c.caisse.mesh == avant or c.caisse.mesh.get_surface_count() != avant.get_surface_count():
			fautes.append("%s : écart %.4f, battant %.2f m²" % [mdl, ecart, battant])
		for k in 60:
			p._process(1.0 / 60.0)
		var dehors := p.global_transform * (p.poignee.position)
		if (v.global_transform.affine_inverse() * dehors).x > -1.2:
			fautes.append("%s : la portière ne s'écarte pas" % mdl)
		p.liberer()
		if p._parts.size() < 2 or _aire(p._parts[1].battant) < 0.2:
			fautes.append("%s : garniture restée en place" % mdl)
		if c.caisse.mesh != avant:
			fautes.append("%s : caisse pas rendue" % mdl)
		jeu.retirer_voiture(v)
		await _images(2)
	return [fautes.is_empty() and n >= 6, "%d modèles, surface conservée à %.3f %% près%s" % [n, pire * 100.0, "" if fautes.is_empty() else " ; " + str(fautes)]]


func _aire(m: Mesh) -> float:
	var s := 0.0
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in range(0, ix.size(), 3):
			s += (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]]).length() * 0.5
	return s


## Pendant deux secondes de geste, haut des manches et des gants dans l'image (0 = centre, −1 = bas) près du milieu.
func _test_centre() -> Array:
	var m := MainsOutil.new()
	jeu.camera.add_child(m)
	m.montrer(true)
	m.set_process(false)
	var t := tan(deg_to_rad(31.0))
	var l := {}
	for id: String in MainsOutil.PLACE:
		m.prendre(id)
		m.travail = true
		var pire := -9.0
		for k in 120:
			m._process(1.0 / 60.0)
			if k < 20:
				continue             # l'outil se met en place
			for a in m._avant:
				for q in 13:
					var p := a.transform * Vector3(0, 0, -0.5 + q / 12.0)
					if p.z < -0.08 and absf(p.x / (-p.z * t)) < 0.6:
						pire = maxf(pire, (p.y + 0.036) / (-p.z * t))
			var maille := m._pointe.transform * m._dedans.transform * m._maille.mesh.get_aabb()
			if maille.end.z < -0.08 and id == "bidon":
				pire = maxf(pire, maille.end.y / (-maille.position.z * t) - 0.05)
		l[id] = snappedf(pire, 0.01)
	m.queue_free()
	return [l.values().all(func(x: float) -> bool: return x < -0.1), str(l)]
