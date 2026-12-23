class_name MoteurBE
extends RefCounted
## Modèle moteur du bureau d'études (portage de js/03-moteur.js, computeEngine, vérifié à l'identique) : à partir d'une conception
## S (voir OutilsBE.conception) et des pannes en cours, calcule courbes de couple et de puissance, masse, prix, fiabilité,
## agrément, bruit, rendement, contraintes de chaque organe, durée de vie et entretien.
##
##   var m := MoteurBE.new(S)            m.couple(régime, ouverture) · m.contraintes(régime, charge, pression, huile) · m.courbe
## Les grandeurs gardent les noms courts du web (peakP en ch, peakT en Nm, rel, smooth…) : les autres modèles les partagent.

var S: Dictionary
var pannes: Dictionary
# architecture
var c: Dictionary
var n := 4.0
var rot := 0.0
var vt: Dictionary
var fs: Dictionary
var fu: Dictionary
var bore := 0.0
var stroke := 0.0
var disp := 0.0
var L := 0.0
var Ls := 0.0
var dispM3 := 0.0
var ecuOn := false
var cam := 0.0
var camLift := 0.0
var camOv := 0.0
var cf: Dictionary
var nt := 0
var turbo := false
var sc := false
var boosted := false
var stg := "par"
var ts := 0.0
var ts2 := 0.0
var boost := 0.0
var bl := 0.0
var blk: Dictionary
var lin: Dictionary
var vm: Dictionary
var spg: Dictionary
var itk: Dictionary
var tt: Dictionary
var tbr: Dictionary
var sct: Dictionary
var dry := false
var dz := false
var nSm := 0
# rendements et remplissage
var _exh := 1.0
var _rpm_pic := 0.0
var _ve_pic := 0.0
var _a_bas := 0.0
var _a_haut := 0.0
var floatRpm := 0.0
var _otto := 1.0
var _mix := 1.0
var mism := ""
var adv := 0.0
var lamAct := 0.9
var _ic_t := 0.62
var _ic_d := 0.72
var limit := 0.0
var effCR := 0.0
var knock := 0.0
var _knock_f := 1.0
var oil: Dictionary
var oilCap := 0.0
var oilQ := 1.0
var oilReq := 0.0
var _fr := 1.0
var _f_k := 1.0
var _pk_w := 0.0
var _cap_w := 0.0
var nInj := 0.0
var injNeed := 0.0
var injFlow := 0.0
var injBig := false
var duty := 0.0
# résultats
var idle := 800.0
var idle0 := 800.0
var idleLow := false
var limiter := 7000.0
var courbe: Array = []          ## [{rpm, tq, pw}] tous les 100 tr/min
var peakP := 0.0
var peakPrpm := 0.0
var peakT := 0.0
var peakTrpm := 0.0
var mass := 0.0
var cost := 0.0
var rel := 0.0
var smooth := 0.0
var resp := 0.0
var agr := 0.0
var noise := 0.0
var sound := 0.0
var etaC := 0.0
var etaB := 0.0
var etaW := 0.0
var bmepMax := 0.0
var spLim := 0.0
var spMax := 0.0
var specT := 0.0
var tMax := 0.0
var len_ := 0.0
var wid := 0.0
var hgt := 0.0
var tauK := 1.0
var tmMass := 0.0
var fails := {}                 ## organe → {r: contrainte maximale, rpm}
var turboCap := 0.0
var life := 0.0
var lifeF: Array = []
var oilRec := 0.0
var oilInt := 0.0
var maint: Array = []
var mYear := 0.0
var mLife := 0.0
var rebuild := 0.0
var kmY := 15000.0
var notes: Array = []
var pumpK := 0.62
var lope := 0.0
var emis := false
# limites des organes
var _rod_lim := 0.0
var _gas_lim := 0.0
var _egt_lim := 0.0
var _pr_cap := 0.0
var _n_par := 1.0
var _cap_f := 1.0
var _cool_lim := 0.0
var _apex_lim := 1.0
var _lspi := false


func panne(k: String) -> bool:
	return bool(pannes.get(k, false))


func _init(conception: Dictionary, pannes_ := {}) -> void:
	S = conception
	pannes = pannes_
	_architecture()
	_remplissage()
	_alimentation()
	_courbes()
	_masse_prix()
	_fiabilite()
	_agrement()
	_limites()
	_duree_de_vie()
	_entretien()
	_remarques()
	_encombrement()


