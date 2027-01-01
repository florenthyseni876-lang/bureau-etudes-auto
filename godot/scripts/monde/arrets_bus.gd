class_name ArretsBus
extends RefCounted
## Arrêts d'autobus de la ville : la liste commune (les bus de Circulation la lisent) et ce qu'on voit au bord de la rue : abri vitré et
## son banc, poteau, plan de la ligne, marquage au sol, lumière douce la nuit. Les gens qui attendent sont ceux des abribus (Habitues).
##
## Un arrêt : (x, z) = l'avant du bus à l'arrêt, sur la file de stationnement (Ville.STATIONNEMENT de l'axe), à droite de `sens`. Le bus
## (12 m) est derrière ce point ; il se range et repart en biais : 16 m derrière lui et 12 m devant sans voiture garée ni place de client.
## Chaque ligne est un rectangle parcouru en tournant toujours à gauche, dans l'ordre de la liste. Essai : tests/domaines/monde.gd.

const LIGNES: Array[Dictionary] = [
	{"numero": "1", "nom": "Esplanade", "couleur": Color("1f6fb2")},
	{"numero": "2", "nom": "Ateliers", "couleur": Color("2f8a4f")},
]
const ARRETS: Array[Dictionary] = [
	{"ligne": 0, "nom": "Centre de formation", "x": -50.0, "z": 155.4, "sens": Vector2(1, 0)},
	{"ligne": 0, "nom": "Esplanade", "x": 124.0, "z": 155.4, "sens": Vector2(1, 0)},
	{"ligne": 0, "nom": "Jardins de l'Est", "x": 155.4, "z": 70.0, "sens": Vector2(0, -1)},
	{"ligne": 0, "nom": "Terrain industriel", "x": -155.4, "z": 45.0, "sens": Vector2(0, 1)},
	{"ligne": 0, "nom": "Cité du Vallon", "x": -155.4, "z": 112.0, "sens": Vector2(0, 1)},
	{"ligne": 1, "nom": "Rue Principale", "x": 44.0, "z": 5.4, "sens": Vector2(1, 0)},
	{"ligne": 1, "nom": "Terrasses du Nord", "x": 155.4, "z": -95.0, "sens": Vector2(0, -1)},
	{"ligne": 1, "nom": "Rue des Ateliers", "x": 105.0, "z": -155.4, "sens": Vector2(-1, 0)},
	{"ligne": 1, "nom": "Halles du Vallon", "x": -70.0, "z": -155.4, "sens": Vector2(-1, 0)},
	{"ligne": 1, "nom": "Usines", "x": -155.4, "z": -55.0, "sens": Vector2(0, 1)},
]
const LONG_BUS := 12.0
const DERRIERE := 16.0          ## m de file libre pour se ranger
const DEVANT := 12.0            ## m pour repartir
const ABRI := 6.5               ## m derrière l'avant du bus : entre la porte du milieu et celle de l'arrière
const RECUL_ABRI := 9.1         ## m de l'axe de la rue
const JAUNE := Color(0.62, 0.44, 0.04, 0.0)
const PORTEE := 130.0


static func droite(a: Dictionary) -> Vector2:
	return Vector2(-(a.sens as Vector2).y, (a.sens as Vector2).x)


## Point à `derriere` mètres de l'avant du bus et à `ecart` mètres de l'axe de la rue, du côté de l'arrêt.
static func point(a: Dictionary, derriere: float, ecart: float) -> Vector2:
	return Vector2(a.x, a.z) - (a.sens as Vector2) * derriere + droite(a) * (ecart - Ville.STATIONNEMENT)


## Ce que l'arrêt prend sur le trottoir : ni lampadaire, ni arbre, ni banc.
static func emprise(a: Dictionary) -> Rect2:
	return Rect2(point(a, -0.4, 7.2), Vector2.ZERO).expand(point(a, ABRI + 2.4, 10.0))


static func emprises() -> Array[Rect2]:
	var l: Array[Rect2] = []
	for a in ARRETS:
		l.append(emprise(a))
	return l


