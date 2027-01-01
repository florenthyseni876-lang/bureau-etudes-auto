class_name Arbres
extends RefCounted
## Arbres de la ville et des régions : un maillage par essence (tronc, branches et touffes de feuilles), posé en MultiMesh, une
## seule matière (arbre.gdshader : feuilles découpées, vent, lumière à travers le feuillage). Les touffes sont des cartes
## inclinées au hasard dont les normales partent du cœur de la couronne : l'arbre s'éclaire comme un volume, sans facettes.
##
## Sommet : UV = place dans le dessin des feuilles (l'écorce a UV.y = 2 et sa teinte dans UV.x), UV2 = (souplesse au vent, ombre
## propre). Couleur d'instance (sRGB) = teinte du feuillage. Pied à y = 0, échelle 1 = arbre adulte de la rue.

enum Essence { PLATANE, TILLEUL, CHENE, BOULEAU, PEUPLIER, PIN, SAPIN, BUISSON, CYPRES }

const TEINTES := {
	Essence.PLATANE: [Color("6f9440"), Color("7da04a"), Color("658a3c")],
	Essence.TILLEUL: [Color("5d8f3c"), Color("6a9a42"), Color("548838")],
	Essence.CHENE: [Color("557a34"), Color("4c7030"), Color("637f36")],
	Essence.BOULEAU: [Color("8fae50"), Color("9ab556"), Color("84a54c")],
	Essence.PEUPLIER: [Color("6d8f42"), Color("7a9a48"), Color("5f843c")],
	Essence.PIN: [Color("4f7440"), Color("5a7d44"), Color("486a3c")],
	Essence.SAPIN: [Color("4a7a4c"), Color("426e46"), Color("548452")],
	Essence.BUISSON: [Color("587f38"), Color("4c7434"), Color("66893e")],
	Essence.CYPRES: [Color("3f6338"), Color("385a34"), Color("476c3e")],
}
const HERBE := 20                ## touffe d'herbes hautes (AbordsRoute) ; couleur d'instance : alpha 0 = fleurs de cette couleur
const HAIE := 21                 ## 1,5 m de haie taillée (Verdure), haute de 80 cm
const OMBRE := 100               ## essence + OMBRE : le même arbre pour les passes d'ombre, moins de cartes mais plus grandes
const PART_OMBRE := 0.36
const COTE := 128                ## pixels d'un dessin : bouquet de feuilles, rameau d'aiguilles, herbes à épis

static var _maillages := {}      ## essence → ArrayMesh
static var _materiau: ShaderMaterial

var _legere := false            ## maillage d'ombre en cours
var _rng := RandomNumberGenerator.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()


static func maillage(essence: int) -> ArrayMesh:
	if not _maillages.has(essence):
		_maillages[essence] = Arbres.new()._batir(essence)
	return _maillages[essence]


## Un semis d'arbres et son ombre. Redessiner tout le feuillage dans chaque passe d'ombre coûtait plus que de le montrer : l'ombre a son
## propre semis, aux cartes moins nombreuses et plus grandes, que l'œil ne voit jamais directement. Renvoie [semis, ombre].
static func semer(parent: Node, essence: int, places: Array, teintes: Array, portee: float) -> Array[MultiMeshInstance3D]:
	var s := Outils3D.multimesh(parent, maillage(essence), places, materiau(), teintes, portee)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var o := Outils3D.multimesh(parent, maillage(essence + OMBRE), places, materiau(), teintes, portee)
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return [s, o]


## Dessine toutes les essences au chargement : la première de chaque sorte coûterait sinon une dizaine de millisecondes en roulant.
static func preparer() -> void:
	for e: int in TEINTES:
		maillage(e)
		if e != Essence.BUISSON:
			maillage(e + OMBRE)
	maillage(HERBE)
	maillage(HAIE)


static func materiau() -> ShaderMaterial:
	if _materiau == null:
		_materiau = ShaderMaterial.new()
		_materiau.shader = preload("res://scripts/monde/arbre.gdshader")
		_materiau.set_shader_parameter("feuilles", _dessin())
	return _materiau


## Teinte d'un arbre de cette essence, un peu différente de ses voisins (sRGB).
static func teinte(essence: int, rng: RandomNumberGenerator) -> Color:
	var t: Array = TEINTES[essence]
	return (t[rng.randi() % t.size()] as Color) * rng.randf_range(0.86, 1.1)


