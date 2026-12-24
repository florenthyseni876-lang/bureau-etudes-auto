class_name PlanCarte
extends Control
## Dessin du plan de la ville (js/40 : drawMap ; js/45rm : tracé de l'itinéraire) pour la mini-carte et la grande carte :
## pelouses, trottoirs et chaussées, axes en pointillés, noms des rues (grande carte, assez zoomée), lieux colorés à la
## couleur de leur enseigne avec leur nom (étiquettes écartées, trait de rappel), biens à vendre en pastilles numérotées
## avec leur légende, itinéraire jaune, voiture (point bleu), repère d'objectif (cercle jaune pulsé, ramené au bord s'il
## sort du cadre), joueur (flèche), nord et échelle. Nord en haut, comme la version web.
##
## Champs : centre (x, z monde), echelle (pixels par mètre), mini, joueur (x, z), cap_joueur, voiture (x, z), repere
## (Vector2 ou Vector2.INF), id_repere, itineraire. La grande carte se zoome à la molette, se déplace en glissant.

signal vue_changee
signal clique(point: Vector2)   ## clic sans glisser, en coordonnées du monde (x, z)

const RAYON_VISEE := 30.0       ## manette : pixels autour de la mire
const PAS_STICK := 620.0        ## pixels par seconde, stick à fond

const VERT := Color("6f9a4a")
const TROTTOIR := Color("d7d7d2")
const CHAUSSEE := Color("4a4d52")
const BORD_CARTE := Color("10233d")
const JAUNE := Color("ffc820")
const MIN_LARGEUR := 90.0       ## js/45rm : MWRM.MIN (largeur visible minimale, m)
const MAX_LARGEUR := 4270.0     ## js/45rm : MWRM.MAX (le monde entier + 200 m)
## js/45r : couleurs des routes sur la carte
const COULEURS_ROUTES := {"autoroute": Color("e08a2a"), "nationale": Color("e6d27a"), "dep": Color("efeee6"), "rue": CHAUSSEE, "chemin": Color("c9b184"), "bretelle": Color("e08a2a")}
const LARGEURS_ROUTES := {"autoroute": 24.0, "nationale": 8.8, "dep": 7.2, "rue": 7.0, "chemin": 4.2, "bretelle": 8.0}

var centre := Vector2.ZERO
var echelle := 0.7
var mini := false
var interactif := false         ## grande carte : molette, glisser, flèches
var joueur := Vector2.ZERO
var cap_joueur := 0.0
var voiture := Vector2.INF
var repere := Vector2.INF
var id_repere := ""
var itineraire := PackedVector2Array()
var taille_police := 13
var _places := {}               ## place des noms déjà cherchée (indice du lieu → [cadre, écart]) pour la vue `_places_de`
var _places_de := []
var _glisse := false
var _appui := Vector2.INF


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL if interactif else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if interactif else Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	queue_redraw()   # le repère pulse ; le joueur bouge
	if interactif and has_focus():
		_manette(delta)


## Manette : stick gauche pour se déplacer, gâchettes pour le zoom ; la mire est au centre, A choisit le lieu visé.
func _manette(delta: float) -> void:
	var v := Vector2(Reglages.axe(JOY_AXIS_LEFT_X), Reglages.axe(JOY_AXIS_LEFT_Y))
	if v.length() > 0.2:
		deplacer(-v * v.length() * PAS_STICK * delta)
	var z := Reglages.axe(JOY_AXIS_TRIGGER_RIGHT) - Reglages.axe(JOY_AXIS_TRIGGER_LEFT)
	if absf(z) > 0.1:
		zoomer(pow(3.0, -z * delta))


## Lieu sous la mire (id), ou "".
func lieu_vise() -> String:
	return Carte.lieu_proche(centre, RAYON_VISEE / echelle)


