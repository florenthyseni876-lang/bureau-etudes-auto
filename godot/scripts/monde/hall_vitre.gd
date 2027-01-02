class_name HallVitre
extends RefCounted
## Le hall que l'on voit derrière la façade vitrée d'un magasin de pièces, de l'école, de la banque ou du centre technique. On n'y
## entre pas : la porte ouvre le panneau du lieu, et l'on voit derrière lui le décor et la personne au guichet (PersonnelLieux).
##
## Repère : origine au milieu de la façade, au sol ; +z vers la rue, le hall va jusqu'à z = −profondeur. Tout est fusionné par
## Ville ou DecorRegion ; aucune lumière réelle : murs, plafonniers et écrans sont légèrement émissifs, davantage la nuit.

const PORTEE_MEUBLES := 110.0     ## m
const HAUT := 3.3                 ## hauteur de l'ouverture
const PROFONDEUR := 6.5
const LARGEURS := {"magasin": 14.0, "ecole": 17.0, "banque": 14.0, "bureau": 19.0}

static var _vitre: StandardMaterial3D


static func a_un_hall(q: Dictionary) -> bool:
	return LARGEURS.has(q.type) and q.id != "cc_pins"


static func largeur(q: Dictionary) -> float:
	return minf(float(LARGEURS[q.type]), (float(q.w) if absf(q.n.y) > 0.5 else float(q.d)) - 3.0)


