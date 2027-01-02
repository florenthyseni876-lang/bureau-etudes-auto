class_name ProchainEvenementBE
extends RefCounted
## « Jusqu'au prochain événement » (nouveau par rapport au web, voulu par le joueur ; PARITE.md) : les trimestres passent, chacun par les
## vraies règles, et s'arrêtent dès qu'il y a quelque chose à voir ou à décider. La raison est rendue en clair.

const AU_PLUS := 20                     ## trimestres
const BAISSE := 0.85                    ## des meilleures ventes depuis le dernier arrêt
const RESERVE := 2.0                    ## trimestres de pertes que la trésorerie doit pouvoir payer


## Passe les trimestres : {n: trimestres passés, t: titre, d: pourquoi, aussi: titres des autres raisons du même trimestre}.
static func avancer(e: EntrepriseBE) -> Dictionary:
	var ref := _ventes(e)
	var pleine := _pleine(e)
	var rival := _rival(e)
	var modeles := _en_vente(e)
	var n := 0
	while n < AU_PLUS and not e.G.over:
		var derniere: Variant = (e.G.news as Array)[0] if not (e.G.news as Array).is_empty() else null
		e.trimestre()
		n += 1
		var r := _raisons(e, derniere, ref, pleine, rival, modeles)
		if not r.is_empty():
			return {"n": n, "t": r[0][0], "d": r[0][1], "aussi": r.slice(1).map(func(x: Array) -> String: return x[0])}
		ref = maxf(ref, _ventes(e))
		pleine = _pleine(e)              # elle peut redevenir pleine, un concurrent repasser devant : c'est de nouveau à voir
		rival = _rival(e)
	return {"n": n, "t": "%d ans sans rien à signaler" % (AU_PLUS / 4.0), "d": "Le temps s'arrête pour vous laisser regarder vos comptes et le marché.", "aussi": []}


static func _ventes(e: EntrepriseBE) -> float:
	return float((e.G.get("lastQ", {}) as Dictionary).get("units", 0.0))


static func _pleine(e: EntrepriseBE) -> bool:
	return e.en_vente().any(func(m: Dictionary) -> bool: return m.last != null and m.last.lim)


static func _rival(e: EntrepriseBE) -> bool:
	return not RivauxBE.a_faire(e).is_empty()


static func _en_vente(e: EntrepriseBE) -> Array:
	return e.en_vente().map(func(m: Dictionary) -> String: return str(m.id))


## Toutes les raisons de s'arrêter, la plus grave d'abord : [[titre, explication], …].
static func _raisons(e: EntrepriseBE, derniere: Variant, ref: float, pleine: bool, rival: bool, modeles: Array) -> Array:
	var G := e.G
	var r := []
	for x: Dictionary in G.news:
		if is_same(x, derniere):
			break
		if x.k == "crit":
			r.append([x.t, x.d])
	var q: Dictionary = G.get("lastQ", {})
	var perte := -float(q.get("profit", 0.0))
	if perte > 0.0 and float(G.cash) < RESERVE * perte:
		r.append(["L'argent va manquer", "Vous perdez %s par trimestre et il reste %s en trésorerie. Baissez vos dépenses, changez vos prix ou préparez un modèle avant de continuer." % [e.argent(perte), e.argent(G.cash)]])
	var d := MarketingBE.decision(e)
	if not d.is_empty():
		r.append(["Une décision vous attend", str(d.t) + "."])
	if not (CompetitionBE.etat(e).show as Array).is_empty():
		r.append(["Une course est à voir", "Votre voiture engagée a couru ce trimestre."])
	var l := _en_vente(e)
	for m: Dictionary in G.models:
		if str(m.id) in l and not str(m.id) in modeles:
			r.append(["%s est en vente" % m.name, "Son développement est terminé : surveillez ses premières ventes et son prix."])
		if not str(m.id) in l and str(m.id) in modeles and not r.any(func(x: Array) -> bool: return str(m.name) in str(x[0])):
			r.append(["%s n'est plus en vente" % m.name, "Il a quitté votre gamme."])
	if l.is_empty() and not (G.models as Array).any(func(m: Dictionary) -> bool: return m.st == "dev"):
		r.append(["Aucune voiture à vendre", "Rien n'est en vente ni en préparation, et l'usine coûte de l'argent : concevez une voiture."])
	if _pleine(e) and not pleine:
		r.append(["Votre usine tourne à plein", "Des clients repartent sans voiture : agrandissez l'usine ou augmentez vos prix."])
	if not l.is_empty() and ref > 0.0 and _ventes(e) < ref * BAISSE:
		r.append(["Vos ventes baissent", "%s voitures ce trimestre, contre %s au mieux depuis le dernier arrêt." % [OutilsBE.nombre(_ventes(e)), OutilsBE.nombre(ref)]])
	if _rival(e) and not rival:
		var x := RivauxBE.a_faire(e)
		r.append([x.t, x.d])
	return r
