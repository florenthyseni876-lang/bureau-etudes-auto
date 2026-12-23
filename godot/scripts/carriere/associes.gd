class_name Associes
extends RefCounted
## Garage acheté à deux (js/57, parts et propositions ; js/52 buyCo). La société vit dans la partie de l'hôte ; `s.associe` décrit
## l'autre associé : {pid, nom, pct, apport, sal}. Un salaire ou un versement de dividendes est proposé par l'un ("h" hôte,
## "g" l'associé) et n'a lieu que si l'autre accepte. Ici, seulement les règles : ni réseau, ni fenêtre.
##
## Ce qui revient à l'associé part par l'événement « carriere:associe_paye » {joueur, x, motif} (PaiesADeux : dû dans la partie de
## l'hôte jusqu'au reçu, même s'il n'est pas là) ; ce qu'il faut lui dire, par « carriere:associe_dit » {joueur, txt}.

const SALAIRE_MAX := 100000.0


static func a_deux(s: Dictionary) -> bool:
	return s.get("associe") is Dictionary


## js/57 create : les parts suivent les apports.
static func fonder(s: Dictionary, pid: String, nom: String, apport_hote: float, apport: float) -> void:
	var pct_hote := Societe.r2(apport_hote / (apport_hote + apport) * 100.0)
	s.associe = {"pid": pid, "nom": nom, "pct": Societe.r2(100.0 - pct_hote), "apport": apport, "apport_hote": apport_hote, "sal": 0.0}


## Partage selon les parts : [hôte, associé] ; au centime, le reste va à l'associé (js/57 : dernier de la liste).
static func partage(s: Dictionary, x: float) -> Array[float]:
	if not a_deux(s):
		return [x, 0.0]
	var h := Societe.r2(x * (100.0 - float(s.associe.pct)) / 100.0)
	return [h, Societe.r2(x - h)]


static func verser(s: Dictionary, x: float, motif: String) -> void:
	if x > 0.0:
		Partie.emettre("carriere:associe_paye", {"joueur": s.associe.pid, "x": x, "motif": motif})


static func dire(s: Dictionary, qui: String, texte: String) -> void:
	if qui == "h":
		Interface.notifier(texte, "info")
	else:
		Partie.emettre("carriere:associe_dit", {"joueur": s.associe.pid, "txt": texte})


## Nom d'un associé, vu par quelqu'un d'autre que lui.
static func nom(s: Dictionary, qui: String, hote: String) -> String:
	return hote if qui == "h" else str(s.associe.nom)


## Demande de `par` : {k: "sal", pour, x} · {k: "div", x} · {k: "acc" | "ref", prop: numéro}. Renvoie la raison du refus, ou "".
## `hote` : prénom de l'hôte.
static func demander(s: Dictionary, m: Dictionary, par: String, hote: String) -> String:
	if not a_deux(s):
		return "Ce garage n'a qu'un propriétaire."
	var autre := "g" if par == "h" else "h"
	match str(m.k):
		"sal", "div":
			if s.get("prop") is Dictionary:
				return "Une proposition est déjà en attente : il faut d'abord y répondre."
			var x := Societe.r2(float(m.x))
			if m.k == "sal":
				if not m.pour in ["h", "g"] or x < 0.0 or x > SALAIRE_MAX:
					return "Salaire impossible."
				x = ReglesAtelier.rond(x)
			else:
				var d := Societe.distribuable(s)
				if x <= 0.0 or x > float(d.dist) + 0.005 or x > float(s.compte) + 0.005:
					return "Montant impossible (distribuable : %s, solde : %s)." % [Partie.euros(float(d.dist)), Partie.euros(float(s.compte))]
			s.nprop = int(s.get("nprop", 0)) + 1
			s.prop = {"n": s.nprop, "k": m.k, "pour": m.get("pour", ""), "x": x, "par": par}
			dire(s, autre, "%s propose %s : voir le compte du garage." % [nom(s, par, hote), texte_proposition(s, hote)])
			return ""
		"acc", "ref":
			var p: Variant = s.get("prop")
			if not p is Dictionary or int(p.n) != int(m.prop):
				return "Cette proposition n'est plus là."
			if m.k == "acc" and p.par == par:
				return "C'est à l'autre associé d'accepter."
			s.erase("prop")
			if m.k == "ref":
				if p.par != par:
					dire(s, autre, "%s refuse votre proposition." % nom(s, par, hote))
				return ""
			if p.k == "div":
				var r := Societe.dividendes(s, float(p.x))
				dire(s, "h", r if r != "" else "Dividendes versés : %s brut." % Partie.euros(float(p.x)))
				dire(s, "g", r if r != "" else "Dividendes versés : %s brut." % Partie.euros(float(p.x)))
				return ""
			Societe.fixer_salaire(s, float(p.x), str(p.pour))
			for q: String in ["h", "g"]:
				dire(s, q, "Salaire de %s : %s brut par mois." % [nom(s, str(p.pour), hote), Partie.euros(float(p.x))])
			return ""
	return "Demande inconnue."


static func texte_proposition(s: Dictionary, hote: String) -> String:
	var p: Dictionary = s.prop
	if p.k == "div":
		return "de verser %s de dividendes (brut)" % Partie.euros(float(p.x))
	return "un salaire de %s brut par mois pour %s" % [Partie.euros(float(p.x)), nom(s, str(p.pour), hote)]


## Ce que l'associé voit chez lui (il n'a que cette image, la société est chez l'hôte).
static func image(s: Dictionary, hote: String) -> Dictionary:
	var ops: Array = (s.ops as Array).slice(-8).map(func(o: Dictionary) -> Dictionary: return {"jour": o.jour, "motif": o.motif, "dx": o.dx})
	return {"zid": s.zid, "nom": s.nom, "compte": s.compte, "hote": hote, "pct": s.associe.pct, "sal_h": s.sal, "sal_g": s.associe.sal,
		"pret": (s.prets as Array).reduce(func(a: float, l: Dictionary) -> float: return a + float(l.rest), 0.0), "dist": Societe.distribuable(s),
		"prop": {"n": s.prop.n, "par": s.prop.par, "txt": texte_proposition(s, hote)} if s.get("prop") is Dictionary else {}, "ops": ops}
