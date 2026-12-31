class_name Monde
extends RefCounted
## Plan de la ville (version web : js/40-meca-monde.js, tableau ZD et makeZone) : rues, zones (bâtiments), portes,
## ponts des garages, établis, étagères, comptoirs. Données pures, sans scène : utilisables partout, même dans les tests.
##
## Repère (le même que la version web) : x vers l'est, z vers le sud (« nord » = z négatif), y vers le haut, mètres.
## Un cap `ry` est l'angle du vecteur avant : avant = (sin ry, cos ry) ; ry = 0 regarde vers +z.
##
## API (équivalent de MW.zone, MW.zones, MW.zoneAt, MW.streets) :
##   Monde.zone(id) -> Dictionary            zone par identifiant ({} si inconnue)
##   Monde.zones() -> Array[Dictionary]       toutes les zones, dans l'ordre de la version web
##   Monde.zone_en(x, z) -> Dictionary        zone contenant le point ({} sinon ; 5 m de parvis autour des bâtiments sans intérieur)
##   Monde.loc(zone, u, v) -> Vector3         point du repère de la zone (u le long de la façade, v vers l'intérieur depuis la porte)
##   Monde.RX, Monde.RZ, Monde.RUES, Monde.DEMI_MONDE
##
## Champs d'une zone : id, nom, court, type, x, z (CENTRE), w (est-ouest), d (nord-sud), cote ("N", "S", "E", "W" : côté
## de la porte), H (hauteur), mur, toit, enseigne, texte (Color), interieur, np (ponts), immo, tune, ry (cap d'une voiture
## qui entre), n (Vector2 : direction de la porte vers l'intérieur), entree (Vector2 : milieu de la porte, sur le mur),
## porte (Vector2 : point d'interaction devant l'entrée, dehors). Garages : ponts (Array de {x, z, ry}), etabli, etagere,
## accueil (Vector2 : centres des objets).

const RX: Array[float] = [-150.0, 0.0, 150.0]     ## rues nord-sud (x constant)
const RZ: Array[float] = [-150.0, 0.0, 150.0]     ## rues est-ouest (z constant)
const DEMI_MONDE := 290.0                          ## limites de la ville : ±290 m (js/40 : HALF)
const ETENDUE_RUES := 300.0                        ## les rues vont de −300 à +300 m (js/45b : E)
const RUES := {
	"ns": ["Avenue du Vallon", "Avenue Centrale", "Avenue de l'Esplanade"],
	"ew": ["Rue des Ateliers", "Rue Principale", "Rue du Commerce"],
}
const DEMI_CHAUSSEE := 7.0        ## chaussée de 14 m (js/45b : asph 14)
const BORD_TROTTOIR := 10.0       ## trottoirs de 7 à 10 m de l'axe (js/45b : walk centré à 8,5, large de 3)

## Côté de la porte → direction de la porte vers l'intérieur (js/40 : SIDES).
const COTES := {"N": Vector2(0, 1), "S": Vector2(0, -1), "E": Vector2(-1, 0), "W": Vector2(1, 0)}

