class_name Ville
extends Node3D
## Le morceau de ville autour du Garage du Coin : rue principale (le long de X), carrefour, rue transversale (le long de Z),
## trottoirs, immeubles, arbres, lampadaires et quelques voitures garées.
##
## Optimisation :
##  · le sol entier est un seul plan avec un shader (chaussée, marquages, passages piétons, cour du garage) ;
##  · tous les immeubles forment UN maillage (un appel de rendu) ; les fenêtres sont dessinées par le shader de façade ;
##  · arbres, lampadaires et bordures sont des MultiMesh, avec une distance de visibilité ;
##  · les lumières des lampadaires ne s'allument que la nuit, sans ombres, et s'effacent avec la distance.

const DEMI_CHAUSSEE := 6.0        ## deux voies de 3,5 m et deux bandes de stationnement de 2,5 m
const BORD_TROTTOIR := 9.5         ## les trottoirs vont de 6 à 9,5 m de l'axe
const HAUTEUR_TROTTOIR := 0.12
const LONGUEUR_X := 160.0
const LONGUEUR_Z := 120.0
## Emprise du Garage du Coin (côté nord de la rue principale) : x0, z0, x1, z1.
const GARAGE := Rect2(22.0, -33.5, 24.0, 18.0)
## Cour du garage (entre le trottoir et la porte).
const COUR := Rect2(22.0, -15.5, 24.0, 6.0)

var materiau_facade: ShaderMaterial
var materiau_sol: ShaderMaterial
var materiau_ampoule: StandardMaterial3D
var lumieres: Array[OmniLight3D] = []
## Voies de circulation : axe de la voie de droite à ±1,9 m ; voitures garées à ±4,8 m.
const VOIE := 1.9
const STATIONNEMENT := 4.8
## Rectangles des trottoirs (Rect2 en x/z) : servent à hauteur_sol().
var trottoirs: Array[Rect2] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1977   # la ville est toujours la même
	_construire_sol()
	_construire_trottoirs()
	_construire_immeubles()
	_construire_arbres()
	_construire_lampadaires()
	_construire_mobilier()
	_construire_limites()


## Hauteur du sol (m) au point (x, z) : trottoirs surélevés, chaussée à 0.
func hauteur_sol(x: float, z: float) -> float:
	for r in trottoirs:
		if r.has_point(Vector2(x, z)):
			return HAUTEUR_TROTTOIR
	return 0.0


## 0 = jour, 1 = nuit : fenêtres et lampadaires.
func regler_nuit(n: float) -> void:
	materiau_facade.set_shader_parameter("nuit", n)
	materiau_ampoule.emission_energy_multiplier = lerpf(0.2, 6.0, n)
	var allume := n > 0.15
	for l in lumieres:
		l.visible = allume
		l.light_energy = 4.5 * n


func regler_qualite(q: int) -> void:
	# en basse qualité, seule une lumière de lampadaire sur deux est réelle (les ampoules restent lumineuses)
	for i in lumieres.size():
		lumieres[i].set_meta("active", q >= 1 or i % 2 == 0)
		if not lumieres[i].get_meta("active"):
			lumieres[i].visible = false


# ═══════════ Sol ═══════════

func _construire_sol() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	var pm := PlaneMesh.new()
	pm.size = Vector2(LONGUEUR_X * 2.0 + 80.0, LONGUEUR_Z * 2.0 + 80.0)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	mi.mesh = pm
	materiau_sol = ShaderMaterial.new()
	materiau_sol.shader = preload("res://scripts/monde/sol.gdshader")
	materiau_sol.set_shader_parameter("demi_chaussee", DEMI_CHAUSSEE)
	materiau_sol.set_shader_parameter("longueur_x", LONGUEUR_X)
	materiau_sol.set_shader_parameter("longueur_z", LONGUEUR_Z)
	materiau_sol.set_shader_parameter("cour_garage", Vector4(COUR.position.x, COUR.position.y, COUR.end.x, COUR.end.y))
	mi.material_override = materiau_sol
	add_child(mi)
	# le sol porte le joueur à pied (collision plane, couche des murs pour que rien ne passe dessous)
	var corps := StaticBody3D.new()
	corps.collision_layer = Outils3D.COUCHE_MURS
	var forme := CollisionShape3D.new()
	forme.shape = WorldBoundaryShape3D.new()
	corps.add_child(forme)
	corps.position.y = -0.05
	add_child(corps)


