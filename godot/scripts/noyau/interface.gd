extends CanvasLayer
## Interface commune (autochargée sous le nom « Interface ») : thème du jeu, notifications, pile de panneaux.
##
##  · `Interface.notifier(texte, genre)` : message qui s'efface seul ; genre = "info", "bien", "attention", "alerte".
##  · `Interface.ouvrir(panneau)` / `Interface.fermer()` : fenêtres génériques (voir panneau.gd) ; une seule à la fois au
##    premier plan, les autres restent dessous (pile). Pendant qu'un panneau est ouvert, la souris est libre et les
##    commandes du jeu ne réagissent plus (`Interface.bloque_le_jeu()`).
##  · `Interface.theme_jeu` : le thème partagé (polices, boutons, focus visible pour la manette) ; le HUD et le menu
##    l'utilisent aussi, pour un aspect unique.
## L'affichage s'adapte de 1366 × 768 à la 4K : le projet travaille sur une base 1280 × 720 mise à l'échelle
## (display/window/stretch = canvas_items), les panneaux prennent au plus 92 % de l'écran.

signal panneau_ouvert(p: Control)
signal panneau_ferme(p: Control)

const COULEUR_ACCENT := Color(0.98, 0.72, 0.25)
const COULEUR_FOND := Color(0.06, 0.07, 0.09, 0.94)

const SYMBOLES := "res://ressources/noyau/symboles.ttf"

var theme_jeu: Theme
var _racine: Control
var _notifications: VBoxContainer
var _devant: VBoxContainer         ## messages montrés par-dessus la fenêtre ouverte
var _signe: Label
var _signe_tw: Tween
var _pile: Array[Control] = []
var _en_pause := false          ## pause demandée par un panneau ouvert (Panneau.pause_jeu)
var _pause_avant := false
var menu_ouvert := false        ## menu Échap : à deux, le monde continue dessous
var detournees: Variant = null   ## liste : les notifications s'y ajoutent au lieu de s'afficher (geste fait pour l'autre joueur)
var _fermee_a := -1              ## image où la dernière fenêtre s'est fermée
var _souris_avant := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	_symboles()
	theme_jeu = _creer_theme()
	_racine = Control.new()
	_racine.name = "Racine"
	_racine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.theme = theme_jeu
	add_child(_racine)
	_notifications = _colonne_messages("Notifications")
	_devant = _colonne_messages("NotificationsDevant")


