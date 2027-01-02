class_name FinDeJournee
extends RefCounted
## « Finir la journée » au Centre technique, une fois la mission du jour rendue : l'heure passe jusqu'au soir en quelques secondes. Rien n'est
## sauté : chaque minute est jouée (équipe, clients, livraisons, compte des garages), comme si le joueur avait attendu. Seul : à deux, l'heure
## est commune, le bouton n'y est pas. Un rendez-vous pris aujourd'hui arrête le passage à temps pour s'y rendre. (Nouveau par rapport au web,
## accepté par le joueur le 1er janvier 2027. PARITE.md.)

const SOIR := Immobilier.NUIT_DES
const PAS := 3.0                 ## minutes de jeu par image


const TRAJET := 45.0            ## min : ce qu'on garde pour aller à un rendez-vous

static func proposee(car: Carriere) -> bool:
	return car.c.emp == "ing" and not car.c.get("mission") is Dictionary and not MissionsBE.mission_possible(car) and not Partie.a_deux \
		and Partie.minute < SOIR and not Immobilier.fait_nuit() and car.jeu.mode == "pieton" and not _police(car) and jusqu_a(car) > Partie.minute + 5.0


static func _police(car: Carriere) -> bool:
	var police := car.jeu.get_node_or_null("Police") as Police
	return police != null and police.affaire != null


## Premier candidat à recevoir aujourd'hui : [minute, qui], ou []. (Un client au noir laisse sa voiture dans la cour : on n'a pas à y être.)
static func rendez_vous(car: Carriere) -> Array:
	var l := []
	for z: String in car.garages_possedes():
		for r: Dictionary in car.employes.G(z).rdv:
			l.append([float(r.due), "un candidat vous attend (%s)" % Monde.zone(z).nom])
	var jour := Partie.jour * 1440.0
	l = l.filter(func(x: Array) -> bool: return x[0] < jour + SOIR and x[0] > jour).map(func(x: Array) -> Array: return [x[0] - jour, x[1]])
	l.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return l[0] if not l.is_empty() else []


## Minute où s'arrête le passage : le soir, ou assez tôt avant un rendez-vous.
static func jusqu_a(car: Carriere) -> float:
	var r := rendez_vous(car)
	return SOIR if r.is_empty() else minf(SOIR, floorf(float(r[0]) - TRAJET))


## Ce que dit le Centre avant d'appuyer.
static func annonce(car: Carriere) -> String:
	var t := "Vous pouvez aussi finir la journée : il sera aussitôt %s." % Immobilier.heure(int(jusqu_a(car)))
	if jusqu_a(car) < SOIR:
		var r := rendez_vous(car)
		t = "Vous pouvez aussi laisser passer le temps jusqu'à %s : à %s, %s." % [Immobilier.heure(int(jusqu_a(car))), Immobilier.heure(int(r[0])), r[1]]
	return t + (" Vos garages travaillent jusque-là comme d'habitude." if not car.garages_possedes().is_empty() else "")


