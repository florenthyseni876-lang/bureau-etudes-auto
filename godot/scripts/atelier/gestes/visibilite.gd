class_name Visibilite
extends RefCounted
## Un point de travail est-il visible, ou caché par une autre pièce ? Et sous quel angle s'approcher pour le voir (VueAtelier).
## Les obstacles sont ceux de la voiture : tôle, capot ouvert, compartiment moteur détaillé, dessous, roues (BaieDetaillee.obstacles),
## dans le repère du modèle.

const TOLERANCE := 0.03            ## m : une vis touche la pièce qui la porte
const DEGAGE := 0.7                ## m libres derrière la caméra : elle n'est pas enfermée dans la voiture
const TOUR := [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.75, -1.75, 2.1, -2.1, 2.45, -2.45, 2.8, -2.8, PI]
const RAPPROCHER := [1.0, 0.75, 0.55, 0.4]


## Triangles d'une voiture ouverte ou levée. `baie` : compartiment assemblé ; `separees` : pièces du châssis démontées à part.
static func obstacles(m: Dictionary, baie: GeoVoiture, separees: Array) -> TriangleMesh:
	var f := PackedVector3Array()
	var mettre := func(g: GeoVoiture, d := Vector3.ZERO) -> void:
		var n := f.size()
		f.resize(n + g.i.size())
		for k in g.i.size():
			f[n + k] = g.p[g.i[k]] + d
	mettre.call(baie)
	mettre.call(m.geo_coque)
	mettre.call(m.geo_habitacle)
	var ch: Dictionary = m.get("chassis", {})
	if ch.has("base"):
		mettre.call(ch.base)
		for pc: Dictionary in ch.get("pieces", []):
			if not separees.has("%s:%d" % [pc.id, int(pc.i)]):
				mettre.call(pc.geo_neuve, Vector3(pc.piv))
	for i in 4:
		var a: Vector3 = m.ancres[["hubFL", "hubFR", "hubRL", "hubRR"][i]]
		var r: Dictionary = m.roues.av if i < 2 else m.roues.ar
		mettre.call(GeoVoiture.cyx(float(r.rt), float(r.w), 16, a))
	# le capot ouvert, à plat (fermé, on ne travaille que par en dessous : il ne cache rien)
	var b := (m.capot as Mesh).get_aabb()
	var t := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(Carrosserie.OUVERTURE_CAPOT)), m.capot_pivot)
	var y := b.get_center().y
	var q := [t * Vector3(b.position.x, y, b.position.z), t * Vector3(b.end.x, y, b.position.z), t * Vector3(b.end.x, y, b.end.z), t * Vector3(b.position.x, y, b.end.z)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		f.append(q[k])
	var tm := TriangleMesh.new()
	return tm if not f.is_empty() and tm.create_from_faces(f) else null


## La pièce que montrent les gestes (boîtes et cylindres), sans ses fixations : elle peut cacher ses propres vis. `vers` : repère du parent
## de `n` → repère du modèle.
static func de_la_piece(n: Node3D, vers := Transform3D.IDENTITY) -> TriangleMesh:
	var f := PackedVector3Array()
	_ramasser(n, vers * n.transform, f)
	var tm := TriangleMesh.new()
	return tm if not f.is_empty() and tm.create_from_faces(f) else null


static func _ramasser(n: Node3D, t: Transform3D, f: PackedVector3Array) -> void:
	if not n.visible or str(n.name).begins_with("Fixation"):
		return
	if n is MeshInstance3D:
		var m := (n as MeshInstance3D).mesh
		var g: GeoVoiture = null
		if m is BoxMesh:
			g = GeoVoiture.boite((m as BoxMesh).size.x, (m as BoxMesh).size.y, (m as BoxMesh).size.z)
		elif m is CylinderMesh:
			g = GeoVoiture.cylindre((m as CylinderMesh).top_radius, (m as CylinderMesh).bottom_radius, (m as CylinderMesh).height, 12)
		if g:
			for k in g.i:
				f.append(t * g.p[k])
	for x in n.get_children():
		if x is Node3D:
			_ramasser(x, t * (x as Node3D).transform, f)


## Distance du premier obstacle dans cette direction (INF : aucun).
static func rayon(o: Array, oeil: Vector3, dir: Vector3) -> float:
	var l := INF
	for tm: TriangleMesh in o:
		var h := tm.intersect_ray(oeil, dir)
		if not h.is_empty():
			l = minf(l, (h.position as Vector3).distance_to(oeil))
	return l


## Rien entre l'œil et le point (repère du modèle ; `o` : des TriangleMesh).
static func vu(o: Array, oeil: Vector3, p: Vector3) -> bool:
	var d := p - oeil
	var l := d.length()
	if l < TOLERANCE:
		return true
	return rayon(o, oeil, d / l) >= l - TOLERANCE


## Vue en coupe : distance à partir de laquelle il faut dessiner pour voir un point enfermé entre d'autres pièces (0 : rien à couper).
static func coupe(o: Array, oeil: Vector3, p: Vector3) -> float:
	var l := oeil.distance_to(p)
	var d := (p - oeil) / maxf(l, 0.001)
	var s := 0.0
	for k in 64:
		var x := s + rayon(o, oeil + d * s, d)
		if x >= l - TOLERANCE:
			break
		s = maxf(x, s) + 0.004
	return s


static func direction(azimut: float, elevation: float) -> Vector3:
	return Vector3(sin(azimut) * cos(elevation), sin(elevation), cos(azimut) * cos(elevation))


## Le meilleur angle pour regarder `centre` : d'abord voir `but`, puis le plus de points possible, au plus près de l'angle demandé.
## Tout est dans le repère du modèle ; `sol` : hauteur la plus basse de la caméra. Renvoie {azimut, elevation, distance, centre, but_vu, vus}.
static func cadrer(o: Array, but: Vector3, points: Array, centre: Vector3, azimut: float, elevation: float, distance: float, sol: float, distance_min: float) -> Dictionary:
	var mieux := {"azimut": azimut, "elevation": elevation, "distance": distance, "centre": centre, "but_vu": false, "vus": 0}
	var score := -INF
	var hauteurs: Array = [elevation, 0.95, 0.6, 1.25, 0.3, 1.45] if elevation >= 0.0 else [elevation, -0.5, -1.1, -0.2, -1.4]
	for c: Vector3 in ([centre, but] if centre.distance_to(but) > 0.02 else [but]):
		for part: float in RAPPROCHER:
			var d := maxf(distance_min, distance * part)
			for el: float in hauteurs:
				for tour: float in TOUR:
					var dir := direction(azimut + tour, el)
					var oeil := c + dir * d
					if oeil.y < sol:
						continue
					if rayon(o, oeil, dir) < DEGAGE:
						continue
					var but_vu := vu(o, oeil, but)
					var n := points.filter(func(p: Vector3) -> bool: return vu(o, oeil, p)).size()
					var s := (100.0 if but_vu else 0.0) + 10.0 * n / maxf(1.0, points.size()) - absf(tour) * 1.2 - absf(el - elevation) * 1.5 - (1.0 - part) * 3.0
					if s > score:
						score = s
						mieux = {"azimut": azimut + tour, "elevation": el, "distance": d, "centre": c, "but_vu": but_vu, "vus": n}
					if but_vu and n == points.size() and tour == 0.0 and el == elevation and part == 1.0:
						return mieux
			if mieux.but_vu:
				return mieux
	return mieux
