class_name UnitePolice
extends AnimatableBody3D
## Une voiture de police (portage de js/62i et js/62v) : carrosserie blanche d'un modèle du catalogue, bandes bleues,
## rampe lumineuse. Près du joueur, la vraie carrosserie et sa livrée (CarrosseriePolice), au loin la caisse simple de la ville. Solide pour la voiture du joueur ; un choc est rendu à Police.choc.

const MODELES := ["passat8", "octavia4", "tiguan2", "p508"]      ## deux berlines, un break, un SUV
const MECANIQUES := ["focus4", "octavia4", "p308", "golf7"]      ## même rang : fiche de conduite, la même quelle que soit la carrosserie
const POSTES := {"radar": "octavia4", "barrage": "tiguan2"}      ## le break au bord de la route, le SUV en travers
const MASSE := 1550.0

static var _details := {}               ## id du modèle → ArrayMesh (bandes, bandeau, roues, socle de la rampe)

var police: Police
var id := 0
var etat := "patrouille"                ## patrouille | garee | radar | poursuite | barrage | repart
var modele := ""
var mecanique := ""                     ## modèle dont elle a la conduite (ConduitePolice)
var y_rampe := 1.5                      ## hauteur des cabochons (EffetsPolice)
var numero := ""                        ## plaque
var carrosserie: CarrosseriePolice      ## null tant que la livrée n'est pas prête (PreparationPolice)
var _simple: Array[GeometryInstance3D] = []
var _place := Vector2.INF               ## position à la dernière pose, pour faire tourner les roues
var _allure := 0.0
var _frein := 0                         ## images pendant lesquelles les feux de stop restent allumés
var L := 4.4
var W := 1.8
var H := 1.45
var x := 0.0
var z := 0.0
var ry := 0.0
var hauteur := 0.0
var v := 0.0
var voie: RoutesPolice.Voie
var s := 0.0
var suivante: RoutesPolice.Voie
var au_bout := false
var reserve := Vector2.INF              ## carrefour où elle est engagée (centre) : une seule patrouille à la fois
var decalage := 0.0                     ## écart vers la gauche de la voie (contournement d'un obstacle arrêté)
var contourne := false
var bloquee := 0.0                      ## temps passé arrêtée derrière un obstacle (s)
var deja_vu := false                    ## elle a vu le joueur : en patrouille, elle s'éloigne ensuite
var controle := false                   ## elle a déjà contrôlé la conformité de la voiture du joueur
var attente := 0.0                      ## arrêtée un moment (après un choc)
var lumieres := false                   ## gyrophares
# conduite physique (ConduitePolice) : poursuite, contrôle, départ
var phys: PhysiqueVoiture
var role := ""                          ## suiveur | intercepteur | flanc | recherche
var voit_joueur := false
var chemin: Array = []                  ## voies de l'itinéraire
var etape_chemin := 0
var t_chemin := 0.0
var voie_cible: RoutesPolice.Voie
var devant := {}                        ## obstacle du couloir : {d, v, genre}
var depasse := 0.0
var bloque := 0.0
var recul := 0.0
var essais := 0
var t_repart := 0.0
var t_piste := 0.0                       ## s : vient de buter hors des rues, elle suit la trace du joueur au lieu d'aller droit sur lui
var t_coince := 0.0
var inter := {}                         ## point d'interception : {voie, s, p}
var t_inter := 0.0
var horizon := -1                       ## horizon d'interception à essayer (PoursuitePolice.HORIZONS)
var recherche := {}                     ## point de recherche : {p, voie, s, genre, fin}
var t_recherche := 0.0
var dernier_vu := false                 ## elle est déjà allée au dernier point connu
var t_gene := 0.0                       ## marche arrière en cours pour contourner une voiture garée (s)
var force_heurt := 0.0                  ## m/s de rapprochement de ce choc
var heurt := false                      ## percutée par la faute du joueur (consommé par l'affaire en cours)
var sirene := true                      ## sirène en marche avec les gyrophares (coupée sur un barrage)
var obstacle := {}                      ## description pour la circulation : {x, z, ry, L, W, v}


func _init() -> void:
	sync_to_physics = false
	collision_layer = Outils3D.COUCHE_VOITURES
	collision_mask = 0


func preparer(p_modele: String, materiau: ShaderMaterial) -> void:
	modele = p_modele
	var g := CarrosseriesVille.gabarit(Catalogues.voiture(modele))
	L = g.L
	W = g.W
	H = g.H
	y_rampe = H + 0.09
	var f := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(W, 1.2, L)
	f.shape = boite
	f.position.y = 0.75
	add_child(f)
	# même maillage et même matériau que la circulation : la peinture vient de la donnée d'instance
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = CarrosseriesVille.maillage(g)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_custom_data(0, Color(0.88, 0.89, 0.9, 0.0))
	var caisse := MultiMeshInstance3D.new()
	caisse.layers = Carrosserie.COUCHE_VOITURES
	caisse.name = "Caisse"
	caisse.multimesh = mm
	caisse.material_override = materiau
	caisse.visibility_range_end = 260.0
	add_child(caisse)
	var details := Carrosserie.maille()
	details.name = "Details"
	details.mesh = _maillage_details(g)
	details.visibility_range_end = 260.0
	add_child(details)
	_simple = [caisse, details]
	habiller()
	obstacle = {"L": L, "W": W, "depasse": false}


