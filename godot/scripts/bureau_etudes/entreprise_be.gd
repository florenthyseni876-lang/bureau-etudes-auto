class_name EntrepriseBE
extends RefCounted
## La marque du joueur (portage de js/21-carriere.js, vérifié à l'identique) : marché, coûts, attrait des modèles, presse, recherche,
## usines, banque, trimestres. L'état `G` garde les noms du web et reste un dictionnaire JSON simple ; `S` est la conception en cours.
##
##   var e := EntrepriseBE.new()     e.nouvelle({y = 1950, diff = "nor", co = "Ma marque"})     e.trimestre()
##
## Montants en euros de 2020 ; `argent(x)` les écrit dans la monnaie de l'époque. Le temps avance par trimestre.
## Voir aussi : RivauxBE (constructeurs rivaux), MarketingBE (publicité, réseau, événements), CompetitionBE (courses).

const TRIMESTRES := ["T1", "T2", "T3", "T4"]

var G := {}                       ## la partie : co, y, q, cash, debt, rep, fac, techs, models, news, hist, riv, mk, comp…
var S := {}                       ## la conception en cours
var moteur: MoteurBE              ## derniers calculs de `S` (voir calculer)
var vehicule: VehiculeBE
var usure := {"dmg": {}, "casse": {}, "pannes": {}}   ## fatigue, casse et pannes provoquées du prototype, communes au banc et à la piste (js/02 ui)
var libre := false                ## bureau d'études libre (LibreBE) : ni époque, ni marque
var cloture := Callable()        ## (année, bénéfice), à la fin de chaque année : la part du fondateur (PaieFondateur) ; vide hors de la carrière
var graine := -1                  ## tests : ≥ 0 = suite de hasard reproductible
var _reglage := false             ## fin de trimestre en cours (js/31 MK_HOOK) : les effets comptent à partir du trimestre suivant


func hasard() -> float:
	if graine < 0:
		return randf()
	graine = (graine * 48271) % 2147483647
	return graine / 2147483647.0


func au_hasard(l: Array) -> Variant:
	return l[int(hasard() * l.size())]


static func table(nom: String) -> Variant:
	return OutilsBE.table(nom)


static func val(nom: String, y: float) -> float:
	return OutilsBE.interp(table(nom), y)


static func repere(k: String, y: float) -> float:
	return OutilsBE.interp((table("REF") as Dictionary)[k], y)


## Date en années : 1950.25 = deuxième trimestre 1950.
func date() -> float:
	return float(G.y) + float(G.q) / 4.0


func trimestre_absolu() -> int:
	return int(G.y) * 4 + int(G.q)


func epoque() -> Dictionary:
	if G.is_empty():
		return {}
	var has := {}
	for t: String in G.techs:
		has[t] = true
	return {"y": float(G.y), "has": has}


func a_tech(id: String) -> bool:
	return (G.techs as Array).has(id)


# ═══════════ Marché, coûts, monnaie ═══════════

static func annee_perturbee(y: float) -> float:
	return float((table("SHOCK") as Dictionary).get(str(int(floor(y))), 1.0))


static func prix_repere(y: float, seg: Dictionary = {}) -> float:
	return val("POP", y) * (float(seg.pm) if not seg.is_empty() else 1.0)


static func echelle(y: float) -> float:   # eraK
	return val("POP", y) / (val("BASECOST", y) * val("PROD_EXP", y) * 1.25)


static func volume(y: float) -> float:
	return val("MARKET", y) * annee_perturbee(y)


static func parts_segments(y: float) -> Array:
	var s: Array = (table("SEGS") as Array).map(func(g: Dictionary) -> float: return OutilsBE.interp(g.share, y))
	var tot := 0.0
	for x: float in s:
		tot += x
	return s.map(func(x: float) -> float: return x / tot)


static func capacite(niveau: int) -> float:
	return float(table("FAC")[niveau][1])


static func cout_usine(l: int, y: float) -> float:
	return (capacite(l) - capacite(l - 1)) * 0.2 * prix_repere(y)


static func charges_usine(l: int, y: float) -> float:
	return capacite(l) * 0.06 * prix_repere(y)


func _f_production() -> float:
	var f := 2.4
	if a_tech("p_chaine"):
		f *= 2.0 / 3.0
	if a_tech("p_presses"):
		f *= 0.85
	if a_tech("p_robots"):
		f *= 0.85
	if a_tech("p_lean"):
		f *= 0.9
	if a_tech("p_plateforme"):
		f *= 0.9
	return f


## Monnaie de l'année : {k: unités par euro de 2020, u, old?} (js/21 fxOf).
static func monnaie(y: float) -> Dictionary:
	y = floor(y)
	if y < 1960.0:
		return {"k": val("FX", y), "u": "F", "old": true}
	return {"k": val("FX2", y), "u": "F"} if y < 2002.0 else {"k": val("FX3", y), "u": "€"}


static func montant(x: float, y: float) -> String:
	var c := monnaie(y)
	var v := x * float(c.k)
	var a := absf(v)
	var s := "−" if v < 0.0 else ""
	var u: String = c.u
	if a < 0.5:
		return "0 " + u
	if a >= 1e9:
		return s + OutilsBE.nombre(a / 1e9, 2) + " Md" + u
	if a >= 1e6:
		return s + OutilsBE.nombre(a / 1e6, 0 if a >= 1e8 else 1) + " M" + u
	if a >= 1e4:
		return s + OutilsBE.nombre(a / 1e3) + " k" + u
	return s + OutilsBE.nombre(a, 2 if a < 10.0 else (-1 if a >= 1000.0 else 0)) + " " + u


func argent(x: float) -> String:
	return montant(x, float(G.y))


## Montant calculé aux coûts d'aujourd'hui, ramené à l'époque.
func argent_brut(x: float) -> String:
	return argent(x * echelle(date()))


## Coût de fabrication de la voiture en conception.
func cout_fabrication() -> float:
	return cout_unitaire(mesurer(moteur, vehicule), minf(capacite(int(G.fac)), 2000.0))


