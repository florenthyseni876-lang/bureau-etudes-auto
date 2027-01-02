class_name SyntheLieux
extends RefCounted
## Sons des lieux hors du centre-ville, portés de js/40x (couches et événements) : campagne, montagne, autoroute, port, commissariat, logement, fontaines,
## terrasses. Calculés une fois dans le fil d'arrière-plan d'Ambiance. Les couches durent des nombres de secondes différents, pour que deux boucles jouées
## ensemble ne se répètent jamais au même moment.

const FREQ := 22050

var _graine := 1


## Filtre à deux pôles (biquad) ; `q` : résonance, ou largeur d'un passe-bande.
class Filtre:
	var b0 := 0.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var z1 := 0.0
	var z2 := 0.0

	func _init(genre: String, f: float, q: float) -> void:
		regler(genre, f, q)

	func regler(genre: String, f: float, q: float) -> void:
		var w := TAU * minf(f, FREQ * 0.45) / FREQ
		var c := cos(w)
		var al := sin(w) / (2.0 * q)
		var a0 := 1.0 + al
		match genre:
			"bas":
				b1 = (1.0 - c) / a0
				b0 = b1 * 0.5
				b2 = b0
			"haut":
				b1 = -(1.0 + c) / a0
				b0 = -b1 * 0.5
				b2 = b0
			_:
				b0 = al / a0
				b1 = 0.0
				b2 = -b0
		a1 = -2.0 * c / a0
		a2 = (1.0 - al) / a0

	func passer(x: float) -> float:
		var y := b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		return y


func _init(graine: int = 1) -> void:
	_graine = maxi(1, graine)


func _alea() -> float:
	_graine = (_graine * 1103515245 + 12345) & 0x7fffffff
	return float(_graine) / 1073741824.0 - 1.0


func _entre(a: float, b: float) -> float:
	return a + (_alea() * 0.5 + 0.5) * (b - a)


