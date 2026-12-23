class_name Voiture3dBE
extends RefCounted
## Modèle 3D d'une voiture conçue par le joueur (portage de js/24 buildCar3D) : la silhouette du dessin de profil, balayée sur la largeur
## avec des épaules arrondies et une forme en plan propre à chaque style, vitrage, roues, phares, pare-chocs, ailes, aérodynamique.
##
##   var n := Voiture3dBE.creer(conception)      nœud en mètres, sol à y = 0, avant vers +Z, centré sur la longueur
##
## Une centaine de millisecondes au plus ; un maillage par matériau (8 à 12 appels de rendu).

const LARGEURS := {"hippo": 0.92, "classique": 0.86, "profile": 0.6, "ponton": 0.72, "ailerons": 0.7, "tendu": 0.76, "aero": 0.68, "bio": 0.6, "moderne": 0.64}
const ARRONDI := {"hippo": 14.0, "classique": 30.0, "profile": 75.0, "ponton": 65.0, "ailerons": 35.0, "tendu": 16.0, "aero": 45.0, "bio": 80.0, "moderne": 38.0}

## Éléments que le joueur peut repérer sur la voiture (js/24 C3PARTS), dans l'ordre de la liste.
const ELEMENTS := {"caisse": "Caisse", "vitrage": "Vitrage", "phares": "Phares", "feux": "Feux arrière", "parechocs": "Pare-chocs", "retros": "Rétroviseurs", "calandre": "Calandre",
	"roues": "Roues et freins", "ailes": "Ailes et marchepieds", "echap": "Échappement", "aero": "Aérodynamique"}

var S: Dictionary
var _surfaces := {}               ## matériau → SurfaceTool
var _fixes := {}                  ## pièces simples de la caisse
var _pieces := {}                 ## idem pour les pièces simples (boîtes, cylindres), qui ont des indices
var _elements := {}               ## élément → [surfaces, pièces], si la voiture est à repérer ; vide sinon
var _cx := 0.0
var _L := 0.0
var _H := 0.0
var _ceinture := 0.0
var _bas := 0.0
var _demi := 0.0
var _cowl := 0.0
var _toit := 0.7                  ## largeur du pavillon, en part de la caisse
var _ancien := false


## `roues_mobiles` : quatre roues à part, dans la métadonnée « roues », à tourner autour de X.
## `a_reperer` : un maillage par élément, dans la métadonnée « elements » (clé d'ELEMENTS → MeshInstance3D).
## Métadonnée « cotes », en mètres : L, W, H, gc (garde au sol), WB (empattement), FO (porte-à-faux avant), voie.
static func creer(conception: Dictionary, roues_mobiles := false, a_reperer := false) -> Node3D:
	var v := Voiture3dBE.new()
	if a_reperer:
		for k: String in ELEMENTS:
			v._elements[k] = [{}, {}]
	v.S = OutilsBE.conception(conception)
	return v._construire(roues_mobiles)


# ═══════════ Forme ═══════════

