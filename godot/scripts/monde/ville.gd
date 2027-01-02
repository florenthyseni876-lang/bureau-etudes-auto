class_name Ville
extends Node3D
## La ville complète de la version web (js/40 : carte ; js/45b : rues, trottoirs, bâtiments, parvis ; js/45c : garages) :
## trois rues nord-sud et trois rues est-ouest de 14 m, trottoirs, toutes les zones de `Monde` (garages, magasin de pièces,
## concession, studio, école, banque, centre technique, logements, usines, terrain) et des immeubles sur toutes les façades.
##
## API : hauteur_sol(x, z) (trottoirs et parvis en relief, chaussée et entrées des garages à 0), regler_nuit(n),
## regler_qualite(q), garages (id de zone → Garage ; le Garage du Coin est ajouté par jeu.gd et s'inscrit lui-même).
##
## Optimisation :
##  · le sol entier est un seul plan avec un shader (chaussées, marquages, passages piétons, pelouses, dalles) ;
##  · les façades d'un quartier (case de 150 m) forment UN maillage, les toits à deux pans un autre ; fenêtres, vitrines,
##    briques et pierres sont dessinées par le shader de façade ;
##  · arbres, lampadaires, feux et bornes sont des MultiMesh avec une distance de visibilité ;
##  · seules les lumières des lampadaires les plus proches de la caméra sont allumées la nuit (sans ombres) ;
##  · l'intérieur des garages n'est dessiné qu'à proximité (Garage : distance de visibilité, lumières coupées au loin).

const DEMI_CHAUSSEE := Monde.DEMI_CHAUSSEE      ## 7 m : chaussée de 14 m
const BORD_TROTTOIR := Monde.BORD_TROTTOIR      ## trottoirs de 7 à 10 m de l'axe
const HAUTEUR_TROTTOIR := 0.12
## Voies : axe de la voie de droite à ±1,9 m (on roule à droite) ; voitures garées à ±5,4 m (js/45b : 5,55).
const VOIE := 1.9
const STATIONNEMENT := 5.4
## Cour du Garage du Coin (devant ses portes, places de stationnement comprises) : voir Garage.cour.
const COUR := Rect2(-90.0, 4.0, 28.0, 8.0)
## Emprise du Garage du Coin (x0, z0, largeur, profondeur) : compatibilité avec le prototype (préférer Monde.emprise).
const GARAGE := Rect2(-85.0, 12.0, 26.0, 20.0)
const DEMI_PORTAIL := 4.0        ## portail du terrain industriel (m)
const LARGEUR_BATEAU := 4.6     ## entrée de garage : trottoir abaissé sur 4,6 m devant chaque porte de pont

var materiau_sol: ShaderMaterial
var batiments: Batiments
var mobilier: Mobilier
var verdure: Verdure
var coeurs: CoeursIlot
var amenages: Array[Rect2] = []             ## sols et objets des cœurs d'îlot : rien d'autre n'y pousse
var guichets := {}               ## id de lieu → {ici, vers} : personne au guichet du hall vitré (PersonnelLieux)
var garages := {}                           ## id de zone → Garage
var concessions := {}                       ## id de zone → Concession (js/45k)
var trottoirs: Array[Rect2] = []            ## rectangles en relief (trottoirs, parvis) : servent à hauteur_sol()
var bateaux: Array[Rect2] = []              ## entrées de garage (trottoir abaissé)
var dalles: Array[Rect2] = []               ## dalles de béton au niveau de la chaussée (entrées, cours)
var emprises: Array[Rect2] = []             ## bâtiments posés (zones et immeubles), pour ne rien poser dessus
var seuils: Array[Rect2] = []              ## devant les portes piétonnes des garages : ni poteau, ni banc, ni arbre
var nb_immeubles := 0
var _grille := {}                           ## Vector2i → Array[Rect2] (trottoirs en relief, cases de 16 m)
var _rng := RandomNumberGenerator.new()
var _nuit := 0.0
var _qualite := 2
const BORD := 340.0              ## demi-côté de la ville, campagne proche comprise (m)
var _au_loin := false
var _masques: Array[Node3D] = []

const CASE := 16.0


## État du tirage au premier immeuble. Fixé ici : la texture des dalles, gardée d'une partie à l'autre, ne tirait ses nombres que la
## première fois, et « Nouvelle partie » donnait d'autres immeubles (deux joueurs à distance pouvaient ne pas voir la même ville).
const TIRAGE_IMMEUBLES := 4959619451572736316


var etape := Callable()          ## écran de démarrage : (part de 0 à 1) → laisse passer une image entre deux morceaux ; vide : d'un trait
var prete := false
signal finie


