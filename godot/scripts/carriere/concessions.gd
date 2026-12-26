class_name Concessions
extends RefCounted
## Les concessions : voitures neuves et d'occasion à acheter (portage de js/42d-meca-concession.js, MWDEAL) : catalogues
## fondés sur les voitures du catalogue web, prix (neuf : puissance et masse ; occasion : −12 % par an et l'usure), fiche
## technique (0 à 100 km/h et vitesse maxi mesurés par la physique web), essai de 3 minutes, achat comptant ou à crédit
## auto (20 % d'apport, prêt de 540 jours garanti par la voiture, hors plafond), reprise de l'ancienne voiture.
## Occasions : chaque concession tire ses annonces avec sa graine (mulberry32, comme le web) ; le jour J, ce sont les
## annonces k = 2(J−1) … 2(J−1)+n−1 : deux voitures arrivent chaque matin et les deux plus anciennes partent.
## État (section « carriere ») : c.deal = {sold: [id d'annonces vendues]}, c.car = voiture du joueur {id, nom, model, color, kind}.

const ANNEE := 2025
const GAMME := {"pop": 0.9, "gen": 1.0, "prem": 1.35, "sport": 1.5}
const DRIVE := {"fwd": "Traction", "rwd": "Propulsion", "awd": "4x4 (transmission intégrale)"}
## Les mêmes, expliqués au joueur (fiche d'une voiture à vendre).
const EN_CLAIR := {"Traction": "Traction (roues avant motrices)", "Propulsion": "Propulsion (roues arrière motrices)", "4x4 (transmission intégrale)": "4x4 (quatre roues motrices)",
	"Double embrayage": "Double embrayage (automatique)", "Réducteur unique (électrique)": "Une seule vitesse"}
const BOITE := {"man": "Manuelle", "auto": "Automatique", "dct": "Double embrayage", "ev": "Réducteur unique (électrique)"}
const COULEURS := [0xc02a2a, 0x2a4a8a, 0xe0e0e0, 0x202428, 0x3a7a4a, 0xd8a020, 0x8a8f98, 0x6a2a5a, 0xd4d4d0, 0x7a7f88]
const ESSAI_S := 180.0
const CREDIT_JOURS := 540        ## durée du prêt auto, hors plafond (js/42d)
## La vieille voiture de départ (js/42 CARS[0]).
const VIEILLE := {"id": "vieille", "nom": "Wolfen Noroît IV 1.9 diesel 110 (2001, votre vieille voiture)", "model": "golf4", "kind": "berline", "color": 0x2b3a5c}
const CONC := [
	{"id": "concess", "nom": "Occasions du Marché", "court": "Occasions du Marché", "marques": null, "neuf": true, "graine": 9000,
		"occ": {"n": 8, "P": 4, "mode": "libre"}, "vendeur": {"nom": "Patrick Roux", "fem": false}},
	{"id": "concess_rd", "nom": "Vallon Automobiles · Rivancel Carpata", "court": "Rivancel Carpata", "marques": ["Rivancel", "Carpata"], "neuf": true, "graine": 11003,
		"occ": {"n": 8, "P": 5, "mode": "recent", "age": [1, 7]}, "vendeur": {"nom": "Sophie Marchand", "fem": true}},
	{"id": "concess_pc", "nom": "Grand Garage Central · Montbel Javelle", "court": "Montbel Javelle", "marques": ["Montbel", "Javelle"], "neuf": true, "graine": 12007,
		"occ": {"n": 8, "P": 5, "mode": "recent", "age": [1, 7]}, "vendeur": {"nom": "Karim Benali", "fem": false}},
	{"id": "concess2", "nom": "Auto Plus · Wolfen Ringel", "court": "Wolfen Ringel", "marques": ["Wolfen", "Ringel"], "neuf": true, "graine": 13001,
		"occ": {"n": 8, "P": 5, "mode": "recent", "age": [1, 7]}, "vendeur": {"nom": "Julie Lefèvre", "fem": true}},
	{"id": "concess_bm", "nom": "Prestige des Pins · Isarwerk Sternau", "court": "Isarwerk Sternau", "marques": ["Isarwerk", "Sternau"], "neuf": true, "graine": 14009,
		"occ": {"n": 8, "P": 5, "mode": "recent", "age": [1, 6]}, "vendeur": {"nom": "Antoine de Vries", "fem": false}},
	{"id": "concess_val", "nom": "Occasions de Valcombe", "court": "Occasions Valcombe", "marques": null, "neuf": false, "graine": 15013,
		"occ": {"n": 9, "P": 7, "mode": "recent", "age": [9, 22], "prixMax": 7000, "km": 1.35}, "vendeur": {"nom": "Marcel Bonnet", "fem": false}},
	{"id": "concess_sp", "nom": "Sport Autos du Vallon · Izoard Zuffen", "court": "Izoard Zuffen", "marques": ["Izoard", "Zuffen"], "neuf": true, "graine": 16001,
		"occ": {"n": 6, "P": 4, "mode": "recent", "age": [1, 8]}, "vendeur": {"nom": "Léa Castelli", "fem": true}},
]

