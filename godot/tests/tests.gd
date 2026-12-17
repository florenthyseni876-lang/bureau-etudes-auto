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
	Etat.fichier = "user://tests_sauvegarde.json"   # jamais la vraie sauvegarde du joueur
	_lancer.call_deferred()


func _lancer() -> void:
	var tests := [
		["Accélération 0-100 km/h", _test_acceleration],
		["Freinage 100-0 km/h", _test_freinage],
		["Diamètre de braquage", _test_braquage],
		["Coût de la logique par image", _test_cout_logique],
		["Descendre, marcher, remonter (F)", _test_monter_descendre],
		["Entrer au garage et lever le pont (E)", _test_pont],
		["Vidange complète, du client au paiement", _test_vidange],
		["Sauvegarde et chargement", _test_sauvegarde],
		["Menu Échap et réglages", _test_menu],
	]
	# on peut ne lancer que certains tests : … res://tests/tests.tscn -- 7 8 (numéros dans la liste)
	var choix := OS.get_cmdline_user_args()
	if not choix.is_empty():
		var garde := []
		for n in choix:
			if n.is_valid_int() and int(n) >= 1 and int(n) <= tests.size():
				garde.append(tests[int(n) - 1])
		tests = garde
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
	# on libère la scène (voitures, sons synthétisés) avant de quitter : l'arrêt du moteur est plus sûr
	if jeu:
		jeu.queue_free()
		jeu = null
	await _images(5)
	get_tree().quit(1 if echecs > 0 else 0)


## Recharge une scène de jeu neuve (chaque test part du même état).
func _nouveau_jeu() -> void:
	if jeu:
		jeu.queue_free()
		await get_tree().process_frame
	Etat.depuis_dictionnaire({"argent": 150.0, "jour": 1, "minute": 600.0})
	jeu = JEU.instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF   # pas de client automatique pendant les tests (sauf celui qu'on fait venir)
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


# ═══════════ Vidange complète ═══════════

## Le piéton se place près d'un point et le vise.
func _viser(n: Node3D, distance: float = 1.2, decalage: Vector3 = Vector3(1, 0, 1)) -> void:
	var p := n.global_position
	var d := decalage.normalized() * distance
	jeu.pieton.placer(Vector3(p.x + d.x, 0.0, p.z + d.z), 0.0)
	await _images(2)
	jeu.pieton.regarder(p)
	await _images(3)


func _nom_cible() -> String:
	return jeu.interactions.cible.nom if jeu.interactions.cible else "(rien)"


## Vise un point, vérifie que l'action attendue est proposée, puis appuie (ou maintient) E.
func _geste(n: Node3D, nom_attendu: String, maintien: float = 0.0, journal: Array[String] = [], decalage := Vector3(1, 0, 1), distance := 1.2) -> bool:
	await _viser(n, distance, decalage)
	var cible := _nom_cible()
	if cible != nom_attendu:
		journal.append("cible « %s » au lieu de « %s »" % [cible, nom_attendu])
		return false
	var raison := jeu.interactions.cible.pourquoi_pas()
	if raison != "":
		journal.append("%s refusé : %s" % [nom_attendu, raison])
		return false
	if maintien > 0.0:
		await _maintenir("interagir", maintien + 0.1)
	else:
		await _appuyer("interagir")
	return true


## Conduit une voiture par commandes jusqu'à un point (marche avant), avec le pilote automatique du jeu.
func _conduire(v: Voiture, points: Array[Vector3]) -> void:
	var c := ConducteurAuto.new()
	jeu.add_child(c)
	c.vitesse_croisiere = 10.0
	c.vitesse_finale = 4.0
	c.precision = 0.3
	c.demarrer(v, points)
	var t := 0.0
	while c.voiture.commande_externe.size() > 0 and t < 30.0:
		await _images(1)
		t += 1.0 / 60.0
	c.queue_free()


