class_name CompartimentMoteur
extends RefCounted
## Le compartiment moteur en détail, selon le vrai moteur du modèle : en ligne, en V ou à plat, en travers ou en long, diesel sous son
## cache ou essence avec ses bobines, turbo ou non, courroie ou chaîne, électrique. Construit à la demande (capot ouvert, voiture levée)
## autour des repères de HabitacleVoiture.baie, qu'il ne déplace jamais : les gestes et les noms de pièces restent où ils sont.
##
##   CompartimentMoteur.construire(modele.baie_params) → {"fixe": GeoVoiture, "pieces": {id de pièce: GeoVoiture}}   sans ressource : fil de travail
##
## Un seul maillage et un seul matériau (MateriauxVoiture.baie) : la matière est dans l'alpha de la couleur du sommet. Une pièce que
## l'atelier démonte est retirée du maillage (Carrosserie.montrer_piece_baie).

const PLAST := 1.0                 ## plastique mat
const ALU := 0.8                   ## fonderie d'aluminium
const ACIER := 0.6                 ## acier, inox, chromes
const LISSE := 0.4                 ## plastique lisse, peinture
const CAOUT := 0.2                 ## caoutchouc, mousse

const NOIR := Color(0.115, 0.118, 0.126, PLAST)
const GRIS := Color(0.23, 0.236, 0.248, PLAST)
const FOND := Color(0.17, 0.174, 0.183, PLAST)
const CACHE := Color(0.14, 0.144, 0.154, LISSE)
const GOMME := Color(0.095, 0.095, 0.1, CAOUT)
const MOUSSE := Color(0.215, 0.213, 0.21, CAOUT)
const FONTE_ALU := Color(0.56, 0.57, 0.59, ALU)
const FONTE_ALU_2 := Color(0.45, 0.46, 0.48, ALU)
const FONTE := Color(0.27, 0.255, 0.245, PLAST)
const INOX := Color(0.7, 0.71, 0.73, ACIER)
const VIS := Color(0.62, 0.62, 0.6, ACIER)
const ROUILLE := Color(0.36, 0.25, 0.18, PLAST)
const JAUNE := Color(0.93, 0.7, 0.1, LISSE)
const ORANGE := Color(0.95, 0.42, 0.05, LISSE)
const ROUGE := Color(0.7, 0.09, 0.07, LISSE)
const BLEU := Color(0.13, 0.35, 0.75, LISSE)
const BOCAL := Color(0.86, 0.86, 0.79, LISSE)

var _fixe := GeoVoiture.new()
var _pieces := {}
var m: Dictionary                  ## mesures de la baie (HabitacleVoiture.baie)
var A: Dictionary                  ## repères
var U := 0.6                       ## longueur du bloc, le long du vilebrequin
var V := 0.45                      ## largeur du bloc
var T := 0.8                       ## dessus du bloc
var bas := 0.35                    ## dessous du bloc
var axe := Vector3.ZERO            ## centre du bloc
var trans := true
var sz := 1.0                      ## vers le pare-chocs : +1 à l'avant, −1 à l'arrière
var n := 4
var diesel := false
var suralim := false
var sport := false


static func construire(params: Dictionary) -> Dictionary:
	var c := CompartimentMoteur.new()
	c.m = params
	c._tout()
	if params.front:
		(params.S as FormeCaisse).rentrer_sous_le_nez(c._fixe)
		for k: String in c._pieces:
			(params.S as FormeCaisse).rentrer_sous_le_nez(c._pieces[k])
	return {"fixe": c._fixe, "pieces": c._pieces}


## Maillage affiché : le fixe et les pièces en place.
static func assembler(d: Dictionary, absentes: Dictionary) -> GeoVoiture:
	var g: GeoVoiture = (d.fixe as GeoVoiture).copie()
	for k: String in d.pieces:
		if not absentes.has(k):
			g.ajouter(d.pieces[k])
	return g


## Une pièce seule, centrée sur `o` (repère du modèle) : celle que les gestes déposent et posent. Usée : ternie et salie.
static func piece(d: Dictionary, id: String, o: Vector3, usee: bool) -> GeoVoiture:
	var g: GeoVoiture = (d.pieces[id] as GeoVoiture).copie().tf(-o)
	if usee:
		for j in g.c.size():
			var c := g.c[j]
			g.c[j] = Color(c.lerp(Color(0.3, 0.25, 0.19), 0.42 + 0.14 * sin(g.p[j].x * 90.0) * sin(g.p[j].z * 70.0)), PLAST if is_equal_approx(c.a, LISSE) else c.a)
	return g


# ═══════════ Outils de dessin ═══════════

func _g(id: String) -> GeoVoiture:
	if id == "":
		return _fixe
	if not _pieces.has(id):
		_pieces[id] = GeoVoiture.new()
	return _pieces[id]


func _met(id: String, g: GeoVoiture, col: Color) -> void:
	_g(id).ajouter(g.colorer(col))


## Boîte aux arêtes adoucies : les normales restent celles des faces, les arêtes prennent la lumière.
static func adoucie(w: float, h: float, d: float, r: float) -> GeoVoiture:
	var g := GeoVoiture.new()
	var e := Vector3(w, h, d) * 0.5
	r = minf(r, minf(e.x, minf(e.y, e.z)) * 0.9)
	var i := func(ax: int, sx: int, sy: int, s: int) -> int: return ax * 8 + (sx + 1) / 2 * 4 + (sy + 1) / 2 * 2 + (s + 1) / 2
	for ax in 3:
		for sx: int in [-1, 1]:
			for sy: int in [-1, 1]:
				for s: int in [-1, 1]:
					var p := Vector3(sx * (e.x - r), sy * (e.y - r), s * (e.z - r))
					var nn := Vector3.ZERO
					nn[ax] = [sx, sy, s][ax]
					g.p.append(p + nn * r)
					g.n.append(nn)
	var quad := func(a: int, b: int, c: int, d2: int) -> void:
		for t: Array in [[a, b, c], [a, c, d2]]:
			var q0 := g.p[t[0]]
			var q1 := g.p[t[1]]
			var q2 := g.p[t[2]]
			if (q1 - q0).cross(q2 - q0).dot(q0 + q1 + q2) < 0.0:
				g.i.append_array([t[0], t[2], t[1]])
			else:
				g.i.append_array(t)
	for s: int in [-1, 1]:
		quad.call(i.call(0, s, -1, -1), i.call(0, s, 1, -1), i.call(0, s, 1, 1), i.call(0, s, -1, 1))
		quad.call(i.call(1, -1, s, -1), i.call(1, 1, s, -1), i.call(1, 1, s, 1), i.call(1, -1, s, 1))
		quad.call(i.call(2, -1, -1, s), i.call(2, 1, -1, s), i.call(2, 1, 1, s), i.call(2, -1, 1, s))
		for q: int in [-1, 1]:
			quad.call(i.call(0, s, q, -1), i.call(1, s, q, -1), i.call(1, s, q, 1), i.call(0, s, q, 1))
			quad.call(i.call(0, s, -1, q), i.call(2, s, -1, q), i.call(2, s, 1, q), i.call(0, s, 1, q))
			quad.call(i.call(1, -1, s, q), i.call(2, -1, s, q), i.call(2, 1, s, q), i.call(1, 1, s, q))
			for o: int in [-1, 1]:
				var t := [i.call(0, s, q, o), i.call(1, s, q, o), i.call(2, s, q, o)]
				if (g.p[t[1]] - g.p[t[0]]).cross(g.p[t[2]] - g.p[t[0]]).dot(g.p[t[0]]) < 0.0:
					t = [t[0], t[2], t[1]]
				g.i.append_array(t)
	return g


## Repère du moteur → voiture : u le long du vilebrequin (vers la distribution), v vers l'admission.
func _q(u: float, y: float, v: float) -> Vector3:
	return Vector3(axe.x + u, y, axe.z + v * sz) if trans else Vector3(axe.x + v, y, axe.z + u * sz)


