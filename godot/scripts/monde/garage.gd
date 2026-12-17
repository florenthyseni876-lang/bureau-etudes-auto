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

var lumieres: Array[Light3D] = []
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
	mat_sol.albedo_color = Color(0.46, 0.48, 0.47)
	mat_sol.roughness = 0.35   # sol époxy un peu brillant
	mat_sol.metallic = 0.05
	_batiment()
	_enseigne()
	_eclairage()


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


## Le joueur (ou la caméra) est-il dans le garage ?
func contient(p: Vector3) -> bool:
	return interieur.has_point(Vector2(p.x, p.z)) and p.y < HAUTEUR
