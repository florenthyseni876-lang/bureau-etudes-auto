class_name RegionValcombe
extends RefCounted
## Région Valcombe (js/45r3 : village de campagne, à l'ouest) : entrée par l'échangeur Valcombe (A3, x = −1050) puis la
## D12 ; village de pierre et son église, D45, chemins de terre, champs en damier, fermes, moulin, éoliennes, clôtures.

const BOITE := Rect2(-1750.0, 100.0, 660.0, 660.0)
const VILLAGE := Vector2(-1420.0, 430.0)

## js/45r3 : ZONES (mêmes valeurs).
const ZONES: Array[Dictionary] = [
	{"id": "garage10", "nom": "Garage de Valcombe", "court": "Garage Valcombe", "type": "garage", "x": -1380.0, "z": 470.0, "w": 24.0, "d": 20.0, "cote": "N", "H": 5.4, "mur": 0xc2b8a0, "toit": 0x6a4a3a, "enseigne": 0xb03a2a, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0x70746e, "immo": true, "region": "campagne"},
	{"id": "station_val", "nom": "Station de Valcombe", "court": "Station Valcombe", "type": "station", "x": -1290.0, "z": 398.0, "w": 14.0, "d": 8.0, "cote": "S", "H": 4.2, "mur": 0xe6e6e0, "toit": 0x3a3f46, "enseigne": 0x2f7a3a, "texte": 0xffffff, "region": "campagne"},
	{"id": "casse", "nom": "Casse Auto Valcombe", "court": "Casse Auto", "type": "magasin", "x": -1320.0, "z": 490.0, "w": 20.0, "d": 14.0, "cote": "N", "H": 5.0, "mur": 0xb8b0a0, "toit": 0x6a5a4a, "enseigne": 0xd88a20, "texte": 0xffffff, "region": "campagne"},
	{"id": "loge8", "nom": "Longère de campagne", "court": "Longère", "type": "logement", "x": -1480.0, "z": 395.0, "w": 14.0, "d": 11.0, "cote": "S", "H": 6.0, "mur": 0xd8c8a8, "toit": 0x8a4a3a, "enseigne": 0x3a5a7a, "texte": 0xffffff, "immo": true, "region": "campagne"},
]
## [couleur, type du shader : 0 pré, 0,5 céréales, 1 labour]
const CULTURES: Array = [[0xd8c060, 0.5], [0x6aa040, 0.0], [0x8a6a46, 1.0], [0xc8b050, 0.5], [0x7ab050, 0.0]]

static var _routes: Array[Dictionary] = []


static func routes(r: Reseau) -> void:
	_routes.clear()
	for n: Array in [["va_e", -1330, 430], ["va_c", -1420, 430], ["va_w", -1510, 430], ["va_t1", -1200, 430], ["va_t2", -1420, 230]]:
		r.noeud(n[0], n[1], n[2])
	for n: Array in [["va_we", -1740, 430], ["va_n", -1420, 110], ["va_s", -1420, 750], ["va_t1n", -1200, 230], ["va_t1s", -1200, 640], ["va_t2w", -1640, 230]]:
		r.noeud(n[0], n[1], n[2], "bout")
	for t: Array in [["VA_D12a", Reseau.id_branche("V", "W"), "va_t1", "D12", "dep"], ["VA_D12b", "va_t1", "va_e", "D12", "dep"],
			["VA_Eg1", "va_e", "va_c", "Rue de l'Église", "rue"], ["VA_Eg2", "va_c", "va_w", "Rue de l'Église", "rue"], ["VA_D12c", "va_w", "va_we", "D12", "dep"],
			["VA_D45n", "va_c", "va_t2", "D45", "dep"], ["VA_D45n2", "va_t2", "va_n", "D45", "dep"], ["VA_D45s", "va_c", "va_s", "D45", "dep"],
			["VA_T1n", "va_t1", "va_t1n", "Chemin des Blés", "chemin"], ["VA_T1s", "va_t1", "va_t1s", "Chemin des Blés", "chemin"],
			["VA_T2", "va_t2", "va_t2w", "Chemin du Moulin", "chemin"]]:
		_routes.append(r.troncon(t[0], t[1], t[2], {"classe": t[4], "nom": t[3]}))


