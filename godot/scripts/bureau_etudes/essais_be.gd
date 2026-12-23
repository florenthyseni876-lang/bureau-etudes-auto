class_name EssaisBE
extends RefCounted
## Essais de la voiture en conception, sans dessin (portage de js/11-roulage, 14 (casse), 17 (fiche) et 26-endurance, vérifié à
## l'identique) : départ arrêté qui peut casser un organe, roulage à vitesse stabilisée, endurance en accéléré, fiche technique.
##
##   var x := EssaisBE.new(conception)     x.depart_arrete(400.0)     x.avancer(delta, 130.0)     x.endurance(300000, "normale", "suivi")

const DISTANCES := [50000, 150000, 300000, 600000, 1000000]
const CONDUITES := {"douce": ["Conduite douce", 1.25, "Autoroute et bas régimes"], "normale": ["Conduite normale", 1.0, "Usage mixte"], "sportive": ["Conduite sportive", 0.6, "Hauts régimes fréquents"], "circuit": ["Circuit", 0.22, "Toujours à fond"]}
const ENTRETIENS := {"suivi": ["Entretien suivi", "Tout est fait à temps"], "neglige": ["Entretien négligé", "Vidanges très en retard, rien de préventif"]}

var S: Dictionary
var E: MoteurBE
var C: VehiculeBE
var usure: Dictionary             ## {dmg, casse, pannes} : partagée entre le banc et la piste (EntrepriseBE.usure)
var dmg: Dictionary:              ## fatigue de chaque organe, 1 = casse
	get: return usure.dmg
	set(v): usure.dmg = v
var casse: Dictionary:            ## {k, rpm, v} : organe cassé
	get: return usure.casse
	set(v): usure.casse = v
var r := {}                       ## roulage en cours : {t, v (m/s), x, g, sh, mode, charge, rpm}


func _init(conception: Dictionary, p_usure := {"dmg": {}, "casse": {}, "pannes": {}}) -> void:
	usure = p_usure
	S = conception
	E = MoteurBE.new(S, usure.pannes)
	C = VehiculeBE.new(S, E)


## Pannes provoquées au banc et qui jouent sur ce moteur : leurs noms.
func pannes() -> Array:
	return BancBE.PANNES.filter(func(k: String) -> bool: return OutilsBE.vrai(usure.pannes, k) and BancBE.panne_possible(k, E)).map(func(k: String) -> String: return BancBE.nom_panne(k, E))


## Contraintes de tous les organes, boîte comprise (js/14 stressCar).
func contraintes(rpm: float, ld: float) -> Dictionary:
	var st := E.contraintes(rpm, ld, 1.0, 108.0)
	st.gearbox = C.gbxR * E.couple(rpm) * ld / E.peakT
	return st


# ═══════════ Départ arrêté (js/17) ═══════════

## Rang, dans `C.trace`, de la fin de l'essai : la ligne d'arrivée, ou la casse. Renvoie {i, k, d} ; k = organe cassé ou "".
func depart_arrete(distance: float) -> Dictionary:
	var fin := C.trace.size() - 1
	for i in C.trace.size():
		if float(C.trace[i].x) >= distance:
			fin = i
			break
	var d := dmg.duplicate()
	for i in range(1, fin + 1):
		var k := BancBE.user(d, contraintes(C.trace[i].rpm, 1.0), 0.05, E.ecuOn)
		if k != "":
			return {"i": i, "k": k, "d": d}
	return {"i": fin, "k": "", "d": d}


func casser(k: String, rpm: float, v: float) -> void:
	casse = {"k": k, "rpm": rpm, "v": v}
	r = {}


## Prix de la remise en état : boîte seule, ou moteur entier.
func prix_reparation() -> float:
	return EssaisBE.prix_casse(str(casse.get("k", "")), E, C)


static func prix_casse(k: String, moteur: MoteurBE, vehicule: VehiculeBE) -> float:
	return OutilsBE.rond(float(vehicule.costs.Transmission) * 0.7 / 50.0) * 50.0 if k == "gearbox" else moteur.rebuild


func reparer() -> void:
	casse = {}
	dmg = {}


# ═══════════ Vitesse stabilisée (js/11) ═══════════

func rouler() -> void:
	r = {"t": 0.0, "v": 0.0, "x": 0.0, "g": 0, "sh": 0.0, "mode": 0, "charge": 0.0, "rpm": E.idle}


