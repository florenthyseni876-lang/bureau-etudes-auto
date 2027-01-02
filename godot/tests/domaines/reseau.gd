extends SuiteReseau
## Lot 15, la liaison : messages, accueil, présence, coupures, sommeil, Steam imité. Suite sœur : reseau_atelier.gd.


func tests() -> Array:
	return [
		["Seul : aucun port, aucun nœud, aucun calcul", _test_seul],
		["Messages : types, bornes, droits, textes piégés, aucun objet", _test_messages],
		["Position de l'autre lissée : intervalle, perte, téléportation", _test_suivi],
		["Adresses : IPv4, port, IPv6, nom, erreurs", _test_adresses],
		["À deux : code faux, rejoindre, voir marcher et conduire, menu, se quitter", _test_presence],
		["À deux : invité malveillant, coupure brutale, fermeture du jeu, hôte qui s'en va", _test_coupures],
		["Accueil : bavard sans bonjour, troisième joueur, essais de code en série", _test_accueil],
		["Panneau « Jouer à deux » : ouvrir, code, annuler, saisies incomplètes", _test_panneau],
		["À deux : la nuit ne passe que si les deux dorment", _test_sommeil],
		["À deux : l'invité voit l'usine de la marque de l'hôte, ou le terrain nu ; la sienne revient quand il rentre", _test_siege],
		["Steam (imité) : inviter, rejoindre, refuser, se quitter ; version inattendue de Steam", _test_steam],
	]


func _test_seul() -> Array:
	var s := _s()
	return _bilan({"arrete": not s.is_processing(), "transport": s.transport == null, "enfants": s.get_child_count() == 0,
		"presence": s.presence == null, "partie": not Partie.a_deux and s.etat == "seul", "hud": jeu.hud.lbl_ami == null})


func _lire(d: Variant, qui := "invite") -> Dictionary:
	return MessagesReseau.lire(JSON.stringify(d).to_utf8_buffer(), qui)


func _test_messages() -> Array:
	var r := {}
	var ok := MessagesReseau.lire(MessagesReseau.ecrire("pos", _pos({"intrus": [1, 2]})), "invite")
	r.bon = ok.x == 1.0 and ok.t == 1000 and ok.t is int and not ok.has("intrus")
	r.manque = _lire({"m": "pos", "x": 1.0}).is_empty()
	r.genre = MessagesReseau.lire(MessagesReseau.ecrire("pos", _pos({"x": "1"})), "invite").is_empty()
	r.borne = MessagesReseau.lire(MessagesReseau.ecrire("pos", _pos({"x": 1e9})), "invite").is_empty()
	r.infini = MessagesReseau.lire(JSON.stringify(_pos({"m": "pos", "x": 12345.5})).replace("12345.5", "1e999").to_utf8_buffer(), "invite").is_empty()
	r.entier = MessagesReseau.lire(MessagesReseau.ecrire("pos", _pos({"t": 1.5})), "invite").is_empty()
	r.droit = _lire({"m": "bienvenue", "v": 1, "nom": "X", "moi": "", "poste": ""}).is_empty() and not _lire({"m": "bienvenue", "v": 1, "nom": "X", "moi": "", "poste": ""}, "hote").is_empty()
	r.inconnu = _lire({"m": "argent", "n": 5}).is_empty() and _lire({"m": 3}).is_empty() and _lire([1]).is_empty() and _lire("a").is_empty()
	r.long = _lire({"m": "bonjour", "v": 1, "nom": "x".repeat(15), "code": "", "moi": ""}).is_empty()
	r.controle = _lire({"m": "bonjour", "v": 1, "nom": "a\u202eb", "code": "", "moi": ""}).is_empty() and _lire({"m": "bonjour", "v": 1, "nom": "a\nb", "code": "", "moi": ""}).is_empty()
	# octets quelconques : objet Godot sérialisé, UTF-8 cassé, JSON profond, énorme, vide
	var objet := var_to_bytes_with_objects(Gradient.new())
	var au_hasard := PackedByteArray([0xff, 0xfe, 0x00, 0x7b, 0x22])
	r.paie = not _lire({"m": "paie", "id": "a", "x": 12.5, "motif": "ok"}, "hote").is_empty() and [-5.0, 0.0, 1e9].all(func(x: float) -> bool: return _lire({"m": "paie", "id": "a", "x": x, "motif": ""}, "hote").is_empty())
	r.octets = [objet, au_hasard, "[".repeat(60000).to_utf8_buffer(), " ".repeat(70000).to_utf8_buffer(), PackedByteArray()].all(
		func(o: PackedByteArray) -> bool: return MessagesReseau.lire(o, "invite").is_empty())
	r.nom = MessagesReseau.nom_propre("  [b]Zoé[/b] <3 ") == "bZoéb 3" and MessagesReseau.nom_propre("***") == "Mécano" and MessagesReseau.nom_propre("Jean-François de La Tour").length() <= 14
	return _bilan(r)


