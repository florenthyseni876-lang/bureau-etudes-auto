extends SuiteTests
## Tests du domaine « bureau » (lot 13) : modèles de calcul du bureau d'études identiques à la version web.


func tests() -> Array:
	return [
		["« Finir la journée » interrompue : police, ami, partie rechargée ou fermée ; rien ne reste suspendu", _test_fin_de_journee_coupee],
		["« Finir la journée » au Centre technique : seulement mission rendue et seul ; ses garages travaillent jusqu'au soir comme s'il avait attendu", _test_fin_de_journee, MESURE],
		["Modèle moteur : moteurs connus et conceptions au hasard = web", _test_moteurs],
		["Modèle véhicule : masses, aérodynamique, départ arrêté, vitesse, freins, tenue, consommation, coûts, contrôles = web", _test_vehicules],
		["Fiche chiffrée de chaque étape, étagement et tableaux = web ; lecture des courbes à la souris et aux flèches", _test_fiches],
		["Entreprise : 7 parties complètes, trimestre par trimestre (marché, presse, rivaux, marketing, courses) = web", _test_entreprise],
		["Banc d'essai : températures, huile, pannes, accélération à fond et casse de 40 moteurs = web", _test_banc],
		["Marque jouée dans le jeu : fondation dans l'usine, conception en sept étapes, lancement, ventes, course, sauvegarde", _test_marque],
		["Moteur en 3D : pièces, explications et encombrement = web, mouvement, écorché, chaleur", _test_moteur_3d],
		["Voiture en 3D : vues droites cotées, éléments repérés, tout le dessin réparti entre les éléments", _test_vues_cotees],
		["Moteur entier dessiné en coupe : ordre d'allumage, pistons, toutes les architectures ; interrupteur du banc", _test_coupe_moteur],
		["Mesures à l'étape Essais ; « Mes engagements » et pilotes à la page Compétition", _test_mesures_engagements],
		["Essais : casse au départ arrêté, vitesse stabilisée, endurance et fiche technique de 40 voitures = web", _test_essais],
		["Écran des essais : piste, décors, vues, endurance, casse et remise en état", _test_ecran_essais],
		["Missions d'ingénieur : cahiers des charges et notes de 30 voitures = web", _test_missions],
		["Missions d'ingénieur : suivre le conseil du chef de projet fait monter la note comme il le dit, jusqu'à 17/20 et plus pour chaque mission", _test_conseils_de_mission],
		["Conseil en deux temps : le réglage et son sens, puis la valeur et la note ; voiture au bout : une autre base est nommée et mène à 17", _test_conseil_autre_base],
		["Mots du métier : chaque choix du bureau d'études est expliqué, sans clé orpheline ; le choix en cours se lit sous les boutons ; recherche et pages de la marque expliquées", _test_choix_expliques],
		["Carrière d'ingénieur : une mission par jour, note de 15, 16 puis 17, dix jours à chaque grade ; dit au Centre et dans l'objectif ; ancienne partie sans attente", _test_grades_ingenieur],
		["Mode libre et Centre technique : embauche, mission, projet refusé puis validé, promotion, sauvegarde", _test_mode_libre],
		["Quarante ans d'entreprise : aucune valeur infinie ou indéfinie (scénario web 06)", _test_quarante_ans],
		["Quatre temps : pression, température, flamme et explications de 24 moteurs = web ; page du banc", _test_cycle],
		["Montage du moteur : étapes de 14 moteurs = web ; montage complet par l'ingénieur, puis par le joueur (scénario web 07)", _test_montage],
		["Bureau d'études depuis le menu principal : la partie enregistrée reste intacte, le projet est gardé à part", _test_menu_libre],
		["Quitter le jeu depuis le mode libre du menu : partie identique octet pour octet, projet gardé", _test_quitter_libre],
		["Plus grande interface à 1280 × 720 : conception, chiffres, banc et montage tiennent dans l'écran", _test_grande_interface],
		["« Prochain événement » : dit toujours pourquoi il s'arrête, aucune décision sautée, jamais de faillite sans arrêt avant", _test_prochain_evenement],
		["Vingt ans d'entreprise, retour en ville sans perte, sauvegarde et chargement par le fichier de partie", _test_vingt_ans],
		["Marque fondée de nos jours : la voiture proposée au départ peut se vendre ; une norme oubliée se lit à l'étape où elle se corrige, pas à la dernière", _test_homologation],
		["Marque de la carrière moins riche : seule, elle finit par perdre ; bien menée, elle prospère ; aucune faillite pour qui joue ; le Constructeur garde les règles du web", _test_marque_moins_riche],
		["Marque déjà riche d'une partie en cours : les nouvelles règles viennent sur trois ans, sans effondrement ni faillite", _test_marque_deja_riche],
		["Terrain réservé : 5 000 € comptés dans les 48 000 € et rendus si l'on renonce ; le chantier avance à 50 et 75 %, sans reculer ; partie relue", _test_terrain_reserve],
		["Marque installée sur le terrain industriel : une usine à son nom, solide et éclairée, plus rien « à vendre » ; faillite : le terrain revient à la vente ; partie rechargée : l'usine revient", _test_enseigne_siege],
		["Pages du constructeur courtes : à l'écran ce qui sert à choisir, le reste derrière « Détails », qui reste ouvert et garde la sélection", _test_pages_courtes],
		["De l'usine achetée à la marque : l'objectif dit où la fonder, et reste quand on redevient salarié ; usine pleine : agrandir, attendre les travaux, ou seulement les prix", _test_objectif_marque],
		["Mission d'ingénieur dont la demande principale est manquée : le compte rendu dit laquelle, ce qu'elle coûte, et si elle compte pour la promotion", _test_compte_rendu],
	]


## Écart relatif entre deux nombres (absolu autour de zéro).
static func _ecart(a: float, b: float) -> float:
	return absf(a - b) / maxf(1.0, absf(b))


## Compare en profondeur ; renvoie le chemin du premier écart, ou "".
static func _different(a: Variant, b: Variant, chemin := "") -> String:
	if b is Dictionary:
		if not a is Dictionary or (a as Dictionary).size() != (b as Dictionary).size():
			return "%s : %s / %s" % [chemin, a, b]
		for k: Variant in b:
			if not (a as Dictionary).has(k):
				return "%s.%s absent" % [chemin, k]
			var r := _different(a[k], b[k], "%s.%s" % [chemin, k])
			if r != "":
				return r
		return ""
	if b is Array:
		if not a is Array or (a as Array).size() != (b as Array).size():
			return "%s : %s / %s" % [chemin, a, b]
		for i in (b as Array).size():
			var r := _different(a[i], b[i], "%s[%d]" % [chemin, i])
			if r != "":
				return r
		return ""
	if (b is float or b is int) and (a is float or a is int):
		return "" if _ecart(float(a), float(b)) < 1e-9 else "%s : %s / %s" % [chemin, a, b]
	return "" if a == b else "%s : %s / %s" % [chemin, a, b]


func _test_moteurs() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_moteurs_references.json"))
	var ecarts: Array[String] = []
	var valeurs := 0
	var t0 := Time.get_ticks_usec()
	for x: Dictionary in ref.cas:
		var s := OutilsBE.conception(x.S)
		var m := MoteurBE.new(s, x.pannes)
		var r := [1000.0, 2500.0, OutilsBE.rond(float(s.limiter) * 0.6), float(s.limiter)]
		var v := {}
		for k: String in x.v:
			v[k] = m.get("len_" if k == "len" else k)
		var courbe := []
		for i in range(0, m.courbe.size(), 7):
			courbe.append([m.courbe[i].rpm, m.courbe[i].tq, m.courbe[i].pw])
		var moi := {"v": v, "courbe": courbe, "fails": {}, "st": r.map(func(q: float) -> Dictionary: return m.contraintes(q, 0.85, 0.7, 95.0)), "huile": r.map(func(q: float) -> float: return m.pression_huile(q, 60.0)),
			"lifeF": m.lifeF, "maint": m.maint, "notes": m.notes, "full": m.c.full, "bf": r.map(func(q: float) -> float: return m.couple(q, 0.4))}
		for k: String in m.fails:
			moi.fails[k] = [m.fails[k].r, m.fails[k].rpm]
		for k: String in moi:
			valeurs += 1
			var e := _different(moi[k], x[k], k)
			if e != "":
				ecarts.append("%s · %s" % [x.nom, e.left(160)])
				break
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / (ref.cas as Array).size()
	return [ecarts.is_empty(), "%d moteurs, %d groupes de valeurs, %.1f ms par moteur (comparaison comprise) ; %d moteur(s) différent(s) : %s" % [(ref.cas as Array).size(), valeurs, ms, ecarts.size(), " | ".join(ecarts.slice(0, 6)) if not ecarts.is_empty() else "aucun"]]


func _test_vehicules() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_vehicules_references.json"))
	var ecarts: Array[String] = []
	var calcul := 0
	for x: Dictionary in ref.cas:
		var s := OutilsBE.conception(x.S)
		if x.get("brut") is Dictionary:   # la correction des choix incompatibles donne la même conception que le web
			var b := OutilsBE.conception(x.brut)
			OutilsBE.corriger(b)
			var e0 := _different(b, s, "corriger")
			if e0 != "":
				ecarts.append("%s · %s" % [x.nom, e0.left(160)])
		var t0 := Time.get_ticks_usec()
		var c := VehiculeBE.new(s, MoteurBE.new(s))
		calcul += Time.get_ticks_usec() - t0
		var v := {}
		for k: String in x.v:
			v[k] = c.get(k)
		var trace := []
		for i in range(0, c.trace.size(), 60):
			trace.append(c.trace[i])
		var moi := {"v": v, "temps": c.temps, "gears": c.gears, "shiftRpm": c.shiftRpm, "parts": c.parts, "costs": c.costs, "conso": c.conso, "seg": c.seg, "best": c.best, "fit": c.fit, "controles": c.controles, "trace": trace}
		for k: String in moi:
			var e := _different(moi[k], x[k], k)
			if e != "":
				ecarts.append("%s · %s" % [x.nom, e.left(260)])
				break
	return [ecarts.is_empty(), "%d voitures, %.0f ms par voiture ; %d écart(s) : %s" % [(ref.cas as Array).size(), calcul / 1000.0 / (ref.cas as Array).size(), ecarts.size(), " | ".join(ecarts.slice(0, 6)) if not ecarts.is_empty() else "aucun"]]


func _test_fiches() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_fiches_references.json"))
	var ecarts: Array[String] = []
	var n := 0
	var net := func(l: Array) -> Array: return l.map(func(x: Array) -> Array: return x.map(func(t: Variant) -> String: return str(t).replace("\u00a0", " ").replace("−", "-")))
	for x: Dictionary in ref.cas:
		var s := OutilsBE.conception(x.S)
		var E := MoteurBE.new(s)
		var C := VehiculeBE.new(s, E)
		for id: String in x.etapes:
			var w: Dictionary = x.etapes[id]
			var l := {"faits": FichesEtapeBE.faits(id, E, C), "notes": FichesEtapeBE.notes(id, E, C).map(func(q: Array) -> Array: return [q[0], OutilsBE.nombre(q[1])]),
				"table": FichesEtapeBE.valeurs_moteur(E) if id == "moteur" else (FichesEtapeBE.rapports(C) if id == "transmission" else [])}
			for k: String in l:
				var moi: Array = net.call(l[k])
				var web: Array = net.call(w[k])
				n += web.size()
				if moi != web:
					for i in maxi(moi.size(), web.size()):
						if i >= moi.size() or i >= web.size() or moi[i] != web[i]:
							ecarts.append("%s · %s : %s / %s" % [x.nom, id, moi[i] if i < moi.size() else "—", web[i] if i < web.size() else "—"])
							break
			if w.has("equilibre") and w.equilibre != FichesEtapeBE.equilibre(C):
				ecarts.append("%s : équilibre" % x.nom)
			if w.has("trace"):
				var e := _different(FichesEtapeBE.dents(C), w.trace, "étagement")
				if e != "":
					ecarts.append("%s · %s" % [x.nom, e.left(160)])
	# à l'écran : la fiche remplace le dessin et suit un réglage ; le curseur lit la courbe
	var ec := EcranConception.ouvrir_libre(jeu.get_meta("carriere"), true)
	await _images(3)
	ec.choisir_onglet(2)
	await _images(3)
	var g := ec._etagement
	g.grab_focus()
	for i in 3:
		await _touche_ui("ui_right")
	var lu := g.texte_lu()
	ec._chiffres.button_pressed = true
	ec._chiffres.pressed.emit()
	await _images(2)
	var lire_ := func() -> String: return " | ".join(ec._fiche.find_children("*", "Label", true, false).map(func(t: Label) -> String: return t.text))
	var avant: String = lire_.call()
	ec._change("final", float(ec.e.S.final) + 0.8)
	await _images(20)
	var apres: String = lire_.call()
	if not "Croisière à 130" in avant or avant == apres or g.is_visible_in_tree() or not "tr/min" in lu or not "km/h" in lu:
		ecarts.append("écran : %s … lu « %s »" % [avant.left(80), lu])
	Interface.fermer_tout()
	return [ecarts.is_empty(), "%d voitures, %d valeurs affichées comme sur le web ; curseur : « %s » ; %d écart(s) : %s" % [(ref.cas as Array).size(), n, lu, ecarts.size(), " | ".join(ecarts.slice(0, 5)) if not ecarts.is_empty() else "aucun"]]


## Enregistrer un moteur ouvre l'atelier de montage : on le referme.
func _fermer_montage() -> void:
	await _images(2)
	if _p() is EcranMontage:
		_p().fermer()
		await _images(2)


func _touche_ui(action: String) -> void:
	for appui: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = appui
		get_viewport().push_input(ev, true)
		await _images(1)


func _lancer(e: EntrepriseBE, nom: String) -> String:
	var an := int(e.G.y)
	if an >= 1965:
		e.S.passive = "std"
	if an >= 1990:
		e.S.fuelSys = "mpi"
		e.S.cat = "tri" if an < 2008 else "gpf"
	if an >= 2000:
		e.S.abs = true
		e.S.esp = true
	e.calculer()
	var uc := e.cout_unitaire(e.mesurer(e.moteur, e.vehicule), minf(EntrepriseBE.capacite(int(e.G.fac)), 2000.0))
	return e.lancer_modele(nom, uc * 1.35)


## Un trimestre du joueur automatique, le même que joueur() dans bureau_entreprise_references.js.
func _jouer(e: EntrepriseBE, n: int) -> Array:
	var G := e.G
	var y := e.date()
	var refus := []
	if n == 0:
		refus.append(_lancer(e, "Premier"))
	elif n % 22 == 0:
		e.concevoir((G.models as Array)[-1] if n % 44 == 0 and not (G.models as Array).is_empty() else {})
		refus.append(_lancer(e, "Modèle %d" % n))
	while (G.resL as Array).size() < e.places_recherche():
		var id := ""
		for t: Array in OutilsBE.table("TECHS"):
			if float(t[3]) <= float(G.y) and not e.a_tech(t[0]) and not (G.resL as Array).any(func(r: Dictionary) -> bool: return r.id == t[0]):
				id = t[0]
				break
		if id == "" or e.rechercher(id) != "":
			break
	if G.has("lastQ") and G.build == null and int(G.fac) < 5 and float(G.cash) > 3.0 * EntrepriseBE.cout_usine(int(G.fac) + 1, y) and (G.models as Array).any(func(x: Dictionary) -> bool: return x.last != null and x.last.lim):
		e.agrandir_usine()
	if G.labBuild == null and int(G.lab) < 3 and float(G.cash) > 6.0 * EntrepriseBE.cout_labo(int(G.lab) + 1, y):
		e.agrandir_labo()
	var m := MarketingBE.etat(e)
	var prod := e.en_vente()
	m.ch.affiche = n % 12 > 3
	m.ch.radio = n % 20 > 14
	m.target = int(prod[0].id) if not prod.is_empty() and n % 8 > 4 else 0
	if float(m.get("loss", 0.0)) > 0.1:
		var c := MarketingBE.cout_reseau(e, y)
		if c > 0.0 and float(G.cash) > 2.0 * c:
			G.cash = float(G.cash) - c
			m.net = int(m.net) + 1
	if not prod.is_empty() and n % 3 == 0:
		for s: Dictionary in MarketingBE.salons_ouverts(e):
			refus.append(MarketingBE.exposer(e, s.id, prod[0].id))
	if m.pend != null:
		MarketingBE.decider(e, n % 2)
	var evs := CompetitionBE.calendrier(int(G.y)).filter(func(x: Dictionary) -> bool: return int(x.q) == int(G.q))
	if not evs.is_empty() and not prod.is_empty() and n % 2 == 0:
		var autos := CompetitionBE.voitures(e)
		refus.append(CompetitionBE.engager(e, evs[0].key, autos[-1 if n % 4 == 0 else 0].id, CompetitionBE.pilotes(int(G.y))[2].n, n % 4))
	return refus


