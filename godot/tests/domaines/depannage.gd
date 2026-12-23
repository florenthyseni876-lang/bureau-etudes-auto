extends SuiteTests
## Lot 10 — métier de dépanneur (scripts/ma_voiture/depannage.gd, js/63) : scénario web 50-meca-depannage.js, parties 5 à 12.

const RUE := Vector3(3.2, 0, -88)

func tests() -> Array:
	return [
		["Batterie à plat : dialogue, diagnostic, câbles dans le bon ordre, récompense", _test_cables],
		["Roue crevée et panne sèche : matériel du coffre, bidon consommé", _test_roue_bidon],
		["Triangle : client rassuré, pourboire ; sans lui, même récompense", _test_triangle],
		["Batterie morte : vrais gestes sur place, payés à la remise", _test_travail],
		["Durite fendue : la voiture de l'automobiliste levée sur mes chandelles", _test_durite],
		["Remorquage : refusé sans sangle, puis l'automobiliste devient client du garage", _test_remorquage],
		["Rien n'est imposé : ignorer, refuser, renoncer ou rater ne coûte rien", _test_libre],
		["L'automobiliste fidèle repasse au garage, un jour plus tard", _test_fidele],
		["Pannes au niveau du joueur, places libres au bord des rues", _test_tirages],
		["Sauvegarde : la panne en cours est retrouvée, le travail commencé ne bloque pas", _test_sauvegarde],
	]


func _dep() -> Depannage:
	var d := Depannage.de(jeu)
	d.hasard = false
	Partie.argent = 500.0
	jeu.atelier.stats.rendues = 1
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(RUE + Vector3(0, 0, -8), 0.0)
	return d


func _creer(d: Depannage, id: String, aide := true) -> void:
	d.creer({"id": id, "pos": RUE, "cap": PI})
	if aide:
		d.actif.etat = "aide"
	await _images(3)


## La voiture dépannée passe la mienne et s'éloigne en conduisant (jamais d'un bond).
func _repart(v: Voiture, x0: Vector3) -> bool:
	var avant := x0
	var bond := 0.0
	var loin := 0.0
	for i in 900:
		await _images(1)
		if not is_instance_valid(v):
			break
		bond = maxf(bond, v.global_position.distance_to(avant))
		avant = v.global_position
		loin = maxf(loin, x0.z - avant.z)
	print("départ : %.1f m, plus grand pas %.2f m" % [loin, bond])
	return loin > 25.0 and bond < 1.0


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _test_cables() -> Array:
	var d := _dep()
	await _creer(d, "batterie_plate", false)
	jeu.pieton.placer(RUE + Vector3(0, 0, 20), 0.0)
	await _images(60)
	var signe: bool = d._conducteur.pose == "salue" and d._conducteur._bras[1].rotation.x < -2.0
	await _viser(d._point, 1.6, Vector3(-1, 0, 0))
	await _appuyer("interagir")
	await _images(2)
	if _panneau() == null or not _panneau().appuyer("Je m’en occupe"):
		return [false, "le conducteur ne se laisse pas aborder (visé : %s)" % _nom_cible()]
	await _images(2)
	var trop_tot := d.reparer()
	_panneau().appuyer("Essayer de démarrer, écouter")
	await _images(2)
	var trouve := d.diagnostique()
	var sans := ""
	_panneau().appuyer("Démarrage aux câbles")
	await _images(2)
	if d.procedure == null:
		return [false, "la procédure ne s'ouvre pas"]
	sans = d.procedure.geste(0).msg            # pas de câbles
	d.ma.ranger("outil", "cables")
	jeu.voiture.placer(RUE + Vector3(0, 0, -40), 0.0)
	await _images(2)
	var loin: String = d.procedure.geste(0).msg
	jeu.voiture.placer(RUE + Vector3(0, 0, -8), 0.0)
	await _images(2)
	var q := d.procedure
	var ok: bool = q.geste(0).ok and not q.geste(4).ok
	for i in range(1, 7):
		ok = ok and q.geste(i).ok
	await _images(40)
	var cables: bool = is_instance_valid(d._cables) and d.voiture.carrosserie.capot.rotation.x < -0.5
	var v := d.voiture
	var rep := jeu.atelier.reputation
	ok = ok and q.geste(7).fini
	Interface.fermer_tout()
	var gain := Partie.argent - 500.0
	var x0 := v.global_position
	var mienne := jeu.voiture.global_position
	var part := await _repart(v, x0)
	part = part and jeu.voiture.global_position.distance_to(mienne) < 0.05    # sans toucher la mienne, garée juste devant
	var bon: bool = signe and ok and trop_tot != "" and trouve and sans != "" and "trop loin" in loin and cables and gain >= 10.0 and d.actif.is_empty() and part and jeu.atelier.reputation > rep
	return [bon, "sans diagnostic : « %s » ; sans câbles : « %s » ; à 40 m : « %s » ; câbles visibles, capot ouvert %s ; une erreur : %s gagnés ; il repart %s" % [trop_tot, sans, loin, cables, Partie.euros(gain), part]]