# ═══════════ Trottoirs (un maillage) et bordures ═══════════

func _construire_trottoirs() -> void:
	var a := DEMI_CHAUSSEE
	var b := BORD_TROTTOIR
	# rue principale : 4 bandes, coupées au carrefour ; devant le garage, bateau (bordure abaissée) pour entrer
	for signe: float in [-1.0, 1.0]:
		var z0: float = minf(signe * a, signe * b)
		trottoirs.append(Rect2(-LONGUEUR_X, z0, LONGUEUR_X - a, b - a))
		trottoirs.append(Rect2(a, z0, LONGUEUR_X - a, b - a))
	# rue transversale
	for signe: float in [-1.0, 1.0]:
		var x0: float = minf(signe * a, signe * b)
		trottoirs.append(Rect2(x0, -LONGUEUR_Z, b - a, LONGUEUR_Z - b))
		trottoirs.append(Rect2(x0, b, b - a, LONGUEUR_Z - b))
	# le bateau devant le garage : on retire le trottoir nord sur la largeur de la porte
	var bateau := Rect2(COUR.position.x, -b, COUR.size.x, b - a)
	var decoupes: Array[Rect2] = []
	for r in trottoirs:
		if r.intersects(bateau):
			# on coupe la bande en deux morceaux de part et d'autre du bateau
			if r.position.x < bateau.position.x:
				decoupes.append(Rect2(r.position.x, r.position.y, bateau.position.x - r.position.x, r.size.y))
			if r.end.x > bateau.end.x:
				decoupes.append(Rect2(bateau.end.x, r.position.y, r.end.x - bateau.end.x, r.size.y))
		else:
			decoupes.append(r)
	trottoirs = decoupes
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in trottoirs:
		Outils3D.st_boite(st, Vector3(r.get_center().x, HAUTEUR_TROTTOIR * 0.5, r.get_center().y), Vector3(r.size.x, HAUTEUR_TROTTOIR, r.size.y))
	var mi := MeshInstance3D.new()
	mi.name = "Trottoirs"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.6, 0.57)
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.albedo_texture = _texture_dalles()
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mi.material_override = m
	add_child(mi)


## Petite texture de dalles 2 × 2 générée en code (joints sombres).
func _texture_dalles() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			var joint := x % 32 < 1 or y % 32 < 1
			var v := 0.78 + _rng.randf() * 0.08
			if joint:
				v = 0.55
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ═══════════ Immeubles : un seul maillage ═══════════

const COULEURS_ENDUIT := [
	Color(0.86, 0.80, 0.68), Color(0.80, 0.70, 0.58), Color(0.90, 0.86, 0.78), Color(0.72, 0.62, 0.52),
	Color(0.84, 0.76, 0.70), Color(0.68, 0.70, 0.66), Color(0.88, 0.78, 0.60), Color(0.76, 0.66, 0.66),
]


