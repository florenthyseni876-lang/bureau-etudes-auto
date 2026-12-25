class_name Moteur3dBE
extends Node3D
## Le moteur conçu, en 3D (portage de js/07-moteur-3d.js build3D, mêmes cotes et mêmes pièces) : bloc, culasses, distribution, équipage
## mobile animé, admission, échappement, turbos, accessoires, capteurs ; moteurs en ligne, en V, en W, à plat et rotatifs.
##
##   var m := Moteur3dBE.creer(moteur)      nœud en mètres, centré ; `m.rayon` = sa taille
##   m.poser(angle)      m.ecorcher(true)      m.chauffer(temperatures)      m.designer(i)
##
## Pièces : `m.pieces` = [{name, desc, genre, noeuds, mats}] ; genre « shell » (transparente en écorché), « inner » (visible seulement en
## écorché), « keep » (toujours visible), "" (cachée en écorché).

const CHALEUR := [["Bloc", "block"], ["Carter d'huile", "oil"], ["Culasse", "head"], ["Couvre", "cover"], ["Carter de distribution", "cover"], ["Carters de rotor", "head"], ["Flasques", "block"], ["Rotors", "pist"], ["Carter avant", "cover"],
	["Collecteur d'éch", "man"], ["Collecteurs d'éch", "man"], ["Turbo", "turbo"], ["Ligne", "pipe"], ["Catalyseur", "cat"], ["Sonde", "pipe"], ["Pistons", "pist"], ["Échangeur", "ic"]]

var pieces: Array[Dictionary] = []
var rayon := 0.5
var G: GeoMoteurBE
var E: MoteurBE
var S: Dictionary
var _racine: Node3D
var _groupes := {}
var _cyl: Array[Dictionary] = []
var _soupapes: Array[Dictionary] = []
var _rotors: Array[Dictionary] = []
var _ecorche := false
var _designe := -1
# matières
var mAlu: Material
var mFer: Material
var mAcier: Material
var mNoir: Material
var mCon: Material
var mCaou: Material
var mTuyau: Material
var mCuivre: Material
var mRouge: Material
var mTurbine: Material
var mJaune: Material
var mEch: Material


## `s` : copie des réglages quand la fabrication se fait dans un autre fil (l'écran continue de les changer).
static func creer(moteur: MoteurBE, s := {}) -> Moteur3dBE:
	var m := Moteur3dBE.new()
	m.E = moteur
	m.S = moteur.S if s.is_empty() else s
	m._construire()
	return m


static func _m(h: int, rug: float, met: float) -> Material:
	return MateriauxVoiture.uni(Color.hex((h << 8) | 0xff), rug, met * 0.85)


static func V(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


func _n(x: Variant, d := 0) -> String:
	return OutilsBE.nombre(float(x), d)


func _bas(t: String) -> String:
	return t.left(1).to_lower() + t.substr(1)


# ═══════════ Accessoires communs ═══════════

func _capteur(p: Dictionary, c: Vector3, d: Vector3, l: float, r := 8.0) -> void:
	var u := d.normalized()
	var q := c + u * l
	G.hexa(p, mAcier, c + u * 3.0, u, r * 1.25, 6)
	G.fut(p, mAcier, c + u * 5.0, q, r * 0.7)
	G.boite(p, mCon, q + u * r * 0.7, Vector3(r * 1.7, r * 2.0, r * 1.5), GeoMoteurBE.base_y(u))


func _poulie(p: Dictionary, y: float, z: float, r: float, m: Material = null, x0 := -50.0) -> void:
	m = m if m else mAcier
	var n := 6 if r >= 40.0 else (5 if r >= 28.0 else 4)
	var pr := [[-4, 0.01], [-4, r * 0.2], [0, r * 0.2], [0, r * 0.5], [3, r * 0.5], [3, r * 0.9], [4.5, r - 1.6]]
	for i in n:
		pr.append([4.5 + 3.0 * i + 1.5, r])
		pr.append([4.5 + 3.0 * (i + 1), r - 1.6])
	pr.append_array([[4.5 + 3.0 * n + 1.0, r * 0.93], [24, r * 0.9], [24, 0.01]])
	G.tour(p, m, pr, V(x0, y, z), 16 if r < 30.0 else (22 if r < 45.0 else 28))
	G.hexa(p, mAcier, V(x0 - 6.5, y, z), Vector3.RIGHT, r * 0.15, 5)
	for i in (4 if r >= 28.0 else 3):
		var a := i * TAU / (4 if r >= 28.0 else 3) + 0.4
		G.hexa(p, mAcier, V(x0 - 0.5, y + cos(a) * r * 0.36, z + sin(a) * r * 0.36), Vector3.RIGHT, maxf(2.4, r * 0.06), 2.6)


## Galet tendeur au milieu du plus long brin ; renvoie sa poulie.
func _tendeur(poulies: Array, bx: float) -> Vector3:
	var l := GeoMoteurBE.ranger(poulies)
	var bi := 0
	var bd := 0.0
	for i in l.size():
		var b: Vector3 = l[(i + 1) % l.size()]
		var d: float = Vector2(b.x - l[i].x, b.y - l[i].y).length() - l[i].z - b.z
		if d > bd:
			bd = d
			bi = i
	var a: Vector3 = l[bi]
	var b: Vector3 = l[(bi + 1) % l.size()]
	var t := Vector2(b.x - a.x, b.y - a.y).normalized()
	var ny := t.y
	var nz := -t.x
	var y := (a.x + b.x) * 0.5 + ny * 28.0
	var z := (a.y + b.y) * 0.5 + nz * 28.0
	var p := G.piece("Galet tendeur d'accessoires", "Maintient la courroie tendue : un ressort pousse le bras contre elle, et le galet tourne librement")
	_poulie(p, y, z, 22, mAlu, bx - 12.0)
	var py := y - ny * 70.0
	var pz := z - nz * 70.0
	G.boite(p, mAlu, V(bx + 20.0, (y + py) * 0.5, (z + pz) * 0.5), Vector3(18, 70, 10), GeoMoteurBE.base_y(V(0, ny, nz)))
	G.fut(p, mAlu, V(bx + 14, py, pz), V(bx + 26, py, pz), 17)
	G.hexa(p, mAcier, V(bx + 12, py, pz), Vector3.RIGHT, 6, 5)
	G.fut(p, mAcier, V(bx + 24, y - ny * 24, z - nz * 24), V(bx + 24, y - ny * 58, z - nz * 58), 6)
	return Vector3(y, z, 22)


func _amortisseur(p: Dictionary, x0: float, R: float) -> void:
	G.tour(p, mAcier, [[-6, 0.01], [-6, R * 0.22], [0, R * 0.24], [0, R * 0.62], [24, R * 0.62], [24, 0.01]], V(x0, 0, 0), 24, "vil")
	G.tour(p, mCaou, [[1.5, R * 0.62], [1.5, R * 0.78], [23, R * 0.78], [23, R * 0.62]], V(x0, 0, 0), 32, "vil")
	var pr := [[3, R * 0.77], [3, R * 0.88], [5, R * 0.96], [6, R - 1.6]]
	for i in 6:
		pr.append([6.0 + 2.8 * i + 1.4, R])
		pr.append([6.0 + 2.8 * (i + 1), R - 1.6])
	pr.append_array([[23, R * 0.97], [24, R * 0.9], [24, R * 0.77]])
	G.tour(p, mAcier, pr, V(x0, 0, 0), 40, "vil")
	G.hexa(p, mAcier, V(x0 - 9, 0, 0), Vector3.RIGHT, R * 0.2, 6, "vil")
	for i in 5:
		var a := i * TAU / 5.0 + 0.3
		G.hexa(p, mAcier, V(x0 - 1.5, cos(a) * R * 0.43, sin(a) * R * 0.43), Vector3.RIGHT, 3.4, 3, "vil")
	G.boite(p, mAlu, V(x0 + 4.5, 0, R * 0.95), Vector3(2, 5, 3), Basis.IDENTITY, "vil")


func _alternateur(y: float, z: float, xs: float, xe: float, r: float, desc: String) -> Dictionary:
	var p := G.piece("Alternateur", desc)
	var dedans := 1.0 if z < 0.0 else -1.0
	G.fut_x(p, mAlu, xs, xs + 42, y, z, r)
	G.fut_x(p, mFer, xs + 42, xs + 76, y, z, r - 1)
	G.fut_x(p, mAlu, xs + 76, xe - 10, y, z, r - 2)
	G.fut_x(p, mNoir, xe - 10, xe, y, z, r - 12)
	for q: Array in [[10, xs + 90, r - 2, Vector3(22, 1.6, 9), 0.0], [8, xs + 14, r - 0.5, Vector3(12, 1.6, 7), 0.2]]:
		for i in int(q[0]):
			var a := i * TAU / float(q[0]) + float(q[4])
			G.boite(p, mNoir, V(q[1], y + cos(a) * float(q[2]), z + sin(a) * float(q[2])), q[3], Basis(Vector3.RIGHT, a))
	for i in 9:
		var a := i * TAU / 9.0
		G.boite(p, mAcier, V(xs - 8, y + cos(a) * r * 0.55, z + sin(a) * r * 0.55), Vector3(8, r * 0.4, 1.6), Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, 0.5))
	G.fut(p, mAcier, V(xs - 12, y, z), V(xs - 4, y, z), r * 0.3)
	for x: float in [xs + 4, xe - 26]:
		G.boite(p, mAlu, V(x, y, z + dedans * (r + 7)), Vector3(16, 22, 18))
		G.hexa(p, mAcier, V(x + 10, y, z + dedans * (r + 7)), Vector3.RIGHT, 6, 5)
	G.fut(p, mAcier, V(xe, y + r * 0.42, z), V(xe + 14, y + r * 0.42, z), 4)
	G.fut(p, mRouge, V(xe + 1, y + r * 0.42, z), V(xe + 15, y + r * 0.42, z), 7.5, 6.5)
	G.boite(p, mCon, V(xe + 4, y - r * 0.3, z), Vector3(12, 22, 26))
	return p


func _clim(y: float, z: float, xs: float, xe: float, r: float, pr: float, desc: String) -> Dictionary:
	var p := G.piece("Compresseur de climatisation", desc)
	var dedans := 1.0 if z < 0.0 else -1.0
	G.fut_x(p, mAcier, xs + 6, xe - 22, y, z, r)
	G.fut_x(p, mAlu, xe - 22, xe, y, z, r + 2)
	G.fut_x(p, mAlu, xs - 14, xs + 6, y, z, pr * 0.9)
	for x: float in [xs + 30, xs + 60]:
		G.fut_x(p, mAcier, x - 2.5, x + 2.5, y, z, r + 1.4)
	G.hexa(p, mAcier, V(xs - 18, y, z), Vector3.RIGHT, 8, 5)
	G.fut_x(p, mNoir, xs - 14, xs - 6, y, z, pr + 8)
	for q: Array in [[25.0, 9.0, mCaou], [55.0, 6.5, mAlu]]:
		var px := xe - float(q[0])
		var ra := float(q[1])
		G.fut(p, mAlu, V(px, y + r - 4, z), V(px, y + r + 20, z), ra + 3)
		G.hexa(p, mAcier, V(px, y + r + 20, z), Vector3.UP, ra + 2, 5)
		G.tuyau(p, q[2], [V(px, y + r + 20, z), V(px - 8, y + r + 40, z - dedans * 6), V(-30, y + r + 44, z - dedans * 14), V(-120, y + r + 30, z - dedans * 36)], ra, mAcier)
	for s: float in [-1.0, 1.0]:
		G.boite(p, mAlu, V(xe - 12, y + s * (r + 6), z), Vector3(18, 16, 26))
		G.hexa(p, mAcier, V(xe - 4, y + s * (r + 6), z), Vector3.RIGHT, 5.5, 5)
	return p


