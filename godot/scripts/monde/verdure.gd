class_name Verdure
extends Node3D
## Abords des bâtiments : haies basses au bord des pelouses, massifs au pied des murs, touffes d'herbe. Décor seulement (rien n'est
## solide), jamais devant une porte, une façade d'accueil, une entrée de garage ni près d'un carrefour, et plus bas qu'un passant.
##
## La ville n'est pas semée d'avance : chaque case de CASE mètres est tirée au sort (toujours pareil) quand on s'en approche, une par
## image au plus. Trois semis en tout suivent la caméra : trois appels de rendu, quel que soit l'endroit. Les plantes sortent du sol à la
## limite de la portée (arbre.gdshader) : aucune n'apparaît d'un coup.

const CASE := 24.0
const PORTEE: Array[float] = [36.0, 60.0, 72.0, 90.0]        ## m, par qualité
const GENRES: Array[int] = [Arbres.HAIE, Arbres.Essence.BUISSON, Arbres.HERBE]
const POURPRE := Color("7a4438")        ## quelques massifs au feuillage rouge
const HAUTEUR_MAX := 1.0
const ALLURE := 0.35            ## part du pied des murs plantée
const CARREFOUR := 20.0         ## m autour d'un axe croisé : on doit voir venir
const TROTTOIR_REGION := 2.8      ## m du bord de la chaussée au bord extérieur du trottoir d'une rue de région
const DEVANT := 40.0            ## m laissés libres entre l'entrée d'un lieu et la rue
const MARGE_MAX := 4.0          ## m : la plus grande marge demandée à `pelouse`

var ville: Ville
var _semis: Array[MultiMeshInstance3D] = []
var _cases := {}                 ## Vector2i → un tampon par genre (PackedFloat32Array)
var _batis := {}                 ## Vector2i → Array[Rect2]
var _sols_ville := {}            ## de même : aménagements, dalles, entrées et seuils de la ville
var _cultures := {}              ## de même : champs cultivés
var _paves := {}                 ## de même : cours, allées et parvis des régions
var _devants := {}               ## de même : devant les façades d'entrée, rien de plus haut que l'herbe
var _haies := {}                 ## feuilles des haies des régions (DecorRegion.haie) : case → tampon prêt pour le moteur
var _haies_lues := 0
var _hautes := {}                ## haies hautes (Bocage) : case → [a, b, hauteur, largeur, teinte]
var _hautes_lues := 0
var _routes := {}                ## voir _routes_de
var _lus := Vector4i.ZERO        ## bâtiments et sols des régions déjà rangés
var _reserves: Array[Rect2] = [] ## devant les lieux : ni haie ni massif
var _portes: PackedVector2Array
var _centre := Vector2i.MAX
var _ilots: Array[Rect2] = []
var _portee := 0.0
var _matiere: ShaderMaterial


func _ready() -> void:
	for r in ville.emprises:
		_ranger(_batis, r)
	for r in ville.batiments.devants:
		_ranger(_devants, r)
	for l: Array[Rect2] in [ville.amenages, ville.dalles, ville.bateaux, ville.seuils]:
		for r in l:
			_ranger(_sols_ville, r, MARGE_MAX)
	for q in Monde.zones():
		var r := Monde.emprise(q)
		_reserves.append(r.merge(Rect2(r.position - (q.n as Vector2) * DEVANT, r.size)))
		_portes.append(q.porte)
	_matiere = Arbres.materiau().duplicate() as ShaderMaterial          # même programme : rien à traduire de plus
	for genre in GENRES:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Arbres.maillage(genre)
		var s := MultiMeshInstance3D.new()
		s.name = "Semis%d" % genre
		s.multimesh = mm
		s.material_override = _matiere
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visible = false
		add_child(s)
		_semis.append(s)
	regler_qualite(Reglages.qualite)


