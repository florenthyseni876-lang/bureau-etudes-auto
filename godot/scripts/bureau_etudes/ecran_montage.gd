class_name EcranMontage
extends EcranBE
## Atelier de montage du moteur (portage de js/28-atelier.js) : l'ingénieur monte le moteur pièce par pièce, ou le joueur prend sa place.
##
##   EcranMontage.ouvrir(car, projet, nom)

var atelier: AtelierMontageBE
var _progres: ProgressBar
var _titre: Label
var _consigne: Label
var _message: Label
var _cases: Array[Button] = []
var _ligne_cases: HBoxContainer
var _prendre: Button
var _rapide: Button
var _viseur: Label
var _legende: Label
var _bruits: Bruitages
var _son: SonEssaiBE


static func ouvrir(p_car: Carriere, projet: EntrepriseBE, nom: String) -> EcranMontage:
	var p := EcranMontage.new()
	p.car = p_car
	p.e = projet
	p.titre = "Atelier de montage"
	var E := projet.moteur
	p._construire("%s · %s · %s l · %s ch" % [nom, E.c.full, p.n(E.L, 1), p.n(E.peakP)], 1250.0, 700.0)
	p._monter()
	Interface.ouvrir(p)
	p._afficher("")
	return p


func _monter() -> void:
	var o := corps()
	atelier = AtelierMontageBE.new(e.moteur, "Bureau d'études" if e.libre else str(e.G.co))
	atelier.custom_minimum_size = Vector2(700, 350)
	atelier.size_flags_vertical = Control.SIZE_EXPAND_FILL
	atelier.change.connect(_afficher)
	atelier.son.connect(_bruit)
	o.add_child(atelier)
	var dessus := Control.new()          # viseur et légende, par-dessus la vue
	dessus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(dessus)
	_viseur = _flottant(dessus, 26)
	_viseur.text = "+"
	_legende = _flottant(dessus, 15)
	_progres = ProgressBar.new()
	_progres.show_percentage = false
	_progres.custom_minimum_size.y = 7.0
	o.add_child(_progres)
	_titre = Label.new()
	_titre.add_theme_font_size_override("font_size", 19)
	o.add_child(_titre)
	_consigne = note(o, "", Color.WHITE)
	_message = note(o, "", ORANGE)
	_ligne_cases = HBoxContainer.new()
	_ligne_cases.add_theme_constant_override("separation", 6)
	o.add_child(_ligne_cases)
	for i in MontageBE.PLACES:
		var b := _bouton("", atelier.choisir.bind(i))
		b.toggle_mode = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # les noms longs tiennent sur deux lignes
		b.custom_minimum_size = Vector2(0, 54)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 13)
		_ligne_cases.add_child(b)
		for etat: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			if not Interface.theme_jeu.has_stylebox(etat, "Button"):
				continue
			var fond := Interface.theme_jeu.get_stylebox(etat, "Button").duplicate() as StyleBox      # pas encore à l'écran : le thème du jeu, pas celui de Godot
			fond.content_margin_left = 5.0
			fond.content_margin_right = 5.0
			b.add_theme_stylebox_override(etat, fond)
		_cases.append(b)
	_prendre = bouton_pied("Prendre la place de l'ingénieur", _changer_de_place, true)
	_rapide = bouton_pied("Vitesse ×1", func() -> void:
		atelier.vitesse = 1.0 if atelier.vitesse >= 4.0 else atelier.vitesse * 2.0
		_rapide.text = "Vitesse ×%d" % int(atelier.vitesse))
	bouton_pied("Fermer", fermer)
	_bruits = Bruitages.new()
	add_child(_bruits)
	_son = SonEssaiBE.new(e.moteur)
	add_child(_son)