## js/40 : ZD (même ordre, mêmes valeurs). Couleurs en 0xRRGGBB ; toit -1 = pas de toit.
const _ZD: Array[Dictionary] = [
	{"id": "appart", "nom": "Votre studio", "court": "Studio", "type": "logement", "x": -30.0, "z": 19.0, "w": 20.0, "d": 14.0, "cote": "N", "H": 6.5, "mur": 0xc9b8a0, "toit": 0x7a4a3a, "enseigne": 0x4a5a78, "texte": 0xffffff},
	{"id": "garage1", "nom": "Garage du Coin", "court": "Garage du Coin", "type": "garage", "x": -72.0, "z": 22.0, "w": 26.0, "d": 20.0, "cote": "N", "H": 5.4, "mur": 0x8a96a3, "toit": 0x4a5560, "enseigne": 0xe86a1c, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0x6a6e72},
	{"id": "pieces", "nom": "Pièces Auto Express", "court": "Pièces Auto", "type": "magasin", "x": 22.0, "z": 20.0, "w": 22.0, "d": 16.0, "cote": "N", "H": 6.0, "mur": 0xe3d9b0, "toit": 0x8a3030, "enseigne": 0xf0c020, "texte": 0x1a1a1a},
	{"id": "concess", "nom": "Occasions du Marché", "court": "Occasions", "type": "occasion", "x": 66.0, "z": 21.0, "w": 26.0, "d": 18.0, "cote": "N", "H": 6.0, "mur": 0xd7c0e0, "toit": 0x5a3a70, "enseigne": 0x7a3aa0, "texte": 0xffffff},
	{"id": "garage2", "nom": "Atelier Ventoux Automobiles", "court": "Ventoux", "type": "garage", "x": -78.0, "z": -28.0, "w": 36.0, "d": 32.0, "cote": "S", "H": 6.0, "mur": 0xe8ecf0, "toit": 0x3a5a8a, "enseigne": 0x2a5db0, "texte": 0xffffff, "interieur": true, "np": 3, "sol": 0x8a8f95},
	{"id": "garage3", "nom": "Maison Aurèle", "court": "Maison Aurèle", "type": "garage", "x": 50.0, "z": -28.0, "w": 34.0, "d": 32.0, "cote": "S", "H": 6.4, "mur": 0xf3ecdc, "toit": 0x2a2a30, "enseigne": 0x1c1c22, "texte": 0xe6c46a, "interieur": true, "np": 3, "sol": 0xe9e4d8},
	{"id": "garage4", "nom": "Scuderia Brivio", "court": "Scuderia Brivio", "type": "garage", "x": 110.0, "z": -26.0, "w": 30.0, "d": 28.0, "cote": "S", "H": 5.8, "mur": 0x7a2a2a, "toit": 0x2a2a2a, "enseigne": 0xc01818, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0x4a4a4e},
	{"id": "ecole", "nom": "Centre de formation automobile", "court": "Formation", "type": "ecole", "x": -70.0, "z": 124.0, "w": 34.0, "d": 24.0, "cote": "S", "H": 8.0, "mur": 0xc7d8b8, "toit": 0x4a6a3a, "enseigne": 0x2f7a3a, "texte": 0xffffff},
	{"id": "banque", "nom": "Banque du Quartier", "court": "Banque", "type": "banque", "x": -30.0, "z": 125.0, "w": 22.0, "d": 22.0, "cote": "S", "H": 9.0, "mur": 0xd4d8de, "toit": 0x1f3558, "enseigne": 0x1f3558, "texte": 0xffffff},
	{"id": "bureau", "nom": "Centre technique", "court": "Centre technique", "type": "bureau", "x": 80.0, "z": 122.0, "w": 40.0, "d": 30.0, "cote": "S", "H": 11.0, "mur": 0xb8c8d6, "toit": 0x45586a, "enseigne": 0x1f7f8f, "texte": 0xffffff},
	{"id": "terrain", "nom": "Terrain industriel à vendre", "court": "Terrain à vendre", "type": "terrain", "x": -184.0, "z": 70.0, "w": 44.0, "d": 36.0, "cote": "E", "H": 1.5, "mur": 0xc88a2a, "toit": -1, "enseigne": 0xd8741a, "texte": 0xffffff, "interieur": true, "np": 0, "sol": 0x9a8a6a},
	{"id": "loge1", "nom": "Maison de ville", "court": "Maison de ville", "type": "logement", "x": -115.0, "z": 131.5, "w": 12.0, "d": 10.0, "cote": "S", "H": 6.0, "mur": 0xe9d8b8, "toit": 0x8a4a3a, "enseigne": 0x3a5a7a, "texte": 0xffffff, "immo": true},
	{"id": "loge2", "nom": "Appartement du Centre", "court": "Appartement", "type": "logement", "x": 35.0, "z": 130.5, "w": 16.0, "d": 12.0, "cote": "S", "H": 10.0, "mur": 0xd8cfc0, "toit": 0x5a5a60, "enseigne": 0x6a4a8a, "texte": 0xffffff, "immo": true},
	{"id": "loge3", "nom": "Pavillon avec garage", "court": "Pavillon", "type": "logement", "x": -100.0, "z": 169.0, "w": 14.0, "d": 11.0, "cote": "N", "H": 6.5, "mur": 0xf0e6d0, "toit": 0x9a5a3a, "enseigne": 0x2f7a5a, "texte": 0xffffff, "immo": true},
	{"id": "loge4", "nom": "Villa des Hauts", "court": "Villa", "type": "logement", "x": -35.0, "z": -21.5, "w": 22.0, "d": 16.0, "cote": "S", "H": 7.5, "mur": 0xf4f0e6, "toit": 0x4a4a52, "enseigne": 0x1c1c22, "texte": 0xe6c46a, "immo": true},
	{"id": "garage5", "nom": "Atelier de la Rue Basse", "court": "Rue Basse", "type": "garage", "x": -112.0, "z": 22.5, "w": 22.0, "d": 18.0, "cote": "N", "H": 5.2, "mur": 0x9aa59a, "toit": 0x4a5a4a, "enseigne": 0x2f8a4a, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0x70746e, "immo": true},
	{"id": "garage6", "nom": "Garage Delmas et Fils", "court": "Garage Delmas", "type": "garage", "x": 110.0, "z": 25.5, "w": 30.0, "d": 24.0, "cote": "N", "H": 5.8, "mur": 0xc9c0b0, "toit": 0x6a4a2a, "enseigne": 0xd8841a, "texte": 0xffffff, "interieur": true, "np": 3, "sol": 0x7a7a78, "immo": true},
	{"id": "tune1", "nom": "Prépa Vallon · sport et rallye", "court": "Prépa Vallon", "type": "garage", "x": -60.0, "z": -125.0, "w": 30.0, "d": 26.0, "cote": "N", "H": 5.8, "mur": 0x3a3d44, "toit": 0x1a1c20, "enseigne": 0xe8a020, "texte": 0x111111, "interieur": true, "np": 2, "sol": 0x3a3c40, "tune": "sport"},
	{"id": "tune2", "nom": "Atelier Éclat · style et carrosserie", "court": "Atelier Éclat", "type": "garage", "x": 60.0, "z": -175.0, "w": 30.0, "d": 26.0, "cote": "S", "H": 5.8, "mur": 0xe9e3f0, "toit": 0x4a2a70, "enseigne": 0x8a2ad0, "texte": 0xffffff, "interieur": true, "np": 2, "sol": 0xcfd0d8, "tune": "style"},
	{"id": "garage7", "nom": "Grand Garage de l'Esplanade", "court": "Grand Garage", "type": "garage", "x": 70.0, "z": 178.5, "w": 44.0, "d": 30.0, "cote": "N", "H": 6.6, "mur": 0xdfe3e8, "toit": 0x2a3a4a, "enseigne": 0x1a6a9a, "texte": 0xffffff, "interieur": true, "np": 4, "sol": 0x8a8f95, "immo": true},
	{"id": "usine1", "nom": "Atelier de fabrication Marchand", "court": "Atelier fabrication", "type": "usine", "x": -178.5, "z": -40.0, "w": 30.0, "d": 24.0, "cote": "E", "H": 8.0, "mur": 0xb8b8b0, "toit": 0x5a5f66, "enseigne": 0xc86a1a, "texte": 0xffffff, "immo": true},
	{"id": "usine2", "nom": "Grande usine du Vallon", "court": "Grande usine", "type": "usine", "x": -191.5, "z": -95.0, "w": 56.0, "d": 36.0, "cote": "E", "H": 11.0, "mur": 0xa8b0b8, "toit": 0x4a5058, "enseigne": 0x1a4a8a, "texte": 0xffffff, "immo": true},
]

