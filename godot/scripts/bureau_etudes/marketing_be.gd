class_name MarketingBE
extends RefCounted
## Marketing, réseau de vente, salons et événements (portage de js/31-marketing.js, vérifié à l'identique). État dans `e.G.mk`.
## Fonctions statiques sur une EntrepriseBE.
##
## Événement en attente : `decision(e)` = {t, d, def, opts: [{l, s}]} ou {} ; `decider(e, i)` applique le choix.

static func etat(e: EntrepriseBE) -> Dictionary:
	var G := e.G
	if not G.get("mk") is Dictionary:
		G.mk = {}
	var m: Dictionary = G.mk
	if m.get("N") == null:
		m.N = clampf(12.0 + float(G.rep) * 0.25, 0.0, 100.0)
	for x: Array in [["ch", {}], ["fx", []], ["log", []], ["salon", {}], ["target", 0], ["pend", null], ["fleet", null]]:
		if not m.has(x[0]):
			m[x[0]] = x[1]
	if m.get("net") == null:
		var besoin := 0.8 * EntrepriseBE.capacite(int(G.fac))
		var reseau: Array = OutilsBE.table("MK_NET")
		var l := 0
		while l < reseau.size() - 1 and float(reseau[l]) * _par_point(float(G.y)) < besoin:
			l += 1
		m.net = l
	return m


static func _par_point(y: float) -> float:
	return OutilsBE.interp([[1900, 12], [1920, 30], [1950, 60], [1980, 150], [2020, 300]], y)


## Trimestre à partir duquel compte un effet décidé maintenant.
static func _base(e: EntrepriseBE) -> int:
	return e.trimestre_absolu() + (1 if e._reglage else 0)


static func _ca_repere(e: EntrepriseBE) -> float:   # mkRq
	var lq: Variant = e.G.get("lastQ")
	return maxf(float(lq.rev) if lq != null else 0.0, 0.03 * float(e.G.startCash))


## Budget de référence d'une campagne (js/31 mkB).
static func budget(e: EntrepriseBE) -> float:
	return 0.03 * _ca_repere(e)


static func _net(x: float) -> float:
	return maxf(100.0, OutilsBE.arrondi_net(x))


static func _effet(e: EntrepriseBE, k: String) -> float:
	var f := 1.0
	if e.G.get("mk") is Dictionary:
		for x: Dictionary in e.G.mk.get("fx", []):
			if x.k == k and e.trimestre_absolu() <= int(x.until):
				f *= float(x.v)
	return f


static func f_capacite(e: EntrepriseBE) -> float:
	return _effet(e, "cap")


static func f_cout(e: EntrepriseBE) -> float:
	return _effet(e, "cost")


static func _ajouter(e: EntrepriseBE, k: String, v: float, n: int) -> void:
	(etat(e).fx as Array).append({"k": k, "v": v, "until": _base(e) + n - 1})


## Campagnes de publicité en cours.
static func campagnes(e: EntrepriseBE, y: float) -> Array:
	var ch: Dictionary = etat(e).ch
	return (OutilsBE.table("MK_CH") as Array).filter(func(c: Dictionary) -> bool: return y >= float(c.from) and OutilsBE.vrai(ch, c.k))


static func puissance(c: Dictionary, y: float) -> float:
	return float(c.g) * OutilsBE.interp(c.eff, y)


## Part de chaque clientèle touchée par les campagnes en cours (0 à 1).
static func couverture(e: EntrepriseBE, y: float) -> Array:
	var on := campagnes(e, y)
	var r := []
	for i in (OutilsBE.table("SEGS") as Array).size():
		var a := 0.0
		for c: Dictionary in on:
			a += float(c.reach[i]) * OutilsBE.interp(c.eff, y)
		r.append(clampf(a, 0.0, 1.0))
	return r


static func points_de_vente(e: EntrepriseBE) -> int:
	var l: Array = OutilsBE.table("MK_NET")
	return int(l[clampi(int(etat(e).net), 0, l.size() - 1)])


