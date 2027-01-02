extends Node
## Longue séance de jeu automatique (outils/longue_seance.sh) : 30 jours de carrière d'affilée, puis 40 trimestres de constructeur, dans
## une seule ouverture du jeu, avec circulation, police, clients, employés, tuning, enregistrement automatique et rechargements.
## Relève chaque jour objets, nœuds, nœuds orphelins, mémoire, temps par image. Cherche ce que les tests courts ne voient pas : ce qui
## s'accumule, ce qui ralentit, ce qu'un rechargement perd. Code de sortie 1 si une limite est dépassée.
##   godot … res://tests/longue_seance.tscn -- [--jours=30] [--trimestres=40] [--vie=cumul]
## cumul : dès le premier jour, deux garages à soi avec leur équipe (Garage du Coin et garage du Port) et un emploi chez Ventoux ; une ligne
## « argent » par jour en plus. Un jour sur sept, on travaille au Port.
## ingenieur : les mêmes garages, mais l'emploi est au Centre technique : une mission remise vers 11 h, puis « Finir la journée », chaque jour.

const F := "user://longue_seance.json"
const PAS := 6.0                    ## minutes de jeu ajoutées à chaque image

var jeu: Jeu
var car: Carriere
var fautes: Array[String] = []
var releves: Array[Dictionary] = []
var temps: Array[float] = []
var calme := 0.0                  ## ms par image à l'allure normale
var compte := {"continu": 0, "rendues": 0, "tuning": 0, "ecrans": 0, "km": 0.0}
var action := ""                     ## ce que fait la séance, pour savoir d'où vient une image longue
var pires := {}                     ## action → [pire image (ms), nombre d'images de plus de 50 ms]
var _avant := 0
var cumul := false
var ingenieur := false
var _voiture_rendue: EntrepriseBE      ## projet remis à chaque mission
var _rendues := {}                  ## jour en cours : qui a rendu combien de voitures, clients partis
var _evenements: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Sauvegarde.fichier = F
	_derouler.call_deferred()


func _effacer() -> void:
	for f: String in [F, ConstructeurBE.fichier]:
		for x: String in ["", ".bak"]:
			if FileAccess.file_exists(f + x):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f + x))


func _option(nom: String, defaut: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % nom):
			return int(a.get_slice("=", 1))
	return defaut


func _process(_delta: float) -> void:
	var t := Time.get_ticks_usec()
	if _avant > 0:
		var ms := (t - _avant) / 1000.0
		temps.append(ms)
		if ms > 50.0:
			var p: Array = pires.get_or_add(action, [0.0, 0])
			p[0] = maxf(p[0], ms)
			p[1] += 1
			if ms > 100.0 and (action in ["au garage", "rouler en ville"] or "--details" in OS.get_cmdline_user_args()):
				print("  image de %.0f ms · %s · jour %d %s · juste avant : %s" % [ms, action, Partie.jour, Partie.heure_texte(), ", ".join(_evenements)])
	_evenements.clear()
	_avant = t


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _derouler() -> void:
	seed(12)
	Panneau.immediat = false                 # les écrans se bâtissent au fil des images, comme pour le joueur
	Partie.depuis_dictionnaire({"argent": 3000.0, "jour": 1, "minute": 480.0})
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	# après le jeu : nommée la première, cette classe fait garder au moteur, à la fermeture, les scripts qui se citent en rond (20 objets)
	ConstructeurBE.fichier = "user://longue_seance_constructeur.json"
	_effacer()
	await _images(5)
	jeu.reprendre_sauvegarde = true          # l'enregistrement automatique travaille comme dans le vrai jeu
	car = jeu.get_meta("carriere")
	_ecouter(func(nom: String, _d: Dictionary) -> void: _evenements.append(nom))
	for k: String in ReglesAtelier.competences() + ["preparation"]:
		jeu.atelier.xp[k] = 2000.0
	jeu.atelier.reputation = 60.0
	car.embaucher("meca")
	ingenieur = "--vie=ingenieur" in OS.get_cmdline_user_args()
	cumul = ingenieur or "--vie=cumul" in OS.get_cmdline_user_args()
	if cumul:
		_deux_garages()
	var debut := Time.get_ticks_msec()
	for j in range(_option("premier", 1) - 1, _option("jours", 30)):
		await _une_journee(j)
		await _au_calme()
		if (j + 1) % 5 == 0:
			await _recharger()
		_relever("jour %d" % (j + 1))
	_plus_gros()
	print("CARRIÈRE : %s en %.0f s" % [compte, (Time.get_ticks_msec() - debut) / 1000.0])
	_juger("carrière", 13)                    # à partir du jour où l'équipe est là : la même vie jusqu'au bout
	releves.clear()
	await _constructeur(_option("trimestres", 40))
	_juger("constructeur", 4)
	for a: String in pires:
		print("  images longues · %-26s pire %4.0f ms, %d au-dessus de 50 ms" % [a, pires[a][0], pires[a][1]])
	print("LONGUE SÉANCE : %s" % ("rien à signaler" if fautes.is_empty() else "%d point(s)\n · %s" % [fautes.size(), "\n · ".join(fautes)]))
	_effacer()
	for c in _oreilles:                       # une fonction anonyme branchée sur un nœud permanent retient ce script, et ceux qu'il nomme, à la fermeture
		Partie.evenement.disconnect(c)
	_oreilles.clear()
	print("BLOCAGES : %d voiture(s) posée(s) de force par leur pilote" % ConducteurAuto.poses_de_force)
	Fermeture.quitter(get_tree(), 0 if fautes.is_empty() else 1)


