class_name Societe
extends RefCounted
## Société d'un garage possédé (portage de js/57-meca-societe.js, MWS, en solo ; garage acheté à deux : Associes) :
## un compte bancaire du garage, séparé de votre argent. Il reçoit les factures des clients et paie les pièces, le loyer,
## le prêt du garage et les salaires. Pour toucher de l'argent personnel : un SALAIRE mensuel (le compte paie le brut +
## 45 % de charges patronales, vous recevez le brut − 22 %) ou des DIVIDENDES sur le bénéfice de l'exercice, après
## l'impôt sur les sociétés (15 % jusqu'à 42 500 €, 25 % au-delà), moins 30 % de prélèvement forfaitaire.
## L'exercice dure 360 jours ; les salaires sont versés tous les 30 jours.
## Une société est un dictionnaire JSON (enregistré dans la section « carriere ») :
##   {zid, nom, compte, prets: [], ops: [], ex: {debut, ca, ch, div, pfu, sal, is}, bilans: [], sal: brut mensuel, next, depuis}

const TAX := {"chPat": 0.45, "chSal": 0.22, "is1": 0.15, "is2": 0.25, "seuil": 42500.0, "pfu": 0.30, "mois": 30, "exo": 360}   ## js/57 TAX


static func r2(x: float) -> float:
	return ReglesAtelier.r2(x)


## Impôt sur les sociétés d'un bénéfice (js/57 isOf).
static func impot(b: float) -> float:
	return r2(minf(b, TAX.seuil) * TAX.is1 + maxf(0.0, b - TAX.seuil) * TAX.is2) if b > 0.0 else 0.0


static func creer(zid: String, nom: String, jour: int, pret := {}) -> Dictionary:
	var s := {"zid": zid, "nom": "Société " + nom, "compte": 0.0, "prets": [], "ops": [], "ex": {"debut": jour, "ca": 0.0, "ch": 0.0, "div": 0.0, "pfu": 0.0, "sal": 0.0, "is": 0.0},
		"bilans": [], "sal": 0.0, "next": jour + int(TAX.mois), "depuis": jour}
	if not pret.is_empty() and float(pret.get("x", 0.0)) > 0.0:
		var n := int(pret.get("n", 240))
		var total := ReglesAtelier.rond(float(pret.x) * (1.0 + 0.07 * n / 365.0))
		(s.prets as Array).append({"rest": total, "per": ceilf(total / n), "n": n, "x": float(pret.x)})
	return s


## Mouvement sur le compte (js/57 op) : cat « ca » (chiffre d'affaires), « ch » (charge), « cap » (apport, hors bilan), « div », « is ».
static func op(s: Dictionary, dx: float, motif: String, cat: String) -> float:
	s.compte = r2(float(s.compte) + dx)
	if cat == "ca":
		s.ex.ca = r2(float(s.ex.ca) + dx)
	elif cat == "ch":
		s.ex.ch = r2(float(s.ex.ch) - dx)
	(s.ops as Array).append({"jour": Partie.jour, "heure": Partie.heure_texte(), "dx": r2(dx), "motif": motif, "solde": s.compte})
	while (s.ops as Array).size() > 30:
		(s.ops as Array).pop_front()
	Partie.emettre("carriere:operation", {"zone": s.zid, "dx": r2(dx), "motif": motif, "cat": cat})
	return float(s.compte)


## Ce qu'on peut verser en dividendes (js/57 distribuable).
static func distribuable(s: Dictionary) -> Dictionary:
	var b := r2(float(s.ex.ca) - float(s.ex.ch))
	var i := impot(b)
	var d := maxf(0.0, r2(b - i - float(s.ex.div)))
	return {"benefice": b, "is": i, "deja": float(s.ex.div), "dist": d, "payable": maxf(0.0, minf(d, floor(float(s.compte) * 100.0) / 100.0))}


## Fixe le salaire brut mensuel du patron, ou de son associé (`pour` = "g") (js/57 applySal).
static func fixer_salaire(s: Dictionary, brut: float, pour := "h") -> void:
	if pour == "g":
		s.associe.sal = maxf(0.0, ReglesAtelier.rond(brut))
	else:
		s.sal = maxf(0.0, ReglesAtelier.rond(brut))