func _dim(du: float, dy: float, dv: float) -> Vector3:
	return Vector3(du, dy, dv) if trans else Vector3(dv, dy, du)


func _axe(a: String) -> Vector3:
	match a:
		"u":
			return Vector3.RIGHT if trans else Vector3(0, 0, sz)
		"v":
			return Vector3(0, 0, sz) if trans else Vector3.RIGHT
	return Vector3.UP


## Bloc du moteur (repère u, y, v), arêtes adoucies de `r`.
func _bm(id: String, col: Color, du: float, dy: float, dv: float, u: float, y: float, v: float, r := 0.012) -> void:
	var d := _dim(du, dy, dv)
	_met(id, adoucie(d.x, d.y, d.z, r).tf(_q(u, y, v)), col)


## Bloc de la voiture.
func _b(id: String, col: Color, w: float, h: float, d: float, pos: Vector3, r := 0.008, rot := Vector3.ZERO) -> void:
	_met(id, adoucie(w, h, d, r).tf(pos, rot), col)


func _cy(id: String, col: Color, r: float, h: float, pos: Vector3, dir := Vector3.UP, seg := 14, r2 := -1.0) -> void:
	_met(id, GeoVoiture.cylindre(r if r2 < 0.0 else r2, r, h, seg).aligner(pos, dir), col)


## Tuyau, câble ou durite qui passe en souplesse par ces points.
func _tuyau(id: String, col: Color, r: float, pts: Array, cotes := 8, pas := 5) -> void:
	var l := PackedVector3Array()
	var k := pts.size()
	for i in k - 1:
		var p0: Vector3 = pts[maxi(0, i - 1)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(k - 1, i + 2)]
		for j in pas:
			l.append(p1.cubic_interpolate(p2, p0, p3, float(j) / pas))
	l.append(pts[k - 1])
	_met(id, GeoVoiture.tube(l, r, cotes), col)


## Collier de serrage autour d'un bout de durite.
func _collier(id: String, p: Vector3, dir: Vector3, r: float) -> void:
	_cy(id, INOX, r + 0.0035, 0.011, p, dir, 12)


func _vis(id: String, p: Vector3, dir := Vector3.UP, r := 0.0065) -> void:
	_cy(id, VIS, r, 0.008, p, dir, 6)


## Connecteur : petit boîtier et son fil jusqu'au faisceau.
func _prise(id: String, p: Vector3, vers: Vector3, col := NOIR) -> void:
	_b(id, col, 0.022, 0.016, 0.026, p, 0.003)
	var d := (vers - p).limit_length(0.13)        # le fil plonge vite dans le faisceau
	_tuyau(id, GOMME, 0.0032, [p, p + d * 0.35 + Vector3(0, 0.012, 0), p + d + Vector3(0, -0.035, 0)], 5, 4)


# ═══════════ Construction ═══════════

func _tout() -> void:
	A = m.ancres
	trans = m.trans
	sz = 1.0 if m.front else -1.0
	var e: Dictionary = m.eng
	n = int(e.get("n", 4))
	diesel = str(e.get("fuel", "")) == "diesel"
	suralim = str(e.get("asp", "")).contains("turbo")
	sport = str(m.cat) == "sport"
	_caisse()
	if m.ev:
		_electrique()
	else:
		U = m.bw if trans else m.bd
		V = m.bd if trans else m.bw
		T = m.yb + m.h / 2.0
		bas = m.yb - m.h / 2.0
		axe = Vector3(0.05, m.yb, m.zm)
		_bas_moteur()
		match str(e.get("lay", "I")):
			"V":
				_en_v()
			"F":
				_a_plat()
			_:
				_en_ligne()
		_accessoires()
		_boite_vitesses()
		_circuits()
	_batterie()
	_bocaux()
	_ajuster()


## Tout reste dans la baie : sous le capot fermé, entre tablier et traverse ; le fond s'assombrit, comme dans un vrai compartiment.
func _ajuster() -> void:
	var S: FormeCaisse = m.S
	var hauteurs := PackedFloat32Array()
	for k in 33:
		hauteurs.append(S.top(lerpf(m.lo, m.hi, k / 32.0)) - 0.03)
	var clair: float = m.plafond - 0.06
	var sombre: float = m.fond - 0.1
	for g: GeoVoiture in [_fixe] + _pieces.values():
		for j in g.p.size():
			var p := g.p[j]
			p.z = clampf(p.z, m.lo + 0.005, m.hi - 0.005)
			p.y = minf(p.y, hauteurs[clampi(roundi((p.z - m.lo) / (m.hi - m.lo) * 32.0), 0, 32)])
			g.p[j] = p
			var f := 0.6 + 0.4 * smoothstep(sombre, clair, p.y)
			var c := g.c[j]
			g.c[j] = Color(c.r * f, c.g * f, c.b * f, c.a)


# ═══════════ Caisse : tablier, passages de roue, traverse ═══════════

func _large(z: float) -> float:
	var S: FormeCaisse = m.S
	return S.hw * S.end_f(z).x


func _caisse() -> void:
	var S: FormeCaisse = m.S
	var lo: float = m.lo
	var hi: float = m.hi
	var fond: float = m.fond
	var zb := (lo + hi) * 0.5
	# plancher : deux bandes de côté (le dessous du moteur reste dégagé)
	for s: float in [-1.0, 1.0]:
		var w := 0.2
		_b("", FOND, w, 0.02, hi - lo - 0.04, Vector3(s * (0.72 * _large(zb) - w * 0.5 + 0.02), fond - 0.05, zb), 0.004)
	# passages de roue : panneau galbé, nervuré, avec la tourelle de suspension
	for s: float in [-1.0, 1.0]:
		var pan := GeoVoiture.nappe(14, 8, func(a: float, b: float) -> Vector3:
			var z := lerpf(lo + 0.01, hi - 0.01, a)
			var bosse := 0.075 * exp(-pow((z - S.afz if m.front else z - S.arz) / 0.2, 2.0)) * smoothstep(0.0, 0.5, b)
			var h := lerpf(fond - 0.06, S.top(z) - 0.045, b)
			return Vector3(s * (0.735 * _large(z) - bosse - 0.02 * (1.0 - b)), h, z), Vector3(-s, 0, 0))
		_met("", pan, Color(0.27, 0.277, 0.29, LISSE))
		var zt := clampf(S.afz if m.front else S.arz, lo + 0.14, hi - 0.14)
		var xt := s * (0.735 * _large(zt) - 0.085)
		var yt: float = S.top(zt) - 0.085
		_cy("", Color(0.3, 0.306, 0.32, LISSE), 0.085, 0.09, Vector3(xt, yt - 0.05, zt), Vector3.UP, 20, 0.07)
		_cy("", GOMME, 0.036, 0.016, Vector3(xt, yt + 0.002, zt), Vector3.UP, 16)
		_cy("", VIS, 0.012, 0.026, Vector3(xt, yt + 0.008, zt), Vector3.UP, 6)
		for k in 3:
			_vis("", Vector3(xt, yt, zt) + Vector3(sin(k * TAU / 3.0), 0, cos(k * TAU / 3.0)) * 0.054, Vector3.UP, 0.008)
		# joint et rebord de l'aile
		var bord := []
		for k in 7:
			var z := lerpf(lo + 0.03, hi - 0.03, k / 6.0)
			bord.append(Vector3(s * 0.66 * _large(z), S.top(z) - 0.052, z))
		_tuyau("", GOMME, 0.009, bord, 6, 3)
	# tablier : tôle, isolant matelassé, joint, auvent
	var lt := 1.42 * _large(lo + 0.03)
	var ht: float = S.top(lo) - fond
	var zt0 := lo if m.front else hi
	var dt := 1.0 if m.front else -1.0
	_b("", FOND, lt, ht, 0.02, Vector3(0, fond + ht * 0.5 - 0.06, zt0 + dt * 0.014), 0.004)
	for k in 4:
		_b("", MOUSSE, lt * 0.235, ht * 0.66, 0.026, Vector3((k - 1.5) * lt * 0.243, fond + ht * 0.46, zt0 + dt * 0.03), 0.012)
	if m.front:
		_b("", NOIR, lt, 0.022, 0.07, Vector3(0, S.top(lo + 0.05) - 0.055, lo + 0.045), 0.008)
		for k in 14:
			_b("", GRIS, lt * 0.05, 0.004, 0.048, Vector3((k - 6.5) * lt * 0.07, S.top(lo + 0.05) - 0.043, lo + 0.045), 0.001)
		# traverse avant, serrure, butées
		var y1 := S.top(hi) - 0.07
		_b("", NOIR, 1.36 * _large(hi - 0.04), 0.035, 0.06, Vector3(0, y1, hi - 0.04), 0.01)
		_b("", INOX, 0.075, 0.02, 0.03, Vector3(0, y1 + 0.02, hi - 0.05), 0.004)
		_cy("", ACIER_NOIR, 0.006, 0.05, Vector3(0, y1 + 0.03, hi - 0.05), Vector3.RIGHT, 8)
		for s: float in [-1.0, 1.0]:
			_cy("", GOMME, 0.012, 0.024, Vector3(s * 0.42 * _large(hi), y1 + 0.025, hi - 0.045), Vector3.UP, 10)
		_radiateur(hi)


