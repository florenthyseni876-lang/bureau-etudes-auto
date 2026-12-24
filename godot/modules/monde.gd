extends ModuleDomaine
## Module « monde » (lot 2) : portes des lieux de la ville, commandes de tous les ponts élévateurs, entrée et sortie
## des zones (événements « monde:entre_zone » / « monde:quitte_zone »). Logique : scripts/monde/acces_monde.gd.


func brancher() -> void:
	priorite = 10
	name = "ModuleMonde"
	var a := AccesMonde.new()
	a.name = "AccesMonde"
	a.jeu = jeu
	add_child(a)
	var r := ReservesGarages.new()
	r.name = "ReservesGarages"
	r.jeu = jeu
	add_child(r)
	var p := PersonnelLieux.new()
	p.name = "PersonnelLieux"
	p.jeu = jeu
	add_child(p)
