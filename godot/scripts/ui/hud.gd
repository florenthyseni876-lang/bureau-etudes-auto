class_name Hud
extends CanvasLayer
## Interface en jeu : argent et heure (haut gauche), compteur (bas droite, au volant), action possible et maintien
## de la touche (bas centre), notifications (haut centre), fiche de travail (droite), aide des touches (bas gauche).

## Haut de la fiche d'objectifs (à droite) : sous la mini-carte (Carte.TAILLE_MINI = 170 px, à 16 px du bord) et la
## ligne de guidage qui la suit (52 px).
const HAUT_FICHE := 16.0 + 170.0 + 52.0
## Vue intérieure : la droite de l'écran est au rétroviseur et à la route. Le guidage et la fiche passent à gauche, sous l'heure.
const HAUT_GAUCHE := 64.0
const BAS_MINI := 48.0             ## la mini-carte y est en bas à gauche, au-dessus de l'aide des touches
var interieur := false             ## au volant, vue intérieure
var aide_entiere := false          ## touche I au volant : l'aide complète même en roulant
var _arret := 0.0                  ## depuis combien de temps la voiture est arrêtée (s)
var lbl_heure: Label
var lbl_argent: Label
var compteur: Compteur
var panneau_action: PanelContainer
var lbl_action: RichTextLabel
var barre_maintien: ProgressBar
var panneau_fiche: PanelContainer
var lbl_fiche: RichTextLabel
var _fiche_dite := ""
var _fiche_place := 0.0
var _fiche_essai := 0         ## écriture retenue : 0 à 2, de plus en plus petite ; 3 à 5, sans les étapes déjà faites
var _fiche_taille := 0
var _fiche_lignes := 0
var lbl_aide: Label
var panneau_perf: PanelContainer
var lbl_perf: Label
var lbl_ami: Label                 ## où est l'autre joueur (jeu à deux)
var _carte := ""
var panneau_jauge: PanelContainer
var jauge: Control


static func style_panneau(alpha: float = 0.78) -> StyleBoxFlat:
	return Interface.style_panneau(alpha)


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
	# ── droite : fiche de travail ──
	panneau_fiche = PanelContainer.new()
	panneau_fiche.add_theme_stylebox_override("panel", style_panneau())
	panneau_fiche.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panneau_fiche.offset_left = -330
	panneau_fiche.offset_right = -16
	panneau_fiche.offset_top = HAUT_FICHE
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
	panneau_perf.add_to_group("hud_gauche")
	add_child(panneau_perf)
	lbl_perf = Label.new()
	lbl_perf.add_theme_font_size_override("font_size", 14)
	lbl_perf.add_theme_color_override("font_color", Color(0.75, 0.95, 0.75))
	panneau_perf.add_child(lbl_perf)
	panneau_perf.visible = false
	_carte = RenderingServer.get_video_adapter_name()
	if _carte == "":
		_carte = "(sans carte graphique : mode sans fenêtre)"


## Jeu à deux : où est l'autre joueur, sous l'heure ("" : on joue seul).
func regler_ami(texte: String) -> void:
	if lbl_ami == null:
		if texte == "":
			return
		var p := PanelContainer.new()
		p.name = "Ami"
		p.add_theme_stylebox_override("panel", style_panneau())
		p.position = Vector2(16, 64)
		p.add_to_group("hud_gauche")
		add_child(p)
		lbl_ami = Label.new()
		lbl_ami.add_theme_font_size_override("font_size", 16)
		lbl_ami.add_theme_color_override("font_color", Color("8dffb0"))
		p.add_child(lbl_ami)
	lbl_ami.text = texte
	(lbl_ami.get_parent() as Control).visible = texte != ""
	panneau_perf.position.y = 64.0 if texte == "" else 110.0


func _process(_delta: float) -> void:
	var arret := Partie.horloge_arretee() and not Partie.temps_fige      # une fenêtre est ouverte : on voit que lire ne coûte rien
	lbl_heure.text = "Jour %d · %s%s" % [Partie.jour, Partie.heure_texte(), " (arrêtée)" if arret else ""]
	lbl_heure.self_modulate.a = 0.6 if arret else 1.0
	lbl_argent.text = Partie.euros(Partie.argent)
	lbl_argent.self_modulate = Color(1.7, 0.6, 0.6) if Partie.argent < 0.0 else Color.WHITE      # à découvert : en rouge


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
		compteur.pleins_phares = voiture.pleins_phares
		compteur.regler(voiture.vitesse_kmh(), g.rpm, g.rouge, voiture.rapport_texte())


## Affiche l'action possible (texte BBCode) et la progression d'un maintien (−1 : pas de barre).
func regler_action(texte: String, progression: float = -1.0) -> void:
	texte = Interface.accorder(texte)
	panneau_action.visible = texte != ""
	lbl_action.text = "[center]%s[/center]" % texte
	barre_maintien.visible = progression >= 0.0
	barre_maintien.value = maxf(progression, 0.0)


