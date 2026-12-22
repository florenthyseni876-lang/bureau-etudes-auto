extends SuiteTests
## Lot 4b — Gestes détaillés de l'atelier (scripts/atelier/gestes/), sur les ancres des carrosseries du lot 1.
## Recette (PLAN.md) : scénarios des gestes de js/46 (plaquettes complètes, freins arrière à tambour, freinage complet),
## durées de maintien de la version web, blocages et malus du bac magnétique, à la souris (visée réelle) et par action.

const REFERENCES := "res://tests/domaines/atelier_references.json"

var _refs := {}


func tests() -> Array:
	return [
		["Plaquettes avant aux gestes, du comptoir au paiement (208)", _test_plaquettes],
		["Freinage avant complet : plaquettes et disques (Golf VII)", _test_freinage_complet],
		["Freins arrière à tambour : mâchoires (Clio IV)", _test_tambours],
		["Écrou oublié dans le bac magnétique : malus et remarque", _test_bac],
		["Quatre pneus à la machine, du comptoir au paiement (Mégane III)", _test_pneus],
		["Durées de maintien de la version web", _test_durees],
	]


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _ref(cle: String) -> Array:
	if _refs.is_empty():
		_refs = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	return _refs.get(cle, [])


func _interactif(o: Dictionary, nom: String) -> Interactif:
	var plein := "freins:%s:%s" % [o.id, nom]
	for it: Interactif in jeu.interactions.liste:
		if it.nom == plein:
			return it
	return null


## Exécute un geste par son identifiant (comme MWG.run des tests web) : il doit être proposé et permis.
func _faire(o: Dictionary, nom: String, journal: Array[String]) -> bool:
	var it := _interactif(o, nom)
	if it == null:
		journal.append("geste « %s » introuvable" % nom)
		return false
	if not it.est_visible():
		journal.append("geste « %s » non proposé" % nom)
		return false
	var r := it.pourquoi_pas()
	if r != "":
		journal.append("« %s » refusé : %s" % [it.texte(), r])
		return false
	it.action.call()
	await _images(1)
	return true


## Client accepté au comptoir, pièces prises à l'étagère, voiture posée sur le pont (au sol).
func _preparer(tpl: String, mdl: String, journal: Array[String]) -> Dictionary:
	var a := jeu.atelier
	var g := jeu.garage
	a.stats.rendues = 5
	a.xp = {"freinage": 200.0}
	# employé mécanicien au Garage du Coin (le lot carrière démarre sans emploi, comme le web)
	var m := Catalogues.emploi("meca")
	a.fournisseur_employeur = func() -> Dictionary: return {"id": "meca", "nom": str(m.nom), "lieu": str(m.lieu), "zone": m.zone,
		"part": float(m.part), "paie": str(m.paie), "niveauxAutorises": int(m.niv), "net": bool(m.get("net", false))}
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	await _appuyer("voiture")
	var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": mdl, "rend": false})
	await _images(2)
	a.client.global_position = g.place_client
	a.client.chemin.clear()
	await _images(2)
	if not await _geste(g.comptoir, "atelier:garage1:comptoir", 0.0, journal, Vector3(0, 0, 1), 1.0) or not _panneau().appuyer("Accepter le travail"):
		journal.append("comptoir")
		return {}
	await _images(2)
	if not await _geste(g.etagere, "atelier:garage1:etagere", 0.0, journal, Vector3(0, 0, 1), 1.0) or not _panneau().appuyer("Prendre les pièces des ordres en cours"):
		journal.append("étagère")
		return {}
	await _images(2)
	Interface.fermer_tout()
	var vc := a.voiture_de(o)
	var pont := g.pont
	vc.placer(Vector3(pont.global_position.x, 0, pont.global_position.z), pont.global_rotation.y)
	await _images(10)
	return o


func _lever(o: Dictionary) -> void:
	var vc := jeu.atelier.voiture_de(o)
	jeu.garage.pont.regler_hauteur(PontElevateur.HAUT, vc)
	await _images(4)


func _baisser(o: Dictionary, journal: Array[String]) -> bool:
	var pont := jeu.garage.pont
	var r := pont.raison_baisser()
	if r != "":
		journal.append("baisser : " + r)
		return false
	pont.regler_hauteur(0.0, jeu.atelier.voiture_de(o))
	await _images(4)
	return true


