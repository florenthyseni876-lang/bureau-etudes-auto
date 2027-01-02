extends SuiteTests
## Lot 1 — Habitacles des 66 modèles (scripts/vehicule/habitacle.gd, doublure_voiture.gd) : rien ne traverse la tôle, les vitres ni les
## passages de roue ; vue du conducteur sans jour, rétroviseur visible. À part de voitures.gd pour que les deux tournent en même temps.


func tests() -> Array:
	return [
		["Approche d'une voiture : habitacle bâti par étapes, caché, puis le même que d'un trait", _test_par_etapes],
		["Passages de roue : ni tôle ni habitacle dans l'arche (66 modèles)", _test_arches],
		["Montants des passages de roue : ni la tôle ni la doublure ne sortent devant l'ourlet de l'aile (66 modèles)", _test_montants],
		["Rétroviseur intérieur : visible en entier en regardant devant, au-dessus de l'horizon (66 modèles, 16:9 et 16:10)", _test_retroviseur_visible],
		["Vue du conducteur : 66 modèles, dehors par les vitres seulement, jamais par un jour", _test_vue_du_conducteur],
		["Habitacles léger et détaillé : rien ne traverse la tôle, les vitres ni le toit (66 modèles)", _test_habitacles_dans_la_tole],
		["Habitacle détaillé : rien ne perce les vitres ni la tôle (66 modèles)", _test_habitacle_dedans],
		["Habitacle détaillé : peu d'appels de rendu vu de l'extérieur", _test_appels_habitacle],
		["Ombres au volant : première découpe courte en vue intérieure seulement, en Moyenne et en Haute", _test_ombres_au_volant],
		["Cadrans : visibles en entier sous la casquette, qui ne cache pas la route (66 modèles)", _test_cadrans_visibles],
		["Trois niveaux d'habitacle tirés de la fiche ; l'écran ou l'autoradio donne l'heure et le cap ; maillages sous 40 000 triangles", _test_niveaux],
	]


## Tout le catalogue (66 modèles).
func _modeles() -> Array:
	return Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id))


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
			for v: Vector3 in _sommets(mi.mesh):
				sommets["habitacle"].append(t * v - c._decalage)
		var arches: Array[Vector3] = []          # z et hauteur du moyeu, rayon de l'arche moins 1 cm
		for r: Array in S.roues:
			arches.append(Vector3(r[0], r[1], S.arch_r(r[1]) - 0.01))
		var sol := S.gc + 0.05
		for nom: String in sommets:
			var pire := ""
			for v: Vector3 in sommets[nom]:
				if nom == "habitacle" and v.z > S.zc + 0.03 and absf(v.x) < S.hw * 0.6 and v.y > S.top(v.z):
					pire = "%s : habitacle au-dessus du capot en %s" % [id, v]
				if nom == "habitacle" and absf(v.x) > S.hw * 0.75 and v.y > S.gc + 0.1 and v.y < S.hb - 0.05 and absf(v.x) > S.x_flanc(snappedf(v.z, 0.02), snappedf(v.y, 0.02)) + 0.002 \
						and absf(v.x) > S.x_flanc(v.z, v.y) + 0.002:   # mesure rapide, puis exacte : l'arrondi peut tomber dans l'arche
					pire = "%s : habitacle à travers la porte en %s, tôle à %.3f" % [id, v, S.x_flanc(v.z, v.y)]
				if absf(v.x) < S.hw * 0.54 or v.y <= sol:
					continue
				for r in arches:
					if absf(v.z - r.x) < r.z and Vector2(v.z - r.x, maxf(0.0, v.y - r.y) / 0.97).length() < r.z:
						pire = "%s : %s dans l'arche en %s" % [id, nom, v]
			if pire != "":
				defauts.append(pire)
		c.free()
	return [defauts.is_empty(), "66 modèles ; défauts : %d %s" % [defauts.size(), " | ".join(defauts.slice(0, 12))]]


const NZ := 280      ## cases de 2 cm : 5,6 m de long, 2,4 m de haut
const NY := 120


