class_name PanneauxImmo
extends RefCounted
## Fenêtres de l'immobilier (js/52) : fiche d'un bien à vendre ou à vous, coffre, garage privé, « Mes biens » (touche B),
## porte du studio (dormir, coffre, sauvegarder).

const VERT := Color(0.4, 0.85, 0.45)
const ORANGE := Color(0.98, 0.72, 0.25)


static func _e(v: float) -> String:
	return Partie.euros(v)


static func _dire(r: String) -> void:
	if r != "":
		Interface.notifier(r, "attention")


## Avantages d'un bien (js/52 perks).
static func _avantages(p: Dictionary, loue: bool) -> Array:
	var l := []
	match str(p.kind):
		"logement":
			l.append("%d m², %d pièces" % [int(p.surface), int(p.nb_pieces)])
			l.append("Meilleur repos : réveil à %s au lieu de 7 h 30" % Immobilier.heure(int(p.reveil)))
			if int(p.repos) > 0:
				l.append("Révisions de nuit : +%d d'expérience par nuit (compétence la moins avancée)" % (int(p.repos) / 2 if loue else int(p.repos)))
			l.append("Coffre personnel : %d places pour vos pièces" % (int(p.stock) / 2 if loue else int(p.stock)))
			if int(p.parking) > 0 and not loue:
				l.append("Garage privé : %d voiture%s (gardez vos anciennes voitures)" % [int(p.parking), "s" if int(p.parking) > 1 else ""])
			if int(p.prestige) > 0 and not loue:
				l.append("Prestige : +%d de réputation par semaine (jusqu'à 80)" % int(p.prestige))
		"garage":
			l.append("%d ponts élévateurs, un établi et une étagère de pièces" % int(p.ponts))
			l.append("Taux horaire facturé : %s de l'heure" % _e(float(p.taux)))
			l.append(str(p.clients))
			l.append("Vous travaillez à votre compte : vous encaissez les factures et payez vos pièces")
		"usine":
			var i := Usines.info(str(p.id))
			l.append("Niveau d'usine de départ : %d (%s), capacité %s voitures par an" % [i.fac, i.niveau, Concessions._milliers(i.cap)])
			l.append("Visitable : chaîne d'assemblage, bureau d'études, stock de pièces, expédition")
			l.append("Apport personnel exigé pour fonder votre marque : %s, le bâtiment fait partie de votre capital" % _e(float(p.capital)))
	return l


