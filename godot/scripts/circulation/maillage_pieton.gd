class_name MaillagePieton
extends RefCounted
## Passants : le corps des personnages (CorpsPersonnage, version légère), assemblé en UN SEUL maillage qui contient toutes les
## variantes (homme ou femme, coiffures, veste, jupe, sacs, casquette). pieton.gdshader ne garde que celles de chaque passant et
## anime les membres : la foule entière est un MultiMesh, un appel de dessin. 1,75 m, pieds à y = 0, regard vers +z.
##
## Chaque sommet porte UV = (rôle de couleur + 0,4 × cuir chevelu, option + 0,4 × barbe), UV2 = (membre, part du bas du membre
## 0..1) et CUSTOM0 = (ombre peinte / 1,2 ; part du membre à sa racine). Les masques sont dans UV : en rendu Compatibilité, la
## quatrième composante de CUSTOM0 arrive fausse.
##   rôle   : enum Role ci-dessous ; option : enum Option (0 : toujours visible)
##   membre : 0 corps, 1 jambe gauche, 2 jambe droite, 3 bras gauche, 4 bras droit
## Les pivots (hanche, genou, épaule, coude) sont ceux de CorpsPersonnage.REPOS, recopiés dans le shader.

## AVANT_BRAS : le bras entier, manche longue ou courte.
enum Role { PEAU, CHEVEUX, CASQUETTE, HAUT, BAS, CHAUSSURES, SAC, AVANT_BRAS, NOIR, SEMELLE, CHEMISE, BLANC, LEVRES }
enum Option { TOUJOURS, CASQUETTE = 10, SAC_A_DOS, SAC_A_MAIN, JUPE, PULL_H = 20, VESTE_H, PULL_F, VESTE_F }

const COIFFURES := ["court", "volume", "carre", "long", "chignon", "court_f"]   ## option = rang + 1
const SAC := 20                ## matière en plus de CorpsPersonnage.Matiere
const Y_TETE := [1.764, 1.752, 1.728, 1.698, 1.672, 1.656, 1.6385, 1.622, 1.607, 1.599, 1.588, 1.577, 1.566, 1.55, 1.533, 1.516]

static var _maillage: ArrayMesh
static var _niveaux: Array[ArrayMesh] = []

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _custom := PackedByteArray()
var _idx := PackedInt32Array()
var _membre := {}              ## numéro d'os → [membre, 1 si c'est le bas du membre]


static func maillage() -> ArrayMesh:
	if _maillage == null:
		_maillage = MaillagePieton.new()._batir()
	return _maillage


## Niveau de détail : 0 complet, 1 à la moitié, 2 au quart des triangles. Mêmes sommets, moins de triangles : un seul shader pour tous.
static func niveau(n: int) -> ArrayMesh:
	if _niveaux.is_empty():
		var m := maillage()
		_niveaux = [m]
		var a := m.surface_get_arrays(0)
		var forme := []
		forme.resize(Mesh.ARRAY_MAX)
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
			forme[k] = a[k]
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, forme)
		im.generate_lods(60.0, 25.0, [])
		for i in 2:
			if i >= im.get_surface_lod_count(0):
				_niveaux.append(_niveaux[-1])
				continue
			var b := a.duplicate()
			b[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(0, i)
			var r := ArrayMesh.new()
			r.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			_niveaux.append(r)
	return _niveaux[n]


func _batir() -> ArrayMesh:
	for c in 2:
		var n: String = ["g", "d"][c]
		for o: String in ["hanche_", "v_cuisse_"]:
			_membre[CorpsPersonnage.os(o + n)] = [1 + c, 0.0]
		for o: String in ["genou_", "v_mollet_", "pied_"]:
			_membre[CorpsPersonnage.os(o + n)] = [1 + c, 1.0]
		for o: String in ["epaule_", "v_bras_"]:
			_membre[CorpsPersonnage.os(o + n)] = [3 + c, 0.0]
		for o: String in ["coude_", "v_avant_", "main_", "doigts_"]:
			_membre[CorpsPersonnage.os(o + n)] = [3 + c, 1.0]
	_visage()
	for i in COIFFURES.size():
		var s := _corps(i >= 2, COIFFURES[i], "pull")
		s._cheveux()
		_ajouter(s.T, i + 1)
	for q: Array in [[false, "pull", Option.PULL_H], [false, "veste", Option.VESTE_H], [true, "pull", Option.PULL_F], [true, "veste", Option.VESTE_F]]:
		var s := _corps(q[0], "court", q[1])
		s._torse()
		_ajouter(s.T, q[2])
	var membres := _corps(false, "court", "pull")
	membres._bras()
	membres._jambes()
	_ajouter(membres.T, Option.TOUJOURS)
	var coiffe := _corps(false, "court", "pull")
	coiffe._q.coiffe = "casquette"
	coiffe._coiffe()
	_ajouter(coiffe.T, Option.CASQUETTE)
	_accessoires()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_CUSTOM0] = _custom
	a[Mesh.ARRAY_INDEX] = _idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


