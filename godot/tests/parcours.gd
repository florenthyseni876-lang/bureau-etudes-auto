extends "res://tests/bilan_patron.gd"
## Un joueur simulé du jour 1 au jour 30, par la vraie simulation, pour voir où la carrière s'arrête ou s'ennuie. Rien n'est réglé dans le jeu.
##   outils/parcours.sh employe|cumul|patron [graine] [mains|auto] [jours]
## employe : apprenti, mécanicien, puis chaque maison qui veut de lui ; cumul : reprend le Garage du Coin, recrute, puis travaille ailleurs en le
## gardant ; patron : reprend le garage, y travaille, monte une équipe, achète.
## Le joueur : suit l'objectif affiché, s'inscrit dès qu'il peut, réussit un examen ou un entretien 4 fois sur 5, fait un stage quand il ne lui manque
## qu'un niveau, rend une voiture sur quatre avec un petit défaut. À la main (`mains`), une réparation prend 75 min + 2 × la durée du barème et
## donne toute l'expérience ; `direct` : fait d'abord le stage qui ouvre la suite, le CAP ensuite ; `ventoux` : s'arrête à l'embauche ; `attend` : ne va jamais chercher une pièce au magasin ; `magasin` : hypothèse, le patron va chercher les pièces au lieu d'attendre l'express ; `loin` : achète aussi un troisième et un quatrième garage, en cumul compris ; `un_garage` : n'en achète pas d'autre ; `seul`, `un` : patron sans salarié, avec un seul ; `auto` : à la main jusqu'à ce que le travail automatique se débloque, puis automatique (25 min + barème, moitié
## `fonde` : va jusqu'à sa marque. L'employé diplômé entre au Centre technique et y fait sa mission chaque jour (la voiture de base la plus proche,
## puis les conseils du jeu) ; dès que les conditions sont réunies, chacun fonde, et la partie s'arrête.
## Façons de jouer : `prix`, le patron monte son taux horaire de 10 % après une semaine où trois clients sont repartis, le baisse de 5 % sinon ;
## `conseil`, il le monte seulement quand son garage a au moins 60 de réputation (4 étoiles), et revient au tarif normal en dessous. Hypothèse, pas dans le jeu :
## `etoile`, une bonne note compte double pour les étoiles du garage ; `soigneux`, un petit défaut sur dix voitures au lieu d'une sur quatre.
## de l'expérience). Une ligne JOUR par jour : ce qui est nouveau, l'objectif affiché, l'argent, ce qu'il pourrait acheter, les pertes.

var parcours := "employe"
var mains := true
var hasard := RandomNumberGenerator.new()
var neuf: Array[String] = []          ## ce qui est nouveau aujourd'hui
var pertes := {}                      ## message de perte → nombre
var deja := {}                        ## travaux déjà vus, conditions déjà atteintes
var niveaux := {}
var notes := {}
var attentes := 0                     ## voitures mises en attente d'une pièce
var retards := 0
var rendues := 0
var but := ""
var but_depuis := 1
var buts := []
var creux := []                       ## [jour, minute, durée, pourquoi]
var _creux_en_cours := []
var cherchees := 0
var investi := 0.0
var equipe_rendues := 0
var sans_pont := 0                    ## minutes où une voiture était prête à réparer, mais aucun pont libre
var soir_sans_pont := 0               ## dont le soir, garage fermé
var depots_faits := 0
var _pont_pris := false
var _ma_place := []                   ## sa propre voiture tient le pont le temps de sa réparation : [position, cap] d'avant
var creux_du_jour := 0
var _messages_des := 1 << 30          ## `messages=N` : écrit chaque message affiché à partir du jour N
var fin_travail := 0.0
var reel := 0.0                       ## heures réelles jouées : du réveil au coucher, une minute de jeu par seconde


