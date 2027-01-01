class_name RegionPort
extends RefCounted
## Région Port-Neuf (js/45r1 : zone industrielle et portuaire, à l'est) : entrée par l'échangeur Port-Neuf (A2, x = 1500)
## puis le Quai Principal ; entrepôts, cuves, usine et cheminée, parc à conteneurs et portiques, quai, cargo, mer.
## Écart avec la version web : le dessus du quai est à 0,15 m (0,9 m dans le web, où on le traversait en voiture) ; on
## peut donc y rouler, le chasse-roue arrête les voitures au bord de l'eau.

const BOITE := Rect2(1540.0, 80.0, 700.0, 720.0)
const QUAI := Rect2(2026.0, 80.0, 24.0, 720.0)
const H_QUAI := 0.15
const PARCS: Array[Rect2] = [Rect2(1795, 252, 195, 158), Rect2(1795, 458, 200, 162)]
const ORANGE := Color("d8801c")
const JAUNE := Color("d8c020")
const COULEURS: Array[int] = [0xb83a2a, 0x2a5a9a, 0x3a8a4a, 0xd89a20, 0x7a7a82, 0x8a3a7a, 0xe0e0d8, 0x1a6a6a, 0xc86a2a]
## [x, z, w, d, h, teinte]
const ENTREPOTS: Array = [[1600, 150, 60, 40, 10, 0xc9c4b8], [1600, 215, 60, 40, 10, 0xb8c4cc], [1685, 150, 50, 40, 9, 0xd2c2a8], [1685, 215, 50, 40, 9, 0xc4cab8],
	[1625, 295, 70, 45, 11, 0xbcc2c8], [1705, 300, 40, 45, 9, 0xd0c8b8], [1600, 560, 60, 45, 10, 0xc4c0b6], [1600, 640, 60, 45, 10, 0xb6c0c8],
	[1685, 725, 50, 40, 9, 0xc8c0b0], [1950, 150, 60, 50, 12, 0xa8b0b8]]

## js/45r1 : ZONES (mêmes valeurs).
const ZONES: Array[Dictionary] = [
	{"id": "garage9", "nom": "Garage Poids Lourds du Port", "court": "Garage du Port", "type": "garage", "x": 1650.0, "z": 470.0, "w": 30.0, "d": 22.0, "cote": "N", "H": 6.0, "mur": 0xb8b8b0, "toit": 0x4a5a6a, "enseigne": 0x1a6a9a, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0x70746e, "immo": true, "region": "port"},
	{"id": "pieces2", "nom": "Pièces Utilitaires du Port", "court": "Pièces Port", "type": "magasin", "x": 1650.0, "z": 395.0, "w": 22.0, "d": 16.0, "cote": "S", "H": 6.0, "mur": 0xe3d9b0, "toit": 0x8a3030, "enseigne": 0xd88a20, "texte": 0xffffff, "region": "port"},
	{"id": "station_port", "nom": "Station du Port", "court": "Station du Port", "type": "station", "x": 1880.0, "z": 395.0, "w": 16.0, "d": 10.0, "cote": "S", "H": 4.2, "mur": 0xe6e6e0, "toit": 0x3a3f46, "enseigne": 0xc01818, "texte": 0xffffff, "region": "port"},
	{"id": "loge7", "nom": "Logement de docker", "court": "Logement docker", "type": "logement", "x": 1725.0, "z": 520.0, "w": 12.0, "d": 10.0, "cote": "E", "H": 6.0, "mur": 0xc9b8a0, "toit": 0x7a4a3a, "enseigne": 0x3a5a7a, "texte": 0xffffff, "immo": true, "region": "port"},
]

static var _rues: Array[Dictionary] = []


static func routes(r: Reseau) -> void:
	_rues.clear()
	for n: Array in [["pt_q1", 1760, 430], ["pt_q2", 2010, 430], ["pt_d3", 1760, 640], ["pt_k3", 2010, 640]]:
		r.noeud(n[0], n[1], n[2])
	for n: Array in [["pt_d0", 1760, 120], ["pt_d4", 1760, 770], ["pt_k0", 2010, 140], ["pt_k4", 2010, 770]]:
		r.noeud(n[0], n[1], n[2], "bout")
	for t: Array in [["PT_Q1", Reseau.id_branche("P", "E"), "pt_q1", "Quai Principal"], ["PT_Q2", "pt_q1", "pt_q2", "Quai Principal"],
			["PT_D1", "pt_d0", "pt_q1", "Avenue des Docks"], ["PT_D2", "pt_q1", "pt_d3", "Avenue des Docks"], ["PT_D3", "pt_d3", "pt_d4", "Avenue des Docks"],
			["PT_K1", "pt_k0", "pt_q2", "Quai Est"], ["PT_K2", "pt_q2", "pt_k3", "Quai Est"], ["PT_K3", "pt_k3", "pt_k4", "Quai Est"],
			["PT_F", "pt_d3", "pt_k3", "Rue du Fret"]]:
		_rues.append(r.troncon(t[0], t[1], t[2], {"classe": "rue", "nom": t[3]}))


