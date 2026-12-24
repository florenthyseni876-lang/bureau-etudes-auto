class_name PanneauxPeinture
extends RefCounted
## Une voiture qu'on peint panneau par panneau : la nouvelle peinture est posée sur toute la caisse (matières propres à cette
## voiture), et chaque panneau en montre plus ou moins (peinture.gdshader, `par_panneau`).
## Panneaux, dans l'ordre de GestesTuning._panneaux : capot, côté gauche, arrière, côté droit, pavillon, avant.

const NB := 6

var _c: Carrosserie
var _matieres: Array[ShaderMaterial] = []      ## caisse, capot
var _avant := PackedColorArray()
var _vernis := PackedFloat32Array()


func _init(c: Carrosserie) -> void:
	_c = c
	_avant.resize(NB)
	_vernis.resize(NB)


## Prend la nouvelle peinture [caisse, capot] ; les panneaux restent à régler (`tout`, `passer`).
func commencer(nouvelle: Array[ShaderMaterial]) -> void:
	var S: FormeCaisse = _c.modele.S
	var centre := (_c.suspendu.get_node("Modele") as Node3D).position.z
	_matieres = []
	for m in nouvelle:
		var d := m.duplicate() as ShaderMaterial
		d.set_shader_parameter("par_panneau", true)
		d.set_shader_parameter("panneaux_bouts", Vector2(_c.ancre("hubFL").z - centre + 0.36, _c.ancre("hubRL").z - centre - 0.36))
		d.set_shader_parameter("panneaux_toit", Vector4(S.zc + 0.01, S.zrb - 0.005, S.ybw_z(S.zS) + 0.004, S.ybw_z(S.zE) + 0.004))
		_matieres.append(d)
	_matieres[1].set_shader_parameter("panneau_seul", 0)
	_c.regler_peintures(_matieres[0], _matieres[1])


## Un panneau : teinte d'avant, part de la nouvelle peinture (0 à 1), brillant (0 à 1).
func passer(j: int, teinte: Color, part: float, vernis: float) -> void:
	_avant[j] = Color(teinte, part)
	_vernis[j] = vernis
	for m in _matieres:
		m.set_shader_parameter("panneaux_avant", _avant.duplicate())
		m.set_shader_parameter("panneaux_vernis", _vernis.duplicate())


func tout(teinte: Color, part: float, vernis: float) -> void:
	for j in NB:
		passer(j, teinte, part, vernis)


## Part de la nouvelle peinture sur un panneau.
func part(j: int) -> float:
	return _avant[j].a
