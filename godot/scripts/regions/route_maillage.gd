class_name RouteMaillage
extends RefCounted
## Géométrie des routes des régions (js/45rn : surfaces des classes, giratoires, placettes ; js/45rt : ruban, pointillés,
## glissière, muret ; js/45rv : raccord avec la chaussée de la ville). Tout va dans trois SurfaceTool (chaussées et
## marquages, glissières et murets, bordures) puis en trois maillages ; les colliders (glissières, murets, îlots des
## giratoires) vont dans un StaticBody3D par lot de construction.

## Couleurs linéaires (les sommets ne sont pas convertis) ; enrobé et herbe comme dans sol.gdshader.
const ASPHALTE := Color(0.088, 0.088, 0.095, 1.0)
const ACCOTEMENT := Color(0.14, 0.14, 0.147, 1.0)   ## js/45rn : LIGHT (bande d'arrêt, accotement)
const BLANC := Color(0.86, 0.86, 0.82, 0.0)
const HERBE := Color(0.16, 0.28, 0.065, 0.0)
const BETON := Color(0.47, 0.46, 0.43, 0.0)
const TROTTOIR := Color(0.33, 0.315, 0.29, DALLES)
## Matières de route.gdshader, portées par l'alpha du sommet.
const SANS_VOIES := 0.75            ## enrobé d'une cour ou d'un carrefour
const DALLES := 0.25                ## trottoir et bordure
const Y_ROUTE := 0.035
const Y_MARQUE := 0.045

static var materiau_route: ShaderMaterial
static var materiau_metal: StandardMaterial3D
static var materiau_beton: StandardMaterial3D

var st_route := SurfaceTool.new()
var st_metal := SurfaceTool.new()
var st_beton := SurfaceTool.new()
var corps: StaticBody3D
var _vide := true


func _init() -> void:
	st_route.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_route.set_uv(Vector2.ZERO)
	st_metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_beton.begin(Mesh.PRIMITIVE_TRIANGLES)
	corps = StaticBody3D.new()
	corps.collision_layer = Outils3D.COUCHE_MURS
	corps.collision_mask = 0
	if materiau_route == null:
		materiau_route = ShaderMaterial.new()
		materiau_route.shader = load("res://scripts/regions/route.gdshader") as Shader
		materiau_route.set_shader_parameter("usure", Reglages.qualite > 0)
		materiau_metal = StandardMaterial3D.new()
		materiau_metal.vertex_color_use_as_albedo = true
		materiau_metal.metallic = 0.7
		materiau_metal.roughness = 0.35
		materiau_beton = StandardMaterial3D.new()
		materiau_beton.vertex_color_use_as_albedo = true
		materiau_beton.roughness = 0.9


## Construction abandonnée (partie fermée entre deux tranches) : le bloc de collisions n'est encore dans aucune scène.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and is_instance_valid(corps) and corps.get_parent() == null:
		corps.free()


## Les maillages et les colliders sous `parent` (renvoie le nombre de maillages).
func terminer(parent: Node3D, distance: float = 0.0) -> int:
	var n := 0
	for paire: Array in [[st_route, materiau_route, false], [st_metal, materiau_metal, true], [st_beton, materiau_beton, true]]:
		var st: SurfaceTool = paire[0]
		var m := st.commit()
		if m.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = paire[1]
		if st != st_route:      # glissières et murets : debout tout près de la voiture, les phares les brûlaient en blanc ; ils prennent leur lumière douce
			mi.layers = Carrosserie.COUCHE_VOITURES
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if paire[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if distance > 0.0:
			mi.visibility_range_end = distance
			mi.visibility_range_end_margin = 20.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(mi)
		n += 1
	if corps.get_child_count() > 0:
		parent.add_child(corps)
	else:
		corps.free()
	return n


# ═══════════ Primitives ═══════════

## Quadrilatère de la chaussée. `voies` : abscisses de a-b et de c-d, écarts à l'axe de a-d et de b-c ; sans elles, l'enrobé est
## celui d'une cour (repère du monde).
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, voies := Vector4.INF) -> void:
	var ua := Vector2(a.x, a.z)
	var ub := Vector2(b.x, b.z)
	var uc := Vector2(c.x, c.z)
	var ud := Vector2(d.x, d.z)
	if voies.is_finite():
		ua = Vector2(voies.x, voies.z)
		ub = Vector2(voies.x, voies.w)
		uc = Vector2(voies.y, voies.w)
		ud = Vector2(voies.y, voies.z)
	elif col.a > SANS_VOIES:
		col.a = SANS_VOIES
	st_route.set_color(col)
	st_route.set_normal(Vector3.UP)
	# face vers le haut (normale +y), sens horaire vu de dessus comme Outils3D.st_boite
	_sommet(a, ua)
	if (b - a).cross(d - a).y < 0.0:
		_sommet(b, ub)
		_sommet(c, uc)
		_sommet(a, ua)
		_sommet(c, uc)
		_sommet(d, ud)
	else:
		_sommet(c, uc)
		_sommet(b, ub)
		_sommet(a, ua)
		_sommet(d, ud)
		_sommet(c, uc)


func _sommet(p: Vector3, uv: Vector2) -> void:
	st_route.set_uv(uv)
	st_route.add_vertex(p)


