class_name Habitues
extends RefCounted
## Gens assis aux terrasses et sur les bancs, voyageurs qui attendent aux abribus. Ils ont le
## même maillage et le même habillage que les passants et sont dessinés avec eux (FouleAffichee) ; ils existent aussi dans les
## régions, loin de la foule de la ville.
## Quand un bus s'arrête, ceux de l'abri se lèvent, montent par la porte du milieu et s'en vont avec lui (`bord` : leur bus).
## Une place est prise ou libre selon l'heure ; personne n'apparaît ni ne disparaît sous les yeux du joueur.

const NOMBRE := 24
const RAYON := 75.0
const LOIN := 48.0              ## au-delà, une arrivée ou un départ ne se remarque pas
## genre de lieu → [ouverture, fermeture, part des places prises]
const HEURES := {"terrasse": [8.0, 22.5, 0.62], "banc": [8.5, 20.0, 0.5], "abribus": [6.0, 23.0, 0.7],
	"promenade": [8.5, 20.0, 0.55], "artisan": [7.8, 17.8, 0.8], "recreation": [0.0, 24.0, 0.85], "voisin": [0.0, 24.0, 0.8]}
## Genres présents à certaines heures seulement : la récréation, et les voisins du studio qui partent, déjeunent et rentrent.
const PLAGES := {
	"recreation": [Vector2(8.2, 8.6), Vector2(10.0, 10.5), Vector2(12.0, 13.6), Vector2(15.3, 15.8)],
	"voisin": [Vector2(6.7, 9.3), Vector2(12.0, 13.5), Vector2(17.0, 20.5)],
}
const VIFS: Array[int] = [0, 1, 3, 4, 5, 7, 9]          ## hauts aux couleurs franches (Circulation.HAUTS) : jamais deux côte à côte
const PAS := 1.25               ## m/s, de l'abri à l'allée du bus
const PORTE := -0.175           ## vantail arrière de la porte du milieu (CorpsBus.PORTES), et places debout dans l'allée, du fond vers la porte
const ALLEE := [-2.8, -2.2, -1.6, -1.05, -0.55]
const PLANCHER := 0.39
enum Pose { DEBOUT = 0, DISCUTE = 1, ASSIS = 2, ASSIS_PARLE = 3 }

var circ: Circulation
var gens: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _pris := {}                 ## identifiant de la place → personne
var _partis := {}               ## identifiant de la place → [fois où l'on y est monté dans un bus, heure (Circulation.temps) où quelqu'un revient]
var tampon := PackedFloat32Array()
var _premier := true            ## début de partie ou joueur déplacé d'un coup : on peuple tout de suite, même en vue
var _avant := Vector3.INF


func _init(c: Circulation) -> void:
	circ = c
	tampon.resize(NOMBRE * Circulation.PAS_TAMPON)
	for k in NOMBRE:
		gens.append({"i": k, "on": false, "place": {}, "x": 0.0, "z": 0.0, "ph": 0.0, "amp": 0.0, "bord": {}, "route": []})


func vider() -> void:
	for p in gens:
		_partir(p)
	_premier = true


func assis() -> int:
	return _pris.size()


## Appelé avec la réconciliation de la circulation (trois fois par seconde).
func reconcilier(places: Array[Dictionary], heure: float) -> void:
	var j := circ._joueur
	if _avant.distance_to(j) > 40.0:
		_premier = true
	_avant = j
	for p in gens:
		if p.on and not p.route.is_empty():           # monté dans un bus : il y reste tant qu'on peut le voir
			if p.bord.is_empty() or _premier or not p.bord.a_l_arret and _discret(p.x, p.z):
				_partir(p)
		elif p.on:
			var d := Vector2(p.x - j.x, p.z - j.z).length()
			if d > RAYON + 8.0 or (not occupee(p.place, heure) and (_premier or _discret(p.x, p.z))):
				_partir(p)
	var proches: Array = []
	for place in places:
		if _pris.has(place.id) or _partis.has(place.id) and circ.temps < float(_partis[place.id][1]) and not _premier:
			continue
		var q: Vector3 = place.pos
		var d := Vector2(q.x - j.x, q.z - j.z).length()
		if d < RAYON and occupee(place, heure) and (_premier or _discret(q.x, q.z)):
			proches.append([d, place])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in proches:
		var libre := _place_pour(float(e[0]))
		if libre.is_empty():
			break
		_installer(libre, e[1])
	_premier = false


