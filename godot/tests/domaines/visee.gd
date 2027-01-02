extends SuiteTests
## Tout ce qui se vise à pied (Interactions) : depuis les endroits où l'on peut se tenir, regarder un point donne-t-il ce point ?
## Pour chaque lieu : chaque point visible, l'œil partout autour où le joueur tient debout ou baissé et voit le point ; le regard exact, puis à
## 2 degrés ; puis l'œil bougé de 2 cm, pour voir si la cible change presque sans bouger.
##   BALAYAGE=1 : la liste entière, point par point (sinon, ce qui ne va pas seulement).

const DISTANCES := [0.7, 1.1, 1.6, 2.2]
const CAPS := 12
const DEBOUT := 1.62
const BAISSE := 0.95
const COUP_D_OEIL := 0.0349          ## 2 degrés


func tests() -> Array:
	return [
		["Viser dans un garage plein, outils pris : trois ponts occupés, clients, comptoir, étagère, établi, ordinateur, servantes (Ventoux)", _test_garage.bind(true)],
		["Viser dans un garage plein, sans les outils, une voiture en panne capot ouvert : ce qui manque, « Inspecter »", _test_garage.bind(false)],
		["À pied dans chaque garage, une voiture sur chaque pont : tous les gestes et les commandes ont un endroit où aller se mettre", _test_a_pied],
		["À pied dans les garages des régions : de même", _test_a_pied.bind(true)],
		["À pied chez le préparateur et le carrossier : chaque commande, à chaque poste, geste après geste", _test_a_pied_tuning],
		["Viser chez le préparateur et chez le carrossier, voitures aux postes", _test_tuning],
		["Viser dans un logement et au magasin de pièces", _test_lieux],
		["Viser cinq écrous au stick droit, joueur simulé au pouce imparfait : avec et sans « Stick précis »", _test_stick, MESURE],
	]


func _tient(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var c := CylinderShape3D.new()
	c.radius = 0.26
	c.height = 1.2
	q.shape = c
	q.transform = Transform3D(Basis(), Vector3(p.x, p.y + 0.95, p.z))
	q.collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
	q.exclude = [jeu.pieton.get_rid()]
	# le sol de la ville est un corps sans fond : dans une salle en sous-sol, il ne compte pas
	return jeu.get_world_3d().direct_space_state.intersect_shape(q, 8).all(func(x: Dictionary) -> bool: return (x.collider as Node).name == "CorpsSol")


func _voit(oeil: Vector3, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(oeil, p, Outils3D.COUCHE_MURS)
	q.exclude = [jeu.pieton.get_rid()]
	var r := jeu.get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty() or (r.position as Vector3).distance_to(p) < (1.1 if p.y < -5.0 else 0.45)      # un lit est un meuble large, son point est au milieu


## Le même nom pour les points qui se valent : les écrous d'une roue, les vis d'une pièce.
func _famille(nom: String) -> String:
	var l := Array(nom.split(":"))
	while l.size() > 2 and str(l[-1]).is_valid_int():
		l.pop_back()
	return ":".join(l)


## Balaye les points visibles à moins de `rayon` m de `centre`. Renvoie les lignes {nom, texte, places, exact, pres, tremble, par}.
func _balayer(centre: Vector3, rayon: float, sol := 0.0) -> Array:
	var inter := jeu.interactions
	var l := []
	var vise := func(oeil: Vector3, regard: Vector3) -> Interactif:
		inter.cible = null                    # sans l'avantage de la cible d'avant : chaque regard est le premier
		inter.mettre_a_jour(oeil, regard, 0.0, true)
		return inter.cible
	for it: Interactif in inter.liste.duplicate():
		if it.noeud == null or not is_instance_valid(it.noeud) or not it.noeud.is_inside_tree() or Vector2(it.position().x - centre.x, it.position().z - centre.z).length() > rayon or absf(it.position().y - centre.y) > 6.0 or not it.est_visible():
			continue
		var p := it.position()
		var e := {"nom": it.nom, "texte": it.texte(), "places": 0, "exact": 0, "pres": 0, "essais": 0, "tremble": 0, "par": {}, "parPres": {}, "raison": it.pourquoi_pas(), "secondaire": it.secondaire, "geste": it.geste}
		for dist: float in DISTANCES:
			for c in CAPS:
				var pied := Vector3(p.x + sin(c * TAU / CAPS) * dist, sol, p.z + cos(c * TAU / CAPS) * dist)
				if not _tient(pied):
					continue
				for h: float in [DEBOUT, BAISSE]:
					var oeil := pied + Vector3(0, h, 0)
					var d := oeil.distance_to(p)
					if d > it.portee or d < 0.3 or not _voit(oeil, p):
						continue
					var droit := (p - oeil) / d
					if absf(droit.y) > 0.97:
						continue
					e.places += 1
					var t: Interactif = vise.call(oeil, droit)
					if t == it:
						e.exact += 1
					else:
						var n := _famille(t.nom) if t else "rien"
						e.par[n] = int(e.par.get(n, 0)) + 1
					var axe := droit.cross(Vector3.UP).normalized()
					for x: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						e.essais += 1
						var u: Interactif = vise.call(oeil, droit.rotated(Vector3.UP, x.x * COUP_D_OEIL).rotated(axe, x.y * COUP_D_OEIL))
						if u == it or u != null and _famille(u.nom) == _famille(it.nom):
							e.pres += 1
						else:
							var n := _famille(u.nom) if u else "rien"
							e.parPres[n] = int(e.parPres.get(n, 0)) + 1
					# l'œil bouge de 2 cm, le regard ne bouge pas : la cible ne doit pas sauter ailleurs
					for x: Vector3 in [axe * 0.02, -axe * 0.02]:
						var u: Interactif = vise.call(oeil + x, droit)
						if t == it and u != it and (u == null or _famille(u.nom) != _famille(it.nom)):
							e.tremble += 1
							break
		l.append(e)
	return l


func _dire(lieu: String, l: Array) -> void:
	if not OS.has_environment("BALAYAGE"):
		return
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.pres) / maxf(1.0, a.essais) < float(b.pres) / maxf(1.0, b.essais))
	for e: Dictionary in l:
		print("DEBUG %s;%s;%s;places %d;exact %d %%;à 2° %d %%;tremble %d;%s;%s;%s" % [lieu, e.nom, str(e.texte).left(60), e.places, roundi(100.0 * e.exact / maxf(1.0, e.places)), roundi(100.0 * e.pres / maxf(1.0, e.essais)), e.tremble, e.par, e.parPres, str(e.raison).left(50)])