## Ruban le long d'un chemin : bandes [a, b, y, couleur] (décalages à droite du sens de parcours). Le dessin de l'enrobé attend
## l'axe entre deux voies de 3,5 m : cinquième valeur d'une bande, sa position quand ce n'est pas celle du chemin.
func ruban(ch: Chemin, bandes: Array, s0: float, s1: float, pas: float = 10.0) -> void:
	# chaque route commence ailleurs dans le tirage de l'usure
	var depart := roundf(fposmod(ch.pts[0].x * 7.3 + ch.pts[0].y * 3.1, 900.0))
	var u := 0.0
	# un seul calcul d'axe et de normale par abscisse, partagé par toutes les bandes
	var axe0 := Vector2.ZERO
	var nor0 := Vector2.ZERO
	var premier := true
	for s in ch.stations(pas, s0, s1):
		var q := ch.a(s)
		var t := ch.tangente(s)
		var axe: Vector2 = q.p
		var nor := Vector2(-t.y, t.x) / maxf(0.55, t.dot(q.t))
		if not premier:
			for b: Array in bandes:
				var o0: float = b[0]
				var o1: float = b[1]
				var y: float = b[2]
				var p0 := axe0 + nor0 * o0
				var p1 := axe0 + nor0 * o1
				var q0 := axe + nor * o0
				var q1 := axe + nor * o1
				var axe_voies: float = b[4] if b.size() > 4 else 0.0
				_quad(Vector3(p0.x, y, p0.y), Vector3(p1.x, y, p1.y), Vector3(q1.x, y, q1.y), Vector3(q0.x, y, q0.y), b[3],
					Vector4(depart + u, depart + s, o0 - axe_voies, o1 - axe_voies))
		premier = false
		u = s
		axe0 = axe
		nor0 = nor
	_vide = false


## Pointillés : traits de `long` m tous les `periode` m, centrés sur le décalage `o`.
func pointilles(ch: Chemin, o: float, larg: float, long: float, periode: float, s0: float, s1: float) -> void:
	var s := s0 + fmod(periode - fmod(s0, periode), periode)
	while s + long < s1:
		ruban(ch, [[o - larg * 0.5, o + larg * 0.5, Y_MARQUE, BLANC]], s, s + long, long)
		s += periode


## Boîte orientée (segment a → b à la hauteur y, largeur, épaisseur) dans un SurfaceTool à couleurs de sommets.
func _poutre(st: SurfaceTool, a: Vector2, b: Vector2, y0: float, y1: float, larg: float, col: Color) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.05:
		return
	var c := (a + b) * 0.5
	var xf := Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(c.x, (y0 + y1) * 0.5, c.y))
	_pave(st, xf.origin, xf.basis.x * larg * 0.5, xf.basis.y * (y1 - y0) * 0.5, xf.basis.z * l * 0.5, col)


## Boîte penchée dans sa longueur : de la hauteur ya au-dessus de a à yb au-dessus de b.
func _poutre_penchee(st: SurfaceTool, a: Vector2, b: Vector2, ya: float, yb: float, haut: float, larg: float, col: Color) -> void:
	var p := Vector3(a.x, ya, a.y)
	var q := Vector3(b.x, yb, b.y)
	var z := (q - p).normalized()
	var x := Vector3.UP.cross(z).normalized()
	_pave(st, (p + q) * 0.5, x * larg * 0.5, z.cross(x) * haut * 0.5, (q - p) * 0.5, col)


## Six faces d'un pavé de demi-axes x, y, z. Sommets écrits directement (des milliers de poteaux : un maillage intermédiaire par poutre
## coûtait trop cher).
func _pave(st: SurfaceTool, centre: Vector3, x: Vector3, y: Vector3, z: Vector3, col: Color) -> void:
	st.set_color(col)
	for f: Array in [[x, y, z], [-x, z, y], [y, z, x], [-y, x, z], [z, x, y], [-z, y, x]]:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var m := centre + n
		st.set_normal(n.normalized())
		for p: Vector3 in [m - u - v, m + u + v, m + u - v, m - u - v, m - u + v, m + u + v]:
			st.add_vertex(p)


## Poutre, poteau et câble dans le lot des bétons (couleurs sRGB) : clôtures, lignes, bêtes… sans un nœud par pièce.
func poutre(a: Vector2, b: Vector2, y0: float, y1: float, larg: float, col: Color) -> void:
	_poutre(st_beton, a, b, y0, y1, larg, col.srgb_to_linear())


func poteau(p: Vector2, h: float, larg: float, col: Color) -> void:
	_poutre(st_beton, p - Vector2(0, larg * 0.5), p + Vector2(0, larg * 0.5), 0.0, h, larg, col.srgb_to_linear())


## Fin ruban vertical entre deux hauteurs (câble tendu), visible des deux côtés.
func cable(a: Vector2, ya: float, b: Vector2, yb: float) -> void:
	var n := Vector3(-(b.y - a.y), 0, b.x - a.x).normalized()
	st_beton.set_color(Color(0.02, 0.02, 0.02))
	var p := [Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), Vector3(b.x, yb + 0.04, b.y), Vector3(a.x, ya + 0.04, a.y)]
	for o: Array in [[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]]:
		st_beton.set_normal(n)
		for i: int in o:
			st_beton.add_vertex(p[i])
		n = -n


