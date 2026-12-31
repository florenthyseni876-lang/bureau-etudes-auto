extends SuiteTests
## Lot 10 — Ma voiture (scripts/ma_voiture/, js/63b) : scénario web 50-meca-depannage.js, parties 1, 2 et 4 (niveaux, coffre, usure,
## pannes en mode dégradé, réparations sur place).

func tests() -> Array:
	return [
		["Capot, jauge d'huile et appoints par les fenêtres", _test_niveaux],
		["Coffre et équipement : achats, un seul outil de chaque", _test_coffre],
		["Coffre rempli depuis la réserve du garage où l'on travaille, pas ailleurs", _test_reserve],
		["Compresseur : pneus ménagés, crevaison regonflée, roues plus vite chez soi ; sans lui, rien ne change", _test_compresseur],
		["Usure : au kilomètre, en roulant, avertissements", _test_usure],
		["Pannes : la voiture roule toujours, bridée, puis se répare sur place", _test_pannes],
		["Jamais de dépannage subi : même en ruine, elle roule, freine et prévient de loin", _test_jamais_subi],
		["Remise à neuf par soi-même : sept travaux dans la rue, sur ses chandelles", _test_soi_meme],
		["Vidange dans la rue avec les vrais gestes (E), puis interruption au volant", _test_vidange_rue],
		["Vue rapprochée (clic droit) sous sa voiture sur chandelles, dans la rue", _test_vue_rue],
		["Remise à neuf par un garage : prix annoncé, payé, tout à 100 %", _test_garage],
		["Anciennes sauvegardes : voitures presque neuves, jamais en panne ; travail en cours au chargement", _test_anciennes],
		["Chaque voiture a son état ; sauvegarde", _test_voitures],
	]


func _ma() -> MaVoiture:
	Partie.argent = 5000.0
	return MaVoiture.de(jeu)


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _test_niveaux() -> Array:
	var ma := _ma()
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(3.2, 0, -100), 0.0)
	ma.regler({"huile": 22.0, "refroid": 60.0})
	ma.ranger("conso", "huile", 2)
	ma.ranger("conso", "refroid")
	await _images(3)
	await _viser(ma._point_capot, 1.4, Vector3(0, 0, 1))
	await _appuyer("interagir")
	await _images(2)
	var ouvert := _panneau() != null and _panneau().titre == "Ma voiture"
	if not ouvert:
		return [false, "viser le capot n'ouvre pas « Ma voiture » (%s)" % (_nom_cible() + " " + jeu.mode)]
	var ferme := ma.appoint("huile")
	_panneau().appuyer("Ouvrir le capot")
	await _images(50)
	var angle := jeu.voiture.carrosserie.capot.rotation.x
	_panneau().appuyer("Contrôler les niveaux")
	for t: String in ["Tirer la jauge", "Essuyer", "Remettre et relire"]:
		await _images(2)
		_panneau().appuyer(t)
	await _images(2)
	_panneau().appuyer("Verser 1 L d’huile")
	await _images(2)
	_panneau().appuyer("Faire l’appoint · liquide de refroidissement")
	await _images(2)
	var m := ma.etat()
	var lave := ma.appoint("lave")
	Interface.fermer_tout()
	var ok: bool = not ferme.ok and angle < -0.5 and is_equal_approx(m.huile, 47.0) and is_equal_approx(m.refroid, 90.0) and ma.conso("huile") == 1 and ma.conso("refroid") == 0 and not lave.ok
	return [ok, "capot fermé : « %s » ; angle du capot %.2f ; huile 22 → %d %%, refroidissement 60 → %d %% ; sans bouteille : « %s »" % [ferme.msg, angle, m.huile, m.refroid, lave.msg]]


