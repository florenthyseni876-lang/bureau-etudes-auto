extends Node
## Ce que rapporte le statut de patron, en chiffres : une semaine de jeu en accéléré (jours 5 à 12), par la vraie simulation (clients, stock,
## équipe, loyer, salaires, paie). Le joueur prend chaque voiture dès qu'il est libre, avec le travail automatique, plus MANOEUVRES minutes
## par voiture (accueil, pont, cour, comptoir) ; rien n'est réglé dans le jeu.
##   outils/bilan_patron.sh employe|patronsans|patron|patron1|cumul0|cumul1|cumul2 [graine] [niveau]      → une ligne BILAN et le détail par jour

const MANOEUVRES := 25.0
const DEBUT := 5
const FIN := 12
const CAS := {
	"employe": {"garage": false, "emploi": "ventoux", "equipe": 0},
	"patronsans": {"garage": true, "emploi": "patron", "equipe": 0, "sans_commande": true},      # sans la commande du soir
	"patron": {"garage": true, "emploi": "patron", "equipe": 0},
	"patron1": {"garage": true, "emploi": "patron", "equipe": 1},
	"patron2": {"garage": true, "emploi": "patron", "equipe": 2},
	"cumul0": {"garage": true, "emploi": "ventoux", "equipe": 0},
	"cumul1": {"garage": true, "emploi": "ventoux", "equipe": 1},
	"cumul2": {"garage": true, "emploi": "ventoux", "equipe": 2},
}

var jeu: Jeu
var utile := 0.0
var soir := 0.0               ## minutes passées le soir sur les voitures déposées
var servis := {"joueur": 0, "equipe": 0, "depots": 0}
var reprises := 0
var perdus := {"attente": 0, "accueil": 0, "equipe": 0}
var plein := 0


func _ready() -> void:
	Sauvegarde.fichier = "user://bilan_patron.json"
	_derouler.call_deferred()


func _derouler() -> void:
	var args := OS.get_cmdline_user_args()
	var cas := args[0] if args.size() > 0 and CAS.has(args[0]) else "cumul1"
	var graine := int(args[1]) if args.size() > 1 else 1
	var niveau := int(args[2]) if args.size() > 2 else 5
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate() as Jeu
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	for i in 10:
		await get_tree().process_frame
	await _voitures_calculees()
	await _semaine(cas, graine, niveau)
	Fermeture.quitter(get_tree(), 0)