func _collision(a: Vector2, b: Vector2, h: float, larg: float) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.1:
		return
	var f := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(larg, h, l)
	f.shape = bs
	var c := (a + b) * 0.5
	f.transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(c.x, h * 0.5, c.y))
	corps.add_child(f)


## Glissière métallique (js/45rt : rail) au décalage o : lisse, poteaux tous les 4 m, collider.
## `debut`, `fin` : bouts libres, abaissés jusqu'au sol (une lisse coupée net flottait au bord de la route).
func glissiere(ch: Chemin, o: float, s0: float, s1: float, debut: bool = false, fin: bool = false) -> void:
	var gris := Color(0.72, 0.74, 0.76)
	var pente := minf(6.0, (s1 - s0) * 0.3)
	var a0 := s0 + (pente if debut else 0.0)
	var a1 := s1 - (pente if fin else 0.0)
	if debut:
		_poutre_penchee(st_metal, ch.pos(s0, o), ch.pos(a0, o), 0.05, 0.7, 0.3, 0.08, gris)
		_collision(ch.pos(s0, o), ch.pos(a0, o), 1.0, 0.3)
	if fin:
		_poutre_penchee(st_metal, ch.pos(a1, o), ch.pos(s1, o), 0.7, 0.05, 0.3, 0.08, gris)
		_collision(ch.pos(a1, o), ch.pos(s1, o), 1.0, 0.3)
	var st := ch.stations(8.0, a0, a1)
	for i in st.size() - 1:
		var a := ch.pos(st[i], o)
		var b := ch.pos(st[i + 1], o)
		_poutre(st_metal, a, b, 0.55, 0.85, 0.08, gris)
		_collision(a, b, 1.0, 0.3)
	var s := a0
	while s < a1:
		var p := ch.pos(s, o + (0.1 if o > 0.0 else -0.1))
		_poutre(st_metal, p - Vector2(0.06, 0), p + Vector2(0.06, 0), 0.0, 0.8, 0.1, Color(0.5, 0.52, 0.55))
		s += 4.0
	s = a0 + 8.0
	while s < a1:
		_catadioptre(ch.pos(s, o - signf(o) * 0.02), ch.tangente(s), 0.96)
		s += 16.0


const CATADIOPTRE := 0.05          ## matière (alpha) de route.gdshader

## Petit réflecteur debout en travers de la route, vu des deux côtés.
func _catadioptre(p: Vector2, sens: Vector2, y: float) -> void:
	var t := sens.orthogonal() * 0.06
	var q: Array[Vector3] = [Vector3(p.x - t.x, y - 0.08, p.y - t.y), Vector3(p.x + t.x, y - 0.08, p.y + t.y), Vector3(p.x + t.x, y + 0.08, p.y + t.y), Vector3(p.x - t.x, y + 0.08, p.y - t.y)]
	var c := Color(0.95, 0.9, 0.75, CATADIOPTRE)
	_quad(q[0], q[1], q[2], q[3], c)
	_quad(q[3], q[2], q[1], q[0], c)


## Bout de muret en biseau, de a (pleine hauteur) à b (au sol).
func _museau(a: Vector2, b: Vector2, h: float, larg: float, col: Color) -> void:
	var t := (b - a).normalized().orthogonal() * larg * 0.5
	var a0 := Vector3(a.x - t.x, 0.0, a.y - t.y)
	var a1 := Vector3(a.x + t.x, 0.0, a.y + t.y)
	var haut := Vector3(0, h, 0)
	var b0 := Vector3(b.x - t.x * 0.4, 0.05, b.y - t.y * 0.4)
	var b1 := Vector3(b.x + t.x * 0.4, 0.05, b.y + t.y * 0.4)
	var centre := Vector3((a.x + b.x) * 0.5, 0.1, (a.y + b.y) * 0.5)
	st_beton.set_color(col)
	for tri: Array in [[a0 + haut, a1 + haut, b1], [a0 + haut, b1, b0], [a0, a0 + haut, b0], [a1, a1 + haut, b1]]:
		var n := ((tri[1] - tri[0]) as Vector3).cross(tri[2] - tri[0]).normalized()
		var ordre: Array = tri
		if n.dot((tri[0] + tri[1] + tri[2]) / 3.0 - centre) < 0.0:
			n = -n
			ordre = [tri[0], tri[2], tri[1]]
		st_beton.set_normal(n)
		for p: Vector3 in [ordre[0], ordre[2], ordre[1]]:          # sens horaire vu de dehors
			st_beton.add_vertex(p)
	_collision(a, b, h * 0.6, larg)


## Muret de béton (js/45rt : wall) centré sur o.
func muret(ch: Chemin, o: float, h: float, larg: float, s0: float, s1: float, col: Color = Color(0.5, 0.49, 0.46)) -> void:
	var st := ch.stations(10.0, s0, s1)
	for i in st.size() - 1:
		var a := ch.pos(st[i], o)
		var b := ch.pos(st[i + 1], o)
		_poutre(st_beton, a, b, 0.0, h, larg, col)
		_collision(a, b, h, larg)