## Prix exact, sans abréviation : « 13 940 F ».
func prix(x: float) -> String:
	return "%s %s" % [OutilsBE.nombre(en_monnaie(x)), monnaie(float(G.y)).u]


func en_monnaie(x: float) -> float:
	return x * float(monnaie(float(G.y)).k)


func depuis_monnaie(v: float) -> float:
	return v / float(monnaie(float(G.y)).k)


static func nom_monnaie(y: float) -> String:
	var c := monnaie(y)
	return "euros" if c.u == "€" else ("francs" if c.has("old") else "nouveaux francs")


func cout_etude(met: Dictionary, y: float) -> float:
	var f := echelle(y)
	if a_tech("p_cao"):
		f *= 0.7
	if a_tech("p_plateforme"):
		f *= 0.8
	return (60000.0 + float(met.cost) * 6.0) * val("DEVF", y) * f


static func duree_etude(y: float) -> int:
	return int(OutilsBE.rond(OutilsBE.interp([[1900, 2], [1950, 3], [1970, 4]], y)))


static func cout_recherche(t: Dictionary, y: float) -> float:
	return 150000.0 * val("DEVF", float(t.y)) * float(t.k) * maxf(0.3, 1.0 - (y - float(t.y)) / 30.0) * echelle(y)


static func duree_recherche(t: Dictionary, y: float) -> int:
	return maxi(1, int(OutilsBE.rond((1.0 + float(t.k) * 1.5) * maxf(0.5, 1.0 - (y - float(t.y)) / 30.0))))


static func cout_labo(l: int, y: float) -> float:
	return 300000.0 * val("DEVF", y) * l * echelle(y)


func places_recherche() -> int:
	return int(table("LAB")[int(G.lab)][1])


func plafond_pret() -> float:
	var ca := float((G.hist as Array)[-1].rev) if not (G.hist as Array).is_empty() else 0.0
	return maxf(float(G.startCash) * 0.5, float(G.facInv) * 0.5 + ca * 0.3)


## Vrai si la trésorerie et l'emprunt encore possible couvrent `x`.
func peut_payer(x: float) -> bool:
	return float(G.cash) + plafond_pret() - float(G.debt) >= x


# ═══════════ Mesures et attrait d'un modèle ═══════════

## Accorde les choix de `S`, remplit les réglages laissés sur « automatique » (0 : injecteurs, ralenti, vidange), puis recalcule le
## moteur et la voiture (js/19 render ; une vingtaine de millisecondes).
func calculer() -> void:
	OutilsBE.corriger(S)
	if not G.is_empty():
		EpoquesBE.corriger(S, epoque())
		OutilsBE.corriger(S)
	if not S.injSize or not S.ecuIdle:
		var neuf: bool = not S.injSize
		if neuf and not OutilsBE.vrai(OutilsBE.t("FUEL", S.fuel), "diesel"):
			S.ecuFuel = S.fuel
		var E0 := _moteur_libre()
		if neuf:
			S.injSize = clampf(OutilsBE.rond(E0.injNeed * 1.25 / 10.0) * 10.0, 60.0, 3000.0)
		if not S.ecuIdle:
			S.ecuIdle = E0.idle0
	moteur = MoteurBE.new(S)
	if not S.oilInt:
		S.oilInt = moteur.oilRec
		moteur = MoteurBE.new(S)
	vehicule = VehiculeBE.new(S, moteur)


## Ce que le marché retient d'une voiture (js/21 measure).
func mesurer(E: MoteurBE, C: VehiculeBE) -> Dictionary:
	var s := C.S
	var graves: Dictionary = table("DEFECTS")
	var defauts := []
	var dw := 0.0
	for k: Dictionary in C.controles:
		if k.lv == "crit" and graves.has(k.t) and not (k.t == "Freinage" and not G.is_empty() and int(G.y) < 1955):
			defauts.append(k.t)
			dw += float(graves[k.t])
	var aero := 1.0 if not G.is_empty() and a_tech("p_soufflerie") else 0.0
	return {"P": E.peakP, "T": E.peakT, "v": C.vmax * (1.0 + 0.02 * aero), "t100": C.temps.get("t100"), "mix": float(C.conso.mix) * (1.0 - 0.03 * aero), "comf": C.comfort, "saf": C.safety, "rel": E.rel,
		"prest": C.prest, "pract": C.pract, "off": C.off, "hand": C.handling, "cost": C.cost, "mass": C.mass, "body": s.body, "fit": bool(C.fit.ok), "emis": bool(E.emis), "style": s.style, "cat": s.cat,
		"di": s.fuelSys == "di" or s.fuelSys == "dual", "abs": bool(s.abs), "esp": bool(s.esp), "passive": s.passive, "defects": defauts, "dw": dw, "L": E.L, "cfg": E.c.lab,
		"diesel": OutilsBE.vrai(OutilsBE.t("FUEL", s.fuel), "diesel")}


func cout_unitaire(m: Dictionary, par_an: float) -> float:
	var vf := clampf(1.25 - 0.075 * log(maxf(par_an, 10.0)) / log(10.0), 0.8, 1.25)
	return float(m.cost) * _f_production() * vf * echelle(date()) * MarketingBE.f_cout(self)


static func _ln(x: float) -> float:
	return log(clampf(x, 0.25, 2.5))


static func _q(v: float, r: float) -> float:
	return (v + 15.0) / (r + 15.0)


