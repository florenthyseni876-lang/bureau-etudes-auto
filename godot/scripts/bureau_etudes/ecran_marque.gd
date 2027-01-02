class_name EcranMarque
extends EcranBE
## Le siège de la marque (portage des pages de js/22, 29, 30, 31) : quartier général, gamme, recherche, usine et banque, marché,
## marketing, compétition. Le temps du mode constructeur ne passe que dans cet écran : un trimestre dure 30 s à vitesse normale ;
## la ville est en pause pendant ce temps.
##
##   EcranMarque.ouvrir(car)          EcranMarque.ouvrir(car, 4)   (page Marché)

const DUREE := 30.0               ## secondes d'un trimestre à vitesse normale (js/22 QSEC)
const COULEURS_NEWS := {"good": VERT, "warn": ORANGE, "crit": ROUGE, "hist": Color(0.75, 0.62, 0.95), "tech": BLEU, "info": GRIS}

var _message := ""
var _toutes := false              ## recherche : toutes les technologies
var _inscription := {}            ## compétition : {ev, car, pil, prep}
var _progres: ProgressBar
var _horloge: Array[Button] = []


## `projet` : la carrière de constructeur à part (ConstructeurBE) ; sinon la marque de la partie.
static func ouvrir(p_car: Carriere, page := 0, projet: EntrepriseBE = null) -> EcranMarque:
	var p := EcranMarque.new()
	p._preparer(p_car, str((projet if projet else p_car.marque).G.co), [["Quartier général", p._avec_mots.bind(p._qg)], ["Ma gamme", p._avec_mots.bind(p._gamme)], ["Recherche", p._recherche], ["Usine et banque", p._avec_mots.bind(p._usine)], ["Marché", p._avec_mots.bind(p._marche)], ["Marketing", p._avec_mots.bind(p._marketing)], ["Compétition", p._avec_mots.bind(p._competition)]], projet)
	p._barre()
	if page > 0:
		p._onglets.current_tab = page
	Interface.ouvrir(p)
	p.actualiser()
	return p


# ═══════════ Le temps ═══════════

func _barre() -> void:
	_pied.alignment = BoxContainer.ALIGNMENT_BEGIN
	for x: Array in [[0, "II", "Pause"], [1, "▶", "Vitesse normale"], [2, "▶▶", "Vitesse ×2"], [4, "▶▶▶", "Vitesse ×4"]]:
		var v := int(x[0])
		var b := bouton_pied(x[1], func() -> void:
			e.G.spd = float(v)
			_maj_barre())
		b.custom_minimum_size.x = 56.0
		b.tooltip_text = x[2]
		b.toggle_mode = true
		b.set_meta("vitesse", v)
		_horloge.append(b)
	_progres = ProgressBar.new()
	_progres.max_value = 1.0
	_progres.show_percentage = false
	_progres.custom_minimum_size = Vector2(60, 10)
	_progres.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progres.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pied.add_child(_progres)
	bouton_pied("Trimestre suivant", func() -> void: avancer(1), true)
	bouton_pied("Un an", func() -> void: avancer(4))
	bouton_pied("Prochain événement", prochain_evenement).tooltip_text = "Passe les trimestres (cinq ans au plus) et s'arrête dès qu'il y a une décision, une baisse des ventes, un concurrent devant, une usine pleine, un modèle qui sort ou s'en va, ou un manque d'argent."
	bouton_pied("Menu principal" if e.a_part() else "Retour en ville", fermer)
	zone_aide(1)


func _maj_barre() -> void:
	var G := e.G
	for b in _horloge:
		b.set_pressed_no_signal(int(G.spd) == int(b.get_meta("vitesse")))
		b.disabled = G.over
	_lbl_sous_titre.text = "%s %d   ·   Trésorerie %s   ·   Dette %s   ·   Réputation %s/100   ·   %s, %s voitures par an" % [EntrepriseBE.TRIMESTRES[int(G.q)], int(G.y), e.argent(G.cash), e.argent(G.debt), n(G.rep), OutilsBE.table("FAC")[int(G.fac)][0], n(EntrepriseBE.capacite(int(G.fac)))]
	_lbl_sous_titre.visible = true
	_lbl_sous_titre.add_theme_color_override("font_color", ROUGE if float(G.cash) < 0.0 else Color(1, 1, 1, 0.75))
	_progres.value = float(G.qt) / DUREE


func actualiser() -> void:
	_maj_barre()
	rafraichir()


func _a_l_ouverture() -> void:
	super()
	if is_inside_tree() and e:
		actualiser()
		_reselectionner.call_deferred()
		_suite.call_deferred()


## Le temps passe en direct, sauf quand une autre fenêtre attend une réponse.
func _process(delta: float) -> void:
	super(delta)
	if e == null or e.G.is_empty() or Interface.panneau_actif() != self or e.G.over or float(e.G.spd) <= 0.0:
		return
	e.G.qt = float(e.G.qt) + minf(delta, 0.25) * float(e.G.spd)
	_progres.value = float(e.G.qt) / DUREE
	if float(e.G.qt) >= DUREE:
		avancer(1)


## Avance de `k` trimestres ; s'arrête à une course à voir, une décision à prendre ou une nouvelle grave (js/22 advance).
func avancer(k: int) -> void:
	var G := e.G
	_arret = {}
	_reprendre_ici = null
	G.qt = 0.0
	for i in k:
		if G.over:
			break
		var avant: Variant = (G.news as Array)[0]
		e.trimestre()
		if not (CompetitionBE.etat(e).show as Array).is_empty() or not MarketingBE.decision(e).is_empty() or not (G.get("pendingNews", []) as Array).is_empty():
			break
		var grave := false
		for x: Dictionary in G.news:
			if is_same(x, avant):
				break
			grave = grave or x.k == "crit"
		if grave:
			break
	e.enregistrer()
	actualiser()
	_suite()


var _arret := {}                  ## pourquoi le temps s'est arrêté (ProchainEvenementBE), montré en haut du quartier général jusqu'au trimestre suivant

var _reprendre_ici: Control

func prochain_evenement() -> void:
	if e.G.over:
		return
	if int(e.G.negQ) > 0:             # déjà à découvert : un trimestre de plus peut être le dernier
		confirmer("Votre trésorerie est négative : si elle l'est encore au prochain trimestre, c'est la faillite. Continuer quand même ?", "Continuer", _passer)
		return
	_passer()


func _passer() -> void:
	e.G.qt = 0.0
	_arret = ProchainEvenementBE.avancer(e)
	e.enregistrer()
	_maj_barre()
	var choisi := get_viewport().gui_get_focus_owner()
	_reprendre_ici = choisi if choisi and _pied.is_ancestor_of(choisi) else null      # clavier, manette : on peut appuyer encore
	choisir_onglet(0)
	remplir(0)
	(_onglets.get_tab_control(0) as ScrollContainer).scroll_vertical = 0
	_reselectionner()
	_suite()


