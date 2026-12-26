class_name FichePanne
extends RefCounted
## Fiche de travail d'une voiture en panne (js/61 htmlDiagnostic, htmlEtapes). Tant que la cause n'est pas trouvée : ce que dit le client,
## ce que l'on a déjà appris (valise, essai, inspections) et les moyens de chercher ; jamais « Rendre la voiture ». Ensuite : les étapes.

const FAIT := "[color=#7fe08a]✓[/color] [color=#9aa0a8]%s[/color]"
const SUITE := "[color=#fbb83f]▶ %s[/color]"
const RESTE := "[color=#c8ccd2]○ %s[/color]"
const LIEUX := [["capot", "sous le capot"], ["cabine", "dans l'habitacle"], ["av", "roues avant"], ["ar", "roues arrière"], ["*", "aux roues"], ["dessous", "sous la voiture"]]


static func recherche(a: Atelier, o: Dictionary) -> Array[String]:
	var l: Array[String] = ["[b]Diagnostic en cours · %s%s[/b]" % [a.nom_voiture(o), a.etiquette(o)], "[i]%s[/i]" % a.demande(o)]
	l.append_array(connu(a, o))
	l.append("[b]Pour trouver la cause[/b]")
	var suite := true
	for m: Array in moyens(a, o):
		if m[1]:
			l.append(FAIT % m[0])
		elif suite and m[2]:
			l.append(SUITE % m[0])
			suite = false
		else:
			l.append(RESTE % m[0])
	return l


## Ce que l'on a déjà appris, une ligne par source.
static func connu(a: Atelier, o: Dictionary) -> Array[String]:
	var l: Array[String] = []
	if o.get("codes") is Array:
		l.append("[color=#8fb8ff]Valise :[/color] " + " ; ".join(o.codes))
	if not (o.get("clues", []) as Array).is_empty():
		l.append("[color=#8fb8ff]Essai :[/color] " + " ".join(o.clues))
	var vues := (o.insp as Dictionary).keys().filter(func(id: String) -> bool: return o.parts.has(id) and not o.done.has(id))
	if not vues.is_empty():
		l.append("[color=#8fb8ff]Inspecté :[/color] " + ", ".join(vues.map(func(id: String) -> String: return "%s (%s)" % [_nom(o, id), verdict(o, id)])))
	if l.is_empty():
		l.append("[color=#9aa0a8]Rien de relevé pour l'instant.[/color]")
	return l


static func verdict(o: Dictionary, id: String) -> String:
	if Catalogues.piece(id).hid:
		return "rien à voir à l'œil"
	var u := float(o.parts[id].u)
	return "bon état" if u < 35.0 else ("usure correcte" if u < 60.0 else ("à surveiller" if u < ReglesAtelier.SEUIL else "à remplacer"))


## Moyens de chercher : [[texte, fait, possible maintenant]].
static func moyens(a: Atelier, o: Dictionary) -> Array:
	var l := []
	var non := ""
	if not a.outil_ok("valise", o):
		non = " : à acheter chez Pièces Auto Express"
	elif a.niveau("electricite") < 2:
		non = " : électricité niveau 2"
	l.append(["Lire la valise de diagnostic (habitacle)" + non, o.get("codes") is Array, non == ""])
	# les pièces que ce symptôme peut mettre en cause, par endroit : combien ont déjà été vues
	var suspects := Diagnostic.suspects(o)
	for x: Array in LIEUX:
		var ici := suspects.filter(func(id: String) -> bool:
			var p := Catalogues.piece(id)
			return (p.ax if p.zone == "roue" else p.zone) == x[0])
		if ici.is_empty():
			continue
		var vues := ici.filter(func(id: String) -> bool: return o.insp.has(id)).size()
		l.append(["Inspecter %s (%d/%d)" % [x[1], vues, ici.size()], vues == ici.size(), true])
	l.append(["Essai sur route, voiture remontée", int(o.get("essai", 0)) == 1, true])
	return l


## Pièces neuves de la réparation, dès la cause trouvée : à commander, attendues, ou à prendre à l'étagère. Sans cela, on
## démontait tout avant d'apprendre que la pièce n'était pas en stock.
static func etapes_pieces_neuves(a: Atelier, o: Dictionary) -> Array:
	if o.has("noir") or a.sur_route(o):
		return []
	var noms := func(ids: Array) -> String: return ", ".join(ids.map(func(id: String) -> String: return _nom(o, id).to_lower()))
	var b := PremierClient.pieces(a, o)
	var l := []
	if not (b.commander as Array).is_empty():
		l.append(["Commander à l'ordinateur du bureau (pas en stock) : " + noms.call(b.commander), false])
	var attendues := (b.rupture as Array).filter(func(id: String) -> bool: return not (b.commander as Array).has(id))
	if not attendues.is_empty():
		var due := -1
		for c: Dictionary in a.stock.commandes(str(o.zone)):
			if attendues.any(func(id: String) -> bool: return c.items.has(id)):
				due = maxi(due, int(c.due))
		l.append(["%s : livraison %s" % [str(noms.call(attendues)).left(1).to_upper() + str(noms.call(attendues)).substr(1), StockAtelier.texte_echeance(due, a.t_abs())], true])
	if not (b.prendre as Array).is_empty():
		l.append(["Prendre à l'étagère : " + noms.call(b.prendre), false])
	return l


## Étapes d'une pièce sans gestes détaillés : accès, dépose, pose (js/61 etapesAcces, steps).
static func etapes_piece(a: Atelier, o: Dictionary, id: String) -> Array:
	var p := Catalogues.piece(id)
	var fait: bool = o.done.has(id)
	var l := []
	match str(p.zone):
		"capot":
			l.append(["Ouvrir le capot", int(o.st.capot) == 1 or fait])
		"dessous", "roue":
			l.append(["Lever le pont", a.leve(o) or fait])
	if p.zone == "roue":
		for ax: Array in [["av", "avant"], ["ar", "arrière"]]:
			if p.ax in [ax[0], "*"]:
				l.append(["Déposer les roues %s" % ax[1], int(o.st[ax[0]]) == 1 or fait])
	l.append(["Déposer : " + nom_en_cause(o, id), o.rem.has(id) or fait])
	l.append(["Poser la pièce neuve : " + _nom(o, id), fait])
	return l


static func nom_en_cause(o: Dictionary, id: String) -> String:
	var chaine: bool = o.get("symp") is Dictionary and id != str(o.symp.c) and not (o.ordre as Array).has(id)
	return _nom(o, id) + (" (abîmée par la panne)" if chaine else "")


static func _nom(o: Dictionary, id: String) -> String:
	return PiecesAuto.nom(str(o.mdl), id).split(" (")[0]
