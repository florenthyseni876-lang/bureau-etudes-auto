class_name CourNoir
extends Node3D
## La cour derrière le studio (js/43 buildYard, zone « cour ») : sol, deux emplacements marqués (le second barré tant qu'il
## n'est pas aménagé), chandelles, coffre à outils, bâche de chantier, maison de Mme Ricard (fenêtre allumée, silhouette qui
## gesticule quand elle est agacée), panneau de petites annonces devant Pièces Auto Express, guichets d'auto-entrepreneur,
## flaques d'huile, et le contrôleur qui traverse la cour. Déclarée à l'atelier comme garage « cour » (sans comptoir).

const ZONE := {"x": -34.0, "z": 40.5, "w": 40.0, "d": 17.0}
const EMPLACEMENTS := [Vector3(-47.0, 0, 40.0), Vector3(-37.0, 0, 40.0)]
const MAISON := Rect2(-24.5, 36.5, 9.0, 8.0)     ## x0, z0, largeur, profondeur
const PORTE_RUE := Vector3(-40.0, 0, 49.0)
const DEPART_CONTROLEUR := Vector3(-40.0, 0, 58.0)
const ARRET_CONTROLEUR := Vector3(-42.0, 0, 42.0)

var noir: Noir
var jeu: Jeu
var garage: GarageAtelier
var chandelles: Array[Chandelles] = []
var _barriere: Node3D
var _bache: Node3D
var _vitre_allumee: Node3D
var _vitre_sombre: Node3D
var _voisine: Personnage
var _flaques: Node3D
var _controleur: Personnage
var _ctl_phase := ""
var _points_flaques: Array[Node3D] = []


static func M(c: Color, r := 0.8) -> StandardMaterial3D:
	return Outils3D.materiau(c, r)


static func C(x: int) -> Color:
	return Color.hex((x << 8) | 0xff)


