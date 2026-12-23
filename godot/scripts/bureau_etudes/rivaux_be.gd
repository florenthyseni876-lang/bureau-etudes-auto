class_name RivauxBE
extends RefCounted
## Constructeurs rivaux imaginaires (portage de js/29-concurrents.js, vérifié à l'identique) : ils occupent une partie du marché,
## renouvellent leurs modèles, naissent et font faillite. État dans `e.G.riv`. Fonctions statiques sur une EntrepriseBE.

static func _bruit(e: EntrepriseBE, s: float) -> float:
	return 1.0 + (e.hasard() + e.hasard() + e.hasard() - 1.5) * s


static func clientele(k: String) -> Dictionary:
	for s: Dictionary in OutilsBE.table("SEGS"):
		if s.k == k:
			return s
	return {}


static func rang(n: int) -> String:
	return "1ᵉʳ" if n == 1 else "%dᵉ" % n


static func _caisse(e: EntrepriseBE, k: String, y: float) -> String:
	var r := e.hasard()
	match k:
		"Citadine":
			return "roadster" if y < 1945.0 else ("citadine" if y < 1965.0 or r < 0.7 else "compacte")
		"Familiale":
			return "roadster" if y < 1930.0 else ("break" if r < 0.3 and y > 1950.0 else ("suv" if y > 1995.0 and r < 0.55 else "berline"))
		"Sportive":
			return "roadster" if y < 1945.0 else ("supercar" if y > 1965.0 and r < 0.2 else ("roadster" if r < 0.3 else "coupe"))
		"Grand tourisme":
			return "berline" if y < 1945.0 else ("suv" if y > 1995.0 and r < 0.35 else ("coupe" if r < 0.4 else "berline"))
	if y < 1975.0:
		return "break" if y < 1920.0 else "pickup"
	return "pickup" if r < 0.3 else "suv"


static func _style(e: EntrepriseBE, y: float) -> Variant:
	var av: Array = (OutilsBE.table("STY_ORDER") as Array).filter(func(k: String) -> bool: return float(OutilsBE.t("STYLE", k).y) <= y)
	if av.is_empty():
		return null
	return av[maxi(0, av.size() - 1 - (1 if e.hasard() < 0.3 else 0))]


static func _nom_modele(e: EntrepriseBE, r: Dictionary, avant: Dictionary) -> Dictionary:
	var pris := {}
	for x: Dictionary in e.G.riv.list:
		if x.alive:
			for m: Dictionary in x.models:
				pris[m.name] = true
	if not avant.is_empty() and e.hasard() < 0.5:
		var base: String = avant.line
		var g := int(avant.gen) + 1
		var romains: Array = OutilsBE.table("ROMAN")
		if g < romains.size() and not pris.has("%s %s" % [base, romains[g]]):
			return {"name": "%s %s" % [base, romains[g]], "line": base, "gen": g}
	var noms: Dictionary = OutilsBE.table("RIV_NOMS")
	var libres: Array = (noms.get(r.pr, noms.FR) as Array).filter(func(n: String) -> bool: return not pris.has(n) and not pris.has(n + " II"))
	var nom: String = e.au_hasard(libres) if not libres.is_empty() else "Modèle %d" % int(e.G.riv.mid)
	return {"name": nom, "line": nom, "gen": 1}


