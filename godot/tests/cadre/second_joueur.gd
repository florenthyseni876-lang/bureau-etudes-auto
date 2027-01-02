extends Node
## Deuxième joueur des tests à deux : un vrai jeu dans un moteur à part (scène second_joueur.tscn), piloté ligne par ligne par
## la suite de tests (voir Partenaire) : chaque ordre est une liste JSON [méthode, arguments…], chaque réponse une ligne JSON.
##   godot … res://tests/cadre/second_joueur.tscn -- --pilote=<port>

var jeu: Jeu
var fil := StreamPeerTCP.new()
var _recu := ""
var _occupe := false
var _dits := {}                    ## journal des messages : texte → {recu, vu, parti} en ms (0 : pas encore)
var _ensemble := 0                 ## le plus de messages vus en même temps
var _lenteur := 0                  ## ms perdues à chaque image (machine chargée)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Partie.temps_fige = true
	Ambiance.calcul = false
	Sauvegarde.fichier = "user://tests_second_joueur.json"
	Partie.depuis_dictionnaire({"argent": 777.0, "jour": 1, "minute": 600.0})
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF
	var circ := jeu.get_node("Circulation") as Circulation
	circ.imposer_densite(0, 0)
	circ.vider()
	(jeu.get_node("Police") as Police).active = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pilote="):
			fil.connect_to_host("127.0.0.1", int(a.get_slice("=", 1)))


func _process(_delta: float) -> void:
	if _lenteur > 0:
		OS.delay_msec(_lenteur)
	_noter_messages()
	fil.poll()
	if fil.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		return
	if fil.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		Fermeture.quitter(get_tree())        # la suite de tests a disparu : on ne reste pas seul
		return
	if _occupe:
		return
	var n := fil.get_available_bytes()
	if n > 0:
		_recu += fil.get_utf8_string(n)
	while _recu.contains("\n"):
		var ligne := _recu.get_slice("\n", 0)
		_recu = _recu.substr(ligne.length() + 1)
		var o: Array = JSON.parse_string(ligne)
		_occupe = true                       # un ordre long rend la main à chaque image : le jeu, et sa liaison, continuent
		var r: Variant = await callv(o[0], o.slice(1))
		_occupe = false
		fil.put_data((JSON.stringify(r) + "\n").to_utf8_buffer())


func _s() -> PartieADeux:
	return jeu.get_node("PartieADeux") as PartieADeux


## Un message ne reste que quelques secondes : on le note à chaque image, la suite de tests peut demander après coup.
func _noter_messages() -> void:
	var t := Time.get_ticks_msec()
	var vus := Interface.notifications_visibles()
	_ensemble = maxi(_ensemble, vus.size())
	for x: String in vus + Interface._en_attente.map(func(m: Dictionary) -> String: return m.texte):
		if not _dits.has(x):
			_dits[x] = {"recu": t, "vu": 0, "parti": 0}
	for x: String in _dits:
		if vus.has(x):
			if _dits[x].vu == 0:
				_dits[x].vu = t
			_dits[x].parti = 0
		elif _dits[x].vu > 0 and _dits[x].parti == 0:
			_dits[x].parti = t


# ═══════════ Ordres ═══════════

## Tous les messages depuis le début, et le plus grand nombre à la fois.
func messages() -> Dictionary:
	return {"dits": _dits, "ensemble": _ensemble}


## Écran et journal vidés : ce qui suit ne dépend pas des messages de la connexion.
func effacer_messages() -> bool:
	Interface.effacer_notifications()
	_dits.clear()
	_ensemble = 0
	return true


func ralentir(ms: int) -> bool:
	_lenteur = ms
	return true


func rejoindre(adresse: String, code: String, prenom: String) -> bool:
	_s().rejoindre(adresse, code, prenom)
	return true


func heberger(prenom: String) -> Dictionary:
	_s().heberger(prenom)
	return {"code": _s().code, "port": (_s().transport as TransportENet).port}


func quitter_a_deux() -> bool:
	_s().quitter()
	return true