func _ready() -> void:
	_rng.seed = 4242   # la ville est toujours la même
	for q in Monde.zones():
		emprises.append(Monde.emprise(q))
	_entrees_garages()
	_construire_trottoirs()
	if etape.is_valid():
		await etape.call(0.05)
	batiments = Batiments.new()
	_construire_zones()
	if etape.is_valid():
		await etape.call(0.2)
	await _construire_immeubles()
	if etape.is_valid():
		await etape.call(0.4)
	_construire_sol()
	# parvis, bornes et petits objets posés un par un : un maillage par matière
	var details := Node3D.new()
	details.name = "Details"
	add_child(details)
	for n in get_children():
		if n is MeshInstance3D and n.name.begins_with("@"):
			n.reparent(details)
	Outils3D.fusionner(details)
	if etape.is_valid():
		await etape.call(0.55)
	var murs := batiments.terminer(self)
	if etape.is_valid():
		await etape.call(0.65)
	amenages = CoeursIlot.emprises()
	coeurs = CoeursIlot.new()
	coeurs.name = "CoeursIlot"
	coeurs.ville = self
	add_child(coeurs)
	await coeurs.construire()
	mobilier = Mobilier.new()
	mobilier.name = "Mobilier"
	mobilier.ville = self
	add_child(mobilier)
	if etape.is_valid():
		await etape.call(0.75)
	await _construire_garages()
	if etape.is_valid():
		await etape.call(0.9)
	_construire_concessions()
	_construire_limites()
	verdure = Verdure.new()
	verdure.name = "Verdure"
	verdure.ville = self
	add_child(verdure)
	print("Ville : %d zones, %d immeubles, %d maillages de façades, %d garages aménagés" % [Monde.zones().size(), nb_immeubles, murs, garages.size()])
	prete = true
	finie.emit()


## Hauteur du sol (m) au point (x, z) : trottoirs et parvis surélevés, chaussée, pelouses et entrées des garages à 0.
func hauteur_sol(x: float, z: float) -> float:
	if (absf(x) > 312.0 or absf(z) > 312.0) and Regions.instance:
		return Regions.instance.hauteur_sol(x, z)
	var c := Vector2i(floori(x / CASE), floori(z / CASE))
	var p := Vector2(x, z)
	for r: Rect2 in _grille.get(c, []):
		if r.has_point(p):
			return HAUTEUR_TROTTOIR
	return 0.0


## 0 = jour, 1 = nuit : fenêtres, lampadaires, enseignes.
func regler_nuit(n: float) -> void:
	_nuit = n
	batiments.materiau_facade.set_shader_parameter("nuit", n)
	batiments.materiau_facade.set_shader_parameter("heure", fposmod(Partie.minute / 60.0, 24.0))
	HallVitre.regler_heure(Partie.minute, get_tree())
	mobilier.regler_nuit(n)
	Outils3D.regler_nuit(n)
	DecorRegion.regler_nuit(n)


func regler_qualite(q: int) -> void:
	_qualite = q
	Carrosserie.regler_qualite(get_tree(), q)
	mobilier.regler_qualite(q)
	if verdure:
		verdure.regler_qualite(q)
	coeurs.regler_qualite(q)
	Bocage.regler_qualite(get_tree(), q)


## À plus de Regions.VUE du bord de la ville, la brume l'a entièrement cachée : on ne la dessine plus. Le sol reste (c'est
## aussi celui des régions), les lumières du mobilier également : ce sont elles aussi qui éclairent les lampadaires des régions.
func _masquer_au_loin(p: Vector3) -> void:
	var d := Vector2(maxf(0.0, absf(p.x) - BORD), maxf(0.0, absf(p.z) - BORD)).length()
	var loin := d > (Regions.VUE_BASSE if _qualite == 0 else Regions.VUE)
	if loin == _au_loin:
		return
	_au_loin = loin
	if not loin:
		for n in _masques:
			if is_instance_valid(n):
				n.visible = true
		_masques.clear()
		return
	for n: Node in get_children() + mobilier.get_children():
		if n is Node3D and n != mobilier and n != verdure and n.name != &"Sol" and not n is Light3D and (n as Node3D).visible:
			(n as Node3D).visible = false
			_masques.append(n)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_masquer_au_loin(cam.global_position)
	mobilier.suivre_camera(cam.global_position)
	mobilier.trier(cam)
	if verdure:
		verdure.suivre_camera(cam.global_position)
	# dans une salle sous la ville, aucun volume ne cache rien, et le tri allumé y changeait un peu les contours
	get_viewport().use_occlusion_culling = visible and not Cachant.dedans(get_tree(), cam.global_position)
	# garages aménagés par la ville (le Garage du Coin est réglé par jeu.gd)
	for id: String in garages:
		var g: Garage = garages[id]
		if id != "garage1":
			g.regler_jour(1.0 - _nuit, _qualite, cam.global_position)


# ═══════════ Entrées des garages : trottoir abaissé devant chaque pont, dalle de béton jusqu'à la façade ═══════════

