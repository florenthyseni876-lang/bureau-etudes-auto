class_name ManoeuvreAuto
extends Node
## Un collègue rentre une voiture au pas, de la cour à un poste de travail dans le garage, ou la ressort en marche arrière.
## ConducteurAuto poursuit des points avec la vraie physique : il ne tient pas dans un garage étroit. Ici l'essieu arrière suit
## exactement un trajet fait d'arcs et de droites (chemins de Dubins, rayon de braquage d'une vraie voiture), choisi pour ne rien toucher.
##
##   var tr := ManoeuvreAuto.trajet(jeu, v, zone, pos_cour, cap_cour, pos_poste, cap_poste) → morceaux, [] si rien ne passe
##   m.demarrer(jeu, v, tr, sortie) (sortie : le même trajet à l'envers) ; signal termine

signal termine

const PAS := 0.1                 ## écart entre deux poses du trajet (m)
const VITESSE := 2.2             ## m/s (8 km/h) ; un peu moins en marche arrière
const RAYONS := [5.2, 4.5, 3.9]
const ATTENTE := 20.0            ## quelqu'un reste devant : au-delà, la voiture est posée à l'arrivée

const PAR_IMAGE := 700           ## µs de recherche par image, pour vers_la_rue
static var pire_image := 0       ## µs, la plus longue part de cette recherche dans une image (essai « cour »)

var jeu: Jeu
var voiture: Voiture
var poses: Array = []
var arriere := false
var _morceaux: Array = []
var _s := 0.0
var _u := 0.0
var _attend := 0.0
var _essieu := 1.3


func _init() -> void:
	process_physics_priority = 20      # après la voiture, qui se croit garée


func demarrer(p_jeu: Jeu, v: Voiture, morceaux: Array, sortie := false) -> void:
	jeu = p_jeu
	voiture = v
	_essieu = v.physique.WB * 0.5
	_morceaux = morceaux.map(func(m: Array) -> Array: return [(m[0] as Array).duplicate(), int(m[1])])
	if sortie:
		_morceaux.reverse()
		for m: Array in _morceaux:
			(m[0] as Array).reverse()
			m[1] = -int(m[1])
	_suivant()


func _suivant() -> void:
	var m: Array = _morceaux.pop_front()
	poses = m[0]
	arriere = m[1] < 0
	_s = 0.0
	_u = 0.0


func _physics_process(delta: float) -> void:
	if poses.is_empty():
		return
	if not is_instance_valid(voiture):
		poses = []
		return
	var fin := (poses.size() - 1) * PAS
	var libre := not _quelqu_un_devant()
	_attend = 0.0 if libre else _attend + delta
	if _attend > ATTENTE:
		if _s < fin:
			ConducteurAuto.noter_pose("%s, quelqu'un devant depuis %d s" % [voiture.name, int(ATTENTE)])
		_s = fin
		_attend = ATTENTE
	var v_max := VITESSE * (0.8 if arriere else 1.0)
	var but := minf(v_max, sqrt(maxf(0.0, 1.6 * (fin - _s))) + 0.05) if libre else 0.0
	_u = move_toward(_u, but, delta * (1.2 if libre else 5.0))
	_s = minf(fin, _s + _u * delta)
	var i := mini(int(_s / PAS), poses.size() - 2)
	var f := clampf(_s / PAS - i, 0.0, 1.0)
	var a: Array = poses[i]
	var b: Array = poses[i + 1]
	var cap := lerp_angle(a[2], b[2], f)
	var courbure := wrapf(float(b[2]) - float(a[2]), -PI, PI) / PAS * (-1.0 if arriere else 1.0)
	_poser(Vector2(lerpf(a[0], b[0], f), lerpf(a[1], b[1], f)), cap)
	# roues qui tournent et braquent, moteur au ralenti
	var sens := -1.0 if arriere else 1.0
	voiture._angle_roues = fmod(voiture._angle_roues + sens * _u * delta / voiture.carrosserie.rayon_roue, TAU)
	voiture.carrosserie.animer(atan(courbure * voiture.physique.WB), voiture._angle_roues, 0.0, _u > but + 0.05, voiture.phares_allumes)
	voiture.son.actif = true
	voiture.son.rpm = 950.0 + _u * 350.0
	voiture.son.charge = 0.15
	voiture.son.vitesse = _u
	if _s >= fin and not _morceaux.is_empty():
		_suivant()
	elif _s >= fin:
		voiture.son.actif = false
		voiture.carrosserie.animer(0.0, voiture._angle_roues, 0.0, false, voiture.phares_allumes)
		poses = []
		termine.emit()


