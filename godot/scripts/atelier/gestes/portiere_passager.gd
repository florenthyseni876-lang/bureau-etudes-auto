class_name PortierePassager
extends Node3D
## La portière passager qui s'ouvre pour travailler dans l'habitacle (js/44h MWHAB) : la vraie tôle de la voiture, découpée au
## joint de porte. Le maillage de la caisse est partagé en deux (ce qui reste, ce qui pivote) triangle par triangle, une seule fois,
## dans un autre fil ; porte fermée, la voiture reprend son maillage d'origine.
##   creer(voiture) · ouvrir(vrai/faux) · ouverte · poignee (point à viser) · liberer()

const ANGLE := 1.15
const SG := -1.0                    ## côté passager : x négatif

var ouverte := false
var poignee := Node3D.new()
var _angle := 0.0
var _boite := AABB()
var _caisse: MeshInstance3D
var _origine: Mesh
var _reste: ArrayMesh
var _battant: ArrayMesh
var _vue := MeshInstance3D.new()
var _contre := Node3D.new()
var _tache := -1
var _arrays: Array = []
var _resultat: Array = []


static func creer(v: Voiture) -> PortierePassager:
	var p := PortierePassager.new()
	p.name = "PortierePassager"
	var c := v.carrosserie
	var S: FormeCaisse = c.modele.S
	p._caisse = c.caisse
	p._origine = c.caisse.mesh
	var zf := float(S.reperes.dz0)
	var zr := float(S.reperes.d_rear)
	var haut := INF
	for k in 9:
		haut = minf(haut, S.roof_y(lerpf(zr, zf, k / 8.0)) - 0.06)
	var hw := S.half_w((zf + zr) * 0.5)
	p._boite = AABB(Vector3(-hw - 0.5, float(S.reperes.sill), zr), Vector3(0.5 + hw * 0.45, haut - float(S.reperes.sill), zf - zr))
	c.caisse.get_parent().add_child(p)
	p.position = Vector3(-(hw - 0.03), 0, zf)
	p._vue.position = -p.position
	p.add_child(p._vue)
	p.add_child(p.poignee)
	p.poignee.position = Vector3(-hw - 0.02, float(S.hb) - 0.09, float(S.reperes.poignees[0])) - p.position
	p._garnir(S, hw, zf, zr)
	p._contre.visible = false
	# lire le maillage dans le fil principal, découper dans un autre
	for i in p._origine.get_surface_count():
		p._arrays.append(p._origine.surface_get_arrays(i))
	p._tache = WorkerThreadPool.add_task(p._decouper, true, "Portière")
	return p


## Contre-porte : panneau, accoudoir, tirette, haut-parleur (js/44h).
func _garnir(S: FormeCaisse, hw: float, zf: float, zr: float) -> void:
	add_child(_contre)
	_contre.position = -position
	var noir := Outils3D.materiau(Color(0.12, 0.125, 0.14), 0.85)
	var gris := Outils3D.materiau(Color(0.34, 0.35, 0.38), 0.7)
	var bas := float(S.reperes.sill)
	var hb := float(S.hb)
	var zm := (zf + zr) * 0.5
	var l := zf - zr
	Outils3D.boite(_contre, Vector3(0.05, hb - bas - 0.1, l - 0.08), Vector3(-(hw - 0.085), (bas + hb) * 0.5 - 0.02, zm), noir)
	Outils3D.boite(_contre, Vector3(0.07, 0.04, 0.36), Vector3(-(hw - 0.13), hb - 0.16, zm - 0.05), gris)
	Outils3D.boite(_contre, Vector3(0.03, 0.03, 0.16), Vector3(-(hw - 0.12), hb - 0.09, zm + 0.1), gris)
	var hp := Outils3D.cylindre(_contre, 0.07, 0.02, Vector3(-(hw - 0.115), bas + 0.12, zm + 0.12), gris, 18)
	hp.rotation.z = PI * 0.5


func pret() -> bool:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		_finir()
	return _tache < 0


func _finir() -> void:
	if _tache < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1
	_reste = ArrayMesh.new()
	_battant = ArrayMesh.new()
	for i in _resultat.size():
		var r: Dictionary = _resultat[i]
		var mat := _origine.surface_get_material(i)
		# même nombre de surfaces que l'original : les peintures posées par numéro restent justes
		var a: Array = r.arrays
		a[Mesh.ARRAY_INDEX] = r.reste if (r.reste as PackedInt32Array).size() > 0 else PackedInt32Array([0, 0, 0])
		_reste.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_reste.surface_set_material(i, mat)
		a[Mesh.ARRAY_INDEX] = r.battant if (r.battant as PackedInt32Array).size() > 0 else PackedInt32Array([0, 0, 0])
		_battant.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		_battant.surface_set_material(i, mat)
	_resultat.clear()
	_arrays.clear()


