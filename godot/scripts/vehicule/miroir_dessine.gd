class_name MiroirDessine
extends Node
## Ce que montre le rétroviseur intérieur de la voiture conduite, vue de l'intérieur : le lieu où elle est et les véhicules derrière elle, dessinés par
## miroir_dessine.gdshader sur la glace. Aucune deuxième vue de la scène, donc aucun appel de rendu de plus. Créé et ôté par Habitacle.
##
## Lieu : rues de la ville, route, autoroute, garage ou terrain (`lieu`), avec les vrais volumes des immeubles (Cachant) et la vraie courbe de la route
## (Reseau). Véhicules : circulation, bus, police, trafic des régions, voitures du jeu (`vehicules`).

enum { VILLE, ROUTE, AUTOROUTE, GARAGE, TERRAIN }
const PORTEE := 150.0            ## m
const COTE := 0.62               ## pente du bord de la glace, avec une marge : au-delà, rien n'y paraît
const MAX_VUS := 6
const MAX_BLOCS := 10
const DISTANCES: Array[float] = [0.0, 12.0, 25.0, 40.0, 60.0, 90.0, 130.0, 180.0]
const PAS_DECOR := 0.2           ## s entre deux recherches des immeubles et de la route

var materiau: ShaderMaterial
var glace: MeshInstance3D
var _d_origine: Material
var _jeu: Jeu
var _t := 0.0


func _init(sur: MeshInstance3D) -> void:
	name = "MiroirDessine"
	glace = sur
	_d_origine = sur.material_override
	materiau = ShaderMaterial.new()
	materiau.shader = preload("res://scripts/vehicule/miroir_dessine.gdshader")
	sur.material_override = materiau


func _ready() -> void:
	var n := get_parent()
	while n and not n is Jeu:
		n = n.get_parent()
	_jeu = n as Jeu


func _exit_tree() -> void:
	if is_instance_valid(glace):
		glace.material_override = _d_origine


func _process(delta: float) -> void:
	if _jeu == null or glace == null or not glace.is_visible_in_tree():
		return
	var base := glace.get_parent_node_3d().get_parent_node_3d().global_transform      # l'habitacle : +Z devant, +X à gauche
	var p := Vector2(base.origin.x, base.origin.z)
	var cap := atan2(base.basis.z.x, base.basis.z.z)
	materiau.set_shader_parameter("ou", p)
	materiau.set_shader_parameter("cap", cap)
	_t -= delta
	if _t <= 0.0:
		_t = PAS_DECOR
		var ciel := _ciel()
		for cle: String in ciel:
			materiau.set_shader_parameter(cle, ciel[cle])
		_poser_immeubles(p, cap)
	var d := decor(_jeu, p, cap)
	for cle: String in d:
		materiau.set_shader_parameter(cle, d[cle])
	var l := vehicules(_jeu, p, cap, d.lieu == GARAGE)
	var vus := PackedVector4Array()
	var teintes := PackedVector4Array()
	var genres := PackedFloat32Array()
	vus.resize(MAX_VUS)
	teintes.resize(MAX_VUS)
	genres.resize(MAX_VUS)
	for k in l.size():
		var v: Dictionary = l[k]
		var c: Color = v.couleur
		vus[k] = Vector4(v.droite, v.distance, v.largeur, v.hauteur)
		teintes[k] = Vector4(c.r, c.g, c.b, v.feux)
		genres[k] = float(v.genre) + (10.0 if v.dos else 0.0)
	materiau.set_shader_parameter("nombre", l.size())
	materiau.set_shader_parameter("vus", vus)
	materiau.set_shader_parameter("teintes", teintes)
	materiau.set_shader_parameter("genres", genres)


func _ciel() -> Dictionary:
	var m := _jeu.ciel.ciel_mat
	return {"jour": 1.0 - _jeu.ciel.nuit, "ciel_haut": m.get_shader_parameter("haut"), "ciel_bas": m.get_shader_parameter("horizon")}