static func enregistrer(regions: Regions) -> void:
	regions.ajouter_region({"id": "campagne", "nom": "Valcombe", "court": "Valcombe", "boite": BOITE, "limite": 80, "couleur": Color("a9c477"),
		"construire": func(u: Dictionary) -> void: await construire(u, regions)})


const FERMES: Array[Vector2] = [Vector2(-1250, 180), Vector2(-1560, 650), Vector2(-1240, 610)]


static func _lieu_proche(x: float, z: float, m: float) -> bool:
	return Monde.lieu_de_region_proche("campagne", x, z, m)


static func _route_proche(regions: Regions, x: float, z: float, m: float) -> bool:
	return not regions.reseau.plus_proche(x, z, m).is_empty()


static func construire(u: Dictionary, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var rng := RandomNumberGenerator.new()
	rng.seed = 7003
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, 7003)
	dec.portee_fixe = 600.0
	for e in _routes:
		m.surface(e)
		if e.classe != "chemin":
			dec.lampadaires_troncon(e, 18.0 if e.classe == "rue" else 50.0)
		if not await regions.tranche():
			return
	for id: String in ["va_e", "va_c", "va_w", "va_t1", "va_t2"]:
		m.placette(regions.reseau.noeuds[id])
	await _champs(racine, dec, rng, regions)
	if Regions.ferme():
		return
	await _village(dec, rng, regions)
	if Regions.ferme():
		return
	_eglise(dec, Vector2(-1452, 362))
	if not await regions.tranche():
		return
	for f in FERMES:
		_ferme(dec, f)
		if not await regions.tranche():
			return
	_moulin(dec, racine, regions, Vector2(-1640, 270))
	for p: Vector2 in [Vector2(-1180, 140), Vector2(-1180, 330), Vector2(-1250, 720)]:
		_eolienne(dec, racine, regions, p, rng.randf() * TAU)
	if not await regions.tranche():
		return
	await _clotures(m, regions)
	if Regions.ferme():
		return
	_ligne_electrique(m)
	if not await regions.tranche():
		return
	_vaches(m, dec, rng, regions)
	if not await regions.tranche():
		return
	# arrêt de car et bancs de la rue de l'Église
	var eg := regions.reseau.troncon_id("VA_Eg1")
	dec.mobilier_rue(eg, float(eg.coupe_a) + 5.0, 1.0, "abribus")
	for b: Array in [["VA_Eg1", 0.45, -1.0], ["VA_Eg1", 0.62, 1.0], ["VA_Eg2", 0.3, 1.0], ["VA_Eg2", 0.5, -1.0]]:
		var eb := regions.reseau.troncon_id(b[0])
		dec.mobilier_rue(eb, float(eb.longueur) * float(b[1]), b[2], "banc")
	if not await regions.tranche():
		return
	# bosquets
	var poses := 0
	for k in 500:
		if poses >= 90:
			break
		var x := rng.randf_range(-1740.0, -1100.0)
		var z := rng.randf_range(110.0, 750.0)
		if k % 8 == 0:
			if not await regions.tranche():
				return
		if _route_proche(regions, x, z, 10.0) or _lieu_proche(x, z, 12.0) or (absf(x - VILLAGE.x) < 100.0 and absf(z - VILLAGE.y) < 70.0):
			continue
		dec.arbre(x, z, 0.9 + rng.randf() * 0.6, rng.randf() < 0.2)
		poses += 1
	await dec.lieux("campagne", regions, {"style": Batiments.PIERRE, "toit": "pans"})
	if Regions.ferme():
		return
	# épaves devant la casse, sur deux rangs
	for i in 6:
		var p := Vector3(-1345.0 + (i % 3) * 3.4, 0.0, 506.0 + (i / 3) * 6.0)
		var teinte := Monde.couleur([0x8a5a3a, 0x6a6a70, 0x7a4a4a][i % 3])
		dec.uni(p + Vector3(0, 0.6, 0), Vector3(1.7, 0.7, 4.0), teinte)
		dec.uni(p + Vector3(0, 1.2, -0.2), Vector3(1.45, 0.55, 2.0), teinte.darkened(0.55))
		if i < 3:
			dec.uni(p + Vector3(0.1, 1.85, 0.1), Vector3(1.7, 0.7, 3.8), Monde.couleur([0x3a5a7a, 0x8a8a84, 0x5a6a3a][i]))
		dec.collision(p + Vector3(0, 1, 0), Vector3(1.9, 2, 4.2))
	for e in _routes:
		if e.classe == "dep":
			var s := 0.0
			while s < float(e.longueur):
				await AbordsRoute.border(e, s, minf(s + 260.0, e.longueur), m, dec, racine, regions)
				if Regions.ferme():
					return
				s += 260.0
	for q in Monde.zones():
		if q.region == "campagne" and q.type == "garage":
			m.cour_de_garage(q, regions.reseau, Cachant.volumes_de(racine), dec.pieds())
		elif q.region == "campagne" and q.type == "station":
			m.piste_de_station(q, regions.reseau, Cachant.volumes_de(racine), dec.pieds())
	var places := PlacesValcombe.construire(m, racine)
	if not await regions.tranche():
		return
	m.terminer(racine, Regions.VUE)
	if not await regions.tranche():
		return
	await dec.terminer()
	if Regions.ferme():
		return
	await places.terminer()


