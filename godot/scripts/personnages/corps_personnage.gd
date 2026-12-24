class_name CorpsPersonnage
extends RefCounted
## Le corps d'un personnage : squelette, tête sculptée, coiffures, mains, vêtements, chaussures. 1,75 m, pieds à y = 0, regard vers +z,
## bras le long du corps. Une variante (sexe, coiffure, tenue…) = un maillage partagé ; les couleurs sont dans le matériau de chaque
## personne et la morphologie dans l'échelle de ses os. Deux finesses : de près (visage, doigts, boutons), et au loin.

enum Matiere { PEAU, CHEVEUX, HAUT, BAS, CHAUSSURE, SEMELLE, BANDE, CHEMISE, OEIL, IRIS, NOIR, LEVRES, CUIR, METAL, COIFFE }

## nom : [parent, position au repos]. Les os « v_… » ne portent que du volume (échelle de la morphologie), jamais d'autres os.
const REPOS := {
	"bassin": ["", Vector3(0, 0.95, 0)], "dos": ["bassin", Vector3(0, 1.06, -0.01)], "thorax": ["dos", Vector3(0, 1.26, -0.015)],
	"cou": ["thorax", Vector3(0, 1.475, -0.02)], "tete": ["cou", Vector3(0, 1.545, -0.005)],
	"epaule_g": ["thorax", Vector3(-0.178, 1.412, -0.015)], "coude_g": ["epaule_g", Vector3(-0.221, 1.135, -0.015)], "main_g": ["coude_g", Vector3(-0.236, 0.885, 0.0)], "doigts_g": ["main_g", Vector3(-0.238, 0.805, 0.004)],
	"epaule_d": ["thorax", Vector3(0.178, 1.412, -0.015)], "coude_d": ["epaule_d", Vector3(0.221, 1.135, -0.015)], "main_d": ["coude_d", Vector3(0.236, 0.885, 0.0)], "doigts_d": ["main_d", Vector3(0.238, 0.805, 0.004)],
	"hanche_g": ["bassin", Vector3(-0.092, 0.93, 0)], "genou_g": ["hanche_g", Vector3(-0.098, 0.5, 0.012)], "pied_g": ["genou_g", Vector3(-0.1, 0.085, -0.012)],
	"hanche_d": ["bassin", Vector3(0.092, 0.93, 0)], "genou_d": ["hanche_d", Vector3(0.098, 0.5, 0.012)], "pied_d": ["genou_d", Vector3(0.1, 0.085, -0.012)],
	"v_bassin": ["bassin", Vector3(0, 0.95, 0)], "v_dos": ["dos", Vector3(0, 1.06, -0.01)], "v_thorax": ["thorax", Vector3(0, 1.26, -0.015)],
	"v_bras_g": ["epaule_g", Vector3(-0.2, 1.28, -0.015)], "v_bras_d": ["epaule_d", Vector3(0.2, 1.28, -0.015)], "v_avant_g": ["coude_g", Vector3(-0.228, 1.02, -0.01)], "v_avant_d": ["coude_d", Vector3(0.228, 1.02, -0.01)],
	"v_cuisse_g": ["hanche_g", Vector3(-0.095, 0.72, 0)], "v_cuisse_d": ["hanche_d", Vector3(0.095, 0.72, 0)], "v_mollet_g": ["genou_g", Vector3(-0.099, 0.3, 0)], "v_mollet_d": ["genou_d", Vector3(0.099, 0.3, 0)],
	"oeil_g": ["tete", Vector3(-0.0315, 1.6385, 0.0615)], "oeil_d": ["tete", Vector3(0.0315, 1.6385, 0.0615)], "paupiere_g": ["tete", Vector3(-0.0315, 1.6385, 0.0615)], "paupiere_d": ["tete", Vector3(0.0315, 1.6385, 0.0615)],
	"sourcil_g": ["tete", Vector3(-0.032, 1.659, 0.08)], "sourcil_d": ["tete", Vector3(0.032, 1.659, 0.08)], "coin_g": ["tete", Vector3(-0.024, 1.578, 0.078)], "coin_d": ["tete", Vector3(0.024, 1.578, 0.078)],
	"levre": ["tete", Vector3(0, 1.5735, 0.03)], "nez": ["tete", Vector3(0, 1.612, 0.08)],
}
const GARDES := 80                    ## maillages gardés : au-delà, ceux que personne ne porte sont rendus (40 ms à refaire, dans un fil)
const RAYON_OEIL := 0.0122
const COIFFURES_H := ["court", "volume", "raie", "rase", "degarni"]
const COIFFURES_F := ["carre", "long", "chignon", "court_f"]

static var _rang := {}                 ## nom d'os → numéro
static var _maillages := {}            ## variante → ArrayMesh
static var _calculs := {}              ## variante → ToilePersonnage calculée, pas encore en maillage
static var _peau: Skin
static var _verrou := Mutex.new()


static func os(nom: String) -> int:
	if _rang.is_empty():
		var r := {}
		for k: String in REPOS:
			r[k] = r.size()
		_rang = r
	return _rang[nom]


static func squelette() -> Skeleton3D:
	var s := Skeleton3D.new()
	for k: String in REPOS:
		s.add_bone(k)
	for k: String in REPOS:
		var p: String = REPOS[k][0]
		if p != "":
			s.set_bone_parent(os(k), os(p))
		s.set_bone_rest(os(k), Transform3D(Basis.IDENTITY, (REPOS[k][1] as Vector3) - (REPOS[p][1] if p != "" else Vector3.ZERO)))
	s.reset_bone_poses()
	return s


static func peau(s: Skeleton3D) -> Skin:
	if _peau == null:
		_peau = s.create_skin_from_rest_transforms()
	return _peau


## Maillage d'une variante : {fem, coiffure, tenue, coiffe, lunettes, manches} ; `fin` : version de près.
static func maillage(q: Dictionary, fin: bool) -> ArrayMesh:
	var cle := _cle(q, fin)
	_verrou.lock()
	var m: ArrayMesh = _maillages.get(cle)
	_verrou.unlock()
	if m == null:
		calculer(q, fin)
		_verrou.lock()
		var toile: ToilePersonnage = _calculs.get(cle)
		_calculs.erase(cle)
		_verrou.unlock()
		m = toile.maillage()
		_verrou.lock()
		m = _maillages.get_or_add(cle, m)
		if _maillages.size() > GARDES:
			for k: String in _maillages.keys():     # du plus ancien au plus récent
				if _maillages.size() <= GARDES:
					break
				if k != cle:
					var suivi: WeakRef = weakref(_maillages[k])      # oublié, il ne survit que si quelqu'un le porte : on le reprend alors
					_maillages.erase(k)
					var porte: Variant = suivi.get_ref()
					if porte:
						_maillages[k] = porte
		_verrou.unlock()
	return m


## Les points d'une variante, sans maillage : la partie longue (40 ms), faite dans un autre fil. Le maillage lui-même (1 ms) se crée sur le
## fil principal : le moteur de rendu des tests sans écran perd sinon des ressources, une fois sur cent (Godot 4.7.2).
static func calculer(q: Dictionary, fin: bool) -> void:
	var cle := _cle(q, fin)
	_verrou.lock()
	var deja := _maillages.has(cle) or _calculs.has(cle)
	_verrou.unlock()
	if deja:
		return
	var s := CorpsPersonnage.new()
	s._q = q
	s._fin = fin
	s._batir()
	_verrou.lock()
	_calculs[cle] = s.T
	_verrou.unlock()


## Vrai si la variante est déjà bâtie ou calculée, de près et de loin.
static func pret(q: Dictionary) -> bool:
	_verrou.lock()
	var r := [true, false].all(func(fin: bool) -> bool: return _maillages.has(_cle(q, fin)) or _calculs.has(_cle(q, fin)))
	_verrou.unlock()
	return r


