class_name Itineraire
extends RefCounted
## Itinéraire par les rues de la ville (js/45rm : itineraire, surRue, grille) : on rejoint la rue la plus proche, on suit
## la grille des rues par les carrefours (plus court chemin sur les 9 carrefours), puis on rejoint la cible.
## Hors de la ville (js/45r : MWR.route, js/45rm : tronconEntre) : le trajet le plus rapide par le réseau des régions
## (nationales, autoroute, giratoires, rues), en entrant et sortant de la ville par ses quatre portes.

const BORD_VILLE := 300.0   ## js/40 : CE (les rues de la ville s'arrêtent à 300 m du centre)


## Points (x, z) de l'itinéraire de `depart` à `arrivee` (le premier et le dernier compris).
static func calculer(depart: Vector2, arrivee: Vector2) -> PackedVector2Array:
	if not (en_ville(depart) and en_ville(arrivee)):
		return par_les_routes(depart, arrivee)
	var pts := PackedVector2Array([depart])
	var a := sur_rue(depart)
	var b := sur_rue(arrivee)
	pts.append_array(grille(a, b))
	pts.append(arrivee)
	return pts


## Le trajet à partir du point le plus proche de `p` : `p`, puis les points encore devant.
static func reste(pts: PackedVector2Array, p: Vector2) -> PackedVector2Array:
	var mieux := INF
	var suivant := pts.size()
	for i in range(1, pts.size()):
		var d := Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i]).distance_to(p)
		if d < mieux - 0.01:
			mieux = d
			suivant = i
	var l := PackedVector2Array([p])
	l.append_array(pts.slice(suivant))
	return l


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


# ═══════════ Longue distance : réseau des régions ═══════════

const PORTES := {"villeS": Vector2(0, BORD_VILLE), "villeE": Vector2(BORD_VILLE, 0), "villeW": Vector2(-BORD_VILLE, 0), "villeN": Vector2(0, -BORD_VILLE)}
const VITESSE_VILLE := 50.0

static var _graphe := {}   ## id de nœud → [[id voisin, durée (s), points du trajet]…] (données seules, calculées une fois)


static func en_ville(p: Vector2) -> bool:
	return absf(p.x) <= BORD_VILLE + 5.0 and absf(p.y) <= BORD_VILLE + 5.0


static func _lien(g: Dictionary, a: String, b: String, pts: PackedVector2Array, kmh: float) -> void:
	if not g.has(a):
		g[a] = []
	(g[a] as Array).append([b, longueur(pts) * 3.6 / kmh, pts])


static func _inverse(pts: PackedVector2Array) -> PackedVector2Array:
	var r := pts.duplicate()
	r.reverse()
	return r


static func _construire_graphe() -> void:
	var r := Reseau.principal()
	for e in r.troncons:
		var pts: PackedVector2Array = (e.chemin as Chemin).pts
		_lien(_graphe, e.a.id, e.b.id, pts, e.limite)
		if not (e.c as Dictionary).get("sens_unique", false):
			_lien(_graphe, e.b.id, e.a.id, _inverse(pts), e.limite)
	# giratoires : d'une branche à l'autre par l'anneau, dans le sens de la marche (angles décroissants : on tourne à gauche de l'îlot)
	for h in r.giratoires:
		for u: Dictionary in h.branches:
			for v: Dictionary in h.branches:
				if u.noeud == v.noeud:
					continue
				var angle := fposmod(float(u.ang) - float(v.ang), TAU)
				var arc := Chemin.arc(Vector2(h.cx, h.cz), h.rr, u.ang, float(u.ang) - angle, maxi(3, ceili(angle * 5.0)))
				_lien(_graphe, u.noeud, v.noeud, arc, 30.0)
	# traversée de la ville d'une porte à l'autre
	for a: String in PORTES:
		for b: String in PORTES:
			if a != b:
				_lien(_graphe, a, b, grille(PORTES[a], PORTES[b]), VITESSE_VILLE)


## Rattache un point au réseau : [[id de nœud, durée, points du point au nœud]…] et le tronçon de rattachement.
static func _rattacher(p: Vector2) -> Dictionary:
	var liens: Array = []
	if en_ville(p):
		for id: String in PORTES:
			var pts := grille(sur_rue(p), PORTES[id])
			liens.append([id, longueur(pts) * 3.6 / VITESSE_VILLE, pts])
		return {"liens": liens}
	var meilleur := {}
	var d_min := INF
	for e in Reseau.principal().troncons:
		# rectangle englobant d'abord : un tronçon dont la boîte est déjà plus loin ne peut pas gagner
		var b: Rect2 = e.boite
		if p.distance_to(p.clamp(b.position, b.end)) > d_min:
			continue
		var q := (e.chemin as Chemin).projeter(p)
		if float(q.d) < d_min:
			d_min = q.d
			meilleur = {"e": e, "s": q.s}
	var ch: Chemin = meilleur.e.chemin
	var vers_b := ch.sous_chemin(meilleur.s, ch.longueur).pts
	liens.append([meilleur.e.b.id, longueur(vers_b) * 3.6 / float(meilleur.e.limite), vers_b])
	if not (meilleur.e.c as Dictionary).get("sens_unique", false):
		var vers_a := _inverse(ch.sous_chemin(0.0, meilleur.s).pts)
		liens.append([meilleur.e.a.id, longueur(vers_a) * 3.6 / float(meilleur.e.limite), vers_a])
	return {"liens": liens, "troncon": meilleur.e, "s": meilleur.s}


static func par_les_routes(depart: Vector2, arrivee: Vector2) -> PackedVector2Array:
	if _graphe.is_empty():
		_construire_graphe()
	var a := _rattacher(depart)
	var b := _rattacher(arrivee)
	var pts := PackedVector2Array([depart])
	# même tronçon : tout droit le long de la route
	if a.has("troncon") and b.has("troncon") and a.troncon.id == b.troncon.id:
		var ch: Chemin = a.troncon.chemin
		var seg := ch.sous_chemin(minf(a.s, b.s), maxf(a.s, b.s)).pts
		pts.append_array(seg if float(a.s) <= float(b.s) else _inverse(seg))
		pts.append(arrivee)
		return pts
	# Dijkstra (une cinquantaine de nœuds)
	var duree := {}
	var origine := {}   # id → [id précédent ("" : départ), points]
	var faits := {}
	for l: Array in a.liens:
		duree[l[0]] = l[1]
		origine[l[0]] = ["", l[2]]
	while true:
		var u := ""
		for id: String in duree:
			if not faits.has(id) and (u == "" or duree[id] < duree[u]):
				u = id
		if u == "":
			break
		faits[u] = true
		for l: Array in _graphe.get(u, []):
			var t: float = duree[u] + l[1]
			if t < float(duree.get(l[0], INF)):
				duree[l[0]] = t
				origine[l[0]] = [u, l[2]]
	var fin: Array = []
	var total := INF
	for l: Array in b.liens:
		var t: float = float(duree.get(l[0], INF)) + l[1]
		if t < total:
			total = t
			fin = l
	if fin.is_empty():
		pts.append(arrivee)
		return pts
	var morceaux: Array[PackedVector2Array] = [_inverse(fin[2])]
	var id: String = fin[0]
	while id != "":
		morceaux.push_front(origine[id][1])
		id = origine[id][0]
	for m in morceaux:
		for p in m:
			if pts[pts.size() - 1].distance_to(p) > 0.5:
				pts.append(p)
	pts.append(arrivee)
	return pts