## Un modèle d'époque, tiré des attentes de l'année et de la qualité du constructeur (js/29 rivMake ; même ordre des tirages).
static func _fabriquer(e: EntrepriseBE, r: Dictionary, sk: String, y: float, avant: Dictionary = {}) -> Dictionary:
	var seg := clientele(sk)
	var k := float(r.q)
	var pos := OutilsBE.t("RIV_POS", r.pos)
	var gt := sk == "Grand tourisme"
	var p0 := EntrepriseBE.repere("P", y) * float(seg.sp)
	var p := p0 * pow(k, 1.6) * _bruit(e, 0.2) * (1.1 if r.pos == "sport" and sk == "Sportive" else 1.0)
	var ra := p / p0
	var met := {}
	met.P = OutilsBE.rond(p)
	met.v = OutilsBE.rond(EntrepriseBE.repere("V", y) * float(seg.sv) * pow(ra, 0.5) * _bruit(e, 0.06))
	met.comf = OutilsBE.rond(EntrepriseBE.repere("comf", y) * k * (1.12 if gt else 1.0) * _bruit(e, 0.14))
	met.rel = OutilsBE.rond(clampf(85.0 * (1.0 + (k - 1.0) * 0.9) * _bruit(e, 0.06), 45.0, 98.0))
	met.saf = OutilsBE.rond(EntrepriseBE.repere("saf", y) * k * _bruit(e, 0.14))
	met.hand = OutilsBE.rond(EntrepriseBE.repere("hand", y) * k * (1.12 if sk == "Sportive" else 1.0) * _bruit(e, 0.14))
	met.mix = OutilsBE.rond(EntrepriseBE.repere("cons", y) / k * pow(ra, 0.4) * _bruit(e, 0.1) * 10.0) / 10.0
	met.prest = OutilsBE.rond(EntrepriseBE.repere("prest", y) * (1.7 if gt else 1.0) * k * (1.1 if r.pos == "lux" else 1.0) * _bruit(e, 0.14))
	met.pract = OutilsBE.rond(55.0 * k * (1.1 if sk == "Familiale" or sk == "Tout-terrain" else 1.0) * _bruit(e, 0.14))
	met.off = OutilsBE.rond(50.0 * (1.3 if sk == "Tout-terrain" else 0.7) * k * _bruit(e, 0.14))
	met.dw = 0.0
	met.body = _caisse(e, sk, y)
	met.style = _style(e, y)
	met.merge({"passive": "std", "emis": true, "abs": true, "esp": true, "cat": "gpf", "diesel": false, "di": false})
	var agg := float(r.agg)
	var prix := OutilsBE.rond(EntrepriseBE.prix_repere(y, seg) * (float(pos.pm) if pos.segs[0] == sk else 1.0) * (1.0 + 0.7 * (k - 1.0)) * _bruit(e, 0.12) * (1.0 - 0.06 * agg) / 10.0) * 10.0
	var vie := OutilsBE.interp([[1900, 9], [1940, 8], [1970, 7], [2020, 6]], y) * (0.8 + e.hasard() * 0.5) * (1.15 - 0.3 * agg)
	var nm := _nom_modele(e, r, avant)
	var id := int(e.G.riv.mid)
	e.G.riv.mid = id + 1
	return {"id": id, "name": nm.name, "line": nm.line, "gen": nm.gen, "seg": sk, "y": y, "ly": y, "price": prix, "met": met, "due": y + vie, "u": 0.0, "lu": 0.0, "yu": 0.0, "dem": 0.0, "mult": 1.0}


static func _fonder(e: EntrepriseBE, x: Dictionary, y: float, au_depart: bool) -> Dictionary:
	var riv: Dictionary = e.G.riv
	var q := float(x.q)
	var r := {"id": int(riv.rid), "name": x.n, "cn": x.cn, "pr": x.pr, "y0": int(x.y0) if au_depart else int(y), "pos": x.pos, "agg": float(x.agg), "q": q, "rep": clampf(45.0 + (q - 1.0) * 120.0 + e.hasard() * 12.0, 15.0, 85.0),
		"cash": null, "cap": 0.0, "alive": true, "negQ": 0, "models": [], "acc": 0.0, "ly": 0.0, "yn": 0.0, "fn": -9}
	riv.rid = int(riv.rid) + 1
	var nb := 1
	if y >= 1930.0 and e.hasard() < 0.6:
		nb += 1
	if y >= 1970.0 and e.hasard() < 0.5:
		nb += 1
	var choix: Array = OutilsBE.t("RIV_POS", x.pos).segs
	for i in nb:
		var sk: String = choix[0] if i == 0 else e.au_hasard(choix)
		if i > 0 and (r.models as Array).any(func(m: Dictionary) -> bool: return m.seg == sk):
			continue
		var yl := y - e.hasard() * 7.0 if au_depart else y
		var m := _fabriquer(e, r, sk, yl)
		if not au_depart:
			m.ly = e.date()
			m.y = m.ly
		(r.models as Array).append(m)
	(riv.list as Array).append(r)
	return r