func _test_vidange() -> Array:
	var a := jeu.atelier
	var g := jeu.garage
	var j: Array[String] = []
	var argent0 := Etat.argent
	# 1. le client arrive en voiture (pilote automatique), se gare, va au comptoir
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	await _appuyer("voiture")   # le joueur descend de sa propre voiture
	a.prochain_client = 0.0
	var t := 0.0
	while a.e.phase != "accueil" and t < 60.0:
		await _images(1)
		t += 1.0 / 60.0
	var vc := a.voiture_client
	if a.e.phase != "accueil":
		return [false, "le client n'est pas arrivé (phase %s)" % a.e.phase]
	var arrivee := "client garé dans la cour en %.0f s" % t
	while a.client.en_marche() and t < 90.0:
		await _images(1)
		t += 1.0 / 60.0
	# 2. comptoir : accepter
	if not await _geste(g.comptoir, "comptoir", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "comptoir : " + "; ".join(j)]
	if a.e.phase != "travail":
		return [false, "le travail n'a pas été accepté"]
	# 3. fournitures à l'étagère
	if not await _geste(g.etagere, "etagere", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "étagère : " + "; ".join(j)]
	# 4. monter dans la voiture du client et la conduire sur le pont
	jeu.pieton.placer(vc.global_position + vc.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	if jeu.voiture_conduite != vc:
		return [false, "impossible de monter dans la voiture du client"]
	var c := Garage.CENTRE_PONT
	await _conduire(vc, [Vector3(c.x + 1.2, 0, -17.0), Vector3(c.x, 0, c.z + 3.0), Vector3(c.x, 0, c.z + 0.1)])
	await _images(20)
	if g.pont.voiture_en_place() != vc:
		return [false, "voiture du client mal placée sur le pont (%.2f, %.2f)" % [vc.position.x - c.x, vc.position.z - c.z]]
	await _appuyer("voiture")
	# 5. lever le pont
	if not await _geste(g.pont.commande, "pont", 0.0, j, Vector3(1, 0, 0.6)):
		return [false, "pont : " + "; ".join(j)]
	await _images(int(6.0 * 60))
	if not g.pont.est_leve():
		return [false, "le pont n'est pas monté"]
	# 6. bac : le prendre, le poser sous le carter
	if not await _geste(g.rangement_bac, "bac:prendre", 0.0, j, Vector3(1, 0, 0)):
		return [false, "bac : " + "; ".join(j)]
	var sous: Node3D = a._sous_carter
	if not await _geste(sous, "bac:poser", 0.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bac : " + "; ".join(j)]
	# 7. bouchon de vidange (2 s au cliquet), l'huile coule 9 s
	var pv: Node3D = a._points["vidange"]
	var pf: Node3D = a._points["filtre"]
	if not await _geste(pv, "voiture:bouchon", 2.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bouchon : " + "; ".join(j)]
	if not a.e.coule:
		return [false, "l'huile ne coule pas après le bouchon"]
	# 8. pendant que ça coule : le filtre (dévisser 1,8 s, huiler 0,7 s, visser 1,3 s)
	for geste: float in [1.8, 0.7, 1.3]:
		if not await _geste(pf, "voiture:filtre", geste, j, Vector3(-1, 0, 0.3), 1.0):
			return [false, "filtre : " + "; ".join(j)]
	if a.e.filtre != "neuf":
		return [false, "filtre non remplacé (%s)" % a.e.filtre]
	t = 0.0
	while a.e.coule and t < 15.0:
		await _images(1)
		t += 1.0 / 60.0
	# 9. revisser le bouchon au couple, retirer et vider le bac
	if not await _geste(pv, "voiture:bouchon", 1.6, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bouchon (remontage) : " + "; ".join(j)]
	if not await _geste(sous, "bac:poser", 0.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "retrait du bac : " + "; ".join(j)]
	# 10. baisser le pont
	if not await _geste(g.pont.commande, "pont", 0.0, j, Vector3(1, 0, 0.6)):
		return [false, "pont (baisser) : " + "; ".join(j)]
	await _images(int(6.0 * 60))
	if g.pont.hauteur > 0.0:
		return [false, "le pont n'est pas redescendu"]
	# 11. capot, bouchon de remplissage, verser ≈ 4 l en maintenant E, jauge, refermer
	var pc: Node3D = a._points["capot"]
	var pr: Node3D = a._points["remplissage"]
	var pj: Node3D = a._points["jauge"]
	if not await _geste(pc, "voiture:capot", 0.0, j, Vector3(0, 0, -1), 1.4):
		return [false, "capot : " + "; ".join(j)]
	await _images(60)
	if not await _geste(pr, "voiture:remplissage", 0.5, j, Vector3(0.3, 0, -1), 0.9):
		return [false, "bouchon de remplissage : " + "; ".join(j)]
	await _viser(pr, 0.9, Vector3(0.3, 0, -1))
	if _nom_cible() != "voiture:verser":
		return [false, "on ne peut pas verser (cible %s)" % _nom_cible()]
	Input.action_press("interagir")
	t = 0.0
	while float(a.e.verse) < a.capacite and t < 15.0:
		await _images(1)
		t += 1.0 / 60.0
	Input.action_release("interagir")
	await _images(3)
	var verse := float(a.e.verse)
	if not await _geste(pj, "voiture:jauge", 0.0, j, Vector3(-0.3, 0, -1), 0.9):
		return [false, "jauge : " + "; ".join(j)]
	if not await _geste(pr, "voiture:remplissage", 0.5, j, Vector3(0.3, 0, -1), 0.9):
		return [false, "refermer le remplissage : " + "; ".join(j)]
	if not await _geste(pc, "voiture:capot", 0.0, j, Vector3(0, 0, -1), 1.4):
		return [false, "fermer le capot : " + "; ".join(j)]
	# 12. ramener la voiture dans la cour (marche arrière), descendre
	jeu.pieton.placer(vc.global_position + vc.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	vc.commande_externe = {"gaz": -0.5, "volant": 0.0}
	t = 0.0
	while vc.position.z < -12.5 and t < 20.0:
		await _images(1)
		t += 1.0 / 60.0
	vc.commande_externe = {"gaz": 0.6, "volant": 0.0}   # freine (en marche arrière, l'avant freine)
	await _images(40)
	vc.commande_externe = {}
	await _images(20)
	await _appuyer("voiture")
	# 13. rendre la voiture au comptoir et encaisser
	var manque := a.manque()
	if not await _geste(g.comptoir, "comptoir", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "rendre : " + "; ".join(j) + " (manque : %s)" % manque]
	var gain := Etat.argent - argent0
	var ok: bool = gain > 19.0 and a.e.phase == "depart"
	return [ok, "%s ; travail accepté au comptoir ; pont levé ; vidange, filtre, bouchon ; %s l versés ; jauge lue ; voiture rendue dans la cour : +%s (part 55 %% de 36,17 € + pourboire)" % [
		arrivee, String.num(verse, 2), Etat.euros(gain)]]


# ═══════════ Sauvegarde ═══════════

func _test_sauvegarde() -> Array:
	var fichier := "user://test_sauvegarde.json"
	var a := jeu.atelier
	# un travail en cours : client arrivé, accepté, voiture sur le pont levé, vidange faite à moitié
	a.faire_venir_client(true)
	await _images(5)
	a.accepter()
	a.voiture_client.placer(Garage.CENTRE_PONT, PI)
	await _images(5)
	jeu.garage.pont.regler_hauteur(PontElevateur.HAUT, a.voiture_client)
	a.e.fournitures = true
	a.e.bac = "pose"
	a.e.bouchon = "retire"
	a.e.vidange = 0.5
	a.e.coule = true
	Etat.argent = 321.5
	Etat.minute = 14.0 * 60.0 + 7.0
	Etat.jour = 3
	jeu.voiture.placer(Vector3(-40.0, 0, Ville.VOIE), PI * 0.5)
	var ok_ecrit := Etat.sauvegarder(fichier)
	# nouvelle partie : tout est remis à zéro, puis on recharge
	await _nouveau_jeu()
	var ok_lu := Etat.charger(fichier)
	await _images(5)
	var a2 := jeu.atelier
	var restaure := a2.voiture_client != null and jeu.garage.pont.voiture == a2.voiture_client and absf(jeu.garage.pont.hauteur - PontElevateur.HAUT) < 0.01
	var etat_ok: bool = a2.e.phase == "travail" and a2.e.bac == "pose" and a2.e.bouchon == "retire" and a2.e.fournitures
	var pos_ok := absf(jeu.voiture.position.x + 40.0) < 0.1
	var ok: bool = ok_ecrit and ok_lu and is_equal_approx(Etat.argent, 321.5) and Etat.jour == 3 and int(Etat.minute) == 847 and restaure and etat_ok and pos_ok
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))
	return [ok, "écrit : %s, relu : %s ; argent %s, jour %d, %s ; voiture du client sur le pont levé : %s ; état de la vidange : %s ; voiture du joueur replacée : %s" % [
		ok_ecrit, ok_lu, Etat.euros(Etat.argent), Etat.jour, Etat.heure_texte(), restaure, etat_ok, pos_ok]]


# ═══════════ Menu et réglages ═══════════

func _evenement_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var ev2 := InputEventAction.new()
	ev2.action = action
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await get_tree().process_frame


func _test_menu() -> Array:
	var qualite0 := Reglages.qualite
	await _evenement_action("menu")
	var en_pause := get_tree().paused and jeu.menu.ouvert
	# l'heure ne tourne pas en pause
	Etat.temps_fige = false
	var m0 := Etat.minute
	await get_tree().create_timer(0.3, true).timeout
	var fige := is_equal_approx(m0, Etat.minute)
	Etat.temps_fige = true
	# réglages : qualité basse (enregistrée dans user://reglages.cfg), touche « agir » déplacée sur R
	Reglages.modifier("qualite", 0)
	var cfg := ConfigFile.new()
	var lu := cfg.load(Reglages.FICHIER) == OK and int(cfg.get_value("affichage", "qualite", -1)) == 0
	var ombres_coupees := not jeu.ciel.soleil.shadow_enabled
	Reglages.changer_touche("interagir", KEY_R)
	var touche_r := false
	for ev in InputMap.action_get_events("interagir"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_R:
			touche_r = true
	Reglages.reinitialiser_touches()
	Reglages.modifier("qualite", qualite0)
	# lettres affichées : en AZERTY, les touches physiques W A S D s'appellent Z Q S D
	var dispo0 := Reglages.disposition
	Reglages.disposition = 1
	var azerty := "%s %s %s %s" % [Reglages.nom_touche("avancer"), Reglages.nom_touche("gauche"), Reglages.nom_touche("reculer"), Reglages.nom_touche("droite")]
	Reglages.disposition = dispo0
	# qualité Ultra (effets Forward+ appliqués selon le rendu) et compteur de performances avec F3
	Reglages.modifier("qualite", 3)
	var ultra := jeu.get_viewport().msaa_3d == Viewport.MSAA_4X and jeu.ciel.soleil.directional_shadow_max_distance == 140.0
	Reglages.modifier("qualite", qualite0)
	await _evenement_action("menu")
	var repris := not get_tree().paused and not jeu.menu.ouvert
	# F3 (menu fermé) : le compteur de performances apparaît et disparaît
	var perf0 := Reglages.afficher_performances
	Input.action_press("performances")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("performances")
	await get_tree().process_frame
	var f3 := Reglages.afficher_performances != perf0 and jeu.hud.panneau_perf.visible == Reglages.afficher_performances
	Reglages.modifier("afficher_performances", perf0)
	var ok: bool = en_pause and fige and lu and ombres_coupees and touche_r and repris and azerty == "Z Q S D" and ultra and f3
	return [ok, "Échap met en pause : %s ; heure figée : %s ; qualité basse enregistrée : %s, ombres coupées : %s ; touche « agir » sur R : %s ; Échap reprend : %s ; aide en AZERTY : « %s » ; qualité Ultra : %s ; F3 affiche les performances : %s" % [
		en_pause, fige, lu, ombres_coupees, touche_r, repris, azerty, ultra, f3]]
