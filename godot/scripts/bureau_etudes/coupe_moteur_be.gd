class_name CoupeMoteurBE
extends Control
## Le moteur entier en coupe, dessiné et animé (portage de js/06 drawEngine) : à gauche vu de face, à droite vu de côté, une rangée
## complète (de dessus pour un moteur à plat). Chaque piston est à sa place dans l'ordre d'allumage ; la chambre qui brûle s'éclaire.
## Le rotatif n'a ni pistons ni rangée : son dessin est celui des quatre temps (CycleBE).

const TRAIT := Color(0.82, 0.85, 0.9)
const TRAIT_2 := Color(0.56, 0.6, 0.67)
const CARTER := Color(0.16, 0.175, 0.205)
const CREUX := Color(0.07, 0.075, 0.09)
const METAL := Color(0.62, 0.65, 0.7)
const AXE := Color(0.5, 0.54, 0.6, 0.8)
const FEU := Color(1.0, 0.6, 0.12)

var moteur: MoteurBE
var angle := 0.7:                 ## vilebrequin, en radians ; un cycle fait 4π
	set(a):
		angle = fposmod(a, 4.0 * PI)
		queue_redraw()
var _lw := 1.0
var _bore := 80.0
var _r := 40.0                    ## rayon de manivelle
var _l := 136.0                   ## bielle
var _pc := 27.0                   ## axe du piston à sa calotte
var _ph := 50.0                   ## hauteur du piston
var _joint := 200.0               ## du vilebrequin au plan de joint
var _haut := 260.0                ## du vilebrequin au-dessus de la culasse
var _culasse := 60.0
var _carter := 74.0               ## demi-largeur du carter
var _origine := Vector2.ZERO
var _echelle := 1.0


func _init() -> void:
	clip_contents = true


func montrer(E: MoteurBE) -> void:
	moteur = E
	var S := E.S
	_bore = float(S.bore)
	_r = float(S.stroke) * 0.5
	_l = float(S.stroke) * 1.7
	_pc = _bore * 0.34
	_ph = _bore * 0.62
	_joint = _r + _l + _pc + 3.0
	_culasse = _bore * 0.5 + float({"ohv": 22.0, "sohc": 40.0}.get(S.valvetrain, 52.0))
	_haut = _joint + _culasse
	_carter = _r + 34.0
	queue_redraw()


## Axe du piston au-dessus du vilebrequin pour une manivelle à `phi` du point mort haut.
func hauteur(phi: float) -> float:
	return _r * cos(phi) + sqrt(_l * _l - pow(_r * sin(phi), 2.0))


## Cylindres d'une rangée, et leur angle d'allumage en degrés.
func rangee() -> Array:
	var c: Dictionary = moteur.c
	var k := int(c.n) if c.lay == "I" else (int(c.n) / 4 if c.get("w") else int(c.n) / 2)
	var feux: Dictionary = OutilsBE.table("BANKFIRE")
	var l: Array = feux.get(str(k), feux["4"])
	return range(k).map(func(i: int) -> float: return float(l[i % l.size()]))


## Degrés écoulés depuis l'allumage à `feu`, de 0 à 720.
func depuis_feu(feu: float) -> float:
	return fposmod(rad_to_deg(angle) - feu, 720.0)


# ═══════════ Dessin ═══════════

func _repere(o: Vector2, rot := 0.0, miroir := 1.0) -> void:
	draw_set_transform(o, rot, Vector2(_echelle, _echelle * miroir))


func _boite(x: float, y: float, w: float, h: float, fond: Color, trait_ := Color.TRANSPARENT) -> void:
	draw_rect(Rect2(x, y, w, h), fond)
	if trait_.a > 0.0:
		draw_rect(Rect2(x, y, w, h), trait_, false, _lw)


func _rond(p: Vector2, r: float, fond: Color, trait_ := Color.TRANSPARENT) -> void:
	draw_circle(p, r, fond)
	if trait_.a > 0.0:
		draw_arc(p, r, 0.0, TAU, 40, trait_, _lw, true)


func _lueur(x: float, deg: float, s: float) -> void:
	if deg < 110.0:
		_boite(x - _bore * 0.5, -_joint, _bore, maxf(2.0, _joint - s - _pc), Color(FEU, (1.0 - deg / 110.0) * 0.85))


func _piston(x: float, s: float) -> void:
	var y := -s - _pc
	_boite(x - _bore * 0.5 + 1.5, y, _bore - 3.0, _ph, METAL, TRAIT)
	for f: float in [0.16, 0.3]:
		draw_line(Vector2(x - _bore * 0.5 + 2.0, y + _ph * f), Vector2(x + _bore * 0.5 - 2.0, y + _ph * f), CARTER, _lw)
	_rond(Vector2(x, -s), _bore * 0.1, CREUX, TRAIT)