## Tout ce que la suite veut savoir, d'un coup.
func lire() -> Dictionary:
	var s := _s()
	var d := {"etat": s.etat, "ami": s.ami, "hote": s.hote(), "message": s.message, "argent": Partie.argent, "jour": Partie.jour,
		"minute": Partie.minute, "a_deux": Partie.a_deux, "pause": get_tree().paused, "mode": jeu.mode, "voitures": jeu.voitures.size(), "notes": Interface.notifications_visibles(),
		"x": jeu.pieton.position.x, "z": jeu.pieton.position.z, "vx": jeu.voiture.position.x, "vz": jeu.voiture.position.z}
	if s.presence and not s.presence.etat.is_empty():
		var p := s.presence
		d.vu = {"vo": p.etat.vo, "x": p.position_ami().x, "z": p.position_ami().y, "silhouette": p.silhouette.visible, "allure": p.silhouette.allure,
			"texte": jeu.hud.lbl_ami.text if jeu.hud.lbl_ami else "", "modele": p.voiture.modele_id if p.voiture else "",
			"couleur": p.voiture.couleur.to_html(false) if p.voiture else ""}
	return d


func a_pied(x: float, z: float, cap: float) -> bool:
	if jeu.mode == "volant":
		jeu.voiture.placer(jeu.voiture.position, jeu.voiture.physique.ry)
		jeu.descendre()
	jeu.pieton.placer(Vector3(x, jeu.ville.hauteur_sol(x, z), z), cap)
	return true


func marcher(avant: float) -> bool:
	jeu.pieton.commande_externe = {"avant": avant} if avant != 0.0 else {}
	return true


func conduire(gaz: float) -> bool:
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.voiture.commande_externe = {"gaz": gaz, "volant": 0.0, "frein": false} if gaz != 0.0 else {}
	return true


## Marque installée sur le terrain industriel de ce jeu (`nom` : la fonder ; "-" : faillite), et l'usine qu'on y voit.
func siege(nom := "") -> Dictionary:
	var car := jeu.get_meta("carriere") as Carriere
	if nom == "-":
		car.clore_marque()
	elif nom != "":
		Partie.argent = 90000.0
		jeu.atelier.reputation = 85.0
		car.c.emp = "ing"
		car.c.grade = 1
		car.fonder_marque(nom)
	return {"vue": car.immo.usine.marque if car.immo.usine else "", "nom": Monde.zone("terrain").nom, "etape": car.immo.chantier.etape if is_instance_valid(car.immo.chantier) else 0, "facade": car.immo.enseigne != null, "chantier": (jeu.ville.get_node("ChantierTerrain") as Node3D).visible}


# ── atelier ──

## Ordres vus ici, réserve, mains, expérience, et ce qui est écrit sur le disque.
func atelier() -> Dictionary:
	var a := jeu.atelier
	var l := {}
	for o: Dictionary in a.ordres:
		var v := a.voiture_de(o)
		var p := a.pont_de(v)
		l[o.id] = {"etat": o.etat, "promis": o.promis, "capot": o.st.capot, "av": o.st.av, "rem": o.rem.keys(), "done": o.done.keys(), "x": v.position.x if v else 0.0, "z": v.position.z if v else 0.0,
			"client": a._scene[o.id].client != null, "pont": p.hauteur if p and p.voiture == v else 0.0, "verrou": v.verrouillee if v else false,
			"gestes": a.familles_de(o).map(func(g: GestesTravail) -> Dictionary: return g.ecrire())}
	var t := TravailContinu.de(jeu)
	return {"auto": {"en_cours": t.en_cours(), "gestes": t.gestes, "rendues": t.rendues, "gain": t.gain, "points": t.points}, "ordres": l, "dits": Interface.notifications_visibles(), "mains": a.inventaire.objets.map(func(it: Dictionary) -> String: return it.k + ":" + it.id), "xp": a.xp, "faits": (a.stats.get("faits", {}) as Dictionary).keys(), "rep": a.reputation,
		"zone": a.zone_travail(), "stock": a.stock._lieu(a.zone_travail()).p, "cmd": a.stock.commandes(a.zone_travail()), "argent": Partie.argent, "minute": Partie.minute, "jour": Partie.jour,
		"disque": Sauvegarde.lire_fichier(Sauvegarde.fichier), "attente": Partie.attente_hote, "panneau": Interface.panneau_actif() != null, "invite": Partie.invite,
		"usure_active": jeu.get_node("MaVoiture").is_processing(), "depannage_actif": jeu.get_node("Depannage").is_processing(),
		"tuning": {"actif": jeu.get_node("Tuning").is_processing() and jeu.get_node("Tuning/Clients").is_processing(), "usure": Tuning.de(jeu).usure(),
			"commandes": Tuning.de(jeu).clients.commandes.map(func(o: Dictionary) -> Array: return [o.client, o.status])}}


