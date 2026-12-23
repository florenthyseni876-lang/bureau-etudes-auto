extends ModuleDomaine
## Module « ma_voiture » (lot 10) : usure, niveaux, coffre et pannes de la voiture du joueur, dépannage des automobilistes (scripts/ma_voiture/).


func _init() -> void:
	priorite = 76   # après la carrière (60), qui dit quelle voiture est celle du joueur


func brancher() -> void:
	name = "ModuleMaVoiture"
	var m := MaVoiture.new()
	m.name = "MaVoiture"
	m.jeu = jeu
	m.carriere = jeu.get_meta("carriere")
	jeu.add_child(m)
	# travaux sur sa propre voiture : ni voisine, ni chandelles de la cour (js/43), mais le cric du coffre
	var a := jeu.atelier
	a.fin_moi = m.terminer
	var geste := a.geste_noir
	var levage := a.levage_noir
	a.geste_noir = func(o: Dictionary, k: String, id: String, minutes: float) -> void:
		if not Atelier.sur_route(o):
			if geste.is_valid():
				geste.call(o, k, id, minutes)
		elif k in ["roues", "lever", "baisser"] or (id != "" and Catalogues.piece(id).zone in ["dessous", "roue"]):
			a.avancer_minutes(roundf(minutes * 0.4))     # couché sous la voiture, on va moins vite (js/63 geste)
	var d := Depannage.new()
	d.name = "Depannage"
	d.jeu = jeu
	d.ma = m
	jeu.add_child(d)
	Sauvegarde.enregistrer_section("depannage", d.ecrire, d.lire)
	a.levage_noir = func(o: Dictionary) -> String:
		if Atelier.a_moi(o):
			return m.raison_levage()
		if Atelier.sur_route(o):
			return d.raison_levage()
		return str(levage.call(o)) if levage.is_valid() else ""
	a.aide_roues = m.facteur_roues
	a.cartes_comptoir.append(func(p: Panneau, conteneur: Container, zone: String) -> void: PanneauxMaVoiture.carte_garage(m, p, conteneur, zone))
	Sauvegarde.enregistrer_section("ma_voiture", m.ecrire, m.lire)
