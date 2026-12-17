class_name JaugeHuile
extends Control
## Jauge d'huile dessinée : tige avec repères MINI et MAXI, niveau d'huile (film brun) ; sert au remplissage
## (niveau qui monte en direct) et au contrôle à la jauge.

var titre := "Jauge à huile"
var niveau := 0.0          ## litres dans le moteur
var capacite := 4.0        ## litres au repère MAXI
var verdict := ""


func _ready() -> void:
	custom_minimum_size = Vector2(160, 280)


func regler(t: String, litres: float, cap: float, v: String = "") -> void:
	titre = t
	niveau = litres
	capacite = cap
	verdict = v
	queue_redraw()


func _draw() -> void:
	var police := get_theme_default_font()
	draw_string(police, Vector2(0, 18), titre, HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color.WHITE)
	# tige : de 0 (bas) à 1,3 × la capacité (haut) ; MINI = 0,9, MAXI = 1,0… comme dans la version web
	var x := size.x * 0.5
	var haut := 40.0
	var bas := size.y - 46.0
	var y_de := func(frac: float) -> float: return lerpf(bas, haut, clampf(frac / 1.3, 0.0, 1.0))
	draw_rect(Rect2(x - 7, haut, 14, bas - haut), Color(0.75, 0.77, 0.8))
	var y_mini: float = y_de.call(0.9)
	var y_maxi: float = y_de.call(1.1)
	draw_rect(Rect2(x - 7, y_maxi, 14, y_mini - y_maxi), Color(0.55, 0.58, 0.62))
	for y: float in [y_mini, y_maxi]:
		draw_line(Vector2(x - 14, y), Vector2(x + 14, y), Color.WHITE, 2.0)
	draw_string(police, Vector2(x + 18, y_maxi + 5), "MAXI", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	draw_string(police, Vector2(x + 18, y_mini + 5), "MINI", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	var y_niv: float = y_de.call(niveau / maxf(capacite, 0.01))
	draw_rect(Rect2(x - 7, y_niv, 14, bas - y_niv), Color(0.55, 0.38, 0.1, 0.92))
	draw_line(Vector2(x - 18, y_niv), Vector2(x + 18, y_niv), Color(0.98, 0.72, 0.25), 3.0)
	draw_string(police, Vector2(0, bas + 22), "%s l / %s l" % [String.num(niveau, 2).replace(".", ","), String.num(capacite, 1).replace(".", ",")], HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(1, 1, 1, 0.85))
	if verdict != "":
		draw_string(police, Vector2(0, bas + 42), verdict, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(0.98, 0.72, 0.25))
