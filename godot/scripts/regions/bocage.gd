class_name Bocage
extends RefCounted
## Plan moyen de la campagne : haies hautes en limite de parcelle, rideaux d'arbres et petits bois, qui arrêtent le regard avant
## l'horizon. Tout le feuillage d'un quartier (une case de Campagne, une région, un côté de la ville) tient dans un seul maillage ; les
## arbres qui en dépassent rejoignent les semis de DecorRegion. `Regions.rideaux` garde les pieds des haies : tests/domaines/regions.gd
## vérifie que, d'un point au hasard, les trois quarts de l'horizon sont coupés à moins de 250 m.

const PAS := 7.0
const PORTEES: Array[float] = [0.6, 0.82, 1.0, 1.0]        ## part de la distance de vue, par qualité
const PASSAGE := 7.0                 ## m ouverts au milieu d'une limite : on passe d'un champ à l'autre
const VERTS: Array[Color] = [Color("4f7434"), Color("5b7d38"), Color("47693a"), Color("5e7639")]

const COUCHE_HAIES := 16              ## couche physique 5 : haies qu'on traverse ; seule la caméra de poursuite s'arrête devant

static var materiau: ShaderMaterial

var dec: DecorRegion
var rng := RandomNumberGenerator.new()
var arbres := true
var solide := true                   ## les haies arrêtent une voiture (pas au bord de la ville : on y fuit la police)
var _souple: StaticBody3D
# le maillage : sommets partagés d'une section de haie à la suivante (quatre fois moins de mémoire que des triangles séparés)
var _points := PackedVector3Array()
var _normales := PackedVector3Array()
var _uv := PackedVector2Array()
var _couleurs := PackedColorArray()
var _indices := PackedInt32Array()
var _couleur := Color.WHITE
var _rideaux := PackedVector2Array()
var _pieds := PackedVector2Array()       ## toutes les haies, et [hauteur, largeur, teinte] de chacune : Verdure y pose de vraies feuilles de près
var _feuilles := PackedFloat32Array()
var essences: Array[int] = []            ## deux par quartier : chaque essence de plus coûte deux appels


func _init(p_dec: DecorRegion, graine: int) -> void:
	dec = p_dec
	rng.seed = graine
	var i := rng.randi() % dec.feuillus.size()
	essences = [int(dec.feuillus[i]), int(dec.feuillus[(i + 1 + rng.randi() % maxi(1, dec.feuillus.size() - 1)) % dec.feuillus.size()])]


## Construction abandonnée avant `terminer` : ce bloc n'est dans aucune scène.
func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and is_instance_valid(_souple) and _souple.get_parent() == null:
		_souple.free()


