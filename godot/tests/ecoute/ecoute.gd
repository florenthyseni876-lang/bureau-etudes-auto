extends SuiteTests
## Banc d'écoute : enregistre la sortie du jeu (bus Master, avant le volume général) dans des situations types, en temps réel.
## Lancé par outils/ecoute.sh, qui en fait un tableau (niveaux, spectre, coupures). Jamais avec --fixed-fps : le son suit l'horloge.

const GABARITS := [["petite citadine 3 cylindres", "c1"], ["compacte diesel", "golf4"], ["fourgon diesel", "trafic3"], ["grande berline V6 diesel", "a6c8"],
	["coupé V8", "mustang"], ["supersportive V10", "huracan"], ["électrique", "zoe"]]

var _prise: AudioEffectCapture
var _sortie := ""
var _seulement := ""


func tests() -> Array:
	return [["Écoute", _tout]]


func _tout() -> Array:
	_sortie = OS.get_environment("ECOUTE")
	_seulement = OS.get_environment("SITUATIONS")
	_prise = AudioEffectCapture.new()
	_prise.buffer_length = 30.0
	AudioServer.add_bus_effect(0, _prise)
	while not jeu.ambiance.pret:
		await get_tree().process_frame
	for nom: String in ["moteurs", "conduite", "ville", "garage", "bruitages", "police", "chocs", "bus", "pause"]:
		if _seulement == "" or nom in _seulement.split(","):
			await call("_" + nom)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	return [true, ""]