## Demi-largeur jusqu'où tout point de la case (z, y, 2 cm de côté) est à coup sûr dans la caisse : sous le toit et derrière la tôle, à 1 cm près.
func _limite_de_case(S: FormeCaisse, z: float, y: float) -> float:
	var l := INF
	for dz: float in [0.0, 0.01, 0.02]:
		for dy: float in [0.0, 0.01, 0.02]:
			l = minf(l, maxf(S.hw * 0.54, S.demi_largeur_en(z + dz, y + dy)))
	l -= 0.01
	# le toit descend vers les côtés : la largeur où il passe encore au-dessus de la case
	for dz: float in [0.0, 0.01, 0.02]:
		while l > 0.0 and S.dessus_en(z + dz, l) < y + 0.03:
			l -= 0.05
	return maxf(0.0, l)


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
		var bas := S.gc + 0.1
		var limites := PackedFloat32Array()      # largeur sûre par case de z et de y, calculée au premier besoin
		limites.resize(NZ * NY)
		limites.fill(-1.0)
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
					var pas_b := (b - a) / n
					var pas_d := (d - a) / n
					for i in n + 1:
						for j in n + 1 - i:
							var q := a + pas_b * i + pas_d * j
							points += 1
							if q.y < bas:
								continue
							# case de 2 cm : le plus étroit de ses quatre coins, moins une marge ; seul un point qui en approche est mesuré exactement
							var x := absf(q.x)
							var c_z := int((q.z - S.zr) * 50.0)
							var c_y := int(q.y * 50.0)
							if c_z >= 0 and c_z < NZ and c_y < NY:
								var k_l := c_z * NY + c_y
								var l := limites[k_l]
								if l < 0.0:
									l = _limite_de_case(S, S.zr + c_z * 0.02, c_y * 0.02)
									limites[k_l] = l
								if x < l:
									continue
							# en deçà de 0,54 demi-largeur, le fond du passage de roue sépare déjà l'habitacle de la roue
							var e := maxf(x - maxf(S.hw * 0.54, S.demi_largeur_en(q.z, q.y)), minf(q.y - S.dessus_en(q.z, q.x), 1.0))
							if e > ecart:
								ecart = e
								pire = "%s %s : %s dépasse de %.0f mm en %s" % [id, nom, mi.name, e * 1000.0, q]
			if pire != "":
				defauts.append(pire)
		c.free()
	return [defauts.is_empty(), "66 modèles, 2 habitacles, %d points ; défauts : %d %s" % [points, defauts.size(), " | ".join(defauts.slice(0, 40))]]


## Les sommets d'un maillage, une seule fois chacun (get_faces les répète pour chaque triangle).
static func _sommets(m: Mesh) -> PackedVector3Array:
	var l := PackedVector3Array()
	for k in m.get_surface_count():
		l.append_array(m.surface_get_arrays(k)[Mesh.ARRAY_VERTEX])
	return l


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
			for v: Vector3 in _sommets(mi.mesh):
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


func _test_ombres_au_volant() -> Array:
	var soleil := jeu.ciel.soleil
	var avant := jeu.camera.mode
	var qualite := jeu.ciel._qualite
	var vus: Array[String] = []
	for q in [1, 2, 3]:
		jeu.ciel.regler_qualite(q)
		for m: String in ["poursuite", "interieur", "capot", "interieur", "pieton"]:
			jeu.camera.changer_mode(m)
			await _images(2)
			vus.append("%.2f/%.0f" % [soleil.directional_shadow_split_1, soleil.directional_shadow_pancake_size])
	jeu.ciel.regler_qualite(qualite)
	jeu.camera.changer_mode(avant)
	var deux := ["0.18/60", "0.05/60", "0.18/60", "0.05/60", "0.18/60"]
	var attendu := deux + deux + ["0.10/60", "0.10/60", "0.10/60", "0.10/60", "0.10/60"]
	return [Array(vus) == attendu, "découpe/recul, Moyenne, Haute, Ultra : %s" % [vus]]