func _juger(lieu: String, l: Array) -> Array[String]:
	_dire(lieu, l)
	var r: Array[String] = []
	for e: Dictionary in l:
		if e.places == 0:
			r.append("%s : aucune place d'où le viser" % e.nom)
		elif e.exact == 0:
			r.append("%s : jamais atteint (%s)" % [e.nom, e.par])
	return r


func _pres_de(p: Vector3) -> void:
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.pieton.placer(Vector3(p.x, 0.0, p.z), 0.0)


func _garage_plein(outils: bool) -> Garage:
	var a := jeu.atelier
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys() if outils else [])
	(jeu.get_meta("carriere") as Carriere).embaucher("ventoux")
	a.arrivees_automatiques = false
	Partie.minute = 600.0
	a.gestes_detailles = true
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 5000.0
	var g := Garage.de_zone("garage2")
	var travaux := [["pneus"], ["huile", "filtre_huile"], ["batterie", "courroie_acc", "bougies", "filtre_air"]]
	for i in 3:
		var options := {"travaux": travaux[i], "mdl": ["clio4", "golf7", "p208"][i], "rend": false}
		if i == 2 and not outils:             # en panne, cause pas encore trouvée : on inspecte, aucun geste n'est branché
			options = {"symp": "voyant", "mdl": "p208", "rend": false}
		var o := a.faire_venir_client(true, options, "garage2")
		a.accepter(o)
		var v := a.voiture_de(o)
		v.placer(Vector3(g.ponts[i].global_position.x, 0, g.ponts[i].global_position.z), g.ponts[i].global_rotation.y)
		await _images(6)
		if i == 1:
			g.ponts[i].regler_hauteur(PontElevateur.HAUT, v)
		if i == 2:
			a.basculer_capot(o)
	for i in 2:
		a.faire_venir_client(true, {"tpl": "essuie"}, "garage2").etat = "accueil"
	_pres_de(g.ponts[1].global_position + Vector3(2.6, 0, 0))
	await _images(90)
	return g