func _test_suivi() -> Array:
	var r := {}
	var s := SuiviAmi.new()
	r.vide = s.a(1.0).is_empty()
	# il marche à 4 m/s ; un message toutes les 50 ms, arrivé avec 20 à 60 ms de retard ; un sur dix se perd
	var maxi := 0.0
	var recul := 0
	var avant := -INF
	var i := 0
	var en_route: Array = []
	for image in 300:
		var t := image / 60.0
		if t >= i * 0.05:
			if i % 10 != 7:
				en_route.append([t + 0.02 + 0.04 * absf(sin(i * 1.7)), _pos({"t": int(i * 50.0) + 500000, "x": i * 0.05 * 4.0})])
			i += 1
		while not en_route.is_empty() and en_route[0][0] <= t:
			s.ajouter(en_route.pop_front()[1], t)
		var e := s.a(t)
		if t > 0.5:
			var x: float = e.x
			recul += int(x < avant - 0.001)
			if avant > -INF:
				maxi = maxf(maxi, absf(x - avant - 4.0 / 60.0))
			avant = x
	r.lisse = recul == 0 and maxi < 0.03
	# plus rien n'arrive : il finit son pas puis s'arrête
	var x1: float = s.a(5.6).x
	r.arret = s.a(9.0).x == x1 and x1 - avant < 1.6
	# téléportation : pas de glissade à travers la ville
	s = SuiviAmi.new()
	s.ajouter(_pos({"t": 0, "x": 0.0}), 0.0)
	s.ajouter(_pos({"t": 50, "x": 500.0}), 0.05)
	r.saut = s.a(0.145).x == 500.0
	# messages dans le désordre
	s.ajouter(_pos({"t": 20, "x": 3.0}), 0.06)
	r.desordre = s._etats.size() == 2
	# déplacé d'un coup de quelques mètres (il descend de voiture, le jeu le replace), et le message suivant tarde : il reste où il est
	s = SuiviAmi.new()
	s.ajouter(_pos({"t": 0, "x": 0.0}), 0.0)
	s.ajouter(_pos({"t": 50, "x": 10.0}), 0.05)
	r.replace = s.a(0.145).x == 10.0 and s.a(0.4).x == 10.0
	# en voiture à 180 km/h, on prolonge bien sa route
	s = SuiviAmi.new()
	s.ajouter(_pos({"t": 0, "vo": true, "x": 0.0, "vx": 0.0}), 0.0)
	s.ajouter(_pos({"t": 50, "vo": true, "x": 2.5, "vx": 2.5}), 0.05)
	r.voiture = absf(s.a(0.27).x - 7.5) < 0.01 and absf(s.a(0.27).vx - 7.5) < 0.01
	return [r.values().all(func(b: bool) -> bool: return b), "%s · écart maximal d'une image à l'autre %.3f m" % [r, maxi]]


func _test_adresses() -> Array:
	var d := TransportENet.decouper
	return _bilan({
		"ip": d.call(" 192.168.1.20 ") == {"ip": "192.168.1.20", "port": TransportENet.PORT},
		"port": d.call("10.0.0.2:5000") == {"ip": "10.0.0.2", "port": 5000},
		"ipv6": d.call("[::1]:24871") == {"ip": "::1", "port": 24871} and d.call("fe80::1").ip == "fe80::1",
		"nom": d.call("maison.exemple.fr").ip == "maison.exemple.fr",
		"faux": ["", "10.0.0.2:abc", "10.0.0.2:70000", "[::1", "a b"].all(func(x: String) -> bool: return d.call(x).is_empty())})