static func capacite_reseau(e: EntrepriseBE, y: float) -> float:
	return points_de_vente(e) * _par_point(y)


static func charges_reseau(e: EntrepriseBE, y: float) -> float:
	return capacite_reseau(e, y) * EntrepriseBE.prix_repere(y) * 0.008


static func cout_reseau(e: EntrepriseBE, y: float) -> float:
	var l: Array = OutilsBE.table("MK_NET")
	var i := int(etat(e).net)
	return 0.0 if i >= l.size() - 1 else (float(l[i + 1]) - float(l[i])) * _par_point(y) * EntrepriseBE.prix_repere(y) * 0.06


## Ajoute des points de vente ; raison d'un refus, ou "" (js/31 mkClick).
static func agrandir_reseau(e: EntrepriseBE) -> String:
	var c := cout_reseau(e, e.date())
	if c <= 0.0:
		return "Le réseau est au maximum."
	if not e.peut_payer(c):
		return EntrepriseBE.PAUVRE
	e.G.cash = float(e.G.cash) - c
	e.G.mk.net = int(e.G.mk.net) + 1
	e.nouvelle_presse("Réseau agrandi", "%s points de vente (investissement %s)." % [OutilsBE.nombre(points_de_vente(e)), e.argent(c)], "good")
	e.couvrir()
	return ""


## Effet de la notoriété, de la publicité et du réseau sur la demande (js/31 mkDemand).
static func demande(e: EntrepriseBE, modeles: Array, out: Array, y: float) -> Array:
	var m := etat(e)
	var reel: bool = not modeles.is_empty() and modeles[0].get("id") != null
	var cov := couverture(e, y)
	var nf0 := 0.75 + 0.5 * float(m.N) / 100.0
	var qi := e.trimestre_absolu()
	var segs: Array = OutilsBE.table("SEGS")
	var total := 0.0
	for j in modeles.size():
		var md: Dictionary = modeles[j]
		var tot := 0.0
		for i in segs.size():
			var f := nf0 * (1.0 + 0.1 * float(cov[i]))
			if reel:
				if int(m.target) == int(md.id):
					f *= 1.0 + 0.15 * float(cov[i])
				if md.get("salonQ") != null and int(md.salonQ) >= qi:
					f *= 1.06
				if md.get("mkMal") != null and int(md.mkMal.until) >= qi:
					f *= float(md.mkMal.v)
			out[j].seg[segs[i].k] = float(out[j].seg[segs[i].k]) * f
			tot += float(out[j].seg[segs[i].k])
		out[j].tot = tot
		total += tot
	if not reel or total <= 0.0:
		return out
	var l := 1.5 * capacite_reseau(e, y)
	var usine := EntrepriseBE.capacite(int(e.G.fac)) * f_capacite(e)
	var q := capacite_reseau(e, y) / minf(total, usine)
	var bonus := minf(0.12, 0.06 * log(q / 1.25) / log(2.0)) if q > 1.25 else 0.0
	var perte := 1.0 if total <= l else clampf(l / total, 0.55, 1.0)
	m.q = q
	m.loss = 1.0 - minf(total * perte, usine) / minf(total, usine)
	var poids: Dictionary = OutilsBE.table("MK_NETW")
	for j in modeles.size():
		var tot := 0.0
		for s: Dictionary in segs:
			out[j].seg[s.k] = float(out[j].seg[s.k]) * (1.0 + bonus * float(poids.get(s.k, 0.0))) * perte
			tot += float(out[j].seg[s.k])
		out[j].tot = tot
	return out


## Fin de trimestre, après les ventes (js/31 mkAfterQuarter).
static func apres_trimestre(e: EntrepriseBE) -> void:
	e._reglage = true
	_cloturer(e)
	e._reglage = false