## Roues d'un essieu : écrous desserrés au sol, pont levé, écrous retirés, roues déposées.
func _deposer_roues(o: Dictionary, coins: Array, journal: Array[String], deja_leve := false) -> bool:
	var g := jeu.atelier.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)[0] as GestesFreins
	if not deja_leve:
		for i: int in coins:
			for j in (g.e.w[i].n as Array).size():
				if int(g.e.w[i].n[j]) != 3:
					continue   # déjà desserré (visée réelle)
				if not await _faire(o, "ecrou:%d:%d" % [i, j], journal):
					return false
		await _lever(o)
	for i: int in coins:
		for j in (g.e.w[i].n as Array).size():
			if not await _faire(o, "ecrou:%d:%d" % [i, j], journal):
				return false
		if not await _faire(o, "roue:%d" % i, journal):
			return false
	return true


## Roues reposées, écrous vissés, pont baissé, serrage au couple en étoile.
func _reposer_roues(o: Dictionary, coins: Array, journal: Array[String], oublier := -1) -> bool:
	var g := jeu.atelier.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)[0] as GestesFreins
	for i: int in coins:
		if not await _faire(o, "roue:%d" % i, journal):
			return false
		for j in (g.e.w[i].n as Array).size():
			if i == coins[0] and j == oublier:
				continue
			if not await _faire(o, "ecrou:%d:%d" % [i, j], journal):
				return false
	if not await _baisser(o, journal):
		return false
	for i: int in coins:
		var n := (g.e.w[i].n as Array).size()
		for j: int in g._ordre_etoile(n):
			if i == coins[0] and j == oublier:
				continue
			if not await _faire(o, "ecrou:%d:%d" % [i, j], journal):
				return false
	return true


## Frein à disque d'un coin : vis de l'étrier, étrier basculé, plaquettes, piston, [disque], remontage.
func _frein_disque(o: Dictionary, i: int, disque: bool, journal: Array[String]) -> bool:
	var pas := ["vis_et:%d:0" % i, "vis_et:%d:1" % i, "etrier:%d" % i, "plaquettes:%d" % i, "piston:%d" % i]
	if disque:
		pas.append_array(["vis_br:%d:0" % i, "vis_br:%d:1" % i, "disque:%d" % i, "disque:%d" % i, "vis_br:%d:0" % i, "vis_br:%d:1" % i])
	pas.append_array(["plaquettes:%d" % i, "etrier:%d" % i, "vis_et:%d:0" % i, "vis_et:%d:1" % i])
	for p: String in pas:
		if not await _faire(o, p, journal):
			return false
	return true


func _rendre(o: Dictionary, journal: Array[String]) -> bool:
	var a := jeu.atelier
	var vc := a.voiture_de(o)
	var cour: Rect2 = a.garages["garage1"].cour
	var c := cour.get_center()
	vc.placer(Vector3(c.x, 0, c.y), PI * 0.5)
	await _images(10)
	var raison := a.pret_a_rendre(o)
	if raison != "":
		journal.append("voiture pas prête : %s" % raison)
		return false
	PanneauxAtelier.rendre(a, o)
	await _images(1)
	if _panneau() == null or not _panneau().appuyer("Rendre les clés"):
		journal.append("rendre : %s" % a.pret_a_rendre(o))
		return false
	await _images(2)
	return true