static func enregistrer(regions: Regions) -> void:
	regions.ajouter_region({"id": "port", "nom": "Port-Neuf", "court": "Port-Neuf", "boite": BOITE, "limite": 50, "couleur": Color("9aa0a8"),
		"eau": Rect2(2050.0, 80.0, 230.0, 720.0), "construire": func(u: Dictionary) -> void: await construire(u, regions)})
	regions.sols.append([QUAI, H_QUAI])


static func construire(u: Dictionary, regions: Regions) -> void:
	var racine: Node3D = u.racine
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001
	var m := RouteMaillage.new()
	var dec := DecorRegion.new(racine, 7001)
	dec.feuillus = [Arbres.Essence.PIN, Arbres.Essence.PLATANE]
	dec.portee_fixe = 620.0
	# sol industriel d'un seul tenant (enrobé usé), sous les rues
	var sol := MeshInstance3D.new()
	sol.name = "SolPort"
	var plan := PlaneMesh.new()
	plan.size = Vector2(486, 712)
	sol.mesh = plan
	var mat_sol := ShaderMaterial.new()
	mat_sol.shader = preload("res://scripts/regions/quai_sol.gdshader")
	sol.material_override = mat_sol
	sol.position = Vector3(1783, 0.012, 440)
	sol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	racine.add_child(sol)
	for b: Array in ENTREPOTS:
		var f := 1.0 if float(b[0]) < 1760.0 else -1.0
		var x := float(b[0]) + f * float(b[2]) * 0.5
		var portes := maxi(1, int(float(b[3]) / 14.0))
		for i in portes:
			var z := float(b[1]) + ((i + 0.5) / portes - 0.5) * float(b[3])
			for s: float in [-2.6, 2.5]:
				m.dalle(Rect2(minf(x + f * 1.0, x + f * 13.0), z + s, 12.0, 0.12), 0.03, Color(0.75, 0.6, 0.1, 0.0))
	for e in _rues:
		m.surface(e)
		if not await regions.tranche():
			return
		dec.lampadaires_troncon(e, 18.0)
	for id: String in ["pt_q1", "pt_q2", "pt_d3", "pt_k3"]:
		m.placette(regions.reseau.noeuds[id])
	if not await regions.tranche():
		return
	for b: Array in ENTREPOTS:
		_entrepot(dec, b)
		if not await regions.tranche():
			return
	_abords(m, dec, rng)
	if not await regions.tranche():
		return
	_voie_ferree(dec, rng)
	_usine_et_cuves(dec)
	if not await regions.tranche():
		return
	var conteneurs: Array = _wagons.duplicate()
	for k in PARCS.size():
		await _parc(dec, rng, PARCS[k], 413.0 if k == 0 else 455.0, conteneurs, regions)
		if Regions.ferme():
			return
	await _quai(dec, rng, racine, regions)
	if Regions.ferme():
		return
	_cargo(dec, rng, conteneurs)
	if not await regions.tranche():
		return
	for p: Vector2 in [Vector2(1735, 150), Vector2(1735, 215), Vector2(1735, 290), Vector2(1735, 560), Vector2(1735, 645)]:
		_camion(dec, rng, p, conteneurs)
		if not await regions.tranche():
			return
	var plus := await TerrePleinsPort.construire(m, racine, conteneurs, regions)
	if Regions.ferme():
		return
	var boite := BoxMesh.new()
	boite.size = Vector3(12.1, 2.55, 2.42)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/regions/conteneur.gdshader")
	await dec.par_carres(boite, conteneurs, mat, 620.0, true)
	if Regions.ferme():
		return
	# lieux
	for q in Monde.zones():
		if q.region != "port":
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
				await dec.facade_lieu(q, {"boutique": q.type == "magasin", "toit": "pans" if q.type == "logement" else "plat", "H": float(q.H)})
		if not await regions.tranche():
			return
	# Quai Principal : commerces de marins de part et d'autre, bancs et arrêts d'autobus
	var q1 := regions.reseau.troncon_id("PT_Q1")
	for sd: float in [-1.0, 1.0]:
		await dec.rangee(q1, float(q1.coupe_a) + 14.0, float(q1.longueur) - 14.0, sd, "port", "port", {"nombre": 5, "etages": 1,
			"teintes": [0xd9d2c2, 0xb9c8d0, 0xe3c9a8, 0xc8d4c4, 0xd0b4a4]})
		if Regions.ferme():
			return
	for b: Array in [[0.3, 1.0], [0.42, -1.0], [0.72, 1.0], [0.8, -1.0]]:
		dec.mobilier_rue(q1, float(q1.longueur) * float(b[0]), b[1], "banc")
	for b: Array in [[0.5, -1.0], [0.56, 1.0]]:
		dec.mobilier_rue(q1, float(q1.longueur) * float(b[0]), b[1], "abribus")
	if not await regions.tranche():
		return
	m.terminer(racine, Regions.VUE)
	if not await regions.tranche():
		return
	await dec.terminer()
	if Regions.ferme():
		return
	await plus.terminer()


