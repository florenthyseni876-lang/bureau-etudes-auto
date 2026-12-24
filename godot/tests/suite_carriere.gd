extends "res://tests/premier_quart.gd"
## La suite de la carrière, un passage à la fois, joué comme le premier quart d'heure :
##   outils/premier_quart.sh clavier|manette promotion|voiture|patron|panne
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
	for nom: String in ["promotion", "voiture", "patron", "panne"]:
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
			if zone in x.nom and x.est_visible():
				i = x
				break
	return await _agir(i)


func _client_au_comptoir(o: Dictionary) -> bool:
	var a := jeu.atelier
	return await _attendre(func() -> bool: return o.etat == "accueil" and not (a.client and a.client.en_marche()), 120.0, "le client est au comptoir")


## Un client accueilli, son travail fait d'un coup, la voiture rendue au comptoir : la réparation a ses propres images (premier quart).
func _une_voiture(options := {}) -> Dictionary:
	var a := jeu.atelier
	var o := a.faire_venir_client(true, options)
	await _client_au_comptoir(o)
	await _comptoir()
	await _images(15)
	if not await _presser("Accepter le travail"):
		return {}
	await _images(10)
	Interface.fermer_tout()
	var r := a.travail_auto(o, false)
	dire("   travail fait d'un coup : « %s »" % r)
	return o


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
	a.xp.entretien = 449.0          # 450 : niveau 4
	a.xp.electricite = 60.0
	dire("   PRÉPARÉ : apprenti, %d voitures rendues, entretien niveau %d (il faut %d)" % [car.c.stats.jobs, car.niveau("entretien"), int(pr.niv)])
	await _vu("avant")
	await _action("carriere")
	await _vu("ma_carriere_avant")
	Interface.fermer_tout()
	var o := await _une_voiture({"tpl": "vidange", "rend": false})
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
	return car.c.emp == "meca"


# ═══════════ Première voiture, à crédit, après un essai ═══════════

func _voiture() -> bool:
	var car := _car()
	jeu.atelier.arrivees_automatiques = false
	car.embaucher("meca")
	car.c.stats.jobs = 8
	jeu.atelier.stats.rendues = 8
	Partie.gagner(1850.0)
	dire("   PRÉPARÉ : mécanicien, 2 000 €")
	await _action("carte")
	await _vu("carte")
	if not await _presser("Concessions"):
		return false
	await _vu("choisir_concession")
	var liste := _boutons_vus()
	Interface.fermer_tout()
	var cid := str(Vitrines.liste()[0].id)          # la première de la liste : les occasions les moins chères
	dire("   concession %s ; liste %s" % [cid, liste])
	var porte: Interactif = null
	for i in jeu.interactions.liste:
		if cid in i.nom and "vend" in i.nom:
			porte = i
	if porte == null:
		porte = _porte(cid)
	await _viser(porte)
	await _vu("vendeur")
	await _action("interagir")
	await _vu("catalogue")
	var p := Interface.panneau_actif() as Panneau
	if p and p.nombre_onglets() > 1:
		await _action("onglet_suivant")
		await _vu("occasions")
	if not await _presser("Essai"):
		return false
	await _images(40)
	await _vu("essai")
	dire("   mode %s ; essai %s" % [jeu.mode, car.essai.get("reste")])
	if not await _au_volant():
		return false
	await _vu("essai_au_volant")
	jeu.voiture_conduite.commande_externe = {"gaz": 0.6, "volant": 0.0, "frein": false}
	await _images(240)
	await _vu("essai_en_route")
	jeu.voiture_conduite.commande_externe = {"gaz": 0.0, "volant": 0.0, "frein": true}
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
	if p and p.nombre_onglets() > 1:
		await _action("onglet_suivant")
		await _images(15)
	if not await _presser("À crédit"):
		return false
	await _vu("credit")
	if _trouver("Confirmer l'achat").disabled:
		dire("   PRÉPARÉ : l'apport manquait, + 3 000 €")
		await _presser("Annuler")
		Partie.gagner(3000.0)
		await _images(15)
		await _presser("À crédit")
		await _vu("credit_possible")
	if not await _presser("Confirmer l'achat"):
		dire("   le crédit est refusé ou grisé")
		return false
	await _vu("achetee")
	Interface.fermer_tout()
	await _images(10)
	jeu.pieton.regarder(jeu.voiture.global_position + Vector3(0, 0.8, 0))
	await _vu("ou_est_elle")
	await _au_volant()
	await _vu("au_volant")
	dire("   voiture %s ; argent %s ; prêts %s" % [car.voiture_joueur().nom, Partie.euros(Partie.argent), car.c.loans])
	return jeu.mode == "volant"


func _au_volant() -> bool:
	jeu.pieton.placer(jeu.voiture.global_position + jeu.voiture.global_transform.basis.x * 1.6, 0.0)
	jeu.pieton.regarder(jeu.voiture.global_position + Vector3(0, 0.8, 0))
	await _images(10)
	await _action("voiture")
	await _images(60)
	return jeu.mode == "volant"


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
	# un emploi ailleurs, en gardant le garage
	if not await _agir(_point("monde:porte:garage2")):
		return false
	await _vu("candidature")
	if not await _presser("Passer l'entretien"):
		return false
	await _vu("question")
	for q in 5:
		var qcm := Qcm.courant
		if qcm == null or not await _presser("Réponse %s" % "ABCD"[int(qcm.items[qcm.i].a)]):
			break
		await _images(12)
		if q == 0:
			await _vu("reponse")
		var suite := _trouver("Question suivante")
		if suite == null:
			suite = _trouver("Suite")
		if suite == null:
			suite = _trouver("Continuer")
		if suite:
			await _presser(suite.text)
			await _images(12)
	await _vu("embauche")
	Interface.fermer_tout()
	await _images(20)
	await _vu("deux_metiers")
	await _action("carriere")
	await _vu("ma_carriere")
	Interface.fermer_tout()
	await _comptoir()
	await _vu("son_garage")
	Interface.fermer_tout()
	dire("   poste %s ; garage à soi %s" % [car.c.emp, car.c.coin])
	return car.c.emp == "ventoux" and car.c.coin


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
	await _client_au_comptoir(o)
	await _vu("client")
	await _comptoir()
	await _vu("devis_panne")
	if not await _presser("Accepter le travail"):
		return false
	await _vu("fiche_de_recherche")
	var v := a.voiture_de(o)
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
	for id: String in ["batterie", "alternateur"]:
		dire("   inspecter %s : %s" % [id, a.inspecter(o, id)])
		await _images(20)
	await _vu("cause_trouvee")
	return await _finir_panne(o)


func _finir_panne(o: Dictionary) -> bool:
	var a := jeu.atelier
	var pc := _point("atelier:garage1:ordinateur")
	await _agir(pc)
	await _vu("ordinateur")
	if not await _presser("Commander"):
		return false
	await _vu("commande")
	Interface.fermer_tout()
	await _images(10)
	await _vu("commandee")
	dire("   PRÉPARÉ : la livraison du lendemain arrive tout de suite")
	for c: Dictionary in a.stock.cmd:
		c.due = int(a.t_abs())
	await _images(120)
	if not await _reparer(o):
		return false
	await _comptoir()
	await _images(15)
	if not await _presser("Rendre la voiture"):
		return false
	await _images(10)
	if _trouver("Rendre les clés"):
		await _presser("Rendre les clés")
	await _vu("facture_panne")
	Interface.fermer_tout()
	return a.ordres.find(o) < 0 or o.etat == "depart"
