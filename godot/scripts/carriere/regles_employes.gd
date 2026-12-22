class_name ReglesEmployes
extends RefCounted
## Règles des employés d'un garage à soi (portage des tables et formules de js/60-meca-employes.js, MWEMP) : postes,
## candidatures (CV), salaire du marché, durée d'une pièce, probabilité d'erreur, plancher de négociation, formation.
## Le hasard passe par `rnd: Callable() → float` (comme Math.random) : avec la même suite de nombres, les mêmes CV que
## la version web (références dans tests/domaines/employes_references.json).

const OPEN0 := 480
const OPEN1 := 1140
const TAXP := 0.45            ## charges patronales sur les salaires
const FRAIS_ANN := 30.0       ## une annonce (compte du garage)
const PILE_MAX := 12          ## CV en attente au plus
const MAX_STAFF := 8
const MARCHE := 3.0           ## mètres parcourus par minute de jeu dans l'atelier
const DUREE := [1.3, 0.11, 0.55, 1.7]
const ERREUR := [0.26, 0.05, 0.05, 900.0]
const PATIENCE_EQUIPE := 2200 ## minutes d'ouverture avant qu'un client de l'équipe reprenne sa voiture
const FORMATION := {"prix": 1200.0, "jours": 2, "gain": 1}
const COMPS := ["entretien", "freinage", "liaison", "moteur", "transmission", "electricite", "diagnostic", "preparation", "accueil"]
const WORKC := ["entretien", "freinage", "liaison", "moteur", "transmission", "electricite", "diagnostic"]
const CNOM := {"entretien": "Entretien", "freinage": "Freinage", "liaison": "Liaison au sol", "moteur": "Moteur", "transmission": "Transmission",
	"electricite": "Électricité", "diagnostic": "Diagnostic", "preparation": "Préparation", "accueil": "Accueil et relation client"}
const POSTES := {
	"apprenti": {"nom": "Apprenti", "sal": 1150, "niv": [0, 2], "age": [17, 24], "work": true, "vit": 0.8},
	"mecanicien": {"nom": "Mécanicien", "sal": 2100, "niv": [2, 5], "age": [21, 46], "work": true, "vit": 1.0},
	"chef": {"nom": "Chef d'atelier", "sal": 3100, "niv": [4, 8], "age": [30, 56], "work": true, "vit": 1.1, "chef": true},
	"preparateur": {"nom": "Préparateur (tuning)", "sal": 2500, "niv": [3, 6], "age": [22, 45], "work": true, "vit": 1.0, "prep": true},
	"receptionniste": {"nom": "Réceptionniste", "sal": 1800, "niv": [0, 1], "age": [20, 52], "accueil": true},
}
const PH := ["Louis", "Hugo", "Léo", "Jules", "Nathan", "Tom", "Karim", "Mehdi", "Enzo", "Paul", "Samir", "Lucas", "Antoine", "Yanis", "Mathieu", "Bruno", "Franck", "Olivier", "Thierry", "Dylan"]
const PF := ["Léa", "Camille", "Inès", "Sarah", "Manon", "Emma", "Julie", "Chloé", "Nadia", "Clara", "Laura", "Anaïs", "Sophie", "Marion", "Fatou", "Élise"]
const NM := ["Martin", "Bernard", "Durand", "Petit", "Robert", "Richard", "Simon", "Michel", "Leroy", "Girard", "Bonnet", "Dupont", "Fontaine", "Roussel", "Mercier", "Blanchard", "Guérin", "Perrot", "Lemaire", "Chevalier", "Boucher", "Poirier"]
const ENTR := ["Garage Martel", "Auto Services du Port", "Pneus & Freins Express", "Garage de la Gare", "Carrosserie Lemoine", "Concession Rivière", "Atelier du Centre", "Garage des Lilas", "Dépannage Fabre"]
const FORM := {"entretien": "CAP maintenance des véhicules", "freinage": "Bac pro maintenance des véhicules", "liaison": "CAP maintenance des véhicules",
	"moteur": "BTS maintenance des véhicules", "transmission": "Bac pro maintenance des véhicules", "electricite": "Bac pro électrotechnique",
	"diagnostic": "BTS maintenance des véhicules", "preparation": "Formation préparation sportive", "accueil": "BTS gestion de la PME"}
