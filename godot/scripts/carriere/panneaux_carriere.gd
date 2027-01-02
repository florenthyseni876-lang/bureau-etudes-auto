class_name PanneauxCarriere
extends RefCounted
## Fenêtres de la carrière (js/42) : « Ma carrière » (touche C à pied), cartes du comptoir des garages (embauche,
## entretien, poste, reprise et revente du Garage du Coin), centre de formation (diplômes, stages, examen), banque.

const VERT := Color(0.4, 0.85, 0.45)
const ORANGE := Color(0.98, 0.72, 0.25)


static func _e(v: float) -> String:
	return Partie.euros(v)


static func _rafraichir(p: Panneau, rouvrir: Callable) -> void:
	p.fermer()
	rouvrir.call()


## Liste ✓ / ✗ des conditions en texte simple (sous-titres des cartes).
static func _conditions_simples(car: Carriere, req: Dictionary) -> String:
	return "\n".join(ReglesCarriere.conditions(req, car.profil()).map(func(x: Dictionary) -> String:
		return "%s %s (%s)" % ["✓" if x.ok else "✗", x.t, x.now]))


## Liste ✓ / ✗ des conditions en couleur (js/42 condHTML), pour les textes BBCode.
static func _conditions(car: Carriere, req: Dictionary) -> String:
	return "\n".join(ReglesCarriere.conditions(req, car.profil()).map(func(x: Dictionary) -> String:
		return "[color=%s]%s %s[/color] [color=#9aa0a8](%s)[/color]" % ["#7fe08a" if x.ok else "#f07a6a", "✓" if x.ok else "✗", x.t, x.now]))


## Rémunération comparée d'un poste (js/42 remuHTML).
static func _remuneration(id: String) -> String:
	var i := ReglesCarriere.paie_info(id)
	if i.is_empty() or float(i.taux) <= 0.0 or ReglesCarriere.emploi(id).get("net", false):
		return ""
	return "Environ %s pour vous par voiture de 1 h 30 de travail%s." % [_e(ReglesAtelier.rond(float(i.parVoiture))), ", salaire compris" if float(i.sem) > 0.0 else ""]


# ═══════════ Ma carrière (js/42 careerPanel) ═══════════

