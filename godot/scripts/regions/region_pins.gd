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
	dec.feuillus = [Arbres.Essence.PIN, Arbres.Essence.PIN, Arbres.Essence.PIN, Arbres.Essence.TILLEUL, Arbres.Essence.BOULEAU]
	dec.conifere = Arbres.Essence.PIN
	for e in _rues:
		m.surface(e)
		dec.lampadaires_troncon(e, 16.0)
		if not await regions.tranche():
			return
	for id: String in regions.reseau.noeuds:
		var n: Dictionary = regions.reseau.noeuds[id]
		if id.begins_with("bl_") and (n.troncons as Array).size() >= 3:
			m.placette(n)
	if not await regions.tranche():
		return
	ParkingPins.bords(m, dec, rng)
	if not await regions.tranche():
		return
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
				var devant := ("N" if sd > 0 else "S") if horizontal else ("E" if sd > 0 else "W")    # la façade regarde la rue
				# Avenue des Pins et face au centre commercial : commerces au pied de petits immeubles
				if _maison(dec, rng, regions, places, q.x, q.y, devant, String(e.id) in ["BL_Av1", "BL_R1c"]):
					n_maisons += 1
			s += 17.5
			if not await regions.tranche():
				return
		if not await regions.tranche():
			return
	for b: Array in [["BL_Av0", 0.35, 1.0, "banc"], ["BL_Av0", 0.6, -1.0, "abribus"], ["BL_Av1", 0.25, -1.0, "banc"], ["BL_Av1", 0.5, 1.0, "abribus"], ["BL_Av1", 0.7, -1.0, "banc"],
			["BL_R1b", 0.5, 1.0, "banc"], ["BL_R1c", 0.35, 1.0, "abribus"], ["BL_R2b", 0.5, -1.0, "abribus"], ["BL_R0c", 0.6, 1.0, "banc"], ["BL_R0a", 0.5, 1.0, "abribus"]]:
		var eb := regions.reseau.troncon_id(b[0])
		dec.mobilier_rue(eb, float(eb.longueur) * float(b[1]), b[2], b[3])
	if not await regions.tranche():
		return
	await _verdure(dec, rng, regions, places)
	if Regions.ferme():
		return
	await _bocage(racine, dec, regions, places)
	if Regions.ferme():
		return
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
					if Regions.ferme():
						return
			"station":
				await dec.station(q)
			_:
				if q.id == "cc_pins":
					# des boutiques de plain-pied sous un bardage sans fenêtres, pas un immeuble d'habitation
					await dec.facade_lieu(q, {"boutique": true, "style": Batiments.BETON, "commerces": "pins", "H": float(q.H)})
					if Regions.ferme():
						return
					ParkingPins.portail(dec, q)
					continue
				await dec.facade_lieu(q, {"boutique": q.type == "magasin", "toit": "pans" if q.type == "logement" else "plat",
					"H": float(q.H)})
		if not await regions.tranche():
			return
	for q in Monde.zones():
		if q.region == "banlieue" and q.has("concession"):
			var c := Concession.new()
			c.zone_id = q.id
			c.progressif = true
			c.name = "Concession_" + String(q.id)
			racine.add_child(c)
			if not c.construit:
				await c.fini
				if Regions.ferme():
					return
			if not await regions.tranche():
				return
	# enseigne géante du centre commercial sur mât
	Outils3D.cylindre(dec.fixe, 0.45, 18.0, Vector3(150, 9, 1456), Outils3D.materiau(Color(0.48, 0.5, 0.53), 0.5, 0.6), 10)
	for k in 2:
		var en := Enseigne.creer(racine, "LES PINS", "Centre commercial", Color("c02a2a"), Color.WHITE, 7.0, 3.2, true, 400.0)
		en.position = Vector3(150, 17.0, 1456.0 + (-0.55 if k == 0 else 0.55))
		en.rotation.y = PI if k == 0 else 0.0
	dec.collision(Vector3(150, 9, 1456), Vector3(1, 18, 1))
	if not await regions.tranche():
		return
	for q in Monde.zones():
		if q.region == "banlieue" and q.type == "garage":
			m.cour_de_garage(q, regions.reseau, Cachant.volumes_de(racine), dec.pieds())
		elif q.region == "banlieue" and q.type == "station":
			m.piste_de_station(q, regions.reseau, Cachant.volumes_de(racine), dec.pieds())
	await ParkingPins.amenager(m, dec, regions)
	if Regions.ferme():
		return
	BordsHabites.pelouses_des_pins(m, dec)
	if not await regions.tranche():
		return
	m.terminer(racine, Regions.VUE)
	if not await regions.tranche():
		return
	await dec.terminer()
	if Regions.ferme():
		return
	u.maisons = n_maisons


