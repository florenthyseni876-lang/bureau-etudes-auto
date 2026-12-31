class_name CarrosseriesVille
extends RefCounted
## Carrosseries simplifiées des voitures de la ville (portage de js/53c, MWVC) : une caisse basse construite par tranches
## le long de la voiture et un habitacle plus étroit en haut, des pare-chocs, des rétroviseurs, des phares et des feux.
## Un seul maillage par modèle (pour un MultiMesh) ; chaque sommet porte sa couleur et, dans l'alpha, son rôle :
## 1 = peinture (couleur de l'instance), 0,75 = vitre, 0,5 = feu arrière, 0,25 = phare, 0 = parties sombres.

const GARDE_AU_SOL := 0.2
const PROFILS := {
	"hatch": {"nose": 0.50, "cowl": 0.60, "zCowl": 0.70, "zRoofF": 0.56, "zRoofR": 0.20, "zRear": 0.04, "rearY": 0.74, "tailY": 0.70},
	"mini": {"nose": 0.52, "cowl": 0.60, "zCowl": 0.72, "zRoofF": 0.58, "zRoofR": 0.18, "zRear": 0.04, "rearY": 0.78, "tailY": 0.72},
	"sedan": {"nose": 0.48, "cowl": 0.58, "zCowl": 0.68, "zRoofF": 0.55, "zRoofR": 0.32, "zRear": 0.20, "rearY": 0.62, "tailY": 0.62},
	"wagon": {"nose": 0.50, "cowl": 0.60, "zCowl": 0.70, "zRoofF": 0.56, "zRoofR": 0.08, "zRear": 0.03, "rearY": 0.80, "tailY": 0.78},
	"suv": {"nose": 0.56, "cowl": 0.64, "zCowl": 0.72, "zRoofF": 0.58, "zRoofR": 0.12, "zRear": 0.03, "rearY": 0.86, "tailY": 0.84},
	"coupe": {"nose": 0.50, "cowl": 0.56, "zCowl": 0.62, "zRoofF": 0.50, "zRoofR": 0.30, "zRear": 0.12, "rearY": 0.60, "tailY": 0.62},
	"mid": {"nose": 0.44, "cowl": 0.52, "zCowl": 0.62, "zRoofF": 0.50, "zRoofR": 0.36, "zRear": 0.14, "rearY": 0.62, "tailY": 0.60},
	"rear": {"nose": 0.54, "cowl": 0.60, "zCowl": 0.66, "zRoofF": 0.52, "zRoofR": 0.26, "zRear": 0.05, "rearY": 0.68, "tailY": 0.66},
	"van": {"nose": 0.50, "cowl": 0.60, "zCowl": 0.82, "zRoofF": 0.72, "zRoofR": 0.64, "zRear": 0.64, "rearY": 1.0, "tailY": 1.0, "cargo": 0.64},
}
const VITRE := Color(0.025, 0.05, 0.075, 0.75)
const SOMBRE := Color(0.01, 0.011, 0.012, 0.0)
const FEU := Color(0.35, 0.01, 0.01, 0.5)
const PHARE := Color(0.9, 0.85, 0.65, 0.25)
## Rôles du bloc optique d'un vrai modèle autour de ses lampes : éteint et sombre le jour, il s'éclaire la nuit (et au freinage à l'arrière).
const BLOC_AVANT := 0.12
const BLOC_ARRIERE := 0.33
## Force de l'éclat de chaque rôle : [jour, ajout la nuit, au freinage]. Les mêmes nombres que voiture_ville.gdshader.
const ECLATS := {0.5: [0.25, 1.2, 3.0], 0.25: [0.1, 3.0, -1.0], 0.44: [0.4, 2.2, 4.5], 0.19: [0.1, 7.8, -1.0], BLOC_AVANT: [0.0, 3.0, -1.0], BLOC_ARRIERE: [0.0, 1.45, 3.0]}

static var _cache := {}