static func _m(c: Color, rugosite: float = 0.7, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	return Outils3D.materiau(c, rugosite, metal, emission)


static func bloc(n: Node3D, taille: Vector3, pos: Vector3, c: Color, emission: float = 0.0, rugosite: float = 0.7) -> MeshInstance3D:
	var mi := Outils3D.boite(n, taille, pos, _m(c, rugosite, 0.0, emission))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


const HALLS := &"halls_vitres"
const VEILLEUSE := 0.22
static var _eclairage := 1.0


## Hall fondu en peu de maillages : ses lumières baissent de 20 h à 7 h 30, le magasin est fermé.
static func inscrire(hall: Node3D) -> void:
	for g: Node in hall.find_children("*", "MeshInstance3D", true, false):
		if (g as MeshInstance3D).material_override is ShaderMaterial:
			g.add_to_group(HALLS)
			(g as MeshInstance3D).set_instance_shader_parameter(&"eclairage", _eclairage)


static func regler_heure(minute: float, arbre: SceneTree) -> void:
	var h := fposmod(minute / 60.0, 24.0)
	var voulu := VEILLEUSE if h >= 20.0 or h < 7.5 else 1.0
	if voulu != _eclairage:
		_eclairage = voulu
		arbre.call_group(HALLS, "set_instance_shader_parameter", &"eclairage", voulu)


static func _n(parent: Node3D, pos: Vector3, lacet: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = lacet
	parent.add_child(n)
	return n


## Construit le hall du lieu q dans `racine` (déjà placée au milieu de la façade). Renvoie la place de la personne au guichet
## et le point qu'elle regarde, dans le même repère ; vide si la partie se ferme pendant la construction. `souffler` (Regions.tranche)
## rend la main entre deux étapes quand on bâtit en roulant ; sans lui, tout est fait d'un coup.
static func construire(racine: Node3D, q: Dictionary, souffler := Callable()) -> Dictionary:
	var l := largeur(q)
	var accent := Monde.couleur(int(q.enseigne))
	var clair := accent if accent.get_luminance() > 0.12 else accent.lightened(0.25)
	_coque(racine, l, clair)
	var deja := racine.get_child_count()
	if souffler.is_valid() and not await souffler.call():
		return {}
	var g := Vector3(minf(2.6, l * 0.5 - 2.0), 0.14, -2.5)
	match str(q.type):
		"magasin":
			await _magasin(racine, l, clair, souffler)
			if souffler.is_valid() and not await souffler.call():
				return {}
		"ecole":
			_ecole(racine, l, clair)
			g = Vector3(l * 0.5 - 2.4, 0.14, -2.0)
		"banque":
			_banque(racine, l, clair)
			g = Vector3(0.0, 0.14, -3.4)
		"bureau":
			_bureau(racine, l, clair)
			g = Vector3(2.8, 0.14, -2.2)
	_guichet(_n(racine, g), clair)
	Outils3D.limiter_la_portee(racine, deja, PORTEE_MEUBLES)
	return {"ici": g + Vector3(-0.35, 0, -0.85), "vers": g + Vector3(-0.35, 0, 3.0)}


static func _coque(n: Node3D, l: float, accent: Color) -> void:
	var p := PROFONDEUR
	bloc(n, Vector3(l, 0.06, p), Vector3(0, 0.11, -p * 0.5), Color("cfcac0"), 0.12, 0.35)
	bloc(n, Vector3(l, HAUT, 0.06), Vector3(0, HAUT * 0.5, -p + 0.03), Color("efeadf"), 0.3)
	bloc(n, Vector3(l, 0.5, 0.02), Vector3(0, HAUT - 0.45, -p + 0.07), accent, 0.3)
	for s: float in [-1.0, 1.0]:
		bloc(n, Vector3(0.06, HAUT, p), Vector3(s * (l * 0.5 - 0.03), HAUT * 0.5, -p * 0.5), Color("e4dfd3"), 0.24)
	bloc(n, Vector3(l, 0.06, p), Vector3(0, HAUT - 0.03, -p * 0.5), Color("e8e8e4"), 0.2)
	for i in maxi(2, int(l / 4.0)):
		for z: float in [-1.8, -4.6]:
			bloc(n, Vector3(1.6, 0.03, 0.4), Vector3((i + 0.5) * l / maxi(2, int(l / 4.0)) - l * 0.5, HAUT - 0.07, z), Color("fff6e4"), 0.85)
	# façade : vitrage, montants, porte à deux battants au milieu, soubassement
	if _vitre == null:
		_vitre = StandardMaterial3D.new()
		_vitre.albedo_color = Color(0.72, 0.84, 0.9, 0.08)
		_vitre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_vitre.roughness = 0.05
		_vitre.metallic = 0.1
	var v := Outils3D.boite(n, Vector3(l, HAUT - 0.1, 0.03), Vector3(0, HAUT * 0.5, 0.0), _vitre)
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var alu := Color("3c4149")
	var nb := roundi((l * 0.5 - 1.05) / 1.9)
	for s: float in [-1.0, 1.0]:
		for i in nb + 1:
			bloc(n, Vector3(0.07, HAUT, 0.12), Vector3(s * (1.05 + i * (l * 0.5 - 1.05) / nb), HAUT * 0.5, 0.0), alu)
		bloc(n, Vector3(l * 0.5 - 1.05, 0.28, 0.12), Vector3(s * (l * 0.25 + 0.525), 0.2, 0.0), alu)
		bloc(n, Vector3(0.05, 0.9, 0.08), Vector3(s * 0.12, 1.25, 0.07), Color("d8dadd"), 0.0, 0.3)
	bloc(n, Vector3(l, 0.1, 0.14), Vector3(0, HAUT - 0.05, 0.0), alu)
	bloc(n, Vector3(2.1, 0.08, 0.12), Vector3(0, 2.45, 0.0), alu)
	bloc(n, Vector3(0.05, 2.4, 0.08), Vector3(0, 1.25, 0.0), alu)
	bloc(n, Vector3(2.2, 0.02, 1.4), Vector3(0, 0.15, -0.9), accent.darkened(0.35))      # tapis d'entrée


## Comptoir garni de 2,6 m, la face tournée vers la rue.
static func _guichet(n: Node3D, accent: Color) -> void:
	bloc(n, Vector3(2.6, 0.96, 0.75), Vector3(0, 0.48, 0), Color("d9d2c4"), 0.1)
	bloc(n, Vector3(2.62, 0.3, 0.77), Vector3(0, 0.62, 0), accent, 0.12)
	bloc(n, Vector3(2.8, 0.05, 0.92), Vector3(0, 0.985, 0), Color("6e5238"), 0.05, 0.4)
	PosteAccueil.comptoir(n, 1.01, accent)


static func affiche(n: Node3D, pos: Vector3, l: float, h: float, fond: Color, titre: String, sous: String, lacet: float = 0.0) -> void:
	var a := _n(n, pos, lacet)
	bloc(a, Vector3(l + 0.06, h + 0.06, 0.02), Vector3.ZERO, Color("33373d"))
	bloc(a, Vector3(l, h, 0.02), Vector3(0, 0, 0.006), fond, 0.35)
	Enseigne.texte(a, titre, Color.WHITE, h * 0.16, l * 0.9, 22.0).position = Vector3(0, h * 0.22, 0.02)
	Enseigne.texte(a, sous, Color("fff2c0"), h * 0.11, l * 0.9, 16.0).position = Vector3(0, -h * 0.2, 0.02)


static func plante(n: Node3D, pos: Vector3, s: float) -> void:
	Outils3D.cylindre(n, 0.22, 0.4, pos + Vector3(0, 0.2, 0), _m(Color("b9623a"), 0.8), 12).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := Outils3D.multimesh(n, Arbres.maillage(Arbres.Essence.BUISSON), [Transform3D(Basis().scaled(Vector3(0.42, 0.75, 0.42) * s), pos + Vector3(0, 0.75 * s, 0))],
		Arbres.materiau(), [Color("6f9f4a")], 60.0)
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Fauteuil d'attente, l'assise vers +z local.
static func fauteuil(n: Node3D, pos: Vector3, lacet: float, c: Color) -> void:
	var f := _n(n, pos, lacet)
	bloc(f, Vector3(0.7, 0.36, 0.66), Vector3(0, 0.25, 0), c, 0.05)
	bloc(f, Vector3(0.7, 0.5, 0.16), Vector3(0, 0.62, -0.28), c.darkened(0.12), 0.05)
	for s: float in [-1.0, 1.0]:
		bloc(f, Vector3(0.12, 0.56, 0.66), Vector3(s * 0.36, 0.34, 0), c.darkened(0.2), 0.05)


# ═══════════ Magasin de pièces ═══════════

static func _magasin(n: Node3D, l: float, accent: Color, souffler: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var cartons: Array[Color] = [Color("c8322a"), Color("2a5db0"), Color("e8b020"), Color("e9e5da"), Color("3f8a4a"), Color("b98a52")]
	# rayonnages garnis sur tout le fond
	var nb := int((l - 1.0) / 2.6)
	for k in nb:
		var r := _n(n, Vector3((k + 0.5) * (l - 0.8) / nb - (l - 0.8) * 0.5, 0.14, -PROFONDEUR + 0.4))
		var large := (l - 0.8) / nb - 0.12
		if souffler.is_valid() and not await souffler.call():
			return
		for s: float in [-1.0, 1.0]:
			bloc(r, Vector3(0.05, 2.2, 0.5), Vector3(s * large * 0.5, 1.1, 0), Color("3a5a8a"))
		for y in 5:
			bloc(r, Vector3(large, 0.035, 0.5), Vector3(0, 0.12 + y * 0.48, 0), Color("aeb3ba"))
			var x := -large * 0.5 + 0.08
			while x < large * 0.5 - 0.2 and y < 4 or x < large * 0.5 - 0.5 and y == 4:
				var t := Vector3(rng.randf_range(0.16, 0.42), rng.randf_range(0.16, 0.38), 0.34)
				if rng.randf() < 0.9:
					var c := cartons[rng.randi() % cartons.size()]
					bloc(r, t, Vector3(x + t.x * 0.5, 0.14 + y * 0.48 + t.y * 0.5, 0.05), c, 0.08)
					bloc(r, Vector3(t.x * 0.6, t.y * 0.28, 0.01), Vector3(x + t.x * 0.5, 0.14 + y * 0.48 + t.y * 0.55, 0.225), Color("f6f3ea"), 0.1)
				x += t.x + 0.03
	if souffler.is_valid() and not await souffler.call():
		return
	# pneus empilés, bidons d'huile en pyramide derrière la vitrine
	var gomme := _m(Color("26282b"), 0.9)
	var jante := _m(Color("c9ccd0"), 0.35, 0.7)
	for q: Vector3 in [Vector3(-l * 0.5 + 0.9, 4, -1.0), Vector3(-l * 0.5 + 1.75, 3, -1.15), Vector3(-l * 0.5 + 0.95, 5, -2.0)]:
		for i in int(q.y):
			Outils3D.cylindre(n, 0.36, 0.2, Vector3(q.x, 0.25 + i * 0.215, q.z), gomme, 18).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Outils3D.cylindre(n, 0.22, 0.206, Vector3(q.x, 0.25 + i * 0.215, q.z), jante, 14).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if souffler.is_valid() and not await souffler.call():
		return
	var x0 := l * 0.5 - 1.9
	bloc(n, Vector3(1.9, 0.3, 0.8), Vector3(x0 + 0.65, 0.29, -0.8), Color("e8e4da"), 0.1)
	for y in 3:
		for i in 5 - y:
			var c: Color = [Color("d8322a"), Color("e8b020"), Color("2a5db0")][(i + y) % 3]
			var p := Vector3(x0 + i * 0.32 + y * 0.16, 0.6 + y * 0.34, -0.8)
			bloc(n, Vector3(0.27, 0.3, 0.2), p, c, 0.1, 0.4)
			bloc(n, Vector3(0.08, 0.05, 0.08), p + Vector3(0.07, 0.17, 0), Color("22252b"))
			bloc(n, Vector3(0.18, 0.13, 0.01), p + Vector3(0, 0, 0.103), Color("f6f3ea"), 0.15)
	if souffler.is_valid() and not await souffler.call():
		return
	affiche(n, Vector3(-l * 0.5 + 0.08, 1.9, -3.6), 1.5, 1.0, accent.darkened(0.15), "FREINAGE", "Disques et plaquettes", PI * 0.5)
	affiche(n, Vector3(l * 0.5 - 0.08, 1.9, -3.9), 1.5, 1.0, Color("2a5db0"), "HUILES · FILTRES", "Conseil gratuit", -PI * 0.5)


# ═══════════ École ═══════════

static func _ecole(n: Node3D, l: float, accent: Color) -> void:
	# tableau blanc et son schéma de moteur
	var t := _n(n, Vector3(-l * 0.5 + 5.0, 1.75, -PROFONDEUR + 0.09))
	bloc(t, Vector3(4.6, 1.5, 0.03), Vector3.ZERO, Color("9aa0a8"))
	bloc(t, Vector3(4.5, 1.4, 0.03), Vector3(0, 0, 0.006), Color("fbfbf8"), 0.45)
	var bleu := Color("2a5db0")
	for k in 4:
		var x := -1.7 + k * 0.42
		for q: Array in [[Vector3(0.025, 0.7, 0.01), Vector3(x - 0.15, 0.1, 0)], [Vector3(0.025, 0.7, 0.01), Vector3(x + 0.15, 0.1, 0)], [Vector3(0.28, 0.14, 0.01), Vector3(x, [0.25, -0.02, -0.02, 0.25][k], 0)],
				[Vector3(0.03, 0.4, 0.01), Vector3(x, [0.0, -0.25, -0.25, 0.0][k], 0)]]:
			bloc(t, q[0], (q[1] as Vector3) + Vector3(0, 0, 0.024), bleu, 0.2)
	bloc(t, Vector3(1.8, 0.05, 0.01), Vector3(-1.07, -0.48, 0.024), Color("c8322a"), 0.2)
	Enseigne.texte(t, "1 · 3 · 4 · 2", Color("c8322a"), 0.16, 1.6, 22.0).position = Vector3(1.1, 0.4, 0.03)
	Enseigne.texte(t, "Admission · Compression\nCombustion · Échappement", Color("2a2d33"), 0.1, 2.2, 18.0).position = Vector3(1.05, -0.15, 0.03)
	# tables et chaises des élèves, face au tableau
	for r in 2:
		for k in 3:
			var p := Vector3(-l * 0.5 + 2.4 + k * 2.4, 0.14, -4.1 + r * 1.75)
			bloc(n, Vector3(1.5, 0.04, 0.55), p + Vector3(0, 0.74, 0), Color("c9a878"), 0.08, 0.5)
			for s: float in [-0.68, 0.68]:
				bloc(n, Vector3(0.05, 0.72, 0.5), p + Vector3(s, 0.36, 0), Color("6b7078"))
			bloc(n, Vector3(0.3, 0.015, 0.22), p + Vector3(-0.3, 0.77, 0.02), Color("f6f3ea"), 0.15)
			bloc(n, Vector3(0.22, 0.03, 0.28), p + Vector3(0.35, 0.775, 0), accent, 0.12)
			for s: float in [-0.35, 0.35]:
				bloc(n, Vector3(0.4, 0.04, 0.38), p + Vector3(s, 0.45, 0.55), accent.darkened(0.1), 0.05)
				bloc(n, Vector3(0.4, 0.34, 0.03), p + Vector3(s, 0.72, 0.74), accent.darkened(0.1), 0.05)
				bloc(n, Vector3(0.34, 0.43, 0.03), p + Vector3(s, 0.22, 0.6), Color("6b7078"))
	moteur(n, Vector3(l * 0.5 - 4.9, 0.14, -4.6), 1.0)
	affiche(n, Vector3(l * 0.5 - 2.6, 1.9, -PROFONDEUR + 0.1), 2.4, 1.1, accent.darkened(0.2), "CAP · BTS · INGÉNIEUR", "Inscriptions toute l'année")
	plante(n, Vector3(l * 0.5 - 0.6, 0.14, -0.8), 1.1)


## Moteur d'étude sur son support : bloc, culasse, courroie, échappement, alternateur.
static func moteur(parent: Node3D, pos: Vector3, e: float) -> void:
	var n := _n(parent, pos)
	n.scale = Vector3.ONE * e
	var p := Vector3.ZERO
	var fonte := _m(Color("5d646d"), 0.45, 0.6)
	var alu := _m(Color("b9bec5"), 0.35, 0.7)
	for s: float in [-1.0, 1.0]:
		bloc(n, Vector3(0.06, 0.7, 0.6), p + Vector3(s * 0.45, 0.35, 0), Color("c8322a"))
	for q: Array in [[Vector3(0.85, 0.42, 0.42), Vector3(0, 0.95, 0), fonte], [Vector3(0.8, 0.18, 0.36), Vector3(0, 1.25, 0), alu], [Vector3(0.74, 0.08, 0.26), Vector3(0, 1.38, 0), _m(Color("c8322a"), 0.4)],
			[Vector3(0.7, 0.16, 0.34), Vector3(0, 0.67, 0), _m(Color("33373d"), 0.6)]]:
		Outils3D.boite(n, q[0], p + (q[1] as Vector3), q[2]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q: Array in [[0.15, Vector3(0.46, 0.85, 0.05)], [0.09, Vector3(0.46, 1.18, 0.1)], [0.07, Vector3(0.46, 1.0, -0.17)]]:
		var c := Outils3D.cylindre(n, q[0], 0.06, p + (q[1] as Vector3), alu, 16)
		c.rotation.z = PI * 0.5
	for k in 4:
		var c := Outils3D.cylindre(n, 0.03, 0.34, p + Vector3(-0.3 + k * 0.2, 1.12, 0.3), _m(Color("8a5a3a"), 0.5, 0.5), 8)
		c.rotation.x = 0.8


# ═══════════ Banque ═══════════

static func _banque(n: Node3D, l: float, accent: Color) -> void:
	# boiserie du fond, nom, horloge ; vitre de protection de part et d'autre du guichet
	bloc(n, Vector3(l - 0.2, 2.5, 0.05), Vector3(0, 1.4, -PROFONDEUR + 0.1), Color("8a6848"), 0.12, 0.45)
	for i in 8:
		bloc(n, Vector3(0.05, 2.5, 0.07), Vector3((i + 0.5) * l / 8.0 - l * 0.5, 1.4, -PROFONDEUR + 0.12), Color("6b4f36"), 0.08)
	Enseigne.texte(n, "BANQUE DU QUARTIER", Color("f4e6b8"), 0.3, 6.0, 30.0).position = Vector3(0, 2.3, -PROFONDEUR + 0.2)
	for s: float in [-1.0, 1.0]:
		var b := _n(n, Vector3(s * 3.0, 0.14, -3.4))
		bloc(b, Vector3(2.4, 0.96, 0.75), Vector3(0, 0.48, 0), Color("d9d2c4"), 0.1)
		bloc(b, Vector3(2.42, 0.3, 0.77), Vector3(0, 0.62, 0), accent, 0.12)
		bloc(b, Vector3(2.5, 0.05, 0.85), Vector3(0, 0.985, 0), Color("6e5238"), 0.05, 0.4)
		PosteAccueil.ecran(b, Vector3(-0.5, 1.01, 0.05), 0.0, accent, "GUICHET %d" % (1 if s < 0.0 else 3))
		PosteAccueil.presentoir(b, Vector3(0.6, 1.01, 0.1), 0.0, accent)
	# salon d'attente
	bloc(n, Vector3(3.2, 0.015, 2.0), Vector3(-l * 0.5 + 2.0, 0.147, -1.5), accent.lightened(0.15), 0.08, 0.95)
	fauteuil(n, Vector3(-l * 0.5 + 0.9, 0.14, -1.6), PI * 0.5, Color("c9b48a"))
	fauteuil(n, Vector3(-l * 0.5 + 3.0, 0.14, -1.6), -PI * 0.5, Color("c9b48a"))
	bloc(n, Vector3(0.7, 0.05, 0.7), Vector3(-l * 0.5 + 1.95, 0.55, -1.6), Color("6e5238"), 0.05, 0.4)
	bloc(n, Vector3(0.1, 0.4, 0.1), Vector3(-l * 0.5 + 1.95, 0.34, -1.6), Color("6b7078"))
	plante(n, Vector3(l * 0.5 - 0.7, 0.14, -0.9), 1.3)
	plante(n, Vector3(-l * 0.5 + 0.6, 0.14, -3.0), 1.1)
	affiche(n, Vector3(l * 0.5 - 0.08, 1.8, -2.4), 1.6, 1.1, accent, "PRÊT AUTO", "Réponse en un jour", -PI * 0.5)


# ═══════════ Centre technique ═══════════

static func _bureau(n: Node3D, l: float, accent: Color) -> void:
	# maquette de style, en argile, sur son plateau
	var x := -l * 0.5 + 4.2
	Outils3D.cylindre(n, 2.35, 0.14, Vector3(x, 0.21, -2.9), _m(Color("dfe3e7"), 0.3, 0.1, 0.12), 36).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	argile(_n(n, Vector3(x, 0.28, -2.9), 0.9), "a110", 1.0)
	# mur de plans et d'écrans
	for k in 3:
		bleu(_n(n, Vector3(-l * 0.5 + 2.2 + k * 2.5, 1.85, -PROFONDEUR + 0.1)))
	# postes de travail
	for k in 2:
		var b := _n(n, Vector3(l * 0.5 - 1.6 - k * 2.6, 0.14, -5.0))
		bloc(b, Vector3(2.0, 0.05, 0.85), Vector3(0, 0.74, 0), Color("d8d2c6"), 0.08, 0.5)
		for s: float in [-0.95, 0.95]:
			bloc(b, Vector3(0.05, 0.72, 0.8), Vector3(s, 0.37, 0), Color("6b7078"))
		PosteAccueil.ecran(b, Vector3(-0.4, 0.765, -0.15), 0.12, accent, "SOUFFLERIE")
		PosteAccueil.ecran(b, Vector3(0.3, 0.765, -0.15), -0.12, accent, "CHÂSSIS 04")
		PosteAccueil.clavier(b, Vector3(-0.1, 0.765, 0.2), 0.0)
	Enseigne.texte(n, "CENTRE TECHNIQUE", Color.WHITE, 0.26, 6.0, 30.0).position = Vector3(l * 0.5 - 3.4, HAUT - 0.45, -PROFONDEUR + 0.1)
	plante(n, Vector3(l * 0.5 - 0.6, 0.14, -0.9), 1.3)


## Maquette en argile d'une voiture du catalogue, à l'échelle `e`, roues posées à y = 0.
static func argile(n: Node3D, modele: String, e: float) -> void:
	var fiche := Catalogues.voiture(modele)
	if fiche.is_empty():
		return
	var g := CarrosseriesVille.gabarit(fiche)
	var mi := MeshInstance3D.new()
	mi.name = "Maquette"
	mi.mesh = CarrosseriesVille.maillage(g)
	mi.material_override = _m(Color("c79a72"), 0.75, 0.0, 0.06)
	mi.scale = Vector3.ONE * e
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var r := float(g.rayon_roue) * e
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var c := Outils3D.cylindre(n, r, 0.2 * e, Vector3(sx * (float(g.W) * 0.5 - 0.13) * e, r, sz * float(g.WB) * 0.5 * e), _m(Color("33373d"), 0.8), 18)
			c.rotation.z = PI * 0.5


## Plan technique de 2,1 × 1,3 m, face vers +z : quadrillage et profil de voiture au trait blanc.
static func bleu(p: Node3D) -> void:
	bloc(p, Vector3(2.1, 1.3, 0.02), Vector3.ZERO, Color("1f4f8a"), 0.35)
	for i in 9:
		bloc(p, Vector3(2.0, 0.006, 0.01), Vector3(0, -0.55 + i * 0.14, 0.01), Color("4f7fb8"), 0.35)
	for q: Array in [[Vector3(1.5, 0.02, 0.01), Vector3(0, -0.2, 0.016)], [Vector3(0.7, 0.02, 0.01), Vector3(0.05, 0.22, 0.016)], [Vector3(0.02, 0.24, 0.01), Vector3(-0.75, -0.08, 0.016)], [Vector3(0.02, 0.24, 0.01), Vector3(0.75, -0.08, 0.016)],
			[Vector3(0.5, 0.02, 0.01), Vector3(-0.5, 0.05, 0.016)], [Vector3(0.4, 0.02, 0.01), Vector3(0.55, 0.05, 0.016)]]:
		bloc(p, q[0], q[1], Color("e8f0f8"), 0.5)
	for s: float in [-0.45, 0.45]:
		var c := Outils3D.cylindre(p, 0.15, 0.01, Vector3(s, -0.2, 0.016), _m(Color("e8f0f8"), 0.5, 0.0, 0.5), 18)
		c.rotation.x = PI * 0.5


## Place du guichet dans le monde.
static func guichet_monde(racine: Node3D, g: Dictionary) -> Dictionary:
	return {"ici": racine.transform * (g.ici as Vector3), "vers": racine.transform * (g.vers as Vector3)}
