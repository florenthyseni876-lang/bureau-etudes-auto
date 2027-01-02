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
const VUES := ["poursuite", "capot", "interieur"]
const NOMS_VUES := {"poursuite": "Vue de poursuite", "capot": "Vue capot", "interieur": "Vue intérieure"}
const V_REF := 70.0           ## m/s (≈ 250 km/h) : vitesse où les effets sont au maximum

var tremblement := 0.0        ## amplitude actuelle du tremblement (m), pour les tests
var _recul := 0.0
var _secousse := 0.0
var _t := 0.0
var _place := false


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
	var stick := Reglages.stick_regard(0.2)
	if stick != Vector2.ZERO and mode != "pieton":
		_orbite.x -= stick.x * delta * 2.4
		_orbite.y = clampf(_orbite.y - stick.y * delta * 1.6, -0.5, 0.6)
		_orbite_delai = 1.0
	_eclairer_habitacle()
	if voiture and voiture.son:
		voiture.son.a_bord = mode == "interieur" and voiture.pilote
	match mode:
		"poursuite":
			_poursuite(delta)
		"interieur":
			_interieur(delta)
		"capot":
			_capot(delta)
		"pieton":
			if tete_pieton:
				global_transform = tete_pieton.global_transform
				fov = lerpf(fov, 72.0, minf(1.0, delta * 4.0))


## Caméra de poursuite vivante (js/40v) : elle recule et s'abaisse avec la vitesse, le champ s'élargit (64° à l'arrêt,
## 84° vers 250 km/h), elle est repoussée à l'accélération et avancée au freinage, suit le cap avec retard et regarde
## un peu dans le sens de la glisse ; elle tremble à haute vitesse et lors d'un choc. Elle ne traverse pas les murs.
func _poursuite(delta: float) -> void:
	if voiture == null:
		return
	var p := voiture.physique
	var k := clampf(absf(p.u) / V_REF, 0.0, 1.0)
	var glisse := clampf(atan2(-p.w, absf(p.u)), -0.5, 0.5) * 0.45 if absf(p.u) > 3.0 else 0.0
	var cap_voulu := p.ry + glisse * (signf(p.u) if p.u != 0.0 else 1.0)
	if not _initialise:
		_cap_lisse = cap_voulu
		_initialise = true
		_place = false
	_cap_lisse += wrapf(cap_voulu - _cap_lisse, -PI, PI) * minf(1.0, delta * 4.5)
	_orbite_delai -= delta
	if _orbite_delai <= 0.0:
		_orbite = _orbite.lerp(Vector2.ZERO, 1.0 - exp(-delta * 2.5))
	_recul += (clampf(-p.ax * 0.09, -0.7, 0.9) - _recul) * minf(1.0, delta * 3.0)
	var dist := 6.4 + 1.9 * k - _recul
	var haut := 2.75 - 0.75 * k + _orbite.y * 3.0
	var angle := _cap_lisse + _orbite.x
	var fx := sin(angle)
	var fz := cos(angle)
	var t := _tremblement()
	var base := voiture.global_position
	var voulu := Vector3(base.x - fx * dist + fz * t.x, base.y + haut + t.y, base.z - fz * dist - fx * t.x)
	# pas à travers les murs : rayon de la voiture vers la caméra
	var cible := base + Vector3(0, 1.05, 0)
	# à petite vitesse, elle ne se range pas non plus dans une haie qu'on traverse
	var q := PhysicsRayQueryParameters3D.create(cible, voulu, Outils3D.COUCHE_MURS | (Bocage.COUCHE_HAIES if absf(p.u) < 8.0 else 0))
	var res := get_world_3d().direct_space_state.intersect_ray(q)
	if res.is_empty():          # ni dans la caisse d'un camion arrêté derrière
		q.collision_mask = Outils3D.COUCHE_VOITURES
		q.exclude = [voiture.get_rid()]
		res = get_world_3d().direct_space_state.intersect_ray(q)
	if not res.is_empty():
		voulu = (res.position as Vector3) + (cible - voulu).normalized() * 0.3
	global_position = voulu if not _place else global_position.lerp(voulu, minf(1.0, delta * 12.0))
	_place = true
	var avance := 5.0 + 4.0 * k
	look_at(Vector3(base.x + sin(_cap_lisse) * avance, base.y + 1.15 - 0.15 * k, base.z + cos(_cap_lisse) * avance), Vector3.UP)
	_regler_fov(64.0 + 20.0 * pow(k, 1.2), delta)


## Vue capot (js/40v) : attachée à la caisse au pied du pare-brise, au-dessus du capot ; suit roulis et tangage.
func _capot(delta: float) -> void:
	if voiture == null:
		return
	var p := voiture.physique
	var k := clampf(absf(p.u) / V_REF, 0.0, 1.0)
	var t := _tremblement() * 0.3
	var oeil := Vector3(t.x, p.H * 0.86 + t.y, p.L * 0.5 - p.L * 0.265 + 0.01)
	var regard := Vector3(oeil.x * 0.3, oeil.y - 0.35, oeil.z + 20.0)
	var tr := voiture.carrosserie.suspendu.global_transform
	global_position = tr * oeil
	look_at(tr * regard, Vector3.UP)
	_regler_fov(66.0 + 14.0 * pow(k, 1.2), delta)


## Tremblement (m) : vibrations au-delà de 90 km/h et secousse d'un choc (js/40v).
func _tremblement() -> Vector2:
	if voiture == null:
		return Vector2.ZERO
	var v := absf(voiture.physique.u)
	if voiture.choc_recent > 1.5:
		_secousse = minf(1.0, maxf(_secousse, voiture.choc_recent / 12.0))
	voiture.choc_recent = 0.0
	var dt := get_process_delta_time()
	_secousse *= exp(-5.0 * dt)
	_t += dt
	tremblement = 0.018 * pow(clampf((v - 25.0) / 45.0, 0.0, 1.0), 1.5) + 0.12 * _secousse
	return Vector2(_bruit_doux(_t, 1.0), _bruit_doux(_t, 4.0)) * tremblement


static func _bruit_doux(t: float, graine: float) -> float:
	return sin(t * 13.1 + graine) * 0.5 + sin(t * 23.7 + graine * 2.3) * 0.3 + sin(t * 41.3 + graine * 0.7) * 0.2


func _regler_fov(cible: float, delta: float) -> void:
	fov += (cible - fov) * minf(1.0, delta * 3.0)


## Vue suivante au volant (touche C) : poursuite → capot → intérieur ; une notification annonce la vue.
func vue_suivante() -> void:
	var i := VUES.find(mode)
	changer_mode(VUES[(i + 1) % VUES.size()])
	Interface.notifier(NOMS_VUES[mode], "info", "vue")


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
