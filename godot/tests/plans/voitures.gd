extends PlansCaptures
## Captures du lot Voitures : studio (profil et 3/4 de chaque modèle, assemblés en planche), voitures dans la rue,
## détails (face avant, compartiment moteur, dessous levé).
## Modèles de la planche : variable d'environnement STUDIO="golf7,clio5" (sinon la sélection de la livraison 1, ou
## STUDIO=tous pour les 66).

const SELECTION := ["clio5", "twingo2", "c3", "golf7", "p308", "bmw320d", "classe_s", "passat8sw", "p3008", "kangoo2", "a110", "mustang"]
const STUDIO := Vector3(4000, 80, 4000)   ## loin de la ville et au-dessus de la mer (même ciel, même soleil)
const ROUGE := Color(0.6, 0.07, 0.08)

var _studio: Node3D
var _camera: Camera3D


func plans() -> Dictionary:
	return {
		"voitures_appels": [11.0 * 60, _plan_appels],
		"voitures_planche": [11.0 * 60, _plan_planche],
		"voitures_planche_66": [11.0 * 60, _plan_planche_66],
		"voitures_citadines": [11.0 * 60, _plan_citadines],
		"voitures_profils": [11.0 * 60, _plan_profils],
		"voitures_peinture": [15.0 * 60, _plan_peinture],
		"voitures_habitacles": [11.0 * 60, _plan_habitacles],
		"voitures_vitrine": [16.5 * 60, _plan_vitrine],
		"voitures_face": [10.5 * 60, _plan_face],
		"voitures_arriere": [10.5 * 60, _plan_arriere],
		"voitures_dessus": [10.5 * 60, _plan_dessus],
		"voitures_34_haut": [10.5 * 60, _plan_34_haut],
		"voitures_moteurs": [11.0 * 60, _plan_moteurs.bind("")],
		"voitures_postes": [15.0 * 60, _plan_postes],
		"voitures_arches": [15.0 * 60, _plan_arches],
		"voitures_categories": [15.0 * 60, _plan_categories],
		"voitures_formes": [15.0 * 60, _plan_formes],
		"voitures_silhouettes": [15.0 * 60, _plan_silhouettes],
		"voitures_marques": [15.0 * 60, _plan_marques],
		"voitures_jours": [15.0 * 60, _plan_jours],
		"voitures_simples": [15.0 * 60, _plan_simples],
		"voitures_legers": [15.0 * 60, _plan_legers],
		"voitures_exterieurs": [15.0 * 60, _plan_exterieurs],
		"voitures_dessous": [11.0 * 60, _plan_sous_les_voitures],
		"voitures_rue": [10.5 * 60, _plan_rue],
	}


func _modeles() -> Array:
	var e := OS.get_environment("STUDIO")
	if e == "tous":
		return Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id))
	if e != "":
		return Array(e.split(","))
	return SELECTION


## Studio : grand sol gris clair, caméra propre.
func _preparer_studio() -> void:
	if _studio:
		return
	_studio = Node3D.new()
	_studio.position = STUDIO
	jeu.add_child(_studio)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	sol.mesh = pm
	sol.material_override = MateriauxVoiture.uni(Color(0.55, 0.56, 0.57), 0.85)
	_studio.add_child(sol)
	_camera = Camera3D.new()
	_camera.fov = 28.0
	_camera.far = 300.0
	_studio.add_child(_camera)
	_camera.make_current()
	jeu.hud.visible = false
	# toute l'interface (mini-carte, aides…) hors du studio
	for c in jeu.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false


## Garder l'habitacle léger, celui des voitures croisées en ville (de près, l'habitacle détaillé le remplace aussitôt).
var leger := OS.get_environment("LEGER") != ""


func _poser(id: String, pos: Vector3, cap: float, couleur: Color = ROUGE) -> Carrosserie:
	var c := Carrosserie.new()
	_studio.add_child(c)
	c.construire_modele(id, couleur)
	c.position = pos
	c.rotation.y = cap
	c.set_process(not leger)
	return c


## Vue d'un modèle : direction (x, z) de la caméra par rapport à la voiture, hauteur relative (comme 52-meca-studio.js).
func _viser(c: Carrosserie, v: Vector3) -> void:
	var car: Dictionary = c.modele.car
	var d := maxf(float(car.L), 3.6) * 1.75
	var h := float(car.H)
	var cible := c.global_position + Vector3(0, h * 0.45, 0)
	_camera.global_position = c.global_position + Vector3(v.x * d, h * 0.5 + v.z * d * 0.35, v.y * d)
	_camera.look_at(cible)


