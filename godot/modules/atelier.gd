extends ModuleDomaine
## Module « atelier » (lot 4a) : installe l'atelier (clients, ordres de travail, gestes, facturation) dans la partie.
## `jeu.atelier` reste l'accès commun (tests, carnet, captures).


func _init() -> void:
	priorite = 50   # avant les modules qui s'appuient sur l'atelier


func brancher() -> void:
	name = "ModuleAtelier"
	var a := Atelier.new()
	a.name = "Atelier"
	a.jeu = jeu
	jeu.atelier = a
	jeu.add_child(a)
	var t := TravailContinu.new()
	t.name = "TravailContinu"
	t.jeu = jeu
	jeu.add_child(t)
	a.textes_fiche.append(t.texte_fiche)


## Touches de l'atelier (js/55 J, js/50 H) : à pied seulement (H est aussi le klaxon au volant).
func _process(_delta: float) -> void:
	var a := jeu.atelier
	if a == null or get_tree().paused or not Interface.touches_libres() or jeu.mode != "pieton":
		return
	if Input.is_action_just_pressed("guide"):
		GuideAtelier.ouvrir(a)
	elif Input.is_action_just_pressed("travail_auto") and Partie.invite:
		Interface.notifier("À deux, le travail automatique est réservé à l'hôte.", "attention")
	elif Input.is_action_just_pressed("travail_auto") and TravailContinu.de(jeu).en_cours():
		TravailContinu.de(jeu).arreter()
	elif Input.is_action_just_pressed("travail_auto"):
		var o := PanneauxAtelier._ordre_proche(a)
		if o.is_empty():
			PanneauxAtelier.auto_garage(a)
		else:
			PanneauxAtelier.auto(a, o)
