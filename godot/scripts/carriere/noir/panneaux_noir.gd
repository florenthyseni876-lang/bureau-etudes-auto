class_name PanneauxNoir
extends RefCounted
## Panneaux du travail au noir (portage de l'interface de js/43) : « Travail au noir » (demandes, rendez-vous, voisine,
## annonces, historique ; touche N), chez Mme Ricard, coffre à outils de la cour, 2e emplacement, guichet
## d'auto-entrepreneur, rapport de contrôle, matériel du noir au comptoir de Pièces Auto Express.

const ORANGE := Color(0.98, 0.72, 0.25)
const VERT := Color(0.4, 0.85, 0.45)
const ROUGE := Color(0.95, 0.4, 0.35)


static func _e(v: float) -> String:
	return Partie.euros(v)


static func _no(car: Carriere) -> Noir:
	return car.noir


static func _rouvrir(p: Panneau, f: Callable) -> void:
	p.fermer()
	f.call()


static func _barre(g: float) -> String:
	var k := int(round(clampf(g / 100.0, 0.0, 1.0) * 20.0))
	var c := "#e2574c" if g >= 85.0 else ("#f0a030" if g >= 60.0 else ("#e8d040" if g >= 30.0 else "#7fe08a"))
	return "[color=%s]%s[/color][color=#555a62]%s[/color] [b]%d[/b] / 100" % [c, "█".repeat(k), "█".repeat(20 - k), int(round(g))]


static func _etat(no: Noir) -> String:
	var n := no.n
	var l := []
	l.append("Auto-entrepreneur : cotisations de 22 %, pas de dénonciation pour travail dissimulé." if n.ae else "Travail non déclaré : amende et saisie possibles en cas de dénonciation.")
	if int(n.ban) > no.jour() and not n.ae:
		l.append("Interdit de travail au noir jusqu'au jour %d : une nouvelle dénonciation doublerait l'amende." % int(n.ban))
	return "\n".join(l)


static func _demande_carte(car: Carriere, p: Panneau, o: Container, r: Dictionary, accepter: bool, rouvrir: Callable) -> void:
	var no := _no(car)
	var manque: bool = r.lift and int(no.n.mat.chandelles) <= 0
	var pieces := ", ".join((r.ids as Array).map(func(id: String) -> String: return str(Catalogues.piece(id).nom).to_lower()))
	var m := fmod(float(r.rdv), 1440.0)
	var boutons := []
	if accepter:
		boutons = [["Accepter", func() -> void:
			no.accepter(str(r.id))
			rouvrir.call(), not manque],
			["Refuser", func() -> void:
				no.refuser(str(r.id))
				rouvrir.call()]]
	p.carte(o, "%s · %s %s · %s" % [r.client, r.mod[0], r.mod[1], _e(float(r.prix))],
		("« %s » (à diagnostiquer)" % r.nom if r.get("symp") != null else str(r.nom)) + ("\nHoraire tardif ou matinal : attention au bruit." if m >= 1200.0 or m < 480.0 else "")
		+ ("\nIl faut passer sous la voiture : chandelles et cric rouleur nécessaires." if manque else ""),
		[["Rendez-vous", no.texte_rdv(float(r.rdv))], ["Pièces à prévoir", pieces], ["Coût des pièces (prix comptoir)", _e(float(r.cout))]],
		boutons, ORANGE if accepter else VERT)


