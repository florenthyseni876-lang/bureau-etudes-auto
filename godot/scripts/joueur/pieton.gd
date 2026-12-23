class_name Pieton
extends CharacterBody3D
## Le joueur à pied, vu à la première personne : marche (3,3 m/s) et course (6,2 m/s) comme dans la version web
## (js/40-meca-monde.js), regard à la souris ou au stick droit, collisions avec les murs et les voitures.
## La hauteur suit le sol (trottoirs) ; les déplacements sont lissés (accélération courte) pour un ressenti doux.

const MARCHE := 3.3
const COURSE := 6.2
const HAUTEUR_YEUX := 1.65
const HAUTEUR_YEUX_BAISSE := 1.05   ## js/47 : 1,08 m pour des yeux à 1,70 m debout
const MARCHE_BAISSE := 1.5

var tete: Node3D
var sol: Callable
var actif := false                ## faux quand le joueur est au volant (le piéton est alors caché et inactif)
var accroupi := false             ## baissé (touche X, bouton X) pour regarder sous une voiture
var commande_externe := {}        ## tests : {avant, cote, courir} imposés
var _tangage := 0.0
var _vitesse := Vector3.ZERO
var _y := 0.0
var _balancement := 0.0
var _yeux := HAUTEUR_YEUX


func _ready() -> void:
	collision_layer = Outils3D.COUCHE_PIETON
	collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var forme := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	forme.shape = cap
	forme.position.y = 1.0
	add_child(forme)
	tete = Node3D.new()
	tete.name = "Tete"
	tete.position.y = HAUTEUR_YEUX
	add_child(tete)


## Place le piéton, regard vers `cap` (même convention que les voitures : l'avant est (sin cap, cos cap)).
func placer(pos: Vector3, cap: float) -> void:
	position = pos
	_y = pos.y
	# la tête regarde vers −Z local : on tourne le corps de cap + π
	rotation = Vector3(0, cap + PI, 0)
	_tangage = 0.0
	tete.rotation = Vector3.ZERO
	_vitesse = Vector3.ZERO
	relever()


## Se remet debout tout de suite (monter en voiture, changer de lieu).
func relever() -> void:
	accroupi = false
	_yeux = HAUTEUR_YEUX
	tete.position.y = _yeux


## Tourne le regard vers un point (tests, cinématiques).
func regarder(point: Vector3) -> void:
	var d := point - tete.global_position
	rotation.y = atan2(-d.x, -d.z)
	_tangage = clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-85), deg_to_rad(85))
	tete.rotation.x = _tangage


func direction_regard() -> Vector3:
	return -tete.global_transform.basis.z


func _unhandled_input(ev: InputEvent) -> void:
	if not actif or get_tree().paused:
		return
	if ev is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := ev as InputEventMouseMotion
		_tourner(-mm.relative.x * 0.0028 * Reglages.sensibilite, -mm.relative.y * 0.0028 * Reglages.sensibilite)


func _tourner(lacet: float, tangage: float) -> void:
	rotation.y += lacet
	_tangage = clampf(_tangage + tangage, deg_to_rad(-85), deg_to_rad(85))
	tete.rotation.x = _tangage


## Lu à chaque image, comme les autres commandes du jeu.
func _process(_delta: float) -> void:
	if actif and not get_tree().paused and Interface.touches_libres() and Input.is_action_just_pressed("accroupir"):
		accroupi = not accroupi


func _physics_process(delta: float) -> void:
	if not actif:
		if accroupi:
			relever()
		return
	var avant := 0.0
	var cote := 0.0
	var courir := false
	if commande_externe.is_empty() and not Interface.bloque_le_jeu():
		var stick := Vector2(Reglages.axe(JOY_AXIS_RIGHT_X), Reglages.axe(JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.15:
			_tourner(-stick.x * delta * 2.6 * Reglages.sensibilite, -stick.y * delta * 1.9 * Reglages.sensibilite)
		avant = Input.get_axis("reculer", "avancer")
		cote = Input.get_axis("gauche", "droite")
		courir = Input.is_action_pressed("courir")
	else:
		avant = float(commande_externe.get("avant", 0.0))
		cote = float(commande_externe.get("cote", 0.0))
		courir = bool(commande_externe.get("courir", false))
	var entree := Vector2(cote, avant)
	if entree.length() > 1.0:
		entree = entree.normalized()
	var b := global_transform.basis
	var dir := (-b.z * entree.y + b.x * entree.x)
	dir.y = 0.0
	var vmax := MARCHE_BAISSE if accroupi else (COURSE if courir else MARCHE)
	var cible := dir * vmax
	# accélération courte (0,12 s) et freinage encore plus court : réactif sans à-coups
	var taux := 9.0 if cible.length() > _vitesse.length() else 14.0
	_vitesse = _vitesse.lerp(cible, minf(1.0, delta * taux))
	velocity = _vitesse
	move_and_slide()
	_vitesse = Vector3(velocity.x, 0, velocity.z)
	# hauteur : le sol (trottoirs), marches franchies en douceur
	var h := float(sol.call(position.x, position.z)) if sol.is_valid() else 0.0
	_y = lerpf(_y, h, minf(1.0, delta * 12.0))
	position.y = _y
	# léger balancement de la tête en marchant
	var v := _vitesse.length()
	_balancement += delta * v * 2.2
	_yeux = lerpf(_yeux, HAUTEUR_YEUX_BAISSE if accroupi else HAUTEUR_YEUX, minf(1.0, delta * 8.0))
	tete.position.y = _yeux + sin(_balancement * 2.0) * 0.018 * minf(1.0, v / MARCHE)
