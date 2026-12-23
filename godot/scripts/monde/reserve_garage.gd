class_name ReserveGarage
extends Node3D
## Agrandissements de la réserve d'un garage à soi, visibles dans l'atelier (js/66 decor) : 1, 2 puis 4 rayonnages contre le mur
## du fond, à la suite de l'étagère, là où aucun meuble ne gêne.

const RAYONNAGES := [0, 1, 2, 4]
const LARGEUR := 2.0
const PROFONDEUR := 0.55

var garage: Garage
var niveau := 0
var places: Array[float] = []       ## abscisse u de chaque rayonnage posé


static func poser(g: Garage, n: int) -> ReserveGarage:
	var r := ReserveGarage.new()
	r.name = "ReserveAgrandie"
	r.garage = g
	r.niveau = clampi(n, 0, RAYONNAGES.size() - 1)
	g.add_child(r)
	r._construire()
	return r


func _construire() -> void:
	var g := garage
	var v := g.profondeur - 0.62
	places = _libres(int(RAYONNAGES[niveau]), v)
	for i in places.size():
		var n := Node3D.new()
		n.position = g.L(places[i], v)
		n.rotation.y = g.rot("porte")
		add_child(n)
		_rayonnage(n, hash([g.zone_id, i]))
		Outils3D.mur(self, Vector3(LARGEUR, 2.3, PROFONDEUR), g.L(places[i], v, 1.15))
	for m: Node in find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).visibility_range_end = Garage.DISTANCE_INTERIEUR
	Outils3D.fusionner(self)


## Places libres le long du mur du fond, en partant de l'étagère du garage.
func _libres(combien: int, v: float) -> Array[float]:
	var l: Array[float] = []
	var u := garage.hx - 1.3
	while l.size() < combien and u > -garage.hx + 1.3:
		var r := Rect2(u - LARGEUR * 0.5 - 0.08, v - PROFONDEUR * 0.5 - 0.35, LARGEUR + 0.16, PROFONDEUR + 0.35)
		if garage.emprises.all(func(e: Rect2) -> bool: return not e.intersects(r)):
			l.append(u)
			u -= LARGEUR + 0.12
		else:
			u -= 0.1
	return l


static func _rayonnage(n: Node3D, graine: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine
	var bleu := Outils3D.materiau(Color("3d6fa8"), 0.5, 0.4)
	var orange := Outils3D.materiau(Color("d9731f"), 0.55, 0.3)
	var bois := Outils3D.materiau(Color("b58d58"), 0.85)
	for x: float in [-0.96, 0.96]:
		for z: float in [-0.24, 0.24]:
			Outils3D.boite(n, Vector3(0.06, 2.3, 0.05), Vector3(x, 1.15, z), bleu)
		Outils3D.boite(n, Vector3(0.03, 0.03, 0.48), Vector3(x, 0.5, 0), bleu)
		Outils3D.boite(n, Vector3(0.03, 0.03, 0.48), Vector3(x, 1.75, 0), bleu)
	for etage in 4:
		var y := 0.12 + etage * 0.66
		for z: float in [-0.24, 0.24]:
			Outils3D.boite(n, Vector3(1.9, 0.08, 0.03), Vector3(0, y, z), orange)
		Outils3D.boite(n, Vector3(1.9, 0.025, 0.5), Vector3(0, y + 0.05, 0), bois)
		# cartons, bacs plastique et bidons, serrés de gauche à droite
		var x := -0.88
		while x < 0.62:
			var l := rng.randf_range(0.24, 0.46)
			var h := rng.randf_range(0.2, 0.42) if etage < 3 else rng.randf_range(0.18, 0.3)
			var genre := rng.randi() % 5
			var c := Vector3(x + l * 0.5, y + 0.063 + h * 0.5, rng.randf_range(-0.03, 0.03))
			if genre < 3:
				Outils3D.boite(n, Vector3(l - 0.03, h, 0.4), c, Outils3D.materiau([Color("b08a5a"), Color("a37c4c"), Color("c39c68")][genre], 0.9))
				Outils3D.boite(n, Vector3(l * 0.5, 0.09, 0.004), c + Vector3(0, 0.02, 0.202), Outils3D.materiau(Color("f0ece2"), 0.8))
			elif genre == 3:
				Outils3D.boite(n, Vector3(l - 0.03, 0.18, 0.42), Vector3(c.x, y + 0.155, 0), Outils3D.materiau([Color("b3261e"), Color("1f5fa8"), Color("e0b21c")][rng.randi() % 3], 0.5))
			else:
				Outils3D.cylindre(n, minf(l * 0.42, 0.14), 0.32, Vector3(c.x, y + 0.223, 0), Outils3D.materiau([Color("1c1c1f"), Color("2a7a3a"), Color("d8dadc")][rng.randi() % 3], 0.45), 12)
			x += l + 0.02