## Une action de l'atelier, comme si l'invité pressait le bouton du panneau.
func agir(f: String, cible: String, arg: String) -> Variant:
	var a := jeu.atelier
	var o := a.ordre_par_id(cible)
	match f:
		"accepter": a.accepter(o)
		"rendre": return a.rendre(o)
		"reclamer": return a.prendre_en_charge(o, true)
		"vues": return a.besoins(cible)
		"etiquette": return a.etiquette(o)
		"capot": return a.basculer_capot(o)
		"pont": return a.basculer_pont(o)
		"roues": return a.basculer_roues(o, arg)
		"inspecter": return a.inspecter(o, arg)
		"fiche": return PanneauxAtelier._fiche_ordres(a)
		"demonter": return a.demonter(o, arg)
		"monter": return a.monter(o, arg)
		"prendre": return a.prendre_etagere(cible, arg)
		"besoins": return a.prendre_besoins(cible)
		"commander":    # l'ordinateur du bureau, puis « Commander » : arg est le panier en JSON
			var i := jeu.interactions.liste.filter(func(x: Interactif) -> bool: return x.nom == "atelier:%s:ordinateur" % cible)
			if arg == "":
				jeu.interactions.agir(i[0])
				var ouvert := Interface.panneau_actif() != null
				Interface.fermer_tout()
				return ouvert
			var panier := {}
			for id: String in JSON.parse_string(arg):
				panier[id] = int(JSON.parse_string(arg)[id])
			return a.commander(cible, panier, "next")
		"equipe":       # notre propre salarié, dans notre partie : sa fatigue et le compte du garage
			var car := jeu.get_meta("carriere") as Carriere
			if arg == "engager":
				car.c.coin = true
				car.employes.G(cible).cv.append(ReglesEmployes.cv(car.employes.rnd, cible, "receptionniste", 0.5, "cvi", Partie.jour))
				car.employes.embaucher(cible, "cvi", 1500.0)
				Partie.minute = 10.0 * 60.0
				car.employes.staff(cible)[0].fatigue = 10.0
			return [float(car.employes.staff(cible)[0].fatigue), float(car.societe(cible).compte)]
		"suivi":        # l'ordinateur du bureau d'un garage de l'hôte, puis les onglets du suivi reçu
			if arg == "":
				jeu.interactions.agir(jeu.interactions.liste.filter(func(x: Interactif) -> bool: return x.nom == "atelier:%s:ordinateur" % cible)[0])
				return true
			var p := Interface.panneau_actif() as Panneau
			if p == null:
				return {}
			if arg != "lire":
				p.choisir_onglet(int(arg))      # son contenu se bâtit à l'image suivante
				return true
			var textes := p.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) + p.find_children("*", "RichTextLabel", true, false).map(func(l: RichTextLabel) -> String: return l.text)
			return {"textes": "\n".join(textes), "boutons": p.boutons().map(func(b: Button) -> String: return b.text)}
		"auto": return TravailContinu.de(jeu).voiture(o, arg == "1")
		"continu": return TravailContinu.de(jeu).continu()
		"auto_arret": TravailContinu.de(jeu).arreter()
		"depenser": return Partie.depenser(1.0)
		"xp": a.xp[arg] = 900.0
		"tuning":       # préparateur, une commande qui attend, une voiture préparée déjà usée
			var t := Tuning.de(jeu)
			t.carriere.embaucher("prepa")
			t.clients.prochain = 1e12
			t.clients.creer({"zone": "tune1", "tpl": "frpn", "model": "golfgti", "instantane": true})
			t._changer(ReglesTuning.nettoyer({"p": {"ecu": "ecu1"}}))
			t.rouler(5.0)
			return t.clients.commandes.size() == 1
		"style":        # aileron, jantes et peinture : visibles de l'autre joueur
			var s := Tuning.de(jeu)
			s._changer(ReglesTuning.nettoyer({"p": {"spoiler": "sp3"}, "paint": {"c": 0xe8701c, "f": "mat", "c2": null}, "wheels": {"m": "grille", "i": 17, "c": 0x16171a}} if arg == "" else {}))
		"tuning_vite":  # l'heure du client suivant est passée
			Tuning.de(jeu).clients.prochain = 0.0
		"outil": a.inventaire.outils[arg] = 1
	return true


