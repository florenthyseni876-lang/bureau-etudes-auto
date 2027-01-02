extends SuiteTests
## Enregistrement automatique (js/40 : toutes les 30 s) : jeu tué net, moments interdits, coût d'une grosse carrière.

const F := "user://test_auto.json"


func tests() -> Array:
	return [
		["Jeu tué net : la partie a au plus un intervalle de retard, et sa copie de secours se lit", _test_tue],
		["Moments où l'on n'enregistre pas : invité, nuit, menu principal, Bureau d'études libre, état provisoire", _test_moments],
		["Essai d'une voiture en concession : c'est la nôtre qui est enregistrée", _test_essai],
		["Coût : grosse carrière, garage plein, équipe au complet, registre plein", _test_cout, MESURE],
	]


func _module() -> ModuleDomaine:
	return jeu.modules.filter(func(m: ModuleDomaine) -> bool: return m.name == "ModuleEnregistrement")[0]


func _test_tue() -> Array:
	var r := {}
	var bilan := []
	r.trente_secondes = _module().get("intervalle") == 30.0
	var coupes := 0                    # tué pendant l'échange des fichiers, quelques microsecondes : un seul des deux existe, et c'est lui qu'on lit
	for essai in 3:
		var b := Partenaire.new()
		add_child(b)
		r.lance = r.get("lance", true) and await b.lancer()
		await b.dire("auto", [2.0])
		# l'argent change dix fois par seconde environ : il date l'état retrouvé
		var debut := Time.get_ticks_msec()
		var fin := debut + 5000 + 700 * essai
		var dits := {}
		var n := 1000
		while Time.get_ticks_msec() < fin:
			n += 1
			await b.dire("argent", [float(n)])
			dits[n] = Time.get_ticks_msec()
			var pause := Time.get_ticks_msec() + 80
			while Time.get_ticks_msec() < pause:
				await get_tree().process_frame
		var tue := Time.get_ticks_msec()
		b.tuer()
		while b.vivant():
			await get_tree().process_frame
		var d := Sauvegarde.lire_fichier("user://tests_second_joueur.json")
		var coupe := not FileAccess.file_exists("user://tests_second_joueur.json") or not FileAccess.file_exists("user://tests_second_joueur.json.bak")
		coupes += 1 if coupe else 0
		var secours: Variant = null if coupe else JSON.parse_string(FileAccess.get_file_as_string("user://tests_second_joueur.json.bak"))
		var argent := int(d.get("partie", {}).get("argent", 0))
		var retard := (tue - int(dits.get(argent, 0))) / 1000.0
		bilan.append(retard)
		r["retard%d" % essai] = dits.has(argent) and retard < 2.0 + 0.8
		r["secours%d" % essai] = coupe or secours is Dictionary and dits.has(int(secours.partie.argent)) and int(secours.partie.argent) < argent
		b.queue_free()
		# et cette partie se recharge
		var garde := Sauvegarde.fichier
		Sauvegarde.fichier = "user://tests_second_joueur.json"
		r["relue%d" % essai] = Sauvegarde.charger() and int(Partie.argent) == argent
		Sauvegarde.fichier = garde
	r.copies = coupes < 2
	return [r.values().all(func(x: bool) -> bool: return x), "%s · retards : %s s (intervalle 2 s dans ce test)" % [r, bilan.map(func(x: float) -> String: return "%.1f" % x)]]


## Tente un enregistrement automatique : vrai s'il a eu lieu.
func _tenter() -> bool:
	var m := _module()
	Sauvegarde.effacer()
	m.set("_t", 1000.0)
	m._process(0.0)
	Sauvegarde.terminer_ecriture()
	return FileAccess.file_exists(F)


