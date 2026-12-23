class_name Personnage
extends Node3D
## Un client à pied : silhouette simple (jambes, torse, bras, tête), marche le long d'une suite de points
## avec un balancement des jambes et des bras, puis attend en se tournant vers un point.
## Postures (salariés au travail, candidats) : `pose` = "idle", "capot" (penché sous le capot), "roue" (accroupi),
## "dessous" (bras levés sous la voiture), "clavier" (mains sur le comptoir), "assis", "parle" (assis), "salue" (fait signe d'un bras).

signal arrive

const VITESSE := 1.3

var chemin: Array[Vector3] = []
var allure := -1.0              ## ≥ 0 : déplacé de l'extérieur (autre joueur), jambes à cette vitesse (m/s)
var regard := Vector3.ZERO      ## point vers lequel se tourner une fois arrivé
var _jambes: Array[Node3D] = []
var _bras: Array[Node3D] = []
var _phase := 0.0
var pose := "idle"
var _buste: Node3D
var _t := 0.0


func construire(couleur_haut: Color, couleur_bas: Color, couleur_peau := Color(0.85, 0.66, 0.52), couleur_cheveux := Color(0.2, 0.14, 0.1), bande := false) -> void:
	var peau := Outils3D.materiau(couleur_peau, 0.8)
	var haut := Outils3D.materiau(couleur_haut, 0.85)
	var bas := Outils3D.materiau(couleur_bas, 0.85)
	var cheveux := Outils3D.materiau(couleur_cheveux, 0.9)
	_buste = Node3D.new()
	_buste.name = "Buste"
	_buste.position = Vector3(0, 0.9, 0)
	add_child(_buste)
	for cote: float in [1.0, -1.0]:
		var hanche := Node3D.new()
		hanche.position = Vector3(cote * 0.1, 0.9, 0)
		add_child(hanche)
		Outils3D.boite(hanche, Vector3(0.14, 0.86, 0.16), Vector3(0, -0.45, 0), bas)
		Outils3D.boite(hanche, Vector3(0.13, 0.08, 0.26), Vector3(0, -0.88, 0.05), Outils3D.materiau(Color(0.12, 0.1, 0.09), 0.7))
		_jambes.append(hanche)
		var epaule := Node3D.new()
		epaule.position = Vector3(cote * 0.27, 0.55, 0)
		_buste.add_child(epaule)
		Outils3D.boite(epaule, Vector3(0.1, 0.6, 0.12), Vector3(0, -0.3, 0), haut)
		Outils3D.boite(epaule, Vector3(0.08, 0.1, 0.09), Vector3(0, -0.64, 0), peau)
		_bras.append(epaule)
	Outils3D.boite(_buste, Vector3(0.44, 0.62, 0.24), Vector3(0, 0.3, 0), haut)
	if bande:   # bleu de travail : bande réfléchissante
		Outils3D.boite(_buste, Vector3(0.45, 0.07, 0.25), Vector3(0, 0.12, 0), Outils3D.materiau(Color(0.91, 0.72, 0.11), 0.6))
	var tete := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.26
	sm.radial_segments = 12
	sm.rings = 6
	tete.mesh = sm
	tete.material_override = peau
	tete.position = Vector3(0, 0.76, 0)
	_buste.add_child(tete)
	Outils3D.boite(_buste, Vector3(0.24, 0.08, 0.25), Vector3(0, 0.87, -0.02), cheveux)


func aller(points: Array[Vector3], vers: Vector3) -> void:
	chemin = points.duplicate()
	regard = vers


func en_marche() -> bool:
	return not chemin.is_empty()


func _process(delta: float) -> void:
	var marche := not chemin.is_empty() or allure > 0.3
	if allure > 0.3:
		_phase += delta * minf(4.0 + allure * 1.6, 13.0)
	elif allure >= 0.0:
		_phase = move_toward(_phase, 0.0, delta * 4.0)
	elif chemin.is_empty():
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
	var a := sin(_phase) * (0.45 if marche else 0.0)
	_t += delta
	var p := "idle" if marche else pose
	# posture : buste (penché, abaissé), jambes et bras de repos
	var penche := 0.0
	var baisse := 0.0
	var jambes := 0.0
	var bras := 0.0
	match p:
		"capot":
			penche = 0.75
			bras = -1.2 + sin(_t * 3.0) * 0.15
		"roue":
			baisse = 0.42
			jambes = -1.3
			penche = 0.35
			bras = -1.0 + sin(_t * 3.5) * 0.15
		"dessous":
			bras = -2.7 + sin(_t * 3.0) * 0.12
		"clavier":
			bras = -0.9 + sin(_t * 9.0) * 0.05
			penche = 0.1
		"assis":
			baisse = 0.42
			jambes = -1.5
			bras = -0.5
		"parle":
			baisse = 0.42
			jambes = -1.5
			bras = -0.6 + sin(_t * 2.5) * 0.25
	var k := minf(1.0, delta * 6.0)
	var signe := -2.75 if p == "salue" else bras        # un seul bras fait signe
	_bras[1].rotation.z = lerpf(_bras[1].rotation.z, sin(_t * 7.0) * 0.35 if p == "salue" else 0.0, k)
	_buste.rotation.x = lerpf(_buste.rotation.x, penche, k)
	_buste.position.y = lerpf(_buste.position.y, 0.9 - baisse, k)
	for i in 2:
		_jambes[i].position.y = _buste.position.y
		_jambes[i].rotation.x = lerpf(_jambes[i].rotation.x, jambes, k) if not marche else a * (1.0 if i == 0 else -1.0)
		_bras[i].rotation.x = -a * 0.8 * (1.0 if i == 0 else -1.0) if marche else lerpf(_bras[i].rotation.x, bras if i == 0 else signe, k)
