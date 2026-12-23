extends PlansCaptures
## Captures du lot 10 : personnalisation (ailerons, kits, jantes, films, vitres teintées), en studio sous le soleil du jeu.

const STUDIO := Vector3(4000, 80, 4000)

## [modèle, couleur d'usine, configuration]
const EXEMPLES := [
	["golfgti", 0x2244aa, {"p": {"spoiler": "sp1", "front": "fr1", "skirt": "sk1", "rear": "rr1", "arch": "ar1", "tips": "tp1", "hood": "hd1", "tint": "tn1", "hlights": "hl1", "tlights": "tl1", "brakes": "brk1", "susp": "sus0"}, "paint": {"c": 0xc4281c, "f": "brillant", "c2": null}, "wheels": {"m": "etoile5", "i": 18, "c": 0xc4c8ce}}],
	["mustang", 0x2244aa, {"p": {"spoiler": "sp2", "front": "fr2", "skirt": "sk2", "rear": "rr2", "arch": "ar2", "tips": "tp4", "hlights": "hl2", "tlights": "tl2", "brakes": "brk2", "susp": "sus2", "neon": "nn1", "tint": "tn2"}, "paint": {"c": 0x1f3a8a, "f": "nacre", "c2": 0x101114}, "wheels": {"m": "turbine", "i": 19, "c": 0x3a3d44}, "h": -4.0}],
	["bmw320d", 0x2244aa, {"p": {"spoiler": "sp3", "tips": "tp2", "rear": "rr1", "front": "fr1"}, "wrap": {"t": "bandes", "c": 0x101114}, "paint": {"c": 0xe8701c, "f": "mat", "c2": null}, "wheels": {"m": "grille", "i": 18, "c": 0xc8a030}}],
	["clio5", 0x2244aa, {"p": {"spoiler": "sp4", "tips": "tp3", "arch": "ar1", "hood": "hd1"}, "wrap": {"t": "carbone", "c": 0}, "paint": {"c": 0xeeeeee, "f": "metal", "c2": null}, "wheels": {"m": "rally", "i": 17, "c": 0xeeeeee}}],
	["a110", 0x2244aa, {"p": {"tips": "tp2", "tint": "tn3", "spoiler": "sp4"}, "wrap": {"t": "chrome", "c": 0}, "wheels": {"m": "concave", "i": 18, "c": 0x16171a}}],
	["p3008", 0x2244aa, {"p": {"spoiler": "sp2", "susp": "sus3", "skirt": "sk1"}, "wrap": {"t": "satin", "c": 0x3f8a4a}, "wheels": {"m": "multi10", "i": 18, "c": 0xb02020}}],
	["golf4", 0x2b3a5c, {"p": {"spoiler": "sp3", "front": "fr2", "rear": "rr2", "arch": "ar2", "susp": "sus2", "tint": "tn3", "tlights": "tl2"}, "paint": {"c": 0x7ad020, "f": "satin", "c2": 0x101114}, "wheels": {"m": "concave", "i": 17, "c": 0x6a4a2a}, "h": -5.0}],
]

var _studio: Node3D
var _camera: Camera3D


func plans() -> Dictionary:
	return {
		"tuning_planche": [11.0 * 60, _plan_planche],
		"tuning_details": [11.0 * 60, _plan_details],
		"tuning_menu": [11.0 * 60, _plan_menu.bind("Style", {"k": "part", "id": "sp3"})],
		"tuning_menu_peinture": [11.0 * 60, _plan_menu.bind("Peinture", {"k": "paint", "f": "nacre", "c": 0xe8701c, "c2": 0x101114})],
		"tuning_banc": [11.0 * 60, _plan_banc],
	}


func _preparer() -> void:
	if _studio:
		for c in _studio.get_children():
			if c is Carrosserie:
				c.free()
		_camera.fov = 24.0
		return
	_studio = Node3D.new()
	_studio.position = STUDIO
	jeu.add_child(_studio)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	sol.mesh = pm
	sol.material_override = MateriauxVoiture.uni(Color(0.4, 0.41, 0.42), 0.85)
	_studio.add_child(sol)
	_camera = Camera3D.new()
	_camera.fov = 24.0
	_camera.far = 300.0
	_studio.add_child(_camera)
	_camera.make_current()
	for c in jeu.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false


func _poser(ex: Array) -> Carrosserie:
	var c := Carrosserie.new()
	_studio.add_child(c)
	c.construire_modele(ex[0], RenduTuning.couleur(ex[1]))
	RenduTuning.appliquer(c, ReglesTuning.nettoyer(ex[2]))
	return c


