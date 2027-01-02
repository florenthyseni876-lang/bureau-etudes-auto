class_name PanneauxPatron
extends RefCounted
## Panneau « Mon garage » du patron (portage de l'interface de js/66 MWPAT.panel) : onglets Garage (réputation, affluence,
## contrat de flotte, objectifs, semaines passées), Stock (agrandir la réserve, réapprovisionnement automatique), Prix
## (taux horaire, marge sur les pièces) et Travaux acceptés (préréglages, familles).

const ORANGE := Color(0.98, 0.72, 0.25)
const VERT := Color(0.4, 0.85, 0.45)
const ROUGE := Color(0.95, 0.4, 0.35)


static func _e(v: float) -> String:
	return Partie.euros(v)


static func _v(x: float) -> String:   # nombre à la française
	return str(x).replace(".", ",")


static func _pct(x: float) -> String:
	return "%d %%" % int(ReglesAtelier.rond(x * 100.0))


## Carte dont les boutons passent à la ligne (beaucoup de boutons) : [[texte, Callable, actif?]].
static func _carte_boutons(p: Panneau, o: Container, titre: String, sous: String, lignes: Array, boutons: Array, accent := Color(0, 0, 0, 0), complement := Callable()) -> PanelContainer:
	return p.carte(o, titre, sous, lignes, [], accent, func(v: VBoxContainer) -> void:
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 8)
		fl.add_theme_constant_override("v_separation", 6)
		v.add_child(fl)
		for b: Array in boutons:
			var bt := p._bouton(str(b[0]), b[1])
			bt.disabled = b.size() > 2 and not bool(b[2])
			if b.size() > 3 and bool(b[3]):
				bt.set_meta("premier", true)
			fl.add_child(bt)
		if complement.is_valid():
			complement.call(v))


