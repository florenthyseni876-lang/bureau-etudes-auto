extends PlansCaptures
## Vues du lot « carte » : mini-carte et guidage en jeu, grande carte (ville entière, zoom sur le quartier), faisceau du
## repère dans la rue.


func plans() -> Dictionary:
	return {
		"carte_minicarte": [10.0 * 60, _plan_minicarte],
		"carte_grande": [10.0 * 60, _plan_grande],
		"carte_grande_zoom": [10.0 * 60, _plan_grande_zoom],
		"carte_monde": [11.0 * 60, _plan_monde],
		"carte_pins": [11.0 * 60, _plan_pins],
		"carte_mini_autoroute": [11.0 * 60, _plan_mini_autoroute],
		"carte_faisceau": [18.5 * 60, _plan_faisceau],
	}


func _carte() -> Carte:
	return Carte.instance


## Au volant sur la Rue Principale, repère sur Maison Aurèle : mini-carte, itinéraire, guidage.
func _plan_minicarte() -> void:
	Interface.fermer_tout()
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("poursuite")
	_carte().definir_repere("garage3")
	await _attendre(10)


func _plan_grande() -> void:
	Interface.fermer_tout()
	_carte().definir_repere("garage3")
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	_carte().ouvrir_grande_carte()
	await _attendre(3)
	var g := _carte().grande
	g.centre = Vector2(0, 0)
	g.echelle = Carte.vue_ville(g.size)


func _plan_grande_zoom() -> void:
	Interface.fermer_tout()
	_carte().definir_repere("garage3")
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	_carte().ouvrir_grande_carte()
	await _attendre(3)
	var g := _carte().grande
	g.centre = Vector2(-20, -5)
	g.echelle = g.size.x / 260.0


## Le faisceau jaune du repère (Maison Aurèle) vu de la rue, au crépuscule.
func _plan_faisceau() -> void:
	Interface.fermer_tout()
	_carte().definir_repere("garage3")
	jeu.voiture.placer(Vector3(-10.0, 0, Ville.VOIE), PI * 0.5)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("libre")
	jeu.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	jeu.camera.global_position = Vector3(-22.0, 3.0, 4.0)
	jeu.camera.look_at(Vector3(40.0, 8.0, -10.0))
	jeu.camera.fov = 70.0


## Le monde entier : régions, autoroute, nationales, itinéraire de la ville au Garage des Pins.
func _plan_monde() -> void:
	Interface.fermer_tout()
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	await _attendre(10)
	_carte().definir_repere("garage8")
	_carte().ouvrir_grande_carte()
	await _attendre(3)
	var g := _carte().grande
	g.centre = Regions.MONDE.get_center()
	g.echelle = Carte.vue_monde(g.size)


func _plan_pins() -> void:
	Interface.fermer_tout()
	_carte().definir_repere("garage8")
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	_carte().ouvrir_grande_carte()
	await _attendre(3)
	var g := _carte().grande
	g.centre = Vector2(0, 1400)
	g.echelle = g.size.y / 480.0


## Au volant à l'entrée de l'échangeur Centre : mini-carte et guidage vers Les Pins.
func _plan_mini_autoroute() -> void:
	Interface.fermer_tout()
	await Regions.instance.preparer_autour(0.0, 390.0, true)
	jeu.voiture.placer(Vector3(-1.7, 0, 380.0), 0.0)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.camera.changer_mode("poursuite")
	_carte().definir_repere("garage8")
	await _attendre(10)