func _plan_planche() -> void:
	_preparer_studio()
	var ids := _modeles()
	var vues := [Vector3(1, 0, 0.32), Vector3(0.78, 0.62, 0.38), Vector3(0.78, -0.62, 0.38)]
	var lw := 400
	var lh := 225
	var colonnes := 3
	var planche := Image.create(lw * colonnes, (lh + 26) * ids.size(), false, Image.FORMAT_RGB8)
	planche.fill(Color(0.07, 0.08, 0.09))
	for n in ids.size():
		var id: String = ids[n]
		var c := _poser(id, Vector3.ZERO, 0.0)
		for k in vues.size():
			_viser(c, vues[k])
			await _attendre(6)
			var img := jeu.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(lw, lh, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(img, Rect2i(0, 0, lw, lh), Vector2i(k * lw, n * (lh + 26) + 26))
		var car: Dictionary = c.modele.car
		print("Planche : %s %s (%s) %.0f ms" % [car.mk, car.nom_complet, car.body, c.modele.temps_ms])
		_titres.append([n, "%s %s · %s · %.2f × %.2f × %.2f m" % [car.mk, car.nom_complet, car.kind, car.L, car.W, car.H]])
		c.queue_free()
	planche.save_png(ProjectSettings.globalize_path("res://captures/voitures_planche_studio.png"))
	_ecrire_titres(planche, lh)
	# dernière image : la vitrine reprend la main
	var fin := _poser(ids[0], Vector3.ZERO, 0.0)
	_viser(fin, vues[1])


var _titres: Array = []


## Les 66 modèles : profil et 3/4 avant, trois modèles par rangée (voitures_planche_66_studio.png + .txt pour les titres).
func _plan_planche_66() -> void:
	_preparer_studio()
	var ids: Array = Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id))
	var vues := [Vector3(1, 0, 0.32), Vector3(0.78, 0.62, 0.38)]
	var lw := 300
	var lh := 169
	var par_rangee := 3
	var rangees := ceili(ids.size() / float(par_rangee))
	var planche := Image.create(lw * 2 * par_rangee, (lh + 24) * rangees, false, Image.FORMAT_RGB8)
	planche.fill(Color(0.07, 0.08, 0.09))
	var lignes: Array[String] = []
	for n in ids.size():
		var c := _poser(ids[n], Vector3.ZERO, 0.0)
		for k in vues.size():
			_viser(c, vues[k])
			await _attendre(5)
			var img := jeu.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(lw, lh, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(img, Rect2i(0, 0, lw, lh), Vector2i(((n % par_rangee) * 2 + k) * lw, (n / par_rangee) * (lh + 24) + 24))
		var car: Dictionary = c.modele.car
		lignes.append("%d|%d|%s %s · %s" % [(n % par_rangee) * 2 * lw, (n / par_rangee) * (lh + 24), car.mk, car.nom_complet, car.body])
		c.queue_free()
	planche.save_png(ProjectSettings.globalize_path("res://captures/voitures_planche_66_studio.png"))
	var f := FileAccess.open(ProjectSettings.globalize_path("res://captures/voitures_planche_66_studio.txt"), FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lignes))
		f.close()


## Les titres sont écrits par un petit script Python (outils/planche_titres.py) s'il est là ; sinon la planche reste sans texte.
func _ecrire_titres(_planche: Image, _lh: int) -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path("res://captures/voitures_planche_studio.txt"), FileAccess.WRITE)
	if f:
		for t: Array in _titres:
			f.store_line(str(t[1]))
		f.close()


## Vitrine : six modèles côte à côte en 3/4 avant, en fin d'après-midi.
func _plan_vitrine() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var ids := ["clio5", "golf7", "p3008", "bmw320d", "a110", "mustang"]
	var couleurs := [Color(0.85, 0.35, 0.08), Color(0.12, 0.3, 0.62), Color(0.75, 0.76, 0.78), Color(0.06, 0.06, 0.07), Color(0.15, 0.35, 0.75), Color(0.65, 0.05, 0.05)]
	for k in ids.size():
		_poser(ids[k], Vector3((k % 3 - 1) * 3.0, 0, -(k / 3) * 5.2 + (k % 3) * 0.6), deg_to_rad(35.0), couleurs[k])
	_camera.fov = 38.0
	_camera.global_position = STUDIO + Vector3(5.2, 2.2, 7.8)
	_camera.look_at(STUDIO + Vector3(-0.8, 0.5, -2.2))
	await _attendre(int(OS.get_environment("ATTENTE")) if OS.has_environment("ATTENTE") else 10)


## Face avant et flanc de près (Noroît VII), pour juger optiques, calandre, jantes.
func _plan_face() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var c := _poser(OS.get_environment("FACE") if OS.get_environment("FACE") != "" else "golf7", Vector3.ZERO, 0.0, Color(0.78, 0.79, 0.8))
	_camera.fov = 32.0
	_camera.global_position = STUDIO + Vector3(2.4, 1.05, 4.2)
	_camera.look_at(STUDIO + Vector3(0.1, 0.55, 1.2))
	var cam_env := OS.get_environment("FACE_CAM")   # « x,y,z,cx,cy,cz » : autre point de vue (mise au point)
	if cam_env != "":
		var v := Array(cam_env.split(",")).map(func(t: String) -> float: return t.to_float())
		_camera.global_position = STUDIO + Vector3(v[0], v[1], v[2])
		_camera.look_at(STUDIO + Vector3(v[3], v[4], v[5]))
	await _attendre(2)
	c.name = "Face"


