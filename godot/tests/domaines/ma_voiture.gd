extends SuiteTests
## Lot 10 — Ma voiture (scripts/ma_voiture/, js/63b) : scénario web 50-meca-depannage.js, parties 1, 2 et 4 (niveaux, coffre, usure,
## pannes en mode dégradé, réparations sur place).

func tests() -> Array:
	return [
		["Capot, jauge d'huile et appoints par les fenêtres", _test_niveaux],
		["Coffre et équipement : achats, un seul outil de chaque", _test_coffre],
		["Usure : au kilomètre, en roulant, avertissements", _test_usure],
		["Pannes : la voiture roule toujours, bridée, puis se répare sur place", _test_pannes],
		["Jamais de dépannage subi : même en ruine, elle roule, freine et prévient de loin", _test_jamais_subi],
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
	ma.carriere.changer_voiture({"id": "neuve", "nom": "Clio", "kind": "citadine", "color": 0xffffff, "model": "clio5"})
	await _images(3)
	var saine: bool = jeu.voiture.degrade.is_empty() and float(ma.etat().km) == 0.0 and ma.outil("cric") == 1
	var json: Dictionary = JSON.parse_string(JSON.stringify(ma.ecrire()))
	ma.lire({})
	var vide := ma.outil("cric") == 0
	ma.lire(json)
	ma.carriere.changer_voiture(Concessions.VIEILLE)
	await _images(3)
	var retrouvee: bool = ma.etat().panne == "huile" and not jeu.voiture.degrade.is_empty() and ma.outil("cric") == 1
	return [vieille >= 287400.0 and bridee and saine and vide and retrouvee, "vieille Golf %d km ; en panne d'huile bridée %s ; Clio neuve saine %s ; relue après sauvegarde %s" % [vieille, bridee, saine, retrouvee]]