## Éclat d'un rôle (alpha du sommet), nuit de 0 à 1. 0 : cette partie n'éclaire pas.
static func eclat(role: float, nuit: float, freine := false) -> float:
	for r: float in ECLATS:
		if absf(r - role) < 0.015:
			var e: Array = ECLATS[r]
			return e[2] if freine and e[2] > 0.0 else e[0] + e[1] * nuit
	return 0.0


## Gabarit d'un modèle du catalogue : {id, P, L, W, H, WB, body, rayon_roue, masse}.
static func gabarit(fiche: Dictionary) -> Dictionary:
	var body := str(fiche.get("body", "sedan"))
	if not PROFILS.has(body):
		body = "sedan"
	var L := float(fiche.get("L", 4.4))
	return {
		"id": str(fiche.get("id", body)), "P": PROFILS[body], "body": body,
		"L": L, "W": float(fiche.get("W", 1.8)), "H": float(fiche.get("H", 1.46)), "WB": float(fiche.get("WB", L * 0.62)),
		"rayon_roue": GroupeMotopropulseur.rayon_pneu(str(fiche.get("tyre", ""))), "masse": float(fiche.get("mass", 1250.0)),
	}


## Flanc de la caisse à l'abscisse z : (demi-largeur, hauteur où il commence à rentrer vers le dessus). Pour y poser des bandes.
static func flanc(g: Dictionary, z: float) -> Vector2:
	var L: float = g.L
	var hw: float = g.W * 0.5
	var ligne := []
	for d: Array in _dessus(g.P):
		ligne.append([d[0], hw * _resserre(d[0])])
	var f := z / L + 0.5
	return Vector2(_sur_ligne(ligne, f), GARDE_AU_SOL + _sur_ligne(_dessus(g.P), f) * (float(g.H) - GARDE_AU_SOL) - 0.06)


## Ligne du dessus de la caisse : [part de la longueur depuis l'arrière, part de la hauteur], de l'avant vers l'arrière.
static func _dessus(P: Dictionary) -> Array:
	if P.has("cargo"):
		return [[1.0, P.nose * 0.88], [0.965, P.nose], [P.zCowl, P.cowl], [P.cargo + 0.001, P.cowl]]
	return [[1.0, P.nose * 0.88], [0.965, P.nose], [P.zCowl, P.cowl], [P.zRear, P.rearY], [0.035, P.tailY], [0.0, P.tailY * 0.9]]


## Largeur relative de la caisse, resserrée aux deux bouts.
static func _resserre(f: float) -> float:
	if f > 0.9:
		return 0.86 + (1.0 - f) * 1.4
	return 0.9 + f * 1.25 if f < 0.08 else 1.0


static func _sur_ligne(ligne: Array, z: float) -> float:
	if z >= ligne[0][0]:
		return ligne[0][1]
	for i in range(1, ligne.size()):
		if z >= ligne[i][0]:
			var a: Array = ligne[i - 1]
			var b: Array = ligne[i]
			var t: float = (a[0] - z) / maxf(0.0001, a[0] - b[0])
			return a[1] + (b[1] - a[1]) * t
	return ligne[ligne.size() - 1][1]