## Arrière de près (Ligne 3 et Noroît VII) : feux, plaque, bouclier, lunette.
func _plan_arriere() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	_poser("bmw320d", Vector3(-1.2, 0, 0), 0.5, Color(0.15, 0.3, 0.6))
	_poser("golf7", Vector3(1.6, 0, 2.5), 0.5, Color(0.78, 0.79, 0.8))
	_camera.fov = 40.0
	_camera.global_position = STUDIO + Vector3(-1.5, 1.4, -5.5)
	_camera.look_at(STUDIO + Vector3(0.2, 0.6, 0.5))


## Vue plongeante (toits, capots, vitres) : 38 Cross, Noroît, Wallaby.
func _plan_dessus() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	_poser("p3008", Vector3(-2.3, 0, 0), 0.3, Color(0.75, 0.76, 0.78))
	_poser("golf7", Vector3(0.3, 0, -0.5), 0.3, Color(0.12, 0.3, 0.62))
	_poser("kangoo2", Vector3(2.9, 0, -1.0), 0.3, Color(0.9, 0.9, 0.88))
	_camera.fov = 40.0
	_camera.global_position = STUDIO + Vector3(1.0, 6.5, 7.0)
	_camera.look_at(STUDIO + Vector3(0.3, 0.5, -0.4))


## 3/4 avant haut (montants et cadres de vitre par rapport à la ligne de toit) : Thalie IV, Noroît VII, Ligne 3, 38 Cross.
func _plan_34_haut() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var ids := ["clio4", "golf7", "bmw320d", "p3008"]
	for k in ids.size():
		_poser(ids[k], Vector3((k % 2) * 3.4 - 1.7, 0, -(k / 2) * 5.5), 0.0, Color(0.78, 0.79, 0.8))
	_camera.fov = 42.0
	_camera.global_position = STUDIO + Vector3(5.5, 3.6, 6.0)
	_camera.look_at(STUDIO + Vector3(0.0, 0.8, -2.5))


## Dans la rue : plusieurs modèles garés devant le garage, caméra de rue.
func _plan_rue() -> void:
	if _camera:
		_camera.clear_current()
	jeu.hud.visible = true
	var ids := ["clio5", "p3008", "bmw320d", "twingo2", "kangoo2", "a110"]
	var couleurs := [Color(0.85, 0.82, 0.78), Color(0.1, 0.12, 0.16), Color(0.15, 0.3, 0.6), Color(0.85, 0.65, 0.1), Color(0.9, 0.9, 0.9), Color(0.1, 0.3, 0.7)]
	for k in ids.size():
		var v := Voiture.new()
		v.modele_id = ids[k]
		v.couleur = couleurs[k]
		v.sol = jeu.ville.hauteur_sol
		jeu.add_child(v)
		v.placer(Vector3(-6.0 - k * 5.6, 0, Ville.STATIONNEMENT), PI * 0.5)
	jeu.voiture.placer(Vector3(60.0, 0, Ville.VOIE), -PI * 0.5)   # hors du champ (son ombre tachait le premier plan)
	_a_pied()
	jeu.pieton.placer(Vector3(40.0, 0, -12.0), 0.0)   # le piéton hors du champ
	jeu.pieton.visible = false
	jeu.camera.changer_mode("libre")
	jeu.camera.make_current()
	jeu.camera.global_position = Vector3(6.0, 2.3, Ville.STATIONNEMENT - 7.0)
	jeu.camera.look_at(Vector3(-16.0, 0.8, Ville.STATIONNEMENT))
	jeu.camera.fov = 60.0


## Appels de rendu de la voiture du joueur dans la vraie rue (soleil, ombres) : image avec elle, puis sans elle.
## Mesures écrites dans la console et dans captures/voitures_appels.txt.
func _plan_appels() -> void:
	Interface.fermer_tout()
	var circ := jeu.get_node_or_null("Circulation") as Circulation
	if circ:
		circ.imposer_densite(0, 0)
		circ.vider()
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	var c := jeu.voiture.carrosserie
	c.detailler_habitacle(true)
	await _attendre(20)
	var lignes: Array[String] = []
	var appels := func() -> int:
		await _attendre(5)
		return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var b := jeu.voiture.global_transform
	for vue: Array in [["intérieur", Vector3.ZERO], ["20 m", Vector3(8, 3, 18)], ["poursuite", Vector3(0, 2.0, -6.0)], ["3/4 à 5 m", Vector3(3.2, 1.5, 4.0)]]:
		if vue[0] == "intérieur":
			jeu.camera.changer_mode("interieur")
			await _attendre(10)
		else:
			jeu.camera.changer_mode("libre")
			jeu.camera.global_position = b * (vue[1] as Vector3)
			jeu.camera.look_at(b * Vector3(0, 0.7, 0))
			jeu.camera.fov = 60.0
		var avec: int = await appels.call()
		var hab := c.interieur
		hab.visible = false
		var sans_hab: int = await appels.call()
		hab.visible = true
		jeu.voiture.visible = false
		var sans: int = await appels.call()
		jeu.voiture.visible = true
		lignes.append("%-10s voiture %3d appels, dont habitacle %3d (image entière %d)" % [vue[0], avec - sans, avec - sans_hab, avec])
		print("APPELS ", lignes[-1])
	var f := FileAccess.open("res://captures/voitures_appels.txt", FileAccess.WRITE)
	f.store_string("\n".join(lignes) + "\n")
	await _attendre(6)


