extends ModuleDomaine
## Module « gestes_tuning » : les étapes des commandes de tuning faites à la main (scripts/atelier/gestes/gestes_tuning.gd).


func _init() -> void:
	priorite = 80   # après la personnalisation (75)


func brancher() -> void:
	name = "ModuleGestesTuning"
	var g := GestesTuning.new()
	g.name = "GestesTuning"
	g.jeu = jeu
	jeu.add_child(g)
	jeu.atelier.textes_fiche.append(g.texte_fiche)
