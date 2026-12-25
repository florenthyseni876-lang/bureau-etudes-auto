extends SuiteTests
## Tests du domaine « pannes » (lot 4c) : diagnostic des 59 symptômes (indices d'essai, codes de la valise, inspection)
## identique à la version web, scénarios types de panne (note, facture, paie : tests/domaines/pannes_references.json,
## produit par pannes_references.js depuis le jeu web), essai sur route conduit dans la ville, choix des pannes des clients.

const REFERENCES := "res://tests/domaines/pannes_references.json"

var _refs := {}



## Chaque test commence employé comme mécanicien au Garage du Coin (le lot carrière démarre sans emploi, comme le web).
func _nouveau_jeu() -> void:
	await super._nouveau_jeu()
	if jeu.has_meta("carriere"):
		(jeu.get_meta("carriere") as Carriere).embaucher("meca")


func tests() -> Array:
	return [
		["Chaque symptôme a une cause trouvable (indices, valise, inspection = web)", _test_symptomes],
		["Fiche de diagnostic : symptôme, indices, moyens de chercher ; « Rendre » seulement après la cause", _test_fiche],
		["Scénarios types : note, facture, paie identiques au web", _test_scenarios],
		["Essai sur route conduit : indices, kilomètres, expérience", _test_essai],
		["Pannes des clients : niveau, carburant, boîte de vitesses", _test_choix],
	]


func _ref(cle: String) -> Array:
	if _refs.is_empty():
		_refs = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	return _refs.get(cle, [])


static func _egal(a: float, b: float, tol: float = 0.005) -> bool:
	return absf(a - b) <= tol


## Ordre de panne réglé comme dans pannes_references.js : tout à 20 %, coupable 95 %, fausses pistes 50 %, dégâts en chaîne 85 %.
func _ordre(symp: String, mdl: String) -> Dictionary:
	var y := ReglesAtelier.symptome(symp)
	var parts := {}
	for p: Dictionary in Catalogues.pieces():
		parts[p.id] = {"u": 20, "u0": 20} if PiecesAuto.applique(mdl, p.id) else {"u": 0, "u0": 0, "na": 1}
	parts[y.c] = {"u": 95, "u0": 95}
	for id: String in y.get("red", []):
		if not parts[id].has("na"):
			parts[id] = {"u": 50, "u0": 50}
	for id: String in y.get("ch", []):
		if not parts[id].has("na"):
			parts[id] = {"u": 85, "u0": 85}
	var t := PiecesAuto.tuple(mdl)
	return {"id": "p", "zone": "garage1", "mdl": mdl, "kind": t[2], "fp": ReglesAtelier.facteur_type(str(t[2])), "taux": 62.0, "ordre": [], "type": "symptome",
		"symp": {"id": y.id, "txt": y.txt, "c": y.c, "dn": y.dn}, "parts": parts, "done": {}, "rem": {}, "reemp": {}, "comp": {}, "rend": false, "promis": 1e9,
		"clues": [], "insp": {}}


func _test_symptomes() -> Array:
	var ecarts: Array[String] = []
	var n := 0
	var sans_moyen: Array[String] = []
	var par_moyen := {"inspection": 0, "valise": 0, "essai": 0}
	for r: Dictionary in _ref("essais"):
		n += 1
		var o := _ordre(str(r.symp), str(r.mdl))
		for s: String in Diagnostic.situations():
			var g := Diagnostic.indices(o, s)
			var w: Array = r.situations.get(s, [])
			if g != w:
				ecarts.append("%s/%s indices %s ≠ %s" % [r.symp, s, g, w])
		if Diagnostic.codes(o) != (r.codes as Array):
			ecarts.append("%s codes %s ≠ %s" % [r.symp, Diagnostic.codes(o), r.codes])
		var insp := Diagnostic.inspection(o, str(o.symp.c))
		if insp != str(r.inspection):
			ecarts.append("%s inspection « %s » ≠ « %s »" % [r.symp, insp, r.inspection])
		var m := Diagnostic.moyens(o)
		if m.is_empty():
			sans_moyen.append(str(r.symp))
		for k: String in m:
			par_moyen[k] = int(par_moyen[k]) + 1
	var ok := ecarts.is_empty() and sans_moyen.is_empty() and n == Catalogues.symptomes().size()
	return [ok, "%d symptômes : indices par situation, codes de la valise et texte d'inspection comparés au web, écarts : %d%s ; cause trouvable par l'inspection %d, la valise %d, l'essai %d ; sans moyen : %s" % [
		n, ecarts.size(), " — " + "; ".join(ecarts.slice(0, 3)) if not ecarts.is_empty() else "", par_moyen.inspection, par_moyen.valise, par_moyen.essai,
		"aucun" if sans_moyen.is_empty() else ", ".join(sans_moyen)]]


