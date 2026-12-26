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


## Modèles sans champ `doors` au catalogue (5 par défaut) qui n'ont en vrai qu'une porte par côté.
const SANS_PORTE_ARRIERE := ["p911", "twingo2"]


func tests() -> Array:
	return [
		["Construction des 66 modèles", _test_construction],
		["Silhouettes de profil toutes différentes", _test_silhouettes],
		["Lissage et pièces enfoncées dans la tôle", _test_enfoncement],
		["Compartiment moteur : 66 modèles, tout tient sous le capot, pièces selon le moteur", _test_compartiments],
		["Compartiment moteur : détail à l'ouverture, pièces déposées, un seul maillage, rien voiture fermée", _test_baie_detaillee],
		["Dessous d'une voiture levée : 66 modèles, repères et étiquettes inchangés, rien sous la garde au sol", _test_dessous_fins],
		["Dessous : version fine levée, silencieux et suspension déposés puis remis, simple au sol", _test_dessous_leve],
		["Cache : construction < 30 ms, ancres", _test_cache],
		["Voiture d'un modèle : physique du catalogue", _test_voiture_modele],
		["0-100 km/h et vitesse maxi comparés à la version web", _test_performances],
		["Apparition d'un nouveau modèle en jeu : pire image", _test_apparition, MESURE],
		["Passages de roue : ni tôle ni habitacle dans l'arche (66 modèles)", _test_arches],
		["Rétroviseur intérieur : visible en entier en regardant devant, au-dessus de l'horizon (66 modèles, 16:9 et 16:10)", _test_retroviseur_visible],
		["Vue du conducteur : 66 modèles, dehors par les vitres seulement, jamais par un jour", _test_vue_du_conducteur],
		["Habitacles léger et détaillé : rien ne traverse la tôle, les vitres ni le toit (66 modèles)", _test_habitacles_dans_la_tole],
		["Aucune forme d'emblème de marque", _test_emblemes],
		["Extérieur : optiques vitrées, posées sur la tôle, aucun appel de dessin de plus (66 modèles)", _test_exterieur],
		["Pièces du moteur visibles capot ouvert (66 modèles)", _test_pieces_visibles],
		["Même catégorie, profils différents : 1,5 % au moins (66 modèles)", _test_profils_categories],
		["Petites voitures reconnaissables : profils différents à taille égale", _test_profils_citadines],
		["Nez et poupe fermés : aucun trou dans l'axe (66 modèles)", _test_bouts_fermes],
		["Habitacle détaillé : rien ne perce les vitres ni la tôle (66 modèles)", _test_habitacle_dedans],
		["Habitacle détaillé : peu d'appels de rendu vu de l'extérieur", _test_appels_habitacle],
		["Portes : poignées, découpes et bas de caisse (66 modèles)", _test_portes],
		["Client au début d'une partie : sa voiture passe devant dans le préchauffage, il arrive sans figer l'image", _test_client_prechauffage],
		["Voiture attendue par le joueur : calculée avant toutes celles déjà en file, même demandées avant elle", _test_modele_presse],
	]


## Tout le catalogue (66 modèles).
func _modeles() -> Array:
	return Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id))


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
	return [ok, "%d modèles : %s" % [lignes.size(), ", ".join(lignes)]]


## Masque de profil (160 × 48, voiture ramenée à sa longueur), comme 52-meca-studio.js : toutes les pièces de la caisse
## et les pneus, projetés de côté (caméra orthographique de −L/2 − 5 cm à L/2 + 5 cm, de −5 cm à H + 5 cm).
func _masque(m: Dictionary) -> PackedByteArray:
	var S: FormeCaisse = m.S
	var masque := PackedByteArray()
	masque.resize(160 * 48)
	var geos: Array = []
	for k: String in m.pieces_caisse:
		geos.append_array(m.pieces_caisse[k])
	for av: bool in [true, false]:
		var pn: GeoVoiture = RouesVoiture.roue(S.tF if av else S.tR, RouesVoiture.style_jante(S.car), 5).pneu
		var hub: Vector3 = m.ancres.hubFL if av else m.ancres.hubRL
		geos.append(pn.copie().tf(hub))
	var sx := 160.0 / (S.L + 0.1)
	var sy := 48.0 / (S.H + 0.1)
	for g: GeoVoiture in geos:
		var k := 0
		while k < g.i.size():
			var a := Vector2((g.p[g.i[k]].z - S.zr + 0.05) * sx, (S.H + 0.05 - g.p[g.i[k]].y) * sy)
			var b := Vector2((g.p[g.i[k + 1]].z - S.zr + 0.05) * sx, (S.H + 0.05 - g.p[g.i[k + 1]].y) * sy)
			var c := Vector2((g.p[g.i[k + 2]].z - S.zr + 0.05) * sx, (S.H + 0.05 - g.p[g.i[k + 2]].y) * sy)
			k += 3
			var x0 := maxi(0, ceili(minf(a.x, minf(b.x, c.x)) - 0.5))
			var x1 := mini(159, floori(maxf(a.x, maxf(b.x, c.x)) - 0.5))
			var y0 := maxi(0, ceili(minf(a.y, minf(b.y, c.y)) - 0.5))
			var y1 := mini(47, floori(maxf(a.y, maxf(b.y, c.y)) - 0.5))
			if x1 < x0 or y1 < y0:
				continue
			var aire := (b - a).cross(c - a)
			if absf(aire) < 1e-9:
				continue
			for py in range(y0, y1 + 1):
				for px in range(x0, x1 + 1):
					var q := Vector2(px + 0.5, py + 0.5)
					var w0 := (b - q).cross(c - q) / aire
					var w1 := (c - q).cross(a - q) / aire
					if w0 >= 0.0 and w1 >= 0.0 and w0 + w1 <= 1.0:
						masque[py * 160 + px] = 1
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
						ou = "%s en %.2f, %.2f, %.2f" % [k, v.x, v.y, v.z]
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
	var detail := ", ".join(c.detail_construction.keys().map(func(k: String) -> String: return "%s %.1f" % [k, c.detail_construction[k]]))
	var dims := "(" + detail + " ms) ; L %.3f W %.3f empattement %.3f voie %.2f rayon de roue %.3f" % [c.L, c.W, c.WB, c.voie, c.rayon_roue]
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


