class_name EcranBE
extends Panneau
## Base des grands écrans du mode constructeur : pages en onglets remplies à la demande et refaites après chaque action, en gardant
## le défilement et le bouton actif (manette) ; tuiles de chiffres, listes, couleurs.

const VERT := Color(0.4, 0.85, 0.45)
const ORANGE := Color(0.98, 0.72, 0.25)
const ROUGE := Color(0.95, 0.42, 0.36)
const BLEU := Color(0.4, 0.72, 0.98)
const GRIS := Color(0.6, 0.63, 0.68)

var car: Carriere
var e: EntrepriseBE
var pages: Array = []             ## [[nom, Callable(conteneur)]…]
var _a_remplir := {}
var _aide: Label                  ## zone fixe : explication de l'élément sélectionné ou survolé


func _preparer(p_car: Carriere, p_titre: String, l_pages: Array, projet: EntrepriseBE = null) -> void:
	car = p_car
	e = projet if projet else car.marque
	titre = p_titre
	pause_jeu = true
	_construire("", 1250.0, 700.0)
	pages = l_pages
	for x: Array in pages:
		onglet(x[0])
	_onglets.tab_changed.connect(func(i: int) -> void: remplir(i))
	if e.a_part():                 # partie à part : enregistrée ici, le module « enregistrement » ne suit que celle du mécanicien
		var m := Timer.new()
		m.wait_time = 30.0
		m.autostart = true
		m.timeout.connect(e.enregistrer)
		add_child(m)


## Explications lisibles sans souris : le texte d'aide (`tooltip_text`) de l'élément sélectionné à la manette ou au clavier, ou survolé,
## s'affiche au-dessus du pied. Un élément sans texte montre celui du réglage qui le contient. `lignes` : hauteur gardée.
func zone_aide(lignes := 2) -> void:
	_aide = Label.new()
	_aide.name = "Aide"
	_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aide.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_aide.max_lines_visible = lignes
	_aide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_aide.add_theme_font_size_override("font_size", 15)
	_aide.add_theme_color_override("font_color", Color(0.98, 0.86, 0.6))
	_aide.custom_minimum_size.y = 21.0 * lignes
	_pied.add_sibling(_aide)
	_pied.get_parent().move_child(_aide, _pied.get_index())


func _process(delta: float) -> void:
	super(delta)
	if _aide and is_visible_in_tree():
		var c := get_viewport().gui_get_focus_owner()
		if not Reglages.manette_active:
			var s := get_viewport().gui_get_hovered_control()
			if aide_de(s) != "":
				c = s
		_aide.text = aide_de(c)


## Texte d'aide d'un élément, ou du premier parent qui en a un.
func aide_de(c: Node) -> String:
	while c and c != self and is_ancestor_of(c):
		if c is Control and (c as Control).tooltip_text != "":
			return (c as Control).tooltip_text
		c = c.get_parent()
	return ""


## L'écran couvre la ville : l'heure, l'argent et le compteur sont cachés. Les écrans s'empilent (siège, conception,
## journal, course) : ils ne reviennent qu'à la fermeture du dernier, de quelque façon qu'il soit fermé.
func _a_l_ouverture() -> void:
	super()
	add_to_group("ecran_be")
	_ville(false)


func _exit_tree() -> void:
	super()
	if e and not e.G.is_empty():
		e.enregistrer()
	var autres := get_tree().get_nodes_in_group("ecran_be").filter(func(x: Node) -> bool: return x != self and not x.is_queued_for_deletion())
	if autres.is_empty():
		_ville(true)


func _ville(visible_: bool) -> void:
	if car == null or not is_instance_valid(car.jeu) or not is_instance_valid(car.jeu.hud):
		return
	var hud: CanvasLayer = car.jeu.hud
	if not visible_ and hud.visible:
		hud.visible = false
		hud.set_meta("cache_be", true)
	elif visible_ and hud.has_meta("cache_be"):      # au menu principal, il était déjà caché : il le reste
		hud.remove_meta("cache_be")
		hud.visible = true