## La fiche de chaque symptôme : tant que la cause est inconnue, ni « Rendre la voiture » ni la pièce coupable montrée du doigt ; une fois
## inspectée, les étapes de sa réparation, dégâts en chaîne compris (js/61).
func _test_fiche() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	var ecarts: Array[String] = []
	for r: Dictionary in _ref("essais"):
		var o := _ordre(str(r.symp), str(r.mdl))
		o.merge({"marque": "Marque", "modele": "Modèle", "nom": "", "client": "M. Test", "st": {"capot": 0, "av": 0, "ar": 0}})
		var t := "\n".join(FichePanne.recherche(a, o))
		var c := str(o.symp.c)
		if "Rendre" in t or FichePanne._nom(o, c).to_lower() in t.to_lower().replace(str(o.symp.txt).to_lower(), "") or not str(o.symp.txt) in t or Diagnostic.trouvee(o) or not Diagnostic.a_remplacer(o).is_empty():
			ecarts.append("%s : fiche de recherche" % r.symp)
		if not Diagnostic.suspects(o).has(c) or not "Inspecter" in t:
			ecarts.append("%s : la cause n'est pas parmi les endroits à inspecter" % r.symp)
		o.insp[c] = 1
		var chaine: Array = Diagnostic.symptome_de(o).get("ch", []).filter(func(id: String) -> bool: return not o.parts[id].has("na"))
		if Diagnostic.a_remplacer(o) != [c]:
			ecarts.append("%s : à changer %s" % [r.symp, Diagnostic.a_remplacer(o)])
		for id: String in chaine:
			o.insp[id] = 1
		if Diagnostic.a_remplacer(o) != [c] + chaine:
			ecarts.append("%s : dégâts en chaîne %s" % [r.symp, Diagnostic.a_remplacer(o)])
	# en jeu : du premier indice à la voiture rendue
	if jeu.mode == "volant":            # au volant, la fiche ne garde que l'étape en cours
		jeu.descendre()
	a.stats.rendues = 5
	a.xp["electricite"] = 260.0
	a.inventaire.outils["valise"] = 1
	var o := a.faire_venir_client(true, {"symp": "voyant", "mdl": "clio4", "rend": false})
	a.accepter(o)
	var v := a.voiture_de(o)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 2.0, 0.0)
	await _images(2)
	var f0 := PanneauxAtelier._fiche_ordres(a)
	var comptoir: String = a.jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom == "atelier:garage1:comptoir")[0].texte()
	o.st.capot = 1
	a.lire_valise(o)
	a.inspecter(o, "batterie")
	var f1 := PanneauxAtelier._fiche_ordres(a)
	PanneauxAtelier.point(a, o, "capot")
	var bouton: bool = _bouton_de("Alternateur", "Inspecter")
	Interface.fermer_tout()
	var f2 := PanneauxAtelier._fiche_ordres(a)
	var etagere: bool = "alternateur" in a.besoins("garage1")[0] + a.besoins("garage1")[1]
	a.inventaire.ajouter({"k": "neuve", "id": "alternateur", "src": "achat", "paye": 0.0})
	var en_main := PanneauxAtelier._fiche_ordres(a)
	a.demonter(o, "alternateur")
	a.monter(o, "alternateur")
	o.st.capot = 0
	var f3 := PanneauxAtelier._fiche_ordres(a)
	if "Rendre" in f0 or "Rendre" in f1 or comptoir.begins_with("Rendre") or not "Rien de relevé" in f0:
		ecarts.append("en jeu, au départ : %s | comptoir : %s" % [f0, comptoir])
	if not "Valise :" in f1 or not "Batterie (" in f1 or not "✓[/color] [color=#9aa0a8]Lire la valise" in f1:
		ecarts.append("en jeu, indices : " + f1)
	if not bouton or not etagere or not "en cause : alternateur" in f2 or not "▶ Commander à l'ordinateur du bureau (pas en stock) : alternateur" in f2 or not "○ Déposer : Alternateur" in f2 or not "Rendre la voiture" in f2:
		ecarts.append("en jeu, cause trouvée (bouton %s, étagère %s) : %s" % [bouton, etagere, f2])
	if not "▶ Déposer : Alternateur" in en_main or "Commander" in en_main:
		ecarts.append("en jeu, pièce en main : " + en_main)
	if not "▶ Rendre la voiture" in f3:
		ecarts.append("en jeu, réparée : " + f3)
	return [ecarts.is_empty(), "%d symptômes : aucune fiche ne propose de rendre la voiture ni ne nomme la coupable avant l'inspection ; en jeu : valise, batterie vue, alternateur trouvé, déposé, changé, puis « Rendre la voiture » ; écarts : %s" % [
		_ref("essais").size(), "aucun" if ecarts.is_empty() else " ; ".join(ecarts.slice(0, 4))]]