func _construire_immeubles() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var murs := Node3D.new()
	murs.name = "CollisionsImmeubles"
	add_child(murs)
	# rangées le long de la rue principale (nord et sud)
	for signe: float in [-1.0, 1.0]:
		for cote_x: float in [-1.0, 1.0]:
			var x := BORD_TROTTOIR + 4.0
			while x < LONGUEUR_X - 6.0:
				var largeur := _rng.randf_range(10.0, 18.0)
				var x0: float = x if cote_x > 0 else -x - largeur
				var x1 := x0 + largeur
				var libre := true
				if signe < 0 and x1 > GARAGE.position.x - 2.0 and x0 < GARAGE.end.x + 2.0:
					libre = false   # emplacement du Garage du Coin
				if libre and _rng.randf() > 0.12:   # quelques trous (cours, passages)
					var profondeur := _rng.randf_range(12.0, 16.0)
					var z0: float = BORD_TROTTOIR if signe > 0 else -BORD_TROTTOIR - profondeur
					_immeuble(st, murs, x0 + 0.3, x1 - 0.3, z0, z0 + profondeur)
				x += largeur
	# rangées le long de la rue transversale (au-delà des immeubles d'angle)
	for signe: float in [-1.0, 1.0]:
		for cote_z: float in [-1.0, 1.0]:
			var z := BORD_TROTTOIR + 20.0
			while z < LONGUEUR_Z - 6.0:
				var largeur := _rng.randf_range(10.0, 18.0)
				var z0: float = z if cote_z > 0 else -z - largeur
				if _rng.randf() > 0.12:
					var profondeur := _rng.randf_range(12.0, 16.0)
					var x0: float = BORD_TROTTOIR if signe > 0 else -BORD_TROTTOIR - profondeur
					_immeuble(st, murs, x0, x0 + profondeur, z0 + 0.3, z0 + largeur - 0.3)
				z += largeur
	# immeubles d'angle au carrefour (comblent les coins)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var xa: float = sx * BORD_TROTTOIR
			var za: float = sz * BORD_TROTTOIR
			_immeuble(st, murs, minf(xa, xa + sx * 4.0), maxf(xa, xa + sx * 4.0), minf(za, za + sz * 19.7), maxf(za, za + sz * 19.7))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "Immeubles"
	mi.mesh = st.commit()
	materiau_facade = ShaderMaterial.new()
	materiau_facade.shader = preload("res://scripts/monde/facade.gdshader")
	mi.material_override = materiau_facade
	add_child(mi)


func _immeuble(st: SurfaceTool, murs: Node3D, x0: float, x1: float, z0: float, z1: float) -> void:
	var etages := _rng.randi_range(2, 6)
	var hauteur := 3.4 + etages * 3.0 + 0.6
	var c: Color = COULEURS_ENDUIT[_rng.randi() % COULEURS_ENDUIT.size()]
	c.a = hauteur / 100.0
	var centre := Vector3((x0 + x1) * 0.5, hauteur * 0.5, (z0 + z1) * 0.5)
	var taille := Vector3(x1 - x0, hauteur, z1 - z0)
	Outils3D.st_boite(st, centre, taille, c)
	Outils3D.mur(murs, taille, centre)


# ═══════════ Arbres (MultiMesh : troncs, feuillages) ═══════════

func _construire_arbres() -> void:
	var troncs: Array = []
	var feuillages: Array = []
	var couleurs: Array = []
	var murs := Node3D.new()
	murs.name = "CollisionsArbres"
	add_child(murs)
	var positions: Array[Vector3] = []
	for signe: float in [-1.0, 1.0]:
		var x := -LONGUEUR_X + 10.0
		while x < LONGUEUR_X - 5.0:
			var z: float = signe * (BORD_TROTTOIR - 1.2)
			var devant_garage: bool = signe < 0 and x > COUR.position.x - 2.0 and x < COUR.end.x + 2.0
			if absf(x) > BORD_TROTTOIR + 9.0 and not devant_garage:
				positions.append(Vector3(x, HAUTEUR_TROTTOIR, z))
			x += 16.0
	for signe: float in [-1.0, 1.0]:
		var z := -LONGUEUR_Z + 10.0
		while z < LONGUEUR_Z - 5.0:
			if absf(z) > BORD_TROTTOIR + 9.0:
				positions.append(Vector3(signe * (BORD_TROTTOIR - 1.2), HAUTEUR_TROTTOIR, z))
			z += 16.0
	for p in positions:
		var echelle := _rng.randf_range(0.85, 1.2)
		var b := Basis().rotated(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * echelle)
		troncs.append(Transform3D(b, p + Vector3(0, 1.6 * echelle, 0)))
		feuillages.append(Transform3D(b.scaled(Vector3(1.0, _rng.randf_range(0.85, 1.1), 1.0)), p + Vector3(0, 4.3 * echelle, 0)))
		couleurs.append(Color(0.13, 0.26, 0.09).lerp(Color(0.22, 0.33, 0.1), _rng.randf()))
		Outils3D.poteau(murs, 0.25, 3.0, p + Vector3(0, 1.5, 0))
	var tronc := CylinderMesh.new()
	tronc.top_radius = 0.13
	tronc.bottom_radius = 0.2
	tronc.height = 3.2
	tronc.radial_segments = 8
	tronc.rings = 1
	Outils3D.multimesh(self, tronc, troncs, Outils3D.materiau(Color(0.33, 0.25, 0.18), 0.95), [], 160.0).name = "Troncs"
	var feuille := SphereMesh.new()
	feuille.radius = 2.2
	feuille.height = 3.8
	feuille.radial_segments = 10
	feuille.rings = 6
	var mf := StandardMaterial3D.new()
	mf.vertex_color_use_as_albedo = true
	mf.roughness = 0.95
	var mmi := Outils3D.multimesh(self, feuille, feuillages, mf, couleurs, 200.0)
	mmi.name = "Feuillages"


