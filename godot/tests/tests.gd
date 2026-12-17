extends Node
## Tests automatiques du prototype, sans intervention : la scène du jeu est chargée et pilotée (commandes de la voiture,
## actions simulées du joueur), les résultats sont mesurés et comparés à des bornes plausibles.
##
## Lancement (sans fenêtre, aussi vite que possible : 1 image = 1/60 s simulée) :
##   godot --headless --path godot --fixed-fps 60 res://tests/tests.tscn
## ou simplement : godot/outils/tests.sh
## Code de sortie 0 si tout passe, 1 sinon. Résumé dans la console et dans godot/tests/resultats.txt.

const JEU := preload("res://scenes/jeu.tscn")

var jeu: Jeu
var resultats: Array[String] = []
var echecs := 0


func _ready() -> void:
	Etat.temps_fige = true
	_lancer.call_deferred()


func _lancer() -> void:
	var tests := [
		["Accélération 0-100 km/h", _test_acceleration],
		["Freinage 100-0 km/h", _test_freinage],
		["Diamètre de braquage", _test_braquage],
		["Coût de la logique par image", _test_cout_logique],
		["Descendre, marcher, remonter (F)", _test_monter_descendre],
		["Entrer au garage et lever le pont (E)", _test_pont],
	]
	if has_method("_tests_suivants"):
		tests.append_array(call("_tests_suivants"))
	for t: Array in tests:
		await _nouveau_jeu()
		var debut := Time.get_ticks_msec()
		var res: Array = await (t[1] as Callable).call()
		var ok: bool = res[0]
		var ligne := "%s %s : %s (%.1f s)" % ["OK   " if ok else "ÉCHEC", t[0], res[1], (Time.get_ticks_msec() - debut) / 1000.0]
		print(ligne)
		resultats.append(ligne)
		if not ok:
			echecs += 1
	var bilan := "%d test(s), %d échec(s)" % [tests.size(), echecs]
	print(bilan)
	resultats.append(bilan)
	var f := FileAccess.open("res://tests/resultats.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(resultats) + "\n")
		f.close()
	get_tree().quit(1 if echecs > 0 else 0)


## Recharge une scène de jeu neuve (chaque test part du même état).
func _nouveau_jeu() -> void:
	if jeu:
		jeu.queue_free()
		await get_tree().process_frame
	Etat.depuis_dictionnaire({"argent": 150.0, "jour": 1, "minute": 600.0})
	jeu = JEU.instantiate()
	add_child(jeu)
	await _images(3)


func _images(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# ═══════════ Conduite ═══════════

## Pied au plancher sur la rue principale : chronomètre 0-100 km/h dans la vraie scène (physique, boîte, collisions).
func _test_acceleration() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	v.commande_externe = {"gaz": 1.0, "volant": 0.0}
	var t := 0.0
	var t50 := -1.0
	while v.vitesse_kmh() < 100.0 and t < 30.0:
		await _images(1)
		t += 1.0 / 60.0
		if t50 < 0.0 and v.vitesse_kmh() >= 50.0:
			t50 = t
	var ecart_voie := absf(v.position.z - Ville.VOIE)
	var ok := t > 7.0 and t < 12.0 and ecart_voie < 0.5
	return [ok, "0-50 en %.1f s, 0-100 en %.1f s (attendu 7 à 12 s ; une compacte de 125 ch fait ≈ 9 s), écart de trajectoire %.2f m" % [t50, t, ecart_voie]]


func _test_freinage() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	v.physique.u = 100.0 / 3.6
	v.commande_externe = {"gaz": -1.0, "volant": 0.0}
	var depart := v.position.x
	var t := 0.0
	while v.physique.u > 0.05 and t < 10.0:
		await _images(1)
		t += 1.0 / 60.0
	var d := v.position.x - depart
	var ok := d > 34.0 and d < 50.0
	return [ok, "100-0 km/h en %.1f m et %.1f s (attendu 34 à 50 m)" % [d, t]]


## Volant à fond à 10 km/h, hors des rues (espace dégagé) : diamètre du cercle décrit par le centre de la voiture
## et diamètre « entre trottoirs » (roue avant extérieure), comme sur les fiches techniques.
func _test_braquage() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-60.0, 0, 140.0), PI * 0.5)
	v.physique.u = 10.0 / 3.6
	v.commande_externe = {"gaz": 0.0, "volant": -1.0}
	var points: Array[Vector2] = []
	var t := 0.0
	while t < 14.0:
		v.commande_externe.gaz = 0.25 if v.vitesse_kmh() < 10.0 else 0.0
		await _images(1)
		t += 1.0 / 60.0
		if t > 4.0:
			points.append(Vector2(v.position.x, v.position.z))
	var diametre := 0.0
	for i in range(0, points.size(), 4):
		for j in range(i + 1, points.size(), 4):
			diametre = maxf(diametre, points[i].distance_to(points[j]))
	# roue avant extérieure : centre de l'essieu arrière sur un rayon R_ar, roue avant à (R_ar + voie/2, empattement)
	var p := v.physique
	var r_centre := diametre * 0.5
	var r_ar := sqrt(maxf(0.0, r_centre * r_centre - p.b * p.b))
	var r_ext := Vector2(r_ar + v.carrosserie.voie * 0.5 + 0.1, p.WB).length()
	var ok := r_ext * 2.0 > 10.0 and r_ext * 2.0 < 11.8
	return [ok, "cercle du centre de la voiture : %.1f m de diamètre ; entre trottoirs (roue avant extérieure) : %.1f m (attendu 10 à 11,8 m ; constructeur ≈ 10,9 m)" % [diametre, r_ext * 2.0]]


