extends SuiteTests
## Tests du domaine « son » (lot 8) : sons d'ambiance calculés en arrière-plan, analyse du lieu, couches qui suivent le
## lieu (et l'étouffement), coût par image, enregistrements WAV de 7 ambiances (captures/son_ambiance_*.wav).


func tests() -> Array:
	return [
		["Sons d'ambiance calculés en arrière-plan", _test_calcul],
		["Analyse du lieu (ville, atelier, industrie, hall, pavillons)", _test_analyse],
		["Les couches suivent le lieu et le dehors s'étouffe", _test_couches],
		["Coût de l'ambiance par image", _test_cout],
		["Enregistrements WAV des ambiances", _test_wav],
		["Partie fermée pendant le calcul des sons", _test_fermeture_pendant_calcul],
		["Calcul des sons par petits lots : il ne tient jamais longtemps le fil d'arrière-plan, les modèles de voitures passent entre deux", _test_lots_de_sons, MESURE],
		["Sons générés : le générateur survit à son lecteur", _test_flux_generes],
		["Moteurs : quatre calculés au plus, les plus proches ; douze voitures ne coûtent pas plus que quatre, une voiture qui approche s'entend", _test_moteurs_proches],
		["Moteur : un ralenti s'entend (harmoniques), dedans comme dehors ; klaxon sans claquement ; un choc s'entend, puis s'éteint", _test_timbre],
		["Pause : la ville continue plus bas, se tait dans le Bureau d'études ; un seul limiteur à la sortie", _test_pause_et_limiteur],
		["Portes du bus : un souffle à l'ouverture, un à la fermeture, un seul flux en plus ; rien au-delà de 20 m", _test_souffle_bus],
		["Lieux des régions : chacun a son ambiance, fondue d'un lieu à l'autre ; fontaines, terrasses, commissariat ; oiseaux le jour, grillons la nuit", _test_lieux],
		["Dix minutes dans chaque lieu : jamais deux fois de suite le même bruit, ni trop de bruits à la fois", _test_repetition],
		["Circulation : trois lecteurs au plus, sur les plus proches ; camions et bus plus graves ; effet de passage ; on s'éteint en fondu", _test_circulation],
		["Pas du joueur : selon le sol, au rythme de la marche, jamais deux fois le même de suite ; rien à l'arrêt ni au volant", _test_pas],
		["Budget : moteurs de la circulation dans une ville pleine", _test_budget_circulation, MESURE],
		["Conduite : creux du moteur à chaque passage de rapport ; freinage, herbe et gravier s'entendent, et cessent", _test_conduite_son],
		["Derniers bruits de conduite : trottoir selon la vitesse et jamais au pas, pneus en fin de freinage fort, levier à bord en boîte manuelle", _test_petits_bruits],
		["Garde du son : active à chaque image, même en pause, et presque gratuite", _test_garde_audio, MESURE],
	]


func _test_moteurs_proches() -> Array:
	jeu.descendre()
	for v in jeu.voitures:                 # celle qu'on vient de quitter s'éteint en fondu
		v.son.set_process(false)
	await _images(10)
	var oreille := get_viewport().get_camera_3d().global_position
	var l: Array[SonMoteur] = []
	for i in 12:
		var m := SonMoteur.new()
		jeu.add_child(m)
		m.global_position = oreille + Vector3(10.0 + 12.0 * i, 0, 0)
		m.actif = true
		l.append(m)
	await _images(8)
	var joue := func() -> Array: return range(12).filter(func(i: int) -> bool: return l[i].playing)
	var r := {}
	r.quatre = joue.call() == [0, 1, 2, 3]
	l[11].global_position = oreille + Vector3(2, 0, 0)
	await _images(8)
	r.approche = joue.call() == [0, 1, 2, 11]
	l[0].actif = false
	l[0]._niveau = 0.0
	await _images(8)
	r.releve = joue.call() == [1, 2, 3, 11]
	# un évincé s'éteint en fondu, jamais d'un coup à plein volume
	l[1].global_position = oreille + Vector3(150, 0, 0)
	var volumes: Array[float] = []
	for i in 12:
		await _images(1)
		if l[1].playing:
			volumes.append(db_to_linear(l[1].volume_db - SonMoteur.VOLUME))
	r.fondu = not l[1].playing and volumes.any(func(x: float) -> bool: return x > 0.1 and x < 0.9) and volumes[-1] < 0.5
	# la voiture du joueur, plus loin que toutes et hors de portée : toujours entendue, avec trois autres
	l[9].du_joueur = true
	l[9].global_position = oreille + Vector3(SonMoteur.PORTEE + 300.0, 0, 0)
	await _images(8)
	r.joueur = l[9].playing and joue.call().size() == 4
	l[9].du_joueur = false
	for m in l:
		m.global_position = oreille + Vector3(SonMoteur.PORTEE + 50.0, 0, 0)
	await _images(8)
	r.trop_loin = joue.call() == []
	for m in l:
		m.queue_free()
	for v in jeu.voitures:
		v.son.set_process(true)
	await _images(2)
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


