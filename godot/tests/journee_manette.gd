extends "res://tests/premier_patron.gd"
## Une journée entière à la manette, du lit au comptoir, au pont, à la caisse et retour : marcher au stick gauche, regarder au stick droit,
## conduire aux gâchettes, choisir à la croix. Rien n'est posé d'un coup : les trajets sont marchés, les points visés par un pouce imparfait.
## Le journal dit les visées longues ou ratées, ce qui a été visé à la place, les boutons loin ou hors d'atteinte, les endroits où il bute.
##   GRAINE=21 [PRECIS=0] CONNAIT=1 outils/premier_quart.sh manette journee

const PAS := 0.35                 ## m, grille des trajets à pied

var _de := RandomNumberGenerator.new()
var _visees := []                 ## [secondes, nom]
var _ratees := {}
var _vole := {}                   ## visé à la place, au moment de renoncer
var _marche_s := 0.0
var _bute := 0
var _sans_chemin := {}
var _croix := 0


func _partie() -> bool:
	var a := jeu.atelier
	var graine := int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 21
	_de.seed = graine
	_ecouter()
	await _images(60)
	if not await _presser("Nouvelle partie"):
		return false
	await _images(60)
	var car := _car()
	seed(graine)
	a._rng.seed = graine
	if OS.has_environment("PRECIS"):
		Reglages.stick_precis = OS.get_environment("PRECIS") != "0"
	car.embaucher("meca")
	car.c.stats.merge({"jobs": 12, "vid": 4, "paid": 12}, true)
	a.stats.rendues = 12
	a.stats.note = 55
	a.stats.pannes = 1
	a.reputation = 20.0
	for k: String in ReglesAtelier.competences():
		a.xp[k] = ReglesCarriere.xp_niveau(3) + 5.0
	a.stats.faits = {}
	for id: String in ["huile", "filtre_huile", "filtre_air", "filtre_hab", "batterie", "essuie", "ampoules", "pneus"]:
		a.stats.faits[id] = 1
	a.stats.aide_dite = true
	car.c.dipl["cap"] = 1
	Partie.argent = 600.0
	Partie.jour = 6
	Partie.minute = 455.0
	jeu.voiture.placer(Vector3(-37.5, 0, Ville.STATIONNEMENT), -PI * 0.5)      # au bord, pas au milieu de la voie
	await _images(10)
	if jeu.mode == "volant":
		await _action("voiture")
	var l := jeu.find_children("*", "Logements", true, false)[0] as Logements
	l.entrer("appart")
	await _images(30)
	dire("PRÉPARÉ : au lit, mécanicien au Garage du Coin, 12 voitures, stick précis %s" % Reglages.stick_precis)
	await _lire("au réveil")
	await _tour_des_menus()
	if not await _agir(_point("logis:sortie")):
		return false
	await _images(60)
	dire("DEHORS · %s" % jeu.pieton.global_position)
	await _boucle(func() -> bool: return Partie.jour > 6 or _image > 60 * 3600)
	var s: Array = _visees.map(func(x: Array) -> float: return x[0])
	s.sort()
	dire("BILAN %d voitures, jour %d ; %d visées : moitié sous %.1f s, 9 sur 10 sous %.1f s ; ratées %s ; à la place %s ; marche %.0f s, buté %d fois ; sans chemin %s ; croix %d appuis" % [_clients, Partie.jour, s.size(), s[s.size() / 2] if not s.is_empty() else 0.0,
		s[int(s.size() * 0.9)] if not s.is_empty() else 0.0, _ratees, _vole, _marche_s, _bute, _sans_chemin, _croix])
	return true


