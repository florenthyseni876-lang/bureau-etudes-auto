extends "res://tests/cadre/second_joueur.gd"
## Un des deux joueurs de la longue séance à deux (longue_a_deux.gd) : le vrai jeu, avec sa circulation, ses clients, son enregistrement
## automatique et sa partie reprise au lancement s'il y en a une. Il travaille seul (TravailContinu) et tient ses comptes.

var allure := 1.0                  ## minutes de jeu par seconde (l'hôte)
var _dues := {}                    ## hôte : toutes les paies dues vues passer, identifiant → somme
var _rendues := {"h": 0, "g": 0}
var _mouvements: Array = []        ## [jour, heure, somme] de tout ce qui change notre argent
var _argent := 0.0
var _refuses := 0                  ## messages illisibles reçus
var _refuses_avant := 0
var _pire := 0.0
var _attentes: Array[float] = []   ## invité : temps de réponse de l'hôte à chaque demande (s)
var _attend_depuis := 0
var _prepare := false              ## travaille sur les voitures à préparer (tuning)
var _t_prepare := 0.0
var _sans_geste := 0
var _operations := {}              ## hôte : somme de tout ce qui passe par le compte de chaque garage


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Sauvegarde.fichier = "user://longue_a_deux.json"
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	(jeu.get_node("Police") as Police).active = "--police" in OS.get_cmdline_user_args()
	_argent = Partie.argent
	Partie.evenement.connect(_noter)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pilote="):
			fil.connect_to_host("127.0.0.1", int(a.get_slice("=", 1)))


func _noter(nom: String, d: Dictionary) -> void:
	if nom == "atelier:voiture_rendue" and not d.get("noir", false):
		_rendues[jeu.atelier.qui if jeu.atelier.qui != "" else "h"] += 1
	elif nom == "carriere:operation":
		_operations[d.zone] = float(_operations.get(d.zone, 0.0)) + float(d.dx)


func _process(delta: float) -> void:
	super(delta)
	if allure > 1.0 and not Partie.invite and not Partie.horloge_arretee():
		Partie.minute = minf(Partie.minute + delta * (allure - 1.0), 1439.0)
	_pire = maxf(_pire, delta)
	if absf(Partie.argent - _argent) > 0.001:
		_mouvements.append([Partie.jour, Partie.heure_texte(), snappedf(Partie.argent - _argent, 0.01)])
		_argent = Partie.argent
	var s := _s()
	for j: String in s.paies.dues:
		for p: Dictionary in s.paies.dues[j]:
			_dues[p.id] = p.x
	if s._illisibles > _refuses_avant:
		_refuses += s._illisibles - _refuses_avant
	_refuses_avant = s._illisibles
	if Partie.attente_hote and _attend_depuis == 0:
		_attend_depuis = Time.get_ticks_msec()
	elif not Partie.attente_hote and _attend_depuis > 0:
		_attentes.append((Time.get_ticks_msec() - _attend_depuis) / 1000.0)
		_attend_depuis = 0
	if _prepare:
		_t_prepare -= delta
		if _t_prepare <= 0.0 and not Partie.attente_hote:
			_t_prepare = 0.35
			_preparer()


# ═══════════ Ordres ═══════════

func regler_allure(x: float) -> bool:
	allure = x
	return true


## Partie neuve : mécanicien expérimenté ; patron : le Garage du Coin est à lui, avec deux mécaniciens.
func s_installer(metier: String, argent_: float) -> bool:
	var car := jeu.get_meta("carriere") as Carriere
	for k: String in ReglesAtelier.competences() + ["preparation"]:
		jeu.atelier.xp[k] = 900.0
	for k: String in ReglesAtelier.outils_catalogue():
		jeu.atelier.inventaire.outils[k] = 1
	jeu.atelier.reputation = 60.0
	Partie.argent = argent_
	_argent = argent_
	if metier == "patron":
		car.c.coin = true
		car.embaucher("patron")
		Societe.op(car.societe("garage1"), 15000.0, "Apport", "cap")
		for i in 2:
			car.employes.G("garage1").cv.append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.6, "cvl%d" % i, Partie.jour))
			car.employes.embaucher("garage1", "cvl%d" % i, 2100.0)
		car.patron.suivre_courantes("garage1", 1, 3)
	elif metier != "":
		car.embaucher(metier)
	if jeu.mode == "volant":
		jeu.descendre()
	return Sauvegarde.sauvegarder()


