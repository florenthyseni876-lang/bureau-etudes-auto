extends PlansCaptures
## Vues de l'atelier : garage, client au comptoir, vidange par les gestes, et les panneaux du système de travaux
## (devis, point de la voiture, facture, voiture rendue, étagère, ordinateur, carnet, guide).


func plans() -> Dictionary:
	return {
		"garage_interieur": [10.0 * 60, _plan_garage_interieur],
		"pont_leve": [10.0 * 60, _plan_pont_leve],
		"atelier_client_comptoir": [9.0 * 60, _plan_client_comptoir],
		"comptoir_entier": [14.0 * 60, _plan_comptoir_court.bind(false)],
		"comptoir_court": [14.0 * 60, _plan_comptoir_court.bind(true)],
		"touches_entieres": [14.0 * 60, _plan_touches.bind(false)],
		"touches_courtes": [14.0 * 60, _plan_touches.bind(true)],
		"atelier_devis": [9.0 * 60, _plan_devis],
		"atelier_devis_rupture": [9.0 * 60, _plan_devis_rupture],
		"atelier_vidange_pont": [10.5 * 60, _plan_vidange],
		"atelier_remplissage": [11.0 * 60, _plan_remplissage],
		"atelier_panneau_roues": [11.0 * 60, _plan_panneau_roues],
		"atelier_facture": [11.5 * 60, _plan_facture],
		"atelier_voiture_rendue": [11.5 * 60, _plan_voiture_rendue],
		"atelier_etagere": [14.0 * 60, _plan_etagere],
		"atelier_ordinateur": [14.0 * 60, _plan_ordinateur],
		"atelier_carnet": [15.0 * 60, _plan_carnet],
		"atelier_guide": [15.0 * 60, _plan_guide],
		"atelier_guide_niveau2": [15.0 * 60, _plan_guide_onglet.bind("Niveau 2")],
		"atelier_guide_diagnostic": [15.0 * 60, _plan_guide_onglet.bind("Diagnostic")],
		"atelier_guide_metier": [15.0 * 60, _plan_guide_onglet.bind("Métier")],
		"atelier_guide_freins": [15.0 * 60, _plan_pas_a_pas.bind("frein_av")],
		"atelier_guide_vidange": [15.0 * 60, _plan_pas_a_pas.bind("vidange")],
		"compartiment_alternateur": [11.0 * 60, _plan_piece_deposee.bind("alt", "alternateur", 0)],
		"compartiment_alternateur_depose": [11.0 * 60, _plan_piece_deposee.bind("alt", "alternateur", 1)],
		"compartiment_alternateur_neuf": [11.0 * 60, _plan_piece_deposee.bind("alt", "alternateur", 2)],
		"compartiment_pieces": [11.0 * 60, _plan_pieces_vraies],
		"compartiment_batterie": [11.0 * 60, _plan_piece_deposee.bind("batterie", "batterie", 0)],
		"compartiment_batterie_deposee": [11.0 * 60, _plan_piece_deposee.bind("batterie", "batterie", 1)],
		"compartiment_batterie_neuve": [11.0 * 60, _plan_piece_deposee.bind("batterie", "batterie", 2)],
		"atelier_catalogue": [14.0 * 60, _plan_catalogue],
		"atelier_continu": [11.0 * 60, _plan_continu],
	}


func _pont() -> PontElevateur:
	return jeu.garage.pont


func _cap_pont() -> float:
	return float((Garage as Script).get_script_constant_map().get("CAP_PONT", PI))


## Un client (voiture du catalogue) dont le travail est accepté ; la voiture est sur le pont.
func _client_sur_pont(options: Dictionary, leve: bool) -> Dictionary:
	var a := jeu.atelier
	Interface.fermer_tout()
	var o := a.faire_venir_client(true, options)
	await _attendre(2)
	a.accepter(o)
	a.client.global_position = a.garages["garage1"].attente_client
	a.client.chemin.clear()
	var v := a.voiture_de(o)
	v.placer(_pont().global_position, _cap_pont())
	await _attendre(2)
	if leve:
		_pont().regler_hauteur(PontElevateur.HAUT, v)
	return o


