class_name SiegeMarque
extends Node3D
## Usine posée sur le terrain industriel dès qu'une marque y est fondée : hall de production, bureaux, quai de chargement, parking,
## portique et enseigne au nom de la marque, éclairés la nuit. Remplace le conteneur et le panneau « à vendre » de la ville ;
## tout repart avec le nœud (faillite, fin de partie). Mêmes outils que la ville : Batiments, son matériau de façade, Enseigne.
## Repère (u, v) de Monde.loc : u le long de la rue, v vers le fond ; le portail est en (0, 0), ouvert sur 8 m ;
## le terrain va de -18 à 18 et de 0 à 44.

const HALL := Rect2(-17.0, 16.0, 22.0, 24.0)        ## u, v, largeur, profondeur
const BUREAUX := Rect2(5.0, 14.0, 12.0, 18.0)
const H_HALL := 8.0
const H_BUREAUX := 10.5
const H_QUAI := 1.1
const PORTES := [-13.5, -8.0]                      ## u des deux portes du quai
const LAMPES := [Vector2(-5.2, 5.0), Vector2(4.6, 8.6), Vector2(-16.8, 3.0)]
const FOND := Color("1d2b3a")
const ACIER := Color(0.27, 0.29, 0.32)
const JAUNE := Color(0.85, 0.6, 0.08)

const GAREES := [Vector2(6.8, 4.7), Vector2(11.6, 4.6), Vector2(16.4, 4.8)]      ## voitures du personnel, sur les places
const PREMIERE := Vector2(14.7, 10.9)               ## la première voiture de la marque, devant les bureaux
const APPROCHE := 130.0                             ## m : rien de tout cela n'est bâti avant

var marque := ""
var premiere: Node3D
var _jeu: Jeu
var _garees: Node3D
var _decor: DecorRegion             ## gardé : la pose des voitures s'étale sur plusieurs images
var _attente := 0.0
var _ville: Ville
var _zone: Dictionary
var _murs: Node3D
var _lampes: Array[Vector3] = []


## Usine de `p_marque` sur le terrain de cette partie.
static func poser(jeu: Jeu, p_marque: String) -> SiegeMarque:
	var s := SiegeMarque.new()
	s.name = "SiegeMarque"
	s.marque = p_marque
	s._jeu = jeu
	s._ville = jeu.ville
	s._zone = Monde.zone("terrain")
	jeu.add_child(s)
	s._construire()
	s._degager(jeu)
	return s


## Panneau « à vendre », conteneur et citernes de la ville : là tant que le terrain n'est pas réservé, ou que rien n'y est bâti.
static func chantier(ville: Ville, a_vendre: bool, conteneur: bool) -> void:
	for nom: String in ["EnseigneTerrain", "ChantierTerrain"]:
		var visible_ := a_vendre if nom == "EnseigneTerrain" else conteneur
		var n := ville.get_node_or_null(nom) as Node3D
		if n == null:
			continue
		n.visible = visible_
		for f: CollisionShape3D in n.find_children("*", "CollisionShape3D", true, false):
			f.set_deferred("disabled", not visible_)


## Point (u, v) du terrain, à la hauteur y.
func _p(u: float, v: float, y := 0.0) -> Vector3:
	return Monde.loc(_zone, u, v) + Vector3(0, y, 0)


## Taille du monde d'un volume donné par sa largeur (rue), sa hauteur et sa profondeur.
func _t(largeur: float, hauteur: float, profondeur: float) -> Vector3:
	return Vector3(profondeur, hauteur, largeur) if absf((_zone.n as Vector2).x) > 0.5 else Vector3(largeur, hauteur, profondeur)


