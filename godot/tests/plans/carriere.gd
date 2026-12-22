extends PlansCaptures
## Vues de la carrière (lot 5) : « Ma carrière » (C), comptoir du Garage du Coin sans emploi, candidature chez Ventoux,
## entretien d'embauche (QCM), centre de formation, banque, compte du garage d'un patron.


func plans() -> Dictionary:
	return {
		"carriere_comptoir_apprenti": [8.5 * 60, _plan_apprenti],
		"carriere_panneau": [10.0 * 60, _plan_panneau],
		"carriere_candidature": [11.0 * 60, _plan_candidature],
		"carriere_entretien": [11.0 * 60, _plan_entretien],
		"carriere_ecole": [14.0 * 60, _plan_ecole],
		"carriere_banque": [15.0 * 60, _plan_banque],
		"carriere_compte_garage": [16.0 * 60, _plan_compte],
		"carriere_mon_garage": [17.0 * 60, _plan_mon_garage.bind(0)],
		"carriere_mon_garage_stock": [17.0 * 60, _plan_mon_garage.bind(1)],
		"carriere_mon_garage_prix": [17.0 * 60, _plan_mon_garage.bind(2)],
		"carriere_mon_garage_travaux": [17.0 * 60, _plan_mon_garage.bind(3)],
	}


func _car() -> Carriere:
	return jeu.get_meta("carriere")


## Nouvelle partie, sans emploi : au comptoir du Garage du Coin, « Devenir apprenti ».
func _plan_apprenti() -> void:
	Interface.fermer_tout()
	await _a_pied()
	var c := jeu.garage.comptoir.global_position
	var p := jeu.garage.place_client
	jeu.pieton.placer(Vector3(p.x, 0, p.z) + (Vector3(p.x, 0, p.z) - Vector3(c.x, 0, c.z)).normalized() * 0.6, 0.0)
	jeu.pieton.regarder(c)
	await _attendre(3)
	PanneauxAtelier.comptoir(jeu.atelier, "garage1")


## Mécanicien qui progresse : compétences, objectifs, diplôme, prêt.
func _plan_panneau() -> void:
	Interface.fermer_tout()
	var car := _car()
	car.embaucher("meca")
	jeu.atelier.xp = {"entretien": 520.0, "freinage": 260.0, "liaison": 90.0, "moteur": 160.0, "electricite": 60.0, "diagnostic": 120.0}
	jeu.atelier.reputation = 18.0
	car.c.stats = {"jobs": 14, "paid": 14, "vid": 5, "earn": 420.0}
	car.c.dipl["cap"] = 1
	PanneauxCarriere.carriere(car)


## Ventoux Automobiles : conditions d'embauche, rémunération comparée.
func _plan_candidature() -> void:
	Interface.fermer_tout()
	_car().embaucher("meca")
	jeu.atelier.xp = {"entretien": 900.0, "freinage": 700.0}
	jeu.atelier.reputation = 38.0
	_car().c.dipl["cap"] = 1
	PanneauxAtelier.presentation_garage(jeu.atelier, "garage2")


## L'entretien d'embauche : une question du QCM.
func _plan_entretien() -> void:
	Interface.fermer_tout()
	PanneauxCarriere.entretien(_car(), "ventoux")


## Le centre de formation : diplômes et examen.
func _plan_ecole() -> void:
	Interface.fermer_tout()
	Partie.argent = 2400.0
	PanneauxCarriere.ecole(_car())


## La banque : plafond, prêts possibles.
func _plan_banque() -> void:
	Interface.fermer_tout()
	_car().c.loans = []
	_car().emprunter(3000.0)
	PanneauxCarriere.banque(_car())


## Patron du Garage du Coin : compte du garage, salaire, dividendes.
func _plan_compte() -> void:
	Interface.fermer_tout()
	var car := _car()
	car.embaucher("meca")
	jeu.atelier.reputation = 30.0
	jeu.atelier.xp["moteur"] = 260.0
	Partie.argent = 3000.0
	car.reprendre_garage()
	var s := car.societe("garage1")
	Societe.op(s, 2350.0, "Voitures rendues", "ca")
	Societe.op(s, -640.5, "Pièces Auto Express : commande en ligne", "ch")
	Societe.op(s, -120.0, "Loyer du garage", "ch")
	Societe.fixer_salaire(s, 1000.0)
	PanneauxCarriere.compte_garage(car, "garage1")


## Patron du Garage du Coin depuis trois semaines : « Mon garage » (réputation, contrat de flotte, objectifs ; stock ; prix ; travaux).
func _plan_mon_garage(onglet: int) -> void:
	Interface.fermer_tout()
	var car := _car()
	car.c.coin = true
	car.embaucher("patron")
	var pa := car.patron
	var z := "garage1"
	pa.lire({})
	car.c.pat = pa.etat
	(car.c.soc as Dictionary).erase(z)
	var s := car.societe(z)
	Societe.op(s, 6200.0, "Apport en compte courant", "cap")
	pa.G(z).rep = 46.4
	pa.G(z).niv = 1
	pa.G(z).obj = {"reserve": Partie.jour}
	pa.fixer_prix(z, 68, 1.4)
	pa.preset(z, "meca")
	pa.suivre_courantes(z, 1, 3)
	pa.G(z).contrat = {"nom": "Taxis du Port", "obj": 28, "prime": 700, "faits": 0, "statut": "propose", "expire": Partie.jour + 2, "fin": 0}
	for k in 9:
		pa.rendue({"zone": z, "note": 4 if k % 3 else 5, "facture": 140.0 + 17.0 * k})
		Societe.op(s, 140.0 + 17.0 * k, "Voiture rendue : client %d" % k, "ca")
	Societe.op(s, -412.6, "Pièces Auto Express : commande en ligne", "ch")
	Societe.op(s, -360.0, "Loyer du garage", "ch")
	pa.G(z).recaps = [{"d": Partie.jour, "ca": 1810, "benef": 612, "n": 13, "suivant": "Une voiture rendue par un salarié"}]
	PanneauxPatron.ouvrir(car, z, onglet)