func _test_coffre() -> Array:
	var ma := _ma()
	var r := [ma.acheter("outil", "cables"), ma.acheter("outil", "cric"), ma.acheter("outil", "cables"), ma.acheter("conso", "huile"), ma.acheter("conso", "huile")]
	var paye := 5000.0 - Partie.argent
	Partie.argent = 5.0
	var pauvre := ma.acheter("outil", "roue")
	Partie.argent = 500.0
	var p := PanneauxMaVoiture.boutique(ma)
	await _images(2)
	p.appuyer("Acheter · " + Partie.euros(12.0))
	await _images(2)
	var triangle := ma.outil("triangle")
	Interface.fermer_tout()
	# pièces : dix au plus
	var pieces := ma.ranger("piece", "batterie", 10) and not ma.ranger("piece", "essuie")
	var ok: bool = r[0] == "" and r[1] == "" and r[2] != "" and is_equal_approx(paye, 25.0 + 80.0 + 18.0) and pauvre != "" and triangle == 1 and pieces and ma.conso("huile") == 2
	return [ok, "payé %s ; deuxième jeu de câbles : « %s » ; sans argent : « %s » ; triangle acheté à la boutique %s ; dix pièces au plus %s" % [Partie.euros(paye), r[2], pauvre, triangle == 1, pieces]]


func _test_reserve() -> Array:
	var ma := _ma()
	if jeu.mode == "volant":
		jeu.descendre()
	ma.carriere.embaucher("ventoux")
	var st := jeu.atelier.stock
	jeu.pieton.placer(Garage.de_zone("garage1").comptoir.global_position * Vector3(1, 0, 1), 0.0)
	var ailleurs := ma.lieu_stock()
	var porte: Vector2 = Monde.zone("garage2").porte
	jeu.pieton.placer(Vector3(porte.x, 0, porte.y), 0.0)
	var ici := ma.lieu_stock()
	var n := st.qte("garage2", "huile")
	var argent := Partie.argent
	PanneauxMaVoiture.coffre(ma)
	await _images(2)
	_panneau().montrer_onglet("Réserve du garage")
	var clic := _panneau().appuyer("Mettre au coffre")
	await _images(2)
	Interface.fermer_tout()
	var pris: bool = ma.nb_pieces() == 1 and st.qte("garage2", "huile") == n - 1 and Partie.argent == argent
	var refus := not ma.prendre_au_stock("garage2", "embrayage")
	ma.ranger("piece", "batterie", MaVoiture.PIECES_MAX - 1)
	var plein := not ma.prendre_au_stock("garage2", "huile") and st.qte("garage2", "huile") == n - 1
	return [ailleurs == "" and ici == "garage2" and clic and pris and refus and plein, "au Garage du Coin : rien ; chez Ventoux, où l'on travaille : huile prise %s ; pièce étrangère à l'entretien refusée %s ; coffre plein : rien ne se perd %s" % [pris, refus, plein]]


