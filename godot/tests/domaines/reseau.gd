extends SuiteTests
## Tests du lot 15 (jouer à deux). Les messages et le lissage se testent seuls ; le reste avec un vrai deuxième jeu, dans un
## moteur à part (Partenaire), relié par le réseau local.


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
	]


func _bilan(r: Dictionary) -> Array:
	return [r.values().all(func(b: Variant) -> bool: return b == true), str(r)]


func _s() -> PartieADeux:
	return jeu.get_node("PartieADeux") as PartieADeux


## Attend en temps réel (le réseau ne suit pas les images accélérées des tests).
func _jusqua(condition: Callable, secondes := 20.0) -> bool:
	var fin := Time.get_ticks_msec() + int(secondes * 1000.0)
	while Time.get_ticks_msec() < fin:
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _test_seul() -> Array:
	var s := _s()
	return _bilan({"arrete": not s.is_processing(), "transport": s.transport == null, "enfants": s.get_child_count() == 0,
		"presence": s.presence == null, "partie": not Partie.a_deux and s.etat == "seul", "hud": jeu.hud.lbl_ami == null})


func _pos(champs: Dictionary = {}) -> Dictionary:
	var p := {"t": 1000, "vo": false, "x": 1.0, "y": 0.0, "z": 2.0, "c": 0.0, "vx": 5.0, "vz": 5.0, "vc": 0.0, "vu": 0.0, "vb": 0.0, "vg": 0.0, "vr": 0.0, "vh": -1.0, "kl": false}
	p.merge(champs, true)
	return p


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
	r.droit = _lire({"m": "bienvenue", "v": 1, "nom": "X"}).is_empty() and not _lire({"m": "bienvenue", "v": 1, "nom": "X"}, "hote").is_empty()
	r.inconnu = _lire({"m": "argent", "n": 5}).is_empty() and _lire({"m": 3}).is_empty() and _lire([1]).is_empty() and _lire("a").is_empty()
	r.long = _lire({"m": "bonjour", "v": 1, "nom": "x".repeat(15), "code": ""}).is_empty()
	r.controle = _lire({"m": "bonjour", "v": 1, "nom": "a\u202eb", "code": ""}).is_empty() and _lire({"m": "bonjour", "v": 1, "nom": "a\nb", "code": ""}).is_empty()
	# octets quelconques : objet Godot sérialisé, UTF-8 cassé, JSON profond, énorme, vide
	var objet := var_to_bytes_with_objects(Gradient.new())
	var au_hasard := PackedByteArray([0xff, 0xfe, 0x00, 0x7b, 0x22])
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
	return [r.values().all(func(b: bool) -> bool: return b), "%s · écart maximal d'une image à l'autre %.3f m" % [r, maxi]]


func _test_adresses() -> Array:
	var d := TransportENet.decouper
	return _bilan({
		"ip": d.call(" 192.168.1.20 ") == {"ip": "192.168.1.20", "port": TransportENet.PORT},
		"port": d.call("10.0.0.2:5000") == {"ip": "10.0.0.2", "port": 5000},
		"ipv6": d.call("[::1]:24871") == {"ip": "::1", "port": 24871} and d.call("fe80::1").ip == "fe80::1",
		"nom": d.call("maison.exemple.fr").ip == "maison.exemple.fr",
		"faux": ["", "10.0.0.2:abc", "10.0.0.2:70000", "[::1", "a b"].all(func(x: String) -> bool: return d.call(x).is_empty())})


## Le jeu testé ouvre sa partie, un deuxième moteur la rejoint.
func _a_deux(b: Partenaire) -> bool:
	_s().heberger("Léa")
	await b.dire("rejoindre", [_adresse(), _s().code, "Tom"])
	return await _jusqua(func() -> bool: return _s().a_deux()) and not (await b.attendre(func(d: Dictionary) -> bool: return d.etat == "a_deux")).is_empty()


func _adresse() -> String:
	return "127.0.0.1:%d" % (_s().transport as TransportENet).port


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
	r.noms = s.ami == "Tom" and s.hote()
	# il marche : on le voit marcher, sans à-coups, jusqu'où il est
	jeu.voiture.placer(jeu.voiture.position, jeu.voiture.physique.ry)
	jeu.descendre()
	jeu.pieton.placer(Vector3(-60, 0, 8), 0.0)
	await b.dire("a_pied", [-40.0, 8.0, -PI * 0.5])
	r.place = await _jusqua(func() -> bool: return not s.presence.etat.is_empty() and s.presence.silhouette.visible and s.presence.silhouette.position.distance_to(Vector3(-40, 0.1, 8)) < 0.5)
	var trace: Array[float] = []
	await b.dire("marcher", [1.0])
	await _jusqua(func() -> bool:
		trace.append(s.presence.silhouette.position.x)
		return trace[-1] < -45.0)
	await b.dire("marcher", [0.0])
	var recul := 0
	var bond := 0.0
	for i in range(1, trace.size()):
		recul += int(trace[i] > trace[i - 1] + 0.01)
		bond = maxf(bond, absf(trace[i] - trace[i - 1]))
	r.marche = trace[-1] < -45.0 and recul == 0 and bond < 0.6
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
	return _bilan(r)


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
	r.fermeture = await _jusqua(func() -> bool: return s.etat == "attente") and "a quitté" in s.message and Time.get_ticks_msec() - t0 < 3000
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
	return [r.values().all(func(x: bool) -> bool: return x), "%s · coupure brutale vue en %.1f s" % [r, duree]]


## Faux client, sans jeu : seulement un transport.
class Client extends RefCounted:
	var t := TransportENet.new()
	var recus: Array[Dictionary] = []
	var parti := false
	var bonjour := {}

	func _init(port: int, p_bonjour: Dictionary) -> void:
		bonjour = p_bonjour
		t.arrive.connect(func(qui: int) -> void:
			if not bonjour.is_empty():
				t.envoyer(qui, MessagesReseau.ecrire("bonjour", bonjour), true))
		t.recu.connect(func(_qui: int, o: PackedByteArray) -> void: recus.append(MessagesReseau.lire(o, "hote")))
		t.parti.connect(func(_qui: int, _voulu: bool) -> void: parti = true)
		t.rejoindre("127.0.0.1:%d" % port)

	func fini() -> bool:
		t.avancer()
		return parti

	func fermer() -> void:
		t.fermer()
		for s: Signal in [t.arrive, t.recu, t.parti]:
			for c in s.get_connections():
				s.disconnect(c.callable)


func _test_accueil() -> Array:
	var r := {}
	var s := _s()
	s.heberger("Léa")
	var port := (s.transport as TransportENet).port
	var bon := {"v": MessagesReseau.VERSION, "nom": "Tom", "code": s.code}
	var refus := func(c: Client) -> String:
		var ok := await _jusqua(func() -> bool: return c.fini(), 10.0)
		var m := str(c.recus[0].get("raison", c.recus[0].get("m"))) if not c.recus.is_empty() else "rien"
		c.fermer()
		return m if ok else "toujours là"
	r.muet = await refus.call(Client.new(port, {})) == "rien"
	var vieux := bon.duplicate()
	vieux.v = 0
	r.version = await refus.call(Client.new(port, vieux)) == "version"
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
