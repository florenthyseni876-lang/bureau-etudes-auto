class_name EpoquesBE
extends RefCounted
## Époques du bureau d'études (portage de js/20-epoques.js) : ce qui existe et ce qui a été recherché à une date donnée.
##
## `epoque` = {y: année, has: {technologie: true}} ; dictionnaire vide = conception libre, sans verrou.

static func _cle(k: String, v: Variant) -> String:
	return "%s|%d" % [k, int(v)] if v is int or (v is float and v == floor(v)) else "%s|%s" % [k, v]


## Limites d'un réglage chiffré pour cette année : {max?, min?} (js/20 capOf).
static func bornes(k: String, y: float) -> Dictionary:
	var c := OutilsBE.t("ERA_CAP", k)
	var r := {}
	if c.has("max"):
		var m := OutilsBE.interp(c.max, y)
		r.max = floor(m / float(c.step) + 1e-6) * float(c.step) if c.has("step") else m
	if c.has("min"):
		var m := OutilsBE.interp(c.min, y)
		r.min = ceil(m / float(c.step) - 1e-6) * float(c.step) if c.has("step") else m
	return r


## Limites qui s'appliquent à la conception `s` (js/20 eraRange) : aucune pour le taux de compression d'un diesel.
static func limites(k: String, s: Dictionary, epoque: Dictionary) -> Dictionary:
	if epoque.is_empty() or (k == "cr" and OutilsBE.vrai(OutilsBE.t("FUEL", s.fuel), "diesel")):
		return {}
	return bornes(k, float(epoque.y))


## Verrou d'un choix : la technologie manquante, ou {} (js/20 lockOf).
static func verrou(k: String, v: Variant, epoque: Dictionary) -> Dictionary:
	var c := _cle(k, v)
	var an := OutilsBE.t("YEAR_LOCK", c)
	if not an.is_empty():
		return an if float(an.y) > float(epoque.y) else {}
	var id: Variant = (OutilsBE.table("LOCK") as Dictionary).get(c)
	return OutilsBE.t("TECH", id) if id != null and not (epoque.has as Dictionary).has(id) else {}


## Pourquoi ce choix est indisponible, ou "" (js/20 eraDis).
static func raison(k: String, v: Variant, epoque: Dictionary) -> String:
	if epoque.is_empty():
		return ""
	var t := verrou(k, v, epoque)
	if t.is_empty():
		return ""
	if OutilsBE.vrai(t, "yl"):
		return "Apparaît en %d" % int(t.y)
	return "Pas encore inventé : %s (%d)" % [t.n, int(t.y)] if float(t.y) > float(epoque.y) else "À rechercher : %s" % t.n


## Un ensemble de choix (moteur tout prêt, boîte réelle) est-il accessible ? (js/20 eraOK)
static func accessible(choix: Dictionary, epoque: Dictionary) -> bool:
	if epoque.is_empty():
		return true
	for k: String in choix:
		var v: Variant = choix[k]
		if v is bool:
			if v and not verrou(k, true, epoque).is_empty():
				return false
			continue
		if (OutilsBE.table("LOCK") as Dictionary).has(_cle(k, v)) and not verrou(k, v, epoque).is_empty():
			return false
		if v is float or v is int:
			var r := bornes(k, float(epoque.y))
			if (r.has("max") and float(v) > float(r.max) + 1e-9) or (r.has("min") and float(v) < float(r.min) - 1e-9):
				return false
	return true


## Remet la conception en conformité avec l'époque (js/20 eraFix).
static func corriger(s: Dictionary, epoque: Dictionary) -> void:
	if epoque.is_empty():
		return
	var base: Dictionary = OutilsBE.table("ERA_BASE")
	for k: String in base:
		var v: Variant = s.get(k)
		if base[k] is bool:
			if v and not verrou(k, true, epoque).is_empty():
				s[k] = false
			continue
		var w: Variant = v
		var repli := OutilsBE.t("ERA_FB", k)
		for n in 8:
			if verrou(k, w, epoque).is_empty():
				break
			w = repli.get(w, base[k])
		s[k] = w if verrou(k, w, epoque).is_empty() else base[k]
	if s.fuel == "sp95" and OutilsBE.vrai(OutilsBE.t("FS", s.fuelSys), "d"):
		s.fuelSys = "mpi" if verrou("fuelSys", "mpi", epoque).is_empty() else "carb"
	if s.aspiration != "na" and s.aspiration != "sc" and not verrou("aspiration", s.aspiration, epoque).is_empty():
		s.aspiration = "na"
	if s.ecuFuel and not verrou("ecuFuel", s.ecuFuel, epoque).is_empty():
		s.ecuFuel = "sp95"
	if s.gearSet and float((OutilsBE.table("GEAR_Y") as Dictionary).get(s.gearSet, 0)) > float(epoque.y):
		s.gearSet = ""
	for k: String in OutilsBE.table("ERA_CAP"):
		var r := limites(k, s, epoque)
		if r.has("max") and float(s[k]) > float(r.max):
			s[k] = r.max
		if r.has("min") and float(s[k]) < float(r.min):
			s[k] = r.min
