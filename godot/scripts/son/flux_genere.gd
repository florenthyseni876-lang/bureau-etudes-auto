class_name FluxGenere
extends RefCounted
## Générateurs des sons calculés en direct (moteur, bruitages, klaxon de la ville) : UN par réglage, partagé, jamais libéré.
## Dans Godot 4.7, la lecture garde un pointeur brut vers son AudioStreamGenerator. Si celui-ci est libéré avec sa voiture
## ou sa partie pendant que le fil audio finit la lecture, ce fil lit une fréquence absurde et boucle sans fin : plus de
## son, et un jeu qui ne se ferme plus. Ne jamais créer d'AudioStreamGenerator ailleurs. (Chaque lecteur garde sa propre
## lecture et son propre tampon : partager le générateur ne mélange pas les sons.)

static var _flux := {}     ## "fréquence/durée" → AudioStreamGenerator


## Générateur de fréquence `freq` (Hz) et de tampon `duree` (s).
static func obtenir(freq: float, duree: float) -> AudioStreamGenerator:
	var cle := "%.0f/%.3f" % [freq, duree]
	if not _flux.has(cle):
		var g := AudioStreamGenerator.new()
		g.mix_rate = freq
		g.buffer_length = duree
		g.reference()   # une référence jamais rendue : il survit même à la libération des scripts, à la fermeture
		_flux[cle] = g
	return _flux[cle]
