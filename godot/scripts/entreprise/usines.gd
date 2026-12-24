class_name Usines
extends Interieur
## Intérieurs des deux usines à vendre (portage de js/52u-meca-usines.js, MWU), à visiter même avant l'achat : chaîne
## d'assemblage qui avance (châssis, caisse en apprêt, peinture, voiture finie), stock de pièces, établis et tours (atelier
## Marchand) ; robots de soudure, cabine de peinture, banc d'essai moteur, bureau d'études, pont roulant, chariot et quai
## d'expédition (grande usine du Vallon).
## Repère d'une salle : son centre au sol ; la sortie est au milieu du mur +z.

const SALLES := {"usine1": {"w": 44.0, "d": 30.0, "H": 7.2, "grande": false}, "usine2": {"w": 60.0, "d": 40.0, "H": 9.5, "grande": true}}
## Niveaux d'usine de la carrière de constructeur (js/21 FAC) : [nom, voitures par an].
const NIVEAUX := [["Atelier", 60], ["Fabrique", 600], ["Usine", 6000], ["Grande usine", 50000], ["Complexe industriel", 250000], ["Groupe mondial", 1000000]]
const MODELES := ["clio5", "golf7", "p308", "p208", "bmw320d", "fiat500", "golf4"]
const COULEURS := [0xc4281c, 0x2a5a9a, 0xe8e8e8, 0x2f6a3a, 0xd8a020, 0x1c1c22, 0x7a3a8a]
const APPRET := 0xb8bcc2

var essai_banc := 0.0           ## secondes restantes de l'essai au banc
var regime := 0.0               ## régime du banc (tr/min)
var _t := 0.0
var _unites: Array[Dictionary] = []
var _chaine := {}
var _anim: Array[Callable] = []
var _ecran: Label3D


static func info(id: String) -> Dictionary:
	var p := Immobilier.bien(id)
	var n: Array = NIVEAUX[int(p.fac)]
	return {"nom": p.nom, "fac": int(p.fac), "niveau": n[0], "cap": int(n[1]), "jour": roundi(float(n[1]) / 365.0), "charges": float(p.charges), "capital": float(p.capital), "prix": float(p.prix)}


func _ready() -> void:
	name = "Usines"
	prefixe = "usine:"
	Partie.evenement.connect(func(nom: String, _d: Dictionary) -> void:
		if nom == "joueur:monte":
			_quitter())


func entrer(id: String) -> String:
	if not SALLES.has(id):
		return "Cette usine ne se visite pas."
	if carriere.jeu.mode != "pieton":
		return "Descendez de la voiture (%s) pour entrer dans l'usine." % Reglages.nom_touche("voiture")
	_quitter()
	var t0 := Time.get_ticks_usec()
	var z := Monde.zone(id)
	_installer(id, Vector2(z.x, z.z), 0.0)
	_batir(SALLES[id])
	duree_ms = (Time.get_ticks_usec() - t0) / 1000.0
	_accueillir(Vector3(0, 0, float(SALLES[id].d) * 0.5 - 3.2), PI)
	Partie.emettre("carriere:entre_usine", {"bien": id})
	return ""


func _quitter() -> void:
	super()
	_unites.clear()
	_anim.clear()
	_ecran = null
	essai_banc = 0.0
	regime = 0.0


# ═══════════ Construction ═══════════

func _panonceau(texte: String, p: Vector3, l: float, fond: int, cap := 0.0) -> void:
	var e := Enseigne.creer(_racine, texte, "", Color.hex((fond << 8) | 0xff), Color.WHITE, l, l * 0.2, true, 70.0)
	e.position = p
	e.rotation.y = cap