## js/45k : LOTS (concessions « vitrine » du centre-ville, ajoutées par MW.addZone) et js/42d : noms et couleurs.
## W = largeur le long de la rue, Dp = profondeur ; la porte est celle du hall (calculée par _concession).
const CONCESSIONS: Array[Dictionary] = [
	{"id": "concess_rd", "nom": "Vallon Automobiles · Rivancel Carpata", "court": "Rivancel Carpata", "x": -27.0, "z": -85.0, "W": 44.0, "Dp": 33.0, "cote": "E",
		"marques": "RIVANCEL · CARPATA", "fond": 0xf2c200, "texte": 0x1c1c1c, "bande": 0x2a2c30,
		"hall": [0xe8a020, 0xe9e9e4, 0x3a7a9a], "expo": [0x3a6a3a, 0x8a8f98, 0x2a4a8a, 0xd4d4d0]},
	{"id": "concess_pc", "nom": "Grand Garage Central · Montbel Javelle", "court": "Montbel Javelle", "x": 27.0, "z": 78.0, "W": 44.0, "Dp": 33.0, "cote": "W",
		"marques": "MONTBEL · JAVELLE", "fond": 0x16285a, "texte": 0xffffff, "bande": 0x16285a,
		"hall": [0xd8a020, 0x202428, 0x9a2a2a], "expo": [0x2a5a9a, 0xc02a2a, 0xe0e0e0, 0x8a8f98]},
	{"id": "concess2", "nom": "Auto Plus · Wolfen Ringel", "court": "Wolfen Ringel", "x": -95.0, "z": 1474.0, "W": 44.0, "Dp": 34.0, "cote": "N",
		"marques": "WOLFEN · RINGEL", "fond": 0x13305e, "texte": 0xffffff, "bande": 0x2a2c30, "region": "banlieue",
		"hall": [0xd8d8d4, 0x2a4a7a, 0x202428], "expo": [0xc02a2a, 0x8a8f98, 0xe0e0e0, 0x3a6a9a]},
	{"id": "concess_bm", "nom": "Prestige des Pins · Isarwerk Sternau", "court": "Isarwerk Sternau", "x": 40.0, "z": 1215.0, "W": 44.0, "Dp": 33.0, "cote": "W",
		"marques": "ISARWERK · STERNAU", "fond": 0x1c1e22, "texte": 0xe8e8ea, "bande": 0x1c1e22, "region": "banlieue",
		"hall": [0x2a4a8a, 0xd8d8d4, 0x5a8a3a], "expo": [0x202428, 0xd8d8d4, 0x8a8f98, 0x2a4a8a]},
	{"id": "concess_val", "nom": "Occasions de Valcombe", "court": "Occasions Valcombe", "x": -1447.0, "z": 500.0, "W": 32.0, "Dp": 28.0, "cote": "E", "style": "campagne",
		"marques": "", "fond": 0x2f6a32, "texte": 0xfff4d8, "bande": 0x2f6a32, "region": "campagne", "hall": [], "expo": []},
	{"id": "concess_sp", "nom": "Sport Autos du Vallon · Izoard Zuffen", "court": "Izoard Zuffen", "x": -121.5, "z": 798.0, "W": 44.0, "Dp": 33.0, "cote": "W",
		"marques": "IZOARD · ZUFFEN", "fond": 0x101a3a, "texte": 0xffffff, "bande": 0x15171c, "region": "route",
		"hall": [0x1a4ac0, 0xd8d8d4, 0xc02a2a], "expo": [0x1a4ac0, 0x8a8f98, 0xe0e0e0, 0x202428]},
]