## La part des places d'où le regard exact donne ce point.
func _part(e: Dictionary) -> float:
	return float(e.exact) / maxf(1.0, e.places)


## Sans vouloir bouger, une seconde devant chaque geste : 1 cm et 0,35 degré de flottement. Sauts de cible par place et par seconde.
func _flottement(centre: Vector3) -> float:
	var inter := jeu.interactions
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 5
	var sauts := 0
	var places := 0
	for it: Interactif in inter.liste.duplicate():
		if not is_instance_valid(it.noeud) or not it.noeud.is_inside_tree() or it.position().distance_to(centre) > 24.0 or not it.est_visible() or not (it.geste or it.secondaire):
			continue
		var p := it.position()
		for k in CAPS:
			var pied := Vector3(p.x + sin(k * TAU / CAPS) * 1.1, 0.0, p.z + cos(k * TAU / CAPS) * 1.1)
			var oeil := pied + Vector3(0, DEBOUT, 0)
			if not _tient(pied) or oeil.distance_to(p) > it.portee or not _voit(oeil, p):
				continue
			var droit := (p - oeil).normalized()
			inter.cible = null
			inter.mettre_a_jour(oeil, droit, 0.0, true)
			if inter.cible != it:
				continue
			places += 1
			var avant := it
			var de := Vector3.ZERO
			var dr := Vector2.ZERO
			for image in 60:
				de = de * 0.95 + Vector3(hasard.randfn(), hasard.randfn(), hasard.randfn()) * 0.0031
				dr = dr * 0.95 + Vector2(hasard.randfn(), hasard.randfn()) * 0.0019
				inter.mettre_a_jour(oeil + de, droit.rotated(Vector3.UP, dr.x).rotated(droit.cross(Vector3.UP).normalized(), dr.y), 0.0, true)
				sauts += int(inter.cible != avant)
				avant = inter.cible
	return sauts / maxf(1.0, places)


## La fenêtre d'un endroit de la voiture se prend-elle, en regardant autour de son point depuis un endroit où l'on tient ?
func _fenetre_prise(nom: String) -> bool:
	var inter := jeu.interactions
	for it: Interactif in inter.liste:
		if it.nom != nom:
			continue
		var p := it.position()
		for c in CAPS:
			var pied := Vector3(p.x + sin(c * TAU / CAPS) * 1.5, 0.0, p.z + cos(c * TAU / CAPS) * 1.5)
			var oeil := pied + Vector3(0, DEBOUT, 0)
			if not _tient(pied) or oeil.distance_to(p) > it.portee:
				continue
			for a in range(-5, 6):
				for b in range(-5, 6):
					var droit := (p - oeil).normalized()
					inter.cible = null
					inter.mettre_a_jour(oeil, droit.rotated(Vector3.UP, a * 0.05).rotated(droit.cross(Vector3.UP).normalized(), b * 0.05), 0.0, true)
					if inter.cible == it:
						return true
	return false


func _test_garage(outils: bool) -> Array:
	var g := await _garage_plein(outils)
	var c := g.ponts[1].global_position
	var l := _balayer(c, 24.0)
	_dire("garage, %s" % ("outils pris" if outils else "sans outils"), l)
	var r: Array[String] = []
	for e: Dictionary in l:
		var nom := str(e.nom)
		var seuil := 0.9                      # comptoir, étagère, commandes, écrous : presque partout
		if nom.begins_with("atelier:j"):
			seuil = 0.0                       # fenêtre d'un endroit de la voiture : les gestes passent devant, elle se prend à côté (_fenetre_prise)
		elif e.secondaire:
			seuil = 0.0 if outils else 0.25   # « Inspecter » : derrière un geste faisable, jamais devant ; sans geste, il se vise
		elif nom.contains(":roue:"):
			seuil = 0.25                      # derrière ses propres écrous tant qu'il en reste
		elif str(e.raison) != "" or nom.begins_with("pieces:"):
			seuil = 0.6                       # petites pièces serrées sous le capot : il faut se placer
		if e.places == 0 or _part(e) < seuil:
			r.append("%s : %d %% de %d places (%s)" % [nom, roundi(100.0 * _part(e)), e.places, e.par])
		if nom.begins_with("atelier:j") and not _fenetre_prise(nom):
			r.append("%s : fenêtre hors d'atteinte" % nom)
	var sauts := _flottement(c)
	if sauts > 0.25:                      # 0,67 sans avantage à la cible actuelle, 0,11 avec un demi-degré
		r.append("la cible saute %.2f fois par seconde sans bouger" % sauts)
	# ce que coûte le choix de la cible, trois voitures ouvertes
	var oeil := c + Vector3(2.0, 1.62, 1.0)
	var cout := INF
	for tour in 5:
		var t0 := Time.get_ticks_usec()
		for i in 200:
			jeu.interactions.mettre_a_jour(oeil, Vector3(sin(i * 0.1), -0.3, cos(i * 0.1)).normalized(), 0.0, true)
		cout = minf(cout, (Time.get_ticks_usec() - t0) / 200.0)
	return [r.is_empty(), "%d points, %d dans la liste ; sans bouger, la cible saute %.2f fois par seconde ; choix de la cible : %.0f µs par image ; %s" % [l.size(), jeu.interactions.liste.size(), sauts, cout, " | ".join(r)]]