func _architecture() -> void:
	var T := OutilsBE.t
	var c0: Dictionary = T.call("CFG", S.config)
	c = c0
	if c0.lay == "V" and float(S.vAngle) != 0.0 and float(S.vAngle) != float(c0.get("ang", 0)):
		c = c0.duplicate()
		c.ang = float(S.vAngle)
		c.full = "%s à %d°" % [c0.lab, int(S.vAngle)]
		c.sm = float(c0.sm) + float((OutilsBE.table("VANG_SM").get(S.config, {}) as Dictionary).get(str(int(S.vAngle)), 0.0))
	n = float(c.n)
	rot = float(c.get("rot", 0))
	var r := rot > 0.0
	vt = OutilsBE.table("VTR") if r else T.call("VT", S.valvetrain)
	fs = T.call("FS", S.fuelSys)
	fu = T.call("FUEL", S.fuel)
	bore = 86.0 if r else float(S.bore)
	stroke = 62.0 if r else float(S.stroke)
	disp = 3.0 * sqrt(3.0) * (float(S.bore) / 7.0) * float(S.bore) * float(S.stroke) * rot / 1000.0 if r else PI / 4.0 * bore * bore * stroke * n / 1000.0
	L = disp / 1000.0
	dispM3 = disp * (2.0 if r else 1.0) / 1e6
	Ls = 2.0 * L if r else L
	ecuOn = S.fuelSys != "carb" and S.fuelSys != "idi"
	cam = float(S.cam) / 100.0
	camLift = 0.5 if r else float(S.get("camLift", 50.0)) / 100.0
	camOv = 0.4 if r else float(S.get("camOverlap", 40.0)) / 100.0
	var cfs: Dictionary = OutilsBE.table("CAMF")
	cf = cfs.mech if r else cfs.get(S.camF, cfs.mech)
	nt = int((OutilsBE.table("NT") as Dictionary).get(S.aspiration, 0))
	turbo = nt > 0
	sc = S.aspiration == "sc"
	boosted = turbo or sc
	stg = str(S.turboStage) if nt > 1 else "par"
	ts2 = float(S.turboSize2) / 100.0
	boost = float(S.boost) * (0.2 if panne("boost") else 1.0) if boosted else 0.0
	ts = float(S.turboSize) / 100.0
	blk = T.call("BLOCK", S.blockMat)
	lin = T.call("LINER", S.liner)
	vm = T.call("VALVE", S.valveMat)
	spg = T.call("SPRING", S.springs)
	itk = T.call("INTAKE", S.intake)
	tt = T.call("TURBO", S.turboType)
	tbr = T.call("BEAR", S.turboBearing)
	sct = T.call("SCT", S.scType)
	dry = S.sump == "dry"
	dz = bool(fu.get("diesel", false))


func _remplissage() -> void:
	var ex: Dictionary = OutilsBE.table("EXH")
	_exh = float(ex.man[S.manifold].f) * float(ex.cat[S.cat].f) * float(ex.muf[S.muffler].f) * (1.008 if dry else 1.0) * (0.93 if panne("cat") and S.cat != "none" else 1.0)
	_rpm_pic = (2800.0 + 4200.0 * cam + 900.0 * (camOv - 0.4) + 500.0 * (camLift - 0.5)) * pow(86.0 / stroke, 0.5) * float(vt.rf)
	_ve_pic = float(vt.ve) + 0.07 * cam + 0.05 * (camLift - 0.5) - (0.05 * (camOv - 0.55) if camOv > 0.55 and S.manifold == "cast" else 0.0) + float(fs.ve) \
		+ (0.01 if S.vvl else 0.0) + float(itk.ve) - (0.08 if panne("timing") else 0.0)
	_a_bas = (0.18 + 0.42 * cam) * (1.0 + 0.7 * (camOv - 0.4)) * (0.6 if S.vvt else 1.0) * (0.85 if S.vvl else 1.0) * float(itk.al) * (1.25 if panne("timing") else 1.0)
	_a_haut = float(vt.ah) * pow(stroke / bore, 0.4) * (0.75 if S.vvl else 1.0) * float(itk.ah) * (2.4 if panne("cat") and S.cat != "none" else 1.0)
	var tm := OutilsBE.t("TIMING", S.timing)
	var deux: bool = c.lay != "I" and rot == 0.0
	var tmf := (0.0 if rot > 0.0 else 1.0) * (0.5 if S.valvetrain == "ohv" else 1.0) * (1.7 if deux else 1.0) * (1.25 if str(S.valvetrain).begins_with("dohc") else 1.0) * (0.8 + 0.05 * n)
	tmMass = float(tm.m) * tmf
	floatRpm = (1.0 - 0.14 * (camLift - 0.5)) * float(cf.flt) * float(vt.flt) * pow(86.0 / stroke, 0.25) * (1.05 if S.internals == "ti" else 1.0) * float(tm.flt) * float(vm.flt) * float(spg.flt)
	_otto = (1.0 - pow(float(S.cr), -0.3)) / (1.0 - pow(10.0, -0.3)) * (0.93 if dz else 1.0) * (0.82 if rot > 0.0 else 1.0)


## Loi de mélange : 1 à la richesse de puissance maximale.
static func _melange(l: float) -> float:
	return 1.0 - 2.2 * (l - 0.88) * (l - 0.88)


