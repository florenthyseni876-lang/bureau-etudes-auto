extends SuiteTests
## Lot 4b — Gestes détaillés de l'atelier (scripts/atelier/gestes/), sur les ancres des carrosseries du lot 1.
## Recette (PLAN.md) : scénarios des gestes de js/46 (plaquettes complètes, freins arrière à tambour, freinage complet),
## durées de maintien de la version web, blocages et malus du bac magnétique, à la souris (visée réelle) et par action.

const REFERENCES := "res://tests/domaines/atelier_references.json"

var _refs := {}


func tests() -> Array:
	return [
		["Plaquettes avant aux gestes, du comptoir au paiement (p208)", _test_plaquettes],
		["Freinage avant complet : plaquettes et disques (golf7)", _test_freinage_complet],
		["Freins arrière à tambour : mâchoires (clio4)", _test_tambours],
		["Écrou oublié dans le bac magnétique : malus et remarque", _test_bac],
		["Quatre pneus à la machine, du comptoir au paiement (megane3)", _test_pneus],
		["Viser un écrou : jamais la fenêtre « Roues » à sa place, autour des 4 roues, pont bas et levé (6 gabarits)", _test_viser_ecrous],
		["Batterie : cosses, bride, batterie neuve, du comptoir au paiement (C3)", _test_batterie],
		["Filtres à air et d'habitacle : clips, filtre usé au sol, filtre neuf (p208)", _test_filtres],
		["Bougies d'allumage, étape par étape (208 essence)", _test_bougies.bind("p208")],
		["Bougies de préchauffage, étape par étape (clio4 diesel)", _test_bougies.bind("clio4")],
		["Courroie d'accessoires : schéma, tendeur goupillé, courroie neuve", _test_courroie],
		["Embrayage : pont levé, boîte de vitesses déposée, embrayage neuf", _test_embrayage],
		["Liaison au sol : amortisseurs, rotules, roulements, cardans (golf7)", _test_liaison],
		["Toutes les pièces à la suite : essence en travers (p208)", _test_toutes.bind("p208")],
		["Toutes les pièces à la suite : diesel (clio4)", _test_toutes.bind("clio4")],
		["Toutes les pièces à la suite : moteur en long, propulsion (bmw320d)", _test_toutes.bind("bmw320d")],
		["Panne trouvée, réparée aux gestes : plaquettes au métal et disques abîmés, roues déjà déposées pour chercher (p208)", _test_panne_freins],
		["Panne trouvée : chaque pièce que l'aide envoie contrôler est marquée dans la fenêtre de l'endroit", _test_marques],
		["Panne trouvée : vidange de l'huile seule, puis filtre seul abîmé par la panne", _test_panne_huile],
		["Les 59 pannes : la cause et ses dégâts en chaîne ont tous leurs gestes, rien aux boutons", _test_pannes_toutes],
		["Deux voitures à la fois : mêmes freins, mêmes vidanges, chacune ses gestes, ses pièces et son bac", _test_deux_voitures],
		["Partie rechargée au milieu des gestes : pièce déposée et roue à moitié démontée se finissent", _test_recharge],
		["Protection sous moteur : quatre vis, tôle, pont bloqué", _test_protection],
		["Vue rapprochée : cadrage, menu, séries d'écrous, serrage en étoile, zones, retour", _test_vue],
		["Vue rapprochée à la souris : clic droit, menu, geste, Échap", _test_vue_souris],
		["Vue rapprochée à la manette : curseur au stick, A, croix, zones, B", _test_vue_manette],
		["Outils et douilles de la vue rapprochée : mêmes tailles que le web", _test_outils],
		["Durées de maintien de la version web", _test_durees],
		["Compartiment moteur détaillé : chaque geste tombe sur sa pièce d'origine (10 modèles)", _test_compartiment],
	]


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _ref(cle: String) -> Array:
	if _refs.is_empty():
		_refs = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	return _refs.get(cle, [])


func _interactif(o: Dictionary, nom: String) -> Interactif:
	var plein := ("%s:%s" % [o.id, nom]).insert(0, "pieces:" if nom.begins_with("p/") else "freins:").replace("p/", "")
	for it: Interactif in jeu.interactions.liste:
		if it.nom == plein:
			return it
	return null


## Exécute un geste par son identifiant (comme MWG.run des tests web) : il doit être proposé et permis.
var _ecrous_faits := 0             ## gestes d'écrou de roue faits par `_faire`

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
	_ecrous_faits += int(nom.begins_with("ecrou:"))
	await _images(1)
	return true


## Client accepté au comptoir, pièces prises à l'étagère, voiture posée sur le pont (au sol).
func _preparer(tpl: String, mdl: String, journal: Array[String]) -> Dictionary:
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())      # la servante a ses propres tests (outillage)
	var a := jeu.atelier
	var g := jeu.garage
	a.stats.rendues = 5
	# niveau 2 dans chaque compétence (le joueur a déjà fait ses classes) ; l'embrayage (niveau 4) règle le sien
	a.xp = {"freinage": 200.0, "moteur": 200.0, "entretien": 200.0, "electricite": 200.0, "liaison": 200.0, "transmission": 200.0}
	# employé mécanicien au Garage du Coin (le lot carrière démarre sans emploi, comme le web)
	if jeu.has_meta("carriere"):
		(jeu.get_meta("carriere") as Carriere).embaucher("meca")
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
	if not await _geste(g.etagere, "atelier:garage1:etagere", 0.0, journal, Vector3(0, 0, 1), 1.0) or not _panneau().appuyer("Prendre les pièces des voitures en cours"):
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
			if int(g.e.w[i].n[j]) == 0:
				continue   # retiré avec les autres : seule la première roue se fait écrou par écrou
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
			if i == coins[0] and j == oublier or int(g.e.w[i].n[j]) == 2:
				continue
			if not await _faire(o, "ecrou:%d:%d" % [i, j], journal):
				return false
	if not await _baisser(o, journal):
		return false
	for i: int in coins:
		var n := (g.e.w[i].n as Array).size()
		for j: int in g._ordre_etoile(n):
			if i == coins[0] and j == oublier or int(g.e.w[i].n[j]) == 3:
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