func _test_tuning() -> Array:
	var t := Tuning.de(jeu)
	t.clients.hasard = false
	jeu.atelier.arrivees_automatiques = false
	Partie.minute = 600.0
	jeu.atelier.xp = {"preparation": 5000.0, "moteur": 900.0, "liaison": 900.0, "entretien": 900.0}
	jeu.atelier.reputation = 80.0
	var r: Array[String] = []
	var n := 0
	for x: Array in [["prepa", "tune1", ["stage1x", "stage2"]], ["style", "tune2", []]]:
		t.carriere.embaucher(x[0])
		var g := Garage.de_zone(x[1])
		for k in 2:
			var o := t.clients.creer({"zone": x[1], "instantane": true})
			if not o.is_empty():
				t.clients.accepter(o)
		_pres_de(g.W(5.0, 8.0))
		await _images(120)
		var l := _balayer(Vector3(g.interieur.get_center().x, 0, g.interieur.get_center().y), 22.0)
		n += l.size()
		r.append_array(_juger(x[1], l))
	return [r.is_empty(), "%d points ; %s" % [n, " | ".join(r)]]


func _test_lieux() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var z: Dictionary = Monde.zone("pieces")
	var r: Array[String] = []
	_pres_de(Vector3(float(z.x), 0, float(z.z) - 12.0))
	await _images(30)
	var l := _balayer(Vector3(float(z.x), 0, float(z.z)), 20.0)
	var n := l.size()
	r.append_array(_juger("pieces", l))
	_pres_de(Vector3((Monde.zone("appart").porte as Vector2).x, 0, (Monde.zone("appart").porte as Vector2).y))
	await _images(5)
	var lo := jeu.find_children("*", "Logements", true, false)
	var non := (lo[0] as Logements).entrer("appart") if not lo.is_empty() else "pas de logements"
	await _images(60)
	l = _balayer(jeu.pieton.global_position, 30.0, jeu.pieton.global_position.y)
	n += l.size()
	r.append_array(_juger("logement", l))
	return [r.is_empty() and non == "" and car != null, "%d points ; %s %s" % [n, non, " | ".join(r)]]


## Vitesse du regard (rad/s, à droite et en bas) pour une poussée du stick, selon le réglage essayé. 0 : sans « Stick précis », 2 : avec.
##   1 ralenti : moitié moins vite quand le geste faisable visé, ou presque visé (4 degrés), est là ; la caméra ne bouge jamais seule
##   2 courbe : la zone morte ne fait plus partir à 22 degrés par seconde, petite poussée = petite vitesse, à fond rien ne change
##   3 les deux
func _vitesse_stick(reglage: int, s: Vector2, pres: bool) -> Vector2:
	var l := minf(s.length(), 1.0)
	if l <= 0.15:
		return Vector2.ZERO
	var v := Reglages.courbe_stick(s, 0.15) if reglage in [2, 3] else s / s.length() * l
	return Vector2(v.x * 2.6, v.y * 1.9) * (0.5 if reglage in [1, 3] and pres else 1.0)