const ACIER_NOIR := Color(0.12, 0.12, 0.125, ACIER)


func _radiateur(hi: float) -> void:
	var r: Vector3 = A.radiator
	var hr: float = m.h_rad
	var l: float = m.largeur * 0.7
	_b("", NOIR, l + 0.03, hr + 0.02, 0.012, Vector3(0, r.y, hi - 0.034), 0.004)
	_b("radiateur", Color(0.3, 0.31, 0.33, ALU), l * 0.94, hr * 0.86, 0.026, r, 0.003)
	for k in 15:
		_b("radiateur", Color(0.17, 0.175, 0.185, ALU), 0.004, hr * 0.84, 0.03, r + Vector3((k - 7) * l * 0.062, 0, 0), 0.001)
	for s: float in [-1.0, 1.0]:
		_b("radiateur", NOIR, 0.045, hr * 0.95, 0.045, r + Vector3(s * l * 0.49, 0, 0), 0.01)
	if m.ev:
		return
	# buse et motoventilateur
	var f: Vector3 = A.fan
	var rf := minf(0.15, hr * 0.42)
	var cf := Vector3(f.x, r.y, r.z - 0.03)
	_b("", NOIR, l * 0.9, 0.03, 0.02, Vector3(0, r.y + hr * 0.45, r.z - 0.024), 0.006)
	_met("ventilateur", GeoVoiture.tore(rf, 0.01, 6, 28).tf(cf), NOIR)
	_cy("ventilateur", GRIS, 0.045, 0.045, cf + Vector3(0, 0, -0.016), Vector3.BACK, 18)
	for k in 7:
		var a := k * TAU / 7.0
		_b("ventilateur", Color(0.1, 0.1, 0.108, LISSE), rf * 0.74, 0.042, 0.005, cf + Vector3(cos(a), sin(a), 0) * rf * 0.58, 0.002, Vector3(0.35 * cos(a), 0.35 * sin(a), a))


# ═══════════ Moteur ═══════════

func _alu_bloc() -> Color:
	return FONTE if str((m.eng as Dictionary).get("blk", "")) == "iron" else FONTE_ALU_2


## Bloc, carter d'huile, nervures, bouchons de dessablage, poulie de vilebrequin.
func _bas_moteur() -> void:
	var h: float = m.h
	var bloc := _alu_bloc()
	_bm("", bloc, U * 0.95, h * 0.66, V * 0.7, 0, bas + h * 0.33, 0, 0.02)
	for s: float in [-1.0, 1.0]:
		var nr := maxi(3, n if trans else n + 1)
		for k in nr:
			_bm("", bloc.darkened(0.12), 0.012, h * 0.5, 0.03, (float(k) / (nr - 1) - 0.5) * U * 0.86, bas + h * 0.3, s * V * 0.355, 0.004)
		_bm("", bloc.lightened(0.05), U * 0.9, 0.022, 0.035, 0, bas + h * 0.12, s * V * 0.35, 0.006)
		for k in maxi(2, n / 2):
			_cy("", INOX, 0.022, 0.012, _q((float(k) + 0.5) / maxi(2, n / 2) * U * 0.8 - U * 0.4, bas + h * 0.42, s * V * 0.36), _axe("v"), 14)
	# carter d'huile, vis de pourtour
	var y0: float = m.S.gc + 0.13
	_bm("", Color(0.2, 0.205, 0.215, LISSE) if not suralim else FONTE_ALU_2, U * 0.8, 0.1, V * 0.72, 0, y0, 0, 0.028)
	_bm("", bloc, U * 0.86, 0.016, V * 0.78, 0, y0 + 0.055, 0, 0.004)
	for s: float in [-1.0, 1.0]:
		for k in 6:
			_vis("", _q((k - 2.5) * U * 0.155, y0 + 0.044, s * V * 0.375), Vector3.DOWN, 0.006)
	# distribution
	var td: Vector3 = A.timing
	var dt := _dim(0.034, (T - bas) * 0.86, V * 0.66)
	var pt := _q(U * 0.5 + 0.004, (T + bas) * 0.5 + 0.02, 0)
	var chaine := str((m.eng as Dictionary).get("timing", "")).begins_with("cha")
	_met("courroie_dist", adoucie(dt.x, dt.y, dt.z, 0.014).tf(pt), FONTE_ALU if chaine else NOIR)
	for s: float in [-1.0, 1.0]:
		for k in 4:
			_vis("courroie_dist", _q(U * 0.5 + 0.022, lerpf(bas + 0.04, T - 0.03, k / 3.0) + 0.015, s * V * 0.3), _axe("u"))
	if not chaine:
		_b("courroie_dist", Color(0.1, 0.103, 0.11, LISSE), _dim(0.01, 0.09, 0.12).x, 0.09, _dim(0.01, 0.09, 0.12).z, Vector3(pt.x, td.y, pt.z) + _axe("u") * 0.018, 0.004)


## Culasse et couvre-culasse d'une rangée. `v` : décalage, `incl` : inclinaison en radians.
func _culasse(v: float, lv: float, y: float, incl := 0.0) -> void:
	var rot := Basis(_axe("u"), incl)
	var c := _q(0, y, v)
	var met := func(id: String, col: Color, du: float, dy: float, dv: float, off: Vector3, r: float) -> void:
		var d := _dim(du, dy, dv)
		_met(id, adoucie(d.x, d.y, d.z, r).transformer(Transform3D(rot, c + rot * _dim_v(off))), col)
	met.call("", FONTE_ALU, U * 0.93, 0.11, lv, Vector3(0, -0.055, 0), 0.01)
	var noir := not sport and str((m.eng as Dictionary).get("vt", "")).begins_with("dohc")
	var col := (ROUGE.darkened(0.1) if m.rouge else Color(0.13, 0.135, 0.145, LISSE)) if sport else (Color(0.1, 0.104, 0.112, LISSE) if noir else FONTE_ALU)
	met.call("joint_cc", col, U * 0.9, 0.034, lv * 0.92, Vector3(0, 0.016, 0), 0.014)
	for s: float in [-1.0, 1.0]:      # les deux arbres à cames se devinent sous le couvercle
		met.call("joint_cc", col, U * 0.86, 0.026, lv * 0.3, Vector3(0, 0.038, s * lv * 0.27), 0.012)
		for k in 5:
			var p := c + rot * _dim_v(Vector3((k - 2) * U * 0.205, 0.004, s * lv * 0.485))
			_vis("joint_cc", p, rot * Vector3.UP, 0.0058)


