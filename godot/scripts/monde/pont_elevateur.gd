class_name PontElevateur
extends Node3D
## Pont élévateur à deux colonnes : quatre bras pivotants viennent sous les points de levage de la voiture,
## les chariots montent le long des colonnes (moteur hydraulique audible) jusqu'à 1,75 m : on passe alors dessous.
##
## Règles : la voiture doit être centrée entre les colonnes (±45 cm en travers, ±70 cm en long), dans l'axe (±17°),
## arrêtée, sans personne à bord. D'autres systèmes peuvent interdire de baisser (bac de vidange resté dessous…)
## en ajoutant une fonction à `bloqueurs_baisser` (renvoie la raison, ou "" si rien n'empêche).

signal mouvement_fini(hauteur: float)

const HAUT := 1.75
const VITESSE := 0.32          ## m/s (≈ 5,5 s pour monter)
const ECART_COLONNES := 3.7
const LONG_BRAS := 1.63

var couleur := Color(0.12, 0.3, 0.6)   ## colonnes (couleur du garage, js/45c : lift)
var hauteur := 0.0
var cible := 0.0
var voiture: Voiture            ## voiture posée sur les bras (pendant la levée)
var voitures: Callable          ## → Array[Voiture] : les voitures du monde, pour savoir laquelle est en place
var bloqueurs_baisser: Array[Callable] = []
var commande: Node3D            ## boîtier de commande (point d'interaction)
var son: Bruitages

var _chariots: Array[Node3D] = []
var _bras: Array[Node3D] = []   ## pivots des bras : [col. gauche avant, col. gauche arrière, col. droite avant, col. droite arrière]
var _deploiement := 0.0         ## 0 = bras repliés le long de l'axe, 1 = bras sous la voiture


func _ready() -> void:
	var mat_colonne := Outils3D.materiau(couleur, 0.45, 0.3)
	var mat_bras := Outils3D.materiau(Color(0.2, 0.22, 0.25), 0.5, 0.6)
	var mat_tampon := Outils3D.materiau(Color(0.08, 0.08, 0.08), 0.9)
	var mat_jaune := Outils3D.materiau(Color(0.95, 0.72, 0.1), 0.6)
	var murs := Node3D.new()
	murs.name = "CollisionsPont"
	add_child(murs)
	for i in 2:
		var x := (ECART_COLONNES * 0.5) * (1.0 if i == 0 else -1.0)
		var col := Outils3D.boite(self, Vector3(0.32, 4.0, 0.42), Vector3(x, 2.0, 0), mat_colonne)
		col.name = "Colonne%d" % i
		Outils3D.boite(self, Vector3(0.6, 0.02, 0.7), Vector3(x, 0.01, 0), mat_jaune)   # semelle
		Outils3D.mur(murs, Vector3(0.36, 4.0, 0.46), Vector3(x, 2.0, 0))
		var chariot := Node3D.new()
		chariot.name = "Chariot%d" % i
		chariot.position = Vector3(x - signf(x) * 0.22, 0.0, 0)
		add_child(chariot)
		Outils3D.boite(chariot, Vector3(0.14, 0.45, 0.36), Vector3(0, 0.3, 0), mat_bras)
		_chariots.append(chariot)
		for j in 2:
			var pivot := Node3D.new()
			pivot.position = Vector3(0, 0.12, 0.12 * (1.0 if j == 0 else -1.0))
			chariot.add_child(pivot)
			var bras := Outils3D.boite(pivot, Vector3(0.12, 0.08, LONG_BRAS), Vector3(0, 0, LONG_BRAS * 0.5), mat_bras)
			bras.name = "Bras"
			var tampon := Outils3D.cylindre(pivot, 0.07, 0.06, Vector3(0, 0.07, LONG_BRAS - 0.05), mat_tampon, 12)
			tampon.name = "Tampon"
			_bras.append(pivot)
			Outils3D.fusionner(pivot)
	# moteur hydraulique au pied de la colonne gauche, boîtier de commande dessus
	Outils3D.boite(self, Vector3(0.3, 0.5, 0.3), Vector3(ECART_COLONNES * 0.5 + 0.35, 0.25, 0.3), Outils3D.materiau(Color(0.3, 0.32, 0.35), 0.5, 0.5))
	commande = Node3D.new()
	commande.name = "Commande"
	commande.position = Vector3(ECART_COLONNES * 0.5 + 0.2, 1.35, 0.32)
	add_child(commande)
	Outils3D.boite(commande, Vector3(0.1, 0.32, 0.2), Vector3.ZERO, Outils3D.materiau(Color(0.85, 0.85, 0.82), 0.5))
	Outils3D.boite(commande, Vector3(0.03, 0.06, 0.06), Vector3(0.06, 0.07, 0), Outils3D.materiau(Color(0.1, 0.7, 0.2), 0.4, 0.0, 0.8))
	Outils3D.boite(commande, Vector3(0.03, 0.06, 0.06), Vector3(0.06, -0.06, 0), Outils3D.materiau(Color(0.85, 0.1, 0.1), 0.4, 0.0, 0.8))
	_placer_bras()
	# colonnes, semelles, moteur et boîtier : fixes, fondus en quelques maillages (les chariots et les bras bougent)
	Outils3D.fusionner(self, _chariots)


