class_name MainsOutil
extends Node3D
## Mains gantées et outil à la première personne (js/47-meca-finition.js, MWF) : attachés à la caméra, avec leur propre champ de vision
## et une profondeur resserrée (z_clip_scale), si bien qu'ils ne traversent jamais ni mur ni voiture, sans deuxième passe de rendu.
## Quatre appels de dessin au plus, sans ombre. `montrer(vrai/faux)`, `prendre(outil)`, `travail` (geste en cours), `coup()` (geste fini).

const C := {"chrome": 0xbcc3ca, "acier": 0x8a929a, "sombre": 0x30343a, "noir": 0x1b1c1f, "rouge": 0xc02a20, "jaune": 0xe8b820, "orange": 0xe0651e, "gant": 0x565c66, "gant2": 0x363a42,
	"manche": 0x2c4f94, "blanc": 0xe9e9e4, "bleu": 0x2a62c8, "canard": 0x0d7a9c, "ecran": 0x2f86c8}
## Pointe de l'outil dans l'écran (x, y, z) et inclinaison de base.
const PLACE := {"cliquet": [0.05, -0.1, -0.47, 0, 0], "cle_dyn": [0.04, -0.1, -0.5, 0, 0], "cle_filtre": [0.05, -0.1, -0.5, 0, 0], "tournevis": [-0.01, -0.1, -0.5, 0.12, 0.28], "boulonneuse": [0.0, -0.09, -0.52, 0, 0],
	"bidon": [0.05, -0.06, -0.44, 0.15, 0], "entonnoir": [0, -0.12, -0.46, 0, 0], "pinces": [0.0, -0.1, -0.5, 0.1, 0.2], "presse": [0, -0.1, -0.5, 0.1, 0.2], "seringue": [0, -0.1, -0.5, 0.1, 0.15],
	"main": [0, -0.13, -0.4, 0, 0], "pistolet": [0.06, -0.075, -0.5, 0.06, 0.62], "ponceuse": [0.02, -0.14, -0.5, 0.2, 0], "valise": [0, -0.12, -0.42, 0.5, 0]}
const EPAULE := Vector3(0.36, -0.5, 0.42)

static var _modeles := {}          ## outil → {maillage, poignets: [droit, gauche]}
static var _bras: ArrayMesh

var outil := ""
var travail := false
var _pointe := Node3D.new()
var _dedans := Node3D.new()
var _maille := MeshInstance3D.new()
var _avant: Array[MeshInstance3D] = []
var _t := 0.0
var _phase := 0.0
var _vitesse := 0.0
var _coup := 0.0
var _change := 0.0
var _verse := 0.0
var _place := Vector3.INF


func _init() -> void:
	name = "MainsOutil"
	add_child(_pointe)
	_pointe.add_child(_dedans)
	_pointe.scale = Vector3.ONE * 0.82
	_dedans.add_child(_maille)
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = _avant_bras()
		add_child(m)
		_avant.append(m)
	for m: MeshInstance3D in [_maille] + _avant:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 4.0
	visible = false
	prendre("main")


func prendre(id: String) -> void:
	if not PLACE.has(id):
		id = "main"
	if id == outil:
		return
	outil = id
	_maille.mesh = _modele(id).maillage
	_dedans.rotation = Vector3(PLACE[id][3], PLACE[id][4], 0)
	_change = 1.0


func coup() -> void:
	_coup = 1.0


func montrer(oui: bool) -> void:
	visible = oui