## Rivaux inventés pour remplacer ceux qui disparaissent.
static func _inventer(e: EntrepriseBE, y: float) -> Dictionary:
	var gen: Dictionary = OutilsBE.table("RIV_GEN")
	var pr: String = e.au_hasard(gen.keys().filter(func(k: String) -> bool: return k != "JP" or y >= 1950.0))
	var g: Array = gen[pr]
	var n := ""
	for essai in 12:
		n = str(e.au_hasard(g[0])) + str(e.au_hasard(g[1]))
		n = OutilsBE.majuscule(n)
		if not (e.G.riv.list as Array).any(func(x: Dictionary) -> bool: return str(x.name).contains(n)):
			break
	var pos: String = e.au_hasard(["pop", "pop", "lux", "sport", "util"])
	return {"n": "Automobiles " + n, "cn": g[2], "pr": pr, "y0": int(y), "pos": pos, "agg": 0.3 + e.hasard() * 0.6, "q": 0.9 + e.hasard() * 0.18}


static func preparer(e: EntrepriseBE) -> Dictionary:
	if e.G.get("riv") != null and int(e.G.riv.get("v", 0)) == 1:
		return e.G.riv
	var y := e.date()
	e.G.riv = {"v": 1, "mid": 1, "rid": 1, "list": [], "dead": [], "fd": [], "lyY": 0, "pl": 0.0}
	var rivaux: Array = OutilsBE.table("RIVALS")
	for i in rivaux.size():
		if float(rivaux[i].y0) <= y:
			e.G.riv.fd.append(i)
			_fonder(e, rivaux[i], y, true)
	return e.G.riv


static func vivants(e: EntrepriseBE) -> Array:
	return (preparer(e).list as Array).filter(func(r: Dictionary) -> bool: return r.alive)


## Modèles rivaux en vente, avec leur coefficient de réputation et d'âge.
static func en_vente(e: EntrepriseBE, _y: float) -> Array:
	var out := []
	for r: Dictionary in vivants(e):
		var rf := EntrepriseBE.f_reputation(float(r.rep))
		for m: Dictionary in r.models:
			m.mult = rf * e.f_age(m)
			out.append(m)
	return out


static func _charges(r: Dictionary, y: float) -> float:
	return float(r.cap) * EntrepriseBE.prix_repere(y, clientele(OutilsBE.t("RIV_POS", r.pos).segs[0])) * 0.09 * maxf(0.35, EntrepriseBE.annee_perturbee(y))


static func _nouveau_modele(e: EntrepriseBE, r: Dictionary, y: float, avant: Dictionary, sk := "") -> void:
	var m := _fabriquer(e, r, sk if sk != "" else str(avant.seg), e.date(), avant)
	m.ly = e.date()
	m.y = m.ly
	if avant.is_empty():
		(r.models as Array).append(m)
	else:
		for i in (r.models as Array).size():
			if int(r.models[i].id) == int(avant.id):
				r.models[i] = m
	if r.cash != null:
		r.cash = float(r.cash) - _charges(r, y) * 0.8
	var seg := clientele(m.seg)
	var grand: bool = EntrepriseBE.attrait(m.met, seg, y, float(m.price)) >= 1.3 or (m.seg == "Sportive" and float(m.met.P) >= 1.35 * EntrepriseBE.repere("P", y) * float(seg.sp))
	if grand and int(e.G.y) - int(r.fn) >= 2:
		r.fn = int(e.G.y)
		e.nouvelle_presse("%s dévoile la %s" % [r.name, m.name], "Clientèle %s · %s ch · %s km/h · %s. Un modèle qui compte face à vos voitures." % [str(seg.n).to_lower(), OutilsBE.nombre(m.met.P), OutilsBE.nombre(m.met.v), e.argent(m.price)])


