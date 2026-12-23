class_name Mobilier
extends Node3D
## Mobilier urbain de toute la ville (js/45b) : lampadaires, feux tricolores, panneaux de direction, arbres d'alignement et
## des îlots, bancs, poubelles, abribus, bouches d'incendie. Objets répétés en MultiMesh, détails fixes fusionnés.
##
## Éclairage de nuit : une réserve de lumières (8 à 28 selon la qualité) est posée sur les lampadaires les plus proches de
## la caméra (mise à jour 4 fois par seconde) ; les têtes de lampadaire restent lumineuses partout (émission).

const PAS_LAMPADAIRES := 32.0
const CLES_DIRECTION: Array[String] = ["garage1", "pieces", "concess", "garage2", "garage3", "garage4", "ecole", "banque", "bureau"]
const LUMIERES_PAR_QUALITE: Array[int] = [8, 14, 20, 28]

var _materiaux_feux: Array = [null, null]   ## matériaux des lentilles [est-ouest, nord-sud] (regler_feux)
var _etats_feux: Array[int] = [-1, -1]
var ville: Ville
var lampadaires: Array[Vector3] = []      ## position de la lumière sous chaque tête
var projecteurs: Array[Vector3] = []      ## têtes de mâts hauts (port) : lumières à longue portée, à part
var _lumieres_hautes: Array[OmniLight3D] = []
var materiau_ampoule: StandardMaterial3D
var _lumieres: Array[OmniLight3D] = []
var _nb_lumieres := 20
var _nuit := 0.0
var _minuterie := 0.0
var places: Array[Dictionary] = []         ## où s'asseoir ou attendre : {pos (sol), ry, genre (Habitues.HEURES), assise (hauteur ; 0 : debout)}
var terrasses := TerrassesVille.new()
var _rng := RandomNumberGenerator.new()
var _murs: Node3D
var _fixe: Node3D                          ## détails fixes (fusionnés à la fin)


func _ready() -> void:
	_rng.seed = 515
	_murs = Node3D.new()
	_murs.name = "CollisionsMobilier"
	add_child(_murs)
	_fixe = Node3D.new()
	_fixe.name = "Fixe"
	add_child(_fixe)
	_lampadaires()
	_feux()
	_arbres()
	_bancs_et_abribus()
	terrasses.poser(self)
	_bouches_incendie()
	_panneaux_direction()
	Outils3D.fusionner(_fixe)
	for i in LUMIERES_PAR_QUALITE[3]:
		var l := OmniLight3D.new()
		l.omni_range = 21.0
		l.omni_attenuation = 1.1
		l.light_color = Color(1.0, 0.82, 0.58)
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 20.0
		l.visible = false
		add_child(l)
		_lumieres.append(l)
	for i in 5:
		var l := OmniLight3D.new()
		l.omni_range = 62.0
		l.omni_attenuation = 0.9
		l.light_color = Color(1.0, 0.9, 0.74)
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lumieres_hautes.append(l)


func regler_nuit(n: float) -> void:
	_nuit = n
	materiau_ampoule.emission_energy_multiplier = lerpf(0.15, 6.0, n)


func regler_qualite(q: int) -> void:
	_nb_lumieres = LUMIERES_PAR_QUALITE[clampi(q, 0, 3)]


## Allume les lampadaires les plus proches de la caméra (appelé par Ville à chaque image).
func suivre_camera(cam: Vector3) -> void:
	_minuterie -= get_process_delta_time()
	var allume := _nuit > 0.15
	if not allume:
		for l in _lumieres:
			l.visible = false
		for l in _lumieres_hautes:
			l.visible = false
		return
	if _minuterie > 0.0:
		for l in _lumieres:
			l.light_energy = 6.0 * _nuit
		return
	_minuterie = 0.25
	_allumer_projecteurs(cam)
	var proches: Array = []
	for p in lampadaires:
		var d := Vector2(p.x - cam.x, p.z - cam.z).length_squared()
		if d < 110.0 * 110.0:
			proches.append([d, p])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _lumieres.size():
		var l := _lumieres[i]
		if i < mini(_nb_lumieres, proches.size()):
			l.position = proches[i][1]
			l.visible = true
			l.light_energy = 6.0 * _nuit
		else:
			l.visible = false