func _test_compresseur() -> Array:
	var ma := _ma()
	var a := jeu.atelier
	ma.regler({"pneus": 80.0})
	ma.ajouter_km(450.0)
	var sans := 80.0 - float(ma.etat().pneus)                 # usure du web : 1 % pour 450 km
	var refuse: bool = not ma.gonfler().ok
	var o := a.faire_venir_client(true, {"tpl": "pneus", "mdl": "p208", "rend": false})
	a.accepter(o)
	var normal := a.facteur_roues(o)
	ma.ranger("outil", "compresseur")
	PanneauxMaVoiture.menu(ma)
	var bouton: bool = _panneau().appuyer("Gonfler les pneus")
	Interface.fermer_tout()
	var avant := float(ma.etat().pneus)
	ma.ajouter_km(450.0)
	var avec := avant - float(ma.etat().pneus)
	ma.ajouter_km(500.0)                                      # 50 km encore gonflés, puis l'usure ordinaire
	var ensuite := avant - avec - float(ma.etat().pneus)
	var employe := a.facteur_roues(o)                         # chez un employeur : temps ordinaire
	ma.carriere.embaucher("patron")
	ma.carriere.c.coin = true
	var chez_moi := a.facteur_roues(o)
	var it: Interactif = jeu.interactions.liste.filter(func(x: Interactif) -> bool: return x.nom == "freins:%s:roue:0" % o.id)[0]
	it.visible.call()
	ma.declarer("crevaison")
	var regonfle: bool = ma.gonfler().ok and str(ma.etat().panne) == "" and is_equal_approx(ma.etat().pneus, MaVoiture.PNEU_REGONFLE)
	var ok: bool = is_equal_approx(sans, 1.0) and refuse and bouton and is_equal_approx(avec, 0.5) and absf(ensuite - (25.0 + 450.0) / 450.0) < 0.001 \
		and normal == 1.0 and employe == 1.0 and is_equal_approx(chez_moi, 0.6) and is_equal_approx(it.maintien, 0.48) and regonfle
	return [ok, "450 km : %.2f %% sans, %.2f %% gonflés, puis %.2f %% en 500 km ; roues : ×%.1f sans, ×%.1f chez l'employeur, ×%.1f chez soi (roue déposée en %.2f s) ; crevaison regonflée %s" % [
		sans, avec, ensuite, normal, employe, chez_moi, it.maintien, regonfle]]


func _test_usure() -> Array:
	var ma := _ma()
	var m := ma.etat()
	var avant := m.duplicate()
	ma.ajouter_km(1000.0)
	var ecart := 0.0
	for k: String in MaVoiture.USURE:
		ecart = maxf(ecart, absf(float(avant[k]) - 1000.0 * MaVoiture.USURE[k] - float(m[k])))
	# 100 m roulés pour de vrai = 2,5 km d'usure
	jeu.voiture.placer(Vector3(-60, 0, Ville.VOIE), PI * 0.5)
	jeu.monter(jeu.voiture)
	await _images(5)
	var km := float(m.km)
	var p0 := jeu.voiture.global_position
	Input.action_press("avancer")
	await _images(300)
	Input.action_release("avancer")
	var d := jeu.voiture.global_position.distance_to(p0)
	var roule := float(m.km) - km
	return [ecart < 0.001 and d > 10.0 and absf(roule - d * 0.025) < 0.1, "1 000 km : écart maxi avec les taux du web %.4f ; %.0f m roulés = %.2f km d'usure" % [ecart, d, roule]]


func _test_pannes() -> Array:
	var ma := _ma()
	var v := jeu.voiture
	var lignes: Array[String] = []
	var ok := true
	for x: Array in [["huile", "huile", 50.0], ["refroid", "surchauffe", 60.0], ["pneus", "crevaison", 40.0], ["batt", "batterie", 70.0]]:
		ma.regler({"huile": 90.0, "refroid": 90.0, "pneus": 90.0, "batt": 90.0, "plaq": 90.0})
		await _images(2)
		ma.regler({x[0]: 1.0})
		await _images(2)
		var vmax := v.physique.gmp.v_limite * 3.6
		var bon: bool = ma.etat().panne == x[1] and absf(vmax - x[2]) < 1.5 and v.degrade.get("cle") == x[1]
		match x[1]:
			"huile", "surchauffe":
				ma.capot = true
				ma.ranger("conso", x[0])
				bon = bon and ma.appoint(x[0]).ok
			"batterie":
				var argent := Partie.argent
				bon = bon and ma.coup_de_cables().ok and is_equal_approx(argent - Partie.argent, 20.0)
			"crevaison":
				var fini := func() -> void: ma.reparer("crevaison")
				var q := ProcedureGuidee.lancer(ma, "roue", fini)
				bon = bon and not q.geste(0).ok             # ni roue de secours ni cric
				ma.ranger("outil", "roue")
				ma.ranger("outil", "cric")
				bon = bon and not q.geste(1).ok and q.fautes == 1   # lever avant de desserrer
				for i in 6:
					bon = bon and q.geste(i).ok
				Interface.fermer_tout()
		await _images(2)
		bon = bon and ma.etat().panne == "" and v.degrade.is_empty() and v.physique.gmp.v_limite * 3.6 > 100.0
		ok = ok and bon
		lignes.append("%s %d km/h %s" % [x[1], roundi(vmax), "réparée" if bon else "FAUTE"])
	# plaquettes presque finies : freinage réduit, sans panne
	ma.regler({"plaq": 6.0})
	await _images(2)
	var brk: float = v.degrade.get("brk", 1.0)
	return [ok and is_equal_approx(brk, 0.75) and ma.etat().panne == "", "%s ; plaquettes à 6 %% : freinage × %.2f" % [", ".join(lignes), brk]]