func _process(dt: float) -> void:
	if not visible or not is_inside_tree():
		_place = Vector3.INF
		return
	var ici := global_position
	var v := 0.0 if not _place.is_finite() or dt <= 0.0 else minf(7.0, Vector2(ici.x - _place.x, ici.z - _place.z).length() / dt)
	_place = ici
	_vitesse += (v - _vitesse) * minf(1.0, dt * 8.0)
	_t += dt
	_phase += dt * (2.2 + _vitesse * 1.35) * (1.0 if _vitesse > 0.2 else 0.4)
	_coup = maxf(0.0, _coup - dt * 5.0)
	_change = maxf(0.0, _change - dt * 3.5)
	var marche := clampf(_vitesse / 3.3, 0.0, 1.6)
	var p := Vector3(sin(_phase) * 0.006 * marche + sin(_t * 1.1) * 0.0015, -absf(sin(_phase)) * 0.008 * marche + sin(_t * 1.7) * 0.0015, 0)
	var r := Vector3.ZERO
	if travail:
		match outil:
			"cliquet", "cle_dyn", "cle_filtre":
				var k := fmod(_t * (1.5 if outil == "cle_dyn" else 2.4), 1.0)
				r.z = -0.1 - 0.26 * (k / 0.72 if k < 0.72 else 1.0 - (k - 0.72) / 0.28)
				p.z = -0.012
			"boulonneuse":
				p += Vector3(sin(_t * 95.0) * 0.0014, cos(_t * 83.0) * 0.0014, -0.03)
				r.z = sin(_t * 70.0) * 0.01
			"tournevis":
				r.z = sin(_t * 9.0) * 0.35
				p.z = -0.02
			"pinces", "presse":
				p.z = -0.02 + sin(_t * 10.0) * 0.01
			"seringue":
				p.z = -0.02 + sin(_t * 3.5) * 0.025
			"main":
				p += Vector3(0, 0.01, -0.04)
				r.z = sin(_t * 12.0) * 0.05
			"entonnoir", "valise":
				p.y += 0.01
			"pistolet":
				p.x += sin(_t * 2.6) * 0.05
				r.y = sin(_t * 2.6) * -0.12
			"ponceuse":
				p += Vector3(sin(_t * 5.0) * 0.03 + sin(_t * 80.0) * 0.001, cos(_t * 5.0) * 0.015, -0.03)
			_:
				p.z = -0.03 + sin(_t * 14.0) * 0.01
	_verse += ((1.0 if outil == "bidon" and travail else 0.0) - _verse) * minf(1.0, dt * 3.2)
	if outil == "bidon":
		# le bidon se couche en restant bas et à droite : le goulot arrive sous le point visé, qui reste visible
		r.x = -0.2 - 1.0 * _verse
		r.z = 0.35 * _verse
		p += Vector3(0.17, -0.15, -0.2) * _verse
	p.z -= _coup * 0.055
	p.y -= _change * 0.22
	r.x += _change * 0.4
	var b: Array = PLACE[outil]
	_pointe.position = Vector3(float(b[0]) + 0.025, float(b[1]) - 0.035, b[2]) + p
	_pointe.rotation = r
	var poignets: Array = _modele(outil).poignets
	for i in 2:
		var w := _pointe.transform * (_dedans.transform * (poignets[i] as Vector3))
		var d := EPAULE * Vector3(1 if i == 0 else -1, 1, 1) - w
		var l := d.length()
		d /= l
		_avant[i].transform = Transform3D(Basis(Quaternion(Vector3.BACK, d)) * Basis.from_scale(Vector3(1, 1, l + 0.01)), w + d * (l * 0.5 - 0.005))


# ═══════════ Maillages ═══════════