## Damier de champs (js/45r3) : jamais sur une route, un lieu ou le village ; une haie sur un côté.
static func _champs(racine: Node3D, dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := 0
	var taille := Vector2(118, 108)
	var x := -1740.0
	while x < -1100.0:
		var z := 110.0
		while z < 750.0:
			var c := Vector2(x + 65.0, z + 60.0)
			z += 120.0
			if absf(c.x - VILLAGE.x) < 95.0 and absf(c.y - VILLAGE.y) < 95.0 or c.x + taille.x * 0.5 > -1096.0:
				continue
			var gene := false
			for a: float in [-0.5, 0.0, 0.5]:
				for b: float in [-0.5, 0.0, 0.5]:
					var p := c + taille * Vector2(a, b)
					gene = gene or _route_proche(regions, p.x, p.y, 5.0) or _lieu_proche(p.x, p.y, 8.0)
			if not await regions.tranche():
				return
			if gene:
				continue
			var culture: Array = CULTURES[k % CULTURES.size()]
			k += 1
			var col := Monde.couleur(culture[0]).srgb_to_linear()
			col.a = culture[1]
			var r := Rect2(c - taille * 0.5, taille)
			if float(culture[1]) > 0.25:
				regions.cultures.append(r)
			st.set_normal(Vector3.UP)
			st.set_color(col)
			for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)]:
				st.add_vertex(Vector3(p.x, 0.012, p.y))
			var t := r.position.x
			while t < r.end.x:
				if rng.randf() < 0.8 and not _route_proche(regions, t, r.position.y - 1.5, 3.0):
					dec.arbre(t, r.position.y - 1.5, 0.6 + rng.randf() * 0.3)
				t += 9.0
			if not await regions.tranche():
				return
		x += 130.0
	# bocage entre les champs
	var bocage := Bocage.new(dec, 7013)
	var maisons := dec.batiments.pleins().duplicate()
	for f in FERMES:          # bâties après les champs
		maisons.append(Rect2(f.x - 24.0, f.y - 14.0, 60.0, 42.0))
	var libre := func(q: Rect2) -> bool:
		if maisons.any(func(b: Rect2) -> bool: return b.grow(2.0).intersects(q)) or regions.batis.any(func(b: Rect2) -> bool: return b.grow(3.0).intersects(q)):
			return false
		if q.intersects(Rect2(VILLAGE, Vector2.ZERO).grow(92.0)):
			return false
		for p: Vector2 in [q.position, q.end, q.get_center(), Vector2(q.position.x, q.end.y), Vector2(q.end.x, q.position.y)]:
			if _route_proche(regions, p.x, p.y, 5.0) or _lieu_proche(p.x, p.y, 9.0):
				return false
		return true
	for i in 5:
		for j in 6:
			var o := Vector2(-1740.0 + i * 130.0, 110.0 + j * 120.0)
			if j < 5:
				bocage.limite(o + Vector2(0, 3), o + Vector2(0, 117), libre)
			bocage.limite(o + Vector2(3, 3.0), o + Vector2(127, 3.0), libre)
			if not await regions.tranche():
				return
	bocage.terminer(racine, 620.0)
	var mi := MeshInstance3D.new()
	mi.name = "Champs"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/regions/champ.gdshader") as Shader
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	racine.add_child(mi)