## Écarts entre l'état Godot `a` et l'état web `b` : clés du web seulement (Godot peut avoir des clés nulles en plus).
static func _etat_different(a: Variant, b: Variant, chemin := "G") -> String:
	if b is Dictionary:
		if not a is Dictionary:
			return "%s : %s" % [chemin, a]
		for k: String in b:
			if ["design", "lab", "e"].has(k) and chemin.contains("fx"):
				continue
			if k == "design":
				continue
			var r := _etat_different(a.get(k), b[k], chemin + "." + k)
			if r != "":
				return r
		return ""
	if b is Array:
		if not a is Array or (a as Array).size() != (b as Array).size():
			return "%s : tailles %s / %d" % [chemin, (a as Array).size() if a is Array else a, (b as Array).size()]
		for i in (b as Array).size():
			var r := _etat_different(a[i], b[i], "%s[%d]" % [chemin, i])
			if r != "":
				return r
		return ""
	if (b is float or b is int) and (a is float or a is int):
		return "" if _ecart(float(a), float(b)) < 1e-6 else "%s : %s / %s" % [chemin, a, b]
	return "" if a == b else "%s : %s / %s" % [chemin, a, b]


func _test_entreprise() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_entreprise_references.json"))
	var ecarts: Array[String] = []
	var trimestres := 0
	var calcul := 0
	for p: Dictionary in ref.parties:
		var e := EntrepriseBE.new()
		if p.nom == "fondation":
			e.fonder({"co": "Automobiles Durand", "y": 2026, "cash": 184200000.0, "debt": 15000.0, "fac": 2, "rep": 43.0})
			(e.G.news[-1] as Dictionary).merge((p.depart.G.news as Array)[-1], true)      # écart voulu : « d'Automobiles », et l'époque de 2026 au lieu de 1900
		else:
			var y := int(str(p.nom).get_slice(" ", 0))
			e.nouvelle({"y": y, "diff": str(p.nom).get_slice(" ", 1), "co": "Marque %d" % y})
			e.accorder()
		e.graine = int(p.graine)
		var d := _etat_different(e.G, p.depart.G)
		if d == "":
			d = _different(e.S, p.depart.S, "S")
		for i in (p.suivi as Array).size():
			if d != "":
				break
			var refus := _jouer(e, i)
			var t0 := Time.get_ticks_usec()
			e.trimestre()
			calcul += Time.get_ticks_usec() - t0
			trimestres += 1
			d = _different([e.graine, e.G.cash, e.G.debt, e.G.rep, MarketingBE.etat(e).N, (e.G.news as Array).size(), e.G.lastQ.units, "|".join(refus), "%s / %s" % [e.G.news[0].t, e.G.news[0].d]], p.suivi[i], "trimestre %d" % i)
			(e.G.comp.show as Array).clear()
		if d == "":
			d = _etat_different(e.G, (p.points as Dictionary).values()[-1])
		if d == "":   # la sauvegarde relue en JSON donne la même suite
			var f := EntrepriseBE.new()
			f.lire(JSON.parse_string(JSON.stringify(e.ecrire(), "", false, true)))
			f.graine = 5
			e.graine = 5
			f.trimestre()
			e.trimestre()
			d = _different(f.ecrire(), e.ecrire(), "relue")
		if d != "":
			ecarts.append("%s · %s" % [p.nom, d.left(400)])
	for y: String in ref.lim:
		for k: String in ref.lim[y]:
			var d := _different(EpoquesBE.bornes(k, float(y)), ref.lim[y][k], "bornes %s %s" % [y, k])
			if d != "":
				ecarts.append(d)
	# moteurs tout prêts accessibles et raisons des verrous, par époque
	var techs: Array = OutilsBE.table("TECHS")
	for x: Dictionary in ref.acces:
		var has := {}
		for t: Array in techs:
			if float(t[3]) <= float(x.y) - float(x.recul):
				has[t[0]] = true
		var ep := {"y": float(x.y), "has": has}
		var l := []
		for g in (OutilsBE.table("ENGINES") as Array).size():
			for i in (OutilsBE.table("ENGINES")[g][1] as Array).size():
				var s: Dictionary = (OutilsBE.table("ENG_BASE") as Dictionary).duplicate()
				s.merge(OutilsBE.table("ENGINES")[g][1][i][1], true)
				if EpoquesBE.accessible(s, ep):
					l.append(g * 100 + i)
		var raisons := [["config", "V8"], ["fuelSys", "di"], ["gearbox", "dct"], ["abs", true], ["style", "bio"]].map(func(q: Array) -> String: return EpoquesBE.raison(q[0], q[1], ep))
		var d := _different([l, raisons], [x.moteurs, x.raisons], "accès %d" % int(x.y))
		if d != "":
			ecarts.append(d)
	for y: String in ref.cal:
		var cal := {"ev": CompetitionBE.calendrier(int(y)).map(func(x: Dictionary) -> Array: return [x.key, x.q, x.date, x.n, x.track]), "pil": CompetitionBE.pilotes(int(y))}
		var d := _different(cal, ref.cal[y], "calendrier " + y)
		if d != "":
			ecarts.append(d)
	for x: Array in ref.mon:
		var moi := [EntrepriseBE.montant(x[0], x[1]), EntrepriseBE.nom_monnaie(x[1])]
		if moi != [x[2], x[3]]:
			ecarts.append("%s / %s" % [moi, x])
	return [ecarts.is_empty(), "%d parties, %d trimestres identiques, %.1f ms par trimestre ; %d écart(s) : %s" % [(ref.parties as Array).size(), trimestres, calcul / 1000.0 / maxi(1, trimestres), ecarts.size(), " | ".join(ecarts.slice(0, 7)) if not ecarts.is_empty() else "aucun"]]


func _p() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _test_marque() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var err: Array[String] = []
	Partie.temps_fige = true
	Partie.minute = 600.0
	Partie.argent = 3000000.0
	jeu.atelier.reputation = 85.0
	jeu.atelier.xp.moteur = 5000.0
	car.c.dipl = {"cap": 1, "bts": 1, "ing": 1}
	car.c.emp = "ing"
	car.c.grade = 3
	car.immo.acheter("usine1", "cash")
	var reste := Partie.argent
	var inv := car.investisseurs()
	PanneauxImmo.bureau_etudes(car, "usine1")
	await _images(1)
	_p().appuyer("Fonder ma marque ici")          # sans nom : rien n'est fondé, l'épargne reste
	await _images(1)
	if not car.marque.G.is_empty() or Partie.argent != reste:
		return [false, "marque fondée d'un clic, sans nom"]
	(_p().find_children("*", "LineEdit", true, false)[0] as LineEdit).text = "Automobiles Vallon"
	if not _p().appuyer("Fonder ma marque ici"):
		return [false, "bouton de fondation absent ou grisé : %s" % str(car.conditions_fondation(0.0))]
	await _images(1)
	var e := car.marque
	if e.G.is_empty() or Partie.argent != 0.0 or absf(float(e.G.cash) - reste - inv) > 1.0 or car.c.emp != "fondateur" or car.immo.a("usine1") or e.G.co != "Automobiles Vallon":
		err.append("fondation : caisse %s (attendu %s), argent %s, emploi %s" % [e.G.get("cash"), reste + inv, Partie.argent, car.c.emp])
	# la somme annoncée est celle que montre la trésorerie, dans la même monnaie
	if absf(float(car.c.foundedIn.apport) + float(car.c.foundedIn.investisseurs) - e.en_monnaie(float(e.G.cash))) > 2.0:
		err.append("annoncé %.0f + %.0f, trésorerie %.0f" % [car.c.foundedIn.apport, car.c.foundedIn.investisseurs, e.en_monnaie(float(e.G.cash))])
	if e.G.news[-1].t != "Fondation d'Automobiles Vallon" or "pionniers" in str(e.G.news[-1].d):
		err.append("première actualité : %s, %s" % [e.G.news[-1].t, e.G.news[-1].d])
	_p().appuyer("Commencer")
	await _images(2)
	if not _p() is EcranMarque or not _p().appuyer("Concevoir ma première voiture"):
		return [false, "quartier général : conception introuvable"]
	await _images(2)
	var c := _p() as EcranConception
	if c == null:
		return [false, "écran de conception absent"]
	# chaque réglage se pilote depuis l'écran ; un choix pas encore recherché reste grisé
	var p0 := e.moteur.peakP
	for h: HSlider in c.find_children("*", "HSlider", true, false):
		if h.max_value == 110.0 and h.min_value == 60.0:
			h.value = 86.0
	await _images(12)
	if absf(float(e.S.bore) - 86.0) > 0.01 or e.moteur.peakP == p0:
		err.append("alésage %s, puissance inchangée" % e.S.bore)
	# banc d'essai et moteurs enregistrés, depuis l'étape Moteur
	c.appuyer("Essayer ce moteur au banc")
	await _images(3)
	var bb := _p() as EcranBanc
	if bb == null:
		return [false, "banc d'essai absent"]
	bb.appuyer("Accélération à fond")
	await _images(90)
	var monte: bool = bb.banc.rpm > bb.banc.E.idle * 1.5
	bb.appuyer("Pompe à eau HS")
	await _images(2)
	if not monte or not bb.banc.en_panne("coolant") or not bb._pannes.text.contains("Pompe à eau"):
		err.append("banc : %d tr/min, pannes %s" % [bb.banc.rpm, bb.banc.pannes])
	bb.fermer()
	await _images(2)
	c.appuyer("Enregistrer ce moteur")
	await _fermer_montage()
	await _images(1)
	var pe := e.moteur.peakP
	c._change("bore", 70.0)
	var change := e.moteur.peakP != pe
	c.appuyer("Monter ce moteur")
	await _images(1)
	if not change or absf(e.moteur.peakP - pe) > 0.001 or MesMoteursBE.liste(e).size() != 1:
		err.append("moteur remonté : %s ch au lieu de %s" % [e.moteur.peakP, pe])
	c._change("fuelSys", "mpi")
	c._change("cat", "gpf")
	var etapes := 0
	for i in 12:
		if c.onglet_courant() == 6:
			break
		var avant := c.onglet_courant()
		if c._suivant.disabled:
			err.append("étape %d bloquée : %s" % [avant, c._avis.text])
			break
		if avant == 4:
			for k: String in ["abs", "esp", "tc"]:
				c._change(k, true)
			c._change("passive", "std")
		c._valider()
		await _images(2)
		if c.onglet_courant() != avant:
			etapes += 1
	if etapes != 6 or not c.appuyer("+2 %") or not c.appuyer("Lancer le développement"):
		return [false, "%d étapes, lancement refusé : %s" % [etapes, c._avis.text]]
	await _images(2)
	var q := _p() as EcranMarque
	if q == null or e.G.get("wiz") != null or (e.G.models as Array).size() != 1:
		return [false, "retour au quartier général"]
	# deux ans de temps qui passe : le journal, les décisions et les courses s'enchaînent en fenêtres
	var vues := {}
	e.graine = 42
	for i in 60:
		# trois ans passés, et plus aucune fenêtre par-dessus le siège (elle met le temps en pause)
		if e.G.over or ((e.G.hist as Array).size() >= 3 and _p() is EcranMarque):
			break
		var a := _p()
		if a is EcranMarque:
			if vues.has("journal") and not vues.has("engage") and not CompetitionBE.a_faire(e).is_empty():
				var ev := CompetitionBE.a_faire(e)
				var r := CompetitionBE.engager(e, ev.key, "m1", CompetitionBE.pilotes(int(ev.y))[4].n, 2)
				vues.engage = r
			a.appuyer("Trimestre suivant")
		elif a is LancementBE:
			vues.lancement = true
			a.appuyer("Passer")
		elif a is CourseBE:
			vues.course = true
			a.appuyer("Aller à l'arrivée")
			await _images(3)
			if (a as CourseBE)._fin.text == "":
				err.append("course sans bilan")
			a.fermer()
		elif a.titre != "" and not MarketingBE.decision(e).is_empty():
			vues.decision = true
			a.appuyer("Choisir : " + str(MarketingBE.decision(e).opts[0].l))
		else:
			vues.journal = true
			a.appuyer("Refermer le journal")
		await _images(2)
	var m: Dictionary = e.G.models[0]
	if float(m.sold) <= 0.0 or not vues.has("journal") or not vues.has("lancement") or not vues.has("course"):
		err.append("vendues %s, fenêtres vues %s, faillite %s" % [m.sold, vues.keys(), e.G.over])
	# un prix tapé dans la monnaie de l'année ; les articles du journal disent la même chose que le web (js/22 longReview)
	q.choisir_onglet(1)
	await _images(2)
	var champ := q._onglets.get_tab_control(1).find_children("Prix", "LineEdit", true, false)[0] as LineEdit
	champ.text = "12 345"
	champ.text_submitted.emit(champ.text)
	await _images(2)
	if int(OutilsBE.rond(e.en_monnaie(float(m.price)))) != 12345:
		err.append("prix tapé : %s" % e.prix(float(m.price)))
	var art := " ".join(JournalBE.article(e, {"note": 11.0, "pros": ["un moteur souple", "un prix serré"], "cons": ["un coffre étroit"]}, {"name": "Essai", "price": 1.0, "met": {"body": "berline", "P": 60.0, "dw": 1.0, "defects": ["Freinage"]}}, false))
	if art != "Nous avons pris le volant de la nouvelle Essai. Côté qualités, on retient un moteur souple, et un prix serré. Seul regret : un coffre étroit. Plus ennuyeux, notre voiture d'essai a connu des pannes (freinage). Notre verdict : correcte, sans plus.":
		err.append("article : " + art)
	# toutes les pages se construisent, à la manette aussi (LB / RB)
	for i in 7:
		q.choisir_onglet(i)
		await _images(1)
		if q._onglets.get_tab_control(i).get_child(0).get_child_count() < 2:
			err.append("page %d vide" % i)
	# le temps passe tout seul à l'écran, pas ailleurs
	var qt := float(e.G.qt)
	await _images(30)
	var passe := float(e.G.qt) != qt
	# sauvegarde en JSON puis relecture
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire(), "", false, true))
	var cache: bool = not jeu.hud.visible and jeu.get_tree().paused
	if not _p().appuyer("Retour en ville"):   # après un passage par la conception, le journal et les courses
		err.append("bouton Retour en ville")
	await _images(3)
	if not cache or not jeu.hud.visible or jeu.get_tree().paused or Interface.bloque_le_jeu():
		err.append("ville : cachée %s, revenue %s, pause %s" % [cache, jeu.hud.visible, jeu.get_tree().paused])
	Interface.fermer_tout()
	qt = float(e.G.qt)
	await _images(20)
	if not passe or float(e.G.qt) != qt:
		err.append("temps : passe au siège %s, arrêté en ville %s" % [passe, float(e.G.qt) == qt])
	car.lire(d)
	var relu: bool = car.marque.G.co == "Automobiles Vallon" and (car.marque.G.models as Array).size() == 1 and int(car.marque.G.y) == int(e.G.y) and absf(float(car.marque.G.cash) - float(e.G.cash)) < 1.0 and car.siege("usine1")
	PanneauxImmo.fiche(car, "usine1")
	await _images(1)
	var siege: bool = _p().appuyer("Ouvrir le quartier général")
	await _images(1)
	siege = siege and _p() is EcranMarque
	Interface.fermer_tout()
	Partie.temps_fige = false
	return [err.is_empty() and relu and siege, "%s, %s ch, %s vendues en 3 ans, caisse %s ; fenêtres %s ; relue %s, siège %s ; erreurs : %s" % [m.name, OutilsBE.nombre(m.met.P), OutilsBE.nombre(m.sold), e.argent(e.G.cash), vues.keys(), relu, siege, " | ".join(err) if not err.is_empty() else "aucune"]]


func _test_vingt_ans() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var err: Array[String] = []
	Interface.fermer_tout()
	Partie.temps_fige = false
	Partie.jour = 12
	Partie.minute = 640.0
	Partie.argent = 4321.0
	car.clore_marque()
	var e := car.marque
	e.fonder({"co": "Marque du siècle", "y": 1950, "cash": 9e7, "debt": 0.0, "fac": 2, "rep": 45.0})
	car.c.emp = "fondateur"
	car.c.founded = "Marque du siècle"
	car.c.foundedIn = {"id": "", "usine": "le terrain industriel", "fac": 2, "apport": 0.0, "investisseurs": 9e7}
	e.graine = 33
	# le siège s'ouvre, le temps de la ville s'arrête ; vingt ans passent, puis on rentre
	var ecran := EcranMarque.ouvrir(car)
	e.G.spd = 0.0
	await _images(1)
	var ville := [Partie.jour, Partie.minute, Partie.argent, jeu.mode]
	var place: Vector3 = jeu.voiture.global_position
	for i in 80:
		_jouer(e, i)
		e.trimestre()
		(e.G.comp.show as Array).clear()
		e.G.pendingNews = []
		if e.G.over:
			break
	if e.G.over or int(e.G.y) != 1970 or (e.G.hist as Array).size() != 20:
		err.append("année %s, faillite %s" % [e.G.y, e.G.over])
	if not MarketingBE.decision(e).is_empty():
		MarketingBE.decider(e, 0)
	ecran.actualiser()
	await _images(30)
	for h: Dictionary in e.G.hist:            # seule chose qui change en ville : sa part des bénéfices, chaque année (PaieFondateur)
		ville[2] += float(PaieFondateur.part(float(h.profit))[1])
	if absf(Partie.argent - float(ville[2])) < 1.0:
		ville[2] = Partie.argent
	if [Partie.jour, Partie.minute, Partie.argent, jeu.mode] != ville or not place.is_equal_approx(jeu.voiture.global_position):
		err.append("la ville a bougé pendant ce temps : %s → %s" % [ville, [Partie.jour, Partie.minute, Partie.argent, jeu.mode]])
	ecran.appuyer("Retour en ville")
	await _images(3)
	if Interface.bloque_le_jeu() or jeu.get_tree().paused or not jeu.hud.visible or Partie.argent != ville[2]:
		err.append("retour en ville : panneau %s, pause %s" % [Interface.bloque_le_jeu(), jeu.get_tree().paused])
	MarcheDurBE.commencer(e, false)           # ce que fait la relecture d'une marque d'avant cette règle : même départ des deux côtés
	# vrai fichier de partie, puis une partie neuve, puis chargement
	var fichier := "user://test_marque.json"
	var avant: Dictionary = car.marque.ecrire()
	var ecrit := Sauvegarde.sauvegarder(fichier)
	var octets := FileAccess.get_file_as_bytes(fichier).size()
	car.clore_marque()
	var t0 := Time.get_ticks_usec()
	var lu := Sauvegarde.charger(fichier)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))
	var d := _etat_different(car.marque.ecrire(), avant) if lu else "chargement refusé"
	if not ecrit or d != "":
		err.append("après chargement : %s" % d)
	# la partie relue continue exactement comme l'autre
	var g := car.marque
	g.graine = 77
	e.graine = 77
	for i in 8:
		g.trimestre()
		e.trimestre()
	d = _etat_different(g.ecrire(), e.ecrire())
	if d != "":
		err.append("deux ans plus tard : %s" % d)
	Interface.fermer_tout()
	car.clore_marque()
	if jeu.get_tree().paused:
		err.append("ville encore en pause")
	return [err.is_empty(), "20 ans, %d modèles, caisse %s, %d actualités ; fichier %d Ko, chargement %.0f ms ; erreurs : %s" % [(avant.models as Array).size(), EntrepriseBE.montant(avant.cash, 1970), (avant.news as Array).size(), octets / 1024, ms, " | ".join(err).left(600) if not err.is_empty() else "aucune"]]