func _poser(essieu: Vector2, cap: float) -> void:
	var p := voiture.physique
	p.x = essieu.x + sin(cap) * _essieu
	p.z = essieu.y + cos(cap) * _essieu
	p.ry = cap
	voiture.position.x = p.x
	voiture.position.z = p.z
	voiture.rotation.y = cap


## Le joueur (à pied ou en voiture) est sur le passage : on le laisse passer.
func _quelqu_un_devant() -> bool:
	var qui := jeu.pieton.global_position if jeu.mode == "pieton" else jeu.voiture_conduite.global_position
	var d := voiture.global_transform.basis.inverse() * (qui - voiture.global_position)
	var long := voiture.carrosserie.L * 0.5
	var devant := -d.z if arriere else d.z
	return absf(d.x) < voiture.carrosserie.W * 0.5 + 0.45 and devant > 0.0 and devant < long + (1.6 if jeu.mode == "pieton" else 4.0)


# ═══════════ Trajets ═══════════

## Morceaux [poses de l'essieu arrière, sens (1 ou −1)] de la cour au poste. Garée au ras de la façade, la voiture recule parfois d'abord,
## puis s'écarte pour prendre une porte bien droite ; dedans, elle se remet droite plus ou moins tôt pour passer entre les ponts.
static func trajet(p_jeu: Jeu, v: Voiture, zone: String, pos_cour: Vector3, cap_cour: float, pos: Vector3, cap: float) -> Array:
	var r := Recherche.new(p_jeu, v, zone, pos_cour, cap_cour, pos, cap)
	while not r.avancer():
		pass
	return r.resultat


## La même recherche, étalée à raison de PAR_IMAGE par image (à attendre : `await`).
static func trajet_etale(p_jeu: Jeu, v: Voiture, zone: String, pos_cour: Vector3, cap_cour: float, pos: Vector3, cap: float) -> Array:
	var r := Recherche.new(p_jeu, v, zone, pos_cour, cap_cour, pos, cap)
	var depuis := Time.get_ticks_usec()
	while not r.avancer():
		pire_image = maxi(pire_image, Time.get_ticks_usec() - depuis)
		if Time.get_ticks_usec() - depuis > PAR_IMAGE:
			await p_jeu.get_tree().process_frame
			if not is_instance_valid(v) or not v.is_inside_tree():
				return []
			depuis = Time.get_ticks_usec()
	return r.resultat


