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
		["Atelier à deux : horloge et clients de l'hôte chez l'invité, chacun son argent", _test_atelier_etat],
		["Atelier à deux : une voiture faite et rendue par l'invité, payée une fois, chacun son expérience", _test_atelier_travail],
		["Atelier à deux : le même geste demandé deux fois n'est fait, payé et compté qu'une fois", _test_atelier_double],
		["Atelier à deux : vidange par l'invité, voiture menée sur le pont, gestes tenus", _test_atelier_vidange],
		["Atelier à deux : l'invité part ou est coupé, ses pièces reviennent, rien ne change chez l'hôte", _test_atelier_depart],
		["Atelier à deux : la partie de l'invité n'est jamais remplacée par celle de l'hôte", _test_atelier_sauvegarde],
		["Atelier à deux : demandes truquées, de trop loin, répétées", _test_atelier_triche],
		["À deux : la paie de l'invité, jamais perdue ni doublée par une coupure", _test_paie],
		["À deux : aider l'hôte sur sa propre voiture, sans jamais rien payer", _test_aide],
		["À deux : la nuit ne passe que si les deux dorment", _test_sommeil],
		["À deux : essai sur route par l'invité, suivi par l'hôte", _test_essai],
		["Steam (imité) : inviter, rejoindre, refuser, se quitter ; version inattendue de Steam", _test_steam],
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
	var p := {"t": 1000, "vo": false, "oc": "", "x": 1.0, "y": 0.0, "z": 2.0, "c": 0.0, "vx": 5.0, "vz": 5.0, "vc": 0.0, "vu": 0.0, "vb": 0.0, "vg": 0.0, "vr": 0.0, "vh": -1.0, "kl": false}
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


# ═══════════ Atelier à deux ═══════════

func _debut(b: Partenaire) -> bool:
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	add_child(b)
	if not await b.lancer():
		return false
	for k: String in ReglesAtelier.competences():
		jeu.atelier.xp[k] = 900.0
		await b.dire("agir", ["xp", "", k])
	for k: String in ReglesAtelier.outils_catalogue():
		jeu.atelier.inventaire.outils[k] = 1
		await b.dire("agir", ["outil", "", k])
	return await _a_deux(b)


func _pied(b: Partenaire, p: Vector3) -> void:
	await b.dire("a_pied", [p.x, p.z, 0.0])
	await _jusqua(func() -> bool:
		var e: Dictionary = _s().presence.etat
		return not e.is_empty() and not e.vo and Vector2(e.x - p.x, e.z - p.z).length() < 0.3, 8.0)


func _vu(b: Partenaire, condition: Callable, secondes := 12.0) -> Dictionary:
	var fin := Time.get_ticks_msec() + int(secondes * 1000.0)
	while Time.get_ticks_msec() < fin:
		var d: Variant = await b.dire("atelier")
		if d is Dictionary and condition.call(d):
			return d
	return {}


func _a_cote(o: Dictionary) -> Vector3:
	return jeu.atelier.voiture_de(o).global_position + Vector3(2.0, 0, 0)


## Voiture d'un client, prise en charge, posée sur le premier pont.
func _voiture_sur_pont(options: Dictionary) -> Dictionary:
	var a := jeu.atelier
	var o := a.faire_venir_client(true, options)
	a.accepter(o)
	var p: PontElevateur = a.garage_de(o).ponts[0]
	a.voiture_de(o).placer(p.global_position, p.global_rotation.y)
	return o


func _test_atelier_etat() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	Partie.argent = 1234.5
	Partie.jour = 4
	var o := a.faire_venir_client(true, {"travaux": ["batterie", "plaq_av"], "nom": "Essai"})
	r.uni = await _debut(b)
	var d := await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.argent == 777.0 and x.jour == 4)
	r.image = not d.is_empty() and d.ordres[o.id].etat == "accueil" and d.ordres[o.id].client and d.zone == a.zone_travail() and d.stock == JSON.parse_string(JSON.stringify(a.stock._lieu(d.zone).p))
	var v := a.voiture_de(o)
	r.place = not d.is_empty() and Vector2(d.ordres[o.id].x - v.position.x, d.ordres[o.id].z - v.position.z).length() < 0.1
	r.deux_clients = a.joueurs == 2
	Partie.minute = 700.0
	r.suit = not (await _vu(b, func(x: Dictionary) -> bool: return x.minute == 700.0)).is_empty()
	r.pas_de_depense = await b.dire("agir", ["depenser", "", ""]) == false and Partie.argent == 1234.5
	# travail de l'hôte par les gestes détaillés (freins, batterie) : l'invité voit chaque étape, au même état
	a.accepter(o)
	var memes := func(x: Dictionary) -> bool:
		return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail" and JSON.stringify(x.ordres[o.id].gestes) == JSON.stringify(JSON.parse_string(JSON.stringify(a.familles_de(o).map(func(g: GestesTravail) -> Dictionary: return g.ecrire()))))
	r.gestes_neufs = a.familles_de(o).size() == 2 and not (await _vu(b, memes)).is_empty()
	for g: GestesTravail in a.familles_de(o):
		g.faire_tout()
	r.gestes_faits = not (await _vu(b, memes)).is_empty()
	a._faire_partir(o)
	r.repart = not (await _vu(b, func(x: Dictionary) -> bool: return not x.ordres.has(o.id) or x.ordres[o.id].etat == "depart")).is_empty()
	b.queue_free()
	await _jusqua(func() -> bool: return not _s().a_deux(), 16.0)
	r.un_client = a.joueurs == 1 and a.mains_ami == null
	return _bilan(r)


