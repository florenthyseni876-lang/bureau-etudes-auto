class_name RouesVoiture
extends RefCounted
## Roues et freins (js/44-meca-voitures.js §6) : pneu à flancs arrondis et sillons, jante (tonneau + rayons effilés selon
## la gamme : tôle à enjoliveur, 5 ou 7 branches, branches jumelées, maillage fin), écrous, valve ; disque ou tambour, étrier.
## Axe de la roue suivant X, face extérieure vers +X (roue gauche) ; la roue droite est tournée d'un demi-tour.

## Dessins de jante : nombre de rayons, largeurs au moyeu et au bord, épaisseur, rayons fins intercalés, jumelage, anneau.
const JANTES := {
	"enjo": {"n": 14, "w0": 0.02, "w1": 0.034, "ep": 0.012},
	"a5": {"n": 5, "w0": 0.05, "w1": 0.085, "ep": 0.026},
	"a7": {"n": 7, "w0": 0.036, "w1": 0.058, "ep": 0.024},
	"a10": {"n": 10, "w0": 0.022, "w1": 0.034, "ep": 0.022, "fin": true},
	"tw5": {"n": 5, "w0": 0.02, "w1": 0.03, "ep": 0.024, "paire": 0.13},
	"mesh": {"n": 18, "w0": 0.013, "w1": 0.016, "ep": 0.018, "anneau": true},
	# jantes de la personnalisation (js/58, donnees/tuning.json) : « vrille » = décalage du rayon au bord (rad), « croise » =
	# deux nappes de sens contraires, « creux » = enfoncement du moyeu (m)
	"etoile5": {"n": 5, "w0": 0.045, "w1": 0.1, "ep": 0.03, "creux": 0.012},
	"multi10": {"n": 10, "w0": 0.024, "w1": 0.03, "ep": 0.026, "fin": true},
	"turbine": {"n": 14, "w0": 0.024, "w1": 0.045, "ep": 0.02, "vrille": 0.42, "creux": 0.01},
	"grille": {"n": 14, "w0": 0.014, "w1": 0.014, "ep": 0.018, "vrille": 0.36, "croise": true, "anneau": true, "creux": 0.015},
	"rally": {"n": 4, "w0": 0.1, "w1": 0.15, "ep": 0.032, "decale": 0.785},
	"concave": {"n": 6, "w0": 0.05, "w1": 0.075, "ep": 0.03, "creux": 0.05},
}

static var _cache := {}
static var _verrou := Mutex.new()   ## les roues se calculent aussi en tâche de fond


## Dessin de jante selon la gamme : tôle (populaires), 5 ou 7 rayons, jumelés (premium), maillage fin (sportives).
static func style_jante(car: Dictionary) -> String:
	var rim := str(car.get("rim", "a5"))
	var cat := str(car.get("cat", ""))
	if rim == "steel":
		return "steel"
	if cat == "sport":
		return "mesh" if rim == "a10" else "tw5"
	if cat == "prem":
		return "tw5" if rim == "a10" else "a7"
	return rim


## Rayon de jante effilé (large côté bord, fin côté moyeu), légèrement bombé, de r0 à r1 (axe de la roue = Y).
static func rayon_jante(r0: float, r1: float, w0: float, w1: float, ep: float, y0: float, y1: float, angle: float, vrille: float = 0.0) -> GeoVoiture:
	var g := GeoVoiture.new()
	for e: Array in [[r0, w0, y0, angle], [r1, w1, y1, angle + vrille]]:
		var d := Vector3(cos(e[3]), 0, sin(e[3]))
		var t := Vector3(-sin(e[3]), 0, cos(e[3]))
		for sw: float in [-1.0, 1.0]:
			for se: float in [-1.0, 1.0]:
				g.p.append(d * float(e[0]) + t * (sw * float(e[1]) / 2.0) + Vector3(0, float(e[2]) + se * ep / 2.0, 0))
	g.i = PackedInt32Array([0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3])
	GeoVoiture._corriger_sens(g)
	g.calculer_normales()
	return g


static func rayons(parts: Array, style: String, R: float, hub_r: float, yo: float) -> void:
	var J: Dictionary = JANTES.get(style, JANTES.a5)
	var nb := int(J.n)
	var creux := float(J.get("creux", 0.0))
	var vrille := float(J.get("vrille", 0.0))
	for k in nb:
		var a := float(k) / nb * TAU + float(J.get("decale", 0.0))
		var angles := [a - float(J.paire), a + float(J.paire)] if float(J.get("paire", 0.0)) > 0.0 else [a]
		for an: float in angles:
			parts.append(rayon_jante(hub_r, R * 0.96, J.w0, J.w1, J.ep, yo + 0.012 - creux, yo - 0.006 + creux * 0.3, an, vrille))
			if J.get("croise", false):
				parts.append(rayon_jante(hub_r, R * 0.96, J.w0, J.w1, J.ep * 0.9, yo + 0.01 - creux, yo - 0.009 + creux * 0.3, an, -vrille))
		if J.get("fin", false):
			parts.append(rayon_jante(hub_r + 0.01, R * 0.9, 0.012, 0.014, 0.012, yo + 0.006, yo - 0.012, a + TAU / (2.0 * nb)))
	if J.get("anneau", false):
		parts.append(GeoVoiture.cyg(R * 0.62, R * 0.62, 0.014, 32, Vector3(0, yo - 0.004, 0)))
	if float(J.get("paire", 0.0)) > 0.0:
		parts.append(GeoVoiture.cyg(hub_r + 0.03, hub_r + 0.03, 0.02, 24, Vector3(0, yo + 0.004, 0)))


