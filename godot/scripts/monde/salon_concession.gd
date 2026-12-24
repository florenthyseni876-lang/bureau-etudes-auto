class_name SalonConcession
extends RefCounted
## Aménagement du hall d'une concession (Concession._hall) : mur du fond habillé de bois et d'affiches des modèles exposés, plafond à
## baffles et rails de spots, anneau lumineux et liseré sur chaque estrade, salon d'attente et coin café, mur des jantes et des
## teintes. Aucune lumière réelle : tout ce qui éclaire est une matière émissive. Repère de la concession, +z vers le fond.

const HAUT_BOIS := 2.7


static func _m(c: Color, rugosite: float = 0.7, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	return Outils3D.materiau(c, rugosite, metal, emission)


static func _anneau(n: Node3D, interieur: float, exterieur: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = interieur
	t.outer_radius = exterieur
	t.rings = 40
	t.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return mi


## `modeles` : [identifiant, couleur] des voitures du hall, dans l'ordre des estrades (Vitrines.neuves). `souffler` rend la main
## entre deux étapes (Concession._souffler) ; faux si la partie se ferme : on abandonne.
static func meubler(n: Node3D, plan: Dictionary, c: Dictionary, murs: Node3D, modeles: Array, souffler: Callable) -> void:
	var x0: float = plan.sx0
	var x1: float = plan.sx1
	var z0: float = plan.zb0
	var z1: float = plan.zb1
	var hh: float = plan.Hs
	var accent := Monde.couleur(c.fond)
	if accent.get_luminance() < 0.05:
		accent = accent.lightened(0.22)
	_fond(n, x0, x1, z1)
	if not await souffler.call():
		return
	# une grande affiche par voiture : son profil dans un paysage
	for i in modeles.size():
		var a := Node3D.new()
		a.position = Vector3(x0 + (x1 - x0) * (i + 0.5) / modeles.size(), 4.35, z1 - 0.24)
		a.rotation.y = PI
		n.add_child(a)
		await _affiche_modele(a, str(modeles[i][0]), Monde.couleur(int(modeles[i][1])), accent, i, souffler)
		if not await souffler.call():
			return
	_plafond(n, x0, x1, z0, z1, hh)
	if not await souffler.call():
		return
	_estrades(n, x0, x1, (z0 + z1) * 0.5 + 0.6, hh, accent, modeles.size())
	if not await souffler.call():
		return
	_salon(n, murs, x0, z0, accent)
	if not await souffler.call():
		return
	_accessoires(n, murs, x1, z0, z1, accent)
	# allée de l'entrée : tapis, puis moquette autour du bureau de vente
	var p: Vector2 = plan.porte
	HallVitre.bloc(n, Vector3(2.4, 0.02, 2.0), Vector3(p.x, 0.07, z0 + 1.2), Color("3a3f47"), 0.0, 0.95)
	HallVitre.bloc(n, Vector3(4.6, 0.015, 3.0), Vector3(p.x + 4.4, 0.068, z0 + 1.9), accent.lerp(Color("5b6068"), 0.6), 0.03, 0.95)


static func _fond(n: Node3D, x0: float, x1: float, z1: float) -> void:
	var l := x1 - x0
	var cx := (x0 + x1) * 0.5
	# lambris de bois à lames verticales, plinthe, filet lumineux au-dessus
	HallVitre.bloc(n, Vector3(l - 0.3, HAUT_BOIS, 0.05), Vector3(cx, HAUT_BOIS * 0.5 + 0.06, z1 - 0.2), Color("8f6a45"), 0.07, 0.5)
	var nb := int(l / 0.42)
	for i in nb:
		HallVitre.bloc(n, Vector3(0.16, HAUT_BOIS - 0.12, 0.05), Vector3(x0 + (i + 0.5) * l / nb, HAUT_BOIS * 0.5 + 0.1, z1 - 0.24), Color("b38a5c") if i % 3 else Color("a47a4e"), 0.09, 0.5)
	HallVitre.bloc(n, Vector3(l - 0.3, 0.05, 0.12), Vector3(cx, HAUT_BOIS + 0.1, z1 - 0.24), Color("fff1d4"), 0.85)
	HallVitre.bloc(n, Vector3(l - 0.3, 0.16, 0.08), Vector3(cx, 0.14, z1 - 0.27), Color("3c3a38"))


## Affiche de 5,4 × 2,5 m, face vers +z : ciel en dégradé, collines ou ville, route, profil de la voiture, nom et accroche.
static func _affiche_modele(n: Node3D, modele: String, couleur: Color, accent: Color, k: int, souffler: Callable) -> void:
	var l := 5.4
	var h := 2.5
	HallVitre.bloc(n, Vector3(l + 0.14, h + 0.14, 0.06), Vector3.ZERO, Color("23262c"))
	var ciels: Array = [[Color("f7c98a"), Color("5f8fc8")], [Color("cfe6f4"), Color("3f7fc0")], [Color("f2a98f"), Color("4a4f8c")]]
	var ciel: Array = ciels[k % 3]
	for i in 6:
		HallVitre.bloc(n, Vector3(l, h / 6.0, 0.02), Vector3(0, h * 0.5 - (i + 0.5) * h / 6.0, 0.03), (ciel[1] as Color).lerp(ciel[0], i / 5.0), 0.4)
	var loin := (ciel[1] as Color).darkened(0.35)
	if k % 3 == 2:      # ville
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 14:
			var t := rng.randf_range(0.35, 1.0)
			HallVitre.bloc(n, Vector3(0.36, t, 0.01), Vector3(-l * 0.5 + 0.2 + i * 0.384, -0.62 + t * 0.5, 0.045), loin.lightened(rng.randf() * 0.12), 0.35)
	else:               # montagnes ou collines
		for q: Array in ([[-1.6, 2.4, 1.2], [0.3, 3.0, 1.0], [1.7, 1.9, 1.3]] if k % 3 == 1 else [[-1.2, 3.0, 0.6], [1.2, 3.0, 0.75]]):
			var p := PrismMesh.new()
			p.size = Vector3(q[1], q[2], 0.012)
			var mi := MeshInstance3D.new()
			mi.mesh = p
			mi.material_override = _m(loin if k % 3 == 1 else Color("4f7a48"), 0.8, 0.0, 0.3)
			mi.position = Vector3(q[0], -0.62 + float(q[2]) * 0.5, 0.046)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
	HallVitre.bloc(n, Vector3(l, 0.63, 0.02), Vector3(0, -0.935, 0.05), Color("4c5057"), 0.3)
	for i in 6:
		HallVitre.bloc(n, Vector3(0.5, 0.03, 0.01), Vector3(-l * 0.5 + 0.5 + i * 0.9, -1.12, 0.062), Color("f0ece0"), 0.4)
	if not await souffler.call():
		return
	# le vrai profil du modèle, aplati contre l'affiche
	var fiche := Catalogues.voiture(modele)
	if not fiche.is_empty():
		var g := CarrosseriesVille.gabarit(fiche)
		var e := 3.1 / float(g.L)
		var prof := Node3D.new()
		prof.position = Vector3(-0.75, -1.02, 0.085)
		prof.basis = Basis.from_scale(Vector3(e, e, e * 0.03)) * Basis(Vector3.UP, PI * 0.5)
		n.add_child(prof)
		var mi := MeshInstance3D.new()
		mi.name = "Profil"
		mi.mesh = CarrosseriesVille.maillage(g)
		mi.material_override = _m(couleur, 0.6, 0.0, 0.3)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prof.add_child(mi)
		for s: float in [-0.5, 0.5]:
			for q: Array in [[float(g.rayon_roue), Color("1c1e21"), 0.0], [float(g.rayon_roue) * 0.62, Color("c9ccd0"), 0.006]]:
				var r := Outils3D.cylindre(n, float(q[0]) * e, 0.012, prof.position + Vector3(s * float(g.WB) * e, float(g.rayon_roue) * e, 0.045 + float(q[2])), _m(q[1], 0.5, 0.0, 0.2), 18)
				r.rotation.x = PI * 0.5
				r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not await souffler.call():
		return
	var nom := str(fiche.get("libelle", ""))
	HallVitre.bloc(n, Vector3(1.75, h, 0.02), Vector3(l * 0.5 - 0.875, 0, 0.066), accent, 0.35)
	var encre := Color("1c1c1c") if accent.get_luminance() > 0.45 else Color.WHITE
	Enseigne.texte(n, nom, encre, 0.27, 1.55, 40.0).position = Vector3(l * 0.5 - 0.875, 0.72, 0.085)
	Enseigne.texte(n, ["Prenez la route\ndu bon côté", "Plus haut,\nplus loin", "La ville\nvous va bien"][k % 3], encre, 0.17, 1.5, 32.0).position = Vector3(l * 0.5 - 0.875, 0.12, 0.085)
	Enseigne.texte(n, "ESSAI GRATUIT", encre, 0.14, 1.5, 28.0).position = Vector3(l * 0.5 - 0.875, -0.85, 0.085)


static func _plafond(n: Node3D, x0: float, x1: float, z0: float, z1: float, hh: float) -> void:
	var l := x1 - x0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	# baffles acoustiques en bois au-dessus de l'allée, gaines apparentes, deux rails de spots
	for i in int(l / 1.3):
		HallVitre.bloc(n, Vector3(0.07, 0.34, 4.2), Vector3(x0 + 0.65 + i * 1.3, hh - 0.35, z0 + 2.6), Color("a8804f"), 0.08, 0.6)
	var g := Outils3D.cylindre(n, 0.26, l - 0.5, Vector3(cx, hh - 0.42, z1 - 1.4), _m(Color("b9bec4"), 0.4, 0.6), 14)
	g.rotation.z = PI * 0.5
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in int(l / 3.2):
		HallVitre.bloc(n, Vector3(0.5, 0.06, 0.24), Vector3(x0 + 1.8 + i * 3.2, hh - 0.7, z1 - 1.4), Color("6d7278"))
	for z: float in [cz - 1.8, z1 - 2.6]:
		HallVitre.bloc(n, Vector3(l - 1.4, 0.05, 0.05), Vector3(cx, hh - 0.75, z), Color("22252a"))
		for i in int(l / 1.9):
			var x := x0 + 1.4 + i * 1.9
			var s := Outils3D.cylindre(n, 0.065, 0.24, Vector3(x, hh - 0.92, z + 0.05), _m(Color("22252a"), 0.5), 10)
			s.rotation.x = -0.6
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var f := Outils3D.cylindre(n, 0.055, 0.02, Vector3(x, hh - 1.02, z + 0.12), _m(Color("fff3d8"), 0.4, 0.0, 0.89), 10)
			f.rotation.x = -0.6
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _estrades(n: Node3D, x0: float, x1: float, z: float, hh: float, accent: Color, nb: int) -> void:
	for i in nb:
		var x := x0 + (x1 - x0) * (i + 0.5) / nb
		# moquette ronde, liseré lumineux au pied de l'estrade, grand anneau suspendu
		Outils3D.cylindre(n, 3.0, 0.02, Vector3(x, 0.066, z), _m(accent.lerp(Color("5b6068"), 0.72), 0.95, 0.0, 0.02), 40).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_anneau(n, 2.29, 2.36, Vector3(x, 0.12, z), _m(Color("fff6e6"), 0.4, 0.0, 0.85))
		_anneau(n, 1.75, 1.87, Vector3(x, hh - 1.7, z), _m(Color("fff6e6"), 0.4, 0.0, 0.89))
		_anneau(n, 1.72, 1.9, Vector3(x, hh - 1.63, z), _m(Color("2a2d33"), 0.5))
		for k in 3:
			var a := TAU * k / 3.0
			HallVitre.bloc(n, Vector3(0.015, 1.6, 0.015), Vector3(x + cos(a) * 1.8, hh - 0.83, z + sin(a) * 1.8), Color("2a2d33"))


## Salon d'attente, contre le mur de gauche de la façade : tapis, canapés, table basse, meuble à café, plantes.
static func _salon(n: Node3D, murs: Node3D, x0: float, z0: float, accent: Color) -> void:
	var s := Node3D.new()
	s.position = Vector3(x0 + 3.0, 0.06, z0 + 2.7)
	n.add_child(s)
	HallVitre.bloc(s, Vector3(4.4, 0.015, 3.2), Vector3(0, 0.01, 0), Color("d9cdb6"), 0.05, 0.95)
	HallVitre.bloc(s, Vector3(4.0, 0.016, 2.8), Vector3(0, 0.012, 0), Color("6d7f86"), 0.04, 0.95)
	HallVitre.bloc(s, Vector3(3.7, 0.017, 2.5), Vector3(0, 0.014, 0), Color("8fa0a4"), 0.04, 0.95)
	_canape(s, Vector3(-1.7, 0, 0), PI * 0.5, 2.2, Color("51606b"), accent)
	HallVitre.fauteuil(s, Vector3(1.55, 0, -0.55), -PI * 0.5, Color("c98a4a"))
	HallVitre.fauteuil(s, Vector3(1.55, 0, 0.6), -PI * 0.5, Color("c98a4a"))
	Outils3D.cylindre(s, 0.5, 0.05, Vector3(-0.1, 0.42, 0), _m(Color("b38a5c"), 0.45), 24)
	Outils3D.cylindre(s, 0.05, 0.4, Vector3(-0.1, 0.2, 0), _m(Color("33373d"), 0.5), 10)
	Outils3D.cylindre(s, 0.3, 0.02, Vector3(-0.1, 0.03, 0), _m(Color("33373d"), 0.5), 18)
	for q: Array in [[-0.25, 0.1, 0.3, Color("c8322a")], [-0.05, -0.18, -0.4, Color("2a5db0")]]:
		var m := HallVitre.bloc(s, Vector3(0.21, 0.012, 0.29), Vector3(q[0], 0.452, q[1]), q[3], 0.08)
		m.rotation.y = q[2]
	Outils3D.cylindre(s, 0.035, 0.08, Vector3(0.2, 0.485, 0.12), _m(Color("f4f1e8"), 0.4), 12)
	# coin café contre le mur
	var b := Node3D.new()
	b.position = Vector3(x0 + 0.55, 0.06, z0 + 5.5)
	b.rotation.y = PI * 0.5
	n.add_child(b)
	HallVitre.bloc(b, Vector3(1.8, 0.86, 0.55), Vector3(0, 0.45, 0), Color("ece7da"), 0.05)
	HallVitre.bloc(b, Vector3(1.86, 0.05, 0.6), Vector3(0, 0.9, 0), Color("8f6a45"), 0.04, 0.4)
	for i in 2:
		HallVitre.bloc(b, Vector3(0.84, 0.7, 0.015), Vector3(-0.43 + i * 0.86, 0.48, 0.28), Color("f6f3ea"), 0.05)
		HallVitre.bloc(b, Vector3(0.14, 0.02, 0.02), Vector3(-0.43 + i * 0.86, 0.76, 0.3), Color("8d9298"))
	HallVitre.bloc(b, Vector3(0.34, 0.42, 0.36), Vector3(-0.5, 1.14, -0.02), Color("22252a"), 0.0, 0.3)
	HallVitre.bloc(b, Vector3(0.24, 0.1, 0.01), Vector3(-0.5, 1.26, 0.165), Color("8fd0f0"), 0.6)
	HallVitre.bloc(b, Vector3(0.26, 0.02, 0.14), Vector3(-0.5, 0.95, 0.2), Color("b9bec4"), 0.0, 0.3)
	for i in 5:
		Outils3D.cylindre(b, 0.036, 0.075, Vector3(0.0 + (i % 3) * 0.1, 0.965, 0.05 - (i / 3) * 0.1), _m(Color("f4f1e8"), 0.4), 10)
	Outils3D.cylindre(b, 0.13, 0.34, Vector3(0.6, 1.1, 0), _m(Color("9fd0e8"), 0.2, 0.0, 0.1), 16)
	HallVitre.affiche(b, Vector3(0, 1.95, -0.33), 1.5, 0.8, Color("6e4a30"), "CAFÉ OFFERT", "Servez-vous")
	for q: Vector3 in [Vector3(x0 + 0.75, 0.06, z0 + 0.8), Vector3(x0 + 0.75, 0.06, z0 + 13.0)]:
		HallVitre.plante(n, q, 1.5)
	Outils3D.mur(murs, Vector3(0.9, 0.9, 2.3), s.position + Vector3(-1.7, 0.45, 0))
	Outils3D.mur(murs, Vector3(0.8, 0.9, 1.9), s.position + Vector3(1.55, 0.45, 0.02))
	Outils3D.mur(murs, Vector3(1.0, 0.5, 1.0), s.position + Vector3(-0.1, 0.25, 0))
	Outils3D.mur(murs, Vector3(0.6, 1.2, 1.9), b.position + Vector3(0, 0.6, 0))


## Canapé de longueur `l`, l'assise vers +z local.
static func _canape(n: Node3D, pos: Vector3, lacet: float, l: float, c: Color, coussin: Color) -> void:
	var f := Node3D.new()
	f.position = pos
	f.rotation.y = lacet
	n.add_child(f)
	HallVitre.bloc(f, Vector3(l - 0.03, 0.24, 0.79), Vector3(0, 0.22, 0), c.darkened(0.15), 0.03, 0.9)
	HallVitre.bloc(f, Vector3(l - 0.02, 0.5, 0.2), Vector3(0, 0.58, -0.32), c, 0.03, 0.9)
	for i in 3:
		HallVitre.bloc(f, Vector3((l - 0.4) / 3.0 - 0.02, 0.14, 0.62), Vector3((i - 1) * (l - 0.4) / 3.0, 0.4, 0.08), c.lightened(0.08), 0.03, 0.9)
	for s: float in [-1.0, 1.0]:
		HallVitre.bloc(f, Vector3(0.18, 0.5, 0.82), Vector3(s * (l * 0.5 - 0.09), 0.36, 0), c, 0.03, 0.9)
		var p := HallVitre.bloc(f, Vector3(0.36, 0.34, 0.12), Vector3(s * (l * 0.5 - 0.42), 0.63, -0.14), coussin if s > 0.0 else Color("e8e2d2"), 0.05, 0.95)
		p.rotation = Vector3(-0.3, 0, s * 0.12)


## Mur de l'atelier : cloison claire, présentoir de jantes, nuancier des teintes, coin financement, table haute.
static func _accessoires(n: Node3D, murs: Node3D, x1: float, z0: float, z1: float, accent: Color) -> void:
	var a := Node3D.new()
	a.position = Vector3(x1 - 0.04, 0.06, (z0 + z1) * 0.5)
	a.rotation.y = -PI * 0.5      # +z local vers l'intérieur du hall, +x local vers le fond
	n.add_child(a)
	HallVitre.bloc(a, Vector3(z1 - z0 - 0.4, 6.4, 0.05), Vector3(0, 3.2, 0), Color("e9e4d8"), 0.16)
	HallVitre.bloc(a, Vector3(z1 - z0 - 0.4, 0.8, 0.06), Vector3(0, 5.2, 0.01), accent, 0.2)
	Enseigne.texte(a, "ACCESSOIRES · FINANCEMENT · ENTRETIEN", Color("1c1c1c") if accent.get_luminance() > 0.45 else Color.WHITE, 0.4, 10.0, 60.0).position = Vector3(0, 5.2, 0.06)
	# jantes sur panneau de bois
	HallVitre.bloc(a, Vector3(4.4, 2.5, 0.05), Vector3(3.6, 2.35, 0.03), Color("a47a4e"), 0.08, 0.5)
	for i in 6:
		_jante(a, Vector3(2.2 + (i % 3) * 1.4, 2.95 - (i / 3) * 1.2, 0.12), 5 + i % 4, [Color("d0d3d7"), Color("3a3d42"), Color("b9a06a")][i % 3])
	# nuancier : douze teintes de carrosserie
	HallVitre.bloc(a, Vector3(2.7, 1.9, 0.05), Vector3(-0.6, 2.35, 0.03), Color("2a2d33"))
	var teintes: Array[Color] = [Color("c02a2a"), Color("d8782a"), Color("e8b020"), Color("3a7a3a"), Color("2a8a8a"), Color("2a5db0"), Color("1d2f5a"), Color("6a2a6a"), Color("f2f2ee"), Color("a8adb3"), Color("5a5f66"), Color("17181b")]
	for i in 12:
		HallVitre.bloc(a, Vector3(0.52, 0.36, 0.03), Vector3(-0.6 - 0.93 + (i % 4) * 0.62, 2.85 - (i / 4) * 0.46, 0.06), teintes[i], 0.1, 0.25)
	Enseigne.texte(a, "Vos couleurs", Color("f0ece0"), 0.14, 2.2, 24.0).position = Vector3(-0.6, 1.58, 0.07)
	HallVitre.affiche(a, Vector3(-4.0, 2.35, 0.05), 2.4, 1.9, accent.darkened(0.12), "CRÉDIT AUTO", "Comptant, crédit, reprise")
	# table haute et brochures sous le nuancier
	var t := Vector3(-0.6, 0, 0.75)
	Outils3D.cylindre(a, 0.4, 0.04, t + Vector3(0, 1.06, 0), _m(Color("b38a5c"), 0.45), 22)
	Outils3D.cylindre(a, 0.04, 1.04, t + Vector3(0, 0.53, 0), _m(Color("33373d"), 0.5), 10)
	Outils3D.cylindre(a, 0.28, 0.02, t + Vector3(0, 0.02, 0), _m(Color("33373d"), 0.5), 18)
	PosteAccueil.presentoir(a, t + Vector3(0, 1.08, -0.05), 0.0, accent)
	HallVitre.plante(n, Vector3(x1 - 0.8, 0.06, z1 - 1.0), 1.6)
	HallVitre.plante(n, Vector3(x1 - 0.75, 0.06, z0 + 0.75), 1.3)
	Outils3D.poteau(murs, 0.4, 1.1, a.transform * (t + Vector3(0, 0.55, 0)))


static func _jante(n: Node3D, pos: Vector3, branches: int, c: Color) -> void:
	var j := Node3D.new()
	j.position = pos
	n.add_child(j)
	var metal := _m(c, 0.35, 0.6, 0.06)
	var t := _anneau(j, 0.36, 0.45, Vector3.ZERO, metal)
	t.rotation.x = PI * 0.5
	var fond := Outils3D.cylindre(j, 0.37, 0.02, Vector3(0, 0, -0.04), _m(Color("1c1e21"), 0.7), 20)
	fond.rotation.x = PI * 0.5
	for k in branches:
		var b := Outils3D.boite(j, Vector3(0.075, 0.36, 0.04), Vector3.ZERO, metal)
		b.transform = Transform3D(Basis(Vector3.BACK, TAU * k / branches), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 0.2, 0.0))
	var m := Outils3D.cylindre(j, 0.08, 0.06, Vector3(0, 0, 0.01), metal, 14)
	m.rotation.x = PI * 0.5