func _construire() -> void:
	_murs = Node3D.new()
	_murs.name = "Collisions"
	add_child(_murs)
	var b := Batiments.new()
	b.materiau_facade = _ville.batiments.materiau_facade      # la nuit et l'usure de la ville
	var devant := _ville._devant(_zone)
	_volume(b, HALL, H_HALL, {"style": Batiments.BETON, "teinte": Color(0.8, 0.82, 0.84), "acrotere": FOND, "corniche": FOND, "porte": false, "devant": devant})
	_volume(b, BUREAUX, H_BUREAUX, {"style": Batiments.BUREAUX, "teinte": Color(0.72, 0.78, 0.84), "acrotere": Color(0.88, 0.89, 0.9), "corniche": Color(0.88, 0.89, 0.9), "devant": devant, "auvent": FOND, "couleur_porte": FOND})
	_toits(b)
	_quai(b)
	_cour(b)
	_lampadaires(b)
	b.terminer(self)
	_enseignes()


func _volume(b: Batiments, r: Rect2, h: float, options: Dictionary) -> void:
	var c := _p(r.get_center().x, r.get_center().y)
	var t := _t(r.size.x, h, r.size.y)
	options.merge({"x": c.x, "z": c.z, "w": t.x, "d": t.z, "H": h})
	b.batiment(options)
	Outils3D.mur(_murs, t, c + Vector3(0, h * 0.5, 0))


## Verrières du hall (allumées la nuit), extracteurs, groupe froid des bureaux.
func _toits(b: Batiments) -> void:
	var c := HALL.get_center()
	for v: float in [-7.0, 0.0, 7.0]:
		b.uni(_p(c.x, c.y + v, H_HALL + 0.55), _t(HALL.size.x - 5.0, 1.0, 2.0), Color(0.62, 0.66, 0.7))
		b.uni(_p(c.x, c.y + v, H_HALL + 1.1), _t(HALL.size.x - 5.4, 0.14, 1.6), Color(0.75, 0.86, 0.95), true)
	for u: float in [-6.5, 0.0, 6.5]:
		b.uni(_p(c.x + u, c.y + 3.5, H_HALL + 0.7), _t(1.1, 1.3, 1.1), ACIER)
	c = BUREAUX.get_center()
	b.uni(_p(c.x + 1.5, c.y + 2.0, H_BUREAUX + 0.9), _t(4.0, 1.6, 2.6), Color(0.55, 0.57, 0.6))
	b.uni(_p(c.x - 4.0, c.y + 4.0, H_BUREAUX + 1.4), _t(2.6, 2.6, 2.6), Color(0.8, 0.81, 0.82))


## Quai : plate-forme, deux portes sectionnelles, butoirs, auvent, et une remorque à charger.
func _quai(b: Batiments) -> void:
	var v0 := HALL.position.y
	var milieu: float = (PORTES[0] + PORTES[1]) * 0.5
	var large := 11.5
	b.uni(_p(milieu, v0 - 1.25, H_QUAI * 0.5), _t(large, H_QUAI, 2.5), Color(0.5, 0.5, 0.49))
	b.uni(_p(milieu, v0 - 2.52, H_QUAI - 0.12), _t(large, 0.22, 0.06), JAUNE)
	Outils3D.mur(_murs, _t(large, H_QUAI, 2.5), _p(milieu, v0 - 1.25, H_QUAI * 0.5))
	for u: float in PORTES:
		b.uni(_p(u, v0 - 0.05, H_QUAI + 1.85), _t(3.7, 3.7, 0.12), FOND)
		for i in 6:
			b.uni(_p(u, v0 - 0.1, H_QUAI + 0.33 + i * 0.58), _t(3.3, 0.54, 0.1), Color(0.84, 0.85, 0.86))
		for s: float in [-1.0, 1.0]:
			b.uni(_p(u + s * 1.1, v0 - 2.6, H_QUAI - 0.5), _t(0.3, 0.55, 0.2), Color(0.08, 0.08, 0.09))
	b.uni(_p(milieu, v0 - 1.5, 5.15), _t(large + 0.6, 0.2, 3.0), FOND)
	b.uni(_p(milieu, v0 - 1.5, 5.02), _t(large - 1.0, 0.06, 0.3), Color(1.0, 0.93, 0.8), true)
	# marches au bout du quai
	for i in 4:
		var h := H_QUAI * (4 - i) / 5.0
		b.uni(_p(milieu + large * 0.5 + 0.2 + i * 0.35, v0 - 1.8, h * 0.5), _t(0.4, h, 1.3), Color(0.56, 0.56, 0.55))
	# remorque reculée contre le quai
	var ur: float = PORTES[0]
	var vr := v0 - 2.75 - 4.0
	b.uni(_p(ur, vr, 2.55), _t(2.5, 2.7, 8.0), Color(0.86, 0.87, 0.88))
	b.uni(_p(ur, vr, 1.32), _t(2.54, 0.22, 8.04), FOND)
	b.uni(_p(ur, vr, 1.1), _t(1.0, 0.25, 7.6), ACIER)
	for s: float in [-1.0, 1.0]:
		for d: float in [1.4, 2.6]:
			var roue := Outils3D.cylindre(self, 0.48, 0.32, _p(ur + s * 1.0, vr + d, 0.48), Outils3D.materiau(Color(0.05, 0.05, 0.055), 0.9), 14)
			roue.rotation = Vector3(PI * 0.5, 0, 0) if _t(1, 0, 0).z > 0.5 else Vector3(0, 0, PI * 0.5)
		b.uni(_p(ur + s * 0.8, vr - 2.6, 0.5), _t(0.14, 1.0, 0.14), ACIER)
	Outils3D.mur(_murs, _t(2.5, 3.9, 8.0), _p(ur, vr, 1.95))