static func _cle(q: Dictionary, fin: bool) -> String:
	return "%s|%s|%s|%s|%s|%s|%s" % [q.fem, q.coiffure, q.tenue, q.coiffe, q.lunettes, q.manches, fin]


var _q: Dictionary
var _fin: bool
var T := ToilePersonnage.new()


func _batir() -> void:
	_tete()
	if _q.coiffure != "rase":
		_cheveux()
	if _q.coiffe != "":
		_coiffe()
	if _fin:
		_yeux()
		if _q.lunettes:
			_lunettes()
	_torse()
	_bras()
	_jambes()


static func _g(x: float, y: float, sx: float, sy: float) -> float:
	return exp(-(x * x) / (sx * sx) - (y * y) / (sy * sy))


## Interpolation linéaire dans une table [[y, a, b…]…] rangée de haut en bas.
static func _lire(t: Array, y: float) -> Array:
	if y >= float(t[0][0]):
		return t[0]
	for i in range(1, t.size()):
		if y >= float(t[i][0]):
			var u := (float(t[i - 1][0]) - y) / (float(t[i - 1][0]) - float(t[i][0]))
			u = u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65
			var r := [y]
			for k in range(1, (t[i] as Array).size()):
				r.append(lerpf(t[i - 1][k], t[i][k], u))
			return r
	return t[-1]


# ═══════════ Tête ═══════════

## Crâne : hauteur, demi-largeur, profondeur devant, derrière.
const CRANE := [[1.764, 0.0, 0.0, 0.0], [1.757, 0.026, 0.03, 0.034], [1.745, 0.043, 0.052, 0.058], [1.725, 0.0575, 0.068, 0.078], [1.7, 0.0675, 0.0785, 0.092], [1.67, 0.0735, 0.0845, 0.0985], [1.64, 0.0745, 0.0845, 0.0985],
	[1.61, 0.0725, 0.0835, 0.091], [1.585, 0.0685, 0.0825, 0.078], [1.56, 0.0605, 0.0805, 0.065], [1.542, 0.0505, 0.077, 0.056], [1.528, 0.0385, 0.066, 0.05], [1.518, 0.031, 0.048, 0.047], [1.51, 0.028, 0.036, 0.045]]
const NEZ := [[1.664, 0.0], [1.652, 0.0025], [1.64, 0.0065], [1.625, 0.0125], [1.612, 0.0185], [1.606, 0.0205], [1.6, 0.0165], [1.594, 0.005], [1.589, 0.0]]
const Y_FIN := [1.764, 1.757, 1.745, 1.73, 1.713, 1.697, 1.683, 1.673, 1.665, 1.6585, 1.6525, 1.647, 1.6425, 1.638, 1.6335, 1.629, 1.6235, 1.618, 1.6125, 1.608, 1.6035, 1.599, 1.5945, 1.59, 1.5865, 1.5835, 1.581, 1.579, 1.577, 1.5745, 1.572, 1.569, 1.565, 1.56, 1.5535, 1.546, 1.538, 1.53, 1.522, 1.514]
const Y_LOIN := [1.764, 1.745, 1.71, 1.67, 1.635, 1.605, 1.575, 1.545, 1.515]


## Point du visage dans la direction t (0 = devant), à la hauteur y. `lisse` : le crâne sans les traits.
func _face(t: float, y: float, lisse := false) -> Vector3:
	var a := _lire(CRANE, y)
	var fem: bool = _q.fem
	var rx := float(a[1])
	var zf := float(a[2])
	if fem and y < 1.61:
		rx *= lerpf(1.0, 0.92, clampf((1.61 - y) / 0.06, 0.0, 1.0))        # mâchoire plus fine
		zf *= lerpf(1.0, 0.985, clampf((1.61 - y) / 0.06, 0.0, 1.0))
	var s := sin(t)
	var c := cos(t)
	var x := signf(s) * pow(absf(s), 0.93) * rx
	var z := -0.006 + (signf(c) * pow(absf(c), 0.86) * zf if c > 0.0 else c * float(a[3]))
	if lisse or c <= 0.0:
		return Vector3(x, y, z)
	var ax := absf(x)
	var f := smoothstep(0.0, 0.35, c)
	var dz := exp(-pow(x / lerpf(0.0075, 0.0105, clampf((1.65 - y) / 0.045, 0.0, 1.0)), 2.0)) * float(_lire(NEZ, y)[1]) * (0.88 if fem else 1.0)
	dz += _g(ax - 0.0105, y - 1.6025, 0.0055, 0.005) * 0.0068                 # ailes du nez
	dz -= _g(ax - 0.0315, y - 1.6385, 0.0165, 0.0098) * 0.0125                # orbites
	dz += _g(ax - 0.028, y - 1.659, 0.021, 0.0065) * (0.0022 if fem else 0.0045)   # arcades
	dz += _g(ax - 0.044, y - 1.613, 0.017, 0.013) * 0.0042                    # pommettes
	dz -= _g(ax - 0.041, y - 1.577, 0.014, 0.016) * 0.0025
	var lv := 1.15 if fem else 0.9
	dz += _g(x, y - 1.5825, 0.0165, 0.0036) * 0.0046 * lv + _g(x, y - 1.573, 0.0148, 0.0042) * 0.0056 * lv   # lèvres
	dz -= _g(x, y - 1.578, 0.021, 0.0014) * 0.0042                            # bouche fermée
	dz -= _g(x, y - 1.5895, 0.0035, 0.004) * 0.0012 + _g(x, y - 1.563, 0.014, 0.0035) * 0.0026
	dz += _g(x, y - 1.544, 0.0145, 0.009) * (0.0035 if fem else 0.0062)       # menton
	return Vector3(x, y, z + dz * f)


## Ligne des cheveux dans la direction t (0 devant, π derrière), selon la coiffure.
func _ligne(t: float) -> float:
	var u := absf(wrapf(t, -PI, PI))
	var h := [[0.0, 1.71], [0.55, 1.704], [0.85, 1.678], [1.1, 1.652], [1.3, 1.636], [1.55, 1.652], [1.85, 1.63], [2.3, 1.575], [PI, 1.555]]
	if _q.coiffure == "degarni":
		h = [[0.0, 1.742], [0.5, 1.748], [0.85, 1.72], [1.1, 1.665], [1.3, 1.64], [1.55, 1.655], [1.85, 1.63], [2.3, 1.575], [PI, 1.558]]
	elif _q.fem:
		h = [[0.0, 1.714], [0.55, 1.708], [0.85, 1.685], [1.1, 1.655], [1.3, 1.63], [1.55, 1.632], [1.85, 1.6], [2.3, 1.56], [PI, 1.545]]
	for i in range(1, h.size()):
		if u <= float(h[i][0]):
			return lerpf(h[i - 1][1], h[i][1], (u - float(h[i - 1][0])) / (float(h[i][0]) - float(h[i - 1][0])))
	return h[-1][1]


