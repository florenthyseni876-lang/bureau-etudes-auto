extends "res://tests/fondateur.gd"
## Combien la marque gagne, selon le joueur, et essais de réglages. Sans réglage : les vraies règles (MarcheDurBE). Avec l'un des boutons
## ci-dessous, ou « avant » : les règles du web, plus ce bouton. « mélange » redonne les vraies règles au chiffre près.
##   outils/reglages_marque.sh [ans] [courbes] [poche]      → une ligne par réglage et par joueur, trois graines ; puis les courbes
## Trois boutons, seuls puis ensemble :
##   dominer : au-delà de 0,4 % du marché mondial (une marque énorme en fait 2 %), les concurrents réagissent, la demande baisse d'autant plus qu'on est gros ;
##   vieillir : passé deux ans, un modèle vieillit k fois plus vite aux yeux des clients ;
##   fixes : charges de l'usine multipliées par k pour les tailles « de » à « a », et frais de structure en part du chiffre d'affaires.

class EntrepriseEssai extends EntrepriseBE:
	var dominer := 0.0
	var seuil := 0.004             ## part du marché à partir de laquelle les concurrents réagissent
	var pire := 0.0                ## plus grande part de marché voulue par les clients
	var vieillir := 1.0
	var fixes := 1.0
	var de := 3                    ## tailles d'usine concernées par « fixes » : de… à…
	var a := 9
	var structure := 0.0
	var diff := "nor"              ## difficulté ; elle ne se choisit que dans le mode Constructeur à part
	var annee := 2026              ## autre que 2026 : marque du mode Constructeur, avec le capital et l'usine de son époque
	var graines := 3
	var depart := 1                ## première graine
	var usines := [2, 4]
	var poche := 150000.0
	var avant := false             ## les règles d'avant (celles du web), sans MarcheDurBE
	var sursis := 0                ## trimestres avant que les charges en plus ne commencent

	func f_age(m: Dictionary) -> float:
		if vieillir == 1.0:
			return super(m)
		var x := m.duplicate()
		var ans := age(m)
		var vieux := ans if ans <= 2.0 else 2.0 + (ans - 2.0) * vieillir
		x.ly = date() - vieux
		return super(x)

	func demande(modeles: Array, y: float) -> Array:
		var d := super(modeles, y)
		for x: Dictionary in d:
			pire = maxf(pire, float(x.tot) / volume(y))
		if dominer <= 0.0:
			return d
		var tot := 0.0
		for x: Dictionary in d:
			tot += float(x.tot)
		var part := tot / volume(y)
		var k := 1.0 / (1.0 + dominer * maxf(0.0, part - seuil) / seuil)
		for x: Dictionary in d:
			x.tot = float(x.tot) * k
			for s: String in x.seg:
				x.seg[s] = float(x.seg[s]) * k
		return d

	func _ventes(y: float) -> void:
		super(y)
		sursis -= 1
		if sursis >= 0:
			return
		var plus := (charges_usine(int(G.fac), y) / 4.0 * (fixes - 1.0) if int(G.fac) >= de and int(G.fac) <= a else 0.0) + float(G.lastQ.rev) * structure
		G.cash = float(G.cash) - plus
		G.acc.cost = float(G.acc.cost) + plus
		G.acc.profit = float(G.acc.profit) - plus
		G.lastQ.profit = float(G.lastQ.profit) - plus


## Argent de poche à l'essai : part du bénéfice de l'année (1 %), plafond avant les 30 % de prélèvement ; le salaire tombe en ville, chaque semaine.
const POCHES := {"A": 60000.0, "B": 150000.0}
const VOITURE := 25000.0
const VILLA := 420000.0

const JOUEURS := ["seule", "debutant", "moyen", "bon"]

var _mieux := 0.0                  ## plus forte demande depuis ce lancement
var _dernier := 0                  ## trimestre du dernier modèle lancé