## Un trimestre de vie des rivaux (js/29 rivQuarter).
static func trimestre(e: EntrepriseBE, y: float) -> void:
	var riv := preparer(e)
	if int(e.G.q) == 0:
		var connus: Array = OutilsBE.table("RIVALS")
		var fondes: Array = riv.fd.map(func(i: Variant) -> int: return int(i))
		for i in connus.size():
			if int(connus[i].y0) <= int(e.G.y) and not fondes.has(i):
				riv.fd.append(i)
				_annoncer(e, _fonder(e, connus[i], e.date(), false))
		var but := int(OutilsBE.rond(OutilsBE.interp([[1900, 5], [1920, 9], [1950, 10], [1990, 10], [2020, 9]], float(e.G.y))))
		if vivants(e).size() < but and e.hasard() < 0.4:
			_annoncer(e, _fonder(e, _inventer(e, e.date()), e.date(), false))
	e.demande(e.en_vente(), y)
	var vol := EntrepriseBE.volume(y)
	for r: Dictionary in vivants(e):
		_vivre(e, riv, r, y, vol)
	if int(e.G.q) == 3:
		riv.lyY = int(e.G.y)
		riv.pl = e.G.acc.units


static func _annoncer(e: EntrepriseBE, r: Dictionary) -> void:
	e.nouvelle_presse("Nouveau constructeur : %s" % r.name, "%s · %s. Un nouvel acteur arrive sur le marché." % [r.cn, OutilsBE.t("RIV_POS", r.pos).n])


static func _vivre(e: EntrepriseBE, riv: Dictionary, r: Dictionary, y: float, vol: float) -> void:
	var tot := 0.0
	for m: Dictionary in r.models:
		tot += float(m.dem) / 4.0
	if float(r.cap) == 0.0:
		r.cap = maxf(20.0, tot * 4.0 * 1.2)
	if r.cash == null:
		r.cash = _charges(r, y) * 2.0
	var cq := float(r.cap) / 4.0
	var k := cq / maxf(tot, 1e-9) if tot > cq else 1.0
	var fixe := _charges(r, y)
	var rev := 0.0
	var u4 := 0.0
	for m: Dictionary in r.models:
		var u := maxf(0.0, OutilsBE.rond(float(m.dem) / 4.0 * k * (0.93 + e.hasard() * 0.14)))
		m.lu = u
		m.u = float(m.u) + u
		rev += u * float(m.price)
		u4 += u
	r.acc = float(r.acc) + u4
	r.lu = u4
	var part := u4 * 4.0 / vol if vol > 0.0 else 0.0
	var marge := clampf(0.2 + 0.35 * (float(r.q) - 1.0) - 0.05 * float(r.agg) - 0.09 * clampf(1.0 - part / 0.02, 0.0, 1.0) + float(r.yn), -0.1, 0.32)
	var profit := rev * marge - fixe / 4.0
	r.cash = clampf(float(r.cash) + profit, -fixe * 5.0, fixe * 5.0)
	if tot > cq * 0.92 and float(r.cash) > 0.0:
		r.cap = float(r.cap) * 1.04
	elif tot < cq * 0.6:
		r.cap = float(r.cap) * 0.97
	var ap := 0.0
	var w := 0.0
	for m: Dictionary in r.models:
		ap += EntrepriseBE.attrait(m.met, clientele(m.seg), y, float(m.price)) * float(m.mult) * float(m.dem)
		w += float(m.dem)
	var moy := ap / w if w > 0.0 else 0.6
	var but := clampf(45.0 + 32.0 * log(clampf(moy, 0.3, 3.0)) + (4.0 if profit > 0.0 else -6.0), 5.0, 95.0)
	r.rep = clampf(float(r.rep) + (but - float(r.rep)) * 0.06, 0.0, 100.0)
	if float(r.cash) < -fixe * 0.4 and float(r.cap) > 0.0:
		if EntrepriseBE.annee_perturbee(y) < 0.6:
			r.cash = maxf(float(r.cash), -fixe * 0.4)
			r.negQ = mini(int(r.negQ), 2)
		r.negQ = int(r.negQ) + 1
		if r.negQ >= 3:
			r.alive = false
			r.end = int(e.G.y)
			(riv.dead as Array).append({"n": r.name, "y0": r.y0, "end": r.end})
			if (riv.dead as Array).size() > 14:
				(riv.dead as Array).pop_front()
			var pays: String = "américain" if r.cn == "États-Unis" else ("britannique" if r.cn == "Royaume-Uni" else "de " + str(r.cn).to_lower())
			e.nouvelle_presse("Faillite de %s" % r.name, "Le constructeur %s met la clé sous la porte. Sa clientèle se tourne vers d'autres marques." % pays, "warn")
			return
	else:
		r.negQ = 0
	if float(r.cash) > -fixe:
		for m: Dictionary in (r.models as Array).duplicate():
			if e.date() >= float(m.due):
				_nouveau_modele(e, r, y, m)
	if int(e.G.q) == 3:
		r.ly = r.acc
		r.acc = 0.0
		r.yn = (e.hasard() - 0.5) * 0.07 * (0.5 + float(r.agg))
		r.q = clampf(float(r.q) + (0.004 if float(r.cash) > fixe else -0.004) + (e.hasard() - 0.5) * 0.006, 0.82, 1.2)
		for m: Dictionary in r.models:
			m.yu = m.u
			m.u = 0.0
		var mx := 1 if y < 1930.0 else (2 if y < 1970.0 else 3)
		if (r.models as Array).size() < mx and float(r.cash) > fixe * 1.5 and e.hasard() < 0.25:
			var libres: Array = (OutilsBE.t("RIV_POS", r.pos).segs as Array).filter(func(s: String) -> bool: return not (r.models as Array).any(func(m: Dictionary) -> bool: return m.seg == s))
			if not libres.is_empty():
				_nouveau_modele(e, r, y, {}, e.au_hasard(libres))


