class_name PanneauxMaVoiture
extends RefCounted
## Fenêtres de « Ma voiture » (js/63b) : état et capot, niveaux avec la jauge d'huile, coffre, équipement de dépannage.

const VERT := Color("4aa86a")
const JAUNE := Color("d4a017")
const ROUGE := Color("c0392b")


static func _barre(dans: Container, titre: String, v: float) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	dans.add_child(h)
	var l := Label.new()
	l.text = titre
	l.custom_minimum_size.x = 260
	l.add_theme_font_size_override("font_size", 16)
	h.add_child(l)
	var b := ProgressBar.new()
	b.value = v
	b.show_percentage = false
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size.y = 12
	for x: Array in [["background", Color(1, 1, 1, 0.1)], ["fill", ROUGE if v < 12.0 else (JAUNE if v < 30.0 else VERT)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = x[1]
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override(x[0], sb)
	h.add_child(b)
	var n := Label.new()
	n.text = "%d %%" % roundi(v)
	n.custom_minimum_size.x = 56
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)


static func _milliers(km: float) -> String:
	var s := str(int(km))
	var r := ""
	while s.length() > 3:
		r = "\u202f" + s.right(3) + r
		s = s.left(s.length() - 3)
	return s + r


static func menu(ma: MaVoiture, message: String = "") -> Panneau:
	var m := ma.etat()
	var p := Panneau.creer("Ma voiture", "%s · %s km au compteur · capot %s" % [str(ma.carriere.voiture_joueur().get("nom", ma.jeu.voiture.nom_affiche)).get_slice(" · ", 0), _milliers(float(ma.carriere.voiture_joueur().get("km", 0.0)) + float(m.km)), "ouvert" if ma.capot else "fermé"], 760.0)
	var c := p.corps()
	if message != "":
		p.texte(c, "[color=#ffd466]%s[/color]" % message)
	var refaire := func(msg: String) -> void:
		p.fermer()
		menu(ma, msg)
	var panne := str(m.panne)
	if panne != "":
		var b := []
		if panne == "crevaison":
			b.append(["Changer la roue", func() -> void:
				p.fermer()
				ProcedureGuidee.lancer(ma, "roue", func() -> void: ma.reparer("crevaison")), ma.outil("roue") > 0 and ma.outil("cric") > 0])
			if ma.outil("compresseur") > 0:
				b.append(["Regonfler le pneu", func() -> void: refaire.call(ma.gonfler().msg)])
		elif panne == "batterie":
			b.append(["Démarrer aux câbles avec un passant" if ma.outil("cables") > 0 else "Un passant vous dépanne (%s)" % Partie.euros(MaVoiture.PRIX_CABLES),
				func() -> void: refaire.call(ma.coup_de_cables().msg)])
		var absents: Array = ["roue", "cric"].filter(func(id: String) -> bool: return panne == "crevaison" and ma.outil(id) < 1).map(func(id: String) -> String: return str(MaVoiture.OUTILS[id].nom).to_lower())
		var manque := "" if absents.is_empty() else "\nIl manque dans le coffre : %s (Pièces Auto Express, équipement de dépannage). Sinon, un garage change les pneus." % ", ".join(absents)
		p.carte(c, MaVoiture.PANNES[panne].nom, str(MaVoiture.PANNES[panne].txt).get_slice(" Descendez", 0) + manque, [], b, Color("ff8a4a"))
	for x: Array in [["Pneus", "pneus"], ["Plaquettes", "plaq"], ["Batterie", "batt"], ["Ampoules", "ampoules"], ["Essuie-glaces", "essuie"]]:
		_barre(c, x[0], float(m[x[1]]))
	if ma.outil("compresseur") > 0 and panne != "crevaison":
		var reste := float(m.get("gonfle", 0.0))
		p.carte(c, "Pression des pneus", "Bien gonflés : ils s’usent deux fois moins vite, encore %d km." % ceili(reste) if reste > 0.0 else "Un coup de compresseur, et ils s’usent deux fois moins vite.", [],
			[["Gonfler les pneus", func() -> void: refaire.call(ma.gonfler().msg), reste <= MaVoiture.KM_GONFLES * 0.9]])
	p.ligne(c, "Depuis la dernière vidange (à faire tous les 15 000 km)", _milliers(m.km_huile) + " km")
	p.carte(c, "Capot et coffre", "" if ma.capot else "Huile, refroidissement, lave-glace, liquide de frein : ouvrez le capot pour contrôler les niveaux.", [], [
		["Fermer le capot" if ma.capot else "Ouvrir le capot", func() -> void:
			ma.ouvrir_capot(not ma.capot)
			ma.jeu.atelier.avancer_minutes(1)
			refaire.call("")],
		["Contrôler les niveaux", func() -> void:
			p.fermer()
			niveaux(ma), ma.capot],
		["Ouvrir le coffre", func() -> void:
			p.fermer()
			coffre(ma)]])
	p.carte(c, "Réparer soi-même", "Avec les vrais gestes, là où est la voiture : dans la rue, chez vous ou sur un pont.", [], [["Choisir un travail", func() -> void:
		p.fermer()
		travaux(ma)]])
	var g := ma.garage_proche()
	if g != "":
		carte_garage(ma, p, c, g)
	else:
		p.texte(c, "[color=#c8ccd2]Pour tout faire refaire par un garage, amenez la voiture devant l’un d’eux : le prix est donné avant d’accepter.[/color]")
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func travaux(ma: MaVoiture, message: String = "") -> Panneau:
	var p := Panneau.creer("Réparer soi-même", "Mêmes gestes qu’à l’atelier (E, ou la vue rapprochée). Sans pont, il faut le cric et les chandelles du coffre.", 820.0)
	var c := p.corps()
	if message != "":
		p.texte(c, "[color=#ff8a4a]%s[/color]" % message)
	for k: String in MaVoiture.TRAVAUX:
		if not ma.concerne(k):
			continue
		var t: Dictionary = MaVoiture.TRAVAUX[k]
		var manque := ma.pieces_a_acheter(k)
		p.carte(c, t.nom, "Pièces : " + ("prêtes" if manque.is_empty() else "à acheter chez Pièces Auto Express (%s)" % ", ".join(manque.map(func(id: String) -> String: return str(Catalogues.piece(id).nom).to_lower()))),
			[["État actuel", "%d %%" % roundi(float(ma.etat()[t.jauge]))]], [["Commencer · " + str(t.nom).to_lower(), func() -> void:
				var non := ma.travailler(k)
				p.fermer()
				if non != "":
					travaux(ma, non)
				else:
					Interface.notifier("%s : les étapes sont affichées à droite. Pour finir : habitacle, « Terminer »." % t.nom, "info")]])
	p.bouton_pied("Retour", func() -> void:
		p.fermer()
		menu(ma), true)
	Interface.ouvrir(p)
	return p


const DEBUTS := 4                 ## voitures rendues avant de proposer de « Tout faire refaire »

## Carte « Tout faire refaire » d'un garage : le prix détaillé avant d'accepter.
static func carte_garage(ma: MaVoiture, p: Panneau, dans: Container, zone: String) -> void:
	var car := ma.jeu.get_meta("carriere") as Carriere if ma.jeu.has_meta("carriere") else null
	if not ma.a_portee(zone) or (car and car.c.emp == "aucun" and int(car.c.stats.jobs) == 0 and Partie.jour == 1):
		return                       # premier jour, sans emploi : on vient se faire embaucher, pas dépenser 900 €
	if car and int(car.c.stats.jobs) < DEBUTS and str(ma.etat().panne) == "":
		return                       # premières voitures : il n'a pas cet argent, et vient pour ses clients ; en panne, la carte est là
	var q := ma.devis_garage(zone)
	var nom := str(Monde.zone(zone).get("nom", "Garage"))
	if (q.lignes as Array).is_empty():
		p.carte(dans, "Tout faire refaire · " + nom, "Votre voiture n’a besoin de rien.")
		return
	var lignes: Array = q.lignes.map(func(l: Array) -> Array: return [l[0], Partie.euros(l[1])])
	lignes.append(["Main-d’œuvre (%d min)" % q.minutes, Partie.euros(q.main_oeuvre) if q.main_oeuvre > 0.0 else "vos mécaniciens"])
	p.carte(dans, "Tout faire refaire · " + nom, "Votre voiture ressort comme neuve.", lignes, [["Accepter · " + Partie.euros(q.total), func() -> void:
		var non := ma.confier(zone)
		p.fermer()
		if non != "":
			Interface.notifier(non, "attention"), Partie.argent >= q.total]], Color("ffb800"))


## Niveaux : la jauge d'huile se tire, s'essuie, se remet et se lit ; appoints avec le contenu du coffre.
static func niveaux(ma: MaVoiture, jauge: int = 0, message: String = "") -> Panneau:
	var m := ma.etat()
	var p := Panneau.creer("Niveaux", "Dans le coffre : huile %d · refroidissement %d · lave-glace %d · frein %d" % [ma.conso("huile"), ma.conso("refroid"), ma.conso("lave"), ma.conso("frein")], 760.0)
	var c := p.corps()
	if message != "":
		p.texte(c, "[color=#ffd466]%s[/color]" % message)
	var suite := func(j: int, msg: String) -> void:
		p.fermer()
		niveaux(ma, j, msg)
	if jauge < 3:
		p.carte(c, "Huile moteur", ["Tirez la jauge d’huile.", "Essuyez-la avec un chiffon.", "Remettez-la à fond, puis ressortez-la pour lire."][jauge], [],
			[[["Tirer la jauge", "Essuyer", "Remettre et relire"][jauge], func() -> void:
				if jauge == 2:
					ma.jeu.atelier.avancer_minutes(1)
				suite.call(jauge + 1, "")]])
	else:
		var h := float(m.huile)
		p.carte(c, "Huile moteur", "Sous le minimum !" if h < 25.0 else ("Juste au-dessus du minimum." if h < 40.0 else "Niveau correct."), [],
			[["Verser 1 L d’huile", func() -> void: suite.call(3, ma.appoint("huile").msg), ma.conso("huile") > 0]])
		_barre(c, "Lecture de la jauge (mini 25 %)", h)
	for x: Array in [["refroid", "Liquide de refroidissement"], ["lave", "Lave-glace"], ["frein", "Liquide de frein"]]:
		p.carte(c, x[1], "", [["Niveau", "%d %%" % roundi(float(m[x[0]]))], ["Dans le coffre", str(ma.conso(x[0]))]],
			[["Faire l’appoint · " + str(x[1]).to_lower(), func() -> void: suite.call(jauge, ma.appoint(x[0]).msg), ma.conso(x[0]) > 0]])
	p.bouton_pied("Retour", func() -> void:
		p.fermer()
		menu(ma), true)
	Interface.ouvrir(p)
	return p


static func coffre(ma: MaVoiture, message: String = "") -> Panneau:
	var p := Panneau.creer("Coffre de la voiture", "Pièces %d/%d" % [ma.nb_pieces(), MaVoiture.PIECES_MAX])
	var refaire := func(msg: String) -> void:
		p.fermer()
		coffre(ma, msg)
	var o := p.onglet("Équipement")
	if message != "":
		p.texte(o, "[color=#ffd466]%s[/color]" % message)
	p.carte(o, "Outils de dépannage", "", MaVoiture.OUTILS.keys().map(func(id: String) -> Array: return [MaVoiture.OUTILS[id].nom, "dans le coffre" if ma.outil(id) > 0 else "absent"]))
	p.carte(o, "Consommables", "", MaVoiture.CONSOS.keys().map(func(id: String) -> Array: return [MaVoiture.CONSOS[id].nom, str(ma.conso(id))]))
	o = p.onglet("Pièces")
	var inv := ma.jeu.atelier.inventaire
	if ma.nb_pieces() == 0:
		p.texte(o, "Aucune pièce dans le coffre.")
	for id: String in ma.coffre.pieces:
		p.carte(o, "%s × %d" % [Catalogues.piece(id).get("nom", id), ma.piece(id)], "", [], [["Prendre", func() -> void:
			ma.prendre("piece", id)
			inv.ajouter({"k": "neuve", "id": id, "src": "coffre"})
			refaire.call("Pièce prise : elle est dans l’inventaire."), not inv.plein()]])
	for i in inv.objets.size():
		var it: Dictionary = inv.objets[i]
		if it.k == "neuve":
			p.carte(o, str(Catalogues.piece(it.id).get("nom", it.id)), "Dans votre inventaire", [], [["Ranger dans le coffre", func() -> void:
				if ma.ranger("piece", it.id):
					inv.retirer(i)
					refaire.call("Pièce rangée dans le coffre."), ma.nb_pieces() < MaVoiture.PIECES_MAX]])
	var lieu := ma.lieu_stock()
	if lieu != "":
		o = p.onglet("Réserve du garage")
		p.texte(o, "%s : prenez de quoi entretenir votre voiture." % StockAtelier.nom_lieu(lieu))
		for id: String in ma.pieces_du_stock(lieu):
			p.carte(o, str(Catalogues.piece(id).nom), "%d en réserve" % ma.jeu.atelier.stock.qte(lieu, id), [], [["Mettre au coffre", func() -> void:
				if ma.prendre_au_stock(lieu, id):
					refaire.call("Pièce prise à la réserve et rangée dans le coffre."), ma.nb_pieces() < MaVoiture.PIECES_MAX]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func boutique(ma: MaVoiture, message: String = "", onglet: int = 0) -> Panneau:
	var p := Panneau.creer("Équipement de dépannage", "Pour le coffre de votre voiture · vous avez %s" % Partie.euros(Partie.argent))
	var n := 0
	for g: Array in [["Outils", "outil", MaVoiture.OUTILS], ["Consommables", "conso", MaVoiture.CONSOS]]:
		var o := p.onglet(g[0])
		if message != "" and n == onglet:
			p.texte(o, "[color=#ffd466]%s[/color]" % message)
		var i := n
		for id: String in g[2]:
			var a: Dictionary = g[2][id]
			var deja: bool = g[1] == "outil" and id != "bidon" and ma.outil(id) > 0
			p.carte(o, a.nom, a.txt, [["Dans le coffre", str(ma.quantite(g[1], id))]], [["Déjà dans le coffre" if deja else "Acheter · " + Partie.euros(a.prix), func() -> void:
				var non := ma.acheter(g[1], id)
				p.fermer()
				boutique(ma, non if non != "" else "%s : rangé dans le coffre." % a.nom, i), not deja and Partie.argent >= float(a.prix)]])
		n += 1
	p.choisir_onglet(onglet)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
