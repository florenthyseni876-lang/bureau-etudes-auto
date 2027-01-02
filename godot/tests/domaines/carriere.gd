extends SuiteTests
## Tests du domaine « carriere » (lot 5) : postes, paie, prêts, journées (paie à la semaine, loyer, prêts, stage),
## société du garage (salaire, dividendes, impôt) identiques à la version web (tests/domaines/carriere_references.json,
## produit par carriere_references.js depuis le jeu web) ; parcours en jeu : apprenti au comptoir, promotion,
## entretien d'embauche chez Ventoux, reprise du Garage du Coin et cumul avec un emploi ailleurs, diplôme, sauvegarde.

const REFERENCES := "res://tests/domaines/carriere_references.json"
const REFERENCES_PATRON := "res://tests/domaines/patron_references.json"
const REFERENCES_EMPLOYES := "res://tests/domaines/employes_references.json"
const REFERENCES_CONCESSIONS := "res://tests/domaines/concessions_references.json"
const REFERENCES_NOIR := "res://tests/domaines/noir_references.json"

var _refs := {}
var _refs_patron := {}


func tests() -> Array:
	return [
		["Équipe sous les yeux du joueur : le pont redescend après une pièce du dessous ; pas de voiture sur un pont que la précédente n'a pas quitté", _test_pont_equipe],
		["Ingénieur au Centre technique : son objectif est sa promotion, pas une place de mécanicien", _test_but_ingenieur],
		["Postes, rémunération comparée et paie par voiture = web", _test_postes],
		["Prêts : plafonds, totaux et mensualités = web", _test_prets],
		["Quinze jours : paie à la semaine, prêt, stage = web", _test_jours],
		["Société du garage : salaire, dividendes, impôt = web", _test_societe],
		["Réglages du patron : prix, affluence, exigence, travaux acceptés, réputation = web", _test_reglages_patron],
		["Employés : CV tirés au même hasard, quinze matins (salaires, humeur, formation), plans de travail = web", _test_employes_web],
		["Suivi de gestion : registre, rentabilité, verdicts, tableau de bord = web", _test_gestion_web],
		["Concessions : prix neufs et d'occasion, fiches, catalogues, annonces du jour, parkings, reprises = web", _test_concessions_web],
		["Travail au noir : unité, prix, bruit des gestes, paiement, contrôle, mairie, jours = web", _test_noir_web],
		["Dix nuits dans la cour (vide, un travail par jour, voitures oubliées, flaques, bâche) : l'agacement de chaque matin = web", _test_dix_nuits],
		["Arnaques et honnêteté : risques, factures gonflées, découvertes, retenue, licenciement, amende = web", _test_arnaque_web],
		["Immobilier : achats, crédits, location, charges, prestige, reventes, voitures gardées = web", _test_immo_web],
		["Canapés et fauteuils : aucune face de couleurs différentes au même endroit (elles scintilleraient)", _test_assises],
		["Parcours : apprenti au comptoir, clients, promotion", _test_apprenti],
		["Premier client : l'objectif suit l'avancement, de l'attente au rendu", _test_premier_client],
		["Entretien d'embauche chez Ventoux (QCM), clients du nouveau garage", _test_ventoux],
		["Reprise du Garage du Coin, compte du garage, cumul avec un emploi ailleurs", _test_patron],
		["Premiers pas du patron : annonce, CV, entretien, pièces de l'équipe, compte à découvert ; revente confirmée", _test_premiers_pas_patron],
		["Patron, travail automatique : la pièce manquante est vraiment commandée et payée par le compte ; sans argent, le refus le dit", _test_auto_patron],
		["Objectif : une compétence qui ne démarre que par un stage le dit, et mène au centre de formation", _test_stage_obligatoire],
		["Buts du patron : ses objectifs finis, un autre garage, puis sa marque ; jamais un emploi", _test_buts_du_patron],
		["Heures sautées (nuit, long travail) : toutes comptent pour la voisine et les annonces d'occasion", _test_heures_sautees],
		["L'horloge qui tourne image par image : chaque minute compte pour l'équipe et la cour, comme un long travail ou une nuit", _test_minutes_une_a_une],
		["Un salarié répare et rend une voiture, à l'horloge du jeu, sans un geste du joueur", _test_salarie_seul],
		["Partie enregistrée avant la correction des minutes, relue : ni rattrapage, ni argent, salaire ou dépôt changé ; l'équipe reprend", _test_partie_ancienne],
		["Fondateur : l'objectif suit sa marque, au siège, jusqu'à la faillite", _test_but_du_fondateur],
		["Paie du fondateur : 4 000 € par semaine, 1 % du bénéfice plafonné et prélevé ; jamais de quoi causer une faillite ; partie relue", _test_paie_fondateur],
		["Recruter : le jeu prévient quand il n'y a plus de pont pour un salarié de plus, sans l'interdire", _test_manque_de_ponts],
		["Ma carrière : le joueur choisit son but, ou aucun ; enregistré ; un but atteint rend la main", _test_choisir_but],
		["Entretien d'embauche : quatre échanges, puis décider ou continuer ; toutes les questions du web restent, la règle d'embauche aussi", _test_entretien_court],
		["Patron : où est l'argent gagné, dit une seule fois, quand le compte garde une semaine de dépenses", _test_ou_est_l_argent],
		["Conseil de monter ses prix : clients repartis faute de place et notes bonnes ; jamais avec une note basse, une fois par période, avec l'endroit", _test_conseil_prix],
		["Patron, commande express du travail automatique : avant 17 h, coupée au bureau, trop tard ou trop chère", _test_express],
		["Essai et achat : la voiture à rejoindre est au repère, le temps restant et le crédit sont dits", _test_voiture_a_rejoindre],
		["Buts : celui qui est prêt passe devant et dit quoi faire ; démission et revente confirmées ; message devant la fenêtre", _test_buts],
		["Centre de formation : CAP par examen, stage ; sauvegarde de la carrière", _test_ecole],
		["Mon garage en jeu : clients aux prix du patron, réserve agrandie, réapprovisionnement, bilan, contrat", _test_mon_garage],
		["Employés en jeu : annonce, CV, entretien, embauche, voitures rendues par l'équipe, formation, licenciement", _test_employes_jeu],
		["Équipe : voiture en cours gardée au chargement, retour sous garantie, trajets sans traverser voitures ni poteaux", _test_equipe_suite],
		["Concession en jeu : essai, achat comptant puis à crédit, voiture livrée, occasion vendue retirée du parking", _test_concession_jeu],
		["Travail au noir en jeu : annonce, demande, rendez-vous, voiture dans la cour, chandelles, payé en liquide, dénonciation", _test_noir_jeu],
		["Facture arrondie en jeu : écran de rendu, client qui relit la facture, avertissement, licenciement, carnet", _test_arnaque_jeu],
		["Régions : magasin au comptoir (pièces, outils, ferraille), garage et occasions bâtis à l'approche", _test_regions],
		["Intérieurs : visite des dix logements, lit, coffre, bureau, commande livrée, voitures du garage, grille si loué, sauvegarde dedans", _test_logements],
		["Usines : visite avant l'achat, chaîne en marche, banc d'essai, nom de la marque, sortie", _test_usines],
		["Trente jours chez Brivio pendant que l'équipe du Garage du Coin travaille : paie, compte du garage, rentabilité ; contrat de flotte ; démission, revente", _test_cumul],
		["Mode administrateur : niveaux, argent, faire venir un travail et une panne, pièces, travail fini, téléportation", _test_admin],
		["Chez soi : logement acheté, ancienne voiture gardée puis reprise, nuit, coffre, garage à son compte, sauvegarde", _test_immo_jeu],
		["Mécanicien dès l'entretien niveau 3 : ancienne partie promue au chargement, une seule fois ; travaux à sa portée, chez Ventoux aussi", _test_promotion_niveau_3],
		["Stages obligatoires dits à temps : freinage dès qu'on est mécanicien (Ventoux), un soir, une fois ; moteur chez Ventoux (Aurèle), transmission chez Aurèle (Brivio)", _test_stages_a_temps],
		["Bilan au réveil : voitures, gains, grosses dépenses, niveaux ; rien d'une journée vide, deux lignes au plus, une seule fois, gardé dans la partie", _test_bilan_journee],
		["Conseils du soir du mécanicien : reprise sans le CAP, logement à louer, première voiture ; la banque proposée pour le CAP", _test_conseils_mecanicien],
		["À deux : l'objectif de l'hôte ne parle pas de la voiture dont l'ami s'occupe ; une pièce n'est citée qu'une fois", _test_objectif_a_deux],
		["Temps mort : toutes les voitures attendent une livraison, l'objectif dit d'aller chercher la pièce, remboursée ; sans argent, quoi faire ; rien le soir, à son compte, ni s'il reste du travail", _test_attente_piece],
		["Buts du patron seul après 14 jours, et de l'employé patron : ses garages aussi ; où il en est ; se payer quand la poche est vide ; pièce en attente malgré une voiture déposée ailleurs", _test_buts_cumul],
		["Bureau du patron : « Commander des pièces » s'ouvre avec ce qui manque aux voitures, prêt à commander ; « repartie » au féminin", _test_panier_patron],
		["Un pont réservé au patron qui travaille dans son garage : l'équipe garde les autres ; employé ailleurs, tous ; voiture déjà posée finie ; garage à un pont inchangé ; dit au recrutement", _test_pont_reserve],
		["Employé et patron : un client attend chez l'employeur, l'objectif y mène ; pas avec une voiture commencée ni une pièce en main ; retour aux buts de patron ; le comptoir du magasin conseillé seulement s'il fait gagner du temps", _test_client_employeur],
		["Épargner pour sa marque ou un autre garage : nom à 25 %, usine à 50 %, voiture à 75 %, garage à voir à la moitié de l'apport ; laissées de côté, elles ne cachent rien", _test_etapes_epargne],
		["Idées du soir, une fois les conseils dits : seulement ce qui est possible, une tous les quatre jours, à tour de rôle, jamais la même avant seize jours ; « Aucun but » les fait taire", _test_idees_du_soir],
		["Fonder sa marque avec la voiture déjà dessinée : reprise, ce que la marque ne sait pas fabriquer remplacé et dit ; page blanche au choix ; budget inchangé", _test_dessin_repris],
		["Le dernier pont libre, patron employé ailleurs avec une voiture déposée : l'équipe n'y prend que ce qu'elle finit avant 19 h ; sans dépôt, à son compte ou sous garantie, rien ne change", _test_dernier_pont],
		["Partie d'avant les deux règles : ingénieur déjà promu, mission en cours, salarié et voiture déposée ; tout est gardé, rien ne bloque, puis les règles s'appliquent", _test_ancienne_partie_regles],
		["Voiture d'un client de l'équipe : pas posée sur le pont pendant que le joueur manœuvre dans la cour ou le garage, 60 s au plus ; rien de perdu", _test_pas_devant_le_joueur],
	]


func _ref(cle: String) -> Variant:
	if _refs.is_empty():
		_refs = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	return _refs.get(cle)


static func _egal(a: float, b: float, tol: float = 0.005) -> bool:
	return absf(a - b) <= tol


func _car() -> Carriere:
	return jeu.get_meta("carriere")


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


## Répond au QCM affiché : bonnes réponses (ou toutes fausses).
func _repondre_qcm(juste: bool) -> int:
	var n := 0
	while Qcm.courant != null and n < 20:
		var q := Qcm.courant
		var a := int(q.items[q.i].a)
		q.repondre(a if juste else (a + 1) % 4, _panneau())
		n += 1
		await _images(1)
	return n


func _test_postes() -> Array:
	var car := _car()
	var ecarts: Array[String] = []
	var job := {"facture": 312.5, "mainOeuvre": 124.33}
	for r: Dictionary in _ref("postes"):
		car.embaucher(str(r.id))
		var e := car.employeur()
		for k: String in ["nom", "paie", "part", "sem", "mois", "niveauxAutorises", "loyer", "net", "rang"]:
			var w: Variant = r.employeur[k]
			var g: Variant = e[k]
			if k == "nom" and str(e.lieu) != "":      # écart voulu : le lieu n'est pas répété quand le titre le dit déjà
				w = str(w).replace("%s · %s" % [e.lieu, e.lieu], str(e.lieu))
			if (w is float or w is int) and not _egal(float(g), float(w)) or (w is String or w is bool) and g != w:
				ecarts.append("%s %s : %s ≠ %s" % [r.id, k, g, w])
		if str(e.zone) != str(r.employeur.zone) and not (e.zone == null and r.employeur.zone == null):
			ecarts.append("%s zone %s ≠ %s" % [r.id, e.zone, r.employeur.zone])
		var pi := ReglesCarriere.paie_info(str(r.id))
		for k: String in ["taux", "part", "sem", "partParHeure", "salaireParHeure", "totalParHeure", "parVoiture"]:
			if not _egal(float(pi.get(k, 0.0)), float(r.paieInfo[k]), 0.001):
				ecarts.append("%s paieInfo %s %.3f ≠ %.3f" % [r.id, k, float(pi.get(k, 0.0)), float(r.paieInfo[k])])
		var paie := ReglesAtelier.paie(job, e)
		if not _egal(paie, float(r.payFor)):
			ecarts.append("%s payFor %.2f ≠ %.2f" % [r.id, paie, float(r.payFor)])
	return [ecarts.is_empty(), "%d postes comparés (employeur, rémunération comparée, paie d'une voiture à 124,33 € de main-d'œuvre : apprenti 44 €, mécanicien 68 €, patron 313 €, Brivio 81 €) ; écarts : %s" % [
		(_ref("postes") as Array).size(), "aucun" if ecarts.is_empty() else "; ".join(ecarts.slice(0, 4))]]


func _test_prets() -> Array:
	var car := _car()
	var ecarts: Array[String] = []
	for r: Dictionary in _ref("prets"):
		car.embaucher(str(r.id))
		jeu.atelier.reputation = float(r.rep)
		car.c.loans = []
		if not _egal(car.pret_max() - car.du(), float(r.max)):
			ecarts.append("%s rep %s : plafond %.0f ≠ %.0f" % [r.id, r.rep, car.pret_max(), float(r.max)])
	car.embaucher("brivio")
	jeu.atelier.reputation = 100.0
	for w: Dictionary in _ref("totaux"):
		car.c.loans = []
		var argent0 := Partie.argent
		car.emprunter(float(w.x))
		var l: Dictionary = car.c.loans[0]
		for k: String in ["rest", "per", "n"]:
			if not _egal(float(l[k]), float(w[k])):
				ecarts.append("prêt %s %s %.0f ≠ %.0f" % [w.x, k, float(l[k]), float(w[k])])
		if not _egal(Partie.argent - argent0, float(w.x)):
			ecarts.append("prêt %s non versé" % w.x)
	return [ecarts.is_empty(), "plafonds (mécanicien sans réputation 17 000 €, Brivio réputation 80 : 153 000 €) et 5 prêts de 1 000 à 100 000 € (total, par jour, durée) ; écarts : %s" % ["aucun" if ecarts.is_empty() else "; ".join(ecarts)]]


func _test_jours() -> Array:
	var car := _car()
	jeu.atelier.reputation = 100.0
	jeu.atelier.xp = {}
	car.c.loans = []
	car.c.coin = true
	car.societe("garage1")
	Partie.jour = 3
	car.embaucher("ventoux")
	car.emprunter(3000.0)
	car.c.form = {"type": "stage", "id": "stage_freinage", "comp": "freinage", "xp": 120, "fin": 6}
	var ecarts: Array[String] = []
	var bilan: Array[String] = []
	for r: Dictionary in _ref("jours"):
		var argent0 := Partie.argent
		Partie.jour = int(r.jour)
		car.nouveau_jour(int(r.jour))
		var delta := Partie.argent - argent0
		var reste := float(car.c.loans[0].rest) if not (car.c.loans as Array).is_empty() else 0.0
		bilan.append("j%d %+d" % [int(r.jour), int(delta)])
		if not _egal(delta, float(r.delta)) or not _egal(reste, float(r.reste)) or not _egal(float(jeu.atelier.xp.get("freinage", 0.0)), float(r.xp_freinage)) or int(car.c.payFrom) != int(r.payFrom):
			ecarts.append("jour %d : %.2f / reste %.0f / xp %s / payé depuis %d (web %.2f / %.0f / %s / %d)" % [int(r.jour), delta, reste, jeu.atelier.xp.get("freinage", 0), int(car.c.payFrom), float(r.delta), float(r.reste), r.xp_freinage, int(r.payFrom)])
	var loyer := float((car.c.soc.garage1 as Dictionary).ex.ch)
	return [ecarts.is_empty() and _egal(loyer, 120.0 * 13.0), "embauché chez Ventoux au jour 3, prêt de 3 000 €, stage de freinage : %s ; loyer du Garage du Coin payé par son compte : %s ; écarts : %s" % [
		" ".join(bilan), Partie.euros(loyer), "aucun" if ecarts.is_empty() else "; ".join(ecarts.slice(0, 3))]]


func _test_societe() -> Array:
	var etapes: Array = (_ref("societe") as Dictionary).etapes
	var s := Societe.creer("garage1", "Garage du Coin", 20)
	Societe.op(s, 500.0, "Apport pour les premières pièces", "cap")
	Societe.op(s, 8000.0, "Voitures rendues", "ca")
	Societe.op(s, -2150.4, "Pièces", "ch")
	Societe.fixer_salaire(s, 1500.0)
	var argent0 := Partie.argent
	var web0 := float(etapes[0].argent)
	var ecarts: Array[String] = []
	var verifier := func(i: int) -> void:
		var w: Dictionary = etapes[i]
		var d := Societe.distribuable(s)
		if not _egal(float(s.compte), float(w.compte)) or not _egal(float(s.ex.ca), float(w.ca)) or not _egal(float(s.ex.ch), float(w.ch)) \
				or not _egal(Partie.argent - argent0, float(w.argent) - web0) or not _egal(float(d.dist), float(w.dist.dist)) or not _egal(float(d.is), float(w.dist.is)):
			ecarts.append("%s : compte %.2f, ca %.2f, ch %.2f, argent %+.2f, distribuable %.2f (web %.2f, %.2f, %.2f, %+.2f, %.2f)" % [w.quoi, float(s.compte), float(s.ex.ca), float(s.ex.ch),
				Partie.argent - argent0, float(d.dist), float(w.compte), float(w.ca), float(w.ch), float(w.argent) - web0, float(w.dist.dist)])
	verifier.call(0)
	for d in range(21, 51):
		Societe.jour_suivant(s, d)
	verifier.call(1)
	Societe.dividendes(s, 1000.0)
	verifier.call(2)
	Societe.op(s, 60000.0, "Grosse année", "ca")
	Societe.jour_suivant(s, 380)
	verifier.call(3)
	var b: Dictionary = (s.bilans as Array)[-1] if not (s.bilans as Array).is_empty() else {}
	return [ecarts.is_empty(), "salaire 1 500 € brut (coût 2 175 €, net 1 170 €), dividendes 1 000 € (net 700 €), exercice clos : bénéfice %s, impôt %s ; compte final %s ; écarts : %s" % [
		Partie.euros(float(b.get("benefice", 0))), Partie.euros(float(b.get("is", 0))), Partie.euros(float(s.compte)), "aucun" if ecarts.is_empty() else "; ".join(ecarts)]]


## Nouvelle partie : sans emploi, aucun client n'arrive ; au comptoir, « Devenir apprenti » ; les clients arrivent alors,
## avec des travaux de niveau 2 au plus ; 6 voitures et l'entretien au niveau 3 font de l'apprenti un mécanicien.
func _test_apprenti() -> Array:
	var car := _car()
	var a := jeu.atelier
	a.arrivees_automatiques = true
	a.prochain["garage1"] = 0.0
	Partie.temps_fige = false
	await _images(90)
	var aucun: bool = a.ordres.is_empty() and car.employeur().id == "aucun"
	Partie.temps_fige = true
	var tuto := str(car.tutoriel().get("titre", ""))
	Partie.argent = Partie.ARGENT_DEPART
	PanneauxAtelier.comptoir(a, "garage1")
	await _images(2)
	# premier jour : on vient se faire embaucher, pas refaire sa voiture pour 900 €
	var rien_a_payer: bool = not _panneau().boutons().any(func(b: Button) -> bool: return "€" in b.text)
	var embauche: bool = rien_a_payer and _panneau().appuyer("Devenir apprenti") and car.c.emp == "apprenti"
	Interface.fermer_tout()
	a.prochain["garage1"] = 0.0
	Partie.temps_fige = false
	var t0 := Time.get_ticks_msec()               # il arrive dès que sa voiture est calculée
	while a.ordres.is_empty() and Time.get_ticks_msec() - t0 < 60000:
		await _images(1)
	Partie.temps_fige = true
	var arrive := not a.ordres.is_empty()
	var niveau_ok := arrive and (a.ordres[0].ordre as Array).all(func(id: String) -> bool: return int(Catalogues.piece(id).niv) <= 2)
	car.c.stats.jobs = 5
	a.xp["entretien"] = ReglesCarriere.xp_niveau(3) - 1.0
	car.c.stats.jobs = 9
	var trop_tot := car.verifier_promotion()
	car.c.stats.jobs = 5
	a.xp["entretien"] = ReglesCarriere.xp_niveau(3)
	car.voiture_rendue({"travaux": ["huile", "filtre_huile"], "part": 13.0})
	var promu: bool = car.c.emp == "meca" and int(car.c.stats.vid) == 1
	var ok: bool = aucun and tuto.begins_with("Présentez-vous") and embauche and arrive and niveau_ok and promu and not trop_tot
	return [ok, "sans emploi : pas de client (%s), objectif « %s » ; comptoir → apprenti : %s ; un client arrive (%s, %s) ; 6 voitures et entretien 3 → mécanicien : %s" % [
		aucun, tuto, embauche, a.ordres[0].nom if arrive else "-", "niveau ≤ 2" if niveau_ok else "niveau trop élevé", promu]]


## L'objectif du débutant change à chaque étape du premier travail (js/42 firstJobStep).
func _test_premier_client() -> Array:
	var car := _car()
	var a := jeu.atelier
	a.gestes_detailles = false
	car.embaucher("apprenti")
	var vus: Array[String] = []
	var voir := func() -> void: vus.append(str(car.tutoriel().titre))
	voir.call()                                                        # personne
	var o := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "p208", "rend": false})
	voir.call()                                                        # au comptoir
	a.accepter(o)
	while a.stock.prendre("garage1", "plaq_av"):
		pass
	voir.call()                                                        # rupture
	var aide_rupture := str(car.tutoriel().aide)
	a.stock.commander("garage1", {"plaq_av": 1}, "next", "emp", a.t_abs())
	var pont: PontElevateur = a.garages["garage1"].ponts[0]
	voir.call()                                                        # commandée : on avance
	a.stock.ajouter("garage1", "plaq_av", 1)
	voir.call()                                                        # à l'étagère
	a.prendre_besoins("garage1")
	voir.call()                                                        # à monter sur le pont
	var v := a.voiture_de(o)
	var cour := v.global_position
	var cap := v.physique.ry
	v.placer(pont.global_position, pont.global_rotation.y)
	await _images(3)
	voir.call()                                                        # à réparer
	o.done["plaq_av"] = 1
	o.st.capot = 1
	voir.call()                                                        # à refermer
	o.st.capot = 0
	v.placer(cour, cap)
	await _images(3)
	voir.call()                                                        # à rendre
	a.rendre(o)
	Interface.fermer_tout()
	voir.call()                                                        # objectif suivant
	var attendu: Array[String] = ["Attendez votre premier client", "Accueillez votre premier client", "Pièce en rupture : commandez-la", "Montez la voiture sur le pont",
		"Prenez les pièces neuves à l'étagère", "Montez la voiture sur le pont", "Réparez la voiture", "Refermez tout et ramenez la voiture dans la cour",
		"Rendez la voiture au client", "Faites votre première vidange"]
	return [vus == attendu and "plaquettes" in aide_rupture, " → ".join(vus) + " ; rupture : « %s »" % aide_rupture]


## Chez Ventoux : candidature grisée tant que les conditions manquent ; avec elles, entretien de 5 questions ; raté →
## revenir dans 3 jours ; réussi → embauché, et les clients arrivent désormais à Ventoux (88 €/h).
func _test_ventoux() -> Array:
	var car := _car()
	var a := jeu.atelier
	car.embaucher("meca")
	PanneauxAtelier.presentation_garage(a, "garage2")
	var grise := not _panneau().appuyer("Passer l'entretien d'embauche")
	Interface.fermer_tout()
	a.xp = {"entretien": ReglesCarriere.xp_niveau(4) - 1.0, "freinage": ReglesCarriere.xp_niveau(3) - 1.0}      # niveaux 3 et 2 : il faut 4 et 3
	a.reputation = 40.0
	car.c.dipl["cap"] = 1
	PanneauxAtelier.presentation_garage(a, "garage2")
	grise = grise and "Entretien : niveau 4" in MotsBE.lu(_panneau()) and "Freinage : niveau 3" in MotsBE.lu(_panneau())
	grise = grise and not _panneau().appuyer("Passer l'entretien d'embauche")
	Interface.fermer_tout()
	for manque: String in ["entretien", "freinage"]:      # un seul des deux ne suffit pas
		a.xp = {"entretien": ReglesCarriere.xp_niveau(4), "freinage": ReglesCarriere.xp_niveau(3)}
		a.xp[manque] -= 1.0
		PanneauxAtelier.presentation_garage(a, "garage2")
		grise = grise and not _panneau().appuyer("Passer l'entretien d'embauche")
		Interface.fermer_tout()
	a.xp = {"entretien": ReglesCarriere.xp_niveau(4), "freinage": ReglesCarriere.xp_niveau(3)}
	PanneauxAtelier.presentation_garage(a, "garage2")
	var lance := _panneau().appuyer("Passer l'entretien d'embauche")
	await _images(2)
	var n1 := await _repondre_qcm(false)
	var refuse: bool = car.c.emp == "meca" and int(car.c.refus.get("ventoux", 0)) == Partie.jour + 3
	Interface.fermer_tout()
	car.c.refus.erase("ventoux")
	PanneauxAtelier.presentation_garage(a, "garage2")
	_panneau().appuyer("Passer l'entretien d'embauche")
	await _images(2)
	var n2 := await _repondre_qcm(true)
	var embauche: bool = car.c.emp == "ventoux" and _panneau() != null and _panneau().titre == "Embauché !"
	Interface.fermer_tout()
	var o := a.faire_venir_client(true, {"tpl": "vidange"})
	var ok: bool = grise and lance and n1 == 5 and refuse and n2 == 5 and embauche and o.zone == "garage2" and float(o.taux) == 88.0
	return [ok, "conditions manquantes : entretien grisé (%s) ; 5 mauvaises réponses → refusé, revenir dans 3 jours (%s) ; 5 bonnes → embauché (%s) ; client à %s, %s/h" % [
		grise, refuse, embauche, o.get("zone", "?"), Partie.euros(float(o.get("taux", 0)))]]