## La voiture correctement placée entre les colonnes (ou null).
func voiture_en_place() -> Voiture:
	if voiture:
		return voiture
	if not voitures.is_valid():
		return null
	for v: Voiture in voitures.call():
		if absf(v.global_position.x - global_position.x) + absf(v.global_position.z - global_position.z) > 2.0:
			continue                  # tous les ponts de la ville posent la question à chaque image
		var local := global_transform.affine_inverse() * v.global_position
		var axe := absf(wrapf(v.physique.ry - global_rotation.y, -PI * 0.5, PI * 0.5))
		if absf(local.x) < 0.45 and absf(local.z) < 0.7 and axe < 0.3:
			return v
	return null


## Le pont baissé sur lequel ou devant lequel se trouve cette voiture, dans n'importe quel garage (ou null).
static func proche(v: Voiture) -> PontElevateur:
	var pres: PontElevateur = null
	var d := 6.0
	for g: Variant in Garage.par_zone.values():
		if not is_instance_valid(g):
			continue
		for p: PontElevateur in (g as Garage).ponts:
			var e := p.global_position.distance_to(v.global_position)
			if e < d and p.hauteur <= 0.0:
				var local := p.global_transform.affine_inverse() * v.global_position
				if absf(local.x) < 2.5 and absf(local.z) < 5.0:
					pres = p
					d = e
	return pres


## Ce qu'il faut faire pour placer cette voiture (« reculez de 1,2 m »), du point de vue du conducteur ; vide si elle est en place.
func conseils(v: Voiture) -> Array[String]:
	var avant := Vector2(sin(v.physique.ry), cos(v.physique.ry))
	var vers_centre := Vector2(global_position.x - v.global_position.x, global_position.z - v.global_position.z)
	var long := vers_centre.dot(avant)
	var lat := vers_centre.dot(Vector2(avant.y, -avant.x))   # > 0 : le centre est à gauche de la voiture
	var l: Array[String] = []
	if absf(wrapf(v.physique.ry - global_rotation.y, -PI * 0.5, PI * 0.5)) > 0.3:
		l.append("redressez la voiture dans l'axe")
	if absf(lat) > 0.45:
		l.append("décalez-vous vers la %s (%s m)" % ["gauche" if lat > 0 else "droite", String.num(absf(lat), 1).replace(".", ",")])
	if absf(long) > 0.7:
		l.append(("avancez encore de %s m" if long > 0.0 else "reculez de %s m") % String.num(absf(long), 1).replace(".", ","))
	return l


## Raison qui empêche de lever (vide si c'est possible).
func raison_lever() -> String:
	var v := voiture_en_place()
	if v == null:
		return "Amenez une voiture entre les colonnes, centrée sur le marquage jaune."
	if v.pilote:
		return "Descendez de la voiture avant de la lever."
	if v.vitesse_kmh() > 0.5:
		return "Attendez que la voiture soit arrêtée."
	return ""


func raison_baisser() -> String:
	for b in bloqueurs_baisser:
		var r := str(b.call())
		if r != "":
			return r
	return ""


func en_mouvement() -> bool:
	return absf(hauteur - cible) > 0.001


func est_leve() -> bool:
	return hauteur > HAUT - 0.02 and not en_mouvement()


func lever() -> bool:
	if raison_lever() != "" and voiture == null:
		return false
	voiture = voiture_en_place()
	cible = HAUT
	return true


func baisser() -> bool:
	if raison_baisser() != "":
		return false
	cible = 0.0
	return true


## Monte ou baisse instantanément (chargement d'une sauvegarde, tests).
func regler_hauteur(h: float, v: Voiture) -> void:
	voiture = v
	hauteur = h
	cible = h
	_deploiement = 1.0 if v else 0.0
	_appliquer()


func _physics_process(delta: float) -> void:
	# les bras se déploient sous une voiture en place, se replient sinon
	var en_place := voiture_en_place() != null
	var d_cible := 1.0 if (en_place or hauteur > 0.01) else 0.0
	_deploiement = move_toward(_deploiement, d_cible, delta * 1.5)
	if en_mouvement() and (_deploiement > 0.99 or cible < hauteur):
		hauteur = move_toward(hauteur, cible, VITESSE * delta)
		if son:
			son.continu("pont")
		if not en_mouvement():
			hauteur = cible
			if son:
				son.continu("")
			if hauteur <= 0.001 and voiture:
				voiture.hauteur_imposee = NAN
				voiture = null
			mouvement_fini.emit(hauteur)
	_appliquer()


func _appliquer() -> void:
	for c in _chariots:
		c.position.y = hauteur
	_placer_bras()
	if voiture:
		voiture.hauteur_imposee = hauteur if hauteur > 0.0005 else NAN
		if hauteur > 0.0005:
			# la voiture est tenue par les bras : elle ne bouge plus
			voiture.physique.u = 0.0
			voiture.physique.w = 0.0
			voiture.physique.r = 0.0


func _placer_bras() -> void:
	# repliés : le long de l'axe (vers l'avant ou l'arrière) ; déployés : à 45° vers les points de levage
	for i in _bras.size():
		var gauche := i < 2
		var vers_avant := i % 2 == 0
		var replie := 0.0 if vers_avant else PI
		var deploye := (PI * 0.25) * (-1.0 if gauche else 1.0)
		if not vers_avant:
			deploye = PI + (PI * 0.25) * (1.0 if gauche else -1.0)
		_bras[i].rotation.y = lerp_angle(replie, deploye, _deploiement)