static var _cache := {}


static func conc(id: String) -> Dictionary:
	for c: Dictionary in CONC:
		if c.id == id:
			return c
	return CONC[0]


static func rond(x: float) -> float:
	return ReglesAtelier.rond(x)


# ═══════════ Prix et fiches ═══════════

## Prix catalogue neuf (js/42d priceNew) : puissance et masse, gamme, électrique, supercar, limousine ; arrondi à 100 €.
static func prix_neuf(id: String) -> float:
	var car := Catalogues.voiture(id)
	var p := 6000.0 + 85.0 * float(car.eng.ch) + 4.0 * float(car.mass)
	p *= float(GAMME.get(str(car.get("cat", "gen")), 1.0))
	if car.get("ev", false):
		p += 7000.0
	if float(car.eng.ch) > 500.0:
		p *= 2.2
	if float(car.get("L", 4.0)) > 5.0:
		p *= 1.45
	return rond(p / 100.0) * 100.0


## Valeur d'occasion (js/42d priceUsed) : −12 % par an, moins l'usure kilométrique, jamais sous 12 % du neuf.
static func prix_occasion(id: String, annee: int, km: float) -> float:
	var neuf := prix_neuf(id)
	var age := maxi(0, ANNEE - annee)
	var v := neuf * pow(0.88, age) * (1.0 - km / 420000.0)
	return maxf(rond(neuf * 0.12 / 50.0) * 50.0, rond(v / 50.0) * 50.0)


static func _virgule(x: float) -> String:   # comme Number.toString de js : « 5 », « 10,3 »
	var v := rond(x * 10.0) / 10.0
	return str(int(v)) if v == floorf(v) else str(v).replace(".", ",")


## Fiche technique (js/42d fiche) ; 0 à 100 et vitesse maxi mesurés sur la physique web (Catalogues.performances_web).
static func fiche(id: String) -> Dictionary:
	var car := Catalogues.voiture(id)
	var e: Dictionary = car.eng
	var ch := float(e.ch)
	var ev: bool = car.get("ev", false)
	var cons := 11.0 + float(car.mass) * 0.0042 if ev else clampf(2.6 + float(car.mass) * 0.0021 + ch * 0.011 - (0.9 if e.get("diesel", false) else 0.0), 3.4, 15.0)
	var perf := Catalogues.performances_web(id)
	var zero := float(perf.t100) if not perf.is_empty() else clampf(1.52 * pow(float(car.mass) / ch, 0.834), 2.6, 20.0)
	return {"ch": int(ch), "nm": int(e.nm), "mass": int(car.mass), "drive": DRIVE.get(str(car.drive), "Traction"), "trans": BOITE.get(str(car.gb), "Manuelle"),
		"cons": _virgule(cons), "consUnit": "kWh/100 km" if ev else "l/100 km", "zeroCent": _virgule(zero),
		"vmax": int(rond(float(perf.vmax))) if not perf.is_empty() else null, "carb": "Électrique" if ev else ("Diesel" if e.get("diesel", false) else "Essence")}


static func _de_marque(c: Dictionary, car: Dictionary) -> bool:
	return c.marques == null or (c.marques as Array).has(car.mk)


## Voitures neuves (js/42d catalog) : modèles des marques de l'enseigne encore fabriqués en 2022 et après, du moins cher.
static func catalogue(cid: String) -> Array:
	var c := conc(cid)
	if not c.neuf:
		return []
	var l := []
	for car: Dictionary in Catalogues.voitures():
		if int(car.y1) >= 2022 and _de_marque(c, car):
			l.append({"kind": "neuf", "id": car.id, "model": car.id, "prix": prix_neuf(str(car.id)), "conc": c.id})
	return Entretien.tri_stable(l, func(o: Dictionary) -> float: return float(o.prix))


# ═══════════ Occasions ═══════════

static func _imul(a: int, b: int) -> int:
	a &= 0xFFFFFFFF
	b &= 0xFFFFFFFF
	return (a * (b & 0xFFFF) + (((a * (b >> 16)) & 0xFFFF) << 16)) & 0xFFFFFFFF


