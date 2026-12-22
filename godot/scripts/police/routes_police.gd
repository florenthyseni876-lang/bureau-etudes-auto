class_name RoutesPolice
extends RefCounted
## Graphe routier de la police (portage de js/62n, MWPOLR) : une VOIE est une file dans un sens (ligne brisée orientée) ;
## les carrefours sont des RACCORDS entre voies (tout droit, à droite, à gauche), les impasses des demi-tours.
## Points en Vector2(x, z) ; abscisse s en mètres le long de la voie ; gauche du sens de marche (tx, tz) = (tz, −tx).
##
## API : voies ; at(v, s) → [point, tangente] ; projeter(v, p) → {s, d, lat} ; proche(p, ry, rayon) → {voie, s, d} ou {} ;
## itineraire(a, sa, b, sb) → [voies] (A*, vide si impossible) ; longueur(chemin, s0, s1) ; avancer(v, s, d) ;
## prevoir(p, ry, vitesse, t) ; fuites(p, ry, d) ; points(p, rmin, rmax, n, rng, filtre) ; vitesse(v) ; ajouter_voies().
## Les routes des régions (lot 9) se branchent avec ajouter_voies : les rues x = 0 et z = 0 y continuent.

class Voie:
	var id := 0
	var pts: PackedVector2Array
	var cum: PackedFloat32Array
	var longueur := 0.0
	var suivantes: Array[int] = []      ## indices (pas de références croisées entre objets)
	var precedentes: Array[int] = []
	var limite := 50.0                  ## km/h
	var cls := "rue"
	var genre := "rue"                  ## « rue », « raccord » ou « demi »
	var centre := false                 ## grille du centre-ville
	var sortie := false                 ## se termine au bord de la ville, là où une route de région peut continuer
	var o := 0                          ## 0 est-ouest, 1 nord-sud (feux)
	var carrefour := Vector2.INF        ## centre du carrefour au bout de la voie (feux)

const KMH := 3.6
const CASE := 40.0
const VOIE := 3.2
const BOUT := 284.0
const SORTIE := 300.0
const DEMI_CARREFOUR := 9.0

var voies: Array[Voie] = []
var _grille := {}                       ## Vector2i → indices des voies


func _init() -> void:
	_centre()
	_indexer(0)


# ═══════════ Construction ═══════════

func _nouvelle(pts: PackedVector2Array, limite: float, cls: String, genre: String) -> Voie:
	var v := Voie.new()
	v.id = voies.size()
	v.pts = pts
	v.cum = PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		v.cum.append(v.cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	v.longueur = v.cum[v.cum.size() - 1]
	v.limite = limite
	v.cls = cls
	v.genre = genre
	voies.append(v)
	return v


func _lier(a: Voie, b: Voie) -> void:
	a.suivantes.append(b.id)
	b.precedentes.append(a.id)


static func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, n: int) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		r.append((1 - t) * (1 - t) * p0 + 2 * (1 - t) * t * p1 + t * t * p2)
	return r


## Raccord entre la fin de a et le début de b, tangent aux deux.
func _raccorder(a: Voie, b: Voie, genre: String) -> void:
	var e := a.pts[a.pts.size() - 1]
	var d := b.pts[0]
	var ta: Vector2 = at(a, a.longueur)[1]
	var tb: Vector2 = at(b, 0.0)[1]
	var dist := e.distance_to(d)
	var den := ta.cross(tb)
	var pts: PackedVector2Array
	if genre == "demi":
		pts = _bezier(e, e + ta * 9.0 + (d - e) * 0.5, d, 10)
	elif absf(den) < 0.2:
		pts = PackedVector2Array([e, d])
	else:
		var k := (d - e).cross(tb) / den
		pts = _bezier(e, e + ta * k if k > 0.0 and k < dist * 1.5 else (e + d) * 0.5, d, 8)
	var r := _nouvelle(pts, minf(minf(a.limite, b.limite), 40.0), a.cls, genre)
	r.centre = a.centre and b.centre
	_lier(a, r)
	_lier(r, b)