## Massif de feuilles de a à b : deux flancs bombés qui se rejoignent à la ligne de cimes. `h` : hauteur, `larg` : largeur au pied.
func haie(a: Vector2, b: Vector2, h: float, larg: float = 1.9, couleur := Color(0, 0, 0, 0)) -> void:
	var l := a.distance_to(b)
	if l < 6.0:
		return
	var vert: Color = couleur if couleur.a > 0.0 else VERTS[rng.randi() % VERTS.size()]
	vert.a = 1.0
	_couleur = vert
	var d := (b - a) / l
	var cote := Vector2(-d.y, d.x)
	var n := maxi(1, roundi(l / PAS))
	var u0 := rng.randf() * 500.0
	for i in n + 1:
		var bout := i == 0 or i == n
		var e := (0.8 if bout else 1.0) * rng.randf_range(0.86, 1.14)
		var hh := h * silhouette(a + d * (l * i / n)) * (0.8 if bout else rng.randf_range(0.9, 1.1))
		var c := a + d * (l * i / n) + cote * rng.randf_range(-0.16, 0.16) * larg
		var demi := larg * 0.5 * e
		var u := u0 + l * i / n
		var base := _points.size()
		# [écart, hauteur, hauteur relative, normale en travers] : pied et épaule de chaque côté, la ligne de cimes entre les deux
		for q: Array in [[-demi, -0.1, 0.0, -1.0], [-demi * 1.1, hh * 0.68, 0.68, -0.8], [0.0, hh * 1.32, 1.32, 0.0], [demi * 1.1, hh * 0.68, 0.68, 0.8], [demi, -0.1, 0.0, 1.0]]:
			var p := c + cote * float(q[0])
			_sommet(Vector3(p.x, q[1], p.y), Vector3(cote.x * float(q[3]), 0.55, cote.y * float(q[3])).normalized(), Vector2(u, q[2]))
		if i > 0:
			for k in 4:
				_carre(base - 5 + k, base - 4 + k, base + 1 + k, base + k)
		if bout:          # le bout est fermé, et feuillu comme le reste
			var vers := Vector3(d.x, 0.4, d.y).normalized() * (-1.0 if i == 0 else 1.0)
			var b0 := _points.size()
			for k in 5:
				_sommet(_points[base + k], vers, _uv[base + k])
			_carre(b0, b0 + 1, b0 + 3, b0 + 4)
			_indices.append_array([b0 + 1, b0 + 2, b0 + 3])
	_feuilles.append_array([h, larg, vert.r, vert.g, vert.b])
	_pieds.append_array([a, b])
	if h >= 2.0:
		_rideaux.append_array([a, b])
	if not solide and _souple == null:
		_souple = StaticBody3D.new()
		_souple.collision_layer = COUCHE_HAIES
		_souple.collision_mask = 0
	# sans nœud : il y a des milliers de haies
	var corps: StaticBody3D = dec.corps if solide else _souple
	var boite := BoxShape3D.new()
	boite.size = Vector3(larg * 0.8, h, l)
	var k := corps.create_shape_owner(corps)
	corps.shape_owner_set_transform(k, Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3((a.x + b.x) * 0.5, h * 0.5, (a.y + b.y) * 0.5)))
	corps.shape_owner_add_shape(k, boite)


# ═══════════ Matières unies : rien de plus à dessiner, elles sont dans le maillage des haies ═══════════

func _face(q: PackedVector3Array, n: Vector3) -> void:
	var base := _points.size()
	for p in q:
		_sommet(p, n, Vector2.ZERO)
	_carre(base, base + 1, base + 2, base + 3)


## Barre de a à b, de côté e : montants et câbles d'un pylône.
func barre(a: Vector3, b: Vector3, e: float, couleur: Color) -> void:
	_couleur = Color(couleur, 0.0)
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized() * e * 0.5
	var v := d.cross(u)
	for k: Array in [[u, v], [v, -u], [-u, -v], [-v, u]]:
		var n: Vector3 = k[0]
		var t: Vector3 = k[1]
		_face([a + n - t, a + n + t, b + n + t, b + n - t], n.normalized())


## Chemin de terre : deux ornières.
func chemin(a: Vector2, b: Vector2, couleur: Color) -> void:
	_couleur = Color(couleur, 0.0)
	var t := (b - a).normalized().orthogonal()
	for s: Vector2 in [Vector2(-1.15, -0.35), Vector2(0.35, 1.15)]:
		var q := PackedVector3Array()
		for p: Vector2 in [a + t * s.x, a + t * s.y, b + t * s.y, b + t * s.x]:
			q.append(Vector3(p.x, 0.02, p.y))
		_face(q, Vector3.UP)


