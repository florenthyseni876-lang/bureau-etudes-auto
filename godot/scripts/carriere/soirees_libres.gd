class_name SoireesLibres
extends RefCounted
## Le soir, garage fermé et plus rien à faire : une phrase fait découvrir ce qui est déjà ouvert à tous, et que rien d'autre ne disait.
## Une phrase par soir libre, chacune une seule fois dans la partie, jamais une chose déjà faite. Retenu dans la carrière (c.soirs).

## id → [phrase ; est-ce encore utile ? (Carriere) → bool]
static func _phrases() -> Dictionary:
	return {
		# aucun client ne confie de freinage à un débutant : sans cette phrase, on ne l'apprenait qu'une fois tout le reste acquis
		"stage_freinage": ["Soirée libre ? Le freinage s'apprend d'abord en stage, au centre de formation (%s, %d jours). Ventoux embauche dès le freinage niveau %d." % [
				Partie.euros(float(ReglesCarriere.STAGE.cout)), int(ReglesCarriere.STAGE.jours), int(ReglesCarriere.emploi("ventoux").req.niv.freinage)],
			func(car: Carriere) -> bool: return car.c.emp == "meca" and car.c.form == null and car.stage_obligatoire("freinage")],
		"annonces": ["Soirée libre ? Le panneau de petites annonces, devant Pièces Auto Express, propose des réparations au noir.",
			func(car: Carriere) -> bool: return car.noir.n.unlocked and not car.noir.n.vu and int(car.noir.n.stats.faits) == 0],
		"essai": ["Soirée libre ? Un essai chez un concessionnaire est gratuit : trois minutes au volant, sans rien acheter.",
			func(car: Carriere) -> bool: return not car.c.soirs.essai],
		"preparation": ["Soirée libre ? Votre voiture peut déjà être modifiée, chez un préparateur ou un carrossier.",
			func(car: Carriere) -> bool: return _peut_modifier(car)],
	}


static func etat_neuf() -> Dictionary:
	return {"dites": [], "soir": -1, "essai": false}


## Appelé avec l'objectif, deux fois par seconde : dit la phrase du soir s'il y a lieu.
static func avancer(car: Carriere) -> void:
	var s: Dictionary = car.c.soirs
	var soir := floori((Partie.jour * 1440.0 + Partie.minute - 360.0) / 1440.0)      # la soirée va jusqu'à 6 h
	if int(s.soir) == soir or Interface.panneau_actif() or car.fin_de_journee().is_empty():
		return
	var l := _phrases()
	for id: String in l:
		if not id in s.dites and l[id][1].call(car):
			s.dites.append(id)
			s.soir = soir
			Interface.notifier(l[id][0], "info")
			return
	s.soir = soir                   # rien à dire ce soir : on ne recalcule pas les prix à chaque fois


## Rien n'a jamais été modifié, et la pièce la moins chère est à la portée du joueur.
static func _peut_modifier(car: Carriere) -> bool:
	var t := Tuning.de(car.jeu)
	if t == null or t.etat.cars.values().any(func(cfg: Dictionary) -> bool: return not ReglesTuning.est_origine(cfg)):
		return false
	for zone: String in ["tune1", "tune2"]:
		for q: Dictionary in Catalogues.tuning().pieces:
			var o := t.offre({"k": "part", "id": q.id}, zone)
			if o.ok and float(o.total) <= Partie.argent:
				return true
	return false