## Commandes de tuning vues ici, avec leurs gestes disponibles.
func tuning() -> Dictionary:
	var c := Tuning.de(jeu).clients
	var l := {}
	for o: Dictionary in c.commandes:
		var v := c.voiture_de(o)
		var points := jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with(GestesTuning.PREFIXE + str(o.id) + ":") and i.est_visible())
		l[o.id] = {"status": o.status, "step": o.step, "client": o.client, "mdl": v.modele_id, "x": v.position.x, "z": v.position.z, "cfg": o.cfg, "leve": not is_nan(v.hauteur_imposee),
			"faits": GestesTuning.de(jeu).faits(o.id), "points": points.map(func(i: Interactif) -> String: return i.nom),
			"prets": points.filter(func(i: Interactif) -> bool: return i.pourquoi_pas() == "").map(func(i: Interactif) -> String: return i.nom)}
	return {"l": l, "argent": Partie.argent, "xp": jeu.atelier.xp, "equip": Tuning.de(jeu).etat.equip, "notes": Interface.notifications_visibles(), "attente": Partie.attente_hote}


## Ouvre la fiche d'une commande de tuning et appuie sur ce bouton ; rend les boutons proposés.
func poste_tuning(id: String, bouton: String) -> Array:
	var c := Tuning.de(jeu).clients
	var p := PanneauxClientsTuning.poste(c, c.par_id(id))
	if p == null:
		return []
	var l := p.boutons().map(func(b: Button) -> String: return b.text)
	if bouton == "" or not p.appuyer(bouton):
		p.fermer()
	return l


## Fait un point d'interaction (geste détaillé, commande de pont…) ; `phase` : fait, tenir, lacher.
func point(nom: String, phase: String) -> bool:
	for i: Interactif in jeu.interactions.liste:
		if i.nom == nom:
			match phase:
				"fait": jeu.interactions.agir(i)
				"tenir": jeu.interactions.agir_continu(i, 0.016)
				"lacher": jeu.interactions.relacher(i)
			return true
	return false


## Entre dans cette salle (logement ou usine), ou en ressort ("") ; puis ce qu'il voit : la salle, la ville, l'autre joueur.
func salle(id: String) -> Dictionary:
	var car := jeu.get_meta("carriere") as Carriere
	var refus := ""
	if id == "":
		car.logis.sortir()
		car.usines.sortir()
	elif id != "?":
		refus = car.usines.entrer(id) if Usines.SALLES.has(id) else car.logis.entrer(id)
	var p := _s().presence
	return {"refus": refus, "dedans": car.logis.dedans + car.usines.dedans, "ville": jeu.ville.visible, "y": jeu.pieton.position.y,
		"ami_y": p.silhouette.position.y if p else 0.0, "ami": p != null and p.silhouette.is_visible_in_tree(),
		"sa_voiture": p != null and p.voiture != null and p.voiture.is_visible_in_tree()}