func travailler(oui: bool) -> String:
	var t := TravailContinu.de(jeu)
	if oui:
		if jeu.mode == "volant":
			jeu.voiture.placer(jeu.voiture.position, jeu.voiture.physique.ry)
			jeu.descendre()
		return "" if t.en_cours() else t.continu()
	t.arreter("")
	return ""


func se_coucher() -> bool:
	TravailContinu.de(jeu).arreter("")
	if Partie.invite:
		_s().sommeil.vouloir()
	else:
		var car := jeu.get_meta("carriere") as Carriere
		PanneauxImmo.coucher(car, func() -> void: car.immo.dormir("appart"))
	return true


func enregistrer() -> bool:
	return Sauvegarde.sauvegarder()


## Tout ce que l'arbitre compare.
func photo() -> Dictionary:
	var s := _s()
	var a := jeu.atelier
	var hote: bool = s.hote()
	var liste := s.atelier._partages() if s.a_deux() and hote else a.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") in AtelierADeux.ETATS and not o.has("staff"))
	var ordres := {}
	for o: Dictionary in liste:
		var v := a.voiture_de(o)
		ordres[o.id] = {"etat": o.etat, "done": _cles(o.done), "rem": _cles(o.rem), "promis": snappedf(o.promis, 0.01), "resp": str(o.get("resp", "")), "st": [int(o.st.capot), int(o.st.av), int(o.st.ar)],
			"place": [snappedf(v.position.x, 0.5), snappedf(v.position.z, 0.5)] if v else []}
	var z := a.zone_travail()
	var stock := {}
	for id: String in a.stock._lieu(z).p:
		if float(a.stock._lieu(z).p[id]) > 0.0:
			stock[id] = int(a.stock._lieu(z).p[id])
	var inv: InventaireAtelier = s.atelier.mains if s.a_deux() and hote else a.inventaire
	var xp: Dictionary = s.atelier.xp_ami if s.a_deux() and hote else a.xp
	var d := Sauvegarde.lire_fichier(Sauvegarde.fichier)
	return {"etat": s.etat, "message": s.message, "jour": Partie.jour, "minute": Partie.minute, "argent": snappedf(Partie.argent, 0.01), "invite": Partie.invite,
		"ordres": ordres, "zone": z, "stock": stock, "cmd": a.stock.commandes(z).size(), "rep": snappedf(a.reputation, 0.01),
		"mains": inv.objets.map(func(it: Dictionary) -> String: return it.k + ":" + it.id), "ses_mains": a.inventaire.objets.size(),
		"xp": xp.values().reduce(func(t: float, x: float) -> float: return t + x, 0.0), "xp_moi": a.xp.values().reduce(func(t: float, x: float) -> float: return t + x, 0.0),
		"dues": _dues, "en_attente": s.paies.dues, "recues": s.paies.recues, "rendues": _rendues, "mouvements": _mouvements, "refuses": _refuses,
		"objets": Performance.get_monitor(Performance.OBJECT_COUNT), "noeuds": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphelins": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), "memoire": OS.get_static_memory_usage() / 1048576.0, "pire": _pire * 1000.0,
		"texte": TravailContinu.de(jeu)._texte, "actif": TravailContinu.de(jeu).en_cours(), "laissees": TravailContinu.de(jeu).laissees.size(), "ma_rendues": TravailContinu.de(jeu).rendues,
		"disque": {"argent": d.get("partie", {}).get("argent", -1.0), "jour": d.get("partie", {}).get("jour", -1), "ordres": (d.get("sections", {}).get("atelier", {}).get("ordres", []) as Array).size()},
		"tuning": _commandes(), "societes": _societes(), "operations": _operations, "attentes": [_attentes.size(), _attentes.max() if not _attentes.is_empty() else 0.0, _attentes.reduce(func(t: float, x: float) -> float: return t + x, 0.0) / maxi(1, _attentes.size())],
		"police": _etat_police(),
		"jeu": {"jour": Partie.jour, "ordres": a.ordres.size(), "file": a.file.size(), "compte": _compte()}}


func _compte() -> float:
	var car := jeu.get_meta("carriere") as Carriere
	return float(car.c.soc.garage1.compte) if car.c.soc.get("garage1") is Dictionary else 0.0


static func _cles(d: Dictionary) -> Array:
	var l := d.keys()
	l.sort()
	return l


func dits() -> Array:
	return _dits.keys()


