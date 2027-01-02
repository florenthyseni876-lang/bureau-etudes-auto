class_name AbordsRoute
extends RefCounted
## Bords des routes hors des villes : herbes hautes et fleurs, fossés des nationales, talus des autoroutes derrière les
## glissières, clôtures, balises et chevrons des virages, panneaux de limitation. Décor seulement : rien n'est solide et rien
## n'est posé sur une chaussée, un accotement ou une bretelle.

const TRANCHE := 45.0            ## longueur d'un lot d'herbes (un appel de rendu, visible à moins de PORTEE m)
const PORTEE := 150.0
const FLEURS: Array[Color] = [Color("e8432e"), Color("f2d23a"), Color("f4f2ea"), Color("8a6ad0"), Color("f0a0b8")]
const HERBES: Array[Color] = [Color("8fa04c"), Color("a5a85a"), Color("7a9444"), Color("b5ad68"), Color("6d8c40")]

static var materiau_talus: ShaderMaterial


## Tout ce qui borde le tronçon e entre s0 et s1.
static func border(e: Dictionary, s0: float, s1: float, m: RouteMaillage, dec: DecorRegion, racine: Node3D, regions: Regions) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([e.id, roundi(s0)])
	var autoroute: bool = e.classe == "autoroute"
	var a := s0
	while a < s1 - 1.0:
		var b := minf(s1, a + TRANCHE)
		_herbes(e, a, b, racine, rng, regions)
		if not await regions.tranche():
			return
		a = b
	if autoroute:
		await _talus(e, s0, s1, racine, regions)
		if Regions.ferme():
			return
	elif e.classe == "nationale":
		await _fosses(e, s0, s1, m, regions)
		if Regions.ferme():
			return
		if not String(e.id) in Campagne.PLATANES:
			await _clotures(e, s0, s1, m, regions)
			if Regions.ferme():
				return
	_virages(e, s0, s1, dec, regions)
	if not await regions.tranche():
		return
	_limitations(e, s0, s1, dec, racine, regions)


## L'endroit est-il hors de toute route (sauf un bord de celle-ci), d'une ville et des terrains réservés ?
static func _libre(e: Dictionary, s: float, o: float, regions: Regions, marge: float = 1.2) -> bool:
	var q := (e.chemin as Chemin).pos(s, o)
	if e.classe != "dep":
		return Campagne._abord_libre(q, regions, e, marge, 2.0)
	# départementales des régions : loin des lieux, de leurs accès et des autres routes
	var l := float(e.longueur)
	if s < float(e.coupe_a) + 4.0 or s > l - float(e.coupe_b) - 4.0:
		return false
	if PlacesValcombe.PLACE.grow(0.6).has_point(q):
		return false
	for z in Monde.zones():
		if z.region == "centre":
			continue
		var r := Monde.emprise(z)
		if z.type == "garage":                 # son allée va jusqu'à la route (RouteMaillage.cour_de_garage)
			r = r.merge(Rect2(r.position - (z.n as Vector2) * 40.0, r.size))
		if z.type == "station" and RouteMaillage.devant_une_station(z.region, q):
			return false
		if r.grow(9.0 if z.type != "garage" else 1.0).has_point(q) or Monde.emprise(z).grow(9.0).has_point(q):
			return false
	var pr := regions.reseau.plus_proche(q.x, q.y, marge)
	return pr.is_empty() or (pr.has("troncon") and pr.troncon.id == e.id)


# ═══════════ Herbes et fleurs ═══════════

static func _herbes(e: Dictionary, s0: float, s1: float, racine: Node3D, rng: RandomNumberGenerator, regions: Regions) -> void:
	var t := touffes_de(e, s0, s1, rng, regions)
	if (t[0] as Array).is_empty():
		return
	var mmi := Outils3D.multimesh(racine, Arbres.maillage(Arbres.HERBE), t[0], Arbres.materiau(), t[1], PORTEE)
	mmi.name = "Herbes"
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Touffes des deux côtés entre s0 et s1 : [transformations, teintes].
static func touffes_de(e: Dictionary, s0: float, s1: float, rng: RandomNumberGenerator, regions: Regions) -> Array:
	var ch: Chemin = e.chemin
	var bord := float(e.c.demi) + (1.3 if e.classe == "autoroute" else (1.5 if e.classe == "dep" else 0.5))
	var large := 2.6 if e.classe == "autoroute" else 4.2
	var touffes: Array = []
	var tons: Array = []
	for sd: float in [-1.0, 1.0]:
		# une vérification par côté et par quart de tranche : les touffes d'un quart gêné sont laissées de côté
		var pas := (s1 - s0) / 4.0
		for q in 4:
			var debut := s0 + q * pas
			if not (_libre(e, debut + pas * 0.5, sd * (bord + large), regions) and _libre(e, debut, sd * (bord + 1.0), regions) and _libre(e, debut + pas, sd * (bord + 1.0), regions)):
				continue
			var fleuri := rng.randf() < 0.45
			var fleur: Color = FLEURS[rng.randi() % FLEURS.size()]
			for i in 13:
				var p := ch.pos(debut + rng.randf() * pas, sd * (bord + pow(rng.randf(), 1.6) * large))
				var t := rng.randf_range(0.65, 1.25)
				var est_fleur := fleuri and rng.randf() < 0.4
				touffes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(t, t * rng.randf_range(0.7, 1.15), t)), Vector3(p.x, -0.02, p.y)))
				# une fleur se reconnaît à sa teinte : le shader ne colore que les têtes (rouge de l'instance > 1)
				var c: Color = (fleur if est_fleur else HERBES[rng.randi() % HERBES.size()]) * rng.randf_range(0.85, 1.1)
				c.a = 0.0 if est_fleur else 1.0
				tons.append(c)
	return [touffes, tons]