func _test_roue_bidon() -> Array:
	var d := _dep()
	for o: String in ["roue", "cric", "bidon"]:
		d.ma.ranger("outil", o)
	await _creer(d, "pneu")
	var plat := d.voiture.carrosserie.roues[1].position.y < d.voiture.carrosserie.roues[0].position.y - 0.04 and d._affaisse.visible
	d.examiner("tour")
	var r := d.reparer()
	var ok := r == ""
	for i in 6:
		ok = ok and d.procedure.geste(i).ok
		await _images(1)
	var roue := Partie.argent - 500.0
	ok = ok and d.actif.is_empty()
	Interface.fermer_tout()
	await _creer(d, "seche")
	d.examiner("tour")
	d.reparer()
	var vide: bool = not d.procedure.geste(0).ok
	d.ma.ranger("conso", "carb")
	for i in 4:
		ok = ok and d.procedure.geste(i).ok
	Interface.fermer_tout()
	var bidon := Partie.argent - 500.0 - roue
	return [ok and plat and vide and d.ma.conso("carb") == 0 and roue >= 35.0 and bidon >= 25.0, "pneu à plat visible %s, roue changée : %s ; bidon vide refusé %s, 5 L versés : %s" % [plat, Partie.euros(roue), vide, Partie.euros(bidon)]]


func _test_triangle() -> Array:
	var d := _dep()
	d.ma.ranger("outil", "bidon")
	var gains := []
	var reputations := []
	var vus := []
	var bouton := []
	for pose: bool in [false, true]:
		jeu.atelier.reputation = 10.0
		d.ma.ranger("conso", "carb")
		if pose:
			d.ma.ranger("outil", "triangle")
		await _creer(d, "seche")
		PanneauxDepannage.dialogue(d)
		bouton.append(_panneau().appuyer("Poser mon triangle"))
		Interface.fermer_tout()
		await _images(2)
		vus.append(d._decor.has_node("Triangle"))
		d.examiner("tour")
		d._rng.seed = 7            # même récompense de base dans les deux cas
		d.reparer()
		var avant := Partie.argent
		for i in 4:
			d.procedure.geste(i)
		Interface.fermer_tout()
		gains.append(Partie.argent - avant)
		reputations.append(jeu.atelier.reputation)
	var plus: float = gains[1] - gains[0]
	var ok: bool = bouton == [false, true] and vus == [false, true] and is_equal_approx(plus, maxf(2.0, roundf(float(gains[0]) * 0.1))) \
		and is_equal_approx(reputations[0], 11.6) and is_equal_approx(reputations[1], 12.0) and d.ma.outil("triangle") == 1
	return [ok, "sans triangle : %s, réputation 10 → %.1f ; posé (visible %s) : %s de pourboire en plus, réputation 10 → %.1f ; triangle repris dans le coffre" % [
		Partie.euros(gains[0]), reputations[0], vus[1], Partie.euros(plus), reputations[1]]]


