extends SuiteTests
## Lot 10 — clients de la personnalisation, emplois de préparateur et de carrossier, stock et moteurs préparés
## (scripts/tuning/, js/58 §4, §7 et §8) : scénario web 44-meca-tuning-atelier.js, parties 7 à 9.

func tests() -> Array:
	return [
		["Valeurs du web : devis, étapes, factures, paie, notes, coût et risque des pannes", _test_web],
		["Embauche : niveaux et réputation demandés ; on reste patron de son garage", _test_embauche],
		["Commande à Prépa Vallon : arrivée par la rue, étapes, pièces livrées, cartographie, facture", _test_commande],
		["Préparateur : deux clients, la même pièce ; l'aide des premières commandes ; l'attente dite ; le soir ; l'ancien garage", _test_attente],
		["Cour et postes : un trajet sans rien toucher dans tous les garages", _test_trajets],
		["Atelier Éclat : peinture en cabine, client oublié", _test_eclat],
		["Garage à soi équipé : banc et cabine en place, clients reçus même avec un emploi ailleurs", _test_garage],
		["Toutes les commandes se montent, jamais au-dessus du niveau du joueur", _test_tirages],
		["Pièces en stock : au bureau, à l'étagère et sur sa propre voiture", _test_stock],
		["Commander depuis le menu, viser le banc et le poste, repérer les ateliers", _test_points],
		["Moteur préparé : usure, avertissement, panne qui laisse rouler, réparation, révision", _test_moteur],
		["Sauvegarde : commande en cours, usure et panne retrouvées", _test_sauvegarde],
	]


func _tuning() -> Tuning:
	var t := Tuning.de(jeu)
	t.hasard = false
	t.clients.hasard = false
	Partie.argent = 400000.0
	Partie.minute = 600.0
	jeu.atelier.arrivees_automatiques = false
	jeu.atelier.reputation = 80.0
	jeu.atelier.xp = {"preparation": 900.0, "moteur": 900.0, "liaison": 900.0, "entretien": 900.0}
	if jeu.mode == "volant":
		jeu.descendre()
	return t


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