## Le préchauffage calcule les modèles en tâche de fond ; une fois fini, faire apparaître des voitures de modèles
## jamais instanciés ne doit pas faire sauter d'image (on mesure l'instanciation et les images suivantes).
func _test_apparition() -> Array:
	FabriqueVoitures.vider_cache()
	var pre: PrechauffageVoitures = jeu.get_node("ModuleVoitures/Prechauffage")
	pre.queue_free()
	await _images(1)
	var p := PrechauffageVoitures.new()
	var ids := ["xc60", "huracan", "trafic3", "spring"]
	# les 66 modèles (≈ 30 s ; le lanceur accorde 10 min)
	jeu.add_child(p)
	var t0 := Time.get_ticks_msec()
	var pire_pendant := 0.0
	var avant := Time.get_ticks_usec()
	while not p.fini and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
		var maintenant := Time.get_ticks_usec()
		pire_pendant = maxf(pire_pendant, (maintenant - avant) / 1000.0)
		avant = maintenant
	var duree := (Time.get_ticks_msec() - t0) / 1000.0
	var pire := 0.0
	for id: String in ids:
		var a := Time.get_ticks_usec()
		var v := Voiture.new()
		v.modele_id = id
		jeu.add_child(v)
		v.placer(Vector3(-30, 0, Ville.VOIE), 0.0)
		await get_tree().process_frame
		pire = maxf(pire, (Time.get_ticks_usec() - a) / 1000.0)
		v.queue_free()
	p.queue_free()
	var ok := p.fini and pire < 33.0 and pire_pendant < 50.0
	return [ok, "préchauffage de %d modèles en %.1f s (%d fils), pire image pendant le préchauffage %.1f ms ; apparition d'un modèle neuf (instanciation + 1 image) : pire %.1f ms" % [66, duree, p._paralleles, pire_pendant, pire]]


## Règle « aucun logo » (version commerciale) : aucun modèle ne construit de forme d'emblème de marque ; tous ont le même
## support neutre, et le générateur ne contient plus de fonction qui en dessine.
## Aucun sommet de la tôle ni de l'habitacle détaillé dans le volume de la roue, plus de 1 cm à l'intérieur de l'arche ; rien de
## l'habitacle au-dessus du capot, devant le pare-brise.
func _test_arches() -> Array:
	var defauts: Array[String] = []
	for id: String in _modeles():
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		c.detailler_habitacle(true)
		var S: FormeCaisse = c.modele.S
		var sommets := {"tôle": (c.modele.geo_coque as GeoVoiture).p, "habitacle": PackedVector3Array()}
		for mi: MeshInstance3D in c.interieur.find_children("*", "MeshInstance3D", true, false):
			if mi.name == "Doublure":
				continue                   # la tôle elle-même, à l'envers
			var t := c.global_transform.affine_inverse() * mi.global_transform
			for v: Vector3 in mi.mesh.get_faces():
				sommets["habitacle"].append(t * v - c._decalage)
		for nom: String in sommets:
			var pire := ""
			for v: Vector3 in sommets[nom]:
				if nom == "habitacle" and v.z > S.zc + 0.03 and absf(v.x) < S.hw * 0.6 and v.y > S.top(v.z):
					pire = "%s : habitacle au-dessus du capot en %s" % [id, v]
				if nom == "habitacle" and absf(v.x) > S.hw * 0.75 and v.y > S.gc + 0.1 and v.y < S.hb - 0.05 and absf(v.x) > S.x_flanc(snappedf(v.z, 0.02), snappedf(v.y, 0.02)) + 0.002 \
						and absf(v.x) > S.x_flanc(v.z, v.y) + 0.002:   # mesure rapide, puis exacte : l'arrondi peut tomber dans l'arche
					pire = "%s : habitacle à travers la porte en %s, tôle à %.3f" % [id, v, S.x_flanc(v.z, v.y)]
				if absf(v.x) < S.hw * 0.54:
					continue
				for r: Array in S.roues:
					var R := S.arch_r(r[1]) - 0.01
					if Vector2(v.z - float(r[0]), maxf(0.0, v.y - float(r[1])) / 0.97).length() < R and v.y > S.gc + 0.05:
						pire = "%s : %s dans l'arche en %s" % [id, nom, v]
			if pire != "":
				defauts.append(pire)
		c.free()
	return [defauts.is_empty(), "66 modèles ; défauts : %d %s" % [defauts.size(), " | ".join(defauts.slice(0, 12))]]


## Les deux habitacles (léger : circulation et voitures garées ; détaillé : vue de près) restent dans la tôle, les vitres et le toit :
## chaque triangle est vérifié tous les 6 cm, car un grand panneau plat peut traverser un flanc creusé entre deux sommets.
func _test_habitacles_dans_la_tole() -> Array:
	var defauts: Array[String] = []
	var points := 0
	for id: String in _modeles():
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		var S: FormeCaisse = c.modele.S
		for nom: String in ["léger", "détaillé"]:
			if nom == "détaillé":
				c.detailler_habitacle(true)
			var pire := ""
			var ecart := 0.004
			for mi: MeshInstance3D in c.interieur.find_children("*", "MeshInstance3D", true, false):
				if mi.name == "Doublure":
					continue                   # la tôle elle-même à l'envers, invisible de dehors
				var t := c.global_transform.affine_inverse() * mi.global_transform
				var f := mi.mesh.get_faces()
				for k in range(0, f.size(), 3):
					var a := t * f[k] - c._decalage
					var b := t * f[k + 1] - c._decalage
					var d := t * f[k + 2] - c._decalage
					if maxf(absf(a.x), maxf(absf(b.x), absf(d.x))) < S.hw * 0.6 and maxf(a.y, maxf(b.y, d.y)) < S.hb - 0.1:
						continue
					var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(d), d.distance_to(a))) / 0.06), 1, 40)
					for i in n + 1:
						for j in n + 1 - i:
							var q := a + (b - a) * (float(i) / n) + (d - a) * (float(j) / n)
							points += 1
							if q.y < S.gc + 0.1:
								continue
							# en deçà de 0,54 demi-largeur, le fond du passage de roue sépare déjà l'habitacle de la roue
							var e := maxf(absf(q.x) - maxf(S.hw * 0.54, S.demi_largeur_en(q.z, q.y)), minf(q.y - S.dessus_en(q.z, q.x), 1.0))
							if e > ecart:
								ecart = e
								pire = "%s %s : %s dépasse de %.0f mm en %s" % [id, nom, mi.name, e * 1000.0, q]
			if pire != "":
				defauts.append(pire)
		c.free()
	return [defauts.is_empty(), "66 modèles, 2 habitacles, %d points ; défauts : %d %s" % [points, defauts.size(), " | ".join(defauts.slice(0, 40))]]


## Premier obstacle visible depuis `o` dans la direction `d` : une face tournée vers l'œil, ou toute face si `deux_faces` ; distance ou INF.
func _obstacle(tm: TriangleMesh, o: Vector3, d: Vector3, deux_faces: bool) -> float:
	var parcouru := 0.0
	for essai in 12:
		var r := tm.intersect_ray(o + d * parcouru, d)
		if r.is_empty():
			return INF
		var l := o.distance_to(r.position)
		if deux_faces or (r.normal as Vector3).dot(d) < 0.0:
			return l
		parcouru = l + 0.0005
	return INF


