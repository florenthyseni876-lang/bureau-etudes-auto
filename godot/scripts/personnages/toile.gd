class_name ToilePersonnage
extends RefCounted
## Assemble les nappes d'un personnage (tête, vêtements, mains…) en une seule surface liée au squelette.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var os := PackedInt32Array()
var poids := PackedFloat32Array()
var idx := PackedInt32Array()


## Nappe de rangées de points (`rangs[j][i]`), fermée autour (`ferme`) ou non. `liens` : par rangée, ou un seul pour toutes,
## [os, poids, os, poids…] (4 au plus) ; ou Callable(j, i, p) → même liste. `ombre` : nombre, ou Callable(j, i, p) → nombre.
## `masque` : Callable(p) → Color, facultatif. `sens` : −1 si la nappe est décrite à l'envers.
func nappe(rangs: Array, matiere: int, liens: Variant, ombre: Variant = 1.0, ferme := true, masque := Callable(), sens := 1.0) -> void:
	var m := rangs.size()
	var k := (rangs[0] as PackedVector3Array).size()
	var base := v.size()
	for j in m:
		var haut: PackedVector3Array = rangs[maxi(0, j - 1)]
		var bas: PackedVector3Array = rangs[mini(m - 1, j + 1)]
		var ici: PackedVector3Array = rangs[j]
		var lien: Array = [] if liens is Callable else (liens[mini(j, liens.size() - 1)] if liens[0] is Array else liens)
		for i in k:
			var p := ici[i]
			var a := (i + k - 1) % k if ferme else maxi(0, i - 1)
			var b := (i + 1) % k if ferme else mini(k - 1, i + 1)
			var autour := ici[b] - ici[a]
			if autour.length_squared() < 1e-9:           # pôle : on lit la rangée voisine
				var voisin: PackedVector3Array = rangs[1] if j == 0 else rangs[m - 2]
				autour = voisin[b] - voisin[a]
			var no := (bas[i] - haut[i]).cross(autour)
			if no.length_squared() < 1e-14:
				no = Vector3(0, 1.0 if j == 0 else -1.0, 0)
			v.append(p)
			n.append(no.normalized() * sens)
			c.append(masque.call(p) if masque.is_valid() else Color(0, 0, 0, 0))
			uv.append(Vector2(matiere, ombre.call(j, i, p) if ombre is Callable else float(ombre)))
			uv2.append(Vector2(atan2(p.x, p.z) * 0.1 + p.x * 0.3, p.y))
			if liens is Callable:
				lien = liens.call(j, i, p)
			for q in 4:
				os.append(int(lien[q * 2]) if q * 2 < lien.size() else 0)
				poids.append(float(lien[q * 2 + 1]) if q * 2 < lien.size() else 0.0)
	# sens des triangles, lu sur le premier carreau non dégénéré
	var inverse := false
	var trouve := false
	for j in m - 1:
		for i in (k if ferme else k - 1):
			var a := base + j * k + i
			var b := base + j * k + (i + 1) % k
			var d := a + k
			var e := b + k
			if not trouve:
				var cr := (v[b] - v[a]).cross(v[e] - v[a])
				if cr.length_squared() > 1e-14:
					trouve = true
					inverse = cr.dot(n[a] + n[b] + n[e]) > 0.0
			if inverse:
				idx.append_array([a, e, b, a, d, e])
			else:
				idx.append_array([a, b, e, a, e, d])


## Tube vertical : anneaux [y, cx, cz, rx, rz devant, rz derrière] ; `carre` : exposant de la super-ellipse (2 = ellipse).
func tube(anneaux: Array, k: int, matiere: int, liens: Variant, ombre: Variant = 1.0, carre := 2.0, pli := 0.0, graine := 0.0) -> void:
	var rangs := []
	for a: Array in anneaux:
		var rang := PackedVector3Array()
		for i in k:
			var t := TAU * i / k
			var s := sin(t)
			var co := cos(t)
			var e := 2.0 / carre
			var f := 1.0
			if pli > 0.0:       # plis du tissu : ondulations qui tournent autour du membre
				f += pli * (sin(t * 3.0 + float(a[0]) * 47.0 + graine) * 0.6 + sin(t * 5.0 - float(a[0]) * 83.0 + graine * 2.0) * 0.4)
			rang.append(Vector3(float(a[1]) + signf(s) * pow(absf(s), e) * float(a[3]) * f, a[0], float(a[2]) + signf(co) * pow(absf(co), e) * (float(a[4]) if co >= 0.0 else float(a[5] if a.size() > 5 else a[4])) * f))
		rangs.append(rang)
	nappe(rangs, matiere, liens, ombre)


## Tube le long d'un trajet quelconque (doigts, branches de lunettes) : points et rayons.
func fil(points: Array, rayons: Array, k: int, matiere: int, liens: Variant, ombre: Variant = 1.0, aplati := 1.0) -> void:
	var rangs := []
	for j in points.size():
		var d: Vector3 = ((points[mini(points.size() - 1, j + 1)] as Vector3) - points[maxi(0, j - 1)]).normalized()
		var x := d.cross(Vector3.BACK if absf(d.z) < 0.8 else Vector3.UP).normalized()
		var y := d.cross(x)
		var rang := PackedVector3Array()
		for i in k:
			var t := TAU * i / k
			rang.append((points[j] as Vector3) + (x * cos(t) * aplati + y * sin(t)) * float(rayons[j]))
		rangs.append(rang)
	# le repère tourne dans l'autre sens que les tubes verticaux
	nappe(rangs, matiere, liens, ombre, true, Callable(), _sens(rangs))


## Une nappe fermée décrite dans un sens inconnu : +1 si les normales calculées sortent du tube.
static func _sens(rangs: Array) -> float:
	var j := int(rangs.size() / 2.0)
	var r: PackedVector3Array = rangs[j]
	var cen := Vector3.ZERO
	for p in r:
		cen += p / r.size()
	var h: PackedVector3Array = rangs[maxi(0, j - 1)]
	var b: PackedVector3Array = rangs[mini(rangs.size() - 1, j + 1)]
	return 1.0 if (b[0] - h[0]).cross(r[1] - r[-1]).dot(r[0] - cen) >= 0.0 else -1.0


## +1 si les normales d'une nappe ouverte s'éloignent du point `o`.
static func _sens_dehors(rangs: Array, o: Vector3) -> float:
	var j := int(rangs.size() / 2.0)
	var r: PackedVector3Array = rangs[j]
	var i := int(r.size() / 2.0)
	return 1.0 if ((rangs[j + 1][i] as Vector3) - rangs[j - 1][i]).cross(r[i + 1] - r[i - 1]).dot(r[i] - o) >= 0.0 else -1.0


func maillage() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_BONES] = os
	a[Mesh.ARRAY_WEIGHTS] = poids
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-1.1, -0.1, -1.1), Vector3(2.2, 2.4, 2.2))      # bras levés, buste penché
	return m
