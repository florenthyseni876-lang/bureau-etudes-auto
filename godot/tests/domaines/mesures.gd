extends SuiteTests
## Mesures de temps de calcul : ce domaine passe seul, après les autres (DOMAINES_MESURES de outils/tests.sh), car des
## moteurs lancés en parallèle fausseraient le résultat.


func tests() -> Array:
	return [
		["Coût de la logique par image", _test_cout_logique],
	]


func _test_cout_logique() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-100.0, 0, Ville.VOIE), PI * 0.5)
	v.commande_externe = {"gaz": 0.6, "volant": 0.0}
	await _images(30)
	# temps réel mesuré autour des images (avec --fixed-fps, les moniteurs de temps de Godot ne sont pas fiables)
	var n := 300
	var debut := Time.get_ticks_usec()
	await _images(n)
	var ms_image := (Time.get_ticks_usec() - debut) / 1000.0 / n
	var memoire := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var ok := ms_image < 8.0
	return [ok, "%.2f ms par image pour toute la logique (scripts, physique, sons synthétisés ; budget 8 ms) ; mémoire %.0f Mo ; %d objets, %d nœuds" % [
		ms_image, memoire, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]]
