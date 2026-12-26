extends Node
## Une marque fondée depuis la carrière, trimestre après trimestre, par les vraies règles et sans image : où cela coince, où l'on s'ennuie.
##   outils/fondateur.sh simple|guide|cherche [graine] [réputation 60 à 100] [trimestres] [paye]
## paye : essai d'une règle qui n'est pas dans le jeu : à la fin de chaque année bénéficiaire, le fondateur se verse 10 % du bénéfice (30 % de prélèvement).
## simple : une seule voiture, celle que propose le jeu, puis il attend ; guide : la voiture proposée, puis il fait ce que dit « À faire
## maintenant » (usine, réseau, recherche, publicité) et prépare un nouveau modèle tous les cinq ans ; cherche : pareil, mais il règle ses voitures
## (caisse, moteur, finition, prix) en regardant la demande estimée. Tous corrigent ce que l'homologation refuse.

var e := EntrepriseBE.new()
var style := "guide"
var hasard := RandomNumberGenerator.new()


func _ready() -> void:
	_derouler.call_deferred()


func _derouler() -> void:
	var args := OS.get_cmdline_user_args()
	style = args[0] if args.size() > 0 else "guide"
	var graine := int(args[1]) if args.size() > 1 else 1
	var rep := float(args[2]) if args.size() > 2 else 60.0
	var n := int(args[3]) if args.size() > 3 else 60
	hasard.seed = graine
	seed(graine)
	e.graine = graine * 7919 + 1
	var f: Dictionary = ReglesCarriere.donnees().fondation
	var investisseurs := ReglesAtelier.rond(float(f.investBase) * rep * 0.8 / 1e5) * 1e5
	e.fonder({"co": "Essai", "y": 2026, "cash": float(f.capital) + investisseurs, "debt": 0.0, "fac": int(f.fac), "rep": ReglesAtelier.rond(30.0 + rep * 0.2)})
	print("DEPART %s graine %d : %s, usine %s (%d par an), réputation %.0f" % [style, graine, e.argent(e.G.cash), OutilsBE.table("FAC")[int(e.G.fac)][0], EntrepriseBE.capacite(int(e.G.fac)), e.G.rep])
	var gestes := []
	var creux := 0
	var paye := "paye" in args
	var poche := 0.0
	var versements := []
	var plus_bas := float(e.G.cash)
	for t in n:
		var faits := _jouer()
		var titre := str((e.G.news as Array)[0].t)
		var y := "%s %d" % [EntrepriseBE.TRIMESTRES[int(e.G.q)], int(e.G.y)]
		e.trimestre()
		var nouvelles: Array = []
		for x: Dictionary in e.G.news:
			if str(x.t) == titre:
				break
			nouvelles.append(str(x.t))
		plus_bas = minf(plus_bas, float(e.G.cash))
		if paye and int(e.G.q) == 0 and not e.G.over:
			var an: Dictionary = (e.G.hist as Array)[-1]
			var brut := minf(float(an.profit) * 0.1, float(e.G.cash))
			if float(an.profit) > 0.0 and brut > 0.0:
				e.G.cash = float(e.G.cash) - brut
				poche += brut * 0.7
			versements.append("%d : %s" % [int(an.y), "%.2f M€ net" % (maxf(0.0, brut) * 0.7 / 1e6)])
		var d := MarketingBE.decision(e)
		if not d.is_empty():
			nouvelles.append("DÉCISION " + str(d.t))
			MarketingBE.decider(e, int(d.get("def", 0)))
		e.G.pendingNews = []
		CompetitionBE.etat(e).show = []
		if faits.is_empty() and nouvelles.is_empty():
			creux += 1
		var q: Dictionary = e.G.get("lastQ", {})
		print("TRIM %d %s · %.0f vendues, résultat %s, caisse %s, dette %s, rép %.0f, notoriété %.0f · FAIT %s · NEUF %s" % [t + 1, y, float(q.get("units", 0)), e.argent(float(q.get("profit", 0.0))), e.argent(e.G.cash), e.argent(e.G.debt), e.G.rep,
			float(MarketingBE.etat(e).N), " | ".join(faits) if not faits.is_empty() else "rien", " | ".join(nouvelles) if not nouvelles.is_empty() else "RIEN"])
		gestes.append(faits.size())
		if e.G.over:
			break
	var rang := 0
	for r: Dictionary in RivauxBE.classement(e).rows:
		if r.has("me"):
			rang = int(r.rank)
	if paye:
		print("VERSÉ %.1f M€ net en tout ; %s" % [poche / 1e6, ", ".join(versements)])
	print("CREUX caisse la plus basse %.1f M€" % (plus_bas / 1e6))
	print("FIN;%s;%d;%.0f;trimestres %d;faillite %s;caisse %.1f M;dette %.1f M;rang %d;modèles %d;creux %d;rep %.0f" % [style, graine, rep, gestes.size(), e.G.over, float(e.G.cash) / 1e6, float(e.G.debt) / 1e6, rang, (e.G.models as Array).size(), creux, e.G.rep])
	get_tree().quit()