func _test_moments() -> Array:
	var r := {}
	var garde := Sauvegarde.fichier
	Sauvegarde.fichier = F
	r.tests = not _tenter()                          # jamais tout seul pendant les tests
	jeu.reprendre_sauvegarde = true
	r.en_jeu = _tenter() and not "Partie enregistrée." in Interface.notifications_visibles()
	Partie.invite = true
	r.invite = not _tenter()
	Partie.invite = false
	Sauvegarde.retenue = true
	r.provisoire = not _tenter()
	Sauvegarde.retenue = false
	Sauvegarde.trop_recente = true
	r.trop_recente = not _tenter()
	Sauvegarde.trop_recente = false
	var car := jeu.get_meta("carriere") as Carriere
	PanneauxImmo.nuit_noire(car, func() -> void: pass, 0.1)
	r.nuit = not _tenter()
	await _images(60)
	r.matin = _tenter()
	var m := MenuPrincipal.ouvrir(jeu)
	r.menu = not _tenter()
	m.fermer()
	await _images(2)
	var p := EcranConception.ouvrir_libre(car)
	await get_tree().process_frame
	r.libre = not _tenter()
	p.fermer()
	await get_tree().process_frame
	r.apres = _tenter()
	# une sauvegarde demandée juste après : elle attend la fin de l'automatique, et c'est elle qui reste
	Partie.argent = 111.0
	Sauvegarde.enregistrer_en_fond()
	Partie.argent = 222.0
	Sauvegarde.sauvegarder()
	r.derniere = Sauvegarde.lire_fichier(F).partie.argent == 222.0 and JSON.parse_string(FileAccess.get_file_as_string(F + ".bak")).partie.argent == 111.0
	# l'état est figé au moment dit, pas quand le fil l'écrit
	Partie.argent = 333.0
	Sauvegarde.enregistrer_en_fond()
	Partie.argent = 444.0
	Sauvegarde.terminer_ecriture()
	r.fige = Sauvegarde.lire_fichier(F).partie.argent == 333.0
	# même contenu que la sauvegarde ordinaire
	var a: Dictionary = Sauvegarde.lire_fichier(F)
	Partie.argent = 333.0
	Sauvegarde.sauvegarder()
	var b: Dictionary = Sauvegarde.lire_fichier(F)
	a.erase("date")
	b.erase("date")
	r.identique = JSON.stringify(a.sections.carriere) == JSON.stringify(b.sections.carriere) and JSON.stringify(a.partie) == JSON.stringify(b.partie)
	jeu.reprendre_sauvegarde = false
	Sauvegarde.effacer()
	Sauvegarde.fichier = garde
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_essai() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	car.changer_voiture({"id": "a1", "nom": "Montbel 28", "kind": "citadine", "color": 0x2b3a5c, "model": "p208"})
	var avant := JSON.stringify(car.ecrire().car)
	var parti := car.essayer({"kind": "neuf", "id": "golf4", "model": "golf4", "prix": 1000.0, "conc": str(Concessions.CONC[0].id), "color": 0xff0000})
	var pendant := JSON.stringify(car.ecrire().car)
	var au_volant := str(car.c.car.id)
	car.rendre_essai()
	return [parti and au_volant == "essai" and pendant == avant and "a1" in avant and JSON.stringify(car.ecrire().car) == avant, "à l'essai : %s ; enregistrée : %s" % [au_volant, pendant]]


## Garage à soi, dix salariés, registre de 150 voitures, réserve pleine, trois voitures en cours, historique.
func _grosse_carriere() -> int:
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	Partie.argent = 500000.0
	car.embaucher("patron")
	Partie.jour = 200
	var z := "garage1"
	var eq := car.employes
	for i in ReglesEmployes.MAX_STAFF:
		(eq.G(z).cv as Array).append(ReglesEmployes.cv(eq.rnd, z, "mecanicien", 0.6, "cv%d" % i, 3))
		eq.embaucher(z, "cv%d" % i, 2300.0)
	for i in 160:
		Partie.jour = 100 + i / 2
		car.gestion.inscrire({"zone": z, "id": "j%d" % i, "client": "M. Lefèvre", "voiture": "Montbel 38 II 1.2 turbo 110", "plaque": "AB-123-CD", "km": 120000,
			"travaux": ["huile", "filtre_huile", "plaq_av", "disq_av"], "facture": 320.0, "pieces": 120.0, "mainOeuvre": 200.0, "note": 5, "staff": true, "resolu": true,
			"suivi": {"type": "travaux", "nom": "Révision", "ot0": 0.0, "fin": 60.0, "besoin": [], "manque": [], "inut": []}}, "e%d" % (i % 10))
	for i in 400:
		Societe.op(car.societe(z), 10.0, "Voiture rendue : Montbel 38 II", "ca")
	for q: Dictionary in Catalogues.pieces():
		a.stock.ajouter(z, q.id, 3)
	for t: String in ["vidange", "plaq_av", "batterie"]:
		a.accepter(a.faire_venir_client(true, {"tpl": t}))
	return eq.staff(z).size()


func _test_cout() -> Array:
	var equipe := _grosse_carriere()
	await _images(5)
	var garde := Sauvegarde.fichier
	Sauvegarde.fichier = F
	var ms := 1e9
	var texte := 1e9
	for i in 30:
		var t := Time.get_ticks_usec()
		var ok := Sauvegarde.enregistrer_en_fond()
		ms = minf(ms, (Time.get_ticks_usec() - t) / 1000.0) if ok else 1e9
		Sauvegarde.terminer_ecriture()
		await _images(1)
	for i in 5:
		var t := Time.get_ticks_usec()
		JSON.stringify(Sauvegarde.vers_dictionnaire(), "\t")
		texte = minf(texte, (Time.get_ticks_usec() - t) / 1000.0)
	var ko := FileAccess.get_file_as_bytes(F).size() / 1024
	Sauvegarde.effacer()
	Sauvegarde.fichier = garde
	return [ms < 4.0 and equipe == ReglesEmployes.MAX_STAFF and ko > 80, "%.2f ms dans l'image (limite 4 ms) ; %.1f ms si tout se faisait dans l'image, sans le disque ; %d salariés, fichier de %d Ko" % [ms, texte, equipe, ko]]