## (u, y, v) sans l'origine.
func _dim_v(q: Vector3) -> Vector3:
	return _q(q.x, q.y, q.z) - _q(0, 0, 0)


## Bobines crayon (essence) ou bougies de préchauffage et leurs prises, au-dessus de chaque cylindre.
func _bobines(faisceau: float) -> void:
	for i in (A.coils as Array).size():
		var p: Vector3 = A.coils[i]
		if diesel:
			_cy("bougies", INOX, 0.006, 0.022, p + Vector3(0, -0.012, 0), Vector3.UP, 8)
			continue
		_cy("bougies", GOMME, 0.013, 0.03, p + Vector3(0, -0.02, 0), Vector3.UP, 10)
		_b("bougies", ROUGE if m.rouge and sport else NOIR, 0.036 if trans else 0.056, 0.02, 0.056 if trans else 0.036, p, 0.006)
		var d := _axe("v")
		_b("bougies", GRIS, 0.02, 0.014, 0.02, p + d * 0.034, 0.003)
		_vis("bougies", p - d * 0.018 + Vector3(0, 0.012, 0))
		_tuyau("bougies", GOMME, 0.0045, [p + d * 0.042, p + d * (faisceau - 0.02) + Vector3(0, 0.006, 0), p + d * faisceau], 5, 3)
	if not diesel and not (A.coils as Array).is_empty():
		var a: Vector3 = A.coils[0]
		var b: Vector3 = A.coils[-1]
		_tuyau("bougies", GOMME, 0.009, [a + _axe("v") * faisceau - _axe("u") * 0.05, (a + b) * 0.5 + _axe("v") * faisceau, b + _axe("v") * faisceau + _axe("u") * 0.04], 7, 4)


## Collecteur d'admission en plastique : répartiteur sous la boîte à air et un conduit par cylindre.
func _admission(v0: float, nc: int, y: float) -> void:
	var col := NOIR if not sport else FONTE_ALU
	_met("", GeoVoiture.cylindre(0.042, 0.042, U * 0.82, 16).aligner(_q(0, y, v0), _axe("u")), col)
	for k in nc:
		var u := (float(k) + 0.5) / nc * U * 0.76 - U * 0.38
		_tuyau("", col, 0.021, [_q(u, y - 0.02, v0 + 0.02), _q(u, y + 0.045, v0 + 0.025), _q(u, minf(T - 0.045, y + 0.11), v0 - 0.02), _q(u, T - 0.055, V * 0.34)], 9, 4)
	for k in nc + 1:
		_met("", GeoVoiture.cylindre(0.045, 0.045, 0.006, 16).aligner(_q((float(k) / nc - 0.5) * U * 0.8, y, v0), _axe("u")), col)
	# boîtier papillon, côté boîte de vitesses
	var p := _q(-U * 0.44, y, v0)
	_cy("", FONTE_ALU, 0.036, 0.05, p, _axe("u"), 16)
	_b("", NOIR, 0.045, 0.05, 0.04, p + Vector3(0, 0.04, 0), 0.006)


## Côté échappement : tubulures, écran thermique, turbo ou collecteur.
func _echappement(v0: float) -> void:
	var s := signf(v0)
	var y1 := T - 0.2
	var nc := clampi(n if str(m.eng.lay) == "I" else n / 2, 1, 5)
	for k in nc:
		var u := (float(k) + 0.5) / nc * U * 0.74 - U * 0.37
		_tuyau("", ROUILLE, 0.017, [_q(u, T - 0.075, s * V * 0.33), _q(u * 0.9, T - 0.09, v0), _q(u * 0.45, y1 + 0.02, v0 + s * 0.01), _q(0.0, y1 - 0.06, v0)], 8, 4)
	_bm("", Color(0.66, 0.67, 0.68, ACIER), U * 0.66, 0.1, 0.008, -U * 0.05, T - 0.1, v0 + s * 0.03, 0.003)
	for k in 5:
		_bm("", Color(0.58, 0.59, 0.6, ACIER), U * 0.6, 0.006, 0.012, -U * 0.05, T - 0.14 + k * 0.02, v0 + s * 0.031, 0.002)


func _turbo() -> void:
	var p: Vector3 = A.turbo
	var d := _axe("u")
	_met("turbo", GeoVoiture.tore(0.042, 0.02, 9, 20).transformer(Transform3D(Basis(Quaternion(Vector3.BACK, d)), p + d * 0.045)), FONTE_ALU)
	_cy("turbo", FONTE_ALU, 0.034, 0.05, p + d * 0.065, d, 16, 0.028)
	_cy("turbo", FONTE, 0.026, 0.05, p, d, 12)
	_met("turbo", GeoVoiture.tore(0.036, 0.021, 9, 20).transformer(Transform3D(Basis(Quaternion(Vector3.BACK, d)), p - d * 0.04)), ROUILLE)
	_cy("turbo", ROUILLE.darkened(0.2), 0.036, 0.03, p - d * 0.066, d, 16)
	_cy("turbo", INOX, 0.026, 0.035, p + d * 0.02 + Vector3(0, 0.055, 0) - _axe("v") * 0.02, d, 14)
	_tuyau("turbo", INOX, 0.003, [p + d * 0.0 + Vector3(0, 0.055, 0), p - d * 0.03 + Vector3(0, 0.03, 0)], 5, 3)


## Moteur en ligne : cache pour un diesel, bobines à nu pour un essence.
func _en_ligne() -> void:
	_culasse(0.0, V * 0.72, T)
	var va := V * 0.5 + 0.04
	_admission(va, n, T - 0.17)
	_echappement(-(V * 0.5 + 0.015))
	if diesel:
		_cache_moteur(U * 0.86, V * 0.64, T + 0.045, "joint_cc")
	_bobines(0.075)
	if suralim:
		_turbo()


## Cache en plastique : nervures, plaque neutre, plots (et rien qui ressemble à un logo).
func _cache_moteur(du: float, dv: float, y: float, id: String) -> void:
	_bm(id, CACHE, du, 0.03, dv, 0, y, 0, 0.013)
	_bm(id, CACHE.lightened(0.05), du * 0.94, 0.01, dv * 0.3, 0, y + 0.017, dv * 0.3, 0.005)
	for k in 7:
		_bm(id, CACHE.lightened(0.03), du * 0.9, 0.007, 0.008, 0, y + 0.016, -dv * 0.42 + k * dv * 0.075, 0.003)
	_bm(id, Color(0.42, 0.43, 0.45, LISSE), du * 0.34, 0.004, dv * 0.09, 0, y + 0.022, dv * 0.3, 0.0015)
	for su: float in [-1.0, 1.0]:
		for sv: float in [-1.0, 1.0]:
			_cy(id, GOMME, 0.011, 0.006, _q(su * du * 0.43, y + 0.015, sv * dv * 0.4), Vector3.UP, 10)