## Assemble des formes simples, une couleur par forme, en deux surfaces : métal et mat. La géométrie est calculée ici : relire celle
## d'un PrimitiveMesh la ferait revenir de la carte graphique.
class Assemblage:
	var v: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var n: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var c: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray()]
	var ix: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]

	func _bande(metal: bool, points: Array, normales: Array, couleur: String, xf: Transform3D) -> void:
		var i := 0 if metal else 1
		var teinte := Color.hex((int(MainsOutil.C[couleur]) << 8) | 0xff)
		var base := v[i].size()
		for k in points.size():
			v[i].append(xf * (points[k] as Vector3))
			n[i].append((xf.basis * (normales[k] as Vector3)).normalized())
			c[i].append(teinte)
		for k in range(0, points.size(), 4):
			for q: int in [0, 1, 2, 0, 2, 3]:
				ix[i].append(base + k + q)

	func boite(metal: bool, w: float, h: float, l: float, couleur: String, xf: Transform3D) -> void:
		var p := []
		var no := []
		for axe in 3:
			for s: float in [-1.0, 1.0]:
				var d := Vector3.ZERO
				d[axe] = s
				var a := Vector3.ZERO
				a[(axe + 1) % 3] = 1.0
				var b := d.cross(a)
				for q: Array in [[-1, -1], [-1, 1], [1, 1], [1, -1]]:
					p.append((d + a * float(q[0]) + b * float(q[1])) * Vector3(w, h, l) * 0.5)
					no.append(d)
		_bande(metal, p, no, couleur, xf)

	## Forme tournée autour de Y : profil [[rayon, y]…] de haut en bas ; `lisse` : normales continues le long du profil.
	func tour(metal: bool, profil: Array, k: int, couleur: String, xf: Transform3D, lisse := false) -> void:
		var pente := []
		for j in profil.size() - 1:
			var d := Vector2(float(profil[j + 1][0]) - float(profil[j][0]), float(profil[j + 1][1]) - float(profil[j][1]))
			pente.append(Vector2(-d.y, d.x).normalized())
		var p := []
		var no := []
		for j in profil.size() - 1:
			var n0: Vector2 = ((pente[maxi(0, j - 1)] as Vector2) + pente[j]).normalized() if lisse else pente[j]
			var n1: Vector2 = ((pente[mini(pente.size() - 1, j + 1)] as Vector2) + pente[j]).normalized() if lisse else pente[j]
			for i in k:
				for q: Array in [[i, j, n0], [i + 1, j, n0], [i + 1, j + 1, n1], [i, j + 1, n1]]:
					var a := TAU * int(q[0]) / k
					var r := float(profil[q[1]][0])
					var m: Vector2 = q[2]
					p.append(Vector3(cos(a) * r, profil[q[1]][1], sin(a) * r))
					no.append(Vector3(cos(a) * m.x, m.y, sin(a) * m.x))
		_bande(metal, p, no, couleur, xf)

	func cyl(metal: bool, r1: float, r2: float, l: float, couleur: String, p: Vector3, d := Vector3.BACK, k := 14) -> void:
		tour(metal, [[0.0, l * 0.5], [r1, l * 0.5], [r2, -l * 0.5], [0.0, -l * 0.5]], k, couleur, Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), p))

	func barre(metal: bool, w: float, h: float, l: float, couleur: String, p: Vector3, d := Vector3.BACK) -> void:
		boite(metal, w, h, l, couleur, Transform3D(Basis(Quaternion(Vector3.BACK, d.normalized())), p))

	func capsule(r: float, l: float, couleur: String, xf: Transform3D) -> void:
		var profil := []
		for i in 5:
			var a := PI * 0.5 * i / 4.0
			profil.append([sin(a) * r, l * 0.5 - r + cos(a) * r])
		for i in 5:
			var a := PI * 0.5 * (1.0 - i / 4.0)
			profil.append([sin(a) * r, -l * 0.5 + r - cos(a) * r])
		tour(false, profil, 12, couleur, xf, true)

	## `devant` : dessiné par-dessus le décor, avec le champ de vision des mains.
	func construire(devant := true) -> ArrayMesh:
		var m := ArrayMesh.new()
		for i in 2:
			if v[i].is_empty():
				continue
			var t := []
			t.resize(Mesh.ARRAY_MAX)
			t[Mesh.ARRAY_VERTEX] = v[i]
			t[Mesh.ARRAY_NORMAL] = n[i]
			t[Mesh.ARRAY_COLOR] = c[i]
			t[Mesh.ARRAY_INDEX] = ix[i]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
			m.surface_set_material(m.get_surface_count() - 1, MainsOutil._matiere(0.28 if i == 0 else 0.75, 0.75 if i == 0 else 0.0, devant))
		return m


static func _matiere(rugosite: float, metal: float, devant: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rugosite
	m.metallic = metal
	if not devant:
		return m
	m.use_z_clip_scale = true
	m.z_clip_scale = 0.1
	m.use_fov_override = true
	m.fov_override = 62.0
	return m


static func _avant_bras() -> ArrayMesh:
	if _bras == null:
		var a := Assemblage.new()
		a.cyl(false, 0.042, 0.029, 1.0, "manche", Vector3.ZERO, Vector3.BACK, 18)
		_bras = a.construire()
	return _bras


static func _mx(x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(rx, ry, rz), EULER_ORDER_XYZ), Vector3(x, y, z))


