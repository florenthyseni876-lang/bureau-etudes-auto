class_name Portrait
extends TextureRect
## Photo d'identité d'un candidat ou d'un salarié (js/60b avatar) : la même personne que celle qui vient à l'entretien et travaille au garage
## (scripts/personnages), en tenue de ville, photographiée une fois dans un petit studio puis gardée dans `photos` (graine → image).

const COTE := 96
const FOND := Color(0.16, 0.24, 0.35)

var personne: Personnage
var _photos: Dictionary
var _cle := ""
var _studio: SubViewport
var _camera: Camera3D
var _images := 0


static func creer(ap: Dictionary, photos: Dictionary, tenue := "ville") -> Portrait:
	var p := Portrait.new()
	p.custom_minimum_size = Vector2(COTE, COTE)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p._photos = photos
	p._cle = "%s|%s" % [tenue, ap.hash()]
	if photos.has(p._cle):
		p.texture = photos[p._cle]
	else:
		p._installer(ap, tenue)
	return p


## Met le portrait à gauche du contenu d'une carte de panneau.
static func sur_carte(carte: PanelContainer, ap: Dictionary, photos: Dictionary, tenue := "ville") -> void:
	var contenu := carte.get_child(0) as Control
	carte.remove_child(contenu)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	carte.add_child(h)
	h.add_child(creer(ap, photos, tenue))
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(contenu)


func _installer(ap: Dictionary, tenue: String) -> void:
	_studio = SubViewport.new()
	_studio.size = Vector2i(COTE, COTE) * 2
	_studio.own_world_3d = true
	_studio.msaa_3d = Viewport.MSAA_4X
	_studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_studio)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = FOND
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.86, 0.95)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_studio.add_child(we)
	var lampe := DirectionalLight3D.new()
	lampe.rotation_degrees = Vector3(-28, 32, 0)
	lampe.light_energy = 1.1
	_studio.add_child(lampe)
	_camera = Camera3D.new()
	_camera.fov = 25.0
	_camera.near = 0.1
	_camera.far = 5.0
	_studio.add_child(_camera)
	personne = Personnage.new()
	personne.regard = Vector3(0, 0, 5)      # face à l'appareil
	personne.humeur = 0.35
	personne.habiller(ap, tenue)
	_studio.add_child(personne)
	texture = _studio.get_texture()


## Le corps se bâtit dans un autre fil : la photo est prise dès qu'il est prêt et debout, puis le studio est démonté.
func _process(_delta: float) -> void:
	if personne == null:
		set_process(false)
		return
	if not personne._os.visible:
		return
	_images += 1
	if _images == 3:
		var y := personne.yeux()
		_camera.position = y + Vector3(0.16, 0.0, 0.95)
		_camera.look_at_from_position(_camera.position, y + Vector3(0, -0.055, 0))
		_studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif _images == 6:
		_garder()


func _garder() -> void:
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return      # rien n'est dessiné sans écran
	var image := _studio.get_texture().get_image()
	if image == null or image.is_empty():
		return
	texture = ImageTexture.create_from_image(image)
	_photos[_cle] = texture
	_studio.queue_free()
	_studio = null
	personne = null