func _centre() -> void:
	var entrees := {}       ## centre du carrefour → voies qui y arrivent
	var sorties := {}
	var impasses: Array[Voie] = []
	for o in 2:
		var axes: Array[float] = Monde.RZ if o == 0 else Monde.RX
		for c in axes:
			var libre := c == 0.0                      # ces rues continuent en nationale
			var lim := SORTIE if libre else BOUT
			var arrets: Array[float] = [-lim]
			arrets.append_array(Monde.RX if o == 0 else Monde.RZ)
			arrets.append(lim)
			for dir: int in [1, -1]:
				var lat := c + dir * VOIE if o == 0 else c - dir * VOIE
				for i in arrets.size() - 1:
					var a := arrets[i] + (0.0 if i == 0 else DEMI_CARREFOUR)
					var b := arrets[i + 1] - (0.0 if i == arrets.size() - 2 else DEMI_CARREFOUR)
					var de := a if dir > 0 else b
					var vers := b if dir > 0 else a
					var pts := PackedVector2Array([Vector2(de, lat), Vector2(vers, lat)]) if o == 0 \
						else PackedVector2Array([Vector2(lat, de), Vector2(lat, vers)])
					var v := _nouvelle(pts, 50.0, "rue", "rue")
					v.centre = true
					v.o = o
					var debut := arrets[i] if dir > 0 else arrets[i + 1]
					var fin := arrets[i + 1] if dir > 0 else arrets[i]
					if absf(fin) < 200.0:
						v.carrefour = Vector2(fin, c) if o == 0 else Vector2(c, fin)
						entrees.get_or_add(v.carrefour, []).append(v)
					elif libre:
						v.sortie = true
					else:
						impasses.append(v)
					if absf(debut) < 200.0:
						sorties.get_or_add(Vector2(debut, c) if o == 0 else Vector2(c, debut), []).append(v)
	for cle: Vector2 in entrees:
		for e: Voie in entrees[cle]:
			for s: Voie in sorties[cle]:
				var te: Vector2 = at(e, e.longueur)[1]
				var ts: Vector2 = at(s, 0.0)[1]
				if te.dot(ts) >= -0.5:
					_raccorder(e, s, "raccord")
	# impasses : demi-tour vers la file d'en face
	var rues := voies.filter(func(v: Voie) -> bool: return v.genre == "rue")
	for v in impasses:
		for w: Voie in rues:
			if w != v and w.pts[0].distance_to(v.pts[1]) < VOIE * 2.0 + 1.0:
				_raccorder(v, w, "demi")
				break


## Ajoute les voies des régions : [{pts: [Vector2], limite, cls, genre, suivantes: [indices dans cette liste]}] ; les
## bouts de rue du centre et les débuts de route à moins de 30 m, dans le même sens, sont raccordés dans les deux sens.
func ajouter_voies(liste: Array) -> void:
	var base := voies.size()
	for l: Dictionary in liste:
		_nouvelle(PackedVector2Array(l.pts), float(l.get("limite", 50.0)), str(l.get("cls", "rue")), str(l.get("genre", "rue")))
	for i in liste.size():
		for k: int in liste[i].get("suivantes", []):
			_lier(voies[base + i], voies[base + k])
	var bouts := voies.filter(func(v: Voie) -> bool: return v.genre == "rue" and v.suivantes.is_empty())
	var debuts := voies.filter(func(v: Voie) -> bool: return v.genre == "rue" and v.precedentes.is_empty())
	for a: Voie in bouts:
		var e: Vector2 = a.pts[a.pts.size() - 1]
		var ta: Vector2 = at(a, a.longueur)[1]
		var best: Voie = null
		for b: Voie in debuts:
			if b.centre == a.centre or b.pts[0].distance_to(e) > 30.0 or ta.dot(at(b, 0.0)[1]) < 0.3:
				continue
			if best == null or b.pts[0].distance_to(e) < best.pts[0].distance_to(e):
				best = b
		if best:
			_raccorder(a, best, "raccord")
	_indexer(base)


func _indexer(depuis: int) -> void:
	for id in range(depuis, voies.size()):
		var p := voies[id].pts
		for i in p.size() - 1:
			var n := maxi(1, ceili(p[i].distance_to(p[i + 1]) / (CASE * 0.5)))
			for k in n + 1:
				var q := p[i].lerp(p[i + 1], float(k) / n)
				var l: Array = _grille.get_or_add(Vector2i(floori(q.x / CASE), floori(q.y / CASE)), [])
				if l.is_empty() or l[l.size() - 1] != id:
					l.append(id)


# ═══════════ Requêtes ═══════════

