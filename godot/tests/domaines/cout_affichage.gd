extends SuiteTests
## Ce que chaque lieu fait dessiner, compté sans carte graphique (CompteAffichage) : budgets par lieu, et rien de ce qui est caché
## (derrière la caméra, au bout du monde, au-dessus du plafond d'une salle).
## Les vues sont celles des captures ; coût réel, ombres et réglages : outils/mesure_affichage.sh.

## vue → [réglage haut, réglage bas], chacun [milliers de triangles, surfaces] au plus, sans simplification au loin, rues vides
const BUDGETS := {
	"monde_rue_jour": [[295, 195], [210, 145]],
	"monde_garage1_exterieur": [[220, 140], [130, 100]],
	"hall_pieces": [[280, 250], [285, 215]],
	"hall_banque": [[310, 170], [270, 148]],
	"hall_pieces3": [[265, 335], [165, 205]],
	"regions_pins_avenue": [[230, 170], [215, 155]],
	"regions_pins_concession": [[250, 235], [165, 210]],
	"monde_concession_rd": [[290, 255], [225, 250]],
	"concession_hall": [[320, 175], [255, 145]],
	"concession_hall_jour": [[285, 165], [255, 145]],
	"usine_vallon": [[400, 240], [155, 180]],
	"usine_marchand": [[190, 105], [165, 105]],
	"logis_studio": [[10, 25], [10, 25]],
	"logis_villa": [[115, 25], [115, 25]],
}


func tests() -> Array:
	return [
		["Budget d'affichage de chaque lieu, en réglage haut et en réglage bas", _test_budgets],
		["Réglage bas : nettement moins de triangles et un tiers d'appels en moins dans la rue ; tout revient en réglage haut", _test_reglage_bas],
		["Passants et voitures : seulement ceux que l'on voit, plus simples au loin ; tous derrière soi avec le rétroviseur", _test_foule],
		["Voiture garée : ombre simple, puis la vraie dès qu'on l'approche, la conduit ou ouvre son capot ; elle suit la voiture", _test_ombre_garee],
		["Visite d'une salle : voiture vendue, bien acheté et voiture livrée pendant la visite sont justes à la sortie", _test_retour_de_visite],
		["Ce qui est derrière les immeubles n'est pas dessiné ; jamais de tri si la caméra est dans un mur", _test_cachants],
		["Rétroviseur allumé en réglage bas : les arbres derrière la voiture y sont", _test_retroviseur],
		["Chaque voiture se voit à toute distance : corps détaillé ou corps simple, jamais aucun des deux", _test_voitures_entieres],
		["La ville au loin n'est plus dessinée, ses lampadaires éclairent encore les régions ; elle revient en approchant", _test_ville_au_loin],
		["Sous la ville : rien de la surface n'est dessiné, le soleil est éteint, les ombres des lampes suivent le réglage", _test_salles],
		["Rien d'invisible n'est dessiné : halos éteints le jour, voitures garées à un demi-kilomètre", _test_invisibles],
	]


func _plans() -> Dictionary:
	var tout := {}
	for f: String in ["monde", "regions", "concessions", "carriere"]:
		var p: PlansCaptures = load("res://tests/plans/%s.gd" % f).new()
		p.jeu = jeu
		jeu.add_child(p)
		tout.merge(p.plans())
	return tout


func _voir(plans: Dictionary, vue: String) -> Dictionary:
	if jeu.camera.mode == "libre":
		jeu.camera.changer_mode("pieton" if jeu.mode == "pieton" else "poursuite")
	Partie.minute = plans[vue][0]
	await (plans[vue][1] as Callable).call()
	# les alentours construits : sans cela, le second compte du même lieu en voit plus que le premier
	var ou := get_viewport().get_camera_3d().global_position
	await Regions.instance.preparer_autour(ou.x, ou.z, true)
	await CompteAffichage.new(jeu).attendre_les_vitrines()
	# la personne au guichet n'est cherchée que cinq fois par seconde : sans cela, elle était comptée une fois sur deux
	(jeu.find_child("PersonnelLieux", true, false) as PersonnelLieux).suivre()
	await _images(8)
	return CompteAffichage.new(jeu).compter(get_viewport().get_camera_3d())