## Moteur en V : deux rangées, plénum au milieu et ses conduits, ou grand cache pour un diesel.
func _en_v() -> void:
	var nc := maxi(2, n / 2)
	for s: float in [-1.0, 1.0]:
		_culasse(s * V * 0.31, V * 0.34, T - 0.045, -s * (0.42 if trans else -0.42) * sz)
		_echappement(s * (V * 0.5 + 0.02))
	if diesel:
		_cache_moteur(U * 0.84, V * 0.6, T + 0.04, "")
	else:
		var col := FONTE_ALU if not sport else Color(0.1, 0.103, 0.11, LISSE)
		_bm("", col, U * 0.74, 0.055, V * 0.24, 0, T + 0.02, 0, 0.024)
		for s: float in [-1.0, 1.0]:
			for k in nc:
				var u := (float(k) + 0.5) / nc * U * 0.72 - U * 0.36
				_tuyau("", col.lightened(0.06), 0.02, [_q(u, T + 0.025, s * V * 0.1), _q(u, T + 0.03, s * V * 0.17), _q(u, T - 0.02, s * V * 0.235)], 9, 4)
		_cy("", FONTE_ALU, 0.042, 0.06, _q(U * 0.4, T + 0.015, 0), _axe("u"), 18)
	if not diesel:
		for s: float in [-1.0, 1.0]:       # les bobines sont sur les couvre-culasses
			for k in nc:
				var p := _q((float(k) + 0.5) / nc * U * 0.76 - U * 0.38, T + 0.0, s * V * 0.35)
				_b("bougies", NOIR, 0.06, 0.02, 0.034, p, 0.005)
				_tuyau("bougies", GOMME, 0.0045, [p, p + _axe("v") * s * 0.03 + Vector3(0, 0.012, 0), p + _axe("v") * s * 0.055 - Vector3(0, 0.02, 0)], 5, 3)
	else:
		_bobines(0.07)
	if suralim:
		_turbo()


## Moteur à plat : bas et large, couvre-culasses sur les côtés, admission par-dessus (deux ventilateurs sur un moteur arrière).
func _a_plat() -> void:
	var nc := maxi(2, n / 2)
	for s: float in [-1.0, 1.0]:
		_bm("", FONTE_ALU, U * 0.86, (T - bas) * 0.5, V * 0.2, 0, bas + (T - bas) * 0.42, s * V * 0.4, 0.016)
		_bm("joint_cc", NOIR, U * 0.8, (T - bas) * 0.42, 0.03, 0, bas + (T - bas) * 0.42, s * V * 0.505, 0.012)
		for k in nc:
			var u := (float(k) + 0.5) / nc * U * 0.74 - U * 0.37
			_tuyau("", FONTE_ALU, 0.021, [_q(u, T + 0.012, s * V * 0.1), _q(u, T + 0.02, s * V * 0.24), _q(u, T - 0.06, s * V * 0.36), _q(u, bas + (T - bas) * 0.64, s * V * 0.38)], 9, 4)
	_bm("", NOIR, U * 0.8, 0.06, V * 0.24, 0, T + 0.005, 0, 0.026)
	if not m.front and n == 6:
		for s: float in [-1.0, 1.0]:
			var c := _q(-U * 0.12, T + 0.045, s * V * 0.24)
			_met("", GeoVoiture.tore(0.1, 0.011, 6, 26).transformer(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c)), NOIR)
			_cy("", GRIS, 0.034, 0.02, c, Vector3.UP, 16)
			for k in 9:
				var a := k * TAU / 9.0
				_b("", Color(0.12, 0.123, 0.13, LISSE), 0.062, 0.004, 0.02, c + Vector3(cos(a), 0, sin(a)) * 0.064, 0.001, Vector3(0.4, -a, 0))
	_bobines(0.06)
	if suralim:
		_turbo()


## Ce qui entoure le moteur : courroie et poulies, alternateur, démarreur, pompe à eau, capteurs, boîte à air, jauge.
func _accessoires() -> void:
	var u := _axe("u")
	var faisceau := _q(-U * 0.5 - 0.02, T - 0.015, V * 0.28 if trans else -V * 0.3)
	# plan de la courroie
	var pl := U * 0.5 + 0.048
	var y0: float = m.yb
	var poulies := [[_q(pl, y0 - 0.08, 0.03), 0.062], [_q(pl, y0 + 0.12, -0.12), 0.042], [_q(pl, y0 + 0.02, 0.13), 0.03], [_q(pl, y0 + 0.14, 0.03), 0.026]]
	for k in poulies.size():
		var p: Vector3 = poulies[k][0]
		var r: float = poulies[k][1]
		var id := "pompe_eau" if k == 1 else ("alternateur" if k == 2 else ("courroie_acc" if k == 3 else ""))
		_cy(id, ACIER_NOIR if k != 3 else GRIS, r, 0.024, p, u, 22)
		_cy(id, INOX, r * 0.42, 0.03, p, u, 14)
		_vis(id, p + u * 0.016, u, 0.009)
	var pts := PackedVector2Array()
	for x: Array in poulies:
		var c: Vector3 = x[0]
		var w := (c.z if trans else c.x)
		for k in 16:
			var a := k * TAU / 16.0
			pts.append(Vector2(w, c.y) + Vector2(cos(a), sin(a)) * (float(x[1]) + 0.004))
	var env := Geometry2D.convex_hull(pts)
	var x0: float = (poulies[0][0] as Vector3).x if trans else (poulies[0][0] as Vector3).z
	for k in env.size() - 1:
		var a := env[k]
		var b := env[k + 1]
		var d := b - a
		if d.length() < 0.001:
			continue
		var c := (a + b) * 0.5
		if trans:
			_met("courroie_acc", GeoVoiture.boite(0.02, 0.004, d.length() + 0.002).transformer(Transform3D(Basis(Vector3.RIGHT, -atan2(d.y, d.x)), Vector3(x0, c.y, c.x))), GOMME)
		else:
			_met("courroie_acc", GeoVoiture.boite(d.length() + 0.002, 0.004, 0.02).transformer(Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x)), Vector3(c.x, c.y, x0))), GOMME)
	# alternateur : carcasse à ouïes, borne et câble
	var al: Vector3 = A.alternator
	_cy("alternateur", FONTE_ALU, 0.056, 0.075, al, u, 20)
	_cy("alternateur", FONTE_ALU_2, 0.05, 0.1, al, u, 20)
	for k in 10:
		var a := k * TAU / 10.0
		var d := (Vector3.UP * cos(a) + _axe("v") * sin(a))
		_met("alternateur", GeoVoiture.boite(0.016, 0.006, 0.05).aligner(al + d * 0.055, u), NOIR)
	_tuyau("alternateur", ROUGE.darkened(0.3), 0.006, [al - u * 0.05 + Vector3(0, 0.03, 0), al - u * 0.09 + Vector3(0, 0.045, 0), al - u * 0.13 + Vector3(0, -0.06, 0)], 6, 5)
	# démarreur : moteur, solénoïde, câble
	var de: Vector3 = A.starter
	_cy("demarreur", ACIER_NOIR, 0.036, 0.13, de, u, 16)
	_cy("demarreur", INOX, 0.02, 0.09, de + Vector3(0, 0.05, 0), u, 14)
	_cy("demarreur", FONTE_ALU, 0.04, 0.03, de - u * 0.07, u, 16)
	# pompe à eau, boîtier de thermostat, sonde
	var pe: Vector3 = A.wpump
	_cy("pompe_eau", FONTE_ALU, 0.05, 0.035, pe, u, 18)
	var th: Vector3 = A.thermo
	_cy("thermostat", FONTE_ALU, 0.034, 0.035, th + Vector3(0, -0.012, 0), Vector3.UP, 16)
	_cy("thermostat", FONTE_ALU, 0.018, 0.05, th + _axe("v") * 0.03, _axe("v"), 12)
	_vis("thermostat", th + Vector3(0.026, 0.008, 0))
	_vis("thermostat", th + Vector3(-0.026, 0.008, 0))
	_capteur("sonde_temp", A.ect, faisceau, Color(0.12, 0.4, 0.25, LISSE))
	_capteur("capteur_arbre", A.cmp, faisceau + u * U * 0.5, NOIR)
	_capteur("capteur_pmh", A.ckp, faisceau, GRIS)
	# vanne EGR et son tuyau
	var eg: Vector3 = A.egr
	_b("vanne_egr", FONTE_ALU, 0.06, 0.035, 0.045, eg + Vector3(0, -0.012, 0), 0.008)
	_cy("vanne_egr", NOIR, 0.021, 0.035, eg + Vector3(0, 0.018, 0), Vector3.UP, 14)
	if diesel:
		_tuyau("vanne_egr", INOX, 0.012, [eg - u * 0.03, eg - u * 0.09 + Vector3(0, -0.01, 0), eg - u * 0.12 + Vector3(0, -0.09, 0) - _axe("v") * 0.04], 8, 5)
		# filtre à gazole et ses tuyaux
		var fg: Vector3 = A.fuelFilter
		_cy("filtre_gazole", NOIR, 0.036, 0.075, fg + Vector3(0, -0.01, 0), Vector3.UP, 18)
		_cy("filtre_gazole", GRIS, 0.038, 0.014, fg + Vector3(0, 0.034, 0), Vector3.UP, 18)
		for s: float in [-1.0, 1.0]:
			_tuyau("filtre_gazole", GOMME, 0.006, [fg + Vector3(s * 0.016, 0.042, 0), fg + Vector3(s * 0.025, 0.075, 0), _q(-U * 0.3, T + 0.05, V * 0.3 + s * 0.012)], 6, 4)
	# rampe d'injection et injecteurs
	var ri: Vector3 = A.inj + (Vector3.ZERO if trans else _axe("v") * V * 0.24)
	if str(m.eng.lay) == "I":
		_met("injecteurs", GeoVoiture.cylindre(0.011, 0.011, U * 0.66, 10).aligner(ri + Vector3(0, 0.012, 0), u), INOX)
		for k in n:
			var c := ri + u * ((float(k) + 0.5) / n * U * 0.6 - U * 0.3)
			_cy("injecteurs", GRIS if not diesel else INOX, 0.009, 0.045, c - _axe("v") * 0.022 + Vector3(0, 0.0, 0), Vector3.UP, 8)
			_tuyau("injecteurs", INOX, 0.0032, [c + Vector3(0, 0.02, 0), c + Vector3(0, 0.036, 0) - _axe("v") * 0.012, c - _axe("v") * 0.022 + Vector3(0, 0.022, 0)], 5, 3)
	# jauge et bouchon : le tube de la jauge descend au bloc
	var ja: Vector3 = A.dipstick
	_tuyau("", INOX, 0.004, [ja, ja + Vector3(0, -0.08, 0), Vector3(lerpf(ja.x, axe.x, 0.3), bas + 0.1, lerpf(ja.z, axe.z, 0.35))], 6, 5)
	var hu: Vector3 = A.oilCap
	_cy("", NOIR, 0.034, 0.03, hu + Vector3(0, -0.022, 0), Vector3.UP, 16)
	_boite_a_air(faisceau)