func _derouler() -> void:
	var args := OS.get_cmdline_user_args()
	parcours = args[0] if args.size() > 0 else "employe"
	var graine := int(args[1]) if args.size() > 1 else 1
	mains = not "auto" in args
	for x: String in args:
		if x.begins_with("messages="):
			_messages_des = int(x.trim_prefix("messages="))
	var jours := int(args[3]) if args.size() > 3 else 30
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate() as Jeu
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	for i in 10:
		await get_tree().process_frame
	await _voitures_calculees()
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	seed(graine)
	hasard.seed = graine
	a._rng.seed = graine
	car.employes.rng.seed = graine
	car.patron.rng.seed = graine
	var messages := []
	Interface.detournees = messages
	Partie.jour = 1
	Partie.minute = 480.0
	jeu.descendre()
	Partie.evenement.connect(_evenement)
	car.embaucher("apprenti")
	neuf.append("apprenti au Garage du Coin")
	var libre_a := 0.0
	for jour in range(1, jours + 1):
		if "ventoux" in args and car.c.emp == "ventoux":      # on ne mesurait que le temps pour y arriver
			break
		if jour > 1:
			neuf.clear()
		_matin(car)
		if "fonde" in args:
			if await _vers_la_marque(car):
				print("MARQUE;%s;%d;jour %d;%.1f h réelles;%s" % [parcours, graine, jour, reel, "investisseurs %.0f M€, réputation %.0f" % [car.c.foundedIn.investisseurs / 1e6, a.reputation]])
				break
		var avant := _avoir(car)
		var r0 := rendues
		var occupe := 0.0
		while Partie.jour == jour and Partie.minute < 1435.0:
			Partie.minute += 1.0
			_arrivees()
			var t := a.t_abs()
			if t >= libre_a:
				var duree := 0.0
				_rendre_le_pont()
				if a.zone_emploi() != "" and a.ouvert():
					duree = _travailler(false)
				elif Partie.minute > ReglesAtelier.FERMETURE:
					duree = _travailler(true)
				if duree <= 0.0:
					duree = _chercher_la_piece(car)
				_creux(car, duree)
				if duree <= 0.0 and _pont_pris:
					sans_pont += 1
					if not a.ouvert():
						soir_sans_pont += 1
				if duree > 0.0:
					occupe += duree
					libre_a = t + duree
					fin_travail = Partie.minute + duree
			await get_tree().process_frame
			_lire(messages)
		Partie.minute = 1439.99
		while Partie.jour == jour:
			await get_tree().process_frame
		Partie.minute = 475.0
		for i in 3:
			await get_tree().process_frame
		_lire(messages)
		_journal(car, jour, _avoir(car) - avant, rendues - r0, occupe)
	creux.sort_custom(func(x: Array, y: Array) -> bool: return x[2] > y[2])
	for x: Array in creux.slice(0, 8):
		print("CREUX jour %d à %s : %d min · %s" % [x[0], Immobilier.heure(int(x[1])), x[2], x[3]])
	print("CREUX;%d;plus de 5 min réelles : %d;pièces allées chercher : %d" % [graine, creux.filter(func(x: Array) -> bool: return x[2] > 300).size(), cherchees])
	print("FIN;%s;%s;%d;" % [parcours, "mains" if mains else "auto", graine] + "notes %s;retards %d;attentes %d;pertes %s;buts %s" % [notes, retards, attentes, pertes, buts])
	Interface.detournees = null
	Fermeture.quitter(get_tree(), 0)


## Heures d'ouverture où le joueur n'a rien à faire, d'affilée (une minute de jeu = une seconde réelle).
func _creux(car: Carriere, duree: float) -> void:
	var a := jeu.atelier
	if duree > 0.0 or a.zone_emploi() == "" or not a.ouvert():
		_creux_en_cours = []
		return
	if _creux_en_cours.is_empty():
		var l := a.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") == "travail").map(func(o: Dictionary) -> String:
			var p := {"rupture": a.auto_absentes(o)}
			return "%s%s, manque %s" % [", ".join(o.ordre), " panne %s%s" % [o.symp.c, "" if Diagnostic.trouvee(o) else " (pas trouvée)"] if o.get("symp") is Dictionary else "",
				p.rupture])
		_creux_en_cours = [Partie.jour, Partie.minute, 0, ""]
		creux.append(_creux_en_cours)
		_creux_en_cours[3] = "%s, %.0f € ; au garage : %s ; objectif « %s »" % [car.c.emp, Partie.argent, "rien" if l.is_empty() else " | ".join(l), car.objectif_courant().get("titre", "")]
	_creux_en_cours[2] += 1
	creux_du_jour += 1


