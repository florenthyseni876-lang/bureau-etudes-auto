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
	Sauvegarde.enregistrer_section("ma_voiture", m.ecrire, m.lire)