## Un turbo en `t`, relié au collecteur `cl` ; renvoie [sortie d'échappement, sortie d'air comprimé].
func _turbo(p: Dictionary, t: Vector3, cl: Vector3) -> Array:
	var ph := atan2(cl.z - t.z, cl.y - t.y)
	var u := V(0, cos(ph), sin(ph))
	var w := V(0, -u.z, u.y)
	var X := Vector3.RIGHT
	var et: bool = S.turboType == "et"
	G.fut_x(p, mCuivre if et else mAcier, t.x - 62, t.x - 25, t.y, t.z, 36 if et else 25)
	G.volute(p, mTurbine, t, 30, 37, 8, 22, ph)
	G.fut_x(p, mTurbine, t.x - 26, t.x - 19, t.y, t.z, 44)
	var to := t + u * 56.0
	G.fut(p, mTurbine, t + u * 34.0, to, 22)
	G.fut(p, mAcier, to, to + u * 7.0, 31)
	for sx: float in [-1.0, 1.0]:
		for sw: float in [-1.0, 1.0]:
			G.hexa(p, mAcier, to + u * 9.0 + X * sx * 17.0 + w * sw * 17.0, u, 4.2, 4)
			G.hexa(p, mAcier, V(t.x - 82 + sx * 14, t.y + 70, t.z + sw * 14), Vector3.UP, 4, 4)
	G.fut_x(p, mTurbine, t.x + 20, t.x + 44, t.y, t.z, 27)
	G.fut_x(p, mAcier, t.x + 44, t.x + 51, t.y, t.z, 35)
	for i in 4:
		var a := i * PI * 0.5 + 0.78
		G.hexa(p, mAcier, V(t.x + 54, t.y + cos(a) * 28, t.z + sin(a) * 28), X, 4.2, 4)
	if S.turboType == "vgt":
		G.fut_x(p, mAcier, t.x - 20, t.x + 20, t.y - 66, t.z, 15)
	G.volute(p, mAlu, V(t.x - 82, t.y, t.z), 28, 34, 7, 19, 0.0)
	G.fut_x(p, mAlu, t.x - 66, t.x - 62, t.y, t.z, 40)
	G.fut(p, mAlu, V(t.x - 82, t.y + 30, t.z), V(t.x - 82, t.y + 62, t.z), 17, 16)
	G.fut(p, mAlu, V(t.x - 82, t.y + 62, t.z), V(t.x - 82, t.y + 68, t.z), 22)
	G.fut_x(p, mAlu, t.x - 124, t.x - 98, t.y, t.z, 31)
	G.fut(p, mAlu, V(t.x - 136, t.y, t.z), V(t.x - 124, t.y, t.z), 37, 31)
	G.anneau(p, mAcier, V(t.x - 112, t.y, t.z), X, 32.5, 1.8)
	G.fut_x(p, mAcier, t.x - 96, t.x - 62, t.y + 10, t.z + 66, 18)
	G.fut(p, mAcier, V(t.x - 62, t.y + 10, t.z + 66), V(t.x + 8, t.y + 34, t.z + 38), 3)
	G.fut_x(p, mCuivre, t.x - 50, t.x - 36, t.y + 30, t.z, 7)
	G.hexa(p, mAcier, V(t.x - 43, t.y + 36, t.z), Vector3.UP, 8, 5)
	return [V(t.x + 54, t.y, t.z), V(t.x - 82, t.y + 68, t.z)]


func _demarreur(Lx: float, y: float, z: float) -> void:
	var p := G.piece("Démarreur", "Lance le moteur en entraînant la couronne du volant")
	var s := signf(z)
	G.fut_x(p, mFer, Lx - 110, Lx + 2, y, z, 36)
	G.fut_x(p, mAcier, Lx - 90, Lx - 20, y + 46, z, 18)
	G.fut_x(p, mAcier, Lx + 2, Lx + 16, y, z, 22)
	G.fut_x(p, mNoir, Lx - 118, Lx - 110, y, z, 30)
	for x: float in [Lx - 90, Lx - 62]:
		G.fut_x(p, mAcier, x - 2.5, x + 2.5, y, z, 37.5)
	for sd: float in [-1.0, 1.0]:
		G.fut_x(p, mAcier, Lx - 124, Lx - 80, y + 26, z + sd * 16, 2.8)
		G.hexa(p, mAcier, V(Lx - 126, y + 26, z + sd * 16), Vector3.RIGHT, 5.4, 5)
		G.hexa(p, mAcier, V(Lx - 6, y + sd * 38, z), Vector3.RIGHT, 7, 6)
	G.fut_x(p, mAcier, Lx - 104, Lx - 90, y + 52, z + 7, 4)
	G.fut(p, mRouge, V(Lx - 92, y + 52, z + 7), V(Lx - 106, y + 52, z + 7), 7.5, 6.5)
	G.fut_x(p, mAcier, Lx - 98, Lx - 90, y + 52, z - 9, 3)
	G.tuyau(p, mCaou, [V(Lx - 106, y + 52, z + 7), V(Lx - 124, y + 38, z + 7 + s * 14), V(Lx - 116, y - 10, z + s * 44), V(Lx - 70, y - 34, z + s * 62)], 5.5)
	G.boite(p, mAlu, V(Lx - 1, y, z), Vector3(8, 90, 34))


func _filtre(p: Dictionary, a: Vector3, b: Vector3, r: float) -> void:
	var bleu := _m(0x1f4f9c, 0.5, 0.3)
	var d := (b - a).normalized()
	G.fut(p, bleu, a, b, r)
	G.fut(p, mAlu, a - d * 14.0, a, r + 6)
	G.fut(p, mAcier, a + d, a + d * 6.0, r + 1.5)
	G.fut(p, bleu, b, b + d * 5.0, r, r - 6)
	G.hexa(p, mAcier, b + d * 9.0, d, 13, 8)
	for k: float in [0.12, 0.88]:
		G.anneau(p, bleu, a.lerp(b, k), d, r + 0.3, 1.4)


func _ligne(p: Dictionary, cat: Variant, p2: Vector3, p3: Vector3, p4: Vector3, sortie: Vector3) -> void:
	G.tuyau(p, mTuyau, [sortie, p2, p3, p4], 26)
	p.pin = p4
	if cat is Dictionary:
		G.fut(cat, mAcier, p3.lerp(p4, 0.22), p3.lerp(p4, 0.78), 50)
		G.fut(cat, mAcier, p3.lerp(p4, 0.1), p3.lerp(p4, 0.22), 27, 50)
		G.fut(cat, mAcier, p3.lerp(p4, 0.78), p3.lerp(p4, 0.9), 50, 27)


# ═══════════ Construction ═══════════

func _construire() -> void:
	G = GeoMoteurBE.new()
	mAlu = _m(0xaeb5bc, 0.5, 0.7)
	mFer = _m(0x34373b, 0.78, 0.4)
	mAcier = _m(0x8c949c, 0.4, 0.8)
	mNoir = _m(0x1c1f24, 0.75, 0.05)
	mCon = _m(0x2d3138, 0.7, 0.05)
	mCaou = _m(0x121315, 0.92, 0.0)
	mTuyau = _m(0x7b6656, 0.62, 0.5)
	mCuivre = _m(0xb87333, 0.45, 0.8)
	mRouge = _m(0xb3221c, 0.6, 0.1)
	mTurbine = _m(0x4b4640, 0.75, 0.5)
	mJaune = _m(0xf2a900, 0.55, 0.1)
	mEch = _m(0x5a4a40, 0.85, 0.4) if S.manifold == "cast" else (_m(0xb5b0a6, 0.3, 0.9) if S.manifold == "tub" else _m(0xb89257, 0.3, 0.9))
	if E.rot > 0.0:
		_rotatif()
	else:
		_pistons()
	_assembler()
	poser(0.0)
	ecorcher(false)


func _assembler() -> void:
	_racine = Node3D.new()
	add_child(_racine)
	for id: String in _groupes:
		_racine.add_child(_groupes[id])
	for p in G.pieces:
		p.noeuds = []
		p.mats = []
		var copies := {}
		for g: String in p.lots:
			var mesh := ArrayMesh.new()
			for m: Material in p.lots[g]:
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = p.lots[g][m].v
				a[Mesh.ARRAY_NORMAL] = p.lots[g][m].n
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				if not copies.has(m):   # une copie par pièce : elle chauffe et devient transparente seule
					copies[m] = m.duplicate()
					p.mats.append({"m": copies[m], "c": (m as BaseMaterial3D).albedo_color, "me": (m as BaseMaterial3D).metallic})
				mesh.surface_set_material(mesh.get_surface_count() - 1, copies[m])
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			(_racine if g == "" else _groupes[g]).add_child(mi)
			p.noeuds.append(mi)
		p.erase("lots")
		p.chaleur = "amb"
		for x: Array in CHALEUR:
			if str(p.name).begins_with(x[0]):
				p.chaleur = x[1]
				break
	pieces = G.pieces
	G = null
	_racine.scale = Vector3.ONE * 0.001