func _texte(p: Vector2, t: String) -> void:
	draw_string(get_theme_default_font(), p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, AXE.lightened(0.35))


func _draw() -> void:
	if moteur == null or moteur.rot or size.x < 60.0 or size.y < 60.0:
		return
	var c: Dictionary = moteur.c
	var feux := rangee()
	var pas := _bore + 9.0
	var long := feux.size() * pas + 110.0
	var plat: bool = c.lay == "F"
	var bancs: Array = [0.0]
	if c.lay == "V":
		bancs = [-float(c.ang) * 0.5, float(c.ang) * 0.5]
	elif plat:
		bancs = [-90.0, 90.0]
	# encombrement des deux vues, même échelle
	var fl := maxf(_bore + 70.0, 2.0 * _carter + 20.0)
	var fy := _haut
	var fh := _haut + _carter + 62.0
	if c.lay == "V":
		var a := deg_to_rad(float(c.ang) * 0.5)
		var hw := _bore * 0.5 + 20.0
		fl = maxf(fl, 2.0 * (_haut * sin(a) + hw * cos(a)))
		fy = _haut * cos(a) + hw * sin(a)
		fh = fy + _carter + 62.0
	elif plat:
		fl = 2.0 * _haut
		fy = maxf(_bore * 0.5 + 24.0, _carter) + 6.0
		fh = fy + _carter + 44.0
	var cl := long + 60.0
	var ch := 2.0 * _haut + 10.0 if plat else _haut + _carter + 62.0
	var cy := _haut + 5.0 if plat else _haut
	var part := clampf(fl / (fl + cl), 0.25, 0.6)
	var zf := Rect2(8, 24, size.x * part - 14, size.y - 48)
	var zc := Rect2(size.x * part + 6, 24, size.x * (1.0 - part) - 14, size.y - 48)
	_echelle = minf(minf(zf.size.x / fl, zf.size.y / fh), minf(zc.size.x / cl, zc.size.y / ch))
	_lw = 1.2 / _echelle
	_face(zf.position + Vector2(zf.size.x * 0.5, (zf.size.y - fh * _echelle) * 0.5 + fy * _echelle), bancs, plat, int(c.n))
	_cote(zc.position + Vector2((zc.size.x - cl * _echelle) * 0.5 + 16.0 * _echelle, (zc.size.y - ch * _echelle) * 0.5 + cy * _echelle), feux, pas, long, plat)
	draw_set_transform(Vector2.ZERO)
	_texte(Vector2(8, 16), "Vue de face")
	_texte(Vector2(zc.position.x, 16), "Vue de dessus" if plat else ("Vue de côté, une rangée de %d" % feux.size() if c.lay == "V" else "Vue de côté"))
	_texte(Vector2(8, size.y - 7), "Alésage %s × course %s mm" % [OutilsBE.nombre(_bore, 1), OutilsBE.nombre(2.0 * _r, 1)])


func _face(o: Vector2, bancs: Array, plat: bool, n: int) -> void:
	_repere(o)
	if not plat:
		_boite(-_carter * 0.82, _carter * 0.3, _carter * 1.64, _carter * 0.7 + 44.0, CARTER, TRAIT)
	for deg: float in bancs:
		_repere(o, deg_to_rad(deg))
		_boite(-_bore * 0.5 - 16.0, -_joint, _bore + 32.0, _joint - _carter * 0.7, CARTER, TRAIT)
		_boite(-_bore * 0.5, -_joint, _bore, 2.0 * _r + _ph + 8.0, CREUX)
		_boite(-_bore * 0.5 - 20.0, -_haut, _bore + 40.0, _culasse, CARTER, TRAIT)
		var y := -_haut + 18.0
		var arbres: Array = [] if moteur.S.valvetrain == "ohv" else ([0.0] if moteur.S.valvetrain == "sohc" else [-_bore * 0.27, _bore * 0.27])
		for x: float in arbres:
			_rond(Vector2(x, y), 12.0, CREUX, TRAIT)
	_repere(o)
	_rond(Vector2.ZERO, _carter, CARTER, TRAIT)
	for i in bancs.size():
		var b := deg_to_rad(float(bancs[i]))
		var phi := angle - b + (PI if plat and i == 1 else 0.0)
		var s := hauteur(phi)
		_repere(o, b)
		_lueur(0.0, depuis_feu((360.0 if plat else 720.0 / n) if i == 1 else 0.0), s)
		draw_line(Vector2(sin(phi), -cos(phi)) * _r, Vector2(0, -s), TRAIT_2, _bore * 0.13, true)
		_piston(0.0, s)
		draw_dashed_line(Vector2(0, -_haut - 10.0), Vector2.ZERO, AXE, _lw, 10.0 / _echelle)
	_repere(o)
	var contre := PackedVector2Array([Vector2.ZERO])
	for i in 17:
		contre.append(Vector2.from_angle(angle + PI * 0.5 + lerpf(-0.95, 0.95, i / 16.0)) * _carter * 0.84)
	draw_colored_polygon(contre, TRAIT_2)
	var m := Vector2(sin(angle), -cos(angle)) * _r
	_rond(m, _bore * 0.13, TRAIT)
	if plat:
		_rond(-m, _bore * 0.13, TRAIT)
	_rond(Vector2.ZERO, _bore * 0.16, CREUX, TRAIT)


