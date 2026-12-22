class_name Logements
extends Node3D
## Intérieurs des logements (portage de js/52a-meca-logements.js, MWL) : studio, maison, appartement, pavillon, villa et
## logements des régions (même plan que leur modèle, `like`). Plans : donnees/logements.json. L'intérieur est bâti quand on
## entre et retiré quand on sort ; il est posé sous la ville, à l'aplomb du bâtiment (la carte reste juste).
## Lit, coffre, bureau (carrière, biens, carnet, commandes livrées au coffre), garage privé avec les voitures garées, grille si
## le logement est loué, décor qui suit la progression (diplômes, trophées, maquettes).
##
##   entrer(id) → raison · sortir() · dedans ("" dehors) · plan(id) · etat() (tests)
## Repère d'un intérieur : x vers la droite en entrant, z vers le fond, porte en (0, 0).

const PROFONDEUR := -30.0       ## hauteur du sol des intérieurs
const GENRE_SOL := {"lam": 0, "parq": 1, "tile": 2, "conc": 3, "carpet": 4, "marble": 5}
const TOURS := [0.0, PI * 0.5, PI, -PI * 0.5]
const FACE := [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]

var carriere: Carriere
var dedans := ""
var decor := {"diplomes": 0, "trophees": 0, "maquettes": 0, "voitures": 0, "grille": false}
var duree_ms := 0.0             ## construction du dernier intérieur
var _racine: Node3D
var _dyn: Node3D                ## décor qui dépend de la partie, refait quand elle change
var _murs: StaticBody3D
var _grille: CollisionShape3D
var _lampes: Array[OmniLight3D] = []
var _jours: Array[SpotLight3D] = []
var _ciel: StandardMaterial3D
var _loin := 0.0


static func plan(id: String) -> Dictionary:
	var d := Catalogues.donnees("logements")
	var p := Immobilier.bien(id)
	return d.get(str(p.get("like", id)), {})


func _ready() -> void:
	name = "Logements"
	Partie.evenement.connect(_sur_evenement)


func _sur_evenement(nom: String, _d: Dictionary) -> void:
	if dedans == "":
		return
	if nom == "carriere:immo" or nom == "carriere:diplome":
		if dedans != "appart" and not carriere.immo.a(dedans):
			sortir()   # revendu depuis l'intérieur (bureau, mes biens)
		else:
			_decorer()
	elif nom == "joueur:monte":
		_quitter()


## À la porte : on entre à pied, si le logement est à soi (ou le studio). "" ou la raison du refus.
func entrer(id: String) -> String:
	var l := plan(id)
	var z := Monde.zone(id)
	if l.is_empty() or z.is_empty():
		return "Ce logement ne se visite pas."
	if id != "appart" and not carriere.immo.a(id):
		return "Ce logement n'est pas à vous."
	var jeu := carriere.jeu
	if jeu.mode != "pieton":
		return "Descendez de la voiture (%s) pour entrer." % Reglages.nom_touche("voiture")
	_quitter()
	var t0 := Time.get_ticks_usec()
	dedans = id
	carriere.immo.s.dedans = id
	_batir(l, z)
	duree_ms = (Time.get_ticks_usec() - t0) / 1000.0
	jeu.pieton.sol = func(_x: float, _z: float) -> float: return PROFONDEUR
	jeu.pieton.placer(_racine.to_global(Vector3(0, 0, 1.5)), _racine.rotation.y)
	_loin = jeu.camera.far
	jeu.camera.far = 60.0
	jeu.ville.visible = false
	Partie.emettre("carriere:entre_logement", {"bien": id})
	return ""


func sortir() -> void:
	if dedans == "":
		return
	var z := Monde.zone(dedans)
	_quitter()
	var p: Vector2 = z.porte
	var n: Vector2 = z.n
	var jeu := carriere.jeu
	if jeu.mode == "pieton":
		jeu.pieton.placer(Vector3(p.x, jeu.ville.hauteur_sol(p.x, p.y), p.y), atan2(-n.x, -n.y))


func _quitter() -> void:
	if dedans == "":
		return
	var jeu := carriere.jeu
	jeu.interactions.retirer_par_nom("logis:")
	dedans = ""
	carriere.immo.s.erase("dedans")
	jeu.pieton.sol = jeu.ville.hauteur_sol
	jeu.camera.far = _loin
	jeu.ville.visible = true
	_racine.queue_free()
	_racine = null
	_dyn = null
	_lampes.clear()
	_jours.clear()


