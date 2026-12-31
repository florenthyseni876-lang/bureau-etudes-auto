class_name Chandelles
extends PontElevateur
## Emplacement de la cour du studio (js/43) : pas de pont élévateur, un cric rouleur et quatre chandelles. Il se commande
## comme un pont (lever, baisser, voiture en place), mais la voiture ne monte qu'à 45 cm : on travaille couché dessous.
## Les chandelles ne se voient que si le joueur en possède (`equipe`) ; le marquage jaune au sol est celui de la cour.

const HAUT_CHANDELLES := 0.45

var equipe := false
var _pieds: Array[Node3D] = []
var _cric: Node3D


func _ready() -> void:
	set_meta("haut", HAUT_CHANDELLES)
	var acier := Outils3D.materiau(Color(0.75, 0.12, 0.1), 0.5, 0.4)
	var tete := Outils3D.materiau(Color(0.2, 0.2, 0.22), 0.6, 0.6)
	for sx: float in [0.7, -0.7]:
		for sz: float in [0.75, -0.75]:
			var p := Node3D.new()
			p.position = Vector3(sx, 0, sz)
			add_child(p)
			Outils3D.boite(p, Vector3(0.26, 0.04, 0.26), Vector3(0, 0.02, 0), acier)
			Outils3D.cylindre(p, 0.035, 1.0, Vector3.ZERO, acier, 8).name = "Colonne"
			Outils3D.boite(p, Vector3(0.12, 0.05, 0.12), Vector3.ZERO, tete).name = "Tete"
			_pieds.append(p)
	_cric = Node3D.new()
	_cric.position = Vector3(0, 0, -2.6)
	add_child(_cric)
	Outils3D.boite(_cric, Vector3(0.36, 0.14, 0.7), Vector3(0, 0.09, 0), acier)
	Outils3D.cylindre(_cric, 0.025, 1.1, Vector3(0, 0.45, -0.55), tete, 6).rotation.x = 0.9
	commande = Node3D.new()
	commande.name = "Commande"
	commande.position = Vector3(1.2, 0.5, -1.8)
	add_child(commande)
	_appliquer()


func lever() -> bool:
	if raison_lever() != "" and voiture == null:
		return false
	voiture = voiture_en_place()
	cible = HAUT_CHANDELLES
	return true


func est_leve() -> bool:
	return hauteur > HAUT_CHANDELLES - 0.02 and not en_mouvement()


func _appliquer() -> void:
	super._appliquer()
	# sous les longerons, la tête au contact : la colonne à crémaillère suit la voiture
	for i in _pieds.size():
		var p := _pieds[i]
		p.visible = equipe and hauteur > 0.05
		if not p.visible:
			continue
		if _appuis.size() == 4:
			p.position = Vector3(_appuis[i].x, 0, _appuis[i].z)
		var haut := hauteur + (_appuis[i].y if _appuis.size() == 4 else 0.15) - 0.05
		var colonne := p.get_node("Colonne") as Node3D
		colonne.scale.y = haut
		colonne.position.y = haut * 0.5
		(p.get_node("Tete") as Node3D).position.y = haut + 0.025
	if _cric:
		_cric.visible = equipe
