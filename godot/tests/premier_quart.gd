extends Node
## Le premier quart d'heure d'un nouveau joueur, joué de bout en bout : menu, arrivée en ville, embauche, premier client accueilli, réparé en
## suivant l'aide « étape suivante », rendu, payé, puis l'achat d'une première voiture. Une image par étape, à regarder en grand.
##   outils/premier_quart.sh [clavier|manette]       → captures/quart/<mode>_NN_<étape>.png, et le journal dans la console
## Les touches, les clics et la manette sont de vrais événements ; seuls les trajets (marcher, conduire) sont abrégés. Entre deux images, le
## rendu est coupé : la partie va vite. La somme de l'achat est donnée par le script, le reste est gagné.

var jeu: Jeu
var manette := false
var prefixe := ""               ## passage joué (suite_carriere)
var _n := 0
var _t0 := 0
var _image := 0
var _blocages := {}            ## ce que le script a dû faire de force à la place du joueur ou d'un pilote : chaque fois est un blocage
var _poses_vues := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	manette = "manette" in OS.get_cmdline_user_args()
	Sauvegarde.fichier = "user://premier_quart.json"
	Panneau.immediat = false
	seed(7)
	_derouler.call_deferred()


var _lus := {}


## Chaque texte montré au joueur, la première fois qu'il paraît, avec l'heure du jeu : pour les relire à la suite, comme lui.
func _relever() -> void:
	if jeu == null or Engine.get_process_frames() % 10 != 0:
		return
	for c: Node in get_tree().root.find_children("*", "Control", true, false):
		var t := ""
		if c is Label or c is Button or c is RichTextLabel:
			t = (c as RichTextLabel).get_parsed_text() if c is RichTextLabel else str(c.get("text"))
		t = t.strip_edges()
		if t.length() < 12 or not (c as Control).is_visible_in_tree():
			continue
		var cle := RegEx.create_from_string("[0-9]+").sub(t, "#", true)
		if not _lus.has(cle):
			_lus[cle] = true
			print("TEXTE %s | %s" % [Partie.heure_texte(), t.replace("\n", " / ")])


func _derouler() -> void:
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate() as Jeu
	add_child(jeu)
	RenderingServer.render_loop_enabled = false
	Reglages.disposition = 1
	Partie.evenement.connect(func(nom: String, d: Dictionary) -> void:
		if nom.begins_with("police"):
			dire("   POLICE %s %s" % [nom, d]))
	await _images(10)
	if manette:
		await _bouton_manette(JOY_BUTTON_DPAD_UP)
	var fini := await _partie()
	_dire_blocages()
	dire("FIN %s, %.0f s de jeu" % ["complète" if fini else "INTERROMPUE", _image / 60.0])
	RenderingServer.render_loop_enabled = true
	Fermeture.quitter(get_tree(), 0 if fini else 1)


func dire(t: String) -> void:
	print("QUART %5.0f s · %s · %s" % [_image / 60.0, Partie.heure_texte(), t])


func _process(_d: float) -> void:
	_relever()
	_image += 1


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	if ConducteurAuto.poses_de_force != _poses_vues:
		var k := ConducteurAuto.poses_de_force - _poses_vues
		_poses_vues = ConducteurAuto.poses_de_force
		_blocage("voiture posée de force par son pilote", k)
		dire("   %s ; autour : %s" % [ConducteurAuto.derniere_pose, jeu.voitures.filter(func(x: Voiture) -> bool: return is_instance_valid(x)).map(func(x: Voiture) -> String: return "%s (%.1f, %.1f)" % [x.name, x.global_position.x, x.global_position.z])])


## À dire dans le bilan : une voiture posée par le script est une voiture bloquée, jamais une réussite.
func _blocage(quoi: String, fois := 1) -> void:
	_blocages[quoi] = int(_blocages.get(quoi, 0)) + fois
	dire("BLOCAGE · %s" % quoi)


func _dire_blocages() -> void:
	var n := 0
	for k: String in _blocages:
		n += int(_blocages[k])
	dire("BLOCAGES %d%s" % [n, "" if n == 0 else " : " + ", ".join(_blocages.keys().map(func(k: String) -> String: return "%s × %d" % [k, _blocages[k]]))])


