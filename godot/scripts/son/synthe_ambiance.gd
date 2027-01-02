class_name SyntheAmbiance
extends RefCounted
## Sons d'ambiance synthétisés en code (js/40x : aucun fichier son) : couches continues bouclées sans raccord audible
## (bruits colorés filtrés, bourdonnements, radio) et événements brefs (oiseaux, klaxon, voiture qui passe, chien,
## pigeon, chouette, compresseur, clé à chocs, cliquet, chute d'outil, presse, coups de marteau…).
## Tout est calculé une fois (dans un fil d'arrière-plan) puis joué par le moteur audio de Godot : le coût par image est nul.

const FREQ := 22050

var _graine := 1


func _init(graine: int = 1) -> void:
	_graine = maxi(1, graine)


func _alea() -> float:
	_graine = (_graine * 1103515245 + 12345) & 0x7fffffff
	return float(_graine) / 1073741824.0 - 1.0


func _alea01() -> float:
	return _alea() * 0.5 + 0.5


# ═══════════ Conversion ═══════════

## Échantillons (−1..1) → AudioStreamWAV 16 bits mono ; `boucle` : lecture en boucle sur toute la longueur.
static func wav(s: PackedFloat32Array, boucle: bool = false) -> AudioStreamWAV:
	var o := PackedByteArray()
	o.resize(s.size() * 2)
	for i in s.size():
		o.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.stereo = false
	w.data = o
	if boucle:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


## Raccord de boucle : la fin se fond dans le début sur `fondu` secondes (la boucle ne « claque » pas).
static func boucler(s: PackedFloat32Array, fondu: float = 0.6) -> PackedFloat32Array:
	var n := int(fondu * FREQ)
	var l := s.size() - n
	var o := s.slice(0, l)
	for i in n:
		var k := float(i) / n
		o[i] = s[l + i] * (1.0 - k) + s[i] * k
	return o


static func normaliser(s: PackedFloat32Array, crete: float = 0.9) -> PackedFloat32Array:
	var m := 0.0001
	for v in s:
		m = maxf(m, absf(v))
	var k := crete / m
	for i in s.size():
		s[i] *= k
	return s


# ═══════════ Couches continues ═══════════