func _masque(p: Vector3) -> Color:
	if p.z < -0.02 and p.y < 1.54:
		return Color(0, 0, 0, 0)
	var ax := absf(p.x)
	var levres := 0.0
	var joues := 0.0
	var barbe := 0.0
	if p.z > 0.02:
		var bord := 1.0 - smoothstep(0.017, 0.0235, ax)
		levres = bord * smoothstep(1.5665, 1.5705, p.y) * (1.0 - smoothstep(1.5845 - ax * 0.12, 1.5885 - ax * 0.12, p.y))
		joues = _g(ax - 0.046, p.y - 1.605, 0.02, 0.016) * 0.7 + _g(p.x, p.y - 1.604, 0.012, 0.008) * 0.5
	if p.z > -0.03:
		var haut := lerpf(1.592, 1.625, smoothstep(0.03, 0.07, ax))
		barbe = (1.0 - smoothstep(haut - 0.02, haut + 0.006, p.y)) * (1.0 - levres) * smoothstep(1.505, 1.53, p.y)
		barbe *= 1.0 - _g(ax - 0.031, p.y - 1.588, 0.012, 0.01) * 0.5
	var l := _ligne(atan2(p.x, p.z + 0.006))
	return Color(levres, joues, barbe, smoothstep(l - 0.004, l + 0.012, p.y))


func _tete() -> void:
	var ys: Array = Y_FIN if _fin else Y_LOIN
	var k := 44 if _fin else 12
	var rangs := []
	for y: float in ys:
		var rang := PackedVector3Array()
		for i in k:
			var u := TAU * i / k
			rang.append(_face(u - (0.55 * sin(u) if _fin else 0.0), y, not _fin))     # plus de points devant
		rangs.append(rang)
	var tete := os("tete")
	var coins := [os("coin_g"), os("coin_d")]
	var levre := os("levre")
	var nez := os("nez")
	var liens := func(_j: int, _i: int, p: Vector3) -> Array:
		if p.z < 0.03 or not _fin:
			return [tete, 1.0]
		var ax := absf(p.x)
		var wc := _g(ax - 0.0225, p.y - 1.578, 0.011, 0.011) * 0.85
		var wl := (1.0 - smoothstep(1.576, 1.5785, p.y)) * smoothstep(1.51, 1.55, p.y) * (1.0 - smoothstep(0.018, 0.05, ax)) * (1.0 - wc)
		var wn := _g(p.x, p.y - 1.608, 0.016, 0.016) * smoothstep(0.075, 0.088, p.z) * (1.0 - wc) * (1.0 - wl)
		return [tete, 1.0 - wc - wl - wn, coins[0 if p.x < 0.0 else 1], wc, levre, wl, nez, wn]
	var ombre := func(_j: int, _i: int, p: Vector3) -> float:
		var ax := absf(p.x)
		var o := 1.0 - 0.3 * _g(ax - 0.0315, p.y - 1.644, 0.019, 0.01) - 0.55 * _g(p.x, p.y - 1.5782, 0.02, 0.0013) - 0.35 * _g(ax - 0.0065, p.y - 1.5975, 0.004, 0.003)
		return o * lerpf(0.72, 1.0, smoothstep(1.512, 1.545, p.y)) if p.z > 0.0 else 0.95
	T.nappe(rangs, Matiere.PEAU, liens, ombre, true, _masque)
	# cou, un peu penché vers l'avant
	T.tube([[1.55, 0, -0.012, 0.05, 0.05, 0.052], [1.5, 0, -0.018, 0.0515, 0.05, 0.053], [1.46, 0, -0.024, 0.058, 0.055, 0.058], [1.425, 0, -0.024, 0.078, 0.062, 0.062]] if not _q.fem else
		[[1.55, 0, -0.012, 0.044, 0.044, 0.047], [1.5, 0, -0.018, 0.0445, 0.043, 0.047], [1.46, 0, -0.024, 0.052, 0.049, 0.053], [1.425, 0, -0.024, 0.074, 0.058, 0.06]],
		16 if _fin else 8, Matiere.PEAU, [[os("tete"), 0.7, os("cou"), 0.3], [os("cou"), 1.0], [os("cou"), 0.4, os("thorax"), 0.6], [os("thorax"), 1.0]], func(j: int, _i: int, _p: Vector3) -> float: return [0.62, 0.8, 0.9, 0.95][j])
	# oreilles
	for s: float in [-1.0, 1.0]:
		if not _fin:
			break
		var o := Vector3(s * 0.0745, 1.632, -0.012)
		var bord := []
		for j in 5:
			var rang := PackedVector3Array()
			for i in 12:
				var t := TAU * i / 12.0
				var r: float = [1.0, 1.06, 0.8, 0.45, 0.0][j]
				var e: float = [0.0, 0.0085, 0.01, 0.0045, 0.004][j]
				rang.append(o + Vector3(s * (e + 0.004 * -cos(t) * r), cos(t) * 0.0315 * r * (1.0 if cos(t) > 0.0 else 0.92), (sin(t) * 0.0175 - 0.004 * cos(t)) * r - e * 0.5))
			bord.append(rang)
		T.nappe(bord, Matiere.PEAU, [tete, 1.0], func(j: int, _i: int, _p: Vector3) -> float: return [0.8, 1.0, 0.85, 0.55, 0.6][j], true, func(_p: Vector3) -> Color: return Color(0, 0.45, 0, 0), ToilePersonnage._sens(bord.slice(0, 3)))


## Globe, iris, pupille, paupières et sourcils.
func _yeux() -> void:
	for c in 2:
		var s := -1.0 if c == 0 else 1.0
		var cote: String = ["g", "d"][c]
		var o: Vector3 = REPOS["oeil_" + cote][1]
		var calotte := func(a0: float, a1: float, r: float, m: int, n: int, ombre: Variant) -> void:
			var rangs := []
			for j in n + 1:
				var a := lerpf(a0, a1, float(j) / n)
				var rang := PackedVector3Array()
				for i in 16:
					var t := TAU * i / 16.0
					rang.append(o + Vector3(sin(t) * sin(a), cos(t) * sin(a), cos(a)) * r)
				rangs.append(rang)
			T.nappe(rangs, m, [os("oeil_" + cote), 1.0], ombre, true, Callable(), -1.0)
		calotte.call(0.46, 1.7, RAYON_OEIL, Matiere.OEIL, 4, func(_j: int, _i: int, p: Vector3) -> float: return 1.0 - 0.45 * smoothstep(0.0, 0.009, p.y - o.y))
		calotte.call(0.19, 0.5, RAYON_OEIL + 0.0002, Matiere.IRIS, 2, func(j: int, _i: int, p: Vector3) -> float: return ([0.75, 1.15, 0.45] as Array)[j] * (1.0 - 0.4 * smoothstep(0.0, 0.006, p.y - o.y)))
		calotte.call(0.0, 0.2, RAYON_OEIL + 0.0003, Matiere.NOIR, 1, 0.4)
		# reflet
		var refl := []
		for r: float in [0.0, 0.0011]:
			var rang := PackedVector3Array()
			for i in 6:
				rang.append(o + Vector3(0.0028, 0.0032, 0.0118) + Vector3(sin(TAU * i / 6.0), cos(TAU * i / 6.0), 0) * r)
			refl.append(rang)
		T.nappe(refl, Matiere.OEIL, [os("tete"), 1.0], 1.6, true, Callable(), -1.0)
		# paupières : calottes autour du globe, la supérieure se rabat pour cligner
		for haut: bool in [true, false]:
			var rangs := []
			var e0 := 0.42 if haut else -0.5
			for j in 6:
				var el := lerpf(e0, 1.45 if haut else -1.35, j / 5.0)
				var rang := PackedVector3Array()
				for i in 13:
					var az := lerpf(-1.45, 1.45, i / 12.0)
					# l'ouverture se ferme vers les coins : la forme en amande
					var bord := el - (e0 * pow(absf(az) / 1.45, 2.4) * (1.0 - j / 5.0)) * (0.92 if haut else 1.0) + (0.05 * s * az if j == 0 else 0.0)
					var ray := RAYON_OEIL + (0.0011 if j > 0 else 0.0016)
					rang.append(o + Vector3(sin(az) * cos(bord), sin(bord), cos(az) * cos(bord)) * ray)
				rangs.append(rang)
			T.nappe(rangs, Matiere.PEAU, [os("paupiere_" + cote) if haut else os("tete"), 1.0], func(j: int, _i: int, _p: Vector3) -> float: return (0.28 if j == 0 else (0.72 if j == 1 else 0.88)) if haut else (0.7 if j == 0 else 0.92), false, Callable(), ToilePersonnage._sens_dehors(rangs, o))
		# sourcil : ruban bombé posé sur l'arcade
		var ruban := []
		var ep := 0.0035 if _q.fem else 0.0052
		for j in 5:
			var rang := PackedVector3Array()
			for i in 9:
				var u := i / 8.0
				var x := lerpf(0.0125, 0.05, u)
				var y := 1.6548 + sin((0.24 + 0.56 * u) * PI) * (0.0085 if _q.fem else 0.0062)
				var h := ep * (1.0 - 0.75 * pow(u, 2.2)) * (0.7 + 0.3 * smoothstep(0.0, 0.2, u))
				var yy: float = y + h * lerpf(1.0, -1.0, j / 4.0)
				var p := _face(asin(clampf(pow(x / float(_lire(CRANE, yy)[1]), 1.0 / 0.93), 0.0, 1.0)), yy)
				rang.append(Vector3(s * p.x, p.y, p.z + (0.0024 if j > 0 and j < 4 else 0.0002)))
			ruban.append(rang)
		T.nappe(ruban, Matiere.CHEVEUX, [os("sourcil_" + cote), 1.0], 0.8, false, Callable(), 1.0 if s > 0.0 else -1.0)