func construire(p_noir: Noir, p_jeu: Jeu) -> void:
	noir = p_noir
	jeu = p_jeu
	name = "CourNoir"
	var murs := Node3D.new()
	murs.name = "MursCour"
	add_child(murs)
	# tout ce qui ne bouge pas : un seul maillage à la fin (63 sinon)
	var decor := Node3D.new()
	decor.name = "Decor"
	add_child(decor)
	Outils3D.boite(decor, Vector3(28.0, 0.08, 17.0), Vector3(-40.0, 0.04, 40.5), M(C(0x4b4e53), 0.95))
	for q: Vector3 in EMPLACEMENTS:
		for s: float in [-1.35, 1.35]:
			Outils3D.boite(decor, Vector3(0.1, 0.02, 5.4), Vector3(q.x + s, 0.1, q.z), M(C(0xf2c200), 0.6))
		Outils3D.boite(decor, Vector3(2.8, 0.02, 0.1), Vector3(q.x, 0.1, q.z - 2.7), M(C(0xf2c200), 0.6))
	Outils3D.boite(decor, Vector3(28.4, 0.18, 0.3), Vector3(-40.0, 0.09, 49.1), M(C(0x9a9a94)))
	Outils3D.boite(decor, Vector3(0.3, 0.18, 17.0), Vector3(-54.1, 0.09, 40.5), M(C(0x9a9a94)))
	# coffre à outils
	var coffre := Node3D.new()
	coffre.position = Vector3(-52.5, 0, 36.0)
	decor.add_child(coffre)
	Outils3D.boite(coffre, Vector3(1.6, 0.8, 0.7), Vector3(0, 0.4, 0), M(C(0xb22a1c), 0.5))
	Outils3D.boite(coffre, Vector3(1.7, 0.1, 0.8), Vector3(0, 0.85, 0), M(C(0x7a1a10), 0.5))
	# barrière du 2e emplacement
	_barriere = Node3D.new()
	add_child(_barriere)
	for sx: float in [-1.5, 1.5]:
		for z: float in [37.6, 42.4]:
			Outils3D.cylindre(_barriere, 0.22, 0.6, Vector3(-37.0 + sx, 0.3, z), M(C(0xff7a1a), 0.6), 10)
	Outils3D.boite(_barriere, Vector3(3.2, 0.08, 0.08), Vector3(-37.0, 0.55, 37.6), M(C(0xe8e8e8), 0.6))
	# bâche de chantier (écran côté voisine)
	_bache = Outils3D.boite(self, Vector3(0.1, 2.0, 9.4), Vector3(-26.0, 1.1, 36.8), M(C(0x3b7d4a), 0.9))
	# maison de Mme Ricard
	var hx := MAISON.position.x + MAISON.size.x * 0.5
	var hz := MAISON.position.y + MAISON.size.y * 0.5
	Outils3D.boite(decor, Vector3(MAISON.size.x, 6.0, MAISON.size.y), Vector3(hx, 3.0, hz), Outils3D.mur_exterieur(C(0xd8c7a8), 6.0))
	Outils3D.boite(decor, Vector3(MAISON.size.x + 0.8, 0.5, MAISON.size.y + 0.8), Vector3(hx, 6.25, hz), M(C(0x8a4a3a)))
	Outils3D.mur(murs, Vector3(MAISON.size.x, 6.0, MAISON.size.y), Vector3(hx, 3.0, hz))
	var x0 := MAISON.position.x
	Outils3D.boite(decor, Vector3(0.14, 2.3, 1.1), Vector3(x0 - 0.06, 1.15, 43.0), M(C(0x5a3a2a)))
	Outils3D.boite(decor, Vector3(0.9, 0.12, 1.9), Vector3(x0 - 0.5, 2.5, 43.0), M(C(0x8a4a3a)))
	Outils3D.boite(decor, Vector3(0.6, 0.1, 0.6), Vector3(x0 - 0.35, 0.06, 43.0), M(C(0xd0d0c0)))
	Outils3D.boite(decor, Vector3(0.12, 1.5, 1.7), Vector3(x0 - 0.05, 2.65, 39.0), M(C(0x6a4a30)))
	_vitre_sombre = Outils3D.boite(self, Vector3(0.12, 1.3, 1.5), Vector3(x0 - 0.1, 2.65, 39.0), M(C(0x39465a), 0.2))
	var lum := StandardMaterial3D.new()
	lum.albedo_color = C(0xffe8a0)
	lum.emission_enabled = true
	lum.emission = C(0xffd070)
	lum.emission_energy_multiplier = 1.4
	_vitre_allumee = Outils3D.boite(self, Vector3(0.12, 1.3, 1.5), Vector3(x0 - 0.11, 2.65, 39.0), lum)
	_voisine = Personnage.new()
	var ap := ApparencePersonnage.de("voisine", true)
	ap.merge({"hair": 0x8a8a8a, "hs": 2, "shirt": 0x5a3550, "habit": "pull", "glasses": true, "h": 1.62}, true)
	_voisine.habiller(ap)
	add_child(_voisine)
	_voisine.position = Vector3(x0 - 0.24, 1.68, 39.0)
	_voisine.regard = _voisine.global_position + Vector3(-8, 0, 0)
	_voisine.rotation.y = -PI * 0.5
	# balconnet : elle s'y penche pour surveiller la cour
	Outils3D.boite(decor, Vector3(0.62, 0.08, 1.8), Vector3(x0 - 0.31, 1.62, 39.0), M(C(0xd0d0c0)))
	Outils3D.boite(decor, Vector3(0.06, 0.62, 1.8), Vector3(x0 - 0.6, 1.95, 39.0), M(C(0x6a4a30)))
	for sz: float in [-0.87, 0.87]:
		Outils3D.boite(decor, Vector3(0.6, 0.62, 0.06), Vector3(x0 - 0.3, 1.95, 39.0 + sz), M(C(0x6a4a30)))
	# panneau de petites annonces devant Pièces Auto Express
	var panneau := Node3D.new()
	var pz := _porte("pieces", Vector2(22.0, 12.0))
	panneau.position = Vector3(pz.x + 4.4, 0, pz.y - 0.5)
	add_child(panneau)
	for sx: float in [-0.8, 0.8]:
		Outils3D.boite(panneau, Vector3(0.12, 2.2, 0.12), Vector3(sx, 1.1, 0), M(C(0x6a4a2a)))
	Outils3D.boite(panneau, Vector3(1.8, 1.2, 0.08), Vector3(0, 1.7, 0), M(C(0xb48a4a)))
	for f: Array in [[-0.5, 0.3, 0xffffff], [0.1, 0.35, 0xffe9a0], [0.5, 0.1, 0xffffff], [-0.2, -0.2, 0xc8e0ff]]:
		Outils3D.boite(panneau, Vector3(0.4, 0.3, 0.02), Vector3(f[0], 1.7 + float(f[1]), -0.06), M(C(int(f[2]))))
	for n: Node3D in [decor, _barriere, panneau]:
		Outils3D.fusionner(n)
	_flaques = Node3D.new()
	add_child(_flaques)
	# emplacements : chandelles commandées comme des ponts
	for i in EMPLACEMENTS.size():
		var ch := Chandelles.new()
		ch.name = "Emplacement%d" % (i + 1)
		ch.position = EMPLACEMENTS[i]
		ch.voitures = func() -> Array: return jeu.voitures
		add_child(ch)
		chandelles.append(ch)
	_interactions(coffre, panneau)
	_garage()
	maj()


