class_name Cachant
extends OccluderInstance3D
## Volumes pleins des immeubles d'un quartier : ce qui est entièrement caché derrière eux n'est pas envoyé à la carte graphique
## (Ville allume ce tri sur la fenêtre du jeu). Un peu plus petits que les murs : jamais rien de visible ne disparaît.

const RETRAIT := 0.3            ## m
const GROUPE := &"cachants"

var volumes: Array[AABB] = []


func _init(boites: Array) -> void:
	add_to_group(GROUPE)
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for b: AABB in boites:
		var r := Vector3(minf(RETRAIT, b.size.x * 0.3), minf(RETRAIT, b.size.y * 0.3), minf(RETRAIT, b.size.z * 0.3))      # mur mince : son milieu
		var v := AABB(b.position + Vector3(r.x, 0, r.z), b.size - Vector3(r.x * 2.0, r.y, r.z * 2.0))
		if minf(b.size.x, minf(b.size.y, b.size.z)) > 2.0:
			volumes.append(b)
		var k := p.size()
		for i in 8:
			p.append(v.get_endpoint(i))      # x : i / 4, y : i / 2, z : i
		# quatre côtés et le dessus
		for f: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			if f != [0, 4, 5, 1]:
				for i: int in [f[0], f[1], f[2], f[0], f[2], f[3]]:
					idx.append(k + i)
	var o := ArrayOccluder3D.new()
	o.set_arrays(p, idx)
	occluder = o


## Caméra passée dans un mur : tout serait caché.
static func dedans(arbre: SceneTree, cam: Vector3) -> bool:
	for c: Cachant in arbre.get_nodes_in_group(GROUPE):
		if c.is_visible_in_tree():
			for v in c.volumes:
				if v.has_point(cam):
					return true
	return false


static func volumes_de(racine: Node) -> Array[AABB]:
	var l: Array[AABB] = []
	for c: Node in racine.find_children("*", "OccluderInstance3D", true, false):
		if c is Cachant and not c.get_parent() is Garage:
			l.append_array((c as Cachant).volumes)
	return l
