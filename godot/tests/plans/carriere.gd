extends PlansCaptures
## Vues de la carrière (lot 5) : « Ma carrière » (C), comptoir du Garage du Coin sans emploi, candidature chez Ventoux,
## entretien d'embauche (QCM), centre de formation, banque, compte du garage d'un patron.


func plans() -> Dictionary:
	return {
		"carriere_comptoir_apprenti": [8.5 * 60, _plan_apprenti],
		"carriere_panneau": [10.0 * 60, _plan_panneau],
		"carriere_objectif_stage": [10.0 * 60, _plan_objectif_stage.bind(false)],
		"carriere_competences": [10.0 * 60, _plan_objectif_stage.bind(true)],
		"carriere_candidature": [11.0 * 60, _plan_candidature],
		"carriere_entretien": [11.0 * 60, _plan_entretien],
		"carriere_ecole": [14.0 * 60, _plan_ecole],
		"carriere_banque": [15.0 * 60, _plan_banque],
		"carriere_compte_garage": [16.0 * 60, _plan_compte],
		"carriere_mon_garage": [17.0 * 60, _plan_mon_garage.bind(0)],
		"carriere_mon_garage_stock": [17.0 * 60, _plan_mon_garage.bind(1)],
		"carriere_mon_garage_prix": [17.0 * 60, _plan_mon_garage.bind(2)],
		"carriere_mon_garage_travaux": [17.0 * 60, _plan_mon_garage.bind(3)],
		"carriere_depots_cour": [19.5 * 60, _plan_depots.bind("cour")],
		"carriere_depots_comptoir": [19.5 * 60, _plan_depots.bind("comptoir")],
		"carriere_depots_carnet": [19.5 * 60, _plan_depots.bind("carnet")],
		"carriere_equipe_au_travail": [10.0 * 60, _plan_equipe_travail],
		"carriere_bureau": [10.0 * 60, _plan_bureau],
		"carriere_recruter_ponts": [10.0 * 60, _plan_recruter],
		"carriere_cv": [10.0 * 60, _plan_cv],
		"carriere_cvs": [10.0 * 60, _plan_cvs],
		"carriere_entretien_embauche": [10.0 * 60, _plan_entretien_embauche],
		"carriere_equipe": [10.0 * 60, _plan_equipe],
		"carriere_gestion_bord": [18.0 * 60, _plan_gestion.bind(0)],
		"carriere_gestion_registre": [18.0 * 60, _plan_gestion.bind(1)],
		"carriere_gestion_rentabilite": [18.0 * 60, _plan_gestion.bind(2)],
		"carriere_concession_achat": [15.0 * 60, _plan_concession_achat],
		"logis_studio": [10.0 * 60, _plan_logis.bind("appart", Vector3(2.9, 0, 0.8), Vector3(-2.0, 0.9, 4.2))],
		"logis_maison": [15.0 * 60, _plan_logis.bind("loge1", Vector3(1.2, 0, 3.6), Vector3(-1.6, 1.0, 0.8))],
		"logis_appartement_nuit": [22.0 * 60, _plan_logis.bind("loge2", Vector3(0.5, 0, 4.4), Vector3(-2.6, 1.0, 1.4))],
		"logis_pavillon": [11.0 * 60, _plan_logis.bind("loge3", Vector3(-0.5, 0, 5.0), Vector3(4.6, 0.9, 1.6))],
		"logis_pavillon_garage": [11.0 * 60, _plan_logis.bind("loge3", Vector3(-1.4, 0, 5.6), Vector3(-4.6, 0.8, 2.2))],
		"logis_villa": [16.0 * 60, _plan_logis.bind("loge4", Vector3(-3.8, 0, 3.0), Vector3(-9.0, 1.1, 4.6))],
		"logis_villa_bureau": [16.0 * 60, _plan_logis.bind("loge4", Vector3(3.4, 0, 9.0), Vector3(3.4, 1.0, 14.0))],
		"usine_marchand": [10.0 * 60, _plan_usine.bind("usine1", Vector3(9.0, 0, 5.5), Vector3(-6.0, 1.4, -7.0))],
		"usine_vallon": [10.0 * 60, _plan_usine.bind("usine2", Vector3(-24.0, 0, 6.0), Vector3(4.0, 1.6, -6.0))],
		"usine_vallon_banc": [10.0 * 60, _plan_usine.bind("usine2", Vector3(-17.0, 0, -6.6), Vector3(-20.5, 1.2, -14.0))],
		"usine_vallon_expedition": [10.0 * 60, _plan_usine.bind("usine2", Vector3(2.0, 0, 16.5), Vector3(22.0, 1.4, 8.0))],
		"usine_vallon_etudes": [10.0 * 60, _plan_usine.bind("usine2", Vector3(25.0, 0, -8.8), Vector3(19.5, 1.0, -15.5))],
		"admin": [10.0 * 60, _plan_admin],
		"admin_menu": [10.0 * 60, _plan_admin_menu],
		"immo_fiche": [15.0 * 60, _plan_immo_fiche],
		"immo_biens": [15.0 * 60, _plan_immo_biens],
		"immo_garage_prive": [15.0 * 60, _plan_immo_voitures],
		"immo_garder_voiture": [15.0 * 60, _plan_immo_garder],
		"siege_marque": [11.0 * 60, _plan_siege.bind(Vector2(17.0, -14.0), 4.5, Vector2(-3.0, 18.0))],
		"siege_marque_pieton": [16.0 * 60, _plan_siege.bind(Vector2(3.0, -1.5), 1.7, Vector2(-8.0, 14.0))],
		"siege_marque_haut": [11.0 * 60, _plan_siege.bind(Vector2(-26.0, -16.0), 22.0, Vector2(0.0, 18.0))],
		"siege_marque_nuit": [22.5 * 60, _plan_siege.bind(Vector2(17.0, -14.0), 4.5, Vector2(-3.0, 18.0))],
		"fin_de_journee_centre": [14.0 * 60, _plan_fin_de_journee.bind(false)],
		"fin_de_journee_bilan": [14.0 * 60, _plan_fin_de_journee.bind(true)],
		"siege_facade": [11.0 * 60, _plan_facade_marque],
		"terrain_reserve": [11.0 * 60, _plan_reserve.bind(1)],
		"terrain_fondations": [11.0 * 60, _plan_reserve.bind(2)],
		"terrain_charpente": [11.0 * 60, _plan_reserve.bind(3)],
		"terrain_panneau": [11.0 * 60, _plan_panneau_terrain.bind(false)],
		"terrain_panneau_reserve": [11.0 * 60, _plan_panneau_terrain.bind(true)],
		"siege_terrain": [11.0 * 60, _plan_siege.bind(Vector2(17.0, -14.0), 4.5, Vector2(-3.0, 18.0), "")],
		"immo_a_vendre": [11.0 * 60, _plan_immo_facade.bind("loge3")],
		"immo_a_vendre_garage": [11.0 * 60, _plan_immo_facade.bind("garage5")],
		"carriere_magasin": [15.0 * 60, _plan_magasin],
		"carriere_facture": [15.0 * 60, _plan_facture],
		"facture_repliee": [15.0 * 60, _plan_facture.bind(false)],
		"comptoir_deux_clients": [10.0 * 60, _plan_deux_clients],
		"carriere_revente": [15.0 * 60, _plan_revente],
		"carriere_concession": [15.0 * 60, _plan_concession],
		"carriere_concession_parking": [15.0 * 60, _plan_concession_parking],
		"carriere_noir_cour": [16.5 * 60, _plan_noir_cour],
		"carriere_noir_panneau": [16.5 * 60, _plan_noir_panneau],
		"carriere_noir_voisine": [16.5 * 60, _plan_noir_voisine],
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


## Patron avec deux salariés et des CV (même hasard à chaque prise).
func _patron_equipe() -> Carriere:
	Interface.fermer_tout()
	var car := _car()
	car.c.coin = true
	car.embaucher("patron")
	var eq := car.employes
	var z := "garage1"
	eq.lire({})
	car.c.equipe = eq.etat
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	eq.rnd = func() -> float: return rng.randf()
	eq.cfg = {"erreurs": 0, "ailleurs": 0.0, "maladie": 0.0}
	(car.c.soc as Dictionary).erase(z)
	Societe.op(car.societe(z), 9400.0, "Apport en compte courant", "cap")
	var g := eq.G(z)
	for x: Array in [["mecanicien", 0.75], ["chef", 0.7]]:
		var c := ReglesEmployes.cv(eq.rnd, z, str(x[0]), float(x[1]), eq._sid("cv"), Partie.jour)
		(g.cv as Array).append(c)
		var e := eq.embaucher(z, str(c.id), float(c.pret))
		e.stats = {"voitures": 23, "note": 97, "ca": 5120.0, "erreurs": 1}
	(g.ann as Array).append({"id": "a1", "poste": "receptionniste", "salaire": 1900, "jour": Partie.jour, "fin": Partie.jour + 21})
	for x: Array in [["receptionniste", 0.62], ["receptionniste", 0.35], ["mecanicien", 0.55], ["apprenti", 0.5]]:
		(g.cv as Array).append(ReglesEmployes.cv(eq.rnd, z, str(x[0]), float(x[1]), eq._sid("cv"), Partie.jour))
	return car


## L'équipe au travail : un salarié penché sous le capot, l'autre accroupi à une roue, voitures sur les ponts.
func _plan_equipe_travail() -> void:
	var car := _patron_equipe()
	var eq := car.employes
	var a := jeu.atelier
	var z := "garage1"
	a.arrivees_automatiques = false
	Partie.temps_fige = true
	await _a_pied()
	var staff := eq.staff(z)
	for e: Dictionary in staff:
		for k: String in ReglesEmployes.WORKC:
			e.sk[k] = 6.0
	for id: String in ["bougies", "plaq_av"]:
		a.stock.ajouter(z, id, 4)
	var o1 := a.client_equipe(z, {"tpl": "bougies", "mdl": "p208"}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
	var o2 := a.client_equipe(z, {"tpl": "plaq_av", "mdl": "clio5"}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
	# chacun sa voiture, jusqu'à l'étape voulue (capot ouvert, roues déposées)
	for i in 120:
		Partie.minute += 1.0
		eq.minute()
		var pret := true
		for e: Dictionary in staff:
			var pl: Variant = e.get("plan")
			pret = pret and pl is Array and int(e.si) < (pl as Array).size() and str(pl[int(e.si)].k) == "part"
		if pret:
			break
	for k in 40:
		eq.animer()
		await _attendre(6)
	var g := jeu.garage
	var fond := (g.W(0, 1) - g.W(0, 0)).normalized()
	var cote := Vector3(fond.z, 0, -fond.x)
	var ga: GarageAtelier = a.garages[z]
	var milieu := (ga.ponts[0].global_position + ga.ponts[ga.ponts.size() - 1].global_position) * 0.5
	var p := milieu + fond * 9.0 - cote * 0.4
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	jeu.pieton.regarder(milieu + Vector3(0, 0.7, 0))
	await _attendre(10)
	Partie.temps_fige = false


func _plan_bureau() -> void:
	var car := _patron_equipe()
	PanneauxEmployes.bureau(car, "garage1")


func _plan_cvs() -> void:
	PanneauxEmployes.cvs(_patron_equipe(), "garage1")
	await _attendre(30)


func _plan_cv() -> void:
	var car := _patron_equipe()
	var g := car.employes.G("garage1")
	PanneauxEmployes.fiche_cv(car, "garage1", str((g.cv as Array)[2].id))


## Entretien d'un réceptionniste : quatrième échange (question technique).
func _plan_entretien_embauche() -> void:
	var car := _patron_equipe()
	var eq := car.employes
	var g := eq.G("garage1")
	var c: Dictionary = (g.cv as Array)[2]
	var r: Dictionary = eq.convoquer("garage1", str(c.id), 0.0).rdv
	r.etat = "arrive"
	r.arr = jeu.atelier.t_abs()
	var iv := Entretien.ouvrir(eq, "garage1", r)
	iv.choisir(0)
	iv.choisir(2)
	iv.choisir(0)
	PanneauxEmployes.entretien(car, iv)


func _plan_equipe() -> void:
	var car := _patron_equipe()
	var e: Dictionary = car.employes.staff("garage1")[0]
	e.demande = {"salaire": ReglesEmployes.rond(float(e.salaire) * 1.1 / 10.0) * 10.0, "jour": Partie.jour}
	e.humeur = 44.0
	PanneauxEmployes.equipe(car, "garage1")


## Panneau de la concession Rivancel Carpata : occasions du jour (fiches, prix, essai, achat).
func _plan_concession() -> void:
	Interface.fermer_tout()
	Partie.argent = 9800.0
	PanneauxConcession.ouvrir(_car(), "concess_rd", 1)


## Parking de la concession Montbel Javelle : les occasions du jour exposées devant le hall.
func _plan_concession_parking() -> void:
	Interface.fermer_tout()
	var car := _car()
	car.maj_parkings(true)
	await _a_pied()
	var cm := car._concession_monde("concess_pc")
	var places: Array = cm.get("places_occasions")
	var milieu: Vector3 = (places[0].position + places[places.size() - 1].position) * 0.5
	var dehors := (cm.get("livraison") as Vector3) - milieu
	dehors.y = 0.0
	var p := milieu + dehors.normalized() * 9.0 + Vector3(0, 0, 0)
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	jeu.pieton.regarder(milieu + Vector3(0, 0.8, 0))
	jeu.camera.changer_mode("pieton")
	await _attendre(20)


## La cour du studio : une voiture au noir sur chandelles, roues avant déposées, une flaque, la voisine agacée à sa fenêtre.
func _noir_en_cours() -> Carriere:
	Interface.fermer_tout()
	var car := _car()
	var no := car.noir
	car.c.stats.paid = 2
	no.debloque()
	no.n.mat.chandelles = 1
	no.n.mat.bache = 0
	no.n.slots = 2
	no.n.annonce = {"tier": 1, "fin": Partie.jour + 5}
	no.n.flaques = [{"x": -46.2, "z": 41.6, "r": 0.6}]
	jeu.atelier.xp = {"entretien": 450.0, "freinage": 220.0, "moteur": 160.0, "liaison": 160.0}
	no.cour.maj()
	return car


func _plan_noir_cour() -> void:
	var car := _noir_en_cours()
	var no := car.noir
	var a := jeu.atelier
	Partie.temps_fige = true
	var r := no.demande({"tpl": "plaq_av", "rdvIn": 0, "prix": 140, "mod": ["Rivancel", "Thalie IV 1.5 diesel 90", "citadine", "clio4"]})
	no.accepter(str(r.id))
	no.minute()
	var o := a.ordre_par_id(str(r.get("car", "")))
	await _attendre(3)
	if not o.is_empty():
		a.basculer_pont(o)
		for k in 200:
			if a.leve(o):
				break
			await _attendre(1)
		o.st.av = 1
		o.st.capot = 1
	no.fixer_gauge(72.0)
	await _a_pied()
	jeu.pieton.placer(Vector3(-50.5, 0, 46.5), 0.0)
	jeu.pieton.regarder(Vector3(-36.0, 1.0, 38.5))
	await _attendre(30)
	Partie.temps_fige = false


func _plan_noir_panneau() -> void:
	var car := _noir_en_cours()
	var no := car.noir
	no.fixer_gauge(41.0)
	for k in 2:
		no.demande()
	PanneauxNoir.ouvrir(car, 0)


func _plan_noir_voisine() -> void:
	var car := _noir_en_cours()
	car.noir.fixer_gauge(66.0)
	Partie.argent = 420.0
	PanneauxNoir.voisine(car)


## Suivi de gestion après 32 jours : les voitures et les comptes de la référence web (gestion_references.json).
func _plan_gestion(onglet: int) -> void:
	var car := _patron_equipe()
	var ge := car.gestion
	var z := "garage1"
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/gestion_references.json"))
	var jour := Partie.jour
	(car.patron.etat.gest as Dictionary).erase(z)
	var staff := car.employes.staff(z)
	var ids := {ref.emp[0].id: staff[1].id, ref.emp[1].id: staff[0].id}
	Partie.jour = 1
	ge.G(z)
	for jj: Dictionary in ref.jours:
		Partie.jour = int(jj.jour)
		for x: Dictionary in ref.jobs:
			if int(x.jour) == Partie.jour:
				var job: Dictionary = x.job.duplicate(true)
				job.suivi.retard = job.suivi.retardMin
				job.suivi.travail = x.mins if x.mins != null else 0
				job.suivi.acc = null
				ge.inscrire(job, Gestion.MOI if x.qui == "moi" else str(ids[x.qui]))
		for op: Array in ref.ops:
			if int(op[0]) == Partie.jour:
				car.patron.operation(z, float(op[1]), str(op[2]), str(op[3]))
		for q: String in ids:
			Gestion.P(ge.J(z, Partie.jour), str(ids[q])).merge(jj.p[q], true)
	PanneauxGestion.vue = {"per": "mois", "perR": "mois", "f": {"per": "tout", "tri": "date"}, "lim": 25}
	PanneauxGestion.ouvrir(car, z, onglet)
	await _attendre(3)
	Partie.jour = jour


func _plan_concession_achat() -> void:
	Interface.fermer_tout()
	Partie.argent = 9800.0
	PanneauxConcession.confirmer(_car(), "concess_rd", Concessions.stock("concess_rd", Partie.jour, [])[1], "credit", 1)


## Établi : revendre les pièces usagées (ferraille, trois prix d'occasion, remise en état).
func _plan_revente() -> void:
	Interface.fermer_tout()
	var a := jeu.atelier
	a.inventaire.objets.clear()
	a.xp["electricite"] = 900.0
	for x: Array in [["alternateur", 82], ["disq_av", 48], ["filtre_huile", 100], ["pneus", 40]]:
		a.inventaire.ajouter({"k": "usagee", "id": x[0], "u": x[1], "job": "x", "car": "Rivancel Thalie IV"})
	PanneauxAtelier.etabli(a, "garage1").choisir_onglet(1)


## Rendre la voiture : « Arrondir la facture… », main-d'œuvre gonflée et pièce fantôme.
func _plan_facture(arrondie := true) -> void:
	Interface.fermer_tout()
	var a := jeu.atelier
	_car().embaucher("meca")
	a.gestes_detailles = false
	for x: Dictionary in a.ordres.duplicate():
		a._faire_partir(x)
	var o := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "clio4", "rend": false}, "garage1")
	a.accepter(o)
	o.merge({"ordre": ["plaq_av", "disq_av"], "symp": null, "rend": false, "promis": 1e9, "done": {"plaq_av": 1, "disq_av": 1}, "reemp": {"disq_av": {"u": 20}}, "rem": {}}, true)
	o.parts.merge({"plaq_av": {"u": 0, "u0": 82}, "disq_av": {"u": 20, "u0": 80}, "bougies": {"u": 78, "u0": 78}, "batterie": {"u": 60, "u0": 60}, "pneus": {"u": 55, "u0": 55}}, true)
	if arrondie:
		Arnaque.basculer(o, "mo")
		Arnaque.basculer(o, "fant:bougies")
	PanneauxAtelier.rendre(a, o)


## Plusieurs clients au comptoir de Ventoux : ce qui sert à choisir, le reste derrière « Détails ».
func _plan_deux_clients() -> void:
	Interface.fermer_tout()
	var a := jeu.atelier
	for x: Dictionary in a.ordres.duplicate():
		a._faire_partir(x)
	_car().embaucher("ventoux")
	_car().c.poste_dit = {"emp": "ventoux"}
	for l: Array in [["frein_av", "captur2"], ["rev_c", "p208"]]:
		a.faire_venir_client(true, {"tpl": l[0], "mdl": l[1]}, "garage2").etat = "accueil"
	PanneauxAtelier.comptoir(a, "garage2")


func _riche() -> Carriere:
	Interface.fermer_tout()
	var car := _car()
	Partie.argent = 230000.0
	jeu.atelier.reputation = 42.0
	jeu.atelier.xp = {"entretien": 900.0, "moteur": 900.0}
	car.c.dipl = {"cap": 1}
	car.embaucher("meca")
	if not car.immo.a("loge3"):
		car.immo.acheter("loge3", "credit")
		car.immo.garer({"id": "achat:x", "nom": "Montbel 28 1.2 essence 82 · 2016 · 61 000 km", "kind": "citadine", "color": 0xb03030, "model": "p208"})
	return car


func _plan_immo_fiche() -> void:
	PanneauxImmo.fiche(_riche(), "garage6")


func _plan_immo_biens() -> void:
	PanneauxImmo.mes_biens(_riche())


func _plan_immo_voitures() -> void:
	PanneauxImmo.voitures(_riche(), "loge3")


func _plan_immo_garder() -> void:
	PanneauxConcession.confirmer(_riche(), "concess_rd", Concessions.stock("concess_rd", Partie.jour, [])[1], "credit", 1)


func _plan_magasin() -> void:
	Interface.fermer_tout()
	PanneauxMagasin.ouvrir(_car(), Monde.zone("pieces"))


## Façade d'un bien à vendre, vue de la rue.
func _plan_immo_facade(id: String) -> void:
	Interface.fermer_tout()
	await _a_pied()
	_car().immo.lire({})
	_car().immo.maj_monde()
	var z := Monde.zone(id)
	var n: Vector2 = z.n
	var p: Vector2 = z.entree - n * 9.0
	jeu.pieton.placer(Vector3(p.x, 0, p.y), 0.0)
	jeu.pieton.regarder(Vector3(z.entree.x, 2.6, z.entree.y))
	await _attendre(3)


## Intérieur d'un logement, vu d'un point de son plan.
## Les voitures de décor se bâtissent une par image, quand leur modèle est prêt (VoitureDifferee).
func _voitures_posees() -> void:
	while not jeu.get_tree().get_nodes_in_group("voitures_differees").is_empty():
		await _attendre(1)


func _plan_logis(id: String, oeil: Vector3, cible: Vector3) -> void:
	Interface.fermer_tout()
	await _a_pied()
	var car := _car()
	Partie.argent = 2000000.0
	jeu.atelier.reputation = 80.0
	car.c.dipl = {"cap": 1, "bts": 1}
	car.c.stats.jobs = 12
	if id != "appart" and not car.immo.a(id):
		car.immo.acheter(id, "cash")
	if car.immo.places_libres() > 0 and (car.immo.s.cars as Array).size() < 6:
		car.immo.garer({"id": "achat:x", "nom": "Montbel 28", "kind": "citadine", "color": 0xb03030, "model": "p208"})
		car.immo.garer({"id": "achat:y", "nom": "Isarwerk", "kind": "berline", "color": 0x2f5da8, "model": "bmw320d"})
	car.logis.entrer(id)
	var r: Node3D = car.logis._racine
	jeu.pieton.placer(r.to_global(oeil), 0.0)
	jeu.pieton.regarder(r.to_global(cible))
	await _voitures_posees()
	await _attendre(3)


func _plan_usine(id: String, oeil: Vector3, cible: Vector3) -> void:
	Interface.fermer_tout()
	await _a_pied()
	var us := _car().usines
	us.entrer(id)
	us._t = 9.0
	us.regime = 5200.0
	us.essai_banc = 4.0
	var equipe := us._racine.get_node("Equipe") as EquipeUsine      # tout le monde à son poste
	while not equipe.complet():
		await _attendre(1)
	await _voitures_posees()
	await _attendre(12)
	us.regime = 5200.0
	jeu.pieton.placer(us._racine.to_global(oeil), 0.0)
	jeu.pieton.regarder(us._racine.to_global(cible))
	await _attendre(3)


func _plan_admin() -> void:
	Interface.fermer_tout()
	_car().embaucher("patron")
	Admin.regler(_car(), true)
	Admin.ouvrir(_car())


func _plan_admin_menu() -> void:
	Interface.fermer_tout()
	jeu.menu.ouvrir()


## Voitures déposées au Garage du Coin pendant que le patron travaillait chez Ventoux : la cour, le comptoir, le carnet.
func _plan_depots(quoi: String) -> void:
	var car := _car()
	var a := jeu.atelier
	a.arrivees_automatiques = false
	Interface.fermer_tout()
	for o: Dictionary in a.ordres.duplicate():
		a._fin_client(o)
	car.c.coin = true
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 10}, true)
	a.stats.rendues = 20
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 850.0
	car.embaucher("ventoux")
	Societe.op(car.societe("garage1"), 1500.0, "Apport", "cap")
	jeu.descendre()
	jeu.pieton.placer(Vector3(300, 0, 300), 0.0)
	a.deposer("garage1", {"travaux": ["plaq_av"], "nom": "Plaquettes de frein avant", "mdl": "p208"})
	a.deposer("garage1", {"symp": "voyant", "mdl": "clio4"})
	var g: GarageAtelier = a.garages["garage1"]
	if quoi == "cour":
		var c: Vector2 = g.cour.get_center()
		jeu.pieton.placer(Vector3(c.x - 5.0, 0, c.y - 5.5), 0.0)
		jeu.pieton.regarder(Vector3((g.places[0][0] as Vector3).x + 1.5, 0.8, (g.places[0][0] as Vector3).z))
	else:
		jeu.pieton.placer(g.place_client, 0.0)
		jeu.pieton.regarder(g.comptoir.global_position)
	for i in 10:
		await get_tree().process_frame
	if quoi == "comptoir":
		PanneauxAtelier.comptoir(a, "garage1")
	elif quoi == "carnet":
		PanneauxAtelier.carnet(a)
	for i in 20:
		await get_tree().process_frame