func _test_atelier_travail() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	a.gestes_detailles = false
	await _pied(b, a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0))
	var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await b.dire("agir", ["accepter", o.id, ""])
	r.accepte = await _jusqua(func() -> bool: return o.etat == "travail")
	var stock := a.stock.qte("garage1", "batterie")
	await _pied(b, a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["prendre", "garage1", "batterie"])
	r.prise = not (await _vu(b, func(x: Dictionary) -> bool: return x.mains == ["neuve:batterie"])).is_empty() and a.stock.qte("garage1", "batterie") == stock - 1 and a.inventaire.objets.is_empty()
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["capot", o.id, ""])
	r.capot = await _jusqua(func() -> bool: return int(o.st.capot) == 1)
	await b.dire("agir", ["demonter", o.id, "batterie"])
	r.demontee = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].rem == ["batterie"] and "usagee:batterie" in x.mains)).is_empty()
	await b.dire("agir", ["monter", o.id, "batterie"])
	r.montee = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[o.id].done == ["batterie"] and x.mains == ["usagee:batterie"])).is_empty()
	await b.dire("agir", ["capot", o.id, ""])
	await _jusqua(func() -> bool: return int(o.st.capot) == 0)
	var argent := Partie.argent
	var xp := JSON.stringify(a.xp)
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	await b.dire("agir", ["rendre", o.id, ""])
	r.rendue = await _jusqua(func() -> bool: return rendues.size() == 1)
	var paye: float = rendues[0].pay if not rendues.is_empty() else 0.0
	r.payee = not (await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - paye) < 0.01)).is_empty() and paye > 0.0
	r.pas_a_l_hote = Partie.argent == argent
	r.recu = await _jusqua(func() -> bool: return _s().paies.dues.is_empty(), 5.0)
	r.xp_hote = JSON.stringify(a.xp) == xp
	var d := await _vu(b, func(x: Dictionary) -> bool: return float(x.xp.electricite) > 900.0 or float(x.xp.entretien) > 900.0)
	r.xp_invite = not d.is_empty()
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · payé %s" % [r, Partie.euros(paye)]]


func _test_atelier_double() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	a.gestes_detailles = false
	var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id))
	await _pied(b, a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0))
	# les deux acceptent le même client : la demande part avant que l'invité sache que l'hôte l'a pris
	var acceptes := []
	var note := func(nom: String, _d: Dictionary) -> void:
		if nom == "atelier:travail_accepte":
			acceptes.append(nom)
	Partie.evenement.connect(note)
	await b.dire("agir", ["accepter", o.id, ""])
	if o.etat == "accueil":
		a.accepter(o)
	await _images(60)
	r.accepte = acceptes.size() == 1 and o.etat == "travail"
	# les deux ouvrent le capot : il reste ouvert (une bascule de trop le refermerait)
	await _pied(b, _a_cote(o))
	var dem := func(f: String, arg: String) -> void: _s().atelier.message({"m": "action", "n": _s().atelier._derniere + 1, "f": f, "o": o.id, "a": arg})
	a.basculer_capot(o)
	dem.call("capot", "1")
	r.capot = int(o.st.capot) == 1
	# la même pièce démontée des deux côtés : une seule pièce usagée
	r.hote = a.demonter(o, "batterie")
	r.hote = r.hote == ""
	dem.call("demonter", "batterie")
	r.une_piece = a.inventaire.nombre("usagee", "batterie") == 1 and _s().atelier.mains.objets.is_empty()
	a.prendre_etagere("garage1", "batterie")
	_s().atelier.mains.ajouter({"k": "neuve", "id": "batterie", "src": "etagere", "lieu": "garage1"})
	r.montee = a.monter(o, "batterie") == ""
	dem.call("monter", "batterie")
	r.une_pose = _s().atelier.mains.nombre("neuve") == 1 and int(o.parts.batterie.u) == 0
	a.basculer_capot(o)
	# rendue par les deux : payée une fois
	var rendues := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: rendues.append(j))
	var argent := Partie.argent
	dem.call("rendre", "")
	var du: Array = _s().paies.a_verser(_s().joueur_ami).duplicate()
	r.deuxieme = a.rendre(o).is_empty()
	dem.call("rendre", "")
	r.payee_une_fois = rendues.size() == 1 and du.size() == 1 and _s().paies.a_verser(_s().joueur_ami).size() <= 1 and Partie.argent == argent and int(a.stats.rendues) == 1
	Partie.evenement.disconnect(note)
	b.queue_free()
	return _bilan(r)