## La sélection revient au bouton du pied, même après la fenêtre qu'un évènement a ouverte.
func _reselectionner() -> void:
	if _reprendre_ici and is_instance_valid(_reprendre_ici) and _reprendre_ici.is_visible_in_tree():
		_reprendre_ici.grab_focus()


## Fenêtres en attente, l'une après l'autre : journal d'un lancement, course, décision.
func _suite() -> void:
	if not is_inside_tree() or Interface.panneau_actif() != self:
		return
	var G := e.G
	while not (G.get("pendingNews", []) as Array).is_empty():
		var m := e.modele((G.pendingNews as Array).pop_front())
		if m.get("press") != null:
			LancementBE.ouvrir(self, m)      # la présentation, puis le journal
			return
	var show: Array = CompetitionBE.etat(e).show
	if not show.is_empty():
		course(show.pop_front())
		return
	var d := MarketingBE.decision(e)
	if not d.is_empty():
		_decision(d)


func _decision(d: Dictionary) -> void:
	var p := Panneau.creer(d.t, "%s %d · le temps est en pause" % [EntrepriseBE.TRIMESTRES[int(e.G.q)], int(e.G.y)], 820.0, 470.0)
	p.fermeture_echap = false
	p.texte(p.corps(), d.d)
	for i in (d.opts as Array).size():
		var choix := i
		p.carte(p.corps(), d.opts[i].l, d.opts[i].s, [], [["Choisir : " + str(d.opts[i].l), func() -> void:
			MarketingBE.decider(e, choix)
			p.fermer()]])
	Interface.ouvrir(p)


# ═══════════ Quartier général ═══════════

## Page suivante d'un bouton « Voir… ».
func _vers(i: int) -> Callable:
	return func() -> void: choisir_onglet(i)


## À faire maintenant (js/22 todo, 29 rivTodo, 30 compTodo, 31 mkTodo) : [{t, d, b?: [texte, action]}].
func a_faire() -> Array:
	var G := e.G
	var t := []
	if G.over:
		return t
	var prod := e.en_vente()
	var dev := (G.models as Array).filter(func(m: Dictionary) -> bool: return m.st == "dev")
	var etapes: Array = OutilsBE.table("STEPS")
	if G.get("wiz") != null:
		var k := int(G.wiz.max)
		t.append({"t": "Terminer la conception de « %s »" % e.S.name, "d": "Étape %d sur %d : %s." % [k + 1, etapes.size(), str(etapes[k][1]).to_lower()], "b": ["Reprendre la conception", reprendre]})
	elif (G.models as Array).is_empty():
		t.append({"t": "Concevoir votre première voiture", "d": "Vous allez passer par %d étapes : %s. Chaque étape se valide avant la suivante." % [etapes.size(), ", ".join(etapes.map(func(x: Array) -> String: return str(x[1]).to_lower()))], "b": ["Concevoir ma première voiture", nouvelle_voiture]})
	if not dev.is_empty() and prod.is_empty():
		t.append({"t": "%s est en développement" % dev[0].name, "d": "Encore %d trimestre%s avant la sortie. « Trimestre suivant », en bas, fait avancer le temps." % [int(dev[0].devLeft), "s" if int(dev[0].devLeft) > 1 else ""]})
	if prod.any(func(m: Dictionary) -> bool: return m.last != null and m.last.lim):
		if G.build != null:
			var reste := int(G.build.left)
			t.append({"t": "Votre usine s'agrandit", "d": "Elle tourne à plein : la nouvelle sera prête dans %d trimestre%s. En attendant, vous pouvez augmenter vos prix." % [reste, "s" if reste > 1 else ""], "b": ["Voir ma gamme", _vers(1)]})
		elif int(G.fac) + 1 >= (OutilsBE.table("FAC") as Array).size():
			t.append({"t": "Votre usine tourne à plein", "d": "C'est déjà la plus grande : augmentez vos prix, des clients repartent sans voiture.", "b": ["Voir ma gamme", _vers(1)]})
		else:
			t.append({"t": "Votre usine tourne à plein", "d": "Des clients repartent sans voiture : agrandissez l'usine ou augmentez vos prix.", "b": ["Voir l'usine", _vers(3)]})
	if not prod.is_empty() and prod.all(func(m: Dictionary) -> bool: return m.last != null and float(m.last.u) == 0.0):
		t.append({"t": "Aucune vente ce trimestre", "d": "Votre prix est peut-être trop élevé, ou la voiture n'attire aucune clientèle. Comparez-la aux attentes dans la page Marché.", "b": ["Voir le marché", _vers(4)]})
	if (G.resL as Array).size() < e.places_recherche() and not (G.models as Array).is_empty():
		var nb := (OutilsBE.table("TECHS") as Array).filter(func(x: Array) -> bool: return float(x[3]) <= float(G.y) and not e.a_tech(x[0])).size()
		if nb > 0:
			var s := "s" if nb > 1 else ""
			t.append({"t": "Aucune recherche en cours" if (G.resL as Array).is_empty() else "Un laboratoire est libre", "d": "%d technologie%s disponible%s à étudier." % [nb, s, s], "b": ["Choisir une recherche", _vers(2)]})
	var ev := CompetitionBE.a_faire(e)
	if not ev.is_empty():
		t.append({"t": "%s : le %s" % [ev.n, ev.date], "d": "Une victoire fait vendre. Vous pouvez encore engager une voiture avant la fin du trimestre.", "b": ["Voir la compétition", _vers(6)]})
	var riv := RivauxBE.a_faire(e)
	if not riv.is_empty():
		riv.b = ["Voir les concurrents", _vers(4)]
		t.append(riv)
	if not prod.is_empty():
		var m := MarketingBE.etat(e)
		if float(m.N) < 25.0:
			t.append({"t": "Votre marque est peu connue", "d": "Notoriété %s sur 100 : une publicité ou un salon ferait venir plus de clients (facultatif)." % n(m.N), "b": ["Voir le marketing", _vers(5)]})
		if float(m.get("loss", 0.0)) > 0.1:
			t.append({"t": "Votre réseau de vente est trop petit", "d": "Environ %s %% de la demande est perdue faute de points de vente." % n(float(m.loss) * 100.0), "b": ["Agrandir le réseau", _vers(5)]})
		for s: Dictionary in MarketingBE.salons_ouverts(e):
			if not MarketingBE.salon_fait(e, s):
				t.append({"t": "%s ouvre ce trimestre" % s.n, "d": "Vous pouvez y présenter l'un de vos modèles (facultatif).", "b": ["Voir les salons", _vers(5)]})
				break
	if t.is_empty():
		t.append({"t": "Tout roule", "d": "Passez au trimestre suivant, ou préparez un nouveau modèle pour suivre les attentes des clients."})
	return t