## Attrait d'un modèle pour une clientèle : 1 = voiture moyenne de l'époque (js/21 appeal).
static func attrait(m: Dictionary, seg: Dictionary, y: float, prix: float) -> float:
	var w: Dictionary = seg.w
	var l := 0.0
	if w.has("P"):
		l += float(w.P) * _ln(float(m.P) / (repere("P", y) * float(seg.sp)))
	if w.has("V"):
		l += float(w.V) * _ln(float(m.v) / (repere("V", y) * float(seg.sv)))
	if w.has("comf"):
		l += float(w.comf) * _ln(_q(float(m.comf), repere("comf", y)))
	if w.has("rel"):
		l += float(w.rel) * _ln(_q(float(m.rel), 85.0))
	if w.has("saf"):
		l += float(w.saf) * val("SAF_IMP", y) * _ln(_q(float(m.saf), repere("saf", y)))
	if w.has("eco"):
		l += float(w.eco) * val("ECO_IMP", y) * _ln(repere("cons", y) / float(m.mix))
	if w.has("hand"):
		l += float(w.hand) * _ln(_q(float(m.hand), repere("hand", y)))
	if w.has("prest"):
		l += float(w.prest) * _ln(_q(float(m.prest), repere("prest", y) * (1.7 if seg.k == "Grand tourisme" else 1.0)))
	if w.has("pract"):
		l += float(w.pract) * _ln(_q(float(m.pract), 55.0))
	if w.has("off"):
		l += float(w.off) * _ln(_q(float(m.off), 50.0))
	l += float(seg.el) * log(clampf(prix_repere(y, seg) / prix, 0.25, float(seg.pmax)))
	l -= 0.12 * float(m.dw)
	if m.style:
		l += float((table("STY_W") as Dictionary).get(seg.k, 1.0)) * log(f_style(m.style, y))
	return exp(l)


static func affinite(seg: Dictionary, caisse: String, y: float) -> float:
	if y < 1945.0 and caisse == "roadster":
		if seg.k == "Citadine":
			return 0.8
		if seg.k == "Familiale":
			return 0.5
	return float(OutilsBE.t("FIT", seg.k).get(caisse, 0.0))


## Mode : le style le plus récent plaît, les anciens se démodent.
static func f_style(st: Variant, y: float) -> float:
	var d := OutilsBE.t("STYLE", st)
	if d.is_empty():
		return 1.0
	var av: Array = (table("STY_ORDER") as Array).filter(func(k: String) -> bool: return float(OutilsBE.t("STYLE", k).y) <= y)
	var i := av.find(st)
	if i < 0:
		return 1.0
	var pas := av.size() - 1 - i
	if pas == 0:
		return 1.14 if y - float(d.y) < 4.0 else 1.08
	return 1.0 if pas == 1 else maxf(0.65, 1.0 - 0.12 * (pas - 1))


static func f_reputation(rep: float) -> float:
	return 0.7 + 0.6 * rep / 100.0


func age(m: Dictionary) -> float:
	return date() - (float(m.ly) if OutilsBE.vrai(m, "ly") else float(m.y))


func f_age(m: Dictionary) -> float:
	var a := MarcheDurBE.age(self, age(m))
	return 1.1 if a < 1.0 else (1.1 - 0.06 * a if a < 8.0 else maxf(0.1, 0.62 - 0.045 * (a - 8.0)))


## La voiture `m` respecte-t-elle la norme `r` ? (fonctions `ok` de js/21 REGS, reconnues par leur année)
static func conforme(r: Dictionary, m: Dictionary) -> bool:
	match int(r.y):
		1970:
			return m.passive != "min"
		1992:
			return bool(m.diesel) or bool(m.emis)
		1996:
			return not m.diesel or (m.cat != "none" if m.cat else bool(m.emis))
		2004:
			return bool(m.abs)
		2009:
			return not m.diesel or m.cat == "gpf"
		2011:
			return bool(m.esp)
		2017:
			return bool(m.diesel) or not m.di or m.cat == "gpf"
	return true


## Première norme non respectée : {n, need, ry}, ou {} (js/21 regBan).
static func interdiction(m: Dictionary, y: float, neuf: bool) -> Dictionary:
	for r: Dictionary in table("REGS"):
		var an := float(r.y if neuf else r.ya)
		if y >= an and not conforme(r, m):
			return {"n": r.n, "need": r.need, "ry": an}
	return {}


func f_presse(m: Dictionary) -> float:
	var cf := CompetitionBE.f_demande(self, m)
	if not OutilsBE.vrai(m, "press"):
		return cf
	return cf * (1.0 + clampf((float(m.press.avg) - 12.0) / 8.0, -1.0, 1.0) * 0.25 * maxf(0.0, 1.0 - age(m) / 3.0))


## Clientèle que ce modèle vise le mieux.
static func meilleure_clientele(m: Dictionary, y: float) -> Dictionary:
	var b: Dictionary = table("SEGS")[0]
	var bv := -1.0
	for s: Dictionary in table("SEGS"):
		var v := attrait(m.met, s, y, float(m.price)) * affinite(s, m.met.body, y)
		if v > bv:
			bv = v
			b = s
	return b


## Demande annuelle de chaque modèle : [{tot, seg: {clientèle: voitures}}] (js/21 demand).
func demande(modeles: Array, y: float) -> Array:
	var vol := volume(y)
	var sh := parts_segments(y)
	var n := val("NCOMP", y) * (1.3 if G.diff == "dur" else (0.8 if G.diff == "fac" else 1.0))
	var out := modeles.map(func(_m: Dictionary) -> Dictionary: return {"tot": 0.0, "seg": {}})
	var rivaux := RivauxBE.en_vente(self, y)
	for r: Dictionary in rivaux:
		r.dem = 0.0
	var fixes := []   # coefficient de chaque modèle, indépendant de la clientèle
	for m: Dictionary in modeles:
		fixes.append(0.0 if not interdiction(m.met, y, not OutilsBE.vrai(m, "st")).is_empty() else f_reputation(float(G.rep)) * (float(m.age) if m.get("age") != null else f_age(m)) * f_presse(m))
	var segs: Array = table("SEGS")
	for i in segs.size():
		var seg: Dictionary = segs[i]
		var a2 := []
		var sa := 0.0
		for j in modeles.size():
			var x := attrait(modeles[j].met, seg, y, float(modeles[j].price)) * float(fixes[j]) if float(fixes[j]) != 0.0 else 0.0
			a2.append(x * x)
			sa += x * x
		var r2 := []
		var rf := []
		var sr := 0.0
		var stf := 0.0
		for r: Dictionary in rivaux:
			var x := attrait(r.met, seg, y, float(r.price)) * float(r.mult)
			var f := affinite(seg, r.met.body, y)
			r2.append(x * x)
			rf.append(f)
			sr += f * x * x
			stf += f
		var somme := sa + sr + (maxf(n * 0.35, n - stf) if not rivaux.is_empty() else n)
		for j in rivaux.size():
			rivaux[j].dem = float(rivaux[j].dem) + vol * float(sh[i]) * float(rf[j]) * float(r2[j]) / somme
		for j in modeles.size():
			var d := vol * float(sh[i]) * affinite(seg, modeles[j].met.body, y) * float(a2[j]) / somme
			out[j].seg[seg.k] = d
			out[j].tot = float(out[j].tot) + d
	return MarcheDurBE.demande(self, MarketingBE.demande(self, modeles, out, y), y)


