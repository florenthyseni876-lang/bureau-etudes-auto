extends SuiteTests
## Lot 1 — Voitures : les 66 modèles en 3D (scripts/voitures/, vehicule/carrosserie.gd).
## Recette (PLAN.md) : tous les modèles se construisent, aucune silhouette identique, rien d'enfoncé dans la tôle,
## construction < 30 ms avec le cache, ancres aux noms de MWCARS.anchor, 0-100 et vmax comparés aux fiches web.

## Modèles de la première livraison : citadines, compactes, berlines, break, SUV, sportives, utilitaire.
const LIVRAISON_1 := ["clio5", "twingo2", "golf7", "p308", "bmw320d", "passat8sw", "p3008", "a110", "mustang", "kangoo2", "c3", "classe_s"]

## Ancres exigées (mêmes noms que MWCARS.anchor de js/44).
const ANCRES := ["bay", "hubFL", "hubFR", "hubRL", "hubRR", "under", "oilPlug", "oilFilter", "battery", "airbox", "exhaust",
	"fuelCap", "coolant", "washer", "brakeFluid", "radiator", "oilCap", "dipstick", "alternator", "hoodPivot", "cabin", "headL", "tailL", "wiperD"]

## MWPHYS.performances de la version web, mesurées dans le navigateur par outils/voitures_web.js : [0-100 s, vmax km/h].
const REFERENCES_WEB := {
	"clio4": [10.56, 181.8],
	"clio5": [10.1, 189],
	"golf7": [10.26, 195.3],
	"p308": [9.72, 199.8],
	"bmw320d": [7.12, 240.3],
	"passat8sw": [8.44, 220.5],
	"p3008": [9.44, 190.8],
	"xc60": [7.9, 212.4],
	"zoe": [8.66, 141.3],
	"m3g80": [4.78, 249.3],
	"a110": [4.7, 249.3],
	"mustang": [4.88, 249.3],
}


func tests() -> Array:
	return [
		["Construction des modèles (livraison 1)", _test_construction],
		["Silhouettes de profil toutes différentes", _test_silhouettes],
		["Lissage et pièces enfoncées dans la tôle", _test_enfoncement],
		["Cache : construction < 30 ms, ancres", _test_cache],
		["Voiture d'un modèle : physique du catalogue", _test_voiture_modele],
		["0-100 km/h et vitesse maxi comparés à la version web", _test_performances],
	]


func _modeles() -> Array:
	var ids: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modeles="):
			ids = Array(a.get_slice("=", 1).split(","))
	if ids.is_empty():
		ids = LIVRAISON_1
	return ids


func _test_construction() -> Array:
	var lignes: Array[String] = []
	var ok := true
	for id: String in _modeles():
		var m := FabriqueVoitures.modele(id)
		if m.is_empty():
			ok = false
			lignes.append("%s : échec" % id)
			continue
		var tri: int = m.triangles
		var bon: bool = tri > 5000 and m.caisse.get_surface_count() >= 6
		ok = ok and bon
		lignes.append("%s %d tri %.0f ms" % [id, tri, m.temps_ms])
	return [ok, ", ".join(lignes)]


## Masque de profil (160 × 48, voiture ramenée à sa longueur) d'après les sections : comme 52-meca-studio.js.
func _masque(m: Dictionary) -> PackedByteArray:
	var S: FormeCaisse = m.S
	var masque := PackedByteArray()
	masque.resize(160 * 48)
	for cx in 160:
		var z := S.zr + (cx + 0.5) / 160.0 * S.L
		var bas := S.yb(z)
		var haut := S.top(z)
		if z > S.zrb and z < S.zc:
			haut = maxf(haut, S.roof_y(z))
		for cy in 48:
			var y := (cy + 0.5) / 48.0 * S.H * 1.02
			masque[cy * 160 + cx] = 1 if y >= bas and y <= haut else 0
	return masque


func _test_silhouettes() -> Array:
	var ids := _modeles()
	var masques := {}
	for id: String in ids:
		masques[id] = _masque(FabriqueVoitures.modele(id))
	var jumeaux: Array[String] = []
	var plus_proche := 1.0
	for a in ids.size():
		for b in range(a + 1, ids.size()):
			var ma: PackedByteArray = masques[ids[a]]
			var mb: PackedByteArray = masques[ids[b]]
			var diff := 0
			for k in ma.size():
				if ma[k] != mb[k]:
					diff += 1
			var part := float(diff) / ma.size()
			plus_proche = minf(plus_proche, part)
			if part < 0.01:
				jumeaux.append("%s/%s" % [ids[a], ids[b]])
	return [jumeaux.is_empty(), "%d silhouettes comparées ; écart minimal %.1f %% des pixels ; jumeaux : %s" % [ids.size(), plus_proche * 100.0, ", ".join(jumeaux) if not jumeaux.is_empty() else "aucun"]]


