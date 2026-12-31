class_name EcranDemarrage
extends CanvasLayer
## Premier écran du jeu (scène principale) : le titre tout de suite, puis une barre qui avance vraiment.
## 1. les scripts sont lus dans un autre fil : la fenêtre reste vivante et se ferme quand on veut. Ce fil est le nôtre, pas celui de
##    ResourceLoader.load_threaded_request : Godot 4.7.2 y perd ses jetons de lecture (une vingtaine d'objets jamais rendus), et quitter
##    pendant la lecture lui retirait les fichiers sous les pieds ;
## 2. la partie se bâtit par étapes (Jeu.etape), avec une image entre deux.
## « Nouvelle partie » passe par le même écran (`par_dessus`) : il couvre l'ancienne partie, la libère, puis bâtit l'autre.
##
## Ce script est lu avant tout le reste : il ne nomme aucune classe du jeu (ni Jeu, ni Panneau), sinon Godot les lirait toutes avant la
## première image. Même règle pour les scripts chargés d'office (project.godot, [autoload]) : test plateforme « Démarrage ».

const SCENE := "res://scenes/jeu.tscn"
const IMAGES_S := 30                ## pendant la lecture : une barre n'a pas besoin de plus, le processeur sert à lire
const PART_LECTURE := 0.45          ## part de la barre pour la lecture des scripts, le reste pour la construction

var barre: ProgressBar
var texte: Label
var jeu: Node
var ancienne: Node                  ## partie à libérer avant de bâtir la nouvelle
var _total := 1
var _scripts: Array[String] = []
var _lus := 0
var _part_lecture := PART_LECTURE
var _fil: Thread
var _images_max := 0
var _aveugle: Camera3D
var _matieres: Array[Material] = []   ## celles de l'ancienne partie : leurs programmes graphiques partiraient avec elles


## Remplace la partie `p_ancienne` par une neuve.
static func par_dessus(p_ancienne: Node) -> void:
	var arbre := p_ancienne.get_tree()
	var e := EcranDemarrage.new()
	e.ancienne = p_ancienne
	p_ancienne.process_mode = Node.PROCESS_MODE_DISABLED
	e._matieres = _matieres_de(p_ancienne)
	arbre.root.disable_3d = true        # plus rien à dessiner derrière le titre
	arbre.root.add_child(e)
	arbre.current_scene = e             # l'ancienne n'est plus la partie en cours : fermer la fenêtre ne l'enregistre plus
	arbre.paused = false


## Matières affichées sous `racine` (des ressources, aucun nœud). Gardées jusqu'à ce que la nouvelle partie soit à l'écran : le moteur
## jette les programmes d'une matière libérée, et il fallait refaire les mêmes pour la même ville, image figée.
static func _matieres_de(racine: Node) -> Array[Material]:
	var vues := {}
	for n: Node in racine.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		vues[g.material_override] = true
		vues[g.material_overlay] = true
		var m: Mesh = null
		if g is MeshInstance3D:
			m = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			m = (g as MultiMeshInstance3D).multimesh.mesh
		for i in (m.get_surface_count() if m else 0):
			vues[m.surface_get_material(i)] = true
			if g is MeshInstance3D:
				vues[(g as MeshInstance3D).get_surface_override_material(i)] = true
	vues.erase(null)
	var l: Array[Material] = []
	l.assign(vues.keys())
	return l


func _ready() -> void:
	name = "Demarrage"
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	var fond := ColorRect.new()
	fond.color = Color(0.039, 0.047, 0.067)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var titre := TextureRect.new()           # la même image que celle montrée par le moteur juste avant : rien ne saute
	titre.texture = load("res://demarrage.png")
	titre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	titre.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	titre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(titre)
	texte = Label.new()
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.add_theme_font_size_override("font_size", 20)
	texte.add_theme_color_override("font_color", Color(0.72, 0.75, 0.8))
	texte.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	texte.offset_left = -400.0
	texte.offset_right = 400.0
	texte.offset_top = 42.0
	texte.offset_bottom = 72.0
	add_child(texte)
	barre = ProgressBar.new()
	barre.show_percentage = false
	barre.max_value = 1.0
	barre.step = 0.001
	for s: Array in [["background", Color(1, 1, 1, 0.12)], ["fill", Color(0.98, 0.72, 0.25)]]:
		var st := StyleBoxFlat.new()
		st.bg_color = s[1]
		st.set_corner_radius_all(3)
		barre.add_theme_stylebox_override(s[0], st)
	barre.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	barre.offset_left = -180.0
	barre.offset_right = 180.0
	barre.offset_top = 88.0
	barre.offset_bottom = 94.0
	add_child(barre)
	dire("Lecture du jeu…" if ancienne == null else "Nouvelle partie…", 0.0)
	_charger()