## Foin roulé, couché ; son ombre est posée dessous.
func ballot(p: Vector2, cap: float, couleur: Color) -> void:
	const RAYON := 0.85
	const COTES := 10
	var axe := Vector3(cos(cap), 0, sin(cap))
	var t := Vector3(-axe.z, 0, axe.x)
	var c := Vector3(p.x, RAYON - 0.03, p.y)
	_couleur = Color(0.16, 0.17, 0.07, 0.0)
	var o := Vector3(p.x, 0.022, p.y)
	_face([o - axe * 0.72 - t * 0.7, o - axe * 0.72 + t * 0.7, o + axe * 0.72 + t * 0.7, o + axe * 0.72 - t * 0.7], Vector3.UP)
	var base := _points.size()
	for i in COTES + 1:
		var n := t * cos(TAU * i / COTES) + Vector3.UP * sin(TAU * i / COTES)
		_couleur = Color(couleur, 0.0)
		for s: float in [-0.66, 0.66]:
			_sommet(c + n * RAYON + axe * s, n, Vector2.ZERO)
		if i > 0:
			_carre(base + i * 2 - 2, base + i * 2 - 1, base + i * 2 + 1, base + i * 2)
	for s: float in [-1.0, 1.0]:          # le foin s'enroule : un cœur plus sombre
		_couleur = Color(couleur.darkened(0.34), 0.0)
		var coeur := _points.size()
		_sommet(c + axe * 0.66 * s, axe * s, Vector2.ZERO)
		_couleur = Color(couleur.darkened(0.06), 0.0)
		for i in COTES + 1:
			_sommet(_points[base + i * 2], axe * s, Vector2.ZERO)
			_points[coeur + 1 + i] = _points[base + i * 2 + (1 if s > 0.0 else 0)]
			if i > 0:
				_indices.append_array([coeur, coeur + i, coeur + i + 1])
	dec.collision(Vector3(p.x, 0.8, p.y), Vector3(1.5, 1.6, 1.5))


## Hauteur d'une haie le long de son tracé (1 en moyenne) : elle ondule, et par endroits il n'en reste que le pied. Verdure la suit.
static func silhouette(p: Vector2) -> float:
	var o := 1.0 + 0.24 * sin(p.x * 0.23 + 1.9 * sin(p.y * 0.05)) * cos(p.y * 0.21 + 1.3 * sin(p.x * 0.043)) + 0.2 * sin(p.x * 0.083 - p.y * 0.097)
	var trouee := sin(p.x * 0.061 + p.y * 0.134 + 2.0 * sin(p.x * 0.019)) * sin(p.y * 0.053 - p.x * 0.117)
	return o * lerpf(1.0, 0.36, smoothstep(0.66, 0.8, trouee))


func _sommet(p: Vector3, n: Vector3, uv: Vector2) -> void:
	_points.append(p)
	_normales.append(n)
	_uv.append(uv)
	_couleurs.append(_couleur)


func _carre(a: int, b: int, c: int, d: int) -> void:
	_indices.append_array([a, b, c, a, c, d])


## Petit bois : lisière touffue tout autour, de grands arbres qui en sortent.
func bois(c: Vector2, rayon: Vector2, h: float, nb_arbres: int) -> void:
	var nb := 9
	var tour: Array[Vector2] = []
	for i in nb:
		var a := TAU * i / nb
		tour.append(c + Vector2(cos(a) * rayon.x, sin(a) * rayon.y) * rng.randf_range(0.82, 1.1))
	var vert: Color = VERTS[rng.randi() % VERTS.size()].darkened(0.08)
	for i in nb:
		var a := tour[i]
		var b := tour[(i + 1) % nb]
		var haut := h * rng.randf_range(0.85, 1.15)
		if i % 4 == 0 and i < 8:          # deux entrées, face à face : personne ne reste enfermé dedans
			var coupe := (b - a).normalized() * (PASSAGE * 0.5 + 0.5)
			haie(a, (a + b) * 0.5 - coupe, haut, 4.4, vert)
			haie((a + b) * 0.5 + coupe, b, haut, 4.4, vert)
		else:
			haie(a, b, haut, 4.4, vert)
	for i in nb_arbres if arbres else 0:
		var a := rng.randf() * TAU
		var q := c + Vector2(cos(a) * rayon.x, sin(a) * rayon.y) * sqrt(rng.randf()) * 0.9
		dec.arbre(q.x, q.y, rng.randf_range(1.25, 1.75), false, false, essences[i % 2])