func _batir(s: Dictionary) -> void:
	var g: bool = s.grande
	var w := float(s.w)
	var d := float(s.d)
	var h := float(s.H)
	var hw := w * 0.5
	var hd := d * 0.5
	var m := Meubles.new()
	var v := Meubles.new()      # vitrages
	m.repere(0, 0, 0)
	v.repere(0, 0, 0)
	AmenagementUsine.sol(_racine, w, d, AmenagementUsine.zones(g))
	# ── coque ──
	for s2: float in [-1.0, 1.0]:
		m.b(w + 1.0, h, 0.5, 0, 0, s2 * (hd + 0.25), 0xc9ccc4, Meubles.ENDUIT)
		m.b(0.5, h, d, s2 * (hw + 0.25), 0, 0, 0xc9ccc4, Meubles.ENDUIT)
		m.b(w, 1.1, 0.06, 0, 0, s2 * (hd - 0.03), 0x4a6a8a)
		m.b(0.06, 1.1, d, s2 * (hw - 0.03), 0, 0, 0x4a6a8a)
		_choc(Vector3(0, 2, s2 * (hd + 0.5)), Vector3(w + 2, 4, 1))
		_choc(Vector3(s2 * (hw + 0.5), 2, 0), Vector3(1, 4, d + 2))
	m.b(w + 1.0, 0.4, d + 1.0, 0, h, 0, 0x8a8e94)
	var pas := 6.0 if g else 7.0
	var u := -hw + 4.0
	while u < hw:   # fermes : deux membrures et leurs diagonales
		m.b(0.18, 0.18, d, u, h - 0.35, 0, 0x3a3f46)
		m.b(0.18, 0.18, d, u, h - 1.05, 0, 0x3a3f46)
		var z := -hd + 1.0
		while z < hd:
			m.b(0.09, 0.62, 0.09, u, h - 0.92, z, 0x3a3f46)
			z += 2.0
		for s2: float in [-1.0, 1.0]:
			m.b(0.4, h - 0.35, 0.3, u, 0, s2 * (hd - 0.15), 0x3a3f46)
		u += pas
	pas = 9.0 if g else 8.0
	u = -hw + 6.0
	while u < hw - 3.0:
		var z := -hd + 6.0
		var rang := 0
		while z < hd - 2.0:
			m.b(4.2, 0.1, 0.5, u, h - 1.3, z, 0xd0d4d8)
			m.lum(4.0, 0.04, 0.36, u, h - 1.34, z, 0xfff4d8)
			if rang % 2 == 0 or not g:
				var li := OmniLight3D.new()
				li.position = Vector3(u, h - 1.9, z)
				li.omni_range = 19.0 if g else 15.0
				li.omni_attenuation = 0.7
				li.light_color = Color(1.0, 0.95, 0.85)
				li.light_energy = 2.6 if g else 1.9
				li.light_specular = 0.3
				_racine.add_child(li)
			z += pas
			rang += 1
		for s2: float in [-1.0, 1.0]:   # verrières hautes
			m.lum(2.4, 1.3, 0.06, u, h - 3.4, s2 * (hd - 0.04), 0xa8c4dc)
			m.b(2.6, 0.08, 0.1, u, h - 3.48, s2 * (hd - 0.05), 0x3a3f46)
			m.b(0.06, 1.3, 0.1, u, h - 3.4, s2 * (hd - 0.05), 0x3a3f46)
		u += pas
	# grande porte roulante et porte de service (sortie)
	m.b(5.4, 4.6, 0.16, 0, 0, hd - 0.1, 0x59616a)
	for k in 9:
		m.b(5.2, 0.05, 0.2, 0, 0.4 + k * 0.5, hd - 0.12, 0x474e56)
	m.b(5.8, 0.3, 0.22, 0, 4.6, hd - 0.14, 0xe6c020)
	for s2: float in [-2.8, 2.8]:
		m.b(0.3, 4.6, 0.22, s2, 0, hd - 0.14, 0xe6c020)
	m.b(1.0, 2.1, 0.2, -4.4, 0, hd - 0.12, 0x2f6a3a)
	m.lum(0.7, 0.2, 0.06, -4.4, 2.25, hd - 0.12, 0x40d070)
	_panonceau("GRANDE USINE DU VALLON" if g else "ATELIER MARCHAND", Vector3(0, h - 2.0, hd - 0.36), 9.0 if g else 7.0, 0x1a4a8a, PI)
	_ligne(m, g)
	_stock(m, g, hw)
	if g:
		_vallon(m, v, hw, hd, h)
	else:
		_marchand(m, hw, hd, h)
	_amenager(g, hw, hd, h)
	_poser(m, _racine, "Usine")
	if not v.v.is_empty():
		var vm := _poser(v, _racine, "Vitrages")
		var ma := StandardMaterial3D.new()
		ma.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ma.albedo_color = Color(0.7, 0.85, 0.95, 0.2)
		ma.roughness = 0.08
		ma.cull_mode = BaseMaterial3D.CULL_DISABLED
		vm.material_override = ma
		vm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ajouter("sortie", _point(-4.4, 1.2, hd - 0.4), "Sortir de l'usine", func() -> void: PanneauxImmo.nuit_noire(carriere, sortir, 0.2), 0.7)
	_ajouter("sortie_porte", _point(0, 1.4, hd - 0.4), "Sortir de l'usine", func() -> void: PanneauxImmo.nuit_noire(carriere, sortir, 0.2), 1.2)
	_process(0.0)