func _allumer_projecteurs(cam: Vector3) -> void:
	var proches: Array = []
	for p in projecteurs:
		var d := Vector2(p.x - cam.x, p.z - cam.z).length_squared()
		if d < 240.0 * 240.0:
			proches.append([d, p])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _lumieres_hautes.size():
		var l := _lumieres_hautes[i]
		l.visible = i < proches.size()
		if l.visible:
			l.position = proches[i][1]
			l.light_energy = 14.0 * _nuit


func _pres(v: float, axes: Array[float], marge: float) -> bool:
	for a in axes:
		if absf(v - a) < marge:
			return true
	return false


func _libre(x: float, z: float, r: float) -> bool:
	var c := Rect2(x - r, z - r, 2 * r, 2 * r)
	for e in ville.emprises:
		if c.intersects(e):
			return false
	for b in ville.bateaux:
		if c.intersects(b.grow(0.5)):
			return false
	return true


## Note une place pour les gens de Circulation. `pos` : point au sol (sa hauteur est corrigée), ry : direction du regard.
func ajouter_place(pos: Vector3, ry: float, genre: String, assise: float) -> void:
	places.append({"pos": Vector3(pos.x, Ville.HAUTEUR_TROTTOIR, pos.z), "ry": ry, "genre": genre, "assise": assise})


# ═══════════ Lampadaires (js/45b : lamp) ═══════════

func _lampadaires() -> void:
	var mats: Array = []
	var socles: Array = []
	var bras: Array = []
	var tetes: Array = []
	var points: Array = []   # [pied, direction vers la chaussée]
	for r in Monde.RX:
		for s: float in [-1.0, 1.0]:
			var t := -270.0 + (0.0 if s > 0 else 16.0)
			while t <= 275.0:
				if not _pres(t, Monde.RZ, 15.0):
					points.append([Vector3(r + s * 8.7, Ville.HAUTEUR_TROTTOIR, t), Vector3(-s, 0, 0)])
				t += PAS_LAMPADAIRES
	for r in Monde.RZ:
		for s: float in [-1.0, 1.0]:
			var t := -270.0 + (0.0 if s > 0 else 16.0)
			while t <= 275.0:
				if not _pres(t, Monde.RX, 15.0):
					points.append([Vector3(t, Ville.HAUTEUR_TROTTOIR, r + s * 8.7), Vector3(0, 0, -s)])
				t += PAS_LAMPADAIRES
	for pt: Array in points:
		var p: Vector3 = pt[0]
		var d: Vector3 = pt[1]
		# pas de lampadaire devant une entrée (bien à vendre, porte de garage)
		var gene := false
		for q in Monde.zones():
			var porte: Vector2 = q.porte
			if (q.immo or q.type == "garage") and Vector2(porte.x - p.x, porte.y - p.z).length() < 6.5:
				gene = true
		for b in ville.bateaux:
			if b.grow(1.0).has_point(Vector2(p.x, p.z)):
				gene = true
		if gene:
			continue
		var b := Basis.looking_at(-d, Vector3.UP)
		mats.append(Transform3D(Basis(), p + Vector3(0, 3.1, 0)))
		socles.append(Transform3D(Basis(), p + Vector3(0, 0.25, 0)))
		bras.append(Transform3D(b, p + Vector3(0, 6.15, 0) + d * 0.85))
		tetes.append(Transform3D(b, p + Vector3(0, 6.15, 0) + d * 1.75))
		Outils3D.poteau(_murs, 0.13, 6.2, p + Vector3(0, 3.1, 0))
		lampadaires.append(p + Vector3(0, 5.8, 0) + d * 1.75)
	var mat_poteau := Outils3D.materiau(Color(0.21, 0.24, 0.26), 0.55, 0.6)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 6.2
	cyl.radial_segments = 8
	cyl.rings = 1
	Outils3D.multimesh(self, cyl, mats, mat_poteau, [], 190.0).name = "Mats"
	var socle := BoxMesh.new()
	socle.size = Vector3(0.36, 0.5, 0.36)
	_sans_ombre(Outils3D.multimesh(self, socle, socles, mat_poteau, [], 90.0), "Socles")
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 1.8)
	_sans_ombre(Outils3D.multimesh(self, bm, bras, mat_poteau, [], 140.0), "Bras")
	var tete := BoxMesh.new()
	tete.size = Vector3(0.32, 0.12, 0.95)
	Outils3D.multimesh(self, tete, tetes, Outils3D.materiau(Color(0.3, 0.33, 0.36), 0.5, 0.5), [], 160.0).name = "Lanternes"
	# vasques lumineuses sous les têtes
	var vasque := BoxMesh.new()
	vasque.size = Vector3(0.26, 0.04, 0.78)
	var vasques: Array = []
	for t: Transform3D in tetes:
		vasques.append(Transform3D(t.basis, t.origin + Vector3(0, -0.07, 0)))
	materiau_ampoule = StandardMaterial3D.new()
	materiau_ampoule.albedo_color = Color(1.0, 0.94, 0.8)
	materiau_ampoule.emission_enabled = true
	materiau_ampoule.emission = Color(1.0, 0.84, 0.6)
	materiau_ampoule.emission_energy_multiplier = 0.15
	var mmv := Outils3D.multimesh(self, vasque, vasques, materiau_ampoule, [], 260.0)
	mmv.name = "Vasques"
	mmv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ═══════════ Feux tricolores (décor : le lot circulation les animera) ═══════════