func _alimentation() -> void:
	var besoin: Dictionary = OutilsBE.table("FNEED")
	var lam_k := 1.0
	if ecuOn and not dz and not S.flex and S.ecuFuel != S.fuel:
		var rr := float(besoin[S.fuel]) / float(besoin[S.ecuFuel])
		lam_k = rr / clampf(rr, 0.8, 1.25)
		mism = "lean" if lam_k > 1.03 else ("rich" if lam_k < 0.97 else "")
	adv = float(S.ecuAdv) if ecuOn else 0.0
	var mis_k := (0.84 if mism == "lean" else (0.96 if mism == "rich" else 1.0)) * (1.0 / 1.04 if S.fuel == "e85" and S.ecuFuel != "e85" and not S.flex and ecuOn else 1.0) * (1.0 + 0.004 * adv - 0.0006 * adv * adv)
	lamAct = clampf((0.8 if panne("lambda") and ecuOn and not dz else float(S.lambda)) * lam_k, 0.7, 1.2)
	_mix = 0.72 if dz else _melange(lamAct)
	_ic_t = {"none": 0.62, "air": 0.45, "water": 0.40}[S.intercooler]
	_ic_d = {"none": 0.72, "air": 0.88, "water": 0.92}[S.intercooler]
	nSm = (2 if nt == 4 else 1) if stg == "seq" else ((2 if nt >= 3 else 1) if stg == "comp" else nt)
	bl = minf(float(S.boostLow) * (0.2 if panne("boost") else 1.0), boost)
	limit = float(fu.get("oct", 0.0)) + float(fs.knock) + float(lin.kn) + float(vm.kn) + (0.5 if rot > 0.0 else 0.0) + (0.4 if S.headMat == "alu" else 0.0) - maxf(0.0, bore - 86.0) * 0.025 + clampf((0.92 - lamAct) * 4.0, -0.5, 0.5)
	effCR = float(S.cr) * pow(1.0 + boost, _ic_t if boosted else 0.0) + 0.12 * adv
	knock = 0.0 if dz else maxf(0.0, effCR - limit)
	_knock_f = 1.0 - minf(0.35, (0.05 if S.fuelSys != "carb" else 0.02) * knock)
	oil = OutilsBE.t("OIL", S.oilGrade)
	oilCap = OutilsBE.rond((2.2 + 0.75 * L + 0.12 * n) * 10.0) / 10.0
	oilQ = float(S.oilFill) / 100.0
	_fr = float(vt.fr) * (1.0 + 0.015 * (n - 4.0)) * (1.2 if dz else 1.0) * float(OutilsBE.t("TIMING", S.timing).fr) * float(lin.fr) * (1.0 + 0.012 * (float(oil.h) - 11.0)) * (1.0 + (oilQ - 1.1) * 0.25 if oilQ > 1.1 else 1.0)
	_f_k = mis_k * ((n - 1.0) / n * 0.97 if panne("misfire") else 1.0) * (0.9 if panne("headgasket") else 1.0) * (0.75 if panne("coolant") else 1.0)


const SPF := [1.0, 1.0, 0.82, 0.74, 0.68]
const CHF := [1.0, 1.0, 1.12, 1.2, 1.26]


## Un étage de turbos : [mise en pression 0..1, essoufflement à haut régime] (tableau : Vector2 serait en simple précision).
func _etage(taille: float, nb: int, rpm: float) -> Array[float]:
	var s0 := (900.0 + 2200.0 * taille) * float(SPF[nb]) * float(tt.sp) * float(tbr.sp)
	var s1 := s0 + (900.0 + 1500.0 * taille) * float(tt.sp)
	var chk := (4200.0 + 4500.0 * taille) * float(CHF[nb]) * float(tt.ch)
	return [OutilsBE.lisse((rpm - s0) / (s1 - s0)), 1.0 - 0.45 * clampf((rpm - chk) / (chk * 0.5), 0.0, 1.0)]


## Rapport de pression d'admission (1 = atmosphérique) à ce régime.
func pression(rpm: float) -> float:
	if turbo:
		if stg == "par":
			var p := _etage(ts, nt, rpm)
			return 1.0 + boost * p[0] * p[1]
		var a := _etage(ts * 0.8, nSm, rpm)
		var b := _etage(ts2, nt if stg == "seq" else maxi(1, nt - nSm), rpm)
		if stg == "seq":
			return 1.0 + maxf(bl * a[0] * a[1], boost * minf(b[0], OutilsBE.lisse((rpm - float(S.seqRpm)) / 700.0)) * b[1])
		return (1.0 + bl * a[0]) * (1.0 + maxf(0.0, (1.0 + boost) / (1.0 + bl) - 1.0) * minf(b[0], OutilsBE.lisse((rpm - float(S.seqRpm) + 600.0) / 1200.0)) * b[1])
	if sc:
		return 1.0 + boost * pow(minf(1.0, rpm / float(S.limiter)), 1.8) if S.scType == "centri" else 1.0 + boost * (0.7 + 0.3 * minf(1.0, rpm / 3500.0))
	return 1.0


## Pertes par frottement (bar).
func frottement(rpm: float) -> float:
	var sp := 2.0 * stroke * rpm / 60000.0
	return (0.40 + 0.055 * sp + 0.0024 * sp * sp) * _fr


func _couple0(rpm: float, bf := 1.0) -> float:
	var x := rpm / _rpm_pic
	var ve := _ve_pic * (1.0 - _a_bas * pow(1.0 - x, 1.7)) if x < 1.0 else _ve_pic * (1.0 - _a_haut * (x - 1.0) * (x - 1.0))
	if rpm > floatRpm:
		ve *= maxf(0.15, 1.0 - pow((rpm - floatRpm) / 1400.0, 2.0))
	ve = maxf(0.08, ve)
	var pr := 1.0 + (pression(rpm) - 1.0) * bf
	var perte := 0.0
	if turbo:
		perte = 0.22 * (pr - 1.0)
	elif sc:
		perte = float(sct.loss) * (pr - 1.0) * (0.6 + 0.4 * rpm / 6000.0)
	var imep := 14.3 * ve * _otto * _mix * float(fu.pw) * _exh * _knock_f * pow(pr, _ic_d if boosted else 1.0) * (1.0 - 0.6 * pow(clampf((rpm - 4200.0) / 2200.0, 0.0, 1.0), 2.0) if dz else 1.0) - perte
	return maxf(0.0, imep * _f_k - frottement(rpm)) * 1e5 * dispM3 / (4.0 * PI)