## Références extraites du jeu web par outils/tuning_clients_web.js.
func _test_web() -> Array:
	var t := _tuning()
	var c := t.clients
	var a := jeu.atelier
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/tuning_clients_references.json"))
	var ecarts: Array[String] = []
	var egal := func(ou: String, nous: float, web: float) -> void:
		if absf(nous - web) > 0.0051:
			ecarts.append("%s %s ≠ %s" % [ou, nous, web])
	for r: Dictionary in ref.commandes:
		t.carriere.embaucher("prepa" if r.zone == "tune1" else "style")
		var ou := "%s/%s" % [r.tpl, r.m]
		var o := c.creer({"zone": r.zone, "tpl": r.tpl, "model": r.m, "instantane": true})
		if o.is_empty():
			ecarts.append(ou + " refusée")
			continue
		for k: String in ["devis", "parts", "labor"]:
			egal.call(ou + " " + k, o[k], r[k])
		if o.items.map(ReglesTuning.nom_element) != r.items:
			ecarts.append("%s éléments %s ≠ %s" % [ou, o.items.map(ReglesTuning.nom_element), r.items])
		var l := ClientsTuning.etapes_de(o)
		if l.size() != r.etapes.size():
			ecarts.append(ou + " nombre d'étapes")
		else:
			for i in l.size():
				egal.call("%s étape %d" % [ou, i], l[i].mo, r.etapes[i][1])
				# écart voulu : une peinture mate ne se « rend pas brillante »
				if l[i].txt != r.etapes[i][0] and l[i].txt != "Polir et contrôler la teinte":
					ecarts.append("%s « %s » ≠ « %s »" % [ou, l[i].txt, r.etapes[i][0]])
		c.commandes.erase(o)
		c._liberer(o)
		await _images(1)
	for r: Dictionary in ref.factures:
		t.carriere.embaucher("prepa" if r.zone == "tune1" else "style")
		var ou := "%s/%s q%s r%d" % [r.tpl, r.m, r.q, r.retard]
		a.reputation = 50.0
		a.xp = {"preparation": 800.0, "moteur": 0.0, "liaison": 0.0}
		var o := c.creer({"zone": r.zone, "tpl": r.tpl, "model": r.m, "instantane": true})
		if o.is_empty():
			ecarts.append(ou + " refusée")
			continue
		o.steps = ClientsTuning.etapes_de(o)
		o.step = o.steps.size()
		o.status = "wip"
		o.q = [float(r.q)]
		o.ot0 = float(o.ot0) - float(r.retard)
		var d := c.rendre(o)
		for k: String in ["facture", "tip", "pay", "stars", "xp"]:
			egal.call(ou + " " + k, d[k], r[k])
		egal.call(ou + " réputation", a.reputation - 50.0, r.rep)
		egal.call(ou + " xp moteur", a.xp.moteur, r.moteur)
		egal.call(ou + " xp liaison", a.xp.liaison, r.liaison)
		c._liberer(o)
		await _images(1)
	var noms := {"surchauffe_t": "surchauffe"}
	for x: Array in ref.couts:
		await _voiture(t, x[0], ref.cfg)
		t.etat.panne.clear()
		egal.call("panne %s %s" % [x[0], x[1]], t.declarer_panne("surchauffe_t" if x[1] == "surchauffe" else x[1]).cost, x[2])
	t.etat.panne.clear()
	for x: Array in ref.revisions:
		await _voiture(t, x[0], ref.cfg)
		t.etat.wear[t.cle()] = x[1]
		egal.call("révision %s %d" % [x[0], x[1]], t.prix_revision("tune1"), x[2])
		egal.call("fiabilité %s %d" % [x[0], x[1]], roundf(t.fiabilite()), x[3])
	await _voiture(t, "golfgti", ref.cfg)
	var risques: Array[String] = []
	for x: Array in ref.risque:
		t.etat.wear[t.cle()] = x[0]
		risques.append("%.3f %%" % (t.risque() * 100.0))
		if absf(t.risque() - float(x[1])) > 1e-6:
			ecarts.append("risque à %d %% d'usure : %s ≠ %s" % [x[0], t.risque(), x[1]])
	# fréquence de chaque panne : 6 000 tirages de chaque côté
	var vus := {}
	for i in 6000:
		t.etat.panne.clear()
		var id: String = t.declarer_panne().id
		vus[noms.get(id, id)] = int(vus.get(noms.get(id, id), 0)) + 1
	Interface.fermer_tout()
	var pire := 0.0
	for id: String in ref.pannes.keys() + vus.keys():
		pire = maxf(pire, absf(float(vus.get(id, 0)) - float(ref.pannes.get(id, 0))) / 6000.0)
	if pire > 0.04:
		ecarts.append("fréquences %s ≠ %s" % [vus, ref.pannes])
	var tirs := range(400).map(func(_i: int) -> int: return c.delai_suivant())
	if tirs.min() != ref.rythme.min() or tirs.max() != ref.rythme.max():
		ecarts.append("rythme %d-%d ≠ %d-%d" % [tirs.min(), tirs.max(), ref.rythme.min(), ref.rythme.max()])
	return [ecarts.is_empty(), "%d commandes, %d factures, %d coûts de panne ; risque par minute %s ; fréquences à %.1f points près ; un client toutes les %d à %d min ; %d écart(s) : %s" % [
		ref.commandes.size(), ref.factures.size(), ref.couts.size(), ", ".join(risques), pire * 100.0, tirs.min(), tirs.max(), ecarts.size(), "aucun" if ecarts.is_empty() else " | ".join(ecarts.slice(0, 15))]]


func _voiture(t: Tuning, mdl: String, cfg: Dictionary) -> void:
	if t.modele() != mdl or t.cfg().p.is_empty():
		t.carriere.changer_voiture({"id": "ref_" + mdl, "nom": mdl, "kind": "sport", "color": 0x2244aa, "model": mdl})
		await _images(2)
		t._changer(ReglesTuning.nettoyer(cfg))