## Maisons de pierre le long de la rue de l'Église, courettes et murets.
static func _village(dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions) -> void:
	var places: Array[Rect2] = []
	for id: String in ["VA_Eg1", "VA_Eg2"]:
		var e := regions.reseau.troncon_id(id)
		var ch: Chemin = e.chemin
		var s: float = float(e.coupe_a) + 12.0
		while s < float(e.longueur) - float(e.coupe_b) - 10.0:
			for sd: float in [-1.0, 1.0]:
				var w := 10.0 + rng.randf() * 5.0
				var d := 8.0 + rng.randf() * 3.0
				var etages := 1 + rng.randi() % 2
				var q := ch.pos(s, sd * 15.0)
				var r := Rect2(q.x - w * 0.5, q.y - d * 0.5, w, d)
				if _lieu_proche(q.x, q.y, 6.0) or _route_proche(regions, q.x, q.y, 6.0) or absf(q.x - VILLAGE.x) < 16.0 or Monde.gene_un_acces("campagne", r):
					continue
				var libre := true
				for p in places:
					libre = libre and not p.grow(0.8).intersects(r)
				if not libre:
					continue
				places.append(r)
				var devant := "N" if q.y > VILLAGE.y else "S"
				# rue de l'Église : les maisons proches du carrefour sont des commerces
				if absf(q.x - VILLAGE.x) < 62.0 and places.size() % 3 != 0:
					dec.commerce({"x": q.x, "z": q.y, "w": w, "d": d, "H": 7.6, "devant": devant, "style": Batiments.PIERRE,
						"teinte": Color(0.93, 0.89, 0.8) * rng.randf_range(0.88, 1.05), "toit": "pans", "teinte_toit": Monde.couleur([0x8a4a3a, 0x7a5a4a, 0x9a5a40][rng.randi() % 3])},
						"village", 15.0 - 6.1 - d * 0.5)
					continue
				dec.batiments.batiment({"x": q.x, "z": q.y, "w": w, "d": d, "H": etages * 3.0 + 0.6, "devant": devant, "style": Batiments.PIERRE,
					"teinte": Color(0.93, 0.89, 0.8) * rng.randf_range(0.88, 1.05), "toit": "pans", "teinte_toit": Monde.couleur([0x8a4a3a, 0x7a5a4a, 0x9a5a40][rng.randi() % 3]),
					"couleur_porte": Monde.couleur([0x3a5a4a, 0x5a3a2a, 0x3a4a6a][rng.randi() % 3])})
				dec.collision(Vector3(q.x, 3, q.y), Vector3(w, 6, d))
				# muret de la courette, ouvert devant la porte
				var bord := VILLAGE.y + (7.2 if devant == "N" else -7.2)
				for k: float in [-1.0, 1.0]:
					var l := w * 0.5 - 1.2
					dec.uni(Vector3(q.x + k * (1.2 + l * 0.5), 0.4, bord), Vector3(l, 0.8, 0.4), Color(0.72, 0.67, 0.58))
			s += 17.0
			if not await regions.tranche():
				return