## Un joueur à la manette : toutes les 0,15 s il revoit l'écart et pousse le stick pour le combler, d'après ce qu'il voyait 0,18 s plus tôt ;
## son pouce se trompe de 18 % et ne tient pas une poussée plus fine que 0,05. Il relâche quand l'écrou est annoncé, attend 0,2 s, puis agit.
func _au_stick(reglage: int, de: RandomNumberGenerator, oeil: Vector3, points: Array, t_max := 12.0) -> Array:
	var inter := jeu.interactions
	inter.cible = null
	var premier: Vector3 = ((points[0] as Interactif).position() - oeil).normalized()
	var lacet := atan2(premier.x, premier.z) + de.randf_range(0.2, 0.45) * (1.0 if de.randf() < 0.5 else -1.0)
	var haut := asin(premier.y) + de.randf_range(0.05, 0.2)
	var temps := []
	var depasse := 0
	for it: Interactif in points:
		var t := 0
		var tenu := 0
		var s := Vector2.ZERO
		var vus: Array[Vector2] = []
		var annonces: Array[bool] = []
		var cote := 0.0
		while t < int(t_max * 60.0):
			var regard := Vector3(sin(lacet) * cos(haut), sin(haut), cos(lacet) * cos(haut))
			inter.mettre_a_jour(oeil, regard, 0.0, true)
			var d := (it.position() - oeil).normalized()
			vus.append(Vector2(wrapf(atan2(d.x, d.z) - lacet, -PI, PI), asin(d.y) - haut))
			var ici := inter.cible == it
			annonces.append(ici)
			tenu = tenu + 1 if ici else 0
			if tenu >= 12 and s == Vector2.ZERO:
				break
			if t % 9 == 0:
				var e := vus[maxi(0, vus.size() - 11)]
				if annonces[maxi(0, annonces.size() - 11)]:      # il le voit annoncé, avec le même retard
					s = Vector2.ZERO
				else:
					# il connaît sa manette : il vise la poussée qui comblerait 70 % de l'écart en 0,25 s
					var veut := Vector2(e.x, e.y) * 0.7 / 0.25
					var l := clampf(maxf(absf(veut.x) / 2.6, absf(veut.y) / 1.9), 0.0, 1.0)
					if reglage in [2, 3]:
						l = 0.15 + 0.85 * pow(l, 1.0 / 1.7)
					l = clampf(snappedf(maxf(l, 0.2), 0.05) * (1.0 + de.randfn() * 0.18), 0.0, 1.0)
					s = Vector2(veut.x / 2.6, veut.y / 1.9).normalized() * l
					s = s.rotated(de.randfn() * 0.12)
				if cote != 0.0 and signf(e.x) != cote and absf(e.x) > 0.01:
					depasse += 1
				cote = signf(e.x)
			var pres := inter.cible != null and inter.cible.geste and inter.cible.pourquoi_pas() == "" and (inter.cible.position() - oeil).normalized().angle_to(regard) < 0.07
			var v := _vitesse_stick(reglage, s, pres)
			lacet += v.x / 60.0
			haut += v.y / 60.0
			t += 1
		temps.append(t / 60.0)
	return [temps, depasse]


func _test_stick() -> Array:
	var g := await _garage_plein(true)
	var inter := jeu.interactions
	var v := g.ponts[0].global_position
	var dit := []
	var moyennes := []
	for reglage in 4:
		var de := RandomNumberGenerator.new()
		de.seed = 11
		var somme := 0.0
		var rates := 0
		var n := 0
		var depasse := 0
		var series := []
		for essai in 60:
			var roue := essai % 4
			var ecrous := inter.liste.filter(func(i: Interactif) -> bool: return ":ecrou:%d:" % roue in i.nom and i.est_visible())
			ecrous = ecrous.slice(0, 5)
			if ecrous.size() < 4:
				continue
			if ecrous.size() < 5:                 # quatre écrous : il revient au premier
				ecrous.append(ecrous[0])
			var p: Vector3 = (ecrous[0] as Interactif).position()
			var dehors := signf(p.x - v.x)
			var oeil := Vector3(p.x + dehors * de.randf_range(0.8, 1.3), DEBOUT if essai % 2 else 1.05, p.z + de.randf_range(-0.5, 0.5))
			var r := _au_stick(reglage, de, oeil, ecrous)
			var total := 0.0
			for t: float in r[0]:
				total += t
				somme += t
				n += 1
				rates += int(t >= 11.9)
			series.append(total)
			depasse += int(r[1])
		series.sort()
		moyennes.append(somme / maxi(1, n))
		dit.append("%s : cinq écrous en %.1f s (9 sur 10 sous %.1f s), %.2f s par écrou, %d dépassements, %d manqués sur %d" % [["sans « Stick précis »", "ralenti (essai)", "avec « Stick précis »", "les deux (essai)"][reglage], series[series.size() / 2], series[int(series.size() * 0.9)], moyennes[-1], depasse, rates, n])
	return [moyennes.size() == 4 and moyennes[2] < moyennes[0] * 0.8, " ; ".join(dit)]