## Volume uni ; la matière des bâtiments attend des couleurs linéaires, celles d'ici sont en sRGB (comme le web).
static func _uni(bat: Batiments, centre: Vector3, taille: Vector3, couleur: Color) -> void:
	bat.uni(centre, taille, couleur.srgb_to_linear())


static func _teinte(rng: RandomNumberGenerator) -> Color:
	return Monde.couleur(COULEURS[rng.randi() % COULEURS.size()])


## Entrepôt (js/45ra : bloc) : volume de béton ou bardage, bandeau, toit, portes de quai avec butoirs et auvents.
static func _entrepot(dec: DecorRegion, b: Array) -> void:
	var x: float = b[0]
	var z: float = b[1]
	var w: float = b[2]
	var d: float = b[3]
	var h: float = b[4]
	var teinte := Monde.couleur(b[5])
	var f := 1.0 if x < 1760.0 else -1.0
	var bat := dec.batiments
	_uni(bat, Vector3(x, h * 0.5, z), Vector3(w, h, d), teinte)
	_uni(bat, Vector3(x, 0.45, z), Vector3(w + 0.12, 0.9, d + 0.12), teinte.darkened(0.45))
	_uni(bat, Vector3(x, h - 0.9, z), Vector3(w + 0.1, 0.7, d + 0.1), teinte.darkened(0.3))
	_uni(bat, Vector3(x, h + 0.12, z), Vector3(w + 0.3, 0.3, d + 0.3), Color(0.5, 0.5, 0.48))
	# nervures du bardage et lanterneaux du toit
	var n := int(d / 5.0)
	for i in n + 1:
		var pz := z - d * 0.5 + d * i / n
		_uni(bat, Vector3(x + f * (w * 0.5 + 0.06), h * 0.5, pz), Vector3(0.14, h - 0.2, 0.22), teinte.darkened(0.14))
	for i in 3:
		_uni(bat, Vector3(x + (i - 1) * w * 0.3, h + 0.45, z), Vector3(2.0, 0.5, d * 0.7), Color(0.72, 0.78, 0.8))
	var portes := maxi(1, int(d / 14.0))
	for i in portes:
		var pz := z + ((i + 0.5) / portes - 0.5) * d
		var px := x + f * w * 0.5
		_uni(bat, Vector3(px + f * 0.08, 2.1, pz), Vector3(0.12, 4.2, 4.2), Color(0.29, 0.35, 0.42))
		for k in 4:
			_uni(bat, Vector3(px + f * 0.15, 0.9 + k * 1.0, pz), Vector3(0.04, 0.05, 4.1), Color(0.2, 0.24, 0.3))
		_uni(bat, Vector3(px + f * 0.8, 4.5, pz), Vector3(1.7, 0.14, 5.0), Color(0.33, 0.35, 0.38))
		for s: float in [-2.35, 2.35]:
			_uni(bat, Vector3(px + f * 0.25, 0.55, pz + s), Vector3(0.4, 1.1, 0.3), JAUNE)
	dec.collision(Vector3(x, h * 0.5, z), Vector3(w, h, d))