## Petites voitures de profil, à la même longueur d'image : planche voitures_citadines_studio.png (ordre de CITADINES).
func _plan_citadines() -> void:
	await _planche_de_profils((load("res://tests/domaines/voitures.gd") as GDScript).get_script_constant_map().CITADINES, "voitures_citadines_studio")


## Les 66 modèles de profil : portes, poignées, bas de caisse.
func _plan_profils() -> void:
	await _planche_de_profils(Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id)), "voitures_profils_studio")


func _planche_de_profils(ids: Array, fichier: String) -> void:
	_preparer_studio()
	var lw := 424
	var lh := 200
	var planche := Image.create(lw * 3, lh * ceili(ids.size() / 3.0), false, Image.FORMAT_RGB8)
	for n in ids.size():
		var c := _poser(ids[n], Vector3.ZERO, 0.0, Color(0.62, 0.66, 0.72))
		var car: Dictionary = c.modele.car
		_camera.fov = 20.0
		_camera.global_position = c.global_position + Vector3(float(car.L) * 1.9, float(car.H) * 0.62, 0)
		_camera.look_at(c.global_position + Vector3(0, float(car.H) * 0.47, 0))
		await _attendre(4)
		var img := jeu.get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(lw, 239, Image.INTERPOLATE_LANCZOS)
		planche.blit_rect(img, Rect2i(0, 20, lw, lh), Vector2i((n % 3) * lw, (n / 3) * lh))
		c.queue_free()
	planche.save_png(ProjectSettings.globalize_path("res://captures/%s.png" % fichier))
	_poser(ids[0], Vector3.ZERO, 0.0)
	await _attendre(3)


## Finitions de peinture dans la vraie rue (soleil, ciel) : unie, métallisée, nacrée, mate, noir uni, gris métallisé.
func _plan_peinture() -> void:
	Interface.fermer_tout()
	var circ := jeu.get_node_or_null("Circulation") as Circulation
	if circ:
		circ.imposer_densite(0, 0)
		circ.vider()
	jeu.voiture.placer(Vector3(-60.0, 0, Ville.VOIE), PI * 0.5)
	for c in jeu.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var l := [["golf7", Color(0.72, 0.06, 0.05), "brillant"], ["p308", Color(0.1, 0.24, 0.5), "metal"], ["megane3", Color(0.95, 0.76, 0.06), "brillant"],
		["bmw320d", Color(0.93, 0.93, 0.92), "brillant"], ["clio5", Color(0.02, 0.02, 0.025), "brillant"], ["p3008", Color(0.5, 0.52, 0.55), "metal"]]
	var essais: Array[Node] = []
	for i in l.size():
		var c := Carrosserie.new()
		jeu.add_child(c)
		essais.append(c)
		c.construire_modele(l[i][0], l[i][1])
		if c.has_method("peindre"):
			c.call("peindre", l[i][1], l[i][2])
		c.position = Vector3(-23.5 + (i % 3) * 5.6 + (1.4 if i > 2 else 0.0), 0, -2.8 if i < 3 else 2.8)
		c.rotation.y = -0.75
	jeu.camera.changer_mode("libre")
	jeu.camera.global_position = Vector3(-17.2, 4.6, 14.5)
	jeu.camera.look_at(Vector3(-17.2, 0.2, -0.3))
	jeu.camera.fov = 46.0
	await _attendre(10)


## Habitacles détaillés vus de près dans des voitures basses : rien ne doit percer le toit ni les montants.
func _plan_habitacles() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var l := ["huracan", "gr86", "bmw320d", "mx5nd"]
	for i in l.size():
		var c := _poser(l[i], Vector3(-3.6 + 2.4 * i, 0, 0), 2.5, [Color(0.95, 0.6, 0.05), ROUGE, Color(0.15, 0.3, 0.6), Color(0.6, 0.62, 0.65)][i])
		c.detailler_habitacle(true)
	_camera.fov = 44.0
	_camera.global_position = STUDIO + Vector3(0.6, 2.5, 8.2)
	_camera.look_at(STUDIO + Vector3(0, 0.6, 0))
	await _attendre(4)