func nouvelle_voiture() -> void:
	var f := func() -> void:
		if dessin().is_empty():
			e.proposer()
			reprendre()
		else:
			_choisir_depart()
	if e.G.get("wiz") != null:
		confirmer("Une conception est déjà en cours. La remplacer par une nouvelle voiture ?", "Remplacer", f)
	else:
		f.call()


## La voiture dessinée au bureau d'études libre avant la fondation, tant qu'elle n'a pas servi ; {} sinon, et dans une partie de constructeur seule.
func dessin() -> Dictionary:
	if e != car.marque or bool(e.G.get("dessin_repris", false)) or not car.voiture_dessinee():
		return {}
	return car.c.libre.S


func _choisir_depart() -> void:
	var p := Panneau.creer("Votre nouvelle voiture", "", 760.0, 360.0)
	p.carte(p.corps(), "Partir de « %s »" % dessin().get("name", "votre dessin"), "La voiture que vous avez dessinée au centre technique. Ce que votre marque ne sait pas encore fabriquer est remplacé, et la liste vous est donnée. Tout reste modifiable.", [],
		[["Partir de mon dessin", func() -> void:
			p.fermer()
			var l := e.concevoir_dessin(dessin())
			reprendre()
			montrer_remplacements(l)]], VERT)
	p.carte(p.corps(), "Partir d'une page blanche", "Votre dessin reste au centre technique : il pourra servir pour une autre voiture.", [], [["Page blanche", func() -> void:
		p.fermer()
		e.proposer()
		reprendre()]])
	p.bouton_pied("Annuler", p.fermer, true)
	Interface.ouvrir(p)


func montrer_remplacements(l: Array) -> void:
	var p := Panneau.creer("Votre dessin est repris", "« %s »" % e.S.name, 820.0, 520.0)
	if l.is_empty():
		p.texte(p.corps(), "Rien n'a dû être remplacé : votre marque sait déjà tout fabriquer.")
	else:
		p.texte(p.corps(), "Remplacé, faute de savoir le fabriquer pour l'instant (la recherche le débloquera) :\n• " + "\n• ".join(l))
	p.bouton_pied("Au bureau d'études", p.fermer, true)
	Interface.ouvrir(p)


func reprendre() -> void:
	EcranConception.ouvrir(car, e)


func _dernier_trimestre(o: Container) -> void:
	if not e.G.has("lastQ"):
		return
	var q: Dictionary = e.G.lastQ
	var d := "dont usine %s" % e.argent(-float(q.upk))
	if float(q.get("frais", 0.0)) > 0.5:
		d += " · frais de la marque %s" % e.argent(-float(q.frais))
	if float(q.int) > 0.5:
		d += " · intérêts %s" % e.argent(-float(q.int))
	if q.get("mk") != null and float(q.mk.total) > 0.0:
		d += " · marketing %s" % e.argent(-float(q.mk.total))
	titre_section(o, "Le trimestre écoulé")
	tuiles(o, [["Voitures vendues", n(q.units), "capacité %s par trimestre" % n(float(q.cap) / 4.0)], ["Chiffre d'affaires", e.argent(q.rev)], ["Résultat", e.argent(q.profit), d, VERT if float(q.profit) >= 0.0 else ROUGE],
		["Réputation", n(e.G.rep) + " / 100", "Marque recherchée" if float(e.G.rep) >= 60.0 else ("Marque connue" if float(e.G.rep) >= 40.0 else "Marque peu connue")]])


func _qg(o: Container) -> void:
	var G := e.G
	if not _arret.is_empty() and not G.over:
		var n_ := int(_arret.n)
		carte(o, "Arrêt : %s" % _arret.t, "%s%s\n%d trimestre%s passé%s." % [_arret.d, "\nAussi : %s." % " ; ".join(_arret.aussi) if not (_arret.aussi as Array).is_empty() else "", n_, "s" if n_ > 1 else "", "s" if n_ > 1 else ""], [], [], ORANGE)
	if G.over and e.a_part():
		carte_boutons(o, "Faillite %s" % OutilsBE.de(str(G.co)), "La trésorerie est restée négative deux trimestres de suite : la société est liquidée.", [], [["Fonder une nouvelle entreprise", func() -> void:
			fermer()
			ConstructeurBE.fondation(car)]], ROUGE)
	elif G.over:
		carte_boutons(o, "Faillite %s" % OutilsBE.de(str(G.co)), "La trésorerie est restée négative deux trimestres de suite : la société est liquidée. Vous pourrez fonder une nouvelle marque quand vous remplirez de nouveau les conditions.", [], [["Tourner la page", func() -> void:
			confirmer("Clore définitivement %s ? Son histoire ne sera plus consultable." % G.co, "Clore la société", func() -> void:
				fermer()
				car.clore_marque())]], ROUGE)
	else:
		titre_section(o, "À faire maintenant")
		for x: Dictionary in a_faire():
			carte_boutons(o, x.t, x.d, [], [x.b] if x.has("b") else [], ORANGE)
	if not (G.models as Array).is_empty():
		_dernier_trimestre(o)
		var cl := RivauxBE.classement(e)
		for r: Dictionary in cl.rows:
			if r.has("me") and not e.en_vente().is_empty():
				note(o, "Votre rang : %s constructeur sur %d." % [RivauxBE.rang(int(r.rank)), (cl.rows as Array).size()], Color.WHITE)
	if not G.over and G.get("wiz") == null and not (G.models as Array).is_empty():
		carte_boutons(o, "Bureau d'études", "Concevoir un modèle, étape par étape.", [], [["Nouvelle voiture", nouvelle_voiture]])
	if e == car.marque and PaieFondateur.versee(car):
		carte(o, "Ce que la marque vous verse", "", PaieFondateur.lignes(car), [], GRIS)
	titre_section(o, "Actualités")
	for x: Dictionary in (G.news as Array).slice(0, 8):
		_nouvelle(o, x)


func _nouvelle(o: Container, x: Dictionary) -> void:
	carte(o, x.t, "%s %d · %s" % [EntrepriseBE.TRIMESTRES[int(x.q)], int(x.y), x.d], [], [], COULEURS_NEWS.get(x.k, GRIS))


# ═══════════ Ma gamme ═══════════