## Il suit l'objectif « Pièce en attente » : achat au magasin, remboursé à la facture ; l'aller-retour prend le temps que le jeu annonce.
func _chercher_la_piece(car: Carriere) -> float:
	var a := jeu.atelier
	if "magasin" in OS.get_cmdline_user_args() and a.ouvert() and a.payeur(a.zone_travail()) == "biz":      # hypothèse : le patron annule la commande express et va chercher la pièce
		for o: Dictionary in a.ordres_de(a.zone_travail()):
			if o.get("etat", "") == "travail" and not o.has("staff") and float(o.get("attendLivraison", 0.0)) > a.t_abs() + _trajet(str(o.zone)) + StockAtelier.GAIN_MIN:
				for id: String in a.auto_absentes(o):
					for c: Dictionary in a.stock.cmd.duplicate():
						if c.lieu == str(o.zone) and (c.items as Dictionary).has(id):
							a.stock.cmd.erase(c)
							a.mouvement(float(c.cout), "Commande annulée", str(o.zone))
							for k: String in c.items:
								a.mouvement(-float(Catalogues.piece(k).prix) * int(c.items[k]), "Pièces au magasin", str(o.zone))
								a.stock.ajouter(str(o.zone), k, int(c.items[k]))
							break
				o.erase("attendLivraison")
				cherchees += 1
				return _trajet(str(o.zone))
	var g := car.attente_piece() if a.ouvert() and not "attend" in OS.get_cmdline_user_args() else {}
	if g.get("zone", "") != "pieces":
		return 0.0
	var o := a.ordre_par_id(str(g.attente))
	for id: String in a.auto_absentes(o):
		var prix := float(Catalogues.piece(id).prix)
		Partie.argent -= prix
		o.avance = float(o.avance) + prix
		a.stock.ajouter(str(o.zone), id)
	o.erase("attendLivraison")
	cherchees += 1
	return _trajet(str(o.zone))


## Aller-retour au magasin : estimé par le jeu, ou « trajet=N » minutes.
func _trajet(zone: String) -> float:
	for x: String in OS.get_cmdline_user_args():
		if x.begins_with("trajet="):
			return float(x.trim_prefix("trajet="))
	return float(StockAtelier.magasin_proche(zone).get("minutes", 90.0))


func _avoir(car: Carriere) -> float:
	var t := Partie.argent
	for z: String in car.garages_possedes():
		t += float(car.societe(z).compte)
	return t


func _evenement(nom: String, d: Dictionary) -> void:
	match nom:
		"carriere:emploi":
			neuf.append("EMPLOI " + str(d.id))
		"carriere:diplome":
			neuf.append("DIPLÔME " + str(d.id))
		"atelier:voiture_rendue":
			rendues += 1
			_etoile(d)
			if d.get("depot", false):
				depots_faits += 1
			notes[int(d.note)] = int(notes.get(int(d.note), 0)) + 1
			_une_fois("travail", str(d.symptome) if d.get("symptome") != null else ", ".join((d.travaux as Array).map(func(i: Variant) -> String: return str(i))))
		"atelier:voiture_equipe":
			equipe_rendues += 1
			_etoile(d)
		"atelier:client_parti":
			_perdu("client parti (%s)" % d.raison)


func _etoile(d: Dictionary) -> void:
	var pa := (jeu.get_meta("carriere") as Carriere).patron
	if "etoile" in OS.get_cmdline_user_args() and int(d.get("note", 0)) >= 4 and pa.mine(str(d.get("zone", ""))):
		pa._aj_rep(str(d.zone), 0.2)


func _une_fois(genre: String, quoi: String) -> void:
	if not deja.has(genre + quoi):
		deja[genre + quoi] = true
		neuf.append("%s : %s" % [genre, quoi.left(40)])


func _perdu(quoi: String) -> void:
	pertes[quoi] = int(pertes.get(quoi, 0)) + 1


func _lire(messages: Array) -> void:
	for m: Array in messages:
		var t := str(m[0])
		if Partie.jour >= _messages_des:
			print("MESSAGE;%d;%.1f;%s;%s" % [Partie.jour, Partie.minute, m[1], t])
		if "objectif atteint" in t or "contrat" in t:
			neuf.append(t.left(110))
		if str(m[1]) in ["attention", "alerte"]:
			var cle := t
			for x: String in ["trop d'attente à l'accueil", "s'impatiente", "trop d'attente chez", "trop d'attente au", "trop d'attente. Votre", "pièce manquante", "démissionne", "augmentation", "découvert", "manqué", "garantie", "insuffisant"]:
				if x in t:
					cle = x
			_perdu(cle.left(90))
	messages.clear()


