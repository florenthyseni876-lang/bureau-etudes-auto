class_name Employes
extends RefCounted
## Les employés des garages à soi (portage de js/60-meca-employes.js, MWEMP, en solo) :
##   1. RECRUTER : une annonce (poste, salaire, 30 € sur le compte du garage, 21 jours) → des CV chaque matin, plus nombreux
##      et meilleurs si le salaire est haut, la réputation bonne, le garage prestigieux.
##   2. CV : compétences DÉCLARÉES (parfois enjolivées), diplômes (parfois faux), expériences, prétentions ; mettre de côté,
##      rejeter, convoquer à un entretien (le candidat vient au bureau à l'heure dite, ou ne vient pas).
##   3. ENTRETIEN : huit échanges (classe Entretien) ; embauche si l'offre et l'humeur suffisent.
##   4. AU TRAVAIL : les salariés (personnages en bleu de travail) prennent les voitures de leurs clients, vont chercher les
##      pièces à la réserve, ouvrent le capot, lèvent le pont, déposent les roues, puis rendent la voiture : la facture
##      entre au compte du garage. Erreurs possibles (pièce oubliée, pièce inutile) ; ils progressent avec l'expérience.
##   5. LE GARAGE TOURNE SEUL : salaires (+45 % de charges) chaque semaine sur le compte, humeur, fatigue, motivation,
##      demande d'augmentation, démission, maladie, licenciement (un mois d'indemnité), formation (1 200 €, 2 jours, +1).
## État (section « carriere », clé « equipe ») : {seq, g: {zid: {staff, ann, cv, rdv, next, jour, hist}}}.

var carriere: Carriere
var etat := {"seq": 0, "g": {}}
var rng := RandomNumberGenerator.new()
var rnd: Callable                      ## Callable() → [0, 1[ (tests : suite imposée, comme Math.random)
var cfg := {"erreurs": 1, "ailleurs": 0.08, "maladie": 0.03}   ## hasards (tests : 0)
var _derniere := -1.0
var photos := {}                       ## portraits déjà pris (Portrait), non enregistrés
var _pers := {}                        ## id d'employé ou de rendez-vous → Personnage
var _cible := {}                       ## id → [position, regard, pose]


func _init(car: Carriere = null) -> void:
	carriere = car
	rng.randomize()
	var r := rng   # variable locale : une fonction anonyme qui lit un membre garderait l'objet en vie pour toujours
	rnd = func() -> float: return r.randf()


func _a() -> Atelier:
	return carriere.jeu.atelier if carriere and carriere.jeu else null


func _t() -> float:
	return _a().t_abs() if _a() else Partie.jour * 1440.0 + Partie.minute


static func _c(x: float, a: float, b: float) -> float:
	return maxf(a, minf(b, x))


func _rint(a: int, b: int) -> int:
	return a + int(floor(float(rnd.call()) * float(b - a + 1)))


func _sid(prefixe: String) -> String:
	etat.seq = int(etat.seq) + 1
	return prefixe + str(int(etat.seq))


func _nom_lieu(zid: String) -> String:
	return StockAtelier.nom_lieu(zid)


# ═══════════ État ═══════════

func G(zid: String) -> Dictionary:
	var gs: Dictionary = etat.g
	if not gs.has(zid):
		gs[zid] = {"staff": [], "ann": [], "cv": [], "rdv": [], "next": 0.0, "jour": {"d": 0, "n": 0, "ca": 0.0, "notes": []}, "hist": []}
	var g: Dictionary = gs[zid]
	for k: String in ["staff", "ann", "cv", "rdv", "hist"]:
		if not g.has(k):
			g[k] = []
	return g


func peut_gerer(zid: String) -> bool:
	return carriere != null and carriere.possede(zid)


func staff(zid: String) -> Array:
	return (G(zid).staff as Array).filter(func(e: Dictionary) -> bool: return e.etat != "parti")


func employe(zid: String, id: String) -> Dictionary:
	for e: Dictionary in G(zid).staff:
		if e.id == id:
			return e
	return {}


## Salariés d'atelier présents (pour les objectifs et les contrats du patron).
func effectif(zid: String) -> int:
	return staff(zid).filter(func(e: Dictionary) -> bool: return ReglesEmployes.travaille(str(e.poste))).size()


## Un pont reste-t-il réservé au joueur dans ce garage ? Oui s'il en est le patron en titre (présent ou non) et qu'il y a au moins deux ponts.
## Employé ailleurs, il laisse tous les ponts à l'équipe. À deux, c'est le métier de l'hôte qui compte, et ce pont sert aux deux joueurs.
## (Écart voulu avec js/60, décidé par le joueur : l'équipe tenait tous les ponts, parfois la journée entière. PARITE.md.)
func pont_reserve(zid: String) -> bool:
	var g: GarageAtelier = _a().garages.get(zid)
	return g != null and g.ponts.size() > 1 and str(carriere.employeur().get("zone")) == zid


## Voitures que l'équipe peut avoir en même temps (js/60 clients) : une par salarié et une d'avance, sur les ponts qui lui reviennent. Une voiture
## déjà posée n'est jamais retirée : l'équipe la finit, et n'en prend pas d'autre tant qu'elle est au-dessus.
func limite(zid: String) -> int:
	var g: GarageAtelier = _a().garages.get(zid)
	if g == null:
		return 0
	var n := staff(zid).filter(func(e: Dictionary) -> bool: return ReglesEmployes.travaille(str(e.poste)) and e.etat != "absent").size()
	return mini(g.ponts.size() - (1 if pont_reserve(zid) else 0), n + 1)


## Un salarié d'atelier de plus aurait-il de quoi travailler ? "" si oui. Chaque voiture de l'équipe tient un pont du début à la fin, et chaque
## salarié en occupe un, plus un pour la voiture qui attend sa pièce : au-delà de « ponts − 1 » salariés, un de plus attend un tiers
## du temps (mesuré, patron employé ailleurs, 8 jours : de 49 à 56 voitures avec 2 ponts, de 42 à 82 avec 3).
func manque_de_ponts(zid: String, po: String) -> String:
	var g: GarageAtelier = _a().garages.get(zid)
	var n := effectif(zid)
	if g == null or not ReglesEmployes.travaille(po) or n == 0 or n < g.ponts.size() - 1:
		return ""
	if pont_reserve(zid):
		var reste := g.ponts.size() - 1
		return "Un pont vous reste réservé, puisque vous travaillez ici : votre équipe en a %s. Un salarié d'atelier de plus attendrait souvent son tour, et son salaire risque de ne pas être couvert. Il aurait sa place dans un garage avec plus de ponts, ou si vous preniez un emploi ailleurs." % ("un seul" if reste == 1 else str(reste))
	return "Vos %d ponts sont déjà occupés : chaque voiture de l'équipe en tient un, même pour une ampoule. Un salarié d'atelier de plus ferait à peine plus de voitures, et son salaire risque de ne pas être couvert. Il aurait sa place dans un garage avec plus de ponts." % g.ponts.size()


