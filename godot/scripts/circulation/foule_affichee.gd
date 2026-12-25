class_name FouleAffichee
extends RefCounted
## Dessin des passants et des habitués : deux MultiMesh, de près et au loin, avec les seules personnes que la caméra peut voir. Une
## foule envoyée d'un bloc coûtait 480 000 triangles, même quand on n'en voyait personne (de l'autre côté de la rue, ou depuis un
## logement). La simulation n'en sait rien : elle garde chaque personne à sa place dans ses propres tampons.
##
##   debut(camera, qualite) · ajouter(tampon, rang) pour chaque personne · fin() ; voit(p, rayon) sert aussi aux voitures

const PAS := 20                  ## flottants par personne dans MultiMesh.buffer
## selon la qualité (basse, moyenne, haute, ultra) : corps complet jusqu'à (m), personne au-delà de (m), maillage lointain (MaillagePieton.niveau)
const PORTEES := [[5.0, 75.0, 2], [9.0, 150.0, 2], [14.0, 220.0, 1], [22.0, 260.0, 1]]
const VOITURES := [130.0, INF, INF, INF]     ## voitures de la circulation : distance de vue selon la qualité (m)
const OMBRE_VOITURE := 6.0       ## une voiture juste hors champ peut avoir son ombre à l'image (soleil bas)
const RETRO := 150.0             ## portée du rétroviseur : tant qu'il est affiché, on dessine aussi ce qui est derrière
const OMBRE := 30.0              ## en Ultra, une personne hors champ garde son ombre jusqu'à cette distance

var rendus: Array[MultiMeshInstance3D] = []
var montres := 0                 ## personnes dessinées à cette image
var _tampons: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var _nombre: Array[int] = [0, 0]
var _bornes: Array[AABB] = [AABB(), AABB()]
var _places := 0
var _cote: Array[Plane] = []     ## côtés du champ de vision
var _oeil := Vector3.ZERO
var _p: Array = PORTEES[2]
var _partout := true             ## pas de caméra : tout le monde
var _ombres := false
var _qualite := 2


func _init(parent: Node3D, matiere: Material, places: int) -> void:
	_places = places
	for i in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = MaillagePieton.niveau(i)
		mm.instance_count = places
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = ["Pietons", "PietonsLoin"][i]
		mi.multimesh = mm
		mi.material_override = matiere
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		parent.add_child(mi)
		rendus.append(mi)


func debut(cam: Camera3D, qualite: int) -> void:
	_p = PORTEES[clampi(qualite, 0, 3)]
	_ombres = qualite >= 3
	_qualite = clampi(qualite, 0, 3)
	var loin := MaillagePieton.niveau(int(_p[2]))
	if rendus[1].multimesh.mesh != loin:
		rendus[1].multimesh.mesh = loin
	_partout = cam == null
	if cam:
		_oeil = cam.global_position
		_cote = cam.get_frustum()
	for i in 2:
		_tampons[i].clear()
		_nombre[i] = 0
	montres = 0


## Une boule de ce rayon touche-t-elle le champ de vision (ou celui du rétroviseur) ?
func voit(p: Vector3, rayon: float) -> bool:
	if _partout or RetroPolice.actif and p.distance_to(_oeil) < RETRO:
		return true
	for c in _cote:
		if c.distance_to(p) > rayon:
			return false
	return true


func voit_voiture(p: Vector3) -> bool:
	return _partout or p.distance_to(_oeil) < VOITURES[_qualite] and voit(p, 4.0 + (OMBRE_VOITURE if _qualite >= 1 else 0.0))


func ajouter(tampon: PackedFloat32Array, rang: int) -> void:
	var o := rang * PAS
	var p := Vector3(tampon[o + 3], tampon[o + 7] + 0.9, tampon[o + 11])
	var d := p.distance_to(_oeil)
	var n := 0
	if not _partout:
		if d > _p[1]:
			return
		if not (_ombres and d < OMBRE) and not voit(p, 1.2):      # une personne tient dans une boule de 1,2 m
			return
		n = 0 if d < _p[0] else 1
	_tampons[n].append_array(tampon.slice(o, o + PAS))
	_bornes[n] = AABB(p, Vector3.ZERO) if _nombre[n] == 0 else _bornes[n].expand(p)
	_nombre[n] += 1
	montres += 1


func fin() -> void:
	for i in 2:
		var mi := rendus[i]
		mi.visible = _nombre[i] > 0
		if _nombre[i] == 0:
			continue
		_tampons[i].resize(_places * PAS)
		mi.multimesh.buffer = _tampons[i]
		mi.multimesh.visible_instance_count = _nombre[i]
		mi.custom_aabb = _bornes[i].grow(1.4)


func regler_ombres(oui: bool) -> void:
	for mi in rendus:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if oui else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
