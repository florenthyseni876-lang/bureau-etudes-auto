extends SuiteTests
## Les places de la cour de chaque garage (ville et régions) : d'une place, toutes les autres prises, la voiture va-t-elle au pont et en
## repart-elle, sans rien toucher, en deux manœuvres au plus (reculer, puis avancer vers la porte : ManoeuvreAuto) ? Et le client seul
## (ConducteurAuto, vraie physique) : arrive-t-il et repart-il sans toucher les autres ?
##   MESURE_COUR=1 : le tableau entier

const LOIN := Vector3(500.0, 0.0, 500.0)
const PART_MAX := 2000.0        ## µs de recherche dans une image, au plus


func tests() -> Array:
	return [
		["Places de la cour, garages de la ville : aller au pont et en repartir, toutes les autres places prises", _test_places.bind(false)],
		["Places de la cour, garages des régions", _test_places.bind(true)],
		["Le client reprend sa voiture le nez vers le garage (sur chaque pont, ou ressortie en marche arrière) : il recule, puis s'en va sans toucher", _test_nez_au_garage],
		["Chercher par où sortir, cour pleine, dans tous les garages : jamais plus de 2 ms dans une image", _test_temps, MESURE],
	]


func _garages(regions: bool) -> Array:
	var l := []
	if regions:
		for id: String in ["garage8", "garage9", "garage10", "garage11"]:
			var z := Monde.zone(id)
			if z.is_empty():
				continue
			if jeu.mode == "volant":
				jeu.descendre()
			jeu.pieton.placer(Vector3(float(z.x), 0, float(z.z) + 30.0), 0.0)
			await Regions.instance.preparer_autour(float(z.x), float(z.z), true)
			for i in 600:
				if Garage.de_zone(id) != null and jeu.atelier.garages.has(id):
					break
				await _images(1)
			if Garage.de_zone(id) != null:
				l.append(id)
	else:
		l = ["garage1", "garage2", "garage3", "garage4", "garage5", "garage6", "garage7", "tune1", "tune2"]
	return l


func _voiture(mdl: String) -> Voiture:
	var v := jeu.ajouter_voiture(Color.RED, LOIN, 0.0)
	v.changer_modele(mdl)
	return v


