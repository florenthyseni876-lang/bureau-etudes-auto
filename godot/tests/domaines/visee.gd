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
		["Viser chez le préparateur et chez le carrossier, voitures aux postes", _test_tuning],
		["Viser dans un logement et au magasin de pièces", _test_lieux],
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
	# ce que coûte le choix de la cible, trois voitures ouvertes
	var oeil := c + Vector3(2.0, 1.62, 1.0)
	var cout := INF
	for tour in 5:
		var t0 := Time.get_ticks_usec()
		for i in 200:
			jeu.interactions.mettre_a_jour(oeil, Vector3(sin(i * 0.1), -0.3, cos(i * 0.1)).normalized(), 0.0, true)
		cout = minf(cout, (Time.get_ticks_usec() - t0) / 200.0)
	return [r.is_empty(), "%d points, %d dans la liste ; choix de la cible : %.0f µs par image ; %s" % [l.size(), jeu.interactions.liste.size(), cout, " | ".join(r)]]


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
