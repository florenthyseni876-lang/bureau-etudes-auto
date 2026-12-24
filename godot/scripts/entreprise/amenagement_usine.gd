class_name AmenagementUsine
extends RefCounted
## Ce qui fait vivre les usines : sol peint (allées, zones, hachures de sécurité), pupitres de commande, postes de montage le long de
## la chaîne, chariots de pièces, coin pause, bureau d'études garni (maquette en argile, plans, écrans). Usines le construit en
## entrant ; l'équipe au travail est posée par EquipeUsine. Aucune lumière réelle.
## Repère de la salle : centre au sol, sortie au milieu du mur +z.

const VERT := Color("4f7d62")
const BLEU := Color("5d7a94")
const GRIS := Color("7d858c")
const ROUGE := Color("a04a3c")


## Sol d'une salle de w × d m : zones [x0, z0, x1, z1, couleur, genre] (genre : 0 aplat, 0.4 hachures, 0.8 cadre).
static func sol(racine: Node3D, w: float, d: float, zones: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, d)
	mi.mesh = pm
	var ma := ShaderMaterial.new()
	ma.shader = load("res://scripts/entreprise/sol_usine.gdshader")
	var r: Array[Vector4] = []
	var t: Array[Vector4] = []
	for z: Array in zones:
		r.append(Vector4(z[0], z[1], z[2], z[3]))
		var c: Color = z[4]
		t.append(Vector4(c.r, c.g, c.b, z[5]))
	while r.size() < 16:
		r.append(Vector4.ZERO)
		t.append(Vector4.ZERO)
	ma.set_shader_parameter("nb", zones.size())
	ma.set_shader_parameter("zones", r)
	ma.set_shader_parameter("teintes", t)
	mi.material_override = ma
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	racine.add_child(mi)


static func zones(grande: bool) -> Array:
	if grande:
		return [
			[-26.0, 5.0, 12.5, 8.0, VERT, 0.0], [-3.0, 8.0, 3.0, 19.6, VERT, 0.0],               # allée centrale et entrée
			[-28.6, -6.7, 28.6, -1.3, GRIS, 0.0], [-17.0, -9.2, -7.0, -7.0, Color.WHITE, 0.4], [-17.0, -1.0, -7.0, 1.2, Color.WHITE, 0.4],
			[-25.0, -17.6, -15.0, -8.6, BLEU, 0.0],
			[13.0, 2.0, 29.6, 18.6, BLEU, 0.0], [-25.4, 9.6, -13.6, 18.6, Color("8c8674"), 0.0], [-12.0, 9.6, -4.2, 18.0, Color.WHITE, 0.8],
			[4.2, 9.6, 11.6, 18.0, Color.WHITE, 0.8]]
	return [
		[-19.0, 2.6, 5.6, 5.0, VERT, 0.0], [-1.6, 5.0, 1.6, 14.6, VERT, 0.0],
		[-15.4, -5.6, 15.4, -0.4, GRIS, 0.0], [-15.0, -14.6, 11.6, -8.6, BLEU, 0.0], [5.8, 6.0, 11.4, 11.4, Color.WHITE, 0.8],
		[16.6, -4.4, 21.6, 7.6, Color.WHITE, 0.8], [-18.6, 6.4, -8.6, 14.4, Color("8c8674"), 0.0], [-7.4, 6.4, -2.8, 13.0, Color.WHITE, 0.8]]


## Mot peint au sol, lisible en marchant vers `cap`.
static func mot(racine: Node3D, texte: String, x: float, z: float, cap := 0.0, haut := 0.55) -> void:
	var t := Enseigne.texte(racine, texte, Color("e8e4d0"), haut, 6.0, 30.0)
	t.position = Vector3(x, 0.012, z)
	t.rotation = Vector3(-PI * 0.5, cap, 0)