## Maillage du modèle (mis en cache).
static func maillage(g: Dictionary) -> ArrayMesh:
	var cle := "%s|%.2f|%.2f|%.2f" % [g.id, g.L, g.W, g.H]
	if _cache.has(cle):
		return _cache[cle]
	var P: Dictionary = g.P
	var L: float = g.L
	var hw: float = g.W * 0.5
	var y0 := GARDE_AU_SOL
	var hu: float = g.H - y0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := Vector3(0, g.H * 0.45, 0)
	var Y := func(f: float) -> float: return y0 + f * hu
	var Z := func(f: float) -> float: return (f - 0.5) * L
	var dessus := _dessus(P)
	var peinture := Color(1, 1, 1, 1)
	var anneaux := []
	for d: Array in dessus:
		var f: float = d[0]
		var z: float = Z.call(f)
		var w := hw * _resserre(f)
		var y_haut: float = Y.call(_sur_ligne(dessus, f))
		anneaux.append([Vector3(-w * 0.88, y0, z), Vector3(-w, y0 + 0.14, z), Vector3(-w, y_haut - 0.06, z), Vector3(-w * 0.94, y_haut, z),
			Vector3(w * 0.94, y_haut, z), Vector3(w, y_haut - 0.06, z), Vector3(w, y0 + 0.14, z), Vector3(w * 0.88, y0, z)])
	var roles := [SOMBRE, peinture, peinture, peinture, peinture, peinture, SOMBRE, SOMBRE]
	for i in anneaux.size() - 1:
		for k in 8:
			var a: Array = anneaux[i]
			var b: Array = anneaux[i + 1]
			_quad(st, centre, a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k], roles[k])
	for bout: Array in [anneaux[0], anneaux[anneaux.size() - 1]]:
		_bouchon(st, centre, [bout[0], bout[1], bout[6], bout[7]], SOMBRE)
		_bouchon(st, centre, [bout[1], bout[2], bout[3], bout[4], bout[5], bout[6]], peinture)
	# habitacle
	var cabine := [[P.zCowl, _sur_ligne(dessus, P.zCowl), _sur_ligne(dessus, P.zCowl)], [P.zRoofF, _sur_ligne(dessus, P.zRoofF), 1.0],
		[P.zRoofR, _sur_ligne(dessus, P.zRoofR), 1.0], [P.zRear, _sur_ligne(dessus, P.zRear), 1.0 if P.has("cargo") else P.rearY]]
	var bas := hw * 0.9
	var haut := hw * 0.74
	var cabs := []
	for c: Array in cabine:
		var z: float = Z.call(c[0])
		cabs.append([Vector3(-bas, Y.call(c[1]), z), Vector3(-haut, Y.call(c[2]), z), Vector3(haut, Y.call(c[2]), z), Vector3(bas, Y.call(c[1]), z)])
	for i in cabs.size() - 1:
		var a: Array = cabs[i]
		var b: Array = cabs[i + 1]
		var toit: bool = cabine[i][2] >= 0.999 and cabine[i + 1][2] >= 0.999
		_quad(st, centre, a[0], a[1], b[1], b[0], VITRE)
		_quad(st, centre, a[3], a[2], b[2], b[3], VITRE)
		_quad(st, centre, a[1], a[2], b[2], b[1], peinture if toit else VITRE)
	var der: Array = cabs[cabs.size() - 1]
	_quad(st, centre, der[0], der[1], der[2], der[3], peinture)
	if P.has("cargo"):
		_boite(st, centre, -hw * 0.98, hw * 0.98, y0, g.H - 0.03, -L / 2.0, Z.call(P.cargo), peinture)
	# pare-chocs, rétroviseurs
	var pc := y0 + 0.3
	_boite(st, centre, -hw * 0.96, hw * 0.96, y0, pc, L / 2.0 - 0.12, L / 2.0 + 0.03, SOMBRE)
	_boite(st, centre, -hw * 0.94, hw * 0.94, y0, pc, -L / 2.0 - 0.03, -L / 2.0 + 0.12, SOMBRE)
	var z_mir: float = Z.call(P.zCowl) - 0.12
	var y_mir: float = Y.call(_sur_ligne(dessus, P.zCowl)) + 0.05
	for s: float in [-1.0, 1.0]:
		_boite(st, centre, hw * 0.9 if s > 0 else -hw - 0.1, hw + 0.1 if s > 0 else -hw * 0.9, y_mir, y_mir + 0.12, z_mir - 0.1, z_mir + 0.1, peinture)
	# phares et feux arrière
	var y_phare: float = y0 + (Y.call(P.nose) - y0) * 0.7 + 0.02
	var y_feu: float = y0 + (Y.call(P.tailY) - y0) * 0.62
	for s: float in [-1.0, 1.0]:
		var x0 := s * hw * 0.52
		var x1 := s * hw * 0.86
		_quad(st, centre, Vector3(x0, y_phare - 0.07, L / 2.0 + 0.035), Vector3(x1, y_phare - 0.07, L / 2.0 + 0.035),
			Vector3(x1, y_phare + 0.07, L / 2.0 + 0.035), Vector3(x0, y_phare + 0.07, L / 2.0 + 0.035), PHARE)
		_quad(st, centre, Vector3(x0, y_feu - 0.08, -L / 2.0 - 0.035), Vector3(x1, y_feu - 0.08, -L / 2.0 - 0.035),
			Vector3(x1, y_feu + 0.08, -L / 2.0 - 0.035), Vector3(x0, y_feu + 0.08, -L / 2.0 - 0.035), FEU)
	var m := st.commit()
	_cache[cle] = m
	return m


