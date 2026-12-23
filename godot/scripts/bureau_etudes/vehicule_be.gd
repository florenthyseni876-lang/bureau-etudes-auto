class_name VehiculeBE
extends RefCounted
## Modèle véhicule du bureau d'études (portage de js/04-vehicule.js, computeCar, vérifié à l'identique) : à partir d'une
## conception et de son moteur (MoteurBE), calcule masses, aérodynamique, étagement, départ arrêté simulé pas à pas (0 à 100, 400 m,
## 1 000 m), vitesse maximale, freinage, tenue de route, confort, sécurité, consommation, coûts, notes par usage et contrôles.
##
##   var v := VehiculeBE.new(S, moteur)      v.temps.t100 · v.vmax · v.controles [{lv: "ok" | "warn" | "crit", t, d}]

const G0 := 9.81
const RHO := 1.2

var S: Dictionary
var E: MoteurBE
var temps := {}                  ## t80, t100, t120, t200, t400, v400, t1000, v1000 (ceux qui sont atteints)
var trace: Array = []            ## [{t, v, x, g, rpm}] tous les 5 centièmes
var parts := {}
var mass := 0.0
var mP := 0.0
var fw := 0.5
var h := 0.5
var cd := 0.3
var A := 2.0
var CdA := 0.6
var cl := 0.0
var down200 := 0.0
var od := 600.0
var r := 0.3
var wR := 200.0
var tireStr := ""
var gears: Array = []
var etaD := 0.9
var shiftRpm: Array = []
var launch := 2000.0
var spin := false
var vmax := 0.0
var vg := 0
var vlim := false
var brake100 := 0.0
var capFac := 1.0
var fade := 0.0
var discMax := 0.0
var cvt := false
var gLat := 0.0
var gAero := 0.0
var bal := 0.0
var handling := 0.0
var comfort := 0.0
var safety := 0.0
var pract := 0.0
var off := 0.0
var prest := 0.0
var cargo := 0.0
var conso := {}
var co2 := 0.0
var autonomie := 0.0
var costs := {}
var cost := 0.0
var price := 0.0
var seg := {}
var best: Array = []
var fit := {}
var controles: Array = []
var issues := 0
var pwr := 0.0
var gbxCap := 0.0
var gbxR := 0.0
var gsp := {}
var Ftr := 0.0
var cut := 0.0
var shift := 0.0
var lim := 7000.0
var isAuto := false
var _crr := 0.01
var _gb: Dictionary
var _kit: Dictionary
var _avant := true
var _slip2 := 0.0


func _init(conception: Dictionary, moteur: MoteurBE) -> void:
	S = conception
	E = moteur
	var B := OutilsBE.t("BODY", S.body)
	var ch := OutilsBE.t("CHAS", S.chassis)
	var pn := OutilsBE.t("PANEL", S.panels)
	var ty := OutilsBE.t("TYRE", S.compound)
	_gb = OutilsBE.t("GBX", S.gearbox).duplicate()
	var gset := OutilsBE.t("GEARSETS", S.gearSet) if S.gearSet != "" else {}
	if gset.is_empty():
		gsp = OutilsBE.boite(S)
		_gb.shift = float(_gb.shift) * float(gsp.shift)
		_gb.eta = minf(0.97, float(_gb.eta) * float(gsp.eta))
		for k: String in ["comf", "m", "cost"]:
			_gb[k] = float(_gb[k]) + float(gsp[k])
	_kit = OutilsBE.carrosserie(S)
	_avant = S.enginePos == "FT" or S.enginePos == "FL"
	var sz := float(B.m) / 620.0
	var tw := float(S.tireW)
	var profil := float(S.profile)
	var jante := float(S.rim)
	od = jante * 25.4 + 2.0 * tw * profil / 100.0
	r = minf(od, float(B.tireMax)) / 2000.0
	wR = tw + float(S.stagger)
	tireStr = "%d/%d R%d" % [int(tw), int(profil), int(jante)] + (" · %d/%d R%d" % [int(wR), maxi(20, int(OutilsBE.rond(tw * profil / wR / 5.0) * 5.0)), int(jante)] if float(S.stagger) != 0.0 else "")
	_masses(B, ch, pn, sz)
	# ── aérodynamique ──
	var gc := float(S.gc)
	cd = float(_kit.cd) * float(B.cd) + float({"none": 0.0, "lip": 0.008, "wing": 0.04}[S.wing]) + (0.008 if S.splitter else 0.0) - (0.014 if S.flatFloor else 0.0) + (gc - float(B.gc0)) * 0.00018 + (tw - 205.0) * 0.00011
	A = float(B.A) + (gc - float(B.gc0)) * float(B.W) / 1e6 * 0.6
	CdA = cd * A
	cl = 0.12 - float({"none": 0.0, "lip": 0.07, "wing": 0.28}[S.wing]) - (0.09 if S.splitter else 0.0) - (0.16 + clampf((140.0 - gc) * 0.002, -0.08, 0.08) if S.flatFloor else 0.0)
	# ── pneus ──
	var mu := float(ty.mu) * (1.0 - 0.0001 * (mass / 4.0 - 340.0))
	var mu_f := mu * (1.0 + 0.0007 * (tw - 205.0))
	var mu_r := mu * (1.0 + 0.0007 * (wR - 205.0))
	_crr = float(ty.crr) * (1.0 + 0.0006 * ((tw + wR) / 2.0 - 205.0))
	_etagement(gset)
	# ── motricité ──
	var track := (float(B.W) - 240.0) / 1000.0
	var hl := h / (float(B.WB) / 1000.0)
	var df := float({"open": 0.93, "lsd": 1.0, "active": 1.02}[S.diff]) * (1.0 if S.tc else 0.96) * 1.02 * (1.03 if S.launchCtl and E.ecuOn else 1.0)
	var w := mP * G0
	Ftr = mu_f * df * w * fw / (1.0 + mu_f * df * hl) if S.drive == "fwd" else (mu_r * df * w * (1.0 - fw) / (1.0 - mu_r * df * hl) if S.drive == "rwd" else (mu_f + mu_r) / 2.0 * df * w * 0.98)
	isAuto = S.gearbox == "auto" or cvt
	launch = minf(2400.0, maxf(1600.0, E.peakTrpm)) if isAuto else OutilsBE.borne(E.peakTrpm, 1800.0, lim * 0.8)
	_depart_arrete()
	_vitesse_maxi()
	_freinage(mu_f, mu_r, hl)
	_tenue_de_route(B, ch, mu_f, mu_r, track)
	_usages(B, ch, ty)
	_consommation(B)
	_couts(B, ch, pn, ty, sz)
	_notes(B)
	_controler(B, gset)