# ═══════════ Une journée ═══════════

const PORT := "garage9"

var _oreilles: Array[Callable] = []

func _ecouter(quoi: Callable) -> void:
	_oreilles.append(quoi)
	Partie.evenement.connect(quoi)


func _deux_garages() -> void:
	Partie.argent = 40000.0
	car.c.coin = true
	car.c.dipl["cap"] = 1
	car.immo.s.owned[PORT] = {"mode": "achat", "since": 1, "paidTo": 1, "credit": false}
	for z: String in ["garage1", PORT]:
		Societe.op(car.societe(z), 15000.0, "Apport", "cap")
		for i in 2:
			car.employes.G(z).cv.append(ReglesEmployes.cv(car.employes.rnd, z, "mecanicien", 0.5, "cvl%s%d" % [z, i], 1))
			car.employes.embaucher(z, "cvl%s%d" % [z, i], 2100.0)
		car.patron.suivre_courantes(z, 1, 3)
	car.embaucher("ventoux")
	car.immo.maj_monde()
	_ecouter(func(nom: String, d: Dictionary) -> void:
		if nom in ["atelier:voiture_rendue", "atelier:voiture_equipe", "atelier:client_parti"]:
			var k: String = nom.get_slice(":", 1) + " " + str(d.get("zone", (d.get("ordre", {}) as Dictionary).get("zone", "")))
			_rendues[k] = int(_rendues.get(k, 0)) + 1)