func regler_qualite(q: int) -> void:
	_portee = PORTEE[clampi(q, 0, 3)]
	_matiere.set_shader_parameter("portee", _portee)
	_centre = Vector2i.MAX


## Appelé par Ville à chaque image.
func suivre_camera(cam: Vector3) -> void:
	_lire_les_regions()
	var c := _case_de(Vector2(cam.x, cam.z))
	var r := ceili(_portee / CASE)
	var a_faire := Vector2i.MAX
	var mieux := INF
	for i in range(c.x - r, c.x + r + 1):
		for j in range(c.y - r, c.y + r + 1):
			var k := Vector2i(i, j)
			var d := float((k - c).length_squared())
			if d < mieux and not _cases.has(k):
				mieux = d
				a_faire = k
	if a_faire != Vector2i.MAX:
		_cases[a_faire] = _semer(a_faire)
	elif c != _centre:
		_centre = c
		_poser(c, r)


func _poser(c: Vector2i, r: int) -> void:
	for g in GENRES.size():
		var tampon := PackedFloat32Array()
		for i in range(c.x - r, c.x + r + 1):
			for j in range(c.y - r, c.y + r + 1):
				tampon.append_array(_cases[Vector2i(i, j)][g])
		var n := tampon.size() / 16
		var mm := _semis[g].multimesh
		_semis[g].visible = n > 0
		if n == 0:
			continue
		# la place du semis ne fait que grandir, par paliers : le moteur ne la réalloue pas à chaque pas
		if n > mm.instance_count:
			mm.instance_count = ceili(n / 256.0) * 256
		mm.visible_instance_count = n
		tampon.resize(mm.instance_count * 16)
		mm.buffer = tampon
		var cote := (2.0 * r + 1.0) * CASE
		_semis[g].custom_aabb = AABB(Vector3((c.x - r) * CASE, -0.5, (c.y - r) * CASE), Vector3(cote, 3.0, cote))


static func _case_de(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CASE), floori(p.y / CASE))


## Une région vient d'être construite : ses bâtiments et ses sols comptent, et les cases déjà semées là sont à refaire.
func _lire_les_regions() -> void:
	var regions := Regions.instance
	if regions == null:
		return
	while _haies_lues < regions.haies.size():
		var h: Array = regions.haies[_haies_lues]
		var k := _case_de(h[0])
		if not _haies.has(k):
			_haies[k] = PackedFloat32Array()
		_ajouter(_haies[k], h[0], h[1], h[2], h[3], h[4])
		if _cases.erase(k):
			_centre = Vector2i.MAX
		_haies_lues += 1
	while _hautes_lues < regions.haies_hautes.size():
		var h: Array = regions.haies_hautes[_hautes_lues]
		_hautes_lues += 1
		var pieds: PackedVector2Array = h[0]
		var d: PackedFloat32Array = h[1]
		for i in d.size() / 5:
			var a := pieds[i * 2]
			var b := pieds[i * 2 + 1]
			var e := [a, b, d[i * 5], d[i * 5 + 1], Color(d[i * 5 + 2], d[i * 5 + 3], d[i * 5 + 4])]
			var de := _case_de(Vector2(minf(a.x, b.x), minf(a.y, b.y)))
			var vers := _case_de(Vector2(maxf(a.x, b.x), maxf(a.y, b.y)))
			for x in range(de.x, vers.x + 1):
				for y in range(de.y, vers.y + 1):
					var k := Vector2i(x, y)
					if not _hautes.has(k):
						_hautes[k] = []
					(_hautes[k] as Array).append(e)
					if _cases.erase(k):
						_centre = Vector2i.MAX
	var nb := Vector4i(regions.batis.size(), regions.paves.size(), regions.devants.size(), regions.cultures.size())
	if nb == _lus:
		return
	for i in range(_lus.x, regions.batis.size()):
		_ranger(_batis, regions.batis[i])
	for i in range(_lus.y, regions.paves.size()):
		_ranger(_paves, regions.paves[i])
	for i in range(_lus.z, regions.devants.size()):
		_ranger(_devants, regions.devants[i])
	for i in range(_lus.w, regions.cultures.size()):
		_ranger(_cultures, regions.cultures[i])
	_lus = nb


