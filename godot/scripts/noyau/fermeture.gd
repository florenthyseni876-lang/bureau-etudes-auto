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

## Groupe des nœuds dont `quitter()` est appelé avant tout le reste : finir les calculs peut prendre quelques secondes sur un petit
## processeur, et l'ami qui joue avec nous doit savoir tout de suite que l'on s'en va.
const EN_PREMIER := "quitter_en_premier"

const SONS_MAX := 1000      ## ms

static var en_cours := false


static func quitter(arbre: SceneTree, code := 0) -> void:
	if en_cours:
		return
	en_cours = true
	arbre.call_group(EN_PREMIER, "quitter")
	RenderingServer.render_loop_enabled = false
	if arbre.current_scene:
		arbre.current_scene.queue_free()
	for i in 2:
		await arbre.process_frame
	vider_les_taches()
	await _rendre_les_sons(arbre)
	arbre.quit(code)


## Un son arrêté n'est rendu que par le fil audio, à son prochain tour ; quitter avant laissait ses lectures en mémoire (projet minimal :
## 6 fermetures sur 100). On compte donc ses tours plutôt qu'un temps fixe : sur une machine chargée, 0,2 s n'y suffisait pas.
## SONS_MAX au plus (carte son muette ou débranchée).
static func _rendre_les_sons(arbre: SceneTree) -> void:
	var limite := Time.get_ticks_msec() + SONS_MAX
	var avant := AudioServer.get_time_since_last_mix()
	var tours := 0
	while tours < 2 and Time.get_ticks_msec() < limite:
		await arbre.process_frame
		var depuis := AudioServer.get_time_since_last_mix()
		if depuis < avant:
			tours += 1
		avant = depuis


## Attend que toutes les tâches de fond déjà demandées aient commencé (file d'attente : premier arrivé, premier servi) ; une
## seconde fois pour celles qu'elles auraient elles-mêmes demandées.
static func vider_les_taches() -> void:
	for i in 2:
		WorkerThreadPool.wait_for_task_completion(WorkerThreadPool.add_task(func() -> void: pass, false, "Fermeture"))
