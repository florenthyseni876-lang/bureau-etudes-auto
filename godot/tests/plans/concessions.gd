extends PlansCaptures
## Captures des concessions : voitures neuves exposées, vendeur, occasions, carte.

func plans() -> Dictionary:
	return {
		"concession_exposition": [11.0 * 60, _plan_expo],
		"concession_vendeur": [11.0 * 60, _plan_vendeur],
		"concession_hall": [19.5 * 60, _plan_hall],
		"concession_hall_jour": [11.0 * 60, _plan_hall_dedans],
		"concession_carte": [11.0 * 60, _plan_carte],
	}


func _preparer() -> Concession:
	Interface.fermer_tout()
	if jeu.mode == "volant":
		jeu.descendre()
	var v := jeu.get_node("Vitrines") as Vitrines
	for i in 6000:
		if v.tout_pose():
			break
		await _attendre(1)
	return v.carriere._concession_monde("concess_rd") as Concession


func _regard(p: Vector3, vers: Vector3) -> void:
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	await _attendre(4)
	jeu.pieton.regarder(vers)
	await _attendre(40)


func _plan_expo() -> void:
	var cm := await _preparer()
	var p: Vector3 = cm.places_neuves.expo[1].pos
	await _regard(cm.to_global(p + Vector3(5.5, 0, -7.5)), cm.to_global(p + Vector3(0.5, 0.8, 0)))


func _plan_vendeur() -> void:
	var cm := await _preparer()
	var o := cm.to_local(cm.vendeur)
	await _regard(cm.to_global(o + Vector3(1.2, 0, -5.0)), cm.vendeur + Vector3(0, 1.3, 0))


func _plan_hall() -> void:
	var cm := await _preparer()
	var p: Vector3 = cm.places_neuves.hall[1].pos
	await _regard(cm.to_global(p + Vector3(3.0, 0, -11.0)), cm.to_global(p + Vector3(0, 1.0, 0)))


## Dans le hall, depuis l'entrée, vers le fond et le salon.
func _plan_hall_dedans() -> void:
	var cm := await _preparer()
	var p: Vector2 = cm.plan.porte
	await _regard(cm.to_global(Vector3(p.x + 1.4, 0, p.y + 1.2)), cm.to_global(Vector3(p.x - 4.0, 1.7, p.y + 11.0)))


func _plan_carte() -> void:
	await _preparer()
	Carte.instance.choisir_concession()
	await _attendre(6)
