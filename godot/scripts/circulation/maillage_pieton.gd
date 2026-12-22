class_name MaillagePieton
extends RefCounted
## Silhouette humaine d'un passant, en UN maillage (1,75 m, pieds à y = 0, regard vers +z) animé par pieton.gdshader :
## bassin, torse galbé avec épaules, cou, tête, yeux et nez, cheveux courts ou longs, casquette, bras et jambes
## articulés (coude, genou), mains, chaussures, jupe, sac à dos, sac à main.
##
## Chaque sommet porte dans UV = (rôle de couleur, option) et UV2 = (membre, part du bas du membre 0..1).
##   rôle   : 0 peau, 1 cheveux, 2 casquette, 3 haut, 4 bas, 5 chaussures, 6 sac, 7 avant-bras (haut ou peau), 8 yeux
##   option : 0 toujours, 1 cheveux courts, 2 cheveux longs, 3 casquette, 4 sac à dos, 5 sac à main, 6 jupe
##   membre : 0 corps, 1 jambe gauche, 2 jambe droite, 3 bras gauche, 4 bras droit
## Les pivots (hanche, genou, épaule, coude) sont les constantes du shader : garder les deux fichiers d'accord.

const HANCHE := Vector3(0.088, 0.9, 0.0)
const GENOU := 0.48
const EPAULE := Vector3(0.205, 1.405, 0.0)
const COUDE := 1.13

static var _maillage: ArrayMesh