## Tout ce qu'on atteint en marchant depuis un endroit (corps de 30 cm de rayon, comme le joueur), par cases de 20 cm ; arrêt dès qu'on en est à
## `assez` mètres.
func _a_pied(g: Garage, depuis: Vector3, CASE := 0.2, assez := INF) -> Array[Vector3]:
	var tient := func(p: Vector3) -> bool:
		var q := PhysicsShapeQueryParameters3D.new()
		var c := CylinderShape3D.new()
		c.radius = 0.3
		c.height = 1.2
		q.shape = c
		q.transform = Transform3D(Basis(), Vector3(p.x, 1.0, p.z))
		q.collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
		q.exclude = [jeu.pieton.get_rid()]
		return jeu.get_world_3d().direct_space_state.intersect_shape(q, 4).all(func(x: Dictionary) -> bool: return (x.collider as Node).name == "CorpsSol")
	var vu := {Vector2i.ZERO: true}
	var file := [Vector2i.ZERO]
	var l: Array[Vector3] = []
	var zone := g.interieur.grow(1.5)
	while not file.is_empty():
		var c: Vector2i = file.pop_back()
		l.append(depuis + Vector3(c.x * CASE, 0, c.y * CASE))
		if Vector2(c).length() * CASE > assez:
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if vu.has(n):
				continue
			vu[n] = true
			var p := depuis + Vector3(n.x * CASE, 0, n.y * CASE)
			if zone.has_point(Vector2(p.x, p.z)) and tient.call(p):
				file.append(n)
	return l


func _avancer_travaux(o: Dictionary) -> void:
	for f: GestesTravail in jeu.atelier.familles_de(o):
		if f is GestesFreins:
			for w: Dictionary in f.e.w:
				w.n = (w.n as Array).map(func(_q: int) -> int: return 0)
		elif f is GestesVidange:
			f.e.rempli = true
			f.e.verse = (f as GestesVidange).capacite
		elif f is GestesPieces:
			f.e.pdoor = true


## Parmi ces cases, d'où regarder ce point le donne (ou un pareil) : [nombre, debout ou baissé, compté jusqu'à 30 ; nombre debout].
func _compter(cases: Array[Vector3], it: Interactif) -> Array:
	var inter := jeu.interactions
	var p := it.position()
	var ou := 0
	var debout := 0
	for c: Vector3 in cases:
		for haut: float in [DEBOUT, BAISSE]:
			var oeil := c + Vector3(0, haut, 0)
			if ou >= 30 or oeil.distance_to(p) > it.portee or not _voit(oeil, p):
				continue
			inter.cible = null
			inter.mettre_a_jour(oeil, (p - oeil).normalized(), 0.0, true)
			var bon: bool = inter.cible == it or inter.cible != null and _famille(inter.cible.nom) == _famille(it.nom)
			ou += int(bon)
			debout += int(bon and haut == DEBOUT)
	return [ou, debout]