func _puissance(rpm: float) -> float:
	return E.couple(rpm) * rpm * PI / 30.0


## Avance le roulage de `dt` secondes vers `visee` km/h ; mode 0 accélère, 1 stabilisé, 2 ralentit.
func avancer(dt: float, visee: float) -> void:
	var vt := minf(visee, C.vmax) / 3.6
	var n := C.gears.size()
	var h := dt / 5.0
	for i in 5:
		var v := float(r.v)
		var g := int(r.g)
		var rpm := C.regime(v, g)
		var a := 0.0
		if v < vt - 0.15:
			var rpm_e := rpm
			var mult := 1.0
			if g == 0 and rpm < C.launch:
				rpm_e = C.launch
				if C.isAuto:
					mult = 1.0 + 0.7 * (1.0 - rpm / C.launch)
			var f := E.couple(clampf(rpm_e, E.idle, C.lim)) * mult * float(C.gears[g]) * float(S.final) * C.etaD / C.r if rpm < C.lim else 0.0
			if float(r.sh) > 0.0:
				f *= C.cut
				r.sh -= h
			f = minf(f, C.Ftr * 0.97)
			a = (f - C.resistance(v)) / (C.mP * 1.08)
			r.charge = 1.0
			r.mode = 0
			if float(r.sh) <= 0.0 and g < n - 1 and C.regime(v, g) >= float(C.shiftRpm[g]):
				r.g = g + 1
				r.sh = C.shift
		elif v > vt + 0.4:
			a = -C.resistance(v) / C.mP - 1.8
			r.charge = 0.0
			r.mode = 2
			if g > 0 and rpm < 1300.0:
				r.g = g - 1
		else:
			a = (vt - v) * 2.0
			r.mode = 1
			var pe := C.resistance(v) * v / C.etaD + 600.0
			var choix := 0
			for gi in range(n - 1, -1, -1):
				var rr := C.regime(v, gi)
				if gi == 0 or (rr >= maxf(1250.0, E.idle + 250.0) and _puissance(rr) * 0.85 >= pe):
					choix = gi
					break
			r.g = choix
			r.charge = clampf(pe / maxf(1.0, _puissance(clampf(C.regime(v, choix), E.idle, C.lim))), 0.0, 1.0)
		r.v = maxf(0.0, v + a * h)
		r.x += float(r.v) * h
		r.t += h
		var rr2 := clampf(C.regime(r.v, r.g), E.idle, C.lim)
		var k := BancBE.user(dmg, contraintes(rr2, r.charge), h, E.ecuOn)
		if k != "":
			casser(k, rr2, float(r.v) * 3.6)
			return
	r.rpm = OutilsBE.rond(clampf(maxf(C.regime(r.v, r.g), C.launch if int(r.g) == 0 and int(r.mode) == 0 else 0.0), E.idle, C.lim))


## Consommation instantanée au roulage stabilisé (l/100 km).
func consommation() -> float:
	return C.carburant(r.v) / float(r.v) / (float(OutilsBE.t("FUEL", S.fuel).lhv) * 1e6) * 1e5


# ═══════════ Endurance (js/26) ═══════════