func _entrees_garages() -> void:
	for q in Monde.zones_du_type("garage"):
		var rue := _rue_devant(q)
		if rue.is_empty():
			continue
		var n: Vector2 = q.n
		var e: Vector2 = q.entree
		var axe: float = rue.axe
		var horizontal: bool = rue.horizontal
		# dalle : toute la façade, du bord du trottoir (côté immeuble) jusqu'au mur
		var bord := axe + signf((e.y if horizontal else e.x) - axe) * BORD_TROTTOIR
		var mur := e.y if horizontal else e.x
		var demi_w := float(q.w if absf(n.y) > 0.5 else q.d) * 0.5
		var pp := Garage.porte_pietonne(q)
		seuils.append(Rect2(pp, Vector2.ZERO).expand(pp - n * 9.0).grow(1.1))
		if horizontal:
			dalles.append(Rect2(e.x - demi_w - 1.0, minf(bord, mur), demi_w * 2.0 + 2.0, absf(mur - bord)).abs())
		else:
			dalles.append(Rect2(minf(bord, mur), e.y - demi_w - 1.0, absf(mur - bord), demi_w * 2.0 + 2.0).abs())
		# bateau devant chaque porte de pont : de la chaussée (7 m) jusqu'au mur
		var bord_chaussee := axe + signf(mur - axe) * DEMI_CHAUSSEE
		for p: Dictionary in q.ponts:
			var c := Vector2(p.x, p.z)
			var r: Rect2
			if horizontal:
				r = Rect2(c.x - LARGEUR_BATEAU * 0.5, minf(bord_chaussee, mur), LARGEUR_BATEAU, absf(mur - bord_chaussee))
			else:
				r = Rect2(minf(bord_chaussee, mur), c.y - LARGEUR_BATEAU * 0.5, absf(mur - bord_chaussee), LARGEUR_BATEAU)
			bateaux.append(r)
			dalles.append(r)
	# portail du terrain industriel : les camions entrent par là
	var t := Monde.zone("terrain")
	var chaussee: float = float(_rue_devant(t).axe) - DEMI_CHAUSSEE
	var portail := Rect2((t.entree as Vector2).x, float(t.z) - DEMI_PORTAIL, chaussee - (t.entree as Vector2).x, DEMI_PORTAIL * 2.0)
	bateaux.append(portail)
	dalles.append(portail)
	bateaux.append_array(CoeursIlot.SORTIES)
	dalles.append_array(CoeursIlot.SORTIES)


## Rue devant la porte d'une zone (à moins de 8 m du trottoir) : {axe, horizontal} ou {}.
func _rue_devant(q: Dictionary) -> Dictionary:
	var n: Vector2 = q.n
	var e: Vector2 = q.entree
	var horizontal := absf(n.y) > 0.5      # porte au nord ou au sud : rue est-ouest (z constant)
	var axes: Array[float] = Monde.RZ if horizontal else Monde.RX
	var v := e.y if horizontal else e.x
	var sortie := -(n.y if horizontal else n.x)
	for a in axes:
		var ecart := (v - a) * -sortie - BORD_TROTTOIR   # distance du mur au trottoir, du côté de la sortie
		if ecart >= -0.5 and ecart < 8.0:
			return {"axe": a, "horizontal": horizontal}
	return {}


# ═══════════ Sol ═══════════

func _construire_sol() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	var pm := PlaneMesh.new()
	# tout le monde des régions (js/45r : WORLD), centré sur sa boîte ; le shader dessine la ville au milieu
	# (bien au-delà des limites : depuis une hauteur, le bord du sol se perd dans le brouillard)
	var monde := Regions.MONDE.grow(3500.0)
	pm.size = monde.size
	mi.mesh = pm
	mi.position = Vector3(monde.get_center().x, 0.0, monde.get_center().y)
	materiau_sol = ShaderMaterial.new()
	materiau_sol.shader = load("res://scripts/monde/sol.gdshader") as Shader
	materiau_sol.set_shader_parameter("rues_x", Vector3(Monde.RX[0], Monde.RX[1], Monde.RX[2]))
	materiau_sol.set_shader_parameter("rues_z", Vector3(Monde.RZ[0], Monde.RZ[1], Monde.RZ[2]))
	materiau_sol.set_shader_parameter("demi_chaussee", DEMI_CHAUSSEE)
	materiau_sol.set_shader_parameter("etendue", Monde.ETENDUE_RUES)
	var liste: Array[Vector4] = []
	for r in dalles:
		if liste.size() < 48:
			liste.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	while liste.size() < 48:
		liste.append(Vector4.ZERO)
	materiau_sol.set_shader_parameter("dalles", liste)
	materiau_sol.set_shader_parameter("nb_dalles", mini(dalles.size(), 48))
	regler_usure()
	Reglages.change.connect(regler_usure)
	mi.material_override = materiau_sol
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# le sol porte le joueur à pied (collision plane, couche des murs pour que rien ne passe dessous)
	var corps := StaticBody3D.new()
	corps.name = "CorpsSol"
	corps.collision_layer = Outils3D.COUCHE_MURS
	var forme := CollisionShape3D.new()
	forme.shape = WorldBoundaryShape3D.new()
	corps.add_child(forme)
	corps.position.y = -0.05
	add_child(corps)


## L'usure de l'enrobé et des murs (ville et régions) se calcule à chaque pixel : pas en qualité Basse.
func regler_usure() -> void:
	for m: ShaderMaterial in [materiau_sol, batiments.materiau_facade]:
		m.set_shader_parameter("usure", Reglages.qualite > 0)
	Outils3D.regler_usure(Reglages.qualite > 0)
	if RouteMaillage.materiau_route:
		RouteMaillage.materiau_route.set_shader_parameter("usure", Reglages.qualite > 0)