func _test_plaquettes() -> Array:
	var j: Array[String] = []
	var argent0 := Partie.argent
	var o := await _preparer("plaq_av", "p208", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var a := jeu.atelier
	var g := a.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)
	if g.is_empty():
		return [false, "la famille de gestes des freins n'est pas active sur l'ordre"]
	# visée réelle (souris) pour le premier écrou : le piéton vise, « E » au sol
	var vc := a.voiture_de(o)
	var it0 := _interactif(o, "ecrou:0:0")
	var vise := await _geste(it0.noeud, it0.nom, 0.6, j, vc.global_transform.basis.x, 0.9)
	if not vise:
		j.clear()   # la visée d'un écrou de 3 cm est difficile ; le geste est refait par action
	var nb_ecrous := ((g[0] as GestesFreins).e.w[0].n as Array).size()
	if not await _deposer_roues(o, [0, 1], j):
		return [false, "roues : " + "; ".join(j)]
	if int(o.st.av) != 1:
		return [false, "roues déposées mais l'essieu avant n'est pas « roues déposées »"]
	for i: int in [0, 1]:
		if not await _frein_disque(o, i, false, j):
			return [false, "frein %d : %s" % [i, "; ".join(j)]]
	if not o.done.has("plaq_av"):
		return [false, "plaquettes non comptées comme posées"]
	if not await _reposer_roues(o, [0, 1], j):
		return [false, "remontage : " + "; ".join(j)]
	var bl := a.blocage(o)
	if not bl.has("la pédale de frein n'a pas été pompée"):
		return [false, "la pédale à pomper n'est pas demandée (blocages : %s)" % ", ".join(bl)]
	if not await _faire(o, "pedale", j):
		return [false, "pédale : " + "; ".join(j)]
	bl = a.blocage(o)
	if not await _rendre(o, j):
		return [false, "; ".join(j) + " ; blocages : " + ", ".join(bl)]
	var ref: Dictionary = {}
	for r: Dictionary in _ref("paies"):
		if r.tpl == "plaq_av":
			ref = r
	if a.hist.is_empty():
		return [false, "voiture rendue mais rien dans l'historique"]
	var h: Dictionary = a.hist[0]
	var ok: bool = absf(float(h.facture) - float(ref.facture)) < 0.01 and int(h.note) == 5
	return [ok, "Peugeot 208 : %s écrous desserrés au sol, roues déposées, vis d'étrier, étrier basculé, plaquettes, piston, plaquettes neuves, remontage, serrage en étoile pont baissé, pédale pompée ; facture %s (web %s), %d★, gain %s, horloge +%d min (visée réelle du 1er écrou : %s)" % [
		nb_ecrous * 2, Partie.euros(float(h.facture)), Partie.euros(float(ref.get("facture", 0.0))), int(h.note),
		Partie.euros(Partie.argent - argent0), int(Partie.minute - 600.0), "oui" if vise else "non"]]


