class_name PanneauxGestion
extends RefCounted
## Panneaux du suivi de gestion (portage de l'interface de js/65) : tableau de bord (recettes, charges, qui rapporte, par jour
## ou par semaine, travaux les plus rentables), registre des voitures rendues (filtres, tri, fiche) et rentabilité de chaque
## personne (verdict expliqué, évolution, comparaison).

const COULEURS := {"ok": Color(0.4, 0.85, 0.45), "warn": Color(0.98, 0.72, 0.25), "bad": Color(0.95, 0.4, 0.35), "tot": Color(0.6, 0.63, 0.68), "patron": Color(0.45, 0.65, 0.95)}
const PERS := [["jour", "Aujourd'hui"], ["sem", "7 jours"], ["mois", "30 jours"], ["ex", "Exercice"], ["tout", "Tout"]]
const PERS_R := [["sem", "7 jours"], ["mois", "30 jours"], ["ex", "Exercice"], ["emb", "Depuis l'embauche"]]
const NOTES := [["", "Toutes les notes"], ["bas", "1 à 2 ★"], ["moyen", "3 ★"], ["bon", "4 à 5 ★"]]
const TRIS := [["date", "Plus récentes"], ["marge", "Meilleure marge"], ["margeAsc", "Plus faible marge"], ["facture", "Plus grosse facture"], ["note", "Moins bonne note"], ["temps", "Plus longues"]]
const PAGE := 25

static var vue := {"per": "sem", "perR": "sem", "f": {"per": "tout", "tri": "date"}, "lim": PAGE}


static func _eu(x: float, signe := false) -> String:
	return Gestion.eu(x, signe)


static func _voit(n: int) -> String:
	return "%d voiture%s" % [n, "s" if n > 1 else ""]


## Rangée de choix : le bouton actif est marqué d'un point.
static func _choix(p: Panneau, o: Container, titre: String, liste: Array, actif: String, f: Callable) -> void:
	var b := []
	for x: Array in liste:
		b.append([("● " if x[0] == actif else "") + str(x[1]), f.bind(str(x[0]))])
	PanneauxPatron._carte_boutons(p, o, titre, "", [], b)


## Graphique en barres : [{lab, valeurs: [[montant, couleur], …]}] autour de zéro.
static func _barres(dans: Container, serie: Array, hauteur := 130.0) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, hauteur)
	dans.add_child(c)
	c.draw.connect(func() -> void:
		var police := c.get_theme_default_font()
		var haut := 1.0
		var bas := 0.0
		for x: Dictionary in serie:
			for v: Array in x.valeurs:
				haut = maxf(haut, float(v[0]))
				bas = maxf(bas, -float(v[0]))
		var utile := c.size.y - 20.0
		var y0 := utile * haut / (haut + bas)
		var marge := 78.0
		var pas := (c.size.x - marge) / serie.size()
		c.draw_line(Vector2(marge - 4, y0), Vector2(c.size.x, y0), Color(1, 1, 1, 0.35))
		c.draw_string(police, Vector2(0, 12), _eu(haut), HORIZONTAL_ALIGNMENT_LEFT, marge - 8, 13, Color(1, 1, 1, 0.6))
		if bas > 0.0:
			c.draw_string(police, Vector2(0, utile), _eu(-bas, true), HORIZONTAL_ALIGNMENT_LEFT, marge - 8, 13, Color(1, 1, 1, 0.6))
		for i in serie.size():
			var vs: Array = serie[i].valeurs
			var w := minf(pas * 0.72 / vs.size(), 34.0)
			var x0 := marge + pas * i + (pas - w * vs.size()) * 0.5
			for k in vs.size():
				var h := float(vs[k][0]) / (haut + bas) * utile
				c.draw_rect(Rect2(x0 + w * k, y0 - maxf(h, 0.0), w - 2.0, absf(h)), vs[k][1])
			c.draw_string(police, Vector2(marge + pas * i, c.size.y - 3), str(serie[i].lab), HORIZONTAL_ALIGNMENT_CENTER, pas, 12, Color(1, 1, 1, 0.6)))