# ═══════════ Trottoirs (un maillage), bordures, parvis ═══════════

func _construire_trottoirs() -> void:
	var a := DEMI_CHAUSSEE
	var b := BORD_TROTTOIR
	var e := Monde.ETENDUE_RUES
	var bandes: Array[Rect2] = []
	# js/45b : trottoirs des rues nord-sud coupés au droit des rues est-ouest (±7 m), ceux des rues est-ouest à ±10 m
	for rx in Monde.RX:
		for s: float in [-1.0, 1.0]:
			for seg in _intervalles(Monde.RZ, a, -e, e):
				bandes.append(Rect2(rx + minf(s * a, s * b), seg.x, b - a, seg.y - seg.x))
	for rz in Monde.RZ:
		for s: float in [-1.0, 1.0]:
			for seg in _intervalles(Monde.RX, b, -e, e):
				bandes.append(Rect2(seg.x, rz + minf(s * a, s * b), seg.y - seg.x, b - a))
	# entrées de garage : on coupe les bandes
	for r in bandes:
		for morceau in _soustraire(r, bateaux):
			trottoirs.append(morceau)
	_maillage_trottoirs(trottoirs, true)


## Intervalles [a, b] entre les rues (centres `axes`, demi-largeur `demi`) de `debut` à `fin`.
func _intervalles(axes: Array[float], demi: float, debut: float, fin: float) -> Array[Vector2]:
	var l: Array[Vector2] = []
	var a := debut
	for c in axes:
		l.append(Vector2(a, c - demi))
		a = c + demi
	l.append(Vector2(a, fin))
	return l


## Rectangle r privé des rectangles `trous` (découpe en bandes le long du grand côté).
func _soustraire(r: Rect2, trous: Array[Rect2]) -> Array[Rect2]:
	var morceaux: Array[Rect2] = [r]
	for t in trous:
		var suivants: Array[Rect2] = []
		for m in morceaux:
			if not m.intersects(t):
				suivants.append(m)
				continue
			if m.size.x >= m.size.y:
				if t.position.x > m.position.x:
					suivants.append(Rect2(m.position.x, m.position.y, t.position.x - m.position.x, m.size.y))
				if t.end.x < m.end.x:
					suivants.append(Rect2(t.end.x, m.position.y, m.end.x - t.end.x, m.size.y))
			else:
				if t.position.y > m.position.y:
					suivants.append(Rect2(m.position.x, m.position.y, m.size.x, t.position.y - m.position.y))
				if t.end.y < m.end.y:
					suivants.append(Rect2(m.position.x, t.end.y, m.size.x, m.end.y - t.end.y))
		morceaux = suivants
	return morceaux


## Ajoute des rectangles en relief (trottoirs ou parvis) : maillage dallé, bordures de béton côté chaussée, grille de hauteur.
func _maillage_trottoirs(rects: Array[Rect2], bordures: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stb := SurfaceTool.new()
	stb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := HAUTEUR_TROTTOIR
	for r in rects:
		Outils3D.st_boite(st, Vector3(r.get_center().x, h * 0.5, r.get_center().y), Vector3(r.size.x, h, r.size.y))
		_inscrire(r)
		if bordures:
			# bordure de 25 cm au bord de la chaussée (le côté du rectangle le plus proche d'un axe de rue)
			var c := r.get_center()
			if r.size.x < r.size.y:
				var bord := r.position.x if _pres_axe(r.position.x, Monde.RX) else r.end.x
				Outils3D.st_boite(stb, Vector3(bord, h * 0.5 + 0.015, c.y), Vector3(0.25, h + 0.03, r.size.y), RouteMaillage.BETON)
			else:
				var bord := r.position.y if _pres_axe(r.position.y, Monde.RZ) else r.end.y
				Outils3D.st_boite(stb, Vector3(c.x, h * 0.5 + 0.015, bord), Vector3(r.size.x, h + 0.03, 0.25), RouteMaillage.BETON)
	var mi := MeshInstance3D.new()
	mi.name = "Trottoirs" if bordures else "Parvis"
	mi.mesh = st.commit()
	mi.material_override = _materiau_dalles()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if bordures:
		var mb := MeshInstance3D.new()
		mb.name = "Bordures"
		mb.mesh = stb.commit()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.85
		mb.material_override = m
		mb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mb)


func _pres_axe(v: float, axes: Array[float]) -> bool:
	for a in axes:
		if absf(absf(v - a) - DEMI_CHAUSSEE) < 0.01:
			return true
	return false


func _inscrire(r: Rect2) -> void:
	for i in range(floori(r.position.x / CASE), floori(r.end.x / CASE) + 1):
		for j in range(floori(r.position.y / CASE), floori(r.end.y / CASE) + 1):
			var c := Vector2i(i, j)
			if not _grille.has(c):
				_grille[c] = []
			(_grille[c] as Array).append(r)


static var _mat_dalles: StandardMaterial3D


func _materiau_dalles() -> StandardMaterial3D:
	if _mat_dalles:
		return _mat_dalles
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.66, 0.64, 0.61)
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.albedo_texture = _texture_dalles()
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_dalles = m
	return m