## Pneu : flanc arrondi, épaulement, deux sillons de bande de roulement (profil tourné autour de l'axe).
static func pneu(t: Dictionary, w: float, rim_r: float, seg: int) -> GeoVoiture:
	var rt: float = t.rt
	var sw := rt - rim_r
	var prof := PackedVector2Array([
		Vector2(rim_r + 0.002, -w * 0.36), Vector2(rim_r + sw * 0.2, -w * 0.485), Vector2(rim_r + sw * 0.5, -w * 0.514),
		Vector2(rim_r + sw * 0.54, -w * 0.5195), Vector2(rim_r + sw * 0.66, -w * 0.5195), Vector2(rim_r + sw * 0.7, -w * 0.514),
		Vector2(rt - 0.022, -w * 0.47), Vector2(rt - 0.007, -w * 0.41), Vector2(rt - 0.0015, -w * 0.34),
		Vector2(rt, -w * 0.3), Vector2(rt, -w * 0.12), Vector2(rt - 0.0035, -w * 0.1), Vector2(rt - 0.0035, -w * 0.06), Vector2(rt, -w * 0.04),
		Vector2(rt, w * 0.04), Vector2(rt - 0.0035, w * 0.06), Vector2(rt - 0.0035, w * 0.1), Vector2(rt, w * 0.12),
		Vector2(rt, w * 0.3), Vector2(rt - 0.0015, w * 0.34), Vector2(rt - 0.007, w * 0.41), Vector2(rt - 0.022, w * 0.47),
		Vector2(rim_r + sw * 0.7, w * 0.514), Vector2(rim_r + sw * 0.66, w * 0.5195), Vector2(rim_r + sw * 0.54, w * 0.5195),
		Vector2(rim_r + sw * 0.5, w * 0.514), Vector2(rim_r + sw * 0.2, w * 0.485), Vector2(rim_r + 0.002, w * 0.36),
		Vector2(rim_r - 0.004, w * 0.3), Vector2(rim_r - 0.004, -w * 0.3), Vector2(rim_r + 0.002, -w * 0.36),
	])
	return GeoVoiture.tour(prof, seg)


## Roue complète : {pneu, jante, jante_nue (sans écrous), largeur de jante}. Axe X, face vers +X. Mise en cache.
static func roue(t: Dictionary, style: String, nn: int, seg: int = 32) -> Dictionary:
	var cle := "%s|%s|%s|%s|%d|%d" % [t.w, t.a, t.rim, style, nn, seg]
	_verrou.lock()
	if _cache.has(cle):
		var deja: Dictionary = _cache[cle]
		_verrou.unlock()
		return deja
	_verrou.unlock()
	var w: float = t.w
	var rim_r: float = t.rimR
	var R := rim_r - 0.004
	var tire := pneu(t, w, rim_r, seg)
	var rw := minf(w * 0.82, 0.28)
	var yo := rw / 2.0 - 0.03
	var hub_r := 0.052
	var parts := []
	parts.append(GeoVoiture.tour(PackedVector2Array([Vector2(R * 0.78, -rw / 2.0), Vector2(R * 0.96, -rw / 2.0 + 0.012), Vector2(R, -rw / 2.0 + 0.03),
		Vector2(R, rw / 2.0 - 0.02), Vector2(R * 0.995, rw / 2.0 - 0.006), Vector2(R * 0.97, rw / 2.0)]), maxi(14, seg - 4)))
	if style == "steel":
		parts.append(GeoVoiture.cyg(R * 0.93, R * 0.93, 0.012, 28, Vector3(0, rw / 2.0 - 0.09, 0)))
		parts.append(GeoVoiture.cyg(R * 0.55, R * 0.55, 0.01, 24, Vector3(0, rw / 2.0 - 0.083, 0)))
		for k in 6:
			var a := k / 6.0 * TAU
			parts.append(GeoVoiture.cyg(0.012, 0.012, 0.014, 8, Vector3(cos(a) * R * 0.74, rw / 2.0 - 0.083, sin(a) * R * 0.74)))
		parts.append(GeoVoiture.cyg(0.062, 0.07, 0.03, 20, Vector3(0, rw / 2.0 - 0.07, 0)))
		rayons(parts, "enjo", R * 0.93, 0.07, rw / 2.0 - 0.075)   # enjoliveur à fentes radiales
	else:
		rayons(parts, style, R, hub_r, yo)
		yo -= float((JANTES.get(style, {}) as Dictionary).get("creux", 0.0))   # moyeu, écrous et cache suivent les rayons
		parts.append(GeoVoiture.cyg(hub_r + 0.012, hub_r + 0.016, 0.042, 20, Vector3(0, yo + 0.004, 0)))
		parts.append(GeoVoiture.cyg(0.012, 0.012, 0.036, 8, Vector3(0, yo + 0.01, 0)))
	var nue := GeoVoiture.fusionner(parts.map(func(g: GeoVoiture) -> GeoVoiture: return g.copie()))
	# écrous (au même endroit que ceux du geste de dépose de la version web) et valve
	for k in nn:
		var a := float(k) / nn * TAU + 0.31
		parts.append(GeoVoiture.cyg(0.0145, 0.0145, 0.026, 6, Vector3(cos(a) * 0.056, yo + 0.038, sin(a) * 0.056)))
	if style != "steel":
		parts.append(GeoVoiture.cyg(0.007, 0.007, 0.03, 6, Vector3(cos(TAU * 0.62) * R * 0.9, yo - 0.02, sin(TAU * 0.62) * R * 0.9)))
	var jante := GeoVoiture.fusionner(parts)
	var axe := Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO)
	tire.transformer(axe)
	jante.transformer(axe)
	nue.transformer(axe)
	var r := {"pneu": tire, "jante": jante, "jante_nue": nue, "rw": rw}
	_verrou.lock()
	_cache[cle] = r
	_verrou.unlock()
	return r


