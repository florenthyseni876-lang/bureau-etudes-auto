class_name EquipementsAutoroute
extends RefCounted
## Équipements hors des régions (js/45ra, js/45k) : aire de repos du Vallon (A2), péage de l'A1 (facultatif : la RN4 est
## gratuite), concession sportive au bord de la RN4.

const ZONES: Array[Dictionary] = [
	{"id": "station_aire", "nom": "Station de l'aire du Vallon", "court": "Station Aire A2", "type": "station", "x": 490.0, "z": 527.0, "w": 18.0, "d": 10.0, "cote": "N", "H": 4.2, "mur": 0xe6e6e0, "toit": 0x3a3f46, "enseigne": 0x1a6a9a, "texte": 0xffffff, "region": "route"},
]
## Terrains où l'on ne plante pas d'arbres au bord des routes.
const RESERVES: Array[Rect2] = [Rect2(370, 360, 245, 190), Rect2(-45, 515, 90, 90), Rect2(-146, 770, 50, 56)]
const PEAGE_Z := 560.0


static func enregistrer(regions: Regions) -> void:
	regions.ajouter_unite("aire-a2", Rect2(370, 380, 240, 165), func(u: Dictionary) -> void: await _aire(u, regions))
	regions.ajouter_unite("peage-a1", Rect2(-40, PEAGE_Z - 40.0, 80, 80), func(u: Dictionary) -> void: await _peage(u))
	regions.ajouter_unite("concession-sport", Rect2(-138, 776, 33, 44), func(u: Dictionary) -> void: await _concession(u, "concess_sp"))


static func _concession(u: Dictionary, id: String) -> void:
	var c := Concession.new()
	c.zone_id = id
	c.progressif = true
	c.name = "Concession_" + id
	(u.racine as Node3D).add_child(c)
	if not c.construit:
		await c.fini
		if Regions.ferme():
			return


static func _peage(u: Dictionary) -> void:
	var p := Peage.new()
	p.name = "Peage"
	p.position = Vector3(0, 0, PEAGE_Z)
	(u.racine as Node3D).add_child(p)
	await Regions.instance.tranche()