## Meilleur niveau de l'équipe dans une compétence (js/60 level).
func niveau(zid: String, comp: String) -> int:
	var m := 0
	for e: Dictionary in staff(zid):
		if e.etat != "absent" and ReglesEmployes.travaille(str(e.poste)):
			m = maxi(m, int(floor(float(e.sk.get(comp, 0)))))
	return m


func _chef(zid: String, sauf: Dictionary = {}) -> bool:
	for e: Dictionary in staff(zid):
		if ReglesEmployes.poste(str(e.poste)).get("chef", false) and e.etat != "absent" and e != sauf:
			return true
	return false


# ═══════════ Annonces et CV ═══════════

func publier(zid: String, po: String, sal: float) -> Dictionary:
	var g := G(zid)
	if ReglesEmployes.poste(po).is_empty():
		return {"ok": false, "why": "Poste inconnu."}
	if (g.ann as Array).size() >= 3:
		return {"ok": false, "why": "Trois annonces au plus en même temps."}
	if (g.ann as Array).any(func(a: Dictionary) -> bool: return a.poste == po):
		return {"ok": false, "why": "Une annonce existe déjà pour ce poste."}
	if staff(zid).size() >= ReglesEmployes.MAX_STAFF:
		return {"ok": false, "why": "L'équipe est au complet (%d personnes)." % ReglesEmployes.MAX_STAFF}
	Societe.op(carriere.societe(zid), -ReglesEmployes.FRAIS_ANN, "Annonce d'embauche", "ch")
	(g.ann as Array).append({"id": _sid("a"), "poste": po, "salaire": ReglesEmployes.rond(sal if sal > 0.0 else float(ReglesEmployes.poste(po).sal)), "jour": Partie.jour, "fin": Partie.jour + 21})
	return {"ok": true}


func retirer_annonce(zid: String, id: String) -> void:
	var g := G(zid)
	g.ann = (g.ann as Array).filter(func(a: Dictionary) -> bool: return a.id != id)


## Arrivée des CV du matin (js/60 arrivals) ; `force` : nombre imposé par annonce (tests).
func arrivees(zid: String, force := -1) -> int:
	var g := G(zid)
	var n := 0
	var rep := _a().reputation if _a() else 0.0
	for a: Dictionary in (g.ann as Array).duplicate():
		if Partie.jour > int(a.fin):
			(g.ann as Array).erase(a)
			Interface.notifier("L'annonce « %s » %s est arrivée à échéance." % [ReglesEmployes.poste(str(a.poste)).nom, StockAtelier.du(_nom_lieu(zid))], "info")
			continue
		var lam := ReglesEmployes.lambda_cv(float(a.salaire), str(a.poste), rep, zid)
		var k := force if force >= 0 else int(floor(lam)) + (1 if float(rnd.call()) < fmod(lam, 1.0) else 0)
		var i := 0
		while i < k and (g.cv as Array).filter(func(c: Dictionary) -> bool: return c.statut != "rejete").size() < ReglesEmployes.PILE_MAX:
			var q := ReglesEmployes.qualite_cv(float(a.salaire), str(a.poste), rep, zid, float(rnd.call()))
			(g.cv as Array).append(ReglesEmployes.cv(rnd, zid, str(a.poste), q, _sid("cv"), Partie.jour))
			n += 1
			i += 1
	g.cv = (g.cv as Array).filter(func(c: Dictionary) -> bool: return c.statut != "rejete" or Partie.jour - int(c.jour) < 3)
	if n > 0 and force < 0:
		Interface.notifier("%d nouveau%s CV (%s) : ouvrez l'ordinateur du bureau." % [n, "x" if n > 1 else "", _nom_lieu(zid)], "info")
	return n


func cv_par_id(zid: String, id: String) -> Dictionary:
	for c: Dictionary in G(zid).cv:
		if c.id == id:
			return c
	return {}


## Créneaux d'entretien (js/60 slotList) : dans 2 heures (avant 15 h), demain à 9, 11, 14 ou 16 h.
func creneaux() -> Array:
	var t := _t()
	var l := []
	if Partie.minute >= ReglesEmployes.OPEN0 and Partie.minute < 15 * 60:
		l.append({"lab": "Dans 2 heures", "due": t + 120.0})
	for h: int in [9, 11, 14, 16]:
		l.append({"lab": "Demain à %d h" % h, "due": float((Partie.jour + 1) * 1440 + h * 60)})
	return l


func convoquer(zid: String, cv_id: String, due := -1.0) -> Dictionary:
	var g := G(zid)
	var c := cv_par_id(zid, cv_id)
	if c.is_empty():
		return {"ok": false, "why": "CV introuvable."}
	if c.statut == "convoque":
		return {"ok": false, "why": ReglesEmployes.accord(c, "Déjà convoqué(e).")}
	var r := {"id": _sid("r"), "cv": cv_id, "due": due if due >= 0.0 else _t() + 60.0, "etat": "att"}
	(g.rdv as Array).append(r)
	c.statut = "convoque"
	return {"ok": true, "rdv": r}


func rdv_par_id(zid: String, id: String) -> Dictionary:
	for r: Dictionary in G(zid).rdv:
		if r.id == id:
			return r
	return {}


func fin_rdv(zid: String, r: Dictionary) -> void:
	var g := G(zid)
	(g.rdv as Array).erase(r)
	_oublier(str(r.id))


# ═══════════ Embauche, licenciement, formation, salaires ═══════════

func embaucher(zid: String, cv_id: String, sal := 0.0) -> Dictionary:
	var g := G(zid)
	var c := cv_par_id(zid, cv_id)
	if c.is_empty():
		return {}
	var e := ReglesEmployes.employe(c, _sid("e"), sal, Partie.jour, (g.staff as Array).size())
	(g.staff as Array).append(e)
	c.statut = "embauche"
	for r: Dictionary in (g.rdv as Array).duplicate():
		if r.cv == cv_id:
			fin_rdv(zid, r)
	carriere.societe(zid)
	carriere.patron.verifier_objectifs(zid)
	return e


func licencier(zid: String, id: String) -> bool:
	var g := G(zid)
	var e := employe(zid, id)
	if e.is_empty():
		return false
	var ind := float(e.salaire)
	Societe.op(carriere.societe(zid), -ind, "Indemnité de licenciement : %s" % e.nom, "ch")
	_liberer(zid, e)
	e.etat = "parti"
	(g.staff as Array).erase(e)
	_oublier(str(e.id))
	Interface.notifier(ReglesEmployes.accord(e, "%s est licencié(e) (indemnité : %s).") % [e.nom, Partie.euros(ind)], "info")
	return true