## Porte d'un bien (js/52 fiche).
static func fiche(car: Carriere, id: String) -> Panneau:
	if car.siege(id):
		return siege(car, id)
	var im := car.immo
	var p := Immobilier.bien(id)
	if p.get("kind", "") == "garage" and not im.a(id):
		car.c.stats["vu_" + id] = Partie.jour      # « Voir le garage à vendre » (Carriere._etapes_epargne)
	var w := im.titre(id)
	var loue: bool = w.get("mode", "") == "loc"
	var pan := Panneau.creer(str(p.nom) + ("" if im.a(id) else " · À vendre"), "%s · vous avez %s" % [Immobilier.GENRE[p.kind], _e(Partie.argent)])
	var rouvrir := func() -> void:
		pan.fermer()
		fiche(car, id)
	var agir := func(r: String) -> void:
		_dire(r)
		rouvrir.call()
	var o := pan.corps()
	pan.texte(o, str(p.desc))
	var lignes := []
	if w.is_empty():
		lignes = [["Prix", _e(float(p.prix))], ["Charges par semaine", _e(float(p.charges))]]
		if p.has("loyer"):
			lignes.append(["Ou louer : loyer par semaine", _e(float(p.loyer))])
		lignes.append(["Revente", "− %d %%" % int(ReglesAtelier.rond(float(p.decote) * 100.0))])
	else:
		lignes = [["Statut", "Loué" if loue else "Propriétaire"], ["Caution versée", _e(Immobilier.caution(p))] if loue else ["Valeur de revente", _e(im.valeur(id))],
			["Loyer par semaine" if loue else "Charges par semaine", _e(im.semaine(id))]]
		if w.credit:
			lignes.append(["Achat", "à crédit (%s)" % ("prêt du garage" if p.kind == "garage" else "voir la banque")])
	pan.carte(o, "Le bien", "✓ " + "\n✓ ".join(_avantages(p, loue)), lignes, [], VERT if not w.is_empty() else ORANGE)
	if w.is_empty():
		var ok := im.conditions_ok(p)
		if p.kind == "usine":
			_visiter(car, pan, o, id)
		pan.texte(o, "[b]Conditions[/b]\n" + PanneauxCarriere._conditions(car, p.get("req", {})))
		var b := [["Acheter comptant (%s)" % _e(float(p.prix)), func() -> void: agir.call(im.acheter(id, "cash")), im.raison_achat(id, "cash") == ""],
			["Acheter à crédit (apport %s)" % _e(Immobilier.apport(p)), func() -> void: agir.call(im.acheter(id, "credit")), im.raison_achat(id, "credit") == ""]]
		if p.has("loyer"):
			b.append(["Louer (caution %s)" % _e(Immobilier.caution(p)), func() -> void: agir.call(im.acheter(id, "rent")), im.raison_achat(id, "rent") == ""])
		PanneauxPatron._carte_boutons(pan, o, "Acheter", ("" if ok else "Vous ne remplissez pas encore toutes les conditions : avancez dans votre carrière puis revenez. ") \
			+ "Crédit : apport de 20 %% (%s), le reste (%s) est emprunté sur %d jours et remboursé chaque jour. Avec les charges, comptez environ %s par jour%s" % [_e(Immobilier.apport(p)), _e(float(p.prix) - Immobilier.apport(p)), int(p.credit), _e(ceilf(Immobilier.par_jour(p))),
				", plus les salaires, sur le compte du garage. Il démarre à 0 € : apportez-y de quoi tenir une semaine (%s) et recruter." % _e(ceilf(Immobilier.par_jour(p) * 7.0 / 100.0) * 100.0) if p.kind == "garage" else "."], [], b)
		var duo := car.jeu.get_node_or_null("PartieADeux") as PartieADeux
		if duo and duo.a_deux() and p.kind == "garage":
			pan.carte(o, "Acheter à deux avec %s" % duo.ami, "Chacun apporte une somme (au moins %s à vous deux), le reste est emprunté. Vos parts suivent vos apports." % _e(Immobilier.apport(p)), [],
				[["Proposer l'achat à deux", func() -> void:
					pan.fermer()
					PanneauxReseau.proposer_achat(duo, id), ok]], ORANGE)
	else:
		_a_moi(car, pan, o, p, rouvrir, agir)
	pan.bouton_pied("Mes biens", func() -> void:
		pan.fermer()
		mes_biens(car))
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