func _gamme(o: Container) -> void:
	if (e.G.models as Array).is_empty():
		carte_boutons(o, "Aucun modèle", "Votre première voiture se conçoit au bureau d'études.", [], [["Concevoir une voiture", nouvelle_voiture if e.G.get("wiz") == null else reprendre]])
		return
	_dernier_trimestre(o)
	titre_section(o, "Modèles")
	note(o, "Prix en %s de %d. « Créer une évolution » repart de ce modèle pour en concevoir le successeur." % [EntrepriseBE.nom_monnaie(float(e.G.y)), int(e.G.y)])
	var l: Array = (e.G.models as Array).duplicate()
	l.reverse()
	for m: Dictionary in l:
		var mt: Dictionary = m.met
		var etat_ := "Développement · %d trim." % int(m.devLeft) if m.st == "dev" else ("En production" if m.st == "prod" else "Arrêté")
		var li := [["Prix de vente", e.prix(m.price)], ["Vendues depuis %d" % int(m.y), n(m.sold)]]
		if m.last != null:
			var q: Dictionary = m.last
			li.append(["Demande", "%s par an" % n(float(q.dem) * 4.0, -1)])
			li.append(["Vendues ce trimestre", n(q.u) + (" (usine pleine)" if q.lim else "")])
			if float(q.u) > 0.0:
				var cu := float(q.uc) + float(q.war)
				li.append(["Coût unitaire · marge", "%s · %s %%" % [e.prix(cu), n((float(m.price) - cu) / float(m.price) * 100.0)]])
		if m.get("press") != null:
			li.append(["Presse", "%s/20" % n(m.press.avg, 1)])
		var bt := []
		if m.st != "stop":
			for x: Array in [["Prix −5 %", 0.95], ["Prix −1 %", 0.99], ["Prix +1 %", 1.01], ["Prix +5 %", 1.05]]:
				bt.append([x[0], func() -> void:
					m.price = maxf(100.0, OutilsBE.rond(float(m.price) * float(x[1])))
					rafraichir()])
		bt.append(["Créer une évolution", func() -> void:
			var f := func() -> void:
				e.concevoir(m)
				reprendre()
			if e.G.get("wiz") != null:
				confirmer("Une conception est déjà en cours. La remplacer ?", "Remplacer", f)
			else:
				f.call()])
		if m.get("press") != null:
			bt.append(["Lire le journal", func() -> void: journal(m)])
		if m.st == "prod":
			bt.append(["Arrêter", func() -> void: confirmer("Arrêter définitivement la production de %s ?" % m.name, "Arrêter la production", func() -> void:
				e.arreter(m)
				actualiser())])
		var v := carte_boutons(o, "%s · %s" % [m.name, etat_], "%s ch · %s km/h · %s · %s l/100 km" % [n(mt.P), n(mt.v), str(OutilsBE.t("BODY", mt.body).n).to_lower(), n(mt.mix, 1)], li, bt, VERT if m.st == "prod" else (BLEU if m.st == "dev" else GRIS))
		var d := DessinVoitureBE.new()
		d.custom_minimum_size = Vector2(0, 120)
		d.montrer(m.snap)
		v.add_child(d)
		v.move_child(d, 1)
		if m.st != "stop":
			saisie_prix(v, float(m.price), func(x: float) -> void:
				m.price = x
				rafraichir())


# ═══════════ Recherche ═══════════

func _recherche(o: Container) -> void:
	var G := e.G
	var y := e.date()
	var pl := e.places_recherche()
	var labos: Array = OutilsBE.table("LAB")
	titre_section(o, "%s · %d recherche%s en cours sur %d" % [labos[int(G.lab)][0], (G.resL as Array).size(), "s" if (G.resL as Array).size() > 1 else "", pl])
	for r: Dictionary in G.resL:
		var c := carte_prete(o, OutilsBE.t("TECH", r.id).n, "encore %d trimestre%s" % [int(r.left), "s" if int(r.left) > 1 else ""], [], [], BLEU)
		jauge(c.get_child(0) as Container, 1.0 - float(r.left) / float(r.tot))
	if _message != "":
		note(o, _message, ORANGE)
		_message = ""
	if G.get("labBuild") != null:
		note(o, "Construction en cours : %s (%d recherches en même temps), ouverture dans %d trimestre%s." % [labos[int(G.labBuild.l)][0], int(labos[int(G.labBuild.l)][1]), int(G.labBuild.left), "s" if int(G.labBuild.left) > 1 else ""])
	elif int(G.lab) + 1 < labos.size():
		var nl := int(G.lab) + 1
		carte_boutons(o, "Agrandir : %s" % labos[nl][0], "%d recherches en même temps · %s · 2 trimestres." % [int(labos[nl][1]), e.argent(EntrepriseBE.cout_labo(nl, y))], [], [["Agrandir le laboratoire", func() -> void:
			_message = e.agrandir_labo()
			actualiser(), not G.over]])
	boutons_ligne(o, [["Disponibles et à venir", func() -> void:
		_toutes = false
		rafraichir(), true, not _toutes], ["Toutes", func() -> void:
		_toutes = true
		rafraichir(), true, _toutes]])
	note(o, "%d technologies acquises sur %d. Une technologie s'étudie à partir de son année d'invention ; plus on attend, moins elle coûte." % [(G.techs as Array).size(), (OutilsBE.table("TECHS") as Array).size()])
	for dom: Array in OutilsBE.table("DOMS"):
		var l: Array = (OutilsBE.table("TECH") as Dictionary).values().filter(func(t: Dictionary) -> bool: return t.dom == dom[0] and (_toutes or (not e.a_tech(t.id) and float(t.y) <= float(G.y) + 12.0)))
		if l.is_empty():
			continue
		OutilsBE.trier(l, func(a: Dictionary, b: Dictionary) -> float: return float(a.y) - float(b.y))
		var sens_ := bloc(o, dom[1])
		for t: Dictionary in l:
			var id := str(t.id)
			var deblo := ", ".join((t.u as Array).map(func(u: Array) -> String: return ConceptionBE.nom_choix(u[0], u[1])).filter(func(s: String) -> bool: return s != ""))
			var d := "Débloque : %s." % deblo if deblo != "" else str(t.d)
			var sens := MotsReglagesBE.debloque(t.u)      # un débutant ne sait pas ce qu'il achète : le mot du métier, expliqué
			var plus := (str(t.d) if deblo != "" else "") + ("\n" + sens if sens != "" else "")
			var ca: Control
			if e.a_tech(id):
				ca = carte_boutons(o, "%s · %d" % [t.n, int(t.y)], d, [["Acquise", ""]], [], VERT)
			elif (G.resL as Array).any(func(r: Dictionary) -> bool: return r.id == id):
				ca = carte_boutons(o, "%s · %d" % [t.n, int(t.y)], d, [["En cours", ""]], [], BLEU)
			elif float(t.y) > float(G.y):
				ca = carte_boutons(o, "%s" % t.n, d, [["Inventée en %d" % int(t.y), ""]], [], GRIS)
				sens_.call(ca.get_parent())           # pas encore possible : à lire, pas à choisir
			else:
				ca = carte_boutons(o, "%s · %d" % [t.n, int(t.y)], d, [], [["Rechercher · %s · %d trim." % [e.argent(EntrepriseBE.cout_recherche(t, y)), EntrepriseBE.duree_recherche(t, y)], func() -> void:
					_message = e.rechercher(id)
					actualiser(), (G.resL as Array).size() < pl and not G.over]])
			if plus.strip_edges() != "":
				sens_.call(note(ca, plus.strip_edges()))