func _masses(B: Dictionary, ch: Dictionary, pn: Dictionary, sz: float) -> void:
	var jante := float(S.rim)
	var m_jante := func(w: float) -> float: return (0.7 * jante - 2.0) * float({"steel": 1.15, "alloy": 1.0, "forged": 0.74}[S.rimType]) * (0.7 + 0.3 * w / 205.0)
	var m_pneu := func(w: float) -> float: return 0.03 * w + 0.2 * jante
	var m_frein := func(type: String, d: float) -> float:
		return 2.0 * (7.0 + pow(d / 250.0, 2.0) * 4.0) if type == "drum" else 2.0 * (pow(d / 300.0, 2.0) * 7.0 * float(OutilsBE.t("BRK", type).m) + 4.5)
	var tw := float(S.tireW)
	parts = {
		"caisse": float(_kit.m) + float(B.m) * (0.72 * float(ch.mf) + 0.28 * float(pn.mf)) + float({"none": 0.0, "lip": 2.0, "wing": 9.0}[S.wing]) + (4.0 if S.splitter else 0.0) + (11.0 if S.flatFloor else 0.0),
		"moteur": E.mass,
		"transmission": 36.0 + 0.085 * E.peakT + 4.0 * (float(S.gears) - 5.0) + float(_gb.m) + float({"fwd": 18.0, "rwd": 46.0 if _avant else 20.0, "awd": 84.0}[S.drive]) + float({"open": 0.0, "lsd": 6.0, "active": 14.0}[S.diff]),
		"trains": (float(OutilsBE.t("SUSP", S.suspF).m) + float(OutilsBE.t("SUSP", S.suspR).m)) * sz + 2.0 * (float(m_jante.call(tw)) + float(m_pneu.call(tw))) + 2.0 * (float(m_jante.call(wR)) + float(m_pneu.call(wR)))
			+ float(m_frein.call(str(S.brakeF), float(S.brakeFd))) + float(m_frein.call(str(S.brakeR), float(S.brakeRd))),
		"habitacle": float(OutilsBE.t("TRIM", S.trim).m) * (0.5 + 0.1 * float(S.seats)) + float(OutilsBE.t("MEDIA", S.media).m),
		"securite": float(OutilsBE.t("PASS", S.passive).m) + (6.0 if S.abs else 0.0) + (1.0 if S.tc else 0.0) + (3.0 if S.esp else 0.0) + float(OutilsBE.t("STEER", S.steering).m),
		"divers": float(B.tank) * 0.75 + 18.0 + 55.0 * sz + (8.0 if S.muffler == "comf" else (5.0 if S.muffler == "valve" else 0.0))}
	mass = 0.0
	for k: String in parts:
		mass += float(parts[k])
	mP = mass + 75.0
	fw = float(OutilsBE.t("POS", S.enginePos).fw) + (E.mass - 140.0) * 0.025 * (1.0 if _avant else -1.0) + (-2.0 if S.drive == "rwd" and _avant else 0.0) + ((-1.5 if _avant else 2.0) if S.drive == "awd" else 0.0)
	fw = clampf(fw, 34.0, 68.0) / 100.0
	h = (0.37 * float(B.H) + (float(S.gc) - float(B.gc0)) * 0.8 + (E.hgt - 640.0) * 0.03) / 1000.0