# ═══════════ Surfaces des classes (js/45rn : SURF) ═══════════

## Morceau [s0, s1] d'un tronçon au décalage o, arrêté au bord des giratoires : les routes y entrent de trois mètres sous
## l'enrobé de l'anneau, mais ni un trait, ni un trottoir, ni un muret ne doit mordre dessus. `retrait` : marge (m).
func _hors_anneau(e: Dictionary, s0: float, s1: float, o: float, retrait: float = 0.1) -> Vector2:
	var ch: Chemin = e.chemin
	for g in Reseau.principal().giratoires:
		var c := Vector2(g.cx, g.cz)
		var r: float = float(g.ro) + retrait
		if (e.a.genre == "branche" and s0 < 20.0 and c.distance_to(Vector2(e.a.x, e.a.z)) < r):
			while s0 < 20.0 and ch.pos(s0, o).distance_to(c) < r:
				s0 += 0.1
		if (e.b.genre == "branche" and s1 > ch.longueur - 20.0 and c.distance_to(Vector2(e.b.x, e.b.z)) < r):
			while s1 > ch.longueur - 20.0 and ch.pos(s1, o).distance_to(c) < r:
				s1 -= 0.1
	return Vector2(s0, s1)


## Traits continus [o0, o1] le long d'un tronçon.
func _lignes(e: Dictionary, lignes: Array, s0: float, s1: float, pas: float = 10.0) -> void:
	for l: Array in lignes:
		var b := _hors_anneau(e, s0, s1, (float(l[0]) + float(l[1])) * 0.5)
		ruban(e.chemin, [[l[0], l[1], Y_MARQUE, BLANC]], b.x, b.y, pas)


func _axe_pointille(e: Dictionary, o: float, larg: float, periode: float, s0: float, s1: float) -> void:
	var b := _hors_anneau(e, s0, s1, o, 0.6)
	pointilles(e.chemin, o, larg, 3.0, periode, b.x, b.y)

## Chaussée d'un tronçon entre les abscisses s0 et s1.
func surface(e: Dictionary, s0: float = 0.0, s1: float = -1.0) -> void:
	if s1 < 0.0:
		s1 = e.longueur
	s0 = maxf(maxf(float(e.coupe_a), float(e.surface_a)), s0)
	s1 = minf(float(e.longueur) - float(e.coupe_b), s1)
	if s1 - s0 < 0.5:
		return
	var ch: Chemin = e.chemin
	match String(e.classe):
		"autoroute":
			_autoroute(e, ch, s0, s1)
		"nationale":
			_deux_sens(e, ch, s0, s1, 3.4, 1.0)
		"dep":
			_deux_sens(e, ch, s0, s1, 3.0, 0.6)
		"rue":
			_rue(e, ch, s0, s1)
		"chemin":
			ruban(ch, [[-2.1, 2.1, Y_ROUTE, Color(0.68, 0.6, 0.48, 0.0)]], s0, s1)
		"bretelle":
			var une_voie := Color(ASPHALTE, SANS_VOIES)
			ruban(ch, [[-3.6, 3.6, Y_ROUTE, une_voie], [3.6, 4.4, Y_ROUTE, ACCOTEMENT], [-4.4, -3.6, Y_ROUTE, ACCOTEMENT]], s0, s1, 8.0)
			_lignes(e, [[-3.5, -3.38], [3.38, 3.5]], s0, s1, 8.0)


func _autoroute(e: Dictionary, ch: Chemin, s0: float, s1: float) -> void:
	var bandes: Array = [[-2.0, 2.0, Y_ROUTE - 0.005, HERBE]]
	for sd: float in [1.0, -1.0]:
		for b: Array in [[2.0, 2.6, ACCOTEMENT], [2.6, 9.6, ASPHALTE], [9.6, 12.0, ACCOTEMENT]]:
			var x: float = b[0] * sd
			var y: float = b[1] * sd
			bandes.append([minf(x, y), maxf(x, y), Y_ROUTE, b[2], sd * 6.1])
	ruban(ch, bandes, s0, s1)
	var lignes: Array = []
	for sd: float in [1.0, -1.0]:
		lignes.append([sd * 2.6 - 0.1, sd * 2.6 + 0.1])
		lignes.append([sd * 9.6 - 0.1, sd * 9.6 + 0.1])
	_lignes(e, lignes, s0, s1)
	for sd: float in [1.0, -1.0]:
		_axe_pointille(e, sd * 6.1, 0.15, 9.0, s0, s1)
	var debut := _est_debut(e, s0)
	var fin := _est_fin(e, s1)
	var beton := Color(0.5, 0.49, 0.46)
	var m := _hors_anneau(e, s0, s1, 0.0, 1.0)
	muret(ch, 0.0, 0.85, 0.55, m.x + (4.0 if debut else 0.0), m.y - (4.0 if fin else 0.0))
	if debut:
		_museau(ch.pos(m.x + 4.0, 0.0), ch.pos(m.x + 0.5, 0.0), 0.85, 0.55, beton)
	if fin:
		_museau(ch.pos(m.y - 4.0, 0.0), ch.pos(m.y - 0.5, 0.0), 0.85, 0.55, beton)
	for sd: float in [1.0, -1.0]:
		_glissiere_cote(e, ch, sd, 12.7, s0, s1)


