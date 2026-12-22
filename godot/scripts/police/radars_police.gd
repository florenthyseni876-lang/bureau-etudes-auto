class_name RadarsPolice
extends Node3D
## Radars fixes des autoroutes et des nationales (js/62i : poserRadars, surveillerRadars) : dix au plus, à 500 m au moins
## l'un de l'autre, au milieu d'un tronçon de plus de 220 m, sur l'accotement droit. Un radar flashe la voiture du joueur
## qui passe devant lui, dans le sens de la voie, à plus de 5 km/h au-dessus de la limite.

const MAX := 10
const TOLERANCE := 5.0

var police: Police
var radars: Array[Dictionary] = []       ## {p, ry, limite, flash (s avant de pouvoir flasher à nouveau)}


func _ready() -> void:
	name = "Radars"
	radars = emplacements()
	if radars.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Outils3D.st_boite(st, Vector3(0, 1.2, 0), Vector3(0.12, 2.4, 0.12), Color("8a8f95").srgb_to_linear())
	Outils3D.st_boite(st, Vector3(0, 2.7, 0), Vector3(0.55, 0.75, 0.6), Color("c9cdd1").srgb_to_linear())
	Outils3D.st_boite(st, Vector3(0, 2.75, -0.31), Vector3(0.4, 0.4, 0.02), Color(0.02, 0.02, 0.03))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.5
	st.set_material(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = radars.size()
	for i in radars.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, radars[i].ry), Vector3(radars[i].p.x, 0, radars[i].p.y)))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	add_child(n)


static func emplacements() -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var liste := Reseau.principal().troncons.filter(func(e: Dictionary) -> bool: return e.classe in ["autoroute", "nationale"] and e.longueur > 220.0)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.chemin as Chemin).pts[0] < (b.chemin as Chemin).pts[0])
	for e: Dictionary in liste:
		for sens: int in [1, -1]:
			# les deux sens d'un même tronçon : au tiers et aux deux tiers
			var s: float = e.longueur * (0.33 if sens > 0 else 0.67)
			var p := (e.chemin as Chemin).pos(s, sens * (float(e.c.demi) + 0.9))
			if res.size() >= MAX or res.any(func(r: Dictionary) -> bool: return (r.p as Vector2).distance_to(p) < 500.0):
				continue
			var t := (e.chemin as Chemin).tangente(s) * sens
			res.append({"p": p, "ry": atan2(t.x, t.y), "limite": int(e.limite), "flash": 0.0})
	return res


func etape(dt: float, j: Dictionary) -> void:
	for r in radars:
		r.flash = maxf(0.0, r.flash - dt)
		var d: Vector2 = r.p - j.p
		if not j.au_volant or r.flash > 0.0 or d.length_squared() > 1600.0:
			continue
		var sens := Vector2(sin(r.ry), cos(r.ry))
		var devant := d.dot(sens)
		if devant < 0.0 or devant > 25.0 or Vector2(sin(j.ry), cos(j.ry)).dot(sens) < 0.5:
			continue
		var kmh := absf(j.v) * 3.6
		var limite := Limitations.en(j.p)
		if kmh > limite + TOLERANCE:
			r.flash = 20.0
			police.flasher({"type": "vitesse", "exces": kmh - limite, "limite": limite, "vitesse": kmh})