## Pupitres, postes de montage, chariots, coin pause, bureau d'études et équipe au travail (AmenagementUsine, EquipeUsine).
func _amenager(g: bool, hw: float, hd: float, h: float) -> void:
	var n := Node3D.new()
	n.name = "Amenagement"
	_racine.add_child(n)
	var orange := Color("c86a1a")
	var equipe := EquipeUsine.new()
	equipe.name = "Equipe"
	equipe.jeu = carriere.jeu
	var z: float = _chaine.z
	var bu := -22.0 if g else -12.0
	AmenagementUsine.pupitre(n, bu, z + 4.0, 1.8, orange)
	AmenagementUsine.courbe(n, bu, z + 4.066, 1.5)
	var chariots: Array
	if g:
		AmenagementUsine.pupitre(n, -hw + 10.0, -hd + 10.1, 2.2, Color("c01818"))
		for k in 3:
			AmenagementUsine.poste(n, 11.5 + k * 4.6, z + 2.35, -1.0, "POSTE %d" % (12 + k), Color("1a4a8a"), 3.3)
			_choc(Vector3(11.5 + k * 4.6 - 1.75, 0.8, z + 2.7), Vector3(0.8, 1.6, 0.6))
		AmenagementUsine.pause(n, -19.5, 14.0, 0.0)
		chariots = [[-10.0, 11.4, 0.1, "portes"], [-7.0, 11.6, -0.1, "portes"], [-10.0, 14.2, 0.0, "roues"], [-7.0, 14.4, 0.15, "roues"], [-8.4, 16.8, 0.0, "caisses"],
			[6.2, 11.4, 0.0, "moteurs"], [9.4, 11.6, 0.1, "moteurs"], [6.2, 14.4, -0.1, "caisses"], [9.4, 14.6, 0.0, "portes"], [7.8, 16.9, 0.0, "roues"]]
		AmenagementUsine.mot(n, "MONTAGE", -8.1, 9.1)
		AmenagementUsine.mot(n, "MÉCANIQUE", 7.9, 9.1)
		AmenagementUsine.mot(n, "ALLÉE PIÉTONNE", -14.0, 6.7)
		AmenagementUsine.mot(n, "EXPÉDITION", 16.0, 17.9)
		_choc(Vector3(-20.0, 1.0, 11.7), Vector3(6.0, 2.0, 0.7))
		for s: float in [-1.0, 1.0]:
			_choc(Vector3(-19.5 + s * 1.9, 0.5, 14.4), Vector3(1.6, 1.0, 1.6))
		# bureau d'études
		var ex := hw - 8.0
		var ez := -hd + 5.0
		AmenagementUsine.mur_etudes(n, ex - 1.8, -hd + 0.05)
		AmenagementUsine.maquette(n, ex - 5.2, ez + 2.2, 0.35, 0.5)
		AmenagementUsine.poste_dessin(n, ex + 5.4, ez - 2.6, -PI * 0.5, ["AÉRODYNAMIQUE", "TRAIN AVANT"])
		AmenagementUsine.suspensions(n, ex - 1.5, ez + 0.8, 2.35, h - 1.1, 3.2)
		HallVitre.plante(n, Vector3(ex - 6.3, 0.03, ez - 4.2), 1.4)
		_choc(Vector3(ex - 5.2, 0.8, ez + 2.2), Vector3(1.7, 1.6, 2.4))
		_choc(Vector3(ex + 5.4, 0.7, ez - 2.6), Vector3(1.0, 1.4, 2.0))
		equipe.employer("usine2", [
			[11.3, z + 1.85, 11.3, z, ["capot", "capot", "clavier"], "travail"], [15.9, z + 1.85, 15.9, z, ["roue", "capot"], "travail"], [20.3, z + 1.85, 20.3, z, ["capot", "idle"], "travail"],
			[13.5, z - 1.9, 13.5, z, ["capot", "roue"], "travail"], [18.5, z - 1.9, 18.5, z, ["clavier", "capot"], "travail"],
			[bu + 1.35, z + 5.1, bu, z + 4.0, ["clavier", "idle"], "travail"], [-hw + 8.4, -hd + 11.1, -hw + 10.0, -hd + 9.0, ["clavier", "idle", "clavier"], "travail"],
			[ex - 3.0, ez - 2.2, ex - 3.0, ez - 6.0, ["assis"], "ville"], [ex + 4.5, ez - 2.65, ex + 9.0, ez - 2.65, ["assis"], "ville"], [ex - 1.0, ez - 0.35, ex - 1.4, ez + 0.8, ["clavier", "discute", "idle"], "ville"],
			[ex - 3.9, ez + 2.2, ex - 5.2, ez + 2.2, ["clavier", "idle", "discute"], "ville"], [hw - 7.6, 3.4, hw - 3.0, 2.5, ["clavier", "idle"], "travail"],
			[-17.0, 14.2, -17.6, 14.4, ["discute", "idle"], "travail"], [-18.3, 14.9, -17.0, 14.2, ["idle", "discute"], "travail"],
			[0.0, -0.3, 0.0, 5.0, ["assis"], "travail", 0.52, _racine.get_node("Chariot")]])
	else:
		for k in 3:
			AmenagementUsine.poste(n, -7.6 + k * 7.0, z + 2.35, -1.0, "POSTE %d" % (k + 1), orange, 3.0)
			_choc(Vector3(-7.6 + k * 7.0 - 1.75, 0.8, z + 2.7), Vector3(0.8, 1.6, 0.6))
		AmenagementUsine.pause(n, -13.2, 11.4, 0.0)
		_choc(Vector3(-13.6, 1.0, 9.1), Vector3(6.0, 2.0, 0.7))
		for s: float in [-1.0, 1.0]:
			_choc(Vector3(-13.2 + s * 1.9, 0.5, 11.8), Vector3(1.6, 1.0, 1.6))
		chariots = [[-5.1, 7.4, 0.05, "portes"], [-5.1, 9.5, -0.05, "roues"], [-5.1, 11.6, 0.0, "moteurs"], [13.4, 3.6, 0.2, "caisses"]]
		AmenagementUsine.mot(n, "MONTAGE", 11.0, 1.5)
		AmenagementUsine.mot(n, "ALLÉE PIÉTONNE", -6.0, 3.8)
		# bureau d'études : plancher de bois, cloison basse, maquette, poste de dessin
		var bx := hw - 5.0
		var bz := -hd + 5.0
		_dalle(Vector2(bx - 4.6, -hd), Vector2(hw, bz + 2.6), 0.012, 1)
		AmenagementUsine.mur_etudes(n, bx - 0.3, -hd + 0.05)
		AmenagementUsine.maquette(n, bx + 3.4, bz + 0.6, 0.1, 0.45)
		AmenagementUsine.poste_dessin(n, bx - 2.6, bz - 3.2, 0.0, ["CHÂSSIS", "MOTEUR"])
		AmenagementUsine.suspensions(n, bx, bz, 2.4, h - 1.1, 3.0)
		for q: Array in [[Vector3(0.08, 1.05, 5.2), Vector3(bx - 4.6, 0.525, bz - 2.3)], [Vector3(3.2, 1.05, 0.08), Vector3(bx - 3.0, 0.525, bz + 2.6)]]:
			HallVitre.bloc(n, q[0], q[1], Color("5d7a94"))
			HallVitre.bloc(n, (q[0] as Vector3) * Vector3(1, 0, 1) + Vector3(0.05, 0.05, 0.05), (q[1] as Vector3) * Vector3(1, 2, 1), Color("d9cfbd"))
			_choc(q[1], q[0])
		HallVitre.plante(n, Vector3(bx - 4.0, 0.02, bz + 2.0), 1.3)
		_choc(Vector3(bx + 3.4, 0.8, bz + 0.6), Vector3(1.2, 1.6, 2.4))
		_choc(Vector3(bx - 2.6, 0.7, bz - 3.2), Vector3(2.0, 1.4, 0.9))
		equipe.employer("usine1", [
			[-7.8, z + 1.95, -7.8, z, ["capot", "clavier", "capot"], "travail"], [-0.8, z + 1.95, -0.8, z, ["roue", "capot"], "travail"], [6.2, z + 1.95, 6.2, z, ["capot", "idle"], "travail"],
			[2.6, z - 1.95, 2.6, z, ["capot", "roue"], "travail"], [-6.0, -hd + 5.6, -6.0, -hd + 4.0, ["clavier", "capot"], "travail"], [3.0, -hd + 1.75, 3.0, -hd, ["capot", "clavier"], "travail"],
			[bu + 1.35, z + 5.1, bu, z + 4.0, ["clavier", "idle"], "travail"], [bx - 2.65, bz - 2.3, bx - 2.65, bz - 6.0, ["assis"], "ville"], [bx + 0.6, bz - 1.1, bx, bz, ["clavier", "discute", "idle"], "ville"]])
	for q: Array in chariots:
		AmenagementUsine.chariot(n, q[0], q[1], q[2], q[3])
		_choc(Vector3(q[0], 0.8, q[1]), Vector3(1.6, 1.6, 1.0))
	Outils3D.fusionner(n)
	_racine.add_child(equipe)