# ═══════════ Fossés des nationales ═══════════

static func _fosses(e: Dictionary, s0: float, s1: float, m: RouteMaillage, regions: Regions) -> void:
	var bord := float(e.c.demi) + 1.1
	var fond := Color(0.07, 0.12, 0.03, 0.0)
	var pente := Color(0.115, 0.19, 0.05, 0.0)
	for sd: float in [-1.0, 1.0]:
		var s := s0
		while s < s1 - 1.0:
			var fin := minf(s1, s + 12.0)
			if _libre(e, s, sd * (bord + 1.2), regions) and _libre(e, fin, sd * (bord + 1.2), regions):
				var bandes: Array = []
				for b: Array in [[0.0, 0.45, pente], [0.45, 1.05, fond], [1.05, 1.6, pente]]:
					var x := sd * (bord + float(b[0]))
					var y := sd * (bord + float(b[1]))
					bandes.append([minf(x, y), maxf(x, y), 0.008, b[2]])
				m.ruban(e.chemin, bandes, s, fin, 12.0)
			s = fin
			if not await regions.tranche():
				return


# ═══════════ Talus des autoroutes ═══════════

## Hauteur du talus à l'abscisse s d'un côté : longues bosses, nulle près des échangeurs, ponts, murs, aires et bretelles.
static func hauteur_talus(e: Dictionary, s: float, sd: float, regions: Regions) -> float:
	var l := float(e.longueur)
	var h := 1.75 + 0.9 * sin(s * 0.021 + sd * 1.7) + 0.5 * sin(s * 0.053 + sd * 4.0)
	h *= smoothstep(50.0, 110.0, s) * smoothstep(50.0, 110.0, l - s)
	var pont: float = Campagne.PONTS.get(e.id, -1000.0)
	h *= smoothstep(45.0, 85.0, absf(s - pont))
	for v: Vector2 in Campagne.ANTIBRUIT.get(e.id, []):
		var a := v.x if v.x >= 0.0 else l + v.x
		var b := v.y if v.x >= 0.0 else l + v.y
		h *= smoothstep(4.0, 30.0, maxf(a - s, s - b))
	for t: Vector2 in (e.trous_glissieres as Dictionary).get(int(sd), []):
		h *= smoothstep(4.0, 30.0, maxf(t.x - s, s - t.y))
	# panneaux de direction à 160 m des bouts (90 m sur l'A2) : le talus passe derrière, plus bas
	if h <= 0.02:
		return 0.0
	for o: float in [14.4, 19.2]:
		if not _libre(e, s, sd * o, regions, 1.0):
			return 0.0
	return minf(h, 3.0)


static func _talus(e: Dictionary, s0: float, s1: float, racine: Node3D, regions: Regions) -> void:
	var ch: Chemin = e.chemin
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vide := true
	for sd: float in [-1.0, 1.0]:
		var avant: Array = []
		# abscisses communes aux morceaux voisins : pas de marche à la coupure
		var pas := (s1 - s0) / ceilf((s1 - s0) / 9.0)
		var n := roundi((s1 - s0) / pas)
		for i in n + 1:
			var s := s0 + i * pas
			var h := hauteur_talus(e, s, sd, regions)
			if h > 0.0 and i > 0 and i < n:
				# un trou à côté : le talus descend jusqu'à lui
				if hauteur_talus(e, s - pas, sd, regions) == 0.0 or hauteur_talus(e, s + pas, sd, regions) == 0.0:
					h = minf(h, 0.25)
			var profil: Array = []
			for q: Vector2 in [Vector2(13.9, 0.0), Vector2(15.4, 0.62), Vector2(16.6, 1.0), Vector2(17.6, 0.94), Vector2(19.3, 0.0)]:
				var p := ch.pos(s, sd * q.x)
				profil.append(Vector3(p.x, q.y * h - (0.03 if q.y == 0.0 else 0.0), p.y))
			profil.append(h)
			if i > 0 and (h > 0.0 or float(avant[5]) > 0.0):
				vide = false
				for k in 4:
					_facette(st, avant[k], avant[k + 1], profil[k + 1], profil[k])
			avant = profil
			if i % 4 == 0 and not await regions.tranche():
				return
	if vide:
		return
	st.generate_normals()
	if materiau_talus == null:
		materiau_talus = ShaderMaterial.new()
		materiau_talus.shader = load("res://scripts/regions/talus.gdshader") as Shader
	var mi := MeshInstance3D.new()
	mi.name = "Talus"
	mi.mesh = st.commit()
	mi.material_override = materiau_talus
	mi.visibility_range_end = Regions.VUE
	racine.add_child(mi)


