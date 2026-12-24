class_name Diagnostic
extends RefCounted
## Diagnostic d'une panne (lot 4c ; js/41 clueTxt, codesOf, inspLine ; données de js/51 et js/51b, Catalogues.symptomes()).
## Trois moyens de trouver la pièce coupable d'un symptôme :
##   · l'inspection (pièce visible) : usure et texte propre au symptôme ;
##   · la valise de diagnostic (pièces à capteur, invisibles à l'œil) : codes défaut OBD-II du coupable, codes trompeurs
##     des fausses pistes, codes des pièces à capteur très usées ;
##   · l'essai sur route : ce qu'on ressent selon la situation (démarrage, à froid, ralenti, accélération, vitesse stabilisée,
##     moteur chaud, freinage, virage, bosses).
## Tout est statique et lit l'ordre (dictionnaire de l'atelier).


## Définition complète du symptôme de l'ordre (ou {}).
static func symptome_de(o: Dictionary) -> Dictionary:
	return ReglesAtelier.symptome(str(o.symp.id)) if o.get("symp") is Dictionary else {}


## La cause est-elle connue du joueur ? Pièce coupable inspectée, déposée ou changée, ou diagnostic du travail automatique (js/61 diagnosed).
static func trouvee(o: Dictionary) -> bool:
	if not o.get("symp") is Dictionary:
		return true
	var c := str(o.symp.c)
	return bool(o.get("autoDiag", false)) or o.insp.has(c) or o.rem.has(c) or o.done.has(c)


## Pièce abîmée par la panne d'origine, une fois inspectée (js/46 chainWanted).
static func en_chaine(o: Dictionary, id: String) -> bool:
	return o.get("symp") is Dictionary and o.insp.has(id) and (symptome_de(o).get("ch", []) as Array).has(id)


## Cette pièce est-elle à changer, d'après ce que le joueur sait : demandée, coupable trouvé, dégât en chaîne vu (js/46 wanted).
static func a_changer(o: Dictionary, id: String) -> bool:
	if not o.parts.has(id) or o.parts[id].has("na"):
		return false
	if (o.ordre as Array).has(id):
		return true
	return o.get("symp") is Dictionary and trouvee(o) and (id == str(o.symp.c) or en_chaine(o, id))


## Toutes les pièces à changer, dans l'ordre (js/61 piecesARemplacer).
static func a_remplacer(o: Dictionary) -> Array:
	var l: Array = (o.ordre as Array).duplicate()
	if o.get("symp") is Dictionary:
		for id: String in [str(o.symp.c)] + (symptome_de(o).get("ch", []) as Array):
			if not l.has(id):
				l.append(id)
	return l.filter(func(id: String) -> bool: return a_changer(o, id))


## Pièces que ce symptôme peut mettre en cause, dans l'ordre du catalogue : rien n'y désigne la coupable (js/46 relevant).
static func suspects(o: Dictionary) -> Array:
	var y := symptome_de(o)
	if y.is_empty():
		return []
	var l: Array = [str(y.c)] + (y.get("red", []) as Array) + (y.get("ch", []) as Array) + (y.get("ins", {}) as Dictionary).keys()
	return Catalogues.pieces().map(func(p: Dictionary) -> String: return p.id).filter(func(id: String) -> bool: return l.has(id) and o.parts.has(id) and not o.parts[id].has("na"))


## Pièces que la panne trouvée a pu abîmer, pas encore contrôlées : le client revient vite si on les oublie.
static func a_controler(o: Dictionary) -> Array:
	if not o.get("symp") is Dictionary or not trouvee(o) or o.done.has(str(o.symp.c)):
		return []
	return (symptome_de(o).get("ch", []) as Array).filter(func(id: String) -> bool: return o.parts.has(id) and not o.parts[id].has("na") and not o.insp.has(id) and not o.done.has(id))


## Libellés des situations de l'essai (js/51 MWP.ESS).
static func situations() -> Dictionary:
	return Catalogues.pannes().get("essais", {})


