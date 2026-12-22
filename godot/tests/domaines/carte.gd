extends SuiteTests
## Tests du domaine « carte » (lot 7) : lieux à la bonne place, itinéraire par les rues, repère d'objectif, touche M,
## guidage, sauvegarde.


func tests() -> Array:
	return [
		["Chaque lieu à la bonne place sur la carte", _test_lieux],
		["Itinéraire par les rues de la ville", _test_itineraire],
		["Itinéraire vers une autre région, par les routes", _test_longue_distance],
		["Repère du Garage du Coin, effacé à la première visite", _test_repere],
		["Touche M : grande carte, zoom, fermeture", _test_touche_m],
		["Guidage et sauvegarde d'un repère", _test_guidage_sauvegarde],
	]


func _carte() -> Carte:
	return Carte.instance


## Grande carte centrée sur la ville : le centre de chaque zone tombe au pixel attendu, et un clic au milieu d'une zone
## y renvoie (vers_monde).
func _test_lieux() -> Array:
	var p := _carte().ouvrir_grande_carte()
	await _images(3)
	var plan := _carte().grande
	plan.centre = Vector2.ZERO
	plan.echelle = Carte.vue_ville(plan.size)
	await _images(2)
	var erreurs: Array[String] = []
	for q in Monde.zones_ville():
		var attendu := plan.size * 0.5 + Vector2(q.x, q.z) * plan.echelle
		var px := plan.vers_ecran(Vector2(q.x, q.z))
		var retour := plan.vers_monde(px)
		if px.distance_to(attendu) > 0.5 or retour.distance_to(Vector2(q.x, q.z)) > 0.05:
			erreurs.append(q.id)
		if not Rect2(Vector2.ZERO, plan.size).has_point(px):
			erreurs.append(q.id + " hors cadre")
	var taille := plan.size
	var echelle := plan.echelle
	p.fermer()
	await _images(2)
	return [erreurs.is_empty(), "%d lieux placés sur la grande carte (%.0f × %.0f px, %.2f px/m)%s" % [Monde.zones_ville().size(), taille.x, taille.y, echelle, "" if erreurs.is_empty() else " ; écarts : " + ", ".join(erreurs)]]


func _sur_une_rue(p: Vector2) -> bool:
	for a in Monde.RX:
		if absf(p.x - a) < 0.01:
			return true
	for a in Monde.RZ:
		if absf(p.y - a) < 0.01:
			return true
	return false


func _test_itineraire() -> Array:
	var cas := [["garage1", "garage3"], ["appart", "ecole"], ["tune1", "garage7"], ["concess_rd", "pieces"]]
	var erreurs: Array[String] = []
	var details: Array[String] = []
	for c: Array in cas:
		var a: Vector2 = Monde.zone(c[0]).porte
		var b: Vector2 = Monde.zone(c[1]).porte
		var pts := Itineraire.calculer(a, b)
		if pts[0] != a or pts[pts.size() - 1] != b:
			erreurs.append("%s → %s : extrémités" % c)
		for i in range(1, pts.size() - 1):
			if not _sur_une_rue(pts[i]):
				erreurs.append("%s → %s : point %s hors des rues" % [c[0], c[1], pts[i]])
		for i in range(2, pts.size() - 1):
			var d := pts[i] - pts[i - 1]
			if absf(d.x) > 0.01 and absf(d.y) > 0.01:
				erreurs.append("%s → %s : tronçon en biais" % c)
		var l := Itineraire.longueur(pts)
		details.append("%s → %s %d m" % [c[0], c[1], roundi(l)])
		if l < a.distance_to(b) - 0.01:
			erreurs.append("%s → %s : plus court que la ligne droite" % c)
	return [erreurs.is_empty(), "itinéraires par la grille des rues : " + ", ".join(details) + ("" if erreurs.is_empty() else " ; " + "; ".join(erreurs))]