## Décidé par la place, le jour et l'heure (à deux heures près) : le même endroit retrouve les mêmes gens.
func occupee(place: Dictionary, heure: float) -> bool:
	var h: Array = HEURES[place.genre]
	if heure < h[0] or heure > h[1]:
		return false
	if PLAGES.has(place.genre) and not (PLAGES[place.genre] as Array).any(func(r: Vector2) -> bool: return heure >= r.x and heure <= r.y):
		return false
	return float(absi(hash([place.id, Partie.jour, int(heure / 2.0)])) % 1000) / 1000.0 < float(h[2])


func _discret(x: float, z: float) -> bool:
	return not circ._visible(x, z, 0.42) or Vector2(x - circ._cam_pos.x, z - circ._cam_pos.z).length() > LOIN


## Quelqu'un de libre, ou la personne la plus lointaine si elle est hors de vue et bien plus loin que la place demandée.
func _place_pour(d: float) -> Dictionary:
	var pire := {}
	var dmax := d + 15.0
	for p in gens:
		if not p.on:
			return p
		var dp := Vector2(p.x - circ._joueur.x, p.z - circ._joueur.z).length()
		if dp > dmax and _discret(p.x, p.z):
			dmax = dp
			pire = p
	if not pire.is_empty():
		_partir(pire)
	return pire


func _installer(p: Dictionary, place: Dictionary) -> void:
	# les tirages de la circulation ne doivent rien aux habitués (trajets reproductibles dans les tests)
	var rng := circ._rng
	circ._rng = _rng
	_rng.seed = hash([place.id, Partie.jour] + ([_partis[place.id][0]] if _partis.has(place.id) else []))      # un autre, si le premier est parti en bus
	circ._habiller(p, tampon)
	var ecolier: bool = place.genre == "recreation"
	while ecolier != (p.k < 0.85):             # des enfants dans la cour de l'école, jamais seuls ailleurs
		circ._habiller(p, tampon)
	if p.haut in VIFS and gens.any(func(o: Dictionary) -> bool: return o.on and o.haut in VIFS and Vector2(o.x - place.pos.x, o.z - place.pos.z).length() < 4.0):
		# un voisin proche porte déjà une couleur franche : un ton doux, et le reste de la tenue ne change pas
		p.haut = [2, 6, 8, 10, 11, 12, 13][_rng.randi() % 7]
		var g: int = p.i * Circulation.PAS_TAMPON + 13
		tampon[g] = int(tampon[g]) / 16 * 16 + p.haut
	circ._rng = rng
	p.place = place
	p.route = []
	p.bord = {}
	p.amp = 0.0
	p.on = true
	p.x = place.pos.x
	p.z = place.pos.z
	p.ry = float(place.ry) + _rng.randf_range(-0.12, 0.12)
	p.ph = _rng.randf() * TAU
	var debout: bool = float(place.assise) <= 0.0
	p.pose = (Pose.DEBOUT if place.genre == "abribus" else Pose.DISCUTE) if debout else (Pose.ASSIS_PARLE if place.genre == "terrasse" and _rng.randf() < 0.6 else Pose.ASSIS)
	# assis : la hanche (0,93 m debout) descend un peu au-dessus de l'assise
	p.y = float(place.pos.y) + (0.0 if debout else float(place.assise) + 0.1 - 0.93 * p.k)
	_pris[place.id] = p


func _partir(p: Dictionary) -> void:
	if p.on and is_same(_pris.get(p.place.id), p):
		_pris.erase(p.place.id)
	p.on = false
	p.route = []
	p.bord = {}
	for q in 12:
		tampon[p.i * Circulation.PAS_TAMPON + q] = 0.0