## Apparence (js/60b genAp) : peau, cheveux, vêtements de ville, bleu de travail.
const SKIN := [0xf3cfae, 0xe6b48a, 0xc98d62, 0x95623f, 0x5e3b27]
const HAIR := [0x16120f, 0x3a2616, 0x6b4524, 0xa8793a, 0xc9b37a, 0x8a8a8a, 0x7a2a16]
const SHIRT := [0x2f5aa8, 0x2a7a5a, 0x9a3a3a, 0xc8a030, 0x6a4a8a, 0x3a3a42, 0xd8d4c8, 0x2a8aa0]
const PANTS := [0x20242c, 0x3a3f4a, 0x4a3a2a, 0x2a3a5a]
const WORK := [0x1f4a8a, 0x2a3f6a, 0x3a4a2a, 0x6a2a1a]
const PRESTIGE := {"garage1": 0.0, "garage2": 0.4, "garage3": 1.0, "garage4": 0.8, "garage5": 0.0, "garage6": 0.3, "garage7": 0.7, "tune1": 0.6, "tune2": 0.5}


static func rond(x: float) -> float:
	return ReglesAtelier.rond(x)


static func r2(x: float) -> float:
	return ReglesAtelier.r2(x)


## Arrondi de Math.round sur un entier signé (rond l'est déjà) ; clamp de js.
static func _c(x: float, a: float, b: float) -> float:
	return maxf(a, minf(b, x))


static func _rint(rnd: Callable, a: int, b: int) -> int:
	return a + int(floor(float(rnd.call()) * float(b - a + 1)))


static func _pick(rnd: Callable, l: Array) -> Variant:
	return l[int(floor(float(rnd.call()) * l.size()))]


static func prestige(zid: String) -> float:
	return float(PRESTIGE.get(zid, 0.2))


static func poste(id: String) -> Dictionary:
	return POSTES.get(id, {})


static func travaille(id: String) -> bool:
	return bool(poste(id).get("work", false))


## Apparence tirée au hasard (js/60b genAp, même ordre de tirage).
static func apparence(rnd: Callable, fem: bool) -> Dictionary:
	var ap := {"skin": _pick(rnd, SKIN), "hair": _pick(rnd, HAIR), "hs": int(floor(float(rnd.call()) * 4.0)), "shirt": _pick(rnd, SHIRT),
		"pants": _pick(rnd, PANTS), "work": _pick(rnd, WORK)}
	ap.h = 1.6 + float(rnd.call()) * 0.14 if fem else 1.68 + float(rnd.call()) * 0.18
	ap.beard = (not fem) and float(rnd.call()) < 0.25
	ap.glasses = float(rnd.call()) < 0.2
	ap.fem = fem
	ap.seed = int(floor(float(rnd.call()) * 1e6))
	return ap


## Compétences réelles d'un candidat (js/60 genSkills) : 0 à 10 selon le poste et la qualité q.
static func competences(rnd: Callable, po: String, q: float, tune: bool) -> Dictionary:
	var P := poste(po)
	var lo := float(P.niv[0])
	var hi := float(P.niv[1])
	var sk := {}
	var base := lo + (hi - lo) * q
	if P.get("accueil", false):
		sk.accueil = _c(rond(2.0 + q * 7.0 + float(rnd.call()) * 1.5), 1, 10)
		for c: String in WORKC:
			sk[c] = 0
		return sk
	var top: String = _pick(rnd, WORKC)
	for c: String in WORKC:
		sk[c] = _c(rond(base + (1.5 if c == top else 0.0) + (float(rnd.call()) - 0.5) * 2.6), 0, 10)
	if P.get("prep", false) or tune:
		sk.preparation = _c(rond(base + float(rnd.call()) * 1.5), 0, 10)
	if po == "apprenti":
		for c: String in WORKC:
			sk[c] = minf(float(sk[c]), 3.0)
	return sk


## Personnalité cachée (js/60 genPerso).
static func personnalite(rnd: Callable, q: float) -> Dictionary:
	var t := func() -> float: return _c(rond((float(rnd.call()) * 0.75 + q * 0.25 + (float(rnd.call()) - 0.5) * 0.2) * 100.0) / 100.0, 0.02, 0.98)
	var honnete := _c(float(rnd.call()) * 0.85 + 0.1 + (q - 0.5) * 0.1, 0.05, 0.98)
	var ponct: float = t.call()
	var motiv: float = t.call()
	var courtoisie: float = t.call()
	var stress := _c(1.0 - float(t.call()) + (float(rnd.call()) - 0.5) * 0.3, 0.02, 0.98)
	return {"honnete": honnete, "ponct": ponct, "motiv": motiv, "courtoisie": courtoisie, "stress": stress}