static func _a_moi(car: Carriere, pan: Panneau, o: Container, p: Dictionary, rouvrir: Callable, agir: Callable) -> void:
	var im := car.immo
	var id := str(p.id)
	var loue: bool = im.titre(id).mode == "loc"
	match str(p.kind):
		"logement":
			_chez_soi(car, pan, o, id)
			if int(p.parking) > 0 and not loue:
				pan.carte(o, "Garage privé", "Voitures garées, tous vos garages : %d/%d." % [(im.s.cars as Array).size(), im.places()], [], [["Mes voitures", func() -> void:
					pan.fermer()
					voitures(car, id)]])
		"garage":
			var ici: bool = car.c.emp == "proprio" and str(car.c.ownZone) == id
			var e := car.employeur()
			PanneauxPatron._carte_boutons(pan, o, "Votre garage", "Vous travaillez ici à votre compte : les clients arrivent de 8 h à 19 h, accueillez-les au comptoir." if ici else
				"Vous pouvez garder votre emploi : vos salariés reçoivent des clients (embauche à l'ordinateur du bureau), et une ou deux voitures par jour vous sont déposées, à réparer quand vous voulez." + (" Travailler ici à votre compte vous fera quitter votre poste actuel : %s." % e.nom if e.id != "aucun" else ""),
				[["Compte du garage", _e(float(car.societe(id).compte))]],
				[["Cesser de travailler ici", func() -> void:
					car.demissionner()
					rouvrir.call()] if ici else ["Travailler ici à mon compte", func() -> void:
					car.travailler_a(id)
					Interface.notifier("Vous travaillez à votre compte : %s." % p.nom, "bien")
					rouvrir.call()],
				["Comptoir%s" % (" (%d à réparer)" % car.jeu.atelier._en_cours(id).size() if not car.jeu.atelier._en_cours(id).is_empty() else ""), func() -> void:
					pan.fermer()
					PanneauxAtelier.comptoir(car.jeu.atelier, id)],
				PanneauxCarriere._bouton_depots(car, id, rouvrir),
				["Compte du garage", func() -> void:
					pan.fermer()
					PanneauxCarriere.compte_garage(car, id)],
				["Réglages du garage", func() -> void:
					pan.fermer()
					PanneauxPatron.ouvrir(car, id)]], VERT if ici else Color(0, 0, 0, 0))
		"usine":
			_fonder(car, pan, o, float(p.capital), id, null, [])
			_visiter(car, pan, o, id)
	pan.carte(o, "Résilier le bail" if loue else "Revendre", "La caution vous est rendue." if loue else "La valeur de revente est inférieure au prix d'achat." + (" Le prêt du garage est soldé, le reste du compte vous revient." if p.kind == "garage" else ""), [],
		[["Résilier (%s rendus)" % _e(Immobilier.caution(p)) if loue else "Revendre (%s)" % _e(im.valeur(id)), func() -> void: agir.call(im.vendre(id))]])


## Dormir, coffre, sauvegarder : logement à soi ou studio.
static func _chez_soi(car: Carriere, pan: Panneau, o: Container, id: String) -> void:
	var im := car.immo
	var nuit := Immobilier.fait_nuit()
	PanneauxPatron._carte_boutons(pan, o, "Chez vous", "Une bonne nuit, et la journée commence à %s." % Immobilier.heure(im.reveil(id)) if nuit else "Il est trop tôt pour dormir : revenez à partir de 19 h.",
		[["Coffre", "%d/%d" % [im.coffre(id).size(), im.capacite_coffre(id)]]],
		([["Entrer chez moi", func() -> void:
			pan.fermer()
			entrer(car, id)]] if car.logis.dedans == "" else []) + [["Dormir jusqu'à %s" % Immobilier.heure(im.reveil(id)), func() -> void:
			pan.fermer()
			coucher(car, func() -> void: nuit_noire(car, func() -> void: im.dormir(id))), nuit],
		["Coffre", func() -> void:
			pan.fermer()
			coffre(car, id)],
		["Sauvegarder", func() -> void:
			Sauvegarde.sauvegarder()
			Interface.notifier("Partie sauvegardée.", "bien")]], ORANGE if nuit else Color(0, 0, 0, 0))


static func entrer(car: Carriere, id: String) -> void:
	if car.jeu.mode != "pieton":
		_dire("Descendez de la voiture (%s) pour entrer." % Reglages.nom_touche("voiture"))
		return
	nuit_noire(car, func() -> void:
		var r := car.logis.entrer(id)
		_dire(r)
		if r == "" and id != "appart":
			var p := Immobilier.bien(id)
			Interface.notifier("%s · %d m² · %d pièces" % [p.nom, int(p.surface), int(p.nb_pieces)], "info"), 0.25)


## Le lit (js/52a bedPanel).
static func chambre(car: Carriere, id: String) -> Panneau:
	var pan := Panneau.creer("Chambre", "Il est %s." % Partie.heure_texte(), 700.0, 380.0)
	_chez_soi(car, pan, pan.corps(), id)
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


