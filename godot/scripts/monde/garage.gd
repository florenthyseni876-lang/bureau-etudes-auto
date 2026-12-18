class_name Garage
extends Node3D
## Le Garage du Coin : bâtiment (murs, toit, grande porte sur la rue), enseigne, éclairage intérieur.
## L'aménagement (pont élévateur, comptoir, établi) est ajouté par `amenager()` (jalon 2).
## Coordonnées dans le monde (le nœud reste à l'origine) : emprise Ville.GARAGE.

const HAUTEUR := 5.2
const EPAISSEUR := 0.3
## Grande porte (côté rue, mur sud) : de x = 24,5 à 33,5.
const PORTE_X0 := 24.5
const PORTE_X1 := 33.5
const PORTE_H := 4.2
## Fenêtres du bureau (façade, à droite de la porte) : intervalles en x, de FEN_Y0 à FEN_Y1 en hauteur.
const FENETRES: Array[Vector2] = [Vector2(35.8, 38.8), Vector2(40.3, 43.3)]
const FEN_Y0 := 1.0
const FEN_Y1 := 2.6

## Centre du pont élévateur (aire marquée en jaune) ; la voiture y entre nez vers le fond (cap π).
const CENTRE_PONT := Vector3(28.2, 0.0, -26.2)
## Comptoir d'accueil (bureau, à droite de la porte) : le client se tient côté porte.
const COMPTOIR := Vector3(40.5, 0.0, -21.0)

## ═══ API d'accès pour les autres domaines (atelier, carrière, employés…) ═══
## Cap d'une voiture posée sur le pont principal (elle entre nez vers le fond du garage).
const CAP_PONT := PI

## Garages présents dans la scène, par identifiant de zone (voir Garage.de_zone).
static var par_zone := {}

var zone_id := "garage1"           ## identifiant de la zone (Monde.zone(id)) : garage1 = Garage du Coin
var lumieres: Array[Light3D] = []
var pont: PontElevateur            ## pont principal (le premier de `ponts`)
var ponts: Array[PontElevateur] = []
## Cour devant le garage (x, z) : la voiture du client y attend avant et après le travail.
var cour := Rect2()
## Où la voiture du client se gare dans la cour, et son cap.
var place_client_garee := Vector3.ZERO
var cap_client_gare := 0.0
## Où la voiture d'un client apparaît (dans la rue, à distance) et son cap de départ.
var depart_client := Vector3.ZERO
var cap_depart_client := 0.0
## Où le client attend pendant le travail (salle d'attente).
var attente_client := Vector3.ZERO
var comptoir: Node3D           ## point d'interaction du comptoir (dessus du comptoir)
var place_client: Vector3      ## où le client attend devant le comptoir
var etagere: Node3D            ## étagère des fournitures (huile, filtres)
var rangement_bac: Node3D      ## emplacement du bac de vidange quand on ne s'en sert pas
var interieur := Rect2()           ## zone intérieure (x, z) : ambiance étouffée, lumières
var mat_mur: ShaderMaterial
var mat_sol: ShaderMaterial
var jour_porte: SpotLight3D       ## lumière du jour qui entre par la grande porte
var horloge_h: Node3D             ## aiguilles de l'horloge murale (heure du jeu)
var horloge_m: Node3D


func _ready() -> void:
	par_zone[zone_id] = self
	_api_positions()
	var r := Ville.GARAGE
	interieur = Rect2(r.position + Vector2(EPAISSEUR, EPAISSEUR), r.size - Vector2(EPAISSEUR, EPAISSEUR) * 2.0)
	# matériaux procéduraux : béton taché d'huile au sol, carrelage et peinture aux murs
	mat_mur = ShaderMaterial.new()
	mat_mur.shader = preload("res://scripts/monde/mur_atelier.gdshader")
	mat_sol = ShaderMaterial.new()
	mat_sol.shader = preload("res://scripts/monde/sol_atelier.gdshader")
	_batiment()
	_enseigne()
	_eclairage()
	_amenager()
	# murs, comptoir, établi, décor : un maillage par matériau (le pont, animé, reste à part)
	Outils3D.fusionner(self, [pont, horloge_h, horloge_m])