## Petite texture de dalles 2 × 2 générée en code (joints sombres, dalles légèrement différentes).
func _texture_dalles() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	var teintes: Array[float] = [0.8, 0.84, 0.77, 0.82]
	for y in n:
		for x in n:
			var v := teintes[(x / 32) + 2 * (y / 32)] + _rng.randf() * 0.07
			if x % 32 < 1 or y % 32 < 1:
				v = 0.56
			img.set_pixel(x, y, Color(v, v, v * 0.98))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ═══════════ Bâtiments de la carte (hors garages) ═══════════

## js/45b : ZB (habillage de chaque zone), avec les teintes et hauteurs de js/40.
func _habillage(id: String) -> Dictionary:
	match id:
		"appart":
			return {"style": Batiments.ENDUIT, "teinte": 0xe6d2ac, "toit": "pans", "teinte_toit": 0xd89070, "rh": 2.2, "couleur_porte": 0x4a5a78}
		"pieces":
			return {"style": Batiments.ENDUIT, "teinte": 0xeedf9a, "boutique": true, "acrotere": 0xd8b830, "auvent": 0xd8b830}
		"concess":
			return {"style": Batiments.ENDUIT, "teinte": 0xe0cce8, "boutique": true, "acrotere": 0x7a3aa0, "auvent": 0x7a3aa0}
		"ecole":
			return {"style": Batiments.ENDUIT, "teinte": 0xd6e4c8, "acrotere": 0x4a6a3a, "pas": 3.6}
		"banque":
			return {"style": Batiments.PIERRE, "teinte": 0xffffff, "acrotere": 0x1f3558, "corniche": 0x1f3558, "pas": 3.4}
		"bureau":
			return {"style": Batiments.BUREAUX, "teinte": 0xdfe6ec, "acrotere": 0xaab4be, "corniche": 0x6a7886}
		"loge1":
			return {"style": Batiments.ENDUIT, "teinte": 0xeedcb8, "toit": "pans", "teinte_toit": 0xd89070, "rh": 2.0, "couleur_porte": 0x3a5a7a}
		"loge2":
			return {"style": Batiments.BRIQUE, "teinte": 0xf0e0d8, "acrotere": 0x5a5a60, "couleur_porte": 0x6a4a8a}
		"loge3":
			return {"style": Batiments.ENDUIT, "teinte": 0xf4ead2, "toit": "pans", "teinte_toit": 0xc88060, "rh": 2.4, "couleur_porte": 0x2f7a5a}
		"loge4":
			return {"style": Batiments.PIERRE, "teinte": 0xffffff, "toit": "pans", "teinte_toit": 0xa8a8b0, "rh": 2.2, "couleur_porte": 0x1c1c22, "pas": 3.4}
		"usine1":
			return {"style": Batiments.BETON, "teinte": 0xd8d6cc, "acrotere": 0x5a5f66, "corniche": 0x5a5f66, "porte": false}
		"usine2":
			return {"style": Batiments.BETON, "teinte": 0xc8ccd2, "acrotere": 0x4a5058, "corniche": 0x4a5058, "porte": false}
	return {}


func _construire_zones() -> void:
	var murs := Node3D.new()
	murs.name = "CollisionsZones"
	add_child(murs)
	var enseignes := Node3D.new()
	enseignes.name = "Enseignes"
	add_child(enseignes)
	for q in Monde.zones():
		if q.type == "garage" or q.region != "":
			continue
		var devant := _devant(q)
		if q.type == "terrain":
			_terrain(q, murs)
			continue
		var h := _habillage(q.id)
		var o := {"x": q.x, "z": q.z, "w": q.w, "d": q.d, "H": q.H, "devant": devant}
		for k: String in h:
			o[k] = Monde.couleur(h[k]) if (h[k] is int and k != "style") else h[k]
		if HallVitre.a_un_hall(q):
			o.hall = HallVitre.largeur(q)
			o.boutique = false
			o.porte = false
			_hall(q)
		batiments.batiment(o)
		_parvis(q, devant)
		Outils3D.mur(murs, Vector3(q.w, q.H, q.d), Vector3(q.x, q.H * 0.5, q.z))
		# enseigne lumineuse sur la façade, au-dessus de la porte (js/40 : sign ; js/45b : zoneSign)
		var largeur := minf(float(q.w) - 3.0, 9.0)
		var en := Enseigne.creer(enseignes, String(q.nom).to_upper(), "", Monde.couleur(q.enseigne), Monde.couleur(q.texte), largeur, largeur * 0.18)
		_poser_sur_facade(en, q, float(q.H) - 1.25, 0.12)
	# par secteurs de 100 m : d'un seul bloc, leur portée se mesurait depuis le centre de la ville et elles s'effaçaient toutes ensemble
	var secteurs := {}
	for en: Node3D in enseignes.get_children():
		var cle := Vector2i(floori(en.position.x / 100.0), floori(en.position.z / 100.0))
		if not secteurs.has(cle):
			secteurs[cle] = Node3D.new()
			enseignes.add_child(secteurs[cle])
		en.reparent(secteurs[cle], false)
	for groupe: Node3D in secteurs.values():
		Outils3D.fusionner(groupe)


