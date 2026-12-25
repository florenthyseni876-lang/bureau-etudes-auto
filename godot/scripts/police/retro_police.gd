class_name RetroPolice
extends Panel
## Rétroviseur (js/62v : retroviseur) : quand une voiture de police, gyrophares allumés, suit le joueur de près, une vue
## arrière s'affiche en haut de l'écran. Rendue 4 ou 8 fois par seconde, à courte portée ; réglable, coupée en qualité
## Basse (Reglages.vues_retroviseur).

const TAILLE := Vector2(384, 128)

static var actif := false        ## une vue arrière est à l'écran : ce qui est derrière le joueur doit être dessiné (FouleAffichee)

var images := 0                  ## vues rendues (tests)
var _vue: SubViewport
var _camera: Camera3D
var _t := 0.0


func _ready() -> void:
	name = "RetroPolice"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("20242a")
	sb.set_corner_radius_all(10)
	add_theme_stylebox_override("panel", sb)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -TAILLE.x * 0.5 - 4
	offset_right = TAILLE.x * 0.5 + 4
	offset_top = 8
	offset_bottom = 16 + TAILLE.y
	_vue = SubViewport.new()
	_vue.size = Vector2i(TAILLE)
	_vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vue)
	_camera = Camera3D.new()
	_camera.fov = 48.0
	_camera.near = 0.3
	_camera.far = 150.0
	_vue.add_child(_camera)
	_camera.current = true
	var image := TextureRect.new()
	image.texture = _vue.get_texture()
	image.flip_h = true          # un miroir : la gauche reste à gauche
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	add_child(image)
	visible = false


func actualiser(suivi: bool, v: Voiture, dt: float) -> void:
	var vues := Reglages.vues_retroviseur()
	actif = suivi and vues > 0
	if actif != visible:
		visible = actif
		_t = 0.0
		Interface.descendre_notifications(offset_bottom if actif else 0.0)
	if not actif:
		return
	_t -= dt
	if _t > 0.0:
		return
	_t = 1.0 / vues
	images += 1
	_vue.world_3d = v.get_world_3d()
	var arriere := -v.global_basis.z
	_camera.global_position = v.global_position + arriere * (v.physique.L * 0.5 + 0.3) + Vector3(0, 1.35, 0)
	_camera.look_at(v.global_position + arriere * 40.0 + Vector3(0, 0.9, 0))
	_vue.render_target_update_mode = SubViewport.UPDATE_ONCE


func _exit_tree() -> void:
	actif = false
	if visible:
		Interface.descendre_notifications(0.0)