func dire(quoi: String, part: float) -> void:
	texte.text = quoi
	barre.value = maxf(barre.value, part)


func _charger() -> void:
	var lancement := ancienne == null
	for c: Dictionary in ProjectSettings.get_global_class_list():
		_scripts.append(str(c.path))
	_total = maxi(1, _scripts.size())
	await get_tree().process_frame
	await get_tree().process_frame             # le titre est à l'écran
	if ancienne:
		_part_lecture = 0.05                    # tout est déjà lu
		ancienne.queue_free()
		while is_instance_valid(ancienne):
			await get_tree().process_frame
	_images_max = Engine.max_fps
	Engine.max_fps = IMAGES_S
	_fil = Thread.new()
	_fil.start(func() -> Resource: return load(SCENE))
	while _fil.is_alive():
		_compter()
		await get_tree().process_frame
	var scene := _finir_lecture() as PackedScene
	if scene == null:
		dire("Le jeu n'a pas pu se charger : réinstallez-le ou vérifiez ses fichiers.", 0.0)
		return
	# rien à dessiner derrière ce titre tant que la partie n'est pas bâtie
	if lancement:
		_ouvrir_l_aveugle()
	else:
		get_viewport().disable_3d = true        # les programmes de l'ancienne partie servent encore
	jeu = scene.instantiate()
	jeu.set("etape", _etape)
	jeu.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().root.add_child(jeu)
	get_tree().current_scene = jeu
	if not jeu.get("pret"):
		await jeu.fini
	jeu.process_mode = Node.PROCESS_MODE_INHERIT
	get_viewport().disable_3d = false
	if _aveugle:
		if _aveugle.current:                    # sinon la caméra du menu ou du jeu a déjà pris la main
			(jeu.get("camera") as Camera3D).make_current()
		_aveugle.queue_free()
	dire("Presque prêt…", 1.0)
	for i in 3:                                 # le menu s'ouvre et la ville se dessine une première fois
		await get_tree().process_frame
	queue_free()


## Caméra qui ne voit rien, pendant la construction : la 3D coupée, le moteur ne préparait ses programmes qu'à la fin, d'un bloc, et
## la barre restait figée ; allumée, il les prépare sur les autres cœurs à mesure que la ville se bâtit.
func _ouvrir_l_aveugle() -> void:
	_aveugle = Camera3D.new()
	_aveugle.position.y = -5000.0
	_aveugle.far = 1.0
	_aveugle.environment = Environment.new()   # ni ciel ni effets : une image vide ne coûte presque rien
	add_child(_aveugle)
	_aveugle.make_current()
	get_viewport().scaling_3d_scale = 0.25      # Jeu.appliquer_qualite remet la bonne à la fin de la construction


func _finir_lecture() -> Resource:
	if _fil == null:
		return null
	var lu: Resource = _fil.wait_to_finish()
	_fil = null
	Engine.max_fps = _images_max
	return lu


## Fermeture pendant la lecture, par la fenêtre ou par le moteur (--quit-after) : on ne part pas avant la fin du fil.
func _exit_tree() -> void:
	_finir_lecture()


## Part des scripts du jeu déjà lus : un vrai compte, pas une minuterie.
func _compter() -> void:
	_scripts = _scripts.filter(func(f: String) -> bool: return not ResourceLoader.has_cached(f))
	_lus = _total - _scripts.size()
	dire(texte.text, _part_lecture * float(_lus) / float(_total))


## Appelé par Jeu entre deux étapes de sa construction : affiche la suivante, puis laisse passer une image.
func _etape(quoi: String, part: float) -> void:
	if _aveugle:
		_aveugle.make_current()                 # la caméra du jeu a pu prendre la main à l'étape précédente
	dire(quoi, _part_lecture + (1.0 - _part_lecture) * part)
	await get_tree().process_frame
	await get_tree().process_frame