## Le bureau (js/52a deskPanel) : tout ce qui concerne le métier.
static func bureau(car: Carriere, id: String) -> Panneau:
	var pan := Panneau.creer("Bureau", "Tout ce qui concerne votre métier se règle ici.", 760.0, 600.0)
	var o := pan.corps()
	var vers := func(f: Callable) -> Callable:
		return func() -> void:
			pan.fermer()
			f.call()
	for x: Array in [["Ma carrière", "Poste, compétences, diplômes.", func() -> void: PanneauxCarriere.carriere(car)],
			["Mes biens", "Logements, garages, usines.", func() -> void: mes_biens(car)],
			["Carnet d'atelier", "Voitures rendues, notes, expérience.", func() -> void: PanneauxAtelier.carnet(car.jeu.atelier)],
			["Commander des pièces", "Livrées chez vous, rangées au coffre (%d/%d)." % [car.immo.coffre(id).size(), car.immo.capacite_coffre(id)], func() -> void: PanneauxAtelier.ordinateur(car.jeu.atelier, id)]]:
		pan.carte(o, x[0], x[1], [], [["Ouvrir", vers.call(x[2])]])
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


# ═══════════ Usines (js/52u) ═══════════

static func _visiter(car: Carriere, pan: Panneau, o: Container, id: String) -> void:
	if car.usines.dedans != "":
		return
	pan.carte(o, "Visiter l'usine", "Chaîne d'assemblage en marche, stock de pièces, bureau d'études, quai d'expédition.", [], [["Entrer", func() -> void:
		pan.fermer()
		if car.jeu.mode != "pieton":
			_dire("Descendez de la voiture (%s) pour entrer dans l'usine." % Reglages.nom_touche("voiture"))
			return
		nuit_noire(car, func() -> void: _dire(car.usines.entrer(id)), 0.25)]])


static func _capacite(id: String) -> Array:
	var i := Usines.info(id)
	return [["Niveau d'usine de départ", "%s (niveau %d)" % [i.niveau, i.fac]], ["Capacité de production", "%s voitures par an" % Concessions._milliers(i.cap)],
		["Soit environ", "%s voitures par jour" % Concessions._milliers(i.jour)], ["Charges, tant que vous êtes mécanicien", "%s par semaine" % _e(i.charges)],
		["Apport personnel exigé à la fondation", _e(i.capital)]]


static func production(_car: Carriere, id: String) -> Panneau:
	var pan := Panneau.creer("Tableau de production", str(Usines.info(id).nom), 760.0, 440.0)
	pan.carte(pan.corps(), "Ce que cette usine donnera à votre marque", "Soudure robotisée, cabine de peinture, montage, banc d'essai et quai d'expédition." if id == "usine2" else "Petite chaîne de montage, établis et stock de pièces.", _capacite(id))
	pan.texte(pan.corps(), "[color=#c8ccd2]Dans la carrière de constructeur, cette capacité plafonne le nombre de voitures vendues par an.[/color]")
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


## Bureau d'études : nom de la future marque, conditions de fondation (js/52u bureau).
static func bureau_etudes(car: Carriere, id: String) -> Panneau:
	if car.siege(id):
		return EcranMarque.ouvrir(car)
	var im := car.immo
	var i := Usines.info(id)
	var pan := Panneau.creer("Bureau d'études", str(i.nom))
	var o := pan.corps()
	pan.carte(o, "Capacité", "C'est ici que votre future marque prend forme : son nom, ses plans, sa production.", _capacite(id))
	if im.a(id):
		pan.texte(o, "[b]Nom de votre marque[/b]")
		var champ := LineEdit.new()
		champ.max_length = 30
		champ.text = str(im.s.get("brand", ""))
		champ.placeholder_text = "Automobiles…"
		o.add_child(champ)
		var garder := _garder_le_nom.bind(car, champ)
		champ.text_submitted.connect(func(_t: String) -> void: garder.call())
		_fonder(car, pan, o, float(i.capital), id, champ, [["Enregistrer le nom", garder]])
	else:
		pan.carte(o, "Cette usine est à vendre · %s" % _e(i.prix), "Vous visitez avec l'agent de l'agence. Une fois propriétaire, vous choisirez ici le nom de votre marque.", [], [["Voir la fiche d'achat", func() -> void:
			pan.fermer()
			fiche(car, id)]], ORANGE)
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


