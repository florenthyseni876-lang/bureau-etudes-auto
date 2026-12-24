class_name PosteAccueil
extends RefCounted
## Ce qui est posé sur un comptoir d'accueil, un bureau de commande ou un bureau de vente : écran allumé (planning, commandes,
## catalogue), clavier aux touches lisibles, souris, téléphone, bloc-notes, présentoir de dépliants, terminal de paiement,
## sonnette. Rien de plus de 45 cm : au comptoir, on voit la personne d'en face et l'atelier derrière elle.
##
## Repère du meuble : +z vers le client, +x vers sa droite, y = 0 sur le plateau. Les pièces rejoignent les maillages fusionnés
## du lieu ; seuls quelques textes, visibles à moins de 5 m, s'y ajoutent.

const CREME := Color("ece7da")
const GRIS := Color("c9ccd0")
const ACIER := Color("8d9298")
const TOUCHE := Color("f2f2ee")
const ENCRE := Color("22252b")


static func _m(c: Color, rugosite: float = 0.6, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	return Outils3D.materiau(c, rugosite, metal, emission)


static func _b(n: Node3D, taille: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := Outils3D.boite(n, taille, pos, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _groupe(parent: Node3D, pos: Vector3, lacet: float = 0.0, tangage: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(tangage, lacet, 0)
	parent.add_child(n)
	return n


## Comptoir complet, 2,6 m de large ; l'endroit où l'on se parle (x ≈ 0,3) reste dégagé.
static func comptoir(parent: Node3D, y: float, accent: Color) -> void:
	var n := _groupe(parent, Vector3(0, y, 0))
	ecran(n, Vector3(-0.84, 0, 0.1), deg_to_rad(24), accent, "PLANNING", true)
	clavier(n, Vector3(-0.5, 0, -0.27), PI)
	bloc_notes(n, Vector3(-0.24, 0, 0.14), deg_to_rad(-8))
	pot_a_crayons(n, Vector3(-0.42, 0, 0.36))
	sonnette(n, Vector3(0.72, 0, 0.3))
	terminal(n, Vector3(0.62, 0, -0.12), deg_to_rad(-14))
	telephone(n, Vector3(0.98, 0, -0.18), deg_to_rad(170))
	presentoir(n, Vector3(1.12, 0, 0.26), deg_to_rad(-16), accent)


## Écran plat sur pied, la dalle vers +z local ; `double` : une seconde dalle au dos, pour l'employé.
static func ecran(parent: Node3D, pos: Vector3, lacet: float, accent: Color, titre: String, double: bool = false) -> void:
	var n := _groupe(parent, pos, lacet)
	_b(n, Vector3(0.24, 0.012, 0.17), Vector3(0, 0.006, 0), _m(ACIER, 0.35, 0.6))
	_b(n, Vector3(0.035, 0.13, 0.025), Vector3(0, 0.07, -0.01), _m(ACIER, 0.35, 0.6))
	_b(n, Vector3(0.52, 0.31, 0.022), Vector3(0, 0.27, 0), _m(GRIS, 0.45, 0.2))
	dalle(_groupe(n, Vector3(0, 0.27, 0.0115)), 0.49, 0.28, accent, titre)
	if double:
		dalle(_groupe(n, Vector3(0, 0.27, -0.0115), PI), 0.49, 0.28, accent, "ORDRES DE RÉPARATION")


## Image d'un écran : bandeau, jours en colonnes, travaux en couleur, colonne de l'heure. Plan local x, y ; face vers +z.
static func dalle(n: Node3D, l: float, h: float, accent: Color, titre: String) -> void:
	var fond := _m(Color("f3f5f8"), 0.4, 0.0, 0.75)
	_b(n, Vector3(l, h, 0.002), Vector3.ZERO, fond)
	_b(n, Vector3(l, h * 0.16, 0.002), Vector3(0, h * 0.42, 0.001), _m(accent, 0.4, 0.0, 0.75))
	var filet := _m(Color("c3cad3"), 0.4, 0.0, 0.75)
	var x0 := -l * 0.5 + l * 0.12
	var pas := l * 0.86 / 5.0
	for i in 6:
		_b(n, Vector3(0.0016, h * 0.8, 0.002), Vector3(x0 + i * pas, -h * 0.07, 0.0012), filet)
	for k in 5:
		_b(n, Vector3(l * 0.97, 0.0014, 0.002), Vector3(0, h * (0.24 - k * 0.155), 0.0012), filet)
	var teintes: Array[Color] = [Color("3f8fd8"), Color("f0a030"), Color("46b06a"), Color("d8564a"), Color("8a6ad0")]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(titre)
	for i in 5:
		for k in 4:
			if rng.randf() < 0.32:
				continue
			var c := teintes[rng.randi() % teintes.size()]
			var y := h * (0.163 - k * 0.155)
			_b(n, Vector3(pas * 0.88, h * 0.12, 0.002), Vector3(x0 + (i + 0.5) * pas, y, 0.0018), _m(c, 0.4, 0.0, 0.75))
			_b(n, Vector3(pas * rng.randf_range(0.35, 0.65), h * 0.016, 0.002), Vector3(x0 + (i + 0.42) * pas, y + h * 0.02, 0.0026), _m(Color.WHITE, 0.4, 0.0, 0.75))
	for k in 4:
		_b(n, Vector3(l * 0.07, h * 0.022, 0.002), Vector3(-l * 0.5 + l * 0.06, h * (0.163 - k * 0.155), 0.0018), _m(ENCRE, 0.5, 0.0, 0.1))
	Enseigne.texte(n, titre, Color.WHITE, h * 0.075, l * 0.9, 5.0).position = Vector3(0, h * 0.42, 0.004)


## Clavier clair à quatre rangs de touches et barre d'espace, souris à droite de celui qui tape (il est du côté +z local).
static func clavier(parent: Node3D, pos: Vector3, lacet: float) -> void:
	var n := _groupe(parent, pos, lacet, 0.06)
	_b(n, Vector3(0.43, 0.014, 0.145), Vector3(0, 0.012, 0), _m(Color("5c636c"), 0.6))
	var touches := _m(TOUCHE, 0.55)
	var fonction := _m(Color("9fb0c2"), 0.55)
	for r in 4:
		for k in 13:
			var bord := k == 0 or k == 12
			_b(n, Vector3(0.025, 0.008, 0.024), Vector3(-0.192 + k * 0.032 + (0.004 if r % 2 else 0.0), 0.023, -0.05 + r * 0.029), fonction if bord else touches)
	_b(n, Vector3(0.17, 0.008, 0.02), Vector3(-0.01, 0.023, 0.063), touches)
	_b(n, Vector3(0.055, 0.026, 0.095), Vector3(0.29, 0.016, 0.01), _m(TOUCHE, 0.4))
	_b(n, Vector3(0.006, 0.004, 0.03), Vector3(0.29, 0.031, -0.02), _m(ENCRE, 0.5))


static func bloc_notes(parent: Node3D, pos: Vector3, lacet: float) -> void:
	var n := _groupe(parent, pos, lacet)
	_b(n, Vector3(0.23, 0.01, 0.31), Vector3(0, 0.005, 0), _m(Color("7a5230"), 0.7))
	_b(n, Vector3(0.21, 0.006, 0.28), Vector3(0, 0.012, 0.008), _m(Color("fbfaf4"), 0.8))
	_b(n, Vector3(0.09, 0.014, 0.03), Vector3(0, 0.018, -0.14), _m(ACIER, 0.3, 0.8))
	for k in 8:
		_b(n, Vector3([0.16, 0.12, 0.17, 0.09][k % 4], 0.001, 0.004), Vector3([-0.01, -0.03, -0.005, -0.045][k % 4], 0.0156, -0.09 + k * 0.026), _m(Color("3a5a9a"), 0.8))
	var stylo := _b(n, Vector3(0.01, 0.01, 0.14), Vector3(0.07, 0.022, 0.05), _m(Color("1f4fa0"), 0.35))
	stylo.rotation.y = 0.5


static func pot_a_crayons(parent: Node3D, pos: Vector3) -> void:
	var n := _groupe(parent, pos)
	Outils3D.cylindre(n, 0.035, 0.09, Vector3(0, 0.045, 0), _m(Color("d8dde2"), 0.4), 12)
	var teintes: Array[Color] = [Color("d8432e"), Color("1f4fa0"), Color("f0b020")]
	for k in 3:
		var c := _b(n, Vector3(0.008, 0.13, 0.008), Vector3((k - 1) * 0.015, 0.11, 0.006 * (k % 2)), _m(teintes[k], 0.5))
		c.rotation.z = (1 - k) * 0.16


static func sonnette(parent: Node3D, pos: Vector3) -> void:
	var n := _groupe(parent, pos)
	Outils3D.cylindre(n, 0.045, 0.012, Vector3(0, 0.006, 0), _m(ENCRE, 0.5), 14)
	var dome := Outils3D.cylindre(n, 0.04, 0.028, Vector3(0, 0.026, 0), _m(Color("d6b050"), 0.22, 0.9), 14)
	(dome.mesh as CylinderMesh).top_radius = 0.016
	Outils3D.cylindre(n, 0.007, 0.014, Vector3(0, 0.046, 0), _m(Color("d6b050"), 0.22, 0.9), 8)


## Terminal de paiement : écran vert pâle et touches, incliné vers le client.
static func terminal(parent: Node3D, pos: Vector3, lacet: float) -> void:
	var n := _groupe(parent, pos + Vector3(0, 0.028, 0), lacet, 0.24)
	_b(n, Vector3(0.09, 0.035, 0.19), Vector3.ZERO, _m(Color("4a5160"), 0.5))
	_b(n, Vector3(0.07, 0.003, 0.05), Vector3(0, 0.019, -0.055), _m(Color("bfe6c4"), 0.3, 0.0, 0.6))
	for r in 4:
		for k in 3:
			var c: Color = TOUCHE if r < 3 else [Color("d8432e"), Color("f0b020"), Color("3fa050")][k]
			_b(n, Vector3(0.018, 0.006, 0.014), Vector3((k - 1) * 0.024, 0.02, -0.008 + r * 0.024), _m(c, 0.5))


## Téléphone de bureau : socle, touches, combiné posé, cordon.
static func telephone(parent: Node3D, pos: Vector3, lacet: float) -> void:
	var n := _groupe(parent, pos, lacet)
	var corps := _m(CREME, 0.45)
	var socle := _b(n, Vector3(0.2, 0.045, 0.21), Vector3(0, 0.03, 0), corps)
	socle.rotation.x = 0.12
	_b(n, Vector3(0.05, 0.04, 0.215), Vector3(-0.07, 0.075, 0), corps)
	for s: float in [-1.0, 1.0]:
		_b(n, Vector3(0.058, 0.04, 0.055), Vector3(-0.07, 0.06, s * 0.088), corps)
	for r in 4:
		for k in 3:
			_b(n, Vector3(0.02, 0.008, 0.017), Vector3(0.0 + k * 0.03, 0.056 - r * 0.0028, -0.035 + r * 0.026), _m(Color("4a5160"), 0.6))
	_b(n, Vector3(0.09, 0.005, 0.03), Vector3(0.03, 0.062, -0.075), _m(Color("9fc4a8"), 0.3, 0.0, 0.35))
	for k in 6:
		_b(n, Vector3(0.012, 0.01, 0.02), Vector3(-0.115 - 0.01 * (k % 2), 0.008, 0.08 - k * 0.022), _m(Color("d8d2c4"), 0.6))


## Présentoir incliné : trois piles de dépliants.
static func presentoir(parent: Node3D, pos: Vector3, lacet: float, accent: Color) -> void:
	var n := _groupe(parent, pos, lacet)
	_b(n, Vector3(0.34, 0.012, 0.14), Vector3(0, 0.006, 0), _m(ACIER, 0.4, 0.3))
	var dos := _groupe(n, Vector3(0, 0.12, -0.03), 0.0, -0.28)
	_b(dos, Vector3(0.34, 0.23, 0.008), Vector3(0, 0, -0.012), _m(ACIER, 0.4, 0.3))
	_b(dos, Vector3(0.34, 0.05, 0.006), Vector3(0, -0.095, 0.03), _m(ACIER, 0.4, 0.3))
	var teintes: Array[Color] = [accent, Color("f4f1e6"), Color("e0a030")]
	for k in 3:
		var c := teintes[k]
		var x := (k - 1) * 0.11
		_b(dos, Vector3(0.095, 0.2, 0.02), Vector3(x, 0.0, 0.008), _m(c, 0.6))
		var clair := _m(Color("f4f1e6") if k != 1 else accent, 0.6)
		_b(dos, Vector3(0.075, 0.018, 0.002), Vector3(x, 0.075, 0.019), clair)
		_b(dos, Vector3(0.075, 0.06, 0.002), Vector3(x, 0.02, 0.019), clair)


## Bureau de vente d'une concession : plateau de bois clair, caisson, écran, dépliants, deux sièges. +z vers les clients.
static func bureau_de_vente(n: Node3D, accent: Color) -> void:
	var bois := _m(Color("b89468"), 0.55)
	Outils3D.boite(n, Vector3(1.7, 0.05, 0.8), Vector3(0, 0.75, 0), bois)
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(n, Vector3(0.05, 0.73, 0.7), Vector3(s * 0.78, 0.365, 0), _m(Color("e6e4de"), 0.5))
	Outils3D.boite(n, Vector3(1.5, 0.42, 0.03), Vector3(0, 0.5, 0.26), _m(accent, 0.5))
	var y := 0.775
	var t := _groupe(n, Vector3(0, y, 0))
	ecran(t, Vector3(-0.55, 0, 0.05), deg_to_rad(28), accent, "NOS MODÈLES", true)
	clavier(t, Vector3(-0.3, 0, -0.25), PI)
	telephone(t, Vector3(0.62, 0, -0.18), deg_to_rad(170))
	presentoir(t, Vector3(0.62, 0, 0.2), deg_to_rad(-12), accent)
	bloc_notes(t, Vector3(0.1, 0, 0.1), 0.1)
	for q: Array in [[-0.45, 0.95, PI], [0.45, 0.95, PI], [0.0, -0.7, 0.0]]:
		var c := _groupe(n, Vector3(q[0], 0, q[1]), q[2])
		var tissu := _m(Color("4a5160"), 0.8)
		Outils3D.boite(c, Vector3(0.46, 0.07, 0.46), Vector3(0, 0.45, 0), tissu)
		Outils3D.boite(c, Vector3(0.46, 0.42, 0.06), Vector3(0, 0.72, -0.22), tissu)
		for x: float in [-0.19, 0.19]:
			for z: float in [-0.19, 0.19]:
				Outils3D.boite(c, Vector3(0.03, 0.42, 0.03), Vector3(x, 0.21, z), _m(ACIER, 0.35, 0.7))