## Le panneau « Travail au noir » (js/43 panel) ; onglets 0 Demandes, 1 Rendez-vous, 2 Voisine, 3 Annonces, 4 Historique.
static func ouvrir(car: Carriere, onglet := 0) -> Panneau:
	var no := _no(car)
	var n := no.n
	if not no.debloque():
		var p0 := Panneau.creer("Travail au noir", "", 640.0, 320.0)
		p0.texte(p0.corps(), "Pour l'instant, personne ne connaît votre nom dans le quartier. Touchez votre première paie ou équipez-vous d'une vraie caisse à outils, puis revenez : un panneau de petites annonces est affiché devant Pièces Auto Express.")
		p0.bouton_pied("Fermer", p0.fermer, true)
		Interface.ouvrir(p0)
		return p0
	var p := Panneau.creer("Travail au noir", "Agacement de la voisine : %d / 100 · bruit × %s%s" % [int(round(no.gauge())), str(snappedf(no.mult(), 0.01)).replace(".", ","),
		(" (" + ", ".join(no.pourquoi) + ")") if not no.pourquoi.is_empty() else ""])
	var rouvrir := func() -> void:
		var i := p.onglet_courant()
		p.fermer()
		ouvrir(car, i)
	var od := p.onglet("Demandes (%d)" % (n.dem as Array).size())
	p.texte(od, _barre(no.gauge()) + "\n[color=#c8ccd2]%s[/color]" % _etat(no))
	if (n.dem as Array).is_empty():
		p.texte(od, "Aucune demande pour le moment. " + ("Votre annonce est affichée : les clients appellent surtout de 9 h à 20 h." if n.annonce is Dictionary else "Déposez une annonce au panneau devant Pièces Auto Express (ou dans l'onglet « Annonces »)."))
	for r: Dictionary in n.dem:
		_demande_carte(car, p, od, r, true, rouvrir)
	var orv := p.onglet("Rendez-vous (%d)" % (n.rdv as Array).size())
	if (n.rdv as Array).is_empty():
		p.texte(orv, "Aucun rendez-vous.")
	for r: Dictionary in n.rdv:
		_demande_carte(car, p, orv, r, false, rouvrir)
	var ov := p.onglet("Voisine")
	var g := no.gauge()
	p.carte(ov, "Mme Ricard", "Elle vous salue de loin, mais elle surveille." if g < 30.0 else ("Elle se plaint régulièrement du bruit." if g < 60.0 else ("Elle vous a menacé d'appeler les autorités." if g < 85.0 else "Elle est à bout : la dénonciation peut tomber à chaque heure.")))
	p.texte(ov, "[b]Ce qui la dérange[/b]\n• La boulonneuse et les outils pneumatiques (la clé à la main est silencieuse, mais plus lente).\n• La nuit (22 h–7 h : ×3), tôt le matin et tard le soir (×1,5), le dimanche (×2).\n• Les voitures qui restent plus d'une journée, les flaques d'huile, les clients mécontents.\n[b]Pour l'apaiser[/b]\n• Lui parler (sa porte, à côté de la cour), lui offrir un cadeau, lui rendre service.\n• Travailler de jour, poser la bâche, utiliser un kit absorbant, afficher des horaires de travaux.")
	p.texte(ov, "[color=#c8ccd2]Mots de menace reçus : %d.\n%s[/color]" % [int(n.mots), "\n".join((n.log as Array).slice(0, 6))])
	var oa := p.onglet("Annonces")
	var a: Variant = n.annonce
	p.texte(oa, ("Votre annonce est affichée jusqu'au jour %d (%s)." % [int(a.fin), "grande annonce" if int(a.tier) == 2 else "petite annonce"] if a is Dictionary else "Aucune annonce affichée.")
		+ " Les demandes arrivent par message ; le bouche-à-oreille les multiplie quand vos clients sont satisfaits (bouche-à-oreille : %s)." % str(snappedf(float(n.bouche), 0.1)).replace(".", ","))
	for t: int in [1, 2]:
		var c := Noir.prix(float(Noir.K.annoncePrix[t]))
		p.carte(oa, "%s · %s" % ["Grande annonce" if t == 2 else "Petite annonce", _e(c)], "Affichée %d jours%s." % [int(Noir.K.annonceJours[t]), ", beaucoup plus de demandes" if t == 2 else ""], [],
			[["Déposer", func() -> void:
				var r := no.deposer_annonce(t)
				Interface.notifier(r if r != "" else "Annonce déposée : les premiers messages ne devraient pas tarder.", "attention" if r != "" else "bien")
				rouvrir.call(), Partie.argent >= c]])
	p.carte(oa, "Se déclarer", "Le statut d'auto-entrepreneur supprime le risque de dénonciation.", [], [["Statut d'auto-entrepreneur", func() -> void: _rouvrir(p, func() -> void: statut(car))]])
	var oh := p.onglet("Historique")
	p.texte(oh, "Gains au noir : [b]%s[/b] (%d voiture%s) · amendes : [b]%s[/b] · contrôles : %d." % [_e(float(n.stats.gains)), int(n.stats.faits), "s" if int(n.stats.faits) > 1 else "", _e(float(n.stats.amendes)), int(n.stats.controles)])
	var gains: Array = (n.gains as Array).slice(-8)
	gains.reverse()
	for x: Dictionary in gains:
		p.ligne(oh, "Jour %d : %s (%s)" % [int(x.j), x.voiture, x.client], _e(float(x.x)))
	var am: Array = (n.amendes as Array).slice(-6)
	am.reverse()
	for x: Dictionary in am:
		p.ligne(oh, "Jour %d : %s" % [int(x.j), x.motif], "− " + _e(float(x.x)))
	p.choisir_onglet(clampi(onglet, 0, 4))
	if InputMap.has_action("noir"):
		p.touche_fermeture = "noir"
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Chez Mme Ricard (js/43 voisine) : excuses, cadeaux, service rendu.
static func voisine(car: Carriere) -> Panneau:
	var no := _no(car)
	var n := no.n
	var g := no.gauge()
	var u := Noir.unite()
	var parole := "« Ah, c'est vous. Je veux bien que vous gagniez votre vie, mais pensez à mes oreilles. »" if g < 30.0 else ("« Je vous entends depuis ma cuisine ! Il y a des horaires, tout de même… »" if g < 60.0 else ("« Ça suffit ! J'ai déjà le numéro de la mairie sous la main. »" if g < 85.0 else "« Je n'ai plus rien à vous dire. Vous aurez de mes nouvelles. »"))
	var p := Panneau.creer("Chez Mme Ricard", "Mme Ricard ouvre sa porte.", 760.0, 600.0)
	var o := p.onglet("Mme Ricard")
	p.texte(o, "[i]%s[/i]\n%s" % [parole, _barre(g)])
	var ref := func(t: String) -> void:
		if t != "":
			Interface.notifier(t, "info")
		_rouvrir(p, func() -> void: voisine(car))
	p.carte(o, "Présenter des excuses", "Gratuit. Efficace la première fois, de moins en moins ensuite%s." % (" : elle commence à en avoir assez" if int(n.excuses) >= 2 else ""), [], [["S'excuser", func() -> void: ref.call(no.s_excuser())]])
	var nb := (n.cadeaux as Array).size()
	for cd: Array in Noir.K.cadeaux:
		var c := Noir.rond(u * float(cd[2]))
		p.carte(o, "%s · %s" % [cd[1], _e(c)], "Baisse d'environ %d points%s." % [int(round(float(cd[3]) * pow(0.6, nb))), " (elle se lasse des cadeaux répétés)" if nb > 0 else ""], [],
			[["Offrir", func() -> void: ref.call(no.offrir(str(cd[0]))), Partie.argent >= c]])
	var libre := no.voitures().size() < int(n.slots)
	var trop_tot := no.jour() - int(n.serviceT) < 4
	p.carte(o, "Réparer sa voiture, gratuitement", "Un petit travail à vos frais : fort effet sur son humeur, et elle sera plus tolérante pendant une semaine.%s%s" % ["" if libre else " (Il faut un emplacement libre dans la cour.)", " (Vous l'avez déjà aidée récemment.)" if trop_tot else ""], [],
		[["Proposer mon aide", func() -> void:
			var r := no.rendre_service()
			if r == "":
				p.fermer()
			else:
				ref.call(r), libre and not trop_tot]], VERT)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Coffre à outils de la cour (js/43 coffre) : outil de serrage, bâche, horaires, pièces usagées.
