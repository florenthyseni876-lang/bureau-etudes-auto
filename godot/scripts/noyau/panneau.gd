class_name Panneau
extends Control
## Fenêtre générique du jeu, comme les panneaux de la version web : titre, onglets, cartes, lignes, boutons.
## Se manie à la souris, au clavier (Tab, flèches, Entrée, Échap, Page préc./suiv. pour les onglets) et à la manette
## (croix directionnelle ou stick, A valider, B fermer, LB/RB changer d'onglet).
##
## Exemple :
##   var p := Panneau.creer("Comptoir · Garage du Coin")
##   var travaux := p.onglet("Travaux")
##   p.carte(travaux, "Vidange", "Huile et filtre", [["Devis", "83,17 €"]], [["Accepter", func(): accepter()]])
##   p.ligne(p.onglet("Résumé"), "Argent", Partie.euros(Partie.argent))
##   p.bouton_pied("Fermer", p.fermer, true)
##   Interface.ouvrir(p)
## Sans onglet, `p.corps()` donne la zone de contenu (défilante).

signal ferme

const LARGEUR_MAX := 980.0
const BUDGET := 4.0             ## ms par image pour bâtir le contenu qui reste (la mise en page de l'image suivante en coûte autant)
const BUDGET_OUVERTURE := 7.0

## Le contenu des cartes se bâtit au fil des images, dans l'ordre, et celui d'un onglet caché attend qu'on le montre : ouvrir une longue
## liste ne fige pas le jeu. Sans affichage (tests automatiques) tout est bâti d'un coup, sauf demande contraire.
static var immediat := DisplayServer.get_name() == "headless"

const HAUTEUR_MAX := 640.0

var titre := ""
var pause_jeu := false          ## vrai : le jeu est en pause tant que le panneau est ouvert (Interface s'en charge)
var arrete_horloge := true      ## comme le web (js/40 MW.paused) : lire ne coûte pas de temps. Jamais à deux (Partie.horloge_arretee). Vrai : l'heure de la partie s'arrête tant que le panneau est ouvert (moteur non suspendu)
var _croix: Button
var fermeture_echap := true     ## Échap / B ferment le panneau
var touche_fermeture := ""      ## action qui ferme aussi le panneau (ex. « carnet » : la touche qui l'a ouvert)
var _fenetre: PanelContainer
var _onglets: TabContainer
var _corps: VBoxContainer
var _pied: HBoxContainer
var _lbl_titre: Label
var _lbl_sous_titre: Label
var _boutons: Array[Button] = []
var _a_batir: Array = []        ## [[carte, Callable]…] dans l'ordre


static func creer(p_titre: String, sous_titre: String = "", largeur: float = LARGEUR_MAX, hauteur: float = HAUTEUR_MAX) -> Panneau:
	var p := Panneau.new()
	p.titre = p_titre
	p._construire(sous_titre, largeur, hauteur)
	return p


