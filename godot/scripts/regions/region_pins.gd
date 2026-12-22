class_name RegionPins
extends RefCounted
## Région Les Pins (js/45r2 : banlieue pavillonnaire et centre commercial, au sud) : entrée par l'échangeur Les Pins
## (A1, z = 1050) puis l'Avenue des Pins ; quadrillage de rues (50 km/h) bordées de pavillons avec haies et arbres,
## centre commercial et son parking, magasin de pièces, station-service, garage à vendre, concessions (js/45k).

const BOITE := Rect2(-350.0, 1090.0, 700.0, 700.0)   ## js/45r2 : BOX [−350, 1090, 350, 1790]
const XS: Array[float] = [-170.0, 0.0, 170.0]
const ZS: Array[float] = [1260.0, 1440.0, 1620.0]
const PARKING := Rect2(18.0, 1338.0, 140.0, 90.0)    ## js/45r2 : PK [18, 1338, 158, 1428]

## js/45r2 : ZONES (mêmes valeurs).
const ZONES: Array[Dictionary] = [
	{"id": "garage8", "nom": "Garage des Pins", "court": "Garage des Pins", "type": "garage", "x": -250.0, "z": 1475.0, "w": 26.0, "d": 20.0, "cote": "N", "H": 5.6, "mur": 0xc9c0b0, "toit": 0x6a4a2a, "enseigne": 0x2f8a4a, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0x70746e, "immo": true, "region": "banlieue"},
	{"id": "pieces3", "nom": "Pièces Auto Discount", "court": "Pièces Discount", "type": "magasin", "x": 30.0, "z": 1300.0, "w": 22.0, "d": 14.0, "cote": "S", "H": 5.5, "mur": 0xe3d9b0, "toit": 0x8a3030, "enseigne": 0xf0c020, "texte": 0x1a1a1a, "region": "banlieue"},
	{"id": "station_pins", "nom": "Station des Pins", "court": "Station des Pins", "type": "station", "x": -40.0, "z": 1292.0, "w": 16.0, "d": 10.0, "cote": "N", "H": 4.2, "mur": 0xe6e6e0, "toit": 0x3a3f46, "enseigne": 0x1a6a9a, "texte": 0xffffff, "region": "banlieue"},
	{"id": "cc_pins", "nom": "Centre commercial des Pins", "court": "Centre commercial", "type": "magasin", "x": 105.0, "z": 1295.0, "w": 80.0, "d": 34.0, "cote": "S", "H": 8.0, "mur": 0xdcd6c8, "toit": 0x4a4f5a, "enseigne": 0xc02a2a, "texte": 0xffffff, "region": "banlieue"},
	{"id": "loge5", "nom": "Pavillon des Pins", "court": "Pavillon des Pins", "type": "logement", "x": -40.0, "z": 1475.0, "w": 14.0, "d": 11.0, "cote": "N", "H": 6.0, "mur": 0xf0e6d0, "toit": 0x9a5a3a, "enseigne": 0x2f7a5a, "texte": 0xffffff, "immo": true, "region": "banlieue"},
	{"id": "loge6", "nom": "Maison du lotissement", "court": "Maison lotissement", "type": "logement", "x": 60.0, "z": 1478.0, "w": 14.0, "d": 11.0, "cote": "N", "H": 6.5, "mur": 0xe9d8b8, "toit": 0x8a4a3a, "enseigne": 0x3a5a7a, "texte": 0xffffff, "immo": true, "region": "banlieue"},
]

static var _rues: Array[Dictionary] = []


static func _nid(i: int, j: int) -> String:
	return "bl_%d_%d" % [i, j]