static func _cloturer(e: EntrepriseBE) -> void:
	var G := e.G
	var m := etat(e)
	var lq: Dictionary = G.lastQ
	var y := e.date()
	if m.pend != null:
		var d := decision(e)
		_decider(e, int(d.get("def", 0)))
	m.fx = (m.fx as Array).filter(func(x: Dictionary) -> bool: return int(x.until) >= e.trimestre_absolu())
	var b := budget(e)
	var on := campagnes(e, y)
	var pub := 0.0
	var adg := 0.0
	for c: Dictionary in on:
		pub += float(c.c) * b
		adg += puissance(c, y)
	var net := charges_reseau(e, y)
	if m.fleet != null and e.trimestre_absolu() <= int(m.fleet.until):
		var prod := e.en_vente()
		if not prod.is_empty():
			var n := minf(float(m.fleet.n), floorf(maxf(0.0, float(lq.cap) / 4.0 - float(lq.units))))
			if n > 0.0:
				var prix := 0.0
				var moins_cher: Dictionary = prod[0]
				for x: Dictionary in prod:
					prix += float(x.price)
					if float(x.met.cost) < float(moins_cher.met.cost):
						moins_cher = x
				prix = prix / prod.size() * float(m.fleet.disc)
				var gain := n * (prix - e.cout_unitaire(moins_cher.met, maxf(float(lq.units) * 4.0, n * 4.0)))
				lq.rev = float(lq.rev) + n * prix
				lq.units = float(lq.units) + n
				lq.profit = float(lq.profit) + gain
				G.cash = float(G.cash) + gain
				G.acc.rev = float(G.acc.rev) + n * prix
				G.acc.units = float(G.acc.units) + n
				G.acc.profit = float(G.acc.profit) + gain
				m.fleet.done = float(m.fleet.get("done", 0.0)) + n
	elif m.fleet != null:
		e.nouvelle_presse("Contrat de flotte terminé", "%s : %s voitures livrées en tout." % [m.fleet.who, OutilsBE.nombre(float(m.fleet.get("done", 0.0)))])
		m.fleet = null
	var tot := pub + net
	G.cash = float(G.cash) - tot
	lq.profit = float(lq.profit) - tot
	G.acc.cost = float(G.acc.cost) + tot
	G.acc.profit = float(G.acc.profit) - tot
	lq.mk = {"pub": pub, "net": net, "ev": 0.0, "total": tot}
	# notoriété : ventes, publicité, oubli progressif
	var org := 2.0 * clampf(log(1.0 + float(lq.units)) / log(10.0) / 3.0, 0.0, 1.0) * (0.6 + 0.8 * float(G.rep) / 100.0)
	adg = minf(9.0, adg)
	if int(m.target) != 0:
		adg *= 0.8
	var N := float(m.N)
	m.N = clampf(N + (org + adg) * (1.0 - N / 100.0) - 0.04 * N, 0.0, 100.0)
	var nq := (int(G.q) + 1) % 4
	var ny := int(G.y) + (1 if int(G.q) == 3 else 0)
	for s: Dictionary in OutilsBE.table("MK_SALONS"):
		if int(s.q) == nq and ny >= int(s.from):
			e.nouvelle_presse("%s : ouverture ce trimestre" % s.n, "%s Vous pouvez y présenter un modèle depuis la page Marketing (stand : %s)." % [s.d, EntrepriseBE.montant(cout_salon(e, s), ny)])
	_tirer(e)


# ═══════════ Salons ═══════════

static func cout_salon(e: EntrepriseBE, s: Dictionary) -> float:
	return 2.2 * float(s.k) * budget(e)


static func salons_ouverts(e: EntrepriseBE) -> Array:
	return (OutilsBE.table("MK_SALONS") as Array).filter(func(s: Dictionary) -> bool: return int(s.q) == int(e.G.q) and int(e.G.y) >= int(s.from))


static func salon_fait(e: EntrepriseBE, s: Dictionary) -> bool:
	return int((etat(e).salon as Dictionary).get(s.id, 0)) == int(e.G.y)