## Mécanicien, réputation 25, entretien 4, moteur 3 : reprise du Garage du Coin au comptoir (1 300 € + 500 € de réserve
## versés au compte du garage). Une voiture rendue est encaissée par le compte (toute la facture) ; le loyer est payé par
## le compte. Embauché ailleurs, il reste propriétaire ; il peut revenir travailler dans son garage ou revendre le fonds.
func _test_patron() -> Array:
	var car := _car()
	var a := jeu.atelier
	car.embaucher("meca")
	a.reputation = 25.0
	a.xp = {"entretien": 450.0, "moteur": 200.0, "freinage": 60.0}
	Partie.argent = 2000.0
	PanneauxAtelier.comptoir(a, "garage1")
	var repris: bool = _panneau().boutons().any(func(b: Button) -> bool: return b.text.begins_with("Reprendre le garage") and not b.disabled)
	for b: Button in _panneau().boutons():
		if b.text.begins_with("Reprendre le garage"):
			b.pressed.emit()
			break
	Interface.fermer_tout()
	var s: Dictionary = car.c.soc.get("garage1", {})
	var patron: bool = repris and car.c.emp == "patron" and car.c.coin and _egal(Partie.argent, 200.0) and _egal(float(s.get("compte", 0.0)), 500.0)
	# une voiture rendue : toute la facture va au compte du garage
	a.gestes_detailles = false
	var o := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "p208", "rend": false})
	a.accepter(o)
	o.done["plaq_av"] = 1
	o.promis = 1e9
	var job := a.rendre(o)
	Interface.fermer_tout()
	var encaisse: bool = not job.is_empty() and _egal(float(s.compte), 500.0 + float(job.pay)) and _egal(Partie.argent, 200.0) and _egal(float(job.part), ReglesAtelier.rond(float(job.facture)))
	var compte0 := float(s.compte)
	Partie.jour += 1
	car.nouveau_jour(Partie.jour)
	var loyer := _egal(compte0 - float(s.compte), 120.0)
	# cumul : employé chez Ventoux, toujours propriétaire du Garage du Coin
	car.embaucher("ventoux")
	var cumul := car.possede("garage1") and car.garages_possedes() == ["garage1"] and car.societe_active() == ""
	PanneauxAtelier.comptoir(a, "garage1")
	var retour: bool = _panneau().appuyer("Travailler dans mon garage") and car.c.emp == "ventoux"      # on dit d'abord ce que l'on quitte
	retour = _panneau().appuyer("Travailler dans mon garage") and retour and car.c.emp == "patron"
	Interface.fermer_tout()
	var argent1 := Partie.argent
	var reste := float(s.compte)
	car.revendre_garage()
	var revendu: bool = not car.c.coin and _egal(Partie.argent - argent1, reste + 780.0) and car.c.emp == "meca"
	var ok: bool = patron and encaisse and loyer and cumul and retour and revendu
	return [ok, "reprise : %s (compte 500 €, il vous reste %s) ; plaquettes rendues : %s encaissés par le compte (%s) ; loyer 120 € payé par le compte : %s ; chez Ventoux et propriétaire : %s ; retour au garage : %s ; revente : +%s (compte + 780 €), redevenu mécanicien : %s" % [
		patron, Partie.euros(200.0), Partie.euros(float(job.get("pay", 0))), encaisse, loyer, cumul, retour, Partie.euros(reste + 780.0), revendu]]


## L'objectif du patron suit le recrutement, jusqu'à la commande du soir ; revendre le fonds se confirme.
func _test_premiers_pas_patron() -> Array:
	var car := _car()
	car.employes.lire({})
	car.c.equipe = car.employes.etat
	car = _devenir_patron()
	var eq := car.employes
	var z := "garage1"
	var s := car.societe(z)
	s.compte = 500.0
	s.ex.debut = Partie.jour
	jeu.atelier.stats.rendues = 20
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 10}, true)
	var t := func() -> String: return str(car.objectif_courant().get("titre", ""))
	var vus := [t.call()]
	eq.publier(z, "mecanicien", 2100.0)
	vus.append(t.call())
	eq.arrivees(z, 2)
	vus.append(t.call())
	var cv: Dictionary = eq.G(z).cv[0]
	var r: Dictionary = eq.convoquer(z, str(cv.id), jeu.atelier.t_abs() + 60.0).rdv
	vus.append(t.call())
	r.etat = "arrive"
	vus.append(t.call())
	eq.embaucher(z, str(cv.id), 2100.0)
	var seul: String = t.call()                         # il y travaille : il commande lui-même
	car.embaucher("ventoux")
	vus.append(t.call())
	car.patron.suivre_courantes(z, 1, 3)
	var apres: String = t.call()
	s.compte = -50.0
	vus.append(t.call())
	s.compte = 500.0
	var attendus := ["Recrutez", "Attendez les premiers CV", "Convoquez", "Entretien avec", str(cv.nom), "Faites livrer", "Renflouez"]
	var suite := vus.size() == attendus.size()
	for i in mini(vus.size(), attendus.size()):
		suite = suite and str(vus[i]).begins_with(attendus[i])
	var lignes := str(PremiersPasPatron.en_ce_moment(car, z))
	var dit := "Ventoux" in lignes and str(cv.nom) in lignes and "19 h" in lignes
	PanneauxAtelier.comptoir(jeu.atelier, z)
	for b: Button in _panneau().boutons():
		if b.text.begins_with("Revendre le garage"):
			b.pressed.emit()
			break
	var demande: bool = car.c.coin and _panneau().titre.begins_with("Revendre")
	_panneau().appuyer("Annuler")
	var garde: bool = car.c.coin
	Interface.fermer_tout()
	return [suite and not seul.begins_with("Faites livrer") and not apres.begins_with("Faites livrer") and dit and demande and garde,
		"étapes : %s ; patron au garage : « %s » ; ensuite : « %s » ; qui fait quoi : %s ; revente confirmée : %s, gardée : %s" % [vus, seul, apres, dit, demande, garde]]


func _test_auto_patron() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var z := "garage1"
	var s := car.societe(z)
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
	a.stock.cmd.clear()
	var essai := func(compte: float) -> Array:
		s.compte = compte
		var o := a.faire_venir_client(true, {"travaux": ["alternateur", "demarreur"], "mdl": "clio4", "rend": false})
		for id: String in ["alternateur", "demarreur"]:
			(a.stock.lieux.get(z, {}) as Dictionary).erase(id)
		var r := a.travail_auto(o, false)
		var l := [r, a.stock.en_commande(z, "alternateur"), float(s.compte), o]
		return l
	var pauvre: Array = essai.call(5.0)
	a._fin_client(pauvre[3])
	var riche: Array = essai.call(2000.0)
	var o: Dictionary = riche[3]
	a.stock.livrer(float(o.attendLivraison) + 1.0)
	Partie.jour += 1
	var fini: String = a.travail_auto(o, false)
	var ok: bool = "impossible" in str(pauvre[0]) and int(pauvre[1]) == 0 and _egal(float(pauvre[2]), 5.0) \
		and "Commandées" in str(riche[0]) and int(riche[1]) == 1 and a.stock.cmd.is_empty() and float(riche[2]) < 2000.0 and fini == "" and o.done.has("alternateur")
	# commande du soir : elle part même si l'horloge saute 19 h (long travail, nuit), et une seule fois
	a.stock.cmd.clear()
	while a.stock.qte(z, "huile") > 0:
		a.stock.prendre(z, "huile")
	s.compte = 2000.0
	car.patron.G(z).auto = {"on": true, "ids": {"huile": [1, 3]}, "budget": 400}
	Partie.minute = 1100.0
	car.patron.surveiller_heure()
	var avant: int = a.stock.en_commande(z, "huile")
	Partie.jour += 1
	Partie.minute = 1.0
	car.patron.nouveau_jour(Partie.jour)
	car.patron.nouveau_jour(Partie.jour)
	var soir: bool = avant == 0 and a.stock.en_commande(z, "huile") == 3 and int(a.stock.commandes(z)[0].due) == Partie.jour * 1440 + 540
	ok = ok and soir
	return [ok, "commande du soir gardée malgré le saut d'horloge : " + str(soir) + " ; 5 € au compte : « %s » ; 2 000 € : « %s », compte %s ; après la livraison : %s" % [pauvre[0], riche[0], Partie.euros(float(riche[2])), "réparée" if fini == "" else fini]]


func _test_entretien_court() -> Array:
	var car := _devenir_patron()
	var eq := car.employes
	var z := "garage1"
	var r := {}
	var passer := func(suite: bool) -> Dictionary:
		var c := ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.9, "cve%d" % int(suite), Partie.jour)
		eq.G(z).cv.append(c)
		var rdv := {"id": "r%d" % int(suite), "cv": c.id, "etat": "arrive", "due": 0.0, "arr": car.jeu.atelier.t_abs()}
		eq.G(z).rdv.append(rdv)
		var iv := Entretien.ouvrir(eq, z, rdv)
		var vues := []
		var t0 := Partie.minute
		for k in 12:
			if iv.nom_etape() == "conclusion":
				if not (suite and iv.peut_continuer()):
					break
				iv.continuer()
			vues.append(iv.nom_etape())
			iv.choisir(0)
		return {"iv": iv, "vues": vues, "t": Partie.minute - t0, "c": c}
	eq.cfg.ailleurs = 0.0
	var court: Dictionary = passer.call(false)
	r.quatre = court.vues == ["accueil", "tech0", "tech1", "salaire"] and court.iv.offre == float(court.c.pret) and absf(court.t - 20.0) < 0.5
	r.embauche = court.iv.conclure("hire").embauche
	var long: Dictionary = passer.call(true)
	r.tout = long.vues == ["accueil", "tech0", "tech1", "salaire", "parcours", "situation", "motivation"] and not long.iv.peut_continuer()
	# la fenêtre : décider d'abord, « Continuer l'entretien » ensuite, une seule fois ; l'offre faite reste
	var c3 := ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.9, "cve3", Partie.jour)
	eq.G(z).cv.append(c3)
	var rdv3 := {"id": "r3", "cv": c3.id, "etat": "arrive", "due": 0.0, "arr": car.jeu.atelier.t_abs()}
	eq.G(z).rdv.append(rdv3)
	var iv3 := Entretien.ouvrir(eq, z, rdv3)
	for k in 4:
		iv3.choisir(0)
	PanneauxEmployes.entretien(car, iv3)
	var lu := MotsBE.lu(_panneau())
	r.fenetre = "« Je vous embauche à %s" % Partie.euros(float(c3.pret)) in lu and "à vous de décider" in lu and _panneau().appuyer("Continuer l'entretien (parcours, mise en situation, motivation)")
	await _images(2)
	r.suite = iv3.nom_etape() == "parcours" and "échange 5 / 7" in MotsBE.lu(_panneau())
	for k in 3:
		iv3.choisir(0)
	iv3.fini = true
	Interface.fermer_tout()
	r.offre = iv3.offre == float(c3.pret)
	eq.lire({})
	car.c.equipe = eq.etat
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_ou_est_l_argent() -> Array:
	var car := _devenir_patron()
	var s := car.societe("garage1")
	var r := {}
	s.erase("verser_dit")
	Partie.argent = 400.0                 # loin des 100 € où l'objectif « Versez-vous de l'argent » apparaît
	s.ex.ca = 3000.0
	s.ex.ch = 1000.0
	s.ex.div = 0.0
	s.compte = 900.0
	r.trop_tot = PremiersPasPatron.ou_est_l_argent(car) == ""          # 840 € de loyer par semaine à garder
	s.compte = 1500.0
	r.montant = PremiersPasPatron.sans_risque(car, "garage1") == 660.0
	Interface.effacer_notifications()
	Partie.minute = 1320.0
	r.dormi = car.immo.dormir("appart")
	r.dit = " ".join(Interface.notifications_visibles()).contains("pas dans votre poche")
	s.compte = 1500.0
	r.une_fois = PremiersPasPatron.ou_est_l_argent(car) == "" and JSON.parse_string(JSON.stringify(s)).verser_dit == true
	PanneauxCarriere.compte_garage(car, "garage1")
	r.bouton = _panneau().appuyer("Verser %s, garder une semaine de dépenses" % Partie.euros(660.0))
	r.reste = _egal(float(s.compte), 840.0) and Partie.argent > 400.0
	Interface.fermer_tout()
	Interface.effacer_notifications()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; compte %s" % [r, Partie.euros(float(s.compte))]]


func _test_conseil_prix() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var z := "garage1"
	var r := {}
	Partie.jour = 20
	Partie.minute = 1200.0
	var g: Dictionary = car.gestion.G(z)
	var noter := func(l: Array) -> void:
		g.reg = l.map(func(n: int) -> Dictionary: return {"n": n, "id": "e", "d": Partie.jour, "h": 600.0, "client": "Essai", "voiture": "Essai", "an": 2018, "plaque": "", "km": 1000, "lib": "Vidange", "cat": "entretien", "travaux": ["huile"],
			"qui": Gestion.MOI, "min": 60.0, "sejour": 90.0, "retard": 0.0, "facture": 80.0, "encaisse": 80.0, "pieces": 30.0, "mo": 50.0, "achat": 20.0, "marge": 60.0, "note": n, "manque": [], "inut": [], "err": null,
			"nonResolu": false, "garantie": null, "acc": null, "retour": null})
	noter.call([5, 5, 4, 5, 4])
	car.patron.G(z).rep = 60.0
	r.sans_perte = not car.patron.peut_monter_ses_prix(z)
	# trois clients qui patientent trop : la vraie file d'attente
	a.arrivees_automatiques = true
	Partie.minute = 700.0
	for i in 3:
		a.file.append({"client": "M. Essai %d" % i, "ot": a.t_ouvert() - ReglesAtelier.PATIENCE - 5.0, "zone": z, "warn": true})
	a._minute()
	a.arrivees_automatiques = false
	r.comptes = int(car.gestion.J(z, 20).get("perdus", 0)) == 3 and car.patron.peut_monter_ses_prix(z)
	# sous 60 points de réputation, tout le reste étant bon, le conseil se tait : il ferait retomber les étoiles
	car.patron.G(z).rep = 59.9
	r.peu_d_etoiles = not car.patron.peut_monter_ses_prix(z) and car.patron.conseil_des_prix() == ""
	car.patron.G(z).rep = 60.0
	noter.call([5, 5, 3, 5, 5])
	r.note_basse = not car.patron.peut_monter_ses_prix(z) and car.patron.conseil_des_prix() == ""
	noter.call([5, 5, 5, 5])
	r.trop_peu = not car.patron.peut_monter_ses_prix(z)
	noter.call([3, 5, 5, 4, 5, 4])
	Interface.effacer_notifications()
	Partie.minute = 1320.0
	r.dormi = car.immo.dormir("appart")
	r.au_reveil = " ".join(Interface.notifications_visibles()).contains("monter vos prix")
	var lu := MotsBE.lu(PanneauxEmployes.bureau(car, z))
	r.au_bureau = "Vous pouvez monter vos prix" in lu
	_panneau().appuyer("Changer mes prix")
	r.endroit = "Taux horaire" in MotsBE.lu(_panneau())
	Interface.fermer_tout()
	Interface.effacer_notifications()
	r.une_fois = car.patron.conseil_des_prix() == ""
	car.patron.fixer_prix(z, car.patron.taux_base(z) * 1.2, null)
	r.deja_cher = not "monter vos prix" in MotsBE.lu(PanneauxEmployes.bureau(car, z))
	Interface.fermer_tout()
	car.patron.fixer_prix(z, car.patron.taux_base(z), null)
	Partie.jour += Patron.CONSEIL_VU
	r.plus_au_bureau = not car.patron.conseil_au_bureau(z)
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_express() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var z := "garage1"
	var s := car.societe(z)
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
	var r := {}
	var dits := []
	var prix := StockAtelier.prix_web("alternateur")
	var deux := prix + StockAtelier.prix_web("batterie")
	var regler := func(oui: bool) -> void:
		if car.patron.express(z) != oui:
			PanneauxEmployes.bureau(car, z)
			_panneau().appuyer("Commande express : %s" % ("non" if oui else "oui"))
			Interface.fermer_tout()
	# [cas, heure, compte, réglage, pièces, mode attendu (« » : rien), prix des pièces, ce que dit le message, ce qu'il ne dit pas]
	var ex := "en express (%s de port), livraison aujourd'hui à 11 h 30." % Partie.euros(18.0)
	var no := "en livraison normale (%s de port), livraison demain à 9 h. Pas d'express : " % Partie.euros(6.0)
	for x: Array in [
		["express", 600.0, 1000.0, true, ["alternateur"], "express", prix, "Commandée " + ex, "Pas d'express"],
		["deux_pieces", 600.0, 1000.0, true, ["alternateur", "batterie"], "express", deux, "Commandées " + ex, "Pas d'express"],
		["coupee", 600.0, 1000.0, false, ["alternateur"], "next", prix, "Commandée, livraison demain à 9 h.", "xpress"],
		["dix_sept_heures", 1020.0, 1000.0, true, ["alternateur"], "express", prix, "aujourd'hui à 18 h 30", "Pas d'express"],
		["trop_tard", 1021.0, 1000.0, true, ["alternateur"], "next", prix, no + "il est plus de 17 h.", "Impossible"],
		["trop_chere", 600.0, prix + 10.0, true, ["alternateur"], "next", prix, no + "il manque %s (compte du garage)." % Partie.euros(8.0), "Impossible"],
		["rien", 600.0, prix, true, ["alternateur"], "", 0.0, "Commande impossible : Il manque %s (compte du garage)." % Partie.euros(6.0), "Commandée"]]:
		a.stock.cmd.clear()
		for id: String in ["alternateur", "batterie"]:
			while a.stock.qte(z, id) > 0:
				a.stock.prendre(z, id)
		Partie.minute = x[1]
		s.compte = x[2]
		regler.call(x[3])
		var o := a.faire_venir_client(true, {"travaux": x[4], "mdl": "clio4", "rend": false})
		var dit := a.travail_auto(o, false)
		var cmd := a.stock.commandes(z)
		var ok: bool = str(x[7]) in dit and not str(x[8]) in dit
		if x[5] == "":
			ok = ok and cmd.is_empty() and _egal(float(s.compte), x[2])
		else:                                   # un seul envoi, un seul port, toutes les pièces dedans
			ok = ok and cmd.size() == 1 and cmd[0].mode == x[5] and (cmd[0].items as Dictionary).size() == (x[4] as Array).size() \
				and _egal(float(x[2]) - float(s.compte), float(x[6]) + StockAtelier.frais(x[5])) and int(o.attendLivraison) == int(cmd[0].due)
			var reste := float(s.compte)
			a.travail_auto(o, false)            # redemandé pendant l'attente : rien n'est racheté
			ok = ok and a.stock.commandes(z).size() == 1 and _egal(float(s.compte), reste)
		r[x[0]] = ok
		if not ok:
			dits.append("%s : %s %s" % [x[0], dit, cmd])
		a._fin_client(o)
	a.stock.cmd.clear()
	# enregistré avec la partie ; oui pour une partie commencée avant ce réglage ; le prix, le délai et l'heure limite sont écrits
	regler.call(false)
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.patron.ecrire()))
	car.patron.lire({})
	car.patron.lire(d)
	r.enregistre = not car.patron.express(z)
	(d.g[z] as Dictionary).erase("express")
	car.patron.lire(d)
	r.partie_d_avant = car.patron.express(z)
	car.c.pat = car.patron.etat
	PanneauxEmployes.bureau(car, z)
	await _images(3)
	var textes := " ".join(_panneau().find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)) + " ".join(_panneau().find_children("*", "RichTextLabel", true, false).map(func(l: RichTextLabel) -> String: return l.get_parsed_text()))
	r.texte = [Partie.euros(18.0), "1 h 30", "17 h"].all(func(m: String) -> bool: return m in textes)
	Interface.fermer_tout()
	return [r.values().all(func(b: bool) -> bool: return b), "%s %s" % [r, dits]]


## Moteur, freinage, transmission : aucun client n'en confie au niveau 1. L'objectif le dit et mène au centre de formation.
func _test_stage_obligatoire() -> Array:
	var car := _car()
	var a := jeu.atelier
	var r := {}
	r.trois = ReglesAtelier.competences().filter(car.stage_obligatoire).size() == 3
	for k: String in ["moteur", "freinage", "transmission"]:
		r[k] = car.stage_obligatoire(k)
	car.embaucher("meca")
	car.c.everMeca = true
	car.c.dipl["cap"] = 1
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 20}, true)
	a.reputation = 30.0
	a.xp["entretien"] = ReglesCarriere.xp_niveau(4) + 1.0
	Partie.argent = 100.0
	var pauvre := car.objectif_courant()
	r.dit = str(pauvre.aide).begins_with("Moteur : niveau 3 (vous : 1) — le premier niveau s'apprend en stage, au centre de formation (250,00")
	r.sans_argent = pauvre.zone == "garage1"
	Partie.argent = 400.0
	r.mene = car.objectif_courant().zone == "ecole"
	r.inscrit = car.inscrire_stage("moteur") == ""
	r.en_cours = "stage en cours, fini au jour %d" % (Partie.jour + 2) in str(car.objectif_courant().aide) and car.objectif_courant().zone == "garage1"
	Partie.jour += 2
	car.nouveau_jour(Partie.jour)
	r.apres = car.niveau("moteur") == 2 and not car.stage_obligatoire("moteur") and str(car.objectif_courant().aide).begins_with("Moteur : niveau 3 (vous : 2)\n")
	# et les clients en confient alors
	var venus := 0
	for i in 60:
		var t := ReglesAtelier.choisir_travail({"employeur": car.employeur(), "niveaux": car.niveau, "rendues": 20, "vidange_vue": true, "pannes": false}, {}, "clio4", a._rng)
		if (t.ordre as Array).any(func(id: String) -> bool: return Catalogues.piece(id).comp == "moteur"):
			venus += 1
	r.clients = venus > 0
	# il ne manque plus que l'argent : la banque, si elle peut prêter assez
	a.xp["moteur"] = ReglesCarriere.xp_niveau(3) + 1.0
	Partie.argent = 900.0
	var o := car.objectif_courant()
	r.banque = o.zone == "banque" and str(o.aide).ends_with("la banque peut vous prêter %s" % Partie.euros(1000.0)) and car.pret_utile(900.0) == 1000.0
	r.plafond = car.pret_utile(500000.0) == 0.0
	r.repris = car.emprunter(1000.0) and car.objectif_courant().zone == "garage1" and car.reprendre_garage() == ""
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %d demandes de moteur sur 60 après le stage" % [r, venus]]


## Patron qui a fini les objectifs de son garage : le but suivant est un autre garage, jamais un emploi.
func _test_buts_du_patron() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var r := {}
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 20}, true)
	car.societe("garage1").ex.debut = Partie.jour - 20      # assez ancien : on ne lui parle plus de recruter
	var salarie := func(z: String) -> void:             # un garage sans personne demande d'abord un salarié
		var cv := ReglesEmployes.cv(car.employes.rnd, z, "mecanicien", 0.5, "cvb_" + z, Partie.jour)
		car.employes.G(z).cv.append(cv)
		car.employes.embaucher(z, "cvb_" + z, 2100.0)
		car.patron.G(z).auto.on = true
	var g := car.patron.G("garage1")
	g.obj = {}
	for x: Dictionary in Patron.OBJECTIFS:
		g.obj[x.id] = 1
	a.reputation = 100.0
	a.xp = {"entretien": 900.0}
	Partie.argent = 500.0
	Societe.op(car.societe("garage1"), 9000.0, "Voiture rendue : essai", "ca")
	var o := car.objectif_courant()
	var premier := str(o)
	r.garage = o.titre == "Acheter un deuxième garage" and o.zone == "garage5" and "dividendes" in str(o.aide) and Partie.euros(7600.0) in str(o.aide)
	Partie.argent = 8000.0
	o = car.objectif_courant()
	r.pret = str(o.aide).begins_with("Tout est prêt") and car.immo.acheter("garage5", "credit") == ""
	Partie.argent = 100.0
	salarie.call("garage5")
	o = car.objectif_courant()
	r.autre = o.titre == "Acheter un autre garage" and o.zone in ["garage6", "ecole"]
	# il les a tous : encore un but de patron ou d'études, pas un emploi
	for p: Dictionary in Immobilier.catalogue():
		if p.kind == "garage" and not car.immo.a(p.id):
			car.immo.s.owned[p.id] = {"mode": "achat", "since": 1, "paidTo": 1, "credit": false}
			salarie.call(str(p.id))
	for d: String in ["cap", "bts", "ing"]:
		car.c.dipl[d] = 1
	o = car.objectif_courant()
	r.tous = o.titre == "Fonder votre marque"
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s ; %s" % [r, premier, o]]


## Une nuit ou un long travail passe toutes ses heures (js/40 addMin, sleep) : la cour encombrée agace la voisine à chacune, et chaque annonce
## d'occasion a sa chance à chaque heure ouvrable.
func _test_heures_sautees() -> Array:
	var car := _car()
	var no := car.noir
	var r := {}
	_remise_noir(no)
	no.n.flaques = [{}, {}, {}, {}]                  # 4 × 0,25 par heure
	no.n.annonce = null
	Partie.jour = 3
	Partie.minute = 19.0 * 60.0 + 10.0
	no.avancer()
	no.n.gauge = 5.0
	Partie.jour = 4
	Partie.minute = 7.0 * 60.0 + 30.0
	no.avancer()                                     # 20 h à 7 h : douze heures
	r.nuit = _egal(no.gauge(), 7.0)                 # 5 + 11 jusqu'à 6 h, − 10 pour la nuit calme, + 1 à 7 h
	no.avancer()
	r.une_fois = _egal(no.gauge(), 7.0)
	no.n.flaques = []
	var oc := jeu.atelier.occasion
	var tirages := [0]
	oc.rnd = func() -> float:
		tirages[0] += 1
		return 0.999                                 # personne n'achète
	oc.etat.ann = [{"id": "x", "it": {"k": "usagee", "id": "alternateur", "u": 20}, "prix": 50.0, "niv": oc.NIV.keys()[0], "jour": 4}]
	Partie.minute = 10.0 * 60.0 + 5.0
	jeu.atelier._minute()
	tirages[0] = 0
	Partie.minute = 14.0 * 60.0 + 20.0               # un travail de quatre heures
	jeu.atelier._minute()
	r.annonces = tirages[0] == 4
	tirages[0] = 0
	Partie.minute = 23.0 * 60.0                      # après 20 h, plus d'acheteurs : 15 h à 19 h
	jeu.atelier._minute()
	r.soir = tirages[0] == 5
	# une partie chargée : l'horloge saute, rien n'a été vécu
	tirages[0] = 0
	no.n.flaques = [{}, {}, {}, {}]
	var d_noir: Dictionary = JSON.parse_string(JSON.stringify(no.n))
	var d_atelier: Dictionary = JSON.parse_string(JSON.stringify(jeu.atelier.ecrire()))
	Partie.jour = 30
	Partie.minute = 12.0 * 60.0
	no.lire(d_noir)
	jeu.atelier.lire(d_atelier)
	oc.rnd = func() -> float:
		tirages[0] += 1
		return 0.999
	var jauge := no.gauge()
	no.avancer()
	jeu.atelier._minute()
	r.chargee = _egal(no.gauge(), jauge) and tirages[0] == 0
	oc.etat.ann = []
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; jauge %.1f, tirages %d" % [r, no.gauge(), tirages[0]]]


