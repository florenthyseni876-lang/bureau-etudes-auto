extends Node
## Coût d'affichage par lieu et par réglage de qualité, compté et non chronométré (nous n'avons pas de vraie carte graphique) :
## objets, appels de dessin et triangles de l'image et de ses ombres, lumières et lumières à ombre qui touchent l'image, surfaces
## transparentes et part de l'écran qu'elles couvrent (100 % = une couche sur tout l'écran).
##   outils/mesure_affichage.sh plan…            plans de tests/plans/ ; --qualites=0,1,2 ; --detail : d'où viennent les triangles
## Une ligne « MESURE » par lieu et par réglage, champs séparés par « ; ».

const JEU := preload("res://scenes/jeu.tscn")
const VUES := 3            ## images comptées par mesure : la circulation bouge, on garde la médiane

var jeu: Jeu
var compte: CompteAffichage


func _ready() -> void:
	Partie.temps_fige = true
	var noms: Array[String] = []
	var qualites := [0, 1, 2]
	var detail := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qualites="):
			qualites = Array(a.get_slice("=", 1).split(",")).map(func(s: String) -> int: return int(s))
		elif a == "--detail":
			detail = true
		elif not a.begins_with("--") and a != "":
			noms.append(a)
	Sauvegarde.fichier = "user://mesures_sauvegarde.json"
	jeu = JEU.instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF
	compte = CompteAffichage.new(jeu)
	await get_tree().process_frame
	var plans := {}
	for f in DirAccess.get_files_at("res://tests/plans/"):
		if f.ends_with(".gd"):
			var p: Node = load("res://tests/plans/" + f).new()
			p.set("jeu", jeu)
			add_child(p)
			plans.merge(p.call("plans"))
	print("MESURE lieu;qualite;objets;appels;triangles;objets_ombre;appels_ombre;triangles_ombre;lumieres;lumieres_ombre;transparents;couverture")
	for nom in noms:
		if not plans.has(nom):
			push_warning("Plan inconnu : " + nom)
			continue
		Partie.minute = plans[nom][0]
		for salle: Interieur in [(jeu.get_meta("carriere") as Carriere).logis, (jeu.get_meta("carriere") as Carriere).usines]:
			salle.sortir()                  # salle où le plan précédent est resté : la ville y est cachée
		if jeu.camera.mode == "libre":      # caméra posée par le plan précédent
			jeu.camera.changer_mode("pieton" if jeu.mode == "pieton" else "poursuite")
		await (plans[nom][1] as Callable).call()
		await compte.attendre_les_vitrines()
		for q: int in qualites:
			Reglages.modifier("qualite", q)
			# l'image est calculée en petit : le rendu logiciel va plus vite et les comptes ne changent pas (la simplification des
			# maillages au loin dépend de la taille de la fenêtre, pas de l'échelle du rendu)
			get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			get_viewport().scaling_3d_scale = 0.25
			await _attendre(7)
			await _attendre_les_regions()
			var releves: Array = []
			for i in VUES:
				await _attendre(1)
				releves.append(_compteurs())
			var ligne: Array[String] = [nom, str(q)]
			for k in (releves[0] as Array).size():
				var l: Array = releves.map(func(r: Array) -> float: return r[k])
				l.sort()
				ligne.append(str(snappedf(l[VUES / 2], 0.1)))
			ligne.append_array(_lumieres_et_vitres().map(func(x: float) -> String: return str(snappedf(x, 0.1))))
			print("MESURE ", ";".join(ligne))
			if detail:
				_detailler(nom, q)
	Fermeture.quitter(get_tree())


func _attendre(images: int) -> void:
	for i in images:
		await get_tree().process_frame


## Un quartier qui arrive est d'abord en pièces détachées, regroupées en une douzaine d'images : le compte n'est juste qu'après.
func _attendre_les_regions() -> void:
	var regions := jeu.get_node_or_null("Regions") as Regions
	var fin := Time.get_ticks_msec() + 60000
	var calmes := 0
	while regions and calmes < 10 and Time.get_ticks_msec() < fin:
		calmes = calmes + 1 if regions.pret() else 0
		await get_tree().process_frame


func _compteurs() -> Array:
	var vp := get_viewport().get_viewport_rid()
	var r: Array = []
	for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		for i in [RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
			r.append(float(RenderingServer.viewport_get_render_info(vp, t, i)))
	return r


func _lumieres_et_vitres() -> Array:
	var cam := get_viewport().get_camera_3d()
	var plans := cam.get_frustum()
	var lumieres := 0
	var a_ombre := 0
	for l: Light3D in jeu.find_children("*", "Light3D", true, false):
		if not l.is_visible_in_tree() or l.light_energy <= 0.001 or l is DirectionalLight3D:
			continue
		var portee: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		var d := l.global_position.distance_to(cam.global_position)
		if l.distance_fade_enabled and d > l.distance_fade_begin + l.distance_fade_length:
			continue
		if plans.any(func(p: Plane) -> bool: return p.distance_to(l.global_position) > portee):
			continue
		lumieres += 1
		if l.shadow_enabled and (not l.distance_fade_enabled or d < l.distance_fade_shadow + l.distance_fade_length):
			a_ombre += 1
	var transparents := 0
	var couverture := 0.0
	for g in compte.a_l_image(cam):
		var part := 0
		for m in compte.matieres(g):
			if compte.est_transparente(m):
				part += 1
		if part > 0:
			transparents += part
			couverture += compte.part_de_l_ecran(cam, g) * 100.0
	return [float(lumieres), float(a_ombre), float(transparents), couverture]


## Triangles (sans simplification au loin) et surfaces par morceau de la scène : les vingt plus lourds.
func _detailler(nom: String, q: int) -> void:
	var par: Dictionary = compte.compter(get_viewport().get_camera_3d()).morceaux
	var cles := par.keys()
	cles.sort_custom(func(a: String, b: String) -> bool: return par[a][0] > par[b][0])
	for c: String in cles.slice(0, 20):
		print("DETAIL %s;%d;%s;%d triangles;%d surfaces;%d objets" % [nom, q, c, par[c][0], par[c][1], par[c][2]])