## Présente un modèle à un salon ; raison d'un refus, ou "" (js/31 mkSalonGo).
static func exposer(e: EntrepriseBE, id: String, mid: Variant) -> String:
	var md := e.modele(mid)
	for s: Dictionary in salons_ouverts(e):
		if s.id == id and not salon_fait(e, s) and not md.is_empty() and md.st == "prod":
			var c := cout_salon(e, s)
			if not e.peut_payer(c):
				return "Trésorerie insuffisante pour le stand."
			var m := etat(e)
			e.G.cash = float(e.G.cash) - c
			m.salon[id] = int(e.G.y)
			m.N = clampf(float(m.N) + 8.0 * float(s.k) * (1.0 - float(m.N) / 130.0), 0.0, 100.0)
			md.salonQ = e.trimestre_absolu() + 3
			e.nouvelle_presse("%s au %s" % [md.name, s.n], "Le stand de %s a attiré la foule (coût %s). Notoriété en hausse, et la %s profite de cet élan pendant un an." % [e.G.co, e.argent(c), md.name], "good")
			e.couvrir()
			return ""
	return "Ce salon n'est pas disponible."


# ═══════════ Événements ═══════════

const EVENEMENTS := ["greve", "acier", "puces", "rappel", "journaliste", "flotte", "incendie", "inflation", "aide"]

static func _poids(id: String, y: int) -> float:
	match id:
		"greve":
			return 0.0 if y < 1906 else (3.0 if (y >= 1936 and y <= 1938) or y == 1968 else 1.0)
		"acier":
			if y >= 2020:
				return 0.3
			return 3.0 if (y >= 1916 and y <= 1922) or (y >= 1945 and y <= 1951) else (2.0 if y >= 1973 and y <= 1975 else 0.4)
		"puces":
			return 0.0 if y < 2020 else (3.0 if y <= 2024 else 0.4)
		"rappel", "journaliste":
			return 0.9
		"flotte":
			return 0.0 if y < 1905 else 1.0
		"incendie":
			return 0.8 if y < 1950 else 0.4
		"inflation":
			return 2.5 if (y >= 1946 and y <= 1950) or (y >= 1968 and y <= 1976) or (y >= 2021 and y <= 2023) else (0.4 if y >= 1920 else 0.0)
	return 2.5 if (y >= 1919 and y <= 1920) or (y >= 1930 and y <= 1934) or (y >= 1946 and y <= 1948) or [1975, 2009, 2010, 2020, 2021].has(y) else (0.3 if y >= 1945 else 0.0)


## Données d'un événement, ou null s'il ne peut pas se produire (fonctions `init` de js/31 EVT).
static func _donnees(e: EntrepriseBE, id: String) -> Variant:
	var rq := _ca_repere(e)
	match id:
		"greve":
			return {"c": _net(0.28 * rq)}
		"rappel":
			var pool := []
			for x: Dictionary in e.en_vente():
				if float(x.sold) > 0.0:
					for i in 1 + int(OutilsBE.rond(3.0 * float(x.met.dw))):
						pool.append(x)
			if pool.is_empty():
				return null
			var md: Dictionary = e.au_hasard(pool)
			return {"mid": md.id, "c": _net(minf(0.04 * float(md.sold) * float(md.price), 1.2 * rq))}
		"journaliste":
			return {"c": _net(0.02 * rq), "pr": clampf(0.2 + float(e.G.rep) / 100.0, 0.2, 0.9)}
		"flotte":
			if e.en_vente().is_empty():
				return null
			var y := int(e.G.y)
			var l := ["une compagnie de taxis"]
			var guerre2 := y >= 1939 and y <= 1945
			if (y >= 1914 and y <= 1918) or guerre2:
				l.append_array(["l'armée", "l'armée"])
			if y >= 1920 and not guerre2:
				l.append("l'administration")
			if y >= 2005:
				l.append("un loueur de voitures d'entreprise")
			return {"who": e.au_hasard(l), "n": maxf(3.0, OutilsBE.rond(0.15 * EntrepriseBE.capacite(int(e.G.fac)) / 4.0)), "disc": 0.85}
		"incendie":
			return {"c": _net(0.35 * rq), "ins": int(e.G.y) >= 1925}
		"aide":
			return {"c": _net(0.35 * rq)}
	return {}