static func _usine_et_cuves(dec: DecorRegion) -> void:
	var brique := Outils3D.materiau(Color("a8483a"), 0.85)
	var blanc := Outils3D.materiau(Color(0.78, 0.78, 0.75), 0.7)
	Outils3D.cylindre(dec.fixe, 2.6, 45.0, Vector3(1915, 22.5, 125), brique, 16)
	Outils3D.cylindre(dec.fixe, 2.75, 2.2, Vector3(1915, 40.0, 125), blanc, 16)
	Outils3D.cylindre(dec.fixe, 2.75, 1.0, Vector3(1915, 45.2, 125), Outils3D.materiau(Color(0.2, 0.2, 0.21), 0.9), 16)
	dec.collision(Vector3(1915, 10, 125), Vector3(6, 20, 6))
	var clair := Outils3D.materiau(Color("dad8d0"), 0.45, 0.2)
	var gris := Outils3D.materiau(Color("8a8f96"), 0.5, 0.4)
	for c: Vector2 in [Vector2(1830, 175), Vector2(1872, 175), Vector2(1914, 205), Vector2(1830, 700), Vector2(1872, 700), Vector2(1914, 700), Vector2(1956, 700), Vector2(1830, 740), Vector2(1872, 740)]:
		Outils3D.cylindre(dec.fixe, 9.0, 14.0, Vector3(c.x, 7, c.y), clair, 32)
		for y: float in [0.3, 5.0, 9.6, 14.2]:
			Outils3D.cylindre(dec.fixe, 9.12, 0.35, Vector3(c.x, y, c.y), gris, 32)
		# échelle à crinoline et garde-corps du toit
		_uni(dec.batiments, Vector3(c.x, 7.2, c.y - 9.25), Vector3(0.6, 14.4, 0.12), Color(0.85, 0.7, 0.15))
		for k in 10:
			var a := TAU * k / 10.0
			_uni(dec.batiments, Vector3(c.x + cos(a) * 8.8, 14.9, c.y + sin(a) * 8.8), Vector3(0.08, 1.1, 0.08), Color(0.85, 0.7, 0.15))
		dec.collision(Vector3(c.x, 5, c.y), Vector3(17.0, 10, 17.0))


## Parc à conteneurs (js/45r1) : blocs de 4 × 6 emplacements, piles de 1 à 4, portiques sur pneus, grillage, mâts.
static func _parc(dec: DecorRegion, rng: RandomNumberGenerator, r: Rect2, portail: float, conteneurs: Array, regions: Regions) -> void:
	var bat := dec.batiments
	var ny := 6
	var nb := floori((r.size.y - 20.0) / (ny * 2.5 + 9.0) + 0.2)
	for bx in 3:
		for bz in nb:
			var x0 := r.position.x + 6.0 + bx * 61.0
			var z0 := r.position.y + 10.0 + bz * (ny * 2.5 + 9.0)
			# la station-service et son auvent sont dans l'enceinte : pas de conteneurs dessus
			if _sur_un_lieu(Rect2(x0, z0, 49.1, ny * 2.5)):
				continue
			for i in 4:
				for j in ny:
					var x := x0 + 6.1 + i * 12.25
					var z := z0 + 1.25 + j * 2.5
					for k in 1 + rng.randi() % 4:
						conteneurs.append([Transform3D(Basis(), Vector3(x, 1.3 + k * 2.6, z)), _teinte(rng)])
			dec.collision(Vector3(x0 + 24.55, 3, z0 + ny * 1.25), Vector3(49.1, 6, ny * 2.5))
			if (bx + bz) % 3 == 0:
				var gx := x0 + 8.0 + rng.randf() * 33.0
				for gz: float in [z0 - 1.6, z0 + ny * 2.5 + 1.6]:
					for dx: float in [-3.0, 3.0]:
						_uni(bat, Vector3(gx + dx, 8.9, gz), Vector3(0.8, 17, 0.8), JAUNE)
						_uni(bat, Vector3(gx + dx, 0.55, gz), Vector3(1.6, 1.1, 1.1), Color(0.08, 0.08, 0.09))
						dec.collision(Vector3(gx + dx, 2, gz), Vector3(1.7, 4, 1.2))
					_uni(bat, Vector3(gx, 17.6, gz), Vector3(7.6, 1.2, 1.0), JAUNE)
				for dx: float in [-3.0, 3.0]:
					_uni(bat, Vector3(gx + dx, 17.7, z0 + ny * 1.25), Vector3(1.2, 1.2, ny * 2.5 + 4.2), JAUNE)
				_uni(bat, Vector3(gx, 16, z0 + ny * 1.25), Vector3(3, 2.2, 3), Color(0.23, 0.25, 0.27))
			if not await regions.tranche():
				return
	var x0 := r.position.x - 3.0
	var x1 := r.end.x + 3.0
	var zr := r.end.y + 3.0 if portail > r.end.y else r.position.y - 3.0
	var zf := r.position.y - 3.0 if portail > r.end.y else r.end.y + 3.0
	for c: Array in [[Vector2(x0, zr), Vector2(1866, zr)], [Vector2(1896, zr), Vector2(x1, zr)], [Vector2(x0, zf), Vector2(x1, zf)],
			[Vector2(x0, minf(zr, zf)), Vector2(x0, maxf(zr, zf))], [Vector2(x1, minf(zr, zf)), Vector2(x1, maxf(zr, zf))]]:
		_cloture(dec, c[0], c[1])
		if not await regions.tranche():
			return
	var x := r.position.x + 20.0
	while x < r.end.x:
		for z: float in [r.position.y + 4.0, r.end.y - 4.0]:
			if not _sur_un_lieu(Rect2(x - 1, z - 1, 2, 2)):
				_uni(bat, Vector3(x, 12, z), Vector3(0.5, 24, 0.5), Color(0.54, 0.56, 0.6))
				dec.tete(Vector3(x, 24.1, z), Vector3(3.0, 2.0, 2.4))
				dec.collision(Vector3(x, 2, z), Vector3(0.8, 4, 0.8))
		x += 65.0


