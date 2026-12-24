extends ModuleDomaine
## Module « outillage » : la servante à outils, les mains visibles à la première personne et l'étape suivante (scripts/atelier/outillage.gd).


func _init() -> void:
	priorite = 82   # après les gestes de tuning (80)


func brancher() -> void:
	name = "ModuleOutillage"
	var o := Outillage.new()
	o.jeu = jeu
	jeu.add_child(o)
	Sauvegarde.enregistrer_section("outillage", o.ecrire, o.lire)
	jeu.atelier.textes_fiche.append(o.texte_fiche)
	var n := NomsPieces.new()
	n.name = "NomsPieces"
	n.jeu = jeu
	jeu.add_child(n)
	var e := EtapeSuivante.new()
	e.name = "EtapeSuivante"
	e.jeu = jeu
	e.outils = o
	jeu.add_child(e)
	jeu.atelier.textes_fiche.insert(0, e.texte_fiche)      # juste sous les étapes du travail, avant l'objectif