func _derouler() -> void:
	var args := OS.get_cmdline_user_args()
	var ans := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 15
	var essais := {"aujourd'hui": {}}
	if args.size() > 1:
		essais = JSON.parse_string(args[1])
	var courbes := "courbes" in args
	for nom: String in essais:
		for usine: int in (essais[nom] as Dictionary).get("usines", [2, 4]):
			for j: String in JOUEURS:
				var l := []
				for g in int(essais[nom].get("graines", 3)):
					l.append(_partie(essais[nom], j, int(essais[nom].get("depart", 1)) + g, usine, ans))
				var b := func(k: String) -> String: return "/".join(l.map(func(r: Dictionary) -> String: return str(r[k])))
				print("REG;%s;usine %d;%s;caisse M€ 5 ans %s;10 ans %s;%d ans %s;bénéfice de la dernière année %s;faillite au trimestre %s;caisse la plus basse %s;décisions après 10 ans %s;arrêts %s;dont après 10 ans %s;part à la fin %s;choix proposés par le jeu après 10 ans %s" % [nom, usine, j, b.call("c5"), b.call("c10"), ans, b.call("fin"), b.call("dernier"), b.call("faillite"), b.call("bas"), b.call("dec"), b.call("arrets"), b.call("ev10"), b.call("part"), b.call("choix")])
				if "poche" in args:
					for k: String in POCHES:
						print("POCHE;%s;usine %d;%s;%s;k€ nets après 1, 3, 5, 10, 15 ans : %s" % [nom, usine, j, k, b.call("poche" + k)])
				if courbes:
					for r: Dictionary in l:
						print("COURBE;%s;usine %d;%s;%s" % [nom, usine, j, " ".join(r.courbe)])
	get_tree().quit()


func _partie(reglages: Dictionary, joueur: String, graine: int, usine: int, ans: int) -> Dictionary:
	var x := EntrepriseEssai.new()
	for k: String in reglages:
		x.set(k, reglages[k])
	e = x
	hasard.seed = graine
	seed(graine)
	e.graine = graine * 7919 + 1
	var f: Dictionary = ReglesCarriere.donnees().fondation
	if x.annee != 2026:
		e.nouvelle({"co": "Essai", "y": x.annee, "diff": x.diff})
	else:
		e.fonder({"co": "Essai", "y": 2026, "cash": float(f.capital) + ReglesAtelier.rond(float(f.investBase) * 60.0 / 1e5) * 1e5 + 1.0, "debt": 0.0, "fac": usine, "rep": 42.0})
		e.G.diff = x.diff
		if reglages.keys().all(func(k: String) -> bool: return k in ["diff", "graines", "depart", "usines"]):
			MarcheDurBE.commencer(e, true)
		e.G.cash = float(e.G.cash) * (1.8 if x.diff == "fac" else (0.6 if x.diff == "dur" else 1.0))
	var r := {"faillite": "-", "courbe": [], "dec": 0, "choix": 0, "arrets": 0, "ev10": 0, "c5": "-", "c10": "-", "fin": "-", "dernier": "-"}
	var bas := float(e.G.cash)
	var avant := {}
	_dernier = 0
	_mieux = 0.0
	for t in ans * 4:
		var fait := _agir(joueur, t)
		if t >= 40 and fait:
			r.dec += 1
		e.trimestre()
		bas = minf(bas, float(e.G.cash) - float(e.G.debt))
		var decision := not MarketingBE.decision(e).is_empty()
		if decision:
			r.choix += 1 if t >= 40 else 0
			MarketingBE.decider(e, int(MarketingBE.decision(e).get("def", 0)))
		e.G.pendingNews = []
		CompetitionBE.etat(e).show = []
		# où s'arrêterait un bouton « jusqu'au prochain événement »
		var q: Dictionary = e.G.get("lastQ", {})
		var ici := {"u": float(q.get("units", 0.0)), "lim": e.en_vente().any(func(m: Dictionary) -> bool: return m.last != null and m.last.lim), "riv": str(RivauxBE.a_faire(e).get("t", "")) != "", "n": e.en_vente().size()}
		if decision or not avant.is_empty() and (ici.u < float(avant.ref) * 0.85 or ici.lim and not avant.lim or ici.riv and not avant.riv or ici.n != avant.n) or float(e.G.cash) < -2.0 * minf(0.0, float(q.get("profit", 0.0))):
			r.arrets += 1
			r.ev10 += 1 if t >= 40 else 0
			ici.ref = ici.u
		else:
			ici.ref = maxf(ici.u, float(avant.get("ref", 0.0)))
		avant = ici
		if t % 4 == 3:
			r.courbe.append(str(roundi((float(e.G.cash) - float(e.G.debt)) / 1e6)))
		if t == 19:
			r.c5 = roundi((float(e.G.cash) - float(e.G.debt)) / 1e6)
		if t == 39:
			r.c10 = roundi((float(e.G.cash) - float(e.G.debt)) / 1e6)
		if e.G.over:
			r.faillite = t + 1
			break
	if not e.G.over:
		r.fin = roundi((float(e.G.cash) - float(e.G.debt)) / 1e6)
		r.dernier = roundi(float((e.G.hist as Array)[-1].profit) / 1e6)
	r.bas = roundi(bas / 1e6)
	for k: String in POCHES:
		var net := 0.0
		var an := 0
		var quand := {VOITURE: "-", VILLA: "-"}
		var cumul := []
		for h: Dictionary in e.G.hist:
			an += 1
			net += minf(maxf(0.0, float(h.profit)) * 0.01, POCHES[k]) * 0.7
			for p: float in quand:
				if str(quand[p]) == "-" and net >= p:
					quand[p] = an
			if an in [1, 3, 5, 10, 15]:
				cumul.append(str(roundi(net / 1000.0)))
		r["poche" + k] = "%s (voiture an %s, villa an %s)" % [" ".join(cumul), quand[VOITURE], quand[VILLA]]
	r.part = "%.2f %%" % (float((e.G.hist as Array)[-1].units) / e.volume(e.date()) * 100.0)
	return r