## Frein d'une roue : {disque, etrier (ou null), d (rayon)}. Disque ventilé, plein, ou tambour ; axe X.
static func frein(car: Dictionary, avant: bool) -> Dictionary:
	var b: Dictionary = car.get("brk", {"f": "disc", "fd": 280, "r": "drum", "rd": 203})
	var d := float(b.fd if avant else b.rd) / 2000.0
	var genre := str(b.f if avant else b.r)
	var cle := "frein|%s|%s|%s" % [genre, d, str(car.get("cat", "")) == "sport"]
	_verrou.lock()
	if _cache.has(cle):
		var deja: Dictionary = _cache[cle]
		_verrou.unlock()
		return deja
	_verrou.unlock()
	var disque := []
	var etrier := []
	if genre == "drum":
		disque.append(GeoVoiture.cyx(d * 0.98, 0.075, 22, Vector3.ZERO))
		disque.append(GeoVoiture.cyx(d * 0.8, 0.01, 20, Vector3(-0.044, 0, 0)))
		disque.append(GeoVoiture.cyx(0.06, 0.03, 12, Vector3(0.04, 0, 0)))
	else:
		disque.append(GeoVoiture.cyx(d, 0.026, 28, Vector3.ZERO))
		disque.append(GeoVoiture.cyx(d * 0.36, 0.05, 20, Vector3(0.03, 0, 0)))
		disque.append(GeoVoiture.cyx(d * 0.97, 0.02, 28, Vector3(-0.004, 0, 0)))
		if genre == "vent":
			for k in 16:
				var a := k / 16.0 * TAU
				disque.append(GeoVoiture.cyx(0.007, 0.03, 6, Vector3(0, cos(a) * d * 0.78, sin(a) * d * 0.78)))
		var ca := 0.9
		var rc := d * 0.86
		etrier.append(GeoVoiture.bxg(0.08, 0.1, 0.15, Vector3(0, sin(ca) * rc, -cos(ca) * rc)))
		etrier.append(GeoVoiture.bxg(0.085, 0.024, 0.17, Vector3(0, sin(ca) * rc + 0.06, -cos(ca) * rc)))
	var r := {"disque": GeoVoiture.fusionner(disque), "etrier": GeoVoiture.fusionner(etrier) if not etrier.is_empty() else null, "d": d, "tambour": genre == "drum"}
	_verrou.lock()
	_cache[cle] = r
	_verrou.unlock()
	return r


## Roue simplifiée pour le niveau de détail lointain : un cylindre (pneu) et un disque (jante).
static func roue_lointaine(t: Dictionary) -> Dictionary:
	var cle := "loin|%s|%s|%s" % [t.w, t.a, t.rim]
	_verrou.lock()
	if _cache.has(cle):
		var deja: Dictionary = _cache[cle]
		_verrou.unlock()
		return deja
	_verrou.unlock()
	var axe := Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO)
	var w: float = t.w
	var tire := GeoVoiture.cylindre(t.rt, t.rt, w * 0.95, 14).transformer(axe)
	var jante := GeoVoiture.cylindre(float(t.rimR) * 0.95, float(t.rimR) * 0.95, 0.01, 12).transformer(Transform3D(axe.basis, Vector3(w * 0.48, 0, 0)))
	var r := {"pneu": tire, "jante": jante}
	_verrou.lock()
	_cache[cle] = r
	_verrou.unlock()
	return r