static func _tirer(e: EntrepriseBE) -> void:
	var G := e.G
	var m := etat(e)
	var y := int(G.y)
	if int(m.get("evY", -1)) != y:
		m.evY = y
		m.evN = 0
	if m.pend != null or int(m.evN) >= 3 or e.en_vente().is_empty() or e.trimestre_absolu() < int(G.start) * 4 + 3:
		return
	if e.hasard() > (0.9 if int(m.evN) == 0 and int(G.q) == 3 else 0.42):
		return
	var total := 0.0
	for id: String in EVENEMENTS:
		total += _poids(id, y)
	var t := total * e.hasard()
	var choisi := ""
	for id: String in EVENEMENTS:
		var w := _poids(id, y)
		if w > 0.0:
			t -= w
			if t <= 0.0:
				choisi = id
				break
	if choisi == "":
		return
	var p: Variant = _donnees(e, choisi)
	if p == null:
		return
	m.evN = int(m.evN) + 1
	if choisi == "inflation":
		_ajouter(e, "cost", 1.06, 4)
		e.nouvelle_presse("Inflation des salaires", "Les salaires montent : les voitures coûtent 6 % de plus à fabriquer pendant un an.", "warn")
		return
	if choisi == "aide":
		G.cash = float(G.cash) + float(p.c)
		e.nouvelle_presse("Aide de l'État", "Le gouvernement soutient l'industrie automobile : %s versés à %s." % [e.argent(p.c), G.co], "good")
		return
	m.pend = {"id": choisi, "p": p}
	e.nouvelle_presse("Décision à prendre : %s" % decision(e).t, "Une fenêtre vous propose de choisir.", "warn")


