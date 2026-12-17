extends SceneTree
## Test rapide de la physique seule (sans scène) :
##   godot --headless --path godot --script res://tests/test_physique.gd

const FICHE := preload("res://scripts/vehicule/fiche_compacte.gd")


func _init() -> void:
	var p := PhysiqueVoiture.creer(FICHE.FICHE)
	var perf := p.performances()
	print("0-100 km/h : %.1f s · 0-50 : %.1f s · vmax : %.0f km/h" % [perf.t100, perf.t50, perf.vmax])
	print("Rayon au pas (5 km/h) : %.2f m" % p.simuler_rayon(5.0 / 3.6))
	print("Freinage 100-0 : %.1f m" % p.simuler_freinage(100.0 / 3.6))
	quit(0)
