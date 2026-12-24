extends PlansCaptures
## Vues de la ville complète (lot 2) : mêmes cadrages que la version web (godot/outils/captures_web.js autour du
## Garage du Coin, tests/outils-monde.js : VUES « ville-haut » et « ville-rue ») pour les comparaisons, plus les
## intérieurs des garages et un plan vu de haut.


func plans() -> Dictionary:
	return {
		"monde_rue_jour": [10.5 * 60, _plan_rue],
		"monde_rue_nuit": [22.5 * 60, _plan_rue],
		"monde_garage1_exterieur": [9.5 * 60, _plan_garage1_exterieur],
		"monde_garage1_interieur": [10.0 * 60, _plan_garage1_interieur],
		"monde_garage1_atelier": [10.0 * 60, _plan_garage1_atelier],
		"monde_garage2_exterieur": [11.0 * 60, _plan_garage2_exterieur],
		"monde_garage2_interieur": [11.0 * 60, _plan_garage2_interieur],
		"monde_garage3_exterieur": [16.5 * 60, _plan_garage3_exterieur],
		"monde_garage3_interieur": [15.0 * 60, _plan_garage3_interieur],
		"monde_ville_haut": [12.0 * 60, _plan_ville_haut],
		"monde_ville_rue": [12.0 * 60, _plan_ville_rue],
		"monde_carrefour_nuit": [21.0 * 60, _plan_carrefour],
		"monde_plan": [12.0 * 60, _plan_vu_du_ciel],
		"monde_concession_rd": [11.0 * 60, func() -> void: _concession("concess_rd")],
		"monde_concession_pc": [15.0 * 60, func() -> void: _concession("concess_pc")],
		"monde_garage4_interieur": [11.0 * 60, func() -> void: _interieur("garage4")],
		"monde_garage5_interieur": [11.0 * 60, func() -> void: _interieur("garage5")],
		"monde_garage6_interieur": [11.0 * 60, func() -> void: _interieur("garage6")],
		"monde_garage7_interieur": [11.0 * 60, func() -> void: _interieur("garage7")],
		"monde_reserve": [10.0 * 60, _plan_reserve],
		"monde_commerces": [10.5 * 60, _plan_commerces],
		"monde_commerces_nuit": [21.5 * 60, _plan_commerces],
		"monde_terrasse": [11.0 * 60, _plan_terrasse],
		"monde_terrasse_soir": [20.5 * 60, _plan_terrasse],
		"monde_abribus": [17.0 * 60, _plan_abribus],
		"monde_vitrine": [10.5 * 60, _plan_vitrine],
		"accueil_garage1": [8.5 * 60, func() -> void: await _plan_accueil("garage1", true)],
		"accueil_garage1_patron": [8.5 * 60, func() -> void: await _plan_accueil("garage1", false)],
		"accueil_garage2": [10.0 * 60, func() -> void: await _plan_accueil("garage2", true)],
		"accueil_garage3": [10.0 * 60, func() -> void: await _plan_accueil("garage3", true)],
		"accueil_garage4": [10.0 * 60, func() -> void: await _plan_accueil("garage4", true)],
		"accueil_garage5": [10.0 * 60, func() -> void: await _plan_accueil("garage5", true)],
		"accueil_tune1": [10.0 * 60, func() -> void: await _plan_accueil("tune1", true)],
		"accueil_concession": [10.0 * 60, _plan_bureau_vente],
		"accueil_garage8": [10.0 * 60, func() -> void: await _plan_accueil("garage8", true)],
		"hall_pieces": [11.0 * 60, func() -> void: await _plan_hall("pieces", 7.5)],
		"hall_pieces_porte": [11.0 * 60, func() -> void: await _plan_hall("pieces", 1.6)],
		"hall_pieces_soir": [21.5 * 60, func() -> void: await _plan_hall("pieces", 7.5)],
		"hall_ecole": [11.0 * 60, func() -> void: await _plan_hall("ecole", 7.5)],
		"hall_ecole_porte": [11.0 * 60, func() -> void: await _plan_hall("ecole", 1.6)],
		"hall_ecole_soir": [21.5 * 60, func() -> void: await _plan_hall("ecole", 7.5)],
		"hall_banque": [11.0 * 60, func() -> void: await _plan_hall("banque", 7.5)],
		"hall_banque_porte": [11.0 * 60, func() -> void: await _plan_hall("banque", 1.6)],
		"hall_banque_soir": [21.5 * 60, func() -> void: await _plan_hall("banque", 7.5)],
		"hall_bureau": [11.0 * 60, func() -> void: await _plan_hall("bureau", 7.5)],
		"hall_bureau_porte": [11.0 * 60, func() -> void: await _plan_hall("bureau", 1.6)],
		"hall_bureau_soir": [21.5 * 60, func() -> void: await _plan_hall("bureau", 7.5)],
		"hall_pieces2": [11.0 * 60, func() -> void: await _plan_hall("pieces2", 7.5)],
		"hall_pieces3": [11.0 * 60, func() -> void: await _plan_hall("pieces3", 7.5)],
		"hall_casse": [11.0 * 60, func() -> void: await _plan_hall("casse", 7.5)],
		"monde_se_baisser": [10.0 * 60, _plan_se_baisser],
		"monde_tune1_interieur": [11.0 * 60, func() -> void: _interieur("tune1")],
		"monde_tune2_interieur": [11.0 * 60, func() -> void: _interieur("tune2")],
	}


