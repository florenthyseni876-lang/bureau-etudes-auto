extends "res://tests/premier_quart.gd"
## La suite de la carrière, un passage à la fois, joué comme le premier quart d'heure :
##   outils/premier_quart.sh clavier|manette promotion|voiture|patron|panne|soiree
## Chaque passage part d'une situation préparée (argent, expérience, voitures déjà rendues), dite en tête du journal ; la suite est jouée.

func _partie() -> bool:
	var a := jeu.atelier
	await _images(60)
	if not await _presser("Nouvelle partie"):
		return false
	await _images(60)
	jeu.voiture.placer(Vector3(-50.0, 0, Ville.VOIE), -PI * 0.5)
	await _images(5)
	jeu.descendre()
	var args := OS.get_cmdline_user_args()
	for nom: String in ["promotion", "voiture", "patron", "panne", "soiree"]:
		if nom in args:
			prefixe = nom
			return await call("_" + nom)
	return false


func _car() -> Carriere:
	return jeu.get_meta("carriere")


func _vu(nom: String) -> void:
	await _images(20)
	await _photo(nom)
	var p := Interface.panneau_actif() as Panneau
	if p:
		dire("   fenêtre « %s », boutons : %s" % [p.titre, _boutons_vus()])
	else:
		dire("   objectif %s" % _objectif())


func _comptoir(zone := "garage1") -> bool:
	var i := _point("atelier:%s:comptoir" % zone)
	if i == null:
		for x in jeu.interactions.liste:
			if x.nom == "monde:porte:" + zone and x.est_visible():
				i = x
				break
	return await _agir(i)


## Un client accueilli, son travail fait d'un coup, la voiture rendue au comptoir : la réparation a ses propres images (premier quart).
func _une_voiture(options := {}) -> Dictionary:
	var a := jeu.atelier
	var o := a.faire_venir_client(true, options)
	await _au_comptoir(o)
	await _comptoir(a.zone_travail())
	await _images(15)
	if not await _presser("Accepter le travail"):
		return {}
	await _images(10)
	Interface.fermer_tout()
	var r := a.travail_auto(o, false)
	dire("   travail fait d'un coup : « %s »" % r)
	return o


## Le client se gare et marche jusqu'au comptoir : on attend qu'il y soit.
func _au_comptoir(o: Dictionary) -> void:
	var a := jeu.atelier
	await _attendre(func() -> bool: return o.get("etat", "") == "accueil" and not (a.client and a.client.en_marche()), 90.0, "le client arrive au comptoir")
	await _images(20)


# ═══════════ Première promotion ═══════════