static func _sur_un_lieu(r: Rect2) -> bool:
	for q in ZONES:
		# côté rue : la profondeur de l'auvent et des pompes de la station (≈ 16 m) reste libre
		if r.intersects(Rect2(float(q.x) - float(q.w) * 0.5 - 6.0, float(q.z) - float(q.d) * 0.5 - 4.0, float(q.w) + 12.0, float(q.d) + 24.0)):
			return true
	return false


## Clôture : poteaux tous les 3 m, trois lisses et fils (une vraie maille scintillerait), collider mince.
static func _cloture(dec: DecorRegion, a: Vector2, b: Vector2) -> void:
	var l := a.distance_to(b)
	var c := (a + b) * 0.5
	var en_x := absf(b.x - a.x) > absf(b.y - a.y)
	var gris := Color(0.42, 0.44, 0.46)
	for y: float in [0.15, 0.7, 1.25, 1.8, 2.2]:
		_uni(dec.batiments, Vector3(c.x, y, c.y), Vector3(l, 0.04, 0.04) if en_x else Vector3(0.04, 0.04, l), gris)
	var t := 0.0
	while t <= l:
		var p := a.lerp(b, t / l)
		_uni(dec.batiments, Vector3(p.x, 1.15, p.y), Vector3(0.09, 2.3, 0.09), gris)
		t += 3.0
	dec.collision(Vector3(c.x, 1.2, c.y), Vector3(l, 2.4, 0.24) if en_x else Vector3(0.24, 2.4, l))


## Quai, chasse-roue, bollards, rails, enrochements, portiques de quai (STS) et mer.
static func _quai(dec: DecorRegion, rng: RandomNumberGenerator, _racine: Node3D, regions: Regions) -> void:
	var bat := dec.batiments
	_uni(bat, Vector3(2038, H_QUAI * 0.5, 440), Vector3(24, H_QUAI, 720), Color("b4b2aa"))
	_uni(bat, Vector3(2049.4, 0.35, 440), Vector3(0.9, 0.7, 720), Color("d8d4c8"))
	for x: float in [2029.0, 2045.0]:
		_uni(bat, Vector3(x, H_QUAI + 0.02, 440), Vector3(0.25, 0.05, 716), Color(0.35, 0.37, 0.39))
	# bandes de danger au bord et bollards
	var z := 95.0
	var fonte := Outils3D.materiau(Color(0.16, 0.18, 0.2), 0.5, 0.5)
	while z < 800.0:
		Outils3D.cylindre(dec.fixe, 0.3, 0.6, Vector3(2048.4, 0.45, z), fonte, 10)
		_uni(bat, Vector3(2047.4, H_QUAI + 0.006, z + 9.0), Vector3(0.3, 0.01, 9.0), Color(0.9, 0.75, 0.15))
		z += 18.0
	dec.collision(Vector3(2049.5, 1, 440), Vector3(1.2, 2, 720))
	if not await regions.tranche():
		return
	var rochers: Array = []
	for zb: float in [80.0, 800.0]:
		var x := 2052.0
		while x < 2380.0:
			var s := Vector3(1.5 + rng.randf() * 0.7, 0.9 + rng.randf() * 0.6, 1.4 + rng.randf() * 0.6)
			var t := [Color("8a8680"), Color("6e6a64"), Color("9a958c")]
			rochers.append([Transform3D(Basis(Vector3.UP, rng.randf() * 3.0).scaled(s), Vector3(x, 0.3, zb + (rng.randf() - 0.5) * 1.4)), t[rng.randi() % 3]])
			x += 2.4
		dec.collision(Vector3(2215, 1, zb), Vector3(330, 2, 2.4))
	await dec.par_carres(null, rochers, dec.mat_feuillage(), 500.0, false)
	if Regions.ferme():
		return
	for pz: float in [190.0, 330.0, 575.0]:
		_portique(dec, pz)
		if not await regions.tranche():
			return