static func ouvrir(car: Carriere, zone: String, onglet := 0) -> Panneau:
	var ge := car.gestion
	var p := Panneau.creer("Suivi de gestion · " + StockAtelier.nom_lieu(zone), "Comptes relevés depuis le jour %d." % int(ge.G(zone).depuis))
	var rouvrir := func() -> void:
		var i := p.onglet_courant()
		p.fermer()
		ouvrir(car, zone, i)
	var o_bord := p.onglet("Tableau de bord")
	p.plus_tard(o_bord, func() -> void: _bord(ge, p, o_bord, zone, rouvrir))
	var o_registre := p.onglet("Voitures rendues")
	p.plus_tard(o_registre, func() -> void: _registre(car, p, o_registre, zone, rouvrir))
	var o_rentabilite := p.onglet("Rentabilité")
	p.plus_tard(o_rentabilite, func() -> void: _rentabilite(car, p, o_rentabilite, zone, rouvrir))
	p.choisir_onglet(onglet)
	if ge.copie.is_empty():              # chez l'autre joueur, on regarde seulement
		p.bouton_pied("Bureau", func() -> void:
			p.fermer()
			PanneauxEmployes.bureau(car, zone))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _bord(ge: Gestion, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	_choix(p, o, "Période", PERS, vue.per, func(k: String) -> void:
		vue.per = k
		rouvrir.call())
	var b := ge.bord(zone, vue.per)
	if b.vide:
		p.carte(o, "Rien à montrer pour l'instant", "Les chiffres apparaîtront dès la première voiture rendue ou la première dépense du garage.")
		return
	var ok: Color = COULEURS.ok if float(b.benefice) >= 0.0 else COULEURS.bad
	var l := [["Voitures rendues (atelier)", _eu(b.atelier)]]
	if float(b.autresRx) > 0.0:
		l.append(["Autres recettes", _eu(b.autresRx)])
	for k: String in Patron.CHARGES:
		if float(b.ch.get(k, 0.0)) != 0.0:
			l.append([Patron.CHARGES[k], "− " + _eu(b.ch[k])])
	l.append(["Bénéfice", _eu(b.benefice, true)])
	p.carte(o, "%s : chiffre d'affaires %s · bénéfice %s" % [_maj(b.per.txt), _eu(b.ca), _eu(b.benefice, true)], "", l, [], ok)
	var tot := float(b.joueur.ca) + float(b.employes.ca)
	var a_deux: bool = not ge.copie.is_empty() or int(b.joueurs) > 1          # deux joueurs dans ces comptes
	p.carte(o, "Qui rapporte ?", "Ce que le garage rapporte sans les joueurs : bénéfice moins la marge des voitures faites par les joueurs." if a_deux
		else "Ce que le garage rapporte sans vous : bénéfice moins la marge de vos propres voitures, ce qu'il gagne quand vous travaillez ailleurs.", [
		["Les joueurs" if a_deux else "Vous", "%s · %s · %s" % [_eu(b.joueur.ca), _voit(b.joueur.n), Gestion.pct(float(b.joueur.ca) / tot) if tot > 0.0 else "—"]],
		["Les employés", "%s · %s · %s" % [_eu(b.employes.ca), _voit(b.employes.n), Gestion.pct(float(b.employes.ca) / tot) if tot > 0.0 else "—"]],
		["Le garage sans les joueurs" if a_deux else "Le garage sans vous", _eu(b.sansVous, true)]])
	var c := p.carte_prete(o, "Par %s : recettes, charges, bénéfice" % ge.pas(zone).nom)
	_barres(c.get_child(0), (b.serie as Array).map(func(x: Dictionary) -> Dictionary:
		return {"lab": x.lab, "valeurs": [[x.ca, Color(0.4, 0.62, 0.95)], [x.ch, Color(0.6, 0.63, 0.68)], [x.b, COULEURS.ok if float(x.b) >= 0.0 else COULEURS.bad]]}))
	p.texte(c.get_child(0), "[color=#669ef2]■[/color] Recettes  [color=#99a1ad]■[/color] Charges  [color=#66d973]■[/color] Bénéfice [color=#f26659]■[/color] Perte")
	var a: Dictionary = b.aff
	p.carte(o, "Affluence", "", [["Clients arrivés", "%d (%s par jour)" % [int(a.arr), Gestion.nombre(a.parJour)]], ["Vos prix à leur arrivée (1 : ceux du quartier)", Gestion.nombre(a.indice) if a.indice != null else "—"]])
	p.carte(o, "Travaux les plus rentables", "Marge d'une voiture : ce qui est encaissé moins le coût d'achat des pièces posées." if not (b.top as Array).is_empty() else "Aucune voiture rendue sur la période.",
		(b.top as Array).map(func(t: Dictionary) -> Array: return [t.lib, "%s · marge %s%s" % [_voit(t.n), _eu(t.marge, true), (" · %s/h" % _eu(t.mH)) if float(t.min) > 0.0 else ""]]))


static func _maj(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


static func _registre(car: Carriere, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	var ge := car.gestion
	var f: Dictionary = vue.f
	var gens := [["", "Tout le monde"]]
	for q: String in ge.G(zone).pers:
		gens.append([q, ge.nom_de(zone, q)])
	gens.append([Gestion.MOI, ge.nom_de(zone, Gestion.MOI)])
	var cats := [["", "Tous les travaux"]]
	for k: String in Gestion.CAT:
		cats.append([k, Gestion.CAT[k]])
	# chaque bouton fait défiler les valeurs de son filtre
	var b := []
	for x: Array in [["per", PERS], ["qui", gens], ["cat", cats], ["note", NOTES], ["tri", TRIS]]:
		var liste: Array = x[1]
		var i := 0
		for k in liste.size():
			if liste[k][0] == str(f.get(x[0], "")):
				i = k
		b.append([str(liste[i][1]) + "  ▾", func() -> void:
			f[x[0]] = liste[(i + 1) % liste.size()][0]
			vue.lim = PAGE
			rouvrir.call()])
	for x: Array in [["err", "Avec erreur"], ["retard", "En retard"]]:
		b.append([("✓ " if f.get(x[0], false) else "") + str(x[1]), func() -> void:
			f[x[0]] = not f.get(x[0], false)
			rouvrir.call()])
	var saisie := LineEdit.new()
	saisie.name = "Recherche"
	saisie.placeholder_text = "Rechercher : client, plaque, modèle…"
	saisie.text = str(f.get("q", ""))
	saisie.clear_button_enabled = true
	saisie.max_length = 40
	PanneauxPatron._carte_boutons(p, o, "Filtres et tri", "Appuyez pour changer.", [], b, COULEURS.patron)
	o.add_child(saisie)
	var liste := VBoxContainer.new()
	liste.name = "Resultats"
	liste.add_theme_constant_override("separation", 8)
	o.add_child(liste)
	_resultats(car, p, liste, zone)
	# seule la liste est redessinée : la saisie garde le curseur (js/65 wire)
	saisie.text_changed.connect(func(t: String) -> void:
		f.q = t
		vue.lim = PAGE
		_resultats(car, p, liste, zone))


## Voitures du registre qui passent les filtres et la recherche.
static func _resultats(car: Carriere, p: Panneau, o: Container, zone: String) -> void:
	for x: Node in o.get_children():
		o.remove_child(x)
		x.queue_free()
	var ge := car.gestion
	var l := ge.registre(zone, vue.f)
	var ca := 0.0
	var marge := 0.0
	var note := 0.0
	for x: Dictionary in l:
		ca += float(x.encaisse)
		marge += float(x.marge)
		note += float(x.note)
	p.carte(o, "%s · encaissé %s · marge %s%s" % [_voit(l.size()), _eu(ca), _eu(marge, true), (" · note %s/5" % Gestion.nombre(note / l.size(), 0.1)) if not l.is_empty() else ""])
	if l.is_empty():
		p.texte(o, "Aucune voiture ne correspond." if not (ge.G(zone).reg as Array).is_empty() else "Aucune voiture rendue depuis le début du suivi.")
	for x: Dictionary in l.slice(0, vue.lim):
		var marques := []
		if not Gestion.erreurs(x).is_empty():
			marques.append("erreur")
		if float(x.retard) > 0.0:
			marques.append("retard")
		if x.garantie != null:
			marques.append("garantie")
		if x.retour is Dictionary:
			marques.append({"fait": "revenue", "abandon": "retour abandonné", "encours": "revenue à l'atelier"}.get(x.retour.statut, "retour prévu"))
		p.carte(o, "%s · %s · %s" % [x.lib, x.client, "★".repeat(int(x.note))], "Jour %d à %02d h %02d · %s · %s · par %s%s" % [int(x.d), int(float(x.h) / 60.0), int(x.h) % 60, x.voiture, x.plaque, ge.nom_de(zone, str(x.qui)),
			(" · " + ", ".join(marques)) if not marques.is_empty() else ""], [["Facture · marge", "%s · %s" % [_eu(x.facture), _eu(x.marge, true)]]],
			[["Fiche", func() -> void:
				p.fermer()
				fiche(car, zone, x)]], COULEURS.warn if not marques.is_empty() else Color(0, 0, 0, 0))
	if l.size() > int(vue.lim):
		PanneauxPatron._carte_boutons(p, o, "%d voitures de plus" % (l.size() - int(vue.lim)), "", [], [["Afficher plus", func() -> void:
			vue.lim = int(vue.lim) + PAGE
			_resultats(car, p, o, zone)]])


## Fiche d'une voiture rendue (js/65 ficheHTML).
static func fiche(car: Carriere, zone: String, x: Dictionary) -> Panneau:
	var ge := car.gestion
	var p := Panneau.creer("%s · %s" % [x.client, x.voiture], "Plaque %s · %s km · rendue le jour %d" % [x.plaque, Concessions._milliers(int(x.km)), int(x.d)])
	var o := p.onglet("Voiture rendue")
	var noms := ", ".join((x.travaux as Array).map(Gestion._nom_piece))
	p.carte(o, "Travail", "", [["Demande", x.lib], ["Type", Gestion.CAT.get(x.cat, x.cat)], ["Pièces posées", noms if noms != "" else "aucune"],
		["Fait par", "%s · %s" % [ge.nom_de(zone, str(x.qui)), Gestion.nom_poste(ge.poste_de(zone, str(x.qui)))]], ["Temps de travail", Gestion.duree(x.min)],
		["Temps à l'atelier (heures d'ouverture)", Gestion.duree(x.sejour)], ["Retard", Gestion.duree(x.retard) if float(x.retard) > 0.0 else "à l'heure"]])
	p.carte(o, "Argent", "", [["Pièces facturées", _eu(x.pieces)], ["Main-d'œuvre facturée", _eu(x.mo)], ["Facture", _eu(x.facture)],
		["Encaissé par le garage", _eu(x.encaisse) + (" (pourboire compris)" if float(x.encaisse) > float(x.facture) else "")], ["Coût d'achat des pièces", "− " + _eu(x.achat)], ["Marge", _eu(x.marge, true)]])
	var e := Gestion.erreurs(x)
	var l := [["Note", "★".repeat(int(x.note)) + "☆".repeat(5 - int(x.note))], ["Erreurs", " ; ".join(e) if not e.is_empty() else "aucune"]]
	if x.garantie != null:
		l.append(["Retour sous garantie", "travail refait gratuitement (voiture n° %d)" % int(x.garantie)])
	if x.retour is Dictionary:
		var r: Dictionary = x.retour
		match str(r.statut):
			"fait":
				l.append(["Revenue sous garantie", "jour %d : %s de pièces et %s de travail perdus" % [int(r.d), _eu(r.cout), Gestion.duree(r.min)]])
			"abandon":
				l.append(["Retour sous garantie", "le client n'est pas revenu (jour %d)" % int(r.d)])
			"encours":
				l.append(["Retour sous garantie", "la voiture est revenue à l'atelier"])
			_:
				l.append(["Retour sous garantie", "attendue vers le jour %d" % int(r.d)])
	p.carte(o, "Client", "", l, [], COULEURS.warn if not e.is_empty() else COULEURS.ok)
	p.bouton_pied("Retour au registre", func() -> void:
		p.fermer()
		ouvrir(car, zone, 1))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _rentabilite(car: Carriere, p: Panneau, o: Container, zone: String, rouvrir: Callable) -> void:
	var ge := car.gestion
	_choix(p, o, "Période", PERS_R, vue.perR, func(k: String) -> void:
		vue.perR = k
		rouvrir.call())
	var l := ge.equipe(zone, vue.perR)
	if l.is_empty():
		p.texte(o, "Personne dans l'équipe et aucune voiture rendue sur la période : embauchez depuis l'ordinateur du bureau.")
	for r: Dictionary in l:
		var lignes := []
		if r.recep:
			lignes.append(["Clients accueillis · marge apportée (estimation)", "%d · %s" % [int(r.estim.voitures), _eu(r.brut, true)]])
		else:
			lignes.append(["Voitures · chiffre d'affaires", "%d · %s%s" % [int(r.n), _eu(r.ca), (" · %s/h" % _eu(r.caH)) if float(r.caH) > 0.0 else ""]])
		if not r.player:
			lignes.append(["Coût salarial chargé (au prorata)", "− " + _eu(r.sal)])
		lignes.append(["Marge" if r.player else "Marge nette", _eu(r.brut if r.player else r.marge, true)])
		p.carte(o, "%s · %s%s · %s" % [r.nom, Gestion.nom_poste(r.poste), "" if r.present else " (ancien salarié)", r.verdict.txt], r.verdict.why, lignes,
			[["Détail", func() -> void:
				p.fermer()
				personne(car, zone, str(r.qui))]], COULEURS[r.verdict.k])
	p.texte(o, "[color=#c8ccd2]Marge nette : chiffre d'affaires moins les pièces posées (et les retours sous garantie) moins le salaire chargé (+45 %) au prorata de la période.[/color]")


## Détail d'une personne (js/65 persHTML).
static func personne(car: Carriere, zone: String, qui: String) -> Panneau:
	var ge := car.gestion
	var k: String = vue.perR
	var ca_h := ge.ca_heure_equipe(zone, k)
	var r := ge.rentabilite(zone, qui, k, ca_h)
	var p := Panneau.creer("%s · %s" % [r.nom, Gestion.nom_poste(r.poste)], "%s (jours %d à %d)" % [_maj(r.per.txt), int(r.per.de), int(r.per.a)])
	var o := p.onglet("Rentabilité")
	p.carte(o, r.verdict.txt, r.verdict.why, [], [], COULEURS[r.verdict.k])
	var l := []
	if r.recep:
		var e: Dictionary = r.estim
		l = [["Clients accueillis (voitures rendues)", str(int(e.voitures))], ["Marge de ces voitures", _eu(e.marge, true)], ["Atelier plein quand un client aurait pu venir", Gestion.pct(e.plein)],
			["Marge apportée (estimation)", _eu(e.apport, true)]]
	else:
		l = [["Voitures rendues", str(int(r.n))], ["Chiffre d'affaires", _eu(r.ca)], ["Pièces posées", "− " + _eu(float(r.achat) - float(r.gar))]]
		if float(r.gar) > 0.0:
			l.append(["Retours sous garantie (pièces)", "− " + _eu(r.gar)])
	if not r.player:
		l.append(["Coût salarial chargé (au prorata)", "− " + _eu(r.sal)])
	l.append(["Marge" if r.player else "Marge nette", _eu(r.brut if r.player else r.marge, true)])
	p.carte(o, "Ce que cette personne rapporte", "Avec un accueil, les clients arrivent environ 1,4 fois plus souvent : on lui attribue cette part de leur marge, réduite du temps où l'atelier était déjà plein." if r.recep else "", l)
	if not r.recep:
		var q := [["Heures de travail sur les voitures", Gestion.duree(r.s.min)], ["CA par heure (moyenne des mécaniciens)", "%s (%s)" % [_eu(r.caH), _eu(ca_h)]],
			["Note moyenne", Gestion.nombre(r.note, 0.1) + "/5" if int(r.n) > 0 else "—"], ["Voitures avec erreur", "%d (%s)" % [int(r.s.err), Gestion.pct(r.tErr)]], ["Voitures en retard", "%d (%s)" % [int(r.s.late), Gestion.pct(r.tLate)]]]
		if not r.player:
			q.append(["Occupation (temps passé sur une voiture)", Gestion.pct(r.occ)])
		p.carte(o, "Qualité du travail", "", q)
	var c := p.carte_prete(o, "Évolution : marge nette par %s" % ge.pas(zone).nom)
	_barres(c.get_child(0), (r.serie as Array).map(func(x: Dictionary) -> Dictionary: return {"lab": x.lab, "valeurs": [[x.v, COULEURS.ok if float(x.v) >= 0.0 else COULEURS.bad]]}), 100.0)
	if not r.recep:
		p.bouton_pied("Ses voitures", func() -> void:
			vue.f = {"per": "tout", "tri": "date", "qui": qui}
			p.fermer()
			ouvrir(car, zone, 1))
	p.bouton_pied("Retour", func() -> void:
		p.fermer()
		ouvrir(car, zone, 2))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
