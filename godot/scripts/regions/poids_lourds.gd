class_name PoidsLourds
extends RefCounted
## Camions de l'autoroute : porteur bâché, et tracteur avec sa semi-remorque (deux maillages : la remorque pivote sur
## l'attelage). Même format que CarrosseriesVille (couleur et rôle par sommet, shader voiture_ville) ; sans marque.

const ATTELAGE := 1.2          ## du centre du tracteur à la sellette, vers l'arrière (m)
const EMPATTEMENT := 8.0       ## de la sellette aux essieux de la remorque
const AVANCEE := 0.9           ## la caisse dépasse la sellette vers l'avant
const L_REMORQUE := 12.2
const QUEUE := ATTELAGE + L_REMORQUE - AVANCEE   ## du centre du tracteur à l'arrière de la remorque
const VMAX := 24.4             ## 88 km/h
const GRIS := Color(0.09, 0.095, 0.1, 0.0)

static var _cache := {}


## Gabarits, au format de CarrosseriesVille.gabarit ; `queue` : ce qui dépasse derrière (semi-remorque).
static func gabarits() -> Array[Dictionary]:
	return [
		{"id": "porteur", "body": "camion", "L": 8.6, "W": 2.5, "H": 3.6, "WB": 5.2, "rayon_roue": 0.5, "masse": 11000.0, "queue": 0.0},
		{"id": "tracteur", "body": "camion", "L": 6.0, "W": 2.5, "H": 3.7, "WB": 3.8, "rayon_roue": 0.5, "masse": 16000.0, "queue": QUEUE},
	]


static func maillage(id: String) -> ArrayMesh:
	if _cache.has(id):
		return _cache[id]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := Vector3(0, 1.5, 0)
	var peinture := Color(1, 1, 1, 1)
	match id:
		"remorque":
			var a := L_REMORQUE * 0.5
			CarrosseriesVille._boite(st, o, -1.25, 1.25, 1.15, 4.0, -a, a, peinture)
			CarrosseriesVille._boite(st, o, -0.5, 0.5, 0.85, 1.15, -a + 0.1, a - 0.6, GRIS)
			for s: float in [-1.0, 1.0]:   # protections latérales et béquilles
				CarrosseriesVille._boite(st, o, minf(s * 1.18, s * 1.24), maxf(s * 1.18, s * 1.24), 0.45, 0.95, -a + 4.6, a - 3.4, GRIS)
				CarrosseriesVille._boite(st, o, minf(s * 0.7, s * 0.85), maxf(s * 0.7, s * 0.85), 0.1, 0.9, a - 2.9, a - 2.7, GRIS)
			_arriere(st, -a)
		"tracteur":
			_cabine(st, 3.0, 2.15, 3.7)
			CarrosseriesVille._boite(st, o, -0.45, 0.45, 0.6, 0.95, -3.0, 0.8, GRIS)
			CarrosseriesVille._boite(st, o, -0.6, 0.6, 0.95, 1.12, -1.8, -0.6, GRIS)
			_arriere(st, -3.0)
		_:
			_cabine(st, 4.3, 2.0, 3.1)
			CarrosseriesVille._boite(st, o, -0.45, 0.45, 0.6, 0.95, -4.2, 2.3, GRIS)
			CarrosseriesVille._boite(st, o, -1.25, 1.25, 0.95, 3.6, -4.3, 2.15, Color(0.62, 0.63, 0.62, 0.0))
			_arriere(st, -4.3)
	var m := st.commit()
	_cache[id] = m
	return m


## Cabine avancée : avant en z = zf, longueur l, hauteur h.
static func _cabine(st: SurfaceTool, zf: float, l: float, h: float) -> void:
	var o := Vector3(0, h * 0.5, zf - l * 0.5)
	var peinture := Color(1, 1, 1, 1)
	CarrosseriesVille._boite(st, o, -1.24, 1.24, 0.5, 1.75, zf - l, zf, peinture)
	CarrosseriesVille._boite(st, o, -1.24, 1.24, 2.65, h, zf - l, zf - 0.12, peinture)
	CarrosseriesVille._boite(st, o, -1.2, 1.2, 1.75, 2.65, zf - 1.25, zf - 0.06, CarrosseriesVille.VITRE)
	CarrosseriesVille._boite(st, o, -1.23, 1.23, 1.75, 2.65, zf - l, zf - 1.25, peinture)
	CarrosseriesVille._boite(st, o, -1.25, 1.25, 0.3, 0.75, zf - 0.3, zf + 0.04, CarrosseriesVille.SOMBRE)
	CarrosseriesVille._boite(st, o, -0.85, 0.85, 0.95, 1.5, zf, zf + 0.03, CarrosseriesVille.SOMBRE)
	for s: float in [-1.0, 1.0]:
		var x0 := s * 0.88
		var x1 := s * 1.18
		CarrosseriesVille._boite(st, o, minf(x0, x1), maxf(x0, x1), 0.8, 1.02, zf, zf + 0.05, CarrosseriesVille.PHARE)
		CarrosseriesVille._boite(st, o, minf(s * 1.24, s * 1.45), maxf(s * 1.24, s * 1.45), 1.9, 2.6, zf - 0.35, zf - 0.2, CarrosseriesVille.SOMBRE)


static func _arriere(st: SurfaceTool, z: float) -> void:
	var o := Vector3(0, 1.0, z + 1.0)
	CarrosseriesVille._boite(st, o, -1.2, 1.2, 0.5, 0.7, z - 0.02, z + 0.1, GRIS)
	for s: float in [-1.0, 1.0]:
		CarrosseriesVille._boite(st, o, minf(s * 0.8, s * 1.18), maxf(s * 0.8, s * 1.18), 0.78, 0.98, z - 0.05, z + 0.05, CarrosseriesVille.FEU)