## Compartiments moteur, capot ouvert, vus d'où se tient le mécanicien . MOTEURS=golf7,p208 : d'autres.
func _plan_moteurs(suffixe: String, pres := false) -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("MOTEURS")
	var l := Array(e.split(",")) if e != "" else ["golf7", "p208", "bmw320d", "zoe", "a6c8", "p911", "mustang", "huracan", "clio4"]
	if l.size() == 1:                     # une seule : l'image entière, de plus près
		pres = true
	var planche := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	var fov := _camera.fov
	for i in l.size():
		var c := _poser(l[i], Vector3.ZERO, 0.0, Color(0.62, 0.64, 0.67))
		c.regler_capot(1.0)
		var S: FormeCaisse = c.modele.S
		var sens := -1.0 if S.rear_lid else 1.0
		var z := (S.lid_lo + S.lid_hi) * 0.5
		if suffixe == "":
			_camera.fov = 34.0 if pres else 40.0
			_camera.global_position = STUDIO + Vector3(0.35, 1.95, z + sens * 1.5)
			_camera.look_at(STUDIO + Vector3(0, S.top(z) - 0.22, z + sens * 0.05))
		for k in 200:
			await _attendre(1)
			if c._baie_detaillee == null or c._baie_detaillee.prete():
				break
		await _attendre(5)
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
		planche.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i((i % 3) * 640, (i / 3) * 360))
		if pres:
			return
		c.queue_free()
		await _attendre(1)
	_camera.fov = fov
	planche.save_png("res://captures/voitures_moteurs_planche%s%s.png" % [suffixe, OS.get_environment("SUFFIXE")])


## Sous la voiture levée, comme le mécanicien qui lève la tête : l'avant puis l'arrière de trois voitures. SIMPLE=1 : le châssis des
## voitures au sol, pour comparer.
func _plan_sous_les_voitures() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("MOTEURS")
	var l := Array(e.split(",")) if e != "" else ["golf7", "bmw320d", "zoe"]
	var fin := OS.get_environment("SIMPLE") == ""
	var planche := Image.create(1920, 720, false, Image.FORMAT_RGB8)
	var fov := _camera.fov
	var baladeuse := OmniLight3D.new()
	baladeuse.omni_range = 7.0
	baladeuse.light_energy = 2.2
	baladeuse.light_color = Color(1.0, 0.95, 0.88)
	_studio.add_child(baladeuse)
	_camera.fov = 78.0
	for i in l.size():
		var c := _poser(l[i], Vector3(0, 1.75, 0), 0.0, Color(0.5, 0.12, 0.1))
		c.regler_levee(fin)
		for k in 200:
			await _attendre(1)
			if not fin or c._baie_detaillee.prete():
				break
		for j in 2:
			var z := 0.25 if j == 0 else -0.25
			var s := 1.0 if j == 0 else -1.0
			_camera.global_position = STUDIO + Vector3(0.35, 0.75, z)
			_camera.look_at(STUDIO + Vector3(0.0, 1.9, z + s * 1.0))
			baladeuse.position = Vector3(-0.5, 0.5, z + s * 0.4)
			await _attendre(5)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(i * 640, j * 360))
		if i < l.size() - 1:
			c.queue_free()
	_camera.fov = fov
	planche.save_png("res://captures/voitures_dessous_planche%s.png" % ("" if fin else "_avant"))
	await _attendre(2)
	baladeuse.queue_free()


## Les quinze modèles les plus croisés : trois quarts avant et arrière, de près. SUFFIXE=_avant pour comparer, MOTEURS=clio4,… : d'autres
## (un seul : quatre vues rapprochées).
func _plan_exterieurs() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("MOTEURS")
	var l := Array(e.split(",")) if e != "" else ["clio4", "p208", "p308", "c3", "sandero", "megane3", "golf7", "yaris3", "fiesta7", "corsa6", "kangoo2", "partner2", "fiat500", "p206", "golf4"]
	(await _planche_exterieurs(l)).save_png("res://captures/voitures_exterieurs%s%s.png" % ["_" + str(l[0]) if l.size() == 1 else "_planche", OS.get_environment("SUFFIXE")])


## Les 66 modèles de près avec l'habitacle léger, quinze par planche : trois quarts avant et arrière.
func _plan_legers() -> void:
	leger = true
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var l := GabaritsVoiture.MODELES.keys()
	for k in ceili(l.size() / 15.0):
		(await _planche_exterieurs(l.slice(k * 15, k * 15 + 15))).save_png("res://captures/voitures_leger_%d.png" % (k + 1))


