class_name PremiersPasPatron
extends RefCounted
## Les premiers pas du patron, un objectif à la fois : compte à découvert, annonce, CV, entretien, pièces de l'équipe. Le premier salarié
## fait tourner le garage quand on travaille ailleurs. Le patron qui préfère rester seul n'est plus sollicité au bout de JOURS jours.

const JOURS := 14
const POCHE := 100.0          ## moins que cela en poche alors que le garage gagne : on dit comment se payer
const A_VERSER := 200.0
const DEPOT_JOURS := 3        ## la première voiture déposée est un but pendant ces jours-là ; ensuite la fiche et les messages suffisent


## Le premier salarié est-il encore conseillé ? Oui s'il y en a un, si l'on travaille ailleurs, ou pendant les JOURS premiers jours.
static func a_recruter(car: Carriere, z: String) -> bool:
	return not car.employes.staff(z).is_empty() or Partie.jour - int(car.societe(z).ex.debut) < JOURS or not car.employeur().zone == z


## Ce que le garage paie en une semaine, quoi qu'il arrive : bâtiment, emprunt, salaires et cotisations.
static func une_semaine(car: Carriere, z: String) -> float:
	var l := 7.0 * 120.0
	if z != "garage1":
		l = car.immo.semaine(z) if car.immo.titre(z).mode == "loc" else maxf(car.immo.semaine(z), 7.0 * Immobilier.par_jour(car.immo.bien(z)))
	for e: Dictionary in car.employes.staff(z):
		l += float(e.salaire) * (1.0 + ReglesEmployes.TAXP) * 7.0 / 30.0
	return l


## Ce que l'on peut se verser en laissant une semaine de dépenses au compte ; 0 : rien, ou garage à deux.
static func sans_risque(car: Carriere, z: String) -> float:
	var s := car.societe(z)
	if Associes.a_deux(s):
		return 0.0
	return maxf(0.0, floorf(minf(float(Societe.distribuable(s).payable), float(s.compte) - une_semaine(car, z)) / 10.0) * 10.0)


## Au réveil, une seule fois par garage : où est l'argent que l'on gagne, et combien on peut en prendre. "" sinon.
static func ou_est_l_argent(car: Carriere) -> String:
	for z: String in car.garages_possedes():
		var s := car.societe(z)
		if not s.get("verser_dit", false) and sans_risque(car, z) >= A_VERSER:
			s["verser_dit"] = true
			return "%s : l'argent des voitures va sur le compte du garage (%s), pas dans votre poche. Vous pouvez vous verser %s sans le mettre en danger : ordinateur du bureau, « Compte du garage »." % [
				StockAtelier.nom_lieu(z), Partie.euros(float(s.compte)), Partie.euros(sans_risque(car, z))]
	return ""


## {titre, aide, zone} de l'étape en cours pour le premier garage qui en a besoin, {} s'il n'y a rien à faire.
static func etape(car: Carriere) -> Dictionary:
	for z: String in car.garages_possedes():
		var e := _du_garage(car, z)
		if not e.is_empty():
			return {"titre": e[0], "aide": e[1], "zone": z}
	return {}