func _test_embauche() -> Array:
	var t := _tuning()
	var c := t.carriere
	c.embaucher("patron")
	jeu.atelier.reputation = 5.0
	var sans_rep := t.embaucher("tune1")
	jeu.atelier.reputation = 80.0
	jeu.atelier.xp.moteur = 0.0
	var sans_niveau := t.embaucher("tune1")
	jeu.atelier.xp.moteur = 900.0
	PanneauxTuning.accueil(t, "tune1")
	await _images(2)
	var clic := _panneau().appuyer("Se faire embaucher")
	await _images(2)
	Interface.fermer_tout()
	var but := c.tutoriel()
	c.sur_evenement("tuning:rendue", {})
	var objectif: bool = but.get("zone") == "tune1" and "préparée" in str(but.titre) and c.tutoriel().is_empty()
	var ok: bool = objectif and c.c.emp == "prepa" and t.zone_travail() == "tune1" and c.possede("garage1") and jeu.atelier.payeur("tune1") == "emp" and t.capacites("tune1").diy
	c.demissionner()
	return [sans_rep != "" and sans_niveau != "" and clic and ok and c.possede("garage1"), "sans réputation : « %s » ; sans niveau : refus ; embauché en restant propriétaire du Garage du Coin %s" % [sans_rep, ok]]


func _test_commande() -> Array:
	var t := _tuning()
	var c := t.clients
	t.carriere.embaucher("prepa")
	jeu.pieton.placer(Garage.de_zone("tune1").W(5.0, 8.0), 0.0)
	var o := c.creer({"zone": "tune1", "tpl": "stage1x", "model": "golfgti"})
	if o.is_empty():
		return [false, "aucun client"]
	for i in 2400:
		if o.status == "new":
			break
		await _images(1)
	var v := c.voiture_de(o)
	var g: GarageAtelier = jeu.atelier.garages["tune1"]
	var garee: bool = o.status == "new" and g.dans_la_cour(v.global_position)
	await _viser(c._scene[o.id].point, 1.6, Vector3(0, 0, 1))
	await _appuyer("interagir")
	await _images(2)
	if _panneau() == null or not _panneau().appuyer("Accepter la commande"):
		return [false, "le client ne se laisse pas aborder (visé : %s, statut %s)" % [_nom_cible(), o.status]]
	Interface.fermer_tout()
	jeu.pieton.placer(Garage.de_zone("tune1").W(11.0, 20.0), 0.0)      # hors du passage
	var en_route: bool = c.en_manoeuvre(o) and not c.etape(o, 0).ok
	var bond := await _suivre(c, o, v)
	var au_banc: bool = en_route and bond < 0.08 and Garage.de_zone("tune1").contient(v.global_position)
	var n: int = o.steps.size()
	var saute: bool = c.etape(o, 2).ok
	var st := jeu.atelier.stock
	var ids := ["tune:exh1", "tune:ecu1"]
	var commandees: bool = ids.all(func(id: String) -> bool: return st.qte("tune1", id) == 0 and st.en_commande("tune1", id) == 1)
	c.etape(o, 0)
	var attend := c.etape(o, 1)
	Partie.jour += 1
	st.livrer(jeu.atelier.t_abs())
	var livrees: bool = ids.all(func(id: String) -> bool: return st.qte("tune1", id) == 1)
	# l'horloge a sauté d'un jour : le client n'attend pas plus pour autant
	o.ot0 = jeu.atelier.t_ouvert()
	var ok := true
	var carto := 0.0
	for i in range(1, n):
		var r := c.etape(o, i)
		ok = ok and r.ok
		if r.get("banc", false):
			var p := PanneauxClientsTuning.cartographie(c, o)
			await _images(2)
			var but := PanneauxClientsTuning.objectif(o)
			for k in 3:
				(p.find_child("Reglage%d" % k, true, false) as HSlider).value = but[k]
			p.appuyer("Lancer un essai au banc")
			p.appuyer("Valider la cartographie")
			await _images(2)
			Interface.fermer_tout()
			carto = o.q[o.q.size() - 1]
	var vides: bool = ids.all(func(id: String) -> bool: return st.qte("tune1", id) == 0)
	var montee: bool = o.cfg.p.get("ecu") == "ecu1" and o.cfg.p.get("exh") == "exh1"
	var argent := Partie.argent
	var xp := float(jeu.atelier.xp.preparation)
	var r := c.rendre(o)
	bond = maxf(bond, await _suivre(c, o, v))
	var dehors := bond < 0.08 and not Garage.de_zone("tune1").contient(v.global_position)
	var fin: bool = r.facture > 200.0 and r.stars >= 1 and r.stars <= 5 and r.emp and is_equal_approx(Partie.argent - argent, r.pay) and r.pay > 0.0 and float(jeu.atelier.xp.preparation) - xp == r.xp and c.commandes.is_empty()
	var bon: bool = garee and au_banc and n >= 6 and not saute and commandees and not attend.ok and attend.wait and livrees and ok and is_equal_approx(carto, 1.0) and vides and montee and fin and dehors
	return [bon, "plus grand pas entre cour et poste %.0f cm ; " % (bond * 100.0) + "garée dans la cour %s, au poste %s ; %d étapes ; pièces commandées %s puis livrées %s ; « %s » ; cartographie parfaite %.0f %% ; facture %s, paie %s, %d étoiles, +%d xp ; repart %s" % [garee, au_banc, n, commandees, livrees, attend.msg, carto * 100.0, Partie.euros(r.facture), Partie.euros(r.pay), r.stars, r.xp, dehors]]