## Temps de calcul de la logique (scripts, physique, sons synthétisés) par image, sans rendu (--headless) :
## voiture conduite dans la rue, voitures garées, ambiance. Le rendu se mesure à part (captures/performances.txt).
func _test_cout_logique() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-100.0, 0, Ville.VOIE), PI * 0.5)
	v.commande_externe = {"gaz": 0.6, "volant": 0.0}
	await _images(30)
	# temps réel mesuré autour des images (avec --fixed-fps, les moniteurs de temps de Godot ne sont pas fiables)
	var n := 300
	var debut := Time.get_ticks_usec()
	await _images(n)
	var ms_image := (Time.get_ticks_usec() - debut) / 1000.0 / n
	var memoire := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var ok := ms_image < 8.0
	return [ok, "%.2f ms par image pour toute la logique (scripts, physique, sons synthétisés ; budget 8 ms) ; mémoire %.0f Mo ; %d objets, %d nœuds" % [
		ms_image, memoire, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]]


# ═══════════ À pied, garage, pont ═══════════

## Appuie sur une action pendant une image (comme une vraie touche).
func _appuyer(action: String) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame


func _maintenir(action: String, secondes: float) -> void:
	Input.action_press(action)
	await _images(int(secondes * 60.0))
	Input.action_release(action)
	await get_tree().process_frame


func _test_monter_descendre() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(31.0, 0, -12.0), PI)
	await _images(5)
	await _appuyer("voiture")
	if jeu.mode != "pieton":
		return [false, "F n'a pas fait descendre le joueur"]
	var sortie := jeu.pieton.global_position
	var ecart_portiere := Vector2(sortie.x - v.position.x, sortie.z - v.position.z).length()
	# marche 1 s vers l'avant (dos à la voiture : on s'éloigne), puis demi-tour et retour
	jeu.pieton.regarder(sortie + (sortie - v.position) * Vector3(1, 0, 1) + Vector3(0, 1.65, 0))
	jeu.pieton.commande_externe = {"avant": 1.0}
	await _images(60)
	jeu.pieton.commande_externe = {}
	await _images(10)
	var marche := Vector2(jeu.pieton.global_position.x - sortie.x, jeu.pieton.global_position.z - sortie.z).length()
	jeu.pieton.commande_externe = {"avant": -1.0}
	await _images(60)
	jeu.pieton.commande_externe = {}
	await _images(10)
	var proche := jeu.voiture_proche() == v
	await _appuyer("voiture")
	var remonte := jeu.mode == "volant" and jeu.voiture_conduite == v
	var ok := ecart_portiere > 1.0 and ecart_portiere < 2.0 and marche > 2.7 and marche < 3.6 and proche and remonte
	return [ok, "sortie côté conducteur à %.2f m du centre ; 1 s de marche = %.2f m (3,3 m/s attendus) ; voiture proposée : %s ; remonté : %s" % [
		ecart_portiere, marche, "oui" if proche else "non", "oui" if remonte else "non"]]


## La voiture entre au garage par la grande porte (pilotée, en ligne droite), s'arrête sur le pont ;
## le joueur descend, vise la commande du pont, appuie sur E ; le pont monte ; on vérifie qu'on passe dessous.
func _test_pont() -> Array:
	var v := jeu.voiture
	var pont := jeu.garage.pont
	v.placer(Vector3(Garage.CENTRE_PONT.x, 0, -8.0), PI)
	# avance au pas, freine quand le centre de la voiture arrive au centre du pont
	v.commande_externe = {"gaz": 0.25, "volant": 0.0}
	var t := 0.0
	while v.position.z > Garage.CENTRE_PONT.z + 0.45 and t < 20.0:
		v.commande_externe.gaz = 0.25 if v.vitesse_kmh() < 8.0 else 0.0
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {"gaz": -0.5, "volant": 0.0}
	while v.vitesse_kmh() > 0.1 and t < 25.0:
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {}
	await _images(10)
	var ecart := Vector2(v.position.x - Garage.CENTRE_PONT.x, v.position.z - Garage.CENTRE_PONT.z)
	if pont.voiture_en_place() != v:
		return [false, "voiture mal placée sur le pont (écart %.2f, %.2f m)" % [ecart.x, ecart.y]]
	await _appuyer("voiture")
	# aller devant la commande et la viser
	jeu.pieton.placer(pont.commande.global_position + Vector3(0.9, -pont.commande.global_position.y, 0.6), 0.0)
	jeu.pieton.regarder(pont.commande.global_position)
	await _images(3)
	var vise := jeu.interactions.cible != null and jeu.interactions.cible.nom == "pont"
	await _appuyer("interagir")
	var t_montee := 0.0
	while not pont.est_leve() and t_montee < 12.0:
		await _images(1)
		t_montee += 1.0 / 60.0
	var hauteur_voiture := v.position.y
	# le joueur peut-il se tenir sous la voiture ?
	var bloque := jeu.pieton.test_move(Transform3D(Basis(), Vector3(v.position.x + 1.2, 0.0, v.position.z)), Vector3(-1.2, 0, 0))
	# on redescend
	await _appuyer("interagir")
	var t_descente := 0.0
	await _images(2)
	while pont.en_mouvement() and t_descente < 12.0:
		await _images(1)
		t_descente += 1.0 / 60.0
	await _images(30)   # la voiture se repose sur ses roues
	var ok := vise and pont.hauteur == 0.0 and hauteur_voiture > 1.7 and not bloque and t_montee < 7.0 and absf(v.position.y) < 0.01
	return [ok, "voiture posée à %.2f / %.2f m du centre du pont ; commande visée : %s ; montée à %.2f m en %.1f s ; passage dessous : %s ; redescendue en %.1f s" % [
		ecart.x, ecart.y, "oui" if vise else "non", hauteur_voiture, t_montee, "libre" if not bloque else "bloqué", t_descente]]