## Ouvre « Mon garage · nom » sur l'onglet donné (0 Garage, 1 Stock, 2 Prix, 3 Travaux acceptés).
static func ouvrir(car: Carriere, zone: String, onglet := 0) -> Panneau:
	var pa := car.patron
	var p := Panneau.creer("Mon garage · " + StockAtelier.nom_lieu(zone), "Compte du garage : %s" % _e(float(car.societe(zone).compte)))
	var rouvrir := func() -> void:
		var i := p.onglet_courant()
		p.fermer()
		ouvrir(car, zone, i)
	var o_garage := p.onglet("Garage")
	p.plus_tard(o_garage, func() -> void: _garage(pa, p, o_garage, zone, rouvrir))
	var o_stock := p.onglet("Stock")
	p.plus_tard(o_stock, func() -> void: _stock(car, p, o_stock, zone, rouvrir))
	var o_prix := p.onglet("Prix")
	p.plus_tard(o_prix, func() -> void: _prix(pa, p, o_prix, zone, rouvrir))
	var o_travaux := p.onglet("Travaux acceptés")
	p.plus_tard(o_travaux, func() -> void: _travaux(pa, p, o_travaux, zone, rouvrir))
	p.choisir_onglet(onglet)
	p.bouton_pied("Compte du garage", func() -> void:
		p.fermer()
		PanneauxCarriere.compte_garage(car, zone))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _garage(pa: Patron, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	var g := pa.G(zone)
	var et := pa.etoiles(zone)
	var objs := pa.objectifs(zone)
	var faits := objs.filter(func(x: Dictionary) -> bool: return x.fait).size()
	var s := pa.suivant(zone)
	p.carte(o, "Le garage en ce moment", "", PremiersPasPatron.en_ce_moment(pa.carriere, zone))
	p.carte(o, "Réputation du garage : %s%s  (%d / 100)" % ["★".repeat(et), "☆".repeat(5 - et), int(ReglesAtelier.rond(pa.reputation(zone)))],
		"Elle monte avec chaque voiture rendue à l'heure à un client content, et baisse avec les retards, les clients mécontents et les retours sous garantie. Plus elle est haute, plus les clients viennent (jusqu'à × 1,3) et mieux ils acceptent des prix au-dessus de ceux du quartier.",
		[["Nombre de clients (selon prix, spécialité, réputation)", "× " + _v(pa.flux(zone))],
		["Objectifs atteints", "%d / %d%s" % [faits, objs.size(), (" · suivant : " + str(s.but)) if not s.is_empty() else " · tous atteints"]],
		["Bonus d'affluence (objectifs)", "+%d %%" % int(ReglesAtelier.rond(float(g.get("bonus", 0.0)) * 100.0))]], [], ORANGE)
	var c: Variant = g.get("contrat")
	if c is Dictionary and c.statut == "propose":
		p.carte(o, "Contrat de flotte : " + str(c.nom), "%d voitures en 7 jours · prime %s. Proposition valable jusqu'au jour %d. Pendant le contrat, la flotte amène 25 %% de voitures en plus." % [int(c.obj), _e(float(c.prime)), int(c.expire)], [],
			[["Accepter le contrat", func() -> void:
				if pa.accepter(zone):
					Interface.notifier("Contrat accepté : 7 jours pour le remplir.", "bien")
				rouvrir.call()],
			["Refuser", func() -> void:
				pa.refuser(zone)
				rouvrir.call()]], VERT)
	elif c is Dictionary and c.statut == "encours":
		p.carte(o, "Contrat de flotte : " + str(c.nom), "Chaque voiture rendue à un client au moins satisfait compte. Prime %s si l'objectif est atteint." % _e(float(c.prime)),
			[["Avancement", "%d / %d voitures · fin le jour %d" % [int(c.faits), int(c.obj), int(c.fin)]]], [], VERT)
	else:
		var txt := "Des entreprises (taxis, ambulances, livreurs…) proposent parfois un contrat à un garage d'au moins 2 étoiles qui a une équipe."
		if c is Dictionary and c.get("issue") != null:
			txt += " Dernier contrat (%s) : %s." % [c.nom, "réussi, prime touchée" if c.issue == "reussi" else ("manqué" if c.issue == "manque" else "non accepté")]
		p.carte(o, "Contrat de flotte", txt)
	var lignes := []
	for x: Dictionary in objs:
		lignes.append([("✓ " if x.fait else ("◐ " if x.ok else "○ ")) + str(x.nom), str(x.rec)])
	p.carte(o, "Objectifs du patron", "", lignes)
	var b := pa.bord(zone, "sem")
	p.carte(o, "7 derniers jours (compte du garage)", "", [["Voitures rendues (vous / l'équipe)", "%d / %d" % [int(b.joueur.n), int(b.employes.n)]],
		["Chiffre d'affaires", _e(float(b.ca))], ["Charges", _e(float(b.charges))], ["Bénéfice", _e(float(b.benefice))],
		["Clients arrivés par jour", _v(float(b.aff.parJour))]])
	var recaps: Array = g.get("recaps", [])
	if not recaps.is_empty():
		var lr := []
		for x: Dictionary in recaps:
			lr.append(["Semaine finie le jour %d" % (int(x.d) - 1), "%d voitures · CA %s · bénéfice %s" % [int(x.n), _e(float(x.ca)), _e(float(x.benef))]])
		p.carte(o, "Semaines passées", "", lr)


static func _stock(car: Carriere, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	var pa := car.patron
	var g := pa.G(zone)
	var st := car.jeu.atelier.stock if car.jeu and car.jeu.atelier else null
	if st:
		p.carte(o, "Réserve", "", [["Pièces en réserve", "%d / %d" % [st.total(zone), st.capacite(zone)]]])
	_reappro(pa, p, o, zone, rouvrir)
	var niv := int(g.niv)
	var nx: Dictionary = Patron.NIVEAUX[niv + 1] if niv + 1 < Patron.NIVEAUX.size() else {}
	var boutons := []
	if not nx.is_empty():
		boutons.append(["Agrandir (%s, compte du garage)" % _e(float(nx.prix)), func() -> void:
			var r := pa.agrandir(zone)
			Interface.notifier(("Réserve agrandie : %s." % str(Patron.NIVEAUX[int(g.niv)].nom).to_lower()) if r.ok else str(r.why), "bien" if r.ok else "attention")
			rouvrir.call()])
	p.carte(o, "Agrandir la réserve", ("Étape suivante : %s, +%d places au total, %s.\n" % [nx.nom, int(nx.places), _e(float(nx.prix))] if not nx.is_empty() else "La réserve est au plus grand.\n")
		+ "Plus de place : plus de pièces d'avance, donc moins de voitures bloquées en attente d'une livraison.",
		[["Actuellement", "%s (+%d places)" % [Patron.NIVEAUX[niv].nom, int(Patron.NIVEAUX[niv].places)]]], boutons)
	var suivies: Dictionary = g.auto.ids
	if st and not suivies.is_empty():
		var lignes := []
		for id: String in suivies:
			var q: Array = suivies[id]
			var en := st.en_commande(zone, id)
			lignes.append([str(Catalogues.piece(id).get("nom", id)), "stock %d%s · mini %d · visé %d" % [st.qte(zone, id), (" (+%d)" % en) if en > 0 else "", int(q[0]), int(q[1])]])
		p.carte(o, "Pièces suivies", "", lignes)


## Commande du soir : c'est elle qui nourrit l'équipe quand on travaille ailleurs, donc en tête de l'onglet.
static func _reappro(pa: Patron, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	var au: Dictionary = pa.G(zone).auto
	var suivies: Dictionary = au.ids
	_carte_boutons(p, o, "Réapprovisionnement automatique", "Quand une pièce suivie passe sous son minimum, la commande du soir la remonte à la quantité visée (livraison le lendemain à 9 h), payée par le compte du garage, sans dépasser le plafond.",
		[["État", "activé : commande chaque soir à 19 h" if au.on else "désactivé"], ["Plafond par commande", _e(float(au.budget))], ["Pièces suivies", str(suivies.size())]],
		[["Désactiver" if au.on else "Activer", func() -> void:
			au.on = not bool(au.on)
			if au.on and suivies.is_empty():
				pa.suivre_courantes(zone, 1, 3)
			rouvrir.call()],
		["Suivre les pièces courantes (1 mini, 3 visées)", func() -> void:
			pa.suivre_courantes(zone, 1, 3)
			rouvrir.call()],
		["Commander maintenant", func() -> void:
			var r := pa.reappro(zone, true)
			if not r.is_empty() and int(r.n) == 0 and not r.has("why"):
				Interface.notifier("Rien à commander : les pièces suivies sont au-dessus de leur minimum.", "info")
			rouvrir.call(), not suivies.is_empty()],
		["Plafond − 100 €", func() -> void:
			au.budget = clampi(int(au.budget) - 100, 0, 20000)
			rouvrir.call(), int(au.budget) > 0],
		["Plafond + 100 €", func() -> void:
			au.budget = clampi(int(au.budget) + 100, 0, 20000)
			rouvrir.call()]], ORANGE)


static func _prix(pa: Patron, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	var b := pa.taux_base(zone)
	var t := pa.taux(zone)
	var m := pa.marge(zone)
	var ind := pa.indice(zone)
	var ex := pa.exigence(zone)
	var fixer := func(dt: float, dm: float) -> void:
		pa.fixer_prix(zone, t + dt if dt != 0.0 else null, m + dm if dm != 0.0 else null)
		rouvrir.call()
	_carte_boutons(p, o, "Vos tarifs", "Taux horaire de main-d'œuvre de %s à %s ; marge sur les pièces de +10 %% à +80 %%." % [_e(ReglesAtelier.rond(b * Patron.TAUX_MIN)), _e(ReglesAtelier.rond(b * Patron.TAUX_MAX))],
		[["Taux horaire", "%s/h (quartier : %s/h)" % [_e(t), _e(b)]], ["Marge sur les pièces", "+%d %% (habituel : +30 %%)" % int(ReglesAtelier.rond((m - 1.0) * 100.0))],
		["Indice de prix (1 = prix habituels)", _v(ind)], ["Affluence due aux prix", "× " + _v(Patron.r2(pa.flux_prix(zone)))],
		["Note des clients", ("−%s ★" % _v(ex)) if ex > 0.0 else "normale"]],
		[["Taux − 5 €", fixer.bind(-5.0, 0.0), t > ReglesAtelier.rond(b * Patron.TAUX_MIN)],
		["Taux + 5 €", fixer.bind(5.0, 0.0), t < ReglesAtelier.rond(b * Patron.TAUX_MAX)],
		["Marge − 5 %", fixer.bind(0.0, -0.05), m > Patron.MARGE_MIN + 0.001],
		["Marge + 5 %", fixer.bind(0.0, 0.05), m < Patron.MARGE_MAX - 0.001],
		["Revenir aux prix habituels", func() -> void:
			pa.fixer_prix(zone, b, Patron.MARGE0)
			rouvrir.call()]], ORANGE)
	p.carte(o, "Ce que ça change", "Plus cher : moins de clients (affluence × %s à +20 %%), et des clients plus exigeants (−0,5 étoile à +20 %%). Moins cher : plus de clients (jusqu'à × %s), mais moins de marge par voiture, et aucune étoile en plus. Les nouveaux prix valent pour les clients qui arrivent ensuite." % [_v(Patron.r2(pow(1.2, -2.0))), _v(Patron.FLUX_MAX)])


static func _travaux(pa: Patron, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	var g := pa.G(zone)
	var part := pa.part(zone)
	var pre := []
	for k: String in Patron.PRESETS:
		pre.append([str(Patron.PRESETS[k].nom), func() -> void:
			pa.preset(zone, k)
			rouvrir.call()])
	_carte_boutons(p, o, "Préréglages", "", [["Demandes acceptées", _pct(part)], ["Affluence totale", "× " + _v(pa.flux(zone))]], pre, ORANGE)
	p.carte(o, "Familles de travaux", "Les clients qui arrivent ne demandent que les travaux acceptés. Un garage spécialisé reçoit moins de clients, mais pas en proportion : avec %s des demandes acceptées, l'affluence est × %s." % [_pct(part), _v(Patron.r2(sqrt(maxf(0.05, part))))])
	var boutons := []
	for k: String in Patron.FAMILLES:
		var on: bool = g.acc.get(k, true) != false
		boutons.append([("✓ " if on else "✗ ") + str(Patron.FAMILLES[k].nom), func() -> void:
			pa.basculer(zone, k)
			rouvrir.call()])
	_carte_boutons(p, o, "Accepté (✓) ou refusé (✗) : cliquez pour changer", "", [], boutons)