func _test_presence() -> Array:
	var r := {}
	var s := _s()
	var b := Partenaire.new()
	add_child(b)
	r.lance = await b.lancer()
	var n_voitures := jeu.voitures.size()
	s.heberger("Léa")
	r.attente = s.etat == "attente" and s.code.length() == 4
	await b.dire("rejoindre", [_adresse(), "ZZZZ" if s.code != "ZZZZ" else "BBBB", "Tom"])
	var refuse := await b.attendre(func(d: Dictionary) -> bool: return d.etat == "seul")
	r.code_faux = "code" in str(refuse.get("message")) and s.etat == "attente"
	r.uni = await _a_deux(b)
	if not r.uni:
		b.queue_free()
		return _bilan(r)
	r.noms = s.ami == "Tom" and s.hote()
	# il marche : on le voit marcher jusqu'où il est. Un bond ou un recul ne compte pas si un message manquait ou si l'image a traîné (machine chargée)
	jeu.voiture.placer(jeu.voiture.position, jeu.voiture.physique.ry)
	jeu.descendre()
	jeu.pieton.placer(Vector3(-60, 0, 8), 0.0)
	await b.dire("a_pied", [-40.0, 8.0, -PI * 0.5])
	r.place = await _jusqua(func() -> bool: return not s.presence.etat.is_empty() and s.presence.silhouette.visible and s.presence.silhouette.position.distance_to(Vector3(-40, 0.1, 8)) < 0.5)
	var trace: Array[float] = []
	var genes: Array[bool] = []
	var horloge := [Time.get_ticks_msec()]
	await b.dire("marcher", [1.0])
	await _jusqua(func() -> bool:
		trace.append(s.presence.silhouette.position.x)
		var suivi := s.presence.suivi
		var manque: bool = s.presence.maintenant - suivi._decalage - SuiviAmi.RETARD > float(suivi._etats[-1].ts)
		genes.append(manque or Time.get_ticks_msec() - horloge[0] > 50)
		horloge[0] = Time.get_ticks_msec()
		return trace[-1] < -45.0)
	await b.dire("marcher", [0.0])
	# le lissage lui-même est jugé sans dépendre de la machine, à temps simulé, dans _test_suivi
	var recul := 0
	var recul_excuse := 0
	var bonds: Array[float] = []
	for i in range(1, trace.size()):
		var gene := true in genes.slice(maxi(0, i - 2), i + 1)
		var en_arriere := trace[i] > trace[i - 1] + 0.01
		recul += int(en_arriere and not gene)
		recul_excuse += int(en_arriere and gene)
		if absf(trace[i] - trace[i - 1]) >= 0.6 and not gene:
			bonds.append(snappedf(trace[i - 1] - trace[i], 0.01))
	r.marche = trace[-1] < -45.0 and recul == 0 and bonds.is_empty()
	r.texte = await _jusqua(func() -> bool: return jeu.hud.lbl_ami.text.begins_with("Tom · "))
	# lui aussi nous voit, à notre place
	var vu := await b.attendre(func(d: Dictionary) -> bool: return d.has("vu") and absf(d.vu.x + 60.0) < 0.5 and absf(d.vu.z - 8.0) < 0.5 and d.vu.silhouette)
	r.vu = not vu.is_empty()
	# il conduit : sa voiture roule chez nous, c'est la sienne (modèle, couleur), un obstacle, et on n'y monte pas
	await b.dire("conduire", [1.0])
	r.conduit = await _jusqua(func() -> bool: return s.presence.voiture != null and s.presence.etat.vo and s.presence.voiture.vitesse_kmh() > 25.0)
	r.cachee = not s.presence.silhouette.visible
	var v := s.presence.voiture
	r.sienne = v.modele_id == jeu.voiture.modele_id and v in jeu.voitures and jeu.voitures.size() == n_voitures + 1 and v.verrouillee and not v.commande_externe.is_empty()
	# sa voiture préparée se voit chez nous, puis redevient d'origine
	var prepare := func() -> bool: return s.presence.voiture != null and s.presence.voiture.carrosserie.find_child("Personnalisation", true, false) != null
	r.origine = not prepare.call()
	await b.dire("agir", ["style", "", ""])
	r.preparee = await _jusqua(prepare)
	await b.dire("agir", ["style", "", "origine"])
	r.origine_encore = await _jusqua(func() -> bool: return not prepare.call())
	# réglages piégés : rien ne casse, rien d'inconnu ne passe
	var piege := ReglesTuning.nettoyer({"p": {"ecu": [1], "spoiler": "sp3", "x": "ecu1"}, "paint": {"f": "mat", "c": [], "c2": "rouge"}, "wheels": {"m": "grille", "i": {}, "c": INF}, "neon": "a", "h": [], "stiff": null})
	r.piege = piege.p == {"spoiler": "sp3"} and piege.paint.c == 0 and piege.wheels.i == 12
	v = s.presence.voiture
	await b.dire("conduire", [-1.0])
	r.arretee = await _jusqua(func() -> bool: return v.vitesse_kmh() < 12.0)
	await b.dire("conduire", [0.0])
	# messages courts, dans les deux sens ; pas deux coup sur coup
	r.mot = await b.dire("ecrire_mot", ["  Salut   Léa ! "]) and not await b.dire("ecrire_mot", ["encore"])
	r.mot_recu = await _jusqua(func() -> bool: return "Tom : Salut Léa !" in Interface.notifications_visibles())
	var ecran := PanneauxReseau.ecrire(s)
	await _images(2)
	r.phrase = ecran.appuyer("Merci !") and not s.dire("vite")
	r.phrase_recue = not (await b.attendre(func(d: Dictionary) -> bool: return "Léa : Merci !" in d.notes)).is_empty()
	# le menu n'arrête que ses propres commandes : le monde et la liaison continuent
	jeu.menu.ouvrir()
	r.menu = not get_tree().paused and Interface.bloque_le_jeu()
	jeu.menu.fermer()
	r.menu_ferme = not Interface.bloque_le_jeu()
	# une fenêtre qui met le jeu en pause (Bureau d'études) : pas à deux, mais dès que l'autre s'en va
	var fenetre := Panneau.creer("Essai")
	fenetre.pause_jeu = true
	Interface.ouvrir(fenetre)
	r.fenetre = not get_tree().paused
	Partie.temps_fige = false                  # les essais figent l'heure : ici on regarde qu'une fenêtre ne l'arrête pas
	var minute := Partie.minute
	await _images(60)
	r.heure_continue = Partie.minute > minute + 0.5
	# l'invité s'en va proprement : chacun retrouve son jeu, l'hôte garde sa partie ouverte
	await b.dire("quitter_a_deux")
	r.parti = await _jusqua(func() -> bool: return s.etat == "attente") and "Tom a quitté" in s.message and not Partie.a_deux
	r.pause_reprise = get_tree().paused
	fenetre.fermer()
	r.pause_finie = not get_tree().paused
	await _images(3)
	r.nettoye = s.presence == null and jeu.voitures.size() == n_voitures and not jeu.has_node("PresenceAmi")
	r.seul = not (await b.attendre(func(d: Dictionary) -> bool: return d.etat == "seul" and not d.a_deux and not d.has("vu"))).is_empty()
	# il revient dans la même partie
	await b.dire("rejoindre", [_adresse(), s.code.to_lower(), "Léa"])
	r.revient = await _jusqua(func() -> bool: return s.a_deux()) and s.ami == "Léa (2)"
	b.queue_free()
	return [_bilan(r)[0], "%s · en marchant : %d recul(s) (et %d machine chargée), à-coups %s, %d image(s) gênée(s) sur %d" % [r, recul, recul_excuse, bonds, genes.count(true), genes.size()]]