## Le lieu et ce qu'il faut pour le dessiner : {lieu, demi, axe, route_s} ou {lieu, mur, porte}.
static func decor(jeu: Jeu, p: Vector2, cap: float) -> Dictionary:
	for g: Garage in Garage.par_zone.values():
		if is_instance_valid(g) and g.contient(Vector3(p.x, 0.5, p.y)):
			var i := g.interieur
			var n: Vector3 = g.W(0.0, -1.0) - g.W(0.0, 0.0)
			return {"lieu": GARAGE, "mur": Vector4(i.position.x, i.position.y, i.end.x, i.end.y), "porte": Vector2(n.x, n.z).normalized()}
	if maxf(absf(p.x), absf(p.y)) < Monde.DEMI_MONDE:
		return {"lieu": VILLE}
	var q := Reseau.principal().plus_proche(p.x, p.y, 6.0)
	if q.is_empty() or not q.has("troncon"):
		return {"lieu": TERRAIN, "demi": 0.0}
	var ch: Chemin = q.troncon.chemin
	var arriere := -Vector2(sin(cap), cos(cap))
	var droite := Vector2(-cos(cap), sin(cap))
	var sens := 1.0 if ch.tangente(q.s).dot(arriere) > 0.0 else -1.0      # vers où l'abscisse va derrière nous
	var axe := PackedFloat32Array()
	for d in DISTANCES:
		# l'abscisse avance un peu plus vite que la distance dans un virage : sans importance ici
		var s: float = clampf(q.s + sens * d, 0.0, ch.longueur)
		var reste: float = absf(q.s + sens * d - s)
		var w := ch.point(s) + ch.tangente(s) * sens * reste - p
		axe.append(w.dot(droite))
	return {"lieu": AUTOROUTE if q.classe == "autoroute" else ROUTE, "demi": float(q.demi), "axe": axe, "route_s": -sens * float(q.s)}


## Les immeubles les plus proches dans le champ du miroir.
func _poser_immeubles(p: Vector2, cap: float) -> void:
	var l := immeubles(get_tree(), p, cap)
	var b := PackedVector4Array()
	var t := PackedVector4Array()
	b.resize(MAX_BLOCS)
	t.resize(MAX_BLOCS)
	for k in l.size():
		var a: AABB = l[k]
		var c := a.get_center()
		b[k] = Vector4(c.x, c.z, a.size.x * 0.5, a.size.z * 0.5)
		var col := teinte(a)
		t[k] = Vector4(col.r, col.g, col.b, a.end.y)
	materiau.set_shader_parameter("nb_blocs", l.size())
	materiau.set_shader_parameter("blocs", b)
	materiau.set_shader_parameter("teintes_blocs", t)


static func immeubles(arbre: SceneTree, p: Vector2, cap: float) -> Array[AABB]:
	var arriere := -Vector2(sin(cap), cos(cap))
	var droite := Vector2(-cos(cap), sin(cap))
	var l := []
	for c: Cachant in arbre.get_nodes_in_group(Cachant.GROUPE):
		for v in c.volumes:
			if absf(v.position.x - p.x) > PORTEE + 40.0 or absf(v.position.z - p.y) > PORTEE + 40.0 or v.size.y < 2.0:
				continue
			var m := Vector2(v.position.x + v.size.x * 0.5, v.position.z + v.size.z * 0.5) - p
			var r := (v.size.x + v.size.z) * 0.5
			var d := m.dot(arriere)
			if d + r > 2.0 and d < PORTEE and absf(m.dot(droite)) - r < maxf(d + r, 0.0) * COTE and not Rect2(v.position.x, v.position.z, v.size.x, v.size.z).has_point(p):
				l.append([d, v])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var o: Array[AABB] = []
	for k in mini(l.size(), MAX_BLOCS):
		o.append(l[k][1])
	return o


## Teinte de façade du quartier, toujours la même pour un même immeuble.
static func teinte(a: AABB) -> Color:
	var n := absi(roundi(a.position.x * 3.0) * 7 + roundi(a.position.z * 3.0) * 13)
	if n % 10 in [6, 7]:
		return Color(0.56, 0.3, 0.23).srgb_to_linear()      # brique
	var l: Array = Batiments.TEINTES[Batiments.ENDUIT]
	var c := (Monde.couleur(l[n % l.size()]) as Color).srgb_to_linear()
	return Color(pow(c.r, 1.5), pow(c.g, 1.5), pow(c.b, 1.5)) * 0.72      # le crépi, plus soutenu que sa couleur de base