func _vide(secondes: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(int(secondes * FREQ))
	return s


## Bruit rose (méthode de P. Kellet) : autant d'énergie par octave, comme le vent.
func _rose(secondes: float) -> PackedFloat32Array:
	var s := _vide(secondes)
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for i in s.size():
		var w := _alea()
		a = 0.99765 * a + w * 0.099046
		b = 0.963 * b + w * 0.2965164
		c = 0.57 * c + w * 1.0526913
		s[i] = (a + b + c + w * 0.1848) * 0.15
	return s


## Courbe lente et irrégulière entre 0 et 1 : une nouvelle valeur toutes les `periode` secondes environ, rejointe en douceur ; `calme` > 1 : surtout des valeurs basses.
func _derive(n: int, periode: float, calme: float = 1.0) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(n)
	var i := 0
	var avant := pow(_entre(0, 1), calme)
	while i < n:
		var apres := pow(_entre(0, 1), calme)
		var m := int(periode * _entre(0.6, 1.4) * FREQ)
		for k in mini(m, n - i):
			var u := float(k) / m
			s[i + k] = lerpf(avant, apres, u * u * (3.0 - 2.0 * u))
		avant = apres
		i += m
	return s


## Force moyenne imposée à une couche (les volumes d'Ambiance se comparent alors entre eux), sans dépasser 0,95.
static func _egaliser(s: PackedFloat32Array, force: float) -> PackedFloat32Array:
	var somme := 0.0
	var crete := 0.0001
	for v in s:
		somme += v * v
		crete = maxf(crete, absf(v))
	var k := minf(force / sqrt(somme / s.size() + 1e-12), 0.95 / crete)
	for i in s.size():
		s[i] *= k
	return s


# ═══════════ Couches ═══════════

## Fond d'air : jamais de silence complet dehors.
func air() -> PackedFloat32Array:
	var s := _rose(13.0)
	var d := _derive(s.size(), 4.0)
	var bas := Filtre.new("bas", 1100.0, 0.5)
	var haut := Filtre.new("haut", 90.0, 0.5)
	for i in s.size():
		s[i] = haut.passer(bas.passer(s[i])) * (0.55 + 0.45 * d[i])
	return _egaliser(SyntheAmbiance.boucler(s, 1.0), 0.1)


## Vent dans les arbres : souffle par rafales, bruissement des feuilles qui le suit.
func feuillage() -> PackedFloat32Array:
	var s := _rose(19.0)
	var rafale := _derive(s.size(), 3.0, 1.6)
	var souffle := Filtre.new("bande", 650.0, 0.6)
	var feuilles := Filtre.new("haut", 3200.0, 0.6)
	for i in s.size():
		var r := rafale[i]
		if i % 256 == 0:
			souffle.regler("bande", 450.0 + 700.0 * r, 0.6)
		s[i] = souffle.passer(s[i]) * (0.25 + 0.75 * r) + feuilles.passer(s[i]) * (0.08 + 0.5 * r * r)
	return _egaliser(SyntheAmbiance.boucler(s, 1.2), 0.1)


## Flot de l'autoroute : souffle des pneus, grondement des camions.
func flot() -> PackedFloat32Array:
	var s := _rose(17.0)
	var d := _derive(s.size(), 2.5)
	var e := _derive(s.size(), 3.5)
	var pneus := Filtre.new("bande", 700.0, 0.5)
	var grave := Filtre.new("bas", 150.0, 0.7)
	for i in s.size():
		if i % 256 == 0:
			pneus.regler("bande", 550.0 + 400.0 * e[i], 0.5)
		s[i] = pneus.passer(s[i]) * (0.6 + 0.4 * d[i]) + grave.passer(s[i]) * 0.7 * (0.5 + 0.5 * e[i])
	return _egaliser(SyntheAmbiance.boucler(s, 1.0), 0.1)


## Logement : réfrigérateur et silence feutré de la pièce.
func frigo() -> PackedFloat32Array:
	var s := _rose(11.0)
	var bas := Filtre.new("bas", 260.0, 0.5)
	for i in s.size():
		var t := float(i) / FREQ
		s[i] = bas.passer(s[i]) * 0.5 + 0.1 * (0.5 * sin(TAU * 50.0 * t) + 0.5 * sin(TAU * 100.0 * t) + 0.25 * sin(TAU * 150.0 * t) + 0.1 * sin(TAU * 200.0 * t))
	return _egaliser(SyntheAmbiance.boucler(s, 0.5), 0.1)


## Fontaine : ruissellement et gouttes qui montent vers l'aigu.
func eau() -> PackedFloat32Array:
	var s := _rose(9.0)
	var haut := Filtre.new("haut", 500.0, 0.5)
	var clair := Filtre.new("bande", 2400.0, 0.8)
	for i in s.size():
		var x := haut.passer(s[i])
		s[i] = (x + clair.passer(x)) * 0.35
	var t := 0
	while t < s.size():
		var f := _entre(700.0, 2200.0)
		var monte := _entre(1.3, 1.8)
		var fort := _entre(0.015, 0.07)
		var ph := 0.0
		for k in mini(1100, s.size() - t):
			var u := float(k) / FREQ
			ph += TAU * f * lerpf(1.0, monte, minf(1.0, u / 0.04)) / FREQ
			s[t + k] += sin(ph) * fort * minf(1.0, u * 500.0) * exp(-u / 0.012)
		t += int(_entre(0.02, 0.12) * FREQ)
	return _egaliser(SyntheAmbiance.boucler(s, 0.5), 0.1)


const VOYELLES := [[750, 1250], [450, 1900], [400, 2100], [300, 2250], [470, 850], [330, 1850], [330, 800], [620, 1100], [550, 1600]]


## Ajoute une phrase murmurée (syllabes à deux formants, jamais de mots) à partir de l'échantillon `debut` ; renvoie l'échantillon où elle finit.
func _phrase(s: PackedFloat32Array, debut: int, duree: float, f0: float, fort: float) -> int:
	var i := debut
	var fin := mini(s.size(), debut + int(duree * FREQ))
	var ph := 0.0
	var f1 := Filtre.new("bande", 500.0, 5.0)
	var f2 := Filtre.new("bande", 1500.0, 7.0)
	while i < fin:
		var v: Array = VOYELLES[absi(_graine) % VOYELLES.size()]
		f1.regler("bande", v[0] * _entre(0.9, 1.1), 5.0)
		f2.regler("bande", v[1] * _entre(0.9, 1.1), 7.0)
		var m := int(_entre(0.08, 0.2) * FREQ)
		var k := float(i - debut) / (duree * FREQ)
		var f := f0 * (1.0 + 0.12 * sin(k * 3.0 + _alea() * 0.5) - 0.15 * k * k) * _entre(0.96, 1.05)
		var niv := fort * _entre(0.55, 1.0)
		var consonne := _alea() > 0.1
		for j in mini(m, s.size() - i):
			var u := float(j) / m
			ph = fmod(ph + f / FREQ, 1.0)
			var x := 2.0 * ph - 1.0
			s[i + j] += (f1.passer(x) + 0.55 * f2.passer(x)) * niv * sin(PI * minf(1.0, u * 1.1)) * 2.0
			if consonne and j < 700:
				s[i + j] += _alea() * niv * 0.05 * (1.0 - j / 700.0)
		i += m + int((_entre(0.18, 0.45) if _alea() > 0.74 else _entre(0.01, 0.05)) * FREQ)
	return i


## Terrasse de café : plusieurs tables qui murmurent, tasses et cuillères.
func terrasse() -> PackedFloat32Array:
	var s := _vide(15.0)
	for table in 3:
		var i := int(_entre(0.0, 2.0) * FREQ)
		while i < s.size():
			i = _phrase(s, i, _entre(0.8, 2.4), _entre(100.0, 140.0) if _alea() > 0.0 else _entre(180.0, 230.0), _entre(0.25, 0.45)) + int(_entre(0.3, 2.5) * FREQ)
	var t := int(FREQ * 0.5)
	while t < s.size():
		var f := _entre(2400.0, 4800.0)
		var fort := _entre(0.02, 0.05)
		for k in mini(4000, s.size() - t):
			s[t + k] += sin(TAU * f * k / FREQ) * fort * minf(1.0, k / 40.0) * exp(-k / 1100.0)
		t += int(_entre(0.6, 4.0) * FREQ)
	return _egaliser(SyntheAmbiance.boucler(s, 0.8), 0.1)


# ═══════════ Oiseaux et bêtes ═══════════

## Notes : [début (s), durée, fréquence de départ, d'arrivée, force, (fréquence finale)]. Les glissés et le rythme font l'oiseau.
func _chant(notes: Array, harmoniques: Array) -> PackedFloat32Array:
	var fin := 0.0
	for q: Array in notes:
		fin = maxf(fin, q[0] + q[1])
	var s := _vide(fin + 0.3)
	for q: Array in notes:
		var m := int(q[1] * FREQ)
		var d := int(q[0] * FREQ)
		var ph := 0.0
		for i in m:
			var u := float(i) / m
			var f: float
			if q.size() > 5:
				f = lerpf(q[2], q[3], u * 2.0) if u < 0.5 else lerpf(q[3], q[5], u * 2.0 - 1.0)
			else:
				f = lerpf(q[2], q[3], u)
			ph += TAU * f / FREQ
			var x := 0.0
			for h in harmoniques.size():
				if f * (h + 1) < FREQ * 0.45:
					x += sin(ph * (h + 1)) * float(harmoniques[h])
			s[d + i] += x * float(q[4]) * minf(1.0, u * 8.0) * minf(1.0, (1.0 - u) * 4.0)
	# un écho très bref : l'oiseau est dans un arbre, pas dans l'oreille
	for i in range(int(0.07 * FREQ), s.size()):
		s[i] += 0.16 * s[i - int(0.07 * FREQ)]
	return SyntheAmbiance.normaliser(s, 0.8)


func pinson() -> PackedFloat32Array:
	var notes := []
	var d := 0.0
	var f := _entre(4800.0, 5800.0)
	for i in 4 + int(_entre(0, 4)):
		notes.append([d, 0.055, f * (1.0 - i * 0.03), f * 0.72 * (1.0 - i * 0.03), _entre(0.6, 1.0)])
		d += 0.125 - i * 0.008
	for i in 3:
		notes.append([d, 0.07, 4100.0, 3100.0, 0.9])
		d += 0.09
	notes.append([d + 0.03, 0.28, 2900.0, 5200.0, 0.8, 3300.0])
	return _chant(notes, [1.0, 0.06, 0.02])


func merle() -> PackedFloat32Array:
	var notes := []
	var d := 0.0
	for i in 3 + int(_entre(0, 4)):
		var du := _entre(0.14, 0.34)
		var f := _entre(1350.0, 2700.0)
		notes.append([d, du, f, f * (_entre(0.7, 0.9) if _alea() < 0.0 else _entre(1.1, 1.3)), _entre(0.6, 1.0), f * _entre(0.95, 1.05)])
		d += du + _entre(0.04, 0.13)
	for i in 3 + int(_entre(0, 4)):
		notes.append([d, 0.04, _entre(4000.0, 6200.0), _entre(3000.0, 5000.0), 0.45])
		d += 0.055
	return _chant(notes, [1.0, 0.1, 0.03])


func moineau() -> PackedFloat32Array:
	var notes := []
	var d := 0.0
	for i in 3 + int(_entre(0, 6)):
		var f := _entre(2900.0, 3600.0)
		notes.append([d, _entre(0.06, 0.1), f, f * 1.35, _entre(0.5, 1.0), f * 0.95])
		d += _entre(0.17, 0.42)
	return _chant(notes, [1.0, 0.35, 0.18])


func mesange() -> PackedFloat32Array:
	var notes := []
	var d := 0.0
	var a := _entre(4800.0, 5600.0)
	var b := _entre(3200.0, 3800.0)
	for i in 3 + int(_entre(0, 4)):
		notes.append([d, 0.08, a, a * 0.93, 0.8])
		notes.append([d + 0.11, 0.1, b, b * 0.97, 0.9])
		d += _entre(0.29, 0.34)
	return _chant(notes, [1.0, 0.05])


func rougegorge() -> PackedFloat32Array:
	var notes := []
	var d := 0.0
	for i in 12 + int(_entre(0, 12)):
		var du := _entre(0.04, 0.12)
		var f := _entre(2600.0, 7000.0)
		notes.append([d, du, f, f * _entre(0.75, 1.3), _entre(0.35, 0.9)])
		d += du + _entre(0.0, 0.06)
	return _chant(notes, [1.0, 0.04])


## Goéland : cris glissés vers l'aigu puis le grave, timbre nasal.
func mouette() -> PackedFloat32Array:
	var s := _vide(0.0)
	var bande := Filtre.new("bande", 1700.0, 1.4)
	var f := _entre(700.0, 900.0)
	var ph := 0.0
	for k in 3 + int(_entre(0, 5)):
		var m := int((0.45 if k == 0 else _entre(0.2, 0.3)) * FREQ)
		for i in m:
			var u := float(i) / m
			ph = fmod(ph + f * (lerpf(1.0, 1.5, u / 0.3) if u < 0.3 else lerpf(1.5, 0.85, (u - 0.3) / 0.7)) / FREQ, 1.0)
			s.append(bande.passer(2.0 * ph - 1.0) * minf(1.0, u * 15.0) * minf(1.0, (1.0 - u) * 3.0))
		for i in int(_entre(0.05, 0.15) * FREQ):
			s.append(bande.passer(0.0))
	return SyntheAmbiance.normaliser(s, 0.7)


## Vache au loin : voix grave, la bouche s'ouvre puis se referme.
func vache() -> PackedFloat32Array:
	var d := _entre(1.4, 2.3)
	var s := _vide(d)
	var f := _entre(105.0, 135.0)
	var bouche := Filtre.new("bande", 280.0, 3.0)
	var bas := Filtre.new("bas", 1100.0, 0.7)
	var ouvre := _entre(600.0, 750.0)
	var ph := 0.0
	for i in s.size():
		var u := float(i) / s.size()
		ph = fmod(ph + f * (lerpf(0.85, 1.15, u / 0.35) if u < 0.35 else lerpf(1.15, 0.95, (u - 0.35) / 0.65)) / FREQ, 1.0)
		if i % 64 == 0:
			bouche.regler("bande", lerpf(280.0, ouvre, u / 0.4) if u < 0.4 else lerpf(ouvre, 350.0, (u - 0.4) / 0.6), 3.0)
		s[i] = bas.passer(bouche.passer(2.0 * ph - 1.0)) * minf(1.0, u * d * 4.0) * minf(1.0, (1.0 - u) * d * 2.8)
	return SyntheAmbiance.normaliser(s, 0.7)


# ═══════════ Véhicules et travaux au loin ═══════════

## Véhicule qui passe : roulement dont les aigus viennent avec l'approche, moteur, effet Doppler ; v (m/s), d0 (distance au plus près).
func _passage(v: float, d0: float, moteur: float, part: float, lourd := false) -> PackedFloat32Array:
	var demi := minf(4.5, 75.0 / v)
	var s := _rose(demi * 2.0)
	var bas := Filtre.new("bas", 500.0, 0.6)
	var sourd := Filtre.new("bas", 260.0 if lourd else 420.0, 1.0)
	var ph := 0.0
	var amp := 0.0
	var ton := moteur
	for i in s.size():
		var tau := float(i) / FREQ - demi
		if i % 128 == 0:
			var x := v * tau
			var d := sqrt(d0 * d0 + x * x)
			var proche := 12.0 / (d + 12.0)
			bas.regler("bas", 350.0 + 5200.0 * proche * proche, 0.6)
			amp = pow(proche, 1.6)
			ton = moteur * 343.0 / (343.0 + v * x / d)
		ph = fmod(ph + ton / FREQ, 1.0)
		var bord := minf(1.0, minf(tau + demi, demi - tau) * 1.2)
		s[i] = (bas.passer(s[i]) * (1.4 if lourd else 1.0) + sourd.passer(2.0 * ph - 1.0) * part * 3.0) * amp * bord * bord
	return SyntheAmbiance.normaliser(s, 0.8)


func voiture_rapide() -> PackedFloat32Array:
	return _passage(_entre(30.0, 37.0), _entre(14.0, 60.0), _entre(90.0, 130.0), 0.035)


func camion() -> PackedFloat32Array:
	return _passage(_entre(23.0, 26.0), _entre(14.0, 50.0), _entre(42.0, 55.0), 0.12, true)


func voiture_route() -> PackedFloat32Array:
	return _passage(_entre(18.0, 24.0), _entre(10.0, 50.0), _entre(80.0, 120.0), 0.04)


## Tracteur au loin : diesel lent qui traverse le paysage.
func tracteur() -> PackedFloat32Array:
	var d := _entre(12.0, 16.0)
	var s := _vide(d)
	var bas := Filtre.new("bas", 260.0, 1.2)
	var f := _entre(36.0, 44.0)
	var ecart := _derive(s.size(), 3.0)
	var ph := 0.0
	for i in s.size():
		var u := float(i) / s.size()
		ph = fmod(ph + f * (0.93 + 0.14 * ecart[i]) / FREQ, 2.0)
		s[i] = bas.passer(1.0 if fmod(ph, 1.0) < 0.5 else -1.0) * (0.65 + 0.35 * sin(PI * ph)) * pow(sin(PI * u), 1.5)
	return SyntheAmbiance.normaliser(s, 0.7)


## Tondeuse d'un voisin, qui va et vient.
func tondeuse() -> PackedFloat32Array:
	var d := _entre(13.0, 17.0)
	var s := _vide(d)
	var bande := Filtre.new("bande", 520.0, 0.9)
	var f := _entre(50.0, 58.0)
	var force := _derive(s.size(), 1.1)
	var loin := _derive(s.size(), 4.0)
	var ph := 0.0
	for i in s.size():
		var t := float(i) / FREQ
		ph = fmod(ph + f * minf(1.0, 0.5 + t * 0.5) * (0.92 + 0.1 * force[i]) / FREQ, 1.0)
		s[i] = bande.passer(2.0 * ph - 1.0) * (0.35 + 0.65 * loin[i]) * minf(1.0, t / 1.5) * minf(1.0, (d - t) / 1.5)
	return SyntheAmbiance.normaliser(s, 0.7)


## Choc métallique : modes inharmoniques qui s'éteignent chacun à sa vitesse, écho de hangar.
func metal() -> PackedFloat32Array:
	var d := _entre(0.6, 1.6)
	var f := _entre(280.0, 900.0)
	var s := _vide(d + 0.4)
	for q: Array in [[1.0, 1.0, 1.0], [2.76, 0.6, 0.7], [5.4, 0.35, 0.45], [8.93, 0.2, 0.3]]:
		var g := f * float(q[0]) * _entre(0.98, 1.02)
		for i in s.size():
			var t := float(i) / FREQ
			s[i] += sin(TAU * g * t) * float(q[1]) * minf(1.0, t * 500.0) * exp(-t / (d * float(q[2]) * 0.25))
	for i in range(int(0.11 * FREQ), s.size()):
		s[i] += 0.3 * s[i - int(0.11 * FREQ)]
	return SyntheAmbiance.normaliser(s, 0.7)


## Presse du port : coups sourds réguliers.
func presse() -> PackedFloat32Array:
	var coups := 3 + int(_entre(0, 3))
	var periode := _entre(1.8, 2.6)
	var s := _vide(coups * periode + 0.5)
	var bas := Filtre.new("bas", 500.0, 0.8)
	for k in coups:
		var d := int(k * periode * FREQ)
		var ph := 0.0
		for i in int(0.5 * FREQ):
			var t := float(i) / FREQ
			ph += TAU * lerpf(70.0, 38.0, minf(1.0, t * 4.0)) / FREQ
			s[d + i] = sin(ph) * minf(1.0, t * 500.0) * exp(-t / 0.12) + bas.passer(_alea()) * 0.8 * exp(-t / 0.06)
	return SyntheAmbiance.normaliser(s, 0.8)


func portiere() -> PackedFloat32Array:
	var s := _vide(0.5)
	var bas := Filtre.new("bas", 1100.0, 0.7)
	var ph := 0.0
	for i in s.size():
		var t := float(i) / FREQ
		ph += TAU * lerpf(95.0, 45.0, minf(1.0, t / 0.15)) / FREQ
		s[i] = (sin(ph) * 0.9 * exp(-t / 0.05) + bas.passer(_alea()) * (0.8 * exp(-t / 0.025) + (0.3 * exp(-(t - 0.06) / 0.01) if t > 0.06 else 0.0))) * minf(1.0, t * 500.0)
	return SyntheAmbiance.normaliser(s, 0.7)


# ═══════════ Voix ═══════════

## Radio de police : souffle d'ouverture, voix nasillarde saturée, souffle de fin.
func radio_police() -> PackedFloat32Array:
	var d := _entre(1.2, 3.0)
	var s := _vide(d + 0.7)
	var fin := _phrase(s, int(0.15 * FREQ), d, _entre(110.0, 150.0), 0.9)
	for q: Array in [[0, 0.35], [fin + int(0.05 * FREQ), 0.3]]:
		for i in mini(int(0.11 * FREQ), s.size() - int(q[0])):
			s[int(q[0]) + i] += _alea() * float(q[1])
	var bande := Filtre.new("bande", 1400.0, 1.1)
	for i in s.size():
		s[i] = tanh(bande.passer(s[i]) * 3.0) * minf(1.0, i / 60.0)
	return SyntheAmbiance.normaliser(s, 0.6)


func _conversation(coupure: float, echo: float) -> PackedFloat32Array:
	var s := _vide(6.5)
	var fa := _entre(100.0, 140.0) if _alea() < 0.0 else _entre(180.0, 235.0)
	var fb := _entre(100.0, 140.0) if _alea() < 0.0 else _entre(180.0, 235.0)
	var i := 0
	for k in 1 + int(_entre(0, 3)):
		if i > 4.0 * FREQ:
			break
		i = _phrase(s, i, _entre(0.9, 2.2), fa if k % 2 == 0 else fb, 0.5) + int(_entre(0.15, 0.5) * FREQ)
	s.resize(mini(s.size(), i + FREQ / 2))
	var bas := Filtre.new("bas", coupure, 0.7)
	for j in s.size():
		s[j] = bas.passer(s[j])
	var retard := int(0.083 * FREQ)
	for j in range(retard, s.size()):
		s[j] += echo * s[j - retard]
	return SyntheAmbiance.normaliser(s, 0.6)


## Conversation dans un hall qui résonne.
func voix_hall() -> PackedFloat32Array:
	return _conversation(2600.0, 0.35)


## Voisin derrière le mur : on n'entend que le grave.
func voisin() -> PackedFloat32Array:
	return _conversation(380.0, 0.1)


## Passant qui traverse : talon puis pointe ; `clair` : sur du carrelage.
func _passant(clair: bool) -> PackedFloat32Array:
	var nb := 7 + int(_entre(0, 6))
	var periode := _entre(0.48, 0.58)
	var s := _vide(nb * periode + 0.3)
	var bande := Filtre.new("bande", _entre(2800.0, 3800.0) if clair else _entre(1400.0, 2300.0), 1.6 if clair else 0.9)
	for k in nb:
		var d := int((k * periode + _entre(0.0, 0.03)) * FREQ)
		var niv := (0.25 + 0.75 * sin(PI * k / (nb - 1.0))) * _entre(0.7, 1.0)
		for i in int(0.12 * FREQ):
			var t := float(i) / FREQ
			var e := exp(-t / (0.012 if clair else 0.018)) + (0.4 * exp(-(t - 0.035) / 0.02) if t > 0.035 else 0.0)
			s[d + i] += bande.passer(_alea()) * niv * e * minf(1.0, t * 500.0)
	return SyntheAmbiance.normaliser(s, 0.6)


func pas() -> PackedFloat32Array:
	return _passant(false)


func pas_carrelage() -> PackedFloat32Array:
	return _passant(true)


# ═══════════ Circulation et pas du joueur ═══════════

## Boucle d'un véhicule qui roule à 43 km/h, d'assez près : moteur (un nombre entier de tours dans la boucle) et pneus. SonsTrafic en change la hauteur.
func moteur_trafic(genre: String) -> PackedFloat32Array:
	var d := 4.0
	var f: float = {"voiture": 72.0, "diesel": 58.0, "lourd": 36.0}[genre]
	var n := int(d * FREQ)
	var s := _rose(d + 0.4)
	var pneus := Filtre.new("bande", 520.0 if genre == "lourd" else 750.0, 0.6)
	var sourd := Filtre.new("bas", {"voiture": 430.0, "diesel": 380.0, "lourd": 300.0}[genre], 0.9)
	var claque := Filtre.new("bande", 1700.0, 1.2)
	var part: float = {"voiture": 0.16, "diesel": 0.2, "lourd": 0.36}[genre]
	for i in s.size():
		var t := float(i) / FREQ
		var ph := fmod(t * f, 1.0)
		var tour := 2.0 * PI * t / d
		var x := 2.0 * ph - 1.0 + 0.7 * (4.0 * absf(fmod(t * f * 0.5, 1.0) - 0.5) - 1.0)
		var respire := 1.0 + 0.12 * sin(tour * 3.0) + 0.08 * sin(tour * 7.0 + 1.0)
		var injection := claque.passer(_alea()) * pow(1.0 - ph, 6.0) * (0.0 if genre == "voiture" else 0.35)
		s[i] = pneus.passer(s[i]) * 0.9 * (1.0 + 0.1 * sin(tour * 5.0)) + (sourd.passer(x) * respire + injection) * part
	# raccord : la fin se fond dans le début ; le moteur, lui, tombe juste
	var o := s.slice(0, n)
	for i in s.size() - n:
		var k := float(i) / (s.size() - n)
		o[i] = s[n + i] * (1.0 - k) + s[i] * k
	return _egaliser(o, 0.16)


## Un pas du joueur : « dur » (semelle sur la pierre), « herbe » (froissement), « atelier » (sol peint, un peu de résonance).
func pas_sur(sol: String) -> PackedFloat32Array:
	var s := _vide(0.32 if sol == "atelier" else 0.22)
	var talon := Filtre.new("bande", {"dur": _entre(900.0, 1300.0), "herbe": _entre(500.0, 800.0), "atelier": _entre(1100.0, 1500.0)}[sol], 0.8)
	var semelle := Filtre.new("bande", {"dur": 2600.0, "herbe": _entre(2600.0, 3600.0), "atelier": 2200.0}[sol], 0.7)
	var pointe := _entre(0.06, 0.085)
	var grave := _entre(75.0, 95.0)
	for i in s.size():
		var t := float(i) / FREQ
		var u := t - pointe
		var b := _alea()
		var x := 0.0
		if sol == "herbe":      # pas de choc : l'herbe se couche puis se relève
			x = talon.passer(b) * minf(1.0, t * 60.0) * exp(-t / 0.035) + semelle.passer(b) * 0.5 * (minf(1.0, t * 40.0) * exp(-t / 0.05) + (minf(1.0, u * 60.0) * exp(-u / 0.03) if u > 0.0 else 0.0)) * (0.6 + 0.4 * _alea())
		else:
			x = talon.passer(b) * minf(1.0, t * 700.0) * exp(-t / 0.014) + sin(TAU * grave * t) * 0.35 * minf(1.0, t * 300.0) * exp(-t / 0.02)
			if u > 0.0:
				x += semelle.passer(b) * 0.45 * minf(1.0, u * 200.0) * exp(-u / 0.022)
		s[i] = x * minf(1.0, (s.size() - i) / 400.0)
	if sol == "atelier":
		for i in range(int(0.045 * FREQ), s.size()):
			s[i] += 0.25 * s[i - int(0.045 * FREQ)]
	return SyntheAmbiance.normaliser(s, 0.7)
