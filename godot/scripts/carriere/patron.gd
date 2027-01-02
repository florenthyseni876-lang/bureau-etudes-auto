class_name Patron
extends RefCounted
## Réglages et vie du patron d'un garage à soi (portage de js/66-meca-patron.js, MWPAT, et du tableau de bord de
## js/65-meca-gestion.js, MWGEST.bord, en solo) :
##   1. STOCK : agrandissements de la réserve (compte du garage), réapprovisionnement automatique chaque soir à 19 h.
##   2. PRIX : taux horaire (70 % à 150 % du taux du quartier), marge sur les pièces (+10 % à +80 %). L'indice de prix règle
##      l'affluence et l'exigence des clients.
##   3. TRAVAUX ACCEPTÉS : familles de travaux et préréglages ; un spécialiste reçoit moins de clients, pas en proportion.
##   4. VIE DU PATRON : réputation du garage (30 au départ, étoiles), objectifs avec récompenses, contrats de flotte, bilan
##      de la semaine (chiffre d'affaires, charges et bénéfice relevés sur le compte du garage).
## Hors d'un garage à soi, rien ne change (prix du quartier, tous travaux, affluence normale).
##
## État (section « carriere », clé « pat ») : {g: {zid: {niv, auto: {on, ids: {id: [min, cible]}, budget}, taux, marge, acc,
##   rep, obj, bonus, primePlus, contrat, recaps}}, gest: {zid: {depuis, jours: {d: {p: {qui: {n, ca}}, ch: {}, rx: {}, arr, ix, fx}}}}}

const NIVEAUX := [
	{"nom": "Réserve d'origine", "places": 0, "prix": 0},
	{"nom": "Étagères supplémentaires", "places": 40, "prix": 900},
	{"nom": "Mezzanine de stockage", "places": 100, "prix": 2400},
	{"nom": "Réserve agrandie", "places": 180, "prix": 5200},
]
const TAUX_MIN := 0.7
const TAUX_MAX := 1.5
const MARGE_MIN := 1.1
const MARGE_MAX := 1.8
const MARGE0 := 1.3
const FLUX_MIN := 0.45
const FLUX_MAX := 1.5
const BUDGET0 := 400
const REP0 := 30.0
const CONTRAT_FLUX := 1.25
const HEURE_REAPPRO := 19
const FAMILLES := {
	"vidange": {"nom": "Vidanges et révisions", "tpl": ["vidange", "revision", "rev_c", "filtres"]},
	"petits": {"nom": "Petits travaux (essuie-glaces, ampoules, batterie)", "tpl": ["essuie", "ampoule", "batterie"]},
	"pneus": {"nom": "Pneus et suspension", "tpl": ["pneus", "amort"]},
	"freins": {"nom": "Freinage", "tpl": ["plaq_av", "plaq_ar", "frein_av", "liquide"]},
	"moteur": {"nom": "Moteur (bougies, courroies, distribution)", "tpl": ["bougies", "cr_acc", "distri", "sonde"]},
	"embrayage": {"nom": "Embrayage et transmission", "tpl": ["embr"]},
	"electricite": {"nom": "Électricité (alternateur, démarreur)", "tpl": ["alt", "dem"]},
	"pannes": {"nom": "Pannes à diagnostiquer (symptômes)", "tpl": []},
}
const PAR_COMP := {"entretien": "vidange", "freinage": "freins", "liaison": "pneus", "moteur": "moteur", "transmission": "embrayage", "electricite": "electricite"}
const PRESETS := {
	"tout": {"nom": "Tout accepter", "f": ["vidange", "petits", "pneus", "freins", "moteur", "embrayage", "electricite", "pannes"]},
	"rapide": {"nom": "Entretien rapide seulement", "f": ["vidange", "petits", "pneus"]},
	"vidanges": {"nom": "Vidanges seulement", "f": ["vidange"]},
	"meca": {"nom": "Mécanique générale (sans diagnostic de pannes)", "f": ["vidange", "petits", "pneus", "freins", "moteur", "embrayage", "electricite"]},
}
## Objectifs du patron (js/66 OBJ) : mesure (clé de etat_objectifs) et seuil, récompense.
const OBJECTIFS := [
	{"id": "premier", "nom": "Une voiture rendue par un salarié", "rec": "+3 de réputation", "k": "vEq", "s": 1},
	{"id": "equipe2", "nom": "Deux salariés dans l'équipe", "rec": "+3 de réputation", "k": "staff", "s": 2, "note": "surtout utile avec trois ponts"},
	{"id": "reserve", "nom": "Agrandir la réserve une fois", "rec": "+2 de réputation", "k": "niv", "s": 1},
	{"id": "v25", "nom": "25 voitures rendues par l'équipe", "rec": "Enseigne lumineuse : affluence +5 %", "k": "vEq", "s": 25},
	{"id": "benef7", "nom": "Bénéfice de 1 500 € sur 7 jours", "rec": "Bouche-à-oreille : affluence +5 %", "k": "b7", "s": 1500},
	{"id": "rep60", "nom": "Réputation de 4 étoiles", "rec": "Clientèle d'entreprise : primes des contrats +50 %", "k": "rep", "s": 60},
	{"id": "v100", "nom": "100 voitures rendues par l'équipe", "rec": "Garage de référence : affluence +10 %", "k": "vEq", "s": 100},
	{"id": "benef30", "nom": "Bénéfice de 8 000 € sur 30 jours", "rec": "+5 de réputation", "k": "b30", "s": 8000},
]
const CLIENTS := ["Taxis du Port", "Ambulances Lemoine", "Livraisons Express Roux", "Auto-école Martin", "Location Vallon"]
const CHARGES := {"personnel": "Salaires des employés (charges comprises), recrutement", "pieces": "Achats de pièces",
	"batiment": "Bâtiment (loyer, charges)", "pret": "Remboursement du prêt", "associes": "Rémunération des associés",
	"impots": "Impôts", "autres": "Autres (outillage, équipement…)"}