func _test_banc() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_banc_references.json"))
	var ecarts: Array[String] = []
	var casses := 0
	var t0 := Time.get_ticks_usec()
	for i in (ref.cas as Array).size():
		var c: Dictionary = ref.cas[i]
		var b := BancBE.new(OutilsBE.conception(c.S))
		var releves := []
		var rouler := func(n: int, dt: float, tous: int) -> void:
			for k in n:
				b.avancer(dt)
				if k % tous == 0:
					var x := b.etat
					releves.append({"rpm": b.rpm, "load": b.charge, "tq": x.tq, "pw": x.pw, "pr": x.pr, "lh": x.lh, "bsfc": x.bsfc, "pOil": x.pOil, "duty": x.duty, "T": b.T.duplicate(), "dmg": b.dmg.duplicate(), "casse": b.casse.get("k", "")})
		b.regler(c.r, c.l)
		rouler.call(200, 0.05, 50)
		for f: String in c.f:
			b.provoquer(f, true)
		var noms := (c.f as Array).map(func(f: String) -> Array: return [BancBE.nom_panne(f, b.E), BancBE.texte_panne(f, b.E), b.en_panne(f)])
		var d := _different([noms, b.E.peakP], [c.noms, c.peakP], "pannes")
		rouler.call(200, 0.05, 50)
		b.tout_reparer()
		b.accelerer()
		rouler.call(400, 0.03, 25)
		casses += 1 if not b.casse.is_empty() else 0
		if d == "":
			d = _different(releves, c.etapes, "relevé")
		if d != "":
			ecarts.append("moteur %d · %s" % [i, d.left(260)])
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	return [ecarts.is_empty(), "%d moteurs, %d casses, %.0f ms en tout ; %d écart(s) : %s" % [(ref.cas as Array).size(), casses, ms, ecarts.size(), " | ".join(ecarts.slice(0, 5)) if not ecarts.is_empty() else "aucun"]]


## Boîte englobante d'une pièce en millimètres, comme le web : dans le repère du moteur, à l'angle où il est posé.
static func _boite_piece(p: Dictionary) -> AABB:
	var bb := AABB()
	var vide := true
	for n: MeshInstance3D in p.noeuds:
		for i in n.mesh.get_surface_count():
			var v: PackedVector3Array = n.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var g := n.get_parent() as Node3D
			var t := Transform3D.IDENTITY
			while g is Node3D and not g.get_parent() is Moteur3dBE:
				t = g.transform * t
				g = g.get_parent() as Node3D
			for q in t * v:
				if vide:
					bb = AABB(q, Vector3.ZERO)
					vide = false
				else:
					bb = bb.expand(q)
	return bb


func _test_moteur_3d() -> Array:
	const TOLERANCE := 15.0      # mm : facettes, contrepoids en éventail, courroie de distribution qui épouse ses poulies, extrémités de tubes
	# le rotatif reprend l'admission détaillée des moteurs à pistons ; le web n'y met que des formes simples et ni l'un ni l'autre capteur
	const ROTATIF := ["Boîtier papillon", "Boîte à air et filtre", "Carburateur"]
	const EN_PLUS := ["Capteur de position papillon", "Débitmètre d'air"]
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_moteur3d_references.json"))
	var ecarts: Array[String] = []
	var pieces := 0
	var pire := 0.0
	var temps := 0.0
	var long_ := 0.0
	for c: Dictionary in ref.cas:
		var S := OutilsBE.conception(c.S)
		var E := MoteurBE.new(S)
		var t0 := Time.get_ticks_usec()
		var m := Moteur3dBE.creer(E)
		var dt := (Time.get_ticks_usec() - t0) / 1000.0
		temps += dt
		m.poser(0.7)
		long_ = maxf(long_, dt)
		var qui := "%s %s" % [S.config, S.aspiration]
		var web := {}
		for x: Array in c.pieces:
			web[x[0]] = web.get(x[0], []) + [x]
		for p in m.pieces:
			pieces += 1
			var l: Array = web.get(p.name, [])
			if l.is_empty() and E.rot > 0.0 and EN_PLUS.has(p.name):
				continue
			if l.is_empty():
				ecarts.append("%s : « %s » n'existe pas dans le web" % [qui, p.name])
				continue
			var x: Array = l.pop_front()
			if p.desc != x[1] or p.genre != x[2]:
				ecarts.append("%s, %s : « %s » (%s), web « %s » (%s)" % [qui, p.name, p.desc, p.genre, x[1], x[2]])
			if x[3] == null or (E.rot > 0.0 and ROTATIF.has(p.name)):
				continue
			var bb := _boite_piece(p)
			var e := 0.0
			for k in 3:
				e = maxf(e, maxf(absf(bb.position[k] - float(x[3][0][k])), absf(bb.end[k] - float(x[3][1][k]))))
			pire = maxf(pire, e)
			if e > TOLERANCE:
				ecarts.append("%s, %s : %.1f mm d'écart (%s → %s, web %s)" % [qui, p.name, e, bb.position.round(), bb.end.round(), x[3]])
		for nom: String in web:
			if not (web[nom] as Array).is_empty():
				ecarts.append("%s : il manque « %s »" % [qui, nom])
		for i in 12:
			m.poser(i * 1.1)
		m.ecorcher(true)
		m.designer(m.visibles()[0])
		m.chauffer({"man": 900.0, "head": 110.0}, false)
		m.chauffer({"man": 900.0, "head": 110.0}, true, ["Bielles"])
		m.free()
	var ok := ecarts.is_empty()
	return [ok, "%d moteurs, %d pièces, écart maximal %.1f mm, construction %.0f ms en moyenne, %.0f au plus%s" % [(ref.cas as Array).size(), pieces, pire, temps / (ref.cas as Array).size(), long_, "" if ok else " ; %d écarts : %s" % [ecarts.size(), "\n   ".join(ecarts.slice(0, 12))]]]


func _test_essais() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_essais_references.json"))
	var ecarts: Array[String] = []
	var releves := 0
	var en_panne := 0
	for i in (ref.cas as Array).size():
		var c: Dictionary = ref.cas[i]
		var usure := {"dmg": {}, "casse": {}, "pannes": {}}
		for k: String in c.pannes:
			usure.pannes[k] = true
			en_panne += 1
		var x := EssaisBE.new(OutilsBE.conception(c.S), usure)
		if x.fiche() != str(c.fiche).replace("\u202f", " ").replace("\u00a0", " "):
			var a := x.fiche().split("\n")
			var b := str(c.fiche).split("\n")
			for k in a.size():
				if k >= b.size() or a[k] != b[k]:
					ecarts.append("n° %d, fiche : %s / %s" % [i, a[k], b[k] if k < b.size() else "—"])
					break
		var dep := [x.depart_arrete(400.0), x.depart_arrete(1000.0)]
		var err := _different(dep, c.departs)
		x.rouler()
		for k in 900:
			x.avancer(0.05, float(c.vise) if k < 500 else 50.0)
			var fini := not x.casse.is_empty()
			if k % 60 == 0 or fini:
				var w: Dictionary = c.route[mini(k / 60 if not fini else (c.route as Array).size() - 1, (c.route as Array).size() - 1)]
				releves += 1
				if fini:
					if x.casse.k != w.casse:
						err += " casse %s / %s" % [x.casse.k, w.casse]
				else:
					err += _different({"v": x.r.v, "x": x.r.x, "g": x.r.g, "mode": x.r.mode, "charge": x.r.charge, "conso": x.consommation() if float(x.r.v) > 1.0 else 0.0, "casse": ""}, w, " roulage %d" % k)
			if fini or err != "":
				break
		x.casse = {}
		var g := [int(c.endu.graine)]
		var p := x.endurance(int(c.endu.km), c.endu.conduite, c.endu.entretien, func() -> float:
			g[0] = g[0] * 48271 % 2147483647
			return g[0] / 2147483647.0)
		err += _different({"organes": p.organes.map(func(o: Dictionary) -> Array: return [o.k, o.life]), "ev": p.ev.size(), "noms": p.ev.filter(func(v: Dictionary) -> bool: return v.t != "maint").slice(0, 6).map(func(v: Dictionary) -> Array: return [v.km, v.n, v.c]), "maintC": p.entretien, "repC": p.reparations, "moteurs": p.moteurs, "premiere": p.premiere, "vie": p.vie,
			"graine": c.endu.graine, "km": c.endu.km, "conduite": c.endu.conduite, "entretien": c.endu.entretien}, c.endu, " endurance")
		if err != "":
			ecarts.append("n° %d %s" % [i, err])
	return [ecarts.is_empty(), "%d voitures, %d pannes provoquées, %d relevés de roulage, %d écart(s) %s" % [(ref.cas as Array).size(), en_panne, releves, ecarts.size(), "\n   ".join(ecarts.slice(0, 8))]]


func _test_ecran_essais() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var err: Array[String] = []
	Interface.fermer_tout()
	var avant := car.marque
	var e := EntrepriseBE.new()
	car.marque = e
	e.fonder({"co": "Essais", "y": 2000, "cash": 9e7, "debt": 0.0, "fac": 2, "rep": 40.0})
	e.concevoir()
	e.calculer()
	var p := EcranEssais.ouvrir(car)
	await _images(3)
	# les listes et la piste changent ensemble, dans les deux sens
	for i in PisteBE.DECORS.size():
		var d: String = PisteBE.DECORS[i][0]
		p.regler_decor(d)
		await _images(1)
		var par_code := p._liste_decor.selected == i and p.piste.decor == d
		p._liste_decor.select((i + 1) % PisteBE.DECORS.size())
		p._liste_decor.item_selected.emit((i + 1) % PisteBE.DECORS.size())
		if not par_code or p.piste.decor != PisteBE.DECORS[(i + 1) % PisteBE.DECORS.size()][0]:
			err.append("décor %s : liste %d" % [d, p._liste_decor.selected])
	for i in PisteBE.VUES.size():
		p.regler_vue(PisteBE.VUES[i][0])
		await _images(1)
		if p._liste_vue.selected != i or p.piste.vue != PisteBE.VUES[i][0]:
			err.append("vue %s : liste %d" % [PisteBE.VUES[i][0], p._liste_vue.selected])
	if p.piste._bandes.size() != 3 or p.piste._roues.size() != 4:
		err.append("piste : %d bandes, %d roues" % [p.piste._bandes.size(), p.piste._roues.size()])
	p.appuyer("Lancer le 400 m")
	await _images(60)
	if p.course.is_empty() or p.piste._x <= 0.5 or absf((p.piste._roues[0] as Node3D).rotation.x) < 0.01:
		err.append("départ : %.1f m après une seconde" % p.piste._x)
	await _images(int(ceilf(float(p.essai.C.temps.t400) * 60.0)))
	if not p.course.is_empty() or not p._message.text.begins_with("400 m en"):
		err.append("arrivée du 400 m : « %s »" % p._message.text)
	p.appuyer("Rouler à vitesse stabilisée")
	p._visee.value = 60.0
	await _images(900)
	if not p._message.text.begins_with("Stabilisé à 60 km/h"):
		err.append("roulage : « %s »" % p._message.text)
	p.appuyer("Arrêter le roulage")
	p.choisir_onglet(1)
	await _images(2)
	p.appuyer("Lancer l'endurance")
	await _images(int(EcranEssais.DUREE_ENDURANCE * 60.0) + 10)
	if not p._endu.is_empty() or not p._compteur.text.contains("300"):
		err.append("endurance : %s" % p._compteur.text)
	# un organe casse : l'essai est refusé jusqu'à la remise en état
	p.essai.casser("rods", 7000.0, 150.0)
	p.appuyer("Lancer le 400 m")
	await _images(2)
	var c := _p()
	if c == p or not p.course.is_empty():
		err.append("casse non annoncée")
	else:
		c.appuyer("Reconstruire le moteur")
		await _images(2)
		if not p.essai.casse.is_empty() or _p() != p:
			err.append("remise en état sans effet")
	# fatigue et casse communes au banc et à la piste (js/02 ui.dmg, ui.broken) ; un réglage ne répare rien, un autre moteur si
	p.essai.dmg = {"rods": 0.4}
	p.fermer()
	await _images(2)
	var b := EcranBanc.ouvrir(car)
	await _images(2)
	if absf(float(b.banc.fatigue()[1]) - 0.4) > 0.05 or not b._tuiles.text.contains("Fatigue"):
		err.append("fatigue de la piste absente au banc : %s" % str(b.banc.fatigue()))
	b._vue.regler_thermique(true)
	if not b._vue._camera.button_pressed or not b._vue.thermique:
		err.append("caméra thermique : interrupteur et vue en désaccord")
	b.banc.provoquer("fuelpump", true)
	var pmax := b.banc.E.peakP
	b.banc.casse = {"k": "gearbox", "rpm": 5000.0}
	b.fermer()
	await _images(2)
	p = EcranEssais.ouvrir(car)
	if p.essai.E.peakP != pmax or p.essai.pannes().size() != 1 or pmax >= e.moteur.peakP:
		err.append("panne du banc absente de la piste : %.0f ch, banc %.0f" % [p.essai.E.peakP, pmax])
	p.appuyer("Lancer le 400 m")
	await _images(2)
	if not p.course.is_empty() or _p() == p or not _p()._lbl_titre.text.begins_with("Transmission cassée"):
		err.append("casse au banc ignorée sur la piste")
	Interface.fermer_tout()
	await _images(1)
	e.S.bore = float(e.S.bore) + 1.0
	e.calculer()
	var garde: bool = not e.usure.casse.is_empty()
	MesMoteursBE.monter(e, MesMoteursBE.enregistrer(e, "Neuf"))
	if not garde or not e.usure.casse.is_empty() or not e.usure.dmg.is_empty():
		err.append("moteur changé : usure %s" % str(e.usure))
	Interface.fermer_tout()
	car.marque = avant
	await _images(2)
	return [err.is_empty(), "cinq décors, quatre vues, 400 m, 60 km/h stabilisés, 300 000 km" if err.is_empty() else " ; ".join(err)]


func _test_missions() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_missions_references.json"))
	var ecarts: Array[String] = []
	var err := _different(MissionsBE.LISTE, ref.missions)
	if err != "":
		ecarts.append("cahiers " + err)
	for i in (ref.voitures as Array).size():
		var v: Dictionary = ref.voitures[i]
		var e := LibreBE.new({} if v.base != "" else {"S": v.S})
		if v.base != "":
			e.charger_base(v.base)
		err = _different({"P": e.moteur.peakP, "cout": e.cout_fabrication()}, {"P": v.P, "cout": v.cout})
		for k in MissionsBE.LISTE.size():
			var r := MissionsBE.evaluer({"cahier": MissionsBE.LISTE[k][2]}, e)
			err += _different({"note": r.note, "fit": r.loge, "ok": r.lignes.map(func(x: Dictionary) -> bool: return x.ok), "s": r.lignes.map(func(x: Dictionary) -> float: return x.s)}, v.notes[k], " mission %d" % k)
		if err != "":
			ecarts.append("voiture %d (%s) %s" % [i, v.base, err])
	return [ecarts.is_empty(), "%d voitures × %d missions, %d écart(s) %s" % [(ref.voitures as Array).size(), MissionsBE.LISTE.size(), ecarts.size(), "\n   ".join(ecarts.slice(0, 6))]]