func _etagement(gset: Dictionary) -> void:
	cvt = S.gearbox == "cvt"
	var g1 := float(S.first)
	var k := float(S.top) / g1
	if cvt:
		for i in 24:
			gears.append(g1 * pow(k, i / 23.0))
	elif gset.get("r") is Array:   # les boîtes à variation continue n'ont pas de rapports
		gears = (gset.r as Array).duplicate()
	else:
		for i in int(S.gears):
			gears.append(g1 * pow(k, pow(i / (float(S.gears) - 1.0), 0.88)))
	etaD = float(_gb.eta) * (0.955 if S.drive == "awd" else 1.0) * (0.985 if S.drive == "rwd" and _avant else 1.0)
	lim = E.limiter
	cut = float(_gb.cut)
	shift = float(_gb.shift)
	var n := gears.size()
	for g in n:
		if g == n - 1:
			shiftRpm.append(lim)
			continue
		if cvt:
			shiftRpm.append(minf(lim - 30.0, E.peakPrpm + 120.0))
			continue
		var q := float(gears[g + 1]) / float(gears[g])
		var rpm := maxf(E.peakTrpm, 2000.0)
		var choix := lim - 30.0
		while rpm < lim:
			if rpm * q > E.idle and E.couple(rpm) < E.couple(rpm * q) * q:
				choix = rpm
				break
			rpm += 50.0
		shiftRpm.append(choix)


## Régime moteur (tr/min) à la vitesse v (m/s) sur le rapport g.
func regime(v: float, g: int) -> float:
	return v / r * float(gears[g]) * float(S.final) * 30.0 / PI


## Vitesse (km/h) au régime donné sur le rapport g.
func vitesse(rpm: float, g: int) -> float:
	return rpm * PI / 30.0 * r / (float(gears[g]) * float(S.final)) * 3.6


## Résistance à l'avancement (N) : air et roulement.
func resistance(v: float) -> float:
	return 0.5 * RHO * CdA * v * v + _crr * (1.0 + v * v / 8000.0) * mP * G0


## Appui aérodynamique (N).
func appui(v: float) -> float:
	return -cl * 0.5 * RHO * A * v * v


func _depart_arrete() -> void:
	const DT := 0.01
	var t := 0.0
	var v := 0.0
	var x := 0.0
	var g := 0
	var sh := 0.0
	var glisse := 0.0
	var suivant := 0.0
	var n := gears.size()
	var final := float(S.final)
	while t < 60.0 and x < 1010.0:
		var ratio := float(gears[g]) * final
		var rpm := regime(v, g)
		var rpm_e := rpm
		var mult := 1.0
		var f := 0.0
		if g == 0 and rpm < launch:
			rpm_e = launch
			if isAuto:
				mult = 1.0 + 0.7 * (1.0 - rpm / launch)
		rpm_e = OutilsBE.borne(rpm_e, E.idle, lim)
		if rpm < lim:
			f = E.couple(rpm_e) * mult * ratio * etaD / r
		if sh > 0.0:
			f *= cut
			sh -= DT
		var patine := false
		if f > Ftr:
			if f > Ftr * 1.25:
				glisse += DT
				if g > 0:
					_slip2 += DT
			f = Ftr * 0.97
			patine = true
		var a := (f - resistance(v)) / (mP * (1.03 if patine else 1.04 + 0.0011 * ratio * ratio))
		var v2 := maxf(0.0, v + a * DT)
		for m: Array in [[80.0, "t80"], [100.0, "t100"], [120.0, "t120"], [200.0, "t200"]]:
			var vv: float = m[0] / 3.6
			if not temps.has(m[1]) and v < vv and v2 >= vv:
				temps[m[1]] = t + DT * (vv - v) / (v2 - v)
		x += (v + v2) / 2.0 * DT
		v = v2
		t += DT
		if not temps.has("t400") and x >= 400.0:
			temps.t400 = t
			temps.v400 = v * 3.6
		if not temps.has("t1000") and x >= 1000.0:
			temps.t1000 = t
			temps.v1000 = v * 3.6
		if sh <= 0.0 and g < n - 1 and regime(v, g) >= float(shiftRpm[g]):
			g += 1
			sh = shift
		if t >= suivant - 1e-9:
			trace.append({"t": t, "v": v * 3.6, "x": x, "g": g, "rpm": OutilsBE.rond(OutilsBE.borne(maxf(regime(v, g), minf(launch, rpm_e) if g == 0 else 0.0), E.idle, lim))})
			suivant += 0.05
	spin = not S.tc and (_slip2 > 0.25 or glisse > 2.2)


func _vitesse_maxi() -> void:
	for gi in gears.size():
		var kmh := 20.0
		while kmh <= 470.0:
			var vv := kmh / 3.6
			var rpm := regime(vv, gi)
			if rpm > lim:
				break
			if rpm >= E.idle and kmh > vmax and E.couple(rpm) * float(gears[gi]) * float(S.final) * etaD / r >= resistance(vv):
				vmax = kmh
				vg = gi
				vlim = rpm > lim - 90.0
			kmh += 0.5