## [point, tangente unitaire] à l'abscisse s.
func at(v: Voie, s: float) -> Array:
	var i := clampi(v.cum.bsearch(s, false) - 1, 0, v.pts.size() - 2)
	var a := v.pts[i]
	var b := v.pts[i + 1]
	var l := maxf(v.cum[i + 1] - v.cum[i], 0.0001)
	return [a.lerp(b, clampf((s - v.cum[i]) / l, 0.0, 1.0)), (b - a) / l]


## Point de la voie le plus proche de p : {s, d, lat} (lat > 0 : p est à gauche du sens de marche).
func projeter(v: Voie, p: Vector2) -> Dictionary:
	var best := {"s": 0.0, "d": 1e9, "lat": 0.0}
	for i in v.pts.size() - 1:
		var a := v.pts[i]
		var ab := v.pts[i + 1] - a
		var k := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var q := a + ab * k
		var d := q.distance_to(p)
		if d < best.d:
			best = {"s": v.cum[i] + k * ab.length(), "d": d, "lat": (p - q).cross(ab.normalized())}
	return best


func _autour(p: Vector2, r: float) -> Array[Voie]:
	var vus := {}
	for i in range(floori((p.x - r) / CASE), floori((p.x + r) / CASE) + 1):
		for k in range(floori((p.y - r) / CASE), floori((p.y + r) / CASE) + 1):
			for id: int in _grille.get(Vector2i(i, k), []):
				vus[id] = true
	var res: Array[Voie] = []
	for id: int in vus:
		res.append(voies[id])
	return res


## Voie la plus proche ; si ry est donné, dans le sens de ry ; `rues` : sans les virages des carrefours. {voie, s, d} ou {}.
func proche(p: Vector2, ry := NAN, rayon := 20.0, rues := false) -> Dictionary:
	var best := {}
	for v in _autour(p, rayon):
		if rues and v.genre != "rue":
			continue
		var q := projeter(v, p)
		if q.d > rayon:
			continue
		var score: float = q.d + (6.0 if v.genre == "demi" else 0.0)
		if not is_nan(ry):
			var alignement := Vector2(sin(ry), cos(ry)).dot(at(v, q.s)[1])
			if alignement < -0.2:
				continue
			score += (1.0 - alignement) * 6.0
		if best.is_empty() or score < best.score:
			best = {"voie": v, "s": q.s, "d": q.d, "score": score}
	return best


static func vitesse(v: Voie) -> float:
	return maxf(6.0, minf(v.limite, 130.0) / KMH)


static func longueur(chemin: Array, s0: float, s1: float) -> float:
	if chemin.is_empty():
		return 1e9
	if chemin.size() == 1:
		return maxf(0.0, s1 - s0)
	var l: float = chemin[0].longueur - s0 + s1
	for i in range(1, chemin.size() - 1):
		l += chemin[i].longueur
	return l


## Itinéraire le plus rapide (A*, coût = temps de parcours) : voies de a à b comprises ; [] s'il n'y en a pas.
func itineraire(a: Voie, sa: float, b: Voie, sb: float) -> Array:
	if a == b and sb >= sa - 1.0:
		return [a]
	var cible: Vector2 = at(b, sb)[0]
	var vmax := 130.0 / KMH
	var cout := {a.id: (a.longueur - sa) / vitesse(a)}
	var parent := {}
	var cout_but := INF
	var ouverts: Array = [[cout[a.id], cout[a.id], a.id]]      # [f, g, voie], trié du plus grand au plus petit
	var compare := func(x: Array, y: Array) -> bool: return x[0] > y[0]
	var etapes := 0
	while not ouverts.is_empty() and etapes < 6000:
		etapes += 1
		var n: Array = ouverts.pop_back()
		if n[0] >= cout_but:
			break
		if n[1] > cout[n[2]] + 1e-6:
			continue
		for id in voies[n[2]].suivantes:
			var w := voies[id]
			if w == b:
				var gb: float = n[1] + sb / vitesse(w)
				if gb < cout_but:
					cout_but = gb
					parent[-1] = n[2]
				if b == a:
					continue
			var g: float = n[1] + w.longueur / vitesse(w) + (8.0 if w.genre == "demi" else 0.0)
			if cout.has(id) and cout[id] <= g:
				continue
			cout[id] = g
			parent[id] = n[2]
			var e := [g + w.pts[w.pts.size() - 1].distance_to(cible) / vmax, g, id]
			ouverts.insert(ouverts.bsearch_custom(e, compare), e)
	if not parent.has(-1):
		return []
	var chemin: Array = [b]
	var k: int = parent[-1]
	var garde := 0
	while k != a.id and garde < 2000:
		chemin.push_front(voies[k])
		k = parent[k]
		garde += 1
	chemin.push_front(a)
	return chemin