func _test_attente() -> Array:
	var t := _tuning()
	var c := t.clients
	var car: Carriere = t.carriere
	var a := jeu.atelier
	var st := a.stock
	var r := {}
	c.hasard = false
	a.arrivees_automatiques = false
	r.nom = ReglesAtelier.nom_competence("preparation") == "Préparation (tuning)" and ReglesAtelier.nom_competence("freinage") == "Freinage"
	Partie.jour = 30
	Partie.minute = 600.0
	# des clients attendent au Garage du Coin quand il le quitte pour un métier sans garage : ils repartent, sans reproche
	car.embaucher("meca")
	a.faire_venir_client(true, {}, "garage1")
	var rep := a.reputation
	car.embaucher("prepa")
	car.c.stats.tune = 0
	a._minute()
	r.ancien_garage = not a.ordres.any(func(o: Dictionary) -> bool: return str(o.zone) == "garage1" and o.etat != "depart") and a.reputation == rep
	var g := Garage.de_zone("tune1")
	jeu.pieton.placer(g.W(5.0, 8.0), 0.0)
	var l := [c.creer({"zone": "tune1", "tpl": "stage1x", "model": "golfgti", "instantane": true})]
	c.accepter(l[0])
	l.append(c.creer({"zone": "tune1", "tpl": "stage1x", "model": "golfgti", "instantane": true}))
	r.a_accepter = str(car.objectif_courant().titre) == "Rendez votre première voiture préparée"
	c.accepter(l[1])
	r.deux_pieces = ["tune:exh1", "tune:ecu1"].all(func(id: String) -> bool: return st.en_commande("tune1", id) == 2)
	# devant la première : l'anneau guide les premières préparations, même après cent réparations
	a.stats.rendues = 100
	a.stats.faits = {"huile": 1}
	var v := c.voiture_de(l[0])
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.8, 0.0)
	var etape := jeu.get_node("EtapeSuivante") as EtapeSuivante
	await _images(60)
	r.guide = etape.phrase != ""
	t.etat.stats.done = EtapeSuivante.PREPARATIONS
	await _images(40)
	r.plus_apres = etape.phrase == ""
	t.etat.stats.done = 0
	# les deux anciens équipements sont déposés : plus rien à faire avant demain, l'écran le dit
	for o: Dictionary in l:
		while not (o.steps[int(o.step)] as Dictionary).has("piece"):
			if not c.etape(o, int(o.step)).ok:
				break
	Partie.minute = 700.0
	var but := car.objectif_courant()
	r.attente = str(but.titre) == "Pièces livrées demain à 9 h" and "Rien à faire sur ces voitures" in str(but.aide)
	r.fiche = "pièce livrée demain à 9 h" in c.texte_fiche()
	r.postes_pris = ("votre temps est libre" in str(but.aide)) == (c.postes("tune1").size() == 2)
	for i in 300:
		if "pas encore livrée" in etape.phrase:
			break
		await _images(1)
	r.pas_livree = "pas encore livrée" in etape.phrase
	var dit := etape.phrase
	var deja := c.etape(l[1], int(l[1].step))
	r.une_seule_fois = not deja.ok and "déjà commandée" in str(deja.msg) and st.en_commande("tune1", "tune:exh1") == 2
	# le soir : rien à préparer avant la livraison, on peut aller dormir ; une voiture à finir passe d'abord
	Partie.minute = 1270.0
	r.dormir = "allez dormir" in str(car.objectif_courant().titre)
	Partie.jour = 31
	Partie.minute = 545.0
	st.livrer(a.t_abs())
	r.livrees = c.livraison(l[0]) == -1 and st.qte("tune1", "tune:exh1") == 2 and not "Pièces livrées" in str(car.objectif_courant().titre)
	Partie.minute = 1270.0
	r.a_finir = not "allez dormir" in str(car.objectif_courant().titre)
	for o: Dictionary in l:
		c._partir(o)
	Interface.fermer_tout()
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; l'aide dit « %s » ; objectif d'attente « %s — %s »" % [r, dit, but.titre, but.aide]]


