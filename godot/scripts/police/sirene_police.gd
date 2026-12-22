class_name SirenePolice
extends Node3D
## Sirènes des deux voitures de police les plus proches, gyrophares allumés (js/62v : sirene) : dent de scie à deux tons
## (507 ± 72 Hz, 0,92 changement complet par seconde) filtrée, placée dans l'espace, effet Doppler. Le son est une boucle
## calculée une fois (AudioStreamWAV) : aucun calcul par image.

const FREQ := 22050

static var _boucles: Array[AudioStreamWAV] = []

var _voix: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	name = "Sirenes"
	for i in 2:
		var v := AudioStreamPlayer3D.new()
		v.unit_size = 14.0
		v.max_distance = 600.0
		v.max_db = 0.0
		v.volume_db = -80.0
		v.bus = &"AmbianceExterieur" if AudioServer.get_bus_index("AmbianceExterieur") >= 0 else &"Master"
		add_child(v)
		_voix.append(v)


static func boucle(i: int) -> AudioStreamWAV:
	if _boucles.is_empty():
		for k in 2:
			_boucles.append(_calculer(507.0 + k * 9.0, 0.92 + k * 0.07))
	return _boucles[i]


## Une période des deux tons, avec un nombre entier d'oscillations dans chaque moitié : la boucle ne claque pas.
static func _calculer(base: float, cadence: float) -> AudioStreamWAV:
	var moitie := roundi(FREQ / cadence * 0.5)
	var octets := PackedByteArray()
	octets.resize(moitie * 4)
	var k := 1.0 - exp(-TAU * 2300.0 / FREQ)
	var filtre := 0.0
	for tour in 2:                       # premier tour : le filtre prend son régime
		var o := 0
		for ton: float in [base + 72.0, base - 72.0]:
			var pas := roundf(ton * moitie / FREQ) / moitie
			for n in moitie:
				filtre += k * (fposmod(n * pas, 1.0) * 2.0 - 1.0 - filtre)
				octets.encode_s16(o, int(filtre * 22000.0))
				o += 2
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.data = octets
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = moitie * 2
	return w


## unites : toutes ; ecouteur : position de la caméra.
func suivre(unites: Array[UnitePolice], ecouteur: Vector3, dt: float) -> void:
	var actives := unites.filter(func(u: UnitePolice) -> bool: return u.lumieres and u.sirene)
	var ici := Vector2(ecouteur.x, ecouteur.z)
	actives.sort_custom(func(a: UnitePolice, b: UnitePolice) -> bool: return ici.distance_to(Vector2(a.x, a.z)) < ici.distance_to(Vector2(b.x, b.z)))
	for i in 2:
		var v := _voix[i]
		if i >= actives.size():
			v.volume_db = move_toward(v.volume_db, -80.0, 160.0 * dt)
			if v.volume_db <= -60.0 and v.playing:
				v.stop()
			continue
		var u: UnitePolice = actives[i]
		v.global_position = Vector3(u.x, u.hauteur + 1.6, u.z)
		var d := ici - Vector2(u.x, u.z)
		var approche := Vector2(sin(u.ry), cos(u.ry)).dot(d.normalized()) * u.v
		v.pitch_scale = clampf(343.0 / (343.0 - clampf(approche, -60.0, 60.0)), 0.85, 1.2)
		v.volume_db = -10.0
		if not v.playing:
			v.stream = boucle(i)
			v.play()


func _exit_tree() -> void:
	for v in _voix:
		v.stop()
