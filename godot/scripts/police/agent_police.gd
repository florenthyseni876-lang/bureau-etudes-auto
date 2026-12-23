class_name AgentPolice
extends Personnage
## Le policier qui va à la portière : un personnage en tenue bleu marine, casquette, « POLICE » dans le dos.

var _sol: Ville


func _init() -> void:
	name = "Policier"
	allure = 0.0
	var ap := ApparencePersonnage.de("policier", false)
	ap.merge({"shirt": 0x1b2a4a, "pants": 0x161c2c, "casque": 0x14203a, "hs": 0, "h": 1.8}, true)
	habiller(ap, "police")
	var fixe := BoneAttachment3D.new()
	_os.add_child(fixe)
	fixe.bone_name = "thorax"
	var dos := Label3D.new()
	dos.text = "POLICE"
	dos.font_size = 48
	dos.pixel_size = 0.0014
	dos.outline_size = 0
	dos.position = Vector3(0, 0.05, -0.125)
	dos.rotation.y = PI
	dos.double_sided = false
	dos.modulate = Color(0.75, 0.78, 0.8)       # réfléchissant : lisible la nuit
	fixe.add_child(dos)


func placer(p: Vector2, ry: float, ville: Ville) -> void:
	_sol = ville
	position = Vector3(p.x, ville.hauteur_sol(p.x, p.y), p.y)
	rotation.y = ry


## Avance vers `but` ; vrai quand il y est (à `pres` mètres).
func marcher(but: Vector2, vitesse: float, dt: float, pres := 0.4) -> bool:
	var ici := Vector2(position.x, position.z)
	var d := but - ici
	pose = "idle"
	if d.length() < pres:
		allure = 0.0
		return true
	ici += d.normalized() * minf(vitesse * dt, d.length())
	position = Vector3(ici.x, _sol.hauteur_sol(ici.x, ici.y), ici.y)
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.y), minf(1.0, dt * 9.0))
	allure = vitesse
	return false


func parler(vers: Vector2) -> void:
	allure = 0.0
	pose = "discute"
	rotation.y = atan2(vers.x - position.x, vers.y - position.z)