## Classement des constructeurs (js/29 rivStats) : {rows: [{me?, r?, name, u, models, rank, share}], last, vol, tot, others}.
static func classement(e: EntrepriseBE) -> Dictionary:
	var riv := preparer(e)
	var passe := int(riv.lyY) == int(e.G.y) - 1
	var vol := EntrepriseBE.volume(float(e.G.y) - 1.0) if passe else EntrepriseBE.volume(e.date())
	var l := [{"me": 1, "name": e.G.co, "u": float(riv.pl if passe else e.G.acc.units), "models": e.en_vente()}]
	for r: Dictionary in vivants(e):
		l.append({"r": r, "name": r.name, "u": float(r.ly if passe else r.acc), "models": r.models})
	OutilsBE.trier(l, func(a: Dictionary, b: Dictionary) -> float: return float(b.u) - float(a.u))
	var tot := 0.0
	for i in l.size():
		l[i].rank = i + 1
		l[i].share = float(l[i].u) / vol if vol > 0.0 else 0.0
		tot += float(l[i].u)
	return {"rows": l, "last": passe, "vol": vol, "tot": tot, "others": maxf(0.0, 1.0 - tot / maxf(vol, 1.0))}


## Rival qui dépasse le joueur chez sa clientèle principale : {t, d}, ou {} (js/29 rivTodo).
static func a_faire(e: EntrepriseBE) -> Dictionary:
	var y := e.date()
	var par := {}
	for m: Dictionary in e.en_vente():
		if m.last != null and float(m.last.u) > 0.0:
			var s: String = EntrepriseBE.meilleure_clientele(m, y).k
			par[s] = float(par.get(s, 0.0)) + float(m.last.u)
	if par.is_empty():
		return {}
	var cle := ""
	for s: String in par:
		if cle == "" or float(par[s]) > float(par[cle]):
			cle = s
	var best := {}
	var marque := {}
	for r: Dictionary in vivants(e):
		for m: Dictionary in r.models:
			if m.seg == cle and float(m.lu) > float(par[cle]) * 1.2 and (best.is_empty() or float(m.lu) > float(best.lu)):
				best = m
				marque = r
	if best.is_empty():
		return {}
	return {"t": "%s vous dépasse chez la clientèle %s" % [marque.name, str(clientele(cle).n).to_lower()],
		"d": "Sa %s (%s ch, %s) s'est vendue à %s exemplaires ce trimestre, contre %s pour vos modèles de cette clientèle. Améliorez ou renouvelez votre offre." % [best.name, OutilsBE.nombre(best.met.P), e.argent(best.price), OutilsBE.nombre(best.lu), OutilsBE.nombre(par[cle])]}