func _capteur(id: String, p: Vector3, vers: Vector3, col: Color) -> void:
	_cy(id, INOX, 0.008, 0.03, p + Vector3(0, -0.008, 0), Vector3.UP, 6)
	_prise(id, p + Vector3(0, 0.014, 0), vers, col)


## Boîte à air, prise d'air au-dessus de la calandre, débitmètre et conduit vers le turbo ou le papillon.
func _boite_a_air(_f: Vector3) -> void:
	var p: Vector3 = A.airbox
	_b("", NOIR, 0.25, 0.1, 0.19, p, 0.016)
	_b("", GRIS, 0.262, 0.008, 0.202, p + Vector3(0, 0.046, 0), 0.003)
	_b("filtre_air", Color(0.085, 0.088, 0.095, PLAST), 0.246, 0.03, 0.186, p + Vector3(0, 0.064, 0), 0.013)
	for k in 6:
		_b("filtre_air", Color(0.1, 0.103, 0.11, PLAST), 0.2, 0.005, 0.008, p + Vector3(0, 0.081, (k - 2.5) * 0.024), 0.002)
	for q: Vector2 in [Vector2(-0.105, 0.097), Vector2(0.105, 0.097), Vector2(-0.105, -0.097), Vector2(0.105, -0.097)]:
		_b("filtre_air", INOX, 0.014, 0.032, 0.006, p + Vector3(q.x, 0.05, q.y), 0.002)
	var S: FormeCaisse = m.S
	if m.front:      # prise d'air
		_tuyau("", NOIR, 0.03, [p + Vector3(0.06, 0.0, 0.08), p + Vector3(0.07, 0.03, 0.13), Vector3(p.x + 0.07, minf(p.y + 0.06, S.top(m.hi) - 0.1), maxf(p.z + 0.14, m.hi - 0.09))], 10, 4)
	var ma: Vector3 = A.maf
	var d := Vector3.LEFT if trans else Vector3.BACK * sz
	_cy("debitmetre", NOIR, 0.034, 0.055, ma, d, 18)
	_b("debitmetre", GRIS, 0.028, 0.024, 0.028, ma + Vector3(0, 0.038, 0), 0.004)
	# conduit annelé, puis durite rigide
	var but: Vector3 = (A.turbo as Vector3) + _axe("u") * 0.09 if suralim else _q(-U * 0.47, T - 0.17, V * 0.5 + 0.04)
	var passe := [ma + d * 0.03, ma + d * 0.1 + Vector3(0, 0.012, 0)]
	if suralim and trans:
		passe.append(_q(-U * 0.5 - 0.035, T + 0.0, 0.0))
		passe.append(_q(-U * 0.36, T - 0.02, -V * 0.5 - 0.035))
	elif suralim:
		passe.append(_q(-U * 0.1, T + 0.02, V * 0.5 + 0.05))
	passe.append(but)
	_tuyau("", GOMME, 0.027, passe, 10, 6)
	_collier("", ma + d * 0.04, d, 0.029)
	for k in 5:
		_met("", GeoVoiture.tore(0.027, 0.0045, 5, 14).transformer(Transform3D(Basis(Quaternion(Vector3.BACK, d)), ma + d * (0.056 + k * 0.011) + Vector3(0, 0.003 + k * 0.001, 0))), GOMME)
	if suralim and m.front:      # retour de l'échangeur : gros tuyau noir vers le papillon
		var pa := _q(-U * 0.47, T - 0.17, V * 0.5 + 0.04)
		_tuyau("", NOIR, 0.027, [Vector3(-0.3, m.fond, m.hi - 0.1), Vector3(-0.3, m.fond + 0.12, m.hi - 0.12), pa - _axe("u") * 0.06, pa], 10, 5)
		_collier("", pa - _axe("u") * 0.02, _axe("u"), 0.029)


## Boîte de vitesses : cloche nervurée, carter, sélecteur et câbles (même place que la boîte des gestes).
func _boite_vitesses() -> void:
	var p: Vector3 = A.gearbox
	var u := _axe("u")
	var col := Color(0.5, 0.51, 0.53, ALU)
	_cy("boite", col, 0.15, 0.08, p + u * 0.115, u, 22, 0.165)
	for k in 10:
		var a := k * TAU / 10.0
		var d := Vector3.UP * cos(a) + _axe("v") * sin(a)
		_vis("boite", p + u * 0.155 + d * 0.15, u, 0.008)
		_met("boite", GeoVoiture.boite(0.008, 0.1, 0.02).aligner(p + u * 0.09 + d * 0.146, u), col.darkened(0.1))
	_bm_libre("boite", col, 0.24, 0.24, 0.27, p - u * 0.03, 0.045)
	for k in 5:
		_bm_libre("boite", col.darkened(0.08), 0.01, 0.255, 0.285, p + u * (0.06 - k * 0.045), 0.03)
	_cy("boite", col, 0.09, 0.05, p - u * 0.15 + Vector3(0, 0.01, 0), u, 18)
	var man := str(m.gb) == "man"
	var s := p + Vector3(0, 0.125, 0)
	if man:
		_cy("boite", col, 0.026, 0.05, s, Vector3.UP, 14)
		_met("boite", adoucie(0.09, 0.008, 0.022, 0.002).tf(s + Vector3(0, 0.03, 0)), ACIER_NOIR)
		for k in 2:
			_tuyau("boite", GOMME, 0.006, [s + Vector3(0.036 - k * 0.07, 0.034, 0), s + Vector3(0.05 - k * 0.07, 0.05, -0.08 * sz), Vector3(p.x * 0.4 + k * 0.03, m.fond + 0.2, (m.lo if m.front else m.hi) + 0.03 * sz)], 6, 5)
	else:
		_b("boite", NOIR, 0.13, 0.035, 0.12, s + Vector3(0, 0.008, 0), 0.008)
		_prise("boite", s + Vector3(0.05, 0.03, 0.0), s + Vector3(0.1, 0.0, -0.1 * sz), GRIS)