## Force moyenne (dB) au-dessus de 150 Hz environ : ce que rend un petit haut-parleur.
static func _force(t: PackedVector2Array) -> float:
	var somme := 0.0
	var grave := 0.0
	var grave2 := 0.0
	for e in t:
		grave += 0.042 * (e.x - grave)
		grave2 += 0.042 * (e.x - grave - grave2)
		somme += pow(e.x - grave - grave2, 2.0)
	return linear_to_db(sqrt(somme / t.size()))


func _test_timbre() -> Array:
	var r := {}
	var lus: Array[String] = []
	for cas: Array in [["3 cylindres", 3, "essence"], ["diesel", 4, "diesel"], ["V10", 10, "essence"]]:
		var f: Array[float] = []
		for bord: bool in [false, true]:
			for plein: bool in [false, true]:
				var m := SonMoteur.new()
				m.cylindres = cas[1]
				m.carburant = cas[2]
				m.actif = true
				m.a_bord = bord
				m.rpm = 6000.0 if plein else 850.0
				m.charge = 1.0 if plein else 0.0
				m.generer(22050)
				f.append(_force(m.generer(11025)) + (SonMoteur.A_BORD + 7.0 if bord else 0.0))      # 7 dB : de la poursuite au siège, l'oreille se rapproche
				m.free()
		r[cas[0]] = f[0] > -36.0 and f[1] - f[0] < 24.0 and absf(f[2] - f[0]) < 9.0 and absf(f[3] - f[1]) < 9.0
		lus.append("%s %.0f / %.0f dB dehors, %.0f / %.0f à bord" % [cas[0], f[0], f[1], f[2], f[3]])
	var k := SonMoteur.new()
	k.klaxon = true
	var fort := _force(k.generer(8000).slice(4000))
	k.klaxon = false
	var fin := k.generer(4000)
	r.klaxon = fort > -20.0 and absf(fin[3999].x) < 0.001 and range(100).any(func(i: int) -> bool: return absf(fin[i].x) > 0.05)      # il retombe, il ne se coupe pas
	k.choquer(12.0)
	var choc := k.generer(3000)
	k.generer(13000)
	r.choc = _force(choc) > -22.0 and k._choc == 0.0 and _force(k.generer(2000)) < -60.0
	lus.append("klaxon %.0f dB, choc %.0f dB" % [fort, _force(choc)])
	k.free()
	return [r.values().all(func(b: bool) -> bool: return b), "ralenti / plein régime : %s ; %s" % [" ; ".join(lus), r]]


func _test_pause_et_limiteur() -> Array:
	await _attendre_sons()
	var a := _amb()
	var r := {}
	var db := func() -> float: return AudioServer.get_bus_volume_db(a.bus_ambiance)
	await _images(40)
	var jeu_db: float = db.call()
	get_tree().paused = true
	await _images(60)
	r.pause = absf(db.call() - jeu_db - linear_to_db(Ambiance.EN_PAUSE)) < 0.3 and (a.get_node("Couche_rumeur_ville") as AudioStreamPlayer).can_process()
	var ecran := Node.new()
	add_child(ecran)
	ecran.add_to_group("ecran_be")
	await _images(60)
	r.bureau = db.call() < -60.0
	ecran.free()
	get_tree().paused = false
	await _images(60)
	r.reprise = absf(db.call() - jeu_db) < 0.3
	var n := 0
	for i in AudioServer.get_bus_effect_count(0):
		n += 1 if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter else 0
	r.limiteur = n == 1
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_souffle_bus() -> Array:
	await _attendre_sons()
	var c := jeu.get_node("Circulation") as Circulation
	c.auto = false
	c.bus.impose = 1
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)      # elle occupait la voie
	var vus := {}
	for loin: bool in [false, true]:
		c.bus.vider()
		jeu.pieton.placer(Vector3(44.0, 0.15, 9.5) + (Vector3(30, 0, 0) if loin else Vector3.ZERO), 0.0)
		await _images(3)
		if c.bus._souffle:
			c.bus._souffle.stop()
		var b := c.bus.poser(1, c.bus.lignes[1].projeter(Vector2(10.0, 3.2), 3.0))
		var joues: Array[String] = []
		var change := false
		var servi := false
		for i in 20 * 60:
			c.etape(0.05)
			if b.ouvre != change:
				change = b.ouvre
				var s := c.bus._souffle
				joues.append("ouvre" if s and s.playing and s.stream == Ambiance.son("porte_bus_ouvre") else ("ferme" if s and s.playing and s.stream == Ambiance.son("porte_bus_ferme") else "rien"))
				if s:
					s.stop()
			servi = servi or b.a_l_arret
			if servi and not b.a_l_arret:
				break
		vus["loin" if loin else "pres"] = joues
		vus["flux " + str(loin)] = c.bus.find_children("*", "AudioStreamPlayer3D", true, false).size()
	c.bus.impose = -1
	c.bus.vider()
	return [vus.pres == ["ouvre", "ferme"] and vus.loin == ["rien", "rien"] and vus["flux true"] <= 1, str(vus)]