## Rumeur de la ville : bruit brun grave, passages lents de voitures qui enflent et retombent.
func rumeur_ville(secondes: float = 9.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var brun := 0.0
	var bp := 0.0
	var passages: Array = []
	for k in 6:
		passages.append([_alea01() * secondes, 1.5 + _alea01() * 2.5, 0.4 + _alea01() * 0.6])
	for i in n:
		var t := float(i) / FREQ
		brun = clampf(brun + _alea() * 0.03, -1.0, 1.0) * 0.997
		bp += (_alea() - bp) * 0.12
		var env := 0.55
		for p: Array in passages:
			var d := absf(t - float(p[0]))
			env += float(p[2]) * maxf(0.0, 1.0 - d / float(p[1]))
		s[i] = brun * 0.8 * env + bp * 0.08 * env
	return normaliser(boucler(s), 0.7)


## Rumeur de nuit : plus grave et plus calme.
func rumeur_nuit(secondes: float = 9.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var brun := 0.0
	for i in n:
		brun = clampf(brun + _alea() * 0.015, -1.0, 1.0) * 0.998
		s[i] = brun
	return normaliser(boucler(s), 0.5)


## Grillons : stridulations par trains (≈ 4,5 kHz), deux individus décalés.
func grillons(secondes: float = 14.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	for g in 2:
		var f := 4300.0 + g * 380.0
		var rythme := 2.6 + g * 0.7
		var pause := 0.0              ## un grillon se tait par moments : la boucle ne bat pas comme une montre
		var voulu := 1.0
		var ph := 0.0
		for i in n:
			var t := float(i) / FREQ
			var train := fmod(t * rythme + g * 0.37, 1.0)
			var on := clampf(train * 40.0, 0.0, 1.0) * clampf((0.35 - train) * 40.0, 0.0, 1.0)      # ni attaque ni fin nettes : elles claquaient
			var pulse := 0.5 + 0.5 * sin(t * TAU * 38.0)
			ph += TAU * f / FREQ
			if i % 11025 == 0:
				voulu = 1.0 if _alea01() < 0.72 else 0.0
			pause = move_toward(pause, voulu, 1.0 / 5000.0)
			s[i] += sin(ph) * on * pulse * 0.25 * pause * (0.75 + 0.25 * sin(t * (0.9 + g * 0.4)))
	return normaliser(boucler(s), 0.5)


## Vent de la vitesse : bruit large, filtré, à grandes ondulations.
func vent(secondes: float = 8.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / FREQ
		lp += (_alea() - lp) * 0.08
		lp2 += (lp - lp2) * 0.3
		s[i] = (lp - lp2 * 0.5) * (0.7 + 0.3 * sin(t * 0.9) * sin(t * 0.37 + 1.0))
	return normaliser(boucler(s), 0.6)


## Fond de l'atelier : bourdonnement du secteur (50 Hz et harmoniques), grésillement des néons, air de la pièce.
func atelier(secondes: float = 9.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var air := 0.0
	for i in n:
		var t := float(i) / FREQ
		air += (_alea() - air) * 0.05
		var hum := sin(TAU * 50.0 * t) * 0.25 + sin(TAU * 100.0 * t) * 0.35 + sin(TAU * 150.0 * t) * 0.08
		var neon := sin(TAU * 120.0 * t) * 0.06 * (0.6 + 0.4 * sin(t * 0.7))
		s[i] = hum * 0.4 + neon + air * 0.9
	return normaliser(boucler(s), 0.5)


## Radio de l'atelier : petite mélodie de variété synthétisée (accords et basse), un peu étouffée.
func radio(secondes: float = 12.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var accords := [[261.6, 329.6, 392.0], [220.0, 261.6, 329.6], [174.6, 220.0, 261.6], [196.0, 246.9, 293.7]]
	var melodie := [523.3, 587.3, 659.3, 587.3, 523.3, 440.0, 493.9, 523.3, 659.3, 698.5, 659.3, 587.3, 523.3, 493.9, 440.0, 392.0]
	var lp := 0.0
	for i in n:
		var t := float(i) / FREQ
		var mesure := int(t / 1.5) % 4
		var a: Array = accords[mesure]
		var v := 0.0
		for f: float in a:
			v += sin(TAU * f * t) * 0.12
		var temps := fmod(t, 0.375)
		var note: float = melodie[int(t / 0.375) % melodie.size()]
		v += sin(TAU * note * t) * 0.2 * exp(-temps * 6.0)
		v += sin(TAU * float(a[0]) * 0.5 * t) * 0.18 * exp(-fmod(t, 0.75) * 4.0)
		v += _alea() * 0.03 * exp(-fmod(t, 0.375) * 30.0)   # charleston
		lp += (v - lp) * 0.35
		s[i] = lp
	return normaliser(boucler(s, 0.75), 0.6)


## Hall de concession : air calme et nappe douce.
func hall(secondes: float = 10.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var air := 0.0
	for i in n:
		var t := float(i) / FREQ
		air += (_alea() - air) * 0.03
		var nappe := (sin(TAU * 220.0 * t) + sin(TAU * 277.2 * t) * 0.7 + sin(TAU * 329.6 * t) * 0.6) * (0.5 + 0.5 * sin(t * TAU / secondes))
		s[i] = air * 0.6 + nappe * 0.05
	return normaliser(boucler(s), 0.45)


## Industrie : machines (bourdonnement grave modulé) et martèlement régulier d'une presse lointaine.
func industrie(secondes: float = 8.0) -> PackedFloat32Array:
	var n := int(secondes * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var brun := 0.0
	for i in n:
		var t := float(i) / FREQ
		brun = clampf(brun + _alea() * 0.03, -1.0, 1.0) * 0.996
		var machine := sin(TAU * 73.0 * t) * 0.3 * (0.8 + 0.2 * sin(t * 3.1))
		var coup := fmod(t, 1.6)
		var presse := sin(TAU * 55.0 * coup) * exp(-coup * 9.0) * 0.9
		s[i] = brun * 0.6 + machine + presse
	return normaliser(boucler(s), 0.7)


# ═══════════ Événements ═══════════

## Gazouillis d'oiseau : glissandos brefs répétés.
func oiseau() -> PackedFloat32Array:
	var notes := 2 + int(_alea01() * 4)
	var f0 := 2600.0 + _alea01() * 1800.0
	var s := PackedFloat32Array()
	var ph := 0.0
	for k in notes:
		var d := 0.06 + _alea01() * 0.08
		var m := int(d * FREQ)
		var monte := _alea() > 0.0
		for i in m:
			var u := float(i) / m
			var f := f0 * (1.0 + (0.35 * u if monte else -0.3 * u))
			ph += TAU * f / FREQ
			s.append(sin(ph) * sin(PI * u) * 0.6)
		for i in int((0.03 + _alea01() * 0.06) * FREQ):
			s.append(0.0)
	return s


func pigeon() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	for k in 3:
		var d := 0.22 if k < 2 else 0.4
		var m := int(d * FREQ)
		for i in m:
			var u := float(i) / m
			var f := 430.0 + 60.0 * sin(PI * u)
			s.append(sin(TAU * f * i / FREQ) * sin(PI * u) * (0.5 + 0.5 * sin(TAU * 18.0 * i / FREQ)) * 0.5)
		for i in int(0.08 * FREQ):
			s.append(0.0)
	return s


## Klaxon lointain : deux tons, enveloppe brève.
func klaxon() -> PackedFloat32Array:
	var d := 0.35 + _alea01() * 0.5
	var m := int(d * FREQ)
	var s := PackedFloat32Array()
	s.resize(m)
	var f1 := 400.0 + _alea01() * 80.0
	for i in m:
		var t := float(i) / FREQ
		var env := minf(1.0, t * 40.0) * minf(1.0, (d - t) * 30.0)
		var v := 0.0
		for h in 5:
			v += sin(TAU * f1 * (h + 1) * t) / (h + 1) + sin(TAU * f1 * 1.26 * (h + 1) * t) / (h + 1)
		s[i] = v * env * 0.2
	return s


## Voiture qui passe : souffle filtré qui enfle et retombe, ton du moteur qui descend (effet Doppler).
func passage() -> PackedFloat32Array:
	var d := 3.0
	var m := int(d * FREQ)
	var s := PackedFloat32Array()
	s.resize(m)
	var lp := 0.0
	var ph := 0.0
	var f0 := 90.0 + _alea01() * 50.0
	for i in m:
		var t := float(i) / FREQ
		var x := (t - d * 0.5) * 2.4
		var env := 1.0 / (1.0 + x * x)
		lp += (_alea() - lp) * (0.08 + 0.2 * env)
		var f := f0 * (1.12 if x < 0.0 else 0.88)
		ph += TAU * f / FREQ
		s[i] = (lp * 0.9 + sin(ph) * 0.25 + sin(ph * 2.0) * 0.1) * env
	return normaliser(s, 0.8)


func chien() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	for k in 1 + int(_alea01() * 3):
		var m := int(0.16 * FREQ)
		for i in m:
			var u := float(i) / m
			var f := 520.0 * (1.0 - 0.35 * u)
			var v := 0.0
			for h in 4:
				v += sin(TAU * f * (h + 1) * i / FREQ) / (h + 1)
			s.append((v * 0.5 + _alea() * 0.2) * exp(-u * 4.0) * minf(1.0, u * 30.0))
		for i in int(0.18 * FREQ):
			s.append(0.0)
	return normaliser(s, 0.7)


func chouette() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	for k in 2:
		var d := 0.25 if k == 0 else 0.7
		var m := int(d * FREQ)
		for i in m:
			var u := float(i) / m
			s.append(sin(TAU * (390.0 - 40.0 * u) * i / FREQ) * sin(PI * u) * 0.6)
		for i in int(0.25 * FREQ):
			s.append(0.0)
	return s


## Compresseur qui se met en route quelques secondes : moteur électrique, piston, air.
func compresseur() -> PackedFloat32Array:
	var d := 3.5
	var m := int(d * FREQ)
	var s := PackedFloat32Array()
	s.resize(m)
	var lp := 0.0
	for i in m:
		var t := float(i) / FREQ
		var env := minf(1.0, t * 3.0) * minf(1.0, (d - t) * 2.0)
		lp += (_alea() - lp) * 0.2
		var moteur := sin(TAU * 98.0 * t) * 0.4 + sin(TAU * 196.0 * t) * 0.25
		var piston := pow(maxf(0.0, sin(TAU * 24.0 * t)), 8.0) * 0.5
		s[i] = (moteur + piston + lp * 0.3) * env
	return normaliser(s, 0.8)


## Clé à chocs : rafale de chocs métalliques rapides.
func cle_a_chocs() -> PackedFloat32Array:
	var d := 0.6 + _alea01() * 0.8
	var m := int(d * FREQ)
	var s := PackedFloat32Array()
	s.resize(m)
	var cadence := 22.0 + _alea01() * 6.0
	for i in m:
		var t := float(i) / FREQ
		var c := fmod(t * cadence, 1.0)
		var choc := exp(-c * 25.0)
		s[i] = (sin(TAU * 1800.0 * t) * 0.3 + sin(TAU * 2900.0 * t) * 0.2 + _alea() * 0.5) * choc + sin(TAU * 140.0 * t) * 0.15
	return normaliser(s, 0.75)


func cliquet() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	for k in 4 + int(_alea01() * 6):
		var m := int(0.012 * FREQ)
		for i in m:
			s.append((_alea() * 0.6 + sin(TAU * 3200.0 * i / FREQ) * 0.4) * exp(-float(i) / m * 4.0))
		for i in int((0.06 + _alea01() * 0.04) * FREQ):
			s.append(0.0)
	return normaliser(s, 0.6)


## Outil qui tombe sur le béton : choc métallique et résonances inharmoniques.
func chute_outil() -> PackedFloat32Array:
	var d := 1.0
	var m := int(d * FREQ)
	var s := PackedFloat32Array()
	s.resize(m)
	var fs := [1210.0, 2730.0, 3880.0, 5320.0]
	for i in m:
		var t := float(i) / FREQ
		var v := _alea() * exp(-t * 60.0) * 0.6
		for k in fs.size():
			v += sin(TAU * fs[k] * t) * exp(-t * (6.0 + k * 3.0)) * 0.25
		var rebond := t - 0.18
		if rebond > 0.0:
			v += _alea() * exp(-rebond * 80.0) * 0.3
		s[i] = v
	return normaliser(s, 0.8)


func marteau() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	for k in 3 + int(_alea01() * 3):
		var m := int(0.25 * FREQ)
		for i in m:
			var t := float(i) / FREQ
			s.append((sin(TAU * 900.0 * t) * 0.4 + _alea() * 0.6) * exp(-t * 40.0))
		for i in int(0.35 * FREQ):
			s.append(0.0)
	return normaliser(s, 0.8)


## Murmure de passants : syllabes de voix étouffées.
func voix() -> PackedFloat32Array:
	var s := PackedFloat32Array()
	var lp := 0.0
	for k in 6 + int(_alea01() * 6):
		var d := 0.08 + _alea01() * 0.14
		var m := int(d * FREQ)
		var f := 140.0 + _alea01() * 110.0
		for i in m:
			var u := float(i) / m
			var v := sin(TAU * f * i / FREQ) + 0.5 * sin(TAU * f * 2.0 * i / FREQ) + _alea() * 0.4
			lp += (v - lp) * 0.2
			s.append(lp * sin(PI * u) * 0.5)
		for i in int((0.03 + _alea01() * 0.1) * FREQ):
			s.append(0.0)
	return normaliser(s, 0.6)


## Portes d'un autobus : souffle d'air comprimé, bref ; à la fermeture il retombe plus vite et finit sur le choc mou des joints.
func porte_bus(ferme: bool) -> PackedFloat32Array:
	var d := 0.75 if ferme else 0.6
	var m := int(d * FREQ)
	var s := PackedFloat32Array()
	s.resize(m)
	var lp := 0.0
	var grave := 0.0
	for i in m:
		var t := float(i) / FREQ
		var env := minf(1.0, t * 60.0) * exp(-t * (9.0 if ferme else 6.5)) * minf(1.0, (d - t) * 25.0)
		lp += (_alea() - lp) * (0.62 - 0.35 * t / d)
		grave += (lp - grave) * 0.13
		s[i] = (lp - grave) * env
		if ferme and t > 0.5:
			var c := t - 0.5
			s[i] += sin(TAU * 85.0 * c) * exp(-c * 32.0) * minf(1.0, c * 400.0) * 0.5
	return normaliser(s, 0.7)
