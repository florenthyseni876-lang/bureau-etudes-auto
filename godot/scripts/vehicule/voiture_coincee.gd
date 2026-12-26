class_name VoitureCoincee
extends RefCounted
## Menu pause, « Voiture coincée ? » : remet la voiture conduite sur ses roues au bon endroit, sans rien coûter.
## Au garage, sur une place libre de la cour ; ailleurs, sur la voie de droite de la route la plus proche.
## Jamais imposé, jamais proposé pendant un contrôle ou une poursuite de police.

const AU_GARAGE := 20.0     ## m du comptoir
const LIBRE := 6.0          ## m : pas d'autre voiture plus près


## "" si l'on peut, sinon la raison.
static func empeche(jeu: Jeu) -> String:
	if jeu.mode != "volant" or jeu.voiture_conduite == null:
		return "Prenez d'abord le volant."
	var police := jeu.get_node_or_null("Police") as Police
	if police and police.affaire:
		return "Pas pendant un contrôle de police."
	return ""


## Remet la voiture en place ; renvoie "" ou la raison du refus.
static func remettre(jeu: Jeu) -> String:
	var non := empeche(jeu)
	if non != "":
		return non
	var v := jeu.voiture_conduite
	var ou := endroit(jeu, v)
	if ou.is_empty():
		return "Aucune route assez proche : descendez et continuez à pied."
	v.placer(ou[0], ou[1])
	v.physique.u = 0.0
	v.physique.w = 0.0
	v.physique.r = 0.0
	return ""


## [position, cap] où la remettre, ou [].
static func endroit(jeu: Jeu, v: Voiture) -> Array:
	var autres := jeu.voitures.filter(func(x: Voiture) -> bool: return x != v and is_instance_valid(x))
	var zone := jeu.atelier.garage_ici() if jeu.atelier else ""
	var g := jeu.atelier.garages[zone] as GarageAtelier if zone != "" else null
	if g and (g.dans_la_cour(v.global_position) or g.comptoir.global_position.distance_to(v.global_position) < AU_GARAGE):
		var i := g.place_libre(autres)
		if i >= 0:
			return g.places[i]
	var p := Vector2(v.global_position.x, v.global_position.z)
	var axe := Vector2.INF           # point sur l'axe de la route, direction, demi-largeur
	var dir := Vector2.ZERO
	var decalage := Ville.VOIE
	if Itineraire.en_ville(p):
		axe = Itineraire.sur_rue(p)
		dir = Vector2(0, 1) if Monde.RX.any(func(a: float) -> bool: return absf(a - axe.x) < 0.01) else Vector2(1, 0)
	elif Regions.instance:
		for marge: float in [0.0, 15.0, 50.0, 150.0, 400.0]:
			var q := Regions.instance.reseau.plus_proche(p.x, p.y, marge)
			if q.has("troncon"):
				var c := q.troncon.c as Dictionary
				var ch := q.troncon.chemin as Chemin
				var s := clampf(float(q.s), 8.0, maxf(8.0, ch.longueur - 8.0))
				axe = ch.point(s)
				dir = ch.tangente(s)
				decalage = maxf(Ville.VOIE, float(c.demi) * 0.5)
				break
	if axe == Vector2.INF:
		return []
	if dir.dot(Vector2(sin(v.physique.ry), cos(v.physique.ry))) < 0.0:      # dans le sens où elle regardait
		dir = -dir
	var droite := Vector2(-dir.y, dir.x)
	var cap := atan2(dir.x, dir.y)
	for d: float in [0.0, -7.0, 7.0, -14.0, 14.0, -21.0, 21.0]:
		var q := axe + dir * d + droite * decalage
		if autres.all(func(x: Voiture) -> bool: return Vector2(x.global_position.x, x.global_position.z).distance_to(q) > LIBRE):
			var ici := Vector3(q.x, jeu.ville.hauteur_sol(q.x, q.y), q.y)
			if _degage(jeu, v, ici, cap):
				return [ici, cap]
	return []


## Ni mur, ni voiture de la circulation, ni passant à cet endroit.
static func _degage(jeu: Jeu, v: Voiture, ici: Vector3, cap: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(2.0, 0.9, 5.0)
	q.shape = boite
	q.transform = Transform3D(Basis(Vector3.UP, cap), ici + Vector3(0, 0.9, 0))
	q.collision_mask = v.collision_mask
	q.exclude = [v.get_rid()]
	return jeu.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