# ═══════════ Construction ═══════════

func _batir(l: Dictionary, z: Dictionary) -> void:
	_racine = Node3D.new()
	_racine.name = "Logement_" + dedans
	add_child(_racine)
	var e: Vector2 = z.entree
	_racine.global_position = Vector3(e.x, PROFONDEUR, e.y)
	_racine.rotation.y = z.ry
	_murs = StaticBody3D.new()
	_murs.collision_layer = Outils3D.COUCHE_MURS
	_murs.collision_mask = 0
	_racine.add_child(_murs)
	var t := int(l.t)
	var larg := float(l.iw)
	var prof := float(l.id)
	var h := float(l.H)
	var m := Meubles.new()
	# ── coque : murs, cloisons avec leurs passages, plafond ──
	var k := larg * 0.5
	_mur(m, l, Vector2(-k - 0.125, -0.25), Vector2(-k - 0.125, prof + 0.25), 0.25, [])
	_mur(m, l, Vector2(k + 0.125, -0.25), Vector2(k + 0.125, prof + 0.25), 0.25, [])
	_mur(m, l, Vector2(-k - 0.25, prof + 0.125), Vector2(k + 0.25, prof + 0.125), 0.25, [])
	_mur(m, l, Vector2(-k - 0.25, 0.125), Vector2(k + 0.25, 0.125), 0.25, [[k + 0.25 - 0.55, k + 0.25 + 0.55]])
	_choc(Vector3(0, 1.2, -0.1), Vector3(1.1, 2.4, 0.42))
	for w: Array in l.walls:
		_mur(m, l, Vector2(w[0], w[1]), Vector2(w[2], w[3]), 0.14, w[4] if w.size() > 4 else [])
	m.repere(0, 0, 0)
	m.b(larg + 0.5, 0.2, prof + 0.35, 0, h, (prof + 0.1) * 0.5, Meubles.PLAFONDS[t], Meubles.ENDUIT)
	m.b(larg + 0.5, 0.1, prof + 0.4, 0, -0.12, (prof + 0.1) * 0.5, 0x3a3a3e)
	# porte d'entrée
	var cp: int = [0x6a4a34, 0x3a5a7a, 0x6a4a8a, 0x2f7a5a, 0x1c1c22][t]
	m.b(1.0, 2.1, 0.07, 0, 0, 0.1, cp)
	for y: float in [0.25, 1.2]:
		m.b(0.7, 0.75, 0.02, 0, y, 0.14, Meubles.clair(cp))
	m.b(0.12, 0.03, 0.05, 0.38, 1.05, 0.17, Meubles.OR)
	# plafonniers
	for p: Array in l.lamps:
		m.b(0.78, 0.04, 0.78, p[0], h - 0.05, p[1], 0xd8d4c8)
		m.lum(0.66, 0.02, 0.66, p[0], h - 0.07, p[1], 0xfff0d0)
		var li := OmniLight3D.new()
		li.position = Vector3(p[0], h - 0.35, p[1])
		li.omni_range = 7.5
		li.omni_attenuation = 1.2
		li.light_color = Color(1.0, 0.9, 0.74)
		li.shadow_enabled = _lampes.size() < 3 and Reglages.qualite >= 2
		li.light_specular = 0.4
		_racine.add_child(li)
		_lampes.append(li)
	# places du garage, au sol
	for p: Array in l.bays:
		for s: float in [-1.2, 1.2]:
			m.b(0.08, 0.012, 5.4, float(p[0]) + s, 0.012, p[1], 0xf2f0e8)
		m.b(2.5, 0.012, 0.08, p[0], 0.012, float(p[1]) + 2.7, 0xf2f0e8)
	_sols(l)
	_fenetres(m, l)
	# ── meubles ──
	var pose := {}
	for it: Array in l.items:
		var type := str(it[0])
		var o: Dictionary = it[4] if it.size() > 4 else {}
		var q := int(it[3])
		m.repere(it[1], it[2], q)
		m.meuble(type, o, t)
		var ta := Meubles.taille(type, o, t)
		if ta != Vector2.ZERO:
			_choc(Vector3(it[1], 0.9, it[2]), Vector3(ta.y if q % 2 else ta.x, 1.8, ta.x if q % 2 else ta.y))
		if not pose.has(type) and (type != "desk" or o.get("main", 0)):
			pose[type] = it
	var mi := MeshInstance3D.new()
	mi.name = "Meubles"
	mi.mesh = m.maillage()
	mi.material_override = _matiere()
	_racine.add_child(mi)
	_interactions(pose)
	_decorer()
	_eclairer()


