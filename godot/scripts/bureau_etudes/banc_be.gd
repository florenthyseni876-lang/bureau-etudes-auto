class_name BancBE
extends RefCounted
## Banc d'essai d'un moteur (portage de js/08-banc.js, 12-pannes.js, 14-resistance.js, vérifié à l'identique) : régime, charge,
## températures qui montent et descendent, huile, consommation, pannes provoquées, fatigue des pièces et casse.
##
##   var b := BancBE.new(conception)     b.regler(4000.0, 80.0)     b.avancer(delta)     b.etat → {rpm, tq, pw, T, pOil…}

const TAU_T := {"egt": 0.6, "man": 3.0, "turbo": 4.0, "cat": 7.0, "pipe": 4.0, "head": 9.0, "cover": 11.0, "block": 13.0, "oil": 13.0, "water": 9.0, "intake": 5.0, "charge": 3.0, "ic": 6.0, "amb": 9.0, "pist": 4.0}
const PANNES := ["misfire", "boost", "coolant", "oilpump", "lambda", "cat", "fuelpump", "timing", "headgasket"]

var S: Dictionary
var E: MoteurBE
var pannes: Dictionary:
	get: return usure.pannes
	set(v): usure.pannes = v
var rpm := 0.0
var charge := 0.0                 ## 0 à 100
var marche := true
var T := {}                       ## températures lissées
var usure: Dictionary             ## {dmg, casse, pannes} : partagée entre le banc et la piste (EntrepriseBE.usure)
var dmg: Dictionary:              ## fatigue de chaque organe, 1 = casse
	get: return usure.dmg
	set(v): usure.dmg = v
var casse: Dictionary:            ## {k, rpm, v si c'est en roulant} : organe cassé
	get: return usure.casse
	set(v): usure.casse = v
var montee := {}                  ## accélération à fond en cours : {t, ph, bf, cut, t1}
var etat := {}


func _init(conception: Dictionary, p_usure := {"dmg": {}, "casse": {}, "pannes": {}}) -> void:
	usure = p_usure
	S = conception
	marche = casse.is_empty()
	E = MoteurBE.new(S, pannes)
	rpm = E.idle
	etat = _calculer()


# ═══════════ Pannes (js/12) ═══════════

static func panne_possible(k: String, moteur: MoteurBE) -> bool:
	match k:
		"boost":
			return moteur.boosted
		"lambda":
			return not moteur.dz and moteur.S.fuelSys != "carb"
		"cat":
			return moteur.S.cat != "none"
	return true


static func nom_panne(k: String, moteur: MoteurBE) -> String:
	if k == "misfire":
		return "Injecteur HS (1 cylindre)" if moteur.dz else "Raté d'allumage (1 cylindre)"
	return {"boost": "Fuite de suralimentation", "coolant": "Pompe à eau HS", "oilpump": "Pompe à huile usée", "lambda": "Sonde lambda HS", "cat": "Catalyseur colmaté", "fuelpump": "Pompe à carburant faible", "timing": "Distribution décalée", "headgasket": "Joint de culasse claqué"}[k]


static func texte_panne(k: String, moteur: MoteurBE) -> String:
	if k == "misfire":
		return "Un cylindre ne travaille plus : %d sur %d poussent encore. Moteur qui tremble, carburant imbrûlé qui surchauffe le catalyseur." % [int(moteur.n) - 1, int(moteur.n)]
	return {"boost": "Une durit percée laisse fuir l'air comprimé : il ne reste qu'un cinquième de la pression.",
		"coolant": "Le liquide ne circule plus : la température grimpe sans s'arrêter et le calculateur bride le moteur pour le protéger.",
		"oilpump": "La pression d'huile s'effondre : le film ne tient plus dans les coussinets.",
		"lambda": "Sans mesure d'oxygène, le calculateur enrichit par sécurité : moins de puissance, plus de consommation.",
		"cat": "Les gaz ne s'évacuent plus : le moteur s'étouffe en haut et l'échappement surchauffe.",
		"fuelpump": "Le débit ne suit plus à forte demande : le moteur plafonne à 60 % de sa puissance.",
		"timing": "La courroie ou la chaîne a sauté une dent : les soupapes s'ouvrent au mauvais moment, le moteur respire mal.",
		"headgasket": "Les gaz passent dans le circuit d'eau : perte de compression, surchauffe, fumée blanche."}[k]


