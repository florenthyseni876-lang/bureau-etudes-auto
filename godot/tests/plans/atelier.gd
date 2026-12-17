extends PlansCaptures
## Vues de l'atelier et de la vidange.


func plans() -> Dictionary:
	return {
		"garage_interieur": [10.0 * 60, _plan_garage_interieur],
		"pont_leve": [10.0 * 60, _plan_pont_leve],
		"comptoir": [16.0 * 60, _plan_comptoir],
		"client_comptoir": [9.0 * 60, _plan_client_comptoir],
		"vidange_pont": [10.5 * 60, _plan_vidange],
		"remplissage": [11.0 * 60, _plan_remplissage],
		"facture": [11.5 * 60, _plan_facture],
	}


## À pied dans le garage : la voiture du joueur sur le pont (en bas), établi, étagère.
func _plan_garage_interieur() -> void:
	jeu.garage.pont.regler_hauteur(0.0, null)
	jeu.voiture.placer(Garage.CENTRE_PONT, PI)
	await _attendre(2)
	jeu.descendre()
	jeu.pieton.placer(Vector3(34.5, 0, -18.0), PI)
	jeu.pieton.regarder(Vector3(27.0, 1.2, -28.0))


## Pont levé, voiture en l'air, le joueur à côté de la colonne, regard vers le dessous de caisse.


## Pont levé, voiture en l'air, le joueur à côté de la colonne, regard vers le dessous de caisse.
func _plan_pont_leve() -> void:
	jeu.voiture.placer(Garage.CENTRE_PONT, PI)
	await _attendre(2)
	jeu.descendre()
	jeu.garage.pont.regler_hauteur(PontElevateur.HAUT, jeu.voiture)
	jeu.pieton.placer(Vector3(31.3, 0, -24.3), PI)
	jeu.pieton.regarder(jeu.garage.pont.commande.global_position)


## Le comptoir d'accueil, vu de l'atelier.


## Le comptoir d'accueil, vu de l'atelier.
func _plan_comptoir() -> void:
	jeu.voiture.placer(Vector3(28.2, 0, -12.0), PI)
	await _attendre(2)
	jeu.descendre()
	jeu.pieton.placer(Vector3(37.0, 0, -24.5), PI)
	jeu.pieton.regarder(Vector3(40.2, 1.05, -20.8))


## Au volant, en entrant au garage : l'aide au placement sur le pont s'affiche.


## Le client attend au comptoir ; le joueur le vise : « E Accueillir… ».
func _plan_client_comptoir() -> void:
	jeu.atelier.faire_venir_client(true)
	await _attendre(2)
	jeu.atelier.client.global_position = jeu.garage.place_client
	jeu.atelier.client.chemin.clear()
	jeu.voiture.placer(Vector3(10.0, 0, Ville.VOIE), PI * 0.5)
	await _a_pied()
	jeu.pieton.placer(Vector3(40.0, 0, -23.0), 0.0)
	jeu.pieton.regarder(jeu.garage.comptoir.global_position)


## Pont levé, bac sous le carter, bouchon dévissé : l'huile coule ; le joueur vise le filtre.


## Pont levé, bac sous le carter, bouchon dévissé : l'huile coule ; le joueur vise le filtre.
func _plan_vidange() -> void:
	var a := jeu.atelier
	if a.voiture_client == null:
		a.faire_venir_client(true)
		await _attendre(2)
	a.accepter()
	a.client.global_position = Vector3(38.5, 0, -17.2)
	a.client.chemin.clear()
	a.voiture_client.placer(Garage.CENTRE_PONT, PI)
	await _attendre(2)
	jeu.garage.pont.regler_hauteur(PontElevateur.HAUT, a.voiture_client)
	a.e.fournitures = true
	a.e.bac = "pose"
	a.e.bouchon = "retire"
	a.e.coule = true
	a.e.vidange = 0.25
	await _a_pied()
	await _attendre(4)   # la voiture monte avec le pont avant qu'on la vise
	var pv: Node3D = a._points["vidange"]
	jeu.pieton.placer(Vector3(pv.global_position.x + 0.6, 0, pv.global_position.z + 2.6), 0.0)
	await _attendre(2)
	jeu.pieton.regarder(Vector3(pv.global_position.x, 1.05, pv.global_position.z))


## Capot ouvert, on verse l'huile : la jauge de remplissage monte.


## Capot ouvert, on verse l'huile : la jauge de remplissage monte.
func _plan_remplissage() -> void:
	var a := jeu.atelier
	jeu.garage.pont.regler_hauteur(0.0, null)
	a.e.merge({"bac": "range", "bac_vide": true, "bouchon": "serre", "coule": false, "vidange": 1.0, "filtre": "neuf", "capot": true, "remplissage_ouvert": true, "verse": 2.6}, true)
	await _attendre(12)
	var pr: Node3D = a._points["remplissage"]
	jeu.pieton.placer(Vector3(pr.global_position.x + 0.3, 0, pr.global_position.z - 1.55), 0.0)
	await _attendre(2)
	jeu.pieton.regarder(pr.global_position)
	await _attendre(3)
	Input.action_press("interagir")
	await _attendre(3)


## Voiture rendue : la facture et la part du joueur.


## Voiture rendue : la facture et la part du joueur.
func _plan_facture() -> void:
	Input.action_release("interagir")
	var a := jeu.atelier
	if a.voiture_client == null:   # capture seule : on prépare un client et son travail
		a.faire_venir_client(true)
		await _attendre(2)
		a.accepter()
	a.e.merge({"verse": 4.0, "rempli": true, "trop": false, "remplissage_ouvert": false, "capot": false, "jauge": true}, true)
	a.voiture_client.placer(Vector3(31.5, 0, -12.6), PI)
	jeu.pieton.placer(Vector3(40.0, 0, -23.0), 0.0)
	jeu.pieton.regarder(jeu.garage.comptoir.global_position)
	await _attendre(3)
	a.rendre()


## Menu Échap ouvert sur les réglages.