## Regions change la distance de vue de ses morceaux un par un : sans attendre le dernier, le compte variait d'un essai à l'autre.
func _regions_reglees() -> void:
	var en_retard := func(u: Dictionary) -> bool:
		return u.etat == "pret" and (u.racine as Node3D).visible and bool(u.get("allege", false)) != (Reglages.qualite == 0)
	var i := 0
	while i < 1200 and Regions.instance.unites.any(en_retard):
		i += 1
		await get_tree().process_frame


func _test_budgets() -> Array:
	Partie.temps_fige = true
	(jeu.get_node("Circulation") as Circulation).imposer_densite(0, 0)
	jeu.atelier.arrivees_automatiques = false          # rues vides : ni client ni patrouille de passage dans le compte
	(jeu.get_node("Police") as Police).active = false
	var plans := _plans()
	var notes: Array[String] = []
	var trop: Array[String] = []
	for vue: String in BUDGETS:
		Reglages.modifier("qualite", 2)
		var c := await _voir(plans, vue)
		for i in 2:
			if i == 1:
				Reglages.modifier("qualite", 0)
				await _regions_reglees()
				await _images(4)
				c = CompteAffichage.new(jeu).compter(get_viewport().get_camera_3d())
			var b: Array = BUDGETS[vue][i]
			notes.append("%s%s %d k, %d" % [vue, " (bas)" if i else "", c.triangles / 1000, c.surfaces])
			if c.triangles > int(b[0]) * 1000 or c.surfaces > int(b[1]):
				var cles: Array = c.morceaux.keys()
				cles.sort_custom(func(x: String, y: String) -> bool: return c.morceaux[x][0] > c.morceaux[y][0])
				trop.append("%s%s (budget %d k, %d ; surtout %s)" % [vue, " (bas)" if i else "", b[0], b[1], ", ".join(cles.slice(0, 3))])
	Reglages.modifier("qualite", 2)
	Partie.temps_fige = false
	return [trop.is_empty(), "triangles et surfaces : %s ; hors budget : %s" % [" · ".join(notes), ", ".join(trop) if trop else "aucun"]]


func _test_reglage_bas() -> Array:
	Partie.temps_fige = true
	var plans := _plans()
	var releves: Array = []
	Reglages.modifier("qualite", 2)
	await Regions.instance.preparer_autour(0.0, 0.0, true)
	await _voir(plans, "monde_rue_jour")
	await _images(30)
	for q: int in [2, 0, 2]:
		Reglages.modifier("qualite", q)
		await _images(4)
		releves.append(CompteAffichage.new(jeu).compter(get_viewport().get_camera_3d()))
	Partie.temps_fige = false
	var r := {}
	r.triangles = releves[1].triangles < releves[0].triangles * 0.75      # moins de la moitié sur une vraie image (outils/mesure_affichage.sh) : sans affichage, les arbres ne sont pas comptés
	r.surfaces = releves[1].surfaces < 135 and releves[1].surfaces < releves[0].surfaces      # 30 % de moins que les 224 du réglage haut avant ses regroupements
	r.retour = releves[2].triangles > releves[0].triangles * 0.88 and releves[2].surfaces > releves[0].surfaces * 0.85      # les abords se construisent encore
	return [r.values().all(func(v: bool) -> bool: return v), "%s ; %s" % [r, releves.map(func(c: Dictionary) -> String: return "%d k, %d" % [c.triangles / 1000, c.surfaces])]]