func _feux() -> void:
	var poteaux: Array = []
	var boitiers: Array = []
	var rouges: Array = []
	var verts: Array = []
	for rx in Monde.RX:
		for rz in Monde.RZ:
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var p := Vector3(rx + sx * 9.35, Ville.HAUTEUR_TROTTOIR, rz + sz * 9.35)
					poteaux.append(Transform3D(Basis(), p + Vector3(0, 1.75, 0)))
					Outils3D.poteau(_murs, 0.12, 3.5, p + Vector3(0, 1.75, 0))
					# un boîtier tourné vers la rue nord-sud (vert), un vers la rue est-ouest (rouge)
					for k in 2:
						var vers := Vector3(0, 0, -sz) if k == 0 else Vector3(-sx, 0, 0)
						var b := Basis.looking_at(-vers, Vector3.UP)
						var c := p + Vector3(0, 3.15, 0) + (Vector3(sx * 0.0, 0, 0) if k == 0 else Vector3(0, 0, 0)) + vers * 0.2 + (Vector3(0.3 * -sx, 0, 0) if k == 0 else Vector3(0, 0, 0.3 * -sz))
						boitiers.append(Transform3D(b, c))
						var lentille := Transform3D(b, c + vers * 0.16 + Vector3(0, -0.28 if k == 0 else 0.28, 0))
						if k == 0:
							verts.append(lentille)
						else:
							rouges.append(lentille)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.09
	cyl.height = 3.5
	cyl.radial_segments = 8
	Outils3D.multimesh(self, cyl, poteaux, Outils3D.materiau(Color(0.18, 0.2, 0.22), 0.5, 0.5), [], 160.0).name = "PoteauxFeux"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.98, 0.3)
	_sans_ombre(Outils3D.multimesh(self, bm, boitiers, Outils3D.materiau(Color(0.09, 0.1, 0.11), 0.6), [], 160.0), "BoitiersFeux")
	var lm := CylinderMesh.new()
	lm.top_radius = 0.1
	lm.bottom_radius = 0.1
	lm.height = 0.03
	lm.radial_segments = 12
	var rot := Basis().rotated(Vector3.RIGHT, PI * 0.5)
	# deux groupes de lentilles, chacun avec son matériau : face aux rues nord-sud, face aux rues est-ouest ;
	# la circulation (lot 6) les anime avec regler_feux (vert, orange, rouge)
	var k := 0
	for groupe: Array in [[verts, Color(0.25, 1.0, 0.45)], [rouges, Color(1.0, 0.18, 0.1)]]:
		var l: Array = []
		for t: Transform3D in groupe[0]:
			l.append(Transform3D(t.basis * rot, t.origin))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = groupe[1]
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = groupe[1]
		mat.emission_energy_multiplier = 3.0
		var mm := Outils3D.multimesh(self, lm, l, mat, [], 160.0)
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_materiaux_feux[1 - k] = mat     # k = 0 : face aux rues nord-sud (o = 1) ; k = 1 : est-ouest (o = 0)
		k += 1


