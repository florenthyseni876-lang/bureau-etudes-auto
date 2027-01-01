extends Node
## Un joueur qui fuit la police et ne s'arrête pas : il coupe par un cœur d'îlot ou une pelouse, puis roule où elle n'est pas. Sert à
## vérifier qu'on la sème toujours aussi bien quand on touche à sa conduite. Sans circulation : seule la police le gêne.
## Seul : outils/godot.sh --headless --path . --fixed-fps 60 res://tests/fuite_police.tscn -- [trajets] [niveaux] [graines]
##        (par exemple « 0,1,2 1,2,3 1,2,3,4 ») : une ligne par fuite, puis la part de fuites réussies.
## Dans la suite : tests/domaines/police.gd.

const DUREE := 150.0            ## s : au-delà, il n'a semé personne
const PAS := 2.0                ## m : grille de son itinéraire
const BORD := 100               ## cases, de part et d'autre du centre
## [nom, départ, cap, chemin imposé : la rue, la pelouse, puis la rue suivante]
const TRAJETS := [
	["îlot", Vector3(40, 0, 3.2), PI * 0.5, [Vector2(76, 3.2), Vector2(86.5, 12), Vector2(86.5, 30), Vector2(86, 47), Vector2(78, 53), Vector2(58, 52.5), Vector2(30, 49.5), Vector2(12, 49.5)]],
	["pelouse ouest", Vector3(-138, 0, 3.2), PI * 0.5, [Vector2(-102, 3.2), Vector2(-93, 12), Vector2(-93, 38), Vector2(-72, 60), Vector2(-48, 70), Vector2(-31, 55), Vector2(-12, 54.5)]],
	["pelouse est", Vector3(138, 0, -3.2), -PI * 0.5, [Vector2(98, -3.2), Vector2(90, -12), Vector2(90, -50), Vector2(62, -72), Vector2(30, -50), Vector2(24, -33.2), Vector2(9, -33.2)]],
]

var jeu: Jeu
var _grille := AStarGrid2D.new()


func _ready() -> void:
	if get_tree().current_scene == self:
		_seul.call_deferred()


func _seul() -> void:
	var o := OS.get_cmdline_user_args()
	MenuPrincipal.passer = true
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	Partie.temps_fige = true
	for k in 90:
		await get_tree().physics_frame
	preparer()
	var semees := 0
	var nb := 0
	for t in (o[0] if o.size() > 0 else "0,1,2").split(","):
		for n in (o[1] if o.size() > 1 else "1,2,3").split(","):
			for g in (o[2] if o.size() > 2 else "1,2,3,4").split(","):
				var r := await fuir(int(t), int(n), int(g))
				nb += 1
				semees += 1 if r.fin == "semée" else 0
				print("FUITE ", r)
	print("FUITE BILAN %d semées sur %d" % [semees, nb])
	Fermeture.quitter(get_tree())


## Relève où une voiture peut passer (une fois la ville en place).
func preparer() -> void:
	_grille.region = Rect2i(-BORD, -BORD, 2 * BORD + 1, 2 * BORD + 1)
	_grille.cell_size = Vector2.ONE * PAS
	_grille.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grille.update()
	var forme := CapsuleShape3D.new()
	forme.radius = 1.7
	forme.height = 3.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var espace := jeu.get_world_3d().direct_space_state
	for x in range(-BORD, BORD + 1):
		for z in range(-BORD, BORD + 1):
			q.transform = Transform3D(Basis(), Vector3(x * PAS, 2.2, z * PAS))
			_grille.set_point_solid(Vector2i(x, z), not espace.intersect_shape(q, 1).is_empty())
			var bord := minf(_axe(x * PAS), _axe(z * PAS))
			if bord > 5.0 and bord < 11.5:
				_grille.set_point_weight_scale(Vector2i(x, z), 4.0)          # il évite de rouler sur le trottoir


static func _axe(v: float) -> float:
	return minf(absf(v), absf(absf(v) - 150.0))


static func _case(p: Vector2) -> Vector2i:
	return Vector2i((p / PAS).round()).clampi(-BORD, BORD)


func _chemin(a: Vector2, b: Vector2) -> PackedVector2Array:
	return _grille.get_point_path(_case(a), _case(b), true)


## Où aller ensuite : loin des voitures de police, sans demi-tour, ni trop près ni trop loin.
func _but(p: Police, ici: Vector2, cap: Vector2, rng: RandomNumberGenerator) -> Vector2:
	var mieux := ici
	var note := -INF
	for x: float in [-150.0, -75.0, 0.0, 75.0, 150.0]:
		for z: float in [-150.0, -75.0, 0.0, 75.0, 150.0]:
			var c := Vector2(x, z)
			var d := ici.distance_to(c)
			var coeur := absf(absf(x) - 75.0) < 1.0 and absf(absf(z) - 75.0) < 1.0
			if (coeur and rng.randf() < 0.6) or d < 50.0 or d > 230.0 or _grille.is_point_solid(_case(c)):
				continue
			var n := (c - ici).normalized().dot(cap) * 50.0 + rng.randf() * 25.0
			for u: UnitePolice in p.unites:
				var o := Vector2(u.x, u.z)
				n += minf(120.0, o.distance_to(c)) * 0.5
				if Geometry2D.get_closest_point_to_segment(o, ici, c).distance_to(o) < 18.0 and o.distance_to(ici) > 12.0:
					n -= 60.0
			if n > note:
				note = n
				mieux = c
	return mieux