static func _du_garage(car: Carriere, z: String) -> Array:
	var eq := car.employes
	var g := eq.G(z)
	var nom := StockAtelier.nom_lieu(z)
	var s := car.societe(z)
	var pc := "Ordinateur du bureau (%s), %s" % [nom, Reglages.nom_touche("interagir")]
	if float(s.compte) < 0.0:
		return ["Renflouez le compte de votre garage", "Il est à découvert de %s : %s, « Compte du garage », puis « Apporter »." % [Partie.euros(-float(s.compte)), pc]]
	if int(car.c.stats.get("depots", 0)) == 0 and Partie.jour - int(car.c.stats.get("depot_vu", Partie.jour)) <= DEPOT_JOURS and not car.depots.en_attente(z).is_empty() and not car.jeu.atelier.ordres_de(z).any(func(o: Dictionary) -> bool: return o.has("depot") and o.etat == "travail"):
		return ["Une voiture a été déposée à votre garage", "Quand vous aurez le temps : prenez sa clé au comptoir (%s), réparez-la, rendez-la. Toute la facture va au compte du garage." % nom]
	for r: Dictionary in g.rdv:
		var c := eq.cv_par_id(z, str(r.cv))
		if c.is_empty():
			continue
		if r.etat == "arrive":
			return [ReglesEmployes.accord(c, "%s vous attend pour son entretien") % c.nom, "%s, puis « Commencer l'entretien ». Un candidat attend au plus 2 h 30." % pc]
		if eq.staff(z).is_empty():
			return ["Entretien avec %s" % c.nom, "Rendez-vous au bureau (%s), %s." % [nom, StockAtelier.texte_echeance(int(r.due), car.jeu.atelier.t_abs())]]
	if Partie.argent < POCHE and not Associes.a_deux(s) and float(Societe.distribuable(s).payable) >= A_VERSER:
		return ["Versez-vous de l'argent", "Votre garage gagne de l'argent, mais il reste sur son compte : %s, « Compte du garage », puis dividendes ou salaire." % pc]
	if eq.staff(z).is_empty():
		var lus: Array = (g.cv as Array).filter(func(c: Dictionary) -> bool: return not str(c.statut) in ["rejete", "embauche", "convoque"])
		if not lus.is_empty():
			return ["Convoquez un candidat", "%d CV reçu%s : %s, « CV reçus », ouvrez un CV et choisissez l'heure de l'entretien." % [lus.size(), "s" if lus.size() > 1 else "", pc]]
		if not (g.ann as Array).is_empty():
			return ["Attendez les premiers CV", "Ils arrivent chaque matin. Un salaire proposé plus haut en attire davantage."]
		if a_recruter(car, z):
			return ["Recrutez votre premier salarié", "Recrutez au comptoir ou à l'ordinateur du bureau (%s) : une annonce, un entretien. Il répare ses propres voitures, même quand vous travaillez ailleurs." % nom]
		return []
	if not bool(car.patron.G(z).auto.on) and not eq._chef(z) and car.employeur().zone != z:
		return ["Faites livrer les pièces de votre équipe", "%s, « Mon garage (réglages) », onglet Stock : « Activer » la commande du soir." % pc]
	return []


## Le garage en ce moment, pour l'onglet Garage de « Mon garage » : horaires, qui fait quoi, pièces, bâtiment.
static func en_ce_moment(car: Carriere, z: String) -> Array:
	var eq := car.employes
	var e := car.employeur()
	var l := [["Horaires de l'équipe", "de %d h à %d h, tous les jours" % [ReglesEmployes.OPEN0 / 60, ReglesEmployes.OPEN1 / 60]],
		["Vous", "vous y réparez les voitures de vos clients" if e.zone == z else ("vous travaillez ailleurs : %s" % e.lieu if e.zone != null else "vous n'y travaillez pas")]]
	for x: Dictionary in eq.staff(z):
		l.append(["%s · %s" % [x.nom, ReglesEmployes.poste(str(x.poste)).nom], PanneauxEmployes._etat(car, x)])
	if eq.staff(z).is_empty():
		l.append(["Équipe", "personne"])
	if eq.pont_reserve(z) and not eq.staff(z).is_empty():
		var n := (car.jeu.atelier.garages[z] as GarageAtelier).ponts.size() - 1
		l.append(["Ponts", "un vous reste réservé, %s pour l'équipe" % ("un" if n == 1 else str(n))])
	elif eq.depose_attend(z) and not eq.staff(z).is_empty():
		l.append(["Ponts", "le dernier libre ne prend qu'une voiture que l'équipe pense finir avant %d h, pour vos voitures déposées" % (ReglesEmployes.OPEN1 / 60)])
	if car.depots.ouvert(z):
		var n := car.depots.en_attente(z).size()
		l.append(["Voitures déposées", "%d en attente de vous" % n if n > 0 else "aucune en attente (une ou deux par jour)"])
	elif not car.depots.actif(z):
		l.append(["Voitures déposées", "refusées (réglage au comptoir)"])
	l.append(["Pièces", "commandées chaque soir à %d h" % Patron.HEURE_REAPPRO if bool(car.patron.G(z).auto.on) else ("commandées par le chef d'atelier" if eq._chef(z) else "à commander vous-même (ordinateur, ou onglet Stock)")])
	l.append(["Bâtiment, payé par le compte", "%s par jour" % Partie.euros(120.0) if z == "garage1" else "%s par semaine" % Partie.euros(car.immo.semaine(z))])
	return l