static func _eglise(dec: DecorRegion, p: Vector2) -> void:
	var pierre := Color("e6dcc4")
	var ardoise := Color("5f6a76")
	dec.uni(Vector3(p.x, 4.5, p.y), Vector3(10, 9, 22), pierre)
	dec.uni(Vector3(p.x, 11, p.y + 14), Vector3(6, 22, 6), pierre)
	dec.batiments.toit_deux_pans(p.x, p.y, 10, 22, 9.0, false, ardoise.srgb_to_linear() * 1.6, pierre.srgb_to_linear(), 4.5)
	for y: float in [9.0, 16.0, 21.8]:
		dec.uni(Vector3(p.x, y, p.y + 14), Vector3(6.4, 0.35, 6.4), pierre.darkened(0.15))
	# contreforts et vitraux de la nef, abat-son et horloge du clocher, porche
	for k in 5:
		var z := p.y - 9.0 + k * 4.5
		for s: float in [-1.0, 1.0]:
			dec.uni(Vector3(p.x + s * 5.4, 3.4, z), Vector3(0.9, 6.8, 0.8), pierre.darkened(0.08))
			if k < 4:
				dec.uni(Vector3(p.x + s * 5.03, 5.0, z + 2.25), Vector3(0.1, 3.6, 1.1), Color(0.16, 0.22, 0.36))
	for s: float in [-1.0, 1.0]:
		dec.uni(Vector3(p.x + s * 3.03, 18.8, p.y + 14), Vector3(0.1, 3.4, 1.8), Color(0.2, 0.17, 0.14))
		dec.uni(Vector3(p.x, 18.8, p.y + 14 + s * 3.03), Vector3(1.8, 3.4, 0.1), Color(0.2, 0.17, 0.14))
	dec.uni(Vector3(p.x, 13.6, p.y + 17.04), Vector3(1.7, 1.7, 0.1), Color(0.94, 0.94, 0.9))
	dec.uni(Vector3(p.x, 13.9, p.y + 17.1), Vector3(0.1, 0.7, 0.04), Color(0.08, 0.08, 0.08))
	dec.uni(Vector3(p.x + 0.22, 13.6, p.y + 17.1), Vector3(0.5, 0.1, 0.04), Color(0.08, 0.08, 0.08))
	dec.uni(Vector3(p.x, 1.8, p.y + 17.05), Vector3(2.2, 3.6, 0.12), Color(0.33, 0.2, 0.12))
	var fleche := Outils3D.cylindre(dec.fixe, 4.6, 10.0, Vector3(p.x, 27, p.y + 14), Outils3D.materiau(ardoise, 0.7), 4)
	(fleche.mesh as CylinderMesh).top_radius = 0.02
	fleche.rotation.y = PI * 0.25
	dec.uni(Vector3(p.x, 33, p.y + 14), Vector3(0.14, 2.4, 0.14), Color("8a7a30"))
	dec.uni(Vector3(p.x, 33.3, p.y + 14), Vector3(1.1, 0.14, 0.14), Color("8a7a30"))
	dec.collision(Vector3(p.x, 4.5, p.y), Vector3(11, 9, 22))
	dec.collision(Vector3(p.x, 6, p.y + 14), Vector3(6.4, 12, 6.4))


## Grange en bardage, maison, silo et bottes de paille.
static func _ferme(dec: DecorRegion, p: Vector2) -> void:
	var bois := Color("9a6a4a")
	dec.uni(Vector3(p.x, 3.5, p.y), Vector3(26, 7, 14), bois)
	dec.batiments.toit_deux_pans(p.x, p.y, 26, 14, 7.0, true, Color(0.42, 0.4, 0.38), bois.srgb_to_linear(), 3.6)
	for i in 14:
		for s: float in [-1.0, 1.0]:
			dec.uni(Vector3(p.x - 13.0 + i * 2.0, 3.5, p.y + s * 7.04), Vector3(0.12, 7.0, 0.08), bois.darkened(0.25))
	for k: float in [-5.5, 5.5]:
		dec.uni(Vector3(p.x + k, 2.4, p.y + 7.1), Vector3(5.0, 4.8, 0.16), Color("6a4a3a"))
		dec.uni(Vector3(p.x + k, 2.4, p.y + 7.2), Vector3(0.18, 4.8, 0.06), Color("4a3226"))
	dec.collision(Vector3(p.x, 3, p.y), Vector3(26, 6, 14))
	dec.batiments.batiment({"x": p.x + 24.0, "z": p.y + 17.0, "w": 12.0, "d": 9.0, "H": 4.6, "devant": "S", "style": Batiments.ENDUIT, "teinte": Color(0.82, 0.74, 0.62),
		"toit": "pans", "teinte_toit": Color(0.6, 0.34, 0.26), "couleur_porte": Color(0.35, 0.22, 0.16)})
	dec.collision(Vector3(p.x + 24.0, 3, p.y + 17.0), Vector3(12, 6, 9))
	var tole := Outils3D.materiau(Color("c0c4c8"), 0.35, 0.6)
	Outils3D.cylindre(dec.fixe, 3.0, 13.0, Vector3(p.x - 18, 6.5, p.y + 8), tole, 20)
	var dome := Outils3D.cylindre(dec.fixe, 3.1, 1.8, Vector3(p.x - 18, 13.9, p.y + 8), tole, 20)
	(dome.mesh as CylinderMesh).top_radius = 0.3
	dec.collision(Vector3(p.x - 18, 3, p.y + 8), Vector3(5.6, 6, 5.6))
	var paille := Outils3D.materiau(Color("d8c060"), 0.95)
	for i in 5:
		var b := Outils3D.cylindre(dec.fixe, 1.1, 1.4, Vector3(p.x - 4.0 + i * 3.4, 1.1, p.y + 22.0), paille, 16)
		b.rotation.x = PI * 0.5
		dec.collision(Vector3(p.x - 4.0 + i * 3.4, 1, p.y + 22.0), Vector3(2.2, 2, 1.5))