func _ranger(ou: Dictionary, r: Rect2, autour := 2.0) -> void:
	var a := _case_de(r.position - Vector2.ONE * autour)
	var b := _case_de(r.end + Vector2.ONE * autour)
	for i in range(a.x, b.x + 1):
		for j in range(a.y, b.y + 1):
			var k := Vector2i(i, j)
			if not ou.has(k):
				ou[k] = []
			(ou[k] as Array).append(r)
			if _cases.erase(k):
				_centre = Vector2i.MAX


# ═══════════ Où planter ═══════════

## De l'herbe nue à moins de `marge` mètres à la ronde : ni bâtiment, ni trottoir, ni dalle, ni chaussée.
func pelouse(p: Vector2, marge: float) -> bool:
	for r: Rect2 in _batis.get(_case_de(p), []):
		if r.grow(marge).has_point(p):
			return false
	if absf(p.x) < 312.0 and absf(p.y) < 312.0:
		for a in Monde.RX:
			if absf(p.x - a) < Ville.BORD_TROTTOIR + marge:
				return false
		for a in Monde.RZ:
			if absf(p.y - a) < Ville.BORD_TROTTOIR + marge:
				return false
		for o: Vector2 in [Vector2.ZERO, Vector2(marge, 0), Vector2(-marge, 0), Vector2(0, marge), Vector2(0, -marge)]:
			if ville.hauteur_sol(p.x + o.x, p.y + o.y) > 0.01:
				return false
		for r: Rect2 in _sols_ville.get(_case_de(p), []):
			if r.grow(marge).has_point(p):
				return false
		return true
	for l: Dictionary in [_paves, _cultures]:
		for r: Rect2 in l.get(_case_de(p), []):
			if r.grow(marge).has_point(p):
				return false
	if Regions.instance == null:
		return false
	for e: Array in _routes_de(_case_de(p)):
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, e[0], e[1])) < float(e[2]) + marge:
			return false
	for g: Dictionary in Regions.instance.reseau.giratoires:
		var d := p.distance_to(Vector2(g.cx, g.cz))
		if d < float(g.ro) + marge + TROTTOIR_REGION and d > float(g.ri) - 1.0 - marge - TROTTOIR_REGION:
			return false
	return true


## Les bouts de route qui passent près d'une case : [de, à, demi-largeur avec trottoir]. Cherchés une fois, pas pour chaque brin d'herbe.
func _routes_de(k: Vector2i) -> Array:
	if not _routes.has(k):
		var l: Array = []
		var case := Rect2(Vector2(k) * CASE, Vector2.ONE * CASE)
		for e: Dictionary in Regions.instance.reseau.troncons:
			var demi := float(e.c.demi) + TROTTOIR_REGION
			var autour := case.grow(demi + MARGE_MAX)
			if not autour.intersects(e.boite, true):
				continue
			var pts := (e.chemin as Chemin).pts
			for i in pts.size() - 1:
				if autour.intersects(Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1]), true):
					l.append([pts[i], pts[i + 1], demi])
		_routes[k] = l
	return _routes[k]


## Une plante haute gênerait-elle ici un trajet, une porte, une enseigne ou la vue sur un carrefour ?
func gene(p: Vector2) -> bool:
	for r: Rect2 in _devants.get(_case_de(p), []):
		if r.grow(0.4).has_point(p):
			return true
	for r in _reserves:
		if r.has_point(p):
			return true
	for q in _portes:
		if p.distance_squared_to(q) < 36.0:
			return true
	if absf(p.x) < 312.0 and absf(p.y) < 312.0:
		var pres_x := INF
		var pres_z := INF
		for a in Monde.RX:
			pres_x = minf(pres_x, absf(p.x - a))
		for a in Monde.RZ:
			pres_z = minf(pres_z, absf(p.y - a))
		return maxf(pres_x, pres_z) < CARREFOUR
	return false