## Règle du joueur : aucune panne n'immobilise la voiture, ne coûte d'argent, ne la déplace ni ne la change ; chaque panne est
## annoncée longtemps avant (au moins 100 km roulés).
func _test_jamais_subi() -> Array:
	var ma := _ma()
	var v := jeu.voiture
	var modele := v.modele_id
	var lignes: Array[String] = []
	var ok := true
	for panne: String in MaVoiture.PANNES:
		# tout est usé à la fois, et la voiture est en panne
		var ruine := {"panne": panne}
		for k: String in MaVoiture.USURE:
			ruine[k] = 0.0
		ma.regler(ruine)
		await _images(3)
		var argent := Partie.argent
		var p := v.physique
		p.placer(0, 0, 0)
		for i in 1500:
			p.pas({"gaz": 1.0, "volant": 0.0}, 0.02)
		var vit := p.vitesse_kmh()
		var x0 := p.z
		var t := 0.0
		while p.u > 0.3 and t < 20.0:
			p.pas({"gaz": -1.0, "volant": 0.0}, 0.02)
			t += 0.02
		var arret := absf(p.z - x0)
		await _images(30)
		var bon: bool = vit > 35.0 and t < 19.0 and Partie.argent == argent and v.modele_id == modele and ma.etat().panne == panne and jeu.mode in ["volant", "pieton"]
		ok = ok and bon
		lignes.append("%s %d km/h, arrêt en %d m" % [panne, roundi(vit), roundi(arret)])
	# préavis : kilomètres roulés pour de vrai entre l'avertissement et la panne
	var court := INF
	for s: Array in MaVoiture.SEUILS:
		var a := MaVoiture.AVERTIR.filter(func(x: Array) -> bool: return x[0] == s[0])
		court = minf(court, (float(a[0][1]) - float(s[2])) / float(MaVoiture.USURE[s[0]]) / (MaVoiture.KM_PAR_METRE * 1000.0)) if a.size() == 1 else 0.0
	return [ok and court >= 100.0, "%s ; préavis le plus court : %d km roulés" % [" ; ".join(lignes), roundi(court)]]


func _test_voitures() -> Array:
	var ma := _ma()
	var vieille := float(ma.etat().km)
	ma.regler({"huile": 1.0})
	ma.ranger("outil", "cric")
	await _images(2)
	var bridee := not jeu.voiture.degrade.is_empty()
	ma.carriere.changer_voiture({"id": "neuve", "nom": "Thalie", "kind": "citadine", "color": 0xffffff, "model": "clio5"})
	await _images(3)
	var saine: bool = jeu.voiture.degrade.is_empty() and float(ma.etat().km) == 0.0 and ma.outil("cric") == 1
	var json: Dictionary = JSON.parse_string(JSON.stringify(ma.ecrire()))
	ma.lire({})
	var vide := ma.outil("cric") == 0
	ma.lire(json)
	ma.carriere.changer_voiture(Concessions.VIEILLE)
	await _images(3)
	var retrouvee: bool = ma.etat().panne == "huile" and not jeu.voiture.degrade.is_empty() and ma.outil("cric") == 1
	return [vieille >= 287400.0 and bridee and saine and vide and retrouvee, "vieille Noroît %d km ; en panne d'huile bridée %s ; Thalie neuve saine %s ; relue après sauvegarde %s" % [vieille, bridee, saine, retrouvee]]