func former(zid: String, id: String) -> Dictionary:
	var e := employe(zid, id)
	if e.is_empty() or not ReglesEmployes.travaille(str(e.poste)):
		return {"ok": false, "why": "Employé introuvable."}
	if e.etat == "absent":
		return {"ok": false, "why": ReglesEmployes.accord(e, "%s est déjà absent(e).") % e.nom}
	var s := carriere.societe(zid)
	var prix := float(ReglesEmployes.FORMATION.prix)
	if float(s.compte) < prix:
		return {"ok": false, "why": "Le compte du garage ne contient que %s." % Partie.euros(float(s.compte))}
	Societe.op(s, -prix, "Formation : " + str(e.nom), "ch")
	_liberer(zid, e)
	e.etat = "absent"
	e.formation = 1
	e.absent = Partie.jour + int(ReglesEmployes.FORMATION.jours)
	Interface.notifier("%s part en formation pour %d jours." % [e.nom, int(ReglesEmployes.FORMATION.jours)], "info")
	return {"ok": true}


func augmenter(e: Dictionary) -> void:
	e.salaire = ReglesEmployes.rond(float(e.salaire) * 1.05 / 10.0) * 10.0
	e.humeur = minf(100.0, float(e.humeur) + 5.0)


func accepter_demande(e: Dictionary) -> void:
	if not (e.get("demande") is Dictionary):
		return
	e.salaire = float(e.demande.salaire)
	e.demande = null
	e.humeur = minf(100.0, float(e.humeur) + 12.0)
	e.motiv = minf(100.0, float(e.motiv) + 8.0)
	Interface.notifier(ReglesEmployes.accord(e, "%s est content(e) de l'augmentation.") % e.nom, "bien")


func refuser_demande(e: Dictionary) -> void:
	e.demande = null
	e.humeur = maxf(0.0, float(e.humeur) - 6.0)


## Chaque matin (js/60 dayStep) : CV, salaires (payés le 7e jour), retours d'absence et de formation, humeur, demandes
## d'augmentation, démissions, maladies, bilan de la veille, réapprovisionnement par le chef d'atelier.
func jour_suivant(d: int) -> void:
	if carriere == null:
		return
	for zid: String in carriere.garages_possedes():
		var g := G(zid)
		arrivees(zid)
		var l := staff(zid)
		if not l.is_empty():
			var s := carriere.societe(zid)
			for e: Dictionary in l:
				e.due = ReglesEmployes.r2(float(e.due) + float(e.salaire) / 30.0)
			if d % 7 == 0:
				var tot := 0.0
				for e: Dictionary in l:
					tot += ReglesEmployes.rond(float(e.due) * (1.0 + ReglesEmployes.TAXP))
					e.due = 0.0
				if tot > 0.0:
					Societe.op(s, -tot, "Salaires de la semaine (%d employé%s, charges comprises)" % [l.size(), "s" if l.size() > 1 else ""], "ch")
					Interface.notifier("%s : salaires payés par le compte du garage (%s)." % [_nom_lieu(zid), Partie.euros(tot)], "info")
					if float(s.compte) < 0.0:
						Interface.notifier("Le compte %s est à découvert : l'équipe s'inquiète." % StockAtelier.du(_nom_lieu(zid)), "attention")
						for e: Dictionary in l:
							e.humeur = maxf(0.0, float(e.humeur) - 10.0)
		var notes: Array = g.jour.notes
		var note: float = notes.reduce(func(a: float, b: Variant) -> float: return a + float(b), 0.0) / notes.size() if not notes.is_empty() else 3.5
		for e: Dictionary in l.duplicate():
			if e.etat == "absent":
				if d >= int(e.absent):
					e.etat = "libre"
					e.ph = "libre"
					if int(e.get("formation", 0)) == 1:
						e.formation = 0
						for k: String in ReglesEmployes.WORKC:
							e.sk[k] = minf(10.0, float(e.sk.get(k, 0)) + float(ReglesEmployes.FORMATION.gain))
						e.motiv = _c(float(e.motiv) + 10.0, 0.0, 100.0)
						Interface.notifier("%s revient de formation : +%d dans chaque compétence d'atelier." % [e.nom, int(ReglesEmployes.FORMATION.gain)], "bien")
					else:
						Interface.notifier("%s est de retour." % e.nom, "info")
				continue
			var ratio := float(e.salaire) / ReglesEmployes.marche(e)
			e.humeur = _c(float(e.humeur) + _c((ratio - 1.0) * 22.0, -7.0, 5.0) + (float(e.motiv) - 50.0) / 30.0 + (2.0 if note >= 4.0 else (-3.0 if note <= 2.0 else 0.0))
				- (3.0 if float(e.fatigue) > 70.0 else 0.0) + (float(rnd.call()) - 0.5) * 3.0, 0.0, 100.0)
			e.fatigue = maxf(0.0, float(e.fatigue) - 50.0)
			e.motiv = _c(float(e.motiv) + (float(e.humeur) - 50.0) / 25.0, 0.0, 100.0)
			if e.get("demande") is Dictionary and d - int(e.demande.jour) > 10:
				e.humeur = maxf(0.0, float(e.humeur) - 7.0)
			if not (e.get("demande") is Dictionary) and float(e.humeur) < 50.0 and d - int(e.jour) > 10 and float(rnd.call()) < 0.25 and float(e.salaire) < ReglesEmployes.marche(e) * 1.35:
				e.demande = {"salaire": ReglesEmployes.rond(float(e.salaire) * 1.1 / 10.0) * 10.0, "jour": d}
				Interface.notifier("%s demande une augmentation (%s brut/mois) : voir l'équipe." % [e.nom, Partie.euros(float(e.demande.salaire))], "attention")
			e.bas = int(e.get("bas", 0)) + 1 if float(e.humeur) < 18.0 else 0
			if int(e.bas) >= 2 or (e.get("demande") is Dictionary and d - int(e.demande.jour) > 16 and float(e.humeur) < 30.0):
				Interface.notifier("%s démissionne %s." % [e.nom, StockAtelier.du(_nom_lieu(zid))], "alerte")
				_liberer(zid, e)
				e.etat = "parti"
				(g.staff as Array).erase(e)
				_oublier(str(e.id))
				continue
			if float(rnd.call()) < float(cfg.maladie):
				e.etat = "absent"
				e.absent = d + _rint(1, 3)
				_liberer(zid, e)
				Interface.notifier("%s est malade et ne viendra pas %s." % [e.nom, ("pendant %d jours" % (int(e.absent) - d)) if int(e.absent) - d > 1 else "aujourd'hui"], "info")
		(g.hist as Array).push_front({"d": d - 1, "n": int(g.jour.n), "ca": ReglesEmployes.r2(float(g.jour.ca)),
			"note": ReglesEmployes.r2(note) if not notes.is_empty() else 0.0})
		while (g.hist as Array).size() > 14:
			(g.hist as Array).pop_back()
		g.jour = {"d": d, "n": 0, "ca": 0.0, "notes": []}
		# le chef d'atelier réapprovisionne les pièces courantes (compte du garage)
		if _chef(zid) and _a():
			var st := _a().stock
			var need := {}
			for p: Dictionary in Catalogues.pieces():
				if StockAtelier.courante(str(p.id)) and st.qte(zid, str(p.id)) + st.en_commande(zid, str(p.id)) < 2:
					need[str(p.id)] = 2
			if not need.is_empty():
				_commander(zid, need, "next")