static func _maison(dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions, places: Array[Rect2], x: float, z: float, devant: String, commerce: bool = false) -> bool:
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
	# la maison entière et son jardinet hors des rues (celle de devant et celles des carrefours)
	if not regions.reseau.plus_proche(x, z, maxf(w, d) * 0.5 + 2.5).is_empty():
		return false
	var etages := 1 + (1 if rng.randf() < 0.4 else 0)
	var teintes: Array[int] = [0xf0e2c4, 0xe8cfa8, 0xf2d8d0, 0xd8e4ec, 0xdde8d0]
	if commerce:
		var en_z := devant in ["N", "S"]
		dec.commerce({"x": x, "z": z, "w": w, "d": d, "H": 7.6 + (3.1 if etages > 1 else 0.0), "devant": devant, "style": Batiments.ENDUIT,
			"teinte": Monde.couleur(teintes[rng.randi() % teintes.size()]), "toit": "pans", "teinte_toit": Monde.couleur([0xd07a5a, 0xb8705a, 0x8a8a90][rng.randi() % 3])},
			"pins", 17.0 - 6.1 - (d if en_z else w) * 0.5)
		places.append(r)
		return true
	dec.batiments.batiment({"x": x, "z": z, "w": w, "d": d, "H": etages * 3.0 + 0.8, "devant": devant, "style": Batiments.ENDUIT,
		"teinte": Monde.couleur(teintes[rng.randi() % teintes.size()]), "toit": "pans", "teinte_toit": Monde.couleur([0xd07a5a, 0xb8705a, 0x8a8a90][rng.randi() % 3]),
		"couleur_porte": Monde.couleur([0x6a4a34, 0x2a4a6a, 0x7a2a2a, 0x3a5a4a][rng.randi() % 4])})
	dec.collision(Vector3(x, 3.0, z), Vector3(w, 6.0, d))
	if rng.randf() < 0.6:
		var fa := Batiments._normale(devant)
		var pf := Vector3(x, 0, z) + fa * ((d if absf(fa.z) > 0.5 else w) * 0.5)
		dec.applique(pf + Vector3(fa.z, 0, -fa.x) * 0.95, fa)
	places.append(r)
	var f := Batiments._normale(devant)
	_jardin(dec, rng, x, z, w if absf(f.z) > 0.5 else d, d if absf(f.z) > 0.5 else w, f)
	if rng.randf() < 0.8:
		var tx := x + (rng.randf() - 0.5) * 6.0 - f.x * 8.0
		var tz := z + (rng.randf() - 0.5) * 6.0 - f.z * 8.0
		if regions.reseau.plus_proche(tx, tz, 8.0).is_empty():
			dec.arbre(tx, tz, 0.8 + rng.randf() * 0.5)
	return true


## Parcelle d'un pavillon : allée d'enrobé jusqu'à la rue, muret ou haie de clôture côté rue, haies entre voisins et au
## fond du jardin. `large` : façade, `prof` : profondeur de la maison, f : direction de la rue.
static func _jardin(dec: DecorRegion, rng: RandomNumberGenerator, x: float, z: float, large: float, prof: float, f: Vector3) -> void:
	var c := Vector3(x, 0, z)
	var g := Vector3(-f.z, 0, f.x)                 # le long de la rue
	var x_large := absf(g.x) > 0.5
	var rue := 17.0 - 6.4                          # du centre de la maison au bord du trottoir
	var t := func(le_long: float, vers_rue: float, h: float) -> Vector3:
		return Vector3(le_long, h, vers_rue) if x_large else Vector3(vers_rue, h, le_long)
	var cote := 1.0 if rng.randf() < 0.5 else -1.0
	var allee := cote * (large * 0.5 + 1.7)
	dec.batiments.uni(c + g * allee + f * (rue * 0.5) + Vector3(0, 0.03, 0), t.call(2.8, rue, 0.04), Color(0.46, 0.45, 0.44))
	if rng.randf() < 0.3:
		var pv := c + g * allee + f * (prof * 0.5 + 0.6)
		dec.voiture_garee(pv.x, pv.z, atan2(f.x, f.z) + (PI if rng.randf() < 0.5 else 0.0))
	# clôture côté rue, ouverte devant l'allée et le portillon
	var bord := f * (rue - 0.3)
	var teinte := Color(0.86, 0.83, 0.76)
	var h := 1.0
	var ep := 0.6
	if rng.randf() < 0.45:
		h = 0.8
		ep = 0.22
	var demi := 8.4                                # demi-parcelle (un pavillon tous les 17,5 m)
	var a0 := allee - 1.7
	var a1 := allee + 1.7
	for seg: Vector2 in [Vector2(-demi, minf(a0, -0.7)), Vector2(maxf(a1, 0.7), demi), Vector2(a1, -0.7), Vector2(0.7, a0)]:
		if seg.y - seg.x > 0.5 and ep > 0.5:
			var milieu := c + bord
			dec.haie(_plan(milieu + g * seg.x), _plan(milieu + g * seg.y), h, ep)
		elif seg.y - seg.x > 0.5:
			dec.batiments.uni(c + bord + g * ((seg.x + seg.y) * 0.5) + Vector3(0, h * 0.5, 0), t.call(seg.y - seg.x, ep, h), teinte)
	# haies mitoyennes et fond de jardin
	var fond := prof * 0.5 + 9.0
	var vert := Color(0.27, 0.42, 0.17) * rng.randf_range(0.85, 1.15)
	dec.haie(_plan(c - g * demi + f * rue), _plan(c - g * demi - f * fond), 1.4, 0.6, 0.0, vert)
	dec.haie(_plan(c - f * fond - g * demi), _plan(c - f * fond + g * demi), 1.6, 0.7, 0.0, vert)