## Limite de parcelle de a à b, là où le terrain est libre (`libre` : Callable(Rect2) -> bool) : haie haute plantée d'arbres, rideau d'arbres
## au-dessus d'une haie basse, ou rien. Rend la part plantée.
func limite(a: Vector2, b: Vector2, libre: Callable, part := 0.8) -> void:
	if rng.randf() > part:
		return
	var l := a.distance_to(b)
	var d := (b - a) / l
	var rideau := rng.randf() < 0.22
	var h := rng.randf_range(2.3, 2.9) if rideau else rng.randf_range(2.7, 4.3)
	var nb := maxi(1, roundi(l / 13.0))
	var debut := -1.0
	var morceaux: Array[Vector2] = []
	for i in nb + 1:
		var s := l * i / nb
		var ok := i < nb
		if ok:
			var p := a + d * s
			var q := a + d * (l * (i + 1) / nb)
			ok = libre.call(Rect2(p, Vector2.ZERO).expand(q).grow(1.3))
		if ok and debut < 0.0:
			debut = s
		elif not ok and debut >= 0.0:
			morceaux.append(Vector2(debut, s))
			debut = -1.0
	var milieu := l * rng.randf_range(0.35, 0.65)
	for m in morceaux:
		var bouts: Array[Vector2] = [m]
		if milieu > m.x + 4.0 and milieu < m.y - 4.0:
			bouts = [Vector2(m.x, milieu - PASSAGE * 0.5), Vector2(milieu + PASSAGE * 0.5, m.y)]
		for o in bouts:
			if o.y - o.x < 4.0:
				continue
			haie(a + d * (o.x + 0.6), a + d * (o.y - 0.6), h, 1.7 if rideau else rng.randf_range(1.9, 2.6))
			var s := o.x + rng.randf_range(2.0, 7.0)
			while arbres and s < o.y - 1.5:
				var p := a + d * s
				var haut_jet := not rideau and rng.randf() < 0.22
				dec.arbre(p.x, p.y, rng.randf_range(1.7, 2.1) if haut_jet else rng.randf_range(1.0, 1.25) if rideau else rng.randf_range(0.8, 1.35), false, false, essences[0 if rideau or rng.randf() < 0.6 else 1])
				s += rng.randf_range(6.5, 8.5) if rideau else rng.randf_range(15.0, 32.0)


func terminer(racine: Node3D, portee: float, nom := "Bocage") -> void:
	if _indices.is_empty():
		return
	if materiau == null:
		materiau = ShaderMaterial.new()
		materiau.shader = load("res://scripts/regions/bocage.gdshader") as Shader
	var mi := MeshInstance3D.new()
	mi.name = nom
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = _points
	t[Mesh.ARRAY_NORMAL] = _normales
	t[Mesh.ARRAY_TEX_UV] = _uv
	t[Mesh.ARRAY_COLOR] = _couleurs
	t[Mesh.ARRAY_INDEX] = _indices
	var maille := ArrayMesh.new()
	maille.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	mi.mesh = maille
	mi.material_override = materiau
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(&"portee_haute", portee)
	mi.add_to_group(&"bocage")
	mi.visibility_range_end = portee * PORTEES[clampi(Reglages.qualite, 0, 3)]
	mi.visibility_range_end_margin = 25.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	racine.add_child(mi)
	if _souple:
		racine.add_child(_souple)
	Regions.instance.rideaux.append_array(_rideaux)
	Regions.instance.haies_hautes.append([_pieds, _feuilles])


## Basse et Moyenne : les haies lointaines s'effacent plus tôt (Regions._alleger ne s'occupe pas d'elles).
static func regler_qualite(arbre: SceneTree, q: int) -> void:
	for mi: MeshInstance3D in arbre.get_nodes_in_group(&"bocage"):
		mi.visibility_range_end = float(mi.get_meta(&"portee_haute")) * PORTEES[clampi(q, 0, 3)]