## Quadrilatère a-b-c-d, normale orientée loin du centre de la voiture ; couleur et rôle dans `c`.
static func _quad(st: SurfaceTool, centre: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-12:
		n = (c - a).cross(d - a)
		if n.length_squared() < 1e-12:
			return
	n = n.normalized()
	var m := (a + b + c + d) * 0.25 - centre
	var ordre := [a, b, c, a, c, d]
	if n.dot(m) < 0.0:
		n = -n
		ordre = [a, c, b, a, d, c]
	# Godot : faces avant dans le sens horaire vu de l'extérieur → on inverse l'ordre trigonométrique
	ordre.reverse()
	for p: Vector3 in ordre:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p)


static func _bouchon(st: SurfaceTool, centre: Vector3, contour: Array, col: Color) -> void:
	var g := Vector3.ZERO
	for p: Vector3 in contour:
		g += p / float(contour.size())
	for i in contour.size():
		var s: Vector3 = contour[(i + 1) % contour.size()]
		_quad(st, centre, g, contour[i], s, s, col)


static func _boite(st: SurfaceTool, centre: Vector3, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, col: Color) -> void:
	var s := [Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0),
		Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]
	var c: Vector3 = (s[0] + s[6]) * 0.5
	for f: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [3, 2, 6, 7], [0, 3, 7, 4], [1, 2, 6, 5]]:
		_quad(st, c, s[f[0]], s[f[1]], s[f[2]], s[f[3]], col)


## Roue (pneu sombre, jante claire) : cylindre d'axe X, rayon 1 (mis à l'échelle par instance).
static func roue() -> ArrayMesh:
	if _cache.has("roue"):
		return _cache["roue"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	var pneu := Color(0.012, 0.012, 0.014)
	var jante := Color(0.45, 0.47, 0.5)
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(0, sin(a0), cos(a0))
		var p1 := Vector3(0, sin(a1), cos(a1))
		for v: Vector3 in [p0 + Vector3(-0.35, 0, 0), p1 + Vector3(0.35, 0, 0), p1 + Vector3(-0.35, 0, 0),
				p0 + Vector3(-0.35, 0, 0), p0 + Vector3(0.35, 0, 0), p1 + Vector3(0.35, 0, 0)]:
			st.set_color(pneu)
			st.set_normal(Vector3(0, v.y, v.z).normalized())
			st.add_vertex(v)
		for cote: float in [-1.0, 1.0]:
			var tri := [Vector3(cote * 0.36, 0, 0), p0 * 0.62 + Vector3(cote * 0.36, 0, 0), p1 * 0.62 + Vector3(cote * 0.36, 0, 0)]
			if cote > 0:
				tri.reverse()
			for v: Vector3 in tri:
				st.set_color(jante)
				st.set_normal(Vector3(cote, 0, 0))
				st.add_vertex(v)
			var anneau := [p0 * 0.62 + Vector3(cote * 0.36, 0, 0), p0 + Vector3(cote * 0.35, 0, 0), p1 + Vector3(cote * 0.35, 0, 0),
				p0 * 0.62 + Vector3(cote * 0.36, 0, 0), p1 + Vector3(cote * 0.35, 0, 0), p1 * 0.62 + Vector3(cote * 0.36, 0, 0)]
			if cote > 0:
				anneau.reverse()
			for v: Vector3 in anneau:
				st.set_color(pneu)
				st.set_normal(Vector3(cote, 0, 0))
				st.add_vertex(v)
	var m := st.commit()
	_cache["roue"] = m
	return m
