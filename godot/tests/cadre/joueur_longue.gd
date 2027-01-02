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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Sauvegarde.fichier = "user://longue_a_deux.json"
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	add_child(jeu)
	(jeu.get_node("Police") as Police).active = false
	_argent = Partie.argent
	Partie.evenement.connect(_noter)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pilote="):
			fil.connect_to_host("127.0.0.1", int(a.get_slice("=", 1)))


func _noter(nom: String, d: Dictionary) -> void:
	if nom == "atelier:voiture_rendue" and not d.get("noir", false):
		_rendues[jeu.atelier.qui if jeu.atelier.qui != "" else "h"] += 1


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