func _freinage(mu_f: float, mu_r: float, hl: float) -> void:
	var bf := OutilsBE.t("BRK", S.brakeF)
	var br := OutilsBE.t("BRK", S.brakeR)
	var mu_b := (mu_f + mu_r) / 2.0 * 1.09
	var besoin := mP * G0 * mu_b
	var fs := clampf(fw + mu_b * hl, 0.5, 0.92)
	capFac = minf(1.0, minf(2.0 * float(bf.k) * (float(S.brakeFd) / 1000.0) * 24000.0 / (besoin * fs), 2.0 * float(br.k) * (float(S.brakeRd) / 1000.0) * 24000.0 / (besoin * (1.0 - fs))))
	var dec := mu_b * G0 * capFac * (1.0 if S.abs else 0.87)
	brake100 = 27.78 * 27.78 / (2.0 * dec)
	var therm := 2.0 * float(bf.th) * pow(float(S.brakeFd) / 300.0, 2.0) * 100.0 + 2.0 * float(br.th) * pow(float(S.brakeRd) / 300.0, 2.0) * 100.0
	fade = clampf(100.0 * therm / (mP * 0.38 * (0.3 + pow(vmax / 220.0, 2.0))), 0.0, 100.0)
	discMax = float(S.rim) * 25.4 - 75.0


func _tenue_de_route(B: Dictionary, ch: Dictionary, mu_f: float, mu_r: float, track: float) -> void:
	var st := float(S.stiff) / 100.0
	var roulis := (float(S.arbF) - float(S.arbR)) / 100.0
	var commun := (1.0 - 0.07 * pow(1.0 - st, 2.0) - 0.02 * pow(st, 3.0)) * (1.0 - (h / track - 0.34) * 0.22) * (0.965 + 0.035 * float(ch.rig) / 100.0) * (1.0 + (50.0 - float(S.profile)) * 0.0007)
	var gf := mu_f * float(OutilsBE.t("SUSP", S.suspF).grip) * (1.0 - 0.05 * roulis) * commun
	var gr := mu_r * float(OutilsBE.t("SUSP", S.suspR).grip) * (1.0 + 0.05 * roulis) * commun
	gLat = minf(gf, gr)
	gAero = gLat * (1.0 + appui(41.7) / (mP * G0))
	down200 = appui(55.56) / G0
	pwr = E.peakP / (mass / 1000.0)
	bal = clampf((gr - gf) / ((gr + gf) / 2.0) * 130.0 + (fw - 0.5) * 50.0 + (4.0 if S.drive == "fwd" else (-4.0 * minf(1.0, pwr / 200.0) if S.drive == "rwd" else 1.0)) + (-4.0 if S.enginePos == "RR" else 0.0), -30.0, 30.0)
	var agilite := clampf(100.0 - (mass - 900.0) / 14.0 - (float(B.WB) - 2400.0) / 25.0 + st * 10.0 + (-4.0 if S.steering == "mech" else 0.0), 0.0, 100.0)
	handling = clampf((100.0 - absf(bal - 1.0) * 2.6) * 0.45 + clampf((gLat - 0.75) / 0.6 * 100.0, 0.0, 100.0) * 0.35 + agilite * 0.2, 0.0, 100.0)


func _usages(B: Dictionary, ch: Dictionary, ty: Dictionary) -> void:
	var sf := OutilsBE.t("SUSP", S.suspF)
	var sr := OutilsBE.t("SUSP", S.suspR)
	var trim := OutilsBE.t("TRIM", S.trim)
	var st := float(S.stiff) / 100.0
	var gc := float(S.gc)
	var roadster: bool = B.kind == "roadster"
	comfort = clampf(68.0 + (float(sf.comf) + float(sr.comf) - 150.0) * 0.28 - (st - 0.35) * 30.0 + clampf((float(S.profile) - 50.0) * 0.45, -12.0, 9.0) + float(trim.comf) + float(ch.comf) + float(ty.comf) + (float(B.WB) - 2600.0) * 0.012
		- maxf(0.0, E.noise - 55.0) * 0.28 + (E.smooth - 70.0) * 0.12 + (float(_gb.comf) - 60.0) * 0.08 + (-5.0 if S.steering == "mech" else 0.0) + (-5.0 if roadster else 0.0) + (2.0 if S.media != "none" else 0.0) + float(_kit.comf) - maxf(0.0, 130.0 - gc) * 0.08, 0.0, 100.0)
	safety = clampf(float(ch.saf) + float(OutilsBE.t("PASS", S.passive).s) + (5.0 if S.abs else 0.0) + (7.0 if S.esp else 0.0) + (2.0 if S.tc else 0.0) + clampf((mass - 1200.0) * 0.006, -4.0, 6.0) + clampf((40.0 - brake100) * 0.5, -5.0, 4.0) + (-4.0 if roadster else 0.0) + float(_kit.saf), 0.0, 100.0)
	cargo = float(B.cargo) * (0.6 if S.enginePos == "MR" else (0.75 if S.enginePos == "RR" else 1.0)) * (0.55 if float(S.seats) == 7.0 else 1.0) * (0.93 if S.drive == "awd" else 1.0)
	pract = clampf(float(S.seats) * 9.0 + cargo * 0.07 + (12.0 if (B.pill as Array).size() >= 2 else 0.0) + clampf((gc - 120.0) * 0.05, 0.0, 6.0), 0.0, 100.0)
	off = clampf(clampf((gc - 130.0) * 0.28, 0.0, 42.0) + (22.0 if S.drive == "awd" else (4.0 if S.drive == "rwd" else 2.0)) + (5.0 if S.diff != "open" else 0.0) + float(ty.off) * 0.14 + (float(sf.off) + float(sr.off)) * 0.07 + (6.0 if S.chassis == "ladder" else 0.0) + clampf((E.couple(2000.0) / mass - 0.12) * 60.0, 0.0, 8.0), 0.0, 100.0)
	prest = clampf(float(trim.pres) * 0.42 + float(OutilsBE.t("MEDIA", S.media).p) * 0.5 + E.smooth * 0.14 + clampf(E.peakP / 6.0, 0.0, 22.0) + (8.0 if E.n >= 8.0 else (4.0 if E.n >= 6.0 else 0.0)) + (6.0 if S.chassis == "carbon" else (3.0 if S.chassis == "alu" else 0.0)) + (4.0 if S.panels == "carbon" else 0.0) + float(_kit.pr), 0.0, 100.0)