static func _moulin(dec: DecorRegion, racine: Node3D, regions: Regions, p: Vector2) -> void:
	var tour := Outils3D.cylindre(dec.fixe, 4.0, 14.0, Vector3(p.x, 7, p.y), Outils3D.materiau(Color("e0d6c0"), 0.9), 20)
	(tour.mesh as CylinderMesh).top_radius = 2.6
	var toit := Outils3D.cylindre(dec.fixe, 3.3, 3.6, Vector3(p.x, 15.8, p.y), Outils3D.materiau(Color("6a4a3a"), 0.85), 20)
	(toit.mesh as CylinderMesh).top_radius = 0.05
	dec.uni(Vector3(p.x, 1.3, p.y - 3.9), Vector3(1.4, 2.6, 0.5), Color("5a3a26"))
	dec.collision(Vector3(p.x, 5, p.y), Vector3(7, 10, 7))
	var ailes := Node3D.new()
	ailes.position = Vector3(p.x, 13.4, p.y - 3.9)
	racine.add_child(ailes)
	var bois := Outils3D.materiau(Color("6a5038"), 0.9)
	var toile := Outils3D.materiau(Color("e8e0d0"), 0.95)
	for i in 4:
		var bras := Node3D.new()
		bras.rotation.z = i * PI * 0.5 + 0.3
		ailes.add_child(bras)
		Outils3D.boite(bras, Vector3(0.2, 9.4, 0.2), Vector3(0, 4.7, 0), bois)
		Outils3D.boite(bras, Vector3(1.5, 7.2, 0.06), Vector3(0.8, 5.4, 0), toile)
	Outils3D.fusionner(ailes)
	regions.rotors.append([ailes, 0.35])


static func _eolienne(dec: DecorRegion, racine: Node3D, regions: Regions, p: Vector2, phase: float) -> void:
	var blanc := Outils3D.materiau(Color(0.91, 0.91, 0.91), 0.4)
	var mat := Outils3D.cylindre(dec.fixe, 0.85, 42.0, Vector3(p.x, 21, p.y), blanc, 16)
	(mat.mesh as CylinderMesh).top_radius = 0.5
	dec.uni(Vector3(p.x, 42.3, p.y), Vector3(1.8, 1.9, 5.0), Color(0.88, 0.88, 0.88))
	dec.collision(Vector3(p.x, 4, p.y), Vector3(1.8, 8, 1.8))
	var h := Node3D.new()
	h.position = Vector3(p.x, 42.3, p.y + 2.9)
	h.rotation.z = phase
	racine.add_child(h)
	Outils3D.cylindre(h, 0.7, 0.9, Vector3.ZERO, blanc, 12).rotation.x = PI * 0.5
	for i in 3:
		var pale := Node3D.new()
		pale.rotation.z = i * TAU / 3.0
		h.add_child(pale)
		Outils3D.boite(pale, Vector3(1.1, 7.0, 0.16), Vector3(0.15, 4.2, 0), blanc)
		Outils3D.boite(pale, Vector3(0.65, 9.0, 0.1), Vector3(0.0, 12.0, 0), blanc)
	Outils3D.fusionner(h)
	regions.rotors.append([h, 1.1])