## Chaîne d'assemblage : tapis, voitures à cinq stades, tableau de production.
func _ligne(m: Meubles, g: bool) -> void:
	var u1 := 27.0 if g else 14.0
	var z := -4.0 if g else -3.0
	var long := u1 * 2.0
	m.b(long + 2, 0.42, 2.6, 0, 0, z, 0x2c3036)
	m.b(long + 2, 0.03, 1.7, 0, 0.42, z, 0x1c1e22)
	for s: float in [-1.2, 1.2]:
		m.b(long + 2, 0.04, 0.18, 0, 0.42, z + s, 0xe6c020)
	var u := -u1
	while u <= u1:
		m.b(0.22, 0.4, 2.9, u, 0, z, 0x454b53)
		u += 3.0
	if g:
		_choc(Vector3(-5.25, 1, z), Vector3(44.5, 2, 3.4))
		_choc(Vector3(20.5, 1, z), Vector3(14, 2, 3.4))
	else:
		_choc(Vector3(0, 1, z), Vector3(28, 2, 3.2))
	_chaine = {"u0": -u1, "long": long, "z": z, "vitesse": 1.5 if g else 0.9, "g": g}
	var n := 7 if g else 4
	for i in n:
		var r := Node3D.new()
		r.name = "Voiture%d" % i
		r.rotation.y = PI * 0.5
		_racine.add_child(r)
		# plateforme nue : longerons, plancher, moteur, essieux
		var c := Meubles.new()
		c.repere(0, 0, 0)
		c.b(1.3, 0.06, 3.0, 0, 0.36, -0.1, 0x6a727a)
		for s: float in [-1.0, 1.0]:
			c.b(0.14, 0.14, 3.9, s * 0.6, 0.34, 0, 0x4a5058)
			c.b(0.1, 0.5, 0.1, s * 0.62, 0.42, 1.1, 0x4a5058)
		c.b(1.2, 0.3, 0.08, 0, 0.42, 0.85, 0x5a626a)
		c.b(0.75, 0.5, 0.55, 0, 0.45, 1.45, 0x9aa0a8, Meubles.METAL_)
		c.b(0.5, 0.1, 0.4, 0, 0.95, 1.45, 0x2a2c30)
		for e: float in [-1.28, 1.32]:
			c.b(1.5, 0.09, 0.12, 0, 0.3, e, 0x3a3f46)
			for s: float in [-1.0, 1.0]:
				c.b(0.05, 0.28, 0.28, s * 0.76, 0.2, e, 0xb4b8c0)
		var plate := _poser(c, r, "Plateforme")
		var modele: String = MODELES[i % MODELES.size()]
		var brute := _caisse(r, modele, APPRET)
		var finie := _caisse(r, modele, COULEURS[i % COULEURS.size()])
		_unites.append({"r": r, "ph": i / float(n), "plate": plate, "brute": brute, "finie": finie, "stade": -1})
	_panonceau("CHAÎNE D'ASSEMBLAGE" if g else "PETITE CHAÎNE DE MONTAGE", Vector3(-12.0 if g else 0.0, 5.4 if g else 4.2, z), 7.0 if g else 5.5, 0xc86a1a)
	for s: float in [-1.0, 1.0]:   # suspentes du panneau
		m.b(0.04, 4.0, 0.04, (-12.0 if g else 0.0) + s * 2.2, 5.4 if g else 4.2, z - 0.1, 0x2a2c30)
	# pupitre et tableau de production
	var bu := -22.0 if g else -12.0
	var bz := z + 4.0
	m.b(1.7, 0.95, 0.08, bu, 1.1, bz, 0x1a1c20)
	m.lum(1.6, 0.85, 0.02, bu, 1.15, bz + 0.05, 0x0b3a1c)
	var t := Enseigne.texte(_racine, "PRODUCTION\n%s" % ("EN MARCHE" if g else "EN SERVICE"), Color("7affa0"), 0.17, 1.4, 25.0)
	t.position = Vector3(bu, 1.7, bz + 0.075)
	_choc(Vector3(bu, 1, bz), Vector3(1.8, 2, 0.6))
	var id := dedans
	_ajouter("tableau", _point(bu, 1.5, bz + 0.1), "Tableau de production : capacité de l'usine", func() -> void: PanneauxImmo.production(carriere, id), 0.8)


func _caisse(parent: Node3D, modele: String, couleur: int) -> Carrosserie:
	var c := Carrosserie.new()
	parent.add_child(c)
	c.construire_modele(modele, Color.hex((couleur << 8) | 0xff))
	for ph in c.phares:
		ph.visible = false
	c.visible = false
	return c


## Rayonnages le long du mur ouest.
func _stock(m: Meubles, g: bool, hw: float) -> void:
	var rangs := [-14, -6, 2, 10, 18] if g else [-7, 0, 7]
	var long := 6.0 if g else 5.6
	var x := -hw + 1.4
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	for z: float in rangs:
		for e: float in [-long * 0.5, 0.0, long * 0.5]:
			for s: float in [-0.6, 0.6]:
				m.b(0.1, 3.4, 0.1, x + s, 0, z + e, 0x2a5db0)
		for l in 4:
			m.b(1.35, 0.07, long, x, 0.45 + l * 0.9, z, 0xe07a20)
			var p := z - long * 0.5 + 0.55
			while p < z + long * 0.5 - 0.4:
				if rng.randf() > 0.14:
					m.b(0.95, rng.randf_range(0.35, 0.65), 0.75, x, 0.52 + l * 0.9, p, [0xb08a58, 0xa87c48, 0x3a6aa8, 0xc89a62, 0x8a9098][rng.randi() % 5])
				p += 0.95
		_choc(Vector3(x, 1.8, z), Vector3(1.6, 3.6, long + 0.2))
	_panonceau("STOCK DE PIÈCES", Vector3(-hw + 0.12, 4.6, float(rangs[1])), 3.6, 0x3a3f46, PI * 0.5)


