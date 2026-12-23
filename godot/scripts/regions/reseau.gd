class_name Reseau
extends RefCounted
## Réseau routier des régions (js/45rn : nœuds, tronçons, giratoires, requêtes ; js/45ra : autoroute, nationales,
## échangeurs). Un tronçon est un Chemin entre deux nœuds (points de passage arrondis), d'une classe de route.
##
## API : Reseau.principal() (le réseau construit à la première demande : autoroute A1 à A4, nationales RN1 à RN5,
## échangeurs C, B, E, P, V, M, puis les routes des régions), troncons, noeuds, giratoires, troncon(id),
## plus_proche(x, z, marge) → {troncon, s, o, demi, classe} ou {}, limite(x, z) (km/h ou -1), giratoire(id).

## js/45rn : CLS — demi : demi-largeur de la plate-forme ; voies : [décalage (à droite du sens a → b), sens] ;
## degage : demi-largeur à dégager dans un carrefour.
const CLASSES := {
	"autoroute": {"limite": 130, "demi": 12.6, "degage": 12.6, "voies": [[4.35, 1], [7.85, 1], [-4.35, -1], [-7.85, -1]], "nom": "Autoroute"},
	"nationale": {"limite": 80, "demi": 4.4, "degage": 4.6, "voies": [[1.7, 1], [-1.7, -1]], "nom": "Route nationale"},
	"dep": {"limite": 80, "demi": 3.6, "degage": 4.0, "voies": [[1.5, 1], [-1.5, -1]], "nom": "Route départementale"},
	"rue": {"limite": 50, "demi": 6.1, "degage": 6.1, "voies": [[1.8, 1], [-1.8, -1]], "nom": "Rue"},
	"chemin": {"limite": 30, "demi": 2.4, "degage": 2.8, "voies": [[1.1, 1], [-1.1, -1]], "nom": "Chemin"},
	"bretelle": {"limite": 70, "demi": 4.4, "degage": 4.4, "voies": [[0.0, 1]], "nom": "Bretelle", "sens_unique": true},
}
const RI := 26.0   ## giratoires (js/45ra) : rayon de l'îlot
const RO := 38.0   ## rayon extérieur de l'anneau

## js/45ra : HUBS (échangeurs de plain-pied : giratoires) et leurs branches (angles).
const ECHANGEURS := {
	"C": {"nom": "Échangeur Centre", "cx": 0.0, "cz": 430.0, "branches": {"N": -PI / 2, "E": 0.0, "S": PI / 2, "SW": 3 * PI / 4, "W": PI}},
	"B": {"nom": "Échangeur Les Pins", "cx": 0.0, "cz": 1050.0, "branches": {"N": -PI / 2, "NW": -3 * PI / 4, "S": PI / 2}},
	"E": {"nom": "Échangeur Est", "cx": 780.0, "cz": 430.0, "branches": {"W": PI, "E": 0.0, "N": -PI / 2, "NW": -3 * PI / 4}},
	"P": {"nom": "Échangeur Port-Neuf", "cx": 1500.0, "cz": 430.0, "branches": {"W": PI, "E": 0.0}},
	"V": {"nom": "Échangeur Valcombe", "cx": -1050.0, "cz": 430.0, "branches": {"E": 0.0, "W": PI, "N": -PI / 2}},
	"M": {"nom": "Échangeur Montagne", "cx": 780.0, "cz": -950.0, "branches": {"S": PI / 2, "N": -PI / 2, "W": PI}},
}

static var _principal: Reseau

var noeuds := {}                 ## id → {id, x, z, genre ("carrefour", "bout", "branche"), degage, troncons: [identifiants]}
var troncons: Array[Dictionary] = []
var giratoires: Array[Dictionary] = []
var _par_id := {}


static func principal() -> Reseau:
	if _principal == null:
		_principal = Reseau.new()
		_principal._autoroute()
		RegionPins.routes(_principal)
		RegionPort.routes(_principal)
		RegionValcombe.routes(_principal)
		RegionMontagne.routes(_principal)
		_principal._finir()
	return _principal


func noeud(id: String, x: float, z: float, genre: String = "carrefour") -> Dictionary:
	var n := {"id": id, "x": x, "z": z, "genre": genre, "degage": 0.0, "troncons": []}
	noeuds[id] = n
	return n


