class_name PanneauxAtelier
extends RefCounted
## Fenêtres de l'atelier (Panneau), comme les panneaux de js/41 et js/59 : comptoir et devis, points de la voiture
## (capot, dessous, roues, habitacle), facture et voiture rendue, étagère (stock), établi (inventaire, outils, ferraille,
## magasin), ordinateur (commandes), carnet d'atelier, travail automatique ; et la fiche de travail à droite de l'écran.

const VERT := Color(0.4, 0.85, 0.45)
const ORANGE := Color(0.98, 0.72, 0.25)
const ROUGE := Color(0.95, 0.4, 0.35)
const NOMS_POINTS := {"capot": "Capot", "cabine": "Habitacle", "dessous": "Dessous", "av": "Roues avant", "ar": "Roues arrière"}


static func _e(v: float) -> String:
	return Partie.euros(v)


static func _etoiles(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(5 - n)


## Ferme ce panneau et rouvre la même fenêtre à jour (après une action).
static func _rafraichir(p: Panneau, rouvrir: Callable) -> void:
	if Partie.attente_hote:             # à deux, chez l'invité : la fenêtre attend la décision de l'hôte
		await Partie.reponse_hote
		if not is_instance_valid(p) or not p.is_inside_tree() or p.is_queued_for_deletion():
			return
	p.fermer()
	rouvrir.call()


## Exécute une action de l'atelier ; affiche son refus ; rafraîchit le panneau.
static func _agir(p: Panneau, action: Callable, rouvrir: Callable) -> void:
	var r: Variant = action.call()
	if r is String and r != "":
		Interface.notifier(r, "attention")
	_rafraichir(p, rouvrir)


static func _ligne_voiture(o: Dictionary) -> String:
	return "%s · %s%s · %s km" % [o.client, o.plaque, " · %d" % int(o.an) if int(o.get("an", 0)) > 0 else "", Carnet_nombre(float(o.km))]


static func Carnet_nombre(v: float) -> String:
	var s := str(int(v))
	var r := ""
	while s.length() > 3:
		r = "\u202f" + s.right(3) + r
		s = s.left(-3)
	return s + r


static func _progres(a: Atelier, o: Dictionary) -> String:
	if not (o.ordre as Array).is_empty():
		return "%d/%d" % [(o.ordre as Array).filter(func(id: String) -> bool: return o.done.has(id)).size(), (o.ordre as Array).size()]
	return "réparé" if o.get("symp") is Dictionary and o.done.has(o.symp.c) else ("cause trouvée" if Diagnostic.trouvee(o) else "à diagnostiquer")


# ═══════════ Comptoir et devis ═══════════

## Cartes des autres domaines (embauche, gestion, travaux sur sa voiture). Chez l'autre joueur, aucune : ce serait notre carrière.
static func _cartes(a: Atelier, p: Panneau, c: Container, zone: String) -> void:
	if Partie.invite:
		return
	for f: Callable in a.cartes_comptoir:
		f.call(p, c, zone)


## Une ligne qui renseigne, sans rien à choisir : plus petite et plus pâle que le reste.
static func petit(p: Panneau, dans: Container, texte: String) -> RichTextLabel:
	var r := p.texte(dans, texte)
	r.add_theme_font_size_override("normal_font_size", 13)
	r.add_theme_color_override("default_color", Color("9aa0a8"))
	return r


## `details` : l'ordre dont le devis est montré ligne par ligne. Un seul client au comptoir : toujours. Plusieurs : on compare d'abord (demande,
## total, votre part, délai), et « Détails » montre les lignes, la plaque et le kilométrage.
static func comptoir(a: Atelier, zone: String, details := "") -> Panneau:
	var g: GarageAtelier = a.garages.get(zone, a.garages["garage1"])
	var p := Panneau.creer("Comptoir · " + g.nom, "%s · réputation %s / 100 · %d voiture(s) rendue(s)" % [Partie.heure_texte(), String.num(a.reputation, 1).replace(".", ","), int(a.stats.rendues)])
	var c := p.corps()
	var rien := true                 # les clients d'abord : ce qu'on vient faire au comptoir ne doit pas être sous l'écran
	var plusieurs := a.ordres_de(zone).filter(func(x: Dictionary) -> bool: return x.get("etat", "") == "accueil").size() > 1
	for o: Dictionary in a.ordres_de(zone):
		var etat := str(o.get("etat", ""))
		if etat == "accueil":
			rien = false
			var d := ReglesAtelier.devis_ordre(o)
			var lignes := []
			var entier: bool = not plusieurs or str(o.id) == details
			if entier:
				for l: Dictionary in d.lignes:
					lignes.append([l.nom, _e(l.prix)])
				lignes.append(["Main-d'œuvre (%d min à %s/h)" % [int(d.mo), _e(o.taux)], _e(d.mainOeuvre)])
			lignes.append(["Total du devis" if o.type == "travaux" else "Diagnostic (avant pièces)", _e(d.facture)])
			var promis := int(maxf(0.0, a.promesse(o) - a.t_ouvert()))
			var part := ReglesAtelier.paie({"mainOeuvre": d.mainOeuvre, "facture": d.facture}, a.employeur_de(o)) if a.employeur().get("paie", "") == "tache" else 0.0
			if part > 0.0:
				lignes.append(["Votre part", _e(part)])
			if promis <= 660 or int(a.stats.rendues) > 0 or plusieurs:      # à la toute première voiture, rien ne presse : un mot de moins à lire ; à plusieurs, on compare
				lignes.append(["À rendre", "première fois : prenez votre temps"] if a.sans_delai(o) else ["À rendre", "rien ne presse"] if promis > 660 else ["À rendre dans", ("%d h %02d" % [promis / 60, promis % 60] if promis >= 60 else "%d min" % promis) + " d'ouverture"])
			var sous := (_ligne_voiture(o) if entier else str(o.client)) + ("\nIl veut récupérer ses anciennes pièces." if o.get("rend", false) else "")
			var attente := livraison_a_prevoir(a, o)
			if attente != "":
				sous += "\nAttention. " + attente
			var boutons := [["Accepter le travail", func() -> void:
				a.accepter(o)
				p.fermer(), true, details == "" or str(o.id) == details]]
			if plusieurs:
				boutons.push_front(["Moins de détails" if entier else "Détails", func() -> void: _rafraichir(p, func() -> void: comptoir(a, zone, "" if entier else str(o.id)))])
			p.carte(c, "%s · %s" % [a.nom_voiture(o), a.demande(o)], sous, lignes, boutons, ORANGE)
		elif etat == "travail":
			rien = false
			var raison := a.pret_a_rendre(o)
			var reste := a.manque(o)
			p.carte(c, "%s%s · %s (%s)" % [a.nom_voiture(o), a.etiquette(o), o.nom if o.type == "travaux" else "diagnostic", _progres(a, o)], _ligne_voiture(o) + ("\n" + reste if reste != "" else ""),
				[], [["Rendre la voiture" if reste == "" else "Rendre sans finir…", func() -> void: _rafraichir(p, func() -> void: rendre(a, o)), raison == "", reste == ""]], VERT if raison == "" else Color(0, 0, 0, 0))
		elif etat == "depot":
			rien = false
			var arrive: bool = a._scene.get(o.id, {}).get("conducteur") != null
			var jours := maxi(1, int(o.depot.jour) + Depots.JOURS - Partie.jour)
			var devis := ReglesAtelier.devis_ordre(o)
			p.carte(c, "Déposée : %s" % a.nom_voiture(o), "%s\nMot de %s : %s\nSi vous n'y touchez pas, la voiture est reprise dans %d jour%s, sans frais ni mauvaise note." % [_ligne_voiture(o), o.client, a.demande(o), jours, "s" if jours > 1 else ""],
				[["Total du devis" if o.type == "travaux" else "Diagnostic (avant pièces)", _e(devis.facture)]], [["Prendre la clé", func() -> void:
				a.accepter(o)
				p.fermer(), not arrive, true]], ORANGE)
		elif etat == "arrivee":
			rien = false
			p.carte(c, "%s arrive" % o.client, "%s · %s" % [a.nom_voiture(o), a.demande(o)])
	var attente := []
	for w: Dictionary in a.file.filter(func(x: Dictionary) -> bool: return str(x.get("zone", zone)) == zone):      # la file de l'employeur n'est pas celle de son garage
		rien = false
		var reste := maxf(0.0, ReglesAtelier.PATIENCE - (a.t_ouvert() - float(w.ot)))
		attente.append("%s (encore %d h %02d)" % [w.client, int(reste) / 60, int(reste) % 60])
	_cartes(a, p, c, zone)
	if not attente.is_empty():       # rien à y faire d'ici : en petit, sous ce qui se choisit
		petit(p, c, "À l'accueil, en attente d'un pont : %s." % ", ".join(attente))
	if rien:
		p.texte(c, "Aucun client pour le moment. Les voitures arrivent de 8 h à 19 h." if a.ouvert() else "Le garage est fermé : les clients arrivent de 8 h à 19 h.")
	p.bouton_pied("Carnet d'atelier", func() -> void: _rafraichir(p, func() -> void: carnet(a)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Avant d'accepter : les pièces demandées qui manquent au stock, quand elles seraient livrées, et si la voiture sera en retard. "" s'il
## ne manque rien, ou si la cause de la panne n'est pas connue (on ne la souffle pas).
static func livraison_a_prevoir(a: Atelier, o: Dictionary) -> String:
	var zone := str(o.zone)
	var manque: Array = (o.ordre as Array).filter(func(id: String) -> bool: return o.parts.has(id) and not o.parts[id].has("na") and (a.besoins(zone)[1] as Array).has(id))
	if manque.is_empty():
		return ""
	var due := 0
	for id: String in manque:
		var arrive := StockAtelier.echeance("next", a.t_abs())
		for cmd: Dictionary in a.stock.commandes(zone):
			if (cmd.items as Dictionary).has(id):
				arrive = mini(arrive, int(cmd.due))
		due = maxi(due, arrive)
	var ouvert := floorf(due / 1440.0) * 660.0 + clampf(fmod(due, 1440.0) - ReglesAtelier.OUVERTURE, 0.0, 660.0)
	# l'employeur commande lui-même ; le patron, lui, doit le faire : « livraison demain » lui laissait croire que c'était parti
	var a_commander: bool = a.payeur(zone) == "biz" and manque.any(func(id: String) -> bool: return a.stock.en_commande(zone, id) <= 0)
	return "Pas en stock : %s. %s %s%s" % [PremierClient._noms(o, manque), "À commander à l'ordinateur du bureau : livraison" if a_commander else "Livraison", StockAtelier.texte_echeance(due, a.t_abs()),
		" : la voiture sera rendue en retard, et le client le notera." if ouvert > a.promesse(o) and not a.sans_delai(o) else "."]


## Accueil d'un garage où le joueur ne travaille pas : taux, clientèle, travaux (le lot carrière y proposera l'embauche).
static func presentation_garage(a: Atelier, zone: String) -> Panneau:
	var g: GarageAtelier = a.garages.get(zone)
	var p := Panneau.creer(g.nom if g else zone, "Garage ouvert de 8 h à 19 h", 760.0, 720.0)
	var c := p.corps()
	var clientele: Array = Catalogues.donnees("travaux").get("modeles_clients", {}).get(zone, [])
	var km: Array = ReglesAtelier.KMR.get(zone, ReglesAtelier.KMR.garage1)
	p.texte(c, "Vous ne travaillez pas ici : les clients de ce garage sont pris en charge par son personnel.")
	_cartes(a, p, c, zone)           # ce qu'on vient y faire (se faire embaucher, gérer) avant la présentation
	p.carte(c, "Atelier", "", [["Taux horaire de main-d'œuvre", "%s/h" % _e(Catalogues.taux_horaire(zone))],
		["Ponts élévateurs", str(g.ponts.size() if g else 0)], ["Réserve de pièces", "%d places" % a.stock.capacite(zone)],
		["Kilométrage des voitures", "%s à %s km" % [Carnet_nombre(float(km[0])), Carnet_nombre(float(km[1]))]]])
	if not clientele.is_empty():
		p.texte(c, "[b]Clientèle :[/b] " + ", ".join(clientele.slice(0, 8).map(func(m: Array) -> String: return "%s %s" % [m[0], m[1]])) + ("…" if clientele.size() > 8 else ""))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


# ═══════════ Points de la voiture (js/41 openPoint, rowHTML) ═══════════

static func _pieces_du_point(o: Dictionary, kind: String) -> Array:
	return Catalogues.pieces().filter(func(q: Dictionary) -> bool:
		if o.parts.get(q.id, {}).has("na"):
			return false
		match kind:
			"capot", "dessous", "cabine":
				return q.zone == kind
		return q.zone == "roue" and (q.ax == "*" or q.ax == kind))


static func point(a: Atelier, o: Dictionary, kind: String) -> Panneau:
	var rouvrir := func() -> void: point(a, o, kind)
	var p := Panneau.creer("%s · %s" % [NOMS_POINTS[kind], a.nom_voiture(o)], "%s\nDemande : %s" % [_ligne_voiture(o), a.demande(o)])
	var c := p.corps()
	var etat := "Capot %s · pont %s · roues avant %s · roues arrière %s" % ["ouvert" if int(o.st.capot) else "fermé", "levé" if a.leve(o) else "bas",
		"déposées" if int(o.st.av) else "posées", "déposées" if int(o.st.ar) else "posées"]
	var commandes := []
	if kind == "capot":
		commandes.append(["Fermer le capot" if int(o.st.capot) else "Ouvrir le capot", func() -> void: _agir(p, func() -> String: return a.basculer_capot(o), rouvrir)])
	if kind == "av" or kind == "ar" or kind == "dessous":
		var pt := a.pont_de(a.voiture_de(o))
		commandes.append([a.mots(o, "Baisser le pont" if pt and pt.hauteur > 0.01 else "Lever le pont"), func() -> void: _agir(p, func() -> String: return a.mots(o, a.basculer_pont(o)), rouvrir)])
	if kind == "av" or kind == "ar":
		commandes.append(["%s les roues %s" % ["Reposer" if int(o.st[kind]) else "Déposer", "avant" if kind == "av" else "arrière"],
			func() -> void: _agir(p, func() -> String: return a.mots(o, a.basculer_roues(o, kind)), rouvrir)])
	if kind == "cabine":
		if a.qui != "" and not o.has("noir") and (a.a_ami(o) or str(o.get("resp", "")) == ""):
			commandes.append(["Je prends cette voiture", func() -> void: _agir(p, func() -> String: return a.prendre_en_charge(o, true), rouvrir)])
		commandes.append(["Valise de diagnostic" if a.outil_ok("valise", o) else "Valise de diagnostic (à acheter)", func() -> void: _agir(p, func() -> String: return a.lire_valise(o), rouvrir)])
		if not (o.get("noir") is Dictionary and str(o.noir.get("ext", "")) == "ami"):
			commandes.append(["Travail automatique", func() -> void: _rafraichir(p, func() -> void: auto(a, o))])
		if Atelier.a_moi(o):
			commandes.append(["Terminer", func() -> void: _agir(p, func() -> String: return a.fin_moi.call(o), func() -> void:
				if a.ordres.has(o):
					rouvrir.call())])
		elif not (o.get("noir") is Dictionary and str(o.noir.get("ext", "")) == "ami"):   # voiture de l'autre joueur : à lui de terminer
			commandes.append(["Rendre la voiture", func() -> void: _rafraichir(p, func() -> void: rendre(a, o))])
	p.carte(c, "État de la voiture", a.mots(o, etat), [], commandes)
	if kind == "cabine":
		if o.get("symp") is Dictionary:
			p.texte(c, "[color=#9aa0a8]Essai sur route : une fois la voiture entièrement remontée, prenez le volant (%s) et roulez : accélérez, freinez franchement, prenez un virage, roulez assez longtemps pour que le moteur chauffe.%s[/color]" % [
				Reglages.nom_touche("voiture"), " Déjà essayée." if int(o.get("essai", 0)) == 1 else ""])
		if o.get("codes") is Array:
			p.texte(c, "[b]Valise :[/b] " + " · ".join(o.codes))
		if not (o.get("clues", []) as Array).is_empty():
			p.texte(c, "[b]Indices relevés :[/b] " + " ".join(o.clues))
	var par_gestes := a.pieces_par_gestes(o)
	for q: Dictionary in pieces_triees(o, kind):
		_carte_piece(a, p, c, o, q, par_gestes.has(q.id), rouvrir)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Les pièces de cet endroit : celles dont l'aide parle en premier, les autres dans l'ordre du catalogue.
static func pieces_triees(o: Dictionary, kind: String) -> Array:
	var l := _pieces_du_point(o, kind)
	return l.filter(func(q: Dictionary) -> bool: return _utile(o, q.id)) + l.filter(func(q: Dictionary) -> bool: return not _utile(o, q.id))


## Pièce demandée, en cause, ou qu'il reste à inspecter.
static func _utile(o: Dictionary, id: String) -> bool:
	if o.done.has(id):
		return false
	return (o.ordre as Array).has(id) or Diagnostic.a_changer(o, id) or Diagnostic.a_controler(o).has(id) or not o.insp.has(id) and not Diagnostic.trouvee(o) and Diagnostic.suspects(o).has(id)


static func _carte_piece(a: Atelier, p: Panneau, c: Container, o: Dictionary, q: Dictionary, par_gestes: bool, rouvrir: Callable) -> void:
	var id: String = q.id
	var mdl := str(o.mdl)
	var tags := []
	if (o.ordre as Array).has(id):
		tags.append("demandé")
	elif not o.done.has(id) and Diagnostic.a_changer(o, id):
		tags.append("en cause" if id == str(o.symp.c) else "abîmée par la panne")
	elif not o.insp.has(id) and not Diagnostic.trouvee(o) and Diagnostic.suspects(o).has(id):
		tags.append("à inspecter")
	elif Diagnostic.a_controler(o).has(id):          # l'aide dit « 1 pièce à inspecter » : la fiche du dessous dit laquelle
		tags.append("à inspecter, la panne a pu l'abîmer")
	var boutons := []
	var info := []
	var acces := a.acces(o, id)
	if o.done.has(id):
		tags.append("remplacé")
	elif par_gestes:
		if Diagnostic.a_changer(o, id):
			info.append("Travail fait par les gestes sur la voiture : " + a.manque(o))
		if not o.insp.has(id) and acces == "":
			boutons.append(["Inspecter", func() -> void: _agir(p, func() -> String: return a.inspecter(o, id), rouvrir)])
	elif o.rem.has(id):
		tags.append("démonté")
		var neuf := a.inventaire.trouver("neuve", id) >= 0
		var dispo := a.inventaire.trouver_a_monter(o, id, a.ordres) >= 0
		boutons.append(["Monter la pièce neuve" if neuf or not dispo else "Monter la pièce d'occasion", func() -> void: _agir(p, func() -> String: return a.mots(o, a.monter(o, id)), rouvrir), dispo])
		boutons.append(["Remettre l'ancienne", func() -> void: _agir(p, func() -> String: return a.remettre_ancienne(o, id), rouvrir)])
		if not dispo:
			info.append("Pièce neuve nécessaire (étagère ou magasin)%s." % (", ou une pièce d'occasion en bon état" if ReglesAtelier.REEMPLOI.has(id) else ""))
	elif acces != "":
		info.append(acces)
	else:
		if not o.insp.has(id):
			boutons.append(["Inspecter", func() -> void: _agir(p, func() -> String: return a.inspecter(o, id), rouvrir)])
		boutons.append(["Démonter", func() -> void: _agir(p, func() -> String: return a.demonter(o, id), rouvrir)])
	if o.insp.has(id) and not o.done.has(id):
		if q.hid and o.get("vu", false):
			info.append(Diagnostic.code_piece(o, id) if float(o.parts[id].u) >= ReglesAtelier.SEUIL else "Mesures normales à la valise.")
		else:
			info.append(a.texte_inspection(o, id))
	var besoins := []
	if not a.peut_faire(id, o):
		besoins.append("niveau %d en %s" % [int(q.niv), ReglesAtelier.nom_competence(str(q.comp)).to_lower()])
	if not a.outil_ok(str(q.outil), o):
		besoins.append(str(ReglesAtelier.outils_catalogue()[q.outil].nom).to_lower())
	if not besoins.is_empty():
		info.append("Requis : %s." % ", ".join(besoins))
	if id == "huile" and mdl != "" and not o.done.has(id):
		info.append("Capacité du moteur : %s l (%s)." % [PiecesAuto._fm(PiecesAuto.huile_l(mdl)), Catalogues.voiture(mdl).get("eng", {}).get("visc", "")])
	var accent := VERT if o.done.has(id) else (ORANGE if Diagnostic.a_changer(o, id) else Color(0, 0, 0, 0))
	p.carte(c, PiecesAuto.nom(mdl, id) + (" · " + ", ".join(tags) if not tags.is_empty() else ""), a.mots(o, "\n".join(info)), [], boutons, accent)


# ═══════════ Rendre la voiture (js/41 rendreUI) ═══════════

static func rendre(a: Atelier, o: Dictionary) -> Panneau:
	var p := Panneau.creer("Rendre la voiture", "%s vient récupérer sa %s (%s)." % [o.client, a.nom_voiture(o), o.plaque], 680.0, 600.0)
	var c := p.corps()
	var raison := a.pret_a_rendre(o)
	if raison != "":
		p.texte(c, "[color=#f0a050]%s[/color]" % raison)
		p.bouton_pied("Retour", func() -> void: _rafraichir(p, func() -> void: point(a, o, "cabine")), true)
		Interface.ouvrir(p)
		return p
	var ev := a.evaluer(o)
	var lignes := []
	for l: Dictionary in ev.lignes:
		lignes.append([str(l.nom) + (" (en plus)" if l.get("extra", false) else ""), _e(l.prix)])
	lignes.append(["Main-d'œuvre (%d min à %s/h)" % [int(ReglesAtelier.rond(float(ev.mainOeuvre) / float(o.taux) * 60.0)), _e(o.taux)], _e(ev.mainOeuvre)])
	lignes.append(["Total", _e(ev.facture)])
	p.carte(c, "Facture client", str(o.nom), lignes)
	var w := []
	if ev.nonResolu:
		w.append("La panne signalée n'est pas réparée : le client ne paiera rien et sera très mécontent.")
	if not (ev.manque as Array).is_empty():
		w.append("Travaux demandés non faits, non facturés, et la note du client baisse : %s." % ", ".join((ev.manque as Array).map(func(id: String) -> String: return PiecesAuto.nom(str(o.mdl), id).to_lower())))
	if not (ev.inut as Array).is_empty():
		w.append("Pièces remplacées pour rien (non facturées) : %s." % ", ".join((ev.inut as Array).map(func(id: String) -> String: return PiecesAuto.nom(str(o.mdl), id).to_lower())))
	if not (ev.chain as Array).is_empty():
		w.append("Dégâts causés par la panne laissés en l'état : le client risque de revenir très vite.")
	if float(ev.retard) > 0.0:
		w.append("Voiture rendue en retard.")
	if not (ev.rendMiss as Array).is_empty():
		w.append("Le client voulait récupérer ses anciennes pièces, il en manque : %s." % ", ".join((ev.rendMiss as Array).map(func(id: String) -> String: return PiecesAuto.nom(str(o.mdl), id).to_lower())))
	if not (ev.remarques as Array).is_empty():
		w.append("Gestes : %s." % ", ".join(ev.remarques))
	if not w.is_empty():
		p.texte(c, "[color=#f0a050]%s[/color]" % "\n".join(w))
	if a.facturation.is_valid():
		a.facturation.call(p, c, o, ev, func() -> void: _rafraichir(p, func() -> void: rendre(a, o)))
	p.bouton_pied("Retour", func() -> void: _rafraichir(p, func() -> void: point(a, o, "cabine")))
	p.bouton_pied("Rendre les clés", func() -> void:
		var job := a.rendre(o)
		_rafraichir(p, func() -> void: voiture_rendue(a, job)), true)
	Interface.ouvrir(p)
	return p


static func _poste(em: Dictionary) -> String:
	var nom := str(em.get("nom", ""))
	var lieu := str(em.get("lieu", ""))
	return nom if lieu == "" or nom.contains(lieu) else nom + " · " + lieu


static func voiture_rendue(a: Atelier, r: Dictionary) -> Panneau:
	if r.is_empty():
		return null
	var fem := "" if str(r.client).begins_with("M. ") else "e"
	var humeur := "est ravi%s !" % fem if int(r.note) >= 4 else ("repart satisfait%s." % fem if int(r.note) == 3 else "n'est pas content%s." % fem)
	var p := Panneau.creer("Voiture rendue", "%s %s %s" % [_etoiles(int(r.note)), r.client, humeur], 640.0, 560.0)
	var c := p.corps()
	if r.has("promotion"):
		p.carte(c, "Promotion !", str(r.promotion), [], [], ORANGE)
	var lignes := []
	for l: Dictionary in r.lignes:
		lignes.append([l.nom, _e(l.prix)])
	lignes.append(["Main-d'œuvre (%d min à %s/h)" % [int(ReglesAtelier.rond(float(r.mainOeuvre) / float(r.taux) * 60.0)), _e(r.taux)], _e(r.mainOeuvre)])
	lignes.append(["Total", _e(r.facture)])
	p.carte(c, "Facture client", "%s · %s" % [r.voiture, r.plaque], lignes)
	var paie := []
	if r.partPct != null:
		paie.append(["Votre part (%d %% de la main-d'œuvre)" % int(r.partPct), _e(r.part)])
	else:
		paie.append(["Versé au compte du garage" if r.get("depot", false) else "Votre paie", _e(r.part)])
	if float(r.pourboire) > 0.0:
		paie.append(["Pourboire", _e(r.pourboire)])
	if float(r.avance) > 0.0:
		paie.append(["Pièces avancées remboursées", _e(r.avance)])
	paie.append(["Réputation", ("+" if float(r.rep) >= 0.0 else "−") + String.num(absf(float(r.rep)), 1).replace(".", ",")])
	var xp := []
	for k: String in r.competences:
		if float(r.competences[k]) > 0.0:
			xp.append("%s +%d" % [ReglesAtelier.nom_competence(k), int(r.competences[k])])
	if not xp.is_empty():
		paie.append(["Expérience", ", ".join(xp)])
	p.carte(c, "Votre paie", "Votre garage : la facture entière va à son compte." if r.get("depot", false) else _poste(a.employeur()), paie, [], VERT)
	if not (r.remarques as Array).is_empty():
		p.texte(c, "[color=#f0a050]Remarques du client : %s[/color]" % ", ".join(r.remarques))
	p.bouton_pied("Continuer", p.fermer, true)
	Interface.ouvrir(p)
	return p


# ═══════════ Étagère : stock du garage (js/41 etagere, js/59) ═══════════

## « Huile moteur × 2, Filtre à huile » : plusieurs voitures peuvent attendre la même pièce.
static func _noms_comptes(ids: Array) -> String:
	var l := []
	for id: String in ids:
		var t := str(Catalogues.piece(id).nom) + (" × %d" % ids.count(id) if ids.count(id) > 1 else "")
		if not l.has(t):
			l.append(t)
	return ", ".join(l)


static func etagere(a: Atelier, zone: String) -> Panneau:
	var rouvrir := func() -> void: etagere(a, zone)
	var s := a.stock
	var p := Panneau.creer("Étagère de pièces", "Réserve (%s) : %d/%d pièces · inventaire %d/%d" % [StockAtelier.nom_lieu(zone), s.total(zone), s.capacite(zone),
		a.inventaire.objets.size(), ReglesAtelier.INV_MAX])
	var o_pieces := p.onglet("Pour vos voitures")
	var b := a.besoins(zone)
	var prendre: Array = b[0]
	var manque: Array = b[1]
	if not prendre.is_empty():
		p.carte(o_pieces, "Pièces des voitures en cours", _noms_comptes(prendre), [],
			[["Prendre les pièces des voitures en cours", func() -> void:
				var n := a.prendre_besoins(zone)
				a.dire_prises(zone, n)
				var reste := a.besoins(zone)
				if a.inventaire.plein() and not (reste[0] as Array).is_empty() and not a.mandataire.is_valid():
					p.fermer()                      # plus de place : l'aide montre l'établi
				elif (reste[0] as Array).is_empty() and (reste[1] as Array).is_empty():
					p.fermer()                      # tout est pris : au travail
				else:
					_rafraichir(p, rouvrir), true, true]], ORANGE)
	if not manque.is_empty():
		p.texte(o_pieces, "[color=#f0a050]À commander (ordinateur du bureau) : %s.[/color]" % _noms_comptes(manque))
	if prendre.is_empty() and manque.is_empty():
		p.texte(o_pieces, "Rien à prendre pour les voitures en cours : vous avez déjà ce qu'il faut, ou aucun travail n'est accepté.")
	var n_neuves := a.inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "neuve" and it.get("src", "") == "etagere").size()
	var n_achats := a.inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "neuve" and it.get("src", "") == "achat").size() if a.employeur().get("net", false) else 0
	if n_neuves + n_achats > 0:
		var boutons := []
		if n_neuves > 0:
			boutons.append(["Rapporter mes pièces neuves (%d)" % n_neuves, func() -> void:
				Interface.notifier("%d pièce(s) rapportée(s) au stock." % a.rapporter_neuves(zone), "info")
				_rafraichir(p, rouvrir)])
		if n_achats > 0:
			boutons.append(["Ranger mes pièces achetées (%d)" % n_achats, func() -> void:
				var r := a.ranger_achats(zone)
				Interface.notifier("%d pièce(s) rangée(s) au stock : %s remboursés par le compte du garage." % [r[0], _e(r[1])], "bien")
				_rafraichir(p, rouvrir)])
		p.carte(o_pieces, "Pièces neuves dans votre inventaire", "Rangez celles qui ne servent plus : elles libèrent une place (%d/%d)." % [a.inventaire.objets.size(), ReglesAtelier.INV_MAX], [], boutons)
	var o_tout := p.onglet("Toutes les pièces")
	for q: Dictionary in Catalogues.pieces():
		var n := s.qte(zone, q.id)
		var en_main := a.inventaire.nombre("neuve", q.id)
		var pe := s.en_commande(zone, q.id)
		var sous := "%s niv. %d · %d min%s%s" % [ReglesAtelier.nom_competence(str(q.comp)), int(q.niv), int(q.mo), " · %d en main" % en_main if en_main else "", " · %d en commande" % pe if pe else ""]
		var id: String = q.id
		p.carte(o_tout, "%s · %d en stock" % [q.nom, n], sous, [], [["Prendre" if n > 0 else "En rupture", func() -> void:
			_agir(p, func() -> String: return a.prendre_etagere(zone, id), rouvrir), n > 0]], VERT if n > 0 else ROUGE)
	if a.tuning_ici.is_valid() and a.tuning_ici.call(zone):
		var o_tune := p.onglet("Personnalisation")
		p.texte(o_tune, "Ces pièces se prennent toutes seules : à l'étape de montage d'une commande, ou en modifiant votre voiture ici.")
		for q: Dictionary in Catalogues.pieces_tuning():
			var n := s.qte(zone, q.id)
			var pe := s.en_commande(zone, q.id)
			if n + pe > 0:
				p.carte(o_tune, "%s · %d en stock" % [q.nom, n], "%d en commande" % pe if pe else "", [], [], VERT if n > 0 else ORANGE)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


# ═══════════ Établi : inventaire, outils, ferraille, magasin, carnet ═══════════

static func etabli(a: Atelier, zone: String) -> Panneau:
	var rouvrir := func() -> void: etabli(a, zone)
	var p := Panneau.creer("Établi", "%s · inventaire %d/%d · %s" % [StockAtelier.nom_lieu(zone), a.inventaire.objets.size(), ReglesAtelier.INV_MAX, _e(Partie.argent)])
	var o_inv := p.onglet("Inventaire")
	if a.inventaire.objets.is_empty():
		p.texte(o_inv, "Inventaire vide. Les pièces déposées sur les voitures et celles prises à l'étagère arrivent ici.")
	var usagees := a.inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "usagee" and not InventaireAtelier.bloquee(it, a.ordres))
	if usagees.size() > 1:                    # js/41 « bac » : toutes d'un coup, sans risquer une pièce neuve
		p.carte(o_inv, "Bac à ferraille", "Pièces neuves et pièces que le client veut récupérer restent dans l'inventaire.", [], [
			["Jeter les %d pièces usagées" % usagees.size(), func() -> void: _agir(p, func() -> void: a.inventaire.jeter_usagees(a.ordres), rouvrir)]])
	for i in a.inventaire.objets.size():
		var it: Dictionary = a.inventaire.objets[i]
		var bloq := InventaireAtelier.bloquee(it, a.ordres)
		var sous := "Pièce neuve " + ("achetée (%s)" % _e(float(it.get("paye", 0))) if it.get("src", "") == "achat" else "prise à l'étagère") if it.k == "neuve" \
			else "Pièce usagée déposée%s (usure %d %%)%s" % [" sur une " + str(it.car) if it.has("car") else "", int(it.get("u", 0)), " · le client veut la récupérer" if bloq else ""]
		var idx := i
		var boutons := [["Jeter", func() -> void:
			if it.k == "neuve":
				_rafraichir(p, func() -> void: _jeter_neuve(a, it, rouvrir))
			else:
				_agir(p, func() -> void: a.inventaire.retirer(idx), rouvrir), not bloq]]
		if it.k == "neuve" and it.get("src", "") == "etagere":
			boutons.push_front(["Ranger à l'étagère", func() -> void: _agir(p, func() -> String:
				if a.stock.ajouter(str(it.get("lieu", zone)), str(it.id)) == 1:
					a.inventaire.retirer(idx)
					return ""
				return "Le stock est plein.", rouvrir)])
		p.carte(o_inv, str(Catalogues.piece(str(it.id)).nom), sous, [], boutons, VERT if it.k == "neuve" else ORANGE)
	_revente(a, p, rouvrir)
	var o_outils := p.onglet("Outils")
	for k: String in ReglesAtelier.outils_catalogue():
		var od: Dictionary = ReglesAtelier.outils_catalogue()[k]
		var a_lui := a.inventaire.a_outil(k)
		var fourni := not a_lui and a.outil_ok(k)
		p.carte(o_outils, str(od.nom), "Dans votre caisse à outils" if a_lui else ("Fourni par l'atelier" if fourni else "À acheter chez %s : %s" % [a.magasin(), _e(float(od.prix))]), [],
			[],
			VERT if a_lui else Color(0, 0, 0, 0))
	p.bouton_pied("Carnet d'atelier", func() -> void: _rafraichir(p, func() -> void: carnet(a)))
	p.bouton_pied("Guide", func() -> void: _rafraichir(p, func() -> void: GuideAtelier.ouvrir(a)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Une pièce neuve jetée est perdue : une seule question avant (choix du portage ; rien pour les pièces usagées).
static func _jeter_neuve(a: Atelier, it: Dictionary, rouvrir: Callable) -> void:
	var p := Panneau.creer("Jeter cette pièce neuve ?", str(Catalogues.piece(str(it.id)).nom), 560.0, 300.0)
	p.texte(p.corps(), "Elle n'a jamais servi. Jetée, elle est perdue, et elle n'est pas remboursée.")
	p.bouton_pied("Jeter", func() -> void: _agir(p, func() -> void: a.inventaire.retirer(a.inventaire.objets.find_custom(func(x: Dictionary) -> bool: return is_same(x, it))), rouvrir))
	p.bouton_pied("Garder", func() -> void: _rafraichir(p, rouvrir), true)
	Interface.ouvrir(p)


## Onglet « Revendre » de l'établi (js/48 etabliHTML) : ferraille, occasion à trois prix, remise en état, annonces en cours.
static func _revente(a: Atelier, p: Panneau, rouvrir: Callable) -> void:
	var o := p.onglet("Revendre")
	var oc := a.occasion
	p.texte(o, "[color=#c8ccd2]Une pièce encore bonne se vend d'occasion à des particuliers (ils passent entre 8 h et 20 h). Les autres partent à la ferraille. Certaines se remettent en état ici pour se revendre plus cher.[/color]")
	var n := 0
	for i in a.inventaire.objets.size():
		var it: Dictionary = a.inventaire.objets[i]
		if it.k != "usagee" and it.k != "neuve":
			continue
		n += 1
		var idx := i
		var bl := InventaireAtelier.bloquee(it, a.ordres)
		var q := Catalogues.piece(str(it.id))
		var etiquette := "à rendre au client" if bl else ("neuve · stock du patron" if OccasionPieces.volee(it) else ("neuve" if it.k == "neuve" else ("remise en état" if it.get("ren", false) else "usure %d %%" % int(it.get("u", 0)))))
		var boutons := []
		var v := OccasionPieces.valeur_occasion(it)
		if not bl and v > 0.0:
			for k: String in OccasionPieces.NIV:
				boutons.append(["%s : %s" % [OccasionPieces.NIV[k].nom, _e(OccasionPieces.rond(v * float(OccasionPieces.NIV[k].k)))], func() -> void:
					_agir(p, func() -> String:
						var r := oc.mettre_en_vente(a, idx, k)
						if r == "":
							Interface.notifier("Annonce publiée. La pièce reste rangée à l'atelier en attendant l'acheteur.", "bien")
						return r, rouvrir), (oc.etat.ann as Array).size() < OccasionPieces.ANN_MAX])
		if not bl and it.k == "usagee" and OccasionPieces.remise_ok(it):
			var rr: Dictionary = OccasionPieces.regle(it).r
			boutons.append(["Remettre en état (%d min, kit %s)" % [int(rr.min), _e(OccasionPieces.cout_kit(it))], func() -> void:
				_agir(p, func() -> String: return oc.remettre_en_etat(a, idx), rouvrir), a.niveau(str(q.comp)) >= int(q.niv) and Partie.argent >= OccasionPieces.cout_kit(it)])
		var c := p.carte_prete(o, "%s · %s" % [q.nom, etiquette], OccasionPieces.texte_valeur(it) + (" " + OccasionPieces.texte_ferraille(it) if it.k == "usagee" else ""), [], [], ORANGE if bl or OccasionPieces.volee(it) else Color(0, 0, 0, 0))
		if not boutons.is_empty():
			var fl := HFlowContainer.new()
			fl.add_theme_constant_override("h_separation", 8)
			fl.add_theme_constant_override("v_separation", 6)
			c.get_child(0).add_child(fl)
			for b: Array in boutons:
				var bt := p._bouton(str(b[0]), b[1])
				bt.disabled = b.size() > 2 and not bool(b[2])
				fl.add_child(bt)
	if n == 0:
		p.texte(o, "Aucune pièce usagée dans votre inventaire. Les pièces que vous déposez sur les voitures y arrivent.")
	var ann: Array = oc.etat.ann
	p.texte(o, "[b]Annonces d'occasion (%d/%d)[/b]" % [ann.size(), OccasionPieces.ANN_MAX])
	for an: Dictionary in ann:
		var age := Partie.jour - int(an.jour)
		p.carte(o, "%s · %s" % [Catalogues.piece(str(an.it.id)).nom, _e(float(an.prix))], "%s · en ligne depuis %s." % [OccasionPieces.NIV[an.niv].nom, ("%d jour(s)" % age) if age > 0 else "aujourd'hui"], [],
			[["Retirer l'annonce", func() -> void: _agir(p, func() -> String: return oc.retirer_annonce(a, str(an.id)), rouvrir)]])
	if int(oc.etat.ventes) > 0:
		p.texte(o, "[color=#c8ccd2]%d pièce(s) vendue(s) d'occasion pour %s%s.[/color]" % [int(oc.etat.ventes), _e(float(oc.etat.gain)), (" · %d remise(s) en état" % int(oc.etat.renov)) if int(oc.etat.renov) > 0 else ""])


# ═══════════ Ordinateur : commandes en ligne (js/59 site) ═══════════

## Ce qui manque aux voitures en cours et n'est pas déjà commandé : le panier s'ouvre avec, pour l'employé comme pour le patron.
static func panier_utile(a: Atelier, zone: String) -> Dictionary:
	var panier := {}
	for id: String in a.besoins(zone)[1]:
		panier[id] = int(panier.get(id, 0)) + 1
	for id: String in panier.keys():
		panier[id] = int(panier[id]) - a.stock.en_commande(zone, id)
		if int(panier[id]) <= 0:
			panier.erase(id)
	return panier


static func ordinateur(a: Atelier, zone: String, panier: Dictionary = {}, mode: String = "next") -> Panneau:
	var payeur := a.payeur(zone)
	var s := a.stock
	var n := 0
	var sous_total := 0.0
	for id: String in panier:
		n += int(panier[id])
		sous_total += StockAtelier.prix_web(id) * int(panier[id])
	var frais := 0.0 if payeur == "emp" else StockAtelier.frais(mode)
	var p := Panneau.creer("Pièces Auto Express · " + StockAtelier.nom_lieu(zone),
		"%s · stock %d/%d%s" % ["Payé par l'employeur (livraison du lendemain)" if payeur == "emp" else ("Payé de votre poche, livré au coffre" if payeur == "perso" else "Payé par le compte du garage"), s.total(zone), s.capacite(zone),
		" (+ %d en commande)" % s.commandes(zone).reduce(func(t: int, c: Dictionary) -> int: return t + (c.items as Dictionary).values().reduce(func(u: int, x: Variant) -> int: return u + int(x), 0), 0) if not s.commandes(zone).is_empty() else ""])
	var o_panier := p.onglet("Panier")
	var lignes := []
	for id: String in panier:
		lignes.append(["%d × %s" % [int(panier[id]), Catalogues.piece(id).nom], "fourni" if payeur == "emp" else _e(StockAtelier.prix_web(id) * int(panier[id]))])
	lignes.append(["Livraison", "offerte" if payeur == "emp" else _e(frais)])
	lignes.append(["Livraison prévue", StockAtelier.texte_echeance(StockAtelier.echeance(mode, a.t_abs()), a.t_abs())])
	var total := ReglesAtelier.r2(sous_total + frais) if payeur != "emp" else 0.0
	# l'employeur livre toujours le lendemain : pas de choix à montrer, donc pas de bouton « Express » toujours grisé
	p.carte(o_panier, "Panier : %d pièce(s)" % n, "", lignes, ([] if payeur == "emp" else [
		["Demain à 9 h", func() -> void: _rafraichir(p, func() -> void: ordinateur(a, zone, panier, "next"))],
		["Express", func() -> void: _rafraichir(p, func() -> void: ordinateur(a, zone, panier, "express")), StockAtelier.express_possible(a.t_abs(), payeur)]]) + [
		["Vider le panier", func() -> void: _rafraichir(p, func() -> void: ordinateur(a, zone, {}, mode)), n > 0],
		["Commander" + ("" if payeur == "emp" else " · " + _e(total)), func() -> void:
			if Partie.attente_hote:
				return
			var r := a.commander(zone, panier, mode)
			if r.ok and r.has("hote"):                    # à deux : l'hôte commande et répond
				_rafraichir(p, func() -> void: ordinateur(a, zone, {}, "next"))
			elif r.ok:
				Interface.notifier("Commande passée : livraison %s." % StockAtelier.texte_echeance(int(r.ord.due), a.t_abs()), "bien")
				_rafraichir(p, func() -> void: ordinateur(a, zone, {}, "next"))
			else:
				Interface.notifier(str(r.why), "attention"), n > 0],
	], ORANGE)
	# le compte d'un garage tout juste acheté est vide : on y met de sa poche ici même, sans chercher où
	var manque := total - a.disponible(zone)
	if payeur == "biz" and n > 0 and manque > 0.0 and a.alimenter.is_valid() and not Partie.invite:
		var apport := ceilf(manque / 100.0) * 100.0
		p.carte(o_panier, "Le compte du garage ne suffit pas", "Il contient %s. Les pièces sont payées par ce compte, pas par votre argent (%s)." % [_e(a.disponible(zone)), _e(Partie.argent)], [], [
			["Apporter %s de mon argent" % _e(apport), func() -> void:
				if a.alimenter.call(zone, apport):
					Interface.notifier("%s versés au compte du garage." % _e(apport), "bien")
				_rafraichir(p, func() -> void: ordinateur(a, zone, panier, mode)), Partie.argent >= apport]], ORANGE)
	# le patron n'est pas obligé d'attendre : le magasin vend les mêmes pièces au comptoir, payées par le compte du garage où il travaille ;
	# proposé seulement si l'aller-retour fait gagner du temps sur la livraison la plus rapide
	if payeur == "biz" and n > 0 and zone == a.zone_travail() and not Partie.invite and panier.keys().all(func(id: String) -> bool: return not Catalogues.piece(id).has("tune")):
		var au_comptoir := 0.0
		for id: String in panier:
			au_comptoir += float(Catalogues.piece(id).prix) * int(panier[id])
		var m := StockAtelier.magasin_proche(zone)
		var express := StockAtelier.express_possible(a.t_abs(), payeur)
		var livree := StockAtelier.echeance("express" if express else "next", a.t_abs()) - a.t_abs()
		if not m.is_empty() and float(m.minutes) + StockAtelier.GAIN_MIN <= livree:
			p.texte(o_panier, "Pressé ? %s les vend au comptoir : %s, payés par le compte du garage. Aller-retour : environ %s, le temps passe pendant ce trajet (%s). Dans ce cas, ne les commandez pas ici." % [
				m.nom, _e(au_comptoir), StockAtelier.duree(float(m.minutes)), "en express, 1 h 30 sans bouger d'ici" if express else "livraison %s sinon" % StockAtelier.texte_echeance(int(a.t_abs() + livree), a.t_abs())])
	for c: Dictionary in s.commandes(zone):
		p.texte(o_panier, "En cours de livraison : %s — %s." % [", ".join((c.items as Dictionary).keys().map(func(id: String) -> String: return "%d × %s" % [int(c.items[id]), str(Catalogues.piece(id).nom).to_lower()])),
			StockAtelier.texte_echeance(int(c.due), a.t_abs())])
	var onglets := [["À réapprovisionner", func(q: Dictionary) -> bool: return s.qte(zone, q.id) + s.en_commande(zone, q.id) <= 0], ["Pièces courantes", func(q: Dictionary) -> bool: return StockAtelier.courante(q.id)],
		["Pièces rares", func(q: Dictionary) -> bool: return not StockAtelier.courante(q.id)], ["Toutes les pièces", func(_q: Dictionary) -> bool: return true]]
	if a.tuning_ici.is_valid() and a.tuning_ici.call(zone):
		onglets.append(["Personnalisation", func(_q: Dictionary) -> bool: return true])
	for onglet: Array in onglets:
		var o := p.onglet(onglet[0])
		for q: Dictionary in (Catalogues.pieces_tuning() if onglet[0] == "Personnalisation" else Catalogues.pieces()).filter(onglet[1]):
			var id: String = q.id
			p.carte(o, str(q.nom), "%d en stock%s%s" % [s.qte(zone, id), " · %d en commande" % s.en_commande(zone, id) if s.en_commande(zone, id) else "", " · panier : %d" % int(panier[id]) if panier.has(id) else ""],
				[["Prix en ligne", "fourni" if payeur == "emp" else _e(StockAtelier.prix_web(id))]], [
				["+1", func() -> void: _au_panier(p, a, zone, panier, mode, id, 1)],
				["+5", func() -> void: _au_panier(p, a, zone, panier, mode, id, 5)],
				["−1", func() -> void: _au_panier(p, a, zone, panier, mode, id, -1), panier.has(id)]])
		if o.get_child_count() == 0:
			p.texte(o, "Rien à afficher ici.")
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## `d` pièces de plus (ou de moins) au panier : le catalogue reste où il en était, onglet, défilement et bouton choisi.
static func _au_panier(p: Panneau, a: Atelier, zone: String, panier: Dictionary, mode: String, id: String, d: int) -> void:
	var pn := panier.duplicate()
	pn[id] = int(pn.get(id, 0)) + d
	if int(pn[id]) <= 0:
		pn.erase(id)
	var i := p.onglet_courant()
	var haut := (p._onglets.get_tab_control(i) as ScrollContainer).scroll_vertical
	var rang := p._onglets.get_tab_control(i).find_children("*", "Button", true, false).find(p.get_viewport().gui_get_focus_owner())
	p.fermer()
	var q := ordinateur(a, zone, pn, mode)
	q.choisir_onglet(i)
	await q.get_tree().process_frame
	await q.get_tree().process_frame
	if not is_instance_valid(q) or not q.is_inside_tree() or q.is_queued_for_deletion():
		return
	var s := q._onglets.get_tab_control(i) as ScrollContainer
	if rang >= 0:
		q.terminer_boutons(s, rang + 1)      # les cartes se bâtissent au fil des images
	var l := s.find_children("*", "Button", true, false)
	if rang >= 0 and rang < l.size():
		var b := l[rang] as Button
		(b if not b.disabled else l[rang - 1] as Button).grab_focus()
	s.scroll_vertical = haut


# ═══════════ Carnet d'atelier (js/41 carnet) ═══════════

static func carnet(a: Atelier) -> Panneau:
	var p := Panneau.creer("Carnet d'atelier", "%d voiture(s) rendue(s)%s · réputation %s / 100 · gains %s" % [int(a.stats.rendues),
		" · note moyenne %s / 5" % String.num(float(a.stats.note) / float(a.stats.rendues), 1).replace(".", ",") if int(a.stats.rendues) > 0 else "",
		String.num(a.reputation, 1).replace(".", ","), _e(float(a.stats.gain))])
	var o_ordres := p.onglet("Ordres en cours")
	var deposees := a.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") == "depot").size()
	if deposees > 0:
		p.carte(o_ordres, "%d voiture%s déposée%s à votre garage" % [deposees, "s" if deposees > 1 else "", "s" if deposees > 1 else ""], "Clés au comptoir : à réparer quand vous voulez.", [], [], VERT)
	if a.ordres.is_empty():
		p.texte(o_ordres, "Aucun client pour le moment. Les voitures arrivent de 8 h à 19 h.")
	for o: Dictionary in a.ordres:
		if o.has("staff"):
			continue
		if o.has("depot"):
			p.carte(o_ordres, "%s · %s%s" % [a.nom_voiture(o), a.demande(o), "" if o.etat == "depot" else " (%s)" % _progres(a, o)], "%s\nDéposée à votre garage : %s, %s." % [_ligne_voiture(o), StockAtelier.nom_lieu(str(o.zone)),
				"clé au comptoir jusqu'au jour %d" % (int(o.depot.jour) + Depots.JOURS) if o.etat == "depot" else "vous avez la clé, sans délai"], [], [], ORANGE)
			continue
		var retard := a.t_ouvert() > float(o.promis)
		p.carte(o_ordres, "%s · %s (%s)" % [a.nom_voiture(o), a.demande(o), _progres(a, o)], _ligne_voiture(o) + ("\nEn retard sur la promesse faite au client." if retard else "\nPremière fois : prenez votre temps." if o.has("premiere") else "\nPromis dans environ %d min de travail." % int(maxf(0.0, float(o.promis) - a.t_ouvert()))),
			[], [], ROUGE if retard else Color(0, 0, 0, 0))
	var o_xp := p.onglet("Expérience")
	for k: String in ReglesAtelier.competences():
		var n := a.niveau(k)
		var x := float(a.xp.get(k, 0.0))
		var suivant := 50.0 * n * n
		p.carte(o_xp, "%s · niveau %d" % [ReglesAtelier.nom_competence(k), n], "%d points%s · travail automatique %s" % [int(x), " · niveau %d à %d points" % [n + 1, int(suivant)] if n < 10 else "",
			"débloqué" if n >= Atelier.NIVEAU_AUTO else "au niveau %d" % Atelier.NIVEAU_AUTO])
	var o_hist := p.onglet("Historique")
	for f: Callable in a.textes_carnet:
		var t := str(f.call())
		if t != "":
			p.texte(o_hist, t)
	if a.hist.is_empty():
		p.texte(o_hist, "Aucune voiture rendue pour l'instant.")
	for h: Dictionary in a.hist:
		p.carte(o_hist, "Jour %d · %s" % [int(h.jour), h.voiture], "%s · %s" % [h.client, _etoiles(int(h.note))], [["Facture", _e(float(h.facture))], ["Votre paie", _e(float(h.pay))]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


# ═══════════ Travail automatique (js/55 open) ═══════════

static func auto(a: Atelier, o: Dictionary) -> Panneau:
	var p := Panneau.creer("Travail automatique", "%s · %s" % [a.nom_voiture(o), a.demande(o)], 680.0, 520.0)
	var c := p.corps()
	p.texte(c, "Le mécanicien fait tout seul le travail de cette voiture : pièces prises au stock (commandées s'il en manque), gestes, " +
		"puis il peut rendre la voiture. Une compétence au [b]niveau %d[/b] débloque le travail automatique de ses travaux. " % Atelier.NIVEAU_AUTO +
		"Vous gagnez [b]deux fois moins d'expérience[/b] qu'en le faisant vous-même.")
	var manque := a.auto_manque(o)
	if not manque.is_empty():
		p.texte(c, "[color=#f0a050]Pas encore débloqué pour cette voiture : il faut le niveau %d en %s.[/color]" % [Atelier.NIVEAU_AUTO,
			", ".join(manque.map(func(k: String) -> String: return "%s (vous : %d)" % [ReglesAtelier.nom_competence(k).to_lower(), a.niveau(k)]))])
	for b: Button in [p.bouton_pied("Faire ce travail", func() -> void: _lancer_auto(p, a, o, false), manque.is_empty()),
			p.bouton_pied("Faire et rendre la voiture", func() -> void: _lancer_auto(p, a, o, true), manque.is_empty())]:
		b.disabled = not manque.is_empty()
	p.bouton_pied("Toutes les voitures, en continu", func() -> void: _lancer_continu(p, a))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _lancer_auto(p: Panneau, a: Atelier, o: Dictionary, rendre: bool) -> void:
	p.fermer()
	var r := TravailContinu.de(a.jeu).voiture(o, rendre)
	Interface.notifier(r if r != "" else "Le mécanicien s'y met. Regardez-le faire, ou %s pour arrêter." % Reglages.nom_touche("travail_auto"), "attention" if r != "" else "bien")


static func _lancer_continu(p: Panneau, a: Atelier) -> void:
	p.fermer()
	var r := TravailContinu.de(a.jeu).continu()
	if r != "":
		Interface.notifier(r, "attention")


## Sans voiture devant soi : toutes les voitures du garage, l'une après l'autre, puis les clients qui arrivent (js/55, mode continu).
## Les voitures dont un travail n'est pas débloqué, ou dont une pièce manque (commandée), restent au joueur.
static func auto_garage(a: Atelier) -> Panneau:
	var z := a.zone_travail()
	var au_travail := a.ordres_de(z).filter(func(o: Dictionary) -> bool: return (o.get("etat", "") == "travail" or o.get("etat", "") == "accueil") and not a.a_ami(o))
	var p := Panneau.creer("Travail automatique", "%d voiture(s) au garage" % au_travail.size(), 680.0, 520.0)
	var c := p.corps()
	p.texte(c, "Le mécanicien va d'une voiture à l'autre : pièces prises au stock (commandées s'il en manque), gestes sous vos yeux, voiture rendue, pièces usagées à la ferraille. " +
		"Puis il attend le client suivant, jusqu'à ce que vous l'arrêtiez avec %s. " % Reglages.nom_touche("travail_auto") +
		"Les voitures dont un travail n'est pas encore débloqué (niveau %d de la compétence) vous sont laissées. Expérience divisée par deux." % Atelier.NIVEAU_AUTO)
	var r := TravailContinu.de(a.jeu).empeche()
	if r != "":
		p.texte(c, "[color=#f0a050]%s[/color]" % r)
	for o: Dictionary in au_travail:
		var manque := a.auto_manque(o)
		p.carte(c, "%s · %s" % [a.nom_voiture(o), a.demande(o)], "Débloqué" if manque.is_empty() else "Laissée pour vous : niveau %d en %s" % [Atelier.NIVEAU_AUTO,
			", ".join(manque.map(func(k: String) -> String: return ReglesAtelier.nom_competence(k).to_lower()))], [], [], VERT if manque.is_empty() else Color(0, 0, 0, 0))
	p.bouton_pied("Mode automatique continu", func() -> void: _lancer_continu(p, a), r == "")
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


# ═══════════ Fiche de travail (à droite de l'écran, js/41 hudJobs) ═══════════

static func fiche(a: Atelier) -> String:
	var t := _fiche_ordres(a)
	if Reglages.fiche_repliee and a.jeu.mode == "pieton":
		t = replier(t)
	elif fiche_debutant(a) and not a.fiche_entiere and a.jeu.mode == "pieton":
		t = _courte(a, t)
	for f: Callable in a.textes_fiche:
		var x := str(f.call())
		if x != "":
			t = (t + "\n\n" if t != "" else "") + x
	return t


## Premières voitures : douze étapes d'un coup, c'est trop à lire. Le titre, l'étape en cours et la suivante ; une touche montre tout.
static func fiche_debutant(a: Atelier) -> bool:
	return not Reglages.fiche_repliee and not Partie.invite and int(a.stats.rendues) < EtapeSuivante.PREMIERS


static func _courte(a: Atelier, t: String) -> String:
	var lignes := Array(t.split("\n"))
	var i := lignes.find_custom(func(l: String) -> bool: return "▶" in l)
	if i < 0:
		return t
	var l := [lignes[0]] + lignes.slice(1, i).filter(func(x: String) -> bool: return not "✓" in x)
	var o := _ordre_proche(a)
	var etapes: bool = int(a.stats.rendues) > 0 or not PremierClient.phase(a, o) in ["commander", "prendre", "monter", "rendre", "ramener"]      # sinon l'objectif, juste dessous, le dit déjà
	if etapes:
		l.append(lignes[i])
		l.append_array(lignes.slice(i + 1).filter(func(x: String) -> bool: return "○" in x).slice(0, 1))
	l.append_array(lignes.slice(i + 1).filter(func(x: String) -> bool: return not "○" in x and not "✓" in x))      # pont en mouvement, bac en main…
	if etapes:
		l.append("[color=#9aa0a8]%s : toutes les étapes[/color]" % (Reglages.nom_touche("fiche") if not Reglages.manette_active else "%s, « Réglages »" % Reglages.nom_touche("guide")))
	return "\n".join(l)


## Fiche repliée (js/61 htmlEtapes, « replie ») : le titre, où l'on en est, la prochaine étape. Un texte sans étapes reste entier.
static func replier(t: String) -> String:
	var lignes := Array(t.split("\n"))
	var suite := lignes.filter(func(l: String) -> bool: return "▶" in l)
	if suite.is_empty():
		return t
	var faites := lignes.filter(func(l: String) -> bool: return "✓" in l).size()
	var reste := lignes.filter(func(l: String) -> bool: return "○" in l).size()
	return "%s (%d/%d)\n%s" % [lignes[0], faites, faites + reste + 1, suite[0]]


static func _fiche_ordres(a: Atelier) -> String:
	var lignes: Array[String] = []
	var proche := _ordre_proche(a)
	if not proche.is_empty() and proche.get("etat", "") == "travail":
		if not Diagnostic.trouvee(proche):
			lignes.append_array(FichePanne.recherche(a, proche))
			return "\n".join(lignes)
		var panne: bool = proche.get("symp") is Dictionary
		lignes.append("[b]%s · %s%s[/b]" % [("Réparation, en cause : " + FichePanne._nom(proche, str(proche.symp.c)).to_lower()) if panne else proche.nom, a.nom_voiture(proche), a.etiquette(proche)])
		var etapes: Array = FichePanne.etapes_pieces_neuves(a, proche) if panne and not Atelier.a_moi(proche) else []
		for g: GestesTravail in a.familles_de(proche):
			etapes.append_array(g.etapes())
		for id: String in Diagnostic.a_remplacer(proche):
			if not a.pieces_par_gestes(proche).has(id):
				for et: Array in FichePanne.etapes_piece(a, proche, id):
					if not etapes.any(func(x: Array) -> bool: return x[0] == et[0]):
						etapes.append(et)
		# révision : les filtres finissent par « Refermer le capot » alors que l'huile reste à verser ; on ne le ferme qu'à la fin
		var capot := etapes.filter(func(x: Array) -> bool: return x[0] == "Refermer le capot")
		if not capot.is_empty():
			etapes = etapes.filter(func(x: Array) -> bool: return x[0] != "Refermer le capot")
			if not etapes.any(func(x: Array) -> bool: return x[0] == "Refermer le bouchon et le capot"):
				etapes.append(capot[0])
		if panne:
			etapes.append(["Tout remonter et refermer (roues, pont, capot)", a.blocage(proche).is_empty() and Diagnostic.a_remplacer(proche).all(func(id: String) -> bool: return proche.done.has(id))])
		etapes.append(["Terminer (habitacle)" if Atelier.a_moi(proche) else "Rendre la voiture (panneau de la voiture : liquide)" if proche.has("noir") else "Rendre la voiture (cour, comptoir)", false])
		var h := heure_promise(a, proche)
		if h != "":
			lignes.append(h)
		if not a.ouvert() and Immobilier.fait_nuit() and not Atelier.a_moi(proche) and not proche.has("noir"):
			lignes.append("[color=#8fb8ff]Garage fermé : finissez ce soir, ou dormez et finissez demain. La nuit ne met pas en retard.[/color]")
		var courante := true
		for et: Array in etapes:
			et[0] = a.mots(proche, et[0])
			if et[1] and (courante or not str(et[0]).begins_with("Refermer")):      # un capot pas encore ouvert n'est pas « refermé »
				lignes.append("[color=#7fe08a]✓[/color] [color=#9aa0a8]%s[/color]" % et[0])
			elif courante:
				if a.jeu.mode == "volant":              # au volant : la route et le compteur d'abord, seulement ce qu'il faut faire
					return "\n".join([lignes[0], "[color=#fbb83f]▶ %s[/color]" % et[0]])
				lignes.append("[color=#fbb83f]▶ %s[/color]" % et[0])
				courante = false
			else:
				lignes.append("[color=#c8ccd2]○ %s[/color]" % et[0])
		var pt := a.pont_de(a.voiture_de(proche))
		if pt and pt.en_mouvement():
			lignes.append(a.mots(proche, "[i]Pont en mouvement…[/i]"))
		var gv: GestesTravail = a.gestes_de(proche)
		if gv is GestesVidange and (gv as GestesVidange).e.bac == "main":
			lignes.append("[color=#8fb8ff]En main : bac de vidange[/color]")
		if panne and not (Diagnostic.symptome_de(proche).get("ch", []) as Array).all(func(id: String) -> bool: return proche.insp.has(id) or proche.parts.get(id, {"na": 1}).has("na")):
			lignes.append("[color=#8fb8ff]Contrôlez aussi les pièces voisines : la panne a pu en abîmer d'autres.[/color]")
		return "\n".join(lignes)
	var actifs := a.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") != "depart" and not o.has("staff") and not a.depot_loin(o))
	if actifs.is_empty() and a.file.is_empty():
		return ""
	# deux lieux de travail : les voitures du garage où l'on est, puis combien il y en a ailleurs
	var ici := a.garage_ici()
	var lieu := ici if ici != "" and actifs.any(func(o: Dictionary) -> bool: return str(o.zone) == ici) else a.zone_travail()
	var ailleurs := {}
	for o: Dictionary in actifs:
		if str(o.zone) != lieu:
			ailleurs[str(o.zone)] = int(ailleurs.get(str(o.zone), 0)) + 1
	actifs = actifs.filter(func(o: Dictionary) -> bool: return str(o.zone) == lieu)
	var attendent := a.file.filter(func(w: Dictionary) -> bool: return str(w.get("zone", lieu)) == lieu).size()
	lignes.append("[b]%s[/b]" % (a.garages.get(lieu, a.garages["garage1"]) as GarageAtelier).nom)
	for o: Dictionary in actifs.slice(0, 3):
		match str(o.etat):
			"arrivee":
				lignes.append("[color=#fbb83f]●[/color] %s arrive : %s" % [o.client, a.demande_dite(o)])
			"accueil":
				lignes.append("[color=#fbb83f]●[/color] %s attend au comptoir : %s" % [o.client, a.demande_dite(o)])
			"depot":
				lignes.append("[color=#fbb83f]●[/color] %s, déposée : clé au comptoir." % a.nom_voiture(o))
			_:
				lignes.append("○ %s%s : %s (%s)" % [a.nom_voiture(o), a.etiquette(o), o.nom if o.type == "travaux" else "diagnostic", _progres(a, o)])
	if attendent > 0:
		lignes.append("%d client(s) en attente à l'accueil." % attendent if a.ouvert() else "Garage fermé : %d client(s) reviendront à 8 h." % attendent)
	for z: String in ailleurs:
		lignes.append("[color=#c8ccd2]%d voiture%s %s.[/color]" % [int(ailleurs[z]), "s" if int(ailleurs[z]) > 1 else "", StockAtelier.au(StockAtelier.nom_lieu(z))])
	return "\n".join(lignes)


## « À rendre avant 14 h 05 », en orange la dernière demi-heure ; la première fois d'un travail : « prenez votre temps » ; "" si rien ne presse.
static func heure_promise(a: Atelier, o: Dictionary) -> String:
	if o.has("premiere"):
		return "[color=#7fe08a]Première fois : prenez votre temps[/color]"
	var reste := float(o.get("promis", 1e9)) - a.t_ouvert()
	if Atelier.a_moi(o) or reste > 660.0:
		return ""
	if reste <= 0.0:
		return "[color=#fbb83f]En retard : la rendre dès que possible[/color]"
	var due := int(o.promis)
	var m := ReglesAtelier.OUVERTURE + due % 660
	var jours := due / 660 - Partie.jour
	return "[color=%s]À rendre avant %s%d h %02d[/color]" % ["#fbb83f" if reste < 30.0 else "#c8ccd2", "" if jours <= 0 else "demain ", m / 60, m % 60]


## Ordre dont la voiture est près du joueur (à pied, à moins de 6 m), sinon le seul ordre au travail.
static func _ordre_proche(a: Atelier) -> Dictionary:
	var pos := a.jeu.pieton.global_position if a.jeu.mode == "pieton" else a.jeu.voiture_conduite.global_position if a.jeu.voiture_conduite else Vector3.ZERO
	var meilleur := {}
	var dmin := 6.0
	var au_travail := []
	for o: Dictionary in a.ordres:
		if o.get("etat", "") != "travail" or a.depot_loin(o):
			continue
		au_travail.append(o)
		var v := a.voiture_de(o)
		if v and v.global_position.distance_to(pos) < dmin:
			dmin = v.global_position.distance_to(pos)
			meilleur = o
	if meilleur.is_empty() and au_travail.size() == 1:
		return au_travail[0]
	return meilleur
