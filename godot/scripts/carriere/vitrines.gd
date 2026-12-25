class_name Vitrines
extends Node
## Ce que l'on voit et vise dans une concession (js/45k §3 à §5) : les vraies voitures neuves du hall et de l'exposition avec leur prix,
## le vendeur qui salue et accueille, les occasions du parking. Tout ouvre le panneau de la concession (PanneauxConcession).
## Le bâtiment, les estrades et les places viennent de Concession ; les occasions exposées de Carriere.maj_parkings.
##   Vitrines.neuves(id, "hall" | "expo") → [[modèle, couleur]…] · guider(id) → repère sur la carte · liste() → concessions

## js/42d CONC : voitures neuves exposées [modèle, couleur].
const VITRINES := {
	"concess_rd": {"hall": [["clio5", 0xe8a020], ["captur2", 0xe9e9e4], ["spring", 0x3a7a9a]], "expo": [["duster2", 0x3a6a3a], ["jogger", 0x8a8f98], ["zoe", 0x2a4a8a], ["logan3", 0xd4d4d0]]},
	"concess_pc": {"hall": [["e208", 0xd8a020], ["p508", 0x202428], ["p3008", 0x9a2a2a]], "expo": [["p2008", 0x2a5a9a], ["c3", 0xc02a2a], ["berlingo3", 0xe0e0e0], ["p301", 0x8a8f98]]},
	"concess2": {"hall": [["a3_8y", 0xd8d8d4], ["tiguan2", 0x2a4a7a], ["a6c8", 0x202428]], "expo": [["polo6", 0xc02a2a], ["passat8sw", 0x8a8f98], ["a4b9", 0xe0e0e0], ["rs3", 0x3a6a9a]]},
	"concess_bm": {"hall": [["bmw320d", 0x2a4a8a], ["classe_e", 0xd8d8d4], ["m3g80", 0x5a8a3a]], "expo": [["classea", 0xe0e0e0], ["bmw520dt", 0x202428], ["classe_e_break", 0x8a8f98], ["serie7", 0x1a1a1e]]},
	"concess_sp": {"hall": [["a110", 0x1d4fa0], ["p911", 0xe0e0e0], ["cayman", 0xd8a020]], "expo": [["a110", 0xe8e8e4], ["p911", 0x202428], ["cayman", 0xc02a2a]]},
}
const VISIBLE := 110.0

var jeu: Jeu
var carriere: Carriere
var _a_poser: Array = []       ## [concession, place, modèle, couleur] : une voiture par image, quand son modèle est prêt
var _etiquettes: Array = []    ## arguments de _etiquette : une étiquette de prix par image, elles aussi
var _vendeurs := {}            ## id → {perso, salue}
var _faites := {}              ## id → Concession déjà garnie
var _t := 0.0


static func neuves(id: String, ou: String) -> Array:
	return VITRINES.get(id, {}).get(ou, [])


## Concessions qu'on peut rejoindre : [{id, nom, court}].
static func liste() -> Array:
	return Concessions.CONC.filter(func(c: Dictionary) -> bool: return not Monde.zone(str(c.id)).is_empty()).map(func(c: Dictionary) -> Dictionary:
		return {"id": str(c.id), "nom": str(Monde.zone(str(c.id)).nom), "court": str(Monde.zone(str(c.id)).court)})


## Ce qu'on y trouve et le moins cher du jour : « neuf dès 14 900 €, 8 occasions dès 2 150 € ».
static func prix_mini(id: String, car: Carriere) -> String:
	var dits: Array[String] = []
	var c := Concessions.conc(id)
	var occs := Concessions.stock(id, Partie.jour, car.c.deal.sold if car else [])
	if not occs.is_empty():
		dits.append("%d occasion%s dès %s" % [occs.size(), "s" if occs.size() > 1 else "", Partie.euros(occs.reduce(func(m: float, o: Dictionary) -> float: return minf(m, float(o.prix)), INF))])
	if c.neuf:
		dits.append("neuf dès %s" % Partie.euros(Concessions.catalogue(id).reduce(func(m: float, o: Dictionary) -> float: return minf(m, float(o.prix)), INF)))
	return " · ".join(dits)


## Pose le repère de la carte sur une concession (js/42d guider).
static func guider(id: String) -> void:
	if Carte.instance:
		Carte.instance.definir_repere(id)
		Interface.notifier("Repère posé : %s. Suivez l’itinéraire jaune." % Monde.zone(id).nom, "info")


