class_name PersonnelLieux
extends Node
## Les gens qui travaillent dans les lieux où le joueur n'est pas patron, pendant les heures d'ouverture : une personne à l'accueil
## de chaque garage, un ou deux mécaniciens au fond des grands, un conseiller au bureau de vente de chaque concession (le vendeur
## devant la porte reste celui de Vitrines). Décor : aucune collision, rien d'enregistré, les mêmes personnes chaque jour.
##
## Dans un garage au joueur, l'équipe est celle qu'il a embauchée (Employes) : personne ici, il est seul s'il n'a personne. Un
## garage à vendre est vide. Chacun s'écarte quand le joueur a besoin de sa place (comptoir, établi, étagère).

const VU := 55.0                 ## on n'existe qu'à moins de cette distance (m)
const SALUT := 7.0
const PLACE := 1.15              ## le joueur est à ma place : je m'écarte
const GRANDS: Array[String] = ["garage2", "garage3", "garage4", "tune1", "tune2"]

var jeu: Jeu
## clé → {perso, zone, role, ici, vers (ce qu'il regarde au travail), ecart (où il se range), a_l_ecart, vu, phase}
var gens := {}
var _t := 0.0


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	suivre()


func _joueur() -> Vector3:
	return jeu.voiture_conduite.global_position if jeu.mode == "volant" and jeu.voiture_conduite else jeu.pieton.global_position


static func ouvert() -> bool:
	return Partie.minute >= ReglesAtelier.OUVERTURE and Partie.minute < ReglesAtelier.FERMETURE


## Quelqu'un travaille-t-il ici pour un autre patron que le joueur ?
func tenu(zone: String) -> bool:
	var car := jeu.get_meta("carriere") as Carriere if jeu.has_meta("carriere") else null
	if car and car.possede(zone):
		return false
	return not Monde.zone(zone).get("immo", false)


## Fait venir, partir et réagir tout le monde (cinq fois par seconde).
func suivre() -> void:
	var q := _joueur()
	var voulus := {}
	for zid: String in Garage.par_zone:
		var g: Garage = Garage.par_zone[zid]
		if is_instance_valid(g) and g.construit and g.comptoir and g.comptoir.global_position.distance_to(q) < VU and tenu(zid):
			_equipe(zid, g, voulus)
	for cm: Concession in get_tree().get_nodes_in_group("concessions"):
		if cm.construit and cm.conseiller != Vector3.INF and cm.conseiller.distance_to(q) < VU:
			voulus["conseil|" + cm.zone_id] = {"zone": cm.zone_id, "role": "conseil", "ici": cm.conseiller, "vers": cm.conseiller + cm.vers_clients, "ecart": cm.conseiller}
	for id: String in jeu.ville.guichets:
		var w: Dictionary = jeu.ville.guichets[id]
		if (w.ici as Vector3).distance_to(q) < VU:
			voulus["guichet|" + id] = {"zone": id, "role": "accueil", "ici": w.ici, "vers": w.vers, "ecart": w.ici, "portee": 11.0}
	for cle: String in gens.keys():
		var x: Dictionary = gens[cle]
		# à la fermeture, on ne disparaît pas sous les yeux du joueur
		if not is_instance_valid(x.perso):
			gens.erase(cle)
		elif not voulus.has(cle) or not ouvert() and (x.perso as Node3D).global_position.distance_to(q) > 16.0:
			(x.perso as Node).queue_free()
			gens.erase(cle)
	if ouvert():
		for cle: String in voulus:
			if not gens.has(cle):
				_embaucher(cle, voulus[cle])
	for cle: String in gens:
		_vivre(gens[cle], q)