func _flottant(p: Control, taille: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l


func _bruit(nom: String) -> void:
	if nom != "erreur":
		_bruits.jouer({"saisir": "clic", "poser": "portiere", "vis": "fait", "pas": "goutte", "fini": "caisse"}[nom])


# ═══════════ Place du joueur ═══════════

func _changer_de_place() -> void:
	if atelier.premiere:
		atelier.rendre_la_main()
	else:
		atelier.prendre_la_place()
	_souris(atelier.premiere)


func _souris(prise: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if prise else Input.MOUSE_MODE_VISIBLE
	if prise and get_viewport().gui_get_focus_owner():
		get_viewport().gui_get_focus_owner().release_focus()
	elif not prise:
		_focus_premier()


func _input(ev: InputEvent) -> void:
	if not visible or not atelier.premiere:
		super(ev)
		return
	var pris := true
	if ev is InputEventMouseMotion:
		_regarder((ev as InputEventMouseMotion).relative * 0.0026)
	elif ev.is_action_pressed("menu") or ev.is_action_pressed("ui_cancel"):
		_changer_de_place()
	elif ev.is_action_pressed("interagir") or (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		atelier.utiliser()
	elif ev.is_action_pressed("onglet_suivant") or _molette(ev, MOUSE_BUTTON_WHEEL_DOWN):
		_defiler_cases(1)
	elif ev.is_action_pressed("onglet_precedent") or _molette(ev, MOUSE_BUTTON_WHEEL_UP):
		_defiler_cases(-1)
	elif _touche(ev, KEY_R, JOY_BUTTON_X):
		atelier.reposer()
	elif _touche(ev, KEY_H, JOY_BUTTON_Y):
		atelier.indice()
	elif ev is InputEventKey and (ev as InputEventKey).pressed and (ev as InputEventKey).physical_keycode >= KEY_1 and (ev as InputEventKey).physical_keycode <= KEY_6:
		atelier.choisir((ev as InputEventKey).physical_keycode - KEY_1)
	else:
		pris = ev is InputEventKey or ev is InputEventJoypadButton      # rien ne traverse vers les boutons
	if pris:
		get_viewport().set_input_as_handled()


static func _molette(ev: InputEvent, sens: MouseButton) -> bool:
	return ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == sens


static func _touche(ev: InputEvent, touche: Key, bouton: JoyButton) -> bool:
	if ev is InputEventKey:
		return (ev as InputEventKey).pressed and not (ev as InputEventKey).echo and (ev as InputEventKey).keycode == touche
	return ev is InputEventJoypadButton and (ev as InputEventJoypadButton).pressed and (ev as InputEventJoypadButton).button_index == bouton


func _defiler_cases(sens: int) -> void:
	var l := atelier.regles.inventaire.size()
	if l > 0:
		atelier.choisir(posmod(atelier.regles.choisi + sens, l))


func _regarder(d: Vector2) -> void:
	atelier.lacet -= d.x
	atelier.tangage = clampf(atelier.tangage - d.y, -1.2, 0.9)


# ═══════════ Images ═══════════

func _process(delta: float) -> void:
	if atelier == null or not visible:
		return
	var dt := minf(delta, 0.1)
	var marche := Vector2.ZERO
	if atelier.premiere:
		marche = Input.get_vector("gauche", "droite", "avancer", "reculer")
		var j := Vector2(Reglages.axe(JOY_AXIS_RIGHT_X), Reglages.axe(JOY_AXIS_RIGHT_Y))
		if j.length() > 0.2:
			_regarder(j * dt * 2.1)
	atelier.avancer(dt, marche)
	_son.regler(atelier.regles.fini(), e.moteur.idle, 0.05)
	var l := atelier.legende()
	_viseur.visible = atelier.premiere
	_legende.visible = not l.is_empty()
	var c := atelier.position + atelier.size / 2.0 - (_viseur.get_parent() as Control).position
	_viseur.position = c - _viseur.size / 2.0
	if not l.is_empty():
		_legende.text = "%s · %s\n%s" % [l[0], l[2], str(l[1]).left(110)]
		_legende.reset_size()
		_legende.position = Vector2(c.x - _legende.size.x / 2.0, c.y + 34.0)
		_legende.add_theme_color_override("font_color", JAUNE_LEGENDE if l[2] == "À monter maintenant" else Color.WHITE)


const JAUNE_LEGENDE := Color(1.0, 0.82, 0.35)


func _afficher(msg: String) -> void:
	var r := atelier.regles
	var fp := atelier.premiere
	_progres.max_value = r.etapes.size()
	_progres.value = r.etape
	_ligne_cases.visible = fp
	atelier.custom_minimum_size.y = (158.0 if fp else 270.0) if serre() else 286.0 if fp else 372.0      # tout tient sans défiler, même à 1366×768
	_rapide.visible = not fp and not r.fini()
	_prendre.visible = not r.fini()
	_prendre.text = "Rendre la main" if fp else "Prendre la place de l'ingénieur"
	if r.fini():
		_souris(false)
		_titre.text = "Premier démarrage réussi"
		var s := atelier.duree
		_consigne.text = "Vous avez terminé le moteur en %d min %d s, avec %s erreur%s. Note de l'atelier : %d/20." % [int(s / 60.0), int(s) % 60, n(r.erreurs, 1 if r.erreurs != floorf(r.erreurs) else 0), "s" if r.erreurs > 1.0 else "", r.note(s)] if s > 0.0 else "L'ingénieur a monté les %d pièces de votre moteur." % r.noms.size()
		_message.text = "Le moteur tourne au banc de rodage. Fermez l'atelier pour revenir au bureau d'études."
		return
	var et := r.courante()
	_titre.text = "Étape %d sur %d · %s" % [r.etape + 1, r.etapes.size(), r.nom_etape(r.etape)]
	_consigne.text = "%s  Outil : %s%s." % [et.consigne, str(et.outil).to_lower(), " · couple de serrage : %s" % et.couple if et.couple != "" else ""]
	for m in MotsBE.presents(et.consigne, 1):      # un mot par étape : tout tient sans défiler
		_consigne.text += "\n" + m
	_message.text = msg if msg != "" or not fp else "Agir : E, clic ou A  ·  reposer : R ou X  ·  indice : H ou Y  ·  case : 1 à 6, molette, LB et RB  ·  rendre la main : Échap ou B"
	for i in _cases.size():
		var plein := i < r.inventaire.size()
		_cases[i].disabled = not plein
		_cases[i].text = "%d · %s" % [i + 1, r.nom_etape(r.inventaire[i], " + ") if plein else "vide"]
		_cases[i].set_pressed_no_signal(plein and i == r.choisi)
