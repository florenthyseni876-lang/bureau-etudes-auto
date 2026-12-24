extends Node
## Quels modèles de voiture une image a-t-elle dû attendre ? VOITURES_ATTENDUES=1 godot --headless … res://tests/attendues.tscn
## Partie neuve, rien en cache : une minute à pied et en voiture dans la ville, un client, puis chaque région.

func _ready() -> void:
	var jeu: Jeu = load("res://scenes/jeu.tscn").instantiate()
	jeu.reprendre_sauvegarde = false
	get_tree().root.add_child.call_deferred(jeu)
	await get_tree().process_frame
	await get_tree().process_frame
	print("── chargé : ", FabriqueVoitures.attendus)
	FabriqueVoitures.attendus.clear()
	(jeu.get_meta("carriere") as Carriere).embaucher("apprenti")
	Partie.minute = 9.0 * 60.0
	jeu.atelier.prochain["garage1"] = 0.0
	for i in 1200:
		await get_tree().process_frame
	print("── vingt secondes : ", FabriqueVoitures.attendus)
	for z: String in ["concess_rd", "concess_pc", "concess", "usine1", "loge3", "concess2", "concess_bm", "concess_sp", "concess_val"]:
		FabriqueVoitures.attendus.clear()
		var q := Monde.zone(z)
		if not q.is_empty():
			jeu.pieton.placer(Vector3(float(q.x) + 30.0, 0.0, float(q.z) + 30.0), 0.0)
			for i in 240:
				await get_tree().process_frame
		print("── ", z, " : ", FabriqueVoitures.attendus)
	get_tree().quit()
