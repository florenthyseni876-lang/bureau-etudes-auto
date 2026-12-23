class_name CompetitionBE
extends RefCounted
## Compétition automobile (portage de js/30-competition.js, vérifié à l'identique) : calendrier d'épreuves selon l'époque, engagements,
## pilotes, simulation, primes et effets sur la réputation et la demande. État dans `e.G.comp`. Fonctions statiques sur une EntrepriseBE.

static func etat(e: EntrepriseBE) -> Dictionary:
	if not e.G.get("comp") is Dictionary:
		e.G.comp = {}
	var c: Dictionary = e.G.comp
	for x: Array in [["ent", {}], ["done", {}], ["pal", []], ["show", []]]:
		if not c.has(x[0]):
			c[x[0]] = x[1]
	return c


## Calendrier d'une année (js/30 calOf) : [{id, key, y, q, mo, j, n, t, fee, pool, date, track}], dans l'ordre des dates.
static func calendrier(y: int) -> Array:
	if (y >= 1915 and y <= 1918) or (y >= 1940 and y <= 1945):
		return []
	var out := []
	var modeles: Array = OutilsBE.table("COMP_TPL")
	for i in modeles.size():
		var tp: Dictionary = modeles[i]
		if y < int(tp.from) or y > int(tp.to):
			continue
		var r := OutilsBE.Suite.new(y * 31 + i)
		var mo := clampi(int(tp.m) + int(OutilsBE.rond((r.suivant() - 0.5) * 1.4)), 1, 12)
		var jr := clampi(int(tp.j) + int(OutilsBE.rond((r.suivant() - 0.5) * 12.0)), 1, 28)
		out.append({"id": "e%d" % i, "key": "%d:e%d" % [y, i], "y": y, "q": floori((mo - 1) / 3.0), "mo": mo, "j": jr, "n": tp.names[(y + i * 3) % (tp.names as Array).size()], "t": tp.t, "fee": float(tp.fee), "pool": float(tp.pool),
			"date": "%d%s %s" % [jr, "er" if jr == 1 else "", OutilsBE.table("COMP_MOIS")[mo - 1]], "track": (i + y) % 5})
	return OutilsBE.trier(out, func(a: Dictionary, b: Dictionary) -> float: return float(int(a.mo) * 40 + int(a.j) - int(b.mo) * 40 - int(b.j)))


static func epreuve(cle: String) -> Dictionary:
	for ev: Dictionary in calendrier(int(cle.get_slice(":", 0))):
		if ev.key == cle:
			return ev
	return {}


static func genre(ev: Dictionary) -> Dictionary:
	return OutilsBE.t("COMP_TYPES", ev.t)


static func _unite(ev: Dictionary) -> float:
	return EntrepriseBE.prix_repere(float(ev.y))


static func droits(ev: Dictionary) -> float:
	return _unite(ev) * float(ev.fee)


static func dotation(ev: Dictionary) -> float:
	return _unite(ev) * float(ev.pool)


## Pilotes disponibles (les mêmes pendant quatre ans) : [{n, t}] du plus jeune espoir au champion.
static func pilotes(y: int) -> Array:
	var r := OutilsBE.Suite.new(int(floor(y / 4.0)) * 977 + 13)
	var prenoms: Array = OutilsBE.table("COMP_PRENOMS")
	var noms: Array = OutilsBE.table("COMP_NOMS")
	var out := []
	var pris := {}
	for i in 5:
		var n := ""
		while n == "" or pris.has(n):
			var p: String = prenoms[int(r.suivant() * prenoms.size())]
			n = p + " " + str(noms[int(r.suivant() * noms.size())])
		pris[n] = true
		out.append({"n": n, "t": OutilsBE.rond((0.2 + 0.75 * pow(r.suivant(), 0.8)) * 100.0) / 100.0})
	return OutilsBE.trier(out, func(a: Dictionary, b: Dictionary) -> float: return float(a.t) - float(b.t))


static func niveau_pilote(t: float) -> String:
	return "Champion" if t >= 0.8 else ("Confirmé" if t >= 0.6 else ("Honnête" if t >= 0.4 else "Jeune espoir"))


static func salaire(p: Dictionary, ev: Dictionary) -> float:
	return droits(ev) * (0.3 + 2.0 * float(p.t) * float(p.t))


static func cout_preparation(l: int, ev: Dictionary) -> float:
	return droits(ev) * float(OutilsBE.table("COMP_PREPS")[l][2])


