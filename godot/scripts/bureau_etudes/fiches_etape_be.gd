class_name FichesEtapeBE
extends RefCounted
## Fiche chiffrée de chaque étape de conception (portage de js/16-planche.js : engineData, stageData, gearData) : mêmes grandeurs, mêmes
## arrondis que le web. Sans dessin : l'écran les montre.
##
##   faits(id, E, C) → [[nom, valeur, unité]]     notes(id, E, C) → [[nom, note sur 100]]     equilibre(C) → texte
##   valeurs_moteur(E) → [[régime, couple, puissance]]     rapports(C) → lignes du tableau     dents(C) → [[km/h, tr/min]]


static func _n(x: Variant, d := 0) -> String:
	return OutilsBE.nombre(float(x), d)


static func _dix(x: float) -> String:
	return _n(OutilsBE.rond(x / 10.0) * 10.0)


static func faits(id: String, E: MoteurBE, C: VehiculeBE) -> Array:
	var S := C.S
	var B := OutilsBE.t("BODY", S.body)
	match id:
		"moteur":
			return [["Cylindrée", _n(E.disp), "cm³"], ["Puissance maxi", _n(E.peakP), "ch à " + _n(E.peakPrpm)], ["Couple maxi", _n(E.peakT), "Nm à " + _n(E.peakTrpm)],
				["Puissance au litre", _n(E.peakP / E.L), "ch/l"], ["PME maxi", _n(E.bmepMax, 1), "bar"], ["Rendement maxi", _n(E.etaB * 100.0, 1), "%"], ["Masse moteur", _n(E.mass), "kg"],
				["Distribution", _n(E.tmMass, 1), "kg · " + _bas(str(OutilsBE.t("TIMING", S.timing).n))], ["Prix de revient", _dix(E.cost), "€"]]
		"carrosserie":
			return [["Longueur × largeur", "%s × %s" % [_n(B.L), _n(B.W)], "mm"], ["Hauteur", _n(float(B.H) + float(S.gc) - float(B.gc0)), "mm"], ["Empattement", _n(B.WB), "mm"],
				["Cx", _n(C.cd, 2), ""], ["SCx", _n(C.CdA, 2), "m²"], ["Masse à vide", _n(C.mass), "kg"], ["Répartition AV/AR", "%s/%s" % [_n(C.fw * 100.0), _n(100.0 - C.fw * 100.0)], "%"],
				["Appui à 200 km/h" if C.down200 >= 0.0 else "Portance à 200 km/h", _n(absf(C.down200)), "kg"], ["Centre de gravité", _n(C.h * 1000.0), "mm"], ["Coffre", _n(C.cargo, -1), "l"],
				["Compartiment moteur", "%s × %s" % [_n(C.fit.max), _n(C.fit.maxW)], "mm"]]
		"transmission":
			var der := C.gears.size() - 1
			return [["Vitesse maxi", _n(C.vmax), "km/h" if C.cvt else "km/h en " + rang(C.vg)], ["Rendement", _n(C.etaD * 100.0, 1), "%"],
				["Croisière à 130", _n(130.0 / C.vitesse(1000.0, der) * 1000.0, -2), "tr/min au plus long" if C.cvt else "tr/min en " + rang(der)],
				["0–100 km/h", _n(C.temps.t100, 1) if C.temps.has("t100") else "—", "s"], ["Régime de départ", _n(C.launch, -2), "tr/min"], ["Roues motrices", str((OutilsBE.table("DRV") as Dictionary)[S.drive]), ""]]
		"trains":
			return [["Adhérence latérale", _n(C.gLat, 2), "g"], ["Avec appui à 150", _n(C.gAero, 2), "g"], ["Freinage 100–0", _n(C.brake100, 1), "m"], ["Pneus", C.tireStr, ""],
				["Diamètre de roue", _n(C.od), "mm (maxi %s)" % _n(B.tireMax)], ["Disque maxi", _n(C.discMax), "mm en %d\"" % int(S.rim)], ["Garde au sol", _n(S.gc), "mm"], ["Masse à vide", _n(C.mass), "kg"]]
		"habitacle":
			return [["Places", str(int(S.seats)), ""], ["Coffre", _n(C.cargo, -1), "l"], ["Masse habitacle", _n(float(C.parts.habitacle) + float(C.parts.securite)), "kg"],
				["Coût habitacle", _dix(float(C.costs["Habitacle"]) + float(C.costs["Sécurité et aides"])), "€"], ["Masse à vide", _n(C.mass), "kg"], ["Prix estimé", _n(OutilsBE.rond(C.price / 100.0) * 100.0), "€"]]
	return []