## Couple (Nm) à pleine charge, `bf` : part de la suralimentation établie.
func couple(rpm: float, bf := 1.0) -> float:
	var t := _couple0(rpm, bf)
	return _cap_w / (rpm * PI / 30.0) if _cap_w != 0.0 and t * rpm * PI / 30.0 > _cap_w else t


func _courbes() -> void:
	var r := 1000.0
	while r <= float(S.limiter):
		_pk_w = maxf(_pk_w, _couple0(r) * r * PI / 30.0)
		r += 200.0
	_cap_w = _pk_w * 0.6 if panne("fuelpump") else 0.0
	nInj = 1.0 if S.fuelSys == "mono" else n
	injNeed = _pk_w / 735.5 * 5.0 * float((OutilsBE.table("FNEED") as Dictionary)[S.fuel]) * (1.0 if dz else 0.9 / minf(lamAct, 1.0)) / nInj
	injFlow = (float(S.injSize) if float(S.injSize) != 0.0 else 1e6) * sqrt(float(S.fuelPress) / 3.0)
	duty = 0.0 if S.fuelSys == "carb" else injNeed / injFlow
	if duty > 1.0:
		var cw := _pk_w / duty
		_cap_w = minf(_cap_w, cw) if _cap_w != 0.0 else cw
	injBig = S.fuelSys != "carb" and injFlow > 3.5 * injNeed
	idle0 = OutilsBE.rond((650.0 + 450.0 * cam + maxf(0.0, 320.0 * (camOv - 0.4)) + (100.0 if n <= 3.0 else 0.0) + (150.0 if dz else 0.0)) / 50.0) * 50.0
	idle = float(S.ecuIdle) if ecuOn and float(S.ecuIdle) != 0.0 else idle0
	idleLow = idle < idle0 - 120.0
	limiter = float(S.limiter)
	var rpm := 1000.0
	while rpm <= limiter + 1.0:
		var t := couple(rpm)
		var p := t * rpm * PI / 30.0 / 1000.0 * 1.3596
		courbe.append({"rpm": rpm, "tq": t, "pw": p})
		if p > peakP:
			peakP = p
			peakPrpm = rpm
		if t > peakT:
			peakT = t
			peakTrpm = rpm
		rpm += 100.0


func _masse_prix() -> void:
	var deux: bool = c.lay != "I"
	var tm := OutilsBE.t("TIMING", S.timing)
	var tmf := tmMass / float(tm.m)
	mass = (18.0 + 22.0 * L + 4.0 * n) * float(blk.mf) + (n * float(lin.m) if float(blk.mf) < 0.6 else 0.0) + (9.0 if dry else 0.0) + (float(tt.m) * nt if turbo else 0.0) \
		+ (8.0 + 7.0 * L + 2.5 * n) * (0.6 if S.headMat == "alu" else 1.0) * float(vt.hm) * (1.2 if deux else 1.0) + (6.0 + 9.0 * L) * float({"cast": 1.0, "forged": 0.95, "ti": 0.8}[S.internals]) + 25.0
	if dz:
		mass *= 1.18
	if rot > 0.0:
		mass = mass * 0.8 + 30.0
	mass += tmMass + oilCap * oilQ * 0.86
	mass += 13.0 + 9.0 * (nt - 1) + (4.0 if stg != "par" else 0.0) if turbo else (19.0 if sc else 0.0)
	if boosted and S.intercooler != "none":
		mass += 9.0 if S.intercooler == "water" else 6.0
	var nv := _soupapes()
	var ex: Dictionary = OutilsBE.table("EXH")
	cost = n * float(lin.cost) + nv * float(vm.cost) + float(spg.cost) + float(itk.cost) + (1800.0 if dry else 0.0) + (400.0 if S.cda else 0.0) \
		+ ((float(tt.cost) + float(tbr.cost)) * nt + (600.0 if stg == "seq" else (900.0 if stg == "comp" else 0.0)) if turbo else (float(sct.cost) if sc else 0.0)) \
		+ (300.0 + 90.0 * n + 250.0 * L) * float(blk.cf) + (200.0 + 60.0 * n) * float(vt.hc) * (1.25 if S.headMat == "alu" else 1.0) * (1.45 if deux else 1.0) \
		+ (150.0 + 55.0 * n + 100.0 * L) * float({"cast": 1.0, "forged": 2.4, "ti": 6.0}[S.internals]) + float(fs.cost) + 30.0 * n + (220.0 if S.vvt else 0.0) + (380.0 if S.vvl else 0.0) \
		+ (100.0 + 900.0 * nt if turbo else (1400.0 if sc else 0.0)) + (float({"none": 0.0, "air": 300.0, "water": 650.0}[S.intercooler]) if boosted else 0.0) \
		+ float(ex.man[S.manifold].c) + float(ex.cat[S.cat].c) + float(ex.muf[S.muffler].c) + 250.0 + float(tm.cost) * tmf


func _soupapes() -> float:
	return 0.0 if rot > 0.0 else n * (5.0 if S.valvetrain == "dohc5" else (4.0 if S.valvetrain == "dohc4" else 2.0))