func en_panne(k: String) -> bool:
	return OutilsBE.vrai(pannes, k) and panne_possible(k, E)


func provoquer(k: String, oui: bool) -> void:
	pannes[k] = oui
	E = MoteurBE.new(S, pannes)


func tout_reparer() -> void:
	pannes = {}
	E = MoteurBE.new(S, pannes)


## Reconstruit le moteur cassé ou fatigué.
func reconstruire() -> void:
	casse = {}
	dmg = {}
	T = {}
	marche = true
	rpm = E.idle
	charge = 0.0


# ═══════════ Commandes ═══════════

func regler(p_rpm: float, p_charge: float) -> void:
	montee = {}
	rpm = clampf(p_rpm, E.idle, E.limiter)
	charge = clampf(p_charge, 0.0, 100.0)


## Points de fonctionnement tout prêts : "idle", "tq", "pw", "lim".
func point(k: String) -> void:
	regler({"idle": E.idle, "tq": E.peakTrpm, "pw": E.peakPrpm, "lim": E.limiter}[k], 0.0 if k == "idle" else 100.0)


## Accélération à fond sur banc à inertie, du ralenti au rupteur.
func accelerer() -> void:
	if casse.is_empty():
		marche = true
		rpm = E.idle
		montee = {"t": 0.0, "ph": 0, "bf": 0.0 if E.turbo else 1.0, "cut": false, "t1": 0.0}


# ═══════════ Simulation ═══════════

func avancer(dt: float) -> void:
	if not montee.is_empty():
		for i in 4:
			if not _monter(dt / 4.0):
				break
	etat = _calculer()
	if marche and casse.is_empty():
		var st := E.contraintes(etat.rpm, etat.ld, float(montee.bf) if not montee.is_empty() else 1.0, float(T.oil) if not T.is_empty() else 95.0)
		if not T.is_empty():
			st.cool = maxf(float(st.get("cool", 0.0)), float(T.water) / 112.0)
			st.oil = maxf(float(st.get("oil", 0.0)), float(T.oil) / 140.0)
		var k := user(dmg, st, dt, E.ecuOn)
		if k != "":
			casse = {"k": k, "rpm": etat.rpm}
			marche = false
			montee = {}
			charge = 0.0
	_chauffer(dt)


## Le couple disponible accélère une masse tournante ; le turbo charge avec retard ; coupure au rupteur (js/06 engLoop).
func _monter(h: float) -> bool:
	var J := 0.9 * E.L + 0.4
	var K := 30.0 / PI
	montee.t = float(montee.t) + h
	var rf := rpm / E.limiter
	if int(montee.ph) < 2:
		var th := minf(1.0, float(montee.t) / 0.35)
		if montee.cut and rpm < E.limiter - 70.0:
			montee.cut = false
		if rpm >= E.limiter:
			montee.cut = true
			if int(montee.ph) == 0:
				montee.ph = 1
				montee.t1 = 0.0
		if E.turbo:
			var tau := (0.25 + 1.3 * float(S.turboSize) / 100.0) * E.tauK / (0.3 + rf)
			montee.bf = float(montee.bf) + ((0.7 if montee.cut else th) - float(montee.bf)) * (1.0 - exp(-h / tau))
		else:
			montee.bf = 1.0
		rpm += (-_frein(rpm) / (J * 0.15) if montee.cut else E.couple(rpm, montee.bf) * th / J) * K * h
		charge = 0.0 if montee.cut else OutilsBE.rond(th * 100.0)
		if int(montee.ph) == 1:
			montee.t1 = float(montee.t1) + h
			if float(montee.t1) > 1.1:
				montee.ph = 2
		return true
	charge = 0.0
	montee.bf = float(montee.bf) * exp(-h / 0.35)
	rpm -= _frein(rpm) / (J * 0.1) * K * h
	if rpm <= E.idle:
		rpm = E.idle
		montee = {}
		return false
	return true