## Clôtures de bois le long des départementales, sauf au village et aux carrefours (colliders en segments).
static func _clotures(m: RouteMaillage, regions: Regions) -> void:
	for e in _routes:
		if e.classe != "dep":
			continue
		var ch: Chemin = e.chemin
		for sd: float in [1.0, -1.0]:
			var prec := Vector2.INF
			var s: float = float(e.coupe_a) + 18.0
			while s < float(e.longueur) - float(e.coupe_b) - 18.0:
				var q := ch.pos(s, sd * (float(e.c.demi) + 2.6))
				s += 3.0
				if absf(q.x - VILLAGE.x) < 105.0 and absf(q.y - VILLAGE.y) < 105.0 or _lieu_proche(q.x, q.y, 4.0) or RouteMaillage.devant_une_station("campagne", q):
					prec = Vector2.INF
					continue
				m.poteau(q, 1.15, 0.14, Color("6a4e34"))
				if prec != Vector2.INF:
					for y: float in [0.55, 0.95]:
						m.poutre(prec, q, y - 0.06, y + 0.06, 0.07, Color("8a6a48"))
					m._collision(prec, q, 1.1, 0.2)
				prec = q
				if not await regions.tranche():
					return


static func _ligne_electrique(m: RouteMaillage) -> void:
	var prec := Vector2.INF
	for e in _routes.slice(0, 2):
		var s: float = float(e.coupe_a) + 20.0
		while s < float(e.longueur) - float(e.coupe_b) - 10.0:
			var q := (e.chemin as Chemin).pos(s, -(float(e.c.demi) + 6.5))
			m.poteau(q, 8.5, 0.28, Color("6a4e34"))
			m.poutre(q + Vector2(0, -0.9), q + Vector2(0, 0.9), 8.03, 8.17, 0.14, Color("6a4e34"))
			m._collision(q - Vector2(0.2, 0), q + Vector2(0.2, 0), 3.0, 0.4)
			if prec != Vector2.INF:
				# câbles : deux segments par portée, le milieu plus bas
				var c := (prec + q) * 0.5
				for k: float in [-0.8, 0.0, 0.8]:
					var d := Vector2(0, k)
					m.cable(prec + d, 8.2, c + d, 7.5)
					m.cable(c + d, 7.5, q + d, 8.2)
			prec = q
			s += 42.0


static func _vaches(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator, regions: Regions) -> void:
	for pre: Vector2 in [Vector2(-1300, 690), Vector2(-1600, 170), Vector2(-1290, 260)]:
		for i in 5:
			var p := pre + Vector2((rng.randf() - 0.5) * 50.0, (rng.randf() - 0.5) * 40.0)
			var a := rng.randf() * TAU
			var robe := Color("f2f0ea") if rng.randf() < 0.5 else Color("8a5a3a")
			if _route_proche(regions, p.x, p.y, 4.0) or _lieu_proche(p.x, p.y, 6.0):
				continue
			vache(m, dec, p, a, robe)


static func vache(m: RouteMaillage, dec: DecorRegion, p: Vector2, a: float, robe: Color) -> void:
	var f := Vector2(sin(a), cos(a))
	var g := Vector2(f.y, -f.x)
	m.poutre(p - f * 0.85, p + f * 0.85, 0.65, 1.38, 0.72, robe)
	m.poutre(p - f * 0.25, p + f * 0.4, 0.8, 1.4, 0.76, Color("2a2a2a"))
	m.poutre(p + f * 0.85, p + f * 1.2, 1.0, 1.5, 0.3, robe)
	m.poutre(p + f * 1.15, p + f * 1.65, 1.1, 1.52, 0.38, robe.darkened(0.12))
	for lx: float in [-0.26, 0.26]:
		for lz: float in [-0.68, 0.68]:
			m.poteau(p + f * lz + g * lx, 0.68, 0.15, robe.darkened(0.1))
	dec.collision(Vector3(p.x, 0.7, p.y), Vector3(1.4, 1.4, 1.4))