## Coiffure : coque posée sur le crâne, de la raie à la ligne des cheveux ; les longueurs tombent droit sous les oreilles.
func _cheveux() -> void:
	var st: String = _q.coiffure
	var sous: bool = _q.coiffe != ""
	var k := 48 if _fin else 14
	var m := 13 if _fin else 6
	var haut: float = {"court": 0.0165, "volume": 0.031, "raie": 0.023, "degarni": 0.006, "carre": 0.021, "long": 0.02, "chignon": 0.0125, "court_f": 0.027}[st]
	var cote: float = {"court": 0.0065, "volume": 0.01, "raie": 0.0125, "degarni": 0.006, "carre": 0.021, "long": 0.019, "chignon": 0.009, "court_f": 0.015}[st]
	if sous:
		haut = 0.005
		cote = minf(cote, 0.012)
	var bas: float = {"carre": 1.515, "long": 1.33}.get(st, 0.0)
	var rangs := []
	var liens := []
	for j in m:
		var u := float(j) / (m - 1)
		var rang := PackedVector3Array()
		for i in k:
			var t := TAU * i / k
			var a := absf(wrapf(t, -PI, PI))
			var l := _ligne(t)
			var fin_y := l
			var tombe := 0.0
			if bas > 0.0:
				tombe = smoothstep(0.95, 1.25, a)
				fin_y = lerpf(l, bas + 0.012 * sin(t * 7.0), tombe)
			var y := lerpf(1.764, fin_y, pow(u, 0.8))
			var p := _face(t, maxf(y, 1.6) if tombe > 0.0 else y, true)
			p.y = y
			var cen := Vector3(0, minf(y, 1.66), -0.01)
			var d := (p - cen).normalized() if j > 0 else Vector3.UP
			# épaisseur : pleine en haut, amincie jusqu'au bord ; mèches
			var ep := lerpf(cote, haut, smoothstep(1.665, 1.74, y))
			var bord := smoothstep(1.0, 0.72, u) if tombe < 0.5 else 1.0
			var meche := 1.0 + (0.2 * sin(t * 11.0 + y * 40.0) + 0.14 * sin(t * 23.0 - y * 25.0)) * smoothstep(0.0, 0.25, u)
			if st == "raie":
				ep *= 1.0 + 0.5 * smoothstep(-0.03, 0.035, p.x) * smoothstep(1.66, 1.72, y) - 0.75 * _g(p.x + 0.027, 0.0, 0.0045, 1.0) * smoothstep(1.7, 1.73, y) * smoothstep(-0.05, 0.0, p.z) * float(j > 0)
			elif st == "volume" or st == "court_f":
				ep *= 1.0 + 0.4 * smoothstep(0.9, 0.0, a) * smoothstep(1.69, 1.73, y) * smoothstep(0.0, 0.3, u)
			p += d * ep * bord * meche + Vector3(0, 0.0, 0)
			if tombe > 0.5 and y < 1.6:         # les longueurs suivent la nuque puis le dos
				var w := smoothstep(1.6, 1.42, y)
				p.x = lerpf(p.x, signf(p.x) * minf(absf(p.x) * 1.12, 0.105), w)
				p.z -= w * 0.03 * smoothstep(1.6, 2.6, a)
			rang.append(p)
		rangs.append(rang)
	liens = [[]]
	var lt := os("tete")
	var lc := os("thorax")
	T.nappe(rangs, Matiere.CHEVEUX, func(_j: int, _i: int, p: Vector3) -> Array:
		var w := smoothstep(1.53, 1.38, p.y) * 0.85
		return [lt, 1.0 - w, lc, w], func(j: int, i: int, p: Vector3) -> float:
			return (0.74 + 0.26 * smoothstep(1.6, 1.74, p.y)) * (0.86 + 0.14 * sin(TAU * i / k * 17.0 + j)) if _fin else 0.85)
	if st == "chignon":
		var o := Vector3(0, 1.672, -0.125)
		var boule := []
		var nb := 8 if _fin else 5
		for j in nb:
			var e := PI * j / (nb - 1)
			var rang := PackedVector3Array()
			for i in (16 if _fin else 8):
				var t := TAU * i / (16.0 if _fin else 8.0)
				var r := 0.036 * (1.0 + 0.07 * sin(t * 5.0 + e * 6.0))
				rang.append(o + Vector3(sin(t) * sin(e) * r, cos(e) * r, cos(t) * sin(e) * r * 0.85))
			boule.append(rang)
		T.nappe(boule, Matiere.CHEVEUX, [lt, 1.0], func(j: int, i: int, _p: Vector3) -> float: return 0.72 + 0.2 * sin(i * 2.5 + j))


## Casquette à visière, casquette plate de policier ou bonnet.
func _coiffe() -> void:
	var g: String = _q.coiffe
	var k := 32 if _fin else 12
	var tete := os("tete")
	var bas := 1.683
	var prof := [[1.79, 0.0], [1.787, 0.35], [1.775, 0.66], [1.755, 0.86], [1.725, 0.97], [1.7, 1.0], [bas, 1.0]]
	if g == "police":
		prof = [[1.783, 0.0], [1.785, 0.6], [1.781, 1.12], [1.766, 1.24], [1.748, 1.14], [1.73, 1.0], [bas, 1.0]]
	elif g == "bonnet":
		prof = [[1.8, 0.0], [1.796, 0.3], [1.782, 0.62], [1.758, 0.86], [1.72, 1.0], [1.7, 1.04], [1.672, 1.05]]
	var rangs := []
	for q: Array in prof:
		var rang := PackedVector3Array()
		for i in k:
			var t := TAU * i / k
			rang.append(Vector3(sin(t) * 0.0865 * float(q[1]), q[0], -0.008 + cos(t) * (0.101 if cos(t) > 0.0 else 0.11) * float(q[1])))
		rangs.append(rang)
	T.nappe(rangs, Matiere.COIFFE, [tete, 1.0], func(j: int, i: int, _p: Vector3) -> float: return (1.0 if j < 5 else 0.75) * (0.9 + 0.1 * float(i % 4 != 0)))
	if g == "bonnet":
		return
	# visière : lame courbe, dessus et dessous
	var vis := []
	var lon := 0.066 if g == "casquette" else 0.045
	for j in 7:
		var u: float = [0.0, 0.5, 0.95, 1.0, 0.95, 0.5, 0.0][j]
		var y: float = [0.004, 0.003, 0.001, 0.0, -0.002, 0.0, 0.0][j]
		var rang := PackedVector3Array()
		for i in 11:
			var a := lerpf(-1.12, 1.12, i / 10.0)
			var e := u * lon * pow(cos(a * 0.98), 0.75)
			rang.append(Vector3(sin(a) * (0.0865 + e * 0.35), bas + 0.006 + y - e * (0.18 if g == "casquette" else 0.45) - 0.011 * a * a * (0.4 + u), -0.008 + cos(a) * 0.101 + e))
		vis.append(rang)
	T.nappe(vis, Matiere.COIFFE if g == "casquette" else Matiere.NOIR, [tete, 1.0], 0.85, false)
	if g == "police" and _fin:
		T.fil([Vector3(0, 1.735, 0.09), Vector3(0, 1.735, 0.098), Vector3(0, 1.735, 0.1)], [0.013, 0.012, 0.0], 8, Matiere.METAL, [tete, 1.0])


