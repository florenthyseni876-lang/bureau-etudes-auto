class_name LotsVrais
extends RefCounted
## Dessine avec leur vrai modèle (CorpsVille) les voitures proches d'une caméra : un lot par modèle et par finesse, un lot de roues par
## finesse. Servent la ville (Circulation), les voitures garées des régions (GareesRegions) et leur trafic (TraficRegions).
## Une voiture : {x, z, ry, couleur (linéaire), modele.id} et, si besoin, {y, roule, frein} ; `corps` y est tenu à jour (0 : caisse simple,
## 1 à 3 : finesse), et `attend` : vue de près avant que son modèle soit prêt, elle garde sa caisse tant qu'on la regarde.

var vraies := [0, 0, 0]          ## voitures dessinées à cette image dans chaque finesse
var lots := {}                   ## « finesse|id » → MultiMeshInstance3D
var _parent: Node3D
var _materiau: Material
var _roues: Array[MultiMeshInstance3D] = []      ## fines, légères


func _init(parent: Node3D, materiau: Material, mat_roue: Material) -> void:
	_parent = parent
	_materiau = materiau
	var l: Array = CorpsVille.NOMBRES[3]
	_roues.append(_lot(CorpsVille.roue(), (int(l[0][0]) + int(l[1][0])) * 4, mat_roue, "RouesVraies", false))
	_roues.append(_lot(CorpsVille.roue_legere(), int(l[2][0]) * 4, mat_roue, "RouesLegeres", false))


func _lot(mesh: Mesh, places: int, mat: Material, nom: String, teinte: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = teinte
	mm.mesh = mesh
	mm.instance_count = places
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.name = nom
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e4, -50, -1e4), Vector3(2e4, 500, 2e4))      # le tri par la vue est déjà fait, voiture par voiture
	mi.visible = false
	_parent.add_child(mi)
	return mi


## Distance qui compte pour choisir la finesse de `c`, vue à `d` mètres ; -1 : elle reste en caisse simple.
static func retenue(c: Dictionary, d: float, limites: Array) -> float:
	# un corps déjà pris se garde un peu plus loin : pas d'aller-retour à la limite
	var dv := d * (0.9 if int(c.get("corps", 0)) > 0 else 1.0)
	if dv >= float(limites[2][1]):
		c.attend = false
		return -1.0
	if not CorpsVille.pret(c.modele.id):
		c.attend = true
	return -1.0 if c.get("attend", false) else dv


## `proches` : [distance retenue, voiture] ; renvoie les voitures en trop, à dessiner en caisse simple.
func ecrire(proches: Array, limites: Array) -> Array:
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var reste := []
	var rangs := {}
	vraies = [0, 0, 0]
	for q: Array in proches:
		var c: Dictionary = q[1]
		var f := 0
		while f < 3 and (float(q[0]) >= float(limites[f][1]) or vraies[f] >= int(limites[f][0])):
			f += 1
		c.corps = 0 if f == 3 else f + 1
		if f == 3:
			reste.append(c)
			continue
		var cle: String = CorpsVille.FINESSES[f] + "|" + str(c.modele.id)
		if not lots.has(cle):
			lots[cle] = _lot(CorpsVille.corps(c.modele.id)[CorpsVille.FINESSES[f]], int(CorpsVille.NOMBRES[3][f][0]), _materiau, "Vraies_" + cle.replace("|", "_"), true)
		var rang: int = rangs.get(cle, 0)
		_poser(c, (lots[cle] as MultiMeshInstance3D).multimesh, rang, _roues[0 if f < 2 else 1].multimesh, (int(vraies[0]) + int(vraies[1]) if f < 2 else int(vraies[2])) * 4)
		rangs[cle] = rang + 1
		vraies[f] += 1
	for cle: String in lots:
		_montrer(lots[cle], rangs.get(cle, 0))
	_montrer(_roues[0], (int(vraies[0]) + int(vraies[1])) * 4)
	_montrer(_roues[1], int(vraies[2]) * 4)
	return reste


static func _montrer(mi: MultiMeshInstance3D, n: int) -> void:
	mi.multimesh.visible_instance_count = n
	mi.visible = n > 0


static func _poser(c: Dictionary, mm: MultiMesh, rang: int, roues: MultiMesh, roue: int) -> void:
	var b := Basis(Vector3.UP, c.ry)
	var o := Vector3(c.x, c.get("y", 0.0), c.z)
	mm.set_instance_transform(rang, Transform3D(b, o))
	var col: Color = c.couleur
	mm.set_instance_custom_data(rang, Color(col.r, col.g, col.b, 1.0 if c.get("frein", false) else 0.0))
	var tourne := b * Basis(Vector3.RIGHT, fmod(c.get("roule", 0.0), TAU))
	var j := 0
	for e: Array in CorpsVille.corps(c.modele.id).essieux:
		var r: float = e[2]
		for sx: float in [-1.0, 1.0]:
			roues.set_instance_transform(roue + j, Transform3D(tourne.scaled_local(Vector3(r, r, r)), o + b * Vector3(sx * float(e[1]), r, e[0])))
			j += 1
