class_name BilanJournee
extends RefCounted
## Au réveil, deux lignes au plus : ce que l'on a rendu et gagné depuis la dernière nuit, les grosses dépenses, les niveaux gagnés. Rien si
## la journée est vide. Seul ou à deux, chacun compte chez soi : aucun message réseau.
##
## `car.c.journee` : la journée en cours. `car.c.visites` : tout ce que l'on a fait chez un ami, montré à part dans le carnet ; ces voitures
## n'avancent ni la promotion ni les embauches (Carriere.voiture_rendue), qui comptent seulement sa propre partie.

const GROSSE := 100.0              ## €, une dépense que l'on rappelle
const RENDUE_CHEZ_AMI := "Voiture rendue : ★"      ## début du mot que l'hôte envoie à l'invité (AtelierADeux, TuningADeux)


static func neuve() -> Dictionary:
	return {"jour": 0, "voitures": 0, "gains": 0.0, "factures": 0.0, "depenses": 0.0, "niveaux": {}, "chez": "", "voitures_ami": 0, "gains_ami": 0.0}


static func visites_neuves() -> Dictionary:
	return {"voitures": 0, "gains": 0.0}


## La journée va jusqu'à 6 h : se coucher après minuit, c'est encore la même.
static func _rang() -> int:
	return floori((Partie.jour * 1440.0 + Partie.minute - 360.0) / 1440.0)


## Nouvelle journée : on repart des niveaux d'aujourd'hui. `coucher` : elle commence au réveil.
static func recommencer(car: Carriere, coucher := false) -> void:
	var j := neuve()
	j.jour = _rang() + int(coucher)
	for k: Array in ReglesCarriere.competences():
		j.niveaux[str(k[0])] = car.niveau(str(k[0]))
	car.c.journee = j


## Relue d'une partie d'avant ce bilan : les niveaux déjà acquis ne sont pas des progrès du jour.
static func reprendre(car: Carriere) -> void:
	if (car.c.journee.niveaux as Dictionary).is_empty():
		recommencer(car)


## Une voiture rendue par nous, dans notre partie. Au compte d'un garage à soi, c'est la facture qui entre.
static func rendue(car: Carriere, job: Dictionary) -> void:
	var j: Dictionary = car.c.journee
	j.voitures = int(j.voitures) + 1
	var au_garage: bool = not job.get("noir", false) and (car.employeur().get("net", false) or job.get("depot", false))
	j["factures" if au_garage else "gains"] = float(j["factures" if au_garage else "gains"]) + maxf(0.0, float(job.get("facture", 0.0) if au_garage else job.get("pay", 0.0)))


static func preparee(car: Carriere, r: Dictionary) -> void:
	var j: Dictionary = car.c.journee
	j.voitures = int(j.voitures) + 1
	var ou := "gains" if r.get("emp", true) else "factures"
	j[ou] = float(j[ou]) + maxf(0.0, float(r.get("facture", 0.0) if ou == "factures" else r.get("pay", 0.0)))


static func depense(car: Carriere, x: float) -> void:
	if x >= GROSSE:
		car.c.journee.depenses = float(car.c.journee.depenses) + x


## Chez un ami : la voiture (le mot de l'hôte), puis sa paie, qui peut manquer si l'on est associé du garage.
static func chez_ami(car: Carriere, ami: String, voitures: int, gains: float) -> void:
	var j: Dictionary = car.c.journee
	j.chez = ami
	j.voitures_ami = int(j.voitures_ami) + voitures
	j.gains_ami = float(j.gains_ami) + gains
	car.c.visites.voitures = int(car.c.visites.voitures) + voitures
	car.c.visites.gains = float(car.c.visites.gains) + gains


## Le bilan, ou "" pour une journée vide.
static func texte(car: Carriere) -> String:
	var j: Dictionary = car.c.journee
	var faits: Array[String] = []
	var n := int(j.voitures)
	if n > 0:
		var argent: Array[String] = []
		if float(j.gains) > 0.0:
			argent.append("+%s" % Partie.euros(j.gains))
		if float(j.factures) > 0.0:
			argent.append("%s facturés par votre garage" % Partie.euros(j.factures))
		faits.append("%s%s" % [_rendues(n), "".join(argent.map(func(t: String) -> String: return ", " + t))])
	var m := int(j.voitures_ami)
	if m > 0 or float(j.gains_ami) > 0.0:
		faits.append("chez %s, %s%s" % [j.chez, _rendues(m) if m > 0 else "", (", " if m > 0 else "") + "+" + Partie.euros(j.gains_ami) if float(j.gains_ami) > 0.0 else ""])
	var suite: Array[String] = []
	if float(j.depenses) > 0.0:
		suite.append("Grosses dépenses : %s." % Partie.euros(j.depenses))
	var progres: Array[String] = []
	for k: Array in ReglesCarriere.competences():
		var niv := car.niveau(str(k[0]))
		if niv > int((j.niveaux as Dictionary).get(str(k[0]), 1)):
			progres.append("%s niveau %d" % [str(k[1]).to_lower(), niv])
	if not progres.is_empty():
		suite.append("Vous progressez : %s." % ", ".join(progres))
	if faits.is_empty() and suite.is_empty():
		return ""
	var titre := "Votre journée" if _rang() <= int(j.jour) else "Depuis votre dernière nuit"
	if faits.is_empty():
		return "%s. %s" % [titre, " ".join(suite)]
	return ("%s : %s.\n%s" % [titre, " ; ".join(faits), " ".join(suite)]).strip_edges()


static func _rendues(n: int) -> String:
	return "%d voiture%s rendue%s" % [n, "s" if n > 1 else "", "s" if n > 1 else ""]


## Ligne du carnet : [nom, valeur], ou [] si l'on n'a rien fait chez un ami.
static func ligne_visites(car: Carriere) -> Array:
	var v: Dictionary = car.c.visites
	return [] if int(v.voitures) == 0 and float(v.gains) <= 0.0 else ["Chez un ami", "%s · %s" % [_rendues(int(v.voitures)), Partie.euros(v.gains)]]