const RUINE := {"huile": 0.0, "pneus": 0.0, "plaq": 0.0, "ampoules": 0.0, "essuie": 0.0, "batt": 0.0, "refroid": 0.0, "lave": 0.0, "frein": 0.0,
	"km_huile": 30000.0}


func _ruiner(ma: MaVoiture, panne: String) -> void:
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(3.2, 0, -100), 0.0)
	ma.regler(RUINE.merged({"panne": panne}))
	jeu.atelier.xp = {"entretien": 900.0, "freinage": 900.0, "liaison": 900.0, "electricite": 900.0}


func _neuve(ma: MaVoiture) -> bool:
	var m := ma.etat()
	return str(m.panne) == "" and float(m.km_huile) == 0.0 and MaVoiture.USURE.keys().all(func(k: String) -> bool: return float(m[k]) >= 98.0)


func _lever_a_moi(o: Dictionary) -> String:
	var r := jeu.atelier.basculer_pont(o)
	for k in 400:
		if r != "" or (jeu.atelier.leve(o) and not jeu.atelier.pont_de(jeu.voiture).en_mouvement()):
			break
		await _images(1)
	return r


func _test_soi_meme() -> Array:
	var ma := _ma()
	var a := jeu.atelier
	_ruiner(ma, "crevaison")
	await _images(3)
	var voitures_avant := jeu.voitures.size()
	var sans_cric := ma.travailler("vidange")
	ma.ranger("outil", "cric")
	var lignes: Array[String] = []
	var ok := sans_cric != ""
	var argent := Partie.argent
	for quoi: String in MaVoiture.TRAVAUX:
		for id: String in MaVoiture.TRAVAUX[quoi].ids:
			ma.ranger("piece", id)
		var r := ma.travailler(quoi)
		var o := ma.travail()
		if r != "" or o.is_empty():
			return [false, "%s refusé : %s" % [quoi, r]]
		await _images(2)
		if MaVoiture.TRAVAUX[quoi].cric:
			r = await _lever_a_moi(o)
			ok = ok and r == "" and jeu.voiture.global_position.y > 0.35 and ma.terminer(o) != ""     # levée : pas terminée
		r = a.travail_auto(o)
		if a.leve(o):
			a.basculer_pont(o)
			await _images(200)
		var fin := ma.terminer(o)
		await _images(3)
		var bon: bool = r == "" and fin == "" and ma.travail().is_empty() and is_nan(jeu.voiture.hauteur_imposee) and float(ma.etat()[MaVoiture.TRAVAUX[quoi].jauge]) == 100.0
		ok = ok and bon
		if fin != "":
			return [false, "%s ne se termine pas : %s" % [quoi, fin]]
		lignes.append("%s %s" % [quoi, "neuf" if bon else "FAUTE (%s / %s)" % [r, fin]])
	ma.ouvrir_capot(true)
	for k: String in ["refroid", "lave"]:
		ma.ranger("conso", k, 4)
		while ma.appoint(k).ok:
			pass
	var propre := jeu.voitures.size() == voitures_avant and a.garages.has("route") and jeu.voiture.carrosserie.find_children("Point*_*", "Node3D", true, false).is_empty()
	return [ok and _neuve(ma) and propre and Partie.argent == argent, "sans cric : refus ; %s ; voiture neuve %s ; rien ne reste sur la voiture %s ; ni paie ni facture %s" % [", ".join(lignes), _neuve(ma), propre, Partie.argent == argent]]


