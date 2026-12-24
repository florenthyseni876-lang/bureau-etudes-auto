class_name SonsLancementBE
extends SyntheAmbiance
## Sons du lancement d'un modèle et du journal (portage de js/23-sons-fx.js), calculés une fois dans un fil d'arrière-plan : roulement de
## tambour, moteur qui arrive, cymbale et fanfare quand le nom paraît, déclencheurs d'appareils photo, applaudissements ; papier froissé.

const DUREE := 5.3
const FLASHS := [2.4, 2.82, 3.27, 3.5, 3.9, 4.3]      ## s, déclencheurs (et éclairs à l'écran)
const NOM := 2.3                                     ## s, le nom paraît

var _s := PackedFloat32Array()


## Bruit filtré (passe-bande grossier entre deux coupures) avec une attaque et une retombée.
func _souffle(t: float, duree: float, bas: float, haut: float, gain: float, attaque := 0.004) -> void:
	var i0 := int(t * FREQ)
	var n := int(duree * FREQ)
	var a1 := 1.0 - exp(-TAU * haut / FREQ)
	var a2 := 1.0 - exp(-TAU * bas / FREQ)
	var x1 := 0.0
	var x2 := 0.0
	var chute := exp(-5.5 / n)
	var env := gain
	for i in mini(n, _s.size() - i0):
		var b := _alea()
		x1 += a1 * (b - x1)
		x2 += a2 * (x1 - x2)
		_s[i0 + i] += (x1 - x2) * env * minf(1.0, i / (attaque * FREQ))
		env *= chute


## Dent de scie adoucie, de f0 à f1 : cuivres et moteur.
func _scie(t: float, duree: float, f0: float, f1: float, gain: float, coupure: float, attaque := 0.04) -> void:
	var i0 := int(t * FREQ)
	var n := int(duree * FREQ)
	var a := 1.0 - exp(-TAU * coupure / FREQ)
	var ph := 0.0
	var x := 0.0
	for i in mini(n, _s.size() - i0):
		var k := float(i) / n
		ph += lerpf(f0, f1, minf(1.0, k * 1.8)) / FREQ
		x += a * ((ph - floorf(ph)) * 2.0 - 1.0 - x)
		_s[i0 + i] += x * gain * minf(1.0, i / (attaque * FREQ)) * minf(1.0, (1.0 - k) * 2.5)


func lancement() -> AudioStreamWAV:
	_s.resize(int(DUREE * FREQ))
	var t := 0.2
	while t < 2.25:
		_souffle(t, 0.06, 900.0, 2600.0, 0.10 + 0.5 * pow(t / 2.25, 2.0), 0.002)
		t += 0.045
	for k: float in [1.0, 1.5]:
		_scie(0.6, 2.2, 34.0 * k, 78.0 * k, 0.16, 420.0, 0.25)
	_souffle(NOM, 2.4, 5000.0, 10000.0, 0.5)
	_souffle(NOM, 0.25, 20.0, 160.0, 1.6)
	for x: Array in [[NOM, 0.16, 392.0], [2.48, 0.16, 392.0], [2.66, 1.9, 261.6], [2.66, 1.9, 329.6], [2.66, 1.9, 392.0], [2.66, 1.9, 523.3]]:
		_scie(x[0], x[1], x[2], x[2], 0.09, 2400.0)
	for f: float in FLASHS:
		_souffle(f, 0.03, 3500.0, 9000.0, 0.7, 0.001)
		_souffle(f + 0.045, 0.03, 1500.0, 3000.0, 0.5, 0.001)
	for i in 220:
		var q := 2.55 + _alea01() * 2.55
		_souffle(q, 0.03, 1000.0, 3200.0, 0.22 * minf(1.0, (q - 2.55) / 0.5) * minf(1.0, (5.25 - q) / 0.8) + 0.01, 0.001)
	return wav(normaliser(_s, 0.8))


func papier() -> AudioStreamWAV:
	_s = PackedFloat32Array()
	_s.resize(int(0.95 * FREQ))
	_souffle(0.0, 0.55, 500.0, 3800.0, 0.5, 0.08)
	for i in 26:
		_souffle(0.05 + _alea01() * 0.6, 0.05 + _alea01() * 0.06, 2000.0, 6000.0, 0.15 + _alea01() * 0.2, 0.003)
	_souffle(0.62, 0.2, 40.0, 400.0, 0.7, 0.003)
	return wav(normaliser(_s, 0.6))