static func _corps(fem: bool, coiffure: String, tenue: String) -> CorpsPersonnage:
	var s := CorpsPersonnage.new()
	s._q = {"fem": fem, "coiffure": coiffure, "tenue": tenue, "coiffe": "", "lunettes": false, "manches": true}
	s._fin = false
	return s


## Tête de définition moyenne : on croise les passants sur le trottoir, à deux mètres. La mâchoire des femmes est affinée par le shader.
func _visage() -> void:
	var s := _corps(false, "court", "pull")
	var tete := [CorpsPersonnage.os("tete"), 1.0]
	var rangs := []
	for y: float in Y_TETE:
		var rang := PackedVector3Array()
		for i in 18:
			var u := TAU * i / 18.0
			rang.append(s._face(u - 0.5 * sin(u), y))
		rangs.append(rang)
	s.T.nappe(rangs, CorpsPersonnage.Matiere.PEAU, tete, func(_j: int, _i: int, p: Vector3) -> float:
		return (1.0 - 0.3 * CorpsPersonnage._g(absf(p.x) - 0.0315, p.y - 1.644, 0.019, 0.01)) * lerpf(0.75, 1.0, smoothstep(1.512, 1.545, p.y)) if p.z > 0.0 else 0.95, true, s._masque)
	s.T.tube([[1.55, 0, -0.012, 0.049, 0.05, 0.052], [1.5, 0, -0.018, 0.05, 0.05, 0.053], [1.455, 0, -0.024, 0.058, 0.055, 0.058], [1.42, 0, -0.024, 0.078, 0.062, 0.062]], 9,
		CorpsPersonnage.Matiere.PEAU, tete, func(j: int, _i: int, _p: Vector3) -> float: return [0.62, 0.8, 0.92, 0.95][j])
	for c: float in [-1.0, 1.0]:
		# oreille, œil (blanc puis iris), sourcil
		s.T.tube([[1.664, c * 0.0755, -0.014, 0.0, 0.0], [1.65, c * 0.079, -0.016, 0.007, 0.016], [1.622, c * 0.077, -0.012, 0.006, 0.013], [1.604, c * 0.073, -0.008, 0.0, 0.0]], 6, CorpsPersonnage.Matiere.PEAU, tete, 0.9)
		_pastille(s, Vector2(c * 0.0315, 1.6385), Vector2(0.0128, 0.0062), 0.0035, CorpsPersonnage.Matiere.OEIL, 8)
		_pastille(s, Vector2(c * 0.0308, 1.639), Vector2(0.0056, 0.0058), 0.0046, CorpsPersonnage.Matiere.NOIR, 7)
		var ruban := []
		for j in 2:
			var rang := PackedVector3Array()
			for i in 5:
				var u := i / 4.0
				var y := 1.6555 + sin((0.24 + 0.56 * u) * PI) * 0.0075 + (0.0045 - 0.003 * u) * (0.5 - j)
				rang.append(_sur_visage(s, c * lerpf(0.0125, 0.05, u), y, 0.0042))
			ruban.append(rang)
		s.T.nappe(ruban, CorpsPersonnage.Matiere.CHEVEUX, tete, 0.7, false, Callable(), 1.0 if c > 0.0 else -1.0)
	_pastille(s, Vector2(0, 1.5775), Vector2(0.0235, 0.0062), 0.0026, CorpsPersonnage.Matiere.LEVRES, 9)
	_pastille(s, Vector2(0, 1.578), Vector2(0.0205, 0.0011), 0.0032, CorpsPersonnage.Matiere.NOIR, 6)
	_ajouter(s.T, Option.TOUJOURS)


static func _sur_visage(s: CorpsPersonnage, x: float, y: float, e: float) -> Vector3:
	var rx := float(CorpsPersonnage._lire(CorpsPersonnage.CRANE, y)[1])
	var p := s._face(asin(clampf(pow(absf(x) / rx, 1.0 / 0.93), 0.0, 1.0)), y)
	return Vector3(x, y, p.z + e)


## Petit ovale posé sur le visage, plat pour ne pas passer sous les facettes de la tête.
static func _pastille(s: CorpsPersonnage, c: Vector2, r: Vector2, e: float, matiere: int, n: int) -> void:
	var centre := _sur_visage(s, c.x, c.y, e)
	var bord := PackedVector3Array()
	var milieu := PackedVector3Array()
	for i in n:
		var t := TAU * i / n
		milieu.append(centre)
		var q := _sur_visage(s, c.x + sin(t) * r.x, c.y + cos(t) * r.y, e)
		bord.append(Vector3(q.x, q.y, lerpf(centre.z, q.z, 0.7)))
	s.T.nappe([milieu, bord], matiere, [CorpsPersonnage.os("tete"), 1.0], 1.0, true, Callable(), -1.0)