func _photo(nom: String) -> void:
	_n += 1
	RenderingServer.render_loop_enabled = true
	await _images(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures/quart"))
	img.save_png(ProjectSettings.globalize_path("res://captures/quart/%s%s_%02d_%s.png" % [prefixe + "_" if prefixe != "" else "", "manette" if manette else "clavier", _n, nom]))
	dire("image %02d %s" % [_n, nom])
	_verifier(nom)


## Textes coupés ou qui sortent de l'écran.
func _verifier(nom: String) -> void:
	var ecran := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	for n: Node in get_tree().root.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is RichTextLabel) or str(c.get("text")).strip_edges() == "":
			continue
		var t := str(c.get("text")).left(50).replace("\n", " / ")
		var defile := false
		var p: Node = c.get_parent()
		while p is Control or p is CanvasLayer:
			defile = defile or p is ScrollContainer
			p = p.get_parent()
			if p == null:
				break
		if not defile and not ecran.grow(1).encloses(c.get_global_rect()):
			dire("   HORS ÉCRAN (%s) « %s » %s" % [nom, t, c.get_global_rect()])
		if c is Label and ((c as Label).get_visible_line_count() < (c as Label).get_line_count() or ((c as Label).clip_text and (c as Label).get_minimum_size().x > c.size.x)):
			dire("   COUPÉ (%s) « %s »" % [nom, t])


# ═══════════ Touches ═══════════

func _bouton_manette(b: JoyButton, tenir := 0.0) -> void:
	for enfonce: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = enfonce
		Input.parse_input_event(ev)
		await _images(maxi(3, int(tenir * 60.0)) if enfonce else 3)


## La touche d'une action du jeu, au clavier ou à la manette.
func _action(action: String, tenir := 0.0) -> void:
	var def: Array = Reglages.ACTIONS[action]
	if manette and not (def[2] as Array).is_empty():
		await _bouton_manette(def[2][0], tenir)
		return
	for enfonce: bool in [true, false]:
		var ev := InputEventKey.new()
		if (def[1] as Array).is_empty():
			ev.keycode = def[4][0]
		else:
			ev.physical_keycode = def[1][0]
		ev.pressed = enfonce
		Input.parse_input_event(ev)
		await _images(maxi(3, int(tenir * 60.0)) if enfonce else 3)


## Choisit un bouton à l'écran : un clic, ou la croix jusqu'à lui puis A.
func _presser(debut: String) -> bool:
	var b := _trouver(debut)
	for i in 120:
		if b:
			break
		await _images(1)
		b = _trouver(debut)
	if b == null:
		dire("   BOUTON ABSENT « %s » ; présents : %s" % [debut, _boutons_vus()])
		return false
	if b.disabled:
		dire("   BOUTON GRISÉ « %s »" % b.text)
		return false
	if manette:
		var appuis := 0
		var suivis: Array[String] = []
		while get_viewport().gui_get_focus_owner() != b and appuis < 60:
			var f := get_viewport().gui_get_focus_owner()
			if f == null:
				dire("   SANS SÉLECTION à la manette devant « %s »" % debut)
				b.grab_focus()
				break
			var d := b.get_global_rect().get_center() - f.get_global_rect().get_center()
			if f.get_global_rect().position.y > 640.0 and _dans_liste(b) and not _dans_liste(f):
				d.y = -100.0                      # du pied de la fenêtre, le contenu est au-dessus, même s'il dépasse en bas
			await _bouton_manette((JOY_BUTTON_DPAD_DOWN if d.y > 0.0 else JOY_BUTTON_DPAD_UP) if absf(d.y) > 8.0 else (JOY_BUTTON_DPAD_RIGHT if d.x > 0.0 else JOY_BUTTON_DPAD_LEFT))
			if get_viewport().gui_get_focus_owner() == f:       # rien dans ce sens : l'autre axe
				await _bouton_manette(JOY_BUTTON_DPAD_RIGHT if d.x > 0.0 else JOY_BUTTON_DPAD_LEFT)
			appuis += 1
			var la := get_viewport().gui_get_focus_owner() as Button
			suivis.append(la.text if la else "?")
		if get_viewport().gui_get_focus_owner() != b:
			dire("   INATTEIGNABLE à la croix « %s » ; chemin : %s" % [debut, suivis.slice(0, 10)])
			b.grab_focus()
		elif appuis > 6:
			dire("   %d appuis de croix jusqu'à « %s »" % [appuis, debut])
		await _bouton_manette(JOY_BUTTON_A)
		return true
	var p: Node = b.get_parent()
	while p is Control:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(b)
		p = p.get_parent()
	await _images(3)
	for enfonce: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = b.get_global_transform_with_canvas() * (b.size * 0.5)
		ev.global_position = ev.position
		ev.pressed = enfonce
		get_viewport().push_input(ev, true)
		await _images(3)
	return true


