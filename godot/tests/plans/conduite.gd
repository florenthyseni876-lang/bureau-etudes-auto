extends PlansCaptures
## Vues de conduite (poursuite, intérieur, guidage sur le pont).


func plans() -> Dictionary:
	return {
		"voiture_poursuite": [15.0 * 60, _plan_poursuite],
		"voiture_interieur": [11.0 * 60, _plan_interieur],
		"guidage_pont": [10.0 * 60, _plan_guidage],
	}


func _plan_poursuite() -> void:
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("poursuite")
	# quelques secondes de conduite pour que la caméra soit en place derrière la voiture lancée
	jeu.voiture.commande_externe = {"gaz": 0.35, "volant": 0.0}
	await _attendre(16)
	jeu.voiture.commande_externe = {}


func _plan_interieur() -> void:
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("interieur")


## Au volant, en entrant au garage : l'aide au placement sur le pont s'affiche.
func _plan_guidage() -> void:
	jeu.garage.pont.regler_hauteur(0.0, null)
	jeu.voiture.placer(Vector3(28.6, 0, -23.0), PI)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("poursuite")