## Parking devant les bureaux, passage à pied, bacs à plantes.
func _cour(b: Batiments) -> void:
	# peinture au sol : à part, le matériau de façade assombrit tout ce qui est à plat
	var sol := Node3D.new()
	sol.name = "Marquages"
	add_child(sol)
	var peinture := Outils3D.materiau(Color(0.93, 0.93, 0.9), 0.7)
	for i in 6:
		Outils3D.boite(sol, _t(0.12, 0.02, 5.0), _p(5.6 + i * 2.4, 5.0, 0.012), peinture)
	Outils3D.boite(sol, _t(12.12, 0.02, 0.12), _p(11.6, 7.56, 0.012), peinture)
	for i in 5:
		b.uni(_p(6.8 + i * 2.4, 7.2, 0.07), _t(1.7, 0.12, 0.16), Color(0.62, 0.62, 0.6))
	for i in 7:         # passage à pied, du portail à la porte des bureaux
		Outils3D.boite(sol, _t(0.7, 0.02, 1.6), _p(3.6 + i * 1.1, 10.8, 0.012), peinture)
	Outils3D.fusionner(sol)
	for s: float in [-1.0, 1.0]:
		var p := _p(BUREAUX.get_center().x + s * 3.6, BUREAUX.position.y - 0.9)
		b.uni(p + Vector3(0, 0.3, 0), _t(3.4, 0.6, 0.9), Color(0.6, 0.59, 0.57))
		b.uni(p + Vector3(0, 0.8, 0), _t(3.1, 0.55, 0.65), Color(0.13, 0.24, 0.08))
		Outils3D.mur(_murs, _t(3.4, 1.0, 0.9), p + Vector3(0, 0.5, 0))


## Mâts de la cour ; les lumières sont celles de la ville (Mobilier allume les plus proches de la caméra).
func _lampadaires(b: Batiments) -> void:
	for l: Vector2 in LAMPES:
		b.uni(_p(l.x, l.y, 3.0), _t(0.14, 6.0, 0.14), ACIER)
		b.uni(_p(l.x, l.y, 0.2), _t(0.4, 0.4, 0.4), Color(0.5, 0.5, 0.49))
		b.uni(_p(l.x, l.y, 6.05), _t(1.5, 0.12, 0.34), ACIER)
		b.uni(_p(l.x, l.y, 5.97), _t(1.3, 0.05, 0.26), Color(1.0, 0.93, 0.8), true)
		Outils3D.mur(_murs, Vector3(0.24, 6.0, 0.24), _p(l.x, l.y, 3.0))
		_lampes.append(_p(l.x, l.y, 5.8))
	_ville.mobilier.lampadaires.append_array(_lampes)


