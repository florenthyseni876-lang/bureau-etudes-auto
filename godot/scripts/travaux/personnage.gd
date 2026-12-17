class_name Personnage
extends Node3D
## Un client à pied : silhouette simple (jambes, torse, bras, tête), marche le long d'une suite de points
## avec un balancement des jambes et des bras, puis attend en se tournant vers un point.

signal arrive

const VITESSE := 1.3

var chemin: Array[Vector3] = []
var regard := Vector3.ZERO      ## point vers lequel se tourner une fois arrivé
var _jambes: Array[Node3D] = []
var _bras: Array[Node3D] = []
var _phase := 0.0


func construire(couleur_haut: Color, couleur_bas: Color) -> void:
	var peau := Outils3D.materiau(Color(0.85, 0.66, 0.52), 0.8)
	var haut := Outils3D.materiau(couleur_haut, 0.85)
	var bas := Outils3D.materiau(couleur_bas, 0.85)
	var cheveux := Outils3D.materiau(Color(0.2, 0.14, 0.1), 0.9)
	for cote: float in [1.0, -1.0]:
		var hanche := Node3D.new()
		hanche.position = Vector3(cote * 0.1, 0.9, 0)
		add_child(hanche)
		Outils3D.boite(hanche, Vector3(0.14, 0.86, 0.16), Vector3(0, -0.45, 0), bas)
		Outils3D.boite(hanche, Vector3(0.13, 0.08, 0.26), Vector3(0, -0.88, 0.05), Outils3D.materiau(Color(0.12, 0.1, 0.09), 0.7))
		_jambes.append(hanche)
		var epaule := Node3D.new()
		epaule.position = Vector3(cote * 0.27, 1.45, 0)
		add_child(epaule)
		Outils3D.boite(epaule, Vector3(0.1, 0.6, 0.12), Vector3(0, -0.3, 0), haut)
		Outils3D.boite(epaule, Vector3(0.08, 0.1, 0.09), Vector3(0, -0.64, 0), peau)
		_bras.append(epaule)
	Outils3D.boite(self, Vector3(0.44, 0.62, 0.24), Vector3(0, 1.2, 0), haut)
	var tete := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.26
	sm.radial_segments = 12
	sm.rings = 6
	tete.mesh = sm
	tete.material_override = peau
	tete.position = Vector3(0, 1.66, 0)
	add_child(tete)
	Outils3D.boite(self, Vector3(0.24, 0.08, 0.25), Vector3(0, 1.77, -0.02), cheveux)


func aller(points: Array[Vector3], vers: Vector3) -> void:
	chemin = points.duplicate()
	regard = vers


func en_marche() -> bool:
	return not chemin.is_empty()


func _process(delta: float) -> void:
	if chemin.is_empty():
		# attend : se tourne doucement vers le point regardé, bras le long du corps
		var d := regard - global_position
		if d.length() > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, delta * 4.0))
		_phase = move_toward(_phase, 0.0, delta * 4.0)
	else:
		var cible := chemin[0]
		var d := cible - global_position
		d.y = 0.0
		var pas_m := VITESSE * delta
		if d.length() <= pas_m:
			global_position = Vector3(cible.x, global_position.y, cible.z)
			chemin.remove_at(0)
			if chemin.is_empty():
				arrive.emit()
		else:
			global_position += d.normalized() * pas_m
			rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, delta * 8.0))
		_phase += delta * 7.0
	var a := sin(_phase) * (0.45 if not chemin.is_empty() else 0.0)
	for i in 2:
		_jambes[i].rotation.x = a * (1.0 if i == 0 else -1.0)
		_bras[i].rotation.x = -a * 0.8 * (1.0 if i == 0 else -1.0)