func _test_coupures() -> Array:
	var r := {}
	var s := _s()
	var b := Partenaire.new()
	add_child(b)
	r.lance = await b.lancer()
	r.uni = await _a_deux(b)
	var argent := Partie.argent
	# quelques messages absurdes : ignorés, on joue toujours
	for t: String in ['{"m":"pos","x":1e999}', '{"m":"refus","raison":"code"}', '{"m":"argent","n":1000000}', "\\x00\\xff", '{"m":"bonjour","v":1,"nom":"X","code":""}']:
		await b.dire("brut", [t, 2])
	await _images(60)
	r.absurdes = s.a_deux() and Partie.argent == argent
	# un flot : la liaison est coupée, le jeu tient
	await b.dire("brut", ['{"m":"pos"}', 3000])
	r.flot = await _jusqua(func() -> bool: return s.etat == "attente") and "incompréhensibles" in s.message
	await b.attendre(func(d: Dictionary) -> bool: return d.etat == "seul")
	# fermeture du jeu par l'invité : l'hôte le sait tout de suite
	r.uni2 = await _a_deux(b)
	var t0 := Time.get_ticks_msec()
	await b.dire("quitter_jeu")
	r.fermeture = await _jusqua(func() -> bool: return s.etat == "attente") and "a quitté" in s.message
	var depart := (Time.get_ticks_msec() - t0) / 1000.0
	r.fermeture = r.fermeture and depart < 3.0
	r.programme_ferme = await _jusqua(func() -> bool: return not b.vivant(), 30.0)
	b.queue_free()
	# coupure brutale (plantage, câble arraché) : constatée en moins de 15 s
	b = Partenaire.new()
	add_child(b)
	r.relance = await b.lancer()
	r.uni3 = await _a_deux(b)
	t0 = Time.get_ticks_msec()
	b.tuer()
	r.brutale = await _jusqua(func() -> bool: return s.etat == "attente", 20.0)
	var duree := (Time.get_ticks_msec() - t0) / 1000.0
	r.message = "Connexion perdue" in s.message
	b.queue_free()
	# l'hôte s'en va : son port est rendu
	var port := (s.transport as TransportENet).port
	s.quitter()
	r.ferme = s.etat == "seul" and s.transport == null and not s.is_processing() and not Partie.a_deux
	var essai := ENetConnection.new()
	r.port_rendu = essai.create_host_bound("*", port, 1) == OK
	essai.destroy()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · départ vu en %.1f s, coupure brutale en %.1f s" % [r, depart, duree]]