## « seule » : la voiture proposée, puis plus rien. « debutant » : il attend deux trimestres, agrandit l'usine dès qu'on le lui dit et qu'il peut payer,
## ne touche ni aux prix ni au réseau, et ne refait une voiture que si les ventes ont baissé de moitié. « moyen » : réseau, prix, un modèle quand la demande a baissé de moitié
## ou tous les sept ans, un trimestre sur deux. « bon » : tout ce que dit la liste, un modèle réglé au mieux dès que la demande baisse de 30 % ou tous les quatre ans.
func _agir(joueur: String, t: int) -> bool:
	var G := e.G
	var prod := e.en_vente()
	var dev := (G.models as Array).any(func(m: Dictionary) -> bool: return m.st == "dev")
	var premier := (G.models as Array).is_empty()
	match joueur:
		"seule":
			if premier:
				_lancer(false)
			return premier
		"debutant":
			if premier:
				if t >= 2:
					_lancer(false)
				return true
			var mieux := 0.0
			for h: Dictionary in G.hist:
				mieux = maxf(mieux, float(h.units) / 4.0)
			if not dev and float(G.get("lastQ", {}).get("units", 0.0)) < mieux * 0.5 and t - _dernier > 8:
				_lancer(false)
				_dernier = t
				return true
			if prod.any(func(m: Dictionary) -> bool: return m.last != null and m.last.lim) and G.build == null and int(G.fac) < 5 and float(G.cash) > EntrepriseBE.cout_usine(int(G.fac) + 1, e.date()):
				return e.agrandir_usine() == ""
			return false
		"moyen", "bon":
			if premier:
				_lancer(joueur == "bon")
				return true
			if joueur == "moyen" and t % 2 == 1:
				return false
			var fait := false
			var depuis := t - _dernier                # il renouvelle quand la demande baisse, au plus tard après 7 ans (4 ans)
			var dem := 0.0
			for m: Dictionary in prod:
				dem += float(m.last.dem) if m.last != null else 0.0
			_mieux = maxf(_mieux, dem)
			if not dev and (depuis >= (28 if joueur == "moyen" else 16) or depuis >= (12 if joueur == "moyen" else 8) and dem < _mieux * (0.5 if joueur == "moyen" else 0.7)):
				_mieux = 0.0
				_lancer(joueur == "bon")
				_dernier = t
				fait = true
			for m: Dictionary in prod:
				if m.last != null and m.last.lim and G.build == null:
					m.price = float(m.price) * 1.05
					fait = true
				elif m.last != null and joueur == "bon" and not m.last.lim and float(m.last.dem) < EntrepriseBE.capacite(int(G.fac)) / 4.0 * 0.5 and e.age(m) > 3.0 and float(m.price) > float(m.last.uc) * 1.25:
					m.price = float(m.price) * 0.97
			if prod.any(func(m: Dictionary) -> bool: return m.last != null and m.last.lim) and G.build == null and int(G.fac) < 5 and float(G.cash) > EntrepriseBE.cout_usine(int(G.fac) + 1, e.date()) * 1.3:
				fait = e.agrandir_usine() == "" or fait
			if float(MarketingBE.etat(e).get("loss", 0.0)) > 0.1 and float(G.cash) > MarketingBE.cout_reseau(e, e.date()) * 1.5:
				fait = MarketingBE.agrandir_reseau(e) == "" or fait
			return fait
	return false


func _lancer(regle: bool) -> void:
	e.proposer()
	var prix := ConceptionBE.prix_conseille(e)
	if regle:
		_regler()
		prix = _meilleur_prix().y
	e.lancer_modele("Modèle %d" % ((e.G.models as Array).size() + 1), prix)
	e.G.wiz = null
