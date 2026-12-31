class_name PanneauxMagasin
extends RefCounted
## Comptoir de Pièces Auto Express et des magasins des régions, qui vendent la même chose (js/41 shop) : pièces neuves,
## outils, ferraille, matériel du noir (js/43 shopHTML) et petites annonces.

const VERT := Color(0.4, 0.85, 0.45)
const ORANGE := Color(0.98, 0.72, 0.25)


static func _e(v: float) -> String:
	return Partie.euros(v)


static func ouvrir(car: Carriere, zone := {}, onglet := 0) -> Panneau:
	var a := car.jeu.atelier
	var p := Panneau.creer(str(zone.get("nom", "Pièces Auto Express")), "%s · inventaire %d/%d. Pièces avancées pour un client : remboursées à la facture." % ["Compte du garage : " + _e(a.disponible()) if a.employeur().get("net", false) else "Vous avez " + _e(a.disponible()), a.inventaire.objets.size(), ReglesAtelier.INV_MAX])
	var rouvrir := func() -> void:
		var i := p.onglet_courant()
		p.fermer()
		ouvrir(car, zone, i)
	var agir := func(r: String) -> void:
		if r != "":
			Interface.notifier(r, "attention")
		rouvrir.call()
	# ── pièces ──
	var o := p.onglet("Pièces")
	for q: Dictionary in Catalogues.pieces():
		var id := str(q.id)
		p.carte(o, "%s · %s" % [q.nom, _e(float(q.prix))], "%s niv. %d" % [ReglesAtelier.nom_competence(str(q.comp)), int(q.niv)], [],
			[["Acheter", func() -> void: agir.call(a.acheter_piece(id)), a.disponible() >= float(q.prix) and not a.inventaire.plein()]])
	# ── outils ──
	o = p.onglet("Outils")
	for k: String in ReglesAtelier.outils_catalogue():
		var od: Dictionary = ReglesAtelier.outils_catalogue()[k]
		if float(od.prix) <= 0.0:
			continue
		var a_lui := a.inventaire.a_outil(k)
		p.carte(o, "%s · %s" % [od.nom, "acheté" if a_lui else _e(float(od.prix))],
			"Pour la distribution, les amortisseurs et l'embrayage." if k == "cle_dyn" else "Pour lire les codes défaut (électricité niveau 2).", [],
			[["Acheter", func() -> void: agir.call(a.acheter_outil(k)), not a_lui and a.disponible() >= float(od.prix)]], VERT if a_lui else Color(0, 0, 0, 0))
	# ── ferraille ──
	o = p.onglet("Ferraille")
	p.texte(o, "[color=#c8ccd2]Le métal est racheté au poids. Les batteries et les pièces qu'une usine peut remettre à neuf (alternateur, démarreur…) valent un peu plus. Huile, filtres en papier et pneus partent au recyclage sans rien rapporter. Pour mieux vendre une pièce encore bonne : mettez-la en vente d'occasion depuis l'établi.[/color]")
	var total := 0.0
	var libres := 0
	var n := 0
	for i in a.inventaire.objets.size():
		var it: Dictionary = a.inventaire.objets[i]
		if it.k != "usagee":
			continue
		n += 1
		var bl := InventaireAtelier.bloquee(it, a.ordres)
		var v := OccasionPieces.ferraille(it)
		if not bl:
			total += v
			libres += 1
		p.carte(o, "%s · %s" % [Catalogues.piece(str(it.id)).nom, "à rendre au client" if bl else _e(v)], OccasionPieces.texte_ferraille(it), [],
			[["Vendre à la ferraille" if v > 0.0 else "Déposer au recyclage", func() -> void: agir.call(a.vendre_une_ferraille(i)), not bl]], ORANGE if bl else Color(0, 0, 0, 0))
	if n == 0:
		p.texte(o, "Aucune pièce usagée à revendre. Les pièces déposées sur les voitures finissent ici.")
	elif libres > 0:
		p.carte(o, "Tout vendre", "", [], [["Tout vendre (%s)" % _e(total), func() -> void:
			a.vendre_ferraille()
			rouvrir.call()]])
	PanneauxNoir.onglets_magasin(car, p, rouvrir)
	p.choisir_onglet(onglet)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