## Ce qu'on ressent dans une situation de l'essai : le texte propre au symptôme pour le coupable, le texte général pour
## les pièces très usées (70 % et plus) de cette situation (js/41 clueTxt).
static func indices(o: Dictionary, situation: String) -> Array:
	var y := symptome_de(o)
	var l := []
	for p: Dictionary in Catalogues.pieces():
		var pr: Dictionary = o.parts.get(p.id, {})
		if pr.is_empty() or pr.has("na") or o.done.has(p.id):
			continue
		if not y.is_empty() and y.c == p.id and y.has("ess"):
			if (y.ess as Dictionary).has(situation):
				l.append(str(y.ess[situation]))
			continue
		if str(p.ess) == situation and float(pr.u) >= 70.0 and str(p.essTxt) != "":
			l.append(str(p.essTxt))
	return l


## Codes lus à la valise (js/41 codesOf) : ceux du coupable (s'il est usé à 60 % et plus), les codes trompeurs des fausses
## pistes un peu usées, puis ceux des pièces à capteur très usées. Une pièce saine reste muette.
static func codes(o: Dictionary) -> Array:
	var y := symptome_de(o)
	var l := []
	var ajouter := func(t: String) -> void:
		if t != "" and not l.has(t):
			l.append(t)
	for q: Dictionary in Catalogues.pieces():
		var pr: Dictionary = o.parts.get(q.id, {})
		if pr.is_empty() or pr.has("na") or o.done.has(q.id):
			continue
		if not y.is_empty() and y.c == q.id and not (y.get("cod", []) as Array).is_empty():
			if float(pr.u) >= 60.0:
				for t: String in y.cod:
					ajouter.call(t)
			continue
		if str(q.code) != "" and float(pr.u) >= ReglesAtelier.SEUIL:
			ajouter.call(str(q.code))
	if not y.is_empty():
		for id: String in y.get("fx", {}):
			var pr: Dictionary = o.parts.get(id, {})
			if not pr.is_empty() and not pr.has("na") and not o.done.has(id) and float(pr.u) >= 40.0:
				ajouter.call(str(y.fx[id]))
	return l


## Texte d'inspection d'une pièce (js/41 inspLine) : « usure 95 % — hors d'usage. … ».
static func inspection(o: Dictionary, id: String) -> String:
	var p := Catalogues.piece(id)
	var u := float(o.parts[id].u)
	var y := symptome_de(o)
	var it := str(y.get("ins", {}).get(id, ""))
	if p.hid:
		return "rien d'anormal à l'œil nu%s ; la valise de diagnostic le dira." % (" : " + it if it != "" else "")
	var etat := ""
	if u >= ReglesAtelier.SEUIL:
		etat = ("hors d'usage. " if u >= 90.0 else "à remplacer. ") + (it if it != "" else str(p.usTxt))
	else:
		etat = ("bon état." if u < 35.0 else ("usure correcte." if u < 60.0 else "à surveiller.")) + (" " + it if it != "" else "")
	return "usure %d %% — %s" % [int(u), etat]


## Code affiché à la valise pour une pièce invisible inspectée (js/41 codeTxt).
static func code_piece(o: Dictionary, id: String) -> String:
	var y := symptome_de(o)
	if not y.is_empty() and y.c == id and not (y.get("cod", []) as Array).is_empty():
		return " ; ".join(y.cod)
	var c := str(Catalogues.piece(id).get("code", ""))
	return c if c != "" else "Défaut de signal."


## La cause est-elle trouvable ? Renvoie les moyens qui désignent le coupable : « inspection », « valise », « essai ».
static func moyens(o: Dictionary) -> Array:
	var y := symptome_de(o)
	if y.is_empty():
		return []
	var l := []
	var p := Catalogues.piece(str(y.c))
	if not p.hid and float(o.parts[y.c].u) >= ReglesAtelier.SEUIL:
		l.append("inspection")
	var codes_c: Array = y.get("cod", [])
	var lus := codes(o)
	if (not codes_c.is_empty() and codes_c.all(func(t: String) -> bool: return lus.has(t))) or (p.hid and str(p.code) != "" and lus.has(p.code)):
		l.append("valise")
	for s: String in situations():
		if y.has("ess") and (y.ess as Dictionary).has(s):
			l.append("essai")
			break
	return l
