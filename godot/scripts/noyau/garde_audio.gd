extends Node
## Protège le jeu d'un défaut de Godot 4.7.2 (autoload « GardeAudio »). Quand le volume, le bus ou la position d'un son
## change, le moteur remplace les réglages de cette lecture, puis libère les anciens deux images plus tard, sans vérifier que
## le fil du son a fini de les lire. Si ce fil est interrompu à ce moment-là, il lit une mémoire déjà rendue : signal 11.
## Prendre puis rendre le verrou du son à chaque image garantit qu'aucun mélange ne dure plus d'une image : le fil ne peut
## plus tenir d'anciens réglages au moment où ils sont libérés. À retirer si une version de Godot corrige ce défaut.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # même en pause : l'ambiance continue


func _process(_delta: float) -> void:
	AudioServer.lock()
	AudioServer.unlock()
