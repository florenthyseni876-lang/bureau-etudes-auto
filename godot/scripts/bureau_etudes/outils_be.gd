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
	var s := String.num(absf(x), d)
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