const MOI := Gestion.MOI   ## le joueur dans les comptes

var carriere: Carriere
var etat := {"g": {}, "gest": {}}
var rng := RandomNumberGenerator.new()
## Employés qui travaillent dans un garage (branché par les employés) : Callable(zid) → int.
var effectif := Callable()
var _derniere_heure := -1


static func r2(x: float) -> float:
	return ReglesAtelier.r2(x)


func _init(car: Carriere = null) -> void:
	carriere = car
	rng.randomize()


func _jour() -> int:
	return Partie.jour


# ═══════════ État ═══════════

func G(zid: String) -> Dictionary:
	var gs: Dictionary = etat.g
	if not gs.has(zid):
		gs[zid] = {"niv": 0, "auto": {"on": false, "ids": {}, "budget": BUDGET0}, "taux": null, "marge": MARGE0, "acc": {}}
	var g: Dictionary = gs[zid]
	if not g.has("auto"):
		g.auto = {"on": false, "ids": {}, "budget": BUDGET0}
	if not g.has("acc"):
		g.acc = {}
	return g


## Garage à soi (patron du Garage du Coin, garage acheté) : js/60 canManage.
func mine(zid: String) -> bool:
	return carriere != null and carriere.possede(zid)


func _lu(zid: String) -> Variant:
	return G(zid) if mine(zid) else null


# ═══════════ Stock ═══════════

func cap_plus(zid: String) -> int:
	var gs: Dictionary = etat.g
	if not gs.has(zid) or not mine(zid):
		return 0
	return int(NIVEAUX[mini(int(gs[zid].get("niv", 0)), NIVEAUX.size() - 1)].places)