## Depuis les yeux du conducteur, dans toutes les directions : on voit l'habitacle, ou dehors à travers une vitre ; jamais dehors par un
## jour, ni la tôle peinte par l'intérieur (elle n'a qu'une face : la voir, c'est voir à travers).
func _test_vue_du_conducteur() -> Array:
	var defauts: Array[String] = []
	var rayons := 0
	var par_vitre := 0
	for id: String in _modeles():
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		c.detailler_habitacle(true)
		# pièces de l'habitacle : visibles des deux côtés ; doublure : du seul côté du conducteur
		var pieces := PackedVector3Array()
		var doublure := PackedVector3Array()
		for mi: MeshInstance3D in c.interieur.find_children("*", "MeshInstance3D", true, false):
			var t := c.suspendu.global_transform.affine_inverse() * mi.global_transform
			for v: Vector3 in mi.mesh.get_faces():
				if mi.name == "Doublure":
					doublure.append(t * v)
				else:
					pieces.append(t * v)
		var verre := PackedVector3Array()
		for g: GeoVoiture in c.modele.pieces_caisse.glass:
			for k: int in g.i:
				verre.append(g.p[k] + c._decalage)
		var tm := TriangleMesh.new()
		tm.create_from_faces(pieces)
		var td := TriangleMesh.new()
		td.create_from_faces(doublure)
		var tv := TriangleMesh.new()
		tv.create_from_faces(verre)
		var jours := 0
		var ou := ""
		for i in 180:
			for j in 73:
				var lacet := TAU * i / 180.0
				var site := lerpf(-1.45, 1.45, j / 72.0)
				var d := Vector3(sin(lacet) * cos(site), sin(site), cos(lacet) * cos(site))
				rayons += 1
				if _obstacle(tm, c.oeil_conducteur, d, true) < INF or _obstacle(td, c.oeil_conducteur, d, false) < INF:
					continue
				# à 2° près (2 à 3 cm) : au bord du verre, entre lui et son joint en retrait, on voit la même chose que par la vitre
				if [Vector3.ZERO, Vector3(0.035, 0, 0), Vector3(-0.035, 0, 0), Vector3(0, 0.035, 0), Vector3(0, -0.035, 0), Vector3(0, 0, 0.035), Vector3(0, 0, -0.035)].any(
						func(e: Vector3) -> bool: return _obstacle(tv, c.oeil_conducteur, (d + e).normalized(), true) < INF):
					par_vitre += 1
					continue
				# un jour de 2 mm de large laisse aussi passer trois des huit rayons voisins, à 0,1° ; une fente plus fine fait moins d'un pixel
				var u := d.cross(Vector3.UP).normalized() * 0.0017
				var w := u.cross(d)
				var voisins := 0
				for e: Vector3 in [u, -u, w, -w, u + w, u - w, w - u, -u - w]:
					var v := (d + e).normalized()
					if _obstacle(tm, c.oeil_conducteur, v, true) == INF and _obstacle(td, c.oeil_conducteur, v, false) == INF:
						voisins += 1
				if voisins < 3:
					continue
				jours += 1
				ou = "lacet %.0f°, site %.0f°" % [rad_to_deg(lacet), rad_to_deg(site)]
		if jours > 0:
			defauts.append("%s : %d (%s)" % [id, jours, ou])
		c.free()
	return [defauts.is_empty(), "66 modèles, %d rayons dont %d par une vitre ; modèles où l'on voit dehors par un jour : %d %s" % [rayons, par_vitre, defauts.size(), " | ".join(defauts.slice(0, 70))]]


## Rétroviseur intérieur : en regardant droit devant, on le voit en entier (vue intérieure du jeu, 72°, écrans 16:9 et 16:10), rien ne
## le cache, et il reste au-dessus de l'horizon pour ne pas masquer la route.
func _test_retroviseur_visible() -> Array:
	var defauts: Array[String] = []
	var marge := INF
	var h := tan(deg_to_rad(36.0))
	for id: String in _modeles():
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		c.detailler_habitacle(true)
		var hab := c.interieur as Habitacle
		var pieces := PackedVector3Array()
		for mi: MeshInstance3D in hab.find_children("*", "MeshInstance3D", true, false):
			var t := c.suspendu.global_transform.affine_inverse() * mi.global_transform
			for v: Vector3 in mi.mesh.get_faces():
				pieces.append(t * v)
		var tm := TriangleMesh.new()
		tm.create_from_faces(pieces)
		var o := c.oeil_conducteur
		var tete := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.09), o)
		var b := Basis.from_euler(Vector3(0.05, 0.12, 0))
		for sx: float in [-0.5, 0.0, 0.5]:
			for sy: float in [-0.5, 0.5]:
				var p := hab.miroir + b * Vector3(sx * Habitacle.MIROIR.x, sy * Habitacle.MIROIR.y, -0.016)
				var q := tete.affine_inverse() * p
				for ecran: float in [16.0 / 9.0, 16.0 / 10.0]:
					var m := minf(1.0 - absf(q.x / -q.z) / (h * ecran), 1.0 - absf(q.y / -q.z) / h) if q.z < 0.0 else -1.0
					marge = minf(marge, m)
					if m < 0.0:
						defauts.append("%s : hors de l'image de %.0f %%" % [id, -m * 100.0])
				if p.y <= o.y:
					defauts.append("%s : sous l'horizon" % id)
				var vers := hab.miroir + (p - hab.miroir) * 0.9
				if _obstacle(tm, o, (vers - o).normalized(), true) < o.distance_to(vers) - 0.03:
					defauts.append("%s : caché par une pièce" % id)
		c.free()
	return [defauts.is_empty(), "66 modèles ; bord de l'image au plus près : %.0f %% ; défauts : %d %s" % [marge * 100.0, defauts.size(), " | ".join(defauts.slice(0, 14))]]


