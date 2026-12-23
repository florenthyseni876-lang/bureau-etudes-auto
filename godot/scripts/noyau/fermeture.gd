class_name Fermeture
extends RefCounted
## Seule façon de quitter le jeu : `Fermeture.quitter(get_tree())`. Ne jamais appeler SceneTree.quit() ailleurs.
##
## Défaut de Godot 4.7.2 : si des tâches de fond attendent encore leur tour (WorkerThreadPool, priorité basse) quand le moteur
## s'arrête, un fil réveillé trop tôt n'est jamais compté comme libre et le programme ne se ferme plus. Ces tâches sont les
## nôtres (voitures, sons, relief) et celles du moteur : il compile en fond les matériaux qui viennent d'apparaître
## (d'où un blocage seulement dans certaines vues). Projet minimal : 12 tâches en attente, 25 blocages sur 25 ; file vidée
## avant de quitter, 0 sur 25.
## On ferme donc la partie (elle interrompt ses calculs), on arrête le rendu (plus de matériau à compiler), on laisse la file se
## vider, puis on quitte.

static var en_cours := false


static func quitter(arbre: SceneTree, code := 0) -> void:
	if en_cours:
		return
	en_cours = true
	RenderingServer.render_loop_enabled = false
	if arbre.current_scene:
		arbre.current_scene.queue_free()
	for i in 2:
		await arbre.process_frame
	vider_les_taches()
	arbre.quit(code)


## Attend que toutes les tâches de fond déjà demandées aient commencé (file d'attente : premier arrivé, premier servi) ; une
## seconde fois pour celles qu'elles auraient elles-mêmes demandées.
static func vider_les_taches() -> void:
	for i in 2:
		WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass, false, "Fermeture"))