## Achète l'agrandissement suivant sur le compte du garage → {ok, why}.
func agrandir(zid: String) -> Dictionary:
	if not mine(zid):
		return {"ok": false, "why": "Ce garage n'est pas à vous."}
	var g := G(zid)
	if int(g.niv) + 1 >= NIVEAUX.size():
		return {"ok": false, "why": "La réserve est déjà au plus grand."}
	var n: Dictionary = NIVEAUX[int(g.niv) + 1]
	var s := carriere.societe(zid)
	if float(s.compte) < float(n.prix):
		return {"ok": false, "why": "Le compte du garage ne contient que %s (il faut %s)." % [Partie.euros(float(s.compte)), Partie.euros(float(n.prix))]}
	Societe.op(s, -float(n.prix), "Agrandissement de la réserve : " + str(n.nom).to_lower(), "ch")
	g.niv = int(g.niv) + 1
	verifier_objectifs(zid)
	return {"ok": true}


func suivre_courantes(zid: String, mn: int, cible: int) -> void:
	var g := G(zid)
	for p: Dictionary in Catalogues.pieces():
		if StockAtelier.courante(str(p.id)):
			g.auto.ids[str(p.id)] = [mn, cible]
	g.auto.on = true


## Le travail automatique du patron commande-t-il en express (avant 17 h, 18 € de port) ? Oui par défaut, y compris dans une partie d'avant ce
## réglage (clé absente) ; réglé au bureau, enregistré avec le garage.
func express(zid: String) -> bool:
	return bool(G(zid).get("express", true))


func basculer_express(zid: String) -> void:
	G(zid).express = not express(zid)


## Commande du soir (js/66 reappro) : chaque pièce suivie sous son minimum remonte à la quantité visée, dans la limite du
## budget, de la place libre et du compte du garage → {n, cout, ids} ({} si rien à faire hors du soir).
func reappro(zid: String, force := false, quand := -1.0) -> Dictionary:
	if not mine(zid) or carriere.jeu == null or carriere.jeu.atelier == null:
		return {}
	var g := G(zid)
	if not bool(g.auto.on) and not force:
		return {}
	var a := carriere.jeu.atelier
	var st := a.stock
	var need := {}
	var cout := 0.0
	var n := 0
	var budget := maxf(0.0, float(g.auto.get("budget", BUDGET0)))
	var place := st.libre(zid) - st._en_commande_total(zid)
	for id: String in g.auto.ids:
		if Catalogues.piece(id).is_empty():
			continue
		var q: Array = g.auto.ids[id]
		var qte := st.qte(zid, id) + st.en_commande(zid, id)
		if qte >= int(q[0]):
			continue
		var k := mini(maxi(0, int(q[1]) - qte), place)
		var pu := StockAtelier.prix_web(id)
		while k > 0 and cout + pu * k > budget:
			k -= 1
		if k <= 0:
			continue
		need[id] = k
		cout += pu * k
		n += k
		place -= k
	if n == 0:
		return {"n": 0, "cout": 0.0, "ids": []}
	var s := carriere.societe(zid)
	var r := st.commander(zid, need, "next", "biz", quand if quand >= 0.0 else a.t_abs(), func() -> float: return float(s.compte),
		func(m: float, motif: String) -> void: Societe.op(s, -m, motif, "ch"))
	if not r.ok:
		Interface.notifier("%s : réapprovisionnement automatique impossible (%s)" % [StockAtelier.nom_lieu(zid), r.why], "attention")
		return {"n": 0, "cout": 0.0, "ids": [], "why": r.why}
	var pl := "s" if n > 1 else ""
	Interface.notifier("%s : réapprovisionnement automatique, %d pièce%s commandée%s (%s), livraison demain 9 h." % [StockAtelier.nom_lieu(zid), n, pl, pl, Partie.euros(float(r.ord.cout))], "info")
	return {"n": n, "cout": float(r.ord.cout), "ids": need.keys()}


