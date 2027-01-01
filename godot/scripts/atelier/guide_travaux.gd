class_name GuideTravaux
extends RefCounted
## Le pas à pas de chaque travail (js/50-meca-guide.js, CH), construit à partir des vrais gestes : mêmes libellés que ceux qu'on lit en
## visant la pièce (GestesPieces.SPECS, GestesFreins, GestesVidange), mêmes outils (OutilsGeste). Un geste ajouté là-bas apparaît ici.
##
##   GuideTravaux.etapes(["plaq_av", "disq_av"]) → [phrase BBCode, …]   « Libellé du geste » (outil)
##   GuideTravaux.outils(ids) · pieces_du_diagnostic(niveau) · notes(ids) · ouvrir(atelier, titre, ids)

const DEPOSE_ROUE := [["Desserrer l'écrou au sol", "boulonneuse"], ["Lever le pont élévateur", ""], ["Retirer l'écrou", "boulonneuse"], ["Déposer la roue", "main"]]
const ROUES_SUIVANTES := [["Desserrer les écrous au sol", "boulonneuse"], ["Retirer les écrous", "boulonneuse"], ["Visser les écrous", "boulonneuse"], ["Serrer les écrous au couple, en étoile", "cle_dyn"]]      ## GestesFreins
const REPOSE_ROUE := [["Reposer la roue", "main"], ["Visser l'écrou", "boulonneuse"], ["Baisser le pont élévateur", ""], ["Serrer au couple en étoile", "cle_dyn"]]


## Un geste, comme on le lit à l'écran : « Libellé » (outil).
static func _g(lab: String, outil := "") -> String:
	return "[b]« %s »[/b]%s" % [lab, " [color=#9fb4cc](%s)[/color]" % str(OutilsGeste.NOMS[outil]) if outil != "" else ""]


static func _gestes(l: Array) -> Array:
	return l.map(func(x: Array) -> String: return _g(x[0], x[1]))


static func _zones(ids: Array) -> Array:
	return ids.map(func(id: String) -> String: return str(Catalogues.piece(id).zone))


static func etapes(ids: Array) -> Array[String]:
	var l: Array[String] = []
	var zones := _zones(ids)
	var roues := zones.has("roue")
	var dessous := ids.filter(func(id: String) -> bool: return Catalogues.piece(id).zone == "dessous" and not id in ["huile", "filtre_huile"])
	var capot := ids.filter(func(id: String) -> bool: return Catalogues.piece(id).zone == "capot")
	var reste := ids.filter(func(id: String) -> bool: return Catalogues.piece(id).zone == "cabine")
	l.append("Prenez à l'étagère : %s. Puis les outils à la servante, le chariot rouge près de la voiture : une pression prend tous ceux du travail." % ", ".join(ids.map(func(id: String) -> String: return str(Catalogues.piece(id).nom).to_lower())))
	l.append("Conduisez la voiture sur le pont, centrée sur le marquage, et descendez.")
	for id: String in reste:
		if id == "filtre_hab":
			l.append("Le filtre d'habitacle est derrière la boîte à gants : %s." % _g("Ouvrir la portière passager"))
		l.append_array(_piece(id))
		if id == "filtre_hab":
			l.append("%s." % _g("Refermer la portière passager"))
	if not capot.is_empty():
		l.append("À l'avant de la voiture, pont baissé : %s." % _g("Ouvrir le capot"))
		for id: String in capot:
			l.append_array(_piece(id))
	if ids.has("huile") or ids.has("filtre_huile"):
		l.append_array(_vidange(ids))
	if roues:
		l.append_array(_roues(ids))
	if not dessous.is_empty():
		l.append("À la commande du pont, sur la colonne : %s. Une protection sous moteur gêne ? Retirez ses quatre vis, puis déposez-la ; elle se remonte à la fin." % _g("Lever le pont élévateur"))
		for id: String in dessous:
			l.append_array(_piece(id))
		l.append("Rien d'oublié au bac magnétique ? %s." % _g("Baisser le pont élévateur"))
	if not capot.is_empty() or ids.has("huile"):
		l.append("%s : un capot ouvert empêche de rendre la voiture." % _g("Fermer le capot"))
	l.append("Ramenez la voiture dans la cour, puis rendez-la au comptoir : facture, note du client, votre part.")
	return l