func _test_atelier_vidange() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var o := a.faire_venir_client(true, {"tpl": "vidange", "rend": false})
	a.accepter(o)
	var g := a.garage_de(o)
	var p: PontElevateur = g.ponts[0]
	var id: String = o.id
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id) and x.ordres[id].etat == "travail")
	await _pied(b, _a_cote(o))
	# l'invité mène la voiture sur le pont : elle bouge chez l'hôte, qui ne peut pas y monter pendant ce temps
	var v := a.voiture_de(o)
	r.au_volant = await b.dire("mener", [id, p.global_position.x, p.global_position.z, p.global_rotation.y])
	r.verrou = await _jusqua(func() -> bool: return v.verrouillee, 8.0)
	r.sur_le_pont = await _jusqua(func() -> bool: return p.voiture_en_place() == v and not v.verrouillee, 20.0)
	await _pied(b, g.etagere.global_position + Vector3(0.8, 0, 0))
	await b.dire("agir", ["besoins", "garage1", ""])
	r.fournitures = await _jusqua(func() -> bool: return a.gestes_de(o).ecrire().fournitures) and _s().atelier.mains.objets.is_empty()
	await _pied(b, _a_cote(o))
	await b.dire("agir", ["pont", id, ""])
	r.leve = await _jusqua(func() -> bool: return a.leve(o), 25.0) and not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].pont > 1.6, 25.0)).is_empty()
	var e := func() -> Dictionary: return a.gestes_de(o).ecrire()
	var faire := func(nom: String, fini: Callable) -> bool:
		await b.dire("point", ["vidange:%s:%s" % [id, nom], "fait"])
		return await _jusqua(func() -> bool: return fini.call(e.call()), 8.0)
	await _pied(b, g.rangement_bac.global_position + Vector3(0.6, 0, 0))
	r.bac = await faire.call("bac_prendre", func(x: Dictionary) -> bool: return x.bac == "main")
	await _pied(b, _a_cote(o))
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].bac == "main")
	r.pose = await faire.call("bac_poser", func(x: Dictionary) -> bool: return x.bac == "pose")
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].bac == "pose")
	r.bouchon = await faire.call("bouchon", func(x: Dictionary) -> bool: return x.bouchon == "retire")
	r.coule = await _jusqua(func() -> bool: return float(e.call().vidange) >= 1.0, 30.0)
	await _vu(b, func(x: Dictionary) -> bool: return float(x.ordres[id].gestes[0].vidange) >= 1.0)
	r.revisse = await faire.call("bouchon", func(x: Dictionary) -> bool: return x.bouchon == "serre")
	for etape: Array in [["filtre", "depose"], ["filtre", "joint"], ["filtre", "neuf"]]:
		r[etape[1]] = await faire.call(etape[0], func(x: Dictionary) -> bool: return x.joint if etape[1] == "joint" else x.filtre == etape[1])
		await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].joint if etape[1] == "joint" else x.ordres[id].gestes[0].filtre == etape[1])
	r.filtre_en_main = _s().atelier.mains.nombre("usagee", "filtre_huile") == 1
	r.bac_vide = await faire.call("bac_poser", func(x: Dictionary) -> bool: return x.bac_vide)
	await b.dire("agir", ["pont", id, ""])
	r.baisse = await _jusqua(func() -> bool: return p.hauteur <= 0.001, 25.0)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].pont < 0.01, 25.0)
	await b.dire("agir", ["capot", id, ""])
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].capot == 1.0)
	r.ouvert = await faire.call("remplissage", func(x: Dictionary) -> bool: return x.remplissage_ouvert)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0].remplissage_ouvert)
	# verser : l'invité tient la touche, l'hôte compte les litres ; il relâche, ça s'arrête
	await b.dire("point", ["vidange:%s:verser" % id, "tenir"])
	r.verse = await _jusqua(func() -> bool: return e.call().rempli, 30.0)
	await b.dire("point", ["vidange:%s:verser" % id, "lacher"])
	r.huile = await _jusqua(func() -> bool: return o.done.has("huile"), 8.0)
	var niveau := float(e.call().verse)
	await _images(60)
	r.arrete = float(e.call().verse) == niveau
	b.queue_free()
	return _bilan(r)