## Un CV (js/60 genCV), même ordre de tirage que la version web. `id` et `jour` fournis par l'appelant.
static func cv(rnd: Callable, zid: String, po: String, q: float, id: String, jour: int) -> Dictionary:
	var P := poste(po)
	var accueil: bool = P.get("accueil", false)
	var fem := float(rnd.call()) < (0.65 if accueil else 0.3)
	var age := _rint(rnd, int(P.age[0]), int(P.age[1]))
	var ap := apparence(rnd, fem)
	var nom := "%s %s" % [_pick(rnd, PF) if fem else _pick(rnd, PH), _pick(rnd, NM)]
	var vrai := competences(rnd, po, q, zid.begins_with("tune"))
	var perso := personnalite(rnd, q)
	var enj := float(perso.honnete) < 0.45 and float(rnd.call()) < 0.8
	var faux := float(perso.honnete) < 0.3 and float(rnd.call()) < 0.6
	var trou := float(rnd.call()) < 0.22
	var decl := vrai.duplicate()
	if enj:
		for c: String in decl:
			if float(decl[c]) >= 1.0 or accueil:
				decl[c] = _c(float(decl[c]) + float(_rint(rnd, 1, 2)) * (1.0 if float(decl[c]) >= 1.0 else 0.0), 0, 10)
	var best := "accueil"
	if not accueil:
		var cles: Array = vrai.keys().filter(func(c: String) -> bool: return WORKC.has(c))
		best = cles[0]
		for c: String in cles:   # tri stable décroissant (js sort) : le premier des meilleurs
			if float(vrai[c]) > float(vrai[best]):
				best = c
	var dipl := []
	if not accueil and po != "apprenti" and (float(vrai[best]) >= 2.0 or faux):
		dipl.append({"nom": "BTS maintenance des véhicules" if faux else FORM[best], "vrai": not faux})
	elif accueil:
		dipl.append({"nom": FORM.accueil, "vrai": true})
	else:
		dipl.append({"nom": "Brevet des collèges", "vrai": true})
		dipl.append({"nom": "CAP maintenance des véhicules (en cours)" if float(rnd.call()) < 0.5 else "Bac pro maintenance (en cours)", "vrai": true})
	var n_exp := _rint(rnd, 0, 1) if po == "apprenti" else mini(3, maxi(1, int(floor((age - 20) / 6.0)) + (1 if float(rnd.call()) < 0.4 else 0)))
	var exp := []
	for i in n_exp:
		var ans := _rint(rnd, 1, 5)
		var lieu: String = _pick(rnd, ENTR)
		exp.append({"lieu": lieu, "poste": "Accueil" if accueil else ("Mécanicien confirmé" if i == 0 and float(vrai[best]) >= 5.0 else "Mécanicien"), "ans": ans,
			"gonfle": enj and i == 0 and float(rnd.call()) < 0.6})
	var qual := []
	if float(perso.honnete) > 0.65 or enj:
		qual.append("Honnête" if float(perso.honnete) > 0.65 else "Fiable")
	if float(perso.ponct) > 0.6 or (float(perso.ponct) < 0.35 and float(rnd.call()) < 0.5):
		qual.append("Ponctuel")
	if float(perso.motiv) > 0.6 or float(rnd.call()) < 0.3:
		qual.append("Motivé")
	if float(perso.courtoisie) > 0.6 or float(rnd.call()) < 0.25:
		qual.append("Aimable avec les clients")
	if float(perso.stress) < 0.35:
		qual.append("Calme sous pression")
	var def := []
	if float(perso.honnete) > 0.75 and float(perso.stress) > 0.6:
		def.append("Un peu stressé(e)")
	if float(perso.honnete) > 0.75 and float(perso.ponct) < 0.4:
		def.append("Pas toujours matinal(e)")
	var moy: float = float(vrai.accueil) if accueil else WORKC.reduce(func(a: float, c: String) -> float: return a + float(vrai[c]), 0.0) / WORKC.size()
	var pret := rond(float(P.sal) * (0.82 + 0.065 * moy + 0.006 * (age - 25)) * (0.95 + float(rnd.call()) * 0.12) / 10.0) * 10.0
	return {"id": id, "zid": zid, "poste": po, "nom": nom, "age": age, "ap": ap, "vrai": vrai, "decl": decl, "perso": perso, "enj": enj, "faux": faux,
		"trou": trou, "dipl": dipl, "exp": exp, "qual": qual.slice(0, 4), "def": def, "pret": pret, "jour": jour, "statut": "nouveau", "notes": []}