func _test_enfoncement() -> Array:
	var pire_global := 0.0
	var lignes: Array[String] = []
	var ok := true
	for id: String in _modeles():
		var m := FabriqueVoitures.modele(id)
		var S: FormeCaisse = m.S
		var li := CaisseVoiture.lissage([m.geo_coque, m.geo_habitacle])
		var o: Dictionary = m.pieces_caisse
		var pire := 0.0
		var ou := ""
		# mêmes pièces que 46-meca-lissage.js : verres, phares, feux, clignotants, chromes, puis les pneus
		for k: String in ["glass", "lens", "head", "tail", "amber", "chrome"]:
			for g: GeoVoiture in o[k]:
				for v in g.p:
					var pr := S.profondeur(v.x, v.y, v.z)
					if pr > pire:
						pire = pr
						ou = k
		for av: bool in [true, false]:
			var t: Dictionary = S.tF if av else S.tR
			var pn: GeoVoiture = RouesVoiture.roue(t, RouesVoiture.style_jante(S.car), 5).pneu
			var hub: Vector3 = m.ancres.hubFL if av else m.ancres.hubRL
			var j := 0
			while j < pn.p.size():
				var v := pn.p[j] + hub
				var pr := S.profondeur(v.x, v.y, v.z)
				if pr > pire:
					pire = pr
					ou = "pneu"
				j += 3
		pire_global = maxf(pire_global, pire)
		var bon: bool = pire <= 0.006 and float(li.moyenne) < 17.0 and int(m.n_tranches) >= 60
		ok = ok and bon
		lignes.append("%s %d tr. %.1f° %.1f mm%s" % [id, m.n_tranches, li.moyenne, pire * 1000.0, (" (" + ou + ")") if pire > 0.006 else ""])
	return [ok, "tranches (≥ 60), angle moyen entre normales voisines (< 17°), enfoncement maxi (≤ 6 mm) : " + ", ".join(lignes)]


func _test_cache() -> Array:
	var id := "golf7"
	FabriqueVoitures.modele(id)
	var t0 := Time.get_ticks_usec()
	var c := Carrosserie.new()
	add_child(c)
	c.construire_modele(id, Color.RED)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var manque: Array[String] = []
	for a: String in ANCRES:
		if c.ancre(a) == Vector3.INF:
			manque.append(a)
	var dims := "L %.3f W %.3f empattement %.3f voie %.2f rayon de roue %.3f" % [c.L, c.W, c.WB, c.voie, c.rayon_roue]
	var roues_ok := c.roues.size() == 4 and absf(c.roues[0].position.z - c.WB * 0.5) < 0.01
	c.queue_free()
	return [ms < 30.0 and manque.is_empty() and roues_ok, "carrosserie instanciée en %.1f ms (cache) ; %s ; ancres manquantes : %s ; roues à ±WB/2 : %s" % [ms, dims, ", ".join(manque) if not manque.is_empty() else "aucune", roues_ok]]


func _test_voiture_modele() -> Array:
	var v := Voiture.new()
	v.modele_id = "clio5"
	v.couleur = Color(0.8, 0.2, 0.1)
	jeu.add_child(v)
	v.placer(Vector3(-20, 0, Ville.VOIE), PI * 0.5)
	await _images(2)
	var perf := v.physique.performances()
	var ok := v.carrosserie.modele_id == "clio5" and absf(v.physique.L - 4.05) < 0.1
	var msg := "%s : L %.3f m, 0-100 en %.1f s, vmax %.0f km/h" % [v.nom_affiche, v.physique.L, perf.t100, perf.vmax]
	v.queue_free()
	return [ok, msg]


func _test_performances() -> Array:
	var lignes: Array[String] = []
	var bons := 0
	for id: String in REFERENCES_WEB:
		var p := PhysiqueVoiture.creer(Catalogues.fiche_physique(id))
		var perf := p.performances()
		var ref: Array = REFERENCES_WEB[id]
		var e100 := float(perf.t100) / float(ref[0]) - 1.0
		var ev := float(perf.vmax) / float(ref[1]) - 1.0
		var bon := absf(e100) <= 0.05 and absf(ev) <= 0.05
		bons += 1 if bon else 0
		lignes.append("%s %.1f s (web %.1f) %.0f km/h (web %.0f)%s" % [id, perf.t100, ref[0], perf.vmax, ref[1], "" if bon else " ÉCART"])
	# recette du lot 1 : 10 modèles conformes. Les boîtes électrique et à double embrayage (MWBOX, js/07c) relèvent du lot 3.
	return [bons >= 10, "%d/%d modèles à ±5 %% : %s" % [bons, REFERENCES_WEB.size(), ", ".join(lignes)]]
