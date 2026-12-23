class_name CycleBE
extends Control
## Les quatre temps dans un cylindre, au ralenti (portage de js/10-combustion.js), ou le cycle du rotor (js/13-rotatif.js) : gaz, flamme,
## soupapes, pression et température. `regler(banc)` suit le moteur du banc ; l'animation fait un tour en quatre secondes.

const TEMPS := ["Admission", "Compression", "Combustion et détente", "Échappement"]
const TRAIT := Color(0.82, 0.85, 0.9)
const CREUX := Color(0.13, 0.145, 0.17)
const FOND := Color(0.07, 0.075, 0.09)
const METAL := Color(0.62, 0.65, 0.7)
const SOMBRE := Color(0.42, 0.45, 0.5)
const BRULE := Color(0.47, 0.43, 0.41)
const ETINCELLE := Color(1.0, 0.82, 0.23)
const CARBURANT := Color(1.0, 0.72, 0.0, 0.9)

var banc: BancBE
var angle := 0.02                 ## vilebrequin, de 0 à 4π
var lecture := true
var _pts := PackedFloat64Array()
var _sig := ""


func _init() -> void:
	custom_minimum_size = Vector2(700, 346)
	clip_contents = true


func _process(delta: float) -> void:
	if banc == null or not is_visible_in_tree():
		return
	if lecture:
		angle = fmod(angle + delta * PI * 0.5, 4.0 * PI)
	queue_redraw()


func temps() -> int:
	return int(physique(banc.E, angle, banc.etat.ld, banc.etat.pr, _egt()).ph)


func aller(ph: int) -> void:
	angle = ph * PI + 0.02
	queue_redraw()


func _egt() -> float:
	return float(banc.T.egt) if not banc.T.is_empty() else 500.0


## État des gaz à l'angle `th` (js/10 cycPhys) : {ph: temps, p: pression (bar), T: °C, W: part brûlée}.
static func physique(E: MoteurBE, th: float, ld: float, pr: float, egt: float) -> Dictionary:
	var course := float(E.S.stroke)
	var r := course / 2.0
	var l := course * 1.7
	var x := (r + l) - (r * cos(th) + sqrt(l * l - pow(r * sin(th), 2.0)))
	var vc := course / (float(E.S.cr) - 1.0)
	var V := vc + x
	var vb := vc + course
	var pin := (1.0 if E.dz else 0.3 + 0.7 * ld) * pr
	var mot := pin * pow(vb / V, 1.3)
	var tm := 318.0 * pow(vb / V, 0.32)
	var k := (2.2 + 1.1 * ld) * (0.75 if E.dz else 1.0)
	var chaud := (2.0 if E.dz else 2.8) * (0.45 + 0.55 * ld)
	var ts := 2.0 * PI - 0.25
	if th < PI:
		return {"ph": 0, "p": pin, "T": 45.0, "W": 0.0}
	if th < ts:
		return {"ph": 1, "p": mot, "T": tm - 273.0, "W": 0.0}
	if th < 3.0 * PI:
		var w := 1.0 - exp(-5.0 * pow((th - ts) / 0.9, 3.0))
		return {"ph": 1 if th < 2.0 * PI else 2, "p": mot * (1.0 + k * w), "T": tm * (1.0 + chaud * w) - 273.0, "W": w}
	var p3 := pin * (1.0 + k)
	var t3 := 318.0 * (1.0 + chaud) - 273.0
	var u := th - 3.0 * PI
	return {"ph": 3, "p": 1.1 + (p3 - 1.1) * exp(-u / 0.25), "T": egt + (t3 - egt) * exp(-u / 0.5), "W": 1.0}