func _groupe(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = id
	_groupes[id] = n
	return n


# ═══════════ Moteurs à pistons ═══════════

func _pistons() -> void:
	var c := E.c
	var R := GeoMoteurBE.rang
	var bore := float(S.bore)
	var course := float(S.stroke)
	var r := course / 2.0
	var l := course * 1.7
	var pc := bore * 0.34
	var ph := bore * 0.62
	var deck := r + l + pc + 3.0
	var vt := str(S.valvetrain)
	var dohc := vt.begins_with("dohc")
	var headH := bore * 0.5 + (22.0 if vt == "ohv" else (40.0 if vt == "sohc" else 52.0))
	var Rc := r + 34.0
	var pitch := bore + 9.0
	var deux: bool = c.lay != "I"
	var plat: bool = c.lay == "F"
	var enV: bool = c.lay == "V"
	var w := OutilsBE.vrai(c, "w")
	var k := int(float(c.n) / 2.0) if deux else int(c.n)
	var feux: Dictionary = OutilsBE.table("BANKFIRE")
	var fire: Array = feux.get(str(k), feux["4"])
	var pitchB := pitch * 0.62 if w else pitch
	var bw := bore * 0.55 if w else 0.0
	var hb := bore / 2.0 + bw / 2.0
	var Lx := 40.0 + k * pitchB + (pitch * 0.4 if deux else 0.0)
	var a := (PI / 2.0 if plat else float(c.ang) / 2.0 * PI / 180.0) if deux else 0.0
	var dz := E.dz
	var ecu: bool = S.fuelSys != "carb" and S.fuelSys != "idi"
	var haut := deck + headH
	var rangs := []
	for bi in (2 if deux else 1):
		var xs := []
		for i in k:
			xs.append(20.0 + (pitch * 0.4 if bi == 1 else 0.0) + pitchB * (i + 0.5))
		rangs.append({"b": (-a if bi == 0 else a) if deux else 0.0, "out": -1.0 if deux and bi == 0 else 1.0, "xs": xs, "col": Vector3.ZERO})
	var b0 := float(rangs[0].b)
	var o0 := float(rangs[0].out)
	var nb := rangs.size()
	var X := Vector3.RIGHT
	var mBloc := mAlu if S.blockMat == "alu" else (_m(0xa7a9a2, 0.55, 0.6) if S.blockMat == "mg" else (_m(0x565b62, 0.65, 0.55) if S.blockMat == "cgi" else mFer))
	var mTete := mAlu if S.headMat == "alu" else mFer
	var mCouv := _m(0x1f2227, 0.82, 0.1)
	var mCarter := _m(0x9aa1a8, 0.5, 0.7) if S.blockMat == "alu" or S.blockMat == "mg" else _m(0x2b2e33, 0.65, 0.45)
	var mDist := _m(0x23272d, 0.7, 0.15) if S.timing == "belt" else _m(0x9fa7ae, 0.5, 0.7)
	var mVil := _m(0x6f7882, 0.4, 0.8)
	var mBielle := _m(0x9aa3ad, 0.4, 0.8)
	_groupe("vil")

	# ── carcasse ──
	var pBloc := G.piece("Bloc-cylindres", "%s, %s, cylindres : %s" % [OutilsBE.t("BLOCK", S.blockMat).n, _bas(c.full), _bas(OutilsBE.t("LINER", S.liner).n)], "shell")
	for bk: Dictionary in rangs:
		var b := float(bk.b)
		G.boite_r(pBloc, mBloc, b, Lx / 2.0, (deck + Rc * 0.4) / 2.0, 0, Lx, deck - Rc * 0.4, bore + bw + 38.0)
		for i in k + 1:
			var x := clampf(20.0 + (pitch * 0.4 if bk == rangs[-1] and deux else 0.0) + pitch * i, 6.0, Lx - 6.0)
			for s: float in [-1.0, 1.0]:
				G.boite_r(pBloc, mBloc, b, x, deck * 0.62, s * (hb + 21.0), 8, deck * 0.5, 6)
		for i in k:
			var x := float(bk.xs[i])
			for s: float in [-1.0, 1.0]:
				var dn: Vector3 = R.call(b, 0.0, 0.0, s)
				var pl: Vector3 = R.call(b, x, deck * 0.4, s * (hb + 19.0))
				G.fut(pBloc, mCuivre, pl, pl + dn * 4.0, 13, 12.2)
				G.anneau(pBloc, mAcier, pl + dn * 2.0, dn, 12.6, 1.5)
				if i % 2 == 0:
					var bp: Vector3 = R.call(b, x + pitchB * 0.5, deck * 0.8, s * (hb + 19.0))
					G.fut(pBloc, mBloc, bp, bp + dn * 9.0, 12)
					G.vis(pBloc, mAcier, bp + dn * 9.0, dn, 6)
	G.fut_x(pBloc, mBloc, 0, Lx, 0, 0, Rc + 14.0)
	if not plat:
		G.boite(pBloc, mBloc, V(Lx / 2.0, -Rc * 0.5, 0), Vector3(Lx, Rc, 2.0 * (Rc + 14.0)))
	G.fut_x(pBloc, mBloc, Lx - 8, Lx + 4, 0, 0, Rc + 86.0)
	for i in 10:
		var an := i * TAU / 10.0 + 0.2
		G.hexa(pBloc, mAcier, V(Lx + 6.5, cos(an) * (Rc + 80.0), sin(an) * (Rc + 80.0)), X, 4.6, 5)
	var pCarter := G.piece("Carter d'huile", "Réserve et refroidit l'huile moteur", "shell")
	if plat:
		G.boite(pCarter, mCarter, V(Lx / 2.0, -Rc - 28.0, 0), Vector3(Lx - 40.0, 44, 2.0 * Rc))
	else:
		G.boite(pCarter, mCarter, V(Lx / 2.0, -Rc - 42.0, 0), Vector3(Lx - 30.0, 74, 2.0 * Rc))
		var x := 50.0
		while x < Lx - 40.0:
			G.boite(pCarter, mCarter, V(x, -Rc - 44.0, 0), Vector3(5, 66, 2.0 * Rc + 8.0))
			x += 55.0
	var fond := -Rc - (50.0 if plat else 79.0)
	G.fut(pCarter, mAcier, V(Lx * 0.5, fond, 0), V(Lx * 0.5, fond - 11.0, 0), 11)
	var wf := Rc + (8.0 if plat else 22.0)
	G.boite(pCarter, mCarter, V(Lx / 2.0, -Rc - 5.5, 0), Vector3(Lx - 16.0, 7, 2.0 * wf))
	var xv := 30.0
	while xv < Lx - 24.0:
		for s: float in [-1.0, 1.0]:
			G.vis(pCarter, mAcier, V(xv, -Rc - 2.0, s * (wf - 6.0)), Vector3.UP, 5)
		xv += 44.0
	G.hexa(pCarter, mAcier, V(Lx * 0.5, fond - 15.0, 0), Vector3.UP, 14, 9)
	G.anneau(pCarter, mAlu, V(Lx * 0.5, fond - 9.8, 0), Vector3.UP, 11, 1.6)
	_bain(Lx, Lx - (48.0 if plat else 38.0), 2.0 * Rc - 8.0, fond, 44.0 if plat else 74.0)

	# ── culasses et couvre-culasses ──
	var pTete := G.piece("Culasses" if nb > 1 else "Culasse", "%s, %s" % ["Aluminium" if S.headMat == "alu" else "Fonte", _bas(OutilsBE.t("VT", vt).n)], "shell")
	var pCouv := G.piece("Couvre-culasses" if nb > 1 else "Couvre-culasse", "Ferme le haut moteur, sous lequel tournent les arbres à cames", "shell")
	var nv := (5 if vt == "dohc5" else (4 if vt == "dohc4" else 2)) * int(c.n)
	var txt := "%.1f %dV%s" % [E.L, nv, " T" if E.turbo else ""]
	for bk: Dictionary in rangs:
		var b := float(bk.b)
		var up: Vector3 = R.call(b, 0.0, 1.0, 0.0)
		G.boite_r(pTete, mTete, b, Lx / 2.0, deck + headH / 2.0, 0, Lx, headH, bore + bw + 56.0)
		G.boite_r(pCouv, mCouv, b, Lx / 2.0, haut + 17.0, 0, Lx - 16.0, 34, bore + bw + 38.0)
		for x: float in bk.xs:
			for s: float in [-1.0, 1.0]:
				G.boite_r(pTete, mTete, b, x, deck + headH * 0.48, s * (hb + 29.0), bore * 0.66, headH * 0.5, 5)
		if dohc:
			for s: float in [-1.0, 1.0]:
				G.fut(pCouv, mCouv, R.call(b, 12.0, haut + 30.0, s * bore * 0.27), R.call(b, Lx - 12.0, haut + 30.0, s * bore * 0.27), 22)
		G.boite_r(pTete, mNoir, b, Lx / 2.0, deck + 1.6, 0, Lx + 3.0, 3.2, bore + bw + 58.0)
		G.boite_r(pCouv, mCouv, b, Lx / 2.0, haut + 4.0, 0, Lx - 10.0, 8, bore + bw + 46.0)
		for i in 2 * k + 2:
			for s: float in [-1.0, 1.0]:
				G.vis(pCouv, mAcier, R.call(b, 22.0 + (Lx - 44.0) * i / (2.0 * k + 1.0), haut + 8.0, s * (hb + 21.0)), up, 5.5)
		for i in k + 1:
			var xr := clampf(float(bk.xs[0]) - pitchB / 2.0 + pitchB * i, 22.0, Lx - 22.0)
			if dohc:
				for s: float in [-1.0, 1.0]:
					G.fut(pCouv, mCouv, R.call(b, xr - 2.5, haut + 30.0, s * bore * 0.27), R.call(b, xr + 2.5, haut + 30.0, s * bore * 0.27), 23.8)
			else:
				G.boite_r(pCouv, mCouv, b, xr, haut + 35.0, 0, 4, 3, bore + bw + 26.0)
		if dohc:
			G.boite_r(pCouv, mCouv, b, Lx * 0.5, haut + 51.5, 0, minf(Lx * 0.62, 300.0), 3, bore * 0.54 + 36.0)
		G.inscription(pCouv, mAcier, txt, b, Lx * 0.5, haut + (53.0 if dohc else 34.0), minf(26.0, (bore + bw) * 0.26), Lx * 0.6)

	# ── distribution ──
	var tim := OutilsBE.t("TIMING", S.timing)
	var pDist := G.piece("Carter de distribution", "Protège la %s qui entraîne %s" % [_bas(tim.n), "l'arbre à cames central" if vt == "ohv" else "les arbres à cames"], "shell")
	for bk: Dictionary in rangs:
		var b := float(bk.b)
		G.boite_r(pDist, mDist, b, -10, haut / 2.0 + Rc * 0.2, 0, 20, haut - Rc * 0.4, bore + bw + 46.0)
		var yb := Rc * 0.4
		for y: float in [yb + 10.0, (yb + haut) / 2.0, haut - 10.0]:
			for s: float in [-1.0, 1.0]:
				G.vis(pDist, mAcier, R.call(b, -20.0, y, s * (hb + 14.0)), Vector3.LEFT, 5.5)
		if S.timing == "belt":
			G.boite_r(pDist, mNoir, b, -20.5, (yb + haut) / 2.0 + 8.0, 0, 1.2, 2, 2.0 * (hb + 23.0) - 6.0)
		else:
			G.boite_r(pDist, mDist, b, -22, (yb + haut) / 2.0, 0, 4, haut - yb - 30.0, 2.0 * (hb + 23.0) - 36.0)
	G.fut_x(pDist, mDist, -20, 0, 0, 0, Rc + 12.0)
	for i in 8:
		var an := i * TAU / 8.0 + 0.2
		G.hexa(pDist, mAcier, V(-22.5, cos(an) * (Rc + 1.0), sin(an) * (Rc + 1.0)), X, 4.8, 5)
	_entrainement(rangs, tim, vt, Rc, deck, headH, bore)

	_allumage(rangs, b0, dz, ecu, deck, headH, haut, hb, Lx, k, nb)
	var pBouchon := G.piece("Bouchon de remplissage d'huile", "Sur le couvre-culasse")
	var bcx := float(rangs[0].xs[0]) + pitchB * 0.5
	var bcz := bore * 0.42 if w else 0.0
	var rr := 15.0 if w else 20.0
	G.fut(pBouchon, mNoir, R.call(b0, bcx, haut + 34.0, bcz), R.call(b0, bcx, haut + 52.0, bcz), rr)
	G.fut(pBouchon, mAlu, R.call(b0, bcx, haut + 33.0, bcz), R.call(b0, bcx, haut + 40.0, bcz), rr + 4.0)
	G.anneau(pBouchon, mCon, R.call(b0, bcx, haut + 46.0, bcz), R.call(b0, 0.0, 1.0, 0.0), rr + 0.4, 1.6)
	G.boite_r(pBouchon, mCon, b0, bcx, haut + 53.5, bcz, rr * 1.5, 3, 6)
	G.boite_r(pBouchon, mCon, b0, bcx, haut + 53.5, bcz, 6, 3, rr * 1.5)

	var air := _echappement(rangs, deux, plat, nb, k, Lx, Rc, deck, headH, hb, bore, a, ecu)
	var adm := _admission(rangs, deux, plat, k, Lx, deck, headH, haut, hb, bore, a, dz, ecu, air, b0, o0)
	_refroidissement(b0, o0, deux, ecu, deck, headH, hb)

	# ── accessoires ──
	var sy := Rc + 78.0 if plat else (-Rc * 0.62 if enV else -Rc * 0.3)
	var sz := 88.0 if plat else (Rc + 88.0 if enV else Rc + 100.0)
	var poulies := []
	_poulie(_alternateur(sy, -sz, -12, 95, 56, "Recharge la batterie et alimente le réseau de bord"), sy, -sz, 28)
	poulies.append(Vector3(sy, -sz, 28))
	_poulie(_clim(sy, sz, -12, 110, 50, 34, "Entraîné par la courroie d'accessoires"), sy, sz, 34)
	poulies.append(Vector3(sy, sz, 34))
	var wy := -(Rc + 50.0) if plat else Rc + 78.0
	var pEau := G.piece("Pompe à eau", "Fait circuler le liquide de refroidissement")
	G.fut_x(pEau, mAlu, -24, 4, wy, 0, 46)
	_poulie(pEau, wy, 0, 40)
	poulies.append(Vector3(wy, 0, 40))
	for i in 6:
		var an := i * TAU / 6.0 + 0.3
		G.hexa(pEau, mAcier, V(-25.8, wy + cos(an) * 43.0, sin(an) * 43.0), X, 4.2, 3.6)
	G.fut(pEau, mAlu, V(-12, wy - 26, 0), V(-12, wy - 26, 52 * o0), 17)
	G.tuyau(pEau, mCaou, [V(-12, wy - 26, 46 * o0), V(-60, wy - 46, 84 * o0), V(-150, wy - 76, 118 * o0)], 16, mAcier)
	if E.sc:
		_poulie(adm.sc, adm.haut.y + 46.0, adm.haut.z, 30)
		poulies.append(Vector3(adm.haut.y + 46.0, adm.haut.z, 30))
	var pPoulie := G.piece("Poulie de vilebrequin", "Amortit les vibrations et entraîne la courroie", "keep")
	_amortisseur(pPoulie, -50, 62)
	pPoulie.pin = V(-52, 0, 0)
	poulies.append(Vector3(0, 0, 62))
	poulies.append(_tendeur(poulies, -38))
	G.courroie(G.piece("Courroie d'accessoires", "Entraîne alternateur, pompe à eau et climatisation"), mCaou, poulies, -38)
	var pVolant := G.piece("Volant moteur", "Régularise la rotation et porte l'embrayage", "keep")
	G.fut_x(pVolant, mAcier, Lx + 6, Lx + 30, 0, 0, Rc + 72.0, "vil")
	G.couronne(pVolant, mAcier, V(Lx + 11, 0, 0), Rc + 78.0, 9, int((Rc + 78.0) * 0.45), "vil")
	G.fut_x(pVolant, mFer, Lx + 30, Lx + 40, 0, 0, Rc + 34.0, "vil")
	for i in 8:
		var an := i * TAU / 8.0 + 0.2
		G.hexa(pVolant, mAcier, V(Lx + 43, cos(an) * (Rc + 20.0), sin(an) * (Rc + 20.0)), X, 6.5, 6, "vil")
	G.fut_x(pVolant, mAcier, Lx + 40, Lx + 46, 0, 0, 26, "vil")
	pVolant.pin = V(Lx + 30, Rc + 50.0, 0)
	_demarreur(Lx, Rc + 52.0 if plat else (-Rc * 0.62 if enV else -Rc * 0.1), -88.0 if plat else (-(Rc + 64.0) if enV else -(Rc + 60.0)))

	# ── lubrification ──
	var pFiltre := G.piece("Filtre à huile", "Retient les particules métalliques")
	var xf := clampf(Lx * 0.5, 150.0, maxf(150.0, Lx - 165.0))
	if plat:
		_filtre(pFiltre, V(Lx - 75, -Rc - 48, 0), V(Lx - 75, -Rc - 128, 0), 34)
	elif enV:
		_filtre(pFiltre, V(xf, -Rc - 70, 0), V(xf, -Rc - 160, 0), 34)
	else:
		_filtre(pFiltre, V(xf, -Rc * 0.55, -(Rc + 14)), V(xf, -Rc * 0.55 - 28, -(Rc + 104)), 33)
	if ecu:
		_capteur(G.piece("Capteur de pression d'huile", "Allume le témoin si la pression chute"), V(Lx - 130, -Rc - 50, 0) if plat else (V(xf + 50, -Rc - 70, 0) if enV else V(xf + 48, -Rc * 0.55, -(Rc + 14))),
			V(0, -40 if plat else -10, 0 if plat else -38), 40)
	if S.sump == "dry":
		var pRes := G.piece("Réservoir d'huile (carter sec)", "Une pompe de vidange y renvoie l'huile : le carter reste presque vide et le moteur peut être monté plus bas")
		var tz := 118.0 if deux else -(Rc + 175.0)
		var tx := Lx + (118.0 if deux else 80.0)
		var y0 := Rc + 178.0 if deux else -Rc * 0.5
		G.fut(pRes, mAlu, V(tx, y0, tz), V(tx, y0 + 250, tz), 50)
		G.fut(pRes, mNoir, V(tx, y0 + 250, tz), V(tx, y0 + 266, tz), 22)
		if not deux:
			G.tuyau(pRes, mNoir, [V(tx, y0 + 20, tz + 46), V(Lx - 10, -Rc - 20, tz * 0.75), V(Lx * 0.8, -Rc - 45, -(Rc - 10))], 9)
	var dX := clampf(Lx * 0.3, 112.0, 140.0)
	var dA := V(Lx - 30, Rc, 48) if plat else (V(Lx - 25, Rc, 0) if enV else V(dX, -Rc * 0.3, -(Rc + 14)))
	var dB := V(Lx - 30, Rc + 150, 48) if plat else (V(Lx - 25, haut * cos(a) + 110, 0) if enV else V(dX + 12, deck * 0.95, -(hb + 66)))
	var pJauge := G.piece("Jauge d'huile", "Contrôle manuel du niveau")
	G.fut(pJauge, mAcier, dA, dB, 4)
	G.fut(pJauge, mAcier, dA, dA.lerp(dB, 0.78), 8, 6.5)
	G.anneau(pJauge, mJaune, dB + V(0, 12, 0), Vector3.BACK, 13, 3.5)
	if ecu:
		_capteur(G.piece("Capteur de cliquetis", "Écoute le bloc et fait reculer l'avance si le moteur cogne"), R.call(b0, Lx * 0.5, deck * 0.6, -o0 * (hb + 19.0)), R.call(b0, 0.0, 0.0, -o0), 21, 10)
		_capteur(G.piece("Capteur de régime vilebrequin", "Lit la position du vilebrequin sur la cible du volant"), V(Lx - 8, (Rc + 16) * 0.8, (Rc + 16) * 0.6), V(0, 0.8, 0.6), 40)
		if vt != "ohv":
			_capteur(G.piece("Capteur d'arbre à cames", "Repère la phase du cycle pour l'injection"), R.call(b0, Lx, deck + headH * 0.7, 0.0), X, 30)

	# ── équipage mobile ──
	var pVil := G.piece("Vilebrequin", "Course %s mm, %s" % [_n(course, 1), "fonte moulée" if S.internals == "cast" else "acier forgé"], "inner")
	var pPis := G.piece("Pistons", "Alésage %s mm" % _n(bore, 1), "inner")
	var pBie := G.piece("Bielles", {"ti": "Titane", "forged": "Acier forgé"}.get(S.internals, "Fonte moulée"), "inner")
	var pSou := G.piece("Soupapes et ressorts", "%d soupapes par cylindre, ouvertes par les cames et refermées par les ressorts" % (5 if vt == "dohc5" else (4 if vt == "dohc4" else 2)), "inner")
	G.fut_x(pVil, mVil, -20, Lx + 6, 0, 0, bore * 0.17, "vil")
	var mPiston := _m(0xd0d6dc, 0.35, 0.8)
	var mSombre := _m(0x23272d, 0.5, 0.6)
	var maneton := func(x: float, an: float) -> void:
		G.fut_x(pVil, mVil, x - pitch * 0.2, x + pitch * 0.2, r * cos(an), r * sin(an), bore * 0.14, "vil")
		for s: float in [-1.0, 1.0]:
			var xw := x + s * pitch * 0.26
			G.boite(pVil, mVil, V(xw, r / 2.0 * cos(an), r / 2.0 * sin(an)), Vector3(11, r + bore * 0.34, bore * 0.36), Basis(X, an), "vil")
			for q: Array in [[0.0, 0.78], [-0.62, 0.6], [0.62, 0.6]]:   # contrepoids en éventail, à l'opposé du maneton
				var d := V(0, cos(an + PI + float(q[0])), sin(an + PI + float(q[0])))
				G.boite(pVil, mVil, V(xw, 0, 0) + d * Rc * 0.36, Vector3(11, Rc * 0.72 * (0.9 if q[0] == 0.0 else 0.86), Rc * float(q[1])), Basis(X, an + PI + float(q[0])), "vil")
	var cylindre := func(bk: Dictionary, x: float, an: float, px: float, zc: float) -> void:
		var i := _cyl.size()
		var g := "p%d" % i
		var gb := "b%d" % i
		_groupe(g)
		_groupe(gb)
		G.fut(pPis, mPiston, V(0, -ph / 2.0, 0), V(0, ph / 2.0, 0), bore / 2.0 - 1.5, -1.0, g, 28)
		for j in 3:
			G.fut(pPis, mSombre, V(0, ph / 2.0 - 8.3 - j * 6.5, 0), V(0, ph / 2.0 - 5.7 - j * 6.5, 0), bore / 2.0 - 0.9, -1.0, g, 28)
		G.fut_x(pPis, mAcier, -bore * 0.41, bore * 0.41, -(pc - ph / 2.0), 0, bore * 0.11, g)
		G.boite(pBie, mBielle, V(0, l / 2.0, 0), Vector3(bore * 0.1, l - bore * 0.3, bore * 0.17), Basis.IDENTITY, gb)
		G.boite(pBie, mBielle, V(0, l / 2.0, 0), Vector3(bore * 0.14, l - bore * 0.34, bore * 0.06), Basis.IDENTITY, gb)
		G.fut_x(pBie, mBielle, -bore * 0.1, bore * 0.1, 0, 0, bore * 0.22, gb)
		G.fut_x(pBie, mBielle, -bore * 0.1, bore * 0.1, l, 0, bore * 0.15, gb)
		_cyl.append({"p": _groupes[g], "b": _groupes[gb], "inc": float(bk.b), "x": x, "a": an, "px": px, "r": r, "l": l, "off": pc - ph / 2.0, "z": zc})
		var lay: Array = [[-0.24, -1.0], [0.0, -1.05], [0.24, -1.0], [-0.18, 1.0], [0.18, 1.0]] if vt == "dohc5" else ([[-0.2, -1.0], [0.2, -1.0], [-0.2, 1.0], [0.2, 1.0]] if vt == "dohc4" else [[-0.2, -1.0], [0.2, 1.0]])
		for q: Array in lay:
			var gv := "s%d" % _soupapes.size()
			_groupe(gv)
			var hr := bore * (0.15 if lay.size() > 2 else 0.2)
			G.fut(pSou, mAcier, V(0, 0, 0), V(0, headH * 0.7, 0), 3, -1.0, gv)
			G.fut(pSou, mAcier, V(0, -2.5, 0), V(0, 2.5, 0), hr, hr * 0.55, gv, 18)
			for j in 5:
				G.anneau(pSou, mSombre, V(0, headH * (0.46 + j * 0.055), 0), Vector3.UP, 8.5, 1.5, gv)
			_soupapes.append({"n": _groupes[gv], "b": float(bk.b), "x": x + float(q[0]) * bore * (0.7 if w else 1.0), "y": deck + 3.0, "z": float(q[1]) * bore * 0.21 + zc, "a": an, "ex": float(q[1]) * float(bk.out) > 0.0})
	if not deux:
		for i in k:
			var an := deg_to_rad(float(fire[i]))
			maneton.call(rangs[0].xs[i], an)
			cylindre.call(rangs[0], rangs[0].xs[i], an, rangs[0].xs[i], 0.0)
	elif plat:
		for bi in 2:
			for i in k:
				var an := deg_to_rad(float(fire[i])) + (PI if bi == 1 else 0.0) + PI / 2.0
				maneton.call(rangs[bi].xs[i], an)
				cylindre.call(rangs[bi], rangs[bi].xs[i], an, rangs[bi].xs[i], 0.0)
	else:
		for i in k:
			var x := (float(rangs[0].xs[i]) + float(rangs[1].xs[i])) / 2.0
			var an := deg_to_rad(float(fire[i]))
			maneton.call(x, an)
			for bk: Dictionary in rangs:
				cylindre.call(bk, float(bk.xs[i]), an, x + (float(bk.xs[i]) - x) * 0.5, (1.0 if i % 2 else -1.0) * bore * 0.27 if w else 0.0)
	if vt == "ohv":
		G.fut_x(G.piece("Arbre à cames", "Dans le bloc : il commande les soupapes par tiges et culbuteurs", "inner"), mBielle, 5, Lx - 5, Rc + 24.0, 0, 11)
	else:
		var pCam := G.piece("Arbres à cames", "%s%s" % [OutilsBE.t("VT", vt).n, ", calage variable" if S.vvt else ""], "inner")
		for bk: Dictionary in rangs:
			for s: float in ([0.0] if vt == "sohc" else [-1.0, 1.0]):
				G.fut(pCam, mBielle, R.call(float(bk.b), 5.0, deck + headH * 0.78, s * bore * 0.27), R.call(float(bk.b), Lx - 5.0, deck + headH * 0.78, s * bore * 0.27), 8)
				for x: float in bk.xs:
					G.fut(pCam, mBielle, R.call(float(bk.b), x - 12.0, deck + headH * 0.78, s * bore * 0.27), R.call(float(bk.b), x + 12.0, deck + headH * 0.78, s * bore * 0.27), 14)


## Huile dans le carter : son niveau suit la quantité réglée.
func _bain(Lx: float, l: float, large: float, fond: float, h: float) -> void:
	var p := G.piece("Huile moteur", "Son niveau %ssuit la quantité réglée dans « Lubrification »" % ("" if E.rot > 0.0 else "dans le carter "), "inner")
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.79, 0.54, 0.1, 0.82)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.2
	var hg := maxf(2.0, clampf(E.oilQ * 0.62, 0.0, 1.7) * h)
	G.boite(p, m, V(Lx / 2.0, fond + hg / 2.0, 0), Vector3(l, hg, large))