## Générateur à graine mulberry32 (js/42d rng) : mêmes annonces que la version web.
static func mulberry32(graine: int) -> Callable:
	var st := [graine & 0xFFFFFFFF]
	return func() -> float:
		st[0] = (int(st[0]) + 0x6D2B79F5) & 0xFFFFFFFF
		var a: int = st[0]
		var t := _imul(a ^ (a >> 15), 1 | a)
		t = ((t + _imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0


static func id_annonce(c: Dictionary, k: int) -> String:
	return ("occ%d" % k) if c.id == "concess" else "%s-%d" % [c.id, k]


## Annonce d'occasion numéro k (js/42d creerAnnonce), déterministe.
static func annonce(cid: String, k: int) -> Dictionary:
	var cle := "%s:%d" % [cid, k]
	if _cache.has(cle):
		return (_cache[cle] as Dictionary).duplicate()
	var c := conc(cid)
	var o: Dictionary = c.occ
	var r := mulberry32(int(c.graine) + k * 7919)
	var pool := Catalogues.voitures().filter(func(car: Dictionary) -> bool: return _de_marque(c, car))
	var best := {}
	for essai in 14:
		if pool.is_empty():
			break
		var car: Dictionary = pool[int(floor(float(r.call()) * pool.size()))]
		var annee := 0
		if o.mode == "libre":
			var max_a := mini(ANNEE - 1, int(car.y1))
			annee = maxi(int(car.y0), max_a - int(floor(float(r.call()) * mini(8, max_a - int(car.y0) + 1))))
		else:
			var y0 := maxi(int(car.y0), ANNEE - int(o.age[1]))
			var y1 := mini(int(car.y1), ANNEE - int(o.age[0]))
			if y1 < y0:
				continue
			annee = y1 - int(floor(float(r.call()) * (y1 - y0 + 1)))
		var km := rond(((ANNEE - annee) * (9000.0 + float(r.call()) * 9000.0) * float(o.get("km", 1.0))) / 500.0) * 500.0 + rond(float(r.call()) * 8.0) * 500.0
		var couleur: int = COULEURS[int(floor(float(r.call()) * COULEURS.size()))]
		var a := {"kind": "occ", "id": id_annonce(c, k), "k": k, "model": car.id, "year": annee, "km": km, "color": couleur,
			"prix": prix_occasion(str(car.id), annee, km), "conc": c.id}
		if best.is_empty() or float(a.prix) < float(best.prix):
			best = a
		if not o.has("prixMax") or float(a.prix) <= float(o.prixMax):
			best = a
			break
	_cache[cle] = best
	return best.duplicate()


static func _debut(jour: int) -> int:
	return 2 * maxi(0, jour - 1)


## Annonces en vente ce jour (js/42d stock), moins celles déjà vendues ; slot : place du parking (−1 : non exposée).
static func stock(cid: String, jour: int, vendues: Array) -> Array:
	var c := conc(cid)
	var k0 := _debut(jour)
	var l := []
	for k in range(k0, k0 + int(c.occ.n)):
		if vendues.has(id_annonce(c, k)):
			continue
		var a := annonce(cid, k)
		if a.is_empty():
			continue
		var p := k % int(c.occ.n)
		a.slot = p if p < int(c.occ.P) else -1
		l.append(a)
	return l


## Les P places du parking des occasions (js/42d parking) : annonce ou {} (place vide).
static func parking(cid: String, jour: int, vendues: Array) -> Array:
	var c := conc(cid)
	var out := []
	out.resize(int(c.occ.P))
	out.fill({})
	var k0 := _debut(jour)
	for k in range(k0, k0 + int(c.occ.n)):
		var p := k % int(c.occ.n)
		if p >= int(c.occ.P) or vendues.has(id_annonce(c, k)):
			continue
		var a := annonce(cid, k)
		if not a.is_empty():
			a.slot = p
			out[p] = a
	return out


# ═══════════ Reprise, noms ═══════════

## Reprise de la voiture actuelle (js/42d trade) : 600 € pour la vieille, sinon 80 % d'une occasion de 5 ans et 60 000 km.
static func reprise(voiture_joueur: Dictionary) -> float:
	if voiture_joueur.is_empty() or voiture_joueur.get("id") == "vieille":
		return 600.0
	var car := Catalogues.voiture(str(voiture_joueur.get("model", "")))
	if car.is_empty():
		return 0.0
	if voiture_joueur.has("annee"):           # 80 % de SA valeur ; le web reprenait une occasion à 2 650 € pour 5 500 € (il l'estimait toujours à 5 ans et 60 000 km)
		return rond(prix_occasion(str(car.id), int(voiture_joueur.annee), float(voiture_joueur.get("km", 0.0))) * 0.8 / 50.0) * 50.0
	return rond(prix_occasion(str(car.id), maxi(int(car.y0), ANNEE - 5), 60000.0) * 0.8 / 50.0) * 50.0


static func nom_offre(o: Dictionary) -> String:
	var car := Catalogues.voiture(str(o.model))
	var base := str(car.get("libelle", "%s %s" % [car.get("mk", ""), car.get("nom_complet", o.model)]))
	if o.kind == "occ":
		return "%s · %d · %s km" % [base, int(o.year), _milliers(int(o.km))]
	return base + " · neuve"


static func _milliers(n: int) -> String:
	var s := str(n)
	var r := ""
	while s.length() > 3:
		r = " " + s.substr(s.length() - 3) + r
		s = s.substr(0, s.length() - 3)
	return s + r