# ═══════════ Usine et banque ═══════════

func _usine(o: Container) -> void:
	var G := e.G
	var y := e.date()
	var usines: Array = OutilsBE.table("FAC")
	var f := int(G.fac)
	var q: Dictionary = G.get("lastQ", {})
	var u := float(q.units) * 4.0 / float(q.cap) if not q.is_empty() and float(q.cap) > 0.0 else 0.0
	var v := carte_boutons(o, "%s · %s voitures par an" % [usines[f][0], n(usines[f][1])], "Charges fixes %s par an. Utilisée à %s %% au dernier trimestre." % [e.argent(MarcheDurBE.charges(e, f, y)), n(u * 100.0)], [], [])
	jauge(v, u, ORANGE if u > 0.95 else BLEU)
	if _message != "":
		note(o, _message, ORANGE)
		_message = ""
	if G.build != null:
		note(o, "Construction en cours : %s, mise en service dans %d trimestre%s." % [usines[int(G.build.l)][0], int(G.build.left), "s" if int(G.build.left) > 1 else ""])
	elif f + 1 < usines.size():
		carte_boutons(o, "Agrandir : %s" % usines[f + 1][0], "%s voitures par an · 3 trimestres de travaux." % n(usines[f + 1][1]), [["Investissement", e.argent(EntrepriseBE.cout_usine(f + 1, y))], ["Charges fixes", "%s par an" % e.argent(MarcheDurBE.charges(e, f + 1, y))]], [["Construire", func() -> void:
			_message = e.agrandir_usine()
			actualiser(), not G.over]])
	else:
		note(o, "Capacité maximale atteinte.")
	var pas := e.pas_pret()
	var rendu := minf(float(G.debt), pas)
	carte_boutons(o, "Banque", "Intérêts : 6 % par an. Si la trésorerie passe sous zéro, la banque comble automatiquement dans la limite du plafond.", [["Dette", e.argent(G.debt)], ["Plafond", e.argent(e.plafond_pret())]],
		[["Emprunter %s" % e.argent(pas), func() -> void:
			e.emprunter()
			actualiser(), float(G.debt) + pas <= e.plafond_pret() and not G.over], ["Rembourser %s" % e.argent(rendu), func() -> void:
			e.rembourser()
			actualiser(), float(G.debt) > 0.5 and float(G.cash) >= rendu]])
	if not (G.hist as Array).is_empty():
		titre_section(o, "Voitures vendues par an")
		o.add_child(GrapheBE.barres((G.hist as Array).slice(-24).map(func(h: Dictionary) -> Array: return [int(h.y), float(h.units)]), BLEU))
		var l: Array = (G.hist as Array).slice(-8)
		l.reverse()
		tableau(o, ["Année", "Ventes", "Chiffre d'affaires", "Résultat", "Trésorerie", "Réputation"], l.map(func(h: Dictionary) -> Array:
			return [str(int(h.y)), n(h.units), EntrepriseBE.montant(h.rev, h.y), [EntrepriseBE.montant(h.profit, h.y), ROUGE if float(h.profit) < 0.0 else VERT], EntrepriseBE.montant(h.cash, h.y), n(h.rep)]))


# ═══════════ Marché ═══════════

static func _attentes(s: Dictionary, y: float) -> String:
	var w := (s.w as Dictionary).duplicate()
	if w.has("eco"):
		w.eco = float(w.eco) * EntrepriseBE.val("ECO_IMP", y)
	if w.has("saf"):
		w.saf = float(w.saf) * EntrepriseBE.val("SAF_IMP", y)
	w.prix = float(s.el) * 0.35
	var noms := {"P": "puissance", "V": "vitesse", "comf": "confort", "rel": "fiabilité", "eco": "sobriété", "saf": "sécurité", "pract": "habitabilité", "hand": "tenue de route", "prest": "prestige", "off": "franchissement", "prix": "prix"}
	var l := OutilsBE.trier(w.keys(), func(a: String, b: String) -> float: return float(w[b]) - float(w[a]))
	return ", ".join(l.slice(0, 3).map(func(k: String) -> String: return noms[k]))


func _marche(o: Container) -> void:
	var G := e.G
	var y := e.date()
	var vol := EntrepriseBE.volume(y)
	var parts := EntrepriseBE.parts_segments(y)
	titre_section(o, "Le marché en %d" % int(G.y))
	tuiles(o, [["Voitures neuves par an", n(vol, -2), "marché perturbé cette année" if (OutilsBE.table("SHOCK") as Dictionary).has(str(int(G.y))) else ""], ["Concurrents", n(EntrepriseBE.val("NCOMP", y)), "marques en activité, dont %d constructeurs connus" % RivauxBE.vivants(e).size()],
		["Voiture populaire", e.argent(EntrepriseBE.prix_repere(y)), "prix moyen, en %s" % EntrepriseBE.nom_monnaie(y)], ["Votre part", n(float(G.lastQ.units) * 4.0 / vol * 100.0, 2) + " %" if G.has("lastQ") else "—", "au dernier trimestre"]])
	var perdu := 1.0 - MarcheDurBE.reste(e, float(G.lastQ.units) * 4.0 / vol) if G.has("lastQ") else 0.0
	if perdu >= 0.01:
		note(o, "Vos concurrents réagissent à votre taille : environ %s %% de clients en moins." % n(perdu * 100.0), ORANGE)
	var clients := bloc(o, "Ce que les clients attendent")
	note(o, "Voiture moyenne de chaque clientèle en %d : faites mieux pour l'attirer." % int(G.y))
	var li := []
	var segs: Array = OutilsBE.table("SEGS")
	for i in segs.size():
		var s: Dictionary = segs[i]
		li.append(["%s : %s" % [s.n, _attentes(s, y)], n(float(parts[i]) * 100.0) + " %", n(EntrepriseBE.repere("P", y) * float(s.sp)) + " ch", n(EntrepriseBE.repere("V", y) * float(s.sv), -1) + " km/h", e.argent(EntrepriseBE.prix_repere(y, s))])
	tableau(o, ["Clientèle et ce qui compte", "Part du marché", "Puissance", "Vitesse maxi", "Prix moyen"], li)
	clients.call(note(o, "Les trois qualités citées sont celles qui pèsent le plus dans le choix de chaque clientèle. Puissance, vitesse et prix sont ceux de sa voiture moyenne ; ces attentes montent chaque année."))
	_concurrents(o)
	var regles := bloc(o, "Réglementation")
	var regs: Array = (OutilsBE.table("REGS") as Array).filter(func(r: Dictionary) -> bool: return float(r.ya) >= float(G.y))
	if regs.is_empty():
		note(o, "Toutes les normes connues sont en vigueur.")
	for r: Dictionary in regs:
		var ca := carte(o, r.n, "Exigé : %s. %s" % [r.need, "Pour toutes les voitures vendues à partir de %d." % int(r.y) if int(r.y) == int(r.ya) else "Nouveaux modèles à partir de %d, toutes les voitures vendues à partir de %d." % [int(r.y), int(r.ya)]], [], [], ORANGE)
		if float(r.y) > float(G.y) + 3.0:            # bientôt : il faut y penser pour la prochaine voiture ; plus tard : dans les détails
			regles.call(ca)
	if not regs.is_empty() and regs.all(func(r: Dictionary) -> bool: return float(r.y) > float(G.y) + 3.0):
		note(o, "Rien de nouveau dans les trois ans ; la prochaine en %d." % int((regs[0] as Dictionary).y))
	var nt: Array = (OutilsBE.table("TECHS") as Array).filter(func(t: Array) -> bool: return float(t[3]) > float(G.y) and float(t[3]) <= float(G.y) + 10.0).slice(0, 12)
	var inventions := bloc(o, "Inventions à venir")
	if nt.is_empty():
		note(o, "Rien de prévu dans les dix ans.")
	else:
		note(o, "%d dans les dix ans ; la prochaine : %s (%d)." % [nt.size(), nt[0][2], int(nt[0][3])])
		inventions.call(note(o, " · ".join(nt.map(func(t: Array) -> String: return "%s (%d)" % [t[2], int(t[3])]))))