func puissance(rpm: float) -> float:
	return E.couple(rpm) * rpm * PI / 30.0


## Puissance de carburant (W) pour rouler à vitesse stable, sur le rapport le plus long qui tire encore.
func carburant(vv: float) -> float:
	var pe := resistance(vv) * vv / etaD + 600.0
	var rpm := E.idle
	for gi in range(gears.size() - 1, -1, -1):
		var rr := regime(vv, gi)
		if gi == 0 or (rr >= maxf(1250.0, E.idle + 250.0) and puissance(rr) * 0.85 >= pe):
			rpm = maxf(rr, E.idle)
			break
	rpm = minf(rpm, lim)
	var charge := clampf(pe / maxf(1.0, puissance(rpm)), 0.0, 1.0)
	return (pe + (E.frottement(rpm) + E.pumpK * (1.0 - charge)) * 1e5 * E.dispM3 * rpm / 120.0) / E.etaC


func _consommation(B: Dictionary) -> void:
	var fu := OutilsBE.t("FUEL", S.fuel)
	var l100 := func(j_km: float) -> float: return j_km / (float(fu.lhv) * 1e6) * 100.0
	var urb: float = l100.call(carburant(8.33) / 8.33 * 1000.0 + 2.5 * 0.5 * mP * 13.9 * 13.9 / (etaD * E.etaC * 0.7) + (8.0 if S.startStop and E.ecuOn else 35.0) * (E.frottement(E.idle) + E.pumpK) * 1e5 * E.dispM3 * E.idle / 120.0 / E.etaC)
	var route: float = l100.call(carburant(25.0) / 25.0 * 1000.0)
	var auto: float = l100.call(carburant(36.11) / 36.11 * 1000.0)
	conso = {"urb": urb, "road": route, "hwy": auto, "mix": 0.35 * urb + 0.4 * route + 0.25 * auto}
	co2 = float(conso.mix) * float(fu.co2)
	autonomie = float(B.tank) / float(conso.mix) * 100.0


func _couts(B: Dictionary, ch: Dictionary, pn: Dictionary, ty: Dictionary, sz: float) -> void:
	var jante := float(S.rim)
	var roue := func(w: float) -> float: return float({"steel": 40.0 + 4.0 * jante, "alloy": 90.0 + 9.0 * jante, "forged": 3.0 * (90.0 + 9.0 * jante)}[S.rimType]) + float(ty.cost) * (w / 205.0) * (jante / 16.0)
	costs = {
		"Caisse et structure": float(_kit.cost) + float(B.m) * 5.0 + (float(ch.cost) + float(pn.cost)) * sz + float({"none": 0.0, "lip": 120.0, "wing": 900.0}[S.wing]) + (350.0 if S.splitter else 0.0) + (1400.0 if S.flatFloor else 0.0),
		"Moteur": E.cost,
		"Transmission": float(_gb.cost) + 120.0 * (float(S.gears) - 5.0) + 1.8 * E.peakT + float({"fwd": 300.0, "rwd": 650.0, "awd": 1900.0}[S.drive]) + float({"open": 0.0, "lsd": 700.0, "active": 2200.0}[S.diff]),
		"Trains roulants": float(OutilsBE.t("SUSP", S.suspF).cost) + float(OutilsBE.t("SUSP", S.suspR).cost) + 2.0 * float(roue.call(float(S.tireW))) + 2.0 * float(roue.call(wR)) + float(OutilsBE.t("BRK", S.brakeF).cost) * float(S.brakeFd) / 300.0 + float(OutilsBE.t("BRK", S.brakeR).cost) * float(S.brakeRd) / 300.0,
		"Habitacle": float(OutilsBE.t("TRIM", S.trim).cost) * (0.6 + 0.1 * float(S.seats)) + float(OutilsBE.t("MEDIA", S.media).cost),
		"Sécurité et aides": float(OutilsBE.t("PASS", S.passive).cost) + (350.0 if S.abs else 0.0) + (150.0 if S.tc else 0.0) + (300.0 if S.esp else 0.0) + float(OutilsBE.t("STEER", S.steering).cost),
		"Assemblage": 1300.0 + 0.5 * mass}
	cost = 0.0
	for k: String in costs:
		cost += float(costs[k])
	price = cost * 1.25