# ═══════════ Presse ═══════════

func _essai_presse(m: Dictionary) -> void:
	var y := date()
	var mt: Dictionary = m.met
	var seg := meilleure_clientele(m, y)
	var c := func(x: float) -> float: return clampf(x, -1.0, 1.0)
	var q := func(v: float, r: float) -> float: return log(_q(v, r))
	var sc := {"P": c.call(log(float(mt.P) / (repere("P", y) * float(seg.sp))) * 1.4), "V": c.call(log(float(mt.v) / (repere("V", y) * float(seg.sv))) * 2.0), "comf": c.call(q.call(float(mt.comf), repere("comf", y)) * 2.0),
		"rel": c.call(q.call(float(mt.rel), 85.0) * 3.0), "saf": c.call(q.call(float(mt.saf), repere("saf", y)) * 2.0) * minf(1.0, val("SAF_IMP", y)), "eco": c.call(log(repere("cons", y) / float(mt.mix)) * 2.0) * minf(1.0, val("ECO_IMP", y)),
		"hand": c.call(q.call(float(mt.hand), repere("hand", y)) * 2.0), "pract": c.call(q.call(float(mt.pract), 55.0) * 1.5), "prest": c.call(q.call(float(mt.prest), repere("prest", y)) * 1.5),
		"prix": c.call(log(prix_repere(y, seg) / float(m.price)) * 1.6), "style": c.call(log(f_style(mt.style, y)) * 5.0)}
	var pr := argent(float(m.price))
	var an := int(G.y)
	var st := str(OutilsBE.t("STYLE", mt.style).get("n", "")).to_lower()
	var ch := OutilsBE.nombre(float(mt.P))
	var kmh := OutilsBE.nombre(float(mt.v))
	var conso := OutilsBE.nombre(float(mt.mix), 1)
	var ph := {
		"P": ["un moteur vigoureux : %s ch, c'est beaucoup en %d" % [ch, an], "un moteur poussif : %s ch, c'est peu pour l'époque" % ch],
		"V": ["elle file à %s km/h, une vitesse remarquable" % kmh, "plafonnant à %s km/h, elle se fait dépasser" % kmh],
		"comf": ["un confort de premier ordre", "un confort spartiate"],
		"rel": ["une mécanique qui inspire confiance", "une fiabilité qui inquiète"],
		"saf": ["une sécurité au meilleur niveau", "une protection des occupants en retard"],
		"eco": ["une sobriété appréciable (%s l/100 km)" % conso, "un appétit d'ogre (%s l/100 km)" % conso],
		"hand": ["une tenue de route précise", "un comportement routier approximatif"],
		"pract": ["un habitacle et un coffre bien pensés", "une habitabilité comptée"],
		"prest": ["une présentation flatteuse", "une finition qui manque d'éclat"],
		"prix": ["un prix de %s très bien placé" % pr, "%s, c'est cher pour ce qu'elle offre" % pr],
		"style": ["une ligne %sdans l'air du temps" % (st + " " if st != "" else ""), "un style %sdéjà démodé" % ("« " + st + " » " if st != "" else "")],
	}
	var mags: Array = (table("MAGS") as Array).filter(func(g: Array) -> bool: return an >= int(g[1]) and an <= int(g[2]))
	for i in range(mags.size() - 1, 0, -1):
		var j := int(hasard() * (i + 1))
		var x: Variant = mags[i]
		mags[i] = mags[j]
		mags[j] = x
	var liste := []
	var tot := 0.0
	for g: Array in mags.slice(0, 3):
		var w := OutilsBE.t("MAG_W", g[3])
		var s0 := 0.0
		var wt := 0.0
		var r := []
		for k: String in w:
			s0 += float(w[k]) * float(sc[k])
			wt += float(w[k])
			r.append([k, float(w[k]) * float(sc[k])])
		s0 /= wt
		var note := clampf(OutilsBE.rond((12.0 + 16.0 * s0 - 2.5 * float(mt.dw) + (hasard() * 2.0 - 1.0)) * 2.0) / 2.0, 3.0, 19.5)
		OutilsBE.trier(r, func(a: Array, b: Array) -> float: return float(b[1]) - float(a[1]))
		var plus: String = ph[r[0][0]][0] if float(r[0][1]) > 0.01 else ""
		var moins: String = ph[r[-1][0]][1] if float(r[-1][1]) < -0.01 else ""
		var txt := ""
		if plus != "":
			txt = OutilsBE.majuscule(plus) + (", mais %s." % moins if moins != "" else ", et rien de vraiment fâcheux.")
		else:
			txt = "Peu d'arguments, et %s." % moins if moins != "" else "Dans la moyenne de sa catégorie sur tous les points."
		if float(mt.dw) > 0.0:
			txt += " Notre voiture d'essai a connu des ennuis (%s)." % ", ".join(mt.defects).to_lower()
		txt += " " + ("Une référence." if note >= 16.0 else ("Un bon achat." if note >= 13.0 else ("Correcte, sans plus." if note >= 10.0 else "À éviter.")))
		var pour := r.filter(func(x: Array) -> bool: return float(x[1]) > 0.01).slice(0, 3).map(func(x: Array) -> String: return ph[x[0]][0])
		var contre := r.filter(func(x: Array) -> bool: return float(x[1]) < -0.01)
		contre.reverse()
		contre = contre.slice(0, 3).map(func(x: Array) -> String: return ph[x[0]][1])
		liste.append({"mag": g[0], "note": note, "txt": txt, "pros": pour, "cons": contre, "bias": g[3]})
		tot += note
	var moy := tot / maxf(1.0, liste.size())
	m.press = {"avg": moy, "list": liste, "y": G.y, "q": G.q, "seg": seg.n}
	G.rep = clampf(float(G.rep) + (moy - 12.0) * 0.6, 0.0, 100.0)
	var best := {}
	for x: Dictionary in liste:
		if best.is_empty() or float(x.note) > float(best.note):
			best = x
	nouvelle_presse("La presse essaie « %s » : %s/20" % [m.name, OutilsBE.nombre(moy, 1)], "%s (%s/20) : « %s »" % [best.mag, OutilsBE.nombre(float(best.note), 1), best.txt] if not best.is_empty() else "",
		"good" if moy >= 13.0 else ("info" if moy >= 10.0 else "warn"))


