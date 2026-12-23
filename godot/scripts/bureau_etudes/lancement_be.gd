class_name LancementBE
extends EcranBE
## Présentation d'un nouveau modèle (portage de js/22 showLaunch) : scène dans la pénombre, la voiture tourne, son nom paraît sous les
## flashs, puis « Le lendemain, la presse publie ses essais… » et le journal s'ouvre. « Passer » ou Échap y mènent tout de suite.

const FIN := 6.2

var modele := {}
var ecran: EcranMarque
var _t := 0.0
var _vue: Vue3dBE
var _nom: Label
var _infos: Label
var _suite_texte: Label
var _eclair: ColorRect
var _lecteur: AudioStreamPlayer
var _tache := -1
var _son: AudioStreamWAV


static func ouvrir(p_ecran: EcranMarque, m: Dictionary) -> LancementBE:
	var p := LancementBE.new()
	p.ecran = p_ecran
	p.car = p_ecran.car
	p.e = p_ecran.e
	p.modele = m
	p.titre = "Nouveau modèle"
	p.pause_jeu = true
	p._construire("%s présente" % p.e.G.co, 1150.0, 690.0)
	p._monter()
	p.ferme.connect(func() -> void:
		if is_instance_valid(p.ecran) and p.ecran.is_inside_tree():
			p.ecran.journal.call_deferred(m), CONNECT_ONE_SHOT)
	Interface.ouvrir(p)
	return p


func _monter() -> void:
	var scene := Control.new()
	scene.custom_minimum_size = Vector2(0, 500)
	scene.clip_contents = true
	corps().add_child(scene)
	_vue = Vue3dBE.new()
	_vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.add_child(_vue)
	_vue.scene_de_nuit()
	_vue.montrer(OutilsBE.conception(modele.snap))
	var bas := VBoxContainer.new()
	bas.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bas.offset_top = -132.0
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.add_child(bas)
	var mt: Dictionary = modele.met
	_nom = _texte(bas, str(modele.name), 46)
	_infos = _texte(bas, "%s · %s ch · %s km/h · %s" % [OutilsBE.t("BODY", mt.body).n, n(mt.P), n(mt.v), e.argent(modele.price)], 19)
	_suite_texte = _texte(bas, "Le lendemain, la presse publie ses essais…", 16)
	_eclair = ColorRect.new()
	_eclair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_eclair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eclair.color = Color(1, 1, 1, 0)
	scene.add_child(_eclair)
	_lecteur = AudioStreamPlayer.new()
	add_child(_lecteur)
	if DisplayServer.get_name() != "headless":
		_tache = WorkerThreadPool.add_task(func() -> void: _son = SonsLancementBE.new(11).lancement(), false, "Son du lancement")
	bouton_pied("Passer", fermer, true)


func _texte(o: Container, t: String, taille: int) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.modulate.a = 0.0
	o.add_child(l)
	return l


func _process(delta: float) -> void:
	super(delta)
	if _tache >= 0:                      # le rideau attend le son (une seconde environ)
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_lecteur.stream = _son
		_lecteur.play()
	_t += minf(delta, 0.1)
	_vue.eclairer(0.12 + 0.88 * smoothstep(SonsLancementBE.NOM - 0.4, SonsLancementBE.NOM + 0.3, _t))
	_nom.modulate.a = smoothstep(SonsLancementBE.NOM, SonsLancementBE.NOM + 0.15, _t)
	_infos.modulate.a = smoothstep(2.9, 3.3, _t)
	_suite_texte.modulate.a = 0.75 * smoothstep(4.7, 5.1, _t)
	var ec := 0.0
	for f: float in SonsLancementBE.FLASHS:
		if _t >= f and _t < f + 0.22:
			ec = maxf(ec, 0.42 * (1.0 - (_t - f) / 0.22))
	_eclair.color.a = ec
	if _t >= FIN:
		set_process(false)
		fermer()


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	super()