## Balayage de la visée, sans rien déplacer : l'œil partout où un joueur peut se tenir autour de la roue, debout ou baissé, le regard sur
## l'écrou exactement, puis à côté (2, 4 et 6 degrés, comme à la souris ou au stick). L'écrou qu'on peut faire gagne toujours sur la fenêtre des
## roues ; visé exactement, c'est lui et pas son voisin.
func _test_viser_ecrous() -> Array:
	var a := jeu.atelier
	var inter := jeu.interactions
	var total := 0
	var fenetres := {}
	var voisins := 0
	var rates: Array[String] = []
	var fenetre_utile := 0
	_expert(["pneus"])
	if jeu.mode == "volant":
		jeu.descendre()
	jeu.pieton.placer(Vector3(300.0, 0.0, 300.0), 0.0)
	a.gestes_detailles = true
	for mdl: String in ["clio4", "captur2", "p208", "bmw320d", "trafic3", "huracan"]:
		if Catalogues.voiture(mdl).is_empty():
			rates.append("modèle %s inconnu" % mdl)
			continue
		var o := a.faire_venir_client(true, {"travaux": ["pneus"], "mdl": mdl, "rend": false})
		a.accepter(o)
		var v := a.voiture_de(o)
		var pont := jeu.garage.pont
		v.placer(Vector3(pont.global_position.x, 0, pont.global_position.z), pont.global_rotation.y)
		await _images(6)
		for haut: bool in [false, true]:
			if haut:
				for g: GestesTravail in a.familles_de(o):
					if g is GestesFreins:
						for w: Dictionary in g.e.w:
							w.n = (w.n as Array).map(func(_x: int) -> int: return 1)      # desserrés au sol, à retirer pont levé
				await _lever(o)
			for i in 4:
				for it: Interactif in inter.liste.duplicate():
					if not it.nom.begins_with("freins:%s:ecrou:%d:" % [o.id, i]) or not it.est_visible() or it.pourquoi_pas() != "":
						continue
					var p := it.position()
					var dehors := v.global_transform.basis.x * (1.0 if v.to_local(p).x > 0.0 else -1.0)
					var long := v.global_transform.basis.z
					for dist: float in [0.55, 0.9, 1.4, 2.0]:
						for cote: float in [-1.2, -0.6, 0.0, 0.6, 1.2]:
							for h: float in [0.95, 1.62]:
								var oeil := p + (dehors * cos(cote) + long * sin(cote)) * dist
								oeil.y = h
								if oeil.distance_to(p) > it.portee:
									continue
								var droit := (p - oeil).normalized()
								var axe := droit.cross(Vector3.UP).normalized()
								for ecart: Vector2 in [Vector2.ZERO, Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2), Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4), Vector2(6, 0), Vector2(0, -6)]:
									var regard := droit.rotated(Vector3.UP, deg_to_rad(ecart.x)).rotated(axe, deg_to_rad(ecart.y))
									inter.cible = null      # un premier regard, sans l'avantage de la cible d'avant
									inter.mettre_a_jour(oeil, regard, 0.0, true)
									total += 1
									if inter.cible and inter.cible.nom == "pont" and ecart.length() > 5.0:
										continue                # à 2 m, 6 degrés sont 21 cm : on vise la commande du pont, derrière
									var c := inter.cible
									if c == null or not c.nom.begins_with("freins:%s:" % o.id):
										var cle := "%s %s" % [c.nom.get_slice(":", 2) if c else "rien", "exact" if ecart == Vector2.ZERO else "à %d°" % int(ecart.length())]
										fenetres[cle] = int(fenetres.get(cle, 0)) + 1
										if rates.size() < 4:
											rates.append("%s %s roue %d %s, œil à %.1f m, %.1f rad, %.2f m de haut, écart %s → %s" % [mdl, "levée" if haut else "au sol", i, it.nom.get_slice(":", 4), dist, cote, h, ecart, c.nom if c else "rien"])
									elif ecart == Vector2.ZERO and c != it:
										voisins += 1
				# la fenêtre reste accessible : regard sur le flanc du pneu (au moins 3 directions sur 12), du côté où elle est
				if i in [0, 2]:
					var roue: Node3D = v.carrosserie.roues[i]
					var ou := roue.global_position + v.global_transform.basis.x * 1.3
					ou.y = 1.62
					var atteinte := 0
					for q in 12:
						var bord := roue.global_position + (v.global_transform.basis.z * cos(q * TAU / 12.0) + Vector3.UP * sin(q * TAU / 12.0)) * 0.31
						inter.mettre_a_jour(ou, (bord - ou).normalized(), 0.0, true)
						atteinte += int(inter.cible != null and inter.cible.nom.contains(":roue_"))
					fenetre_utile += int(atteinte >= 3)
		jeu.garage.pont.regler_hauteur(0.0, v)
		await _images(2)
		a._fin_client(o)
		await _images(4)
	return [rates.is_empty() and voisins == 0 and total > 20000 and fenetre_utile == 24, "%d visées ; autre chose que les gestes des roues : %s ; écrou voisin à la place, visé exactement : %d ; fenêtre « Roues » atteinte en visant le pneu : %d sur 24 ; %s" % [total, fenetres, voisins, fenetre_utile, " | ".join(rates)]]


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
	return [ok, "p208 : %s écrous desserrés au sol, roues déposées, vis d'étrier, étrier basculé, plaquettes, piston, plaquettes neuves, remontage, serrage en étoile pont baissé, pédale pompée ; facture %s (web %s), %d★, gain %s, horloge +%d min (visée réelle du 1er écrou : %s)" % [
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
	_ecrous_faits = 0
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
	# première roue écrou par écrou (4 temps chacun), puis un geste par temps sur les trois autres
	var n := ((a.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)[0] as GestesFreins).e.w[0].n as Array).size()
	if _ecrous_faits != n * 4 + 3 * 4:
		return [false, "%d gestes d'écrou, attendu %d" % [_ecrous_faits, n * 4 + 12]]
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
	return [ok, "megane3 : 4 roues déposées, 4 pneus neufs à la machine (2,2 s chacun), roues reposées, serrage en étoile, %d gestes d'écrou ; facture %s (web %s), %d★" % [_ecrous_faits,
		Partie.euros(float(h.facture)), Partie.euros(float(ref.get("facture", 0.0))), int(h.note)]]


func _famille_pieces(o: Dictionary) -> GestesPieces:
	for f: GestesTravail in jeu.atelier.familles_de(o):
		if f is GestesPieces:
			return f
	return null


## Toutes les étapes génériques d'une pièce : fixations, couvercle, dépose, pose, couvercle, fixations.
## Filtre d'habitacle : la portière passager s'ouvre avant et se referme après.
func _piece_generique(o: Dictionary, id: String, j: Array[String]) -> bool:
	if id == "filtre_hab" and not await _faire(o, "p/portiere", j):
		return false
	if not await _piece_seule(o, id, j):
		return false
	return id != "filtre_hab" or await _faire(o, "p/portiere", j)


func _piece_seule(o: Dictionary, id: String, journal: Array[String]) -> bool:
	var sp: Dictionary = GestesPieces.SPECS[id]
	var n := (sp.fix as Array).size()
	var pas := []
	for i in n:
		pas.append("p/fix:%s:%d" % [id, i])
	if sp.has("cover"):
		pas.append("p/cv:%s" % id)
	var g := _famille_pieces(o)
	for p: String in pas:
		if not await _faire(o, p, journal):
			return false
	if int(g.e.s[id].x) == 0 and not await _faire(o, "p/piece:%s" % id, journal):
		return false
	if not o.rem.has(id):
		journal.append("%s : pièce usée pas déposée" % id)
		return false
	if not await _faire(o, "p/piece:%s" % id, journal):
		return false
	pas.reverse()
	for p: String in pas:
		if not await _faire(o, p, journal):
			return false
	return o.done.has(id)


func _capot(o: Dictionary, ouvert: bool) -> void:
	if (int(o.st.capot) == 1) != ouvert:
		jeu.atelier.basculer_capot(o)
	await _images(2)


func _stock(ids: Array) -> void:
	var a := jeu.atelier
	for id: String in ids:
		if a.stock.qte(a.zone_travail(), id) <= 0:
			a.stock.ajouter(a.zone_travail(), id, 1)


func _test_batterie() -> Array:
	var j: Array[String] = []
	_stock(["batterie"])
	var o := await _preparer("batterie", "c3", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	if _famille_pieces(o) == null:
		return [false, "la famille de gestes des pièces n'est pas active"]
	var it := _interactif(o, "p/fix:batterie:0")
	if it == null or it.est_visible():
		return [false, "la cosse se voit capot fermé"]
	await _capot(o, true)
	if not await _piece_generique(o, "batterie", j):
		return [false, "batterie : " + "; ".join(j)]
	var g := _famille_pieces(o)
	var au_sol := (g._v.batterie.usee as Node3D).get_parent() == jeu.atelier
	await _capot(o, false)
	if not await _rendre(o, j):
		return [false, "; ".join(j) + " ; blocages : " + ", ".join(jeu.atelier.blocage(o))]
	var ref: Dictionary = {}
	for r: Dictionary in _ref("paies"):
		if r.tpl == "batterie":
			ref = r
	var h: Dictionary = jeu.atelier.hist[0]
	var ok: bool = absf(float(h.facture) - float(ref.facture)) < 0.01 and int(h.note) == 5 and au_sol
	return [ok, "c3 : capot ouvert, 3 cosses et bride dans le bac, batterie usée posée au sol (%s), neuve montée, cosses resserrées ; facture %s (web %s), %d★" % [
		"oui" if au_sol else "non", Partie.euros(float(h.facture)), Partie.euros(float(ref.get("facture", 0.0))), int(h.note)]]


func _test_filtres() -> Array:
	var j: Array[String] = []
	_stock(["filtre_air", "filtre_hab"])
	var o := await _preparer("filtres", "p208", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	await _capot(o, true)
	for id: String in ["filtre_air", "filtre_hab"]:
		if not await _piece_generique(o, id, j):
			return [false, "%s : %s" % [id, "; ".join(j)]]
	# un clip oublié : malus
	var g := _famille_pieces(o)
	g.e.s.filtre_air.f[0] = 0
	g._bac("clip", 1)
	var m: float = g.malus()
	var bl := jeu.atelier.blocage(o)
	g.e.s.filtre_air.f[0] = 1
	g._bac("clip", -1)
	return [m == 1.0 and not bl.is_empty() and g.blocage().is_empty(), "208 : filtre à air (4 clips du couvercle) et filtre d'habitacle (butées de la boîte à gants) changés ; clip oublié : malus %d, blocage « %s »" % [int(m), ", ".join(bl)]]


func _test_bougies(mdl: String) -> Array:
	var j: Array[String] = []
	var l := []
	for cas: Array in [[mdl]]:
		_stock(["bougies"])
		var o := await _preparer("bougies", str(cas[0]), j)
		if o.is_empty():
			return [false, "; ".join(j)]
		await _capot(o, true)
		var g := _famille_pieces(o)
		var n := (g.e.bp.st as Array).size()
		var etapes := 0
		var pas := g._pas_bougies()
		var sortie := pas.find_custom(func(q: Dictionary) -> bool: return q.get("sortie", false)) + 1
		# d'abord toutes les bougies usées dehors, puis les neuves (le joueur ne peut pas visser une neuve avant)
		for but: int in [sortie, pas.size()]:
			for i in n:
				var garde := 0
				while int(g.e.bp.st[i]) < but and garde < 10:
					garde += 1
					if not await _faire(o, "p/bougie:%d" % i, j):
						return [false, "%s bougie %d étape %d : %s" % [cas[0], i, int(g.e.bp.st[i]), "; ".join(j)]]
					etapes += 1
		if not o.done.has("bougies"):
			return [false, "%s : bougies non posées (%s)" % [cas[0], str(g.e.bp.st)]]
		await _capot(o, false)
		l.append("%s %d cylindres, %d gestes (%s)" % [cas[0], n, etapes, "préchauffage : cosse, bougie, couple" if pas.size() == 4 else "connecteur, bobine crayon, bougie, écartement, couple"])
		if not await _rendre(o, j):
			return [false, "; ".join(j)]
	return [true, "bougies : " + " ; ".join(l)]


func _test_courroie() -> Array:
	var j: Array[String] = []
	_stock(["courroie_acc"])
	var o := await _preparer("cr_acc", "golf7", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	await _capot(o, true)
	var it := _interactif(o, "p/courroie:tendeur")
	if it.est_visible():
		return [false, "le tendeur se propose avant le repérage du passage"]
	var pas := ["courroie", "tendeur", "tendeur", "courroie", "courroie", "courroie", "tendeur", "courroie"]
	for p: String in pas:
		if not await _faire(o, "p/courroie:" + p, j):
			return [false, "; ".join(j)]
	await _capot(o, false)
	var ok: bool = o.done.has("courroie_acc") and _famille_pieces(o).blocage().is_empty()
	return [ok, "golf7 : passage repéré, tendeur détendu et goupillé, courroie usée au sol, galets contrôlés, courroie neuve, tendeur relâché, gorges vérifiées"]


## Compétences au plus haut, outils en main, poste sans limite de niveau.
func _expert(ids: Array) -> void:
	var a := jeu.atelier
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	for k: String in Catalogues.donnees("travaux").get("noms_competences", {}):
		a.xp[k] = 5000.0
	a.inventaire.outils["cle_dyn"] = 1
	var em: Dictionary = a.fournisseur_employeur.call()
	em.niveauxAutorises = 5
	a.fournisseur_employeur = func() -> Dictionary: return em
	for id: String in ids:
		if a.inventaire.trouver("neuve", id) < 0:
			a.inventaire.ajouter({"k": "neuve", "id": id, "src": "etagere"})


func _test_liaison() -> Array:
	var j: Array[String] = []
	var ids := GestesFreins.LIAISON.keys()
	_stock(ids)
	var o := await _preparer("amort", "golf7", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	# les quatre travaux sur la même voiture
	var a := jeu.atelier
	for f: GestesTravail in a.familles_de(o):
		f.arreter()
	a._gestes.erase(o.id)
	o.ordre = ids.duplicate()
	a._brancher_gestes(o)
	_expert(ids)
	await _images(3)
	var t0 := Time.get_ticks_usec()
	var c := a.voiture_de(o).carrosserie
	c.reunir_chassis()
	c.separer_chassis(ids)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var g: GestesFreins = a.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)[0]
	g.arreter()
	a._gestes.erase(o.id)
	a._brancher_gestes(o)
	await _images(3)
	g = a.familles_de(o).filter(func(f: GestesTravail) -> bool: return f is GestesFreins)[0]
	if not await _deposer_roues(o, [0, 1], j):
		return [false, "roues : " + "; ".join(j)]
	for id: String in ids:
		if not await _faire(o, "%s:0" % id, j):
			return [false, "; ".join(j)]
		if _interactif(o, "%s:0" % id).pourquoi_pas() == "":
			return [false, "%s : la neuve se monte avant d'avoir déposé l'autre côté" % id]
		if not await _faire(o, "%s:1" % id, j):
			return [false, "; ".join(j)]
		var u := g._liaison["%s:0" % id].usee as Node3D
		if u.get_parent() != a or not o.rem.has(id):
			return [false, "%s : pièce usée pas au sol ou pas déposée" % id]
	if _interactif(o, "roue:0").pourquoi_pas() == "":
		return [false, "la roue se repose sans amortisseur"]
	for id: String in ids:
		for i in 2:
			if not await _faire(o, "%s:%d" % [id, i], j):
				return [false, "; ".join(j)]
		if not o.done.has(id):
			return [false, "%s : pas posé" % id]
	if not await _reposer_roues(o, [0, 1], j):
		return [false, "remontage : " + "; ".join(j)]
	return [g.blocage().is_empty(), "golf7 : 4 paires déposées (pièces usées au sol) puis remontées, roues serrées ; châssis séparé en %.1f ms" % ms]


## Une voiture et toutes les pièces de GestesPieces qu'elle possède : chaque pièce se dépose et se remonte par ses gestes.
func _test_toutes(mdl: String) -> Array:
	var j: Array[String] = []
	var o := await _preparer("batterie", mdl, j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var a := jeu.atelier
	for f: GestesTravail in a.familles_de(o):
		f.arreter()
	a._gestes.erase(o.id)
	var ids := GestesPieces.SPECS.keys().filter(func(id: String) -> bool: return o.parts.has(id) and not o.parts[id].has("na"))
	o.ordre = ids.duplicate()
	a._brancher_gestes(o)
	await _images(3)
	var g := _famille_pieces(o)
	var sans := ids.filter(func(id: String) -> bool: return not g._v.has(id))
	if not sans.is_empty():
		return [false, "%s : pièces sans gestes ni bouton : %s" % [mdl, ", ".join(sans)]]
	var dessous := ids.filter(func(id: String) -> bool: return Catalogues.piece(id).zone == "dessous")
	await _capot(o, true)
	for id: String in ids:
		if dessous.has(id):
			continue
		_expert([id])
		a.inventaire.objets = a.inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "neuve")
		if not await _piece_generique(o, id, j):
			return [false, "%s %s : %s" % [mdl, id, "; ".join(j)]]
	await _capot(o, false)
	await _lever(o)
	for id: String in dessous:
		_expert([id])
		a.inventaire.objets = a.inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "neuve")
		if not await _piece_generique(o, id, j):
			return [false, "%s %s : %s" % [mdl, id, "; ".join(j)]]
	var ok: bool = g.blocage().is_empty() and g.malus() == 0.0 and g.raison_baisser() == ""
	return [ok, "%s : %d pièces sous le capot ou en cabine, %d par en dessous ; blocages %s, bac %s" % [mdl, ids.size() - dessous.size(), dessous.size(), g.blocage(), g.e.bac]]


## Rechargée au milieu du travail, la voiture se finit : les points proposés suivent l'état relu (et non celui d'une voiture neuve).
func _test_recharge() -> Array:
	var j: Array[String] = []
	var a := jeu.atelier
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())
	_expert(["batterie", "plaq_av"])
	var o := a.faire_venir_client(true, {"travaux": ["batterie", "plaq_av"], "mdl": "p208", "rend": false})
	a.accepter(o)
	for id: String in ["batterie", "plaq_av"]:
		a.stock.ajouter("garage1", id, 1)
	a.prendre_besoins("garage1")
	var pont := jeu.garage.pont
	a.voiture_de(o).placer(Vector3(pont.global_position.x, 0, pont.global_position.z), pont.global_rotation.y)
	await _images(10)
	await _capot(o, true)
	var n := (GestesPieces.SPECS.batterie.fix as Array).size()
	for i in n:
		await _faire(o, "p/fix:batterie:%d" % i, j)
	if int(_famille_pieces(o).e.s.batterie.x) == 0:
		await _faire(o, "p/piece:batterie", j)
	await _deposer_roues(o, [0, 1], j)
	for p: String in ["vis_et:0:0", "vis_et:0:1", "etrier:0", "plaquettes:0"]:
		await _faire(o, p, j)
	var milieu: bool = j.is_empty() and o.rem.has("batterie")
	a.lire(JSON.parse_string(JSON.stringify(a.ecrire())))
	await _images(10)
	o = a.ordre_par_id(o.id)
	if not a.leve(o):
		await _lever(o)
	for i in n:
		if i == 0:
			await _faire(o, "p/piece:batterie", j)
		await _faire(o, "p/fix:batterie:%d" % i, j)
	for p: String in ["piston:0", "plaquettes:0", "etrier:0", "vis_et:0:0", "vis_et:0:1"]:
		await _faire(o, p, j)
	await _frein_disque(o, 1, false, j)
	await _reposer_roues(o, [0, 1], j)
	await _faire(o, "pedale", j)
	await _capot(o, false)
	var ok: bool = milieu and j.is_empty() and o.done.has("batterie") and o.done.has("plaq_av") and a.blocage(o).is_empty()
	return [ok, "arrêt en plein travail %s ; batterie et plaquettes finies après rechargement %s %s %s" % [milieu, o.done.keys(), a.blocage(o), "; ".join(j)]]


func _test_protection() -> Array:
	var j: Array[String] = []
	_stock(["sonde_lambda"])
	var o := await _preparer("sonde", "p208", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	if _interactif(o, "p/protection").est_visible():
		return [false, "la protection se propose pont baissé"]
	await _lever(o)
	if _interactif(o, "p/protection").pourquoi_pas() == "":
		return [false, "la tôle se dépose avec ses vis"]
	for i in 4:
		if not await _faire(o, "p/protection_vis:%d" % i, j):
			return [false, "; ".join(j)]
	if not await _faire(o, "p/protection", j):
		return [false, "; ".join(j)]
	var g := _famille_pieces(o)
	var bloque := g.raison_baisser()
	var malus := g.malus()
	if not await _faire(o, "p/protection", j):
		return [false, "; ".join(j)]
	for i in 4:
		if not await _faire(o, "p/protection_vis:%d" % i, j):
			return [false, "; ".join(j)]
	return [bloque != "" and malus == 3.0 and g.raison_baisser() == "" and g.malus() == 0.0, "4 vis, tôle déposée (« %s »), reposée et revissée" % bloque]


## La vue rapprochée fait un travail entier : une série par action, jusqu'au serrage en étoile.
func _test_vue() -> Array:
	var j: Array[String] = []
	var o := await _preparer("plaq_av", "p208", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var comptoir: Interactif = jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.contains(":comptoir"))[0]
	if VueAtelier.entrer(jeu, comptoir) != null:
		return [false, "la vue s'ouvre sur le comptoir"]
	var vue := VueAtelier.entrer(jeu, _interactif(o, "ecrou:0:0"))
	if vue == null:
		return [false, "la vue ne s'ouvre pas sur un écrou"]
	await _images(40)
	var cadre := Rect2(Vector2.ZERO, vue.size)
	var hors := vue.cibles("roue:0").filter(func(i: Interactif) -> bool: return not cadre.has_point(vue._ecran(i))).size()
	var n := (jeu.atelier.familles_de(o)[0] as GestesFreins).e.w[0].n.size() as int
	var l := vue.entrees(_interactif(o, "ecrou:0:0"))
	if hors > 0 or l.size() != 2 or int(l[1].n) != n:
		return [false, "cadrage : %d cible(s) hors de l'écran ; menu : %s" % [hors, l]]
	# le geste seul prend sa durée (0,55 s), pas moins
	vue.lancer(_interactif(o, "ecrou:0:0"))
	await _images(20)
	var trop_tot: bool = int((jeu.atelier.familles_de(o)[0] as GestesFreins).e.w[0].n[0]) != 3
	var attendre := func(w: VueAtelier) -> void:
		for _i in 1500:
			if not w.occupe():
				return
			await get_tree().physics_frame
	await attendre.call(vue)
	for coin in 2:
		vue.lancer(vue._suivante("freins:%s:ecrou:%d:" % [o.id, coin], VueAtelier._sans_numero(_interactif(o, "ecrou:%d:1" % coin).texte())), true)
		await attendre.call(vue)
	var g := jeu.atelier.familles_de(o)[0] as GestesFreins
	var desserres: bool = (g.e.w[0].n as Array).all(func(x: int) -> bool: return x == 1) and (g.e.w[1].n as Array).all(func(x: int) -> bool: return x == 1)
	vue.quitter()
	await _images(2)
	var pied := jeu.camera.mode == "pieton" and not Interface.bloque_le_jeu()
	# serrage en étoile par la série : elle suit l'ordre imposé par les règles
	for coin in 2:
		for k in n:
			g.e.w[coin].n[k] = 2
	vue = VueAtelier.entrer(jeu, _interactif(o, "ecrou:0:0"))
	await _images(30)
	vue.lancer(_interactif(o, "ecrou:0:0"), true)
	await attendre.call(vue)
	var etoile: bool = (g.e.w[0].n as Array).all(func(x: int) -> bool: return x == 3)
	var z := vue.zones()
	vue.aller("roue:1")
	await _images(40)
	var change := vue.centre.distance_to(_interactif(o, "roue:1").position()) < 0.6
	vue.quitter()
	await _images(2)
	var zones_ok := not z.has("roue:2") and not z.has("roue:3")
	return [not trop_tot and desserres and pied and etoile and change and zones_ok, "2 × %d écrous desserrés en série (geste trop court : %s), retour à pied : %s, étoile serrée : %s, zones %s, roue voisine cadrée : %s" % [n, trop_tot, pied, etoile, z, change]]


func _clic(pos: Vector2, bouton: MouseButton) -> void:
	for appui: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = bouton
		ev.position = pos
		ev.global_position = pos
		ev.pressed = appui
		get_viewport().push_input(ev, true)
		await _images(1)


## Vrais événements : le joueur vise un écrou, clic droit, clic sur l'écrou, clic sur la 1re ligne du menu, Échap.
func _test_vue_souris() -> Array:
	var j: Array[String] = []
	var o := await _preparer("plaq_av", "p208", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var it := _interactif(o, "ecrou:0:0")
	var v := jeu.atelier.voiture_de(o)
	if jeu.mode == "volant":
		jeu.descendre()
	var p := it.position() + v.global_transform.basis.x * 1.1
	jeu.pieton.placer(Vector3(p.x, 0, p.z), 0.0)
	await _images(3)
	jeu.pieton.regarder(it.position())
	await _images(3)
	var visee := jeu.interactions.cible.nom if jeu.interactions.cible else "(rien)"
	await _clic(Vector2(100, 100), MOUSE_BUTTON_RIGHT)
	var vue := Interface.panneau_actif() as VueAtelier
	if vue == null:
		return [false, "le clic droit n'ouvre pas la vue (visé : %s)" % visee]
	await _images(40)
	it = vue.cibles("roue:0").filter(func(i: Interactif) -> bool: return i.nom.contains(":ecrou:0:"))[1]
	vue.set_process(false)   # sans écran, le pointeur n'a pas de position : on impose la pièce survolée
	vue._survol = vue._sous(vue._ecran(it))
	var survol := vue._survol == it
	await _clic(vue._ecran(it), MOUSE_BUTTON_LEFT)
	if vue._menu == null:
		return [false, "le clic n'ouvre pas le menu"]
	await _images(2)
	var bt := vue._menu.find_children("*", "Button", true, false)[0] as Button
	await _clic(bt.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	vue.set_process(true)
	var lance := vue.occupe()
	await _images(60)
	var g := jeu.atelier.familles_de(o)[0] as GestesFreins
	var fait := (g.e.w[0].n as Array).count(1) == 1
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ESCAPE
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	get_viewport().push_input(ev, true)
	await _images(3)
	var ferme := not Interface.bloque_le_jeu() and jeu.camera.mode == "pieton" and not get_tree().paused
	return [survol and lance and fait and ferme, "visé : %s ; clic droit : vue ouverte ; survol exact : %s ; menu cliqué : geste lancé %s, un écrou desserré : %s ; Échap : retour à pied sans ouvrir le menu du jeu : %s" % [visee, survol, lance, fait, ferme]]


func _test_embrayage() -> Array:
	var j: Array[String] = []
	_stock(["embrayage"])
	var o := await _preparer("embr", "clio4", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var a := jeu.atelier
	a.xp["transmission"] = 5000.0
	a.inventaire.outils["cle_dyn"] = 1
	var em: Dictionary = a.fournisseur_employeur.call()
	em.niveauxAutorises = 5
	a.fournisseur_employeur = func() -> Dictionary: return em
	var it := _interactif(o, "p/fix:embrayage:0")
	var r0 := it.pourquoi_pas() if it.est_visible() else "invisible"
	await _lever(o)
	if not await _piece_generique(o, "embrayage", j):
		return [false, "embrayage : " + "; ".join(j)]
	var r := jeu.garage.pont.raison_baisser()
	await _baisser(o, j)
	return [o.done.has("embrayage") and r == "" and r0 != "", "clio4 : pont bas « %s » ; 5 fixations (câbles, support, cardan, vis de cloche), boîte déposée, embrayage neuf, boîte reposée" % r0]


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
	return [bl.is_empty(), "golf7 : disques et plaquettes avant changés aux gestes (vis du support, disque déposé puis neuf) ; blocages restants : %s" % (", ".join(bl) if not bl.is_empty() else "aucun")]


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
	return [bl.is_empty(), "clio4 (tambours arrière) : tambours déposés, mâchoires changées (pinces), tambours reposés ; blocages restants : %s" % (", ".join(bl) if not bl.is_empty() else "aucun")]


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


## Tailles calculées par js/46 sockOf (exécuté avec node) pour quatre modèles.
const DOUILLES_WEB := {"p208": {"bolt": 14, "brk": 19, "nut": 21, "bat": 13, "alt": 15, "plugs": 16, "glow": 8, "clip": 8, "top": 15, "inj": 10, "gear": 15, "arm": 13, "tens": 15, "sonde": 22}, "golf7": {"bolt": 13, "brk": 19, "nut": 17, "bat": 10, "alt": 13, "plugs": 14, "glow": 8, "clip": 10, "top": 13, "inj": 8, "gear": 17, "arm": 15, "tens": 17, "sonde": 22}, "clio4": {"bolt": 13, "brk": 19, "nut": 17, "bat": 10, "alt": 13, "plugs": 14, "glow": 8, "clip": 10, "top": 13, "inj": 8, "gear": 17, "arm": 15, "tens": 17, "sonde": 22}, "bmw320d": {"bolt": 10, "brk": 19, "nut": 19, "bat": 10, "alt": 13, "plugs": 14, "glow": 10, "clip": 10, "top": 13, "inj": 8, "gear": 17, "arm": 15, "tens": 17, "sonde": 22}}


func _test_outils() -> Array:
	var ecarts := []
	for mdl: String in DOUILLES_WEB:
		for k: String in DOUILLES_WEB[mdl]:
			if OutilsGeste.douille(mdl, k) != int(DOUILLES_WEB[mdl][k]):
				ecarts.append("%s %s : %d (web %d)" % [mdl, k, OutilsGeste.douille(mdl, k), DOUILLES_WEB[mdl][k]])
	var j: Array[String] = []
	var o := await _preparer("plaq_av", "p208", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var g := jeu.atelier.familles_de(o)[0] as GestesFreins
	var desserrer := OutilsGeste.pour(_interactif(o, "ecrou:0:0"), "p208")
	g.e.w[0].n[0] = 2
	var serrer := OutilsGeste.pour(_interactif(o, "ecrou:0:0"), "p208")
	var piston := OutilsGeste.pour(_interactif(o, "piston:0"), "p208")
	var ok := ecarts.is_empty() and desserrer.begins_with("boulonneuse") and serrer.begins_with("clé dynamométrique") and piston == "repousse-piston"
	return [ok, "écarts avec le web : %s ; écrou : « %s » puis « %s » ; piston : « %s »" % ["aucun" if ecarts.is_empty() else ", ".join(ecarts), desserrer, serrer, piston]]


func _joy(b: JoyButton) -> void:
	for appui: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = appui
		get_viewport().push_input(ev, true)
		await _images(1)


## Le curseur est mené au stick jusqu'à un écrou, A ouvre le menu, la croix prend « tous », A lance la série.
func _test_vue_manette() -> Array:
	var j: Array[String] = []
	var o := await _preparer("plaq_av", "p208", j)
	if o.is_empty():
		return [false, "; ".join(j)]
	var vue := VueAtelier.entrer(jeu, _interactif(o, "ecrou:0:0"))
	await _images(40)
	var fiche := vue._fiche.visible and vue._texte_fiche.get_parsed_text().contains("Roues avant")
	var but := _interactif(o, "ecrou:0:2")
	var pas := 0
	vue.piloter(Vector2(0.01, 0), Vector2.ZERO, 0.0, 0.0)
	while pas < 400 and vue._curseur.distance_to(vue._ecran(but)) > 6.0:
		pas += 1
		vue.piloter((vue._ecran(but) - vue._curseur).normalized() * 0.8, Vector2.ZERO, 0.0, 1.0 / 60.0)
		await _images(1)
	var survol := vue._survol == but
	var angle := vue.azimut
	await _joy(JOY_BUTTON_A)
	if vue._menu == null:
		return [false, "A n'ouvre pas le menu (survol : %s, %d pas)" % [vue._survol.nom if vue._survol else "rien", pas]]
	await _images(2)
	await _joy(JOY_BUTTON_DPAD_DOWN)
	await _joy(JOY_BUTTON_A)
	var serie := vue.occupe() and not vue._serie.is_empty()
	for _i in 600:
		if not vue.occupe():
			break
		await _images(1)
	var g := jeu.atelier.familles_de(o)[0] as GestesFreins
	var tous: bool = (g.e.w[0].n as Array).all(func(x: int) -> bool: return x == 1)
	vue.piloter(Vector2.ZERO, Vector2(1, 0), 0.5, 0.2)
	var tourne := absf(vue.azimut - angle) > 0.2
	await _joy(JOY_BUTTON_RIGHT_SHOULDER)
	var zone := vue.zone
	await _joy(JOY_BUTTON_B)
	await _images(3)
	var pied := not Interface.bloque_le_jeu() and jeu.camera.mode == "pieton"
	return [fiche and survol and serie and tous and tourne and zone == "roue:1" and pied, "fiche des étapes visible : %s ; écrou atteint au stick : %s (%d images) ; croix puis A : série lancée %s, tous desserrés %s ; stick droit tourne : %s ; RB : %s ; B : à pied %s" % [fiche, survol, pas, serie, tous, tourne, zone, pied]]


## Client en panne, sur le pont ; joueur capable de tout.
func _en_panne(symp: String, mdl: String, usures: Dictionary) -> Dictionary:
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	a.stats.rendues = 5
	a.reputation = 20.0
	_expert([])
	for k: String in ReglesAtelier.outils_catalogue():
		a.inventaire.outils[k] = 1
	var o := a.faire_venir_client(true, {"symp": symp, "mdl": mdl, "rend": false})
	a.accepter(o)
	o.promis = 1e9
	for id: String in o.parts:
		if not o.parts[id].has("na"):
			o.parts[id].u = usures.get(id, 20)
	var p := jeu.garage.pont
	a.voiture_de(o).placer(Vector3(p.global_position.x, 0, p.global_position.z), p.global_rotation.y)
	await _images(5)
	return o


func _test_panne_freins() -> Array:
	var j: Array[String] = []
	var a := jeu.atelier
	var o := await _en_panne("plaq_metal", "p208", {"plaq_av": 95, "disq_av": 85})
	await _lever(o)
	var avant := a.familles_de(o).size()
	j.append(a.basculer_roues(o, "av"))
	j.append(a.inspecter(o, "plaq_av"))
	var trouvee := a.familles_de(o).size() == 1 and a.pieces_par_gestes(o).has("plaq_av") and avant == 0
	j.append(a.inspecter(o, "disq_av"))
	j = j.filter(func(x: String) -> bool: return x != "")
	# le bouton du panneau et les gestes voient les mêmes roues : reposées (à serrer au couple), puis de nouveau déposées
	var gf := a.familles_de(o)[0] as GestesFreins
	var panneau: bool = a.basculer_roues(o, "av") == "" and gf.e.w[0].o == 0 and int(gf.e.w[0].n[0]) == 2 and gf.malus() == 0.0 and not gf.blocage().is_empty()
	panneau = panneau and a.basculer_roues(o, "av") == "" and gf.e.w[1].o == 1 and int(gf.e.bac.ecrou) == 2 * (gf.e.w[0].n as Array).size()
	var arriere := a.basculer_roues(o, "ar") + a.inspecter(o, "plaq_ar") + a.basculer_roues(o, "ar")      # l'autre essieu reste au panneau
	a.stock.ajouter("garage1", "plaq_av", 1)
	a.stock.ajouter("garage1", "disq_av", 1)
	a.prendre_besoins("garage1")
	for i: int in [0, 1]:
		if not await _frein_disque(o, i, true, j):
			return [false, "frein %d : %s" % [i, "; ".join(j)]]
	if not await _reposer_roues(o, [0, 1], j) or not await _faire(o, "pedale", j):
		return [false, "remontage : " + "; ".join(j)]
	if not await _rendre(o, j):
		return [false, "; ".join(j)]
	var h: Dictionary = a.hist[0]
	return [trouvee and panneau and arriere == "" and int(h.note) == 5 and j.is_empty(), "aucun geste avant la cause ; plaquettes inspectées : gestes branchés %s, roues avant déjà au sol, reposées puis déposées au panneau %s, roues arrière au panneau « %s » ; plaquettes et disques changés à la main, rendue %d★, %s" % [
		trouvee, panneau, arriere, int(h.note), Partie.euros(float(h.facture))]]


func _point_vidange(o: Dictionary, nom: String, j: Array[String]) -> bool:
	for it: Interactif in jeu.interactions.liste:
		if it.nom == "vidange:%s:%s" % [o.id, nom]:
			if it.est_visible() and it.pourquoi_pas() == "":
				it.action.call()
				await _images(1)
				return true
			j.append("%s : visible %s, « %s »" % [nom, it.est_visible(), it.pourquoi_pas()])
			return false
	j.append(nom + " introuvable")
	return false


## « Sous la voiture : 1 pièce à contrôler » et onze pièces dans la fenêtre, sans dire laquelle : on inspectait au hasard.
func _test_marques() -> Array:
	var a := jeu.atelier
	var mal: Array[String] = []
	var vues := 0
	for x: Array in [["rates_longs", "bobines"], ["turbo", "turbo"], ["plaq_metal", "plaq_av"], ["amort_pneus", "amort"]]:
		var o := await _en_panne(x[0], "clio4", {x[1]: 95})
		o.insp[x[1]] = 1
		var l := Diagnostic.a_controler(o)
		if l.is_empty():
			mal.append("%s : rien à contrôler" % x[0])
		for id: String in l:
			var q := Catalogues.piece(id)
			var kind := str(("av" if q.ax == "*" else q.ax) if q.zone == "roue" else q.zone)
			var p := PanneauxAtelier.point(a, o, kind)
			await _images(1)
			var titre := PiecesAuto.nom(str(o.mdl), id) + " · à inspecter"
			if p.find_children("*", "", true, false).any(func(n: Node) -> bool: return (n is Label or n is RichTextLabel) and str(n.get("text")).contains(titre)):
				vues += 1
			else:
				mal.append("%s : %s pas marquée" % [x[0], id])
			var rang := PanneauxAtelier.pieces_triees(o, kind).find_custom(func(z: Dictionary) -> bool: return z.id == id)
			if rang < 0 or rang > l.size() + 1:
				mal.append("%s : %s en %de ligne" % [x[0], id, rang + 1])
			Interface.fermer_tout()
	return [mal.is_empty() and vues > 0, "%d pièces marquées ; %s" % [vues, "aucun oubli" if mal.is_empty() else ", ".join(mal)]]


func _test_panne_huile() -> Array:
	var j: Array[String] = []
	var a := jeu.atelier
	# turbo : coupable, puis huile et filtre abîmés, vus l'un après l'autre
	var o := await _en_panne("turbo", "clio4", {"turbo": 95, "huile": 85, "filtre_huile": 85})
	o.st.capot = 1
	await _lever(o)
	for id: String in ["turbo", "huile"]:
		var r := a.inspecter(o, id)
		if r != "":
			return [false, id + " : " + r]
	var g: GestesVidange = null
	for f: GestesTravail in a.familles_de(o):
		if f is GestesVidange:
			g = f
	if g == null:
		return [false, "pas de gestes pour l'huile"]
	a.inventaire.ajouter({"k": "neuve", "id": "huile", "src": "etagere"})
	await _images(2)
	var seule: bool = g.e.fournitures and not g.etapes().any(func(x: Array) -> bool: return "filtre" in x[0])
	for p: String in ["bac_prendre", "bac_poser", "bouchon"]:
		if not await _point_vidange(o, p, j):
			return [false, "; ".join(j)]
	var n := 0
	while g.e.coule and n < 900:
		await _images(1)
		n += 1
	for p: String in ["bouchon", "bac_poser"]:
		if not await _point_vidange(o, p, j):
			return [false, "; ".join(j)]
	await _baisser(o, j)
	if not await _point_vidange(o, "remplissage", j):
		return [false, "; ".join(j)]
	g.verser(g.capacite / GestesVidange.DEBIT_REMPLISSAGE)
	g._fin_versement()
	if not await _point_vidange(o, "remplissage", j) or not await _point_vidange(o, "jauge", j):
		return [false, "; ".join(j)]
	var huile: bool = o.done.has("huile") and not o.done.has("filtre_huile") and g.manque() == ""
	# le filtre, vu ensuite : le bac ressert
	await _lever(o)
	a.inspecter(o, "filtre_huile")
	var manque := g.manque()
	a.inventaire.ajouter({"k": "neuve", "id": "filtre_huile", "src": "etagere"})
	await _images(2)
	for p: String in ["bac_prendre", "bac_poser", "filtre", "filtre", "filtre", "bac_poser"]:
		if not await _point_vidange(o, p, j):
			return [false, "filtre : " + "; ".join(j)]
	var ok: bool = seule and huile and "filtre" in manque and o.done.has("filtre_huile") and g.manque() == "" and g.blocage().is_empty() and g.malus() == 0.0
	return [ok, "huile seule : étapes sans filtre %s, vidange finie %s ; filtre vu après : « %s », changé %s" % [seule, huile, manque, o.done.has("filtre_huile")]]


## Outils que la servante propose pour cette voiture.
func _outils_de(o: Dictionary) -> Array[String]:
	var s := Outillage.de(jeu)
	s._travail = {"ordre": o}
	return s.necessaires()


func _test_pannes_toutes() -> Array:
	var a := jeu.atelier
	var refs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/pannes_references.json")).essais
	var ecarts: Array[String] = []
	var n := 0
	for r: Dictionary in refs:
		var o := await _en_panne(str(r.symp), str(r.mdl), {})
		if o.is_empty():
			ecarts.append("%s : pas de client" % r.symp)
			continue
		if not a.familles_de(o).is_empty():
			ecarts.append("%s : des gestes avant la cause" % r.symp)
		o.st.capot = 1
		o.st.av = 1
		o.st.ar = 1
		await _lever(o)
		for id: String in [str(o.symp.c)] + (Diagnostic.symptome_de(o).get("ch", []) as Array):
			if o.parts[id].has("na"):
				continue
			var x := a.inspecter(o, id)
			if x != "":
				ecarts.append("%s/%s : %s" % [r.symp, id, x])
			elif OutilsGeste.pour_piece(id).any(func(k: String) -> bool: return not _outils_de(o).has(k)):
				ecarts.append("%s/%s : outils absents de la servante" % [r.symp, id])
			elif not a.pieces_par_gestes(o).has(id):
				ecarts.append("%s/%s sur %s : sans gestes" % [r.symp, id, r.mdl])
			n += 1
		if "Rendre" in str(a.manque(o)) or a.manque(o) == "":
			ecarts.append("%s : rien à faire ?" % r.symp)
		for f: GestesTravail in a.familles_de(o):
			f.arreter()
		a._gestes.erase(o.id)
		jeu.garage.pont.regler_hauteur(0.0, a.voiture_de(o))
		a._fin_client(o)
		await _images(2)
	return [ecarts.is_empty() and n > 59, "%d pannes, %d pièces à changer, toutes aux gestes ; écarts : %s" % [refs.size(), n, "aucun" if ecarts.is_empty() else "; ".join(ecarts.slice(0, 6))]]


func _test_deux_voitures() -> Array:
	var j: Array[String] = []
	var a := jeu.atelier
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	a.stats.rendues = 5
	_expert([])
	var ga: GarageAtelier = a.garages["garage1"]
	var l: Array[Dictionary] = []
	for i in 2:
		var o := a.faire_venir_client(true, {"travaux": ["huile", "filtre_huile", "plaq_av"], "nom": "Essai", "mdl": ["p208", "golf7"][i], "rend": false})
		a.accepter(o)
		o.promis = 1e9
		var p := ga.ponts[i]
		a.voiture_de(o).placer(Vector3(p.global_position.x, 0, p.global_position.z), p.global_rotation.y)
		l.append(o)
	await _images(5)
	var familles: bool = l.all(func(o: Dictionary) -> bool: return a.familles_de(o).size() == 2)
	for id: String in ["huile", "filtre_huile", "plaq_av"]:
		while a.stock.qte("garage1", id) < 2:
			a.stock.ajouter("garage1", id, 1)
	var b: Array = a.besoins("garage1")[0]
	var comptes: bool = b.count("huile") == 2 and b.count("filtre_huile") == 2 and b.count("plaq_av") == 2
	var prises := a.prendre_besoins("garage1")
	await _images(3)
	var gv := l.map(func(o: Dictionary) -> GestesVidange: return a.familles_de(o).filter(func(g: GestesTravail) -> bool: return g is GestesVidange)[0])
	var fournies: bool = gv[0].e.fournitures and gv[1].e.fournitures and a.inventaire.nombre("neuve", "plaq_av") == 2 and a.besoins("garage1") == [[], []]
	# les roues de la première déposées : rien ne bouge sur la seconde
	var gf := l.map(func(o: Dictionary) -> GestesFreins: return a.familles_de(o).filter(func(g: GestesTravail) -> bool: return g is GestesFreins)[0])
	for i in 2:
		ga.ponts[i].regler_hauteur(PontElevateur.HAUT, a.voiture_de(l[i]))
	await _images(4)
	a.basculer_roues(l[0], "av")
	var separees: bool = gf[0].e.w[0].o == 1 and gf[1].e.w[0].o == 0 and int(l[1].st.av) == 0
	# un seul bac proposé à la fois ; pris pour la première, posé, il laisse prendre celui de la seconde
	var proposes := func() -> Array: return jeu.interactions.liste.filter(func(it: Interactif) -> bool: return it.nom.ends_with(":bac_prendre") and it.est_visible()).map(func(it: Interactif) -> String: return it.nom.get_slice(":", 1))
	var bacs := [proposes.call()]
	await _point_vidange(l[0], "bac_prendre", j)
	bacs.append(proposes.call())
	await _point_vidange(l[0], "bac_poser", j)
	bacs.append(proposes.call())
	await _point_vidange(l[1], "bac_prendre", j)
	await _point_vidange(l[1], "bac_poser", j)
	for o: Dictionary in l:
		await _point_vidange(o, "bouchon", j)
	await _images(60)
	var coulent: bool = gv[0].e.vidange > 0.05 and gv[1].e.vidange > 0.05
	var bac_ok: bool = bacs == [[l[0].id], [], [l[1].id]]
	# les plaquettes des deux, l'une après l'autre
	a.basculer_roues(l[1], "av")
	for o: Dictionary in l:
		for i in 2:
			await _frein_disque(o, i, false, j)
	var freins: bool = l.all(func(o: Dictionary) -> bool: return o.done.has("plaq_av"))
	# enregistrées et relues
	var d: Dictionary = JSON.parse_string(JSON.stringify(a.ecrire()))
	a.lire(d)
	await _images(3)
	var relues: bool = a.ordres.size() == 2 and a.ordres.all(func(o: Dictionary) -> bool: return a.familles_de(o).size() == 2 and o.done.has("plaq_av") and (a.familles_de(o).filter(func(g: GestesTravail) -> bool: return g is GestesVidange)[0] as GestesVidange).e.bac == "pose")
	var ok: bool = familles and comptes and prises == 6 and fournies and separees and bac_ok and coulent and freins and relues and j.is_empty()
	return [ok, "deux familles de gestes chacune %s ; étagère : %s, %d pièces prises, servies aux deux %s ; roues indépendantes %s ; bacs proposés tour à tour %s ; les deux huiles coulent %s ; plaquettes des deux %s ; relues %s %s" % [
		familles, comptes, prises, fournies, separees, bac_ok, coulent, freins, relues, "; ".join(j)]]


## Le compartiment moteur détaillé et les gestes viennent de deux endroits : chaque geste doit tomber sur sa pièce d'origine, et celle-ci
## doit s'effacer quand le geste la dépose.
func _test_compartiment() -> Array:
	var faux: Array[String] = []
	var n := 0
	for mdl: String in ["golf7", "clio5", "golf4", "bmw320d", "p911", "a110", "mustang", "twingo2", "huracan", "c3"]:
		var m := FabriqueVoitures.modele(mdl)
		var d := CompartimentMoteur.construire(m.baie_params)
		for id: String in GestesPieces.SPECS.keys() + ["bougies"]:
			if not PiecesAuto.applique(mdl, id) or str(Catalogues.piece(id).zone) != "capot":
				continue
			var sp: Dictionary = GestesPieces.SPECS.get(id, {"ancre": "coils"})
			var a: Variant = m.ancres.get(sp.ancre)
			var p: Vector3 = ((a[0] if a is Array else a) as Vector3) + (sp.get("dec", Vector3.ZERO) as Vector3)
			for q: String in (GestesPieces.ORIGINE.get(id, [id]) as Array).slice(0, 1):
				if not (d.pieces as Dictionary).has(q) or q == "joint_cc":       # le joint fait le tour des culasses
					continue
				n += 1
				var pts: PackedVector3Array = (d.pieces[q] as GeoVoiture).p
				var b := AABB(pts[0], Vector3.ZERO)
				for v in pts:
					b = b.expand(v)
				var ecart := p.clamp(b.position, b.end).distance_to(p)
				if ecart > 0.1:
					faux.append("%s %s à %.2f m" % [mdl, id, ecart])
	return [faux.is_empty() and n > 100, "%d pièces sur 10 modèles ; à plus de 10 cm de leur geste : %s" % [n, "aucune" if faux.is_empty() else ", ".join(faux)]]