## Ce qu'il fait ce trimestre.
func _jouer() -> Array:
	var G := e.G
	var faits := []
	var dev := (G.models as Array).filter(func(m: Dictionary) -> bool: return m.st == "dev")
	var prod := e.en_vente()
	if (G.models as Array).is_empty() or (style != "simple" and dev.is_empty() and (prod.is_empty() or prod.all(func(m: Dictionary) -> bool: return e.age(m) >= 5.0 or float(m.last.u if m.last != null else 1.0) == 0.0))):
		faits.append(_nouvelle_voiture())
	if style == "simple":
		return faits
	for m: Dictionary in prod:                # « agrandissez l'usine ou augmentez vos prix »
		if m.last != null and m.last.lim and G.build == null:
			m.price = OutilsBE.rond(float(m.price) * 1.1 / 10.0) * 10.0
			faits.append("prix +10 %")
	if prod.any(func(m: Dictionary) -> bool: return m.last != null and m.last.lim) and G.build == null and float(G.cash) > EntrepriseBE.cout_usine(int(G.fac) + 1, e.date()) * 1.2:
		if e.agrandir_usine() == "":
			faits.append("usine")
	if float(MarketingBE.etat(e).get("loss", 0.0)) > 0.1 and float(G.cash) > MarketingBE.cout_reseau(e, e.date()) * 1.5 and MarketingBE.agrandir_reseau(e) == "":
		faits.append("réseau")
	if not prod.is_empty() and (G.resL as Array).size() < e.places_recherche():
		for t: Array in OutilsBE.table("TECHS"):
			if float(t[3]) <= float(G.y) and not e.a_tech(t[0]) and float(G.cash) > 4.0 * EntrepriseBE.cout_recherche(OutilsBE.t("TECH", t[0]), e.date()):
				if e.rechercher(t[0]) == "":
					faits.append("recherche " + str(t[2]))
				break
	return faits


func _nouvelle_voiture() -> String:
	e.concevoir()
	_homologuer()
	if style == "cherche":
		_regler()
	var prix := ConceptionBE.prix_conseille(e)
	if style == "cherche":
		prix = _meilleur_prix().y
	var d := _demande(prix)
	var defauts := str(e.mesurer(e.moteur, e.vehicule).defects)
	var r := e.lancer_modele("Modèle %d" % ((e.G.models as Array).size() + 1), prix)
	e.G.wiz = null
	return "VOITURE %s prix %s coût %s demande %.0f/an étude %s défauts %s %s" % [e.S.body, e.argent(prix), e.argent(ConceptionBE.cout(e)), d, e.argent(e.cout_etude(e.mesurer(e.moteur, e.vehicule), e.date())), defauts, ("REFUS " + r) if r != "" else ""]


## Ce que demandent les normes de l'époque, une par une, comme le dit l'écran.
func _homologuer() -> void:
	for x: Array in [["passive", "std"], ["fuelSys", "mpi"], ["cat", "tri"], ["cat", "gpf"], ["abs", true], ["esp", true]]:
		if EntrepriseBE.interdiction(e.mesurer(e.moteur, e.vehicule), float(e.G.y), true).is_empty():
			return
		e.S[x[0]] = x[1]
		e.calculer()


func _demande(prix: float) -> float:
	return float(e.demande([{"met": e.mesurer(e.moteur, e.vehicule), "price": prix, "age": 1.1, "y": e.G.y}], e.date())[0].tot)


## Le prix qui rapporte le plus, dans la limite de l'usine : (gain par an, prix).
func _meilleur_prix() -> Vector2:
	var uc := ConceptionBE.cout(e)
	var mieux := Vector2(-1.0, uc * 1.35)
	for k: float in [1.15, 1.25, 1.35, 1.5, 1.7, 2.0, 2.5]:
		var g := minf(_demande(uc * k), EntrepriseBE.capacite(int(e.G.fac))) * uc * (k - 1.0)
		if g > mieux.x:
			mieux = Vector2(g, uc * k)
	return mieux


## Une quarantaine d'essais de caisse, moteur et finition : il garde ce qui rapporte plus.
func _regler() -> void:
	var garde: Dictionary = e.S.duplicate(true)
	var mieux := _meilleur_prix().x if bool(e.mesurer(e.moteur, e.vehicule).fit) else -1.0
	for i in 40:
		e.S = garde.duplicate(true)
		match i % 5:
			0:
				e.S.body = (OutilsBE.table("BODY") as Dictionary).keys()[hasard.randi() % (OutilsBE.table("BODY") as Dictionary).size()]
			1:
				e.S.bore = clampf(float(e.S.bore) * hasard.randf_range(0.85, 1.15), 60.0, 110.0)
				e.S.stroke = clampf(float(e.S.stroke) * hasard.randf_range(0.85, 1.15), 60.0, 110.0)
			2:
				e.S.trim = (OutilsBE.table("TRIM") as Dictionary).keys()[hasard.randi() % (OutilsBE.table("TRIM") as Dictionary).size()]
			3:
				e.S.final = clampf(float(e.S.final) * hasard.randf_range(0.8, 1.25), 2.5, 5.5)
			4:
				e.S.seats = [2, 4, 5][hasard.randi() % 3]
		e.calculer()
		var met := e.mesurer(e.moteur, e.vehicule)
		if not met.fit or not EntrepriseBE.interdiction(met, float(e.G.y), true).is_empty():
			continue
		var g := _meilleur_prix().x - float(met.dw) * 1e6
		if g > mieux:
			mieux = g
			garde = e.S.duplicate(true)
	e.S = garde
	e.calculer()