func _construire(sous_titre: String, largeur: float, hauteur: float) -> void:
	name = "Panneau"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var voile := ColorRect.new()
	voile.color = Color(0.0, 0.01, 0.03, 0.55)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(voile)
	# fenêtre centrée ; au plus 92 % de l'écran (base 1280 × 720 mise à l'échelle)
	_fenetre = PanelContainer.new()
	_fenetre.name = "Fenetre"
	var sb := Interface.style_panneau(0.95)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_fenetre.add_theme_stylebox_override("panel", sb)
	_fenetre.set_meta("largeur", largeur)
	_fenetre.set_meta("hauteur", hauteur)
	add_child(_fenetre)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_fenetre.add_child(v)
	# en-tête : titre, sous-titre, bouton fermer
	var tete := HBoxContainer.new()
	v.add_child(tete)
	var textes := VBoxContainer.new()
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textes.add_theme_constant_override("separation", 0)
	tete.add_child(textes)
	_lbl_titre = Label.new()
	_lbl_titre.text = titre
	_lbl_titre.add_theme_font_size_override("font_size", 26)
	textes.add_child(_lbl_titre)
	_lbl_sous_titre = Label.new()
	_lbl_sous_titre.text = Interface.accorder(sous_titre)
	_lbl_sous_titre.visible = sous_titre != ""
	_lbl_sous_titre.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	_lbl_sous_titre.add_theme_font_size_override("font_size", 15)
	textes.add_child(_lbl_sous_titre)
	var croix := Button.new()
	_croix = croix
	croix.text = "✕"
	croix.tooltip_text = "Fermer (Échap)"
	croix.focus_mode = Control.FOCUS_NONE
	croix.pressed.connect(fermer)
	tete.add_child(croix)
	var separateur := ColorRect.new()
	separateur.color = Color(1, 1, 1, 0.08)
	separateur.custom_minimum_size = Vector2(0, 1)
	v.add_child(separateur)
	# contenu : onglets (créés à la demande) ou corps simple défilant
	_onglets = TabContainer.new()
	_onglets.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_onglets.visible = false
	v.add_child(_onglets)
	var defil := _zone_defilante()
	defil.name = "CorpsDefilant"
	defil.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(defil)
	_corps = defil.get_child(0) as VBoxContainer
	# pied : boutons d'action alignés à droite
	_pied = HBoxContainer.new()
	_pied.alignment = BoxContainer.ALIGNMENT_END
	_pied.add_theme_constant_override("separation", 10)
	v.add_child(_pied)
	resized.connect(_dimensionner)
	_dimensionner()


func _zone_defilante() -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	s.add_child(v)
	return s


func _dimensionner() -> void:
	if not is_inside_tree():
		return                  # refait à l'ouverture, quand la taille de l'écran est connue
	var ecran := size if size.x > 0.0 else get_viewport_rect().size
	var l := minf(float(_fenetre.get_meta("largeur", LARGEUR_MAX)), ecran.x * 0.92)
	var h := minf(float(_fenetre.get_meta("hauteur", HAUTEUR_MAX)), ecran.y * 0.92)
	_fenetre.custom_minimum_size = Vector2(l, h)
	_fenetre.size = Vector2(l, h)
	_fenetre.position = (ecran - Vector2(l, h)) * 0.5


# ═══════════ Contenu ═══════════

## Zone de contenu quand le panneau n'a pas d'onglets.
func corps() -> VBoxContainer:
	return _corps


## Vide la zone de contenu, pour la remplir à nouveau.
func vider() -> void:
	_boutons = _boutons.filter(func(b: Button) -> bool: return not _corps.is_ancestor_of(b))
	for n in _corps.get_children():
		_corps.remove_child(n)
		n.queue_free()


## Ajoute (ou retrouve) un onglet et renvoie sa zone de contenu défilante.
func onglet(nom: String) -> VBoxContainer:
	for i in _onglets.get_tab_count():
		if _onglets.get_tab_title(i) == nom:
			return (_onglets.get_tab_control(i) as ScrollContainer).get_child(0) as VBoxContainer
	_onglets.visible = true
	_corps.get_parent().visible = false
	var s := _zone_defilante()
	s.name = nom
	_onglets.add_child(s)
	_onglets.set_tab_title(_onglets.get_tab_count() - 1, nom)
	return s.get_child(0) as VBoxContainer


func onglet_courant() -> int:
	return _onglets.current_tab


func choisir_onglet(i: int) -> void:
	if _onglets.get_tab_count() > 0:
		_onglets.current_tab = wrapi(i, 0, _onglets.get_tab_count())
		_batir_suite(BUDGET_OUVERTURE)
		focus_contenu()


func montrer_onglet(nom: String) -> void:
	for i in _onglets.get_tab_count():
		if _onglets.get_tab_title(i) == nom:
			choisir_onglet(i)


func nombre_onglets() -> int:
	return _onglets.get_tab_count()


## Carte : titre, sous-titre, lignes [[libellé, valeur]], boutons [[texte, Callable, actif, premier (facultatifs)]], « premier » : choisi à l'ouverture ;
## `complement` (VBoxContainer de la carte) ajoute la suite une fois la carte remplie.
func carte(dans: Container, p_titre: String, sous_titre: String = "", lignes: Array = [], boutons: Array = [], accent := Color(0, 0, 0, 0), complement := Callable()) -> PanelContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", _fond_carte(accent))
	dans.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	c.add_child(v)
	var remplir := _remplir_carte.bind(v, p_titre, sous_titre, lignes, boutons, complement)
	if immediat:
		remplir.call()
	else:
		_a_batir.append([c, remplir])
	return c