static func _porte(id: String, defaut: Vector2) -> Vector2:
	for q: Dictionary in Monde.zones():
		if q.id == id:
			return q.porte
	return defaut


func emplacement(i: int) -> Vector3:
	return EMPLACEMENTS[clampi(i, 0, EMPLACEMENTS.size() - 1)]


## La cour comme garage de l'atelier (sans comptoir, sans étagère) : les voitures au noir s'y posent, s'y réparent, en repartent.
func _garage() -> void:
	garage = GarageAtelier.new()
	garage.id = "cour"
	garage.nom = "Cour du studio"
	garage.ponts.assign(chandelles)
	garage.capacite = 2
	garage.cour = Rect2(-54.0, 32.0, 28.0, 17.0)
	garage.place_client = PORTE_RUE
	garage.attente_client = PORTE_RUE
	garage.places = [[EMPLACEMENTS[0], 0.0], [EMPLACEMENTS[1], 0.0]]
	garage.chemin_arrivee = func(i: int) -> Array[Vector3]:
		var l: Array[Vector3] = [PORTE_RUE + Vector3(0, 0, 14.0), PORTE_RUE, EMPLACEMENTS[clampi(i, 0, 1)]]
		return l
	garage.chemin_depart = func(p: Vector3) -> Array[Vector3]:
		var l: Array[Vector3] = [Vector3(p.x, 0, 46.5), PORTE_RUE, PORTE_RUE + Vector3(0, 0, 14.0), PORTE_RUE + Vector3(0, 0, 60.0)]
		return l
	jeu.atelier.enregistrer_garage(garage, false)


func _interactions(coffre: Node3D, panneau: Node3D) -> void:
	var inter := jeu.interactions
	var car: Carriere = noir.carriere
	var i_porte := Interactif.creer("noir:porte", _point(Vector3(MAISON.position.x - 1.4, 1.2, 43.0)), "Frapper chez Mme Ricard", func() -> void: PanneauxNoir.voisine(car))
	i_porte.rayon = 0.8
	inter.ajouter(i_porte)
	var i_coffre := Interactif.creer("noir:coffre", coffre, "Coffre à outils · cour", func() -> void: PanneauxNoir.coffre(car))
	i_coffre.rayon = 0.8
	inter.ajouter(i_coffre)
	var i_emp := Interactif.creer("noir:emp2", _point(Vector3(-37.0, 0.8, 40.0)), func() -> String: return "Aménager le 2e emplacement (%s)" % Partie.euros(Noir.prix(float(Noir.K.emplacement2))),
		func() -> void: PanneauxNoir.emplacement(car))
	i_emp.visible = func() -> bool: return int(noir.n.slots) < 2 and noir.voitures().filter(func(o: Dictionary) -> bool: return int(o.get("pont", 0)) == 1).is_empty()
	i_emp.rayon = 1.2
	inter.ajouter(i_emp)
	var i_ann := Interactif.creer("noir:annonces", panneau, "Panneau de petites annonces", func() -> void: PanneauxNoir.ouvrir(car, 3 if noir.debloque() else 0))
	i_ann.rayon = 0.9
	inter.ajouter(i_ann)
	for id: String in ["ecole", "banque"]:
		var pz := _porte(id, Vector2.INF)
		if pz == Vector2.INF:
			continue
		var g := Interactif.creer("noir:ae:" + id, _point(Vector3(pz.x + 4.6, 1.2, pz.y)), "Guichet auto-entrepreneur", func() -> void: PanneauxNoir.statut(car))
		g.rayon = 0.7
		inter.ajouter(g)
	for k in 8:
		var pf := _point(Vector3(0, -50, 0))
		pf.name = "PointFlaque%d" % k
		_points_flaques.append(pf)
		var fl := Interactif.creer("noir:flaque%d" % k, pf, func() -> String:
			return "Nettoyer la flaque d'huile (kit absorbant)" if int(noir.n.mat.absorbant) > 0 else "Flaque d'huile : il faut un kit absorbant", func() -> void:
				var r := noir.nettoyer_flaque(k)
				Interface.notifier(r if r != "" else "Flaque d'huile nettoyée.", "attention" if r != "" else "bien"))
		fl.visible = func() -> bool: return k < (noir.n.flaques as Array).size()
		fl.rayon = 0.8
		inter.ajouter(fl)