## Rues de la région (js/45r2 : grille 3 × 3 autour de l'Avenue des Pins).
static func routes(r: Reseau) -> void:
	_rues.clear()
	for i in XS.size():
		for j in ZS.size():
			r.noeud(_nid(i, j), XS[i], ZS[j])
	for j in 3:
		r.noeud("bl_wW%d" % j, -330, ZS[j], "bout")
		r.noeud("bl_eE%d" % j, 330, ZS[j], "bout")
	r.noeud("bl_s", 0, 1780, "bout")
	var E := func(id: String, a: String, b: String, nom: String) -> void:
		_rues.append(r.troncon(id, a, b, {"classe": "rue", "nom": nom}))
	E.call("BL_Av0", Reseau.id_branche("B", "S"), _nid(1, 0), "Avenue des Pins")
	E.call("BL_Av1", _nid(1, 0), _nid(1, 1), "Avenue des Pins")
	E.call("BL_Av2", _nid(1, 1), _nid(1, 2), "Avenue des Pins")
	E.call("BL_Av3", _nid(1, 2), "bl_s", "Avenue des Pins")
	var noms := ["Rue des Tilleuls", "Boulevard du Centre commercial", "Rue des Lilas"]
	for j in 3:
		E.call("BL_R%da" % j, "bl_wW%d" % j, _nid(0, j), noms[j])
		E.call("BL_R%db" % j, _nid(0, j), _nid(1, j), noms[j])
		E.call("BL_R%dc" % j, _nid(1, j), _nid(2, j), noms[j])
		E.call("BL_R%dd" % j, _nid(2, j), "bl_eE%d" % j, noms[j])
	for i: int in [0, 2]:
		var nom := "Rue des Acacias" if i else "Rue des Érables"
		E.call("BL_N%da" % i, _nid(i, 0), _nid(i, 1), nom)
		E.call("BL_N%db" % i, _nid(i, 1), _nid(i, 2), nom)


static func enregistrer(regions: Regions) -> void:
	regions.ajouter_region({"id": "banlieue", "nom": "Les Pins", "court": "Les Pins", "boite": BOITE, "limite": 50,
		"construire": func(u: Dictionary) -> void: await construire(u, regions)})


static func _dans_lieu(x: float, z: float) -> bool:
	for q in Monde.zones():
		if q.region == "banlieue" and absf(x - float(q.x)) < float(q.w) * 0.5 + 12.0 and absf(z - float(q.z)) < float(q.d) * 0.5 + 14.0:
			return true
	return false


## Construction de la région, par tranches (js/45r2 : build).
static func construire(u: Dictionary, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var rng := RandomNumberGenerator.new()
	rng.seed = 7002
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, 7002)
	for e in _rues:
		m.surface(e)
		dec.lampadaires_troncon(e, 40.0)
		await regions.tranche()
	for id: String in regions.reseau.noeuds:
		var n: Dictionary = regions.reseau.noeuds[id]
		if id.begins_with("bl_") and (n.troncons as Array).size() >= 3:
			m.placette(n)
	await regions.tranche()
	# parking du centre commercial : dalle, places peintes, voitures garées (silhouettes)
	var pk := PARKING
	dec.batiments.uni(Vector3(pk.get_center().x, 0.02, pk.get_center().y), Vector3(pk.size.x, 0.04, pk.size.y), Color(0.38, 0.38, 0.37))
	var x := pk.position.x + 6.0
	while x < pk.end.x - 4.0:
		for z: float in [pk.position.y + 3.0, pk.end.y - 3.0]:
			dec.batiments.uni(Vector3(x, 0.045, z), Vector3(0.12, 0.01, 4.8), Color(0.9, 0.9, 0.86))
		x += 3.0
	var teintes: Array[int] = [0xb03030, 0x2a4a8a, 0xe0e0e0, 0x202428, 0x3a7a4a]
	for k in 14:
		var cx := pk.position.x + 10.0 + rng.randf() * (pk.size.x - 20.0)
		var cz := pk.position.y + 3.0 if rng.randf() < 0.5 else pk.end.y - 3.0
		dec.batiments.uni(Vector3(cx, 0.55, cz), Vector3(1.7, 0.75, 4.0), Monde.couleur(teintes[k % 5]))
		dec.batiments.uni(Vector3(cx, 1.15, cz - 0.2), Vector3(1.5, 0.5, 2.2), Color(0.12, 0.15, 0.18))
		dec.collision(Vector3(cx, 0.75, cz), Vector3(1.9, 1.5, 4.2))
	await regions.tranche()
	# pavillons le long des rues : deux files par rue, recul de 17 m (js/45r2 : house)
	var places: Array[Rect2] = []
	var n_maisons := 0
	for e in _rues:
		var ch: Chemin = e.chemin
		var horizontal := absf(float(e.b.z) - float(e.a.z)) < 1.0
		var s: float = float(e.coupe_a) + 9.0
		while s < float(e.longueur) - float(e.coupe_b) - 9.0:
			for sd: float in [-1.0, 1.0]:
				var q := ch.pos(s, sd * 17.0)
				var devant := ("N" if sd > 0 else "S") if horizontal else ("W" if sd > 0 else "E")
				if _maison(dec, rng, regions, places, q.x, q.y, devant):
					n_maisons += 1
			s += 17.5
			await regions.tranche()
		await regions.tranche()
	# lieux
	for q in Monde.zones():
		if q.region != "banlieue" or q.has("concession"):
			continue
		match String(q.type):
			"garage":
				var g := Garage.new()
				g.zone_id = q.id
				g.progressif = true
				g.name = "Garage_" + String(q.id)
				racine.add_child(g)
				if not g.construit:
					await g.fini
			"station":
				dec.station(q)
			_:
				dec.facade_lieu(q, {"boutique": q.type == "magasin" and q.id != "cc_pins", "toit": "pans" if q.type == "logement" else "plat",
					"H": float(q.H)})
		await regions.tranche()
	for q in Monde.zones():
		if q.region == "banlieue" and q.has("concession"):
			var c := Concession.new()
			c.zone_id = q.id
			c.progressif = true
			c.name = "Concession_" + String(q.id)
			racine.add_child(c)
			if not c.construit:
				await c.fini
			await regions.tranche()
	# enseigne géante du centre commercial sur mât
	Outils3D.cylindre(dec.fixe, 0.45, 18.0, Vector3(150, 9, 1456), Outils3D.materiau(Color(0.48, 0.5, 0.53), 0.5, 0.6), 10)
	for k in 2:
		var en := Enseigne.creer(racine, "LES PINS", "Centre commercial", Color("c02a2a"), Color.WHITE, 7.0, 3.2, true, 400.0)
		en.position = Vector3(150, 17.0, 1456.0 + (-0.55 if k == 0 else 0.55))
		en.rotation.y = PI if k == 0 else 0.0
	dec.collision(Vector3(150, 9, 1456), Vector3(1, 18, 1))
	await regions.tranche()
	m.terminer(racine, Regions.VUE)
	await regions.tranche()
	dec.terminer()
	u.maisons = n_maisons