## Monte dans la voiture d'un client et la mène à 8 m/s jusqu'à cet endroit, puis en descend.
func mener(id: String, x: float, z: float, cap: float) -> bool:
	var v := jeu.atelier.voiture_de(jeu.atelier.ordre_par_id(id))
	if v == null or v.verrouillee:
		return false
	jeu.monter(v)
	var t := create_tween()
	var de := Vector2(v.position.x, v.position.z)
	var ry := v.physique.ry
	t.tween_interval(0.5)
	t.tween_method(func(k: float) -> void:
		var q := de.lerp(Vector2(x, z), k)
		v.placer(Vector3(q.x, 0.0, q.y), lerp_angle(ry, cap, k)), 0.0, 1.0, maxf(0.3, de.distance_to(Vector2(x, z)) / 8.0))
	t.tween_interval(0.4)
	t.tween_callback(func() -> void: jeu.descendre())
	return true


## Ouvre ici une affaire de police à une étoile ; ou dit s'il y en a une.
func ouvrir_affaire() -> bool:
	var p := jeu.get_node("Police") as Police
	p.auto = false
	p.lancer_affaire(p.nouvelle(Vector2(100.0, 3.2), PI * 0.5, "patrouille"), {"type": "feu"}, "temoin")
	return p.affaire != null


func affaire_ouverte() -> bool:
	return (jeu.get_node("Police") as Police).affaire != null


## Va au lit (studio), comme la touche E sur la porte.
func dormir() -> bool:
	_s().sommeil.vouloir()
	return _s().sommeil.moi


## Essai sur route : prend le volant de cette voiture et roule tout droit à 16 m/s puis freine, sans collision.
func essayer(id: String, x: float, z: float, cap: float, metres: float) -> bool:
	var v := jeu.atelier.voiture_de(jeu.atelier.ordre_par_id(id))
	if v == null or v.verrouillee:
		return false
	jeu.monter(v)
	var de := Vector2(v.position.x, v.position.z)
	var a := Vector2(x, z)
	var dir := Vector2(sin(cap), cos(cap))
	var t := create_tween()
	t.tween_interval(0.5)
	var poser := func(q: Vector2, u: float, ry: float) -> void:
		v.placer(Vector3(q.x, 0.0, q.y), ry)
		v.physique.u = u
	t.tween_method(func(k: float) -> void: poser.call(de.lerp(a, k), 5.0, cap), 0.0, 1.0, maxf(0.5, de.distance_to(a) / 12.0))
	t.tween_method(func(d: float) -> void: poser.call(a + dir * d, 16.0, cap), 0.0, metres, metres / 16.0)
	t.tween_method(func(k: float) -> void: poser.call(a + dir * (metres + 12.0 * k), 16.0 * (1.0 - k), cap), 0.0, 1.0, 1.5)
	t.tween_callback(func() -> void:
		poser.call(a + dir * (metres + 12.0), 0.0, cap)
		jeu.descendre())
	return true


## Disque plein ou protégé : plus rien ne s'écrit (dossier absent) ; faux : tout remarche.
func disque_plein(oui: bool) -> bool:
	Sauvegarde.fichier = "user://dossier_absent/partie.json" if oui else "user://tests_second_joueur.json"
	return true


## Hôte piloté : un client confie sa voiture (`accepte`) ou attend au comptoir ; l'hôte est mécanicien, au garage.
func client(tpl: String, accepte: bool) -> String:
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	var o := jeu.atelier.faire_venir_client(true, {"tpl": tpl, "rend": false})
	if accepte:
		jeu.atelier.accepter(o)
	return o.id


## « Nouvelle partie », sans recharger la scène : ce qui reste sur le disque.
func nouvelle_partie() -> Dictionary:
	MenuPrincipal._ranger(jeu)
	return {"existe": Sauvegarde.existe(), "precedente": Sauvegarde.lire_fichier("user://tests_second_joueur_precedente.json"), "argent": Partie.argent, "invite": Partie.invite}


func recharger() -> bool:
	return Sauvegarde.charger()