## Courroie, chaîne ou cascade de pignons, visible en écorché.
func _entrainement(rangs: Array, tim: Dictionary, vt: String, Rc: float, deck: float, headH: float, bore: float) -> void:
	var R := GeoMoteurBE.rang
	var genre := str(S.timing)
	var p := G.piece("Distribution par %s" % _bas(tim.n), "%s · %s kg" % [tim.d, _n(E.tmMass, 1)], "inner")
	var mG := _m(0x9aa3ad, 0.4, 0.85) if genre == "gear" else mAcier
	var mL := _m(0x15171a, 0.8, 0.05) if genre == "belt" else _m(0x565d66, 0.45, 0.8)
	var disque := func(q: Vector3, r: float) -> void:
		if genre == "gear":
			G.couronne(p, mG, q, r, 12, maxi(14, int(r / 2.2)))
		else:
			G.fut(p, mG, q - V(4.5, 0, 0), q + V(4.5, 0, 0), r)
	disque.call(V(-10, 0, 0), 28.0)
	var jeux := []
	if vt == "ohv":
		jeux.append([V(-10, Rc + 24.0, 0)])
	else:
		for bk: Dictionary in rangs:
			jeux.append(([0.0] if vt == "sohc" else [-1.0, 1.0]).map(func(s: float) -> Vector3: return R.call(float(bk.b), -10.0, deck + headH * 0.78, s * bore * 0.27)))
	var rc := 48.0 if vt == "ohv" else minf(46.0, bore * 0.25)
	for si in jeux.size():
		var cs: Array = jeux[si]
		for q: Vector3 in cs:
			disque.call(q, rc)
		if genre == "gear":
			var mid := Vector3.ZERO
			for q: Vector3 in cs:
				mid += q / cs.size()
			var libre := mid.length() - 28.0 - (rc * 0.7 if cs.size() > 1 else rc)
			var m := maxi(1, ceili(libre / 84.0))
			var ri := libre / (2.0 * m)
			var d := V(0, mid.y, mid.z).normalized()
			for i in m:
				var q := d * (28.0 + ri * (2.0 * i + 1.0))
				q.x = -10.0 + (6.0 if si else 0.0)
				disque.call(q, ri)
		else:
			var l := [Vector3(0, 0, 28)]
			for q: Vector3 in cs:
				l.append(Vector3(q.y, q.z, rc))
			G.courroie(p, mL, l, -10.0 + (5.0 if si else 0.0), 12.0 if genre == "belt" else 7.0, 4.0)


