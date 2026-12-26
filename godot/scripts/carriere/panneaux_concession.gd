class_name PanneauxConcession
extends RefCounted
## Panneau d'une concession (portage de js/42d open) : accueil du vendeur, voiture actuelle et reprise, onglets Voitures
## neuves / Occasions ; chaque offre avec sa fiche (puissance, couple, masse, transmission, boîte, consommation, 0 à 100,
## vitesse maxi), essai, achat comptant ou à crédit.

const ORANGE := Color(0.98, 0.72, 0.25)
const VERT := Color(0.4, 0.85, 0.45)


static func _e(v: float) -> String:
	return Partie.euros(v)


static func accueil(c: Dictionary) -> String:
	var v: Dictionary = c.vendeur
	if c.id == "concess_val":
		return "« Bonjour ! Moi c'est %s. Ici, que des occasions pas chères, révisées à l'atelier. Faites le tour, je ne bouge pas. »" % v.nom
	var role := "conseillère commerciale" if v.fem else "conseiller commercial"
	return "« Bonjour et bienvenue ! Je suis %s, %s%s. Une voiture neuve, une occasion, un essai ? »" % [v.nom, role, (" " + " et ".join(c.marques)) if c.marques != null else ""]


static func ouvrir(car: Carriere, cid: String, onglet := -1) -> Panneau:
	var c := Concessions.conc(cid)
	var vj := car.voiture_joueur()
	var rep := Concessions.reprise(vj)
	var neufs := Concessions.catalogue(cid)
	var occs := Concessions.stock(cid, Partie.jour, car.c.deal.sold)
	var p := Panneau.creer(str(c.nom), "Votre voiture : %s · reprise estimée : %s · vous avez %s" % [str(vj.nom).get_slice(" (", 0), _e(rep), _e(Partie.argent)])
	var rouvrir := func() -> void:
		var i := p.onglet_courant()
		p.fermer()
		ouvrir(car, cid, i)
	var listes := []
	if c.neuf:
		listes.append(["Voitures neuves (%d)" % neufs.size(), neufs])
	listes.append(["Occasions (%d)" % occs.size(), occs])
	for l: Array in listes:
		var o := p.onglet(str(l[0]))
		p.texte(o, "[b]%s[/b] [color=#c8ccd2]%s[/color]" % [c.vendeur.nom, accueil(c)])
		if not car.essai.is_empty():
			p.carte(o, "Essai en cours", "Il reste %d s avant de rendre la voiture." % int(car.essai.reste), [], [["Rendre les clés de l'essai", func() -> void:
				car.rendre_essai()
				rouvrir.call()]], VERT)
		var offres: Array = l[1]
		if offres.is_empty():
			p.texte(o, "Plus rien pour aujourd'hui : de nouvelles voitures arrivent chaque matin.")
		for of: Dictionary in offres:
			var f := Concessions.fiche(str(of.model))
			var net := maxf(0.0, float(of.prix) - rep)
			var apport := Concessions.rond(net * 0.2)
			p.carte(o, Concessions.nom_offre(of), "%d ch · %d Nm · %d kg · %s · %s · %s %s · 0 à 100 km/h en %s s%s" % [f.ch, f.nm, f.mass, Concessions.EN_CLAIR.get(f.drive, f.drive), Concessions.EN_CLAIR.get(f.trans, f.trans), f.cons, f.consUnit, f.zeroCent,
				(" · %d km/h" % int(f.vmax)) if f.vmax != null else ""],
				[["Prix", _e(float(of.prix)) + (" · avec la reprise de votre voiture : %s" % _e(net) if rep > 0.0 else "") + ("" if Partie.argent >= net else " · il vous manque %s" % _e(net - Partie.argent))],
				["À crédit", "%s maintenant, puis %s par jour%s" % [_e(apport), _e(float(ReglesCarriere.pret(net - apport, Concessions.CREDIT_JOURS).per)), "" if Partie.argent >= apport else " · il vous manque %s" % _e(apport - Partie.argent)]]],
				[["Essai", func() -> void:
					if car.essayer(of):
						p.fermer()],
				["Acheter", func() -> void:
					var i := p.onglet_courant()
					p.fermer()
					confirmer(car, cid, of, "cash", i), Partie.argent >= net],
				["À crédit", func() -> void:
					var i := p.onglet_courant()
					p.fermer()
					confirmer(car, cid, of, "credit", i), Partie.argent >= apport]], ORANGE if of.kind == "occ" else Color(0, 0, 0, 0))
		p.texte(o, "[color=#c8ccd2]Achat comptant, ou à crédit avec 20 % d'apport (le reste est emprunté à la banque, remboursé chaque jour de jeu). Les occasions changent chaque jour ; la voiture achetée vous attend sur la place de livraison. Votre voiture actuelle est reprise par la concession, ou rangée dans votre garage privé si vous avez un logement avec une place libre.[/color]")
	if onglet >= 0:
		p.choisir_onglet(mini(onglet, listes.size() - 1))
	elif listes.size() > 1 and not neufs.any(func(of: Dictionary) -> bool: return Partie.argent >= Concessions.rond(maxf(0.0, float(of.prix) - rep) * 0.2)):
		p.choisir_onglet(1)                   # aucune neuve à sa portée, même à crédit : les occasions d'abord
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _par_jour(x: float) -> Array:
	var l := ReglesCarriere.pret(x, Concessions.CREDIT_JOURS)
	return ["À rembourser", "%s par jour pendant %d jours de jeu" % [_e(float(l.per)), int(l.n)]]