## Le tronçon est construit par tranches : celle-ci touche-t-elle le premier, ou le dernier, de ses bouts ?
func _est_debut(e: Dictionary, s0: float) -> bool:
	return s0 <= maxf(float(e.coupe_a), float(e.surface_a)) + 0.5


func _est_fin(e: Dictionary, s1: float) -> bool:
	return s1 >= float(e.longueur) - float(e.coupe_b) - 0.5


## Glissière d'un côté, avec ses trouées (e.trous_glissieres[côté] = [Vector2(s0, s1)…]).
func _glissiere_cote(e: Dictionary, ch: Chemin, sd: float, o: float, s0: float, s1: float) -> void:
	var debut := _est_debut(e, s0)
	var fin := _est_fin(e, s1)
	var bouts := _hors_anneau(e, s0, s1, sd * o, 0.6)
	s0 = bouts.x
	s1 = bouts.y
	var a := s0
	var trous: Array = ((e.trous_glissieres as Dictionary).get(int(sd), []) as Array).duplicate()
	for q in Monde.zones_du_type("garage"):              # l'entrée d'un garage : sans trouée, on ne pouvait ni y entrer ni en sortir
		var x: Dictionary = Reseau.principal().plus_proche(q.entree.x, q.entree.y, 40.0) if q.region != "" else {}
		if x.has("troncon") and is_same(x.troncon, e) and float(x.o) * sd > 0.0:
			trous.append(Vector2(float(x.s) - Monde.entree_libre(q), float(x.s) + Monde.entree_libre(q)))
	trous.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x)
	for t: Vector2 in trous:
		if t.y <= s0 or t.x >= s1:
			continue
		if t.x > a + 1.0:
			glissiere(ch, sd * o, a, t.x, a > s0 or debut, true)
		a = maxf(a, t.y)
	if s1 > a + 1.0:
		glissiere(ch, sd * o, a, s1, a > s0 or debut, fin)


func _deux_sens(e: Dictionary, ch: Chemin, s0: float, s1: float, w: float, accot: float) -> void:
	ruban(ch, [[-w, w, Y_ROUTE, ASPHALTE], [w, w + accot, Y_ROUTE, ACCOTEMENT], [-w - accot, -w, Y_ROUTE, ACCOTEMENT]], s0, s1, 8.0)
	_lignes(e, [[-w + 0.15, -w + 0.27], [w - 0.27, w - 0.15]], s0, s1, 8.0)
	_axe_pointille(e, 0.0, 0.14, 9.0, s0, s1)
	if e.glissieres:
		for sd: float in [1.0, -1.0]:
			_glissiere_cote(e, ch, sd, w + accot + 0.8, s0, s1)


func _rue(e: Dictionary, ch: Chemin, s0: float, s1: float) -> void:
	var bordure := Color(BETON, DALLES)
	ruban(ch, [[-3.5, 3.5, Y_ROUTE, ASPHALTE]], s0, s1, 12.0)
	for sd: float in [1.0, -1.0]:
		var pres := _hors_anneau(e, s0, s1, sd * 3.5)
		var loin := _hors_anneau(e, s0, s1, sd * 6.1)
		ruban(ch, [[minf(sd * 3.55, sd * 6.1), maxf(sd * 3.55, sd * 6.1), 0.13, TROTTOIR],
			[minf(sd * 3.5, sd * 3.75), maxf(sd * 3.5, sd * 3.75), 0.15, bordure]], pres.x, pres.y, 12.0)
		# faces verticales : bordure côté chaussée, chant du trottoir côté jardins
		_chant(ch, sd * 3.5, 0.15, -sd, pres.x, pres.y, BETON * 0.9)
		_chant(ch, sd * 6.1, 0.13, sd, loin.x, loin.y, BETON * 0.8)
		# bouts du trottoir, en biais le long d'un giratoire (fermés par l'angle du carrefour quand il y en a un)
		for bout: Vector3 in [Vector3(pres.x, loin.x, -1.0), Vector3(pres.y, loin.y, 1.0)]:
			var a := ch.pos(bout.x, sd * 3.5)
			var b := ch.pos(bout.y, sd * 6.1)
			_triangle(a, ch.pos(bout.x, sd * 6.1), b, 0.13, TROTTOIR)
			_face(a, b, 0.13, a + ch.tangente(bout.x) * bout.z * 9.0, BETON * 0.8)
	_axe_pointille(e, 0.0, 0.13, 7.0, s0, s1)


## Dalle plate d'un seul tenant (sol d'une cour, d'un quai).
func dalle(r: Rect2, y: float, col: Color) -> void:
	if Regions.instance:
		Regions.instance.paves.append(r)
	_quad(Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), col)


const COUR := 9.0              ## m de profondeur devant la façade
const ALLEE := 7.0