static var _zones: Array[Dictionary] = []
static var _par_id := {}


## Toutes les zones (construites à la première demande).
static func zones() -> Array[Dictionary]:
	if _zones.is_empty():
		for d: Dictionary in _ZD:
			var z := _fabriquer(d)
			_zones.append(z)
			_par_id[z.id] = z
		for c: Dictionary in CONCESSIONS:
			var z := _concession(c)
			_zones.append(z)
			_par_id[z.id] = z
		# lieux des régions (js/45r* : MW.addZone)
		for d: Dictionary in RegionPins.ZONES + RegionPort.ZONES + RegionValcombe.ZONES + RegionMontagne.ZONES + EquipementsAutoroute.ZONES:
			var z := _fabriquer(d)
			z.region = String(d.region)
			_zones.append(z)
			_par_id[z.id] = z
	return _zones


## Zones de la ville seulement (sans les régions).
static func zones_ville() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for q in zones():
		if q.region == "" or q.region == "centre":
			l.append(q)
	return l


## Zone par identifiant (MW.zone) ; {} si elle n'existe pas.
static func zone(id: String) -> Dictionary:
	zones()
	return _par_id.get(id, {})


## Les zones d'un type (« garage », « logement »…).
static func zones_du_type(type: String) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for z in zones():
		if z.type == type:
			l.append(z)
	return l


