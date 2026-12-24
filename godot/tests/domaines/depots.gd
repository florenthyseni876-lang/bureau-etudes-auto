extends SuiteTests
## Voitures déposées au garage du patron qui travaille ailleurs (Depots) : quand, combien, quels travaux, facture entière au compte du garage,
## reprise sans perte, sauvegarde, changement d'emploi, revente, plusieurs garages, équipe, deux joueurs, écrans.

const Z := "garage1"


func tests() -> Array:
	return [
		["Quand et combien : seulement avec un emploi ailleurs, une ou deux par jour, jamais plus que les places ; interrupteur", _test_quand],
		["Travaux à la portée du joueur : niveau et outils", _test_portee],
		["Réparée le soir : facture entière au compte du garage, rien sur la paie ; pièce payée de sa poche remboursée", _test_facture],
		["Non faite : reprise au bout de trois jours, ni argent ni réputation perdus ; clé prise, elle reste", _test_reprise],
		["Sauvegarde et rechargement avec des dépôts, l'un en attente, l'autre commencé ; ancienne sauvegarde", _test_sauvegarde],
		["Occupé chez son employeur : le travail en cours, l'aide et la fiche ne changent pas", _test_occupe],
		["Changement d'emploi, retour au garage, revente avec des voitures en attente", _test_emploi],
		["Plusieurs garages : chacun ses dépôts et son compte", _test_plusieurs],
		["Avec un salarié : seulement les clients que l'équipe ne peut pas prendre", _test_equipe],
		["À deux : l'invité ne reçoit pas de dépôts à lui (il aide l'hôte : suite reseau_atelier)", _test_a_deux],
		["Comptoir, carnet et bureau : clé, nombre en attente, interrupteur", _test_ecrans],
	]


func _car() -> Carriere:
	return jeu.get_meta("carriere")


## Propriétaire du Garage du Coin, mécanicien chez Ventoux, niveau 5, tous les outils ; aucune arrivée ordinaire.
func _patron_employe() -> Carriere:
	var car := _car()
	var a := jeu.atelier
	Interface.fermer_tout()
	for o: Dictionary in a.ordres.duplicate():
		a._fin_client(o)
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 850.0
	for id: String in ReglesAtelier.outils_catalogue():
		a.inventaire.outils[id] = 1
	a.inventaire.objets.clear()
	a.arrivees_automatiques = true
	a.prochain["garage2"] = INF
	a.prochain[Z] = INF
	car.employes.lire({})
	car.c.equipe = car.employes.etat
	car.patron.lire({})
	car.c.pat = car.patron.etat
	car.c.coin = true
	car.embaucher("ventoux")
	var s := car.societe(Z)
	s.compte = 3000.0
	Partie.argent = 1000.0
	Partie.temps_fige = true
	Partie.minute = 600.0
	jeu.descendre()
	jeu.pieton.placer(Vector3(300, 0, 300), 0.0)       # loin : les voitures sont déjà garées quand on revient
	return car


## Fait passer une journée de dépôts ; renvoie leur nombre.
func _journee(car: Carriere) -> int:
	var n := jeu.atelier.ordres.size()
	for m in range(480, 1141, 30):
		Partie.minute = float(m)
		car.depots.avancer()
	return jeu.atelier.ordres.size() - n


func _finir(o: Dictionary) -> Dictionary:
	var a := jeu.atelier
	for id: String in a._auto_reste(o):
		a.stock.ajouter(str(o.zone), id, 1)
	var r := a.travail_auto(o, false)
	if r != "":
		return {"refus": r}
	var g: GarageAtelier = a.garages[str(o.zone)]
	a.voiture_de(o).placer(g.places[0][0], float(g.places[0][1]))
	return a.rendre(o)