func _porte_quai(m: Meubles, hw: float, z: float, l: float, h: float) -> void:
	m.b(0.16, h, l, hw - 0.1, 0, z, 0x59616a)
	for j in int(h / 0.5) - 1:
		m.b(0.2, 0.05, l - 0.2, hw - 0.12, 0.4 + j * 0.5, z, 0x474e56)
	m.b(0.24, 0.3, l + 0.4, hw - 0.14, h, z, 0xe6c020)
	for s: float in [-1.0, 1.0]:
		m.b(0.24, h, 0.25, hw - 0.14, 0, z + s * (l * 0.5 + 0.1), 0xe6c020)


func _palette(m: Meubles, x: float, z: float, h: float, couleur: int) -> void:
	for s: float in [-0.5, 0.0, 0.5]:
		m.b(0.12, 0.1, 1.2, x + s, 0, z, 0xa07a4a)
	m.b(1.2, 0.04, 1.2, x, 0.1, z, 0xa07a4a)
	m.b(1.05, h, 1.05, x, 0.14, z, couleur)
	m.b(1.07, 0.05, 1.07, x, 0.14 + h * 0.5, z, Meubles.fonce(couleur))
	_choc(Vector3(x, 0.8, z), Vector3(1.3, 1.6, 1.3))


func _libelle_bureau() -> String:
	return "Quartier général de %s" % carriere.marque.G.co if carriere.siege(dedans) else "Bureau d'études : nom de la marque, capacité"


func _finie(x: float, z: float, cap: float, i: int) -> void:
	# siège de la marque : ses propres modèles en vente attendent au quai
	var gamme := carriere.marque.en_vente() if carriere.siege(dedans) else []
	var c: Node3D
	if gamme.is_empty():
		c = _caisse(_racine, MODELES[i % MODELES.size()], COULEURS[(i + 2) % COULEURS.size()])
	else:
		c = Voiture3dBE.creer((gamme[-1 - i % gamme.size()] as Dictionary).snap)
		_racine.add_child(c)
	c.position = Vector3(x, 0, z)
	c.rotation.y = cap
	c.visible = true
	_choc(Vector3(x, 0.8, z), Vector3(2.0 + 2.2 * absf(sin(cap)), 1.6, 2.0 + 2.4 * absf(cos(cap))))


## Table à plans inclinée et son dessin au trait.
func _table_plans(m: Meubles, x: float, z: float) -> void:
	m.b(3.2, 0.06, 1.5, x, 0.92, z, 0xd8d4c8)
	for a: float in [-1.45, 1.45]:
		for b: float in [-0.6, 0.6]:
			m.b(0.07, 0.92, 0.07, x + a, 0, z + b, 0x4a4f55)
	m.b(2.8, 0.008, 1.2, x, 0.98, z, 0x16406e)
	_epure(m, x, 0.99, z)
	_choc(Vector3(x, 0.7, z), Vector3(3.3, 1.4, 1.6))


## Silhouette de voiture en traits clairs, à plat sur la table.
func _epure(m: Meubles, x: float, y: float, z: float) -> void:
	var p := [Vector2(-1.1, 0.25), Vector2(-1.05, 0.02), Vector2(-0.6, -0.08), Vector2(-0.25, -0.33), Vector2(0.35, -0.34), Vector2(0.75, -0.06), Vector2(1.08, 0.0), Vector2(1.12, 0.25), Vector2(-1.1, 0.25)]
	for i in p.size() - 1:
		for k in 9:
			var q: Vector2 = (p[i] as Vector2).lerp(p[i + 1], k / 8.0)
			m.b(0.035, 0.004, 0.02, x + q.x, y, z + q.y, 0xe8f4ff)
	for r: float in [-0.66, 0.68]:
		for k in 16:
			m.b(0.022, 0.004, 0.022, x + r + cos(k * TAU / 16) * 0.17, y, z + 0.25 + sin(k * TAU / 16) * 0.17, 0xe8f4ff)


## Pièce mobile : maillage à part, posé dans `parent`.
func _piece(parent: Node3D, dessin: Callable, p := Vector3.ZERO) -> MeshInstance3D:
	var c := Meubles.new()
	c.repere(0, 0, 0)
	dessin.call(c)
	var mi := _poser(c, parent, "Piece")
	mi.position = p
	return mi


# ── Atelier de fabrication Marchand ──

