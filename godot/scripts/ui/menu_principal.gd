class_name MenuPrincipal
extends CanvasLayer
## Menu principal, au lancement du jeu : continuer, nouvelle partie, carrière de constructeur, réglages, succès, crédits, quitter. Le fond est la ville
## elle-même, filmée lentement devant le Garage du Coin ; le jeu est en pause dessous. Souris, clavier ou manette.

static var TITRE := VersionJeu.nom()
const SOUS_TITRE := "Carrière de mécanicien"

static var passer := false            ## vrai : la scène se recharge pour une nouvelle partie, on ne remontre pas le menu

var jeu: Jeu
var _racine: Control
var _boutons: VBoxContainer
var _camera: Camera3D
var _caches: Array[Node] = []         ## interfaces cachées tant que le menu est là
var _t := 0.0


static func ouvrir(p_jeu: Jeu) -> MenuPrincipal:
	var m := MenuPrincipal.new()
	m.jeu = p_jeu
	p_jeu.add_child(m)
	return m


func _ready() -> void:
	name = "MenuPrincipal"
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	jeu.menu.suspendu = true
	_camera = Camera3D.new()
	_camera.fov = 52.0
	add_child(_camera)
	_camera.current = true
	_filmer()
	for n in jeu.find_children("*", "CanvasLayer", true, false):
		if n != self and n != jeu.menu and (n as CanvasLayer).visible:
			(n as CanvasLayer).visible = false
			_caches.append(n)
	_racine = Control.new()
	_racine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_racine.theme = Interface.theme_jeu
	add_child(_racine)
	# voile dégradé à gauche : le texte se lit, la ville reste visible à droite
	var voile := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.03, 0.04, 0.06, 0.94), Color(0.03, 0.04, 0.06, 0.8), Color(0.03, 0.04, 0.06, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.32, 0.72])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	voile.texture = gt
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(voile)
	var colonne := VBoxContainer.new()
	colonne.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	colonne.offset_left = 72
	colonne.offset_right = 452
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.add_theme_constant_override("separation", 6)
	_racine.add_child(colonne)
	var titre := Label.new()
	titre.text = TITRE
	titre.add_theme_font_size_override("font_size", 40)
	colonne.add_child(titre)
	var sous := Label.new()
	sous.text = SOUS_TITRE
	sous.add_theme_font_size_override("font_size", 20)
	sous.add_theme_color_override("font_color", Interface.COULEUR_ACCENT)
	colonne.add_child(sous)
	var vide := Control.new()
	vide.custom_minimum_size = Vector2(0, 12)
	colonne.add_child(vide)
	_boutons = VBoxContainer.new()
	_boutons.add_theme_constant_override("separation", 5)
	colonne.add_child(_boutons)
	var r := Sauvegarde.resume()
	if not r.is_empty():
		_bouton("Continuer", fermer)
		var l := Label.new()
		l.text = "Jour %d · %s%s" % [r.jour, Partie.euros(r.argent), " · enregistrée le " + _date(r.date) if r.date != "" else ""]
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
		_boutons.add_child(l)
	_bouton("Nouvelle partie", func() -> void:
		if Sauvegarde.existe():
			nouvelle_partie(jeu)
		else:
			fermer())       # rien n'est enregistré : la partie chargée dessous est déjà neuve
	_bouton("Carrière de constructeur", func() -> void: ConstructeurBE.menu(jeu.get_meta("carriere")))
	_bouton("Bureau d'études (mode libre)", func() -> void: EcranConception.ouvrir_libre(jeu.get_meta("carriere"), true))
	_bouton("Jouer à deux", func() -> void:
		var s := jeu.get_node("PartieADeux") as PartieADeux
		fermer()
		PanneauxReseau.ouvrir(s))
	_bouton("Réglages", func() -> void:
		_racine.visible = false
		jeu.menu.ouvrir_reglages(func() -> void:
			_racine.visible = true
			reprendre_focus()))
	_bouton("Succès", func() -> void: _panneau(PanneauxPlateforme.succes(jeu)))
	_bouton("Crédits", func() -> void: _panneau(PanneauxPlateforme.credits()))
	_bouton("Signaler un problème", func() -> void: _panneau(Signalement.panneau()))
	_bouton("Quitter", func() -> void: Fermeture.quitter(get_tree()))
	var version := Label.new()
	version.text = "Version " + VersionJeu.texte()
	version.add_theme_font_size_override("font_size", 13)
	version.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 14)      # à gauche, elle toucherait « Quitter » sur un petit écran
	_racine.add_child(version)
	Interface.panneau_ferme.connect(_panneau_ferme)
	reprendre_focus.call_deferred()
	Signalement.proposer_apres_arret.call_deferred()