## Nombre de CV attendus par jour pour une annonce (js/60 arrivals) et qualité d'un candidat.
static func lambda_cv(salaire: float, po: String, rep: float, zid: String) -> float:
	var ratio := salaire / float(poste(po).sal)
	return _c(0.7 + (ratio - 1.0) * 4.0 + rep / 100.0 * 1.6 + prestige(zid) * 0.8, 0.25, 3.2)


static func qualite_cv(salaire: float, po: String, rep: float, zid: String, r: float) -> float:
	var ratio := salaire / float(poste(po).sal)
	return _c(0.38 + (ratio - 1.0) * 1.3 + rep / 100.0 * 0.25 + prestige(zid) * 0.12 + (r - 0.5) * 0.55, 0.02, 0.98)


## Accorde un texte (« attentif(ve) », « Le/la candidat(e) », « il/elle ») selon l'apparence tirée du candidat ou du salarié.
static func accord(qui: Dictionary, t: String) -> String:
	var f := bool((qui.get("ap", {}) as Dictionary).get("fem", false))
	for r: Array in [["attentif(ve)", "attentif", "attentive"], ["franc(he)", "franc", "franche"], ["Le/la", "Le", "La"], ["le/la", "le", "la"],
			["Il/elle", "Il", "Elle"], ["il/elle", "il", "elle"], ["(e)", "", "e"]]:
		t = t.replace(str(r[0]), str(r[2 if f else 1]))
	return t


## Salaire du marché d'un employé (js/60 marche) : plus il est compétent, plus il vaut cher.
static func marche(e: Dictionary) -> float:
	var m := 0.0
	for k: String in e.sk:
		m = maxf(m, float(e.sk[k]))
	return rond(float(poste(str(e.poste)).sal) * (1.0 + 0.03 * maxf(0.0, m - 2.0)))


## Vitesse d'un salarié (js/60 mk) : poste, chef d'atelier présent (+10 %), motivation.
static func vitesse(e: Dictionary, chef: bool) -> float:
	return _c(float(poste(str(e.poste)).get("vit", 1.0)) * (1.1 if chef else 1.0) * (1.0 + (float(e.motiv) - 50.0) / 400.0), 0.6, 1.5)


## Minutes pour une pièce (js/60 mk dur).
static func duree_piece(e: Dictionary, id: String, sp: float) -> int:
	var p := Catalogues.piece(id)
	var m := float(e.sk.get(str(p.comp), 0.0)) - float(p.niv)
	return maxi(4, int(rond(float(p.mo) * _c(DUREE[0] - m * DUREE[1], DUREE[2], DUREE[3]) / sp)))


## Probabilité d'erreur à la fin d'une voiture (js/60 finishCar).
static func proba_erreur(e: Dictionary, chef: bool) -> float:
	return _c(ERREUR[0] - ERREUR[1] * ((float(e.sk.get("entretien", 0)) + float(e.sk.get("moteur", 0))) / 2.0) + ERREUR[2] * float(e.perso.stress)
		+ float(e.fatigue) / ERREUR[3] - (0.06 if chef else 0.0), 0.02, 0.3)


## Salaire plancher d'un candidat en négociation (js/60 plancher) ; humeur de l'entretien 0 à 100.
static func plancher(c: Dictionary, humeur: float) -> float:
	var p: Dictionary = c.perso
	return rond(float(c.pret) * (0.86 + 0.06 * (1.0 - float(p.motiv)) + (0.1 if humeur < 35.0 else 0.0) - (0.06 if humeur > 65.0 else 0.0)) / 10.0) * 10.0


## Un employé embauché depuis un CV (js/60 hire).
static func employe(c: Dictionary, id: String, salaire: float, jour: int, idx: int) -> Dictionary:
	return {"id": id, "nom": c.nom, "age": c.age, "poste": c.poste, "sk": (c.vrai as Dictionary).duplicate(), "xp": {}, "perso": c.perso, "ap": c.ap,
		"salaire": rond(salaire if salaire > 0.0 else float(c.pret)), "jour": jour, "humeur": 70.0, "fatigue": 0.0,
		"motiv": rond(50.0 + float(c.perso.motiv) * 35.0), "etat": "libre", "ph": "libre", "car": null, "plan": null, "si": 0, "absent": 0,
		"due": 0.0, "stats": {"voitures": 0, "note": 0, "ca": 0.0, "erreurs": 0}, "demande": null, "bas": 0, "idx": idx, "carry": [], "formation": 0}