## Explication du temps affiché (js/10 cycDesc).
static func description(E: MoteurBE, ph: int) -> String:
	if E.rot > 0.0:
		return "Pas de piston ni de soupape : le rotor triangulaire tourne dans son carter et découpe trois chambres. Chacune fait à tour de rôle admission, compression, combustion et échappement ; le rotor fait un tour quand l'arbre en fait trois, ce qui donne une combustion par tour d'arbre et par rotor."
	var di: bool = E.S.fuelSys == "di"
	match ph:
		0:
			return ("Le piston descend et aspire de l'air seul par la soupape d'admission ouverte." if E.dz else ("Le piston descend et aspire de l'air par la soupape d'admission ouverte ; l'essence est injectée directement dans le cylindre." if di else "Le piston descend et aspire le mélange d'air et d'essence préparé dans le conduit d'admission.")) \
				+ (" La suralimentation le pousse jusqu'à %s bar." % OutilsBE.nombre(float(E.S.boost), 2) if E.boosted else "")
		1:
			return "Soupapes fermées, le piston remonte et comprime %s %s fois. La température grimpe%s." % ["l'air" if E.dz else "le mélange", OutilsBE.nombre(float(E.S.cr), 1), " assez pour enflammer le gazole" if E.dz else ""]
		2:
			return "Le gazole injecté en fin de compression s'enflamme tout seul dans l'air brûlant. La pression repousse le piston : c'est le seul temps moteur." if E.dz else "L'étincelle de la bougie enflamme le mélange juste avant le point mort haut. Le front de flamme traverse la chambre et la pression repousse le piston : c'est le seul temps moteur."
	return "La soupape d'échappement s'ouvre, le piston remonte et chasse les gaz brûlés vers le collecteur%s." % (" et la turbine du turbo" if E.turbo else "")


# ═══════════ Dessin ═══════════

func _poly(p: Array, f: Color, trait_ := 0.0) -> void:
	var v := PackedVector2Array(p)
	if f.a > 0.0:
		draw_colored_polygon(v, f)
	if trait_ > 0.0:
		v.append(v[0])
		draw_polyline(v, TRAIT, trait_, true)


func _texte(p: Vector2, t: String, taille: int, c: Color, droite := 0.0) -> void:
	draw_string(get_theme_default_font(), p, t, HORIZONTAL_ALIGNMENT_RIGHT if droite > 0.0 else HORIZONTAL_ALIGNMENT_LEFT, droite if droite > 0.0 else -1.0, taille, c)


func _lignes(x: float, y: float, l: float, rangs: Array) -> void:
	for i in rangs.size():
		_texte(Vector2(x, y + i * 21.0), rangs[i][0], 14, Color(1, 1, 1, 0.6))
		_texte(Vector2(x, y + i * 21.0), rangs[i][1], 14, Color.WHITE, l)


## Flamme : disques concentriques découpés par la chambre.
func _flamme(chambre: PackedVector2Array, c: Vector2, rayon: float) -> void:
	for x: Array in [[1.0, Color(1.0, 0.35, 0.08, 0.22)], [0.82, Color(1.0, 0.5, 0.1, 0.35)], [0.62, Color(1.0, 0.7, 0.16, 0.55)], [0.4, Color(1.0, 0.88, 0.45, 0.75)], [0.2, Color(1.0, 0.98, 0.8, 0.95)]]:
		var d := PackedVector2Array()
		for i in 28:
			d.append(c + Vector2.from_angle(i * TAU / 28.0) * rayon * float(x[0]))
		for m in Geometry2D.intersect_polygons(chambre, d):
			if not Geometry2D.is_polygon_clockwise(m) and m.size() > 2 and not Geometry2D.triangulate_polygon(m).is_empty():
				draw_colored_polygon(m, x[1])


func _draw() -> void:
	if banc == null:
		return
	if banc.E.rot > 0.0:
		_rotatif()
	else:
		_piston()