## (Re)construit une page.
func remplir(i: int) -> void:
	if i < 0 or i >= pages.size():
		return
	var defil := _onglets.get_tab_control(i) as ScrollContainer
	var o := defil.get_child(0) as VBoxContainer
	var y := defil.scroll_vertical
	var actif := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var rang := -1
	var texte_actif := ""
	var bloc_actif := ""                   ## bouton « Détails » choisi : ils portent tous le même texte
	if actif and o.is_ancestor_of(actif):
		rang = _focalisables(o).find(actif)
		texte_actif = (actif as Button).text if actif is Button else ""
		bloc_actif = str(actif.get_meta("details", ""))
	_boutons = _boutons.filter(func(b: Variant) -> bool: return is_instance_valid(b) and not o.is_ancestor_of(b))
	for n in o.get_children():
		o.remove_child(n)
		n.queue_free()
	(pages[i][1] as Callable).call(o)
	if rang >= 0:
		terminer(o)
		var l := _focalisables(o)
		var cible: Control = null
		for c: Control in l:
			if str(c.get_meta("details", "")) == bloc_actif and c is Button and (c as Button).text == texte_actif and texte_actif != "":
				cible = c
				break
		if cible == null and not l.is_empty():
			cible = l[mini(rang, l.size() - 1)]
		if cible:
			cible.grab_focus()
	defil.set_deferred("scroll_vertical", y)


func rafraichir() -> void:
	remplir(onglet_courant())


static func _focalisables(o: Node) -> Array:
	return o.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and (c as BaseButton).disabled))


# ═══════════ Éléments ═══════════

## Peu de hauteur (1280 × 720 avec la plus grande interface) : les dessins cèdent de la place, le pied reste à l'écran.
static func serre() -> bool:
	return Interface.get_viewport().get_visible_rect().size.y < 640.0


func titre_section(o: Container, t: String, couleur := Color.WHITE) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", couleur)
	o.add_child(l)


var _ouverts := {}                ## blocs dont les détails sont ouverts : ils le restent quand la page se refait

## Élément rangé dans les détails : visible s'ils sont ouverts, ou s'il sert en ce moment (`utile` : un réglage possible) ; jamais s'il est vide.
func montrer_range(x: Control, utile := false, vide := false) -> void:
	if utile or x.has_meta("utile"):
		x.set_meta("utile", utile)
	x.visible = not vide and (utile or bool(_ouverts.get(x.get_meta("bloc", ""), false))) and not (x is Label and (x as Label).text == "")


## Titre d'un bloc avec, à droite, le bouton « Détails » : à l'écran ce qui sert à choisir, le reste un clic plus loin. `cacher(x)` y range un
## élément, à sa place dans la page. Le bouton se retire si rien n'y est rangé. Rend cette fonction.
func bloc(o: Container, t: String, cle := "", couleur := Color.WHITE) -> Callable:
	var c := "%d·%s" % [onglet_courant(), cle if cle != "" else t]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	o.add_child(h)
	titre_section(h, t, couleur)
	(h.get_child(0) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ranges: Array[Control] = []
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("details", c)
	b.add_theme_font_size_override("font_size", 14)
	b.tooltip_text = "Explications et chiffres de « %s »." % t
	b.visible = false
	b.custom_minimum_size = Vector2(104, 32)
	h.add_child(b)
	_boutons.append(b)
	var montrer := func(oui: bool) -> void:
		_ouverts[c] = oui
		b.text = "Détails ▾" if oui else "Détails ▸"
		for x in ranges:
			if is_instance_valid(x):
				montrer_range(x, x.get_meta("utile", false))
	b.set_pressed_no_signal(_ouverts.get(c, false))
	b.toggled.connect(montrer)
	montrer.call(b.button_pressed)
	return func(x: Control) -> Control:
		ranges.append(x)
		x.set_meta("bloc", c)
		montrer_range(x)
		b.visible = true
		return x


func note(o: Container, t: String, c := Color(0.78, 0.8, 0.84)) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", c)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.add_child(l)
	return l


## À la fin d'une page : les mots du métier qu'on y lit, expliqués sauf ceux déjà expliqués plus haut. Rien s'il n'y en a pas.
func mots_expliques(o: Container) -> void:
	var lu := MotsBE.lu(o)
	var l := Array(MotsBE.presents(lu)).filter(func(m: String) -> bool: return not lu.contains(m))
	if not l.is_empty():
		var cacher := bloc(o, "Les mots de cette page")
		for t: String in l:
			cacher.call(note(o, t))


## Tuiles de chiffres : [[libellé, valeur, précision?, couleur?]…].
func tuiles(o: Container, l: Array) -> void:
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 8)
	o.add_child(fl)
	for x: Array in l:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.12, 0.15, 0.95)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(10)
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size.x = 170.0
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fl.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		p.add_child(v)
		for k in 3:
			if k >= x.size() or str(x[k]) == "":
				continue
			var t := Label.new()
			t.text = str(x[k])
			t.add_theme_font_size_override("font_size", [13, 21, 13][k])
			t.add_theme_color_override("font_color", (x[3] if x.size() > 3 else Color.WHITE) if k == 1 else Color(1, 1, 1, 0.6))
			if k == 2:
				t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(t)