static func _note(v: float, bas: float, haut: float) -> float:
	return clampf((v - bas) / (haut - bas) * 100.0, 0.0, 100.0)


func _notes(B: Dictionary) -> void:
	var acc := _note(16.0 - float(temps.t100), 0.0, 13.0) if float(temps.get("t100", 0.0)) != 0.0 else 0.0
	var frein := _note(48.0 - brake100, 0.0, 18.0)
	var eco := _note(14.0 - float(conso.mix), 0.0, 10.0)
	var prix := _note(60000.0 - price, 0.0, 48000.0)
	seg = {
		"Citadine": 0.28 * eco + 0.24 * prix + 0.14 * _note(4700.0 - float(B.L), 0.0, 1100.0) + 0.12 * comfort + 0.12 * E.rel + 0.10 * safety,
		"Familiale": 0.22 * pract + 0.18 * comfort + 0.18 * safety + 0.14 * eco + 0.14 * E.rel + 0.14 * prix,
		"Sportive": 0.26 * acc + 0.24 * handling + 0.14 * frein + 0.14 * E.sound + 0.12 * _note(vmax, 130.0, 330.0) + 0.10 * _note(140000.0 - price, 0.0, 110000.0),
		"Grand tourisme": 0.24 * comfort + 0.20 * prest + 0.16 * E.smooth + 0.14 * acc + 0.12 * safety + 0.14 * (100.0 - E.noise),
		"Tout-terrain": 0.6 * off + 0.15 * E.rel + 0.15 * pract + 0.10 * clampf(E.couple(2000.0) / 3.0, 0.0, 100.0),
		"Circuit": 0.26 * _note(pwr, 60.0, 520.0) + 0.26 * _note(gAero, 0.8, 1.6) + 0.10 * frein + 0.08 * fade + 0.12 * clampf(100.0 - absf(bal) * 3.0, 0.0, 100.0) + 0.10 * float(_gb.sport) + 0.08 * _note(1900.0 - mass, 0.0, 1100.0)}
	for k: String in seg:
		if best.is_empty() or float(seg[k]) > float(best[1]):
			best = [k, seg[k]]


# ═══════════ Contrôles (js/04 : K) ═══════════

func _dire(lv: String, titre: String, texte: String) -> void:
	controles.append({"lv": lv, "t": titre, "d": texte})


## Gravité d'une contrainte (js/14 lvOf) : « ok », « warn », « crit » (usure rapide) ou « break » (casse).
static func gravite(k: String, x: float) -> String:
	return "ok" if x < 0.9 else ("warn" if x < 1.0 else ("crit" if x < float((OutilsBE.table("DMG") as Dictionary)[k][0]) else "break"))


static func _minuscule(s: String) -> String:
	return s.left(1).to_lower() + s.substr(1)