## À pied dans le garage : la voiture du joueur sur le pont (en bas), établi, étagère.
func _plan_garage_interieur() -> void:
	Interface.fermer_tout()
	jeu.atelier.poser_au_sol(_pont())
	jeu.voiture.placer(_pont().global_position, _cap_pont())
	await _attendre(2)
	jeu.descendre()
	# près de la porte, regard vers le fond de l'atelier (repère du garage du lot monde : v croît vers le fond)
	var g := jeu.garage
	var fond := (g.W(0, 1) - g.W(0, 0)).normalized()
	var cote := Vector3(fond.z, 0, -fond.x)
	var p := _pont().global_position - fond * 6.5 + cote * 2.5
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	jeu.pieton.regarder(_pont().global_position + fond * 4.0 - cote * 2.0 + Vector3(0, 1.2, 0))


## Pont levé, voiture en l'air, le joueur à côté de la colonne, regard vers le dessous de caisse.
func _plan_pont_leve() -> void:
	Interface.fermer_tout()
	jeu.voiture.placer(_pont().global_position, _cap_pont())
	await _attendre(2)
	jeu.descendre()
	_pont().regler_hauteur(PontElevateur.HAUT, jeu.voiture)
	jeu.pieton.placer(_pont().global_position + Vector3(3.1, 0, 1.9), PI)
	jeu.pieton.regarder(_pont().commande.global_position)


## Le client attend au comptoir ; le joueur le vise : « E Accueillir… ».
func _plan_client_comptoir() -> void:
	var a := jeu.atelier
	a.faire_venir_client(true, {"tpl": "frein_av", "mdl": "p308"})
	await _attendre(2)
	a.client.global_position = jeu.garage.place_client
	a.client.chemin.clear()
	jeu.voiture.placer(Vector3(10.0, 0, Ville.VOIE), PI * 0.5)
	await _a_pied()
	# derrière le comptoir, face au client
	var c := jeu.garage.comptoir.global_position
	var vers_employe := Vector3(c.x - jeu.garage.place_client.x, 0, c.z - jeu.garage.place_client.z).normalized()
	var p := c + vers_employe * 1.3
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	jeu.pieton.regarder(jeu.garage.place_client + Vector3(0, 1.45, 0))


## Le panneau du comptoir : la demande du client et le devis.
func _plan_devis() -> void:
	var a := jeu.atelier
	if a.ordres.is_empty():
		await _plan_client_comptoir()
		await _attendre(2)
	PanneauxAtelier.comptoir(a, "garage1")


## Pont levé, bac sous le carter, bouchon dévissé : l'huile coule ; le joueur vise le filtre.
func _plan_vidange() -> void:
	var a := jeu.atelier
	var o: Dictionary = await _client_sur_pont({"tpl": "vidange", "mdl": "clio4"}, true)
	a.e.fournitures = true
	a.e.bac = "pose"
	a.e.bouchon = "retire"
	a.e.coule = true
	a.e.vidange = 0.25
	await _a_pied()
	await _attendre(4)
	var pv: Node3D = (a.gestes_de(o) as GestesVidange).point("vidange")
	var cote := a.voiture_de(o).global_transform.basis.x
	var arriere := -a.voiture_de(o).global_transform.basis.z
	var p := pv.global_position + cote * 0.6 + arriere * 2.6
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	await _attendre(2)
	jeu.pieton.regarder(Vector3(pv.global_position.x, 1.05, pv.global_position.z))


