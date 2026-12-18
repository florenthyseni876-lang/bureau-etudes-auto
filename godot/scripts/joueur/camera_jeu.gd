class_name CameraJeu
extends Camera3D
## Caméra du jeu, trois modes :
##  · « poursuite » : derrière la voiture, douce (ressort amorti), elle suit la direction du mouvement, s'écarte un peu avec
##    la vitesse, regarde devant ; on peut tourner autour à la souris ou au stick droit (elle se recentre seule) ;
##    elle ne traverse pas les murs (rayon depuis la voiture) ;
##  · « interieur » : à la place du conducteur, la tête suit la caisse (tangage, roulis) ; on peut regarder autour ;
##  · « pieton » : vue à la première personne, la tête du piéton (réglée par le script du piéton) ;
##  · « libre » : la caméra ne bouge pas seule (captures d'écran, cinématiques).

var mode := "poursuite"
var voiture: Voiture
var tete_pieton: Node3D            ## nœud « tête » du piéton (mode « pieton »)

var _orbite := Vector2.ZERO        ## décalage manuel (lacet, tangage) en mode poursuite / intérieur
var _orbite_delai := 0.0
var _cap_lisse := 0.0
var _pos_lisse := Vector3.ZERO
var _initialise := false
const DISTANCE := 5.6
const HAUTEUR := 1.9


var _habitacle_eclaire: Habitacle


## Lumière douce dans l'habitacle seulement en vue intérieure (une lumière de plus, pour la seule voiture conduite).
func _eclairer_habitacle() -> void:
	var h: Habitacle = null
	if mode == "interieur" and voiture and voiture.carrosserie and voiture.carrosserie.interieur is Habitacle:
		h = voiture.carrosserie.interieur as Habitacle
	if h == _habitacle_eclaire:
		return
	if is_instance_valid(_habitacle_eclaire):
		_habitacle_eclaire.regler_eclairage(false)
	_habitacle_eclaire = h
	if h:
		h.regler_eclairage(true)


func _ready() -> void:
	near = 0.05
	far = 600.0
	fov = 70.0


func changer_mode(m: String) -> void:
	mode = m
	_orbite = Vector2.ZERO
	_initialise = false


## Mouvement de souris en mode voiture (le piéton gère sa propre vue).
func _unhandled_input(ev: InputEvent) -> void:
	if mode == "pieton" or get_tree().paused:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := ev as InputEventMouseMotion
		_orbite.x -= mm.relative.x * 0.004 * Reglages.sensibilite
		_orbite.y = clampf(_orbite.y - mm.relative.y * 0.003 * Reglages.sensibilite, -0.5, 0.6)
		_orbite_delai = 1.6


func _process(delta: float) -> void:
	# stick droit de la manette : regarder autour
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.2 and mode != "pieton":
		_orbite.x -= stick.x * delta * 2.4
		_orbite.y = clampf(_orbite.y - stick.y * delta * 1.6, -0.5, 0.6)
		_orbite_delai = 1.0
	_eclairer_habitacle()
	match mode:
		"poursuite":
			_poursuite(delta)
		"interieur":
			_interieur(delta)
		"pieton":
			if tete_pieton:
				global_transform = tete_pieton.global_transform
				fov = lerpf(fov, 72.0, minf(1.0, delta * 4.0))


func _poursuite(delta: float) -> void:
	if voiture == null:
		return
	var p := voiture.physique
	var vitesse := absf(p.u)
	# direction suivie : le cap de la voiture, et la direction du mouvement en dérive ; en marche arrière, on reste derrière
	var cap := p.ry
	if p.u > 2.0:
		var dir_mvt := atan2(p.u * sin(p.ry) + p.w * cos(p.ry), p.u * cos(p.ry) - p.w * sin(p.ry))
		cap = lerp_angle(p.ry, dir_mvt, 0.5)
	if not _initialise:
		_cap_lisse = cap
		_pos_lisse = voiture.global_position
		_initialise = true
	_cap_lisse = lerp_angle(_cap_lisse, cap, 1.0 - exp(-delta * 4.0))
	# la caméra se recentre seule après un moment
	_orbite_delai -= delta
	if _orbite_delai <= 0.0:
		_orbite = _orbite.lerp(Vector2.ZERO, 1.0 - exp(-delta * 2.5))
	var angle := _cap_lisse + _orbite.x
	var dist := DISTANCE + minf(vitesse, 40.0) * 0.03
	var haut := HAUTEUR + _orbite.y * 3.0
	var cible := voiture.global_position + Vector3(0, 1.05, 0)
	_pos_lisse = _pos_lisse.lerp(voiture.global_position, 1.0 - exp(-delta * 18.0))
	var voulu := _pos_lisse + Vector3(-sin(angle) * dist, haut, -cos(angle) * dist)
	# pas à travers les murs : rayon de la voiture vers la caméra
	var espace := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cible, voulu, Outils3D.COUCHE_MURS)
	var res := espace.intersect_ray(q)
	if not res.is_empty():
		voulu = (res.position as Vector3) + (cible - voulu).normalized() * 0.3
	global_position = voulu
	var regard := cible + Vector3(sin(_cap_lisse), 0, cos(_cap_lisse)) * (2.5 + minf(vitesse, 30.0) * 0.08)
	look_at(regard, Vector3.UP)
	fov = lerpf(fov, 68.0 + minf(vitesse, 45.0) * 0.32, minf(1.0, delta * 3.0))


func _interieur(delta: float) -> void:
	if voiture == null:
		return
	_orbite_delai -= delta
	if _orbite_delai <= 0.0:
		_orbite = _orbite.lerp(Vector2.ZERO, 1.0 - exp(-delta * 3.0))
	var suspendu := voiture.carrosserie.suspendu
	# tête du conducteur (côté gauche = +X local), un peu en arrière du volant ; la caméra regarde vers +Z (l'avant)
	var tete := Transform3D(Basis(Vector3.UP, PI + _orbite.x) * Basis(Vector3.RIGHT, -0.09 + _orbite.y), voiture.carrosserie.oeil_conducteur)
	global_transform = suspendu.global_transform * tete
	fov = lerpf(fov, 72.0, minf(1.0, delta * 4.0))