## Portique de quai (js/45r1 : STS) : quatre pieds, entretoises, salle des machines, flèche au-dessus de l'eau.
static func _portique(dec: DecorRegion, z: float) -> void:
	var bat := dec.batiments
	var acier := Outils3D.materiau(ORANGE, 0.55, 0.1)
	var sombre := Color(0.2, 0.22, 0.25)
	for dz: float in [-7.0, 7.0]:
		for x: float in [2029.0, 2045.0]:
			_uni(bat, Vector3(x, 15.5, z + dz), Vector3(1.3, 30.4, 1.3), ORANGE)
			_uni(bat, Vector3(x, 0.8, z + dz), Vector3(1.6, 1.3, 3.0), sombre)
			dec.collision(Vector3(x, 2, z + dz), Vector3(1.6, 4, 3))
		_uni(bat, Vector3(2037, 12, z + dz), Vector3(17.3, 1, 1), ORANGE)
		var d := Outils3D.boite(dec.fixe, Vector3(0.6, 24.0, 0.6), Vector3(2037, 21, z + dz), acier)
		d.rotation.z = atan2(16.0, 18.0)
	for x: float in [2029.0, 2045.0]:
		_uni(bat, Vector3(x, 30.5, z), Vector3(1, 1, 15), ORANGE)
	_uni(bat, Vector3(2037, 33, z), Vector3(20, 4, 9), Color("e8e4da"))
	for dz: float in [-1.3, 1.3]:
		_uni(bat, Vector3(2083, 34.5, z + dz), Vector3(96, 1.6, 0.6), ORANGE)
	for k in 13:
		_uni(bat, Vector3(2037.0 + k * 7.6, 34.5, z), Vector3(0.4, 0.4, 2.4), ORANGE)
	_uni(bat, Vector3(2072, 32.6, z), Vector3(2.4, 2.4, 2.8), sombre)
	for dz: float in [-1.0, 1.0]:
		_uni(bat, Vector3(2072, 25.5, z + dz), Vector3(0.1, 12, 0.1), Color(0.15, 0.15, 0.15))
	_uni(bat, Vector3(2072, 19.2, z), Vector3(2.6, 0.5, 12.2), JAUNE)
	_uni(bat, Vector3(2040, 41, z), Vector3(0.6, 14, 0.6), ORANGE)
	var hauban := Outils3D.boite(dec.fixe, Vector3(0.14, 60.0, 0.14), Vector3(2068.0, 41.4, z), Outils3D.materiau(Color(0.5, 0.5, 0.48), 0.5, 0.4))
	hauban.rotation.z = atan2(56.0, 13.0)