## Capot ouvert, on verse l'huile : la jauge de remplissage monte.
func _plan_remplissage() -> void:
	var a := jeu.atelier
	var o := a.ordre_courant()
	if o.is_empty() or not (a.gestes_de(o) is GestesVidange):
		o = await _client_sur_pont({"tpl": "vidange", "mdl": "clio4"}, false)
	jeu.atelier.poser_au_sol(_pont())
	o.st.capot = 1
	a.e.merge({"fournitures": true, "bac": "range", "bac_vide": true, "bouchon": "serre", "coule": false, "vidange": 1.0, "filtre": "neuf", "remplissage_ouvert": true, "entonnoir": true, "verse": 2.6}, true)
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	await _a_pied()
	await _attendre(12)
	var pr: Node3D = (a.gestes_de(o) as GestesVidange).point("remplissage")
	var avant := a.voiture_de(o).global_transform.basis.z
	var p := pr.global_position + avant * 2.0 + a.voiture_de(o).global_transform.basis.x * 0.6
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	await _attendre(2)
	jeu.pieton.regarder(pr.global_position)
	await _attendre(3)
	Input.action_press("interagir")
	await _attendre(3)


## Panneau des roues avant (menus de js/41) : plaquettes démontées, pièce neuve à monter.
func _plan_panneau_roues() -> void:
	Input.action_release("interagir")
	var a := jeu.atelier
	a.xp["freinage"] = 60.0
	a.gestes_detailles = false
	var o: Dictionary = await _client_sur_pont({"tpl": "frein_av", "mdl": "p308"}, true)
	await _attendre(4)
	o.st.av = 1
	o.insp["disq_av"] = 1
	a.xp["freinage"] = 210.0
	a.demonter(o, "plaq_av")
	a.prendre_etagere("garage1", "plaq_av")
	await _a_pied()
	jeu.pieton.placer(_pont().global_position + Vector3(2.4, 0, -1.2), 0.0)
	jeu.pieton.regarder(a.voiture_de(o).global_position + Vector3(0, 1.4, 0))
	await _attendre(3)
	PanneauxAtelier.point(a, o, "av")


## Rendre la voiture : la facture avant de rendre les clés.
func _plan_facture() -> void:
	var a := jeu.atelier
	a.gestes_detailles = false
	Interface.fermer_tout()
	var o := a.faire_venir_client(true, {"tpl": "revision", "mdl": "golf7", "rend": false})
	await _attendre(2)
	a.accepter(o)
	for id: String in o.ordre:
		o.done[id] = 1
	o.promis = 1e9
	await _a_pied()
	jeu.pieton.placer(jeu.garage.comptoir.global_position + Vector3(0, -jeu.garage.comptoir.global_position.y, 1.6), PI)
	jeu.pieton.regarder(jeu.garage.comptoir.global_position)
	await _attendre(3)
	PanneauxAtelier.rendre(a, o)


## Voiture rendue : note, facture, part du joueur, pourboire, réputation, expérience.
func _plan_voiture_rendue() -> void:
	var a := jeu.atelier
	var p := Interface.panneau_actif() as Panneau
	if p and p.appuyer("Rendre les clés"):
		return
	await _plan_facture()
	await _attendre(2)
	(Interface.panneau_actif() as Panneau).appuyer("Rendre les clés")


## L'étagère : pièces des ordres en cours, stock réel.
func _plan_etagere() -> void:
	var a := jeu.atelier
	Interface.fermer_tout()
	var o := a.faire_venir_client(true, {"tpl": "rev_c", "mdl": "megane3"})
	await _attendre(2)
	a.accepter(o)
	a.stock.prendre("garage1", "liquide_frein", a.stock.qte("garage1", "liquide_frein"))
	await _a_pied()
	jeu.pieton.placer(jeu.garage.etagere.global_position + Vector3(0, -jeu.garage.etagere.global_position.y, 1.6), PI)
	jeu.pieton.regarder(jeu.garage.etagere.global_position)
	await _attendre(3)
	PanneauxAtelier.etagere(a, "garage1")


## L'ordinateur du bureau : commande en ligne (panier, livraison demain à 9 h).
func _plan_ordinateur() -> void:
	var a := jeu.atelier
	Interface.fermer_tout()
	a.stock.commander("garage1", {"courroie_dist": 1}, "next", "emp", a.t_abs())
	PanneauxAtelier.ordinateur(a, "garage1", {"disq_av": 2, "amort": 1}, "next")