func acces() -> Dictionary:
	return {"code": _s().code, "port": (_s().transport as TransportENet).port}


# ═══════════ Tuning ═══════════

func _commandes() -> Dictionary:
	var c := Tuning.de(jeu).clients
	var l := {}
	for o: Dictionary in c.commandes:
		if c.voiture_de(o) != null:
			l[o.id] = {"status": o.status, "step": int(o.step), "resp": str(o.get("resp", "")), "faits": GestesTuning.de(jeu).faits(o.id), "client": o.client}
	return l


## L'hôte devient préparateur chez Apex ; l'invité connaît le métier.
func s_installer_tuning() -> bool:
	var t := Tuning.de(jeu)
	t.carriere.embaucher("prepa")
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	return Sauvegarde.sauvegarder()


## Un client de plus, ses pièces déjà en réserve.
func client_tuning() -> String:
	var c := Tuning.de(jeu).clients
	var o := c.creer({"zone": "tune1", "instantane": true})
	if o.is_empty():
		return ""
	for it: Dictionary in o.items:
		if it.k == "part":
			jeu.atelier.stock.ajouter("tune1", Catalogues.TUNE + str(it.id))
	return o.id


func preparer(oui: bool) -> bool:
	_prepare = oui
	if oui and jeu.mode == "volant":
		jeu.voiture.placer(jeu.voiture.position, jeu.voiture.physique.ry)
		jeu.descendre()
	return true


## Une image de travail : la commande que je suis, ses gestes un par un ; quand aucun n'est possible, le bouton de sa fiche.
func _preparer() -> void:
	var c := Tuning.de(jeu).clients
	var moi := jeu.atelier.qui if jeu.atelier.qui != "" else "h"
	var l := c.commandes.filter(func(x: Dictionary) -> bool: return x.status in ["new", "wip"] and str(x.get("resp", "")) in ["", moi] and c.voiture_de(x) != null and not c.en_manoeuvre(x))
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("resp", "")) > str(b.get("resp", "")))      # la mienne d'abord
	if l.is_empty():
		return
	var o: Dictionary = l[0]
	var v := c.voiture_de(o)
	var la := v.global_position + v.global_transform.basis.x * (1.75 if moi == "h" else -1.75)
	if jeu.pieton.global_position.distance_to(la) > 2.0:      # un meuble peut l'avoir poussé un peu
		jeu.pieton.placer(Vector3(la.x, jeu.ville.hauteur_sol(la.x, la.z), la.z), 0.0)
		return
	if o.status == "wip" and not c.finie(o):
		for i: Interactif in jeu.interactions.liste:
			if i.nom.begins_with(GestesTuning.PREFIXE + str(o.id) + ":") and i.est_visible() and i.pourquoi_pas() == "":
				_sans_geste = 0
				jeu.interactions.agir(i)
				return
		_sans_geste += 1
		if _sans_geste < 15:
			return
	_sans_geste = 0
	var demander := jeu.atelier.mandataire
	if o.status == "new":
		if demander.is_valid():
			demander.call("t_accepter", o.id, "")
		else:
			c.accepter(o)
	elif c.finie(o):
		if demander.is_valid():
			demander.call("t_rendre", o.id, "")
		elif not c.rendre(o).is_empty():
			_rendues.h += 1
	elif demander.is_valid():
		demander.call("t_etape", o.id, str(int(o.step)))
	else:
		c.etape(o, int(o.step))
	Interface.fermer_tout()


# ═══════════ Garage en commun ═══════════

func _societes() -> Dictionary:
	var s := _s()
	if not s.a_deux():
		return {}
	if not s.hote():
		return s.associes.societes
	var l := {}
	for x: Dictionary in s.associes._communes():
		l[x.zid] = Associes.image(x, s.prenom)
	return l


func riche(argent_: float) -> bool:
	for k: String in ReglesAtelier.competences():
		jeu.atelier.xp[k] = 5000.0
	jeu.atelier.reputation = 100.0
	(jeu.get_meta("carriere") as Carriere).c.stats.jobs = 500
	Partie.argent = argent_
	_argent = argent_
	return Sauvegarde.sauvegarder()