func _concurrents(o: Container) -> void:
	var G := e.G
	var cl := RivauxBE.classement(e)
	var fiches := bloc(o, "Concurrents")
	note(o, "Voitures vendues %s et part du marché." % ("en %d" % (int(G.y) - 1) if cl.last else "depuis janvier %d" % int(G.y)))
	# à l'écran : les premiers, et nous avec nos voisins ; chaque constructeur et ses modèles dans les détails
	var rangs := []
	var mon_rang := 0
	for r: Dictionary in cl.rows:
		if r.has("me"):
			mon_rang = int(r.rank)
	for r: Dictionary in cl.rows:
		if int(r.rank) <= 3 or absi(int(r.rank) - mon_rang) <= 1:
			var c := VERT if r.has("me") else Color(0.93, 0.94, 0.96)
			rangs.append([["%s   %s" % [RivauxBE.rang(int(r.rank)), r.name], c], [n(r.u), c], [n(float(r.share) * 100.0, 0 if float(r.share) >= 0.1 else 1) + " %", c]])
	tableau(o, ["Constructeur", "Voitures", "Part"], rangs)
	fiches.call(note(o, "Part des %s voitures neuves du marché. Les petits constructeurs anonymes se partagent le reste : %s %%." % [n(cl.vol, -2), n(float(cl.others) * 100.0)]))
	for r: Dictionary in cl.rows:
		var moi: bool = r.has("me")
		var sous := "Votre entreprise" if moi else "%s · fondé en %d · %s · réputation %s" % [r.r.cn, int(r.r.y0), OutilsBE.t("RIV_POS", r.r.pos).n, n(r.r.rep)]
		var li := []
		for m: Dictionary in r.models:
			var sg := EntrepriseBE.meilleure_clientele(m, e.date()) if moi else RivauxBE.clientele(m.seg)
			li.append(["%s (%s)" % [m.name, str(sg.n).to_lower()], "%s ch · %s" % [n(m.met.P), e.argent(m.price)]])
		var part := float(r.share)
		fiches.call(carte(o, "%s   %s · %s %%" % [RivauxBE.rang(int(r.rank)), r.name, n(part * 100.0, 0 if part >= 0.1 else 1)], "%s · %s voitures" % [sous, n(r.u)], li, [], VERT if moi else Color(0, 0, 0, 0)))
	var morts: Array = (e.G.riv.dead as Array).slice(-8)
	if not morts.is_empty():
		fiches.call(note(o, "Constructeurs disparus : %s." % ", ".join(morts.map(func(d: Dictionary) -> String: return "%s (%d)" % [d.n, int(d.end)]))))


# ═══════════ Marketing ═══════════

