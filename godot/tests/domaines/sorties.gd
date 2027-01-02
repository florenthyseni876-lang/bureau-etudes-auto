extends "res://tests/domaines/cour.gd"
## Le client reprend sa voiture, dans tous les garages : il recule, prend la rue, et chercher son chemin ne ralentit pas une image.


func tests() -> Array:
	return [
		["Le client reprend sa voiture le nez vers le garage (sur chaque pont, ou ressortie en marche arrière) : il recule, puis s'en va sans toucher", _test_nez_au_garage],
		["Chercher par où sortir, cour pleine, dans tous les garages : jamais plus de 2 ms dans une image", _test_temps, MESURE],
	]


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
							if is_instance_valid(v) and Vector2(v.global_position.x - p.x, v.global_position.z - p.z).length() > 20.0:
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
	return [fautes.is_empty() and n > 30, "%d départs, le plus long %.0f s jusqu'à 20 m ; %s" % [n, pire, " | ".join(fautes)]]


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
				var image := Engine.get_process_frames()
				var avant := ManoeuvreAuto.pire_image
				ManoeuvreAuto.pire_image = 0
				var tr: Array = await ManoeuvreAuto.vers_la_rue(jeu, v, g, zone)
				if ManoeuvreAuto.pire_image >= 2000:      # machine occupée ? une deuxième fois
					ManoeuvreAuto.pire_image = 0
					await ManoeuvreAuto.vers_la_rue(jeu, v, g, zone)
				n += 1
				sans += int(tr.is_empty())
				if ManoeuvreAuto.pire_image > float(pire[1]):
					pire = [zone, ManoeuvreAuto.pire_image, Engine.get_process_frames() - image]
				ManoeuvreAuto.pire_image = maxi(avant, ManoeuvreAuto.pire_image)
			# l'entrée à un poste de préparation, depuis chaque place, les autres prises
			for i in g.places.size():
				garees[i].placer(LOIN, 0.0)
				v.placer(g.places[i][0], g.places[i][1])
				await _images(2)
				for p: Dictionary in EquipementsTuning.postes(jeu, zone, {} if zone.begins_with("tune") else {"banc": 1, "cabine": 1}):
					ManoeuvreAuto.pire_image = 0
					var image := Engine.get_process_frames()
					await ManoeuvreAuto.trajet_etale(jeu, v, zone, g.places[i][0], g.places[i][1], p.pos, p.cap)
					if ManoeuvreAuto.pire_image >= 2000:
						ManoeuvreAuto.pire_image = 0
						await ManoeuvreAuto.trajet_etale(jeu, v, zone, g.places[i][0], g.places[i][1], p.pos, p.cap)
					postes += 1
					if ManoeuvreAuto.pire_image > float(pire[1]):
						pire = ["%s, %s" % [zone, p.genre], ManoeuvreAuto.pire_image, Engine.get_process_frames() - image]
				garees[i].placer(g.places[i][0], g.places[i][1])
			EquipementsTuning.retirer(zone)
			jeu.retirer_voiture(v)
			for x in garees:
				jeu.retirer_voiture(x)
			await _images(2)
	return [n > 20 and float(pire[1]) < 2000.0, "%d sorties cherchées, %d sans issue tant que rien ne bouge ; %d entrées à un poste ; pire part d'une image %.2f ms (%s, étalée sur %d images)" % [n, sans, postes, float(pire[1]) / 1000.0, pire[0], pire[2]]]