## Le premier conseil ne donne ni valeur ni note, et le sens qu'il annonce est le bon : pousser le curseur de ce côté, sans savoir de combien,
## rapproche de l'exigence ou fait monter la note.
func _verifier_indice(nom: String, mission: Dictionary, r: Dictionary, avant: Dictionary, faux: Array[String]) -> void:
	var dit := str(r.indice)
	if "/ 20" in dit or " de %s à " % OutilsBE.nombre(r.avant, 1) in dit:
		faux.append("%s : le premier conseil en dit trop (%s)" % [nom, dit])
	if r.base != "":
		if "« %s »" % OutilsBE.t("PRESETS", r.base).label in dit:
			faux.append("%s : voiture de base déjà nommée" % nom)
		return
	if (r.changes as Array).size() != 1:
		return
	var k: String = r.changes[0][0]
	var it: Dictionary = ConseilBE.reglage(k).it
	if str(it.type) != "range":
		return
	var monte := "à augmenter" in dit
	if monte == ("à baisser" in dit):
		faux.append("%s : sens absent (%s)" % [nom, dit])
		return
	var e := LibreBE.new({"S": avant.duplicate(true)})
	var r0 := MissionsBE.evaluer(mission, e)
	var i := (mission.cahier as Array).find_custom(func(x: Dictionary) -> bool: return "« %s »" % MissionsBE.texte(x) in dit)
	var bon := false
	for pas: float in [0.03, 0.06, 0.1, 0.14]:
		var x := clampf(float(avant[k]) + (pas if monte else -pas) * (float(it.max) - float(it.min)), float(it.min), float(it.max))
		var s := avant.duplicate(true)
		ConceptionBE.choisir(k, snappedf(x, float(it.step)), s)
		e.S = s
		e.calculer()
		var q := MissionsBE.evaluer(mission, e)
		bon = bon or float(q.brut) > float(r0.brut) + 0.01 or ConseilBE._ecart(mission.cahier[i], q.lignes[i]) < ConseilBE._ecart(mission.cahier[i], r0.lignes[i]) - 0.001
	if not bon:
		faux.append("%s : mauvais sens (%s)" % [nom, dit])


## Une voiture au bout de ce qu'elle peut donner : le conseil nomme une autre base, et en suivant la suite on dépasse 17.
func _test_conseil_autre_base() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var faux: Array[String] = []
	var suivi: Array[String] = []
	for depart: String in ["coupe", "supercar"]:
		var mission := {"cahier": MissionsBE.LISTE[6][2]}
		var e := LibreBE.new({})
		e.charger_base(depart)
		var l := [float(MissionsBE.evaluer(mission, e).note)]
		var base := ""
		for i in 24:
			var r: Dictionary = await ConseilBE.chercher(mission, e.S, jeu)
			if (r.changes as Array).is_empty() and r.base == "":
				break
			if r.base != "":
				base = "%s (%s promis)" % [r.base, OutilsBE.nombre(r.promesse, 1)]
				e.charger_base(r.base)
			for x: Array in r.changes:
				ConceptionBE.choisir(x[0], x[1], e.S)
				e.calculer()
			l.append(float(MissionsBE.evaluer(mission, e).note))
			if l[-1] >= 17.0:
				break
		var plat := 0
		for i in range(2, l.size()):
			plat = maxi(plat, 1 if l[i] == l[i - 1] and l[i] == l[i - 2] and l[i] >= 14.0 else 0)
		if plat > 0:
			faux.append("%s : trois conseils de suite sans rien gagner" % depart)
		if l[-1] < 17.0:
			faux.append("%s : arrêté à %s" % [depart, l[-1]])
		if depart == "coupe" and base == "":
			faux.append("coupe : aucune autre base proposée")
		suivi.append("%s : %s ; autre base : %s" % [depart, " → ".join(l.map(func(n: float) -> String: return OutilsBE.nombre(n, 1))), base if base != "" else "non"])
	# à l'écran : d'abord le sens, puis la valeur ; un changement remet le bouton à zéro
	Interface.fermer_tout()
	var c0: Variant = car.c.get("mission")
	car.c.mission = {"titre": "Essai", "grade": 1, "cahier": MissionsBE.LISTE[3][2], "essais": 0}
	EcranConception.ouvrir_libre(car)
	await _images(2)
	var p := _p() as EcranConception
	(p.e as LibreBE).charger_base("roadster")
	p._refaire()
	p._demander_conseil()
	while p._conseiller.disabled:
		await _images(1)
	var un := p._lbl_conseil.text
	var bouton := p._conseiller.text
	p._demander_conseil()
	var deux := p._lbl_conseil.text
	if not "est à revoir" in un and not "à augmenter" in un and not "à baisser" in un or "/ 20" in un or bouton != "Être plus précis" or not "/ 20" in deux or p._conseiller.text != "Demander un conseil":
		faux.append("écran : « %s » puis « %s » (%s)" % [un, deux, bouton])
	p._change("bore", float(p.e.S.bore) + 1.0)
	p._recalculer()
	if p._lbl_conseil.visible or not p._conseil_recu.is_empty():
		faux.append("écran : conseil gardé après un changement")
	Interface.fermer_tout()
	car.c.mission = c0
	return [faux.is_empty(), "%s ; « %s » puis « %s » ; %s" % [" | ".join(suivi), un, deux, "rien à signaler" if faux.is_empty() else " | ".join(faux)]]


## Choix qui se lisent tout seuls, ou que l'aide d'origine explique déjà en entier.
const CHOIX_CLAIRS := ["vAngle", "timing", "valveMat", "springs", "ecuFuel", "turboStage", "turboType", "turboBearing", "oilGrade", "style", "bumper", "mirrors", "gMat", "gTeeth", "gSync", "clutch", "seats", "media", "headMat"]


func _test_choix_expliques() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var err: Array[String] = []
	var connus := {}
	var n := 0
	for groupes: Array in (OutilsBE.table("UI") as Dictionary).values():
		for g: Dictionary in groupes:
			connus[str(g.t)] = true
			for it: Dictionary in g.items:
				var k := str(it.get("k", ""))
				connus[k] = true
				if str(it.type) == "toggle" and MotsReglagesBE.aide(it) == "":
					err.append("« %s » sans explication" % it.l)
				if str(it.type) != "seg":
					continue
				var c := str(MotsReglagesBE.MEMES.get(k, k))
				for op: Array in it.opts:
					connus["%s:%s" % [c, op[0]]] = true
					if CHOIX_CLAIRS.has(k):
						continue
					n += 1
					if MotsReglagesBE.choix(k, op[0]) == "":
						err.append("%s « %s » sans explication" % [it.l, op[1]])
	for k: String in MotsReglagesBE.GROUPES.keys() + MotsReglagesBE.REGLAGES.keys():
		if not connus.has(k):
			err.append("clé inconnue : %s" % k)
	for k: String in MotsReglagesBE.CHOIX:
		for v: String in MotsReglagesBE.CHOIX[k]:
			if not connus.has("%s:%s" % [k, v]):
				err.append("choix inconnu : %s %s" % [k, v])
	# à l'écran : le choix en cours, et lui seul
	Interface.fermer_tout()
	EcranConception.ouvrir_libre(car)
	await _images(2)
	var p := _p() as EcranConception
	(p.e as LibreBE).charger_base("berline")
	p._refaire()
	p._change("fuelSys", "mpi")
	p._recalculer()
	var lu := MotsBE.lu(p)
	if not "Injection multipoint : un injecteur devant chaque cylindre" in lu or "Carburateur : l'air aspire" in lu or not "Tout ce qui ouvre et ferme les soupapes" in lu:
		err.append("écran : choix en cours mal expliqué")
	Interface.fermer_tout()
	# une technologie qui débloque un choix en dit le sens
	if not "un seul bras en bas" in MotsReglagesBE.debloque([["suspF", "mac"], ["suspR", "mac"]]).to_lower() or MotsReglagesBE.debloque([["suspF", "mac"], ["suspR", "mac"]]).count("bras") != 1 or MotsReglagesBE.debloque([]) != "":
		err.append("recherche : %s" % MotsReglagesBE.debloque([["suspF", "mac"], ["suspR", "mac"]]))
	return [err.is_empty(), "%d choix expliqués ; %s" % [n, "rien à signaler" if err.is_empty() else " | ".join(err)]]
func _test_grades_ingenieur() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var avant := car.ecrire()
	var jour := Partie.jour
	var r := {}
	Interface.fermer_tout()
	car.lire({"dipl": {"cap": 1, "bts": 1, "ing": 1}})
	jeu.atelier.reputation = 60.0
	jeu.atelier.xp.moteur = 5000.0
	Partie.jour = 40
	r.embauche = MissionsBE.postuler(car)
	var e := LibreBE.new({})
	# une exigence tenue sur deux, l'autre ratée de peu : la note se règle au point près
	var rendre := func(voulue: float) -> Dictionary:
		var p := float(e.mesurer(e.moteur, e.vehicule).mass)
		car.c.mission = {"titre": "Essai", "grade": 0, "essais": 0, "cahier": [{"k": "cyl", "n": e.moteur.c.n}, {"k": "mass", "max": p / (1.0 + 0.2 * (2.0 - voulue / 10.0))}]}
		return MissionsBE.soumettre(car, e)
	var basse: Dictionary = rendre.call(14.5)
	r.sous_15 = absf(float(basse.note) - 14.5) < 0.01 and int(car.c.qual) == 0 and basse.valide
	var juste: Dictionary = rendre.call(15.0)
	r.des_15 = absf(float(juste.note) - 15.0) < 0.01 and int(car.c.qual) == 1
	# une seule mission par jour, même abandonnée
	MissionsBE.nouvelle(car)
	car.c.mission = null
	MissionsBE.centre(car)
	await _images(1)
	var dit := MotsBE.lu(_p())
	r.une_par_jour = not MissionsBE.mission_possible(car) and "déjà eu votre mission du jour" in dit
	r.dit = "au moins 15/20" in dit and "Passer encore 10 jours à ce grade" in dit
	r.objectif = car.objectifs().any(func(x: Dictionary) -> bool: return x.id == "grade" and (x.manque as Array).any(func(m: String) -> bool: return "10 jours" in m))
	Interface.fermer_tout()
	Partie.jour = 41
	r.lendemain = MissionsBE.mission_possible(car)
	car.c.mission = null
	# les missions sont faites, pas les jours ; la promotion attend au Centre le dixième
	car.c.qual = int(MissionsBE.grade(car).need)
	Partie.jour = 49
	r.trop_tot = not MissionsBE.promouvoir(car) and MissionsBE.manque_promotion(car) == (["Passer encore 1 jour à ce grade"] as Array[String])
	Partie.jour = 50
	r.pret = car.objectifs().any(func(x: Dictionary) -> bool: return x.id == "grade" and (x.manque as Array).is_empty())
	MissionsBE.centre(car)
	await _images(1)
	r.promu = int(car.c.grade) == 1 and int(car.c.qual) == 0 and "Promotion" in MotsBE.lu(_p()) and MissionsBE.note_voulue(car) == 16 and MissionsBE.jours_restants(car) == 10
	Interface.fermer_tout()
	# partie enregistrée avant : grade gardé, rien à attendre
	car.c.grade = 2
	car.c.erase("grade_jour")
	car.c.erase("mission_jour")
	r.ancienne = MissionsBE.mission_possible(car) and MissionsBE.jours_restants(car) == 0 and MissionsBE.note_voulue(car) == 17
	car.c.qual = int(MissionsBE.grade(car).need)
	r.ancienne_promue = MissionsBE.promouvoir(car) and int(car.c.grade) == 3 and MissionsBE.manque_promotion(car).is_empty()
	car.lire(avant)
	Partie.jour = jour
	await _images(1)
	return [r.values().all(func(x: bool) -> bool: return x), str(r)]


func _test_conseils_de_mission() -> Array:
	var faux: Array[String] = []
	var suivi: Array[String] = []
	for m: Array in MissionsBE.LISTE:
		var mission := {"cahier": m[2]}
		var e := LibreBE.new({})
		var base := ""
		var note := -1.0
		for k: String in OutilsBE.table("PRESETS"):       # la voiture de base la plus proche, comme on la choisit en lisant la note
			e.charger_base(k)
			var n := float(MissionsBE.evaluer(mission, e).note)
			if n > note:
				note = n
				base = k
		e.charger_base(base)
		var l := [note]
		for i in 14:
			var r: Dictionary = await ConseilBE.chercher(mission, e.S, jeu)
			if (r.changes as Array).is_empty() and r.base == "":
				break
			var avant: Dictionary = e.S.duplicate(true)
			if r.base != "":
				e.charger_base(r.base)
			for x: Array in r.changes:
				ConceptionBE.choisir(x[0], x[1], e.S)
				e.calculer()
			var apres := MissionsBE.evaluer(mission, e)
			_verifier_indice(m[1], mission, r, avant, faux)
			if float(apres.note) != float(r.apres) or r.base == "" and float(apres.note) < float(l[-1]) or not OutilsBE.nombre(float(r.promesse), 1) in str(r.texte):
				faux.append("%s : annoncé %s, obtenu %s (%s)" % [m[1], r.apres, apres.note, r.texte])
			l.append(apres.note)
			if float(apres.note) >= 17.0 and i >= 1:
				break
		if float(l.max()) < 17.0:
			faux.append("%s : bloqué à %s" % [m[1], l.max()])
		suivi.append("%s (%s) %s" % [m[1], base, " → ".join(l.map(func(n: float) -> String: return OutilsBE.nombre(n, 1)))])
	return [faux.is_empty(), "%s ; écarts : %s" % [" | ".join(suivi), "aucun" if faux.is_empty() else " | ".join(faux)]]


func _test_mode_libre() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var err: Array[String] = []
	Interface.fermer_tout()
	var avant := car.ecrire()
	car.lire({"dipl": {"cap": 1, "bts": 1, "ing": 1}})
	jeu.atelier.reputation = 60.0
	jeu.atelier.xp.moteur = 5000.0
	Partie.argent = 1000.0
	# la porte du Centre technique : embauche puis mission
	(AccesMonde._portes["bureau"] as Callable).call({})
	await _images(1)
	if not _p().appuyer("Postuler comme ingénieur") or car.c.emp != "ing" or car.employeur().sem != 4800.0 or not str(car.employeur().nom).begins_with("Ingénieur"):
		err.append("embauche : %s" % str(car.employeur()))
	await _images(2)
	_p().appuyer("Demander une mission")
	await _images(2)
	if not car.c.mission is Dictionary:
		return [false, "aucune mission donnée"]
	car.c.mission = {"titre": "Essai", "grade": 0, "cahier": [{"k": "cyl", "n": 12}, {"k": "P", "lo": 2000, "hi": 2100}], "essais": 0}
	_p().appuyer("Ouvrir le bureau d'études")
	await _images(3)
	var p := _p() as EcranConception
	if p == null or p.pages.size() != 6 or not p._titre_visible().contains("Essai") or not p._lbl_sous_titre.text.contains("Note estimée"):
		return [false, "écran libre : %s" % (p._titre_visible() if p else "absent")]
	for i in 6:                          # toutes les étapes sont ouvertes, sans époque
		p.choisir_onglet(i)
		await _images(1)
		if p.onglet_courant() != i:
			err.append("étape %d verrouillée" % i)
	for k: String in OutilsBE.table("PRESETS"):
		(p.e as LibreBE).charger_base(k)
		p._refaire()
		if not is_finite(p.e.moteur.peakP) or not is_finite(p.e.vehicule.mass) or p._cles.text.contains("nan") or p._cles.text.contains("inf"):
			err.append("voiture de base %s : %s" % [k, p._cles.text])
	(p.e as LibreBE).charger_base("berline")
	p._refaire()
	p.appuyer("Soumettre au chef de projet")
	await _images(2)
	if not car.c.mission is Dictionary or int(car.c.mission.essais) != 1 or absf(car.reputation() - 59.0) > 0.01:
		err.append("refus : mission %s, réputation %s" % [car.c.mission, car.reputation()])
	car.c.grade_jour = Partie.jour - MissionsBE.JOURS_GRADE
	# un cahier des charges facile : prime, points de promotion, puis promotion à la troisième
	for i in 3:
		car.c.mission = {"titre": "Facile", "grade": 0, "cahier": [{"k": "P", "lo": 1, "hi": 5000}], "essais": 0}
		Interface.fermer_tout()
		EcranConception.ouvrir_libre(car)
		await _images(2)
		_p().appuyer("Soumettre au chef de projet")
		await _images(2)
	if car.c.mission != null or int(car.c.grade) != 1 or int(car.c.missions) != 3 or absf(Partie.argent - 1720.0) > 0.01 or car.employeur().sem != 7600.0 or absf(car.reputation() - 68.0) > 0.01:
		err.append("promotion : grade %s, %s missions, argent %s, paie %s, réputation %s" % [car.c.grade, car.c.missions, Partie.argent, car.employeur().sem, car.reputation()])
	# le projet libre est dans la sauvegarde
	Interface.fermer_tout()
	EcranConception.ouvrir_libre(car)
	await _images(1)
	p = _p()
	p._change("bore", 91.0)
	p.appuyer("Enregistrer ce moteur")
	await _fermer_montage()
	await _images(1)
	p.fermer()
	await _images(1)
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.lire(d)
	# cumul : ingénieur ET propriétaire de garages, comme dans le web (hire ne touche pas à la propriété)
	car.c.coin = true
	var garages := car.garages_possedes()
	car.embaucher("ing")
	if garages.is_empty() or car.garages_possedes() != garages or not car.possede("garage1") or car.employeur().sem != 7600.0:
		err.append("cumul : garages %s puis %s" % [garages, car.garages_possedes()])
	var e := LibreBE.new(car.c.libre)
	if float(e.S.bore) != 91.0 or MesMoteursBE.liste(e).size() != 1 or not car.marque.G.is_empty():
		err.append("sauvegarde : alésage %s, %d moteur" % [e.S.bore, MesMoteursBE.liste(e).size()])
	car.demissionner()
	Interface.fermer_tout()
	car.lire(avant)
	await _images(2)
	return [err.is_empty(), "six étapes ouvertes, six voitures de base, refus, trois missions, promotion, projet retrouvé" if err.is_empty() else " ; ".join(err)]