func _attendre_lieux() -> void:
	await _attendre_sons()
	for i in 6000:
		if Ambiance._complet_lieux and jeu.get_node_or_null("PasJoueur"):
			break
		OS.delay_msec(3)
		await get_tree().process_frame


func _test_lieux() -> Array:
	await _attendre_lieux()
	var a := _amb()
	var r := {}
	var lus: Array[String] = []
	for cas: Array in [["Valcombe", Vector2(-1400, 250), "campagne"], ["Corniche", Vector2(700, -1250), "campagne"], ["Les Pins", Vector2(60, 1560), "pavillons"], ["Port-Neuf", Vector2(1900, 420), "industrie"],
			["bord de l'A2", Vector2(300, 455), "autoroute"], ["commissariat", Commissariat.CENTRE + Vector2(0, -12), "commissariat"], ["centre", Vector2(-30, 2), "ville"]]:
		var e := a.analyser(cas[1].x, cas[1].y, {"heure": 11.0, "nuit": 0.0})
		r[cas[0]] = e.dominant == cas[2]
		lus.append("%s : %s %.2f" % [cas[0], e.dominant, e.poids[e.dominant]])
	r.montagne = a.analyser(700, -1250).montagne > 0.9 and a.analyser(-1400, 250).montagne == 0.0
	r.mer = a.analyser(1900, 420, {"nuit": 0.0}).moments.mer > 0.9 and a.analyser(-1400, 250).moments.mer == 0.0
	r.logement = a.analyser(0, 0, {"salle": "logement"}).poids.logement == 1.0
	# de la ville à l'autoroute puis à la campagne, par pas d'un mètre : aucun poids ne saute
	var avant := {}
	var saut := 0.0
	for i in 900:
		var e := a.analyser(-250.0 - i, 20.0 + i * 0.2, {"heure": 11.0, "nuit": 0.0})
		for l: String in Ambiance.LIEUX:
			saut = maxf(saut, absf(float(e.poids[l]) - float(avant.get(l, e.poids[l]))))
		avant = e.poids
	r.fondu = saut < 0.04
	r.fontaine = a.analyser(PlacesValcombe.FONTAINE.x + 5.0, PlacesValcombe.FONTAINE.y).continues.has("eau") and not a.analyser(-30, 2).continues.has("eau") and a._fontaines.size() == 3
	r.terrasse = a._terrasses().size() > 0 and a.analyser(a._terrasses()[0].x, a._terrasses()[0].y, {"nuit": 0.0}).continues.has("terrasse") and not a.analyser(a._terrasses()[0].x, a._terrasses()[0].y, {"nuit": 1.0}).continues.has("terrasse")
	var jour := a.analyser(-1400, 250, {"heure": 11.0, "nuit": 0.0})
	var nuit := a.analyser(-1400, 250, {"heure": 23.5, "nuit": 1.0})
	r.oiseaux = Ambiance._facteur(Ambiance.EVENEMENTS.merle, jour) > 0.5 and Ambiance._facteur(Ambiance.EVENEMENTS.merle, nuit) <= 0.0
	a._appliquer(nuit)
	r.grillons = a._couches.grillons.cible > 0.15 and a._couches.feuillage.cible > 0.1 and a._couches.rumeur_ville.cible < 0.02
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; plus grand saut d'un poids en un mètre : %.3f ; %s" % [" ; ".join(lus), saut, r]]