func _test_accueil() -> Array:
	var r := {}
	var s := _s()
	s.heberger("Léa")
	var port := (s.transport as TransportENet).port
	var bon := {"v": MessagesReseau.VERSION, "nom": "Tom", "code": s.code, "moi": "tom"}
	var refus := func(c: Client) -> String:
		var ok := await _jusqua(func() -> bool: return c.fini(), 10.0)
		var m := str(c.recus[0].get("raison", c.recus[0].get("m"))) if not c.recus.is_empty() else "rien"
		c.fermer()
		return m if ok else "toujours là"
	r.muet = await refus.call(Client.new(port, {})) == "rien"
	var vieux := bon.duplicate()
	vieux.v = 0
	r.version = await refus.call(Client.new(port, vieux)) == "version"
	r.version_dite = Interface.notifications_visibles().any(func(t: String) -> bool: return "Tom n'a pas pu vous rejoindre : sa version du jeu est plus ancienne" in t and "à lui de mettre son jeu à jour" in t and VersionJeu.numero() in t and "trop ancienne pour le dire" in t)
	r.qui_met_a_jour = "Le vôtre est plus ancien" in s._a_mettre_a_jour(MessagesReseau.VERSION + 1) and "Celui de l'autre joueur est plus ancien" in s._a_mettre_a_jour(MessagesReseau.VERSION - 1) \
		and "la dernière version" in s._a_mettre_a_jour(0)      # un jeu d'avant la version 13 ne dit pas la sienne en refusant
	var tom := Client.new(port, bon)
	r.accepte = await _jusqua(func() -> bool:
		tom.t.avancer()
		return s.a_deux() and not tom.recus.is_empty()) and tom.recus[0].m == "bienvenue"
	r.complet = await refus.call(Client.new(port, bon)) == "complet" and s.a_deux()
	tom.fermer()
	r.parti = await _jusqua(func() -> bool: return s.etat == "attente")
	var faux := bon.duplicate()
	faux.code = "AAAA"                          # le A n'existe pas dans nos codes
	var reponses := []
	for i in PartieADeux.CODES_FAUX:
		reponses.append(await refus.call(Client.new(port, faux)))
	r.faux = reponses.all(func(m: String) -> bool: return m == "code")
	r.patience = await refus.call(Client.new(port, bon)) == "patience"
	s.quitter()
	return [r.values().all(func(x: bool) -> bool: return x), "%s %s" % [r, reponses]]


func _test_panneau() -> Array:
	var r := {}
	var s := _s()
	jeu.menu.ouvrir()
	var p := PanneauxReseau.ouvrir(s)
	await _images(2)
	r.seul = p.boutons().any(func(b: Button) -> bool: return b.text == "Ouvrir ma partie")
	p.appuyer("Rejoindre")                      # rien de saisi
	r.incomplet = s.etat == "seul"
	p.appuyer("Ouvrir ma partie")
	await _images(2)
	r.ouverte = s.etat == "attente" and p.appuyer("Fermer la partie") and s.etat == "seul"
	await _images(2)
	s.rejoindre("127.0.0.1:9", "BBBB", "Tom")   # personne à cette adresse
	r.appel = s.etat == "appel"
	await _images(2)
	r.annule = p.appuyer("Annuler") and s.etat == "seul" and s.transport == null
	p.fermer()
	jeu.menu.fermer()
	return _bilan(r)