## Tout ce qui pousse dans une case : un tampon par genre, prêt pour le moteur.
func _semer(k: Vector2i) -> Array[PackedFloat32Array]:
	var t: Array[PackedFloat32Array] = [(_haies.get(k, PackedFloat32Array()) as PackedFloat32Array).duplicate(), PackedFloat32Array(), PackedFloat32Array()]
	var bati: Array = _batis.get(k, [])
	var o := Vector2(k) * CASE
	var en_ville := absf(o.x + CASE * 0.5) < 300.0 and absf(o.y + CASE * 0.5) < 300.0
	_garnir(k, t[1])
	# le port est tout de béton, la Corniche a son relief
	if o.x > 1400.0 or o.y < -950.0 and not _pres_d_un_bati(k):
		return t
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	var case := Rect2(o, Vector2.ONE * CASE)
	for r: Rect2 in bati:
		_au_pied_des_murs(r, case, rng, t)
	if en_ville or _pres_d_un_bati(k):
		_dans_les_pelouses(case, rng, t)
	if o.y > -950.0 and not _amenage(case.get_center()):
		_friche(case, rng, t)
	if en_ville:
		_au_bord_des_rues(case, rng, t)
	return t


## Le tour d'un bâtiment : par endroits un massif de trois à cinq arbustes, des herbes ailleurs.
func _au_pied_des_murs(r: Rect2, case: Rect2, rng: RandomNumberGenerator, t: Array[PackedFloat32Array]) -> void:
	for cote: Array in [[r.position, Vector2(r.size.x, 0), Vector2(0, -1)], [Vector2(r.position.x, r.end.y), Vector2(r.size.x, 0), Vector2(0, 1)],
			[r.position, Vector2(0, r.size.y), Vector2(-1, 0)], [Vector2(r.end.x, r.position.y), Vector2(0, r.size.y), Vector2(1, 0)]]:
		var long: Vector2 = cote[1]
		var dehors: Vector2 = cote[2]
		var sens := long.normalized()
		var s := 0.8 + rng.randf()
		while s < long.length() - 0.8:
			var p: Vector2 = cote[0] + sens * s
			var pied := p + dehors * 0.75
			if not case.has_point(pied):
				s += 1.3
				continue
			if rng.randf() < ALLURE and pelouse(p + dehors * 1.0, 0.4) and not gene(pied):
				var ton := POURPRE if rng.randf() < 0.14 else Arbres.teinte(Arbres.Essence.BUISSON, rng)
				for i in rng.randi_range(3, 5):
					var q := pied + sens * i * 1.05 + dehors * rng.randf_range(-0.05, 0.35)
					if s + i * 1.05 < long.length() - 0.5 and pelouse(q, 0.4) and not gene(q):
						var e := rng.randf_range(0.5, 0.72)
						_ajouter(t[1], q, rng.randf() * TAU, Vector3(e, e * rng.randf_range(0.8, 1.05), e), 0.32, ton * rng.randf_range(0.9, 1.1))
				s += 6.0 + rng.randf() * 6.0
				continue
			var h := p + dehors * rng.randf_range(0.15, 0.5)
			if rng.randf() < 0.6 and pelouse(h, 0.1):
				_herbe(t[2], h, rng)
			s += rng.randf_range(0.6, 1.7)


func _pres_d_un_bati(k: Vector2i) -> bool:
	for i in range(-1, 2):
		for j in range(-1, 2):
			if _batis.has(k + Vector2i(i, j)):
				return true
	return false