func _accessoires() -> void:
	var bassin := [CorpsPersonnage.os("v_bassin"), 1.0]
	var thorax := [CorpsPersonnage.os("v_thorax"), 1.0]
	var t := ToilePersonnage.new()
	t.tube([[1.0, 0, -0.012, 0.166, 0.106, 0.1], [0.92, 0, -0.012, 0.184, 0.122, 0.126], [0.72, 0, -0.006, 0.204, 0.155, 0.155], [0.5, 0, 0, 0.222, 0.185, 0.18], [0.505, 0, 0, 0.2, 0.165, 0.16]], 14,
		CorpsPersonnage.Matiere.BAS, bassin, func(j: int, _i: int, _p: Vector3) -> float: return [1.0, 1.0, 0.96, 0.9, 0.55][j])
	_ajouter(t, Option.JUPE)
	t = ToilePersonnage.new()
	t.tube([[1.43, 0, -0.18, 0, 0], [1.42, 0, -0.18, 0.09, 0.045], [1.36, 0, -0.195, 0.135, 0.075], [1.1, 0, -0.2, 0.142, 0.088], [0.98, 0, -0.195, 0.125, 0.075], [0.97, 0, -0.195, 0, 0]], 12,
		SAC, thorax, func(j: int, _i: int, _p: Vector3) -> float: return [0.9, 1.0, 1.0, 0.95, 0.8, 0.7][j], 2.6)
	for c: float in [-1.0, 1.0]:       # bretelles
		t.fil([Vector3(c * 0.1, 1.2, 0.115), Vector3(c * 0.105, 1.33, 0.118), Vector3(c * 0.105, 1.42, 0.075), Vector3(c * 0.1, 1.462, 0.0), Vector3(c * 0.095, 1.42, -0.11)], [0.012, 0.013, 0.014, 0.014, 0.012], 5, SAC, thorax, 0.85)
	_ajouter(t, Option.SAC_A_DOS)
	t = ToilePersonnage.new()
	var main := [CorpsPersonnage.os("main_d"), 1.0]
	t.tube([[0.8, 0.236, 0.004, 0.006, 0.05], [0.7, 0.236, 0.004, 0.008, 0.09]], 6, SAC, main, 0.8)
	t.tube([[0.7, 0.236, 0.004, 0, 0], [0.695, 0.236, 0.004, 0.04, 0.125], [0.48, 0.236, 0.004, 0.052, 0.15], [0.475, 0.236, 0.004, 0, 0]], 10, SAC, main, 1.0, 3.0)
	_ajouter(t, Option.SAC_A_MAIN)


## Verse une toile dans le maillage : os → membre du shader, matière → rôle.
func _ajouter(t: ToilePersonnage, option: int) -> void:
	var base := _v.size()
	for i in t.v.size():
		var p := t.v[i]
		var parts := {}
		var bas := 0.0
		for q in 4:
			var m: Array = _membre.get(t.os[i * 4 + q], [0, 0.0])
			var w := t.poids[i * 4 + q]
			if m[0] > 0 and w > 0.0:
				parts[m[0]] = float(parts.get(m[0], 0.0)) + w
				bas += w * float(m[1])
		var membre := 0
		for m: int in parts:
			if membre == 0 or parts[m] > parts[membre]:
				membre = m
		var racine: float = parts.get(membre, 0.0)
		if parts.size() > 1:           # entrejambe : tenu par le bassin
			membre = 0
			racine = 0.0
		var role := _role(int(t.uv[i].x + 0.5))
		if role == Role.HAUT and membre >= 3:
			role = Role.AVANT_BRAS          # le shader coupe net la manche courte
		_v.append(p)
		_n.append(t.n[i])
		_uv.append(Vector2(role + 0.4 * clampf(t.c[i].a, 0.0, 1.0), option + 0.4 * clampf(t.c[i].b, 0.0, 1.0)))
		_uv2.append(Vector2(membre, clampf(bas / racine, 0.0, 1.0) if racine > 0.0 else 0.0))
		for x: float in [t.uv[i].y / 1.2, racine, 0.0, 1.0]:
			_custom.append(roundi(clampf(x, 0.0, 1.0) * 255.0))
	for i in t.idx:
		_idx.append(base + i)


static func _role(matiere: int) -> int:
	match matiere:
		CorpsPersonnage.Matiere.PEAU: return Role.PEAU
		CorpsPersonnage.Matiere.CHEVEUX: return Role.CHEVEUX
		CorpsPersonnage.Matiere.HAUT: return Role.HAUT
		CorpsPersonnage.Matiere.BAS: return Role.BAS
		CorpsPersonnage.Matiere.CHAUSSURE: return Role.CHAUSSURES
		CorpsPersonnage.Matiere.SEMELLE: return Role.SEMELLE
		CorpsPersonnage.Matiere.CHEMISE: return Role.CHEMISE
		CorpsPersonnage.Matiere.OEIL: return Role.BLANC
		CorpsPersonnage.Matiere.LEVRES: return Role.LEVRES
		CorpsPersonnage.Matiere.COIFFE: return Role.CASQUETTE
		SAC: return Role.SAC
	return Role.NOIR