func _dans_liste(c: Control) -> bool:
	var p: Node = c.get_parent()
	while p is Control:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _trouver(debut: String) -> Button:
	var grise: Button = null
	for n: Node in get_tree().root.find_children("*", "Button", true, false):
		if (n as Button).text.begins_with(debut) and (n as Button).is_visible_in_tree() and not (n is CheckBox):
			if not (n as Button).disabled:
				return n
			grise = n
	return grise


func _boutons_vus() -> Array:
	return get_tree().root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree()).map(func(b: Button) -> String: return b.text)


# ═══════════ Gestes ═══════════

## Va devant un point et le vise, comme un joueur : un endroit dégagé d'où il est bien la cible.
func _viser(i: Interactif) -> bool:
	LigneTouches.apprendre("pieton", "marcher")      # posé d'un coup devant le point : un joueur y aurait marché
	var p := i.position()
	for r: float in [1.1, 0.8, 1.6, 2.1]:
		for k in 12:
			var a := k * TAU / 12.0
			jeu.pieton.placer(Vector3(p.x + sin(a) * r, 0.0, p.z + cos(a) * r), 0.0)
			await _images(2)
			jeu.pieton.regarder(i.position())
			await _images(2)
			if jeu.interactions.cible == i:
				return true
	return false


func _point(nom: String) -> Interactif:
	for i in jeu.interactions.liste:
		if i.nom == nom:
			return i
	return null


func _agir(i: Interactif) -> bool:
	if i == null or not await _viser(i):
		dire("   IMPOSSIBLE DE VISER %s (cible : %s)" % [i.nom if i else "rien", jeu.interactions.cible.nom if jeu.interactions.cible else "rien"])
		return false
	if i.continu:
		Input.action_press("interagir")          # on lâche au bon moment, comme on regarde la barre
		for k in 900:
			await _images(1)
			if not i.est_visible() or not i.progression.is_valid() or float(i.progression.call()) >= 0.985:
				break
		Input.action_release("interagir")
		await _images(5)
	else:
		await _action("interagir", i.maintien + 0.15 if i.maintien > 0.0 else 0.0)
	return true


func _conduire(v: Voiture, points: Array[Vector3]) -> void:
	LigneTouches.apprendre("volant", "conduire")
	var c := ConducteurAuto.new()
	jeu.add_child(c)
	c.vitesse_croisiere = 10.0
	c.vitesse_finale = 4.0
	c.precision = 0.3
	c.demarrer(v, points)
	for i in 2400:
		if c.voiture.commande_externe.is_empty():
			break
		await get_tree().physics_frame
	if not v.commande_externe.is_empty():      # coincé contre une autre voiture : il lâche tout, sinon plus personne ne peut monter dedans
		_blocage("le joueur simulé reste coincé au volant")
		dire("   LE PILOTE DU SCRIPT EST RESTÉ COINCÉ à %s" % v.global_position)
		v.commande_externe = {}
	c.queue_free()
	await _images(20)


func _attendre(condition: Callable, secondes: float, quoi: String) -> bool:
	var depart := _image
	while not condition.call():
		if (_image - depart) / 60.0 > secondes:
			dire("   ATTENTE TROP LONGUE (%d s) : %s" % [int(secondes), quoi])
			return false
		await _images(1)
	dire("   attendu %.0f s : %s" % [(_image - depart) / 60.0, quoi])
	return true


func _objectif() -> String:
	var g := (jeu.get_meta("carriere") as Carriere).objectif_courant()
	return "« %s » — %s" % [g.get("titre", ""), g.get("aide", "")]


# ═══════════ La partie ═══════════