## Décision en attente : {t, d, def, opts: [{l, s}, …]}, ou {} (fonctions `make` de js/31 EVT).
static func decision(e: EntrepriseBE) -> Dictionary:
	if e.G.is_empty() or etat(e).pend == null:
		return {}
	var p: Dictionary = e.G.mk.pend.p
	match str(e.G.mk.pend.id):
		"greve":
			return {"t": "Grève à l'usine", "d": "Les ouvriers cessent le travail et réclament une hausse des salaires.", "def": 1, "opts": [
				{"l": "Céder aux revendications", "s": "Coût immédiat : %s. L'usine reprend tout de suite et le climat social s'apaise." % e.argent(p.c)},
				{"l": "Tenir bon", "s": "Aucun coût immédiat, mais la production tombe à 50 % de la capacité pendant 2 trimestres (ventes perdues si vous en vendiez davantage), les coûts montent de 8 % et la réputation baisse de 3 points."}]}
		"acier":
			return {"t": "Pénurie d'acier", "d": "Les aciéries manquent de matière : les livraisons sont rares et les prix s'envolent.", "def": 0, "opts": [
				{"l": "Acheter au prix fort", "s": "Les coûts de fabrication montent de 15 % pendant 2 trimestres, mais la production continue normalement."},
				{"l": "Attendre les livraisons", "s": "Aucun surcoût, mais la production tombe à 70 % de la capacité pendant 2 trimestres."}]}
		"puces":
			return {"t": "Pénurie de puces électroniques", "d": "Les fabricants de composants ne livrent plus assez : les calculateurs manquent dans toute l'industrie.", "def": 0, "opts": [
				{"l": "Payer pour être servi en priorité", "s": "Les coûts de fabrication montent de 12 % pendant 3 trimestres, mais vos voitures sont terminées à temps."},
				{"l": "Produire moins", "s": "Aucun surcoût, mais la production tombe à 60 % de la capacité pendant 3 trimestres."}]}
		"rappel":
			var nom := str(e.modele(p.mid).get("name", "?"))
			return {"t": "Défaut grave sur la %s" % nom, "d": "Un défaut de fabrication dangereux a été découvert sur la %s. Aucun accident n'est encore signalé." % nom, "def": 0, "opts": [
				{"l": "Rappel volontaire", "s": "Coût : %s. Toutes les voitures sont réparées gratuitement, votre réputation est préservée et la marque passe pour sérieuse." % e.argent(p.c)},
				{"l": "Ne rien dire", "s": "Aucun coût, mais environ une chance sur deux que le défaut éclate au grand jour : scandale, réputation −12, notoriété −8 et ventes de ce modèle −25 % pendant 4 trimestres."}]}
		"journaliste":
			var y := int(e.G.y)
			return {"t": "Visite d'un journaliste" if y < 1930 else ("Un reporter demande à visiter l'usine" if y < 1990 else "Un journaliste prépare un reportage sur votre marque"), "d": "Il veut voir les ateliers et poser ses questions en toute liberté.", "def": 1, "opts": [
				{"l": "Lui ouvrir les portes", "s": "Coût : %s. Environ %s chances sur 100 d'obtenir un article flatteur (notoriété +7, réputation +2) ; sinon critiques (notoriété +2, réputation −3). Plus votre réputation est bonne, plus c'est probable." % [e.argent(p.c), OutilsBE.nombre(float(p.pr) * 100.0)]},
				{"l": "Décliner poliment", "s": "Rien ne change."}]}
		"flotte":
			return {"t": "Contrat de flotte : %s" % p.who, "d": "%s souhaite équiper ses services avec vos voitures." % OutilsBE.majuscule(p.who), "def": 1, "opts": [
				{"l": "Accepter le contrat", "s": "%d voitures par trimestre pendant 4 trimestres, à 85 %% du prix catalogue, livrées seulement si l'usine a de la place. Marge réduite, mais ventes assurées et notoriété +4." % int(p.n)},
				{"l": "Décliner", "s": "Rien ne change."}]}
		"incendie":
			return {"t": "Incendie dans l'atelier", "d": "Un feu s'est déclaré dans un bâtiment de l'usine. Personne n'est blessé, mais des machines sont détruites.", "def": 0, "opts": [
				{"l": "Reconstruire sans attendre", "s": "Coût : %s%s. La production n'est pas interrompue." % [e.argent(float(p.c) * (0.5 if p.ins else 1.0)), " (l'assurance prend la moitié à sa charge)" if p.ins else ""]},
				{"l": "Réparer au plus juste", "s": "Coût : %s. La production tombe à 60 %% de la capacité pendant 2 trimestres." % e.argent(float(p.c) * 0.4)}]}
	return {}


## Le joueur choisit l'option `i` de la décision en attente.
static func decider(e: EntrepriseBE, i: int) -> void:
	_decider(e, i)


static func _decider(e: EntrepriseBE, i: int) -> void:
	var m := etat(e)
	var s := decision(e)
	var pend: Dictionary = m.pend if m.pend != null else {}
	m.pend = null
	if s.is_empty():
		return
	i = i if i >= 0 and i < (s.opts as Array).size() else int(s.def)
	_appliquer(e, str(pend.id), pend.p, i)
	(m.log as Array).push_front({"y": e.G.y, "q": e.G.q, "t": s.t, "c": s.opts[i].l})
	if (m.log as Array).size() > 6:
		(m.log as Array).resize(6)


static func _payer(e: EntrepriseBE, c: float) -> void:
	e.G.cash = float(e.G.cash) - c
	e.couvrir()


static func _changer(e: EntrepriseBE, notoriete: float, reputation: float) -> void:
	var m := etat(e)
	m.N = clampf(float(m.N) + notoriete, 0.0, 100.0)
	e.G.rep = clampf(float(e.G.rep) + reputation, 0.0, 100.0)