## De l'œil au tour complet des deux cadrans, seul le volant peut s'interposer (en bas, comme en vrai) ; et la route se voit au
## moins aussi bas au-dessus de la casquette qu'à côté d'elle (à 0,5° près).
func _test_cadrans_visibles() -> Array:
	var defauts: Array[String] = []
	var caches := 0
	var points := 0
	var gene := -INF
	var baisse := 0.0
	for id: String in _modeles():
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		c.detailler_habitacle(true)
		var hab := c.interieur as Habitacle
		var vers := c.suspendu.global_transform.affine_inverse()
		var pieces := PackedVector3Array()
		var volant := PackedVector3Array()
		for mi: MeshInstance3D in hab.find_children("*", "MeshInstance3D", true, false):
			if hab.aiguille_vitesse.is_ancestor_of(mi) or hab.aiguille_regime.is_ancestor_of(mi):
				continue
			var t := vers * mi.global_transform
			for v: Vector3 in mi.mesh.get_faces():
				if hab.volant.is_ancestor_of(mi):
					volant.append(t * v)
				else:
					pieces.append(t * v)
		var tm := TriangleMesh.new()
		tm.create_from_faces(pieces)
		var tv := TriangleMesh.new()
		tv.create_from_faces(volant)
		var o := c.oeil_conducteur
		var masques := 0
		baisse = maxf(baisse, hab._baisse_du_volant())
		for a: Node3D in [hab.aiguille_vitesse, hab.aiguille_regime]:
			var centre := vers * a.global_position
			for k in 24:
				var th := TAU * k / 24.0
				var p := centre + Vector3(sin(th), cos(th), 0) * 0.073
				points += 1
				var d := (p - o).normalized()
				if _obstacle(tm, o, d, true) < o.distance_to(p) - 0.004:
					masques += 1
				elif _obstacle(tv, o, d, true) < o.distance_to(p):
					caches += 1
					if p.y > centre.y - 0.005:
						defauts.append("%s : volant devant un cadran à %.0f mm du centre" % [id, (p.y - centre.y) * 1000.0])
		if masques > 0:
			defauts.append("%s : %d points cachés sur 48" % [id, masques])
		# plongée la plus forte où l'on voit encore dehors : devant soi, au-dessus de la casquette, et 35 cm plus au milieu, à côté
		var bas: Array[float] = []
		for dx: float in [0.0, -0.35]:
			var site := 0.0
			while site < 0.8 and _obstacle(tm, o, Vector3(dx, -tan(site), 0.75).normalized(), true) == INF:
				site += 0.002
			bas.append(rad_to_deg(site))
		gene = maxf(gene, bas[1] - bas[0])
		if bas[1] - bas[0] > 0.5:
			defauts.append("%s : casquette %.1f° au-dessus de la planche" % [id, bas[1] - bas[0]])
		c.free()
	return [defauts.is_empty(), "66 modèles, %d points du tour des cadrans, dont %d derrière le volant ; route cachée par la casquette : %.1f° au pire ; volant baissé de %.0f mm au plus ; défauts : %d %s" % [points, caches, gene, baisse * 1000.0, defauts.size(), " | ".join(defauts.slice(0, 70))]]


## Structure d'un habitacle : pièces, portées, ombres, nombre de sommets, et ses sommets dans son repère.
func _releve(h: Node3D) -> Array:
	var l := []
	for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
		if m.mesh and not String(m.name).begins_with("Doublure"):
			for s in m.mesh.get_surface_count():
				l.append([m.visible, m.cast_shadow, m.visibility_range_end, m.transform * (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array)])
	return l


func _ecart(a: Array, b: Array) -> float:
	if a.size() != b.size():
		return INF
	var pire := 0.0
	for i in a.size():
		if a[i].slice(0, 3) != b[i].slice(0, 3) or a[i][3].size() != b[i][3].size():
			return INF
		for k in a[i][3].size():
			pire = maxf(pire, (a[i][3][k] as Vector3).distance_to(b[i][3][k]))
	return pire


func _test_par_etapes() -> Array:
	var r := {}
	var id := str(Catalogues.voitures()[0].id)
	var gardes := Habitacle._prototypes.duplicate()
	var bati := []
	for cas: String in ["d'un trait", "par étapes", "à bord en route", "retirée"]:
		Habitacle._prototypes.clear()
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.RED)
		c.set_process(false)
		var images := 0
		if cas == "d'un trait":
			c.detailler_habitacle()
		else:
			c.detailler_habitacle(false, true)
			r["%s : léger en attendant" % cas] = not c.interieur is Habitacle and c.interieur.visible
			while not c.interieur is Habitacle and images < (200 if cas == "par étapes" else 4):
				c.rotate_y(0.05)                  # la voiture roule pendant ce temps
				await get_tree().process_frame
				images += 1
			if cas == "à bord en route":
				c.detailler_habitacle()
		if cas == "retirée":
			c.free()
			await _images(3)
			continue
		var h := c.interieur as Habitacle
		r["%s : complet" % cas] = h != null and h.visible and h.volant != null and h.aiguille_vitesse != null
		if h:
			bati.append(_releve(h))
			if cas == "par étapes":
				r.etapes = images >= 6
		c.free()
	r.pareils = bati.size() == 3 and _ecart(bati[0], bati[1]) < 1e-4 and _ecart(bati[0], bati[2]) < 1e-4
	Habitacle._prototypes = gardes
	return [not false in r.values(), str(r)]


