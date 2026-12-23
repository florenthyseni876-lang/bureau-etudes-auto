class_name CourseBE
extends EcranBE
## Une course de la marque, vue du dessus (portage de js/30 compShowRace) : les voitures tournent sur un tracé, le classement se met à jour,
## puis viennent les conséquences (primes, réputation, demande).

const DUREE := 16.0

var res := {}
var _t := 0.0
var _trace := Curve2D.new()
var _vue: Control
var _classement: Label
var _fin: Label
var _fini := false


static func ouvrir(ecran: EcranBE, p_res: Dictionary) -> CourseBE:
	var p := CourseBE.new()
	p.car = ecran.car
	p.e = ecran.e
	p.res = p_res
	p.titre = str(p_res.ev.n)
	p.pause_jeu = true
	p._construire("%s · %s %d · %d engagés" % [p_res.ev.tn, p_res.ev.date, int(p_res.y), int(p_res.nTot)], 1150.0, 690.0)
	p._monter()
	Interface.ouvrir(p)
	return p


func _monter() -> void:
	var r := OutilsBE.Suite.new(int(res.ev.track) * 7919 + 5)
	var pts: Array[Vector2] = []
	for i in 11:
		var a := i * TAU / 11.0
		var k := 0.62 + r.suivant() * 0.38
		pts.append(Vector2(cos(a) * k * 0.95, sin(a) * k * 0.8))
	for i in pts.size() + 1:
		var a := pts[(i - 1 + pts.size()) % pts.size()]
		var b := pts[(i + 1) % pts.size()]
		var tg := (b - a) * 0.17
		_trace.add_point(pts[i % pts.size()] * 100.0, -tg * 100.0, tg * 100.0)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps().add_child(h)
	_vue = Control.new()
	_vue.custom_minimum_size = Vector2(700, 440)
	_vue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vue.clip_contents = true
	_vue.draw.connect(_dessiner)
	h.add_child(_vue)
	_classement = Label.new()
	_classement.custom_minimum_size.x = 340.0
	_classement.add_theme_font_size_override("font_size", 16)
	h.add_child(_classement)
	_fin = note(corps(), "", Color.WHITE)
	bouton_pied("Aller à l'arrivée", func() -> void: _t = DUREE, true)
	bouton_pied("Fermer", fermer)


## Avancement d'une voiture (0 à 1 de la course) à l'instant `t` ; une voiture en panne s'arrête là où elle a cassé.
func _avancement(c: Dictionary, t: float) -> float:
	var f := t / DUREE
	return minf(float(c.F), f * (1.0 if c.dnf != null else float(c.F)) + float(c.wa) * 0.35 * sin(float(c.w) + f * 9.0) * sin(f * PI))


func _process(delta: float) -> void:
	if _fini or not visible:
		return
	_t = minf(DUREE, _t + minf(delta, 0.1))
	_vue.queue_redraw()
	var l: Array = (res.cars as Array).duplicate()
	if _t < DUREE:
		var t := _t
		OutilsBE.trier(l, func(a: Dictionary, b: Dictionary) -> float: return _avancement(b, t) - _avancement(a, t))
	var tour := int(minf(float(res.ev.L), floor(_t / DUREE * float(res.ev.L)) + 1.0))
	var s := "%s %d sur %d\n\n" % [OutilsBE.majuscule(str(res.ev.unit)), tour, int(res.ev.L)]
	for i in l.size():
		var c: Dictionary = l[i]
		var casse: bool = c.dnf != null and _t / DUREE >= float(c.dnf)
		s += "%s %s%s%s\n" % ["—" if casse else "%d." % (i + 1), "► " if c.me else "", "%s · %s" % [c.p, c.n], "  (%s)" % str(c.why).to_lower() if casse else ""]
	_classement.text = s
	if _t >= DUREE:
		_fini = true
		_fin.text = _bilan()


func _bilan() -> String:
	if int(res.me) <= 0:
		return ""
	var m: Dictionary = res.cars[int(res.me) - 1]
	var t := "Abandon : %s." % str(m.why).to_lower() if m.dnf != null else ("Victoire !" if int(m.rank) == 1 else "Vous terminez %de sur %d." % [int(m.rank), int(res.nTot)])
	var fx: Variant = res.get("fx")
	if fx != null:
		t += " Primes : %s (engagement payé %s). Réputation %s%s." % [e.argent(fx.prize), e.argent(fx.paid), "+" if float(fx.rep) >= 0.0 else "−", n(absf(float(fx.rep)), 1)]
		if float(fx.bonus) > 0.0:
			t += " La demande pour %s progresse de %s %% et s'efface en trois ans." % [fx.model, n(float(fx.bonus) * 100.0)]
	return t