## La recherche d'un trajet, une étape à la fois : d'un trait (trajet) ou étalée sur plusieurs images (vers_la_rue).
class Recherche:
	var resultat: Array = []
	var _jeu: Jeu
	var _v: Voiture
	var _g: Garage
	var _e := 0.0
	var _cap_cour := 0.0
	var _cap := 0.0
	var _depart: Array
	var _arrivee: Array
	var _but := Vector3.ZERO
	var _but_u := 0.0
	var _portes: Array = []
	var _dedans: Array = []
	var _dehors: Array = []
	var _fin: Array = []           ## de la porte au poste, une fois trouvé
	var _porte: Array = []

	func _init(p_jeu: Jeu, v: Voiture, zone: String, pos_cour: Vector3, cap_cour: float, pos: Vector3, cap: float) -> void:
		_g = Garage.de_zone(zone)
		if _g == null:
			return
		_jeu = p_jeu
		_v = v
		_cap_cour = cap_cour
		_cap = cap
		_e = v.physique.WB * 0.5
		_depart = [pos_cour.x - sin(cap_cour) * _e, pos_cour.z - cos(cap_cour) * _e, cap_cour]
		_arrivee = [pos.x - sin(cap) * _e, pos.z - cos(cap) * _e, cap]
		_but = _g.to_local(pos)
		_but_u = _but.x * _g.su
		for u: float in _g.portes_u:
			for v_porte: float in [-3.6, -2.6, -1.6]:
				var q := _g.W(u, v_porte)
				_portes.append([absf(_but_u - u) + absf(q.x - pos_cour.x) * 0.5 + absf(v_porte + 2.6), [q.x, q.z, _g.cap_pont()], u])
		_portes.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

	## Un essai de plus ; vrai quand c'est fini (trouvé, ou plus rien à essayer).
	func avancer() -> bool:
		if not _dehors.is_empty():
			return _essayer_dehors(_dehors.pop_front())
		if not _dedans.is_empty():
			_essayer_dedans(_dedans.pop_front())
			return false
		if _portes.is_empty():
			return true
		_porte = _portes.pop_front()
		for r: float in RAYONS:
			for dv: float in [0.0, 1.5, 3.0, 4.5, 6.0]:
				var milieu: Array = _arrivee
				if dv > 0.0:
					var m := _g.W(_but_u, _but.z - _e - dv)
					milieu = [m.x, m.z, _cap]
				var ch := ManoeuvreAuto.dubins(_porte[1], milieu, r)
				if not ch.is_empty() and ch[1] + dv < _but.z + absf(_but_u - float(_porte[2])) + 9.0:
					_dedans.append([ch[1] + dv, ch, r, dv, milieu])
		_dedans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		return false

	func _essayer_dedans(c: Array) -> void:
		var l := ManoeuvreAuto._echantillons(_porte[1], c[1], c[2])
		if c[3] > 0.0:
			l.append_array(ManoeuvreAuto._echantillons(c[4], [["S"], c[3], [c[3]]], c[2]))
		l.append(_arrivee)
		if not ManoeuvreAuto._passe(_jeu, _v, l, _e, 1.0):
			return
		_fin = l
		_dedans.clear()
		var loin := Vector2(float(_porte[1][0]) - float(_depart[0]), float(_porte[1][1]) - float(_depart[1])).length() + 9.0      # au-delà : une boucle inutile
		for recul: float in [0.0, 3.0, 6.0, 9.0, 12.0, 15.0, 18.0, 21.0]:
			var d := [float(_depart[0]) - sin(_cap_cour) * recul, float(_depart[1]) - cos(_cap_cour) * recul, _cap_cour]
			for r: float in RAYONS:
				var ch := ManoeuvreAuto.dubins(d, _porte[1], r)
				if not ch.is_empty() and ch[1] < maxf(34.0, loin):
					_dehors.append([ch[1] + recul * 1.5, ch, r, recul, d])
		_dehors.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])

	func _essayer_dehors(c: Array) -> bool:
		var l := ManoeuvreAuto._echantillons(c[4], c[1], c[2])
		var arriere_: Array = []
		if c[3] > 0.0:
			arriere_ = ManoeuvreAuto._echantillons(c[4], [["S"], c[3], [c[3]]], c[2])
			arriere_.append(_depart)
			arriere_.reverse()
		if not (arriere_.is_empty() or ManoeuvreAuto._passe(_jeu, _v, arriere_, _e, 0.0)) or not ManoeuvreAuto._passe(_jeu, _v, l, _e, 0.0):
			return false
		l.append_array(_fin)
		resultat = [[ManoeuvreAuto._regulier(l), 1]]
		if not arriere_.is_empty():
			resultat.push_front([ManoeuvreAuto._regulier(arriere_), -1])
		return true


## Le nez vers le garage, ou de travers dans la cour : elle ne peut pas partir droit devant elle.
static func mal_tournee(v: Voiture, g: GarageAtelier) -> bool:
	return not g.places.is_empty() and absf(wrapf(v.physique.ry - float(g.places[0][1]), -PI, PI)) >= 1.0