func _promotion() -> bool:
	var car := _car()
	var a := jeu.atelier
	a.arrivees_automatiques = false
	car.embaucher("apprenti")
	var pr := ReglesCarriere.promotion()
	car.c.stats.jobs = int(pr.jobs) - 1
	car.c.stats.vid = 1
	car.c.stats.paid = 1
	a.stats.rendues = int(pr.jobs) - 1
	a.xp.electricite = 60.0
	a.xp.entretien = ReglesCarriere.xp_niveau(int(pr.niv)) + 5.0
	dire("   PRÉPARÉ : apprenti, %d voitures rendues, entretien niveau %d (il faut %d)" % [car.c.stats.jobs, car.niveau("entretien"), int(pr.niv)])
	await _vu("avant")
	await _action("carriere")
	await _vu("ma_carriere_avant")
	Interface.fermer_tout()
	var o := await _une_voiture({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	if o.is_empty():
		return false
	await _vu("a_rendre")
	await _comptoir()
	await _images(15)
	if not await _presser("Rendre la voiture"):
		return false
	await _images(10)
	if not await _presser("Rendre les clés"):
		return false
	await _vu("facture")
	Interface.fermer_tout()
	await _images(30)
	await _vu("promu")
	dire("   poste : %s" % car.employeur().nom)
	await _action("carriere")
	await _vu("ma_carriere_apres")
	Interface.fermer_tout()
	await _comptoir()
	await _vu("comptoir_mecanicien")
	Interface.fermer_tout()
	if car.c.emp != "meca":
		return false
	# le garage suivant : on s'y présente trop tôt, puis avec les conditions remplies
	await _comptoir("garage2")
	await _vu("trop_tot")
	Interface.fermer_tout()
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
	a.reputation = 45.0
	car.c.dipl["cap"] = 1
	dire("   PRÉPARÉ : réputation 45, CAP, niveaux 5")
	await _vu("conditions_remplies")
	if not await _embauche("garage2"):
		return false
	await _vu("nouvelle_place")
	o = await _une_voiture({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu("premier_client_ailleurs")
	return car.c.emp == "ventoux" and not o.is_empty()


## Se présenter à l'accueil d'un autre garage, répondre aux questions, être embauché.
func _embauche(zone: String) -> bool:
	if not await _comptoir(zone):
		return false
	await _vu("candidature")
	if not await _presser("Passer l'entretien"):
		return false
	await _vu("question")
	while Qcm.courant:
		if not await _presser("Réponse %s" % "ABCD"[int(Qcm.courant.items[Qcm.courant.i].a)]):
			return false
		await _images(12)
	await _vu("embauche")
	return await _presser("Au travail")


# ═══════════ Première voiture, à crédit, après un essai ═══════════

func _voiture() -> bool:
	var car := _car()
	jeu.atelier.arrivees_automatiques = false
	car.embaucher("meca")
	car.c.stats.jobs = 7
	car.c.stats.vid = 2
	car.c.stats.paid = 7
	jeu.atelier.stats.rendues = 7
	Partie.gagner(1850.0)
	dire("   PRÉPARÉ : mécanicien, 2 000 €")
	await _action("carte")
	await _vu("carte")
	if not await _presser("Concessions"):
		return false
	await _vu("choisir_concession")
	var liste := _boutons_vus()
	Interface.fermer_tout()
	var cid := "concess"            # la moins chère de la ville, au plus près : celle que la liste montre d'abord
	dire("   concession %s ; liste %s" % [cid, liste])
	var porte: Interactif = null
	for i in jeu.interactions.liste:
		if i.nom == "monde:porte:" + cid:
			porte = i
	await _viser(porte)
	await _vu("vendeur")
	await _action("interagir")
	await _vu("catalogue")
	var p := Interface.panneau_actif() as Panneau
	if p and p.nombre_onglets() > 1 and p.onglet_courant() == 0:
		await _action("onglet_suivant")
		await _vu("occasions")
	if not await _presser("Essai"):
		return false
	await _images(40)
	await _vu("essai")
	dire("   mode %s ; essai %s" % [jeu.mode, car.essai.get("reste")])
	var ve := jeu.voiture
	dire("   voiture d'essai à %.0f m" % ve.global_position.distance_to(jeu.pieton.global_position))
	jeu.pieton.placer(ve.global_position + ve.global_transform.basis.x * 1.5, 0.0)
	jeu.pieton.regarder(ve.global_position + Vector3(0, 0.8, 0))
	await _images(10)
	await _vu("devant_la_voiture_d_essai")
	await _action("voiture")
	await _images(20)
	if jeu.voiture_conduite == null:
		dire("   impossible de monter dans la voiture d'essai")
		return false
	jeu.voiture_conduite.commande_externe = {"gaz": 0.6, "volant": 0.0, "frein": false}
	await _images(240)
	await _vu("essai_en_route")
	jeu.voiture_conduite.commande_externe = {"gaz": 0.0, "volant": 0.0, "frein": true}
	car.essai.reste = minf(float(car.essai.reste), 10.0)      # la fin de l'essai, sans attendre les trois minutes
	await _attendre(func() -> bool: return car.essai.is_empty(), 240.0, "fin de l'essai")
	jeu.voiture_conduite.commande_externe = {}
	await _vu("essai_fini")
	Interface.fermer_tout()
	if jeu.mode == "volant":
		await _action("voiture")
	await _viser(porte)
	await _action("interagir")
	await _images(20)
	p = Interface.panneau_actif() as Panneau
	if p and p.nombre_onglets() > 1 and p.onglet_courant() == 0:
		await _action("onglet_suivant")
		await _images(15)
	if not await _presser("À crédit"):
		return false
	await _vu("credit")
	if not await _presser("Confirmer l'achat"):
		dire("   le crédit est refusé ou grisé")
		return false
	await _vu("achetee")
	Interface.fermer_tout()
	await _images(10)
	jeu.pieton.regarder(jeu.voiture.global_position + Vector3(0, 0.8, 0))
	await _vu("ou_est_elle")
	jeu.pieton.placer(jeu.voiture.global_position + jeu.voiture.global_transform.basis.x * 1.5, 0.0)
	jeu.pieton.regarder(jeu.voiture.global_position + Vector3(0, 0.8, 0))
	await _images(10)
	await _action("voiture")
	await _vu("au_volant")
	dire("   voiture %s ; argent %s ; prêts %s" % [car.voiture_joueur().nom, Partie.euros(Partie.argent), car.c.loans])
	if jeu.mode != "volant":
		return false
	return await _entretien_et_panne()


## Sa propre voiture : la garer, regarder ses niveaux, puis deux pannes (batterie, pneu crevé) et le garage qui refait tout.
func _entretien_et_panne() -> bool:
	var ma := MaVoiture.de(jeu)
	jeu.voiture.placer(Vector3(-50.0, 0, Ville.VOIE), -PI * 0.5)
	await _images(20)
	await _action("voiture")
	await _images(20)
	ma.regler({"huile": 22.0})
	ma.verifier()
	await _vu("avertissement_huile")
	await _agir(_point("ma_voiture:capot"))
	await _vu("ma_voiture")
	await _presser("Ouvrir le capot")
	await _presser("Contrôler les niveaux")
	await _vu("niveaux")
	Interface.fermer_tout()
	await _action("voiture")
	await _images(20)
	ma.regler({"batt": 1.5})
	ma.verifier()
	await _vu("panne_batterie_au_volant")
	await _action("voiture")
	await _images(20)
	await _agir(_point("ma_voiture:capot"))
	await _vu("panne_batterie")
	await _presser("Un passant")
	await _vu("batterie_repartie")
	Interface.fermer_tout()
	ma.regler({"pneus": 2.0})
	ma.verifier()
	await _agir(_point("ma_voiture:capot"))
	await _vu("crevaison_sans_outils")
	Interface.fermer_tout()
	await _agir(_point("monde:porte:pieces"))
	await _vu("magasin")
	Interface.fermer_tout()
	jeu.voiture.placer(Vector3(0.0, 0, 9.0), 0.0)
	await _images(10)
	await _comptoir()
	await _vu("garage_refait_tout")
	Interface.fermer_tout()
	return true


# ═══════════ Patron en gardant son emploi ═══════════

func _patron() -> bool:
	var car := _car()
	var a := jeu.atelier
	a.arrivees_automatiques = false
	car.embaucher("meca")
	car.c.stats.jobs = 20
	car.c.stats.vid = 3
	car.c.stats.paid = 10
	a.stats.rendues = 20
	a.reputation = 45.0
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
	car.c.dipl["cap"] = 1
	Partie.gagner(9000.0)
	dire("   PRÉPARÉ : mécanicien, 20 voitures, réputation 45, CAP, 9 150 €")
	await _vu("avant")
	await _comptoir()
	await _vu("comptoir_reprise")
	if not await _presser("Reprendre le garage"):
		return false
	await _vu("repris")
	Interface.fermer_tout()
	await _images(20)
	await _vu("patron")
	await _comptoir()
	await _vu("comptoir_patron")
	if await _presser("Compte du garage"):
		await _vu("compte")
	Interface.fermer_tout()
	await _comptoir()
	if await _presser("Mon garage"):
		await _vu("mon_garage")
	Interface.fermer_tout()
	if not await _recruter():
		return false
	# un emploi ailleurs, en gardant le garage
	if not await _embauche("garage2"):
		return false
	Interface.fermer_tout()
	await _images(20)
	await _vu("deux_metiers")
	await _action("carriere")
	await _vu("ma_carriere")
	Interface.fermer_tout()
	await _attendre_heure(11.0)
	await _bureau_du_garage("Équipe")
	await _vu("equipe_au_travail")
	Interface.fermer_tout()
	await _comptoir()
	await _vu("son_garage")
	if await _presser("Mon garage"):
		await _vu("qui_fait_quoi")
		await _action("onglet_suivant")
		await _vu("stock_du_garage")
		await _presser("Activer")
		await _vu("stock_automatique")
	Interface.fermer_tout()
	await _bureau_du_garage("Suivi de gestion")
	await _vu("comptes")
	Interface.fermer_tout()
	await _images(40)
	await _vu("ensuite")
	dire("   poste %s ; garage à soi %s" % [car.c.emp, car.c.coin])
	return car.c.emp == "ventoux" and car.c.coin


## Ordinateur du bureau de son garage, puis l'un de ses boutons.
func _bureau_du_garage(bouton: String) -> bool:
	return await _agir(_point("atelier:garage1:ordinateur")) and await _presser(bouton)


## Le temps passe (abrégé) jusqu'à cette heure ; le matin suivant si elle est passée.
func _attendre_heure(h: float) -> void:
	if Partie.minute > h * 60.0:
		Partie.minute = 1439.0
		await _images(130)
	while Partie.minute < h * 60.0:
		Partie.minute = minf(Partie.minute + 5.0, h * 60.0)
		await _images(1)
	dire("   le temps passe")
	await _images(30)


## Le premier salarié : annonce, CV du lendemain, convocation, entretien, embauche, en suivant l'objectif affiché.
func _recruter() -> bool:
	var car := _car()
	if not await _bureau_du_garage("Recruter"):
		return false
	await _vu("annonce")
	if not await _presser("Publier"):
		return false
	await _vu("annonce_publiee")
	Interface.fermer_tout()
	await _images(40)
	await _vu("en_attendant_les_cv")
	await _attendre_heure(8.5)
	if (car.employes.G("garage1").cv as Array).is_empty():
		dire("   aucun CV ce matin : on en fait venir")
		car.employes.arrivees("garage1", 3)
	await _vu("cv_arrives")
	await _bureau_du_garage("CV reçus")
	await _vu("cv")
	await _presser("Ouvrir le CV")
	await _vu("fiche_cv")
	if not await _presser("Dans 2 heures"):
		return false
	Interface.fermer_tout()
	await _images(40)
	await _vu("rendez_vous_pris")
	await _attendre_heure(Partie.minute / 60.0 + 2.1)
	await _vu("candidat_arrive")
	await _bureau_du_garage("Commencer l'entretien")
	await _vu("entretien")
	for k in 12:
		var p := Interface.panneau_actif() as Panneau
		if p == null or _trouver("« Je vous embauche"):
			break
		var choix := p.boutons().filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.text != "✕" and b.text != "Interrompre")
		if choix.is_empty() or not await _presser((choix[0] as Button).text):
			break
		await _images(8)
	await _vu("decision")
	if not await _presser("« Je vous embauche"):
		return false
	await _vu("embauche_reponse")
	Interface.fermer_tout()
	if car.employes.staff("garage1").is_empty():
		dire("   le candidat refuse : on en embauche un autre d'office")
		var cv := ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.5, "cv_essai", Partie.jour)
		car.employes.G("garage1").cv.append(cv)
		car.employes.embaucher("garage1", "cv_essai", 2100.0)
	await _images(40)
	await _vu("premier_salarie")
	return true


# ═══════════ Première panne à diagnostiquer ═══════════

func _panne() -> bool:
	var car := _car()
	var a := jeu.atelier
	a.arrivees_automatiques = false
	car.embaucher("meca")
	car.c.stats.jobs = 7
	car.c.stats.vid = 3
	car.c.stats.paid = 7
	a.stats.rendues = 7
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 230.0
	dire("   PRÉPARÉ : mécanicien, 7 voitures, niveau %d en électricité, aucun outil acheté" % a.niveau("electricite"))
	var o := a.faire_venir_client(true, {"symp": "voyant", "mdl": "clio4", "rend": false})
	for id: String in o.parts:
		if not o.parts[id].has("na"):
			o.parts[id].u = 95 if id == "alternateur" else 20
	await _au_comptoir(o)
	await _vu("client")
	if not await _chercher(o):
		return false
	# la même chose dans son propre garage : pièces payées par le compte, facture pour le garage
	a._fin_client(o)
	prefixe = "panne_chez_soi"
	car.c.coin = true
	car.embaucher("patron")
	Societe.op(car.societe("garage1"), 500.0, "Apport", "cap")
	Partie.minute = 545.0
	o = a.faire_venir_client(true, {"symp": "demarre", "mdl": "p208", "rend": false})
	await _au_comptoir(o)
	await _vu("client")
	if not await _chercher(o):
		return false
	dire("   compte du garage : %s" % Partie.euros(float(car.societe("garage1").compte)))
	return true


## Accepter la voiture, chercher la cause comme la fiche le propose, puis réparer en suivant l'aide.
func _chercher(o: Dictionary) -> bool:
	var a := jeu.atelier
	await _comptoir()
	await _vu("devis_panne")
	if not await _presser("Accepter le travail"):
		return false
	await _vu("fiche_de_recherche")
	var v := a.voiture_de(o)
	var pont: PontElevateur = a.garages["garage1"].ponts[0]
	v.placer(Vector3(pont.global_position.x, 0, pont.global_position.z), pont.global_rotation.y)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.z * 2.4, 0.0)
	jeu.pieton.regarder(v.global_position + Vector3(0, 0.9, 0))
	await _images(40)
	await _vu("devant_la_voiture")
	# la valise d'abord, comme la fiche le propose
	await _agir(_point("atelier:%s:habitacle" % o.id))
	await _vu("habitacle")
	if await _presser("Valise de diagnostic"):
		await _vu("valise")
	Interface.fermer_tout()
	await _agir(_point("atelier:%s:capot" % o.id))
	await _vu("capot")
	if Interface.panneau_actif():
		await _presser("Ouvrir le capot")
		await _vu("capot_ouvert")
		for b: String in ["Inspecter"]:
			await _presser(b)
			await _vu("inspecter")
	Interface.fermer_tout()
	await _images(10)
	await _vu("apres_une_inspection")
	for id: String in Diagnostic.suspects(o):
		if not Diagnostic.trouvee(o):
			dire("   inspecter %s : %s" % [id, a.inspecter(o, id)])
			await _images(20)
	await _vu("cause_trouvee")
	return await _finir_panne(o)


func _finir_panne(o: Dictionary) -> bool:
	var a := jeu.atelier
	var etape := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var vues := {}
	var vide := 0
	for tour in 60:
		await _images(25)
		var t := etape.phrase
		if t != "" and not vues.has(t):
			vues[t] = true
			dire("   étape : %s" % t)
			if vues.size() <= 8:
				if etape.cible:
					await _viser(etape.cible)
				await _vu("etape_%02d" % vues.size())
		if etape.phrase.begins_with("attendez la livraison"):
			await _attendre_heure(9.1)
			vide = 0
		if etape.cible:
			await _agir(etape.cible)
			await _images(8)
			if Interface.panneau_actif():
				var b := _trouver("Prendre les pièces des voitures en cours")
				if b == null:
					b = _trouver("Commander")
				dire("   fenêtre « %s », boutons : %s" % [(Interface.panneau_actif() as Panneau).titre, _boutons_vus()])
				if b and not b.disabled:
					await _presser(b.text)
				await _images(8)
				Interface.fermer_tout()
			vide = 0
		elif etape.repere.is_finite() and jeu.mode == "pieton":
			jeu.pieton.placer(Vector3(etape.repere.x, 0.0, etape.repere.z) + a.voiture_de(o).global_transform.basis.z * 2.6, 0.0)
			vide = 0
		else:
			vide += 1
			if vide > 12:
				break
	dire("   fin des étapes ; objectif %s ; manque « %s » ; faits %s" % [_objectif(), a.manque(o), o.done.keys()])
	await _vu("fin")
	if not o.done.has(o.symp.c):
		return false
	var g: GarageAtelier = a.garages["garage1"]
	a.voiture_de(o).placer(g.places[1][0], float(g.places[1][1]))      # le trajet jusqu'à la cour, abrégé
	await _images(30)
	await _comptoir()
	await _vu("a_rendre")
	if not await _presser("Rendre la voiture") or not await _presser("Rendre les clés"):
		return false
	await _vu("facture")
	Interface.fermer_tout()
	await _images(30)
	await _vu("apres_la_facture")
	return true


# ═══════════ Une soirée dans son garage, à la main ═══════════

## Employé chez Ventoux, patron du Garage du Coin : à 19 h, une vidange et des plaquettes attendent. Tout se fait aux outils, sans travail
## automatique, en suivant l'aide « étape suivante » (réglée sur « toujours »).
func _soiree() -> bool:
	var car := _car()
	var a := jeu.atelier
	car.c.coin = true
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 10}, true)
	a.stats.rendues = 20
	a.reputation = 45.0
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 850.0
	for id: String in ReglesAtelier.outils_catalogue():
		a.inventaire.outils[id] = 1
	car.embaucher("ventoux")
	a.prochain["garage2"] = INF
	var s := car.societe("garage1")
	Societe.op(s, 500.0, "Apport", "cap")
	Reglages.etape_suivante = 1
	Partie.minute = 1140.0
	jeu.pieton.placer(Vector3(300, 0, 300), 0.0)
	var voitures := [a.deposer("garage1", {"tpl": "vidange", "mdl": "clio4"}), a.deposer("garage1", {"tpl": "plaq_av", "mdl": "p208"})]
	jeu.pieton.placer((a.garages["garage1"] as GarageAtelier).place_client, 0.0)
	dire("   PRÉPARÉ : employé chez Ventoux, 2 voitures déposées, compte du garage %s, argent %s" % [Partie.euros(float(s.compte)), Partie.euros(Partie.argent)])
	var argent := Partie.argent
	await _vu("19_heures")
	for o: Dictionary in voitures:
		var debut := a.t_abs()
		var compte := float(s.compte)
		await _comptoir()
		await _vu("cles_au_comptoir")
		if not await _presser("Prendre la clé") or o.etat != "travail":
			return false
		await _images(20)
		if not await _reparer(o):
			return false
		await _comptoir()
		await _images(20)
		if not await _presser("Rendre la voiture"):
			return false
		await _images(20)
		if _trouver("Rendre les clés"):
			await _presser("Rendre les clés")
		await _vu("facture")
		Interface.fermer_tout()
		await _images(400)          # il s'en va : sa place et le pont se libèrent
		dire("   %s : %d min, compte du garage %s → %s ; travail automatique : %s" % [o.nom, int(a.t_abs() - debut), Partie.euros(compte), Partie.euros(float(s.compte)), "oui" if o.has("auto") else "non"])
		if float(s.compte) <= compte or o.has("auto"):
			return false
	await _vu("fin_de_soiree")
	dire("   poste %s ; argent %s → %s" % [car.employeur().nom, Partie.euros(argent), Partie.euros(Partie.argent)])
	return car.c.emp == "ventoux" and Partie.argent == argent