## Tout le déroulé d'une endurance : {ev: [{km, t: maint|rep|death, n, c}], organes, cible, entretien, reparations, moteurs, premiere, vie}.
func endurance(cible: int, conduite: String, entretien: String, hasard: Callable) -> Dictionary:
	var sty := float(CONDUITES[conduite][1])
	var neg := entretien == "neglige"
	var vie := E.life * sty
	if neg:
		var s2 := S.duplicate(true)
		s2.oilInt = minf(60000.0, (float(S.oilInt) if OutilsBE.vrai(S, "oilInt") else E.oilRec) * 2.5)
		vie *= minf(1.0, MoteurBE.new(s2, usure.pannes).life / E.life) * 0.85
	var rmax := 0.3
	for k: String in E.fails:
		rmax = maxf(rmax, float(E.fails[k].r))
	var alea := func() -> float: return 0.86 + float(hasard.call()) * 0.28
	var organes := []
	for k: String in E.fails:
		organes.append({"k": k, "n": OutilsBE.t("FAILS", k).n, "life": OutilsBE.rond(vie * minf(4.0, pow(rmax / maxf(0.2, float(E.fails[k].r)), 2.2)) * alea.call()), "fatal": k != "turbo", "cost": 0.0})
	organes.append({"k": "gearbox", "n": OutilsBE.t("FAILS", "gearbox").n, "life": OutilsBE.rond(380000.0 * sty / pow(maxf(0.5, C.gbxR), 4.0) * alea.call()), "fatal": false, "cost": float(C.costs.Transmission) * 0.6})
	OutilsBE.trier(organes, func(a: Dictionary, b: Dictionary) -> float: return float(a.life) - float(b.life))
	var ev := []
	var maint := E.maint.filter(func(m: Dictionary) -> bool: return float(m.every) >= 2000.0)
	var courroie := {}
	var turbo := 0.0
	for m: Dictionary in E.maint:
		if courroie.is_empty() and maint.has(m) and str(m.n).to_lower().contains("courroie"):
			courroie = m
		if str(m.n).to_lower().contains("turbo"):
			turbo += float(m.price) * 1.6
	var km0 := 0.0
	var moteurs := 0
	var c_ent := 0.0
	var c_rep := 0.0
	var premiere := -1.0
	var garde := 0
	while km0 < cible and garde < 40:
		garde += 1
		var mort := INF
		var cause := ""
		for o: Dictionary in organes:
			if o.fatal and km0 + float(o.life) < mort:
				mort = km0 + float(o.life)
				cause = "%s : moteur hors service" % o.n
		if neg and not courroie.is_empty() and km0 + float(courroie.every) * 1.45 < mort:
			mort = km0 + OutilsBE.rond(float(courroie.every) * 1.45)
			cause = "Courroie de distribution rompue : soupapes et pistons détruits"
		var fin := minf(mort, cible)
		for m: Dictionary in maint:
			var tous := float(m.every)
			if neg:
				if not str(m.n).contains("Vidange"):
					continue
				tous *= 2.5
			var k := km0 + tous
			while k < fin:
				ev.append({"km": OutilsBE.rond(k), "t": "maint", "n": m.n, "c": float(m.price)})
				c_ent += float(m.price)
				k += tous
		for o: Dictionary in organes:
			if o.fatal:
				continue
			var k := km0 + float(o.life)
			while k < fin:
				var c := float(o.cost) if float(o.cost) > 0.0 else (turbo if turbo > 0.0 else 1500.0)
				ev.append({"km": OutilsBE.rond(k), "t": "rep", "n": "Turbo hors service : remplacé" if o.k == "turbo" else "Boîte ou embrayage hors service : remplacés", "c": c})
				c_rep += c
				k += float(o.life)
		if mort <= cible:
			ev.append({"km": OutilsBE.rond(mort), "t": "death", "n": cause, "c": E.rebuild})
			if premiere < 0.0:
				premiere = OutilsBE.rond(mort)
			c_rep += E.rebuild
			moteurs += 1
			km0 = mort
		else:
			km0 = cible
	OutilsBE.trier(ev, func(a: Dictionary, b: Dictionary) -> float: return float(a.km) - float(b.km))
	return {"ev": ev, "organes": organes, "cible": cible, "entretien": c_ent, "reparations": c_rep, "moteurs": moteurs, "premiere": premiere, "vie": OutilsBE.rond(vie)}


## Verdict d'une endurance : [phrase, explication, a tenu].
func verdict(p: Dictionary) -> Array:
	var nb := OutilsBE.nombre
	if float(p.premiere) < 0.0:
		return ["Le moteur d'origine a tenu les %s km." % nb.call(p.cible, 0), "Il dépasse sa durée de vie annoncée : la marge est réelle." if float(p.cible) >= E.life else "Sa durée de vie annoncée est de %s km : relancez sur une distance plus longue pour trouver sa limite." % nb.call(E.life, 0), true]
	return ["Le premier moteur a cédé à %s km%s." % [nb.call(p.premiere, -2), ", et il a fallu %d remises à neuf en tout" % int(p.moteurs) if int(p.moteurs) > 1 else ""],
		"Durée de vie annoncée : %s km ; avec cette conduite et cet entretien, le calcul donnait environ %s km." % [nb.call(E.life, 0), nb.call(p.vie, -3)], false]


# ═══════════ Fiche technique (js/17) ═══════════

