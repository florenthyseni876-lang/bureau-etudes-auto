extends SceneTree
## Lancé dans un moteur à part par le test « Quitter » du noyau : quitte avec 12 tâches de fond en attente.

func _initialize() -> void:
	for i in 12:
		WorkerThreadPool.add_task(OS.delay_msec.bind(3), false)
	Fermeture.quitter(self, 7)