func _commander(zid: String, need: Dictionary, mode: String) -> Dictionary:
	var s := carriere.societe(zid)
	return _a().stock.commander(zid, need, mode, "biz", _t(), func() -> float: return float(s.compte),
		func(m: float, motif: String) -> void: Societe.op(s, -m, motif, "ch"))


# ═══════════ Le travail : une minute de simulation (js/60 tickMin) ═══════════

func _ouvert() -> bool:
	return Partie.minute >= ReglesEmployes.OPEN0 and Partie.minute < ReglesEmployes.OPEN1


## Fait passer les minutes écoulées depuis le dernier appel (au plus une journée d'un coup).
func avancer() -> void:
	if _a() == null:
		return
	var t := _t()
	if _derniere < 0.0 or t < _derniere:
		_derniere = t
		return
	_derniere = Partie.rejouer(_derniere, t, minute)


func minute() -> void:
	if carriere == null or _a() == null:
		return
	var ouvert := _ouvert()
	for zid: String in carriere.garages_possedes():
		var g := G(zid)
		if (g.staff as Array).is_empty() and (g.rdv as Array).is_empty():
			continue
		if ouvert:
			carriere.gestion.minute(zid)
		for e: Dictionary in staff(zid):
			if ReglesEmployes.poste(str(e.poste)).get("accueil", false):
				_tick_accueil(zid, e)
			else:
				_tick_atelier(zid, e)
		if ouvert:                       # la nuit, personne n'arrive ni ne s'impatiente (ReglesAtelier compte les heures ouvertes)
			_clients(zid)
			_patience(zid)
		_rendez_vous(zid)
	if ouvert and int(Partie.minute) % 10 == 0:
		carriere.gestion.retours()


func voitures(zid: String) -> Array:
	return _a().ordres.filter(func(o: Dictionary) -> bool: return o.has("staff") and str(o.zone) == zid and o.get("etat", "") != "depart")


func _ordre(id: Variant) -> Dictionary:
	return _a().ordre_par_id(str(id)) if id != null else {}


## Lâche la voiture d'un salarié (fin de journée, absence, départ).
func _liberer(_zid: String, e: Dictionary) -> void:
	var o := _ordre(e.get("car"))
	if not o.is_empty():
		o.empl = null
	e.car = null
	e.plan = null
	e.ph = "libre"


func _tick_accueil(_zid: String, e: Dictionary) -> void:
	e.ph = "libre"
	if e.etat != "absent" and _ouvert():
		e.fatigue = minf(100.0, float(e.fatigue) + 0.04)


func _tick_atelier(zid: String, e: Dictionary) -> void:
	if e.etat == "absent":
		e.ph = "libre"
		return
	if not _ouvert():
		if e.get("car") != null:
			var o0 := _ordre(e.car)
			if not o0.is_empty():
				o0.empl = null
			e.car = null
			e.plan = null
		e.ph = "libre"
		e.fatigue = maxf(0.0, float(e.fatigue) - 0.2)
		return
	if e.get("car") == null or e.get("plan") == null:
		if Partie.minute >= 750 and Partie.minute < 810:
			e.ph = "pause"
			return
		var t := _t()
		var libres := voitures(zid).filter(func(o: Dictionary) -> bool:
			return o.get("empl") == null and float(o.get("attendLivraison", 0.0)) <= t and ReglesEmployes.capable(e, o))
		if libres.is_empty():
			e.ph = "libre"
			return
		libres.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.arrive) < float(y.arrive))
		var o: Dictionary = libres[0]
		o.empl = e.id
		e.car = o.id
		e.plan = ReglesEmployes.plan(e, o, ReglesEmployes.pieces_a_faire(o), ReglesEmployes.vitesse(e, _chef(zid, e)))
		e.si = 0
		e.ph = "travaille"
		return
	var c := _ordre(e.car)
	if c.is_empty() or c.get("etat", "") == "depart":
		e.car = null
		e.plan = null
		e.ph = "libre"
		return
	var plan: Array = e.plan
	if int(e.si) >= plan.size():
		_finir(zid, e, c)
		return
	var s: Dictionary = plan[int(e.si)]
	e.fatigue = minf(100.0, float(e.fatigue) + 0.12)
	if s.k == "walk":
		if not s.has("min"):
			s.min = maxi(1, ceili(_distance(zid, e, s) / ReglesEmployes.MARCHE))
			s.t = 0
		s.t = int(s.t) + 1
		if int(s.t) >= int(s.min):
			e.pos = [s.to, int(s.get("i", 0))]
			e.si = int(e.si) + 1
		return
	if s.k == "take":
		if not _prendre(zid, e, c, s):
			return
		e.si = int(e.si) + 1
		return
	if not s.has("wait"):
		s.t = 0
		s.wait = ceili(_distance(zid, e, s) / ReglesEmployes.MARCHE) if _distance(zid, e, s) > 0.6 else 0
	if int(s.wait) > 0:
		s.wait = int(s.wait) - 1
		return
	e.pos = [s.to, int(s.get("i", 0))]
	s.t = int(s.t) + 1
	if int(s.t) >= int(s.min):
		_effet(c, s)
		e.si = int(e.si) + 1
		if s.k == "diag" and c.get("symp") is Dictionary:
			c.insp[str(c.symp.c)] = 1


func _effet(c: Dictionary, s: Dictionary) -> void:
	var proche := _proche(str(c.zone))
	match str(s.k):
		"capot":
			c.st.capot = int(s.on)
		"lift":
			_a().pont_equipe_lever(c, int(s.on) == 1, not proche)
		"roues":
			if int(s.on) == 1:
				if int(s.get("av", 0)) == 1:
					c.st.av = 1
				if int(s.get("ar", 0)) == 1:
					c.st.ar = 1
			else:
				c.st.av = 0
				c.st.ar = 0
		"part":
			c.rem[str(s.id)] = 1
			c.done[str(s.id)] = 1
			if (c.parts as Dictionary).has(s.id):
				c.parts[s.id].u = 0