func _test_pneus() -> Array:
	var j: Array[String] = []
	var a := jeu.atelier
	var zone := a.zone_travail()
	if a.stock.qte(zone, "pneus") <= 0:
		a.stock.ajouter(zone, "pneus", 1)
	var o := await _preparer("pneus", "megane3", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var tous := [0, 1, 2, 3]
	if not await _deposer_roues(o, tous, j):
		return [false, "roues : " + "; ".join(j)]
	# la roue ne se repose pas avec son pneu usé
	var it := _interactif(o, "roue:0")
	if it.pourquoi_pas() == "":
		return [false, "la roue avant gauche se repose sans pneu neuf"]
	for i: int in tous:
		if not await _faire(o, "pneu:%d" % i, j):
			return [false, "pneu %d : %s" % [i, "; ".join(j)]]
	if not o.done.has("pneus"):
		return [false, "les quatre pneus neufs ne sont pas comptés comme posés"]
	if not await _reposer_roues(o, tous, j):
		return [false, "remontage : " + "; ".join(j)]
	var bl := a.blocage(o)
	if not await _rendre(o, j):
		return [false, "; ".join(j) + " ; blocages : " + ", ".join(bl)]
	var ref: Dictionary = {}
	for r: Dictionary in _ref("paies"):
		if r.tpl == "pneus":
			ref = r
	if a.hist.is_empty():
		return [false, "voiture rendue mais rien dans l'historique"]
	var h: Dictionary = a.hist[0]
	var ok: bool = absf(float(h.facture) - float(ref.facture)) < 0.01 and int(h.note) == 5
	return [ok, "Mégane III : 4 roues déposées, 4 pneus neufs à la machine (2,2 s chacun), roues reposées, serrage en étoile ; facture %s (web %s), %d★" % [
		Partie.euros(float(h.facture)), Partie.euros(float(ref.get("facture", 0.0))), int(h.note)]]


func _test_freinage_complet() -> Array:
	var j: Array[String] = []
	# des disques en stock à l'étagère (le stock de départ du lot 5 n'en a pas toujours)
	var a := jeu.atelier
	var zone := a.zone_travail()
	for id: String in ["disq_av", "plaq_av"]:
		if a.stock.qte(zone, id) <= 0:
			a.stock.ajouter(zone, id, 1)
	var o := await _preparer("frein_av", "golf7", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	if not await _deposer_roues(o, [0, 1], j):
		return [false, "roues : " + "; ".join(j)]
	for i: int in [0, 1]:
		if not await _frein_disque(o, i, true, j):
			return [false, "frein %d : %s" % [i, "; ".join(j)]]
	if not (o.done.has("plaq_av") and o.done.has("disq_av")):
		return [false, "pièces non posées : %s" % str(o.done.keys())]
	if not await _reposer_roues(o, [0, 1], j):
		return [false, "remontage : " + "; ".join(j)]
	await _faire(o, "pedale", j)
	var bl := jeu.atelier.blocage(o).filter(func(t: String) -> bool: return not t.contains("pont") and not t.contains("cour"))
	return [bl.is_empty(), "Golf VII : disques et plaquettes avant changés aux gestes (vis du support, disque déposé puis neuf) ; blocages restants : %s" % (", ".join(bl) if not bl.is_empty() else "aucun")]


func _test_tambours() -> Array:
	var j: Array[String] = []
	var o := await _preparer("plaq_ar", "clio4", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	if not await _deposer_roues(o, [2, 3], j):
		return [false, "roues : " + "; ".join(j)]
	for i: int in [2, 3]:
		for p: String in ["tambour:%d" % i, "machoires:%d" % i, "machoires:%d" % i, "tambour:%d" % i]:
			if not await _faire(o, p, j):
				return [false, "tambour %d : %s" % [i, "; ".join(j)]]
	if not o.done.has("plaq_ar"):
		return [false, "mâchoires non posées"]
	if not await _reposer_roues(o, [2, 3], j):
		return [false, "remontage : " + "; ".join(j)]
	await _faire(o, "pedale", j)
	var bl := jeu.atelier.blocage(o).filter(func(t: String) -> bool: return not t.contains("pont") and not t.contains("cour"))
	return [bl.is_empty(), "Clio IV (tambours arrière) : tambours déposés, mâchoires changées (pinces), tambours reposés ; blocages restants : %s" % (", ".join(bl) if not bl.is_empty() else "aucun")]


func _test_bac() -> Array:
	var j: Array[String] = []
	var o := await _preparer("plaq_av", "golf7", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	if not await _deposer_roues(o, [0, 1], j):
		return [false, "roues : " + "; ".join(j)]
	for i: int in [0, 1]:
		if not await _frein_disque(o, i, false, j):
			return [false, "frein : " + "; ".join(j)]
	if not await _reposer_roues(o, [0, 1], j, 2):
		return [false, "remontage : " + "; ".join(j)]
	await _faire(o, "pedale", j)
	var g := jeu.atelier.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)[0] as GestesFreins
	var m := g.malus()
	var rq := g.remarques()
	var ok := m == 1.0 and not rq.is_empty() and str(rq[0]).contains("écrou")
	return [ok, "un écrou de la roue avant gauche oublié dans le bac : malus %.0f, remarque « %s »" % [m, ", ".join(rq)]]


## Durées de maintien de js/46 (hold) : écrou au sol 0,55 s, écrou 0,5 s, couple 0,9 s, roue 0,8 s, vis d'étrier 1 s,
## étrier 0,6 s, plaquettes 0,5 s, piston 1,2 s, vis du support 1,1 s, disque 0,6 s, pédale 1,6 s.
func _test_durees() -> Array:
	var j: Array[String] = []
	# des disques en stock à l'étagère (le stock de départ du lot 5 n'en a pas toujours)
	var a := jeu.atelier
	var zone := a.zone_travail()
	for id: String in ["disq_av", "plaq_av"]:
		if a.stock.qte(zone, id) <= 0:
			a.stock.ajouter(zone, id, 1)
	var o := await _preparer("frein_av", "golf7", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var attendu := {"ecrou:0:0": 0.55, "roue:0": 0.8, "vis_et:0:0": 1.0, "etrier:0": 0.6, "plaquettes:0": 0.5, "piston:0": 1.2,
		"vis_br:0:0": 1.1, "disque:0": 0.6, "pedale": 1.6}
	var ecarts: Array[String] = []
	for nom: String in attendu:
		var it := _interactif(o, nom)
		if it == null:
			ecarts.append(nom + " introuvable")
			continue
		it.est_visible()   # met à jour la durée propre à l'état
		if absf(it.maintien - float(attendu[nom])) > 0.001:
			ecarts.append("%s %.2f s (web %.2f s)" % [nom, it.maintien, attendu[nom]])
	return [ecarts.is_empty(), "%d gestes vérifiés ; écarts : %s" % [attendu.size(), ", ".join(ecarts) if not ecarts.is_empty() else "aucun"]]