func _bm_libre(id: String, col: Color, du: float, dy: float, dv: float, p: Vector3, r: float) -> void:
	var d := _dim(du, dy, dv)
	_met(id, adoucie(d.x, d.y, d.z, r).tf(p), col)


## Durites, faisceaux, calculateur, climatisation, bloc ABS.
func _circuits() -> void:
	var th: Vector3 = A.thermo
	var rt: Vector3 = A.radTop
	var ch: Vector3 = A.coolHose
	var vx: Vector3 = A.coolant
	if m.front:
		var h1 := th + _axe("v") * 0.055
		var em := Vector3(rt.x, minf(rt.y, m.S.top(m.hi) - 0.13) - 0.03, m.hi - 0.075)
		var x1 := minf(h1.x - 0.02, axe.x - (0.0 if trans else V * 0.5 + 0.05))      # longe le moteur au lieu de passer dessus
		_tuyau("", GOMME, 0.018, [h1, Vector3(lerpf(h1.x, x1, 0.8), h1.y + 0.004, h1.z + 0.05), Vector3(x1, T - 0.03, lerpf(h1.z, em.z, 0.55)), Vector3(lerpf(x1, em.x, 0.6), em.y + 0.02, em.z - 0.07), em + Vector3(0, 0, 0.01)], 10, 6)
		_cy("", NOIR, 0.021, 0.05, em + Vector3(0, 0, 0.012), Vector3.BACK, 12)
		_collier("", em + Vector3(0, 0, -0.016), Vector3.BACK, 0.019)
	_tuyau("durite", GOMME, 0.016, [ch + Vector3(-0.13, -0.05, 0.02), ch + Vector3(-0.05, 0.0, 0.0), ch + Vector3(0.05, 0.0, 0.0), vx + Vector3(-0.03, -0.12, 0.05 * sz)], 9, 6)
	_collier("durite", ch + Vector3(-0.07, -0.01, 0.005), Vector3(1, 0.5, 0).normalized(), 0.017)
	# retour du chauffage : du vase au tablier
	var zc: float = (m.lo if m.front else m.hi) + 0.05 * sz
	_tuyau("", GOMME, 0.009, [vx + Vector3(-0.02, -0.04, -0.05 * sz), vx + Vector3(-0.03, -0.05, -0.12 * sz), Vector3(vx.x * 0.62, minf(vx.y, m.fond + 0.3) - 0.04, zc + 0.03 * sz), Vector3(vx.x * 0.5, m.fond + 0.24, zc)], 7, 6)
	# faisceau principal le long du tablier, puis vers le moteur
	var zt: float = (m.lo + 0.055) if m.front else (m.hi - 0.055)
	var lt := 0.6 * _large(zt)
	var yt: float = minf(m.S.top(zt) - 0.11, m.fond + 0.42)
	_tuyau("", GOMME, 0.014, [Vector3(-lt, yt - 0.05, zt + 0.02 * sz), Vector3(-lt * 0.4, yt, zt), Vector3(lt * 0.3, yt - 0.01, zt), Vector3(lt, yt - 0.06, zt + 0.02 * sz)], 8, 6)
	var bord := V * (0.4 if trans else 0.5)
	_tuyau("", GOMME, 0.009, [Vector3(-lt * 0.45, yt - 0.01, zt), Vector3(-lt * 0.43, yt - 0.09, zt + 0.05 * sz), _q(-U * 0.5 - 0.02, T - 0.015, -bord * 0.6), _q(-U * 0.5 - 0.02, T - 0.02, bord * 0.7) if trans else _q(-U * 0.3, T - 0.02, -bord - 0.015), _q(-U * 0.36, T - 0.01, bord) if trans else _q(U * 0.2, T - 0.03, -bord - 0.015)], 7, 6)
	for k in 4:
		_cy("", GRIS, 0.016, 0.008, Vector3(lerpf(-lt * 0.8, lt * 0.8, k / 3.0), yt - 0.02, zt), Vector3.RIGHT, 10)
	# climatisation : deux tubes d'aluminium et leurs bouchons de service
	if m.front:
		var xa := 0.56 * _large(m.lo + 0.2)
		_tuyau("", Color(0.68, 0.69, 0.71, ACIER), 0.008, [Vector3(xa * 0.55, yt - 0.04, zt), Vector3(xa * 0.9, yt - 0.02, zt + 0.1), Vector3(xa, yt - 0.06, zt + 0.3), Vector3(xa * 0.95, m.fond + 0.1, m.hi - 0.1)], 8, 6)
		_tuyau("", Color(0.68, 0.69, 0.71, ACIER), 0.011, [Vector3(xa * 0.62, yt - 0.06, zt), Vector3(xa * 0.86, yt - 0.05, zt + 0.12), Vector3(xa * 0.92, yt - 0.12, zt + 0.3), Vector3(xa * 0.7, m.fond + 0.06, zt + 0.36)], 8, 6)
		_cy("", NOIR, 0.011, 0.022, Vector3(xa * 0.93, yt - 0.01, zt + 0.12), Vector3.UP, 10)
	_abs(zt)


## Bloc ABS et ses six tubes de frein.
func _abs(zt: float) -> void:
	var x := -0.5 * _large(zt)
	var p := Vector3(x, m.fond + 0.2, zt + 0.07 * sz)
	_b("", FONTE_ALU, 0.07, 0.07, 0.07, p, 0.006)
	_b("", NOIR, 0.08, 0.075, 0.035, p + Vector3(0, 0, 0.05 * sz), 0.006)
	for k in 6:
		var q := p + Vector3((k % 3 - 1) * 0.02, 0.036, (k / 3) * 0.024 - 0.012)
		_cy("", INOX, 0.006, 0.012, q, Vector3.UP, 6)
		_tuyau("", INOX, 0.0028, [q, q + Vector3(0, 0.045 + k * 0.004, 0), q + Vector3(0.05, 0.055 + k * 0.004, -0.03 * sz), Vector3(x + 0.3 + k * 0.012, p.y + 0.1 + k * 0.006, zt - 0.02 * sz)], 4, 5)


# ═══════════ Électrique ═══════════

