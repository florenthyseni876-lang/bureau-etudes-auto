class_name EssaiFluidite
extends CanvasLayer
## Essai de fluidité (réglages) : la caméra parcourt quatre lieux chargés, environ 75 secondes, synchronisation verticale coupée. Donne les
## images par seconde moyennes, le pire centième, la pire image, avec la carte et les réglages : un texte à copier.
## La partie n'est pas touchée : l'heure est arrêtée, rien n'est enregistré, le joueur retrouve sa place. Échap arrête tout.

signal fini(resultat: Dictionary)      ## {} s'il a été interrompu

const CHAUFFE := 2.0                   ## secondes ignorées au début de chaque étape : textures et ombres arrivent
const IMAGES_MIN := 8                  ## une machine très lente prolonge l'étape plutôt que de ne rien mesurer
const USINE := "usine2"
const ETAPES := [["Centre-ville", 18.0], ["Concession", 12.0], ["Grande usine", 12.0], ["Route vers Les Pins", 24.0]]

static var en_cours: EssaiFluidite
static var rapide := 1.0               ## tests : divise les durées

var jeu: Jeu
var etapes: Array[Dictionary] = []     ## {nom, images: PackedFloat32Array (ms)}
var _camera: Camera3D
var _texte: Label
var _avant := {}
var _arret := false


## "" si l'essai peut commencer, sinon la raison.
static func empeche(p_jeu: Jeu) -> String:
	var car: Carriere = p_jeu.get_meta("carriere")
	if Partie.a_deux or Partie.invite:
		return "Quittez d'abord la partie à deux."
	if car.logis.dedans != "" or car.usines.dedans != "":
		return "Sortez d'abord du bâtiment."
	var police := p_jeu.get_node_or_null("Police") as Police
	if police and police.affaire != null:
		return "Terminez d'abord avec la police."
	if p_jeu.mode == "volant" and p_jeu.voiture_conduite.vitesse_kmh() > 2.0:
		return "Arrêtez d'abord la voiture."
	return ""


static func lancer(p_jeu: Jeu) -> EssaiFluidite:
	var e := EssaiFluidite.new()
	e.jeu = p_jeu
	en_cours = e
	p_jeu.add_child(e)
	return e


func _ready() -> void:
	name = "EssaiFluidite"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_texte = Label.new()
	_texte.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)
	_texte.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texte.add_theme_font_size_override("font_size", 18)
	_texte.add_theme_constant_override("outline_size", 6)
	_texte.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_texte)
	_derouler.call_deferred()


func _input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		_arret = true
	get_viewport().set_input_as_handled()          # aucune commande n'atteint la partie


func _derouler() -> void:
	_preparer()
	for i in ETAPES.size():
		if _arret:
			break
		await _etape(i)
	_rendre()
	var r := {} if _arret else resume()
	en_cours = null
	fini.emit(r)
	queue_free()


func _preparer() -> void:
	Sauvegarde.terminer_ecriture()
	_avant = {"fige": Partie.temps_fige, "pause": get_tree().paused, "vsync": DisplayServer.window_get_vsync_mode(), "max": Engine.max_fps, "menu": Interface.menu_ouvert,
		"retenue": Sauvegarde.retenue, "volant": jeu.voiture_conduite if jeu.mode == "volant" else null, "place": jeu.pieton.global_position, "cap": jeu.pieton.rotation.y,
		"camera": get_viewport().get_camera_3d(), "minute": Partie.minute, "hud": jeu.hud.visible}
	Sauvegarde.differer(self)
	Sauvegarde.retenue = true
	Partie.temps_fige = true
	Interface.menu_ouvert = true          # le jeu ignore ses commandes
	get_tree().paused = false
	jeu.hud.visible = false
	Partie.minute = 11.0 * 60.0           # toujours en plein jour : les essais se comparent
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if jeu.mode == "volant":
		jeu.descendre()
	_camera = Camera3D.new()
	_camera.fov = 65.0
	_camera.far = 900.0
	add_child(_camera)
	_camera.current = true


## Tout est remis comme avant, même après un arrêt en route.
func _rendre() -> void:
	var car: Carriere = jeu.get_meta("carriere")
	if car.usines.dedans != "":
		car.usines.sortir()
	var circ := jeu.get_node_or_null("Circulation") as Circulation
	if circ:
		circ.joueur_fixe = Vector3.INF
	jeu.pieton.placer(_avant.place, _avant.cap)
	if _avant.volant != null and is_instance_valid(_avant.volant):
		jeu.monter(_avant.volant)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(_avant.vsync)
	Engine.max_fps = _avant.max
	Partie.minute = _avant.minute
	Partie.temps_fige = _avant.fige
	jeu.hud.visible = _avant.hud
	Interface.menu_ouvert = _avant.menu
	get_tree().paused = _avant.pause
	if is_instance_valid(_avant.camera):
		(_avant.camera as Camera3D).current = true
	Sauvegarde.ne_plus_differer(self)
	Sauvegarde.retenue = _avant.retenue