func _temps(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


## Enregistre `s` secondes ; `pendant` est appelé au début.
func _prendre(nom: String, s: float, pendant := Callable()) -> void:
	_prise.clear_buffer()
	var sauts := _sauts()
	if pendant.is_valid():
		pendant.call()
	await _temps(s)
	var n := mini(_prise.get_frames_available(), int(s * AudioServer.get_mix_rate()))
	var b := _prise.get_buffer(n)
	var f := FileAccess.open(_sortie.path_join(nom + ".f32"), FileAccess.WRITE)
	f.store_buffer(b.to_byte_array())
	f.close()
	print("## ", nom, " ", n, " sauts ", _sauts() - sauts, " perdus ", _prise.get_discarded_frames())


func _sauts() -> int:
	var t := 0
	for l: SonMoteur in jeu.find_children("*", "SonMoteur", true, false):
		if l._lecture:
			t += l._lecture.get_skips()
	return t


func _silence_ambiance(oui: bool) -> void:
	AudioServer.set_bus_mute(jeu.ambiance.bus_ambiance, oui)


func _moteurs() -> void:
	_silence_ambiance(true)
	var v := jeu.voiture
	v.placer(Vector3(0, 0, 210), 0.0)
	jeu.monter(v)
	for g: Array in GABARITS:
		v.changer_modele(g[1])
		v.set_physics_process(false)
		v.set_process(false)
		var s := v.son
		s.du_joueur = true
		s.actif = true
		for vue: String in ["poursuite", "interieur"]:
			jeu.camera.changer_mode(vue)
			for regime: String in ["ralenti", "plein"]:
				s.rpm = v.physique.gmp.ralenti if regime == "ralenti" else v.physique.gmp.rouge * 0.95
				s.charge = 0.0 if regime == "ralenti" else 1.0
				s.vitesse = 0.0 if regime == "ralenti" else 30.0
				await _temps(1.6)
				await _prendre("moteur_%s_%s_%s" % [g[1], regime, vue], 3.0)
	v.set_physics_process(true)
	v.set_process(true)
	v.changer_modele("golf4")
	_silence_ambiance(false)


## Vraie accélération, du départ arrêté à la limite, avec les passages ; puis klaxon, freinage.
func _conduite() -> void:
	var v := jeu.voiture
	for m: String in ["golf4", "mustang"]:
		for vue: String in ["poursuite", "interieur"]:
			v.changer_modele(m)
			v.placer(Vector3(-130, 0, 3.2), PI * 0.5)
			if jeu.mode != "volant":
				jeu.monter(v)
			jeu.camera.changer_mode(vue)
			await _temps(1.5)
			Input.action_press("avancer")
			await _prendre("acceleration_%s_%s" % [m, vue], 7.0)
			Input.action_release("avancer")
			Input.action_press("frein_main")
			await _prendre("frein_main_%s_%s" % [m, vue], 2.5)
			Input.action_release("frein_main")
			await _temps(1.5)
	Input.action_press("klaxon")
	await _prendre("klaxon", 1.5, func() -> void: get_tree().create_timer(0.7).timeout.connect(func() -> void: Input.action_release("klaxon")))
	await _temps(1.0)


func _ville() -> void:
	if jeu.mode == "volant":
		jeu.voiture.physique.u = 0.0
		jeu.voiture.placer(Vector3(-40, 0, 9), PI * 0.5)
		jeu.descendre()
	var c := jeu.get_node("Circulation") as Circulation
	c.imposer_densite()
	c.vider()
	for cas: Array in [["rue_jour", 11.0], ["rue_nuit", 23.5]]:
		Partie.minute = cas[1] * 60.0
		jeu.pieton.placer(Vector3(30, 0.15, 9), 0.0)
		await _temps(7.0)
		await _prendre(cas[0], 14.0)
	c.imposer_densite(0, 0)
	c.vider()
	Partie.minute = 660.0
	await Regions.instance.preparer_autour(300, 437, true)
	jeu.voiture.placer(Vector3(300, 0, 437.85), PI * 0.5)
	jeu.monter(jeu.voiture)
	for vue: String in ["poursuite", "interieur"]:
		jeu.voiture.placer(Vector3(300, 0, 437.85), PI * 0.5)
		jeu.camera.changer_mode(vue)
		jeu.voiture.physique.u = 33.0
		Input.action_press("avancer", 0.5)
		await _temps(2.5)
		await _prendre("autoroute_" + vue, 6.0)
		Input.action_release("avancer")
	jeu.voiture.physique.u = 0.0
	jeu.voiture.placer(Vector3(-40, 0, 9), PI * 0.5)
	jeu.descendre()


func _garage() -> void:
	Partie.minute = 660.0
	jeu.pieton.placer(Vector3(-72, 0.05, 24), 0.0)
	await _temps(7.0)
	await _prendre("garage_ambiance", 14.0)
	for s: String in ["cliquet", "vis", "verse", "pont"]:
		await _prendre("garage_" + s, 3.0, func() -> void:
			jeu.bruitages.continu(s)
			get_tree().create_timer(2.0).timeout.connect(func() -> void: jeu.bruitages.continu("")))


func _bruitages() -> void:
	_silence_ambiance(true)
	await _temps(0.5)
	for s: String in Bruitages.DUREES:
		await _prendre("bruit_" + s, 1.3, func() -> void: jeu.bruitages.jouer(s))
	_silence_ambiance(false)


func _police() -> void:
	jeu.pieton.placer(Vector3(30, 0.15, 9), 0.0)
	var p := jeu.get_node("Police") as Police
	p.auto = false
	p.active = true
	var l: Array[UnitePolice] = []
	for x: float in [20.0, 0.0]:
		var u := p.nouvelle(Vector2(x, 3.2), PI * 0.5, "patrouille")
		u.lumieres = true
		u.sirene = true
		l.append(u)
	var s := p.find_children("*", "SirenePolice", true, false)
	await _temps(2.0)
	await _prendre("police_a_pied", 5.0)
	if s.is_empty():
		print("## pas de sirene")
	# tout à la fois : V8 pied au plancher, klaxon, deux sirènes contre soi ; la sortie ne doit pas saturer
	var v := jeu.voiture
	v.changer_modele("mustang")
	v.placer(Vector3(10, 0, 3.2), PI * 0.5)
	jeu.monter(v)
	v.set_physics_process(false)
	v.set_process(false)
	v.son.du_joueur = true
	v.son.actif = true
	v.son.rpm = 6500.0
	v.son.charge = 1.0
	v.son.klaxon = true
	jeu.camera.changer_mode("interieur")
	await _temps(1.5)
	await _prendre("tout_ensemble", 4.0)
	v.son.klaxon = false
	v.set_physics_process(true)
	v.set_process(true)
	jeu.descendre()
	p.reinitialiser()
	await _temps(1.0)


func _chocs() -> void:
	_silence_ambiance(true)
	var v := jeu.voiture
	v.placer(Vector3(-60, 0, 30), 0.0)
	jeu.monter(v)
	await _temps(1.0)
	for d: float in [3.0, 12.0]:
		await _prendre("choc_%d" % d, 1.5, func() -> void:
			if v.son.has_method("choquer"):
				v.son.choquer(d))
	jeu.descendre()
	_silence_ambiance(false)


func _bus() -> void:
	Partie.minute = 660.0
	var c := jeu.get_node("Circulation") as Circulation
	c.bus.impose = 0
	c.vider()
	c.imposer_densite(0, 0)
	c.bus.impose = 1
	jeu.pieton.placer(Vector3(44.0, 0.15, 9.5), 0.0)
	_silence_ambiance(true)
	var b := c.bus.poser(1, c.bus.lignes[1].projeter(Vector2(10.0, 3.2), 3.0))
	while not b.a_l_arret:
		await get_tree().process_frame
	_silence_ambiance(false)
	var souffle := c.bus.get_node_or_null("Souffle") as AudioStreamPlayer3D
	if souffle:
		souffle.bus = &"Master"
	while b.ouvre:
		await get_tree().process_frame
		if b.t < 0.6:
			_silence_ambiance(true)
			await _prendre("bus_ferme", 1.5)
	_silence_ambiance(false)
	c.bus.impose = 0
	c.vider()


func _pause() -> void:
	jeu.voiture.placer(Vector3(-40, 0, 9), PI * 0.5)
	jeu.monter(jeu.voiture)
	await _temps(2.0)
	await _prendre("pause_entree", 3.0, func() -> void: get_tree().create_timer(1.0, true).timeout.connect(func() -> void: get_tree().paused = true))
	await _temps(1.0)
	await _prendre("menu_pause", 8.0)
	await _prendre("pause_sortie", 3.0, func() -> void: get_tree().create_timer(1.0, true).timeout.connect(func() -> void: get_tree().paused = false))
