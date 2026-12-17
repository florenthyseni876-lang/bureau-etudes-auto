class_name Hud
extends CanvasLayer
## Interface en jeu : argent et heure (haut gauche), compteur (bas droite, au volant), action possible et maintien
## de la touche (bas centre), notifications (haut centre), fiche de travail (droite), aide des touches (bas gauche).

var lbl_heure: Label
var lbl_argent: Label
var compteur: Compteur
var panneau_action: PanelContainer
var lbl_action: RichTextLabel
var barre_maintien: ProgressBar
var notifications: VBoxContainer
var panneau_fiche: PanelContainer
var lbl_fiche: RichTextLabel
var lbl_aide: Label
var panneau_perf: PanelContainer
var lbl_perf: Label
var _carte := ""
var panneau_jauge: PanelContainer
var jauge: Control


static func style_panneau(alpha: float = 0.78) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.09, alpha)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_border_width_all(1)
	return sb


func _ready() -> void:
	layer = 5
	# ── haut gauche : heure et argent ──
	var haut := PanelContainer.new()
	haut.add_theme_stylebox_override("panel", style_panneau())
	haut.position = Vector2(16, 16)
	add_child(haut)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	haut.add_child(hb)
	lbl_heure = Label.new()
	lbl_heure.add_theme_font_size_override("font_size", 20)
	hb.add_child(lbl_heure)
	lbl_argent = Label.new()
	lbl_argent.add_theme_font_size_override("font_size", 20)
	lbl_argent.add_theme_color_override("font_color", Color(0.55, 0.9, 0.55))
	hb.add_child(lbl_argent)
	# ── bas droite : compteur ──
	compteur = Compteur.new()
	compteur.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	compteur.offset_left = -240
	compteur.offset_top = -240
	compteur.offset_right = -16
	compteur.offset_bottom = -16
	add_child(compteur)
	# ── bas centre : action ──
	panneau_action = PanelContainer.new()
	panneau_action.add_theme_stylebox_override("panel", style_panneau(0.85))
	panneau_action.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panneau_action.offset_left = -300
	panneau_action.offset_right = 300
	panneau_action.offset_top = -120
	panneau_action.offset_bottom = -60
	add_child(panneau_action)
	var vb := VBoxContainer.new()
	panneau_action.add_child(vb)
	lbl_action = RichTextLabel.new()
	lbl_action.bbcode_enabled = true
	lbl_action.fit_content = true
	lbl_action.scroll_active = false
	lbl_action.add_theme_font_size_override("normal_font_size", 18)
	lbl_action.add_theme_font_size_override("bold_font_size", 18)
	vb.add_child(lbl_action)
	barre_maintien = ProgressBar.new()
	barre_maintien.custom_minimum_size = Vector2(0, 8)
	barre_maintien.show_percentage = false
	barre_maintien.max_value = 1.0
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(1, 1, 1, 0.12)
	fond.set_corner_radius_all(4)
	var plein := StyleBoxFlat.new()
	plein.bg_color = Color(0.98, 0.72, 0.25)
	plein.set_corner_radius_all(4)
	barre_maintien.add_theme_stylebox_override("background", fond)
	barre_maintien.add_theme_stylebox_override("fill", plein)
	vb.add_child(barre_maintien)
	panneau_action.visible = false
	# ── haut centre : notifications ──
	notifications = VBoxContainer.new()
	notifications.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	notifications.offset_left = -320
	notifications.offset_right = 320
	notifications.offset_top = 16
	notifications.alignment = BoxContainer.ALIGNMENT_BEGIN
	notifications.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(notifications)
	# ── droite : fiche de travail ──
	panneau_fiche = PanelContainer.new()
	panneau_fiche.add_theme_stylebox_override("panel", style_panneau())
	panneau_fiche.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panneau_fiche.offset_left = -330
	panneau_fiche.offset_right = -16
	panneau_fiche.offset_top = 16
	add_child(panneau_fiche)
	lbl_fiche = RichTextLabel.new()
	lbl_fiche.bbcode_enabled = true
	lbl_fiche.fit_content = true
	lbl_fiche.scroll_active = false
	lbl_fiche.custom_minimum_size = Vector2(290, 0)
	lbl_fiche.add_theme_font_size_override("normal_font_size", 15)
	lbl_fiche.add_theme_font_size_override("bold_font_size", 16)
	panneau_fiche.add_child(lbl_fiche)
	panneau_fiche.visible = false
	# ── gauche : jauge d'huile (remplissage, contrôle) ──
	panneau_jauge = PanelContainer.new()
	panneau_jauge.add_theme_stylebox_override("panel", style_panneau(0.85))
	panneau_jauge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	panneau_jauge.offset_left = 16
	panneau_jauge.offset_right = 196
	panneau_jauge.offset_top = -150
	panneau_jauge.offset_bottom = 150
	add_child(panneau_jauge)
	jauge = JaugeHuile.new()
	panneau_jauge.add_child(jauge)
	panneau_jauge.visible = false
	# ── bas gauche : aide des touches ──
	lbl_aide = Label.new()
	lbl_aide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	lbl_aide.offset_left = 16
	lbl_aide.offset_top = -40
	lbl_aide.offset_bottom = -14
	lbl_aide.offset_right = 900
	lbl_aide.add_theme_font_size_override("font_size", 14)
	lbl_aide.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	lbl_aide.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	lbl_aide.add_theme_constant_override("shadow_offset_x", 1)
	lbl_aide.add_theme_constant_override("shadow_offset_y", 1)
	add_child(lbl_aide)
	# ── sous l'heure : compteur de performances (F3) ──
	panneau_perf = PanelContainer.new()
	panneau_perf.add_theme_stylebox_override("panel", style_panneau(0.7))
	panneau_perf.position = Vector2(16, 64)
	add_child(panneau_perf)
	lbl_perf = Label.new()
	lbl_perf.add_theme_font_size_override("font_size", 14)
	lbl_perf.add_theme_color_override("font_color", Color(0.75, 0.95, 0.75))
	panneau_perf.add_child(lbl_perf)
	panneau_perf.visible = false
	_carte = RenderingServer.get_video_adapter_name()
	if _carte == "":
		_carte = "(sans carte graphique : mode sans fenêtre)"
	Etat.message.connect(notifier)