func _test_atelier_depart() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var o := _voiture_sur_pont({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	var stock := JSON.stringify(a.stock.ecrire())
	var argent := Partie.argent
	var prendre := func() -> void:
		await _pied(b, a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
		await b.dire("agir", ["prendre", "garage1", "batterie"])
		await b.dire("agir", ["prendre", "garage1", "huile"])
		await _jusqua(func() -> bool: return _s().atelier.mains.objets.size() == 2, 8.0)
	var mains_vides := func() -> bool: return _s().atelier.mains.objets.is_empty()
	await prendre.call()
	r.en_main = JSON.stringify(a.stock.ecrire()) != stock and _s().atelier.mains.objets.size() == 2
	# la partie de l'hôte enregistrée à ce moment garde ces pièces : elles reviennent au chargement
	var sauvee: Dictionary = JSON.parse_string(JSON.stringify(a.ecrire()))
	r.dans_la_sauvegarde = sauvee.mains_ami.size() == 2
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire())))
	r.rechargement = mains_vides.call() and JSON.stringify(a.stock.ecrire()) == stock and not (await _vu(b, func(x: Dictionary) -> bool: return x.mains.is_empty())).is_empty()
	o = a.ordres[0]
	argent = Partie.argent
	await prendre.call()
	var mains := _s().atelier.mains
	await b.dire("quitter_a_deux")
	r.parti = await _jusqua(func() -> bool: return _s().etat == "attente")
	r.revenues = JSON.stringify(a.stock.ecrire()) == stock and a.inventaire.objets.is_empty() and mains.objets.is_empty()
	r.intacte = Partie.argent == argent and a.ordres == [o] and o.etat == "travail" and a.xp.electricite == 900.0
	# et coupé net, une pièce démontée en main
	r.revient = await _a_deux(b)
	await prendre.call()
	b.tuer()
	r.coupe = await _jusqua(func() -> bool: return _s().etat == "attente", 20.0)
	r.revenues_aussi = JSON.stringify(a.stock.ecrire()) == stock and Partie.argent == argent and a.ordres == [o]
	b.queue_free()
	a.lire(sauvee)
	r.rechargee = JSON.stringify(a.stock.ecrire()) == stock and a.inventaire.objets.is_empty()
	return _bilan(r)


func _test_atelier_sauvegarde() -> Array:
	var r := {}
	var b := Partenaire.new()
	add_child(b)
	r.lance = await b.lancer()
	var a := jeu.atelier
	Partie.argent = 50000.0
	Partie.jour = 30
	_voiture_sur_pont({"travaux": ["batterie"], "nom": "Batterie"})
	a.xp["moteur"] = 5000.0
	await b.dire("agir", ["xp", "", "freinage"])
	r.tuning = await b.dire("agir", ["tuning", "", ""])
	var seul: Dictionary = (await b.dire("atelier")).tuning
	r.uni = await _a_deux(b)
	var d := await _vu(b, func(x: Dictionary) -> bool: return x.argent == 777.0 and x.jour == 30 and x.ordres.size() == 1)
	r.chez_l_hote = not d.is_empty() and d.disque.partie.argent == 777.0 and d.disque.partie.jour == 1 and d.disque.sections.atelier.ordres.is_empty()
	r.usure_figee = not d.is_empty() and not d.usure_active and not d.depannage_actif
	# ses clients de tuning et l'usure de son moteur préparé ne bougent plus, même si l'heure de l'hôte avance de deux jours
	await b.dire("agir", ["tuning_vite", "", ""])
	Partie.jour = 32
	Partie.minute = 700.0
	d = await _vu(b, func(x: Dictionary) -> bool: return x.jour == 32)
	await _images(120)
	var fige: Dictionary = (await b.dire("atelier")).tuning
	r.tuning_fige = not fige.actif and fige.commandes == seul.commandes and fige.usure == seul.usure and seul.usure > 0.0 and seul.commandes.size() == 1
	Partie.jour = 30
	# il gagne un peu d'expérience pendant la partie, puis part
	_s().atelier.xp_ami["freinage"] = 950.0
	await _vu(b, func(x: Dictionary) -> bool: return x.xp.freinage == 950.0)
	await b.dire("quitter_a_deux")
	d = await _vu(b, func(x: Dictionary) -> bool: return not x.invite)
	r.retrouvee = not d.is_empty() and d.argent == 777.0 and d.jour == 1 and d.ordres.is_empty() and d.xp.freinage == 950.0 and float(d.xp.get("moteur", 0.0)) == 0.0
	r.disque = not d.is_empty() and d.disque.partie.argent == 777.0 and d.disque.sections.atelier.xp.freinage == 950.0
	r.tuning_reprend = not d.is_empty() and d.tuning.actif and d.tuning.commandes == seul.commandes and is_equal_approx(d.tuning.usure, seul.usure)
	r.usure_reprend = not d.is_empty() and d.usure_active and d.depannage_actif
	# coupure nette au milieu : le disque a toujours sa partie
	r.revient = await _a_deux(b)
	await _vu(b, func(x: Dictionary) -> bool: return x.jour == 30)
	var fichier: Dictionary = (await b.dire("atelier")).disque
	r.pendant = fichier.partie.argent == 777.0 and fichier.partie.jour == 1
	# et fermeture du jeu par la croix
	await b.dire("quitter_jeu")
	r.ferme = await _jusqua(func() -> bool: return not b.vivant(), 30.0)
	var apres := Sauvegarde.lire_fichier("user://tests_second_joueur.json")
	r.apres = apres.partie.argent == 777.0 and apres.sections.atelier.ordres.is_empty() and apres.sections.atelier.xp.freinage == 950.0
	b.queue_free()
	return _bilan(r)