## Appelé deux fois par seconde : à partir de 19 h, commande automatique des garages qui l'ont activée, une fois par soir. Un travail qui
## finit à 20 h, ou une nuit commencée tôt, ne la fait pas sauter (voir nouveau_jour).
func surveiller_heure() -> void:
	var h := int(Partie.minute / 60.0)
	if h == _derniere_heure:
		return
	_derniere_heure = h
	if h >= HEURE_REAPPRO:
		_commandes_du_soir(_jour())


func _commandes_du_soir(d: int) -> void:
	for zid: String in (etat.g as Dictionary).keys():
		var au: Dictionary = G(zid).auto
		if bool(au.on) and int(au.get("soir", -1)) < d:
			au.soir = d
			reappro(zid, false, d * 1440.0 + HEURE_REAPPRO * 60.0)


# ═══════════ Prix ═══════════

func taux_base(zid: String) -> float:
	return Catalogues.taux_horaire(zid)


func taux(zid: String) -> float:
	var g: Variant = _lu(zid)
	var b := taux_base(zid)
	if g == null or g.taux == null or float(g.taux) == 0.0:
		return b
	return clampf(ReglesAtelier.rond(float(g.taux)), ReglesAtelier.rond(b * TAUX_MIN), ReglesAtelier.rond(b * TAUX_MAX))


func marge(zid: String) -> float:
	var g: Variant = _lu(zid)
	if g == null:
		return MARGE0
	var m := float(g.get("marge", MARGE0))
	return clampf(m if m != 0.0 else MARGE0, MARGE_MIN, MARGE_MAX)


## Indice de prix vu par le client : main-d'œuvre 60 %, pièces 40 % ; 1 = prix habituels.
func indice(zid: String) -> float:
	return r2(0.6 * taux(zid) / taux_base(zid) + 0.4 * marge(zid) / MARGE0)


func _ressenti(zid: String) -> float:
	var i := indice(zid)
	return i if i <= 1.0 else 1.0 + (i - 1.0) / (1.0 + reputation(zid) / 100.0)


func flux_prix(zid: String) -> float:
	return clampf(pow(_ressenti(zid), -2.0), FLUX_MIN, FLUX_MAX)


## Étoiles retirées à la note quand les prix sont élevés (jamais de bonus).
func exigence(zid: String) -> float:
	return r2(maxf(0.0, _ressenti(zid) - 1.0) * 2.5) if mine(zid) else 0.0


func fixer_prix(zid: String, t: Variant, m: Variant) -> bool:
	if not mine(zid):
		return false
	var g := G(zid)
	var b := taux_base(zid)
	if t != null:
		g.taux = clampf(ReglesAtelier.rond(float(t)), ReglesAtelier.rond(b * TAUX_MIN), ReglesAtelier.rond(b * TAUX_MAX))
	if m != null:
		g.marge = clampf(r2(float(m)), MARGE_MIN, MARGE_MAX)
	return true


const PERDUS := 3                 ## clients repartis faute de place…
const PERDUS_JOURS := 3           ## … sur autant de jours
const NOTES := 5                  ## les dernières voitures rendues, toutes à 4 ou 5 étoiles
const CONSEIL_JOURS := 14         ## le conseil n'est redit qu'après ce temps ; à l'ordinateur il reste CONSEIL_VU jours
const CONSEIL_VU := 3
const REP_PRIX := 60.0            ## points de réputation (sur 100, 4 étoiles) : en dessous, monter les prix fait retomber les étoiles
const DEJA_CHER := 1.1            ## indice de prix : au-delà, le joueur a compris, et monter encore coûterait des étoiles


## Un client repart de l'accueil sans qu'un pont se soit libéré.
func client_perdu(zid: String) -> void:
	if mine(zid):
		var j := _j(zid, _jour())
		j.perdus = int(j.get("perdus", 0)) + 1