## Mécanicien qui vise la reprise du garage, moteur au niveau 1 : la fiche à l'écran et l'onglet Compétences disent qu'il faut un stage.
func _plan_objectif_stage(fenetre: bool) -> void:
	var car := jeu.get_meta("carriere") as Carriere
	jeu.atelier.arrivees_automatiques = false
	car.embaucher("meca")
	car.c.dipl["cap"] = 1
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 20}, true)
	jeu.atelier.stats.rendues = 20
	jeu.atelier.reputation = 30.0
	jeu.atelier.xp["entretien"] = ReglesCarriere.xp_niveau(4) + 1.0
	Partie.argent = 640.0
	jeu.descendre()
	if fenetre:
		PanneauxCarriere.carriere(car).choisir_onglet(1)
	await _attendre(60)


## Recruter quand les deux ponts sont déjà pris par l'équipe : l'avertissement avant l'annonce.
func _plan_recruter() -> void:
	PanneauxEmployes.recruter(_patron_equipe(), "garage1")
	await _attendre(30)


## Usine d'une marque sur le terrain industriel ("" : le terrain à vendre, au même endroit). `oeil` et `cible` : (u, v) du terrain.
func _plan_siege(oeil: Vector2, haut: float, cible: Vector2, marque := "Automobiles Vallon") -> void:
	var car := jeu.get_meta("carriere") as Carriere
	_a_pied()
	car.immo._terrain(marque)
	if car.marque.G.is_empty() and marque != "":
		car.marque.fonder({"co": marque, "y": 2026, "cash": 1e8, "debt": 0.0, "fac": 2, "rep": 30.0})
		car.marque.S.paint = "#b3261e"
		car.marque.G.models.append({"id": 1, "st": "prod", "name": "Essai", "price": 9000.0, "snap": car.marque.S.duplicate(true)})
	var z := Monde.zone("terrain")
	jeu.pieton.global_position = Monde.loc(z, -26.0, -6.0)
	jeu.camera.changer_mode("libre")
	jeu.camera.look_at_from_position(Monde.loc(z, oeil.x, oeil.y) + Vector3(0, haut, 0), Monde.loc(z, cible.x, cible.y) + Vector3(0, 3.5, 0))
	await _attendre(150)