## Attend la fin de la manœuvre ; renvoie le plus grand déplacement d'une image à l'autre (m).
func _suivre(c: ClientsTuning, o: Dictionary, v: Voiture) -> float:
	var pire := 0.0
	var avant := v.global_position
	for i in 6000:
		if not c.en_manoeuvre(o):
			break
		await get_tree().physics_frame
		pire = maxf(pire, Vector2(v.global_position.x - avant.x, v.global_position.z - avant.z).length())
		avant = v.global_position
	return pire


## De chaque place de chaque garage à chaque poste, il existe un trajet où la voiture ne touche rien.
func _test_trajets() -> Array:
	var t := _tuning()
	var sans: Array[String] = []
	var n := 0
	var pire := 0.0
	var longueur := 0.0
	jeu.voiture.placer(Vector3(400, 0, 400), 0.0)
	for zone: String in ["tune1", "tune2", "garage1", "garage2", "garage3", "garage4", "garage5", "garage6", "garage7"]:
		var g: GarageAtelier = jeu.atelier.garages[zone]
		var postes := EquipementsTuning.postes(jeu, zone, {} if zone.begins_with("tune") else {"banc": 1, "cabine": 1})
		for mdl: String in ["golfgti", "mustang"]:
			var v := jeu.ajouter_voiture(Color.RED, Vector3(500, 0, 500), 0.0)
			v.changer_modele(mdl)
			await _images(2)
			for pl: Array in g.places:
				for p: Dictionary in postes:
					n += 1
					var t0 := Time.get_ticks_usec()
					var l := ManoeuvreAuto.trajet(jeu, v, zone, pl[0], pl[1], p.pos, p.cap)
					pire = maxf(pire, (Time.get_ticks_usec() - t0) / 1000.0)
					longueur = maxf(longueur, ManoeuvreAuto.longueur(l))
					if l.is_empty():
						sans.append("%s place %d → %s (%s)" % [zone, g.places.find(pl), p.genre, mdl])
			jeu.retirer_voiture(v)
	for z: String in jeu.atelier.garages:
		EquipementsTuning.retirer(z)
	return [sans.is_empty(), "%d trajets, le plus long %.0f m, calcul le plus lent %.0f ms ; sans passage : %s" % [n, longueur, pire, "aucun" if sans.is_empty() else ", ".join(sans)]]


func _test_eclat() -> Array:
	var t := _tuning()
	var c := t.clients
	var refus := t.embaucher("tune2")
	var o := c.creer({"zone": "tune2", "tpl": "mat", "model": "clio4", "instantane": true})
	c.accepter(o)
	await _images(3)
	var cabine: int = o.steps.filter(func(s: Dictionary) -> bool: return s.get("booth", false)).size()
	var ok := true
	for i in o.steps.size():
		ok = ok and c.etape(o, i).ok
	var mate: bool = o.cfg.paint != null and o.cfg.paint.f == "mat"
	var r := c.rendre(o)
	# oublié : il repart et cela coûte de la réputation, comme sur le web
	var rep := jeu.atelier.reputation
	var b := c.creer({"zone": "tune2", "tpl": "bandes", "model": "clio4", "instantane": true})
	b.ot0 = -1e6
	c._chaque_minute()
	var parti := c.commandes.is_empty() and is_equal_approx(rep - jeu.atelier.reputation, 1.5)
	# démission : les clients de l'atelier ne vous en veulent pas
	c.creer({"zone": "tune2", "tpl": "bandes", "model": "clio4", "instantane": true})
	rep = jeu.atelier.reputation
	t.carriere.demissionner()
	var libre := c.commandes.is_empty() and jeu.atelier.reputation == rep
	return [refus == "" and cabine >= 2 and ok and mate and r.get("pay", 0.0) > 0.0 and parti and libre, "peinture : %d étapes en cabine, payée %s ; client oublié : −1,5 de réputation %s ; démission sans perte %s" % [cabine, Partie.euros(r.get("pay", 0.0)), parti, libre]]


