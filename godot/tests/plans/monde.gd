extends PlansCaptures
## Vues de la ville (rue de jour et de nuit, garage vu de la rue).


func plans() -> Dictionary:
	return {
		"rue_jour": [10.5 * 60, _plan_rue],
		"rue_nuit": [22.5 * 60, _plan_rue],
		"garage_exterieur": [9.5 * 60, _plan_garage_exterieur],
	}


## Rue principale, vue haute depuis le carrefour vers le garage, voiture du joueur au premier plan.
func _plan_rue() -> void:
	jeu.voiture.placer(Vector3(14.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(2.0, 4.2, 9.5)
	jeu.camera.look_at(Vector3(30.0, 2.0, -6.0))
	jeu.camera.fov = 70.0


func _plan_garage_exterieur() -> void:
	jeu.voiture.placer(Vector3(31.0, 0, -11.0), PI * 0.2)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(18.0, 2.4, 6.5)
	jeu.camera.look_at(Vector3(33.0, 2.6, -16.0))
	jeu.camera.fov = 65.0


## À pied dans le garage : la voiture du joueur sur le pont (en bas), établi, étagère.