## Plus de clients que de place, des notes bonnes et 4 étoiles au garage : les prix peuvent monter. Jamais avec une note sous 4 : monter les prix en ferait perdre.
func peut_monter_ses_prix(zid: String) -> bool:
	if not mine(zid) or indice(zid) >= DEJA_CHER or reputation(zid) < REP_PRIX:
		return false
	var jours: Dictionary = carriere.gestion.G(zid).jours
	var perdus := 0
	for d in range(_jour() - PERDUS_JOURS + 1, _jour() + 1):
		perdus += int(jours.get(str(d), {}).get("perdus", 0))
	var reg: Array = (carriere.gestion.G(zid).reg as Array).slice(-NOTES)
	return perdus >= PERDUS and reg.size() == NOTES and reg.all(func(x: Dictionary) -> bool: return int(x.note) >= 4)


## Au réveil : le garage dont les prix peuvent monter, ou "". Dit une fois par période, seulement chez soi.
func conseil_des_prix() -> String:
	for zid: String in carriere.garages_possedes():
		if _jour() - int(G(zid).get("conseil_prix", -CONSEIL_JOURS)) >= CONSEIL_JOURS and peut_monter_ses_prix(zid):
			G(zid).conseil_prix = _jour()
			return zid
	return ""


## Le conseil du réveil se retrouve quelques jours à l'ordinateur du bureau, tant qu'il reste vrai.
func conseil_au_bureau(zid: String) -> bool:
	return _jour() - int(G(zid).get("conseil_prix", -CONSEIL_JOURS)) < CONSEIL_VU and peut_monter_ses_prix(zid)


# ═══════════ Travaux acceptés ═══════════

## Famille d'un modèle de travaux (identifiant ou tuple js/41 TPL).
static func famille(tpl: Variant) -> String:
	var id := str(tpl[0]) if tpl is Array else str(tpl)
	for k: String in FAMILLES:
		if (FAMILLES[k].tpl as Array).has(id):
			return k
	var t := ReglesAtelier.modele_travaux(id)
	if not t.is_empty():
		var p := Catalogues.piece(str(t[2][0]))
		if not p.is_empty() and PAR_COMP.has(str(p.comp)):
			return str(PAR_COMP[str(p.comp)])
	return "moteur"


func accepte(zid: String, fam: String) -> bool:
	var g: Variant = _lu(zid)
	return g == null or g.acc.get(fam, true) != false


func preset(zid: String, cle: String) -> bool:
	if not PRESETS.has(cle) or not mine(zid):
		return false
	var g := G(zid)
	for k: String in FAMILLES:
		g.acc[k] = (PRESETS[cle].f as Array).has(k)
	return true


func basculer(zid: String, fam: String) -> bool:
	if not mine(zid) or not FAMILLES.has(fam):
		return false
	var g := G(zid)
	g.acc[fam] = g.acc.get(fam, true) == false
	var une := false
	for k: String in FAMILLES:
		une = une or g.acc.get(k, true) != false
	if not une:
		g.acc[fam] = true
	return true


## Part des demandes acceptées : modèles de travaux pondérés (70 %) et pannes (30 %).
func part(zid: String) -> float:
	if _lu(zid) == null:
		return 1.0
	var tot := 0.0
	var ok := 0.0
	for t: Array in Catalogues.modeles_travaux():
		tot += float(t[3])
		if accepte(zid, famille(t)):
			ok += float(t[3])
	var travaux := ok / tot if tot > 0.0 else 1.0
	return r2(0.7 * travaux + 0.3 * (1.0 if accepte(zid, "pannes") else 0.0))


## Affluence : prix × racine de la part acceptée × réputation × bonus des objectifs × contrat de flotte en cours.
func flux(zid: String) -> float:
	var g: Variant = _lu(zid)
	if g == null:
		return 1.0
	var rep := 0.8 + 0.5 * reputation(zid) / 100.0
	var bonus := 1.0 + float(g.get("bonus", 0.0))
	var c: Variant = g.get("contrat")
	var flotte := CONTRAT_FLUX if c is Dictionary and c.statut == "encours" else 1.0
	return r2(flux_prix(zid) * sqrt(maxf(0.05, part(zid))) * rep * bonus * flotte)


