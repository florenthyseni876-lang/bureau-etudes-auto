extends PlansCaptures
## Vues du lot 15 : fenêtre « Jouer à deux », l'autre joueur à pied et au volant, sur la carte. L'autre joueur est imité ici :
## on donne à PresenceAmi les positions que le réseau apporterait.


func plans() -> Dictionary:
	return {"deux_menu": [15.0 * 60, _plan_menu], "deux_code": [15.0 * 60, _plan_code], "deux_ami": [15.0 * 60, _plan_ami],
		"deux_message": [15.0 * 60, _plan_message], "deux_voiture": [15.0 * 60, _plan_voiture]}


func _s() -> PartieADeux:
	return jeu.get_node("PartieADeux") as PartieADeux


func _plan_menu() -> void:
	PanneauxReseau.ouvrir(_s())
	await _attendre(8)


func _plan_code() -> void:
	_s().heberger("Léa")
	_s().code = "TKBR"
	PanneauxReseau.ouvrir(_s())
	await _attendre(8)


func _ami(champs: Dictionary) -> void:
	jeu.voiture.placer(Vector3(-52, 0, 1.9), PI * 0.5)
	jeu.descendre()
	jeu.pieton.placer(Vector3(-60, 0.12, 8.6), PI * 0.62)
	var p := PresenceAmi.new()
	p.jeu = jeu
	p.nom_ami = "Tom"
	jeu.add_child(p)
	p.choisir_voiture("clio4", "b02020")
	var e := {"vo": false, "oc": "", "x": -55.0, "y": 0.12, "z": 8.2, "c": -1.2, "vx": -46.0, "vz": 1.9, "vc": PI * 0.5, "vu": 0.0, "vb": 0.0, "vg": 0.0, "vr": 0.0, "vh": -1.0, "kl": false}
	e.merge(champs, true)
	for i in 24:
		e.t = i * 50
		if champs.is_empty():
			e.x = -54.0 - i * 0.05
		p.suivi.ajouter(e, i * 0.05)
		p.maintenant = i * 0.05
		await _attendre(1)


func _plan_ami() -> void:
	await _ami({})


func _plan_voiture() -> void:
	await _ami({"vo": true, "vx": -44.0, "vb": 0.4, "vr": 900.0})


func _plan_message() -> void:
	_s().ami = "Tom"
	PanneauxReseau.ecrire(_s())
	Interface.notifier("Tom : J'arrive !", "bien")
	await _attendre(8)