# ═══════════ Lampadaires (MultiMesh) + lumières de nuit ═══════════

func _construire_lampadaires() -> void:
	var mats: Array = []
	var bras: Array = []
	var tetes: Array = []
	var murs := Node3D.new()
	murs.name = "CollisionsLampadaires"
	add_child(murs)
	var points: Array = []   # [position du pied, direction vers la chaussée]
	var x := -LONGUEUR_X + 18.0
	var alterne := 1.0
	while x < LONGUEUR_X - 5.0:
		if absf(x) > BORD_TROTTOIR + 4.0:
			points.append([Vector3(x, HAUTEUR_TROTTOIR, alterne * (DEMI_CHAUSSEE + 0.6)), Vector3(0, 0, -alterne)])
		alterne = -alterne
		x += 22.0
	var z := -LONGUEUR_Z + 18.0
	while z < LONGUEUR_Z - 5.0:
		if absf(z) > BORD_TROTTOIR + 4.0:
			points.append([Vector3(alterne * (DEMI_CHAUSSEE + 0.6), HAUTEUR_TROTTOIR, z), Vector3(-alterne, 0, 0)])
		alterne = -alterne
		z += 22.0
	for pt in points:
		var p: Vector3 = pt[0]
		var d: Vector3 = pt[1]
		var b := Basis.looking_at(-d, Vector3.UP) if d.length() > 0.5 else Basis()
		mats.append(Transform3D(Basis(), p + Vector3(0, 3.5, 0)))
		bras.append(Transform3D(b, p + Vector3(0, 6.9, 0) + d * 0.6))
		tetes.append(Transform3D(b, p + Vector3(0, 6.8, 0) + d * 1.25))
		Outils3D.poteau(murs, 0.12, 7.0, p + Vector3(0, 3.5, 0))
		var l := OmniLight3D.new()
		l.position = p + Vector3(0, 6.4, 0) + d * 1.25
		l.omni_range = 16.0
		l.omni_attenuation = 1.0
		l.light_color = Color(1.0, 0.82, 0.58)
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 25.0
		l.visible = false
		l.set_meta("active", true)
		add_child(l)
		lumieres.append(l)
	var mat_poteau := Outils3D.materiau(Color(0.22, 0.24, 0.26), 0.6, 0.5)
	var mat_cyl := CylinderMesh.new()
	mat_cyl.top_radius = 0.07
	mat_cyl.bottom_radius = 0.11
	mat_cyl.height = 7.0
	mat_cyl.radial_segments = 8
	mat_cyl.rings = 1
	Outils3D.multimesh(self, mat_cyl, mats, mat_poteau, [], 180.0).name = "Mats"
	var bras_m := BoxMesh.new()
	bras_m.size = Vector3(0.06, 0.06, 1.3)
	Outils3D.multimesh(self, bras_m, bras, mat_poteau, [], 120.0).name = "Bras"
	var tete := BoxMesh.new()
	tete.size = Vector3(0.36, 0.14, 0.6)
	materiau_ampoule = StandardMaterial3D.new()
	materiau_ampoule.albedo_color = Color(1.0, 0.92, 0.75)
	materiau_ampoule.emission_enabled = true
	materiau_ampoule.emission = Color(1.0, 0.84, 0.6)
	materiau_ampoule.emission_energy_multiplier = 0.2
	Outils3D.multimesh(self, tete, tetes, materiau_ampoule, [], 220.0).name = "Lanternes"