func _piston() -> void:
	var E := banc.E
	var S := E.S
	var th := angle
	var cp := physique(E, th, banc.etat.ld, banc.etat.pr, _egt())
	var ph := int(cp.ph)
	var bore := float(S.bore)
	var r := float(S.stroke) / 2.0
	var l := float(S.stroke) * 1.7
	var pc := bore * 0.34
	var jupe := bore * 0.62
	var deck := r + l + pc + 3.0
	var toit := bore * 0.2
	var hh := bore * 0.8
	var rc := r + 34.0
	const WL := 18.0
	var zone := Rect2(6, 4, size.x * 0.46, size.y - 8)
	var haut := hh + deck + rc + 16.0
	var sc := minf(zone.size.x / (bore * 2.5), zone.size.y / haut)
	var lw := 1.5 / sc
	var s := r * cos(th) + sqrt(l * l - pow(r * sin(th), 2.0))
	var cy := -(s + pc)
	draw_set_transform(Vector2(zone.get_center().x, zone.position.y + (zone.size.y - haut * sc) / 2.0 + (hh + deck) * sc), 0.0, Vector2(sc, sc))
	# carter, chemises, culasse
	draw_circle(Vector2.ZERO, rc, CREUX, true, -1.0, true)
	draw_arc(Vector2.ZERO, rc, 0, TAU, 56, TRAIT, lw, true)
	for sg: float in [-1.0, 1.0]:
		_poly([Vector2(sg * (bore / 2 + WL), -deck), Vector2(sg * bore / 2, -deck), Vector2(sg * bore / 2, -rc * 0.75), Vector2(sg * (bore / 2 + WL), -rc * 0.75)], CREUX, lw)
	_poly([Vector2(-bore / 2 - WL, -deck), Vector2(-bore / 2 - WL, -deck - hh), Vector2(bore / 2 + WL, -deck - hh), Vector2(bore / 2 + WL, -deck)], CREUX, lw)
	var io := sin(th) if ph == 0 else 0.0
	var eo := sin(th - 3.0 * PI) if ph == 3 else 0.0
	var frais := Color(0.27, 0.59, 0.92) if E.dz or S.fuelSys == "di" else Color(0.24, 0.65, 0.75)
	for sg: float in [-1.0, 1.0]:
		var conduit := [Vector2(sg * bore * 0.42, -deck - toit * 0.16), Vector2(sg * bore * 0.08, -deck - toit * 0.84), Vector2(sg * bore * 0.3, -deck - hh * 0.86), Vector2(sg * (bore / 2 + WL), -deck - hh * 0.86), Vector2(sg * (bore / 2 + WL), -deck - hh * 0.42), Vector2(sg * bore * 0.5, -deck - hh * 0.42)]
		_poly(conduit, FOND, lw)
		_poly(conduit, Color(frais, 0.22 + 0.3 * io) if sg < 0.0 else Color(BRULE, 0.25 + 0.45 * eo if ph == 3 else 0.1))
	# gaz
	var chambre := [Vector2(-bore / 2, cy), Vector2(-bore / 2, -deck), Vector2(0, -deck - toit), Vector2(bore / 2, -deck), Vector2(bore / 2, cy)]
	_poly(chambre, FOND)
	var gaz := Color(BRULE, 0.55 - 0.4 * ((th - 3.0 * PI) / PI))
	match ph:
		0:
			gaz = Color(frais, 0.12 + 0.33 * th / PI)
		1:
			gaz = Color(frais, 0.45 + 0.4 * (th - PI) / PI)
		2:
			gaz = Color(1.0, 0.59, 0.16, 0.9).lerp(Color(0.59, 0.35, 0.27, 0.55), (th - 2.0 * PI) / PI)
	_poly(chambre, gaz)
	if (float(cp.W) > 0.0 and float(cp.W) < 1.0) or (ph == 2 and th < 2.0 * PI + 0.9):
		_flamme(PackedVector2Array(chambre), Vector2(0, -deck - toit + 6.0), maxf(4.0, float(cp.W) * bore * 0.85))
	# carburant : gouttelettes, ou jets d'un diesel
	var injecte: bool = not E.dz and ((th > PI * 0.5 and th < 2.0 * PI - 0.2) if S.fuelSys == "di" else (ph == 0 or (ph == 1 and cp.W == 0.0)))
	if injecte:
		for i in 34:
			var fy := (i * 61 % 100) / 100.0
			var y := lerpf(-deck - toit * 0.3, cy - 4.0, fy) + sin(th * 3.0 + i) * 3.0
			if y < cy - 3.0 and (ph > 0 or fy < th / PI):
				draw_circle(Vector2(((i * 37 % 100) / 100.0 - 0.5) * (bore - 10.0), y), 1.7, CARBURANT, true, -1.0, true)
	if E.dz and th > 2.0 * PI - 0.2 and th < 2.0 * PI + 0.35:
		for an: float in [-0.9, -0.45, 0.0, 0.45, 0.9]:
			draw_line(Vector2(0, -deck - toit + 4.0), Vector2(sin(an) * bore * 0.36, minf(cy, -deck - toit + 4.0 + cos(an) * bore * 0.3)), CARBURANT, 3.0 / sc, true)
	# soupapes et flèches d'écoulement
	for sg: float in [-1.0, 1.0]:
		var ouvert := io if sg < 0.0 else eo
		var A := Vector2(sg * bore * 0.42, -deck - toit * 0.16)
		var B := Vector2(sg * bore * 0.08, -deck - toit * 0.84)
		var d := (B - A).normalized()
		var v := Vector2(-sg * absf(d.y), absf(d.x))       # vers l'intérieur de la chambre
		var o := v * ouvert * bore * 0.11
		draw_line(A + o, B + o, TRAIT, 5.5 / sc, true)
		draw_line((A + B) / 2.0 + o, (A + B) / 2.0 + o - v * hh * 0.72, TRAIT, 2.6 / sc, true)
		if ouvert > 0.05:
			var a := Vector2(sg * (bore / 2 + WL - 4.0), -deck - hh * 0.64)
			var b := Vector2(sg * bore * 0.27, -deck - toit * 0.75)
			for i in 3:
				var t := fmod(i / 3.0 + fmod(th * 1.6, 1.0), 1.0)
				if sg > 0.0:
					t = 1.0 - t
				var p := a.lerp(b, t)
				var an := (b - a).angle() + (0.0 if sg < 0.0 else PI)
				draw_polyline(PackedVector2Array([p - Vector2.from_angle(an - 0.6) * 9.0, p, p - Vector2.from_angle(an + 0.6) * 9.0]), frais if sg < 0.0 else Color(0.75, 0.72, 0.7), 3.0 / sc, true)
	# bougie ou injecteur
	_poly([Vector2(-5, -deck - hh + 6), Vector2(5, -deck - hh + 6), Vector2(5, -deck - toit + 2), Vector2(-5, -deck - toit + 2)], SOMBRE if E.dz else METAL, lw)
	if not E.dz and S.fuelSys != "di" and S.fuelSys != "carb":
		draw_line(Vector2(-bore * 0.5, -deck - hh * 0.98), Vector2(-bore * 0.38, -deck - hh * 0.7), SOMBRE, 6.0 / sc, true)
	if not E.dz and th > 2.0 * PI - 0.3 and th < 2.0 * PI - 0.05:
		for i in 8:
			draw_line(Vector2(0, -deck - toit + 5.0), Vector2(0, -deck - toit + 5.0) + Vector2.from_angle(i * PI / 4.0 + th * 9.0) * 13.0, ETINCELLE, 2.4 / sc, true)
	# équipage mobile
	var maneton := Vector2(r * sin(th), -r * cos(th))
	var cp_ := PackedVector2Array([Vector2.ZERO])
	for i in 17:
		cp_.append(Vector2.from_angle(th + PI / 2.0 - 0.95 + 1.9 * i / 16.0) * rc * 0.84)
	draw_colored_polygon(cp_, SOMBRE.darkened(0.25))
	draw_line(maneton, Vector2(0, -s), SOMBRE, bore * 0.13, true)
	_poly([Vector2(-bore / 2 + 1.5, cy), Vector2(bore / 2 - 1.5, cy), Vector2(bore / 2 - 1.5, cy + jupe), Vector2(-bore / 2 + 1.5, cy + jupe)], METAL, lw)
	for f: float in [0.16, 0.3]:
		draw_line(Vector2(-bore / 2 + 2, cy + jupe * f), Vector2(bore / 2 - 2, cy + jupe * f), SOMBRE.darkened(0.4), 1.6 / sc)
	draw_circle(Vector2(0, -s), bore * 0.1, SOMBRE, true, -1.0, true)
	draw_circle(maneton, bore * 0.13, TRAIT, true, -1.0, true)
	draw_circle(Vector2.ZERO, bore * 0.16, FOND, true, -1.0, true)
	draw_arc(Vector2.ZERO, bore * 0.16, 0, TAU, 32, TRAIT, lw, true)
	draw_set_transform(Vector2.ZERO)
	_texte(Vector2(6, 18), "Admission", 13, frais.lightened(0.3))
	_texte(Vector2(6, 18), "Échappement", 13, Color(0.75, 0.72, 0.7), zone.size.x)
	# relevés
	var x0 := size.x * 0.5
	var l0 := size.x * 0.5 - 14.0
	_texte(Vector2(x0, 24), "%d. %s" % [ph + 1, TEMPS[ph]], 23, Color.WHITE)
	_lignes(x0, 52.0, l0, [["Angle du vilebrequin", "%d° sur 720°" % int(roundf(rad_to_deg(th)))], ["Pression", OutilsBE.nombre(cp.p, 1 if float(cp.p) < 10.0 else 0) + " bar"], ["Température des gaz", OutilsBE.nombre(cp.T, -1) + " °C"],
		["Soupape d'admission", "ouverte" if io > 0.02 else "fermée"], ["Soupape d'échappement", "ouverte" if eo > 0.02 else "fermée"]])
	_pression(Rect2(x0 + 34.0, 184.0, l0 - 38.0, size.y - 184.0 - 28.0), x0, th, float(cp.p), ph)