func _camera(pos: Vector3, cible: Vector3, fov: float = 70.0) -> void:
	jeu.camera.changer_mode("libre")
	jeu.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	jeu.camera.global_position = pos
	jeu.camera.look_at(cible)
	jeu.camera.fov = fov


## Rue Principale devant le Garage du Coin (cadrage de web_rue_jour : garage + 32, 4,2, −22).
func _plan_rue() -> void:
	var z := Monde.zone("garage1")
	jeu.voiture.placer(Vector3(-56.0, 0, Ville.VOIE), PI * 0.5)
	_camera(Vector3(z.x + 32.0, 4.2, z.z - 22.0), Vector3(z.x, 2.0, z.z - 6.0))


func _plan_garage1_exterieur() -> void:
	var z := Monde.zone("garage1")
	jeu.voiture.placer(Vector3(-84.0, 0, Ville.STATIONNEMENT), PI * 0.5)
	# cadrage web (garage + 14, 2,4, −30) décalé de 6 m vers la rue : à cet endroit, un arbre d'alignement et une
	# voiture garée (absents de la version web) masquent la vue
	_camera(Vector3(z.x + 14.0, 2.6, z.z - 24.0), Vector3(z.x, 2.6, z.z - 8.0), 65.0)


## Cadrage de web_garage_interieur (garage + 10, 1,65, −6 vers garage − 4, 1, +6) ; la voiture du joueur sur le pont.
func _plan_garage1_interieur() -> void:
	var z := Monde.zone("garage1")
	jeu.garage.pont.regler_hauteur(0.0, null)
	jeu.voiture.placer(jeu.garage.pont.global_position, jeu.garage.cap_pont())
	_camera(Vector3(z.x + 10.0, 1.65, z.z - 6.0), Vector3(z.x - 4.0, 1.0, z.z + 6.0))


## Vers le fond de l'atelier : établi, compresseur, étagère, panneaux suspendus.
func _plan_garage1_atelier() -> void:
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	var g: Garage = jeu.garage
	_camera(g.W(2.0, 3.0, 1.7), g.W(-2.0, 19.0, 1.4))


func _plan_garage2_exterieur() -> void:
	var g := Garage.de_zone("garage2")
	jeu.voiture.placer(Vector3(-60.0, 0, -Ville.VOIE), -PI * 0.5)
	_camera(g.W(14.0, -22.0, 3.0), g.W(-2.0, 0.0, 3.2), 65.0)


func _plan_garage2_interieur() -> void:
	var g := Garage.de_zone("garage2")
	_camera(g.W(12.0, 2.0, 2.0), g.W(-8.0, 16.0, 1.0))


func _plan_garage3_exterieur() -> void:
	var g := Garage.de_zone("garage3")
	jeu.voiture.placer(Vector3(30.0, 0, -Ville.VOIE), -PI * 0.5)
	_camera(g.W(-12.0, -20.0, 2.6), g.W(2.0, 0.0, 3.4), 65.0)