func _mire() -> void:
	var c := size * 0.5
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * 7.0, c + d * 18.0, BORD_CARTE, 5.0)
		draw_line(c + d * 8.0, c + d * 17.0, JAUNE, 2.5)
	var id := lieu_vise()
	if id != "":
		# en bas, au milieu : ni la mire ni le plan ne passent dessous
		var t := "%s : aller à %s" % [Reglages.BOUTONS[JOY_BUTTON_A], Monde.zone(id).nom]
		var corps := taille_police + 4
		var l := _police().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + 28.0
		var r := Rect2(size.x * 0.5 - l * 0.5, size.y - 46.0, l, 34.0)
		draw_rect(r, Color(0.04, 0.08, 0.14, 0.95))
		draw_rect(r, JAUNE, false, 2.0)
		_texte(t, r.get_center(), corps, Color.WHITE, Color(0, 0, 0, 0))


func versX(x: float) -> float:
	return size.x * 0.5 + (x - centre.x) * echelle


func versY(z: float) -> float:
	return size.y * 0.5 + (z - centre.y) * echelle


func vers_ecran(p: Vector2) -> Vector2:
	return Vector2(versX(p.x), versY(p.y))


## Point du monde (x, z) sous un pixel de la carte.
func vers_monde(px: Vector2) -> Vector2:
	return centre + (px - size * 0.5) / echelle


## Multiplie la largeur visible par f en gardant fixe le point `autour` (pixels) : js/45rm MWRM.zoom.
func zoomer(f: float, autour: Vector2 = Vector2(-1, -1)) -> void:
	if autour.x < 0.0:
		autour = size * 0.5
	var avant := vers_monde(autour)
	var largeur := clampf(size.x / echelle * f, MIN_LARGEUR, MAX_LARGEUR)
	echelle = size.x / largeur
	centre += avant - vers_monde(autour)
	_borner()
	vue_changee.emit()


func deplacer(dpx: Vector2) -> void:
	centre -= dpx / echelle
	_borner()
	vue_changee.emit()


func _borner() -> void:
	var b := Regions.MONDE.grow(100.0)
	centre = centre.clamp(b.position, b.end)