## Pression dans le cylindre sur les deux tours.
func _pression(z: Rect2, x0: float, th: float, p: float, ph: int) -> void:
	var sig := "%.3f|%.3f" % [banc.etat.ld, banc.etat.pr]
	if sig != _sig:                       # la courbe ne change qu'avec la charge ou la suralimentation
		_sig = sig
		_pts.clear()
		for a in range(0, 721, 4):
			_pts.append(physique(banc.E, deg_to_rad(a) * 0.99999, banc.etat.ld, banc.etat.pr, 500.0).p)
	var maxi_ := 1.0
	for v in _pts:
		maxi_ = maxf(maxi_, v)
	var pas := GrapheBE.pas(maxi_, 3)
	var haut := ceilf(maxi_ / pas) * pas
	_texte(Vector2(x0, z.position.y - 12.0), "Pression dans le cylindre (bar)", 13, Color(1, 1, 1, 0.6))
	for i in int(haut / pas) + 1:
		var y := z.end.y - i * pas / haut * z.size.y
		draw_line(Vector2(z.position.x, y), Vector2(z.end.x, y), Color(1, 1, 1, 0.14))
		_texte(Vector2(x0, y + 4.0), OutilsBE.nombre(i * pas), 12, Color(1, 1, 1, 0.55), 28.0)
	for i in 4:
		var x := z.position.x + i * z.size.x / 4.0
		if i > 0:
			draw_line(Vector2(x, z.position.y), Vector2(x, z.end.y), Color(1, 1, 1, 0.14))
		draw_string(get_theme_default_font(), Vector2(x, z.end.y + 18.0), ["Adm.", "Comp.", "Détente", "Éch."][i], HORIZONTAL_ALIGNMENT_CENTER, z.size.x / 4.0, 12, Color.WHITE if i == ph else Color(1, 1, 1, 0.55))
	var c := PackedVector2Array()
	for i in _pts.size():
		c.append(Vector2(z.position.x + i * 4 / 720.0 * z.size.x, z.end.y - _pts[i] / haut * z.size.y))
	draw_polyline(c, Color(1.0, 0.62, 0.25), 2.0, true)
	var m := Vector2(z.position.x + th / (4.0 * PI) * z.size.x, z.end.y - p / haut * z.size.y)
	draw_line(Vector2(m.x, z.position.y), Vector2(m.x, z.end.y), Color(1, 1, 1, 0.5))
	draw_circle(m, 5.0, Color(1.0, 0.62, 0.25), true, -1.0, true)


