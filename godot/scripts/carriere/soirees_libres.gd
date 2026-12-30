class_name SoireesLibres
extends RefCounted
## Le soir, garage fermé et plus rien à faire : une phrase fait découvrir ce qui est déjà ouvert à tous, et que rien d'autre ne disait.
## Une phrase par soir libre, chacune une seule fois dans la partie, jamais une chose déjà faite. Retenu dans la carrière (c.soirs).

## id → [phrase ; est-ce encore utile ? (Carriere) → bool]
static func _phrases(car_: Carriere) -> Dictionary:
	return {
		# aucun client ne confie de freinage à un débutant : sans cette phrase, on ne l'apprenait qu'une fois tout le reste acquis
		"stage_freinage": ["Soirée libre ? Le freinage s'apprend d'abord en stage, au centre de formation (%s, %d jours). Ventoux embauche dès le freinage niveau %d." % [
				Partie.euros(float(ReglesCarriere.STAGE.cout)), int(ReglesCarriere.STAGE.jours), int(ReglesCarriere.emploi("ventoux").req.niv.freinage)],
			func(car: Carriere) -> bool: return car.c.emp == "meca" and car.c.form == null and car.stage_obligatoire("freinage")],
		"reprise": ["Soirée libre ? Reprendre le Garage du Coin ne demande pas le CAP. Le stage de moteur (%s, %d jours) peut même passer avant." % [Partie.euros(float(ReglesCarriere.STAGE.cout)), int(ReglesCarriere.STAGE.jours)],
			func(car: Carriere) -> bool: return car.c.emp == "meca" and not car.c.coin and car.c.form == null and not (car.c.dipl as Dictionary).has("cap") and car.stage_obligatoire("moteur")],
		"logement": [_phrase_logement(car_),
			func(car: Carriere) -> bool: return car.c.everMeca and not _logement(car).is_empty()],
		"voiture": ["Soirée libre ? Vous pouvez déjà changer de voiture, vieille voiture reprise : « Concessions… » sur la carte (%s)." % Reglages.nom_touche("carte"),
			func(car: Carriere) -> bool: return car.c.everMeca and not car.but_voiture().is_empty()],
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
	var l := _phrases(car)
	for id: String in l:
		if not id in s.dites and l[id][1].call(car):
			s.dites.append(id)
			s.soir = soir
			Interface.notifier(l[id][0], "info")
			return
	s.soir = soir                   # rien à dire ce soir : on ne recalcule pas les prix à chaque fois


## Le logement le moins cher à louer dont on remplit les conditions et peut payer la caution et une semaine, si l'on vit encore au studio ; ou {}.
static func _logement(car: Carriere) -> Dictionary:
	var l: Array = Immobilier.catalogue().filter(func(p: Dictionary) -> bool: return p.kind == "logement")
	if l.any(func(p: Dictionary) -> bool: return car.immo.a(p.id)):
		return {}
	l = l.filter(func(p: Dictionary) -> bool:
		return float(p.get("loyer", 0.0)) > 0.0 and car.immo.conditions_ok(p) and Partie.argent >= Immobilier.caution(p) + float(p.loyer))
	l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.loyer) < float(y.loyer))
	return l[0] if not l.is_empty() else {}


static func _phrase_logement(car: Carriere) -> String:
	var p := _logement(car)
	return "" if p.is_empty() else "Soirée libre ? Vous pouvez quitter le studio : « %s » se loue %s par semaine (caution %s)." % [p.nom, Partie.euros(p.loyer), Partie.euros(Immobilier.caution(p))]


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