func _test_repetition() -> Array:
	await _attendre_lieux()
	var a := _amb()
	a.set_process(false)
	var pire := 0
	var suite := 0
	var bilan: Array[String] = []
	var manque: Array[String] = []
	for nom: String in Ambiance.EVENEMENTS:
		for k in Ambiance.variantes(nom):
			if not a._sons.has("%s_%d" % [nom, k]):
				manque.append(nom)
	for cas: Array in [["ville", Vector2(-30, 2)], ["campagne", Vector2(-1400, 250)], ["bord de l'A2", Vector2(300, 455)], ["atelier", Vector2(-72, 24)], ["port", Vector2(1900, 420)]]:
		var e := a.analyser(cas[1].x, cas[1].y, {"heure": 11.0, "nuit": 0.0})
		for l in a._lecteurs:
			l.stop()
		var fins := {}              # lecteur → instant où il finit
		var derniers := {}
		var n := 0
		for i in 4 * 600:
			var t := i * 0.25
			for l in a._lecteurs:
				if l.playing and t >= float(fins.get(l, 0.0)):
					l.stop()
			var avant := a._lecteurs.map(func(l: AudioStreamPlayer) -> bool: return l.playing)
			a._tirer_evenements(e)
			for k in a._lecteurs.size():
				var l := a._lecteurs[k]
				if l.playing and not avant[k]:
					n += 1
					fins[l] = t + l.stream.get_length()
					var cle: String = a._sons.find_key(l.stream)
					var nom := cle.left(cle.rfind("_"))
					suite += 1 if derniers.get(nom, "") == cle else 0
					derniers[nom] = cle
			pire = maxi(pire, a._lecteurs.filter(func(l: AudioStreamPlayer) -> bool: return l.playing).size())
		bilan.append("%s %d" % [cas[0], n])
	for l in a._lecteurs:
		l.stop()
	a.set_process(true)
	return [suite == 0 and manque.is_empty() and pire <= Ambiance.MAX_EVENEMENTS, "bruits en dix minutes : %s ; répétés à l'identique : %d ; à la fois : %d au plus ; sons manquants : %s" % [", ".join(bilan), suite, pire, manque]]


func _test_circulation() -> Array:
	await _attendre_lieux()
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.voiture.placer(Vector3(-76, 0, 8), 0.0)
	var c := jeu.get_node("Circulation") as Circulation
	c.auto = false
	c.bus.impose = 0
	c.vider()
	var s := jeu.get_node("SonsTrafic") as SonsTrafic
	jeu.pieton.placer(Vector3(75, 0.15, 7.5), 0.0)
	var l: Array[Dictionary] = []
	for k in 6:
		var v := c.poser_voiture(0, 1, 1, 0.0, 10.0)
		v.x = 75.0 + 7.0 * (k + 1)
		v.v = 10.0
		l.append(v)
	await _images(30)
	var r := {}
	var suivis := func() -> Array: return s._voix.filter(func(q: Dictionary) -> bool: return q.v != null and q.lecteur.playing).map(func(q: Dictionary) -> int: return l.find_custom(func(v: Dictionary) -> bool: return is_same(v, q.v)))
	var ordre: Array = suivis.call()
	ordre.sort()
	r.trois = ordre == [0, 1, 2] and s.find_children("*", "AudioStreamPlayer3D", true, false).size() == SonsTrafic.VOIX
	# l'une s'en va : elle s'éteint en fondu, la suivante prend sa place
	var q0: Dictionary = s._voix.filter(func(q: Dictionary) -> bool: return is_same(q.v, l[0]))[0]
	l[0].x = 300.0
	var vus: Array[float] = []
	for i in 30:
		await _images(1)
		if is_same(q0.v, l[0]):
			vus.append(q0.dosage)
	r.fondu = vus.any(func(x: float) -> bool: return x > 0.1 and x < 0.9)
	ordre = suivis.call()
	ordre.sort()
	r.releve = ordre == [1, 2, 3]
	# effet de passage : plus aigu en approchant qu'en s'éloignant
	var q1: Dictionary = s._voix.filter(func(q: Dictionary) -> bool: return is_same(q.v, l[1]))[0]
	var tons: Array[float] = []
	for sens: float in [-1.0, 1.0]:
		l[1].x = 75.0 + (25.0 if sens < 0.0 else 5.0)
		await _images(10)
		for i in 40:
			l[1].x += sens * 12.0 / 60.0
			await _images(1)
		tons.append((q1.lecteur as AudioStreamPlayer3D).pitch_scale)
	r.passage = tons[0] > tons[1] * 1.03
	r.genres = SonsTrafic.genre({"lourd": true, "modele": {"id": "bus"}}) == "lourd"
	c.vider()
	await _images(40)
	r.silence = suivis.call() == []
	c.auto = true
	c.bus.impose = -1
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; hauteur en approchant puis en s'éloignant : %s" % [r, tons]]