func _fiabilite() -> void:
	spLim = 2.0 * stroke * limiter / 60000.0
	spMax = {"cast": 19.0, "forged": 24.0, "ti": 28.0}[S.internals]
	specT = peakT / Ls
	tMax = float({"cast": 120.0, "forged": 200.0, "ti": 240.0}[S.internals]) * float(blk.st) * (1.5 if dz else 1.0)
	rel = 96.0
	if spLim / spMax > 0.85:
		rel -= (spLim / spMax - 0.85) * 120.0
	if specT / tMax > 0.8:
		rel -= (specT / tMax - 0.8) * 110.0
	rel -= knock * (12.0 if S.fuelSys != "carb" else 20.0) + 8.0 * cam + boost * 5.0 + (3.0 if turbo else 0.0) + (float(nt) if nt > 1 else 0.0) + (1.0 if stg != "par" else 0.0) + (2.0 if sc else 0.0)
	if limiter > floatRpm:
		rel -= (limiter - floatRpm) / 100.0 * 1.5
	rel -= (3.0 if S.fuelSys == "carb" else (2.0 if S.fuelSys == "di" else 0.0)) + (1.0 if S.vvt else 0.0) + (2.0 if S.vvl else 0.0) + 0.4 * (n - 4.0)
	oilReq = 6.5 + 4.0 * (peakP / Ls / 100.0) + (1.5 if turbo else 0.0) + (1.0 if dz else 0.0)
	rel -= maxf(0.0, oilReq - float(oil.h)) * 4.0 + (2.0 if float(oil.c) > 250.0 else 0.0) + (40.0 if oilQ < 0.6 else ((0.85 - oilQ) * 60.0 if oilQ < 0.85 else 0.0)) + (25.0 if oilQ > 1.3 else (5.0 + (oilQ - 1.1) * 40.0 if oilQ > 1.1 else 0.0))
	var tm := OutilsBE.t("TIMING", S.timing)
	rel += float(blk.rel) + float(tm.rel) + float(lin.rel) + float(vm.rel) + float(spg.rel) + (3.0 if dry else 0.0) + (float(tt.rel) if turbo else 0.0) - (1.0 if S.cda else 0.0) - (8.0 + boost * 6.0 if rot > 0.0 else 0.0) \
		- (12.0 if mism == "lean" else 0.0) - (15.0 if duty > 1.0 else (4.0 if duty > 0.85 else 0.0)) - maxf(0.0, adv - 4.0) * 1.5 - maxf(0.0, float(S.fuelPress) - 4.5) * 4.0
	for x: Array in [["misfire", 15.0], ["coolant", 30.0], ["oilpump", 35.0], ["fuelpump", 8.0], ["timing", 20.0], ["headgasket", 40.0]]:
		if panne(x[0]):
			rel -= x[1]
	rel -= (8.0 if panne("boost") and boosted else 0.0) + (6.0 if panne("lambda") and ecuOn and not dz else 0.0) + (12.0 if panne("cat") and S.cat != "none" else 0.0)
	rel = clampf(rel, 0.0, 100.0)


func _agrement() -> void:
	smooth = clampf(float(c.sm) - 14.0 * cam - 12.0 * (camOv - 0.4) - maxf(0.0, disp / n - 550.0) * 0.02 - (8.0 if dz else 0.0) - (25.0 if panne("misfire") else 0.0) - (10.0 if panne("timing") else 0.0)
		- (8.0 if panne("headgasket") else 0.0) - (20.0 if mism == "lean" else 0.0) - (10.0 if idleLow else 0.0) - (6.0 if injBig else 0.0), 0.0, 100.0)
	if turbo:
		resp = clampf(86.0 - 46.0 * ts * (1.0 if stg == "par" else 0.55) - 8.0 * boost + float(tt.resp) + (5.0 if S.turboBearing == "ball" else 0.0), 10.0, 100.0)
	elif sc:
		resp = 82.0 if S.scType == "centri" else 92.0
	else:
		resp = clampf(94.0 + float(itk.resp), 0.0, 100.0)
	var somme := 0.0
	for i in 9:
		somme += couple(1500.0 + i * 250.0)
	var plat := clampf((somme / 9.0 / peakT - 0.45) / 0.5 * 100.0, 0.0, 100.0)
	agr = clampf(0.45 * plat + 0.3 * resp + 0.25 * smooth, 0.0, 100.0)
	var mf: Dictionary = OutilsBE.table("EXH").muf[S.muffler]
	noise = clampf(float(mf.noise) + 10.0 * cam + 5.0 * (camLift - 0.5) + float(cf.noise) + (5.0 if S.cat == "none" else 0.0) + (4.0 if S.manifold == "race" else 0.0) - (6.0 if turbo else 0.0) + (8.0 if dz else 0.0) + float(OutilsBE.t("TIMING", S.timing).noise), 0.0, 100.0)
	sound = clampf(float(c.snd) * 0.72 + float(mf.snd) + 10.0 * cam + 8.0 * (camOv - 0.4) - (5.0 if turbo else 0.0) + (4.0 if S.manifold != "cast" else 0.0) + 10.0 - (18.0 if dz else 0.0), 0.0, 100.0)
	# rendements : à la charge maximale, puis en croisière
	etaW = 0.385 * _otto * float(fs.eff) * (1.0 if dz else _mix * lamAct / 0.968)
	var lam_c := lamAct if S.fuelSys == "carb" else 1.0 + (lamAct - 1.0) * 0.35
	var cda_k := (0.97 if injBig else 1.0) * (0.98 if S.pops and ecuOn else 1.0) * (0.9 if mism == "rich" else 1.0) * (0.85 if rot > 0.0 else 1.0) * ((1.06 if n >= 6.0 else 1.03) if S.cda and n >= 4.0 else 1.0) * ((n - 1.0) / n if panne("misfire") else 1.0)
	etaC = (1.0 - 0.05 * (camOv - 0.4)) * float(cf.eta) * cda_k * (etaW * (1.0 - 0.1 * pow(cam, 1.5)) if dz else 0.385 * _otto * float(fs.eff) * (_melange(lam_c) * lam_c / 0.968) * (1.0 - 0.2 * pow(cam, 1.5)))
	bmepMax = peakT * 4.0 * PI / dispM3 / 1e5
	etaB = etaW * bmepMax / (bmepMax + frottement(peakTrpm))