## Couleur des feux d'après l'état des rues [est-ouest, nord-sud] (FeuxVille : 0 vert, 1 orange, 2 rouge).
func regler_feux(etats: Array[int]) -> void:
	for o in 2:
		var mat: StandardMaterial3D = _materiaux_feux[o]
		if mat == null or _etats_feux[o] == etats[o]:
			continue
		_etats_feux[o] = etats[o]
		var c: Color = [Color(0.25, 1.0, 0.45), Color(1.0, 0.62, 0.08), Color(1.0, 0.18, 0.1)][etats[o]]
		mat.albedo_color = c
		mat.emission = c


# ═══════════ Arbres (js/45b : tree) : feuillus en trois masses, conifères ═══════════

func _arbres() -> void:
	var troncs: Array = []
	var masses: Array = [[], [], []]   ## trois formes de feuillage : [transformation, couleur]
	var cones: Array = []
	var verts: Array[Color] = [Color("3f7a2a"), Color("4a8a30"), Color("58963a"), Color("2f6a2c"), Color("68a040"), Color("7a9a32"), Color("3a7a40")]
	var places: Array[Vector3] = []
	# arbres d'alignement au bord des trottoirs (à 7,7 m de l'axe)
	for horizontal: bool in [true, false]:
		var axes: Array[float] = Monde.RZ if horizontal else Monde.RX
		for r in axes:
			for sd: float in [-1.0, 1.0]:
				var t := -266.0
				while t <= 270.0:
					var x := t if horizontal else r + sd * 7.7
					var z := r + sd * 7.7 if horizontal else t
					t += _rng.randf() * 10.0 + 21.0
					if _pres(x if horizontal else z, Monde.RX if horizontal else Monde.RZ, 18.0) or _rng.randf() < 0.18:
						continue
					var proche_porte := false
					for q in Monde.zones():
						var porte: Vector2 = q.porte
						if Vector2(porte.x - x, porte.y - z).length() < 8.0:
							proche_porte = true
					if proche_porte or not _libre(x, z, 0.6):
						continue
					places.append(Vector3(x, Ville.HAUTEUR_TROTTOIR, z))
	# arbres des cours et des îlots
	var essais := 0
	var n := 0
	while n < 60 and essais < 1500:
		essais += 1
		var x := _rng.randf() * 520.0 - 260.0
		var z := _rng.randf() * 520.0 - 260.0
		if _pres(x, Monde.RX, 19.0) or _pres(z, Monde.RZ, 19.0) or not _libre(x, z, 4.0):
			continue
		places.append(Vector3(x, 0.0, z))
		n += 1
	for p in places:
		var s := _rng.randf_range(0.8, 1.2)
		var conifere := _rng.randf() < 0.18 and p.y < 0.01
		troncs.append(Transform3D(Basis().scaled(Vector3(s, s, s)), p + Vector3(0, 1.3 * s, 0)))
		Outils3D.poteau(_murs, 0.25, 2.6, p + Vector3(0, 1.3, 0))
		if conifere:
			for i in 3:
				var r := (2.0 - i * 0.55) * s
				cones.append(Transform3D(Basis().scaled(Vector3(r, s, r)), p + Vector3(0, (2.6 + i * 1.45) * s, 0)))
			continue
		var vert := verts[_rng.randi() % verts.size()]
		# silhouettes : large (masses étalées), haute et étroite (peuplier), ronde ; 5 à 7 masses de tailles variées
		var genre := _rng.randi() % 3
		var nb := _rng.randi_range(5, 7)
		var etire := 1.0 if genre != 1 else 1.9
		var etale := 1.25 if genre == 0 else (0.6 if genre == 1 else 1.0)
		for i in nb:
			var a := TAU * i / nb + _rng.randf() * 0.8
			var rd := (0.0 if i == 0 else _rng.randf_range(0.6, 1.3)) * s * etale
			var r := (_rng.randf_range(1.2, 1.6) if i == 0 else _rng.randf_range(0.75, 1.2)) * s * (0.75 if genre == 1 else 1.0)
			var h := (3.5 + (0.0 if i == 0 else _rng.randf_range(-0.6, 1.0)) * etire) * s + (0.8 * s if genre == 1 else 0.0)
			var b := Basis().rotated(Vector3.UP, _rng.randf() * TAU).rotated(Vector3.RIGHT, _rng.randf() * 0.5).scaled(Vector3(r, r * 0.85 * etire, r))
			masses[_rng.randi() % masses.size()].append([Transform3D(b, p + Vector3(cos(a) * rd, h, sin(a) * rd)), vert.lerp(verts[_rng.randi() % verts.size()], 0.35) * _rng.randf_range(0.82, 1.08)])
	var tronc := CylinderMesh.new()
	tronc.top_radius = 0.15
	tronc.bottom_radius = 0.24
	tronc.height = 2.6
	tronc.radial_segments = 7
	tronc.rings = 1
	Outils3D.multimesh(self, tronc, troncs, Outils3D.materiau(Color(0.33, 0.24, 0.16), 0.95), [], 180.0).name = "Troncs"
	var mf := StandardMaterial3D.new()
	mf.vertex_color_use_as_albedo = true
	mf.vertex_color_is_srgb = true
	mf.roughness = 0.95
	for k in masses.size():
		var t: Array = []
		var c: Array = []
		for m: Array in masses[k]:
			t.append(m[0])
			c.append(m[1])
		Outils3D.multimesh(self, maillage_feuillage(31 + k * 17), t, mf, c, 240.0).name = "Feuillages%d" % k
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 1.0
	cone.height = 2.3
	cone.radial_segments = 8
	Outils3D.multimesh(self, cone, cones, Outils3D.materiau(Color(0.17, 0.4, 0.2), 0.95), [], 240.0).name = "Coniferes"


