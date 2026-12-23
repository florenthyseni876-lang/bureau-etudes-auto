extends ModuleDomaine
## Module « ma_voiture » (lot 10) : usure, niveaux, coffre et pannes de la voiture du joueur (scripts/ma_voiture/).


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
		if not Atelier.a_moi(o) and geste.is_valid():
			geste.call(o, k, id, minutes)
	a.levage_noir = func(o: Dictionary) -> String:
		if Atelier.a_moi(o):
			return m.raison_levage()
		return str(levage.call(o)) if levage.is_valid() else ""
	a.cartes_comptoir.append(func(p: Panneau, conteneur: Container, zone: String) -> void: PanneauxMaVoiture.carte_garage(m, p, conteneur, zone))
	Sauvegarde.enregistrer_section("ma_voiture", m.ecrire, m.lire)