func _cote(o: Vector2, feux: Array, pas: float, long: float, plat: bool) -> void:
	var tete: bool = moteur.S.valvetrain != "ohv"
	for banc: int in (2 if plat else 1):
		_repere(o, 0.0, -1.0 if banc == 1 else 1.0)
		var d := pas * 0.4 if banc == 1 else 0.0
		if plat:
			_boite(d, -_joint, long, _joint, CARTER, TRAIT)
		else:
			_boite(30.0, _carter - 4.0, long - 60.0, 48.0, CARTER, TRAIT)
			_boite(0.0, -_joint, long, _joint + _carter, CARTER, TRAIT)
		_boite(d - 4.0, -_haut, long + 8.0, _culasse, CARTER, TRAIT)
		for i in feux.size():
			var x := d + 55.0 + pas * (i + 0.5)
			var feu := float(feux[i]) + (360.0 if banc == 1 else 0.0)
			var phi := angle - deg_to_rad(feu)
			var s := hauteur(phi)
			var py := -_r * cos(phi)
			_boite(x - _bore * 0.5, -_joint, _bore, 2.0 * _r + _ph + 8.0, CREUX)
			_lueur(x, depuis_feu(feu), s)
			draw_line(Vector2(x, py), Vector2(x, -s), TRAIT_2, _bore * 0.13, true)
			_piston(x, s)
			draw_polyline(PackedVector2Array([Vector2(x - pas * 0.5, 0), Vector2(x - pas * 0.28, 0), Vector2(x - pas * 0.28, py), Vector2(x + pas * 0.28, py), Vector2(x + pas * 0.28, 0), Vector2(x + pas * 0.5, 0)]), TRAIT, _bore * 0.15)
			if tete:                    # came : un tour pour deux du vilebrequin
				var h := 7.0 + 5.0 * cos(phi * 0.5)
				_boite(x - _bore * 0.16, -_haut + 18.0 - h, _bore * 0.32, 2.0 * h, TRAIT_2)
		if tete:
			draw_line(Vector2(d + 20.0, -_haut + 18.0), Vector2(d + long - 20.0, -_haut + 18.0), TRAIT_2, 4.0)
	_repere(o)
	draw_line(Vector2(-14, 0), Vector2(55, 0), TRAIT, _bore * 0.15)
	draw_line(Vector2(long - 55.0, 0), Vector2(long + 24.0, 0), TRAIT, _bore * 0.15)
	_boite(long + 4.0, -(_carter + 24.0), 22.0, 2.0 * (_carter + 24.0), TRAIT_2, TRAIT)       # volant
	_boite(-18.0, -32.0, 14.0, 64.0, TRAIT_2, TRAIT)                                          # poulie
	draw_dashed_line(Vector2(-30, 0), Vector2(long + 44.0, 0), AXE, _lw, 10.0 / _echelle)
	if moteur.turbo:
		var deux := int(moteur.nt) > 1
		for x: float in ([80.0, long - 80.0] if deux else [long - 80.0]):
			var p := Vector2(x, -_joint * 0.42)
			_rond(p, 34.0, CREUX, TRAIT)
			_rond(p, 13.0, FEU, TRAIT)
			for j in 6:
				var a := angle * 3.0 + j * PI / 3.0      # 3 tours : le raccord se fait sans saut
				draw_line(p + Vector2.from_angle(a) * 13.0, p + Vector2.from_angle(a + 0.5) * 30.0, TRAIT, _lw)
	elif moteur.sc:
		var p := Vector2(long * 0.5 - 95.0, -_joint * 0.62)
		_boite(p.x, p.y, 190.0, 60.0, CREUX, TRAIT)
		for x: float in [50.0, 140.0]:
			_rond(p + Vector2(x, 30.0), 20.0, FEU, TRAIT)