func _test_exterieur() -> Array:
	var defauts: Array[String] = []
	var tri := [1 << 30, 0]
	var jantes := 0
	for id: String in _modeles():
		var m := FabriqueVoitures.modele(id)
		var S: FormeCaisse = m.S
		var o: Dictionary = m.pieces_caisse
		tri = [mini(tri[0], m.triangles), maxi(tri[1], m.triangles)]
		# une surface par matière, comme avant : rien de plus à dessiner
		if m.caisse.get_surface_count() > FabriqueVoitures.SURFACES.size():
			defauts.append("%s : %d surfaces" % [id, m.caisse.get_surface_count()])
		for av: bool in [true, false]:
			var cotes := {}
			for g: GeoVoiture in o.lens:
				var b := g.boite_englobante()
				if b.size.y > 0.25 and b.position.y < S.gc + 0.25:   # (antibrouillards exclus) un point mal posé au coin tirait le verre jusqu'au bas du bouclier
					defauts.append("%s : glace de feu qui descend à %.2f m du sol" % [id, b.position.y])
				if (b.get_center().z > 0.0) == av and b.size.y > 0.05:
					cotes[signf(b.get_center().x)] = true
			if cotes.size() != 2:
				defauts.append("%s : glace %s sur %d côté(s)" % [id, "avant" if av else "arrière", cotes.size()])
		for g: GeoVoiture in o.lens + o.head + o.tail:
			for k in g.p.size():
				var v := g.p[k]
				if not (v.is_finite() and g.n[k].is_finite()) or v.z > S.zf + 0.06 or v.z < S.zr - 0.06 or absf(v.x) > S.hw + 0.06:
					defauts.append("%s : optique hors de la voiture en %s" % [id, v])
					break
		# plaque avant droite et devant la tôle, même sur les nez courts (Piccola, Hana, Avril)
		if absf(float(m.plaque_av[1])) > 0.5 or (m.plaque_av[0] as Vector3).z < S.zf - 0.12:
			defauts.append("%s : plaque avant couchée ou enfoncée" % id)
		jantes = maxi(jantes, (m.roues.av.roue as ArrayMesh).surface_get_array_index_len(1) / 3)
	return [defauts.is_empty() and tri[1] < 45000 and jantes < 5000, "%d à %d triangles de caisse, jante %d au plus ; défauts : %s" % [tri[0], tri[1], jantes, "aucun" if defauts.is_empty() else " | ".join(defauts.slice(0, 15))]]


func _test_emblemes() -> Array:
	var source := FileAccess.get_file_as_string("res://scripts/voitures/visage.gd")
	var fonctions: Array[String] = []
	for nom: String in VisageVoiture.EMBLEMES_INTERDITS:
		if source.contains("func " + nom):
			fonctions.append(nom)
	var autres: Array[String] = []
	for id: String in _modeles():
		var S: FormeCaisse = FabriqueVoitures.modele(id).S
		if S.reperes.get("embleme", "") != "neutre":
			autres.append(id)
	# chaque modèle a la signature d'une marque inventée, et aucune n'a la même calandre ni les mêmes feux qu'une autre
	var vues := {}
	for id: String in _modeles():
		if SignaturesVoiture.marque(id) == "":
			autres.append(id + " sans signature")
	for nom: String in SignaturesVoiture.MARQUES:
		var sig: Dictionary = SignaturesVoiture.MARQUES[nom]
		for cle: String in ["jour", "queue"]:
			var d := cle + str(sig[cle])
			if vues.has(d):
				autres.append("%s : %s de %s" % [nom, cle, vues[d]])
			vues[d] = nom
		for id: String in sig.modeles:
			if not _modeles().has(id):
				autres.append("%s : modèle inconnu %s" % [nom, id])
	var ok := fonctions.is_empty() and autres.is_empty()
	return [ok, "%d modèles avec le support neutre ; fonctions d'emblème : %s ; écarts : %s" % [_modeles().size() - autres.size(), ", ".join(fonctions) if not fonctions.is_empty() else "aucune", ", ".join(autres) if not autres.is_empty() else "aucun"]]


## Ce que le joueur démonte sous le capot doit être dans l'ouverture du capot (pas sous l'aile), sous le capot fermé et
## hors du bloc moteur : sinon le geste se fait sur une pièce invisible.
func _test_pieces_visibles() -> Array:
	var defauts: Array[String] = []
	var n := 0
	for id: String in _modeles():
		var m := FabriqueVoitures.modele(id)
		var S: FormeCaisse = m.S
		var bloc: AABB = m.bloc_moteur
		var ev := bool(m.car.get("ev", false))
		var pts := {"battery": m.ancres.battery}
		if not ev:
			for k: String in ["airbox", "alternator", "starter", "timing", "inj", "belt", "tens", "thermo", "ect", "wpump", "egr", "turbo", "valveCover",
					"fuelFilter", "maf", "ckp", "cmp", "pulley", "radTop", "coolHose", "fan", "brakeFluid"]:
				pts[k] = m.ancres[k]
			for i in (m.ancres.coils as Array).size():
				pts["coils%d" % i] = m.ancres.coils[i]
		for k: String in pts:
			var p: Vector3 = pts[k]
			n += 1
			var ouverture := 0.62 * S.hw * S.end_f(p.z).x
			if absf(p.x) > ouverture or p.z < S.lid_lo or p.z > S.lid_hi:
				defauts.append("%s %s hors de l'ouverture (x %.2f / %.2f)" % [id, k, p.x, ouverture])
			elif p.y > S.top(p.z) + 0.02:
				defauts.append("%s %s dépasse du capot de %.2f" % [id, k, p.y - S.top(p.z)])
			elif not ev and bloc.grow(-0.005).has_point(p):
				defauts.append("%s %s dans le bloc" % [id, k])
	return [defauts.is_empty(), "%d repères vérifiés ; défauts %d : %s" % [n, defauts.size(), " | ".join(defauts.slice(0, 25))]]


## Sans écran on ne lit pas les appels de rendu : on compte ce qui en crée. (Mesure réelle : capture « voitures_appels ».)
func _test_appels_habitacle() -> Array:
	var c := jeu.voiture.carrosserie
	var l := []
	for essai in 2:   # le 1er habitacle est construit, le 2e copié depuis le cache : mêmes réglages
		if essai == 1:
			c = Carrosserie.new()
			add_child(c)
			c.construire_modele(jeu.voiture.modele_id, Color.RED)
		c.detailler_habitacle(true)
		await _images(2)
		var h := c.interieur as Habitacle
		var geo := h.find_children("*", "GeometryInstance3D", true, false)
		h.regler_eclairage(false)
		var ombres := geo.filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF).size()
		var loin := geo.filter(func(g: GeometryInstance3D) -> bool: return g.visibility_range_end == 0.0 or g.visibility_range_end > 5.0).size()
		var doublure := h.get_node_or_null("Doublure") as MeshInstance3D
		if doublure == null or doublure.visibility_range_end > Habitacle.FINITIONS:
			loin += 100      # la doublure ne se dessine que de près
		h.regler_eclairage(true)
		var dedans := geo.filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON).size()
		h.regler_eclairage(false)
		l.append([ombres, loin, dedans, geo.size(), h.volant != null and h.aiguille_vitesse != null and h.volant.get_child_count() > 0])
	c.queue_free()
	var ok := l.all(func(x: Array) -> bool: return x[0] == 0 and x[1] <= 12 and x[2] == x[3] and x[4])
	return [ok, "[ombres dehors, objets au-delà de 5 m, ombres dedans, objets, pièces animées] : construit %s, copié %s" % [l[0], l[1]]]