## Ville ↔ Les Pins et d'un bout à l'autre du monde : tracé continu, toujours sur une route, longueur raisonnable, coût.
func _test_longue_distance() -> Array:
	var r := Regions.instance.reseau
	var cas := {
		"Garage du Coin → Garage des Pins": [Monde.zone("garage1").porte, Monde.zone("garage8").porte],
		"Garage des Pins → Garage du Coin": [Monde.zone("garage8").porte, Monde.zone("garage1").porte],
		"Station des Pins → Centre commercial": [Monde.zone("station_pins").porte, Monde.zone("cc_pins").porte],
		"Port-Neuf → Valcombe": [Vector2(1300, 430), Vector2(-900, 432)],
	}
	var erreurs: Array[String] = []
	var details: Array[String] = []
	Itineraire.calculer(Vector2(0, 400), Vector2(0, 1300))   # construit le graphe, hors mesure
	for nom: String in cas:
		var a: Vector2 = cas[nom][0]
		var b: Vector2 = cas[nom][1]
		var t0 := Time.get_ticks_usec()
		var pts := Itineraire.calculer(a, b)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var l := Itineraire.longueur(pts)
		details.append("%s %d m (%.1f ms)" % [nom, roundi(l), ms])
		if pts[0] != a or pts[pts.size() - 1] != b:
			erreurs.append(nom + " : extrémités")
		if l < a.distance_to(b) - 0.1 or l > a.distance_to(b) * 2.6 + 100.0:
			erreurs.append("%s : longueur %d m" % [nom, roundi(l)])
		# entre le premier et le dernier point (hors route : devant une porte), chaque pas de 5 m est sur une route
		var milieu := Chemin.new(pts.slice(1, pts.size() - 1))
		var s := 0.0
		while s < milieu.longueur:
			var p := milieu.point(s)
			var dans_ville := Itineraire.en_ville(p) and p.distance_to(Itineraire.sur_rue(p)) < 0.5
			if not dans_ville and r.plus_proche(p.x, p.y, 4.0).is_empty():
				erreurs.append("%s : hors des routes en (%.0f, %.0f)" % [nom, p.x, p.y])
				break
			s += 5.0
	return [erreurs.is_empty(), "; ".join(details) + ("" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs))]


func _test_repere() -> Array:
	var c := _carte()
	var initial: bool = c.cible is String and c.cible == "garage1"
	await _images(5)
	var faisceau_visible := c.faisceau.visible
	var guidage := c.guide.visible and c.lbl_guide.text.begins_with("Garage du Coin")
	await _appuyer("voiture")
	jeu.pieton.placer(Vector3(-72.0, 0, 22.0), 0.0)
	await _images(30)
	var efface := c.cible == null and not c.guide.visible
	await _images(3)
	return [initial and faisceau_visible and guidage and efface and not c.faisceau.visible, "repère initial sur le Garage du Coin : %s ; faisceau : %s ; guidage « %s » ; effacé dans le garage : %s" % [initial, faisceau_visible, c.lbl_guide.text, efface]]


func _test_touche_m() -> Array:
	await _evenement_action("carte")
	await _images(3)
	var p: Variant = Interface.panneau_actif()
	var ouverte: bool = p is Panneau and (p as Panneau).titre == "Carte"
	var bloque := Interface.bloque_le_jeu()
	var plan := _carte().grande
	var avant := plan.echelle
	plan.zoomer(1.0 / 1.3)
	var apres := plan.echelle
	var zoom_ok := apres > avant
	await _evenement_action("carte")
	await _images(3)
	var fermee := Interface.panneau_actif() == null
	return [ouverte and bloque and zoom_ok and fermee, "M ouvre la carte : %s ; jeu bloqué : %s ; zoom : %.2f → %.2f px/m ; M la referme : %s" % [ouverte, bloque, avant, apres, fermee]]


func _test_guidage_sauvegarde() -> Array:
	var c := _carte()
	c.definir_repere("garage3")
	await _images(5)
	var p := c.position_joueur()
	var texte := c.lbl_guide.text
	var l := Itineraire.longueur(c.itineraire())
	var ok_guidage := texte.begins_with("Maison Aurèle") and c.itineraire().size() >= 3 and l >= p.distance_to(Monde.zone("garage3").porte)
	c.definir_repere(Vector3(12.0, 0, -40.0), "Livraison")
	var d := c.ecrire()
	c.definir_repere(null)
	c.lire(d)
	var r := c.repere_position()
	var ok_sauvegarde := r.distance_to(Vector2(12, -40)) < 0.01 and c.nom_repere() == "Livraison"
	c.lire({})
	var neuf: bool = c.cible is String and c.cible == "garage1"
	return [ok_guidage and ok_sauvegarde and neuf, "guidage « %s » (itinéraire %d points, %d m) ; repère relu (%.0f, %.0f) « %s » ; nouvelle partie → Garage du Coin : %s" % [texte, c.itineraire().size(), roundi(l), r.x, r.y, c.nom_repere(), neuf]]
