class_name Carnet
extends RefCounted
## Carnet du joueur (touche Tab, ou Select à la manette) : un panneau à onglets construit avec le système commun
## (Panneau) et nourri par les catalogues de données convertis de la version web.
##   · Résumé : argent, jour, heure, vidanges faites, gains, voiture ;
##   · Atelier : ordres, voitures rendues, réputation, et le carnet d'atelier complet (PanneauxAtelier.carnet) ;
##   · Amendes : permis à points et avis (rempli par le domaine police) ;
##   · Ma voiture : performances, conformité et pièces montées (rempli par le domaine tuning) ;
##   · Voitures : les 66 modèles du jeu (catégorie, moteur, masse, boîte, huile) ;
##   · Pièces : prix, main-d'œuvre, niveau requis, outil ;
##   · Tarifs : les travaux proposés aux clients, chiffrés au taux du Garage du Coin.

const CATEGORIES := {"pop": "Populaire", "gen": "Généraliste", "prem": "Premium", "sport": "Sportive"}
const BOITES := {"man": "manuelle", "auto": "automatique", "dct": "double embrayage", "ev": "électrique"}
const ZONES := {"capot": "Sous le capot", "dessous": "Dessous (pont levé)", "roue": "Roues et freins", "cabine": "Habitacle"}


static func ouvrir(jeu: Jeu) -> Panneau:
	var p := Panneau.creer("Carnet", "Garage du Coin · %s" % Partie.heure_texte())
	p.touche_fermeture = "carnet"
	_resume(p, jeu)
	_atelier(p, jeu)
	# onglets des autres domaines (police : amendes) : méthode remplir_carnet(panneau) des nœuds du groupe « onglets_carnet »
	jeu.get_tree().call_group("onglets_carnet", "remplir_carnet", p)
	_voitures(p)
	_pieces(p)
	_tarifs(p)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func _resume(p: Panneau, jeu: Jeu) -> void:
	var o := p.onglet("Résumé")
	var car := jeu.get_meta("carriere") as Carriere if jeu.has_meta("carriere") else null
	var ou := "En visite chez %s" % jeu.atelier.nom_ami if Partie.invite and jeu.atelier else (str(car.employeur().nom) if car else "")
	p.carte(o, "Situation", ou, [
		["Argent", Partie.euros(Partie.argent)],
		["Jour", "%d · %s" % [Partie.jour, Partie.heure_texte()]],
		["Vidanges faites", str(int(Partie.stats.get("vidanges", 0)))],
		["Gains cumulés", Partie.euros(float(Partie.stats.get("gains", 0.0)))],
	] + ([BilanJournee.ligne_visites(car)] if car and not BilanJournee.ligne_visites(car).is_empty() else []), [], Interface.COULEUR_ACCENT)
	var v := jeu.voiture
	var moteur: Dictionary = v.fiche.get("eng", {})
	p.carte(o, v.nom_affiche, str(v.fiche.get("nom_complet", "")), [
		["Kilomètres parcourus", String.num(v.kilometres, 1).replace(".", ",") + " km"],
		["Puissance", "%d ch (%s)" % [int(moteur.get("ch", 0)), moteur.get("nom", "")]],
		["Masse", "%d kg" % int(v.fiche.get("mass", 0))],
	])


## Onglet « Atelier » : résumé ; le carnet d'atelier complet (ordres, expérience, historique) est celui du lot Atelier.
static func _atelier(p: Panneau, jeu: Jeu) -> void:
	var a := jeu.atelier
	if a == null:
		return
	var o := p.onglet("Atelier")
	p.carte(o, "Atelier", "Garage du Coin", [
		["Ordres en cours", str(a.ordres.size())],
		["Voitures rendues", str(int(a.stats.get("rendues", 0)))],
		["Réputation", "%s / 100" % String.num(a.reputation, 1).replace(".", ",")],
	], [["Ouvrir le carnet d'atelier", func() -> void:
		p.fermer()
		PanneauxAtelier.carnet(a)]], Interface.COULEUR_ACCENT)


static func _voitures(p: Panneau) -> void:
	var o := p.onglet("Voitures")
	p.plus_tard(o, func() -> void: _remplir_voitures(p, o))


static func _remplir_voitures(p: Panneau, o: Container) -> void:
	var liste := Catalogues.voitures()
	p.texte(o, "[b]%d modèles[/b]" % liste.size())
	for v: Dictionary in liste:
		var e: Dictionary = v.get("eng", {})
		p.carte(o, "%s %s" % [v.get("mk", ""), v.get("nom_complet", v.get("mo", ""))],
			"%s · %s · %d–%d" % [CATEGORIES.get(v.get("cat", ""), "—"), str(v.get("kind", "")), int(v.get("y0", 0)), int(v.get("y1", 0))], [
				["Moteur", "%s (%d ch, %d N·m)" % [e.get("nom", "?"), int(e.get("ch", 0)), int(e.get("nm", 0))]],
				["Boîte", "%s, %d rapports · %s" % [BOITES.get(v.get("gb", ""), str(v.get("gb", ""))), int(v.get("gears", 5)), str(Concessions.DRIVE.get(v.get("drive", ""), "—")).to_lower()]],
				["Masse · pneus", "%d kg · %s" % [int(v.get("mass", 0)), v.get("tyreR", v.get("tyre", ""))]],
				["Huile moteur", "%s l %s" % [String.num(float(v.get("huile_l", 0.0)), 1).replace(".", ","), e.get("visc", "")]],
			])


static func _pieces(p: Panneau) -> void:
	var o := p.onglet("Pièces")
	p.plus_tard(o, func() -> void: _remplir_pieces(p, o))


static func _remplir_pieces(p: Panneau, o: Container) -> void:
	var liste := Catalogues.pieces()
	p.texte(o, "[b]%d pièces[/b]. Prix de base, avant adaptation au modèle." % liste.size())
	for z: String in ZONES:
		p.texte(o, "\n[b][color=#fbb83f]%s[/color][/b]" % ZONES[z])
		for pc: Dictionary in liste:
			if pc.get("zone", "") != z:
				continue
			p.carte(o, str(pc.get("nom", pc.id)), str(pc.get("usTxt", "")), [
				["Prix", Partie.euros(float(pc.get("prix", 0)))],
				["Main-d'œuvre", "%d min · niveau %d · outil : %s" % [int(pc.get("mo", 0)), int(pc.get("niv", 1)), pc.get("outil", "")]],
			])


static func _tarifs(p: Panneau) -> void:
	var o := p.onglet("Tarifs")
	p.plus_tard(o, func() -> void: _remplir_tarifs(p, o))


static func _remplir_tarifs(p: Panneau, o: Container) -> void:
	var taux := Catalogues.taux_horaire("garage1")
	p.texte(o, "Travaux proposés aux clients, chiffrés au taux du Garage du Coin ([b]%s/h[/b])." % Partie.euros(taux))
	for t: Array in Catalogues.modeles_travaux():
		var pieces := 0.0
		var mo := 0.0
		var noms: Array[String] = []
		for id: String in t[2]:
			var pc := Catalogues.piece(id)
			pieces += float(pc.get("prix", 0))
			mo += float(pc.get("mo", 0))
			noms.append(str(pc.get("ab", id)))
		var main := mo / 60.0 * taux
		p.carte(o, str(t[1]), ", ".join(noms), [
			["Pièces", Partie.euros(pieces)],
			["Main-d'œuvre (%d min)" % int(mo), Partie.euros(main)],
			["Total", Partie.euros(pieces + main)],
		])