func _dessiner() -> void:
	var cadre := Rect2(_trace.get_point_position(0), Vector2.ZERO)
	for p in _trace.get_baked_points():
		cadre = cadre.expand(p)
	var k := minf((_vue.size.x - 70.0) / cadre.size.x, (_vue.size.y - 70.0) / cadre.size.y)
	var c := _vue.size * 0.5 - cadre.get_center() * k
	_vue.draw_rect(Rect2(Vector2.ZERO, _vue.size), Color(0.2, 0.3, 0.17))
	_paysage(c, k)
	var pts := PackedVector2Array()
	for p in _trace.get_baked_points():
		pts.append(c + p * k)
	_vue.draw_polyline(pts, Color(0.85, 0.85, 0.85), 38.0, true)
	_vue.draw_polyline(pts, Color(0.24, 0.25, 0.27), 32.0, true)
	var L := _trace.get_baked_length()
	var d0 := c + _trace.sample_baked(0.0) * k
	var dn := (_trace.sample_baked(1.0) - _trace.sample_baked(0.0)).normalized().orthogonal() * 16.0
	_vue.draw_line(d0 - dn, d0 + dn, Color.WHITE, 4.0)
	var l: Array = (res.cars as Array).duplicate()
	l.reverse()
	for x: Dictionary in l:
		var a := _avancement(x, _t) * float(res.ev.vl)
		var p := fposmod(a - (0.0 if x.me else 0.004), 1.0) * L
		var q := _trace.sample_baked(p)
		var dir := (_trace.sample_baked(fposmod(p + 1.0, L)) - q).normalized()
		var lat := dir.orthogonal() * ((int(x.rank) % 3) - 1) * 2.2
		var casse: bool = x.dnf != null and _t / DUREE >= float(x.dnf)
		_vue.draw_set_transform(c + (q + lat) * k, dir.angle())
		var t := Vector2(22, 10) * (1.35 if x.me else 1.0)
		_vue.draw_rect(Rect2(-t * 0.5, t), Color(str(x.c)).darkened(0.5 if casse else 0.0))
		_vue.draw_rect(Rect2(-t * 0.5, t), Color.WHITE if x.me else Color(0, 0, 0, 0.6), false, 2.0 if x.me else 1.0)
		_vue.draw_rect(Rect2(Vector2(-t.x * 0.1, -t.y * 0.36), Vector2(t.x * 0.3, t.y * 0.72)), Color(0.08, 0.1, 0.13))
		_vue.draw_set_transform(Vector2.ZERO)
		if casse:
			_vue.draw_circle(c + (q + lat) * k + Vector2(0, -9 - fmod(_t * 8.0, 8.0)), 6.0, Color(0.75, 0.75, 0.78, 0.45))


## Prairies et arbres autour du tracé, toujours les mêmes pour une épreuve.
func _paysage(c: Vector2, k: float) -> void:
	var r := OutilsBE.Suite.new(int(res.ev.track) * 131 + 9)
	for i in 14:
		_vue.draw_circle(Vector2(r.suivant() * _vue.size.x, r.suivant() * _vue.size.y), 40.0 + r.suivant() * 60.0, Color(0.27, 0.36, 0.19, 0.35))
	for i in 150:
		var p := Vector2(r.suivant() * _vue.size.x, r.suivant() * _vue.size.y)
		var t := 5.0 + r.suivant() * 7.0
		if p.x < 14.0 or p.y < 14.0 or p.x > _vue.size.x - 14.0 or p.y > _vue.size.y - 14.0 or _trace.get_closest_point((p - c) / k).distance_to((p - c) / k) * k < 34.0:
			continue
		_vue.draw_circle(p + Vector2(3, 4), t, Color(0, 0, 0, 0.25))
		_vue.draw_circle(p, t, Color(0.12 + r.suivant() * 0.06, 0.26 + r.suivant() * 0.08, 0.12))