static func _piece(id: String) -> Array[String]:
	var l: Array[String] = []
	if id == "bougies":
		l.append("Moteur à essence, pour [b]chaque cylindre[/b] : %s." % ", puis ".join(_gestes([[GestesPieces.BOUGIES_E[0].lab, "main"], [GestesPieces.BOUGIES_E[1].lab, "cliquet"], [GestesPieces.BOUGIES_E[2].lab, "cliquet"]])))
		l.append("Une seule fois pour le jeu : %s. Bougie trop ouverte ou trop fermée : le moteur a des ratés." % _g("Contrôler l'écartement des électrodes de la bougie neuve", "main"))
		l.append("Toujours cylindre par cylindre : %s. Trop serrée, elle abîme le filetage de la culasse." % ", puis ".join(_gestes([[GestesPieces.BOUGIES_E[3].lab, "cle_dyn"], [GestesPieces.BOUGIES_E[4].lab, "cliquet"], [GestesPieces.BOUGIES_E[5].lab, "main"]])))
		l.append("Moteur diesel, ce sont des bougies de préchauffage : %s." % ", puis ".join(_gestes([[GestesPieces.BOUGIES_D[0].lab, "cliquet"], [GestesPieces.BOUGIES_D[1].lab, "cliquet"], [GestesPieces.BOUGIES_D[2].lab, "cle_dyn"], [GestesPieces.BOUGIES_D[3].lab, "cliquet"]])))
		return l
	if id == "courroie_acc":
		l.append("%s. Sans ce repérage, pas question de détendre la courroie : on ne saurait plus la remettre." % _g("Repérer le passage de la courroie", "main"))
		var c := GestesPieces.COURROIE.map(func(x: Array) -> String: return _g(x[1], "pinces" if str(x[1]).begins_with("Bloquer") else ("cliquet" if x[0] == "tendeur" else "main")))
		l.append("%s : le ressort du tendeur est puissant, la goupille le tient." % ", puis ".join(c.slice(0, 2)))
		l.append("%s. Un galet qui grogne userait la courroie neuve." % ", puis ".join(c.slice(2, 4)))
		l.append("%s." % ", puis ".join(c.slice(4)))
		return l
	var sp: Dictionary = GestesPieces.SPECS[id]
	var fix: Array = sp.fix
	var outil := str(sp.get("fix_outil", "cliquet"))
	var dep := str(sp.get("dep_outil", outil))
	var seule: bool = sp.has("cover") or fix.is_empty() or not dep in ["main", outil]     # sinon, la dernière fixation libère la pièce
	if not fix.is_empty():
		var nom := str(sp.fix_nom)
		l.append("%s%s." % [_g(str(sp.get("fix_lab", "Dévisser")), outil), " · %s%s%s" % [nom.to_lower(), " (%d)" % fix.size() if fix.size() > 1 else "", "" if seule else ". La dernière libère la pièce usée"]])
	if sp.has("cover"):
		l.append("%s." % _g("Déposer %s" % str(sp.cover.nom).to_lower(), "main"))
	if seule:
		l.append("%s." % _g(str(sp.dep_lab), str(sp.get("dep_outil", "main"))))
	l.append("%s." % _g(str(sp.pose_lab), "bidon" if sp.get("recipient", false) else ("cle_dyn" if id in OutilsGeste.POSE_DYN else "main")))
	if sp.has("cover"):
		l.append("%s." % _g("Reposer %s" % str(sp.cover.nom).to_lower(), "main"))
	if not fix.is_empty():
		l.append("%s%s." % [_g(str(sp.get("fix_re", "Revisser")), outil), ", toutes les fixations" if fix.size() > 1 else ""])
	return l