## Réglages vus par l'atelier pour les clients qui arrivent ({} hors d'un garage à soi).
func reglages(zid: String) -> Dictionary:
	if not mine(zid):
		return {}
	return {"taux": taux(zid), "pm": marge(zid), "nm": exigence(zid), "flux": flux(zid),
		"accepte": func(f: String) -> bool: return accepte(zid, f), "famille": Patron.famille}


# ═══════════ Réputation ═══════════

func reputation(zid: String) -> float:
	var gs: Dictionary = etat.g
	if gs.has(zid) and gs[zid].get("rep") != null:
		return float(gs[zid].rep)
	return REP0


func etoiles(zid: String) -> int:
	return mini(5, 1 + int(floor(reputation(zid) / 20.0)))


func _aj_rep(zid: String, dx: float) -> void:
	var g := G(zid)
	g.rep = r2(clampf((float(g.rep) if g.get("rep") != null else REP0) + dx, 0.0, 100.0))


## Une voiture rendue dans le garage (joueur ou employé) : réputation, contrat de flotte, registre, objectifs.
func rendue(job: Dictionary, qui := MOI) -> void:
	var zid := str(job.get("zone", ""))
	if job.get("noir") or not mine(zid):
		return
	var n := int(job.get("note", 0))
	var garantie := bool(job.get("garantie", false))
	var dx := 0.2 if n >= 4 else (0.0 if n == 3 else -1.5)
	if garantie:
		dx -= 2.0
	_aj_rep(zid, dx)
	var c: Variant = G(zid).get("contrat")
	if c is Dictionary and c.statut == "encours" and n >= 3 and not garantie:
		c.faits = int(c.faits) + 1
	carriere.gestion.inscrire(job, qui)
	verifier_objectifs(zid)


# ═══════════ Suivi de gestion (js/65 : agrégats par jour, tableau de bord) ═══════════

func _j(zid: String, d: int) -> Dictionary:
	return carriere.gestion.J(zid, d)


## Catégorie d'une opération du compte (js/65 catOf) : [rx|ch, clé] ou [] (hors exploitation).
static func categorie(dx: float, motif: String, cat: String) -> Array:
	if cat == "ca":
		return ["rx", "atelier"] if motif.begins_with("Voiture rendue") else ["rx", "autres"]
	if cat == "is" or motif.contains("Impôt"):
		return ["ch", "impots"]
	if cat != "ch":
		return []
	for debut: String in ["Salaires de la semaine", "Indemnité de licenciement", "Annonce d'embauche", "Formation"]:
		if motif.begins_with(debut):
			return ["ch", "personnel"]
	if motif.begins_with("Salaire de "):
		return ["ch", "associes"]
	if motif.to_lower().contains("prêt"):
		return ["ch", "pret"]
	if motif.begins_with("Charges du garage") or motif.begins_with("Loyer"):
		return ["ch", "batiment"]
	if motif.contains("ièce"):
		return ["ch", "pieces"]
	return ["ch", "autres"]


## Une opération sur le compte d'un garage (événement carriere:operation).
func operation(zid: String, dx: float, motif: String, cat: String) -> void:
	if dx == 0.0 or not mine(zid):
		return
	var k := categorie(dx, motif, cat)
	if k.is_empty():
		return
	var j := _j(zid, _jour())
	var v := dx if k[0] == "rx" else -dx
	j[k[0]][k[1]] = r2(float((j[k[0]] as Dictionary).get(k[1], 0.0)) + v)


## Un client arrive (affluence relevée avec l'indice de prix et le facteur d'affluence du moment).
func arrivee(ordre: Dictionary) -> void:
	var zid := str(ordre.get("zone", ""))
	if not mine(zid) or ordre.get("garantie"):
		return
	var j := _j(zid, _jour())
	j.arr = int(j.arr) + 1
	j.ix = r2(float(j.ix) + indice(zid))
	j.fx = r2(float(j.fx) + flux(zid))