static func _appliquer(e: EntrepriseBE, id: String, p: Dictionary, i: int) -> void:
	match [id, i]:
		["greve", 0]:
			_payer(e, p.c)
			_changer(e, 0.0, 1.0)
			e.nouvelle_presse("Grève terminée", "Vous avez accordé les augmentations demandées (%s). L'usine redémarre." % e.argent(p.c))
		["greve", 1]:
			_ajouter(e, "cap", 0.5, 2)
			_ajouter(e, "cost", 1.08, 2)
			_changer(e, 0.0, -3.0)
			e.nouvelle_presse("La grève se durcit", "Vous refusez toute concession : l'usine tourne au ralenti pendant deux trimestres.", "warn")
		["acier", 0]:
			_ajouter(e, "cost", 1.15, 2)
			e.nouvelle_presse("Acier : vous payez le prix fort", "Les voitures reviennent plus cher à fabriquer pendant deux trimestres.")
		["acier", 1]:
			_ajouter(e, "cap", 0.7, 2)
			e.nouvelle_presse("Acier : la production ralentit", "Faute de matière, l'usine tourne à 70 % pendant deux trimestres.", "warn")
		["puces", 0]:
			_ajouter(e, "cost", 1.12, 3)
			e.nouvelle_presse("Puces : fournisseurs payés en priorité", "Surcoût de 12 % pendant trois trimestres.")
		["puces", 1]:
			_ajouter(e, "cap", 0.6, 3)
			e.nouvelle_presse("Puces : production réduite", "L'usine tourne à 60 % pendant trois trimestres.", "warn")
		["rappel", 0]:
			_payer(e, p.c)
			_changer(e, 1.5, 0.0)
			e.nouvelle_presse("Rappel de la %s" % e.modele(p.mid).get("name", "?"), "Vous prenez les devants (%s). Les clients saluent votre honnêteté." % e.argent(p.c), "good")
		["rappel", 1]:
			var md := e.modele(p.mid)
			if e.hasard() < 0.5:
				_changer(e, -8.0, -12.0)
				md.mkMal = {"v": 0.75, "until": _base(e) + 3}
				e.nouvelle_presse("Scandale : la %s" % md.get("name", "?"), "Un accident révèle le défaut que vous aviez tu. La presse est sévère.", "crit")
			else:
				e.nouvelle_presse("La %s : le défaut passe inaperçu" % md.get("name", "?"), "Cette fois, rien n'est révélé. Le risque reste réel.")
		["journaliste", 0]:
			_payer(e, p.c)
			if e.hasard() < float(p.pr):
				_changer(e, 7.0, 2.0)
				e.nouvelle_presse("Article flatteur sur votre marque", "Le journaliste a été séduit par ce qu'il a vu.", "good")
			else:
				_changer(e, 2.0, -3.0)
				e.nouvelle_presse("Article critique sur votre marque", "Le journaliste a surtout retenu les points faibles de l'entreprise.", "warn")
		["flotte", 0]:
			etat(e).fleet = {"until": _base(e) + 3, "n": p.n, "disc": p.disc, "who": p.who, "done": 0.0}
			_changer(e, 4.0, 0.0)
			e.nouvelle_presse("Contrat de flotte signé", "%s commande %d voitures par trimestre pendant un an." % [p.who, int(p.n)], "good")
		["incendie", 0]:
			_payer(e, float(p.c) * (0.5 if p.ins else 1.0))
			e.nouvelle_presse("Atelier reconstruit", "Les machines sont remplacées et la production continue.")
		["incendie", 1]:
			_payer(e, float(p.c) * 0.4)
			_ajouter(e, "cap", 0.6, 2)
			e.nouvelle_presse("Atelier réparé à la hâte", "L'usine tourne à 60 % pendant deux trimestres.", "warn")
