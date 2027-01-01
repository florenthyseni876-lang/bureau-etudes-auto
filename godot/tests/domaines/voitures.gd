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
		["Aucune forme d'emblème de marque", _test_emblemes],
		["Extérieur : optiques vitrées, posées sur la tôle, aucun appel de dessin de plus (66 modèles)", _test_exterieur],
		["Pièces du moteur visibles capot ouvert (66 modèles)", _test_pieces_visibles],
		["Même catégorie, profils différents : 1,5 % au moins (66 modèles)", _test_profils_categories],
		["Même catégorie, regards et feux différents (66 modèles)", _test_traits],
		["Petites voitures reconnaissables : profils différents à taille égale", _test_profils_citadines],
		["Nez et poupe fermés : aucun trou dans l'axe (66 modèles)", _test_bouts_fermes],
		["Portes : poignées, découpes et bas de caisse (66 modèles)", _test_portes],
		["Client au début d'une partie : sa voiture passe devant dans le préchauffage, il arrive sans figer l'image", _test_client_prechauffage],
		["Voiture attendue par le joueur : calculée avant toutes celles déjà en file, même demandées avant elle", _test_modele_presse],
		["Phares du joueur : la route garde toute la lumière, les voitures n'en reçoivent qu'une douce, sur toutes leurs pièces", _test_phares_et_voitures],
		["Roues : le pneu porte la dimension de la fiche (66 modèles), on voit le dedans de la jante et le moyeu ; moins de 9 000 triangles", _test_roues_de_pres],
		["Pleins phares : touche libre, la nuit seulement, éteints au jour et en descendant ; la voiture de devant reste lisible", _test_pleins_phares],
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
		# un modèle gardé ne retient ni ses mesures de calcul ni deux fois son châssis (40 Mo pour les 66)
		var S: FormeCaisse = m.S
		var leger: bool = S._tables.is_empty() and S._memo_bout.is_empty() and not m.chassis.has("complet")
		var bon: bool = tri > 5000 and m.caisse.get_surface_count() >= 6 and leger
		ok = ok and bon
		lignes.append("%s %d tri %.0f ms%s" % [id, tri, m.temps_ms, "" if leger else " MESURES GARDÉES"])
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


## Tous les sommets d'un modèle, en un nombre.
func _empreinte(m: Dictionary) -> int:
	var h := 0
	for k: String in ["caisse", "capot", "interieur", "dessous", "baie", "lointain", "tres_loin", "ombre"]:
		var am := m[k] as ArrayMesh
		for s in am.get_surface_count():
			h = hash([h, am.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]])
	return h


## Le préchauffage calcule les modèles en tâche de fond ; une fois fini, faire apparaître des voitures de modèles
## jamais instanciés ne doit pas faire sauter d'image (on mesure l'instanciation et les images suivantes).
func _test_apparition() -> Array:
	FabriqueVoitures.vider_cache()
	var pre: PrechauffageVoitures = jeu.get_node("ModuleVoitures/Prechauffage")
	pre.queue_free()
	await _images(1)
	# une partie se ferme en plein calcul : elle n'attend rien, et les modèles commencés servent à la suivante
	var ancien := PrechauffageVoitures.new()
	jeu.add_child(ancien)
	while FabriqueVoitures.en_cours() == 0:
		await get_tree().process_frame
	for id: String in _modeles().slice(20, 32):
		FabriqueVoitures.preparer(id)
	OS.delay_msec(30)
	var ferme := Time.get_ticks_usec()
	ancien.free()
	var fermeture := (Time.get_ticks_usec() - ferme) / 1000.0
	var repris := FabriqueVoitures._demandes.keys()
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
	var pareils := not repris.is_empty() and repris.size() < 12
	for id: String in repris:
		var neuf := FabriqueVoitures.assembler(FabriqueVoitures._calculer_chrono(Catalogues.voiture(id)))
		pareils = pareils and _empreinte(neuf) == _empreinte(FabriqueVoitures.modele(id))
	var tous: bool = _modeles().all(func(id: String) -> bool: return FabriqueVoitures.est_en_cache(id))
	var ok := p.fini and pire < 33.0 and pire_pendant < 50.0 and fermeture < 500.0 and pareils and tous
	return [ok, "partie fermée en plein calcul en %.1f ms, %d modèle(s) repris par la suivante, identiques : %s ; " % [fermeture, repris.size(), pareils] + "préchauffage de %d modèles en %.1f s (%d fils), pire image pendant le préchauffage %.1f ms ; apparition d'un modèle neuf (instanciation + 1 image) : pire %.1f ms" % [66, duree, p._paralleles, pire_pendant, pire]]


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