static func finir(car: Carriere) -> void:
	if not proposee(car):
		return
	var a := car.jeu.atelier
	var fin := jusqu_a(car)
	var vus := {}                # garage → {rendues, perdus}
	var compter := func(nom: String, d: Dictionary) -> void:
		if nom in ["atelier:voiture_equipe", "atelier:client_parti"]:
			var z := str(d.get("zone", ""))
			if z != "":
				(vus.get_or_add(z, {}) as Dictionary)[nom] = int((vus[z] as Dictionary).get(nom, 0)) + 1
	Partie.evenement.connect(compter)
	var comptes := {}
	for z: String in car.garages_possedes():
		comptes[z] = float(car.societe(z).compte)
	var poche := Partie.argent
	var p := Panneau.creer("La journée se termine…", "", 620.0, 220.0)
	p.pause_jeu = false
	p.fermeture_echap = false
	var l := p.texte(p.corps(), "Il est %s." % Immobilier.heure(int(Partie.minute)))
	Interface.ouvrir(p)
	var messages := []
	Interface.detournees = messages
	Partie.arreter_horloge(p)
	Sauvegarde.differer(p)       # enregistrée d'un bloc, le soir venu
	p.tree_exiting.connect(func() -> void:        # quoi qu'il arrive à la fenêtre, rien ne reste suspendu
		Partie.reprendre_horloge(p)
		Sauvegarde.ne_plus_differer(p))
	a.passe_vite = true
	var arbre := car.get_tree()
	var suite := [true]
	var arret := ""
	var rechargee := func() -> void: suite[0] = false
	Sauvegarde.apres_chargement.connect(rechargee)
	while Partie.minute < fin:
		var pret := PrechauffageVoitures.pret(car.jeu)
		if pret:      # partie à peine chargée : l'équipe ne reçoit personne avant que les voitures soient calculées
			Partie.minute = minf(Partie.minute + PAS, fin)
		l.text = "Il est %s.%s" % [Immobilier.heure(int(Partie.minute)), "" if pret else " Le jeu vient de démarrer : les voitures de vos clients se préparent, encore un instant."]
		await arbre.process_frame
		# la partie a pu se fermer ou se recharger entre-temps : plus rien d'elle n'est sûr
		if not suite[0] or not is_instance_valid(car) or not car.is_inside_tree() or not is_instance_valid(p) or not p.is_inside_tree():
			suite[0] = false
			break
		# on reprend la main, à cette heure-là
		if Partie.a_deux:
			arret = "Un ami vous rejoint : le temps reprend son cours."
			break
		if _police(car):
			arret = "La police vous cherche : le temps reprend son cours."
			break
	Sauvegarde.apres_chargement.disconnect(rechargee)
	Partie.evenement.disconnect(compter)
	if is_same(Interface.detournees, messages):
		Interface.detournees = null
	if is_instance_valid(a):
		a.passe_vite = false
	if is_instance_valid(p) and p.is_inside_tree():
		Partie.reprendre_horloge(p)
		Sauvegarde.ne_plus_differer(p)
		p.fermer()
	if not suite[0]:
		return
	_bilan(car, vus, comptes, Partie.argent - poche, messages, arret)
	Sauvegarde.enregistrer_en_fond()


static func _bilan(car: Carriere, vus: Dictionary, comptes: Dictionary, gagne: float, messages: Array, arret: String) -> void:
	var soir := Partie.minute >= SOIR
	var rdv := [] if soir else rendez_vous(car)
	var p := Panneau.creer("Il est %s" % Immobilier.heure(int(Partie.minute)), "Votre journée au centre technique est finie." if soir else (arret if arret != "" or rdv.is_empty() else "Rendez-vous à %s : %s." % [Immobilier.heure(int(rdv[0])), rdv[1]]), 760.0, 380.0)
	var o := p.corps()
	for z: String in comptes:
		var v: Dictionary = vus.get(z, {})
		var n := int(v.get("atelier:voiture_equipe", 0))
		var d := float(car.societe(z).compte) - float(comptes[z])
		p.carte(o, str(Monde.zone(z).nom), "%s · %s%s pendant ce temps · compte du garage : %s" % ["Aucune voiture rendue" if n == 0 else "%d voiture%s rendue%s" % [n, "s" if n > 1 else "", "s" if n > 1 else ""],
			"+" if d >= 0.0 else "−", Partie.euros(absf(d)), Partie.euros(float(car.societe(z).compte))])
	if absf(gagne) >= 0.01:
		p.texte(o, "Votre argent : %s%s." % ["+" if gagne > 0.0 else "−", Partie.euros(absf(gagne))])
	var dits := messages.filter(func(m: Array) -> bool: return str(m[1]) in ["attention", "alerte"]).map(func(m: Array) -> String: return str(m[0]))
	for t: String in dits.slice(-4):
		p.texte(o, "[color=#f0a050]%s[/color]" % t)
	if soir:
		p.texte(o, "[color=#9aa0a8]Vous pouvez rentrer dormir, ou profiter de la soirée.[/color]")
	p.bouton_pied("Continuer", p.fermer, true)
	Interface.ouvrir(p)
