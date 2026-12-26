extends Node
## Le temps qui passe tout seul, sans aucun geste du joueur (outils/temps_reel.sh) :
##   immobile [images par minute de jeu] [graine]   dix heures d'ouverture ; 60 : le vrai rythme (1 min de jeu par seconde) ; 1 : celui des bancs
##   images n  coût d'une image ordinaire avec n voitures dans trois garages : pointes, puis part de chaque script (dans quel garage)
##   nuit      coût d'une nuit rejouée d'un coup : trois garages, quatre salariés, cour chargée
##   ecrire f / relire f   une partie enregistrée par une version, relue par une autre : ni rattrapage, ni argent, ni voiture changés

const Z := ["garage1", "garage6", "garage5"]

var jeu: Jeu
var rendues := 0


func _ready() -> void:
	Sauvegarde.fichier = "user://temps_reel.json"
	_derouler.call_deferred()


func _derouler() -> void:
	var args := OS.get_cmdline_user_args()
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate() as Jeu
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	for i in 10:
		await get_tree().process_frame
	while not PrechauffageVoitures.pret(jeu) or not (jeu.get_node("ModuleVoitures/Prechauffage") as PrechauffageVoitures).fini:
		await get_tree().process_frame
	Interface.detournees = []
	Partie.evenement.connect(func(nom: String, _d: Dictionary) -> void:
		if nom == "atelier:voiture_equipe":
			rendues += 1)
	Partie.temps_fige = true
	match args[0]:
		"immobile":
			await _immobile(int(args[1]) if args.size() > 1 else 60, int(args[2]) if args.size() > 2 else 1)
		"nuit":
			await _nuit()
		"images":
			await _images_(int(args[1]) if args.size() > 1 else 15)
		"ecrire":
			await _ecrire(args[1])
		"relire":
			await _relire(args[1])
	Fermeture.quitter(get_tree(), 0)


func _car() -> Carriere:
	return jeu.get_meta("carriere") as Carriere


func _installer(garages: Array, salaries: Array, graine: int) -> void:
	var car := _car()
	var a := jeu.atelier
	seed(graine)
	a._rng.seed = graine
	car.employes.rng.seed = graine
	car.patron.rng.seed = graine
	jeu.descendre()
	Partie.jour = 5
	Partie.minute = 479.0
	Partie.argent = 2000.0
	a.stats.rendues = 20
	a.vidange_vue = true
	a.arrivees_automatiques = true
	car.c.stats.merge({"jobs": 20, "vid": 5, "paid": 20}, true)
	for i in garages.size():
		var z: String = garages[i]
		if z == "garage1":
			car.c.coin = true
		else:
			car.immo.s.owned[z] = {"mode": "achat", "since": 1, "paidTo": 5, "credit": false}
		Societe.op(car.societe(z), 3000.0 - float(car.societe(z).compte), "Apport", "cap")
		for n in int(salaries[i]):
			car.employes.G(z).cv.append(ReglesEmployes.cv(car.employes.rnd, z, "mecanicien", 0.5, "cv%s%d" % [z, n], 5))
			car.employes.embaucher(z, "cv%s%d" % [z, n], 2100.0)
		car.patron.suivre_courantes(z, 1, 3)
	car.embaucher("ventoux")
	for i in 5:
		await get_tree().process_frame


func _immobile(images: int, graine: int) -> void:
	await _installer(["garage1"], [1], graine)
	var car := _car()
	var e: Dictionary = car.employes.staff("garage1")[0]
	e.perso.ponct = 1.0
	var pire := 0
	for i in 600 * images:
		Partie.minute = 480.0 + (i + 1) / float(images)
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		pire = maxi(pire, Time.get_ticks_usec() - t)
	var j := car.gestion.J("garage1", 5)
	print("IMMOBILE %d images/min, graine %d : %d voiture(s) rendue(s) par le salarié ; présent %d min, occupé %d min ; compte %.2f € ; image la plus longue %d ms" % [images, graine, rendues,
		int(j.p.get(e.id, {}).get("pres", 0)), int(j.p.get(e.id, {}).get("occ", 0)), float(car.societe("garage1").compte), pire / 1000])