func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 36)           # dix boutons, même en très grande interface
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(action)
	_boutons.add_child(b)
	return b


## « 2026-12-22 14:05:10 » → « 22/12/2026 à 14:05 ».
static func _date(d: String) -> String:
	return "%s/%s/%s à %s" % [d.substr(8, 2), d.substr(5, 2), d.substr(0, 4), d.substr(11, 5)] if d.length() >= 16 else d


func _panneau(p: Panneau) -> void:
	Interface.ouvrir(p)


func _panneau_ferme(_p: Control) -> void:
	if Interface.panneau_actif() == null:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		reprendre_focus.call_deferred()


func reprendre_focus() -> void:
	if is_inside_tree() and _racine.visible:
		for b in _boutons.get_children():
			if b is Button:
				(b as Button).grab_focus()
				return


## Nouvelle partie, après accord s'il y a déjà une partie : l'ancienne est rangée à côté, pas effacée.
static func nouvelle_partie(p_jeu: Jeu) -> void:
	if not Sauvegarde.existe():
		_recommencer(p_jeu)
		return
	var r := Sauvegarde.resume()
	var p := Panneau.creer("Nouvelle partie ?", "", 620.0, 300.0)
	p.texte(p.corps(), "Votre partie en cours (jour %d, %s) sera remplacée. Une copie est gardée à côté du fichier de sauvegarde, jusqu'à la prochaine nouvelle partie." % [
		r.get("jour", 1), Partie.euros(r.get("argent", 0.0))])
	p.bouton_pied("Annuler", p.fermer, true)
	p.bouton_pied("Recommencer à zéro", func() -> void:
		p.fermer()
		_recommencer(p_jeu))
	Interface.ouvrir(p)


## Range la partie en cours à côté et repart de zéro.
static func _ranger(p_jeu: Jeu) -> void:
	(p_jeu.get_node("PartieADeux") as PartieADeux).quitter()      # chez l'autre : notre propre partie revient avant d'être rangée
	Sauvegarde.mettre_de_cote()
	Sauvegarde.trop_recente = false
	Partie.reinitialiser()


static func _recommencer(p_jeu: Jeu) -> void:
	_ranger(p_jeu)
	passer = true
	var arbre := p_jeu.get_tree()
	arbre.paused = false
	arbre.reload_current_scene()


func fermer() -> void:
	for n in _caches:
		if is_instance_valid(n):
			(n as CanvasLayer).visible = true
	jeu.menu.suspendu = false
	jeu.camera.current = true
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


## Lent travelling devant le garage.
func _filmer() -> void:
	# au-dessus de la chaussée, sur la file d'en face ; le garage tient la moitié droite de l'image
	_camera.position = Vector3(-55.0 + sin(_t * 0.05) * 7.0, 3.6 + sin(_t * 0.07) * 0.5, -5.5)
	_camera.look_at(Vector3(-66.0 + sin(_t * 0.05) * 3.0, 2.6, 12.0))
	_camera.rotate_object_local(Vector3.UP, 0.26)
	if Carte.instance and Carte.instance.faisceau:
		Carte.instance.faisceau.visible = false       # la carte le remontre dès que la partie commence


func _process(delta: float) -> void:
	_t += delta
	_filmer()
