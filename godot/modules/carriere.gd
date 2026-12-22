extends ModuleDomaine
## Module « carriere » (lot 5, js/42) : emplois, propriété du Garage du Coin, diplômes, banque. La carrière fournit
## l'employeur de l'atelier (Atelier.fournisseur_employeur), ajoute ses cartes au comptoir des garages, ouvre les portes
## du centre de formation et de la banque, et la touche C à pied (« Ma carrière »).


func _init() -> void:
	priorite = 60   # après l'atelier (50) : il doit exister pour s'y brancher


func brancher() -> void:
	name = "ModuleCarriere"
	var car := Carriere.new()
	car.name = "Carriere"
	car.jeu = jeu
	jeu.add_child(car)
	jeu.set_meta("carriere", car)
	Sauvegarde.enregistrer_section("carriere", car.ecrire, car.lire)
	var a := jeu.atelier
	a.fournisseur_employeur = car.employeur
	a.textes_fiche.append(car.texte_fiche)
	a.caisse = car.mouvement
	a.solde_caisse = car.disponible
	a.reglages_patron = car.patron.reglages
	a.stock.places_en_plus = car.patron.cap_plus
	a.garage_a_soi = car.possede
	a.stock.coffre_de = car.immo.reserve
	a.bureau = func(z: String) -> bool:
		if not car.possede(z):
			return false
		PanneauxEmployes.bureau(car, z)
		return true
	a.cartes_comptoir.append(func(p: Panneau, conteneur: Container, zone: String) -> void: PanneauxCarriere.cartes_comptoir(car, p, conteneur, zone))
	# Partie est un autoload : ses signaux survivent à la partie, on s'en détache quand la partie se ferme
	Partie.nouveau_jour.connect(car.nouveau_jour)
	Partie.evenement.connect(car.sur_evenement)
	Partie.argent_change.connect(car.argent_change)
	car.tree_exiting.connect(func() -> void:
		Partie.argent_change.disconnect(car.argent_change)
		Partie.nouveau_jour.disconnect(car.nouveau_jour)
		Partie.evenement.disconnect(car.sur_evenement))
	# mode administrateur (js/54) : bouton du menu Échap, avant « Quitter »
	var bouton := jeu.menu._bouton(jeu.menu._principal, "Mode administrateur…", func() -> void:
		jeu.menu.fermer()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Admin.ouvrir(car))
	jeu.menu._principal.move_child(bouton, jeu.menu._principal.get_child_count() - 3)
	AccesMonde.definir_porte("ecole", func(_z: Dictionary) -> void: PanneauxCarriere.ecole(car))
	AccesMonde.definir_porte("banque", func(_z: Dictionary) -> void: PanneauxCarriere.banque(car))
	# concessions (js/42d) : la porte de chacune ouvre son panneau ; les occasions du jour sur leur parking
	for co: Dictionary in Concessions.CONC:
		var cid := str(co.id)
		AccesMonde.definir_porte(cid, func(_z: Dictionary) -> void: PanneauxConcession.ouvrir(car, cid))
	car.maj_parkings.call_deferred(true)
	# immobilier (js/52) : fiche de chaque bien à sa porte, studio, panneaux « À VENDRE »
	for p: Dictionary in Immobilier.catalogue():
		var id := str(p.id)
		if p.kind != "garage":
			AccesMonde.definir_porte(id, func(_z: Dictionary) -> void: PanneauxImmo.fiche(car, id))
	a.accueil_garage = func(z: String) -> bool:
		if Immobilier.bien(z).is_empty():
			return false
		PanneauxImmo.fiche(car, z)
		return true
	AccesMonde.definir_porte("appart", func(_z: Dictionary) -> void: PanneauxImmo.studio(car))
	car.immo.maj_monde()
	car.tree_exiting.connect(car.immo.oublier)
	car.appliquer_voiture()   # au départ : la vieille Golf IV (js/42 CARS)
	# travail au noir (js/43) : la cour du studio, la voisine, le comptoir de Pièces Auto Express
	var cour := CourNoir.new()
	jeu.add_child(cour)
	cour.construire(car.noir, jeu)
	car.noir.cour = cour
	a.geste_noir = car.noir.geste
	a.levage_noir = car.noir.raison_levage
	a.paie_noir = car.noir.paie
	# honnêteté (js/49)
	a.au_comptoir = car.arnaque.au_comptoir
	a.apres_rendu = car.arnaque.apres
	a.facturation = car.arnaque.carte_facture
	a.vol_de_stock = car.arnaque.vol_de_stock
	a.textes_carnet.append(car.arnaque.texte_carnet)
	AccesMonde.definir_porte("pieces", func(z: Dictionary) -> void: PanneauxMagasin.ouvrir(car, z))   # js/41 : MW.setDoor('pieces')


## La carrière de la partie (tests, autres domaines) : `jeu.get_meta("carriere")`.
var _n_enfonce := false
var _b_enfonce := false


## Fin de partie : un questionnaire en cours (Qcm.courant garde un Callable de la partie) est oublié.
func _exit_tree() -> void:
	Qcm.courant = null


func _process(_delta: float) -> void:
	if Interface.bloque_le_jeu() or jeu.mode != "pieton" or get_tree().paused:
		return
	# C à pied : « Ma carrière » (action « carriere », contexte à pied ; au volant, C change de vue)
	if Input.is_action_just_pressed("carriere"):
		PanneauxCarriere.carriere(jeu.get_meta("carriere"))
	# N : travail au noir (js/43 ; action « noir » du noyau si elle existe, sinon la touche N)
	if (InputMap.has_action("noir") and Input.is_action_just_pressed("noir")) or (not InputMap.has_action("noir") and Input.is_physical_key_pressed(KEY_N) and not _n_enfonce):
		PanneauxNoir.ouvrir(jeu.get_meta("carriere"))
	# B : mes biens (js/52), même règle que N
	if (InputMap.has_action("biens") and Input.is_action_just_pressed("biens")) or (not InputMap.has_action("biens") and Input.is_physical_key_pressed(KEY_B) and not _b_enfonce):
		PanneauxImmo.mes_biens(jeu.get_meta("carriere"))
	_b_enfonce = Input.is_physical_key_pressed(KEY_B)
	_n_enfonce = Input.is_physical_key_pressed(KEY_N)