func _test_travail() -> Array:
	var d := _dep()
	var a := jeu.atelier
	a.xp = {"electricite": 900.0}
	await _creer(d, "batterie_hs")
	d.examiner("capot")
	var r := d.reparer()
	var o := d.ordre()
	if o.is_empty():
		return [false, "pas d'ordre : " + r]
	var bloque := d.ma.travailler("vidange")
	var noir: int = a.ordres.filter(func(x: Dictionary) -> bool: return x.has("noir") and not Atelier.sur_route(x)).size()
	var sans_piece := a.travail_auto(o)
	a.inventaire.ajouter({"k": "neuve", "id": "batterie", "src": "coffre"})
	await _images(3)
	var auto := a.travail_auto(o)
	var pret := a.pret_a_rendre(o)
	var v := d.voiture
	var x0 := v.global_position
	var job := a.rendre(o)
	await _images(3)
	var gain := Partie.argent - 500.0
	var nette: bool = d.actif.is_empty() and v.carrosserie.suspendu.find_children("Detresse*", "", true, false).is_empty()
	var part := await _repart(v, x0)
	var bon: bool = bloque != "" and noir == 0 and sans_piece != "" and auto == "" and pret == "" and gain >= 55.0 and job.get("ext", "") == "dep" and nette and part and int(d.stats.aidees) == 1
	return [bon, "sans batterie : « %s » ; posée « %s » ; rendue « %s » : %s ; feux éteints, il repart %s" % [sans_piece, auto, pret, Partie.euros(gain), nette and part]]


func _test_durite() -> Array:
	var d := _dep()
	var a := jeu.atelier
	a.xp = {"moteur": 900.0, "entretien": 900.0}
	await _creer(d, "durite")
	d.examiner("capot")
	d.ma.ranger("piece", "durite")
	d.reparer()
	var o := d.ordre()
	var du_coffre: bool = a.inventaire.trouver("neuve", "durite") >= 0 and d.ma.piece("durite") == 0
	var sans := d.raison_levage()
	d.ma.ranger("outil", "cric")
	d._chandelles.equipe = true
	o.st.capot = 0
	var rien_fait := a.pret_a_rendre(o)
	var r := a.basculer_pont(o)
	await _images(200)
	var haut := d.voiture.global_position.y
	var auto := a.travail_auto(o)
	if a.leve(o):
		a.basculer_pont(o)
		await _images(200)
	var pret := a.pret_a_rendre(o)
	var job := a.rendre(o)
	await _images(3)
	var range: bool = d._chandelles.global_position.distance_to(Depannage.LOIN) < 1.0
	return [du_coffre and "pas terminée" in rien_fait and sans != "" and r == "" and haut > 0.35 and auto == "" and pret == "" and float(job.get("pay", 0.0)) >= 80.0 and range, "durite prise dans mon coffre %s ; sans cric : « %s » ; levée à %.2f m ; travail « %s » ; avant : « %s » ; %s ; chandelles rangées %s" % [du_coffre, sans, haut, auto, rien_fait, Partie.euros(job.get("pay", 0.0)), range]]


func _test_remorquage() -> Array:
	var d := _dep()
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	a.xp = {"moteur": 4000.0, "entretien": 4000.0}
	await _creer(d, "courroie")
	d.examiner("ecoute")
	var route := d.reparer()
	var sans := d.remorquer()
	d.ma.ranger("outil", "sangle")
	var nom: String = d.actif.nom
	var r := d.remorquer()
	await _images(5)
	var l := a.ordres.filter(func(o: Dictionary) -> bool: return str(o.client) == nom)
	var g: GarageAtelier = a.garages["garage1"]
	var arrive := g.dans_la_cour(jeu.voiture.global_position)
	var ecart := INF
	for v: Voiture in jeu.voitures:
		if v != jeu.voiture:
			ecart = minf(ecart, v.global_position.distance_to(jeu.voiture.global_position))
	var bon: bool = route != "" and sans != "" and r == "" and l.size() == 1 and (l[0].ordre as Array).has("courroie_dist") and d.actif.is_empty() and Partie.argent > 511.0 and arrive and ecart > 2.0
	return [bon, "sur la route : « %s » ; sans sangle : « %s » ; client au garage %s, ma voiture dans la cour %s (voisine à %.1f m)" % [route, sans, l.size() == 1, arrive, ecart]]


