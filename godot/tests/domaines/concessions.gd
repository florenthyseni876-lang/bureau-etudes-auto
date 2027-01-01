extends SuiteTests
## Concessions en vrai (scripts/carriere/vitrines.gd, js/45k §3 à §6) : voitures neuves exposées, vendeur, voitures à viser, guidage.
## Les prix, catalogues, achats et essais sont testés dans carriere.gd.

func tests() -> Array:
	return [
		["Voitures neuves exposées : les modèles du web, posés sans gêner, avec leur prix", _test_exposees],
		["Vendeur : il salue, accueille, et on lui parle", _test_vendeur],
		["Halls meublés : affiches des modèles, salon, prix lisibles, passage libre de la porte au bureau et aux voitures", _test_halls],
		["Viser une voiture neuve ou une occasion ouvre le bon onglet", _test_viser],
		["Carte : clic sur un lieu, liste des concessions, itinéraire", _test_guidage],
	]


func _vitrines() -> Vitrines:
	if jeu.mode == "volant":
		jeu.descendre()
	return jeu.get_node("Vitrines") as Vitrines


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _concession(id: String) -> Concession:
	return (jeu.get_meta("carriere") as Carriere)._concession_monde(id) as Concession


func _point(nom: String) -> Interactif:
	for i: Interactif in jeu.interactions.liste:
		if i.nom == nom:
			return i
	return null


func _test_exposees() -> Array:
	var v := _vitrines()
	for i in 20000:
		# une concession de région peut être en chantier : on attend qu'elle soit finie pour compter
		if v.tout_pose() and Vitrines.VITRINES.keys().all(func(id: String) -> bool: return _concession(id) == null or _concession(id).construit):
			break
		await _images(1)
	var ecarts: Array[String] = []
	var n := 0
	for id: String in Vitrines.VITRINES:
		var cm := _concession(id)
		if cm == null:
			continue        # région pas encore construite
		var voulues: Array = (Vitrines.neuves(id, "hall") + Vitrines.neuves(id, "expo")).map(func(x: Array) -> String: return "Neuve_" + str(x[0]))
		var vues: Array[Carrosserie] = []
		for c in cm.get_children():
			if c is Carrosserie and c.name.begins_with("Neuve_"):
				vues.append(c)
		n += vues.size()
		if vues.size() != voulues.size():
			ecarts.append("%s : %d voitures sur %d" % [id, vues.size(), voulues.size()])
		for a in vues.size():
			for b in range(a + 1, vues.size()):
				if vues[a].position.distance_to(vues[b].position) < 2.4:
					ecarts.append("%s : %s et %s se touchent" % [id, vues[a].name, vues[b].name])
	for id: String in Vitrines.VITRINES:
		for x: Array in Vitrines.neuves(id, "hall") + Vitrines.neuves(id, "expo"):
			if not Concessions.catalogue(id).any(func(o: Dictionary) -> bool: return o.model == x[0]):
				ecarts.append("%s expose %s sans le vendre" % [id, x[0]])
	return [ecarts.is_empty() and n >= 14, "%d voitures neuves en place en ville ; écarts : %s" % [n, "aucun" if ecarts.is_empty() else ", ".join(ecarts.slice(0, 8))]]


func _test_vendeur() -> Array:
	var v := _vitrines()
	var cm := _concession("concess_rd")
	var x: Dictionary = v._vendeurs["concess_rd"]
	var devant := -cm.global_transform.basis.z
	jeu.pieton.placer(cm.vendeur + devant * 12.0, 0.0)
	await _images(60)
	var salue: bool = x.perso.fait_signe()
	var face: bool = (x.perso as Node3D).global_transform.basis.z.normalized().dot(devant) > 0.95      # la concession est tournée : il nous regarde quand même
	jeu.pieton.placer(cm.vendeur + devant * 5.0, 0.0)
	await _images(40)
	var accueil: bool = Interface.notifications_visibles().any(func(t: String) -> bool: return "bienvenue chez" in t)
	await _viser(_point("concession:concess_rd:vendeur").noeud, 1.6, devant)
	var vise := _nom_cible()
	await _appuyer("interagir")
	await _images(2)
	var ouvert := _panneau() != null and _panneau().boutons().any(func(b: Button) -> bool: return b.text == "Essai")
	Interface.fermer_tout()
	# après 19 h, il rentre : pas sous nos yeux, mais dès qu'on s'est éloigné ; on ne peut plus lui parler
	Interface.fermer_tout()
	Partie.minute = 19.5 * 60.0
	jeu.pieton.placer(cm.vendeur + devant * 9.0, 0.0)
	await _images(40)
	var reste: bool = x.perso.visible
	jeu.pieton.placer(cm.vendeur + devant * 24.0, 0.0)
	await _images(40)
	var parti: bool = not x.perso.visible and not _point("concession:concess_rd:vendeur").visible.call()
	return [reste and parti and salue and face and accueil and vise == "concession:concess_rd:vendeur" and ouvert, "rentre après 19 h, hors de vue %s ; " % (reste and parti) + "salue de loin %s ; tourné vers nous %s ; accueil %s ; visé : %s ; panneau ouvert %s" % [salue, face, accueil, vise, ouvert]]