## Plan d'une voiture (js/60 mk) : suite d'étapes {k, to, i, min, id, on, av, ar}. Les marches ont une durée calculée à
## l'exécution (distance / MARCHE).
static func plan(e: Dictionary, o: Dictionary, ids: Array, sp: float) -> Array:
	var st := []
	var i := int(o.get("pont", 0))
	st.append({"k": "walk", "to": "shelf"})
	st.append({"k": "take", "ids": ids})
	st.append({"k": "walk", "to": "side", "i": i})
	if o.get("symp") is Dictionary:
		st.append({"k": "diag", "to": "capot", "i": i, "min": maxi(8, int(rond(20.0 / (1.0 + float(e.sk.get("diagnostic", 0)) / 10.0)))), "pose": "capot"})
	var zone := func(id: String) -> String: return str(Catalogues.piece(id).zone)
	var cap := ids.filter(func(id: String) -> bool: return zone.call(id) == "capot")
	var sous := ids.filter(func(id: String) -> bool: return zone.call(id) == "dessous")
	var roue := ids.filter(func(id: String) -> bool: return zone.call(id) == "roue")
	var cab := ids.filter(func(id: String) -> bool: return zone.call(id) == "cabine")
	if not cap.is_empty():
		st.append({"k": "capot", "to": "capot", "i": i, "min": 1, "pose": "capot", "on": 1})
		for id: String in cap:
			st.append({"k": "part", "id": id, "to": "capot", "i": i, "min": duree_piece(e, id, sp), "pose": "capot"})
		st.append({"k": "capot", "to": "capot", "i": i, "min": 1, "pose": "capot", "on": 0})
	if not roue.is_empty() or not sous.is_empty():
		st.append({"k": "lift", "to": "side", "i": i, "min": 3, "pose": "idle", "on": 1})
	if not roue.is_empty():
		var ax := {}
		for id: String in roue:
			ax[str(Catalogues.piece(id).ax)] = true
		var av: bool = ax.has("av") or ax.has("*")
		var ar: bool = ax.has("ar") or ax.has("*")
		st.append({"k": "roues", "to": "wheel", "i": i, "min": 5, "pose": "roue", "av": 1 if av else 0, "ar": 1 if ar else 0, "on": 1})
		for id: String in roue:
			st.append({"k": "part", "id": id, "to": "wheel", "i": i, "min": duree_piece(e, id, sp), "pose": "roue"})
		st.append({"k": "roues", "to": "wheel", "i": i, "min": 5, "pose": "roue", "on": 0})
	for id: String in sous:
		st.append({"k": "part", "id": id, "to": "under", "i": i, "min": duree_piece(e, id, sp), "pose": "dessous"})
	if not roue.is_empty() or not sous.is_empty():
		st.append({"k": "lift", "to": "side", "i": i, "min": 3, "pose": "idle", "on": 0})
	for id: String in cab:
		st.append({"k": "part", "id": id, "to": "side", "i": i, "min": duree_piece(e, id, sp), "pose": "capot"})
	st.append({"k": "fin", "to": "side", "i": i, "min": 2, "pose": "idle"})
	return st


## Pièces encore à faire sur une voiture (js/60 workIds).
static func pieces_a_faire(o: Dictionary) -> Array:
	var l: Array = (o.ordre as Array).duplicate()
	if o.get("symp") is Dictionary:
		var y := ReglesAtelier.symptome(str(o.symp.id))
		var ids := [str(o.symp.c)] + (y.get("ch", []) as Array)
		for id: String in ids:
			if not l.has(id) and (o.parts as Dictionary).has(id) and not o.parts[id].has("na"):
				l.append(id)
	return l.filter(func(id: String) -> bool: return not (o.done as Dictionary).has(id))


## Le salarié sait-il faire cette voiture ? (js/60 capable)
static func capable(e: Dictionary, o: Dictionary) -> bool:
	for id: String in pieces_a_faire(o):
		var p := Catalogues.piece(id)
		if p.is_empty():
			continue
		if int(floor(float(e.sk.get(str(p.comp), 0)))) < int(p.niv):
			return false
	if o.get("symp") is Dictionary and int(floor(float(e.sk.get("diagnostic", 0)))) < int(o.symp.get("dn", 1)):
		return false
	return true