static func _matiere() -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://scripts/entreprise/meuble.gdshader")
	return s


## Cloison de a à b (alignée sur un axe), d'épaisseur e, ouverte aux passages [[début, fin]…] mesurés depuis a (js/52a wallRun).
func _mur(m: Meubles, l: Dictionary, a: Vector2, b: Vector2, e: float, passages: Array) -> void:
	var h := float(l.H)
	var col: int = Meubles.MURS[int(l.wall)]
	var pl: int = Meubles.PLINTHES[int(l.wall)]
	var long := a.distance_to(b)
	var d := (b - a) / long
	var en_x := absf(d.x) > 0.5
	var poser := func(t0: float, t1: float, y: float, haut: float, ep: float, c: int, genre: int) -> void:
		if t1 - t0 < 0.01:
			return
		var p := a + d * (t0 + t1) * 0.5
		var w := t1 - t0
		m.b(w if en_x else ep, haut, ep if en_x else w, p.x, y, p.y, c, genre)
	m.repere(0, 0, 0)
	var c0 := 0.0
	var trous := passages.duplicate()
	trous.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	trous.append([long, long])
	for g: Array in trous:
		var t0 := float(g[0])
		var t1 := float(g[1])
		poser.call(c0, t0, 0.0, h, e, col, Meubles.ENDUIT)
		poser.call(c0, t0, 0.0, 0.1, e + 0.03, pl, Meubles.PEINT)
		if t0 - c0 > 0.01:
			var p := a + d * (c0 + t0) * 0.5
			_choc(Vector3(p.x, h * 0.5, p.y), Vector3(t0 - c0, h, maxf(e, 0.2)) if en_x else Vector3(maxf(e, 0.2), h, t0 - c0))
		if t1 > t0:
			poser.call(t0, t1, 2.15, h - 2.15, e, col, Meubles.ENDUIT)
			for x: float in [t0, t1]:
				poser.call(x - 0.03, x + 0.03, 0.0, 2.15, e + 0.04, pl, Meubles.PEINT)
			poser.call(t0 - 0.03, t1 + 0.03, 2.12, 0.06, e + 0.04, pl, Meubles.PEINT)
		c0 = t1


func _choc(centre: Vector3, taille: Vector3) -> CollisionShape3D:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	f.shape = b
	f.position = centre
	_murs.add_child(f)
	return f


func _sols(l: Dictionary) -> void:
	for i in (l.rooms as Array).size():
		var r: Dictionary = l.rooms[i]
		var x0 := float(r.x0)
		var z0 := float(r.z0)
		var x1 := float(r.x1)
		var z1 := float(r.z1)
		var y := 0.002 + i * 0.0015
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for p: Vector3 in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
			st.add_vertex(p)
		var mi := MeshInstance3D.new()
		mi.name = "Sol%d" % i
		mi.mesh = st.commit()
		var ma := ShaderMaterial.new()
		ma.shader = load("res://scripts/entreprise/sol_logement.gdshader")
		ma.set_shader_parameter("genre", GENRE_SOL.get(str(r.f), 0))
		mi.material_override = ma
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_racine.add_child(mi)


