class_name PlacementPont
extends RefCounted
## Voiture de client mal placée sur le pont : descendu deux fois de suite de la même voiture sans qu'elle soit entre les colonnes, le joueur
## peut la faire placer à la commande du pont. Gratuit, sans temps compté ; il lève ensuite le pont lui-même. À deux, l'hôte place.
## (Le web pose les voitures sur les ponts : on ne les y conduit jamais.)

const ESSAIS := 2


## Le joueur vient de descendre de cette voiture : un essai raté de plus, ou plus aucun si elle est bien placée.
static func descendu(a: Atelier, v: Voiture) -> void:
	var o := a.ordre_de_voiture(v)
	if o.get("etat", "") != "travail" or o.has("noir") or PremierClient.phase(a, o) in ["refermer", "ramener", "rendre"]:
		return
	var p := PontElevateur.proche(v)
	if p == null:
		return
	if p.conseils(v).is_empty():
		a.mal_placees.erase(o.id)
	else:
		a.mal_placees[o.id] = int(a.mal_placees.get(o.id, 0)) + 1


## La voiture que ce pont propose de placer, ou {}.
static func a_placer(a: Atelier, p: PontElevateur) -> Dictionary:
	if p.hauteur > 0.01 or p.en_mouvement():
		return {}
	for o: Dictionary in a.ordres:
		if int(a.mal_placees.get(o.id, 0)) < ESSAIS or o.get("etat", "") != "travail":
			continue
		var v := a.voiture_de(o)
		if v and PontElevateur.proche(v) == p and not p.conseils(v).is_empty():
			return o
	return {}


## Ce que la consigne ajoute quand ce pont le propose, point final compris.
static func suite(a: Atelier, p: PontElevateur) -> String:
	return "." if a_placer(a, p).is_empty() else " ; ou faites-la placer : %s à la commande du pont." % Reglages.nom_touche("interagir")


## Pose la voiture droite au milieu du pont où elle se trouve ; "" ou la raison du refus.
static func placer(a: Atelier, o: Dictionary) -> String:
	if a.mandataire.is_valid():
		a.mandataire.call("placer", o.id, "")
		a.mal_placees.erase(o.id)
		return ""
	var v := a.voiture_de(o)
	var p := PontElevateur.proche(v) if v else null
	if p == null:
		return "Amenez d'abord la voiture sur un pont élévateur."
	if v.pilote or v.verrouillee:
		return "Quelqu'un est au volant de cette voiture."
	if p.en_mouvement() or a.jeu.voitures.any(func(x: Voiture) -> bool: return is_instance_valid(x) and x != v and x.global_position.distance_to(p.global_position) < 2.6):
		return "Ce pont est occupé."
	v.placer(p.global_position, p.global_rotation.y)
	a.mal_placees.erase(o.id)
	return ""


## Commande d'un pont élévateur : lever, baisser, ou faire placer la voiture.
static func commande(jeu: Jeu, nom: String, p: PontElevateur) -> Interactif:
	var cmd := Interactif.creer(nom, p.commande, func() -> String:
		if p.en_mouvement():
			return "Pont en mouvement…"
		if not a_placer(jeu.atelier, p).is_empty():
			return "Faire placer la voiture"
		return "Baisser le pont élévateur" if p.hauteur > 0.01 else "Lever le pont élévateur", func() -> void:
		var o := a_placer(jeu.atelier, p)
		if not o.is_empty():
			var r := placer(jeu.atelier, o)
			if r != "":
				Interface.notifier(r, "attention")
		elif p.hauteur > 0.01:
			p.baisser()
		else:
			p.lever())
	cmd.raison = func() -> String:
		if p.en_mouvement():
			return "Attendez la fin du mouvement."
		if not a_placer(jeu.atelier, p).is_empty():
			return ""
		return p.raison_baisser() if p.hauteur > 0.01 else p.raison_lever()
	cmd.rayon = 0.3
	return cmd
