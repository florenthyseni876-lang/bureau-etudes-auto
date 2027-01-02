class_name Partenaire
extends Node
## Pilote le deuxième joueur d'un test à deux (second_joueur.gd, dans un moteur à part) :
##   var b := Partenaire.new(); add_child(b); await b.lancer()
##   await b.dire("rejoindre", ["127.0.0.1", code, "Tom"])        → la réponse
##   await b.attendre(func(d): return d.etat == "a_deux")         → son état (second_joueur.lire), ou {} si rien en 20 s
##   b.tuer()                                                      coupure brutale

var pid := -1
var scene := "res://tests/cadre/second_joueur.tscn"
var moteur: Array[String] = []          ## options en plus pour le moteur
var options: Array[String] = []         ## options en plus pour la scène
var _serveur := TCPServer.new()
var _fil: StreamPeerTCP
var _recu := ""


func lancer() -> bool:
	_serveur.listen(0, "127.0.0.1")
	pid = OS.create_process(OS.get_executable_path(), ["--headless", "--audio-driver", "Dummy", "--path", ProjectSettings.globalize_path("res://"),
		"--max-fps", "60"] + moteur + [scene, "--", "--pilote=%d" % _serveur.get_local_port()] + options)
	var fin := Time.get_ticks_msec() + 90000
	while not _serveur.is_connection_available():
		if Time.get_ticks_msec() > fin:
			return false
		await get_tree().process_frame
	_fil = _serveur.take_connection()
	_serveur.stop()
	return await dire("lire") != null


func dire(ordre: String, arguments: Array = []) -> Variant:
	_fil.put_data((JSON.stringify([ordre] + arguments) + "\n").to_utf8_buffer())
	var fin := Time.get_ticks_msec() + 20000
	while not _recu.contains("\n"):
		_fil.poll()
		if Time.get_ticks_msec() > fin or _fil.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return null
		var n := _fil.get_available_bytes()
		if n > 0:
			_recu += _fil.get_utf8_string(n)
		await get_tree().process_frame
	var ligne := _recu.get_slice("\n", 0)
	_recu = _recu.substr(ligne.length() + 1)
	return JSON.parse_string(ligne)


## Vrai tant qu'il faut attendre : `secondes` de temps réel ET de temps de jeu (60 images par seconde), car une machine chargée fait
## tourner le jeu au ralenti ; quatre fois plus de temps réel au maximum.
static func patience(secondes: float) -> Callable:
	var debut := Time.get_ticks_msec()
	var image := Engine.get_process_frames()
	return func() -> bool:
		var reel := (Time.get_ticks_msec() - debut) / 1000.0
		return reel < secondes or (reel < secondes * 4.0 and Engine.get_process_frames() - image < secondes * 60.0)


func attendre(condition: Callable, secondes := 20.0) -> Dictionary:
	var encore := patience(secondes)
	while encore.call():
		var d: Variant = await dire("lire")
		if d is Dictionary and condition.call(d):
			return d
	return {}


func vivant() -> bool:
	if pid > 0 and not OS.is_process_running(pid):
		pid = -1                                # une fois fini, le système ne le connaît plus : ne plus demander
	return pid > 0


func tuer() -> void:
	if vivant():
		OS.kill(pid)
		pid = -1


func _exit_tree() -> void:
	tuer()