func _partie() -> bool:
	var a := jeu.atelier
	var car := jeu.get_meta("carriere") as Carriere
	await _images(60)
	await _photo("menu")
	if not await _presser("Nouvelle partie"):
		return false
	await _images(90)
	await _photo("arrivee")
	dire("   objectif %s" % _objectif())
	# en voiture jusqu'au garage
	await _action("carte")
	await _images(20)
	await _photo("carte")
	await _action("carte")
	if Interface.panneau_actif():
		dire("   LA TOUCHE DE LA CARTE NE LA REFERME PAS")
		Interface.fermer_tout()
	var g := a.garages["garage1"] as GarageAtelier
	var cour := g.cour.get_center()
	jeu.voiture.placer(Vector3(cour.x + 14.0, 0, Ville.VOIE), -PI * 0.5)
	await _images(40)
	await _photo("devant_le_garage")
	await _action("voiture")
	await _images(30)
	await _photo("a_pied")
	var comptoir := _point("atelier:garage1:comptoir")
	if not await _viser(comptoir):
		dire("   comptoir introuvable")
	await _images(10)
	await _photo("comptoir_vise")
	await _action("interagir")
	await _images(20)
	await _photo("comptoir_embauche")
	dire("   boutons : %s" % [_boutons_vus()])
	if not await _presser("Devenir apprenti"):
		return false
	await _images(30)
	await _photo("embauche")
	dire("   boutons : %s" % [_boutons_vus()])
	if Interface.panneau_actif() and not await _presser("Fermer"):
		Interface.fermer_tout()
	await _images(30)
	await _photo("attente_du_client")
	dire("   objectif %s" % _objectif())
	if not await _attendre(func() -> bool: return not a.ordres.is_empty(), 400.0, "le premier client arrive"):
		return false
	var o: Dictionary = a.ordres[0]
	await _images(60)
	await _photo("client_arrive")
	dire("   objectif %s" % _objectif())
	if not await _attendre(func() -> bool: return o.etat == "accueil" and not (a.client and a.client.en_marche()), 120.0, "il est au comptoir"):
		return false
	await _viser(comptoir)
	await _images(30)
	await _photo("client_au_comptoir")
	await _action("interagir")
	await _images(20)
	await _photo("devis")
	if not await _presser("Accepter le travail"):
		return false
	await _images(30)
	if Interface.panneau_actif():
		await _photo("travail_accepte")
		Interface.fermer_tout()
		await _images(5)
	await _photo("consigne_pieces")
	dire("   objectif %s" % _objectif())
	if not await _reparer(o):
		return false
	# rendre
	await _viser(comptoir)
	await _images(20)
	await _photo("rendre_vise")
	dire("   objectif %s" % _objectif())
	await _action("interagir")
	await _images(20)
	await _photo("rendre")
	if not await _presser("Rendre la voiture"):
		return false
	await _images(20)
	await _photo("rendre_confirmer")
	if _trouver("Rendre les clés"):
		await _presser("Rendre les clés")
		await _images(20)
		await _photo("facture")
	dire("   boutons : %s ; argent %s" % [_boutons_vus(), Partie.euros(Partie.argent)])
	Interface.fermer_tout()
	await _images(60)
	await _photo("apres_la_paie")
	dire("   objectif %s" % _objectif())
	await _action("carriere")
	await _images(20)
	await _photo("ma_carriere")
	Interface.fermer_tout()
	# une première voiture
	Partie.gagner(9000.0)
	var cid: String = Vitrines.liste()[0].id
	for v: Dictionary in Vitrines.liste():
		if not Concessions.stock(v.id, Partie.jour, car.c.deal.sold).is_empty():
			cid = v.id
			break
	var porte := _porte(cid)
	if porte:
		await _viser(porte)
		await _images(20)
		await _photo("concession_porte")
		await _action("interagir")
	else:
		dire("   porte de la concession introuvable (%s)" % cid)
		PanneauxConcession.ouvrir(car, cid)
	await _images(40)
	await _photo("concession")
	var p := Interface.panneau_actif() as Panneau
	if p and p.nombre_onglets() > 1:
		await _action("onglet_suivant")
		await _images(20)
		await _photo("concession_occasions")
	var achetable: Button = null
	for b: Button in get_tree().root.find_children("*", "Button", true, false):
		if b.text == "Acheter" and b.is_visible_in_tree() and not b.disabled:
			achetable = b
			break
	if achetable == null:
		dire("   rien d'achetable avec %s" % Partie.euros(Partie.argent))
		return false
	if not await _presser("Acheter") and not await _cliquer(achetable):
		return false
	await _images(20)
	await _photo("confirmer_achat")
	if _trouver("Confirmer l'achat") == null:
		await _cliquer(achetable)
	if not await _presser("Confirmer l'achat"):
		return false
	await _images(40)
	await _photo("achete")
	Interface.fermer_tout()
	await _images(60)
	await _photo("sa_voiture")
	dire("   voiture : %s ; argent %s ; objectif %s" % [car.voiture_joueur().nom, Partie.euros(Partie.argent), _objectif()])
	return true


