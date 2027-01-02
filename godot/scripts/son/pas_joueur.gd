class_name PasJoueur
extends AudioStreamPlayer
## Pas du joueur à pied, discrets : un à chaque creux du balancement de la tête, selon le sol (trottoir et chaussée, herbe, sol d'atelier). Six pas par sol,
## jamais deux fois le même de suite, chacun à une hauteur et une force un peu différentes. Au volant, dit à la voiture sur quoi elle roule.

const SOLS := ["dur", "herbe", "atelier"]
const PAR_SOL := 6
const VOLUME := {"dur": -17.0, "herbe": -20.0, "atelier": -16.0}

var jeu: Jeu
var dernier := ""                 ## dernier pas joué (essais)
var nombre := 0
var _rang := 0
var _au := 0
var _t := 0.0


func _init(j: Jeu) -> void:
	jeu = j
	name = "PasJoueur"
	max_polyphony = 2


func _exit_tree() -> void:
	stop()


func _process(delta: float) -> void:
	_t -= delta
	if jeu.voiture_conduite and _t <= 0.0:
		_t = 0.2
		jeu.voiture_conduite.son.sol = surface(jeu, jeu.voiture_conduite.global_position)
	var p := jeu.pieton
	if jeu.mode != "pieton" or p == null:
		return
	var v := Vector2(p._vitesse.x, p._vitesse.z).length()
	var pied := floori((p._balancement * 2.0 - PI * 1.5) / TAU)
	if pied == _au:
		return
	_au = pied
	if v < 0.6:
		return
	_rang = (_rang + 1 + randi() % (PAR_SOL - 1)) % PAR_SOL
	var s := sol(p.global_position)
	var flux := Ambiance.son("pas_%s_%d" % [s, _rang])
	if flux == null:
		return
	dernier = s
	nombre += 1
	stream = flux
	pitch_scale = randf_range(0.93, 1.07)
	volume_db = float(VOLUME[s]) + clampf((v - Pieton.MARCHE) * 1.3, -4.0, 4.0) + randf_range(-1.5, 1.0) + linear_to_db(maxf(0.01, jeu.ambiance.niveau))
	play()


## Ce qu'on a sous les pieds : « atelier » (garage, hall, pièce), « dur » (trottoir, chaussée, cour) ou « herbe ».
func sol(p: Vector3) -> String:
	if jeu.ambiance.interieur > 0.6:
		return "atelier"
	return "herbe" if surface(jeu, p) == "herbe" else "dur"


## « dur », « herbe » ou « gravier » (cours de la longère de Valcombe et du sud de la ville).
static func surface(jeu: Jeu, p: Vector3) -> String:
	if PlacesValcombe.COUR.has_point(Vector2(p.x, p.z)) or BordsHabites.COUR.has_point(Vector2(p.x, p.z)):
		return "gravier"
	if jeu.ville and jeu.ville.hauteur_sol(p.x, p.z) > 0.03:
		return "dur"
	var q := Vector2(p.x, p.z)
	if maxf(absf(p.x), absf(p.z)) < 300.0:
		for a: float in Circulation.RX:
			if absf(p.x - a) < 10.0:
				return "dur"
		for a: float in Circulation.RZ:
			if absf(p.z - a) < 10.0:
				return "dur"
		for z in Monde.zones():
			if Monde.emprise(z).grow(9.0).has_point(q):
				return "dur"
		return "herbe"
	if Regions.instance:
		for r in Regions.instance.paves:
			if r.has_point(q):
				return "dur"
		if not Regions.instance.reseau.plus_proche(p.x, p.z, 1.5).is_empty():
			return "dur"
	return "herbe"