func _test_viser() -> Array:
	var v := _vitrines()
	Partie.jour = 4
	v.carriere.maj_parkings(true)
	while not v.carriere._a_exposer.is_empty():          # posées une fois leur modèle calculé
		await _images(1)
	var j: Array[String] = []
	var i := _point("concession:concess_rd:neuf0")
	var avant := -_concession("concess_rd").global_transform.basis.z
	await _viser(i.noeud, 1.5, avant)
	await _appuyer("interagir")
	await _images(2)
	var neuf := _panneau() != null and _panneau().onglet_courant() == 0
	j.append(i.texte())
	Interface.fermer_tout()
	await _images(2)
	var occ := false
	for k in 8:
		var q := _point("concession:concess_rd:occ%d" % k)
		if q and q.est_visible():
			await _viser(q.noeud, 1.5, avant)
			var vise := _nom_cible() == q.nom
			await _appuyer("interagir")
			await _images(2)
			occ = _panneau() != null and _panneau().onglet_courant() == 1 and vise
			j.append(q.texte())
			break
	Interface.fermer_tout()
	var vides := 0
	for k in 8:
		var q := _point("concession:concess_rd:occ%d" % k)
		vides += int(q != null and q.est_visible() == v._annonce("concess_rd", k).is_empty())
	return [neuf and occ and vides == 0 and "Baroud" in j[0], "%s ; onglet neuf %s, onglet occasions %s, %d place(s) fausse(s)" % [" ; ".join(j), neuf, occ, vides]]


func _test_guidage() -> Array:
	_vitrines()
	var carte := Carte.instance
	carte.definir_repere(null)
	carte.ouvrir_grande_carte()
	await _images(3)
	var z := Monde.zone("concess_pc")
	carte.grande.centre = z.porte
	await _images(1)
	# vrai clic au milieu de la carte, puis un glissement qui ne doit rien choisir
	var milieu := carte.grande.global_position + carte.grande.size * 0.5
	for appui: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = milieu
		ev.global_position = milieu
		ev.pressed = appui
		get_viewport().push_input(ev, true)
	await _images(2)
	var clic: bool = carte.cible is String and carte.cible == "concess_pc"
	carte.definir_repere(null)
	for x: Array in [[true, Vector2.ZERO], [false, Vector2(60, 0)]]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = milieu + x[1]
		ev.global_position = milieu + x[1]
		ev.pressed = x[0]
		get_viewport().push_input(ev, true)
	var glisse := carte.cible == null
	var p := carte.choisir_concession()
	await _images(2)
	var n := p.boutons().filter(func(b: Button) -> bool: return b.text == "Y aller").size()
	p.appuyer("Y aller")
	await _images(2)
	var liste: bool = carte.cible is String and str(carte.cible).begins_with("concess")
	Interface.fermer_tout()
	await _images(5)
	return [clic and glisse and n >= 5 and liste and carte.itineraire().size() > 1, "clic %s ; glisser ne choisit rien %s ; %d concessions dans la liste, choix %s ; itinéraire %d points" % [clic, glisse, n, liste, carte.itineraire().size()]]


func _test_halls() -> Array:
	var err: Array[String] = []
	var v := _vitrines()
	for i in 6000:
		if v.tout_pose():
			break
		await _images(1)
	var salles := 0
	for id: String in ["concess_rd", "concess_pc"]:
		var cm := _concession(id)
		salles += 1
		# un prix devant chaque voiture du hall
		for i in cm.places_neuves.hall.size():
			var prix := Partie.euros(Concessions.prix_neuf(str(Vitrines.neuves(id, "hall")[i][0]))).replace(",00", "")
			var lu := cm.find_children("*", "Label3D", true, false).any(func(l: Label3D) -> bool:
				return l.text == prix and l.global_position.distance_to(cm.to_global(cm.places_neuves.hall[i].pos)) < 4.0)
			if not lu:
				err.append("%s : pas de prix %s" % [id, prix])
		if cm.get_children().filter(func(n: Node) -> bool: return n is Light3D).size() > 1:
			err.append("%s : sources de lumière en plus" % id)
		# de la porte, on marche jusqu'à chaque estrade, au bureau et au salon : rien ne barre le passage à hauteur de genou
		var p: Vector2 = cm.plan.porte
		var de := cm.to_global(Vector3(p.x, 0.4, p.y - 1.0))
		var milieu := cm.to_global(Vector3(p.x, 0.4, p.y + 3.4))
		var buts: Array[Vector3] = [milieu]
		for q: Dictionary in cm.places_neuves.hall:
			buts.append(cm.to_global(Vector3((q.pos as Vector3).x, 0.4, p.y + 4.6)))
		var espace := jeu.get_world_3d().direct_space_state
		for i in buts.size():
			var r := PhysicsRayQueryParameters3D.create(de if i == 0 else milieu, buts[i], Outils3D.COUCHE_MURS)
			var touche := espace.intersect_ray(r)
			if not touche.is_empty():
				err.append("%s : passage %d barré en %s" % [id, i, cm.to_local(touche.position)])
	return [err.is_empty(), "%d halls ; erreurs : %s" % [salles, ", ".join(err) if err else "aucune"]]
