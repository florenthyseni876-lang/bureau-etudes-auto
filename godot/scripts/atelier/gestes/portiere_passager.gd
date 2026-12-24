class_name PortierePassager
extends Node3D
## La portière passager qui s'ouvre pour travailler dans l'habitacle (js/44h MWHAB) : la vraie tôle de la voiture, découpée au
## joint de porte. Le maillage de la caisse est partagé en deux (ce qui reste, ce qui pivote) triangle par triangle, une seule fois,
## dans un autre fil ; porte fermée, la voiture reprend son maillage d'origine.
##   creer(voiture) · ouvrir(vrai/faux) · ouverte · poignee (point à viser) · liberer()

const ANGLE := 1.15
const GARNITURE := 0.17            ## m : épaisseur de la contre-porte, vers l'intérieur

var ouverte := false
var poignee := Node3D.new()
var _angle := 0.0
var _tache := -1
var _carrosserie: Carrosserie
var _zf := 0.0
var _zr := 0.0
var _hw := 0.0
## Maillages à partager : {mi, origine, boite, arrays, resultat, reste, battant, vue}
var _parts: Array[Dictionary] = []


static func creer(v: Voiture) -> PortierePassager:
	var p := PortierePassager.new()
	p.name = "PortierePassager"
	p._carrosserie = v.carrosserie
	var S: FormeCaisse = p._carrosserie.modele.S
	p._zf = float(S.reperes.dz0)
	p._zr = float(S.reperes.d_rear)
	p._hw = S.half_w((p._zf + p._zr) * 0.5)
	p._carrosserie.caisse.get_parent().add_child(p)
	p.position = Vector3(-(p._hw - 0.03), 0, p._zf)
	p.add_child(p.poignee)
	p.poignee.position = Vector3(-p._hw - 0.02, float(S.hb) - 0.09, float(S.reperes.poignees[0])) - p.position
	return p


## Lit les maillages à partager et lance la découpe. L'habitacle détaillé n'apparaît que lorsqu'on approche de la voiture : on l'attend,
## sauf si la portière doit s'ouvrir tout de suite. Faux si la lecture d'un maillage échoue (on recommence à l'image suivante).
func _preparer() -> bool:
	var c := _carrosserie
	var S: FormeCaisse = c.modele.S
	var bas := float(S.reperes.sill)
	var haut := INF
	for k in 9:
		haut = minf(haut, S.roof_y(lerpf(_zr, _zf, k / 8.0)) - 0.06)
	var corps := c.caisse.get_parent() as Node3D
	var ok := _ajouter(corps, c.caisse, AABB(Vector3(-_hw - 0.5, bas, _zr), Vector3(0.5 + _hw * 0.45, haut - bas, _zf - _zr)))
	# la garniture de l'habitacle part avec la tôle
	var garniture := AABB(Vector3(-_hw - 0.1, bas, _zr), Vector3(0.1 + GARNITURE, haut - bas, _zf - _zr))
	for m: MeshInstance3D in c.interieur.find_children("*", "MeshInstance3D", true, false):
		if ok and m.mesh and ((corps.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()).intersects(garniture):
			ok = _ajouter(corps, m, garniture)
	if not ok:
		for d in _parts:
			(d.vue as Node).queue_free()
		_parts.clear()
		return false
	_tache = WorkerThreadPool.add_task(_decouper, true, "Portière")
	return true


## Lit le maillage (fil principal) et prépare le nœud qui pivotera.
func _ajouter(corps: Node3D, mi: MeshInstance3D, boite: AABB) -> bool:
	var rep := corps.global_transform.affine_inverse() * mi.global_transform
	var vue := MeshInstance3D.new()
	add_child(vue)
	vue.transform = Transform3D(rep.basis, rep.origin - position)
	var d := {"mi": mi, "origine": mi.mesh, "boite": rep.affine_inverse() * boite, "arrays": [], "resultat": [], "vue": vue}
	_parts.append(d)
	for i in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(i)
		if a.size() != Mesh.ARRAY_MAX or not a[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			return false
		(d.arrays as Array).append(a)
	return true


func pret() -> bool:
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		_finir()
	return _tache < 0


func _finir() -> void:
	if _tache < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_tache)
	_tache = -1
	for d in _parts:
		var origine: Mesh = d.origine
		d.reste = ArrayMesh.new()
		d.battant = ArrayMesh.new()
		for i in (d.resultat as Array).size():
			var r: Dictionary = d.resultat[i]
			var a: Array = r.arrays
			# même nombre de surfaces que l'original : les peintures posées par numéro restent justes
			for q: Array in [[d.reste, r.reste], [d.battant, r.battant]]:
				a[Mesh.ARRAY_INDEX] = q[1] if (q[1] as PackedInt32Array).size() > 0 else PackedInt32Array([0, 0, 0])
				(q[0] as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				(q[0] as ArrayMesh).surface_set_material(i, origine.surface_get_material(i))
		d.resultat = []
		d.arrays = []


func ouvrir(oui: bool) -> void:
	ouverte = oui
	if oui and _parts.is_empty():
		_carrosserie.detailler_habitacle()
		_preparer()
	if oui:
		_finir()
	if oui:
		_montrer(true)


func _montrer(coupee: bool) -> void:
	for d in _parts:
		if not is_instance_valid(d.mi) or not d.has("reste") or ((d.mi as MeshInstance3D).mesh == d.reste) == coupee:
			continue
		var mi: MeshInstance3D = d.mi
		var vue: MeshInstance3D = d.vue
		var mats := []
		for i in mi.get_surface_override_material_count():
			mats.append(mi.get_surface_override_material(i))
		mi.mesh = d.reste if coupee else d.origine
		vue.mesh = d.battant if coupee else null
		vue.material_override = mi.material_override
		for i in mats.size():
			mi.set_surface_override_material(i, mats[i])
			if coupee:
				vue.set_surface_override_material(i, mats[i])


func _process(dt: float) -> void:
	if _parts.is_empty() and is_instance_valid(_carrosserie) and _carrosserie.interieur is Habitacle:
		_preparer()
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
	for d in _parts:
		for a: Array in d.arrays:
			(d.resultat as Array).append(couper(a, d.boite))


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
