class_name ConducteurAuto
extends Node
## Pilote automatique simple pour la voiture d'un client : suit une suite de points (poursuite d'un point visé),
## règle la vitesse (plus lent dans les virages et à l'approche), s'arrête au dernier point.
## Il agit par `commande_externe` sur la vraie physique de la voiture : la voiture du client conduit comme celle du joueur.

signal termine

static var poses_de_force := 0    ## combien de fois la sécurité a posé une voiture au lieu de la conduire : les essais et les joueurs simulés le comptent comme un blocage
static var derniere_pose := ""     ## laquelle, d'où et vers où

var voiture: Voiture
var points: Array[Vector3] = []
var vitesse_croisiere := 32.0   ## km/h
var vitesse_finale := 9.0
var delai_max := 40.0           ## au-delà, on « téléporte » la voiture au dernier point (sécurité)
var cap_final := NAN
var precision := 0.8            ## distance (m) au dernier point à laquelle on freine pour s'arrêter
var recul := 0.0                ## recule d'abord de tant de mètres (une voiture est garée juste devant)
var _patience := 60.0           ## s qu'il attend en tout derrière la circulation
var _depart := Vector3.INF
var _temps := 0.0
var _fini := false
var _bloque := 0.0              ## temps passé à pousser sans avancer (obstacle)


static func noter_pose(quoi: String) -> void:
	poses_de_force += 1
	derniere_pose = quoi


func demarrer(v: Voiture, p_points: Array[Vector3], p_cap_final: float = NAN) -> void:
	voiture = v
	points = p_points.duplicate()
	cap_final = p_cap_final
	_temps = 0.0
	_fini = false
	voiture.commande_externe = {"gaz": 0.0, "volant": 0.0, "frein": false}
	if not points.is_empty():
		voiture.set_meta("destination", points[-1])      # deux clients qui se suivent ne visent pas la même place


func _physics_process(delta: float) -> void:
	if _fini or voiture == null or points.is_empty():
		return
	_temps += delta
	var pos := Vector3(voiture.physique.x, 0, voiture.physique.z)
	if recul > 0.0:
		if _depart == Vector3.INF:
			_depart = pos
		if pos.distance_to(_depart) < recul and _temps < 6.0:
			voiture.commande_externe = {"gaz": -0.5 if voiture.vitesse_kmh() < 9.0 else 0.0, "volant": 0.0, "frein": false}
			return
		if voiture.vitesse_kmh() > 0.8 and _temps < 8.0:
			voiture.commande_externe = {"gaz": 0.6, "volant": 0.0, "frein": false}
			return
		recul = 0.0
	# on passe au point suivant quand on en est assez près (sauf le dernier)
	while points.size() > 1 and Vector2(points[0].x - pos.x, points[0].z - pos.z).length() < 4.0:
		points.remove_at(0)
	var cible := points[0]
	var d := Vector2(cible.x - pos.x, cible.z - pos.z)
	var dist := d.length()
	var cap_voulu := atan2(d.x, d.y)
	var ecart := wrapf(cap_voulu - voiture.physique.ry, -PI, PI)
	var dernier := points.size() == 1
	# volant : positif à droite ; un écart positif demande de tourner à gauche
	var volant := clampf(-ecart * 2.2, -1.0, 1.0)
	var v_cible := vitesse_croisiere
	if absf(ecart) > 0.35:
		v_cible = minf(v_cible, 14.0)
	if dernier:
		v_cible = minf(v_cible, maxf(3.0, minf(vitesse_finale, dist * 3.0)))
	var v := voiture.vitesse_kmh()
	var gaz := clampf((v_cible - v) * 0.12, -1.0, 0.6)
	if dernier and dist < precision:
		gaz = -1.0
		volant = 0.0
		if v < 0.3:
			_redresser()
			_terminer()
			return
	voiture.commande_externe = {"gaz": gaz, "volant": volant, "frein": false}
	# coincé contre un obstacle (voiture garée en travers, joueur…) : au bout de 4 s, on abrège
	_bloque = _bloque + delta if (gaz > 0.1 and v < 1.0) else 0.0
	if _bloque > 4.0 and dernier and is_nan(cap_final) and dist < 10.0:      # il s'en va, et attend derrière d'autres au bout de sa rue : arrivé
		_terminer()
	elif _bloque > 4.0 and _patience > 0.0 and _circulation_devant():      # une file, un bus, une patrouille à l'arrêt, un client qui arrive ou s'en va : il attend son tour
		_patience -= _bloque
		_temps -= _bloque
		_bloque = 0.0
	elif _temps > delai_max or _bloque > 4.0:
		noter_pose("%s à (%.1f, %.1f), pour (%.1f, %.1f), %s" % [voiture.name, pos.x, pos.z, points[-1].x, points[-1].z, "arrêtée 4 s" if _bloque > 4.0 else "%d s de trajet" % int(_temps)])
		voiture.placer(points[-1], cap_final if not is_nan(cap_final) else voiture.physique.ry)
		_terminer()


func _circulation_devant() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(voiture.carrosserie.W, 1.0, 4.0)
	q.shape = b
	q.transform = Transform3D(voiture.global_transform.basis, voiture.global_position + voiture.global_transform.basis.z * (voiture.carrosserie.L * 0.5 + 1.0) + Vector3(0, 0.8, 0))
	q.exclude = [voiture.get_rid()]
	return voiture.get_world_3d().direct_space_state.intersect_shape(q, 8).any(func(x: Dictionary) -> bool:
		return x.collider is AnimatableBody3D or x.collider is Voiture and (x.collider.has_meta("recule_vers") or not (x.collider as Voiture).commande_externe.is_empty()))


## Presque droite (à l'œil, elle l'est) : l'est tout à fait, pour que « tout droit » mène où l'on croit.
func _redresser() -> void:
	if is_nan(cap_final) or absf(wrapf(cap_final - voiture.physique.ry, -PI, PI)) > 0.1:
		return
	var axe := Vector3(sin(cap_final), 0, cos(cap_final))
	var ecart := (points[-1] - voiture.global_position) * Vector3(1, 0, 1)
	var lateral := ecart - axe * ecart.dot(axe)
	if lateral.length() < 0.2:
		voiture.placer(voiture.global_position + lateral, cap_final)


func _terminer() -> void:
	_fini = true
	voiture.remove_meta("destination")
	voiture.commande_externe = {}
	voiture.physique.u = 0.0
	voiture.physique.w = 0.0
	voiture.physique.r = 0.0
	termine.emit()