## Prendre les pièces à la réserve (js/60 takeParts) ; s'il en manque, commande express sur le compte du garage.
func _prendre(zid: String, e: Dictionary, c: Dictionary, s: Dictionary) -> bool:
	var st := _a().stock
	var manque := []
	var porte: Array = e.get("carry", [])
	for id: String in s.ids:
		if not (c.parts as Dictionary).has(id) or c.parts[id].has("na") or porte.has(id):
			continue
		if st.prendre(zid, id):
			porte.append(id)
		else:
			manque.append(id)
	e.carry = porte
	if manque.is_empty():
		return true
	for id: String in porte:
		st.ajouter(zid, id, 1)
	e.carry = []
	var need := {}
	for id: String in manque:
		if st.qte(zid, id) + st.en_commande(zid, id) < 1:
			need[id] = 1
	var due := 0.0
	if not need.is_empty():
		var r := _commander(zid, need, "express")
		if r.ok:
			due = float(r.ord.due)
	if due == 0.0:
		for cm: Dictionary in st.commandes(zid):
			if manque.any(func(id: String) -> bool: return (cm.items as Dictionary).has(id)) and (due == 0.0 or float(cm.due) < due):
				due = float(cm.due)
	var noms := ", ".join(manque.map(func(id: String) -> String: return str(Catalogues.piece(id).nom).to_lower()))
	if due > 0.0:
		c.attendLivraison = due
		Interface.notifier("%s attend une pièce (%s) : livraison %s." % [e.nom, noms, StockAtelier.texte_echeance(int(due), _t())], "info")
	else:
		c.attendLivraison = _t() + 240.0
		if int(e.get("alerte", -9)) < Partie.jour - 1:
			e.alerte = Partie.jour
			Interface.notifier("%s : pièce manquante (%s) et le compte ne permet pas de la commander." % [_nom_lieu(zid), noms], "attention")
	c.empl = null
	e.car = null
	e.plan = null
	e.ph = "attente"
	return false


## Voiture finie (js/60 finishCar) : erreur possible, rendue, statistiques, progression.
func _finir(zid: String, e: Dictionary, c: Dictionary) -> void:
	var g := G(zid)
	var ids: Array = (c.ordre as Array).duplicate()
	if c.get("symp") is Dictionary:
		ids.append(str(c.symp.c))
	var err := ""
	var txt := ""
	var pe := ReglesEmployes.proba_erreur(e, _chef(zid, e))
	if int(cfg.erreurs) == 2 or (int(cfg.erreurs) == 1 and float(rnd.call()) < pe):
		if (ids.size() >= 2) if int(cfg.erreurs) == 2 else (float(rnd.call()) < 0.5 and not ids.is_empty()):
			var id: String = ids[-1]
			if (c.done as Dictionary).has(id):
				(c.done as Dictionary).erase(id)
				err = "oublie"
				txt = "%s a oublié de remonter : %s." % [e.nom, str(Catalogues.piece(id).nom).to_lower()]
		else:
			for p: Dictionary in Catalogues.pieces():
				var pid := str(p.id)
				if not (c.done as Dictionary).has(pid) and not ids.has(pid) and (c.parts as Dictionary).has(pid) and not c.parts[pid].has("na") and str(p.zone) == "capot" and int(p.niv) <= 1 and pid != "ampoules":
					c.done[pid] = 1
					err = "inutile"
					txt = "%s a changé une pièce inutile (%s)." % [e.nom, str(p.nom).to_lower()]
					break
	c.errK = err if err != "" else null
	var job := _a().rendre_equipe(c, str(e.id))
	e.car = null
	e.plan = null
	e.ph = "libre"
	e.carry = []
	if job.is_empty():
		return
	e.stats.voitures = int(e.stats.voitures) + 1
	e.stats.note = int(e.stats.note) + int(job.note)
	e.stats.ca = ReglesEmployes.r2(float(e.stats.ca) + float(job.facture))
	g.jour.n = int(g.jour.n) + 1
	g.jour.ca = ReglesEmployes.r2(float(g.jour.ca) + float(job.facture))
	(g.jour.notes as Array).append(int(job.note))
	e.humeur = _c(float(e.humeur) + (1.5 if int(job.note) >= 4 else (-3.0 if int(job.note) <= 2 else 0.0)), 0.0, 100.0)
	var comp: Dictionary = job.get("competences", {})
	for k: String in comp:
		var sk := float(e.sk.get(k, 0))
		e.sk[k] = minf(10.0, sk + minf(0.12, float(comp[k]) / 900.0) * (1.5 if sk < 4.0 else 1.0))
	if err != "":
		e.stats.erreurs = int(e.stats.erreurs) + 1
		Interface.notifier("%s Le client est %s." % [txt, "mécontent" if int(job.note) <= 2 else "moins satisfait"], "attention")
	elif int(job.note) >= 5 and _proche(zid):
		Interface.notifier("%s rend la %s : client ravi (%s)." % [e.nom, job.voiture, Partie.euros(float(job.facture))], "bien")


## Clients des garages tenus par des employés (js/60 clients).
func _clients(zid: String) -> void:
	var g := G(zid)
	var l := staff(zid)
	var w := l.filter(func(e: Dictionary) -> bool: return ReglesEmployes.travaille(str(e.poste)) and e.etat != "absent")
	if w.is_empty() or not _ouvert() or _t() < float(g.next) or not PrechauffageVoitures.pret(carriere.jeu):
		return
	var garage: GarageAtelier = _a().garages.get(zid)
	if garage == null:
		return
	if joueur_gene(zid) or _a().pont_se_libere(zid):
		return                               # `next` ne bouge pas : le client passe dès que la place est libre, même après une sauvegarde
	var lim := limite(zid)
	var rec := l.any(func(e: Dictionary) -> bool: return ReglesEmployes.poste(str(e.poste)).get("accueil", false) and e.etat != "absent")
	var r: Array = ReglesAtelier.RYTHME.get(zid, [10, 24])
	var flux := carriere.patron.flux(zid)
	var rep := _a().reputation
	g.next = _t() + maxf(6.0, ReglesEmployes.rond(float(_rint(int(r[0]), int(r[1]))) * (0.8 if rec else 1.1) * (1.0 - _c(rep / 260.0, 0.0, 0.3)) / sqrt(float(w.size())) / flux))
	var est_plein := voitures(zid).size() >= lim
	carriere.gestion.plein(zid, est_plein)
	if est_plein:
		carriere.depots.passer(zid)      # l'équipe ne peut pas le prendre : il laisse sa voiture au patron, s'il en reste à venir aujourd'hui
	if est_plein or carriere.gestion.garantie_due(zid):
		return   # atelier plein, ou pont gardé pour un client qui revient sous garantie (js/65)
	var o := client(zid, {})
	if o.is_empty():
		return
	for e: Dictionary in l:
		if ReglesEmployes.poste(str(e.poste)).get("accueil", false) and e.etat != "absent":
			o.acc = e.id   # client accueilli (estimation de ce que rapporte l'accueil)
			break
	if rec and _proche(zid):
		Interface.notifier("%s : l'accueil reçoit %s (%s)." % [_nom_lieu(zid), o.client, _a().nom_voiture(o)], "info")


const GENE_MAX := 60.0        ## min de jeu (autant de secondes réelles) : au-delà, la voiture se pose même si le joueur manœuvre encore
var _gene_depuis := {}         ## « garage:qui » → heure depuis laquelle le joueur fait attendre ce client-là

