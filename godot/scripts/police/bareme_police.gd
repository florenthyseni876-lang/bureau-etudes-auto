class_name BaremePolice
extends RefCounted
## Barème des infractions (js/62 : api.bareme). Une infraction est un dictionnaire {type, …} :
##   vitesse {exces, limite, vitesse} ; feu ; accident ; pieton ; police ; accrochage ; fuite ; sanspermis ;
##   modifie {motifs, conseils, ct (contrôle technique valable), grave}.

const POINTS_MAX := 12
const FRAIS_POURSUITE := 150.0      ## frais de procédure après une poursuite de niveau 3 et plus (jamais de fourrière)


## {montant (€), points, texte}
static func calculer(inf: Dictionary) -> Dictionary:
	match str(inf.type):
		"vitesse":
			var e: float = inf.get("exces", 0.0)
			var texte := "Excès de vitesse de %d km/h (limite %d km/h)" % [roundi(e), int(inf.get("limite", 50))]
			if e < 20.0:
				return _b(68, 1, texte)
			if e < 30.0:
				return _b(135, 2, texte)
			if e < 40.0:
				return _b(180, 3, texte)
			if e < 50.0:
				return _b(375, 4, texte)
			return _b(1500, 6, texte)
		"feu":
			return _b(135, 4, "Feu rouge non respecté")
		"accident":
			return _b(135, 2, "Collision avec un véhicule")
		"pieton":
			return _b(450, 4, "Piéton percuté par un véhicule")
		"modifie":
			# contrôle de conformité : moitié prix et sans point avec un contrôle technique valable ; + 50 % si la voiture est
			# très modifiée sans contrôle technique
			var motifs: Array = inf.get("motifs", [])
			var n := maxi(1, motifs.size())
			var ct: bool = inf.get("ct", false)
			var grave: bool = inf.get("grave", false)
			var k := 0.5 if ct else (1.5 if grave else 1.0)
			var precision := " (contrôle technique à jour : amende réduite de moitié)" if ct else (" (très modifiée et sans contrôle technique : amende plus forte)" if grave else "")
			var liste := " ; ".join(motifs) if not motifs.is_empty() else "modifications non autorisées"
			return _b(floorf((90 + 45 * n) * k + 0.5), 0 if ct else mini(2, n), "Voiture modifiée sans autorisation : " + liste + precision)
		"fuite":
			return _b(1500, 6, "Refus d'obtempérer (vous ne vous êtes pas arrêté)")
		"accrochage":
			return _b(135, 2, "Accrochage avec un véhicule de police")
		"police":
			return _b(750, 4, "Collision avec un véhicule de police")
		"sanspermis":
			return _b(500, 0, "Conduite avec un permis invalidé (plus aucun point)")
	return _b(68, 1, "Infraction au code de la route")


static func _b(montant: float, points: int, texte: String) -> Dictionary:
	return {"montant": montant, "points": points, "texte": texte}