## Tronçon de a à b (js/45rn : net.edge) : o = {classe, via: [Vector2…], nom, limite, glissieres, arrondi, debut_a,
## surface_a (mètres dessinés par un autre module au début : raccord avec la ville)}.
func troncon(id: String, a: String, b: String, o: Dictionary = {}) -> Dictionary:
	var A: Dictionary = noeuds[a]
	var B: Dictionary = noeuds[b]
	var classe: String = o.get("classe", "rue")
	var c: Dictionary = CLASSES[classe]
	var p := PackedVector2Array([Vector2(A.x, A.z)])
	for v: Vector2 in o.get("via", []):
		p.append(v)
	p.append(Vector2(B.x, B.z))
	if o.has("arrondi"):
		p = Chemin.arrondir(p, o.arrondi)
	var ch := Chemin.new(p)
	var t := {"id": id, "a": A, "b": B, "classe": classe, "c": c, "chemin": ch, "longueur": ch.longueur,
		"coupe_a": float(o.get("coupe_a", 0.0 if A.genre == "branche" else c.degage)),
		"coupe_b": float(o.get("coupe_b", 0.0 if B.genre == "branche" else c.degage)),
		"nom": o.get("nom", c.nom), "limite": int(o.get("limite", c.limite)), "glissieres": bool(o.get("glissieres", false)),
		"surface_a": float(o.get("surface_a", 0.0)), "trous_glissieres": o.get("trous_glissieres", {})}
	var x0 := INF
	var z0 := INF
	var x1 := -INF
	var z1 := -INF
	for q in p:
		x0 = minf(x0, q.x)
		z0 = minf(z0, q.y)
		x1 = maxf(x1, q.x)
		z1 = maxf(z1, q.y)
	var m: float = float(c.demi) + 3.0
	t.boite = Rect2(x0 - m, z0 - m, x1 - x0 + 2 * m, z1 - z0 + 2 * m)
	# les nœuds ne gardent que les identifiants : nœud et tronçon ne se contiennent pas l'un l'autre
	(A.troncons as Array).append(id)
	(B.troncons as Array).append(id)
	troncons.append(t)
	_par_id[id] = t
	return t


func troncon_id(id: String) -> Dictionary:
	return _par_id.get(id, {})


static func id_branche(h: String, cote: String) -> String:
	return "h%s_%s" % [h, cote]


func giratoire(id: String) -> Dictionary:
	for g in giratoires:
		if g.id == id:
			return g
	return {}


## js/45ra : échangeurs, entrées de ville, autoroute A1 à A4, nationales RN1 à RN5.
func _autoroute() -> void:
	for k: String in ECHANGEURS:
		var h: Dictionary = ECHANGEURS[k]
		var branches: Array = []
		for cote: String in h.branches:
			var ang: float = h.branches[cote]
			var p := Vector2(h.cx, h.cz) + Vector2(cos(ang), sin(ang)) * (RO - 3.0)
			noeud(id_branche(k, cote), p.x, p.y, "branche")
			branches.append({"ang": ang, "noeud": id_branche(k, cote)})
		giratoires.append({"id": k, "nom": h.nom, "cx": h.cx, "cz": h.cz, "ri": RI, "ro": RO, "rr": (RI + RO) * 0.5, "branches": branches})
	noeud("villeS", 0, 300, "bout")
	noeud("villeE", 300, 0, "bout")
	noeud("villeW", -300, 0, "bout")
	noeud("villeN", 0, -300, "bout")
	var hn := Reseau.id_branche
	troncon("A1", hn.call("C", "S"), hn.call("B", "N"), {"classe": "autoroute", "nom": "A1", "via": [Vector2(0, 650), Vector2(50, 760), Vector2(50, 860), Vector2(0, 960)], "arrondi": 280.0})
	troncon("A2a", hn.call("C", "E"), hn.call("E", "W"), {"classe": "autoroute", "nom": "A2", "trous_glissieres": {1: [Vector2(345, 568)], -1: [Vector2(385, 525)]}})
	troncon("A2b", hn.call("E", "E"), hn.call("P", "W"), {"classe": "autoroute", "nom": "A2"})
	troncon("A3", hn.call("C", "W"), hn.call("V", "E"), {"classe": "autoroute", "nom": "A3", "via": [Vector2(-400, 430), Vector2(-600, 500), Vector2(-800, 500), Vector2(-900, 430)], "arrondi": 250.0})
	troncon("A4", hn.call("E", "N"), hn.call("M", "S"), {"classe": "autoroute", "nom": "A4", "via": [Vector2(780, 100), Vector2(850, -120), Vector2(850, -520), Vector2(780, -740)], "arrondi": 400.0})
	troncon("RN1", "villeS", hn.call("C", "N"), {"classe": "nationale", "nom": "RN1", "coupe_a": 0.0, "surface_a": 40.0})
	troncon("RN2", "villeE", hn.call("E", "NW"), {"classe": "nationale", "nom": "RN2", "via": [Vector2(560, 0), Vector2(680, 120), Vector2(700, 300), Vector2(730, 380)], "arrondi": 120.0, "coupe_a": 0.0, "surface_a": 40.0})
	troncon("RN3", "villeW", hn.call("V", "N"), {"classe": "nationale", "nom": "RN3", "via": [Vector2(-900, 0), Vector2(-1050, 150)], "arrondi": 150.0, "coupe_a": 0.0, "surface_a": 40.0})
	troncon("RN4", hn.call("C", "SW"), hn.call("B", "NW"), {"classe": "nationale", "nom": "RN4", "via": [Vector2(-90, 520), Vector2(-150, 600), Vector2(-150, 880), Vector2(-90, 960)], "arrondi": 80.0})
	troncon("RN5", "villeN", hn.call("M", "W"), {"classe": "nationale", "nom": "RN5", "via": [Vector2(0, -360), Vector2(70, -420), Vector2(160, -455), Vector2(260, -480), Vector2(300, -620), Vector2(450, -700),
		Vector2(520, -860), Vector2(620, -950)], "arrondi": 60.0, "glissieres": true, "coupe_a": 0.0, "surface_a": 40.0, "trous_glissieres": {1: [Vector2(0, 70)], -1: [Vector2(0, 70)]}})