# ═══════════ Résistance des organes (1 = limite de la pièce) ═══════════

func _limites() -> void:
	_rod_lim = float({"cast": 120.0, "forged": 200.0, "ti": 240.0}[S.internals]) * (1.5 if dz else 1.0)
	_gas_lim = float({"iron": 260.0, "cgi": 300.0, "alu": 235.0, "mg": 200.0}[S.blockMat]) * (1.4 if dz else 1.0) * (1.05 if S.headMat == "iron" else 1.0)
	_egt_lim = minf(float({"steel": 1000.0, "sodium": 1060.0, "ti": 1000.0}[S.valveMat]), (950.0 if S.turboType == "vgt" and not dz else 1020.0) if turbo else 9999.0)
	_pr_cap = 1.7 * (1.2 if S.turboType == "vgt" else 1.0) * (1.05 if S.turboBearing == "ball" else 1.0) * (1.1 if dz else 1.0)
	turboCap = _pr_cap
	_n_par = float(maxi(1, nt - nSm) if stg == "comp" else maxi(1, nt))
	_cap_f = 8.2 * (0.3 + (ts if stg == "par" else ts2))
	_cool_lim = (200.0 if S.headMat == "alu" else 140.0) * (1.05 if S.intercooler == "water" and boosted else 1.0) * (1.05 if dry else 1.0) * (0.75 if rot > 0.0 else 1.0) * (1.1 if dz else 1.0)
	_apex_lim = {"cast": 1.0, "forged": 1.1, "ti": 1.2}[S.internals]
	_lspi = not dz and turbo and (S.fuelSys == "di" or S.fuelSys == "dual")
	var r_max := limiter
	var r := 1000.0
	while r <= limiter:
		if couple(r) < peakT * 0.06:
			r_max = maxf(1000.0, r - 100.0)
			break
		r += 100.0
	r = 1000.0
	while r <= r_max:
		var st := contraintes(r, 1.0, 1.0, 115.0)
		for k: String in st:
			if not fails.has(k) or float(st[k]) > float(fails[k].r):
				fails[k] = {"r": st[k], "rpm": r}
		r += 250.0


## Pression d'huile (bar) à ce régime et cette température.
func pression_huile(rpm: float, temp: float) -> float:
	var nu := exp(log(float(oil.c)) + (log(float(oil.h)) - log(float(oil.c))) * (temp - 20.0) / 80.0)
	var rf := rpm / limiter
	var p := minf(maxf(6.0, 0.8 * limiter / 1000.0), (0.5 + rpm / 1000.0 * 0.85) * sqrt(nu / 11.0))
	if oilQ < 0.6:
		p *= (0.25 + 0.75 * oilQ / 0.6) * (1.0 - 0.5 * rf)
	elif oilQ < 0.85:
		p *= 1.0 - (0.85 - oilQ) * 0.6 * rf
	if oilQ > 1.3:
		p *= 0.7
	if panne("oilpump"):
		p *= 0.35
	return p


static func pression_requise(rpm: float) -> float:
	return maxf(0.8, 0.7 * rpm / 1000.0)


## Température des gaz d'échappement (°C).
func echappement(rpm: float, ld: float, la := 0.0) -> float:
	var rf := rpm / limiter
	if la == 0.0:
		la = lamAct
	return (180.0 + 520.0 * ld * (0.6 + 0.4 * rf) if dz else 420.0 + 480.0 * pow(ld, 0.7) * (0.55 + 0.45 * rf) - maxf(0.0, 0.9 - la) * 500.0 * ld + maxf(0.0, la - 0.9) * 600.0 * ld + (40.0 * ld if turbo else 0.0)) \
		+ (90.0 * ld if mism == "lean" else 0.0) - adv * 8.0 * ld + (50.0 * ld if rot > 0.0 else 0.0)


## Contrainte de chaque organe, 1 = limite (js/03 stressAt) : régime, charge 0..1, part de suralimentation, température d'huile.
func contraintes(rpm: float, ld: float, bf := 1.0, temp := 110.0) -> Dictionary:
	var t := couple(rpm, bf) * ld
	var tl := t / Ls
	var pr := 1.0 + (pression(rpm) - 1.0) * bf * pow(ld, 0.8)
	var dr := 0.0 if S.fuelSys == "carb" or dz else duty * _couple0(rpm, bf) * ld * rpm * PI / 30.0 / maxf(1.0, _pk_w)
	var la := lamAct * maxf(1.0, dr)
	var st := {"egt": echappement(rpm, ld, la) / _egt_lim, "oil": pression_requise(rpm) / maxf(0.05, pression_huile(rpm, temp)), "cool": t * rpm * PI / 30.0 / 735.5 / Ls / _cool_lim}
	if rot > 0.0:
		st.apex = rpm / 10000.0 * (1.0 + (pr - 1.0) * 0.5) / _apex_lim
	else:
		st.rods = tl / _rod_lim
		st.gasket = tl / _gas_lim
		st.speed = 2.0 * stroke * rpm / 60000.0 / spMax
		st.valves = rpm / floatRpm
	if not dz:
		st.knock = (float(S.cr) * pow(pr, _ic_t if boosted else 0.0) + 0.12 * adv) / (limit + (0.6 if ecuOn else 0.2)) * (0.9 + 0.1 * ld) if ld > 0.6 else 0.0
		if S.fuelSys != "carb":
			st.lean = la / (1.02 if boosted else 1.1) * (1.0 if ld > 0.7 else 0.9)
	if _lspi:
		st.lspi = tl / 185.0 * (1.06 if float(oil.h) < 9.0 else 1.0) if rpm < 2600.0 else 0.0
	if turbo:
		var hp := minf(pr - 1.0, bl) if stg == "comp" else 0.0
		var lp := pr / (1.0 + hp)
		st.turbo = maxf(maxf(hp, lp - 1.0) / _pr_cap, Ls * rpm / 6000.0 * lp / _n_par / _cap_f)
	return st