## Quadrilatère vu de dessus (sens horaire), sommets partagés pour des normales douces.
static func _facette(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var haut := (b - a).cross(c - a).y > 0.0
	st.set_smooth_group(0)
	for p: Vector3 in ([a, c, b, a, d, c] if haut else [a, b, c, a, c, d]):
		st.add_vertex(p)


# ═══════════ Clôtures ═══════════

## Piquets et fils d'un côté puis de l'autre, par longueurs de 90 m, au-delà du fossé.
static func _clotures(e: Dictionary, s0: float, s1: float, m: RouteMaillage, regions: Regions) -> void:
	var ch: Chemin = e.chemin
	var o := float(e.c.demi) + 4.4
	var s := ceilf(s0 / 4.0) * 4.0
	while s < s1:
		var pan := floori(s / 90.0)
		var sd := 1.0 if pan % 2 == 0 else -1.0
		var dans := fmod(s, 90.0)
		if dans < 76.0 and _libre(e, s, sd * o, regions):
			var p := ch.pos(s, sd * o)
			m.poteau(p, 1.15, 0.1, Campagne.BOIS)
			if dans < 72.0 and _libre(e, s + 4.0, sd * o, regions):
				var q := ch.pos(s + 4.0, sd * o)
				for y: float in [0.45, 0.78, 1.08]:
					m.cable(p, y, q, y)
		s += 4.0
		if not await regions.tranche():
			return


# ═══════════ Signalisation ═══════════

## Balises blanches et rouges à l'extérieur des virages, chevrons dans les plus serrés, panneau de danger avant.
static func _virages(e: Dictionary, s0: float, s1: float, dec: DecorRegion, regions: Regions) -> void:
	if e.classe == "autoroute":
		return
	var ch: Chemin = e.chemin
	var l := float(e.longueur)
	var s := ceilf(s0 / 14.0) * 14.0
	while s < s1:
		var courbe := _courbure(ch, s, l)
		var o := float(e.c.demi) + 0.8
		if absf(courbe) > 0.16:
			var dehors := -signf(courbe)
			if _libre(e, s, dehors * o, regions, 0.4):
				var p := ch.pos(s, dehors * o)
				if absf(courbe) > 0.4:
					_chevron(dec, p, ch.tangente(s), dehors)
				else:
					dec.uni(Vector3(p.x, 0.5, p.y), Vector3(0.13, 1.0, 0.13), Color(0.93, 0.93, 0.9))
					dec.uni(Vector3(p.x, 0.82, p.y), Vector3(0.14, 0.18, 0.14), Color("c4161c"))
		elif s > 90.0 and s < l - 90.0:
			# le virage commence à une soixantaine de mètres : panneau de danger, dans le sens de la marche
			for sens: float in [1.0, -1.0]:
				var loin := _courbure(ch, s + sens * 62.0, l)
				if absf(loin) > 0.3 and absf(_courbure(ch, s + sens * 48.0, l)) <= 0.3 and _libre(e, s, sens * (o + 0.5), regions, 0.4):
					_danger(dec, ch.pos(s, sens * (o + 0.5)), ch.tangente(s) * sens, loin * sens > 0.0)
		s += 14.0


## Changement de cap sur 28 m autour de s (rad ; positif : la route tourne vers sa droite).
static func _courbure(ch: Chemin, s: float, l: float) -> float:
	if s < 16.0 or s > l - 16.0:
		return 0.0
	return ch.tangente(s - 14.0).angle_to(ch.tangente(s + 14.0))


## Dos gris des panneaux, vu par ceux qui viennent en face.
static func _dos() -> Material:
	return Outils3D.materiau(Color(0.5, 0.52, 0.54), 0.5, 0.4)


static func _support(dec: DecorRegion, p: Vector2, sens: Vector2, h: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = atan2(-sens.x, -sens.y)       # face aux voitures qui arrivent
	dec.fixe.add_child(n)
	Outils3D.boite(n, Vector3(0.07, h, 0.07), Vector3(0, h * 0.5, -0.05), Outils3D.materiau(Color(0.6, 0.62, 0.64), 0.5, 0.5))
	return n


## Panneau à chevron, visible dans les deux sens.
static func _chevron(dec: DecorRegion, p: Vector2, t: Vector2, dehors: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	n.rotation.y = atan2(-t.x, -t.y)
	dec.fixe.add_child(n)
	var blanc := Outils3D.materiau(Color(0.94, 0.94, 0.92), 0.5, 0.0, 0.12)
	var bleu := Outils3D.materiau(Color(0.07, 0.2, 0.5), 0.5)
	Outils3D.boite(n, Vector3(0.75, 0.75, 0.05), Vector3(0, 0.95, 0), bleu)
	Outils3D.boite(n, Vector3(0.07, 0.6, 0.07), Vector3(0, 0.3, 0), blanc)
	for f: float in [-1.0, 1.0]:
		# la flèche montre l'intérieur du virage : à l'opposé du côté où est le panneau
		var vers := -dehors
		for k: float in [-1.0, 1.0]:
			var b := Outils3D.boite(n, Vector3(0.13, 0.42, 0.012), Vector3(vers * 0.02, 0.95 + k * 0.14, f * 0.03), blanc)
			b.rotation.z = k * vers * 0.75


## Triangle « virage » : blanc bordé de rouge, flèche noire coudée.
static func _danger(dec: DecorRegion, p: Vector2, sens: Vector2, a_droite: bool) -> void:
	var n := _support(dec, p, sens, 2.0)
	var rouge := Outils3D.materiau(Color("c8201c"), 0.5, 0.0, 0.12)
	var blanc := Outils3D.materiau(Color(0.95, 0.95, 0.92), 0.5, 0.0, 0.12)
	var noir := Outils3D.materiau(Color(0.05, 0.05, 0.05), 0.6)
	# (un cylindre a au moins quatre côtés : des prismes)
	for q: Array in [[1.0, -0.02, _dos()], [1.0, 0.0, rouge], [0.7, 0.015, blanc]]:
		var tri := MeshInstance3D.new()
		var prisme := PrismMesh.new()
		prisme.size = Vector3(q[0], float(q[0]) * 0.87, 0.03)
		tri.mesh = prisme
		tri.material_override = q[2]
		tri.position = Vector3(0, 2.13 + 0.04 * (1.0 - float(q[0])), q[1])
		n.add_child(tri)
	var d := 1.0 if a_droite else -1.0
	Outils3D.boite(n, Vector3(0.055, 0.2, 0.012), Vector3(-d * 0.04, 1.98, 0.04), noir)
	var bras := Outils3D.boite(n, Vector3(0.055, 0.22, 0.012), Vector3(d * 0.02, 2.12, 0.04), noir)
	bras.rotation.z = -d * 0.7


## Limitation rappelée à l'entrée de la route, puis tous les 700 m, à droite de chaque sens.
static func _limitations(e: Dictionary, s0: float, s1: float, dec: DecorRegion, racine: Node3D, regions: Regions) -> void:
	var l := float(e.longueur)
	var ch: Chemin = e.chemin
	var o := float(e.c.demi) + (1.7 if e.classe == "autoroute" else 1.3)
	for sens: float in [1.0, -1.0]:
		var u := 130.0 if e.classe == "autoroute" else 85.0
		while u < l - 60.0:
			var s := u if sens > 0.0 else l - u
			u += 700.0
			if s < s0 or s >= s1 or not _libre(e, s, sens * o, regions, 0.4):
				continue
			var n := _support(dec, ch.pos(s, sens * o), ch.tangente(s) * sens, 2.1)
			var rouge := Outils3D.materiau(Color("c8201c"), 0.5, 0.0, 0.12)
			var blanc := Outils3D.materiau(Color(0.95, 0.95, 0.92), 0.5, 0.0, 0.12)
			var r := 0.52 if e.classe == "autoroute" else 0.4
			Outils3D.cylindre(n, r, 0.03, Vector3(0, 2.3, -0.02), _dos(), 20).rotation.x = PI * 0.5
			Outils3D.cylindre(n, r, 0.03, Vector3(0, 2.3, 0), rouge, 20).rotation.x = PI * 0.5
			Outils3D.cylindre(n, r * 0.76, 0.03, Vector3(0, 2.3, 0.015), blanc, 20).rotation.x = PI * 0.5
			var t := Enseigne.texte(racine, str(int(e.limite)), Color(0.05, 0.05, 0.05), r * 0.72, r * 1.35, 70.0)
			t.position = n.transform * Vector3(0, 2.3, 0.045)
			t.rotation.y = n.rotation.y
