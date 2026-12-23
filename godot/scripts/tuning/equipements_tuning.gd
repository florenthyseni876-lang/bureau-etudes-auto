class_name EquipementsTuning
extends RefCounted
## Banc de puissance et cabine de peinture installés dans un garage à soi (js/58 buildDecor), et postes de travail de tous les ateliers
## de personnalisation : où se place la voiture du client, où se tient le joueur.
## Prépa Vallon et l'Atelier Éclat sont déjà meublés (GarageAmenagement) ; ailleurs, l'équipement prend une place libre au fond.

const TAILLES := {"banc": Vector2(3.4, 5.7), "cabine": Vector2(4.6, 5.3)}   ## place au sol (façade, profondeur)


## Postes d'un atelier : [{genre: "banc" | "cabine" | "pont", pos, cap, point}] (js/58 slotsOf). `eq` : équipements achetés ici.
static func postes(jeu: Jeu, zone: String, eq: Dictionary) -> Array:
	var g := Garage.de_zone(zone)
	if g == null:
		return []
	var l := []
	var d := g.profondeur
	if zone == "tune1":
		l.append(_poste(g, "banc", 0.0, d - 9.9, Vector2(2.6, d - 9.0)))
	if zone == "tune2":
		l.append(_poste(g, "cabine", 0.0, d - 7.0, Vector2(-3.4, d - 6.1)))
	if zone == "tune1" or zone == "tune2":
		var u := g.portes_u[g.portes_u.size() - 1]
		l.append(_poste(g, "pont", u, d * 0.42, Vector2(u - 2.2, d * 0.42 + 1.5)))
	for genre: String in ["banc", "cabine"]:
		if eq.has(genre) and not (zone == "tune1" and genre == "banc") and not (zone == "tune2" and genre == "cabine"):
			var n := installer(jeu, zone, genre, eq)
			if n:
				var c: Vector2 = n.get_meta("uv")
				l.append(_poste(g, genre, c.x, c.y, c + Vector2(-(TAILLES[genre] as Vector2).x * 0.5 - 0.1, -1.8)))
	return l


static func _poste(g: Garage, genre: String, u: float, v: float, point: Vector2) -> Dictionary:
	return {"genre": genre, "pos": g.W(u, v), "cap": g.cap_pont(), "point": g.W(point.x, point.y) + Vector3(0, 1.15, 0)}


## Meuble le garage ; renvoie l'équipement (créé une seule fois), ou null s'il n'y a pas la place.
static func installer(jeu: Jeu, zone: String, genre: String, eq: Dictionary) -> Node3D:
	var g := Garage.de_zone(zone)
	if g == null:
		return null
	var nom := "Equipement_" + genre
	var deja := g.get_node_or_null(nom) as Node3D
	if deja:
		return deja
	var c := _place(jeu, g, genre, eq)
	if c == Vector2.INF:
		return null
	var n := Node3D.new()
	n.name = nom
	n.set_meta("uv", c)
	g.add_child(n)
	n.global_position = g.W(c.x, c.y)
	n.global_rotation.y = g.cap_pont()
	if genre == "banc":
		_banc(n)
	else:
		_cabine(n)
	for m: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		m.visibility_range_end = Garage.DISTANCE_INTERIEUR
	return n


static func retirer(zone: String) -> void:
	var g := Garage.de_zone(zone)
	if g:
		for genre: String in TAILLES:
			var n := g.get_node_or_null("Equipement_" + genre)
			if n:
				g.remove_child(n)
				n.queue_free()


## Milieu (u, v) d'une place libre au fond, au plus près de celle de la version web, mais dans l'axe d'une porte et de son pont, ou entre
## deux ponts : la voiture doit pouvoir y rouler (ManoeuvreAuto).
static func _place(jeu: Jeu, g: Garage, genre: String, eq: Dictionary) -> Vector2:
	var t: Vector2 = TAILLES[genre]
	var voulu := Vector2((-0.24 if genre == "banc" else 0.24) * g.largeur, g.profondeur * 0.76)
	var axes: Array[float] = g.portes_u.duplicate()
	axes.sort()
	for i in g.portes_u.size() - 1:
		axes.append((axes[i] + axes[i + 1]) * 0.5)
	var meilleur := Vector2.INF
	var v0 := g.profondeur * 0.42 + 2.45 + t.y * 0.5
	for v: float in [v0, v0 + 0.6, v0 + 1.2, v0 + 1.8, v0 + 2.4]:
		if v + t.y * 0.5 > g.profondeur - 1.4:
			continue
		for u in axes:
			var c := Vector2(u, v)
			if (meilleur == Vector2.INF or c.distance_to(voulu) < meilleur.distance_to(voulu)) and _libre(jeu, g, c, t, genre, eq):
				meilleur = c
	return meilleur


