class_name VoiesRegions
extends RefCounted
## Voies de circulation des régions (js/45rn : lanes) au format de RoutesPolice.ajouter_voies : une voie est une file
## dans un sens, avec ses raccords aux carrefours, aux giratoires (par l'anneau) et ses demi-tours au bout des impasses.
## Données seules : `VoiesRegions.liste()` → [{pts: PackedVector2Array, limite (km/h), cls, genre ("rue", "raccord",
## "demi"), suivantes: [indices dans cette liste], troncon (id, "" pour un raccord)}]. Les nationales commencent aux
## portes de la ville (0, ±300) et (±300, 0) : ajouter_voies les raccorde aux rues du centre.

const PAS := 12.0

static var _liste: Array = []


static func liste() -> Array:
	if _liste.is_empty():
		_construire(Reseau.principal())
	return _liste


static func _ajouter(pts: PackedVector2Array, limite: float, cls: String, genre: String, troncon: String) -> int:
	_liste.append({"pts": pts, "limite": limite, "cls": cls, "genre": genre, "suivantes": [], "troncon": troncon})
	return _liste.size() - 1


static func _construire(r: Reseau) -> void:
	var arrivees := {}   # id de nœud → [[indice de voie, rang de la file, tronçon]…]
	var departs := {}
	for id: String in r.noeuds:
		arrivees[id] = []
		departs[id] = []
	for e in r.troncons:
		var ch: Chemin = e.chemin
		var s0 := float(e.coupe_a)
		var s1 := float(e.longueur) - float(e.coupe_b)
		# les voies s'arrêtent un peu avant le carrefour : la place du virage
		if e.a.genre == "carrefour" and not e.a.has("jonction"):
			s0 += 4.0
		if e.b.genre == "carrefour" and not e.b.has("jonction"):
			s1 -= 4.0
		if e.a.genre == "bout" and not String(e.a.id).begins_with("ville"):
			s0 += 8.0
		if e.b.genre == "bout" and not String(e.b.id).begins_with("ville"):
			s1 -= 8.0
		var rangs := {1: 0, -1: 0}
		for v: Array in e.c.voies:
			var sens: int = v[1]
			var pts := PackedVector2Array()
			for s in ch.stations(PAS, s0, s1):
				pts.append(ch.pos(s, float(v[0])))
			if sens < 0:
				pts.reverse()
			var i := _ajouter(pts, float(e.limite), e.classe, "rue", e.id)
			var de: String = e.a.id if sens > 0 else e.b.id
			var vers: String = e.b.id if sens > 0 else e.a.id
			(departs[de] as Array).append([i, rangs[sens], e.id])
			(arrivees[vers] as Array).append([i, rangs[sens], e.id])
			rangs[sens] += 1
	for id: String in r.noeuds:
		var n: Dictionary = r.noeuds[id]
		if n.genre == "branche" or id.begins_with("ville"):
			continue
		for a: Array in arrivees[id]:
			for d: Array in departs[id]:
				if a[2] != d[2]:
					_virage(a[0], d[0], "raccord")
				elif n.genre == "bout":
					_virage(a[0], d[0], "demi")
	for h in r.giratoires:
		for u: Dictionary in h.branches:
			for v: Dictionary in h.branches:
				for a: Array in arrivees[u.noeud]:
					for d: Array in departs[v.noeud]:
						# file de droite vers file de droite ; une route à une file accepte les deux files de l'autre
						if a[1] == d[1] or (arrivees[u.noeud] as Array).size() != (departs[v.noeud] as Array).size():
							_par_anneau(h, a[0], d[0])


static func _lier(a: int, raccord: int, b: int) -> void:
	(_liste[a].suivantes as Array).append(raccord)
	(_liste[raccord].suivantes as Array).append(b)


static func _bout(i: int) -> Array:
	var p: PackedVector2Array = _liste[i].pts
	return [p[p.size() - 1], (p[p.size() - 1] - p[p.size() - 2]).normalized()]


static func _debut(i: int) -> Array:
	var p: PackedVector2Array = _liste[i].pts
	return [p[0], (p[1] - p[0]).normalized()]


## Virage de la fin de la voie a au début de la voie b : courbe de Bézier tangente aux deux.
static func _virage(a: int, b: int, genre: String) -> void:
	var f := _bout(a)
	var d := _debut(b)
	var l: float = (f[0] as Vector2).distance_to(d[0])
	var k := clampf(l * (0.4 if genre == "raccord" else 1.3), 0.3, 12.0)
	var pts := Chemin.bezier(f[0], f[0] + f[1] * k, d[0] - d[1] * k, d[0], 8 if l > 1.0 else 2)
	_lier(a, _ajouter(pts, 30.0 if genre == "raccord" else 15.0, "rue", genre, ""), b)


## Traversée d'un giratoire : entrée, arc dans le sens de la marche (angles décroissants), sortie.
static func _par_anneau(h: Dictionary, a: int, b: int) -> void:
	var c := Vector2(h.cx, h.cz)
	var f := _bout(a)
	var d := _debut(b)
	# une seule file sur l'anneau : sortir de la file intérieure couperait la route à celle de l'extérieur
	var r: float = float(h.rr) + 1.0
	var a0 := (f[0] as Vector2 - c).angle() - 0.22
	var a1 := (d[0] as Vector2 - c).angle() + 0.22
	var tour := fposmod(a0 - a1, TAU)
	# même branche, ou sortie juste après l'entrée : tour complet ou petit arc
	if tour > TAU - 0.5 and absf(wrapf((f[0] as Vector2 - c).angle() - (d[0] as Vector2 - c).angle(), -PI, PI)) > 0.5:
		tour = 0.0
	var pts := PackedVector2Array([f[0]])
	pts.append_array(Chemin.arc(c, r, a0, a0 - tour, maxi(2, ceili(tour * 6.0))))
	pts.append(d[0])
	_lier(a, _ajouter(pts, 30.0, "bretelle", "raccord", ""), b)
