class_name GrapheBE
extends Control
## Petits graphiques du bureau d'études : courbes (couple et puissance du moteur) ou barres (ventes par an, clientèles).
##
##   GrapheBE.courbes([{nom, couleur, points: [[x, y]…], unite}], "tr/min")     GrapheBE.barres([["1950", 1200.0]…], couleur)

## Lecture point par point (js/15 wireCross) : souris sur le graphique, ou flèches quand il a le focus. `lecture.call(x)` → texte affiché à la
## place de l'unité ; sans elle, la valeur de chaque courbe à cet endroit.
var lecture: Callable
var curseur := -1.0               ## abscisse lue, de 0 à 1 ; négatif : rien

var _series: Array = []
var _barres: Array = []
var _couleur := Color(0.95, 0.55, 0.2)
var _unite_x := ""


static func courbes(series: Array, unite_x: String, hauteur := 210.0) -> GrapheBE:
	var g := GrapheBE.new()
	g.custom_minimum_size = Vector2(0, hauteur)
	g.focus_mode = Control.FOCUS_ALL
	g.tooltip_text = "Lire la courbe : souris, ou flèches gauche et droite."
	g.mouse_exited.connect(func() -> void: g._lire(-1.0))
	g.focus_exited.connect(func() -> void: g._lire(-1.0))
	g.montrer_courbes(series, unite_x)
	return g


static func barres(valeurs: Array, couleur: Color, hauteur := 170.0) -> GrapheBE:
	var g := GrapheBE.new()
	g.custom_minimum_size = Vector2(0, hauteur)
	g._barres = valeurs
	g._couleur = couleur
	return g


func montrer_courbes(series: Array, unite_x: String) -> void:
	_series = series
	_unite_x = unite_x
	queue_redraw()


func _zone() -> Rect2:
	return Rect2(52, 24, size.x - 104, size.y - 50)


func _maxi_x() -> float:
	var xm := 1.0
	for s: Dictionary in _series:
		for p: Array in s.points:
			xm = maxf(xm, float(p[0]))
	return xm


func _lire(k: float) -> void:
	if k != curseur:
		curseur = k
		queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if _series.is_empty():
		return
	if ev is InputEventMouseMotion:
		var z := _zone()
		_lire(clampf((ev.position.x - z.position.x) / maxf(1.0, z.size.x), 0.0, 1.0))
		return
	for x: Array in [["ui_left", -1.0], ["ui_right", 1.0]]:
		if ev.is_action_pressed(x[0], true):
			var but := (0.5 if curseur < 0.0 else curseur) + float(x[1]) / 40.0
			if but < -0.001 or but > 1.001:
				return                       # au bout : la flèche passe à l'élément voisin
			_lire(clampf(but, 0.0, 1.0))
			accept_event()


## Ordonnée d'une courbe à l'abscisse x (points rangés par abscisse).
static func valeur(points: Array, x: float) -> float:
	for i in range(1, points.size()):
		if float(points[i][0]) >= x:
			var a := float(points[i - 1][0])
			var b := float(points[i][0])
			return lerpf(float(points[i - 1][1]), float(points[i][1]), 1.0 if b <= a else clampf((x - a) / (b - a), 0.0, 1.0))
	return float(points[-1][1]) if not points.is_empty() else 0.0


## Texte lu sous le curseur.
func texte_lu() -> String:
	var x := curseur * _maxi_x()
	if lecture.is_valid():
		return str(lecture.call(x))
	var dec := 1 if _maxi_x() < 100.0 else 0
	var l := [OutilsBE.nombre(x, dec) + " " + _unite_x]
	for s: Dictionary in _series:
		if not s.get("fond", false):
			l.append(OutilsBE.nombre(valeur(s.points, x)) + " " + str(s.unite))
	return " · ".join(l)


## Pas « rond » d'une graduation : au plus `n` intervalles pour couvrir `maxi`.
static func pas(maxi: float, n: int) -> float:
	var brut := maxf(maxi, 1e-6) / n
	var p := pow(10.0, floor(log(brut) / log(10.0)))
	for k: float in [1.0, 2.0, 2.5, 5.0, 10.0]:
		if p * k >= brut:
			return p * k
	return p * 10.0


