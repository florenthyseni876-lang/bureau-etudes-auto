extends SuiteTests
## Écran de démarrage : le titre avant la lecture du jeu, une barre qui dit vrai, une fenêtre qui se ferme quand on veut.
## Chaque essai est un moteur à part (tests/demarrage.tscn) : ici, tout le jeu est déjà lu.

## Part de la barre où l'on ferme la fenêtre ; « fin » : jusqu'au menu. « n-… » : pareil, à la nouvelle partie demandée ensuite.
const ESSAIS := ["fin", "0", "0.15", "0.4", "0.5", "0.62", "0.88", "0.97"]
const NOUVELLE := ["n-fin", "n-0", "n-0.05", "n-0.3", "n-0.6", "n-0.9"]
## Le moteur s'arrête de lui-même après tant d'images (--quit-after), sans passer par Fermeture : pendant la lecture, puis partie bâtie.
## La règle des 300 images se vérifie sur la version exportée, seule sur la machine (outils/exporter.sh) ; ici d'autres moteurs tournent
## en même temps et la lecture peut durer dix fois plus : la dernière coupure laisse 30 s.
const COUPURES := ["5", "40", "900"]
const PARALLELE := 4
const LIMITE_MS := 120000


func tests() -> Array:
	return [["Moteur arrêté net pendant la lecture ou partie bâtie : rien de perdu, partie prête", _test_coupures],
		["Titre avant la lecture du jeu, barre qui avance vraiment jusqu'au menu ; fenêtre fermée à tout moment sans rien laisser", _test_demarrage],
		["Nouvelle partie par le même écran : l'ancienne libérée et rangée, rien d'enregistré si l'on ferme avant la fin", _test_nouvelle]]


func _test_demarrage() -> Array:
	var r := await _lancer(ESSAIS)
	var fin: String = r[0]
	var erreurs: Array = r[1]
	var bon := fin.begins_with("jeu=Jeu pret=true menu=true 3d=true traite=true croissant=true") and int(fin.get_slice("pas=", 1)) > 40 and "La ville se construit" in fin
	return [bon and erreurs.is_empty(), "%s ; %d fermetures%s" % [fin, ESSAIS.size() - 1, ", toutes propres" if erreurs.is_empty() else " ; ERREURS : " + " | ".join(erreurs)]]


func _test_nouvelle() -> Array:
	var r := await _lancer(NOUVELLE)
	var fin: String = r[0]
	var erreurs: Array = r[1]
	var bon := fin.begins_with("jeu=Jeu pret=true menu=false 3d=true traite=true croissant=true argent=300 parties=1 ") and "textes=Nouvelle partie…/La ville se construit" in fin
	return [bon and erreurs.is_empty(), "%s ; %d fermetures%s" % [fin, NOUVELLE.size() - 1, ", toutes propres" if erreurs.is_empty() else " ; ERREURS : " + " | ".join(erreurs)]]


## [ligne finale de l'essai « fin », erreurs]
func _lancer(essais: Array) -> Array:
	var a_faire := essais.duplicate()
	var en_cours: Array[Dictionary] = []
	var erreurs: Array[String] = []
	var fin := ""
	while not a_faire.is_empty() or not en_cours.is_empty():
		while en_cours.size() < PARALLELE and not a_faire.is_empty():
			var quand: String = a_faire.pop_front()
			var p := OS.execute_with_pipe(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
				"--audio-driver", "Dummy", "res://tests/demarrage.tscn", "--", quand]), false)
			en_cours.append({"quand": quand, "sorties": [p.stdio, p.stderr], "octets": PackedByteArray(), "pid": p.pid, "debut": Time.get_ticks_msec()})
		for e: Dictionary in en_cours.duplicate():
			_lire(e)
			var vit := OS.is_process_running(e.pid)
			if vit and Time.get_ticks_msec() - int(e.debut) < LIMITE_MS:
				continue
			if vit:
				OS.kill(e.pid)
				erreurs.append("%s : ne se ferme pas" % e.quand)
			else:
				_lire(e)
				var texte := (e.octets as PackedByteArray).get_string_from_utf8()
				var code := OS.get_process_exit_code(e.pid)
				var jusqu_au_bout: bool = e.quand.ends_with("fin")
				# fermée avant la fin, une nouvelle partie n'écrit rien ; l'ancienne, rangée à côté, ne revient pas non plus
				if e.quand.begins_with("n-") and not "DEMARRAGE après fermeture %s" % jusqu_au_bout in texte:
					erreurs.append("%s : partie mal enregistrée" % e.quand)
				if code != 0 or "SCRIPT ERROR" in texte or "handle_crash" in texte or "Resumed function" in texte or not "DEMARRAGE legere true" in texte \
						or not ("DEMARRAGE fini" if jusqu_au_bout else "DEMARRAGE ferme") in texte:
					erreurs.append("%s : code %d, %s" % [e.quand, code, texte.right(500)])
				if jusqu_au_bout:
					fin = texte.get_slice("DEMARRAGE fini ", 1).get_slice("\n", 0)
			en_cours.erase(e)
		await get_tree().process_frame
		OS.delay_msec(20)
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("tests_demarrage_"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	return [fin, erreurs]


func _test_coupures() -> Array:
	var en_cours: Array[Dictionary] = []
	for n: String in COUPURES:
		var p := OS.execute_with_pipe(OS.get_executable_path(), PackedStringArray(["--headless", "--verbose", "--path", ProjectSettings.globalize_path("res://"), "--quit-after", n,
			"--audio-driver", "Dummy", "res://tests/demarrage.tscn", "--", "libre"]), false)
		en_cours.append({"n": n, "sorties": [p.stdio, p.stderr], "octets": PackedByteArray(), "pid": p.pid})
	var debut := Time.get_ticks_msec()
	while en_cours.any(func(e: Dictionary) -> bool: return OS.is_process_running(e.pid)) and Time.get_ticks_msec() - debut < LIMITE_MS:
		for e in en_cours:
			_lire(e)
		await get_tree().process_frame
		OS.delay_msec(20)
	var bilan: Array[String] = []
	var bon := true
	for e in en_cours:
		if OS.is_process_running(e.pid):
			OS.kill(e.pid)
			bon = false
			bilan.append("%s images : ne se ferme pas" % e.n)
			continue
		_lire(e)
		var mal: Array[String] = []
		var pret := false
		for l: String in (e.octets as PackedByteArray).get_string_from_utf8().split("\n"):
			pret = pret or "— prêt en" in l
			# les générateurs de son sont gardés exprès jusqu'au bout (FluxGenere)
			if "ERROR" in l or "handle_crash" in l or ("Leaked instance:" in l and not "AudioStreamGenerator:" in l):
				mal.append(l.left(120))
		if OS.get_process_exit_code(e.pid) != 0 or not mal.is_empty() or pret != (e.n == "900"):
			bon = false
		bilan.append("%s images : prête %s, code %d, %d défaut(s) %s" % [e.n, pret, OS.get_process_exit_code(e.pid), mal.size(), " | ".join(mal.slice(0, 3))])
	return [bon, " ; ".join(bilan)]


func _lire(e: Dictionary) -> void:
	var octets: PackedByteArray = e.octets
	for f: FileAccess in e.sorties:
		var bloc := f.get_buffer(4096)
		while not bloc.is_empty():
			octets.append_array(bloc)
			bloc = f.get_buffer(4096)
	e.octets = octets
