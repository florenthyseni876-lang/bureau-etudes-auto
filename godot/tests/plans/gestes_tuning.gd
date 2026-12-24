extends PlansCaptures
## Captures des gestes de tuning : roues, suspension, échappement, turbo, peinture en cabine.


func plans() -> Dictionary:
	return {
		"gestes_tuning_suspension": [11.0 * 60, _plan_suspension],
		"gestes_tuning_echappement": [11.0 * 60, _plan_echappement],
		"gestes_tuning_turbo": [11.0 * 60, _plan_turbo],
		"gestes_tuning_peinture": [11.0 * 60, _plan_peinture],
		"gestes_tuning_peinture2": [11.0 * 60, _plan_peinture2],
		"gestes_tuning_dessous": [11.0 * 60, _plan_dessous],
		"gestes_tuning_manette": [11.0 * 60, _plan_manette],
		"gestes_tuning_jantes": [11.0 * 60, _plan_jantes],
	}


## Commande au poste, `faites` étapes déjà finies puis `gestes` gestes de la suivante ; le joueur regarde le point suivant.
func _poser(emploi: String, zone: String, elements: Array, faites: int, gestes: int, vue: bool, recul := 1.9, cote := Vector3(1, 0, 0.3)) -> Dictionary:
	Input.action_release("interagir")
	Interface.fermer_tout()
	var t := Tuning.de(jeu)
	t.clients.hasard = false
	jeu.atelier.arrivees_automatiques = false
	t.lire({})
	jeu.atelier.xp = {"preparation": 900.0, "moteur": 900.0, "liaison": 900.0, "entretien": 900.0}
	jeu.atelier.reputation = 60.0
	Partie.argent = 60000.0
	t.carriere.embaucher(emploi)
	if jeu.mode == "volant":
		jeu.descendre()
	await _attendre(2)
	var c := t.clients
	var o := c.creer({"zone": zone, "tpl": "nacre" if emploi == "style" else "stage1x", "model": "golfgti", "color": 0xe8e8e8, "instantane": true})
	o.items = elements
	c.accepter(o)
	for s: Dictionary in o.steps:
		if s.has("piece"):
			jeu.atelier.stock.ajouter(zone, Catalogues.TUNE + str(s.piece))
	for i in faites:
		c.etape(o, i)
	var v := c.voiture_de(o)
	var b := v.global_transform.basis
	jeu.pieton.placer(v.global_position + (b.x * cote.x + b.z * cote.z) * recul, 0.0)
	await _attendre(4)
	for k in gestes:
		var l := _points()
		var w: Dictionary = GestesTuning.de(jeu).travaux[o.id]
		w.haut = w.cible
		w.capot = w.capot_cible
		jeu.interactions.agir(l[0])
		await _attendre(1)
	var w: Dictionary = GestesTuning.de(jeu).travaux[o.id]
	w.haut = w.cible
	w.capot = w.capot_cible
	await _attendre(2)
	var p := _points()
	if vue:
		VueAtelier.entrer(jeu, p[0])
	else:
		jeu.pieton.regarder(p[0].position())
	await _attendre(14)
	return o


func _points() -> Array[Interactif]:
	return jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with(GestesTuning.PREFIXE) and i.est_visible())


func _plan_suspension() -> void:
	await _poser("prepa", "tune1", [{"k": "part", "id": "sus2"}], 1, 4, true)


func _plan_echappement() -> void:
	await _poser("prepa", "tune1", [{"k": "part", "id": "exh2"}], 1, 1, true, 3.0, Vector3(0.2, 0, -1))


func _plan_turbo() -> void:
	await _poser("prepa", "tune1", [{"k": "part", "id": "trbh"}], 1, 1, true, 2.7, Vector3(0.3, 0, 1))


func _plan_peinture() -> void:
	await _poser("style", "tune2", [{"k": "paint", "f": "nacre", "c": 2046602, "c2": null}], 1, 7, false, 2.3, Vector3(1, 0, 0.45))
	_points()[0].maintien = 600.0
	Input.action_press("interagir")          # relâché au plan suivant : on voit le jet du pistolet
	await _attendre(12)


func _plan_jantes() -> void:
	await _poser("prepa", "tune1", [{"k": "wheels", "m": "multi10", "i": 18, "c": 12896462}], 1, 4, false, 2.6, Vector3(1, 0, 1.0))


## Première couche : trois panneaux peints, les autres encore à l'apprêt.
func _plan_peinture2() -> void:
	await _poser("style", "tune2", [{"k": "paint", "f": "nacre", "c": 2046602, "c2": null}], 1, 2, false, 2.6, Vector3(0.7, 0, 0.95))
	jeu.pieton.regarder(Tuning.de(jeu).clients.voiture_de(Tuning.de(jeu).clients.commandes[0]).to_global(Vector3(0.35, 0.75, 0.9)))
	await _attendre(10)


## Suspension et silencieux d'origine déposés : le châssis nu.
func _plan_dessous() -> void:
	await _poser("prepa", "tune1", [{"k": "part", "id": "exh2"}], 1, 0, true, 3.0, Vector3(0.2, 0, -1))


## Vue rapprochée à la manette : curseur sur la deuxième pièce, aide des boutons en bas.
func _plan_manette() -> void:
	Reglages.manette_active = true
	await _poser("prepa", "tune1", [{"k": "part", "id": "trbh"}], 1, 1, true, 2.7, Vector3(0.3, 0, 1))
	var vue := Interface.panneau_actif() as VueAtelier
	await _attendre(12)
	vue.piece_suivante(1)
	await _attendre(12)
	Reglages.manette_active = false