func _test_sommeil() -> Array:
	var r := {}
	var b := Partenaire.new()
	r.uni = await _debut(b)
	var car := jeu.get_meta("carriere") as Carriere
	var s := _s()
	Partie.minute = 15.0 * 60
	await _vu(b, func(x: Dictionary) -> bool: return x.minute == 900.0)
	r.trop_tot = await b.dire("dormir") == false
	Partie.minute = 22.0 * 60
	await _vu(b, func(x: Dictionary) -> bool: return x.minute == 1320.0)
	# l'hôte seul au lit : la nuit ne passe pas ; il se relève s'il attend trop
	var coucher := func() -> void: PanneauxImmo.coucher(car, func() -> void: car.immo.dormir("appart"))
	coucher.call()
	await _images(60)
	r.seul = Partie.jour == 1 and s.sommeil.moi
	s.sommeil.avancer(SommeilADeux.PATIENCE + 1.0)
	r.releve = not s.sommeil.moi
	# chacun a une affaire à une étoile avec la police : la nuit passée à deux ferme les deux
	var police := jeu.get_node("Police") as Police
	police.auto = false
	police.lancer_affaire(police.nouvelle(Vector2(100.0, 3.2), PI * 0.5, "patrouille"), {"type": "feu"}, "temoin")
	r.affaires = police.affaire != null and await b.dire("ouvrir_affaire") == true
	# l'invité d'abord, l'hôte ensuite : le jour suivant, une seule fois, pour les deux
	var jours := []
	var note := func(j: int) -> void: jours.append(j)
	Partie.nouveau_jour.connect(note)
	r.il_dort = await b.dire("dormir") == true
	await _jusqua(func() -> bool: return s.sommeil.ami, 8.0)
	r.pas_encore = Partie.jour == 1
	coucher.call()
	r.matin = Partie.jour == 2 and Partie.minute < 720.0 and jours == [2]
	Partie.nouveau_jour.disconnect(note)
	r.chez_lui = not (await _vu(b, func(x: Dictionary) -> bool: return x.jour == 2 and x.minute == Partie.minute)).is_empty()
	r.oubliees = police.affaire == null and await b.dire("affaire_ouverte") == false
	r.reveilles = not s.sommeil.moi and not s.sommeil.ami
	# seul, on dort comme avant
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not s.a_deux())
	Partie.minute = 22.0 * 60
	coucher.call()
	r.seul_apres = Partie.jour == 3
	b.queue_free()
	return _bilan(r)


## Ce que l'on attend de GodotSteam, sans réseau : `Relais` relie les faux Steam de deux joueurs. Les rappels n'arrivent que
## pendant run_callbacks, comme avec le vrai.
class Relais extends RefCounted:
	var steams := {}
	var membres: Array[int] = []
	var salon := 0

	func dire_a_tous(signal_: String, arguments: Array, sauf := 0) -> void:
		for id in membres:
			if id != sauf:
				steams[id].rappels.append([signal_] + arguments)


class FauxSteam extends RefCounted:
	signal lobby_created(connect_: int, lobby_id: int)
	signal lobby_joined(lobby_id: int, permissions: int, locked: bool, response: int)
	signal lobby_chat_update(lobby_id: int, changed_id: int, making_change_id: int, chat_state: int)
	signal join_requested(lobby_id: int, steam_id: int)
	signal network_messages_session_request(remote_steam_id: int)
	signal network_messages_session_failed(reason: int, remote_steam_id: int, connection_state: int, debug_message: String)
	var moi := 0
	var relais: WeakRef
	var rappels: Array = []
	var boite: Array = []
	var sessions := {}
	var invitations := 0
	var connecte := true

	func _init(id: int, r: Relais) -> void:
		moi = id
		relais = weakref(r)
		r.steams[id] = self

	func createLobby(_type: int, _max: int) -> void:
		var r: Relais = relais.get_ref()
		if not connecte:
			rappels.append(["lobby_created", 3, 0])
			return
		r.salon = 109775240000000001
		r.membres = [moi]
		rappels.append(["lobby_created", 1, r.salon])
		rappels.append(["lobby_joined", r.salon, 0, false, 1])      # le vrai prévient aussi celui qui a créé le salon

	func joinLobby(salon: int) -> void:
		var r: Relais = relais.get_ref()
		if salon != r.salon or r.membres.size() >= 2 or r.membres.is_empty():
			rappels.append(["lobby_joined", salon, 0, false, 4])
			return
		r.membres.append(moi)
		rappels.append(["lobby_joined", salon, 0, false, 1])
		r.dire_a_tous("lobby_chat_update", [salon, moi, moi, 1], moi)

	func leaveLobby(salon: int, etat := 2) -> void:
		var r: Relais = relais.get_ref()
		r.membres.erase(moi)
		r.dire_a_tous("lobby_chat_update", [salon, moi, moi, etat])

	func getLobbyOwner(_salon: int) -> int:
		return relais.get_ref().membres[0]

	func activateGameOverlayInviteDialog(_salon: int) -> void:
		invitations += 1

	func sendMessageToUser(qui: int, octets: PackedByteArray, _drapeaux: int, _canal: int) -> int:
		sessions[qui] = true
		var autre: FauxSteam = relais.get_ref().steams[qui]
		if not autre.sessions.has(moi):
			autre.rappels.append(["network_messages_session_request", moi])
		autre.boite.append({"payload": octets, "identity": moi})
		return 1

	func receiveMessagesOnChannel(_canal: int, maximum: int) -> Array:
		var l := boite.filter(func(m: Dictionary) -> bool: return sessions.has(m.identity)).slice(0, maximum)
		boite = boite.filter(func(m: Dictionary) -> bool: return not m in l)
		return l

	func acceptSessionWithUser(qui: int) -> bool:
		sessions[qui] = true
		return true

	func closeSessionWithUser(qui: int) -> bool:
		return sessions.erase(qui)

	func run_callbacks() -> void:
		var l := rappels
		rappels = []
		for x: Array in l:
			callv("emit_signal", x)