## À soixante images par seconde, l'horloge avance d'un soixantième de minute à la fois : aucune minute ne doit se perdre. Un long travail
## ou une nuit les joue d'un coup, chacune à son heure (js/40 addMin).
func _test_minutes_une_a_une() -> Array:
	var car := _devenir_patron()
	var eq := car.employes
	var no := car.noir
	var r := {}
	var e := ReglesEmployes.employe(ReglesEmployes.cv(func() -> float: return 0.5, "garage1", "receptionniste", 1.0, "cv1", 1), "e1", 1500.0, 1, 0)
	(eq.G("garage1").staff as Array).append(e)
	Partie.jour = 3
	Partie.minute = 10.0 * 60.0
	eq._derniere = -1.0
	eq.avancer()
	e.fatigue = 0.0
	for i in 60 * 30:
		Partie.minute += 1.0 / 60.0
		eq.avancer()
	r.equipe = _egal(float(e.fatigue), 30 * 0.04, 0.05)
	# un travail qui finit après la fermeture : les minutes d'avant 19 h restent des minutes ouvertes
	Partie.minute = 18.0 * 60.0
	eq._derniere = -1.0
	eq.avancer()
	e.fatigue = 0.0
	Partie.minute = 20.0 * 60.0
	eq.avancer()
	r.a_son_heure = _egal(float(e.fatigue), 59 * 0.04, 0.05) and _egal(Partie.minute, 1200.0) and Partie.jour == 3
	# la cour : une demande périmée s'en va sans qu'on ait à travailler ou à dormir
	_remise_noir(no)
	no._derniere_minute = -1.0
	Partie.minute = 10.0 * 60.0
	no.avancer()
	no.n.dem = [{"id": "d1", "client": "Essai", "exp": no.t_abs() + 5.0}]
	for i in 60 * 10:
		Partie.minute += 1.0 / 60.0
		no.avancer()
	r.demande = (no.n.dem as Array).is_empty()
	# la nuit : l'agacement monte jusqu'à 6 h, redescend à 6 h, remonte ensuite (js/43 onHour, onDay)
	_remise_noir(no)
	no.n.flaques = [{}, {}, {}, {}]
	no.n.gauge = 0.0
	no.n.actJour = false
	Partie.minute = 19.0 * 60.0 + 10.0
	no._derniere_minute = -1.0
	no.avancer()
	Partie.jour = 4
	Partie.nouveau_jour.emit(4)
	Partie.minute = 7.0 * 60.0 + 30.0
	no.avancer()
	r.nuit = _egal(no.gauge(), maxf(0.0, 11.0 - float(no.K.decay) - float(no.K.decayCalme)) + 1.0)
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; fatigue %.2f, agacement %.1f" % [r, float(e.fatigue), no.gauge()]]


## Rien n'avance l'heure à la main : c'est l'horloge de la partie, un soixantième de minute par image.
func _test_salarie_seul() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var z := "garage1"
	Partie.jour = 3
	Partie.minute = 9.0 * 60.0
	car.employes.G(z).cv.append(ReglesEmployes.cv(car.employes.rnd, z, "mecanicien", 0.5, "cvt", 3))
	car.employes.embaucher(z, "cvt", 2100.0)
	var e: Dictionary = car.employes.staff(z)[0]
	car.employes.G(z).next = 1e12                        # aucun autre client
	car.employes.cfg = {"erreurs": 0, "ailleurs": 0.0, "maladie": 0.0}   # sans hasard : une pièce oubliée, et le client ne paie rien
	a.stock.ajouter(z, "batterie", 1)
	while not FabriqueVoitures.demander("p208"):
		await _images(1)
	var o := a.client_equipe(z, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208"}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
	var rendues := []
	var compter := func(nom: String, d: Dictionary) -> void:
		if nom == "atelier:voiture_equipe":
			rendues.append(d)
	Partie.evenement.connect(compter)
	var compte := float(car.societe(z).compte)
	var fige := Partie.temps_fige
	Partie.temps_fige = false
	var images := 0
	while rendues.is_empty() and images < 60 * 180:      # trois heures de jeu au plus
		await _images(1)
		images += 1
	Partie.temps_fige = fige
	Partie.evenement.disconnect(compter)
	var ok: bool = not o.is_empty() and rendues.size() == 1 and str(rendues[0].get("emp", "")) == str(e.id) and float(car.societe(z).compte) > compte
	return [ok, "rendue après %d min de jeu, %d images ; compte %s → %s" % [int(Partie.minute - 540.0), images, Partie.euros(compte), Partie.euros(float(car.societe(z).compte))]]


## partie_avant_minutes.json : écrite par la version d'avant (outils/temps_reel.sh ecrire), jour 5 à 15 h, un salarié qui attend deux livraisons.
func _test_partie_ancienne() -> Array:
	const F := "res://tests/domaines/partie_avant_minutes.json"
	var car := _car()
	var ici := Sauvegarde.vers_dictionnaire()
	var fige := Partie.temps_fige
	Partie.temps_fige = true
	Partie.jour = 1
	Partie.minute = 480.0
	await _images(3)                                     # l'horloge de cette partie-ci a tourné : le chargement la fait sauter de quatre jours
	var lu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(F))
	Sauvegarde.appliquer(lu)
	await _images(10)
	var r := {}
	var e: Dictionary = car.employes.staff("garage1")[0]
	r.heure = Partie.jour == 5 and _egal(Partie.minute, 900.0)
	r.argent = _egal(Partie.argent, 2000.0) and _egal(float(car.societe("garage1").compte), 3307.87) and _egal(float(car.societe("garage6").compte), 3000.0)
	r.salarie = float(e.salaire) == 2100.0 and _egal(float(e.fatigue), 39.72)
	r.depots = car.depots.en_attente("garage1").size() == 1 and car.depots.en_attente("garage6").size() == 2
	r.reste = jeu.atelier.stock.cmd.size() == 2 and _egal(car.noir.gauge(), 12.0)
	# les livraisons de 16 h arrivent, il s'y remet
	for i in 90:
		Partie.minute += 1.0
		await _images(1)
	r.reprend = jeu.atelier.stock.cmd.is_empty() and float(e.fatigue) > 40.0
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(ici)))
	await _images(3)
	Partie.temps_fige = fige
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; fatigue %.2f, compte %.2f" % [r, float(e.fatigue), float(car.societe("garage1").compte)]]


## Dix nuits du mardi 19 h 30, dans sept cours différentes : l'agacement chaque matin à 7 h 30 est celui du web, l'horloge sautant d'un coup.
func _test_dix_nuits() -> Array:
	var car := _car()
	var no := car.noir
	var a := jeu.atelier
	var ecarts: Array[String] = []
	var bilan: Array[String] = []
	var libre := no.rnd
	no.rnd = func() -> float: return 0.999                 # ni demande, ni dénonciation, ni fuite
	var avancer := func(m: float) -> void:
		Partie.minute += m
		while Partie.minute >= 1440.0:
			Partie.minute -= 1440.0
			Partie.jour += 1
		no.avancer()
	for x: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(REFERENCES_NOIR)).nuits:
		_remise_noir(no)
		no.n.merge({"ae": true, "ban": 0, "annonce": null, "dem": [], "rdv": [], "ctlPending": null}, true)
		if int(x.bache) == 1:
			no.n.mat.bache = 1
			no.n.bacheOn = true
		if int(x.pneu) == 1:
			no.n.mat.boulonneuse = 1
			no.n.mode = "pneu"
		for i in int(x.flaques):
			(no.n.flaques as Array).append({"x": 0.0, "z": 0.0, "r": 0.5})
		Partie.jour = 2
		Partie.minute = 1170.0
		no._derniere_minute = -1.0
		no.avancer()
		var matins: Array[float] = []
		for i in 10:
			a.ordres = a.ordres.filter(func(o: Dictionary) -> bool: return not o.has("essai_nuit"))
			for k in int(x.dorment):
				a.ordres.append({"id": "d%d" % k, "noir": {}, "essai_nuit": true, "arrive_noir": Partie.jour * 1440.0 + 960.0})
			for k in int(x.vieilles):
				a.ordres.append({"id": "v%d" % k, "noir": {}, "essai_nuit": true, "arrive_noir": 1.0})
			avancer.call(fposmod(1890.0 - Partie.minute, 1440.0))
			matins.append(no.gauge())
			avancer.call(150.0)
			if int(x.travail) == 1:
				for g: Array in [["capot", "", 1], ["insp", "plaq_av", 4], ["lever", "", 3], ["roues", "", 8], ["dep", "plaq_av", 14], ["pose", "plaq_av", 14], ["roues", "", 8], ["baisser", "", 2]]:
					no.geste({"noir": {}, "pont": 0}, g[0], g[1], g[2])
					no.avancer()
			avancer.call(1170.0 - Partie.minute)
		bilan.append("%s : %.0f" % [x.nom, matins[-1]])
		for i in 10:
			if not _egal(matins[i], float(x.matins[i]), 0.02):
				ecarts.append("%s, matin %d : %.2f au lieu de %.2f" % [x.nom, i + 1, matins[i], x.matins[i]])
	a.ordres = a.ordres.filter(func(o: Dictionary) -> bool: return not o.has("essai_nuit"))
	no.rnd = libre
	_remise_noir(no)
	no.n.ae = false
	return [ecarts.is_empty(), "au dixième matin : %s ; écarts : %s" % [" · ".join(bilan), ", ".join(ecarts.slice(0, 6)) if not ecarts.is_empty() else "aucun"]]


## La marque fondée : l'objectif suit ce qu'elle attend, au siège ; il n'y en avait plus aucun.
func _test_paie_fondateur() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var r := {}
	for x: Array in [[47e6, 105000.0], [15e6, 105000.0], [5e6, 35000.0], [0.0, 0.0], [-3e6, 0.0]]:
		r["part_%d" % int(x[0])] = absf(float(PaieFondateur.part(x[0])[1]) - float(x[1])) < 1.0
	car.nouveau_jour(8)
	r.rien_sans_marque = PaieFondateur.lignes(car).is_empty()
	jeu.atelier.reputation = 80.0
	car.embaucher("ing")
	car.c.grade = 1
	Partie.argent = 60000.0
	Partie.jour = 10
	r.fondee = car.fonder_marque("Essai") and Partie.argent == 0.0
	var e := car.marque
	var tresor := float(e.G.cash)
	for d in range(11, 23):                  # jours 15 (5 jours sur 7) et 22
		car.nouveau_jour(d)
	r.semaines = absf(Partie.argent - ReglesCarriere.paie_semaine(15, 4000.0, 10) - 4000.0) < 1.0 and Partie.argent < 7999.0 and Partie.argent > 5000.0
	r.marque_paie = absf(tresor - float(e.G.cash) - Partie.argent) < 1.0
	# une année bénéficiaire, par les vraies clôtures
	e.graine = 7920
	e.proposer()
	e.lancer_modele("Modèle 1", ConceptionBE.prix_conseille(e))
	e.G.wiz = null
	var annees := []
	for i in 12:
		var avant := Partie.argent
		e.trimestre()
		if int(e.G.q) == 0:
			var h: Dictionary = (e.G.hist as Array)[-1]
			annees.append([int(float(h.profit) / 1e3), Partie.argent - avant])
			r["an_%d" % annees.size()] = absf(Partie.argent - avant - float(PaieFondateur.part(h.profit)[1])) < 1.0
		else:
			r["trimestre_%d" % i] = Partie.argent == avant
	r.une_part = annees.any(func(x: Array) -> bool: return x[1] > 30000.0)
	r.dit = (e.G.news as Array).any(func(x: Dictionary) -> bool: return "Votre part des bénéfices" in x.t)
	# là où il regarde son argent
	var p := PanneauxCarriere.carriere(car)
	var lu := MotsBE.lu(p)
	r.carriere = "4\u202f000,00 € par semaine" in lu and "105\u202f000,00 €" in lu and "Votre argent" in lu and not "main-d'œuvre" in lu
	Interface.fermer_tout()
	# relue : la dernière part est connue, la clôture paie toujours ; garage gardé et autre emploi compris
	car.lire(JSON.parse_string(JSON.stringify(car.ecrire())))
	e = car.marque
	r.relue = str(PaieFondateur.lignes(car)).contains("Reçu pour") and e.cloture.is_valid()
	car.c.coin = true
	car.embaucher("ventoux")
	car.c.payFrom = 1
	var argent := Partie.argent
	car.nouveau_jour(29)
	r.cumule = absf(Partie.argent - argent - 4000.0 - 800.0) < 1.0
	# au bord du manque d'argent : rien de versé, et la faillite vient au même trimestre avec ou sans paie
	e.G.cash = EntrepriseBE.charges_usine(int(e.G.fac), e.date()) / 4.0 + 3000.0
	e.G.debt = 0.0
	argent = Partie.argent
	tresor = float(e.G.cash)
	car.nouveau_jour(36)
	r.refus = absf(Partie.argent - argent - 800.0) < 1.0 and float(e.G.cash) == tresor and "pas pu être versée" in str(PaieFondateur.lignes(car))
	PaieFondateur.cloture(car, 2030, 9e6)
	r.part_reduite = float(e.G.cash) >= tresor - 3001.0
	var chutes := []
	for paye: bool in [false, true]:
		for depart: float in [1e7, 1.2e7, 2e7, 4e7]:
			var x := EntrepriseBE.new()
			x.graine = 7920
			x.fonder({"co": "Essai", "y": 2026, "cash": depart, "debt": 0.0, "fac": 2, "rep": 42.0})
			car.marque = x
			if not paye:
				x.cloture = Callable()
			var t := 0
			while not x.G.over and t < 60:
				if paye:
					for sem in 13:
						PaieFondateur.semaine(car, 43)
				x.trimestre()
				t += 1
			chutes.append(t)
	r.pas_de_faillite_causee = chutes.slice(0, 4) == chutes.slice(4)
	# partie de constructeur à part : personne à payer
	r.a_part = not EntrepriseBE.new().cloture.is_valid()
	var faux := r.keys().filter(func(k: String) -> bool: return not r[k])
	return [faux.is_empty(), "faux : %s ; années (bénéfice k€, versé) %s ; faillites sans, puis avec paie : trimestres %s" % [faux, annees, chutes]]


func _test_but_du_fondateur() -> Array:
	var car := _devenir_patron()
	var r := {}
	jeu.atelier.reputation = 100.0
	jeu.atelier.xp = {"moteur": ReglesCarriere.xp_niveau(7) + 1.0}
	Partie.argent = 60000.0
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 20}, true)
	car.societe("garage1").ex.debut = Partie.jour - 20
	r.fondee = car.fonder_marque("Essai", "")
	var o := car.objectif_courant()
	r.premiere = o.titre == "Concevoir votre première voiture" and o.zone == "terrain"
	car.marque.concevoir()
	r.en_cours = str(car.objectif_courant().titre).begins_with("Terminer la conception")
	car.marque.G.wiz = null
	car.marque.G.models = [{"st": "prod"}]
	r.diriger = car.objectif_courant().titre == "Diriger Essai"
	car.marque.G.models = [{"st": "stop"}]
	r.nouvelle = car.objectif_courant().titre == "Concevoir une nouvelle voiture"
	car.marque.G.over = true
	r.faillite = car.objectif_courant().titre == "Essai a fait faillite"
	PanneauxCarriere.carriere(car)
	await _images(3)
	r.ma_carriere = _panneau().find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Suivre ce but")
	Interface.fermer_tout()
	car.clore_marque()
	r.apres = car.c.emp == "aucun" and not car.objectif_courant().is_empty()
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


## Avant l'embauche, le jeu dit quand un salarié d'atelier de plus n'aurait pas de pont.
func _test_manque_de_ponts() -> Array:
	var car := _devenir_patron()
	var eq := car.employes
	eq.lire({})
	car.c.equipe = eq.etat
	var z := "garage1"
	var r := {}
	r.ponts = (jeu.atelier.garages[z] as GarageAtelier).ponts.size() == 2
	r.premier = eq.manque_de_ponts(z, "mecanicien") == ""
	var affiche := func(f: Callable) -> bool:
		f.call()
		await _images(3)
		var vu: bool = _panneau().find_children("*", "Label", true, false).any(func(l: Label) -> bool: return "Pas assez de ponts" in l.text)
		Interface.fermer_tout()
		return vu
	r.rien_a_dire = not await affiche.call(PanneauxEmployes.recruter.bind(car, z))
	for i in 2:
		eq.G(z).cv.append(ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.5, "cvp%d" % i, Partie.jour))
	eq.embaucher(z, "cvp0", 2100.0)
	r.deuxieme = "Un pont vous reste réservé" in eq.manque_de_ponts(z, "mecanicien")
	r.annonce = await affiche.call(PanneauxEmployes.recruter.bind(car, z))
	r.cv = await affiche.call(PanneauxEmployes.fiche_cv.bind(car, z, "cvp1"))
	car.patron.G(z).obj = {"premier": 1}
	r.objectif = "agrandir la réserve" in str(car.objectifs()[0].manque[0])      # deux ponts : « deux salariés » passe après
	r.accueil = eq.manque_de_ponts(z, "receptionniste") == ""          # elle ne prend pas de pont
	r.possible = bool(eq.embaucher(z, "cvp1", 2100.0).get("ok", true)) and eq.effectif(z) == 2      # prévenir n'est pas interdire
	# trois ponts : un deuxième salarié a sa place, un troisième non
	car.immo.s.owned["garage6"] = {"mode": "achat", "since": 1, "paidTo": 1, "credit": false}
	for i in 2:
		eq.G("garage6").cv.append(ReglesEmployes.cv(eq.rnd, "garage6", "mecanicien", 0.5, "cvq%d" % i, Partie.jour))
	eq.embaucher("garage6", "cvq0", 2100.0)
	r.trois_ponts = eq.manque_de_ponts("garage6", "mecanicien") == ""
	eq.embaucher("garage6", "cvq1", 2100.0)
	r.trois_pleins = "Vos 3 ponts" in eq.manque_de_ponts("garage6", "mecanicien")
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


## « Ma carrière » : le joueur choisit le but affiché, un autre, ou aucun ; enregistré ; un but atteint rend la main au but conseillé.
func _test_choisir_but() -> Array:
	var car := _car()
	var a := jeu.atelier
	var r := {}
	car.embaucher("meca")
	car.c.dipl["cap"] = 1
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 20}, true)
	a.reputation = 30.0
	a.xp = {"entretien": 900.0, "moteur": 900.0}
	Partie.argent = 2000.0
	r.conseille = car.objectif_courant().titre == "Reprendre le Garage du Coin"
	var suivre := func(titre: String) -> bool:
		PanneauxCarriere.carriere(car)
		await _images(3)
		var rang := (car.but_voiture() + car.objectifs()).map(func(g: Dictionary) -> String: return str(g.titre)).find(titre)
		var boutons: Array = _panneau().find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text in ["Suivre ce but", "✓ But suivi"])
		if rang < 0 or rang >= boutons.size():
			return false
		(boutons[rang] as Button).pressed.emit()
		await _images(3)
		Interface.fermer_tout()
		return true
	r.ventoux = await suivre.call("Être embauché chez Ventoux Automobiles") and car.objectif_courant().titre == "Être embauché chez Ventoux Automobiles" and "Freinage" in str(car.objectif_courant().aide)
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.choisir_but("")
	car.lire(d)
	r.enregistre = car.but() == "emploi:ventoux"
	car.embaucher("ventoux")
	r.atteint = car.objectif_courant().get("titre", "") not in ["", "Être embauché chez Ventoux Automobiles"]
	car.embaucher("meca")
	PanneauxCarriere.carriere(car)
	await _images(3)
	_panneau().appuyer("Aucun but")
	await _images(3)
	r.coche = _panneau().find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "✓ Aucun but")
	Interface.fermer_tout()
	r.aucun = car.objectif_courant().is_empty() and car.texte_fiche() == ""
	d = JSON.parse_string(JSON.stringify(car.ecrire()))
	d.erase("but")
	car.lire(d)
	r.partie_d_avant = car.but() == "" and car.objectif_courant().titre == "Reprendre le Garage du Coin"
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_voiture_a_rejoindre() -> Array:
	var car := _car()
	var z := "concess_rd"
	Partie.jour = 4
	Partie.argent = 2000.0
	await _a_pied_test()
	var o: Dictionary = Concessions.stock(z, Partie.jour, car.c.deal.sold)[0]
	car.essayer(o)
	await get_tree().create_timer(0.7).timeout
	var g := car.objectif_courant()
	var carte := Carte.instance
	var essai: bool = str(g.titre).begins_with("Essai : encore ") and carte.repere_position().distance_to(Vector2(jeu.voiture.global_position.x, jeu.voiture.global_position.z)) < 1.0
	car.rendre_essai()
	# trop cher : l'écran dit combien il manque, et le bouton est grisé
	PanneauxConcession.confirmer(car, z, {"id": "essai", "conc": z, "kind": "neuf", "model": o.model, "prix": 40000.0, "color": 0}, "credit", 0)
	await _images(3)
	var manque: bool = _panneau().find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Il vous manque"))
	Interface.fermer_tout()
	Partie.argent = 60000.0
	car.acheter(o, "cash")
	var a_pied := str(car.objectif_courant().titre)
	jeu.monter(jeu.voiture)
	await get_tree().create_timer(0.7).timeout
	var au_volant := str(car.objectif_courant().get("titre", ""))
	jeu.descendre()
	return [essai and manque and a_pied.begins_with("Prenez le volant") and not au_volant.begins_with("Prenez le volant"),
		"« %s », essai au repère : %s ; crédit refusé expliqué : %s ; achetée : « %s », au volant : « %s »" % [g.titre, essai, manque, a_pied, au_volant]]


## CAP : inscription (600 €), 2 jours, examen ouvert ; raté → demain ; réussi → diplôme et +2 de réputation. Stage de
## moteur : +120 points au bout de 2 jours. La carrière se sauvegarde et se relit.
func _test_ecole() -> Array:
	var car := _car()
	var a := jeu.atelier
	Partie.argent = 2000.0
	a.reputation = 10.0
	PanneauxCarriere.ecole(car)
	var inscrit := false
	for b: Button in _panneau().boutons():
		if b.text == "S'inscrire" and not b.disabled:
			b.pressed.emit()
			inscrit = true
			break
	await _images(1)
	Interface.fermer_tout()
	var cap_ok: bool = inscrit and car.c.form is Dictionary and car.c.form.id == "cap" and _egal(Partie.argent, 1400.0)
	Partie.jour += 2
	car.nouveau_jour(Partie.jour)
	var ouvert := car.examen_ouvert()
	PanneauxCarriere.examen(car)
	await _images(1)
	await _repondre_qcm(false)
	Interface.fermer_tout()
	var rate: bool = not car.c.dipl.has("cap") and int(car.c.form.fin) == Partie.jour + 1
	Partie.jour += 1
	PanneauxCarriere.examen(car)
	await _images(1)
	await _repondre_qcm(true)
	Interface.fermer_tout()
	var diplome: bool = car.c.dipl.has("cap") and car.c.form == null and _egal(a.reputation, 12.0)
	car.inscrire_stage("moteur")
	Partie.jour += 2
	car.nouveau_jour(Partie.jour)
	var stage := _egal(float(a.xp.get("moteur", 0.0)), 120.0) and car.c.form == null
	var rep_finale := a.reputation
	# sauvegarde
	car.embaucher("meca")
	var fichier := "user://test_carriere.json"
	Sauvegarde.sauvegarder(fichier)
	await _nouveau_jeu()
	Sauvegarde.charger(fichier)
	var car2 := _car()
	var relu: bool = car2.c.emp == "meca" and car2.c.dipl.has("cap")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))
	var ok := cap_ok and ouvert and rate and diplome and stage and relu
	return [ok, "CAP : inscription 600 € (%s), examen ouvert après 2 jours (%s), raté → demain (%s), réussi → diplôme, réputation 10 → %s (%s) ; stage moteur +120 points (%s) ; carrière relue : %s" % [
		cap_ok, ouvert, rate, String.num(rep_finale, 0), diplome, stage, relu]]


## Famille de travaux d'un ordre (modèle de travaux aux mêmes pièces, sinon panne).
static func _famille_ordre(o: Dictionary) -> String:
	if o.type == "symptome":
		return "pannes"
	for t: Array in Catalogues.modeles_travaux():
		if t[2] == o.ordre:
			return Patron.famille(t)
	return "?" + str(o.ordre)


## Patron du Garage du Coin (sans passer par le comptoir), réglages remis à neuf.
func _devenir_patron() -> Carriere:
	var car := _car()
	car.c.coin = true
	car.embaucher("patron")
	car.patron.lire({})
	car.c.pat = car.patron.etat
	return car


## Mêmes manipulations que patron_references.js, mêmes valeurs mesurées (js/66 MWPAT).
func _test_reglages_patron() -> Array:
	if _refs_patron.is_empty():
		_refs_patron = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES_PATRON))
	var pa := _devenir_patron().patron
	var z := "garage1"
	var ecarts: Array[String] = []
	var cas: Array = _refs_patron.cas
	var compteur := [0]   # les lambdas capturent les variables locales par valeur
	var mesure := func(quoi: String) -> void:
		var r: Dictionary = cas[compteur[0]]
		var m := {"taux": pa.taux(z), "marge": pa.marge(z), "indice": pa.indice(z), "flux": pa.flux(z), "exigence": pa.exigence(z),
			"part": pa.part(z), "rep": pa.reputation(z), "etoiles": pa.etoiles(z)}
		for k: String in m:
			if not _egal(float(m[k]), float(r[k])):
				ecarts.append("%s · %s : %s au lieu de %s" % [quoi, k, m[k], r[k]])
		compteur[0] += 1
	mesure.call("prix habituels")
	pa.fixer_prix(z, 80, 1.5)
	mesure.call("taux 80")
	pa.fixer_prix(z, 40, 1.1)
	mesure.call("taux 40")
	pa.fixer_prix(z, 500, 3)
	mesure.call("bornes hautes")
	pa.G(z).rep = 80.0
	mesure.call("réputation 80")
	pa.G(z).rep = 30.0
	pa.fixer_prix(z, 61, 1.45)
	mesure.call("taux 61")
	pa.fixer_prix(z, pa.taux_base(z), 1.3)
	for k: String in ["rapide", "vidanges", "meca", "tout"]:
		pa.preset(z, k)
		mesure.call("préréglage " + k)
	pa.basculer(z, "pannes")
	pa.basculer(z, "freins")
	mesure.call("sans pannes ni freinage")
	pa.preset(z, "tout")
	pa.G(z).bonus = 0.1
	pa.G(z).contrat = {"statut": "encours", "faits": 0, "obj": 28}
	mesure.call("bonus et contrat")
	pa.G(z).bonus = 0.0
	pa.G(z).contrat = null
	var fam: Dictionary = _refs_patron.familles
	for t: Array in Catalogues.modeles_travaux():
		if Patron.famille(t) != str(fam.get(str(t[0]), "?")):
			ecarts.append("famille de %s : %s au lieu de %s" % [t[0], Patron.famille(t), fam.get(str(t[0]))])
	for r: Dictionary in _refs_patron.etoiles:
		pa.G(z).rep = float(r.rep)
		if pa.etoiles(z) != int(r.etoiles):
			ecarts.append("étoiles à %s : %d au lieu de %d" % [r.rep, pa.etoiles(z), int(r.etoiles)])
	pa.G(z).rep = 30.0
	for r: Dictionary in _refs_patron.rendues:
		pa.rendue({"zone": z, "note": int(r.note), "garantie": int(r.garantie) == 1, "facture": 100.0})
		if not _egal(pa.reputation(z), float(r.rep)):
			ecarts.append("réputation après une note %d : %s au lieu de %s" % [int(r.note), pa.reputation(z), r.rep])
	return [ecarts.is_empty() and compteur[0] == cas.size(), "%d cas de prix et de travaux, %d familles, %d étoiles, %d voitures rendues ; écarts : %s" % [
		cas.size(), fam.size(), (_refs_patron.etoiles as Array).size(), (_refs_patron.rendues as Array).size(), ", ".join(ecarts) if not ecarts.is_empty() else "aucun"]]