func _equipe(zid: String, g: Garage, voulus: Dictionary) -> void:
	var dehors := ((g.place_client - g.comptoir.global_position) * Vector3(1, 0, 1)).normalized()
	var droite := Vector3.UP.cross(dehors)          # à droite du client
	# derrière le milieu du comptoir, à côté de l'écran : ni caché par lui, ni dans le passage du joueur qui vient servir
	var milieu := g.milieu_comptoir * Vector3(1, 0, 1)
	var ici := milieu - dehors * 0.78 - droite * 0.26
	voulus["accueil|" + zid] = {"zone": zid, "role": "accueil", "ici": ici, "vers": ici + dehors * 3.0, "ecart": ici - dehors * 0.6 - droite * 0.85}
	if not zid in GRANDS:
		return
	if g.etabli:
		var e := g.etabli.global_position * Vector3(1, 0, 1)
		var recul := (g.W(0, 0) - g.W(0, 1)).normalized()       # l'établi est au fond, tourné vers la rue
		var cote := Vector3.UP.cross(recul)
		voulus["etabli|" + zid] = {"zone": zid, "role": "etabli", "ici": e + recul * 0.72, "vers": e, "ecart": e + recul * 0.9 + cote * 1.7}
	if g.etagere and g.ponts.size() >= 3:
		var e := g.etagere.global_position * Vector3(1, 0, 1)
		var recul := (g.W(0, 0) - g.W(0, 1)).normalized()
		var cote := Vector3.UP.cross(recul)
		voulus["rayons|" + zid] = {"zone": zid, "role": "rayons", "ici": e + recul * 0.7 + cote * 0.4, "vers": e + cote * 0.4 - recul, "ecart": e + recul * 0.9 + cote * 2.0}


func _embaucher(cle: String, d: Dictionary) -> void:
	var p := Personnage.new()
	p.name = "Personnel_" + cle.replace("|", "_")
	var ap := ApparencePersonnage.de("maison|" + cle)
	var maison := couleur_maison(str(d.zone))
	ap.work = maison.to_rgba32() >> 8
	if d.role in ["accueil", "conseil"]:
		ap.habit = "veste" if d.role == "conseil" or str(d.zone) in ["garage3", "garage4"] else "chemise"
		ap.shirt = (maison if ap.habit == "chemise" else Color("23262d")).to_rgba32() >> 8
		p.habiller(ap, "ville")
	else:
		p.habiller(ap, "travail")
	add_child(p)
	p.global_position = d.ici
	p.regard = d.vers
	var v: Vector3 = d.vers - d.ici
	p.global_rotation.y = atan2(v.x, v.z)
	for g: GeometryInstance3D in p.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = minf(g.visibility_range_end, VU) if g.visibility_range_end > 0.0 else VU
	d.merge({"perso": p, "a_l_ecart": false, "vu": false, "phase": float(absi(cle.hash()) % 1000) * 0.06})
	gens[cle] = d


static func couleur_maison(zone: String) -> Color:
	var q := Monde.zone(zone)
	var c := Monde.couleur(int(q.get("enseigne", 0x2a5db0)))
	return c if c.get_luminance() > 0.1 else Color("3a3f4a")


func _vivre(x: Dictionary, q: Vector3) -> void:
	var p: Personnage = x.perso
	var a_pied := jeu.mode == "pieton"
	var d := p.global_position.distance_to(q)
	# céder la place, puis la reprendre quand le joueur s'éloigne
	var gene: bool = a_pied and (q * Vector3(1, 0, 1)).distance_to(x.ici * Vector3(1, 0, 1)) < (PLACE + 0.7 if x.a_l_ecart else PLACE)
	if gene != x.a_l_ecart and x.ecart != x.ici:
		x.a_l_ecart = gene
		var but: Array[Vector3] = [x.ecart if gene else x.ici]
		p.aller(but, x.vers)
	if p.en_marche():
		return
	if x.a_l_ecart:
		p.pose = "idle"
		p.regard = q
		return
	var t := Time.get_ticks_msec() / 1000.0 + float(x.phase)
	match str(x.role):
		"accueil":
			# de l'autre côté du comptoir, tout près : on regarde le client ; il entre : on lui fait signe
			var portee: float = x.get("portee", SALUT)      # derrière une vitrine, on voit venir de plus loin
			if a_pied and d < portee:
				if not x.vu:
					x.vu = true
					x.salut = t
				p.regard = q
				p.pose = "salue" if t - float(x.get("salut", -9.0)) < 2.2 and d > 2.6 else ("discute" if d < 2.6 and fmod(t, 9.0) < 3.0 else "idle")
				p.humeur = 0.6
				return
			if d > portee + 5.0:
				x.vu = false
			p.humeur = 0.0
			p.regard = x.vers
			p.pose = "telephone" if fmod(t, 34.0) > 23.0 else "clavier"
		"conseil":
			p.regard = q if a_pied and d < SALUT else x.vers
			p.pose = "parle" if a_pied and d < 3.5 else "assis"
		"etabli":
			p.regard = x.vers
			p.pose = "capot" if fmod(t, 29.0) < 23.0 else "idle"
		_:
			p.regard = x.vers
			p.pose = "dessous" if fmod(t, 21.0) < 9.0 else ("clavier" if fmod(t, 21.0) < 17.0 else "idle")