## Le bouton grisé dit pourquoi.
static func _il_manque(lignes: Array, somme: float) -> void:
	if Partie.argent < somme:
		lignes.append(["Il vous manque", _e(somme - Partie.argent)])


## Avant de valider : ce que l'on paie, et l'ancienne voiture que l'on cède.
static func confirmer(car: Carriere, cid: String, o: Dictionary, mode: String, onglet: int) -> Panneau:
	var vj := car.voiture_joueur()
	if not car.essai.is_empty():   # l'achat rend d'abord la voiture d'essai
		car.rendre_essai()
		vj = car.voiture_joueur()
	var rep := Concessions.reprise(vj)
	var net := maxf(0.0, float(o.prix) - rep)
	var apport := Concessions.rond(net * 0.2)
	var p := Panneau.creer("Confirmer l'achat", Concessions.nom_offre(o), 720.0, 600.0)
	var lignes := [["Prix", _e(float(o.prix))], ["Reprise de votre voiture", "− " + _e(rep)], ["Reste à payer", _e(net)]]
	if mode == "credit":
		lignes.append(["Apport (20 %)", _e(apport)])
		lignes.append(["Emprunté à la banque", _e(net - apport)])
		lignes.append(_par_jour(net - apport))
	_il_manque(lignes, apport if mode == "credit" else net)
	var valider := func(garder: bool) -> void:
		var r := car.acheter(o, mode, garder)
		Interface.notifier(("Belle voiture ! Elle vous attend sur la place de livraison, devant la concession." if r.livraison else "Belle voiture ! Félicitations.") + (" L'ancienne est dans votre garage." if garder else "") if r.ok else str(r.raison), "bien" if r.ok else "alerte")
		p.fermer()
		ouvrir(car, cid, onglet)
	var corps := p.onglet("Achat")
	p.carte(corps, "Votre voiture actuelle est reprise", "Vous cédez : %s. Elle reste à la concession, vous ne pourrez pas la récupérer." % vj.nom, lignes,
		[["Confirmer l'achat", func() -> void: valider.call(false), Partie.argent >= (apport if mode == "credit" else net)],
		["Annuler", func() -> void:
			p.fermer()
			ouvrir(car, cid, onglet)]], ORANGE)
	# garder l'ancienne (js/42d buy, garder) : prix entier, une place libre dans un garage privé
	var plein := float(o.prix)
	var ap2 := Concessions.rond(plein * 0.2)
	var place := car.immo.places_libres()
	var l2 := [["À payer", _e(plein)]]
	if mode == "credit":
		l2.append(["Apport (20 %)", _e(ap2)])
		l2.append(["Emprunté à la banque", _e(plein - ap2)])
		l2.append(_par_jour(plein - ap2))
	_il_manque(l2, ap2 if mode == "credit" else plein)
	p.carte(corps, "Ou garder votre voiture", "%s va dans votre garage privé (%d place%s libre%s)." % [vj.nom, place, "s" if place > 1 else "", "s" if place > 1 else ""] if place > 0
		else "Il faut un logement à vous avec une place de garage libre (%s : mes biens)." % Reglages.nom_touche("biens"), l2,
		[["Acheter et garder l'ancienne", func() -> void: valider.call(true), place > 0 and Partie.argent >= (ap2 if mode == "credit" else plein)]], VERT if place > 0 else Color(0, 0, 0, 0))
	p.terminer()
	for b in p._boutons:
		if b.text == "Annuler":
			b.set_meta("principal", true)      # manette et clavier : un appui de trop n'achète pas une voiture
	Interface.ouvrir(p)
	return p