func _journee_d_ingenieur(j: int) -> void:
	if car.c.emp != "ing":
		car.embaucher("ing")
		car.c.grade_jour = Partie.jour
	await _rouler(j)
	var z := Monde.zone("bureau")
	jeu.descendre()
	jeu.pieton.placer(Vector3(z.porte.x, 0, z.porte.y), 0.0)
	action = "au Centre, le matin"
	while Partie.minute < 660.0:
		Partie.minute += PAS
		await _images(3)
	# une fenêtre ouverte arrête l'heure
	await _ouvrir_un_ecran(j)
	var p := MissionsBE.centre(car)
	var m0 := Partie.minute
	await _images(60)
	if Partie.minute != m0:
		fautes.append("jour %d : l'heure a tourné de %.2f min derrière la fenêtre du Centre" % [j + 1, Partie.minute - m0])
	if not p.appuyer("Demander une mission"):
		fautes.append("jour %d : pas de mission au Centre" % (j + 1))
	_fermer()
	if _voiture_rendue == null:
		_voiture_rendue = LibreBE.new({})
	if car.c.mission is Dictionary:
		MissionsBE.soumettre(car, _voiture_rendue)
		car.c.mission = null                  # refusée : il l'abandonne
	action = "finir la journée"
	var police := jeu.get_node("Police") as Police
	if police.affaire:                        # la voiture lancée à fond ce matin : pas de bouton tant qu'on nous cherche, c'est voulu
		compte.police = int(compte.get("police", 0)) + 1
		police.reinitialiser()
	p = MissionsBE.centre(car)
	if p.appuyer("Finir la journée"):
		for i in 30000:
			await _images(1)
			if police.affaire:                # un témoin de ce matin a appelé : le passage s'arrête, on règle cela et on reprend
				compte.police = int(compte.get("police", 0)) + 1
				await _images(3)
				police.reinitialiser()
				_fermer()
				await _images(3)
				MissionsBE.centre(car).appuyer("Finir la journée")
			if Partie.minute >= FinDeJournee.SOIR and Interface.panneau_actif() and Interface.panneau_actif().titre.begins_with("Il est"):
				break
		compte.passages = int(compte.get("passages", 0)) + 1
	else:
		fautes.append("jour %d : pas de bouton « Finir la journée » à %s" % [j + 1, "%s, mode %s, police %s, mission %s, du jour %s, réveil à deux %s" % [Partie.heure_texte(), jeu.mode, (jeu.get_node("Police") as Police).affaire, car.c.get("mission"), car.c.get("mission_jour"), FinDeJournee.jusqu_a(car)]])
	_fermer()
	await _images(5)
	if Interface.detournees != null or Sauvegarde.differee() or jeu.atelier.passe_vite or Partie.horloge_arretee():
		fautes.append("jour %d : reste suspendu après le passage : messages %s, sauvegarde %s, atelier %s, horloge %s, panneau %s" % [j + 1, Interface.detournees != null, Sauvegarde.differee(), jeu.atelier.passe_vite, Partie._arrets, Interface.panneau_actif()])
	_dire_l_argent(j)
	action = "nuit"
	if not car.immo.dormir("appart"):
		fautes.append("jour %d : impossible de dormir à %s" % [j + 1, Partie.heure_texte()])
		Partie.minute = 1430.0
		await _images(60 * 12)
	await _images(5)


func _dire_l_argent(j: int) -> void:
	var l := []
	for z: String in ["garage1", PORT]:
		var s := car.societe(z)
		l.append("%s %.0f € (équipe %d, prêts %d)" % [z, s.compte, car.employes.effectif(z), (s.get("prets", []) as Array).size()])
	var etats := {}
	for o: Dictionary in jeu.atelier.ordres:
		var k := "%s %s" % [o.get("zone", ""), o.get("etat", "")]
		etats[k] = int(etats.get(k, 0)) + 1
	print("  argent · jour %d : %.0f € · %s · réputation %.1f · rendus %s · file %d · ordres %s" % [j + 1, Partie.argent, " · ".join(l), jeu.atelier.reputation, _rendues, jeu.atelier.file.size(), etats])
	_rendues.clear()