func _point(p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	return n


## Remet la cour à jour : barrière, bâche, chandelles, flaques, fenêtre.
func maj() -> void:
	var n: Dictionary = noir.n
	_barriere.visible = int(n.slots) < 2
	_bache.visible = int(n.mat.bache) > 0 and bool(n.bacheOn)
	for ch in chandelles:
		ch.equipe = int(n.mat.chandelles) > 0
		ch._appliquer()
	for c in _flaques.get_children():
		c.queue_free()
	var fl: Array = n.flaques
	for i in fl.size():
		var f: Dictionary = fl[i]
		Outils3D.cylindre(_flaques, float(f.r), 0.02, Vector3(float(f.x), 0.09, float(f.z)), M(C(0x120f0a), 0.15), 16)
	for k in _points_flaques.size():
		_points_flaques[k].position = Vector3(float(fl[k].x), 0.2, float(fl[k].z)) if k < fl.size() else Vector3(0, -50, 0)
	maj_fenetre()


## Fenêtre de la voisine : allumée la nuit ou quand elle est agacée ; silhouette à la fenêtre au-delà de 30, qui menace du bras au-delà de 60.
func maj_fenetre() -> void:
	if _voisine == null:
		return
	var g := noir.gauge()
	var agacee := g >= float(Noir.K.seuilPlainte)
	var allume := agacee or Partie.nuit > 0.5
	_voisine.visible = agacee
	_vitre_allumee.visible = allume
	_vitre_sombre.visible = not allume
	_voisine.pose = "menace" if g >= float(Noir.K.seuilMenace) else "idle"
	_voisine.humeur = -1.0


## Le contrôleur arrive dans la cour (js/43 startScene) ; le contrôle s'applique quand il y est.
func controleur_arrive() -> void:
	if _controleur != null:
		return
	_controleur = Personnage.new()
	_controleur.name = "Controleur"
	var ap := ApparencePersonnage.de("controleur", false)
	ap.merge({"shirt": 0x1f3a5a, "pants": 0x14243a, "habit": "veste"}, true)
	_controleur.habiller(ap)
	add_child(_controleur)
	_controleur.global_position = DEPART_CONTROLEUR
	var chemin: Array[Vector3] = [ARRET_CONTROLEUR]
	_controleur.aller(chemin, ARRET_CONTROLEUR + Vector3(0, 0, -3))
	_ctl_phase = "in"


func _process(_delta: float) -> void:
	if _controleur == null:
		if noir and noir.n.ctlPending != null and _ctl_phase == "":
			controleur_arrive()
		return
	match _ctl_phase:
		"in":
			if not _controleur.en_marche() and not get_tree().paused and not Interface.bloque_le_jeu():
				_ctl_phase = "panel"
				var rep := noir.controle(str(noir.n.ctlPending.src) if noir.n.ctlPending is Dictionary else "voisine")
				var p := PanneauxNoir.rapport(rep)
				p.ferme.connect(func() -> void: _ctl_phase = "out")
		"out":
			var chemin: Array[Vector3] = [DEPART_CONTROLEUR]
			_controleur.aller(chemin, DEPART_CONTROLEUR)
			_ctl_phase = "partir"
		"partir":
			if not _controleur.en_marche():
				_controleur.queue_free()
				_controleur = null
				_ctl_phase = ""