const CITADINES := ["clio4", "clio5", "p208", "e208", "p206", "c3", "sandero", "yaris3", "gryaris", "fiesta7", "corsa6", "polo6", "fabia4", "golf4", "zoe",
	"fiat500", "c1", "spring", "twingo2"]
const ECART_MIN := 0.010


## Profil ramené à une longueur et une hauteur de 1 : ligne du dessus, bas et haut des vitres latérales (120 abscisses).
func _profil(S: FormeCaisse) -> PackedFloat32Array:
	var p := PackedFloat32Array()
	for k in 120:
		var z := lerpf(S.zr + 0.02, S.zf - 0.02, k / 119.0)
		var y := S.top(z)
		if z > S.zrb and z < S.zc:
			y = maxf(y, S.toit.y(z))
		p.append(y / S.H)
		var vitre := z > S.zE and z < S.zS
		for b in S.pilier_z:
			vitre = vitre and absf(z - b) > 0.055
		p.append(S.ybw_z(z) / S.H if vitre else 0.7)
		p.append(S.win_top(z) / S.H if vitre else 0.7)
	return p


## Le test des silhouettes compare à taille réelle : deux voitures de même dessin mais de longueurs différentes y passent.
## Ici elles sont à la même échelle : c'est le dessin qui doit différer (écart moyen en part de la hauteur).
func _test_profils_citadines() -> Array:
	var profils := {}
	var bosses: Array[String] = []
	for id: String in CITADINES:
		var S: FormeCaisse = FabriqueVoitures.modele(id).S
		profils[id] = _profil(S)
		# derrière son point haut, le toit descend toujours (pas de bosse au-dessus de la lunette)
		var z := S.uz(float(S.sh.get("crete", 0.6)))
		var bas := S.toit.y(z)
		while z > S.zrb:
			z -= 0.02
			var y := S.toit.y(z)
			if y > bas + 0.004:
				bosses.append("%s (%.0f mm)" % [id, (y - bas) * 1000.0])
				break
			bas = minf(bas, y)
	var paires := []
	for a in CITADINES.size():
		for b in range(a + 1, CITADINES.size()):
			var pa: PackedFloat32Array = profils[CITADINES[a]]
			var pb: PackedFloat32Array = profils[CITADINES[b]]
			var e := 0.0
			for k in pa.size():
				e += absf(pa[k] - pb[k])
			paires.append([e / pa.size(), "%s/%s" % [CITADINES[a], CITADINES[b]]])
	paires.sort()
	var trop := paires.filter(func(p: Array) -> bool: return p[0] < ECART_MIN)
	return [trop.is_empty() and bosses.is_empty(), "toits bossus : " + ("aucun" if bosses.is_empty() else ", ".join(bosses)) + " ; %d paires ; trop proches (< %.1f %%) : %d ; les plus proches : %s" % [paires.size(), ECART_MIN * 100.0, trop.size(),
		", ".join(paires.slice(0, 14).map(func(p: Array) -> String: return "%s %.2f %%" % [p[1], p[0] * 100.0]))]]


## Deux modèles de la même catégorie (GabaritsVoiture) ne sont jamais la même caisse avec d'autres feux.
func _test_profils_categories() -> Array:
	var profils := {}
	for id: String in _modeles():
		profils[id] = _profil(FabriqueVoitures.modele(id).S)
	var trop: Array[String] = []
	var bilan: Array[String] = []
	for cat: String in GabaritsVoiture.CATEGORIES:
		var ids := GabaritsVoiture.MODELES.keys().filter(func(id: String) -> bool: return GabaritsVoiture.MODELES[id][0] == cat)
		var pire := 1.0
		var qui := ""
		for a in ids.size():
			for b in range(a + 1, ids.size()):
				var pa: PackedFloat32Array = profils[ids[a]]
				var pb: PackedFloat32Array = profils[ids[b]]
				var e := 0.0
				for k in pa.size():
					e += absf(pa[k] - pb[k])
				e /= pa.size()
				if e < pire:
					pire = e
					qui = "%s/%s" % [ids[a], ids[b]]
				if e < 0.015:
					trop.append("%s/%s %.2f %%" % [ids[a], ids[b], e * 100.0])
		if ids.size() > 1:
			bilan.append("%s %.2f %% (%s)" % [cat, pire * 100.0, qui])
	return [trop.is_empty(), "%s ; trop proches : %s" % [", ".join(bilan), "aucune" if trop.is_empty() else ", ".join(trop)]]


## Rayons lancés de face et de dos près de l'axe, du bas du bouclier au bord du capot : la tôle doit les arrêter.
func _test_bouts_fermes() -> Array:
	var trous: Array[String] = []
	for id: String in _modeles():
		var m := FabriqueVoitures.modele(id)
		var S: FormeCaisse = m.S
		var g: GeoVoiture = m.geo_coque
		for av: bool in [true, false]:
			var bout := S.zf if av else S.zr
			# seulement les triangles proches du bout et de l'axe
			var tris := PackedVector3Array()
			var i := 0
			while i < g.i.size():
				var a := g.p[g.i[i]]
				var b := g.p[g.i[i + 1]]
				var c := g.p[g.i[i + 2]]
				i += 3
				if minf(absf(a.z - bout), minf(absf(b.z - bout), absf(c.z - bout))) < 0.2 and minf(a.x, minf(b.x, c.x)) <= 0.03 and maxf(a.x, maxf(b.x, c.x)) >= 0.004:
					tris.append_array([a, b, c])
			var bas := S.demi_section(bout + (-0.02 if av else 0.02))
			var y0 := bas[0].y + 0.02
			var y1 := bas[bas.size() - 1].y - 0.02
			for k in 9:
				var y := lerpf(y0, y1, k / 8.0)
				# deux rayons voisins : un seul peut passer pile sur une arête commune sans toucher aucun triangle
				var touche := false
				for ecart: Vector2 in [Vector2(0.004, 0.0), Vector2(0.0057, 0.0021)]:
					var t := 0
					while t < tris.size() and not touche:
						touche = Geometry3D.ray_intersects_triangle(Vector3(ecart.x, y + ecart.y, bout + (1.0 if av else -1.0)), Vector3(0, 0, -1.0 if av else 1.0), tris[t], tris[t + 1], tris[t + 2]) != null
						t += 3
				if not touche:
					trous.append("%s %s y=%.2f" % [id, "avant" if av else "arrière", y])
					break
	return [trous.is_empty(), "66 modèles, 2 bouts, 9 hauteurs ; trous : %d %s" % [trous.size(), ", ".join(trous.slice(0, 8))]]