func _batir(essence: int) -> ArrayMesh:
	_legere = essence >= OMBRE
	essence %= OMBRE
	_rng.seed = 700 + essence
	match essence:
		Essence.PLATANE:
			_tronc(3.0, 0.2, 0.62)
			_feuillu(4.7, Vector3(2.3, 1.9, 2.3), 9, 1.1, 170, 0.62)
		Essence.TILLEUL:
			_tronc(2.5, 0.17, 0.3)
			_feuillu(4.5, Vector3(1.75, 2.25, 1.75), 8, 1.0, 160, 0.3)
		Essence.CHENE:
			_tronc(2.3, 0.25, 0.22)
			_feuillu(4.3, Vector3(2.7, 1.8, 2.7), 10, 1.15, 180, 0.22)
		Essence.BOULEAU:
			_tronc(3.4, 0.11, 1.0)
			_feuillu(4.9, Vector3(1.35, 2.3, 1.35), 7, 0.85, 104, 1.0)
		Essence.PEUPLIER:
			_tronc(2.2, 0.18, 0.4)
			_feuillu(6.2, Vector3(0.95, 4.6, 0.95), 10, 0.95, 170, 0.4)
		Essence.CYPRES:
			_tronc(1.0, 0.14, 0.25)
			_feuillu(3.6, Vector3(0.6, 3.2, 0.6), 10, 0.62, 150, 0.25, true)
		Essence.PIN:
			_pin()
		Essence.SAPIN:
			_sapin()
		HERBE:
			_herbe()
		HAIE:
			_haie()
		_:
			_touffes([[Vector3(0, 0.05, 0), 0.8], [Vector3(0.45, 0.0, 0.2), 0.55], [Vector3(-0.4, 0.05, -0.25), 0.6]], 34, 0.62, Vector3(0, -0.6, 0), 0.35, false)
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = _v
	t[Mesh.ARRAY_NORMAL] = _n
	t[Mesh.ARRAY_COLOR] = _c
	t[Mesh.ARRAY_TEX_UV] = _uv
	t[Mesh.ARRAY_TEX_UV2] = _uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


# ═══════════ Bois ═══════════

## Tronçon de bois à `cotes` faces entre deux points ; ecorce : 0 brun sombre … 1 bouleau blanc.
func _bois(a: Vector3, b: Vector3, ra: float, rb: float, cotes: int, ecorce: float) -> void:
	if _legere:
		if ra < 0.1:
			return            # branches cachées dans le feuillage
		cotes = mini(cotes, 4)
	var axe := (b - a).normalized()
	var u := axe.cross(Vector3.FORWARD if absf(axe.z) < 0.9 else Vector3.RIGHT).normalized()
	var w := axe.cross(u)
	for i in cotes:
		var n0 := u * cos(TAU * i / cotes) + w * sin(TAU * i / cotes)
		var n1 := u * cos(TAU * (i + 1) / cotes) + w * sin(TAU * (i + 1) / cotes)
		var p := [a + n0 * ra, a + n1 * ra, b + n1 * rb, b + n0 * rb]
		var n := [n0, n1, n1, n0]
		for k: int in [0, 1, 2, 0, 2, 3]:
			_v.append(p[k])
			_n.append(n[k])
			_c.append(Color.WHITE)
			_uv.append(Vector2(ecorce, 2.0))
			_uv2.append(Vector2(0.012 * p[k].y, 1.0))


func _tronc(h: float, r: float, ecorce: float) -> void:
	var coude := Vector3(_rng.randf_range(-0.08, 0.08), h * 0.55, _rng.randf_range(-0.08, 0.08))
	_bois(Vector3(0, -0.1, 0), coude, r * 1.35, r, 7, ecorce)
	_bois(coude, Vector3(0, h, 0), r, r * 0.72, 7, ecorce)


# ═══════════ Feuillage ═══════════