## Boutons que propose une fenêtre de l'atelier à ce joueur.
func boutons(fenetre: String, id: String) -> Array:
	var a := jeu.atelier
	var p := PanneauxAtelier.comptoir(a, "garage1") if fenetre == "comptoir" else PanneauxAtelier.point(a, a.ordre_par_id(id), "cabine")
	var l := p.boutons().map(func(b: Button) -> String: return b.text)
	p.fermer()
	return l


## Modèles de voitures : ceux qui sont prêts, et ceux qui ont figé l'image parce qu'ils ne l'étaient pas.
func modeles() -> Dictionary:
	return {"prets": FabriqueVoitures._cache.keys(), "attendus": FabriqueVoitures.attendus}


## Enregistrement automatique, comme dans le vrai jeu, à cet intervalle (s).
func auto(intervalle: float) -> bool:
	jeu.reprendre_sauvegarde = true
	for m in jeu.modules:
		if m.name == "ModuleEnregistrement":
			m.set("intervalle", intervalle)
			return true
	return false


func argent(x: float) -> bool:
	Partie.argent = x
	return true


## Garage à deux : ce que voit et fait l'invité.
func associe(f: String, garage := "", x := 0.0, pour := "", prop := 0) -> Variant:
	var c := _s().associes
	match f:
		"proposer": return c.proposer(garage, x)
		"repondre": return c.repondre(garage, x)
		"demander": c.demander(garage, "sal" if pour != "" else "div", x, pour)
		"acc", "ref": c.demander(garage, f, 0.0, "", prop)
	return {"societes": c.societes, "offre": c._offre, "engages": _s().paies.engages, "argent": Partie.argent, "panneau": Interface.panneau_actif() != null,
		"disque": Sauvegarde.lire_fichier(Sauvegarde.fichier)}


func fermer_fenetres() -> bool:
	Interface.fermer_tout()
	return true


func ecrire_mot(texte: String) -> bool:
	return _s().dire(texte)


func menu(ouvrir: bool) -> bool:
	if ouvrir:
		jeu.menu.ouvrir()
	else:
		jeu.menu.fermer()
	return true


## Envoie n'importe quoi au jeu d'en face (invité modifié).
func brut(texte: String, fois: int) -> bool:
	var s := _s()
	for i in fois:
		if s.transport:
			s.transport.envoyer(s._lien, texte.to_utf8_buffer(), true)
	return true


## Vraie fermeture du jeu, comme « Quitter » ou la croix de la fenêtre.
func quitter_jeu() -> bool:
	Fermeture.quitter.call_deferred(get_tree())
	return true


## L'aide « étape suivante » telle qu'il la voit : voiture suivie, phrase, point montré, et la fiche à l'écran.
func aide() -> Dictionary:
	var e := jeu.get_node("EtapeSuivante") as EtapeSuivante
	e._chercher()
	return {"suivie": e.suivie, "phrase": e.phrase, "cible": e.cible.nom if e.cible else "", "repere": e.repere.is_finite(), "fiche": e.texte_fiche()}


## Réglage « Montrer quoi faire ensuite » : 0 premiers travaux, 1 toujours, 2 jamais.
func aide_reglage(k: int) -> bool:
	Reglages.etape_suivante = k
	return true


## Sa propre carrière : la prépare (emploi, voitures rendues, expérience en entretien) si `emploi` n'est pas vide, puis la lit, en mémoire et sur le disque.
func carriere(emploi: String, rendues: int, xp: float) -> Dictionary:
	var car := jeu.get_meta("carriere") as Carriere
	if emploi != "":
		car.embaucher(emploi)
		car.c.stats.jobs = rendues
		jeu.atelier.xp = {"entretien": xp}
	var d := Sauvegarde.lire_fichier(Sauvegarde.fichier)
	return {"emploi": car.c.emp, "rendues": car.c.stats.jobs, "niveau": car.niveau("entretien"), "disque": d.get("sections", {}).get("carriere", {}), "dits": Interface.notifications_visibles(),
		"bilan": BilanJournee.texte(car), "visites": car.c.visites, "carnet": BilanJournee.ligne_visites(car)}