## En jeu : les clients du garage à soi arrivent aux prix du patron et ne demandent que les travaux acceptés ; la réserve
## s'agrandit sur le compte du garage ; le réapprovisionnement commande ce qui manque ; le bilan relève recettes et charges ;
## un contrat de flotte proposé s'accepte et se réussit ; le panneau « Mon garage » répond.
func _test_mon_garage() -> Array:
	var car := _devenir_patron()
	var pa := car.patron
	var a := jeu.atelier
	var z := "garage1"
	var s := car.societe(z)
	Societe.op(s, 4000.0, "Apport en compte courant", "cap")
	pa.fixer_prix(z, 80, 1.5)
	pa.preset(z, "vidanges")
	a.stats.rendues = 5
	var familles := {}
	var prix_ok := true
	for k in 6:
		var o := a.faire_venir_client(true, {}, z)
		if o.is_empty():
			continue
		familles[_famille_ordre(o)] = true
		prix_ok = prix_ok and _egal(float(o.taux), 80.0) and _egal(float(o.pm), 1.5) and _egal(float(o.nm), pa.exigence(z))
		a.ordres.erase(o)
		a._faire_partir(o)
	var seulement_vidanges: bool = familles.keys() == ["vidange"]
	# réserve : 900 € sur le compte, +40 places
	var cap0 := a.stock.capacite(z)
	var r := pa.agrandir(z)
	var agrandi: bool = r.ok and a.stock.capacite(z) == cap0 + 40 and _egal(float(s.compte), 3100.0)
	# réapprovisionnement : une pièce suivie vidée est commandée sur le compte du garage
	for id: String in ["huile", "filtre_huile"]:
		while a.stock.qte(z, id) > 0:
			a.stock.prendre(z, id)
	pa.G(z).auto.ids = {"huile": [1, 3], "filtre_huile": [2, 4]}
	pa.G(z).auto.on = true
	var compte1 := float(s.compte)
	Partie.minute = 19.0 * 60.0 + 1.0
	pa.surveiller_heure()
	var reappro: bool = a.stock.en_commande(z, "huile") == 3 and a.stock.en_commande(z, "filtre_huile") == 4 and float(s.compte) < compte1
	# bilan de la semaine : recettes et charges du compte
	Societe.op(s, 300.0, "Voiture rendue : test", "ca")
	var b := pa.bord(z, "sem")
	var bilan: bool = _egal(float(b.ch.get("pieces", 0.0)), compte1 - (float(s.compte) - 300.0)) and _egal(float(b.ch.batiment if b.ch.has("batiment") else 0.0), 0.0) and float(b.ch.get("autres", 0.0)) >= 900.0 and _egal(float(b.ca), 300.0)
	# contrat de flotte : une équipe d'un salarié, 35 de réputation
	pa.effectif = func(_zid: String) -> int: return 1
	pa.G(z).rep = 40.0
	pa.proposer(z)
	var c: Dictionary = pa.G(z).get("contrat", {})
	var propose: bool = c.get("statut") == "propose" and int(c.obj) == 28 and _egal(float(c.prime), 700.0)
	pa.accepter(z)
	for k in 28:
		pa.rendue({"id": "x%d" % k, "zone": z, "client": "M. Test", "voiture": "Thalie", "plaque": "AA-1-BB", "km": 90000, "travaux": ["huile"], "note": 4, "facture": 90.0, "staff": true,
			"suivi": {"type": "travaux", "nom": "Vidange", "ot0": 0.0, "fin": 60.0}}, "e1")
	var compte2 := float(s.compte)
	Partie.jour += 7
	pa.fin_contrat(z)
	var reussi: bool = c.get("issue") == "reussi" and _egal(float(s.compte) - compte2, 700.0)
	pa.verifier_objectifs(z)
	var obj: Dictionary = pa.G(z).get("obj", {})
	var objectifs: bool = obj.has("premier") and obj.has("reserve") and obj.has("v25")
	pa.effectif = Callable()
	# panneau : quatre onglets, un clic sur « Taux + 5 € »
	PanneauxPatron.ouvrir(car, z, 2)
	await _images(2)
	var t0 := pa.taux(z)
	var clic: bool = _panneau().appuyer("Taux − 5 €")
	await _images(2)
	var panneau: bool = clic and _egal(pa.taux(z), t0 - 5.0) and _panneau() != null and _panneau().onglet_courant() == 2
	Interface.fermer_tout()
	var ok: bool = prix_ok and seulement_vidanges and agrandi and reappro and bilan and propose and reussi and objectifs and panneau
	return [ok, "clients aux prix du patron (80 €/h, marge 1,5, note −%s) : %s ; vidanges seulement : %s (%s) ; réserve +40 places pour 900 € : %s ; commande de 19 h : %s ; bilan (pièces, agrandissement, recette) : %s ; contrat proposé (28 voitures, 700 €) : %s, réussi : %s ; objectifs atteints : %s ; panneau : %s" % [
		pa.exigence(z), prix_ok, seulement_vidanges, familles.keys(), agrandi, reappro, bilan, propose, reussi, obj.keys(), panneau]]


## Suite pseudo-aléatoire de employes_references.js : x ← (x × 48271) mod 2147483647.
static func _suite(graine: int, n: int) -> Array:
	var l := []
	var x := graine
	for i in n:
		x = (x * 48271) % 2147483647
		l.append(float(x) / 2147483647.0)
	return l


static func _pareil(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a) - float(b)) < 1e-6
	if a is Dictionary and b is Dictionary:
		if (a as Dictionary).size() != (b as Dictionary).size():
			return false
		for k: Variant in a:
			if not (b as Dictionary).has(k) or not _pareil(a[k], b[k]):
				return false
		return true
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return false
		for i in (a as Array).size():
			if not _pareil(a[i], b[i]):
				return false
		return true
	return a == b


func _test_employes_web() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES_EMPLOYES))
	var car := _devenir_patron()
	var eq := car.employes
	var z := "garage1"
	var ecarts: Array[String] = []
	var file := []
	var lus := [0]
	var rnd := func() -> float:
		lus[0] += 1
		return float(file.pop_front()) if not file.is_empty() else 0.5
	for r: Dictionary in ref.cvs:
		file.assign(_suite(int(r.graine), 200))
		lus[0] = 0
		var c := ReglesEmployes.cv(rnd, z, str(r.po), float(r.q), "cv", 1)
		if lus[0] != int(r.lus):
			ecarts.append("%s q=%s : %d tirages au lieu de %d" % [r.po, r.q, lus[0], int(r.lus)])
		for k: String in ["nom", "age", "ap", "vrai", "decl", "perso", "enj", "faux", "trou", "dipl", "exp", "qual", "def", "pret"]:
			if not _pareil(c[k], r[k]):
				ecarts.append("%s q=%s · %s : %s au lieu de %s" % [r.po, r.q, k, c[k], r[k]])
	# quinze matins
	Partie.jour = 3
	var g := eq.G(z)
	file.assign(_suite(21, 200))
	var cv1 := ReglesEmployes.cv(rnd, z, "mecanicien", 0.6, "cv1", 3)
	file.assign(_suite(22, 200))
	var cv2 := ReglesEmployes.cv(rnd, z, "apprenti", 0.4, "cv2", 3)
	file.clear()
	(g.cv as Array).append_array([cv1, cv2])
	var e1 := eq.embaucher(z, "cv1", 2300)
	var e2 := eq.embaucher(z, "cv2", 1000)
	var s := car.societe(z)
	Societe.op(s, 5000.0 - float(s.compte), "Apport", "cap")
	eq.cfg.maladie = 0.0
	eq.rnd = func() -> float: return 0.5
	for j: Dictionary in ref.jours:
		Partie.jour = int(j.jour)
		if Partie.jour == 9:
			eq.former(z, str(e1.id))
		eq.jour_suivant(Partie.jour)
		var m := {"compte": float(s.compte), "e1": {"humeur": e1.humeur, "motiv": e1.motiv, "fatigue": e1.fatigue, "etat": e1.etat, "due": e1.due, "sk": e1.sk, "demande": e1.demande},
			"e2": {"humeur": e2.humeur, "motiv": e2.motiv, "due": e2.due, "demande": e2.demande}}
		for k: String in ["compte", "e1", "e2"]:
			if not _pareil(m[k], j[k]):
				ecarts.append("jour %d · %s : %s au lieu de %s" % [int(j.jour), k, m[k], j[k]])
	# plans de travail
	for r: Dictionary in ref.plans:
		var e := {"poste": "mecanicien", "sk": {}, "motiv": float(r.motiv)}
		for k: String in ReglesEmployes.WORKC:
			e.sk[k] = float(r.sk)
		var o := {"ordre": r.ordre, "pont": 0, "symp": null, "parts": {}, "done": {}}
		var pl := ReglesEmployes.plan(e, o, r.ordre, ReglesEmployes.vitesse(e, false))
		var etapes := pl.filter(func(x: Dictionary) -> bool: return x.k != "walk" and x.k != "take").map(func(x: Dictionary) -> Array: return [x.k, x.min, x.get("id")])
		if not _pareil(etapes, r.etapes):
			ecarts.append("plan %s : %s au lieu de %s" % [r.tpl, etapes, r.etapes])
	return [ecarts.is_empty(), "%d CV (nom, âge, apparence, compétences vraies et déclarées, personnalité, diplômes, expériences, prétentions, nombre de tirages), %d matins (compte, humeur, motivation, fatigue, formation), %d plans ; écarts : %s" % [
		(ref.cvs as Array).size(), (ref.jours as Array).size(), (ref.plans as Array).size(), ", ".join(ecarts.slice(0, 6)) if not ecarts.is_empty() else "aucun"]]


func _test_employes_jeu() -> Array:
	var car := _devenir_patron()
	var eq := car.employes
	var a := jeu.atelier
	var z := "garage1"
	var s := car.societe(z)
	Societe.op(s, 8000.0, "Apport en compte courant", "cap")
	eq.cfg = {"erreurs": 0, "ailleurs": 0.0, "maladie": 0.0}
	a.arrivees_automatiques = false
	Partie.temps_fige = true
	Partie.minute = 9.0 * 60.0
	# annonce (30 € sur le compte) et CV
	var c0 := float(s.compte)
	var pub := eq.publier(z, "mecanicien", 2400)
	var n := eq.arrivees(z, 3)
	var annonce: bool = pub.ok and _egal(c0 - float(s.compte), 30.0) and n == 3
	# chaque CV a sa photo : la même personne qu'à l'entretien, de face et cadrée sur le visage
	PanneauxEmployes.cvs(car, z)
	var portraits: Array = _panneau().find_children("*", "Portrait", true, false)
	var photos := portraits.size() == n and n > 0
	for t in 60:
		await _images(1)
		if portraits.all(func(x: Portrait) -> bool: return not x.is_processing()):
			break
	for i in portraits.size():
		var x: Portrait = portraits[i]
		var q := x._camera.unproject_position(x.personne.yeux())
		photos = photos and (eq.G(z).cv as Array).any(func(c: Dictionary) -> bool: return c.ap == x.personne.apparence) and not x.is_processing() \
			and absf(q.x - Portrait.COTE) < 20.0 and q.y > 40.0 and q.y < 110.0 and x.personne.global_basis.z.z > 0.9
	Interface.fermer_tout()
	# le meilleur CV est convoqué tout de suite ; il arrive
	var g := eq.G(z)
	var cvs: Array = g.cv
	var best: Dictionary = cvs[0]
	for c: Dictionary in cvs:
		if float(c.vrai.entretien) + float(c.vrai.freinage) > float(best.vrai.entretien) + float(best.vrai.freinage):
			best = c
	best.perso.ponct = 0.9
	for k: String in ReglesEmployes.WORKC:
		best.vrai[k] = maxf(float(best.vrai[k]), 3.0)
	eq.convoquer(z, str(best.id), a.t_abs())
	eq.minute()
	var r: Dictionary = (g.rdv as Array)[0] if not (g.rdv as Array).is_empty() else {}
	var arrive: bool = r.get("etat") == "arrive"
	# entretien : premier choix à chaque échange, embauche
	PanneauxEmployes.bureau(car, z)
	await _images(2)
	var bureau_ok: bool = _panneau() != null and _panneau().appuyer("Commencer l'entretien")
	await _images(3)
	# face au candidat : son visage est à l'écran, à gauche du dialogue ; la vue du joueur revient à la fin
	var face := _panneau() as PanneauEntretien
	var cam := jeu.get_viewport().get_camera_3d()
	var face_ok := false
	if face and face.candidat() and cam != jeu.camera:
		var q := cam.unproject_position(face.candidat().to_global(Vector3(0, 1.22, 0)))
		face_ok = not cam.is_position_behind(face.candidat().global_position) and q.x > 60.0 and q.x < face._fenetre.position.x - 60.0 and q.y > 60.0 and q.y < face.size.y - 60.0
	var echanges := 0
	while _panneau() != null and echanges < 12 and not _panneau().appuyer("« D'accord pour %s. »" % Partie.euros(float(best.pret))):
		var bs := _panneau().boutons().filter(func(b: Button) -> bool: return b.text.begins_with("«") and not b.text.begins_with("« Je vous") and not b.text.begins_with("« Merci, mais"))
		if bs.is_empty():
			break
		bs[0].pressed.emit()
		echanges += 1
		await _images(1)
	await _images(1)
	var embauche: bool = false
	for b: Button in _panneau().boutons() if _panneau() else []:
		if b.text.begins_with("« Je vous embauche"):
			b.pressed.emit()
			embauche = true
			break
	await _images(2)
	Interface.fermer_tout()
	await _images(2)
	bureau_ok = bureau_ok and face_ok and jeu.get_viewport().get_camera_3d() == jeu.camera
	if eq.staff(z).is_empty():
		return [false, "annonce : %s ; candidat arrivé : %s ; bureau : %s ; %d échanges ; personne n'a été embauché" % [annonce, arrive, bureau_ok, echanges]]
	var e: Dictionary = eq.staff(z)[0]
	embauche = embauche and str(e.nom) == str(best.nom)
	# l'équipe prend un client et rend sa voiture : la facture entre au compte du garage
	for k: String in ReglesEmployes.WORKC:
		e.sk[k] = 5.0
	a.stock.ajouter(z, "plaq_av", 2)
	var o := a.client_equipe(z, {"tpl": "plaq_av", "mdl": "p208"}, {"niveaux": func(_c: String) -> int: return 5, "niv_max": 5})
	var sur_pont: bool = not o.is_empty() and a.voiture_de(o) != null
	var minutes := 0
	var rendu := false
	while minutes < 400 and not rendu:
		Partie.minute += 1.0
		eq.minute()
		minutes += 1
		rendu = o.get("etat") == "depart"
		if minutes % 20 == 0:
			await _images(1)
	var veq := int(car.patron.etat_objectifs(z).vEq)
	var recette := (s.ops as Array).filter(func(x: Dictionary) -> bool: return str(x.motif).begins_with("Voiture rendue"))
	var encaisse: bool = rendu and recette.size() == 1 and _egal(float(recette[0].dx), float(e.stats.ca)) and float(e.stats.ca) > 0.0 and int(e.stats.voitures) == 1 and veq == 1
	var detail := "facture %s au compte, note %d, registre %d" % [Partie.euros(float(e.stats.ca)), int(e.stats.note), veq]
	# formation (1 200 €), puis licenciement (un mois d'indemnité)
	var c2 := float(s.compte)
	var f := eq.former(z, str(e.id))
	var forme: bool = f.ok and _egal(c2 - float(s.compte), 1200.0) and e.etat == "absent"
	PanneauxEmployes.equipe(car, z)
	await _images(2)
	var panneau_equipe: bool = _panneau() != null and _panneau().boutons().any(func(b: Button) -> bool: return b.text == "Licencier")
	Interface.fermer_tout()
	var c3 := float(s.compte)
	var sal := float(e.salaire)
	eq.licencier(z, str(e.id))
	var licencie: bool = eq.staff(z).is_empty() and _egal(c3 - float(s.compte), sal)
	Partie.temps_fige = false
	var ok: bool = photos and annonce and arrive and bureau_ok and embauche and sur_pont and encaisse and forme and panneau_equipe and licencie
	return [ok, "annonce (30 €) et 3 CV : %s ; portraits cadrés : %s ; candidat arrivé : %s ; entretien depuis le bureau : %s (%d échanges), embauché(e) : %s ; voiture de l'équipe sur le pont : %s, rendue en %d min et encaissée : %s (%s) ; formation 1 200 € : %s ; panneau équipe : %s ; licenciement (indemnité %s) : %s" % [
		annonce, photos, arrive, bureau_ok, echanges, embauche, sur_pont, minutes, encaisse, detail, forme, panneau_equipe, Partie.euros(sal), licencie]]


func _test_concessions_web() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES_CONCESSIONS))
	var ecarts: Array[String] = []
	for id: String in ref.neuf:
		if not _egal(Concessions.prix_neuf(id), float(ref.neuf[id])):
			ecarts.append("neuf %s : %s au lieu de %s" % [id, Concessions.prix_neuf(id), ref.neuf[id]])
		var f := Concessions.fiche(id)
		for k: String in ref.fiches[id]:
			if not _pareil(f[k], ref.fiches[id][k]):
				ecarts.append("fiche %s · %s : %s au lieu de %s" % [id, k, f[k], ref.fiches[id][k]])
		var libelle := str(Catalogues.voiture(id).get("libelle", ""))
		if libelle != str(ref.noms[id]):
			ecarts.append("nom %s : « %s » au lieu de « %s »" % [id, libelle, ref.noms[id]])
	for r: Dictionary in ref.occasion:
		var v := Concessions.prix_occasion(str(r.id), int(r.y), float(r.km))
		if not _egal(v, float(r.prix)):
			ecarts.append("occasion %s %d : %s au lieu de %s" % [r.id, int(r.y), v, r.prix])
	for cid: String in ref.catalogues:
		var l := Concessions.catalogue(cid).map(func(o: Dictionary) -> Array: return [o.id, o.prix])
		if not _pareil(l, ref.catalogues[cid]):
			ecarts.append("catalogue %s" % cid)
	var n_annonces := 0
	for r: Dictionary in ref.stocks:
		var l := Concessions.stock(str(r.c), int(r.jour), r.sold).map(func(a: Dictionary) -> Dictionary: return {"id": a.id, "model": a.model, "year": a.year, "km": a.km, "color": a.color, "prix": a.prix, "slot": a.slot})
		n_annonces += l.size()
		if not _pareil(l, r.l):
			ecarts.append("annonces %s jour %d : %s au lieu de %s" % [r.c, int(r.jour), l.slice(0, 1), (r.l as Array).slice(0, 1)])
	for r: Dictionary in ref.parkings:
		var sold: Array = ["occ9", "concess_rd-10"] if int(r.jour) == 5 else []
		var l := Concessions.parking(str(r.c), int(r.jour), sold).map(func(a: Dictionary) -> Variant: return a.id if not a.is_empty() else null)
		if not _pareil(l, r.l):
			ecarts.append("parking %s jour %d : %s au lieu de %s" % [r.c, int(r.jour), l, r.l])
	for r: Dictionary in ref.reprises:
		var v := Concessions.reprise(r.car)
		if not _egal(v, float(r.valeur)):
			ecarts.append("reprise %s : %s au lieu de %s" % [r.car, v, r.valeur])
	return [ecarts.is_empty(), "%d prix neufs et fiches, %d prix d'occasion, %d catalogues, %d annonces sur 4 jours, %d parkings, %d reprises ; écarts : %s" % [
		(ref.neuf as Dictionary).size(), (ref.occasion as Array).size(), (ref.catalogues as Dictionary).size(), n_annonces, (ref.parkings as Array).size(),
		(ref.reprises as Array).size(), ", ".join(ecarts.slice(0, 5)) if not ecarts.is_empty() else "aucun"]]


func _test_concession_jeu() -> Array:
	var car := _car()
	var z := "concess_rd"
	Partie.jour = 4
	Partie.argent = 60000.0
	await _a_pied_test()
	car.maj_parkings(true)
	while not car._a_exposer.is_empty():          # posées une fois leur modèle calculé
		await _images(1)
	await _images(2)
	var cm := car._concession_monde(z)
	var exposees: int = (car.parkings.get(z) as Node3D).get_child_count() if cm and car.parkings.has(z) else -1
	# la porte ouvre le panneau du vendeur
	PanneauxConcession.ouvrir(car, z)
	await _images(2)
	var panneau: bool = _panneau() != null and _panneau().boutons().any(func(b: Button) -> bool: return b.text == "Essai")
	Interface.fermer_tout()
	# essai : la voiture devient celle de l'offre, puis revient
	var occs := Concessions.stock(z, Partie.jour, car.c.deal.sold)
	var o: Dictionary = occs[0]
	for a: Dictionary in occs:
		if int(a.slot) >= 0:
			o = a
			break
	car.essayer(o)
	var en_essai: bool = jeu.voiture.modele_id == str(o.model)
	car.essai.reste = 0.01
	await _images(3)
	var rendu: bool = car.essai.is_empty() and jeu.voiture.modele_id == "golf4"
	# achat comptant : reprise de 600 €, voiture livrée, occasion retirée du parking
	var argent0 := Partie.argent
	var r := car.acheter(o, "cash")
	await _images(2)
	var comptant: bool = r.ok and _egal(argent0 - Partie.argent, float(o.prix) - 600.0) and jeu.voiture.modele_id == str(o.model) and (car.c.deal.sold as Array).has(o.id)
	var livree: bool = cm != null and jeu.voiture.global_position.distance_to(cm.get("livraison")) < 1.5
	var reste: int = (car.parkings.get(z) as Node3D).get_child_count() if car.parkings.has(z) and is_instance_valid(car.parkings.get(z)) else -1
	# achat à crédit d'une neuve : 20 % d'apport, le reste en prêt de 540 jours
	var neuve: Dictionary = Concessions.catalogue(z)[0]
	var rep := Concessions.reprise(car.voiture_joueur())
	var argent1 := Partie.argent
	var prets0 := (car.c.loans as Array).size()
	var r2 := car.acheter(neuve, "credit")
	var net := float(neuve.prix) - rep
	var credit: bool = r2.ok and (car.c.loans as Array).size() == prets0 + 1 and _egal(Partie.argent - argent1, (net - Concessions.rond(net * 0.2)) - net) and jeu.voiture.modele_id == str(neuve.model)
	var ok: bool = exposees >= 3 and panneau and en_essai and rendu and comptant and livree and reste == exposees - 1 and credit
	return [ok, "occasions exposées sur le parking : %d ; panneau du vendeur : %s ; essai (%s) : %s, rendu : %s ; achat comptant (%s, reprise 600 €) : %s, livrée : %s, retirée du parking : %d ; neuve à crédit (%s, apport %s) : %s" % [
		exposees, panneau, Concessions.nom_offre(o), en_essai, rendu, Partie.euros(float(o.prix)), comptant, livree, reste, Concessions.nom_offre(neuve), Partie.euros(Concessions.rond(net * 0.2)), credit]]


func _a_pied_test() -> void:
	if jeu.mode == "volant":
		jeu.descendre()
	await _images(2)


func _remise_noir(no: Noir) -> void:
	var n := no.n
	n.gauge = 0.0
	n.pal = {}
	n.mat = {"chandelles": 0, "boulonneuse": 0, "bache": 0, "horaires": 0, "absorbant": 0}
	n.mode = "main"
	n.alliee = 0
	n.horairesOn = false
	n.bacheOn = false
	n.warnNuit = 0
	n.flaques = []
	n.actJour = false


func _test_noir_web() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES_NOIR))
	var car := _car()
	var no := car.noir
	var a := jeu.atelier
	var ecarts: Array[String] = []
	Partie.temps_fige = true
	if not _egal(Noir.unite(), float(ref.unite)):
		ecarts.append("unité : %s au lieu de %s" % [Noir.unite(), ref.unite])
	for k: String in ref.prix:
		if not _egal(Noir.prix(float(k)), float(ref.prix[k])):
			ecarts.append("prix ×%s : %s au lieu de %s" % [k, Noir.prix(float(k)), ref.prix[k]])
	for r: Dictionary in ref.mult:
		_remise_noir(no)
		Partie.jour = int(r.day)
		Partie.minute = float(r.min)
		if int(r.horaires) == 1:
			no.n.mat.horaires = 1
			no.n.horairesOn = true
		no.n.alliee = int(r.alliee)
		var m := no.mult()
		if not _egal(m, float(r.mult)) or not _pareil(no.pourquoi, r.why):
			ecarts.append("bruit jour %d à %d min : ×%s %s au lieu de ×%s %s" % [int(r.day), int(r.min), m, no.pourquoi, r.mult, r.why])
	for r: Dictionary in ref.gestes:
		_remise_noir(no)
		Partie.jour = int(r.day)
		Partie.minute = float(r.min)
		if int(r.pneu) == 1:
			no.n.mat.boulonneuse = 1
			no.n.mode = "pneu"
		var avant := Partie.jour * 1440.0 + Partie.minute
		no.geste({"noir": {"service": int(r.service) == 1}, "pont": 0}, str(r.k), str(r.id) if r.id != null else "", float(r.m))
		var mins := Partie.jour * 1440.0 + Partie.minute - avant
		if not _egal(no.gauge(), float(r.gauge)) or not _egal(mins, float(r.minutes)):
			ecarts.append("geste %s %s : jauge %s, %s min au lieu de %s, %s min" % [r.k, r.id, no.gauge(), mins, r.gauge, r.minutes])
	for r: Dictionary in ref.paie:
		var v := no.paie({"noir": {"prix": float(r.prix), "service": int(r.service) == 1}}, {"note": int(r.note), "nonResolu": int(r.nr) == 1})
		if not _egal(v, float(r.pay)):
			ecarts.append("paie note %d : %s au lieu de %s" % [int(r.note), v, r.pay])
	for r: Dictionary in ref.controles:
		_remise_noir(no)
		Partie.jour = 10
		Partie.minute = 700.0
		Partie.argent = float(r.argent)
		a.reputation = 0.0
		var gains := []
		var i := 0
		for x: Variant in r.gains:
			gains.append({"j": 8 + (i % 2), "x": float(x), "client": "c", "voiture": "v"})
			i += 1
		no.n.gains = gains
		no.n.lastCtl = 0
		no.n.ban = int(r.ban)
		no.n.offenses = int(r.offenses)
		no.n.ae = false
		no.n.ctlPending = null
		car.c.coin = int(r.patron) == 1
		car.embaucher("patron" if int(r.patron) == 1 else "meca")
		var rep := no.controle("voisine")
		var m := {"amende": rep.amende, "double": rep.double, "extra": rep.extra, "jours": rep.jours, "argentApres": Partie.argent, "gauge": no.gauge(), "banApres": no.n.ban}
		for k: String in m:
			if not _pareil(m[k], r[k]):
				ecarts.append("contrôle (%s €, gains %s) · %s : %s au lieu de %s" % [r.argent, r.gains, k, m[k], r[k]])
	_remise_noir(no)
	no.n.ae = true
	no.n.mairie = 0
	no.n.mairieT = -9
	Partie.jour = 12
	Partie.argent = 1000.0
	no.mairie()
	var m1 := {"mairie": no.n.mairie, "gauge": no.gauge(), "argent": Partie.argent}
	Partie.jour = 15
	no.mairie()
	var m2 := {"mairie": no.n.mairie, "gauge": no.gauge(), "argent": Partie.argent}
	if not _pareil([m1, m2], ref.mairie):
		ecarts.append("mairie : %s au lieu de %s" % [[m1, m2], ref.mairie])
	for r: Dictionary in ref.jours:
		_remise_noir(no)
		no.n.gauge = float(r.g)
		no.n.actJour = int(r.act) == 1
		no.n.alliee = int(r.alliee)
		no.jour_suivant(Partie.jour)
		if not _egal(no.gauge(), float(r.gauge)) or int(no.n.alliee) != int(r.allieeApres):
			ecarts.append("jour (%s, %s) : %s au lieu de %s" % [r.g, r.act, no.gauge(), r.gauge])
	no.n.ae = false
	Partie.temps_fige = false
	return [ecarts.is_empty(), "unité %s, %d prix, %d multiplicateurs de bruit, %d gestes (jauge et minutes), %d paiements, %d contrôles, mairie, %d jours ; écarts : %s" % [
		Partie.euros(Noir.unite()), (ref.prix as Dictionary).size(), (ref.mult as Array).size(), (ref.gestes as Array).size(), (ref.paie as Array).size(), (ref.controles as Array).size(), (ref.jours as Array).size(),
		", ".join(ecarts.slice(0, 5)) if not ecarts.is_empty() else "aucun"]]