## Couronne d'un feuillu : une masse centrale et des masses secondaires sur un ellipsoïde, une charpentière vers chacune.
func _feuillu(yc: float, r: Vector3, masses: int, carte: float, nb: int, ecorce: float, aiguilles: bool = false) -> void:
	var liste: Array = []
	var fut := maxf(1.0, yc - r.y * 0.75)
	for i in masses:
		var k := (i + 0.5) / masses
		var y := lerpf(-0.72, 0.8, k)
		var a := i * 2.4 + _rng.randf() * 0.7
		var large := sqrt(1.0 - y * y) * 0.62
		var c := Vector3(cos(a) * large * r.x, y * r.y, sin(a) * large * r.z) + Vector3(0, yc, 0)
		var rayon := minf(r.x, r.y) * _rng.randf_range(0.5, 0.66)
		if r.y > r.x * 2.0:            # port en fuseau : masses empilées, effilées vers la cime
			c = Vector3(c.x * 0.35, yc + r.y * lerpf(-0.85, 0.9, k), c.z * 0.35)
			rayon = r.x * (0.75 + 0.35 * sin(PI * minf(1.0, k * 1.5 + 0.1))) * (1.0 if k < 0.6 else lerpf(1.0, 0.5, (k - 0.6) / 0.4))
		liste.append([c, rayon])
		if i % 2 == 0:
			_bois(Vector3(0, fut, 0), Vector3(0, fut, 0).lerp(c, 0.85), 0.075, 0.03, 3, ecorce)
	liste.append([Vector3(0, yc, 0), minf(r.x, r.y) * 0.72])
	_bois(Vector3(0, fut, 0), Vector3(0, yc + r.y * 0.4, 0), 0.12, 0.04, 4, ecorce)
	_touffes(liste, nb, carte, Vector3(0, yc - r.y * 0.35, 0), r.y, aiguilles)


## Cartes de feuilles à la surface des masses [centre, rayon]. `coeur` : d'où partent les normales ; `demi` : demi-hauteur.
func _touffes(masses: Array, nb: int, carte: float, coeur: Vector3, demi: float, aiguilles: bool) -> void:
	if _legere:
		nb = roundi(nb * PART_OMBRE)
		carte *= sqrt(1.0 / PART_OMBRE) * 0.94
	var total := 0.0
	for m: Array in masses:
		total += float(m[1]) * float(m[1])
	for m: Array in masses:
		var c: Vector3 = m[0]
		var ray: float = m[1]
		var n := maxi(3, roundi(nb * ray * ray / total))
		var phase := _rng.randf() * TAU
		for i in n:
			var y := 1.0 - 2.0 * (i + 0.5) / n
			var a := phase + i * 2.399963
			var dehors := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
			var p := c + dehors * ray * _rng.randf_range(0.72, 1.0)
			var face := (dehors + Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5) * 1.5).normalized()
			# ombre propre : plus sombre dessous et près du cœur
			var haut := clampf((p.y - coeur.y) / (demi * 1.6) + 0.35, 0.0, 1.0)
			var ombre := lerpf(0.5, 1.0, haut) * lerpf(0.85, 1.05, clampf(dehors.y * 0.5 + 0.5, 0.0, 1.0))
			_carte(p, face, _rng.randf() * TAU, carte * _rng.randf_range(0.85, 1.2), carte * _rng.randf_range(0.85, 1.2), coeur, ombre, aiguilles)


func _carte(p: Vector3, face: Vector3, roulis: float, large: float, haut: float, coeur: Vector3, ombre: float, aiguilles: bool) -> void:
	var u := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized()
	var v := face.cross(u)
	var x := (u * cos(roulis) + v * sin(roulis)) * large * 0.5
	var y := (v * cos(roulis) - u * sin(roulis)) * haut * 0.5
	_quad([p - x - y, p + x - y, p + x + y, p - x + y], coeur, ombre, aiguilles)