func _lunettes() -> void:
	var tete := [os("tete"), 1.0]
	for s: float in [-1.0, 1.0]:
		var pts := []
		for i in 17:
			var t := TAU * i / 16.0
			pts.append(Vector3(s * (0.0325 + signf(sin(t)) * pow(absf(sin(t)), 0.7) * 0.0225), 1.6365 + signf(cos(t)) * pow(absf(cos(t)), 0.75) * 0.0165, 0.0915 - absf(s * 0.0325 + s * sin(t) * 0.0225) * 0.1))
		var r := []
		r.resize(17)
		r.fill(0.0014)
		T.fil(pts, r, 5, Matiere.NOIR, tete)
		T.fil([Vector3(s * 0.054, 1.641, 0.086), Vector3(s * 0.072, 1.642, 0.066), Vector3(s * 0.0775, 1.642, 0.02), Vector3(s * 0.0775, 1.64, -0.015), Vector3(s * 0.077, 1.63, -0.03)], [0.0016, 0.0016, 0.0014, 0.0014, 0.001], 5, Matiere.NOIR, tete)
	T.fil([Vector3(-0.011, 1.641, 0.0915), Vector3(0, 1.644, 0.0945), Vector3(0.011, 1.641, 0.0915)], [0.0014, 0.0014, 0.0014], 5, Matiere.NOIR, tete)


# ═══════════ Vêtements ═══════════

const TORSE_H := [[1.478, 0.06, 0.05, 0.05], [1.462, 0.082, 0.056, 0.06], [1.445, 0.118, 0.064, 0.072], [1.425, 0.152, 0.077, 0.084], [1.4, 0.171, 0.093, 0.093], [1.365, 0.181, 0.109, 0.1], [1.31, 0.181, 0.12, 0.102], [1.25, 0.174, 0.119, 0.097], [1.18, 0.163, 0.112, 0.088], [1.11, 0.156, 0.107, 0.082], [1.05, 0.155, 0.106, 0.084], [0.99, 0.161, 0.106, 0.094], [0.935, 0.168, 0.105, 0.104], [0.88, 0.17, 0.103, 0.106]]
const TORSE_F := [[1.478, 0.054, 0.046, 0.046], [1.462, 0.074, 0.051, 0.055], [1.445, 0.105, 0.059, 0.066], [1.425, 0.136, 0.07, 0.077], [1.4, 0.152, 0.084, 0.085], [1.365, 0.16, 0.1, 0.091], [1.31, 0.158, 0.114, 0.092], [1.25, 0.15, 0.112, 0.086], [1.18, 0.137, 0.098, 0.076], [1.11, 0.132, 0.092, 0.071], [1.05, 0.142, 0.095, 0.079], [0.99, 0.158, 0.101, 0.096], [0.935, 0.169, 0.103, 0.11], [0.88, 0.172, 0.102, 0.112]]
const CARRE := 2.35


func _anneau_torse(y: float) -> Array:
	var a := _lire(TORSE_F if _q.fem else TORSE_H, y).duplicate()
	var ample := lerpf(1.0, float({"pull": 1.05, "veste": 1.075, "tshirt": 1.02}.get(_q.tenue, 1.0)), smoothstep(1.44, 1.3, y))
	for k in range(1, 4):
		a[k] = float(a[k]) * ample
	return a


## Avant du torse au point (x, y), pour y poser col, poches, boutons ; `e` : épaisseur au-dessus du tissu.
func _devant(x: float, y: float, e := 0.002) -> Vector3:
	var a := _anneau_torse(y)
	var u := clampf(absf(x) / float(a[1]), 0.0, 0.98)
	return Vector3(x, y, -0.012 + float(a[2]) * pow(1.0 - pow(u, CARRE), 1.0 / CARRE) + _poitrine(x, y) + e)


func _poitrine(x: float, y: float) -> float:
	var ax := absf(x)
	return _g(ax - 0.068, y - 1.288, 0.05, 0.05) * 0.034 if _q.fem else _g(ax - 0.07, y - 1.32, 0.06, 0.045) * 0.007


func _liens_torse(y: float) -> Array:
	var b := os("v_bassin")
	var d := os("v_dos")
	var t := os("v_thorax")
	if y > 1.44:
		return [os("thorax"), 1.0]
	if y > 1.22:
		return [t, 1.0]
	if y > 1.1:
		var w := (1.22 - y) / 0.12
		return [t, 1.0 - w, d, w]
	if y > 1.0:
		return [d, 1.0]
	var w2 := clampf((1.0 - y) / 0.08, 0.0, 1.0)
	return [d, 1.0 - w2, b, w2]


