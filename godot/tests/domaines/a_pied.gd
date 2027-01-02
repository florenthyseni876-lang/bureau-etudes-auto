extends "res://tests/domaines/visee.gd"
## Tout geste a un endroit où aller se mettre, à pied, dans chaque garage, chez le préparateur et chez le carrossier.


func tests() -> Array:
	return [
		["À pied dans chaque garage, une voiture sur chaque pont : tous les gestes et les commandes ont un endroit où aller se mettre", _test_a_pied],
		["À pied dans les garages des régions : de même", _test_a_pied.bind(true)],
		["À pied chez le préparateur et le carrossier : chaque commande, à chaque poste, geste après geste", _test_a_pied_tuning],
	]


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
		else:                                   # sans emploi : les clients d'un autre garage que le sien s'en vont
			(jeu.get_meta("carriere") as Carriere).demissionner()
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
				if l.any(func(o: Dictionary) -> bool: return not a.ordres.has(o)):
					r.append("%s %s : le client est parti, rien n'a été regardé" % [x[0], mdl])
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