func _colonne_messages(nom: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = nom
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	v.offset_left = -320
	v.offset_right = 320
	v.offset_top = 16
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(v)
	return v


## Croix de la fenêtre, Alt+F4 : comme « Quitter le jeu » (partie enregistrée, fermeture sûre).
func _notification(quoi: int) -> void:
	if quoi != NOTIFICATION_WM_CLOSE_REQUEST or Fermeture.en_cours:
		return
	# sans nommer la classe Jeu : ce script est lu avant la première image, et elle entraînerait la lecture de tout le jeu (2 s)
	var jeu := get_tree().current_scene
	if jeu and jeu.get("pret") == true and jeu.get("reprendre_sauvegarde") == true and not jeu.has_node("MenuPrincipal"):
		Sauvegarde.sauvegarder()
	Fermeture.quitter(get_tree())


# ═══════════ Notifications ═══════════

## Retire les messages affichés (une consigne qui vient d'être suivie).
func effacer_notifications() -> void:
	_en_attente.clear()
	for n in _notifications.get_children() + _devant.get_children():
		n.get_parent().remove_child(n)
		n.queue_free()


const LETTRES_PAR_S := 15.0       ## un message reste le temps de le lire…
const DUREE_MIN := 3.6             ## … au moins, en secondes
const DUREE_MAX := 9.0             ## … au plus
const SUITE_MAX := 14.0            ## … ou plus si d'autres se lisent avant lui : en tout, au plus
const MESSAGES_MAX := 3            ## à l'écran en même temps ; deux devant une fenêtre, dont le titre reste lisible
const RANGS := {"bien": 1, "attention": 2, "alerte": 3}      ## une information : 0
const VU_MS := 1000                ## moins longtemps à l'écran : personne ne l'a vu
const PATIENCE := 10.0             ## s : une information qui n'a pas trouvé de place d'ici là n'est plus dite

var _en_attente: Array[Dictionary] = []      ## messages sans place : {texte, genre, cle, a}


static func duree_message(texte: String) -> float:
	return clampf(texte.length() / LETTRES_PAR_S, DUREE_MIN, DUREE_MAX)


## Réponse à un bouton : elle se montre devant la fenêtre ouverte (derrière, le bouton semblait ne rien faire).
## `cle` : le message remplace celui de même clé (« 2 clients attendent », puis « 3 clients attendent »).
## Un message important (« attention », « alerte ») n'est jamais chassé par les autres : il prend la place d'une information, ou attend la sienne.
func notifier(texte: String, genre: String = "info", cle := "") -> void:
	texte = accorder(texte)
	if detournees is Array:
		(detournees as Array).append([texte, genre, cle])
		return
	for deja in _notifications.get_children() + _devant.get_children():      # la même phrase quatre fois de suite : la dernière suffit
		if (deja.get_child(0) as Label).text == texte or cle != "" and deja.get_meta("cle") == cle:
			deja.get_parent().remove_child(deja)
			deja.queue_free()
	_en_attente = _en_attente.filter(func(m: Dictionary) -> bool: return m.texte != texte and (cle == "" or m.cle != cle))
	_placer({"texte": texte, "genre": genre, "cle": cle, "a": Time.get_ticks_msec()})


## Montre ce message s'il y a de la place, ou à la place du moins important ; sinon il attend.
func _placer(m: Dictionary) -> void:
	var colonne := _notifications if _pile.is_empty() else _devant
	var rang := int(RANGS.get(m.genre, 0))
	if colonne.get_child_count() >= (MESSAGES_MAX if colonne == _notifications else 2):
		var ancien := _moins_important(colonne.get_children())
		if _rang(ancien) > rang or _rang(ancien) == rang and rang >= 2:
			_en_attente.append(m)
			return
		_chasser(ancien)
	# on lit un message après l'autre : celui-ci commence quand ceux d'avant sont lus
	var maintenant := Time.get_ticks_msec()
	var avant := maintenant
	for n: Control in colonne.get_children():
		avant = maxi(avant, int(n.get_meta("lu_a")))
	var duree := minf((avant - maintenant) / 1000.0 + duree_message(m.texte), SUITE_MAX)
	var p := PanelContainer.new()
	var sb := style_panneau(0.9 if _pile.is_empty() else 1.0)
	sb.border_color = {"bien": Color(0.4, 0.85, 0.45), "attention": Color(0.95, 0.6, 0.2), "alerte": Color(0.95, 0.35, 0.28)}.get(m.genre, Color(0.5, 0.7, 0.95))
	sb.border_width_left = 4
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = m.texte
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 17)
	p.add_child(l)
	p.set_meta("genre", m.genre)
	p.set_meta("cle", m.cle)
	p.set_meta("a", maintenant)
	p.set_meta("lu_a", maintenant + roundi(duree * 1000.0))
	colonne.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(duree)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void:
		p.get_parent().remove_child(p)
		p.queue_free()
		_au_suivant.call_deferred())


func _rang(message: Node) -> int:
	return int(RANGS.get(message.get_meta("genre"), 0))


## Le moins important, le plus ancien d'abord.
func _moins_important(l: Array[Node]) -> Node:
	var m := l[0]
	for n in l:
		if _rang(n) < _rang(m):
			m = n
	return m


## Laisse sa place. Il reviendra dès qu'il y en aura une s'il est important, si `garder`, ou si personne n'a pu le voir : deux messages
## arrivés ensemble, le second chassait le premier avant même la première image.
func _chasser(n: Node, garder := false) -> void:
	var depuis := int(n.get_meta("a"))
	var pas_vu := Time.get_ticks_msec() - depuis < VU_MS
	if garder or pas_vu or _rang(n) >= 2:
		_en_attente.push_front({"texte": (n.get_child(0) as Label).text, "genre": n.get_meta("genre"), "cle": n.get_meta("cle"), "a": depuis if pas_vu else Time.get_ticks_msec()})
	n.get_parent().remove_child(n)
	n.queue_free()


