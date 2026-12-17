class_name Jeu
extends Node3D
## Scène principale : assemble le monde (ciel, ville, garage), la voiture du joueur, la caméra, l'interface et les sons,
## et gère les modes (au volant / à pied), la qualité graphique et la sauvegarde.

const COULEURS_GAREES := [
	Color(0.7, 0.1, 0.1), Color(0.85, 0.85, 0.83), Color(0.1, 0.1, 0.12), Color(0.45, 0.5, 0.55),
	Color(0.2, 0.4, 0.25), Color(0.75, 0.6, 0.2),
]

var ciel: Ciel
var ville: Ville
var garage: Garage
var voiture: Voiture               ## la voiture du joueur
var voitures: Array[Voiture] = []  ## toutes les voitures (joueur, garées, clients)
var camera: CameraJeu
var hud: Hud
var ambiance: Ambiance
var mode := "volant"               ## "volant" ou "pieton"
var voiture_conduite: Voiture      ## voiture où se trouve le joueur (au volant)


func _ready() -> void:
	ciel = Ciel.new()
	ciel.name = "Ciel"
	add_child(ciel)
	ville = Ville.new()
	ville.name = "Ville"
	add_child(ville)
	garage = Garage.new()
	garage.name = "Garage"
	add_child(garage)
	# voiture du joueur : sur la voie de droite de la rue principale, cap à l'est
	voiture = _nouvelle_voiture(Color(0.13, 0.32, 0.62), Vector3(6.0, 0.0, Ville.VOIE), PI * 0.5)
	voiture.name = "VoitureJoueur"
	voiture.nom_affiche = "Votre compacte"
	_voitures_garees()
	camera = CameraJeu.new()
	camera.name = "Camera"
	add_child(camera)
	camera.current = true
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	ambiance = Ambiance.new()
	ambiance.name = "Ambiance"
	add_child(ambiance)
	monter(voiture)
	Reglages.change.connect(appliquer_qualite)
	appliquer_qualite()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _nouvelle_voiture(c: Color, pos: Vector3, cap: float) -> Voiture:
	var v := Voiture.new()
	v.couleur = c
	v.sol = ville.hauteur_sol
	add_child(v)
	v.placer(pos, cap)
	voitures.append(v)
	return v


## Quelques voitures garées le long du trottoir (elles se poussent si on les heurte).
func _voitures_garees() -> void:
	var s := Ville.STATIONNEMENT
	var places := [
		[Vector3(-30.0, 0, s), PI * 0.5], [Vector3(-45.0, 0, s), PI * 0.5], [Vector3(62.0, 0, s), PI * 0.5],
		[Vector3(-60.0, 0, -s), -PI * 0.5], [Vector3(70.0, 0, -s), -PI * 0.5], [Vector3(-s, 0, 40.0), 0.0],
	]
	for i in places.size():
		var v := _nouvelle_voiture(COULEURS_GAREES[i % COULEURS_GAREES.size()], places[i][0], places[i][1])
		v.name = "Garee%d" % i


## Le joueur prend le volant de la voiture v.
func monter(v: Voiture) -> void:
	mode = "volant"
	voiture_conduite = v
	v.pilote = true
	camera.voiture = v
	camera.changer_mode("poursuite" if camera.mode == "pieton" else camera.mode)


func appliquer_qualite() -> void:
	var q := Reglages.qualite
	ciel.regler_qualite(q)
	ville.regler_qualite(q)
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_2X if q >= 2 else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = 0.75 if q == 0 else 1.0
	vp.mesh_lod_threshold = 4.0 if q == 0 else 1.0


func _process(_delta: float) -> void:
	ciel.regler_heure(Etat.minute)
	ville.regler_nuit(ciel.nuit)
	ambiance.nuit = ciel.nuit
	ambiance.dedans = garage.contient(camera.global_position)
	for v in voitures:
		v.phares_allumes = ciel.nuit > 0.45 and (v.pilote or not v.commande_externe.is_empty())
	hud.regler_compteur(voiture_conduite if mode == "volant" else null)
	if mode == "volant":
		hud.regler_aide("%s %s %s %s : conduire · %s : frein à main · %s : vue · %s : klaxon · Échap : menu" % [
			Reglages.nom_touche("avancer"), Reglages.nom_touche("gauche"), Reglages.nom_touche("reculer"), Reglages.nom_touche("droite"),
			Reglages.nom_touche("frein_main"), Reglages.nom_touche("vue"), Reglages.nom_touche("klaxon")])


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("vue") and mode == "volant":
		camera.changer_mode("interieur" if camera.mode == "poursuite" else "poursuite")
