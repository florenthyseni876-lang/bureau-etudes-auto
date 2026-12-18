class_name FabriqueVoitures
extends RefCounted
## Fabrique des 66 modèles (équivalent de buildGeo de js/44) : construit une fois par modèle tous les maillages
## (caisse, capot, habitacle, compartiment moteur, dessous, roues, freins, niveau de détail lointain) et les repères,
## puis les garde en cache : les voitures suivantes du même modèle ne coûtent que l'instanciation des nœuds.
##
##   FabriqueVoitures.modele(id) → Dictionary (voir _construire) ; FabriqueVoitures.est_en_cache(id) ; vider_cache()
##
## Repère : celui de la version web (+X à gauche, +Z vers l'avant, sol à y = 0, ORIGINE AU MILIEU DE LA LONGUEUR).
## La carrosserie (vehicule/carrosserie.gd) décale tout de `-centre_essieux` pour mettre l'origine entre les essieux.

## Version du générateur : à monter quand la géométrie change (invalide les caches).
const VERSION := 1

## Surfaces de la caisse, dans cet ordre.
const SURFACES := ["peinture", "garniture", "chrome", "verre", "optique", "phares", "feux", "orange", "miroir"]

static var _cache := {}
static var dernier_temps_ms := 0.0     ## durée de la dernière construction complète (sans cache)


static func est_en_cache(id: String) -> bool:
	return _cache.has(id)


static func vider_cache() -> void:
	_cache.clear()