func _plan_garage3_interieur() -> void:
	var g := Garage.de_zone("garage3")
	_camera(g.W(-13.0, 2.2, 2.0), g.W(4.0, 10.0, 1.0))


## VUES « ville-haut » de tests/outils-monde.js : [−30, 25, 60] vers [20, 2, 0].
func _plan_ville_haut() -> void:
	jeu.voiture.placer(Vector3(6.0, 0, Ville.VOIE), PI * 0.5)
	_camera(Vector3(-30.0, 25.0, 60.0), Vector3(20.0, 2.0, 0.0))


## VUES « ville-rue » : [3, 2,2, 90] vers [0, 1,5, 20] (Avenue Centrale vers le nord).
func _plan_ville_rue() -> void:
	jeu.voiture.placer(Vector3(-Ville.VOIE, 0, 60.0), PI)
	_camera(Vector3(3.0, 2.2, 90.0), Vector3(0.0, 1.5, 20.0))


func _plan_carrefour() -> void:
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	_camera(Vector3(-22.0, 5.0, 4.0), Vector3(10.0, 1.0, -6.0))


## Toute la ville vue d'en haut (projection orthogonale), nord en haut.
func _plan_vu_du_ciel() -> void:
	jeu.camera.changer_mode("libre")
	jeu.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	jeu.camera.size = 620.0
	jeu.camera.global_position = Vector3(0, 400.0, 0)
	jeu.camera.rotation = Vector3(-PI * 0.5, 0, 0)
	jeu.camera.far = 800.0
	jeu.ciel.environnement.fog_enabled = false


## Vue d'ensemble d'un atelier depuis l'entrée, côté accueil, vers le fond opposé.
func _interieur(id: String) -> void:
	var g := Garage.de_zone(id)
	_camera(g.W(g.hx - 5.8, 1.2, 2.0), g.W(-g.hx * 0.4, g.profondeur * 0.75, 0.9))


## Concession vue de la rue (Avenue Centrale) : parking d'exposition, hall vitré, totem.
func _concession(id: String) -> void:
	var c: Dictionary = Monde.zone(id).concession
	var p := Monde.local_concession(c, 16.0, -14.0)
	_camera(p + Vector3(0, 3.0, 0), Monde.local_concession(c, -4.0, 18.0) + Vector3(0, 2.0, 0), 68.0)


## Réserve au dernier niveau, au fond du Garage du Coin.
func _plan_reserve() -> void:
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	var g: Garage = jeu.garage
	ReserveGarage.poser(g, 3).name = "ReserveCapture"
	_camera(g.W(1.0, g.profondeur - 8.5, 1.7), g.W(3.0, g.profondeur, 1.1))


## Baissé près du pont, vue du joueur : le dessous de la voiture levée.
func _plan_se_baisser() -> void:
	var g: Garage = jeu.garage
	var pont := g.pont
	var v := jeu.voiture
	v.placer(pont.global_position, pont.global_rotation.y)
	jeu.descendre()
	pont.regler_hauteur(PontElevateur.HAUT, v)
	_camera(pont.to_global(Vector3(1.7, Pieton.HAUTEUR_YEUX_BAISSE, 2.9)), pont.to_global(Vector3(0, 1.95, 0.2)), 70.0)


## Un trottoir commerçant du centre : devantures, stores, enseignes, étages différents d'un immeuble à l'autre.
func _plan_commerces() -> void:
	var c := _commerce_du_centre()
	var n: Vector3 = c.n
	var long := Vector3.UP.cross(n)
	_camera(c.pos + n * 7.5 - long * 13.0 + Vector3(0, 1.9, 0), c.pos + long * 4.0 + Vector3(0, 3.4, 0), 68.0)


## Une vitrine de près, vue du trottoir : l'intérieur du commerce est visible à travers la vitre.
func _plan_vitrine() -> void:
	var c := _commerce_du_centre()
	_camera(c.pos + c.n * 4.6 + Vector3.UP.cross(c.n) * 1.2 + Vector3(0, 1.65, 0), c.pos + Vector3(0, 1.9, 0), 70.0)