## Repère d'une main : z vers l'avant-bras (a), y = dos de la main (u).
static func _repere(p: Vector3, a: Vector3, u: Vector3) -> Transform3D:
	var z := a.normalized()
	var y := (u - z * u.dot(z)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p)


## Main fermée autour d'un manche, ou ouverte (paume vers le bas) ; s = +1 droite, −1 gauche. Renvoie le poignet.
static func _gant(a: Assemblage, r: Transform3D, poing: bool, s: float) -> Vector3:
	var de := func(ra: float, l: float, c: String, x: float, y: float, z: float, rx := 0.0, ry := 0.0, rz := 0.0) -> void: a.capsule(ra, l, c, r * _mx(x, y, z, rx, ry, rz))
	var boite := func(w: float, h: float, l: float, c: String, x: float, y: float, z: float) -> void: a.boite(false, w, h, l, c, r * _mx(x, y, z))
	if poing:
		for i in 4:
			de.call(0.0128, 0.074, "gant", 0.0, 0.0, -0.037 + i * 0.0245, 0.0, 0.0, PI * 0.5)       # doigts autour du manche
			de.call(0.0135, 0.05, "gant", 0.004 * s, 0.026, -0.036 + i * 0.024, PI * 0.5)            # premières phalanges
			de.call(0.0105, 0.032, "gant2", 0.0, 0.0405, -0.034 + i * 0.0225, PI * 0.5)              # renforts
		boite.call(0.046, 0.026, 0.07, "gant", 0.0, 0.028, 0.012)
		de.call(0.013, 0.085, "gant", s * 0.033, 0.026, 0.0, PI * 0.5)                               # pouce
		de.call(0.0125, 0.045, "gant2", s * 0.03, 0.02, -0.045, PI * 0.5, s * 0.35)
		boite.call(0.05, 0.008, 0.014, "orange", 0.0, 0.0435, 0.036)
	else:
		boite.call(0.074, 0.02, 0.076, "gant", 0.0, 0.0, 0.004)
		de.call(0.0115, 0.088, "gant", 0.037, 0.0, 0.004, PI * 0.5)
		de.call(0.0115, 0.088, "gant", -0.037, 0.0, 0.004, PI * 0.5)
		boite.call(0.066, 0.008, 0.013, "orange", 0.0, 0.0125, 0.03)
		for i in 4:
			var x := (i - 1.5) * 0.0195
			var l: float = ([0.052, 0.058, 0.056, 0.046] as Array)[i]
			de.call(0.0102, l + 0.02, "gant", x, -0.003, -0.04 - l * 0.5 + 0.006, PI * 0.5 - 0.12)
			de.call(0.0096, l * 0.8 + 0.018, "gant2", x, -0.021, -0.04 - l - 0.014, PI * 0.5 - 0.5)
		de.call(0.0115, 0.075, "gant", s * 0.05, -0.004, -0.012, PI * 0.5, 0.0, s * 0.5)
	a.cyl(false, 0.032, 0.034, 0.05, "gant2", r * Vector3(0, 0.012, 0.07), r.basis.z, 16)
	a.cyl(false, 0.037, 0.037, 0.012, "orange", r * Vector3(0, 0.012, 0.098), r.basis.z, 16)
	return r * Vector3(0, 0.012, 0.115)