## La voiture d'un client de l'équipe se pose directement sur le pont : pas devant le joueur qui manœuvre dans la cour ou le garage, ni sur lui.
## `qui` : « client » ou « garantie », chacun son délai (l'un ne doit pas remettre celui de l'autre à zéro). À deux, l'invité compte autant.
func joueur_gene(zid: String, qui := "client") -> bool:
	var g := _garage(zid)
	if g == null or carriere.jeu.pieton == null or _a().ponts_libres(zid).is_empty():
		return false
	var cle := zid + ":" + qui
	var salle: Garage = Garage.par_zone.get(zid)
	if _joueurs().any(func(x: Array) -> bool: return x[1] and (g.dans_la_cour(x[0]) or is_instance_valid(salle) and salle.interieur.has_point(Vector2(x[0].x, x[0].z)))):
		if not _gene_depuis.has(cle):
			_gene_depuis[cle] = _t()
		if _t() - float(_gene_depuis[cle]) < GENE_MAX:
			return true
	if _pont_degage(zid) < 0:
		return true                          # délai gardé : le client passe dès que le joueur s'écarte
	_gene_depuis.erase(cle)
	return false


## [où, au volant ?] de chaque joueur : nous, et l'ami à deux.
func _joueurs() -> Array:
	var jeu := carriere.jeu
	var au_volant := jeu.mode == "volant" and jeu.voiture_conduite != null
	var l := [[jeu.voiture_conduite.global_position if au_volant else jeu.pieton.global_position, au_volant]]
	var duo := jeu.get_node_or_null("PartieADeux") as PartieADeux
	if duo and is_instance_valid(duo.presence) and not duo.presence.etat.is_empty():
		var p := duo.presence.position_ami()
		l.append([Vector3(p.x, 0.0, p.y), bool(duo.presence.etat.vo)])
	return l


## Le premier pont libre où aucun joueur ne se trouve, à pied ou en voiture ; -1 s'ils les occupent tous.
func _pont_degage(zid: String) -> int:
	var g := _garage(zid)
	var joueurs := _joueurs()
	for i: int in _a().ponts_libres(zid):
		var repere := (g.ponts[i] as PontElevateur).global_transform.affine_inverse()
		if joueurs.all(func(x: Array) -> bool:
			var d: Vector3 = repere * (x[0] as Vector3)
			var emprise := Vector2(2.3, 5.0) if x[1] else Vector2(1.4, 2.9)       # d'une voiture à l'autre, ou d'une voiture à quelqu'un
			return absf(d.x) > emprise.x or absf(d.z) > emprise.y):
			return i
	return -1


## Fait arriver un client chez l'équipe (js/60 spawnFor) ; {} si personne ne travaille ou si aucun pont n'est libre.
func client(zid: String, options: Dictionary) -> Dictionary:
	if options.has("garantie") and pont_reserve(zid) and voitures(zid).size() >= limite(zid):
		return {}                        # un retour sous garantie ne prend pas le pont du patron : il viendra à lui (Gestion.retours)
	var cap := 0
	for e: Dictionary in staff(zid):
		if e.etat != "absent" and ReglesEmployes.travaille(str(e.poste)):
			cap = maxi(cap, 1)
			for k: String in ReglesEmployes.WORKC:
				cap = maxi(cap, int(floor(float(e.sk.get(k, 0)))))
	if cap == 0:
		return {}
	var equipe := {"niveaux": func(comp: String) -> int: return niveau(zid, comp), "niv_max": mini(cap, 5), "pont": _pont_degage(zid)}
	if dernier_pont(zid) and not options.has("garantie"):
		equipe["accepte"] = _finie_ce_soir.bind(zid)
	return _a().client_equipe(zid, options, equipe)


## Le dernier pont libre, quand des voitures déposées attendent le patron employé ailleurs : l'équipe n'y prend qu'une voiture qu'elle pense
## finir avant la fermeture, pour qu'il le trouve libre en rentrant. (Écart voulu avec js/60, décidé par le joueur. PARITE.md.)
func dernier_pont(zid: String) -> bool:
	return not pont_reserve(zid) and _a().ponts_libres(zid).size() == 1 and depose_attend(zid)


## Une voiture déposée attend-elle le patron dans ce garage, commencée ou non ?
func depose_attend(zid: String) -> bool:
	return _a().ordres.any(func(o: Dictionary) -> bool: return str(o.zone) == zid and o.has("depot") and o.get("etat", "") in ["depot", "travail"])


const MARGE_VOITURE := 12.0        ## minutes de marche et d'attente entre deux voitures
const ATTENTE_PIECE := 90.0        ## livraison express d'une pièce qui manque

## L'équipe pense-t-elle finir cette voiture avant la fermeture ? Le premier salarié capable qui se libère la prend, après les voitures qui
## attendent déjà ; livraison express s'il manque une pièce ; pause de midi.
func _finie_ce_soir(o: Dictionary, zid: String) -> bool:
	var pieces := ReglesEmployes.pieces_a_faire(o)
	var manque := pieces.any(func(id: String) -> bool: return _a().stock.qte(zid, id) < 1)
	for e: Dictionary in staff(zid):
		if e.etat == "absent" or not ReglesEmployes.travaille(str(e.poste)) or not ReglesEmployes.capable(e, o):
			continue
		var t := Partie.minute
		if e.get("plan") is Array:
			for i in range(int(e.si), (e.plan as Array).size()):
				t += 1.0 if e.plan[i].k == "walk" else float(e.plan[i].get("min", 0))
		for x: Dictionary in voitures(zid):
			if x.get("empl") == null:
				t = maxf(t, float(x.get("attendLivraison", 0.0)) - Partie.jour * 1440.0) + _duree(zid, e, x)
		t += _duree(zid, e, o) + (ATTENTE_PIECE if manque else 0.0)
		if Partie.minute < 750.0 and t > 750.0:
			t += 60.0
		if t < float(ReglesEmployes.OPEN1):
			return true
	return false


## Durée estimée d'une voiture pour ce salarié, en minutes.
func _duree(zid: String, e: Dictionary, o: Dictionary) -> float:
	var t := MARGE_VOITURE
	for s: Dictionary in ReglesEmployes.plan(e, o, ReglesEmployes.pieces_a_faire(o), ReglesEmployes.vitesse(e, _chef(zid, e))):
		t += float(s.get("min", 0))
	return t


## Un client de l'équipe trop longtemps sans nouvelles reprend sa voiture (js/60 patience).
func _patience(zid: String) -> void:
	for o: Dictionary in voitures(zid):
		if _a().t_ouvert() - float(o.ot0) > ReglesEmployes.PATIENCE_EQUIPE:
			for e: Dictionary in staff(zid):
				if e.get("car") == o.id:
					_liberer(zid, e)
			_a().retirer_equipe(o)
			_a().reputation = _c(ReglesEmployes.r2(_a().reputation - 2.0), 0.0, 100.0)
			Interface.notifier("%s a repris sa %s : trop d'attente %s." % [o.client, _a().nom_voiture(o), StockAtelier.au(_nom_lieu(zid))], "attention")