func _test_atelier_triche() -> Array:
	var r := {}
	var s := _s()
	var a := jeu.atelier
	a.gestes_detailles = false
	s.heberger("Léa")
	var tom := Client.new((s.transport as TransportENet).port, {"v": MessagesReseau.VERSION, "nom": "Tom", "code": s.code, "moi": "tom"})
	var tour := func(condition: Callable, secondes := 5.0) -> bool: return await _jusqua(func() -> bool:
		tom.t.avancer()
		return condition.call(), secondes)
	r.uni = await tour.call(func() -> bool: return s.a_deux())
	var o := _voiture_sur_pont({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	var n := [0]
	var action := func(f: String, cible: String, arg := "") -> String:
		n[0] += 1
		tom.recus.clear()
		tom.t.envoyer(1, MessagesReseau.ecrire("action", {"n": n[0], "f": f, "o": cible, "a": arg}), true)
		await tour.call(func() -> bool: return tom.recus.any(func(m: Dictionary) -> bool: return m.get("m") == "reponse" and m.n == n[0]))
		var rep := tom.recus.filter(func(m: Dictionary) -> bool: return m.get("m") == "reponse")
		return str(rep[-1].r) if not rep.is_empty() else "rien"
	var ici := func(p: Vector3) -> void:
		n.append(0)
		tom.t.envoyer(1, MessagesReseau.ecrire("pos", _pos({"t": n.size() * 1000, "x": p.x, "z": p.z})), true)
		await tour.call(func() -> bool: return not s.presence.etat.is_empty() and absf(s.presence.etat.x - p.x) < 0.1)
	var argent := Partie.argent
	var stock := JSON.stringify(a.stock.ecrire())
	# des résultats au lieu de demandes : refusés d'office
	for m: Array in [["paie", {"id": "x", "x": 5000.0, "motif": "à moi"}], ["garage", {"rep": 100.0, "zone": "garage1", "emploi": {}, "mains": [], "outils": {}, "xp": {}, "stock": {"huile": 99}}], ["heure", {"j": 99, "mn": 5.0}],
			["ordre", {"o": {"id": o.id}, "g": {}, "s": {}}], ["note", {"txt": "piège", "genre": "bien"}]]:
		tom.t.envoyer(1, MessagesReseau.ecrire(m[0], m[1]), true)
	await ici.call(Vector3(200, 0, 200))
	r.pas_de_resultats = Partie.argent == argent and Partie.jour == 1 and JSON.stringify(a.stock.ecrire()) == stock and s.a_deux()
	# une expérience absurde est bornée, une seule fois ; rien d'inconnu n'entre
	tom.t.envoyer(1, MessagesReseau.ecrire("capacites", {"xp": {"moteur": 1e30, "electricite": 900.0, "vol": 5.0}, "outils": {"cle_dyn": 1.0, "canon": 1.0}}), true)
	await tour.call(func() -> bool: return not s.atelier.xp_ami.is_empty())
	r.bornee = s.atelier.xp_ami.moteur == AtelierADeux.XP_MAX and not s.atelier.xp_ami.has("vol") and not s.atelier.mains.outils.has("canon")
	# de l'autre bout de la ville
	r.loin = await action.call("capot", o.id, "1") == "Approchez-vous." and await action.call("prendre", "garage1", "huile") == "Approchez-vous." and int(o.st.capot) == 0
	await ici.call(_a_cote(o))
	r.inconnus = await action.call("donner", o.id) == "Demande inconnue." and await action.call("demonter", o.id, "couronne") == "Pièce inconnue." \
		and await action.call("monter", "personne", "batterie") == "Cette voiture n'est plus là." and await action.call("roues", o.id, "zz1") == "Demande inconnue."
	r.outil = "démontez" in (await action.call("monter", o.id, "batterie")).to_lower()
	r.pas_finie = "Impossible" in await action.call("rendre", o.id) or o.etat == "travail"
	# un point qui n'est pas un geste de l'invité (acheter un bien, ordinateur…)
	tom.recus.clear()
	tom.t.envoyer(1, MessagesReseau.ecrire("geste", {"n": n[0] + 1, "nom": "police:commissariat", "vu": ""}), true)
	await tour.call(func() -> bool: return tom.recus.any(func(m: Dictionary) -> bool: return m.get("m") == "reponse"))
	r.reserve = not Interface.bloque_le_jeu()
	# la même demande renvoyée deux fois (même numéro)
	await ici.call(a.garages["garage1"].etagere.global_position + Vector3(0.8, 0, 0))
	n[0] += 1
	r.prise = await action.call("prendre", "garage1", "huile") == ""
	for i in 3:
		tom.t.envoyer(1, MessagesReseau.ecrire("action", {"n": n[0], "f": "prendre", "o": "garage1", "a": "huile"}), true)
	await action.call("inspecter", "personne")
	r.une_seule = s.atelier.mains.nombre("neuve", "huile") == 1
	# l'inventaire de l'invité a la même limite que le nôtre
	for i in 20:
		await action.call("prendre", "garage1", "huile")
	r.limite = s.atelier.mains.objets.size() <= ReglesAtelier.INV_MAX
	tom.fermer()
	await _jusqua(func() -> bool: return not s.a_deux())
	r.tout_revenu = JSON.stringify(a.stock.ecrire()) == stock and Partie.argent == argent
	return _bilan(r)


func _test_aide() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var ma := MaVoiture.de(jeu)
	ma.regler({"huile": 10.0})
	ma.ranger("outil", "cric")
	for p: String in ["huile", "filtre_huile", "batterie"]:
		ma.ranger("piece", p)
	jeu.voiture.placer(Vector3(-60, 0, 1.9), PI * 0.5)
	jeu.descendre()
	r.uni = await _debut(b)
	var argent := Partie.argent
	r.sa_voiture = await _jusqua(func() -> bool: return _s().presence.voiture != null, 8.0)      # elle compte aussi
	var voitures := jeu.voitures.size()
	r.travail = ma.travailler("vidange") == ""
	var o := ma.travail()
	var id: String = o.id
	r.vu = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id) and x.ordres[id].etat == "travail" and absf(x.ordres[id].x + 60.0) < 0.3)).is_empty()
	await _pied(b, _a_cote(o) + Vector3(0, 0, 1.2))
	# il lève sur les chandelles de l'hôte, prend le bac, dévisse : les pièces et les outils sont ceux de l'hôte
	await b.dire("agir", ["pont", id, ""])
	r.leve = await _jusqua(func() -> bool: return a.leve(o), 25.0) and not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].pont > 0.3, 25.0)).is_empty()
	for etape: Array in [["bac_prendre", "bac", "main"], ["bac_poser", "bac", "pose"], ["bouchon", "bouchon", "retire"]]:
		await b.dire("point", ["vidange:%s:%s" % [id, etape[0]], "fait"])
		r[etape[0]] = await _jusqua(func() -> bool: return a.gestes_de(o).ecrire()[etape[1]] == etape[2], 8.0)
		await _vu(b, func(x: Dictionary) -> bool: return x.ordres[id].gestes[0][etape[1]] == etape[2])
	# un refus parle des chandelles, comme pour l'hôte, pas d'un pont qui n'est pas là
	var essai := Interactif.creer("vidange:%s:essai" % id, jeu.voiture, "Essai", func() -> void: pass)
	essai.raison = func() -> String: return "Levez d'abord le pont."
	jeu.interactions.ajouter(essai)
	var dit := str(_s().atelier._point(essai.nom))
	r.mots_de_la_rue = dit == jeu.interactions.raison_dite(essai) and not "pont" in dit and "chandelles" in dit
	jeu.interactions.retirer_par_nom(essai.nom)
	r.fournitures = a.gestes_de(o).ecrire().fournitures and _s().atelier.mains.objets.is_empty()
	# il essaie de la « rendre » : refusé, rien n'est payé ni compté
	await b.dire("agir", ["rendre", id, ""])
	await _images(60)
	r.pas_rendue = o in a.ordres and Partie.argent == argent and int(a.stats.rendues) == 0
	# l'hôte finit seul : le travail disparaît des deux côtés, la voiture reste
	ma.arreter_travail()
	r.finie = not (await _vu(b, func(x: Dictionary) -> bool: return x.ordres.is_empty())).is_empty()
	r.voiture_reste = jeu.voitures.size() == voitures
	# une batterie, par les boutons : posée par l'invité, avec la pièce du coffre de l'hôte
	a.gestes_detailles = false
	ma.regler({"batt": 5.0})
	ma.travailler("batterie")
	o = ma.travail()
	id = o.id
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(id))
	await b.dire("agir", ["capot", id, ""])
	await _jusqua(func() -> bool: return int(o.st.capot) == 1, 8.0)
	await b.dire("agir", ["demonter", id, "batterie"])
	await _jusqua(func() -> bool: return o.rem.has("batterie"), 8.0)
	await b.dire("agir", ["monter", id, "batterie"])
	r.batterie = await _jusqua(func() -> bool: return float(ma.etat().batt) == 100.0, 8.0) and a.inventaire.nombre("neuve", "batterie") == 0
	r.gratuit = Partie.argent == argent and int(a.stats.rendues) == 0
	# l'invité part au milieu : l'hôte continue
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not _s().a_deux())
	r.continue = o in a.ordres and jeu.voiture in jeu.voitures
	r.lui = not (await _vu(b, func(x: Dictionary) -> bool: return not x.invite and x.ordres.is_empty())).is_empty()
	b.queue_free()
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
	r.reveilles = not s.sommeil.moi and not s.sommeil.ami
	# seul, on dort comme avant
	await b.dire("quitter_a_deux")
	await _jusqua(func() -> bool: return not s.a_deux())
	Partie.minute = 22.0 * 60
	coucher.call()
	r.seul_apres = Partie.jour == 3
	b.queue_free()
	return _bilan(r)