static func _libre(jeu: Jeu, g: Garage, c: Vector2, t: Vector2, genre: String, _eq: Dictionary) -> bool:
	# les points où l'on travaille restent accessibles
	for n: Node3D in [g.etagere, g.etabli, g.ordinateur, g.comptoir]:
		if n:
			var p := g.to_local(n.global_position)
			var q := Vector2(p.x * g.su, p.z) - c
			if absf(q.x) < t.x * 0.5 + 1.0 and absf(q.y) < t.y * 0.5 + 0.75:
				return false
	for autre: String in TAILLES:
		var n := g.get_node_or_null("Equipement_" + autre)
		if n and autre != genre:
			var q: Vector2 = (n.get_meta("uv") as Vector2) - c
			if absf(q.x) < (t.x + (TAILLES[autre] as Vector2).x) * 0.5 + 0.7 and absf(q.y) < (t.y + (TAILLES[autre] as Vector2).y) * 0.5:
				return false
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(t.x, 2.0, t.y)
	q.shape = b
	q.transform = Transform3D(Basis(Vector3.UP, g.global_rotation.y), g.W(c.x, c.y) + Vector3(0, 1.25, 0))
	return jeu.get_world_3d().direct_space_state.intersect_shape(q, 8).all(func(x: Dictionary) -> bool:
		return not x.collider is StaticBody3D or (x.collider as Node).name == "Sol")


static func _uni(c: int, r := 0.6, m := 0.0, e := 0.0) -> StandardMaterial3D:
	return Outils3D.materiau(Color.hex((c << 8) | 0xff), r, m, e)


static func _rouleau(n: Node3D, r: float, l: float, p: Vector3, mat: Material) -> void:
	Outils3D.cylindre(n, r, l, p, mat, 20).rotation.z = PI * 0.5


## Repère : +z vers le fond (nez de la voiture), origine au milieu de la voiture.
static func _banc(n: Node3D) -> void:
	var jaune := _uni(0xe8a020, 0.5)
	Outils3D.boite(n, Vector3(2.7, 0.03, 5.2), Vector3(0, 0.02, 0), _uni(0x24272c, 0.7, 0.3))
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(n, Vector3(0.07, 0.03, 5.2), Vector3(s * 1.3, 0.04, 0), jaune)
	for z: float in [1.05, 1.55]:
		for s: float in [-0.72, 0.72]:
			_rouleau(n, 0.2, 0.8, Vector3(s, -0.13, z), _uni(0x9aa0a6, 0.3, 0.9))
	# console de mesure, son écran, extracteur de gaz, ventilateur devant la voiture
	Outils3D.boite(n, Vector3(0.5, 1.2, 0.45), Vector3(-1.95, 0.6, -1.6), _uni(0x2c3036, 0.5, 0.4))
	Outils3D.boite(n, Vector3(0.06, 0.46, 0.76), Vector3(-1.98, 1.48, -1.6), _uni(0x0c1118, 0.4))
	Outils3D.boite(n, Vector3(0.02, 0.4, 0.68), Vector3(-2.02, 1.48, -1.6), _uni(0x23c56a, 0.3, 0.0, 1.2))
	Outils3D.boite(n, Vector3(1.3, 1.2, 0.4), Vector3(0, 0.72, 2.75), _uni(0x3a3e46, 0.5, 0.4))
	var v := Outils3D.cylindre(n, 0.5, 0.42, Vector3(0, 0.74, 2.74), _uni(0x121418, 0.5), 24)
	v.rotation.x = PI * 0.5
	for k in 3:
		Outils3D.boite(n, Vector3(0.96, 0.02, 0.02), Vector3(0, 0.74, 2.52), _uni(0x8a9098, 0.4, 0.8)).rotation.z = k * PI / 3.0
	Outils3D.mur(n, Vector3(0.6, 1.4, 0.5), Vector3(-1.95, 0.7, -1.6))
	Outils3D.mur(n, Vector3(1.3, 1.3, 0.4), Vector3(0, 0.7, 2.75))


static func _cabine(n: Node3D) -> void:
	var cadre := _uni(0xd8dce2, 0.4, 0.4)
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(0.87, 0.91, 0.95, 0.16)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.05
	Outils3D.boite(n, Vector3(4.2, 0.02, 5.0), Vector3(0, 0.012, 0), _uni(0x8a8e98, 0.5, 0.3))
	for x: float in [-2.1, 2.1]:
		for z: float in [-2.45, 0.0, 2.45]:
			Outils3D.boite(n, Vector3(0.1, 3.1, 0.1), Vector3(x, 1.55, z), cadre)
		Outils3D.boite(n, Vector3(0.03, 3.0, 4.9), Vector3(x, 1.55, 0), verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Outils3D.boite(n, Vector3(0.06, 0.4, 4.9), Vector3(x, 0.2, 0), cadre)
		Outils3D.mur(n, Vector3(0.12, 3.0, 5.0), Vector3(x, 1.5, 0))
	Outils3D.boite(n, Vector3(4.2, 3.0, 0.05), Vector3(0, 1.55, 2.45), verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Outils3D.boite(n, Vector3(4.3, 0.14, 5.1), Vector3(0, 3.16, 0), cadre)
	Outils3D.boite(n, Vector3(3.4, 0.03, 4.4), Vector3(0, 3.07, 0), _uni(0xfffbe8, 0.4, 0.0, 1.8))
	# pots de peinture et pistolet au coin
	for i in 4:
		Outils3D.cylindre(n, 0.12, 0.24, Vector3(-1.85, 0.14, 1.15 + i * 0.32), _uni([0xc02a2a, 0x2a5ab0, 0x20a050, 0xe8c020][i], 0.4))
	Outils3D.boite(n, Vector3(0.05, 0.22, 0.05), Vector3(2.0, 1.3, -2.2), _uni(0xc02a2a, 0.4))
	Outils3D.boite(n, Vector3(0.05, 0.05, 0.26), Vector3(2.0, 1.42, -2.28), _uni(0x9aa0a6, 0.3, 0.9))