func _allumage(rangs: Array, b0: float, dz: bool, ecu: bool, deck: float, headH: float, haut: float, hb: float, Lx: float, k: int, nb: int) -> void:
	var R := GeoMoteurBE.rang
	if dz:
		var p := G.piece("Bougies de préchauffage", "Réchauffent la chambre pour le démarrage à froid : un diesel n'a pas d'allumage")
		for bk: Dictionary in rangs:
			var b := float(bk.b)
			var up: Vector3 = R.call(b, 0.0, 1.0, 0.0)
			for x: float in bk.xs:
				G.fut(p, mAcier, R.call(b, x, haut + 30.0, 0.0), R.call(b, x, haut + 58.0, 0.0), 6)
				G.fut(p, mCon, R.call(b, x, haut + 30.0, 0.0), R.call(b, x, haut + 44.0, 0.0), 9)
				G.hexa(p, mAcier, R.call(b, x, haut + 54.0, 0.0), up, 8.5, 6)
				G.fut(p, mCuivre, R.call(b, x, haut + 58.0, 0.0), R.call(b, x, haut + 68.0, 0.0), 2.6)
			var xb := float(bk.xs[-1])
			G.fut(p, mCuivre, R.call(b, float(bk.xs[0]), haut + 68.0, 0.0), R.call(b, xb + 14.0, haut + 68.0, 0.0), 3.2)
			G.tuyau(p, mCaou, [R.call(b, xb + 14.0, haut + 68.0, 0.0), R.call(b, Lx - 24.0, haut + 78.0, 0.0), R.call(b, Lx + 26.0, haut + 62.0, -float(bk.out) * 30.0), R.call(b, Lx + 40.0, haut + 20.0, -float(bk.out) * 50.0)], 4.6)
	elif ecu:
		var p := G.piece("Bobines d'allumage", "Une bobine crayon par cylindre, posée sur la bougie")
		for bk: Dictionary in rangs:
			var b := float(bk.b)
			for x: float in bk.xs:
				G.fut(p, mNoir, R.call(b, x, haut + 30.0, 0.0), R.call(b, x, haut + 66.0, 0.0), 13)
				G.fut(p, mAcier, R.call(b, x, haut + 66.0, 0.0), R.call(b, x, haut + 74.0, 0.0), 16)
				G.boite_r(p, mNoir, b, x + 17.0, haut + 70.0, 0, 16, 10, 14)
				G.fut(p, mCaou, R.call(b, x, haut + 17.0, 0.0), R.call(b, x, haut + 31.0, 0.0), 8, 12.4)
				for y: float in [44.0, 57.0]:
					G.fut(p, mCon, R.call(b, x, haut + y - 1.5, 0.0), R.call(b, x, haut + y + 1.5, 0.0), 14.2)
				G.boite_r(p, mCon, b, x + 22.0, haut + 72.0, 0, 6, 5, 10)
				G.boite_r(p, mCon, b, x - 17.0, haut + 70.0, 0, 16, 4, 14)
				G.vis(p, mAcier, R.call(b, x - 17.0, haut + 72.0, 0.0), R.call(b, 0.0, 1.0, 0.0), 4)
	else:
		var p := G.piece("Allumeur", "Distribue la haute tension aux bougies")
		G.fut(p, mNoir, R.call(b0, Lx - 30.0, haut + 30.0, 0.0), R.call(b0, Lx - 30.0, haut + 95.0, 0.0), 30)
		G.fut(p, _m(0x7a2c22, 0.5, 0.1), R.call(b0, Lx - 30.0, haut + 95.0, 0.0), R.call(b0, Lx - 30.0, haut + 115.0, 0.0), 34)
		G.fut(p, mAcier, R.call(b0, Lx - 30.0, haut + 30.0, 0.0), R.call(b0, Lx - 30.0, haut + 42.0, 0.0), 38)
		var ti := 0
		for bk: Dictionary in rangs:
			var b := float(bk.b)
			var up: Vector3 = R.call(b, 0.0, 1.0, 0.0)
			for x: float in bk.xs:
				var an := ti * TAU / (k * nb)
				ti += 1
				var tp: Vector3 = R.call(b0, Lx - 30.0 + cos(an) * 24.0, haut + 115.0, sin(an) * 24.0)
				var pb: Vector3 = R.call(b, x, haut + 52.0, 0.0)
				G.fut(p, mNoir, tp, tp + V(0, 10, 0), 6.4, 5.4)
				G.fut(p, mNoir, R.call(b, x, haut + 30.0, 0.0), pb, 9, 7)
				G.fut(p, mAcier, pb, pb + up * 6.0, 4.5)
				G.tuyau(p, mCaou, [tp + V(0, 8, 0), (tp + V(0, 26, 0)).lerp(pb + V(0, 40, 0), 0.35), pb + V(0, 34, 0), pb + up * 5.0], 3.6)
	if ecu:
		var p := G.piece("Faisceau électrique", "Relie bobines, injecteurs et capteurs au calculateur")
		var mH := _m(0x101215, 0.85, 0.0)
		for bk: Dictionary in rangs:
			var b := float(bk.b)
			var hy := haut + 44.0
			var hz := -float(bk.out) * (hb + 6.0)
			var xa := float(bk.xs[0]) - 34.0
			var xb := float(bk.xs[-1]) + 34.0
			G.fut(p, mH, R.call(b, xa, hy, hz), R.call(b, xb, hy, hz), 7)
			if not dz:
				for x: float in bk.xs:
					G.fut(p, mH, R.call(b, x + 17.0, hy, hz), R.call(b, x + 17.0, haut + 70.0, 0.0), 3.5)
			var fin: Vector3 = R.call(b, Lx + 60.0, hy - 90.0, hz * 1.6)
			G.tuyau(p, mH, [R.call(b, xb, hy, hz), R.call(b, Lx + 20.0, hy - 30.0, hz * 1.4), fin], 7)
			var x := xa + 14.0
			while x < xb - 4.0:
				G.anneau(p, mCon, R.call(b, x, hy, hz), Vector3.RIGHT, 8, 1.2)
				x += 46.0
			G.boite(p, mCon, fin, Vector3(30, 26, 38))
			G.boite(p, mAcier, fin + V(0, 14, 0), Vector3(14, 3, 16))


## Collecteurs, turbos, ligne, catalyseurs, sondes ; renvoie les sorties d'air comprimé.
func _echappement(rangs: Array, deux: bool, plat: bool, nb: int, k: int, Lx: float, Rc: float, deck: float, headH: float, hb: float, bore: float, a: float, ecu: bool) -> Array:
	var R := GeoMoteurBE.rang
	var p := G.piece("Collecteurs d'échappement" if nb > 1 else "Collecteur d'échappement", {"cast": "Fonte moulée : compact et durable, mais restrictif", "tub": "Tubulaire : tubes de même longueur pour mieux vider les cylindres", "race": "Course : tubes longs accordés pour les hauts régimes"}[S.manifold])
	var pE := G.piece("Écrans thermiques" if nb > 1 else "Écran thermique", "Tôle emboutie au-dessus du collecteur : elle protège le capot et les pièces en plastique de la chaleur")
	var yp := deck + headH * 0.45
	for bk: Dictionary in rangs:
		var b := float(bk.b)
		var out := float(bk.out)
		var dn: Vector3 = R.call(b, 0.0, 0.0, out)
		for x: float in bk.xs:
			G.boite_r(p, mEch, b, x, yp, out * (hb + 35.0), bore * 0.6, 46, 7)
			G.boite_r(p, mNoir, b, x, yp, out * (hb + 29.8), bore * 0.6 + 2.0, 48, 3.6)
			for s: float in [-1.0, 1.0]:
				var q: Vector3 = R.call(b, x + s * bore * 0.22, yp, out * (hb + 38.5))
				G.fut(p, mAcier, q, q + dn * 9.0, 2.6)
				G.hexa(p, mAcier, q + dn * 7.0, dn, 6, 5.5)
		var xa := float(bk.xs[0]) - bore * 0.45
		var xb := float(bk.xs[-1]) + bore * 0.45
		G.boite_r(pE, mAlu, b, (xa + xb) / 2.0, yp + 34.0, out * (hb + 74.0), xb - xa, 2.4, 70)
		for x: float in [xa + 14.0, xb - 14.0]:
			G.fut(pE, mAcier, R.call(b, x, yp + 23.0, out * (hb + 44.0)), R.call(b, x, yp + 34.0, out * (hb + 44.0)), 3.2)
			G.vis(pE, mAcier, R.call(b, x, yp + 35.2, out * (hb + 44.0)), R.call(b, 0.0, 1.0, 0.0), 4.5)
		for i in 5:
			G.boite_r(pE, mAlu, b, xa + (xb - xa) * (i + 0.5) / 5.0, yp + 35.8, out * (hb + 74.0), 5, 2, 62)
		if S.manifold == "cast":
			G.fut(p, mEch, R.call(b, float(bk.xs[0]) - 18.0, deck + headH * 0.2, out * (hb + 85.0)), R.call(b, float(bk.xs[-1]) + 18.0, deck + headH * 0.2, out * (hb + 85.0)), 26)
			for x: float in bk.xs:
				G.fut(p, mEch, R.call(b, x, yp, out * (hb + 28.0)), R.call(b, x, deck + headH * 0.2, out * (hb + 85.0)), 18)
			bk.col = R.call(b, (float(bk.xs[0]) + float(bk.xs[-1])) / 2.0, deck + headH * 0.2, out * (hb + 85.0))
		else:
			var xc := float(bk.xs[-1]) if S.manifold == "race" else (float(bk.xs[0]) + float(bk.xs[-1])) / 2.0
			bk.col = R.call(b, xc, deck - 90.0, out * (hb + 140.0))
			for x: float in bk.xs:
				G.tuyau(p, mEch, [R.call(b, x, yp, out * (hb + 28.0)), R.call(b, x, yp, out * (hb + 85.0)), R.call(b, lerpf(x, xc, 0.6), deck - 20.0, out * (hb + 140.0)), bk.col], 17 if S.manifold == "race" else 15)
			G.boule(p, mEch, bk.col, 30)
	var fins := rangs.map(func(bk: Dictionary) -> Vector3: return bk.col)
	var air := []
	if E.turbo:
		var nt := E.nt
		var pT := G.piece("Turbocompresseurs" if nt > 1 else "Turbocompresseur", "%s%s, %s, %s bar de suralimentation" % ["%d turbos, %s · " % [nt, _bas(OutilsBE.t("STAGE", E.stg).n)] if nt > 1 else "", OutilsBE.t("TURBO", S.turboType).n, _bas(OutilsBE.t("BEAR", S.turboBearing).n), _n(S.boost, 2)])
		var lieux := []   # [position, collecteur]
		if not deux:
			var cl: Vector3 = rangs[0].col
			for i in nt:
				lieux.append([V(cl.x + (i - (nt - 1) / 2.0) * 188.0, cl.y + 12.0, cl.z + (48.0 if nt > 1 else 52.0)), cl])
		elif nt > 1:
			for bi in 2:
				var col: Vector3 = rangs[bi].col
				for i in (2 if nt == 4 or (nt == 3 and bi == 0) else 1):
					lieux.append([V(col.x + 150.0 - i * 190.0, col.y - (12.0 if plat else 70.0), col.z + (0.0 if plat else float(rangs[bi].out) * 40.0)), col])
		else:
			var t := V(Lx + 200.0, -Rc - 70.0 if plat else deck * cos(a) * 0.55, 0)
			for bk: Dictionary in rangs:
				var q: Vector3 = bk.col
				G.tuyau(pT, mEch, [q, V(Lx + 95.0, q.y, q.z), V(Lx + 175.0, (q.y + t.y) / 2.0, q.z * 0.5), t], 24)
			lieux.append([t, (rangs[0].col as Vector3).lerp(rangs[-1].col, 0.5)])
		fins = []
		for x: Array in lieux:
			if not (deux and nt == 1):
				G.fut(pT, mEch, x[1], x[0], 24)
			var s := _turbo(pT, x[0], x[1])
			fins.append(s[0])
			air.append(s[1])
		pT.pin = lieux[0][0]
	var pL := G.piece("Ligne d'échappement", "Descente vers le silencieux, sous le plancher")
	var pC: Variant = G.piece("Catalyseurs" if fins.size() > 1 else "Catalyseur", "Trois voies : traite CO, HC et NOx" if S.cat == "tri" else "Haut débit : dépollue avec moins de contre-pression") if S.cat != "none" else null
	var pS: Variant = G.piece("Sondes lambda" if fins.size() > 1 else "Sonde lambda", "Mesure l'oxygène des gaz pour corriger la richesse") if ecu else null
	for f: Vector3 in fins:
		var s := signf(f.z) if f.z != 0.0 else 1.0
		var zo := s * maxf(absf(f.z) * 1.12, Rc + 150.0)
		var p2 := V(maxf(f.x + 50.0, 185.0), f.y - 90.0, zo)
		var p3 := V(maxf(Lx + 150.0, f.x + 160.0), -Rc - 135.0, zo)
		var p4 := V(maxf(Lx + 400.0, f.x + 410.0), -Rc - 140.0, zo * 0.85)
		_ligne(pL, pC, p2, p3, p4, f)
		for i in 4:
			G.fut(pL, mAcier, p2.lerp(p3, 0.5 + i * 0.09), p2.lerp(p3, 0.545 + i * 0.09), 31)
		if pS is Dictionary:
			var m := p2.lerp(p3, 0.45)
			G.fut(pS, mJaune, m, m + V(0, 52, s * 26.0), 8)
			G.fut(pS, mNoir, m + V(0, 52, s * 26.0), m + V(0, 66, s * 33.0), 5)
	return air