func _test_essai() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	r.uni = await _debut(b)
	var y: Dictionary = Catalogues.donnees("travaux").get("symptomes", [{}])[0]
	var o := a.faire_venir_client(true, {"symp": "demar"} if y.is_empty() else {"symp": str(y.get("k", y.get("id", "")))})
	if o.is_empty():
		o = a.faire_venir_client(true, {"tpl": "vidange"})
	a.accepter(o)
	var km := float(o.km)
	var bilans := []
	var note := func(nom: String, d: Dictionary) -> void:
		if nom == "pannes:essai":
			bilans.append(d)
	Partie.evenement.connect(note)
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail")
	await _pied(b, _a_cote(o))
	r.part = await b.dire("essayer", [o.id, -20.0, 1.9, PI * 0.5, 300.0])
	r.en_cours = await _jusqua(func() -> bool: return not _s().atelier.essai.ess.is_empty(), 20.0)
	r.fini = await _jusqua(func() -> bool: return bilans.size() == 1, 40.0)
	Partie.evenement.disconnect(note)
	var metres: float = bilans[0].metres if not bilans.is_empty() else 0.0
	r.metres = metres > 200.0 and metres < 420.0
	r.compte = int(o.get("essai", 0)) == 1 and float(o.comp.get("diagnostic", 0.0)) >= 5.0 and float(o.km) >= km
	r.pas_de_fenetre = not Interface.bloque_le_jeu()
	r.libre = await _jusqua(func() -> bool: return not a.voiture_de(o).verrouillee, 8.0)
	b.queue_free()
	return [r.values().all(func(x: bool) -> bool: return x), "%s · %d m, indices : %s" % [r, metres, bilans[0].indices if not bilans.is_empty() else []]]


