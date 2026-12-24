extends SceneTree
## Lancé dans un moteur à part par le test « Quitter » du noyau : quitte avec 12 tâches de fond en attente. Crée d'abord le fichier
## reçu en argument (après « -- ») : le test ne surveille que la fermeture, pas le démarrage, bien plus long.

func _initialize() -> void:
	for i in 12:
		WorkerThreadPool.add_task(OS.delay_msec.bind(3), false)
	for chemin in OS.get_cmdline_user_args():
		FileAccess.open(chemin, FileAccess.WRITE).close()
	Fermeture.quitter(self, 7)