static func _vidange(ids: Array) -> Array[String]:
	var huile := ids.has("huile")
	var l: Array[String] = ["%s, posé contre le mur, puis %s à la commande sur la colonne." % [_g("Prendre le bac de vidange", "main"), _g("Lever le pont élévateur")],
		"Sous la voiture : %s. Sans lui, l'huile irait par terre." % _g("Placer le bac sous le carter", "main")]
	if huile:
		l.append("%s : l'huile coule, noire si elle est vieille. Laissez-la s'écouler jusqu'au bout." % _g("Dévisser le bouchon de vidange", "cliquet"))
	if ids.has("filtre_huile"):
		l.append("Pendant ce temps, le filtre : %s." % ", puis ".join(_gestes([["Dévisser l'ancien filtre à huile", "cle_filtre"], ["Huiler le joint du filtre neuf", "main"], ["Visser le filtre neuf (serrage à la main)", "main"]])))
	if huile:
		l.append("Quand plus rien ne coule : %s." % _g("Revisser le bouchon (joint neuf) et le serrer au couple", "cliquet"))
	l.append("%s, puis %s." % [_g("Retirer le bac et le vider dans le fût d'huile usagée", "main"), _g("Baisser le pont élévateur")])
	if huile:
		l.append("%s, puis sur le moteur %s." % [_g("Ouvrir le capot"), ", puis ".join(_gestes([["Ouvrir le bouchon de remplissage d'huile", "main"], ["Placer l'entonnoir dans l'orifice de remplissage", "main"]]))])
		l.append("Maintenez %s : %s. L'écran donne la quantité du moteur : relâchez quand vous l'atteignez, sans la dépasser." % [Reglages.nom_touche("interagir"), _g("Verser l'huile neuve", "bidon")])
		l.append("%s, %s, puis %s : le niveau doit être entre MINI et MAXI. Trop haut ? La jauge propose d'aspirer l'excédent." % [_g("Retirer l'entonnoir", "main"), _g("Refermer le bouchon de remplissage", "main"), _g("Retirer et lire la jauge à huile", "main")])
	return l


static func _roues(ids: Array) -> Array[String]:
	var l: Array[String] = []
	var d := _gestes(DEPOSE_ROUE)
	l.append("Roues au sol, sinon elles tournent avec la clé : %s, d'un quart de tour." % d[0])
	l.append("%s, %s, puis %s." % [d[1], d[2], d[3]])
	l.append("Écrou par écrou sur la première roue seulement. Sur les autres, un geste les fait tous : %s." % ", ".join(_gestes(ROUES_SUIVANTES)))
	if ids.has("pneus"):
		l.append("Sur chacune des quatre roues : %s." % _g("Monter un pneu neuf (machine à pneus)", "machine"))
	var plaq := ids.has("plaq_av") or ids.has("plaq_ar")
	var disq := ids.has("disq_av") or ids.has("disq_ar")
	if plaq or disq:
		l.append("Des deux côtés, l'étrier : %s." % ", ".join(_gestes([["Dévisser la vis de l'étrier", "cliquet"], ["Basculer l'étrier", "main"], ["Sortir les plaquettes", "main"]])))
	if disq:
		l.append("Le disque est derrière le support : %s." % ", ".join(_gestes([["Dévisser la vis du support d'étrier", "cliquet"], ["Déposer le disque", "main"], ["Poser le disque neuf", "main"], ["Revisser la vis du support d'étrier", "cliquet"]])))
	if plaq:
		l.append("%s : les plaquettes neuves sont plus épaisses. Puis %s." % [_g("Repousser le piston", "presse"), _g("Poser les plaquettes neuves", "main")])
	if plaq or disq:
		l.append("%s, puis %s." % [_g("Remettre l'étrier en place", "main"), _g("Revisser la vis de l'étrier", "cliquet")])
	if ids.has("plaq_ar") or ids.has("disq_ar"):
		l.append("Freins arrière à tambour (petites voitures) : %s." % ", ".join(_gestes([["Déposer le tambour", "main"], ["Décrocher les ressorts et sortir les mâchoires", "pinces"], ["Monter les mâchoires neuves et accrocher les ressorts", "pinces"], ["Remettre le tambour", "main"]])))
	for id: String in ids:
		if GestesFreins.LIAISON.has(id):
			l.append("Des deux côtés : %s, puis %s." % [_g(GestesFreins.LIAISON[id][0], "cliquet"), _g(GestesFreins.LIAISON[id][1], "cliquet")])
	var r := _gestes(REPOSE_ROUE)
	l.append("%s, %s, puis %s." % [r[0], r[1], r[2]])
	l.append("%s : l'écran impose l'ordre, pour que la roue plaque bien." % r[3])
	if plaq or disq:
		l.append("Au volant : %s jusqu'à ce qu'elle soit ferme. L'oublier, c'est une voiture qui ne freine pas au premier coup de pédale." % _g("Pomper la pédale de frein"))
	return l