# ═══════════ Ses décisions, chaque matin ═══════════

func _matin(car: Carriere) -> void:
	var avant := _avoir(car)
	var retenue := _retenues(car)
	_decider(car)
	investi += avant - _avoir(car) - (_retenues(car) - retenue)      # diplômes, stages, outils, réserve agrandie, garage acheté : pas une perte


## Vrai si la marque est fondée ce matin.
func _vers_la_marque(car: Carriere) -> bool:
	if car.peut_fonder(float(ReglesCarriere.donnees().fondation.capital)):
		return car.fonder_marque("Automobiles Essai")
	if parcours != "employe":
		return false
	if car.c.emp != "ing" and (car.c.dipl as Dictionary).has("ing") and MissionsBE.postuler(car):
		neuf.append("ingénieur au Centre technique")
	if car.c.emp == "ing" and MissionsBE.mission_possible(car):
		var m := MissionsBE.nouvelle(car)
		if not _voitures.has(m.titre):
			_voitures[m.titre] = await _voiture_pour(m)
		var r := MissionsBE.soumettre(car, _voitures[m.titre])
		neuf.append("mission « %s » %.1f/20, grade %d" % [m.titre, r.note, int(car.c.grade)])
		_missions += 1
	return false


var _voitures := {}             ## mission → ce qu'il rend, réglé une fois
var _missions := 0

func _voiture_pour(mission: Dictionary) -> EntrepriseBE:
	var e := LibreBE.new({})
	var base := ""
	var note := -1.0
	for k: String in OutilsBE.table("PRESETS"):
		e.charger_base(k)
		var n := float(MissionsBE.evaluer(mission, e).note)
		if n > note:
			note = n
			base = k
	e.charger_base(base)
	for i in 14:
		var r: Dictionary = await ConseilBE.chercher(mission, e.S, jeu)
		if (r.changes as Array).is_empty() and r.base == "":
			break
		if r.base != "":
			e.charger_base(r.base)
		for x: Array in r.changes:
			ConceptionBE.choisir(x[0], x[1], e.S)
			e.calculer()
	return e


func _retenues(car: Carriere) -> float:
	var t := 0.0
	for z: String in car.garages_possedes():
		t += float(car.societe(z).ex.pfu)
	return t


func _decider(car: Carriere) -> void:
	var a := jeu.atelier
	var c := car.c
	for k: String in ReglesAtelier.competences():
		var n := car.niveau(k)
		if n > int(niveaux.get(k, 1)):
			neuf.append("%s niveau %d" % [k, n])
		niveaux[k] = n
	if car.examen_ouvert():
		var ok := hasard.randf() < 0.8
		if not ok:
			neuf.append("examen raté")
		car.resultat_examen(ok)
	for o: String in ["cle_dyn", "valise"]:
		if not a.inventaire.outils.has(o) and Partie.argent > float(ReglesAtelier.outils_catalogue()[o].prix) + 100.0:
			if a.acheter_outil(o) == "":
				neuf.append("achat " + o)
	# le garage à reprendre, sauf pour qui reste employé
	if "emprunt" in OS.get_cmdline_user_args() and parcours != "employe" and not c.coin and c.emp == "meca" and Partie.argent < 1800.0 \
			and ReglesCarriere.tout_ok(ReglesCarriere.reprise().req, car.profil()):
		var pret := car.pret_utile(1800.0 - Partie.argent)
		if pret > 0.0 and car.emprunter(pret):
			neuf.append("inscrit : prêt de %.0f €" % pret)
	if parcours != "employe" and not c.coin and car.raison_reprise() == "":
		neuf.append("REPRISE : " + car.reprendre_garage())
	for z: String in car.garages_possedes():
		_gerer(car, z)
	# un entretien d'embauche
	if c.emp != "ing" and (parcours == "employe" or (parcours == "cumul" and c.coin and car.employes.effectif("garage1") >= 1)):
		for id: String in ["brivio", "aurele", "ventoux"]:
			var rang := ["ventoux", "aurele", "brivio"]
			if rang.find(str(c.emp)) >= rang.find(id) or not ReglesCarriere.tout_ok(ReglesCarriere.emploi(id).req, car.profil()) or int(c.refus.get(id, 0)) > Partie.jour:
				continue
			if hasard.randf() < 0.8:
				car.embaucher(id)
			else:
				c.refus[id] = Partie.jour + ReglesCarriere.REFUS_JOURS
				neuf.append("refusé chez " + id)
			break
	# formations : le prochain diplôme, sinon le stage du niveau qui manque ; `direct` : le stage utile tout de suite, le CAP après
	var direct := "direct" in OS.get_cmdline_user_args()
	var presse: bool = direct and c.emp == "meca" and _niveau_manquant(car) != "" and car.stage_obligatoire(_niveau_manquant(car))
	if c.form == null and not presse and not (direct and parcours == "patron" and c.emp == "meca" and not c.coin):
		for id: String in ["cap", "bts", "ing"]:
			if (c.dipl as Dictionary).has(id):
				continue
			var d := ReglesCarriere.diplome(id)
			if ReglesCarriere.tout_ok(d.req, car.profil()):
				if car.inscrire_diplome(id) == "":
					neuf.append("inscrit : " + id)
			break
	if c.form == null and ((c.dipl as Dictionary).has("cap") or direct and c.emp == "meca"):
		var k := _niveau_manquant(car)
		if k != "" and Partie.argent > (300.0 if car.stage_obligatoire(k) else 1500.0) and car.inscrire_stage(k) == "":
			neuf.append("stage : " + k)
	_conditions_atteintes(car)
	# immobilier : le plus cher qu'il puisse prendre en gardant un tiers de son argent
	var but_ := car.objectif_courant()
	var titre := str(but_.get("titre", "—"))
	if titre != but:
		if but != "":
			buts.append("%s (jours %d à %d)" % [but, but_depuis, Partie.jour - 1])
		but = titre
		but_depuis = Partie.jour