func _frein(r: float) -> float:
	return (E.frottement(r) + 0.7) * 1e5 * E.dispM3 / (4.0 * PI)


func _calculer() -> Dictionary:   # js/08 benchState
	var r := clampf(rpm if rpm > 0.0 else E.idle, E.idle, E.limiter)
	var ld := charge / 100.0
	var fu := OutilsBE.t("FUEL", S.fuel)
	var bf := float(montee.bf) if not montee.is_empty() else 1.0
	var tq := E.couple(r, bf) * ld
	var pw := tq * r * PI / 30.0 / 1000.0
	var pr := 1.0 + (E.pression(r) - 1.0) * pow(ld, 0.8) * bf
	var pertes := (E.frottement(r) + E.pumpK * (1.0 - ld)) * 1e5 * E.dispM3 * r / 120.0 / 1000.0
	var lh := (pw + pertes) / E.etaC / (float(fu.lhv) * 1000.0) * 3600.0
	var diesel := OutilsBE.vrai(fu, "diesel")
	var dens := 0.835 if diesel else (0.78 if S.fuel == "e85" else 0.745)
	var rf := r / E.limiter
	var flux := clampf(rf * (0.25 + 0.75 * ld) * 1.6, 0.0, 1.0)
	var pf := clampf(pw * 1.3596 / E.peakP, 0.0, 1.0)
	var q := E.oilQ
	var egt := E.echappement(r, ld)
	var ch := maxf(0.0, (float(E.fails.cool.r) if E.fails.has("cool") else 0.0) - 0.95) * 150.0 * pf
	var fw := (55.0 if en_panne("coolant") else 0.0) + (28.0 if en_panne("headgasket") else 0.0)
	var fc := (180.0 * (0.3 + 0.7 * ld) if en_panne("misfire") else 0.0) + (70.0 if en_panne("lambda") else 0.0)
	var fe := 130.0 * (0.3 + 0.7 * ld) if en_panne("cat") else 0.0
	var t := {}
	if marche:
		t = {"egt": egt + fe, "man": fe + 60.0 + (egt - 60.0) * 0.8 * (0.5 + 0.5 * flux), "turbo": 50.0 + (egt - 50.0) * 0.85 * (0.5 + 0.5 * flux),
			"cat": (45.0 if S.pops and E.ecuOn else 0.0) + fc + fe + (egt * 0.6 if S.cat == "none" else 250.0 + (egt - 250.0) * 0.75 + (30.0 if E.dz else 90.0) * ld), "pipe": 40.0 + (egt - 40.0) * 0.55 * (0.5 + 0.5 * flux),
			"head": 88.0 + 35.0 * pf + fw + ch, "cover": 80.0 + 15.0 * pf + fw * 0.5, "block": 86.0 + 20.0 * pf + fw * 0.7 + ch * 0.6,
			"oil": 88.0 + 45.0 * pf * rf + 10.0 * rf + ((1.0 - q) * 45.0 if q < 1.0 else 0.0) + ((q - 1.1) * 30.0 if q > 1.1 else 0.0) + (float(E.oil.h) - 11.0) * 0.8, "water": 86.0 + 12.0 * pf + fw + ch,
			"intake": 35.0 + (pr - 1.0) * (70.0 if S.intercooler == "none" else 22.0) if E.boosted else 32.0, "charge": 25.0 + (pr - 1.0) * 95.0, "ic": 28.0 + (pr - 1.0) * 40.0, "amb": 42.0, "pist": 180.0 + 130.0 * pf}
	else:
		for k: String in TAU_T:
			t[k] = 20.0
	return {"rpm": r, "ld": ld, "tq": tq, "pw": pw, "pr": pr, "lh": lh, "bsfc": lh * dens * 1000.0 / pw if pw > 2.0 else null, "T": t, "pOil": E.pression_huile(r, float(T.oil) if not T.is_empty() else 95.0) if marche else 0.0,
		"pReq": maxf(0.8, 0.7 * r / 1000.0), "duty": 0.0 if S.fuelSys == "carb" else lh * 1000.0 / 60.0 / E.nInj / E.injFlow}


