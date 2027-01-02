class_name SonsTrafic
extends Node3D
## Moteurs et pneus des voitures, camions et bus de la circulation (ville, police, régions) : trois lecteurs au plus, sur les plus proches de l'oreille.
## Chacun lit une boucle calculée d'avance (SyntheLieux.moteur_trafic) ; vitesse et effet de passage (Doppler) règlent sa hauteur. Rien n'est fabriqué dans
## l'image. Toujours plus discret que la voiture du joueur.

const VOIX := 3
const PORTEE := 55.0
const PAS := 0.15                ## s entre deux choix des plus proches
const AVANCE := 6.0              ## m : un véhicule qu'on entend déjà garde sa place, pour ne pas changer sans cesse
const FONDU := 5.0               ## par seconde : montée et descente d'un lecteur, jamais d'un coup
const VOLUMES := {"voiture": -6.0, "diesel": -6.0, "lourd": -4.0}

var jeu: Jeu
var _voix: Array[Dictionary] = []      ## {lecteur, v (véhicule ou null), dosage, genre, d (distance)}
var _t := 0.0
var _a_bord := 0.0


func _init(j: Jeu) -> void:
	jeu = j
	name = "SonsTrafic"


func _ready() -> void:
	for i in VOIX:
		var l := AudioStreamPlayer3D.new()
		l.unit_size = 6.0
		l.max_distance = PORTEE + 15.0
		l.max_db = -2.0
		l.volume_db = -80.0
		l.bus = &"AmbianceExterieur"
		add_child(l)
		_voix.append({"lecteur": l, "v": null, "dosage": 0.0, "genre": "", "d": INF})


func _exit_tree() -> void:
	for q in _voix:
		(q.lecteur as AudioStreamPlayer3D).stop()
		q.v = null


## Boucle qui convient à un véhicule : « lourd » (camion, bus), « diesel » ou « voiture ».
static func genre(v: Variant) -> String:
	if v is Dictionary:
		if v.get("lourd", false):
			return "lourd"
		var id: String = v.modele.id
		return "lourd" if float(v.modele.get("masse", 1300.0)) > 5000.0 else ("diesel" if hash(id) % 3 == 0 else "voiture")
	return "voiture"


## Véhicules en service à portée : [distance, véhicule], du plus proche au plus loin.
func proches(oreille: Vector2) -> Array:
	var l := []
	var c := jeu.get_node_or_null("Circulation") as Circulation
	var t := jeu.get_node_or_null("TraficRegions") as TraficRegions
	var po := jeu.get_node_or_null("Police") as Police
	for liste: Array in [c.voitures if c else [], c.bus.bus if c else [], t.voitures if t else [], po.unites if po else []]:
		for v: Variant in liste:
			if v is Dictionary and not v.get("on", true):
				continue
			var d := absf(v.x - oreille.x) + absf(v.z - oreille.y)
			if d > PORTEE * 1.5:
				continue
			d = Vector2(v.x, v.z).distance_to(oreille)
			if d < PORTEE:
				l.append([d - (AVANCE if _voix.any(func(q: Dictionary) -> bool: return is_same(q.v, v)) else 0.0), v])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return l


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or get_tree().paused:
		return
	var o := cam.global_position
	_t -= delta
	if _t <= 0.0:
		_t = PAS
		_choisir(Vector2(o.x, o.z))
	for q in _voix:
		_suivre(q, o, delta)


func _choisir(oreille: Vector2) -> void:
	var voulus: Array = proches(oreille).slice(0, VOIX).map(func(x: Array) -> Variant: return x[1])
	for q in _voix:
		q.garde = q.v != null and voulus.any(func(v: Variant) -> bool: return is_same(v, q.v))
	for v: Variant in voulus:
		if _voix.any(func(q: Dictionary) -> bool: return q.v != null and is_same(q.v, v)):
			continue
		for q in _voix:
			if q.v == null:
				var g := genre(v)
				var flux := Ambiance.son("trafic_" + g)
				if flux == null:
					return
				q.v = v
				q.genre = g
				q.garde = true
				q.d = -1.0
				(q.lecteur as AudioStreamPlayer3D).stream = flux
				break


func _suivre(q: Dictionary, o: Vector3, delta: float) -> void:
	var l: AudioStreamPlayer3D = q.lecteur
	if q.v == null:
		return
	var v: Variant = q.v
	if not q.garde or v is Dictionary and (v.is_empty() or not v.get("on", true)):      # parti, ou d'autres plus près : il s'éteint, puis rend sa place
		q.dosage = maxf(0.0, q.dosage - delta * FONDU)
		if q.dosage <= 0.0:
			l.stop()
			q.v = null
			return
	else:
		q.dosage = minf(1.0, q.dosage + delta * FONDU)
		var p := Vector3(v.x, 0.8, v.z)
		var d := p.distance_to(o)
		# effet de passage : vitesse à laquelle la distance diminue
		var approche := clampf((q.d - d) / maxf(delta, 0.001), -45.0, 45.0) if q.d >= 0.0 else 0.0
		q.d = d
		q.approche = lerpf(q.get("approche", 0.0), approche, minf(1.0, delta * 8.0))
		l.position = p
		var vit := absf(float(v.v))
		l.pitch_scale = clampf((0.62 + 0.38 * minf(1.6, vit / 12.0)) * 343.0 / (343.0 - q.approche), 0.5, 1.6)
		q.fort = 0.2 + 0.8 * minf(1.3, vit / 12.0)
	l.volume_db = float(VOLUMES[q.genre]) + linear_to_db(maxf(0.0001, q.dosage * float(q.get("fort", 0.3))))
	if not l.playing:
		l.play(randf() * 2.0)