func _marketing(o: Container) -> void:
	var G := e.G
	var m := MarketingBE.etat(e)
	var y := e.date()
	var prod := e.en_vente()
	var b := MarketingBE.budget(e)
	var notoriete := bloc(o, "Notoriété de la marque")
	jauge(o, float(m.N) / 100.0)
	tuiles(o, [["Notoriété", n(m.N) + " / 100", "Marque très connue" if float(m.N) >= 60.0 else ("Marque connue" if float(m.N) >= 35.0 else "Marque peu connue")], ["Effet sur la demande", "× " + n(0.75 + 0.5 * float(m.N) / 100.0, 2), "de × 0,75 (inconnue) à × 1,25 (célèbre)"], ["Réputation", n(G.rep) + " / 100", "qualité perçue de vos voitures"]])
	notoriete.call(note(o, "La notoriété mesure à quel point on connaît votre marque ; la réputation, la qualité qu'on lui prête. Vos ventes, les salons et la publicité la font monter ; elle baisse lentement sans publicité. La publicité est utile mais jamais obligatoire."))
	if _message != "":
		note(o, _message, ORANGE)
		_message = ""
	var pub := bloc(o, "Publicité")
	var segs: Array = OutilsBE.table("SEGS")
	var total := 0.0
	for c: Dictionary in OutilsBE.table("MK_CH"):
		if y < float(c.from):
			continue
		var k := str(c.k)
		var on := OutilsBE.vrai(m.ch, k)
		var pu := MarketingBE.puissance(c, y)
		var touche := []
		for i in segs.size():
			if float(c.reach[i]) * OutilsBE.interp(c.eff, y) >= 0.4:
				touche.append(str(segs[i].n).to_lower())
		if on:
			total += float(c.c) * b
		var v := carte_boutons(o, c.n, "Efficacité %s · %s par trimestre" % ["très forte" if pu >= 3.0 else ("forte" if pu >= 2.0 else ("moyenne" if pu >= 1.2 else "faible")), e.argent(float(c.c) * b)], [],
			[["%s : %s" % ["Arrêter" if on else "Lancer", str(c.n).to_lower()], func() -> void:
				m.ch[k] = not on
				rafraichir(), not G.over]], VERT if on else Color(0, 0, 0, 0))
		pub.call(note(v, "%s Touche surtout : %s." % [c.d, ", ".join(touche) if not touche.is_empty() else "peu de monde"]))
	note(o, "Budget actuel : %s par trimestre." % e.argent(total))
	pub.call(note(o, "Les coûts dépendent de l'époque et de la taille de votre chiffre d'affaires."))
	if not prod.is_empty():
		var cibles := [["Toute la marque", func() -> void:
			m.target = 0
			rafraichir(), true, int(m.target) == 0]]
		for x: Dictionary in prod:
			cibles.append([x.name, func() -> void:
				m.target = int(x.id)
				rafraichir(), true, int(m.target) == int(x.id)])
		var vc := carte_boutons(o, "Cibler un modèle", "", [], cibles)
		pub.call(note(vc, "Un modèle ciblé gagne jusqu'à 15 % de demande auprès des clientèles touchées, mais la notoriété de la marque progresse 20 % moins vite."))
	titre_section(o, "Réseau de concessionnaires")
	var perte := float(m.get("loss", 0.0)) if not prod.is_empty() else 0.0
	tuiles(o, [["Points de vente", n(MarketingBE.points_de_vente(e)), ""], ["Capacité de vente", n(MarketingBE.capacite_reseau(e, y), -1) + " / an", "ventes au-delà : en partie perdues"], ["Entretien", e.argent(MarketingBE.charges_reseau(e, y)) + " / trim.", "charges du réseau"],
		["Ventes perdues", n(perte * 100.0) + " %" if perte > 0.005 else "aucune", "réseau trop petit" if perte > 0.005 else "réseau suffisant", ORANGE if perte > 0.005 else Color.WHITE]])
	var cr := MarketingBE.cout_reseau(e, y)
	if cr > 0.0:
		boutons_ligne(o, [["Passer à %s points de vente · %s" % [n(OutilsBE.table("MK_NET")[int(m.net) + 1]), e.argent(cr)], func() -> void:
			_message = MarketingBE.agrandir_reseau(e)
			actualiser(), not G.over]])
	var salons := bloc(o, "Salons automobiles")
	var ouverts := 0
	for s: Dictionary in OutilsBE.table("MK_SALONS"):
		if int(G.y) < int(s.from):
			continue
		var ouvert := int(s.q) == int(G.q)
		var fait := MarketingBE.salon_fait(e, s)
		var bt := []
		if ouvert and not fait and not G.over:
			for x: Dictionary in prod:
				bt.append(["Présenter %s" % x.name, func() -> void:
					_message = MarketingBE.exposer(e, s.id, x.id)
					actualiser()])
		var vs := carte_boutons(o, s.n, "Stand : %s. %s" % [e.argent(MarketingBE.cout_salon(e, s)), "Présenté cette année." if fait else (("Ouvert ce trimestre." if not prod.is_empty() else "Ouvert ce trimestre : il faut un modèle en vente pour exposer.") if ouvert else "Chaque année en %s." % s.when)], [], bt, VERT if fait else (ORANGE if ouvert else Color(0, 0, 0, 0)))
		salons.call(note(vs, "%s Chaque année en %s." % [s.d, s.when]))
		ouverts += 1 if ouvert else 0
		if not ouvert:                                # fermé : rien à décider ce trimestre
			salons.call(vs.get_parent())
	if ouverts == 0:
		note(o, "Aucun salon ce trimestre.")
	if not (m.log as Array).is_empty():
		var passees := bloc(o, "Décisions récentes")
		for x: Dictionary in m.log:
			passees.call(carte(o, x.t, "%s %d · votre choix : %s." % [EntrepriseBE.TRIMESTRES[int(x.q)], int(x.y), x.c]))


# ═══════════ Compétition ═══════════

static func _resultat(rang: int, abandon: bool) -> String:
	return "Abandon" if abandon else ("1er" if rang == 1 else "%de" % rang)


## Une page, puis les mots du métier qu'on y lit, expliqués.
func _avec_mots(o: Container, page: Callable) -> void:
	page.call(o)
	mots_expliques(o)


func _competition(o: Container) -> void:
	var G := e.G
	var c := CompetitionBE.etat(e)
	var ici := e.trimestre_absolu()
	var pal: Array = c.pal
	titre_section(o, "Compétition")
	note(o, "Engagez une voiture dans une épreuve : la course se court à la date prévue. Une victoire fait parler de la marque et fait vendre le modèle engagé pendant quelques années ; un abandon coûte de l'argent et un peu de crédit. Les épreuves changent avec l'époque.")
	var pod := pal.filter(func(p: Dictionary) -> bool: return not p.dnf and int(p.rank) <= 3).size()
	tuiles(o, [["Engagements", str((c.ent as Dictionary).size()), "épreuves à venir"], ["Victoires", str(pal.filter(func(p: Dictionary) -> bool: return not p.dnf and int(p.rank) == 1).size()), "%d podium%s" % [pod, "s" if pod > 1 else ""]], ["Courses disputées", str(pal.size())]])
	if _message != "":
		note(o, _message, ORANGE)
		_message = ""
	if not _inscription.is_empty():
		_formulaire(o)
	titre_section(o, "Calendrier")
	var evs := CompetitionBE.calendrier(int(G.y))
	if int(G.q) >= 2 or evs.is_empty():
		evs += CompetitionBE.calendrier(int(G.y) + 1)
	if evs.is_empty():
		note(o, "Pas de course cette année : l'époque ne s'y prête pas.")
	for ev: Dictionary in evs:
		var cle := str(ev.key)
		var passe: bool = int(ev.y) * 4 + int(ev.q) < ici or c.done.has(cle)
		var ty := CompetitionBE.genre(ev)
		var inscrit: bool = c.ent.has(cle)
		var etat_ := "Inscrit" if inscrit else ""
		if passe:
			etat_ = "Courue"
			for p: Dictionary in pal:
				if p.ev == ev.n and int(p.y) == int(ev.y):
					etat_ = "Résultat : " + _resultat(int(p.rank), p.dnf)
		var bt := []
		if inscrit:
			bt.append(["Se retirer", func() -> void:
				CompetitionBE.retirer(e, cle)
				_message = "Engagement retiré : la moitié des frais est remboursée."
				actualiser()])
		elif not passe and not G.over:
			bt.append(["S'inscrire", func() -> void:
				_inscription = {"ev": cle, "car": "", "pil": "", "prep": 0}
				(_onglets.get_tab_control(6) as ScrollContainer).scroll_vertical = 0
				rafraichir()])
		carte_boutons(o, "%s · %s%s" % [ev.n, ev.date, " %d" % int(ev.y) if int(ev.y) != int(G.y) else ""], "%s · %s" % [ty.n, ty.prep], [["Engagement", EntrepriseBE.montant(CompetitionBE.droits(ev), ev.y)], ["Prime au vainqueur", EntrepriseBE.montant(CompetitionBE.dotation(ev) * 0.45, ev.y)]] + ([[etat_, ""]] if etat_ != "" else []), bt, VERT if inscrit else (GRIS if passe else Color(0, 0, 0, 0)))
	if not (c.ent as Dictionary).is_empty():
		titre_section(o, "Mes engagements")
		for cle: String in c.ent:
			var en: Dictionary = c.ent[cle]
			var ev := CompetitionBE.epreuve(cle)
			carte(o, str(ev.get("n", cle)), "%s · %s · pilote %s · préparation %s · payé %s" % ["%s %d" % [ev.date, int(ev.y)] if not ev.is_empty() else "", en.name, en.pil.n,
				str(OutilsBE.table("COMP_PREPS")[int(en.prep)][0]).to_lower(), e.argent(en.paid)], [], [], VERT)
	titre_section(o, "Pilotes disponibles")
	tuiles(o, CompetitionBE.pilotes(int(G.y)).map(func(p: Dictionary) -> Array:
		return [p.n, CompetitionBE.niveau_pilote(float(p.t)), "talent %s / 100 · environ %s par course" % [n(float(p.t) * 100.0), e.argent(CompetitionBE.salaire(p, {"y": G.y, "fee": 0.5}))]]))
	note(o, "Un bon pilote coûte cher mais compte : le talent pèse sur le résultat, autant qu'un bon réglage.")
	titre_section(o, "Palmarès")
	if pal.is_empty():
		note(o, "Aucune course disputée pour l'instant.")
	else:
		tableau(o, ["Épreuve", "Date", "Voiture et pilote", "Résultat", "Primes"], pal.slice(0, 20).map(func(p: Dictionary) -> Array:
			return [p.ev, "%s %d" % [EntrepriseBE.TRIMESTRES[int(p.q)], int(p.y)], "%s · %s" % [p.car, p.pil], [("Abandon (%s)" % str(p.why).to_lower()) if p.dnf else "%s sur %d" % [_resultat(int(p.rank), false), int(p.n)], ROUGE if p.dnf else (VERT if int(p.rank) <= 3 else Color.WHITE)], e.argent(p.prize) if float(p.prize) > 0.0 else "—"]))
		if c.get("last") != null:
			boutons_ligne(o, [["Revoir la dernière course", func() -> void: course(c.last)]])


