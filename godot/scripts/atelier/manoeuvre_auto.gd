class_name ManoeuvreAuto
extends Node
## Un collègue rentre une voiture au pas, de la cour à un poste de travail dans le garage, ou la ressort en marche arrière.
## ConducteurAuto poursuit des points avec la vraie physique : il ne tient pas dans un garage étroit. Ici l'essieu arrière suit
## exactement un trajet fait d'arcs et de droites (chemins de Dubins, rayon de braquage d'une vraie voiture), choisi pour ne rien toucher.
##
##   var tr := ManoeuvreAuto.trajet(jeu, v, zone, pos_cour, cap_cour, pos_poste, cap_poste) → poses [x, z, cap], [] si rien ne passe
##   m.demarrer(jeu, v, tr, en_arriere)  ; signal termine

signal termine

const PAS := 0.1                 ## écart entre deux poses du trajet (m)
const VITESSE := 2.2             ## m/s (8 km/h) ; un peu moins en marche arrière
const RAYONS := [5.2, 4.5, 3.9]
const ATTENTE := 20.0            ## quelqu'un reste devant : au-delà, la voiture est posée à l'arrivée

var jeu: Jeu
var voiture: Voiture
var poses: Array = []
var arriere := false
var _s := 0.0
var _u := 0.0
var _attend := 0.0
var _essieu := 1.3


func _init() -> void:
	process_physics_priority = 20      # après la voiture, qui se croit garée


func demarrer(p_jeu: Jeu, v: Voiture, trajet_: Array, en_arriere := false) -> void:
	jeu = p_jeu
	voiture = v
	arriere = en_arriere
	poses = trajet_.duplicate()
	if arriere:
		poses.reverse()
	_essieu = v.physique.WB * 0.5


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
		_s = fin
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
	if _s >= fin:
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

## Poses de l'essieu arrière de la cour au poste. On entre par une des portes ; entre la porte et le poste on se remet parfois droit
## plus tôt, pour passer entre les ponts. Le plus court qui ne touche rien.
static func trajet(p_jeu: Jeu, v: Voiture, zone: String, pos_cour: Vector3, cap_cour: float, pos: Vector3, cap: float) -> Array:
	var g := Garage.de_zone(zone)
	if g == null:
		return []
	var e := v.physique.WB * 0.5
	var depart := [pos_cour.x - sin(cap_cour) * e, pos_cour.z - cos(cap_cour) * e, cap_cour]
	var arrivee := [pos.x - sin(cap) * e, pos.z - cos(cap) * e, cap]
	var dedans := g.cap_pont()
	var but := g.to_local(pos)
	var but_u := but.x * g.su
	var candidats: Array = []
	for u: float in g.portes_u:
		for v_porte: float in [-1.6, 0.2]:
			var q := g.W(u, v_porte)
			var porte := [q.x, q.z, dedans]
			for r: float in RAYONS:
				var debut := dubins(depart, porte, r)
				if debut.is_empty() or debut[1] > 26.0:
					continue
				for dv: float in [0.0, 1.5, 3.0, 4.5, 6.0]:
					var milieu: Array = arrivee
					if dv > 0.0:
						var m := g.W(but_u, but.z - e - dv)
						milieu = [m.x, m.z, cap]
					var suite := dubins(porte, milieu, r)
					if suite.is_empty() or suite[1] + dv > absf(but.z) + absf(but_u - u) + 6.0:
						continue
					candidats.append([debut[1] + suite[1] + dv, depart, debut, porte, suite, milieu, dv, r])
	candidats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for c: Array in candidats.slice(0, 60):
		var poses_ := _echantillons(c[1], c[2], c[7])
		poses_.append_array(_echantillons(c[3], c[4], c[7]))
		if float(c[6]) > 0.0:
			poses_.append_array(_echantillons(c[5], [["S"], float(c[6]), [float(c[6])]], c[7]))
		poses_.append(arrivee)
		poses_ = _regulier(poses_)
		if _passe(p_jeu, v, poses_, e):
			return poses_
	return []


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


## La voiture suit ces poses sans toucher un mur, une colonne ni une autre voiture.
static func _passe(p_jeu: Jeu, v: Voiture, l: Array, e: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(v.carrosserie.W + 0.16, 1.1, v.carrosserie.L + 0.1)
	q.shape = b
	q.exclude = [v.get_rid(), p_jeu.pieton.get_rid()]
	var espace := p_jeu.get_world_3d().direct_space_state
	for i in range(0, l.size(), 4):
		var c: float = l[i][2]
		q.transform = Transform3D(Basis(Vector3.UP, c), Vector3(l[i][0] + sin(c) * e, 0.95, l[i][1] + cos(c) * e))
		for x: Dictionary in espace.intersect_shape(q, 4):
			# le ventilateur du banc et les murs de la cabine frôlent la voiture à son poste : seule l'approche compte
			if (l.size() - i) * PAS > 1.0 or x.collider is Voiture:
				return false
	return true