func _test_vidange_rue() -> Array:
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())      # la servante a ses propres tests (outillage)
	var ma := _ma()
	var a := jeu.atelier
	_ruiner(ma, "huile")
	ma.ranger("outil", "cric")
	ma.ranger("piece", "huile")
	ma.ranger("piece", "filtre_huile")
	await _images(3)
	ma.travailler("vidange")
	var o := ma.travail()
	await _images(3)
	var g := a.gestes_de(o) as GestesVidange
	if g == null:
		return [false, "la vidange n'a pas ses gestes"]
	await _lever_a_moi(o)
	var j: Array[String] = []
	var id := str(o.id)
	var cote := Vector3(1, 0, 0)
	var ok := await _geste(ma._bac, "vidange:%s:bac_prendre" % id, 0.0, j, cote, 1.0)
	ok = ok and await _geste(g.point("sous_carter"), "vidange:%s:bac_poser" % id, 0.0, j, cote, 1.5)
	ok = ok and await _geste(g.point("vidange"), "vidange:%s:bouchon" % id, 2.0, j, cote, 1.5)
	for k in 1500:
		if float(g.e.vidange) >= 1.0:
			break
		await _images(1)
	var vide := float(g.e.vidange) >= 1.0
	# interrompue : on reprend le volant, la voiture est entière et roule
	jeu.monter(jeu.voiture)
	await _images(5)
	var c := jeu.voiture.carrosserie
	var entiere: bool = ma.travail().is_empty() and c.bouchon_vidange.visible and c.roues.all(func(r: Node3D) -> bool: return r.visible) and is_nan(jeu.voiture.hauteur_imposee)
	Input.action_press("avancer")
	await _images(120)
	Input.action_release("avancer")
	var roule := jeu.voiture.vitesse_kmh() > 5.0
	return [ok and vide and entiere and roule, "bac, bouchon et écoulement sur chandelles %s%s ; vidangée %s ; au volant : voiture entière %s, elle roule %s" % [ok, "" if j.is_empty() else " (%s)" % ", ".join(j), vide, entiere, roule]]


func _clic(pos: Vector2, bouton: MouseButton) -> void:
	for appui: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = bouton
		ev.position = pos
		ev.global_position = pos
		ev.pressed = appui
		get_viewport().push_input(ev, true)
		await _images(1)


