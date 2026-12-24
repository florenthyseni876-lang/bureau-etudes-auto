extends PlansCaptures
## Vues de conduite (poursuite, intérieur, guidage sur le pont).


func plans() -> Dictionary:
	return {
		"voiture_poursuite": [15.0 * 60, _plan_poursuite],
		"voiture_interieur": [11.0 * 60, _plan_interieur],
		"guidage_pont": [10.0 * 60, _plan_guidage],
		"conduite_modeles": [11.0 * 60, _plan_modeles],
		"conduite_manuelle": [11.0 * 60, _plan_manuelle],
		"conduite_capot": [11.0 * 60, _plan_capot],
		"conduite_vitesse": [11.0 * 60, _plan_vitesse],
	}


## Vue capot (C), en roulant sur l'avenue.
func _plan_capot() -> void:
	var v := jeu.voiture
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("capot")
	v.commande_externe = {"gaz": 0.5, "volant": 0.0}
	while v.vitesse_kmh() < 40.0:
		await _attendre(1)


## Poursuite à 200 km/h : champ élargi, caméra basse, lignes de vitesse et vignettage.
func _plan_vitesse() -> void:
	var v := jeu.voiture
	jeu.camera.changer_mode("poursuite")
	for i in 40:
		v.physique.placer(-160.0 + i * 0.6, Ville.VOIE, PI * 0.5)
		v.physique.u = 200.0 / 3.6
		await _attendre(1)


## Trois modèles du catalogue (gabarits de la fiche : Ciclone, Wallaby, Piccola) devant la compacte.
func _plan_modeles() -> void:
	var z := Ville.VOIE - 5.4
	for id: String in ["huracan", "kangoo2", "fiat500"]:
		var pos := Vector3(-18.0, 0, z)
		var v: Voiture = jeu.ajouter_voiture(Color(0.75, 0.75, 0.72), pos, PI * 0.3)
		v.changer_modele(id)
		v.placer(pos, PI * 0.3)
		z += 3.6
	jeu.voiture.placer(Vector3(-36.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("poursuite")
	await _attendre(2)


## Boîte manuelle : au volant, vue intérieure, compteur « M2 » pied au plancher.
func _plan_manuelle() -> void:
	var v := jeu.voiture
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	jeu.camera.changer_mode("interieur")
	v.commande_externe = {"gaz": 1.0, "volant": 0.0, "manuel": true}
	# le rendu logiciel est lent : on attend des vitesses, pas un nombre d'images
	while v.vitesse_kmh() < 42.0:
		await _attendre(1)
	v.physique.gmp.demander(1)
	while v.vitesse_kmh() < 58.0:
		await _attendre(1)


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