# ═══════════ Mobilier : bordures de chaussée, potelets, panneaux, voitures garées ═══════════

func _construire_mobilier() -> void:
	# potelets le long du bateau du garage (empêchent de se garer sur le trottoir)
	var potelets: Array = []
	for i in 3:
		for x0: float in [COUR.position.x - 0.6 - i * 1.4, COUR.end.x + 0.6 + i * 1.4]:
			potelets.append(Transform3D(Basis(), Vector3(x0, HAUTEUR_TROTTOIR + 0.45, -DEMI_CHAUSSEE - 0.5)))
	var pm := CylinderMesh.new()
	pm.top_radius = 0.06
	pm.bottom_radius = 0.07
	pm.height = 0.9
	pm.radial_segments = 8
	Outils3D.multimesh(self, pm, potelets, Outils3D.materiau(Color(0.25, 0.27, 0.3), 0.5, 0.6), [], 90.0).name = "Potelets"
	var murs := Node3D.new()
	murs.name = "CollisionsMobilier"
	add_child(murs)
	for t: Transform3D in potelets:
		Outils3D.poteau(murs, 0.08, 1.0, t.origin)
	# feux tricolores au carrefour (décor)
	for sx: float in [-1.0, 1.0]:
		var p := Vector3(sx * (DEMI_CHAUSSEE + 0.5), HAUTEUR_TROTTOIR, sx * (DEMI_CHAUSSEE + 0.5))
		Outils3D.cylindre(self, 0.07, 3.2, p + Vector3(0, 1.6, 0), Outils3D.materiau(Color(0.2, 0.22, 0.24), 0.6, 0.4), 8)
		var boitier := Outils3D.boite(self, Vector3(0.32, 0.9, 0.28), p + Vector3(0, 3.4, 0), Outils3D.materiau(Color(0.12, 0.13, 0.12), 0.7))
		boitier.rotation.y = 0.0 if sx > 0 else PI
		for i in 3:
			var couleur: Color = [Color(0.9, 0.15, 0.1), Color(0.95, 0.65, 0.1), Color(0.2, 0.85, 0.3)][i]
			Outils3D.boite(boitier, Vector3(0.18, 0.18, 0.04), Vector3(0, 0.28 - i * 0.28, 0.15), Outils3D.materiau(couleur, 0.4, 0.0, 1.5 if i == 2 else 0.15))
		Outils3D.poteau(murs, 0.1, 3.2, p + Vector3(0, 1.6, 0))


# ═══════════ Limites invisibles (on ne sort pas du quartier) ═══════════

func _construire_limites() -> void:
	var murs := Node3D.new()
	murs.name = "Limites"
	add_child(murs)
	Outils3D.mur(murs, Vector3(1, 6, 20), Vector3(LONGUEUR_X + 0.5, 3, 0))
	Outils3D.mur(murs, Vector3(1, 6, 20), Vector3(-LONGUEUR_X - 0.5, 3, 0))
	Outils3D.mur(murs, Vector3(20, 6, 1), Vector3(0, 3, LONGUEUR_Z + 0.5))
	Outils3D.mur(murs, Vector3(20, 6, 1), Vector3(0, 3, -LONGUEUR_Z - 0.5))