## Le client reprend sa voiture, le nez vers le garage (sur un pont, ou ressortie en marche arrière par le joueur) : il recule dans la cour en
## tournant, jusqu'à être dans le sens de la rue. Morceaux prêts à suivre, [] si rien ne passe. À attendre (`await`) : la recherche peut demander
## 200 ms, elle s'étale à raison de PAR_IMAGE par image (le client cherche ses clés).
static func vers_la_rue(p_jeu: Jeu, v: Voiture, g: GarageAtelier, zone: String) -> Array:
	var cap := float(g.places[0][1])
	var depuis := Time.get_ticks_usec()
	var e := v.physique.WB * 0.5
	var ici := Vector2(v.physique.x, v.physique.z)
	var a := [ici.x - sin(v.physique.ry) * e, ici.y - cos(v.physique.ry) * e, v.physique.ry]
	var place := Vector2(g.places[0][0].x, g.places[0][0].z)
	var t := Vector2(sin(cap), cos(cap))
	var rue := Vector2(t.y, -t.x)                   # de la file des places vers la route
	var s := (ici - place).dot(t)
	var l := []
	for arriere_de: float in [4.0, 6.0, 8.0, 10.0, 12.0, 15.0, 18.0]:
		for cote: float in [0.0, 1.2, 2.4, -1.5]:
			var p := place + t * (s - arriere_de) + rue * cote
			var b := [p.x - t.x * e, p.y - t.y * e, cap]
			for r: float in RAYONS:
				var ch := dubins(b, a, r)
				if not ch.is_empty() and ch[1] < 32.0:
					l.append([ch[1], ch, r, b])
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var attendues := p_jeu.voitures.filter(func(x: Voiture) -> bool: return is_instance_valid(x) and x != v and x.has_meta("destination") and not x.commande_externe.is_empty()).map(func(x: Voiture) -> Vector3: return x.get_meta("destination"))
	var bloquee := []                               # celle d'où il recule bien, mais derrière une voiture garée : s'il n'y a pas mieux
	for c: Array in l:
		pire_image = maxi(pire_image, Time.get_ticks_usec() - depuis)
		if Time.get_ticks_usec() - depuis > PAR_IMAGE:
			await p_jeu.get_tree().process_frame
			if not is_instance_valid(v) or not v.is_inside_tree():
				return []
			depuis = Time.get_ticks_usec()
		var poses_ := _echantillons(c[3], c[1], c[2])
		poses_.append(a)
		if not _passe(p_jeu, v, poses_, e, 1.0):
			continue
		var d: Array = c[3]
		# pas sur la place où un autre client arrive
		if attendues.any(func(q: Vector3) -> bool: return GarageAtelier._deborde(q, Vector3(float(d[0]) + t.x * e, 0, float(d[1]) + t.y * e), cap)):
			continue
		var vers: Vector3 = g.chemin_depart.call(Vector3(float(d[0]) + t.x * e, 0, float(d[1]) + t.y * e))[1]
		var suite := dubins(d, [vers.x - t.x * e, vers.z - t.y * e, cap], c[2])
		poses_.reverse()
		# au volant, il ne prend pas ses virages si court : il lui faut aussi 5 m libres droit devant
		if not suite.is_empty() and suite[1] < 30.0 and _passe(p_jeu, v, _echantillons(d, [["S"], 5.0, [5.0]], c[2]), e, 0.0) and _passe(p_jeu, v, _echantillons(d, suite, c[2]), e, 0.0):
			return [[_regulier(poses_), -1]]
		if bloquee.is_empty():
			bloquee = [[_regulier(poses_), -1]]
	if not bloquee.is_empty():
		return bloquee
	for i in g.places.size():                       # pas la place de tourner : il recule jusqu'à une place libre, et de là s'en va. Le trajet d'une place au pont, à l'envers
		if not _passe(p_jeu, v, [[g.places[i][0].x, g.places[i][0].z, float(g.places[i][1])]], 0.0, 0.0):
			continue
		await p_jeu.get_tree().process_frame
		if not is_instance_valid(v) or not v.is_inside_tree():
			return []
		var tr: Array = await trajet_etale(p_jeu, v, zone, g.places[i][0], g.places[i][1], Vector3(ici.x, 0, ici.y), v.physique.ry)
		if not is_instance_valid(v):
			return []
		if not tr.is_empty():
			tr.reverse()
			for m: Array in tr:
				(m[0] as Array).reverse()
				m[1] = -int(m[1])
			return tr
	return []


static func longueur(morceaux: Array) -> float:
	return morceaux.reduce(func(t: float, m: Array) -> float: return t + ((m[0] as Array).size() - 1) * PAS, 0.0)