func _test_pas() -> Array:
	await _attendre_lieux()
	if jeu.mode == "volant":
		jeu.descendre()
	var p := jeu.get_node("PasJoueur") as PasJoueur
	var r := {}
	var lus: Array[String] = []
	for cas: Array in [["trottoir", Vector3(30, 0.15, 8.5), PI * 0.5, "dur"], ["pré", Vector3(-1400, 0, 250), 0.0, "herbe"], ["atelier", Vector3(-72, 0.05, 20), 0.0, "atelier"]]:
		jeu.pieton.placer(cas[1], cas[2])
		await _images(60)
		var n := p.nombre
		var avant: AudioStream = null
		var meme := 0
		jeu.pieton.commande_externe = {"avant": 1.0}
		for i in 120:
			var k := p.nombre
			await _images(1)
			if p.nombre != k:
				meme += 1 if p.stream == avant else 0
				avant = p.stream
		jeu.pieton.commande_externe = {}
		r[cas[0]] = p.dernier == cas[3] and p.nombre - n in range(3, 7) and meme == 0
		lus.append("%s : %d pas en 2 s (%s)" % [cas[0], p.nombre - n, p.dernier])
	await _images(30)
	var arret := p.nombre
	await _images(60)
	r.arret = p.nombre == arret
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s" % [" ; ".join(lus), r]]


func _test_budget_circulation() -> Array:
	await _attendre_lieux()
	if jeu.mode == "volant":
		jeu.descendre()
	var c := jeu.get_node("Circulation") as Circulation
	c.imposer_densite(Circulation.DENSITES[3][0], Circulation.DENSITES[3][1])
	c.bus.impose = 3
	jeu.pieton.placer(Vector3(20, 0.15, 8.5), 0.0)
	for i in 300:
		c.etape(0.05)
	var s := jeu.get_node("SonsTrafic") as SonsTrafic
	s.set_process(false)
	var total := 0.0
	var mieux := 1e9
	for serie in 5:
		total = 0.0
		for i in 120:
			var t := Time.get_ticks_usec()
			s._process(1.0 / 60.0)
			total += (Time.get_ticks_usec() - t) / 1000.0
		mieux = minf(mieux, total / 120.0)
		await _images(1)
	s.set_process(true)
	c.bus.impose = -1
	return [mieux < 0.1, "%.3f ms par image en moyenne, choix des plus proches compris (budget 0,1 ms) ; %d suivis" % [mieux, s._voix.filter(func(q: Dictionary) -> bool: return q.v != null).size()]]


func _test_conduite_son() -> Array:
	var r := {}
	var v := jeu.voiture
	jeu.monter(v)
	v.placer(Vector3(-340, 0, 2.0), -PI * 0.5)
	(jeu.get_node("TraficRegions") as TraficRegions).set_process(false)
	(jeu.get_node("TraficRegions") as TraficRegions).vider()
	var pleins: Array[float] = []
	var creux: Array[float] = []
	Input.action_press("avancer")
	for i in 60 * 7:
		await _images(1)
		(creux if v.physique.gmp.en_passage > 0.0 else pleins).append(v.son.charge)
	Input.action_release("avancer")
	r.passage = creux.size() > 5 and creux.max() < 0.2 and pleins.max() > 0.95
	Input.action_press("reculer")
	await _images(20)
	r.frein = v.son.frein > 0.5
	Input.action_release("reculer")
	await _images(5)
	r.frein_lache = v.son.frein == 0.0
	r.sols = PasJoueur.surface(jeu, Vector3(-340, 0, 2)) == "dur" and PasJoueur.surface(jeu, Vector3(-1400, 0, 250)) == "herbe" and PasJoueur.surface(jeu, Vector3(-1480, 0, 412)) == "gravier"
	# ce que fabrique le synthétiseur à 43 km/h, moteur au ralenti
	var f := {}
	for cas: Array in [["route", "dur", 0.0, 12.0], ["herbe", "herbe", 0.0, 12.0], ["gravier", "gravier", 0.0, 12.0], ["libre", "dur", 0.0, 27.0], ["freine", "dur", 1.0, 27.0]]:
		var m := SonMoteur.new()
		m.sol = cas[1]
		m.frein = cas[2]
		m.vitesse = cas[3]
		m.generer(22050)
		f[cas[0]] = _force(m.generer(11025))
		m.frein = 0.0
		m.sol = "dur"
		m.vitesse = 0.0
		m.generer(33000)
		r["fin_" + cas[0]] = _force(m.generer(4000)) < -55.0
		m.free()
	r.herbe = f.herbe > f.route + 2.0
	r.gravier = f.gravier > f.herbe + 2.0
	r.freinage = f.freine > f.libre + 2.0
	return [r.values().all(func(b: bool) -> bool: return b), "charge pendant un passage : %.2f au plus ; %s ; %s" % [creux.max() if creux else -1.0, f, r]]