## Part de l'horizon coupée à moins de `portee` mètres de p par une haie, un bois ou un bâtiment (36 directions).
static func horizon_coupe(p: Vector2, batis: Array[Rect2], portee := 250.0) -> float:
	var r := Regions.instance.rideaux
	var coupe := 0
	for i in 36:
		var q := p + Vector2.from_angle(TAU * i / 36.0) * portee
		var arrete := false
		for k in range(0, r.size(), 2):
			if Geometry2D.segment_intersects_segment(p, q, r[k], r[k + 1]) != null:
				arrete = true
				break
		if not arrete:
			for b in batis:
				if b.intersects(Rect2(p, Vector2.ZERO).expand(q)) and (Campagne._segment_touche(p, q, b)):
					arrete = true
					break
		coupe += 1 if arrete else 0
	return coupe / 36.0


# ═══════════ Lisières de la ville ═══════════

const DEDANS := 270.0
const DEHORS := 340.0
const COTE := 228.0

## Douze morceaux de bocage entre les dernières maisons et les champs. Vus seulement de près : du centre, rien de plus à dessiner.
static func enregistrer(regions: Regions) -> void:
	for cote in 4:
		for k in 3:
			var a := -DEHORS + k * COTE
			var r := Rect2(a, DEDANS, COTE, DEHORS - DEDANS) if cote < 2 else Rect2(DEDANS, a, DEHORS - DEDANS, COTE)
			if cote % 2:
				r = Rect2(Vector2(r.position.x, -r.end.y), r.size) if cote < 2 else Rect2(Vector2(-r.end.x, r.position.y), r.size)
			var morceau := r
			regions.ajouter_unite("lisiere-%d-%d" % [cote, k], r, func(u: Dictionary) -> void: await _lisiere(u, morceau, regions))


static func _lisiere(u: Dictionary, r: Rect2, regions: Regions) -> void:
	var ville := (regions.get_parent() as Jeu).ville
	var dec := DecorRegion.new(u.racine, hash(r.position))
	dec.carre = 400.0
	dec.origine = r.position
	var b := Bocage.new(dec, hash(r.position) + 1)
	b.solide = false
	b.arbres = false          # les bosquets de Mobilier dépassent déjà : un seul appel par morceau
	var libre := func(q: Rect2) -> bool:
		if ville.emprises.any(func(e: Rect2) -> bool: return e.grow(4.0).intersects(q)) or Campagne._reserves.any(func(e: Rect2) -> bool: return e.intersects(q)):
			return false
		for l: Array[Rect2] in [ville.amenages, ville.dalles]:
			if l.any(func(e: Rect2) -> bool: return e.grow(2.0).intersects(q)):
				return false
		for axe: float in Monde.RX:
			# les rues, et un cône de vue devant leur bout
			if q.grow(13.0).intersects(Rect2(axe - 1.0, -DEHORS, 2.0, 2.0 * DEHORS)) or q.grow(13.0).intersects(Rect2(-DEHORS, axe - 1.0, 2.0 * DEHORS, 2.0)):
				return false
		for p: Vector2 in [q.position, q.end]:
			if not regions.reseau.plus_proche(p.x, p.y, 9.0).is_empty():
				return false
		return true
	var long := r.size.x > r.size.y
	var n := 3
	for i in n:
		var s0 := (r.position.x if long else r.position.y) + i * COTE / n
		var s1 := s0 + COTE / n
		var place := func(s: float, t: float) -> Vector2: return Vector2(s, r.position.y + t) if long else Vector2(r.position.x + t, s)
		b.limite(place.call(s0 + 2.0, 33.0), place.call(s1 - 2.0, 33.0), libre, 1.0)
		b.limite(place.call(s0, 4.0), place.call(s0, 29.0), libre, 0.6)
		b.limite(place.call(s0, 37.0), place.call(s0, 68.0), libre, 0.8)
		if b.rng.randf() < 0.6:
			var c: Vector2 = place.call((s0 + s1) * 0.5, 52.0)
			if libre.call(Rect2(c, Vector2.ZERO).grow(17.0)):
				b.bois(c, Vector2(15, 11) if long else Vector2(11, 15), 5.0, 7)
		if not await regions.tranche():
			return
	b.terminer(u.racine, 250.0)
	await dec.terminer()