func _torse() -> void:
	var ten: String = _q.tenue
	var k := 36 if _fin else 14
	var bas := {"travail": 0.94, "tshirt": 0.9, "chemise": 0.945, "pull": 0.905, "veste": 0.86, "police": 0.945}.get(ten, 0.92) as float
	var ys := []
	var pas := 0.026 if _fin else 0.075
	var y := 1.478
	while y > bas:
		ys.append(y)
		y -= pas if y < 1.4 else pas * 0.6
	ys.append(bas)
	var rangs := []
	var liens := []
	for yy: float in ys:
		var a := _anneau_torse(yy)
		var rang := PackedVector3Array()
		for i in k:
			var t := TAU * i / k
			var s := sin(t)
			var c := cos(t)
			var x := signf(s) * pow(absf(s), 2.0 / CARRE) * float(a[1])
			var z := signf(c) * pow(absf(c), 2.0 / CARRE) * float(a[2] if c > 0.0 else a[3])
			# plis : en biais à la taille, sous les bras, au-dessus de l'ourlet
			var pli := 0.0
			if _fin:
				pli = (sin(t * 4.0 + yy * 55.0) * 0.55 + sin(t * 7.0 - yy * 90.0) * 0.45) * (0.0025 + 0.004 * _g(yy - 1.07, 0.0, 0.07, 1.0) + 0.003 * _g(yy - 1.36, 0.0, 0.05, 1.0) * absf(s))
			z += _poitrine(x, yy) if c > 0.0 else -_g(absf(x) - 0.075, yy - 1.36, 0.05, 0.07) * 0.006
			rang.append(Vector3(x * (1.0 + pli * 5.0), yy, -0.012 + z + signf(c) * pli))
		rangs.append(rang)
		liens.append(_liens_torse(yy))
	# ourlet rentré
	var bord := PackedVector3Array()
	for p: Vector3 in rangs[-1]:
		bord.append(Vector3(p.x * 0.93, p.y + 0.006, p.z * 0.93))
	rangs.append(bord)
	liens.append(_liens_torse(bas))
	T.nappe(rangs, Matiere.HAUT, liens, func(_j: int, _i: int, p: Vector3) -> float:
		return 1.0 - 0.22 * _g(absf(p.x) - 0.17, p.y - 1.33, 0.03, 0.08) - 0.1 * _g(p.y - 1.06, 0.0, 0.05, 1.0))
	if ten == "travail" or ten == "police":
		_ceinture()
	if ten == "travail":
		for yb: float in [1.215, 1.165] if _fin else [1.19]:
			_bande(yb, 0.022 if _fin else 0.045, Matiere.BANDE)
	if not _fin:
		if ten == "veste":
			_plaque(1.44, 1.2, func(q: float) -> float: return lerpf(0.045, 0.012, q), 0.012, Matiere.CHEMISE, 4)
		return
	# ouverture, col, boutons, poches
	match ten:
		"travail", "police", "chemise":
			_col(0.017)
			_plaque(1.44, 0.96, func(_q2: float) -> float: return 0.011, 0.005, Matiere.HAUT, 16, 0.86)
			if ten != "travail":
				for i in 6:
					_bouton(0.0, 1.41 - i * 0.078)
			_plaque(1.452, 1.4, func(q: float) -> float: return lerpf(0.03, 0.002, q), 0.0065, Matiere.CHEMISE if ten == "travail" else Matiere.PEAU, 4)
			for s: float in ([-1.0, 1.0] if ten != "chemise" else [1.0]):
				_poche(s * (0.078 if not _q.fem else 0.07), 1.335, 0.031, 0.075)
			if ten == "police":
				_badge()
		"tshirt", "pull":
			_encolure(Matiere.HAUT, 0.0055 if ten == "pull" else 0.0035)
			if ten == "pull":
				_bande(0.918, 0.024, Matiere.HAUT, 0.86, 0.001)
		"veste":
			_plaque(1.452, 1.13, func(q: float) -> float: return lerpf(0.05, 0.016, q), 0.0085, Matiere.CHEMISE, 12)
			_plaque(1.13, 0.87, func(_q2: float) -> float: return 0.0022, 0.0085, Matiere.NOIR, 8)
			_col(0.024)
			for s: float in [-1.0, 1.0]:                       # revers
				var rev := []
				for j in 8:
					var q := j / 7.0
					var yy := lerpf(1.45, 1.15, q)
					var x0 := lerpf(0.05, 0.014, q)
					var l := 0.034 * sin(PI * clampf(q * 0.85 + 0.15, 0.0, 1.0)) + 0.002
					rev.append(PackedVector3Array([_devant(s * x0, yy, 0.0125), _devant(s * (x0 + l * 0.6), yy, 0.0165), _devant(s * (x0 + l), yy, 0.0115)]))
				T.nappe(rev, Matiere.HAUT, [os("v_thorax"), 1.0], func(_j: int, i: int, _p: Vector3) -> float: return 0.72 if i == 0 else 0.95, false, Callable(), s)


## Bande posée sur le devant, de y0 à y1, de demi-largeur l(q).
func _plaque(y0: float, y1: float, l: Callable, e: float, m: int, n: int, ombre := 1.0) -> void:
	var rangs := []
	var liens := []
	for j in n + 1:
		var q := float(j) / n
		var y := lerpf(y0, y1, q)
		var w: float = l.call(q)
		var rang := PackedVector3Array()
		for i in 5:
			var x := lerpf(-w, w, i / 4.0)
			rang.append(_devant(x, y, e if i > 0 and i < 4 else e * 0.3))
		rangs.append(rang)
		liens.append(_liens_torse(y))
	T.nappe(rangs, m, liens, ombre, false)


## Anneau autour du torse (bande réfléchissante, bord-côte).
func _bande(y: float, h: float, m: int, ombre := 1.0, e := 0.0025) -> void:
	var k := 36 if _fin else 14
	var rangs := []
	for j in 4:
		var yy: float = y + h * ([0.5, 0.45, -0.45, -0.5] as Array)[j]
		var a := _anneau_torse(yy)
		var ee := e if j == 1 or j == 2 else 0.0
		var rang := PackedVector3Array()
		for i in k:
			var t := TAU * i / k
			var x := signf(sin(t)) * pow(absf(sin(t)), 2.0 / CARRE) * (float(a[1]) + ee + 0.004)
			rang.append(Vector3(x, yy, -0.012 + signf(cos(t)) * pow(absf(cos(t)), 2.0 / CARRE) * (float(a[2] if cos(t) > 0.0 else a[3]) + ee + 0.004) + (_poitrine(x, yy) if cos(t) > 0.0 else 0.0)))
		rangs.append(rang)
	T.nappe(rangs, m, [_liens_torse(y)], ombre)


func _ceinture() -> void:
	_bande(0.962, 0.034, Matiere.CUIR, 1.0, 0.004)
	if _fin:
		_plaque(0.978, 0.946, func(_q2: float) -> float: return 0.021, 0.009, Matiere.METAL, 2)


func _encolure(m: int, r: float) -> void:
	var pts := []
	var ray := []
	for i in 25:
		var t := TAU * i / 24.0
		pts.append(Vector3(sin(t) * (0.062 if not _q.fem else 0.057), 1.473 - 0.016 * maxf(0.0, cos(t)), -0.016 + cos(t) * 0.054))
		ray.append(r)
	T.fil(pts, ray, 6, m, [os("thorax"), 1.0], 0.85)


## Col de chemise rabattu.
func _col(h: float) -> void:
	var rangs := []
	for j in 4:
		var rang := PackedVector3Array()
		for i in 21:
			var t := lerpf(0.24, TAU - 0.24, i / 20.0)
			var pointe := smoothstep(0.9, 0.0, minf(t, TAU - t) - 0.24)
			var r: float = [0.0, 0.002, 0.012, 0.022][j]
			var y: float = [1.468, 1.49, 1.488, 1.488 - h - 0.014 * pointe][j]
			rang.append(Vector3(sin(t) * (0.0585 + r), y - 0.01 * maxf(0.0, cos(t)), -0.018 + cos(t) * (0.0545 + r)))
		rangs.append(rang)
	T.nappe(rangs, Matiere.HAUT, [[os("cou"), 0.3, os("thorax"), 0.7]], func(j: int, _i: int, _p: Vector3) -> float: return [0.6, 0.9, 1.05, 1.0][j], false)


func _bouton(x: float, y: float) -> void:
	var o := _devant(x, y, 0.0062)
	var rangs := []
	for r: float in [0.0, 0.0045, 0.005]:
		var rang := PackedVector3Array()
		for i in 8:
			rang.append(o + Vector3(sin(TAU * i / 8.0) * r, cos(TAU * i / 8.0) * r, 0.0012 if r < 0.0048 else -0.001))
		rangs.append(rang)
	T.nappe(rangs, Matiere.CHEMISE, _liens_torse(y), 0.8, true, Callable(), -1.0)


func _poche(x: float, y: float, l: float, h: float) -> void:
	for z: Array in [[y, y - h, 0.006, 0.93], [y + 0.004, y - 0.022, 0.009, 1.03]]:       # poche puis rabat
		var rangs := []
		for j in 5:
			var yy: float = lerpf(z[0], z[1], [0.0, 0.03, 0.5, 0.97, 1.0][j])
			var rang := PackedVector3Array()
			for i in 5:
				var xx: float = x + l * ([-1.0, -0.94, 0.0, 0.94, 1.0] as Array)[i]
				rang.append(_devant(xx, yy, float(z[2]) if j > 0 and j < 4 and i > 0 and i < 4 else 0.0))
			rangs.append(rang)
		T.nappe(rangs, Matiere.HAUT, [os("v_thorax"), 1.0], z[3], false)