## Outils à prendre à la servante pour ces pièces.
static func outils(ids: Array) -> Array[String]:
	var l: Array[String] = []
	for id: String in ids:
		for x in OutilsGeste.pour_piece(id):
			var nom := str(Outillage.NOMS.get(x, OutilsGeste.NOMS.get(x, x))).to_lower()
			if not l.has(nom):
				l.append(nom)
	return l


## Ce qui fait baisser la note, et les précautions.
static func notes(ids: Array) -> Array[String]:
	var l: Array[String] = []
	if ids.has("huile"):
		l.append("Note du client : −2 si le niveau d'huile est trop haut ou trop bas, −1 s'il n'est pas contrôlé à la jauge.")
	if ids.any(func(id: String) -> bool: return GestesPieces.SPECS.has(id) or id in ["bougies", "plaq_av", "plaq_ar", "disq_av", "disq_ar", "pneus"]):
		l.append("Une vis, un clip ou un écrou oublié dans le bac magnétique : −1 chacun, −3 au plus.")
	if ids.any(func(id: String) -> bool: return str(Catalogues.piece(id).outil) == "cle_dyn"):
		var o: Dictionary = ReglesAtelier.outils_catalogue().cle_dyn
		l.append("La clé dynamométrique est indispensable : %s chez Pièces Auto Express, si votre garage ne la fournit pas." % Partie.euros(float(o.prix)))
	if ids.has("courroie_dist"):
		l.append("Certains moteurs ont une chaîne : ils n'ont pas de kit à changer. Une distribution mal montée casse le moteur.")
	if ids.has("batterie"):
		l.append("Comme en vrai, commencez par la borne moins (−) et finissez par elle.")
	if ids.has("liquide_frein"):
		l.append("Le liquide de frein attrape l'humidité de l'air : on le change tous les deux ans environ.")
	return l


## Pièces de ce niveau qu'aucun client ne demande par leur nom : on les trouve au diagnostic.
static func pieces_du_diagnostic(niv: int) -> Array:
	var demandees := {}
	for t: Array in Catalogues.modeles_travaux():
		for id: String in t[2]:
			demandees[id] = true
	return Catalogues.pieces().filter(func(p: Dictionary) -> bool: return int(p.niv) == niv and not demandees.has(p.id) and (p.zone == "roue" or GestesPieces.SPECS.has(p.id))).map(func(p: Dictionary) -> String: return p.id)


## Fenêtre du pas à pas ; « Retour » rouvre le guide au même onglet.
static func ouvrir(a: Atelier, titre: String, ids: Array, onglet := "") -> Panneau:
	var p := Panneau.creer(titre, "Pas à pas · pièces : %s" % ", ".join(ids.map(func(id: String) -> String: return str(Catalogues.piece(id).nom).to_lower())), 860.0)
	var c := p.corps()
	p.texte(c, "[b]Outils à la servante :[/b] %s." % ", ".join(outils(ids)))
	var l := etapes(ids)
	for i in l.size():
		p.texte(c, "[color=#fbb83f][b]%d.[/b][/color] %s" % [i + 1, l[i]])
	for n: String in notes(ids):
		p.texte(c, "[color=#f0a050]%s[/color]" % n)
	p.bouton_pied("Retour au guide", func() -> void:
		p.fermer()
		var g := GuideAtelier.ouvrir(a)
		if onglet != "":
			g.montrer_onglet(onglet))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