static func _n(parent: Node3D, pos: Vector3, lacet := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = lacet
	parent.add_child(n)
	return n


static func _b(n: Node3D, t: Vector3, p: Vector3, c: Color, e := 0.0, r := 0.6, me := 0.0) -> MeshInstance3D:
	return Outils3D.boite(n, t, p, Outils3D.materiau(c, r, me, e))


static func _c(n: Node3D, r: float, h: float, p: Vector3, c: Color, e := 0.0, seg := 14) -> MeshInstance3D:
	return Outils3D.cylindre(n, r, h, p, Outils3D.materiau(c, 0.5, 0.0, e), seg)


## Pupitre de commande sous un écran de l'atelier : armoire à deux portes, tablette inclinée garnie de boutons, clavier, arrêt
## d'urgence, colonne lumineuse et goulotte. La face est vers +z.
static func pupitre(n: Node3D, x: float, z: float, l: float, accent: Color) -> void:
	var p := _n(n, Vector3(x, 0, z))
	var tole := Color("d3d6d6")
	_b(p, Vector3(l, 0.1, 0.5), Vector3(0, 0.05, 0), Color("2c3036"))
	_b(p, Vector3(l, 0.72, 0.54), Vector3(0, 0.46, 0), tole, 0.0, 0.45)
	_b(p, Vector3(l + 0.01, 0.07, 0.55), Vector3(0, 0.76, 0), accent)
	for s: float in [-1.0, 1.0]:
		var c := s * l * 0.25
		_b(p, Vector3(l * 0.5 - 0.05, 0.56, 0.02), Vector3(c, 0.42, 0.275), Color("e2e4e3"), 0.0, 0.4)
		_b(p, Vector3(0.025, 0.14, 0.03), Vector3(c - s * (l * 0.25 - 0.09), 0.48, 0.295), Color("2c3036"))
		for k in 5:
			_b(p, Vector3(l * 0.26, 0.012, 0.01), Vector3(c, 0.22 + k * 0.035, 0.287), Color("6d747b"))
		_b(p, Vector3(0.05, 0.42, 0.08), Vector3(s * l * 0.32, 1.02, -0.12), Color("2c3036"))
	var eclair := _b(p, Vector3(0.13, 0.13, 0.006), Vector3(-l * 0.25, 0.62, 0.288), Color("f0c020"))
	eclair.rotation.z = PI * 0.25
	_b(p, Vector3(0.018, 0.09, 0.004), Vector3(-l * 0.25, 0.62, 0.294), Color("1c1e21")).rotation.z = 0.3
	# tablette inclinée vers l'opérateur
	var t := _n(p, Vector3(0, 0.86, 0.16))
	t.rotation.x = 0.36
	_b(t, Vector3(l, 0.05, 0.44), Vector3.ZERO, Color("4a5058"))
	_b(t, Vector3(l - 0.08, 0.01, 0.36), Vector3(0, 0.028, 0), Color("5d646d"))
	PosteAccueil.clavier(t, Vector3(-l * 0.18, 0.03, 0.05), 0.0)
	var teintes: Array[Color] = [Color("46c46a"), Color("f0b030"), Color("4f9fe8"), Color("e8e8e4")]
	for i in 8:
		_c(t, 0.017, 0.02, Vector3(l * 0.17 + (i % 4) * 0.06, 0.042, -0.08 + (i / 4) * 0.07), teintes[i % 4], 0.5, 10)
	_c(t, 0.05, 0.012, Vector3(l * 0.5 - 0.13, 0.036, 0.09), Color("f0c020"), 0.0, 16)
	_c(t, 0.032, 0.05, Vector3(l * 0.5 - 0.13, 0.062, 0.09), Color("d02a20"), 0.15, 14)
	# colonne lumineuse
	_c(p, 0.018, 1.5, Vector3(l * 0.5 + 0.1, 1.5, -0.1), Color("8d9298"), 0.0, 8)
	_b(p, Vector3(0.14, 0.05, 0.14), Vector3(l * 0.5 + 0.07, 0.76, -0.1), Color("2c3036"))
	for k: Array in [[2.28, Color("46c46a"), 0.9], [2.38, Color("6a5420"), 0.0], [2.48, Color("5a2420"), 0.0]]:
		_c(p, 0.045, 0.09, Vector3(l * 0.5 + 0.1, k[0], -0.1), k[1], k[2], 12)
	# goulotte de câbles vers le sol, derrière
	_b(p, Vector3(0.18, 0.05, 1.5), Vector3(0, 0.025, -0.95), Color("e6c020"))


## Courbe de la journée au bas de l'écran « Production ».
static func courbe(n: Node3D, x: float, z: float, l: float) -> void:
	for i in 10:
		var h: float = [0.05, 0.08, 0.11, 0.1, 0.13, 0.15, 0.14, 0.17, 0.16, 0.19][i]
		_b(n, Vector3(l / 14.0, h, 0.004), Vector3(x - l * 0.5 + (i + 0.5) * l / 10.0, 1.19 + h * 0.5, z), Color("49c878") if i < 9 else Color("e8c040"), 0.75)


# ═══════════ Mobilier d'atelier ═══════════

## Chariot de pièces à deux étages ; `genre` : roues, portes, moteurs, caisses.
static func chariot(n: Node3D, x: float, z: float, cap: float, genre: String) -> void:
	var c := _n(n, Vector3(x, 0, z), cap)
	var bleu := Color("2f5f9a")
	for y: float in [0.22, 1.0]:
		if genre == "caisses" or y < 0.5:
			_b(c, Vector3(1.5, 0.05, 0.85), Vector3(0, y, 0), bleu)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_b(c, Vector3(0.05, 1.25, 0.05), Vector3(sx * 0.72, 0.8, sz * 0.4), bleu)
			var r := _c(c, 0.09, 0.05, Vector3(sx * 0.62, 0.09, sz * 0.34), Color("1c1e21"), 0.0, 12)
			r.rotation.x = PI * 0.5
		_b(c, Vector3(0.05, 0.05, 0.85), Vector3(sx * 0.72, 1.42, 0), bleu)
	match genre:
		"roues":
			for i in 5:
				for k: Array in [[0.31, Color("212326"), 0.2], [0.2, Color("c9ccd0"), 0.21]]:
					var r := _c(c, k[0], k[2], Vector3(-0.56 + i * 0.28, 0.57, 0), k[1], 0.0, 20)
					r.rotation = Vector3(0, 0.12, PI * 0.5)
		"portes":
			var teintes: Array[Color] = [Color("b8bcc2"), Color("c4281c"), Color("2a5a9a"), Color("b8bcc2")]
			for i in 4:
				var p := _n(c, Vector3(-0.5 + i * 0.33, 0.27, 0))
				p.rotation.z = -0.09
				_b(p, Vector3(0.07, 0.62, 0.78), Vector3(0, 0.32, 0), teintes[i], 0.0, 0.3)
				for sz: float in [-0.36, 0.36]:
					_b(p, Vector3(0.05, 0.42, 0.05), Vector3(0, 0.83, sz), teintes[i], 0.0, 0.3)
				_b(p, Vector3(0.05, 0.05, 0.76), Vector3(0, 1.04, 0), teintes[i], 0.0, 0.3)
				_b(p, Vector3(0.09, 0.03, 0.14), Vector3(0, 0.5, 0.24), Color("1c1e21"))
		"moteurs":
			for s: float in [-0.36, 0.36]:
				HallVitre.moteur(c, Vector3(s, 0.24, 0), 0.72)
		_:
			var teintes: Array[Color] = [Color("d8a030"), Color("3a7a4a"), Color("b8442e"), Color("4a6fa0")]
			for y: float in [0.25, 1.03]:
				for i in 6:
					var q := Vector3(-0.48 + (i % 3) * 0.48, y + 0.1, -0.2 + (i / 3) * 0.4)
					_b(c, Vector3(0.42, 0.2, 0.34), q, teintes[(i + int(y * 3.0)) % 4])
					_b(c, Vector3(0.36, 0.02, 0.28), q + Vector3(0, 0.1, 0), Color("4a4f55"))


## Poste de montage au bord de la chaîne : servante rouge, établi étroit, visseuse pendue à son équilibreur, écran de consigne.
static func poste(n: Node3D, x: float, z: float, vers_chaine: float, titre: String, accent: Color, h: float) -> void:
	var p := _n(n, Vector3(x, 0, z), 0.0 if vers_chaine < 0.0 else PI)      # +z local : dos à la chaîne
	_b(p, Vector3(2.4, 0.02, 0.95), Vector3(0, 0.012, 0.0), Color("2b2e33"), 0.0, 0.95)
	_b(p, Vector3(0.7, 0.8, 0.45), Vector3(-1.75, 0.48, 0.35), Color("b8281e"), 0.0, 0.35)
	for k in 5:
		_b(p, Vector3(0.62, 0.012, 0.01), Vector3(-1.75, 0.22 + k * 0.14, 0.58), Color("e2e4e3"))
	_b(p, Vector3(0.72, 0.03, 0.47), Vector3(-1.75, 0.9, 0.35), Color("2c3036"))
	for k in 3:
		_b(p, Vector3(0.05, 0.05, 0.24), Vector3(-1.95 + k * 0.18, 0.94, 0.33), [Color("d8a030"), Color("2a5db0"), Color("8d9298")][k])
	# mât, potence et visseuse
	_b(p, Vector3(0.1, 2.9, 0.1), Vector3(1.65, 1.45, 0.45), Color("e6c020"))
	_b(p, Vector3(0.24, 0.03, 0.24), Vector3(1.65, 0.015, 0.45), Color("4a4f55"))
	_b(p, Vector3(1.7, 0.07, 0.07), Vector3(0.85, 2.85, 0.45), Color("e6c020"))
	_c(p, 0.07, 0.14, Vector3(0.25, 2.72, 0.45), Color("2a5db0"))
	_b(p, Vector3(0.012, 1.1, 0.012), Vector3(0.25, 2.1, 0.45), Color("1c1e21"))
	_c(p, 0.035, 0.3, Vector3(0.25, 1.45, 0.45), Color("d8682a"))
	_b(p, Vector3(0.05, 0.05, 0.16), Vector3(0.25, 1.36, 0.5), Color("2c3036"))
	# écran de consigne sur le mât, tourné vers le poste
	var e := _n(p, Vector3(1.55, 1.75, 0.38), -2.2)
	_b(e, Vector3(0.62, 0.4, 0.04), Vector3.ZERO, Color("1c1e21"))
	PosteAccueil.dalle(_n(e, Vector3(0, 0, 0.022)), 0.58, 0.36, accent, titre)
	if h > 0.0:      # numéro du poste, suspendu
		var a := Enseigne.creer(n, titre, "", accent, Color.WHITE, 1.6, 0.4, true, 40.0)
		a.position = Vector3(x, h, z)
		if vers_chaine > 0.0:
			a.rotation.y = PI


## Coin pause : tables, tabourets, distributeur, fontaine, vestiaires, tableau d'affichage. Le fond est vers −x local.
static func pause(n: Node3D, x: float, z: float, cap: float) -> void:
	var p := _n(n, Vector3(x, 0, z), cap)
	for s: float in [-1.0, 1.0]:
		var t := _n(p, Vector3(s * 1.9, 0, 0.4))
		_c(t, 0.55, 0.04, Vector3(0, 0.74, 0), Color("c9a878"), 0.0, 24)
		_c(t, 0.04, 0.72, Vector3(0, 0.37, 0), Color("4a4f55"))
		_c(t, 0.28, 0.02, Vector3(0, 0.02, 0), Color("4a4f55"), 0.0, 18)
		_c(t, 0.035, 0.09, Vector3(0.15, 0.805, 0.1), Color("f4f1e8"), 0.0, 12)
		_c(t, 0.035, 0.09, Vector3(-0.2, 0.805, -0.12), Color("c8322a"), 0.0, 12)
		for k in 4:
			var a := TAU * k / 4.0 + 0.5
			_c(t, 0.17, 0.05, Vector3(cos(a) * 0.92, 0.46, sin(a) * 0.92), Color("2a5db0"), 0.0, 16)
			_c(t, 0.025, 0.44, Vector3(cos(a) * 0.92, 0.23, sin(a) * 0.92), Color("8d9298"), 0.0, 8)
			_c(t, 0.15, 0.02, Vector3(cos(a) * 0.92, 0.01, sin(a) * 0.92), Color("8d9298"), 0.0, 14)
	# distributeur de boissons, éclairé
	var d := _n(p, Vector3(-2.6, 0, -2.2))
	_b(d, Vector3(0.95, 1.85, 0.75), Vector3(0, 0.93, 0), Color("b8281e"), 0.0, 0.35)
	_b(d, Vector3(0.6, 1.3, 0.02), Vector3(-0.12, 1.12, 0.38), Color("20262e"), 0.0, 0.2)
	for r in 5:
		for k in 5:
			_c(d, 0.034, 0.16, Vector3(-0.35 + k * 0.115, 0.62 + r * 0.24, 0.395), [Color("e8b030"), Color("3fa050"), Color("d84a2a"), Color("4f9fe8"), Color("f0f0ea")][(k + r) % 5], 0.45, 10)
	_b(d, Vector3(0.14, 0.3, 0.02), Vector3(0.33, 1.2, 0.38), Color("bfe6f4"), 0.6)
	# vestiaires
	for k in 6:
		var v := Vector3(-1.4 + k * 0.42, 0.95, -2.3)
		_b(p, Vector3(0.4, 1.9, 0.5), v, Color("5f7f9c") if k % 2 else Color("6f8fac"), 0.0, 0.45)
		for y in 3:
			_b(p, Vector3(0.22, 0.012, 0.01), v + Vector3(0, 0.6 + y * 0.05, 0.255), Color("2c3036"))
		_b(p, Vector3(0.03, 0.1, 0.02), v + Vector3(0.13, 0.05, 0.26), Color("2c3036"))
	# tableau d'affichage : sécurité, plannings
	var a := _n(p, Vector3(2.4, 0, -2.3))
	for s: float in [-0.85, 0.85]:
		_b(a, Vector3(0.06, 2.1, 0.06), Vector3(s, 1.05, 0), Color("4a4f55"))
	_b(a, Vector3(1.8, 1.15, 0.04), Vector3(0, 1.5, 0), Color("b08a58"), 0.0, 0.9)
	_b(a, Vector3(1.8, 0.24, 0.05), Vector3(0, 2.12, 0), Color("2f7a4a"))
	Enseigne.texte(a, "SÉCURITÉ : 214 JOURS SANS ACCIDENT", Color.WHITE, 0.09, 1.7, 14.0).position = Vector3(0, 2.12, 0.03)
	for i in 7:
		var f := _b(a, Vector3(0.24, 0.32, 0.006), Vector3(-0.68 + (i % 4) * 0.45, 1.75 - (i / 4) * 0.45, 0.025), [Color("f6f3ea"), Color("f2d060"), Color("a8d0e8"), Color("f6f3ea")][i % 4])
		f.rotation.z = sin(i * 2.7) * 0.06
		for k in 4:
			_b(a, Vector3(0.15, 0.008, 0.002), Vector3(-0.68 + (i % 4) * 0.45, 1.83 - (i / 4) * 0.45 - k * 0.05, 0.03), Color("5a6068"))


# ═══════════ Bureau d'études ═══════════

## Maquette de style à l'échelle `e`, en argile, sur sa table ; `modele` : identifiant du catalogue.
static func maquette(n: Node3D, x: float, z: float, cap: float, e: float) -> void:
	var p := _n(n, Vector3(x, 0, z), cap)
	_b(p, Vector3(1.1, 0.06, 2.3), Vector3(0, 0.8, 0), Color("d8d4c8"))
	_b(p, Vector3(0.95, 0.7, 2.0), Vector3(0, 0.4, 0), Color("4a5058"))
	_b(p, Vector3(1.0, 0.08, 2.1), Vector3(0, 0.04, 0), Color("2c3036"))
	for i in 9:      # règle graduée au bord du marbre
		_b(p, Vector3(0.1 if i % 2 == 0 else 0.05, 0.004, 0.012), Vector3(0.48, 0.833, -1.0 + i * 0.25), Color("2c3036"))
	HallVitre.argile(_n(p, Vector3(0, 0.835, 0)), "a110", e)
	# portique de mesure
	for s: float in [-0.5, 0.5]:
		_b(p, Vector3(0.05, 0.85, 0.05), Vector3(s, 1.25, 0.35), Color("c8ccd0"), 0.0, 0.3, 0.5)
	_b(p, Vector3(1.05, 0.06, 0.06), Vector3(0, 1.68, 0.35), Color("c8ccd0"), 0.0, 0.3, 0.5)
	_b(p, Vector3(0.03, 0.4, 0.03), Vector3(0.1, 1.48, 0.35), Color("d8682a"))


## Table de travail à deux écrans et son siège ; l'opérateur est du côté +z local.
static func poste_dessin(n: Node3D, x: float, z: float, cap: float, titres: Array) -> void:
	var p := _n(n, Vector3(x, 0, z), cap)
	_b(p, Vector3(2.0, 0.05, 0.85), Vector3(0, 0.74, 0), Color("d9cfbd"), 0.0, 0.5)
	for s: float in [-0.95, 0.95]:
		_b(p, Vector3(0.05, 0.72, 0.8), Vector3(s, 0.37, 0), Color("5d646d"))
	_b(p, Vector3(0.45, 0.55, 0.6), Vector3(0.68, 0.42, -0.05), Color("e2e4e3"))
	PosteAccueil.ecran(p, Vector3(-0.42, 0.765, -0.15), 0.14, Color("2a5db0"), titres[0])
	PosteAccueil.ecran(p, Vector3(0.24, 0.765, -0.15), -0.14, Color("2a5db0"), titres[1])
	PosteAccueil.clavier(p, Vector3(-0.1, 0.765, 0.2), 0.0)
	PosteAccueil.pot_a_crayons(p, Vector3(0.75, 0.765, -0.2))
	PosteAccueil.bloc_notes(p, Vector3(0.62, 0.765, 0.18), 0.2)
	var s := _n(p, Vector3(-0.05, 0, 0.88))
	_b(s, Vector3(0.48, 0.08, 0.46), Vector3(0, 0.45, 0), Color("39414d"), 0.0, 0.9)
	_b(s, Vector3(0.46, 0.5, 0.06), Vector3(0, 0.78, 0.24), Color("39414d"), 0.0, 0.9)
	_c(s, 0.03, 0.36, Vector3(0, 0.24, 0), Color("8d9298"), 0.0, 8)
	_c(s, 0.27, 0.04, Vector3(0, 0.04, 0), Color("2c3036"), 0.0, 16)


## Mur du bureau d'études, face vers +z : bleus, croquis épinglés, nuancier de matières. Longueur utile 8 m.
static func mur_etudes(n: Node3D, x: float, z: float) -> void:
	var p := _n(n, Vector3(x, 0, z))
	for k in 2:
		HallVitre.bleu(_n(p, Vector3(-2.7 + k * 2.3, 1.95, 0)))
	_b(p, Vector3(1.7, 1.3, 0.03), Vector3(1.9, 1.95, 0), Color("b08a58"), 0.0, 0.9)
	for i in 5:      # croquis de profils, au trait
		var f := _n(p, Vector3(1.35 + (i % 3) * 0.54, 2.25 - (i / 3) * 0.6, 0.022))
		f.rotation.z = sin(i * 3.1) * 0.05
		_b(f, Vector3(0.48, 0.34, 0.004), Vector3.ZERO, Color("f6f3ea"), 0.1)
		for q: Array in [[Vector3(0.36, 0.008, 0.002), Vector3(0, -0.05, 0.003), 0.0], [Vector3(0.12, 0.008, 0.002), Vector3(-0.12, 0.0, 0.003), 0.35], [Vector3(0.13, 0.008, 0.002), Vector3(0.0, 0.045, 0.003), 0.0], [Vector3(0.12, 0.008, 0.002), Vector3(0.11, 0.012, 0.003), -0.55]]:
			_b(f, q[0], q[1], [Color("2a5db0"), Color("b8442e"), Color("2c3036")][i % 3]).rotation.z = q[2]
		for s: float in [-0.11, 0.11]:
			_c(f, 0.036, 0.003, Vector3(s, -0.065, 0.003), Color("2c3036")).rotation.x = PI * 0.5
	_b(p, Vector3(1.1, 1.3, 0.03), Vector3(3.5, 1.95, 0), Color("2c3036"))
	var teintes: Array[Color] = [Color("c02a2a"), Color("d8782a"), Color("e8b020"), Color("3a7a3a"), Color("2a5db0"), Color("1d2f5a"), Color("f2f2ee"), Color("a8adb3"), Color("7a4a2a"), Color("d8c4a0"), Color("3a3d42"), Color("6a2a6a")]
	for i in 12:
		_b(p, Vector3(0.28, 0.24, 0.02), Vector3(3.18 + (i % 3) * 0.32, 2.4 - (i / 3) * 0.3, 0.02), teintes[i], 0.05, 0.3)


## Lampes suspendues au-dessus d'une table de `l` m (émissives).
static func suspensions(n: Node3D, x: float, z: float, y: float, plafond: float, l: float) -> void:
	for s: float in [-1.0, 0.0, 1.0]:
		var q := Vector3(x + s * l * 0.33, y, z)
		var c := _c(n, 0.2, 0.16, q, Color("22262c"), 0.0, 18)
		(c.mesh as CylinderMesh).top_radius = 0.07
		_c(n, 0.15, 0.02, q - Vector3(0, 0.08, 0), Color("fff0d0"), 0.89, 16)
		_b(n, Vector3(0.012, plafond - y, 0.012), Vector3(q.x, (plafond + y) * 0.5, z), Color("22262c"))