static func _maison(dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions, places: Array[Rect2], x: float, z: float, devant: String) -> bool:
	var w := 9.0 + rng.randf() * 3.0
	var d := 8.0 + rng.randf() * 2.0
	var r := Rect2(x - w * 0.5, z - d * 0.5, w, d)
	if _dans_lieu(x, z) or Vector2(x, z).distance_to(Vector2(0, 1050)) < 60.0:
		return false
	if r.grow(8.0).intersects(PARKING) and z < 1440.0:
		return false
	for p in places:
		if r.grow(2.0).intersects(p):
			return false
	if not regions.reseau.plus_proche(x, z, 13.0).is_empty():
		return false
	var etages := 1 + (1 if rng.randf() < 0.4 else 0)
	var teintes: Array[int] = [0xf0e2c4, 0xe8cfa8, 0xf2d8d0, 0xd8e4ec, 0xdde8d0]
	dec.batiments.batiment({"x": x, "z": z, "w": w, "d": d, "H": etages * 3.0 + 0.8, "devant": devant, "style": Batiments.ENDUIT,
		"teinte": Monde.couleur(teintes[rng.randi() % teintes.size()]), "toit": "pans", "teinte_toit": Monde.couleur([0xd07a5a, 0xb8705a, 0x8a8a90][rng.randi() % 3]),
		"couleur_porte": Monde.couleur([0x6a4a34, 0x2a4a6a, 0x7a2a2a, 0x3a5a4a][rng.randi() % 4])})
	dec.collision(Vector3(x, 3.0, z), Vector3(w, 6.0, d))
	places.append(r)
	var f := Batiments._normale(devant)
	if rng.randf() < 0.7:
		dec.haie(x - f.z * 3.5 + f.x * (w * 0.5 + 2.0), z + f.x * 3.5 + f.z * (d * 0.5 + 2.0), 5.0, absf(f.z) > 0.5)
	if rng.randf() < 0.8:
		var tx := x + (rng.randf() - 0.5) * 6.0 - f.x * 8.0
		var tz := z + (rng.randf() - 0.5) * 6.0 - f.z * 8.0
		if regions.reseau.plus_proche(tx, tz, 8.0).is_empty():
			dec.arbre(tx, tz, 0.8 + rng.randf() * 0.5)
	return true
