extends PlansCaptures
## Vues du lot 14 : menu principal, succès, crédits.


func plans() -> Dictionary:
	return {"menu_principal": [17.0 * 60, _plan_menu], "menu_succes": [15.0 * 60, _plan_succes], "menu_credits": [15.0 * 60, _plan_credits],
		"menu_pause": [15.0 * 60, _plan_pause], "signaler_probleme": [15.0 * 60, _plan_signaler], "essai_fluidite": [15.0 * 60, _plan_fluidite]}


func _plan_menu() -> void:
	var vrai := Sauvegarde.fichier
	Sauvegarde.fichier = "user://capture_menu.json"
	Partie.argent = 1840.0
	Sauvegarde.ecrire_fichier(Sauvegarde.fichier, JSON.stringify(Sauvegarde.vers_dictionnaire()))
	Interface._notifications.visible = false
	MenuPrincipal.ouvrir(jeu)
	Sauvegarde.effacer()
	Sauvegarde.fichier = vrai
	await _attendre(12)


func _plan_succes() -> void:
	var s := jeu.get_node("Succes") as Succes
	s._etat = {"PREMIERE_VOITURE": {"acquis": "2026-12-22", "valeur": 0}, "CAP": {"acquis": "2026-12-22", "valeur": 0},
		"VOITURES_25": {"acquis": "", "valeur": 11}}
	Interface.ouvrir(PanneauxPlateforme.succes(jeu))
	await _attendre(8)


func _plan_credits() -> void:
	Interface.ouvrir(PanneauxPlateforme.credits())
	await _attendre(8)


## Menu Échap : tous les boutons tiennent dans l'écran.
func _plan_pause() -> void:
	await _attendre(10)
	jeu.menu.ouvrir()


func _plan_signaler() -> void:
	Interface.ouvrir(Signalement.panneau())
	await _attendre(8)


## Résultat de l'essai de fluidité, avec des mesures inventées.
func _plan_fluidite() -> void:
	var e := EssaiFluidite.new()
	for nom: String in ["Centre-ville", "Concession", "Grande usine", "Route des Pins"]:
		var images := PackedFloat32Array()
		for k in 300:
			images.append(8.3 + (9.0 if k % 90 == 0 else 0.0))
		e.etapes.append({"nom": nom, "images": images})
	EssaiFluidite.montrer(e.resume(), func() -> void: pass)
	e.free()
	await _attendre(8)
