class_name GrapheBE
extends Control
## Petits graphiques du bureau d'études : courbes (couple et puissance du moteur) ou barres (ventes par an, clientèles).
##
##   GrapheBE.courbes([{nom, couleur, points: [[x, y]…], unite}], "tr/min")     GrapheBE.barres([["1950", 1200.0]…], couleur)

var _series: Array = []
var _barres: Array = []
var _couleur := Color(0.95, 0.55, 0.2)
var _unite_x := ""


static func courbes(series: Array, unite_x: String, hauteur := 210.0) -> GrapheBE:
	var g := GrapheBE.new()
	g.custom_minimum_size = Vector2(0, hauteur)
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
	var z := Rect2(52, 24, size.x - 104, size.y - 50) if not _series.is_empty() else Rect2(60, 10, size.x - 70, size.y - 36)
	if z.size.x < 40.0 or z.size.y < 30.0:
		return
	if _series.is_empty():
		_dessiner_barres(z)
		return
	var xm := 1.0
	for s: Dictionary in _series:
		for p: Array in s.points:
			xm = maxf(xm, float(p[0]))
	var px := pas(xm, 7)
	for i in int(xm / px) + 1:
		var x := z.position.x + i * px / xm * z.size.x
		draw_line(Vector2(x, z.position.y), Vector2(x, z.end.y), Color(1, 1, 1, 0.07))
		_ecrire(Vector2(x, z.end.y + 16), OutilsBE.nombre(i * px), HORIZONTAL_ALIGNMENT_CENTER)
	for k in _series.size():
		var s: Dictionary = _series[k]
		var ym := 1.0
		for p: Array in s.points:
			ym = maxf(ym, float(p[1]))
		var py := pas(ym, 4)
		var haut := py * ceilf(ym / py)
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
	_ecrire(Vector2(z.get_center().x, 14), _unite_x, HORIZONTAL_ALIGNMENT_CENTER)


func _dessiner_barres(z: Rect2) -> void:
	var ym := 1.0
	for b: Array in _barres:
		ym = maxf(ym, float(b[1]))
	var py := pas(ym, 4)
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