## Fenêtres : ciel peint derrière les croisées, et une lumière du jour qui entre (js/52a : win).
func _fenetres(m: Meubles, l: Dictionary) -> void:
	_ciel = StandardMaterial3D.new()
	_ciel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var g := Gradient.new()
	g.set_color(0, Color("7fb4ec"))
	g.set_color(1, Color("e9f2e0"))
	g.add_point(0.6, Color("c8e2f8"))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.width = 4
	tx.height = 64
	tx.fill_to = Vector2(0, 1)
	_ciel.albedo_texture = tx
	var k := float(l.iw) * 0.5
	for w: Array in l.win:
		var c := float(w[1])
		var lw := float(w[2])
		var y0 := float(w[3])
		var y1 := float(w[4])
		var q: int = {"L": 1, "R": 3, "F": 0, "B": 2}[w[0]]
		var p: Vector2 = {"L": Vector2(-k, c), "R": Vector2(k, c), "F": Vector2(c, 0.25), "B": Vector2(c, l.id)}[w[0]]
		var f: Vector2 = FACE[q]
		var vitre := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(lw, y1 - y0)
		vitre.mesh = qm
		vitre.material_override = _ciel
		vitre.position = Vector3(p.x + f.x * 0.01, (y0 + y1) * 0.5, p.y + f.y * 0.01)
		vitre.rotation.y = TOURS[q]
		vitre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_racine.add_child(vitre)
		m.repere(p.x + f.x * 0.02, p.y + f.y * 0.02, q)
		var ch: int = 0xf4f2ea if int(l.t) < 4 else 0x2a2c30
		m.b(lw + 0.14, 0.07, 0.07, 0, y0 - 0.07, 0, ch)
		m.b(lw + 0.14, 0.07, 0.07, 0, y1, 0, ch)
		for s: float in [-1.0, 1.0]:
			m.b(0.07, y1 - y0, 0.07, s * (lw * 0.5 + 0.035), y0, 0, ch)
			# rideaux de part et d'autre
			for i in 4:
				m.b(0.07, y1 - y0 + 0.35, 0.05 + 0.03 * (i % 2), s * (lw * 0.5 + 0.12 + i * 0.065), y0 - 0.2, 0.07, Meubles.clair(Meubles.ACCENT[(int(l.t) + 1) % 5]) if i % 2 else Meubles.ACCENT[(int(l.t) + 1) % 5], Meubles.TISSU)
		for i in range(1, maxi(2, roundi(lw / 0.8))):
			m.b(0.04, y1 - y0, 0.05, -lw * 0.5 + i * lw / maxi(2, roundi(lw / 0.8)), y0, 0, ch)
		m.b(lw + 0.2, 0.04, 0.18, 0, y0 - 0.1, 0.05, ch)
		var sp := SpotLight3D.new()
		sp.position = Vector3(p.x + f.x * 0.12, y1 - 0.1, p.y + f.y * 0.12)
		sp.rotation = Vector3(-0.55, TOURS[q] + PI, 0)
		sp.spot_range = 8.0
		sp.spot_angle = 62.0
		sp.spot_angle_attenuation = 0.7
		sp.light_color = Color(0.86, 0.93, 1.0)
		_racine.add_child(sp)
		_jours.append(sp)


## Fenêtres et lampes selon l'heure (js/52a : 7 h 30 plein jour, 17 h 30 à 20 h le soir tombe).
func _eclairer() -> void:
	var h := Partie.minute / 60.0
	var k := 1.0 if h >= 7.5 and h < 17.5 else (1.0 - (h - 17.5) / 2.5 * 0.96 if h >= 17.5 and h < 20.0 else (0.04 + (h - 5.5) / 2.0 * 0.96 if h >= 5.5 and h < 7.5 else 0.04))
	_ciel.albedo_color = Color(k, k, minf(1.0, k * 1.1 + 0.01))
	for s in _jours:
		s.light_energy = 2.6 * k
	for li in _lampes:
		li.light_energy = lerpf(1.5, 0.55, k)


func _process(_delta: float) -> void:
	if dedans == "":
		return
	carriere.jeu.ciel.dedans = 1.0   # lumière ambiante des intérieurs (Ciel.regler_heure)
	_eclairer()


# ═══════════ Interactions ═══════════