## Une place s'est libérée : le plus important de ceux qui attendent, le plus ancien d'abord.
func _au_suivant() -> void:
	_en_attente = _en_attente.filter(func(m: Dictionary) -> bool: return int(RANGS.get(m.genre, 0)) >= 2 or Time.get_ticks_msec() - int(m.a) < PATIENCE * 1000.0)
	if _en_attente.is_empty():
		return
	var i := 0
	for k in _en_attente.size():
		if int(RANGS.get(_en_attente[k].genre, 0)) > int(RANGS.get(_en_attente[i].genre, 0)):
			i = k
	_placer(_en_attente.pop_at(i))


## Petit signe en bas à gauche, qui ne prend la place d'aucun message (partie enregistrée).
func signaler(texte: String) -> void:
	if _signe == null:
		_signe = Label.new()
		_signe.name = "Signe"
		_signe.add_theme_font_size_override("font_size", 14)
		_signe.add_theme_color_override("font_color", Color(0.75, 0.9, 0.78))
		_signe.add_theme_constant_override("outline_size", 4)
		_signe.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		_signe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_signe.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_signe.offset_left = 16
		_signe.offset_top = -64
		_signe.offset_bottom = -42
		_racine.add_child(_signe)
	_signe.text = texte
	_signe.modulate.a = 0.8
	if _signe_tw:
		_signe_tw.kill()
	_signe_tw = _signe.create_tween()
	_signe_tw.tween_interval(1.6)
	_signe_tw.tween_property(_signe, "modulate:a", 0.0, 0.6)


## Laisse libres les `hauteur` premiers pixels de l'écran (rétroviseur de la poursuite…) ; 0 : place normale.
func descendre_notifications(hauteur: float) -> void:
	_notifications.offset_top = 16.0 + hauteur
	_devant.offset_top = _notifications.offset_top


## Textes des notifications visibles (tests).
func notifications_visibles() -> Array[String]:
	var t: Array[String] = []
	for p in _notifications.get_children() + _devant.get_children():
		t.append((p.get_child(0) as Label).text)
	return t


# ═══════════ Panneaux ═══════════

