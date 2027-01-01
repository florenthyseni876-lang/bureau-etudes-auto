class_name OutilsBE
extends RefCounted
## Bureau d'études : tables de données (donnees/bureau_etudes.json, mêmes noms que js/01, 14, 20, 21) et petites fonctions de
## calcul partagées par les modèles (js/00-outils.js).

static func table(nom: String) -> Variant:
	return Catalogues.donnees("bureau_etudes").get(nom)


## Ligne `cle` d'une table indexée : T("BLOCK", "alu").
static func t(nom: String, cle: Variant) -> Dictionary:
	var v: Variant = (table(nom) as Dictionary).get(str(cle))
	return v if v is Dictionary else {}


static func borne(x: float, a: float, b: float) -> float:
	return minf(b, maxf(a, x))


## Lissage de 0 à 1 (js/00 sstep).
static func lisse(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func rond(x: float) -> float:
	return floor(x + 0.5)


## Interpolation dans une table [[x, y]…] (js/20 itp).
static func interp(l: Array, x: float) -> float:
	if x <= float(l[0][0]):
		return float(l[0][1])
	for i in range(1, l.size()):
		if x <= float(l[i][0]):
			var a: Array = l[i - 1]
			var b: Array = l[i]
			return float(a[1]) + (float(b[1]) - float(a[1])) * (x - float(a[0])) / (float(b[0]) - float(a[0]))
	return float(l[-1][1])


## Nombre à la française : espace insécable des milliers, virgule (js/00 nf).
static func nombre(x: float, d: int = 0) -> String:
	if not is_finite(x):
		return "—"
	if d < 0:
		var pas_neg := pow(10.0, -d)
		x = floor(x / pas_neg + 0.5) * pas_neg
		d = 0
	var pas := pow(10.0, d)
	var s := String.num(floor(absf(x) * pas + 0.5) / pas, d)   # les demis s'arrondissent vers le haut, comme sur le web
	if d > 0 and not s.contains("."):
		s += "."
	var p := s.split(".")
	var e := p[0]
	var r := ""
	while e.length() > 3:
		r = "\u00a0" + e.right(3) + r
		e = e.left(e.length() - 3)
	r = e + r
	if d > 0:
		r += "," + p[1].rpad(d, "0")
	return ("-" if x < 0.0 and r.replace("0", "").replace(",", "").replace("\u00a0", "") != "" else "") + r


## Choix par défaut (js/01 DEF) complété par `o` : une conception est un dictionnaire JSON simple.
static func conception(o: Dictionary = {}) -> Dictionary:
	var s: Dictionary = (table("DEF") as Dictionary).duplicate(true)
	s.merge(o, true)
	return s


# ═══════════ Boîte, carrosserie (js/01 gbxSpec, bodyKit) ═══════════

static func a_embrayage(boite: String) -> bool:
	return ["man", "amt", "seq", "dct"].has(boite)


static func a_synchros(boite: String) -> bool:
	return boite == "man" or boite == "amt"


static func _ou(nom: String, cle: Variant, defaut: String) -> Dictionary:
	var d := t(nom, cle)
	return d if not d.is_empty() else t(nom, defaut)


## Boîte conçue librement : couple admissible des pignons et de l'embrayage, masse, prix, vitesse de passage, confort.
static func boite(s: Dictionary) -> Dictionary:
	var g := str(s.gearbox)
	var wf := 0.5 + float(s.gWidth) / 100.0 * 1.9
	var mt := _ou("GMAT", s.gMat, "case")
	var th := _ou("GTEETH", s.gTeeth, "helical")
	var sy := _ou("GSYNC", s.gSync, "brass")
	var cl := _ou("CLUTCH", s.clutch, "single")
	var emb := a_embrayage(g)
	var syn := a_synchros(g)
	var pignons := 220.0 * float(mt.k) * float(th.k) * wf * float((table("GTYPE_K") as Dictionary).get(g, 1.0)) * (1.1 if s.gCool else 1.0)
	var embrayage := (1.6 if g == "dct" else 1.0) * 400.0 * float(cl.k) if emb else INF
	return {"gearCap": pignons, "clutchCap": embrayage, "cap": minf(pignons, embrayage), "lim": "clutch" if embrayage < pignons else "gears",
		"m": (wf - 1.45) * 20.0 + float(mt.m) + (float(cl.m) if emb else 0.0) + (3.5 if s.gCool else 0.0),
		"cost": wf * 320.0 + float(mt.c) + float(th.c) + (float(sy.c) if syn else 0.0) + (float(cl.c) if emb else 0.0) + (380.0 if s.gCool else 0.0),
		"shift": float(sy.shift) if syn else 1.0, "eta": float(th.eta),
		"comf": float(th.comf) * (0.5 if g == "seq" else 1.0) + (float(sy.comf) if syn else 0.0) + (float(cl.comf) if emb else 0.0)}


## Style d'époque et équipements de la carrosserie.
static func carrosserie(s: Dictionary) -> Dictionary:
	var st := _ou("STYLE", s.style, "moderne")
	var b := _ou("BUMPER", s.bumper, "bouclier")
	var l := _ou("LIGHTS", s.lights, "led")
	var m := _ou("MIRROR", s.mirrors, "elec")
	return {"cd": float(st.cd) * float(b.cd) * float(l.cd) * float(m.cd), "m": float(st.m) + 2.0 * float(b.m) + float(l.m) + float(m.m), "cost": float(st.c) + 2.0 * float(b.c) + float(l.c) + float(m.c),
		"pr": float(st.pr) + float(b.pr) + float(l.pr), "saf": float(b.saf) + float(l.saf) + float(m.saf), "comf": float(m.comf)}


## Remet une conception en cohérence (js/02 sanitize) : choix inconnus ou incompatibles remplacés.
static func corriger(s: Dictionary) -> void:
	if t("BODY", s.body).is_empty():
		s.body = "coupe"
	var b := t("BODY", s.body)
	if t("CFG", s.config).is_empty():
		s.config = "I4"
	if not (b.bay as Dictionary).has(s.enginePos):
		s.enginePos = (b.bay as Dictionary).keys()[0]
	var moteurs: Array = t("POS", s.enginePos).drv
	if not moteurs.has(s.drive):
		s.drive = moteurs[0]
	if not (b.seats as Array).any(func(x: Variant) -> bool: return float(x) == float(s.seats)):
		s.seats = (b.seats as Array)[-1]
	if s.suspR == "torsion" and s.drive != "fwd":
		s.suspR = "mac"
	if s.suspR == "dedion" and s.drive == "fwd":
		s.suspR = "torsion"
	if not s.abs:
		s.esp = false
	for x: Array in [["blockMat", "BLOCK", "alu"], ["liner", "LINER", "alusil"], ["sump", "SUMP", "wet"], ["valveMat", "VALVE", "steel"], ["springs", "SPRING", "coil"], ["intake", "INTAKE", "std"],
			["turboType", "TURBO", "wg"], ["turboBearing", "BEAR", "journal"], ["scType", "SCT", "roots"], ["gearbox", "GBX", "man"]]:
		if t(x[1], s[x[0]]).is_empty():
			s[x[0]] = x[2]
	if not (table("NT") as Dictionary).has(s.aspiration):
		s.aspiration = "na"
	if t("STAGE", s.turboStage).is_empty():
		s.turboStage = "par"
	if s.blockMat == "iron" or s.blockMat == "cgi":
		s.liner = "cast"
	if s.gearSet != "" and t("GEARSETS", s.gearSet).is_empty():
		s.gearSet = ""
	if s.gearbox == "cvt" and s.gearSet != "" and t("GEARSETS", s.gearSet).type != "cvt":
		s.gearSet = ""
	if t("FUEL", s.ecuFuel).is_empty() or t("FUEL", s.ecuFuel).get("diesel", 0):
		s.ecuFuel = "sp98"
	if t("TIMING", s.timing).is_empty():
		s.timing = "chain"
	if t("OIL", s.oilGrade).is_empty():
		s.oilGrade = "5w40"
	if t("CFG", s.config).get("rot", 0):
		if t("FUEL", s.fuel).get("diesel", 0):
			s.fuel = "sp98"
		s.cda = false
	if t("FUEL", s.fuel).is_empty():
		s.fuel = "sp98"
	if t("FS", s.fuelSys).is_empty():
		s.fuelSys = "mpi"
	var diesel := bool(t("FUEL", s.fuel).get("diesel", 0))
	if diesel and not t("FS", s.fuelSys).get("d", 0):
		s.fuelSys = "cr"
	if not diesel and t("FS", s.fuelSys).get("d", 0):
		s.fuelSys = "mpi"
	if s.gearbox == "man" and float(s.gears) > 7.0:
		s.gears = 7.0
	if diesel and s.intake == "itb":
		s.intake = "std"


# ═══════════ Listes et hasard identiques à la version web ═══════════

## Tri par insertion dichotomique, stable (sort_custom ne l'est pas) : `comparer.call(a, b)` renvoie un nombre négatif si a passe
## avant b. Les listes du bureau d'études sont courtes.
static func trier(l: Array, comparer: Callable) -> Array:
	for i in range(1, l.size()):
		var x: Variant = l[i]
		var a := 0
		var b := i
		while a < b:
			var m := a + ((b - a) >> 1)
			if comparer.call(x, l[m]) < 0.0:
				b = m
			else:
				a = m + 1
		l.remove_at(i)
		l.insert(a, x)
	return l


## Suite pseudo-aléatoire à graine (js/30 compRng) : le calendrier et les pilotes d'une année sont toujours les mêmes.
class Suite extends RefCounted:
	const MASQUE := 0xFFFFFFFF
	var a := 0

	func _init(graine: int) -> void:
		a = (graine + 0x6d2b79f5) & MASQUE

	func suivant() -> float:
		a = (a + 0x6d2b79f5) & MASQUE
		var x := ((a ^ (a >> 15)) * (1 | a)) & MASQUE
		x = ((x + (((x ^ (x >> 7)) * (61 | x)) & MASQUE)) & MASQUE) ^ x
		return float(x ^ (x >> 14)) / 4294967296.0


## Première lettre en capitale, le reste inchangé.
static func majuscule(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## Arrondi à trois chiffres significatifs (js/22 roundNice).
static func arrondi_net(v: float) -> float:
	var pas := pow(10.0, maxf(0.0, floor(log(maxf(v, 1.0)) / log(10.0) + 1e-12) - 2.0))
	return rond(v / pas) * pas


## Valeur de `d` à la clé `cle`, vraie au sens du web (ni absente, ni nulle, ni zéro, ni vide).
static func vrai(d: Dictionary, cle: Variant) -> bool:
	return true if d.get(cle) else false


## « de Marque » ou « d'Automobiles… ».
static func de(nom: String) -> String:
	return ("d'" if nom != "" and nom[0].to_lower() in "aàâeéèêëiîïoôuùûüy" else "de ") + nom