func _ready() -> void:
	Partie.evenement.connect(_sur_evenement)
	for c: Dictionary in Concessions.CONC:
		_garnir(str(c.id))


func _exit_tree() -> void:
	Partie.evenement.disconnect(_sur_evenement)


func _sur_evenement(nom: String, d: Dictionary) -> void:
	if nom == "monde:concession_construite":
		_garnir.call_deferred(str(d.zone))


func _garnir(id: String) -> void:
	var cm := carriere._concession_monde(id) as Concession
	if cm == null or not cm.construit or _faites.get(id) == cm:
		return
	_faites[id] = cm
	for ou: String in ["hall", "expo"]:
		var places: Array = cm.places_neuves[ou]
		var l := neuves(id, ou)
		for i in mini(places.size(), l.size()):
			_a_poser.append([cm, places[i], l[i][0], l[i][1]])
			_etiquettes.append([cm, places[i], l[i][0], 2.3 if ou == "expo" else 2.55, 1.35 if ou == "expo" else 0.75])
			if ou == "expo":
				_viser_neuve(cm, id, places[i], l[i][0], i)
	var prechauffage := jeu.get_node_or_null("ModuleVoitures/Prechauffage") as PrechauffageVoitures
	for x: Array in _a_poser:
		if x[0] == cm and prechauffage and not FabriqueVoitures.est_en_cache(x[2]):
			prechauffage.prioriser(x[2])
	for i in cm.places_occasions.size():
		_viser_occasion(cm, id, i)
	_poser_vendeur(cm, id)


func _point(cm: Concession, p: Vector3) -> Node3D:
	var n := Node3D.new()
	cm.add_child(n)
	n.global_position = p
	return n


func _interactif(nom: String, noeud: Node3D, texte: Callable, action: Callable) -> Interactif:
	jeu.interactions.retirer_par_nom(nom)
	var i := Interactif.creer(nom, noeud, texte, action)
	i.rayon = 0.7
	i.portee = 3.2
	return jeu.interactions.ajouter(i)


func _viser_neuve(cm: Concession, id: String, place: Dictionary, mdl: String, i: int) -> void:
	var texte := "Voiture neuve · %s · %s" % [Concessions.nom_offre({"kind": "neuf", "model": mdl}).trim_suffix(" · neuve"), Partie.euros(Concessions.prix_neuf(mdl))]
	var p := cm.to_global(place.pos)
	var avant := cm.global_transform.basis * Vector3(sin(place.cap), 0, cos(place.cap))
	_interactif("concession:%s:neuf%d" % [id, i], _point(cm, p + avant * 1.9 + Vector3(0, 0.85, 0)), func() -> String: return texte,
		func() -> void: PanneauxConcession.ouvrir(carriere, id, 0))


## Étiquette de prix sur pied, à côté de l'aile avant (au pied de l'estrade dans le hall).
func _etiquette(cm: Concession, place: Dictionary, mdl: String, devant: float, cote: float) -> void:
	var p := cm.to_global(place.pos)
	p.y = cm.global_position.y + 0.04
	var avant := cm.global_transform.basis * Vector3(sin(place.cap), 0, cos(place.cap))
	var pied := Node3D.new()
	cm.add_child(pied)
	pied.global_position = p + avant * devant + avant.cross(Vector3.UP) * cote
	pied.global_rotation.y = atan2(avant.x, avant.z)
	Outils3D.boite(pied, Vector3(0.05, 0.9, 0.05), Vector3(0, 0.45, -0.04), Outils3D.materiau(Color(0.3, 0.31, 0.33), 0.4, 0.6)).visibility_range_end = 60.0
	var e := Enseigne.creer(pied, Partie.euros(Concessions.prix_neuf(mdl)).replace(",00", ""), str(Catalogues.voiture(mdl).libelle), Monde.couleur(cm.c.fond), Monde.couleur(cm.c.texte), 0.95, 0.52, false, 45.0)
	e.position = Vector3(0, 1.1, 0)


func _annonce(id: String, i: int) -> Dictionary:
	var l := Concessions.parking(id, Partie.jour, carriere.c.deal.sold)
	return l[i] if i < l.size() else {}