## Les menus qu'on ouvre tous les jours, sans souris : ce qu'il faut d'appuis, et ce qu'on n'atteint pas.
func _tour_des_menus() -> void:
	for x: Array in [["carte", "grande carte"], ["carriere", "ma carrière"], ["carnet", "carnet"]]:
		await _action(x[0])
		await _images(20)
		var p := Interface.panneau_actif() as Panneau
		if p == null:
			dire("MENU %s : la touche n'ouvre rien" % x[1])
			continue
		var pire := 0
		for o in maxi(1, p.nombre_onglets()):
			if o > 0:
				await _bouton_manette(JOY_BUTTON_RIGHT_SHOULDER)
				await _images(10)
			for b: Button in p._boutons_montres():
				if b.is_visible_in_tree() and not b.disabled and b.focus_mode == Control.FOCUS_ALL:
					pire = maxi(pire, await _atteindre(b, "%s, « %s »" % [x[1], b.text.left(40)]))
		dire("MENU %s : %d onglets, le bouton le plus loin à %d appuis" % [x[1], p.nombre_onglets(), pire])
		await _bouton_manette(JOY_BUTTON_B)
		await _images(15)
		if Interface.panneau_actif():
			dire("MENU %s : B ne ferme pas" % x[1])
			Interface.fermer_tout()
	await _bouton_manette(JOY_BUTTON_START)
	await _images(20)
	if await _presser("Réglages"):
		await _images(20)
		var n := 0
		var pire := 0
		for c: Node in get_tree().root.find_children("*", "Control", true, false):
			if (c is CheckButton or c is HSlider or c is OptionButton) and (c as Control).is_visible_in_tree() and (c as Control).focus_mode == Control.FOCUS_ALL:
				n += 1
				pire = maxi(pire, await _atteindre(c as Control, "réglage n° %d" % n))
		dire("MENU réglages : %d réglages, le plus loin à %d appuis du précédent" % [n, pire])
	for k in 3:
		if not get_tree().paused:             # en jeu, B ouvre « Ma carrière »
			break
		await _bouton_manette(JOY_BUTTON_B)
		await _images(15)
	if get_tree().paused:
		dire("MENU : B ne ramène pas au jeu, Start")
		await _bouton_manette(JOY_BUTTON_START)
		await _images(15)
	dire("MENUS FINIS · en pause %s · fenêtre %s" % [get_tree().paused, Interface.panneau_actif() != null])


## Va jusqu'à ce bouton à la croix, comme on le ferait à l'œil ; renvoie le nombre d'appuis.
func _atteindre(but: Control, nom: String) -> int:
	var n := 0
	while get_viewport().gui_get_focus_owner() != but and n < 50:
		var f := get_viewport().gui_get_focus_owner()
		if f == null:
			dire("SANS SÉLECTION devant %s" % nom)
			but.grab_focus()
			return n
		var d := but.get_global_rect().get_center() - f.get_global_rect().get_center()
		var haut := absf(d.y) > 10.0
		await _bouton_manette((JOY_BUTTON_DPAD_DOWN if d.y > 0.0 else JOY_BUTTON_DPAD_UP) if haut else (JOY_BUTTON_DPAD_RIGHT if d.x > 0.0 else JOY_BUTTON_DPAD_LEFT))
		if get_viewport().gui_get_focus_owner() == f and haut:
			await _bouton_manette(JOY_BUTTON_DPAD_RIGHT if d.x > 0.0 else JOY_BUTTON_DPAD_LEFT)
		n += 1
	if get_viewport().gui_get_focus_owner() != but:
		dire("HORS D'ATTEINTE : %s" % nom)
		but.grab_focus()
	return n


func _bouton_manette(b: JoyButton, tenir := 0.0) -> void:
	_croix += int(b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT])
	await super(b, tenir)