func _nuit() -> void:
	await _installer(Z, [2, 1, 1], 1)
	var car := _car()
	var a := jeu.atelier
	while Partie.minute < 1150.0:                 # une journée, pour que les ateliers soient pleins
		Partie.minute += 1.0
		await get_tree().process_frame
	var no := car.noir
	no.n.merge({"ae": true, "slots": 2}, true)
	for i in 2:
		a.client_noir({"zone": "cour", "mod": ["Pasco", "Volta", "citadine", "clio4"], "color": 0xe0a8c8, "client": "Mme Essai", "taux": 60.0, "prix": 50}, {"tpl": "plaq_av"})
	no.n.flaques = [{"x": 0.0, "z": 0.0, "r": 0.5}, {"x": 0.0, "z": 1.0, "r": 0.5}]
	no.n.annonce = {"tier": 2, "fin": 30}
	for i in 30:
		await get_tree().process_frame
	print("NUIT : états ", a.ordres.map(func(o: Dictionary) -> String: return "%s %s" % [o.zone, o.etat]))
	await _cout()
	print("NUIT : %d garages, %d salariés, %d voitures à l'atelier, %d dans la cour" % [car.garages_possedes().size(), Z.reduce(func(n: int, z: String) -> int: return n + car.employes.effectif(z), 0), a.ordres.size(), no.voitures().size()])
	for nuit in 5:
		Partie.minute = 1150.0
		await get_tree().process_frame
		await get_tree().process_frame
		var t := Time.get_ticks_usec()
		var avant := []
		for i in 4:
			await get_tree().process_frame
			avant.append((Time.get_ticks_usec() - t) / 1000)
			t = Time.get_ticks_usec()
		car.immo.dormir("appart")
		var dormir := Time.get_ticks_usec() - t
		var images := []
		for i in 4:
			t = Time.get_ticks_usec()
			await get_tree().process_frame
			images.append((Time.get_ticks_usec() - t) / 1000)
		print("NUIT %d : images d'avant %s ms, coucher %.1f ms, images suivantes %s ms, jour %d" % [nuit + 1, avant, dormir / 1000.0, images, Partie.jour])
		# à part : ce que coûte le temps rejoué seul, sans l'enregistrement ni le nouveau jour
		var l := []
		for x: Array in [["équipe", car.employes, "_derniere"], ["cour", no, "_derniere_minute"], ["atelier", a, "_derniere_minute"]]:
			x[1].set(x[2], a.t_abs() - 740.0)
			t = Time.get_ticks_usec()
			x[1].avancer()
			l.append("%s %.1f" % [x[0], (Time.get_ticks_usec() - t) / 1000.0])
		print("  740 minutes rejouées : %s ms" % ", ".join(l))


