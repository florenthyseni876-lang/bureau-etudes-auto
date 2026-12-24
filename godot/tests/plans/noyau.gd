extends PlansCaptures
## Vues du noyau commun : menu, performances, panneaux (carnet).


func plans() -> Dictionary:
	return {
		"menu_reglages": [12.0 * 60, _plan_menu],
		"ultra_performances": [17.5 * 60, _plan_ultra],
		"qualite_0_basse": [17.0 * 60, _plan_qualite.bind(0)],
		"qualite_1_moyenne": [17.0 * 60, _plan_qualite.bind(1)],
		"qualite_2_haute": [17.0 * 60, _plan_qualite.bind(2)],
		"qualite_3_ultra": [17.0 * 60, _plan_qualite.bind(3)],
		"carnet_voitures": [16.0 * 60, _plan_carnet_voitures],
		"carnet_tarifs": [16.0 * 60, _plan_carnet_tarifs],
	}


## Menu Échap ouvert sur les réglages.
func _plan_menu() -> void:
	await _attendre(20)   # capture seule : le décor et l'interface se posent avant d'ouvrir le menu
	jeu.menu.ouvrir()
	jeu.menu._montrer_reglages(true)


## La même vue aux quatre niveaux : ce qui change doit se voir. Fin d'après-midi, une voiture tout près, la rue au loin.
func _plan_qualite(q: int) -> void:
	if jeu.menu.ouvert:
		jeu.menu.fermer()
	Interface.fermer_tout()
	Reglages.qualite = q
	Reglages.afficher_performances = false
	jeu.appliquer_qualite()
	jeu.voiture.placer(Vector3(-44.0, 0, -Ville.VOIE), -PI * 0.5)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(-38.5, 1.5, 1.6)
	jeu.camera.look_at(Vector3(-52.0, 0.8, -3.5))
	jeu.camera.fov = 62.0
	await _attendre(8)


## Qualité Ultra et compteur de performances (F3) dans la rue, en fin d'après-midi.


## Qualité Ultra et compteur de performances (F3) dans la rue, en fin d'après-midi.
func _plan_ultra() -> void:
	if jeu.menu.ouvert:
		jeu.menu.fermer()
	Reglages.qualite = 3
	Reglages.afficher_performances = true
	jeu.appliquer_qualite()
	jeu.voiture.placer(Vector3(14.0, 0, Ville.VOIE), PI * 0.5)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(2.0, 4.2, 9.5)
	jeu.camera.look_at(Vector3(30.0, 2.0, -6.0))
	jeu.camera.fov = 70.0


## Le carnet (panneau générique à onglets) : onglet Voitures, puis onglet Tarifs.
func _plan_carnet_voitures() -> void:
	if jeu.menu.ouvert:
		jeu.menu.fermer()
	Interface.fermer_tout()
	Reglages.qualite = 2
	Reglages.afficher_performances = false
	jeu.appliquer_qualite()
	var p := Carnet.ouvrir(jeu)
	p.montrer_onglet("Voitures")


func _plan_carnet_tarifs() -> void:
	var p := Interface.panneau_actif() as Panneau
	if p == null:
		p = Carnet.ouvrir(jeu)
	p.montrer_onglet("Tarifs")