func boutons_ligne(o: Container, l: Array) -> HFlowContainer:
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 6)
	o.add_child(fl)
	for b: Array in l:
		var bt := _bouton(str(b[0]), b[1])
		bt.disabled = b.size() > 2 and not bool(b[2])
		if b.size() > 3 and b[3]:
			bt.toggle_mode = true
			bt.set_pressed_no_signal(true)
		fl.add_child(bt)
	return fl


func carte_boutons(o: Container, t: String, sous: String, lignes: Array, boutons_: Array, accent := Color(0, 0, 0, 0)) -> VBoxContainer:
	var c := carte_prete(o, t, sous, lignes, [], accent)
	var v := c.get_child(0) as VBoxContainer
	if not boutons_.is_empty():
		boutons_ligne(v, boutons_)
	return v


## Prix à taper dans la monnaie de l'année (js/22 : le prix se modifie dans le tableau) ; `action.call(prix)` en valeur du jeu.
func saisie_prix(o: Container, valeur: float, action: Callable) -> LineEdit:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	o.add_child(h)
	var l := LineEdit.new()
	l.name = "Prix"
	l.text = str(int(OutilsBE.rond(e.en_monnaie(valeur))))
	l.max_length = 10
	l.custom_minimum_size.x = 150.0
	l.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.tooltip_text = "Prix exact, en %s de %d : tapez-le, puis « Fixer ce prix »." % [EntrepriseBE.nom_monnaie(float(e.G.y)), int(e.G.y)]
	h.add_child(l)
	var fixer := func(_t := "") -> void:
		var chiffres := ""
		for c in l.text:
			chiffres += c if c in "0123456789" else ""
		if chiffres.to_float() > 0.0:
			action.call(e.depuis_monnaie(chiffres.to_float()))
		else:
			Interface.notifier("Tapez un prix en chiffres.", "attention")
	l.text_submitted.connect(fixer)
	h.add_child(_bouton("Fixer ce prix", fixer))
	return l


func jauge(o: Container, part: float, c := BLEU) -> void:
	var b := ProgressBar.new()
	b.max_value = 1.0
	b.value = part
	b.show_percentage = false
	b.custom_minimum_size.y = 10.0
	var f := StyleBoxFlat.new()
	f.bg_color = c
	f.set_corner_radius_all(4)
	b.add_theme_stylebox_override("fill", f)
	o.add_child(b)


## Tableau : entêtes puis lignes de cellules (texte, ou [texte, couleur]) ; la première colonne prend la place restante.
func tableau(o: Container, entetes: Array, lignes: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = entetes.size()
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 5)
	o.add_child(g)
	for li: Array in [entetes] + lignes:
		for i in li.size():
			var x: Variant = li[i]
			if x is Control:
				g.add_child(x)
				continue
			var t := Label.new()
			t.text = str(x[0]) if x is Array else str(x)
			t.add_theme_font_size_override("font_size", 14 if li == entetes else 15)
			t.add_theme_color_override("font_color", Color(1, 1, 1, 0.55) if li == entetes else (x[1] if x is Array else Color(0.93, 0.94, 0.96)))
			if i == 0:
				t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				t.custom_minimum_size.x = 200.0
			else:
				t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			g.add_child(t)
	return g


func n(x: Variant, d := 0) -> String:
	return OutilsBE.nombre(float(x), d)


## Fenêtre de confirmation par-dessus l'écran.
func confirmer(question: String, oui: String, action: Callable) -> void:
	var p := Panneau.creer("Confirmer", "", 560.0, 260.0)
	p.texte(p.corps(), question)
	p.bouton_pied("Annuler", p.fermer, true)
	p.bouton_pied(oui, func() -> void:
		p.fermer()
		action.call())
	Interface.ouvrir(p)