## Zone contenant le point (MW.zoneAt) : l'intérieur du bâtiment ; pour les bâtiments sans intérieur, 5 m de parvis
## autour sont comptés. {} si aucune.
static func zone_en(x: float, z: float) -> Dictionary:
	for q in zones():
		var m := 0.0 if q.interieur else 5.0
		if absf(x - float(q.x)) <= float(q.w) * 0.5 + m and absf(z - float(q.z)) <= float(q.d) * 0.5 + m:
			return q
	return {}


## Point (y = 0) du repère de la zone : u le long de la façade, v de la porte vers le fond (js/40 : z.loc).
## Attention : comme dans la version web, ce repère est en miroir pour les portes au sud et à l'est.
static func loc(q: Dictionary, u: float, v: float) -> Vector3:
	var n: Vector2 = q.n
	var t := Vector2(absf(n.y), absf(n.x))
	var e: Vector2 = q.entree
	return Vector3(e.x + t.x * u + n.x * v, 0.0, e.y + t.y * u + n.y * v)


## Un lieu de cette région est-il à moins de m mètres (son emprise agrandie) ?
static func lieu_de_region_proche(region: String, x: float, z: float, m: float) -> bool:
	for q in zones():
		if q.region == region and absf(x - float(q.x)) < float(q.w) * 0.5 + m and absf(z - float(q.z)) < float(q.d) * 0.5 + m:
			return true
	return false


## Le rectangle gêne-t-il l'accès d'un lieu de cette région (de sa façade jusqu'à `profondeur` mètres devant) ?
static func gene_un_acces(region: String, r: Rect2, profondeur: float = 26.0) -> bool:
	for q in zones():
		if q.region != region:
			continue
		var n: Vector2 = q.n
		var e: Vector2 = q.entree
		var t := Vector2(absf(n.y), absf(n.x)) * (float(q.w if absf(n.y) > 0.5 else q.d) * 0.5 + 1.0)
		var acces := Rect2(e - t, Vector2.ZERO).expand(e + t).expand(e + t - n * profondeur).expand(e - t - n * profondeur)
		if acces.intersects(r):
			return true
	return false


## Largeur dégagée de part et d'autre de la porte d'un garage de région : les clients y tournent, et le joueur aussi.
static func entree_libre(q: Dictionary) -> float:
	return float(q.w if absf((q.n as Vector2).y) > 0.5 else q.d) * 0.5 + 18.0          # une voiture quitte la route une vingtaine de mètres avant sa place


## Ce point est-il dans l'entrée d'un garage de région, entre sa façade et la route ? Rien de solide ne s'y pose.
static func entree_de_garage(p: Vector2) -> bool:
	for q in zones_du_type("garage"):
		if q.region == "" or q.region == "centre":
			continue
		var n: Vector2 = q.n
		var d := p - (q.entree as Vector2)
		if d.dot(n) < 0.0 and d.dot(n) > -26.0 and absf(d.cross(n)) < entree_libre(q):
			return true
	return false


## Rectangle (x, z) de l'emprise au sol de la zone.
static func emprise(q: Dictionary) -> Rect2:
	return Rect2(float(q.x) - float(q.w) * 0.5, float(q.z) - float(q.d) * 0.5, q.w, q.d)


## Couleur d'un champ de zone (0xRRGGBB).
static func couleur(valeur: int) -> Color:
	return Color.hex((valeur << 8) | 0xff)