## Hall vitré d'un lieu, derrière l'ouverture de sa façade.
func _hall(q: Dictionary) -> void:
	var h := Node3D.new()
	h.name = "Hall_" + String(q.id)
	add_child(h)
	_poser_sur_facade(h, q, 0.0, 0.0)
	guichets[q.id] = HallVitre.guichet_monde(h, await HallVitre.construire(h, q))
	Outils3D.fusionner(h)
	HallVitre.inscrire(h)


## Côté de la façade avant (js/45b : zoneFront) : la porte donne sur l'extérieur, à l'opposé de n.
func _devant(q: Dictionary) -> String:
	var n: Vector2 = q.n
	if n.y > 0.5:
		return "N"
	if n.y < -0.5:
		return "S"
	return "W" if n.x > 0.5 else "E"


## Place un nœud (qui regarde vers +z) au milieu de la façade avant, à la hauteur y, décollé de `ecart`.
func _poser_sur_facade(noeud: Node3D, q: Dictionary, y: float, ecart: float) -> void:
	var n: Vector2 = q.n
	var e: Vector2 = q.entree
	noeud.position = Vector3(e.x - n.x * ecart, y, e.y - n.y * ecart)
	noeud.rotation.y = atan2(-n.x, -n.y)


## js/45b : parvis (dallage entre le trottoir et la façade), en relief comme le trottoir.
func _parvis(q: Dictionary, devant: String) -> void:
	var r := Monde.emprise(q)
	var rects: Array[Rect2] = []
	match devant:
		"N":
			var bord := _bord_rue(r.position.y, Monde.RZ, -1)
			if r.position.y - bord > 0.1 and r.position.y - bord < 40.0:
				rects.append(Rect2(r.position.x, bord, r.size.x, r.position.y - bord))
		"S":
			var bord := _bord_rue(r.end.y, Monde.RZ, 1)
			if bord - r.end.y > 0.1 and bord - r.end.y < 40.0:
				rects.append(Rect2(r.position.x, r.end.y, r.size.x, bord - r.end.y))
		"W":
			var bord := _bord_rue(r.position.x, Monde.RX, -1)
			if r.position.x - bord > 0.1 and r.position.x - bord < 40.0:
				rects.append(Rect2(bord, r.position.y, r.position.x - bord, r.size.y))
		"E":
			var bord := _bord_rue(r.end.x, Monde.RX, 1)
			if bord - r.end.x > 0.1 and bord - r.end.x < 40.0:
				rects.append(Rect2(r.end.x, r.position.y, bord - r.end.x, r.size.y))
	if not rects.is_empty():
		_maillage_trottoirs(rects, false)


## js/45b : pickEdge — bord du trottoir le plus proche de v dans la direction `sens` (−1 vers les petites valeurs).
func _bord_rue(v: float, axes: Array[float], sens: int) -> float:
	var meilleur := NAN
	for c in axes:
		var bord := c + BORD_TROTTOIR if sens < 0 else c - BORD_TROTTOIR
		if sens < 0 and bord <= v + 0.01 and (is_nan(meilleur) or bord > meilleur):
			meilleur = bord
		if sens > 0 and bord >= v - 0.01 and (is_nan(meilleur) or bord < meilleur):
			meilleur = bord
	return v if is_nan(meilleur) else meilleur


