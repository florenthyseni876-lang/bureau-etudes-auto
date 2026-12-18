class_name LignesVitesse
extends Control
## Sensation de vitesse (js/40v) : traits discrets qui filent depuis le point de fuite sur les bords de la vue au-delà
## de 90 km/h, et vignettage léger. Rien au centre de l'écran ; rien dans la scène 3D.

const NB := 46

var intensite := 0.0      ## 0..1 : (v − 25 m/s) / 40, au volant
var _lignes: Array[Dictionary] = []
var _vignette: TextureRect


func _ready() -> void:
	name = "LignesVitesse"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gr := Gradient.new()
	gr.set_color(0, Color(0, 0, 0, 0))
	gr.set_color(1, Color(0, 0, 0, 0.55))
	gr.set_offset(0, 0.55)
	var tex := GradientTexture2D.new()
	tex.gradient = gr
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	_vignette = TextureRect.new()
	_vignette.texture = tex
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)
	for i in NB:
		_lignes.append({"angle": randf() * TAU, "r": randf(), "v": 0.6 + randf() * 0.8, "l": 0.05 + randf() * 0.1})


## Vitesse de la voiture conduite (m/s), ou 0 à pied / en pause.
func regler(vitesse: float, delta: float) -> void:
	# dans un CanvasLayer, on suit la taille de la fenêtre nous-mêmes (pas de conteneur parent)
	var taille := get_viewport_rect().size
	if size != taille:
		position = Vector2.ZERO
		size = taille
		_vignette.position = Vector2.ZERO
		_vignette.size = taille
	intensite = clampf((vitesse - 25.0) / 40.0, 0.0, 1.0)
	_vignette.modulate.a = intensite * 0.8
	if intensite < 0.01:
		if visible:
			queue_redraw()
		return
	for l in _lignes:
		l.r += delta * float(l.v) * (0.8 + 2.2 * intensite)
		if l.r > 1.0:
			l.r = 0.25 + randf() * 0.1
			l.angle = randf() * TAU
	queue_redraw()


func _draw() -> void:
	if intensite < 0.01:
		return
	var o := Vector2(size.x * 0.5, size.y * 0.46)
	var r_max := size.length() * 0.55
	for l in _lignes:
		var r0 := r_max * float(l.r)
		var r1 := r_max * minf(1.1, float(l.r) + float(l.l) * (0.6 + intensite))
		var d := Vector2(cos(float(l.angle)), sin(float(l.angle)) * 0.7)
		var a := (0.08 + 0.3 * intensite) * minf(1.0, (float(l.r) - 0.25) * 4.0)
		draw_line(o + d * r0, o + d * r1, Color(0.95, 0.97, 1.0, maxf(0.0, a)), 1.5 + 3.0 * float(l.r), true)