## Chemin du premier nombre infini ou indéfini, ou "".
static func _aberrant(x: Variant, chemin := "") -> String:
	if x is float and not is_finite(x):
		return chemin
	if x is Dictionary:
		for k: Variant in x:
			var r := _aberrant(x[k], "%s.%s" % [chemin, k])
			if r != "":
				return r
	if x is Array:
		for i in (x as Array).size():
			var r := _aberrant(x[i], "%s[%d]" % [chemin, i])
			if r != "":
				return r
	return ""


func _test_quarante_ans() -> Array:
	var bilans: Array[String] = []
	for y: int in [1950, 1985]:
		var e := EntrepriseBE.new()
		e.fonder({"co": "Longue route", "y": y, "cash": 9e10, "debt": 0.0, "fac": 2, "rep": 45.0})
		e.graine = 91 + y
		var n := 0
		while n < 160 and not e.G.over:
			_jouer(e, n)
			e.trimestre()
			(e.G.comp.show as Array).clear()
			n += 1
			if n % 8 == 0 or e.G.over:
				var a := _aberrant(e.G)
				if a != "":
					return [false, "départ %d, après %d trimestres : %s" % [y, n, a]]
		if not e.G.over and int(e.G.y) != y + 40:
			return [false, "départ %d : %d après 160 trimestres" % [y, int(e.G.y)]]
		bilans.append("%d → %d, %d modèles%s" % [y, int(e.G.y), (e.G.models as Array).size(), ", faillite" if e.G.over else ""])
	return [true, " ; ".join(bilans)]


func _test_cycle() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_cycle_references.json"))
	var ecarts: Array[String] = []
	var rotatifs := 0
	for i in (ref.cas as Array).size():
		var c: Dictionary = ref.cas[i]
		var E := MoteurBE.new(OutilsBE.conception(c.S))
		var pts := []
		for a in range(0, 720, 17):
			var q := CycleBE.physique(E, a * PI / 180.0, c.ld, c.pr, c.egt)
			pts.append([q.ph, q.p, q.T, q.W])
		var err := _different(pts, c.pts)
		if c.textes == null:
			rotatifs += 1
		else:
			err += _different(range(4).map(func(k: int) -> String: return CycleBE.description(E, k)), c.textes, " texte")
		if err != "":
			ecarts.append("moteur %d %s" % [i, err])
	# la page du banc : piston puis rotatif, choix d'un temps, pause
	var car: Carriere = jeu.get_meta("carriere")
	Interface.fermer_tout()
	var e := LibreBE.new({})
	for config: String in ["I4", "R2"]:
		e.S.config = config
		e.calculer()
		var b := EcranBanc.ouvrir(car, e)
		b.choisir_onglet(1)
		await _images(3)
		if config == "I4":
			b.appuyer("Pause")
			b.appuyer("Combustion et détente")
		await _images(3)
		if config == "I4" and (b._cycle.temps() != 2 or b._cycle.lecture or not b._cycle_boutons[2].button_pressed or not b._cycle_texte.text.contains("seul temps moteur")):
			ecarts.append("page : temps %d, « %s »" % [b._cycle.temps(), b._cycle_texte.text])
		if config == "R2" and not b._cycle_texte.text.contains("rotor triangulaire"):
			ecarts.append("page du rotatif : « %s »" % b._cycle_texte.text)
		Interface.fermer_tout()
		await _images(2)
	return [ecarts.is_empty(), "%d moteurs dont %d rotatifs, %d écart(s) %s" % [(ref.cas as Array).size(), rotatifs, ecarts.size(), "\n   ".join(ecarts.slice(0, 6))]]


## Étapes regroupées par rang : pièces triées, consigne, outil, vis et couple.
static func _par_rang(l: Array) -> Dictionary:
	var r := {}
	for e: Dictionary in l:
		var k := "%.1f" % float(e.rang)
		var x: Dictionary = r.get_or_add(k, {"pieces": [], "consigne": e.consigne, "outil": e.outil, "vis": 0.0, "couple": e.couple})
		(x.pieces as Array).append_array(e.pieces)
		(x.pieces as Array).sort()
		x.vis += float(e.vis)
	return r


## Place le regard du joueur sur un point du hall.
static func _regarder_vers(a: AtelierMontageBE, p: Vector3) -> void:
	var d := p - a.pos
	a.lacet = atan2(-d.x, -d.z)
	a.tangage = atan2(d.y, Vector2(d.x, d.z).length())
	a.avancer(0.0)


func _test_montage() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/bureau_montage_references.json"))
	var err: Array[String] = []
	var etapes := 0
	for i in (ref.cas as Array).size():
		var c: Dictionary = ref.cas[i]
		var a := AtelierMontageBE.new(MoteurBE.new(OutilsBE.conception(c.S)), "Essai")
		var l := a.regles.etapes.map(func(e: Dictionary) -> Dictionary:
			return {"rang": e.rang, "pieces": (e.pieces as Array).map(func(p: int) -> String: return a.regles.noms[p]), "consigne": e.consigne, "outil": e.outil, "vis": e.vis, "couple": e.couple})
		etapes += l.size()
		# dans un même rang, l'ordre des pièces est libre : on compare rang par rang
		var ra := _par_rang(l)
		var rb := _par_rang(c.etapes)
		if str(c.S.config).begins_with("R"):      # deux capteurs de plus que le web, voulus (voir _test_moteur_3d)
			ra["22.0"].pieces = (ra["22.0"].pieces as Array).filter(func(x: String) -> bool: return x != "Capteur de position papillon" and x != "Débitmètre d'air")
		var x := _different(ra, rb) if ra.keys() == rb.keys() else "rangs %s / %s" % [ra.keys(), rb.keys()]
		if x != "":
			err.append("moteur %d %s" % [i, x])
		a.free()
	var car: Carriere = jeu.get_meta("carriere")
	Interface.fermer_tout()
	# l'ingénieur, du bloc nu au premier démarrage
	var e := LibreBE.new({})
	var p := EcranMontage.ouvrir(car, e, "Essai")
	await _images(2)
	p.atelier.vitesse = 4.0
	var t := 0.0
	while not p.atelier.regles.fini() and t < 400.0:
		p.atelier.avancer(0.05)
		t += 0.05
	await _images(2)
	if not p.atelier.regles.fini() or not p._titre.text.begins_with("Premier démarrage"):
		err.append("ingénieur : arrêté à l'étape %d sur %d" % [p.atelier.regles.etape, p.atelier.regles.etapes.size()])
	Interface.fermer_tout()
	await _images(2)
	# le joueur : par les mêmes gestes que lui (viser, agir), avec une pièce trop tôt et une vis dans le désordre
	p = EcranMontage.ouvrir(car, e, "Essai")
	await _images(3)
	p.appuyer("Prendre la place de l'ingénieur")
	var a := p.atelier
	var r := a.regles
	var garde := 0
	var tot := false
	var desordre := false
	while not r.fini() and garde < 200:
		garde += 1
		var n := r.etape
		var i: int = r.etapes[n].pieces[0]
		if not r.inventaire.has(n):
			if not tot and n == 1:
				tot = true
				a.pos = a.centre(r.etapes[3].pieces[0]) + Vector3(0, 0.5, 0.6)
				_regarder_vers(a, a.centre(r.etapes[3].pieces[0]))
				a.utiliser()
				a.pos = Vector3(0, 1.65, 1.5)
				_regarder_vers(a, Vector3(0, 1.08, 0))
				a.utiliser()
				if r.erreurs != 1.0 or not p._message.text.begins_with("Pas encore"):
					err.append("pièce posée trop tôt acceptée : « %s »" % p._message.text)
			var c := a.centre(i)
			a.pos = c + Vector3(-signf(c.x) * 0.9 if absf(c.x) > 1.9 else 0.0, 0.75, 0.0 if absf(c.x) > 1.9 else 1.0)
			_regarder_vers(a, c)
			a.utiliser()
			if not r.inventaire.has(n):
				err.append("« %s » non saisie (visée : %s)" % [r.nom_etape(n), a.legende()])
				break
			a.choisir(r.inventaire.find(n))
		a.pos = Vector3(0, 1.65, 1.6)
		_regarder_vers(a, a._fantome.position)
		a.utiliser()
		for k in 12:
			a.avancer(0.05)
		while r.serrage:
			var k := r.vis_posees
			if not desordre and k == 0:
				desordre = true
				var avant := r.erreurs
				_regarder_vers(a, a._vis[3].pos)
				a.utiliser()
				if r.erreurs != avant + 1.0 or r.vis_posees != 0:
					err.append("vis dans le désordre acceptée")
			_regarder_vers(a, a._vis[k].pos)
			a.utiliser()
			if r.serrage and r.vis_posees == k:
				err.append("vis %d de « %s » non serrée" % [k + 1, r.nom_etape(n)])
				break
		if r.etape == n:
			err.append("« %s » non montée : « %s »" % [r.nom_etape(n), p._message.text])
			break
	await _images(2)
	# touches : E agit, Échap rend la main sans fermer l'atelier
	var q := EcranMontage.ouvrir(car, e, "Touches")
	await _images(2)
	q.appuyer("Prendre la place de l'ingénieur")
	var c0 := q.atelier.centre(q.atelier.regles.etapes[0].pieces[0])
	q.atelier.pos = c0 + Vector3(-signf(c0.x) * 0.9, 0.75, 0)
	_regarder_vers(q.atelier, c0)
	for touche: Key in [KEY_E, KEY_R, KEY_ESCAPE]:
		var ev := InputEventKey.new()
		ev.keycode = touche
		ev.physical_keycode = touche
		ev.pressed = true
		q._input(ev)
		if touche == KEY_E and q.atelier.regles.inventaire != [0]:
			err.append("touche E : inventaire %s" % str(q.atelier.regles.inventaire))
		if touche == KEY_R and not q.atelier.regles.inventaire.is_empty():
			err.append("touche R sans effet")
	await _images(2)
	if q.atelier.premiere or _p() != q:
		err.append("Échap : première personne %s" % q.atelier.premiere)
	q.fermer()
	await _images(2)
	if err.is_empty() and (not p._consigne.text.contains("Note de l'atelier") or r.erreurs != 2.0):
		err.append("bilan : %s erreurs, « %s »" % [r.erreurs, p._consigne.text])
	Interface.fermer_tout()
	await _images(2)
	return [err.is_empty(), "%d étapes comparées ; ingénieur en %.0f s à vitesse ×4, joueur : %d étapes, 2 erreurs voulues%s" % [etapes, t, r.etapes.size(), "" if err.is_empty() else " ; " + "\n   ".join(err.slice(0, 8))]]


func _test_menu_libre() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var err: Array[String] = []
	Interface.fermer_tout()
	await _images(1)
	var vrai := Sauvegarde.fichier
	Sauvegarde.fichier = "user://test_menu_libre.json"
	var effacer := func() -> void:
		for f: String in [Sauvegarde.fichier, LibreBE.FICHIER]:
			for x: String in ["", ".bak"]:
				if FileAccess.file_exists(f + x):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(f + x))
	effacer.call()
	# une partie avec sa mission et son propre projet libre : rien de cela ne doit bouger
	var mission: Variant = car.c.mission
	var projet: Variant = car.c.get("libre")
	car.c.mission = {"titre": "Mission de la partie", "grade": 0, "cahier": [{"k": "P", "lo": 1, "hi": 5000}], "essais": 0}
	car.c.libre = {}
	LibreBE.new(car.c.libre)
	Sauvegarde.sauvegarder()
	var fichier := FileAccess.get_file_as_string(Sauvegarde.fichier)
	if not fichier.contains("Mission de la partie"):
		err.append("partie de départ non enregistrée")
	var etat := JSON.stringify(car.ecrire())
	var argent := Partie.argent
	var m := MenuPrincipal.ouvrir(jeu)
	await _images(3)
	var textes := m._boutons.get_children().filter(func(b: Node) -> bool: return b is Button).map(func(b: Button) -> String: return b.text)
	var rang := textes.find("Bureau d'études (mode libre)")
	if rang < 1 or textes[rang - 1] != "Carrière de constructeur" or textes[rang - 2] != "Nouvelle partie":
		return [false, "bouton mal placé : %s" % str(textes)]
	var bouton := m._boutons.get_children().filter(func(b: Node) -> bool: return b is Button and (b as Button).text == "Bureau d'études (mode libre)")[0] as Button
	# le menu tient en entier dans la fenêtre 1280 × 800
	var colonne := m._boutons.get_parent() as Control
	var haut := colonne.get_combined_minimum_size().y
	if haut > 800.0:
		err.append("menu haut de %.0f px" % haut)
	for tour in 2:
		bouton.pressed.emit()
		await _images(3)
		var p := _p() as EcranConception
		if p == null or p._mission() or p._titre_visible().contains("Mission"):
			return [false, "écran libre absent, ou mission de la partie reprise"]
		if tour == 0:
			p._change("bore", 93.0)
			p.appuyer("Enregistrer ce moteur")
			await _fermer_montage()
			p.appuyer("Essayer ce moteur au banc")
			await _images(3)
			_p().fermer()
			await _images(2)
		elif float(p.e.S.bore) != 93.0 or MesMoteursBE.liste(p.e).size() != 1:
			err.append("projet du menu perdu : alésage %s, %d moteur" % [p.e.S.bore, MesMoteursBE.liste(p.e).size()])
		p.fermer()
		await _images(3)
		if not is_instance_valid(m) or jeu.hud.visible or not jeu.get_tree().paused:
			err.append("retour au menu : affichage %s, pause %s" % [jeu.hud.visible, jeu.get_tree().paused])
	if FileAccess.get_file_as_string(Sauvegarde.fichier) != fichier or JSON.stringify(car.ecrire()) != etat or Partie.argent != argent:
		err.append("la partie a changé")
	(m._boutons.get_child(0) as Button).pressed.emit()      # « Continuer »
	await _images(3)
	if not jeu.hud.visible or jeu.get_tree().paused or JSON.stringify(car.ecrire()) != etat:
		err.append("Continuer : affichage %s, pause %s" % [jeu.hud.visible, jeu.get_tree().paused])
	car.c.mission = mission
	car.c.libre = projet
	effacer.call()
	Sauvegarde.fichier = vrai
	return [err.is_empty(), "bouton sous « Carrière de constructeur », menu de %.0f px sur 800, partie identique au caractère près, projet retrouvé" % haut if err.is_empty() else " ; ".join(err)]


func _test_quitter_libre() -> Array:
	var partie := "user://test_quitter_libre.json"
	var tous := [partie, partie + ".bak", partie + ".temoin", LibreBE.FICHIER, LibreBE.FICHIER + ".bak"]
	var effacer := func() -> void:
		for f: String in tous:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	effacer.call()
	var sortie := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60", "--audio-driver", "Dummy", "res://tests/quitter_libre.tscn"], sortie, true)
	var avant := FileAccess.get_file_as_bytes(partie + ".temoin")
	var apres := FileAccess.get_file_as_bytes(partie)
	var libre := Sauvegarde.lire_fichier(LibreBE.FICHIER)
	var bore: float = libre.S.bore if libre.get("S") is Dictionary else 0.0
	var texte := str(sortie[0])
	effacer.call()
	return [code == 0 and avant.size() > 100 and avant == apres and bore == 94.0 and not texte.contains("SCRIPT ERROR"), "code %d, partie de %d octets %s, projet libre %s" % [code, avant.size(), "identique" if avant == apres else "MODIFIÉE", "gardé" if bore == 94.0 else "PERDU : " + texte.right(600)]]


func _test_vues_cotees() -> Array:
	var err := []
	var v := Vue3dBE.new()
	v.custom_minimum_size = Vector2(460, 240)
	add_child(v)
	v.size = Vector2(460, 240)
	for x: Array in [["berline", "classique", "acet"], ["berline", "ponton", "rond"], ["supercar", "moderne", "led"], ["coupe", "ailerons", "halo"]]:
		var s := OutilsBE.conception({"body": x[0], "style": x[1], "lights": x[2], "wing": "wing"})
		v.montrer(s)
		await _images(2)
		var b := OutilsBE.t("BODY", s.body)
		# mêmes triangles, avec ou sans les éléments à part
		var entier := Voiture3dBE.creer(s)
		var a := _triangles(entier)
		var r := _triangles(v._modele)
		entier.free()
		if a != r or a == 0:
			err.append("%s : %d triangles, %d par éléments" % [x[1], a, r])
		if v.elements().has("ailes") != (x[1] == "classique") or not v.elements().has("phares"):
			err.append("%s : éléments %s" % [x[1], v.elements().keys()])
		for vue: String in ["profil", "face", "arriere", "dessus"]:
			v.choisir_vue(vue)
			await _images(2)
			var textes := " ".join(v.cotes().map(func(q: Array) -> String: return q[0]))
			var attendu: String = ("Longueur " + OutilsBE.nombre(float(b.L), 0)) if vue in ["profil", "dessus"] else ("Largeur " + OutilsBE.nombre(float(b.W), 0))
			if not textes.contains(attendu):
				err.append("%s %s : « %s » sans « %s »" % [x[1], vue, textes, attendu])
			for q: Array in v.cotes():        # la voiture et ses cotes tiennent dans le cadre, la première extrémité à gauche ou en bas
				var p0 := v._camera.unproject_position(q[1])
				var p1 := v._camera.unproject_position(q[2])
				var cadre := Rect2(Vector2(38, 4), v.size - Vector2(76, 8))
				if not cadre.has_point(p0) or not cadre.has_point(p1) or p0.x > p1.x + 0.5 or p0.y < p1.y - 0.5:
					err.append("%s %s : « %s » de %s à %s" % [x[1], vue, q[0], p0, p1])
		v.choisir_vue("3d")
	for k: String in v.elements():
		if not v.reperer(k):
			err.append("%s non repéré" % k)
		for m: String in v.elements():
			if ((v.elements()[m] as MeshInstance3D).material_override != null) != (m == k):
				err.append("%s repéré : %s" % [k, m])
	v.reperer("phares")
	v.montrer(OutilsBE.conception({"body": "berline", "style": "bio"}))
	if (v.elements().phares as MeshInstance3D).material_override == null:
		err.append("repère perdu en changeant de style")
	if v.reperer("ailes") or v.reperer(""):
		err.append("élément absent annoncé présent")
	v.queue_free()
	await _images(1)
	return [err.is_empty(), "4 voitures, 5 angles, 11 éléments ; erreurs : %s" % ("aucune" if err.is_empty() else " | ".join(err))]