func _une_journee(j: int) -> void:
	if ingenieur:
		await _journee_d_ingenieur(j)
		return
	if cumul:
		if j % 7 == 6:
			car.travailler_a(PORT)
		elif j % 7 == 0:
			car.embaucher("ventoux")
	# on change de vie en route : mécanicien, préparateur, patron avec une équipe
	elif j == 8:
		car.embaucher("prepa")
	elif j == 12:
		Partie.argent = maxf(Partie.argent, 60000.0)
		car.embaucher("patron")
		Societe.op(car.societe("garage1"), 60000.0, "Apport", "cap")
		car.employes.publier("garage1", "mecanicien", 1900.0)
	elif j >= 13 and car.employes.effectif("garage1") < 2:
		car.employes.arrivees("garage1", 2)
		for cv: Dictionary in (car.employes.G("garage1").cv as Array).filter(func(x: Dictionary) -> bool: return not x.statut in ["embauche", "rejete"]).slice(0, 1):
			car.employes.embaucher("garage1", str(cv.id))
	await _rouler(j)
	var g: GarageAtelier = jeu.atelier.garages[jeu.atelier.zone_travail() if cumul else str({"prepa": "tune1"}.get(str(car.c.emp), "garage1"))]
	jeu.descendre()
	jeu.pieton.placer(g.comptoir.global_position + Vector3(1.2, 0, 0), 0.0)
	if j % 3 == 2:
		await _travail_continu()
	var tour := 0
	action = "au garage"
	while Partie.minute < Immobilier.NUIT_DES and Partie.jour == _jour_attendu(j):
		Partie.minute += PAS
		await _images(3)
		tour += 1
		if tour % 5 == 0:
			_travailler()
		if tour % 25 == 0:
			await _ouvrir_un_ecran(tour / 25 + j)
	_fermer()
	if cumul:
		_dire_l_argent(j)
	action = "nuit"
	if not car.immo.dormir("appart"):
		fautes.append("jour %d : impossible de dormir à %s" % [j + 1, Partie.heure_texte()])
		Partie.minute = 1430.0
		await _images(60 * 12)
	await _images(5)


## Un jour sur trois, le travail automatique continu fait les voitures sous nos yeux, gestes compris, à l'allure normale du jeu.
func _travail_continu() -> void:
	var tc := TravailContinu.de(jeu)
	if tc == null or tc.continu() != "":
		return
	action = "travail continu"
	var n := int(jeu.atelier.stats.rendues)
	for i in 80:
		await _images(60)
		Partie.minute += 1.0
	compte.continu += int(jeu.atelier.stats.rendues) - n
	tc.arreter()
	await _images(5)


## Le temps d'une image à l'allure normale du jeu : pendant la journée, l'horloge va des centaines de fois trop vite, et l'équipe avec.
func _au_calme() -> void:
	action = "au calme"
	# les clients de la journée accélérée repartent tous ensemble : on les laisse sortir de la ville, comme ils le feraient un par un
	var partent := func() -> Array: return jeu.atelier.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") in ["depart", "arrivee"])
	var n: int = partent.call().size()
	var i0 := 0
	while not partent.call().is_empty() and i0 < 5400:
		await _images(30)
		i0 += 30
		if i0 % 600 == 0 and "--profil" in OS.get_cmdline_user_args():
			print("  départs : %d s, encore %d : %s" % [i0 / 60, partent.call().size(), partent.call().map(func(o: Dictionary) -> String:
				var v := jeu.atelier.voiture_de(o)
				return "%s %s (%.0f, %.0f) %.1f m/s" % [o.id, o.etat, v.position.x, v.position.z, v.physique.u] if v else str(o.id))])
	if not partent.call().is_empty():
		fautes.append("jour %d : %d voiture(s) sur %d ne finissent pas de repartir en 90 s" % [Partie.jour, partent.call().size(), n])
	await _images(20)
	var l := []
	for i in 120:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		l.append((Time.get_ticks_usec() - t) / 1000.0)
	l.sort()
	calme = l[60]
	if calme > 11.0 and "--profil" in OS.get_cmdline_user_args():
		await _profil()


## Ce qui coûte : l'image sans chaque morceau du jeu, l'un après l'autre (--profil).
func _profil() -> void:
	var sans := func(nom: String, noeuds: Array) -> void:
		var avant := noeuds.map(func(n: Node) -> int: return n.process_mode)
		for n: Node in noeuds:
			n.process_mode = Node.PROCESS_MODE_DISABLED
		await _images(5)
		var l := []
		for i in 60:
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			l.append((Time.get_ticks_usec() - t) / 1000.0)
		l.sort()
		for i in noeuds.size():
			if is_instance_valid(noeuds[i]):
				(noeuds[i] as Node).process_mode = avant[i]
		print("  profil · sans %-28s %6.2f ms" % [nom, l[30]])
	print("  profil · jour %d %s, voitures %d, ordres %d" % [Partie.jour, Partie.heure_texte(), jeu.voitures.size(), jeu.atelier.ordres.size()])
	await sans.call("rien", [])
	for n: Node in jeu.get_children():
		if n.process_mode != Node.PROCESS_MODE_DISABLED and not n is Voiture:
			await sans.call(n.name, [n])
	await sans.call("les voitures", jeu.voitures.duplicate())
	await sans.call("rien", [])