## Cargo porte-conteneurs à quai et remorqueur au large.
static func _cargo(dec: DecorRegion, rng: RandomNumberGenerator, conteneurs: Array) -> void:
	var bat := dec.batiments
	var bleu := Color("2a3a5a")
	var x := 2066.0   # à quai (2100 dans le web : 40 m d'eau entre le quai et la coque)
	_uni(bat, Vector3(x, 4.0, 458), Vector3(20, 8, 104), bleu)
	_uni(bat, Vector3(x, 0.3, 458), Vector3(20.1, 0.7, 104.1), Color("8a2a2a"))
	_uni(bat, Vector3(x, 8.15, 458), Vector3(20.3, 0.35, 104), Color(0.75, 0.75, 0.72))
	for k in 5:
		_uni(bat, Vector3(x, 4.0, 396 - k * 3.2 + 8.4), Vector3(20 - k * 3.8, 8, 3.4), bleu)
	_uni(bat, Vector3(x, 13, 502), Vector3(16, 9.4, 11), Color("f0f0ea"))
	_uni(bat, Vector3(x, 18.3, 500), Vector3(18, 1.2, 6), Color("e8e8e2"))
	for k in 4:
		_uni(bat, Vector3(x, 10.2 + k * 2.1, 496.45), Vector3(14.6, 0.9, 0.12), Color(0.12, 0.2, 0.28))
	Outils3D.cylindre(dec.fixe, 1.5, 8.0, Vector3(x, 21, 504), Outils3D.materiau(Color("c02a2a"), 0.5), 14)
	for r in 7:
		for c in range(-2, 3):
			for k in 1 + rng.randi() % 4:
				conteneurs.append([Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x + c * 3.2, 9.65 + k * 2.6, 412.0 + r * 12.4)), _teinte(rng)])
	_uni(bat, Vector3(2150, 1.2, 640), Vector3(6, 2.4, 14), Color(0.1, 0.1, 0.11))
	_uni(bat, Vector3(2150, 2.5, 640), Vector3(6.2, 0.6, 14.2), Color("c02a2a"))
	_uni(bat, Vector3(2150, 4.2, 642), Vector3(4, 3, 5), Color("f0f0ea"))
	Outils3D.cylindre(dec.fixe, 0.6, 3.0, Vector3(2150, 6.4, 644), Outils3D.materiau(Color(0.1, 0.1, 0.11), 0.6), 10)


## Semi-remorque garée, l'avant vers l'est (js/45r1).
static func _camion(dec: DecorRegion, rng: RandomNumberGenerator, p: Vector2, conteneurs: Array) -> void:
	var bat := dec.batiments
	var cabine := Monde.couleur([0xf0f0ea, 0x2a5a9a, 0xc02a2a][rng.randi() % 3])
	_uni(bat, Vector3(p.x + 5.7, 1.95, p.y), Vector3(2.2, 2.7, 2.5), cabine)
	_uni(bat, Vector3(p.x + 6.82, 2.35, p.y), Vector3(0.06, 1.0, 2.2), Color(0.08, 0.11, 0.14))
	_uni(bat, Vector3(p.x + 6.85, 0.75, p.y), Vector3(0.12, 0.5, 2.5), Color(0.2, 0.2, 0.22))
	for s: float in [-1.0, 1.0]:
		_uni(bat, Vector3(p.x + 6.0, 2.35, p.y + s * 1.26), Vector3(1.0, 0.8, 0.04), Color(0.08, 0.11, 0.14))
		_uni(bat, Vector3(p.x + 6.92, 0.85, p.y + s * 0.95), Vector3(0.05, 0.22, 0.35), Color(0.95, 0.95, 0.9))
	_uni(bat, Vector3(p.x - 1.0, 1.0, p.y), Vector3(13.6, 0.3, 1.0), Color(0.15, 0.15, 0.17))
	conteneurs.append([Transform3D(Basis(Vector3.UP, PI), Vector3(p.x - 1.8, 2.45, p.y)), _teinte(rng)])
	var pneu := Outils3D.materiau(Color(0.09, 0.09, 0.1), 0.9)
	for lx: float in [5.9, 3.4, -5.5, -6.8]:
		for s: float in [-1.0, 1.0]:
			var r := Outils3D.cylindre(dec.fixe, 0.5, 0.35, Vector3(p.x + lx, 0.5, p.y + s * 1.05), pneu, 14)
			r.rotation.x = PI * 0.5
	dec.collision(Vector3(p.x - 0.45, 1.5, p.y), Vector3(14.8, 3, 2.7))


static var _wagons: Array = []