## Le nom choisi avant la fondation est gardé dans la partie ; il est proposé au terrain comme au bureau d'études de l'usine.
static func _garder_le_nom(car: Carriere, champ: LineEdit) -> void:
	var s := car.immo.s
	s.brand = champ.text.strip_edges()
	Interface.notifier("Nom de la marque enregistré : %s." % s.brand if s.brand != "" else "Aucun nom saisi : « Automobiles Nouvelles » sera utilisé.", "bien")
	if TerrainReserve.reserve(car):
		car.immo.maj_monde()               # le panneau du terrain réservé porte ce nom


## Carte « Fonder la marque » : conditions, investisseurs, bouton. `champ` = saisie du nom, ou null.
static func _fonder(car: Carriere, pan: Panneau, o: Container, capital: float, usine: String, champ: LineEdit, boutons: Array) -> void:
	if not car.marque.G.is_empty():
		pan.carte(o, "Votre marque existe déjà", "%s a son siège : %s." % [car.marque.G.co, str(car.c.foundedIn.usine)])
		return
	var ok := car.peut_fonder(capital)
	PanneauxPatron._carte_boutons(pan, o, "Fonder la marque", "\n".join(car.conditions_fondation(capital).map(func(x: Dictionary) -> String: return "%s %s (%s)" % ["✓" if x.ok else "✗", x.t, x.now])) \
		+ "\nToute votre épargne et vos dettes éventuelles passent à l'entreprise. Des investisseurs, séduits par votre parcours, complètent votre apport : %s aujourd'hui." % _e(car.investisseurs_annonces(Partie.argent + TerrainReserve.acompte(car), car.investisseurs())),
		[], boutons + [["Fonder ma marque ici" if usine != "" else "Acheter le terrain et fonder ma marque", func() -> void:
			if champ and champ.text.strip_edges() == "":          # un seul clic, et toute l'épargne partait dans une marque sans nom choisi
				_dire("Donnez d'abord un nom à votre marque.")
				champ.grab_focus()
				return
			if car.fonder_marque(champ.text if champ else "", usine):
				pan.fermer()
				bienvenue(car)
			else:
				_dire("Vous ne remplissez pas encore toutes les conditions."), ok]], VERT if ok else ORANGE)


## Terrain industriel à vendre (js/42 land) : fonder sa marque sans acheter d'usine.
static func terrain(car: Carriere) -> Panneau:
	if car.siege(""):
		return EcranMarque.ouvrir(car)
	var reserve := TerrainReserve.reserve(car)
	var pan := Panneau.creer("Terrain réservé" if reserve else "Terrain industriel à vendre", "Vous avez %s" % _e(Partie.argent))
	var o := pan.corps()
	pan.texte(o, ("Ce terrain est réservé à votre future marque." if reserve else "Un grand terrain industriel est à vendre.") + " Une usine de taille moyenne, avec ses bureaux et son quai, s'y élève dès que vous fondez votre marque d'automobiles.\n[color=#9aa0a8]Concevoir et lancer un premier modèle de nos jours coûte plusieurs dizaines de millions : la contribution des investisseurs dépend de votre réputation et de votre grade d'ingénieur, ou de votre expérience de patron de garage.[/color]")
	pan.texte(o, "[b]Nom de votre marque[/b]")
	var champ := LineEdit.new()
	champ.max_length = 30
	champ.text = str(car.immo.s.get("brand", ""))
	champ.placeholder_text = "Automobiles…"
	o.add_child(champ)
	var capital := float((ReglesCarriere.donnees().fondation as Dictionary).capital)
	var pret := car.peut_fonder(capital)
	if not pret:
		_reserver(car, pan, o, champ)
	_fonder(car, pan, o, capital, "", champ, [["Enregistrer le nom", _garder_le_nom.bind(car, champ)]] if car.marque.G.is_empty() else [])
	if pret:
		_reserver(car, pan, o, champ)
	champ.text_submitted.connect(func(_t: String) -> void: _garder_le_nom(car, champ))
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


