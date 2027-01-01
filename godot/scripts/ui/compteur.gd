class_name Compteur
extends Control
## Compteur de vitesse et compte-tours dessinés (pas d'image) : arc des tr/min avec zone rouge, vitesse au centre, rapport.

var vitesse := 0.0
var rpm := 0.0
var rouge := 6500.0
var rapport := "N"
var pleins_phares := false       ## témoin bleu
var limite := 0                 ## limitation de la route (km/h), rouge clair au-delà de 10 km/h de trop ; 0 : cachée
const RPM_MAX := 7000.0


func _ready() -> void:
	custom_minimum_size = Vector2(220, 220)


func regler(v_kmh: float, regime: float, zone_rouge: float, r: String) -> void:
	vitesse = v_kmh
	rpm = regime
	rouge = zone_rouge
	rapport = r
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var rayon := minf(size.x, size.y) * 0.46
	draw_circle(c, rayon + 6.0, Color(0.05, 0.06, 0.08, 0.82))
	var debut := deg_to_rad(135.0)
	var etendue := deg_to_rad(270.0)
	# fond de l'arc, zone rouge, aiguille de régime (arc rempli)
	draw_arc(c, rayon - 8.0, debut, debut + etendue, 64, Color(1, 1, 1, 0.12), 10.0, true)
	var a_rouge := debut + etendue * rouge / RPM_MAX
	draw_arc(c, rayon - 8.0, a_rouge, debut + etendue, 16, Color(0.85, 0.15, 0.12, 0.7), 10.0, true)
	var frac := clampf(rpm / RPM_MAX, 0.0, 1.0)
	var couleur := Color(0.98, 0.72, 0.25) if rpm < rouge * 0.97 else Color(1.0, 0.3, 0.2)
	if frac > 0.002:
		draw_arc(c, rayon - 8.0, debut, debut + etendue * frac, 48, couleur, 10.0, true)
	# graduations tous les 1 000 tr/min
	var police := get_theme_default_font()
	for k in 8:
		var a := debut + etendue * float(k) / 7.0
		var d := Vector2(cos(a), sin(a))
		draw_line(c + d * (rayon - 20.0), c + d * (rayon - 14.0), Color(1, 1, 1, 0.7), 2.0, true)
		draw_string(police, c + d * (rayon - 32.0) + Vector2(-5, 6), str(k), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.6))
	# vitesse et rapport
	var txt := str(int(round(vitesse)))
	draw_string(police, c + Vector2(-60, 14), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 46,
		Color("ff8a7a") if limite > 0 and vitesse > limite + 10.0 else Color.WHITE)
	if limite > 0:
		# petit panneau de limitation, sur le bord gauche du cadran
		var l := c + Vector2(-rayon * 0.78, -rayon * 0.86)
		draw_circle(l, 19.0, Color("c4161c"), true, -1.0, true)
		draw_circle(l, 14.5, Color.WHITE, true, -1.0, true)
		draw_string(police, l + Vector2(-20, 5.5), str(limite), HORIZONTAL_ALIGNMENT_CENTER, 40, 15 if limite < 100 else 12, Color(0.06, 0.06, 0.06))
	if pleins_phares:      # projecteur et rayons, à droite de la vitesse limite
		var b := Color(0.25, 0.5, 1.0)
		var o := c + Vector2(0, -rayon * 0.6)
		var lampe := PackedVector2Array()
		for k in 13:
			var a := -PI * 0.5 + PI * k / 12.0
			lampe.append(o + Vector2(cos(a) * 11.0, sin(a) * 9.0))
		draw_colored_polygon(lampe, b)
		for k in 4:
			draw_line(o + Vector2(-16, -7.5 + 5.0 * k), o + Vector2(-4, -7.5 + 5.0 * k), b, 2.4, true)
	draw_string(police, c + Vector2(-60, 38), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color(1, 1, 1, 0.65))
	draw_string(police, c + Vector2(-60, rayon * 0.78), rapport, HORIZONTAL_ALIGNMENT_CENTER, 120, 26, Color(0.98, 0.72, 0.25))
	draw_string(police, c + Vector2(-60, -rayon * 0.38), "× 1000 tr/min", HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(1, 1, 1, 0.45))