## Règle « aucun logo » (version commerciale) : aucun modèle ne construit de forme d'emblème de marque ; tous ont le même
## support neutre, et le générateur ne contient plus de fonction qui en dessine.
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
		# le moteur simplifié, celui des voitures croisées, reste lui aussi sous la tôle
		var perce := 0.0
		for k in (m.baie as ArrayMesh).get_surface_count():
			for p: Vector3 in (m.baie as ArrayMesh).surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				if p.z > S.lid_lo and p.z < S.lid_hi:
					perce = maxf(perce, p.y - S.dessus_en(p.z, p.x))
		if perce > 0.0:
			defauts.append("%s : le moteur simplifié perce le capot de %.0f mm" % [id, perce * 1000.0])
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
		var a: AABB = ChassisVoiture.assembler(m.chassis, [], []).boite_englobante()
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


## Dans une catégorie, deux modèles ne partagent jamais le même couple phares et feux arrière, et une famille de phares sert à deux
## modèles au plus (trois dans les grandes catégories).
func _test_traits() -> Array:
	var defauts: Array[String] = []
	var vus := {}
	var regards := {}
	var effectif := {}
	for id: String in _modeles():
		var cat: String = GabaritsVoiture.MODELES[id][0]
		effectif[cat] = int(effectif.get(cat, 0)) + 1
		var t: Dictionary = CaractereVoitures.TRAITS.get(id, {})
		var regard := str(t.get("regard", "propre à " + id))
		var cle := "%s %s %s" % [cat, regard, t.get("arriere", "propre à " + id)]
		if vus.has(cle):
			defauts.append("%s et %s : %s" % [vus[cle], id, cle])
		vus[cle] = id
		var r := cat + " " + regard
		regards[r] = int(regards.get(r, 0)) + 1
	for r: String in regards:
		if regards[r] > (3 if effectif[r.get_slice(" ", 0)] >= 12 else 2):
			defauts.append("%s : %d modèles" % [r, regards[r]])
	return [defauts.is_empty(), "%d couples ; défauts : %s" % [vus.size(), defauts]]


func _test_phares_et_voitures() -> Array:
	var r := {}
	var c := jeu.voiture.carrosserie
	var bit := Carrosserie.COUCHE_VOITURES
	r.trois = c.phares.size() == 3
	var route := c.phares.filter(func(l: SpotLight3D) -> bool: return l.light_cull_mask & 1 != 0)
	var autos := c.phares.filter(func(l: SpotLight3D) -> bool: return l.light_cull_mask & bit != 0)
	r.partage = route.size() == 2 and autos.size() == 1 and not autos[0] in route
	# à 5 m : la voiture de devant ne brûle plus (un blanc à 0,8 reste sous 1), et elle se voit encore à 20 m
	var force := func(l: SpotLight3D, d: float) -> float: return l.light_energy * pow(d, -l.spot_attenuation) * pow(1.0 - pow(d / l.spot_range, 4.0), 2.0)
	var pres: float = force.call(autos[0], 5.0)
	var loin: float = force.call(autos[0], 20.0)
	r.douce = pres * 0.8 < 1.0 and loin > 0.6 * pres
	r.route = force.call(route[0], 40.0) > 1.0
	# toutes les pièces de la voiture sont sur la couche, habitacle détaillé compris
	var fautes := {}
	for v: Node in [c, (jeu.get_node("Circulation") as Circulation).vrais._roues[0], (jeu.get_node("Circulation") as Circulation)._mm_roues]:
		for g: GeometryInstance3D in v.find_children("*", "GeometryInstance3D", true, false) + ([v] if v is GeometryInstance3D else []):
			if g.layers != bit and not g is Label3D:      # les textes ne reçoivent pas de lumière
				fautes[str(v.get_path_to(g))] = g.layers
	r.pieces = fautes.is_empty()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; voiture de devant : %.2f à 5 m, %.2f à 20 m ; %d pièces, hors couche : %s" % [r, pres, loin, c.find_children("*", "GeometryInstance3D", true, false).size(), fautes.keys().slice(0, 12)]]


