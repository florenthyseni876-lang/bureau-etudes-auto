extends ModuleDomaine
## Module « carte » (lot 7) : mini-carte, grande carte (M), repère d'objectif et itinéraire. Logique : scripts/carte/.


func brancher() -> void:
	priorite = 80
	name = "ModuleCarte"
	# action « carte » (M, touche logique : M sur AZERTY comme sur QWERTY) : Reglages.ACTIONS (noyau)
	var c := Carte.new()
	c.name = "Carte"
	c.jeu = jeu
	add_child(c)
	Sauvegarde.enregistrer_section("carte", c.ecrire, c.lire)
	# la fiche d'objectifs du HUD est placée sous la mini-carte par le noyau (Hud.HAUT_FICHE)