## Voiture prête à rendre, pour l'invité qui est au comptoir.
func _prete(b: Partenaire) -> Dictionary:
	var a := jeu.atelier
	var o := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	a.accepter(o)
	for id: String in o.ordre:
		o.done[id] = 1
		o.parts[id].u = 0
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail" and x.ordres[o.id].done == ["batterie"])
	return o


func _test_paie() -> Array:
	var r := {}
	var b := Partenaire.new()
	var a := jeu.atelier
	var s := _s()
	r.uni = await _debut(b)
	a.gestes_detailles = false
	var comptoir: Vector3 = a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0, 0)
	await _pied(b, comptoir)
	var payes := []
	a.travail_rendu.connect(func(j: Dictionary) -> void: payes.append(float(j.pay)))
	var argent := Partie.argent
	# 1. rendue, et la liaison tombe avant que la paie parte : elle attend dans la partie de l'hôte, enregistrée
	var o := await _prete(b)
	s.atelier._faire("rendre", o.id, "")
	s.transport.renvoyer(s._lien)
	s._perdu("coupé par le test")
	r.due = payes.size() == 1 and s.paies.dues.size() == 1 and Partie.argent == argent
	var sauvee: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	r.dans_la_sauvegarde = sauvee.sections.reseau.dues.size() == 1
	var d := await _vu(b, func(x: Dictionary) -> bool: return not x.invite)
	r.pas_encore = not d.is_empty() and d.argent == 777.0
	# il revient : la paie arrive, une fois, écrite tout de suite dans sa partie
	r.revient = await _a_deux(b)
	d = await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - payes[0]) < 0.01)
	r.touchee = not d.is_empty() and absf(d.disque.partie.argent - 777.0 - payes[0]) < 0.01
	r.effacee = await _jusqua(func() -> bool: return s.paies.dues.is_empty(), 5.0)
	# 2. son reçu s'est perdu : l'hôte renvoie la même paie ; il ne la touche pas deux fois
	s.paies.lire(sauvee.sections.reseau)
	s.atelier._verser()
	r.recu_renvoye = await _jusqua(func() -> bool: return s.paies.dues.is_empty(), 5.0)
	r.pas_doublee = absf((await b.dire("atelier")).argent - 777.0 - payes[0]) < 0.01
	# 2 bis. son disque est plein : il a l'argent à l'écran, mais aucun reçu ne part tant que ce n'est pas écrit
	await b.dire("disque_plein", [true])
	s.paies.devoir(s.joueur_ami, 7.0, "essai")
	payes[0] = float(payes[0]) + 7.0
	s.atelier._verser()
	await _vu(b, func(x: Dictionary) -> bool: return absf(x.argent - 777.0 - payes[0]) < 0.01)
	s.atelier._verser()
	await _images(90)
	r.pas_de_recu = s.paies.dues.size() == 1
	await b.dire("disque_plein", [false])
	s.atelier._verser()
	r.recu_ecrit = await _jusqua(func() -> bool: return s.paies.dues.is_empty(), 5.0)
	d = await b.dire("atelier")
	r.une_fois_ecrite = absf(d.argent - 777.0 - payes[0]) < 0.01 and absf(d.disque.partie.argent - 777.0 - payes[0]) < 0.01
	# 3. il rend une autre voiture et son jeu plante aussitôt : payée sur son disque, ou encore due ; jamais les deux ni aucune
	await _pied(b, comptoir)
	o = await _prete(b)
	await b.dire("agir", ["rendre", o.id, ""])
	await _jusqua(func() -> bool: return payes.size() == 2, 8.0)
	b.tuer()
	await _jusqua(func() -> bool: return not s.a_deux(), 20.0)
	b.queue_free()
	var disque: Dictionary = Sauvegarde.lire_fichier("user://tests_second_joueur.json")
	var sur_disque: float = disque.partie.argent - 777.0 - payes[0]
	var encore_due := not s.paies.dues.is_empty()
	var ecrite := absf(sur_disque - payes[1]) < 0.01
	r.plantage = payes.size() == 2 and (ecrite or (encore_due and absf(sur_disque) < 0.01)) and (not encore_due or not ecrite or disque.sections.reseau.recues.size() == 3)
	r.hote = Partie.argent == argent
	# 4. hôte patron : la facture entre au compte du garage, l'invité a la part d'un mécanicien
	var part := PaiesADeux.part({"pay": 200.0, "mainOeuvre": 100.0}, {"net": true})
	r.patron = is_equal_approx(part, 55.0) and PaiesADeux.part({"pay": 1e9, "mainOeuvre": 0.0}, {"net": false}) == PaiesADeux.MAXIMUM
	return [r.values().all(func(x: bool) -> bool: return x), "%s · paies %s ; après le plantage : écrite %s, encore due %s" % [r, payes, ecrite, encore_due]]


# ═══════════ Steam imité ═══════════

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
		autre.boite.append({"payload": octets, "remote_steam_id": moi})
		return 1

	func receiveMessagesOnChannel(_canal: int, maximum: int) -> Array:
		var l := boite.filter(func(m: Dictionary) -> bool: return sessions.has(m.remote_steam_id)).slice(0, maximum)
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