## js/40 : makeZone.
static func _fabriquer(d: Dictionary) -> Dictionary:
	var q := d.duplicate()
	q.interieur = bool(d.get("interieur", false))
	q.np = int(d.get("np", 0))
	q.immo = bool(d.get("immo", false))
	q.tune = String(d.get("tune", ""))
	q.region = ""
	var n: Vector2 = COTES[d.cote]
	var hx := float(d.w) * 0.5
	var hz := float(d.d) * 0.5
	q.n = n
	q.entree = Vector2(float(d.x) - n.x * hx, float(d.z) - n.y * hz)
	q.porte = q.entree - n * 1.3
	q.ry = atan2(n.x, n.y)
	if d.type == "garage":
		var w := float(d.w)
		var pv := float(d.d) * 0.42
		var us: Array[float] = [-w * 0.2, w * 0.2]
		if q.np == 3:
			us = [-w * 0.28, 0.0, w * 0.28]
		elif q.np == 4:
			us = [-w * 0.375, -w * 0.125, w * 0.125, w * 0.375]
		var ponts: Array[Dictionary] = []
		for u in us:
			var p := loc(q, u, pv)
			ponts.append({"x": p.x, "z": p.z, "ry": q.ry, "u": u})
		q.ponts = ponts
		q.etabli = _v2(loc(q, -w * 0.5 + 3.6, float(d.d) - 1.2))
		q.etagere = _v2(loc(q, w * 0.5 - 3.4, float(d.d) - 0.9))
		q.accueil = _v2(loc(q, w * 0.5 - 3.2, 3.0))
	return q


## js/45k : repere() et plan() d'une concession vitrine ; zone de type « occasion », région « centre ».
## Repère local : origine au milieu du bord de rue, +z vers le fond, +x le long de la rue (rotation y = cap ry).
static func _concession(c: Dictionary) -> Dictionary:
	var ew: bool = c.cote == "E" or c.cote == "W"
	var q := _fabriquer({"id": c.id, "nom": c.nom, "court": c.court, "type": "occasion", "x": c.x, "z": c.z, "w": c.Dp if ew else c.W,
		"d": c.W if ew else c.Dp, "cote": c.cote, "H": 6.6, "mur": 0xe8e8e4, "toit": 0x3a3d42, "enseigne": c.fond, "texte": c.texte})
	q.region = String(c.get("region", "centre"))
	q.concession = c
	var plan := plan_concession(c)
	q.entree = _v2(local_concession(c, plan.porte.x, plan.porte.y))
	q.porte = _v2(local_concession(c, plan.porte.x, plan.porte.y - 1.3))
	return q


## Plan d'une concession vitrine (js/45k : plan) : hall, atelier des occasions, porte, livraison, vendeur (repère local).
static func plan_concession(c: Dictionary) -> Dictionary:
	var W: float = c.W
	var Dp: float = c.Dp
	if c.get("style", "") == "campagne":
		# js/45k : maison de village au fond à gauche, cour de gravier
		var bx0 := -W / 2.0 + 1.0
		return {"bx0": bx0, "bx1": bx0 + 12.0, "sx0": bx0, "sx1": bx0 + 12.0, "zb0": Dp - 10.0, "zb1": Dp - 1.0, "porte": Vector2(bx0 + 6.0, Dp - 10.0),
			"livraison": Vector2(W / 2.0 - 4.5, 12.5), "vendeur": Vector2(bx0 + 8.4, Dp - 11.4)}
	var zb0 := Dp - 15.0 - 1.0
	var sx0 := -W / 2.0 + 1.0
	var sx1 := sx0 + roundf(W * 0.6)
	return {"zb0": zb0, "zb1": Dp - 1.0, "sx0": sx0, "sx1": sx1, "ax0": sx1, "ax1": W / 2.0 - 1.0, "Hs": 6.6, "Ha": 5.0,
		"porte": Vector2((sx0 + sx1) / 2.0, zb0), "livraison": Vector2(sx1 - 3.2, zb0 - 4.4), "vendeur": Vector2((sx0 + sx1) / 2.0 + 2.3, zb0 - 1.2)}


## Point monde (y = 0) du repère local d'une concession.
static func local_concession(c: Dictionary, lx: float, lz: float) -> Vector3:
	var n: Vector2 = COTES[c.cote]
	var ry := atan2(n.x, n.y)
	var fx := float(c.x) - n.x * float(c.Dp) / 2.0
	var fz := float(c.z) - n.y * float(c.Dp) / 2.0
	return Vector3(fx + lx * cos(ry) + lz * sin(ry), 0.0, fz - lx * sin(ry) + lz * cos(ry))


static func _v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