static var _fonds := {}

static func _fond_carte(accent: Color) -> StyleBoxFlat:
	if not _fonds.has(accent):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.12, 0.15, 0.95)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		if accent.a > 0.0:
			sb.border_color = accent
			sb.border_width_left = 4
		_fonds[accent] = sb
	return _fonds[accent]


## Comme `carte`, remplie tout de suite : pour ajouter soi-même quelque chose dans la carte renvoyée.
func carte_prete(dans: Container, p_titre: String, sous_titre: String = "", lignes: Array = [], boutons: Array = [], accent := Color(0, 0, 0, 0)) -> PanelContainer:
	var c := carte(dans, p_titre, sous_titre, lignes, boutons, accent)
	if not _a_batir.is_empty() and is_same(_a_batir[-1][0], c):
		(_a_batir.pop_back()[1] as Callable).call()
	return c


func _remplir_carte(v: VBoxContainer, p_titre: String, sous_titre: String, lignes: Array, boutons: Array, complement: Callable) -> void:
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := Label.new()
	t.text = Interface.accorder(p_titre)
	t.add_theme_font_size_override("font_size", 19)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(t)
	if sous_titre != "":
		var st := Label.new()
		st.text = Interface.accorder(sous_titre)
		st.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		st.add_theme_font_size_override("font_size", 15)
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(st)
	for l: Array in lignes:
		ligne(v, str(l[0]), str(l[1]))
	if not boutons.is_empty():
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_END
		hb.add_theme_constant_override("separation", 8)
		v.add_child(hb)
		for b: Array in boutons:
			var bt := _bouton(str(b[0]), b[1])
			bt.disabled = b.size() > 2 and not bool(b[2])
			if b.size() > 3 and bool(b[3]):
				bt.set_meta("premier", true)
			hb.add_child(bt)
	if complement.is_valid():
		complement.call(v)


# ═══════════ Contenu bâti au fil des images ═══════════

## Bâtit la suite pendant `ms` au plus : seulement ce qui est à l'écran ou dans l'onglet montré.
func _batir_suite(ms: float) -> void:
	if _a_batir.is_empty() or not is_inside_tree():
		return
	_batir_tant_que(func(_c: Control) -> bool: return true, ms)


## Remplit cette zone (un onglet, une liste) quand on la montre, au fil des images comme les cartes : pour un contenu long à calculer.
func plus_tard(zone: Container, remplir: Callable) -> void:
	if immediat:
		remplir.call()
	else:
		_a_batir = _a_batir.filter(func(x: Array) -> bool: return not is_same(x[0], zone))      # une zone vidée avant d'être remplie
		_a_batir.append([zone, remplir])


## Bâtit dans l'ordre, dans la zone montrée, tant que `encore` le veut et qu'il reste du temps (ms < 0 : sans limite).
## Ce qu'un remplissage ajoute à bâtir (les cartes d'un onglet) passe juste après lui.
func _batir_tant_que(encore: Callable, ms := -1.0, zone: Node = null) -> void:
	var fin := Time.get_ticks_usec() + int(ms * 1000.0)
	var reste := []
	var file := _a_batir
	_a_batir = []
	file.reverse()
	while not file.is_empty():
		var x: Array = file.pop_back()
		if not is_instance_valid(x[0]):
			continue
		var c: Control = x[0]
		if (zone == c or zone.is_ancestor_of(c)) if zone else c.is_visible_in_tree():
			if not encore.call(c) or (ms >= 0.0 and Time.get_ticks_usec() >= fin):
				reste.append(x)
				break
			(x[1] as Callable).call()
			_a_batir.reverse()
			file.append_array(_a_batir)
			_a_batir = []
		else:
			reste.append(x)
	file.reverse()
	_a_batir = reste + file


## Reste-t-il quelque chose à bâtir dans ce qui est montré ?
func reste_a_batir() -> bool:
	return _a_batir.any(func(x: Array) -> bool: return is_instance_valid(x[0]) and (x[0] as Control).is_visible_in_tree())