## Terrain industriel à vendre : clôture, panneau sur deux poteaux, citernes et conteneur (js/40 et js/45b).
func _terrain(q: Dictionary, murs: Node3D) -> void:
	var r := Monde.emprise(q)
	dalles.append(r)
	var poteaux: Array = []
	var mat := Outils3D.materiau(Color(0.45, 0.47, 0.5), 0.5, 0.6)
	var x := r.position.x
	while x <= r.end.x:
		poteaux.append(Transform3D(Basis(), Vector3(x, 0.9, r.position.y)))
		poteaux.append(Transform3D(Basis(), Vector3(x, 0.9, r.end.y)))
		x += 3.0
	var z := r.position.y + 3.0
	while z < r.end.y:
		poteaux.append(Transform3D(Basis(), Vector3(r.position.x, 0.9, z)))
		if absf(z - float(q.z)) > DEMI_PORTAIL:   # portail ouvert côté rue (est)
			poteaux.append(Transform3D(Basis(), Vector3(r.end.x, 0.9, z)))
		z += 3.0
	var pm := CylinderMesh.new()
	pm.top_radius = 0.04
	pm.bottom_radius = 0.04
	pm.height = 1.8
	pm.radial_segments = 6
	Outils3D.multimesh(self, pm, poteaux, mat, [], 160.0).name = "PoteauxTerrain"
	for zz: float in [r.position.y, r.end.y]:
		batiments.uni(Vector3(r.get_center().x, 1.5, zz), Vector3(r.size.x, 0.05, 0.05), Color(0.45, 0.47, 0.5))
		batiments.uni(Vector3(r.get_center().x, 0.3, zz), Vector3(r.size.x, 0.05, 0.05), Color(0.45, 0.47, 0.5))
		Outils3D.mur(murs, Vector3(r.size.x, 1.8, 0.1), Vector3(r.get_center().x, 0.9, zz))
	batiments.uni(Vector3(r.position.x, 1.5, r.get_center().y), Vector3(0.05, 0.05, r.size.y), Color(0.45, 0.47, 0.5))
	Outils3D.mur(murs, Vector3(0.1, 1.8, r.size.y), Vector3(r.position.x, 0.9, r.get_center().y))
	# conteneur de chantier et citernes : à part, l'usine d'une marque prend leur place (SiegeMarque)
	var chantier := Node3D.new()
	chantier.name = "ChantierTerrain"
	add_child(chantier)
	var p := Monde.loc(q, 8.0, 10.0)
	Outils3D.boite(chantier, Vector3(2.4, 2.6, 6.0), p + Vector3(0, 1.3, 0), Outils3D.materiau(Monde.couleur(0x8a3a2a), 0.8))
	Outils3D.mur(chantier, Vector3(2.4, 2.6, 6.0), p + Vector3(0, 1.3, 0))
	for uv: Vector2 in [Vector2(-12, 10), Vector2(-10, 12), Vector2(14, 22)]:
		var c := Monde.loc(q, uv.x, uv.y)
		Outils3D.cylindre(chantier, 0.5, 1.0, c + Vector3(0, 0.5, 0), Outils3D.materiau(Monde.couleur(0x3a5a8a), 0.5, 0.3), 12)
	Outils3D.fusionner(chantier)
	# panneau « À vendre » sur deux poteaux, tourné vers la rue
	var en := Enseigne.creer(self, "TERRAIN INDUSTRIEL À VENDRE", "Renseignements : agence du quartier", Monde.couleur(q.enseigne), Monde.couleur(q.texte), 9.0, 1.7, false)
	en.name = "EnseigneTerrain"               # à part : Immobilier la remplace par celle de la marque qui s'y installe
	_poser_sur_facade(en, q, float(q.H) + 1.6, 0.3)
	for s: float in [-1.0, 1.0]:
		var pied := en.position + Vector3(0, -en.position.y * 0.5, s * 4.4)
		Outils3D.boite(self, Vector3(0.2, en.position.y, 0.2), pied, Outils3D.materiau(Color(0.27, 0.27, 0.27), 0.6))


# ═══════════ Immeubles de remplissage sur toutes les façades de rue (js/45b : infill, randomBuilding) ═══════════

func _libre(r: Rect2, marge: float) -> bool:
	var g := r.grow(marge)
	for e in emprises:
		if g.intersects(e):
			return false
	return true


func _construire_immeubles() -> void:
	_rng.state = TIRAGE_IMMEUBLES
	var murs := Node3D.new()
	murs.name = "CollisionsImmeubles"
	add_child(murs)
	var e := 282.0
	var rues := 0
	for horizontal: bool in [true, false]:
		var axes: Array[float] = Monde.RZ if horizontal else Monde.RX
		var croisees: Array[float] = Monde.RX if horizontal else Monde.RZ
		for r in axes:
			rues += 1
			if etape.is_valid():          # une demi-seconde en tout : une image entre deux rues
				await etape.call(0.2 + 0.03 * rues)
			for sd: float in [-1.0, 1.0]:
				var t := -e + _rng.randf_range(0.0, 6.0)
				while t < e:
					var longueur := _rng.randf_range(10.0, 21.0)
					var prof := _rng.randf_range(6.0, 9.0)
					var c := t + longueur * 0.5
					var pres := false
					for q in croisees:
						if absf(c - q) < longueur * 0.5 + 14.0:
							pres = true
					if pres:
						t += 6.0
						continue
					var dist := 12.8 + prof * 0.5
					var cx := c if horizontal else r + sd * dist
					var cz := r + sd * dist if horizontal else c
					var w := longueur if horizontal else prof
					var d := prof if horizontal else longueur
					var rect := Rect2(cx - w * 0.5, cz - d * 0.5, w, d)
					# js/45b : la cour devant le studio reste libre
					if not _libre(rect, 1.2) or rect.intersects(Rect2(-48.0, 26.0, 50.0, 30.0)):
						t += 4.0
						continue
					var devant := ("S" if sd < 0 else "N") if horizontal else ("E" if sd < 0 else "W")
					_immeuble_au_hasard(rect, devant, Vector2(cx, cz).length() < 230.0)
					emprises.append(rect)
					Outils3D.mur(murs, Vector3(w, 12.0, d), Vector3(cx, 6.0, cz))
					# dallage entre le trottoir et la façade
					var f := Batiments._normale(devant)
					var parvis: Rect2
					if absf(f.z) > 0.5:
						parvis = Rect2(rect.position.x, (rect.end.y if f.z > 0 else rect.position.y - 2.8), w, 2.8)
					else:
						parvis = Rect2((rect.end.x if f.x > 0 else rect.position.x - 2.8), rect.position.y, 2.8, d)
					_parvis_immeubles.append(parvis)
					nb_immeubles += 1
					t += longueur + _rng.randf_range(0.5, 3.5)
	# maisons de fond au milieu des îlots (js/40 : rows)
	for rangee: Array in [[168.0, "N"], [-168.0, "S"], [-132.0, "N"], [132.0, "S"]]:
		var rz: float = rangee[0]
		var x := -262.0
		while x <= 262.0:
			var hw := 7.0 + _rng.randf() * 3.0
			var hd := 5.0 + _rng.randf() * 2.0
			var cx := x + _rng.randf() * 6.0 - 3.0
			x += 30.0
			var proche := false
			for a in Monde.RX:
				if absf(cx - a) < hw + 13.0:
					proche = true
			var rect := Rect2(cx - hw, rz - hd, hw * 2.0, hd * 2.0)
			if proche or not _libre(rect, 3.0):
				continue
			_immeuble_au_hasard(rect, rangee[1], true)
			emprises.append(rect)
			Outils3D.mur(murs, Vector3(hw * 2.0, 12.0, hd * 2.0), Vector3(cx, 6.0, rz))
			nb_immeubles += 1
	_maillage_trottoirs(_parvis_immeubles, false)


