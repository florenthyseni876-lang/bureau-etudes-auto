class_name MenuPause
extends CanvasLayer
## Menu Échap (le jeu est en pause) : reprendre, réglages, enregistrer, charger, quitter.
## Réglages : résolution, plein écran, qualité graphique, volume, sensibilité, aides à la conduite, touches (réattribuables).
## Se manie à la souris, au clavier ou à la manette (focus des boutons).

var ouvert := false
var suspendu := false              ## le menu principal est là : Échap n'ouvre pas la pause
var _retour := Callable()          ## réglages ouverts depuis le menu principal : où revenir
var _fond: ColorRect
var _principal: VBoxContainer
var _cadre: PanelContainer
var _defil: ScrollContainer
var _reglages: PanelContainer
var _touches_liste: VBoxContainer
var _essai: Button
var _coincee: Button               ## au volant seulement
var _premier_reglage: Control
var _attente_touche := ""          ## action en cours de réattribution (on attend une touche)
var _boutons_touches := {}
var _case_perf: CheckButton
var _cases_atelier := {}           ## réglage → CheckButton (aussi modifiables dans le guide du mécanicien)
var _etape_suivante: OptionButton


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fond = ColorRect.new()
	_fond.color = Color(0.02, 0.03, 0.05, 0.62)
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fond.theme = Interface.theme_jeu   # même aspect que les panneaux (boutons, focus visible à la manette)
	add_child(_fond)
	# ── menu principal ──
	var cadre := PanelContainer.new()
	cadre.add_theme_stylebox_override("panel", Hud.style_panneau(0.94))
	cadre.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cadre.offset_left = -170
	cadre.offset_right = 170
	_cadre = cadre
	_fond.add_child(cadre)
	_principal = VBoxContainer.new()
	_principal.add_theme_constant_override("separation", 4)
	cadre.add_child(_principal)
	var titre := Label.new()
	titre.text = "Pause"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.add_theme_font_size_override("font_size", 28)
	_principal.add_child(titre)
	_bouton(_principal, "Reprendre", fermer)
	_coincee = _bouton(_principal, "Voiture coincée : la remettre en place", func() -> void:
		var non := VoitureCoincee.remettre(get_parent() as Jeu)
		fermer()
		Interface.notifier(non if non != "" else "Voiture remise en place.", "attention" if non != "" else "bien"))
	_bouton(_principal, "Réglages", func() -> void: _montrer_reglages(true))
	_bouton(_principal, "Enregistrer la partie", func() -> void:
		if Sauvegarde.sauvegarder():
			Interface.notifier("Partie enregistrée.", "bien"))
	_bouton(_principal, "Charger la partie", func() -> void:
		if Sauvegarde.charger():
			fermer())
	_bouton(_principal, "Nouvelle partie", func() -> void: MenuPrincipal.nouvelle_partie(get_parent() as Jeu))
	_bouton(_principal, "Jouer à deux", func() -> void: PanneauxReseau.ouvrir(get_parent().get_node("PartieADeux") as PartieADeux))
	var deux := HBoxContainer.new()          # côte à côte : une ligne de moins, le menu tient sur un petit écran en très grande interface
	_principal.add_child(deux)
	_bouton(deux, "Succès", func() -> void: Interface.ouvrir(PanneauxPlateforme.succes(get_parent() as Jeu)))
	_bouton(deux, "Crédits", func() -> void: Interface.ouvrir(PanneauxPlateforme.credits()))
	_bouton(_principal, "Signaler un problème", func() -> void: Interface.ouvrir(Signalement.panneau()))
	_bouton(_principal, "Quitter le jeu", func() -> void:
		Sauvegarde.sauvegarder()
		Fermeture.quitter(get_tree()))
	var aide := Label.new()
	aide.text = "La partie s'enregistre seule toutes les 30 secondes."
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.add_theme_font_size_override("font_size", 13)
	aide.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_principal.add_child(aide)
	_construire_reglages()
	_fond.resized.connect(_dimensionner)
	_dimensionner()
	visible = false


## Hauteur des deux fenêtres, sans dépasser l'écran (petit écran, grande interface).
func _dimensionner() -> void:
	var h := _fond.size.y if _fond.size.y > 0.0 else 720.0
	for f: Array in [[_cadre, 600.0], [_reglages, 640.0]]:
		var demi := minf(f[1], h - 12.0) * 0.5
		(f[0] as Control).offset_top = -demi
		(f[0] as Control).offset_bottom = demi