## Voitures de la cour, à l'approche du joueur : bâties plus tôt, elles allongeraient le chargement.
func _process(delta: float) -> void:
	_attente -= delta
	var cam := get_viewport().get_camera_3d()
	if _attente > 0.0 or cam == null or cam.global_position.distance_to(_p(0.0, 10.0)) > APPROCHE:
		return
	_attente = 1.0
	if _garees == null and Regions.instance:
		_garees = Node3D.new()
		_garees.name = "Garees"
		add_child(_garees)
		_decor = DecorRegion.new(_garees, 7)
		var n: Vector2 = _zone.n
		for p: Vector2 in GAREES:
			var c := _p(p.x, p.y)
			_decor.voiture_garee(c.x, c.z, atan2(n.x, n.y))
		_decor.poser_garees_seules()
	elif premiere == null:
		var gamme := (_jeu.get_meta("carriere") as Carriere).marque.en_vente() if not Partie.invite else []
		if gamme.is_empty():
			return
		premiere = Voiture3dBE.creer((gamme[0] as Dictionary).snap)
		premiere.name = "Premiere"
		add_child(premiere)
		premiere.position = _p(PREMIERE.x, PREMIERE.y)
		premiere.rotation.y = (0.0 if _t(1, 0, 0).z > 0.5 else PI * 0.5)
		Outils3D.mur(_murs, _t(4.5, 1.5, 1.9), _p(PREMIERE.x, PREMIERE.y, 0.75))


func _enseignes() -> void:
	var e := Node3D.new()
	e.name = "Enseignes"
	add_child(e)
	var titre := marque.to_upper()
	var portique := Enseigne.creer(e, titre, "Siège et usine", FOND, Color.WHITE, 9.0, 1.7, true)
	portique.name = "Portique"
	_ville._poser_sur_facade(portique, _zone, float(_zone.H) + 1.6, 0.3)       # sur les poteaux de l'ancien panneau
	var hall := Enseigne.creer(e, titre, "", FOND, Color.WHITE, 15.0, 1.9, true, 200.0)
	hall.name = "SurLeHall"
	hall.position = _p(HALL.get_center().x + 1.0, HALL.position.y - 0.25, 6.55)
	hall.rotation = portique.rotation
	Outils3D.fusionner(e)


## Fondée par l'autre joueur ou depuis un autre lieu : rien ne reste pris dans les murs.
func _degager(jeu: Jeu) -> void:
	if jeu.pieton and _dedans(jeu.pieton.global_position):
		jeu.pieton.global_position = _p(0.0, -2.0, 0.2)
	for v in jeu.voitures:
		if is_instance_valid(v) and _dedans(v.global_position):
			var ou := VoitureCoincee.endroit(jeu, v)
			if not ou.is_empty():
				v.placer(ou[0], ou[1])


func _dedans(p: Vector3) -> bool:
	var r := Monde.emprise(_zone)
	return r.has_point(Vector2(p.x, p.z)) and p.y < H_BUREAUX


func _exit_tree() -> void:
	if _garees and Regions.instance:
		GareesRegions.de(Regions.instance).retirer(_garees)
	if is_instance_valid(_ville) and is_instance_valid(_ville.mobilier):
		for l in _lampes:
			_ville.mobilier.lampadaires.erase(l)
	_lampes.clear()


## Nom de la marque sur une usine achetée, par-dessus l'enseigne du bâtiment (fondue avec celles de la ville).
static func enseigner(jeu: Jeu, id: String, p_marque: String) -> Node3D:
	var z := Monde.zone(id)
	var l := minf(float(z.w if absf((z.n as Vector2).y) > 0.5 else z.d) - 3.0, 9.0) + 1.0
	var e := Enseigne.creer(jeu, p_marque.to_upper(), "Siège et usine", FOND, Color.WHITE, l, l * 0.2, true, 200.0)
	e.name = "EnseigneMarque"
	jeu.ville._poser_sur_facade(e, z, float(z.H) - 1.25, 0.35)
	Outils3D.fusionner(e)
	return e