## Des touffes par petits groupes au milieu de l'herbe, à portée de tondeuse près : pas deux pelouses pareilles.
func _dans_les_pelouses(case: Rect2, rng: RandomNumberGenerator, t: Array[PackedFloat32Array]) -> void:
	for groupe in 5:
		var c := case.position + Vector2(rng.randf(), rng.randf()) * CASE
		if not pelouse(c, 0.3):
			continue
		for i in rng.randi_range(2, 6):
			var p := c + Vector2(rng.randfn(0.0, 0.7), rng.randfn(0.0, 0.7))
			if pelouse(p, 0.1):
				_herbe(t[2], p, rng)


## De vraies feuilles sur les flancs et la crête des haies hautes : vues de près, elles cachent le massif peint de Bocage.
func _garnir(k: Vector2i, tampon: PackedFloat32Array) -> void:
	var case := Rect2(Vector2(k) * CASE, Vector2.ONE * CASE)
	for h: Array in _hautes.get(k, []):
		var a: Vector2 = h[0]
		var b: Vector2 = h[1]
		var haut: float = h[2]
		var l := a.distance_to(b)
		var d := (b - a) / l
		var cote := d.orthogonal()
		var s := 0.5
		while s < l:
			var p := a + d * s
			if case.has_point(p):
				var g := absi(hash(p))
				var la := haut * Bocage.silhouette(p)
				var ton: Color = (h[4] as Color) * (1.02 + (g % 17) * 0.017)
				ton.a = 1.0
				# des arbustes serrés, chacun à sa hauteur : sur un flanc, sur l'autre, et un qui dépasse
				for q: Array in [[0.42, g / 17 % 11, 1.0], [-0.42, g / 187 % 11, 1.0], [0.0, 11, 0.8]]:
					var e: float = float(q[2]) * la * (0.42 + (g / 2057 % 7) * 0.025)
					var y := la * lerpf(0.02, 0.56, int(q[1]) / 11.0)
					_ajouter(tampon, p + cote * float(q[0]) * float(h[3]), g % 63 * 0.1 + int(q[1]), Vector3(e * 1.05, e, e * 1.05), y, ton * (0.82 + 0.025 * int(q[1])))
			s += haut * 0.24


## Dans un cœur d'îlot aménagé (CoeursIlot), l'herbe est tondue.
func _amenage(p: Vector2) -> bool:
	if _ilots.is_empty():
		for o: Dictionary in CoeursIlot.ILOTS:
			var r := Rect2()
			for e in CoeursIlot.emprises_de(o):
				r = e if r.size == Vector2.ZERO else r.merge(e)
			_ilots.append(r.grow(8.0))
	return _ilots.any(func(r: Rect2) -> bool: return r.has_point(p))


## Grandes pelouses sans rien : l'herbe monte en nappes irrégulières, avec des coulées de fleurs et quelques fourrés. Loin des murs et des
## trottoirs ; rien n'est solide.
func _friche(case: Rect2, rng: RandomNumberGenerator, t: Array[PackedFloat32Array]) -> void:
	var ton: Color = AbordsRoute.FLEURS[rng.randi() % AbordsRoute.FLEURS.size()]
	ton.a = 0.0
	var fourres := 0
	var champs: Array = _cultures.get(_case_de(case.get_center()), [])
	for essai in 90:
		var p := case.position + Vector2(rng.randf(), rng.randf()) * CASE
		var v := sin(p.x * 0.11 + 1.3 * sin(p.y * 0.063)) * sin(p.y * 0.127 + 1.1 * sin(p.x * 0.057))          # nappes d'une vingtaine de mètres
		if v < 0.1 or champs.any(func(r: Rect2) -> bool: return r.grow(1.0).has_point(p)) or not pelouse(p, MARGE_MAX):
			continue
		if v > 0.45 and fourres < 2 and rng.randf() < 0.12 and not gene(p):
			fourres += 1
			var feuillage := Arbres.teinte(Arbres.Essence.BUISSON, rng)
			for i in rng.randi_range(3, 6):
				var q := p + Vector2(rng.randfn(0.0, 1.5), rng.randfn(0.0, 1.5))
				var e := rng.randf_range(0.6, 0.95)
				if gene(q) or not pelouse(q, 1.0):
					continue
				_ajouter(t[1], q, rng.randf() * TAU, Vector3(e, e * rng.randf_range(0.8, 1.0), e), 0.3, feuillage * rng.randf_range(0.88, 1.1))
			continue
		var h := rng.randf_range(0.5, 0.75) + 0.35 * v
		var fleurs := v > 0.5 and rng.randf() < 0.45
		_ajouter(t[2], p, rng.randf() * TAU, Vector3(h * 1.35, h, h * 1.35), -0.02, ton if fleurs else Color("7c9a3c").lerp(Color("b0a75a"), rng.randf()))