func _test_petits_bruits() -> Array:
	var r := {}
	var f := {}
	# trottoir : au synthétiseur, puis en vrai
	for v: float in [1.5, 4.0, 12.0]:
		var m := SonMoteur.new()
		m.cogner(0.15, v)
		f["trottoir %.0f km/h" % (v * 3.6)] = _force(m.generer(4000))
		m.generer(8000)
		r["fin %.0f" % v] = m._bosse == 0.0 and _force(m.generer(2000)) < -60.0
		m.free()
	r.trottoir = f["trottoir 5 km/h"] < -60.0 and f["trottoir 14 km/h"] < f["trottoir 43 km/h"] - 3.0 and f["trottoir 43 km/h"] > -30.0
	var v := jeu.voiture
	jeu.monter(v)
	for cas: Array in [["lancé", 6.0], ["au pas", 1.2]]:
		v.placer(Vector3(30, 0, 3.2), 0.0)      # face au trottoir sud
		await _images(5)
		v.son._bosse = 0.0
		v.physique.u = cas[1]
		var fort := 0.0
		for i in 240 if cas[0] == "au pas" else 50:
			v.physique.u = cas[1]
			await _images(1)
			fort = maxf(fort, v.son._bosse)
		r[cas[0]] = fort > 0.05 if cas[0] == "lancé" else fort == 0.0
	# levier : boîte manuelle et vue intérieure seulement
	for cas: Array in [[true, true], [true, false], [false, true]]:
		var m := SonMoteur.new()
		m.manuelle = cas[0]
		m.a_bord = cas[1]
		m.generer(200)
		m.passage = true
		f["levier %s" % [cas]] = _force(m.generer(6000))
		m.free()
	r.levier = f["levier [true, true]"] > f["levier [true, false]"] + 6.0 and f["levier [true, true]"] > f["levier [false, true]"] + 6.0
	# et il dépasse du moteur, dans le creux du passage, sans le couvrir
	var avec: Array[float] = []
	for bruit: bool in [false, true]:
		var m := SonMoteur.new()
		m.manuelle = bruit
		m.a_bord = true
		m.actif = true
		m.rpm = 4000.0
		m.charge = 1.0
		m.vitesse = 15.0
		m.generer(22050)
		m.charge = 0.15
		m.passage = true
		m.generer(3300)
		avec.append(_force(m.generer(700)))
		m.free()
	f["levier sur le moteur"] = avec[1] - avec[0]
	r.levier_entendu = avec[1] - avec[0] > 1.0 and avec[1] - avec[0] < 8.0
	# pneus : en fin de freinage fort venu de loin, pas en se garant
	for cas: Array in [["fort", 24.0, 1.0, true], ["doux", 24.0, 0.4, false], ["parking", 7.0, 1.0, false]]:
		v.son.set_process(false)
		v.son.glissement = 0.0
		v.son.crissement = 0.0
		v.son._vite_au_frein = 0.0
		var pire := 0.0
		for i in 120:
			v.son.frein = cas[2]
			v.son.vitesse = maxf(0.0, float(cas[1]) - float(cas[1]) * i / 110.0)
			v.son._process(1.0 / 60.0)
			pire = maxf(pire, v.son.crissement)
		r[cas[0]] = (pire > 0.08 and pire < 0.25) if cas[3] else pire < 0.01
		v.son.frein = 0.0
	v.son.set_process(true)
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; %s" % [r, f]]