## n voitures réparties dans les trois garages, le joueur au premier.
func _images_(n: int) -> void:
	await _installer(Z, [2, 1, 1], 1)
	var a := jeu.atelier
	a.arrivees_automatiques = false
	for z: String in Z:
		_car().employes.G(z).next = 1e12
	var mis := 0
	for tour in n:
		var z: String = Z[tour % 3]
		var g: GarageAtelier = a.garages[z]
		var o := a.deposer(z) if g.place_libre(jeu.voitures) >= 0 else a.client_equipe(z, {}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
		if o.is_empty():                        # garage plein : une voiture de plus dans la rue, ordre compris
			break
		mis += 1
		await get_tree().process_frame
	jeu.pieton.placer(a.garages["garage1"].comptoir.global_position + Vector3(1.0, 0.0, 0.0), 0.0)
	for i in 900:                               # elles se garent
		await get_tree().process_frame
	var etats := {}
	for o: Dictionary in a.ordres:
		var k := "%s %s" % [o.zone, o.etat]
		etats[k] = int(etats.get(k, 0)) + 1
	print("IMAGES %d voitures demandées, %d mises, %d en scène · %s" % [n, mis, jeu.voitures.size(), etats])
	await _cout()


## Durée des images, puis part de chaque script.
func _cout() -> void:
	var temps: Array[float] = []
	var physique := 0.0
	for i in 300:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		temps.append((Time.get_ticks_usec() - t) / 1000.0)
		physique += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	temps.sort()
	print("  image : médiane %.1f ms, 95 %% sous %.1f, pire %.1f ; physique %.1f ; plus de 50 ms : %d sur 300" % [temps[150], temps[285], temps[299], physique / 300.0, temps.filter(func(x: float) -> bool: return x > 50.0).size()])
	var par := {}
	for x: Node in jeu.find_children("*", "", true, false) + [jeu]:
		if not is_instance_valid(x) or x.get_script() == null:
			continue
		for f: Array in [["_process", x.is_processing()], ["_physics_process", x.is_physics_processing()]]:
			if not f[1] or not x.has_method(f[0]):
				continue
			var l := []
			for i in 20:
				var t := Time.get_ticks_usec()
				x.call(f[0], 1.0 / 60.0)
				l.append(Time.get_ticks_usec() - t)
			var p: Array = par.get_or_add("%s.%s" % [(x.get_script() as Script).resource_path.get_file().get_basename(), f[0]], [0.0, 0, 0.0])
			p[0] += l.reduce(func(b: float, c: int) -> float: return b + c, 0.0) / 20000.0
			p[1] += 1
			p[2] = maxf(p[2], l.max() / 1000.0)
	var noms := par.keys()
	noms.sort_custom(func(b: String, c: String) -> bool: return par[b][0] > par[c][0])
	for k: String in noms.slice(0, 12):
		print("  %6.2f ms en moyenne  pire %5.1f  ×%d  %s" % [par[k][0], par[k][2], par[k][1], k])


func _etat() -> Dictionary:
	var car := _car()
	var d := {"argent": Partie.argent, "jour": Partie.jour, "minute": Partie.minute, "ordres": jeu.atelier.ordres.map(func(o: Dictionary) -> String: return "%s %s" % [o.id, o.etat]),
		"commandes": jeu.atelier.stock.cmd.size(), "agacement": car.noir.gauge(), "depots": {}, "comptes": {}, "salaries": {}}
	for z: String in car.garages_possedes():
		d.comptes[z] = float(car.societe(z).compte)
		d.depots[z] = car.depots.en_attente(z).size()
		d.salaries[z] = car.employes.staff(z).map(func(e: Dictionary) -> Array: return [e.nom, e.salaire, snappedf(float(e.fatigue), 0.01), e.get("du")])
	return JSON.parse_string(JSON.stringify(d))


func _ecrire(chemin: String) -> void:
	await _installer(["garage1", "garage6"], [1, 0], 3)
	while Partie.minute < 900.0:
		Partie.minute += 1.0
		await get_tree().process_frame
	_car().noir.fixer_gauge(12.0)
	Sauvegarde.sauvegarder(chemin)
	Sauvegarde.ecrire_fichier(chemin + ".etat", JSON.stringify(_etat()))
	print("ÉCRITE jour %d, %s : %s" % [Partie.jour, Partie.heure_texte(), JSON.stringify(_etat())])


func _relire(chemin: String) -> void:
	Partie.jour = 1
	Partie.minute = 480.0
	for i in 30:
		await get_tree().process_frame       # l'horloge de ce jeu-ci a déjà tourné : le chargement la fait sauter de plusieurs jours
	print("CHARGÉE ", Sauvegarde.charger(chemin))
	var t := Time.get_ticks_usec()
	var pire := 0
	for i in 30:
		await get_tree().process_frame
		pire = maxi(pire, Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
	var avant := Sauvegarde.lire_fichier(chemin + ".etat")
	var apres := _etat()
	var ecarts := avant.keys().filter(func(k: String) -> bool: return JSON.stringify(avant[k]) != JSON.stringify(apres[k]))
	print("RELUE : écarts %s ; image la plus longue %d ms" % [ecarts.map(func(k: String) -> String: return "%s : %s → %s" % [k, avant[k], apres[k]]) if not ecarts.is_empty() else "aucun", pire / 1000])
	# puis trois heures, image par image
	for i in 3 * 3600:
		Partie.minute += 1.0 / 60.0
		if i % 10 == 0:
			await get_tree().process_frame
	print("TROIS HEURES APRÈS, %d voiture(s) rendue(s) : " % rendues, "", JSON.stringify(_etat()))