## Abords des rues : parkings en épi droit et leurs voitures, palettes, fûts, plots, marquages de manœuvre.
static func _abords(m: RouteMaillage, dec: DecorRegion, rng: RandomNumberGenerator) -> void:
	var blanc := Color(0.8, 0.8, 0.76, 0.0)
	# [x0, x1, z du centre des places, cap]
	for p: Array in [[1562.0, 1628.0, 418.6, 0.0], [1672.0, 1746.0, 418.6, 0.0], [1562.0, 1618.0, 441.4, PI], [1682.0, 1746.0, 441.4, PI], [1800.0, 1860.0, 629.0, PI], [1800.0, 1980.0, 651.4, PI]]:
		var x: float = p[0]
		while x <= p[1]:
			m.dalle(Rect2(x - 0.06, float(p[2]) - 2.5, 0.12, 5.0), 0.03, blanc)
			if x + 2.6 <= p[1] and rng.randf() < 0.62:
				dec.voiture_garee(x + 1.35, float(p[2]) + rng.randf_range(-0.25, 0.25), float(p[3]) + (PI if rng.randf() < 0.3 else 0.0) + rng.randf_range(-0.03, 0.03))
			x += 2.7
	var bois := Color("9a7a50")
	for b: Array in ENTREPOTS:
		var f := 1.0 if float(b[0]) < 1760.0 else -1.0
		var x := float(b[0]) + f * (float(b[2]) * 0.5 + 2.2)
		for k in 3:
			var z := float(b[1]) - float(b[3]) * 0.5 + 2.0 + k * 1.5
			var n := 2 + rng.randi() % 7
			_uni(dec.batiments, Vector3(x, n * 0.075, z), Vector3(1.2, n * 0.15, 1.0), bois.darkened(rng.randf() * 0.25))
			if rng.randf() < 0.5:
				_uni(dec.batiments, Vector3(x, n * 0.15 + 0.5, z), Vector3(1.05, 1.0, 0.9), [Color("b8a888"), Color("4a6a8a"), Color("d8d4c8")][rng.randi() % 3])
		dec.collision(Vector3(x, 0.8, float(b[1]) - float(b[3]) * 0.5 + 3.5), Vector3(1.4, 1.6, 4.4))
		var fut := Outils3D.materiau([Color("2a5a9a"), Color("b83a2a"), Color("d8a020")][rng.randi() % 3], 0.5, 0.3)
		for k in 6:
			Outils3D.cylindre(dec.fixe, 0.3, 0.9, Vector3(x - f * 0.6 + (k % 2) * 0.65 * f, 0.46, float(b[1]) + float(b[3]) * 0.5 - 2.5 + (k / 2) * 0.66), fut, 12)
		dec.collision(Vector3(x - f * 0.3, 0.5, float(b[1]) + float(b[3]) * 0.5 - 1.8), Vector3(1.5, 1, 2.2))
	# zone hachurée devant les portiques et passage du quai
	for z0: float in [182.0, 322.0, 567.0]:
		for k in 8:
			m.dalle(Rect2(2017.5, z0 + k * 2.0, 8.0, 0.5), 0.03, Color(0.75, 0.58, 0.08, 0.0))
	# blocs de béton au bout du Quai Est et de l'Avenue des Docks
	for c: Vector2 in [Vector2(2010, 132), Vector2(1760, 112), Vector2(2010, 778), Vector2(1760, 778)]:
		for k: float in [-3.0, 0.0, 3.0]:
			_uni(dec.batiments, Vector3(c.x + k, 0.45, c.y), Vector3(2.4, 0.9, 0.7), Color("c8c4b8"))
			_uni(dec.batiments, Vector3(c.x + k, 0.6, c.y), Vector3(2.42, 0.25, 0.72), Color("c02a2a"))
			dec.collision(Vector3(c.x + k, 0.6, c.y), Vector3(2.4, 1.2, 0.8))


## Voie de desserte le long du Quai Est : rails, traverses noyées, wagons plats chargés de conteneurs.
static func _voie_ferree(dec: DecorRegion, rng: RandomNumberGenerator) -> void:
	var bat := dec.batiments
	var x := 2021.5
	for s: float in [-0.72, 0.72]:
		_uni(bat, Vector3(x + s, 0.05, 440), Vector3(0.08, 0.08, 690), Color(0.5, 0.47, 0.44))
		_uni(bat, Vector3(x + s * 1.18, 0.02, 440), Vector3(0.12, 0.03, 690), Color(0.12, 0.12, 0.12))
	_wagons.clear()
	for z: float in [246.0, 260.4, 274.8, 478.0, 492.4, 506.8, 521.2]:
		_uni(bat, Vector3(x, 0.98, z), Vector3(2.5, 0.28, 13.4), Color(0.2, 0.21, 0.23))
		for k: float in [-4.6, 4.6]:
			_uni(bat, Vector3(x, 0.5, z + k), Vector3(1.7, 0.62, 2.6), Color(0.1, 0.1, 0.11))
		_uni(bat, Vector3(x, 0.95, z + 7.0), Vector3(0.4, 0.3, 0.7), Color(0.1, 0.1, 0.11))
		if rng.randf() < 0.8:
			_wagons.append([Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 2.4, z)), _teinte(rng)])
		dec.collision(Vector3(x, 1.5, z), Vector3(2.6, 3, 14.4))