## Ajoute une actualité (js/21 news) ; genres : info, good, warn, crit, hist, tech.
func nouvelle_presse(titre: String, texte: String, genre := "info") -> void:
	(G.news as Array).push_front({"y": G.y, "q": G.q, "t": titre, "d": texte, "k": genre})
	if (G.news as Array).size() > 80:
		(G.news as Array).resize(80)


# ═══════════ Partie ═══════════

## Nouvelle entreprise (js/21 newGame) : o = {y, diff: "fac" | "nor" | "dur", co}.
func nouvelle(o: Dictionary) -> void:
	var y := int(o.y)
	var departs: Dictionary = table("START")
	var st: Dictionary = departs.get(str(y), departs["1900"])
	var diff := str(o.get("diff", "nor"))
	var m := 1.8 if diff == "fac" else (0.6 if diff == "dur" else 1.0)
	var cash := float(st.cash) * m * echelle(y)
	G = {"v": 1, "co": str(o.get("co", "Automobiles Nouvelles")), "y": y, "q": 0, "start": y, "diff": diff, "cash": cash, "startCash": cash, "lab": 0, "resL": [], "debt": 0.0, "rep": 40.0 if diff == "fac" else 30.0,
		"fac": int(st.fac), "facInv": 0.0, "build": null, "labBuild": null, "techs": [], "models": [], "hist": [], "news": [], "acc": {"rev": 0.0, "cost": 0.0, "units": 0.0, "profit": 0.0}, "negQ": 0, "over": false,
		"mid": 1, "spd": 1.0, "qt": 0.0}
	for t: Array in table("TECHS"):
		if float(t[3]) <= y - 4:
			G.techs.append(t[0])
	for l in range(1, int(G.fac) + 1):
		G.facInv = float(G.facInv) + cout_usine(l, y)
	_conception_depart("Type A")
	EpoquesBE.corriger(S, epoque())
	nouvelle_presse("Fondation %s" % OutilsBE.de(str(G.co)), "%s · %s Première étape : concevez votre première voiture depuis le quartier général." % [st.n, st.d], "good")


func _conception_depart(nom: String) -> void:
	moteur_neuf()
	usure.pannes = {}
	S.clear()
	S.merge((table("DEF") as Dictionary).duplicate(true), true)
	if int(G.y) >= 1950:
		var berline: Dictionary = table("PRESETS").berline.s
		S.merge((table("ERA_BASE") as Dictionary).duplicate(true), true)
		S.merge((table("FIRST_CAR") as Dictionary).duplicate(true), true)
		S.merge((table("DEF") as Dictionary).duplicate(true), true)
		S.merge(berline.duplicate(true), true)
	else:
		S.merge((table("ERA_BASE") as Dictionary).duplicate(true), true)
		S.merge((table("FIRST_CAR") as Dictionary).duplicate(true), true)
	S.merge({"preset": "", "name": nom, "injSize": 0.0, "ecuIdle": 0.0, "oilInt": 0.0}, true)


## Le moteur de `S` sans limite d'injecteurs ni de ralenti.
func _moteur_libre() -> MoteurBE:
	var essai := S.duplicate(true)
	essai.merge({"injSize": 1e6, "ecuIdle": 0.0, "fuelPress": 3.0}, true)
	return MoteurBE.new(essai)


## Projet de départ : baisse la compression jusqu'à supprimer le cliquetis (js/22 tuneSafe).
func _sans_cliquetis() -> void:
	for n in 16:
		var E := _moteur_libre()
		if not E.knock > 0.0 or float(S.cr) <= 7.5 or E.dz:
			break
		S.cr = OutilsBE.rond((float(S.cr) - 0.5) * 10.0) / 10.0


## Marque fondée depuis la carrière de mécanicien (js/42 startConstructor) : o = {co, y, cash, debt, fac, rep}.
func fonder(o: Dictionary) -> void:
	var y := clampi(int(o.y), 1900, 2030)
	nouvelle({"y": y, "diff": "nor", "co": o.get("co", "Automobiles Nouvelles")})
	# le web ne connaît que cinq années de départ : une marque fondée en 2026 lisait « Les pionniers… Tout reste à inventer »
	var st: Dictionary = table("START")[(table("START") as Dictionary).keys().filter(func(k: String) -> bool: return int(k) <= y).back()]
	G.news[0].d = "%s · %s Première étape : concevez votre première voiture depuis le quartier général." % [st.n, st.d]
	if o.has("cash"):
		G.cash = float(o.cash)
		G.startCash = maxf(float(o.cash), float(G.startCash))
	if int(o.get("fac", 0)) > int(G.fac):
		G.fac = mini(int(o.fac), (table("FAC") as Array).size() - 1)
		G.facInv = 0.0
		for l in range(1, int(G.fac) + 1):
			G.facInv = float(G.facInv) + cout_usine(l, y)
	if o.has("rep"):
		G.rep = clampf(float(o.rep), 0.0, 100.0)
	G.debt = float(o.get("debt", 0.0))
	accorder()
	calculer()
	MarketingBE.etat(self)
	CompetitionBE.etat(self)