func _rendez_vous(zid: String) -> void:
	var g := G(zid)
	for r: Dictionary in (g.rdv as Array).duplicate():
		var c := cv_par_id(zid, str(r.cv))
		if c.is_empty():
			fin_rdv(zid, r)
			continue
		if r.etat == "att" and _t() >= float(r.due):
			if float(c.perso.ponct) < 0.3 and float(rnd.call()) < 0.3:
				c.statut = "rejete"
				fin_rdv(zid, r)
				Interface.notifier(ReglesEmployes.accord(c, "%s ne s'est pas présenté(e) à l'entretien.") % c.nom, "attention")
				continue
			r.etat = "arrive"
			r.arr = _t()
			Interface.notifier(ReglesEmployes.accord(c, "%s est arrivé(e) pour l'entretien (%s) : rendez-vous à l'ordinateur du bureau.") % [c.nom, _nom_lieu(zid)], "bien")
		elif r.etat == "arrive" and _t() - float(r.arr) > 150.0 and not r.get("en_cours", false):
			c.statut = "lu"
			fin_rdv(zid, r)
			Interface.notifier(ReglesEmployes.accord(c, "%s est reparti(e) : vous l'avez fait attendre.") % c.nom, "attention")


# ═══════════ Géométrie et personnages (js/60 stationOf, PUP) ═══════════

func _garage(zid: String) -> GarageAtelier:
	return _a().garages.get(zid) if _a() else null


## Position d'une station : rest, shelf, reception, seat, ou autour d'un pont (side, capot, wheel, under).
func station(zid: String, nom: String, i := 0) -> Vector3:
	var g := _garage(zid)
	if g == null:
		return Vector3.ZERO
	var sol := func(p: Vector3) -> Vector3: return Vector3(p.x, 0.0, p.z)
	var pc: Vector3 = sol.call(g.comptoir.global_position) if g.comptoir else Vector3.ZERO
	match nom:
		"shelf":
			if g.etagere:
				var e3: Vector3 = sol.call(g.etagere.global_position)
				return e3 + (pc - e3).normalized() * 0.9
		"reception":
			return pc + (pc - g.place_client * Vector3(1, 0, 1)).normalized() * 0.7
		"seat":
			if g.ordinateur:
				var o3: Vector3 = sol.call(g.ordinateur.global_position)
				return o3 + (g.place_client * Vector3(1, 0, 1) - o3).normalized() * 1.1
		"rest":
			var b: Vector3 = sol.call(g.etabli.global_position) if g.etabli else pc
			return b + (pc - b).normalized() * 1.2 + Vector3(float(i % 4) * 0.7, 0, float(i / 4) * 0.7)
	if g.ponts.is_empty():
		return pc
	var p := g.ponts[clampi(i, 0, g.ponts.size() - 1)]
	var centre: Vector3 = sol.call(p.global_position)
	var lat := p.global_basis.x.normalized()
	var lon := p.global_basis.z.normalized()
	var v: Voiture = p.voiture_en_place()
	if v == null:
		v = p.voiture
	if v and is_instance_valid(v):
		var cr := v.carrosserie
		if nom == "capot":
			var cp: Vector3 = sol.call(cr.suspendu.to_global(cr.points.capot))
			var dir := (cp - centre)
			dir.y = 0
			if dir.length() > 0.2:
				lon = dir.normalized()
	match nom:
		"capot":
			return centre + lon * 2.9
		"wheel":
			return centre + lat * 1.25 + lon * 1.3
		"under":
			return centre + lat * 0.35
		_:
			return centre + lat * 1.35 + lon * 0.6


func _regard(zid: String, nom: String, i: int) -> Vector3:
	var g := _garage(zid)
	if g == null:
		return Vector3.ZERO
	match nom:
		"shelf":
			return g.etagere.global_position if g.etagere else Vector3.ZERO
		"reception", "rest":
			return g.place_client
		"seat":
			return g.ordinateur.global_position if g.ordinateur else g.place_client
	if g.ponts.is_empty():
		return g.place_client
	return g.ponts[clampi(i, 0, g.ponts.size() - 1)].global_position


func _distance(zid: String, e: Dictionary, s: Dictionary) -> float:
	var de: Array = e.get("pos", ["rest", int(e.get("idx", 0))]) if e.get("pos") is Array else ["rest", int(e.get("idx", 0))]
	var a := station(zid, str(de[0]), int(de[1]))
	var d := 0.0
	for p: Vector3 in trajet(zid, a, station(zid, str(s.to), int(s.get("i", 0)))):
		d += a.distance_to(p)
		a = p
	return d


## Emprise d'un pont (voiture et colonnes), demi-largeur et demi-longueur ; couloir entre la voiture et les colonnes.
const EMPRISE := Vector2(2.05, 2.75)
const COULOIR := 1.35


## Trajet à pied de a à b sans traverser les voitures ni les colonnes (js/60 routeTo) : on contourne chaque pont par ses
## coins ; on y entre par le couloir, entre la voiture et la colonne. Renvoie les points à suivre, b compris.
func trajet(zid: String, a: Vector3, b: Vector3) -> Array[Vector3]:
	var g := _garage(zid)
	var fin: Array[Vector3] = [b]
	if g == null or a.distance_to(b) < 0.3:
		return fin
	var boites := []
	for p: PontElevateur in g.ponts:
		boites.append(Transform3D(Basis(Vector3.UP, p.global_rotation.y), p.global_position * Vector3(1, 0, 1)))
	var ia := _boite_de(boites, a)
	var ib := _boite_de(boites, b)
	if ia >= 0 and ia == ib:   # d'un poste à l'autre du même pont : par le couloir s'ils sont du même côté
		var la: Vector3 = boites[ia].affine_inverse() * a
		var lb: Vector3 = boites[ia].affine_inverse() * b
		if signf(la.x) == signf(lb.x):
			var direct: Array[Vector3] = [boites[ia] * Vector3(signf(la.x) * COULOIR, 0, la.z), boites[ia] * Vector3(signf(la.x) * COULOIR, 0, lb.z), b]
			return direct
	var pts: Array[Vector3] = [a, b]
	for t: Transform3D in boites:
		for sz: float in [-1.0, 1.0]:
			for x: float in [-2.45, -COULOIR, COULOIR, 2.45]:
				pts.append(t * Vector3(x, 0, sz * 3.1))
	# plus court chemin entre ces points (Dijkstra)
	var dist := {0: 0.0}
	var avant := {}
	var faits := {}
	while true:
		var u := -1
		for k: int in dist:
			if not faits.has(k) and (u < 0 or float(dist[k]) < float(dist[u])):
				u = k
		if u < 0 or u == 1:
			break
		faits[u] = true
		for v in pts.size():
			if faits.has(v) or not _passage(boites, pts[u], pts[v]):
				continue
			var d := float(dist[u]) + pts[u].distance_to(pts[v])
			if d < float(dist.get(v, INF)):
				dist[v] = d
				avant[v] = u
	if not avant.has(1):
		return fin
	var chemin: Array[Vector3] = []
	var k := 1
	while k != 0:
		chemin.push_front(pts[k])
		k = avant[k]
	return chemin


