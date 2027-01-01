extends Node
## Charge le jeu avant le script de la longue séance, comme l'écran de démarrage : lu le premier, ce script nomme des classes qui se citent en
## rond, et le moteur (4.7.2) en garde une vingtaine d'objets à la fermeture. Rien de tel dans le jeu (contrôle des exports).

func _ready() -> void:
	var jeu: Resource = load("res://scenes/jeu.tscn")
	var n := Node.new()
	n.name = "LongueSeance"
	n.set_script(load("res://tests/longue_seance.gd"))
	n.set_meta("jeu", jeu)
	add_child(n)