func _jour_attendu(j: int) -> int:
	return j + 1


func _fermer() -> void:
	Interface.fermer_tout()
	jeu.menu.fermer()


func _travailler() -> void:
	var a := jeu.atelier
	for o: Dictionary in a.ordres.duplicate():
		if not o.has("staff") and not o.has("noir") and o.zone == a.zone_travail() and o.etat in ["accueil", "travail"]:
			var n := int(a.stats.rendues)
			a.travail_auto(o, true)
			compte.rendues += int(a.stats.rendues) - n
	var c := Tuning.de(jeu).clients
	for o: Dictionary in c.commandes.duplicate():
		if o.status == "new":
			c.accepter(o)
		elif o.status == "wip" and not c.finie(o):
			c.etape(o, int(o.step))
		elif c.finie(o):
			compte.tuning += int(not c.rendre(o).is_empty())


## La voiture traverse la ville, une fois par jour dans une autre direction ; de temps en temps, une autre région.
func _rouler(j: int) -> void:
	jeu.monter(jeu.voiture)
	action = "arriver dans une région" if j < 5 or j % 4 == 3 else "rouler en ville"
	if j < 5 or j % 4 == 3:                  # toutes les régions d'abord : une fois bâties, elles restent
		var l := Regions.instance.regions
		var b: Rect2 = l[(j if j < 5 else j / 4) % l.size()].boite
		var p := b.get_center()
		jeu.voiture.placer(Vector3(p.x, jeu.ville.hauteur_sol(p.x, p.y), p.y), j * 1.3)
	else:
		jeu.voiture.placer(Vector3(6.0, 0, Ville.VOIE), PI * 0.5 if j % 2 == 0 else -PI * 0.5)
	jeu.voiture.commande_externe = {"gaz": 1.0, "volant": 0.0, "frein": false}
	var de := jeu.voiture.global_position
	await _images(600)
	jeu.voiture.commande_externe = {"gaz": -1.0, "volant": 0.1, "frein": true}
	await _images(60)
	jeu.voiture.commande_externe = {}
	compte.km += de.distance_to(jeu.voiture.global_position) / 1000.0
	jeu.voiture.placer(Vector3(6.0, 0, Ville.VOIE), PI * 0.5)


func _ouvrir_un_ecran(n: int) -> void:
	_fermer()
	var ecrans: Array[Callable] = [
		func() -> void: Carnet.ouvrir(jeu),
		func() -> void: Carte.instance.ouvrir_grande_carte(),
		func() -> void: PanneauxCarriere.carriere(car),
		func() -> void: PanneauxImmo.mes_biens(car),
		func() -> void: PanneauxAtelier.comptoir(jeu.atelier, "garage1"),
		func() -> void: PanneauxConcession.ouvrir(car, Vitrines.liste()[0].id),
		func() -> void: PanneauxNoir.ouvrir(car),
		func() -> void: PanneauxTuning.menu(Tuning.de(jeu), "tune1"),
		func() -> void: jeu.menu.ouvrir(),
		func() -> void: PanneauxCarriere.banque(car),
		func() -> void: EcranConception.ouvrir_libre(car),
		func() -> void: PanneauxGestion.ouvrir(car, "garage1") if car.possede("garage1") else PanneauxCarriere.ecole(car),
	]
	action = "écran " + ["carnet", "carte", "carrière", "biens", "comptoir", "concession", "noir", "tuning", "menu", "banque", "conception", "gestion"][n % ecrans.size()]
	ecrans[n % ecrans.size()].call()
	compte.ecrans += 1
	await _images(8)
	_fermer()
	await _images(2)
	action = "au garage"