## {garage, place, ponts: atteints / en tout, recul, longueur}
func _mesurer(zone: String, mdl: String, autres: String) -> Array:
	var g: GarageAtelier = jeu.atelier.garages[zone]
	var v := _voiture(mdl)
	var bouchons: Array[Voiture] = []
	for i in g.places.size():
		bouchons.append(_voiture(autres))
	await _images(2)
	var l := []
	for i in g.places.size():
		for k in g.places.size():
			if k == i:
				bouchons[k].placer(LOIN + Vector3(10.0 * k, 0, 20.0), 0.0)
			else:
				bouchons[k].placer(g.places[k][0], g.places[k][1])
		v.placer(LOIN, 0.0)
		await _images(3)
		var r := {"zone": zone, "place": i, "mdl": mdl, "ponts": 0, "sur": g.ponts.size(), "recul": 0.0, "long": 0.0, "genes": []}
		for p in g.ponts:
			var tr := ManoeuvreAuto.trajet(jeu, v, zone, g.places[i][0], g.places[i][1], p.global_position, p.global_rotation.y)
			if tr.is_empty():
				continue
			r.ponts += 1
			r.long = maxf(r.long, ManoeuvreAuto.longueur(tr))
			if tr.size() > 1:
				r.recul = maxf(r.recul, ManoeuvreAuto.longueur([tr[0]]))
		if r.ponts < r.sur:                       # quelles places gênent, prises une par une
			for k in g.places.size():
				if k == i:
					continue
				for q in g.places.size():
					bouchons[q].placer(g.places[q][0] if q == k else LOIN + Vector3(10.0 * q, 0, 20.0), g.places[q][1])
				await _images(3)
				if g.ponts.any(func(p: PontElevateur) -> bool: return ManoeuvreAuto.trajet(jeu, v, zone, g.places[i][0], g.places[i][1], p.global_position, p.global_rotation.y).is_empty()):
					r.genes.append(k)
		# le client tout seul : il part de la place, les autres prises
		for k in g.places.size():
			bouchons[k].placer(g.places[k][0] if k != i else LOIN + Vector3(10.0 * k, 0, 20.0), g.places[k][1])
		for sens: String in ["depart", "arrivee"]:
			var ch: Array[Vector3] = g.chemin_depart.call(g.places[i][0]) if sens == "depart" else g.chemin_arrivee.call(i)
			v.placer(g.places[i][0] if sens == "depart" else ch[0], g.places[i][1] if sens == "depart" else g.cap_arrivee)
			await _images(3)
			var avant := bouchons.map(func(b: Voiture) -> Vector3: return b.global_position)
			var c := ConducteurAuto.new()
			jeu.add_child(c)
			c.vitesse_finale = 30.0 if sens == "depart" else 9.0
			if sens == "depart":
				c.demarrer(v, ch)
			else:
				c.demarrer(v, ch.slice(1), float(g.places[i][1]))
			var fini := [false]
			c.termine.connect(func() -> void: fini[0] = true)
			var t := 0
			while not fini[0] and t < 60 * 45:
				await get_tree().physics_frame
				t += 1
				if sens == "depart" and v.global_position.distance_to(g.places[i][0]) > 28.0:
					break
			var pousse := 0.0
			for k in bouchons.size():
				pousse = maxf(pousse, bouchons[k].global_position.distance_to(avant[k]))
			r[sens] = "ok" if pousse < 0.02 and c._temps < c.delai_max and c._bloque < 3.9 else ("touche" if pousse >= 0.02 else "bloqué")
			if sens == "arrivee":      # bien garée : à 1 m près, presque droite
				r.ecart = Vector2(v.global_position.x - g.places[i][0].x, v.global_position.z - g.places[i][0].z).length()
				r.cap = absf(wrapf(v.physique.ry - float(g.places[i][1]), -PI, PI))
				if r.arrivee == "ok" and (r.ecart > 1.2 or r.cap > 0.4):
					r.arrivee = "mal garée"
			c.queue_free()
			v.commande_externe = {}
			v.placer(LOIN, 0.0)
			await _images(2)
		l.append(r)
	jeu.retirer_voiture(v)
	for b in bouchons:
		jeu.retirer_voiture(b)
	return l


## Dans l'ordre de place_libre : tant qu'il reste une place, aucune voiture garée n'empêche une autre d'aller au pont. Et une voiture restée à une
## ancienne place (partie enregistrée) n'est jamais recouverte.
func _remplir(zone: String) -> Array[String]:
	var g: GarageAtelier = jeu.atelier.garages[zone]
	var r: Array[String] = []
	var la: Array[Voiture] = []
	for i in g.places.size():
		var k := g.place_libre(jeu.voitures)
		if k != i:
			r.append("%s : place %d donnée au lieu de %d" % [zone, k, i])
			break
		var v := _voiture("classea")
		v.placer(g.places[k][0], g.places[k][1])
		la.append(v)
		await _images(3)
		if i == g.places.size() - 1 and i > 0:
			break
		for w in la:
			for p in g.ponts:
				if ManoeuvreAuto.trajet(jeu, w, zone, w.global_position, w.physique.ry, p.global_position, p.global_rotation.y).is_empty():
					r.append("%s : %d voitures, la %de ne va pas au pont" % [zone, la.size(), la.find(w) + 1])
	if g.places.size() == 3:
		# ancienne place : 6 m derrière la première
		var cap := float(g.places[0][1])
		la[2].placer(g.places[0][0] - Vector3(sin(cap), 0, cos(cap)) * 6.0, cap)
		await _images(3)
		if g.place_libre(jeu.voitures) != -1:
			r.append("%s : une voiture à l'ancienne place serait recouverte" % zone)
	for v in la:
		jeu.retirer_voiture(v)
	await _images(2)
	return r


