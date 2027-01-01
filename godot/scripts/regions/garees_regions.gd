class_name GareesRegions
extends Node3D
## Voitures garées des régions. Au loin, les caisses simples posées par DecorRegion (un lot fixe par carré, qui porte aussi l'ombre) ; près du
## joueur, leur vrai modèle (LotsVrais) et une tache au sol. La caisse remplacée reste dans son lot,
## invisible sauf pour l'ombre (CACHEE, lue par voiture_ville.gdshader). Rien n'est refait tant que la caméra ne bouge pas.

## Comme CorpsVille.NOMBRES, plus serré : les régions sont quatre fois plus légères que la ville, et rien ne roule ici.
const NOMBRES := [[[0, 0.0], [0, 0.0], [0, 0.0]], [[0, 0.0], [2, 12.0], [5, 35.0]], [[1, 8.0], [3, 20.0], [10, 60.0]], [[1, 10.0], [3, 24.0], [12, 70.0]]]
## Camions garés (tracteur et remorque comptent chacun) : le corps fin tout près ; sinon le corps léger de leur lot fixe.
const NOMBRES_LOURDS := [[[0, 0.0], [0, 0.0], [0, 0.0]], [[0, 0.0], [0, 0.0], [0, 0.0]], [[2, 30.0], [0, 0.0], [0, 30.0]], [[4, 40.0], [0, 0.0], [0, 40.0]]]
const CACHEE := 2.0
const TACHES := 48
const MARGE := 20.0              ## m : le voisinage n'est refait que quand la caméra a bougé d'autant

var voitures: Array[Dictionary] = []      ## {x, y, z, ry, L, W, modele, couleur, lot, rang, roues, rang_roue, racine}
var lots: LotsVrais
var lourds: LotsVrais
var ombres: OmbresVille
var cout_ms := 0.0               ## dernière mise à jour
var _vue := Transform3D()
var _voisines: Array[Dictionary] = []
var _centre := [Vector3.INF, -1, -1]      ## caméra, voitures et qualité du dernier voisinage
var _etat := []                  ## [voitures, modèles prêts, qualité] de la dernière mise à jour


## Celui de la partie, créé avec les premières voitures garées.
static func de(regions: Node) -> GareesRegions:
	var g := regions.get_node_or_null("Garees") as GareesRegions
	if g == null:
		g = GareesRegions.new()
		g.name = "Garees"
		regions.add_child(g)
	return g


func ajouter(c: Dictionary) -> void:
	voitures.append(c)


## Ce décor s'en va avec ses voitures.
func retirer(racine: Node3D) -> void:
	voitures = voitures.filter(func(c: Dictionary) -> bool: return c.racine != racine)
	_voisines.clear()
	_centre = [Vector3.INF, -1, -1]
	_etat = []


func regler_nuit(n: float) -> void:
	if ombres:
		ombres.regler_nuit(n)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or voitures.is_empty():
		return
	var etat := [voitures.size(), CorpsVille.nombre_prets(), Reglages.qualite, cam.fov]
	if etat == _etat and cam.global_transform.is_equal_approx(_vue):
		return
	_etat = etat
	_vue = cam.global_transform
	mettre_a_jour(cam, Reglages.qualite)


func mettre_a_jour(cam: Camera3D, qualite: int) -> void:
	var t := Time.get_ticks_usec()
	if lots == null:
		lots = LotsVrais.new(self, DecorRegion.materiau_garees, DecorRegion.materiau_roues, false)
		lourds = LotsVrais.new(self, DecorRegion.materiau_garees, DecorRegion.materiau_roues, false, true)
		ombres = OmbresVille.new(self, TACHES)
		ombres.regler_nuit((get_parent().get_parent() as Jeu).ville._nuit)
	var limites: Array = NOMBRES[qualite]
	var portee := maxf(float(limites[2][1]) * 1.12, OmbresVille.PORTEE)
	var oeil := cam.global_position
	var champ := cam.get_frustum()
	var vues := []
	var proches := []
	var simples := []
	var gros := []
	if oeil.distance_to(_centre[0]) > MARGE or _centre[1] != voitures.size() or _centre[2] != qualite:
		_centre = [oeil, voitures.size(), qualite]
		_voisines.clear()
		for c in voitures:
			if Vector3(c.x, 0.8, c.z).distance_to(oeil) < portee + MARGE:
				_voisines.append(c)
			else:
				c.attend = false
				simples.append(c)
	for c in _voisines:
		var p := Vector3(c.x, 0.8, c.z)
		var d := p.distance_to(oeil)
		if d >= portee:
			c.attend = false
			simples.append(c)
			continue
		if not (c.racine as Node3D).visible or not dans(champ, p, 7.0 if c.get("lourd", false) else 2.8):
			c.attend = false      # hors de vue : elle peut changer de corps sans qu'on le voie
			continue
		vues.append([d, c])
		var lourd: bool = c.get("lourd", false)
		var dv := LotsVrais.retenue(c, d, NOMBRES_LOURDS[qualite] if lourd else limites)
		if dv < 0.0:
			simples.append(c)
		elif lourd:
			gros.append([dv, c])
		else:
			proches.append([dv, c])
	vues.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	ombres.ecrire(vues if qualite > 0 else [], 0, 0.0)      # l'ombre du soleil vient déjà des caisses
	simples.append_array(lots.ecrire(proches, limites))
	simples.append_array(lourds.ecrire(gros, NOMBRES_LOURDS[qualite]))
	for q: Array in proches + gros:
		if int(q[1].corps) > 0:
			_cacher(q[1], true)
	for c: Dictionary in simples:
		c.corps = 0
		_cacher(c, false)
	cout_ms = (Time.get_ticks_usec() - t) / 1000.0


static func dans(champ: Array[Plane], p: Vector3, rayon := 2.8) -> bool:
	for pl in champ:
		if pl.distance_to(p) > rayon:
			return false
	return true


## Retire (ou remet) la caisse simple et ses roues de leurs lots.
static func _cacher(c: Dictionary, oui: bool) -> void:
	if bool(c.get("cachee", false)) == oui:
		return
	c.cachee = oui
	var col: Color = c.couleur
	(c.lot as MultiMesh).set_instance_custom_data(c.rang, Color(col.r, col.g, col.b, CACHEE if oui else 0.0))
	for k in (c.poses_roues as Array).size():
		(c.roues as MultiMesh).set_instance_transform(int(c.rang_roue) + k, Transform3D(Basis().scaled(Vector3.ZERO), Vector3(c.x, 0.0, c.z)) if oui else c.poses_roues[k])