func _badge() -> void:
	var rangs := []
	for r: float in [0.0, 0.013, 0.015]:
		var rang := PackedVector3Array()
		for i in 10:
			var a := TAU * i / 10.0
			var q := _devant(-0.078 + sin(a) * r, 1.372 + cos(a) * r * 1.25, 0.006 if r < 0.014 else 0.001)
			rang.append(q)
		rangs.append(rang)
	T.nappe(rangs, Matiere.METAL, [os("v_thorax"), 1.0], 1.0, true, Callable(), -1.0)


func _bras() -> void:
	var fem: bool = _q.fem
	var g := 0.88 if fem else 1.0
	var longues: bool = _q.manches
	var ten: String = _q.tenue
	var am := (1.12 if ten == "veste" or ten == "pull" else 1.04) * g
	var k := 18 if _fin else 8
	for c in 2:
		var s := -1.0 if c == 0 else 1.0
		var n: String = ["g", "d"][c]
		var th := os("thorax")
		var ep := os("epaule_" + n)
		var vb := os("v_bras_" + n)
		var co := os("coude_" + n)
		var va := os("v_avant_" + n)
		var ma := os("main_" + n)
		var sx := s * (0.158 if fem else 0.178)
		# épaule arrondie (deltoïde) puis manche ; le premier anneau rentre dans le torse
		var haut := [[1.434, sx - s * 0.05, 0.0, 0.0], [1.431, sx - s * 0.036, 0.024, 0.034], [1.419, sx - s * 0.021, 0.039, 0.046], [1.395, sx - s * 0.008, 0.0485, 0.055], [1.36, sx + s * 0.002, 0.052, 0.0595], [1.315, sx + s * 0.012, 0.0505, 0.0575], [1.26, sx + s * 0.024, 0.0485, 0.0545], [1.2, sx + s * 0.032, 0.0455, 0.051]]
		var coude := [[1.165, sx + s * 0.037, 0.044, 0.049], [1.135, sx + s * 0.043, 0.043, 0.0475], [1.1, sx + s * 0.046, 0.0425, 0.0465]]
		var avant := [[1.05, sx + s * 0.05, 0.041, 0.044], [0.99, sx + s * 0.053, 0.037, 0.039], [0.93, sx + s * 0.056, 0.0325, 0.0345], [0.895, sx + s * 0.058, 0.031, 0.034]]
		var lh := [[th, 0.7, ep, 0.3], [th, 0.5, ep, 0.5], [th, 0.3, ep, 0.7], [ep, 0.7, th, 0.15, vb, 0.15], [ep, 0.3, vb, 0.7], [vb, 1.0], [vb, 1.0], [vb, 0.9, ep, 0.1]]
		var lc := [[vb, 0.65, co, 0.35], [ep, 0.5, co, 0.5], [va, 0.65, ep, 0.35]]
		var la := [[va, 1.0], [va, 1.0], [va, 0.7, co, 0.3], [co, 1.0]]
		var anneaux := func(l: Array, a: float) -> Array: return l.map(func(q: Array) -> Array: return [q[0], q[1], -0.015 + 0.012 * smoothstep(1.13, 0.9, float(q[0])), float(q[2]) * a, float(q[3]) * a])
		if longues:
			var tout := haut + coude + avant
			var lt := lh + lc + la
			if _fin:
				tout.append([0.888, sx + s * 0.058, 0.029, 0.032])      # poignet
				lt.append([co, 1.0])
				tout.append([0.89, sx + s * 0.058, 0.021, 0.026])
				lt.append([co, 1.0])
			T.tube(anneaux.call(tout, am), k, Matiere.HAUT, lt, func(j: int, _i: int, p: Vector3) -> float: return (0.86 if s * p.x < s * sx - 0.02 and j > 3 else 1.0) * (0.6 if j >= tout.size() - 1 and _fin else 1.0), 2.0, 0.045 if _fin else 0.0, s)
		else:
			var coupe: Array = haut + [[1.185, sx + s * 0.034, 0.049, 0.055], [1.188, sx + s * 0.034, 0.043, 0.048]]
			T.tube(anneaux.call(coupe, am), k, Matiere.HAUT, lh + [[vb, 1.0], [vb, 1.0]], func(j: int, _i: int, _p: Vector3) -> float: return 0.6 if j == 9 else 1.0, 2.0, 0.03 if _fin else 0.0, s)
			T.tube(anneaux.call([[1.24, sx + s * 0.027, 0.043, 0.048]] + coude + avant, 0.93 * g), k, Matiere.PEAU, [[vb, 1.0]] + lc + la, 1.0)
		_main(s, n, sx + s * 0.058, co, ma, os("doigts_" + n), g)


## Main : paume, quatre doigts, pouce. Au repos les doigts sont un peu pliés.
func _main(s: float, _n: String, x: float, co: int, ma: int, dg: int, g: float) -> void:
	if not _fin:
		T.tube([[0.905, x, 0.0, 0.021, 0.026], [0.86, x, 0.004, 0.019, 0.04], [0.8, x - s * 0.004, 0.008, 0.016, 0.037], [0.745, x - s * 0.014, 0.01, 0.012, 0.028], [0.72, x - s * 0.018, 0.01, 0.0, 0.0]], 7, Matiere.PEAU, [[co, 1.0], [ma, 1.0], [ma, 0.5, dg, 0.5], [dg, 1.0], [dg, 1.0]])
		return
	T.tube([[0.915, x, 0.0, 0.0215 * g, 0.0265 * g], [0.89, x, 0.0, 0.0205 * g, 0.027 * g], [0.868, x, 0.002, 0.0185 * g, 0.034 * g], [0.84, x, 0.004, 0.0175 * g, 0.0405 * g], [0.812, x - s * 0.001, 0.004, 0.0155 * g, 0.0415 * g], [0.797, x - s * 0.002, 0.004, 0.012 * g, 0.039 * g], [0.79, x - s * 0.002, 0.004, 0.0, 0.0]], 14, Matiere.PEAU,
		[[co, 1.0], [co, 0.5, ma, 0.5], [ma, 1.0], [ma, 1.0], [ma, 0.8, dg, 0.2], [ma, 0.5, dg, 0.5], [ma, 0.5, dg, 0.5]], 0.97, 2.4)
	for d in 4:
		var z := 0.004 + (1.5 - d) * 0.0197 * g
		var l: float = ([0.068, 0.077, 0.072, 0.057] as Array)[d] * g
		var r: float = ([0.0083, 0.0085, 0.0081, 0.0071] as Array)[d] * g
		var y: float = 0.802 - ([0.002, 0.0, 0.001, 0.006] as Array)[d]
		var pts := []
		var ray := []
		var liens := []
		for q: Array in [[-0.1, 0.9], [0.12, 1.02], [0.4, 0.95], [0.48, 1.03], [0.72, 0.88], [0.92, 0.74], [1.0, 0.0]]:
			var u := float(q[0])
			pts.append(Vector3(x - s * (0.002 + 0.02 * u * u), y - l * u, z + (z - 0.004) * 0.12 * u))
			ray.append(r * float(q[1]))
			liens.append([ma, 0.4, dg, 0.6] if u < 0.05 else [dg, 1.0])
		T.fil(pts, ray, 7, Matiere.PEAU, liens, func(j: int, _i: int, _p: Vector3) -> float: return [0.75, 0.95, 1.0, 0.92, 1.0, 1.0, 1.0][j])
	T.fil([Vector3(x, 0.872, 0.018 * g), Vector3(x - s * 0.004, 0.852, 0.036 * g), Vector3(x - s * 0.009, 0.829, 0.049 * g), Vector3(x - s * 0.013, 0.809, 0.055 * g), Vector3(x - s * 0.015, 0.794, 0.057 * g), Vector3(x - s * 0.0155, 0.789, 0.057 * g)], [0.0125 * g, 0.0125 * g, 0.0105 * g, 0.0095 * g, 0.007 * g, 0.0], 8, Matiere.PEAU, [ma, 1.0])