## Accorde la conception de départ : choix cohérents, époque, pas de cliquetis.
func accorder() -> void:
	OutilsBE.corriger(S)
	EpoquesBE.corriger(S, epoque())
	_sans_cliquetis()


## Commence une conception guidée (js/22 startWiz), à partir d'un modèle existant ou de zéro.
func concevoir(modele: Dictionary = {}) -> void:
	if modele.is_empty():
		_conception_depart("Modèle %d" % ((G.models as Array).size() + 1))
	else:
		charger_conception(modele.snap)
		S.name = "%s II" % modele.name
	EpoquesBE.corriger(S, epoque())
	OutilsBE.corriger(S)
	EpoquesBE.corriger(S, epoque())
	if modele.is_empty():
		_sans_cliquetis()
	calculer()
	# la voiture proposée au départ doit pouvoir se vendre : celle de 2026 n'avait pas le filtre à particules obligatoire
	if modele.is_empty() and str(interdiction(mesurer(moteur, vehicule), float(G.y), true).get("need", "")) == "filtre à particules":
		S.cat = "gpf"
		EpoquesBE.corriger(S, epoque())
		calculer()
	G.wiz = {"max": 0}


## La voiture proposée au joueur : celle de `concevoir`, qui passe ses sept étapes sans rien y changer. De 1954 à 1959, l'époque impose des
## flancs hauts et la roue dépassait de 2 mm : l'étape des trains roulants restait fermée. (À part : `concevoir` reste celui du web, comparé au chiffre près.)
func proposer() -> void:
	concevoir()
	while float(S.rim) * 25.4 + 2.0 * float(S.tireW) * float(S.profile) / 100.0 > float(table("BODY")[S.body].tireMax) and float(S.tireW) > 125.0:
		S.tireW = float(S.tireW) - 5.0
	calculer()


## Part d'une voiture dessinée avant la fondation, au bureau d'études libre : ce qui n'est pas encore permis (année, recherche) est remplacé par
## ce que l'époque connaît de plus proche. Renvoie ce qui a changé : [« Carrosserie, « Châssis » : Monocoque carbone → Monocoque acier », …].
## Ni le budget ni les prix n'en dépendent.
func concevoir_dessin(dessin: Dictionary) -> Array:
	charger_conception(dessin)
	var avant: Dictionary = S.duplicate(true)
	EpoquesBE.corriger(S, epoque())
	OutilsBE.corriger(S)
	EpoquesBE.corriger(S, epoque())
	_sans_cliquetis()
	G.wiz = {"max": 0}
	G.dessin_repris = true
	calculer()
	var l := []
	for k: String in avant:
		var reg := ConseilBE.reglage(k)
		if reg.is_empty() or avant[k] == S[k]:
			continue
		var it: Dictionary = reg.it
		var a := ConseilBE._nom_valeur(it, avant[k], moteur)
		var b := ConseilBE._nom_valeur(it, S[k], moteur)
		if a != b:
			l.append("%s, « %s » : %s → %s" % [reg.onglet, ConceptionBE.libelle(it, S) if str(it.type) == "range" else str(it.l), a, b])
	return l


## Le prototype repart avec un moteur neuf : autre voiture ou autre moteur. Un simple réglage ne répare rien.
func moteur_neuf() -> void:
	usure.dmg = {}
	usure.casse = {}


## Reprend une conception enregistrée : seules les clés connues, du bon type (js/22 loadDesign).
func charger_conception(o: Dictionary) -> void:
	moteur_neuf()
	usure.pannes = {}
	var def: Dictionary = table("DEF")
	S = def.duplicate(true)
	for k: String in def:
		var v: Variant = o.get(k)
		if v != null and (typeof(v) == typeof(def[k]) or (v is int and def[k] is float) or (v is float and def[k] is int)):
			S[k] = v


## Lance le développement de la conception en cours ; renvoie la raison d'un refus, ou "" (js/21 launchModel).
func lancer_modele(nom: String, prix: float) -> String:
	calculer()
	var met := mesurer(moteur, vehicule)
	var y := date()
	var dc := cout_etude(met, y)
	if not met.fit:
		return "Le moteur ne rentre pas dans la caisse."
	var ban := interdiction(met, float(G.y), true)
	if not ban.is_empty():
		return "Homologation refusée : %s." % ban.n
	if not peut_payer(dc):
		return "Trésorerie insuffisante pour développer ce modèle."
	G.cash = float(G.cash) - dc
	var m := {"id": int(G.mid), "name": nom if nom != "" else str(S.name) if S.name else "Modèle", "y": G.y, "q": G.q, "price": OutilsBE.rond(prix / 10.0) * 10.0, "snap": S.duplicate(true), "met": met, "st": "dev", "devLeft": duree_etude(y), "dev": dc,
		"sold": 0.0, "rev": 0.0, "profit": 0.0, "last": null}
	G.mid = int(G.mid) + 1
	(G.models as Array).append(m)
	nouvelle_presse("Développement lancé : %s" % m.name, "Coût d'étude et d'outillage %s. Sortie prévue dans %d trimestre%s." % [argent(dc), m.devLeft, "s" if m.devLeft > 1 else ""])
	couvrir()
	return ""


## La banque comble une trésorerie négative dans la limite du plafond (js/21 coverCash).
func couvrir() -> void:
	if float(G.cash) < 0.0:
		var b := minf(plafond_pret() - float(G.debt), -float(G.cash))
		if b > 0.0:
			G.debt = float(G.debt) + b
			G.cash = float(G.cash) + b
			nouvelle_presse("Découvert couvert par la banque", "Emprunt automatique de %s." % argent(b), "warn")


## Pas d'emprunt et de remboursement proposés par la banque.
func pas_pret() -> float:
	return maxf(1e4, pow(10.0, floor(log(maxf(plafond_pret(), 1e4)) / log(10.0) + 1e-12)) / 2.0)