## Carte du terrain réservé, ou à réserver (TerrainReserve) ; rien si l'on ne peut pas encore fonder ici.
static func _reserver(car: Carriere, pan: Panneau, o: Container, champ: LineEdit) -> void:
	var prix := _e(TerrainReserve.PRIX)
	if TerrainReserve.reserve(car):
		pan.carte(o, "Votre chantier", TerrainReserve.texte(car), [], [["Annuler la réservation", func() -> void:
			var q := Panneau.creer("Annuler la réservation ?", "", 600.0, 280.0)
			q.texte(q.corps(), "%s vous sont rendus en entier. Le chantier disparaît et le terrain est de nouveau à vendre." % prix)
			q.bouton_pied("Garder le terrain", q.fermer, true)
			q.bouton_pied("Annuler la réservation", func() -> void:
				q.fermer()
				pan.fermer()
				TerrainReserve.annuler(car))
			Interface.ouvrir(q)]], ORANGE)
	elif TerrainReserve.possible(car):
		var assez := Partie.argent >= TerrainReserve.PRIX
		PanneauxPatron._carte_boutons(pan, o, "Réserver le terrain · %s" % prix, "Cette somme compte dans votre apport : elle ne vous coûte rien de plus, et elle vous est rendue en entier si vous renoncez. Le panneau porte aussitôt le nom de votre marque ; les fondations, puis la charpente s'élèvent à mesure que votre argent est réuni."
			+ ("" if assez else "\nIl vous faut %s." % prix), [], [["Réserver le terrain", func() -> void:
			if champ.text.strip_edges() == "":
				_dire("Donnez d'abord un nom à votre marque.")
				champ.grab_focus()
				return
			if TerrainReserve.reserver(car, champ.text):
				pan.fermer()
				terrain(car), assez]], VERT if assez else ORANGE)


## Porte du siège de la marque.
static func siege(car: Carriere, id: String) -> Panneau:
	var G := car.marque.G
	var pan := Panneau.creer("Siège %s" % OutilsBE.de(str(G.co)), str(Immobilier.bien(id).nom), 760.0, 420.0)
	var o := pan.corps()
	pan.carte(o, "Quartier général", "%s %d · trésorerie %s · réputation %s sur 100." % [EntrepriseBE.TRIMESTRES[int(G.q)], int(G.y), car.marque.argent(G.cash), OutilsBE.nombre(float(G.rep))], [], [["Ouvrir le quartier général", func() -> void:
		pan.fermer()
		EcranMarque.ouvrir(car)]], VERT)
	_visiter(car, pan, o, id)
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


## Message d'accueil de la marque (js/42 welcome).
static func bienvenue(car: Carriere) -> Panneau:
	var G := car.marque.G
	var f: Dictionary = car.c.foundedIn
	var i: Array = OutilsBE.table("FAC")[int(G.fac)]
	var pan := Panneau.creer("Votre marque est fondée", str(G.co), 820.0, 480.0)
	var o := pan.corps()
	pan.texte(o, "[b]%s[/b] s'installe %s [b]%s[/b]. Vous passez de la carrière de mécanicien à celle de constructeur." % [G.co, "dans son usine :" if str(f.id) != "" else "sur", f.usine])
	pan.carte(o, "Votre départ", "", [["Usine", "%s, %s voitures par an" % [i[0], Concessions._milliers(int(i[1]))]], ["Votre épargne", _e(float(f.apport))], ["Investisseurs", _e(float(f.investisseurs))], ["Capital", _e(float(f.apport) + float(f.investisseurs))]], [], VERT)
	pan.texte(o, "Vous gardez votre réputation, vos diplômes et vos compétences. Le quartier général se retrouve %s ; vous pouvez aussi retourner travailler dans un garage : le temps de la marque ne passe que lorsque vous êtes au quartier général." % ("au bureau d'études de l'usine, ou à sa porte" if str(f.id) != "" else "au terrain industriel"))
	pan.bouton_pied("Commencer", func() -> void:
		pan.fermer()
		EcranMarque.ouvrir(car), true)
	Interface.ouvrir(pan)
	return pan


static func expedition(id: String) -> Panneau:
	var i := Usines.info(id)
	var pan := Panneau.creer("Expédition", str(i.nom), 700.0, 340.0)
	pan.carte(pan.corps(), "Quai d'expédition", "Les voitures terminées sont chargées ici. Dans la carrière de constructeur, chaque voiture vendue part par ce quai.", [["Expéditions possibles", "%s voitures par an" % Concessions._milliers(i.cap)]])
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