## Masse de feuillage découpée : icosphère subdivisée, sommets déplacés au hasard, facettes à plat, plus sombre dessous
## (ombre propre). Le rayon moyen vaut 1 (mis à l'échelle par instance).
static func maillage_feuillage(graine: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine
	var t := (1.0 + sqrt(5.0)) * 0.5
	var pts: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	# une subdivision (80 facettes)
	var milieux := {}
	var milieu := func(a: int, b: int) -> int:
		var cle := Vector2i(mini(a, b), maxi(a, b))
		if not milieux.has(cle):
			pts.append(((pts[a] + pts[b]) * 0.5))
			milieux[cle] = pts.size() - 1
		return milieux[cle]
	var fines: Array = []
	for f: Array in faces:
		var ab: int = milieu.call(f[0], f[1])
		var bc: int = milieu.call(f[1], f[2])
		var ca: int = milieu.call(f[2], f[0])
		fines.append_array([[f[0], ab, ca], [f[1], bc, ab], [f[2], ca, bc], [ab, bc, ca]])
	for i in pts.size():
		pts[i] = pts[i].normalized() * rng.randf_range(0.78, 1.12)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in fines:
		var a: Vector3 = pts[f[0]]
		var b: Vector3 = pts[f[1]]
		var c: Vector3 = pts[f[2]]
		var n := (c - a).cross(b - a).normalized()
		if n.dot(a + b + c) < 0.0:
			n = -n
			var tmp := b
			b = c
			c = tmp
		var y := (a.y + b.y + c.y) / 3.0
		var teinte := lerpf(0.55, 1.08, clampf(y * 0.5 + 0.5, 0.0, 1.0)) * rng.randf_range(0.9, 1.05)
		for p: Vector3 in [a, b, c]:   # face avant : produit vectoriel opposé à la normale (sens horaire)
			st.set_color(Color(teinte, teinte, teinte))
			st.set_normal(n)
			st.add_vertex(p)
	return st.commit()


# ═══════════ Bancs, poubelles, abribus (js/45b) ═══════════

func _bancs_et_abribus() -> void:
	var bancs := [[-52, -8.3, 0.0], [-52, 8.4, PI], [40, -8.3, 0.0], [40, 8.4, PI], [100, 8.4, PI], [-8, -8.3, 0.0], [-120, -8.3, 0.0], [8, 8.4, PI],
		[-100, 141.7, 0.0], [60, 158.3, PI], [-60, -141.7, 0.0], [100, -158.3, PI], [-141.7, -60, PI * 0.5], [141.7, 70, -PI * 0.5], [8.3, -80, -PI * 0.5], [-8.3, 90, PI * 0.5],
		[-104, 8.4, PI], [-30, -8.3, 0.0], [62, 8.4, PI], [76, -8.3, 0.0], [130, -8.3, 0.0], [-60, 141.7, 0.0], [20, 141.7, 0.0], [110, 158.3, PI], [-110, -158.3, PI], [30, -141.7, 0.0],
		[8.3, 45, -PI * 0.5], [-8.3, -45, PI * 0.5], [8.3, 105, -PI * 0.5], [-8.3, -110, PI * 0.5], [141.7, -50, -PI * 0.5], [-141.7, 60, PI * 0.5]]
	var bois := Outils3D.materiau(Color(0.48, 0.31, 0.19), 0.7)
	var fonte := Outils3D.materiau(Color(0.17, 0.19, 0.21), 0.5, 0.6)
	var vert_fonce := Outils3D.materiau(Color(0.18, 0.35, 0.23), 0.6, 0.3)
	for b: Array in bancs:
		var p := Vector3(float(b[0]), Ville.HAUTEUR_TROTTOIR, float(b[1]))
		if not _libre(p.x, p.z, 0.9):
			continue
		var n := Node3D.new()
		n.position = p
		n.rotation.y = float(b[2])
		_fixe.add_child(n)
		for dz: float in [-0.1, 0.12]:
			Outils3D.boite(n, Vector3(1.7, 0.06, 0.2), Vector3(0, 0.46, dz), bois)
		for y: float in [0.82, 0.7]:
			Outils3D.boite(n, Vector3(1.7, 0.07, 0.05), Vector3(0, y, -0.22), bois)
		for s: float in [-1.0, 1.0]:
			Outils3D.boite(n, Vector3(0.07, 0.46, 0.5), Vector3(s * 0.78, 0.23, 0), fonte)
			Outils3D.boite(n, Vector3(0.07, 0.5, 0.05), Vector3(s * 0.78, 0.65, -0.22), fonte)
		for s: float in [-0.42, 0.42]:
			ajouter_place(n.transform * Vector3(s, 0, 0.0), n.rotation.y, "banc", 0.49)
		# poubelle à côté, sur le trottoir
		var cote := n.transform.basis.x * 2.2
		var pb := p + cote
		Outils3D.cylindre(_fixe, 0.25, 0.85, pb + Vector3(0, 0.43, 0), vert_fonce, 10)
		Outils3D.cylindre(_fixe, 0.28, 0.07, pb + Vector3(0, 0.88, 0), fonte, 10)
		Outils3D.poteau(_murs, 0.28, 0.9, pb + Vector3(0, 0.45, 0))
	# abribus : toit, vitres, banc, affiche
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(0.8, 0.9, 0.95, 0.22)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.05
	verre.metallic = 0.2
	for a: Array in [[-50, -9.1, 0.0], [38, 9.2, PI], [-9.2, 70, PI * 0.5], [9.2, -90, -PI * 0.5], [100, -9.1, 0.0]]:
		var p := Vector3(float(a[0]), Ville.HAUTEUR_TROTTOIR, float(a[1]))
		if not _libre(p.x, p.z, 1.6):
			continue
		var n := Node3D.new()
		n.position = p
		n.rotation.y = float(a[2])
		_fixe.add_child(n)
		for s: float in [-1.0, 1.0]:
			Outils3D.boite(n, Vector3(0.1, 2.6, 0.1), Vector3(s * 1.6, 1.3, -0.5), fonte)
			Outils3D.boite(n, Vector3(0.04, 2.3, 1.0), Vector3(s * 1.6, 1.3, 0), verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Outils3D.boite(n, Vector3(3.6, 0.12, 1.6), Vector3(0, 2.66, 0), fonte)
		Outils3D.boite(n, Vector3(3.2, 2.3, 0.04), Vector3(0, 1.3, -0.55), verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Outils3D.boite(n, Vector3(1.5, 0.06, 0.4), Vector3(-0.4, 0.46, -0.3), Outils3D.materiau(Color(0.42, 0.43, 0.46), 0.5, 0.4))
		Outils3D.boite(n, Vector3(1.0, 1.5, 0.03), Vector3(1.05, 1.3, -0.5), Outils3D.materiau(Color(0.95, 0.93, 0.85), 0.6, 0.0, 0.25))
		Outils3D.boite(n, Vector3(1.0, 0.25, 0.035), Vector3(1.05, 1.9, -0.5), Outils3D.materiau(Color(0.75, 0.16, 0.1), 0.6, 0.0, 0.25))
		var t := Enseigne.texte(n, "VENTE PRIVÉE\n−50 %", Color(0.15, 0.15, 0.15), 0.12, 0.9, 40.0)
		t.position = Vector3(1.05, 1.35, -0.47)
		for s: float in [-0.78, -0.12]:
			ajouter_place(n.transform * Vector3(s, 0, -0.28), n.rotation.y, "abribus", 0.49)
		for q: Array in [[0.75, 0.15, 0.4], [1.95, 0.35, -0.7], [-1.95, 0.3, 0.5]]:
			ajouter_place(n.transform * Vector3(q[0], 0, q[1]), n.rotation.y + float(q[2]), "abribus", 0.0)
		var mur := Outils3D.mur(_murs, Vector3(3.6, 2.6, 0.3), Vector3(0, 1.3, -0.5))
		mur.reparent(n, false)


# ═══════════ Bouches d'incendie ═══════════

func _bouches_incendie() -> void:
	var rouge := Outils3D.materiau(Color(0.76, 0.16, 0.11), 0.5, 0.2)
	for i in 14:
		var rx: float = Monde.RX[i % 3]
		var rz: float = Monde.RZ[(i * 2 + 1) % 3]
		var sx := -1.0 if _rng.randf() < 0.5 else 1.0
		var sz := -1.0 if _rng.randf() < 0.5 else 1.0
		var p := Vector3(rx + sx * 9.6, Ville.HAUTEUR_TROTTOIR, rz + sz * (12.0 + _rng.randf() * 6.0))
		if not _libre(p.x, p.z, 0.3):
			continue
		Outils3D.cylindre(_fixe, 0.12, 0.7, p + Vector3(0, 0.35, 0), rouge, 8)
		Outils3D.cylindre(_fixe, 0.14, 0.1, p + Vector3(0, 0.72, 0), rouge, 8)
		Outils3D.boite(_fixe, Vector3(0.3, 0.08, 0.08), p + Vector3(0, 0.5, 0), rouge)


# ═══════════ Panneaux de direction (js/45b : un par approche de carrefour, vers les lieux clés) ═══════════

func _panneaux_direction() -> void:
	var bleu := Outils3D.materiau(Color(0.09, 0.33, 0.61), 0.5)
	var blanc := Outils3D.materiau(Color(0.95, 0.95, 0.95), 0.5)
	var gris := Outils3D.materiau(Color(0.42, 0.44, 0.46), 0.5, 0.5)
	for ix in Monde.RX.size():
		for iz in Monde.RZ.size():
			var rx: float = Monde.RX[ix]
			var rz: float = Monde.RZ[iz]
			for dir: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
				var droite := Vector2(-dir.y, dir.x)
				var elements: Array = []
				for id in CLES_DIRECTION:
					var q := Monde.zone(id)
					var porte: Vector2 = q.porte
					var rel := porte - Vector2(rx, rz)
					var f := rel.dot(dir)
					var sd := rel.dot(droite)
					var dist := rel.length()
					if dist < 28.0 or (f < -15.0 and -f > absf(sd)):
						continue
					var genre := ("d" if sd > 0 else "g") if absf(sd) > absf(f) else "t"
					elements.append([dist, q.court, genre])
				if elements.is_empty():
					continue
				elements.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
				var pos := Vector2(rx, rz) - dir * 21.0 + droite * 9.9
				if not _libre(pos.x, pos.y, 1.2):
					continue
				var n := Node3D.new()
				n.position = Vector3(pos.x, Ville.HAUTEUR_TROTTOIR, pos.y)
				n.rotation.y = atan2(-dir.x, -dir.y)
				_fixe.add_child(n)
				Outils3D.cylindre(n, 0.05, 3.1, Vector3(0, 1.55, 0), gris, 6)
				Outils3D.boite(n, Vector3(2.18, 0.86, 0.03), Vector3(0, 2.55, -0.02), gris)
				Outils3D.boite(n, Vector3(2.1, 0.79, 0.02), Vector3(0, 2.55, 0.005), bleu)
				Outils3D.boite(n, Vector3(1.96, 0.012, 0.01), Vector3(0, 2.83, 0.018), blanc)
				Outils3D.poteau(_murs, 0.15, 3.1, n.position + Vector3(0, 1.55, 0))
				var rue: String = Monde.RUES.ew[iz] if dir.x != 0.0 else Monde.RUES.ns[ix]
				var t_rue := Enseigne.texte(n, rue.to_upper(), Color(0.74, 0.85, 0.96), 0.055, 1.9, 60.0)
				t_rue.position = Vector3(-0.98, 2.9, 0.02)
				t_rue.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				for k in mini(3, elements.size()):
					var el: Array = elements[k]
					var y := 2.71 - k * 0.2
					_fleche(n, Vector3(-0.88, y, 0.018), el[2], blanc)
					var nom := Enseigne.texte(n, el[1], Color.WHITE, 0.085, 1.15, 60.0)
					nom.position = Vector3(-0.72, y, 0.02)
					nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
					var d := Enseigne.texte(n, "%d m" % int(roundf(float(el[0]) / 10.0) * 10.0), Color(0.81, 0.89, 0.98), 0.065, 0.5, 60.0)
					d.position = Vector3(0.98, y, 0.02)
					d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Petite flèche blanche (tige et pointe) : « t » tout droit, « g » à gauche, « d » à droite.
func _fleche(parent: Node3D, pos: Vector3, genre: String, mat: Material) -> void:
	var f := Node3D.new()
	f.position = pos
	f.rotation.z = 0.0 if genre == "t" else (PI * 0.5 if genre == "g" else -PI * 0.5)
	parent.add_child(f)
	Outils3D.boite(f, Vector3(0.025, 0.09, 0.006), Vector3(0, -0.02, 0), mat)
	for s: float in [-1.0, 1.0]:
		var p := Outils3D.boite(f, Vector3(0.022, 0.07, 0.006), Vector3(s * 0.018, 0.035, 0), mat)
		p.rotation.z = s * 0.75


## Détail trop fin pour que son ombre se voie : une passe d'ombre de moins par découpe.
static func _sans_ombre(m: MultiMeshInstance3D, nom: String) -> void:
	m.name = nom
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
