class_name PanneauxEmployes
extends RefCounted
## Panneaux du bureau d'un garage à soi (portage de l'interface de js/60) : menu de l'ordinateur, recrutement (annonces),
## CV reçus (filtres, fiche, convocation), entretiens (dialogue en huit échanges), équipe (humeur, augmentation, formation,
## licenciement).

const ORANGE := Color(0.98, 0.72, 0.25)
const VERT := Color(0.4, 0.85, 0.45)
const BLEU := Color(0.45, 0.65, 0.95)

static var filtre := {"poste": "tous", "tri": "recent", "garde": false}


static func _e(v: float) -> String:
	return Partie.euros(v)


static func _barre(v: float, m := 10.0) -> String:
	var n := int(round(clampf(v / m, 0.0, 1.0) * 10.0))
	return "■".repeat(n) + "□".repeat(10 - n)


static func _eq(car: Carriere) -> Employes:
	return car.employes


static func _rouvrir(p: Panneau, f: Callable) -> void:
	p.set_meta("rouvre", true)
	p.fermer()
	f.call()


## Menu de l'ordinateur du bureau (js/60 menu).
static func bureau(car: Carriere, zone: String) -> Panneau:
	var eq := _eq(car)
	var g := eq.G(zone)
	var a := car.jeu.atelier
	var nc := (g.cv as Array).filter(func(c: Dictionary) -> bool: return c.statut == "nouveau").size()
	var ncv := (g.cv as Array).filter(func(c: Dictionary) -> bool: return c.statut != "rejete" and c.statut != "embauche").size()
	var arr := (g.rdv as Array).filter(func(r: Dictionary) -> bool: return r.etat == "arrive").size()
	var p := Panneau.creer("Ordinateur du bureau · " + StockAtelier.nom_lieu(zone), "Équipe : %d · annonces : %d · CV : %d%s · compte du garage : %s" % [
		eq.staff(zone).size(), (g.ann as Array).size(), ncv, (" (%d nouveau%s)" % [nc, "x" if nc > 1 else ""]) if nc > 0 else "", _e(float(car.societe(zone).compte))])
	var o := p.onglet("Bureau")
	if arr > 0:
		var r: Dictionary = (g.rdv as Array).filter(func(x: Dictionary) -> bool: return x.etat == "arrive")[0]
		var c := eq.cv_par_id(zone, str(r.cv))
		p.carte(o, "%s vous attend pour son entretien." % c.get("nom", "Un candidat"), ReglesEmployes.accord(c, "Il/elle est assis(e) au bureau (%s).") % ReglesEmployes.poste(str(c.get("poste", ""))).get("nom", ""), [], [["Commencer l'entretien", func() -> void:
			var iv := Entretien.ouvrir(eq, zone, r)
			if iv:
				_rouvrir(p, func() -> void: entretien(car, iv))]], VERT)
	if car.patron.conseil_au_bureau(zone):
		PanneauxPatron._carte_boutons(p, o, "Vous pouvez monter vos prix", "Des clients repartent faute de place, et vos notes sont bonnes. Montez un peu : chaque voiture rapporte plus. Si les notes baissent, revenez en arrière.", [],
			[["Changer mes prix", func() -> void: _rouvrir(p, func() -> void: PanneauxPatron.ouvrir(car, zone, 2))]], VERT)
	PanneauxPatron._carte_boutons(p, o, "Que voulez-vous faire ?", (("" if not eq.staff(zone).is_empty() else "Un salarié prend ses propres clients : la facture va au compte du garage, son salaire (+45 % de charges) en sort chaque semaine. ") + ("Un pont vous reste réservé." if eq.pont_reserve(zone) else "")).strip_edges(), [],
		[["Recruter (annonces)", func() -> void: _rouvrir(p, func() -> void: recruter(car, zone))],
		["CV reçus" + (" (%d)" % ncv if ncv > 0 else ""), func() -> void: _rouvrir(p, func() -> void: cvs(car, zone))],
		["Entretiens" + (" (%d)" % (g.rdv as Array).size() if not (g.rdv as Array).is_empty() else ""), func() -> void: _rouvrir(p, func() -> void: entretiens(car, zone))],
		["Équipe" + (" (%d)" % eq.staff(zone).size() if not eq.staff(zone).is_empty() else ""), func() -> void: _rouvrir(p, func() -> void: equipe(car, zone))],
		["Suivi de gestion", func() -> void:
			PanneauxGestion.vue.f.erase("q")        # la recherche d'une autre visite ne cache rien
			_rouvrir(p, func() -> void: PanneauxGestion.ouvrir(car, zone))],
		["Mon garage (réglages)", func() -> void: _rouvrir(p, func() -> void: PanneauxPatron.ouvrir(car, zone))],
		["Compte du garage", func() -> void: _rouvrir(p, func() -> void: PanneauxCarriere.compte_garage(car, zone))],
		["Commander des pièces", func() -> void: _rouvrir(p, func() -> void: PanneauxAtelier.ordinateur(a, zone, PanneauxAtelier.panier_utile(a, zone))), a.payeur(zone) != ""]], ORANGE)
	var expr := car.patron.express(zone)
	PanneauxPatron._carte_boutons(p, o, "Pièce manquante en travail automatique", "Express : %s, 1 h 30, avant %d h. Sinon : %s, demain à 9 h." % [
		_e(StockAtelier.frais("express")), StockAtelier.EXPRESS_MAX / 60, _e(StockAtelier.frais("next"))], [],
		[["Commande express : %s" % ("oui" if expr else "non"), func() -> void:
			car.patron.basculer_express(zone)
			_rouvrir(p, func() -> void: bureau(car, zone))]])
	if a.payeur(zone) == "":
		p.texte(o, "[color=#c8ccd2]Vous ne travaillez pas ici en ce moment : les pièces de l'équipe se commandent dans « Mon garage » (onglet Stock, réapprovisionnement automatique) ou par le chef d'atelier.[/color]")
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Recruter (js/60 annoncePanel).
static func recruter(car: Carriere, zone: String, po := "mecanicien", sal := 0.0) -> Panneau:
	var eq := _eq(car)
	var g := eq.G(zone)
	var P := ReglesEmployes.poste(po)
	if sal <= 0.0:
		sal = float(P.sal)
	var p := Panneau.creer("Recruter · " + StockAtelier.nom_lieu(zone), "Une annonce coûte %s (compte du garage) et reste en ligne 21 jours." % _e(ReglesEmployes.FRAIS_ANN))
	var o := p.onglet("Annonce")
	var postes := []
	for k: String in ReglesEmployes.POSTES:
		postes.append([("● " if k == po else "") + str(ReglesEmployes.POSTES[k].nom), func() -> void: _rouvrir(p, func() -> void: recruter(car, zone, k))])
	PanneauxPatron._carte_boutons(p, o, "Poste", "Plus le salaire est élevé, plus les CV sont nombreux et bons. Salaire de référence : %s." % _e(float(P.sal)), [], postes)
	var ponts := eq.manque_de_ponts(zone, po)
	if ponts != "":
		p.carte(o, "Pas assez de ponts pour un salarié de plus", ponts, [], [], ORANGE)
	var reg := func(dx: float) -> void: _rouvrir(p, func() -> void: recruter(car, zone, po, maxf(600.0, sal + dx)))
	var rep := car.jeu.atelier.reputation
	PanneauxPatron._carte_boutons(p, o, "%s · salaire proposé : %s brut/mois" % [P.nom, _e(sal)], "", [["CV attendus par jour", "≈ %s" % str(snappedf(ReglesEmployes.lambda_cv(sal, po, rep, zone), 0.1)).replace(".", ",")]],
		[["− 300", reg.bind(-300.0)], ["− 100", reg.bind(-100.0)], ["+ 100", reg.bind(100.0)], ["+ 300", reg.bind(300.0)],
		["Publier l'annonce", func() -> void:
			var r := eq.publier(zone, po, sal)
			Interface.notifier("Annonce publiée : %s à %s. Les premiers CV arrivent demain matin." % [P.nom, _e(sal)] if r.ok else str(r.why), "bien" if r.ok else "attention")
			_rouvrir(p, func() -> void: recruter(car, zone, po, sal))]], ORANGE)
	if (g.ann as Array).is_empty():
		p.texte(o, "[color=#c8ccd2]Aucune annonce en ligne.[/color]")
	for an: Dictionary in g.ann:
		p.carte(o, "%s · %s" % [ReglesEmployes.poste(str(an.poste)).nom, _e(float(an.salaire))], "En ligne jusqu'au jour %d." % int(an.fin), [], [["Retirer", func() -> void:
			eq.retirer_annonce(zone, str(an.id))
			_rouvrir(p, func() -> void: recruter(car, zone, po, sal))]])
	p.bouton_pied("Retour au menu", func() -> void: _rouvrir(p, func() -> void: bureau(car, zone)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _competences(sk: Dictionary, n: int) -> Array:
	var cles: Array = sk.keys().filter(func(k: String) -> bool: return float(sk[k]) > 0.0)
	cles = Entretien.tri_stable(cles, func(k: String) -> float: return -float(sk[k]))
	var l := []
	for k: String in cles.slice(0, n):
		l.append([str(ReglesEmployes.CNOM.get(k, k)), "%s  %d" % [_barre(float(sk[k])), int(floor(float(sk[k])))]])
	return l


## CV reçus (js/60 cvPanel), liste filtrée et triée.
static func cvs(car: Carriere, zone: String) -> Panneau:
	var eq := _eq(car)
	var g := eq.G(zone)
	var l: Array = (g.cv as Array).filter(func(c: Dictionary) -> bool: return c.statut != "rejete" and c.statut != "embauche")
	var total := l.size()
	if filtre.poste != "tous":
		l = l.filter(func(c: Dictionary) -> bool: return c.poste == filtre.poste)
	if filtre.garde:
		l = l.filter(func(c: Dictionary) -> bool: return c.statut == "garde")
	var sc := func(c: Dictionary) -> float:
		var m := 0.0
		for k: String in c.decl:
			m = maxf(m, float(c.decl[k]))
		return m
	match str(filtre.tri):
		"comp":
			l = Entretien.tri_stable(l, func(c: Dictionary) -> float: return -float(sc.call(c)))
		"sal":
			l = Entretien.tri_stable(l, func(c: Dictionary) -> float: return float(c.pret))
		"age":
			l = Entretien.tri_stable(l, func(c: Dictionary) -> float: return float(c.age))
		_:
			l = Entretien.tri_stable(l, func(c: Dictionary) -> float: return -float(c.jour))
	var p := Panneau.creer("CV reçus · " + StockAtelier.nom_lieu(zone), "%d CV · les compétences affichées sont celles que les candidats déclarent : à vérifier en entretien." % total)
	var o := p.onglet("CV")
	var ref := func() -> void: _rouvrir(p, func() -> void: cvs(car, zone))
	var fp := [["Tous les postes" if filtre.poste != "tous" else "● Tous les postes", func() -> void:
		filtre.poste = "tous"
		ref.call()]]
	for k: String in ReglesEmployes.POSTES:
		fp.append([("● " if filtre.poste == k else "") + str(ReglesEmployes.POSTES[k].nom), func() -> void:
			filtre.poste = k
			ref.call()])
	var tri := []
	for t: Array in [["recent", "Récents"], ["comp", "Meilleur niveau"], ["sal", "Salaire"], ["age", "Âge"]]:
		tri.append([("● " if filtre.tri == t[0] else "") + str(t[1]), func() -> void:
			filtre.tri = t[0]
			ref.call()])
	tri.append(["★ Gardés seulement" if filtre.garde else "★ Gardés", func() -> void:
		filtre.garde = not filtre.garde
		ref.call()])
	PanneauxPatron._carte_boutons(p, o, "Filtres", "", [], fp + tri)
	if l.is_empty():
		p.texte(o, "[color=#c8ccd2]Aucun CV ne correspond. Publiez une annonce : les CV arrivent chaque matin.[/color]")
	for c: Dictionary in l:
		var etiquette: String = {"garde": " · ★ mis de côté", "convoque": " · convoqué(e)", "nouveau": " · nouveau"}.get(str(c.statut), "")
		etiquette = ReglesEmployes.accord(c, etiquette)
		var qual: Array = c.qual
		var fiche := p.carte_prete(o, "%s · %d ans · %s%s" % [c.nom, int(c.age), ReglesEmployes.poste(str(c.poste)).nom, etiquette],
			"Salaire demandé : %s par mois (brut)%s" % [_e(float(c.pret)), (" · " + ", ".join(qual.slice(0, 2))) if not qual.is_empty() else ""],
			_competences(c.decl, 3),
			[["Ouvrir le CV", func() -> void: _rouvrir(p, func() -> void: fiche_cv(car, zone, str(c.id)))],
			["Retirer ★" if c.statut == "garde" else "★ De côté", func() -> void:
				c.statut = "lu" if c.statut == "garde" else "garde"
				ref.call()],
			["Rejeter", func() -> void:
				c.statut = "rejete"
				ref.call()]], VERT if c.statut == "garde" else Color(0, 0, 0, 0))
		Portrait.sur_carte(fiche, c.ap, eq.photos)
	p.bouton_pied("Retour au menu", func() -> void: _rouvrir(p, func() -> void: bureau(car, zone)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Fiche d'un CV : formation, expériences, notes d'entretien, convocation.
static func fiche_cv(car: Carriere, zone: String, id: String) -> Panneau:
	var eq := _eq(car)
	var c := eq.cv_par_id(zone, id)
	if c.is_empty():
		return cvs(car, zone)
	if c.statut == "nouveau":
		c.statut = "lu"
	var p := Panneau.creer("CV · " + str(c.nom), "%d ans · %s · demande %s par mois (brut)" % [int(c.age), ReglesEmployes.poste(str(c.poste)).nom, _e(float(c.pret))])
	var o := p.onglet("CV")
	Portrait.sur_carte(p.carte_prete(o, "Compétences déclarées", "", _competences(c.decl, 9), [], BLEU), c.ap, eq.photos)
	var exp: Array = c.exp
	var lignes := []
	for x: Dictionary in exp:
		lignes.append([str(x.lieu), "%s, %d an%s" % [x.poste, int(x.ans), "s" if int(x.ans) > 1 else ""]])
	var formation := "; ".join((c.dipl as Array).map(func(d: Dictionary) -> String: return str(d.nom)))
	p.carte(o, "Parcours", "Formation : %s%s" % [formation, "\nInterruption de 14 mois dans le parcours, non expliquée." if c.trou else ""], lignes if not lignes.is_empty() else [["Expérience", "aucune (premier emploi)"]])
	var info := []
	if not (c.qual as Array).is_empty():
		info.append("Qualités : " + ", ".join(c.qual))
	if not (c.def as Array).is_empty():
		info.append("À savoir : " + ReglesEmployes.accord(c, ", ".join(c.def)))
	if not (c.notes as Array).is_empty():
		info.append("Vos notes d'entretien :\n" + "\n".join(c.notes))
	if not info.is_empty():
		p.carte(o, "Remarques", "\n".join(info))
	var ref := func() -> void: _rouvrir(p, func() -> void: fiche_cv(car, zone, id))
	var ponts := eq.manque_de_ponts(zone, str(c.poste)) if c.statut != "embauche" else ""
	if ponts != "":
		p.carte(o, "Pas assez de ponts pour un salarié de plus", ponts, [], [], ORANGE)
	p.carte(o, "Décision", "", [], [["Retirer des gardés" if c.statut == "garde" else "★ Mettre de côté", func() -> void:
		c.statut = "lu" if c.statut == "garde" else "garde"
		ref.call()],
		["Rejeter", func() -> void:
			c.statut = "rejete"
			_rouvrir(p, func() -> void: cvs(car, zone))]])
	if c.statut != "convoque" and c.statut != "embauche":
		var cr := []
		for s: Dictionary in eq.creneaux():
			cr.append([str(s.lab), func() -> void:
				var r := eq.convoquer(zone, id, float(s.due))
				Interface.notifier((ReglesEmployes.accord(c, "%s est convoqué(e) %s.") % [c.nom, str(s.lab).to_lower()]) if r.ok else str(r.why), "bien" if r.ok else "attention")
				_rouvrir(p, func() -> void: cvs(car, zone))])
		PanneauxPatron._carte_boutons(p, o, "Convoquer à un entretien", "Le candidat viendra au bureau à l'heure dite (un candidat peu ponctuel peut ne pas venir).", [], cr, ORANGE)
	p.bouton_pied("Retour à la liste", func() -> void: _rouvrir(p, func() -> void: cvs(car, zone)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Rendez-vous d'entretien (js/60 rdvPanel).
static func entretiens(car: Carriere, zone: String) -> Panneau:
	var eq := _eq(car)
	var g := eq.G(zone)
	var p := Panneau.creer("Entretiens · " + StockAtelier.nom_lieu(zone), "Le candidat vient au bureau à l'heure convenue et attend au plus 2 h 30.")
	var o := p.onglet("Rendez-vous")
	if (g.rdv as Array).is_empty():
		p.texte(o, "[color=#c8ccd2]Aucun entretien prévu. Convoquez un candidat depuis son CV.[/color]")
	for r: Dictionary in g.rdv:
		var c := eq.cv_par_id(zone, str(r.cv))
		if c.is_empty():
			continue
		var arrive: bool = r.etat == "arrive"
		var fiche := p.carte_prete(o, "%s · %s" % [c.nom, ReglesEmployes.poste(str(c.poste)).nom],
			ReglesEmployes.accord(c, "Est arrivé(e) : il/elle vous attend au bureau.") if arrive else ReglesEmployes.accord(c, "Attendu(e) %s.") % StockAtelier.texte_echeance(int(r.due), car.jeu.atelier.t_abs()), [],
			[["Commencer l'entretien", func() -> void:
				var iv := Entretien.ouvrir(eq, zone, r)
				if iv:
					_rouvrir(p, func() -> void: entretien(car, iv)), arrive],
			["Annuler", func() -> void:
				c.statut = "lu"
				eq.fin_rdv(zone, r)
				_rouvrir(p, func() -> void: entretiens(car, zone))]], VERT if arrive else Color(0, 0, 0, 0))
		Portrait.sur_carte(fiche, c.ap, eq.photos)
	p.bouton_pied("Retour au menu", func() -> void: _rouvrir(p, func() -> void: bureau(car, zone)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## L'entretien en cours : réplique du candidat, question, choix (js/60 ivRender).
static func entretien(car: Carriere, iv: Entretien) -> Panneau:
	var c := iv.cv
	var p := PanneauEntretien.creer_pour(iv, "Entretien · " + str(c.nom), "%s · %d ans · %s · %s" % [ReglesEmployes.poste(str(c.poste)).nom, int(c.age), ReglesEmployes.accord(c, Entretien.humeur_texte(iv.humeur)), "à vous de décider" if iv.nom_etape() == "conclusion" else "échange %d / %d" % [iv.etape + 1, iv.ordre.size() - 1]])
	p.ferme.connect(func() -> void:
		if not p.has_meta("rouvre"):
			iv.interrompre())
	var o := p.onglet("Entretien")
	if iv.derniere != "":
		p.texte(o, "[i]%s[/i]" % ReglesEmployes.accord(c, iv.derniere))
	if iv.nom_etape() == "conclusion":
		var imp := "\n".join(iv.notes.map(func(n: String) -> String: return "• " + n)) if not iv.notes.is_empty() else "Rien de marquant."
		p.carte(o, "Impressions", imp, [], [], BLEU)
		var fin := func(dec: String) -> void:
			var r := iv.conclure(dec)
			Interface.notifier(str(r.txt), "bien" if r.embauche else "info")
			_rouvrir(p, func() -> void: entretiens(car, iv.zid) if not (iv.eq.G(iv.zid).rdv as Array).is_empty() else equipe(car, iv.zid))
		PanneauxPatron._carte_boutons(p, o, "Votre décision ?", "", [],
			[["« Je vous embauche%s. »" % ((" à %s brut/mois" % _e(iv.offre)) if iv.offre > 0.0 else ""), fin.bind("hire")],
			["« Je vous rappelle. » (mettre de côté)", fin.bind("keep")],
			["« Merci, mais non. »", fin.bind("no")]] + ([["Continuer l'entretien (parcours, mise en situation, motivation)", func() -> void:
				iv.continuer()
				_rouvrir(p, func() -> void: entretien(car, iv))]] if iv.peut_continuer() else []), ORANGE)
		p.terminer()
		for b in p.boutons():            # à la manette, un appui de trop ne décide ni n'interrompt
			if b.text.begins_with("« Je vous rappelle"):
				b.set_meta("principal", true)
	else:
		var choix := []
		var n: Dictionary = iv.noeud
		for i in (n.ch as Array).size():
			choix.append([ReglesEmployes.accord(c, str(n.ch[i].lab)), func() -> void:
				iv.choisir(i)
				_rouvrir(p, func() -> void: entretien(car, iv))])
		var carte := p.carte_prete(o, "Vous — " + ReglesEmployes.accord(c, str(n.q)), "", [], [], ORANGE)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		carte.get_child(0).add_child(vb)
		for b: Array in choix:
			var bt := p._bouton(str(b[0]), b[1])
			bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
			bt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(bt)
			if b == choix[0]:
				bt.set_meta("principal", true)
	p.bouton_pied("Interrompre", p.fermer)
	Interface.ouvrir(p)
	return p


static func _etat(car: Carriere, e: Dictionary) -> String:
	if e.etat == "absent":
		return ReglesEmployes.accord(e, "absent(e) (%s, %d j)") % ["en formation" if int(e.get("formation", 0)) == 1 else "maladie", maxi(1, int(e.absent) - Partie.jour)]
	if ReglesEmployes.poste(str(e.poste)).get("accueil", false):
		return "à l'accueil"
	match str(e.ph):
		"pause":
			return "en pause"
		"attente":
			return "attend une pièce"
		"travaille":
			var o := car.jeu.atelier.ordre_par_id(str(e.car)) if e.get("car") != null else {}
			return "au travail" + ((" : %s, %s" % [car.jeu.atelier.nom_voiture(o), o.nom]) if not o.is_empty() else "")
	return "disponible"


## L'équipe (js/60 equipePanel).
static func equipe(car: Carriere, zone: String) -> Panneau:
	var eq := _eq(car)
	var g := eq.G(zone)
	var l := eq.staff(zone)
	var tot := 0.0
	for e: Dictionary in l:
		tot += float(e.salaire)
	var p := Panneau.creer("Équipe · " + StockAtelier.nom_lieu(zone), "Compte du garage : %s · salaires : %s par mois, plus 45 %% de cotisations, payés chaque semaine." % [_e(float(car.societe(zone).compte)), _e(tot)])
	var o := p.onglet("Équipe")
	var j: Dictionary = g.jour
	var notes: Array = j.notes
	if not l.is_empty():
		p.bouton_pied("Rentabilité de chacun", func() -> void: _rouvrir(p, func() -> void: PanneauxGestion.ouvrir(car, zone, 2)))
	p.carte(o, "Aujourd'hui", "%d voiture%s rendue%s · chiffre d'affaires %s%s" % [int(j.n), "s" if int(j.n) > 1 else "", "s" if int(j.n) > 1 else "", _e(float(j.ca)),
		(" · note moyenne %s/5" % str(snappedf(notes.reduce(func(a: float, b: Variant) -> float: return a + float(b), 0.0) / notes.size(), 0.01)).replace(".", ",")) if not notes.is_empty() else ""])
	if l.is_empty():
		p.texte(o, "[color=#c8ccd2]Personne dans l'équipe pour l'instant : publiez une annonce.[/color]")
	var ref := func() -> void: _rouvrir(p, func() -> void: equipe(car, zone))
	for e: Dictionary in l:
		var P := ReglesEmployes.poste(str(e.poste))
		var st: Dictionary = e.stats
		var lignes := _competences(e.sk, 3)
		lignes.append(["Humeur · fatigue · motivation (sur 100)", "%d · %d · %d" % [int(round(float(e.humeur))), int(round(float(e.fatigue))), int(round(float(e.motiv)))]])
		lignes.append(["Voitures · note · chiffre d'affaires", "%d · %s · %s" % [int(st.voitures), (str(snappedf(float(st.note) / int(st.voitures), 0.1)).replace(".", ",") + "/5") if int(st.voitures) > 0 else "—", _e(float(st.ca))]])
		var boutons := []
		var dem: Variant = e.get("demande")
		if dem is Dictionary:
			boutons.append(["Accepter l'augmentation (%s)" % _e(float(dem.salaire)), func() -> void:
				eq.accepter_demande(e)
				ref.call()])
			boutons.append(["Refuser", func() -> void:
				eq.refuser_demande(e)
				ref.call()])
		boutons.append(["+5 %", func() -> void:
			eq.augmenter(e)
			ref.call()])
		if P.get("work", false) and e.etat != "absent":
			boutons.append(["Former (%s, %d j)" % [_e(float(ReglesEmployes.FORMATION.prix)), int(ReglesEmployes.FORMATION.jours)], func() -> void:
				var r := eq.former(zone, str(e.id))
				if not r.ok:
					Interface.notifier(str(r.why), "attention")
				ref.call()])
		boutons.append(["Licencier", func() -> void:
			_rouvrir(p, func() -> void: _licencier(car, zone, e))])
		PanneauxPatron._carte_boutons(p, o, "%s · %s · %s/mois" % [e.nom, P.nom, _e(float(e.salaire))],
			_etat(car, e) + (("\nDemande une augmentation : %s brut/mois." % _e(float(dem.salaire))) if dem is Dictionary else ""), lignes, boutons,
			ORANGE if dem is Dictionary else (BLEU if e.etat == "absent" else VERT),
			func(v: VBoxContainer) -> void: Portrait.sur_carte(v.get_parent(), e.ap, eq.photos, "travail"))
	p.bouton_pied("Retour au menu", func() -> void: _rouvrir(p, func() -> void: bureau(car, zone)))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _licencier(car: Carriere, zone: String, e: Dictionary) -> Panneau:
	var p := Panneau.creer("Licencier ?", "", 560.0, 300.0)
	var o := p.onglet("Licenciement")
	p.carte(o, "Licencier %s ?" % e.nom, "Indemnité : %s prélevés sur le compte du garage." % _e(float(e.salaire)), [],
		[["Licencier", func() -> void:
			_eq(car).licencier(zone, str(e.id))
			_rouvrir(p, func() -> void: equipe(car, zone))],
		["Annuler", func() -> void: _rouvrir(p, func() -> void: equipe(car, zone))]], ORANGE)
	Interface.ouvrir(p)
	return p