func _batiment() -> void:
	var r := Ville.GARAGE
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y      # fond (nord)
	var z1 := r.end.y           # façade (sud, côté rue)
	var e := EPAISSEUR
	var h := HAUTEUR
	var mat_bardage := StandardMaterial3D.new()
	mat_bardage.albedo_color = Color(0.36, 0.42, 0.48)
	mat_bardage.roughness = 0.55
	mat_bardage.metallic = 0.35
	var murs := Node3D.new()
	murs.name = "MursGarage"
	add_child(murs)
	# sol intérieur (béton), légèrement au-dessus de la ville pour éviter le scintillement
	Outils3D.boite(self, Vector3(r.size.x - 2 * e, 0.02, r.size.y - 2 * e), Vector3(r.get_center().x, 0.01, r.get_center().y), mat_sol, "SolGarage")
	# murs : fond, côtés, façade (avec la grande porte) ; [taille, centre, normale vers l'extérieur]
	var pieces := [
		[Vector3(r.size.x, h, e), Vector3(r.get_center().x, h * 0.5, z0 + e * 0.5), Vector3(0, 0, -1)],
		[Vector3(e, h, r.size.y), Vector3(x0 + e * 0.5, h * 0.5, r.get_center().y), Vector3(-1, 0, 0)],
		[Vector3(e, h, r.size.y), Vector3(x1 - e * 0.5, h * 0.5, r.get_center().y), Vector3(1, 0, 0)],
		[Vector3(PORTE_X0 - x0, h, e), Vector3((x0 + PORTE_X0) * 0.5, h * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
		# façade à droite de la porte, percée de deux fenêtres de bureau (allège, linteau, trumeaux)
		[Vector3(x1 - PORTE_X1, FEN_Y0, e), Vector3((PORTE_X1 + x1) * 0.5, FEN_Y0 * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
		[Vector3(x1 - PORTE_X1, h - FEN_Y1, e), Vector3((PORTE_X1 + x1) * 0.5, (h + FEN_Y1) * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
		[Vector3(FENETRES[0].x - PORTE_X1, FEN_Y1 - FEN_Y0, e), Vector3((PORTE_X1 + FENETRES[0].x) * 0.5, (FEN_Y0 + FEN_Y1) * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
		[Vector3(FENETRES[1].x - FENETRES[0].y, FEN_Y1 - FEN_Y0, e), Vector3((FENETRES[0].y + FENETRES[1].x) * 0.5, (FEN_Y0 + FEN_Y1) * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
		[Vector3(x1 - FENETRES[1].y, FEN_Y1 - FEN_Y0, e), Vector3((FENETRES[1].y + x1) * 0.5, (FEN_Y0 + FEN_Y1) * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
		[Vector3(PORTE_X1 - PORTE_X0, h - PORTE_H, e), Vector3((PORTE_X0 + PORTE_X1) * 0.5, (h + PORTE_H) * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
	]
	for i in pieces.size():
		var taille: Vector3 = pieces[i][0]
		var pos: Vector3 = pieces[i][1]
		var n: Vector3 = pieces[i][2]
		# mur clair à l'intérieur, fine peau de bardage métallique à l'extérieur
		var mur := Outils3D.boite(self, taille, pos, mat_mur)
		mur.name = "Mur%d" % i
		var peau := taille * (Vector3.ONE - n.abs()) + n.abs() * 0.04
		Outils3D.boite(self, peau, pos + n * (e * 0.5 + 0.02), mat_bardage).name = "Bardage%d" % i
		Outils3D.mur(murs, taille, pos)
	# les fenêtres arrêtent le piéton (vitre) : une seule boîte de collision pour la partie vitrée
	Outils3D.mur(murs, Vector3(FENETRES[1].y - FENETRES[0].x, FEN_Y1 - FEN_Y0, e), Vector3((FENETRES[0].x + FENETRES[1].y) * 0.5, (FEN_Y0 + FEN_Y1) * 0.5, z1 - e * 0.5))
	# toit (pente légère cachée par un acrotère) et plafond
	var toit := Outils3D.boite(self, Vector3(r.size.x + 0.4, 0.25, r.size.y + 0.4), Vector3(r.get_center().x, h + 0.12, r.get_center().y), Outils3D.materiau(Color(0.25, 0.26, 0.28), 0.8))
	toit.name = "Toit"
	Outils3D.boite(self, Vector3(r.size.x - 2 * e, 0.05, r.size.y - 2 * e), Vector3(r.get_center().x, h - 0.03, r.get_center().y), Outils3D.materiau(Color(0.9, 0.9, 0.88), 0.9), "Plafond")
	# encadrement de la porte (bande jaune et noire de sécurité en haut)
	var mat_jaune := Outils3D.materiau(Color(0.95, 0.72, 0.1), 0.6)
	Outils3D.boite(self, Vector3(PORTE_X1 - PORTE_X0, 0.25, 0.34), Vector3((PORTE_X0 + PORTE_X1) * 0.5, PORTE_H + 0.12, z1 - e * 0.5), mat_jaune)
	for x: float in [PORTE_X0, PORTE_X1]:
		Outils3D.boite(self, Vector3(0.2, PORTE_H, 0.34), Vector3(x, PORTE_H * 0.5, z1 - e * 0.5), mat_jaune)
	# porte sectionnelle relevée : panneaux nervurés sous le plafond, rails verticaux et horizontaux
	var mat_porte := Outils3D.materiau(Color(0.72, 0.74, 0.76), 0.45, 0.5)
	var mat_rail := Outils3D.materiau(Color(0.35, 0.37, 0.4), 0.4, 0.7)
	var largeur := PORTE_X1 - PORTE_X0 - 0.3
	var cx := (PORTE_X0 + PORTE_X1) * 0.5
	for k in 7:
		Outils3D.boite(self, Vector3(largeur, 0.05, 0.52), Vector3(cx, PORTE_H + 0.18, z1 - 0.65 - k * 0.55), mat_porte)
		Outils3D.boite(self, Vector3(largeur, 0.03, 0.04), Vector3(cx, PORTE_H + 0.14, z1 - 0.9 - k * 0.55), mat_rail)
	for x: float in [PORTE_X0 + 0.18, PORTE_X1 - 0.18]:
		Outils3D.boite(self, Vector3(0.06, PORTE_H, 0.08), Vector3(x, PORTE_H * 0.5, z1 - e - 0.06), mat_rail)
		Outils3D.boite(self, Vector3(0.06, 0.08, 4.2), Vector3(x, PORTE_H + 0.2, z1 - 2.3), mat_rail)
	Outils3D.boite(self, Vector3(0.3, 0.25, 0.4), Vector3(cx, PORTE_H + 0.45, z1 - 4.5), Outils3D.materiau(Color(0.2, 0.21, 0.22), 0.6))   # moteur de porte
	# fenêtres de bureau : vraies vitres (on voit la rue), cadres aluminium, appuis
	var mat_vitre := StandardMaterial3D.new()
	mat_vitre.albedo_color = Color(0.75, 0.85, 0.9, 0.18)
	mat_vitre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_vitre.metallic = 0.3
	mat_vitre.roughness = 0.03
	mat_vitre.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_cadre := Outils3D.materiau(Color(0.62, 0.64, 0.66), 0.35, 0.8)
	for f: Vector2 in FENETRES:
		var c := Vector3((f.x + f.y) * 0.5, (FEN_Y0 + FEN_Y1) * 0.5, z1 - e * 0.5)
		var vitre := Outils3D.boite(self, Vector3(f.y - f.x, FEN_Y1 - FEN_Y0, 0.02), c, mat_vitre)
		vitre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vitre.name = "Vitre"
		for y: float in [FEN_Y0, FEN_Y1]:
			Outils3D.boite(self, Vector3(f.y - f.x + 0.1, 0.06, e + 0.04), Vector3(c.x, y, c.z), mat_cadre)
		for x: float in [f.x, f.y, (f.x + f.y) * 0.5]:
			Outils3D.boite(self, Vector3(0.06, FEN_Y1 - FEN_Y0, e + 0.04), Vector3(x, c.y, c.z), mat_cadre)
		Outils3D.boite(self, Vector3(f.y - f.x + 0.2, 0.04, 0.3), Vector3(c.x, FEN_Y0 - 0.02, z1 - e - 0.1), Outils3D.materiau(Color(0.85, 0.84, 0.8), 0.6))


func _enseigne() -> void:
	var z1 := Ville.GARAGE.end.y
	var panneau := Outils3D.boite(self, Vector3(9.0, 1.0, 0.15), Vector3(29.0, HAUTEUR - 0.05, z1 + 0.1), Outils3D.materiau(Color(0.12, 0.22, 0.4), 0.5))
	panneau.name = "Enseigne"
	var texte := Label3D.new()
	texte.text = "GARAGE DU COIN"
	texte.font_size = 96
	texte.pixel_size = 0.006
	texte.outline_size = 0
	texte.modulate = Color(1.0, 0.95, 0.85)
	texte.position = Vector3(29.0, HAUTEUR - 0.05, z1 + 0.19)
	texte.rotation.y = 0.0
	texte.shaded = false
	add_child(texte)
	var sous := Label3D.new()
	sous.text = "Mécanique · Entretien · Vidange"
	sous.font_size = 48
	sous.pixel_size = 0.006
	sous.modulate = Color(0.95, 0.72, 0.1)
	sous.position = Vector3(40.0, 3.25, z1 + 0.19)
	add_child(sous)


func _eclairage() -> void:
	# réglettes (néons) au plafond : boîtier, tube lumineux ; lumières réelles, celles du pont avec ombres (qualité haute)
	var mat_neon := Outils3D.materiau(Color(0.95, 0.97, 1.0), 0.3, 0.0, 4.0)
	var mat_boitier := Outils3D.materiau(Color(0.75, 0.76, 0.78), 0.5, 0.3)
	for x: float in [27.5, 33.5, 40.0]:
		for z: float in [-29.0, -21.5]:
			Outils3D.boite(self, Vector3(0.26, 0.08, 2.5), Vector3(x, HAUTEUR - 0.1, z), mat_boitier)
			Outils3D.boite(self, Vector3(0.12, 0.04, 2.36), Vector3(x, HAUTEUR - 0.16, z), mat_neon)
			# au-dessus du pont : projecteurs vers le bas avec ombres (une seule passe d'ombre, contrairement à une
			# lumière omnidirectionnelle qui en demande six) ; ailleurs, lumières omnidirectionnelles sans ombre
			var l: Light3D
			if x < 30.0:
				var sp := SpotLight3D.new()
				sp.spot_range = 9.0
				sp.spot_angle = 70.0
				sp.spot_attenuation = 0.6
				sp.rotation_degrees = Vector3(-90, 0, 0)
				sp.shadow_enabled = true
				sp.set_meta("ombre", true)
				l = sp
			else:
				var om := OmniLight3D.new()
				om.omni_range = 9.0
				om.omni_attenuation = 1.2
				om.shadow_enabled = false
				om.set_meta("ombre", false)
				l = om
			l.position = Vector3(x, HAUTEUR - 0.3, z)
			l.light_energy = 1.5
			l.light_color = Color(0.96, 0.98, 1.0)
			l.distance_fade_enabled = true
			l.distance_fade_begin = 50.0
			l.distance_fade_length = 15.0
			add_child(l)
			lumieres.append(l)
	# lumière du jour qui entre par la grande porte (tache claire sur le sol, réglée par l'heure)
	jour_porte = SpotLight3D.new()
	jour_porte.name = "JourPorte"
	var depart := Vector3((PORTE_X0 + PORTE_X1) * 0.5, 6.5, Ville.GARAGE.end.y + 5.0)
	add_child(jour_porte)
	jour_porte.look_at_from_position(depart, Vector3((PORTE_X0 + PORTE_X1) * 0.5, 0.0, Ville.GARAGE.end.y - 5.0), Vector3.UP)
	jour_porte.spot_range = 22.0
	jour_porte.spot_angle = 28.0
	jour_porte.light_color = Color(1.0, 0.96, 0.88)
	jour_porte.light_energy = 3.0
	jour_porte.shadow_enabled = true


## Lumière du jour par la porte (0 la nuit, 1 en plein jour) ; ombres selon la qualité, et seulement si la caméra est
## dans le garage ou devant (depuis la rue, ces ombres coûteraient des passes de rendu sans se voir).
func regler_jour(jour: float, qualite: int, camera: Vector3) -> void:
	var r := Ville.GARAGE.grow(6.0)
	var proche := r.has_point(Vector2(camera.x, camera.z))
	jour_porte.light_energy = 3.0 * jour
	jour_porte.visible = jour > 0.05
	jour_porte.shadow_enabled = qualite >= 1 and proche
	for l in lumieres:
		l.shadow_enabled = bool(l.get_meta("ombre", false)) and qualite >= 2 and proche


# ═══════════ Aménagement : pont, comptoir, établi, étagère, décor ═══════════

func _amenager() -> void:
	pont = PontElevateur.new()
	pont.name = "Pont"
	pont.position = CENTRE_PONT
	add_child(pont)
	ponts = [pont]
	_comptoir()
	_etabli()
	_etagere()
	_decor()


func _comptoir() -> void:
	var c := COMPTOIR
	var murs := Node3D.new()
	murs.name = "CollisionsComptoir"
	add_child(murs)
	var mat_bois := Outils3D.materiau(Color(0.55, 0.38, 0.24), 0.6)
	var mat_facade := Outils3D.materiau(Color(0.16, 0.3, 0.52), 0.5)
	# comptoir en L : long côté parallèle à la façade
	Outils3D.boite(self, Vector3(4.0, 1.0, 0.6), c + Vector3(0, 0.5, 0), mat_facade).name = "Comptoir"
	Outils3D.boite(self, Vector3(4.1, 0.05, 0.75), c + Vector3(0, 1.03, 0), mat_bois)
	Outils3D.boite(self, Vector3(0.6, 1.0, 1.6), c + Vector3(2.3, 0.5, -0.5), mat_facade)
	Outils3D.boite(self, Vector3(0.75, 0.05, 1.7), c + Vector3(2.3, 1.03, -0.5), mat_bois)
	Outils3D.mur(murs, Vector3(4.0, 1.1, 0.6), c + Vector3(0, 0.55, 0))
	Outils3D.mur(murs, Vector3(0.6, 1.1, 1.6), c + Vector3(2.3, 0.55, -0.5))
	# caisse enregistreuse, écran, sonnette, porte-documents
	var mat_noir := Outils3D.materiau(Color(0.08, 0.08, 0.09), 0.5)
	Outils3D.boite(self, Vector3(0.4, 0.15, 0.35), c + Vector3(-1.2, 1.13, -0.05), mat_noir).name = "Caisse"
	var ecran := Outils3D.boite(self, Vector3(0.5, 0.32, 0.03), c + Vector3(0.6, 1.35, -0.15), mat_noir)
	ecran.rotation.y = PI
	Outils3D.boite(self, Vector3(0.46, 0.27, 0.01), c + Vector3(0.6, 1.35, -0.135), Outils3D.materiau(Color(0.3, 0.5, 0.75), 0.3, 0.0, 0.9))
	Outils3D.cylindre(self, 0.04, 0.03, c + Vector3(-0.3, 1.07, 0.15), Outils3D.materiau(Color(0.8, 0.75, 0.5), 0.2, 0.9), 12)
	Outils3D.boite(self, Vector3(0.3, 0.02, 0.22), c + Vector3(1.4, 1.065, 0.1), Outils3D.materiau(Color(0.95, 0.95, 0.92), 0.8))
	comptoir = Node3D.new()
	comptoir.name = "PointComptoir"
	comptoir.position = c + Vector3(-0.3, 1.15, 0.0)
	add_child(comptoir)
	place_client = c + Vector3(-0.3, 0.0, 1.1)
	_accueil()


## Coin accueil du bureau : tableau des tarifs lisible, horloge, affiches, chaises d'attente, table basse, plante,
## machine à café, présentoir d'huiles. Rien de marque : des aplats de couleur et du texte en français.
func _accueil() -> void:
	var mur_est := Ville.GARAGE.end.x - EPAISSEUR
	var facade := Ville.GARAGE.end.y - EPAISSEUR
	# tableau des tarifs sur le mur est, face au comptoir (lisible à 3 m)
	var tableau := Vector3(mur_est - 0.02, 1.95, -21.2)
	Outils3D.boite(self, Vector3(0.03, 1.15, 1.7), tableau, Outils3D.materiau(Color(0.12, 0.16, 0.22), 0.6))
	Outils3D.boite(self, Vector3(0.035, 1.21, 1.76), tableau + Vector3(0.005, 0, 0), Outils3D.materiau(Color(0.62, 0.64, 0.66), 0.35, 0.8))
	var titre := _texte("NOS TARIFS", 46, Color(0.98, 0.75, 0.2))
	titre.position = tableau + Vector3(-0.03, 0.42, 0)
	titre.rotation.y = -PI * 0.5
	var lignes := _texte("Vidange + filtre   83 €\nPlaquettes avant   125 €\nBatterie   140 €\nMain-d'œuvre   62 €/h", 34, Color(0.95, 0.95, 0.92))
	lignes.position = tableau + Vector3(-0.03, -0.1, 0)
	lignes.rotation.y = -PI * 0.5
	# horloge murale au-dessus des fenêtres (aiguilles à l'heure du jeu)
	var h := Vector3(39.55, 3.35, facade - 0.04)
	var cadran := Outils3D.cylindre(self, 0.22, 0.04, h, Outils3D.materiau(Color(0.95, 0.95, 0.93), 0.6), 24)
	cadran.rotation.x = PI * 0.5
	var lunette := MeshInstance3D.new()
	var tore := TorusMesh.new()
	tore.inner_radius = 0.21
	tore.outer_radius = 0.24
	lunette.mesh = tore
	lunette.material_override = Outils3D.materiau(Color(0.15, 0.15, 0.16), 0.4, 0.5)
	lunette.position = h
	lunette.rotation.x = PI * 0.5
	add_child(lunette)
	for k in 12:
		var a := TAU * k / 12.0
		Outils3D.boite(self, Vector3(0.015, 0.04 if k % 3 == 0 else 0.02, 0.01), h + Vector3(sin(a) * 0.17, cos(a) * 0.17, -0.025), Outils3D.materiau(Color(0.1, 0.1, 0.1), 0.5)).rotation.z = -a
	horloge_h = Node3D.new()
	horloge_h.position = h + Vector3(0, 0, -0.03)
	add_child(horloge_h)
	Outils3D.boite(horloge_h, Vector3(0.02, 0.11, 0.008), Vector3(0, 0.045, 0), Outils3D.materiau(Color(0.08, 0.08, 0.08), 0.5))
	horloge_m = Node3D.new()
	horloge_m.position = h + Vector3(0, 0, -0.036)
	add_child(horloge_m)
	Outils3D.boite(horloge_m, Vector3(0.012, 0.16, 0.008), Vector3(0, 0.07, 0), Outils3D.materiau(Color(0.08, 0.08, 0.08), 0.5))
	# affiches (aplats colorés et titres en français)
	for af: Array in [[Vector3(45.6, 2.0, -27.5), "ENTRETIEN\nRÉVISION", Color(0.18, 0.42, 0.7)], [Vector3(45.6, 2.0, -24.6), "PNEUS\nÉTÉ · HIVER", Color(0.75, 0.28, 0.15)]]:
		var pos: Vector3 = af[0]
		Outils3D.boite(self, Vector3(0.02, 1.0, 0.72), pos, Outils3D.materiau(af[2], 0.8))
		Outils3D.boite(self, Vector3(0.021, 0.42, 0.6), pos + Vector3(0, -0.2, 0), Outils3D.materiau(Color(0.95, 0.93, 0.86), 0.8))
		var t := _texte(af[1], 26, Color(1, 1, 1))
		t.position = pos + Vector3(-0.02, 0.25, 0)
		t.rotation.y = -PI * 0.5
	# coin d'attente côté vitrine : trois chaises, table basse avec revues, plante
	var mat_chaise := Outils3D.materiau(Color(0.15, 0.32, 0.55), 0.6)
	var mat_pied := Outils3D.materiau(Color(0.55, 0.57, 0.6), 0.35, 0.8)
	for k in 3:
		var c := Vector3(36.4 + k * 0.62, 0.0, facade - 0.55)
		Outils3D.boite(self, Vector3(0.5, 0.06, 0.48), c + Vector3(0, 0.46, 0), mat_chaise)
		Outils3D.boite(self, Vector3(0.5, 0.5, 0.06), c + Vector3(0, 0.74, 0.22), mat_chaise)
		for dx: float in [-0.21, 0.21]:
			Outils3D.boite(self, Vector3(0.03, 0.44, 0.42), c + Vector3(dx, 0.22, 0), mat_pied)
	var table := Vector3(37.0, 0.0, facade - 1.4)
	Outils3D.boite(self, Vector3(0.9, 0.04, 0.5), table + Vector3(0, 0.42, 0), Outils3D.materiau(Color(0.55, 0.4, 0.26), 0.5))
	Outils3D.boite(self, Vector3(0.8, 0.4, 0.4), table + Vector3(0, 0.2, 0), mat_pied)
	for k in 3:
		var revue := Outils3D.boite(self, Vector3(0.21, 0.012, 0.29), table + Vector3(-0.2 + k * 0.18, 0.447 + k * 0.012, 0.02), Outils3D.materiau([Color(0.85, 0.2, 0.15), Color(0.2, 0.5, 0.75), Color(0.9, 0.8, 0.3)][k], 0.7))
		revue.rotation.y = 0.3 * (k - 1)
	var plante := Vector3(44.9, 0.0, facade - 0.6)
	Outils3D.cylindre(self, 0.2, 0.42, plante + Vector3(0, 0.21, 0), Outils3D.materiau(Color(0.75, 0.45, 0.3), 0.8), 14)
	var feuilles := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.95
	sm.radial_segments = 10
	sm.rings = 6
	feuilles.mesh = sm
	feuilles.material_override = Outils3D.materiau(Color(0.18, 0.38, 0.16), 0.9)
	feuilles.position = plante + Vector3(0, 0.92, 0)
	add_child(feuilles)
	# machine à café et présentoir d'huiles (bidons colorés)
	var cafe := Vector3(45.3, 0.0, -18.6)
	Outils3D.boite(self, Vector3(0.6, 1.0, 0.5), cafe + Vector3(0, 0.5, 0), Outils3D.materiau(Color(0.3, 0.3, 0.32), 0.5, 0.3))
	Outils3D.boite(self, Vector3(0.5, 0.45, 0.45), cafe + Vector3(0, 1.25, 0), Outils3D.materiau(Color(0.12, 0.12, 0.13), 0.4, 0.4))
	Outils3D.boite(self, Vector3(0.02, 0.18, 0.28), cafe + Vector3(-0.26, 1.3, 0), Outils3D.materiau(Color(0.9, 0.55, 0.2), 0.4, 0.0, 0.6))
	var pres := Vector3(43.9, 0.0, facade - 0.35)
	Outils3D.boite(self, Vector3(0.9, 1.3, 0.35), pres + Vector3(0, 0.65, 0), Outils3D.materiau(Color(0.85, 0.85, 0.83), 0.6))
	var couleurs := [Color(0.95, 0.72, 0.1), Color(0.15, 0.4, 0.75), Color(0.2, 0.55, 0.3), Color(0.8, 0.2, 0.15)]
	for etage in 3:
		for k in 5:
			Outils3D.boite(self, Vector3(0.12, 0.22, 0.09), pres + Vector3(-0.32 + k * 0.16, 0.42 + etage * 0.36, -0.05), Outils3D.materiau(couleurs[(k + etage) % 4], 0.45))


func _texte(t: String, taille: int, couleur: Color) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = taille
	l.pixel_size = 0.0045
	l.modulate = couleur
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	add_child(l)
	return l


func _process(_delta: float) -> void:
	if horloge_h:
		horloge_h.rotation.z = -TAU * fmod(Partie.minute / 720.0, 1.0)
		horloge_m.rotation.z = -TAU * fmod(Partie.minute / 60.0, 1.0)


func _etabli() -> void:
	var x0 := Ville.GARAGE.position.x + EPAISSEUR
	var murs := Node3D.new()
	murs.name = "CollisionsEtabli"
	add_child(murs)
	var mat_metal := Outils3D.materiau(Color(0.35, 0.37, 0.4), 0.5, 0.6)
	# établi le long du mur ouest
	var c := Vector3(x0 + 0.4, 0.0, -24.0)
	Outils3D.boite(self, Vector3(0.75, 0.06, 3.2), c + Vector3(0, 0.92, 0), Outils3D.materiau(Color(0.5, 0.36, 0.22), 0.7)).name = "Etabli"
	for dz: float in [-1.5, 1.5]:
		Outils3D.boite(self, Vector3(0.7, 0.9, 0.06), c + Vector3(0, 0.45, dz), mat_metal)
	Outils3D.boite(self, Vector3(0.65, 0.04, 3.0), c + Vector3(0, 0.25, 0), mat_metal)
	Outils3D.mur(murs, Vector3(0.75, 1.0, 3.2), c + Vector3(0, 0.5, 0))
	# panneau perforé avec outils (silhouettes)
	Outils3D.boite(self, Vector3(0.03, 1.1, 3.0), Vector3(x0 + 0.02, 1.75, -24.0), Outils3D.materiau(Color(0.75, 0.7, 0.6), 0.9))
	var mat_outil := Outils3D.materiau(Color(0.2, 0.22, 0.25), 0.4, 0.7)
	for k in 9:
		var o := Outils3D.boite(self, Vector3(0.04, 0.3 + 0.05 * (k % 3), 0.05), Vector3(x0 + 0.06, 1.75, -25.2 + k * 0.3), mat_outil)
		o.rotation.x = 0.2 * (k % 2)
	# servante (chariot à outils rouge)
	var sv := Vector3(x0 + 1.6, 0.0, -21.6)
	Outils3D.boite(self, Vector3(0.5, 0.85, 0.8), sv + Vector3(0, 0.52, 0), Outils3D.materiau(Color(0.75, 0.1, 0.08), 0.4, 0.3)).name = "Servante"
	for k in 5:
		Outils3D.boite(self, Vector3(0.02, 0.012, 0.6), sv + Vector3(0.26, 0.3 + k * 0.15, 0), mat_metal)
	Outils3D.mur(murs, Vector3(0.5, 1.0, 0.8), sv + Vector3(0, 0.5, 0))
	rangement_bac = Node3D.new()
	rangement_bac.name = "RangementBac"
	rangement_bac.position = Vector3(x0 + 1.4, 0.0, -27.2)
	add_child(rangement_bac)


func _etagere() -> void:
	# étagère des fournitures contre le mur du fond : bidons d'huile, filtres neufs en boîte
	var z0 := Ville.GARAGE.position.y + EPAISSEUR
	var c := Vector3(35.5, 0.0, z0 + 0.3)
	var mat_metal := Outils3D.materiau(Color(0.45, 0.47, 0.5), 0.5, 0.5)
	var murs := Node3D.new()
	murs.name = "CollisionsEtagere"
	add_child(murs)
	for k in 4:
		Outils3D.boite(self, Vector3(2.4, 0.03, 0.5), c + Vector3(0, 0.3 + k * 0.55, 0), mat_metal)
	for dx: float in [-1.18, 1.18]:
		Outils3D.boite(self, Vector3(0.04, 2.1, 0.5), c + Vector3(dx, 1.05, 0), mat_metal)
	Outils3D.mur(murs, Vector3(2.4, 2.1, 0.5), c + Vector3(0, 1.05, 0))
	var bidons: Array = []
	var boites: Array = []
	for k in 10:
		bidons.append(Transform3D(Basis(), c + Vector3(-1.0 + k * 0.21, 0.3 + 0.55 + 0.14, 0.02)))
	for k in 8:
		boites.append(Transform3D(Basis(), c + Vector3(-0.95 + k * 0.26, 0.3 + 1.1 + 0.07, 0.0)))
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.26, 0.1)
	Outils3D.multimesh(self, bm, bidons, Outils3D.materiau(Color(0.95, 0.75, 0.1), 0.5), [], 40.0).name = "Bidons"
	var fm := BoxMesh.new()
	fm.size = Vector3(0.12, 0.12, 0.12)
	Outils3D.multimesh(self, fm, boites, Outils3D.materiau(Color(0.15, 0.35, 0.7), 0.6), [], 40.0).name = "BoitesFiltres"
	etagere = Node3D.new()
	etagere.name = "PointEtagere"
	etagere.position = c + Vector3(0, 1.1, 0.25)
	add_child(etagere)


func _decor() -> void:
	# pile de pneus, extincteur, compresseur, fût d'huile usagée
	var mat_pneu := Outils3D.materiau(Color(0.06, 0.06, 0.065), 0.9)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.2
	tm.outer_radius = 0.33
	tm.rings = 16
	tm.ring_segments = 8
	var piles: Array = []
	for p: Vector3 in [Vector3(44.6, 0, -31.8), Vector3(44.6, 0, -31.0)]:
		for k in 5:
			piles.append(Transform3D(Basis().scaled(Vector3(1, 1.5, 1)), p + Vector3(0, 0.1 + k * 0.2, 0)))
	Outils3D.multimesh(self, tm, piles, mat_pneu, [], 40.0).name = "Pneus"
	Outils3D.cylindre(self, 0.09, 0.55, Vector3(Ville.GARAGE.position.x + 0.5, 0.3, -17.0), Outils3D.materiau(Color(0.85, 0.08, 0.06), 0.4), 12).name = "Extincteur"
	Outils3D.cylindre(self, 0.3, 0.9, Vector3(Ville.GARAGE.position.x + 0.7, 0.45, -31.6), Outils3D.materiau(Color(0.2, 0.3, 0.2), 0.6, 0.3), 16).name = "FutHuileUsagee"
	Outils3D.boite(self, Vector3(0.6, 0.7, 0.4), Vector3(33.5, 0.35, -32.6), Outils3D.materiau(Color(0.2, 0.45, 0.25), 0.5, 0.3)).name = "Compresseur"
	# désordre crédible : chiffons, bidons entamés, seau, cric rouleur, chariot-planche, cartons, tuyau d'air, flaque sous le fût
	var x0 := Ville.GARAGE.position.x + EPAISSEUR
	for c: Array in [[Vector3(x0 + 0.55, 0.96, -23.1), Color(0.8, 0.15, 0.12)], [Vector3(x0 + 0.3, 0.96, -25.2), Color(0.9, 0.9, 0.86)], [Vector3(26.0, 0.03, -21.0), Color(0.75, 0.2, 0.15)]]:
		var chiffon := Outils3D.boite(self, Vector3(0.28, 0.025, 0.22), c[0], Outils3D.materiau(c[1], 0.95))
		chiffon.rotation = Vector3(0.05, randf_range(-0.8, 0.8), 0.04)
	for c: Array in [[Vector3(x0 + 0.5, 1.07, -24.6), Color(0.95, 0.72, 0.1)], [Vector3(x0 + 0.62, 1.07, -24.35), Color(0.15, 0.4, 0.75)], [Vector3(x0 + 0.25, 0.14, -22.6), Color(0.2, 0.2, 0.22)]]:
		Outils3D.boite(self, Vector3(0.16, 0.26, 0.1), c[0], Outils3D.materiau(c[1], 0.5))
	Outils3D.cylindre(self, 0.16, 0.3, Vector3(32.4, 0.15, -31.9), Outils3D.materiau(Color(0.25, 0.45, 0.7), 0.5), 14)   # seau
	var cric := Vector3(32.6, 0.0, -24.0)
	Outils3D.boite(self, Vector3(0.32, 0.14, 0.75), cric + Vector3(0, 0.12, 0), Outils3D.materiau(Color(0.8, 0.12, 0.08), 0.45, 0.3))
	var manche := Outils3D.boite(self, Vector3(0.04, 0.04, 1.1), cric + Vector3(0, 0.45, 0.75), Outils3D.materiau(Color(0.15, 0.15, 0.16), 0.5, 0.5))
	manche.rotation.x = 0.6
	Outils3D.boite(self, Vector3(0.45, 0.05, 1.0), Vector3(24.6, 0.09, -30.6), Outils3D.materiau(Color(0.2, 0.2, 0.22), 0.6))   # chariot-planche
	for k in 3:
		var carton := Outils3D.boite(self, Vector3(0.5, 0.35, 0.4), Vector3(38.0 + k * 0.1, 0.18 + k * 0.35, -32.6), Outils3D.materiau(Color(0.62, 0.48, 0.3), 0.9))
		carton.rotation.y = 0.15 * (k - 1)
	var tuyau := Outils3D.cylindre(self, 0.012, 3.0, Vector3(33.0, 0.015, -30.9), Outils3D.materiau(Color(0.85, 0.2, 0.1), 0.6), 6)
	tuyau.rotation = Vector3(0, 0.5, PI * 0.5)
	var enrouleur := Outils3D.cylindre(self, 0.22, 0.12, Vector3(Ville.GARAGE.end.x - EPAISSEUR - 0.08, 2.4, -29.5), Outils3D.materiau(Color(0.85, 0.2, 0.1), 0.6), 16)
	enrouleur.rotation.z = PI * 0.5
	# affiche murale (aplats de couleur, sans marque)
	Outils3D.boite(self, Vector3(1.2, 0.8, 0.02), Vector3(31.0, 2.6, Ville.GARAGE.position.y + EPAISSEUR + 0.01), Outils3D.materiau(Color(0.85, 0.3, 0.15), 0.8))
	Outils3D.boite(self, Vector3(0.9, 0.3, 0.025), Vector3(31.0, 2.5, Ville.GARAGE.position.y + EPAISSEUR + 0.015), Outils3D.materiau(Color(0.95, 0.9, 0.75), 0.8))


## Garage d'une zone ("garage1"…), ou null s'il n'est pas dans la scène.
static func de_zone(id: String) -> Garage:
	var g: Variant = par_zone.get(id)
	return g if is_instance_valid(g) else null


## Positions de l'API (prototype : garage au nord de la rue principale, porte au sud).
func _api_positions() -> void:
	cour = Ville.COUR
	place_client_garee = Vector3(31.5, 0, -12.6)
	cap_client_gare = PI
	depart_client = Vector3(95.0, 0, -Ville.VOIE)
	cap_depart_client = -PI * 0.5
	attente_client = Vector3(38.5, 0, -17.2)


## Points à suivre (ConducteurAuto) de `depart_client` jusqu'à `place_client_garee` (dernier point compris).
func chemin_arrivee() -> Array[Vector3]:
	return [Vector3(44.0, 0, -Ville.VOIE), Vector3(36.0, 0, -3.2), Vector3(32.2, 0, -7.5), place_client_garee]


## Points pour quitter le garage depuis `depuis` (voiture dans la cour) jusqu'à la sortie du quartier.
func chemin_depart(depuis: Vector3) -> Array[Vector3]:
	var p := depuis
	return [p + Vector3(0, 0, 4.0), Vector3(p.x + 4.0, 0, -3.0), Vector3(p.x + 14.0, 0, Ville.VOIE), Vector3(155.0, 0, Ville.VOIE)]


## Points pour amener une voiture de la cour sur le pont i (dernier point : centre du pont, à 10 cm près).
func chemin_vers_pont(i: int = 0) -> Array[Vector3]:
	var c := ponts[i].global_position if i < ponts.size() else CENTRE_PONT
	return [Vector3(c.x + 1.2, 0, -17.0), Vector3(c.x, 0, c.z + 3.0), Vector3(c.x, 0, c.z + 0.1)]


## Point de départ dans la rue, aligné sur le pont i, pour y entrer en ligne droite (cap CAP_PONT).
func approche_pont(i: int = 0) -> Vector3:
	var c := ponts[i].global_position if i < ponts.size() else CENTRE_PONT
	return Vector3(c.x, 0, -8.0)


## Le joueur (ou la caméra) est-il dans le garage ?
func contient(p: Vector3) -> bool:
	return interieur.has_point(Vector2(p.x, p.z)) and p.y < HAUTEUR