static func _boite_de(boites: Array, p: Vector3) -> int:
	for i in boites.size():
		var l: Vector3 = (boites[i] as Transform3D).affine_inverse() * p
		if absf(l.x) < EMPRISE.x and absf(l.z) < EMPRISE.y:
			return i
	return -1


## Le segment p → q évite-t-il les voitures et les colonnes ? Dans l'emprise d'un pont, seul le couloir est praticable.
static func _passage(boites: Array, p: Vector3, q: Vector3) -> bool:
	var n := maxi(2, ceili(p.distance_to(q) / 0.2))
	for t: Transform3D in boites:
		var inv := t.affine_inverse()
		var lp := inv * p
		var lq := inv * q
		for i in range(1, n):
			var l := lp.lerp(lq, float(i) / n)
			if absf(l.x) < EMPRISE.x and absf(l.z) < EMPRISE.y and absf(absf(l.x) - COULOIR) > 0.12 and minf(absf(l.x - lp.x) + absf(l.z - lp.z), absf(l.x - lq.x) + absf(l.z - lq.z)) > 0.25:
				return false
	return true


## Le joueur est-il assez près pour voir l'équipe ? (js/60 near : 60 m autour du garage)
func _proche(zid: String) -> bool:
	var g := _garage(zid)
	if g == null or carriere.jeu == null or g.comptoir == null:
		return false
	var j := carriere.jeu
	var pos: Vector3 = j.pieton.global_position if j.mode == "pieton" else (j.voiture_conduite.global_position if j.voiture_conduite else Vector3.ZERO)
	return pos.distance_to(g.comptoir.global_position) < 90.0


## Place et anime les personnages de l'équipe et des candidats quand le joueur est près (chaque image).
func animer() -> void:
	if carriere == null or _a() == null:
		return
	var vus := {}
	for zid: String in carriere.garages_possedes():
		if not _proche(zid):
			continue
		for e: Dictionary in staff(zid):
			var cle := str(e.id)
			vus[cle] = true
			var lieu := ["rest", int(e.get("idx", 0))]
			var pose := "idle"
			if e.etat == "absent" or not _ouvert():
				_oublier(cle)
				vus.erase(cle)
				continue
			if ReglesEmployes.poste(str(e.poste)).get("accueil", false):
				lieu = ["reception", 0]
				pose = "clavier"
			elif e.get("plan") is Array and int(e.si) < (e.plan as Array).size():
				var s: Dictionary = e.plan[int(e.si)]
				var arrive: bool = s.k != "walk" and s.k != "take" and int(s.get("wait", 1)) == 0
				lieu = [str(s.to), int(s.get("i", 0))] if (s.k != "take" and (s.k != "walk" or int(s.get("t", 0)) > 0)) else ["shelf", 0]
				pose = str(s.get("pose", "idle")) if arrive else "idle"
			elif e.get("pos") is Array:
				lieu = e.pos
			if e.ph == "pause":
				lieu = ["rest", int(e.get("idx", 0))]
			_montrer(zid, cle, e.ap, true, station(zid, str(lieu[0]), int(lieu[1])), _regard(zid, str(lieu[0]), int(lieu[1])), pose)
		for r: Dictionary in G(zid).rdv:
			if r.etat != "arrive":
				continue
			var c := cv_par_id(zid, str(r.cv))
			if c.is_empty():
				continue
			vus[str(r.id)] = true
			_montrer(zid, str(r.id), c.ap, false, station(zid, "seat"), _regard(zid, "seat", 0), "parle" if r.get("en_cours", false) else "assis")
	for cle: String in _pers.keys():
		if not vus.has(cle):
			_oublier(cle)


func _montrer(zid: String, cle: String, ap: Dictionary, travail: bool, pos: Vector3, regard: Vector3, pose: String) -> void:
	var p: Personnage = _pers.get(cle)
	if p == null or not is_instance_valid(p):
		p = Personnage.new()
		p.name = ("Salarie_" if travail else "Candidat_") + cle
		p.habiller(ap, "travail" if travail else "ville")
		if not travail:      # la chaise du candidat, là où il s'assoit
			var ch := Node3D.new()
			ch.name = "Chaise"
			p.add_child(ch)
			var tissu := Outils3D.materiau(Color(0.17, 0.2, 0.26), 0.85)
			var pied := Outils3D.materiau(Color(0.33, 0.35, 0.38), 0.4, 0.7)
			Outils3D.boite(ch, Vector3(0.46, 0.06, 0.44), Vector3(0, 0.4, 0.02), tissu)
			Outils3D.boite(ch, Vector3(0.44, 0.42, 0.05), Vector3(0, 0.72, -0.22), tissu)
			for sx: float in [-0.2, 0.2]:
				for sz: float in [-0.18, 0.2]:
					Outils3D.boite(ch, Vector3(0.03, 0.4, 0.03), Vector3(sx, 0.2, sz), pied)
		_a().add_child(p)
		p.global_position = pos
		_pers[cle] = p
		_cible[cle] = pos
	if (_cible.get(cle, Vector3.INF) as Vector3).distance_to(pos) > 0.05:
		_cible[cle] = pos
		p.aller(trajet(zid, p.global_position * Vector3(1, 0, 1), pos), regard)
	else:
		p.regard = regard
	p.pose = pose
	if p.has_node("Chaise"):
		(p.get_node("Chaise") as Node3D).visible = not p.en_marche()
	if not p.en_marche() and p.global_position.distance_to(pos) > 3.0:
		p.global_position = pos   # revenu près du garage : on le place directement


func _oublier(cle: String) -> void:
	var p: Variant = _pers.get(cle)
	if p != null and is_instance_valid(p):
		(p as Node).queue_free()
	_pers.erase(cle)
	_cible.erase(cle)


func personnage(cle: String) -> Personnage:
	var p: Variant = _pers.get(cle)
	return p if p != null and is_instance_valid(p) else null


func ecrire() -> Dictionary:
	return etat.duplicate(true)


func lire(d: Variant) -> void:
	for cle: String in _pers.keys():
		_oublier(cle)
	etat = {"seq": 0, "g": {}}
	if d is Dictionary:
		etat.merge((d as Dictionary).duplicate(true), true)
	# les voitures de l'équipe sont enregistrées avec l'atelier : chacun reprend la sienne là où il en était (js/60 'start')
	_derniere = -1.0