func emprunter() -> bool:
	var pas := pas_pret()
	if float(G.debt) + pas > plafond_pret():
		return false
	G.debt = float(G.debt) + pas
	G.cash = float(G.cash) + pas
	return true


func rembourser() -> bool:
	var x := minf(float(G.debt), pas_pret())
	if x <= 0.0 or float(G.cash) < x:
		return false
	G.debt = float(G.debt) - x
	G.cash = float(G.cash) - x
	return true


func en_vente() -> Array:
	return (G.models as Array).filter(func(m: Dictionary) -> bool: return m.st == "prod")


func modele(id: Variant) -> Dictionary:
	for m: Dictionary in G.models:
		if id != null and int(m.id) == int(id):
			return m
	return {}


## Arrête définitivement la production d'un modèle.
func arreter(m: Dictionary) -> void:
	m.st = "stop"
	nouvelle_presse("Fin de production : %s" % m.name, "%s exemplaires vendus." % OutilsBE.nombre(float(m.sold)))


# ═══════════ Un trimestre (js/21 nextQuarter) ═══════════

func trimestre() -> void:
	if G.is_empty() or G.over:
		return
	var y := date()
	for r: Dictionary in G.resL:
		r.left = int(r.left) - 1
		if r.left <= 0:
			var t := OutilsBE.t("TECH", r.id)
			(G.techs as Array).append(t.id)
			nouvelle_presse("Recherche terminée : %s" % t.n, str(t.d), "good")
	G.resL = (G.resL as Array).filter(func(r: Dictionary) -> bool: return int(r.left) > 0)
	if G.get("labBuild") != null:
		G.labBuild.left = int(G.labBuild.left) - 1
		if G.labBuild.left <= 0:
			G.lab = int(G.labBuild.l)
			nouvelle_presse("%s ouvert" % table("LAB")[G.lab][0], "%d recherches peuvent maintenant avancer en même temps." % int(table("LAB")[G.lab][1]), "good")
			G.labBuild = null
	if G.build != null:
		G.build.left = int(G.build.left) - 1
		if G.build.left <= 0:
			G.fac = int(G.build.l)
			nouvelle_presse("%s en service" % table("FAC")[G.fac][0], "Capacité : %s voitures par an." % OutilsBE.nombre(capacite(G.fac)), "good")
			G.build = null
	for m: Dictionary in G.models:
		if m.st == "dev":
			m.devLeft = int(m.devLeft) - 1
			if m.devLeft <= 0:
				m.st = "prod"
				m.ly = date()
				nouvelle_presse("Lancement commercial : %s" % m.name, "Prix de vente %s." % argent(float(m.price)), "good")
				_essai_presse(m)
				(G.get_or_add("pendingNews", []) as Array).append(m.id)
	for m: Dictionary in G.models:
		if m.st == "prod":
			var b := interdiction(m.met, float(G.y), false)
			if not b.is_empty():
				m.st = "stop"
				nouvelle_presse("%s retiré du marché" % m.name, "%s. Il faudrait : %s." % [b.n, b.need], "crit")
	for m: Dictionary in G.models:
		if m.st == "prod" and not OutilsBE.vrai(m, "oldWarn") and age(m) >= 10.0:
			m.oldWarn = 1
			nouvelle_presse("%s accuse son âge" % m.name, "Dix ans après sa sortie, ce modèle se démode : ses ventes vont chuter d'année en année. Il est temps de préparer son remplaçant.", "warn")
	CompetitionBE.trimestre(self)
	_ventes(y)
	MarketingBE.apres_trimestre(self)
	couvrir()
	if float(G.cash) < 0.0:
		G.negQ = int(G.negQ) + 1
		if G.negQ >= 2:
			G.over = true
			nouvelle_presse("Faillite", "%s ne peut plus payer ses fournisseurs. La société est liquidée." % G.co, "crit")
			return
		nouvelle_presse("Trésorerie négative", "La banque refuse d'avancer plus. Sans redressement le trimestre prochain, c'est la faillite.", "crit")
	else:
		G.negQ = 0
	RivauxBE.trimestre(self, y)
	MarcheDurBE.prevenir(self)
	G.q = int(G.q) + 1
	if G.q > 3:
		_nouvel_an()


func _ventes(y: float) -> void:
	var prod := en_vente()
	var cap := capacite(int(G.fac)) / 4.0 * MarketingBE.f_capacite(self)
	var rev := 0.0
	var cout := 0.0
	var unites := 0.0
	if not prod.is_empty():
		var d := demande(prod, y).map(func(x: Dictionary) -> float: return float(x.tot) / 4.0)
		var tot := 0.0
		for x: float in d:
			tot += x
		var k := cap / tot if tot > cap else 1.0
		for i in prod.size():
			var m: Dictionary = prod[i]
			var u := floorf(float(d[i]) * k + hasard() * 0.999)
			var uc := cout_unitaire(m.met, maxf(u * 4.0, 1.0))
			var dw := float(m.met.dw)
			var war := uc * 0.04 * dw
			var r := u * float(m.price)
			var c := u * (uc + war)
			m.last = {"u": u, "dem": d[i], "uc": uc, "war": war, "r": r, "c": c, "lim": k < 1.0}
			m.sold = float(m.sold) + u
			m.rev = float(m.rev) + r
			m.profit = float(m.profit) + r - c
			rev += r
			cout += c
			unites += u
			# réputation : qualité perçue et défauts
			var ql := log(clampf((float(m.met.rel) + 15.0) / 100.0, 0.3, 2.0)) * 40.0 + log(clampf((float(m.met.comf) + 15.0) / (repere("comf", y) + 15.0), 0.3, 2.0)) * 30.0 - 14.0 * dw
			var but := clampf(50.0 + ql + (minf(15.0, log(1.0 + float(m.sold)) / log(10.0) * 3.0) if u > 0.0 else 0.0), 0.0, 100.0)
			var poids := clampf(u / maxf(cap, 1.0), 0.0, 1.0) * 0.12 + 0.02
			G.rep = clampf(float(G.rep) + (but - float(G.rep)) * poids, 0.0, 100.0)
	for m: Dictionary in G.models:
		if m.st != "prod":
			m.last = null
	var charges := MarcheDurBE.charges(self, int(G.fac), y) / 4.0
	var frais := MarcheDurBE.frais(self, rev)
	var interets := float(G.debt) * 0.06 / 4.0
	var profit := rev - cout - charges - interets - frais
	G.cash = float(G.cash) + profit
	G.acc.rev = float(G.acc.rev) + rev
	G.acc.cost = float(G.acc.cost) + cout + charges + interets + frais
	G.acc.units = float(G.acc.units) + unites
	G.acc.profit = float(G.acc.profit) + profit
	G.lastQ = {"rev": rev, "cost": cout, "upk": charges, "int": interets, "profit": profit, "units": unites, "cap": cap * 4.0}
	if frais > 0.0:
		G.lastQ.frais = frais


