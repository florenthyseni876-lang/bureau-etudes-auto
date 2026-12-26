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


## Action « vue_atelier » (clic droit, croix haut à la manette) devant une pièce : vue rapprochée (js/46z).
func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("vue_atelier") and jeu and not get_tree().paused and VueAtelier.entrer(jeu, jeu.interactions.cible):
		get_viewport().set_input_as_handled()


## Au premier geste fait à pied, le joueur apprend que la vue rapprochée existe.
var _annonce_faite := false


func _annoncer_vue(it: Interactif) -> void:
	if _annonce_faite or it == null or not VueAtelier._est_piece(it):
		return
	_annonce_faite = true
	if not Interface.bloque_le_jeu():
		Interface.notifier("%s sur une pièce : vue rapprochée, pour travailler au curseur." % (Reglages.nom_touche("vue_atelier").left(1).to_upper() + Reglages.nom_touche("vue_atelier").substr(1)), "info")