static func _plan(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## Ce qui ferme la vue derrière les jardins et autour du lotissement : haies, rideaux d'arbres, petits bois.
static func _bocage(racine: Node3D, dec: DecorRegion, regions: Regions, places: Array[Rect2]) -> void:
	var b := Bocage.new(dec, 7012)
	b.essences = [Arbres.Essence.PIN, Arbres.Essence.PIN]
	var libre := func(q: Rect2) -> bool:
		if q.intersects(PARKING.grow(14.0)) or places.any(func(r: Rect2) -> bool: return r.grow(3.5).intersects(q)):
			return false
		for p: Vector2 in [q.position, q.end, Vector2(q.position.x, q.end.y), Vector2(q.end.x, q.position.y)]:
			if _dans_lieu(p.x, p.y) or not regions.reseau.plus_proche(p.x, p.y, 13.0).is_empty():
				return false
		return true
	var xs: Array[float] = [-343.0, -258.0, -85.0, 85.0, 258.0, 343.0]
	var zs: Array[float] = [1097.0, 1168.0, 1350.0, 1530.0, 1712.0, 1784.0]
	for i in xs.size():
		for j in zs.size():
			if i < xs.size() - 1:
				b.limite(Vector2(xs[i] + 3.0, zs[j]), Vector2(xs[i + 1] - 3.0, zs[j]), libre, 0.9)
			if j < zs.size() - 1:
				b.limite(Vector2(xs[i], zs[j] + 3.0), Vector2(xs[i], zs[j + 1] - 3.0), libre, 0.9)
			if not await regions.tranche():
				return
	for c: Vector2 in [Vector2(-300, 1130), Vector2(300, 1135), Vector2(130, 1132), Vector2(-300, 1750), Vector2(290, 1748), Vector2(-120, 1748)]:
		if libre.call(Rect2(c, Vector2.ZERO).grow(21.0)):
			b.bois(c, Vector2(19, 14), 5.0, 12)
	b.terminer(racine, 620.0)


## Arbres d'alignement au bord des trottoirs, puis bosquets au cœur des îlots.
static func _verdure(dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions, places: Array[Rect2]) -> void:
	for e in _rues:
		var ch: Chemin = e.chemin
		var s: float = float(e.coupe_a) + 6.0
		while s < float(e.longueur) - float(e.coupe_b) - 6.0:
			for sd: float in [-1.0, 1.0]:
				var q := ch.pos(s, sd * 7.5)
				if not _dans_lieu(q.x, q.y) and not PARKING.grow(3.0).has_point(q) and regions.reseau.plus_proche(q.x, q.y, 0.8).is_empty() and rng.randf() < 0.85:
					dec.arbre(q.x, q.y, 0.75 + rng.randf() * 0.25)
			s += 17.5
			if not await regions.tranche():
				return
	for k in 170:
		var p := Vector2(rng.randf_range(BOITE.position.x + 10.0, BOITE.end.x - 10.0), rng.randf_range(1130.0, BOITE.end.y - 10.0))
		var gene := _dans_lieu(p.x, p.y) or PARKING.grow(6.0).has_point(p) or not regions.reseau.plus_proche(p.x, p.y, 27.0).is_empty()
		for r in places:
			gene = gene or r.grow(3.0).has_point(p)
		if not gene:
			dec.arbre(p.x, p.y, 0.9 + rng.randf() * 0.7, rng.randf() < 0.3)
		if k % 8 == 7:
			if not await regions.tranche():
				return