func _bouton(parent: Control, texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.custom_minimum_size = Vector2(0, 36 if _principal in [parent, parent.get_parent()] else 42)   # menu pause : onze lignes, même en très grande interface
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _ligne(parent: Control, libelle: String, controle: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = libelle
	l.custom_minimum_size = Vector2(345, 0)        # toutes les cases alignées
	l.add_theme_font_size_override("font_size", 16)
	h.add_child(l)
	controle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if controle is HSlider:
		controle.size_flags_vertical = Control.SIZE_SHRINK_CENTER      # en face de son libellé
	h.add_child(controle)
	if controle is HSlider:                                             # sa valeur, en clair
		var c := controle as HSlider
		var combien := Label.new()
		combien.custom_minimum_size = Vector2(52, 0)
		combien.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var dire := func(x: float) -> void: combien.text = "%d %%" % roundi(x * 100.0)
		c.value_changed.connect(dire)
		dire.call(c.value)
		h.add_child(combien)
	parent.add_child(h)


func _titre(parent: Control, texte: String) -> void:
	var t := Label.new()
	t.text = texte
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", Interface.COULEUR_ACCENT)
	parent.add_child(t)


func _construire_reglages() -> void:
	_reglages = PanelContainer.new()
	_reglages.add_theme_stylebox_override("panel", Hud.style_panneau(0.95))
	_reglages.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reglages.offset_left = -330
	_reglages.offset_right = 330
	_fond.add_child(_reglages)
	var defil := ScrollContainer.new()
	defil.follow_focus = true         # à la manette, la liste suit le réglage choisi
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defil.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tout := VBoxContainer.new()
	tout.add_theme_constant_override("separation", 10)
	_reglages.add_child(tout)
	tout.add_child(defil)
	_defil = defil
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	defil.add_child(v)
	var titre := Label.new()
	titre.text = "Réglages"
	titre.add_theme_font_size_override("font_size", 26)
	v.add_child(titre)
	_titre(v, "Affichage")
	var res := OptionButton.new()
	_premier_reglage = res
	for r in Reglages.RESOLUTIONS:
		res.add_item("%d × %d" % [r.x, r.y])
	res.selected = Reglages.resolution
	res.item_selected.connect(func(i: int) -> void: Reglages.modifier("resolution", i))
	_ligne(v, "Taille de la fenêtre", res)
	res.disabled = Reglages.plein_ecran
	var plein := CheckButton.new()
	plein.button_pressed = Reglages.plein_ecran
	plein.toggled.connect(func(b: bool) -> void:
		res.disabled = b                      # en plein écran, elle ne changerait rien
		Reglages.modifier("plein_ecran", b))
	_ligne(v, "Plein écran", plein)
	var taille := OptionButton.new()
	for t_i in Reglages.TAILLES_INTERFACE:
		taille.add_item(t_i)
	taille.selected = Reglages.taille_interface
	taille.item_selected.connect(func(i: int) -> void: Reglages.modifier("taille_interface", i))
	_ligne(v, "Taille de l'interface", taille)
	var qual := OptionButton.new()
	var conseil := CarteGraphique.conseillee()
	for q in Reglages.QUALITES.size():
		qual.add_item(Reglages.QUALITES[q] + (" (conseillée)" if q == conseil else ""))
	qual.selected = Reglages.qualite
	var note := Label.new()
	note.text = Reglages.EFFETS_QUALITE[Reglages.qualite]
	qual.item_selected.connect(func(i: int) -> void:
		note.text = Reglages.EFFETS_QUALITE[i]
		Reglages.modifier("qualite", i))
	_ligne(v, "Qualité graphique", qual)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	v.add_child(note)
	var retro := OptionButton.new()
	for r in Reglages.RETROVISEURS:
		retro.add_item(r)
	retro.selected = Reglages.retroviseur
	retro.item_selected.connect(func(i: int) -> void: Reglages.modifier("retroviseur", i))
	_ligne(v, "Rétroviseur, pendant une poursuite", retro)
	var perf := CheckButton.new()
	perf.button_pressed = Reglages.afficher_performances
	perf.toggled.connect(func(b: bool) -> void: Reglages.modifier("afficher_performances", b))
	_case_perf = perf
	Reglages.change.connect(_sur_reglages)   # méthode du menu : débranchée automatiquement quand le menu disparaît
	_ligne(v, "Afficher les images par seconde (F3)", perf)
	_essai = _bouton(v, "Essai de fluidité (1 min 15)…", func() -> void:
		EssaiFluidite.proposer(get_parent() as Jeu, func() -> void:
			visible = true
			_essai.grab_focus()))
	_titre(v, "Son")
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = Reglages.volume
	vol.value_changed.connect(func(x: float) -> void: Reglages.modifier("volume", x))
	_ligne(v, "Volume général", vol)
	var amb := HSlider.new()
	amb.min_value = 0.0
	amb.max_value = 1.0
	amb.step = 0.05
	amb.value = Reglages.ambiance
	amb.value_changed.connect(func(x: float) -> void: Reglages.modifier("ambiance", x))
	_ligne(v, "Bruits de la ville (vent, oiseaux)", amb)
	_titre(v, "Conduite et regard")
	var sens := HSlider.new()
	sens.min_value = 0.2
	sens.max_value = 3.0
	sens.step = 0.1
	sens.value = Reglages.sensibilite
	sens.value_changed.connect(func(x: float) -> void: Reglages.modifier("sensibilite", x))
	_ligne(v, "Vitesse du regard (souris, stick)", sens)
	var precis := CheckButton.new()
	precis.button_pressed = Reglages.stick_precis
	precis.toggled.connect(func(b: bool) -> void: Reglages.modifier("stick_precis", b))
	_ligne(v, "Stick précis (manette : petite poussée, regard lent)", precis)
	var aides := CheckButton.new()
	aides.button_pressed = Reglages.aides
	aides.toggled.connect(func(b: bool) -> void: Reglages.modifier("aides", b))
	_ligne(v, "Aides à la conduite (la voiture glisse moins)", aides)
	var manuelle := CheckButton.new()
	manuelle.button_pressed = Reglages.boite_manuelle
	manuelle.toggled.connect(func(b: bool) -> void: Reglages.modifier("boite_manuelle", b))
	_ligne(v, "Changer les vitesses soi-même", manuelle)
	var dispo := OptionButton.new()
	for d in Reglages.DISPOSITIONS:
		dispo.add_item(d)
	dispo.selected = Reglages.disposition
	dispo.item_selected.connect(func(i: int) -> void:
		Reglages.modifier("disposition", i)
		_maj_touches())
	_ligne(v, "Lettres affichées des touches", dispo)
	var toutes := CheckButton.new()
	toutes.button_pressed = Reglages.touches_toutes
	toutes.toggled.connect(func(b: bool) -> void: Reglages.modifier("touches_toutes", b))
	_ligne(v, "Toujours montrer toutes les touches en bas de l'écran", toutes)
	# atelier
	_titre(v, "Atelier")
	for r: Array in [["gestes_detailles", "Réparer à la main, pièce par pièce (sinon, par boutons)"], ["outils_soi_meme", "Aller chercher ses outils au chariot rouge"],
			["fiche_repliee", "Fiche de travail repliée : seulement la prochaine étape"]]:
		var cb := CheckButton.new()
		cb.button_pressed = bool(Reglages.get(r[0]))
		cb.toggled.connect(func(b: bool) -> void: Reglages.modifier(r[0], b))
		_cases_atelier[r[0]] = cb
		_ligne(v, r[1], cb)
	_etape_suivante = OptionButton.new()
	for e in Reglages.ETAPES_SUIVANTES:
		_etape_suivante.add_item(e)
	_etape_suivante.selected = Reglages.etape_suivante
	_etape_suivante.item_selected.connect(func(i: int) -> void: Reglages.modifier("etape_suivante", i))
	_ligne(v, "Montrer quoi faire ensuite (anneau vert)", _etape_suivante)
	# touches
	_titre(v, "Touches (choisissez une ligne, puis appuyez sur la nouvelle touche)")
	_touches_liste = VBoxContainer.new()
	v.add_child(_touches_liste)
	for action: String in Reglages.ACTIONS_MODIFIABLES:
		var b := Button.new()
		b.pressed.connect(func() -> void:
			_attente_touche = action
			b.text = "Appuyez sur une touche…")
		_boutons_touches[action] = b
		_ligne(_touches_liste, Reglages.ACTIONS[action][0], b)
	_maj_touches()
	var manette := Label.new()
	manette.text = "Manette : stick gauche = diriger / marcher, gâchettes = accélérer / freiner, A = agir, Y = monter / descendre, X = frein à main, B = vue, stick droit = regarder, Select = carnet, Start = menu. À pied : croix = carte (bas), vue d'une pièce (haut), travail au noir (gauche), mes biens (droite) ; LB = guide, RB = travail automatique."
	manette.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	manette.add_theme_font_size_override("font_size", 13)
	manette.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	v.add_child(manette)
	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 10)
	tout.add_child(bas)               # toujours visible, sans aller au bout de la liste
	_bouton(bas, "Touches par défaut", func() -> void:
		Reglages.reinitialiser_touches()
		_maj_touches()).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bouton(bas, "Retour", func() -> void: _montrer_reglages(false)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var version := Label.new()
	version.text = "%s, version %s" % [VersionJeu.nom(), VersionJeu.texte()]
	version.add_theme_font_size_override("font_size", 13)
	version.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	v.add_child(version)
	_reglages.visible = false


## La case « Afficher les performances » suit la touche F3.
func _sur_reglages() -> void:
	if _case_perf:
		_case_perf.set_pressed_no_signal(Reglages.afficher_performances)
	for k: String in _cases_atelier:
		(_cases_atelier[k] as CheckButton).set_pressed_no_signal(bool(Reglages.get(k)))
	if _etape_suivante:
		_etape_suivante.selected = Reglages.etape_suivante


func _maj_touches() -> void:
	for action: String in _boutons_touches:
		var texte := Reglages.nom_clavier(action)
		var conflits := Reglages.conflits(action)
		if not conflits.is_empty():
			texte += "  ⚠ aussi : " + ", ".join(conflits.map(func(a: String) -> String: return str(Reglages.ACTIONS[a][0])))
		(_boutons_touches[action] as Button).text = texte


## Réglages seuls, depuis le menu principal ; `retour` est appelé quand on les quitte.
func ouvrir_reglages(retour: Callable) -> void:
	_retour = retour
	visible = true
	_montrer_reglages(true)


func _montrer_reglages(oui: bool) -> void:
	if not oui and _retour.is_valid():
		var r := _retour
		_retour = Callable()
		_reglages.visible = false
		visible = false
		r.call()
		return
	_reglages.visible = oui
	if oui:
		_premier_reglage.grab_focus()
		_defil.set_deferred("scroll_vertical", 0)       # le titre reste visible
	_principal.get_parent().visible = not oui
	if not oui:
		(_principal.get_child(1) as Button).grab_focus()


func ouvrir() -> void:
	ouvert = true
	Interface.menu_ouvert = true
	visible = true
	_coincee.visible = VoitureCoincee.empeche(get_parent() as Jeu) == ""
	_montrer_reglages(false)
	get_tree().paused = not Partie.a_deux
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(_principal.get_child(1) as Button).grab_focus()


## Nouvelle partie : la scène disparaît, menu ouvert.
func _exit_tree() -> void:
	Interface.menu_ouvert = false


func fermer() -> void:
	ouvert = false
	Interface.menu_ouvert = false
	Interface.avaler_touches()
	visible = false
	_attente_touche = ""
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(ev: InputEvent) -> void:
	# réattribution d'une touche : la prochaine touche pressée (Échap annule)
	if _attente_touche != "" and ev is InputEventKey and ev.pressed:
		var k := ev as InputEventKey
		if k.physical_keycode != KEY_ESCAPE:
			Reglages.changer_touche(_attente_touche, k.physical_keycode)
		_attente_touche = ""
		_maj_touches()
		get_viewport().set_input_as_handled()
		return
	if ev.is_action_pressed("menu") or (ouvert and ev is InputEventJoypadButton and ev.is_action_pressed("ui_cancel")):      # B : retour
		if suspendu and not _retour.is_valid():
			return
		if Interface.panneau_actif():
			return   # un panneau est ouvert (atelier, succès, crédits, confirmation) : Échap le ferme (voir Panneau)
		if not ouvert:
			ouvrir()
		elif _reglages.visible:
			_montrer_reglages(false)
		else:
			fermer()
		get_viewport().set_input_as_handled()