## Chemin de Dubins : [types, longueur, longueurs de chaque morceau], ou []. Cap : 0 vers +z, π/2 vers +x ; « G » tourne vers les caps
## croissants, « D » vers les caps décroissants.
static func dubins(a: Array, b: Array, r: float) -> Array:
	var dx := (float(b[0]) - float(a[0])) / r
	var dy := (float(b[1]) - float(a[1])) / r
	# repère mathématique : axe x = +z du jeu, axe y = +x du jeu ; les angles tournent alors dans le même sens que le cap
	var X := dy
	var Y := dx
	var d := sqrt(X * X + Y * Y)
	var th := atan2(Y, X)
	var al := fposmod(float(a[2]) - th, TAU)
	var be := fposmod(float(b[2]) - th, TAU)
	var sa := sin(al)
	var sb := sin(be)
	var ca := cos(al)
	var cb := cos(be)
	var cab := cos(al - be)
	var l := []
	var p2 := 2.0 + d * d - 2.0 * cab + 2.0 * d * (sa - sb)
	if p2 >= 0.0:
		var t := atan2(cb - ca, d + sa - sb)
		l.append([["G", "S", "G"], fposmod(-al + t, TAU), sqrt(p2), fposmod(be - t, TAU)])
	p2 = 2.0 + d * d - 2.0 * cab + 2.0 * d * (sb - sa)
	if p2 >= 0.0:
		var t := atan2(ca - cb, d - sa + sb)
		l.append([["D", "S", "D"], fposmod(al - t, TAU), sqrt(p2), fposmod(-be + t, TAU)])
	p2 = -2.0 + d * d + 2.0 * cab + 2.0 * d * (sa + sb)
	if p2 >= 0.0:
		var p := sqrt(p2)
		var t := atan2(-ca - cb, d + sa + sb) - atan2(-2.0, p)
		l.append([["G", "S", "D"], fposmod(-al + t, TAU), p, fposmod(-be + t, TAU)])
	p2 = -2.0 + d * d + 2.0 * cab - 2.0 * d * (sa + sb)
	if p2 >= 0.0:
		var p := sqrt(p2)
		var t := atan2(ca + cb, d - sa - sb) - atan2(2.0, p)
		l.append([["D", "S", "G"], fposmod(al - t, TAU), p, fposmod(be - t, TAU)])
	var mieux := []
	for c: Array in l:
		var m := [_net(c[1]) * r, float(c[2]) * r, _net(c[3]) * r]
		var total: float = m[0] + m[1] + m[2]
		if mieux.is_empty() or total < float(mieux[1]):
			mieux = [c[0], total, m]
	return mieux


## Un tour presque complet n'est qu'une erreur d'arrondi.
static func _net(angle: float) -> float:
	return 0.0 if angle > TAU - 1e-4 else angle


static func _echantillons(depart: Array, ch: Array, r: float) -> Array:
	var l := []
	var x: float = depart[0]
	var z: float = depart[1]
	var c: float = depart[2]
	for k in (ch[0] as Array).size():
		var reste: float = ch[2][k]
		while reste > 1e-6:
			l.append([x, z, c])
			var ds := minf(PAS, reste)
			var dc: float = {"G": 1.0, "D": -1.0, "S": 0.0}[ch[0][k]] * ds / r
			x += sin(c + dc * 0.5) * ds
			z += cos(c + dc * 0.5) * ds
			c += dc
			reste -= ds
	return l


## Poses espacées régulièrement de PAS.
static func _regulier(l: Array) -> Array:
	var sortie := [l[0]]
	var du := 0.0
	for i in range(1, l.size()):
		var a: Array = l[i - 1]
		var b: Array = l[i]
		var d := Vector2(b[0] - a[0], b[1] - a[1]).length()
		var pris := 0.0
		while d > 1e-9 and du + (d - pris) >= PAS:
			pris += PAS - du
			var f := pris / d
			sortie.append([lerpf(a[0], b[0], f), lerpf(a[1], b[1], f), lerp_angle(a[2], b[2], f)])
			du = 0.0
		du += d - pris
	sortie.append(l[l.size() - 1])
	return sortie


## La voiture suit ces poses sans toucher un mur, une colonne ni une autre voiture ; à moins de `fin` mètres du bout, le ventilateur
## du banc et les parois de la cabine peuvent la frôler.
static func _passe(p_jeu: Jeu, v: Voiture, l: Array, e: float, fin: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(v.carrosserie.W + 0.1, 1.1, v.carrosserie.L + 0.05)
	q.shape = b
	q.exclude = [v.get_rid(), p_jeu.pieton.get_rid()]
	var espace := p_jeu.get_world_3d().direct_space_state
	for i in range(0, l.size(), 4):
		var c: float = l[i][2]
		q.transform = Transform3D(Basis(Vector3.UP, c), Vector3(l[i][0] + sin(c) * e, 0.95, l[i][1] + cos(c) * e))
		for x: Dictionary in espace.intersect_shape(q, 4):
			if x.collider is Voiture or (x.collider is StaticBody3D and (l.size() - i) * PAS > fin):
				return false
	return true