## Une fuite : {trajet, niveau, graine, fin (« semée », « pris », « encore »), t (s), vu (s), mur (s : le plus long arrêt d'une voiture hors
## des rues, joueur en vue), piste (m/s : au plus vite en suivant sa trace), triche (s : une voiture l'a suivi sans que personne ne le voie)}.
func fuir(trajet: int, niveau: int, graine: int) -> Dictionary:
	var p := jeu.get_node("Police") as Police
	var circulation := jeu.get_node("Circulation") as Circulation
	var tr: Array = TRAJETS[trajet]
	seed(graine * 77 + 5)
	p.regler_graine(graine)
	p.active = true
	p.reinitialiser()
	p.dossier.lire({})
	p.dossier.scenes = 1
	p.infractions.scenes = false
	p.nuit_imposee = 0
	p.auto = true
	var v := jeu.voiture
	var cap: float = tr[2]
	var sens := Vector2(sin(cap), cos(cap))
	var depart: Vector3 = tr[1] + Vector3(sens.x, 0, sens.y) * (graine % 5) * 2.0
	v.placer(depart, cap)
	v.physique.u = 10.0
	var o := Vector2(depart.x, depart.z) - sens * 25.0
	var u := p.nouvelle(o, cap, "patrouille")
	var q := p.routes.proche(o, cap)
	u.voie = q.voie
	u.s = q.s
	u.suivante = p.routes.tout_droit(u.voie)
	u.v = 10.0
	p.lancer_affaire(u, {"type": "feu"}, "temoin", {"niveau": niveau})
	var rng := RandomNumberGenerator.new()
	rng.seed = graine * 31 + niveau
	var vmax := 18.0 + (graine % 4) * 2.5
	var buts: Array = (tr[3] as Array).duplicate()
	var imposes := buts.size()
	var k := 0
	var voie := PackedVector2Array()
	var rang := 0
	var t := 0.0
	var t_but := 0.0
	var vu := 0.0
	var fige := 0.0
	var recul := 0.0
	var arrets := {}
	var mur := 0.0
	var triche := 0.0
	var piste := 0.0
	const DT := 1.0 / 60.0
	while t < DUREE and p.affaire and p.affaire.phase in ["sommation", "poursuite"]:
		var ph := v.physique
		var ici := Vector2(ph.x, ph.z)
		var devant := Vector2(sin(ph.ry), cos(ph.ry))
		t_but += DT
		if ici.distance_to(buts[k]) < 7.0:
			k += 1
			voie.clear()
			if k >= imposes:
				buts.append(_but(p, ici, devant, rng))
				t_but = 0.0
		elif k >= imposes and t_but > 5.0:
			buts[k] = _but(p, ici, devant, rng)
			voie.clear()
			t_but = 0.0
		if voie.is_empty() or recul > 0.0:
			voie = _chemin(ici, buts[k])
			rang = 0
			if k + 1 < buts.size():
				voie.append_array(_chemin(buts[k], buts[k + 1]))
		while rang < voie.size() - 1 and ici.distance_to(voie[rang]) < 4.0 + absf(ph.u) * 0.28:
			rang += 1
		var d: Vector2 = (voie[rang] if rang < voie.size() else buts[k]) - ici
		var ecart := wrapf(atan2(d.x, d.y) - ph.ry, -PI, PI)
		var allure := clampf(vmax * maxf(0.35, cos(ecart * 1.2)), 5.0, vmax)
		if rang + 9 < voie.size():                     # il freine avant de tourner
			allure = minf(allure, lerpf(vmax, 7.0, clampf(absf(d.angle_to(voie[rang + 9] - voie[rang + 3])) / 1.4, 0.0, 1.0)))
		fige = fige + DT if absf(ph.u) < 0.8 else 0.0
		recul -= DT
		if fige > 1.2:
			recul = 1.2
			fige = 0.0
		v.commande_externe = {"gaz": -0.8, "volant": signf(ecart) * 0.8, "frein": false, "aides": true} if recul > 0.0 \
				else {"gaz": clampf((allure - ph.u) * 0.5, -1.0, 1.0), "volant": clampf(-ecart * 2.5, -1.0, 1.0), "frein": false, "aides": true}
		if fmod(t, 0.5) < DT:
			circulation.vider()
		await get_tree().process_frame
		t += DT
		if p.affaire == null:
			break
		vu += DT if p.affaire.vu else 0.0
		for w: UnitePolice in p.affaire.engagees:
			var hors := p.routes.proche(Vector2(w.x, w.z), NAN, 9.0, true).is_empty()
			arrets[w] = float(arrets.get(w, 0.0)) + DT if absf(w.v) < 0.6 and hors and p.affaire.vu else 0.0
			mur = maxf(mur, arrets[w])
			if w.t_piste > 0.0 and w.t_piste < ConduitePolice.DETOUR - 1.5 and hors and p.affaire.vu and w.role == "suiveur" and Vector2(w.x, w.z).distance_to(ici) > 9.0:
				piste = maxf(piste, absf(w.v))
			if p.affaire.perdu > 1.0 and w.role != "recherche":
				triche += DT
	var fin := "semée" if p.affaire == null else ("encore" if p.affaire.phase in ["sommation", "poursuite"] else "pris")
	v.commande_externe = {}
	Interface.fermer_tout()
	p.reinitialiser()
	await get_tree().process_frame
	return {"trajet": tr[0], "niveau": niveau, "graine": graine, "fin": fin, "t": snappedf(t, 0.1), "vu": snappedf(vu, 0.1), "mur": snappedf(mur, 0.1), "piste": snappedf(piste, 0.1), "triche": snappedf(triche, 0.1)}