func _test_garage() -> Array:
	var t := _tuning()
	var c := t.clients
	var car := t.carriere
	var lignes: Array[String] = []
	var ok := true
	for id: String in ["garage1", "garage2", "garage3", "garage4", "garage5", "garage6", "garage7"]:
		var g := Garage.de_zone(id)
		var genres := EquipementsTuning.postes(jeu, id, {"banc": 1, "cabine": 1}).map(func(p: Dictionary) -> String: return p.genre)
		ok = ok and genres == ["banc", "cabine"]
		lignes.append("%s %s" % [id.trim_prefix("garage"), "+".join(genres)])
		EquipementsTuning.retirer(id)
		await _images(1)
		ok = ok and g.get_node_or_null("Equipement_banc") == null
	# patron du Garage du Coin, équipé, mais employé chez Ventoux
	car.embaucher("patron")
	var sans := c.creer({"zone": "garage1"})
	var prix := Partie.argent
	ok = ok and t.equiper("garage1", "banc") == "" and prix - Partie.argent == 18000.0
	car.embaucher("ventoux")
	jeu.pieton.placer(Vector3(300, 0, 300), 0.0)
	var loin := c.lieux()
	jeu.pieton.placer(Garage.de_zone("garage1").W(0.0, 6.0), 0.0)
	await _images(2)
	var dedans := c.lieux()
	var o := c.creer({"zone": "garage1", "tpl": "admexh", "model": "golfgti", "instantane": true})
	if o.is_empty():
		return [false, "aucun client au garage équipé ; " + ", ".join(lignes)]
	var s := car.societe("garage1")
	s.compte = 5000.0
	c.accepter(o)
	for id: String in ["tune:adm1", "tune:exh1"]:
		jeu.atelier.stock.ajouter("garage1", id)
	for i in o.steps.size():
		ok = ok and c.etape(o, i).ok
	var avant := float(s.compte)
	var argent := Partie.argent
	var r := c.rendre(o)
	var paye: bool = is_equal_approx(float(s.compte) - avant, r.facture + r.tip) and Partie.argent == argent and avant < 5000.0
	# un client pas pris là où l'on ne travaille pas ne coûte rien
	var b := c.creer({"zone": "garage1", "tpl": "admexh", "model": "golfgti", "instantane": true})
	var rep := jeu.atelier.reputation
	b.ot0 = -1e6
	c._chaque_minute()
	var gratuit := jeu.atelier.reputation == rep and c.commandes.is_empty()
	return [ok and sans.is_empty() and loin.is_empty() and dedans == (["garage1"] as Array[String]) and paye and gratuit and car.c.emp == "ventoux", "équipements : %s ; employé chez Ventoux et patron : clients quand on est sur place %s, facture au compte du garage %s, client pas pris sans perte %s" % [", ".join(lignes), dedans, paye, gratuit]]


func _test_tirages() -> Array:
	var t := _tuning()
	var c := t.clients
	jeu.atelier.xp = {}
	t.carriere.embaucher("prepa")
	var trop := 0
	var n := 0
	for i in 60:
		var o := c.creer({"zone": "tune1", "instantane": true})
		if o.is_empty():
			continue
		n += 1
		for k in o.items.size():
			trop += int(ClientsTuning._niveau_de(o, k) > 1)
		c.commandes.erase(o)
		c._liberer(o)
	var impossibles: Array[String] = []
	for m: Array in Catalogues.tuning().modeles:
		var pool := ClientsTuning.voitures_pour("sport" if m[2] == "sport" else "style")
		var bons := pool.filter(func(v: Dictionary) -> bool: return not ClientsTuning.adapter(v.id, m[3]).is_empty()).size()
		if bons < pool.size() / 3:
			impossibles.append("%s %d/%d" % [m[0], bons, pool.size()])
	return [trop == 0 and impossibles.is_empty(), "débutant : %d clients sur 60 tirages, %d travaux trop difficiles ; %d modèles de commande, trop rares : %s" % [n, trop, Catalogues.tuning().modeles.size(), "aucun" if impossibles.is_empty() else ", ".join(impossibles)]]