## Voitures engageables : modèles en production, et le projet en cours s'il a été calculé (js/30 compCars).
static func voitures(e: EntrepriseBE) -> Array:
	var l := e.en_vente().map(func(m: Dictionary) -> Dictionary: return {"id": "m%d" % int(m.id), "name": m.name, "met": m.met, "mid": int(m.id), "proto": false, "cost": 0.0})
	if e.vehicule != null:
		var met := e.mesurer(e.moteur, e.vehicule)
		if met.fit:
			l.append({"id": "p", "name": "Prototype « %s »" % (str(e.S.name) if e.S.name else "Projet"), "met": met, "mid": null, "proto": true, "cost": e.cout_etude(met, e.date()) * 0.08})
	return l


## Valeur de course d'une voiture pour une épreuve : 0 = voiture de série moyenne de l'époque (js/30 compPerf).
static func valeur(met: Dictionary, ty: Dictionary, y: float) -> float:
	var w: Dictionary = ty.w
	var c := func(x: float) -> float: return clampf(x, -0.7, 0.7)
	var t100 := float(met.t100) if OutilsBE.vrai(met, "t100") else 60.0
	t100 = minf(t100, 60.0)
	var s := 0.0
	if w.has("v"):
		s += float(w.v) * c.call(log(float(met.v) / EntrepriseBE.repere("V", y)))
	if w.has("acc"):
		s += float(w.acc) * c.call(log(EntrepriseBE.val("COMP_PAIX", y) / t100))
	if w.has("hand"):
		s += float(w.hand) * c.call(log((float(met.hand) + 15.0) / (EntrepriseBE.repere("hand", y) + 15.0)) * 2.0)
	if w.has("rel"):
		s += float(w.rel) * c.call(log((float(met.rel) + 15.0) / 100.0) * 1.5)
	if w.has("mix"):
		s += float(w.mix) * c.call(log(EntrepriseBE.repere("cons", y) / maxf(1.0, float(met.mix))))
	if w.has("off"):
		s += float(w.off) * c.call(log((float(met.off) + 15.0) / 65.0) * 1.5)
	return s


static func risque_abandon(met: Dictionary, ty: Dictionary, prep: int) -> float:
	var rel := float(met.rel) if float(met.rel) != 0.0 else 50.0
	return clampf((0.04 + 0.5 * maxf(0.0, (85.0 - rel) / 85.0) + 0.07 * float(met.dw)) * float(ty.dur) * (1.0 - 0.12 * prep), 0.02, 0.8)


## Coût total d'un engagement : {fee, sal, prep, proto, tot}.
static func devis(ev: Dictionary, voiture: Dictionary, pilote: Dictionary, prep: int) -> Dictionary:
	var d := {"fee": droits(ev), "sal": salaire(pilote, ev), "prep": cout_preparation(prep, ev), "proto": float(voiture.cost)}
	d.tot = d.fee + d.sal + d.prep + d.proto
	return d


## Engage une voiture ; raison d'un refus, ou "" (js/30 compEnter).
static func engager(e: EntrepriseBE, cle: String, id_voiture: String, nom_pilote: String, prep: int) -> String:
	var c := etat(e)
	var ev := epreuve(cle)
	if ev.is_empty():
		return "Cette épreuve n'existe plus."
	if c.ent.has(cle):
		return "Vous êtes déjà inscrit à cette épreuve."
	if int(ev.y) * 4 + int(ev.q) < e.trimestre_absolu() or c.done.has(cle):
		return "Cette épreuve est déjà passée."
	var autos := voitures(e).filter(func(x: Dictionary) -> bool: return x.id == id_voiture)
	if autos.is_empty():
		return "Choisissez une voiture."
	var pils := pilotes(int(ev.y)).filter(func(p: Dictionary) -> bool: return p.n == nom_pilote)
	if pils.is_empty():
		return "Choisissez un pilote."
	prep = clampi(prep, 0, 3)
	var auto: Dictionary = autos[0]
	var tot: float = devis(ev, auto, pils[0], prep).tot
	if not e.peut_payer(tot):
		return "Trésorerie insuffisante pour cet engagement."
	e.G.cash = float(e.G.cash) - tot
	c.ent[cle] = {"car": id_voiture, "mid": auto.mid, "proto": auto.proto, "name": auto.name, "met": (auto.met as Dictionary).duplicate(true) if auto.proto else null, "pil": pils[0], "prep": prep, "paid": tot}
	e.couvrir()
	return ""


## Se retire d'une épreuve : la moitié de la somme est rendue.
static func retirer(e: EntrepriseBE, cle: String) -> void:
	var c := etat(e)
	if c.ent.has(cle):
		e.G.cash = float(e.G.cash) + float(c.ent[cle].paid) * 0.5
		c.ent.erase(cle)