## Au-dessus de la ceinture, chaque sommet de l'habitacle doit rester en deçà de la paroi (vitre ou tôle) et sous le toit.
func _test_habitacle_dedans() -> Array:
	var defauts := []
	for id: String in _modeles():
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		c.detailler_habitacle(true)
		var S: FormeCaisse = c.modele.S
		var pire := 0.0
		var ou := Vector3.ZERO
		for n in c.interieur.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.name == "Doublure":
				continue                   # l'envers de la tôle et des joints : invisible de dehors
			var t := c.global_transform.affine_inverse() * mi.global_transform
			for v: Vector3 in mi.mesh.get_faces():
				var p := t * v - c._decalage
				if p.z < S.zrb + 0.05 or p.z > S.zc - 0.05:
					continue
				var g := S.gz(p.z)
				if p.y < g.y0 + 0.02:
					continue
				var y := S.dessus_y(g, minf(absf(p.x), g.wt))   # toit bombé, arrondi au bord : pas la hauteur dans l'axe
				var d := maxf(absf(p.x) - S.x_habitacle(g, minf(p.y, y)), p.y - y)
				if d > pire:
					pire = d
					ou = p
		if pire > 0.004:
			defauts.append([pire, "%s %.0f mm en (%.2f, %.2f, %.2f)" % [id, pire * 1000.0, ou.x, ou.y, ou.z]])
		c.free()
	defauts.sort()
	defauts.reverse()
	return [defauts.is_empty(), "66 modèles ; perçants (> 4 mm) : %d ; %s" % [defauts.size(), ", ".join(defauts.slice(0, 12).map(func(d: Array) -> String: return d[1]))]]


## Chaque porte est entière et chaque poignée est du bon côté : près du bord arrière, sauf la porte coulissante (à l'avant) ;
## rien ne chevauche un passage de roue ; le bas de caisse va d'un passage de roue à l'autre.
func _test_portes() -> Array:
	var fautes: Array[String] = []
	var deux := 0
	for id: String in _modeles():
		var S: FormeCaisse = FabriqueVoitures.modele(id).S
		var r := S.reperes
		var av := S.afz - S.arch_r(S.tF.rt)
		var ar := S.arz + S.arch_r(S.tR.rt)
		var y_poignee := S.hb - 0.09
		var arriere := FlancsVoiture.a_portes_arriere(S)
		if int(S.car.get("doors", 5)) == 5 and not arriere and not id in SANS_PORTE_ARRIERE:
			fautes.append("%s : cinq portes sans porte arrière" % id)
		if float(r.dz0) > av:
			fautes.append("%s : porte avant dans l'aile" % id)
		if float(r.d_rear) < ar and not arriere:
			fautes.append("%s : porte dans le passage de roue arrière" % id)
		if float(r.poignees[0]) - float(r.d_rear) > 0.2 or float(r.poignees[0]) <= float(r.d_rear):
			fautes.append("%s : poignée avant" % id)
		if arriere:
			deux += 1
			var fin := FlancsVoiture.bord_porte_arriere(S, y_poignee)
			var milieu := (float(r.d_rear) + fin) / 2.0
			var z: float = r.poignees[1]
			if (z < milieu) == FlancsVoiture.porte_coulissante(S):
				fautes.append("%s : poignée arrière du mauvais côté" % id)
			if float(r.d_rear) - fin < 0.6:
				fautes.append("%s : porte arrière de %.2f m" % [id, float(r.d_rear) - fin])
			for k in 25:
				var y := lerpf(r.sill, r.door_top, k / 24.0)
				var bord := FlancsVoiture.bord_porte_arriere(S, y)
				if Vector2(bord - S.arz, (y - float(S.tR.rt)) / 0.97).length() < S.arch_r(S.tR.rt) + 0.03:
					fautes.append("%s : porte arrière dans le passage de roue" % id)
					break
			if Vector2(z - 0.1 - S.arz, y_poignee - float(S.tR.rt)).length() < S.arch_r(S.tR.rt) + 0.03:
				fautes.append("%s : poignée arrière sur le passage de roue" % id)
		var bas: Vector2 = r.bas_de_caisse
		if absf(bas.x - av) > 0.05 or absf(bas.y - ar) > 0.05:
			fautes.append("%s : bas de caisse incomplet" % id)
	return [fautes.is_empty(), "%d modèles à portes arrière ; %s" % [deux, "aucune faute" if fautes.is_empty() else ", ".join(fautes)]]


func _test_compartiments() -> Array:
	var defauts: Array[String] = []
	var pire := 0.0
	var tri := [1 << 30, 0]
	for id: String in _modeles():
		var m := FabriqueVoitures.modele(id)
		var S: FormeCaisse = m.S
		var e: Dictionary = m.car.eng
		var t0 := Time.get_ticks_usec()
		var d := CompartimentMoteur.construire(m.baie_params)
		pire = maxf(pire, (Time.get_ticks_usec() - t0) / 1000.0)
		var g := CompartimentMoteur.assembler(d, {})
		tri = [mini(tri[0], g.nb_triangles()), maxi(tri[1], g.nb_triangles())]
		if g.c.size() != g.p.size() or g.n.size() != g.p.size():
			defauts.append("%s : sommets sans couleur ou sans normale" % id)
		for p in g.p:
			if not p.is_finite() or p.y > S.top(p.z) - 0.005 or p.z < S.lid_lo or p.z > S.lid_hi or absf(p.x) > S.hw * S.end_f(p.z).x:
				defauts.append("%s : %s hors de la baie" % [id, p])
				break
		var pieces: Dictionary = d.pieces
		var ev := bool(m.car.get("ev", false))
		var voulues := {"batterie": true, "turbo": str(e.asp).contains("turbo"), "filtre_gazole": e.fuel == "diesel", "boite": not ev, "alternateur": not ev, "bougies": not ev, "courroie_dist": not ev, "radiateur": not S.rear_lid}
		for k: String in voulues:
			if pieces.has(k) != voulues[k]:
				defauts.append("%s : %s %s" % [id, k, "en trop" if pieces.has(k) else "absent"])
		# chaque pièce est dessinée là où le geste la prend
		for x: Array in [["batterie", "battery"], ["alternateur", "alternator"], ["demarreur", "starter"], ["turbo", "turbo"], ["vanne_egr", "egr"], ["thermostat", "thermo"], ["pompe_eau", "wpump"], ["filtre_gazole", "fuelFilter"], ["debitmetre", "maf"]]:
			if pieces.has(x[0]) and not (pieces[x[0]] as GeoVoiture).boite_englobante().grow(0.05).has_point(m.ancres[x[1]]):
				defauts.append("%s : %s loin de son repère" % [id, x[0]])
	return [defauts.is_empty(), "%d modèles, %d à %d triangles, %.0f ms au plus (fil de travail) ; défauts : %s" % [_modeles().size(), tri[0], tri[1], pire, "aucun" if defauts.is_empty() else " | ".join(defauts.slice(0, 20))]]