static func maillage() -> ArrayMesh:
	if _maillage:
		return _maillage
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# anneaux : [y, décalage x, décalage z, rayon x, rayon z], du haut vers le bas
	_tube(st, [[1.485, 0, -0.005, 0.0, 0.0], [1.48, 0, -0.005, 0.07, 0.062], [1.455, 0, -0.005, 0.135, 0.082], [1.42, 0, 0, 0.19, 0.098],
		[1.36, 0, 0.005, 0.185, 0.115], [1.24, 0, 0.005, 0.165, 0.112], [1.1, 0, 0, 0.142, 0.098], [0.99, 0, 0, 0.158, 0.108],
		[0.93, 0, 0, 0.165, 0.112]], 12, 3)
	_tube(st, [[0.99, 0, 0, 0.152, 0.102], [0.92, 0, -0.005, 0.163, 0.112], [0.85, 0, -0.005, 0.155, 0.105], [0.8, 0, 0, 0.09, 0.07], [0.79, 0, 0, 0, 0]], 12, 4)
	_tube(st, [[1.57, 0, 0.0, 0.048, 0.05], [1.45, 0, -0.005, 0.056, 0.055]], 8, 0)
	# tête : crâne arrondi, joues, menton plus étroit et avancé
	_tube(st, [[1.755, 0, -0.008, 0, 0], [1.74, 0, -0.008, 0.042, 0.052], [1.705, 0, -0.006, 0.069, 0.084], [1.655, 0, -0.002, 0.077, 0.094],
		[1.61, 0, 0.004, 0.073, 0.088], [1.565, 0, 0.014, 0.058, 0.07], [1.535, 0, 0.024, 0.036, 0.046], [1.525, 0, 0.026, 0, 0]], 12, 0)
	_tube(st, [[1.655, 0, 0.092, 0.0, 0.0], [1.625, 0, 0.1, 0.012, 0.016], [1.615, 0, 0.094, 0, 0]], 5, 0)          # nez
	for s: float in [-1.0, 1.0]:
		_tube(st, [[1.668, s * 0.031, 0.083, 0, 0], [1.66, s * 0.031, 0.084, 0.0115, 0.009], [1.652, s * 0.031, 0.084, 0, 0]], 6, 8)
		_tube(st, [[1.67, s * 0.077, -0.004, 0, 0], [1.65, s * 0.08, -0.006, 0.01, 0.018], [1.62, s * 0.075, -0.002, 0, 0]], 5, 0)
	# cheveux : calotte un peu plus grande que le crâne, haute sur le front, basse sur la nuque
	_calotte(st, 1.715, 1.6, 0.0, 1)
	_calotte(st, 1.715, 1.43, 0.012, 2)
	_calotte(st, 1.7, 1.665, 0.006, 3)
	_tube(st, [[1.712, 0, 0.1, 0, 0], [1.709, 0, 0.115, 0.062, 0.058], [1.698, 0, 0.12, 0.066, 0.062], [1.695, 0, 0.115, 0, 0]], 10, 2, 3)
	for sd in 2:
		var s := -1.0 if sd == 0 else 1.0
		var hx := s * HANCHE.x
		var jambe := 1 + sd
		_tube(st, [[0.93, hx, 0, 0.0, 0.0], [0.92, hx, 0, 0.06, 0.07], [0.86, hx, 0, 0.081, 0.092], [0.7, hx, 0.004, 0.072, 0.082],
			[0.54, hx, 0.006, 0.056, 0.063], [0.48, hx, 0.006, 0.054, 0.06], [0.42, hx, 0, 0.052, 0.059], [0.33, hx, -0.008, 0.053, 0.06],
			[0.18, hx, -0.004, 0.044, 0.049], [0.075, hx, 0, 0.042, 0.047]], 8, 4, 0, jambe, GENOU, 0.06)
		# chaussure : talon, cou-de-pied, bout arrondi
		_tube(st, [[0.105, hx, -0.004, 0.0, 0.0], [0.1, hx, -0.002, 0.042, 0.05], [0.07, hx, 0.025, 0.045, 0.095], [0.035, hx, 0.045, 0.048, 0.125],
			[0.0, hx, 0.045, 0.047, 0.125], [0.0, hx, 0.045, 0, 0]], 10, 5, 0, jambe, GENOU, 0.06)
		var ex := s * EPAULE.x
		var bras := 3 + sd
		_tube(st, [[1.462, ex - s * 0.022, 0, 0, 0], [1.45, ex - s * 0.015, 0, 0.036, 0.045], [1.405, ex, 0, 0.055, 0.058], [1.32, ex + s * 0.012, 0, 0.049, 0.053],
			[1.19, ex + s * 0.02, 0, 0.041, 0.045]], 8, 3, 0, bras, COUDE, 0.05)
		_tube(st, [[1.19, ex + s * 0.02, 0, 0.0405, 0.0445], [1.13, ex + s * 0.022, 0, 0.037, 0.041], [1.07, ex + s * 0.024, 0, 0.036, 0.04],
			[0.9, ex + s * 0.03, 0, 0.026, 0.029]], 8, 7, 0, bras, COUDE, 0.05)
		_tube(st, [[0.915, ex + s * 0.03, 0, 0.022, 0.025], [0.86, ex + s * 0.03, 0.006, 0.02, 0.042], [0.8, ex + s * 0.028, 0.01, 0.016, 0.034],
			[0.755, ex + s * 0.026, 0.014, 0, 0]], 7, 0, 0, bras, COUDE, 0.05)
	_tube(st, [[0.985, 0, 0, 0.158, 0.108], [0.9, 0, 0, 0.18, 0.128], [0.7, 0, 0, 0.198, 0.155], [0.52, 0, 0, 0.215, 0.18], [0.52, 0, 0, 0, 0]], 12, 4, 6)
	_tube(st, [[1.42, 0, -0.17, 0, 0], [1.41, 0, -0.17, 0.09, 0.045], [1.36, 0, -0.18, 0.135, 0.075], [1.1, 0, -0.185, 0.14, 0.085],
		[0.99, 0, -0.18, 0.125, 0.075], [0.98, 0, -0.18, 0, 0]], 10, 6, 4)
	# sac à main : au bout du bras droit (suit la main)
	var sx := EPAULE.x + 0.03
	_tube(st, [[0.8, sx, 0.01, 0.006, 0.05], [0.7, sx, 0.01, 0.008, 0.09]], 6, 6, 5, 4, COUDE, 0.05)
	_tube(st, [[0.7, sx, 0.01, 0, 0], [0.695, sx, 0.01, 0.04, 0.125], [0.47, sx, 0.01, 0.052, 0.15], [0.465, sx, 0.01, 0, 0]], 10, 6, 5, 4, COUDE, 0.05)
	_maillage = st.commit()
	return _maillage