## Collecteur, papillon, suralimentation, injection ; renvoie {haut: dessus du collecteur, sc: pièce du compresseur}.
func _admission(rangs: Array, deux: bool, plat: bool, k: int, Lx: float, deck: float, headH: float, haut: float, hb: float, bore: float, a: float, dz: bool, ecu: bool, air: Array, b0: float, o0: float) -> Dictionary:
	var R := GeoMoteurBE.rang
	var mIn := mNoir if ecu else mAlu
	var p := G.piece("Collecteur d'admission", "%s : répartit l'air entre les cylindres" % OutilsBE.t("INTAKE", S.intake).n)
	var tb: Vector3
	var h: Vector3
	if not deux:
		var y := haut + 15.0
		var z := -(hb + 155.0)
		G.fut_x(p, mIn, 30, Lx - 30, y, z, 44)
		G.boule(p, mIn, V(30, y, z), 44)
		G.boule(p, mIn, V(Lx - 30, y, z), 44)
		for x: float in rangs[0].xs:
			G.boite(p, mIn, V(x, deck + headH * 0.55, -(hb + 35)), Vector3(bore * 0.6, 44, 7))
			G.tuyau(p, mIn, [V(x, deck + headH * 0.55, -(hb + 28)), V(x, deck + headH * 0.95, -(hb + 95)), V(x, y, z)], 19)
			for s: float in [-1.0, 1.0]:
				G.vis(p, mAcier, V(x + s * bore * 0.22, deck + headH * 0.55, -(hb + 38.5)), Vector3.FORWARD, 4.5)
		for q: float in [0.2, 0.5, 0.8]:
			G.fut_x(p, mIn, Lx * q - 2.5, Lx * q + 2.5, y, z, 45.6)
		tb = V(0, y, z)
		h = V(Lx / 2.0, y + 44.0, z)
	else:
		var y := bore / 2.0 + 222.0 if plat else haut * cos(a) + 48.0
		var large := 180.0 if plat else clampf(deck * sin(a) * 0.9, 110.0, 260.0)
		var x0 := 150.0 if plat else 25.0
		G.boite(p, mIn, V((x0 + Lx - 25.0) / 2.0, y, 0), Vector3(Lx - 25.0 - x0, 56, large))
		for bk: Dictionary in rangs:
			for x: float in bk.xs:
				var pt: Vector3 = R.call(float(bk.b), x, deck + headH * 0.55, -float(bk.out) * (hb + 28.0))
				var xe := clampf(x, x0 + 15.0, Lx - 40.0)
				G.tuyau(p, mIn, [pt, V(lerpf(x, xe, 0.5), (pt.y + y) / 2.0 + 12.0, pt.z * 0.72), V(xe, y - 12.0, signf(pt.z) * large * 0.32)], 18)
		for i in 5:
			G.boite(p, mIn, V(x0 + (Lx - 25.0 - x0) * (i + 0.5) / 5.0, y + 29.5, 0), Vector3(6, 3, large - 24.0))
		for s: float in [-1.0, 1.0]:
			for i in 4:
				G.vis(p, mAcier, V(x0 + 14.0 + (Lx - 53.0 - x0) * i / 3.0, y + 28.0, s * (large / 2.0 - 8.0)), Vector3.UP, 5)
		tb = V(x0 - 10.0, y, 0)
		h = V((x0 + Lx) / 2.0, y + 28.0, 0)
	p.pin = h
	var bb := float(rangs[-1].b)
	var pR := G.piece("Durite de reniflard", "Renvoie les vapeurs d'huile du carter vers l'admission, où elles sont brûlées au lieu d'être rejetées")
	var a0: Vector3 = R.call(bb, Lx - 60.0, haut + 34.0, 0.0)
	var en := V(Lx - 45.0, h.y, h.z)
	G.fut(pR, _m(0x1f2227, 0.82, 0.1), a0 - V(0, 3, 0), R.call(bb, Lx - 60.0, haut + 46.0, 0.0), 9, 8)
	G.fut(pR, mAlu, en - V(0, 3, 0), en + V(0, 9, 0), 8)
	G.tuyau(pR, mCaou, [R.call(bb, Lx - 60.0, haut + 44.0, 0.0), V(Lx - 52, maxf(a0.y, en.y) + 40.0, (a0.z + en.z) * 0.5), V(Lx - 48, en.y + 34.0, en.z * 0.9), en + V(0, 8, 0)], 8.5, mAcier)
	var r := {"haut": h, "sc": {}}
	if E.sc:
		var pS := G.piece("Compresseur volumétrique", "%s, entraîné par courroie, %s bar" % [OutilsBE.t("SCT", S.scType).n, _n(S.boost, 2)])
		G.boite(pS, mAlu, h + V(0, 46, 0), Vector3(Lx * 0.55, 86, 130))
		for i in 5:
			G.boite(pS, mAcier, V(h.x - Lx * 0.2 + i * Lx * 0.1, h.y + 92.0, h.z), Vector3(8, 10, 130))
		G.fut_x(pS, mAcier, -50, h.x - Lx * 0.27, h.y + 46.0, h.z, 14)
		r.sc = pS
	if not ecu and not dz:
		_carburateur(h)
		return r
	_papillon(tb, dz, ecu)
	if ecu:
		_capteur(G.piece("Capteur de pression d'admission", "Mesure la charge du moteur dans le plénum"), V(h.x + Lx * (0.36 if E.sc else 0.2), h.y - 4.0, h.z), Vector3.UP, 30, 11)
	if S.fuelSys == "mono":
		G.fut(G.piece("Injecteur monopoint", "Un seul injecteur, monté sur le boîtier papillon"), mAcier, tb + V(-10, 30, -14), tb + V(-10, 62, -22), 9)
	if E.turbo:
		_air_comprime(tb, air, deux, plat, dz, deck, Lx)
	else:
		_filtre_air(tb, ecu)
	if S.fuelSys != "mono":
		_injection(rangs, dz, b0, o0, k, Lx, deck, headH, hb)
	return r


func _carburateur(h: Vector3) -> void:
	var p := G.piece("Carburateur", "Dose l'essence par dépression, sans électronique")
	G.boite(p, mAlu, h + V(0, 32, 0), Vector3(80, 64, 80))
	G.fut(p, mNoir, h + V(0, 64, 0), h + V(0, 116, 0), 110)
	G.boite(p, mAlu, h + V(48, 34, 0), Vector3(26, 40, 52))
	G.fut(p, mAcier, h + V(48, 54, 0), h + V(48, 62, 0), 12)
	G.fut(p, mNoir, h + V(0, 116, 0), h + V(0, 124, 0), 112)
	G.fut(p, mAcier, h + V(-110, 125, 0), h + V(110, 125, 0), 2.4)
	G.boite(p, mAcier, h + V(0, 30, -46), Vector3(8, 10, 38))
	G.tuyau(p, mAcier, [h + V(48, 60, 0), h + V(60, 90, -30), h + V(70, 80, -80), h + V(90, 30, -110)], 4.2)
	p.pin = h + V(0, 116, 0)


func _papillon(tb: Vector3, dz: bool, ecu: bool) -> void:
	var p := G.piece("Entrée d'air sans papillon", "Un diesel ne règle pas l'air : sa puissance dépend seulement de la quantité de gazole injectée. Seul un volet d'arrêt et la vanne EGR équipent l'admission.") if dz else G.piece("Boîtier papillon", "Règle le débit d'air selon l'accélérateur")
	G.fut_x(p, mAlu, tb.x - 28, tb.x + 28, tb.y, tb.z, 36)
	G.fut_x(p, mAcier, tb.x - 32, tb.x - 28, tb.y, tb.z, 41)
	if dz:
		if ecu:
			var pE := G.piece("Vanne EGR", "Réinjecte une partie des gaz d'échappement à l'admission pour limiter les oxydes d'azote")
			G.boite(pE, mAlu, tb + V(0, 48, 0), Vector3(46, 40, 46))
			G.fut(pE, mCon, tb + V(0, 68, 0), tb + V(0, 98, 0), 14)
			G.boite(pE, mCon, tb + V(16, 90, 0), Vector3(10, 14, 16))
			G.fut(pE, mAcier, tb + V(0, 98, 0), tb + V(0, 104, 0), 6)
		return
	G.fut_x(p, mAcier, tb.x + 28, tb.x + 32, tb.y, tb.z, 41)
	G.boite(p, mNoir, tb - V(0, 44, 0), Vector3(34, 26, 44))
	for s: float in [-1.0, 1.0]:
		for i in 4:
			var an := i * PI * 0.5 + 0.78
			G.hexa(p, mAcier, tb + V(s * 34, cos(an) * 36, sin(an) * 36), Vector3.RIGHT, 4.2, 4)
	G.fut(p, mAcier, tb + V(0, 0, 38), tb + V(0, 0, 46), 10)
	G.boite(p, mAcier, tb + V(0, -22, 44), Vector3(6, 40, 3))
	G.fut(p, mAlu, tb + V(0, -42, 42), tb + V(0, -42, 49), 6)
	if ecu:
		G.boite(G.piece("Capteur de position papillon", "Indique au calculateur l'ouverture du papillon"), mCon, tb + V(0, 42, 0), Vector3(26, 16, 30))


func _air_comprime(tb: Vector3, air: Array, deux: bool, plat: bool, dz: bool, deck: float, Lx: float) -> void:
	var p := G.piece("Tuyau d'air comprimé", "Du compresseur au collecteur d'admission" if dz else "Du compresseur au papillon")
	var ic: bool = S.intercooler != "none"
	var c := V(-300, deck * 0.3, 0)
	if ic:
		var pI := G.piece("Échangeur air/air" if S.intercooler == "air" else "Échangeur air/eau", "Refroidit l'air comprimé : plus dense, moins de cliquetis")
		G.boite(pI, mAlu, c, Vector3(60, 190, 400))
		for i in 12:
			G.boite(pI, mNoir, c + V(-30.6, -85.0 + i * 15.5, 0), Vector3(1.4, 7, 372))
		for s: float in [-1.0, 1.0]:
			G.boite(pI, mFer, c + V(0, 0, s * 205), Vector3(64, 194, 18))
			G.fut(pI, mAlu, c + V(0, 60, s * 214), c + V(0, 60, s * 226), 24, 22)
	for co: Vector3 in air:
		var arriere := co.x > Lx
		var cote := signf(co.z) if co.z != 0.0 else 1.0
		var zo := 0.0 if arriere else (co.z * 0.5 if plat else (co.z if co.z != 0.0 else 1.0) * 1.22 + cote * 14.0)
		var yo := -32.0 if plat else 10.0
		var via := [V(co.x, tb.y + 140, 0), V(Lx * 0.5, tb.y + 150, 0), V(-110, tb.y + 125, 0)] if arriere else [V(co.x - 45, co.y + yo, zo), V(-150, co.y + yo, zo)]
		if ic:
			via.append(V(c.x + 30, c.y + 70, 0.0 if arriere else clampf(zo, -175.0, 175.0)))
		elif arriere:
			via.append_array([V(tb.x - 80, tb.y + 40, tb.z), V(tb.x - 28, tb.y, tb.z)])
		else:
			via.append_array([V(-170, (co.y + tb.y) / 2.0, (zo + tb.z) / 2.0), V(tb.x - 110, tb.y, tb.z), V(tb.x - 28, tb.y, tb.z)])
		G.tuyau(p, mAlu, [co] + via, 26, mAcier)
	if ic:
		G.tuyau(p, mAlu, [V(c.x + 30, c.y - 10, clampf(tb.z, -150.0, 150.0) + (120.0 if deux else 0.0)), V(-200, (c.y + tb.y) / 2.0, tb.z + (130.0 if deux else 0.0)), V(tb.x - 120, tb.y + (30.0 if deux else 0.0), tb.z + (50.0 if deux else 0.0)), V(tb.x - 28, tb.y, tb.z)], 26, mAcier)


