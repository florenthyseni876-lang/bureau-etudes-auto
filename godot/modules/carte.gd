extends ModuleDomaine
## Module « carte » (lot 7) : mini-carte, grande carte (M), repère d'objectif et itinéraire. Logique : scripts/carte/.


func brancher() -> void:
	priorite = 80
	name = "ModuleCarte"
	# action « carte » : en attendant qu'elle soit dans Reglages.ACTIONS (noyau), la lettre M (touche logique : M sur
	# AZERTY comme sur QWERTY, comme la version web)
	if not InputMap.has_action("carte"):
		InputMap.add_action("carte")
		var ev := InputEventKey.new()
		ev.keycode = KEY_M
		InputMap.action_add_event("carte", ev)
	var c := Carte.new()
	c.name = "Carte"
	c.jeu = jeu
	add_child(c)
	Sauvegarde.enregistrer_section("carte", c.ecrire, c.lire)
	# la fiche de travail de l'atelier (en haut à droite) passe sous la mini-carte et le guidage
	if jeu.hud and jeu.hud.get("panneau_fiche"):
		jeu.hud.panneau_fiche.offset_top = 16.0 + Carte.TAILLE_MINI + 52.0
