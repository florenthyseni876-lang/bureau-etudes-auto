class_name FinDeJournee
extends RefCounted
## « Finir la journée » au Centre technique, une fois la mission du jour rendue : l'heure passe jusqu'au soir en quelques secondes. Rien n'est
## sauté : chaque minute est jouée (équipe, clients, livraisons, compte des garages), comme si le joueur avait attendu. Seul : à deux, l'heure
## est commune, le bouton n'y est pas.

const SOIR := Immobilier.NUIT_DES
const PAS := 3.0                 ## minutes de jeu par image


## "" si l'on peut, sinon la raison (vide aussi : « pas ici » se lit dans `proposee`).
static func proposee(car: Carriere) -> bool:
	return car.c.emp == "ing" and not car.c.get("mission") is Dictionary and not MissionsBE.mission_possible(car) and not Partie.a_deux \
		and Partie.minute < SOIR and not Immobilier.fait_nuit()


static func finir(car: Carriere) -> void:
	if not proposee(car):
		return
	var a := car.jeu.atelier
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
	a.passe_vite = true
	while Partie.minute < SOIR:
		if PrechauffageVoitures.pret(car.jeu):      # partie à peine chargée : l'équipe ne reçoit personne avant que les voitures soient calculées
			Partie.minute = minf(Partie.minute + PAS, SOIR)
		l.text = "Il est %s." % Immobilier.heure(int(Partie.minute))
		await car.get_tree().process_frame
		if not is_instance_valid(p) or not p.is_inside_tree() or Partie.a_deux:      # partie fermée ou rechargée, ou un ami vient d'arriver
			break
	a.passe_vite = false
	Interface.detournees = null
	Partie.evenement.disconnect(compter)
	if not is_instance_valid(p):
		return
	Partie.reprendre_horloge(p)
	Sauvegarde.ne_plus_differer(p)
	p.fermer()
	_bilan(car, vus, comptes, Partie.argent - poche, messages)


static func _bilan(car: Carriere, vus: Dictionary, comptes: Dictionary, gagne: float, messages: Array) -> void:
	var p := Panneau.creer("Il est %s" % Immobilier.heure(SOIR), "Votre journée au centre technique est finie.", 760.0, 480.0)
	var o := p.corps()
	for z: String in comptes:
		var v: Dictionary = vus.get(z, {})
		var n := int(v.get("atelier:voiture_equipe", 0))
		var d := float(car.societe(z).compte) - float(comptes[z])
		p.carte(o, str(Monde.zone(z).nom), "%s · compte : %s%s (%s aujourd'hui)" % ["Aucune voiture rendue" if n == 0 else "%d voiture%s rendue%s" % [n, "s" if n > 1 else "", "s" if n > 1 else ""],
			"+" if d >= 0.0 else "−", Partie.euros(absf(d)), Partie.euros(float(car.societe(z).compte))])
	if absf(gagne) >= 0.01:
		p.texte(o, "Votre argent : %s%s." % ["+" if gagne > 0.0 else "−", Partie.euros(absf(gagne))])
	var dits := messages.filter(func(m: Array) -> bool: return str(m[1]) in ["attention", "alerte"]).map(func(m: Array) -> String: return str(m[0]))
	for t: String in dits.slice(-4):
		p.texte(o, "[color=#f0a050]%s[/color]" % t)
	p.texte(o, "[color=#9aa0a8]Vous pouvez rentrer dormir, ou profiter de la soirée.[/color]")
	p.bouton_pied("Continuer", p.fermer, true)
	Interface.ouvrir(p)