## La compétence à un niveau de la prochaine étape visée : diplôme, reprise ou emploi.
func _niveau_manquant(car: Carriere) -> String:
	var reqs := []
	if parcours != "employe" and not car.c.coin:
		reqs.append(ReglesCarriere.reprise().req)
	if parcours != "patron":
		for id: String in ["ventoux", "aurele", "brivio"]:
			reqs.append(ReglesCarriere.emploi(id).req)
	for id: String in ["bts", "ing"]:
		if not (car.c.dipl as Dictionary).has(id):
			reqs.append(ReglesCarriere.diplome(id).req)
			break
	if "direct" in OS.get_cmdline_user_args() and not reqs.is_empty():      # ce que seul un stage débloque, d'abord
		for k: String in reqs[0].get("niv", {}):
			if car.stage_obligatoire(k):
				return k
	for r: Dictionary in reqs:
		for k: String in r.get("niv", {}):
			if car.niveau(k) < int(r.niv[k]):
				return k
	return ""


func _conditions_atteintes(car: Carriere) -> void:
	var marque := car.conditions_fondation(float(ReglesCarriere.donnees().fondation.capital))
	if marque.all(func(x: Dictionary) -> bool: return x.ok):
		_une_fois("payable", "FONDER SA MARQUE (investisseurs %.0f M€)" % (car.investisseurs() / 1e6))
	for p: Dictionary in Immobilier.catalogue():
		if car.immo.a(p.id):
			continue
		if car.immo.conditions_ok(p):
			if Partie.argent >= float(p.prix):
				_une_fois("payable comptant", str(p.nom))
			elif Partie.argent >= Immobilier.apport(p):
				_une_fois("payable à crédit", str(p.nom))