func _formulaire(o: Container) -> void:
	var ins := _inscription
	var ev := CompetitionBE.epreuve(ins.ev)
	if ev.is_empty() or CompetitionBE.etat(e).ent.has(ins.ev) or int(ev.y) * 4 + int(ev.q) < e.trimestre_absolu():
		_inscription = {}
		return
	var ty := CompetitionBE.genre(ev)
	var autos := CompetitionBE.voitures(e)
	var pils := CompetitionBE.pilotes(int(ev.y))
	if autos.is_empty():
		carte_boutons(o, "Inscription : %s" % ev.n, "Aucune voiture engageable : mettez un modèle en vente, ou reprenez une conception pour engager un prototype.", [], [["Annuler l'inscription", func() -> void:
			_inscription = {}
			rafraichir()]], ORANGE)
		return
	if not autos.any(func(x: Dictionary) -> bool: return x.id == ins.car):
		ins.car = autos[0].id
	if not pils.any(func(p: Dictionary) -> bool: return p.n == ins.pil):
		ins.pil = pils[2].n
	var auto: Dictionary = autos.filter(func(x: Dictionary) -> bool: return x.id == ins.car)[0]
	var pil: Dictionary = pils.filter(func(p: Dictionary) -> bool: return p.n == ins.pil)[0]
	var prep := int(ins.prep)
	var noms := {"v": "vitesse maximale", "acc": "accélération", "hand": "tenue de route", "rel": "fiabilité", "mix": "sobriété", "off": "franchissement"}
	var w: Dictionary = ty.w
	var fort := OutilsBE.trier(w.keys(), func(a: String, b: String) -> float: return float(w[b]) - float(w[a])).slice(0, 3).map(func(k: String) -> String: return noms[k])
	var preps: Array = OutilsBE.table("COMP_PREPS")
	var v := carte_boutons(o, "Inscription : %s" % ev.n, "%s · %s. Ce parcours favorise : %s." % [ev.date, ty.n, ", ".join(fort)], [], [], ORANGE)
	var choisir := func(k: String, x: Variant) -> Callable:
		return func() -> void:
			ins[k] = x
			rafraichir()
	note(v, "Voiture")
	boutons_ligne(v, autos.map(func(x: Dictionary) -> Array: return [str(x.name) + (" · préparation %s" % EntrepriseBE.montant(x.cost, ev.y) if x.proto else ""), choisir.call("car", x.id), true, x.id == ins.car]))
	note(v, "Pilote")
	boutons_ligne(v, pils.map(func(p: Dictionary) -> Array: return ["%s · %s · %s" % [p.n, CompetitionBE.niveau_pilote(float(p.t)), EntrepriseBE.montant(CompetitionBE.salaire(p, ev), ev.y)], choisir.call("pil", p.n), true, p.n == ins.pil]))
	note(v, "Préparation")
	var lp := []
	for i in preps.size():
		lp.append(["%s · %s" % [preps[i][0], EntrepriseBE.montant(CompetitionBE.cout_preparation(i, ev), ev.y)], choisir.call("prep", i), true, i == prep])
	boutons_ligne(v, lp)
	var est := CompetitionBE.valeur(auto.met, ty, float(ev.y)) + (0.05 if auto.proto else 0.0) + float(preps[prep][3]) + (float(pil.t) - 0.5) * 0.3
	note(v, "%s. Risque d'abandon estimé : %s %%. Niveau de la voiture : %s." % [preps[prep][1], n(CompetitionBE.risque_abandon(auto.met, ty, prep) * 100.0), "parmi les meilleures" if est >= 0.12 else ("dans le peloton de tête" if est >= 0.04 else ("dans la moyenne" if est >= -0.03 else "en retrait"))])
	var d := CompetitionBE.devis(ev, auto, pil, prep)
	note(v, "Total %s (engagement %s, pilote %s, préparation %s)" % [EntrepriseBE.montant(d.tot, ev.y), EntrepriseBE.montant(d.fee, ev.y), EntrepriseBE.montant(d.sal, ev.y), EntrepriseBE.montant(float(d.prep) + float(d.proto), ev.y)], Color.WHITE)
	boutons_ligne(v, [["Confirmer l'inscription", func() -> void:
		var r := CompetitionBE.engager(e, ins.ev, ins.car, ins.pil, prep)
		_message = r if r != "" else "Inscription enregistrée. La course aura lieu à la date prévue."
		if r == "":
			_inscription = {}
		actualiser()], ["Annuler l'inscription", func() -> void:
		_inscription = {}
		rafraichir()]])


# ═══════════ Fenêtres : journal d'un lancement, résultat d'une course ═══════════

## Essais de la presse au lancement d'un modèle.
func journal(m: Dictionary) -> void:
	JournalBE.ouvrir(self, m)


func course(res: Dictionary) -> void:
	CourseBE.ouvrir(self, res)