func _test_foule() -> Array:
	var r := {}
	var c := jeu.get_node("Circulation") as Circulation
	c.imposer_densite(Circulation.DENSITES[2][0], Circulation.DENSITES[2][1])
	for i in 900:
		c.etape(0.05)
	jeu.descendre()
	jeu.pieton.placer(Vector3(0.0, 0.0, 6.5), 0.0)
	jeu.camera.changer_mode("pieton")
	await _images(5)
	c.auto = false
	await _images(2)
	var foule := c.foule
	var gens := c.pietons.filter(func(p: Dictionary) -> bool: return p.on)
	r.une_partie = foule.montres < gens.size()
	# chaque personne et chaque voiture dans le champ est dessinée
	var cam := get_viewport().get_camera_3d()
	var cote := cam.get_frustum()
	var dedans := func(p: Vector3) -> bool: return cote.all(func(pl: Plane) -> bool: return pl.distance_to(p) < 0.0)
	var portee: float = FouleAffichee.PORTEES[Reglages.qualite][1]
	var vus := gens.filter(func(p: Dictionary) -> bool: return dedans.call(Vector3(p.x, 0.9, p.z)) and Vector3(p.x, 0.9, p.z).distance_to(cam.global_position) < portee).size()
	r.personne_oubliee = foule.montres >= vus
	var montrees := 0
	for id: String in c._montrees:
		montrees += c._montrees[id]
	r.voitures = montrees >= c.voitures.filter(func(v: Dictionary) -> bool: return v.on and dedans.call(Vector3(v.x, 0.8, v.z))).size() and montrees < c.stats().voitures
	var pres := MaillagePieton.niveau(0).surface_get_array_index_len(0)
	r.plus_simple = MaillagePieton.niveau(1).surface_get_array_index_len(0) < pres * 0.6 and MaillagePieton.niveau(2).surface_get_array_index_len(0) < pres * 0.35
	# rétroviseur : on dessine aussi derrière
	var avant := foule.montres
	RetroPolice.actif = true
	c._ecrire_instances()
	r.retroviseur = foule.montres > avant
	RetroPolice.actif = false
	c.auto = true
	c.vider()
	c.imposer_densite(0, 0)
	return [r.values().all(func(v: bool) -> bool: return v), "%s ; %d personnes dehors, %d dans le champ, %d dessinées ; %d voitures dessinées" % [r, gens.size(), vus, avant, montrees]]


func _garee(z: float) -> Voiture:
	var v := jeu.ajouter_voiture(Color("8a2020"), Vector3(6.0, 0.0, z), 0.0)
	v.carrosserie.ombre_simplifiee()
	return v