## Profils de près : contre-jour noir (haut du pavillon) et ombre au sol (bas de caisse). MOTEURS=…
func _plan_jours() -> void:
	leger = true
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("MOTEURS")
	var l: Array = Array(e.split(",")) if e != "" else ["c220d", "huracan", "octavia4"]
	var noir := StandardMaterial3D.new()
	noir.albedo_color = Color.BLACK
	noir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var planche := Image.create(1920, 360 * l.size(), false, Image.FORMAT_RGB8)
	for i in l.size():
		var c := _poser(l[i], Vector3.ZERO, 0.0, Color("8d9298"))
		for j in 3:
			_camera.fov = 13.0
			_camera.global_position = STUDIO + Vector3(13, 1, 0)
			_camera.look_at(STUDIO + ([Vector3(0, 1.0, -0.4), Vector3(0, 1.0, -0.4), Vector3(0, 0.2, 0)][j] as Vector3))
			for g: GeometryInstance3D in c.find_children("*", "GeometryInstance3D", true, false):
				g.material_override = noir if j == 0 else null
			await _attendre(3)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(j * 640, i * 360))
		c.queue_free()
		await _attendre(1)
	planche.save_png("res://captures/voitures_jours%s.png" % OS.get_environment("SUFFIXE"))


## Corps simple des 66 modèles (voitures au loin) puis corps très lointain, sous le corps détaillé vu du même endroit : ils doivent se confondre.
func _plan_simples() -> void:
	leger = true
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var teintes := [Color("8a1c1c"), Color("20406b"), Color("8d9298"), Color("c9cac6"), Color("4c5a45")]
	var l := GabaritsVoiture.MODELES.keys()
	_camera.fov = 26.0
	for k in ceili(l.size() / 24.0):
		var lot: Array = l.slice(k * 24, k * 24 + 24)
		var planche := Image.create(8 * 240, ceili(lot.size() / 8.0) * 810, false, Image.FORMAT_RGB8)
		for i in lot.size():
			var c := _poser(lot[i], Vector3.ZERO, 0.0, teintes[i % 5])
			for j in 6:
				if j == 2 or j == 4:      # corps simple, puis corps très lointain ; la plaque reste visible jusqu'à 40 m
					var noms := [&"Lointain", &"RoueLointaine", &"Plaque"] if j == 2 else [&"TresLoin", &"RoueLointaine"]
					for g: GeometryInstance3D in c.find_children("*", "GeometryInstance3D", true, false):
						g.visible = noms.has(StringName(str(g.name).rstrip("0123456789")))
						g.visibility_range_begin = 0.0
						g.visibility_range_end = 0.0
				_camera.global_position = STUDIO + (Vector3(6.5, 2.2, 9.0) if j % 2 == 0 else Vector3(-6.5, 2.2, -9.0))
				_camera.look_at(STUDIO + Vector3(0, 0.75, 0))
				await _attendre(3)
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				im = im.get_region(Rect2i(160, 90, 960, 540))
				im.resize(240, 135, Image.INTERPOLATE_LANCZOS)
				planche.blit_rect(im, Rect2i(0, 0, 240, 135), Vector2i((i % 8) * 240, (i / 8) * 810 + j * 135))
			c.queue_free()
			await _attendre(1)
		planche.save_png("res://captures/voitures_simple_%d.png" % (k + 1))


## Une planche par marque inventée : toute sa gamme, de face et de dos.
func _plan_marques() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	for nom: String in SignaturesVoiture.MARQUES:
		(await _planche_exterieurs(SignaturesVoiture.MARQUES[nom].modeles, true)).save_png("res://captures/voitures_marque_%s.png" % nom.to_lower().replace("é", "e"))


func _planche_exterieurs(l: Array, serree := false) -> Image:
	var teintes := [Color("8a1c1c"), Color("20406b"), Color("8d9298"), Color("e6e7e4"), Color("2a2c30")]
	var un := l.size() == 1 and not serree
	var planche := Image.create(1280, 720, false, Image.FORMAT_RGB8) if un else Image.create(1920, 1080 * 2, false, Image.FORMAT_RGB8)
	var fov := _camera.fov
	for i in l.size():
		var c := _poser(l[i], Vector3.ZERO, 0.0, teintes[i % 5])
		var L := float(c.modele.car.L)
		var vues := [[Vector3(1.7, 1.15, L * 0.5 + 2.3), Vector3(0.12, 0.62, L * 0.3)], [Vector3(-1.9, 1.25, -L * 0.5 - 2.3), Vector3(-0.12, 0.7, -L * 0.3)]]
		if un:
			vues = [[Vector3(0.7, 0.85, L * 0.5 + 1.5), Vector3(0.35, 0.6, L * 0.5 - 0.3)], [Vector3(1.9, 0.75, L * 0.5 + 0.2), Vector3(0.7, 0.45, L * 0.28)], [Vector3(-1.2, 0.95, -L * 0.5 - 1.4), Vector3(-0.4, 0.7, -L * 0.5 + 0.3)], [Vector3(3.2, 1.2, 0.2), Vector3(0.6, 0.75, 0.0)]]
		_camera.fov = 30.0 if not un else 42.0
		for j in vues.size():
			_camera.global_position = STUDIO + (vues[j][0] as Vector3)
			_camera.look_at(STUDIO + (vues[j][1] as Vector3))
			await _attendre(4)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if un:
				im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
				planche.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i((j % 2) * 640, (j / 2) * 360))
			else:
				im.resize(384, 216, Image.INTERPOLATE_LANCZOS)
				planche.blit_rect(im, Rect2i(0, 0, 384, 216), Vector2i((i % 5) * 384, (i / 5) * 432 + j * 216))
		c.queue_free()
		await _attendre(1)
	_camera.fov = fov
	if not un:
		planche.crop(384 * mini(5, l.size()), 432 * ceili(l.size() / 5.0))
	return planche


