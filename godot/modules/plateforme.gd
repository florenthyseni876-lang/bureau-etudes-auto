extends ModuleDomaine
## Module « plateforme » (lot 14) : succès (Succes) et boutique (Plateforme, neutre tant qu'il n'y a pas de version Steam).

var succes: Succes


func _init() -> void:
	priorite = 95


func brancher() -> void:
	name = "ModulePlateforme"
	succes = Succes.new()
	succes.jeu = jeu
	if not jeu.reprendre_sauvegarde:
		succes.fichier = "user://succes_essai.json"      # tests et captures : jamais les vrais succès du joueur
	jeu.add_child(succes)
	(func() -> void:                                     # le module « réseau » se branche juste après celui-ci
		var duo := jeu.get_node_or_null("PartieADeux") as PartieADeux
		if duo:
			duo.change.connect(func() -> void:
				if duo.ami != "":
					Reglages.retenir_prenoms([duo.prenom, duo.ami]))).call_deferred()