func _gerer(car: Carriere, z: String) -> void:
	var s := car.societe(z)
	var eq := car.employes
	var pa := car.patron
	pa.suivre_courantes(z, 1, 3)
	var suit := "conseil" in OS.get_cmdline_user_args()
	if (suit or "prix" in OS.get_cmdline_user_args()) and Partie.jour % 7 == 2:
		var partis := int(pertes.get("trop d'attente à l'accueil", 0))
		var trop := partis - _partis_avant >= 3
		if suit:
			pa.fixer_prix(z, pa.taux(z) * 1.1 if trop and pa.reputation(z) >= 60.0 else (pa.taux_base(z) if pa.reputation(z) < 60.0 else pa.taux(z)), null)
		else:
			pa.fixer_prix(z, pa.taux(z) * (1.1 if trop else 0.95), null)
		print("PRIX;%d;%s;%.0f €/h (normal %.0f);%d partis" % [Partie.jour, z, pa.taux(z), pa.taux_base(z), partis - _partis_avant])
		_partis_avant = partis
	if float(s.compte) < 150.0 and Partie.argent > 700.0:
		car.apporter(z, 500.0)
		_perdu("compte renfloué de 500 €")
	# recruter : une annonce, le meilleur CV reçu le lendemain, embauché à son prix
	var voulus := 1 if parcours == "cumul" and Partie.jour < 15 or z != "garage1" else 2      # le jeu prévient : deux ponts, un salarié suffit
	voulus = maxi(voulus, (jeu.atelier.garages[z] as GarageAtelier).ponts.size() - 1)
	for x: String in ["seul", "un"]:                       # combien de salariés au plus
		if x in OS.get_cmdline_user_args() and z == "garage1":
			voulus = mini(voulus, ["seul", "un"].find(x))
	if eq.effectif(z) < voulus and float(s.compte) > 200.0:
		var cvs: Array = (eq.G(z).cv as Array).filter(func(x: Dictionary) -> bool: return x.statut in ["nouveau", "garde", "lu"])
		if not cvs.is_empty():
			cvs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return _valeur(x) > _valeur(y))
			eq.embaucher(z, str(cvs[0].id), float(cvs[0].pret))
			neuf.append("salarié embauché")
		elif (eq.G(z).ann as Array).is_empty():
			eq.publier(z, "mecanicien", 2300.0)
			neuf.append("annonce publiée")
	for e: Dictionary in eq.staff(z):
		if e.get("demande") is Dictionary:
			eq.accepter_demande(e)
	if int(pa.G(z).niv) < Patron.NIVEAUX.size() - 1 and float(s.compte) > float(Patron.NIVEAUX[int(pa.G(z).niv) + 1].prix) + 1500.0:
		if pa.agrandir(z).ok:
			neuf.append("réserve agrandie")
	if pa.accepter(z):
		neuf.append("contrat accepté : %d voitures" % int(pa.G(z).contrat.obj))
	# dividendes chaque semaine, en laissant de quoi tourner
	if Partie.jour % 7 == 1:
		var m := floorf(minf(float(Societe.distribuable(s).payable), float(s.compte) - 2000.0))
		if m > 100.0:
			Societe.dividendes(s, m)
	var args_ := OS.get_cmdline_user_args()
	var a_acheter := ["garage5", "garage6"] if parcours == "patron" else []
	if "loin" in args_:
		a_acheter = ["garage5", "garage6", "garage7"]
	if "un_garage" in args_:
		a_acheter = []
	for g_: String in a_acheter:
		if not car.immo.a(g_) and Partie.argent > Immobilier.apport(Immobilier.bien(g_)) + ceilf(Immobilier.par_jour(Immobilier.bien(g_)) * 7.0) + 2000.0 and car.immo.raison_achat(g_, "credit") == "":
			if car.immo.acheter(g_, "credit") == "":
				car.apporter(g_, ceilf(Immobilier.par_jour(Immobilier.bien(g_)) * 7.0) + 1500.0)      # ce que le jeu conseille : une semaine, et de quoi recruter
				neuf.append("ACHAT %s à crédit" % g_)


var _partis_avant := 0

func _valeur(cv: Dictionary) -> float:
	var t := 0.0
	for k: String in ReglesEmployes.WORKC:
		t += float(cv.decl.get(k, 0))
	return t


# ═══════════ Ses réparations ═══════════

## Pendant sa réparation, le pont est pris : l'équipe ne peut pas y poser un client.
func _tenir_le_pont(zone: String, i: int) -> void:
	var v := jeu.voiture
	_ma_place = [v.global_position, v.physique.ry]
	var p := (jeu.atelier.garages[zone] as GarageAtelier).ponts[i]
	v.placer(p.global_position, p.global_rotation.y)


func _rendre_le_pont() -> void:
	if not _ma_place.is_empty():
		jeu.voiture.placer(_ma_place[0], float(_ma_place[1]))
		_ma_place = []


