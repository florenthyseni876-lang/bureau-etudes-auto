class_name PlacesValcombe
extends RefCounted
## Cœur du village de Valcombe : la cour de la longère (gravier, murets de pierres sèches, potager, puits, bûcher, fruitiers) et la
## place de l'église (pavés, fontaine, tilleuls, bancs). Posé par RegionValcombe ; l'accès de la longère reste libre pour une voiture.

const PORTEE := 170.0
const PLACE := Rect2(-1464.0, 382.5, 36.0, 25.0)
const COUR := Rect2(-1487.0, 401.0, 14.0, 22.9)
const POTAGER := Rect2(-1503.0, 404.0, 12.0, 15.0)
const FONTAINE := Vector2(-1445.0, 395.0)
const PIERRE := Color(0.72, 0.67, 0.58)
const GRAVIER := Color(0.36, 0.315, 0.235, 0.0)
const PAVES := Color(0.3, 0.275, 0.235, RouteMaillage.DALLES)
const TERRE := Color(0.105, 0.066, 0.04, 0.0)


## Tout ce qui est solide, vu de dessus.
static func solides() -> Array[Rect2]:
	return [Rect2(-1504.3, 421.8, 16.0, 0.5), Rect2(-1471.3, 421.8, 7.3, 0.5), Rect2(-1469.2, 403.8, 2.4, 2.4), Rect2(-1472.8, 389.0, 1.2, 8.0), Rect2(-1448.0, 392.0, 6.0, 6.0)]


static func construire(m: RouteMaillage, racine: Node3D) -> DecorRegion:
	var dec := DecorRegion.new(racine, 7013)
	dec.portee_fixe = PORTEE
	_longere(m, dec)
	_place(m, dec)
	return dec


static func _boite(dec: DecorRegion, taille: Vector3, pos: Vector3, c: Color, rugosite: float = 0.85) -> MeshInstance3D:
	return Outils3D.boite(dec.fixe, taille, pos, Outils3D.materiau(c, rugosite))