func fiche() -> String:
	var nb := func(x: float, d := 0) -> String: return OutilsBE.nombre(x, d)
	var nom := func(table: String, cle: Variant) -> String: return str(OutilsBE.t(table, cle).n)
	var bas := func(table: String, cle: Variant) -> String:
		var t: String = nom.call(table, cle)
		return t.left(1).to_lower() + t.substr(1)
	var B := OutilsBE.t("BODY", S.body)
	var bar := " %s bar" % nb.call(float(S.boost), 2)
	var asp := ""
	match str(S.aspiration):
		"na":
			asp = "atmosphérique"
		"turbo", "biturbo":
			asp = str(S.aspiration) + bar
		"tri", "quad":
			asp = "%s %s%s" % ["triturbo" if S.aspiration == "tri" else "quadriturbo", bas.call("STAGE", S.turboStage), bar]
		"sc":
			asp = "compresseur" + bar
	var jeu := OutilsBE.t("GEARSETS", S.gearSet) if (OutilsBE.table("GEARSETS") as Dictionary).has(S.gearSet) else {}
	var drv := str((OutilsBE.table("DRV") as Dictionary)[S.drive])
	var s := func(k: String, defaut: String) -> String: return nb.call(C.temps[k], 1) + " s" if C.temps.has(k) else defaut
	return "\n".join([
		"%s · FICHE TECHNIQUE" % (str(S.name) if str(S.name) != "" else "Prototype").to_upper(),
		"Moteur        %s, %s cm³ (%s × %s mm), %s, distribution par %s, %s, %s, %s" % [E.c.full, nb.call(E.disp), nb.call(float(S.bore), 1), nb.call(float(S.stroke), 1), bas.call("VT", S.valvetrain), bas.call("TIMING", S.timing), asp, bas.call("FS", S.fuelSys), nom.call("FUEL", S.fuel)],
		"Puissance     %s ch à %s tr/min · couple %s Nm à %s tr/min" % [nb.call(E.peakP), nb.call(E.peakPrpm), nb.call(E.peakT), nb.call(E.peakTrpm)],
		"Transmission  %s, boîte %s%s%s, moteur %s" % [drv.left(1).to_lower() + drv.substr(1), bas.call("GBX", S.gearbox), "" if C.cvt else " %d rapports" % C.gears.size(), " (%s)" % str(jeu.n).split(" · ")[0] if not jeu.is_empty() else "", bas.call("POS", S.enginePos)],
		"Caisse        %s %s, %s, panneaux %s · %s × %s × %s mm" % [B.n, B.d, bas.call("CHAS", S.chassis), bas.call("PANEL", S.panels), nb.call(B.L), nb.call(B.W), nb.call(float(B.H) + float(S.gc) - float(B.gc0))],
		"Trains        %s / %s · pneus %s · freins %s %s mm / %s %s mm" % [nom.call("SUSP", S.suspF), nom.call("SUSP", S.suspR), C.tireStr, bas.call("BRK", S.brakeF), str(int(S.brakeFd)), bas.call("BRK", S.brakeR), str(int(S.brakeRd))],
		"Masse         %s kg à vide (%s/%s) · %s ch/t · Cx %s · SCx %s m²" % [nb.call(C.mass), nb.call(C.fw * 100.0), nb.call(100.0 - C.fw * 100.0), nb.call(C.pwr), nb.call(C.cd, 2), nb.call(C.CdA, 2)],
		"Performances  0–100 km/h %s · 400 m D.A. %s · V max %s km/h · 100–0 km/h %s m · %s g" % [s.call("t100", "non atteint"), s.call("t400", "—"), nb.call(C.vmax), nb.call(C.brake100, 1), nb.call(C.gLat, 2)],
		"Consommation  %s l/100 km en mixte · CO₂ %s g/km · autonomie %s km" % [nb.call(C.conso.mix, 1), nb.call(C.co2), nb.call(C.autonomie, -1)],
		"Entretien     moteur prévu pour %s km · %s € par an (%s km) · vidange tous les %s km" % [nb.call(E.life), nb.call(OutilsBE.rond(E.mYear / 10.0) * 10.0), nb.call(E.kmY), nb.call(E.oilInt)],
		"Prix estimé   %s €" % nb.call(OutilsBE.rond(C.price / 100.0) * 100.0)])