## Le carnet d'atelier : ordres en cours, expérience, historique.
func _plan_carnet() -> void:
	var a := jeu.atelier
	Interface.fermer_tout()
	a.xp = {"entretien": 130.0, "freinage": 60.0, "liaison": 20.0}
	a.hist = [{"jour": 1, "client": "Mme Garnier", "voiture": "Rivancel Thalie IV 1.5 diesel 90", "facture": 92.72, "pay": 22.0, "note": 5},
		{"jour": 1, "client": "M. Roux", "voiture": "Montbel 28 1.2 essence 82", "facture": 95.22, "pay": 25.0, "note": 4}]
	a.stats = {"rendues": 2, "note": 9, "gain": 47.0}
	a.reputation = 4.8
	PanneauxAtelier.carnet(a).choisir_onglet(1)


## Le guide du mécanicien.
func _plan_guide() -> void:
	Interface.fermer_tout()
	GuideAtelier.ouvrir(jeu.atelier)


## Le mode automatique continu à l'œuvre : deux voitures, le mécanicien au milieu des gestes de la première.
func _plan_continu() -> void:
	Interface.fermer_tout()
	var a := jeu.atelier
	a.arrivees_automatiques = false
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	if jeu.mode == "volant":
		jeu.descendre()
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
	for tpl: String in ["plaq_av", "vidange"]:
		var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": "golf7"}, "garage1")
		for id: String in o.ordre:
			a.stock.ajouter("garage1", id, 1)
	var t := TravailContinu.de(jeu)
	var r := t.continu()
	if r != "":
		push_error(r)
		return
	for i in 1500:
		await get_tree().physics_frame
		if t.gestes >= 9:
			break
	t.set_process(false)
	await _attendre(16)          # mécanicien figé : la photo le montre au travail


func _plan_catalogue() -> void:
	Interface.fermer_tout()
	PanneauxAtelier.ordinateur(jeu.atelier, "garage1", {"huile": 6, "filtre_huile": 5}).montrer_onglet("Pièces courantes")
	await _attendre(4)


func _plan_guide_onglet(nom: String) -> void:
	Interface.fermer_tout()
	GuideAtelier.ouvrir(jeu.atelier).montrer_onglet(nom)
	await _attendre(4)


func _plan_pas_a_pas(tpl: String) -> void:
	Interface.fermer_tout()
	var t := ReglesAtelier.modele_travaux(tpl)
	GuideTravaux.ouvrir(jeu.atelier, str(t[1]), t[2])
	await _attendre(4)


## Comptoir : la pièce manque au stock, dit avant d'accepter.
func _plan_devis_rupture() -> void:
	var a := jeu.atelier
	Interface.fermer_tout()
	for id: String in ["huile", "filtre_huile"]:
		while a.stock.qte("garage1", id) > 0:
			a.stock.prendre("garage1", id)
	var o := a.faire_venir_client(true, {"tpl": "vidange", "mdl": "clio5"})
	await _attendre(2)
	o.etat = "accueil"
	await _a_pied()
	PanneauxAtelier.comptoir(a, "garage1")
	await _attendre(4)


## La pièce des gestes dans le compartiment détaillé : en place (0), déposée (1), neuve posée (2).
func _plan_piece_deposee(tpl: String, id: String, etat: int) -> void:
	Interface.fermer_tout()
	var a := jeu.atelier
	a._vider()
	a.arrivees_automatiques = false
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	if jeu.mode == "volant":
		jeu.descendre()
	await _attendre(2)
	var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": "golf7"}, "garage1")
	a.accepter(o)
	var pt: PontElevateur = (a.garages["garage1"] as GarageAtelier).ponts[0]
	var v := a.voiture_de(o)
	v.placer(pt.global_position, pt.global_rotation.y)
	o.st.capot = 1
	await _attendre(3)
	for f: GestesTravail in a.familles_de(o):
		if f is GestesPieces:
			var s: Dictionary = (f as GestesPieces).e.s[id]
			s.x = etat
			for k in (s.f as Array).size():
				s.f[k] = 1 if etat != 1 else 0
	var c := v.carrosserie
	var p := c.suspendu.to_global(c.ancre("alternator" if id == "alternateur" else "battery"))
	var b := v.global_transform.basis
	jeu.pieton.placer(p * Vector3(1, 0, 1) + b.z * (0.75 if id == "alternateur" else 0.95) + b.x * (0.35 if id == "alternateur" else -0.1), 0.0)
	for k in 120:
		await _attendre(1)
		if c._baie_detaillee and c._baie_detaillee.prete():
			break
	jeu.pieton.regarder(p)
	await _attendre(20)