func _test_baie_detaillee() -> Array:
	var err: Array[String] = []
	for id: String in ["golf7", "p911"]:
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.RED)
		c.detailler_habitacle(true)      # tout l'habitacle est là avant de compter : sa doublure arrive sinon en cours de route
		await _images(2)
		var appels := func() -> int: return c.find_children("*", "MeshInstance3D", true, false).filter(func(n: MeshInstance3D) -> bool: return n.is_visible_in_tree()).size()
		var simple: Mesh = c._baie.mesh
		var avant: int = appels.call()
		if c._baie_detaillee:
			err.append("%s : détail construit voiture fermée" % id)
		var attendre := func() -> bool:
			for i in 600:
				await get_tree().process_frame
				if c._baie_detaillee and c._baie_detaillee.prete() and c._baie.mesh == c._baie_detaillee.baie.mesh:
					return true
			return false
		c.regler_capot(1.0)
		if not await attendre.call() or c._baie.mesh == simple or c._baie.mesh.get_surface_count() != 1 or appels.call() != avant:
			err.append("%s : capot ouvert, détail absent ou %d appels au lieu de %d" % [id, appels.call(), avant])
		var tout: int = c._baie.mesh.surface_get_array_len(0)
		c.montrer_piece_baie("batterie", false)
		await attendre.call()
		var sans: int = c._baie.mesh.surface_get_array_len(0)
		c.reunir_baie()
		await attendre.call()
		if sans >= tout or c._baie.mesh.surface_get_array_len(0) != tout:
			err.append("%s : batterie déposée %d sommets, %d avec" % [id, sans, tout])
		# le bord du capot s'écarte du moteur : à l'avant vers le pare-brise, à l'arrière vers la lunette
		var S: FormeCaisse = c.modele.S
		var boite := c.capot.global_transform * (c.capot.get_child(0) as MeshInstance3D).transform * (c.modele.capot as Mesh).get_aabb()
		var z := boite.get_center().z - (c.suspendu.get_node("Modele") as Node3D).position.z
		if (z > S.lid_lo + 0.45) if not S.rear_lid else (z < S.lid_hi - 0.45):
			err.append("%s : capot ouvert au-dessus du moteur (z %.2f, baie %.2f à %.2f)" % [id, z, S.lid_lo, S.lid_hi])
		c.regler_capot(0.0)
		await _images(3)
		if c._baie.mesh != simple:
			err.append("%s : détail gardé capot fermé" % id)
		c.montrer_piece_baie("batterie", false)
		c.regler_levee(true)
		await get_tree().process_frame
		c.queue_free()          # voiture retirée pendant un calcul
		await _images(2)
	return [err.is_empty(), "un maillage, un matériau ; erreurs : %s" % ("aucune" if err.is_empty() else " | ".join(err))]


func _test_dessous_fins() -> Array:
	var defauts: Array[String] = []
	var pire := 0.0
	var tri := [1 << 30, 0]
	for id: String in _modeles():
		var m := FabriqueVoitures.modele(id)
		var t0 := Time.get_ticks_usec()
		var f := ChassisVoiture.construire(m.car, m.chassis_params, true)
		pire = maxf(pire, (Time.get_ticks_usec() - t0) / 1000.0)
		var g := ChassisVoiture.assembler(f, [], [])
		tri = [mini(tri[0], g.nb_triangles()), maxi(tri[1], g.nb_triangles())]
		for k: String in m.chassis.ancres:
			if not (f.ancres[k] as Vector3).is_equal_approx(m.chassis.ancres[k]):
				defauts.append("%s : repère %s déplacé" % [id, k])
		var pcs := func(ch: Dictionary) -> Array: return (ch.pieces as Array).map(func(p: Dictionary) -> String: return "%s:%d %s" % [p.id, int(p.i), p.piv])
		if pcs.call(f) != pcs.call(m.chassis) or f.etiquettes.keys() != m.chassis.etiquettes.keys():
			defauts.append("%s : pièces ou étiquettes différentes" % id)
		var noms: Array = f.etiquettes.keys()
		if not (noms.has("suspension_ar:2") and noms.has("suspension_ar:3")) or noms.has("silencieux") == bool(m.car.get("ev", false)):
			defauts.append("%s : étiquettes %s" % [id, noms])
		var a: AABB = (m.chassis.complet as GeoVoiture).boite_englobante()
		var b := g.boite_englobante()
		if b.position.y < minf(a.position.y, float(m.S.gc)) - 0.03 or b.position.z < a.position.z - 0.02 or b.end.z > a.end.z + 0.02 or b.end.x > a.end.x + 0.02:
			defauts.append("%s : dépasse (%s au lieu de %s)" % [id, b, a])
		for q in g.n:
			if not q.is_finite():
				defauts.append("%s : normale invalide" % id)
				break
	return [defauts.is_empty(), "%d modèles, %d à %d triangles, %.0f ms au plus (fil de travail) ; défauts : %s" % [_modeles().size(), tri[0], tri[1], pire, "aucun" if defauts.is_empty() else " | ".join(defauts.slice(0, 15))]]