# ═══════════ Durée de vie, entretien ═══════════

func _facteur(nom: String, v: float) -> void:
	life *= v
	if v < 0.97 or v > 1.03:
		lifeF.append([nom, v])


func _duree_de_vie() -> void:
	var base := float({"0w20": 20000.0, "5w30": 20000.0, "5w40": 15000.0, "10w40": 10000.0, "20w50": 7500.0, "10w60": 10000.0}.get(S.oilGrade, 15000.0))
	oilRec = maxf(3000.0, OutilsBE.rond(base * (0.85 if turbo else 1.0) * (0.85 if peakP / Ls > 100.0 else 1.0) * (0.5 if rot > 0.0 else 1.0) * (1.1 if dry else 1.0) * (0.8 if S.fuel == "e85" else 1.0) / 500.0) * 500.0)
	oilInt = float(S.oilInt) if float(S.oilInt) != 0.0 else oilRec
	var qi := oilInt / oilRec
	life = 450000.0 if dz else (160000.0 if rot > 0.0 else 300000.0)
	for k: String in fails:
		_facteur(str(OutilsBE.t("FAILS", k).n), exp(-3.0 * maxf(0.0, float(fails[k].r) - 0.9)))
	_facteur("Intervalle de vidange", 1.0 + 0.12 * (1.0 - qi) if qi <= 1.0 else pow(qi, -1.3))
	_facteur("Viscosité de l'huile", exp(-(oilReq - float(oil.h)) * 0.08) if float(oil.h) < oilReq else 1.0)
	_facteur("Niveau d'huile", 0.6 if oilQ < 0.85 else (0.8 if oilQ > 1.15 else 1.0))
	_facteur("Arbre à cames pointu", 1.0 - 0.18 * cam * cam)
	_facteur("Matériaux du bloc et des cylindres", (1.08 if S.blockMat == "iron" or S.blockMat == "cgi" else 1.0) * (1.05 if S.liner == "nikasil" or S.liner == "plasma" else 1.0))
	_facteur("Fiabilité générale", clampf(rel / 85.0, 0.1, 1.1))
	life = maxf(5000.0, OutilsBE.rond(life / 5000.0) * 5000.0)
	lifeF = Entretien.tri_stable(lifeF, func(x: Array) -> float: return x[1])


func _poste(nom: String, tous: float, prix: float, note := "") -> void:
	maint.append({"n": nom, "every": tous, "price": OutilsBE.rond(prix / 5.0) * 5.0, "note": note})


func _entretien() -> void:
	var prix_huile := float({"0w20": 16.0, "5w30": 13.0, "5w40": 12.0, "10w40": 9.0, "20w50": 8.0, "10w60": 20.0}.get(S.oilGrade, 12.0))
	var r := rot > 0.0
	var disposition: String = "R" if r else ("I" if c.lay == "I" else ("W" if c.get("w", 0) else str(c.lay)))
	var mo := float({"I": 1.0, "V": 1.8, "F": 1.6, "W": 2.4, "R": 0.9}.get(disposition, 1.0))
	var nv := _soupapes()
	var litres := oilCap + (3.0 if dry else 0.0)
	_poste("Vidange et filtre à huile", oilInt, litres * prix_huile + 65.0 + (40.0 if dry else 0.0), "%s l de %s" % [OutilsBE.nombre(litres, 1), oil.n])
	if not dz:
		_poste("Bougies (2 par rotor)" if r else "Bougies d'allumage", 30000.0 if r else (40000.0 if turbo else 60000.0), (2.0 * rot if r else n) * (25.0 if r else 14.0) + 70.0 * mo)
	else:
		_poste("Bougies de préchauffage", 120000.0, n * 25.0 + 120.0 * mo)
	_poste("Filtre à air", 30000.0, 45.0)
	_poste("Filtre à carburant", 60000.0 if dz else 90000.0, 70.0 if dz else 60.0)
	if not r and S.timing == "belt":
		_poste("Kit de distribution (courroie, galets, pompe à eau)", OutilsBE.rond(120000.0 * (0.8 if limiter > 7500.0 else 1.0) * (1.1 if dz else 1.0) / 10000.0) * 10000.0, 350.0 + 380.0 * mo, "Si la courroie casse, les soupapes heurtent les pistons.")
	if not r and S.timing == "chain":
		_poste("Chaîne de distribution et tendeurs", 250000.0, 600.0 + 500.0 * mo, "Contrôle de l'allongement, puis remplacement.")
	_poste("Liquide de refroidissement", 100000.0, 110.0)
	if not r and (cam > 0.65 or S.valveMat == "ti"):
		_poste("Réglage du jeu aux soupapes", 40000.0, nv * 5.0 + 250.0 * mo)
	if not r and S.springs == "pneu":
		_poste("Recharge du rappel pneumatique des soupapes", 20000.0, 450.0)
	if S.fuelSys == "di" and not dz:
		_poste("Nettoyage de la calamine des soupapes d'admission", 80000.0, 350.0 * mo)
	if S.cat == "gpf":
		_poste("Nettoyage du filtre à particules et de la vanne EGR" if dz else "Filtre à particules essence", 120000.0 if dz else 160000.0, 450.0 if dz else 500.0)
	if turbo:
		_poste("Révision des %d turbos" % nt if nt > 1 else "Révision du turbo", OutilsBE.rond(clampf(230000.0 * (1.0 - 0.35 * minf(1.3, float(fails.turbo.r))) * (1.1 if S.turboBearing == "ball" else 1.0), 50000.0, 260000.0) / 10000.0) * 10000.0,
			nt * (700.0 + float(tt.cost) * 0.6 + float(tbr.cost) * 0.5))
	if r:
		_poste("Appoints d'huile (injectée dans les chambres)", 1000.0, 0.4 * prix_huile, "Environ 0,4 l tous les 1 000 km.")
	kmY = float(S.kmYear) if float(S.kmYear) != 0.0 else 15000.0
	for m: Dictionary in maint:
		m.inLife = float(m.every) <= life
		if m.inLife:
			mYear += float(m.price) * kmY / float(m.every)
			mLife += floor(life / float(m.every)) * float(m.price)
	rebuild = OutilsBE.rond((cost * 0.45 + 900.0 * mo) / 50.0) * 50.0


