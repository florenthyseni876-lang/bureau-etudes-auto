extends SuiteTests
## Tests du domaine « bureau » (lot 13) : modèles de calcul du bureau d'études identiques à la version web.


func tests() -> Array:
	return [
		["Modèle moteur : moteurs connus et conceptions au hasard = web", _test_moteurs],
	]


## Écart relatif entre deux nombres (absolu autour de zéro).
static func _ecart(a: float, b: float) -> float:
	return absf(a - b) / maxf(1.0, absf(b))


## Compare en profondeur ; renvoie le chemin du premier écart, ou "".
static func _different(a: Variant, b: Variant, chemin := "") -> String:
	if b is Dictionary:
		if not a is Dictionary or (a as Dictionary).size() != (b as Dictionary).size():
			return "%s : %s / %s" % [chemin, a, b]
		for k: Variant in b:
			if not (a as Dictionary).has(k):
				return "%s.%s absent" % [chemin, k]
			var r := _different(a[k], b[k], "%s.%s" % [chemin, k])
			if r != "":
				return r
		return ""
	if b is Array:
		if not a is Array or (a as Array).size() != (b as Array).size():
			return "%s : %s / %s" % [chemin, a, b]
		for i in (b as Array).size():
			var r := _different(a[i], b[i], "%s[%d]" % [chemin, i])
			if r != "":
				return r
		return ""
	if (b is float or b is int) and (a is float or a is int):
		return "" if _ecart(float(a), float(b)) < 1e-9 else "%s : %s / %s" % [chemin, a, b]
	return "" if a == b else "%s : %s / %s" % [chemin, a, b]


func _test_moteurs() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_moteurs_references.json"))
	var ecarts: Array[String] = []
	var valeurs := 0
	var t0 := Time.get_ticks_usec()
	for x: Dictionary in ref.cas:
		var s := OutilsBE.conception(x.S)
		var m := MoteurBE.new(s, x.pannes)
		var r := [1000.0, 2500.0, OutilsBE.rond(float(s.limiter) * 0.6), float(s.limiter)]
		var v := {}
		for k: String in x.v:
			v[k] = m.get("len_" if k == "len" else k)
		var courbe := []
		for i in range(0, m.courbe.size(), 7):
			courbe.append([m.courbe[i].rpm, m.courbe[i].tq, m.courbe[i].pw])
		var moi := {"v": v, "courbe": courbe, "fails": {}, "st": r.map(func(q: float) -> Dictionary: return m.contraintes(q, 0.85, 0.7, 95.0)), "huile": r.map(func(q: float) -> float: return m.pression_huile(q, 60.0)),
			"lifeF": m.lifeF, "maint": m.maint, "notes": m.notes, "full": m.c.full, "bf": r.map(func(q: float) -> float: return m.couple(q, 0.4))}
		for k: String in m.fails:
			moi.fails[k] = [m.fails[k].r, m.fails[k].rpm]
		for k: String in moi:
			valeurs += 1
			var e := _different(moi[k], x[k], k)
			if e != "":
				ecarts.append("%s · %s" % [x.nom, e.left(160)])
				break
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / (ref.cas as Array).size()
	return [ecarts.is_empty(), "%d moteurs, %d groupes de valeurs, %.1f ms par moteur (comparaison comprise) ; %d moteur(s) différent(s) : %s" % [(ref.cas as Array).size(), valeurs, ms, ecarts.size(), " | ".join(ecarts.slice(0, 6)) if not ecarts.is_empty() else "aucun"]]