## Ses chandelles portent-elles bien sa voiture ? (cric, dans la rue)
func chandelles_a_lui() -> bool:
	var c := MaVoiture.de(jeu)._chandelles
	c.global_position = jeu.voiture.global_position
	c.global_rotation.y = jeu.voiture.physique.ry
	var oui: bool = c.voitures.is_valid() and c.voiture_en_place() == jeu.voiture
	c.global_position = MaVoiture.LOIN
	return oui


## Prend le volant de la voiture d'un client, posée là, et y reste ("" : la sienne) ; faux si elle est verrouillée.
func au_volant(id: String, x: float, z: float, cap: float) -> bool:
	var v := jeu.voiture if id == "" else jeu.atelier.voiture_de(jeu.atelier.ordre_par_id(id))
	if v == null or id != "" and v.verrouillee:
		return false
	jeu.monter(v)
	v.placer(Vector3(x, 0.0, z), cap)
	return true


## Gyrophares derrière lui pendant qu'il roule là à cette allure sans s'arrêter : délai avant le refus d'obtempérer (s), 99 si rien.
func gyrophares(x: float, z: float, kmh: float) -> float:
	var p := jeu.get_node("Police") as Police
	p.reinitialiser()
	p.active = true
	p.auto = false
	var u := p.nouvelle(Vector2(x + 14.0, 1.9), PI * 0.5, "patrouille")
	jeu.monter(jeu.voiture)
	p.lancer_affaire(u, {"type": "feu"}, "temoin")
	var t := 0.0
	while t < 60.0 and p.affaire and p.affaire.phase == "sommation":
		jeu.voiture.placer(Vector3(x, 0, z), PI * 0.5)
		jeu.voiture.physique.u = kmh / 3.6
		u.x = x + 12.0
		u.z = 3.2
		if u.phys:                           # son corps et sa physique avec elle : sinon l'écart doublait à chaque pas, jusqu'à l'infini
			u.phys.x = u.x
			u.phys.z = u.z
		u.poser()
		p.affaire.vu = true
		p.affaire._t_regard = 9.0
		p.affaire._poursuivre(1.0 / 60.0, p.joueur())
		t += 1.0 / 60.0
		if int(t * 60.0) % 30 == 0:          # d'une traite, le calcul figeait ce jeu plusieurs secondes et coupait la partie à deux
			await get_tree().process_frame
	var refus: bool = p.affaire != null and p.affaire.phase == "poursuite"
	p.reinitialiser()
	jeu.descendre()
	return t if refus else 99.0


## Ce que montre sa carte : lieu ou point visé.
func repere() -> Dictionary:
	return {"cible": Carte.instance.cible if Carte.instance.cible is String else "", "nom": Carte.instance.nom_repere(), "il_y_en_a": Carte.instance.cible != null}


## Son carnet de route à lui : la carte guide vers ce lieu.
func guider(id: String) -> bool:
	Carte.instance.definir_repere(id)
	return true


## Une voiture vue d'ici : nom et boîte de chaque pièce de sa carrosserie, et si l'habitacle détaillé est posé et complet.
func voiture_vue(laquelle: String) -> Dictionary:
	var v: Voiture = _s().presence.voiture if laquelle == "ami" else (jeu.voiture if laquelle == "" else jeu.atelier.voiture_de(jeu.atelier.ordre_par_id(laquelle)))
	return voiture_dite(v)


static func voiture_dite(v: Voiture) -> Dictionary:
	if v == null:
		return {}
	var c := v.carrosserie
	var l := []
	for n: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		if n.mesh and not (c.interieur and c.interieur.is_ancestor_of(n)) and not "Baie" in str(c.get_path_to(n)):
			var b := c.global_transform.affine_inverse() * n.global_transform * n.get_aabb()
			l.append("%s %.2f %.2f %.2f · %.2f %.2f %.2f" % [n.name if not n.name.begins_with("@") else "-", b.position.x, b.position.y, b.position.z, b.size.x, b.size.y, b.size.z])
	l.sort()
	return {"pieces": l, "habitacle": c.interieur is Habitacle and c.interieur.visible, "conduite": v == v.get_parent().get("voiture_conduite")}