func _semaine(cas: String, graine: int, niveau: int) -> void:
	var x: Dictionary = CAS[cas]
	var args_ := OS.get_cmdline_user_args()
	var car := jeu.get_meta("carriere") as Carriere
	var a := jeu.atelier
	var z := "garage6" if "garage6" in args_ else "garage1"      # Delmas et Fils : 3 ponts, déjà acheté
	seed(graine)
	a._rng.seed = graine
	car.employes.rng.seed = graine
	car.patron.rng.seed = graine
	var messages := []
	Interface.detournees = messages
	Partie.jour = DEBUT
	Partie.minute = 475.0
	Partie.argent = 2000.0
	for k: String in ReglesAtelier.competences():
		a.xp[k] = ReglesCarriere.xp_niveau(niveau) + 1.0
	a.reputation = 40.0
	a.stats.rendues = 20
	a.vidange_vue = true
	car.c.stats.merge({"jobs": 20, "vid": 5, "paid": 20}, true)
	car.c.dipl["cap"] = 1
	for id: String in ReglesAtelier.outils_catalogue():
		if not a.inventaire.outils.has(id):
			a.inventaire.outils[id] = 1
	jeu.descendre()
	var s := {}
	if x.garage:
		if z == "garage1":
			car.c.coin = true
		else:
			car.immo.s.owned[z] = {"mode": "achat", "since": 1, "paidTo": Partie.jour, "credit": false}
		s = car.societe(z)
		Societe.op(s, 500.0 - float(s.compte), "Apport pour les premières pièces", "cap")
		for i in int(x.equipe):
			var cv := ReglesEmployes.cv(car.employes.rnd, z, "mecanicien", 0.5, "cvb%d" % i, Partie.jour)
			car.employes.G(z).cv.append(cv)
			car.employes.embaucher(z, "cvb%d" % i, 2100.0)
		if not x.has("sans_commande"):
			car.patron.suivre_courantes(z, 1, 3)
	if "sans_express" in args_:
		car.patron.G(z).express = false
	car.embaucher(str(x.emploi))
	Partie.evenement.connect(func(nom: String, d: Dictionary) -> void:
		if nom == "atelier:voiture_rendue":
			servis["depots" if d.get("depot", false) else "joueur"] += 1
		elif nom == "atelier:voiture_equipe":
			servis.equipe += 1
		elif nom == "atelier:client_parti":
			perdus.attente += 1)
	for z_: String in car.garages_possedes():
		if "sans_depots" in args_:
			car.depots.basculer(z_)
	var argent0 := Partie.argent
	var compte0 := float(s.get("compte", 0.0))
	var libre_a := 0.0
	var emploi_z := a.zone_emploi()
	for jour in range(DEBUT, FIN + 1):
		var u0 := utile
		var n0: int = servis.joueur + servis.equipe + servis.depots
		var w0 := Partie.argent + float(s.get("compte", 0.0))
		while Partie.minute < ReglesAtelier.FERMETURE:
			Partie.minute += 1.0
			_arrivees()
			_relever_equipe(car, z)
			var t := a.t_abs()
			if "place" in OS.get_cmdline_user_args():
				_garer_celles_qui_attendent()
			if emploi_z != "" and t >= libre_a and a.ouvert():
				var duree := _travailler(false)
				if duree > 0.0:
					utile += duree
					libre_a = t + duree
			await get_tree().process_frame
			_compter(messages)
		var ligne := "BILAN %s/%d jour %d : %d voitures, %d min utiles" % [cas, graine, jour, servis.joueur + servis.equipe + servis.depots - n0, int(utile - u0)]
		if "détail" in OS.get_cmdline_user_args():
			print("   ", a.ordres.map(func(o: Dictionary) -> Array: return [o.etat, o.has("staff"), o.nom, o.zone, o.get("attendLivraison"), a.manque(o)]), " file ", a.file.size(), " prochain ", a.prochain, " t ", a.t_abs())
		# le soir : les voitures déposées, jusqu'à minuit
		while Partie.minute < 1435.0 and Partie.jour == jour:
			Partie.minute += 1.0
			_arrivees()
			if a.t_abs() >= libre_a:
				var duree := _travailler(true)
				if duree > 0.0:
					soir += duree
					libre_a = a.t_abs() + duree
			await get_tree().process_frame
			_compter(messages)
		# la nuit : le jour change par l'horloge du jeu (loyer, salaires, paie, réapprovisionnement)
		Partie.minute = 1439.99
		while Partie.jour == jour:
			await get_tree().process_frame
		Partie.minute = 475.0
		for i in 3:
			await get_tree().process_frame
		_compter(messages)
		print("%s, %+d € (joueur %.0f €, compte %.0f €)" % [ligne, int(Partie.argent + float(s.get("compte", 0.0)) - w0), Partie.argent, float(s.get("compte", 0.0))])
	var j := float(FIN - DEBUT + 1)
	var du := 0.0                          # salaires gagnés, pas encore versés
	for e: Dictionary in car.employes.staff(z) if x.garage else []:
		du += float(e.due) * (1.0 + ReglesEmployes.TAXP)
	var sem := 0.0                         # paie à la semaine gagnée, pas encore versée
	if car.employeur().paie == "mois":
		sem = float(car.employeur().sem) * float(Partie.jour - int(car.c.payFrom)) / ReglesCarriere.PAYDAYS
	var g := car.gestion.somme_garage(z, DEBUT, FIN + 1) if x.garage else {"ch": {}, "rx": {}, "pl": [0, 0]}
	var ch: Dictionary = g.ch
	var perso := Partie.argent - argent0 + sem
	var garage := float(s.get("compte", 0.0)) - compte0 - du
	print("BILAN;%s;%d;recettes %.0f;pieces %.0f;personnel %.0f;batiment %.0f;garage/j %.0f;perso/j %.0f;total/j %.0f;servis joueur %d;depots faits %d;servis equipe %d;soir/j %.0f;reprises %d;perdus %d;renvoyes %d;utile/j %.0f;mort/j %.0f;compte %.0f;reputation %.0f" % [
		cas, graine, float(g.rx.get("atelier", 0.0)) + float(g.rx.get("autres", 0.0)), float(ch.get("pieces", 0.0)), float(ch.get("personnel", 0.0)) + du, float(ch.get("batiment", 0.0)),
		garage / j, perso / j, (garage + perso) / j, servis.joueur, servis.depots, servis.equipe, soir / j, reprises, int(perdus.attente) + int(perdus.accueil) + int(perdus.equipe), int((g.pl as Array)[0]),
		utile / j, 660.0 - utile / j, float(s.get("compte", 0.0)), a.reputation])
	print("BLOCAGES;%s;%d;voitures posées de force par leur pilote %d" % [cas, graine, ConducteurAuto.poses_de_force])
	if x.garage and int(x.equipe) > 0:
		var n := maxf(1.0, float(equipe.minutes))
		print("EQUIPE;%s;%d;ponts %d;travaille %.0f %%;attend une pièce %.0f %%;sans voiture %.0f %%;voitures de l'équipe %.2f;dont en attente de pièce %.2f" % [cas, graine, a.garages[z].ponts.size(),
			100.0 * float(equipe.travaille) / n, 100.0 * float(equipe.attente) / n, 100.0 * float(equipe.libre) / n, float(equipe.voitures) / float(equipe.releves), float(equipe.bloquees) / float(equipe.releves)])
	Interface.detournees = null


## Chaque minute d'ouverture : ce que font les salariés, et combien de voitures de l'équipe tiennent un pont, dont celles qui attendent une pièce.
var equipe := {"minutes": 0, "releves": 0, "travaille": 0, "attente": 0, "libre": 0, "voitures": 0, "bloquees": 0}