## Bâtit tout ce qui manque (dans cette zone, ou partout).
func terminer(zone: Node = null) -> void:
	_batir_tant_que(func(_c: Control) -> bool: return true, -1.0, zone if zone else self)


## Bâtit cette zone jusqu'à ce qu'elle ait `n` boutons : de quoi rendre la sélection à sa place après un rafraîchissement.
func terminer_boutons(zone: Node, n: int, ms := -1.0) -> void:
	_batir_tant_que(func(_c: Control) -> bool: return zone.find_children("*", "Button", true, false).size() < n, ms, zone)


## Ligne « libellé ……… valeur ».
func ligne(dans: Container, libelle: String, valeur: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var a := Label.new()
	a.text = libelle
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.add_theme_color_override("font_color", Color(1, 1, 1, 0.72))
	a.add_theme_font_size_override("font_size", 16)
	h.add_child(a)
	var b := Label.new()
	b.text = valeur
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_theme_font_size_override("font_size", 16)
	h.add_child(b)
	dans.add_child(h)
	return h


## Paragraphe (BBCode autorisé).
func texte(dans: Container, bbcode: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = Interface.accorder(bbcode)
	r.add_theme_font_size_override("normal_font_size", 16)
	r.add_theme_font_size_override("bold_font_size", 17)
	dans.add_child(r)
	return r


## Bouton du pied de fenêtre (le bouton « principal » prend le focus à l'ouverture).
func bouton_pied(p_texte: String, action: Callable, principal: bool = false) -> Button:
	var b := _bouton(p_texte, action)
	if principal:
		b.set_meta("principal", true)
	_pied.add_child(b)
	return b


func _bouton(p_texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = p_texte
	b.custom_minimum_size = Vector2(120, 40)
	b.pressed.connect(action)
	_boutons.append(b)
	return b


## Tous les boutons du panneau (tests, pilotage).
func boutons() -> Array[Button]:
	terminer()
	return _boutons_montres()


func _boutons_montres() -> Array[Button]:
	return _boutons.filter(func(b: Button) -> bool: return is_instance_valid(b) and b.is_visible_in_tree())


## Appuie sur le bouton qui porte ce texte (tests, raccourcis) ; renvoie faux s'il n'existe pas ou est inactif.
func appuyer(p_texte: String) -> bool:
	for b in boutons():
		if b.text == p_texte and not b.disabled:
			b.pressed.emit()
			return true
	return false


## Stick gauche : les pas de la croix. Un pas quand on le pousse, puis il se répète tant qu'on le tient.
var _stick := Vector2i.ZERO
var _stick_dans := 0.0
const STICK_POUSSE := 0.55
const STICK_LACHE := 0.35


func _pousser_stick(ev: InputEventJoypadMotion) -> bool:
	var f := get_viewport().gui_get_focus_owner()
	if not (f is BaseButton or f is Range or f is LineEdit or f == _onglets.get_tab_bar()):
		return false                         # la grande carte se déplace au stick
	var v := Vector2(Input.get_joy_axis(ev.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(ev.device, JOY_AXIS_LEFT_Y))
	v[0 if ev.axis == JOY_AXIS_LEFT_X else 1] = ev.axis_value
	if maxf(absf(v.x), absf(v.y)) < STICK_LACHE:
		var tenait := _stick != Vector2i.ZERO
		_stick = Vector2i.ZERO
		return tenait
	if maxf(absf(v.x), absf(v.y)) < STICK_POUSSE:
		return _stick != Vector2i.ZERO
	var sens := Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))
	if sens == _stick:
		return true
	if not _naviguer(sens):
		_stick = Vector2i.ZERO
		return false
	_stick = sens
	_stick_dans = 0.4
	return true


## Stick droit : fait défiler le contenu (panneaux longs sans bouton dans la liste).
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_batir_suite(BUDGET)
	if _stick != Vector2i.ZERO:
		_stick_dans -= delta
		if _stick_dans <= 0.0:
			_stick_dans = 0.13
			_naviguer(_stick)
	var y := Reglages.axe(JOY_AXIS_RIGHT_Y)
	if absf(y) > 0.2:
		defiler(y * 900.0 * delta)


func defiler(pixels: float) -> void:
	var zone := _corps.get_parent() as ScrollContainer
	if _onglets.visible:
		zone = _onglets.get_current_tab_control() as ScrollContainer
	if zone:
		zone.scroll_vertical += roundi(pixels)


## L'horloge repart quand le panneau disparaît, de quelque façon qu'il soit fermé (Échap, fermer_tout, bouton).
func _exit_tree() -> void:
	Partie.reprendre_horloge(self)


func fermer() -> void:
	ferme.emit()
	Interface.fermer(self)


# ═══════════ Clavier et manette ═══════════

## Appelé par Interface à l'ouverture (et quand le panneau revient au premier plan).
func _a_l_ouverture() -> void:
	_croix.visible = fermeture_echap      # une question à laquelle il faut répondre (police, examen) n'a pas de sortie : pas de croix trompeuse
	_stick = Vector2i.ZERO
	if arrete_horloge:
		Partie.arreter_horloge(self)
	_dimensionner.call_deferred()
	_lier_pied()
	_batir_suite(BUDGET_OUVERTURE)
	_focus_premier.call_deferred()
	if not get_tree().process_frame.is_connected(_choix_a_l_ecran):      # rouverte dans la même image (plusieurs fenêtres fermées d'un coup)
		get_tree().process_frame.connect(_choix_a_l_ecran, CONNECT_ONE_SHOT)


## La première sélection a eu lieu avant la mise en page : la liste a pu défiler n'importe où. On la remet sur le bouton choisi.
func _choix_a_l_ecran() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var zone := (_onglets.get_current_tab_control() if _onglets.visible else _corps.get_parent()) as ScrollContainer
	var f := get_viewport().gui_get_focus_owner()
	if zone == null:
		return
	zone.scroll_vertical = 0
	if f and zone.is_ancestor_of(f):
		zone.ensure_control_visible(f)


## Les boutons du pied se suivent à gauche et à droite : sans cela, la croix peut partir vers un bouton caché plus bas dans la liste.
func _lier_pied() -> void:
	var l := _pied.get_children().filter(func(n: Node) -> bool: return n is Button and (n as Button).visible)
	for i in range(1, l.size()):
		(l[i - 1] as Button).focus_neighbor_right = l[i - 1].get_path_to(l[i])
		(l[i] as Button).focus_neighbor_left = l[i].get_path_to(l[i - 1])


func _focus_premier() -> void:
	for b in _boutons_montres():
		if b.get_meta("premier", false) and not b.disabled:
			b.grab_focus()
			return
	for b in _boutons_montres():
		if b.get_meta("principal", false) and not b.disabled:
			b.grab_focus()
			return
	for b in _boutons_montres():
		if not b.disabled and is_ancestor_of(b):
			b.grab_focus()
			return


## Premier bouton du contenu (onglet montré ou corps), avant ceux du pied : « Fermer » ne doit pas être sous le pouce.
func focus_contenu() -> void:
	var zone: Node = _onglets.get_current_tab_control() if _onglets.visible else _corps
	if zone and is_inside_tree():
		terminer_boutons(zone, 1, BUDGET_OUVERTURE)
		for b: Button in zone.find_children("*", "Button", true, false):
			if not b.disabled and b.focus_mode == Control.FOCUS_ALL and b.is_visible_in_tree():
				b.grab_focus()
				return
	_focus_premier()


## Croix de la manette et flèches : d'une ligne de boutons à la suivante (la liste défile), du contenu au pied et retour. La recherche du
## moteur se fie à l'écran : elle saute de ligne quand les boutons se touchent, et ignore ceux qui sont plus bas dans la liste.
## Faux : rien à faire ici, le moteur s'en charge (curseur, texte, onglets à gauche et à droite…).
func _naviguer(sens: Vector2i) -> bool:
	var f := get_viewport().gui_get_focus_owner()
	var defil := (_onglets.get_current_tab_control() if _onglets.visible else _corps.get_parent()) as ScrollContainer
	if f == null or defil == null or not is_ancestor_of(f):
		return false
	var barre := _onglets.get_tab_bar()
	var au_pied := _pied.is_ancestor_of(f)
	var dedans := defil.is_ancestor_of(f)
	if sens.x != 0:
		if not f is Button or not (dedans or au_pied):
			return false
		var freres := f.get_parent().get_children().filter(func(n: Node) -> bool: return n == f or _choisissable(n))
		var i := freres.find(f) + sens.x
		if i < 0 or i >= freres.size():
			return false
		(freres[i] as Control).grab_focus()
		return true
	if not (dedans or au_pied or f == barre):
		return false
	terminer()
	var l: Array = defil.find_children("*", "Control", true, false).filter(_choisissable)
	var y := f.get_global_rect().get_center().y
	if f == barre:
		if sens.y < 0:
			return false
		l.sort_custom(func(a: Control, b: Control) -> bool: return a.global_position.y < b.global_position.y)
		(l[0] if not l.is_empty() else _premier_du_pied()).grab_focus()
		return true
	if au_pied:
		if sens.y > 0:
			return false
		var bas := defil.get_global_rect().end.y
		var vus := l.filter(func(c: Control) -> bool: return c.get_global_rect().end.y <= bas + 1.0)      # le plus bas de ceux qu'on voit
		if l.is_empty():
			return false
		var ou := (vus if not vus.is_empty() else l).map(func(c: Control) -> float: return c.get_global_rect().get_center().y)
		y = (float(ou.max()) + 13.0) if not vus.is_empty() else float(ou.min()) + 13.0
	var suite := l.filter(func(c: Control) -> bool: return c != f and (c.get_global_rect().get_center().y - y) * sens.y > 12.0)
	if suite.is_empty():
		if sens.y > 0:
			_premier_du_pied().grab_focus()
		elif _onglets.visible and _onglets.get_tab_count() > 1:
			barre.grab_focus()
		return true
	var x := f.get_global_rect().get_center().x
	var pres: float = suite.map(func(c: Control) -> float: return absf(c.get_global_rect().get_center().y - y)).min()
	suite = suite.filter(func(c: Control) -> bool: return absf(c.get_global_rect().get_center().y - y) < pres + 12.0)
	suite.sort_custom(func(a: Control, b: Control) -> bool: return absf(a.get_global_rect().get_center().x - x) < absf(b.get_global_rect().get_center().x - x))
	(suite[0] as Control).grab_focus()
	return true


func _choisissable(n: Node) -> bool:
	var c := n as Control
	return c != null and c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not (c is BaseButton and (c as BaseButton).disabled) and not c is ScrollContainer and not c is RichTextLabel


func _premier_du_pied() -> Control:
	var l := _pied.get_children().filter(_choisissable)
	for b: Control in l:
		if b.get_meta("principal", false):
			return b
	return l[0] if not l.is_empty() else get_viewport().gui_get_focus_owner()


func _input(ev: InputEvent) -> void:
	if visible and (ev is InputEventJoypadButton or ev is InputEventKey):
		for k: Array in [["ui_up", Vector2i(0, -1)], ["ui_down", Vector2i(0, 1)], ["ui_left", Vector2i(-1, 0)], ["ui_right", Vector2i(1, 0)]]:
			if ev.is_action_pressed(k[0], true) and _naviguer(k[1]):
				get_viewport().set_input_as_handled()
				return
	if visible and ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] and _pousser_stick(ev):
		get_viewport().set_input_as_handled()
		return
	# la croix de la manette sert d'abord à passer d'un bouton à l'autre, même si elle a ouvert le panneau (carte, travail au noir) : B ferme
	if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		return
	# avant l'interface (Tab sert aussi à passer d'un bouton à l'autre) : la touche d'ouverture referme le panneau
	if visible and touche_fermeture != "" and ev.is_action_pressed(touche_fermeture):
		fermer()
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if not visible:
		return
	if fermeture_echap and (ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("menu")):
		fermer()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("onglet_suivant"):
		choisir_onglet(_onglets.current_tab + 1)
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("onglet_precedent"):
		choisir_onglet(_onglets.current_tab - 1)
		get_viewport().set_input_as_handled()