## Vrais événements : le joueur vise le bouchon de vidange, clic droit, clic sur le bouchon, 1re ligne du menu, puis il sort.
func _test_vue_rue() -> Array:
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())      # la servante a ses propres tests (outillage)
	var ma := _ma()
	_ruiner(ma, "huile")
	ma.ranger("outil", "cric")
	await _images(3)
	ma.travailler("vidange")
	var o := ma.travail()
	await _images(3)
	var g := jeu.atelier.gestes_de(o) as GestesVidange
	jeu.atelier.fiche_entiere = true          # toutes les étapes, même à la première voiture
	var manque := MotsChandelles.dire("Il vous faut un filtre neuf : prenez-le à l'étagère.") + PanneauxAtelier.fiche(jeu.atelier)
	for it: Interactif in jeu.interactions.liste:
		if it.nom.begins_with("vidange:%s:" % o.id):
			manque += " " + jeu.interactions.raison_dite(it)
	await _lever_a_moi(o)
	var j: Array[String] = []
	var cote := Vector3(1, 0, 0)
	var pret := await _geste(ma._bac, "vidange:%s:bac_prendre" % o.id, 0.0, j, cote, 1.0) and await _geste(g.point("sous_carter"), "vidange:%s:bac_poser" % o.id, 0.0, j, cote, 1.5)
	await _viser(g.point("vidange"), 1.5, cote)
	var visee := _nom_cible()
	await _clic(Vector2(100, 100), MOUSE_BUTTON_RIGHT)
	var vue := Interface.panneau_actif() as VueAtelier
	if vue == null:
		return [false, "le clic droit n'ouvre pas la vue (visé : %s ; %s)" % [visee, ", ".join(j)]]
	await _images(40)
	var it: Interactif = null
	for x: Interactif in jeu.interactions.liste:
		if x.nom == "vidange:%s:bouchon" % o.id:
			it = x
	vue.set_process(false)
	vue._survol = vue._sous(vue._ecran(it))
	var survol := vue._survol == it
	await _clic(vue._ecran(it), MOUSE_BUTTON_LEFT)
	if vue._menu == null:
		return [false, "le clic sur le bouchon n'ouvre pas le menu (survol : %s)" % (vue._survol.nom if vue._survol else "rien")]
	await _images(2)
	await _clic((vue._menu.find_children("*", "Button", true, false)[0] as Button).get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	vue.set_process(true)
	await _images(400)
	var coule := float(g.e.vidange) > 0.0
	vue.quitter()
	await _images(3)
	var sorti := not Interface.bloque_le_jeu() and jeu.camera.mode == "pieton"
	return [pret and survol and coule and sorti and "coffre" in manque and "Lever la voiture sur chandelles" in manque and not "étagère" in manque and not " pont" in manque, "visé : %s ; survol exact %s ; l'huile coule %s ; retour à pied %s ; pièce manquante : « %s »" % [visee, survol, coule, sorti, manque]]


func _test_garage() -> Array:
	Partie.jour = 2                                      # le premier jour, sans emploi, le comptoir ne propose que l'embauche
	var ma := _ma()
	_ruiner(ma, "batterie")
	var loin := ma.confier("garage7")
	var z := Monde.zone("garage2")
	jeu.voiture.placer(Vector3((z.porte as Vector2).x + 4.0, 0, (z.porte as Vector2).y + 5.0), 0.0)
	await _images(3)
	if ma.garage_proche() != "garage2":
		return [false, "garage proche : « %s »" % ma.garage_proche()]
	var q := ma.devis_garage("garage2")
	Partie.argent = q.total - 1.0
	var pauvre := ma.confier("garage2")
	var intact: bool = str(ma.etat().panne) == "batterie" and Partie.argent == q.total - 1.0
	Partie.argent = 5000.0
	var p := PanneauxMaVoiture.menu(ma)
	await _images(2)
	var appuye := p.appuyer("Accepter · " + Partie.euros(q.total))
	await _images(3)
	var paye := 5000.0 - Partie.argent
	var rien := ma.confier("garage2")
	return [loin != "" and pauvre != "" and intact and appuye and is_equal_approx(paye, q.total) and _neuve(ma) and (q.lignes as Array).size() == 9 and rien.contains("besoin de rien"),
		"devis %s en %d lignes, %d min ; sans argent : « %s », rien n'est pris ; payé %s ; voiture neuve %s ; ensuite : « %s »" % [Partie.euros(q.total), q.lignes.size(), q.minutes, pauvre, Partie.euros(paye), _neuve(ma), rien]]


func _test_anciennes() -> Array:
	var ma := _ma()
	_ruiner(ma, "huile")
	# un travail en cours : la partie enregistrée ne le contient pas, la voiture du joueur n'est ni doublée ni perdue
	ma.travailler("batterie")
	await _images(2)
	var d: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	var absent: bool = (d.sections.atelier.ordres as Array).is_empty()
	var n := jeu.voitures.size()
	d.sections.erase("ma_voiture")        # comme une partie d'avant l'usure
	Sauvegarde.appliquer(d)
	await _images(5)
	var m := ma.etat()
	var pire := 100.0
	for k: String in MaVoiture.USURE:
		pire = minf(pire, float(m[k]))
	var saine: bool = str(m.panne) == "" and pire >= 90.0 and jeu.voiture.degrade.is_empty() and float(m.km) == 287400.0
	return [absent and saine and is_instance_valid(jeu.voiture) and jeu.voitures.size() == n and ma.travail().is_empty(), "travail en cours absent du fichier %s ; ancienne partie : pire jauge %d %%, panne « %s », %d voitures avant et %d après" % [absent, pire, m.panne, n, jeu.voitures.size()]]