func _remarques() -> void:
	var r := rot > 0.0
	for x: Array in [
		[cam > 0.75 and not r, "Arbre à cames très pointu : ralenti instable, consommation d'huile et usure des cames plus élevées."],
		[r, "Un moteur rotatif brûle volontairement de l'huile pour graisser ses segments (environ 0,4 l aux 1 000 km) : surveillez le niveau à chaque plein."],
		[S.fuelSys == "di" and not dz, "Injection directe seule : l'essence ne lave plus les soupapes d'admission, la calamine s'y dépose."],
		[not r and S.timing == "belt", "Distribution par courroie : son remplacement est impératif à l'échéance, sinon soupapes et pistons se percutent."],
		[smooth < 45.0, "Vibrations marquées : supports moteur, échappement et accessoires fatiguent plus vite."],
		[float(oil.c) > 250.0, "Huile très épaisse à froid : démarrages difficiles en hiver et usure accrue dans les premières secondes."],
		[dz and S.cat == "gpf", "Filtre à particules : les trajets courts l'encrassent, il doit régulièrement rouler sur route pour se régénérer."],
		[turbo and S.turboBearing == "journal", "Turbo sur paliers lisses : laissez tourner le moteur au ralenti quelques secondes après un usage soutenu, sinon l'huile cuit dans les paliers."],
		[boosted and S.intercooler == "none", "Sans refroidisseur d'air, l'air comprimé arrive chaud : plus de cliquetis et moins de puissance."],
		[S.pops and ecuOn, "Pétarades codées : du carburant brûle dans l'échappement, le catalyseur et le turbo vieillissent vite."],
		[S.fuel == "e85", "E85 : l'éthanol lave les parois des cylindres et dilue l'huile, les vidanges doivent être plus rapprochées."],
		[oilInt / oilRec > 1.3, "Vidanges espacées de %s km pour %s conseillés : l'huile usée forme des boues qui bouchent la crépine et usent les coussinets." % [OutilsBE.nombre(oilInt), OutilsBE.nombre(oilRec)]]]:
		if x[0]:
			notes.append(x[1])


func _encombrement() -> void:
	var k := n / 2.0 if c.lay != "I" else n
	if rot > 0.0:
		len_ = rot * (float(S.stroke) + 75.0) + 190.0
		wid = 2.3 * float(S.bore) + 150.0
		hgt = 2.3 * float(S.bore) + 170.0
	elif c.lay == "I":
		len_ = k * (bore + 9.0) + 110.0
		wid = 430.0 + (90.0 if boosted else 0.0) + (40.0 if float(vt.hm) > 1.2 else 0.0)
		hgt = 2.3 * stroke + 380.0
	elif c.lay == "V":
		var a := float(c.ang) / 2.0 * PI / 180.0
		len_ = k * (bore + 9.0) * (0.62 if c.get("w", 0) else 1.0) + 150.0
		wid = 380.0 + (bore * 0.55 if c.get("w", 0) else 0.0) + 2.0 * (1.9 * stroke + 140.0) * sin(a)
		hgt = (1.9 * stroke + 160.0) * cos(a) + 330.0
	else:
		len_ = k * (bore + 9.0) + 140.0
		wid = 2.0 * (2.0 * stroke + 180.0) + 100.0
		hgt = bore + 330.0
	if dry:
		hgt -= 60.0
	tauK = float(tt.tau) * float(tbr.tau) * ((float([1.0, 1.0, 0.7, 0.6, 0.55][nt]) if stg == "par" else 0.5) if nt > 1 else 1.0)
	pumpK = 0.12 if dz else 0.62
	lope = clampf((camOv - 0.35) / 0.55, 0.0, 1.0) * 0.7 + cam * 0.3
	emis = S.cat != "none" and S.fuelSys != "carb"
