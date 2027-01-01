class_name CarrosseriePolice
extends Node3D
## La vraie carrosserie d'une voiture de police, dessinée près du joueur : maillages du modèle (partagés avec les autres voitures
## du jeu), livrée, roues qui tournent et braquent, feux. Même découpage que Carrosserie : détaillée jusqu'à `detail()`,
## simplifiée jusqu'à `portee()`, puis la caisse simple de la ville (UnitePolice). Pas d'habitacle : les vitres sont teintées.

const DETAIL := 14.0              ## m : un contrôle se passe à moins de 6 m ; plus loin, le corps simplifié suffit (12 000 triangles au lieu de 57 000)
const ROUES := 24.0
const PLAQUE_LISIBLE := 14.0

var _corps: Node3D
var _mat_phares := MateriauxVoiture.feux(false)
var _mat_feux := MateriauxVoiture.feux(true)
var _roues: Array[MultiMesh] = []        ## avant puis arrière, de près puis de loin : deux roues chacune
var _moyeux: Array[Vector3] = []
var _rayon := 0.32
var _angle := 0.0
var _braquage := 0.0
var _etat := Vector2(-1, -1)             ## (nuit, freine) déjà réglés
var _pres: Array[GeometryInstance3D] = []
var _loin: Array[GeometryInstance3D] = []
var _roues_pres: Array[GeometryInstance3D] = []
var _roues_loin: Array[GeometryInstance3D] = []
var _ombre: MeshInstance3D


static func vitres() -> ShaderMaterial:
	return MateriauxVoiture._mat("vitres_police", func() -> ShaderMaterial: return MateriauxVoiture.vitre(Color(0.012, 0.015, 0.019, 0.97)))


## Fin du modèle détaillé.
static func detail() -> float:
	return minf(Carrosserie.portee_detail, DETAIL)


## Distance où la caisse simple de la ville prend le relais.
static func portee() -> float:
	return Carrosserie._portee_simple(Carrosserie.portee_detail)


func preparer(id: String, numero: String) -> void:
	name = "Carrosserie"
	var m := FabriqueVoitures.modele(id)
	var l := PreparationPolice.livree(id)
	var blanc := MateriauxVoiture.peinture(Color(0.93, 0.94, 0.95))
	_corps = Node3D.new()
	_corps.position.z = -float(m.centre_essieux)
	add_child(_corps)
	var s: Dictionary = m.surfaces
	var caisse := _maille(_corps, m.caisse, _pres)
	for q: Array in [["peinture", blanc], ["verre", vitres()], ["phares", _mat_phares], ["feux", _mat_feux]]:
		if s.has(q[0]):
			caisse.set_surface_override_material(s[q[0]], q[1])
	var capot := _maille(_corps, m.capot, _pres)
	capot.position = m.capot_pivot
	capot.set_surface_override_material(0, blanc)
	_maille(_corps, l.pres, _pres)
	_ombre = _maille(_corps, m.ombre, [] as Array[GeometryInstance3D])
	_ombre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_maille(_corps, m.lointain, _loin).set_surface_override_material(0, blanc)
	_maille(_corps, l.loin, _loin)
	_poser_roues(m)
	for av: bool in [true, false]:
		var pl: Array = m.plaque_av if av else m.plaque_ar
		var t := Label3D.new()
		t.text = numero
		t.font_size = 64
		t.pixel_size = 0.0011
		t.modulate = Color(0.05, 0.05, 0.08)
		t.outline_size = 0
		t.double_sided = false
		t.visibility_range_end = PLAQUE_LISIBLE
		var b := LivreePolice.base_plaque(pl, av)
		t.transform = Transform3D(b, (pl[0] as Vector3) + b * Vector3(0, 0, 0.007))
		_corps.add_child(t)
	add_to_group(&"carrosseries")
	accorder_portee()


func _maille(parent: Node3D, mesh: Mesh, liste: Array[GeometryInstance3D]) -> MeshInstance3D:
	var mi := Carrosserie.maille()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	liste.append(mi)
	return mi


func _poser_roues(m: Dictionary) -> void:
	var a: Dictionary = m.ancres
	for hub: String in ["hubFL", "hubFR", "hubRL", "hubRR"]:
		_moyeux.append((a[hub] as Vector3) + _corps.position)
	_rayon = float(m.roues.av.rt)
	for liste: Array in [[_roues_pres, "roue"], [_roues_loin, "loin"]]:
		for essieu: String in ["av", "ar"]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = m.roues[essieu][liste[1]]
			mm.instance_count = 2
			_roues.append(mm)
			var n := MultiMeshInstance3D.new()
			n.layers = Carrosserie.COUCHE_VOITURES
			n.multimesh = mm
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(n)
			(liste[0] as Array[GeometryInstance3D]).append(n)
	_tourner_roues()


## Appelé aussi quand le réglage de qualité change (groupe « carrosseries »).
func accorder_portee() -> void:
	var p := detail()
	for g in _pres:
		g.visibility_range_end = p
	for g in _loin:
		g.visibility_range_begin = p - Carrosserie.RECOUVREMENT
		g.visibility_range_end = portee()
	# les jantes et l'ombre se remarquent plus que la tôle : elles tiennent plus loin
	var r := minf(Carrosserie.portee_detail, ROUES)
	for g in _roues_pres:
		g.visibility_range_end = r
	for g in _roues_loin:
		g.visibility_range_begin = r - Carrosserie.RECOUVREMENT
		g.visibility_range_end = portee()
	_ombre.visibility_range_end = portee()
	var u := get_parent() as UnitePolice
	if u:
		u.accorder_portee()


## Avance de `pas` mètres, roues braquées de `braquage` (rad, vers la gauche) ; feux selon la nuit et le frein.
func animer(pas: float, braquage: float, nuit: bool, freine: bool) -> void:
	var e := Vector2(1 if nuit else 0, 1 if freine else 0)
	if e != _etat:
		_etat = e
		_mat_feux.emission_energy_multiplier = 3.5 if freine else (1.0 if nuit else 0.15)
		_mat_phares.emission_energy_multiplier = 4.0 if nuit else 0.06
	if absf(pas) < 0.0005 and absf(braquage - _braquage) < 0.004:
		return
	_angle = fmod(_angle + pas / _rayon, TAU)
	_braquage = braquage
	_tourner_roues()


func _tourner_roues() -> void:
	for k in _roues.size():
		var avant := k % 2 == 0
		for i in 2:
			var b := Basis(Vector3.UP, _braquage if avant else 0.0) * Basis(Vector3.RIGHT, _angle)
			if i == 1:
				b = b * Basis(Vector3.UP, PI)      # la face de la jante regarde vers l'extérieur
			_roues[k].set_instance_transform(i, Transform3D(b, _moyeux[i + (0 if avant else 2)]))