class VieuxSteam extends RefCounted:
	signal lobby_created(lobby_id: int)
	func createLobby(_type: int) -> void:
		pass


func _test_steam() -> Array:
	var r := {}
	var s := _s()
	r.sans_steam = not TransportSteam.disponible() and Transport.choisir(TransportSteam.PREFIXE) is TransportENet
	# une version de GodotSteam aux fonctions différentes : signalée, jamais utilisée
	TransportSteam.impose = VieuxSteam.new()
	var ecarts := TransportSteam.manques(TransportSteam.impose)
	r.version_inattendue = not TransportSteam.disponible() and "createLobby : 1 argument(s) attendus, 2 donnés" in ecarts and "fonction joinLobby absente" in ecarts and "signal lobby_created : 1 argument(s), 2 attendus" in ecarts
	r.lancement = TransportSteam.invitation_au_lancement(["jeu", "+connect_lobby", "42"]) == "steam:42" and TransportSteam.invitation_au_lancement(["jeu", "+connect_lobby"]) == "" and TransportSteam.invitation_au_lancement(["+connect_lobby", "a;b"]) == ""
	var relais := Relais.new()
	var lea := FauxSteam.new(76561190000000001, relais)
	var tom := FauxSteam.new(76561190000000002, relais)
	var intrus := FauxSteam.new(76561190000000003, relais)
	TransportSteam.impose = lea
	r.disponible = TransportSteam.disponible()
	# Steam déconnecté : une raison, et rien ne reste ouvert
	lea.connecte = false
	s.heberger("Léa", true)
	r.deconnecte = await _jusqua(func() -> bool: return s.etat == "seul", 5.0) and "connecté" in s.message
	lea.connecte = true
	# l'hôte ouvre et invite, par la vraie fenêtre
	var p := PanneauxReseau.ouvrir(s)
	await _images(2)
	r.bouton = p.appuyer("Inviter un ami")
	r.ouverte = await _jusqua(func() -> bool: return s.etat == "attente", 5.0) and s.transport is TransportSteam and s.code == ""
	await _images(2)
	r.invite = p.appuyer("Inviter un ami") and lea.invitations == 1
	p.fermer()
	# l'ami rejoint : bonjour sans code, bienvenue, positions
	var t := TransportSteam.new(tom)
	var recus: Array[Dictionary] = []
	var fil := {"hote": 0, "parti": 0, "echec": ""}
	t.arrive.connect(func(qui: int) -> void:
		fil.hote = qui
		t.envoyer(qui, MessagesReseau.ecrire("bonjour", {"v": MessagesReseau.VERSION, "nom": "Tom", "code": "", "moi": "tom"}), true))
	t.recu.connect(func(_qui: int, o: PackedByteArray) -> void: recus.append(MessagesReseau.lire(o, "hote")))
	t.parti.connect(func(_qui: int, voulu: bool) -> void: fil.parti = 1 if voulu else 2)
	var tour := func(condition: Callable) -> bool: return await _jusqua(func() -> bool:
		t.avancer()
		return condition.call(), 5.0)
	t.rejoindre("steam:%d" % relais.salon)
	r.unis = await tour.call(func() -> bool: return s.a_deux() and not recus.is_empty()) and s.ami == "Tom" and recus[0].m == "bienvenue" and fil.hote == lea.moi
	t.envoyer(lea.moi, MessagesReseau.ecrire("pos", _pos({"x": 12.0})), false)
	r.positions = await tour.call(func() -> bool: return not s.presence.etat.is_empty() and s.presence.etat.x == 12.0 and recus.any(func(m: Dictionary) -> bool: return m.get("m") == "pos"))
	# quelqu'un hors du salon écrit : jamais écouté ; un troisième ne peut pas entrer
	intrus.sendMessageToUser(lea.moi, MessagesReseau.ecrire("bonjour", {"v": MessagesReseau.VERSION, "nom": "X", "code": "", "moi": ""}), 8, 0)
	await _images(20)
	r.intrus = s.a_deux() and not lea.sessions.has(intrus.moi)
	var t3 := TransportSteam.new(intrus)
	t3.echec.connect(func(raison: String) -> void: fil.echec = raison)
	t3.rejoindre("steam:%d" % relais.salon)
	t3.avancer()
	r.complet = "deux joueurs" in fil.echec
	t3.rejoindre("steam:abc")
	r.illisible = fil.echec == "Invitation illisible."
	# départ voulu, puis retour et coupure
	t.fermer()
	r.parti = await _jusqua(func() -> bool: return s.etat == "attente", 5.0) and "a quitté" in s.message
	t.rejoindre("steam:%d" % relais.salon)
	r.revenu = await tour.call(func() -> bool: return s.a_deux())
	tom.leaveLobby(relais.salon, 4)
	r.coupe = await _jusqua(func() -> bool: return s.etat == "attente", 5.0) and "Connexion perdue" in s.message
	t.fermer()
	# l'hôte s'en va : l'autre l'apprend, plus rien n'est branché
	t.rejoindre("steam:%d" % relais.salon)
	await tour.call(func() -> bool: return s.a_deux())
	s.quitter()
	r.hote_parti = await tour.call(func() -> bool: return fil.parti == 1)
	t.fermer()
	r.debranche = lea.lobby_created.get_connections().is_empty() and tom.lobby_joined.get_connections().is_empty() and s.transport == null and lea.sessions.is_empty()
	# invitation illisible depuis Steam : une phrase, pas de blocage
	s.rejoindre("steam:42", "", "Léa")
	r.fermee = await _jusqua(func() -> bool: return s.etat == "seul", 5.0) and "plus ouverte" in s.message
	for x: Transport in [t, t3]:
		for sig: Signal in [x.arrive, x.recu, x.parti, x.echec]:
			for c in sig.get_connections():
				sig.disconnect(c.callable)
	TransportSteam.impose = null
	return [r.values().all(func(x: bool) -> bool: return x), "%s · écarts vus : %s" % [r, ecarts.size()]]