static func _triangles(n: Node) -> int:
	var t := 0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		t += m.mesh.get_faces().size() / 3
	return t


func _test_coupe_moteur() -> Array:
	var err := []
	var v := CoupeMoteurBE.new()
	v.size = Vector2(420, 300)
	add_child(v)
	var vus := 0
	var cfg: Dictionary = OutilsBE.table("CFG")
	for k: String in cfg:
		var s := OutilsBE.conception({"config": k, "aspiration": "turbo"})
		var E := MoteurBE.new(s)
		if E.rot:
			continue
		vus += 1
		v.montrer(E)
		v.angle = 1.0
		await _images(1)
		var feux := v.rangee()
		var attendu := int(E.c.n) if E.c.lay == "I" else (int(E.c.n) >> 2 if E.c.get("w") else int(E.c.n) >> 1)
		if feux.size() != attendu:
			err.append("%s : rangée de %d" % [k, feux.size()])
		# à son allumage, le piston est au point mort haut, calotte à 3 mm du plan de joint
		for f: float in feux:
			v.angle = deg_to_rad(f)
			if absf(v.hauteur(v.angle - deg_to_rad(f)) + v._pc + 3.0 - v._joint) > 0.01 or minf(v.depuis_feu(f), 720.0 - v.depuis_feu(f)) > 0.01:
				err.append("%s : allumage à %.0f°" % [k, f])
	v.queue_free()
	var car: Carriere = jeu.get_meta("carriere")
	var avant := car.marque
	var e := EntrepriseBE.new()
	car.marque = e
	e.fonder({"co": "Essais", "y": 1990, "cash": 9e7, "debt": 0.0, "fac": 2, "rep": 40.0})
	e.concevoir()
	e.calculer()
	var b := EcranBanc.ouvrir(car)
	await _images(2)
	b._vue._bouton_coupe.button_pressed = true
	if not b.banc.marche:
		b._demarrer()
	var a0 := b._vue.coupe.angle
	await _images(8)
	if not b._vue.coupe.visible or b._vue.vue.visible or is_equal_approx(a0, b._vue.coupe.angle):
		err.append("banc : coupe %s, angle %.2f → %.2f" % [b._vue.coupe.visible, a0, b._vue.coupe.angle])
	b._vue._bouton_coupe.button_pressed = false
	if b._vue.coupe.visible or not b._vue.vue.visible or not b._vue._liste.visible:
		err.append("retour à la 3D")
	Interface.fermer_tout()
	car.marque = avant
	await _images(2)
	return [err.is_empty() and vus > 8, "%d architectures ; erreurs : %s" % [vus, "aucune" if err.is_empty() else " | ".join(err)]]


static func _textes(n: Node) -> String:
	return " | ".join(n.find_children("*", "Label", true, false).map(func(t: Label) -> String: return t.text))


func _test_mesures_engagements() -> Array:
	var err := []
	var car: Carriere = jeu.get_meta("carriere")
	var avant := car.marque
	var e := EntrepriseBE.new()
	car.marque = e
	e.fonder({"co": "Essais", "y": 1990, "cash": 9e7, "debt": 0.0, "fac": 2, "rep": 40.0})
	# étape Essais : reprises, poids par cheval, CO₂ et autonomie, avec la formule du web (js/17, js/04)
	for puissant: bool in [true, false]:
		e.concevoir()
		if not puissant:
			e.S.bore = 40.0
			e.S.stroke = 40.0
			e.S.body = "suv"
		e.calculer()
		e.G.wiz.max = 5
		var ec := EcranConception.ouvrir(car, e)
		ec.choisir_onglet(5)
		await _images(2)
		var C := e.vehicule
		var lu := _textes(ec._onglets.get_tab_control(5))
		var reprise := "80 à 120 km/h | %s" % ((ec.n(float(C.temps.t120) - float(C.temps.t80), 1) + " s") if C.temps.has("t80") and C.temps.has("t120") else "—")
		if puissant != C.temps.has("t120"):
			err.append("voiture d'essai : t120 %s" % C.temps.get("t120"))
		for x: String in [reprise, "%s kg/ch" % ec.n(C.mass / e.moteur.peakP, 1), "%s g/km · %s km" % [ec.n(float(C.conso.mix) * float(e.moteur.fu.co2)), ec.n(float(OutilsBE.t("BODY", e.S.body).tank) / float(C.conso.mix) * 100.0, -1)]]:
			if not lu.contains(x):
				err.append("essais : « %s » absent" % x)
		Interface.fermer_tout()
		await _images(1)
	# compétition : rien au départ, puis l'engagement avec voiture, pilote, préparation et prix, enfin plus rien
	e.concevoir()
	e.calculer()
	var em := EcranMarque.ouvrir(car, 6, e)
	await _images(2)
	var sans := _textes(em._onglets.get_tab_control(6))
	if not sans.contains("Engagement : le droit d'inscription à la course."):
		err.append("compétition : mots non expliqués")
	em._onglets.current_tab = 3
	await _images(1)
	var usine := _textes(em._onglets.get_tab_control(3))
	if not usine.contains("Charges fixes : ce que l'usine coûte même sans rien produire") or not usine.contains("Plafond : la dette"):
		err.append("usine : mots non expliqués")
	em._onglets.current_tab = 6
	await _images(1)
	if sans.contains("Mes engagements") or not sans.contains("Pilotes disponibles"):
		err.append("sans engagement : « %s »" % sans.left(200))
	for p: Dictionary in CompetitionBE.pilotes(int(e.G.y)):
		if not sans.contains(str(p.n)) or not sans.contains("talent %s / 100" % em.n(float(p.t) * 100.0)):
			err.append("pilote %s absent" % p.n)
	var evs := CompetitionBE.calendrier(int(e.G.y)).filter(func(v: Dictionary) -> bool: return int(v.q) > int(e.G.q))
	var ev: Dictionary = evs[0]
	var pil: Dictionary = CompetitionBE.pilotes(int(ev.y))[2]
	var autos := CompetitionBE.voitures(e)
	var r := CompetitionBE.engager(e, ev.key, autos[0].id, pil.n, 1)
	em.actualiser()
	await _images(2)
	var avec := _textes(em._onglets.get_tab_control(6))
	var en: Dictionary = CompetitionBE.etat(e).ent.get(ev.key, {})
	var ligne := "" if en.is_empty() else "%s · pilote %s · préparation %s · payé %s" % [en.name, pil.n, str(OutilsBE.table("COMP_PREPS")[1][0]).to_lower(), e.argent(en.paid)]
	if en.is_empty() or not avec.contains("Mes engagements") or not avec.contains(ligne):
		err.append("engagement (%s) : « %s » absent" % [r, ligne])
	CompetitionBE.retirer(e, ev.key)
	em.actualiser()
	await _images(2)
	if _textes(em._onglets.get_tab_control(6)).contains("Mes engagements"):
		err.append("engagement retiré encore affiché")
	Interface.fermer_tout()
	car.marque = avant
	await _images(2)
	return [err.is_empty(), "deux voitures mesurées, « %s » ; erreurs : %s" % [ligne, "aucune" if err.is_empty() else " | ".join(err)]]


## À la plus grande taille d'interface, aucun panneau du bureau ne dépasse de l'écran, et au montage les cases se voient sans défiler.
func _test_grande_interface() -> Array:
	var car := jeu.get_meta("carriere") as Carriere
	var f := get_window()
	var avant := [f.size, f.content_scale_factor]
	f.size = Vector2i(1280, 720)
	f.content_scale_factor = Reglages.ECHELLES[-1]
	var err: Array[String] = []
	var vus := 0
	ConstructeurBE.fichier = "user://test_bureau_grande.json"
	var e := ConstructeurBE.fonder_a_part({"y": 1965, "diff": "nor", "co": "Essai"})
	e.G.spd = 0.0
	e.concevoir()
	e.G.wiz.max = 6
	for i in 7:
		for chiffres: bool in [false, true]:
			var c := EcranConception.ouvrir(car, e)
			c.choisir_onglet(i)
			c._chiffres.button_pressed = chiffres
			c._etat()
			await _dedans(c, "étape %d%s" % [i, ", chiffres" if chiffres else ""], err)
			for g: GrapheBE in [c._courbes, c._etagement]:
				if g.is_visible_in_tree() and g._zone().size.y < 45.0:
					err.append("étape %d : courbe trop basse (%d px)" % [i, g._zone().size.y])
			c.fermer()
			vus += 1
	var b := EcranBanc.ouvrir(car, e)
	b.banc.point("pw")
	for i in b.nombre_onglets():
		b.choisir_onglet(i)
		await _dedans(b, "banc, page %d" % i, err)
		vus += 1
	b.fermer()
	var m := EcranMontage.ouvrir(car, e, "Essai")
	m._prendre.pressed.emit()
	var longs: Array[String] = []
	while not m.atelier.regles.fini() and vus < 200:
		m._afficher("Pièce en main : visez la zone jaune du moteur.")
		await _dedans(m, "montage, étape %d" % m.atelier.regles.etape, err)
		var bas := m._ligne_cases.get_global_rect().end.y
		var visible_ := (m._corps.get_parent() as Control).get_global_rect().end.y
		if bas > visible_ + 1.0:
			err.append("montage, étape %d : cases %d px trop bas" % [m.atelier.regles.etape, bas - visible_])
		for k in m.atelier.regles.etapes.size():      # le nom le plus long de l'étape, posé dans une case
			var n := m._cases[0].get_theme_font("font").get_multiline_string_size("6 · " + m.atelier.regles.nom_etape(k, " + "), HORIZONTAL_ALIGNMENT_CENTER, m._cases[0].size.x - 10.0, 13).y
			if n > 40.0 and not longs.has(m.atelier.regles.nom_etape(k, " + ")):
				longs.append(m.atelier.regles.nom_etape(k, " + "))
		m.atelier.regles.etape += 1
		vus += 1
	m.fermer()
	f.content_scale_factor = 1.0      # à la taille normale, rien ne défile non plus, et la case choisie se voit
	m = EcranMontage.ouvrir(car, e, "Essai")
	m._prendre.pressed.emit()
	m.atelier.regles.etape = 3
	m._afficher("Pièce en main : visez la zone jaune du moteur.")
	await _dedans(m, "montage, taille normale", err)
	var trop := m._corps.get_combined_minimum_size().y - (m._corps.get_parent() as Control).size.y
	if trop > 0.5:
		err.append("montage, taille normale : %d px de trop" % trop)
	if (m._cases[0].get_theme_stylebox("pressed") as StyleBoxFlat).bg_color == (m._cases[0].get_theme_stylebox("normal") as StyleBoxFlat).bg_color:
		err.append("montage : la case choisie a la couleur des autres")
	if not longs.is_empty():
		err.append("noms sur plus de deux lignes : %s" % ", ".join(longs))
	m.fermer()
	f.size = avant[0]
	f.content_scale_factor = avant[1]
	return [err.is_empty(), "%d vues ; hors de l'écran : %s" % [vus, "aucune" if err.is_empty() else ", ".join(err.slice(0, 40))]]


func _dedans(p: Panneau, nom: String, err: Array[String]) -> void:
	for k in 3:
		await get_tree().process_frame
	var z := p._fenetre.get_global_rect()
	if not Rect2(Vector2.ZERO, p.size).grow(1.0).encloses(z):
		err.append("%s : %d × %d dans %d × %d" % [nom, z.size.x, z.size.y, p.size.x, p.size.y])


## Un joueur qui validait les sept étapes trouvait « Lancer le développement » grisé : filtre à particules manquant, demande de 0 voiture.
func _test_homologation() -> Array:
	var mal: Array[String] = []
	var dit: Array[String] = []
	for y in [1992, 2004, 2011, 2018, 2026, 2030]:
		var e := EntrepriseBE.new()
		e.fonder({"co": "Essai", "y": y, "cash": 2e8, "fac": 2, "rep": 50.0})
		e.concevoir()
		var ban := EntrepriseBE.interdiction(e.mesurer(e.moteur, e.vehicule), float(y), true)
		dit.append("%d %s" % [y, "se vend" if ban.is_empty() else ban.need])
		if not ban.is_empty():
			mal.append("%d : %s" % [y, ban.need])
	# chaque année, avec tout ce qui est déjà inventé : la voiture proposée passe ses sept étapes sans rien y changer
	for y in range(1900, 2031):
		var v := EntrepriseBE.new()
		v.fonder({"co": "Essai", "y": y, "cash": 2e8, "fac": 2, "rep": 50.0})
		for t: Array in OutilsBE.table("TECHS"):
			if float(t[3]) <= y and not v.a_tech(t[0]):
				v.G.techs.append(t[0])
		v.proposer()
		for et: Array in OutilsBE.table("STEPS"):
			for b: Dictionary in ConceptionBE.problemes(v, et[0]).bloque:
				mal.append("%d, étape %s bloquée : %s" % [y, et[1], b.d])
	var e := EntrepriseBE.new()
	e.fonder({"co": "Essai", "y": 2026, "cash": 2e8, "fac": 2, "rep": 50.0})
	e.concevoir()
	e.S.cat = "tri"
	e.S.esp = false
	e.calculer()
	var texte := func(etape: String) -> String:
		var p := ConceptionBE.problemes(e, etape)
		return str((p.bloque as Array) + (p.attention as Array))
	var norme := EntrepriseBE.interdiction(e.mesurer(e.moteur, e.vehicule), 2026.0, true)
	var etape := "moteur" if "particules" in str(norme.need) else "habitacle"
	if not "Vente interdite" in texte.call(etape) or "Vente interdite" in texte.call("carrosserie") or (ConceptionBE.problemes(e, "vente").bloque as Array).is_empty():
		mal.append("norme « %s » mal signalée" % norme.need)
	return [mal.is_empty(), "%s ; %s" % [", ".join(dit), "rien à redire" if mal.is_empty() else " ; ".join(mal)]]


## Mots que l'on voit sur la page ouverte, défilement compris.
func _mots_vus(p: EcranBE) -> int:
	var t := 0
	for x: Node in p._onglets.get_current_tab_control().find_children("*", "Control", true, false):
		if (x is Label or x is Button) and (x as Control).is_visible_in_tree():
			t += str(x.get("text")).replace("\n", " ").split(" ", false).size()
	return t


## À l'écran ce qui sert à choisir, le reste derrière « Détails » : des pages courtes, rien de perdu, et la sélection ne se perd pas.
func _test_pages_courtes() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var err: Array[String] = []
	var mesures: Array[String] = []
	for y: int in [1900, 1950, 2026]:
		var e := EntrepriseBE.new()
		e.fonder({"co": "Essai", "y": y, "cash": 2e9, "fac": 3, "rep": 50.0})
		car.marque = e
		e.proposer()
		e.lancer_modele("Modèle 1", ConceptionBE.prix_conseille(e))
		for i in 6:
			e.trimestre()
			if not MarketingBE.decision(e).is_empty():
				MarketingBE.decider(e, 0)
		e.G.pendingNews = []
		CompetitionBE.etat(e).show = []
		e.proposer()
		for x: Array in [["Moteur", 600], ["Recherche", 400], ["Marché", 300], ["Marketing", 300]]:
			var p: EcranBE = EcranConception.ouvrir(car, e) if x[0] == "Moteur" else EcranMarque.ouvrir(car)
			await _images(2)
			if x[0] != "Moteur":
				p.choisir_onglet({"Recherche": 2, "Marché": 4, "Marketing": 5}[x[0]])
			await _images(3)
			var page := p._onglets.get_current_tab_control()
			var court := _mots_vus(p)
			var plus := page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("details") and b.is_visible_in_tree())
			for b: Button in plus:
				b.button_pressed = true
			await _images(2)
			var long := _mots_vus(p)
			mesures.append("%s %d : %d, puis %d" % [x[0], y, court, long])
			if court > int(x[1]):
				err.append("%s en %d : %d mots" % [x[0], y, court])
			if x[0] != "Recherche" and (plus.is_empty() or long < court * 3 / 2):
				err.append("%s en %d : détails vides (%d → %d)" % [x[0], y, court, long])
			# la page se refait (un choix, un trimestre) : détails toujours ouverts, même bouton choisi
			if not plus.is_empty():
				var rang := plus.size() - 1
				(plus[rang] as Button).grab_focus()
				p.rafraichir()
				if p is EcranConception:
					(p as EcranConception)._tout()
				await _images(2)
				plus = page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("details") and b.is_visible_in_tree())
				if _mots_vus(p) != long or plus.size() <= rang or get_viewport().gui_get_focus_owner() != plus[rang]:
					err.append("%s en %d : page refaite, détails ou sélection perdus (%d mots, %s)" % [x[0], y, _mots_vus(p), get_viewport().gui_get_focus_owner()])
			Interface.fermer_tout()
			await _images(1)
	return [err.is_empty(), "%s ; %s" % [", ".join(mesures), "rien à signaler" if err.is_empty() else " | ".join(err)]]