## Silhouettes : une colonne par modèle ; profil (même échelle pour tous), trois quarts avant, trois quarts arrière. SUFFIXE=_avant…
func _plan_silhouettes() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("MOTEURS")
	var l: Array = Array(e.split(",")) if e != "" else ["clio4", "golf4", "c220d", "p3008", "kangoo2"]
	var planche := Image.create(480 * l.size(), 1000, false, Image.FORMAT_RGB8)
	var fov := _camera.fov
	for i in l.size():
		var c := _poser(l[i], Vector3.ZERO, 0.0, [Color("8a1c1c"), Color("20406b"), Color("8d9298"), Color("c9cac6"), Color("4c5a45")][i % 5])
		for j in 3:
			_camera.fov = [14.0, 32.0, 32.0][j]
			_camera.global_position = STUDIO + ([Vector3(13.0, 1.0, 0.0), Vector3(3.6, 1.7, 5.4), Vector3(3.6, 1.8, -5.4)][j] as Vector3)
			_camera.look_at(STUDIO + Vector3(0.0, 0.75, 0.0))
			await _attendre(4)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(0, 10, 480, 250), Vector2i(i * 480, j * 250))
			if j > 0:
				continue
			# la même vue en silhouette noire
			var noir := MateriauxVoiture.uni(Color.BLACK, 1.0).duplicate() as StandardMaterial3D
			noir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var pieces := c.find_children("*", "GeometryInstance3D", true, false)
			for g: GeometryInstance3D in pieces:
				g.material_override = noir
			await _attendre(3)
			await RenderingServer.frame_post_draw
			im = get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(0, 10, 480, 250), Vector2i(i * 480, 750))
			for g: GeometryInstance3D in pieces:
				g.material_override = null
		c.queue_free()
		await _attendre(1)
	_camera.fov = fov
	planche.save_png("res://captures/voitures_silhouettes%s.png" % OS.get_environment("SUFFIXE"))


## Passages de roue en gros plan : une colonne par modèle ; avant roue en place, avant et arrière roue déposée. SUFFIXE=…
func _plan_arches() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var l := ["clio4", "p3008", "kangoo2", "huracan"]
	var planche := Image.create(480 * l.size(), 810, false, Image.FORMAT_RGB8)
	var fov := _camera.fov
	_camera.fov = 45.0
	for i in l.size():
		var c := _poser(l[i], Vector3.ZERO, 0.0, [Color("8a1c1c"), Color("c9cac6"), Color("4c5a45"), Color("b07a18")][i])
		for j in 3:
			for k in 4:
				(c.jantes[k] as Node3D).visible = j == 0
			var roue: Vector3 = (c.roues[0 if j < 2 else 2] as Node3D).global_position
			_camera.global_position = roue + Vector3(1.15, 0.35, 0.45 if j < 2 else -0.45)
			_camera.look_at(roue + Vector3(0.0, 0.08, 0.0))
			await _attendre(4)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(i * 480, j * 270))
		c.queue_free()
		await _attendre(1)
	_camera.fov = fov
	planche.save_png("res://captures/voitures_arches%s.png" % OS.get_environment("SUFFIXE"))


## Depuis la tête du conducteur : la route, le pédalier, la banquette ; une colonne par modèle.
func _plan_postes() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("MOTEURS")
	var l: Array = Array(e.split(",")) if e != "" and e != "tous" else ["clio4", "kangoo2", "huracan"]
	if e == "tous":
		l = GabaritsVoiture.MODELES.keys()
	var fov := _camera.fov
	var pres := _camera.near
	_camera.fov = 70.0
	_camera.near = 0.06
	# [lacet, tangage] de la tête, comme la vue intérieure du jeu : devant, à gauche, à droite, vers le sol, derrière
	var vues := [[0.0, -0.09], [1.2, -0.25], [-1.2, -0.25], [0.0, -0.85], [2.75, -0.15]]
	for k in ceili(l.size() / 11.0):
		var lot := l.slice(k * 11, k * 11 + 11)
		var planche := Image.create(384 * vues.size(), 216 * lot.size(), false, Image.FORMAT_RGB8)
		for i in lot.size():
			var c := _poser(lot[i], Vector3.ZERO, 0.0, Color("8a1c1c"))
			c.detailler_habitacle(true)
			for j in vues.size():
				_camera.global_transform = c.suspendu.global_transform * Transform3D(Basis(Vector3.UP, PI + float(vues[j][0])) * Basis(Vector3.RIGHT, float(vues[j][1])), c.oeil_conducteur)
				await _attendre(3)
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				im.resize(384, 216, Image.INTERPOLATE_LANCZOS)
				planche.blit_rect(im, Rect2i(0, 0, 384, 216), Vector2i(j * 384, i * 216))
			c.queue_free()
			await _attendre(1)
		planche.save_png("res://captures/voitures_postes_%s%s.png" % ["planche" if e != "tous" else str(k + 1), OS.get_environment("SUFFIXE")])
	_camera.fov = fov
	_camera.near = pres