func _process(_delta: float) -> void:
	lbl_heure.text = "Jour %d · %s" % [Etat.jour, Etat.heure_texte()]
	lbl_argent.text = Etat.euros(Etat.argent)


## Compteur de performances : images par seconde, temps d'image, carte graphique, rendu et qualité actifs.
func regler_performances(visible_: bool) -> void:
	panneau_perf.visible = visible_
	if not visible_:
		return
	var fps := Engine.get_frames_per_second()
	var ms := 1000.0 / maxf(fps, 0.001)
	lbl_perf.text = "%d images/s · %s ms par image\n%s\nRendu %s · qualité %s · %d appels de rendu" % [
		fps, String.num(ms, 1).replace(".", ","), _carte,
		"Forward+" if RenderingServer.get_current_rendering_method() == "forward_plus" else "Compatibility",
		Reglages.QUALITES[Reglages.qualite],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]


func regler_compteur(voiture: Voiture) -> void:
	compteur.visible = voiture != null
	if voiture:
		var g := voiture.physique.gmp
		compteur.regler(voiture.vitesse_kmh(), g.rpm, g.rouge, voiture.rapport_texte())


## Affiche l'action possible (texte BBCode) et la progression d'un maintien (−1 : pas de barre).
func regler_action(texte: String, progression: float = -1.0) -> void:
	panneau_action.visible = texte != ""
	lbl_action.text = "[center]%s[/center]" % texte
	barre_maintien.visible = progression >= 0.0
	barre_maintien.value = maxf(progression, 0.0)


func regler_fiche(texte: String) -> void:
	panneau_fiche.visible = texte != ""
	lbl_fiche.text = texte


func regler_aide(texte: String) -> void:
	lbl_aide.text = texte


## Notification qui s'efface seule.
func notifier(texte: String, genre: String = "info") -> void:
	var p := PanelContainer.new()
	var sb := style_panneau(0.88)
	sb.border_color = {"bien": Color(0.4, 0.85, 0.45), "attention": Color(0.95, 0.6, 0.2)}.get(genre, Color(0.5, 0.7, 0.95))
	sb.border_width_left = 4
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.text = texte
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 17)
	p.add_child(l)
	notifications.add_child(p)
	while notifications.get_child_count() > 4:
		notifications.get_child(0).queue_free()
		notifications.remove_child(notifications.get_child(0))
	var tw := p.create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