func _point(x: float, y: float, z: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(x, y, z)
	_racine.add_child(n)
	return n


func _ajouter(nom: String, noeud: Node3D, libelle: Variant, action: Callable, rayon := 0.5) -> void:
	var i := Interactif.creer("logis:" + nom, noeud, libelle, action)
	i.rayon = rayon
	i.portee = 3.0
	carriere.jeu.interactions.ajouter(i)


func _interactions(pose: Dictionary) -> void:
	var id := dedans
	_ajouter("sortie", _point(0, 1.2, 0.15), "Sortir", func() -> void: PanneauxImmo.nuit_noire(carriere, sortir, 0.2), 0.6)
	if pose.has("bed"):
		_ajouter("lit", _point(pose.bed[1], 0.6, pose.bed[2]), func() -> String:
			return "Lit : dormir ou sauvegarder" if Immobilier.fait_nuit() else "Lit : sauvegarder (dormir dès 19 h)", func() -> void: PanneauxImmo.chambre(carriere, id), 0.8)
	if pose.has("chest"):
		_ajouter("coffre", _point(pose.chest[1], 0.5, pose.chest[2]), func() -> String:
			return "Coffre : vos pièces (%d/%d)" % [carriere.immo.coffre(id).size(), carriere.immo.capacite_coffre(id)], func() -> void: PanneauxImmo.coffre(carriere, id), 0.5)
	if pose.has("desk"):
		_ajouter("bureau", _point(pose.desk[1], 1.0, pose.desk[2]), "Bureau : carrière, biens, carnet, commandes", func() -> void: PanneauxImmo.bureau(carriere, id), 0.6)


# ═══════════ Décor qui suit la partie ═══════════

## Trophées gagnés (js/52a trophies) : [couleur, nom].
func trophees() -> Array:
	var l := []
	var j := int(carriere.c.stats.jobs)
	var r := carriere.reputation()
	for x: Array in [[j >= 1, Meubles.BRONZE, "1re voiture rendue"], [j >= 10, Meubles.ARGENT, "10 voitures rendues"], [j >= 30, Meubles.OR, "30 voitures rendues"],
			[r >= 25.0, Meubles.BRONZE, "Atelier de confiance"], [r >= 50.0, Meubles.ARGENT, "Réputation solide"], [r >= 75.0, Meubles.OR, "Réputation d'excellence"],
			[Partie.argent >= 50000.0, Meubles.ARGENT, "50 000 € de réserve"], [Partie.argent >= 500000.0, Meubles.OR, "Demi-million"]]:
		if x[0]:
			l.append([x[1], x[2]])
	return l


func _decorer() -> void:
	var l := plan(dedans)
	var jeu := carriere.jeu
	var im := carriere.immo
	for g: String in ["logis:place", "logis:grille"]:
		jeu.interactions.retirer_par_nom(g)
	if _dyn != null:
		_dyn.queue_free()
	if is_instance_valid(_grille):
		_grille.queue_free()
	_grille = null
	_dyn = Node3D.new()
	_dyn.name = "Decor"
	_racine.add_child(_dyn)
	var m := Meubles.new()
	var t := int(l.t)
	# cadres : les diplômes d'abord, puis des paysages
	var dipl := ["cap", "bts", "ing"].filter(func(k: String) -> bool: return (carriere.c.dipl as Dictionary).has(k))
	var gr := 1.25 if t >= 3 else 1.0
	for i in (l.frames as Array).size():
		var f: Array = l.frames[i]
		var q := int(f[2])
		if _devant_fenetre(l, f):
			continue
		m.repere(f[0], f[1], q)
		m.b(0.5 * gr + 0.08, 0.36 * gr + 0.08, 0.03, 0, float(f[3]) - 0.18 * gr - 0.04, 0.02, [0x8a6a3a, 0x6a4a2a, 0x2a2a2e, 0x3a2a1a, Meubles.OR][t], Meubles.BOIS if t < 4 else Meubles.METAL_)
		var n: Vector2 = FACE[q]
		var pos := Vector3(float(f[0]) + n.x * 0.045, f[3], float(f[1]) + n.y * 0.045)
		if i < dipl.size():
			_diplome(str(dipl[i]), pos, TOURS[q], gr)
		else:
			var mi := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.5, 0.36) * gr
			mi.mesh = qm
			mi.material_override = _tableau(hash(dedans) + i * 7)
			mi.position = pos
			mi.rotation.y = TOURS[q]
			_dyn.add_child(mi)
	# étagère de vitrine : trophées au-dessus, maquettes de vos voitures en dessous
	var sh: Array = l.shelf
	var long := float(sh[3])
	var bo: int = Meubles.BOISERIE[t]
	m.repere(sh[0], sh[1], int(sh[2]))
	for y: float in [1.05, 1.45]:
		m.b(long, 0.05, 0.3, 0, y, 0.12, bo)
	for s: float in [-1.0, 1.0]:
		m.b(0.04, 0.9, 0.3, s * (long * 0.5 - 0.02), 0.75, 0.12, bo)
	m.b(long, 0.9, 0.02, 0, 0.75, -0.02, Meubles.fonce(bo), Meubles.BOIS)
	var x := -long * 0.5 + 0.2
	var nt := 0
	for tr: Array in trophees():
		if x > long * 0.5 - 0.12:
			break
		m.cyl(0.05, 0.03, x, 1.5, 0.12, Meubles.SOMBRE)
		m.cyl(0.012, 0.08, x, 1.53, 0.12, tr[0])
		m.cyl(0.02, 0.1, x, 1.6, 0.12, tr[0], -1, 0.065)
		x += 0.2
		nt += 1
	x = -long * 0.5 + 0.28
	var nm := 0
	for v: Dictionary in [carriere.voiture_joueur()] + (im.s.cars as Array):
		if x > long * 0.5 - 0.2:
			break
		var p := m._p(Vector3(x, 1.1, 0.12))
		var c := _voiture(v, p, TOURS[int(sh[2])] + PI * 0.5)
		c.scale = Vector3.ONE * 0.075
		x += 0.38
		nm += 1
	# garage privé : grille si le logement est loué, sinon les voitures garées
	var loue: bool = dedans != "appart" and im.titre(dedans).get("mode", "") == "loc"
	if loue and l.has("gate"):
		_fermer_garage(m, l.gate)
	var nv := 0
	if not loue and dedans != "appart":
		var ids := im.garage_de(dedans)
		for k in (l.bays as Array).size():
			if k >= ids.size():
				break
			var ba: Array = l.bays[k]
			var i := int(ids[k])
			var v: Dictionary = im.s.cars[i] if i < (im.s.cars as Array).size() else {}
			var pt := Node3D.new()
			pt.position = Vector3(ba[0], 0.8, ba[1])
			_dyn.add_child(pt)
			if v.is_empty():
				_ajouter("place%d" % k, pt, func() -> String:
					var vj := carriere.voiture_joueur()
					return "Place libre : garer %s (vous reprenez la vieille Golf IV)" % vj.nom if vj.id != "vieille" else "Place libre : pour l'ancienne voiture, quand vous en achetez une autre", func() -> void:
					Interface.notifier("Voiture garée dans votre garage privé." if im.garer_la_mienne() else "Rien à garer : achetez une voiture dans une concession et gardez l'ancienne.", "info"), 1.4)
			else:
				nv += 1
				_voiture(v, Vector3(ba[0], 0.0, ba[1]), 0.0)
				var ch := StaticBody3D.new()
				ch.collision_layer = Outils3D.COUCHE_MURS
				ch.collision_mask = 0
				var f := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(1.8, 1.5, 4.2)
				f.shape = bs
				ch.position = Vector3(ba[0], 0.75, ba[1])
				ch.add_child(f)
				_dyn.add_child(ch)
				_ajouter("place%d" % k, pt, "Prendre : %s (votre voiture actuelle prend sa place)" % v.get("nom", "voiture"), func() -> void:
					if im.prendre(i):
						Interface.notifier("Vous prenez %s." % v.get("nom", "cette voiture"), "bien"), 1.4)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = m.maillage()
	mi2.material_override = _matiere()
	_dyn.add_child(mi2)
	decor = {"diplomes": dipl.size(), "trophees": nt, "maquettes": nm, "voitures": nv, "grille": loue and l.has("gate")}