static func notes(id: String, E: MoteurBE, C: VehiculeBE) -> Array:
	match id:
		"moteur":
			return [["Fiabilité", E.rel], ["Agrément", E.agr], ["Douceur", E.smooth], ["Sonorité", E.sound]]
		"carrosserie":
			return [["Rigidité", float(OutilsBE.t("CHAS", C.S.chassis).rig)], ["Sécurité", C.safety], ["Praticité", C.pract]]
		"trains":
			return [["Tenue de route", C.handling], ["Confort", C.comfort], ["Endurance freins", C.fade], ["Tout-terrain", C.off]]
		"habitacle":
			return [["Confort", C.comfort], ["Sécurité", C.safety], ["Praticité", C.pract], ["Prestige", C.prest], ["Silence", 100.0 - E.noise]]
	return []


static func equilibre(C: VehiculeBE) -> String:
	return "survireur" if C.bal < -4.0 else ("sous-vireur" if C.bal > 9.0 else "neutre à légèrement sous-vireur")


static func valeurs_moteur(E: MoteurBE) -> Array:
	return E.courbe.filter(func(p: Dictionary) -> bool: return int(p.rpm) % 500 == 0).map(func(p: Dictionary) -> Array: return [_n(p.rpm), _n(p.tq), _n(p.pw)])


static func rapports(C: VehiculeBE) -> Array:
	var l := []
	var n := C.gears.size()
	for g in n:
		if C.cvt and g > 0 and g < n - 1:
			continue
		var k := float(C.gears[g])
		l.append([("Le plus long" if g > 0 else "Le plus court") if C.cvt else rang(g), _n(k, 2), _n(k * float(C.S.final), 2), _n(C.vitesse(1000.0, g), 1), _n(C.vitesse(C.E.limiter, g))])
	return l


## Accélération à fond : le régime monte, retombe à chaque passage de rapport.
static func dents(C: VehiculeBE) -> Array:
	var l := [[0.0, C.launch], [C.vitesse(C.launch, 0), C.launch]]
	for g in C.gears.size():
		var v := C.vitesse(float(C.shiftRpm[g]), g)
		l.append([v, C.shiftRpm[g]])
		if g < C.gears.size() - 1:
			l.append([v, float(C.shiftRpm[g]) * float(C.gears[g + 1]) / float(C.gears[g])])
	return l


## « 62 km/h · 2e · 4 300 tr/min » : ce que lit le curseur du diagramme à la vitesse v.
static func lire_etagement(C: VehiculeBE, v: float) -> String:
	var g := 0
	while g < C.gears.size() - 1 and v > C.vitesse(float(C.shiftRpm[g]), g):
		g += 1
	return "%s km/h · %s%s tr/min" % [_n(v), "" if C.cvt else rang(g) + " · ", _n(regime_a(C, v), -2)]


static func regime_a(C: VehiculeBE, v: float) -> float:
	var g := 0
	while g < C.gears.size() - 1 and v > C.vitesse(float(C.shiftRpm[g]), g):
		g += 1
	return maxf(C.launch if g == 0 else 0.0, v / C.vitesse(1000.0, g) * 1000.0)


static func rang(g: int) -> String:
	return "1re" if g == 0 else "%de" % (g + 1)


static func _bas(s: String) -> String:
	return s.left(1).to_lower() + s.substr(1)