## Les sept autres pièces des gestes prises dans le compartiment détaillé : une ligne par pièce ; en place, déposée, neuve posée.
func _plan_pieces_vraies() -> void:
	const PIECES := {"demarreur": "starter", "turbo": "turbo", "vanne_egr": "egr", "thermostat": "thermo", "pompe_eau": "wpump", "filtre_gazole": "fuelFilter", "debitmetre": "maf"}
	Interface.fermer_tout()
	var a := jeu.atelier
	a._vider()
	a.arrivees_automatiques = false
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	if jeu.mode == "volant":
		jeu.descendre()
	await _attendre(2)
	var o := a.faire_venir_client(true, {"tpl": "egr", "mdl": "golf7"}, "garage1")
	o.ordre = PIECES.keys()
	a.accepter(o)
	var pt: PontElevateur = (a.garages["garage1"] as GarageAtelier).ponts[0]
	var v := a.voiture_de(o)
	v.placer(pt.global_position, pt.global_rotation.y)
	o.st.capot = 1
	var c := v.carrosserie
	for k in 160:
		await _attendre(1)
		if c._baie_detaillee and c._baie_detaillee.prete():
			break
	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.02
	jeu.add_child(cam)
	cam.make_current()
	for n: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	var planche := Image.create(1440, 270 * PIECES.size(), false, Image.FORMAT_RGB8)
	var b := v.global_transform.basis
	var ligne := 0
	for id: String in PIECES:
		var p := c.suspendu.to_global(c.ancre(PIECES[id]))
		for etat in 3:
			for f: GestesTravail in a.familles_de(o):
				if f is GestesPieces and (f as GestesPieces).e.s.has(id):
					var s: Dictionary = (f as GestesPieces).e.s[id]
					s.x = etat
					for k in (s.f as Array).size():
						s.f[k] = 1 if etat != 1 else 0
			cam.global_position = p + b.y * 0.62 + b.z * 0.34 + b.x * 0.12
			cam.look_at(p)
			await _attendre(12)
			await RenderingServer.frame_post_draw
			var im := jeu.get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(etat * 480, ligne * 270))
		ligne += 1
	planche.save_png("res://captures/compartiment_pieces_planche.png")


## Le comptoir d'un apprenti, une voiture finie et un client en attente : première visite, puis les suivantes.
func _plan_comptoir_court(court: bool) -> void:
	Interface.fermer_tout()
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	car.embaucher("apprenti")
	car.c.stats.jobs = 2
	a.stats.rendues = 2
	if a.ordres.is_empty():
		a.accepter(a.faire_venir_client(true, {"tpl": "vidange", "mdl": "golf7"}, "garage1"))
	a.file = [{"client": "Mme Vidal", "ot": a.t_ouvert() - 40.0, "zone": "garage1"}]
	car.c.erase("poste_dit")
	if court:
		PanneauxAtelier.comptoir(a, "garage1")
		Interface.fermer_tout()
		car.c.stats.jobs = 3
		a.stats.rendues = 3
	PanneauxAtelier.comptoir(a, "garage1")
	await _attendre(12)


## La ligne des touches dans la cour : au premier jour, puis quand le joueur sait marcher, agir et monter.
func _plan_touches(court: bool) -> void:
	Interface.fermer_tout()
	Reglages.touches_sues = PackedStringArray(["pieton:marcher", "pieton:agir", "pieton:monter"] if court else [])
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.camera.changer_mode("pieton")
	jeu.pieton.placer(Vector3(-80.0, 0, 2.0), 0.0)
	await _attendre(12)