static func studio(car: Carriere) -> Panneau:
	var pan := Panneau.creer("Votre studio", "Un petit studio, le temps de faire vos preuves. Il est %s." % Partie.heure_texte(), 760.0, 460.0)
	_chez_soi(car, pan, pan.corps(), "appart")
	pan.bouton_pied("Mes biens", func() -> void:
		pan.fermer()
		mes_biens(car))
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


## Passe la nuit ; à deux, elle ne passe que si les deux joueurs dorment (SommeilADeux).
static func coucher(car: Carriere, faire: Callable) -> void:
	var s := car.jeu.get_node_or_null("PartieADeux") as PartieADeux
	if s and s.a_deux():
		s.sommeil.vouloir(faire)
	else:
		faire.call()


## Fondu au noir pendant la nuit (js/40 sleep) : l'action se fait écran noir.
static func nuit_noire(car: Carriere, action: Callable, duree := 0.65) -> void:
	var couche := CanvasLayer.new()
	couche.name = "Nuit"
	couche.layer = 90
	var noir := ColorRect.new()
	noir.set_anchors_preset(Control.PRESET_FULL_RECT)
	noir.color = Color(0.01, 0.01, 0.03, 0.0)
	couche.add_child(noir)
	car.add_child(couche)
	Partie.arreter_horloge(couche)
	Sauvegarde.differer(couche)         # la nuit s'enregistre d'un bloc, au réveil
	couche.tree_exiting.connect(func() -> void: Partie.reprendre_horloge(couche))
	var tw := couche.create_tween()
	tw.tween_property(noir, "color:a", 1.0, duree)
	tw.tween_callback(action)
	tw.tween_interval(0.4 * duree)
	tw.tween_property(noir, "color:a", 0.0, duree * 1.2)
	tw.tween_callback(couche.queue_free)


## Coffre personnel : pièces de l'inventaire (js/52 stockPanel).
static func coffre(car: Carriere, id: String, onglet := 0) -> Panneau:
	var im := car.immo
	var inv := car.jeu.atelier.inventaire
	var st := im.coffre(id)
	var cap := im.capacite_coffre(id)
	var pan := Panneau.creer("Coffre", "%d/%d places dans le coffre · %d/%d sur vous" % [st.size(), cap, inv.objets.size(), ReglesAtelier.INV_MAX], 760.0, 600.0)
	var rouvrir := func() -> void:
		var i := pan.onglet_courant()
		pan.fermer()
		coffre(car, id, i)
	var nom := func(it: Dictionary) -> String:
		return "%s · %s" % [Catalogues.piece(str(it.get("id", ""))).get("nom", "Objet"), "neuve" if it.k == "neuve" else "usagée"]
	var o := pan.onglet("Dans le coffre")
	for i in st.size():
		pan.carte(o, nom.call(st[i]), "", [], [["Reprendre", func() -> void:
			im.reprendre(id, i)
			rouvrir.call(), not inv.plein()]])
	if st.is_empty():
		pan.texte(o, "Vide.")
	o = pan.onglet("Sur vous")
	for i in inv.objets.size():
		pan.carte(o, nom.call(inv.objets[i]), "", [], [["Ranger", func() -> void:
			im.ranger(id, i)
			rouvrir.call(), st.size() < cap]])
	if inv.objets.is_empty():
		pan.texte(o, "Rien dans vos poches.")
	pan.choisir_onglet(onglet)
	pan.bouton_pied("Retour", func() -> void:
		pan.fermer()
		_porte(car, id))
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


static func _porte(car: Carriere, id: String) -> void:
	if car.logis.dedans != "":
		return   # on est déjà chez soi : rien à rouvrir
	if id == "appart":
		studio(car)
	else:
		fiche(car, id)