func _jambes() -> void:
	var fem: bool = _q.fem
	var ten: String = _q.tenue
	var k := 20 if _fin else 9
	var h := TORSE_F if fem else TORSE_H
	# bassin
	var bas := []
	var lb := []
	for y: float in [1.0, 0.96, 0.92, 0.88, 0.845, 0.815, 0.795] if _fin else [1.0, 0.92, 0.85, 0.795]:
		var a := _lire(h, maxf(y, 0.88))
		var f := 0.86 if y > 0.95 else 0.94 if y > 0.9 else 0.985 if y > 0.85 else (0.95 if y > 0.83 else 0.84 - (0.83 - y) * 7.0)
		bas.append([y, 0, -0.012, float(a[1]) * f, float(a[2]) * f, float(a[3]) * f])
		lb.append([os("v_bassin"), 1.0] if y > 0.87 else [os("v_bassin"), 0.5, os("hanche_g"), 0.25, os("hanche_d"), 0.25])
	T.tube(bas, 28 if _fin else 12, Matiere.BAS, lb, 0.92, CARRE)
	for c in 2:
		var s := -1.0 if c == 0 else 1.0
		var n: String = ["g", "d"][c]
		var vh := os("v_bassin")
		var ha := os("hanche_" + n)
		var vc := os("v_cuisse_" + n)
		var ge := os("genou_" + n)
		var vm := os("v_mollet_" + n)
		var pi := os("pied_" + n)
		var am := 1.0 if ten != "travail" else 1.07
		var c1 := 1.03 if fem else 1.0
		var c2 := 0.9 if fem else 1.0
		var an := [[0.935, s * 0.086, 0.0, 0.05 * c1, 0.065], [0.9, s * 0.088, -0.006, 0.07 * c1, 0.085], [0.85, s * 0.091, -0.006, 0.0805 * c1, 0.0945], [0.78, s * 0.094, -0.002, 0.081 * c1, 0.092], [0.7, s * 0.095, 0.002, 0.0745 * c1, 0.0845], [0.62, s * 0.096, 0.006, 0.0685 * c2, 0.077], [0.555, s * 0.097, 0.009, 0.0645 * c2, 0.071], [0.5, s * 0.098, 0.011, 0.0625 * c2, 0.0695], [0.445, s * 0.098, 0.007, 0.061 * c2, 0.067], [0.37, s * 0.099, -0.002, 0.0605 * c2, 0.0675], [0.28, s * 0.099, -0.007, 0.0575 * c2, 0.0635], [0.19, s * 0.1, -0.007, 0.0545 * c2, 0.0595], [0.13, s * 0.1, -0.006, 0.0545 * c2, 0.0595], [0.09, s * 0.1, -0.002, 0.056 * c2, 0.0635], [0.062, s * 0.1, 0.002, 0.0565 * c2, 0.0665], [0.066, s * 0.1, 0.002, 0.045, 0.055]]
		var li := [[vh, 0.8, ha, 0.2], [vh, 0.5, ha, 0.2, vc, 0.3], [vh, 0.2, vc, 0.8], [vc, 1.0], [vc, 1.0], [vc, 1.0], [vc, 0.75, ge, 0.25], [ha, 0.5, ge, 0.5], [vm, 0.75, ha, 0.25], [vm, 1.0], [vm, 1.0], [vm, 0.8, ge, 0.2], [ge, 1.0], [ge, 0.85, pi, 0.15], [ge, 0.7, pi, 0.3], [ge, 0.7, pi, 0.3]]
		if not _fin:
			var garde := [0, 1, 3, 5, 7, 9, 11, 14]
			an = garde.map(func(i: int) -> Array: return an[i])
			li = garde.map(func(i: int) -> Array: return li[i])
		T.tube(an.map(func(q: Array) -> Array: return [q[0], q[1], q[2], float(q[3]) * am, float(q[4]) * am]), k, Matiere.BAS, li,
			func(_j: int, _i: int, p: Vector3) -> float: return 1.0 - 0.28 * smoothstep(0.03, 0.0, absf(p.x)) * smoothstep(0.6, 0.85, p.y) - 0.12 * _g(p.y - 0.47, 0.0, 0.03, 1.0) * float(p.z < 0.0), 2.1, 0.05 if _fin else 0.0, s * 1.7)
		_chaussure(s, pi)


## Chaussure : semelle, tige, bout arrondi, lacets.
func _chaussure(s: float, pi: int) -> void:
	var x := s * 0.102
	var k := 22 if _fin else 9
	var g := 0.92 if _q.fem else 1.0
	# contour du pied : plus large à l'avant, talon rond
	var coupe := func(y: float, l: float, av: float, ar: float) -> PackedVector3Array:
		var rang := PackedVector3Array()
		for i in k:
			var t := TAU * i / k
			var c := cos(t)
			var z := (av if c > 0.0 else ar) * signf(c) * pow(absf(c), 0.8)
			var u := clampf((z + 0.07) / 0.24, 0.0, 1.0)
			rang.append(Vector3(x + s * 0.006 * u + signf(sin(t)) * pow(absf(sin(t)), 0.85) * l * lerpf(0.82, 1.08, smoothstep(0.1, 0.75, u)), y, z + 0.03))
		return rang
	var bas := []
	for q: Array in [[0.03, 0.047, 0.16, 0.105], [0.026, 0.049, 0.163, 0.108], [0.004, 0.048, 0.161, 0.107], [0.0, 0.045, 0.156, 0.104], [0.0, 0.0, 0.0, 0.0]]:
		bas.append(coupe.call(q[0], float(q[1]) * g, float(q[2]) * g, float(q[3]) * g))
	T.nappe(bas, Matiere.SEMELLE, [pi, 1.0], 0.95)
	var tige := []
	for q: Array in [[0.115, 0.035, 0.018, 0.077], [0.1, 0.0385, 0.03, 0.083], [0.085, 0.0405, 0.055, 0.09], [0.07, 0.043, 0.09, 0.095], [0.055, 0.0455, 0.13, 0.1], [0.04, 0.0465, 0.152, 0.103], [0.028, 0.046, 0.157, 0.103]] if _fin else [[0.11, 0.036, 0.02, 0.078], [0.07, 0.043, 0.09, 0.095], [0.028, 0.046, 0.157, 0.103]]:
		tige.append(coupe.call(q[0], float(q[1]) * g, float(q[2]) * g, float(q[3]) * g))
	T.nappe(tige, Matiere.CHAUSSURE, [pi, 1.0], func(j: int, _i: int, _p: Vector3) -> float: return 0.7 if j == 0 else 1.0)
	if _fin:
		for i in 4:
			var u := i / 3.0
			var z := lerpf(0.055, 0.105, u) * g + 0.02
			var y := lerpf(0.094, 0.0665, u)
			T.fil([Vector3(x - 0.02, y - 0.006, z), Vector3(x - 0.008, y + 0.002, z), Vector3(x + 0.008, y + 0.002, z), Vector3(x + 0.02, y - 0.006, z)], [0.0022, 0.0026, 0.0026, 0.0022], 5, Matiere.SEMELLE, [pi, 1.0], 0.9)