func _relever_equipe(car: Carriere, z: String) -> void:
	if car.employes.staff(z).is_empty() or not jeu.atelier.ouvert():
		return
	var v := car.employes.voitures(z)
	var attendent := v.filter(func(o: Dictionary) -> bool: return float(o.get("attendLivraison", 0.0)) > jeu.atelier.t_abs())
	equipe.releves += 1
	equipe.voitures += v.size()
	equipe.bloquees += attendent.size()
	for e: Dictionary in car.employes.staff(z):
		if e.etat == "absent" or e.ph == "pause":
			continue
		equipe.minutes += 1
		equipe["travaille" if e.ph == "travaille" else ("attente" if not attendent.is_empty() else "libre")] += 1


## Le client se gare d'un coup et l'attend au comptoir : ses 27 secondes de route compteraient ici une demi-heure.
func _arrivees() -> void:
	var a := jeu.atelier
	for o: Dictionary in a.ordres:
		if o.get("etat", "") in ["arrivee", "depot"]:
			var sc: Dictionary = a._scene.get(o.id, {})
			var c: ConducteurAuto = sc.get("conducteur")
			if c == null or sc.has("gare"):
				continue
			sc.gare = true
			c.voiture.placer(c.points[-1], c.cap_final if not is_nan(c.cap_final) else c.voiture.physique.ry)
			c._terminer()
	for o: Dictionary in a.ordres.duplicate():
		if o.get("etat", "") == "depart":
			a._fin_client(o)


## `depots` : le soir, les voitures déposées à son garage ; sinon celles du lieu de travail. Une voiture faite et rendue, si une peut l'être : minutes passées dessus. L'horloge, elle, avance avec tout le monde.
func _travailler(depots: bool) -> float:
	var a := jeu.atelier
	for etat: String in ["travail", "accueil", "depot"]:
		for o: Dictionary in a.ordres.duplicate():
			if o.get("etat", "") != etat or o.has("staff") or o.has("noir") or o.has("depot") != depots:
				continue
			if float(o.get("attendLivraison", 0.0)) > a.t_abs():
				continue
			if "express" in OS.get_cmdline_user_args() and not depots and a.payeur(str(o.zone)) == "biz":      # piste : livraison express avant 17 h
				if o.etat == "accueil":
					a.accepter(o)
				var manque := {}
				for id: String in a._auto_reste(o):
					if a.stock.qte(str(o.zone), id) < 1 and a.stock.en_commande(str(o.zone), id) < 1:
						manque[id] = 1
				if not manque.is_empty():
					a.commander(str(o.zone), manque, "express")
			var m0 := Partie.minute
			var r := a.travail_auto(o, false)
			if "Commande impossible" in r and str(o.zone) == "garage1" and Partie.argent >= 1000.0:      # un joueur renfloue son garage : cela ne change pas le total
				(jeu.get_meta("carriere") as Carriere).apporter("garage1", 500.0)
				r = a.travail_auto(o, false)
			if r != "" and "détail" in OS.get_cmdline_user_args():
				print("   j%d %s · %s : %s" % [Partie.jour, Partie.heure_texte(), o.nom, r])
			if r == "":
				var g: GarageAtelier = a.garages[str(o.zone)]
				a.voiture_de(o).placer(g.places[0][0], float(g.places[0][1]))
				a.rendre(o)
				Interface.fermer_tout()
			var duree := Partie.minute - m0
			Partie.minute = m0
			if r == "" or duree > 0.0:
				return duree + MANOEUVRES
	return 0.0


## Piste : une voiture qui attend sa pièce ne compte plus dans le nombre de voitures acceptées ; elle revient quand la pièce est là.
var _dehors := []


func _garer_celles_qui_attendent() -> void:
	var a := jeu.atelier
	for o: Dictionary in a.ordres.duplicate():
		if o.get("etat", "") == "travail" and not o.has("staff") and not o.has("depot") and float(o.get("attendLivraison", 0.0)) > a.t_abs() and _dehors.size() < 3:
			a.voiture_de(o).placer(Vector3(400.0 + 6.0 * _dehors.size(), 0, 400), 0.0)
			a.ordres.erase(o)
			_dehors.append(o)
	for o: Dictionary in _dehors.duplicate():
		if float(o.attendLivraison) <= a.t_abs():
			_dehors.erase(o)
			a.ordres.push_front(o)


func _compter(messages: Array) -> void:
	for m: Array in messages:
		if "trop d'attente à l'accueil" in str(m[0]):
			perdus.accueil += 1
		elif ["trop d'attente chez", "trop d'attente au", "trop d'attente à l'Atelier"].any(func(x: String) -> bool: return x in str(m[0])):
			perdus.equipe += 1
		elif "passé reprendre sa voiture" in str(m[0]):
			reprises += 1
	messages.clear()


## La simulation va bien plus vite que le calcul des voitures, fait en temps réel : sans l'attendre, clients et salariés resteraient sans travail.
func _voitures_calculees() -> void:
	var prechauffage := jeu.get_node_or_null("ModuleVoitures/Prechauffage") as PrechauffageVoitures
	while prechauffage != null and not prechauffage.fini:
		await get_tree().process_frame
