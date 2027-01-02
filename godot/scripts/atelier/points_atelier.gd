class_name PointsAtelier
extends RefCounted
## Points d'interaction de l'atelier (viser + E), comme les points de js/41 regPoints : comptoir, étagère, établi,
## ordinateur de chaque garage ; capot, habitacle, dessous et roues de chaque voiture cliente. Ils ouvrent les panneaux
## de PanneauxAtelier. Noms : « atelier:<garage>:<point> » et « atelier:<ordre>:<point> ».


static func points_du_garage(a: Atelier, g: GarageAtelier, avec_comptoir: bool = true) -> void:
	var inter := a.jeu.interactions
	var z := g.id
	var accueil := func() -> Dictionary:
		for o: Dictionary in a.ordres_de(z):
			if o.get("etat", "") == "accueil":
				return o
		return {}
	var a_rendre := func() -> Dictionary:
		for o: Dictionary in a.ordres_de(z):
			if o.get("etat", "") == "travail" and Diagnostic.trouvee(o) and a.pret_a_rendre(o) == "" and a.manque(o) == "":
				return o
		return {}
	# ── comptoir : accueillir, rendre, voir les ordres et la file d'attente ──
	var i_comptoir := Interactif.creer("atelier:%s:comptoir" % z, g.comptoir, func() -> String:
		var o: Dictionary = accueil.call()
		if not o.is_empty():
			return "Accueillir %s : %s" % [o.client, a.demande(o)]
		o = a_rendre.call()
		if not o.is_empty():
			return "Rendre la %s à %s" % [a.nom_voiture(o), o.client]
		for x: Dictionary in a.ordres_de(z):
			if x.get("etat", "") == "arrivee":
				return "Comptoir : un client arrive…"
		var deposees := a.ordres_de(z).filter(func(x: Dictionary) -> bool: return x.get("etat", "") == "depot").size()
		if deposees > 0:
			return "Comptoir : une voiture déposée, sa clé vous attend" if deposees == 1 else "Comptoir : %d voitures déposées, leurs clés vous attendent" % deposees
		return "Comptoir : clients et voitures en cours" if a.zone_emploi() != "" else "Comptoir d'accueil", func() -> void:
		PanneauxAtelier.comptoir(a, z))
	i_comptoir.raison = func() -> String:
		var o: Dictionary = accueil.call()
		if not o.is_empty():
			var s: Dictionary = a._scene.get(o.id, {})
			if s.get("client") and (s.client as Personnage).en_marche() and (s.client as Personnage).global_position.distance_to(g.place_client) > 4.0:      # entré : on peut lui parler
				return "Le client arrive au comptoir…"
		return ""
	i_comptoir.rayon = 0.6
	i_comptoir.portee = 3.0
	if avec_comptoir:
		inter.ajouter(i_comptoir)
	# ── étagère : le stock du garage ──
	if g.etagere:
		var i_etagere := Interactif.creer("atelier:%s:etagere" % z, g.etagere, func() -> String:
			var b := a.besoins(z)
			var n: int = (b[0] as Array).size()
			return "Étagère : %d pièce(s) à prendre pour vos voitures" % n if n > 0 else "Étagère de pièces (%d/%d en stock)" % [a.stock.total(z), a.stock.capacite(z)], func() -> void:
			PanneauxAtelier.etagere(a, z))
		i_etagere.visible = func() -> bool: return a.zone_travail() == z or a.payeur(z) != "" or Partie.invite and a.ordres_de(z).any(func(o: Dictionary) -> bool: return o.has("depot"))
		i_etagere.rayon = 0.7
		inter.ajouter(i_etagere)
	# ── établi : inventaire, outils, carnet, ferraille ──
	if g.etabli:
		var i_etabli := Interactif.creer("atelier:%s:etabli" % z, g.etabli, "Établi : inventaire, outils, carnet, guide", func() -> void:
			PanneauxAtelier.etabli(a, z))
		i_etabli.visible = func() -> bool: return a.zone_travail() == z or a.payeur(z) == "biz" or Partie.invite and a.ordres_de(z).any(func(o: Dictionary) -> bool: return o.has("depot"))
		i_etabli.rayon = 0.6
		inter.ajouter(i_etabli)
	# ── ordinateur du bureau : commandes Pièces Auto Express ──
	if g.ordinateur:
		var i_pc := Interactif.creer("atelier:%s:ordinateur" % z, g.ordinateur, "Ordinateur du bureau", func() -> void:
			if Partie.invite or not (a.bureau.is_valid() and bool(a.bureau.call(z))):   # garage à soi : menu du patron (lot carrière)
				PanneauxAtelier.ordinateur(a, z, PanneauxAtelier.panier_utile(a, z)))
		i_pc.raison = func() -> String: return "" if a.payeur(z) != "" or (a.garage_a_soi.is_valid() and bool(a.garage_a_soi.call(z))) else "Cet ordinateur est réservé au personnel du garage."
		i_pc.rayon = 0.3
		inter.ajouter(i_pc)