## Ancienne : autoradio, sans écran ; les autres : carte, heure et cap. L'heure suit la partie, le cap suit la voiture.
func _test_niveaux() -> Array:
	var nombre := [0, 0, 0]
	for f in Catalogues.voitures():
		nombre[GarnituresHabitacle.niveau(f)] += 1
	var bilan: Array[String] = []
	var ok: bool = nombre.min() >= 5
	var m0 := Partie.minute
	for cas: Array in [["golf4", GarnituresHabitacle.ANCIENNE], ["clio4", GarnituresHabitacle.COURANTE], ["serie7", GarnituresHabitacle.HAUTE]]:
		for essai in 2:      # construit, puis copié
			var c := Carrosserie.new()
			add_child(c)
			c.construire_modele(cas[0], Color.GRAY)
			c.detailler_habitacle(true)
			var h := c.interieur as Habitacle
			var heure := h.find_child("Heure", false, false) as Label3D
			var cap := h.find_child("Cap", false, false) as Label3D
			var ecran := h.find_child("Ecran", false, false) as MeshInstance3D
			var vus: Array[String] = []
			for q: Array in [[8.0 * 60 + 5, 0.0], [21.0 * 60 + 40, PI * 0.5], [21.0 * 60 + 40, PI]]:
				Partie.minute = q[0]
				c.rotation.y = q[1]
				h.regler_compteurs(50.0, 2000.0)
				vus.append(heure.text + (" " + cap.text if cap else ""))
			var tri := 0
			for mi: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false):
				tri += mi.mesh.get_faces().size() / 3
			var ancienne: bool = cas[1] == GarnituresHabitacle.ANCIENNE
			var bon: bool = h.niveau == cas[1] and (ecran == null) == ancienne and tri < 40000 and vus == (["08:05", "21:40", "21:40"] if ancienne else ["08:05 sud", "21:40 est", "21:40 nord"] as Array)
			ok = ok and bon
			if essai == 1 or not bon:
				bilan.append("%s : %s, %d triangles%s" % [cas[0], vus, tri, "" if bon else " FAUX (niveau %d)" % h.niveau])
			c.free()
	Partie.minute = m0
	return [ok, "ancienne %d, courante %d, haut de gamme %d modèles ; %s" % [nombre[0], nombre[1], nombre[2], " ; ".join(bilan)]]


## La tranche de tôle mesurée dans l'arche sortait jusqu'à 2 cm trop large : éclats de peinture ou de doublure devant l'ourlet.
func _test_montants() -> Array:
	var fautes: Array[String] = []
	var points := 0
	var prises := 0
	for id: String in _modeles():
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		var S: FormeCaisse = c.modele.S
		var d := DoublureVoiture.construire(S, c.modele.geo_coque, c.modele.geo_habitacle, ChassisVoiture.assembler(c.modele.chassis, [], []))
		for cas: Array in [["tôle", c.modele.geo_coque, 0.001], ["doublure", d, -0.004]]:
			var pire := 0.0
			for v: Vector3 in (cas[1] as GeoVoiture).p:
				for r: Array in S.roues:
					var R := S.arch_r(r[1])
					var e := v.z - float(r[0])
					if absf(e) < R + 0.0005 and absf(e) > R - 0.03 and v.y < float(r[1]) + R * 0.3:
						points += 1
						pire = maxf(pire, absf(v.x) - S.x_flanc(float(r[0]) + signf(e) * (R + 0.014), maxf(v.y, S.gc + 0.06)) - float(cas[2]))
			if pire > 0.0:
				fautes.append("%s %s : %.0f mm" % [id, cas[0], pire * 1000.0])
		# prise d'air d'un moteur central : le milieu de chaque facette reste devant la tôle (à cheval sur un pli, elle s'y déchirait)
		var f := {"dark": [], "trim": [], "paint": []}
		FlancsVoiture.ecopes(S, f)
		for g: GeoVoiture in f.dark:
			var dedans := 0
			for k in range(0, g.i.size(), 3):
				var m := (g.p[g.i[k]] + g.p[g.i[k + 1]] + g.p[g.i[k + 2]]) / 3.0
				dedans += 1 if absf(m.x) < S.x_flanc(m.z, m.y) + 0.002 else 0
			prises += 1
			if dedans > 0:
				fautes.append("%s prise d'air : %d facettes dans la tôle" % [id, dedans])
		c.free()
	return [fautes.is_empty() and points > 1000 and prises == 6, "66 modèles, %d points, %d prises d'air ; %s" % [points, prises, "aucun ne sort" if fautes.is_empty() else " | ".join(fautes.slice(0, 12))]]