## Simule une épreuve, avec ou sans le joueur (js/30 compSimulate ; même ordre des tirages).
static func simuler(e: EntrepriseBE, ev: Dictionary, en: Dictionary) -> Dictionary:
	var y := float(ev.y)
	var ty := genre(ev)
	var gs := func() -> float: return (e.hasard() + e.hasard() + e.hasard() - 1.5) / 0.75
	var n := clampi(int(OutilsBE.rond(OutilsBE.interp([[1900, 8], [1930, 11], [1960, 13]], y))) + int(e.hasard() * 3.0) - 1, 7, 14)
	var melange := func(_a: Variant, _b: Variant) -> float: return e.hasard() - 0.5
	var marques := OutilsBE.trier((OutilsBE.table("COMP_BRANDS") as Array).duplicate(), melange)
	var noms := OutilsBE.trier((OutilsBE.table("COMP_NOMS") as Array).duplicate(), melange)
	var cols := OutilsBE.trier((OutilsBE.table("COMP_COLS") as Array).duplicate(), melange)
	var prenoms: Array = OutilsBE.table("COMP_PRENOMS")
	var dur := float(ty.dur)
	var autos := []
	for i in (n - 1 if not en.is_empty() else n):
		var usine := i < 2
		var perf: float = (0.14 if usine else 0.05) + gs.call() * 0.08
		var pilotage := (e.hasard() * 0.7 - 0.25) * 0.3
		var pd := (0.05 + e.hasard() * 0.05) * dur * (0.7 if usine else 1.1)
		var pil: String = e.au_hasard(prenoms)
		autos.append({"n": marques[i % marques.size()], "p": pil + " " + str(noms[i % noms.size()]), "c": cols[i % cols.size()], "me": false, "score": perf + pilotage + gs.call() * 0.07, "pd": pd})
	if not en.is_empty():
		var md := {} if en.proto else e.modele(en.mid)
		var met: Dictionary = en.met if en.proto or md.is_empty() else md.met
		var base := valeur(met, ty, y) + (0.05 if en.proto else 0.0)
		autos.append({"n": e.G.co, "p": en.pil.n, "c": cols[autos.size() % cols.size()], "me": true, "score": base + (float(en.pil.t) - 0.5) * 0.3 + float(OutilsBE.table("COMP_PREPS")[int(en.prep)][3]) + gs.call() * 0.07,
			"pd": risque_abandon(met, ty, int(en.prep)), "defects": met.defects})
	for c: Dictionary in autos:
		c.dnf = null
		if e.hasard() < float(c.pd):
			c.dnf = 0.1 + 0.78 * e.hasard()
			if c.me and not (c.defects as Array).is_empty() and e.hasard() < 0.6:
				c.why = "Panne : " + str(e.au_hasard(c.defects)).to_lower()
			else:
				c.why = e.au_hasard(OutilsBE.table("COMP_WHY"))
			if c.me and OutilsBE.vrai(ty.w, "off") and e.hasard() < 0.3:
				c.why = "Enlisement"
	var fin := OutilsBE.trier(autos.filter(func(c: Dictionary) -> bool: return c.dnf == null), func(a: Dictionary, b: Dictionary) -> float: return float(b.score) - float(a.score))
	var dehors := OutilsBE.trier(autos.filter(func(c: Dictionary) -> bool: return c.dnf != null), func(a: Dictionary, b: Dictionary) -> float: return float(b.dnf) - float(a.dnf))
	var tete := float(fin[0].score) if not fin.is_empty() else 0.0
	var parts: Array = OutilsBE.table("COMP_SHARE")
	var pool := dotation(ev)
	var l := []
	var moi := 0
	for c: Dictionary in fin + dehors:
		var i := l.size()
		var w := e.hasard() * 2.0 * PI
		var wa := 0.02 + e.hasard() * 0.03
		if c.me:
			moi = i + 1
		l.append({"n": c.n, "p": c.p, "c": c.c, "me": c.me, "rank": i + 1, "F": 1.0 - clampf((tete - float(c.score)) * 0.2, 0.0, 0.08) if c.dnf == null else c.dnf, "dnf": c.dnf, "why": c.get("why", ""), "w": w, "wa": wa,
			"prize": pool * float(parts[i]) if c.dnf == null and i < parts.size() else 0.0})
	return {"key": ev.key, "y": ev.y, "q": ev.q, "ev": {"n": ev.n, "t": ev.t, "date": ev.date, "track": ev.track, "L": ty.L, "unit": ty.unit, "vl": ty.vl, "tn": ty.n}, "cars": l, "me": moi, "nTot": l.size(), "fx": null}