## De l'usine achetée à la marque dirigée : l'objectif dit toujours où aller, et « À faire maintenant » ne demande que ce qui est possible.
func _test_objectif_marque() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var r := {}
	jeu.descendre()
	car.c.stats.merge({"jobs": 300, "vid": 5, "paid": 50}, true)
	car.c.dipl = {"cap": 1, "bts": 1, "ing": 1}
	car.embaucher("ing")
	car.c.grade = 1
	jeu.atelier.reputation = 60.0
	jeu.atelier.xp.moteur = 5000.0
	Partie.minute = 600.0
	Partie.argent = 431000.0
	r.achetee = car.immo.acheter("usine1", "cash") == ""
	var g := car.objectif_courant()
	r.fonder_ici = g.titre == "Fonder votre marque" and g.zone == "usine1" and "bureau d'études" in g.aide
	r.fondee = car.fonder_marque("Essai", "usine1")
	r.fondateur = car.objectif_courant().titre == "Concevoir votre première voiture"
	car.embaucher("meca")
	var buts := car.objectifs().filter(func(x: Dictionary) -> bool: return x.id == "marque")
	r.salarie = buts.size() == 1 and buts[0].titre == "Concevoir votre première voiture" and buts[0].zone == "usine1"
	# usine pleine : agrandir, puis attendre les travaux, puis plus rien à agrandir
	var e := car.marque
	e.concevoir()
	e.lancer_modele("Modèle 1", ConceptionBE.prix_conseille(e))
	e.G.wiz = null
	var m: Dictionary = e.G.models[0]
	m.st = "prod"
	m.last = {"u": 10.0, "dem": 99.0, "lim": true, "uc": 1.0, "war": 0.0}
	var q := EcranMarque.ouvrir(car)
	await _images(2)
	var dit := func() -> String:
		for x: Dictionary in q.a_faire():
			if "usine" in str(x.t):
				return "%s|%s" % [x.t, x.d]
		return ""
	r.agrandir = "agrandissez l'usine" in dit.call()
	e.G.build = {"l": 4, "left": 2}
	r.travaux = "prête dans 2 trimestres" in dit.call() and not "agrandissez" in dit.call()
	e.G.build = null
	e.G.fac = (OutilsBE.table("FAC") as Array).size() - 1
	r.maximum = "déjà la plus grande" in dit.call() and not "agrandissez" in dit.call()
	Interface.fermer_tout()
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _test_terrain_reserve() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var r := {}
	var z := Monde.zone("terrain")
	var vieille := jeu.ville.get_node("EnseigneTerrain") as Node3D
	var conteneur := jeu.ville.get_node("ChantierTerrain") as Node3D
	var plein := func(u: float, v: float) -> bool:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = Monde.loc(z, u, v) + Vector3(0, 1.0, 0)
		q.collision_mask = Outils3D.COUCHE_MURS
		return not jeu.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()
	# ancienne partie, ou simple mécanicien : rien
	Partie.argent = 20000.0
	r.pas_encore = not TerrainReserve.possible(car) and not TerrainReserve.reserver(car, "Vallon") and car.immo.chantier == null and Partie.argent == 20000.0
	car.embaucher("ing")
	Partie.argent = 4999.0
	r.trop_pauvre = not TerrainReserve.reserver(car, "Vallon") and Partie.argent == 4999.0
	Partie.argent = 20000.0
	r.sans_nom = not TerrainReserve.reserver(car, "  ")
	# par la vraie fenêtre
	var p := PanneauxImmo.terrain(car)
	(p.find_children("*", "LineEdit", true, false)[0] as LineEdit).text = "Automobiles Vallon"
	r.bouton = p.appuyer("Réserver le terrain")
	await _images(4)
	r.reserve = Partie.argent == 15000.0 and not TerrainReserve.reserver(car, "Autre") and Partie.argent == 15000.0
	r.dit = "Réuni : 20\u202f000,00 €" in MotsBE.lu(_p()) and "dont 5\u202f000,00 €" in MotsBE.lu(_p())
	Interface.fermer_tout()
	r.panneau = z.court == "Terrain réservé" and "Automobiles Vallon" in z.nom and not vieille.visible and conteneur.visible and car.immo.chantier.etape == 1
	# l'argent rentre : fondations, puis charpente ; il ressort : le chantier reste
	var laissee := jeu.ajouter_voiture(Color.WHITE, Monde.loc(z, -6.0, 24.0), 0.0)
	Partie.gagner(3999.0)
	await _images(3)
	r.pas_a_49 = car.immo.chantier.etape == 1
	Partie.gagner(1.0)
	await _images(3)
	r.a_50 = car.immo.chantier.etape == 2 and not conteneur.visible and plein.call(0.0, ChantierMarque.CLOTURE) and not plein.call(0.0, 4.0) and not plein.call(0.0, 10.0)
	var sortie := laissee.global_position - Monde.loc(z, 0.0, ChantierMarque.CLOTURE)
	r.voiture_sortie = Vector2(sortie.x, sortie.z).dot(z.n) > 1.0      # devant la clôture, ou dans la rue
	Partie.gagner(12000.0)
	await _images(3)
	r.a_75 = car.immo.chantier.etape == 3
	Partie.depenser(30000.0)
	await _images(3)
	r.acquis = car.immo.chantier.etape == 3 and Partie.argent == 1000.0
	# relue
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	TerrainReserve.annuler(car)
	await _images(3)
	r.rendu = Partie.argent == 6000.0 and not TerrainReserve.annuler(car) and Partie.argent == 6000.0 and vieille.visible and conteneur.visible and z.court == "Terrain à vendre" \
		and not is_instance_valid(car.immo.chantier) and not plein.call(0.0, ChantierMarque.CLOTURE)
	car.lire(d)
	await _images(3)
	r.relue = car.immo.chantier != null and car.immo.chantier.etape == 3 and TerrainReserve.acompte(car) == 5000.0
	var vieux := d.duplicate(true)
	vieux.erase("terrain")
	car.lire(vieux)
	await _images(3)
	r.ancienne_partie = not TerrainReserve.reserve(car) and vieille.visible and not is_instance_valid(car.immo.chantier)
	car.lire(d)
	# 43 000 € en poche et 5 000 € versés : c'est assez, et la marque reçoit tout
	jeu.atelier.reputation = 85.0
	car.c.grade = 1
	Partie.argent = 42999.0
	r.il_manque_un_euro = not car.peut_fonder(48000.0)
	Partie.argent = 43000.0
	r.compte = car.peut_fonder(48000.0)
	var attendu := 48000.0 + car.investisseurs()
	r.fondee = car.fonder_marque("") and absf(float(car.marque.G.cash) - attendu) < 1.0 and Partie.argent == 0.0 and float(car.c.foundedIn.apport) == 48000.0 and car.marque.G.co == "Automobiles Vallon"
	await _images(3)
	r.usine = car.immo.usine != null and not is_instance_valid(car.immo.chantier) and not TerrainReserve.annuler(car) and Partie.argent == 0.0
	car.clore_marque()
	await _images(3)
	r.apres_faillite = z.court == "Terrain à vendre" and vieille.visible
	# fondée dans une usine achetée : l'acompte rejoint l'apport aussi
	car.embaucher("ing")
	car.c.grade = 1
	car.immo.s.owned["usine1"] = {"mode": "cash", "day": 1}
	Partie.argent = 20000.0
	TerrainReserve.reserver(car, "Vallon Deux")
	attendu = 20000.0 + car.investisseurs()
	r.en_usine = car.fonder_marque("Vallon Deux", "usine1") and absf(float(car.marque.G.cash) - attendu) < 1.0
	await _images(3)
	r.terrain_libre = z.court == "Terrain à vendre" and not is_instance_valid(car.immo.chantier)
	car.clore_marque()
	jeu.retirer_voiture(laissee)
	var faux := r.keys().filter(func(k: String) -> bool: return not r[k])
	return [faux.is_empty(), "%d vérifications ; faux : %s" % [r.size(), faux]]


func _test_enseigne_siege() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var z := Monde.zone("terrain")
	var vieille := jeu.ville.get_node("EnseigneTerrain") as Node3D
	var chantier := jeu.ville.get_node("ChantierTerrain") as Node3D
	var plein := func(u: float, v: float) -> bool:          # un mur à cet endroit, à 1 m du sol
		var q := PhysicsPointQueryParameters3D.new()
		q.position = Monde.loc(z, u, v) + Vector3(0, 1.0, 0)
		q.collision_mask = Outils3D.COUCHE_MURS
		return not jeu.get_world_3d().direct_space_state.intersect_point(q, 1).is_empty()
	var physique := func() -> void:
		for i in 3:
			await jeu.get_tree().physics_frame
	await physique.call()
	var lampes := func() -> int:
		return jeu.ville.mobilier.lampadaires.filter(func(p: Vector3) -> bool: return Monde.emprise(z).has_point(Vector2(p.x, p.z))).size()
	var avant: bool = "à vendre" in z.court and vieille.visible and chantier.visible and plein.call(8.0, 10.0) and not plein.call(-6.0, 24.0)
	# une voiture laissée là où l'usine va s'élever
	var laissee := jeu.ajouter_voiture(Color.WHITE, Monde.loc(z, -6.0, 24.0), 0.0)
	Partie.argent = 90000.0
	jeu.atelier.reputation = 85.0
	car.c.emp = "ing"
	car.c.grade = 1
	if not car.fonder_marque("Automobiles Vallon"):
		return [false, "fondation refusée"]
	await physique.call()
	var usine := car.immo.usine
	var noms := usine.find_children("*", "Label3D", true, false).map(func(l: Label3D) -> String: return l.text)
	var siege: bool = z.nom == "Siège d'Automobiles Vallon" and z.court == "Automobiles Vallon" and not vieille.visible and not chantier.visible \
		and noms.count("AUTOMOBILES VALLON") == 2 and lampes.call() == SiegeMarque.LAMPES.size()
	var murs: bool = plein.call(-6.0, 24.0) and plein.call(11.0, 20.0) and not plein.call(0.0, 3.0) and not plein.call(0.0, 12.0) and not plein.call(9.2, 5.0)
	var dans: bool = [SiegeMarque.HALL, SiegeMarque.BUREAUX].all(func(b: Rect2) -> bool: return Rect2(-18, 0, 36, 44).encloses(b)) \
		and usine.get_node("Collisions").get_children().all(func(m: Node3D) -> bool: return Monde.emprise(z).has_point(Vector2(m.global_position.x, m.global_position.z)))
	var sortie: bool = not Monde.emprise(z).has_point(Vector2(laissee.global_position.x, laissee.global_position.z))
	var but := str(car._but_marque()[0].manque[0])
	car.immo.maj_monde()
	var stable := car.immo.usine == usine
	# la cour s'anime à l'approche : voitures du personnel, puis la première voiture de la marque dès qu'elle est en vente
	var garees := GareesRegions.de(Regions.instance)
	var siennes := func() -> int:          # les régions ajoutent les leurs pendant ce temps
		return garees.voitures.filter(func(c: Dictionary) -> bool: return not is_instance_valid(c.racine) or Monde.emprise(z).has_point(Vector2(c.x, c.z))).size()
	jeu.camera.changer_mode("libre")
	jeu.camera.look_at_from_position(Monde.loc(z, 0.0, -14.0) + Vector3(0, 3, 0), Monde.loc(z, 0.0, 10.0))
	for i in 3000:                         # les régions se bâtissent par tranches en même temps
		if siennes.call() >= 3:
			break
		await _images(1)
	var cour: bool = siennes.call() == 3 and usine.premiere == null and plein.call(SiegeMarque.GAREES[0].x, SiegeMarque.GAREES[0].y)
	(car.marque.G.models as Array).append({"id": 1, "st": "prod", "name": "Essai", "price": 9000.0, "snap": car.marque.S.duplicate(true)})
	for i in 300:
		if usine.premiere:
			break
		await _images(1)
	await physique.call()
	cour = cour and usine.premiere != null and plein.call(SiegeMarque.PREMIERE.x, SiegeMarque.PREMIERE.y)
	car.marque.G.models = []
	jeu.camera.changer_mode("poursuite")
	# partie rechargée : l'usine revient avec elle
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.clore_marque()
	await physique.call()
	var rendu: bool = "à vendre" in z.court and vieille.visible and chantier.visible and car.immo.usine == null and not is_instance_valid(usine) \
		and plein.call(8.0, 10.0) and not plein.call(-6.0, 24.0) and lampes.call() == 0
	cour = cour and siennes.call() == 0
	car.lire(d)
	await physique.call()
	var revenue: bool = car.immo.usine != null and car.immo.usine.marque == "Automobiles Vallon" and plein.call(-6.0, 24.0)
	# siège dans une usine achetée : le nom sur sa façade, le terrain reste à vendre
	car.c.foundedIn.id = "usine1"
	car.immo.maj_monde()
	var facade: bool = not Monde.zone("usine1").immo and car.immo.usine == null and vieille.visible and car.immo.enseigne != null and car.immo.enseigne.global_position.distance_to(Vector3(Monde.zone("usine1").entree.x, 6.75, Monde.zone("usine1").entree.y)) < 0.5
	car.clore_marque()
	jeu.retirer_voiture(laissee)
	await _images(2)
	facade = facade and car.immo.enseigne == null
	var ok: bool = dans and cour and facade and avant and siege and murs and sortie and stable and rendu and revenue and "siège d'Automobiles Vallon" in but
	return [ok, "avant %s, siège %s %s, dans le terrain %s, murs %s, voiture sortie %s, stable %s, après la faillite %s, rechargée %s, cour %s, façade %s ; objectif : %s" % [avant, siege, noms, dans, murs, sortie, stable, rendu, revenue, cour, facade, but]]


## Un 4 cylindres rendu pour « Moteur de berline 6 cylindres » : 10/20, payé, sans un mot sur ce qui manquait avant tout.
func _test_compte_rendu() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	jeu.atelier.reputation = 80.0
	car.c.emp = "ing"
	car.c.grade = 0
	var textes := func(r: Dictionary) -> String:
		var p := MissionsBE.reponse(car, r)
		await _images(1)
		var l := p.find_children("*", "RichTextLabel", true, false).map(func(x: RichTextLabel) -> String: return x.get_parsed_text())
		Interface.fermer_tout()
		return "\n".join(l)
	var e := EntrepriseBE.new()
	e.nouvelle({"y": 2000, "diff": "nor", "co": "Essai"})
	e.S.config = "I4"
	e.calculer()
	var cahier: Array = MissionsBE.LISTE[1][2]
	car.c.mission = {"titre": MissionsBE.LISTE[1][1], "grade": 0, "cahier": cahier.duplicate(true), "essais": 0}
	var r := MissionsBE.evaluer(car.c.mission, e)
	r.merge({"note": 10.0, "valide": true, "prime": 0.0, "promotion": false, "voulue": MissionsBE.note_voulue(car), "compte": false, "loge": true}, true)
	var manque: String = await textes.call(r)
	r.lignes[0].ok = true
	r.merge({"note": 16.0, "compte": true}, true)
	var bon: String = await textes.call(r)
	car.c.mission = null
	return ["demande principale n'est pas respectée : 6 cylindres" in manque and "coûte 5" in manque and "ne compte pas pour la promotion" in manque and not "principale" in bon and not "ne compte pas" in bon,
		manque.replace("\n", " / ")]