func _filtre_air(tb: Vector3, ecu: bool) -> void:
	var p := G.piece("Boîte à air et filtre", "Filtre et calme l'air aspiré")
	var c := tb - V(250, 0, 0)
	G.boite(p, mNoir, c, Vector3(200, 140, 170))
	G.tuyau(p, mNoir, [tb - V(28, 0, 0), tb - V(90, 0, 0), tb - V(160, 0, 0)], 34)
	G.boite(p, mCon, c + V(0, 22, 0), Vector3(203, 2.5, 173))
	for z: float in [-54.0, -18.0, 18.0, 54.0]:
		G.boite(p, mCon, c + V(0, 71, z), Vector3(170, 2.4, 8))
	for s: float in [-1.0, 1.0]:
		for dx: float in [-70.0, 0.0, 70.0]:
			G.boite(p, mAcier, c + V(dx, 22, s * 86), Vector3(12, 16, 4))
	G.fut(p, mNoir, c - V(100, 0, 0), c - V(130, 0, 0), 40, 32)
	if not E.sc and ecu:
		_capteur(G.piece("Débitmètre d'air", "Mesure la masse d'air aspirée"), tb + V(-95, 30, 0), Vector3.UP, 32, 12)


func _injection(rangs: Array, dz: bool, b0: float, o0: float, k: int, Lx: float, deck: float, headH: float, hb: float) -> void:
	var R := GeoMoteurBE.rang
	var fs := str(S.fuelSys)
	var di := fs == "di" or fs == "dual" or dz
	var p := G.piece({"cr": "Rampe commune et injecteurs", "idi": "Injecteurs et tuyauteries"}.get(fs, "Rampe d'injection et injecteurs"), "Gazole stocké à plus de 1 500 bar, injecté en plusieurs fois" if fs == "cr" else ("Injection dans une préchambre, commandée mécaniquement" if fs == "idi" else
		("Injection directe : essence sous haute pression dans la chambre" if di else "Un injecteur par cylindre, dans le conduit d'admission")))
	for bk: Dictionary in rangs:
		var b := float(bk.b)
		var out := float(bk.out)
		var y := deck + headH * (0.35 if di else 0.8)
		var z := -out * (hb + (34.0 if di else 52.0))
		var r := 11.0 if fs == "cr" else 7.0
		var e1: Vector3 = R.call(b, float(bk.xs[-1]) + 20.0, y, z)
		G.fut(p, mAcier, R.call(b, float(bk.xs[0]) - 20.0, y, z), e1, r)
		for x: float in bk.xs:
			G.fut(p, mCon, R.call(b, x, y, z), R.call(b, x, y - 24.0, z + out * 22.0), 7)
			G.fut(p, mAcier, R.call(b, x, y - 24.0, z + out * 22.0), R.call(b, x, y - 34.0, z + out * 30.0), 4.5, 3.2)
			G.boite_r(p, mCon, b, x + 8.0, y + 9.0, z, 12, 7, 8)
			G.anneau(p, mCaou, R.call(b, x, y - 16.0, z + out * 16.0), R.call(b, 0.0, -1.0, out), 7.6, 1.3)
		_capteur(p, R.call(b, float(bk.xs[0]) + 8.0, y + r, z), R.call(b, 0.0, 1.0, 0.0), 22, 7)
		G.tuyau(p, mAcier, [e1, e1 + V(24, 12, 0), V(Lx + 34, e1.y + 14, e1.z)], 3.5)
	if di:
		G.boite_r(G.piece("Pompe d'injection mécanique" if fs == "idi" else "Pompe haute pression", "Dose et distribue le gazole à chaque cylindre" if fs == "idi" else ("Alimente la rampe commune" if dz else "Entraînée par l'arbre à cames, jusqu'à 200 bar")), mAcier, b0, Lx - 30.0, deck + headH * 0.6, -o0 * (hb + 50.0), 44, 50, 40)


func _refroidissement(b0: float, o0: float, deux: bool, ecu: bool, deck: float, headH: float, hb: float) -> void:
	var R := GeoMoteurBE.rang
	var p := G.piece("Boîtier de thermostat et durit", "Envoie le liquide chaud vers le radiateur")
	var y := deck + headH * 0.35
	var z := -o0 * (hb + 42.0)
	var t: Vector3 = R.call(b0, 18.0, y, z)
	var up: Vector3 = R.call(b0, 0.0, 1.0, 0.0)
	G.boite_r(p, mAlu, b0, 18, y, z, 32, 36, 30)
	G.tuyau(p, mCaou, [t, V(-70, t.y + 10, t.z * (1.25 if deux else 1.05)), V(-190, t.y - 20, signf(t.z) * maxf(absf(t.z) * 1.6, 160.0) if deux else t.z * 0.9)], 16, mAcier)
	for s: float in [-1.0, 1.0]:
		G.vis(p, mAcier, R.call(b0, 18.0 + s * 11.0, y + 18.0, z), up, 4.5)
	if ecu:
		_capteur(G.piece("Sonde de température d'eau", "Pilote l'enrichissement à froid et le ventilateur"), R.call(b0, 18.0, y + 18.0, -o0 * (hb + 54.0)), up, 24)


# ═══════════ Moteur rotatif ═══════════

## Plaque de contour `ext` (percée de `trou` s'il est donné) d'épaisseur `e`, posée à partir de x ; contours en (y, z).
func _plaque(p: Dictionary, m: Material, ext: PackedVector2Array, trou: PackedVector2Array, x: float, e: float, g := "") -> void:
	var tris := []
	var polys: Array = [ext]
	if not trou.is_empty():   # deux moitiés, pour que chaque face soit un polygone sans trou
		polys = []
		for s: float in [-1.0, 1.0]:
			var demi := PackedVector2Array([Vector2(-2000, 0), Vector2(2000, 0), Vector2(2000, 2000 * s), Vector2(-2000, 2000 * s)])
			for q in Geometry2D.intersect_polygons(ext, demi):
				polys.append_array(Geometry2D.clip_polygons(q, trou))
	for q: PackedVector2Array in polys:
		var t := Geometry2D.triangulate_polygon(q)
		for i in range(0, t.size(), 3):
			for f: Array in [[0.0, Vector3.LEFT], [e, Vector3.RIGHT]]:
				tris.append([V(f[0], q[t[i]].x, q[t[i]].y), V(f[0], q[t[i + 1]].x, q[t[i + 1]].y), V(f[0], q[t[i + 2]].x, q[t[i + 2]].y), f[1], f[1], f[1]])
	for c: Array in [[ext, 1.0], [trou, -1.0]]:
		var l: PackedVector2Array = c[0]
		for i in l.size():
			var a := l[i]
			var b := l[(i + 1) % l.size()]
			var d := (b - a).normalized()
			var no := V(0, d.y, -d.x)
			if no.dot(V(0, a.x + b.x, a.y + b.y)) * float(c[1]) < 0.0:
				no = -no
			tris.append([V(0, a.x, a.y), V(0, b.x, b.y), V(e, a.x, a.y), no, no, no])
			tris.append([V(0, b.x, b.y), V(e, b.x, b.y), V(e, a.x, a.y), no, no, no])
	G._poser(p, m, GeoMoteurBE._triangles(tris), Basis.IDENTITY, Vector3.ONE, V(x, 0, 0), g)