func _ecrire(p: Vector2, t: String, al: HorizontalAlignment, c := Color(1, 1, 1, 0.6)) -> void:
	var f := get_theme_default_font()
	var l := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(f, p - Vector2(l if al == HORIZONTAL_ALIGNMENT_RIGHT else (l * 0.5 if al == HORIZONTAL_ALIGNMENT_CENTER else 0.0), 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, c)


func _draw() -> void:
	var z := _zone() if not _series.is_empty() else Rect2(60, 10, size.x - 70, size.y - 36)
	if z.size.x < 40.0 or z.size.y < 30.0:
		return
	if _series.is_empty():
		_dessiner_barres(z)
		return
	var xm := _maxi_x()
	var px := pas(xm, 7)
	for i in int(xm / px) + 1:
		var x := z.position.x + i * px / xm * z.size.x
		draw_line(Vector2(x, z.position.y), Vector2(x, z.end.y), Color(1, 1, 1, 0.07))
		_ecrire(Vector2(x, z.end.y + 16), OutilsBE.nombre(i * px), HORIZONTAL_ALIGNMENT_CENTER)
	var haut0 := 1.0
	for k in _series.size():
		var s: Dictionary = _series[k]
		if s.get("fond", false):      # trait de repère, à l'échelle de la première courbe
			var f := PackedVector2Array()
			for p: Array in s.points:
				f.append(Vector2(z.position.x + float(p[0]) / xm * z.size.x, z.end.y - float(p[1]) / haut0 * z.size.y))
			draw_polyline(f, Color(s.couleur, 0.35), 1.2, true)
			if str(s.get("nom", "")) != "":
				_ecrire(f[-1] + Vector2(0, -4), s.nom, HORIZONTAL_ALIGNMENT_CENTER, Color(s.couleur, 0.9))
			continue
		var ym := 1.0
		for p: Array in s.points:
			ym = maxf(ym, float(p[1]))
		var py := pas(ym, clampi(int(z.size.y / 18.0), 2, 4))
		var haut := py * ceilf(ym / py)
		if k == 0:
			haut0 = haut
		for i in int(roundf(haut / py)) + 1:
			var y := z.end.y - i * py / haut * z.size.y
			if k == 0:
				draw_line(Vector2(z.position.x, y), Vector2(z.end.x, y), Color(1, 1, 1, 0.07))
			_ecrire(Vector2(z.position.x - 6 if k == 0 else z.end.x + 6, y + 4), OutilsBE.nombre(i * py), HORIZONTAL_ALIGNMENT_RIGHT if k == 0 else HORIZONTAL_ALIGNMENT_LEFT, Color(s.couleur, 0.9))
		var pts := PackedVector2Array()
		for p: Array in s.points:
			pts.append(Vector2(z.position.x + float(p[0]) / xm * z.size.x, z.end.y - float(p[1]) / haut * z.size.y))
		if pts.size() > 1:
			draw_polyline(pts, s.couleur, 2.5, true)
		_ecrire(Vector2(z.position.x if k == 0 else z.end.x, 14), "%s (%s)" % [s.nom, s.unite], HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT, s.couleur)
	if has_focus():
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Color(1.0, 0.72, 0.25, 0.9), false, 2.0)
	if curseur < 0.0:
		_ecrire(Vector2(z.get_center().x, 14), _unite_x, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var x := z.position.x + curseur * z.size.x
	draw_line(Vector2(x, z.position.y), Vector2(x, z.end.y), Color(1, 1, 1, 0.55), 1.0)
	var t := texte_lu()
	var la := get_theme_default_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var c := clampf(x, z.position.x + la * 0.5, z.end.x - la * 0.5)
	draw_rect(Rect2(c - la * 0.5 - 6, 20, la + 12, 20), Color(0.07, 0.08, 0.1, 0.94))
	_ecrire(Vector2(c, 35), t, HORIZONTAL_ALIGNMENT_CENTER, Color.WHITE)


func _dessiner_barres(z: Rect2) -> void:
	var ym := 1.0
	for b: Array in _barres:
		ym = maxf(ym, float(b[1]))
	var py := pas(ym, clampi(int(z.size.y / 18.0), 2, 4))
	var haut := py * ceilf(ym / py)
	for i in int(roundf(haut / py)) + 1:
		var y := z.end.y - i * py / haut * z.size.y
		draw_line(Vector2(z.position.x, y), Vector2(z.end.x, y), Color(1, 1, 1, 0.08))
		_ecrire(Vector2(z.position.x - 6, y + 4), OutilsBE.nombre(i * py), HORIZONTAL_ALIGNMENT_RIGHT)
	var n := maxi(1, _barres.size())
	var l := z.size.x / n
	for i in _barres.size():
		var h := float(_barres[i][1]) / haut * z.size.y
		var la := minf(46.0, l * 0.7)
		draw_rect(Rect2(z.position.x + (i + 0.5) * l - la * 0.5, z.end.y - h, la, h), _couleur)
		if n <= 12 or i % ceili(n / 8.0) == 0:
			_ecrire(Vector2(z.position.x + (i + 0.5) * l, z.end.y + 16), str(_barres[i][0]), HORIZONTAL_ALIGNMENT_CENTER)