## Cour d'un garage : enrobé devant toute la façade, puis une allée jusqu'à la route, par un côté sans maison (sans elle, l'herbe venait
## sous les portes). `maisons` : volumes des bâtiments de la région,
## `pieds` : arbres et poteaux.
func cour_de_garage(q: Dictionary, reseau: Reseau, maisons: Array[AABB], pieds: Array[Vector2]) -> void:
	for r in emprise_cour(q, reseau, maisons, pieds):
		dalle(r, 0.02, Color(0.15, 0.15, 0.155, 1.0))


const PISTE := Vector2(12.5, 18.0)       ## demi-largeur et profondeur de la piste d'une station (son auvent : DecorRegion.station)


## Piste d'une station-service : enrobé sous l'auvent et devant la boutique, puis l'allée jusqu'à la route.
func piste_de_station(q: Dictionary, reseau: Reseau, maisons: Array[AABB], pieds: Array[Vector2]) -> void:
	for r in emprise_cour(q, reseau, maisons, pieds, PISTE):
		dalle(r, 0.03, Color(0.15, 0.15, 0.155, 1.0))


## Entre une station de la région et la route : ni clôture, ni herbe haute.
static func devant_une_station(region: String, p: Vector2) -> bool:
	for q in Monde.zones():
		if q.region == region and q.type == "station":
			var n: Vector2 = -(q.n as Vector2)
			if _bande(q.entree, Vector2(absf(n.y), absf(n.x)) * PISTE.x, n, 0.0, 45.0).has_point(p):
				return true
	return false


## `taille` : demi-largeur et profondeur de la cour ; par défaut, celle d'un garage.
static func emprise_cour(q: Dictionary, reseau: Reseau, maisons: Array[AABB], pieds: Array[Vector2], taille := Vector2.ZERO) -> Array[Rect2]:
	var n: Vector2 = -(q.n as Vector2)          # vers la route
	var t := Vector2(absf(n.y), absf(n.x))
	var e: Vector2 = q.entree
	var demi := taille.x if taille.x > 0.0 else float(q.w) * 0.5 + 1.0
	var fond := taille.y if taille.y > 0.0 else COUR
	var l: Array[Rect2] = [_bande(e, t * demi, n, 0.0, fond)]
	for x: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.0, -1.0]:
		var c := e + t * x * (demi - ALLEE * 0.5)
		var long := fond
		while long < 45.0 and reseau.plus_proche(c.x + n.x * long, c.y + n.y * long).is_empty():
			long += 0.5
		if long >= 45.0:
			continue
		var allee := _bande(c, t * ALLEE * 0.5, n, fond, long)
		if not maisons.any(func(m: AABB) -> bool: return allee.grow(0.5).intersects(Rect2(m.position.x, m.position.z, m.size.x, m.size.z))) \
				and not pieds.any(func(p: Vector2) -> bool: return allee.grow(0.6).has_point(p)):
			l.append(allee)
			break
	return l


static func _bande(c: Vector2, demi: Vector2, n: Vector2, de: float, a: float) -> Rect2:
	return Rect2(c - demi + n * de, Vector2.ZERO).expand(c + demi + n * de).expand(c + demi + n * a)


## Face verticale du sol à la hauteur h, au décalage o, tournée vers la droite (vers = 1) ou la gauche (−1) du chemin.
func _chant(ch: Chemin, o: float, h: float, vers: float, s0: float, s1: float, col: Color) -> void:
	var st := ch.stations(12.0, s0, s1)
	for i in st.size() - 1:
		_face(ch.pos(st[i], o), ch.pos(st[i + 1], o), h, ch.pos(st[i], o + vers), col)


## Raccord avec la ville (js/45rv) : la chaussée de 14 m de la ville se resserre sur la largeur de la nationale.
func raccord_ville(e: Dictionary) -> void:
	var ch: Chemin = e.chemin
	var l: float = e.surface_a
	if l <= 0.0:
		return
	var st := ch.stations(5.0, 0.0, l)
	var w_fin := 4.4
	for i in st.size() - 1:
		var k0 := st[i] / l
		var k1 := st[i + 1] / l
		var w0 := lerpf(7.0, w_fin, k0 * k0 * (3.0 - 2.0 * k0))
		var w1 := lerpf(7.0, w_fin, k1 * k1 * (3.0 - 2.0 * k1))
		var a0 := ch.pos(st[i], -w0)
		var b0 := ch.pos(st[i], w0)
		var a1 := ch.pos(st[i + 1], -w1)
		var b1 := ch.pos(st[i + 1], w1)
		_quad(Vector3(a0.x, Y_ROUTE, a0.y), Vector3(b0.x, Y_ROUTE, b0.y), Vector3(b1.x, Y_ROUTE, b1.y), Vector3(a1.x, Y_ROUTE, a1.y), ASPHALTE)
	pointilles(ch, 0.0, 0.14, 3.0, 9.0, 0.0, l)


## Placette de carrefour (js/45rn : nodePatch) : disque d'enrobé ; entre des rues, l'enrobé va jusqu'à chaque bouche et les
## trottoirs tournent l'angle (le disque laissait l'herbe couper la chaussée).
func placette(n: Dictionary) -> void:
	var bras := _bras(n)
	if bras.size() >= 3 and bras.any(func(b: Dictionary) -> bool: return b.rue):
		_carrefour(Vector2(n.x, n.z), bras)
		return
	# simple jonction : juste de quoi combler l'angle, sans déborder sur l'herbe
	var r: float = float(n.degage) if n.has("jonction") else maxf(float(n.degage), 6.0)
	var c := Vector2(n.x, n.z)
	for i in 16:
		_triangle(c, c + Vector2.from_angle(TAU * i / 16.0) * r, c + Vector2.from_angle(TAU * (i + 1) / 16.0) * r, Y_ROUTE - 0.002, ASPHALTE)