## Points sur la voiture d'un client : capot, habitacle (portière conducteur), dessous (pont levé), roues avant et arrière.
static func points_de_voiture(a: Atelier, o: Dictionary, v: Voiture) -> void:
	var c := v.carrosserie
	var inter := a.jeu.interactions
	var en_travail := func() -> bool: return o.get("etat", "") == "travail" and not v.pilote
	var mk := func(nom: String, parent: Node3D, pos: Vector3) -> Node3D:
		var n := Node3D.new()
		n.name = "PointAtelier_" + nom
		n.position = pos
		parent.add_child(n)
		return n
	var nom := func(k: String) -> String: return "atelier:%s:%s" % [o.id, k]
	# capot : E l'ouvre ; ouvert, E montre les pièces sous le capot ; travail fini, E le referme
	var fini := func() -> bool: return PremierClient.travail_fait(a, o)
	var p_capot: Node3D = mk.call("capot", c.suspendu, c.points.capot + Vector3(0, 0.05, 0.05))
	var i_capot := Interactif.creer(nom.call("capot"), p_capot, func() -> String:
		if int(o.st.capot) != 1:
			return "Ouvrir le capot"
		return "Fermer le capot" if fini.call() else "Capot · %s : pièces sous le capot" % a.nom_voiture(o), func() -> void:
		if int(o.st.capot) == 1 and not fini.call():
			PanneauxAtelier.point(a, o, "capot")
		else:
			a.basculer_capot(o))
	i_capot.visible = func() -> bool: return en_travail.call() and not a.leve(o)
	i_capot.rayon = 0.45
	i_capot.fenetre = func() -> bool: return int(o.st.capot) == 1 and not fini.call()
	inter.ajouter(i_capot)
	# habitacle : pièces de l'habitacle, valise, travail automatique, rendre la voiture
	var p_cab: Node3D = mk.call("habitacle", c.suspendu, Vector3(c.W * 0.5 + 0.02, 0.95, 0.15))
	var i_cab := Interactif.creer(nom.call("habitacle"), p_cab, func() -> String:
		return "Habitacle : pièces, diagnostic, rendre la voiture", func() -> void:
		PanneauxAtelier.point(a, o, "cabine"))
	i_cab.visible = en_travail
	i_cab.rayon = 0.4
	i_cab.fenetre = func() -> bool: return true
	inter.ajouter(i_cab)
	# dessous : seulement pont levé
	# vers l'arrière : il ne prend pas la visée des gestes du carter et du filtre, à l'avant
	var p_dessous: Node3D = mk.call("dessous", c.suspendu, Vector3(0, 0.2, -c.WB * 0.3))
	var i_dessous := Interactif.creer(nom.call("dessous"), p_dessous, func() -> String:
		return "Dessous · %s" % a.nom_voiture(o), func() -> void:
		PanneauxAtelier.point(a, o, "dessous"))
	i_dessous.visible = func() -> bool: return en_travail.call() and a.leve(o)
	i_dessous.rayon = 0.35
	i_dessous.fenetre = func() -> bool: return true
	i_dessous.portee = 3.0
	inter.ajouter(i_dessous)
	# roues : déposer, reposer, freins et suspension
	for ax: String in ["av", "ar"]:
		var roue: Node3D = c.roues[0 if ax == "av" else 2]
		var p_roue: Node3D = mk.call("roue_" + ax, c, roue.position + Vector3(0.14, 0.1, 0))
		var i_roue := Interactif.creer(nom.call("roue_" + ax), p_roue, func() -> String:
			return "Roues %s · %s" % ["avant" if ax == "av" else "arrière", a.nom_voiture(o)], func() -> void:
			PanneauxAtelier.point(a, o, ax))
		i_roue.visible = en_travail
		i_roue.rayon = 0.35
		i_roue.fenetre = func() -> bool: return true
		i_roue.portee = 3.0
		inter.ajouter(i_roue)
