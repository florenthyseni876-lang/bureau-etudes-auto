class_name CourbesBanc
extends Control
## Courbes du banc de puissance (js/58 drawCurves) : puissance et couple selon le régime ; pointillés : voiture d'origine.

const JAUNE := Color("ffb800")
const BLEU := Color("4ac8ff")
const DUREE := 1.6

var avant := {}
var apres := {}
var _t := 0.0


static func creer(p_avant: Dictionary, p_apres: Dictionary) -> CourbesBanc:
	var c := CourbesBanc.new()
	c.avant = p_avant
	c.apres = p_apres
	c.custom_minimum_size = Vector2(620, 270)
	return c


func _process(delta: float) -> void:
	_t = minf(1.0, _t + delta / DUREE)
	queue_redraw()
	if _t >= 1.0:
		set_process(false)


func _draw() -> void:
	var m := 40.0
	var r := Rect2(m, 16, size.x - 2.0 * m, size.y - 46)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.085, 0.14))
	var rpm: float = maxf(avant.rouge, apres.rouge)
	var ch := maxf(avant.pic_ch, apres.pic_ch) * 1.12
	var nm := maxf(avant.pic_nm, apres.pic_nm) * 1.12
	var police := get_theme_default_font()
	var gris := Color(1, 1, 1, 0.1)
	var x := 1000.0
	while x < rpm:
		var px := r.position.x + x / rpm * r.size.x
		draw_line(Vector2(px, r.position.y), Vector2(px, r.end.y), gris)
		draw_string(police, Vector2(px - 24, r.end.y + 18), str(int(x)), HORIZONTAL_ALIGNMENT_CENTER, 48, 13, Color(0.6, 0.7, 0.8))
		x += 1000.0
	for k in 5:
		var py := lerpf(r.end.y, r.position.y, k / 4.0)
		draw_line(Vector2(r.position.x, py), Vector2(r.end.x, py), gris)
		draw_string(police, Vector2(2, py + 5), str(int(ch * k / 4.0)), HORIZONTAL_ALIGNMENT_RIGHT, m - 8, 13, JAUNE)
		draw_string(police, Vector2(r.end.x + 6, py + 5), str(int(nm * k / 4.0)), HORIZONTAL_ALIGNMENT_LEFT, m - 6, 13, BLEU)
	draw_string(police, Vector2(4, size.y - 6), "ch", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, JAUNE)
	draw_string(police, Vector2(size.x - 26, size.y - 6), "N·m", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, BLEU)
	_ligne(avant, "ch", r, rpm, ch, Color(JAUNE, 0.5), false)
	_ligne(avant, "nm", r, rpm, nm, Color(BLEU, 0.5), false)
	_ligne(apres, "ch", r, rpm, ch, JAUNE, true)
	_ligne(apres, "nm", r, rpm, nm, BLEU, true)


func _ligne(c: Dictionary, k: String, r: Rect2, rpm: float, maxi_y: float, teinte: Color, pleine: bool) -> void:
	var pts := PackedVector2Array()
	var n := int(c.pts.size() * _t)
	for i in n:
		var p: Dictionary = c.pts[i]
		pts.append(Vector2(r.position.x + float(p.rpm) / rpm * r.size.x, r.end.y - float(p[k]) / maxi_y * r.size.y))
	if pts.size() < 2:
		return
	if pleine:
		draw_polyline(pts, teinte, 3.0, true)
	else:
		for i in pts.size() - 1:
			draw_dashed_line(pts[i], pts[i + 1], teinte, 1.5, 5.0)