func _controler(B: Dictionary, gset: Dictionary) -> void:
	var nf := OutilsBE.nombre
	var bay := float(B.bay[S.enginePos])
	var max_w := 720.0 if S.enginePos == "FT" else float(B.bw)
	fit = {"len": E.len_, "max": bay, "wid": E.wid, "maxW": max_w, "ok": E.len_ <= bay and E.wid <= max_w}
	_dire("ok" if fit.ok else "crit", "Implantation du moteur", "Le %s (%s × %s mm) tient dans le compartiment (%s × %s mm)." % [E.c.lab, nf.call(E.len_), nf.call(E.wid), nf.call(bay), nf.call(max_w)] if fit.ok
		else "Le %s mesure %s × %s mm pour un compartiment de %s × %s mm. Réduisez l'alésage, le nombre de cylindres, ou changez d'implantation." % [E.c.lab, nf.call(E.len_), nf.call(E.wid), nf.call(bay), nf.call(max_w)])
	if E.dz:
		var bon := float(S.cr) >= 14.5
		_dire("ok" if bon else "crit", "Auto-allumage", "Taux de %s : le gazole s'enflamme par la seule compression." % nf.call(float(S.cr), 1) if bon else "Taux de %s trop faible pour enflammer le gazole. Visez 15 à 20." % nf.call(float(S.cr), 1))
	else:
		_dire("ok" if E.knock <= 0.0 else ("warn" if E.knock < 1.0 else "crit"), "Cliquetis", "Taux effectif %s pour une limite de %s avec ce carburant." % [nf.call(E.effCR, 1), nf.call(E.limit, 1)] if E.knock <= 0.0
			else "Taux effectif %s au-dessus de la limite %s. Baissez la compression ou la pression, ou passez à un carburant plus détonant-résistant." % [nf.call(E.effCR, 1), nf.call(E.limit, 1)])
	var o1 := E.spLim / E.spMax
	_dire("ok" if o1 < 0.92 else ("warn" if o1 < 1.04 else "crit"), "Vitesse des segments d'arête" if E.rot > 0.0 else "Vitesse de piston", "%s m/s au rupteur pour un équipage mobile donné à %d m/s." % [nf.call(E.spLim, 1), int(E.spMax)]
		+ (" Raccourcissez la course, baissez le rupteur ou montez un équipage plus résistant." if o1 >= 0.92 else ""))
	var o2 := E.specT / E.tMax
	_dire("ok" if o2 < 0.9 else ("warn" if o2 < 1.05 else "crit"), "Tenue au couple", "%s Nm/l pour une limite de %s Nm/l." % [nf.call(E.specT), nf.call(E.tMax)] + (" L'équipage mobile est trop sollicité." if o2 >= 0.9 else ""))
	_controler_huile(nf)
	if E.limiter > E.floatRpm:
		_dire("crit" if E.limiter > E.floatRpm + 400.0 else "warn", "Affolement des soupapes", "La distribution décroche vers %s tr/min, avant le rupteur réglé à %s tr/min." % [nf.call(OutilsBE.rond(E.floatRpm / 50.0) * 50.0), nf.call(E.limiter)])
	_dire(("ok" if fade >= 45.0 else "warn") if capFac >= 1.0 else "crit", "Freinage", "Capacité suffisante, endurance %s/100." % nf.call(fade) + (" Les freins chaufferont vite en usage soutenu." if fade < 45.0 else "") if capFac >= 1.0
		else "Les freins ne peuvent exploiter que %s %% de l'adhérence des pneus. Augmentez le diamètre ou changez de technologie." % nf.call(capFac * 100.0))
	if float(S.brakeFd) > discMax or float(S.brakeRd) > discMax:
		_dire("crit", "Disques et jantes", "Une jante de %d\" accepte %s mm au plus." % [int(S.rim), nf.call(discMax)])
	if od > float(B.tireMax):
		_dire("crit", "Passages de roue", "La roue fait %s mm de diamètre pour %s mm admis par cette caisse." % [nf.call(od), nf.call(float(B.tireMax))])
	elif od < float(B.tireMax) - 150.0:
		_dire("warn", "Passages de roue", "La roue de %s mm paraît petite pour cette caisse (jusqu'à %s mm)." % [nf.call(od), nf.call(float(B.tireMax))])
	if spin:
		_dire("warn", "Motricité", "Les roues patinent encore en deuxième : le couple dépasse nettement ce que les pneus transmettent. Pneus plus larges ou plus tendres, transmission intégrale, antipatinage ou couple plus progressif." if _slip2 > 0.25
			else "Démarrage difficile : les roues patinent longtemps en première. Un antipatinage, des pneus plus adhérents ou une première plus longue aideraient.")
	_controler_organes(nf, gset)
	if S.sump == "wet" and gLat > 1.1:
		_dire("warn", "Déjaugeage de l'huile", "À %s g en virage, l'huile d'un carter humide se plaque d'un côté et la pompe aspire de l'air. Un carter sec règle le problème." % nf.call(gLat, 2))
	if E.ecuOn and S.ecuVmax and vmax > 250.0:
		vmax = 250.0
		_dire("ok", "Bridage électronique", "Le calculateur coupe à 250 km/h : la voiture irait plus vite sans ce bridage.")
	_controler_alimentation(nf)
	var n := gears.size()
	if not cvt:
		if vlim and vg == n - 1:
			_dire("warn", "Étagement", "La vitesse maxi est atteinte au rupteur en %de. Un dernier rapport ou un pont plus long libérerait de la vitesse." % n)
		elif vg < n - 1:
			_dire("ok", "Étagement", "La vitesse maxi est atteinte en %de ; la %de sert de rapport de croisière." % [vg + 1, n])
	if not E.emis:
		_dire("warn", "Homologation", "Sans catalyseur ni injection, le véhicule ne passe pas les normes antipollution : usage piste uniquement.")
	if S.muffler == "free":
		_dire("warn", "Niveau sonore", "Échappement libre : au-delà des limites de bruit sur route ouverte.")
	if autonomie < 400.0:
		_dire("warn", "Autonomie", "%s km avec un réservoir de %d l." % [nf.call(autonomie), int(B.tank)])
	if float(S.gc) < 95.0:
		_dire("warn", "Garde au sol", "%d mm : frottements probables sur ralentisseurs." % int(S.gc))
	issues = controles.filter(func(x: Dictionary) -> bool: return x.lv != "ok").size()