static func _doux(a: float, b: float, x: float) -> float:
	var u := clampf((x - a) / (b - a), 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


## Demi-largeur relative de la caisse le long de la voiture, de 0 (avant) à 1 (arrière) (js/24 planHalf).
func _plan(t: float) -> float:
	var c := _cowl
	var rond := func(r: float) -> float: return sqrt(clampf(minf(t, 1.0 - t) / r, 0.0, 1.0))
	match str(S.style):
		"hippo":
			return 0.5 if t < c else (0.5 + 0.42 * _doux(c, c + 0.03, t)) * (0.9 if t > 0.97 else 1.0)
		"classique":
			return lerpf(0.36, 0.6, t / c) if t < c else (0.6 + 0.3 * _doux(c, c + 0.06, t)) * (0.8 + 0.2 * rond.call(0.08))
		"profile":
			return (0.55 + 0.45 * _doux(0, 0.2, t)) * (1.0 - 0.5 * _doux(0.5, 1, t)) * (0.75 + 0.25 * rond.call(0.1))
		"ponton":
			return 0.82 + 0.18 * rond.call(0.14)
		"ailerons":
			return 0.9 + 0.1 * rond.call(0.04)
		"tendu":
			return (0.8 + 0.2 * _doux(0, 0.3, t)) * (0.94 + 0.06 * rond.call(0.03))
		"aero":
			return (0.86 + 0.14 * _doux(0, 0.25, t)) * (1.0 - 0.1 * _doux(0.75, 1, t)) * (0.72 + 0.28 * rond.call(0.12))
		"bio":
			return pow(maxf(0.0, 1.0 - pow(absf(2.0 * t - 1.0), 3.2)), 0.42)
	return (0.9 + 0.06 * _doux(0, 0.25, t) + 0.04 * _doux(0.55, 0.8, t)) * (0.78 + 0.22 * rond.call(0.09))


## Demi-largeur de la caisse (mm) au point (x, y) du profil.
func _z(x: float, y: float) -> float:
	var f := _plan(clampf(x / _L, 0.0, 1.0))
	if y > _ceinture:
		f *= 1.0 - (1.0 - _toit) * 0.9 * clampf((y - _ceinture) / (_H - _ceinture), 0.0, 1.0)
	if y < _bas + 160.0:
		f *= 1.0 - 0.07 * clampf((_bas + 160.0 - y) / 160.0, 0.0, 1.0)
	return maxf(40.0, _demi * f)


func _n(x: float, y: float, k := 1.0) -> Vector3:   # normale du flanc
	return Vector3((_z(x - 8.0, y) - _z(x + 8.0, y)) / 16.0, (_z(x, y - 8.0) - _z(x, y + 8.0)) / 16.0, k).normalized()


## Ce qui est dessiné ensuite appartient à l'élément `k`.
func _sur(k: String) -> void:
	if not _elements.is_empty():
		_surfaces = _elements[k][0]
		_pieces = _elements[k][1]


func _st(mat: Material) -> SurfaceTool:
	if not _surfaces.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[mat] = st
	return _surfaces[mat]


func _p(v: Vector3) -> Vector3:
	return Vector3(v.x - _cx, v.y, v.z) * 0.001


func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:   # [point, normale] ; Godot : face avant dans le sens horaire
	var g: Vector3 = (b[0] - a[0]).cross(c[0] - a[0])
	var l := [a, c, b] if g.dot(a[1] + b[1] + c[1]) > 0.0 else [a, b, c]
	for x: Array in l:
		st.set_normal(x[1])
		st.add_vertex(_p(x[0]))


## Volume balayé sur la largeur : bande du contour, épaule arrondie de rayon `r`, flancs qui suivent la forme en plan.
func _volume(contour: PackedVector2Array, r: float, k: float, mat: Material) -> void:
	var p := PackedVector2Array()
	for q in contour:
		if p.is_empty() or p[-1].distance_to(q) > 1.0:
			p.append(q)
	if p[0].distance_to(p[-1]) < 1.0:
		p.remove_at(p.size() - 1)
	if not Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var n := p.size()
	var nor := PackedVector2Array()   # vers l'extérieur
	for i in n:
		var t := (p[(i + 1) % n] - p[(i - 1 + n) % n]).normalized()
		nor.append(Vector2(-t.y, t.x) if Geometry2D.is_polygon_clockwise(p) else Vector2(t.y, -t.x))
	if not Geometry2D.is_point_in_polygon(p[0] - nor[0] * 3.0, p):
		for i in n:
			nor[i] = -nor[i]
	var st := _st(mat)
	# anneaux : du milieu de la voiture vers le flanc
	var anneaux := []
	for u: float in [0.0, 0.35, 0.7]:
		anneaux.append([0.0, u, 0.0])
	for i in 6:
		var a := i / 5.0 * PI * 0.5
		anneaux.append([r * (1.0 - cos(a)), 1.0, a])
	for sens: float in [1.0, -1.0]:
		var prec := []
		for an: Array in anneaux:
			var rang := []
			for i in n:
				var q := p[i] - nor[i] * float(an[0])
				var w := _z(q.x, q.y) * k
				var z := (w - r) * float(an[1]) if an[2] == 0.0 else w - r + r * sin(an[2])
				var no := Vector3(nor[i].x * cos(an[2]), nor[i].y * cos(an[2]), sin(an[2]) * sens)
				rang.append([Vector3(q.x, q.y, z * sens), no.normalized()])
			if not prec.is_empty():
				for i in n:
					var j := (i + 1) % n
					_tri(st, prec[i], prec[j], rang[i])
					_tri(st, prec[j], rang[j], rang[i])
			prec = rang
	# flancs découpés en cellules pour suivre la courbure
	var bord := PackedVector2Array()
	for i in n:
		bord.append(p[i] - nor[i] * r)
	var x0 := INF
	var x1 := -INF
	for q in bord:
		x0 = minf(x0, q.x)
		x1 = maxf(x1, q.x)
	var x := x0
	while x < x1:
		for bande in Geometry2D.intersect_polygons(bord, PackedVector2Array([Vector2(x, -500), Vector2(x + 120, -500), Vector2(x + 120, 3500), Vector2(x, 3500)])):
			if Geometry2D.is_polygon_clockwise(bande):
				continue
			var y0 := INF
			var y1 := -INF
			for q in bande:
				y0 = minf(y0, q.y)
				y1 = maxf(y1, q.y)
			# les coupes passent par la ceinture et le bas de caisse, où le flanc change de pente
			var ys := [y0, y1]
			for v in 60:
				var yc := _ceinture + (v - 30) * 90.0
				if yc > y0 and yc < y1:
					ys.append(yc)
			if _bas + 160.0 > y0 and _bas + 160.0 < y1:
				ys.append(_bas + 160.0)
			ys.sort()
			for v in ys.size() - 1:
				if float(ys[v + 1]) - float(ys[v]) < 0.5:
					continue
				for c in Geometry2D.intersect_polygons(bande, PackedVector2Array([Vector2(x - 1, ys[v]), Vector2(x + 121, ys[v]), Vector2(x + 121, ys[v + 1]), Vector2(x - 1, ys[v + 1])])):
					var t := Geometry2D.triangulate_polygon(c)
					var ym := (float(ys[v]) + float(ys[v + 1])) * 0.5
					for i in range(0, t.size(), 3):
						for sens: float in [1.0, -1.0]:
							var l := []
							for j in 3:
								var q := c[t[i + j]]
								l.append([Vector3(q.x, q.y, _z(q.x, q.y) * k * sens), _n(q.x, ym + clampf(q.y - ym, -maxf(0.0, absf(q.y - ym) - 9.0), maxf(0.0, absf(q.y - ym) - 9.0))) * Vector3(1, 1, sens)])
							_tri(st, l[0], l[1], l[2])
		x += 120.0


func _maille(m: Mesh, mat: Material, b: Basis, pos: Vector3) -> void:
	if not _pieces.has(mat):
		_pieces[mat] = SurfaceTool.new()
	(_pieces[mat] as SurfaceTool).append_from(m, 0, Transform3D(b, _p(pos)))


func _boite(t: Vector3, pos: Vector3, mat: Material, b := Basis.IDENTITY) -> void:
	var m := BoxMesh.new()
	m.size = t * 0.001
	_maille(m, mat, b, pos)


## Cylindre d'axe `axe` (rayons r0 au début, r1 au bout).
func _cyl(r: float, h: float, pos: Vector3, mat: Material, axe: Vector3, r1 := -1.0) -> void:
	var m := CylinderMesh.new()
	m.top_radius = (r if r1 < 0.0 else r1) * 0.001
	m.bottom_radius = r * 0.001
	m.height = h * 0.001
	m.radial_segments = 32
	m.rings = 1
	_maille(m, mat, Basis(Quaternion(Vector3.UP, axe)), pos)


func _tore(r: float, ep: float, pos: Vector3, mat: Material, axe: Vector3) -> void:
	var m := TorusMesh.new()
	m.inner_radius = (r - ep) * 0.001
	m.outer_radius = (r + ep) * 0.001
	m.rings = 40
	m.ring_segments = 10
	_maille(m, mat, Basis(Quaternion(Vector3.UP, axe)), pos)


# ═══════════ Construction ═══════════

func _construire(roues_mobiles: bool) -> Node3D:
	var b := OutilsBE.t("BODY", S.body)
	var gc := float(S.gc)
	var ol := DessinVoitureBE.silhouette(b, gc - float(b.gc0), gc, str(S.style))
	_L = float(b.L)
	_cx = _L * 0.5
	_H = float(ol.H)
	_bas = float(ol.bas)
	_ancien = S.style == "hippo" or S.style == "classique"
	var tw := float(S.tireW)
	var W := float(b.W)
	_demi = (W - 2.0 * tw - 60.0 if _ancien else W) * 0.5
	var vitre: Array = ol.vitre
	_ceinture = float(vitre[0][1]) if not vitre.is_empty() else float(ol.cowlY)
	_cowl = float(ol.cowlX) / _L
	_toit = float(LARGEURS.get(S.style, 0.64))
	var od := float(S.rim) * 25.4 + 2.0 * tw * float(S.profile) / 100.0
	var R := minf(od, float(b.tireMax)) * 0.5
	var voie := (W - tw - (-60.0 if _ancien else 70.0)) * 0.5
	var fx := float(b.FO)
	var rx := fx + float(b.WB)
	var aR := R + ({"hippo": 110.0, "classique": 80.0}.get(S.style, 45.0) as float)
	var peinture := MateriauxVoiture.peinture(Color(str(S.paint)))
	var chrome := MateriauxVoiture.chrome()
	var noir := MateriauxVoiture.uni(Color(0.035, 0.037, 0.043), 0.75)
	var verre := MateriauxVoiture.uni(Color(0.03, 0.045, 0.06), 0.06, 0.25)
	_sur("caisse")
	# caisse, passages de roue découpés
	var caisse: Array = (ol.caisse as Array).duplicate()
	for wx: float in [rx, fx]:
		for i in 17:
			var a := i / 16.0 * PI
			var y := R + sin(a) * aR * 0.94
			if i == 0 or i == 16:
				y = _bas
			caisse.append([wx + cos(a) * aR, maxf(_bas, y), 0.0])
	_volume(DessinVoitureBE.arrondir(caisse), float(ARRONDI.get(S.style, 40.0)), 1.0, peinture)
	for wx: float in [fx, rx]:
		_cyl(aR + 6.0, 2.0 * minf(_z(wx, _bas + 200.0) * 0.95, voie - tw * 0.5 - 12.0), Vector3(wx, R, 0), noir, Vector3.BACK)
	_boite(Vector3(_L - 500.0, 60.0, _demi * 1.1), Vector3(_cx, _bas + 20.0, 0), noir)
	_sur("vitrage")
	_vitrage(ol, b, verre, noir, chrome)
	_sur("roues")
	var roues := []
	var caisse_s := _surfaces
	var caisse_p := _pieces
	_fixes = caisse_p
	for x: float in [fx, rx]:
		for s: float in [-1.0, 1.0]:
			if roues_mobiles:
				_surfaces = {}
				_pieces = {}
			_roue(Vector3(x, R, s * voie), R, tw, x == fx)
			if roues_mobiles:
				roues.append(_pivot(_assembler(), _p(Vector3(x, R, s * voie))))
	_surfaces = caisse_s
	_pieces = caisse_p
	if _ancien:
		_sur("ailes")
		var ma: Material = noir if S.style == "hippo" else peinture
		for x: float in [fx, rx]:
			for s: float in [-1.0, 1.0]:
				_aile(Vector3(x, R, s * voie), R + 75.0, tw + 90.0, ma)
		for s: float in [-1.0, 1.0]:
			_boite(Vector3(rx - fx - 2.0 * R - 130.0, 28, tw + 60.0), Vector3((fx + rx) * 0.5, float(ol.bas0) + 10.0, s * voie), noir)
	_details(ol, b, peinture, chrome, noir, fx, rx, R, aR, voie, tw)
	# assemblage
	var racine := Node3D.new()
	racine.name = "VoitureConcue"
	var elements := {}
	if _elements.is_empty():
		racine.add_child(_assembler())
	for k: String in _elements:
		_sur(k)
		if not (_surfaces.is_empty() and _pieces.is_empty()):
			elements[k] = _assembler()
			racine.add_child(elements[k])
	racine.set_meta("elements", elements)
	racine.set_meta("cotes", {"L": _L * 0.001, "W": W * 0.001, "H": _H * 0.001, "gc": gc * 0.001, "WB": float(b.WB) * 0.001, "FO": fx * 0.001, "voie": voie * 0.002})
	for r: Node3D in roues:
		racine.add_child(r)
	racine.set_meta("longueur", _L * 0.001)
	racine.set_meta("roues", roues)
	return racine


## Maillage de ce qui a été dessiné, une surface par matériau.
func _assembler() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := ArrayMesh.new()
	for groupe: Dictionary in [_surfaces, _pieces]:
		for mat: Material in groupe:
			(groupe[mat] as SurfaceTool).commit(m)
			m.surface_set_material(m.get_surface_count() - 1, mat)
	mi.mesh = m
	mi.rotation.y = PI * 0.5        # l'avant du dessin (−X) devient +Z
	return mi


## Roue qui tourne autour de son moyeu, au point `c` du dessin.
static func _pivot(mi: MeshInstance3D, c: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = mi.basis * c
	mi.position = -n.position
	n.add_child(mi)
	return n


## Vitres latérales, pare-brise et lunette posés sur le contour, montants.
func _vitrage(ol: Dictionary, b: Dictionary, verre: Material, noir: Material, chrome: Material) -> void:
	var contour := DessinVoitureBE.arrondir(ol.caisse)
	if (ol.vitre as Array).is_empty():
		var g: Array = ol.pare_brise
		var w := _demi * 0.82
		var a := Vector3(g[0][0] + 60.0, g[0][1], 0)
		var c := Vector3(g[1][0] + 30.0, g[1][1], 0)
		for s: Array in [[a, c, 1.0], [a + Vector3(12, 0, 0), c + Vector3(12, 0, 0), -1.0]]:
			var no := Vector3(-(c.y - a.y), c.x - a.x, 0).normalized() * float(s[2])
			var l := []
			for q: Vector3 in [s[0], s[1]]:
				l.append([q + Vector3(0, 0, w), no])
				l.append([q - Vector3(0, 0, w), no])
			_tri(_st(verre), l[0], l[1], l[2])
			_tri(_st(verre), l[1], l[3], l[2])
		for z: float in [-w, w]:
			var d := c - a
			_cyl(12.0, d.length(), (a + c) * 0.5 + Vector3(0, 0, z), chrome, d.normalized())
		_cyl(12.0, w * 2.0, c, chrome, Vector3.BACK)
		# habitacle ouvert : fond noir, deux sièges
		var y := float(ol.cowlY)
		_boite(Vector3(2690.0 - a.x - 120.0, 40, _demi * 1.5), Vector3((2690.0 + a.x + 120.0) * 0.5, y - 4.0, 0), noir)
		var cuir := MateriauxVoiture.uni(Color(0.32, 0.16, 0.09), 0.7)
		for z: float in [-0.42, 0.42]:
			_boite(Vector3(130, 420, 480), Vector3(2560, y + 60.0, z * _demi), cuir, Basis(Vector3.BACK, -0.2))
		_tore(180.0, 14.0, Vector3(a.x + 420.0, y + 70.0, 0.42 * _demi), noir, Vector3(0.85, 0.5, 0).normalized())
		return
	var g: Array = ol.vitre
	_flanc(DessinVoitureBE.arrondir(g), 7.0, verre)
	var p: Dictionary = ol.p
	_panneau(contour, float(ol.cowlX) + 55.0, float(p.roofX1) + 30.0, float(ol.cowlY) + 25.0, 1e9, verre)
	_panneau(contour, float(p.roofX2) - 10.0, float(p.deckX) + 5.0, float(g[3][1]) - 10.0, 1e9, verre)
	var peinture := MateriauxVoiture.peinture(Color(str(S.paint)))
	for t: float in b.pill:
		var x := lerpf(g[0][0], g[3][0], t)
		for q in Geometry2D.intersect_polygons(DessinVoitureBE.arrondir(g), PackedVector2Array([Vector2(x - 28, 0), Vector2(x + 28, 0), Vector2(x + 28, 3000), Vector2(x - 28, 3000)])):
			_flanc(q, 11.0, peinture)


## Plaque posée sur les deux flancs, en saillie de `e` mm.
func _flanc(poly: PackedVector2Array, e: float, mat: Material) -> void:
	var st := _st(mat)
	var x0 := INF
	var x1 := -INF
	for q in poly:
		x0 = minf(x0, q.x)
		x1 = maxf(x1, q.x)
	var x := x0
	while x < x1:
		for c in Geometry2D.intersect_polygons(poly, PackedVector2Array([Vector2(x, 0), Vector2(x + 150, 0), Vector2(x + 150, 3500), Vector2(x, 3500)])):
			var t := Geometry2D.triangulate_polygon(c)
			for i in range(0, t.size(), 3):
				for s: float in [1.0, -1.0]:
					var l := []
					for j in 3:
						var q := c[t[i + j]]
						l.append([Vector3(q.x, q.y, (_z(q.x, q.y) + e) * s), _n(q.x, q.y) * Vector3(1, 1, s)])
					_tri(st, l[0], l[1], l[2])
		x += 150.0


## Vitre transversale (pare-brise, lunette) : la partie du contour comprise entre x0 et x1, au-dessus de y0.
func _panneau(contour: PackedVector2Array, x0: float, x1: float, y0: float, y1: float, mat: Material) -> void:
	var l: Array = []
	for i in contour.size():
		var a := contour[i]
		var c := contour[(i + 1) % contour.size()]
		var n := maxi(1, int(a.distance_to(c) / 60.0))
		for k in n:
			var q := a.lerp(c, float(k) / n)
			if q.x >= x0 and q.x <= x1 and q.y >= y0 and q.y <= y1 and q.y > _ceinture:
				l.append(q)
	var marge := float(ARRONDI.get(S.style, 40.0)) + 45.0
	# normale commune à deux morceaux voisins : la vitre reste d'un seul tenant
	var nor := []
	for i in l.size():
		var no := Vector2.ZERO
		for j: int in [i - 1, i]:
			if j >= 0 and j + 1 < l.size() and (l[j] as Vector2).distance_to(l[j + 1]) < 200.0:
				var t: Vector2 = (l[j + 1] - l[j]).normalized()
				no += Vector2(-t.y, t.x) if t.x > 0.0 else Vector2(t.y, -t.x)
		nor.append(no.normalized())
	for i in l.size() - 1:
		var a: Vector2 = l[i]
		var c: Vector2 = l[i + 1]
		if a.distance_to(c) > 200.0 or a.distance_to(c) < 0.5 or minf(a.y, c.y) < y0 or maxf(a.y, c.y) > _H - 28.0:
			continue
		var r := []
		for j: int in [i, i + 1]:
			var q: Vector2 = l[j]
			var no: Vector2 = nor[j]
			var w := _z(q.x, q.y) - marge
			for s: float in [-1.0, 1.0]:
				r.append([Vector3(q.x + no.x * 10.0, q.y + no.y * 10.0, w * s), Vector3(no.x, no.y, 0)])
		_tri(_st(mat), r[0], r[1], r[2])
		_tri(_st(mat), r[1], r[3], r[2])


func _roue(c: Vector3, R: float, tw: float, avant: bool) -> void:
	var s := signf(c.z)
	var ext := Vector3(0, 0, s)
	var pneu := MateriauxVoiture.uni(Color(0.035, 0.035, 0.038), 0.92)
	var alu := MateriauxVoiture.uni(Color(0.72, 0.74, 0.77), 0.28, 0.85)
	var tole := MateriauxVoiture.uni(Color(0.2, 0.21, 0.23), 0.5, 0.5)
	var chrome := MateriauxVoiture.chrome()
	var rr := minf(float(S.rim) * 12.7, R - 40.0)
	var ep := (R - rr) * 0.5
	# pneu : bande de roulement et deux flancs bombés, creux au centre
	_anneau(c, rr, R, tw, pneu)
	var acier: bool = S.rimType == "steel"
	var mat := tole if acier else alu
	_anneau(c, rr - 14.0, rr + 4.0, tw * 0.8, mat)
	var f := c + ext * tw * 0.3
	var frein := str(S.brakeF if avant else S.brakeR)
	var dr := minf(rr - 30.0, float(S.brakeFd if avant else S.brakeRd) * 0.5)
	if frein == "drum":
		_cyl(dr, 70.0, c - ext * 10.0, MateriauxVoiture.uni(Color(0.25, 0.26, 0.28), 0.6, 0.6), ext)
	else:
		_cyl(dr, 24.0, c, MateriauxVoiture.uni(Color(0.25, 0.25, 0.26) if frein == "ccm" else Color(0.5, 0.52, 0.54), 0.4, 0.8), ext)
		var tourne := _pieces
		_pieces = _fixes          # l'étrier ne tourne pas avec la roue
		_boite(Vector3(72, dr * 0.75, 66), c + Vector3(-dr * 0.68, dr * 0.35, 0), MateriauxVoiture.uni(Color(0.94, 0.76, 0.1) if frein == "ccm" else Color(0.6, 0.12, 0.1), 0.4), Basis(Vector3.BACK, 0.5))
		_pieces = tourne
	if acier:
		_cyl(rr * 0.96, 10.0, f, tole, ext)
		_cyl(rr * 0.42, 26.0, f + ext * 8.0, chrome, ext, rr * 0.3)
	else:
		var n := 10 if S.rimType == "forged" else 5
		for i in n:
			var a := i * TAU / n + PI * 0.5
			_boite(Vector3(rr * 0.95, 22.0 if n == 10 else 50.0, 20), f + Vector3(cos(a), sin(a), 0) * rr * 0.48, alu, Basis(Vector3.BACK, a))
		_cyl(rr * 0.2, 30.0, f, alu, ext)
	_tore(rr - 6.0, 9.0, c + ext * (tw * 0.4), mat, ext)
	_tore(R - ep, ep * 0.35, c + ext * tw * 0.47, pneu, ext)


## Anneau d'axe transversal (pneu, jante) : intérieur r0, extérieur r1 aux angles adoucis.
func _anneau(c: Vector3, r0: float, r1: float, l: float, mat: Material) -> void:
	var st := _st(mat)
	var d := (r1 - r0) * 0.28
	var prof := [[r0, -l * 0.5], [r1 - d, -l * 0.5], [r1, -l * 0.5 + d], [r1, l * 0.5 - d], [r1 - d, l * 0.5], [r0, l * 0.5], [r0, -l * 0.5]]
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		var no := Vector2(float(b[1]) - float(a[1]), -(float(b[0]) - float(a[0]))).normalized()   # (radial, axial)
		for k in 40:
			var q := []
			for e: int in [k, k + 1]:
				var dir := Vector3(cos(e * TAU / 40.0), sin(e * TAU / 40.0), 0)
				for p: Array in [a, b]:
					q.append([c + dir * float(p[0]) + Vector3(0, 0, p[1]), dir * no.x + Vector3(0, 0, no.y)])
			_tri(st, q[0], q[1], q[2])
			_tri(st, q[1], q[3], q[2])


## Aile séparée d'une voiture ancienne : demi-tour au-dessus de la roue, bords retombants.
func _aile(c: Vector3, r: float, l: float, mat: Material) -> void:
	var st := _st(mat)
	for k in 20:
		var q := []
		for e: int in [k, k + 1]:
			var a := e / 20.0 * PI * 1.06 - PI * 0.03
			var dir := Vector3(cos(a), sin(a), 0)
			for p: Array in [[r - 26.0, -0.5, -0.7], [r, -0.32, -0.35], [r + 6.0, 0.0, 0.0], [r, 0.32, 0.35], [r - 26.0, 0.5, 0.7]]:
				q.append([c + dir * float(p[0]) + Vector3(0, 0, l * float(p[1])), (dir + Vector3(0, 0, p[2])).normalized()])
		for j in 4:
			for dedans in 2:
				var s := -1.0 if dedans == 1 else 1.0
				var m: Array = [q[j], q[j + 1], q[j + 5], q[j + 6]].map(func(x: Array) -> Array: return [x[0] - x[1] * (3.0 if s < 0.0 else 0.0), x[1] * s])
				_tri(st, m[0], m[1], m[2])
				_tri(st, m[1], m[3], m[2])


func _details(ol: Dictionary, b: Dictionary, peinture: Material, chrome: Material, noir: Material, fx: float, rx: float, R: float, aR: float, voie: float, tw: float) -> void:
	var nez := float(ol.nez)
	var ar := float(ol.arriere)
	var s0 := _bas
	var sty := str(S.style)
	var genre := str(b.kind)
	var jonc := sty == "ailerons" or sty == "ponton"
	var plast := MateriauxVoiture.uni(Color(0.06, 0.065, 0.075), 0.55)
	_sur("caisse")
	# portes et poignées
	if not (ol.vitre as Array).is_empty() and not _ancien:
		var g: Array = ol.vitre
		var coupes := [maxf(fx + aR + 40.0, float(g[0][0]) - 40.0)]
		for t: float in (b.pill as Array).slice(0, 1 if genre == "coupe" or genre == "super" else 2):
			coupes.append(minf(lerpf(g[0][0], g[3][0], t), rx - aR - 30.0))
		for x: float in coupes:
			_flanc(PackedVector2Array([Vector2(x - 4, s0 + 70), Vector2(x + 4, s0 + 70), Vector2(x + 4, _ceinture - 12), Vector2(x - 4, _ceinture - 12)]), 1.5, noir)
			if x != coupes[0]:
				for s: float in [-1.0, 1.0]:
					_boite(Vector3(125, 22, 16), Vector3(x - 130.0, _ceinture - 85.0, s * (_z(x - 130.0, _ceinture - 85.0) + 5.0)), chrome if jonc or sty == "profile" else plast)
	if jonc:
		var y := s0 + 0.55 * (nez - s0)
		_flanc(PackedVector2Array([Vector2(fx + aR + 60, y - 9), Vector2(rx - aR - 40, y - 9), Vector2(rx - aR - 40, y + 9), Vector2(fx + aR + 60, y + 9)]), 8.0, chrome)
	_sur("calandre")
	# calandre
	if _ancien:
		var w := _z(0.0, nez - 100.0) * 1.7
		_boite(Vector3(60, nez - s0 - 20.0, w), Vector3(-14, (nez + s0) * 0.5, 0), chrome)
		for i in range(-4, 5):
			_boite(Vector3(66, nez - s0 - 70.0, 9), Vector3(-16, (nez + s0) * 0.5, i * w * 0.1), noir)
		_cyl(30.0, 50.0, Vector3(-14, nez + 12.0, 0), chrome, Vector3.UP, 20.0)
	else:
		var h := maxf(90.0, (nez - s0) * 0.36)
		var y := s0 + (nez - s0) * 0.45
		var w := _demi * (1.05 if sty == "moderne" else 0.85)
		var av := contour_x(ol, y)
		_boite(Vector3(40, h, w), Vector3(av + 6.0, y, 0), noir)
		for i in 5:
			_boite(Vector3(46, 7, w * 0.97), Vector3(av + 4.0, y - h * 0.38 + i * h * 0.19, 0), chrome if jonc or sty == "tendu" else plast)
	_sur("parechocs")
	# pare-chocs, plaques
	var by := s0 + 0.3 * (nez - s0)
	var bt := s0 + 0.3 * (ar - s0)
	var mats := {"chrome": chrome, "massif": chrome, "caout": plast, "carbone": noir, "bouclier": peinture}
	if mats.has(S.bumper):
		var h := float({"massif": 95.0, "caout": 105.0, "bouclier": 0.0, "carbone": 45.0}.get(S.bumper, 60.0))
		for x: Array in [[contour_x(ol, by), by, -1.0], [contour_x(ol, bt, true), bt, 1.0]]:
			if h > 0.0:
				_pare_chocs(float(x[0]), float(x[1]), h, float(x[2]), (voie + tw * 0.5) if _ancien else 0.0, mats[S.bumper])
				if S.bumper == "massif":
					for s: float in [-0.35, 0.35]:
						_cyl(30.0, h * 2.0, Vector3(float(x[0]) + float(x[2]) * 45.0, float(x[1]) + 20.0, s * _demi), chrome, Vector3.UP, 22.0)
	_sur("caisse")
	var plaque := MateriauxVoiture.uni(Color(0.9, 0.91, 0.93), 0.6)
	_boite(Vector3(8, 105, 500), Vector3(contour_x(ol, by) - 52.0, by - 10.0, 0), plaque)
	_boite(Vector3(8, 105, 500), Vector3(contour_x(ol, bt + 130.0, true) + 10.0, bt + 130.0, 0), plaque)
	_sur("echap")
	# sortie d'échappement, sous la caisse : le dessous remonte vers l'arrière, elle le suit
	var xe := contour_x(ol, bt, true) + 12.0
	var ye := _dessous(ol, xe - 170.0) - 14.0
	var ze := -minf(_demi * 0.55, _z(xe - 60.0, bt) * 0.52)     # la poupe se resserre vue de dessus
	_cyl(32.0, 420.0, Vector3(xe - 210.0, ye, ze), chrome, Vector3.RIGHT)
	_cyl(26.0, 6.0, Vector3(xe + 1.0, ye, ze), noir, Vector3.RIGHT)
	_sur("phares")
	_phares(ol, nez, chrome, noir, plast, peinture)
	_sur("feux")
	# feux arrière
	var feu := MateriauxVoiture.feux(true)
	for s: float in [-1.0, 1.0]:
		var h := 85.0 if _ancien else 105.0
		var lz := 90.0 if _ancien else (360.0 if sty == "moderne" else 240.0)
		var x := contour_x(ol, ar - 80.0, true)
		_boite(Vector3(50, h, lz), Vector3(x - 14.0, ar - 80.0, s * maxf(90.0, _z(x - 60.0, ar - 80.0) - lz * 0.5 - 30.0)), feu)
	_sur("retros")
	# rétroviseurs
	if S.mirrors != "none":
		var g: Array = ol.vitre
		var aile: bool = S.mirrors == "aile"
		var mx := fx + 60.0 if aile else (float(g[0][0]) if not g.is_empty() else float(ol.cowlX)) + 60.0
		var my := nez + 100.0 if aile else _ceinture + 60.0
		var mm: Material = {"elec": peinture, "camera": noir}.get(S.mirrors, chrome)
		for s: float in [-1.0, 1.0]:
			var z := _z(mx, minf(my, _ceinture - 20.0))
			if aile:
				_cyl(7.0, 110.0, Vector3(mx, my - 40.0, s * z * 0.85), chrome, Vector3.UP)
				_cyl(45.0, 60.0, Vector3(mx, my + 25.0, s * z * 0.85), chrome, Vector3.LEFT, 20.0)
			else:
				_boite(Vector3(40, 18, 110), Vector3(mx, my - 40.0, s * (z + 25.0)), noir)
				_boite(Vector3(80, 40.0 if S.mirrors == "camera" else 95.0, 80.0 if S.mirrors == "camera" else 150.0), Vector3(mx, my, s * (z + 90.0)), mm)
	_sur("aero")
	# aérodynamique
	if sty == "ailerons":
		for s: float in [-1.0, 1.0]:
			var pts := [Vector2(_L - 780, ar - 20), Vector2(_L - 60, ar + 175), Vector2(_L - 15, ar - 40)]
			for d: float in [-22.0, 22.0]:
				var l := pts.map(func(q: Vector2) -> Array: return [Vector3(q.x, q.y, s * (_demi * 0.82) + d), Vector3(0, 0.1, signf(d)).normalized()])
				_tri(_st(peinture), l[0], l[1], l[2])
			for i in 2:
				var d1: Vector2 = pts[i + 1] - pts[i]
				_boite(Vector3(d1.length(), 6, 46), Vector3((pts[i].x + pts[i + 1].x) * 0.5, (pts[i].y + pts[i + 1].y) * 0.5, s * _demi * 0.82), peinture, Basis(Vector3.BACK, d1.angle()))
	var toit := genre == "hatch" or genre == "wagon" or genre == "suv"
	var xa := float(ol.p.roofX2) + 40.0 if toit else _L - 220.0
	var ya := _H - float(ol.p.drop) - 10.0 if toit else ar
	if S.wing == "wing":
		_boite(Vector3(270, 24, _demi * (1.3 if toit else 1.8)), Vector3(xa, ya + (40.0 if toit else 220.0), 0), noir, Basis(Vector3.BACK, 0.09))
		if not toit:
			for s: float in [-0.6, 0.6]:
				_boite(Vector3(60, 225, 24), Vector3(xa, ya + 105.0, s * _demi), noir)
	elif S.wing == "lip":
		_boite(Vector3(190, 22, _demi * (1.2 if toit else 1.5)), Vector3(xa + 60.0, ya + 16.0, 0), peinture, Basis(Vector3.BACK, 0.12))
	if S.splitter:
		_boite(Vector3(190, 14, _demi * 1.7), Vector3(60, s0 - 4.0, 0), noir)


## Hauteur du dessous de caisse à l'abscisse x.
func _dessous(ol: Dictionary, x: float) -> float:
	var c := DessinVoitureBE.arrondir(ol.caisse)
	var y := INF
	for i in c.size():
		var a := c[i]
		var b := c[(i + 1) % c.size()]
		if (a.x - x) * (b.x - x) <= 0.0 and absf(a.x - b.x) > 0.01:
			y = minf(y, lerpf(a.y, b.y, (x - a.x) / (b.x - a.x)))
	return y if is_finite(y) else _bas


## Abscisse du nez (ou de la poupe) à la hauteur y.
func contour_x(ol: Dictionary, y: float, arriere := false) -> float:
	var c := DessinVoitureBE.arrondir(ol.caisse)
	var r := -INF if arriere else INF
	for i in c.size():
		var a := c[i]
		var b := c[(i + 1) % c.size()]
		if (a.y - y) * (b.y - y) <= 0.0 and absf(a.y - b.y) > 0.01:
			var x := lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
			r = maxf(r, x) if arriere else minf(r, x)
	return r if is_finite(r) else (_L if arriere else 0.0)


## Lame ou boudin qui épouse la largeur, retourné sur les côtés.
func _pare_chocs(x: float, y: float, h: float, sens: float, demi: float, mat: Material) -> void:
	var w := demi if demi > 0.0 else _z(x - sens * 160.0, y) + 18.0
	_boite(Vector3(46, h, w * 1.86), Vector3(x + sens * 26.0, y, 0), mat)
	_cyl(h * 0.5, w * 1.86, Vector3(x + sens * 44.0, y, 0), mat, Vector3.BACK)
	for s: float in [-1.0, 1.0]:
		_cyl(h * 0.5, 200.0, Vector3(x - sens * 60.0, y, s * w * 0.95), mat, Vector3.RIGHT)


func _phares(ol: Dictionary, nez: float, chrome: Material, noir: Material, plast: Material, peinture: Material) -> void:
	var lampe := MateriauxVoiture.uni(Color(1.0, 0.96, 0.85), 0.08)
	var optique := MateriauxVoiture.uni(Color(0.75, 0.82, 0.9), 0.08, 0.35)
	var lt := str(S.lights)
	for s: float in [-1.0, 1.0]:
		match lt:
			"acet", "elec":
				var r := 72.0 if lt == "acet" else 92.0
				var c := Vector3(110, nez + r * 0.4 if _ancien else nez + r, s * _demi * (0.72 if _ancien else 0.62))
				var laiton := MateriauxVoiture.uni(Color(0.7, 0.52, 0.2), 0.25, 0.9) if lt == "acet" else chrome
				_cyl(r * 0.55, 130.0, c, laiton, Vector3.LEFT, r)
				_cyl(r * 0.9, 12.0, c + Vector3(-68, 0, 0), lampe, Vector3.LEFT)
				_tore(r, 9.0, c + Vector3(-66, 0, 0), laiton, Vector3.LEFT)
				_cyl(14.0, r + 90.0, c + Vector3(20, -r * 0.5 - 45.0, 0), noir, Vector3.UP)
			"rond":
				var y := nez - 95.0
				var x := contour_x(ol, y)
				var c := Vector3(x + 40.0, y, s * maxf(120.0, _z(x + 90.0, y) - 130.0))
				_cyl(88.0, 110.0, c, chrome, Vector3.LEFT, 84.0)
				_cyl(76.0, 14.0, c + Vector3(-54, 0, 0), lampe, Vector3.LEFT, 62.0)
			"escam":
				_boite(Vector3(210, 8, 250), Vector3(330, nez + (float(ol.cowlY) - nez) * 0.3 + 12.0, s * _demi * 0.66), peinture, Basis(Vector3.BACK, 0.12))
				_boite(Vector3(40, 40, 230), Vector3(contour_x(ol, nez - 110.0) + 12.0, nez - 110.0, s * _demi * 0.66), lampe)
			_:
				var h := 100.0 if lt == "halo" else (82.0 if lt == "xenon" else 58.0)
				var lz := 270.0 if lt == "halo" else 340.0
				var y := nez - 85.0
				var x := contour_x(ol, y)
				var z := s * maxf(lz * 0.5 + 40.0, _z(x + 110.0, y) - lz * 0.5 - 25.0)
				var tourne := Basis(Vector3.UP, s * (0.0 if lt == "halo" else -0.22))
				_boite(Vector3(110, h, lz), Vector3(x + 44.0, y, z), plast if lt != "halo" else noir, tourne)
				_boite(Vector3(112, h - 12.0, lz - 14.0), Vector3(x + 41.0, y, z), optique, tourne)
				var nb := 1 if lt == "halo" else 2
				for i in nb:
					_cyl(h * 0.34, 14.0, Vector3(x - 14.0, y, z + (i - (nb - 1) * 0.5) * lz * 0.42), lampe, Vector3.LEFT)
				if lt == "led" or lt == "laser":
					_boite(Vector3(114, 9, lz * 0.92), Vector3(x + 38.0, y - h * 0.5 + 5.0, z), MateriauxVoiture.uni(Color(0.95, 0.98, 1.0) if lt == "led" else Color(0.55, 0.8, 1.0), 0.1), tourne)