## Tableau de bord (js/65 bord), tenu par Gestion.
func bord(zid: String, k: String) -> Dictionary:
	return carriere.gestion.bord(zid, k)


# ═══════════ Objectifs, contrats de flotte, récapitulatif ═══════════

func etat_objectifs(zid: String) -> Dictionary:
	var o := {"staff": 0, "vEq": 0, "b7": 0.0, "b30": 0.0, "niv": int(G(zid).niv), "rep": reputation(zid)}
	if effectif.is_valid():
		o.staff = int(effectif.call(zid))
	var jours: Dictionary = carriere.gestion.G(zid).jours
	for kj: String in jours:
		for q: String in jours[kj].p:
			if not q.begins_with("p:"):
				o.vEq = int(o.vEq) + int(jours[kj].p[q].n)
	o.b7 = float(bord(zid, "sem").benefice)
	o.b30 = float(bord(zid, "mois").benefice)
	return o


func _recompense(zid: String, id: String) -> void:
	var g := G(zid)
	match id:
		"premier", "equipe2":
			_aj_rep(zid, 3.0)
		"reserve":
			_aj_rep(zid, 2.0)
		"v25", "benef7":
			g.bonus = r2(float(g.get("bonus", 0.0)) + 0.05)
		"rep60":
			g.primePlus = 0.5
		"v100":
			g.bonus = r2(float(g.get("bonus", 0.0)) + 0.1)
		"benef30":
			_aj_rep(zid, 5.0)


func verifier_objectifs(zid: String) -> void:
	if not mine(zid):
		return
	var g := G(zid)
	if not g.has("obj"):
		g.obj = {}
	var d := etat_objectifs(zid)
	for o: Dictionary in OBJECTIFS:
		if not (g.obj as Dictionary).has(o.id) and float(d[o.k]) >= float(o.s):
			g.obj[o.id] = _jour()
			_recompense(zid, str(o.id))
			Interface.notifier("%s — objectif atteint : %s. Récompense : %s." % [StockAtelier.nom_lieu(zid), o.nom, o.rec], "bien")


func objectifs(zid: String) -> Array:
	var g := G(zid)
	var d := etat_objectifs(zid)
	var l := []
	for o: Dictionary in OBJECTIFS:
		l.append({"id": o.id, "nom": o.nom, "but": str(o.nom) + (", %s" % o.note if o.has("note") else ""), "rec": o.rec, "fait": (g.get("obj", {}) as Dictionary).has(o.id), "ok": float(d[o.k]) >= float(o.s),
			"ou": "%d" % int(d[o.k]) if o.k == "vEq" and int(o.s) > 1 else (Partie.euros(float(d[o.k])) if str(o.k) in ["b7", "b30"] else "")})
	return l


func suivant(zid: String) -> Dictionary:
	for o: Dictionary in objectifs(zid):
		if not o.fait:
			return o
	return {}


## Une entreprise propose un contrat de flotte (garage avec une équipe et au moins 35 de réputation).
func proposer(zid: String) -> void:
	var g := G(zid)
	var c: Variant = g.get("contrat")
	if c is Dictionary and c.statut != "fini":
		return
	var n := int(effectif.call(zid)) if effectif.is_valid() else 0
	if n == 0 or reputation(zid) < 35.0:
		return
	var obj := 28 * n
	var prime := ReglesAtelier.rond(obj * 25.0 * (1.0 + float(g.get("primePlus", 0.0))) / 10.0) * 10.0
	var nom: String = CLIENTS[rng.randi() % CLIENTS.size()]
	g.contrat = {"nom": nom, "obj": obj, "prime": prime, "faits": 0, "statut": "propose", "expire": _jour() + 2, "fin": 0}
	Interface.notifier("%s : %s propose un contrat (%d voitures en 7 jours, prime %s). Voir « Mon garage »." % [StockAtelier.nom_lieu(zid), nom, obj, Partie.euros(prime)], "info")