func _nouvel_an() -> void:
	(G.hist as Array).append({"y": G.y, "rev": G.acc.rev, "profit": G.acc.profit, "units": G.acc.units, "cash": G.cash, "rep": G.rep})
	var benefice := float(G.acc.profit)
	G.acc = {"rev": 0.0, "cost": 0.0, "units": 0.0, "profit": 0.0}
	G.q = 0
	G.y = int(G.y) + 1
	var an := int(G.y)
	if cloture.is_valid():
		cloture.call(an - 1, benefice)
	for h: Array in table("HIST"):
		if int(h[0]) == an:
			nouvelle_presse(h[1], h[2], "hist")
	for st: Dictionary in (table("STYLE") as Dictionary).values():
		if int(st.y) == an:
			nouvelle_presse("Nouvelle mode : %s" % st.n, "%s Les modèles au style le plus récent séduisent davantage ; les plus anciens se démodent." % st.d, "tech")
	var eq := []
	for nom: String in ["BUMPER", "LIGHTS", "MIRROR"]:
		for x: Dictionary in (table(nom) as Dictionary).values():
			if int(x.y) == an:
				eq.append(str(x.n).to_lower())
	if not eq.is_empty():
		nouvelle_presse("Nouveaux équipements de carrosserie", "Disponibles dès maintenant : %s." % ", ".join(eq), "tech")
	var nt: Array = (table("TECHS") as Array).filter(func(t: Array) -> bool: return int(t[3]) == an).map(func(t: Array) -> String: return t[2])
	if not nt.is_empty():
		var s := "s" if nt.size() > 1 else ""
		nouvelle_presse("Nouveauté%s technique%s %d" % [s, s, an], "Désormais possible à rechercher : %s." % ", ".join(nt), "tech")
	for r: Dictionary in table("REGS"):
		if int(r.y) == an + 1:
			nouvelle_presse("Nouvelle norme l'an prochain", "%s : obligatoire pour les nouveaux modèles à partir de %d, pour toutes les voitures vendues à partir de %d. Il faudra : %s." % [r.n, int(r.y), int(r.ya), r.need], "warn")
		if int(r.ya) == an + 1 and int(r.ya) != int(r.y):
			nouvelle_presse("Norme : dernière année de tolérance", "%s. À partir de %d, les modèles non conformes seront retirés de la vente." % [r.n, int(r.ya)], "warn")


# ═══════════ Investissements : raison d'un refus, ou "" ═══════════

const PAUVRE := "Trésorerie insuffisante."

func agrandir_labo() -> String:
	var l := int(G.lab) + 1
	if l >= (table("LAB") as Array).size() or G.get("labBuild") != null:
		return "Aucun agrandissement possible."
	var c := cout_labo(l, date())
	if not peut_payer(c):
		return PAUVRE
	G.cash = float(G.cash) - c
	G.labBuild = {"l": l, "left": 2}
	nouvelle_presse("Construction : %s" % table("LAB")[l][0], "Investissement %s, ouverture dans 2 trimestres." % argent(c))
	couvrir()
	return ""


func rechercher(id: String) -> String:
	var t := OutilsBE.t("TECH", id)
	if t.is_empty() or (G.resL as Array).size() >= places_recherche() or (G.resL as Array).any(func(r: Dictionary) -> bool: return r.id == id) or a_tech(id) or float(t.y) > float(G.y):
		return "Recherche impossible."
	var c := cout_recherche(t, date())
	if not peut_payer(c):
		return PAUVRE
	G.cash = float(G.cash) - c
	var n := duree_recherche(t, date())
	(G.resL as Array).append({"id": id, "left": n, "tot": n, "cost": c})
	couvrir()
	return ""


func agrandir_usine() -> String:
	var l := int(G.fac) + 1
	if l >= (table("FAC") as Array).size() or G.build != null:
		return "Aucun agrandissement possible."
	var c := cout_usine(l, date())
	if not peut_payer(c):
		return PAUVRE
	G.cash = float(G.cash) - c
	G.facInv = float(G.facInv) + c
	G.build = {"l": l, "left": 3}
	nouvelle_presse("Construction : %s" % table("FAC")[l][0], "Investissement %s, mise en service dans 3 trimestres." % argent(c))
	couvrir()
	return ""


# ═══════════ Sauvegarde ═══════════

func ecrire() -> Dictionary:
	if G.is_empty():
		return {}
	var d: Dictionary = Sauvegarde.copie(G)
	d.design = Sauvegarde.copie(S)
	return d


## Partie du menu principal, avec son propre fichier (ConstructeurBE, LibreBE) ; sinon la marque vit dans la partie du mécanicien.
func a_part() -> bool:
	return false


func enregistrer() -> void:
	pass


## Reprend une partie enregistrée (les nombres relus en JSON redeviennent des entiers là où il le faut).
func lire(d: Dictionary) -> void:
	G = {}
	if d.is_empty() or int(d.get("v", 0)) != 1:
		return
	G = d.duplicate(true)
	for k: String in ["y", "q", "start", "lab", "fac", "negQ", "mid"]:
		G[k] = int(G[k])
	charger_conception(G.get("design", {}))
	G.erase("design")