func _test_quand() -> Array:
	var car := _patron_employe()
	var d := car.depots
	var a := jeu.atelier
	var ailleurs := d.ouvert(Z)
	car.embaucher("patron")
	var chez_soi := d.ouvert(Z)
	car.demissionner()
	var sans := d.ouvert(Z)
	car.embaucher("ventoux")
	car.c.coin = false
	var pas_a_soi := d.ouvert(Z)
	car.c.coin = true
	var par_rep := {}
	for rep: float in [0.0, 100.0]:
		car.patron.G(Z).rep = rep
		var n := 0
		var jours := []
		for j in 40:
			Partie.jour += 1
			var k := _journee(car)
			n += k
			jours.append(k)
			for o: Dictionary in a.ordres.duplicate():
				a._fin_client(o)
		par_rep[rep] = [n, jours.min(), jours.max()]
	# personne ne vient les chercher : la cour ne déborde pas
	var places: int = (a.garages[Z] as GarageAtelier).places.size()
	for j in 6:
		Partie.jour += 1
		_journee(car)
	var pleine: int = d.en_attente(Z).size()
	d.basculer(Z)
	for o: Dictionary in a.ordres.duplicate():
		a._fin_client(o)
	Partie.jour += 1
	var coupe := _journee(car)
	d.basculer(Z)
	var ok: bool = ailleurs and not chez_soi and not sans and not pas_a_soi and par_rep[0.0] == [40, 1, 1] and par_rep[100.0] == [80, 2, 2] and pleine <= places and pleine > 0 and coupe == 0
	return [ok, "emploi ailleurs %s, chez soi %s, sans emploi %s, garage vendu %s ; 40 jours, réputation 0 et 100 [total, mini, maxi] : %s ; sans réparer : %d voitures pour %d places ; interrupteur coupé : %d" % [ailleurs, chez_soi, sans, pas_a_soi, par_rep, pleine, places, coupe]]


func _test_portee() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 60.0                    # niveau 2
	a.inventaire.outils.erase("valise")
	a.inventaire.outils.erase("cle_dyn")
	var n := 0
	var hors := []
	for i in 40:
		var o := a.deposer(Z)
		if o.is_empty():
			continue
		n += 1
		for id: String in (o.ordre as Array) + ([o.symp.c] if o.get("symp") is Dictionary else []):
			var p := Catalogues.piece(id)
			if a.niveau(str(p.comp)) < int(p.niv) or not a.inventaire.a_outil(str(p.outil)):
				hors.append("%s (niveau %d, %s)" % [id, p.niv, p.outil])
		a._fin_client(o)
	return [n >= 20 and hors.is_empty() and car.depots.actif(Z), "%d dépôts au niveau 2 sans clé dynamométrique ; hors de portée : %s" % [n, hors]]


