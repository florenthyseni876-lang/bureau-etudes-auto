extends ModuleDomaine
## Module « reseau » (lot 15) : jouer à deux (PartieADeux). Dort tant qu'on joue seul.

var partie: PartieADeux


func _init() -> void:
	priorite = 96


func brancher() -> void:
	name = "ModuleReseau"
	partie = PartieADeux.new()
	partie.jeu = jeu
	jeu.add_child(partie)
	Sauvegarde.enregistrer_section("reseau", partie.paies.ecrire, partie.paies.lire)