## Terrain réservé pour une marque à venir, à chaque étape du chantier.
func _plan_reserve(etape: int) -> void:
	_plan_siege(Vector2(14.0, -15.0), 4.5, Vector2(-3.0, 14.0), "")
	(jeu.get_meta("carriere") as Carriere).immo._terrain("", ["Automobiles Vallon", etape])
	await _attendre(150)


func _plan_panneau_terrain(reserve: bool) -> void:
	_a_pied()
	var car := jeu.get_meta("carriere") as Carriere
	car.embaucher("ing")
	Partie.argent = 21000.0
	car.immo.s.brand = "Automobiles Vallon"
	if reserve:
		TerrainReserve.reserver(car, "Automobiles Vallon")
	PanneauxImmo.terrain(car)
	await _attendre(60)


## Marque installée dans une usine achetée : son nom sur la façade.
func _plan_facade_marque() -> void:
	_a_pied()
	var car := jeu.get_meta("carriere") as Carriere
	if car.marque.G.is_empty():
		car.marque.fonder({"co": "Automobiles Vallon", "y": 2026, "cash": 1e8, "debt": 0.0, "fac": 1, "rep": 30.0})
	car.c.foundedIn = {"id": "usine1", "usine": "Atelier de fabrication Marchand", "fac": 1, "apport": 0.0, "investisseurs": 1e8, "day": 1}
	car.immo.maj_monde()
	var z := Monde.zone("usine1")
	jeu.camera.changer_mode("libre")
	jeu.camera.look_at_from_position(Monde.loc(z, 8.0, -16.0) + Vector3(0, 2.0, 0), Monde.loc(z, 0.0, 0.0) + Vector3(0, 5.0, 0))
	await _attendre(20)


## Centre technique, mission du jour rendue : le bouton, puis ce qui s'est passé jusqu'au soir.
func _plan_fin_de_journee(bilan: bool) -> void:
	Interface.fermer_tout()
	_a_pied()
	var car := jeu.get_meta("carriere") as Carriere
	car.c.coin = true
	car.embaucher("ing")
	car.c.mission = null
	car.c.mission_jour = Partie.jour
	if not bilan:
		MissionsBE.centre(car)
		return
	var s := car.societe("garage1")
	Societe.op(s, 8000.0, "Apport", "cap")
	if car.employes.effectif("garage1") == 0:
		for i in 2:
			car.employes.G("garage1").cv.append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.6, "cvp%d" % i, Partie.jour))
			car.employes.embaucher("garage1", "cvp%d" % i, 2100.0)
	Partie.minute = 540.0
	await FinDeJournee.finir(car)
