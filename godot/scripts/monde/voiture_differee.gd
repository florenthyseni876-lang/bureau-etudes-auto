class_name VoitureDifferee
extends Node
## Donne sa carrosserie à une voiture de décor sans bloquer l'image : si le modèle n'est pas prêt, il est calculé en tâche de fond et
## la voiture paraît quelques images plus tard ; une seule voiture par image. Le nœud attend dans la voiture et s'efface ensuite.

static var _image := -1          ## dernière image où une voiture a été bâtie

var _modele := ""
var _couleur := Color.WHITE


## Phares toujours éteints. `attendre` faux : tout de suite (chargement de la partie).
static func habiller(c: Carrosserie, modele: String, couleur: Color, attendre: bool = true) -> void:
	if Catalogues.voiture(modele).is_empty():
		modele = Carrosserie.MODELE_PAR_DEFAUT
	if not attendre:
		_batir(c, modele, couleur)
		return
	var v := VoitureDifferee.new()
	v.name = "Attente"
	v._modele = modele
	v._couleur = couleur
	v.add_to_group("voitures_differees")
	c.add_child(v)
	FabriqueVoitures.preparer(modele)


func _process(_delta: float) -> void:
	if _image == Engine.get_process_frames() or not FabriqueVoitures.est_en_cache(_modele):
		return
	_image = Engine.get_process_frames()
	set_process(false)
	remove_from_group("voitures_differees")
	_batir(get_parent() as Carrosserie, _modele, _couleur)
	queue_free()


static func _batir(c: Carrosserie, modele: String, couleur: Color) -> void:
	c.construire_modele(modele, couleur)
	for ph in c.phares:
		ph.visible = false