func _test_places(regions: bool) -> Array:
	jeu.atelier.arrivees_automatiques = false
	var fautes: Array[String] = []
	var n := 0
	var derriere := 0
	var vus := []                 # garage et nombre de places : aucune ne doit disparaître
	for zone: String in await _garages(regions):
		vus.append("%s %d" % [zone, jeu.atelier.garages[zone].places.size()])
		fautes.append_array(await _remplir(zone))
		for m: Array in [["clio4", "clio4"], ["classea", "trafic3"]]:
			for r: Dictionary in await _mesurer(zone, m[0], m[1]):
				n += 1
				if OS.has_environment("MESURE_COUR"):
					print("DEBUG %s;place %d;%s;%s;ponts %d/%d;recul %.0f;trajet %.0f;gênée par %s;part %s;arrive %s;à %.1f m, %.0f degrés" % [zone, r.place, r.mdl, jeu.atelier.garages[zone].places[r.place][0], r.ponts, r.sur, r.recul, r.long, r.genes, r.depart, r.arrivee, r.ecart, rad_to_deg(r.cap)])
				# la dernière remplie, derrière la première : en ville, celle-ci doit partir avant ; partout ailleurs, rien ne bloque
				var derniere: bool = not regions and int(r.place) == 2
				derriere += int(derniere and r.ponts < r.sur)
				if r.ponts < r.sur and not derniere or r.depart != "ok" or r.arrivee != "ok":
					fautes.append("%s place %d (%s) : ponts %d/%d, gênée par %s, part %s, arrive %s" % [zone, r.place, r.mdl, r.ponts, r.sur, r.genes, r.depart, r.arrivee])
	var attendus := ["garage8 3", "garage9 3", "garage10 3", "garage11 3"] if regions else ["garage1 3", "garage2 3", "garage3 2", "garage4 3", "garage5 2", "garage6 2", "garage7 2", "tune1 3", "tune2 3"]
	if vus != attendus:
		fautes.append("garages et places : %s" % [vus])
	return [fautes.is_empty() and n > 0, "%d cas ; place de derrière bloquée si celle de devant est prise, donc remplie en dernier : %d cas ; %s" % [n, derriere, " | ".join(fautes)]]


## Dans tous les garages : voiture rendue sur chaque pont, puis reculée d'un trait devant chaque porte ; la place de devant libre, puis prise.
func _test_nez_au_garage() -> Array:
	var a := jeu.atelier
	a.arrivees_automatiques = false
	Partie.minute = 600.0
	var fautes: Array[String] = []
	var n := 0
	var pire := 0.0
	ManoeuvreAuto.pire_image = 0
	for regions: bool in [false, true]:
		for zone: String in await _garages(regions):
			if zone.begins_with("tune"):           # les préparateurs ressortent la voiture eux-mêmes (clients_tuning)
				continue
			var g: GarageAtelier = a.garages[zone]
			var gm := Garage.de_zone(zone)
			var garee := _voiture("trafic3")
			for prise: bool in [false, true]:
				for i in g.ponts.size():
					for dehors: bool in [false, true]:
						var p := gm.W(gm.portes_u[mini(i, gm.portes_u.size() - 1)], -1.6) if dehors else g.ponts[i].global_position
						if prise:
							garee.placer(g.places[0][0], g.places[0][1])
							await _images(2)
						var o := a.faire_venir_client(true, {"travaux": ["batterie"], "mdl": ["clio4", "classea"][i % 2], "rend": false}, zone)
						a.accepter(o)
						var v := a.voiture_de(o)
						v.placer(Vector3(p.x, 0, p.z), gm.cap_pont())
						await _images(4)
						if dehors and prise and not ManoeuvreAuto._passe(jeu, v, [[v.physique.x, v.physique.z, v.physique.ry]], 0.0, 0.0):
							a._fin_client(o)            # la voiture garée est déjà dessus : rien à essayer
							continue
						var avant := garee.global_position
						var poses := ConducteurAuto.poses_de_force
						var k: Dictionary = a._scene[o.id]
						if k.get("client"):
							(k.client as Node).queue_free()
							k.client = null
						o.etat = "depart"
						a._client_repart(o)
						var t := 0
						while a._scene.has(o.id) and t < 60 * 70:
							await get_tree().physics_frame
							t += 1
							if is_instance_valid(v) and Vector2(v.global_position.x - p.x, v.global_position.z - p.z).length() > 30.0:
								break
						n += 1
						pire = maxf(pire, t / 60.0)
						var force := ConducteurAuto.poses_de_force > poses
						if force or t >= 60 * 70 or garee.global_position.distance_to(avant) > 0.02:
							fautes.append("%s, %s %d, place de devant %s : %s" % [zone, "devant la porte du pont" if dehors else "pont", i, "prise" if prise else "libre",
								ConducteurAuto.derniere_pose if force else "touche la voiture garée" if t < 60 * 70 else "ne part pas"])
						if a._scene.has(o.id):
							a._fin_client(o)
						await _images(2)
						garee.placer(LOIN, 0.0)
			jeu.retirer_voiture(garee)
	return [fautes.is_empty() and n > 30, "%d départs, le plus long %.0f s jusqu'à 30 m ; %s" % [n, pire, " | ".join(fautes)]]