func _ombre(v: Voiture) -> String:
	var simple := v.carrosserie.find_children("Ombre", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	var vraie := v.carrosserie.caisse.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return "les deux" if vraie and not simple.is_empty() else ("vraie" if vraie else ("simple" if not simple.is_empty() else "aucune"))


func _test_ombre_garee() -> Array:
	var r := {}
	jeu.descendre()
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(6.0, 3.0, 200.0)
	var a := _garee(60.0)
	var b := _garee(80.0)
	var c := _garee(100.0)
	await _images(3)
	r.garees = [a, b, c].all(func(v: Voiture) -> bool: return _ombre(v) == "simple")
	# poussée : l'ombre suit
	var o := a.carrosserie.find_children("Ombre", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var avant := o.global_position - a.global_position
	a.placer(Vector3(9.0, 0.0, 62.0), 0.0)
	await _images(3)
	r.suit = (o.global_position - a.global_position).distance_to(avant) < 0.1
	# capot ouvert, conduite (à soi, volée ou à l'essai : toujours `monter`), approche à pied
	a.carrosserie.regler_capot(0.5)
	r.capot = _ombre(a) == "vraie"
	jeu.monter(b)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(6.0, 3.0, 200.0)
	await _images(3)
	r.conduite = _ombre(b) == "vraie"
	jeu.descendre()
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = c.global_position + Vector3(4.0, 1.7, 0.0)
	await _images(3)
	r.approche = _ombre(c) == "vraie"
	for v: Voiture in [a, b, c]:
		jeu.retirer_voiture(v)
	await _images(2)
	return [r.values().all(func(v: bool) -> bool: return v), str(r)]


func _test_retour_de_visite() -> Array:
	var r := {}
	jeu.descendre()
	var car := jeu.get_meta("carriere") as Carriere
	var vendue := jeu.ajouter_voiture(Color("2a4a8a"), Vector3(6.0, 0.0, 60.0), 0.0)
	var restee := jeu.ajouter_voiture(Color("2a4a8a"), Vector3(6.0, 0.0, 80.0), 0.0)
	car.immo.maj_monde()
	var id := ""
	for p: String in car.immo._panneaux:
		if (car.immo._panneaux[p] as Node3D).visible:
			id = p
			break
	var panneau := car.immo._panneaux[id] as Node3D
	car.logis.entrer("appart")
	await _images(4)
	r.cachees = not vendue.visible and not restee.visible and not panneau.visible
	jeu.retirer_voiture(vendue)
	var livree := jeu.ajouter_voiture(Color("2a4a8a"), Vector3(6.0, 0.0, 100.0), 0.0)
	(car.immo.s.owned as Dictionary)[id] = {"mode": "achat", "since": 1, "paidTo": 1}
	await _images(3)
	car.logis.sortir()
	await _images(3)
	r.vendue = not is_instance_valid(vendue)
	r.restee = restee.visible
	r.livree = livree.visible
	r.panneau = not panneau.visible
	(car.immo.s.owned as Dictionary).erase(id)
	car.immo.maj_monde()
	r.revendu = panneau.visible
	for v: Voiture in [restee, livree]:
		jeu.retirer_voiture(v)
	return [r.values().all(func(v: bool) -> bool: return v), "%s ; bien : %s" % [r, id]]


func _test_cachants() -> Array:
	var r := {}
	jeu.descendre()
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(20.0, 2.0, 0.0)
	await _images(2)
	r.rue = jeu.get_viewport().use_occlusion_culling
	var dedans := Vector3.INF
	for c: Cachant in get_tree().get_nodes_in_group(Cachant.GROUPE):
		if c.get_parent() == jeu.ville and not c.volumes.is_empty():
			dedans = c.volumes[0].get_center()
	jeu.camera.global_position = dedans
	await _images(2)
	r.dans_un_mur = not jeu.get_viewport().use_occlusion_culling
	# rien de creux ne cache : salles vitrées et garages gardent leur intérieur
	r.creux = true
	for id: String in jeu.ville.garages:
		var g: Garage = jeu.ville.garages[id]
		r.creux = r.creux and not Cachant.dedans(get_tree(), g.to_global(Vector3(0.0, 1.7, 5.0)))
	r.halls = jeu.ville.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Hall_")).all(func(h: Node3D) -> bool:
		return not Cachant.dedans(get_tree(), h.to_global(Vector3(0.0, 1.7, -2.5))))
	jeu.camera.global_position = Vector3(20.0, 2.0, 0.0)
	return [r.values().all(func(v: bool) -> bool: return v), "%s ; %d volumes" % [r, get_tree().get_nodes_in_group(Cachant.GROUPE).size()]]


func _test_retroviseur() -> Array:
	var r := {}
	Reglages.modifier("qualite", 0)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(20.0, 2.0, 0.0)
	await _images(2)
	var semis := jeu.ville.mobilier._semis
	var tous := func() -> bool: return semis.all(func(s: SemisVisible) -> bool: return s._mm.visible_instance_count in [-1, s._mm.instance_count])
	r.tri = not tous.call()
	RetroPolice.actif = true
	jeu.ville.mobilier.trier(jeu.camera)
	r.retroviseur = tous.call()
	RetroPolice.actif = false
	jeu.ville.mobilier.trier(jeu.camera)
	r.tri_encore = not tous.call()
	Reglages.modifier("qualite", 2)
	r.haut = tous.call()
	return [r.values().all(func(v: bool) -> bool: return v), str(r)]


func _test_voitures_entieres() -> Array:
	var trous: Array[String] = []
	var voitures := get_tree().get_nodes_in_group(&"carrosseries")
	for q: int in [2, 0, 2]:
		Reglages.modifier("qualite", q)
		await _images(1)
		for c: Carrosserie in voitures:
			var loin: Array[Node] = c.find_children("Lointain", "MeshInstance3D", true, false)
			if loin.is_empty():
				continue
			var simple := loin[0] as MeshInstance3D
			# le corps simple commence avant la fin du détaillé, malgré les marges et l'écart entre leurs centres
			var ecart := (c.caisse.global_transform * c.caisse.get_aabb()).get_center().distance_to((simple.global_transform * simple.get_aabb()).get_center())
			if simple.visibility_range_begin + simple.visibility_range_begin_margin + ecart > c.caisse.visibility_range_end - c.caisse.visibility_range_end_margin \
					or simple.visibility_range_end < c.caisse.visibility_range_end + 5.0 \
					or (c.find_child("TresLoin", true, false) as MeshInstance3D).visibility_range_begin > simple.visibility_range_end - 0.1:
				trous.append("%s (réglage %d) : simple dès %.1f m, détaillé jusqu'à %.1f m, écart %.2f, simple jusqu'à %.1f m, %s" % [c.modele_id, q, simple.visibility_range_begin, c.caisse.visibility_range_end, ecart, simple.visibility_range_end, c.get_path()])
	return [voitures.size() > 0 and trous.is_empty(), "%d voitures ; trous : %s" % [voitures.size(), trous.slice(0, 5)]]


func _test_ville_au_loin() -> Array:
	var r := {}
	jeu.descendre()
	jeu.camera.changer_mode("libre")
	var facades := func() -> int: return jeu.ville.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and n.name != &"Sol" and (n as Node3D).visible).size()
	var ici: int = facades.call()
	Partie.minute = 22.0 * 60.0
	await Regions.instance.preparer_autour(0.0, 1300.0, true)
	jeu.camera.global_position = Vector3(2.0, 2.0, 1300.0)
	await _images(40)
	r.masquee = facades.call() == 0
	r.sol = (jeu.ville.get_node("Sol") as Node3D).is_visible_in_tree()
	r.lampadaires = jeu.ville.mobilier._lumieres.any(func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_energy > 0.0)
	jeu.camera.global_position = Vector3(2.0, 2.0, 900.0)
	await _images(3)
	r.revient = facades.call() == ici
	return [r.values().all(func(v: bool) -> bool: return v), "%s ; %d morceaux de ville" % [r, ici]]