func _viser_occasion(cm: Concession, id: String, i: int) -> void:
	var place: Dictionary = cm.places_occasions[i]
	var cap := float(place.cap) + PI
	var n := _point(cm, (place.position as Vector3) + Vector3(sin(cap), 0, cos(cap)) * 1.9 + Vector3(0, 0.85, 0))
	_interactif("concession:%s:occ%d" % [id, i], n, func() -> String:
		var a := _annonce(id, i)
		return "Occasion · %s · %s" % [Concessions.nom_offre(a), Partie.euros(float(a.prix))], func() -> void:
		PanneauxConcession.ouvrir(carriere, id, 1 if Concessions.conc(id).neuf else 0)).visible = func() -> bool: return not _annonce(id, i).is_empty()


func _poser_vendeur(cm: Concession, id: String) -> void:
	var v: Dictionary = Concessions.conc(id).vendeur
	var p := Personnage.new()
	p.name = "Vendeur"
	var ap := ApparencePersonnage.de("vendeur|" + str(v.nom), v.fem)
	ap.habit = "veste"
	p.habiller(ap)
	cm.add_child(p)
	p.global_position = cm.vendeur
	p.regard = cm.vendeur - cm.global_transform.basis.z * 8.0
	for g: GeometryInstance3D in p.find_children("*", "GeometryInstance3D", true, false):      # le corps détaillé garde sa distance
		g.visibility_range_end = minf(g.visibility_range_end, 70.0) if g.visibility_range_end > 0.0 else 70.0
	_vendeurs[id] = {"perso": p, "vu": false}
	var i := _interactif("concession:%s:vendeur" % id, _point(cm, cm.vendeur + Vector3(0, 1.3, 0)), func() -> String:
		return "Parler à %s (%s)" % [v.nom, "vendeuse" if v.fem else "vendeur"], func() -> void: PanneauxConcession.ouvrir(carriere, id))
	i.rayon = 0.4
	i.visible = func() -> bool: return p.visible


func _process(delta: float) -> void:
	if not _etiquettes.is_empty():
		var x: Array = _etiquettes.pop_front()
		if is_instance_valid(x[0]):
			_etiquette(x[0], x[1], x[2], x[3], x[4])
	elif not _a_poser.is_empty():
		_poser_une()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var a_pied := jeu.mode == "pieton"
	var q := jeu.pieton.global_position if a_pied else jeu.voiture_conduite.global_position
	for id: String in _vendeurs:
		var x: Dictionary = _vendeurs[id]
		if not is_instance_valid(x.perso):
			continue
		var p: Personnage = x.perso
		var d := p.global_position.distance_to(q)
		p.set_process(d < 80.0)
		# fermé : le vendeur rentre chez lui, sans disparaître sous les yeux du joueur (l'annonce et les voitures restent à lire)
		if p.visible != PersonnelLieux.ouvert() and (d > 16.0 or not p.visible and d > 6.0):
			p.visible = PersonnelLieux.ouvert()
		if not p.visible:
			x.vu = false
			continue
		if d > 30.0:
			x.vu = false
		p.pose = "salue" if d < 16.0 and d > 3.5 else "idle"
		if d < 16.0:
			p.regard = q
		if d < 8.0 and a_pied and not x.vu:
			x.vu = true
			Interface.notifier("%s : « Bonjour, bienvenue chez %s ! Je vous montre nos voitures ? »" % [Concessions.conc(id).vendeur.nom, str(Concessions.conc(id).nom).get_slice(" · ", 0)], "info")


## Pose la première voiture dont le modèle est déjà calculé (PrechauffageVoitures) : aucune image n'attend.
func _poser_une() -> void:
	for x: Array in _a_poser:
		if not is_instance_valid(x[0]):
			_a_poser.erase(x)
			return
		if not FabriqueVoitures.est_en_cache(x[2]):
			continue
		_a_poser.erase(x)
		var car := Carrosserie.new()
		car.name = "Neuve_" + str(x[2])
		(x[0] as Node3D).add_child(car)
		car.position = x[1].pos
		car.rotation.y = x[1].cap
		car.construire_modele(x[2], RenduTuning.couleur(int(x[3])))
		for ph in car.phares:
			ph.visible = false
		for g: GeometryInstance3D in car.find_children("*", "GeometryInstance3D", true, false):
			g.visibility_range_end = minf(g.visibility_range_end, VISIBLE) if g.visibility_range_end > 0.0 else VISIBLE
			if String(car.get_path_to(g)).begins_with("Roue"):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # celle de la caisse suffit
		return


func tout_pose() -> bool:
	return _a_poser.is_empty() and _etiquettes.is_empty()