func _axe(a: JoyAxis, x: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = a
	ev.axis_value = x
	Input.parse_input_event(ev)


func _sticks(gauche: Vector2, droite: Vector2) -> void:
	_axe(JOY_AXIS_LEFT_X, gauche.x)
	_axe(JOY_AXIS_LEFT_Y, gauche.y)
	_axe(JOY_AXIS_RIGHT_X, droite.x)
	_axe(JOY_AXIS_RIGHT_Y, droite.y)


# ═══════════ Marcher ═══════════

func _tient(p: Vector3, rayon := 0.34) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = rayon
	c.height = 1.2
	q.shape = c
	q.transform = Transform3D(Basis(), Vector3(p.x, p.y + 1.0, p.z))
	q.collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
	q.exclude = [jeu.pieton.get_rid()]
	return jeu.get_world_3d().direct_space_state.intersect_shape(q, 8).all(func(x: Dictionary) -> bool: return (x.collider as Node).name == "CorpsSol")


func _degage(a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, int(a.distance_to(b) / 0.25))
	return range(n + 1).all(func(i: int) -> bool: return _tient(a.lerp(b, i / float(n)), 0.31))


## Le chemin jusqu'à la première case qui convient (A* sur une grille) ; [] s'il n'y en a pas.
func _chemin(de: Vector3, vers: Vector3, convient: Callable) -> Array[Vector3]:
	var y := jeu.pieton.global_position.y
	var origine := Vector3(de.x, y, de.z)
	var case_de := func(c: Vector2i) -> Vector3: return origine + Vector3(c.x * PAS, 0, c.y * PAS)
	var but := Vector2((vers.x - de.x) / PAS, (vers.z - de.z) / PAS)
	var ouvert := {Vector2i.ZERO: 0.0}
	var tas := [[but.length(), Vector2i.ZERO]]
	var venu := {}
	var clos := {}
	var libres := {Vector2i.ZERO: true}
	while not tas.is_empty() and clos.size() < 22000:
		var k := 0
		for i in tas.size():
			if tas[i][0] < tas[k][0]:
				k = i
		var c: Vector2i = tas[k][1]
		tas[k] = tas[-1]
		tas.pop_back()
		if clos.has(c):
			continue
		clos[c] = true
		if convient.call(case_de.call(c)):
			var l: Array[Vector3] = [case_de.call(c)]
			while venu.has(c):
				c = venu[c]
				l.push_front(case_de.call(c))
			# on garde les coins seulement
			var r: Array[Vector3] = []
			var ici := l[0]
			var i := 1
			while i < l.size():
				var j := mini(l.size() - 1, i + 40)
				while j > i and not _degage(ici, l[j]):
					j -= 1
				r.append(l[j])
				ici = l[j]
				i = j + 1
			return r if not r.is_empty() else ([ici] as Array[Vector3])
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n := c + d
			if clos.has(n):
				continue
			if not libres.has(n):
				libres[n] = _tient(case_de.call(n))
			if not libres[n] or d.x != 0 and d.y != 0 and not (libres.get(c + Vector2i(d.x, 0), false) and libres.get(c + Vector2i(0, d.y), false)):
				continue
			var g: float = ouvert[c] + Vector2(d).length()
			if g < float(ouvert.get(n, INF)):
				ouvert[n] = g
				venu[n] = c
				tas.append([g + (but - Vector2(n)).length() * 1.05, n])
	# enfermé (peu de cases), ou l'endroit n'a vraiment pas de place : on le dit, avec ce qui touche le joueur
	var q := PhysicsShapeQueryParameters3D.new()
	var boule := SphereShape3D.new()
	boule.radius = 0.6
	q.shape = boule
	q.transform.origin = de + Vector3(0, 0.9, 0)
	q.exclude = [jeu.pieton.get_rid()]
	dire("   %d cases de %d cm explorées ; autour du joueur : %s" % [clos.size(), roundi(PAS * 100.0), jeu.get_world_3d().direct_space_state.intersect_shape(q, 8).map(func(x: Dictionary) -> String: return "%s %s" % [x.collider.get_path().get_concatenated_names().right(60), x.collider.global_position])])
	return []


## Suit le chemin : stick gauche devant soi, stick droit pour tourner vers le coin suivant.
func _marcher(points: Array[Vector3]) -> bool:
	var t0 := _image
	LigneTouches.apprendre("pieton", "marcher")
	for p: Vector3 in points:
		var fixe := 0
		var avant := jeu.pieton.global_position
		for i in 60 * 40:
			var d := (p - jeu.pieton.global_position) * Vector3(1, 0, 1)
			if d.length() < 0.22:
				break
			var local := jeu.pieton.global_transform.basis.inverse() * d.normalized()
			var ecart := atan2(-local.x, -local.z)
			_sticks(Vector2(local.x, local.z) * clampf(d.length() * 1.6, 0.45, 1.0), Vector2(clampf(-ecart * 1.2, -1.0, 1.0) if absf(ecart) > 0.12 and d.length() > 0.8 else 0.0, clampf(jeu.pieton._tangage * 1.0, -0.6, 0.6) if absf(jeu.pieton._tangage) > 0.25 else 0.0))
			await get_tree().physics_frame
			if i % 30 == 29:
				fixe = fixe + 1 if jeu.pieton.global_position.distance_to(avant) < 0.12 else 0
				avant = jeu.pieton.global_position
				if fixe >= 3:
					_sticks(Vector2.ZERO, Vector2.ZERO)
					_bute += 1
					_marche_s += (_image - t0) / 60.0
					return false
	_sticks(Vector2.ZERO, Vector2.ZERO)
	await _images(6)
	_marche_s += (_image - t0) / 60.0
	return true


func _voit(oeil: Vector3, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(oeil, p, Outils3D.COUCHE_MURS)
	q.exclude = [jeu.pieton.get_rid()]
	var monde := jeu.get_world_3d().direct_space_state
	var r := monde.intersect_ray(q)
	if not r.is_empty() and (r.position as Vector3).distance_to(p) > 1.0:
		return false
	q.collision_mask = Outils3D.COUCHE_VOITURES      # un écrou se fait de son côté, pas à travers la voiture
	r = monde.intersect_ray(q)
	return r.is_empty() or (r.position as Vector3).distance_to(p) < (1.4 if p.y > 0.5 else 0.7)      # le moteur et l'habitacle sont au milieu de la boîte de la voiture


## S'approche d'un point : à portée, d'où on le voit.
func _approcher(p: Vector3, portee: float) -> bool:
	for essai in 3:
		var y := jeu.pieton.global_position.y
		var convient := func(c: Vector3) -> bool:
			var d := Vector2(c.x - p.x, c.z - p.z).length()
			var oeil := Vector3(c.x, y + 1.65, c.z)
			return d > 0.55 and d < 2.2 and oeil.distance_to(p) < portee - 0.15 and _voit(oeil, p)
		if convient.call(jeu.pieton.global_position):
			return true
		var l := _chemin(jeu.pieton.global_position, p, convient)
		if l.is_empty():
			return false
		if await _marcher(l):
			return true
	return false


# ═══════════ Regarder ═══════════

## Le pouce (même joueur que l'essai « visee ») : il revoit l'écart toutes les 0,15 s, avec 0,18 s de retard, et se trompe de 18 %.
func _regarder(p: Callable, bon: Callable, secondes := 12.0) -> bool:
	var vus: Array[Vector2] = []
	var dits: Array[bool] = []
	var tenu := 0
	var s := Vector2.ZERO
	for t in int(secondes * 60.0):
		var d: Vector3 = (p.call() - jeu.pieton.tete.global_position).normalized()
		var regard := jeu.pieton.direction_regard()
		vus.append(Vector2(wrapf(atan2(-d.x, -d.z) - atan2(-regard.x, -regard.z), -PI, PI), asin(clampf(d.y, -1.0, 1.0)) - asin(clampf(regard.y, -1.0, 1.0))))
		var ici: bool = bon.call()
		dits.append(ici)
		tenu = tenu + 1 if ici else 0
		if tenu >= 12 and s == Vector2.ZERO:
			_sticks(Vector2.ZERO, Vector2.ZERO)
			return true
		if t % 9 == 0:
			var e := vus[maxi(0, vus.size() - 11)]
			s = Vector2.ZERO
			if not dits[maxi(0, dits.size() - 11)]:
				var veut := Vector2(-e.x / 2.6, -e.y / 1.9) * 0.7 / 0.25      # stick : à droite +, en bas +
				var l := clampf(veut.length(), 0.0, 1.0)
				if Reglages.stick_precis:
					l = 0.15 + 0.85 * pow(l, 1.0 / Reglages.COURBE_STICK)
				l = clampf(snappedf(maxf(l, 0.2), 0.05) * (1.0 + _de.randfn() * 0.18), 0.0, 1.0)
				s = (veut.normalized() * l).rotated(_de.randfn() * 0.12)
			_sticks(Vector2.ZERO, s)
		await get_tree().physics_frame
	_sticks(Vector2.ZERO, Vector2.ZERO)
	return false


func _viser(i: Interactif) -> bool:
	if jeu.interactions.cible == i:
		return true
	var nom := _court(i.nom)
	if not await _approcher(i.position(), i.portee):
		_sans_chemin[nom] = int(_sans_chemin.get(nom, 0)) + 1
		dire("SANS CHEMIN jusqu'à %s à %s, depuis %s" % [i.nom, i.position(), jeu.pieton.global_position])
		return await super(i)
	for essai in 3:
		var t0 := _image
		if await _regarder(func() -> Vector3: return i.position(), func() -> bool: return jeu.interactions.cible == i):
			_visees.append([(_image - t0) / 60.0, nom])
			if _image - t0 > 180:
				dire("VISÉE LONGUE %.1f s · %s" % [(_image - t0) / 60.0, i.nom])
			return true
		var vu := jeu.interactions.cible.nom if jeu.interactions.cible else "rien"
		_ratees[nom] = int(_ratees.get(nom, 0)) + 1
		_vole["%s ← %s" % [nom, _court(vu)]] = int(_vole.get("%s ← %s" % [nom, _court(vu)], 0)) + 1
		dire("VISÉE RATÉE · %s (%s) · à la place %s · à %.1f m · visible %s, « %s »" % [i.nom, i.texte() if i.est_visible() else "", vu, i.position().distance_to(jeu.pieton.tete.global_position), i.est_visible(), i.pourquoi_pas()])
		if not i.est_visible():
			return false
		# il fait un pas de côté et recommence
		_sticks(Vector2(0.7 if essai % 2 == 0 else -0.7, 0.3), Vector2.ZERO)
		await _images(25)
		_sticks(Vector2.ZERO, Vector2.ZERO)
		await _images(8)
	return await super(i)


## Viser prend du temps : si l'aide montre autre chose entre-temps (le pont est déjà en bas), il n'appuie pas.
func _agir(i: Interactif) -> bool:
	var etape := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var guide := i != null and etape.cible == i
	var dit := i.texte() if i else ""
	if i == null or not await _viser(i):
		return false
	if guide and (etape.cible != null and etape.cible != i or i.texte() != dit and i.nom.contains("pont")):
		return false
	return await super(i)


func _court(nom: String) -> String:
	var l := Array(nom.split(":")).filter(func(x: String) -> bool: return not x.is_valid_int() and not (x.length() > 1 and x[0] in ["j", "t"] and x.substr(1).is_valid_int()))
	return ":".join(l)


func _se_poster(v: Voiture) -> void:
	var p := v.global_position + Vector3(0, 0.9, 0)
	var proche := func(c: Vector3) -> bool: return Vector2(c.x - p.x, c.z - p.z).length() < Jeu.DISTANCE_PORTIERE - 0.25
	if not proche.call(jeu.pieton.global_position):
		var l := _chemin(jeu.pieton.global_position, p, proche)
		if l.is_empty() or not await _marcher(l):
			_sans_chemin["voiture"] = int(_sans_chemin.get("voiture", 0)) + 1
			dire("SANS CHEMIN jusqu'à la voiture à %s, depuis %s" % [v.global_position, jeu.pieton.global_position])
			await super(v)
			return
	await _regarder(func() -> Vector3: return v.global_position + Vector3(0, 0.9, 0), func() -> bool:
		return jeu.pieton.direction_regard().angle_to((p - jeu.pieton.tete.global_position).normalized()) < 0.15, 5.0)


func _trajet() -> void:
	pass


# ═══════════ Conduire ═══════════

## Gâchettes et stick gauche, d'après ce que ferait le pilote simple ; il corrige toutes les 0,1 s, avec le même pouce.
func _conduire(v: Voiture, points: Array[Vector3]) -> void:
	LigneTouches.apprendre("volant", "conduire")
	var l := points.duplicate()
	# comme un joueur qui regarde autour de lui : depuis une place après la porte, il recule droit d'abord, puis prend la porte
	var g_ici := jeu.atelier.zone_travail()
	var tr := ManoeuvreAuto.trajet(jeu, v, g_ici, v.global_position, v.physique.ry, points[-1], float(Garage.de_zone(g_ici).cap_pont())) if Garage.de_zone(g_ici) != null else []
	if not tr.is_empty():
		if int(tr[0][1]) < 0:
			var depart := v.global_position
			var recul := ManoeuvreAuto.longueur([tr[0]])
			for t in 60 * 20:
				if v.global_position.distance_to(depart) > recul - 0.4:
					break
				_axe(JOY_AXIS_TRIGGER_LEFT, 0.5 if v.vitesse_kmh() < 7.0 else 0.0)
				await get_tree().physics_frame
			await _freiner(v)
		var poses: Array = tr[-1][0]
		l.clear()
		for i in range(20, poses.size() - 20, 20):
			var c := float(poses[i][2])
			l.append(Vector3(float(poses[i][0]) + sin(c) * v.physique.WB * 0.5, 0, float(poses[i][1]) + cos(c) * v.physique.WB * 0.5))
		l.append(points[-1])
	else:
		dire("PAS DE TRAJET jusqu'au pont depuis %s" % v.global_position)
	var fixe := 0
	var reculs := 0
	for t in 60 * 60:
		var pos := Vector3(v.physique.x, 0, v.physique.z)
		while l.size() > 1 and Vector2(l[0].x - pos.x, l[0].z - pos.z).length() < 3.0:
			l.pop_front()
		var d := Vector2(l[0].x - pos.x, l[0].z - pos.z)
		var ecart := wrapf(atan2(d.x, d.y) - v.physique.ry, -PI, PI)
		var vise := 6.0 if l.size() == 1 else 11.0
		if l.size() == 1 and (d.length() < 0.5 or absf(ecart) > PI * 0.5):
			break
		if t % 6 == 0:
			_axe(JOY_AXIS_LEFT_X, clampf(-ecart * 2.0 * (1.0 + _de.randfn() * 0.15), -1.0, 1.0))
			var gaz := clampf((vise - v.vitesse_kmh()) * 0.1, -0.6, 0.55)
			_axe(JOY_AXIS_TRIGGER_RIGHT, maxf(0.0, gaz))
			_axe(JOY_AXIS_TRIGGER_LEFT, maxf(0.0, -gaz) if v.vitesse_kmh() > 2.0 else 0.0)
		fixe = fixe + 1 if v.vitesse_kmh() < 0.5 and t > 60 else 0
		if fixe > 70:                      # une voiture devant : il recule en contre-braquant, puis reprend
			fixe = 0
			reculs += 1
			dire("BUTE EN VOITURE (%d) à %s, cap %.2f, vers %s · devant : %s" % [reculs, pos, v.physique.ry, l[0], jeu.voitures.filter(func(x: Voiture) -> bool: return is_instance_valid(x) and x != v and x.global_position.distance_to(v.global_position) < 6.5).map(func(x: Voiture) -> String: return "%s %s" % [x.name, x.global_position])])
			if reculs > 4:
				await _freiner(v)
				var g: Garage = Garage.par_zone.get(jeu.atelier.zone_travail(), jeu.garage)
				v.placer(points[-1], g.cap_pont())
				_blocage("voiture posée sur le pont par le script")
				return
			_axe(JOY_AXIS_TRIGGER_RIGHT, 0.0)
			for k in 130:
				_axe(JOY_AXIS_LEFT_X, clampf(ecart * 2.0, -1.0, 1.0))
				_axe(JOY_AXIS_TRIGGER_LEFT, 0.55 if v.vitesse_kmh() < 6.0 else 0.0)
				await get_tree().physics_frame
			await _freiner(v)
		await get_tree().physics_frame
	await _freiner(v)


func _freiner(v: Voiture) -> void:
	_axe(JOY_AXIS_LEFT_X, 0.0)
	_axe(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	for t in 240:
		if v.vitesse_kmh() < 0.6:
			break
		_axe(JOY_AXIS_TRIGGER_LEFT, 0.5 if v.physique.u > 0.0 else 0.0)
		_axe(JOY_AXIS_TRIGGER_RIGHT, 0.5 if v.physique.u < 0.0 else 0.0)
		await get_tree().physics_frame
	_axe(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_axe(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _images(20)


func _reculer(v: Voiture, cour: Rect2) -> void:
	for t in 1200:
		if cour.grow(-0.8).has_point(Vector2(v.position.x, v.position.z)):
			break
		# garée un peu de travers sur le pont : il la redresse en reculant, pour passer la porte
		var ici := Garage.de_zone(jeu.atelier.zone_travail())
		if ici != null and t % 6 == 0:
			_axe(JOY_AXIS_LEFT_X, clampf(wrapf(ici.cap_pont() - v.physique.ry, -PI, PI) * 4.0 * (1.0 + _de.randfn() * 0.15), -1.0, 1.0))
		_axe(JOY_AXIS_TRIGGER_LEFT, 0.5 if v.vitesse_kmh() < 7.0 else 0.0)
		await get_tree().physics_frame
	await _freiner(v)
