extends SuiteTests
## Tests du domaine « bureau » (lot 13) : modèles de calcul du bureau d'études identiques à la version web.


func tests() -> Array:
	return [
		["Modèle moteur : moteurs connus et conceptions au hasard = web", _test_moteurs],
		["Modèle véhicule : masses, aérodynamique, départ arrêté, vitesse, freins, tenue, consommation, coûts, contrôles = web", _test_vehicules],
		["Entreprise : 7 parties complètes, trimestre par trimestre (marché, presse, rivaux, marketing, courses) = web", _test_entreprise],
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


func _test_vehicules() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_vehicules_references.json"))
	var ecarts: Array[String] = []
	var calcul := 0
	for x: Dictionary in ref.cas:
		var s := OutilsBE.conception(x.S)
		if x.get("brut") is Dictionary:   # la correction des choix incompatibles donne la même conception que le web
			var b := OutilsBE.conception(x.brut)
			OutilsBE.corriger(b)
			var e0 := _different(b, s, "corriger")
			if e0 != "":
				ecarts.append("%s · %s" % [x.nom, e0.left(160)])
		var t0 := Time.get_ticks_usec()
		var c := VehiculeBE.new(s, MoteurBE.new(s))
		calcul += Time.get_ticks_usec() - t0
		var v := {}
		for k: String in x.v:
			v[k] = c.get(k)
		var trace := []
		for i in range(0, c.trace.size(), 60):
			trace.append(c.trace[i])
		var moi := {"v": v, "temps": c.temps, "gears": c.gears, "shiftRpm": c.shiftRpm, "parts": c.parts, "costs": c.costs, "conso": c.conso, "seg": c.seg, "best": c.best, "fit": c.fit, "controles": c.controles, "trace": trace}
		for k: String in moi:
			var e := _different(moi[k], x[k], k)
			if e != "":
				ecarts.append("%s · %s" % [x.nom, e.left(260)])
				break
	return [ecarts.is_empty(), "%d voitures, %.0f ms par voiture ; %d écart(s) : %s" % [(ref.cas as Array).size(), calcul / 1000.0 / (ref.cas as Array).size(), ecarts.size(), " | ".join(ecarts.slice(0, 6)) if not ecarts.is_empty() else "aucun"]]


func _lancer(e: EntrepriseBE, nom: String) -> String:
	var an := int(e.G.y)
	if an >= 1965:
		e.S.passive = "std"
	if an >= 1990:
		e.S.fuelSys = "mpi"
		e.S.cat = "tri" if an < 2008 else "gpf"
	if an >= 2000:
		e.S.abs = true
		e.S.esp = true
	e.calculer()
	var uc := e.cout_unitaire(e.mesurer(e.moteur, e.vehicule), minf(EntrepriseBE.capacite(int(e.G.fac)), 2000.0))
	return e.lancer_modele(nom, uc * 1.35)


## Un trimestre du joueur automatique, le même que joueur() dans bureau_entreprise_references.js.
func _jouer(e: EntrepriseBE, n: int) -> Array:
	var G := e.G
	var y := e.date()
	var refus := []
	if n == 0:
		refus.append(_lancer(e, "Premier"))
	elif n % 22 == 0:
		e.concevoir((G.models as Array)[-1] if n % 44 == 0 and not (G.models as Array).is_empty() else {})
		refus.append(_lancer(e, "Modèle %d" % n))
	while (G.resL as Array).size() < e.places_recherche():
		var id := ""
		for t: Array in OutilsBE.table("TECHS"):
			if float(t[3]) <= float(G.y) and not e.a_tech(t[0]) and not (G.resL as Array).any(func(r: Dictionary) -> bool: return r.id == t[0]):
				id = t[0]
				break
		if id == "" or e.rechercher(id) != "":
			break
	if G.has("lastQ") and G.build == null and int(G.fac) < 5 and float(G.cash) > 3.0 * EntrepriseBE.cout_usine(int(G.fac) + 1, y) and (G.models as Array).any(func(x: Dictionary) -> bool: return x.last != null and x.last.lim):
		e.agrandir_usine()
	if G.labBuild == null and int(G.lab) < 3 and float(G.cash) > 6.0 * EntrepriseBE.cout_labo(int(G.lab) + 1, y):
		e.agrandir_labo()
	var m := MarketingBE.etat(e)
	var prod := e.en_vente()
	m.ch.affiche = n % 12 > 3
	m.ch.radio = n % 20 > 14
	m.target = int(prod[0].id) if not prod.is_empty() and n % 8 > 4 else 0
	if float(m.get("loss", 0.0)) > 0.1:
		var c := MarketingBE.cout_reseau(e, y)
		if c > 0.0 and float(G.cash) > 2.0 * c:
			G.cash = float(G.cash) - c
			m.net = int(m.net) + 1
	if not prod.is_empty() and n % 3 == 0:
		for s: Dictionary in MarketingBE.salons_ouverts(e):
			refus.append(MarketingBE.exposer(e, s.id, prod[0].id))
	if m.pend != null:
		MarketingBE.decider(e, n % 2)
	var evs := CompetitionBE.calendrier(int(G.y)).filter(func(x: Dictionary) -> bool: return int(x.q) == int(G.q))
	if not evs.is_empty() and not prod.is_empty() and n % 2 == 0:
		var autos := CompetitionBE.voitures(e)
		refus.append(CompetitionBE.engager(e, evs[0].key, autos[-1 if n % 4 == 0 else 0].id, CompetitionBE.pilotes(int(G.y))[2].n, n % 4))
	return refus


## Écarts entre l'état Godot `a` et l'état web `b` : clés du web seulement (Godot peut avoir des clés nulles en plus).
static func _etat_different(a: Variant, b: Variant, chemin := "G") -> String:
	if b is Dictionary:
		if not a is Dictionary:
			return "%s : %s" % [chemin, a]
		for k: String in b:
			if ["design", "lab", "e"].has(k) and chemin.contains("fx"):
				continue
			if k == "design":
				continue
			var r := _etat_different(a.get(k), b[k], chemin + "." + k)
			if r != "":
				return r
		return ""
	if b is Array:
		if not a is Array or (a as Array).size() != (b as Array).size():
			return "%s : tailles %s / %d" % [chemin, (a as Array).size() if a is Array else a, (b as Array).size()]
		for i in (b as Array).size():
			var r := _etat_different(a[i], b[i], "%s[%d]" % [chemin, i])
			if r != "":
				return r
		return ""
	if (b is float or b is int) and (a is float or a is int):
		return "" if _ecart(float(a), float(b)) < 1e-6 else "%s : %s / %s" % [chemin, a, b]
	return "" if a == b else "%s : %s / %s" % [chemin, a, b]


func _test_entreprise() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_entreprise_references.json"))
	var ecarts: Array[String] = []
	var trimestres := 0
	var calcul := 0
	for p: Dictionary in ref.parties:
		var e := EntrepriseBE.new()
		if p.nom == "fondation":
			e.fonder({"co": "Automobiles Durand", "y": 2026, "cash": 184200000.0, "debt": 15000.0, "fac": 2, "rep": 43.0})
		else:
			var y := int(str(p.nom).get_slice(" ", 0))
			e.nouvelle({"y": y, "diff": str(p.nom).get_slice(" ", 1), "co": "Marque %d" % y})
			e.accorder()
		e.graine = int(p.graine)
		var d := _etat_different(e.G, p.depart.G)
		if d == "":
			d = _different(e.S, p.depart.S, "S")
		for i in (p.suivi as Array).size():
			if d != "":
				break
			var refus := _jouer(e, i)
			var t0 := Time.get_ticks_usec()
			e.trimestre()
			calcul += Time.get_ticks_usec() - t0
			trimestres += 1
			d = _different([e.graine, e.G.cash, e.G.debt, e.G.rep, MarketingBE.etat(e).N, (e.G.news as Array).size(), e.G.lastQ.units, "|".join(refus), "%s / %s" % [e.G.news[0].t, e.G.news[0].d]], p.suivi[i], "trimestre %d" % i)
			(e.G.comp.show as Array).clear()
		if d == "":
			d = _etat_different(e.G, (p.points as Dictionary).values()[-1])
		if d == "":   # la sauvegarde relue en JSON donne la même suite
			var f := EntrepriseBE.new()
			f.lire(JSON.parse_string(JSON.stringify(e.ecrire(), "", false, true)))
			f.graine = 5
			e.graine = 5
			f.trimestre()
			e.trimestre()
			d = _different(f.ecrire(), e.ecrire(), "relue")
		if d != "":
			ecarts.append("%s · %s" % [p.nom, d.left(400)])
	for y: String in ref.lim:
		for k: String in ref.lim[y]:
			var d := _different(EpoquesBE.bornes(k, float(y)), ref.lim[y][k], "bornes %s %s" % [y, k])
			if d != "":
				ecarts.append(d)
	for y: String in ref.cal:
		var cal := {"ev": CompetitionBE.calendrier(int(y)).map(func(x: Dictionary) -> Array: return [x.key, x.q, x.date, x.n, x.track]), "pil": CompetitionBE.pilotes(int(y))}
		var d := _different(cal, ref.cal[y], "calendrier " + y)
		if d != "":
			ecarts.append(d)
	for x: Array in ref.mon:
		var moi := [EntrepriseBE.montant(x[0], x[1]), EntrepriseBE.nom_monnaie(x[1])]
		if moi != [x[2], x[3]]:
			ecarts.append("%s / %s" % [moi, x])
	return [ecarts.is_empty(), "%d parties, %d trimestres identiques, %.1f ms par trimestre ; %d écart(s) : %s" % [(ref.parties as Array).size(), trimestres, calcul / 1000.0 / maxi(1, trimestres), ecarts.size(), " | ".join(ecarts.slice(0, 7)) if not ecarts.is_empty() else "aucun"]]