## Appuie sur le bouton `texte` de la carte dont le titre commence par `titre`.
func _bouton_de(titre: String, texte: String) -> bool:
	for c: Node in Interface.panneau_actif().find_children("*", "PanelContainer", true, false):
		var labels := c.find_children("*", "Label", true, false)
		if not labels.is_empty() and (labels[0] as Label).text.begins_with(titre):
			for b: Button in c.find_children("*", "Button", true, false):
				if b.text == texte:
					b.pressed.emit()
					return true
	return false


## Six scénarios types rendus par l'atelier (bonne réparation, mauvaise pièce, dégâts en chaîne laissés ou réparés,
## pièce invisible trouvée à la valise, turbo) : facture, note, expérience, paie et réputation = version web.
func _test_scenarios() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	var ecarts: Array[String] = []
	var bilan: Array[String] = []
	for r: Dictionary in _ref("cas"):
		a.reputation = 10.0
		a.xp = {}
		a.stats.rendues = 5
		var o := a.faire_venir_client(true, {"symp": r.symp, "mdl": r.mdl, "rend": false})
		a.accepter(o)
		var modele := _ordre(str(r.symp), str(r.mdl))
		o.parts = modele.parts
		o.fp = modele.fp
		o.promis = 1e9
		o.comp = (r.opts.get("comp", {}) as Dictionary).duplicate()
		for id: String in r.opts.done:
			o.done[id] = 1
		var argent0 := Partie.argent
		var job := a.rendre(o)
		if job.is_empty():
			ecarts.append("%s : pas rendue (%s)" % [r.symp, a.pret_a_rendre(o)])
			continue
		bilan.append("%s %d★ %s" % [r.titre, int(job.note), Partie.euros(Partie.argent - argent0)])
		for k: String in ["note", "facture", "mainOeuvre", "pay", "pourboire", "rep"]:
			if not _egal(float(job[k]), float(r[k])):
				ecarts.append("%s (%s) %s %.2f ≠ %.2f" % [r.symp, r.titre, k, float(job[k]), float(r[k])])
		if not _egal(Partie.argent - argent0, float(r.gain)):
			ecarts.append("%s gain %.2f ≠ %.2f" % [r.symp, Partie.argent - argent0, float(r.gain)])
		for k: String in r.comp:
			if not _egal(float(job.competences.get(k, 0.0)), float(r.comp[k])):
				ecarts.append("%s expérience %s %s ≠ %s" % [r.symp, k, job.competences.get(k, 0), r.comp[k]])
		if bool(job.resolu) == bool(r.nonResolu):
			ecarts.append("%s résolu %s" % [r.symp, job.resolu])
		Interface.fermer_tout()
		await _images(2)
	return [ecarts.is_empty() and bilan.size() == 6, "%s ; écarts : %s" % [" · ".join(bilan), "aucun" if ecarts.is_empty() else "; ".join(ecarts)]]


