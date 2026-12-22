extends ModuleDomaine
## Module « circulation » (lot 6) : voitures de la ville et piétons (Circulation), feux tricolores animés.

var circulation: Circulation


func _init() -> void:
	priorite = 60


func brancher() -> void:
	name = "ModuleCirculation"
	circulation = Circulation.new()
	circulation.jeu = jeu
	jeu.add_child(circulation)
	circulation.regler_qualite(Reglages.qualite)
	Reglages.change.connect(_sur_reglages)


func _sur_reglages() -> void:
	circulation.regler_qualite(Reglages.qualite)


func _process(_delta: float) -> void:
	circulation.regler_nuit(Partie.nuit)
	if jeu.ville and jeu.ville.mobilier:
		jeu.ville.mobilier.regler_feux(circulation.feux.etats)
