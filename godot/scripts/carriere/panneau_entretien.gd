class_name PanneauEntretien
extends Panneau
## L'entretien d'embauche face au candidat (js/60, scène d'entretien) : la caméra s'assoit devant lui, le dialogue tient à droite de
## l'écran. La vue du joueur revient à la fin, de quelque façon que l'entretien se termine.

var iv: Entretien
var _camera: Camera3D
var _t := 0.0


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
		_jeu().add_child(_camera)
	var tete := c.yeux() * Vector3(0, 1, 0) + c.global_position * Vector3(1, 0, 1)
	var vers := iv.eq._regard(iv.zid, "seat", 0) - c.global_position
	vers.y = 0.0
	vers = vers.normalized()
	# à hauteur d'yeux, de l'autre côté du bureau ; une respiration à peine visible
	_camera.global_position = tete + vers * 1.8 + Vector3(0, 0.2 + sin(_t * 1.1) * 0.004, 0)
	_camera.look_at(tete - Vector3(0, 0.1, 0))
	# le visage tombe au milieu de ce que le dialogue laisse libre, quelle que soit la taille de l'écran
	var ecran := get_viewport_rect().size
	_camera.h_offset = 1.8 * tan(deg_to_rad(_camera.fov * 0.5)) * ecran.x / ecran.y * (1.0 - clampf(_fenetre.position.x / ecran.x, 0.0, 1.0))
	c.humeur = clampf((iv.humeur - 45.0) / 35.0, -1.0, 1.0)      # l'humeur se lit sur le visage
	if not _camera.is_current():
		_camera.make_current()


func _exit_tree() -> void:
	super()
	if _camera == null:
		return
	# un échange chasse l'autre : on ne rend la vue que si aucun autre entretien ne l'a déjà prise
	if _camera.is_current() and is_instance_valid(_jeu()) and is_instance_valid(_jeu().camera):
		_jeu().camera.make_current()
	_camera.queue_free()
	_camera = null