## Voie suivante la plus dans l'axe (le conducteur va le plus souvent tout droit) ; null au bout.
func tout_droit(v: Voie) -> Voie:
	var t: Vector2 = at(v, v.longueur)[1]
	var best: Voie = null
	var score := -INF
	for id in v.suivantes:
		var w := voies[id]
		var fin: Vector2 = at(voies[w.suivantes[0]], 4.0)[1] if w.genre == "raccord" and not w.suivantes.is_empty() else at(w, minf(w.longueur, 12.0))[1]
		var sc := t.dot(fin) - (3.0 if w.genre == "demi" else 0.0)
		if sc > score:
			score = sc
			best = w
	return best


## Point situé d mètres plus loin (d < 0 : en arrière) en suivant l'axe : {voie, s, p, t, chemin}.
func avancer(voie: Voie, s: float, d: float) -> Dictionary:
	var v := voie
	var pos := s + d
	var chemin: Array = [v]
	var garde := 0
	while pos > v.longueur and garde < 80:
		garde += 1
		var w := tout_droit(v)
		if w == null:
			pos = v.longueur
			break
		pos -= v.longueur
		v = w
		chemin.append(v)
	while pos < 0.0 and garde < 80:
		garde += 1
		# la voie d'arrivée la plus dans l'axe (et non une rue latérale)
		var avant: Voie = null
		var score := -INF
		var sens: Vector2 = at(v, 0.0)[1]
		for id in v.precedentes:
			var alignement := sens.dot(at(voies[id], 0.0)[1])
			if voies[id].genre != "demi" and alignement > score:
				score = alignement
				avant = voies[id]
		if avant == null:
			pos = 0.0
			break
		v = avant
		pos += v.longueur
		chemin.push_front(v)
	var q := at(v, pos)
	return {"voie": v, "s": pos, "p": q[0], "t": q[1], "chemin": chemin}


## Position probable dans t secondes ; {} hors route.
func prevoir(p: Vector2, ry: float, v: float, t: float) -> Dictionary:
	var q := proche(p, ry, 16.0)
	return {} if q.is_empty() else avancer(q.voie, q.s, maxf(0.0, v) * t)


## Points d'appui des barrages : un par sortie du prochain carrefour, à environ d mètres devant.
func fuites(p: Vector2, ry: float, d: float) -> Array:
	var q := proche(p, ry, 16.0)
	if q.is_empty():
		return []
	var v: Voie = q.voie
	var reste: float = v.longueur - q.s
	var garde := 0
	while v.suivantes.size() == 1 and garde < 40 and reste < 400.0:
		garde += 1
		v = voies[v.suivantes[0]]
		reste += v.longueur
	var res := []
	for id in v.suivantes:
		var w := voies[id]
		if w.genre == "demi":
			continue
		var route := voies[w.suivantes[0]] if w.genre == "raccord" and not w.suivantes.is_empty() else w
		var d0 := maxf(25.0, d - reste - (0.0 if route == w else w.longueur))
		var r := avancer(route, 0.0, minf(d0, maxf(25.0, route.longueur - 15.0)))
		if r.voie.genre == "rue" and r.s > 12.0:
			res.append(r)
	return res


## n points au hasard sur les voies entre rmin et rmax de p : [{voie, s, p, t}].
func points(p: Vector2, rmin: float, rmax: float, n: int, rng: RandomNumberGenerator, filtre := Callable()) -> Array:
	var candidates: Array[Voie] = []
	for v in _autour(p, rmax):
		if v.genre == "rue" and v.longueur >= 25.0 and (not filtre.is_valid() or filtre.call(v)):
			candidates.append(v)
	var res := []
	if candidates.is_empty():
		return res
	for essai in n * 12:
		if res.size() >= n:
			break
		var v := candidates[rng.randi() % candidates.size()]
		var s := 8.0 + rng.randf() * (v.longueur - 16.0)
		var q := at(v, s)
		var d := p.distance_to(q[0])
		if d >= rmin and d <= rmax:
			res.append({"voie": v, "s": s, "p": q[0], "t": q[1]})
	return res