func _marchand(m: Meubles, hw: float, hd: float, h: float) -> void:
	for x: float in [-10.0, -3.5, 3.0, 9.5]:
		m.repere(x, -hd + 0.9, 0)
		m.meuble("workbench", {"w": 3.2}, 0)
		m.repere(0, 0, 0)
		_choc(Vector3(x, 0.9, -hd + 0.9), Vector3(3.2, 1.8, 0.9))
	_panonceau("ÉTABLIS", Vector3(0, h - 1.4, -hd + 0.36), 3.0, 0x8a6a44)
	# tours : le mandrin tourne
	for x: float in [-12.0, -6.0]:
		var z := -hd + 4.6
		m.b(2.6, 0.75, 0.9, x, 0, z, 0x3a6a8a)
		m.b(2.6, 0.12, 0.6, x, 0.75, z, 0x8a9098, Meubles.METAL_)
		m.b(0.6, 0.6, 0.8, x - 0.95, 0.87, z, 0x3a6a8a)
		m.b(0.4, 0.35, 0.4, x + 0.95, 0.87, z, 0x3a6a8a)
		m.b(0.35, 0.14, 0.5, x + 0.2, 0.87, z, 0x2a2c30)
		m.b(2.6, 0.9, 0.04, x, 0.87, z - 0.45, 0x2c4a5a)
		var ch := _piece(_racine, func(c: Meubles) -> void:
			for k in 4:
				c.b(0.16, 0.44, 0.44, 0, -0.22, 0, 0xb4b8c0)
				c.b(0.17, 0.1, 0.5, 0, -0.05, 0, 0x2a2c30), Vector3(x - 0.55, 1.17, z))
		_anim.append(func(t: float, _d: float) -> void: ch.rotation.x = t * 14.0)
		_choc(Vector3(x, 0.9, z), Vector3(2.8, 1.8, 1.2))
	for k in 2:
		_porte_quai(m, hw, -2.0 + k * 7.0, 3.6, 3.4)
		_palette(m, hw - 2.6, -2.8 + k * 7.0, 0.8, 0xc09a60)
		_palette(m, hw - 2.6, -1.2 + k * 7.0, 0.55, 0xd8d8d4)
	_panonceau("EXPÉDITION", Vector3(hw - 0.36, h - 1.8, 1.5), 4.0, 0x3a7a4a, -PI * 0.5)
	_finie(8.0, 8.5, PI * 0.5 + 0.2, 0)
	var bx := hw - 5.0
	var bz := -hd + 5.0
	_table_plans(m, bx, bz)
	_panonceau("BUREAU D'ÉTUDES", Vector3(bx, h - 2.2, -hd + 0.36), 4.2, 0x2a5db0)
	var id := dedans
	_ajouter("bureau", _point(bx, 1.0, bz), _libelle_bureau(), func() -> void: PanneauxImmo.bureau_etudes(carriere, id), 0.9)
	_ajouter("quai", _point(hw - 1.0, 1.4, 1.5), "Quai d'expédition", func() -> void: PanneauxImmo.expedition(id), 1.0)


# ── Grande usine du Vallon ──