## Frottement au freinage d'une Montbel 28 : le joueur sort la voiture du garage, accélère puis freine franchement ;
## l'indice « Au freinage » est relevé, l'essai se termine quand il descend (kilomètres, diagnostic +5).
func _test_essai() -> Array:
	var a := jeu.atelier
	a.stats.rendues = 5
	var o := a.faire_venir_client(true, {"symp": "frott", "mdl": "p208", "rend": false})
	a.accepter(o)
	var v := a.voiture_de(o)
	var g := jeu.garage
	# sur la rue, loin du garage, dans le sens de la voie
	v.placer(g.depart_client, g.cap_depart_client)
	jeu.voiture.placer(g.depart_client + Vector3(0, 0, 40), g.cap_depart_client)
	await _images(5)
	jeu.monter(v)
	await _images(5)
	var commence := not a.essai.ess.is_empty()
	v.commande_externe = {"gaz": 1.0, "volant": 0.0}
	var t := 0.0
	while v.vitesse_kmh() < 45.0 and t < 12.0:
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {"gaz": -1.0, "volant": 0.0}
	t = 0.0
	while v.vitesse_kmh() > 1.0 and t < 8.0:
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {}
	await _images(10)
	var km0 := float(o.km)
	var indices: Array = (a.essai.ess.get("lines", []) as Array).duplicate()
	await _appuyer("voiture")
	await _images(3)
	var panneau := Interface.panneau_actif() as Panneau
	var fin: bool = panneau != null and panneau.titre == "Essai terminé" and int(o.essai) == 1 and _egal(float(o.comp.get("diagnostic", 0.0)), 5.0)
	var frein := (o.clues as Array).any(func(c: String) -> bool: return c.begins_with("Au freinage"))
	Interface.fermer_tout()
	var ok := commence and frein and fin
	return [ok, "essai commencé hors du garage : %s ; indices : %s ; fin à la descente : %s (km %d → %d, diagnostic +%d)" % [
		commence, " | ".join(indices) if not indices.is_empty() else "aucun", fin, int(km0), int(o.km), int(o.comp.get("diagnostic", 0))]]


## 300 clients d'un mécanicien expérimenté (après 3 voitures, 30 % de pannes) : chaque panne est possible sur la voiture
## (pièces présentes, carburant, type de boîte) et à la portée du joueur (niveau de diagnostic).
func _test_choix() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var niv := 3
	var ctx := {"zone": "garage1", "employeur": {"niveauxAutorises": 10}, "niveaux": func(_c: String) -> int: return niv, "rendues": 5,
		"vidange_vue": true, "seq": 1, "ot": 600.0, "abs": 2040.0, "taux": 62.0, "pannes": true}
	var pannes := 0
	var differentes := {}
	var ecarts: Array[String] = []
	for i in 300:
		ctx.zone = ["garage1", "garage2", "garage3", "garage4"][i % 4]
		var o := ReglesAtelier.creer_ordre(ctx, {}, rng)
		if not (o.get("symp") is Dictionary):
			continue
		pannes += 1
		var y := ReglesAtelier.symptome(str(o.symp.id))
		differentes[y.id] = true
		if not PiecesAuto.applique(str(o.mdl), str(y.c)) or not PiecesAuto.carburant_ok(str(o.mdl), y) or int(y.dn) > niv:
			ecarts.append("%s sur %s" % [y.id, o.mdl])
		if float(o.parts[y.c].u) < 92.0:
			ecarts.append("%s : coupable usé à %d %%" % [y.id, int(o.parts[y.c].u)])
	var part := float(pannes) / 300.0
	var ok := ecarts.is_empty() and part > 0.2 and part < 0.4 and differentes.size() >= 15
	return [ok, "%d pannes sur 300 clients (%d %%, web : 30 %%), %d symptômes différents, tous possibles sur la voiture et au niveau %d de diagnostic ; écarts : %s" % [
		pannes, int(part * 100.0), differentes.size(), niv, "aucun" if ecarts.is_empty() else "; ".join(ecarts.slice(0, 4))]]