func _cliquer(b: Button) -> bool:
	if not is_instance_valid(b) or not b.is_visible_in_tree():
		return false
	b.pressed.emit()
	await _images(5)
	return true


func _porte(cid: String) -> Interactif:
	for i in jeu.interactions.liste:
		if cid in i.nom and i.est_visible():
			return i
	return null


## Suit l'aide du jeu, comme un débutant : l'anneau vert, puis la phrase.
func _reparer(o: Dictionary) -> bool:
	var a := jeu.atelier
	var g := jeu.garage
	var etape := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var et := _point("atelier:garage1:etagere")
	if not await _agir(et):
		return false
	await _images(20)
	await _photo("etagere")
	if not await _presser("Prendre les pièces des voitures en cours"):
		return false
	await _images(10)
	Interface.fermer_tout()
	var v := a.voiture_de(o)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.6, 0.0)
	jeu.pieton.regarder(v.global_position + Vector3(0, 0.9, 0))
	await _images(20)
	await _photo("voiture_du_client")
	dire("   objectif %s" % _objectif())
	await _action("voiture")
	await _images(30)
	await _photo("au_volant_du_client")
	var ch: Array[Vector3] = []
	ch.assign(g.call("chemin_vers_pont", 0))
	await _conduire(v, ch)
	await _photo("sur_le_pont")
	await _action("voiture")
	await _images(40)
	await _photo("descendu")
	var vues := {}
	var bloque := 0
	for tour in 80:
		await _images(25)
		var t := etape.phrase
		if t != "" and not vues.has(t):
			vues[t] = true
			if t.begins_with("Attendez") and vues.keys().filter(func(x: String) -> bool: return x.begins_with("Attendez")).size() > 1:
				continue
			dire("   étape : %s" % t)
			if vues.size() <= 14:
				if etape.cible:
					await _viser(etape.cible)
				await _images(10)
				await _photo("etape_%02d" % vues.size())
		if etape.cible:
			var avant := etape.cible
			await _agir(avant)
			if Interface.panneau_actif():
				await _images(10)
				await _photo("panneau_etape")
				dire("   PANNEAU ouvert par l'étape : %s" % [_boutons_vus()])
				Interface.fermer_tout()
			bloque = 0
			continue
		if a.familles_de(o).all(func(f: GestesTravail) -> bool: return f.manque() == "" and f.blocage().is_empty()):
			break
		bloque += 1
		if bloque > 45:
			dire("   BLOQUÉ : l'aide ne montre rien. phrase « %s » ; %s" % [t, _objectif()])
			await _photo("bloque")
			return false
	var capot := _point("atelier:%s:capot" % o.id)
	if int(o.st.capot) == 1 and capot:
		dire("   L'AIDE N'A PAS MONTRÉ le capot à refermer")
		await _agir(capot)
		Interface.fermer_tout()
		if int(o.st.capot) == 1:
			a.basculer_capot(o)
		await _images(90)
	dire("   gestes finis ; objectif %s ; manque « %s »" % [_objectif(), a.pret_a_rendre(o)])
	await _photo("gestes_finis")
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.4, 0.0)
	await _images(3)
	await _action("voiture")
	var cour: Rect2 = a.garages["garage1"].cour
	v.commande_externe = {"gaz": -0.5, "volant": 0.0}
	for i in 1200:
		if cour.grow(-0.8).has_point(Vector2(v.position.x, v.position.z)):
			break
		await get_tree().physics_frame
	v.commande_externe = {"gaz": 0.6, "volant": 0.0}
	await _images(40)
	v.commande_externe = {}
	await _images(20)
	await _photo("ramenee_dans_la_cour")
	await _action("voiture")
	await _images(20)
	dire("   manque « %s »" % a.pret_a_rendre(o))
	return a.pret_a_rendre(o) == ""