func _controler_huile(nf: Callable) -> void:
	var q := E.oilQ
	var lit: String = nf.call(E.oilCap * q, 1)
	var cap: String = nf.call(E.oilCap, 1)
	var visc := float(E.oil.h)
	var lv := "ok"
	var d := "%s l de %s pour %s l prévus : le film d'huile tient à pleine charge." % [lit, E.oil.n, cap]
	if q < 0.6:
		lv = "crit"
		d = "%s l pour %s l prévus : la pompe aspire de l'air à haut régime, les coussinets ne sont plus lubrifiés." % [lit, cap]
	elif q > 1.3:
		lv = "crit"
		d = "%s l pour %s l prévus : le vilebrequin barbote dans l'huile et la fait mousser. Pression instable, fuites aux joints, catalyseur encrassé." % [lit, cap]
	elif q < 0.85:
		lv = "warn"
		d = "%s l pour %s l prévus : niveau bas, l'huile chauffe davantage et la marge avant déjaugeage est faible." % [lit, cap]
	elif q > 1.1:
		lv = "warn"
		d = "%s l pour %s l prévus : trop-plein, le vilebrequin effleure l'huile. Frottements et moussage." % [lit, cap]
	elif visc < E.oilReq - 0.5:
		lv = "crit" if visc < E.oilReq - 3.0 else "warn"
		d = "La %s est trop fluide à chaud pour ce moteur (%s ch/l) : le film se rompt à pleine charge. Choisissez un grade à chaud plus élevé." % [E.oil.n, nf.call(E.peakP / E.L)]
	elif visc > E.oilReq + 8.0:
		lv = "warn"
		d = "La %s est plus épaisse que nécessaire : frottements et consommation en hausse, pression très élevée à froid." % E.oil.n
	_dire(lv, "Lubrification", d)


func _controler_organes(nf: Callable, gset: Dictionary) -> void:
	gbxCap = float(gset.cap) if not gset.is_empty() else float(gsp.cap)
	gbxR = E.peakT / gbxCap
	var pire := ""
	var x := 0.0
	for k: String in E.fails:
		if float(E.fails[k].r) > x:
			x = float(E.fails[k].r)
			pire = k
	if pire != "":
		var lv := gravite(pire, x)
		var f := OutilsBE.t("FAILS", pire)
		_dire("crit" if lv == "break" else ("warn" if lv == "crit" else "ok"), "Résistance du moteur", "Organe le plus sollicité : %s (%s %% de sa limite)." % [_minuscule(str(f.n)), nf.call(x * 100.0)] if lv == "ok" or lv == "warn"
			else "%s à %s %% de sa limite : %s %s" % [f.n, nf.call(x * 100.0), "le moteur cassera lors d'un essai à fond." if lv == "break" else "usure très rapide.", f.fix])
	var detail := ""
	if not gsp.is_empty():
		detail = " (pignons %s Nm%s)" % [nf.call(float(gsp.gearCap)), ", embrayage %s Nm" % nf.call(float(gsp.clutchCap)) if is_finite(float(gsp.clutchCap)) else ""]
	_dire("ok" if gbxR < 0.9 else ("warn" if gbxR < 1.0 else "crit"), "Boîte et embrayage", "%s Nm pour une boîte prévue pour %s Nm%s%s%s" % [nf.call(E.peakT), nf.call(gbxCap), detail,
		" : elle cassera pendant un essai à fond." if gbxR >= 1.25 else (" : l'embrayage patine et s'use vite." if gbxR >= 1.0 else "."),
		(" Le point faible est l'embrayage : passez à un embrayage plus solide." if gsp.lim == "clutch" else " Le point faible, ce sont les pignons : élargissez la denture ou choisissez un acier plus résistant.") if gbxR >= 0.9 and not gsp.is_empty() else ""])


func _controler_alimentation(nf: Callable) -> void:
	var carb := str(OutilsBE.t("FUEL", S.fuel).n)
	var carto := str(OutilsBE.t("FUEL", S.ecuFuel).n)
	var besoin: Dictionary = OutilsBE.table("FNEED")
	if E.mism == "lean":
		_dire("crit", "Calculateur", "La cartographie est prévue pour %s mais le réservoir contient %s, qui demande %s %% de carburant en plus. Les corrections automatiques sont à bout : mélange trop pauvre, ratés, perte de puissance. Recalibrez le calculateur ou montez un capteur d'éthanol." % [
			carto, carb, nf.call((float(besoin[S.fuel]) / float(besoin[S.ecuFuel]) - 1.0) * 100.0)])
	elif E.mism == "rich":
		_dire("warn", "Calculateur", "La cartographie est prévue pour %s : avec %s le mélange est trop riche, le moteur consomme et s'encrasse." % [carto, carb])
	if S.fuelSys != "carb":
		var dizaine := func(x: float) -> String: return nf.call(OutilsBE.rond(x / 10.0) * 10.0)
		_dire("crit" if E.duty > 1.0 else ("warn" if E.duty > 0.85 else "ok"), "Injecteurs",
			"Il faudrait %s cm³/min par injecteur, ils n'en débitent que %s : le moteur manque de carburant en haut et sa puissance plafonne. Montez des injecteurs plus gros ou augmentez la pression." % [dizaine.call(E.injNeed), dizaine.call(E.injFlow)] if E.duty > 1.0
			else ("Injecteurs très surdimensionnés (%s %% d'ouverture à pleine puissance) : dosage imprécis au ralenti." % nf.call(E.duty * 100.0) if E.injBig
			else "Ouverts à %s %% à pleine puissance%s" % [nf.call(E.duty * 100.0), " : au-delà de 85 %, ils chauffent et la marge est nulle." if E.duty > 0.85 else "."]))
	if E.idleLow:
		_dire("warn", "Ralenti", "%s tr/min, c'est trop bas pour cet arbre à cames (%s tr/min conseillés) : le moteur broute et peut caler." % [nf.call(E.idle), nf.call(E.idle0)])