func accepter(zid: String) -> bool:
	var c: Variant = G(zid).get("contrat")
	if not (c is Dictionary) or c.statut != "propose":
		return false
	c.statut = "encours"
	c.fin = _jour() + 7
	c.faits = 0
	return true


func refuser(zid: String) -> bool:
	var c: Variant = G(zid).get("contrat")
	if c is Dictionary and c.statut == "propose":
		c.statut = "fini"
	return true


func fin_contrat(zid: String) -> void:
	var c: Variant = G(zid).get("contrat")
	if not (c is Dictionary):
		return
	if c.statut == "propose" and _jour() > int(c.expire):
		c.statut = "fini"
		c.issue = "expire"
		return
	if c.statut != "encours" or _jour() < int(c.fin):
		return
	c.statut = "fini"
	if int(c.faits) >= int(c.obj):
		c.issue = "reussi"
		_aj_rep(zid, 4.0)
		Societe.op(carriere.societe(zid), float(c.prime), "Contrat de flotte : " + str(c.nom), "ca")
		Interface.notifier("%s : contrat %s réussi (%d/%d) ! Prime de %s et réputation en hausse." % [StockAtelier.nom_lieu(zid), c.nom, c.faits, c.obj, Partie.euros(float(c.prime))], "bien")
	else:
		c.issue = "manque"
		_aj_rep(zid, -3.0)
		Interface.notifier("%s : contrat %s manqué (%d/%d) : réputation en baisse." % [StockAtelier.nom_lieu(zid), c.nom, c.faits, c.obj], "attention")


## Récapitulatif de la semaine (js/66 recap), gardé sur 8 semaines.
func recap(zid: String) -> Dictionary:
	var g := G(zid)
	if not g.has("recaps"):
		g.recaps = []
	var b := bord(zid, "sem")
	if b.vide:
		return {}
	var n := int(b.joueur.n) + int(b.employes.n)
	var s := suivant(zid)
	var r := {"d": _jour(), "ca": ReglesAtelier.rond(float(b.ca)), "benef": ReglesAtelier.rond(float(b.benefice)), "n": n, "suivant": s.get("nom"), "best": null}
	for x: Dictionary in carriere.gestion.equipe(zid, "sem"):   # meilleur employé de la semaine
		if not x.player and not x.recep and int(x.n) > 0:
			r.best = {"nom": x.nom, "marge": ReglesAtelier.rond(float(x.marge))}
			break
	(g.recaps as Array).push_front(r)
	while (g.recaps as Array).size() > 8:
		(g.recaps as Array).pop_back()
	Interface.notifier("Semaine %s : %d voitures, chiffre d'affaires %s, bénéfice %s%s%s" % [StockAtelier.au(StockAtelier.nom_lieu(zid)), n,
		Partie.euros(float(r.ca)), Partie.euros(float(r.benef)), (", meilleur employé : %s" % r.best.nom) if r.best is Dictionary else "", (". Objectif suivant : %s." % s.nom) if not s.is_empty() else "."],
		"bien" if float(r.benef) >= 0.0 else "attention")
	return r


## Jour après jour (js/66 'day') : fin des contrats, objectifs, proposition de contrat le 3e jour de la semaine, bilan.
func nouveau_jour(d: int) -> void:
	if carriere == null:
		return
	_commandes_du_soir(d - 1)            # l'horloge a sauté la soirée (nuit, long travail)
	for zid: String in carriere.garages_possedes():
		fin_contrat(zid)
		verifier_objectifs(zid)
		if d % 7 == 3 and rng.randf() < 0.7:
			proposer(zid)
		if (d - 1) % 7 == 0:
			recap(zid)


func ecrire() -> Dictionary:
	return etat.duplicate(true)


func lire(d: Variant) -> void:
	etat = {"g": {}, "gest": {}}
	if d is Dictionary:
		etat.merge((d as Dictionary).duplicate(true), true)
