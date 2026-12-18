class_name Itineraire
extends RefCounted
## Itinéraire par les rues de la ville (js/45rm : itineraire, surRue, grille) : on rejoint la rue la plus proche, on suit
## la grille des rues par les carrefours (plus court chemin sur les 9 carrefours), puis on rejoint la cible.
## Les régions (lot 11) ajouteront les nationales et l'autoroute.

const BORD_VILLE := 300.0   ## js/40 : CE (les rues de la ville s'arrêtent à 300 m du centre)


## Points (x, z) de l'itinéraire de `depart` à `arrivee` (le premier et le dernier compris).
static func calculer(depart: Vector2, arrivee: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array([depart])
	var a := sur_rue(depart)
	var b := sur_rue(arrivee)
	pts.append_array(grille(a, b))
	pts.append(arrivee)
	return pts


## Longueur (m) d'une suite de points.
static func longueur(pts: PackedVector2Array) -> float:
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return l


## Point le plus proche sur l'axe d'une rue de la ville.
static func sur_rue(p: Vector2) -> Vector2:
	var meilleur := Vector2.INF
	for a in Monde.RX:
		var q := Vector2(a, clampf(p.y, -BORD_VILLE, BORD_VILLE))
		if p.distance_to(q) < p.distance_to(meilleur):
			meilleur = q
	for a in Monde.RZ:
		var q := Vector2(clampf(p.x, -BORD_VILLE, BORD_VILLE), a)
		if p.distance_to(q) < p.distance_to(meilleur):
			meilleur = q
	return meilleur


## Trajet de A à B (points sur des rues) par les carrefours : Dijkstra sur les 9 carrefours et les deux extrémités ;
## deux points sont reliés s'ils sont sur la même rue.
static func grille(a: Vector2, b: Vector2) -> PackedVector2Array:
	var n: Array[Vector2] = []
	for x in Monde.RX:
		for z in Monde.RZ:
			n.append(Vector2(x, z))
	n.append(a)
	n.append(b)
	var ia := n.size() - 2
	var ib := n.size() - 1
	var dist: Array[float] = []
	var prec: Array[int] = []
	var fait: Array[bool] = []
	for i in n.size():
		dist.append(INF)
		prec.append(-1)
		fait.append(false)
	dist[ia] = 0.0
	for _k in n.size():
		var u := -1
		for i in n.size():
			if not fait[i] and (u < 0 or dist[i] < dist[u]):
				u = i
		if u < 0 or dist[u] == INF:
			break
		fait[u] = true
		for v in n.size():
			if v == u or not _meme_rue(n[u], n[v]):
				continue
			var dd := dist[u] + n[u].distance_to(n[v])
			if dd < dist[v]:
				dist[v] = dd
				prec[v] = u
	var sortie := PackedVector2Array()
	var i := ib
	while i >= 0:
		sortie.insert(0, n[i])
		i = prec[i]
	if sortie.is_empty() or sortie[0] != a:
		return PackedVector2Array([a, b])
	return sortie


static func _meme_rue(p: Vector2, q: Vector2) -> bool:
	for a in Monde.RX:
		if absf(p.x - a) < 0.5 and absf(q.x - a) < 0.5:
			return true
	for a in Monde.RZ:
		if absf(p.y - a) < 0.5 and absf(q.y - a) < 0.5:
			return true
	return false