func ouvrir(oui: bool) -> void:
	ouverte = oui
	if oui and _tache >= 0:
		_finir()
	if oui:
		_montrer(true)


func _montrer(coupee: bool) -> void:
	if not is_instance_valid(_caisse) or _reste == null or (_caisse.mesh == _reste) == coupee:
		return
	var mats := []
	for i in _caisse.get_surface_override_material_count():
		mats.append(_caisse.get_surface_override_material(i))
	_caisse.mesh = _reste if coupee else _origine
	_vue.mesh = _battant if coupee else null
	_contre.visible = coupee
	for i in mats.size():
		_caisse.set_surface_override_material(i, mats[i])
		if coupee:
			_vue.set_surface_override_material(i, mats[i])


func _process(dt: float) -> void:
	pret()
	var cible := ANGLE if ouverte else 0.0
	if absf(_angle - cible) > 0.001:
		_angle += (cible - _angle) * minf(1.0, dt * 7.0)
		if absf(_angle - cible) < 0.02:
			_angle = cible
			if not ouverte:
				_montrer(false)
	rotation.y = _angle


## Remet la voiture entière (à appeler avant de jeter la portière).
func liberer() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	_montrer(false)
	queue_free()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)


# ═══════════ Découpe ═══════════

func _decouper() -> void:
	for a: Array in _arrays:
		_resultat.append(couper(a, _boite))


## Partage une surface selon une boîte : {arrays (sommets, dont ceux ajoutés aux coupes), reste, battant (indices)}.
static func couper(a: Array, boite: AABB) -> Dictionary:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var reste := PackedInt32Array()
	var battant := PackedInt32Array()
	var mn := boite.position
	var mx := boite.end
	var ajouts := []                  # [i, j, t] : sommet interpolé
	var pos := v.duplicate()
	for t in range(0, ix.size(), 3):
		var p := [ix[t], ix[t + 1], ix[t + 2]]
		var a0 := v[p[0]]
		var a1 := v[p[1]]
		var a2 := v[p[2]]
		var bas := a0.min(a1).min(a2)
		var haut := a0.max(a1).max(a2)
		if bas.x >= mx.x or haut.x <= mn.x or bas.y >= mx.y or haut.y <= mn.y or bas.z >= mx.z or haut.z <= mn.z:
			reste.append_array(PackedInt32Array(p))
			continue
		if bas.x >= mn.x and haut.x <= mx.x and bas.y >= mn.y and haut.y <= mx.y and bas.z >= mn.z and haut.z <= mx.z:
			battant.append_array(PackedInt32Array(p))
			continue
		# on retire tour à tour ce qui dépasse de chaque face ; ce qui reste est dans la boîte
		var poly: Array = p
		for axe in 3:
			for sens: float in [1.0, -1.0]:
				if poly.size() < 3:
					break
				var limite := mx[axe] if sens > 0.0 else mn[axe]
				var dedans := []
				var dehors := []
				for k in poly.size():
					var i: int = poly[k]
					var j: int = poly[(k + 1) % poly.size()]
					var di := (pos[i][axe] - limite) * sens
					var dj := (pos[j][axe] - limite) * sens
					(dedans if di <= 0.0 else dehors).append(i)
					if (di < 0.0 and dj > 0.0) or (di > 0.0 and dj < 0.0):
						var u := di / (di - dj)
						ajouts.append([i, j, u])
						pos.append(pos[i].lerp(pos[j], u))
						dedans.append(pos.size() - 1)
						dehors.append(pos.size() - 1)
				_eventail(dehors, reste)
				poly = dedans
		_eventail(poly, battant)
	var b := a.duplicate()
	b[Mesh.ARRAY_VERTEX] = pos
	for k in Mesh.ARRAY_MAX:
		if k == Mesh.ARRAY_VERTEX or k == Mesh.ARRAY_INDEX or b[k] == null:
			continue
		b[k] = _etendre(b[k], ajouts, v.size())
	return {"arrays": b, "reste": reste, "battant": battant}


static func _eventail(poly: Array, vers: PackedInt32Array) -> void:
	for k in range(1, poly.size() - 1):
		vers.append(poly[0])
		vers.append(poly[k])
		vers.append(poly[k + 1])


## Ajoute à un attribut les valeurs interpolées des sommets de coupe.
static func _etendre(t: Variant, ajouts: Array, nb: int) -> Variant:
	var r: Variant = t.duplicate()
	if t is PackedVector3Array or t is PackedVector2Array or t is PackedColorArray:
		for q: Array in ajouts:
			var x: Variant = r[q[0]].lerp(r[q[1]], q[2])
			r.append(x.normalized() if t is PackedVector3Array else x)
		return r
	var pas := int(t.size() / float(nb))
	for q: Array in ajouts:
		for k in pas:
			r.append(r[int(q[0]) * pas + k])
	return r