var _parvis_immeubles: Array[Rect2] = []


## js/45b : randomBuilding — matière, teinte, étages, boutique, toit.
func _immeuble_au_hasard(r: Rect2, devant: String, boutique_permise: bool) -> void:
	var tirage := _rng.randf()
	var etages := _rng.randi_range(2, 5)
	var style := Batiments.ENDUIT if tirage < 0.40 else (Batiments.BRIQUE if tirage < 0.62 else (Batiments.PIERRE if tirage < 0.77 else Batiments.ENDUIT))
	var boutique := boutique_permise and etages >= 2 and _rng.randf() < 0.48
	var hh := 3.9 + (etages - 1) * 3.1 if boutique else etages * 3.1 + 0.6
	var teintes: Array = Batiments.TEINTES[style]
	var o := {
		"x": r.get_center().x, "z": r.get_center().y, "w": r.size.x, "d": r.size.y, "H": hh, "devant": devant, "commerces": "ville",
		"style": style, "teinte": Monde.couleur(teintes[_rng.randi() % teintes.size()]), "boutique": boutique,
		"toit": "plat" if (hh > 11.0 or _rng.randf() < 0.62) else "pans",
		"teinte_toit": Monde.couleur([0xd07a5a, 0xb8705a, 0x8a8a90][_rng.randi() % 3]),
		"couleur_porte": Monde.couleur([0x6a4a34, 0x2a4a6a, 0x7a2a2a, 0x3a5a4a, 0x30343a][_rng.randi() % 5]),
		"auvent": Monde.couleur([0x7a2a22, 0x2a4a6a, 0x2f6a3a, 0x8a6a2a, 0x3a3e44][_rng.randi() % 5]),
	}
	batiments.batiment(o)


# ═══════════ Garages (sauf le Garage du Coin, ajouté par jeu.gd) ═══════════

func _construire_garages() -> void:
	for q in Monde.zones_du_type("garage"):
		if q.id == "garage1" or q.region != "":
			continue
		var g := Garage.new()
		g.zone_id = q.id
		g.name = "Garage_" + String(q.id)
		add_child(g)
		garages[q.id] = g
		if etape.is_valid():
			await etape.call(minf(0.9, 0.75 + 0.02 * garages.size()))


func _construire_concessions() -> void:
	for q in Monde.zones():
		if q.has("concession") and q.region == "centre":
			var c := Concession.new()
			c.zone_id = q.id
			c.name = "Concession_" + String(q.id)
			add_child(c)
			concessions[q.id] = c


## Le Garage du Coin s'inscrit ici quand jeu.gd l'ajoute (voir Garage._ready).
func inscrire_garage(g: Garage) -> void:
	garages[g.zone_id] = g


# ═══════════ Limites (bout des rues) ═══════════

func _construire_limites() -> void:
	var murs := Node3D.new()
	murs.name = "Limites"
	add_child(murs)
	# bouts des rues de la ville, sauf les quatre sorties vers les nationales (RN1 au sud, RN2 à l'est, RN3 à l'ouest, RN5 au nord)
	var e := Monde.ETENDUE_RUES + 0.5
	for a in Monde.RX:
		if a != 0.0:
			Outils3D.mur(murs, Vector3(20, 6, 1), Vector3(a, 3, e))
			Outils3D.mur(murs, Vector3(20, 6, 1), Vector3(a, 3, -e))
	for a in Monde.RZ:
		if a != 0.0:
			Outils3D.mur(murs, Vector3(1, 6, 20), Vector3(e, 3, a))
			Outils3D.mur(murs, Vector3(1, 6, 20), Vector3(-e, 3, a))
	# limites du monde (js/45r : WORLD)
	var m := Regions.MONDE
	var c := m.get_center()
	Outils3D.mur(murs, Vector3(m.size.x, 10, 1), Vector3(c.x, 5, m.position.y))
	Outils3D.mur(murs, Vector3(m.size.x, 10, 1), Vector3(c.x, 5, m.end.y))
	Outils3D.mur(murs, Vector3(1, 10, m.size.y), Vector3(m.position.x, 5, c.y))
	Outils3D.mur(murs, Vector3(1, 10, m.size.y), Vector3(m.end.x, 5, c.y))