## js/45rn finish : simple jonction de deux tronçons (pas un carrefour) : les chaussées se rejoignent bord à bord.
func _finir() -> void:
	for id: String in noeuds:
		var n: Dictionary = noeuds[id]
		var t: Array = (n.troncons as Array).map(func(i: String) -> Dictionary: return _par_id[i])
		if n.genre == "carrefour" and t.size() == 2:
			for e: Dictionary in t:
				if e.a == n:
					e.coupe_a = 0.0
				if e.b == n:
					e.coupe_b = 0.0
			n.jonction = true
			n.degage = minf(float(t[0].c.demi), float(t[1].c.demi))
		elif n.genre == "carrefour" and t.size() >= 3:
			var d := 0.0
			for e: Dictionary in t:
				d = maxf(d, float(e.c.degage))
			n.degage = d


## Route la plus proche du point (dans la plate-forme, + marge) : {troncon, s, o, demi, classe} ; giratoires compris
## ({giratoire, classe: "anneau"}). {} hors des routes.
func plus_proche(x: float, z: float, marge: float = 0.0) -> Dictionary:
	var p := Vector2(x, z)
	# l'anneau d'abord : les branches s'arrêtent à son bord
	for g in giratoires:
		var r := p.distance_to(Vector2(g.cx, g.cz))
		if r < float(g.ro) and r > float(g.ri) - 1.0:
			return {"giratoire": g, "classe": "anneau", "demi": 6.0}
	var meilleur := {}
	var ao_min := INF
	for e in troncons:
		if not (e.boite as Rect2).grow(marge).has_point(p):
			continue
		var q := (e.chemin as Chemin).projeter(p)
		var ao := absf(float(q.o))
		if ao > float(e.c.demi) + marge:
			continue
		if ao < ao_min:
			ao_min = ao
			meilleur = {"troncon": e, "s": q.s, "o": q.o, "demi": e.c.demi, "classe": e.classe}
	if meilleur.is_empty():
		for g in giratoires:
			var d := p.distance_to(Vector2(g.cx, g.cz))
			if d < float(g.ro) + marge and d > float(g.ri) - 1.0 - marge:
				return {"giratoire": g, "classe": "anneau", "demi": 6.0}
	return meilleur


const ACCOTEMENT := 12.0   ## m : mordre sur l'herbe le long de l'autoroute ne fait pas passer à 50 km/h

## Limitation de vitesse (km/h) de la route sous le point, ou de celle que l'on longe ; −1 hors des routes des régions.
func limite(x: float, z: float) -> int:
	var q := plus_proche(x, z)
	if q.is_empty():
		q = plus_proche(x, z, ACCOTEMENT)
		if q.is_empty() or q.classe == "anneau":
			return -1
	if q.classe == "anneau":
		return 30
	return int(q.troncon.limite)