func _photo(planche: Image, taille: Vector2i, case: Vector2i) -> void:
	await _attendre(4)
	var img := jeu.get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(taille.x, taille.y, Image.INTERPOLATE_LANCZOS)
	planche.blit_rect(img, Rect2i(Vector2i.ZERO, taille), case * taille)


## Sept voitures préparées, vues de l'avant, de l'arrière et de profil.
func _plan_planche() -> void:
	_preparer()
	var taille := Vector2i(640, 360)
	var planche := Image.create(taille.x * 3, taille.y * EXEMPLES.size(), false, Image.FORMAT_RGB8)
	for n in EXEMPLES.size():
		var c := _poser(EXEMPLES[n])
		var d := c.L * 2.2
		var k := 0
		for v: Vector3 in [Vector3(0.62, 0.24, 0.78), Vector3(0.62, 0.3, -0.78), Vector3(1.0, 0.12, 0.0)]:
			_camera.global_position = STUDIO + v.normalized() * d + Vector3(0, 0.45, 0)
			_camera.look_at(STUDIO + Vector3(0, 0.6, 0))
			await _photo(planche, taille, Vector2i(k, n))
			k += 1
		c.queue_free()
	planche.save_png(ProjectSettings.globalize_path("res://captures/tuning_planche_studio.png"))
	_poser(EXEMPLES[0])


## Gros plans : aileron, diffuseur, bouclier, élargisseur et jante, capot en carbone, becquet.
func _plan_details() -> void:
	_preparer()
	var taille := Vector2i(640, 360)
	var vues := [[1, Vector3(1.4, 1.3, -3.6), Vector3(0.2, 0.75, -1.9)], [1, Vector3(1.0, 0.45, -3.9), Vector3(0.0, 0.4, -2.0)], [1, Vector3(1.6, 0.8, 4.2), Vector3(0.25, 0.45, 2.0)],
		[1, Vector3(2.6, 0.7, 2.6), Vector3(0.8, 0.45, 1.3)], [3, Vector3(1.2, 2.0, 3.2), Vector3(0, 0.8, 1.0)], [3, Vector3(1.6, 1.9, -3.4), Vector3(0, 1.1, -1.4)],
		[2, Vector3(1.8, 1.5, -3.6), Vector3(0.1, 1.0, -1.9)], [2, Vector3(2.2, 0.6, 2.0), Vector3(0.8, 0.35, 1.35)], [6, Vector3(1.8, 1.5, -3.6), Vector3(0.0, 0.9, -1.5)]]
	var planche := Image.create(taille.x * 3, taille.y * 3, false, Image.FORMAT_RGB8)
	_camera.fov = 34.0
	for n in vues.size():
		var c := _poser(EXEMPLES[vues[n][0]])
		_camera.global_position = STUDIO + vues[n][1]
		_camera.look_at(STUDIO + vues[n][2])
		await _photo(planche, taille, Vector2i(n % 3, n / 3))
		c.queue_free()
	planche.save_png(ProjectSettings.globalize_path("res://captures/tuning_details_studio.png"))
	_poser(EXEMPLES[1])


func _golf_preparee() -> Tuning:
	var t := Tuning.de(jeu)
	Partie.argent = 42000.0
	t.carriere.changer_voiture({"id": "capture", "nom": "Volkswagen Golf GTI", "kind": "sport", "color": 0x2244aa, "model": "golfgti"})
	var z := Monde.zone("tune2")
	jeu.voiture.placer(Vector3(z.x, 0, float(z.z) + float(z.d)), 0.0)
	await _attendre(3)
	t.etat.cars["capture"] = ReglesTuning.nettoyer({"p": {"ecu": "ecu2", "adm": "adm2", "exh": "exh2", "front": "fr1", "susp": "sus2", "tint": "tn1"}, "wheels": {"m": "turbine", "i": 18, "c": 0x3a3d44}, "h": -3.0})
	t.appliquer()
	return t


func _plan_menu(onglet: String, it: Dictionary) -> void:
	var t := await _golf_preparee()
	var p := PanneauxTuning.menu(t, "tune2")
	p.montrer_onglet(onglet)
	var m: MenuTuning = p.get_meta("menu")
	if it.k == "paint":
		m.peinture = it.duplicate()
	m.essayer(it)
	await _attendre(12)


func _plan_banc() -> void:
	PanneauxTuning.banc(await _golf_preparee())
	await _attendre(130)