## Garage privé : prendre une voiture garée, ou garer la sienne et reprendre la vieille Noroît IV (js/52 carsPanel).
static func voitures(car: Carriere, id: String) -> Panneau:
	var im := car.immo
	var vj := car.voiture_joueur()
	var pan := Panneau.creer("Garage privé", "%d/%d places prises dans vos garages. En achetant une voiture dans une concession, vous pouvez garder l'ancienne ici." % [(im.s.cars as Array).size(), im.places()], 800.0, 600.0)
	var o := pan.corps()
	var rouvrir := func() -> void:
		pan.fermer()
		voitures(car, id)
	pan.carte(o, "Votre voiture actuelle", str(vj.nom), [], [] if vj.id == "vieille" else [["La garer et reprendre la vieille Noroît IV", func() -> void:
		if im.garer_la_mienne():
			Interface.notifier("%s est rangée dans votre garage." % vj.nom, "bien")
		rouvrir.call(), im.places_libres() > 0 and car.essai.is_empty()]], ORANGE)
	for i in (im.s.cars as Array).size():
		var v: Dictionary = im.s.cars[i]
		pan.carte(o, str(v.get("nom", "Voiture")), "Garée. Votre voiture actuelle prendra sa place.", [], [["Prendre au volant", func() -> void:
			if im.prendre(i):
				Interface.notifier("Vous prenez %s." % v.get("nom", "cette voiture"), "bien")
			rouvrir.call(), car.essai.is_empty()]])
	if (im.s.cars as Array).is_empty():
		pan.texte(o, "Aucune voiture garée.")
	pan.bouton_pied("Retour", func() -> void:
		pan.fermer()
		_porte(car, id))
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan


## Mes biens (js/52 carnet, touche B).
static func mes_biens(car: Carriere) -> Panneau:
	var im := car.immo
	var t := im.totaux()
	var pan := Panneau.creer("Mes biens", "Patrimoine %s · charges et loyers %s par semaine · prêts à la banque %s" % [_e(t.valeur), _e(t.charges), _e(car.du())])
	var reperer := func(id: String) -> void:
		pan.fermer()
		if Carte.instance:
			Carte.instance.definir_repere(id)
			Interface.notifier("Repère placé : %s (carte : %s)." % [Immobilier.bien(id).nom, Reglages.nom_touche("carte")], "info")
	var o := pan.onglet("Vos biens")
	for p: Dictionary in Immobilier.catalogue():
		if not im.a(p.id):
			continue
		var id := str(p.id)
		var loue: bool = im.titre(id).mode == "loc"
		var b := [["Repérer", func() -> void: reperer.call(id)]]
		if p.kind == "garage":
			b.append(["Compte du garage", func() -> void:
				pan.fermer()
				PanneauxCarriere.compte_garage(car, id)])
		pan.carte(o, str(p.nom), "%s%s · %s %s par semaine%s" % [Immobilier.GENRE[p.kind], " · loué" if loue else "", "loyer" if loue else "charges", _e(im.semaine(id)), "" if loue else " · valeur " + _e(im.valeur(id))], [], b, VERT)
	if int(t.biens) == 0:
		pan.texte(o, "Vous ne possédez aucun bien. Les bâtiments « À vendre » sont indiqués en vert sur la carte (%s) et par un panneau rouge sur leur façade." % Reglages.nom_touche("carte"))
	if not (im.s.cars as Array).is_empty():
		pan.texte(o, "[b]Voitures garées[/b]\n" + "\n".join((im.s.cars as Array).map(func(v: Dictionary) -> String: return str(v.get("nom", "Voiture")))))
	for g: String in ["logement", "garage", "usine"]:
		o = pan.onglet({"logement": "Logements", "garage": "Garages", "usine": "Usines"}[g])
		for p: Dictionary in Immobilier.catalogue():
			if p.kind != g or im.a(p.id):
				continue
			var id := str(p.id)
			var ok := im.conditions_ok(p)
			pan.carte(o, "%s · %s" % [p.nom, _e(float(p.prix))], "Charges %s par semaine%s%s" % [_e(float(p.charges)), " · %d m²" % int(p.surface) if g == "logement" else "", "" if ok else "\n" + PanneauxCarriere._conditions_simples(car, p.get("req", {}))], [],
				[["Repérer", func() -> void: reperer.call(id)]], ORANGE if ok else Color(0, 0, 0, 0))
	pan.bouton_pied("Fermer", pan.fermer, true)
	Interface.ouvrir(pan)
	return pan