func _test_noir_jeu() -> Array:
	var car := _car()
	var no := car.noir
	var a := jeu.atelier
	Partie.temps_fige = true
	Partie.jour = 2
	Partie.minute = 10.0 * 60.0
	Partie.argent = 3000.0
	a.reputation = 20.0
	a.xp = {"entretien": 450.0, "freinage": 200.0, "moteur": 160.0, "liaison": 160.0}
	car.c.stats.paid = 1
	var debloque := no.debloque()
	# matériel et annonce au comptoir de Pièces Auto Express
	PanneauxMagasin.ouvrir(car, Monde.zone("pieces"), 3)
	await _images(2)
	var achat: bool = _panneau() != null and _panneau().appuyer("Acheter")   # chandelles et cric (première ligne)
	Interface.fermer_tout()
	var annonce := no.deposer_annonce(1) == "" and no.n.annonce is Dictionary
	# une demande de plaquettes, acceptée, rendez-vous dans 30 minutes
	var r := no.demande({"tpl": "plaq_av", "rdvIn": 30, "prix": 120, "mod": ["Montbel", "28 1.2 essence 82", "citadine", "p208"]})
	var accepte := no.accepter(str(r.id))
	Partie.minute += 31.0
	no.minute()
	var o: Dictionary = a.ordre_par_id(str(r.get("car", ""))) if r.get("car") != null else {}
	var dans_la_cour: bool = not o.is_empty() and a.voiture_de(o) != null and o.zone == "cour" and o.etat == "travail"
	await _images(2)
	# sur chandelles, roues déposées, plaquettes changées : chaque geste fait du bruit
	var g0 := no.gauge()
	var leve := a.basculer_pont(o) == ""
	for k in 300:
		if a.leve(o):
			break
		await _images(1)
	var roues := a.basculer_roues(o, "av") == ""
	for g: GestesTravail in a.familles_de(o):       # plaquettes changées, roues reposées et serrées
		g.faire_tout()
	o.done["plaq_av"] = 1
	o.st.av = 0
	o.promis = 1e9
	var bruyant := no.gauge() > g0
	var g1 := no.gauge()
	a.basculer_pont(o)
	await _images(200)
	var argent0 := Partie.argent
	var job := a.rendre(o)
	var paye: bool = not job.is_empty() and job.noir and _egal(Partie.argent - argent0, float(job.pay)) and float(job.pay) > 0.0 and int(no.n.stats.faits) == 1
	# la voisine à bout : dénonciation, le contrôleur traverse la cour, contrôle
	no.n.gauge = 95.0
	var rep := no.denoncer("voisine", true)
	var controle: bool = float(rep.get("amende", 0.0)) > 0.0 and int(no.n.ban) > Partie.jour and int(no.n.mat.chandelles) == 0
	PanneauxNoir.ouvrir(car, 2)
	await _images(2)
	var panneau: bool = _panneau() != null
	Interface.fermer_tout()
	Partie.temps_fige = false
	var ok: bool = debloque and achat and annonce and accepte and dans_la_cour and leve and roues and bruyant and paye and controle and panneau
	return [ok, "débloqué : %s ; chandelles achetées : %s ; annonce : %s ; demande acceptée : %s ; voiture dans la cour : %s ; levée sur chandelles : %s, roues : %s, jauge de la voisine %s → %s ; payé en liquide (%s) : %s ; contrôle (amende %s, interdiction jusqu'au jour %d, chandelles saisies) : %s ; panneau : %s" % [
		debloque, achat, annonce, accepte, dans_la_cour, leve, roues, snappedf(g0, 0.01), snappedf(g1, 0.01), Partie.euros(float(job.get("pay", 0.0))), paye, Partie.euros(float(rep.get("amende", 0.0))), int(no.n.ban), controle, panneau]]


## Recherche du registre (js/65) : client, plaque, modèle ou personne, sans tenir compte des majuscules ; la saisie garde le curseur.
func _recherche_registre(car: Carriere, z: String) -> String:
	var ge := car.gestion
	var tout := ge.registre(z)
	var x: Dictionary = tout[3]
	x.merge({"client": "Mme Zoé Lacaze", "plaque": "CD-482-EF", "voiture": "Montbel 28"}, true)   # les voitures de référence se ressemblent toutes
	for cle: String in ["client", "plaque", "voiture"]:
		var q := str(x[cle]).to_upper()
		var l := ge.registre(z, {"q": "  " + q})
		if not l.has(x) or l.size() == tout.size() or not l.all(func(y: Dictionary) -> bool: return q in " ".join([y.client, y.plaque, y.voiture, y.lib]).to_upper()):
			return "recherche par %s « %s » : %d sur %d" % [cle, q, l.size(), tout.size()]
	if not ge.registre(z, {"q": "zzzz"}).is_empty():
		return "recherche sans résultat"
	var p := PanneauxGestion.ouvrir(car, z, 1)
	await _images(2)
	var champ := p.find_child("Recherche", true, false) as LineEdit
	champ.grab_focus()
	for c: String in str(x.plaque).to_lower():        # au clavier, lettre par lettre
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.unicode = c.unicode_at(0)
		champ.get_viewport().push_input(ev)
		await _images(1)
	await _images(2)
	var cartes := p.find_child("Resultats", true, false).get_child_count()
	var garde: bool = champ.has_focus() and champ.caret_column == str(x.plaque).length()
	PanneauxGestion.vue.f.erase("q")
	Interface.fermer_tout()
	return "" if cartes == 1 + ge.registre(z, {"q": x.plaque}).size() and garde else "fenêtre : %d cartes, saisie gardée %s" % [cartes, garde]


func _test_gestion_web() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/gestion_references.json"))
	Partie.jour = 1
	Partie.minute = 0.0
	Partie.temps_fige = true
	var car := _devenir_patron()
	var ge := car.gestion
	var z := "garage1"
	var ecarts: Array[String] = []
	car.employes.lire({})
	car.c.equipe = car.employes.etat
	for e: Dictionary in ref.emp:
		(car.employes.G(z).staff as Array).append({"id": e.id, "nom": e.nom, "poste": e.poste, "salaire": e.salaire, "jour": 1, "etat": "libre", "sk": {}, "ph": "libre"})
	ge.rnd = func() -> float: return 0.5
	var mesures := {}
	for m: Dictionary in ref.mesures:
		mesures[int(m.jour)] = m
	for jj: Dictionary in ref.jours:
		var d := int(jj.jour)
		Partie.jour = d
		for x: Dictionary in ref.jobs:
			if int(x.jour) != d:
				continue
			var job: Dictionary = x.job.duplicate(true)
			var su: Dictionary = job.suivi
			su.retard = su.retardMin
			if x.mins != null:
				su.travail = x.mins
			var rec := ge.inscrire(job, Gestion.MOI if x.qui == "moi" else str(x.qui))
			for k: String in ["lib", "cat", "min", "encaisse", "marge"]:
				if not _pareil(rec[k], x.rec[k]):
					ecarts.append("voiture %s · %s : %s au lieu de %s" % [job.id, k, rec[k], x.rec[k]])
		for op: Array in ref.ops:
			if int(op[0]) == d:
				car.patron.operation(z, float(op[1]), str(op[2]), str(op[3]))
		var j := ge.J(z, d)
		j.pl = jj.pl
		for q: String in jj.p:
			Gestion.P(j, q).merge(jj.p[q], true)
		if not mesures.has(d):
			continue
		var m: Dictionary = mesures[d]
		for per: String in m.equipe:
			var l := ge.equipe(z, per)
			var lw: Array = m.equipe[per]
			if l.size() != lw.size():
				ecarts.append("jour %d %s : %d personnes au lieu de %d" % [d, per, l.size(), lw.size()])
				continue
			for i in l.size():
				var r: Dictionary = l[i]
				var w: Dictionary = lw[i]
				var v := {"qui": "moi" if r.player else r.qui, "k": r.verdict.k, "txt": r.verdict.txt, "why": _trois_chiffres(_espaces(r.verdict.why)), "serie": (r.serie as Array).map(func(t: Dictionary) -> float: return t.v), "labs": (r.serie as Array).map(func(t: Dictionary) -> String: return t.lab)}
				for k: String in ["n", "ca", "achat", "gar", "sal", "marge", "brut", "note", "tErr", "tLate", "occ", "caH"]:
					v[k] = r[k]
				w.why = _espaces(w.why)
				for k: String in v:
					if not _pareil(v[k], w[k]):
						ecarts.append("jour %d %s %s · %s : %s au lieu de %s" % [d, per, w.qui, k, v[k], w[k]])
			var b := ge.bord(z, per)
			var vb := {"ca": b.ca, "charges": b.charges, "benefice": b.benefice, "sansVous": b.sansVous, "joueur": b.joueur, "employes": b.employes, "nRec": b.nRec,
				"top": (b.top as Array).map(func(t: Dictionary) -> Array: return [t.lib, t.n, t.ca, t.marge]), "serie": (b.serie as Array).map(func(t: Dictionary) -> Array: return [t.ca, t.ch, t.b])}
			for k: String in vb:
				if not _pareil(vb[k], m.bord[per][k]):
					ecarts.append("jour %d bord %s · %s : %s au lieu de %s" % [d, per, k, vb[k], m.bord[per][k]])
		if not _pareil(ge.registre(z, {"tri": "marge"}).map(func(x: Dictionary) -> int: return x.n), m.registre) or not _pareil(ge.registre(z, {"err": true}).map(func(x: Dictionary) -> int: return x.n), m.erreurs):
			ecarts.append("registre du jour %d" % d)
	var rech := await _recherche_registre(car, z)
	if rech != "":
		ecarts.append(rech)
	Partie.temps_fige = false
	return [ecarts.is_empty(), "%d voitures inscrites en 32 jours, %d mesures (équipe, verdicts, bord, séries sur 3 périodes, registre trié et filtré) ; écarts : %s" % [
		(ref.jobs as Array).size(), mesures.size(), " | ".join(ecarts.slice(0, 6)) if not ecarts.is_empty() else "aucun"]]


## Les textes du web arrondissent les montants à trois chiffres significatifs au-delà de 1 000 € ; ceux de Godot sont exacts.
static func _trois_chiffres(t: String) -> String:
	var re := RegEx.create_from_string("(\\d{1,3}) (\\d{3}) €")
	for m: RegExMatch in re.search_all(t):
		var n := int(m.get_string(1) + m.get_string(2))
		var pas := int(pow(10, str(n).length() - 3))
		var v := str(int(ReglesAtelier.rond(float(n) / pas)) * pas)
		t = t.replace(m.get_string(), v.left(-3) + " " + v.right(3) + " €")
	return t


## Espaces insécables et fines du web ramenées à l'espace simple.
static func _espaces(t: String) -> String:
	for c: int in [0xa0, 0x202f, 0x2009]:
		t = t.replace(String.chr(c), " ")
	return t.replace(",00 €", " €")


func _test_equipe_suite() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var z := "garage1"
	Partie.temps_fige = true
	a.arrivees_automatiques = false
	Partie.jour = 2
	Partie.minute = 9.0 * 60.0
	var eq := car.employes
	eq.cfg = {"erreurs": 0, "ailleurs": 0.0, "maladie": 0.0}
	var s := car.societe(z)
	Societe.op(s, 5000.0, "Apport en compte courant", "cap")
	var g := eq.G(z)
	(g.cv as Array).append(ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.8, "cvx", 2))
	var e := eq.embaucher(z, "cvx", 2300)
	for k: String in ReglesEmployes.WORKC:
		e.sk[k] = 6.0
	g.next = 1e9
	a.stock.places_en_plus = func(_l: String) -> int: return 200
	a.stock.ajouter(z, "plaq_av", 3)
	var o := a.client_equipe(z, {"tpl": "plaq_av", "mdl": "p208"}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
	# au milieu du travail : roues déposées, pièce en main
	var n := 0
	while n < 200 and not (e.plan is Array and int(e.si) < (e.plan as Array).size() and str(e.plan[int(e.si)].k) == "part"):
		Partie.minute += 1.0
		eq.minute()
		n += 1
	eq._derniere = -1.0   # l'heure a été changée à la main : pas de rattrapage des minutes
	await _images(2)
	var rep := a.reputation
	var plaq := a.stock.qte(z, "plaq_av")
	var d: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	Sauvegarde.appliquer(d)
	Partie.temps_fige = true
	await _images(3)
	e = eq.staff(z)[0]
	var o2 := a.ordre_par_id(str(e.car)) if e.get("car") != null else {}
	var garde: bool = not o2.is_empty() and o2.id == o.id and a.leve(o2) and int(o2.st.av) == 1 and e.plan is Array and _egal(a.reputation, rep) and a.stock.qte(z, "plaq_av") == plaq
	s = car.societe(z)
	n = 0
	while n < 200 and int(e.stats.voitures) == 0:
		Partie.minute += 1.0
		eq.minute()
		n += 1
	var fini: bool = int(e.stats.voitures) == 1 and (car.gestion.G(z).reg as Array).size() == 1 and float(car.gestion.G(z).reg[0].min) > 10.0
	# une pièce oubliée : le client revient sous garantie, travail refait gratuitement, coût imputé au fautif
	await _images(90)
	eq.cfg.erreurs = 2
	var o3 := a.client_equipe(z, {"tpl": "vidange", "mdl": "p208"}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
	a.stock.ajouter(z, "huile", 3)
	a.stock.ajouter(z, "filtre_huile", 3)
	n = 0
	while n < 250 and not o3.is_empty() and int(e.stats.voitures) == 1:
		Partie.minute = minf(Partie.minute + 1.0, 1100.0)
		if Partie.minute >= 750.0 and Partie.minute < 810.0:
			Partie.minute = 810.0
		eq.minute()
		n += 1
	eq.cfg.erreurs = 0
	var gar: Array = car.gestion.G(z).gar
	var prevu: bool = gar.size() == 1
	var revenu := false
	var gratuit := false
	if prevu:
		Partie.jour = int(gar[0].due)
		Partie.minute = 9.0 * 60.0
		for i in 60 * 20:                    # les deux voitures finies quittent leur pont
			if not a.pont_se_libere(z):
				break
			await _images(1)
		await _images(200)
		car.gestion.retours()
		revenu = gar[0].etat == "encours"
		var compte := float(s.compte)
		n = 0
		while n < 250 and int(e.stats.voitures) == 2:
			Partie.minute += 1.0
			eq.minute()
			n += 1
		var reg: Array = car.gestion.G(z).reg
		gratuit = int(e.stats.voitures) == 3 and float(reg[-1].facture) == 0.0 and reg[-1].garantie != null and reg[-2].retour.statut == "fait" and float(s.compte) <= compte
	# trajets : aucun point de passage dans une voiture ou une colonne
	var traverse := 0
	var essais := 0
	var ga: GarageAtelier = a.garages[z]
	var stations := [["rest", 0], ["shelf", 0], ["reception", 0]]
	for i in ga.ponts.size():
		for k: String in ["side", "wheel", "capot"]:
			stations.append([k, i])
	for x: Array in stations:
		for y: Array in stations:
			if x == y:
				continue
			essais += 1
			var p := eq.station(z, x[0], x[1])
			for q: Vector3 in eq.trajet(z, p, eq.station(z, y[0], y[1])):
				var m := maxi(1, ceili(p.distance_to(q) / 0.1))
				for t in m + 1:
					for po: PontElevateur in ga.ponts:
						var l := po.global_transform.affine_inverse() * p.lerp(q, float(t) / m)
						if absf(l.x) < 0.95 and absf(l.z) < 2.3 or absf(absf(l.x) - 1.85) < 0.35 and absf(l.z) < 0.4:
							traverse += 1
				p = q
	Partie.temps_fige = false
	return [garde and fini and prevu and revenu and gratuit and traverse == 0, "voiture en cours retrouvée au chargement (pont levé, roues, plan, réputation, stock) : %s, finie et inscrite : %s ; pièce oubliée → retour prévu : %s, revenue : %s, refaite gratuitement : %s ; %d trajets, %d passages dans une voiture ou une colonne" % [
		garde, fini, prevu, revenu, gratuit, essais, traverse]]


func _test_arnaque_web() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/arnaque_references.json"))
	var car := _car()
	var ar := car.arnaque
	var a := jeu.atelier
	var ecarts := []
	var n := 0
	for x: Dictionary in ref.risques:
		ar.s.susp = x.susp
		var r := ar.risque(x.k)
		n += 1
		if not _egal(r.now, x.r.now, 1e-9) or not _egal(r.later, x.r.later, 1e-9):
			ecarts.append("risque %s à %s : %s / %s" % [x.k, x.susp, r, x.r])
	for x: Dictionary in ref.factures:
		var parts := {}
		for p: Dictionary in Catalogues.pieces():
			parts[p.id] = {"u": 10, "u0": 10}
		for q: Array in [["plaq_av", 0, 80], ["disq_av", 0, 80], ["bougies", 72, 72], ["batterie", 0, 12], ["amort", 55, 55]]:
			parts[q[0]] = {"u": q[1], "u0": q[2]}
		var faits := {}
		for id: String in x.done:
			faits[id] = 1
		var ev := ReglesAtelier.evaluer({"id": "x", "zone": "garage1", "client": "M. Test", "mdl": "clio4", "kind": "citadine", "fp": 1, "taux": 62, "ordre": ["plaq_av"], "symp": null,
			"parts": parts, "done": faits, "reemp": x.reemp, "comp": {}, "promis": 1e9, "fraud": x.fraud}, {"ot": 0.0})
		n += 1
		if not _egal(ev.facture, x.facture) or not _egal(ev.pieces, x.pieces) or not _egal(ev.mainOeuvre, x.mo) or not _egal(ev.fraude.gain, x.gain) or ev.fraude.kinds != x.kinds or ev.fraude.vol != x.vol:
			ecarts.append("facture %s : %s %s %s / %s %s %s" % [x.nom, ev.facture, ev.fraude.gain, ev.fraude.kinds, x.facture, x.gain, x.kinds])
	ar.rnd = func() -> float: return 0.5
	for x: Dictionary in ref.suites:
		car.c.coin = x.id == "patron"
		car.embaucher(x.id)
		ar.lire({})
		car.c.arn = ar.s
		Partie.argent = 5000.0
		a.reputation = 60.0
		Partie.jour = 10
		for y: Dictionary in x.pas:
			if y.kinds[0] == "stock":
				ar.vol_de_stock({"id": "pneus"}, 210.0)
			else:
				ar.apres({}, {"client": "M. Test", "voiture": "Thalie"}, {"fraude": {"kinds": y.kinds, "gain": 84.4}})
			var due := int(ar.s.pend[-1].due)
			ar.jour_suivant(x.force)
			n += 1
			var moi := [due, Partie.argent, a.reputation, float(ar.s.susp), int(ar.s.pris), int(ar.s.fraudes), float(ar.s.gain), (ar.s.pend as Array).size()]
			var web := [y.due, y.argent, y.rep, y.susp, y.pris, y.fraudes, y.gain, y.pend]
			var pareil: bool = str(car.employeur().id) == str(y.emp) and (y.avert as Dictionary).keys().all(func(k: String) -> bool: return int(ar.s.avert.get(k, 0)) == int(y.avert[k]))
			for i in moi.size():
				pareil = pareil and _egal(float(moi[i]), float(web[i]))
			if not pareil:
				ecarts.append("%s %s : %s %s %s / %s %s %s" % [x.quoi, y.kinds, moi, car.employeur().id, ar.s.avert, web, y.emp, y.avert])
	ar.rnd = func() -> float: return randf()
	await _images(2)
	Interface.fermer_tout()
	return [ecarts.is_empty(), "%d cas (32 risques, 7 factures, 8 journées), %d écart(s) %s" % [n, ecarts.size(), " | ".join(ecarts.slice(0, 4))]]


## Voiture prête à rendre : plaquettes avant commandées et faites, bougies usées non changées.
func _voiture_faite(a: Atelier) -> Dictionary:
	a.gestes_detailles = false
	for x: Dictionary in a.ordres.duplicate():
		a._faire_partir(x)
	var o := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "clio4", "rend": false}, "garage1")
	if o.is_empty():
		return o
	a.accepter(o)
	o.ordre = ["plaq_av"]
	o.symp = null
	o.rend = false
	o.promis = 1e9
	o.parts.plaq_av = {"u": 0, "u0": 80}
	o.parts.bougies = {"u": 78, "u0": 78}
	o.parts.batterie = {"u": 60, "u0": 60}
	o.done = {"plaq_av": 1}
	o.rem = {}
	return o


func _test_arnaque_jeu() -> Array:
	var car := _car()
	var ar := car.arnaque
	var a := jeu.atelier
	Partie.temps_fige = true
	Partie.jour = 3
	Partie.minute = 10.0 * 60.0
	Partie.argent = 1000.0
	a.reputation = 40.0
	car.embaucher("meca")
	ar.lire({})
	car.c.arn = ar.s
	# écran de rendu : « Gonfler la main-d'œuvre », la facture monte, le risque est affiché ; rien vu au comptoir
	var o := _voiture_faite(a)
	if o.is_empty():
		return [false, "aucun client"]
	var honnete := float(a.evaluer(o).facture)
	PanneauxAtelier.rendre(a, o)
	await _images(2)
	var bouton: bool = _panneau() != null and _panneau().appuyer("Gonfler la main-d'œuvre (+%s)" % Partie.euros(ar.surplus(o, "mo")))
	await _images(2)
	var gonflee := float(a.evaluer(o).facture)
	# les pièces non changées : un seul bouton, qui dit combien sont cochées, rouvert tout seul si l'une l'est, la sélection reste dessus
	var boutons := func(debut: String) -> Array:
		return _panneau().boutons().filter(func(b: Button) -> bool: return debut in b.text)
	var ids := Arnaque.fantomes(o)
	var plie: bool = ids.size() >= 2 and boutons.call("sans changer la pièce").is_empty() and boutons.call("Facturer des pièces non changées… (0 cochée)").size() == 1
	_panneau().appuyer("Facturer des pièces non changées… (0 cochée)")
	await _images(8)
	var choisi := jeu.get_viewport().gui_get_focus_owner() as Button
	plie = plie and boutons.call("sans changer la pièce").size() == ids.size() and choisi != null and choisi.text.begins_with("Replier les pièces non changées (0")
	(boutons.call("sans changer la pièce")[0] as Button).pressed.emit()
	await _images(8)
	choisi = jeu.get_viewport().gui_get_focus_owner() as Button
	plie = plie and boutons.call("Replier les pièces non changées (1 cochée)").size() == 1 and choisi != null and choisi.text.begins_with("✓ Facturer")
	_panneau().appuyer("Replier les pièces non changées (1 cochée)")
	await _images(8)
	plie = plie and boutons.call("Facturer des pièces non changées… (1 cochée)").size() == 1 and boutons.call("sans changer la pièce").is_empty()
	ar._depliees.clear()
	PanneauxAtelier.rendre(a, o)
	await _images(4)
	plie = plie and boutons.call("✓ Facturer").size() == 1
	Arnaque.basculer(o, "fant:" + str(ids[0]))      # décochée : la suite ne porte que sur la main-d'œuvre
	Interface.fermer_tout()
	PanneauxAtelier.rendre(a, o)
	await _images(4)
	ar.rnd = func() -> float: return 0.99
	_panneau().appuyer("Rendre les clés")
	await _images(2)
	var passee: bool = (ar.s.pend as Array).size() == 1 and int(ar.s.fraudes) == 1 and gonflee > honnete and o.etat != "travail"
	Interface.fermer_tout()
	# pièce fantôme repérée au comptoir : note 1, facture honnête, avertissement ; au deuxième, licencié
	ar.rnd = func() -> float: return 0.0
	var o2 := _voiture_faite(a)
	Arnaque.basculer(o2, "fant:bougies")
	var fantome := float(a.evaluer(o2).facture)
	var rep := a.reputation
	var job := a.rendre(o2)
	var vue: bool = int(job.get("note", 0)) == 1 and float(job.facture) < fantome and a.reputation <= rep - 6.0 and int(ar.s.avert.get("meca", 0)) == 1 and car.employeur().id == "meca"
	var o3 := _voiture_faite(a)
	Arnaque.basculer(o3, "mo")
	a.rendre(o3)
	await _images(2)
	var licencie: bool = car.employeur().id == "aucun" and _panneau() != null
	Interface.fermer_tout()
	# facture honnête : aucun soupçon de plus ; carnet et sauvegarde
	car.embaucher("meca")
	var pris := int(ar.s.pris)
	a.rendre(_voiture_faite(a))
	var honnete_ok: bool = int(ar.s.pris) == pris and (ar.s.pend as Array).size() == 1
	var carnet := ar.texte_carnet().contains("Honnêteté")
	var garde: Variant = JSON.parse_string(JSON.stringify(car.c.arn))
	ar.lire(garde)
	car.c.arn = ar.s
	var sauve: bool = int(ar.s.pris) == pris and (ar.s.pend as Array).size() == 1
	ar.rnd = func() -> float: return randf()
	Partie.temps_fige = false
	return [bouton and plie and passee and vue and licencie and honnete_ok and carnet and sauve, "pièces non changées repliées : %s ; bouton : %s ; facture %s → %s, passée au comptoir : %s ; pièce fantôme repérée (note %s) : %s ; licencié au 2e avertissement : %s ; facture honnête sans suite : %s ; carnet : %s ; sauvegarde : %s" % [
		plie, bouton, Partie.euros(honnete), Partie.euros(gonflee), passee, job.get("note"), vue, licencie, honnete_ok, carnet, sauve]]


## Comptoir de Pièces Auto Express comme sur le web (js/41 shop), ouvert aussi par les magasins des régions ; garage8 et
## concession des Pins pris en charge quand la région les construit.
func _test_regions() -> Array:
	var car := _car()
	var a := jeu.atelier
	Partie.argent = 500.0
	a.inventaire.objets.clear()
	a.inventaire.outils.erase("cle_dyn")
	a.inventaire.ajouter({"k": "usagee", "id": "batterie", "u": 90, "job": "x"})
	var acces: AccesMonde = jeu.find_children("*", "AccesMonde", true, false)[0]
	acces.ouvrir(Monde.zone("pieces3"))
	await _images(2)
	var nom_ok: bool = _panneau() != null and _panneau().titre == str(Monde.zone("pieces3").nom)
	var piece: bool = _panneau().appuyer("Acheter") and a.inventaire.nombre("neuve", str(Catalogues.pieces()[0].id)) == 1
	_panneau().choisir_onglet(1)
	var outil: bool = _panneau().appuyer("Acheter") and a.inventaire.a_outil("cle_dyn")
	var avant := Partie.argent
	_panneau().choisir_onglet(2)
	var f := OccasionPieces.ferraille({"k": "usagee", "id": "batterie", "u": 90})
	var ferraille: bool = _panneau().appuyer("Vendre à la ferraille") and _egal(Partie.argent, avant + f) and f > 0.0
	Interface.fermer_tout()
	# à l'approche des Pins : garage à l'atelier, occasions sur le parking des concessions
	var sans := not a.garages.has("garage8")
	var reg: Regions = Regions.instance
	await reg.preparer_autour(0.0, 1400.0, true)
	await _images(20)
	var garage: bool = a.garages.has("garage8") and (a.garages.garage8 as GarageAtelier).ponts.size() == 2 and (a.garages.garage8 as GarageAtelier).nom == "Garage des Pins"
	acces.ouvrir(Monde.zone("garage8"))
	await _images(1)
	var presente: bool = _panneau() != null
	Interface.fermer_tout()
	var t0 := Time.get_ticks_msec()              # une occasion attend que son modèle soit calculé en arrière-plan
	while not car._a_exposer.is_empty() and Time.get_ticks_msec() - t0 < 60000:
		await _images(1)
	var expos := {}
	for cid: String in ["concess_bm", "concess2"]:
		var n: Node3D = car.parkings.get(cid)
		expos[cid] = n.get_child_count() if n != null else 0
	var attendu: int = Concessions.parking("concess_bm", Partie.jour, car.c.deal.sold).filter(func(x: Dictionary) -> bool: return not x.is_empty()).size()
	var ok: bool = nom_ok and piece and outil and ferraille and sans and garage and presente and int(expos.concess_bm) == attendu and attendu > 0
	return [ok, "« %s » : pièce %s, outil %s, ferraille %s (%s) ; garage8 absent au départ : %s, puis pris par l'atelier : %s, accueil : %s ; occasions exposées %s (attendu %d)" % [
		Monde.zone("pieces3").nom, piece, outil, ferraille, Partie.euros(f), sans, garage, presente, expos, attendu]]