# ═══════════ Sauvegarde ═══════════

func _etat() -> Dictionary:
	var d: Dictionary = JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire()))
	d.erase("date")
	return d


## Enregistre, recharge, et compare : rien ne doit se perdre ni changer.
func _recharger() -> void:
	_fermer()
	await _images(3)
	action = "recharger"
	var avant := _etat()
	if not Sauvegarde.sauvegarder() or not Sauvegarde.charger():
		fautes.append("jour %d : sauvegarde ou chargement refusé" % Partie.jour)
		return
	var apres := _etat()
	var l: Array[String] = []
	_comparer(avant, apres, "", l)
	if not l.is_empty():
		fautes.append("jour %d, après rechargement : %s" % [Partie.jour, " | ".join(l.slice(0, 8))])
	await _images(30)


func _comparer(a: Variant, b: Variant, chemin: String, l: Array[String]) -> void:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			if not b.has(k):
				l.append("%s/%s perdu (%s)" % [chemin, k, str(a[k]).left(60)])
			else:
				_comparer(a[k], b[k], "%s/%s" % [chemin, k], l)
		for k: Variant in b:
			if not a.has(k):
				if not (b[k] is float and b[k] == 0.0):       # compteur jamais servi, écrit à zéro
					l.append("%s/%s apparu (%s)" % [chemin, k, str(b[k]).left(60)])
	elif a is Array and b is Array:
		if a.size() != b.size():
			l.append("%s : %d éléments, puis %d" % [chemin, a.size(), b.size()])
			return
		for i in a.size():
			_comparer(a[i], b[i], "%s[%d]" % [chemin, i], l)
	elif a is float and b is float:
		if absf(a - b) > maxf(0.02, absf(a) * 1e-5):
			l.append("%s : %s, puis %s" % [chemin, a, b])
	elif [a, b] == ["arrivee", "accueil"] or [a, b] == ["arrive", "new"]:
		return                          # voulu : une voiture qui arrivait est garée au rechargement
	elif str(a) != str(b):
		l.append("%s : %s, puis %s" % [chemin, str(a).left(60), str(b).left(60)])


## Ce qui prend le plus de place dans la partie enregistrée.
func _plus_gros() -> void:
	var l := []
	var tailles := func(d: Variant, chemin: String, soi: Callable) -> void:
		if not (d is Dictionary or d is Array):
			return
		var n := JSON.stringify(d).length()
		if n < 2000:
			return
		l.append([n, "%s (%d)" % [chemin, d.size()]])
		for k: Variant in (d if d is Dictionary else range(d.size())):
			soi.call(d[k], "%s/%s" % [chemin, k], soi)
	tailles.call(_etat(), "", tailles)
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for x: Array in l.slice(0, 14):
		print("  partie · %6.1f Ko %s" % [x[0] / 1024.0, x[1]])


# ═══════════ Relevés ═══════════

func _relever(nom: String) -> void:
	temps.sort()
	var n := temps.size()
	var r := {"nom": nom, "objets": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "noeuds": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphelins": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "ressources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"memoire": OS.get_static_memory_usage() / 1048576.0, "image": temps[n / 2] if n > 0 else 0.0, "calme": calme, "p99": temps[int(n * 0.99)] if n > 0 else 0.0, "pire": temps[-1] if n > 0 else 0.0,
		"points": jeu.interactions.liste.size(), "voitures": jeu.voitures.size(), "partie": FileAccess.get_file_as_bytes(F).size() / 1024.0}
	temps.clear()
	releves.append(r)
	print("%-13s objets %6d · nœuds %5d (orphelins %d) · ressources %5d · %6.1f Mo · image %.2f ms (au calme %.2f), p99 %.1f, pire %.0f · points %d · voitures %d · partie %.0f Ko · corps gardés %d" % [
		r.nom, r.objets, r.noeuds, r.orphelins, r.ressources, r.memoire, r.image, r.calme, r.p99, r.pire, r.points, r.voitures, r.partie, CorpsPersonnage._maillages.size()])