## GardeAudio (défaut de Godot : le fil du son lisait des réglages déjà libérés). Coût mesuré au rythme réel, ambiance en marche.
func _test_garde_audio() -> Array:
	var garde := get_tree().root.get_node_or_null("GardeAudio")
	var active := garde != null and garde.is_processing() and garde.process_mode == Node.PROCESS_MODE_ALWAYS
	await _attendre_sons()
	var total := 0.0
	var pire := 0.0
	for i in 400:
		await get_tree().process_frame
		OS.delay_msec(8)
		var debut := Time.get_ticks_usec()
		AudioServer.lock()
		AudioServer.unlock()
		var ms := (Time.get_ticks_usec() - debut) / 1000.0
		total += ms
		pire = maxf(pire, ms)
	return [active and total / 400.0 < 0.1, "active : %s ; attente %.4f ms par image en moyenne, %.2f ms au pire sur 400 images" % [active, total / 400.0, pire]]


func _amb() -> Ambiance:
	return jeu.ambiance


func _attendre_sons() -> float:
	var t := 0.0
	while not _amb().pret and t < 60.0:
		await _images(6)
		t += 0.1
	return t


func _test_calcul() -> Array:
	var t := await _attendre_sons()
	var e := _amb().etat()
	return [e.pret, "sons prêts après %.1f s (fil d'arrière-plan, le jeu tourne pendant ce temps) : %d couches, %d bus d'ambiance" % [t, e.couches.size(), 3 if AudioServer.get_bus_index("AmbianceInterieur") >= 0 else 0]]


func _test_analyse() -> Array:
	var a := _amb()
	var pc: Dictionary = Monde.zone("concess_pc").concession
	var pl := Monde.plan_concession(pc)
	var hall := Monde.local_concession(pc, (pl.sx0 + pl.sx1) * 0.5, (pl.zb0 + pl.zb1) * 0.5)
	var cas := [
		["rue", Vector2(-30, 2), "ville"],
		["Garage du Coin", Vector2(-72, 24), "atelier"],
		["usines", Vector2(-150, -95), "industrie"],
		["hall Montbel Javelle", Vector2(hall.x, hall.z), "concession"],
	]
	var l: Array[String] = []
	var ok := true
	for c: Array in cas:
		var e := a.analyser(c[1].x, c[1].y, {"heure": 11.0, "nuit": 0.0})
		l.append("%s → %s (%.2f)" % [c[0], e.dominant, e.poids[e.dominant]])
		ok = ok and e.dominant == c[2]
	var bord := a.analyser(10.0, 260.0, {"heure": 23.0, "nuit": 1.0})
	l.append("bord de ville la nuit : pavillons %.2f, trafic %.2f" % [bord.poids.pavillons, bord.trafic])
	ok = ok and bord.poids.pavillons > 0.3 and bord.trafic < 0.6
	var g := a.analyser(-72, 24, {"heure": 11.0})
	ok = ok and g.int > 0.9 and g.radio
	return [ok, "; ".join(l) + " ; dans le garage : int %.2f, radio %s" % [g.int, g.radio]]


func _test_couches() -> Array:
	await _attendre_sons()
	var a := _amb()
	await _appuyer("voiture")
	jeu.pieton.placer(Vector3(-30.0, 0, 8.5), 0.0)
	jeu.camera.changer_mode("pieton")
	await _images(int(4.0 * 60))
	var rue := a.etat()
	jeu.pieton.placer(Vector3(-72.0, 0, 24.0), 0.0)
	await _images(int(5.0 * 60))
	var garage := a.etat()
	var ok: bool = rue.gains.rumeur_ville > garage.gains.rumeur_ville and garage.gains.atelier > 0.2 and rue.gains.atelier < 0.05 \
		and garage.coupure < 1000.0 and rue.coupure > 10000.0
	return [ok, "rue : rumeur %.2f, atelier %.2f, coupure %.0f Hz ; garage : rumeur %.2f, atelier %.2f, radio %.2f, coupure %.0f Hz (dominant %s)" % [
		rue.gains.rumeur_ville, rue.gains.atelier, rue.coupure, garage.gains.rumeur_ville, garage.gains.atelier, garage.gains.radio, garage.coupure, garage.dominant]]


func _test_cout() -> Array:
	await _attendre_sons()
	await _images(150)
	var c: float = _amb().etat().cout_ms
	return [c < 1.0, "%.3f ms par image pour l'analyse du lieu, les fondus et les tirages d'événements (budget 1 ms ; le mélange est fait par le moteur audio)" % c]