const DEMI_CHAUSSEE := {"rue": 3.5, "dep": 3.6, "nationale": 4.4, "chemin": 2.1, "bretelle": 4.4, "autoroute": 12.6}

## Bouches des tronçons d'un nœud, dans l'ordre des angles : {p : milieu, d : direction qui s'éloigne, g : vers le bras suivant, w, rue}.
func _bras(n: Dictionary) -> Array[Dictionary]:
	var bras: Array[Dictionary] = []
	for id: String in n.troncons:
		var e := Reseau.principal().troncon_id(id)
		var ch: Chemin = e.chemin
		for bout in 2:
			if (e.a if bout == 0 else e.b) != n:
				continue
			var s: float = float(e.coupe_a) if bout == 0 else float(e.longueur) - float(e.coupe_b)
			var d := ch.tangente(s) * (1.0 if bout == 0 else -1.0)
			bras.append({"p": ch.point(s), "d": d, "g": Vector2(-d.y, d.x), "w": DEMI_CHAUSSEE[e.classe], "rue": e.classe == "rue"})
	bras.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.d as Vector2).angle() < (b.d as Vector2).angle())
	return bras


func _carrefour(c: Vector2, bras: Array[Dictionary]) -> void:
	var bordure := Color(BETON, DALLES)
	for i in bras.size():
		var a := bras[i]
		var b := bras[(i + 1) % bras.size()]
		var de: Vector2 = a.p + a.g * a.w
		var vers: Vector2 = b.p - b.g * b.w
		_triangle(c, a.p - a.g * a.w, de, Y_ROUTE, ASPHALTE)
		# bord de la chaussée d'une bouche à la suivante : arrondi dans un angle, droit en face d'une rue qui débouche
		var droit := absf((a.d as Vector2).cross(b.d)) < 0.3
		var coin: Vector2 = (de + vers) * 0.5
		if not droit:
			coin = Geometry2D.line_intersects_line(de, a.d, vers, b.d)
		var pas := 1 if droit else 6
		var bord := PackedVector2Array()
		for k in pas + 1:
			var t := float(k) / pas
			bord.append(de.lerp(coin, t).lerp(coin.lerp(vers, t), t))
		var loin_a: Vector2 = a.p + a.g * 6.1
		var loin_b: Vector2 = b.p - b.g * 6.1
		for k in pas:
			_triangle(c, bord[k], bord[k + 1], Y_ROUTE, ASPHALTE)
			if not (a.rue and b.rue):
				continue
			var l0 := loin_a.lerp(loin_b, float(k) / pas)
			var l1 := loin_a.lerp(loin_b, float(k + 1) / pas)
			var m0 := bord[k].move_toward(l0, 0.25)
			var m1 := bord[k + 1].move_toward(l1, 0.25)
			_triangle(bord[k], bord[k + 1], m1, 0.15, bordure)
			_triangle(bord[k], m1, m0, 0.15, bordure)
			_triangle(m0, m1, l1, 0.13, TROTTOIR)
			_triangle(m0, l1, l0, 0.13, TROTTOIR)
			_face(bord[k], bord[k + 1], 0.15, c, BETON * 0.9)
			if l0.distance_to(l1) > 0.1:
				_face(l0, l1, 0.13, l0 * 2.0 - m0, BETON * 0.8)


## Triangle de sol à la hauteur y, tourné vers le haut, texturé dans le repère du monde.
func _triangle(a: Vector2, b: Vector2, c: Vector2, y: float, col: Color) -> void:
	var aire := (b - a).cross(c - a)
	if absf(aire) < 0.0001:
		return
	st_route.set_color(Color(col, minf(col.a, SANS_VOIES)))
	st_route.set_normal(Vector3.UP)
	for p: Vector2 in ([a, b, c] if aire > 0.0 else [a, c, b]):
		_sommet(Vector3(p.x, y, p.y), p)


## Face verticale du sol à la hauteur h entre p et q, tournée vers le point `vu`.
func _face(p: Vector2, q: Vector2, h: float, vu: Vector2, col: Color) -> void:
	var n := Vector2(-(q.y - p.y), q.x - p.x).normalized()
	if n.dot(vu - p) < 0.0:
		n = -n
		var x := p
		p = q
		q = x
	col.a = 0.0
	st_route.set_color(col)
	st_route.set_normal(Vector3(n.x, 0, n.y))
	var a := Vector3(p.x, 0, p.y)
	var b := Vector3(q.x, 0, q.y)
	var c := Vector3(q.x, h, q.y)
	var d := Vector3(p.x, h, p.y)
	# sens horaire vu de face
	for v: Vector3 in ([a, b, c, a, c, d] if (b - a).cross(c - a).dot(Vector3(n.x, 0, n.y)) < 0.0 else [a, c, b, a, d, c]):
		st_route.add_vertex(v)