## Un cadre prévu là où il y a une fenêtre (la maison de ville du web) ne se pose pas dessus.
func _devant_fenetre(l: Dictionary, f: Array) -> bool:
	for w: Array in l.win:
		var c := float(w[1])
		var demi := float(w[2]) * 0.5 + 0.5
		if (w[0] == "F" and int(f[2]) == 0 and float(f[1]) < 0.5 and absf(float(f[0]) - c) < demi) or (w[0] == "B" and int(f[2]) == 2 and float(f[1]) > float(l.id) - 0.5 and absf(float(f[0]) - c) < demi):
			return true
	return false


func _voiture(v: Dictionary, p: Vector3, cap: float) -> Carrosserie:
	var c := Carrosserie.new()
	_dyn.add_child(c)
	c.position = p
	c.rotation.y = cap
	c.construire_modele(str(v.model), Color.hex((int(v.get("color", 0xd8d8d4)) << 8) | 0xff))
	for ph in c.phares:
		ph.visible = false
	return c


func _fermer_garage(m: Meubles, g: Array) -> void:
	var a := Vector2(g[0], g[1])
	var b := Vector2(g[2], g[3])
	var w := a.distance_to(b)
	var en_x := absf(b.x - a.x) > absf(b.y - a.y)
	var c := (a + b) * 0.5
	m.repere(0, 0, 0)
	for i in roundi(w / 0.14) + 1:
		var p := a.lerp(b, i / float(roundi(w / 0.14)))
		m.b(0.025, 2.15, 0.025, p.x, 0, p.y, 0x6a6e74)
	for y: float in [0.1, 1.05, 2.08]:
		m.b(w if en_x else 0.05, 0.05, 0.05 if en_x else w, c.x, y, c.y, 0x6a6e74)
	_grille = _choc(Vector3(c.x, 1.2, c.y), Vector3(w, 2.4, 0.3) if en_x else Vector3(0.3, 2.4, w))
	var pt := Node3D.new()
	pt.position = Vector3(c.x, 1.1, c.y)
	_dyn.add_child(pt)
	_ajouter("grille", pt, "Grille : le garage privé est réservé aux propriétaires", func() -> void:
		Interface.notifier("Le garage privé n'est pas compris dans un bail : il faut acheter le logement.", "info"), 0.7)