## La fiche tient toujours dans l'écran : trop longue, elle s'écrit plus petit, puis sans les étapes déjà faites.
func regler_fiche(texte: String) -> void:
	texte = Interface.accorder(texte)
	if interieur and not aide_entiere and _arret < 1.0:
		texte = courte(texte)
	panneau_fiche.visible = texte != ""
	var place: float = panneau_fiche.get_viewport_rect().size.y - BAS_MINI - Carte.TAILLE_MINI - 8.0 - panneau_fiche.position.y - 24.0 if interieur else (compteur.global_position.y if compteur.visible else compteur.get_viewport_rect().size.y) - HAUT_FICHE - 24.0
	if texte == _fiche_dite and is_equal_approx(place, _fiche_place):
		return
	_fiche_dite = texte
	# chaque essai refait la mise en page (3 ms) : on repart de l'écriture qui convenait, sauf si le texte a raccourci
	var lignes := texte.count("\n")
	if lignes < _fiche_lignes or not is_equal_approx(place, _fiche_place):
		_fiche_essai = 0
	_fiche_lignes = lignes
	_fiche_place = place
	while true:
		var taille: int = [15, 14, 13][_fiche_essai % 3]
		if taille != _fiche_taille:
			_fiche_taille = taille
			lbl_fiche.add_theme_font_size_override("normal_font_size", taille)
			lbl_fiche.add_theme_font_size_override("italics_font_size", taille)
			lbl_fiche.add_theme_font_size_override("bold_font_size", taille + 1)
		lbl_fiche.text = texte if _fiche_essai < 3 else _sans_etapes_faites(texte)
		if _fiche_essai == 5 and lbl_fiche.get_content_height() > place:
			if compteur.visible and not interieur:            # au volant : l'objectif réduit à son titre, le compteur reste lisible
				lbl_fiche.text = _sans_etapes_faites(courte(texte))
			if (interieur or compteur.visible) and lbl_fiche.get_content_height() > place:      # l'essentiel, sur moins de lignes
				lbl_fiche.text = _essentiel(texte)
		if _fiche_essai == 5 or lbl_fiche.get_content_height() <= place:
			break
		_fiche_essai += 1
	panneau_fiche.reset_size()      # il ne rétrécit pas tout seul


## Fiche en roulant : l'objectif est réduit à son titre, le reste est déjà court au volant.
static func courte(texte: String) -> String:
	var garde: Array[String] = []
	var aide := false
	for l: String in texte.split("\n"):
		if l == "" or "Étape suivante" in l:
			aide = false
		if not aide:
			garde.append(l)
		if "Objectif :" in l:
			aide = true
	return "\n".join(garde).strip_edges()


## Le strict nécessaire : ce qu'on fait, la prochaine étape, le titre de l'objectif, sans ligne vide.
static func _essentiel(texte: String) -> String:
	return "\n".join(Array(courte(texte).split("\n")).filter(func(l: String) -> bool: return l != "" and not "▶" in l and not "✓" in l and not "○" in l))


## Place du guidage (Carte) et de la fiche : à droite sous la mini-carte, ou à gauche en vue intérieure. Appelé à chaque image.
func ranger(en_vue_interieure: bool, vitesse_kmh: float, delta: float, guide: PanelContainer) -> void:
	_arret = _arret + delta if vitesse_kmh < 2.0 else 0.0
	if en_vue_interieure != interieur:
		interieur = en_vue_interieure
		aide_entiere = false
		_fiche_place = -1.0
		for p: PanelContainer in [guide, panneau_fiche]:
			if p == null:
				continue
			p.set_anchors_preset(Control.PRESET_TOP_LEFT if interieur else Control.PRESET_TOP_RIGHT)
			p.grow_horizontal = Control.GROW_DIRECTION_END if interieur or p == panneau_fiche else Control.GROW_DIRECTION_BEGIN
			var large := 260.0 if p == guide else 314.0
			p.offset_left = 16.0 if interieur else -16.0 - large
			p.offset_right = 16.0 + large if interieur else -16.0
			p.offset_top = HAUT_GAUCHE if interieur else (HAUT_FICHE - 44.0 if p == guide else HAUT_FICHE)
			p.offset_bottom = p.offset_top
			p.reset_size()
		if is_instance_valid(Carte.instance):
			Carte.instance.placer_mini(interieur)
		if guide:
			(guide.get_child(0) as BoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN if interieur else BoxContainer.ALIGNMENT_END
	if not interieur:
		return
	var y := HAUT_GAUCHE
	for c: Control in get_tree().get_nodes_in_group("hud_gauche"):      # police, autre joueur, performances : déjà sous l'heure
		if c.is_visible_in_tree():
			y = maxf(y, c.position.y + c.size.y + 8.0)
	if guide and guide.visible:
		guide.position.y = y
		y += guide.size.y + 8.0
	panneau_fiche.position.y = y


static func _sans_etapes_faites(texte: String) -> String:
	return "\n".join(Array(texte.split("\n")).filter(func(l: String) -> bool: return not l.begins_with("[color=#7fe08a]✓")))


func regler_aide(texte: String) -> void:
	lbl_aide.text = texte
