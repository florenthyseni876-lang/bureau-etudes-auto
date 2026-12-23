extends ModuleDomaine
## Module « outillage » : la servante à outils et les mains visibles à la première personne (scripts/atelier/outillage.gd).


func _init() -> void:
	priorite = 82   # après les gestes de tuning (80)


func brancher() -> void:
	name = "ModuleOutillage"
	var o := Outillage.new()
	o.jeu = jeu
	jeu.add_child(o)
	Sauvegarde.enregistrer_section("outillage", o.ecrire, o.lire)
	jeu.atelier.textes_fiche.append(o.texte_fiche)