static func carriere(car: Carriere) -> Panneau:
	var e := car.employeur()
	var c := car.c
	var p := Panneau.creer("Ma carrière", str(e.nom))
	var o := p.onglet("Poste")
	var paie := ""
	if e.paie == "mois":
		paie = "%s de paie à la semaine%s (prochaine paie : jour %d)" % [_e(float(e.sem)), ", plus %d %% de la main-d'œuvre" % int(float(e.part) * 100.0) if float(e.part) > 0.0 else "", ReglesCarriere.prochaine_paie(Partie.jour)]
	elif e.id == "fondateur":
		paie = "Votre marque vous paie chaque semaine, et vous verse une part de ses bénéfices chaque année."
	elif e.id == "aucun":
		paie = "Pas de salaire : présentez-vous au comptoir du Garage du Coin."
	elif e.net:
		paie = "Vous encaissez les factures moins les pièces ; " + ("charges %s par semaine" % _e(car.immo.semaine(str(e.zone))) if e.id == "proprio" else "loyer %s par jour" % _e(float(e.loyer) if float(e.loyer) > 0.0 else 120.0))
	else:
		paie = "%d %% de la main-d'œuvre de chaque voiture rendue" % int(float(e.part) * 100.0)
	p.carte(o, str(e.nom), paie + ("\n" + _remuneration(str(e.id)) if _remuneration(str(e.id)) != "" else ""), PaieFondateur.lignes(car) if e.id == "fondateur" else [], [], ORANGE)
	if e.id != "fondateur" and PaieFondateur.versee(car):
		p.carte(o, "Fondateur %s" % OutilsBE.de(str(car.marque.G.co)), "Votre marque continue de vous payer.", PaieFondateur.lignes(car), [], ORANGE)
	for z: String in car.garages_possedes():
		var ici: bool = e.zone == z and (e.id == "patron" or e.id == "proprio")
		var zz := z
		p.carte(o, "Patron · %s" % StockAtelier.nom_lieu(z), "Vous y travaillez : toute la main-d'œuvre de vos voitures." if ici else "Vous travaillez ailleurs. " + _equipe(car, z),
			[["Loyer", "%s par jour" % _e(120.0)] if z == "garage1" else ["Charges", "%s par semaine" % _e(car.immo.semaine(z))], ["Compte du garage", _e(float(car.societe(z).compte))]], [["Compte du garage", func() -> void:
				p.fermer()
				compte_garage(car, zz)]])
	var t := car.tutoriel()
	if not t.is_empty():
		p.carte(o, "Objectif : " + str(t.titre), str(t.aide), [], [], VERT)
	var suivre := func(id: String) -> void:
		car.choisir_but(id)
		_rafraichir(p, func() -> void: carriere(car))
	var buts: Array = car.but_voiture() + car.objectifs()
	if not buts.is_empty():
		var suivi := car.but() if car.but() == Carriere.AUCUN_BUT or buts.any(func(g: Dictionary) -> bool: return g.id == car.but()) else ""
		PanneauxPatron._carte_boutons(p, o, "Vos buts", "Le but suivi est affiché à l'écran et sur la carte. Rien ne vous oblige : choisissez le vôtre ci-dessous, ou aucun.", [],
			[[("✓ " if suivi == "" else "") + "But conseillé", suivre.bind("")], [("✓ " if suivi == Carriere.AUCUN_BUT else "") + "Aucun but", suivre.bind(Carriere.AUCUN_BUT)]], VERT)
		for g: Dictionary in buts:
			p.carte(o, str(g.titre), "\n".join((g.manque as Array).map(func(x: String) -> String: return "○ " + x)) if not (g.manque as Array).is_empty() else "✓ " + str(g.get("pret", "Conditions remplies.")), [],
				[["✓ But suivi" if suivi == g.id else "Suivre ce but", suivre.bind(str(g.id))]], VERT if suivi == g.id else Color(0, 0, 0, 0))
	var oc := p.onglet("Compétences")
	for k: Array in ReglesCarriere.competences():
		var l := car.niveau(str(k[0]))
		var x := float(car.jeu.atelier.xp.get(k[0], 0.0)) if car.jeu.atelier else 0.0
		var a := ReglesCarriere.xp_niveau(l)
		var b := ReglesCarriere.xp_niveau(l + 1)
		var pct := 100 if l >= 10 else int(clampf((x - a) / (b - a) * 100.0, 0.0, 100.0))
		p.carte(oc, "%s · niveau %d" % [k[1], l], ("%d points · %d %% vers le niveau %d" % [int(x), pct, l + 1] if l < 10 else "%d points · niveau maximal" % int(x))
			+ ("\nLes clients ne confient pas ces travaux à un débutant : commencez par un stage, au centre de formation." if car.stage_obligatoire(str(k[0])) else ""))
	p.carte(oc, "Réputation · %d / 100" % int(ReglesAtelier.rond(car.reputation())), "Elle monte avec les clients satisfaits et les diplômes ; elle ouvre les meilleurs garages et la banque.")
	var od := p.onglet("Diplômes et argent")
	var dipl := (c.dipl as Dictionary).keys().map(func(k: String) -> String: return "✓ " + str(ReglesCarriere.diplome(k).nom))
	p.texte(od, "[b]Diplômes :[/b] " + ("\n".join(dipl) if not dipl.is_empty() else "aucun pour le moment."))
	if c.form is Dictionary:
		p.texte(od, "[color=#9aa0a8]Formation en cours, fin au jour %d.[/color]" % int(c.form.fin))
	var prets: float = (c.loans as Array).reduce(func(s: float, l: Dictionary) -> float: return s + float(l.per), 0.0)
	p.texte(od, "[b]Argent :[/b] %s%s" % [_e(Partie.argent), " · prêts : %s à rembourser (%s par jour)" % [_e(car.du()), _e(prets)] if not (c.loans as Array).is_empty() else ""])
	if e.zone != null and (e.id == "patron" or e.id == "proprio" or c.emp != "aucun" and c.emp != "ing"):
		p.carte(o, "Quitter ce poste", "On vous demandera de confirmer.", [], [["Ne plus travailler ici" if car.possede(str(e.zone)) else "Démissionner", _confirmer_depart.bind(car, p, str(e.zone))]])
	p.touche_fermeture = "vue"
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


# ═══════════ Compte du garage (js/57 panel) ═══════════

## Garage commun, vu par l'hôte : parts, proposition en attente, salaires et dividendes à proposer (js/57 html).
static func _a_deux(car: Carriere, s: Dictionary, p: Panneau, o: Container, rouvrir: Callable) -> void:
	var duo := car.jeu.get_node_or_null("PartieADeux") as PartieADeux
	var hote: String = duo.prenom if duo and duo.prenom != "" else (Reglages.prenom if Reglages.prenom != "" else "L'hôte")
	PanneauxReseau.decisions(p, o, Associes.image(s, hote), "h", func(k: String, x: float, pour: String, prop: int) -> void:
		var r := Associes.demander(s, {"k": k, "x": x, "pour": pour, "prop": prop}, "h", hote)
		if r != "":
			Interface.notifier(r, "attention")
		_rafraichir(p, rouvrir), str(s.associe.nom))