## Les voyageurs d'un arrêt où un bus vient de se ranger : les plus près de la porte d'abord, un toutes les neuf dixièmes de seconde.
func _faire_monter() -> void:
	for b in circ.bus.bus:
		if not b.a_l_arret:
			b.erase("montee")
			continue
		if b.has("montee"):
			continue
		b.montee = true
		var file: Array = []
		for p in gens:
			if p.on and p.route.is_empty() and p.place.genre == "abribus":
				var l := _dans_le_bus(b, p)
				if l.x < -CorpsBus.W * 0.5 and l.x > -6.0 and absf(l.y - PORTE) < 5.0:
					file.append([l.distance_to(Vector2(-CorpsBus.W * 0.5, PORTE)), p, l])
		file.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for k in mini(file.size(), ALLEE.size()):
			var p: Dictionary = file[k][1]
			p.bord = b
			_partis[p.place.id] = [int(_partis.get(p.place.id, [0])[0]) + 1, circ.temps + 45.0 + k * 20.0]
			p.local = file[k][2]
			p.route = [Vector2(-1.8, PORTE), Vector2(0.0, PORTE), Vector2(0.0, ALLEE[k])]
			p.rang = 0
			p.attend = 0.5 + k * 0.9


## Place d'une personne dans le repère du bus : x vers sa gauche, y vers l'avant.
func _dans_le_bus(b: Dictionary, p: Dictionary) -> Vector2:
	var q := Vector2(p.x - b.x, p.z - b.z)
	return Vector2(q.dot(Vector2(cos(b.ry), -sin(b.ry))), q.dot(Vector2(sin(b.ry), cos(b.ry))))


func _monter(p: Dictionary, dt: float) -> void:
	var b: Dictionary = p.bord
	if b.is_empty():
		return
	p.amp = 0.0
	p.attend -= dt
	var vers := Vector2(0, 1)
	if p.attend <= 0.0 and p.rang < p.route.size():
		var but: Vector2 = p.route[p.rang]
		vers = but - p.local
		p.local = (p.local as Vector2).move_toward(but, PAS * dt)
		p.ph += PAS * dt * 4.2
		p.amp = 0.46
		p.pose = Pose.DEBOUT
		if p.local == but:
			p.rang += 1
	if p.local.x < -0.9:
		b.t = maxf(b.t, 0.6)               # on ne ferme pas la porte sur lui
	if p.attend <= 0.0:
		var cap: float = b.ry + (atan2(vers.x, vers.y) if vers.length() > 0.01 else 0.0)
		p.ry = lerp_angle(p.ry, cap, minf(1.0, dt * 7.0)) if p.rang < p.route.size() else b.ry + lerp_angle(p.get("dedans", p.ry - b.ry), 0.0, minf(1.0, dt * 4.0))
		p.dedans = p.ry - b.ry
		var haut := smoothstep(-1.6, -1.2, p.local.x)
		p.y = lerpf(p.place.pos.y, PLANCHER, haut) - (1.0 - cos(sin(p.ph) * p.amp)) * 0.8 * p.k
	var c := cos(b.ry)
	var s := sin(b.ry)
	p.x = b.x + c * p.local.x + s * p.local.y
	p.z = b.z - s * p.local.x + c * p.local.y


## Place chaque personne dans le tampon, que Circulation donne à dessiner.
func ecrire(dt: float) -> void:
	_faire_monter()
	for p in gens:
		if not p.on:
			continue
		if not p.route.is_empty():
			_monter(p, dt)
		p.ph = fmod(p.ph + dt * 0.7, TAU)
		var o: int = p.i * Circulation.PAS_TAMPON
		var c: float = cos(p.ry) * p.k
		var s: float = sin(p.ry) * p.k
		tampon[o] = c
		tampon[o + 2] = s
		tampon[o + 3] = p.x
		tampon[o + 5] = p.k
		tampon[o + 7] = p.y
		tampon[o + 8] = -s
		tampon[o + 10] = c
		tampon[o + 11] = p.z
		tampon[o + 16] = p.ph
		tampon[o + 17] = p.amp
		tampon[o + 18] = p.pose
