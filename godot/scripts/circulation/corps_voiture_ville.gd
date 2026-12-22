class_name CorpsVoitureVille
extends AnimatableBody3D
## Corps solide d'une voiture de la circulation : bloque la voiture du joueur et le piéton (couche des voitures).
## Un choc de la voiture du joueur est rendu à la circulation (Circulation.choc_joueur) : impulsion entre les deux masses.

var circulation: Circulation
var indice := 0


func _init() -> void:
	sync_to_physics = false
	collision_layer = 0
	collision_mask = 0
	var f := CollisionShape3D.new()
	f.shape = BoxShape3D.new()
	add_child(f)


## Appelé par Voiture quand elle heurte ce corps ; renvoie la vitesse du choc (m/s).
func choc_voiture(p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3) -> float:
	return circulation.choc_joueur(indice, p, n, contact, centre)