func _test_immo_web() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/immobilier_references.json"))
	var car := _car()
	var im := car.immo
	var a := jeu.atelier
	Partie.temps_fige = true
	Partie.argent = 900000.0
	Partie.jour = 10
	Partie.minute = 600.0
	a.reputation = 70.0
	car.c.dipl = {"cap": 1, "bts": 1, "ing": 1}
	for k: Array in ReglesCarriere.competences():
		a.xp[k[0]] = 5000.0
	var ecarts: Array[String] = []
	for x: Dictionary in ref.pas:
		var op: Array = x.op
		var ok := true
		match str(op[0]):
			"acheter":
				ok = im.acheter(op[1], op[2]) == ""
			"vendre":
				ok = im.vendre(op[1]) == ""
			"jours":
				for i in int(op[1]):
					Partie.jour += 1
					car.nouveau_jour(Partie.jour)
			"prendre":
				ok = im.prendre(int(op[1]))
			"garer":
				ok = im.garer_la_mienne()
			"travailler":
				ok = car.travailler_a(op[1])
			"voiture":
				var o: Dictionary = Concessions.catalogue(op[1]).filter(func(q: Dictionary) -> bool: return q.id == op[4])[0]
				ok = car.acheter(o, op[2], op[3]).ok
				(car.c.car as Dictionary).erase("annee")          # reprise du web (toujours 5 ans, 60 000 km) : l'écart voulu a son test (« decouverte »)
		var t := im.totaux()
		var moi := [Partie.argent, car.du(), a.reputation, t.valeur, t.charges, t.biens, im.places_libres()]
		var web := [x.argent, x.du, x.rep, x.valeur, x.charges, x.biens, x.libres]
		var pareil: bool = ok == bool(x.ok) and str(car.voiture_joueur().model) == str(x.voiture) and str(car.employeur().id) == str(x.emp) \
			and (im.s.cars as Array).map(func(v: Dictionary) -> String: return str(v.model)) == x.garees and (car.c.soc as Dictionary).size() == (x.soc as Dictionary).size()
		for i in moi.size():
			pareil = pareil and _egal(float(moi[i]), float(web[i]))
		for z: String in x.soc:
			var so: Dictionary = car.c.soc.get(z, {})
			pareil = pareil and not so.is_empty() and _egal(float(so.compte), float(x.soc[z].compte)) and _pareil((so.prets as Array).map(func(l: Dictionary) -> float: return float(l.rest)), x.soc[z].prets)
		if not pareil:
			ecarts.append("%s : %s %s %s / %s %s" % [op, ok, moi, car.voiture_joueur().model, web, x.voiture])
	Partie.temps_fige = false
	return [ecarts.is_empty(), "%d opérations, %d écart(s) %s" % [(ref.pas as Array).size(), ecarts.size(), " | ".join(ecarts.slice(0, 3))]]


func _test_immo_jeu() -> Array:
	var car := _car()
	var im := car.immo
	var a := jeu.atelier
	Partie.temps_fige = true
	Partie.jour = 5
	Partie.minute = 22.0 * 60.0
	Partie.argent = 400000.0
	a.reputation = 50.0
	car.c.dipl = {"cap": 1}
	a.xp = {"entretien": 900.0, "moteur": 900.0}
	await _a_pied_test()
	var acces: AccesMonde = jeu.find_children("*", "AccesMonde", true, false)[0]
	# le pavillon : panneau rouge sur la façade, fiche à la porte, achat ; le panneau s'en va, la carte aussi
	var affiche: bool = (im._panneaux["loge3"] as Node3D).visible and Monde.zone("loge3").immo
	acces.ouvrir(Monde.zone("loge3"))
	await _images(1)
	var achat: bool = _panneau().appuyer("Acheter comptant (%s)" % Partie.euros(158000.0)) and im.a("loge3") and not (im._panneaux["loge3"] as Node3D).visible and not Monde.zone("loge3").immo
	Interface.fermer_tout()
	# concession : acheter en gardant l'ancienne, prix entier
	var o: Dictionary = Concessions.catalogue("concess")[0]
	var argent0 := Partie.argent
	PanneauxConcession.confirmer(car, "concess", o, "cash", 0)
	await _images(1)
	var garde: bool = _panneau().appuyer("Acheter et garder l'ancienne") and _egal(argent0 - Partie.argent, float(o.prix)) and jeu.voiture.modele_id == str(o.model) and (im.s.cars as Array).size() == 1
	Interface.fermer_tout()
	PanneauxImmo.voitures(car, "loge3")
	await _images(1)
	var reprise: bool = _panneau().appuyer("Prendre au volant") and jeu.voiture.modele_id == "golf4" and str(im.s.cars[0].model) == str(o.model)
	Interface.fermer_tout()
	# coffre et nuit : réveil à 6 h 45, révisions pour la compétence la moins avancée
	a.inventaire.objets.clear()
	a.inventaire.ajouter({"k": "neuve", "id": "bougies", "src": "achat", "paye": 30.0})
	PanneauxImmo.coffre(car, "loge3", 1)
	await _images(1)
	var coffre: bool = _panneau().appuyer("Ranger") and im.coffre("loge3").size() == 1 and a.inventaire.objets.is_empty() and im.vendre("loge3") != ""
	Interface.fermer_tout()
	acces.ouvrir(Monde.zone("loge3"))
	await _images(1)
	var xp0: float = a.xp.values().reduce(func(s: float, v: float) -> float: return s + v, 0.0)
	var dort: bool = _panneau().appuyer("Dormir jusqu'à 6 h 45")
	await _images(130)
	var xp1: float = a.xp.values().reduce(func(s: float, v: float) -> float: return s + v, 0.0)
	var nuit: bool = dort and Partie.jour == 6 and _egal(Partie.minute, 405.0) and _egal(xp1 - xp0, 20.0) and car.find_child("Nuit", false, false) == null
	# un garage à son compte : l'accueil devient le comptoir, un client au tarif du garage
	acces.ouvrir(Monde.zone("garage5"))
	await _images(1)
	var vente: bool = _panneau().appuyer("Acheter comptant (%s)" % Partie.euros(38000.0))
	await _images(1)
	var travail: bool = vente and _panneau().appuyer("Travailler ici à mon compte") and a.zone_travail() == "garage5" and car.garages_possedes() == ["garage5"]
	Interface.fermer_tout()
	Partie.minute = 600.0
	car.apporter("garage5", 1000.0)
	var c := a.faire_venir_client(true, {"tpl": "vidange"}, "garage5")
	var client: bool = c.zone == "garage5" and _egal(float(c.taux), 70.0)
	acces.ouvrir(Monde.zone("garage5"))
	await _images(1)
	var comptoir: bool = _panneau() != null and _panneau().boutons().any(func(b: Button) -> bool: return b.text == "Gérer le garage")
	Interface.fermer_tout()
	# sauvegarde
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.lire(d)
	var sauve: bool = im.a("loge3") and im.a("garage5") and im.coffre("loge3").size() == 1 and (im.s.cars as Array).size() == 1 and car.employeur().zone == "garage5" and is_same(car.c.immo, im.s)
	PanneauxImmo.mes_biens(car)
	await _images(1)
	var biens: bool = _panneau() != null and _panneau().nombre_onglets() == 4
	Interface.fermer_tout()
	Partie.temps_fige = false
	return [affiche and achat and garde and reprise and coffre and nuit and travail and client and comptoir and sauve and biens,
		"panneau « À vendre » : %s ; pavillon acheté : %s ; %s achetée en gardant la Noroît IV : %s, Noroît reprise au garage : %s ; coffre : %s ; nuit jusqu'à 6 h 45, +20 d'expérience : %s ; Rue Basse à son compte : %s, client à 70 €/h : %s, comptoir : %s ; sauvegarde : %s ; mes biens : %s" % [
		affiche, achat, Concessions.nom_offre(o), garde, reprise, coffre, nuit, travail, client, comptoir, sauve, biens]]


func _logis(nom: String) -> Interactif:
	for i in jeu.interactions.liste:
		if i.nom == "logis:" + nom:
			return i
	return null


func _test_logements() -> Array:
	var car := _car()
	var im := car.immo
	var lo := car.logis
	Partie.temps_fige = true
	Partie.jour = 4
	Partie.minute = 600.0
	Partie.argent = 3000000.0
	jeu.atelier.reputation = 80.0
	car.c.dipl = {"cap": 1, "bts": 1}
	car.c.stats.jobs = 12
	await _a_pied_test()
	var err: Array[String] = []
	if lo.entrer("loge1") == "":
		err.append("entré sans titre de propriété")
	for p: Dictionary in Immobilier.catalogue():
		if p.kind == "logement":
			im.acheter(p.id, "rent" if p.id == "loge2" else "cash")
	im.garer({"id": "achat:a", "nom": "Thalie", "kind": "citadine", "color": 0xb03030, "model": "clio4"})
	im.garer({"id": "achat:b", "nom": "208", "kind": "citadine", "color": 0x2f5da8, "model": "p208"})
	# chaque logement : on marche de la porte au fond, sans traverser les murs ; meubles utiles à portée
	var pire := 0.0
	var visites := 0
	for id: String in ["appart", "loge1", "loge2", "loge3", "loge4", "loge5", "loge6", "loge7", "loge8", "loge9"]:
		var r := lo.entrer(id)
		if r != "":
			err.append("%s : %s" % [id, r])
			continue
		visites += 1
		var et := lo.etat()
		pire = maxf(pire, et.ms)
		# chaque fenêtre donne sur la rue ou la campagne, à l'heure qu'il est
		if lo._vues.size() != (Logements.plan(id).win as Array).size() or lo._vues.any(func(m: ShaderMaterial) -> bool: return absf(float(m.get_shader_parameter("jour")) - 1.0) > 0.01):
			err.append("%s : fenêtres sans vue" % id)
		var lieu: int = {"appart": 0, "loge1": 0, "loge2": 0, "loge7": 3, "loge8": 2, "loge9": 4}.get(id, 1)      # immeubles, mer, campagne, montagne, pavillons
		if lo._vues.any(func(m: ShaderMaterial) -> bool: return int(m.get_shader_parameter("lieu")) != lieu):
			err.append("%s : la fenêtre ne montre pas le bon paysage" % id)
		if _logis("sortie") == null or _logis("lit") == null or _logis("coffre") == null or _logis("bureau") == null:
			err.append("%s mal équipé" % id)
		if int(et.diplomes) != 2 or int(et.trophees) < 3 or int(et.maquettes) < 1:
			err.append("%s : décor %s" % [id, et])
		if bool(et.grille) != (id == "loge2"):
			err.append("%s : grille %s" % [id, et.grille])
		var l := Logements.plan(id)
		jeu.pieton.commande_externe = {"avant": 1.0, "courir": true}
		await _images(150)
		var q: Vector3 = lo._racine.to_local(jeu.pieton.global_position)
		if absf(q.y) > 0.1 or absf(q.x) > float(l.iw) * 0.5 or q.z < 0.2 or q.z > float(l.id):
			err.append("%s : joueur en %s" % [id, q])
		jeu.pieton.commande_externe = {}
	var garage: bool = int(lo.etat().voitures) == 0
	lo.entrer("loge1")
	var voit: bool = int(lo.etat().voitures) == 1 and _logis("place0") != null
	_logis("place0").action.call()
	await _images(2)
	var prise: bool = str(car.voiture_joueur().model) == "clio4" and str(im.s.cars[0].model) == "golf4" and jeu.voiture.modele_id == "clio4"
	# commande au bureau : payée de sa poche, livrée au coffre
	var argent0 := Partie.argent
	var a := jeu.atelier
	var cmd := a.commander("loge1", {"bougies": 2}, "express")
	Partie.minute += 100.0
	a._minute()
	var livre: bool = cmd.ok and im.coffre("loge1").size() == 2 and _egal(argent0 - Partie.argent, float(cmd.ord.cout)) and a.stock.qte("loge1", "bougies") == 2
	_logis("bureau").action.call()
	await _images(1)
	var bureau: bool = _panneau() != null and _panneau().titre == "Bureau"
	Interface.fermer_tout()
	# partie enregistrée à l'intérieur : on s'y retrouve
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.lire(d)
	await _images(2)
	var sauve := lo.dedans == "loge1"
	lo.sortir()
	await _images(5)
	var porte: Vector2 = Monde.zone("loge1").porte
	var dehors: bool = lo.dedans == "" and Vector2(jeu.pieton.global_position.x, jeu.pieton.global_position.z).distance_to(porte) < 0.5 and jeu.pieton.global_position.y > -0.5 and jeu.ville.visible and _logis("lit") == null
	Partie.temps_fige = false
	# la visite de la Corniche a lancé la construction de la région : la laisser finir (le moteur plante si on quitte au milieu)
	for k in 3000:
		if Regions.instance._en_cours.is_empty() and Regions.instance._file.is_empty():
			break
		await _images(1)
	return [err.is_empty() and visites == 10 and garage and voit and prise and livre and bureau and sauve and dehors,
		"%d logements visités, construction au pire %.0f ms ; voiture au garage : %s, prise au volant : %s ; commande livrée au coffre (%s) : %s ; bureau : %s ; sauvegarde dedans : %s ; sortie devant la porte : %s ; erreurs : %s" % [
		visites, pire, voit, prise, Partie.euros(float(cmd.ord.cout)) if cmd.ok else cmd.why, livre, bureau, sauve, dehors, ", ".join(err.slice(0, 5)) if not err.is_empty() else "aucune"]]


func _test_usines() -> Array:
	var car := _car()
	var us := car.usines
	Partie.temps_fige = true
	Partie.minute = 600.0
	Partie.argent = 3000000.0
	jeu.atelier.reputation = 80.0
	car.c.dipl = {"cap": 1, "bts": 1, "ing": 1}
	await _a_pied_test()
	var err: Array[String] = []
	var ms := []
	for id: String in ["usine1", "usine2"]:
		PanneauxImmo.fiche(car, id)
		await _images(1)
		if not _panneau().appuyer("Entrer"):
			err.append("%s : pas de visite proposée" % id)
		await _images(60)
		if us.dedans != id:
			err.append("%s : on n'entre pas" % id)
			continue
		ms.append(int(us.duree_ms))
		# l'équipe est à son poste, sans gêner : personne sur la chaîne ni dans l'entrée
		var equipe := us._racine.get_node_or_null("Equipe") as EquipeUsine
		for i in 200:      # une personne posée toutes les trois images
			if equipe == null or equipe.complet():
				break
			await _images(1)
		var t0 := Time.get_ticks_msec()      # les voitures aussi, quand leur modèle est calculé, en fond : en temps réel, pas en images
		while not jeu.get_tree().get_nodes_in_group("voitures_differees").is_empty() and Time.get_ticks_msec() - t0 < 60000:
			await _images(1)
		if us._unites.any(func(u: Dictionary) -> bool: return (u.finie as Carrosserie).modele.is_empty() or (u.brute as Carrosserie).modele.is_empty()):
			err.append("%s : voitures jamais bâties" % id)
		if equipe == null or not equipe.complet() or equipe.gens.size() < (12 if id == "usine2" else 8):
			err.append("%s : équipe incomplète" % id)
		else:
			for x: Dictionary in equipe.gens:
				var o: Vector3 = x.ici
				if x.porteur == null and (absf(o.z - float(us._chaine.z)) < 1.5 and absf(o.x) < float(us._chaine.long) * 0.5 or absf(o.x) < 1.6 and o.z > float(Usines.SALLES[id].d) * 0.5 - 6.0):
					err.append("%s : quelqu'un sur la chaîne ou dans l'entrée en %s" % [id, o])
		# la chaîne avance et les voitures passent de la plateforme à la voiture peinte
		var x0: float = (us._unites[1].r as Node3D).position.x
		await _images(60)
		if absf((us._unites[1].r as Node3D).position.x - x0) < 0.5:
			err.append("%s : chaîne arrêtée" % id)
		var stades := {}
		for u: Dictionary in us._unites:
			stades[u.stade] = 1
		if stades.size() < 2:
			err.append("%s : stades %s" % [id, stades.keys()])
		# marcher droit devant : la chaîne arrête le joueur, il reste dans la salle
		jeu.pieton.commande_externe = {"avant": 1.0, "courir": true}
		await _images(300)
		jeu.pieton.commande_externe = {}
		var q: Vector3 = us._racine.to_local(jeu.pieton.global_position)
		if q.z < float(us._chaine.z) or absf(q.x) > float(Usines.SALLES[id].w) * 0.5 or absf(q.y) > 0.1:
			err.append("%s : joueur en %s" % [id, q])
		if id == "usine2":
			us.lancer_banc()
			await _images(300)
			if us.regime < 4500.0:
				err.append("banc à %d tr/min" % us.regime)
		PanneauxImmo.bureau_etudes(car, id)
		await _images(1)
		if not _panneau().appuyer("Voir la fiche d'achat"):
			err.append("%s : pas de fiche d'achat au bureau" % id)
		await _images(1)
		Interface.fermer_tout()
		us.sortir()
		await _images(3)
		if us.dedans != "" or not jeu.ville.visible or Vector2(jeu.pieton.global_position.x, jeu.pieton.global_position.z).distance_to(Monde.zone(id).porte) > 0.5:
			err.append("%s : sortie" % id)
	car.immo.acheter("usine1", "cash")
	PanneauxImmo.bureau_etudes(car, "usine1")
	await _images(1)
	(_panneau().find_children("*", "LineEdit", true, false)[0] as LineEdit).text = " Automobiles Vallon "
	var marque: bool = _panneau().appuyer("Enregistrer le nom") and str(car.immo.s.get("brand", "")) == "Automobiles Vallon"
	Interface.fermer_tout()
	Partie.temps_fige = false
	return [err.is_empty() and marque, "construction %s ms ; nom de la marque gardé : %s ; erreurs : %s" % [ms, marque, ", ".join(err) if not err.is_empty() else "aucune"]]


func _test_admin() -> Array:
	var car := _car()
	var a := jeu.atelier
	Partie.temps_fige = true
	Partie.minute = 600.0
	a.gestes_detailles = false
	var bouton: bool = jeu.menu._principal.get_children().any(func(n: Node) -> bool: return n is Button and (n as Button).text == "Mode administrateur…")
	Admin.ouvrir(car)
	await _images(1)
	var actif: bool = _panneau().appuyer("Activer le mode administrateur") and Admin.actif(car) and Partie.argent == Admin.ARGENT and car.niveau("moteur") == 10 and a.reputation == 100.0 and (car.c.dipl as Dictionary).has("ing") and a.inventaire.a_outil("valise")
	Partie.depenser(6000000.0)
	await _images(2)
	var illimite := Partie.argent == Admin.ARGENT
	await _images(1)
	_panneau().choisir_onglet(1)
	var venue: bool = _panneau().appuyer(str(ReglesAtelier.modele_travaux("plaq_av")[1])) and Admin.voiture(car).get("ordre", []) == ["plaq_av"]
	var o := Admin.voiture(car)
	a.accepter(o)
	await _images(1)
	_panneau().choisir_onglet(0)
	var pieces: bool = _panneau().appuyer("Pièces neuves de l'ordre") and a.inventaire.nombre("neuve", "plaq_av") == 1
	await _images(1)
	var fini: bool = _panneau().appuyer("Finir le travail") and (o.done as Dictionary).has("plaq_av")
	fini = fini and not o.has("auto")                          # comme le web : l'expérience entière
	var panne: bool = Admin.faire_venir(car, {"symp": "feu"}) == ""
	await _images(1)
	var outils: bool = _panneau().appuyer("Outils") and _panneau().titre == "Établi"
	Interface.fermer_tout()
	a.gestes_detailles = true
	Admin.ouvrir(car)
	var gestes: bool = _panneau().appuyer("Tout par les boutons") and not a.gestes_detailles
	await _images(1)
	gestes = gestes and _panneau().appuyer("Gestes réels") and a.gestes_detailles
	Admin.regler_gestes(car, false)
	Admin.regler(car, false)
	gestes = gestes and a.gestes_detailles                     # le réglage part avec le mode
	Admin.regler(car, true)
	Interface.fermer_tout()
	Admin.aller(car, "banque")
	await _images(5)
	var porte: Vector2 = Monde.zone("banque").porte
	var la: bool = jeu.mode == "pieton" and Vector2(jeu.pieton.global_position.x, jeu.pieton.global_position.z).distance_to(porte) < 2.0
	Partie.temps_fige = false
	return [bouton and actif and illimite and venue and pieces and fini and panne and la and outils and gestes, "outils : %s ; gestes réels ou boutons : %s ; bouton du menu : %s ; activé : %s ; argent illimité : %s ; plaquettes : %s, pièces : %s, finies : %s ; panne : %s ; devant la banque : %s" % [outils, gestes, bouton, actif, illimite, venue, pieces, fini, panne, la]]


## Fait passer des journées minute par minute (la nuit repose les salariés) ; les voitures rendues quittent la scène aussitôt.
func _passer_jours(car: Carriere, n: int) -> void:
	var a := jeu.atelier
	for d in n:
		Partie.minute = 300.0
		for i in 710:
			car.employes.minute()
		Partie.jour += 1
		Partie.minute = 470.0
		Partie.nouveau_jour.emit(Partie.jour)
		car.employes._derniere = -1.0
		while Partie.minute < 1200.0:
			Partie.minute += 1.0
			car.employes.minute()
			car.patron.surveiller_heure()
			a.stock.livrer(a.t_abs())
			for o: Dictionary in a.ordres.duplicate():
				if o.get("etat", "") == "depart":
					a._fin_client(o)
			if int(Partie.minute) % 60 == 0:
				car.employes._derniere = -1.0   # sinon Employes.avancer rejouerait les minutes déjà jouées ici
				await _images(1)


## Scénario web 56 (cumul) : un mécanicien fait tourner le garage sans le joueur, qui touche sa paie ailleurs.
func _test_cumul() -> Array:
	var car := _devenir_patron()
	var pa := car.patron
	var eq := car.employes
	var z := "garage1"
	Partie.temps_fige = true
	Partie.jour = 1
	Partie.minute = 470.0
	jeu.atelier.arrivees_automatiques = false
	jeu.atelier.reputation = 40.0
	eq.cfg = {"erreurs": 1, "ailleurs": 0.0, "maladie": 0.0}
	car.gestion.garantie_active = false   # comme le scénario web
	eq.rng.seed = 55
	pa.rng.seed = 55
	jeu.atelier._rng.seed = 55
	var rg := RandomNumberGenerator.new()
	rg.seed = 55
	car.gestion.rnd = func() -> float: return rg.randf()
	Societe.op(car.societe(z), 20000.0, "test", "cap")
	pa.suivre_courantes(z, 1, 3)
	pa.G(z).auto.budget = 800
	var cv := ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.5, "cv1", Partie.jour)
	eq.G(z).cv.append(cv)
	var e := eq.embaucher(z, "cv1", 2100.0)
	for k: String in e.sk:
		if k != "accueil":
			e.sk[k] = 3.5
	car.embaucher("brivio")
	Partie.argent = 1000.0
	var debut: bool = car.possede(z) and car.employeur().id == "brivio" and car.societe_active() == ""
	var t0 := Time.get_ticks_msec()
	await _passer_jours(car, 30)
	var ms := Time.get_ticks_msec() - t0
	var b := car.gestion.bord(z, "mois")
	var r := car.gestion.rentabilite(z, str(e.id), "mois")
	var paie := Partie.argent - 1000.0
	var sem := float(car.employeur().sem)
	var mois: bool = car.employeur().id == "brivio" and car.possede(z) and int(r.n) >= 60 and int(b.joueur.n) == 0 and paie >= 3.0 * sem and float(b.benefice) > 0.0 and _egal(float(b.sansVous), float(b.benefice), 1.0) \
		and pa.reputation(z) > 30.0 and (pa.G(z).get("recaps", []) as Array).size() >= 4
	# web, même cas, 4 tirages : 141 à 163 voitures, bénéfice 4 752 à 9 427 €
	# contrat de flotte : plus de clients pendant 7 jours, prime à la fin
	var g := pa.G(z)
	g.contrat = null
	g.rep = maxf(float(g.get("rep", 0.0)), 40.0)
	pa.proposer(z)
	var flux0 := pa.flux(z)
	pa.accepter(z)
	var plus := pa.flux(z) > flux0
	var c: Dictionary = g.contrat
	c.obj = 3
	await _passer_jours(car, 8)
	var flotte: bool = plus and str(c.get("issue", "")) == "reussi"
	# démission : le garage reste ; y revenir ; revente : le poste reste ; garage acheté avec un emploi ailleurs
	car.demissionner()
	var dem: bool = car.possede(z) and car.travailler_au_coin() and car.employeur().id == "patron"
	car.embaucher("brivio")
	car.revendre_garage()
	var vente: bool = car.employeur().id == "brivio" and not car.possede(z)
	Partie.argent = 200000.0
	jeu.atelier.reputation = 70.0
	jeu.atelier.xp["entretien"] = 900.0
	var achat: bool = car.immo.acheter("garage5", "cash") == "" and car.employeur().id == "brivio" and car.possede("garage5") and pa.mine("garage5")
	Partie.temps_fige = false
	return [debut and mois and flotte and dem and vente and achat, "%d voitures rendues par le salarié en 30 jours (%.1f s de calcul) ; bénéfice du garage %s, sans le joueur %s ; paie de Brivio %s (%s par semaine) ; réputation du garage %d ; contrat de flotte : %s ; démission : %s ; revente : %s ; garage acheté : %s" % [
		int(r.n), ms / 1000.0, Partie.euros(float(b.benefice)), Partie.euros(float(b.sansVous)), Partie.euros(paie), Partie.euros(sem), int(pa.reputation(z)), c.get("issue", c.get("statut")), dem, vente, achat]]


## Deux faces de couleurs différentes, dans le même plan et l'une sur l'autre, se disputent l'image : on les cherche au sommet près.
func _test_assises() -> Array:
	var erreurs: Array[String] = []
	var vus := 0
	for t in 5:
		for d: Array in [["sofa", {"w": 1.6}], ["sofa", {"w": 2.2}], ["sofa", {"w": 3.0}], ["armchair", {}]]:
			var m := Meubles.new()
			m.repere(0, 0, 0)
			m.meuble(d[0], d[1], t)
			var faces: Array = []       # [axe et sens, cote, rectangle, couleur], quatre sommets par face
			for k in range(0, m.v.size(), 4):
				var n := m.n[k]
				var axe := n.abs().max_axis_index()
				if m.n[k + 2] != n or n.abs()[axe] < 0.999 or absf(m.v[k][axe] - m.v[k + 2][axe]) > 0.0001:
					continue
				var a := m.v[k]
				var b := m.v[k + 2]
				var u := (axe + 1) % 3
				var w := (axe + 2) % 3
				faces.append([axe * 2 + int(n[axe] > 0.0), a[axe], Rect2(a[u], a[w], b[u] - a[u], b[w] - a[w]).abs(), m.c[k]])
			vus += 1
			for i in faces.size():
				for k in i:
					var f: Array = faces[i]
					var g: Array = faces[k]
					if f[0] == g[0] and absf(f[1] - g[1]) < 0.002 and f[3] != g[3] and f[0] != 2 and (f[2] as Rect2).intersection(g[2]).get_area() > 0.0005:
						erreurs.append("%s %s confort %d : plan %.3f" % [d[0], d[1], t, f[1]])
	return [erreurs.is_empty(), "%d meubles ; erreurs : %s" % [vus, ", ".join(erreurs) if erreurs else "aucune"]]