func ouvrir(p: Control) -> void:
	if _pile.is_empty():
		_souris_avant = Input.mouse_mode
	if not _pile.is_empty():
		_pile[-1].visible = false
	_pile.append(p)
	_racine.add_child(p)
	# message qui vient de partir, ou important : la fenêtre ne le cache pas
	for n in _notifications.get_children().filter(func(x: Node) -> bool: return _rang(x) >= 2 or Time.get_ticks_msec() - int(x.get_meta("a", 0)) < 700).slice(-2):
		n.reparent(_devant)
		((n as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 1.0      # le titre de la fenêtre ne se lit pas à travers
	_racine.move_child(_devant, -1)
	_regler_pause()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if p.has_method("_a_l_ouverture"):
		p.call("_a_l_ouverture")
	panneau_ouvert.emit(p)


## Ferme le panneau du dessus (ou `p` s'il est donné).
func fermer(p: Control = null) -> void:
	if _pile.is_empty():
		return
	var cible: Control = p if p != null else _pile[-1]
	_pile.erase(cible)
	cible.queue_free()
	_regler_pause()
	if not _pile.is_empty():
		_pile[-1].visible = true
		if _pile[-1].has_method("_a_l_ouverture"):
			_pile[-1].call("_a_l_ouverture")
	else:
		for n in _devant.get_children():
			n.reparent(_notifications)
		while _notifications.get_child_count() > MESSAGES_MAX:
			_chasser(_moins_important(_notifications.get_children()), true)
		avaler_touches()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = _souris_avant
	panneau_ferme.emit(cible)


## Le jeu est en pause tant qu'un panneau de la pile le demande, quel que soit l'ordre des ouvertures et des fermetures ;
## l'état d'avant (menu principal ouvert dessous…) revient ensuite. À deux, rien n'arrête le monde.
func _regler_pause() -> void:
	var voulue := _pile.any(func(p: Control) -> bool: return p is Panneau and (p as Panneau).pause_jeu)
	if voulue == _en_pause:
		return
	_en_pause = voulue
	if voulue:
		_pause_avant = get_tree().paused or menu_ouvert
	get_tree().paused = (voulue or _pause_avant) and not Partie.a_deux


## Vrai si le menu ou un panneau arrête le jeu quand on joue seul.
func pause_demandee() -> bool:
	return menu_ouvert or _en_pause


func panneau_actif() -> Control:
	return null if _pile.is_empty() else _pile[-1]


## Vrai quand un panneau a la main : le jeu ignore alors ses commandes (déplacement, E, F…).
func bloque_le_jeu() -> bool:
	return menu_ouvert or not _pile.is_empty()


## Vrai si une touche du jeu peut agir maintenant : rien d'ouvert, et rien qui vienne d'être fermé par cette même touche.
func touches_libres() -> bool:
	return not bloque_le_jeu() and Engine.get_process_frames() != _fermee_a


## La touche qui ferme une fenêtre ne fait rien d'autre dans la même image (B : fermer, mais aussi « Ma carrière » ou changer de vue).
func avaler_touches() -> void:
	_fermee_a = Engine.get_process_frames()


func fermer_tout() -> void:
	while not _pile.is_empty():
		fermer()


# ═══════════ Thème ═══════════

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


static func _boite(fond: Color, bord: Color, epaisseur: int = 1, rayon: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fond
	sb.border_color = bord
	sb.set_border_width_all(epaisseur)
	sb.set_corner_radius_all(rayon)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


## La police de Godot n'a pas nos symboles (▶ ○ ✓ ➜ ★ …). Sans police de secours, le moteur les cherche dans celles du
## système à CHAQUE mise en page : 7 ms par texte au lieu de 0,4, et un dessin différent selon l'ordinateur.
func _symboles() -> void:
	ThemeDB.fallback_font.fallbacks = [load(SYMBOLES) as Font]


func _creer_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	var blanc := Color(0.94, 0.95, 0.96)
	t.set_color("font_color", "Label", blanc)
	t.set_color("default_color", "RichTextLabel", blanc)
	# boutons : sombres, bord clair au survol, bord jaune épais au focus (manette, clavier)
	t.set_stylebox("normal", "Button", _boite(Color(0.16, 0.18, 0.22), Color(1, 1, 1, 0.1)))
	t.set_stylebox("hover", "Button", _boite(Color(0.22, 0.25, 0.3), Color(1, 1, 1, 0.3)))
	t.set_stylebox("pressed", "Button", _boite(Color(0.3, 0.24, 0.1), COULEUR_ACCENT))
	t.set_stylebox("focus", "Button", _boite(Color(0, 0, 0, 0), COULEUR_ACCENT, 3))
	t.set_stylebox("disabled", "Button", _boite(Color(0.12, 0.13, 0.15), Color(1, 1, 1, 0.05)))
	t.set_color("font_color", "Button", blanc)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
	t.set_font_size("font_size", "Button", 17)
	# onglets
	t.set_stylebox("tab_selected", "TabBar", _boite(Color(0.2, 0.22, 0.27), COULEUR_ACCENT, 0, 6))
	t.set_stylebox("tab_unselected", "TabBar", _boite(Color(0.1, 0.11, 0.14), Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("tab_hovered", "TabBar", _boite(Color(0.16, 0.18, 0.22), Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("tab_focus", "TabBar", _boite(Color(0, 0, 0, 0), COULEUR_ACCENT, 2, 6))
	t.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabBar", COULEUR_ACCENT)
	t.set_color("font_unselected_color", "TabBar", Color(1, 1, 1, 0.7))
	t.set_font_size("font_size", "TabBar", 17)
	t.set_stylebox("panel", "PanelContainer", style_panneau(0.94))
	return t


## « 2 pièce(s) prise(s) » → « 2 pièces prises », « 1 pièce(s) prise(s) » → « 1 pièce prise » : le dernier nombre avant le mot décide.
static func accorder(texte: String) -> String:
	if not texte.contains("(s)"):
		return texte
	var morceaux := texte.split("(s)")
	var r := morceaux[0]
	var re := RegEx.create_from_string("\\d+(?= )")
	for i in range(1, morceaux.size()):
		var nombres := re.search_all(r)
		r += ("" if not nombres.is_empty() and int(nombres[-1].get_string()) < 2 else ("(s)" if nombres.is_empty() else "s")) + morceaux[i]
	return r