func _chauffer(dt: float) -> void:
	if T.is_empty():
		T = (etat.T as Dictionary).duplicate()
		return
	for k: String in TAU_T:
		T[k] = float(T[k]) + (float(etat.T[k]) - float(T[k])) * (1.0 - exp(-dt / (float(TAU_T[k]) * (1.0 if marche else 3.0))))


## Ajoute la fatigue d'un instant ; renvoie l'organe qui casse, ou "" (js/14 dmgStep).
static func user(d: Dictionary, contraintes: Dictionary, dt: float, ecu: bool) -> String:
	var seuils: Dictionary = OutilsBE.table("DMG")
	for k: String in contraintes:
		if not seuils.has(k):
			continue
		var r := float(contraintes[k])
		if r > float(seuils[k][0]):
			d[k] = float(d.get(k, 0.0)) + (r - float(seuils[k][0])) * float(seuils[k][1]) * dt * (0.3 if k == "knock" and ecu else 1.0)
			if float(d[k]) >= 1.0:
				return k
	return ""


## Organe le plus fatigué : [nom technique, 0 à 1].
func fatigue() -> Array:
	var k := ""
	var v := 0.0
	for x: String in dmg:
		if float(dmg[x]) > v:
			v = float(dmg[x])
			k = x
	return [k, v]


## Alerte du banc, ou "" (js/08 benchUpdate).
func alerte() -> String:
	if not marche or T.is_empty():
		return ""
	var nb := func(x: float, d := 0) -> String: return OutilsBE.nombre(x, d)
	if E.mism == "lean":
		return "Mélange trop pauvre : le calculateur est cartographié pour %s, pas pour %s. Ratés et à-coups, voyant moteur allumé." % [OutilsBE.t("FUEL", S.ecuFuel).n, OutilsBE.t("FUEL", S.fuel).n]
	if E.duty > 1.0 and float(etat.duty) > 0.97:
		return "Injecteurs ouverts à 100 % : ils ne peuvent pas fournir plus, le moteur plafonne."
	if float(T.water) > 118.0:
		return "Liquide de refroidissement à %s °C : surchauffe, risque de déformation de la culasse. Coupez le moteur." % nb.call(T.water, -1)
	if float(etat.pOil) < float(etat.pReq):
		return "Pression d'huile insuffisante (%s bar nécessaires à ce régime) : le film se rompt, les coussinets s'usent vite." % nb.call(etat.pReq, 1)
	if float(T.oil) > 135.0:
		return "Huile à %s °C : elle s'oxyde et perd sa viscosité." % nb.call(T.oil, -1)
	if float(T.oil) < 60.0:
		return "Huile encore froide et épaisse : la pression bute sur le clapet de décharge, évitez les hauts régimes."
	return "Trop d'huile : le vilebrequin barbote et la fait mousser." if E.oilQ > 1.1 else ""


## Résistance de chaque organe à pleine charge, du plus chargé au moins chargé : [{k, r, rpm, lv}] (js/14 diagHTML).
static func resistance(moteur: MoteurBE, vehicule: VehiculeBE) -> Array:
	var l := []
	for k: String in moteur.fails:
		l.append({"k": k, "r": float(moteur.fails[k].r), "rpm": float(moteur.fails[k].rpm)})
	if vehicule:
		l.append({"k": "gearbox", "r": vehicule.gbxR, "rpm": moteur.peakTrpm})
	OutilsBE.trier(l, func(a: Dictionary, b: Dictionary) -> float: return float(b.r) - float(a.r))
	for x: Dictionary in l:
		x.lv = "ok" if x.r < 0.9 else ("warn" if x.r < 1.0 else ("crit" if x.r < float(OutilsBE.table("DMG")[x.k][0]) else "break"))
	return l
