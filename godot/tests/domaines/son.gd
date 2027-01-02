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
		["Sons générés : le générateur survit à son lecteur", _test_flux_generes],
		["Moteurs : quatre calculés au plus, les plus proches ; douze voitures ne coûtent pas plus que quatre, une voiture qui approche s'entend", _test_moteurs_proches],
		["Moteur : un ralenti s'entend (harmoniques), dedans comme dehors ; klaxon sans claquement ; un choc s'entend, puis s'éteint", _test_timbre],
		["Pause : la ville continue plus bas, se tait dans le Bureau d'études ; un seul limiteur à la sortie", _test_pause_et_limiteur],
		["Portes du bus : un souffle à l'ouverture, un à la fermeture, un seul flux en plus ; rien au-delà de 20 m", _test_souffle_bus],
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


## Recommencer ou quitter dans les premières secondes : le calcul s'arrête avec la partie et la suivante le reprend.
func _test_fermeture_pendant_calcul() -> Array:
	await _attendre_sons()
	var sons := Ambiance._cache
	Ambiance._cache = {}
	Ambiance._complet = false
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
