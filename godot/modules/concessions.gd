extends ModuleDomaine
## Module « concessions » : voitures neuves exposées, vendeurs, voitures à viser (scripts/carriere/vitrines.gd).


func _init() -> void:
	priorite = 77   # après la carrière (60)


func brancher() -> void:
	name = "ModuleConcessions"
	var v := Vitrines.new()
	v.name = "Vitrines"
	v.jeu = jeu
	v.carriere = jeu.get_meta("carriere")
	jeu.add_child(v)
