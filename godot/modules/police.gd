extends ModuleDomaine
## Module « police » (lot 12) : patrouilles en ville (Police). S'appuie sur la circulation (feux, obstacles).

var police: Police


func _init() -> void:
	priorite = 70


func brancher() -> void:
	name = "ModulePolice"
	police = Police.new()
	police.jeu = jeu
	police.circulation = jeu.get_node("Circulation") as Circulation
	jeu.add_child(police)
	Sauvegarde.enregistrer_section("police", police.dossier.ecrire, police.dossier.lire)
