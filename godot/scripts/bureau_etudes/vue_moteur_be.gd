class_name VueMoteurBE
extends VBoxContainer
## Le moteur en 3D avec ses commandes : habillé ou écorché, caméra thermique (au banc), et la liste de ses pièces, chacune expliquée et
## mise en couleur quand on la choisit (js/06 et 19 : vues « 3D » et « Écorché »).

var vue: Vue3dBE
var modele: Moteur3dBE
var thermique := false
var coupe: CoupeMoteurBE           ## au banc seulement : le moteur entier dessiné en coupe, à la place de la 3D
var _bouton_coupe: CheckButton
var _ecorche: CheckButton
var _camera: CheckButton
var _liste: OptionButton
var _texte: Label


func _init(hauteur: float, au_banc: bool) -> void:
	add_theme_constant_override("separation", 5)
	vue = Vue3dBE.new()
	vue.custom_minimum_size = Vector2(320, hauteur)
	vue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(vue)
	vue.moteur_pret.connect(_installer)
	var h: Container = HFlowContainer.new() if au_banc else HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_theme_constant_override("h_separation", 8)
	if au_banc:
		coupe = CoupeMoteurBE.new()
		coupe.custom_minimum_size = vue.custom_minimum_size
		coupe.size_flags_vertical = Control.SIZE_EXPAND_FILL
		coupe.visible = false
		add_child(coupe)
	add_child(h)
	_ecorche = _bascule(h, "Écorché", ecorcher)
	if au_banc:
		_camera = _bascule(h, "Caméra thermique", regler_thermique)
		_bouton_coupe = _bascule(h, "Dessin en coupe", montrer_coupe)
	_liste = OptionButton.new()
	_liste.fit_to_longest_item = false
	_liste.custom_minimum_size.y = 34.0
	_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_liste.item_selected.connect(_choisir)
	(self if au_banc else h).add_child(_liste)
	_texte = Label.new()
	_texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texte.add_theme_font_size_override("font_size", 14)
	_texte.custom_minimum_size.y = 38.0 if au_banc else 0.0
	_texte.visible = au_banc
	add_child(_texte)


func _bascule(h: Container, nom: String, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = nom
	b.toggled.connect(action)
	h.add_child(b)
	return b


## `en_fond` : sans figer l'image ; jusque-là, `modele` reste le moteur d'avant (ou rien).
func montrer(moteur: MoteurBE, en_fond := false) -> void:
	var m := vue.montrer_moteur(moteur, en_fond)
	if coupe and (modele == null or m != modele):
		_bouton_coupe.visible = not moteur.rot          # le rotatif est dessiné à la page des quatre temps
		if moteur.rot:
			montrer_coupe(false)
		else:
			coupe.montrer(moteur)
	if m != null and m != modele:
		_installer(m)


func _installer(m: Moteur3dBE) -> void:
	modele = m
	m.ecorcher(_ecorche.button_pressed)
	_remplir()


func regler_thermique(oui: bool) -> void:
	thermique = oui
	if _camera:
		_camera.set_pressed_no_signal(oui)


## Dessin en coupe, ou moteur en 3D avec ses pièces.
func montrer_coupe(oui: bool) -> void:
	_bouton_coupe.set_pressed_no_signal(oui)
	coupe.visible = oui
	vue.visible = not oui
	for c: Control in [_ecorche, _camera, _liste, _texte]:
		c.visible = not oui


## Position du vilebrequin, dans la vue affichée.
func tourner(angle: float) -> void:
	if coupe and coupe.visible:
		coupe.angle = angle
	elif modele:
		modele.poser(angle)


func ecorcher(oui: bool) -> void:
	_ecorche.set_pressed_no_signal(oui)
	if modele:
		modele.ecorcher(oui)
		_remplir()


## Les pièces de la vue affichée ; la pièce choisie le reste si elle y est encore.
func _remplir() -> void:
	var avant := _liste.get_item_text(_liste.selected) if _liste.selected > 0 else ""
	_liste.clear()
	_liste.add_item("Voir une pièce (%d)…" % modele.visibles().size())
	_liste.set_item_metadata(0, -1)
	var choix := 0
	for i: int in modele.visibles():
		_liste.add_item(modele.pieces[i].name)
		_liste.set_item_metadata(_liste.item_count - 1, i)
		if modele.pieces[i].name == avant:
			choix = _liste.item_count - 1
	_liste.select(choix)
	_choisir(choix)


func _choisir(k: int) -> void:
	var i := int(_liste.get_item_metadata(k))
	_texte.visible = i >= 0 or _texte.custom_minimum_size.y > 0.0      # en conception, la place est comptée
	modele.designer(i)
	_texte.text = "Choisissez une pièce pour la voir en couleur et savoir à quoi elle sert." if i < 0 else str(modele.pieces[i].desc)