## Préparateur et carrossier : chaque commande du catalogue, à chaque poste, geste après geste.
func _test_a_pied_tuning() -> Array:
	var t := Tuning.de(jeu)
	var c := t.clients
	c.hasard = false
	jeu.atelier.arrivees_automatiques = false
	jeu.atelier.gestes_detailles = true
	Partie.minute = 600.0
	jeu.atelier.xp = {"preparation": 5000.0, "moteur": 5000.0, "liaison": 5000.0, "entretien": 5000.0}
	jeu.atelier.reputation = 80.0
	if jeu.mode == "volant":
		jeu.descendre()
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	var gestes: GestesTuning = jeu.find_children("*", "GestesTuning", true, false)[0]
	var r: Array[String] = []
	var juste := {}
	var baisse := {}
	var n := 0
	var commandes := 0
	for x: Array in [["prepa", "tune1", "sport"], ["style", "tune2", "style"]]:
		t.carriere.embaucher(x[0])
		var g := Garage.de_zone(x[1])
		_pres_de(g.place_client)
		for tp: Array in Catalogues.tuning().modeles.filter(func(m: Array) -> bool: return m[2] in [x[2], "both"]):
			for e: Dictionary in tp[3]:
				if e.k == "part":
					jeu.atelier.stock.ajouter(x[1], Catalogues.TUNE + str(e.id), c.postes(x[1]).size())
			var l := []
			for k in c.postes(x[1]).size():
				var o := c.creer({"zone": x[1], "tpl": tp[0], "model": ["golfgti", "mustang"][k % 2], "instantane": true})
				if not o.is_empty():
					c.accepter(o)
					l.append(o)
			if l.is_empty():
				r.append("%s : commande %s impossible" % [x[1], tp[0]])
			commandes += l.size()
			for o: Dictionary in l:
				var v := c.voiture_de(o)
				jeu.pieton.placer(Vector3(g.place_client.x, 0, g.place_client.z), 0.0)
				if jeu.pieton.global_position.distance_to(v.global_position) > 14.0:
					jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 2.2, 0.0)
				await _images(3)
				var etape := -1
				var cases: Array[Vector3] = []
				for tour in 400:
					if c.finie(o):
						break
					var w: Dictionary = gestes.travaux.get(o.id, {})
					if w.is_empty():
						await _images(2)
						continue
					w.haut = w.cible
					w.capot = w.capot_cible
					await _images(2)
					if etape != int(o.step) * 10 + int(w.haut > 0.1):
						etape = int(o.step) * 10 + int(w.haut > 0.1)
						cases = _a_pied(g, Vector3(g.place_client.x, 0, g.place_client.z))
					var la := jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with("prepa:%s:" % o.id) and i.est_visible())
					if la.is_empty():
						r.append("%s %s étape %d : plus aucun geste" % [x[1], tp[0], o.step])
						break
					for it: Interactif in la:
						var vu := _compter(cases, it)
						n += 1
						var nom := "%s poste %d %s %s · %s" % [x[1], int(o.slot), str(o.mdl), str(o.steps[int(o.step)].txt), ":".join(Array(it.nom.split(":")).slice(2))]
						juste[nom] = vu[0]
						if vu[1] < 5:
							baisse[nom] = vu[1]
						if vu[0] == 0:
							r.append("%s : aucun endroit (%s)" % [nom, it.pourquoi_pas()])
					for it: Interactif in la:
						if is_instance_valid(it.noeud) and it.est_visible():
							it.action.call()
				if not c.finie(o):
					r.append("%s %s : pas finie, « %s » (%s)" % [x[1], tp[0], o.steps[int(o.step)].txt, c.etape(o, int(o.step)).get("msg", "")])
			for o: Dictionary in l:
				c.commandes.erase(o)
				c._liberer(o)
			await _images(4)
	var noms := juste.keys()
	noms.sort_custom(func(u: String, v: String) -> bool: return juste[u] < juste[v])
	return [r.is_empty() and n > 200, "%d commandes, %d gestes ; les plus étroits : %s ; moins de 5 places debout : %s ; %s" % [commandes, n, noms.slice(0, 8).map(func(k: String) -> String: return "%s %d" % [k, juste[k]]), baisse, " | ".join(r)]]