static func compte_garage(car: Carriere, zone: String) -> Panneau:
	var s := car.societe(zone)
	var rouvrir := func() -> void: compte_garage(car, zone)
	var d := Societe.distribuable(s)
	var p := Panneau.creer("Compte du garage · " + str(s.nom), "Solde : %s · vous avez %s" % [_e(float(s.compte)), _e(Partie.argent)])
	var o := p.onglet("Compte")
	if Associes.a_deux(s):
		_a_deux(car, s, p, o, rouvrir)
	else:
		var brut := float(s.sal)
		var tx: Dictionary = Societe.TAX
		p.carte(o, "Votre salaire mensuel (versé tous les 30 jours)", "Vous recevez %s · le garage paie %s, cotisations comprises (salaire brut %s)" % [_e(Societe.r2(brut * (1.0 - float(tx.chSal)))), _e(Societe.r2(brut * (1.0 + float(tx.chPat)))), _e(brut)] if brut > 0.0 else "Pas de salaire.", [],
			[["0 €", func() -> void:
				Societe.fixer_salaire(s, 0.0)
				_rafraichir(p, rouvrir)],
			["1 000 €", func() -> void:
				Societe.fixer_salaire(s, 1000.0)
				_rafraichir(p, rouvrir)],
			["2 000 €", func() -> void:
				Societe.fixer_salaire(s, 2000.0)
				_rafraichir(p, rouvrir)],
			["3 000 €", func() -> void:
				Societe.fixer_salaire(s, 3000.0)
				_rafraichir(p, rouvrir)]], ORANGE)
		var payable := float(d.payable)
		var prudent := PremiersPasPatron.sans_risque(car, zone)
		var verser := func(x: float) -> void:
			var avant := Partie.argent
			var r := Societe.dividendes(s, x)
			Interface.notifier(r if r != "" else "Dividendes versés : %s, dont %s pour vous une fois les 30 %% retenus." % [_e(x), _e(Partie.argent - avant)], "attention" if r != "" else "bien")
			_rafraichir(p, rouvrir)
		p.carte(o, "Dividendes", "Votre part du bénéfice de l'année comptable, une fois l'impôt payé. L'État en retient encore 30 %.",
			[["Bénéfice de l'année comptable", _e(float(d.benefice))], ["Impôt à payer dessus", _e(float(d.is))], ["Déjà versé (brut)", _e(float(d.deja))], ["Ce que vous pouvez vous verser", _e(float(d.dist))]],
			([["Verser %s, garder une semaine de dépenses" % _e(prudent), verser.bind(prudent)]] if prudent >= 10.0 and prudent < floorf(payable) else []) + [["Verser %s (brut)" % _e(floorf(payable)), verser.bind(floorf(payable)), payable >= 1.0]])
	p.carte(o, "Apporter de mon argent au compte", "Pour payer les premières pièces ou une grosse dépense : cet argent ne compte pas dans les recettes du garage.", [],
		[["Apporter 500 €", func() -> void:
			car.apporter(zone, 500.0)
			_rafraichir(p, rouvrir), Partie.argent >= 500.0],
		["Apporter 2 000 €", func() -> void:
			car.apporter(zone, 2000.0)
			_rafraichir(p, rouvrir), Partie.argent >= 2000.0]])
	var ob := p.onglet("Opérations et bilan")
	var ops: Array = (s.ops as Array).slice(-10)
	ops.reverse()
	for op: Dictionary in ops:
		p.ligne(ob, "Jour %d %s · %s" % [int(op.jour), op.heure, op.motif], ("+ " if float(op.dx) > 0.0 else "− ") + _e(absf(float(op.dx))))
	var ex: Dictionary = s.ex
	p.carte(ob, "Année comptable en cours (depuis le jour %d)" % int(ex.debut), "", [["Chiffre d'affaires", _e(float(ex.ca))], ["Charges (pièces, loyer, prêt, salaires)", _e(float(ex.ch))],
		["Bénéfice", _e(Societe.r2(float(ex.ca) - float(ex.ch)))], ["Dividendes versés / dont 30 % retenus", "%s / %s" % [_e(float(ex.div)), _e(float(ex.pfu))]]])
	if not (s.bilans as Array).is_empty():
		var b: Dictionary = (s.bilans as Array)[-1]
		p.carte(ob, "Dernière année comptable (n° %d)" % int(b.annee), "", [["Chiffre d'affaires / charges", "%s / %s" % [_e(float(b.ca)), _e(float(b.ch))]], ["Bénéfice · impôt", "%s · %s" % [_e(float(b.benefice)), _e(float(b["is"]))]]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


# ═══════════ Comptoir des garages (js/42 counter, counterCoin, counterOwner) ═══════════

## Cartes de la carrière ajoutées au comptoir d'un garage (crochet Atelier.cartes_comptoir).
static func cartes_comptoir(car: Carriere, p: Panneau, conteneur: Container, zone: String) -> void:
	var rouvrir := func() -> void:
		p.fermer()
		PanneauxAtelier.comptoir(car.jeu.atelier, zone) if (car.jeu.atelier.zone_travail() == zone and car.employeur().zone != null) or car.possede(zone) else PanneauxAtelier.presentation_garage(car.jeu.atelier, zone)
	if zone == "garage1":
		_comptoir_coin(car, p, conteneur, rouvrir)
	elif ReglesCarriere.ZONE_EMPLOI.has(zone):
		_comptoir_marque(car, p, conteneur, zone, rouvrir)
	elif car.possede(zone):
		p.carte(conteneur, "Votre garage", "Compte %s · charges %s par semaine." % [_e(float(car.societe(zone).compte)), _e(car.immo.semaine(zone))], [], [["Gérer le garage", func() -> void:
			p.fermer()
			PanneauxImmo.fiche(car, zone)]], ORANGE)


## Ce que fait le garage quand son patron travaille ailleurs.
static func _equipe(car: Carriere, zone: String) -> String:
	var n := car.employes.effectif(zone)
	if n == 0:
		if car.depots.ouvert(zone) or car.employeur().id == "aucun":
			return "Sans salarié, seuls quelques clients y déposent leur voiture quand vous travaillez ailleurs : une ou deux par jour, à réparer quand vous voulez, facture entière pour vous."
		return "Sans salarié et sans dépôts, le garage ne rapporte rien quand vous n'y travaillez pas."
	return "Votre salarié fait tourner le garage." if n == 1 else "Vos %d salariés font tourner le garage." % n


## Interrupteur du comptoir : recevoir ou non les voitures déposées quand on travaille ailleurs.
static func _bouton_depots(car: Carriere, zone: String, rouvrir: Callable) -> Array:
	return ["Accepter les dépôts : %s" % ("oui" if car.depots.actif(zone) else "non"), func() -> void:
		car.depots.basculer(zone)
		Interface.notifier("Les clients peuvent laisser leur voiture à votre garage quand vous travaillez ailleurs." if car.depots.actif(zone) else "Plus de dépôts : les voitures déjà là vous attendent encore.", "info")
		rouvrir.call()]


static func _bouton_recruter(car: Carriere, p: Panneau, zone: String) -> Array:
	return ["Recruter", func() -> void:
		p.fermer()
		PanneauxEmployes.recruter(car, zone)]


static func _comptoir_coin(car: Carriere, p: Panneau, ct: Container, rouvrir: Callable) -> void:
	var c := car.c
	var pr := ReglesCarriere.promotion()
	var own := ReglesCarriere.reprise()
	if c.coin and c.emp != "patron":
		PanneauxPatron._carte_boutons(p, ct, "Le Garage du Coin est à vous", "Vous travaillez actuellement : %s. %s Loyer : %s par jour.\nRevenir travailler ici : vous encaissez toute la main-d'œuvre de vos voitures." % [car.employeur().nom, _equipe(car, "garage1"), _e(120.0)], [],
			[_bouton_recruter(car, p, "garage1"),
			_bouton_depots(car, "garage1", rouvrir),
			["Compte du garage", func() -> void:
				p.fermer()
				compte_garage(car, "garage1")],
			["Mon garage", func() -> void:
				p.fermer()
				PanneauxPatron.ouvrir(car, "garage1")],
			["Travailler dans mon garage", _confirmer_retour.bind(car, p) if c.emp != "aucun" else func() -> void:
				car.travailler_au_coin()
				Interface.notifier("Vous travaillez de nouveau dans votre garage.", "bien")
				rouvrir.call()],
			["Revendre le garage (%s)" % _e(float(own.prix) * 0.6), _confirmer_revente.bind(car, p, "garage1")]], ORANGE)
		return
	if not ["apprenti", "meca", "patron"].has(c.emp):
		var retour: bool = c.everMeca
		p.carte(ct, "Le patron se souvient de vous." if retour else "Le patron du Garage du Coin cherche un apprenti.",
			"Pas d'entretien : on vous prend à l'essai. " + ("Vous quitterez votre poste actuel (%s). " % car.employeur().nom if c.emp != "aucun" else "") + ("Vous reprenez votre place de mécanicien (%d %% de la main-d'œuvre)." % int(float(ReglesCarriere.emploi("meca").part) * 100.0) if retour
			else "Vous toucherez %d %% de la main-d'œuvre (le prix du travail, sans les pièces) sur chaque voiture rendue, et vous apprendrez l'entretien de base : vidanges, filtres, batteries." % int(float(ReglesCarriere.emploi("apprenti").part) * 100.0)), [],
			[["Reprendre mon poste de mécanicien" if retour else "Devenir apprenti", func() -> void:
				car.embaucher("meca" if retour else "apprenti")
				p.fermer()          # au travail : la fenêtre rouverte proposait « Démissionner » à la même place
				Interface.effacer_notifications()
				Interface.notifier("Bon retour au Garage du Coin." if retour else "Vous voilà apprenti au Garage du Coin. Un client ne devrait pas tarder.", "bien"), true, true]], ORANGE)
		return
	if c.emp == "apprenti" and int(c.stats.jobs) == 0 and car.jeu.atelier.ordres.any(func(o: Dictionary) -> bool: return o.etat == "accueil"):
		return                       # la toute première cliente attend : son devis, rien d'autre
	var texte := "Vous travaillez ici : %s." % car.employeur().nom
	var boutons := []
	var dit: Dictionary = c.get_or_add("poste_dit", {})      # dit une fois en entier ; ensuite seulement ce qui a changé, en petit, et ce qui se choisit
	var deja: bool = dit.get("emp", "") == c.emp
	dit.emp = c.emp
	if c.emp == "apprenti":
		var avance := [int(c.stats.jobs), car.niveau("entretien")]
		var change: bool = Array(dit.get("avance", [])).map(func(x: Variant) -> int: return int(x)) != avance
		dit.avance = avance
		if deja:
			if change:
				PanneauxAtelier.petit(p, ct, "Mécanicien : %d / %d voitures rendues, entretien niveau %d / %d." % [mini(avance[0], int(pr.jobs)), int(pr.jobs), mini(avance[1], int(pr.niv)), int(pr.niv)])
			return
		texte += "\nPour devenir mécanicien : rendre au moins %d voitures (vous : %d) et atteindre le niveau %d en entretien (vous : %d)." % [int(pr.jobs), int(c.stats.jobs), int(pr.niv), car.niveau("entretien")]
	elif c.emp == "meca":
		texte = "Reprendre ce garage : %s, plus %s pour vos premières pièces ; ensuite %s par jour de loyer et charges.\n%s" % [_e(float(own.prix)), _e(float(own.reserve)), _e(120.0), _conditions_simples(car, own.get("req", {}))] if deja else texte + "\nLe patron songe à prendre sa retraite. Reprendre son garage : %s, plus %s que vous versez sur le compte du garage pour les premières pièces. Loyer et charges : %s par jour. Vous encaisseriez toutes les factures, mais paieriez vous-même les pièces.\nEnsuite, vous pourrez y travailler ou prendre un emploi ailleurs : le garage reste à vous, vos salariés le font tourner.\n%s" % [
			_e(float(own.prix)), _e(float(own.reserve)), _e(120.0), _conditions_simples(car, own.get("req", {}))]
		boutons.append(["Reprendre le garage (%s)" % _e(float(own.prix) + float(own.reserve)), func() -> void:
			var r := car.reprendre_garage()
			Interface.notifier(r if r != "" else "Le Garage du Coin est à vous ! Vous encaissez les factures, et payez les pièces et le loyer. Le compte du garage démarre avec %s." % _e(float(own.reserve)), "attention" if r != "" else "bien")
			rouvrir.call(), car.raison_reprise() == ""])
	elif c.emp == "patron":
		texte = "Loyer et charges : %s par jour." % _e(120.0) if deja else "Vous êtes propriétaire du garage. Loyer et charges : %s par jour de jeu.\nVous pouvez aussi travailler ailleurs en gardant le garage : présentez-vous à l'accueil d'un autre garage. Un salarié le fait tourner sans vous ; seul, vous réparez le soir les voitures qu'on y dépose." % _e(120.0)
		boutons.append(_bouton_recruter(car, p, "garage1"))
		boutons.append(["Compte du garage", func() -> void:
			p.fermer()
			compte_garage(car, "garage1")])
		boutons.append(["Mon garage", func() -> void:
			p.fermer()
			PanneauxPatron.ouvrir(car, "garage1")])
		boutons.append(["Revendre le garage (%s)" % _e(float(own.prix) * 0.6), _confirmer_revente.bind(car, p, "garage1")])
	if not deja:
		texte += "\nPour quitter ce poste : « Ma carrière » (%s, à pied)." % Reglages.nom_touche("carriere")
	PanneauxPatron._carte_boutons(p, ct, "Votre garage" if c.emp == "patron" else "Votre poste", texte, [], boutons, ORANGE)


## Quitter un poste ou vendre son garage ne se fait pas d'un appui de trop : on dit ce que l'on perd, et « Annuler » d'abord.
static func _confirmer(car: Carriere, avant: Panneau, zone: String, titre: String, texte: String, bouton: String, faire: Callable, revenir := Callable()) -> void:
	avant.fermer()
	var retour := revenir if revenir.is_valid() else func() -> void:
		var a: Atelier = car.jeu.atelier
		if (a.zone_travail() == zone and car.employeur().zone != null) or car.possede(zone):
			PanneauxAtelier.comptoir(a, zone)
		else:
			PanneauxAtelier.presentation_garage(a, zone)
	var p := Panneau.creer(titre, StockAtelier.nom_lieu(zone), 640.0, 420.0)
	p.texte(p.corps(), texte)
	p.bouton_pied(bouton, func() -> void:
		faire.call()
		p.fermer()
		retour.call())
	p.bouton_pied("Annuler", func() -> void:
		p.fermer()
		retour.call(), true)
	Interface.ouvrir(p)


## Quitter son poste : dans « Ma carrière » seulement, loin de « Rendre la voiture ».
static func _confirmer_depart(car: Carriere, avant: Panneau, zone: String) -> void:
	var a_vous := car.possede(zone)
	_confirmer(car, avant, zone, "Ne plus travailler ici ?" if a_vous else "Démissionner ?",
		("Le garage reste à vous, et son loyer aussi (%s par jour). %s Vous pourrez revenir y travailler quand vous voudrez." % [_e(120.0), _equipe(car, zone)]) if a_vous
		else "Vous quittez votre poste : %s. Vos diplômes, votre expérience et votre réputation restent." % car.employeur().nom,
		"Ne plus travailler ici" if a_vous else "Démissionner", func() -> void:
			car.demissionner()
			Interface.notifier("Vous ne travaillez plus dans votre garage ; il reste à vous." if a_vous else "Vous avez quitté votre poste.", "attention"),
		func() -> void: carriere(car))


## Un seul poste à la fois : revenir chez soi fait perdre l'autre, et il faudra repasser l'entretien.
static func _confirmer_retour(car: Carriere, avant: Panneau) -> void:
	_confirmer(car, avant, "garage1", "Travailler dans votre garage ?",
		"Vous quittez votre poste actuel : %s. Pour y revenir plus tard, il faudra être embauché de nouveau.\nIci, vous encaissez toute la main-d'œuvre de vos voitures." % car.employeur().nom,
		"Travailler dans mon garage", func() -> void:
			car.travailler_au_coin()
			Interface.notifier("Vous travaillez de nouveau dans votre garage.", "bien"))


static func _confirmer_revente(car: Carriere, avant: Panneau, zone: String) -> void:
	var prix := float(ReglesCarriere.reprise().prix) * 0.6
	_confirmer(car, avant, zone, "Revendre le Garage du Coin ?",
		"Vous touchez %s pour le garage, plus ce qui reste sur le compte du garage une fois ses prêts remboursés.%s" % [_e(prix), " Le nouveau patron vous garde comme mécanicien." if car.c.emp == "patron" else ""],
		"Revendre (%s)" % _e(prix), func() -> void:
			car.revendre_garage()
			Interface.notifier("Le Garage du Coin est vendu.", "attention"))


static func _comptoir_marque(car: Carriere, p: Panneau, ct: Container, zone: String, rouvrir: Callable) -> void:
	var eid: String = ReglesCarriere.ZONE_EMPLOI[zone]
	var em := ReglesCarriere.emploi(eid)
	var c := car.c
	if c.emp == eid:
		var dit: Dictionary = c.get_or_add("poste_dit", {})      # dit une fois en entier, comme au Garage du Coin ; le reste est dans « Ma carrière »
		if dit.get("emp", "") == eid:
			PanneauxAtelier.petit(p, ct, "Votre paie : %s par semaine, plus %d %% de la main-d'œuvre. Le reste : « Ma carrière » (%s, à pied)." % [_e(float(em.sem)), int(float(em.part) * 100.0), Reglages.nom_touche("carriere")])
			return
		dit.emp = eid
		p.carte(ct, "Vous travaillez ici", "%s : %s de paie à la semaine (versée tous les %d jours), plus %d %% de la main-d'œuvre de chaque voiture rendue. Voitures jusqu'au niveau %d de difficulté.\n%s" % [
			car.employeur().nom, _e(float(em.sem)), ReglesCarriere.PAYDAYS, int(float(em.part) * 100.0), int(em.niv), _remuneration(eid)], [], [], ORANGE)
		return
	var attente := int(c.refus.get(eid, 0)) - Partie.jour
	var peut := ReglesCarriere.tout_ok(em.get("req", {}), car.profil())
	var texte := "%s recrute des mécaniciens. Paie à la semaine : %s, plus %d %% de la main-d'œuvre.\n%s\n\nCe qu'on attend d'un candidat :\n%s" % [
		em.lieu, _e(float(em.sem)), int(float(em.part) * 100.0), _remuneration(eid), _conditions(car, em.get("req", {}))]
	if attente > 0:
		texte += "\n[color=#f0a050]Votre dernière candidature a été refusée : revenez dans %d jour%s.[/color]" % [attente, "s" if attente > 1 else ""]
	texte += "\nL'entretien d'embauche est un questionnaire de %d questions de mécanique : il faut au moins %d bonnes réponses." % [int(ReglesCarriere.ENTRETIEN.n), int(ReglesCarriere.ENTRETIEN.min)]
	if not car.garages_possedes().is_empty():
		texte += "\nVous gardez votre garage : on peut être patron et travailler ici."
	elif c.emp != "aucun":
		texte += "\nSi vous êtes pris, vous quittez votre poste actuel (%s)." % car.employeur().nom
	var carte := p.carte_prete(ct, "Candidature", "", [], [], ORANGE)
	p.texte(carte.get_child(0) as Container, texte)
	p.carte(ct, "Entretien d'embauche", "" if peut and attente <= 0 else "Remplissez d'abord les conditions ci-dessus.", [], [["Passer l'entretien d'embauche", func() -> void:
		p.fermer()
		entretien(car, eid), peut and attente <= 0]], ORANGE)


## Entretien d'embauche (js/42 interview) : QCM de 5 questions, 4 bonnes réponses.
static func entretien(car: Carriere, eid: String) -> void:
	var em := ReglesCarriere.emploi(eid)
	Qcm.lancer("Entretien d'embauche · " + str(em.lieu), int(ReglesCarriere.ENTRETIEN.n), int(ReglesCarriere.ENTRETIEN.min), "Le responsable de l'atelier vous pose quelques questions techniques.",
		func(ok: bool, s: int, n: int, ratees: Array) -> void:
			var p: Panneau
			if ok:
				var a_soi := car.garages_possedes()
				car.embaucher(eid)
				p = Panneau.creer("Embauché !", str(em.lieu), 640.0, 420.0)
				p.texte(p.corps(), "Bravo, %d bonnes réponses sur %d. Vous êtes engagé chez [b]%s[/b] : %s de paie à la semaine.\nC'est votre nouveau lieu de travail : vos clients arrivent à ce comptoir, de 8 h à 19 h. Vos outils vous suivent." % [s, n, em.lieu, _e(float(em.sem))])
				if not a_soi.is_empty():
					var z := str(a_soi[0])
					var seul := car.employes.effectif(z) == 0
					p.texte(p.corps(), "[b]%s reste à vous.[/b] %s" % [StockAtelier.nom_lieu(z), "Une ou deux voitures par jour vous y seront déposées, à réparer le soir ou plus tard : vous gardez toute la facture. Avec un salarié, il tourne aussi sans vous." if seul else "Votre équipe continue d'y travailler ; passez à son bureau pour les commandes, les salaires et les comptes."])
				p.bouton_pied("Au travail", p.fermer, true)
			else:
				car.c.refus[eid] = Partie.jour + ReglesCarriere.REFUS_JOURS
				p = Panneau.creer("Candidature refusée", str(em.lieu), 680.0, 520.0)
				p.texte(p.corps(), "%d bonne%s réponse%s sur %d : ce n'est pas suffisant. Revenez dans %d jours.\n\n%s" % [s, "s" if s > 1 else "", "s" if s > 1 else "", n, ReglesCarriere.REFUS_JOURS, Qcm.a_retenir(ratees)])
				p.bouton_pied("Fermer", p.fermer, true)
			Interface.ouvrir(p))


# ═══════════ Centre de formation (js/42 school, exam) ═══════════

static func ecole(car: Carriere) -> Panneau:
	var c := car.c
	var rouvrir := func() -> void: ecole(car)
	var p := Panneau.creer("Centre de formation automobile", "Diplômes et stages · vous avez %s" % _e(Partie.argent))
	var od := p.onglet("Diplômes")
	p.texte(od, "Une formation dure des jours de jeu : vous continuez à travailler en attendant.")
	if c.form is Dictionary:
		var f: Dictionary = c.form
		if f.type == "dipl":
			var d := ReglesCarriere.diplome(str(f.id))
			var ouvert := car.examen_ouvert()
			p.carte(od, "En cours : %s" % d.nom, "L'examen est ouvert !" if ouvert else "Encore %d jour(s) (fin au jour %d)." % [int(f.fin) - Partie.jour, int(f.fin)], [],
				[["Passer l'examen", func() -> void:
					p.fermer()
					examen(car), ouvert]], ORANGE)
		else:
			p.carte(od, "Stage en cours", "Fin au jour %d." % int(f.fin))
	for id: String in ReglesCarriere.donnees().get("diplomes", {}):
		var d := ReglesCarriere.diplome(id)
		if (c.dipl as Dictionary).has(id):
			p.carte(od, "✓ " + str(d.nom), "Obtenu au jour %d." % int(c.dipl[id]), [], [], VERT)
			continue
		var did := id
		var req: Dictionary = d.get("req", {})
		var ok := ReglesCarriere.tout_ok(req, car.profil())
		p.carte(od, str(d.nom), "%s · %d jours · examen de %d questions (%d bonnes réponses)%s" % [_e(float(d.cout)), int(d.jours), int(d.n), int(d.min), "\n" + _conditions_simples(car, req) if not req.is_empty() else ""], [],
			[["S'inscrire", func() -> void:
				var r := car.inscrire_diplome(did)
				Interface.notifier(r if r != "" else "Inscription validée. Examen disponible au jour %d." % int(car.c.form.fin), "attention" if r != "" else "bien")
				_rafraichir(p, rouvrir), ok and c.form == null and Partie.argent >= float(d.cout)]])
	var os := p.onglet("Stages")
	p.texte(os, "Stages courts : %s, %d jours, +%d points d'expérience dans la compétence." % [_e(float(ReglesCarriere.STAGE.cout)), int(ReglesCarriere.STAGE.jours), int(ReglesCarriere.STAGE.xp)])
	for k: Array in ReglesCarriere.competences():
		var comp := str(k[0])
		p.carte(os, "Stage : %s" % str(k[1]).to_lower(), "Vous : niveau %d" % car.niveau(comp), [], [["S'inscrire", func() -> void:
			var r := car.inscrire_stage(comp)
			Interface.notifier(r if r != "" else "Stage commencé : fin au jour %d." % int(car.c.form.fin), "attention" if r != "" else "bien")
			_rafraichir(p, rouvrir), c.form == null and Partie.argent >= float(ReglesCarriere.STAGE.cout)]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func examen(car: Carriere) -> void:
	if not car.examen_ouvert():
		return
	var d := ReglesCarriere.diplome(str(car.c.form.id))
	Qcm.lancer("Examen · " + str(d.nom), int(d.n), int(d.min), "Examen : %d questions, %d bonnes réponses pour réussir." % [int(d.n), int(d.min)],
		func(ok: bool, s: int, n: int, ratees: Array) -> void:
			car.resultat_examen(ok)
			var p := Panneau.creer("Diplôme obtenu" if ok else "Examen raté", str(d.nom), 680.0, 520.0)
			if ok:
				p.texte(p.corps(), "%d bonnes réponses sur %d : vous obtenez le [b]%s[/b]. Votre réputation progresse." % [s, n, d.nom])
			else:
				p.texte(p.corps(), "%d bonne(s) réponse(s) sur %d : il en fallait %d. Révisez et repassez l'examen demain (jour %d).\n\n%s" % [s, n, int(d.min), int(car.c.form.fin), Qcm.a_retenir(ratees)])
			p.bouton_pied("Fermer", p.fermer, true)
			Interface.ouvrir(p))


# ═══════════ Banque (js/42 bank) ═══════════

static func banque(car: Carriere) -> Panneau:
	var rouvrir := func() -> void: banque(car)
	var max_ := car.pret_max()
	var place := maxf(0.0, max_ - car.du())
	var p := Panneau.creer("Banque du Quartier", "Vous pouvez emprunter jusqu'à %s · déjà dû : %s · disponible : %s" % [_e(max_), _e(car.du()), _e(place)])
	var c := p.corps()
	p.texte(c, "La banque prête selon votre réputation et votre poste. Remboursement chaque jour de jeu, avec %d %% d'intérêts par an." % int(ReglesCarriere.LOAN_RATE * 100.0))
	for i in (car.c.loans as Array).size():
		var l: Dictionary = car.c.loans[i]
		var k := i
		p.carte(c, "Prêt de %s" % _e(float(l.x)), "Reste %s · %s par jour" % [_e(float(l.rest)), _e(float(l.per))], [], [["Solder", func() -> void:
			car.rembourser(k)
			_rafraichir(p, rouvrir), Partie.argent >= float(l.rest)]])
	var montants: Array = (ReglesCarriere.donnees().get("prets", []) as Array).filter(func(x: float) -> bool: return x <= place)
	if montants.is_empty():
		p.texte(c, "[color=#9aa0a8]Aucun prêt possible pour le moment : remboursez ou progressez dans votre carrière.[/color]")
	else:
		var boutons := montants.map(func(x: float) -> Array: return ["%s sur %d j" % [_e(x), ReglesCarriere.pret_jours(x)], func() -> void:
			car.emprunter(x)
			_rafraichir(p, rouvrir)])
		p.carte(c, "Emprunter", "Vous rendez la somme empruntée, plus %d %% par an." % int(ReglesCarriere.LOAN_RATE * 100.0), [], boutons, ORANGE)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