## Muret de pierres sèches : assises de blocs inégaux sous une rangée de chaperons.
static func _muret(dec: DecorRegion, a: Vector2, b: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(a)
	var l := a.distance_to(b)
	var sens := (b - a) / l
	var en_x := absf(sens.x) > 0.5
	for rang in 2:
		var s := 0.0
		while s < l - 0.05:
			var p := minf(rng.randf_range(0.6, 1.3), l - s)
			var c := a + sens * (s + p * 0.5)
			var e := 0.42 + rng.randf_range(-0.04, 0.05)
			_boite(dec, Vector3(p - 0.03, 0.36, e) if en_x else Vector3(e, 0.36, p - 0.03), Vector3(c.x, 0.18 + rang * 0.37, c.y), PIERRE * rng.randf_range(0.78, 1.02))
			s += p
	var m := (a + b) * 0.5
	_boite(dec, Vector3(l + 0.1, 0.1, 0.56) if en_x else Vector3(0.56, 0.1, l + 0.1), Vector3(m.x, 0.79, m.y), PIERRE * 0.92)
	dec.collision(Vector3(m.x, 0.42, m.y), Vector3(l, 0.84, 0.5) if en_x else Vector3(0.5, 0.84, l))


static func _longere(m: RouteMaillage, dec: DecorRegion) -> void:
	m.dalle(COUR, 0.018, GRAVIER)
	_muret(dec, Vector2(-1504.3, 422.0), Vector2(-1488.3, 422.0))
	_muret(dec, Vector2(-1471.3, 422.0), Vector2(-1464.0, 422.0))
	for x: float in [-1488.0, -1471.6]:
		_boite(dec, Vector3(0.55, 1.35, 0.55), Vector3(x, 0.67, 422.0), PIERRE * 0.95)
		_boite(dec, Vector3(0.7, 0.12, 0.7), Vector3(x, 1.4, 422.0), PIERRE * 0.8)
	dec.haie(Vector2(-1504.4, 391.0), Vector2(-1504.4, 421.2), 1.5, 0.7)
	dec.haie(Vector2(-1463.4, 409.0), Vector2(-1463.4, 421.2), 1.2, 0.6)
	_potager(m, dec)
	_puits(dec, Vector2(-1468.0, 405.0))
	# bûcher contre le pignon
	var bois := Color("8a6644")
	for s: float in [389.3, 396.7]:
		_boite(dec, Vector3(0.1, 1.9, 0.1), Vector3(-1471.8, 0.95, s), bois.darkened(0.3))
	_boite(dec, Vector3(1.3, 0.08, 8.0), Vector3(-1472.2, 1.95, 393.0), Color("7a4a3a"))
	var coupe := [Outils3D.materiau(Color("c49a66"), 0.9), Outils3D.materiau(Color("a97f50"), 0.9), Outils3D.materiau(Color("b78d5c"), 0.9)]
	for j in 7:
		for i in 28 - j % 2:
			var b := Outils3D.cylindre(dec.fixe, 0.125, 0.9, Vector3(-1472.25, 0.14 + j * 0.22, 389.55 + i * 0.255 + (j % 2) * 0.127), coupe[(i * 7 + j * 3) % 3], 5)
			b.rotation.z = PI * 0.5
	dec.collision(Vector3(-1472.2, 1.0, 393.0), Vector3(1.2, 2.0, 8.0))
	for a: Array in [[-1499.0, 399.5, 0.5], [-1493.5, 399.0, 0.45], [-1496.5, 393.5, 0.55], [-1467.0, 412.5, 0.5], [-1467.5, 418.0, 0.45]]:
		dec.arbre(a[0], a[1], a[2], false, true, Arbres.Essence.TILLEUL)


static func _potager(m: RouteMaillage, dec: DecorRegion) -> void:
	for i in 4:
		var x := POTAGER.position.x + 0.4 + i * 3.0
		var r := Rect2(x, POTAGER.position.y, 2.2, POTAGER.size.y)
		m.dalle(r, 0.022, TERRE)
		match i:
			0, 2:          # légumes en lignes
				for k in 2:
					dec.haie(Vector2(x + 0.6 + k, r.position.y + 0.4), Vector2(x + 0.6 + k, r.end.y - 0.4), 0.3 + 0.12 * i, 0.5, 0.0, Color("6c8f4a") if i else Color("4f7a5a"))
			1:             # haricots sur leurs rames
				for k in 9:
					for s: float in [-0.35, 0.35]:
						var t := _boite(dec, Vector3(0.04, 2.0, 0.04), Vector3(x + 1.1 + s * 0.5, 0.95, r.position.y + 0.8 + k * 1.6), Color("a98c5e"))
						t.rotation.z = s * 0.5
				_boite(dec, Vector3(0.04, 0.04, r.size.y - 1.4), Vector3(x + 1.1, 1.85, r.get_center().y), Color("a98c5e"))
				dec.haie(Vector2(x + 1.1, r.position.y + 0.6), Vector2(x + 1.1, r.end.y - 0.6), 1.3, 0.45, 0.0, Color("5d8a3c"))
			3:             # citrouilles et un arrosoir
				for k in 7:
					var o := Vector3(x + 0.6 + (k * 5 % 4) * 0.35, 0.2, r.position.y + 1.2 + k * 2.0)
					var boule := SphereMesh.new()
					boule.radius = 0.5
					boule.height = 1.0
					boule.radial_segments = 10
					boule.rings = 5
					var c := MeshInstance3D.new()
					c.mesh = boule
					c.material_override = Outils3D.materiau(Color("d0742a"), 0.6)
					c.transform = Transform3D(Basis.from_scale(Vector3(0.62, 0.42, 0.62) * (0.8 + 0.1 * (k % 4))), o)
					dec.fixe.add_child(c)
					_boite(dec, Vector3(0.05, 0.14, 0.05), o + Vector3(0, 0.22, 0), Color("5f6b34"))
				Outils3D.cylindre(dec.fixe, 0.13, 0.3, Vector3(x + 1.9, 0.15, r.end.y - 0.6), Outils3D.materiau(Color("7f8c90"), 0.4, 0.5), 8)


static func _puits(dec: DecorRegion, p: Vector2) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		for y: float in [0.2, 0.6]:
			var b := _boite(dec, Vector3(0.52, 0.38, 0.34), Vector3(p.x + cos(a) * 0.95, y, p.y + sin(a) * 0.95), PIERRE * (0.82 + 0.05 * ((i * 5 + int(y * 10.0)) % 4)))
			b.rotation.y = -a + PI * 0.5
	Outils3D.cylindre(dec.fixe, 0.8, 0.06, Vector3(p.x, 0.5, p.y), Outils3D.materiau(Color(0.05, 0.07, 0.08), 0.1, 0.2), 12)
	var bois := Color("6f5237")
	for s: float in [-1.0, 1.0]:
		_boite(dec, Vector3(0.14, 2.3, 0.14), Vector3(p.x + s * 0.95, 1.15, p.y), bois)
		var pan := _boite(dec, Vector3(2.5, 0.07, 1.15), Vector3(p.x, 2.42, p.y + s * 0.48), Color("8a4a3a"))
		pan.rotation.x = s * 0.55
	var treuil := Outils3D.cylindre(dec.fixe, 0.1, 1.9, Vector3(p.x, 1.55, p.y), Outils3D.materiau(bois, 0.9), 8)
	treuil.rotation.z = PI * 0.5
	_boite(dec, Vector3(0.02, 0.6, 0.02), Vector3(p.x, 1.25, p.y), Color("b9a884"))
	Outils3D.cylindre(dec.fixe, 0.15, 0.28, Vector3(p.x, 0.9, p.y), Outils3D.materiau(Color("7f8c90"), 0.4, 0.5), 8)
	dec.collision(Vector3(p.x, 0.5, p.y), Vector3(2.2, 1.0, 2.2))


## Place de l'église : pavés, fontaine ronde, tilleuls en deux rangs, bancs ; on y entre à pied par la D45 et devant le porche.
static func _place(m: RouteMaillage, dec: DecorRegion) -> void:
	m.dalle(PLACE, 0.02, PAVES)
	m.dalle(Rect2(-1455.0, 379.0, 6.0, 3.5), 0.02, PAVES)
	for c: Array in [[PLACE.position, Vector2(-1455.0, PLACE.position.y)], [Vector2(-1449.0, PLACE.position.y), Vector2(PLACE.end.x, PLACE.position.y)], [Vector2(PLACE.position.x, PLACE.end.y), PLACE.end], [PLACE.position, Vector2(PLACE.position.x, PLACE.end.y)]]:
		m.poutre(c[0], c[1], 0.0, 0.12, 0.25, PIERRE * 0.95)
	var f := FONTAINE
	var pierre := Outils3D.materiau(Color("bdb39c"), 0.85)
	for i in 16:
		var a := TAU * i / 16.0
		var b := Outils3D.boite(dec.fixe, Vector3(1.05, 0.55, 0.38), Vector3(f.x + cos(a) * 2.45, 0.27, f.y + sin(a) * 2.45), pierre)
		b.rotation.y = -a + PI * 0.5
	Outils3D.cylindre(dec.fixe, 2.4, 0.38, Vector3(f.x, 0.19, f.y), Outils3D.materiau(Color(0.13, 0.25, 0.28), 0.06, 0.25), 20)
	Outils3D.cylindre(dec.fixe, 0.36, 1.9, Vector3(f.x, 0.95, f.y), pierre, 10)
	Outils3D.cylindre(dec.fixe, 0.95, 0.16, Vector3(f.x, 1.3, f.y), pierre, 14)
	var boule := Outils3D.cylindre(dec.fixe, 0.3, 0.5, Vector3(f.x, 2.1, f.y), pierre, 10)
	(boule.mesh as CylinderMesh).top_radius = 0.06
	dec.collision(Vector3(f.x, 0.4, f.y), Vector3(5.2, 0.8, 5.2))
	for z: float in [385.5, 404.5]:
		for x: float in [-1461.0, -1438.0, -1431.0]:
			_fosse(m, Vector2(x, z))
			dec.arbre(x, z, 0.72, false, true, Arbres.Essence.TILLEUL)
	_fosse(m, Vector2(-1461.0, 395.0))
	dec.arbre(-1461.0, 395.0, 0.78, false, true, Arbres.Essence.TILLEUL)
	var t := dec.trottoir(0.0)
	t.banc(Vector2(-1434.5, 387.0), 0.0)
	t.banc(Vector2(-1434.5, 403.0), PI, false)
	t.banc(Vector2(-1458.5, 395.0), PI * 0.5, false)
	t.banc(Vector2(-1445.0, 403.5), PI, false)


static func _fosse(m: RouteMaillage, p: Vector2) -> void:
	m._quad(Vector3(p.x - 0.7, 0.026, p.y - 0.7), Vector3(p.x + 0.7, 0.026, p.y - 0.7), Vector3(p.x + 0.7, 0.026, p.y + 0.7), Vector3(p.x - 0.7, 0.026, p.y + 0.7), TERRE)