func _gui_input(ev: InputEvent) -> void:
	if not interactif:
		return
	if ev is InputEventJoypadMotion:
		if (ev as InputEventJoypadMotion).axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			accept_event()              # il déplace la carte ; la croix passe aux boutons
	elif ev.is_action_pressed("ui_accept") and not ev is InputEventMouse:
		var id := lieu_vise()
		if id != "":
			clique.emit(Monde.zone(id).porte)
		accept_event()
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoomer(1.0 / 1.2, mb.position)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoomer(1.2, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_appui = mb.position
			elif _glisse and mb.position.distance_to(_appui) < 6.0:
				clique.emit(vers_monde(mb.position))
			_glisse = mb.pressed
			accept_event()
	elif ev is InputEventMouseMotion and _glisse:
		deplacer((ev as InputEventMouseMotion).relative)
		accept_event()
	elif ev is InputEventKey and ev.is_pressed():
		var k := (ev as InputEventKey).keycode
		var pas := 60.0
		match k:
			KEY_LEFT:
				deplacer(Vector2(pas, 0))
			KEY_RIGHT:
				deplacer(Vector2(-pas, 0))
			KEY_UP:
				deplacer(Vector2(0, pas))
			KEY_DOWN:
				deplacer(Vector2(0, -pas))
			KEY_KP_ADD, KEY_PLUS, KEY_EQUAL:
				zoomer(1.0 / 1.25)
			KEY_KP_SUBTRACT, KEY_MINUS:
				zoomer(1.25)
			_:
				return
		accept_event()


func _police() -> Font:
	return get_theme_default_font() if get_theme_default_font() else ThemeDB.fallback_font


func _texte(t: String, p: Vector2, taille: int, couleur: Color, contour: Color = Color(0.04, 0.08, 0.14, 0.9), centre_h := true) -> void:
	var f := _police()
	var l := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var o := p + Vector2(-l * 0.5 if centre_h else 0.0, taille * 0.35)
	if contour.a > 0.0:
		draw_string_outline(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 3, contour)
	draw_string(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var s := echelle
	draw_rect(Rect2(Vector2.ZERO, size), VERT)
	_regions_fond()
	var ce := Itineraire.BORD_VILLE
	# trottoirs, chaussées, axes en pointillés
	for r in Monde.RZ:
		draw_rect(Rect2(versX(-ce), versY(r - 10.0), 2.0 * ce * s, 20.0 * s), TROTTOIR)
	for r in Monde.RX:
		draw_rect(Rect2(versX(r - 10.0), versY(-ce), 20.0 * s, 2.0 * ce * s), TROTTOIR)
	for r in Monde.RZ:
		draw_rect(Rect2(versX(-ce), versY(r - 7.0), 2.0 * ce * s, 14.0 * s), CHAUSSEE)
	for r in Monde.RX:
		draw_rect(Rect2(versX(r - 7.0), versY(-ce), 14.0 * s, 2.0 * ce * s), CHAUSSEE)
	var pointille := Color(0.92, 0.9, 0.78, 0.55)
	var tiret := maxf(3.0, 5.0 * s)
	for r in Monde.RZ:
		_axe_pointille(Vector2(versX(-ce), versY(r)), Vector2(versX(ce), versY(r)), maxf(1.0, s * 0.5), tiret, pointille)
	for r in Monde.RX:
		_axe_pointille(Vector2(versX(r), versY(-ce)), Vector2(versX(r), versY(ce)), maxf(1.0, s * 0.5), tiret, pointille)
	# noms des rues (grande carte, assez zoomée)
	if not mini and s >= 0.6:
		var tf := maxi(9, roundi(taille_police * 0.85))
		for i in Monde.RZ.size():
			for tx: float in [-215.0, -75.0, 75.0, 215.0]:
				var px := versX(tx)
				if px > 30.0 and px < w - 30.0:
					_texte(Monde.RUES.ew[i], Vector2(px, versY(Monde.RZ[i])), tf, Color("f4f1d8"), Color(0, 0, 0, 0))
		for i in Monde.RX.size():
			for tz: float in [-215.0, -75.0, 75.0, 215.0]:
				var py := versY(tz)
				if py > 30.0 and py < h - 30.0:
					draw_set_transform(Vector2(versX(Monde.RX[i]), py), -PI * 0.5)
					_texte(Monde.RUES.ns[i], Vector2.ZERO, tf, Color("f4f1d8"), Color(0, 0, 0, 0))
					draw_set_transform(Vector2.ZERO)
	# lieux
	var boites: Array[Rect2] = []
	var cadre_vue := Rect2(Vector2.ZERO, size).grow(4.0)
	for q in Monde.zones():
		var r := Rect2(versX(float(q.x) - float(q.w) * 0.5), versY(float(q.z) - float(q.d) * 0.5), float(q.w) * s, float(q.d) * s)
		boites.append(r)
		if not cadre_vue.intersects(r):
			continue
		if q.immo and mini:
			draw_rect(r.grow(2.5), Color("33e08a"))
		draw_rect(r.grow(0.5), BORD_CARTE)
		draw_rect(r.grow(-0.5) if minf(r.size.x, r.size.y) > 3.0 else r, Monde.couleur(q.enseigne))
		if q.immo and not mini:
			_rect_pointille(r.grow(1.5), Color("33e08a"), 2.5)
	# dessins des autres domaines (police…) : méthode dessiner_carte(plan) des nœuds du groupe « dessins_carte »,
	# sous les étiquettes et la légende
	get_tree().call_group("dessins_carte", "dessiner_carte", self)
	_etiquettes(boites)
	_regions_noms()
	# itinéraire (sous la voiture, le repère et le joueur)
	if itineraire.size() >= 2:
		var pts := PackedVector2Array()
		for p in itineraire:
			pts.append(vers_ecran(p))
		var kz := minf(1.0, s * 2.0)
		draw_polyline(pts, Color(0.04, 0.08, 0.14, 0.55), 5.0 if mini else maxf(6.0, 9.0 * kz), true)
		draw_polyline(pts, JAUNE, 3.0 if mini else maxf(3.5, 5.0 * kz), true)
	# voiture du joueur
	if voiture.x != INF:
		draw_circle(vers_ecran(voiture), maxf(3.0, 2.2 * s), Color("3a8aff"))
	# repère : cercle pulsé, ramené au bord s'il sort du cadre
	if repere.x != INF:
		var m := vers_ecran(repere)
		var marge := 10.0
		var ramene := false
		var c := size * 0.5
		if m.x < marge or m.x > w - marge or m.y < marge or m.y > h - marge:
			var a := (m - c).angle()
			var k := minf((w * 0.5 - marge) / maxf(absf(cos(a)), 1e-6), (h * 0.5 - marge) / maxf(absf(sin(a)), 1e-6))
			m = c + Vector2(cos(a), sin(a)) * k
			ramene = true
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		var rayon := (6.0 if ramene else 8.0) + pulse * 5.0
		draw_circle(m, rayon, Color(1.0, 0.78, 0.13, 0.35))
		draw_arc(m, rayon, 0, TAU, 24, JAUNE, 2.5, true)
	# joueur : flèche blanche
	var pj := vers_ecran(joueur)
	var f := Vector2(sin(cap_joueur), cos(cap_joueur))
	var g := Vector2(f.y, -f.x)
	var t := maxf(7.0, taille_police * 0.9)
	var fleche := PackedVector2Array([pj + f * t, pj - f * t * 0.7 + g * t * 0.6, pj - f * t * 0.7 - g * t * 0.6])
	draw_colored_polygon(fleche, Color.WHITE)
	fleche.append(fleche[0])
	draw_polyline(fleche, BORD_CARTE, 1.5, true)
	# nord et échelle
	if mini:
		_texte("N", Vector2(w * 0.5, 9.0), 11, Color(0.04, 0.08, 0.14, 0.8), Color(0, 0, 0, 0))
	else:
		var n := Vector2(w - 24.0, 26.0)
		draw_circle(n, 16.0, Color(0.04, 0.08, 0.14, 0.8))
		draw_colored_polygon(PackedVector2Array([n + Vector2(0, -12), n + Vector2(-4, -2), n + Vector2(4, -2)]), Color("ff6a4a"))
		_texte("N", n + Vector2(0, 5), 13, Color.WHITE, Color(0, 0, 0, 0))
		# barre d'échelle : 100 m de près, 500 m sur la carte du monde
		var metres := 100 if s >= 0.35 else 500
		var l := metres * s
		var b := Vector2(14.0, h - 16.0)
		draw_rect(Rect2(b.x - 6.0, b.y - 16.0, l + 12.0, 28.0), Color(0.04, 0.08, 0.14, 0.8))
		draw_rect(Rect2(b.x, b.y + 2.0, l, 3.0), Color.WHITE)
		draw_rect(Rect2(b.x, b.y - 2.0, 2.0, 9.0), Color.WHITE)
		draw_rect(Rect2(b.x + l - 2.0, b.y - 2.0, 2.0, 9.0), Color.WHITE)
		_texte("%d m" % metres, Vector2(b.x + l * 0.5, b.y - 8.0), 12, Color.WHITE, Color(0, 0, 0, 0))
	if interactif and has_focus() and Reglages.manette_active:
		_mire()


## Tirets d'un axe horizontal ou vertical, en rectangles et seulement dans le cadre : le moteur regroupe les rectangles qui se
## suivent en un seul appel de dessin (une ligne en demande un par trait ; la mini-carte est dans toutes les images).
func _axe_pointille(a: Vector2, b: Vector2, ep: float, tiret: float, c: Color) -> void:
	var u := (b - a).normalized()
	var debut: float = maxf(0.0, -a.dot(u))
	var fin: float = minf(a.distance_to(b), size.dot(u) - a.dot(u))
	var travers := absf(u.x) * a.y + absf(u.y) * a.x
	if travers < -ep or travers > (size.y if absf(u.x) > 0.5 else size.x) + ep:
		return
	var t := floorf(debut / (2.0 * tiret)) * 2.0 * tiret
	while t < fin:
		var p := a + u * t
		draw_rect(Rect2(p - Vector2(u.y, u.x) * ep * 0.5, u * tiret + Vector2(u.y, u.x) * ep), c)
		t += 2.0 * tiret


func _rect_pointille(r: Rect2, c: Color, ep: float) -> void:
	var coins := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		draw_dashed_line(coins[i], coins[i + 1], c, ep, 5.0)


# ═══════════ Régions (js/45r : mapUnder, mapOver) ═══════════

## Fond des régions, routes et giratoires : seulement ce qui est dans le cadre (la mini-carte est redessinée à chaque image).
func _regions_fond() -> void:
	if Regions.instance == null:
		return
	var vue := Rect2(vers_monde(Vector2.ZERO), size / echelle)
	for r in Regions.instance.regions:
		if vue.intersects(r.boite):
			draw_rect(Rect2(vers_ecran((r.boite as Rect2).position), (r.boite as Rect2).size * echelle), r.get("couleur", VERT.lightened(0.08)))
			if r.has("eau"):
				draw_rect(Rect2(vers_ecran((r.eau as Rect2).position), (r.eau as Rect2).size * echelle), Color("2f6fa8"))
	var reseau := Regions.instance.reseau
	var visibles: Array[Dictionary] = []
	for e in reseau.troncons:
		if vue.intersects(e.boite):
			visibles.append(e)
	var ronds: Array[Dictionary] = []
	for g in reseau.giratoires:
		if vue.intersects(Rect2(g.cx, g.cz, 0, 0).grow(float(g.ro))):
			ronds.append(g)
	# tracé en mètres (la transformation met à l'échelle) ; une route garde au moins 1,5 à 3,5 pixels de large
	draw_set_transform(vers_ecran(Vector2.ZERO), 0.0, Vector2(echelle, echelle))
	for passe in 2:
		for e in visibles:
			var l: float = maxf(LARGEURS_ROUTES[e.classe], (3.5 if e.classe == "autoroute" else 2.0) / echelle)
			var bord := 2.0 * maxf(2.6 if e.classe == "rue" else 1.0, 1.0 / echelle)
			var couleur: Color = COULEURS_ROUTES[e.classe]
			if passe == 0:
				l += bord
				couleur = TROTTOIR if e.classe == "rue" else BORD_CARTE.lerp(VERT, 0.35)
			draw_polyline((e.chemin as Chemin).pts, couleur, l)
		for g in ronds:
			draw_arc(Vector2(g.cx, g.cz), g.rr, 0.0, TAU, 40, COULEURS_ROUTES.autoroute if passe == 1 else BORD_CARTE.lerp(VERT, 0.35),
				maxf(float(g.ro) - float(g.ri), 2.5 / echelle) + (0.0 if passe == 1 else 2.0 * maxf(1.0, 1.0 / echelle)))
	draw_set_transform(Vector2.ZERO)


## Noms des régions, des routes et des échangeurs (grande carte).
func _regions_noms() -> void:
	if mini or Regions.instance == null:
		return
	var cadre := Rect2(Vector2.ZERO, size).grow(-20.0)
	var monde := echelle < 0.6
	var reseau := Regions.instance.reseau
	for e in reseau.troncons:
		var principale: bool = e.classe == "autoroute" or e.classe == "nationale"
		if principale and float(e.longueur) < 250.0 or not principale and echelle < 0.9:
			continue
		var ch: Chemin = e.chemin
		var p := vers_ecran(ch.point(ch.longueur * 0.5))
		if not cadre.has_point(p):
			continue
		if principale:
			_texte(e.nom, p, maxi(10, roundi(taille_police * (0.9 if monde else 1.1))), Color("ffb347") if e.classe == "autoroute" else Color("f2e08a"))
			continue
		var tf := maxi(9, roundi(taille_police * 0.8))
		if float(e.longueur) * echelle < _police().get_string_size(e.nom, HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x + 10.0:
			continue
		var a := ch.tangente(ch.longueur * 0.5).angle()
		if a > PI * 0.5:
			a -= PI
		elif a <= -PI * 0.5:
			a += PI
		draw_set_transform(p, a)
		_texte(e.nom, Vector2.ZERO, tf, Color("f4f1d8"))
		draw_set_transform(Vector2.ZERO)
	if echelle > 0.2:
		for g in reseau.giratoires:
			var p := vers_ecran(Vector2(g.cx, g.cz)) - Vector2(0, float(g.ro) * echelle + 9.0)
			if cadre.has_point(p):
				_texte(g.nom, p, maxi(9, roundi(taille_police * 0.85)), Color("cfe8ff"))
	if monde:
		var t := roundi(taille_police * 1.5)
		for r in Regions.instance.regions:
			var b: Rect2 = r.boite
			var c := vers_ecran(Vector2(b.get_center().x, b.position.y)) - Vector2(0, t * 0.8)   # au-dessus : rien n'est caché
			if c.y < 20.0:
				c = vers_ecran(Vector2(b.get_center().x, b.end.y)) + Vector2(-t * 4.0, t * 0.8)   # en haut du cadre : dessous, à côté de la route
			if cadre.has_point(c):
				_texte(r.nom, c, t, Color.WHITE)


## Meilleure place d'un nom autour de son lieu : [cadre, écart]. Coût : l'éloignement, puis ce qu'il recouvre (noms, lieux, rues, bord).
func _placer(i: int, boites: Array[Rect2], places: Array[Rect2], taille: Vector2) -> Array:
	var w := size.x
	var h := size.y
	var lw := taille.x
	var lh := taille.y
	var bx := boites[i]
	var m := bx.get_center()
	# seuls comptent les lieux et les noms à portée de la place la plus écartée
	var zone := bx.grow(62.0 + lw + lh)
	var genants: Array[Rect2] = []
	for j in boites.size():
		if j != i and zone.intersects(boites[j]):
			genants.append(boites[j])
	var noms := places.filter(func(o: Rect2) -> bool: return zone.intersects(o))
	var rues: Array[Rect2] = []
	if not mini:      # js/40 : éviter de poser une étiquette sur une rue
		for rd in Monde.RZ:
			rues.append(Rect2(0, versY(rd - 9.0), w, 18.0 * echelle))
		for rd in Monde.RX:
			rues.append(Rect2(versX(rd - 9.0), 0, 18.0 * echelle, h))
	var meilleur := Rect2()
	var cout := INF
	var ecart_choisi := 0.0
	for ecart: float in [3.0, 12.0, 24.0, 40.0, 60.0]:
		if ecart * 0.9 >= cout:
			break
		for k in 12:
			var a := k * PI / 6.0
			var ca := cos(a)
			var sa := sin(a)
			var ex := minf(bx.size.x * 0.5 / maxf(absf(ca), 1e-6), bx.size.y * 0.5 / maxf(absf(sa), 1e-6))
			var lx := minf(lw * 0.5 / maxf(absf(ca), 1e-6), lh * 0.5 / maxf(absf(sa), 1e-6))
			var p := m + Vector2(ca, sa) * (ex + ecart + lx)
			var r := Rect2(p - taille * 0.5, taille)
			var c := ecart * 0.9
			if r.position.x < 2 or r.end.x > w - 2 or r.position.y < 2 or r.end.y > h - 2:
				c += 900.0
			for o: Rect2 in noms:
				c += r.intersection(o).get_area() * 4.0
			if c >= cout:
				continue
			for o in genants:
				c += r.intersection(o).get_area() * 1.5
			if c >= cout:
				continue
			for o in rues:
				c += r.intersection(o).get_area() * 0.8
			if c < cout:
				cout = c
				meilleur = r
				ecart_choisi = ecart
	return [meilleur, ecart_choisi]


## Noms des lieux (js/40 : étiquettes écartées) : biens immobiliers en pastilles numérotées + légende ; autres lieux :
## étiquette placée là où elle chevauche le moins les autres (12 directions, 5 écarts), trait de rappel ; objectif en jaune.
func _etiquettes(boites: Array[Rect2]) -> void:
	if not mini and echelle < 0.6:
		return
	var w := size.x
	var h := size.y
	var fs := taille_police
	var f := _police()
	var places: Array[Rect2] = []
	var zones := Monde.zones()
	var biens: Array[int] = []
	for i in zones.size():
		if zones[i].immo and zones[i].id != id_repere:
			biens.append(i)
	for k in biens.size():
		var c := boites[biens[k]].get_center()
		if c.x < -8.0 or c.x > w + 8.0 or c.y < -8.0 or c.y > h + 8.0:
			continue
		var r := 4.0 if mini else maxf(7.0, fs * 0.62)
		draw_circle(c, r, Color("2fc27a"))
		draw_arc(c, r, 0, TAU, 16, BORD_CARTE, 1.5, true)
		if not mini:
			_texte(str(k + 1), c, roundi(fs * 0.78), BORD_CARTE, Color(0, 0, 0, 0))
		places.append(Rect2(c - Vector2(r + 1, r + 1), Vector2(2 * r + 2, 2 * r + 2)))
	# la place des noms ne se cherche qu'une fois tant que la vue ne bouge pas (le plan est redessiné à chaque image)
	var ici := [centre, echelle, size, id_repere, fs, biens]
	var calculees := {}
	var ordre: Array[int] = []
	for i in zones.size():
		if not biens.has(i):
			if zones[i].id == id_repere:
				ordre.push_front(i)
			else:
				ordre.append(i)
	for i in ordre:
		var q: Dictionary = zones[i]
		var objectif: bool = q.id == id_repere
		if mini and not objectif and Vector2(q.x, q.z).distance_to(centre) > 80.0:
			continue
		var bx := boites[i]
		if bx.end.x < 0 or bx.position.x > w or bx.end.y < 0 or bx.position.y > h:
			continue
		var taille := fs + 1 if objectif else fs
		var nom: String = q.court
		var lw := f.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x + (10.0 if objectif else 6.0)
		var lh := taille + (6.0 if objectif else 4.0)
		var m := bx.get_center()
		var place: Array = _places.get(i, []) if _places_de == ici else []
		if place.is_empty():
			place = _placer(i, boites, places, Vector2(lw, lh))
		calculees[i] = place
		var meilleur: Rect2 = place[0]
		var ecart_choisi: float = place[1]
		places.append(meilleur)
		var p := meilleur.get_center()
		if ecart_choisi > 10.0:
			draw_line(m, p, JAUNE if objectif else Color(1, 1, 1, 0.8), 1.2, true)
		if objectif:
			draw_rect(meilleur, Color(0.24, 0.16, 0.0, 0.92))
			draw_rect(meilleur, JAUNE, false, 2.0)
			_texte(nom, p, taille, Color("ffe27a"), Color(0, 0, 0, 0))
		else:
			_texte(nom, p, taille, Color.WHITE)
	_places = calculees
	_places_de = ici
	# légende des biens à vendre (grande carte)
	if not mini and not biens.is_empty():
		var tf := maxi(9, fs - 1)
		var lh := tf + 4
		var tw := 95.0
		for i in biens:
			tw = maxf(tw, f.get_string_size("00  " + String(zones[i].court), HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x)
		var cadre := Rect2(w - tw - 28.0, h - lh * (biens.size() + 1) - 16.0, tw + 20.0, lh * (biens.size() + 1) + 8.0)
		draw_rect(cadre, Color(0.04, 0.08, 0.14, 0.86))
		draw_rect(cadre, Color("2fc27a"), false, 1.5)
		_texte("Biens à vendre", cadre.position + Vector2(8, lh * 0.7 + 2), tf, Color("b8ffd8"), Color(0, 0, 0, 0), false)
		for k in biens.size():
			var y := cadre.position.y + lh * (k + 1.7) + 2.0
			draw_circle(Vector2(cadre.position.x + 13.0, y), 7.0, Color("2fc27a"))
			_texte(str(k + 1), Vector2(cadre.position.x + 13.0, y), tf - 2, BORD_CARTE, Color(0, 0, 0, 0))
			_texte(String(zones[biens[k]].court), Vector2(cadre.position.x + 24.0, y), tf, Color("e8fff2"), Color(0, 0, 0, 0), false)
