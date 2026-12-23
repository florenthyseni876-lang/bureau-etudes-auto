class_name PanneauEntretien
extends Panneau
## L'entretien d'embauche face au candidat (js/60, scène d'entretien) : la caméra s'assoit devant lui, le dialogue tient à droite de
## l'écran. La vue du joueur revient à la fin, de quelque façon que l'entretien se termine.

var iv: Entretien
var _camera: Camera3D
var _t := 0.0
var _visage: Node3D
var _yeux: Array[Node3D] = []
var _sourcils: Array[Node3D] = []
var _bouche: Array[Node3D] = []


static func creer_pour(p_iv: Entretien, p_titre: String, sous_titre: String) -> PanneauEntretien:
	var p := PanneauEntretien.new()
	p.iv = p_iv
	p.titre = p_titre
	p._construire(sous_titre, 600.0, 640.0)
	(p.get_child(0) as ColorRect).color.a = 0.0       # on voit la personne à qui l'on parle
	return p


func _dimensionner() -> void:
	super()
	if is_inside_tree():
		var ecran := size if size.x > 0.0 else get_viewport_rect().size
		_fenetre.position.x = ecran.x - _fenetre.size.x - ecran.x * 0.03


func _jeu() -> Jeu:
	return iv.eq.carriere.jeu


## Le candidat, une fois arrivé près du bureau ; null s'il n'est pas affiché (joueur loin du garage).
func candidat() -> Personnage:
	return iv.eq.personnage(str(iv.rdv.id))


func _process(delta: float) -> void:
	super(delta)
	_t += delta
	var c := candidat()
	if c == null or _jeu() == null:
		return
	if _camera == null:
		_camera = Camera3D.new()
		_camera.near = 0.05
		_camera.fov = 42.0
		_camera.h_offset = 0.34           # le visage tombe à gauche du dialogue
		_jeu().add_child(_camera)
		_dessiner_visage(c)
	var tete := c.to_global(Vector3(0, 1.22, 0))
	var vers := iv.eq._regard(iv.zid, "seat", 0) - c.global_position
	vers.y = 0.0
	vers = vers.normalized()
	# à hauteur d'yeux, de l'autre côté du bureau ; une respiration à peine visible
	_camera.global_position = tete + vers * 1.8 + Vector3(0, 0.1 + sin(_t * 1.1) * 0.004, 0)
	_camera.look_at(tete - Vector3(0, 0.1, 0))
	_animer_visage()
	if not _camera.is_current():
		_camera.make_current()


## De près, la silhouette du jeu a besoin de traits : yeux, sourcils, nez, bouche. Ils ne restent que le temps de l'entretien.
func _dessiner_visage(c: Personnage) -> void:
	if not c.has_node("Buste"):
		return
	_visage = Node3D.new()
	_visage.position = Vector3(0, 0.76, 0)
	c.get_node("Buste").add_child(_visage)
	var ap: Dictionary = iv.cv.ap
	var teinte := func(k: String, defaut: int) -> Color: return Color.hex((int(ap.get(k, defaut)) << 8) | 0xff)
	var peau: Color = teinte.call("skin", 0xe6b48a)
	var poils: Color = (teinte.call("hair", 0x3a2616) as Color).darkened(0.15)
	var blanc := Outils3D.materiau(Color(0.93, 0.92, 0.9), 0.4)
	var iris := Outils3D.materiau(Color(0.12, 0.09, 0.07), 0.3)
	for s: float in [-1.0, 1.0]:
		var oeil := Node3D.new()
		oeil.position = Vector3(s * 0.043, 0.018, 0.106)
		oeil.rotation.y = s * 0.3
		_visage.add_child(oeil)
		Outils3D.boite(oeil, Vector3(0.034, 0.017, 0.012), Vector3.ZERO, blanc)
		Outils3D.boite(oeil, Vector3(0.014, 0.016, 0.005), Vector3(-s * 0.002, 0, 0.0055), iris)
		_yeux.append(oeil)
		_sourcils.append(Outils3D.boite(_visage, Vector3(0.044, 0.009, 0.014), Vector3(s * 0.043, 0.044, 0.108), Outils3D.materiau(poils, 0.9)))
		_bouche.append(Outils3D.boite(_visage, Vector3(0.026, 0.009, 0.01), Vector3(s * 0.012, -0.058, 0.108), Outils3D.materiau(peau.darkened(0.45), 0.7)))
		Outils3D.boite(_visage, Vector3(0.02, 0.045, 0.035), Vector3(s * 0.12, 0.0, 0.0), Outils3D.materiau(peau, 0.8))      # oreilles
	Outils3D.boite(_visage, Vector3(0.022, 0.038, 0.03), Vector3(0, -0.014, 0.122), Outils3D.materiau(peau.darkened(0.08), 0.8))


## L'humeur se lit sur le visage : coins de la bouche et sourcils ; il cligne des yeux.
func _animer_visage() -> void:
	if _visage == null or not is_instance_valid(_visage):
		return
	var h := clampf((iv.humeur - 45.0) / 35.0, -1.0, 1.0)
	var cligne := fmod(_t + 1.3, 3.7) < 0.12
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_bouche[i].rotation.z = s * h * 0.45
		_sourcils[i].rotation.z = -s * minf(0.0, h) * -0.45 - s * maxf(0.0, h) * 0.1
		_sourcils[i].position.y = 0.044 + maxf(0.0, h) * 0.005
		_yeux[i].scale.y = 0.12 if cligne else 1.0


func _exit_tree() -> void:
	super()
	if _visage and is_instance_valid(_visage):
		_visage.queue_free()
	if _camera == null:
		return
	# un échange chasse l'autre : on ne rend la vue que si aucun autre entretien ne l'a déjà prise
	if _camera.is_current() and is_instance_valid(_jeu()) and is_instance_valid(_jeu().camera):
		_jeu().camera.make_current()
	_camera.queue_free()
	_camera = null