## Pose la vraie carrosserie si elle est prête ; sinon, la caisse simple reste et `poser` réessaie.
func habiller() -> void:
	if carrosserie == null and PreparationPolice.prete(modele):
		carrosserie = CarrosseriePolice.new()
		add_child(carrosserie)
		carrosserie.preparer(modele, numero)
		y_rampe = PreparationPolice.livree(modele).rampe


func accorder_portee() -> void:
	for g in _simple:
		g.visibility_range_begin = CarrosseriePolice.portee() - Carrosserie.RECOUVREMENT


## Maillages simples d'un modèle (gardés en mémoire) : [caisse, détails].
static func maillages(id_modele: String) -> Array:
	var g := CarrosseriesVille.gabarit(Catalogues.voiture(id_modele))
	return [CarrosseriesVille.maillage(g), _maillage_details(g)]


static func _maillage_details(g: Dictionary) -> ArrayMesh:
	if _details.has(g.id):
		return _details[g.id]
	var bleu := Color("1d4fa8").srgb_to_linear()
	var noir := Color("1a1c20").srgb_to_linear()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = g.W * 0.5
	for c: float in [-1.0, 1.0]:
		_bande(st, g, c, 0.52, 0.74, g.L * 0.36, bleu)
		_bande(st, g, c, 0.78, 0.82, g.L * 0.3, bleu)
	Outils3D.st_boite(st, Vector3(0, g.H + 0.02, 0), Vector3(1.0, 0.04, 0.32), noir)
	Outils3D.st_boite(st, Vector3(-0.3, g.H + 0.09, 0), Vector3(0.36, 0.1, 0.24), Color(0.25, 0.01, 0.01))
	Outils3D.st_boite(st, Vector3(0.3, g.H + 0.09, 0), Vector3(0.36, 0.1, 0.24), Color(0.01, 0.04, 0.3))
	st.set_material(_materiau_details())
	var r: float = g.rayon_roue
	var roue := CarrosseriesVille.roue()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			st.append_from(roue, 0, Transform3D(Basis().scaled(Vector3(r * 0.7, r, r)), Vector3(sx * (hw - 0.13), r, sz * g.WB * 0.5)))
	_details[g.id] = st.commit()
	return _details[g.id]


## Bande collée au flanc du côté c, de y0 à y1, de -demi à +demi : elle en suit la largeur (la caisse se resserre aux deux
## bouts) et passe sous le bord du capot et du coffre.
static func _bande(st: SurfaceTool, g: Dictionary, c: float, y0: float, y1: float, demi: float, couleur: Color) -> void:
	var haut := y1
	for k in 13:
		haut = minf(haut, CarrosseriesVille.flanc(g, lerpf(-demi, demi, k / 12.0)).y - 0.005)
	var bas := y0 - (y1 - haut)
	st.set_color(couleur)
	st.set_normal(Vector3(c, 0, 0))
	st.set_uv(Vector2.ZERO)
	for k in 12:
		var q := []
		for z: float in [lerpf(-demi, demi, k / 12.0), lerpf(-demi, demi, (k + 1) / 12.0)]:
			var x := c * (CarrosseriesVille.flanc(g, z).x + 0.008)
			q.append_array([Vector3(x, bas, z), Vector3(x, haut, z)])
		for p: int in [0, 1, 2, 1, 3, 2]:
			st.add_vertex(q[p])


static func _materiau_details() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	return m


func poser() -> void:
	# dans le relief de la Montagne, la voiture suit la pente
	var f := Vector2(sin(ry), cos(ry)) * L * 0.3
	var av := RegionMontagne.hauteur(x + f.x, z + f.y)
	var ar := RegionMontagne.hauteur(x - f.x, z - f.y)
	hauteur = (av + ar) * 0.5
	global_transform = Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3.RIGHT, -atan2(av - ar, L * 0.6)), Vector3(x, hauteur, z))
	_animer()
	obstacle.x = x
	obstacle.z = z
	obstacle.ry = ry
	obstacle.v = v


func _animer() -> void:
	if carrosserie == null:
		if Engine.get_process_frames() % 8 == id % 8:      # une seule par image
			habiller()
		return
	var ici := Vector2(x, z)
	var pas := 0.0 if _place == Vector2.INF else (ici - _place).dot(Vector2(sin(ry), cos(ry)))
	_place = ici
	_frein = 12 if _allure - v > 0.03 else maxi(0, _frein - 1)
	_allure = v
	carrosserie.animer(pas if absf(pas) < 3.0 else 0.0, phys.steer if phys else 0.0, police.est_nuit() if police else false, _frein > 0)


## Avance selon la physique, contre les murs et les voitures ; un choc ne pousse que la voiture de police.
func deplacer() -> void:
	var p := phys
	collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
	var c := move_and_collide(Vector3(p.x - x, 0, p.z - z))
	if c:
		var n := c.get_normal()
		n.y = 0.0
		if n.length() > 0.01:
			n = n.normalized()
			var rc := c.get_position() - global_position
			p.impulsion(n.x, n.z, rc.x, rc.z, 0.1)
			move_and_collide(c.get_remainder().slide(n))
	collision_mask = 0
	p.x = global_position.x
	p.z = global_position.z
	x = p.x
	z = p.z
	ry = p.ry
	v = p.u


## Appelé par Voiture quand elle heurte cette voiture ; renvoie la vitesse du choc (m/s).
func choc_voiture(p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3) -> float:
	return police.choc(self, p, n, contact, centre)