func _test_stock() -> Array:
	var t := _tuning()
	t.carriere.embaucher("style")
	var a := jeu.atelier
	var r := a.commander("tune2", {"tune:tp2": 1}, "next")
	var p := PanneauxAtelier.ordinateur(a, "tune2")
	await _images(2)
	p.montrer_onglet("Personnalisation")
	var titres: Array = p.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	var au_bureau: bool = titres.any(func(x: String) -> bool: return x == str(ReglesTuning.piece("tp2").nom))
	Interface.fermer_tout()
	PanneauxAtelier.ordinateur(a, "garage1")
	await _images(2)
	var ailleurs: bool = _panneau().find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == str(ReglesTuning.piece("tp2").nom))
	Interface.fermer_tout()
	Partie.jour += 1
	a.stock.livrer(a.t_abs())
	var livree := a.stock.qte("tune2", "tune:tp2") == 1
	var z := Monde.zone("tune2")
	jeu.voiture.placer(Vector3((z.porte as Vector2).x, 0, (z.porte as Vector2).y), 0.0)
	var o := t.offre({"k": "part", "id": "tp2"}, "tune2")
	var argent := Partie.argent
	var pose := t.poser({"k": "part", "id": "tp2"}, "tune2")
	var maison: int = a.stock.ajouter("appart", "tune:tp2") if a.stock.est_maison("appart") else 0
	var repare: bool = Catalogues.pieces().any(func(q: Dictionary) -> bool: return str(q.id).begins_with("tune:"))
	return [r.ok and au_bureau and not ailleurs and livree and o.stock and pose.ok and argent == Partie.argent and a.stock.qte("tune2", "tune:tp2") == 0 and maison == 0 and not repare, "rubrique au bureau %s (absente du Garage du Coin %s) ; livrée le lendemain %s ; posée depuis le stock sans la repayer %s" % [au_bureau, not ailleurs, livree, argent == Partie.argent]]


func _test_points() -> Array:
	var t := _tuning()
	t.carriere.embaucher("prepa")
	await _images(3)
	var z := Monde.zone("tune1")
	jeu.voiture.placer(Vector3((z.porte as Vector2).x, 0, (z.porte as Vector2).y), 0.0)
	var m := PanneauxTuning.menu(t, "tune1")
	await _images(3)
	var clic := m.appuyer("Commander")
	await _images(2)
	Interface.fermer_tout()
	var commande: bool = jeu.atelier.stock.commandes("tune1").size() == 1 and str(jeu.atelier.stock.commandes("tune1")[0].items.keys()[0]).begins_with("tune:")
	var ailleurs := t.commander("exh1", "tune2")
	var ouverts := []
	for k in 2:
		var n: Node3D = null
		for i: Interactif in jeu.interactions.liste:
			if i.nom == "poste:tune1:%d" % k:
				n = i.noeud
		await _viser(n, 1.5, Garage.de_zone("tune1").global_transform.basis * Vector3(-1, 0, -0.4))
		await _appuyer("interagir")
		await _images(3)
		ouverts.append(_panneau().titre if _panneau() else "rien (%s)" % _nom_cible())
		Interface.fermer_tout()
		await _images(2)
	var p := Panneau.creer("essai")
	PanneauxTuning.fiche(t, p, p.corps())
	Interface.ouvrir(p)
	await _images(2)
	p.appuyer("Aller à Atelier Éclat")
	var repere: bool = Carte.instance.cible is String and Carte.instance.cible == "tune2"
	Interface.fermer_tout()
	return [clic and commande and "là où vous travaillez" in ailleurs and ouverts[0] == "Banc de puissance" and not "rien" in ouverts[1] and repere, "commandée depuis le menu %s ; ailleurs : « %s » ; visés : %s ; repère sur l'Atelier Éclat %s" % [commande, ailleurs, ouverts, repere]]