func _test_a_pied(regions := false) -> Array:
	var a := jeu.atelier
	var inter := jeu.interactions
	a.arrivees_automatiques = false
	a.gestes_detailles = true
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	Partie.minute = 600.0
	if jeu.mode == "volant":
		jeu.descendre()
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 5000.0
	var r: Array[String] = []
	var n := 0
	var juste := {}
	var faisables := {}
	var baisse := {}
	for x: Array in [["garage8", ""], ["garage9", ""], ["garage10", ""], ["garage11", ""]] if regions else [["garage1", "meca"], ["garage2", "ventoux"], ["garage3", "aurele"], ["garage4", "brivio"], ["garage5", ""], ["garage6", ""], ["garage7", ""]]:
		if x[1] != "":
			(jeu.get_meta("carriere") as Carriere).embaucher(x[1])
		if regions:
			var z := Monde.zone(x[0])
			jeu.pieton.placer(Vector3(float(z.x), 0, float(z.z) + 30.0), 0.0)
			await Regions.instance.preparer_autour(float(z.x), float(z.z), true)
			for i in 600:
				if Garage.de_zone(x[0]) != null and a.garages.has(x[0]):
					break
				await _images(1)
		var g := Garage.de_zone(x[0])
		for mdl: String in ["clio4", "classea", "trafic3"]:
			var l := []
			for p in g.ponts:
				var o := a.faire_venir_client(true, {"travaux": ["pneus", "huile", "filtre_huile", "filtre_hab"], "mdl": mdl, "rend": false}, x[0])
				a.accepter(o)
				a.voiture_de(o).placer(Vector3(p.global_position.x, 0, p.global_position.z), p.global_rotation.y)
				l.append(o)
			_pres_de(g.place_client)
			await _images(8)
			for o: Dictionary in l:
				a.basculer_capot(o)
			await _images(100)
			for o: Dictionary in l:            # le joueur monte une voiture, descend : il n'est pas coincé entre la voiture et le pont
				var sortie := a.voiture_de(o).point_de_sortie(jeu.get_world_3d().direct_space_state)
				var loin: Vector3 = _a_pied(g, Vector3(sortie.x, 0, sortie.z), 0.05, 6.0)[-1]
				if loin.distance_to(Vector3(sortie.x, 0, sortie.z)) < 5.9:
					r.append("%s %s : descendu à %s, il ne ressort pas" % [x[0], mdl, sortie])
			for temps: String in ["au sol", "en cours", "levée"]:
				for o: Dictionary in l:
					if temps == "en cours":           # portière ouverte, huile versée, écrous retirés : la jauge, la trappe du filtre, les roues
						_avancer_travaux(o)
					elif temps == "levée":
						a.pont_de(a.voiture_de(o)).regler_hauteur(PontElevateur.HAUT, a.voiture_de(o))
				await _images(40)
				var cases := _a_pied(g, Vector3(g.place_client.x, 0, g.place_client.z))
				for it: Interactif in inter.liste.duplicate():
					var commande: bool = it.noeud != null and g.ponts.any(func(p: PontElevateur) -> bool: return p.commande == it.noeud)
					var geste: bool = it.geste and l.any(func(o: Dictionary) -> bool: return ":%s:" % o.id in it.nom)
					if not (commande or geste) or not it.est_visible():
						continue
					var vu := _compter(cases, it)
					var ou: int = vu[0]
					var debout: int = vu[1]
					n += 1
					if it.pourquoi_pas() != "":        # pas encore faisable : il passe derrière ce qui l'est (la roue derrière ses écrous)
						continue
					var nom := "%s %s %s %s" % [x[0], mdl, temps, ":".join(Array(it.nom.split(":")).filter(func(m: String) -> bool: return m != l[0].id))]
					faisables[_famille(it.nom).get_slice(":", 0) + ":" + it.nom.split(":")[2] if geste else "pont"] = true
					juste[nom] = mini(ou, int(juste.get(nom, 99999)))
					if debout < 5:            # un débutant ne pense pas à se baisser
						baisse[nom] = debout
					if ou == 0:
						r.append("%s : aucun endroit (%s %s, %s)" % [it.nom, x[0], mdl, temps])
			for o: Dictionary in l:               # comme un départ, sans attendre la voiture
				for f: GestesTravail in a.familles_de(o):
					f.arreter()
				a._gestes.erase(o.id)
				inter.retirer_par_nom("atelier:%s:" % o.id)
				a._fin_client(o)
			await _images(4)
	var noms := juste.keys()
	noms.sort_custom(func(u: String, v: String) -> bool: return juste[u] < juste[v])
	return [r.is_empty() and n > 200, "%d points, dont %s ; les plus étroits (places d'où on l'a, comptées jusqu'à 30) : %s ; moins de 5 places debout : %s ; %s" % [n, ", ".join(faisables.keys()), noms.slice(0, 8).map(func(k: String) -> String: return "%s %d" % [k, juste[k]]), baisse, " | ".join(r)]]