## Onduleur nervuré, moteur et réducteur dessous, câbles haute tension orange, chargeur, pompe à chaleur.
func _electrique() -> void:
	var zb: float = (m.lo + m.hi) * 0.5
	var y: float = m.fond + 0.18
	axe = Vector3(0, y, zb)
	trans = true
	_b("", FONTE_ALU, 0.6, 0.2, 0.4, Vector3(0, y + 0.05, zb), 0.02)
	_b("", Color(0.5, 0.51, 0.53, ALU), 0.56, 0.02, 0.36, Vector3(0, y + 0.155, zb), 0.008)
	for k in 13:
		_b("", FONTE_ALU, 0.012, 0.016, 0.3, Vector3((k - 6) * 0.038, y + 0.172, zb), 0.003)
	_b("", Color(0.75, 0.6, 0.08, LISSE), 0.07, 0.002, 0.045, Vector3(-0.2, y + 0.1815, zb + 0.13), 0.0008)     # étiquette « haute tension »
	for sx: float in [-1.0, 1.0]:
		for k in 4:
			_vis("", Vector3(sx * 0.272, y + 0.168, zb + (k - 1.5) * 0.1))
	_cy("", FONTE_ALU_2, 0.14, 0.34, Vector3(0.05, m.S.gc + 0.2, zb), Vector3.RIGHT, 26)
	for k in 8:
		_cy("", FONTE_ALU, 0.147, 0.008, Vector3(-0.08 + k * 0.038, m.S.gc + 0.2, zb), Vector3.RIGHT, 26)
	_b("", FONTE_ALU_2, 0.2, 0.26, 0.3, Vector3(-0.23, m.S.gc + 0.21, zb), 0.05)
	for k in 3:
		var p := Vector3(0.3, y + 0.07, zb - 0.09 + k * 0.07)
		_cy("", ORANGE, 0.019, 0.03, p, Vector3.RIGHT, 14)
		_tuyau("", ORANGE, 0.0125, [p, p + Vector3(0.07, 0.0, 0), p + Vector3(0.09, -0.08, -0.03), Vector3(0.26, m.S.gc + 0.24, zb - 0.1 + k * 0.05)], 9, 7)
	_tuyau("", ORANGE, 0.014, [Vector3(-0.1, y + 0.08, zb - 0.2), Vector3(-0.1, y + 0.08, zb - 0.27), Vector3(0.05, m.fond + 0.1, m.lo + 0.05), Vector3(0.06, m.fond - 0.02, m.lo + 0.04)], 9, 7)
	# chargeur embarqué et prise, pompe de circuit d'eau
	_b("", Color(0.6, 0.61, 0.63, ALU), 0.2, 0.09, 0.24, Vector3(0.4, m.fond + 0.09, zb - 0.02), 0.014)
	_cy("", NOIR, 0.03, 0.08, Vector3(0.12, m.fond + 0.06, zb + 0.26), Vector3.RIGHT, 16)
	var vx: Vector3 = A.coolant
	_tuyau("", GOMME, 0.012, [vx + Vector3(-0.03, -0.12, 0.03), Vector3(0.36, m.fond + 0.16, zb + 0.24), Vector3(0.17, m.fond + 0.07, zb + 0.26)], 8, 7)
	_tuyau("", GOMME, 0.012, [Vector3(0.06, m.fond + 0.08, zb + 0.26), Vector3(-0.15, m.fond + 0.16, zb + 0.25), Vector3(-0.24, y + 0.0, zb + 0.2)], 8, 7)
	var zt: float = m.lo + 0.055
	var lt := 0.6 * _large(zt)
	var yt: float = m.S.top(zt) - 0.11
	_tuyau("", GOMME, 0.014, [Vector3(-lt, yt - 0.05, zt + 0.02), Vector3(-lt * 0.4, yt, zt), Vector3(lt * 0.3, yt - 0.01, zt), Vector3(lt, yt - 0.06, zt + 0.02)], 8, 6)
	_tuyau("", GOMME, 0.01, [Vector3(-lt * 0.4, yt, zt), Vector3(-0.25, y + 0.2, zb - 0.2), Vector3(-0.2, y + 0.12, zb - 0.19)], 7, 7)
	_abs(zt)


# ═══════════ Batterie, bocaux ═══════════

func _batterie() -> void:
	var p := (A.battery as Vector3) + Vector3(0, -0.11, 0)
	_b("", NOIR, 0.27, 0.05, 0.2, p + Vector3(0, -0.09, 0), 0.01)          # bac
	_b("batterie", Color(0.1, 0.105, 0.115, LISSE), 0.24, 0.17, 0.17, p + Vector3(0, -0.012, 0), 0.007)
	_b("batterie", Color(0.16, 0.165, 0.175, LISSE), 0.243, 0.024, 0.173, p + Vector3(0, 0.085, 0), 0.006)
	_b("batterie", Color(0.78, 0.79, 0.77, LISSE), 0.13, 0.002, 0.07, p + Vector3(0, 0.0975, 0.035), 0.0008)
	_b("batterie", BLEU, 0.13, 0.0024, 0.018, p + Vector3(0, 0.0978, 0.058), 0.0008)
	for k in 6:
		_cy("batterie", NOIR, 0.009, 0.004, p + Vector3((k - 2.5) * 0.034, 0.098, -0.008), Vector3.UP, 10)
	for s: float in [-1.0, 1.0]:
		var b := p + Vector3(s * 0.085, 0.104, -0.05)
		_cy("batterie", Color(0.6, 0.61, 0.62, ACIER), 0.0095, 0.02, b, Vector3.UP, 12)
		_b("batterie_cables", ROUGE if s > 0.0 else NOIR, 0.036, 0.016, 0.042, b + Vector3(0, 0.004, 0), 0.005)
		var c := b + Vector3(s * 0.01, 0.006, -0.02)
		_tuyau("batterie_cables", ROUGE.darkened(0.15) if s > 0.0 else GOMME, 0.0075, [c, c + Vector3(s * 0.03, 0.012, -0.05), c + Vector3(s * 0.05, -0.07, -0.08)], 7, 5)
	_b("batterie_cables", ACIER_NOIR, 0.018, 0.01, 0.19, p + Vector3(0, 0.1, 0.0), 0.003)
	# boîte à fusibles, contre la batterie, vers le tablier
	var f := Vector3(p.x - 0.01, minf(p.y + 0.02, m.plafond - 0.08), p.z - 0.19 * sz)
	if absf(f.z - (m.lo if m.front else m.hi)) > 0.13:
		_b("", NOIR, 0.17, 0.1, 0.13, f, 0.01)
		_b("", GRIS, 0.176, 0.02, 0.136, f + Vector3(0, 0.05, 0), 0.008)
		for k in 3:
			_b("", GRIS.lightened(0.05), 0.12, 0.004, 0.02, f + Vector3(0, 0.061, (k - 1) * 0.034), 0.0015)


func _bocaux() -> void:
	# vase d'expansion : bocal galbé, liquide rose, repères, bouchon noir
	var v: Vector3 = (A.coolant as Vector3) + Vector3(0, -0.08, 0)
	_b("", Color(0.82, 0.38, 0.48, LISSE), 0.135, 0.075, 0.125, v + Vector3(0, -0.035, 0), 0.03)
	_b("", BOCAL, 0.138, 0.075, 0.128, v + Vector3(0, 0.03, 0), 0.034)
	_b("", Color(0.6, 0.6, 0.55, LISSE), 0.141, 0.004, 0.09, v + Vector3(0, -0.002, 0), 0.0015)
	_cy("", NOIR, 0.027, 0.022, v + Vector3(0, 0.074, 0), Vector3.UP, 18)
	for k in 8:
		_met("", GeoVoiture.boite(0.005, 0.02, 0.005).tf(v + Vector3(0, 0.075, 0) + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * 0.027), GRIS)
	# lave-glace : goulotte et bouchon bleu
	var w: Vector3 = (A.washer as Vector3) + Vector3(0, -0.08, 0)
	_b("", BOCAL.darkened(0.08), 0.11, 0.1, 0.12, w + Vector3(0, -0.04, 0), 0.026)
	_cy("", BOCAL, 0.022, 0.07, w + Vector3(0, 0.03, 0), Vector3.UP, 14)
	_cy("", BLEU, 0.031, 0.016, w + Vector3(0, 0.07, 0), Vector3.UP, 18)
	# maître-cylindre, servofrein et bocal de liquide de frein
	var f: Vector3 = A.brakeFluid
	_b("", Color(0.88, 0.8, 0.55, LISSE), 0.075, 0.05, 0.06, f + Vector3(0, -0.05, 0), 0.014)
	_cy("", NOIR, 0.021, 0.018, f + Vector3(0, -0.018, 0), Vector3.UP, 16)
	if m.front:
		_cy("", FONTE_ALU, 0.02, 0.1, f + Vector3(0, -0.09, 0.0), Vector3.BACK, 14)
		_cy("", ACIER_NOIR, 0.095, 0.05, Vector3(f.x, f.y - 0.1, m.lo + 0.045), Vector3.BACK, 26, 0.08)
