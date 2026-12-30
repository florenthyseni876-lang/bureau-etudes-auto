class_name ReglesCarriere
extends RefCounted
## Règles de la carrière de mécanicien, sans scène (portage de js/42-meca-carriere.js, MWC) : postes (emplois.json),
## conditions d'embauche, rémunération comparée, prêts bancaires, stages, objectifs. Tout est statique.

const PAYDAYS := 7                 ## js/42 : salaire fixe versé tous les 7 jours de jeu
const HEURES_SEMAINE := 35         ## js/42 paieInfo : semaine de 35 h facturées
const VOITURE_TYPE_H := 1.5        ## js/42 paieInfo : une voiture type = 1 h 30 de main-d'œuvre
const LOAN_RATE := 0.07            ## js/42 : 7 % d'intérêts par an
const REFUS_JOURS := 3             ## js/42 interview : candidature refusée → revenir dans 3 jours
const ENTRETIEN := {"n": 5, "min": 4}   ## js/42 interview : 5 questions, 4 bonnes réponses
const ZONE_EMPLOI := {"garage2": "ventoux", "garage3": "aurele", "garage4": "brivio"}   ## js/42 ZONE_EMP
## Stages courts du centre de formation (js/42 STAGES) : un par compétence, 250 €, 2 jours, +120 points.
const STAGE := {"cout": 250, "jours": 2, "xp": 120}
## Postes qui font de vous un mécanicien confirmé (js/42 hire : everMeca).
const POSTES_MECA := ["meca", "patron", "proprio", "ventoux", "aurele", "brivio", "prepa", "style"]
## Écarts voulus avec le web, décidés par le joueur (PARITE.md) : une carrière moins longue au début. emplois.json reste celui du web.
const PROMOTION_NIVEAU := 3        ## apprenti → mécanicien : entretien (web : 4)
const NIVEAUX_EMBAUCHE := {"ventoux": {"entretien": 4, "freinage": 3}}      ## web : 5 et 5


static func donnees() -> Dictionary:
	return Catalogues.donnees("emplois")


static func emploi(id: String) -> Dictionary:
	var e := Catalogues.emploi(id)
	if not NIVEAUX_EMBAUCHE.has(id) or e.is_empty():
		return e
	e = e.duplicate(true)
	(e.req.niv as Dictionary).merge(NIVEAUX_EMBAUCHE[id], true)
	return e


static func diplome(id: String) -> Dictionary:
	return donnees().get("diplomes", {}).get(id, {})


static func competences() -> Array:
	return donnees().get("competences", [])


static func nom_competence(k: String) -> String:
	for c: Array in competences():
		if c[0] == k:
			return str(c[1])
	return k


static func reprise() -> Dictionary:
	return donnees().get("reprise_garage", {"prix": 1300, "reserve": 500, "req": {}})


static func promotion() -> Dictionary:
	return {"jobs": int(donnees().get("promotion", {}).get("jobs", 6)), "niv": PROMOTION_NIVEAU}


## Points d'expérience au début d'un niveau (js/42 xpFor).
static func xp_niveau(l: int) -> float:
	return 50.0 * (l - 1) * (l - 1)


## Conditions d'une demande (js/42 checks) : [{ok, t, now}]. `profil` : {niveau: Callable(comp) → int, rep: float, dipl: {id: jour}}.
static func conditions(req: Dictionary, profil: Dictionary) -> Array:
	var o := []
	if req.is_empty():
		return o
	var niveau: Callable = profil.niveau
	for k: String in req.get("niv", {}):
		var l := int(niveau.call(k))
		o.append({"ok": l >= int(req.niv[k]), "t": "%s : niveau %d" % [nom_competence(k), int(req.niv[k])], "now": "vous : %d" % l})
	if req.has("rep"):
		var r := float(profil.rep)
		o.append({"ok": r >= float(req.rep), "t": "Réputation : %d" % int(req.rep), "now": "vous : %d" % int(ReglesAtelier.rond(r))})
	if req.has("dipl"):
		var a: bool = (profil.dipl as Dictionary).has(req.dipl)
		o.append({"ok": a, "t": "Diplôme : %s" % diplome(str(req.dipl)).get("nom", req.dipl), "now": "obtenu" if a else "à passer"})
	return o


static func tout_ok(req: Dictionary, profil: Dictionary) -> bool:
	return conditions(req, profil).all(func(x: Dictionary) -> bool: return x.ok)


static func manquants(req: Dictionary, profil: Dictionary) -> Array:
	return conditions(req, profil).filter(func(x: Dictionary) -> bool: return not x.ok).map(func(x: Dictionary) -> String: return str(x.t))


## Rémunération comparée d'un poste (js/42 paieInfo) : {taux, part, sem, partParHeure, salaireParHeure, totalParHeure, parVoiture}.
static func paie_info(id: String) -> Dictionary:
	var e := emploi(id)
	if e.is_empty():
		return {}
	var zone: Variant = e.get("zone")
	var taux := Catalogues.taux_horaire(str(zone)) if zone != null and str(zone) != "" else 0.0
	var part := float(e.get("part", 0.0))
	var sem := float(e.get("sem", 0.0))
	var par_heure := taux * part
	var salaire_h := sem / HEURES_SEMAINE
	return {"id": id, "taux": taux, "part": part, "sem": sem, "partParHeure": par_heure, "salaireParHeure": salaire_h,
		"totalParHeure": par_heure + salaire_h, "parVoiture": (par_heure + salaire_h) * VOITURE_TYPE_H}


## Plafond d'emprunt (js/42 loanMax) : 2 000 € + 200 € par point de réputation + 15 000 € × rang².
static func pret_max(rep: float, rang: int) -> float:
	return maxf(0.0, ReglesAtelier.rond((2000.0 + rep * 200.0 + rang * rang * 15000.0) / 100.0) * 100.0)


## Durée d'un prêt (js/42 loanDays).
static func pret_jours(x: float) -> int:
	return 30 if x <= 3000.0 else (90 if x <= 30000.0 else (180 if x <= 300000.0 else 360))


## Prêt de x € (js/42 takeLoan) : {rest (total à rembourser), per (par jour), n (jours), x}.
static func pret(x: float, jours: int = 0) -> Dictionary:
	var n := jours if jours > 0 else pret_jours(x)
	var total := ReglesAtelier.rond(x * (1.0 + LOAN_RATE * n / 365.0))
	return {"rest": total, "per": ceilf(total / n), "n": n, "x": x}


## Paie à la semaine due le jour d (js/42 'day') : tous les 7 jours (jours 8, 15, 22…), au prorata d'une embauche récente.
static func paie_semaine(jour: int, sem: float, paye_depuis: int) -> float:
	if (jour - 1) % PAYDAYS != 0 or sem <= 0.0:
		return 0.0
	var n := mini(PAYDAYS, jour - (paye_depuis if paye_depuis > 0 else jour))
	return ReglesAtelier.rond(sem * n / PAYDAYS) if n > 0 else 0.0


## Jour de la prochaine paie à la semaine (js/42 careerPanel).
static func prochaine_paie(jour: int) -> int:
	return int(floor((jour - 1) / float(PAYDAYS))) * PAYDAYS + PAYDAYS + 1