func _test_dessous_leve() -> Array:
	var err: Array[String] = []
	var c := Carrosserie.new()
	add_child(c)
	c.construire_modele("golf7", Color.RED)
	await _images(2)
	var simple: Mesh = c._dessous.mesh
	var attendre := func() -> int:
		for i in 900:
			await get_tree().process_frame
			if c._baie_detaillee.prete() and c._dessous.mesh == c._baie_detaillee.dessous.mesh:
				return c._dessous.mesh.surface_get_array_index_len(0)
		return -1
	# une pièce séparée avant que la version fine n'arrive la prend ensuite
	c.separer_chassis(["amort"])
	var grossier: Mesh = (c._pieces_chassis["amort:0"].neuve as MeshInstance3D).mesh
	c.preparer_mecanique()               # sur le pont : calculé d'avance, rien ne change encore à l'écran
	# la mémoire commune oublie ce modèle entre la fin du calcul et sa lecture (beaucoup d'autres voitures au travail)
	await _images(3)
	var bd := c._baie_detaillee
	bd.set_process(false)
	while not WorkerThreadPool.is_task_completed(bd.baie.tache) or not WorkerThreadPool.is_task_completed(bd.dessous.tache):
		await get_tree().process_frame
	BaieDetaillee._faits.clear()
	bd.set_process(true)
	for i in 900:
		await get_tree().process_frame
		if c._baie_detaillee.baie.prete() and c._baie_detaillee.dessous.prete():
			break
	if not c._baie_detaillee.dessous.prete() or c._baie.mesh != c.modele.baie or c._dessous.mesh == c._baie_detaillee.dessous.mesh:
		err.append("calcul d'avance absent ou déjà montré")
	c.regler_capot(0.1)
	await _images(2)
	if c._baie.mesh != c._baie_detaillee.baie.mesh:
		err.append("détail absent au début de l'ouverture")
	c.regler_capot(0.0)
	c.regler_levee(true)
	var n0: int = await attendre.call()
	if n0 < 0 or c._dessous.mesh.get_surface_count() != 1 or (c._pieces_chassis["amort:0"].neuve as MeshInstance3D).mesh == grossier:
		err.append("version fine absente (%d)" % n0)
	c.retirer_du_chassis("silencieux")
	var n1: int = await attendre.call()
	c.retirer_du_chassis("suspension_ar:2")
	c.retirer_du_chassis("suspension_ar:3")
	var n2: int = await attendre.call()
	c.reunir_chassis()
	var n3: int = await attendre.call()
	if not (n2 < n1 and n1 < n0 and n0 < n3):
		err.append("indices : %d, sans silencieux %d, sans suspension %d, remis %d" % [n0, n1, n2, n3])
	c.regler_levee(false)
	await _images(3)
	if c._dessous.mesh != simple:
		err.append("version fine gardée au sol")
	c.queue_free()
	await _images(2)
	return [err.is_empty(), "%d triangles, silencieux %d, suspension arrière %d ; erreurs : %s" % [n3 / 3, (n0 - n1) / 3, (n1 - n2) / 3, "aucune" if err.is_empty() else " | ".join(err)]]


## Une concession met seize modèles en file ; le dernier est demandé pour tout de suite. Il ne patiente que derrière les calculs
## déjà commencés : l'invité d'une partie à deux attendait la voiture d'un client derrière toutes celles des concessions.
func _test_modele_presse() -> Array:
	var pre: PrechauffageVoitures = jeu.get_node("ModuleVoitures/Prechauffage")
	pre.set_process(false)
	FabriqueVoitures.vider_cache()
	var ids := Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id))
	var presse: String = ids[15]                    # déjà en file, en dernier
	for id: String in ids.slice(0, 16):
		FabriqueVoitures.preparer(id)
	var r := {"attend": not FabriqueVoitures.demander(presse)}
	var ordre: Array = []
	var debut := Time.get_ticks_msec()
	while ordre.size() < 16 and Time.get_ticks_msec() - debut < 60000:
		ordre.append_array(FabriqueVoitures.avancer(1))
		await get_tree().process_frame
	var rang := ordre.find(presse)
	r.devant = rang >= 0 and rang <= 8              # au plus un calcul commencé par cœur
	r.tous = ordre.size() == 16
	# attendre un modèle encore en file (cas à éviter) ne fait pas calculer les autres d'abord, ni deux fois le même
	FabriqueVoitures.vider_cache()
	for id: String in ids.slice(0, 12):
		FabriqueVoitures.preparer(id)
	r.sur_place = not FabriqueVoitures.modele(ids[11]).is_empty() and FabriqueVoitures.est_en_cache(ids[11])
	r.une_fois = not FabriqueVoitures.preparer(ids[11])
	FabriqueVoitures.attendre_tout()
	r.rien_ne_reste = FabriqueVoitures.en_cours() == 0 and FabriqueVoitures.nb_calcules() == 0 and FabriqueVoitures.preparer(ids[0])
	FabriqueVoitures.attendre_tout()
	pre.set_process(true)
	return [r.values().all(func(x: bool) -> bool: return x), "%s · prêt en position %d sur 16" % [r, rang + 1]]


func _test_client_prechauffage() -> Array:
	var a := jeu.atelier
	var pre: PrechauffageVoitures = jeu.get_node("ModuleVoitures/Prechauffage")
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	Partie.minute = 10.0 * 60.0
	a.arrivees_automatiques = true
	FabriqueVoitures.vider_cache()          # une partie qui vient de s'ouvrir : rien n'est calculé
	pre._file.assign(Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id)))
	pre.fini = false
	FabriqueVoitures.attendus.clear()
	(jeu.get_meta("carriere") as Carriere).maj_parkings(true)          # les occasions exposées attendent aussi leur modèle
	var hasard := a._rng.state
	var r := {"attend": false, "prete": false}
	var arrive := func(nom: String, d: Dictionary) -> void:
		if nom == "atelier:client_arrive":
			r["mdl"] = d.ordre.mdl
	Partie.evenement.connect(arrive)
	a.prochain[a.zone_travail()] = 0.0
	a._minute()
	r.attend = a.ordres.is_empty() and a._en_chemin != ""
	var debut := Time.get_ticks_msec()
	var pire := 0
	var minutes := 0
	while a.ordres.is_empty() and Time.get_ticks_msec() - debut < 20000:
		await _images(1)
		if FabriqueVoitures.nb_calcules() > 0 or FabriqueVoitures.en_cours() > 0:
			OS.delay_msec(2)          # le moteur d'essai va plus vite que l'horloge
		var pretes := FabriqueVoitures._cache.size()
		var t := Time.get_ticks_msec()
		a._minute()
		minutes += 1
		pire = maxi(pire, Time.get_ticks_msec() - t)
		r.prete = not a.ordres.is_empty() and FabriqueVoitures._cache.size() == pretes          # rien n'a été calculé dans l'image
	await _images(60)
	Partie.evenement.disconnect(arrive)
	var ms := Time.get_ticks_msec() - debut
	var tot: bool = not pre.fini and ms < 8000
	a.arrivees_automatiques = false
	r.aucune = FabriqueVoitures.attendus.is_empty()
	return [r.attend and r.prete and r.aucune and r.has("mdl") and tot and hasard != a._rng.state,
		"client annoncé, voiture pas calculée : il attend %s ; arrivé après %d ms en « %s », modèle déjà prêt : %s, préchauffage encore en cours : %s ; image de l'arrivée %d ms ; modèles calculés dans une image : %s" % [
			r.attend, ms, r.get("mdl", "—"), r.prete, not pre.fini, pire, FabriqueVoitures.attendus]]