func _etape(i: int) -> void:
	var duree: float = float(ETAPES[i][1]) / rapide
	var chauffe := CHAUFFE / rapide
	var place := _chemin(i)
	var images := PackedFloat32Array()
	_camera.global_transform = place.call(0.0)
	for k in 2:                        # le lieu apparaît d'abord : le chronomètre ne part qu'ensuite
		await get_tree().process_frame
	var debut := Time.get_ticks_usec()
	var dernier := debut
	var circ := jeu.get_node_or_null("Circulation") as Circulation
	while not _arret:
		var t := (dernier - debut) / 1e6
		if t >= chauffe + duree and images.size() >= IMAGES_MIN:
			break
		_camera.global_transform = place.call(clampf((t - chauffe) / duree, 0.0, 1.0))
		if circ:                       # la circulation remplit les rues autour de la caméra
			circ.joueur_fixe = _camera.global_position
		_texte.text = "Essai de fluidité %d / %d · %s · encore %d s · Échap : arrêter" % [i + 1, ETAPES.size(), ETAPES[i][0], ceili(_reste(i, t - chauffe))]
		await get_tree().process_frame
		var maintenant := Time.get_ticks_usec()
		if t >= chauffe:
			images.append((maintenant - dernier) / 1000.0)
		dernier = maintenant
	etapes.append({"nom": ETAPES[i][0], "images": images})


func _reste(i: int, t: float) -> float:
	var r := -t
	for k in range(i, ETAPES.size()):
		r += float(ETAPES[k][1]) / rapide + (CHAUFFE / rapide if k > i else 0.0)
	return maxf(0.0, r)


## Position de la caméra selon l'avancement (0 à 1) de l'étape.
func _chemin(i: int) -> Callable:
	match i:
		0:
			return _le_long(PackedVector2Array([Vector2(-150.0, Ville.VOIE), Vector2(120.0, Ville.VOIE)]))
		1:
			var cm := (jeu.get_meta("carriere") as Carriere)._concession_monde("concess_rd") as Node3D
			var p: Vector2 = cm.plan.porte
			return _tour(cm.to_global(Vector3(p.x - 1.0, 1.7, p.y + 6.0)))
		2:
			(jeu.get_meta("carriere") as Carriere).usines.entrer(USINE)
			return _tour(jeu.pieton.global_position + Vector3(0, 1.7, 0))
	return _le_long(_route_des_pins())


## La nationale, le giratoire par la droite, puis l'autoroute A1, sur la voie de droite.
static func _route_des_pins() -> PackedVector2Array:
	var r := Reseau.principal()
	var g := r.giratoire("C")
	var pts := _voie(r.troncon_id("RN1"), 1.7)
	for k in range(1, 12):
		var a := -PI / 2 - PI * k / 12.0
		pts.append(Vector2(g.cx, g.cz) + Vector2(cos(a), sin(a)) * float(g.rr))
	pts.append_array(_voie(r.troncon_id("A1"), 4.35))
	return pts


static func _voie(t: Dictionary, ecart: float) -> PackedVector2Array:
	var c: Chemin = t.chemin
	var pts := PackedVector2Array()
	for k in ceili(c.longueur / 12.0) + 1:
		var s := minf(k * 12.0, c.longueur)
		var d := c.tangente(s)
		pts.append(c.point(s) + Vector2(-d.y, d.x) * ecart)
	return pts


func _le_long(pts: PackedVector2Array) -> Callable:
	if (jeu.get_meta("carriere") as Carriere).usines.dedans != "":
		(jeu.get_meta("carriere") as Carriere).usines.sortir()
	var c := Chemin.new(pts)
	return func(k: float) -> Transform3D:
		var p := c.point(k * c.longueur)
		var t := c.tangente(k * c.longueur)
		return Transform3D(Basis.looking_at(Vector3(t.x, -0.04, t.y)), Vector3(p.x, 1.7, p.y))


func _tour(centre: Vector3) -> Callable:
	return func(k: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, k * TAU) * Basis(Vector3.RIGHT, -0.06), centre)


# ═══════════ Résultat ═══════════

## {moyenne, centieme (images/s des 1 % d'images les plus lentes), pire (ms)} pour des durées d'images en ms.
static func mesures(images: PackedFloat32Array) -> Dictionary:
	if images.is_empty():
		return {"moyenne": 0.0, "centieme": 0.0, "pire": 0.0}
	var triees := images.duplicate()
	triees.sort()
	var total := 0.0
	for x in triees:
		total += x
	var n := maxi(1, triees.size() / 100)
	var lentes := 0.0
	for x in triees.slice(-n):
		lentes += x
	return {"moyenne": 1000.0 * triees.size() / total, "centieme": 1000.0 * n / lentes, "pire": triees[-1]}