func _travailler(depots: bool) -> float:
	var a := jeu.atelier
	_pont_pris = false
	for etat: String in ["travail", "accueil", "depot"]:
		for o: Dictionary in a.ordres.duplicate():
			if o.get("etat", "") != etat or o.has("staff") or o.has("noir") or o.has("depot") != depots or float(o.get("attendLivraison", 0.0)) > a.t_abs():
				continue
			var ponts := a.ponts_libres(str(o.zone))
			if ponts.is_empty():               # l'équipe les tient tous : il prépare (pièces commandées), puis attend
				_pont_pris = true
				if not o.has("prepare") and o.etat == "travail" and a.auto_manque(o).is_empty():
					o.prepare = true
					var m := Partie.minute
					a.auto_preparer(o)
					Partie.minute = m
				continue
			var a_la_main := mains or not a.auto_manque(o).is_empty()
			var m0 := Partie.minute
			var vrai := a.xp.duplicate()
			if a_la_main:                       # le même travail, sans attendre que l'automatique soit débloqué
				for k: String in ReglesAtelier.competences():
					a.xp[k] = maxf(float(a.xp.get(k, 0.0)), ReglesCarriere.xp_niveau(2) + 1.0)
			var r := a.travail_auto(o, false)
			if a_la_main:
				a.xp = vrai
				o.erase("auto")
			if r != "":
				Partie.minute = m0
				if float(o.get("attendLivraison", 0.0)) > a.t_abs():
					attentes += 1
				else:
					_perdu("bloqué : " + r.left(70))
				continue
			var bareme := 0.0
			for id: String in o.done:
				bareme += float(Catalogues.piece(id).mo)
			Partie.minute = m0
			if hasard.randf() < (0.1 if "soigneux" in OS.get_cmdline_user_args() else 0.25):
				o.nm = float(o.get("nm", 0.0)) + 1.0
			var pris := 75.0 + 2.0 * bareme if a_la_main else MANOEUVRES + bareme
			Partie.minute = m0 + pris                     # rendue à la fin du travail : c'est là que le retard se juge
			if a.t_ouvert() > float(o.promis) + 30.0 and not depots:
				retards += 1
			var g: GarageAtelier = a.garages[str(o.zone)]
			a.voiture_de(o).placer(g.places[0][0], float(g.places[0][1]))
			var suivant: float = a.prochain.get(str(o.zone), 0.0)
			a.rendre(o)
			Partie.minute = m0
			a.prochain[str(o.zone)] = maxf(suivant, a.t_abs() + 4.0)      # pendant ce travail, des clients arrivent comme d'habitude
			Interface.fermer_tout()
			_tenir_le_pont(str(o.zone), int(ponts[0]))
			return pris
	return 0.0


func _journal(car: Carriere, jour: int, gain: float, voitures: int, occupe: float) -> void:
	var a := jeu.atelier
	var n := ReglesCarriere.competences().map(func(k: Array) -> String: return "%s%d" % [str(k[0]).left(3), car.niveau(str(k[0]))])
	var compte := ""
	for z: String in car.garages_possedes():
		compte += " %s %.0f €/★%.0f" % [z, float(car.societe(z).compte), car.patron.reputation(z)]
	reel += (maxf(1150.0, minf(fin_travail, 1435.0)) - 450.0) / 3600.0      # il se couche à 19 h 10, ou après sa dernière réparation
	fin_travail = 0.0
	print("REEL;%d;%.2f;%s" % [jour, reel, " | ".join(neuf)])
	print("GAGNE;%d;%s;%.0f;creux %d;%s;%s" % [jour, car.c.emp, _avoir(car) + investi - car.du(), creux_du_jour, car.objectif_courant().get("titre", ""), str(car.objectif_courant().get("aide", "")).replace("\n", " / ")])
	print("RENDUES;%d;joueur %d;equipe %d;sans pont %d;soir %d;deposees %d" % [jour, voitures, equipe_rendues, sans_pont, soir_sans_pont, depots_faits])
	soir_sans_pont = 0
	depots_faits = 0
	equipe_rendues = 0
	sans_pont = 0
	creux_du_jour = 0
	print("JOUR %2d %s · %d voit, %d min · %+.0f € · poche %.0f €%s · rép %.0f · %s · but « %s » : %s · NEUF %s" % [jour, car.c.emp, voitures, int(occupe), gain, Partie.argent, compte, a.reputation,
		" ".join(n), but, str(car.objectif_courant().get("aide", "")).left(90), " | ".join(neuf) if not neuf.is_empty() else "RIEN"])