# ═══════════ Rotatif ═══════════

func _rotatif() -> void:
	var E := banc.E
	var R := float(E.S.bore)
	var e := R / 7.0
	var a := angle * 1.5
	var zone := Rect2(6, 26, size.x * 0.48, size.y - 48)
	var sc := minf(zone.size.x / (2.0 * (R + e) + 90.0), zone.size.y / (2.0 * (R - e) + 110.0))
	var lw := 1.5 / sc
	var epi := func(t: float) -> Vector2: return Vector2(e * cos(3.0 * t) + R * cos(t), e * sin(3.0 * t) + R * sin(t))
	var C := Vector2(cos(a), sin(a)) * e
	var frais := Color(0.27, 0.59, 0.92) if E.S.fuelSys == "di" else Color(0.24, 0.65, 0.75)
	var couleurs := [Color(frais, 0.5), Color(frais, 0.85), Color(1.0, 0.59, 0.16, 0.9), Color(BRULE, 0.7)]
	draw_set_transform(zone.get_center(), 0.0, Vector2(sc, sc))
	var hw := R + e + 34.0
	var hh := R - e + 40.0
	_poly([Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)], CREUX, lw)
	var piste := []
	for i in 120:
		piste.append(epi.call(i / 120.0 * TAU))
	# conduits en haut : échappement à gauche, admission à droite
	for x: Array in [[248.0, Color(BRULE, 0.6)], [292.0, Color(frais, 0.4)]]:
		var q: Vector2 = epi.call(deg_to_rad(x[0]))
		_poly([q + Vector2(-13, 4), q + Vector2(13, 4), Vector2(q.x + 13, -hh), Vector2(q.x - 13, -hh)], x[1], lw)
	_poly(piste, FOND)
	# côté du rotor : courbe d'une arête à l'autre
	var cote := func(t0: float) -> Array:
		var A: Vector2 = epi.call(t0)
		var B: Vector2 = epi.call(t0 + TAU / 3.0)
		var Q := C + Vector2.from_angle(t0 + PI / 3.0) * 0.9 * R
		return range(13).map(func(i: int) -> Vector2: return A.lerp(Q, i / 12.0).lerp(Q.lerp(B, i / 12.0), i / 12.0))
	var etincelle := false
	for k in 3:
		var t0 := a / 3.0 + TAU * k / 3.0
		var deg := rad_to_deg(fposmod(t0 + PI / 3.0, TAU))
		var ph := 0 if deg >= 270.0 else (1 if deg < 90.0 else (2 if deg < 180.0 else 3))
		etincelle = etincelle or (deg > 84.0 and deg < 96.0)
		var ch := range(25).map(func(i: int) -> Vector2: return epi.call(t0 + i / 24.0 * TAU / 3.0))
		var retour: Array = cote.call(t0)
		retour.reverse()
		ch.append_array(retour.slice(1, -1))
		var col: Color = couleurs[ph]
		if ph == 2:
			col = Color(1.0, 0.63, 0.16, 0.95).lerp(Color(0.59, 0.35, 0.27, 0.55), (deg - 90.0) / 90.0)
		var v := PackedVector2Array(ch)
		if not Geometry2D.triangulate_polygon(v).is_empty():
			draw_colored_polygon(v, col)
			if ph == 2 and deg < 120.0:
				_flamme(v, Vector2(0, R - e), maxf(4.0, R * 0.9 * (deg - 88.0) / 32.0))
	piste.append(piste[0])
	draw_polyline(PackedVector2Array(piste), TRAIT, lw * 1.3, true)
	var rotor := []
	for k in 3:
		rotor.append_array((cote.call(a / 3.0 + TAU * k / 3.0) as Array).slice(0, -1))
	_poly(rotor, METAL, lw)
	for k in 3:
		draw_circle(epi.call(a / 3.0 + TAU * k / 3.0), 3.2, TRAIT, true, -1.0, true)
	draw_arc(C, 3.0 * e, 0, TAU, 40, SOMBRE.darkened(0.3), lw, true)
	draw_circle(C, R * 0.3, SOMBRE, true, -1.0, true)
	draw_circle(Vector2.ZERO, 2.0 * e, CREUX, true, -1.0, true)
	draw_circle(Vector2.ZERO, R * 0.13, FOND, true, -1.0, true)
	draw_arc(Vector2.ZERO, R * 0.13, 0, TAU, 24, TRAIT, lw, true)
	for d: float in [80.0, 100.0]:
		var q: Vector2 = epi.call(deg_to_rad(d))
		_poly([q + Vector2(-5, 0), q + Vector2(5, 0), q + Vector2(5, 34), q + Vector2(-5, 34)], METAL, lw)
		if etincelle:
			for i in 6:
				draw_line(q - Vector2(0, 3), q - Vector2(0, 3) + Vector2.from_angle(i * PI / 3.0 + a * 5.0) * 11.0, ETINCELLE, 2.4 / sc, true)
	draw_set_transform(Vector2.ZERO)
	_texte(Vector2(6, 18), "Échappement", 13, Color(0.75, 0.72, 0.7))
	_texte(Vector2(6, 18), "Admission", 13, frais.lightened(0.3), zone.size.x)
	draw_string(get_theme_default_font(), Vector2(6, size.y - 6), "Bougies", HORIZONTAL_ALIGNMENT_CENTER, zone.size.x, 13, Color(1, 1, 1, 0.6))
	var x0 := size.x * 0.54
	_texte(Vector2(x0, 26), "Cycle Wankel", 23, Color.WHITE)
	for i in 4:
		draw_rect(Rect2(x0, 46 + i * 24, 16, 14), couleurs[i])
		_texte(Vector2(x0 + 24, 58 + i * 24), TEMPS[i], 15, Color.WHITE)
	_lignes(x0, 170.0, size.x * 0.46 - 14.0, [["Arbre excentrique", "%d°" % int(roundf(rad_to_deg(fposmod(a, TAU))))], ["Rotor", "%d°" % int(roundf(rad_to_deg(fposmod(a / 3.0, TAU))))], ["Rotors", str(int(E.rot))], ["Chambre", OutilsBE.nombre(E.disp / E.rot) + " cm³"], ["Cylindrée", OutilsBE.nombre(E.disp) + " cm³"]])