func _rotatif() -> void:
	var R := float(S.bore)
	var e := R / 7.0
	var bw := float(S.stroke)
	var nR := int(E.rot)
	var Hh := R + e + 34.0
	var Hw := R - e + 40.0
	var sp := 34.0
	var ecu: bool = S.fuelSys != "carb"
	var X := Vector3.RIGHT
	_groupe("vil")
	var mFlasque := _m(0x565b62, 0.65, 0.5)
	var pH := G.piece("Carters de rotor", "Piste en forme de huit (épitrochoïde), rayon %s mm, largeur %s mm" % [_n(R), _n(bw)], "shell")
	var pS := G.piece("Flasques latéraux", "Ferment les chambres ; les lumières d'admission y sont taillées", "shell")
	var pR := G.piece("Rotors", "%d rotor%s triangulaire%s : trois chambres chacun, segments d'arête aux sommets" % [nR, "s" if nR > 1 else "", "s" if nR > 1 else ""], "inner")
	var pA := G.piece("Arbre excentrique", "Remplace le vilebrequin : il tourne trois fois plus vite que les rotors", "inner")
	var mVil := _m(0x6f7882, 0.4, 0.8)
	var ext := PackedVector2Array([Vector2(-Hh, -Hw), Vector2(Hh, -Hw), Vector2(Hh, Hw), Vector2(-Hh, Hw)])
	var piste := PackedVector2Array()
	for i in 72:
		var t := i * TAU / 72.0
		piste.append(Vector2(e * cos(3.0 * t) + R * cos(t), e * sin(3.0 * t) + R * sin(t)))
	var rotor := PackedVector2Array()
	for j in 3:
		var A := Vector2.from_angle(j * TAU / 3.0) * R
		var B := Vector2.from_angle((j + 1) * TAU / 3.0) * R
		var Q := Vector2.from_angle(j * TAU / 3.0 + PI / 3.0) * R * 0.9
		for i in 12:
			var t := i / 12.0
			rotor.append(A.lerp(Q, t).lerp(Q.lerp(B, t), t))
	var trou := PackedVector2Array()
	for i in 24:
		trou.append(Vector2.from_angle(i * TAU / 24.0) * R * 0.3)
	G.boite(pS, mFlasque, V(-10, 0, 0), Vector3(20, 2 * Hh, 2 * Hw))
	var xs := []
	var x := 0.0
	for j in nR:
		G.boite(pS, mFlasque, V(x + sp / 2.0, 0, 0), Vector3(sp, 2 * Hh, 2 * Hw))
		x += sp
		_plaque(pH, _m(0xb9c1c9, 0.5, 0.7), ext, piste, x, bw)
		var g := "r%d" % j
		_groupe(g)
		_plaque(pR, _m(0x8f98a3, 0.4, 0.8), rotor, trou, 3, bw - 6.0, g)
		var ph := TAU * j / nR
		_rotors.append({"n": _groupes[g], "x": x, "ph": ph, "e": e})
		G.fut_x(pA, mVil, x + 2, x + bw - 2, e * cos(ph), e * sin(ph), R * 0.3, "vil")
		xs.append(x + bw / 2.0)
		x += bw
	G.boite(pS, mFlasque, V(x + sp / 2.0, 0, 0), Vector3(sp, 2 * Hh, 2 * Hw))
	x += sp
	var Lx := x
	for q: Array in [[-20.0, -1.0], [Lx, 1.0]]:
		for c: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(0, 1), Vector2(0, -1)]:
			G.hexa(pS, mAcier, V(float(q[0]) + float(q[1]) * 2.5, c.x * (Hh - 14), c.y * (Hw - 14)), X, 7, 5)
	G.fut_x(pA, mVil, -30, Lx + 8, 0, 0, R * 0.13, "vil")
	G.boite(G.piece("Carter d'huile", "Réserve l'huile, dont une partie est injectée dans les chambres pour graisser les segments", "shell"), _m(0x2b2e33, 0.6, 0.5), V(Lx / 2, -Hh - 32, 0), Vector3(Lx - 20, 64, 2 * Hw - 30))
	_bain(Lx, Lx - 30.0, 2.0 * Hw - 40.0, -Hh - 62.0, 58.0)
	var pB := G.piece("Bougies (2 par rotor)", "Une bougie d'attaque et une de fuite : la chambre est longue, il faut deux départs de flamme")
	for xr: float in xs:
		for dy: float in [-22.0, 22.0]:
			G.fut(pB, mAcier, V(xr, dy, Hw), V(xr, dy, Hw + 38), 8)
			G.fut(pB, mNoir, V(xr, dy, Hw + 38), V(xr, dy, Hw + 70), 11)
			G.hexa(pB, mAcier, V(xr, dy, Hw + 6), Vector3.BACK, 12, 8)
			G.fut(pB, mCaou, V(xr, dy, Hw + 36), V(xr, dy, Hw + 54), 14, 10)
	# admission en haut, échappement en bas, du même côté
	var pI := G.piece("Collecteur d'admission", "%s : alimente les lumières de chaque rotor" % OutilsBE.t("INTAKE", S.intake).n)
	var mIn := mNoir if ecu else mAlu
	var tb := V(-22, Hh + 70, -(Hw + 120))
	G.fut_x(pI, mIn, 10, Lx - 10, tb.y, tb.z, 40)
	G.boule(pI, mIn, V(10, tb.y, tb.z), 40)
	G.boule(pI, mIn, V(Lx - 10, tb.y, tb.z), 40)
	for xr: float in xs:
		G.tuyau(pI, mIn, [V(xr, R * 0.5, -Hw), V(xr, R * 0.75, -Hw - 70), V(xr, tb.y - 10, tb.z + 10)], 20)
	if not ecu:
		_carburateur(V(Lx / 2, tb.y + 40, tb.z))
	else:
		_papillon(tb, false, true)
		var pJ := G.piece("Rampe d'injection et injecteurs", "Un ou deux injecteurs par rotor, dans le conduit d'admission")
		G.fut_x(pJ, mAcier, float(xs[0]) - 30, float(xs[-1]) + 30, R * 0.75 + 34, -Hw - 78, 7)
		for xr: float in xs:
			G.fut(pJ, _m(0x2e6b4a, 0.5, 0.2), V(xr, R * 0.75 + 34, -Hw - 78), V(xr, R * 0.75 + 8, -Hw - 62), 7)
		_capteur(G.piece("Capteur de pression d'admission", "Mesure la charge du moteur"), V(Lx * 0.7, tb.y + 36, tb.z), Vector3.UP, 28, 11)
	var pE := G.piece("Collecteur d'échappement", "Les gaz d'un rotatif sortent très chauds et très bruyants")
	var col := V(Lx * 0.5, -R * 0.95, -(Hw + 150))
	for xr: float in xs:
		G.tuyau(pE, mEch, [V(xr, -R * 0.5, -Hw), V(xr, -R * 0.55, -Hw - 70), V(lerpf(xr, col.x, 0.6), -R * 0.85, -Hw - 135), col], 19)
	G.boule(pE, mEch, col, 30)
	var fin := col
	var air := []
	if E.turbo:
		var pT := G.piece("Turbocompresseur", "%s, %s bar de suralimentation" % [OutilsBE.t("TURBO", S.turboType).n, _n(S.boost, 2)])
		var t := col + V(70, -30, -70)
		G.fut(pT, mEch, col, t, 24)
		var s := _turbo(pT, t, col)
		fin = s[0]
		air.append(s[1])
	var p2 := V(maxf(fin.x + 60, Lx * 0.6), fin.y - 70, fin.z - 20)
	var p3 := V(Lx + 170, -Hh - 110, fin.z - 20)
	_ligne(G.piece("Ligne d'échappement", "Descente vers le silencieux"), G.piece("Catalyseur", "Traite les gaz d'échappement") if S.cat != "none" else null, p2, p3, V(Lx + 420, -Hh - 115, (fin.z - 20) * 0.85), fin)
	if ecu:
		var m := p2.lerp(p3, 0.4)
		G.fut(G.piece("Sonde lambda", "Mesure l'oxygène des gaz pour corriger la richesse"), mJaune, m, m + V(0, 50, -24), 8)
	if not air.is_empty():
		var co: Vector3 = air[0]
		G.tuyau(G.piece("Tuyau d'air comprimé", "Du compresseur au papillon"), mAlu, [co, co + V(-60, 30, -40), V(-160, (co.y + tb.y) / 2, tb.z - 70), V(tb.x - 110, tb.y, tb.z), V(tb.x - 28, tb.y, tb.z)], 26, mAcier)
	elif ecu:
		_filtre_air(tb, true)
	# façade, accessoires, volant
	G.boite(G.piece("Carter avant", "Abrite la pompe à huile et le pignon fixe qui guide les rotors", "shell"), _m(0x9fa7ae, 0.5, 0.7), V(-30, 0, 0), Vector3(20, 2 * Hh - 20, 2 * Hw - 20))
	var poulies := [Vector3(Hh * 0.55, Hw + 72, 26), Vector3(-Hh * 0.6, Hw + 70, 30), Vector3(Hh - 30, -30, 34), Vector3(0, 0, 52)]
	_poulie(_alternateur(Hh * 0.55, Hw + 72, -38, 70, 50, "Recharge la batterie"), Hh * 0.55, Hw + 72, 26, null, -76)
	_poulie(_clim(-Hh * 0.6, Hw + 70, -38, 80, 46, 30, "Entraîné par la courroie"), -Hh * 0.6, Hw + 70, 30, null, -76)
	var pW := G.piece("Pompe à eau", "Fait circuler le liquide de refroidissement")
	G.fut_x(pW, mAlu, -52, -40, Hh - 30, -30, 40)
	_poulie(pW, Hh - 30, -30, 34, null, -76)
	_amortisseur(G.piece("Poulie d'arbre excentrique", "Entraîne la courroie d'accessoires", "keep"), -76, 52)
	poulies.append(_tendeur(poulies, -64))
	G.courroie(G.piece("Courroie d'accessoires", "Entraîne alternateur, pompe à eau et climatisation"), mCaou, poulies, -64)
	var pV := G.piece("Volant moteur", "Régularise la rotation et porte l'embrayage", "keep")
	G.fut_x(pV, mAcier, Lx + 6, Lx + 30, 0, 0, R + 38, "vil")
	G.couronne(pV, mAcier, V(Lx + 12, 0, 0), R + 42, 9, int((R + 42) * 0.45), "vil")
	for i in 6:
		G.fut_x(pV, mNoir, Lx + 30, Lx + 36, cos(i * PI / 3) * R * 0.4, sin(i * PI / 3) * R * 0.4, 8, "vil")
	_demarreur(Lx, Hh * 0.5, Hw + 46)
	_filtre(G.piece("Filtre à huile", "Monté sur le dessus, à l'arrière"), V(Lx - sp / 2, Hh, 20), V(Lx - sp / 2, Hh + 85, 20), 34)
	var pTh := G.piece("Boîtier de thermostat et durit", "Envoie le liquide chaud vers le radiateur")
	G.boite(pTh, mAlu, V(-10, Hh + 16, 40), Vector3(30, 32, 36))
	G.tuyau(pTh, mCaou, [V(-10, Hh + 16, 40), V(-90, Hh + 30, 60), V(-200, Hh, 70)], 16, mAcier)
	if ecu:
		_capteur(G.piece("Capteur de régime", "Lit la position de l'arbre excentrique"), V(-44, -Hh * 0.5, -Hw * 0.5), V(0, -10, -36), 37.4)
		_capteur(G.piece("Capteur de cliquetis", "Surveille la combustion sur le carter"), V(xs[0], Hh, -30), Vector3.UP, 22, 9)


# ═══════════ Animation, écorché, chaleur ═══════════

## Place toutes les pièces mobiles pour l'angle `t` du vilebrequin (js/07 draw3D).
func poser(t: float) -> void:
	if _groupes.has("vil"):
		(_groupes.vil as Node3D).rotation.x = t
	for c in _cyl:
		var b := float(c.inc)
		var phi := t + float(c.a) - b
		var r := float(c.r)
		var l := float(c.l)
		var s := r * cos(phi) + sqrt(l * l - pow(r * sin(phi), 2.0))
		var axe := Vector3(0, cos(b), sin(b))
		var dec := Vector3(0, -sin(b), cos(b)) * float(c.z)
		var pn: Node3D = c.p
		pn.position = Vector3(c.x, 0, 0) + axe * (s + float(c.off)) + dec
		pn.rotation.x = b
		var pied := Vector3(c.px, r * cos(t + float(c.a)), r * sin(t + float(c.a)))
		var d := axe * s + dec - pied
		(c.b as Node3D).position = pied
		(c.b as Node3D).rotation.x = atan2(d.z, d.y)
	for q in _rotors:
		var aj := t + float(q.ph)
		(q.n as Node3D).position = Vector3(q.x, float(q.e) * cos(aj), float(q.e) * sin(aj))
		(q.n as Node3D).rotation.x = aj / 3.0
	for v in _soupapes:
		var cyc := fposmod(t + float(v.a) - float(v.b), 4.0 * PI)
		var lev := 0.0
		if v.ex and cyc > PI and cyc < 2.0 * PI:
			lev = sin(cyc - PI)
		elif not v.ex and cyc > 2.0 * PI and cyc < 3.0 * PI:
			lev = sin(cyc - 2.0 * PI)
		(v.n as Node3D).position = GeoMoteurBE.rang(v.b, v.x, float(v.y) - 9.0 * lev, v.z)
		(v.n as Node3D).rotation.x = v.b


## Pièces que l'on peut désigner dans la vue actuelle : leurs rangs.
func visibles() -> Array:
	return range(pieces.size()).filter(func(i: int) -> bool: return pieces[i].genre != "" if _ecorche else pieces[i].genre != "inner")


## Écorché : carcasse transparente, équipage mobile visible, accessoires cachés.
func ecorcher(oui: bool) -> void:
	_ecorche = oui
	for p in pieces:
		for n: MeshInstance3D in p.noeuds:
			n.visible = p.genre != "" if oui else p.genre != "inner"
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if oui and p.genre == "shell" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if p.genre == "shell":
			for x: Dictionary in p.mats:
				var m: BaseMaterial3D = x.m
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if oui else BaseMaterial3D.TRANSPARENCY_DISABLED
				m.albedo_color.a = 0.13 if oui else 1.0
	_centrer()


## Centre ce qui est visible (les pièces mobiles restent dans la carcasse).
func _centrer() -> void:
	var bb := AABB()
	for p in pieces:
		for n: MeshInstance3D in p.noeuds:
			if n.visible and n.get_parent() == _racine:
				bb = n.get_aabb() if bb.size == Vector3.ZERO else bb.merge(n.get_aabb())
	_racine.position = -bb.get_center() * 0.001
	rayon = bb.size.length() * 0.0005


## Met une pièce en couleur (−1 : aucune).
func designer(i: int) -> void:
	for j: int in [_designe, i]:
		if j < 0 or j >= pieces.size():
			continue
		for x: Dictionary in pieces[j].mats:
			var m: BaseMaterial3D = x.m
			m.emission_enabled = j == i
			m.emission = Color(1.0, 0.58, 0.0)
			m.emission_energy_multiplier = 0.55
	_designe = i


## Couleur des pièces selon leur température : métal rougi au-delà de 470 °C, ou caméra thermique ; `casse` : pièces à faire clignoter.
func chauffer(T: Dictionary, thermique: bool, casse: Array = []) -> void:
	for i in pieces.size():
		if i == _designe:
			continue
		var p := pieces[i]
		var t := float(T.get(p.chaleur, 42.0))
		var brise := casse.any(func(n: String) -> bool: return str(p.name).begins_with(n))
		for x: Dictionary in p.mats:
			var m: BaseMaterial3D = x.m
			var a := m.albedo_color.a
			var c: Color = x.c
			m.metallic = x.me
			m.emission_enabled = true
			if brise:
				c = Color(0.45, 0.04, 0.04)
				m.emission = Color(1.0, 0.08, 0.05)
				m.emission_energy_multiplier = 0.55 + 0.45 * sin(Time.get_ticks_msec() / 170.0)
			elif thermique:
				c = EcranBanc.couleur(t)
				m.emission = c
				m.emission_energy_multiplier = 0.7
				m.metallic = 0.0
				c = c * 0.2
			else:
				var k := clampf((t - 470.0) / 480.0, 0.0, 1.0)
				m.emission_enabled = k > 0.0
				if k > 0.0:
					c = c * (1.0 - 0.9 * minf(1.0, k * 1.5))
					m.emission = Color(lerpf(0.45, 1.0, minf(1.0, k * 1.6)), lerpf(0.01, 0.22, k * k), 0.0)
					m.emission_energy_multiplier = 0.5 + k * 0.5
			c.a = a
			m.albedo_color = c
