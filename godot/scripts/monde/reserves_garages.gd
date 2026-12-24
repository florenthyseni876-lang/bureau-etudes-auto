class_name ReservesGarages
extends Node
## Garde les rayonnages de chaque garage à soi d'accord avec le niveau de sa réserve (Patron) : achat, chargement d'une partie,
## garage construit à l'approche, vente.

var jeu: Jeu
var _t := 0.0


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		verifier()


func verifier() -> void:
	var car := jeu.get_meta("carriere") as Carriere if jeu.has_meta("carriere") else null
	if car == null:
		return
	for zid: String in Garage.par_zone:
		var g: Garage = Garage.par_zone[zid]
		if not is_instance_valid(g) or not g.construit:
			continue
		var n := 0
		if (car.patron.etat.g as Dictionary).has(zid) and car.patron.mine(zid):
			n = int(car.patron.etat.g[zid].get("niv", 0))
		var r := g.get_node_or_null("ReserveAgrandie") as ReserveGarage
		if n == (r.niveau if r else 0):
			continue
		if r:
			g.remove_child(r)
			r.queue_free()
		if n > 0:
			ReserveGarage.poser(g, n)
