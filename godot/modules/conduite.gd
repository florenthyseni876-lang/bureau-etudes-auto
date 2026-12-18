extends ModuleDomaine
## Module « conduite » (lot 3) : ressenti de la voiture conduite (traces de pneus quand elle glisse, js/40s) et
## sensation de vitesse (lignes de vitesse et vignettage, js/40v).
## La physique, la boîte, le son et les pannes vivent dans Voiture (scripts/vehicule/).

var traces: TracesPneus
var lignes: LignesVitesse


func brancher() -> void:
	name = "ModuleConduite"
	traces = TracesPneus.new()
	jeu.add_child(traces)
	lignes = LignesVitesse.new()
	jeu.hud.add_child(lignes)
	jeu.hud.move_child(lignes, 0)   # sous les compteurs et les textes


func _process(delta: float) -> void:
	var v := 0.0
	if jeu.mode == "volant" and jeu.voiture_conduite and not get_tree().paused:
		v = absf(jeu.voiture_conduite.physique.u)
	lignes.regler(v, delta)


func _physics_process(delta: float) -> void:
	if jeu.mode == "volant" and jeu.voiture_conduite:
		traces.suivre(jeu.voiture_conduite, delta)