## Outils : origine = pointe de travail, avant = −z, le manche revient vers +z.
static func _modele(id: String) -> Dictionary:
	if _modeles.has(id):
		return _modeles[id]
	var a := Assemblage.new()
	var V := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	var droit := Vector3.ZERO
	var gauche := Vector3.ZERO
	var poing := func(p: Vector3, d: Vector3, u: Vector3) -> Vector3: return _gant(a, _repere(p, d, u), true, 1.0)
	var ouverte := func(p: Vector3, d: Vector3, s := -1.0) -> Vector3: return _gant(a, _repere(p, d, Vector3.UP), false, s)
	match id:
		"cliquet", "cle_dyn", "cle_filtre":
			var hd := Vector3(0.93, -0.37, 0).normalized()
			var lon: float = {"cliquet": 0.27, "cle_dyn": 0.42, "cle_filtre": 0.3}[id]
			var tete := Vector3(0, 0, 0.05)
			if id == "cle_filtre":
				a.cyl(true, 0.044, 0.046, 0.075, "sombre", V.call(0, 0, 0.036), Vector3.BACK, 16)
				a.cyl(true, 0.047, 0.047, 0.012, "acier", V.call(0, 0, 0.07), Vector3.BACK, 16)
			else:
				a.cyl(true, 0.0135, 0.0135, 0.042, "acier", V.call(0, 0, 0.019), Vector3.BACK, 16)
				a.cyl(true, 0.0105, 0.0105, 0.012, "chrome", V.call(0, 0, -0.004), Vector3.BACK, 6)
			a.cyl(true, 0.029, 0.029, 0.022, "chrome", tete, Vector3.BACK, 24)
			a.cyl(true, 0.02, 0.02, 0.026, "acier", V.call(0, 0, 0.062), Vector3.BACK, 16)
			a.barre(true, 0.02, 0.011, lon * 0.58, "chrome", tete + hd * (lon * 0.29 + 0.02), hd)
			var gc := tete + hd * (lon * 0.79 + 0.02)
			a.cyl(false, 0.0125, 0.0125, lon * 0.42, {"cliquet": "rouge", "cle_dyn": "noir", "cle_filtre": "jaune"}[id], gc, hd, 14)
			for i in 5:
				a.cyl(false, 0.0138, 0.0138, 0.005, "noir", gc + hd * ((i - 2) * 0.02), hd, 14)
			if id == "cle_dyn":
				a.barre(false, 0.034, 0.006, 0.05, "jaune", tete + hd * (lon * 0.45) + Vector3(0, 0.016, 0), hd)
			else:
				a.barre(true, 0.008, 0.008, 0.026, "acier", V.call(0.02, 0.03, 0.075), V.call(1, 0.4, 0))
			droit = poing.call(gc, hd, V.call(0, 0.45, 0.89))
			gauche = ouverte.call(V.call(-0.075, -0.015, 0.1), V.call(-0.45, -0.25, 0.86))
		"tournevis":
			var d := Vector3(0.2, -0.22, 0.95).normalized()
			a.cyl(true, 0.0048, 0.0048, 0.19, "acier", V.call(0, 0, 0.095), Vector3.BACK, 10)
			a.cyl(false, 0.0165, 0.0165, 0.11, "jaune", V.call(0, 0, 0.24), d, 14)
			a.cyl(false, 0.0185, 0.0185, 0.02, "rouge", V.call(0, 0, 0.2), d, 14)
			droit = poing.call(V.call(0, -0.012, 0.245), d, V.call(0, 0.5, 0.87))
			gauche = ouverte.call(V.call(-0.17, -0.13, 0.22), V.call(-0.4, -0.35, 0.85))
		"boulonneuse":
			a.cyl(true, 0.015, 0.015, 0.036, "acier", V.call(0, 0, 0.02), Vector3.BACK, 6)
			a.cyl(true, 0.026, 0.026, 0.04, "sombre", V.call(0, 0, 0.056), Vector3.BACK, 18)
			a.cyl(false, 0.038, 0.038, 0.2, "canard", V.call(0, 0, 0.17), Vector3.BACK, 20)
			a.boite(false, 0.05, 0.014, 0.12, "noir", _mx(0, 0.036, 0.19))
			a.boite(false, 0.034, 0.12, 0.045, "noir", _mx(0, -0.09, 0.22, 0.25))
			a.boite(false, 0.062, 0.045, 0.1, "noir", _mx(0, -0.175, 0.22))
			a.boite(false, 0.064, 0.012, 0.09, "jaune", _mx(0, -0.152, 0.22))
			droit = poing.call(V.call(0, -0.09, 0.215), V.call(0, -0.93, 0.37), V.call(0, 0.37, 0.93))
			gauche = ouverte.call(V.call(-0.075, -0.19, 0.19), V.call(-0.45, -0.35, 0.82))
		"bidon":
			a.cyl(false, 0.016, 0.016, 0.05, "blanc", V.call(0, -0.025, 0), Vector3.UP)
			a.cyl(false, 0.0185, 0.0185, 0.016, "jaune", V.call(0, -0.002, 0), Vector3.UP)
			a.boite(false, 0.115, 0.19, 0.075, "blanc", _mx(0, -0.145, 0))
			a.boite(false, 0.07, 0.09, 0.002, "orange", _mx(0, -0.145, -0.0385))
			for q: Array in [[0.11, 0.022, -0.12, 0.06], [0.02, 0.05, -0.06, 0.04], [0.02, 0.05, -0.18, 0.04]]:
				a.boite(false, 0.018, q[0], q[1], "blanc", _mx(0, q[2], q[3]))
			droit = poing.call(V.call(0, -0.12, 0.068), V.call(0.2, -0.55, 0.8), V.call(0, 0.8, 0.55))
			gauche = ouverte.call(V.call(-0.02, -0.25, -0.01), V.call(-0.4, -0.25, 0.88))
		"entonnoir":
			a.cyl(false, 0.064, 0.013, 0.1, "jaune", V.call(0, 0.05, 0), Vector3.UP, 22)
			a.cyl(false, 0.066, 0.066, 0.008, "jaune", V.call(0, 0.1, 0), Vector3.UP, 22)
			a.cyl(false, 0.06, 0.06, 0.002, "sombre", V.call(0, 0.105, 0), Vector3.UP, 22)
			a.cyl(false, 0.011, 0.011, 0.04, "jaune", V.call(0, -0.015, 0), Vector3.UP)
			droit = poing.call(V.call(0.09, 0.07, 0.06), V.call(0.35, -0.3, 0.9), V.call(0, 0.8, 0.2))
			gauche = ouverte.call(V.call(-0.1, 0.06, 0.12), V.call(-0.5, -0.2, 0.84))
		"pinces":
			for s: float in [-1.0, 1.0]:
				a.barre(true, 0.016, 0.008, 0.07, "acier", V.call(s * 0.007, 0, 0.02), V.call(s * 0.07, 0, 1))
				a.cyl(false, 0.0085, 0.0085, 0.15, "rouge", V.call(s * 0.03, -0.01, 0.15), V.call(s * 0.2, -0.1, 1))
			a.cyl(true, 0.008, 0.008, 0.02, "sombre", V.call(0, 0, 0.05), Vector3.UP, 10)
			droit = poing.call(V.call(0.03, -0.025, 0.15), V.call(0.1, -0.22, 0.95), V.call(0, 0.7, 0.35))
			gauche = ouverte.call(V.call(-0.15, -0.1, 0.15), V.call(-0.4, -0.3, 0.85))
		"presse":
			a.cyl(true, 0.02, 0.02, 0.2, "acier", V.call(0, 0, 0.1))
			a.boite(true, 0.09, 0.09, 0.014, "sombre", _mx(0, 0, -0.006))
			a.boite(false, 0.03, 0.1, 0.03, "noir", _mx(0, 0, 0.22))
			a.boite(false, 0.05, 0.03, 0.04, "rouge", _mx(0, 0, 0.2))
			droit = poing.call(V.call(0, -0.01, 0.25), V.call(0.1, -0.2, 0.95), V.call(0, 0.7, 0.35))
			gauche = ouverte.call(V.call(-0.16, -0.1, 0.2), V.call(-0.4, -0.3, 0.85))
		"seringue":
			a.cyl(true, 0.0035, 0.0035, 0.07, "chrome", V.call(0, 0, 0.035), Vector3.BACK, 8)
			a.cyl(false, 0.016, 0.016, 0.17, "blanc", V.call(0, 0, 0.155))
			a.cyl(true, 0.0045, 0.0045, 0.1, "acier", V.call(0, 0, 0.29), Vector3.BACK, 8)
			a.boite(false, 0.06, 0.01, 0.018, "blanc", _mx(0, 0, 0.245))
			a.cyl(false, 0.018, 0.018, 0.01, "noir", V.call(0, 0, 0.34))
			droit = poing.call(V.call(0, -0.02, 0.17), V.call(0.1, -0.2, 0.95), V.call(0, 0.7, 0.35))
			gauche = ouverte.call(V.call(-0.1, -0.04, 0.34), V.call(-0.35, -0.25, 0.9))
		"pistolet":
			# buse et chapeau d'air à cornes, corps long, petit godet penché en arrière, gâchette, crosse et tuyau
			a.cyl(true, 0.005, 0.01, 0.022, "chrome", V.call(0, 0, -0.004), Vector3.FORWARD, 14)
			a.cyl(true, 0.021, 0.024, 0.024, "sombre", V.call(0, 0, 0.018), Vector3.FORWARD, 20)
			for s: float in [-1.0, 1.0]:
				a.boite(true, 0.009, 0.01, 0.022, "sombre", _mx(s * 0.018, 0, 0.002))
			a.cyl(true, 0.014, 0.017, 0.15, "chrome", V.call(0, 0, 0.1), Vector3.FORWARD, 18)
			a.boite(true, 0.024, 0.036, 0.06, "acier", _mx(0, -0.004, 0.14))
			a.cyl(true, 0.008, 0.008, 0.03, "sombre", V.call(0, 0.004, 0.188), Vector3.BACK, 12)
			a.cyl(true, 0.007, 0.007, 0.04, "chrome", V.call(0, 0.03, 0.085), V.call(0, 1, 0.25), 12)
			a.cyl(false, 0.029, 0.013, 0.058, "blanc", V.call(0, 0.073, 0.096), V.call(0, 1, 0.25), 20)
			a.cyl(false, 0.031, 0.031, 0.008, "noir", V.call(0, 0.105, 0.104), V.call(0, 1, 0.25), 20)
			a.boite(true, 0.022, 0.15, 0.028, "acier", _mx(0, -0.085, 0.168, -0.22))
			a.boite(true, 0.009, 0.075, 0.009, "chrome", _mx(0, -0.045, 0.108, -0.12))
			a.cyl(false, 0.008, 0.008, 0.16, "rouge", V.call(0, -0.235, 0.21), V.call(0, 1, -0.25), 12)
			droit = poing.call(V.call(0, -0.1, 0.172), V.call(0.05, -0.62, 0.78), V.call(0, 0.62, 0.78))
			gauche = ouverte.call(V.call(-0.2, -0.16, 0.24), V.call(-0.4, -0.35, 0.85))
		"ponceuse":
			a.cyl(false, 0.075, 0.075, 0.018, "orange", V.call(0, 0, 0.0), Vector3.UP, 26)
			a.cyl(false, 0.05, 0.066, 0.05, "noir", V.call(0, 0.034, 0.0), Vector3.UP, 24)
			a.cyl(false, 0.03, 0.036, 0.07, "canard", V.call(0, 0.09, 0.01), V.call(0, 1, 0.15), 20)
			a.cyl(false, 0.016, 0.02, 0.12, "noir", V.call(0, 0.07, 0.1), V.call(0, 0.15, 1), 14)
			droit = poing.call(V.call(0, 0.075, 0.11), V.call(0.15, 0.05, 0.98), Vector3.UP)
			gauche = ouverte.call(V.call(-0.02, 0.135, 0.02), V.call(-0.55, -0.1, 0.8))
		"valise":
			a.boite(false, 0.26, 0.17, 0.022, "noir", _mx(0, 0, 0))
			a.boite(false, 0.2, 0.125, 0.002, "ecran", _mx(0, 0.004, 0.012))
			for i in 5:
				a.boite(false, 0.02, 0.012 + 0.014 * (i * 7 % 5), 0.002, "blanc", _mx(-0.06 + i * 0.03, -0.02, 0.0135))
			for s: float in [-1.0, 1.0]:
				a.boite(false, 0.022, 0.18, 0.03, "orange", _mx(s * 0.13, 0, 0))
			droit = ouverte.call(V.call(0.14, -0.05, 0.03), V.call(0.3, -0.5, 0.8), 1.0)
			gauche = ouverte.call(V.call(-0.14, -0.05, 0.03), V.call(-0.3, -0.5, 0.8))
		_:
			droit = ouverte.call(V.call(0.1, -0.03, -0.02), V.call(0.4, -0.3, 0.87), 1.0)
			gauche = ouverte.call(V.call(-0.1, -0.03, -0.02), V.call(-0.4, -0.3, 0.87))
	_modeles[id] = {"maillage": a.construire(), "poignets": [droit, gauche]}
	return _modeles[id]