## Formes en grand : une ligne par modèle (MOTEURS=clio4,p3008) : profil, silhouette noire, trois quarts avant et arrière, passage de roue.
func _plan_formes() -> void:
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("MOTEURS")
	var l: Array = Array(e.split(",")) if e != "" else ["clio4", "p3008"]
	var planche := Image.create(3200, 360 * l.size(), false, Image.FORMAT_RGB8)
	var fov := _camera.fov
	for i in l.size():
		var c := _poser(l[i], Vector3.ZERO, 0.0, [Color("8a1c1c"), Color("8d9298"), Color("20406b"), Color("c9cac6"), Color("4c5a45")][i % 5])
		var noir := StandardMaterial3D.new()
		noir.albedo_color = Color.BLACK
		noir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var roue: Vector3 = (c.roues[0] as Node3D).global_position
		var vues := [[13.0, Vector3(13, 1.0, 0), Vector3(0, 0.75, 0)], [13.0, Vector3(13, 1.0, 0), Vector3(0, 0.75, 0)], [30.0, Vector3(3.4, 1.55, 5.2), Vector3(0, 0.7, 0)], [30.0, Vector3(3.4, 1.65, -5.2), Vector3(0, 0.75, 0)],
			[45.0, roue - STUDIO + Vector3(1.15, 0.35, 0.45), roue - STUDIO + Vector3(0, 0.08, 0)]]
		for j in 5:
			_camera.fov = vues[j][0]
			_camera.global_position = STUDIO + (vues[j][1] as Vector3)
			_camera.look_at(STUDIO + (vues[j][2] as Vector3))
			for g: GeometryInstance3D in c.find_children("*", "GeometryInstance3D", true, false):
				g.material_override = noir if j == 1 else null
			await _attendre(4)
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			planche.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(j * 640, i * 360))
		c.queue_free()
		await _attendre(1)
	_camera.fov = fov
	planche.save_png("res://captures/voitures_formes_planche%s.png" % OS.get_environment("SUFFIXE"))


## Une planche par catégorie de GabaritsVoiture (CATEGORIES=berline,suv : seulement celles-là) : six modèles par bande ; profil,
## silhouette noire, trois quarts avant, trois quarts arrière.
func _plan_categories() -> void:
	leger = true
	_preparer_studio()
	for c in _studio.get_children():
		if c is Carrosserie:
			c.queue_free()
	var e := OS.get_environment("CATEGORIES")
	var noir := StandardMaterial3D.new()
	noir.albedo_color = Color.BLACK
	noir.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var teintes := [Color("8a1c1c"), Color("20406b"), Color("8d9298"), Color("c9cac6"), Color("4c5a45"), Color("b07a18")]
	var fov := _camera.fov
	for cat: String in (Array(e.split(",")) if e != "" else GabaritsVoiture.CATEGORIES.keys()):
		var l := GabaritsVoiture.MODELES.keys().filter(func(id: String) -> bool: return GabaritsVoiture.MODELES[id][0] == cat)
		var planche := Image.create(400 * mini(6, l.size()), 840 * ceili(l.size() / 6.0), false, Image.FORMAT_RGB8)
		for i in l.size():
			var c := _poser(l[i], Vector3.ZERO, 0.0, teintes[i % 6])
			for j in 4:
				_camera.fov = [14.5, 14.5, 32.0, 32.0][j]
				_camera.global_position = STUDIO + ([Vector3(13, 1, 0), Vector3(13, 1, 0), Vector3(3.6, 1.7, 5.4), Vector3(3.6, 1.8, -5.4)][j] as Vector3)
				_camera.look_at(STUDIO + Vector3(0, 0.75, 0))
				for g: GeometryInstance3D in c.find_children("*", "GeometryInstance3D", true, false):
					g.material_override = noir if j == 1 else null
				await _attendre(3)
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				im.resize(400, 225, Image.INTERPOLATE_LANCZOS)
				planche.blit_rect(im, Rect2i(0, 8, 400, 210), Vector2i((i % 6) * 400, (i / 6) * 840 + j * 210))
			c.queue_free()
			await _attendre(1)
		planche.save_png("res://captures/voitures_categorie_%s.png" % cat)
	_camera.fov = fov