func _test_facture() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var s := car.societe(Z)
	var o := a.deposer(Z, {"travaux": ["plaq_av"], "nom": "Plaquettes", "mdl": "p208"})
	a.accepter(o)
	var pris: bool = o.etat == "travail"
	Partie.minute = 1260.0          # 21 h
	var devis := ReglesAtelier.devis_ordre(o)
	var compte0 := float(s.compte)
	var job := _finir(o)
	Interface.fermer_tout()
	var entiere: bool = not job.is_empty() and not job.has("refus") and is_equal_approx(float(s.compte), compte0 + float(job.pay)) and float(job.part) >= float(devis.facture) - 1.0 and Partie.argent == 1000.0 \
		and job.partPct == null and int(job.note) >= 4 and car.c.emp == "ventoux"
	# pièce achetée au magasin avec son argent : le compte du garage la rembourse
	var o2 := a.deposer(Z, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208"})
	a.accepter(o2)
	a.acheter_piece("batterie")
	var prix := 1000.0 - Partie.argent
	var compte1 := float(s.compte)
	a.travail_auto(o2, false)
	a.voiture_de(o2).placer((a.garages[Z] as GarageAtelier).places[1][0], 0.0)
	var job2 := a.rendre(o2)
	Interface.fermer_tout()
	var rembourse: bool = prix > 0.0 and is_equal_approx(Partie.argent, 1000.0) and is_equal_approx(float(s.compte), compte1 + float(job2.pay) - prix)
	return [pris and entiere and rembourse, "clé prise %s ; devis %s, encaissé par le compte %s, argent du joueur inchangé : %s ; batterie payée %s de sa poche, remboursée : %s" % [
		pris, Partie.euros(float(devis.facture)), Partie.euros(float(job.get("pay", 0.0))), entiere, Partie.euros(prix), rembourse]]


func _test_reprise() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var s := car.societe(Z)
	var o := a.deposer(Z)
	var prise := a.deposer(Z)
	a.accepter(prise)
	var avant := [Partie.argent, float(s.compte), a.reputation, car.patron.reputation(Z)]
	var j0 := Partie.jour
	var la := []
	for d in [1, 2, 3]:
		Partie.jour = j0 + d
		car.depots.nouveau_jour(Partie.jour)
		la.append(o.etat)
	# le délai d'un client ordinaire ne la concerne pas
	Partie.minute = 700.0
	a._minute()
	var apres := [Partie.argent, float(s.compte), a.reputation, car.patron.reputation(Z)]
	var ok: bool = la == ["depot", "depot", "depart"] and avant == apres and prise.etat == "travail"
	return [ok, "matins suivants : %s ; argent, compte, réputations avant %s, après %s ; clé prise : %s" % [la, avant, apres, prise.etat]]


func _test_sauvegarde() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var o := a.deposer(Z)
	var o2 := a.deposer(Z, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208"})
	a.accepter(o2)
	a.basculer_capot(o2)
	car.depots.basculer(Z)
	var ids := [str(o.id), str(o2.id)]
	var atelier_: Dictionary = JSON.parse_string(JSON.stringify(a.ecrire()))
	var carriere_: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	a.lire(atelier_)
	car.lire(carriere_)
	var r1 := a.ordre_par_id(ids[0])
	var r2 := a.ordre_par_id(ids[1])
	var relu: bool = r1.get("etat") == "depot" and r2.get("etat") == "travail" and int(r2.st.capot) == 1 and a._scene[ids[0]].client == null and a.voiture_de(r1) != null and not car.depots.actif(Z)
	a._minute()
	var restent: bool = r1.etat == "depot" and r2.etat == "travail"
	car.depots.basculer(Z)
	a.accepter(r1)
	var suite: bool = r1.etat == "travail"
	# ancienne sauvegarde : rien sur les dépôts
	(carriere_.pat.g[Z] as Dictionary).erase("depots")
	car.lire(carriere_)
	var ancienne := car.depots.actif(Z) and car.depots.ouvert(Z)
	return [relu and restent and suite and ancienne, "relus à l'identique %s ; toujours là la minute d'après %s ; clé prise ensuite %s ; ancienne sauvegarde, dépôts actifs %s" % [relu, restent, suite, ancienne]]


func _test_occupe() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var e := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208"}, "garage2")
	a.accepter(o)
	var g2: GarageAtelier = a.garages["garage2"]
	jeu.pieton.placer(g2.comptoir.global_position + Vector3(0, 0, 2), 0.0)
	e.imposee = true
	await _images(30)
	var suivie: String = e.suivie
	var fiche := PanneauxAtelier.fiche(a)
	var d := a.deposer(Z, {"travaux": ["plaq_av"], "nom": "Plaquettes", "mdl": "p208"})
	var chauffeur: ConducteurAuto = a._scene[d.id].conducteur          # le garage est en face : la voiture arrive par la rue
	var en_route := chauffeur != null
	if chauffeur:
		a.accepter(d)
		en_route = d.etat == "depot"          # pas de clé tant qu'elle n'est pas garée
		chauffeur.voiture.placer(chauffeur.points[-1], chauffeur.cap_final)
		chauffeur._terminer()
	a.accepter(d)                       # même clé prise, elle ne prend pas la place du travail d'ici
	await _images(30)
	a._minute()
	var pareil: bool = e.suivie == suivie and suivie == str(o.id) and PanneauxAtelier.fiche(a) == fiche and o.etat == "travail" and d.etat == "travail"
	# arrivé à son garage : c'est elle que l'on suit
	jeu.pieton.placer((a.garages[Z] as GarageAtelier).comptoir.global_position + Vector3(0, 0, -1.5), 0.0)
	var v := a.voiture_de(d)
	jeu.pieton.placer(v.global_position + Vector3(2.5, 0, 0), 0.0)
	await _images(60)
	var chez_soi := e.suivie == str(d.id)
	e.imposee = false
	return [pareil and en_route and chez_soi and car.c.emp == "ventoux", "chez l'employeur, aide et fiche inchangées : %s ; à son garage, l'aide suit la voiture déposée : %s" % [pareil, chez_soi]]


func _test_emploi() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var o := a.deposer(Z)
	var r := {}
	for emp: String in ["brivio", "patron", "aucun", "ventoux"]:
		if emp == "aucun":
			car.demissionner()
		else:
			car.embaucher(emp)
		a._minute()
		r[emp] = o.etat == "depot"
	car.embaucher("patron")
	a.accepter(o)
	var s := car.societe(Z)
	var c0 := float(s.compte)
	var job := _finir(o)
	Interface.fermer_tout()
	r.faite_en_patron = not job.has("refus") and is_equal_approx(float(s.compte), c0 + float(job.get("pay", 0.0))) and float(job.get("pay", 0.0)) > 0.0
	car.embaucher("ventoux")
	var o2 := a.deposer(Z)
	var o3 := a.deposer(Z)
	a.accepter(o3)
	car.revendre_garage()
	r.vendu = o2.etat == "depart" and o3.etat == "depart" and not car.depots.ouvert(Z) and car.c.emp == "ventoux"
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_plusieurs() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	Partie.argent = 400000.0
	a.reputation = 80.0
	var achat := car.immo.acheter("garage5", "cash")
	var s5 := car.societe("garage5")
	var c1 := float(car.societe(Z).compte)
	var c5 := float(s5.compte)
	Partie.jour += 1
	_journee(car)
	var n := [car.depots.en_attente(Z).size(), car.depots.en_attente("garage5").size()]
	var o: Dictionary = car.depots.en_attente("garage5")[0] if n[1] > 0 else {}
	if o.is_empty():
		return [false, "achat « %s » ; dépôts %s" % [achat, n]]
	a.accepter(o)
	var job := _finir(o)
	Interface.fermer_tout()
	var bon: bool = not job.has("refus") and is_equal_approx(float(s5.compte), c5 + float(job.get("pay", 0.0))) and float(car.societe(Z).compte) == c1
	var vente := car.immo.vendre("garage5")
	var reste := a.ordres_de("garage5").filter(func(x: Dictionary) -> bool: return x.etat != "depart").size()
	return [n[0] > 0 and bon and vente == "" and reste == 0 and car.depots.en_attente(Z).size() == n[0], "dépôts %s ; facture au bon compte %s (%s) ; garage revendu, il reste %d voiture(s) là-bas" % [n, bon, job.get("refus", ""), reste]]


func _test_equipe() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var eq := car.employes
	var cv := ReglesEmployes.cv(eq.rnd, Z, "mecanicien", 0.5, "cvd", Partie.jour)
	eq.G(Z).cv.append(cv)
	eq.embaucher(Z, "cvd", 2100.0)
	Partie.jour += 1
	var seuls := _journee(car)                  # l'équipe a de la place : personne ne dépose
	var heures: Array = (car.patron.G(Z).depots.heures as Array).duplicate()
	Partie.minute = 1100.0
	var g := eq.G(Z)
	for i in 12:
		g.next = 0.0
		eq._clients(Z)
	var equipe := eq.voitures(Z).size()
	var deposees := car.depots.en_attente(Z).size()
	return [seuls == 0 and equipe >= 1 and deposees == heures.size() and deposees in [1, 2], "journée sans atelier plein : %d dépôt ; atelier plein (%d voitures à l'équipe) : %d dépôt(s) sur %d prévus" % [seuls, equipe, deposees, heures.size()]]


func _test_a_deux() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var o := a.deposer(Z)
	a.accepter(o)
	var duo := AtelierADeux.new()
	var normal := a.faire_venir_client(true, {}, "garage2")
	a.accepter(normal)
	duo.a = a
	var partages: Array = duo._partages()
	duo.free()
	var cache := partages.has(normal) and partages.has(o)
	Partie.invite = true
	Partie.jour += 1
	var chez_lui := _journee(car)
	Partie.invite = false
	return [cache and chez_lui == 0, "voiture déposée montrée à l'autre joueur : %s ; invité, aucun dépôt : %d" % [cache, chez_lui]]


func _test_ecrans() -> Array:
	var car := _patron_employe()
	var a := jeu.atelier
	var r := {}
	car.c.stats.merge({"jobs": 20, "vid": 3, "paid": 10}, true)
	car.c.stats.erase("depots")
	a.stats.rendues = 20
	var o := a.deposer(Z)
	a.deposer(Z)
	r.objectif = "déposée" in str(car.objectif_courant().titre)
	var point: Interactif = null
	for i in jeu.interactions.liste:
		if i.nom == "atelier:garage1:comptoir":
			point = i
	r.point = "2 voitures déposées" in point.texte()
	PanneauxAtelier.comptoir(a, Z)
	await _images(3)
	var p := Interface.panneau_actif() as Panneau
	var textes := p.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	r.mot = textes.any(func(t: String) -> bool: return t.contains("Mot de " + str(o.client)))
	r.interrupteur = p.appuyer("Accepter les dépôts : oui") and not car.depots.actif(Z)
	await _images(3)
	p = Interface.panneau_actif() as Panneau
	r.rallume = p.appuyer("Accepter les dépôts : non") and car.depots.actif(Z)
	await _images(3)
	r.cle = (Interface.panneau_actif() as Panneau).appuyer("Prendre la clé") and a.ordres.any(func(x: Dictionary) -> bool: return x.etat == "travail")
	Interface.fermer_tout()
	PanneauxAtelier.carnet(a)
	await _images(3)
	textes = (Interface.panneau_actif() as Panneau).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	r.carnet = textes.any(func(t: String) -> bool: return "1 voiture déposée" in t) and textes.any(func(t: String) -> bool: return "clé au comptoir jusqu'au jour" in t)
	Interface.fermer_tout()
	PanneauxPatron.ouvrir(car, Z)
	await _images(3)
	textes = (Interface.panneau_actif() as Panneau).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	r.mon_garage = "1 en attente de vous" in textes
	Interface.fermer_tout()
	r.payeur = a.payeur(Z) == "biz"
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]