func _bouton_panneau(debut: String) -> Button:
	for b in _panneau().boutons() if _panneau() else []:
		if b.text.begins_with(debut):
			return b
	return null


func _test_buts() -> Array:
	var car := _car()
	var a := jeu.atelier
	car.embaucher("meca")
	car.c.stats.merge({"jobs": 9, "vid": 2, "paid": 5}, true)
	a.stats.rendues = 9
	var r := {}
	Partie.gagner(100.0 - Partie.argent)
	var o := car.objectif_courant()
	r.cap_cher = "CAP" in str(o.titre) and "600" in str(o.aide)
	# la reprise est prête, le CAP trop cher : c'est elle que l'on montre
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
	a.reputation = 30.0
	car.c.dipl["cap"] = 1
	Partie.gagner(1900.0 - Partie.argent)
	o = car.objectif_courant()
	r.reprise = str(o.titre) == "Reprendre le Garage du Coin" and "1 800" in str(o.aide).replace("\u202f", " ").replace("\u00a0", " ")
	r.toujours_une_aide = car.objectifs().all(func(g: Dictionary) -> bool: return not (g.manque as Array).is_empty() or str(g.get("pret", "")) != "")
	r.repris = car.reprendre_garage() == ""
	r.patron = "Recrutez" in str(car.objectif_courant().aide)
	# un appui sur « Revendre » ou « Ne plus travailler ici » ne fait que demander
	for x: Array in [["Revendre le garage", "Annuler"], ["Ne plus travailler ici", "Annuler"], ["Ne plus travailler ici", "Ne plus travailler ici"]]:
		Interface.fermer_tout()
		if str(x[0]).begins_with("Revendre"):
			PanneauxAtelier.comptoir(a, "garage1")
		else:                                   # quitter son poste : « Ma carrière » seulement
			PanneauxCarriere.carriere(car)
		await _images(12)
		_bouton_panneau(x[0]).pressed.emit()
		await _images(12)
		r["demande_" + str(x[0]) + str(x[1])] = car.c.emp == "patron" and car.c.coin and _bouton_panneau("Annuler") != null
		_bouton_panneau(x[1]).pressed.emit()
		await _images(12)
	r.parti = car.c.emp == "aucun" and car.c.coin
	# réponse à un bouton : devant la fenêtre, et elle suit la fenêtre qui la remplace
	Interface.effacer_notifications()
	Interface.notifier("Essai de message.", "bien")
	Interface.fermer_tout()
	PanneauxAtelier.comptoir(a, "garage1")            # la fenêtre s'ouvre après le message
	var devant := Interface.get_node("Racine/NotificationsDevant") as Control
	r.devant = devant.get_child_count() > 0 and devant.get_index() > _panneau().get_index()
	r.opaque = devant.get_children().all(func(n: Node) -> bool: return ((n as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a == 1.0)
	Interface.fermer_tout()
	r.rendu = devant.get_child_count() == 0 and "Essai de message." in Interface.notifications_visibles()
	return [r.values().all(func(v: bool) -> bool: return v), str(r)]


func _test_objectif_a_deux() -> Array:
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	var l := []
	for i in 2:
		var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false})
		a.accepter(o)
		l.append(o)
	var qui := a.qui
	a.qui = "h"
	l[0].resp = "g"
	l[1].resp = "h"
	var la_mienne: bool = PremierClient.premiere(a).get("id", "") == l[1].id
	var aide := str(PremierClient.etape(a).aide)
	l[1].resp = "g"
	var plus_rien := PremierClient.premiere(a).is_empty()
	a.qui = qui
	for o: Dictionary in l:
		o.resp = ""
	var pieces: Dictionary = PremierClient.pieces(a, l[0])
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	var s := jeu.get_node("PartieADeux") as PartieADeux      # l'hôte sans les conditions l'apprend avant de dire oui
	a.reputation = 0.0
	s._hote = true
	var p := PanneauxReseau.repondre_achat(s, "garage5", 12000.0)
	var dit := MotsBE.lu(p)
	p.fermer()
	s._hote = false
	var prevenu := "il vous manque : " in dit
	var refus := (jeu.get_meta("carriere") as Carriere).immo.acheter_a_deux("garage5", 9000.0, 9000.0, "x", "Tom")
	return [la_mienne and plus_rien and prevenu and "Il manque à l'hôte" in refus and pieces.prendre.size() + pieces.rupture.size() == 1, refus + " ; hôte prévenu %s ; " % prevenu + "la mienne %s ; tout à l'ami : rien à dire %s ; pièces citées %s ; « %s »" % [la_mienne, plus_rien, pieces, aide]]


func _test_pont_reserve() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var eq := car.employes
	var z := "garage1"
	var r := {}
	eq.lire({})
	car.c.equipe = eq.etat
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	Partie.jour = 12
	Partie.minute = 600.0
	r.avant_salarie = eq.limite(z) == 1
	eq.G(z).cv.append(ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.8, "cvr", Partie.jour))
	eq.embaucher(z, "cvr", 2100.0)
	eq.staff(z)[0].etat = "present"
	var venir := func() -> int:            # l'équipe essaie de remplir le garage
		for i in 6:
			eq.G(z).next = 0
			eq._clients(z)
		return eq.voitures(z).size()
	r.chez_lui = eq.limite(z) == 1 and venir.call() == 1 and a.ponts_libres(z).size() == 1
	r.garantie = eq.client(z, {"travaux": ["batterie"], "garantie": {"rec": 1}}).is_empty() and a.ponts_libres(z).size() == 1
	var dit := MotsBE.lu(PanneauxEmployes.bureau(car, z))
	Interface.fermer_tout()
	r.dit = "Un pont vous reste réservé" in dit
	r.garage = PremiersPasPatron.en_ce_moment(car, z).any(func(x: Array) -> bool: return x[0] == "Ponts")
	car.embaucher("ventoux")               # employé ailleurs : l'équipe a les deux
	r.ailleurs = eq.limite(z) == 2 and venir.call() == 2 and a.ponts_libres(z).is_empty()
	car.embaucher("patron")                # il revient : la deuxième voiture reste, aucune autre n'arrive
	r.finie = venir.call() == 2 and eq.limite(z) == 1
	a.retirer_equipe(eq.voitures(z)[0])
	r.rendu = venir.call() == 1
	var conseil := eq.manque_de_ponts(z, "mecanicien")
	r.conseil = "Un pont vous reste réservé" in conseil and "a un seul" in conseil
	var g: GarageAtelier = a.garages[z]
	var tous := g.ponts
	g.ponts = tous.slice(0, 1)
	r.un_pont = not eq.pont_reserve(z) and eq.limite(z) == 1
	g.ponts = tous
	for x: Dictionary in eq.voitures(z):
		a.retirer_equipe(x)
	eq.lire({})
	car.c.equipe = eq.etat
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; « %s »" % [r, conseil]]


func _test_dernier_pont() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var eq := car.employes
	var z := "garage1"
	var r := {}
	eq.lire({})
	car.c.equipe = eq.etat
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	Partie.jour = 12
	eq.G(z).cv.append(ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.8, "cvr", Partie.jour))
	eq.embaucher(z, "cvr", 2100.0)
	eq.staff(z)[0].etat = "present"
	car.embaucher("ventoux")
	var oter := func(o: Dictionary) -> void:
		var v := a.voiture_de(o)
		a.fermer_a_moi(o, v)
		jeu.retirer_voiture(v)
	var venir := func(minute: float, options := {}) -> bool:      # un client simple arrive à cette heure ; il repart aussitôt
		Partie.minute = minute
		var o := eq.client(z, {"travaux": ["batterie"], "mdl": "clio4"}.merged(options))
		if not o.is_empty():
			oter.call(o)
		return not o.is_empty()
	var pris: Dictionary = a.client_equipe(z, {"travaux": ["batterie"], "mdl": "clio4"}, {"niveaux": func(_c: String) -> int: return 3})
	r.un_libre = a.ponts_libres(z).size() == 1
	r.sans_depot = not eq.dernier_pont(z) and venir.call(1130.0)
	Partie.minute = 600.0
	var depot := {}
	for i in 8:
		if depot.is_empty():
			depot = a.deposer(z)
	r.depose = not depot.is_empty() and eq.depose_attend(z) and eq.dernier_pont(z)
	r.matin = venir.call(540.0)
	r.soir = not venir.call(1130.0)
	r.garantie = venir.call(1130.0, {"garantie": {"rec": 1}})
	r.dit = PremiersPasPatron.en_ce_moment(car, z).any(func(x: Array) -> bool: return x[0] == "Ponts" and "19 h" in str(x[1]))
	oter.call(pris)
	r.deux_libres = a.ponts_libres(z).size() == 2 and venir.call(1130.0)
	car.embaucher("patron")
	r.a_son_compte = not eq.dernier_pont(z)
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	eq.lire({})
	car.c.equipe = eq.etat
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_ancienne_partie_regles() -> Array:
	var depart: Variant = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	var car := _devenir_patron()
	var a := jeu.atelier
	var eq := car.employes
	var z := "garage1"
	var r := {}
	eq.lire({})
	car.c.equipe = eq.etat
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	Partie.jour = 60
	Partie.minute = 1100.0
	car.c.dipl = {"cap": 1, "bts": 1, "ing": 1}
	a.reputation = 80.0
	a.xp.moteur = 5000.0
	eq.G(z).cv.append(ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.8, "cvr", Partie.jour))
	eq.embaucher(z, "cvr", 2100.0)
	eq.staff(z)[0].etat = "present"
	car.embaucher("ing")
	car.c.grade = 1
	car.c.qual = 1
	car.c.missions = 5
	car.c.mission = {"titre": "Essai", "grade": 1, "cahier": [{"k": "P", "lo": 1, "hi": 5000}], "essais": 2}
	var tard: Dictionary = a.client_equipe(z, {"travaux": ["batterie"], "mdl": "clio4"}, {"niveaux": func(_c: String) -> int: return 3})
	var depot := {}
	for i in 8:
		if depot.is_empty():
			depot = a.deposer(z)
	# ce qu'une version d'avant aurait écrit : ni date de grade, ni jour de mission
	var d: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	var texte := JSON.stringify(d)
	r.sans_dates = not "grade_jour" in texte and not "mission_jour" in texte
	Sauvegarde.appliquer(d)
	await _images(3)
	car = _car()
	eq = car.employes
	a = jeu.atelier
	r.poste = car.c.emp == "ing" and car.possede(z) and eq.staff(z).size() == 1
	r.garde = int(car.c.grade) == 1 and int(car.c.qual) == 1 and int(car.c.missions) == 5 and car.c.mission is Dictionary and int(car.c.mission.essais) == 2
	r.voitures = a.ordres.any(func(o: Dictionary) -> bool: return o.id == tard.id and o.has("staff")) and a.ordres.any(func(o: Dictionary) -> bool: return o.id == depot.get("id") and o.etat == "depot")
	# la mission en cours se finit ; la promotion qui était due n'attend pas dix jours
	var e := LibreBE.new({})
	var rendu := MissionsBE.soumettre(car, e)
	r.mission_finie = rendu.valide and car.c.mission == null and int(car.c.missions) == 6
	car.c.qual = int(MissionsBE.grade(car).need)
	r.promu = (rendu.promotion or MissionsBE.promouvoir(car)) and int(car.c.grade) == 2
	r.ensuite_dix_jours = MissionsBE.jours_restants(car) == 10
	r.nouvelle_mission = MissionsBE.mission_possible(car)
	MissionsBE.nouvelle(car)
	r.une_par_jour = not MissionsBE.mission_possible(car)
	# le dernier pont, dans la partie rechargée
	Partie.minute = 1130.0
	r.dernier_pont = eq.dernier_pont(z) and eq.client(z, {"travaux": ["batterie"], "mdl": "clio4"}).is_empty()
	# enregistrée avec les règles, elle garde les dates
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire())))
	await _images(3)
	r.dates = MissionsBE.jours_restants(_car()) == 10 and not MissionsBE.mission_possible(_car())
	Sauvegarde.appliquer(depart)
	await _images(3)
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_etapes_epargne() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var r := {}
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	a.stock.cmd.clear()
	car.c.stats.merge({"jobs": 40, "vid": 3, "paid": 40, "depots": 1}, true)
	a.reputation = 100.0
	a.xp = {"entretien": 900.0, "moteur": 900.0}
	car.c.libre = null
	car.immo.s.brand = ""
	Partie.jour = 40
	Partie.minute = 660.0
	car.societe("garage1").ex.debut = 5
	var ids := func() -> Array: return car.objectifs().map(func(g: Dictionary) -> String: return str(g.id)).filter(func(i: String) -> bool: return i.begins_with("etape:"))
	Partie.argent = 3000.0
	r.rien = ids.call() == []
	Partie.argent = 4000.0                    # la moitié des 7 600 € d'apport
	r.garage = ids.call() == ["etape:garage5"] and car.objectif_courant().zone == "garage5"
	PanneauxImmo.fiche(car, "garage5")
	Interface.fermer_tout()
	r.garage_vu = ids.call() == []
	Partie.argent = 12500.0
	r.nom = ids.call() == ["etape:nom"] and car.objectif_courant().zone == "terrain" and "26" in str(car.objectif_courant().aide)
	PanneauxImmo.terrain(car)
	var champ := _panneau().find_children("*", "LineEdit", true, false)[0] as LineEdit
	champ.text = "Automobiles du Test"
	_panneau().appuyer("Enregistrer le nom")
	Interface.fermer_tout()
	r.nom_garde = str(car.immo.s.brand) == "Automobiles du Test" and ids.call() == []
	Partie.argent = 25000.0
	r.usine = ids.call() == ["etape:usine"]
	Partie.emettre("carriere:entre_usine", {"bien": "usine1"})
	r.usine_vue = ids.call() == []
	Partie.argent = 37000.0
	r.voiture = ids.call() == ["etape:voiture"] and car.objectif_courant().zone == "bureau"
	car.c.libre = {}
	var e := LibreBE.new(car.c.libre)
	r.ouvrir_ne_suffit_pas = ids.call() == ["etape:voiture"]
	e.charger_base((e.table("PRESETS") as Dictionary).keys()[-1])
	r.dessinee = ids.call() == []
	# laissée de côté : elle quitte l'écran au bout de cinq jours, et reste dans la liste
	car.c.libre = null
	car._minuterie = 0.0
	await _images(3)
	r.a_l_ecran = str(car.objectif_courant().get("id", "")) == "etape:voiture"
	Partie.jour = 45
	r.lassee = str(car.objectif_courant().get("id", "")) != "etape:voiture" and ids.call() == ["etape:voiture"]
	Partie.jour = 40
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.lire(d)
	r.relue = (car.c.etapes as Dictionary).has("etape:voiture") and str(car.immo.s.brand) == "Automobiles du Test"
	Partie.argent = 900.0
	car.immo.s.brand = ""
	car.c.erase("etapes")
	for k: String in ["usine_vue", "vu_garage5"]:
		car.c.stats.erase(k)
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_dessin_repris() -> Array:
	var car := _car()
	var a := jeu.atelier
	var r := {}
	var garde: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.c.coin = true
	car.embaucher("patron")
	a.reputation = 100.0
	a.xp = {"moteur": ReglesCarriere.xp_niveau(8)}
	Partie.argent = 60000.0
	car.c.libre = {}
	var libre := LibreBE.new(car.c.libre)
	libre.charger_base("supercar")
	libre.S.name = "Mon idée"
	libre.calculer()
	r.fondee = car.fonder_marque("Automobiles du Test")
	var e := car.marque
	var caisse := float(e.G.cash)
	var ecran := EcranMarque.ouvrir(car)
	ecran.nouvelle_voiture()
	await _images(3)
	r.propose = "Partir de « Mon idée »" in MotsBE.lu(_panneau())
	_panneau().appuyer("Partir de mon dessin")
	await _images(3)
	var dit := MotsBE.lu(_panneau())
	r.liste = "Remplacé" in dit or "Rien n'a dû être remplacé" in dit
	r.reprise = e.S.name == "Mon idée" and e.S.body == "supercar" and e.S.config == "V12" and int(e.G.wiz.max) == 0
	r.budget = float(e.G.cash) == caisse
	var ep := e.epoque()
	r.permis = (OutilsBE.table("ERA_BASE") as Dictionary).keys().all(func(k: String) -> bool: return EpoquesBE.verrou(k, e.S[k], ep).is_empty() or e.S[k] is bool and not e.S[k])
	# une marque qui n'a encore rien recherché : chaque remplacement est dit, et permis
	var techs: Variant = e.G.techs
	var an := int(e.G.y)
	e.G.techs = []
	e.G.y = 1985
	var l := e.concevoir_dessin(car.c.libre.S)
	ecran = EcranMarque.ouvrir(car)
	ecran.montrer_remplacements(l)
	dit = MotsBE.lu(_panneau())
	Interface.fermer_tout()
	ep = e.epoque()
	r.remplace = l.size() >= 4 and "Remplacé" in dit and "→" in dit and e.S.chassis != "carbon" and l.any(func(x: String) -> bool: return x.begins_with("Carrosserie, « Châssis » : Monocoque carbone →"))
	var verrous := func() -> Array: return (OutilsBE.table("ERA_BASE") as Dictionary).keys().filter(func(k: String) -> bool: return not (e.S[k] is bool and not e.S[k]) and not EpoquesBE.verrou(k, e.S[k], ep).is_empty())
	var du_dessin: Array = verrous.call()
	e.concevoir()                          # rien de plus que ce qu'une page blanche contient déjà cette année-là
	r.comme_une_page_blanche = du_dessin.all(func(k: String) -> bool: return verrous.call().has(k))
	e.G.techs = techs
	e.G.y = an
	r.dessin_intact = car.c.libre.S.chassis == "carbon" and car.c.libre.S.name == "Mon idée"
	r.une_fois = ecran.dessin().is_empty()
	Interface.fermer_tout()
	# la page blanche, au choix
	e.G.erase("dessin_repris")
	e.G.wiz = null
	ecran = EcranMarque.ouvrir(car)
	ecran.nouvelle_voiture()
	await _images(3)
	r.page_blanche = _panneau().appuyer("Page blanche") and e.S.name != "Mon idée" and e.S.body != "supercar"
	Interface.fermer_tout()
	await _images(2)
	car.lire(garde)
	car.c.libre = null
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; %s" % [r, dit.replace("\n", " / ").left(900)]]


func _test_idees_du_soir() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var r := {}
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	a.stock.cmd.clear()
	jeu.descendre()
	car.c.stats.merge({"jobs": 40, "vid": 3, "paid": 40, "depots": 1}, true)
	car.c.dipl.merge({"cap": 1, "bts": 1, "ing": 1}, true)
	car.c.libre = null
	a.reputation = 100.0
	a.xp = {"entretien": 900.0, "moteur": 900.0, "liaison": 900.0, "diagnostic": 900.0}
	Partie.argent = 60000.0
	car.c.soirs = SoireesLibres.etat_neuf()
	car.c.soirs.dites = SoireesLibres._phrases(car).keys()
	var dits := []
	Interface.detournees = dits
	var soir := func(j: int) -> String:
		dits.clear()
		Partie.jour = j
		Partie.minute = 21.0 * 60.0
		SoireesLibres.avancer(car)
		SoireesLibres.avancer(car)
		return "|".join(dits.map(func(x: Array) -> String: return x[0]))
	r.trop_tot = soir.call(19) == ""
	var l := {}
	for j in range(20, 52):
		var t: String = soir.call(j)
		if t != "":
			l[j] = t
	var jours: Array = l.keys()
	r.espacees = jours.size() >= 6 and range(1, jours.size()).all(func(i: int) -> bool: return jours[i] - jours[i - 1] >= 4)
	r.une_a_la_fois = l.values().all(func(t: String) -> bool: return not "|" in t and t.begins_with("Soirée libre ? "))
	r.jamais_trop_vite = jours.all(func(j: int) -> bool: return jours.all(func(k: int) -> bool: return j == k or absi(j - k) >= 16 or l[j] != l[k]))
	r.varie = l.values().any(func(t: String) -> bool: return "centre technique vous engagerait" in t) and l.values().any(func(t: String) -> bool: return "est à votre portée" in t) and l.values().any(func(t: String) -> bool: return "région à découvrir" in t)
	# vrai seulement : fait, ce n'est plus proposé
	car.c.regions = Regions.instance.regions.map(func(x: Dictionary) -> String: return str(x.id))
	car.c.libre = {"S": {}}
	car.c.dipl.erase("ing")
	Partie.argent = 100.0
	r.rien_de_faux = not ["region", "dessin", "ingenieur", "logement"].any(func(i: String) -> bool: return SoireesLibres._idees(car).has(i))
	car.c.soirs = SoireesLibres.etat_neuf()
	car.c.soirs.dites = SoireesLibres._phrases(car).keys()
	car.choisir_but(Carriere.AUCUN_BUT)
	r.silence = soir.call(80) == ""
	car.choisir_but("")
	car.c.erase("regions")
	car.c.libre = null
	Interface.detournees = null
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; %s" % [r, " / ".join(jours.map(func(j: int) -> String: return "j%d %s" % [j, l[j]]))]]


func _test_client_employeur() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var r := {}
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	a.inventaire.objets.clear()
	a.stock.cmd.clear()
	jeu.descendre()
	car.c.stats.merge({"jobs": 40, "vid": 3, "paid": 40, "depots": 1}, true)
	Partie.jour = 14
	Partie.minute = 660.0
	Partie.argent = 900.0
	var client := func(zone: String) -> Dictionary: return a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "clio4", "rend": false}, zone)
	client.call("garage1")
	r.chez_soi = car.client_employeur().is_empty()                 # patron dans son garage : l'aide habituelle
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	car.embaucher("ventoux")
	var but_patron := str(car.objectif_courant().titre)
	r.personne = car.client_employeur().is_empty() and str(car.objectif_courant().zone) == "garage1"
	var o: Dictionary = client.call("garage2")
	var g := car.objectif_courant()
	r.aller = g.titre == "Un client vous attend chez Ventoux" and g.zone == "garage2" and str(o.client) in str(g.aide)
	var dep := a.deposer("garage1", {"travaux": ["batterie"], "mdl": "clio4", "rend": false})
	r.depot_pas_touche = car.objectif_courant().zone == "garage2"
	dep.etat = "travail"                                            # clé prise, rien de commencé
	r.cle_prise = car.objectif_courant().zone == "garage2"
	a.stock.ajouter("garage1", "batterie")
	dep.st.capot = 1                                                # voiture à moitié faite : on ne le détourne pas
	r.a_moitie = car.client_employeur().is_empty()
	dep.st.capot = 0
	a.inventaire.ajouter({"k": "neuve", "id": "batterie", "src": "etagere"})
	r.piece_en_main = car.client_employeur().is_empty()
	a.inventaire.objets.clear()
	Partie.minute = 1200.0
	r.soir = car.client_employeur().is_empty()
	Partie.minute = 660.0
	a.accepter(o)
	r.retour = car.client_employeur().is_empty() and car.objectif_courant().titre == but_patron
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	# aller-retour au magasin : court depuis le Garage du Coin, plus long que l'express depuis l'Esplanade
	var t1 := float(StockAtelier.magasin_proche("garage1").minutes)      # mesuré par un robot : 33 et 45
	var t2 := float(StockAtelier.magasin_proche("garage2").minutes)
	r.trajets = t1 > 40.0 and t1 < 55.0 and t2 > t1 and t2 < 65.0 and float(StockAtelier.magasin_proche("garage7").minutes) + StockAtelier.GAIN_MIN > 90.0 and StockAtelier.magasin_proche("garage9").id == "pieces2"
	r.duree = StockAtelier.duree(56.0) == "1 h" and StockAtelier.duree(75.0) == "1 h 20" and StockAtelier.duree(41.0) == "50 min"
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; « %s : %s » puis « %s »" % [r, g.get("titre", ""), g.get("aide", ""), but_patron]]


func _test_panier_patron() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var r := {}
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	a.inventaire.objets.clear()
	a.stock.cmd.clear()
	car.societe("garage1").compte = 3000.0
	while a.stock.prendre("garage1", "alternateur"):
		pass
	for i in 2:
		a.accepter(a.faire_venir_client(true, {"travaux": ["alternateur"], "nom": "Alternateur", "mdl": "clio4", "rend": false}))
	a.stock.cmd.clear()
	(a.jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom == "atelier:garage1:ordinateur")[0] as Interactif).action.call()
	await _images(3)
	r.menu = _panneau().appuyer("Commander des pièces")
	await _images(3)
	var dit := MotsBE.lu(_panneau())
	r.panier = "Panier : 2 pièces" in dit and "2 × Alternateur" in dit
	var b: Array = _panneau().find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text.begins_with("Commander ·"))
	r.comptoir = "Pressé ?" in dit and "Aller-retour : environ %s" % StockAtelier.duree(float(StockAtelier.magasin_proche("garage1").minutes)) in dit and Partie.euros(2.0 * float(Catalogues.piece("alternateur").prix)) in dit
	r.actif = b.size() == 1 and not (b[0] as Button).disabled
	if r.actif:
		(b[0] as Button).pressed.emit()
	await _images(3)
	var solde := float(car.societe("garage1").compte)          # et c'est vrai : le compte du garage paie au comptoir
	var poche := Partie.argent
	r.compte_paie = a.acheter_piece("batterie") == "" and is_equal_approx(float(car.societe("garage1").compte), solde - float(Catalogues.piece("batterie").prix)) and Partie.argent == poche
	r.commande = a.stock.en_commande("garage1", "alternateur") == 2 and PanneauxAtelier.panier_utile(a, "garage1").is_empty()
	Interface.fermer_tout()
	# tout attend demain : le magasin en journée, dormir le soir ; en express, rien à dire
	Partie.jour = 12
	Partie.minute = 920.0
	for x: Dictionary in a.stock.cmd:
		x.due = 13 * 1440 + 540
	var jour_ := car.objectif_courant()
	r.patron_jour = str(jour_.titre).begins_with("Pièce en attente") and "compte du garage" in str(jour_.aide)
	Partie.minute = 1215.0
	r.patron_soir = "allez dormir" in str(car.objectif_courant().titre)
	Partie.minute = 920.0
	for x: Dictionary in a.stock.cmd:
		x.due = 12 * 1440 + 1000
	r.express = car.attente_piece().is_empty()
	# deux clients qui attendent : jamais l'un dans l'autre, même après un chargement
	for x: Dictionary in a.ordres:
		x.ot0 = a.t_ouvert()              # le jour a sauté : sans cela, ils reprendraient leur voiture
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire())))
	await _images(3)
	var debout: Array = a._en_cours("garage1").map(func(x: Dictionary) -> Vector3: return (a._scene[x.id].client as Node3D).global_position)
	r.recharge = debout.size() == 2 and (debout[0] as Vector3).distance_to(debout[1]) > 0.5
	r.lieux = StockAtelier.au("Garage du Coin") + StockAtelier.au("Atelier Ventoux Automobiles") + StockAtelier.au("Ventoux") + StockAtelier.au("la villa") == "au Garage du Coinà l'Atelier Ventoux Automobileschez Ventouxà la villa"
	r.lieux_du = StockAtelier.du("Garage du Coin") + StockAtelier.du("l'appartement du Centre") + StockAtelier.du("le studio") + StockAtelier.du("Atelier Éclat · style") == "du Garage du Coinde l'appartement du Centredu studiode l'Atelier Éclat"
	r.accord = ReglesAtelier.accord("Mlle Benoît", "%s est reparti(e) : il/elle") % "Mlle Benoît" == "Mlle Benoît est repartie : elle" and ReglesAtelier.accord("M. Fabre", "reparti(e)") == "reparti"
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; « %s »" % [r, dit.left(200).replace("\n", " / ")]]