## Tube fermé passant par des anneaux elliptiques (normales lissées, calculées sur le profil).
static func _tube(st: SurfaceTool, anneaux: Array, n: int, role: int, option := 0, membre := 0, joint := 0.0, flou := 0.1) -> void:
	var points := []
	for a: Array in anneaux:
		var rang := PackedVector3Array()
		for i in n:
			var t := TAU * i / n
			rang.append(Vector3(float(a[1]) + sin(t) * float(a[3]), a[0], float(a[2]) + cos(t) * float(a[4])))
		points.append(rang)
	_surface(st, points, n, role, option, membre, joint, flou)


## Calotte de cheveux : du sommet du crâne jusqu'à une ligne haute sur le front (y_front) et basse sur la nuque (y_nuque).
static func _calotte(st: SurfaceTool, y_front: float, y_nuque: float, gonfle: float, option: int) -> void:
	var n := 12
	var points := []
	for j in 7:
		var u := j / 6.0
		var rang := PackedVector3Array()
		for i in n:
			var t := TAU * i / n
			var arriere := smoothstep(-0.55, 0.45, -cos(t))        # 0 devant, 1 derrière et sur les côtés
			var y := lerpf(1.768 + gonfle, lerpf(y_front, y_nuque, arriere), u)
			# rayon du crâne à cette hauteur ; sous les oreilles, les cheveux tombent droit
			var h := clampf((y - 1.655) / (0.113 + gonfle), 0.0, 1.0)
			var r := sqrt(maxf(0.0, 1.0 - h * h))
			var rx := (0.084 + gonfle) * r
			var rz := (0.101 + gonfle) * r
			if y < 1.62 and option == 1:
				rx *= 0.93
				rz *= 0.95
			rang.append(Vector3(sin(t) * rx, y, -0.006 + cos(t) * rz))
		points.append(rang)
	_surface(st, points, n, 2 if option == 3 else 1, option, 0, 0.0, 0.1)


static func _surface(st: SurfaceTool, points: Array, n: int, role: int, option: int, membre: int, joint: float, flou: float) -> void:
	var m := points.size()
	var normales := []
	for j in m:
		var rang := PackedVector3Array()
		for i in n:
			var haut: Vector3 = points[maxi(0, j - 1)][i]
			var bas: Vector3 = points[mini(m - 1, j + 1)][i]
			var autour: Vector3 = points[j][(i + 1) % n] - points[j][(i + n - 1) % n]
			if autour.length_squared() < 1e-10:                     # pôle : direction de l'anneau voisin
				var voisin: PackedVector3Array = points[1] if j == 0 else points[m - 2]
				autour = voisin[(i + 1) % n] - voisin[(i + n - 1) % n]
			var nn := (bas - haut).cross(autour)
			rang.append(nn.normalized() if nn.length_squared() > 1e-14 else Vector3(0, 1.0 if j == 0 else -1.0, 0))
		normales.append(rang)
	for j in m - 1:
		for i in n:
			var i2 := (i + 1) % n
			for q: Array in [[j, i], [j, i2], [j + 1, i2], [j, i], [j + 1, i2], [j + 1, i]]:
				var p: Vector3 = points[q[0]][q[1]]
				st.set_normal(normales[q[0]][q[1]])
				st.set_uv(Vector2(role, option))
				st.set_uv2(Vector2(membre, 1.0 - smoothstep(joint - flou, joint + flou, p.y) if membre > 0 else 0.0))
				st.add_vertex(p)