func _test_siege() -> Array:
	var r := {}
	var b := Partenaire.new()
	add_child(b)
	var car := jeu.get_meta("carriere") as Carriere
	var chez_lui := func(nom: String) -> Dictionary:
		var d := {}
		var patience := Partenaire.patience(8.0)
		while patience.call():
			d = await b.dire("siege")
			if d.vue == nom:
				break
		return d
	r.lance = await b.lancer()
	# l'invité a sa marque : en visite chez un hôte qui n'en a pas, le terrain est nu
	r.la_sienne = (await b.dire("siege", ["Ateliers Tom"])).vue == "Ateliers Tom"
	r.unis = await _a_deux(b)
	var d: Dictionary = await chez_lui.call("")
	r.nu = d.vue == "" and d.chantier and "à vendre" in d.nom and car.immo.usine == null
	# l'hôte réserve le terrain : l'invité voit son chantier, puis l'étape suivante
	car.c.emp = "ing"
	Partie.argent = 20000.0
	r.reserve = TerrainReserve.reserver(car, "Automobiles Vallon")
	var chantier_vu := func(etape: int) -> bool:
		var patience := Partenaire.patience(8.0)
		while patience.call():
			var vu: Dictionary = await b.dire("siege")
			if vu.etape == etape and vu.nom == "Terrain réservé : Automobiles Vallon":
				return true
		return false
	r.chantier_vu = await chantier_vu.call(1)
	Partie.gagner(10000.0)
	r.fondations_vues = await chantier_vu.call(2)
	# l'hôte fonde la sienne pendant la visite
	Partie.argent = 90000.0
	jeu.atelier.reputation = 85.0
	car.c.grade = 1
	r.fondee = car.fonder_marque("Automobiles Vallon")
	d = await chez_lui.call("Automobiles Vallon")
	r.vue = d.vue == "Automobiles Vallon" and not d.chantier and d.nom == "Siège d'Automobiles Vallon"
	await b.dire("quitter_a_deux")
	d = await b.dire("siege")
	r.revenue = d.vue == "Ateliers Tom" and "Ateliers Tom" in d.nom
	# déjà fondée avant qu'il revienne : annoncée à l'arrivée ; faillite : elle disparaît chez lui aussi
	await _jusqua(func() -> bool: return not _s().a_deux())
	r.encore = await _a_deux(b)
	r.arrivee = (await chez_lui.call("Automobiles Vallon")).vue == "Automobiles Vallon"
	car.c.foundedIn.id = "usine2"              # siège dans une usine achetée : sa façade porte le nom, le terrain est nu
	d = await chez_lui.call("")
	r.facade = d.facade and d.chantier
	car.clore_marque()
	await _jusqua(func() -> bool: return false, 1.0)
	r.faillite = not (await b.dire("siege")).facade
	b.queue_free()
	return _bilan(r)