func _quad(p: Array, coeur: Vector3, ombre: float, aiguilles: bool) -> void:
	var x0 := 1.0 / 3.0 if aiguilles else 0.0
	var uv := [Vector2(x0, 1), Vector2(x0 + 1.0 / 3.0, 1), Vector2(x0 + 1.0 / 3.0, 0), Vector2(x0, 0)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		var q: Vector3 = p[k]
		_v.append(q)
		_n.append((q - coeur).normalized())
		_c.append(Color.WHITE)
		_uv.append(uv[k])
		_uv2.append(Vector2(clampf(0.03 + q.y * 0.02, 0.0, 0.16), ombre))


## Pin parasol : long tronc clair, couronne plate et large d'aiguilles.
func _pin() -> void:
	var tete := Vector3(0.25, 4.6, 0.1)
	_bois(Vector3(0, -0.1, 0), Vector3(0.18, 2.4, 0.05), 0.24, 0.17, 7, 0.55)
	_bois(Vector3(0.18, 2.4, 0.05), tete, 0.17, 0.12, 7, 0.6)
	var masses: Array = [[tete + Vector3(0, 0.75, 0), 1.15]]
	for i in 7:
		var a := TAU * i / 7.0 + _rng.randf() * 0.4
		var d := _rng.randf_range(1.35, 2.0)
		var c := tete + Vector3(cos(a) * d, _rng.randf_range(0.35, 0.75), sin(a) * d)
		masses.append([c, _rng.randf_range(0.75, 0.95)])
		_bois(tete - Vector3(0, 0.3, 0), c - Vector3(0, 0.2, 0), 0.07, 0.03, 3, 0.5)
	var debut := _v.size()
	_touffes(masses, 128, 1.15, tete - Vector3(0, 1.6, 0), 1.6, true)
	for i in range(debut, _v.size()):         # couronne aplatie
		_v[i].y = tete.y + 0.55 + (_v[i].y - tete.y - 0.55) * 0.62


## Épicéa : étages de branches tombantes autour d'un fût sombre.
func _sapin() -> void:
	_bois(Vector3(0, -0.4, 0), Vector3(0, 6.9, 0), 0.2, 0.03, 6, 0.12)
	var etages := 5 if _legere else 11
	for e in etages:
		var k := float(e) / (etages - 1)
		var y := lerpf(1.3, 6.3, pow(k, 0.92))
		var r := lerpf(2.0, 0.42, k)
		var nb := 8 if e < 7 else 6
		for i in nb:
			var a := TAU * (i + 0.5 * (e % 2)) / nb + _rng.randf() * 0.25
			var d := Vector3(cos(a), 0, sin(a))
			var cote := Vector3(-d.z, 0, d.x) * r * 0.6
			var bas := Vector3(0, y - r * 0.36 * _rng.randf_range(0.8, 1.2), 0) + d * r
			var haut := Vector3(0, y + r * 0.2, 0)
			_quad([haut - cote * 0.75, haut + cote * 0.75, bas + cote, bas - cote], Vector3(0, y - 1.2, 0), lerpf(0.78, 1.15, k), true)
	# cime
	for a: float in [0.0, PI * 0.5]:
		var c := Vector3(cos(a), 0, sin(a)) * 0.34
		_quad([Vector3(0, 6.1, 0) - c, Vector3(0, 6.1, 0) + c, Vector3(0, 7.3, 0) + c, Vector3(0, 7.3, 0) - c], Vector3(0, 5.4, 0), 1.05, true)


## Trois cartes croisées ; normales vers le ciel : l'herbe s'éclaire comme le sol qui la porte.
func _herbe() -> void:
	for i in 3:
		var a := PI * i / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.42
		var haut := Vector3(_rng.randf_range(-0.08, 0.08), 0.62, _rng.randf_range(-0.08, 0.08))
		var p := [-d, d, d * 1.15 + haut, -d * 1.15 + haut]
		var uv := [Vector2(2.0 / 3.0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(2.0 / 3.0, 0)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			_v.append(p[k])
			_n.append(Vector3(0, 1, 0))
			_c.append(Color.WHITE)
			_uv.append(uv[k])
			_uv2.append(Vector2(0.09 if k >= 2 and k != 3 else 0.0, 0.62 if uv[k].y > 0.5 else 1.0))


## Haie taillée : un cœur sombre et plein, des feuilles à plat dessus et sur les côtés. Les bouts se touchent d'un morceau à l'autre.
func _haie() -> void:
	var l := 0.75
	var h := 0.74
	var e := 0.24
	for f: Array in [[Vector3(-l, 0, e), Vector3(l, 0, e), Vector3(l, h, e), Vector3(-l, h, e)], [Vector3(l, 0, -e), Vector3(-l, 0, -e), Vector3(-l, h, -e), Vector3(l, h, -e)],
			[Vector3(-l, h, e), Vector3(l, h, e), Vector3(l, h, -e), Vector3(-l, h, -e)], [Vector3(l, 0, e), Vector3(l, 0, -e), Vector3(l, h, -e), Vector3(l, h, e)],
			[Vector3(-l, 0, -e), Vector3(-l, 0, e), Vector3(-l, h, e), Vector3(-l, h, -e)]]:
		var n: Vector3 = ((f[2] as Vector3) - (f[0] as Vector3)).cross((f[1] as Vector3) - (f[0] as Vector3)).normalized() * -1.0
		for k: int in [0, 2, 1, 0, 3, 2]:
			_v.append(f[k])
			_n.append(n)
			_c.append(Color.WHITE)
			_uv.append(Vector2(2.0, 2.0))
			_uv2.append(Vector2(0.0, 1.0))
	var coeur := Vector3(0, h * 0.35, 0)
	for bout: float in [-1.0, 1.0]:
		for y: float in [0.2, 0.52]:
			_carte(Vector3(bout * l, y, 0), Vector3(bout, 0.2, 0).normalized(), _rng.randf() * TAU, 0.5, 0.46, coeur, lerpf(0.62, 0.95, y / 0.6), false)
	for i in 5:
		var x := lerpf(-l, l, (i + 0.5) / 5.0)
		_carte(Vector3(x, h + 0.02, _rng.randf_range(-0.05, 0.05)), Vector3(_rng.randf_range(-0.2, 0.2), 1, _rng.randf_range(-0.2, 0.2)).normalized(), _rng.randf() * TAU, 0.5, 0.5, Vector3(x, 0, 0), 1.05, false)
		for sd: float in [-1.0, 1.0]:
			for y: float in [0.2, 0.55]:
				_carte(Vector3(x + _rng.randf_range(-0.06, 0.06), y, sd * (e + 0.03)), Vector3(_rng.randf_range(-0.25, 0.25), 0.25, sd).normalized(), _rng.randf() * TAU, 0.46, 0.44, coeur * Vector3(0, 1, 0) + Vector3(x, 0, 0), lerpf(0.62, 0.95, y / 0.6), false)


# ═══════════ Dessin des feuilles ═══════════

## Trois dessins côte à côte (gris : la teinte vient de l'instance) ; dans le troisième, les épis et les fleurs ont un bleu nul.
static func _dessin() -> ImageTexture:
	var img := Image.create(COTE * 3, COTE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.8, 0.8, 0.0))      # le gris sous les trous évite un liseré sombre dans les réductions
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var c := COTE * 0.5
	for i in 120:
		var d := sqrt(rng.randf()) * c * 0.86
		var a := rng.randf() * TAU
		_feuille(img, Vector2(c + cos(a) * d, c + sin(a) * d), a + rng.randf_range(-1.3, 1.3), rng.randf_range(6.0, 8.5), rng.randf_range(3.0, 4.2), rng.randf_range(0.6, 1.0))
	# rameau : tige de haut en bas (v = 0 au bout), aiguilles en épi
	for k in 34:
		var v := 4.0 + k * 3.5
		var l := lerpf(16.0, 50.0, clampf(v / 90.0, 0.0, 1.0)) * rng.randf_range(0.8, 1.05)
		for s: float in [-1.0, 1.0]:
			_feuille(img, Vector2(COTE + c + s * l * 0.5, v - l * 0.12), PI * 0.5 - s * (PI * 0.5 + 0.35), l * 0.56, 2.6, rng.randf_range(0.62, 1.0), COTE)
	for k in 34:
		var x := COTE * 2 + rng.randf_range(10.0, COTE - 10.0)
		var h := rng.randf_range(40.0, 104.0)
		var a := -PI * 0.5 + rng.randf_range(-0.28, 0.28)
		_feuille(img, Vector2(x + cos(a) * h * 0.5, COTE - h * 0.5), a, h * 0.54, rng.randf_range(1.6, 2.8), rng.randf_range(0.6, 1.0), COTE * 2)
		if h > 74.0:
			_feuille(img, Vector2(x + cos(a) * h, COTE - h), a, rng.randf_range(6.0, 8.0), rng.randf_range(4.0, 5.4), 1.0, COTE * 2, true)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Feuille en amande : centre, direction, demi-longueur, demi-largeur (pixels), clarté.
static func _feuille(img: Image, p: Vector2, a: float, l: float, w: float, clair: float, x_min: int = 0, epi: bool = false) -> void:
	var d := Vector2(cos(a), sin(a))
	var m := ceili(l)
	for y in range(maxi(0, int(p.y) - m), mini(COTE, int(p.y) + m + 1)):
		for x in range(maxi(x_min, int(p.x) - m), mini(x_min + COTE, int(p.x) + m + 1)):
			var q := Vector2(x + 0.5, y + 0.5) - p
			var u := q.dot(d) / l
			var bord := w * (1.0 - u * u)
			var t := absf(q.dot(Vector2(-d.y, d.x)))
			if absf(u) < 1.0 and t < bord:
				var g := clair * (1.12 if t < 0.8 else 1.0 - 0.12 * t / w)
				img.set_pixel(x, y, Color(g, g, 0.0 if epi else g, 1.0))