## [plus longue part d'une image en µs, images] de la recherche `chercher`. Au-delà de la limite, on refait la même recherche et on garde le
## meilleur passage : une étape vraiment trop longue l'est à chaque fois, un hoquet de la machine non.
func _pire_part(chercher: Callable) -> Array:
	var mieux := [INF, 0]
	for essai in 3:
		ManoeuvreAuto.pire_image = 0
		var image := Engine.get_process_frames()
		await chercher.call()
		if ManoeuvreAuto.pire_image < float(mieux[0]):
			mieux = [ManoeuvreAuto.pire_image, Engine.get_process_frames() - image]
		if float(mieux[0]) < PART_MAX:
			break
	return mieux


func _test_temps() -> Array:
	jeu.atelier.arrivees_automatiques = false
	ManoeuvreAuto.pire_image = 0
	var pire := ["", 0.0, 0]
	var n := 0
	var sans := 0
	var postes := 0
	for regions: bool in [false, true]:
		for zone: String in await _garages(regions):
			var g: GarageAtelier = jeu.atelier.garages[zone]
			var gm := Garage.de_zone(zone)
			var v := _voiture("classea")
			var garees: Array[Voiture] = []
			for p: Array in g.places:
				garees.append(_voiture("trafic3"))
				garees[-1].placer(p[0], p[1])
			for p in g.ponts:
				v.placer(Vector3(p.global_position.x, 0, p.global_position.z), gm.cap_pont())
				await _images(3)
				var tr := []
				var temps: Array = await _pire_part(func() -> void:
					tr.assign(await ManoeuvreAuto.vers_la_rue(jeu, v, g, zone)))
				n += 1
				sans += int(tr.is_empty())
				if temps[0] > float(pire[1]):
					pire = [zone, temps[0], temps[1]]
			# l'entrée à un poste de préparation, depuis chaque place, les autres prises
			for i in g.places.size():
				garees[i].placer(LOIN, 0.0)
				v.placer(g.places[i][0], g.places[i][1])
				await _images(2)
				for p: Dictionary in EquipementsTuning.postes(jeu, zone, {} if zone.begins_with("tune") else {"banc": 1, "cabine": 1}):
					var temps: Array = await _pire_part(func() -> void:
						await ManoeuvreAuto.trajet_etale(jeu, v, zone, g.places[i][0], g.places[i][1], p.pos, p.cap))
					postes += 1
					if temps[0] > float(pire[1]):
						pire = ["%s, %s" % [zone, p.genre], temps[0], temps[1]]
				garees[i].placer(g.places[i][0], g.places[i][1])
			EquipementsTuning.retirer(zone)
			jeu.retirer_voiture(v)
			for x in garees:
				jeu.retirer_voiture(x)
			await _images(2)
	return [n > 20 and float(pire[1]) < PART_MAX, "%d sorties cherchées, %d sans issue tant que rien ne bouge ; %d entrées à un poste ; pire part d'une image %.2f ms (%s, étalée sur %d images)" % [n, sans, postes, float(pire[1]) / 1000.0, pire[0], pire[2]]]
