extends ModuleDomaine
## Module « regions » (lot 11) : autoroute, nationales, échangeurs et régions autour de la ville, construits à l'approche.
## Logique : scripts/regions/.


func brancher() -> void:
	priorite = 15
	name = "ModuleRegions"
	var r := Regions.new()
	r.name = "Regions"
	jeu.add_child(r)
	var t := TraficRegions.new()
	t.jeu = jeu
	jeu.add_child(t)