func _test_moteur() -> Array:
	var t := _tuning()
	t.carriere.changer_voiture({"id": "sport", "nom": "Noroît GT", "kind": "sport", "color": 0x2244aa, "model": "golfgti"})
	await _images(3)
	t.rouler(10.0)
	var origine := t.usure() == 0.0
	t._changer(ReglesTuning.nettoyer({"p": {"ecu": "ecu3", "adm": "adm2", "exh": "exh3", "boost": "trbh", "clutch": "clt1", "inter": "inter"}}))
	var rel0 := float(t.bilan().rel0)
	t.rouler(10.0)
	var u := t.usure()
	var taux := is_equal_approx(u, 10.0 * (0.4 + rel0 * 0.11))
	var baisse := t.fiabilite() < float(t.bilan().rel)
	t._risque()
	var averti := t._averti and t.panne().is_empty()
	var v := jeu.voiture
	var p := t.declarer_panne("turbo")
	await _images(3)
	var ph := v.physique
	ph.placer(0, 0, 0)
	for i in 1500:
		ph.pas({"gaz": 1.0, "volant": 0.0}, 0.02)
	var vit := ph.vitesse_kmh()
	var bridee: bool = v.degrade.get("eng", 1.0) == 0.42
	var argent := Partie.argent
	var loin := t.reparer("tune1")
	var z := Monde.zone("tune1")
	v.placer(Vector3((z.porte as Vector2).x, 0, (z.porte as Vector2).y), 0.0)
	var r := t.reparer("tune1")
	await _images(3)
	var saine: bool = v.degrade.is_empty() and t.panne().is_empty() and is_equal_approx(argent - Partie.argent, float(p.cost)) and is_equal_approx(t.usure(), u * 0.4)
	var rev := t.reviser("tune1")
	return [origine and taux and baisse and averti and bridee and vit > 60.0 and loin != "" and r == "" and saine and rev == "" and t.usure() == 0.0, "voiture d'origine : pas d'usure %s ; 10 km préparée : %.1f %% ; avertie avant la panne %s ; turbo fatigué : roule encore à %d km/h ; réparée %s, révisée %s" % [origine, u, averti, roundi(vit), Partie.euros(p.cost), rev == ""]]


func _test_sauvegarde() -> Array:
	var t := _tuning()
	var c := t.clients
	t.carriere.embaucher("prepa")
	var o := c.creer({"zone": "tune1", "tpl": "frpn", "model": "golfgti", "instantane": true})
	c.accepter(o)
	for id: String in ["tune:brk1", "tune:tyr1"]:
		jeu.atelier.stock.ajouter("tune1", id)
	c.etape(o, 0)
	c.etape(o, 1)
	t._changer(ReglesTuning.nettoyer({"p": {"ecu": "ecu1"}}))
	t.rouler(5.0)
	t.declarer_panne("patine")
	var u := t.usure()
	var n := jeu.voitures.size()
	var json: Dictionary = JSON.parse_string(JSON.stringify(t.ecrire()))
	t.lire({})
	await _images(3)
	var vide: bool = c.commandes.is_empty() and jeu.voitures.size() == n - 1 and t.panne().is_empty() and t.usure() == 0.0
	t.lire(json)
	await _images(3)
	if c.commandes.is_empty():
		return [false, "commande perdue"]
	var b: Dictionary = c.commandes[0]
	var retrouvee: bool = b.status == "wip" and int(b.step) == 2 and b.cfg.p.get("brk", b.cfg.p.get("brakes", "")) == "brk1" and Garage.de_zone("tune1").contient(c.voiture_de(b).global_position)
	var suite: bool = c.etape(b, 2).ok
	t.lire({"v": 1, "cars": {}, "ct": {}, "equip": {}})      # sauvegarde d'avant les clients
	return [vide and retrouvee and suite and is_equal_approx(u, float(json.wear[t.cle()])) and c.commandes.is_empty(), "partie neuve vide %s ; commande retrouvée à son étape, voiture au poste %s, travail repris %s ; ancienne sauvegarde acceptée" % [vide, retrouvee, suite]]
