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

## Centre du pont élévateur (aire marquée en jaune) ; la voiture y entre nez vers le fond (cap π).
const CENTRE_PONT := Vector3(28.2, 0.0, -26.2)
## Comptoir d'accueil (bureau, à droite de la porte) : le client se tient côté porte.
const COMPTOIR := Vector3(40.5, 0.0, -21.0)

var lumieres: Array[Light3D] = []
var pont: PontElevateur
var comptoir: Node3D           ## point d'interaction du comptoir (dessus du comptoir)
var place_client: Vector3      ## où le client attend devant le comptoir
var etagere: Node3D            ## étagère des fournitures (huile, filtres)
var rangement_bac: Node3D      ## emplacement du bac de vidange quand on ne s'en sert pas
var interieur := Rect2()           ## zone intérieure (x, z) : ambiance étouffée, lumières
var mat_mur: StandardMaterial3D
var mat_sol: StandardMaterial3D


func _ready() -> void:
	var r := Ville.GARAGE
	interieur = Rect2(r.position + Vector2(EPAISSEUR, EPAISSEUR), r.size - Vector2(EPAISSEUR, EPAISSEUR) * 2.0)
	mat_mur = StandardMaterial3D.new()
	mat_mur.albedo_color = Color(0.82, 0.83, 0.8)
	mat_mur.roughness = 0.85
	mat_sol = StandardMaterial3D.new()
	mat_sol.albedo_color = Color(0.42, 0.42, 0.38)
	mat_sol.roughness = 0.55   # sol époxy satiné
	mat_sol.metallic = 0.0
	_batiment()
	_enseigne()
	_eclairage()
	_amenager()
	# murs, comptoir, établi, décor : un maillage par matériau (le pont, animé, reste à part)
	Outils3D.fusionner(self, [pont])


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
	# sol intérieur (époxy), légèrement au-dessus de la ville pour éviter le scintillement
	Outils3D.boite(self, Vector3(r.size.x - 2 * e, 0.02, r.size.y - 2 * e), Vector3(r.get_center().x, 0.01, r.get_center().y), mat_sol, "SolGarage")
	# murs : fond, côtés, façade (avec la grande porte)
	# murs : fond, côtés, façade (avec la grande porte) ; [taille, centre, normale vers l'extérieur]
	var pieces := [
		[Vector3(r.size.x, h, e), Vector3(r.get_center().x, h * 0.5, z0 + e * 0.5), Vector3(0, 0, -1)],
		[Vector3(e, h, r.size.y), Vector3(x0 + e * 0.5, h * 0.5, r.get_center().y), Vector3(-1, 0, 0)],
		[Vector3(e, h, r.size.y), Vector3(x1 - e * 0.5, h * 0.5, r.get_center().y), Vector3(1, 0, 0)],
		[Vector3(PORTE_X0 - x0, h, e), Vector3((x0 + PORTE_X0) * 0.5, h * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
		[Vector3(x1 - PORTE_X1, h, e), Vector3((PORTE_X1 + x1) * 0.5, h * 0.5, z1 - e * 0.5), Vector3(0, 0, 1)],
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
	# toit (pente légère cachée par un acrotère) et plafond
	var toit := Outils3D.boite(self, Vector3(r.size.x + 0.4, 0.25, r.size.y + 0.4), Vector3(r.get_center().x, h + 0.12, r.get_center().y), Outils3D.materiau(Color(0.25, 0.26, 0.28), 0.8))
	toit.name = "Toit"
	Outils3D.boite(self, Vector3(r.size.x - 2 * e, 0.05, r.size.y - 2 * e), Vector3(r.get_center().x, h - 0.03, r.get_center().y), Outils3D.materiau(Color(0.9, 0.9, 0.88), 0.9), "Plafond")
	# encadrement de la porte (bande jaune et noire de sécurité en haut)
	var mat_jaune := Outils3D.materiau(Color(0.95, 0.72, 0.1), 0.6)
	Outils3D.boite(self, Vector3(PORTE_X1 - PORTE_X0, 0.25, 0.34), Vector3((PORTE_X0 + PORTE_X1) * 0.5, PORTE_H + 0.12, z1 - e * 0.5), mat_jaune)
	for x: float in [PORTE_X0, PORTE_X1]:
		Outils3D.boite(self, Vector3(0.2, PORTE_H, 0.34), Vector3(x, PORTE_H * 0.5, z1 - e * 0.5), mat_jaune)
	# porte sectionnelle relevée (visible sous le plafond)
	Outils3D.boite(self, Vector3(PORTE_X1 - PORTE_X0 - 0.2, 0.06, 3.6), Vector3((PORTE_X0 + PORTE_X1) * 0.5, PORTE_H + 0.1, z1 - 2.1), Outils3D.materiau(Color(0.7, 0.72, 0.74), 0.5, 0.4))
	# fenêtres de bureau en façade (à droite de la porte)
	var mat_vitre := StandardMaterial3D.new()
	mat_vitre.albedo_color = Color(0.1, 0.14, 0.18)
	mat_vitre.metallic = 0.7
	mat_vitre.roughness = 0.06
	for x: float in [37.5, 42.0]:
		Outils3D.boite(self, Vector3(3.0, 1.6, 0.36), Vector3(x, 2.0, z1 - e * 0.5), mat_vitre)
	# marquage au sol de l'aire du pont (jaune)
	var r_pont := Rect2(25.2, -30.5, 6.0, 8.6)
	for c in [[Vector3(r_pont.size.x, 0.01, 0.12), Vector3(r_pont.get_center().x, 0.025, r_pont.position.y)],
			[Vector3(r_pont.size.x, 0.01, 0.12), Vector3(r_pont.get_center().x, 0.025, r_pont.end.y)],
			[Vector3(0.12, 0.01, r_pont.size.y), Vector3(r_pont.position.x, 0.025, r_pont.get_center().y)],
			[Vector3(0.12, 0.01, r_pont.size.y), Vector3(r_pont.end.x, 0.025, r_pont.get_center().y)]]:
		Outils3D.boite(self, c[0], c[1], mat_jaune)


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
	# sonde d'ambiance : à l'intérieur, la lumière ambiante vient des néons (chaude et neutre), pas du ciel bleu
	var sonde := ReflectionProbe.new()
	sonde.name = "SondeAtelier"
	var r := Ville.GARAGE
	sonde.position = Vector3(r.get_center().x, HAUTEUR * 0.5, r.get_center().y)
	sonde.size = Vector3(r.size.x, HAUTEUR, r.size.y)
	sonde.interior = true
	sonde.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	sonde.ambient_color = Color(0.62, 0.6, 0.55)
	sonde.ambient_color_energy = 0.7
	sonde.update_mode = ReflectionProbe.UPDATE_ONCE
	sonde.box_projection = true
	sonde.blend_distance = 0.5
	add_child(sonde)
	# réglettes (néons) au plafond + quelques lumières réelles sans ombre
	var mat_neon := Outils3D.materiau(Color(0.95, 0.97, 1.0), 0.3, 0.0, 3.0)
	for x: float in [27.5, 33.5, 40.0]:
		for z: float in [-29.0, -21.5]:
			Outils3D.boite(self, Vector3(0.2, 0.06, 2.4), Vector3(x, HAUTEUR - 0.12, z), mat_neon)
			var l := OmniLight3D.new()
			l.position = Vector3(x, HAUTEUR - 0.6, z)
			l.omni_range = 9.0
			l.omni_attenuation = 0.8
			l.light_energy = 1.3
			l.light_color = Color(0.95, 0.97, 1.0)
			l.shadow_enabled = false
			l.distance_fade_enabled = true
			l.distance_fade_begin = 50.0
			l.distance_fade_length = 15.0
			add_child(l)
			lumieres.append(l)


# ═══════════ Aménagement : pont, comptoir, établi, étagère, décor ═══════════

func _amenager() -> void:
	pont = PontElevateur.new()
	pont.name = "Pont"
	pont.position = CENTRE_PONT
	add_child(pont)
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
	# panneau des tarifs au mur (sans texte de marque)
	var tarifs := Label3D.new()
	tarifs.text = "TARIFS\nVidange + filtre ...... 83 €\nMain-d'œuvre ...... 62 €/h"
	tarifs.font_size = 40
	tarifs.pixel_size = 0.005
	tarifs.modulate = Color(0.15, 0.15, 0.18)
	tarifs.position = Vector3(44.85, 2.2, Ville.GARAGE.end.y - EPAISSEUR - 0.03)
	tarifs.rotation.y = PI
	tarifs.shaded = true
	add_child(tarifs)
	Outils3D.boite(self, Vector3(1.5, 0.9, 0.02), Vector3(44.85, 2.2, Ville.GARAGE.end.y - EPAISSEUR - 0.015), Outils3D.materiau(Color(0.93, 0.92, 0.88), 0.9))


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
	# affiche murale (aplats de couleur, sans marque)
	Outils3D.boite(self, Vector3(1.2, 0.8, 0.02), Vector3(31.0, 2.6, Ville.GARAGE.position.y + EPAISSEUR + 0.01), Outils3D.materiau(Color(0.85, 0.3, 0.15), 0.8))
	Outils3D.boite(self, Vector3(0.9, 0.3, 0.025), Vector3(31.0, 2.5, Ville.GARAGE.position.y + EPAISSEUR + 0.015), Outils3D.materiau(Color(0.95, 0.9, 0.75), 0.8))


## Le joueur (ou la caméra) est-il dans le garage ?
func contient(p: Vector3) -> bool:
	return interieur.has_point(Vector2(p.x, p.z)) and p.y < HAUTEUR