func _test_buts_cumul() -> Array:
	var car := _devenir_patron()
	var a := jeu.atelier
	var r := {}
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	a.inventaire.objets.clear()
	a.stock.cmd.clear()
	var s := car.societe("garage1")
	s.ex.debut = 5
	car.c.stats.merge({"jobs": 40, "vid": 3, "paid": 40, "depots": 1}, true)
	Partie.argent = 900.0
	Partie.jour = 6
	Partie.minute = 660.0
	r.recruter = car.objectif_courant().titre == "Recrutez votre premier salarié"
	Partie.jour = 30
	r.seul = str(car.objectifs()[0].id).begins_with("garage:") and str(car.objectif_courant().titre).begins_with("Acheter un")
	r.reste_au_choix = car.objectifs().any(func(g: Dictionary) -> bool: return g.id == "patron:garage1")
	# le garage gagne, la poche est vide
	Partie.argent = 20.0
	s.compte = 5000.0
	s.ex.ca = 6000.0
	s.ex.ch = 1000.0
	r.se_payer = car.objectif_courant().titre == "Versez-vous de l'argent"
	Partie.argent = 900.0
	r.paye = car.objectif_courant().titre != "Versez-vous de l'argent"
	s.ex.ca = 14000.0                 # les dividendes, 30 % retenus, suffiraient à l'apport
	s.compte = 12000.0
	r.deja_assez = "vous l'avez déjà" in str(car._but_garage().manque[-1])
	# un but prêt laissé de côté : après quelques jours, on rappelle qu'il y en a d'autres
	a.reputation = 100.0
	a.xp = {"entretien": 900.0, "moteur": 900.0}
	Partie.argent = 60000.0
	car.c.but_vu = {"titre": str(car.objectif_courant().titre), "jour": Partie.jour - 2}
	r.pas_lasse = not "Pas envie" in str(car.objectif_courant().aide)
	car.c.but_vu.jour = Partie.jour - 5
	r.lasse = "Pas envie ? Choisissez un autre but" in str(car.objectif_courant().aide)
	Partie.argent = 900.0
	# salarié du garage, et où l'on en est
	car.employes.G("garage1").cv.append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.5, "cvb", Partie.jour))
	car.employes.embaucher("garage1", "cvb", 2100.0)
	car.patron.G("garage1").obj = {"premier": 1, "equipe2": 1, "reserve": 1}
	var grandir := str(car._but_grandir("garage1").manque[0])
	r.avancement = "25 voitures rendues par l'équipe — 0 pour l'instant" in grandir
	car.patron.G("garage1").obj = {"premier": 1, "reserve": 1, "v25": 1, "benef7": 1, "rep60": 1, "v100": 1, "benef30": 1}
	r.plus_de_but = car._but_grandir("garage1").is_empty() and str(car.objectifs()[0].id).begins_with("garage:")      # « deux salariés » seul, déconseillé ici : rien
	car.patron.G("garage1").obj = {"premier": 1, "equipe2": 1, "reserve": 1}
	r.par_jour = absf(Immobilier.par_jour(Immobilier.bien("garage7")) - (1256.0 + 1900.0 / 7.0)) < 2.0
	# employé ailleurs, son garage continue
	car.embaucher("ventoux")
	car.c.dipl.merge({"cap": 1, "bts": 1, "ing": 1}, true)
	var ids: Array = car.objectifs().map(func(g: Dictionary) -> String: return str(g.id))
	r.cumul = ids.any(func(i: String) -> bool: return i.begins_with("garage:")) and "patron:garage1" in ids and "emploi:aurele" in ids
	a.xp = {"entretien": 900.0, "moteur": 900.0, "diagnostic": 900.0, "freinage": 900.0}
	a.reputation = 100.0
	Partie.argent = 60000.0
	r.garage_pret = str(car._but_garage().manque) == "[]"
	var fiche := ""
	# une voiture déposée à son garage n'empêche pas de dire où trouver la pièce de celle qui attend chez Ventoux
	Partie.argent = 900.0
	var dep := a.deposer("garage1", {"travaux": ["batterie"], "mdl": "p208", "rend": false})
	while a.stock.prendre("garage2", "alternateur"):
		pass
	var o := a.faire_venir_client(true, {"travaux": ["alternateur"], "nom": "Alternateur", "mdl": "clio4", "rend": false}, "garage2")
	a.accepter(o)
	a.stock.cmd.clear()
	a.stock.commander_manquantes("garage2", ["alternateur"], "emp", a.t_abs())
	if not dep.is_empty():
		dep.etat = "travail"
	var att := car.attente_piece()
	# au comptoir de son garage : ses voitures d'abord, celles de l'employeur en une ligne ; sa file n'est pas celle de Ventoux
	jeu.descendre()
	jeu.pieton.placer((a.garages.garage1 as GarageAtelier).comptoir.global_position + Vector3(0, 0, 1.0), 0.0)
	a.file = [{"client": "Mme Ailleurs", "ot": a.t_ouvert(), "zone": "garage2"}]
	var au_comptoir := MotsBE.lu(PanneauxAtelier.comptoir(a, "garage1"))
	Interface.fermer_tout()
	fiche = PanneauxAtelier._fiche_ordres(a)
	a.file.clear()
	r.comptoir = not "Mme Ailleurs" in au_comptoir
	r.fiche = "Garage du Coin" in fiche.get_slice("\n", 0) and "1 voiture chez Ventoux" in fiche and not a.nom_voiture(o) + " :" in fiche
	r.attente = not dep.is_empty() and att.get("zone", "") == "pieces" and "attend aussi à votre garage" in str(att.aide)
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; « %s » ; buts : %s ; fiche : %s ; « %s »" % [r, grandir, ids, fiche.replace("\n", " / "), str(att.get("aide", "")).replace("\n", " / ")]]


func _test_attente_piece() -> Array:
	var car := _car()
	var a := jeu.atelier
	var r := {}
	car.embaucher("meca")
	car.c.stats.merge({"jobs": 6, "vid": 2, "paid": 6}, true)
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	a.inventaire.objets.clear()
	a.stock.cmd.clear()
	Partie.jour = 5
	Partie.minute = 660.0
	Partie.argent = 400.0
	while a.stock.prendre("garage1", "batterie"):
		pass
	var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "clio4", "rend": false})
	a.accepter(o)
	a.stock.cmd.clear()                  # l'employeur commande dès l'acceptation ; sans commande, c'est à commander d'abord
	r.commander_dabord = car.attente_piece().is_empty()
	a.commander("garage1", {"batterie": 1}, "next")
	var dits := []
	Interface.detournees = dits
	car._minuterie = 0.0
	await _images(3)
	car._minuterie = 0.0
	await _images(3)
	Interface.detournees = null
	var g := car.objectif_courant()
	var prix := float(Catalogues.piece("batterie").prix)
	r.dit = g.get("zone", "") == "pieces" and Partie.euros(prix) in str(g.aide) and "demain à 9 h" in str(g.aide) and str(g.titre) in car.texte_fiche()
	r.une_fois = dits.filter(func(x: Array) -> bool: return "Pièce en attente" in str(x[0])).size() == 1
	Partie.argent = 5.0
	var pauvre := car.objectif_courant()
	r.sans_argent = pauvre.has("attente") and pauvre.zone == "" and "essai" in str(pauvre.aide)
	car.c.soirs.essai = true
	r.essai_fait = car.attente_piece().has("attente") and not "essai" in str(car.attente_piece().aide)
	Partie.argent = 400.0
	Partie.minute = 1200.0
	r.soir = car.attente_piece().is_empty() and "dormir" in str(car.objectif_courant().titre)
	Partie.jour = 6
	Partie.minute = 500.0
	r.bientot = car.attente_piece().is_empty()
	Partie.jour = 5
	Partie.minute = 660.0
	var o2 := a.faire_venir_client(true, {"travaux": ["filtre_air"], "nom": "Filtre", "mdl": "clio4", "rend": false})
	a.accepter(o2)
	r.autre_travail = car.attente_piece().is_empty()
	a.fermer_a_moi(o2)
	r.revient = car.attente_piece().has("attente")
	for i in ReglesAtelier.INV_MAX:
		a.inventaire.ajouter({"k": "usagee", "id": "huile", "etat": 0.1})
	r.plein = car.attente_piece().get("zone", "") == "pieces" and "vendez-y" in str(car.attente_piece().aide)
	a.inventaire.objets.clear()
	r.achat = a.acheter_piece("batterie") == "" and is_equal_approx(Partie.argent, 400.0 - prix)
	r.reparer = car.attente_piece().is_empty() and PremierClient.phase(a, o) == "monter"
	a.fermer_a_moi(o)
	var releve := {}
	# travail automatique : une panne que le joueur n'a pas cherchée, sa pièce déjà nommée et commandée
	a.inventaire.objets.clear()
	Partie.argent = 400.0
	a.xp["diagnostic"] = ReglesCarriere.xp_niveau(2) + 1.0
	a.xp["electricite"] = ReglesCarriere.xp_niveau(2) + 1.0
	a.xp["entretien"] = ReglesCarriere.xp_niveau(2) + 1.0
	var o3 := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "clio4", "rend": false})
	a.accepter(o3)
	o3.symp = {"id": "voyant", "txt": "", "c": "alternateur", "dn": 1}
	while a.stock.prendre("garage1", "alternateur"):
		pass
	Interface.detournees = dits
	a.auto_preparer(o3)
	var en_auto := car.attente_piece()
	r.auto = "alternateur" in str(en_auto.get("aide", "")) and "batterie" in str(en_auto.get("aide", ""))
	Partie.minute = 1200.0
	r.auto_soir = "dormir" in str(car.objectif_courant().titre)
	Partie.minute = 660.0
	Partie.argent = 2000.0
	a.acheter_piece("alternateur")
	r.auto_reste = o3.has("attendLivraison")
	a.acheter_piece("batterie")
	r.auto_reprend = not o3.has("attendLivraison") and a.auto_preparer(o3) == ""
	a.fermer_a_moi(o3)
	# relevé d'une vraie séance de deux heures, à 90 min : jour 8, 13 h 24, 1 115 €, deux voitures (le maximum), l'une et l'autre sans leur pièce
	a.inventaire.objets.clear()
	a.stock.cmd.clear()
	Partie.jour = 8
	Partie.minute = 804.0
	Partie.argent = 1115.0
	a.xp = {"entretien": ReglesCarriere.xp_niveau(4), "diagnostic": ReglesCarriere.xp_niveau(4), "electricite": ReglesCarriere.xp_niveau(2), "liaison": ReglesCarriere.xp_niveau(2)}
	for id: String in ["ventilateur", "bobines"]:
		while a.stock.prendre("garage1", id):
			pass
		var x := a.faire_venir_client(true, {"travaux": [id], "nom": id, "mdl": "p208", "rend": false})
		a.accepter(x)
		x.st.capot = 1
	var bob: Dictionary = a.ordres[-1]
	a.deposer_usagee(bob, "bobines")
	a.stock.commander_manquantes("garage1", ["ventilateur", "bobines"], "emp", a.t_abs())
	releve = car.objectif_courant()
	r.releve = releve.get("zone", "") == "pieces" and str(releve.titre).begins_with("Pièce en attente") and a._en_cours("garage1").size() == 2
	Interface.detournees = null
	for x: Dictionary in a.ordres.duplicate():
		a.fermer_a_moi(x)
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; relevé à 90 min : « %s » ; « %s / %s » ; sans argent : « %s »" % [r, str(releve.get("aide", "")).replace("\n", " / "), g.get("titre", ""), str(g.get("aide", "")).replace("\n", " / "), str(pauvre.get("aide", "")).replace("\n", " / ")]]


## Une partie d'avant, apprenti déjà au niveau 3 : mécanicien au chargement, sans attendre ; ensuite plus rien ne change. Puis 400 clients au
## Garage du Coin et 400 chez Ventoux (entretien 4, freinage 3) : aucun travail au-dessus de ses niveaux.
func _test_promotion_niveau_3() -> Array:
	var car := _car()
	var a := jeu.atelier
	car.embaucher("apprenti")
	car.c.stats.jobs = 8
	car.c.stats.vid = 1
	car.c.stats.paid = 8
	a.xp = {"entretien": ReglesCarriere.xp_niveau(3) + 5.0}
	var partie: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	var dits := []
	Interface.detournees = dits
	Sauvegarde.appliquer(partie.duplicate(true))
	car = _car()
	var promu: bool = car.c.emp == "meca"
	var relue: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	Sauvegarde.appliquer(relue)
	car.nouveau_jour(Partie.jour)
	car.voiture_rendue({"travaux": ["batterie"], "part": 5.0})
	var fois := dits.filter(func(x: Variant) -> bool: return "vous nomme mécanicien" in str(x)).size()
	Interface.detournees = null
	var but := car.objectif_courant()
	var trop: Array[String] = []
	var faits := {}
	for lieu: Array in [["meca", "garage1", {"entretien": 3}], ["ventoux", "garage2", {"entretien": 4, "freinage": 3}]]:
		car.embaucher(lieu[0])
		a.xp = {}
		for k: String in lieu[2]:
			a.xp[k] = ReglesCarriere.xp_niveau(int(lieu[2][k]))
		for i in 400:
			var ctx := a._contexte(lieu[1])
			ctx.rendues = 20
			var t := ReglesAtelier.choisir_travail(ctx, {}, "clio4" if i % 2 == 0 else "p208", a._rng)
			for id: String in t.get("ordre", []) + ([t.symp.c] if t.has("symp") and t.symp is Dictionary else []):
				faits[lieu[0] + ":" + id] = true
				var p := Catalogues.piece(id)
				if a.niveau(str(p.comp)) < int(p.niv) or int(p.niv) > int(car.employeur().niveauxAutorises):
					trop.append("%s : %s" % [lieu[0], id])
	return [promu and fois == 1 and str(but.get("titre", "")) == "Passer le CAP de maintenance" and trop.is_empty() and faits.size() > 6,
		"au chargement %s, annoncée %d fois ; objectif ensuite : « %s », %s ; %d travaux différents, trop difficiles : %s" % [promu, fois, but.get("titre", ""), str(but.get("aide", "")).replace("\n", " / "), faits.size(), "aucun" if trop.is_empty() else ", ".join(trop.slice(0, 5))]]


func _test_stages_a_temps() -> Array:
	var car := _car()
	var r := {}
	var dits := []
	Interface.detournees = dits
	jeu.descendre()
	Partie.argent = 100.0
	car.c.soirs.essai = true
	var soir := func(j: int) -> Array:
		dits.clear()
		Partie.jour = j
		Partie.minute = 21.0 * 60.0
		SoireesLibres.avancer(car)
		return dits.map(func(x: Array) -> String: return x[0]).filter(func(t: String) -> bool: return "freinage" in t)
	car.embaucher("apprenti")
	r.pas_apprenti = soir.call(3) == []
	car.embaucher("meca")
	var l: Array = soir.call(4)
	r.dit = l.size() == 1 and "250,00" in l[0] and "2 jours" in l[0] and "Ventoux" in l[0] and "niveau 3" in l[0]
	car.lire(JSON.parse_string(JSON.stringify(car.ecrire())))
	r.une_fois = soir.call(5) == [] and soir.call(6) == []
	car.c.soirs = SoireesLibres.etat_neuf()
	car.c.form = {"type": "stage", "comp": "freinage", "fin": 9, "xp": 120}
	r.deja_inscrit = soir.call(7) == []
	car.c.form = null
	jeu.atelier.xp["freinage"] = ReglesCarriere.xp_niveau(2)
	car.c.soirs = SoireesLibres.etat_neuf()
	r.deja_su = soir.call(8) == []
	Interface.detournees = null
	# les deux autres maisons : l'objectif affiché nomme le stage dès l'embauche précédente, bien avant que le reste soit acquis
	Partie.minute = 11.0 * 60.0
	jeu.atelier.xp = {"entretien": ReglesCarriere.xp_niveau(5), "freinage": ReglesCarriere.xp_niveau(3)}
	car.c.stats.merge({"jobs": 40, "vid": 3, "paid": 40}, true)
	car.c.dipl["cap"] = 1
	car.embaucher("ventoux")
	var aurele := str(car.objectif_courant().aide)
	r.moteur = aurele.begins_with("Moteur : niveau 3 (vous : 1) — le premier niveau s'apprend en stage")
	car.c.dipl["bts"] = 1
	jeu.atelier.xp["moteur"] = ReglesCarriere.xp_niveau(5)
	car.embaucher("aurele")
	var brivio := car.objectif_courant()
	r.transmission = brivio.titre == "Être embauché chez Scuderia Brivio" and str(brivio.aide).begins_with("Transmission : niveau 5 (vous : 1) — le premier niveau s'apprend en stage")
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; « %s » ; %s ; %s" % [r, l[0] if not l.is_empty() else "", aurele.get_slice("\n", 0), str(brivio.aide).get_slice("\n", 0)]]


func _test_bilan_journee() -> Array:
	var car := _car()
	var r := {}
	var dits := []
	Interface.detournees = dits
	car.embaucher("meca")
	jeu.descendre()
	BilanJournee.recommencer(car)
	var nuit := func(j: int, h: float) -> String:      # ce que dit le réveil, en plus de « Une bonne nuit »
		Partie.jour = j
		Partie.minute = h * 60.0
		dits.clear()
		car.immo.dormir("appart")
		var l := dits.map(func(x: Array) -> String: return x[0]).filter(func(t: String) -> bool: return "journée" in t or "dernière nuit" in t)
		return "|".join(l)
	r.vide = nuit.call(3, 21.0) == ""
	jeu.atelier.xp = {}
	BilanJournee.recommencer(car)
	Partie.argent = 1000.0
	await _images(2)
	for i in 3:
		Partie.emettre("atelier:voiture_rendue", {"pay": 10.25, "part": 10.0, "facture": 90.0, "travaux": []})
	Partie.depenser(20.0)                       # un café n'est pas une grosse dépense
	Partie.depenser(220.0)
	jeu.atelier.xp["entretien"] = ReglesCarriere.xp_niveau(2)
	var garde := BilanJournee.texte(car)
	car.lire(JSON.parse_string(JSON.stringify(car.ecrire())))
	r.garde = BilanJournee.texte(car) == garde
	var dit: String = nuit.call(4, 1.0)         # couché après minuit : encore la même journée
	r.dit = dit == "Votre journée : 3 voitures rendues, +%s.\nGrosses dépenses : %s. Vous progressez : entretien niveau 2." % [Partie.euros(30.75), Partie.euros(220.0)]
	r.une_fois = nuit.call(5, 21.0) == ""
	# deux jours sans dormir, et un garage à soi : la facture entre au compte du garage
	car.embaucher("patron")
	Partie.emettre("atelier:voiture_rendue", {"pay": 80.0, "part": 80.0, "facture": 90.0, "travaux": []})
	var garage: String = nuit.call(8, 21.0)
	r.garage = garage == "Depuis votre dernière nuit : 1 voiture rendue, %s facturés par votre garage." % Partie.euros(90.0)
	# une partie d'avant : ni progrès inventé, ni erreur
	var d := car.ecrire()
	d.erase("journee")
	d.erase("visites")
	jeu.atelier.xp["freinage"] = ReglesCarriere.xp_niveau(4)
	car.lire(d)
	car._au_chargement()
	r.partie_d_avant = BilanJournee.texte(car) == "" and BilanJournee.ligne_visites(car).is_empty()
	Interface.detournees = null
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; « %s » ; « %s »" % [r, dit.replace("\n", " / "), garage]]


func _test_conseils_mecanicien() -> Array:
	var car := _car()
	var r := {}
	var dits := []
	jeu.descendre()
	car.embaucher("meca")
	car.c.soirs.essai = true
	car.c.soirs.dites = ["stage_freinage"]
	jeu.atelier.reputation = 25.0
	car.c.stats.merge({"jobs": 10, "vid": 2, "paid": 10}, true)
	Partie.argent = 400.0
	Partie.minute = 11.0 * 60.0
	var cap := str(car.objectif_courant().aide).get_slice("\n", 0)
	r.banque = "Inscription : " in cap and "la banque peut vous prêter" in cap
	Interface.detournees = dits
	var soir := func(j: int) -> String:
		dits.clear()
		Partie.jour = j
		Partie.minute = 21.0 * 60.0
		SoireesLibres.avancer(car)
		return "|".join(dits.map(func(x: Array) -> String: return x[0]))
	var l := [soir.call(4), soir.call(5)]
	r.reprise = "Garage du Coin ne demande pas le CAP" in l[0] and "250,00" in l[0]
	r.attendent = l[1] == ""                      # les autres viennent après le CAP, un par soir
	Partie.argent = 5000.0
	car.c.dipl["cap"] = 1
	for j in range(6, 13):
		l.append(soir.call(j))
	r.voiture = "changer de voiture" in l[2] and "Ma carrière" in l[2]
	r.depannage = "câbles (25,00" in l[3]
	r.logement = l.any(func(t: String) -> bool: return "se loue" in t and "caution" in t)
	r.une_fois = l.filter(func(t: String) -> bool: return t != "").all(func(t: String) -> bool: return l.count(t) == 1)
	var ma := MaVoiture.de(jeu)                    # avec les câbles, on le dit ; voiture en panne, on se tait
	ma.ranger("outil", "cables")
	r.avec_cables = "Vous avez des câbles" in SoireesLibres._phrase_depannage(car)
	ma.regler({"panne": "batterie"})
	r.en_panne = SoireesLibres._phrase_depannage(car) == ""
	ma.regler({"panne": ""})
	# vrai : ce que la phrase promet est possible
	r.possible = car.immo.raison_achat(str(SoireesLibres._logement(car).id), "rent") == "" and not (ReglesCarriere.reprise().req as Dictionary).has("dipl")
	car.immo.acheter(str(SoireesLibres._logement(car).id), "rent")
	r.plus_au_studio = SoireesLibres._logement(car).is_empty()
	Interface.detournees = null
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s ; %s" % [r, cap, " / ".join(l)]]


func _test_pas_devant_le_joueur() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	var z := "garage1"
	Partie.argent = 5000.0
	a.xp.entretien = 3000.0
	a.xp.moteur = 3000.0
	a.reputation = 80.0
	car.embaucher("meca")
	car.reprendre_garage()
	Partie.temps_fige = true
	Partie.minute = 9.0 * 60.0
	var eq := car.employes
	eq.cfg = {"erreurs": 0, "ailleurs": 0.0, "maladie": 0.0}
	var g := eq.G(z)
	(g.cv as Array).append(ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.8, "cvx", 2))
	eq.embaucher(z, "cvx", 2300)
	var ga := a.garages[z] as GarageAtelier
	var cour: Vector3 = ga.places[0][0]
	var r := {}
	# au volant dans la cour : le client attend son tour, son heure ne bouge pas
	jeu.monter(jeu.voiture)
	jeu.voiture.placer(cour, 0.0)
	g.next = eq._t()
	var due := float(g.next)
	for i in 30:
		Partie.minute += 1.0
		eq._clients(z)
	r.attend = eq.voitures(z).is_empty() and float(g.next) == due
	# enregistré pendant l'attente : l'heure du client est dans la sauvegarde
	r.enregistre = float(car.c.equipe.g[z].next) == due
	# parti faire un tour : le client arrive aussitôt
	jeu.voiture.placer(Vector3(60.0, 0, Ville.VOIE), PI * 0.5)
	Partie.minute += 1.0
	eq._clients(z)
	r.des_que_libre = eq.voitures(z).size() == 1
	# resté dans la cour : une heure de jeu (60 s) au plus
	for o: Dictionary in eq.voitures(z):
		a.retirer_equipe(o)
	for i in 3000:                      # leurs voitures s'en vont par la rue
		if a.ponts_libres(z).size() == 2:
			break
		await _images(1)
	jeu.voiture.placer(cour, 0.0)
	g.next = eq._t()
	var n := 0
	while eq.voitures(z).is_empty() and n < 100:
		n += 1
		Partie.minute += 1.0
		eq._clients(z)
	r.au_plus = n >= 59 and n <= 62
	var ecarter := func() -> void:
		for o: Dictionary in eq.voitures(z):
			a.retirer_equipe(o)
		for i in 3000:
			if a.ponts_libres(z).size() == 2:
				break
			await _images(1)
	await ecarter.call()
	# assis dans sa voiture au pied du premier pont, sans fin : l'équipe prend l'autre
	jeu.voiture.placer((ga.ponts[int(a.ponts_libres(z)[0])] as PontElevateur).global_position - Vector3(0, 0, 4.0), 0.0)
	g.next = eq._t()
	n = 0
	while eq.voitures(z).is_empty() and n < 100:
		n += 1
		Partie.minute += 1.0
		eq._clients(z)
	r.autre_pont = eq.voitures(z).size() == 1 and int(eq.voitures(z)[0].pont) == 1 and n <= 62
	await ecarter.call()
	# un retour sous garantie et un client attendent ensemble : chacun son délai, une heure au plus pour les deux
	jeu.voiture.placer(cour, 0.0)
	eq._gene_depuis.clear()
	var passes := {"client": 0, "garantie": 0}
	for m in 70:
		for qui: String in ["client", "garantie"]:
			if passes[qui] == 0 and not eq.joueur_gene(z, qui):
				passes[qui] = m
		Partie.minute += 1.0
	r.chacun_son_delai = passes.client == 60 and passes.garantie == 60
	# à pied sous le premier pont : jamais sur lui
	jeu.voiture.placer(Vector3(60.0, 0, Ville.VOIE), PI * 0.5)
	jeu.descendre()
	jeu.pieton.placer((ga.ponts[int(a.ponts_libres(z)[0])] as PontElevateur).global_position, 0.0)
	r.a_pied = eq._pont_degage(z) == 1 and not eq.joueur_gene(z)
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; resté dans la cour : posée après %d s" % [r, n]]


func _test_but_ingenieur() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	for d: String in ["cap", "bts", "ing"]:
		car.c.dipl[d] = 1
	car.c.emp = "ing"
	car.c.grade = 0
	car.c.everMeca = true
	Partie.argent = 2000.0
	var l := car.objectifs().map(func(x: Dictionary) -> String: return x.titre)
	return [l[0] == "Devenir ingénieur confirmé" and not l.any(func(t: String) -> bool: return "embauché" in t), str(l)]


func _test_pont_equipe() -> Array:
	var r := {}
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	car.c.coin = true
	Partie.temps_fige = true
	Partie.minute = 600.0
	var g: GarageAtelier = a.garages["garage1"]
	jeu.descendre()
	jeu.pieton.placer(g.comptoir.global_position + Vector3(1.2, 0, 0), 0.0)
	var equipe := {"niveaux": func(_c: String) -> int: return 5, "niv_max": 5, "pont": 0}
	var o := a.client_equipe("garage1", {"tpl": "vidange"}, equipe)
	var p := a.pont_equipe(o)
	var v := a.voiture_de(o)
	await _images(5)
	# les mêmes effets que l'équipe (Employes._effet), joueur présent : rien d'instantané
	car.employes._effet(o, {"k": "lift", "on": 1})
	for i in 60 * 9:
		await get_tree().physics_frame
	r.leve = p.est_leve() and p.voiture == v
	car.employes._effet(o, {"k": "part", "id": "huile"})
	car.employes._effet(o, {"k": "lift", "on": 0})
	for i in 60 * 9:
		await get_tree().physics_frame
	r.redescend = p.hauteur <= 0.001
	# rendue : tant qu'elle n'a pas quitté le pont, personne d'autre ne s'y pose
	a.rendre_equipe(o, "")
	var tot := 99.0
	var libere := -1
	for i in 60 * 40:
		await get_tree().physics_frame
		if 0 in a.ponts_libres("garage1"):
			tot = (v.global_position * Vector3(1, 0, 1)).distance_to(p.global_position) if is_instance_valid(v) else 99.0
			libere = i
			break
	r.place = libere >= 0 and tot > 4.6
	Partie.temps_fige = false
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; pont libre après %.1f s, la voiture à %.1f m" % [r, libere / 60.0, tot]]
