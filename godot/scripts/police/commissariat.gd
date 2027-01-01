class_name Commissariat
extends Node3D
## Commissariat de la Porte Est (js/62i : COM), au bord de la nationale qui sort de la ville vers l'est : bâtiment, parking
## et deux voitures garées quand le joueur est dans les environs. Elles partent en renfort si une affaire éclate à moins de
## 500 m. À la porte (E) : le carnet, avec les amendes et le permis.

const CENTRE := Vector2(345, 23)
const LARGEUR := 24.0
const PROFONDEUR := 11.0
const PLACES := [Vector2(339, 11.4), Vector2(351, 11.4)]
const CAP := PI                          ## garées face à la route

var police: Police
var garees: Array = [null, null]         ## UnitePolice garée sur chaque place


func _ready() -> void:
	name = "Commissariat"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := CENTRE.x - LARGEUR * 0.5
	var x1 := CENTRE.x + LARGEUR * 0.5
	var z0 := CENTRE.y - PROFONDEUR * 0.5
	var z1 := CENTRE.y + PROFONDEUR * 0.5
	_boite(st, "3b3e42", x0 - 1, x1 + 1, 0, 0.06, 4.2, z0)          # jusqu'à l'accotement de la nationale
	for p: Vector2 in PLACES:
		_boite(st, "e8e6dc", p.x - 4.1, p.x - 3.95, 0.06, 0.075, 8, 15.6)
		_boite(st, "e8e6dc", p.x + 3.95, p.x + 4.1, 0.06, 0.075, 8, 15.6)
	_boite(st, "d9d4c7", x0, x1, 0, 7.4, z0, z1)
	_boite(st, "5c6066", x0 - 0.3, x1 + 0.3, 7.4, 7.8, z0 - 0.3, z1 + 0.3)
	_boite(st, "1d3f8a", x0, x1, 3.45, 3.75, z0 - 0.02, z0)
	for i in 6:
		var xa := x0 + 1.6 + i * 3.6
		# vitres : un alpha de 80 dit au shader laquelle reste allumée la nuit (accueil en bas, bureaux de garde en haut)
		_boite(st, "23303d80" if i in [1, 2, 3, 4] else "23303d", xa, xa + 2.2, 1.0, 2.7, z0 - 0.03, z0)
		_boite(st, "23303d80" if i in [0, 4] else "23303d", xa, xa + 2.2, 4.4, 6.4, z0 - 0.03, z0)
	_boite(st, "2f3d4c", CENTRE.x - 1.4, CENTRE.x + 1.4, 0, 2.6, z0 - 0.05, z0)
	_boite(st, "bfc3c7", CENTRE.x - 2.6, CENTRE.x + 2.6, 2.9, 3.1, z0 - 2.2, z0)
	_boite(st, "8a8f95", x1 + 1.5, x1 + 1.65, 0, 7, z0 + 1, z0 + 1.15)
	_boite(st, "1d3f8a", x1 + 1.65, x1 + 2.85, 5.6, 6.4, z0 + 1.05, z0 + 1.1)
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/police/commissariat.gdshader")
	m.set_shader_parameter("entree", Vector3(CENTRE.x, 2.6, z0 - 1.4))
	police.jeu.ciel.nuit_changee.connect(func(n: float) -> void: m.set_shader_parameter("nuit", n))
	m.set_shader_parameter("nuit", police.jeu.ciel.nuit)
	st.set_material(m)
	var bat := MeshInstance3D.new()
	bat.name = "Batiment"
	bat.mesh = st.commit()
	bat.visibility_range_end = 700.0
	add_child(bat)
	Outils3D.mur(self, Vector3(LARGEUR, 7.4, PROFONDEUR), Vector3(CENTRE.x, 3.7, CENTRE.y))
	Outils3D.poteau(self, 0.12, 7.0, Vector3(x1 + 1.57, 3.5, z0 + 1.07))
	var e := Enseigne.creer(self, "COMMISSARIAT", "Porte Est", Color("1d3f8a"), Color.WHITE, 9.0, 1.5, true, 220.0)
	e.position = Vector3(CENTRE.x, 5.2, z0 - 0.08)
	e.rotation.y = PI
	var porte := Node3D.new()
	porte.name = "Porte"
	porte.position = Vector3(CENTRE.x, 1.2, z0 - 0.2)
	add_child(porte)
	var i := Interactif.creer("police:commissariat", porte, "Consulter mes amendes et mon permis", func() -> void:
		var c := Carnet.ouvrir(police.jeu)
		c.montrer_onglet("Amendes"))
	i.rayon = 0.9
	police.jeu.interactions.ajouter(i)


static func _boite(st: SurfaceTool, c: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	Outils3D.st_boite(st, Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5, Vector3(x1 - x0, y1 - y0, z1 - z0), Color(c).srgb_to_linear())


## Voitures garées quand le joueur approche, hors de sa vue (js/62i : garerAuCommissariat).
func garer(joueur: Vector2) -> void:
	var d := joueur.distance_to(CENTRE)
	for k in PLACES.size():
		var u: Variant = garees[k]
		if u != null and (not is_instance_valid(u) or not police.unites.has(u) or u.etat != "garee"):
			garees[k] = null
			u = null
		if u != null:
			if d > 460.0:
				police.retirer(u)
				garees[k] = null
			continue
		var p: Vector2 = PLACES[k]
		if d > 400.0 or d < 40.0 or (d < 200.0 and police.dans_le_champ(p.x, p.y)) or not police.place_pour(1, 0) or not police.place_libre(p, 5.0):
			continue
		garees[k] = police.nouvelle(p, CAP, "garee")


## Une voiture garée à moins de 500 m de p, ou null.
func disponible(p: Vector2) -> UnitePolice:
	for k in garees.size():
		var u: Variant = garees[k]
		if u != null and is_instance_valid(u) and police.unites.has(u) and u.etat == "garee" and Vector2(u.x, u.z).distance_to(p) < 500.0:
			garees[k] = null
			return u
	return null