## Les véhicules que montre le miroir, du plus proche au plus loin : {droite (m, côté droit du conducteur), distance (m, de l'œil à leur face la plus
## proche), largeur, hauteur, couleur, feux (0, 1, 2 : gyrophares), genre (0 voiture, 1 camion, 2 bus), dos}.
static func vehicules(jeu: Jeu, p: Vector2, cap: float, abrite := false) -> Array[Dictionary]:
	var arriere := -Vector2(sin(cap), cos(cap))
	var droite := Vector2(-cos(cap), sin(cap))
	var l: Array[Dictionary] = []
	var nuit := Partie.nuit > 0.5
	var ajouter := func(x: float, z: float, ry: float, lg: float, larg: float, haut: float, couleur: Color, feux: int, genre: int) -> void:
		var m := Vector2(x, z) - p
		var h := Vector2(sin(ry), cos(ry))
		var a := absf(h.dot(arriere))
		var d := m.dot(arriere) - (lg * a + larg * (1.0 - a)) * 0.5
		if d < 1.5 or d > PORTEE:
			return
		var vu := larg * a + lg * sqrt(maxf(0.0, 1.0 - a * a))      # de biais, on voit aussi son flanc
		var cote := m.dot(droite)
		if absf(cote) - vu * 0.5 > d * COTE:
			return
		l.append({"droite": cote, "distance": d, "largeur": vu, "hauteur": haut, "couleur": couleur, "feux": feux, "genre": genre, "dos": h.dot(arriere) > 0.0})
	if not abrite:
		var c := jeu.get_node_or_null("Circulation") as Circulation
		if c:
			for v in c.voitures:
				if v.on and absf(v.x - p.x) < PORTEE and absf(v.z - p.y) < PORTEE:
					ajouter.call(v.x, v.z, v.ry, v.L, v.W, float(v.modele.get("H", 1.46)), v.couleur, 1 if nuit else 0, 0)
			for b in c.bus.bus:
				ajouter.call(b.x, b.z, b.ry, b.L, b.W, CorpsBus.H, b.couleur, 1 if nuit else 0, 2)
		var t := jeu.get_node_or_null("TraficRegions") as TraficRegions
		if t:
			for v in t.voitures:
				if v.on and absf(v.x - p.x) < PORTEE and absf(v.z - p.y) < PORTEE:
					if v.queue > 0.0 and Vector2(sin(v.ry), cos(v.ry)).dot(arriere) > 0.0:      # semi-remorque vue de dos : c'est elle qu'on voit
						ajouter.call(v.rx, v.rz, v.rry, PoidsLourds.L_REMORQUE, v.W, 4.0, v.couleur, 1 if nuit else 0, 1)
						continue
					ajouter.call(v.x, v.z, v.ry, v.L, v.W, float(v.modele.get("H", 1.46)) if not v.lourd else 3.7, v.couleur, 1 if nuit else 0, 1 if v.lourd else 0)
		var police := jeu.get_node_or_null("Police") as Police
		if police:
			for u in police.unites:
				ajouter.call(u.x, u.z, float(u.obstacle.get("ry", 0.0)), u.L, u.W, 1.46, Color(0.82, 0.84, 0.86), 2 if u.lumieres else (1 if nuit else 0), 0)
	for v in jeu.voitures:
		if not is_instance_valid(v) or v == jeu.voiture_conduite or not v.is_visible_in_tree():
			continue
		var o := v.global_position
		if absf(o.x - p.x) < PORTEE and absf(o.z - p.y) < PORTEE and o.y < 3.0 and abrite == _sous_le_meme_toit(o, p):
			ajouter.call(o.x, o.z, v.physique.ry, v.physique.L, v.physique.W, _hauteur(v), _peinture(v), 1 if v.phares_allumes else 0, 0)
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	return l.slice(0, MAX_VUS)


static func _sous_le_meme_toit(o: Vector3, p: Vector2) -> bool:
	for g: Garage in Garage.par_zone.values():
		if is_instance_valid(g) and g.contient(Vector3(p.x, 0.5, p.y)):
			return g.contient(o)
	return false


static func _hauteur(v: Voiture) -> float:
	var S: FormeCaisse = v.carrosserie.modele.get("S") if v.carrosserie else null
	return S.H if S else 1.46


static func _peinture(v: Voiture) -> Color:
	var m := v.carrosserie.mat_caisse if v.carrosserie else null
	var c: Variant = m.get_shader_parameter("teinte") if m else null
	return (c as Color).srgb_to_linear() if c is Color else Color(0.4, 0.42, 0.45)