## Croissance entre le premier tiers et le dernier (moyennes) : le jeu ne doit ni grossir ni ralentir.
func _juger(quoi: String, saut: int) -> void:
	var l := releves.slice(saut) if releves.size() > saut + 6 else releves
	if l.size() < 6:
		return
	var k := l.size() / 3
	var moyenne := func(t: Array, c: String) -> float: return t.reduce(func(s: float, r: Dictionary) -> float: return s + float(r[c]), 0.0) / t.size()
	for x: Array in [["objets", 1.1], ["noeuds", 1.1], ["ressources", 1.15], ["memoire", 1.1], ["calme", 1.25], ["points", 1.15], ["voitures", 1.3]]:
		var a: float = moyenne.call(l.slice(0, k), x[0])
		var b: float = moyenne.call(l.slice(-k), x[0])
		if b > a * float(x[1]):
			fautes.append("%s : %s passe de %.1f à %.1f" % [quoi, x[0], a, b])
	var orph: int = l.reduce(func(m: int, r: Dictionary) -> int: return maxi(m, int(r.orphelins)), 0)
	if orph > int(l[0].orphelins) + 20:
		fautes.append("%s : %d nœuds orphelins (%d au départ)" % [quoi, orph, l[0].orphelins])


# ═══════════ Constructeur ═══════════

func _constructeur(n: int) -> void:
	var m := MenuPrincipal.ouvrir(jeu)
	await _images(3)
	var e := ConstructeurBE.fonder_a_part({"y": 1950, "diff": "fac", "co": "Longue séance"})
	e.graine = 33
	EcranMarque.ouvrir(car, 0, e)
	await _images(3)
	var vendues := 0.0
	for i in n:
		var q := Interface.panneau_actif() as EcranMarque
		if q == null:
			fautes.append("trimestre %d : siège absent" % i)
			return
		e = q.e
		action = "constructeur, siège"
		if i % 20 == 0:
			action = "constructeur, conception"
			e.concevoir({} if i == 0 else e.G.models[-1])
			q.reprendre()
			await _images(3)
			var c := Interface.panneau_actif() as EcranConception
			for k in 14:
				if c.onglet_courant() == 6:
					break
				c._valider()
				await _images(2)
			if not c.appuyer("Lancer le développement"):
				fautes.append("trimestre %d : lancement refusé : %s" % [i, c._avis.text])
				c.fermer()
			await _images(3)
		q.choisir_onglet(i % 7)
		await _images(2)
		q.avancer(1)
		e.G.spd = 0.0
		await _images(12)
		for k in 12:
			await _images(2)
			var p := Interface.panneau_actif() as Panneau
			if p == q:
				break
			if not MarketingBE.decision(e).is_empty() and not p is CourseBE and p.fermeture_echap == false:
				p.appuyer("Choisir : " + str(MarketingBE.decision(e).opts[0].l))
			else:
				p.fermer()
		if e.G.over:
			fautes.append("trimestre %d : faillite" % i)
			break
		if i % 10 == 9:
			var avant := e.resume()
			q.fermer()
			await _images(3)
			var lu := ConstructeurBE.reprendre()
			if lu == null or lu.resume() != avant:
				fautes.append("trimestre %d : relu « %s » au lieu de « %s »" % [i, lu.resume() if lu else "rien", avant])
				return
			lu.graine = 33 + i
			EcranMarque.ouvrir(car, 0, lu)
			await _images(3)
		if i % 2 == 1:
			await _au_calme()
			_relever("trimestre %d" % (i + 1))
	for x: Dictionary in e.G.models:
		vendues += float(x.sold)
	print("CONSTRUCTEUR : %s ; %.0f voitures vendues ; partie de %.0f Ko" % [e.resume(), vendues, FileAccess.get_file_as_bytes(ConstructeurBE.fichier).size() / 1024.0])
	Interface.fermer_tout()
	m.fermer()
	await _images(3)