func resume() -> Dictionary:
	var toutes := PackedFloat32Array()
	var lignes := []
	for e in etapes:
		toutes.append_array(e.images)
		lignes.append([e.nom, mesures(e.images)])
	return {"tout": mesures(toutes), "etapes": lignes, "texte": _en_texte(mesures(toutes), lignes)}


static func _ligne(nom: String, m: Dictionary) -> String:
	return "%s : %d images/s en moyenne, %d pour le pire centième, pire image %d ms" % [nom, roundi(m.moyenne), roundi(m.centieme), roundi(m.pire)]


static func _en_texte(tout: Dictionary, lignes: Array) -> String:
	var l := ["Essai de fluidité · %s %s" % [VersionJeu.nom(), VersionJeu.texte()], _ligne("Ensemble", tout)]
	for x: Array in lignes:
		l.append(_ligne(x[0], x[1]))
	l.append_array(machine())
	return "\n".join(l)


## La machine et les réglages, sans rien de personnel.
static func machine() -> Array[String]:
	var m := OS.get_memory_info()
	var t := DisplayServer.window_get_size()
	var e := DisplayServer.screen_get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO
	var pilote := " ".join(OS.get_video_adapter_driver_info()) if DisplayServer.get_name() != "headless" else ""
	return [
		"Carte graphique : %s%s" % [CarteGraphique.nom() if CarteGraphique.nom() != "" else "aucune", " (pilote %s)" % pilote if pilote != "" else ""],
		"Rendu : %s, %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()],
		"Processeur : %s, %d fils · mémoire %d Go" % [OS.get_processor_name(), OS.get_processor_count(), roundi(float(m.get("physical", 0)) / 1073741824.0)],
		"Système : %s %s" % [OS.get_distribution_name() if OS.get_distribution_name() != "" else OS.get_name(), OS.get_version()],
		"Qualité : %s · fenêtre %d × %d%s · écran %d × %d" % [Reglages.QUALITES[Reglages.qualite], t.x, t.y, " (plein écran)" if Reglages.plein_ecran else "", e.x, e.y],
		_plafond(),
	]


## Calées sur l'écran, les images ne dépassent jamais sa fréquence : 120 images/s peut être la limite de l'écran, pas celle de la carte.
static func _plafond() -> String:
	if DisplayServer.get_name() == "headless":
		return "Images par seconde : pas d'écran"
	var hz := DisplayServer.screen_get_refresh_rate()
	var calees := DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	return "Fréquence de l'écran : %s · images calées dessus : %s" % ["%d Hz" % roundi(hz) if hz > 0.0 else "inconnue", "oui (jamais plus)" if calees else "non"]


# ═══════════ Panneaux ═══════════

## Depuis les réglages : ce qui va se passer, puis l'essai, puis le résultat ; `retour` est appelé à la fin.
static func proposer(p_jeu: Jeu, retour: Callable) -> void:
	var non := empeche(p_jeu)
	var p := Panneau.creer("Essai de fluidité", "Environ une minute et quart", 660.0, 380.0)
	p.texte(p.corps(), non if non != "" else "La caméra visite le centre-ville, une concession, une usine et la route vers Les Pins, pendant que le jeu compte les images.\n\nNe touchez à rien, et fermez les autres programmes gourmands. Votre partie ne bouge pas. Échap arrête l'essai.")
	if non == "":
		p.bouton_pied("Commencer", func() -> void:
			p.fermer()
			var principal := p_jeu.get_node_or_null("MenuPrincipal") as MenuPrincipal
			if principal:
				principal.visible = false
			p_jeu.menu.visible = false
			var e := lancer(p_jeu)
			e.fini.connect(func(r: Dictionary) -> void:
				if principal:
					principal.visible = true
				if r.is_empty():
					retour.call()
				else:
					montrer(r, retour)), true)
	p.bouton_pied("Annuler" if non == "" else "Fermer", func() -> void:
		p.fermer()
		retour.call(), non != "")
	Interface.ouvrir(p)


static func montrer(r: Dictionary, retour: Callable) -> Panneau:
	var p := Panneau.creer("Résultat de l'essai", "%d images par seconde en moyenne" % roundi(r.tout.moyenne), 820.0, 600.0)
	p.texte(p.corps(), str(r.texte).replace("[", "[lb]"))
	var copier := p.bouton_pied("Copier le résultat", func() -> void:
		DisplayServer.clipboard_set(str(r.texte))
		Interface.notifier("Résultat copié : collez-le dans votre message.", "bien"), true)
	copier.set_meta("copier", true)
	p.bouton_pied("Fermer", func() -> void:
		p.fermer()
		retour.call())
	Interface.ouvrir(p)
	return p
