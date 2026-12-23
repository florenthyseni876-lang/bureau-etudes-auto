extends ModuleDomaine
## Module « tuning » (lot 10) : personnalisation de la voiture du joueur (scripts/tuning/). Portes de Prépa Vallon et de
## l'Atelier Éclat, carte au comptoir des garages, onglet « Ma voiture » du carnet, conformité lue par la police.


func _init() -> void:
	priorite = 75   # après l'atelier (50), la carrière (60) et la police (70)


func brancher() -> void:
	name = "ModuleTuning"
	var t := Tuning.new()
	t.name = "Tuning"
	t.jeu = jeu
	t.carriere = jeu.get_meta("carriere")
	jeu.add_child(t)
	Sauvegarde.enregistrer_section("tuning", t.ecrire, t.lire)
	(jeu.get_node("Police") as Police).infractions.conformite = t.conformite
	var a := jeu.atelier
	a.payeur_ici = func(zone: String) -> String: return "emp" if Tuning.EMPLOIS.get(str(t.carriere.c.emp), "") == zone else ""
	a.tuning_ici = func(zone: String) -> bool: return t.capacites(zone).any
	var accueil := a.accueil_garage
	a.accueil_garage = func(zone: String) -> bool:
		if zone in Tuning.TAUX:
			PanneauxTuning.accueil(t, zone)
			return true
		return accueil.is_valid() and bool(accueil.call(zone))
	a.cartes_comptoir.append(func(p: Panneau, conteneur: Container, zone: String) -> void: PanneauxTuning.carte_atelier(t, p, conteneur, zone))
	t.appliquer.call_deferred()