func _test_wav() -> Array:
	await _attendre_sons()
	var dossier := ProjectSettings.globalize_path("res://captures")
	var l: Array[String] = []
	var ok := true
	for lieu: String in ["ville", "ville_nuit", "pavillons_nuit", "atelier", "industrie", "concession", "au_volant"]:
		var r := _amb().enregistrer(lieu, 12.0, dossier.path_join("son_ambiance_%s.wav" % lieu))
		l.append("%s rms %.3f" % [lieu, r.rms])
		ok = ok and r.rms > 0.01 and FileAccess.file_exists(dossier.path_join("son_ambiance_%s.wav" % lieu))
	return [ok, "7 extraits de 12 s : " + ", ".join(l)]


## D'un seul bloc, les voitures des clients attendaient jusqu'à 15 s derrière les sons, sur une machine à deux cœurs.
func _test_lots_de_sons() -> Array:
	await _attendre_sons()
	while not Ambiance._complet_lieux or Ambiance._tache >= 0:
		await get_tree().process_frame
	var ville := Ambiance._cache
	var lieux := Ambiance._cache_lieux
	Ambiance._cache = {}
	Ambiance._cache_lieux = {}
	Ambiance._complet = false
	Ambiance._complet_lieux = false
	Ambiance._synthe = null
	var pire := 0
	var total := 0
	var lots := 0
	Ambiance._calculer_sons()              # la ville, en une fois : prête dès les premières secondes
	var ville_prete := Ambiance._complet and not Ambiance._complet_lieux
	while not Ambiance._complet_lieux and lots < 2000:
		var debut := Time.get_ticks_msec()
		Ambiance._calculer_sons()
		var d := Time.get_ticks_msec() - debut
		pire = maxi(pire, d)
		total += d
		lots += 1
	var tous := Ambiance._cache.size() == ville.size() and Ambiance._cache_lieux.size() == lieux.size()
	Ambiance._cache = ville
	Ambiance._cache_lieux = lieux
	return [tous and ville_prete and lots > 10 and pire < total / 5, "%d sons en %d lots, %d ms en tout, le plus long %d ms" % [ville.size() + lieux.size(), lots, total, pire]]


## Recommencer ou quitter dans les premières secondes : le calcul s'arrête avec la partie et la suivante le reprend.
func _test_fermeture_pendant_calcul() -> Array:
	await _attendre_sons()
	var sons := Ambiance._cache
	Ambiance._cache = {}
	Ambiance._complet = false
	var lieux := Ambiance._cache_lieux
	Ambiance._cache_lieux = {}
	Ambiance._complet_lieux = false
	Ambiance._synthe = null
	var a := Ambiance.new()
	add_child(a)
	await get_tree().process_frame
	var en_cours := Ambiance._tache >= 0 and not a.pret
	a.free()
	var arrete := Ambiance._tache < 0
	var faits := Ambiance._cache.size()
	a = Ambiance.new()
	add_child(a)
	var t := 0
	while not a.pret and t < 600:
		await get_tree().process_frame
		OS.delay_msec(5)
		t += 1
	var repris := a.pret and Ambiance._cache.size() == sons.size()
	a.free()
	return [en_cours and arrete and faits < sons.size() and repris,
		"fermée pendant le calcul : %s, calcul arrêté à %d sons sur %d, terminé par la partie suivante : %s" % [en_cours and arrete, faits, sons.size(), repris]]


## Un générateur libéré pendant la lecture bloque le fil audio (voir FluxGenere) : aucun autre ne doit être créé.
func _test_flux_generes() -> Array:
	var fautifs: Array[String] = []
	var dossiers: Array[String] = ["res://scripts", "res://modules"]
	while not dossiers.is_empty():
		var d: String = dossiers.pop_back()
		for sous in DirAccess.get_directories_at(d):
			dossiers.append(d.path_join(sous))
		for f in DirAccess.get_files_at(d):
			var chemin := d.path_join(f)
			if f.ends_with(".gd") and f != "flux_genere.gd" and FileAccess.get_file_as_string(chemin).contains("AudioStreamGenerator.new("):
				fautifs.append(chemin)
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = FluxGenere.obtenir(22050.0, 0.08)
	add_child(lecteur)
	lecteur.play()
	var id := lecteur.stream.get_instance_id()
	lecteur.free()
	await _images(3)
	var vivant := is_instance_id_valid(id) and FluxGenere.obtenir(22050.0, 0.08).get_instance_id() == id
	return [fautifs.is_empty() and vivant, "générateur toujours là après la mort de son lecteur : %s ; créés hors de FluxGenere : %s" % [
		vivant, "aucun" if fautifs.is_empty() else ", ".join(fautifs)]]