static func coffre(car: Carriere) -> Panneau:
	var no := _no(car)
	var n := no.n
	var mat := []
	for k: String in Noir.MAT:
		if int(n.mat[k]) > 0:
			mat.append(str(Noir.MAT[k][0]) + (" ×%d" % int(n.mat[k]) if k == "absorbant" else ""))
	var p := Panneau.creer("Coffre à outils · cour", "Votre coin d'atelier : pas de pont élévateur ici. Matériel : %s." % (", ".join(mat) if not mat.is_empty() else "rien de spécial"), 760.0, 560.0)
	var o := p.onglet("Coffre")
	var ref := func() -> void: _rouvrir(p, func() -> void: coffre(car))
	var a_boul := int(n.mat.boulonneuse) > 0
	p.carte(o, "Outil de serrage", ("Boulonneuse pneumatique : travail rapide, très bruyant." if no.pneumatique() else "Clé à la main : silencieuse, mais travail plus lent (+60 %).") if a_boul else "Clé à la main (silencieuse, lente). Une boulonneuse pneumatique s'achète chez Pièces Auto Express.", [],
		[["Passer à la clé à la main" if no.pneumatique() else "Passer à la boulonneuse", func() -> void:
			n.mode = "main" if no.pneumatique() else "pneu"
			ref.call()]] if a_boul else [])
	p.carte(o, "Bâche", ("Posée : les voitures sont cachées de la fenêtre de la voisine." if n.bacheOn else "Rangée.") if int(n.mat.bache) > 0 else "Pas de bâche.", [],
		[["Retirer la bâche" if n.bacheOn else "Poser la bâche", func() -> void:
			n.bacheOn = not bool(n.bacheOn)
			if no.cour:
				no.cour.maj()
			ref.call()]] if int(n.mat.bache) > 0 else [])
	p.carte(o, "Horaires de travaux", ("Affichés : 9 h–19 h, hors dimanche." if n.horairesOn else "Non affichés.") if int(n.mat.horaires) > 0 else "Pas d'affiche.", [],
		[["Retirer l'affiche" if n.horairesOn else "Afficher les horaires", func() -> void:
			n.horairesOn = not bool(n.horairesOn)
			ref.call()]] if int(n.mat.horaires) > 0 else [])
	p.carte(o, "Pièces usagées", "", [], [["Jeter les pièces usagées", func() -> void:
		var inv := car.jeu.atelier.inventaire
		for i in range(inv.objets.size() - 1, -1, -1):
			if inv.objets[i].k == "usagee":
				inv.retirer(i)
		Interface.notifier("Pièces usagées jetées.", "info")
		ref.call()]])
	p.bouton_pied("Travail au noir", func() -> void: _rouvrir(p, func() -> void: ouvrir(car)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func emplacement(car: Carriere) -> Panneau:
	var no := _no(car)
	var c := Noir.prix(float(Noir.K.emplacement2))
	var p := Panneau.creer("Deuxième emplacement", "", 640.0, 320.0)
	p.carte(p.corps(), "Aménager le second emplacement · %s" % _e(c), "Un second emplacement permettrait de recevoir deux voitures à la fois (plus d'encombrement, donc plus de risque avec la voisine). Marquage et dégagement.", [],
		[["Aménager l'emplacement", func() -> void:
			var r := no.amenager_emplacement()
			Interface.notifier(r if r != "" else "Le second emplacement est prêt.", "attention" if r != "" else "bien")
			p.fermer(), Partie.argent >= c]], ORANGE)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Guichet d'auto-entrepreneur (js/43 statutPanel), à la banque et au centre de formation.
static func statut(car: Carriere) -> Panneau:
	var no := _no(car)
	var c := Noir.prix(float(Noir.K.inscriptionAE))
	var p := Panneau.creer("Auto-entrepreneur", "Le statut d'auto-entrepreneur déclare votre activité de mécanicien à votre compte.", 700.0, 420.0)
	var o := p.onglet("Statut")
	p.texte(o, "[color=#7fe08a]✓[/color] Plus aucune amende pour travail dissimulé, plus de contrôle ni de risque pour votre emploi.\n[color=#7fe08a]✓[/color] Clients plus nombreux (+50 %), prix un peu plus élevés (+12 %).\n[color=#e2574c]✗[/color] Cotisations : 22 % de chaque paiement.\n[color=#e2574c]✗[/color] Le bruit dérange toujours la voisine : la mairie peut sanctionner les nuisances.")
	if no.n.ae:
		p.texte(o, "[b]Vous êtes déjà inscrit comme auto-entrepreneur.[/b]")
	else:
		p.carte(o, "Inscription : %s" % _e(c), "", [], [["S'inscrire", func() -> void:
			var r := no.inscrire_ae()
			Interface.notifier(r if r != "" else "Vous êtes désormais auto-entrepreneur : vos travaux sont déclarés.", "attention" if r != "" else "bien")
			_rouvrir(p, func() -> void: statut(car)), Partie.argent >= c]], VERT)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Rapport du contrôle (js/43 reportHTML).
static func rapport(r: Dictionary) -> Panneau:
	var p := Panneau.creer("Contrôle de la cour", "Un contrôleur s'est présenté dans la cour : on vous reproche d'exercer un travail dissimulé (sans déclaration).", 760.0, 560.0)
	var o := p.onglet("Contrôle")
	var l := []
	l.append(["Amende", Partie.euros(float(r.get("amende", 0.0))) + (" (doublée : vous étiez déjà interdit)" if r.get("double", false) else "")])
	if float(r.get("extra", 0.0)) > 0.0:
		l.append(["dont contrôle de votre garage", Partie.euros(float(r.extra))])
	l.append(["Saisie", "%d pièce(s)%s" % [int(r.get("pieces", 0)), (", " + ", ".join(r.get("outils", []))) if not (r.get("outils", []) as Array).is_empty() else ""]])
	if not (r.get("partis", []) as Array).is_empty():
		l.append(["Partis sans payer", ", ".join(r.partis)])
	l.append(["Réputation", "−%d · annonce retirée" % int(Noir.K.repAmende)])
	l.append(["Interdiction de travailler au noir", "%d jours" % int(r.get("jours", 0))])
	var sous := ""
	match str(r.get("emp", "")):
		"avertissement":
			sous = "Votre employeur a été informé : c'est un avertissement. Une seconde affaire vous coûterait votre poste."
		"licencie":
			sous = "Votre employeur a été informé pour la seconde fois : vous êtes licencié."
		"patron":
			sous = "Le contrôleur a aussi inspecté votre garage : une amende supplémentaire est incluse."
	p.carte(o, "Sanctions", sous, l, [], ROUGE)
	p.texte(o, "[color=#c8ccd2]Conseil : régularisez votre situation en devenant auto-entrepreneur (guichet à la banque ou au centre de formation).[/color]")
	p.bouton_pied("Compris", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Comptoir de Pièces Auto Express : le matériel du noir et les petites annonces (js/43 shopHTML).
static func magasin(car: Carriere) -> Panneau:
	var no := _no(car)
	var n := no.n
	var p := Panneau.creer("Pièces Auto Express", "Matériel pour travailler dans la cour du studio (voir le coffre à outils). Vous avez %s." % _e(Partie.argent))
	var o := p.onglet("Matériel du noir")
	var ref := func() -> void: _rouvrir(p, func() -> void: magasin(car))
	for k: String in Noir.MAT:
		var c := Noir.prix(float(Noir.K.matPrix[k]))
		var a := int(n.mat[k]) > 0
		var conso := k == "absorbant"
		p.carte(o, "%s · %s" % [Noir.MAT[k][0], "acheté" if a and not conso else _e(c)], str(Noir.MAT[k][1]) + (" En stock : %d." % int(n.mat[k]) if conso else ""), [],
			[["Acheter", func() -> void:
				var r := no.acheter_materiel(k)
				Interface.notifier(r if r != "" else "%s : acheté." % Noir.MAT[k][0], "attention" if r != "" else "bien")
				ref.call(), not (a and not conso) and Partie.argent >= c]], VERT if a and not conso else Color(0, 0, 0, 0))
	if no.debloque():
		var oa := p.onglet("Petites annonces")
		for t: int in [1, 2]:
			var c := Noir.prix(float(Noir.K.annoncePrix[t]))
			p.carte(oa, "%s · %s" % ["Grande annonce" if t == 2 else "Petite annonce", _e(c)], "Affichée %d jours.%s" % [int(Noir.K.annonceJours[t]), (" Annonce actuelle jusqu'au jour %d." % int(n.annonce.fin)) if n.annonce is Dictionary else ""], [],
				[["Déposer", func() -> void:
					var r := no.deposer_annonce(t)
					Interface.notifier(r if r != "" else "Annonce déposée.", "attention" if r != "" else "bien")
					ref.call(), Partie.argent >= c]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