## Verse des dividendes (js/57 applyDiv) ; renvoie "" ou la raison du refus. Le net arrive dans votre argent.
static func dividendes(s: Dictionary, montant: float) -> String:
	var d := distribuable(s)
	var m := r2(montant)
	if m <= 0.0:
		return "Montant invalide."
	if m > float(d.dist) + 0.005:
		return "Pas plus que le bénéfice distribuable (%s)." % Partie.euros(float(d.dist))
	if m > float(s.compte) + 0.005:
		return "Le compte du garage ne contient que %s." % Partie.euros(float(s.compte))
	op(s, -m, "Dividendes versés (brut)", "div")
	s.ex.div = r2(float(s.ex.div) + m)
	var parts := Associes.partage(s, m)
	var pfu := r2(parts[0] * TAX.pfu)
	var pfu_associe := r2(parts[1] * TAX.pfu)
	s.ex.pfu = r2(float(s.ex.pfu) + pfu + pfu_associe)
	Partie.gagner(r2(parts[0] - pfu))
	if Associes.a_deux(s):
		Associes.verser(s, r2(parts[1] - pfu_associe), "Dividendes de %s (brut %s)" % [s.nom, Partie.euros(parts[1])])
	return ""


## Traitement quotidien (js/57 tick) : prêt du garage, salaires tous les 30 jours, clôture de l'exercice.
static func jour_suivant(s: Dictionary, d: int) -> void:
	for l: Dictionary in (s.prets as Array).duplicate():
		var p := minf(float(l.per), float(l.rest))
		op(s, -p, "Remboursement du prêt du garage", "ch")
		l.rest = r2(float(l.rest) - p)
		if float(l.rest) <= 0.5:
			(s.prets as Array).erase(l)
	while d >= int(s.next):
		var brut := float(s.sal)
		var brut_associe := float(s.associe.sal) if Associes.a_deux(s) else 0.0
		if brut + brut_associe > 0.0:
			var cout := r2(brut * (1.0 + TAX.chPat) + brut_associe * (1.0 + TAX.chPat))
			if float(s.compte) < cout:
				if not s.get("warnSal", false):
					s.warnSal = true
					Interface.notifier("%s : solde insuffisant pour votre salaire (%s). Il sera versé dès que le compte le permet." % [s.nom, Partie.euros(cout)], "alerte")
				break
			s.warnSal = false
			if brut > 0.0:
				_payer(s, brut, "Salaire")
				Partie.gagner(r2(brut * (1.0 - TAX.chSal)))
			if brut_associe > 0.0:
				_payer(s, brut_associe, "Salaire de %s" % s.associe.nom)
				Associes.verser(s, r2(brut_associe * (1.0 - TAX.chSal)), "Salaire de %s (brut %s)" % [s.nom, Partie.euros(brut_associe)])
		s.next = int(s.next) + int(TAX.mois)
	if d - int(s.ex.debut) >= int(TAX.exo):
		var b := r2(float(s.ex.ca) - float(s.ex.ch))
		var i := impot(b)
		if i > 0.0:
			op(s, -i, "Impôt sur les sociétés de l'exercice", "is")
		(s.bilans as Array).append({"annee": (s.bilans as Array).size() + 1, "debut": s.ex.debut, "fin": d, "ca": s.ex.ca, "ch": s.ex.ch, "benefice": b, "is": i, "div": s.ex.div, "pfu": s.ex.pfu, "sal": s.ex.sal})
		while (s.bilans as Array).size() > 10:
			(s.bilans as Array).pop_front()
		s.ex = {"debut": d, "ca": 0.0, "ch": 0.0, "div": 0.0, "pfu": 0.0, "sal": 0.0, "is": 0.0}
		Interface.notifier("Exercice clos : bénéfice %s, impôt sur les sociétés %s." % [Partie.euros(b), Partie.euros(i)], "attention")


static func _payer(s: Dictionary, brut: float, motif: String) -> void:
	var pat := r2(brut * TAX.chPat)
	op(s, -r2(brut + pat), "%s : brut %s + charges patronales %s" % [motif, Partie.euros(brut), Partie.euros(pat)], "ch")
	s.ex.sal = r2(float(s.ex.sal) + brut)


## Vente du garage (js/57 dissoudre) : produit versé, prêt soldé, le reste du compte vous revient (capital, non taxé).
static func dissoudre(s: Dictionary, produit: float) -> float:
	if produit > 0.0:
		op(s, produit, "Revente du garage", "cap")
	for l: Dictionary in s.prets:
		op(s, -minf(float(l.rest), maxf(0.0, float(s.compte))), "Prêt soldé à la revente", "cap")
	var reste := maxf(0.0, float(s.compte))
	var parts := Associes.partage(s, r2(reste))
	if parts[0] > 0.0:
		Partie.gagner(parts[0])
	if Associes.a_deux(s):
		Associes.verser(s, parts[1], "Part de la revente du garage (%s %%)" % String.num(float(s.associe.pct), 2).replace(".", ","))
	return parts[0]