func _test_salles() -> Array:
	var r := {}
	Partie.minute = 11.0 * 60.0
	Reglages.modifier("qualite", 2)
	jeu.descendre()
	var car := jeu.get_meta("carriere") as Carriere
	var compte := CompteAffichage.new(jeu)
	for salle: Array in [["usine", car.usines, "usine2"], ["logement", car.logis, "appart"]]:
		var soleil := jeu.ciel.soleil.visible
		(salle[1] as Interieur).entrer(salle[2])
		await _images(6)
		jeu.camera.changer_mode("pieton")
		await _images(2)
		var dehors: Array = compte.compter(get_viewport().get_camera_3d()).morceaux.keys().filter(func(k: String) -> bool: return k.begins_with("Ville/") or k.begins_with("Regions/") or k.begins_with("Circulation/") or k.begins_with("Garage/") or k.begins_with("Police/") or k.begins_with("AVendre"))
		r[salle[0]] = dehors.is_empty() and not jeu.ciel.soleil.visible and not get_viewport().use_occlusion_culling
		if salle[0] == "logement":
			var ombres := func() -> int: return car.logis._lampes.filter(func(l: OmniLight3D) -> bool: return l.shadow_enabled).size()
			r.ombres_hautes = ombres.call() > 0
			Reglages.modifier("qualite", 0)
			await _images(2)
			r.ombres_basses = ombres.call() == 0
			Reglages.modifier("qualite", 2)
		(salle[1] as Interieur).sortir()
		await _images(3)
		r[salle[0] + "_dehors"] = jeu.ville.visible and Regions.instance.visible and jeu.ciel.soleil.visible == soleil
	return [r.values().all(func(v: bool) -> bool: return v), str(r)]


func _test_invisibles() -> Array:
	var r := {}
	var halos := get_tree().get_nodes_in_group(DecorRegion.HALOS_DE_NUIT)
	for cas: Array in [["nuit", 1.0], ["jour", 0.0], ["soir", 0.3], ["jour_encore", 0.1]]:
		DecorRegion.regler_nuit(cas[1])
		r[cas[0]] = halos.all(func(g: GeometryInstance3D) -> bool: return g.visible == (float(cas[1]) > 0.15))
	jeu.ville.regler_nuit(jeu.ciel.nuit)
	r.assez = halos.size() > 5
	# une voiture garée, vue à 500 m puis à 100 m
	var v := jeu.find_child("Garee0", true, false) as Voiture
	var compte := CompteAffichage.new(jeu)
	var surfaces := func(d: float) -> int:
		var cam := Camera3D.new()
		add_child(cam)
		cam.far = 2000.0
		cam.global_position = v.global_position + Vector3(0, 2, d)
		cam.look_at(v.global_position)
		var n := compte.a_l_image(cam).filter(func(g: GeometryInstance3D) -> bool: return v.is_ancestor_of(g)).size()
		cam.free()
		return n
	r.loin = surfaces.call(500.0) == 0
	r.pres = surfaces.call(100.0) >= 5
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; %d halos" % [r, halos.size()]]