## Conséquences d'une course du joueur (js/30 compApply).
static func _appliquer(e: EntrepriseBE, res: Dictionary, en: Dictionary) -> void:
	var c := etat(e)
	var moi: Dictionary = res.cars[int(res.me) - 1]
	var ev := epreuve(res.key)
	var pres := float(genre(ev).pres) if not ev.is_empty() else 1.0
	var fini: bool = moi.dnf == null
	var gagne := fini and int(moi.rank) == 1
	var podium := fini and int(moi.rank) <= 3
	e.G.cash = float(e.G.cash) + float(moi.prize)
	var rep := 0.0
	if gagne:
		rep = 2.5 * pres
	elif podium:
		rep = 1.2 * pres
	elif fini and int(moi.rank) <= int(res.nTot) / 2.0:
		rep = 0.3 * pres
	elif not fini:
		rep = -0.4
	e.G.rep = clampf(float(e.G.rep) + rep, 0.0, 100.0)
	var bonus := 0.0
	var m := {} if en.proto else e.modele(en.mid)
	if not m.is_empty() and podium:
		bonus = (0.1 if gagne else 0.04) * pres
		var actuel := f_demande(e, m) - 1.0
		if bonus > actuel:
			m.cb = {"b": bonus, "t": e.date(), "d": 3.0}
		else:
			bonus = actuel
	res.fx = {"prize": moi.prize, "rep": rep, "bonus": bonus, "model": m.get("name", ""), "paid": en.paid}
	(c.pal as Array).push_front({"y": res.y, "q": res.q, "ev": res.ev.n, "tn": res.ev.tn, "rank": moi.rank, "n": res.nTot, "dnf": not fini, "why": moi.why, "car": en.name, "pil": en.pil.n, "prize": moi.prize, "paid": en.paid, "mid": en.mid, "proto": en.proto})
	if (c.pal as Array).size() > 80:
		(c.pal as Array).resize(80)
	var t := ""
	if not fini:
		t = "Abandon de %s (%s)." % [en.name, str(moi.why).to_lower()]
	elif gagne:
		t = "Victoire de %s avec %s !" % [en.name, en.pil.n]
	else:
		t = "%s termine %de sur %d." % [en.name, int(moi.rank), int(res.nTot)]
	if float(moi.prize) > 0.0:
		t += " Primes : %s." % e.argent(moi.prize)
	if not m.is_empty() and bonus > 0.0 and podium:
		t += " La demande pour %s progresse." % m.name
	e.nouvelle_presse(res.ev.n, t, "good" if gagne else ("warn" if not fini else "info"))
	c.last = res
	(c.show as Array).append(res)


## Épreuves du trimestre qui s'achève (js/30 compQuarter).
static func trimestre(e: EntrepriseBE) -> void:
	var c := etat(e)
	var an := int(e.G.y)
	for ev: Dictionary in calendrier(an):
		if int(ev.q) != int(e.G.q) or c.done.has(ev.key):
			continue
		c.done[ev.key] = 1
		if c.ent.has(ev.key):
			var en: Dictionary = c.ent[ev.key]
			c.ent.erase(ev.key)
			_appliquer(e, simuler(e, ev, en), en)
		elif ev.t == "gp" or ev.t == "endu":
			var res := simuler(e, ev, {})
			var w: Dictionary = res.cars[0]
			var s: Dictionary = res.cars[1]
			e.nouvelle_presse(ev.n, "%s (%s) s'impose devant %s (%s)." % [w.p, w.n, s.p, s.n], "hist")
	for x: Array in [[c.done, 2], [c.ent, 1]]:
		for k: String in (x[0] as Dictionary).keys():
			if int(k.get_slice(":", 0)) < an - int(x[1]):
				(x[0] as Dictionary).erase(k)


## Effet d'une bonne course sur la demande du modèle, qui s'efface en trois ans (js/30 compF).
static func f_demande(e: EntrepriseBE, m: Dictionary) -> float:
	if not OutilsBE.vrai(m, "cb"):
		return 1.0
	return 1.0 + float(m.cb.b) * maxf(0.0, 1.0 - (e.date() - float(m.cb.t)) / float(m.cb.d))


## Une épreuve approche et le joueur n'y est pas inscrit : l'épreuve, ou {}.
static func a_faire(e: EntrepriseBE) -> Dictionary:
	if e.en_vente().is_empty():
		return {}
	var c := etat(e)
	for ev: Dictionary in calendrier(int(e.G.y)):
		if int(ev.q) == int(e.G.q) and not c.done.has(ev.key) and not c.ent.has(ev.key):
			return ev
	return {}
