extends PlansCaptures
## Vues du diagnostic des pannes (lot 4c) : essai sur route au volant de la voiture du client, bilan de l'essai,
## habitacle avec les codes de la valise et les indices relevés.


func plans() -> Dictionary:
	return {
		"pannes_essai_route": [10.0 * 60, _plan_essai],
		"pannes_essai_termine": [10.0 * 60, _plan_essai_termine],
		"pannes_diagnostic": [11.0 * 60, _plan_diagnostic],
		"pannes_fiche_recherche": [11.0 * 60, _plan_fiche.bind(false)],
		"pannes_fiche_trouvee": [11.0 * 60, _plan_fiche.bind(true)],
	}


## Une Montbel 28 dont les freins frottent, sortie du garage pour l'essai : on freine, l'indice s'affiche.
func _plan_essai() -> void:
	var a := jeu.atelier
	Interface.fermer_tout()
	a.stats.rendues = 5
	var o := a.faire_venir_client(true, {"symp": "frott", "mdl": "p208", "rend": false})
	await _attendre(2)
	a.accepter(o)
	for id: String in o.parts:
		if id != "plaq_av" and not o.parts[id].has("na"):
			o.parts[id].u = 20
	var v := a.voiture_de(o)
	var g := jeu.garage
	v.placer(g.depart_client, g.cap_depart_client)
	await _attendre(3)
	jeu.monter(v)
	await _attendre(3)
	v.commande_externe = {"gaz": 1.0, "volant": 0.0}
	await get_tree().create_timer(3.5).timeout
	v.commande_externe = {"gaz": -1.0, "volant": 0.0}
	await get_tree().create_timer(1.2).timeout
	v.commande_externe = {}


## L'essai est fini (on descend) : ce qu'on a remarqué, situations pas encore essayées.
func _plan_essai_termine() -> void:
	var a := jeu.atelier
	if a.essai.ess.is_empty():
		await _plan_essai()
		await _attendre(30)
	jeu.descendre()


## Habitacle d'une Rivancel Thalie dont le voyant de charge s'allume : valise lue, alternateur inspecté.
func _plan_diagnostic() -> void:
	var a := jeu.atelier
	Interface.fermer_tout()
	a.stats.rendues = 5
	a.xp["electricite"] = 260.0
	a.inventaire.outils["valise"] = 1
	var o := a.faire_venir_client(true, {"symp": "voyant", "mdl": "clio4", "rend": false})
	await _attendre(2)
	a.accepter(o)
	o.st.capot = 1
	a.lire_valise(o)
	a.inspecter(o, "alternateur")
	a.inspecter(o, "batterie")
	o.clues = ["Au ralenti : le voyant de charge reste allumé et le moteur s'essouffle."]
	await _a_pied()
	var v := a.voiture_de(o)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 2.0, 0.0)
	jeu.pieton.regarder(v.global_position + Vector3(0, 1.0, 0))
	await _attendre(3)
	PanneauxAtelier.point(a, o, "cabine")


## La fiche de travail à droite de l'écran, sans fenêtre : panne pas encore trouvée, puis alternateur en cause.
func _plan_fiche(trouvee: bool) -> void:
	await _plan_diagnostic()
	Interface.fermer_tout()
	var a := jeu.atelier
	var o := a.ordre_courant()
	if not trouvee:
		o.insp.erase("alternateur")
	await _attendre(20)