static func modele(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var car := Catalogues.voiture(id)
	if car.is_empty():
		push_error("Modèle de voiture inconnu : " + id)
		return {}
	var t0 := Time.get_ticks_usec()
	var m := _construire(car)
	dernier_temps_ms = (Time.get_ticks_usec() - t0) / 1000.0
	m.temps_ms = dernier_temps_ms
	_cache[id] = m
	return m


static func _sorties() -> Dictionary:
	var o := {}
	for k: String in ["paint", "dark", "trim", "chrome", "glass", "lens", "head", "tail", "amber", "mirror", "wiper", "blade_d"]:
		o[k] = []
	return o


## Construction complète d'un modèle (ordre de buildSteps de js/44b, puis buildGeo de js/44).
static func _construire(car: Dictionary) -> Dictionary:
	var S := FormeCaisse.creer(car)
	var o := _sorties()
	var g_coque := CaisseVoiture.coque(S)
	var g_hab := CaisseVoiture.habitacle(S)
	o.paint.append(g_coque)
	o.paint.append(g_hab)
	CaisseVoiture.vitres(S, o)
	var capot := CaisseVoiture.capot(S)
	FlancsVoiture.reperes_de_portes(S)
	var phare := VisageVoiture.visage(S, o)
	PoupeVoiture.feux_arriere(S, o)
	PoupeVoiture.echappement(S, o)
	PoupeVoiture.plaques(S, o)
	FlancsVoiture.joints_de_portes(S, o)
	FlancsVoiture.poignees(S, o)
	FlancsVoiture.retroviseurs(S, o)
	FlancsVoiture.bas_de_caisse(S, o)
	FlancsVoiture.airbumps(S, o)
	FlancsVoiture.ecopes(S, o)
	FlancsVoiture.baguette_de_porte(S, o)
	FlancsVoiture.ourlets_de_roue(S, o)
	FlancsVoiture.coquilles_de_roue(S, o)
	FlancsVoiture.trappe_carburant(S, o)
	FlancsVoiture.baguettes(S, o)
	FlancsVoiture.barres_de_toit(S, o)
	FlancsVoiture.essuie_glaces(S, o)

	# ── caisse : une surface par matière ; les noirs (joints, cadres) et les garnitures partagent une surface colorée ──
	var sombre := Color(0.035, 0.036, 0.04)
	var gris := Color(0.12, 0.125, 0.135)
	var garn := GeoVoiture.new()
	for g: GeoVoiture in o.dark:
		garn.ajouter(g.colorer(sombre))
	for g: GeoVoiture in o.trim + o.wiper + o.blade_d:
		garn.ajouter(g.colorer(gris))
	var listes := [o.paint, [garn], o.chrome, o.glass, o.lens, o.head, o.tail, o.amber, o.mirror]
	var mats := [MateriauxVoiture.peinture(Color.GRAY), MateriauxVoiture.garniture(), MateriauxVoiture.chrome(), MateriauxVoiture.verre(),
		MateriauxVoiture.verre_optique(), MateriauxVoiture.feux(false), MateriauxVoiture.feux(true), MateriauxVoiture.orange(), MateriauxVoiture.miroir()]
	var caisse := ArrayMesh.new()
	var triangles := 0
	var index_surfaces := {}
	for k in listes.size():
		var g := GeoVoiture.fusionner(listes[k])
		if g.nb_sommets() == 0:
			continue
		index_surfaces[SURFACES[k]] = caisse.get_surface_count()
		triangles += g.nb_triangles()
		g.vers_surface(caisse, mats[k], SURFACES[k])

	var capot_mesh := ArrayMesh.new()
	(capot[0] as GeoVoiture).vers_surface(capot_mesh, mats[0], "peinture")
	(capot[1] as GeoVoiture).vers_surface(capot_mesh, MateriauxVoiture.dessous_capot(), "doublure")

	# ── dessous : plancher sombre et voûtes de roues ; il s'interrompt sous le compartiment moteur ──
	var hw := S.hw
	var ubel := GeoVoiture.new()
	var rangee := func(z: float, de: int, a: int) -> Dictionary:
		var wf := S.end_f(z).x
		var y := S.yb(z) - 0.002
		var y_f := S.yfl(z) + 0.108
		var ax := 0.86 * hw * wf
		var mx := 0.62 * hw * wf
		var tout := [Vector2(-ax, y), Vector2(-mx, y), Vector2(-mx, y_f), Vector2(mx, y_f), Vector2(mx, y), Vector2(ax, y)]
		return {"z": z, "pts": PackedVector2Array(tout.slice(de, a)), "ferme": false}
	for sel: Array in [[0, 3], [3, 6]]:
		var anneaux := []
		for z in S.zs:
			anneaux.append(rangee.call(z, sel[0], sel[1]))
		ubel.ajouter(GeoVoiture.loft(anneaux, true))
	for course: Array in [Array(S.zs).filter(func(z: float) -> bool: return z <= S.lid_lo + 0.0005), Array(S.zs).filter(func(z: float) -> bool: return z >= S.lid_hi - 0.0005)]:
		if course.size() > 1:
			var anneaux := []
			for z: float in course:
				anneaux.append(rangee.call(z, 2, 4))
			ubel.ajouter(GeoVoiture.loft(anneaux, true))

	var tF := S.tF
	var tR := S.tR
	var wxF: float = hw - float(tF.w) / 2.0 - 0.015
	var wxR: float = hw - float(tR.w) / 2.0 - 0.015
	var hab := HabitacleVoiture.interieur(S)
	var bay_z := (S.lid_lo + S.lid_hi) / 2.0
	var front := str(car.get("loc", "front")) == "front"
	var trans := str(car.get("ori", "T")) == "T"
	var e_zc := (S.zc + 0.3 if trans else S.zc + 0.5) if front else bay_z
	var ch := ChassisVoiture.construire(car, {
		"topF": maxf(S.top(S.afz), minf(S.top(S.afz) + 0.3, S.gdz(S.afz))), "gc": S.gc, "hw": hw, "W": S.W, "L": S.L,
		"tF": tF, "tR": tR, "afz": S.afz, "arz": S.arz, "zf": S.zf, "zr": S.zr, "wxF": wxF, "wxR": wxR, "eZ": e_zc,
		"exX": S.reperes.get("ex_x", hw * 0.42), "zc": S.zc, "fuelZ": (S.reperes.carburant as Vector3).z, "ubel": ubel})

	# ── ancres (mêmes noms que MWCARS.anchor) : formule de js/44, puis châssis, puis compartiment moteur ──
	var e_z := (S.afz + S.zc) / 2.0 - 0.02 if front else bay_z
	var gc := S.gc
	var ancres := {
		"bay": Vector3(0, gc + 0.1, bay_z),
		"hubFL": Vector3(wxF, tF.rt, S.afz), "hubFR": Vector3(-wxF, tF.rt, S.afz),
		"hubRL": Vector3(wxR, tR.rt, S.arz), "hubRR": Vector3(-wxR, tR.rt, S.arz),
		"under": Vector3(0, gc, (S.afz + S.arz) / 2.0),
		"oilPlug": Vector3(0, gc - 0.02, e_z), "oilFilter": Vector3(0.2, gc, e_z),
		"battery": Vector3(0.55, 0.55, bay_z + (0.35 if front else 0.0)), "airbox": Vector3(-0.5, 0.62, bay_z + 0.3),
		"exhaust": Vector3(S.reperes.get("ex_x", hw * 0.42), 0.14, S.zr + 0.02), "fuelCap": S.reperes.carburant,
		"coolant": Vector3(0.3, 0.8, bay_z - 0.2), "washer": Vector3(-0.6, 0.55, bay_z + 0.35),
		"brakeFluid": Vector3(0.36, 0.78, S.lid_lo + 0.06), "radiator": Vector3(0, 0.5, S.lid_hi - 0.1),
		"oilCap": Vector3(0, 0.95, bay_z), "dipstick": Vector3(0.2, 0.8, bay_z), "alternator": Vector3(0.3, 0.4, bay_z + 0.1),
		"hoodPivot": Vector3(0, capot[3], S.lid_lo), "cabin": Vector3(hab.sx, 0.95, hab.z_siege),
		"headL": phare, "tailL": S.reperes.feu_arriere, "wiperD": S.reperes.essuie_glace,
	}
	ancres.merge(ch.ancres, true)
	var baie := HabitacleVoiture.baie(S, ancres)

	var interieur := ArrayMesh.new()
	(hab.geo as GeoVoiture).vers_surface(interieur, MateriauxVoiture.couleurs_sommets(), "habitacle")
	var dessous := ArrayMesh.new()
	(ch.complet as GeoVoiture).vers_surface(dessous, MateriauxVoiture.couleurs_sommets(), "dessous")
	var baie_mesh := ArrayMesh.new()
	(baie.geo as GeoVoiture).vers_surface(baie_mesh, MateriauxVoiture.couleurs_sommets(), "baie")

	# ── roues et freins ──
	var cat := str(car.get("cat", ""))
	var nn := 4 if cat == "pop" and str(car.get("body", "")) != "sedan" and str(car.get("kind", "")) == "citadine" else 5
	var style := RouesVoiture.style_jante(car)
	var genre_jante := "steel" if str(car.get("rim", "")) == "steel" else ("graph" if str(car.get("rimC", "")) == "graph" else "alu")
	var roues := {}
	for av: bool in [true, false]:
		var t: Dictionary = tF if av else tR
		var r := RouesVoiture.roue(t, style, nn)
		var rm := ArrayMesh.new()
		(r.pneu as GeoVoiture).vers_surface(rm, MateriauxVoiture.pneu(), "pneu")
		(r.jante as GeoVoiture).vers_surface(rm, MateriauxVoiture.jante(genre_jante), "jante")
		var f := RouesVoiture.frein(car, av)
		var fm := ArrayMesh.new()
		(f.disque as GeoVoiture).vers_surface(fm, MateriauxVoiture.disque(f.tambour), "disque")
		if f.etrier != null:
			(f.etrier as GeoVoiture).vers_surface(fm, MateriauxVoiture.etrier(cat), "etrier")
		var rl := RouesVoiture.roue_lointaine(t)
		var lm := ArrayMesh.new()
		(rl.pneu as GeoVoiture).vers_surface(lm, MateriauxVoiture.pneu(), "pneu")
		(rl.jante as GeoVoiture).vers_surface(lm, MateriauxVoiture.jante(genre_jante), "jante")
		roues["av" if av else "ar"] = {"roue": rm, "frein": fm, "loin": lm, "rt": t.rt, "w": t.w}

	return {
		"id": str(car.id), "car": car, "S": S,
		"caisse": caisse, "surfaces": index_surfaces, "capot": capot_mesh, "interieur": interieur, "dessous": dessous,
		"baie": baie_mesh, "roues": roues, "lointain": _lointain(S, o.glass),
		"triangles": triangles, "n_tranches": S.n_tranches,
		"geo_coque": g_coque, "geo_habitacle": g_hab, "pieces_caisse": o,
		"chassis": ch, "ancres": ancres, "habitacle": hab,
		"capot_longueur": capot[2], "capot_pivot": Vector3(0, capot[3], S.lid_lo), "capot_arriere": S.rear_lid,
		"centre_essieux": (S.afz + S.arz) / 2.0, "voie_av": 2.0 * wxF, "voie_ar": 2.0 * wxR,
		"plaque_av": S.reperes.plaque_av, "plaque_ar": S.reperes.plaque_ar, "phare": phare,
		"temps_ms": 0.0,
	}


## Niveau de détail lointain : coque et habitacle à une tranche sur trois et un point sur deux, toit fermé,
## vitres sombres opaques ; deux surfaces.
static func _lointain(S: FormeCaisse, vitres: Array) -> ArrayMesh:
	var choix := []
	for k in S.zs.size():
		if k % 3 == 0 or k == S.zs.size() - 1:
			choix.append(S.zs[k])
	var reduire := func(r: Dictionary) -> Dictionary:
		var pts: PackedVector2Array = r.pts
		var n := pts.size()
		var moitie := n / 2
		var out := PackedVector2Array()
		for k in moitie:
			if k % 2 == 0 or k == moitie - 1:
				out.append(pts[k])
		for k in range(moitie, n):
			if (k - moitie) % 2 == 0 or k == n - 1:
				out.append(pts[k])
		return {"z": r.z, "pts": out, "ferme": true, "saut": [out.size() / 2 - 1]}
	var anneaux := []
	for z: float in choix:
		anneaux.append(reduire.call(S.anneau(z, false)))
	var coque := GeoVoiture.loft(anneaux, true)
	var hab := []
	for k in 21:
		var z := S.zrb + (S.zc - S.zrb) * (0.5 - 0.5 * cos(PI * k / 20.0))
		var r := S.anneau_habitacle(z)
		r.saut = [(r.pts as PackedVector2Array).size() / 2 - 1]
		hab.append(r)
	var g_hab := GeoVoiture.loft(hab, true)
	var m := ArrayMesh.new()
	var peinture := GeoVoiture.fusionner([coque, g_hab])
	peinture.vers_surface(m, MateriauxVoiture.peinture(Color.GRAY), "peinture")
	GeoVoiture.fusionner(vitres).vers_surface(m, MateriauxVoiture.uni(Color(0.03, 0.04, 0.05), 0.08, 0.6), "vitrage")
	return m