## Hôte : ce qu'il fait d'un garage commun.
func gerer(f: String, zone: String, x := 0.0, pour := "", prop := 0) -> Variant:
	var car := jeu.get_meta("carriere") as Carriere
	var s: Dictionary = car.c.soc.get(zone, {})
	match f:
		"ouvrir":                               # il y travaille, avec un salarié
			var e := car.employes
			e.G(zone).cv.append(ReglesEmployes.cv(e.rnd, zone, "mecanicien", 0.6, "cva", Partie.jour))
			e.embaucher(zone, "cva", 2100.0)
			return car.travailler_a(zone)
		"echeance":                             # les salaires tombent la nuit prochaine
			s.next = Partie.jour + 1
			return true
		"recette":
			return Societe.op(s, x, "Factures", "ca")
		"vendre":                               # puis il retrouve une place de mécanicien
			var r := car.immo.vendre(zone)
			car.embaucher("meca")
			return r
		"possede":
			return car.immo.a(zone)
	return Associes.demander(s, {"k": f, "x": x, "pour": pour, "prop": prop}, "h", _s().prenom)


# ═══════════ Police ═══════════

func _etat_police() -> Dictionary:
	var p := jeu.get_node("Police") as Police
	return {"affaire": p.affaire != null, "phase": p.affaire.phase if p.affaire else "", "niveau": p.affaire.niveau if p.affaire else 0, "points": p.dossier.points, "dettes": p.dossier.dettes.size(), "avis": p.dossier.avis.size() if "avis" in p.dossier else -1, "unites": p.unites.size(),
		"ou": [roundi(p.joueur().p.x), roundi(p.joueur().p.y), snappedf(p.joueur().v * 3.6, 0.1)], "vu": p.affaire.vu if p.affaire else false,
		"proches": p.affaire.engagees.map(func(u: UnitePolice) -> Array: return [roundi(Vector2(u.x, u.z).distance_to(p.joueur().p)), u.etat]) if p.affaire else []}


## Au volant sur la route, une patrouille derrière lui : il l'arrête, ou il s'enfuit.
func se_faire_remarquer(x: float) -> bool:
	TravailContinu.de(jeu).arreter("")
	Interface.fermer_tout()
	var p := jeu.get_node("Police") as Police
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.voiture.placer(Vector3(x, 0, Ville.VOIE), PI * 0.5)
	p.lancer_affaire(p.nouvelle(Vector2(x - 14.0, Ville.VOIE), PI * 0.5, "patrouille"), {"type": "feu"}, "temoin")
	return p.affaire != null


func rouler(gaz: float) -> bool:
	jeu.voiture.commande_externe = {"gaz": gaz, "volant": 0.0, "frein": gaz == 0.0}
	return true


func repondre_police(choix: String) -> Dictionary:
	var p := jeu.get_node("Police") as Police
	if p.affaire == null or p.affaire.phase != "dialogue":
		return {}
	p.affaire.repondre(choix)
	var r: Dictionary = p.affaire.resultat.duplicate()
	Interface.fermer_tout()
	return r


func lacher_volant() -> bool:
	jeu.voiture.commande_externe = {}
	return true


func fin_police() -> bool:
	(jeu.get_node("Police") as Police).reinitialiser()
	return true


## La partie du disque, relue maintenant puis réécrite : ce qui n'est plus pareil (chemin : avant / après).
func relire() -> Array:
	var avant := Sauvegarde.lire_fichier(Sauvegarde.fichier)
	if avant.is_empty():
		return ["pas de partie sur le disque"]
	Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(avant)))
	var l: Array[String] = []
	_differences(avant, JSON.parse_string(JSON.stringify(Sauvegarde.vers_dictionnaire())), "", l)
	return l


static func _differences(a: Variant, b: Variant, chemin: String, l: Array[String]) -> void:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			if b.has(k):
				_differences(a[k], b[k], "%s/%s" % [chemin, k], l)
			else:
				l.append("%s/%s perdu (%s)" % [chemin, k, str(a[k]).left(80)])
		for k: Variant in b:
			if not a.has(k):
				l.append("%s/%s nouveau (%s)" % [chemin, k, str(b[k]).left(80)])
	elif a is Array and b is Array:
		if a.size() != b.size():
			l.append("%s : %d éléments / %d" % [chemin, a.size(), b.size()])
			return
		for i in a.size():
			_differences(a[i], b[i], "%s[%d]" % [chemin, i], l)
	elif typeof(a) != typeof(b) or (a is float and absf(a - b) > maxf(0.011, absf(a) * 1e-6)) or (not a is float and a != b):
		l.append("%s : %s / %s" % [chemin, str(a).left(60), str(b).left(60)])