## Le premier café à moins de 130 m du centre qui donne sur la Rue Principale ou l'Avenue Centrale.
func _commerce_du_centre() -> Dictionary:
	jeu.voiture.placer(Vector3(-84.0, 0, Ville.STATIONNEMENT), PI * 0.5)
	var poses: Array[Dictionary] = jeu.ville.batiments.devantures.poses
	for c in poses:
		if String(c.nom) in Devantures.CAFES and (c.pos as Vector3).length() < 130.0:
			return c
	return poses[0]


## Terrasse occupée d'un café du centre, vue du trottoir.
func _plan_terrasse() -> void:
	_plan_place("terrasse", 4.2, 3.0)


func _plan_abribus() -> void:
	_plan_place("abribus", 5.5, 2.5)


## La place de ce genre la plus proche du centre ; la voiture du joueur est garée dans la rue, à côté.
func _plan_place(genre: String, recul: float, cote: float) -> void:
	var meilleure := {}
	for q in jeu.ville.mobilier.places:
		if q.genre == genre and (meilleure.is_empty() or (q.pos as Vector3).length() < (meilleure.pos as Vector3).length()):
			meilleure = q
	var p: Vector3 = meilleure.pos
	var sur_x := false                # la rue la plus proche est-elle parallèle à x ?
	var vers := Vector3.ZERO
	var dmin := INF
	for r: float in Monde.RZ:
		if absf(p.z - r) < dmin:
			dmin = absf(p.z - r)
			vers = Vector3(0, 0, signf(r - p.z))
			sur_x = true
	for r: float in Monde.RX:
		if absf(p.x - r) < dmin:
			dmin = absf(p.x - r)
			vers = Vector3(signf(r - p.x), 0, 0)
			sur_x = false
	var long := Vector3(1, 0, 0) if sur_x else Vector3(0, 0, 1)
	jeu.voiture.placer(p + vers * (dmin - Ville.STATIONNEMENT) + long * 12.0, PI * 0.5 if sur_x else 0.0)
	_camera(p + vers * recul - long * cote + Vector3(0, 1.6, 0), p + long * 1.2 + Vector3(0, 0.95, 0), 62.0)


## Au comptoir d'un garage, à hauteur des yeux : côté client (là où l'on parle au patron) ou côté patron.
func _plan_accueil(zone: String, cote_client: bool) -> void:
	var q := Monde.zone(zone)
	if q.region != "centre":
		await Regions.instance.preparer_autour(q.x, q.z, true)
	var g := Garage.de_zone(zone)
	jeu.descendre()
	var c := g.comptoir.global_position
	var vers := (g.place_client - c) * Vector3(1, 0, 1)
	jeu.pieton.placer(Vector3(c.x, 0, c.z) + vers.normalized() * (1.25 if cote_client else -1.25), 0.0)
	jeu.pieton.regarder(c + Vector3(0, 0.05, 0))
	jeu.camera.changer_mode("pieton")
	await get_tree().process_frame


## Bureau de vente d'une concession, vu de l'entrée du hall.
func _plan_bureau_vente() -> void:
	var cm: Concession = jeu.ville.find_children("*", "Concession", true, false)[0]
	jeu.descendre()
	var p: Vector2 = cm.plan.porte
	jeu.pieton.placer(cm.to_global(Vector3(p.x + 0.9, 0, p.y + 1.6)), 0.0)
	jeu.pieton.regarder(cm.to_global(Vector3(p.x + 4.3, 0.9, p.y + 1.5)))
	jeu.camera.changer_mode("pieton")
	await get_tree().process_frame


## Façade vitrée d'un lieu, vue du trottoir (7,5 m) ou de la porte (1,6 m), à pied.
func _plan_hall(id: String, recul: float) -> void:
	var q := Monde.zone(id)
	var e := Vector3(q.entree.x, 0, q.entree.y)
	var n := Vector3(-q.n.x, 0, -q.n.y)
	jeu.descendre()
	if q.region != "centre":
		await Regions.instance.preparer_autour(q.x, q.z, true)
	jeu.pieton.placer(e + n * recul + Vector3.UP.cross(n) * (recul * 0.3), 0.0)
	jeu.pieton.regarder(e - n * 2.5 + Vector3(0, 1.45, 0))
	jeu.camera.changer_mode("pieton")
	await get_tree().process_frame
