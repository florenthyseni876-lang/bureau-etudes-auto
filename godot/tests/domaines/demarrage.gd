extends SuiteTests
## Écran de démarrage : le titre avant la lecture du jeu, une barre qui dit vrai, une fenêtre qui se ferme quand on veut.
## Chaque essai est un moteur à part (tests/demarrage.tscn) : ici, tout le jeu est déjà lu.

## Part de la barre où l'on ferme la fenêtre ; « fin » : jusqu'au menu.
const ESSAIS := ["fin", "0", "0.15", "0.4", "0.5", "0.62", "0.88", "0.97"]
const PARALLELE := 4
const LIMITE_MS := 120000


func tests() -> Array:
	return [["Titre avant la lecture du jeu, barre qui avance vraiment jusqu'au menu ; fenêtre fermée à tout moment sans rien laisser", _test_demarrage]]


func _test_demarrage() -> Array:
	var a_faire := ESSAIS.duplicate()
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
				if code != 0 or "SCRIPT ERROR" in texte or "handle_crash" in texte or "Resumed function" in texte or not "DEMARRAGE legere true" in texte \
						or not ("DEMARRAGE fini" if e.quand == "fin" else "DEMARRAGE ferme") in texte:
					erreurs.append("%s : code %d, %s" % [e.quand, code, texte.right(500)])
				if e.quand == "fin":
					fin = texte.get_slice("DEMARRAGE fini ", 1).get_slice("\n", 0)
			en_cours.erase(e)
		await get_tree().process_frame
		OS.delay_msec(20)
	var bon := fin.begins_with("jeu=Jeu pret=true menu=true 3d=true traite=true croissant=true") and int(fin.get_slice("pas=", 1)) > 40 and "La ville se construit" in fin
	return [bon and erreurs.is_empty(), "%s ; %d fermetures%s" % [fin, ESSAIS.size() - 1, ", toutes propres" if erreurs.is_empty() else " ; ERREURS : " + " | ".join(erreurs)]]


func _lire(e: Dictionary) -> void:
	var octets: PackedByteArray = e.octets
	for f: FileAccess in e.sorties:
		var bloc := f.get_buffer(4096)
		while not bloc.is_empty():
			octets.append_array(bloc)
			bloc = f.get_buffer(4096)
	e.octets = octets