static func _aire(u: Dictionary, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var rng := RandomNumberGenerator.new()
	rng.seed = 7050
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, 7050)
	# bretelles d'entrée et de sortie, parkings
	for pts: Array in [[Vector2(383, 441.2), Vector2(402, 450), Vector2(424, 464)], [Vector2(556, 464), Vector2(578, 450), Vector2(597, 441.2)],
			[Vector2(540, 419), Vector2(520, 408)], [Vector2(440, 408), Vector2(423, 419)]]:
		var ch := Chemin.new(PackedVector2Array(pts))
		m.ruban(ch, [[-3.4, 3.4, 0.03, RouteMaillage.ASPHALTE]], 0.0, ch.longueur, 5.0)
	for r: Rect2 in [Rect2(420, 462, 140, 43), Rect2(440, 388, 80, 22)]:
		m.dalle(r, 0.025, Color(0.15, 0.15, 0.155, 1.0))
		var x := r.position.x + 5.0
		while x < r.end.x - 3.0:
			m.dalle(Rect2(x - 0.06, r.position.y + (12.0 if r.size.y > 30.0 else 0.7), 0.12, 5.0), 0.035, RouteMaillage.BLANC)
			if r.size.y > 30.0 and x > 446.0 and x < 530.0 and absi(hash(roundi(x))) % 5 < 2:
				dec.voiture_garee(x + 1.6, r.position.y + 14.5, (0.0 if absi(hash(roundi(x * 3.0))) % 3 else PI) + 0.02)
			x += 3.2
	# places des camions, au fond, et flèches du sens de circulation
	for i in 15:
		m.dalle(Rect2(434.0 + i * 5.0, 486.5, 0.14, 15.5), 0.035, RouteMaillage.BLANC)
	m.dalle(Rect2(434.0, 501.9, 70.14, 0.14), 0.035, RouteMaillage.BLANC)
	for x: float in [444.0, 480.0, 516.0, 546.0]:
		m.dalle(Rect2(x, 467.9, 3.0, 0.18), 0.035, RouteMaillage.BLANC)
		for k in 5:
			m.dalle(Rect2(x + 3.0 + k * 0.24, 467.99 - (0.5 - k * 0.1), 0.24, 1.0 - k * 0.2), 0.035, RouteMaillage.BLANC)
	# îlots plantés entre les voitures et les camions, deux semi-remorques en pause, haies autour de l'aire
	for i in 3:
		var r := Rect2(449.0 + i * 27.0, 481.4, 20.0, 2.6)
		m.dalle(r, 0.13, RouteMaillage.HERBE)
		for q: Rect2 in [Rect2(r.position - Vector2(0.15, 0.15), Vector2(r.size.x + 0.3, 0.15)), Rect2(r.position.x - 0.15, r.end.y, r.size.x + 0.3, 0.15), Rect2(r.position - Vector2(0.15, 0), Vector2(0.15, r.size.y)), Rect2(r.end.x, r.position.y, 0.15, r.size.y)]:
			dec.uni(Vector3(q.get_center().x, 0.08, q.get_center().y), Vector3(q.size.x, 0.18, q.size.y), Color("b9b5aa"))
		for k in 3:
			dec.arbre(r.position.x + 3.0 + k * 7.0, r.get_center().y, 0.7 + (k % 2) * 0.1, false, true, Arbres.Essence.TILLEUL)
		for k in 4:
			dec.buisson(r.position.x + 1.2 + k * 5.9, r.get_center().y, 0.9, 0.7)
	for c: Array in [[491.7, "frigo", "2f5f86", "e6e6e2"], [501.7, "frigo", "a8352a", "c9cdd0"]]:
		dec.camion_gare(Vector3(c[0], 0.0, 491.6), PI, c[1], Color(c[2]), Color(c[3]))
	var bocage := Bocage.new(dec, 7051)
	bocage.essences = [Arbres.Essence.TILLEUL, Arbres.Essence.TILLEUL]
	for c: Array in [[Vector2(416, 510.5), Vector2(480, 510.5)], [Vector2(503, 510.5), Vector2(568, 510.5)], [Vector2(440, 383.5), Vector2(456, 383.5)], [Vector2(508, 383.5), Vector2(524, 383.5)], [Vector2(404, 544), Vector2(566, 544)]]:
		bocage.haie(c[0], c[1], 2.6, 1.8)
	bocage.bois(Vector2(596, 520), Vector2(13, 17), 5.5, 10)
	bocage.terminer(racine, 620.0)
	if not await regions.tranche():
		return
	for i in 4:
		var p := Vector3(462.0 + i * 12.0, 0, 380.4)
		dec.uni(p + Vector3(0, 0.76, 0), Vector3(2.2, 0.08, 0.8), Color("8a6a44"))
		for s: float in [-0.75, 0.75]:
			dec.uni(p + Vector3(0, 0.45, s), Vector3(2.2, 0.07, 0.32), Color("8a6a44"))
			dec.uni(p + Vector3(s, 0.38, 0), Vector3(0.1, 0.76, 1.3), Color("6a4e34"))
		dec.collision(p + Vector3(0, 0.5, 0), Vector3(2.4, 1, 2))
	for i in 8:
		dec.arbre(445.0 + i * 10.0 + rng.randf() * 3.0, 371.0 + rng.randf() * 5.0, 1.0 + rng.randf() * 0.4)
	for x: float in [424.0, 452.0, 520.0, 555.0]:
		dec.arbre(x, 538.0 + rng.randf() * 4.0, 1.0 + rng.randf() * 0.4)
	dec.batiments.batiment({"x": 430.0, "z": 527.0, "w": 22.0, "d": 12.0, "H": 4.6, "devant": "N", "style": Batiments.ENDUIT, "teinte": Color(0.85, 0.8, 0.72), "boutique": true,
		"toit": "plat", "couleur_porte": Color("2a4a6a")})
	dec.batiments.batiment({"x": 545.0, "z": 527.0, "w": 10.0, "d": 8.0, "H": 3.6, "devant": "N", "style": Batiments.ENDUIT, "teinte": Color(0.78, 0.77, 0.74),
		"toit": "plat", "couleur_porte": Color("5a6a7a")})
	dec.collision(Vector3(430, 2, 527), Vector3(22, 4, 12))
	dec.collision(Vector3(545, 2, 527), Vector3(10, 4, 8))
	for e: Array in [["LE RELAIS", "Restaurant", Vector3(430, 3.9, 520.7), 6.0, "8a3a2a"], ["TOILETTES", "", Vector3(545, 3.1, 522.7), 3.4, "3a5a7a"]]:
		var en := Enseigne.creer(racine, e[0], e[1], Color(e[4]), Color.WHITE, e[3], e[3] * 0.2, true, 160.0)
		en.position = e[2]
		en.rotation.y = PI
	# totem visible de l'autoroute, dans les deux sens
	Outils3D.cylindre(dec.fixe, 0.32, 12.0, Vector3(410, 6, 470), Outils3D.materiau(Color("7a7f86"), 0.5, 0.5), 10)
	dec.collision(Vector3(410, 3, 470), Vector3(0.8, 6, 0.8))
	for s: float in [-1.0, 1.0]:
		var en := Enseigne.creer(racine, "AIRE DU VALLON", "Station · Restaurant", Color("1d3f7a"), Color.WHITE, 5.0, 2.4, true, 320.0)
		en.position = Vector3(410.0 + s * 0.4, 11, 470)
		en.rotation.y = s * PI * 0.5
	var x := 430.0
	while x < 560.0:
		dec.lampadaire(Vector2(x, 508), Vector2(0, -1))
		x += 28.0
	if not await regions.tranche():
		return
	await dec.station(Monde.zone("station_aire"))
	m.piste_de_station(Monde.zone("station_aire"), regions.reseau, [], [])
	if not await regions.tranche():
		return
	m.terminer(racine, Regions.VUE)
	await dec.terminer()