## Pose tous les arrêts ; `fixe` est fondu par Mobilier avec le reste de la rue.
static func poser(parent: Mobilier, fixe: Node3D, t: Trottoir) -> void:
	var sols := RouteMaillage.new()
	var dalles: Array = []
	var halos: Array = []
	for a in ARRETS:
		var c := point(a, ABRI, RECUL_ABRI)
		var vers := -droite(a)
		var n := t.abribus(c, atan2(vers.x, vers.y), "")
		_plan(n, a)
		_poteau(fixe, a)
		_marquage(sols, a)
		dalles.append(Transform3D(n.transform.basis, n.transform * Vector3(0, 2.57, 0.05)))
		halos.append(Transform3D(Basis().scaled(Vector3(8.0, 1, 8.0)), Vector3(c.x + vers.x, Ville.HAUTEUR_TROTTOIR + 0.05, c.y + vers.y)))
	var avant := parent.get_child_count()
	sols.terminer(parent)
	for i in range(avant, parent.get_child_count()):
		if parent.get_child(i) is GeometryInstance3D:
			(parent.get_child(i) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# plafonnier : allumé avec les lampadaires ; rond de lumière au sol, sans vraie lumière
	var plafond := BoxMesh.new()
	plafond.size = Vector3(2.6, 0.04, 0.12)
	parent.petite_piece(Outils3D.multimesh(parent, plafond, dalles, parent.materiau_ampoule), dalles, PORTEE).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var disque := PlaneMesh.new()
	disque.size = Vector2.ONE
	var ronds := parent.petite_piece(Outils3D.multimesh(parent, disque, halos, DecorRegion.mat_seuil()), halos, PORTEE)
	ronds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	DecorRegion.halo_de_nuit(ronds)


## Plan de la ligne, sur le panneau de l'abri : un trait, un point par arrêt, « vous êtes ici » en gras.
static func _plan(n: Node3D, a: Dictionary) -> void:
	var ligne: Dictionary = LIGNES[a.ligne]
	var couleur: Color = ligne.couleur
	var x := 1.05
	Outils3D.boite(n, Vector3(1.0, 0.25, 0.036), Vector3(x, 1.9, -0.498), Outils3D.materiau(couleur, 0.6, 0.0, 0.25))
	Enseigne.texte(n, "Ligne %s · %s" % [ligne.numero, ligne.nom], Color.WHITE, 0.085, 0.9, 30.0).position = Vector3(x, 1.9, -0.476)
	var arrets := ARRETS.filter(func(b: Dictionary) -> bool: return b.ligne == a.ligne)
	var haut := 1.66
	var pas := 0.2
	Outils3D.boite(n, Vector3(0.035, pas * (arrets.size() - 1), 0.01), Vector3(x - 0.38, haut - pas * (arrets.size() - 1) * 0.5, -0.482), Outils3D.materiau(couleur, 0.6))
	for i in arrets.size():
		var ici: bool = arrets[i] == a
		var rond := Outils3D.cylindre(n, 0.045 if ici else 0.032, 0.012, Vector3(x - 0.38, haut - i * pas, -0.474), Outils3D.materiau(Color("d8341f") if ici else Color(0.97, 0.97, 0.95), 0.6), 10)
		rond.rotation.x = PI * 0.5
		var nom := Enseigne.texte(n, String(arrets[i].nom), Color("b02a18") if ici else Color(0.12, 0.13, 0.15), 0.06 if ici else 0.052, 0.72, 14.0)
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		nom.position = Vector3(x - 0.3, haut - i * pas, -0.476)
	Enseigne.texte(n, "Retour au premier arrêt", Color(0.35, 0.36, 0.38), 0.035, 0.8, 9.0).position = Vector3(x, haut - arrets.size() * pas + 0.02, -0.476)


## Poteau à l'avant du bus : drapeau de la ligne et nom de l'arrêt, lisibles en arrivant.
static func _poteau(fixe: Node3D, a: Dictionary) -> void:
	var ligne: Dictionary = LIGNES[a.ligne]
	var p := point(a, 0.4, 7.55)
	var sol := Ville.HAUTEUR_TROTTOIR
	Outils3D.cylindre(fixe, 0.04, 2.9, Vector3(p.x, sol + 1.45, p.y), Outils3D.materiau(Color(0.3, 0.32, 0.35), 0.5, 0.5), 8)
	Outils3D.cylindre(fixe, 0.13, 0.06, Vector3(p.x, sol + 0.03, p.y), Outils3D.materiau(Color(0.3, 0.32, 0.35), 0.5, 0.5), 10)
	var d := Node3D.new()
	d.position = Vector3(p.x, sol + 2.55, p.y)
	d.rotation.y = atan2(-(a.sens as Vector2).x, -(a.sens as Vector2).y)          # face à ceux qui arrivent
	fixe.add_child(d)
	Outils3D.boite(d, Vector3(0.52, 0.62, 0.05), Vector3(0.3, 0.0, 0), Outils3D.materiau(ligne.couleur, 0.5, 0.0, 0.25))
	Outils3D.boite(d, Vector3(0.52, 0.16, 0.055), Vector3(0.3, -0.4, 0), Outils3D.materiau(Color(0.95, 0.95, 0.93), 0.5, 0.0, 0.25))
	for s: float in [1.0, -1.0]:
		var face := Node3D.new()
		face.rotation.y = 0.0 if s > 0.0 else PI
		d.add_child(face)
		Enseigne.texte(face, "BUS", Color.WHITE, 0.12, 0.44, 45.0).position = Vector3(0.3 * s, 0.19, 0.03)
		Enseigne.texte(face, String(ligne.numero), Color.WHITE, 0.26, 0.4, 60.0).position = Vector3(0.3 * s, -0.08, 0.03)
		Enseigne.texte(face, String(a.nom), Color(0.12, 0.13, 0.15), 0.07, 0.48, 25.0).position = Vector3(0.3 * s, -0.4, 0.032)


## Au sol : cadre jaune en zigzag le long de la bordure, et « BUS » à lire en arrivant.
static func _marquage(sols: RouteMaillage, a: Dictionary) -> void:
	var y := 0.022
	var trait_ := func(d0: float, e0: float, d1: float, e1: float, large: float) -> void:
		var p := point(a, d0, e0)
		var q := point(a, d1, e1)
		var t := (q - p).normalized().orthogonal() * large * 0.5
		sols._quad(Vector3(p.x - t.x, y, p.y - t.y), Vector3(q.x - t.x, y, q.y - t.y), Vector3(q.x + t.x, y, q.y + t.y), Vector3(p.x + t.x, y, p.y + t.y), JAUNE)
	trait_.call(0.0, 4.1, LONG_BUS, 4.1, 0.14)
	trait_.call(0.0, 4.05, 0.0, 6.85, 0.14)
	trait_.call(LONG_BUS, 4.05, LONG_BUS, 6.85, 0.14)
	for i in 6:
		trait_.call(i * 2.0, 6.85 if i % 2 else 6.2, (i + 1) * 2.0, 6.2 if i % 2 else 6.85, 0.14)
	# lettres de 1,5 m de haut, chacune en quelques traits [x, y → x, y] sur une grille de 2 × 4 ; le haut vers l'avant du bus
	var lettres := [[[0, 0, 0, 4], [0, 4, 1.6, 4], [0, 2, 1.8, 2], [0, 0, 1.8, 0], [1.8, 0, 1.8, 2], [1.6, 2, 1.6, 4]],
		[[0, 0, 0, 4], [0, 0, 2, 0], [2, 0, 2, 4]],
		[[0, 0, 2, 0], [2, 0, 2, 2], [0, 2, 2, 2], [0, 2, 0, 4], [0, 4, 2, 4]]]
	for k in 3:
		for s: Array in lettres[k]:
			var e0 := 4.45 + k * 0.58
			trait_.call(7.4 - float(s[1]) * 0.45, e0 + float(s[0]) * 0.19, 7.4 - float(s[3]) * 0.45, e0 + float(s[2]) * 0.19, 0.1)