func _test_pleins_phares() -> Array:
	var r := {}
	r.touche = Reglages.conflits("pleins_phares").is_empty() and "pleins_phares" in Reglages.ACTIONS_MODIFIABLES and Reglages.nom_bouton("pleins_phares") != ""
	var minute := Partie.minute
	var v := jeu.voiture
	var c := v.carrosserie
	if jeu.mode == "volant":
		jeu.descendre()
	Partie.minute = 23.0 * 60.0
	jeu.monter(v)
	await _images(4)
	var appuyer := func() -> void:
		Input.action_press("pleins_phares")
		await get_tree().process_frame
		Input.action_release("pleins_phares")
		await _images(3)
	r.croisement = v.phares_allumes and not v.pleins_phares and is_equal_approx(c.phares[0].spot_range, 80.0)
	var avant := [c.phares[0].light_energy, c.phares[0].spot_angle]
	await appuyer.call()
	r.allumes = v.pleins_phares and c.phares[0].spot_range > 120.0 and c.phares[0].light_energy > avant[0] and c.phares[0].spot_angle > avant[1]
	# un blanc à 0,8 sur la voiture qui précède, à 5 m, reste sous 1
	r.lisible = c.phares[2].light_energy * pow(5.0, -c.phares[2].spot_attenuation) * 0.8 < 1.0
	r.ecran = jeu.hud.compteur.pleins_phares
	r.touches = LigneTouches.TOUCHES.volant.any(func(t: Array) -> bool: return t[0] == "pleins phares")
	await appuyer.call()
	r.eteints = not v.pleins_phares and is_equal_approx(c.phares[0].light_energy, avant[0]) and is_equal_approx(c.phares[0].spot_angle, avant[1])
	await appuyer.call()
	jeu.descendre()
	await _images(4)
	r.descendu = not v.pleins_phares and not v.phares_allumes
	jeu.monter(v)
	await _images(4)
	r.pas_gardes = not v.pleins_phares
	await appuyer.call()
	Partie.minute = 12.0 * 60.0
	await _images(4)
	r.au_jour = not v.pleins_phares
	await appuyer.call()
	r.appel = v.appel_phares > 0.0 and not v.pleins_phares
	await _images(60)
	r.appel_fini = v.appel_phares == 0.0 and not c.phares[0].visible
	# en face, à 30 m : ébloui une fois, puis plus avant de s'être croisés
	v.pleins_phares = true
	var devant := Vector2(v.global_basis.z.x, v.global_basis.z.z)
	var q := {"x": v.global_position.x + devant.x * 30.0, "z": v.global_position.z + devant.y * 30.0, "ry": atan2(-devant.x, -devant.y)}
	LotsVrais.eblouir(q, v, 0.1)
	r.appel_en_face = q.appel > 0.5
	for k in 20:
		LotsVrais.eblouir(q, v, 0.1)
	r.une_fois = q.appel == 0.0
	var suivie := {"x": q.x, "z": q.z, "ry": atan2(devant.x, devant.y)}
	LotsVrais.eblouir(suivie, v, 0.1)
	r.pas_devant = suivie.appel == 0.0
	v.pleins_phares = false
	Partie.minute = minute
	jeu.descendre()
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


## La dimension dessinée sur le flanc est lue par pneu.gdshader dans la couleur des sommets ; une face à l'envers serait invisible.
func _test_roues_de_pres() -> Array:
	var fautes: Array[String] = []
	var pire := 0
	var vues := {}
	for v: Dictionary in Catalogues.voitures():
		for avant: bool in [true, false]:
			var texte := str(v.get("tyre", "205/55 R16") if avant else v.get("tyreR", v.get("tyre", "205/55 R16")))
			var style := RouesVoiture.style_jante(v)
			var r := RouesVoiture.roue(FormeCaisse.pneu(texte), style, 5)
			var c: Color = (r.pneu as GeoVoiture).c[0]
			var ecrit := "%d/%d R%d" % [c.r8 + 100, c.g8, roundi(c.b8 / 10.0)]
			if ecrit != texte.replace("ZR", "R") or c.a > 0.75:
				fautes.append("%s : %s au lieu de %s" % [v.id, ecrit, texte])
			pire = maxi(pire, (r.pneu as GeoVoiture).nb_triangles() + (r.jante as GeoVoiture).nb_triangles())
			if vues.has(style):
				continue
			# de face, à l'axe puis dans la jante vers le dehors : la première face rencontrée regarde bien l'œil
			var g: GeoVoiture = r.jante
			var faces := PackedVector3Array()
			for k in g.i:
				faces.append(g.p[k])
			var tm := TriangleMesh.new()
			tm.create_from_faces(faces)
			var R: float = FormeCaisse.pneu(texte).rimR
			var moyeu := tm.intersect_ray(Vector3(1, 0.004, 0.003), Vector3.LEFT)
			var dedans := 0
			for k in 24:
				var d := Vector3(0, cos(k * 0.2618), sin(k * 0.2618))
				var t := tm.intersect_ray(Vector3(-float(r.rw) * 0.3, 0, 0) + d * R * 0.8, d)
				# create_from_faces compte les faces dans le sens du moteur : la normale de GeoVoiture est l'opposée
				if not t.is_empty() and _normale(g, t.face_index).dot(d) < 0.0:
					dedans += 1
			vues[style] = [not moyeu.is_empty() and _normale(g, moyeu.face_index).x > 0.0, dedans]
			if not vues[style][0] or dedans < 22:
				fautes.append("jante %s : moyeu %s, dedans %d sur 24" % [style, vues[style][0], dedans])
	return [fautes.is_empty() and pire < 9000, "66 modèles, %d dessins de jante, %d triangles au plus par roue ; %s" % [vues.size(), pire, "aucune faute" if fautes.is_empty() else " | ".join(fautes.slice(0, 10))]]


func _normale(g: GeoVoiture, f: int) -> Vector3:
	return (g.n[g.i[f * 3]] + g.n[g.i[f * 3 + 1]] + g.n[g.i[f * 3 + 2]]).normalized()