func _test_fin_de_journee() -> Array:
	var r := {}
	var resultats := []
	for vite: bool in [false, true]:
		await _nouveau_jeu()
		var car: Carriere = jeu.get_meta("carriere")
		seed(5)
		jeu.atelier._rng.seed = 5
		car.employes.rng.seed = 5
		car.patron.rng.seed = 5
		car.c.coin = true
		Partie.jour = 12
		Partie.minute = 540.0
		jeu.atelier.reputation = 60.0
		var s := car.societe("garage1")
		Societe.op(s, 8000.0, "Apport", "cap")
		for i in 2:
			car.employes.G("garage1").cv.append(ReglesEmployes.cv(car.employes.rnd, "garage1", "mecanicien", 0.6, "cvt%d" % i, Partie.jour))
			car.employes.embaucher("garage1", "cvt%d" % i, 2100.0)
		car.patron.suivre_courantes("garage1", 1, 3)
		car.embaucher("ing")
		var z := Monde.zone("bureau")
		jeu.descendre()
		jeu.pieton.placer(Vector3(z.porte.x, 0, z.porte.y), 0.0)
		for i in 1200:
			if PrechauffageVoitures.pret(jeu):
				break
			await get_tree().process_frame
		# au départ, les deux ponts sont pris par des voitures finies qui s'en vont : des ponts vides cacheraient une sortie suspendue
		var sortantes := []
		for i in 2:
			var o := jeu.atelier.client_equipe("garage1", {"travaux": ["batterie"], "nom": "Batterie", "mdl": "p208"}, {"niveaux": func(_c: String) -> int: return 6, "niv_max": 5})
			jeu.atelier.rendre_equipe(o, "")
			sortantes.append(o.id)
		var restent := func() -> bool: return jeu.atelier.ordres.any(func(o: Dictionary) -> bool: return o.id in sortantes)
		r["ponts_pris_%s" % vite] = sortantes.size() == 2 and jeu.atelier.ponts_libres("garage1").is_empty() and restent.call()
		var rendues := [0]
		var compter := func(nom: String, _d: Dictionary) -> void:
			if nom == "atelier:voiture_equipe":
				rendues[0] += 1
		Partie.evenement.connect(compter)
		var compte := float(s.compte)
		if vite:
			var dit := func() -> bool: return FinDeJournee.proposee(car)
			r.pas_sans_mission = not dit.call()
			MissionsBE.nouvelle(car)
			r.pas_en_cours = not dit.call()
			car.c.mission = null
			Partie.a_deux = true
			r.pas_a_deux = not dit.call()
			Partie.a_deux = false
			r.propose = dit.call()
			# police engagée, au volant, candidat à recevoir : pas de bouton, ou le passage s'arrête à temps
			var police := jeu.get_node("Police") as Police
			police.affaire = AffairePolice.new(police, police.nouvelle(Vector2(0, 300), 0.0, "garee"), {"type": "vitesse", "exces": 12.0, "limite": 50, "vitesse": 62.0}, "vu")
			r.pas_police = not dit.call()
			police.finir_affaire()
			jeu.mode = "volant"
			r.pas_volant = not dit.call()
			jeu.mode = "pieton"
			var g := car.employes.G("garage1")
			g.rdv.append({"id": "rt", "cv": "cvt0", "due": Partie.jour * 1440.0 + 600.0, "etat": "att"})
			r.trop_tot = FinDeJournee.jusqu_a(car) == 555.0 and "à 10 h" in FinDeJournee.annonce(car)
			g.rdv[-1].due = Partie.jour * 1440.0 + 900.0
			await FinDeJournee.finir(car)
			r.parties = not restent.call()
			r.rendez_vous = Partie.minute == 855.0 and "Rendez-vous à 15 h" in MotsBE.lu(_p()) and g.rdv.size() == 1
			Interface.fermer_tout()
			g.rdv.clear()
			# une livraison arrive en route ; l'enregistrement automatique attend le soir
			jeu.atelier.stock.cmd.append({"lieu": "garage1", "items": {"essuie": 2}, "due": Partie.jour * 1440.0 + 1000.0, "cout": 0.0})
			var essuie := jeu.atelier.stock.qte("garage1", "essuie")
			var pendant := [0]
			var guet := func() -> void:
				if Interface.detournees is Array and Sauvegarde.enregistrer_en_fond():
					pendant[0] += 1
			get_tree().process_frame.connect(guet)
			var p := MissionsBE.centre(car)
			var t := Time.get_ticks_msec()
			r.bouton = p.appuyer("Finir la journée")
			for i in 2000:
				await get_tree().process_frame
				if Partie.minute >= FinDeJournee.SOIR and Interface.panneau_actif() and Interface.panneau_actif().titre.begins_with("Il est 19"):
					break
			get_tree().process_frame.disconnect(guet)
			r.livraison = jeu.atelier.stock.qte("garage1", "essuie") >= essuie + 1
			r.sauvegarde = pendant[0] == 0 and not Sauvegarde.differee()
			r.soir = Partie.minute < FinDeJournee.SOIR + 1.0 and Partie.jour == 12 and not jeu.atelier.passe_vite and Interface.detournees == null
			r.bilan = "voiture" in MotsBE.lu(_p()) and "Garage du Coin" in MotsBE.lu(_p())
			r.nuit = Immobilier.fait_nuit() and not dit.call()
			r.secondes = (Time.get_ticks_msec() - t) < 30000
			Interface.fermer_tout()
		else:
			while Partie.minute < FinDeJournee.SOIR:
				Partie.minute += 0.1           # six fois l'allure du jeu : les voitures ont le temps de sortir
				await get_tree().physics_frame
		r["sorties_%s" % vite] = not restent.call()
		Partie.evenement.disconnect(compter)
		resultats.append([rendues[0], float(s.compte) - compte])
	# mêmes règles, hasard à peine décalé : du même ordre
	r.pareil = resultats[1][0] >= 3 and absi(int(resultats[1][0]) - int(resultats[0][0])) <= 2
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; en attendant : %d voitures, %+.0f € ; journée finie d'un coup : %d voitures, %+.0f €" % [r, resultats[0][0], resultats[0][1], resultats[1][0], resultats[1][1]]]


func _test_fin_de_journee_coupee() -> Array:
	var r := {}
	for cas: String in ["police", "ami", "rechargee", "fermee"]:
		await _nouveau_jeu()
		var car: Carriere = jeu.get_meta("carriere")
		car.embaucher("ing")
		Partie.jour = 3
		Partie.minute = 500.0
		Partie.a_deux = false
		car.c.mission_jour = 3
		jeu.descendre()
		var garde := Sauvegarde.fichier
		Sauvegarde.fichier = "user://tests_fin_de_journee.json"
		Sauvegarde.sauvegarder()
		FinDeJournee.finir(car)
		for i in 30:
			await get_tree().process_frame
		var heure := Partie.minute
		var en_route: bool = heure > 520.0 and heure < 1100.0 and jeu.atelier.passe_vite and Interface.detournees is Array and Sauvegarde.differee()
		match cas:
			"police":
				var police := jeu.get_node("Police") as Police
				police.affaire = AffairePolice.new(police, police.nouvelle(Vector2(0, 300), 0.0, "garee"), {"type": "vitesse", "exces": 12.0, "limite": 50, "vitesse": 62.0}, "vu")
			"ami":
				Partie.a_deux = true
			"rechargee":
				Sauvegarde.charger()
			"fermee":
				jeu.queue_free()
				jeu = null
		for i in 10:
			await get_tree().process_frame
		Partie.a_deux = false
		var p := Interface.panneau_actif()
		var titre: String = p.titre if p else ""
		var pourquoi: String = MotsBE.lu(p) if p else ""
		Interface.fermer_tout()                       # le bilan, comme toute fenêtre, arrête l'heure tant qu'on le lit
		for i in 5:
			await get_tree().process_frame
		var libre: bool = Interface.detournees == null and not Sauvegarde.differee() and Partie._arrets.is_empty() and (jeu == null or not jeu.atelier.passe_vite)
		if cas in ["police", "ami"]:                  # le passage s'arrête là, avec son bilan
			libre = libre and ("La police vous cherche" if cas == "police" else "Un ami vous rejoint") in pourquoi and Partie.minute < heure + 10.0 and titre == "Il est %s" % Immobilier.heure(int(Partie.minute))
		elif cas == "rechargee":
			libre = libre and Partie.minute < 510.0 and not titre.begins_with("Il est")
		r[cas] = en_route and libre
		if jeu and cas == "police":
			(jeu.get_node("Police") as Police).finir_affaire()
		Interface.fermer_tout()
		Sauvegarde.effacer()
		Sauvegarde.fichier = garde
	return [r.values().all(func(b: bool) -> bool: return b), str(r)]


func _marque_essai(graine: int, cash: float) -> EntrepriseBE:
	var e := EntrepriseBE.new()
	e.graine = graine
	e.fonder({"co": "Essai", "y": 2026, "cash": cash, "debt": 0.0, "fac": 2, "rep": 42.0})
	e.proposer()
	e.lancer_modele("Modèle 1", ConceptionBE.prix_conseille(e))
	e.G.wiz = null
	return e


## Ferme ce qui s'est ouvert par-dessus (lancement, course, décision).
func _revenir(ecran: Panneau) -> void:
	for k in 30:
		if Interface.panneau_actif() == ecran or Interface.panneau_actif() == null:
			return
		var marque: EntrepriseBE = (jeu.get_meta("carriere") as Carriere).marque
		if not MarketingBE.decision(marque).is_empty():
			MarketingBE.decider(marque, int(MarketingBE.decision(marque).get("def", 0)))      # sans réponse, la question se rouvre
		Interface.panneau_actif().fermer()
		await get_tree().create_timer(0.1).timeout


func _test_prochain_evenement() -> Array:
	var r := {"avance": true, "dit": true, "rien_saute": true, "faillite_prevenue": true}
	var raisons := {}
	var faillites := 0
	var presses := 0
	for cas: Array in [[11, 1.2e8], [12, 1.2e8], [13, 6e8], [14, 1.2e7], [15, 2e7]]:
		var e := _marque_essai(cas[0], cas[1])
		for i in 50:
			var avant := e.trimestre_absolu()
			var decouvert := int(e.G.negQ) > 0
			var x := ProchainEvenementBE.avancer(e)
			presses += 1
			r.avance = r.avance and int(x.n) >= 1 and int(x.n) <= 20 and (e.G.over or e.trimestre_absolu() - avant == int(x.n))
			r.dit = r.dit and str(x.t) != "" and str(x.d) != ""
			for t: String in [x.t] + x.aussi:
				raisons[t] = raisons.get(t, 0) + 1
			if e.G.over:
				faillites += 1
				r.faillite_prevenue = r.faillite_prevenue and decouvert and int(x.n) == 1
				break
			# une décision ou une course n'attend jamais depuis plus d'un trimestre
			if not MarketingBE.decision(e).is_empty():
				r.rien_saute = r.rien_saute and (e.G.news as Array).any(func(y: Dictionary) -> bool: return "Décision à prendre" in y.t and int(y.y) * 4 + int(y.q) >= e.trimestre_absolu() - 1)
				MarketingBE.decider(e, int(MarketingBE.decision(e).get("def", 0)))
			e.G.pendingNews = []
			CompetitionBE.etat(e).show = []
			if i == 12 and cas[0] == 13:             # il renouvelle sa gamme et retire l'ancien modèle
				e.arreter(e.en_vente()[0])
			if i == 14 and cas[0] == 13:
				e.proposer()
				e.lancer_modele("Modèle 2", ConceptionBE.prix_conseille(e))
				e.G.wiz = null
	for mot: String in ["Une décision vous attend", "Vos ventes baissent", "vous dépasse", "usine tourne à plein", "est en vente", "L'argent va manquer", "Aucune voiture à vendre"]:
		r[mot] = raisons.keys().any(func(t: String) -> bool: return mot in t)
	r.faillites_vues = faillites >= 1
	# l'écran : le bouton, la raison en haut du quartier général, et la sélection qui reste pour appuyer encore
	var car: Carriere = jeu.get_meta("carriere")
	car.marque = _marque_essai(11, 1.2e8)
	car.marque.G.spd = 0.0
	var ecran := EcranMarque.ouvrir(car, 4)
	await _images(2)
	ecran.appuyer("Prochain événement")
	await _images(3)
	await _revenir(ecran)
	r.ecran = ecran.onglet_courant() == 0 and "Arrêt : " in MotsBE.lu(ecran) and "passé" in MotsBE.lu(ecran)
	var bouton: Button = ecran._pied.get_children().filter(func(b: Node) -> bool: return b is Button and (b as Button).text == "Prochain événement")[0]
	bouton.grab_focus()
	car.marque.G.pendingNews = []
	ecran.prochain_evenement()
	await _revenir(ecran)
	r.selection = bouton.has_focus()
	ecran.avancer(1)
	r.efface = ecran._arret.is_empty()
	await _revenir(ecran)
	var t0 := car.marque.trimestre_absolu()
	car.marque.G.negQ = 1                    # à découvert : il demande avant
	ecran.prochain_evenement()
	await _images(2)
	r.prevenu = car.marque.trimestre_absolu() == t0 and Interface.panneau_actif() != ecran and "faillite" in MotsBE.lu(Interface.panneau_actif())
	Interface.fermer_tout()
	var faux := r.keys().filter(func(k: String) -> bool: return not r[k])
	return [faux.is_empty(), "faux : %s ; %d pressions, %d faillites ; %s" % [faux, presses, faillites, raisons]]


const BancMarque := preload("res://tests/reglages_marque.gd")

## Joueurs simulés de tests/reglages_marque.gd, avec les vraies règles. Le tableau complet : outils/reglages_marque.sh
func _test_marque_moins_riche() -> Array:
	var banc: Node = BancMarque.new()
	var r := {}
	var vu := []
	for cas: Array in [[2, 1, "seule"], [2, 1, "bon"], [2, 3, "debutant"], [4, 1, "seule"], [4, 1, "moyen"], [4, 3, "debutant"]]:
		var x: Dictionary = banc._partie({}, cas[2], cas[1], cas[0], 15)
		vu.append("usine %d %s : %s M€, faillite %s" % [cas[0], cas[2], x.fin, x.faillite])
		if cas[2] == "seule":
			r["seule_perd_%d" % cas[0]] = float(x.dernier) < 0.0 if str(x.faillite) == "-" else int(x.faillite) > 40
		else:
			r["%s_debout_%d" % [cas[2], cas[0]]] = str(x.faillite) == "-" and float(x.fin) > 500.0
		if cas[2] == "bon":
			r.bon_prospere = float(x.fin) > 12000.0 and float(x.fin) < 24000.0
	# Constructeur à part : rien ne change (valeurs du 2 janvier 2027)
	for cas: Array in [[1900, "moyen", 23], [1920, "moyen", 43], [1950, "debutant", 594]]:
		var x: Dictionary = banc._partie({"annee": cas[0]}, cas[1], 1, 0, 10)
		r["constructeur_%d" % cas[0]] = int(x.c10) == cas[2] and not (banc.e as EntrepriseBE).G.has("dur")
	banc.free()
	# le joueur est prévenu, et l'usine montre ses vraies charges
	var car: Carriere = jeu.get_meta("carriere")
	var e := _marque_essai(11, 1.2e8)
	MarcheDurBE.commencer(e, true)
	car.marque = e
	for i in 13:
		e.trimestre()
		e.G.pendingNews = []
		if not MarketingBE.decision(e).is_empty():
			MarketingBE.decider(e, int(MarketingBE.decision(e).get("def", 0)))
		if i == 11:
			r.pas_avant_trois_ans = not e.G.lastQ.has("frais")
	r.prevenu = (e.G.news as Array).any(func(x: Dictionary) -> bool: return "ses frais aussi" in x.t and int(x.y) == 2028)
	r.frais = absf(float(e.G.lastQ.frais) - float(e.G.lastQ.rev) * 0.05) < 1.0 and absf(float(e.G.lastQ.upk) - EntrepriseBE.charges_usine(2, 2029.0) / 4.0 * 2.5) < float(e.G.lastQ.upk) * 0.03
	var d: Dictionary = JSON.parse_string(JSON.stringify(car.ecrire()))
	car.lire(d)
	r.relue = car.marque.G.dur.neuve and int(car.marque.G.dur.t0) == 2026 * 4
	car.clore_marque()
	var faux := r.keys().filter(func(k: String) -> bool: return not r[k])
	return [faux.is_empty(), "faux : %s ; %s" % [faux, " ; ".join(vu)]]


func _test_marque_deja_riche() -> Array:
	var car: Carriere = jeu.get_meta("carriere")
	var r := {}
	var vu := []
	for cas: Array in [[2, 1, "bon"], [4, 1, "bon"], [4, 3, "moyen"], [4, 3, "debutant"]]:
		var banc: Node = BancMarque.new()
		banc._partie({"avant": true}, cas[2], cas[1], cas[0], 10)
		var ancien: EntrepriseBE = banc.e
		var cle := "%s_%d" % [cas[2], cas[0]]
		# une vraie partie d'avant, relue
		car.marque = ancien
		car.lire(JSON.parse_string(JSON.stringify(car.ecrire())))
		var e := car.marque
		e.graine = ancien.graine
		e.cloture = Callable()
		r[cle + "_peu_a_peu"] = MarcheDurBE.force(e) == 0.0 and not e.G.dur.neuve
		banc.e = e
		var avant := float((e.G.hist as Array)[-1].profit)
		var riche := float(e.G.cash) - float(e.G.debt)
		var bas := riche
		for t in range(40, 60):
			banc._agir(cas[2], t)
			e.trimestre()
			bas = minf(bas, float(e.G.cash) - float(e.G.debt))
			if not MarketingBE.decision(e).is_empty():
				MarketingBE.decider(e, int(MarketingBE.decision(e).get("def", 0)))
			e.G.pendingNews = []
			CompetitionBE.etat(e).show = []
		var ans := (e.G.hist as Array).slice(-5).map(func(h: Dictionary) -> int: return roundi(float(h.profit) / 1e6))
		r[cle + "_debout"] = not e.G.over
		r[cle + "_garde"] = bas > riche * 0.5             # jamais la moitié de sa fortune perdue
		r[cle + "_premiere_annee"] = ans[0] * 1e6 > avant * 0.3 - riche * 0.1
		r[cle + "_complete"] = MarcheDurBE.force(e) == 1.0
		vu.append("%s : %d M€ en caisse, bénéfice %d, puis %s, caisse au plus bas %d" % [cle, riche / 1e6, avant / 1e6, ans, bas / 1e6])
		banc.free()
	car.clore_marque()
	var faux := r.keys().filter(func(k: String) -> bool: return not r[k])
	return [faux.is_empty(), "faux : %s ; %s" % [faux, " ; ".join(vu)]]