## La lisière d'une pelouse le long d'un trottoir : quelques haies taillées, des touffes par plaques.
func _au_bord_des_rues(case: Rect2, rng: RandomNumberGenerator, t: Array[PackedFloat32Array]) -> void:
	for horizontal: bool in [true, false]:
		for a: float in (Monde.RZ if horizontal else Monde.RX):
			for sd: float in [-1.0, 1.0]:
				var bord := a + sd * (Ville.BORD_TROTTOIR + 0.55)
				var d0 := case.position.y if horizontal else case.position.x
				if bord < d0 or bord >= d0 + CASE:
					continue
				var u0 := case.position.x if horizontal else case.position.y
				var place := func(u: float, ecart: float) -> Vector2:
					return Vector2(u, bord + sd * ecart) if horizontal else Vector2(bord + sd * ecart, u)
				# une haie au plus par case et par bord : on passe à côté
				var debut := u0 + rng.randf_range(1.0, 7.0)
				var morceaux := rng.randi_range(3, 8)
				var ton := Arbres.teinte(Arbres.Essence.BUISSON, rng)
				if rng.randf() < 0.9:
					for i in morceaux:
						var p: Vector2 = place.call(debut + i * 1.5, 0.0)
						if pelouse(p, 0.4) and pelouse(place.call(debut + i * 1.5, 1.6), 0.4) and not gene(p):
							_ajouter(t[0], p, (0.0 if horizontal else PI * 0.5) + (PI if rng.randf() < 0.5 else 0.0), Vector3(1.0, rng.randf_range(0.96, 1.04), 1.0), 0.0, ton * rng.randf_range(0.96, 1.04))
				var u := u0 + rng.randf()
				while u < u0 + CASE:
					var p: Vector2 = place.call(u, rng.randf_range(-0.4, 0.5))
					if sin(u * 0.55 + a) + sin(u * 0.23) > -0.5 and pelouse(p, 0.08):
						_herbe(t[2], p, rng)
					u += rng.randf_range(0.35, 1.3)


func _herbe(tampon: PackedFloat32Array, p: Vector2, rng: RandomNumberGenerator) -> void:
	var fleur := rng.randf() < 0.07
	var c: Color = AbordsRoute.FLEURS[rng.randi() % AbordsRoute.FLEURS.size()] if fleur else Color("6f9a3a").lerp(Color("93a04c"), rng.randf())
	c.a = 0.0 if fleur else 1.0
	var e := rng.randf_range(0.3, 0.62)
	_ajouter(tampon, p, rng.randf() * TAU, Vector3(e * 1.2, e, e * 1.2), -0.02, c)


## Une plante de plus, au format des tampons de MultiMesh (trois lignes de quatre nombres, puis la couleur).
static func _ajouter(tampon: PackedFloat32Array, p: Vector2, tour: float, e: Vector3, y: float, c: Color) -> void:
	var b := Basis(Vector3.UP, tour).scaled_local(e)
	tampon.append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, y, b.x.z, b.y.z, b.z.z, p.y, c.r, c.g, c.b, c.a])