func _test_libre() -> Array:
	var d := _dep()
	var a := jeu.atelier
	a.reputation = 20.0
	var p0 := jeu.voiture.global_position
	# ignorée : elle disparaît d'elle-même
	await _creer(d, "pneu", false)
	var ouvert := Interface.panneau_actif() != null
	d.actif.depuis = a.t_abs() - 301.0
	d._chaque_minute()
	var ignoree := d.actif.is_empty()
	await _creer(d, "seche", false)
	d.refuser()
	await _creer(d, "batterie_hs")
	a.xp = {"electricite": 900.0}
	d.examiner("capot")
	d.reparer()
	var commence := not d.ordre().is_empty()
	await _images(2)
	d.abandonner()
	await _images(2)
	var fini: bool = d.actif.is_empty() and d.ordre().is_empty() and a.ordres.is_empty()
	var intact: bool = Partie.argent == 500.0 and a.reputation == 20.0 and jeu.voiture.global_position.distance_to(p0) < 0.2 and not jeu.voiture.verrouillee
	# appeler une dépanneuse rapporte un peu ; dix erreurs laissent encore 10 €
	await _creer(d, "pneu")
	var pire := d.prix(10)
	d.depanneuse()
	var gratif := Partie.argent - 500.0
	return [not ouvert and ignoree and commence and fini and intact and pire == 10.0 and gratif >= 6.0, "aucun panneau imposé %s ; ignorée, refusée, abandonnée en plein travail : argent, réputation et voiture intacts %s ; dix erreurs : encore %s ; dépanneuse : +%s" % [not ouvert, intact and fini, Partie.euros(pire), Partie.euros(gratif)]]


func _test_fidele() -> Array:
	var d := _dep()
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	a.arrivees_automatiques = false
	Partie.minute = 600.0
	d.fideles = [{"nom": "Mme Roux", "jour": Partie.jour}]
	d._fidele()
	var jour_meme := a.ordres.size()
	var jours := 0
	while a.ordres.is_empty() and jours < 40:
		jours += 1
		d.fideles[0].jour = Partie.jour - 1      # un matin de plus : une chance sur deux
		d._fidele()
	var bon: bool = jour_meme == 0 and a.ordres.size() == 1 and str(a.ordres[0].client) == "Mme Roux" and not a.ordres[0].has("noir") and d.fideles.is_empty()
	return [bon, "pas le jour même ; au garage après %d matin(s) : %s, client ordinaire, une seule fois" % [jours, a.ordres[0].client if not a.ordres.is_empty() else "personne"]]


func _test_tirages() -> Array:
	var d := _dep()
	jeu.atelier.xp = {}
	var vus := {}
	for i in 300:
		vus[d.tirer_panne()] = true
	var trop := vus.keys().filter(func(id: String) -> bool: return not d.possible(id))
	var pres := INF
	var bons := 0
	jeu.pieton.placer(Vector3(0, 0, 0), 0.0)
	await _images(2)
	for i in 40:
		var s := d.choisir_site()
		if s.is_empty():
			continue
		bons += 1
		pres = minf(pres, (s.pos as Vector3).length())
	var a := d.creer({"id": "pneu"})
	await _images(20)
	var stable: bool = not a.is_empty() and d.voiture.global_position.y < 0.3 and d.voiture.global_position.distance_to(Vector3(a.pos[0], 0, a.pos[1])) < 0.3
	return [trop.is_empty() and vus.size() >= 3 and bons >= 38 and pres >= 40.0 and stable, "niveau 1 : %s ; %d places libres sur 40, la plus proche à %d m ; voiture posée au sol %s ; annonce : « à %d m, %s »" % [", ".join(vus.keys()), bons, roundi(pres), stable, roundi(d.distance()), d.cap_vers()]]


func _test_sauvegarde() -> Array:
	var d := _dep()
	await _creer(d, "batterie_hs")
	jeu.atelier.xp = {"electricite": 900.0}
	d.examiner("capot")
	d.reparer()
	var json: Dictionary = JSON.parse_string(JSON.stringify(d.ecrire()))
	var atelier_json := JSON.stringify(jeu.atelier.ecrire())
	var n := jeu.voitures.size()
	d.lire(json)
	await _images(3)
	var ok: bool = d.actif.get("id", "") == "batterie_hs" and d.diagnostique() and is_instance_valid(d.voiture) and d.ordre().is_empty() and jeu.voitures.size() == n
	var repris := d.reparer() == "" and not d.ordre().is_empty()
	d.lire({})
	await _images(3)
	return [ok and repris and d.actif.is_empty() and jeu.voitures.size() == n - 1 and not atelier_json.contains("\"dep\""), "relue %s, travail repris %s, partie neuve sans panne %s, ordre absent de l'atelier %s" % [ok, repris, d.actif.is_empty(), not atelier_json.contains("\"dep\"")]]