func _vallon(m: Meubles, v: Meubles, hw: float, hd: float, h: float) -> void:
	var z := -4.0
	var id := dedans
	# cabine de peinture au-dessus de la chaîne, bras qui passent
	for s: float in [-1.0, 1.0]:
		v.b(14, 3.4, 0.06, 1, 0.45, z + s * 2.5, 0xb8d8f0)
		m.b(14.2, 0.2, 0.2, 1, 3.85, z + s * 2.5, 0x2a5db0)
		for e: float in [-7.0, 0.0, 7.0]:
			m.b(0.2, 3.9, 0.2, 1 + e, 0, z + s * 2.5, 0x2a5db0)
	m.b(15, 0.3, 6, 1, 4.05, z, 0x6a727a)
	for e: float in [-4.0, 4.0]:
		m.b(1.2, h - 5.6, 1.2, 1 + e, 4.35, z, 0xb4b8c0)
		m.lum(5.0, 0.04, 0.3, 1 + e, 4.0, z, 0xf4f8ff)
	_panonceau("CABINE DE PEINTURE", Vector3(1, 5.0, z + 3.05), 6.0, 0x2a5db0)
	for k in 2:
		var bras := _piece(_racine, func(c: Meubles) -> void:
			c.b(0.25, 0.25, 4.4, 0, 0, 0, 0x5a626a)
			var o := 1.5 if k else -1.5
			c.b(0.14, 0.9, 0.14, 0, -0.9, o, 0xe86a1c)
			c.cyl(0.09, 0.18, 0, -1.08, o, 0xb4b8c0, -1, 0.05), Vector3(1, 3.4, z))
		_anim.append(func(t: float, _d: float) -> void:
			bras.position.x = 1.0 + sin(t * 1.2 + k * 2.0) * 4.5)
	# robots de soudure de part et d'autre de la chaîne, une étincelle au bout
	for r: Array in [[-14.0, -1.0], [-14.0, 1.0], [-9.5, -1.0], [-9.5, 1.0]]:
		_robot(m, r[0], z, r[1])
	_panonceau("ATELIER DE SOUDURE", Vector3(-12, h - 2.8, -hd + 0.36), 5.0, 0xe86a1c)
	# banc d'essai moteur
	var bx := -hw + 10.0
	var bz := -hd + 6.5
	m.b(8, 0.1, 6, bx, 0, bz, 0x3a4a5a)
	for s: float in [-1.0, 1.0]:
		for y: float in [0.5, 1.0]:
			m.b(8, 0.05, 0.05, bx, y, bz - 3.0 * s, 0xe8c020)
			if s > 0:
				m.b(0.05, 0.05, 6, bx - 4, y, bz, 0xe8c020)
	m.b(2.6, 0.55, 1.3, bx, 0.1, bz, 0x4a4f55)
	m.b(1.0, 0.75, 0.6, bx - 0.2, 0.65, bz, 0x8a9098, Meubles.METAL_)
	m.b(0.9, 0.22, 0.5, bx - 0.2, 1.4, bz, 0x2a2c30)
	for i in 4:
		m.cyl(0.05, 0.1, bx - 0.5 + i * 0.2, 1.62, bz, 0xc02020)
		m.b(0.06, 0.06, 0.5, bx - 0.5 + i * 0.2, 1.15, bz - 0.45, 0xb87a4a, Meubles.METAL_)
	m.b(1.0, 0.1, 0.1, bx - 0.2, 1.1, bz - 0.7, 0xb87a4a, Meubles.METAL_)
	m.b(1.0, 2.0, 0.5, bx + 3.2, 0, bz - 2.2, 0x4a4f55)
	var volant := _piece(_racine, func(c: Meubles) -> void:
		for k in 6:   # volant moteur : disque fait de six plats croisés, rayon rouge pour voir la rotation
			c.b(0.2, 0.3, 1.1, 0, -0.15, 0, 0x9aa0a8, Meubles.METAL_)
			c.b(0.2, 1.1, 0.3, 0, -0.55, 0, 0x9aa0a8, Meubles.METAL_)
		c.b(0.2, 0.8, 0.8, 0, -0.4, 0, 0x9aa0a8, Meubles.METAL_)
		c.b(0.22, 0.1, 1.0, 0, -0.05, 0, 0xc02020), Vector3(bx + 0.75, 1.05, bz))
	_choc(Vector3(bx, 0.9, bz), Vector3(2.8, 1.8, 1.6))
	m.b(2.0, 0.9, 0.08, bx, 1.05, bz + 3.4, 0x101418)
	m.lum(1.9, 0.8, 0.02, bx, 1.1, bz + 3.45, 0x0a2030)
	_choc(Vector3(bx, 1.0, bz + 3.6), Vector3(2.4, 2, 0.8))
	_ecran = Enseigne.texte(_racine, "6000 tr/min\nESSAI EN COURS", Color("46d2ff"), 0.15, 1.7, 25.0)
	_ecran.position = Vector3(bx, 1.5, bz + 3.475)
	_panonceau("BANC D'ESSAI MOTEUR", Vector3(bx, 4.6, -hd + 0.36), 5.0, 0xc01818)
	_anim.append(func(_t2: float, dt: float) -> void: volant.rotation.x += regime / 60.0 * dt * TAU * 0.12)
	_ajouter("banc", _point(bx, 1.3, bz + 3.6), func() -> String:
		return "Banc d'essai moteur : essai en cours" if essai_banc > 0.0 else "Banc d'essai moteur : lancer un essai", func() -> void: lancer_banc(), 0.9)
	# bureau d'études vitré
	var ex := hw - 8.0
	var ez := -hd + 5.0
	m.b(14, 0.03, 9, ex, 0, ez, 0x9a7048, Meubles.BOIS)
	v.b(9.5, 2.7, 0.05, ex - 2.25, 0.05, ez + 4.5, 0xb8d8f0)
	v.b(0.05, 2.7, 9, ex - 7, 0.05, ez, 0xb8d8f0)
	m.b(14.2, 0.12, 0.12, ex, 2.75, ez + 4.5, 0x2a5db0)
	m.b(0.12, 0.12, 9.2, ex - 7, 2.75, ez, 0x2a5db0)
	for x: float in [ex - 7.0, ex - 3.5, ex, ex + 2.5, ex + 4.3, ex + 7.0]:
		m.b(0.1, 2.75, 0.1, x, 0, ez + 4.5, 0x2a5db0)
	_choc(Vector3(ex - 2.25, 1.4, ez + 4.5), Vector3(9.5, 2.8, 0.2))
	_choc(Vector3(ex + 5.65, 1.4, ez + 4.5), Vector3(2.7, 2.8, 0.2))
	v.b(2.7, 2.7, 0.05, ex + 5.65, 0.05, ez + 4.5, 0xb8d8f0)
	_choc(Vector3(ex - 7, 1.4, ez), Vector3(0.2, 2.8, 9))
	for dx: float in [-3.0, 2.6]:
		m.repere(ex + dx, ez - 3.2, 0)
		m.meuble("desk", {"w": 2.2, "big": 1}, 2)
		m.repere(0, 0, 0)
		_choc(Vector3(ex + dx, 0.7, ez - 3.0), Vector3(2.3, 1.4, 1.2))
	m.repere(ex + 6.6, ez, 3)
	m.meuble("shelf", {"w": 3.0}, 2)
	m.repere(0, 0, 0)
	_table_plans(m, ex - 1.5, ez + 0.8)
	_panonceau("BUREAU D'ÉTUDES", Vector3(ex, 3.6, ez + 4.55), 6.0, 0x2a5db0)
	_ajouter("bureau", _point(ex - 1.5, 1.0, ez + 0.8), _libelle_bureau(), func() -> void: PanneauxImmo.bureau_etudes(carriere, id), 0.9)
	# quai d'expédition : portes, remorque, palettes, voitures finies, chariot
	for k in 3:
		_porte_quai(m, hw, 3.0 + k * 6.5, 4.2, 4.2)
	m.b(8, 2.7, 2.6, hw - 4.6, 1.1, 9.5, 0xf0f0f0)
	m.b(8, 0.2, 2.5, hw - 4.6, 0.9, 9.5, 0x2a2c30)
	for x: float in [hw - 7.6, hw - 6.4]:
		for s: float in [-1.0, 1.0]:
			m.b(0.9, 0.9, 0.3, x, 0, 9.5 + s * 1.1, 0x1a1a1c)
	_choc(Vector3(hw - 4.6, 1.5, 9.5), Vector3(8.2, 3, 2.8))
	for p: Array in [[hw - 3.0, 2.5, 1.0], [hw - 3.0, 16.0, 0.7], [hw - 6.0, 18.0, 1.0]]:
		_palette(m, p[0], p[1], p[2], 0xc09a60)
	for i in 4:
		_finie(hw - (14.0 if i < 2 else 20.0), 9.0 if i % 2 == 0 else 14.5, PI * 0.5 + [0.25, -0.15, 0.1, 0.0][i], i)
	_panonceau("QUAI D'EXPÉDITION", Vector3(hw - 0.36, h - 2.4, 9.5), 6.0, 0x3a7a4a, -PI * 0.5)
	_ajouter("quai", _point(hw - 1.0, 1.4, 16.0), "Quai d'expédition", func() -> void: PanneauxImmo.expedition(id), 1.2)
	var chariot := _piece(_racine, func(c: Meubles) -> void:
		c.b(1.1, 0.7, 1.5, 0, 0.2, -0.4, 0xe8a020)
		c.b(0.5, 0.1, 0.5, 0, 0.9, -0.3, 0x2a2c30, Meubles.TISSU)
		for s: float in [-0.5, 0.5]:
			c.b(0.06, 1.2, 0.06, s, 0.9, -1.05, 0x2a2c30)
			c.b(0.06, 1.2, 0.06, s, 0.9, 0.25, 0x2a2c30)
			c.b(0.1, 2.0, 0.08, s * 0.7, 0.1, 0.42, 0x2a2c30)
			c.b(0.12, 0.05, 1.1, s * 0.5, 0.16, 0.95, 0x8a9098)
			for e: float in [-0.85, 0.1]:
				c.b(0.16, 0.4, 0.4, s * 1.05, 0, e, 0x1a1a1c)
		c.b(1.1, 0.06, 1.4, 0, 2.1, -0.4, 0x2a2c30)
		c.b(0.95, 0.75, 0.95, 0, 0.21, 0.98, 0xc09a60))
	chariot.name = "Chariot"
	_anim.append(func(t: float, _d: float) -> void:
		chariot.position = Vector3(hw - 10.2, 0, 4.0 + (sin(t * 0.35) + 1.0) * 6.0)
		chariot.rotation.y = 0.0 if cos(t * 0.35) > 0.0 else PI)
	# pont roulant
	for s: float in [-1.0, 1.0]:
		m.b(w_de(hw) - 1.0, 0.45, 0.35, 0, h - 2.0, s * (hd - 1.0), 0x2a5db0)
	var pont := Node3D.new()
	_racine.add_child(pont)
	_piece(pont, func(c: Meubles) -> void: c.b(0.6, 0.55, hd * 2.0 - 1.6, 0, 0, 0, 0xe8a020))
	var treuil := _piece(pont, func(c: Meubles) -> void:
		c.b(1.1, 0.45, 1.1, 0, -0.45, 0, 0x3a3f46)
		c.b(0.05, 1.3, 0.05, 0, -1.75, 0, 0x2a2c30)
		c.b(0.3, 0.3, 0.3, 0, -2.0, 0, 0xc02020))
	_anim.append(func(t: float, _d: float) -> void:
		pont.position = Vector3(sin(t * 0.12) * (hw - 8.0), h - 1.55, 0)
		treuil.position.z = sin(t * 0.2) * (hd - 9.0))