func _diplome(k: String, pos: Vector3, ry: float, gr: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = ry
	_dyn.add_child(n)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 0.36) * gr
	mi.mesh = qm
	mi.material_override = Outils3D.materiau(Color("f4ecd0"), 0.9)
	n.add_child(mi)
	var d: Array = {"cap": ["CAP", "Maintenance des véhicules"], "bts": ["BTS", "Maintenance des véhicules"], "ing": ["INGÉNIEUR", "Ingénieur automobile"]}[k]
	for x: Array in [["DIPLÔME", 0.11, 0.022], [d[0], 0.02, 0.055], [d[1], -0.05, 0.02]]:
		var t := Enseigne.texte(n, x[0], Color("3a2a16"), float(x[2]) * gr, 0.44 * gr, 12.0)
		t.position = Vector3(0, float(x[1]) * gr, 0.004)
	var sceau := Outils3D.cylindre(n, 0.024 * gr, 0.004, Vector3(0.0, -0.12 * gr, 0.003), Outils3D.materiau(Color("a8302a"), 0.5))
	sceau.rotation.x = PI * 0.5


## Paysage peint (js/52a artTex) : ciel dégradé, soleil, quatre rangées de collines.
static func _tableau(graine: int) -> StandardMaterial3D:
	var r := RandomNumberGenerator.new()
	r.seed = graine
	var teinte := r.randf()
	const L := 96
	const H := 68
	var img := Image.create(L, H, false, Image.FORMAT_RGB8)
	var haut := Color.from_hsv(teinte, 0.35, 0.92)
	var bas := Color.from_hsv(fposmod(teinte + 0.11, 1.0), 0.45, 0.7)
	var soleil := Vector2(L * r.randf_range(0.2, 0.8), H * 0.28)
	var ph := [r.randf() * 6.0, r.randf() * 6.0, r.randf() * 6.0, r.randf() * 6.0]
	for x in L:
		for y in H:
			var c := haut.lerp(bas, float(y) / H)
			if Vector2(x, y).distance_to(soleil) < 5.5:
				c = Color(1.0, 0.94, 0.78)
			for i in 4:
				if y > H * (0.42 + i * 0.13) + sin(x * 0.085 * (1.0 + i * 0.3) + float(ph[i])) * 5.0:
					c = Color.from_hsv(fposmod(teinte + i * 0.08, 1.0), 0.45, 0.62 - i * 0.12)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.roughness = 0.7
	return m


## Pour les tests.
func etat() -> Dictionary:
	return decor.merged({"dedans": dedans, "murs": _murs.get_child_count() if dedans != "" else 0, "ms": duree_ms})
