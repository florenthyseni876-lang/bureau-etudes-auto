extends ModuleDomaine
## Module « gestes » (lot 4b) : branche les familles de gestes détaillés sur l'atelier (scripts/atelier/gestes/).
## Chaque famille hérite de GestesTravail et prend en charge un groupe de pièces (roues, freins et pneus ; filtres, batterie, bougies, courroies, embrayage…).


func _init() -> void:
	priorite = 55   # après l'atelier (50)


func brancher() -> void:
	name = "ModuleGestes"
	if jeu.atelier == null:
		return
	jeu.atelier.enregistrer_gestes(GestesFreins)
	jeu.atelier.enregistrer_gestes(GestesPieces)
	jeu.interactions.action_faite.connect(_annoncer_vue)


## Clic droit (ou croix haut à la manette) devant une pièce : vue rapprochée (js/46z).
func _unhandled_input(ev: InputEvent) -> void:
	var clic := ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and ev.is_pressed()
	var croix := ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_DPAD_UP and ev.is_pressed()
	if (clic or croix) and jeu and not get_tree().paused and VueAtelier.entrer(jeu, jeu.interactions.cible):
		get_viewport().set_input_as_handled()


## Au premier geste fait à pied, le joueur apprend que la vue rapprochée existe.
var _annonce_faite := false


func _annoncer_vue(it: Interactif) -> void:
	if _annonce_faite or it == null or not VueAtelier._est_piece(it):
		return
	_annonce_faite = true
	if not Interface.bloque_le_jeu():
		Interface.notifier("Clic droit sur une pièce : vue rapprochée, pour travailler à la souris.", "info")