static func w_de(hw: float) -> float:
	return hw * 2.0


func _robot(m: Meubles, x: float, z: float, s: float) -> void:
	var p := Vector3(x, 0, z + s * 3.6)
	m.b(1.0, 0.2, 1.0, p.x, 0, p.z, 0x3a3f46)
	m.cyl(0.34, 1.5, p.x, 0.2, p.z, 0xe86a1c, Meubles.PEINT, 0.26)
	_choc(Vector3(p.x, 1, p.z), Vector3(1.1, 2, 1.1))
	var base := Node3D.new()
	base.position = p + Vector3(0, 1.8, 0)
	_racine.add_child(base)
	var bras := Node3D.new()
	base.add_child(bras)
	_piece(bras, func(c: Meubles) -> void:
		c.b(0.4, 0.4, 0.4, 0, -0.2, 0, 0x2a2c30)
		c.b(0.24, 0.26, 1.7, 0, -0.13, 0.95, 0xe86a1c))
	var avant := Node3D.new()
	avant.position.z = 1.85
	bras.add_child(avant)
	_piece(avant, func(c: Meubles) -> void:
		c.b(0.3, 0.3, 0.3, 0, -0.15, 0, 0x2a2c30)
		c.b(0.16, 0.18, 1.3, 0, -0.09, 0.7, 0xe86a1c)
		c.b(0.06, 0.06, 0.3, 0, -0.03, 1.45, 0xb4b8c0))
	var etincelle := _piece(avant, func(c: Meubles) -> void: c.lum(0.09, 0.09, 0.09, 0, -0.045, 0, 0xffe8a0), Vector3(0, 0, 1.62))
	var ph := x * 0.7
	_anim.append(func(t: float, _d: float) -> void:
		base.rotation.y = (PI if s > 0.0 else 0.0) + sin(t * 1.1 + ph) * 0.45
		bras.rotation.x = -0.35 + sin(t * 1.9 + ph) * 0.18
		avant.rotation.x = 1.0 + sin(t * 2.7 + ph) * 0.25
		etincelle.scale = Vector3.ONE * (randf_range(0.4, 2.2) if sin(t * 2.7 + ph) > -0.2 else 0.01))


# ═══════════ Animation ═══════════

## Stade d'une voiture selon sa place sur la chaîne (js/52u setStage) : 0 plateforme, 1 caisse en apprêt, 2 peinte.
static func stade(f: float, grande: bool) -> int:
	return 0 if f < (0.39 if grande else 0.33) else (1 if f < (0.55 if grande else 0.58) else 2)


func lancer_banc() -> void:
	if essai_banc <= 0.0:
		essai_banc = 8.0
		Interface.notifier("Essai sur banc lancé : le moteur monte en régime.", "info")


func _process(delta: float) -> void:
	super(delta)
	if dedans == "" or _chaine.is_empty():
		return
	_t += delta
	for u: Dictionary in _unites:
		var f := fposmod(float(u.ph) + _t * float(_chaine.vitesse) / float(_chaine.long), 1.0)
		(u.r as Node3D).position = Vector3(float(_chaine.u0) + f * float(_chaine.long), 0.45, _chaine.z)
		var s := stade(f, _chaine.g)
		if s != int(u.stade):
			u.stade = s
			(u.plate as Node3D).visible = s == 0
			(u.brute as Node3D).visible = s == 1
			(u.finie as Node3D).visible = s == 2
	if essai_banc > 0.0:
		essai_banc = maxf(0.0, essai_banc - delta)
	var cible := 1000.0 + minf(1.0, (8.0 - essai_banc) / 3.0) * 5500.0 + sin(_t * 9.0) * 180.0 if essai_banc > 0.0 else 0.0
	regime += (cible - regime) * minf(1.0, delta * 1.6)
	if _ecran:
		_ecran.text = "%d tr/min\n%s" % [int(snappedf(regime, 10.0)), "ESSAI EN COURS" if essai_banc > 0.0 else "PRÊT"]
	for a in _anim:
		a.call(_t, delta)