## Giratoire (js/45rn : hubSurface) : anneau, marquages, bordure surélevée, îlot bombé, collider de l'îlot.
func giratoire(h: Dictionary) -> void:
	# un rien plus haut que les routes, qui entrent dessous : deux enrobés au même niveau scintillaient
	_couronne(h, float(h.ri), float(h.ro), Y_ROUTE + 0.004, ASPHALTE, 0.0, TAU, 72)


## Marquages et bordure intérieure de l'anneau.
func giratoire_marques(h: Dictionary) -> void:
	var ri: float = h.ri
	var ro: float = h.ro
	var rr: float = h.rr
	# ligne de rive, ouverte à chaque route : « cédez le passage » devant les voies qui entrent, rien devant celles qui sortent
	const PAS := 480
	var bouches := _bouches(h)
	for i in PAS:
		var a := TAU * (i + 0.5) / PAS
		var devant := _devant(bouches, Vector2(h.cx, h.cz) + Vector2.from_angle(a) * (ro - 0.5))
		if devant == 0:
			_couronne(h, ro - 0.6, ro - 0.45, Y_MARQUE, BLANC, a - PI / PAS, a + PI / PAS, 1)
		elif devant == 1 and i % 2 == 0:
			_couronne(h, ro - 0.75, ro - 0.35, Y_MARQUE, BLANC, a - PI / PAS, a + PI / PAS, 1)
	_couronne(h, ri + 0.45, ri + 0.6, Y_MARQUE, BLANC, 0.0, TAU, 72)
	_couronne(h, ri - 1.0, ri, 0.14, BETON, 0.0, TAU, 48)
	var n := roundi(TAU * rr / 5.0)
	for i in n:
		var a := TAU * i / n
		_couronne(h, rr - 0.075, rr + 0.075, Y_MARQUE, BLANC, a, a + 2.5 / rr, 1)


## Routes qui débouchent sur un giratoire : [point, direction qui s'en éloigne, demi-chaussée, demi-largeur sans voie qui entre].
func _bouches(h: Dictionary) -> Array[Array]:
	var l: Array[Array] = []
	var r := Reseau.principal()
	for b: Dictionary in h.branches:
		var n: Dictionary = r.noeuds[b.noeud]
		for id: String in n.troncons:
			var e := r.troncon_id(id)
			var debut: bool = e.a == n
			var t := (e.chemin as Chemin).tangente(0.0 if debut else float(e.longueur)) * (1.0 if debut else -1.0)
			l.append([Vector2(n.x, n.z), t, {"autoroute": 9.6, "nationale": 3.2, "dep": 2.8}.get(e.classe, 3.5), 2.6 if e.classe == "autoroute" else 0.0])
	return l


## Point du bord de l'anneau : 0 entre les routes, 1 devant une voie qui entre, 2 devant une voie qui sort ou un terre-plein.
func _devant(bouches: Array[Array], p: Vector2) -> int:
	for b in bouches:
		var q: Vector2 = p - b[0]
		var t: Vector2 = b[1]
		var o := q.dot(Vector2(-t.y, t.x))         # > 0 : à droite en sortant de l'anneau
		if q.dot(t) > -3.0 and absf(o) < float(b[2]):
			return 1 if o < -float(b[3]) else 2
	return 0


## Couronne plate autour du centre du giratoire, entre les rayons r0 et r1 et les angles a0 et a1.
func _couronne(h: Dictionary, r0: float, r1: float, y: float, col: Color, a0: float, a1: float, n: int) -> void:
	var c := Vector3(h.cx, y, h.cz)
	var u := Vector3(cos(a0), 0, sin(a0))
	for i in n:
		var a := lerpf(a0, a1, float(i + 1) / n)
		var v := Vector3(cos(a), 0, sin(a))
		_quad(c + u * r0, c + u * r1, c + v * r1, c + v * r0, col)
		u = v


## Suite du giratoire : bordure en béton, collider et pelouse bombée de l'îlot.
func giratoire_ilot(h: Dictionary) -> void:
	var c := Vector2(h.cx, h.cz)
	var ri: float = h.ri
	for i in 36:
		var a0 := TAU * i / 36.0
		var a1 := TAU * (i + 1) / 36.0
		var p0 := c + Vector2(cos(a0), sin(a0)) * (ri - 0.75)
		var p1 := c + Vector2(cos(a1), sin(a1)) * (ri - 0.75)
		_poutre(st_beton, p0, p1, 0.0, 0.42, 0.5, BETON)
		_collision(p0, p1, 0.6, 0.6)
	# îlot : pelouse bombée
	var r := ri - 1.0
	for i in 24:
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		var A := Vector3(c.x + cos(a0) * r, 0.4, c.y + sin(a0) * r)
		var B := Vector3(c.x + cos(a1) * r, 0.4, c.y + sin(a1) * r)
		var C := Vector3(c.x, 0.9, c.y)
		var nrm := (B - A).cross(C - A).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		for p: Vector3 in [A, C, B] if (C - A).cross(B - A).dot(nrm) < 0.0 else [A, B, C]:
			st_route.set_color(HERBE)
			st_route.set_normal(nrm)
			st_route.add_vertex(p)
