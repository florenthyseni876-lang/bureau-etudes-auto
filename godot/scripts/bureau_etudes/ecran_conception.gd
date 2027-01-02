class_name EcranConception
extends EcranBE
## Conception guidée d'une voiture (portage de js/18-reglages.js, 19 et 22) : sept étapes validées l'une après l'autre. À gauche les
## réglages, à droite le dessin de la voiture ou les courbes du moteur, les chiffres clés et ce qu'il faut corriger. Chaque changement
## recalcule tout le modèle (environ 25 ms).
##
##   EcranConception.ouvrir(car)      (e.concevoir() ou e.concevoir(modele) avant)
##   EcranConception.ouvrir_libre(car)      (sans époque ni marque : voiture au choix, ou mission du Centre technique)

var _maj: Array[Callable] = []    ## mises à jour des réglages de l'étape affichée
var _en_maj := false
var _attente := -1.0
var _voiture: DessinVoitureBE
var _courbes: GrapheBE
var _vue3d: Vue3dBE
var _outils3d: HBoxContainer       ## angle de vue et élément à repérer
var _reperes: OptionButton
var _vue_moteur: VueMoteurBE
var _attente3d := -1.0             ## le moteur en 3D est refait quand les réglages se posent
var _etagement: GrapheBE
var _dessins: VBoxContainer        ## à droite : le dessin de l'étape, ou sa fiche chiffrée
var _fiche: ScrollContainer
var _chiffres: Button
var _cles: Label
var _avis: Label
var _precedent: Button
var _conseiller: Button
var _conseil := ""
var _conseil_recu := {}          ## le dernier conseil, tant que le projet n'a pas changé
const CONSEIL := "Demander un conseil"
const CONSEIL_PRECIS := "Être plus précis"
var _lbl_conseil: Label
var _remarques: ScrollContainer
var _suivant: Button
var _accepte := ""                ## étape validée malgré les points à surveiller
var _prix := 0.0
var _nom: LineEdit


static func ouvrir_libre(p_car: Carriere, hors_partie := false) -> EcranConception:
	if hors_partie:
		return ouvrir(p_car, LibreBE.hors_carriere())
	if not p_car.c.get("libre") is Dictionary:
		p_car.c.libre = {}
	return ouvrir(p_car, LibreBE.new(p_car.c.libre))


static func ouvrir(p_car: Carriere, projet: EntrepriseBE = null) -> EcranConception:
	var p := EcranConception.new()
	var etapes: Array = OutilsBE.table("STEPS")
	if projet and projet.libre:
		etapes = etapes.slice(0, -1)      # pas de mise en vente
	var l := []
	for i in etapes.size():
		var id := str(etapes[i][0])
		l.append([str(etapes[i][1]), (func(o: Container) -> void: p._etape(o, id)) if id != "essais" and id != "vente" else (p._essais if id == "essais" else p._vente)])
	p._preparer(p_car, "Conception", l, projet)
	if p.e.vehicule == null:
		p.e.calculer()
	p._cote()
	p.zone_aide(1 if serre() else 2)
	p._verrouiller()
	p._onglets.current_tab = 0 if p.e.libre else int(p.e.G.wiz.max)
	Interface.ouvrir(p)
	if p._onglets.get_current_tab_control().get_child(0).get_child_count() == 0:      # l'ouverture l'a en général déjà remplie
		p.remplir(p.onglet_courant())
	p._tout()
	return p


func _id() -> String:
	return OutilsBE.table("STEPS")[onglet_courant()][0]


func _cote() -> void:
	var v := _onglets.get_parent()
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 16)
	v.add_child(h)
	v.move_child(h, _onglets.get_index())
	_onglets.reparent(h, false)
	_onglets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_onglets.size_flags_stretch_ratio = 1.6
	_onglets.add_theme_font_size_override("font_size", 14)   # les sept étapes tiennent sans défiler
	var d := VBoxContainer.new()
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.add_theme_constant_override("separation", 8)
	h.add_child(d)
	var colonne := d
	d = VBoxContainer.new()
	d.add_theme_constant_override("separation", 8)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.size_flags_stretch_ratio = 3.0
	colonne.add_child(d)
	_dessins = d
	_voiture = DessinVoitureBE.new()
	var peu := serre()
	_voiture.custom_minimum_size = Vector2(380, 90 if peu else 130)
	d.add_child(_voiture)
	_vue3d = Vue3dBE.new()
	_vue3d.custom_minimum_size = Vector2(380, 110 if peu else 200)
	_vue3d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_barre_3d(d)
	d.add_child(_vue3d)
	_vue_moteur = VueMoteurBE.new(100.0, false)      # au moins ; elle prend la place libre (1280 × 800 : tout juste)
	_vue_moteur.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.add_child(_vue_moteur)
	_courbes = GrapheBE.courbes([], "tr/min", 118.0)
	d.add_child(_courbes)
	_etagement = GrapheBE.courbes([], "km/h", 100.0 if peu else 120.0)
	_etagement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_etagement.lecture = func(v: float) -> String: return FichesEtapeBE.lire_etagement(e.vehicule, v)
	d.add_child(_etagement)
	d = colonne
	_fiche = ScrollContainer.new()
	_fiche.name = "Fiche"
	_fiche.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fiche.size_flags_stretch_ratio = 6.0
	_fiche.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fiche.visible = false
	d.add_child(_fiche)
	_cles = Label.new()
	_cles.add_theme_font_size_override("font_size", 14 if peu else 16)
	d.add_child(_cles)
	var s := ScrollContainer.new()
	_remarques = s
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 44.0 if peu else 66.0
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d.add_child(s)
	var remarques := VBoxContainer.new()
	remarques.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(remarques)
	_lbl_conseil = note(remarques, "")
	_lbl_conseil.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
	_avis = note(remarques, "")
	_chiffres = bouton_pied("Chiffres", func() -> void: _etat())
	_chiffres.toggle_mode = true
	_chiffres.tooltip_text = "Fiche chiffrée de l'étape à la place du dessin : cotes, masses, notes, tableau des valeurs. À la manette, le stick droit la fait défiler tant que ce bouton est choisi."
	_conseiller = bouton_pied(CONSEIL, _demander_conseil)
	_conseiller.visible = _mission()
	_conseiller.tooltip_text = "Le chef de projet essaie les réglages qui comptent et vous dit lequel changer. Redemandez : il donne la valeur et la note. Il ne touche à rien."
	_precedent = bouton_pied("← Précédent", func() -> void: choisir_onglet(onglet_courant() - 1))
	_suivant = bouton_pied("Valider", _valider, true)
	_precedent.visible = not e.libre
	_suivant.visible = not e.libre or _mission()
	bouton_pied("Fermer" if e.libre else "Quartier général", fermer)
	_onglets.tab_changed.connect(func(_i: int) -> void: _tout())


## Au-dessus de la voiture : angle de vue (avec les cotes en vue droite) et élément à mettre en jaune.
func _barre_3d(d: Container) -> void:
	_outils3d = HBoxContainer.new()
	_outils3d.add_theme_constant_override("separation", 8)
	d.add_child(_outils3d)
	var angles := OptionButton.new()
	angles.tooltip_text = "Angle de vue. De profil, de face, d'arrière et de dessus, les cotes sont données en millimètres."
	for k: String in Vue3dBE.ANGLES:
		angles.add_item("Vue : %s" % str(Vue3dBE.ANGLES[k]))
	angles.item_selected.connect(func(i: int) -> void: _vue3d.choisir_vue(Vue3dBE.ANGLES.keys()[i]))
	_reperes = OptionButton.new()
	_reperes.tooltip_text = "Repérer un élément : il passe en jaune sur la voiture."
	_reperes.add_item("Repérer un élément")
	for k: String in Voiture3dBE.ELEMENTS:
		_reperes.add_item(Voiture3dBE.ELEMENTS[k])
	_reperes.item_selected.connect(func(i: int) -> void: _vue3d.reperer("" if i == 0 else str(Voiture3dBE.ELEMENTS.keys()[i - 1])))
	for ob: OptionButton in [angles, _reperes]:
		ob.fit_to_longest_item = false
		ob.clip_text = true
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_outils3d.add_child(ob)


## Mission du Centre technique en cours sur ce projet ?
func _mission() -> bool:
	return e.libre and not (e as LibreBE).hors_partie and car.c.get("mission") is Dictionary


## Le conseil du chef de projet, d'abord sans chiffres (quel réglage, dans quel sens), puis en entier si on le redemande. Il reste affiché au-dessus des remarques jusqu'au prochain changement.
func _demander_conseil() -> void:
	if not _conseil_recu.is_empty():      # même projet : la valeur et la note, sans tout recalculer
		_conseil = "Conseil : " + str(_conseil_recu.texte)
		_conseiller.text = CONSEIL
		_etat()
		return
	_conseiller.disabled = true
	_conseil = "Le chef de projet étudie votre dossier…"
	_etat()
	var S0 := JSON.stringify(e.S)
	var r: Dictionary = await ConseilBE.chercher(car.c.mission, e.S, self)
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_conseiller.disabled = false
	_conseil = ""
	if not r.is_empty() and JSON.stringify(e.S) == S0:      # sinon le projet a changé entre-temps : il ne vaut plus
		_conseil_recu = r
		_conseil = "Conseil : " + str(r.indice)
		_conseiller.text = CONSEIL_PRECIS if r.indice != r.texte else CONSEIL
	_etat()


## Voitures de base du mode libre, et nom du projet.
func _bases(o: Container) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	o.add_child(h)
	var nom := LineEdit.new()
	nom.max_length = 30
	nom.text = str(e.S.name)
	nom.placeholder_text = "Nom du projet"
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.text_changed.connect(func(t: String) -> void:
		e.S.name = t.strip_edges()
		_titre())
	h.add_child(nom)
	var ob := OptionButton.new()
	ob.fit_to_longest_item = false
	ob.clip_text = true
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.add_item("Repartir d'une voiture de base…")
	var l: Dictionary = OutilsBE.table("PRESETS")
	for k: String in l:
		ob.add_item(l[k].label)
	ob.item_selected.connect(func(i: int) -> void:
		if i == 0:
			return
		(e as LibreBE).charger_base(l.keys()[i - 1])
		_accepte = ""
		_refaire.call_deferred())
	h.add_child(ob)


func _titre_visible() -> String:
	return _lbl_titre.text


func _titre() -> void:
	_lbl_titre.text = ("Mission : %s" % car.c.mission.titre) if _mission() else (("Bureau d'études libre : « %s »" if e.libre else "Conception de « %s »") % e.S.name)


func _verrouiller() -> void:
	for i in pages.size():
		_onglets.set_tab_disabled(i, i > int(e.G.wiz.max))


## Seules les étapes déjà atteintes s'ouvrent (boutons LB/RB compris).
func choisir_onglet(i: int) -> void:
	if i >= 0 and i <= int(e.G.wiz.max):
		super(i)


func _valider() -> void:
	if e.libre:
		if _mission():
			var r := MissionsBE.soumettre(car, e)
			fermer()
			MissionsBE.reponse(car, r)
		return
	var i := onglet_courant()
	if i >= pages.size() - 1:
		_lancer()
		return
	var p := ConceptionBE.problemes(e, _id())
	if not (p.bloque as Array).is_empty():
		return
	if not (p.attention as Array).is_empty() and _accepte != _id():
		_accepte = _id()
		_etat()
		return
	_accepte = ""
	e.G.wiz.max = maxi(int(e.G.wiz.max), i + 1)
	_verrouiller()
	choisir_onglet(i + 1)


# ═══════════ Mises à jour ═══════════

func _process(delta: float) -> void:
	super(delta)
	if _attente >= 0.0:
		_attente -= delta
		if _attente < 0.0:
			_recalculer()
	if _attente3d >= 0.0:
		_attente3d -= delta
		if _attente3d < 0.0:
			_vue_moteur.montrer(e.moteur, true)


## Un réglage a changé.
func _change(k: String, v: Variant, tout_de_suite := true) -> void:
	if _en_maj:
		return
	ConceptionBE.choisir(k, v, e.S)
	_accepte = ""
	_prix = 0.0
	if tout_de_suite:
		_recalculer()
	else:
		_attente = 0.08       # curseur en mouvement : un calcul au plus toutes les 80 ms


func _recalculer() -> void:
	_conseil = ""
	_conseil_recu = {}
	if _conseiller:
		_conseiller.text = CONSEIL
	_attente = -1.0
	e.calculer()
	_tout()


func _tout() -> void:
	_en_maj = true
	for f in _maj:
		f.call()
	_en_maj = false
	_etat()


func _etat() -> void:
	var E := e.moteur
	var C := e.vehicule
	var id := _id()
	_titre()
	_lbl_sous_titre.text = str((OutilsBE.table("STEP_HELP") as Dictionary)[id])
	if _mission():
		var ev := MissionsBE.evaluer(car.c.mission, e)
		_lbl_sous_titre.text = "Note estimée : %s / 20   ·   %s" % [n(ev.note, 1), "   ".join((ev.lignes as Array).map(func(x: Dictionary) -> String: return "%s %s (%s)" % ["✓" if x.ok else "✗", x.texte, x.valeur]))]
	_lbl_conseil.text = _conseil
	_lbl_conseil.visible = _conseil != ""
	# le conseil se lit en entier, sans défilement : le moteur dessiné lui cède sa place
	var petit := 44.0 if serre() else 66.0
	_remarques.custom_minimum_size.y = petit if _conseil == "" else petit + 36.0
	_vue_moteur.vue.custom_minimum_size.y = 100.0 if _conseil == "" else 64.0
	_lbl_sous_titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_sous_titre.visible = true
	_courbes.visible = id == "moteur"
	_vue_moteur.visible = id == "moteur" and not serre()      # sinon la courbe n'aurait plus de place ; le moteur se voit au banc
	if _vue_moteur.visible:
		if _vue_moteur.modele:
			_attente3d = 0.25
		else:
			_vue_moteur.montrer(E, true)
	_voiture.visible = id == "transmission"      # profil avec le moteur et sa place ; ailleurs, la voiture en 3D
	_voiture.moteur_visible = true
	_vue3d.visible = id != "moteur" and id != "transmission"
	_outils3d.visible = _vue3d.visible
	if _vue3d.visible:
		_vue3d.montrer(e.S)
		var l := _vue3d.elements()
		for i in Voiture3dBE.ELEMENTS.size():        # une voiture moderne n'a pas d'ailes séparées, etc.
			_reperes.set_item_disabled(i + 1, not l.has(Voiture3dBE.ELEMENTS.keys()[i]))
	_voiture.montrer(e.S, E, C)
	_etagement.visible = id == "transmission"
	if _etagement.visible:
		montrer_etagement(_etagement, C)
	_chiffres.visible = not id in ["essais", "vente"]
	_fiche.visible = _chiffres.visible and _chiffres.button_pressed
	_dessins.visible = not _fiche.visible
	_cles.visible = not _fiche.visible
	if _fiche.visible:
		_remplir_fiche(id, E, C)
	if id == "moteur":
		_courbes.montrer_courbes([{"nom": "Couple", "unite": "Nm", "couleur": Color(0.45, 0.78, 1.0), "points": E.courbe.map(func(x: Dictionary) -> Array: return [x.rpm, maxf(0.0, x.tq)])},
			{"nom": "Puissance", "unite": "ch", "couleur": Color(1.0, 0.62, 0.25), "points": E.courbe.map(func(x: Dictionary) -> Array: return [x.rpm, maxf(0.0, x.pw)])}], "tr/min")
	var t: Variant = C.temps.get("t100")
	_cles.text = "%s ch à %s tr/min  ·  %s Nm à %s tr/min\nMasse %s kg  ·  %s  ·  %s km/h\n%s l/100 km  ·  coût de fabrication %s" % [n(E.peakP), n(E.peakPrpm), n(E.peakT), n(E.peakTrpm), n(C.mass), "0 à 100 km/h en %s s" % n(t, 1) if t else "n'atteint pas 100 km/h", n(C.vmax), n(C.conso.mix, 1), e.argent(ConceptionBE.cout(e))]
	var p := ConceptionBE.problemes(e, id)
	var bl: Array = p.bloque
	var at: Array = p.attention
	var txt := ""
	if not bl.is_empty():
		txt = "À corriger :\n" if e.libre else "À corriger avant de continuer :\n"
	elif not at.is_empty():
		txt = "Validé malgré :\n" if _accepte == id else "À surveiller :\n" if e.libre else "À surveiller (vous pouvez corriger, ou valider quand même) :\n"
	elif e.libre:
		txt = "✓ Aucun problème détecté."
	else:
		txt = "Dernière étape : lancez le développement." if id == "vente" else "✓ Aucun problème détecté."
	for k: Dictionary in bl + at:
		txt += "• %s : %s\n" % [k.t, k.d]
	var mots := MotsBE.presents(txt, 3)      # les mots du métier lus dans ces remarques
	_avis.text = txt + ("" if mots.is_empty() else "\n" + "\n".join(mots))
	_avis.add_theme_color_override("font_color", ROUGE if not bl.is_empty() else (ORANGE if not at.is_empty() else VERT))
	var i := onglet_courant()
	_precedent.disabled = i == 0
	if e.libre:
		_suivant.text = "Soumettre au chef de projet"
		return
	if id == "vente":
		_suivant.text = "Lancer le développement"
		_suivant.disabled = not _lancable()
		return
	_suivant.disabled = not bl.is_empty()
	_suivant.text = "Valider quand même →" if not at.is_empty() and bl.is_empty() and _accepte != id else "Valider : %s →" % str(OutilsBE.table("STEPS")[i][1]).to_lower()


## Étagement (js/16 gearData) : chaque rapport en trait fin, l'accélération à fond en trait épais.
static func montrer_etagement(g: GrapheBE, C: VehiculeBE) -> void:
	var l := [{"nom": "Régime", "unite": "tr/min", "couleur": Color(0.45, 0.78, 1.0), "points": FichesEtapeBE.dents(C)}]
	for k in C.gears.size():
		l.append({"fond": true, "nom": "" if C.cvt else str(k + 1), "couleur": Color.WHITE, "points": [[0.0, 0.0], [C.vitesse(C.E.limiter, k), C.E.limiter]]})
	g.montrer_courbes(l, "km/h")


## Stick droit : la fiche quand « Chiffres » a le focus, sinon les réglages.
func defiler(pixels: float) -> void:
	if _fiche.visible and _chiffres.has_focus():
		_fiche.scroll_vertical += roundi(pixels)
	else:
		super(pixels)


func _remplir_fiche(id: String, E: MoteurBE, C: VehiculeBE) -> void:
	var y := _fiche.scroll_vertical
	for x: Node in _fiche.get_children():
		_fiche.remove_child(x)
		x.queue_free()
	var o := VBoxContainer.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.add_theme_constant_override("separation", 4)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_right", 14)
	m.add_child(o)
	_fiche.add_child(m)
	var vus := {}
	# la fiche du web est en euros d'aujourd'hui : ici, une seule monnaie sur tout l'écran, celle de l'époque
	var prix := {"Prix de revient": E.cost, "Coût habitacle": float(C.costs["Habitacle"]) + float(C.costs["Sécurité et aides"]), "Prix estimé": C.price}
	for x: Array in FichesEtapeBE.faits(id, E, C):
		ligne(o, x[0], e.argent_brut(prix[x[0]]) if prix.has(x[0]) else (str(x[1]) + " " + str(x[2])).strip_edges())
		_expliquer(o, "%s %s %s" % x, vus)
	if id == "trains":
		ligne(o, "Équilibre en virage", FichesEtapeBE.equilibre(C))
		_expliquer(o, FichesEtapeBE.equilibre(C), vus)
	for x: Array in FichesEtapeBE.notes(id, E, C):
		ligne(o, x[0], n(x[1]) + " / 100")
		jauge(o, float(x[1]) / 100.0, VERT if float(x[1]) >= 60.0 else (ORANGE if float(x[1]) >= 35.0 else ROUGE))
	if id == "transmission":
		titre_section(o, "Rapports")
		note(o, "Vitesses en km/h : à 1\u00a0000 tr/min, puis au rupteur (régime où l'injection ou l'allumage se coupe pour protéger le moteur).")
		note(o, "Démult. (démultiplication) : tours du moteur pour un tour en sortie de boîte. Pont : la même chose jusqu'aux roues, pont compris. Grand : de la force ; petit : de la vitesse.")
		tableau(o, ["Rapport", "Démult.", "Pont", "À 1\u00a0000", "Rupteur"], FichesEtapeBE.rapports(C))
	elif id == "moteur":
		titre_section(o, "Tableau des valeurs")
		tableau(o, ["Régime (tr/min)", "Couple (Nm)", "Puissance (ch)"], FichesEtapeBE.valeurs_moteur(E))
	if not e.libre and id in ["moteur", "habitacle"]:
		note(o, "Prix en %s de %d." % [EntrepriseBE.nom_monnaie(float(e.G.y)), int(e.G.y)])
	_fiche.set_deferred("scroll_vertical", y)


## Les mots du métier de `texte` pas encore expliqués sur la page (`vus`).
static func _nouveaux(texte: String, vus: Dictionary) -> Array:
	var l := Array(MotsBE.presents(texte)).filter(func(m: String) -> bool: return not vus.has(m))
	for m: String in l:
		vus[m] = true
	return l


func _expliquer(o: Container, texte: String, vus: Dictionary) -> void:
	for m: String in _nouveaux(texte, vus):
		note(o, m, GRIS)


## La voiture peut-elle être lancée : moteur logé, homologuée, étude payable ?
func _lancable() -> bool:
	var met := e.mesurer(e.moteur, e.vehicule)
	return bool(met.fit) and EntrepriseBE.interdiction(met, float(e.G.y), true).is_empty() and e.peut_payer(e.cout_etude(met, e.date())) and not e.G.over


# ═══════════ Réglages d'une étape ═══════════

func _etape(o: Container, id: String) -> void:
	_maj.clear()
	if e.libre and id == "moteur":
		titre_section(o, "Projet")
		_bases(o)
	for g: Dictionary in OutilsBE.table("UI")[id]:
		var nom := str(g.t)
		_cacher = bloc(o, nom)
		if MotsReglagesBE.GROUPES.has(nom):
			_cacher.call(note(o, MotsReglagesBE.GROUPES[nom], GRIS))
		if ConceptionBE.note(nom, e) != "":
			var l := note(o, "")
			_cacher.call(l)
			_maj.append(func() -> void:
				l.text = ConceptionBE.note(nom, e)
				montrer_range(l, nom in ["Architecture", "Style", "Implantation du moteur", "Boîte de vitesses"]))      # ce qui guide le choix ; le reste est un calcul à lire
		for it: Dictionary in g.items:
			match str(it.type):
				"myeng":
					_mes_moteurs(o)
				"range":
					_curseur(o, it)
				"seg":
					_choix(o, it, it.opts)
				"toggle":
					_bascule(o, it)
				"gearsel":
					_boites(o)
				"engsel":
					_moteurs(o)
				"bodies":
					_carrosseries(o)
				"paint":
					_peintures(o)


var _cacher := Callable()          ## range une explication dans les détails du groupe de réglages en cours ; la ligne d'aide, en bas, la montre aussi

func _tete(o: Container, titre_: String, aide: String) -> Array:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	o.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var a := Label.new()
	a.text = titre_
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	var b := Label.new()
	b.add_theme_color_override("font_color", ORANGE)
	h.add_child(b)
	v.tooltip_text = aide
	return [v, a, b]


func _curseur(o: Container, it: Dictionary) -> void:
	var k := str(it.k)
	var aide := MotsReglagesBE.aide(it)
	var t := _tete(o, str(it.get("l", "")), aide)
	var s := HSlider.new()
	s.step = float(it.step)
	s.min_value = float(it.min)
	s.max_value = float(it.max)
	s.focus_mode = Control.FOCUS_ALL
	s.custom_minimum_size.y = 24.0
	s.value_changed.connect(func(x: float) -> void: _change(k, x, false))
	t[0].add_child(s)
	_cacher.call(t[0])
	var lim := note(t[0], "", ORANGE)
	if aide != "":
		_cacher.call(note(t[0], aide, GRIS))
	_maj.append(func() -> void:
		var r := EpoquesBE.limites(k, e.S, e.epoque())
		var bas := maxf(float(it.min), float(r.get("min", it.min)))
		var haut := minf(float(it.max), float(r.get("max", it.max)))
		s.min_value = bas
		s.max_value = haut
		s.set_value_no_signal(float(e.S[k]))
		var l := []
		if haut < float(it.max):
			l.append("au plus " + ConceptionBE.valeur(it, haut, e.moteur))
		if bas > float(it.min):
			l.append("au moins " + ConceptionBE.valeur(it, bas, e.moteur))
		var non := ConceptionBE.impossible(k, null, e.S)
		lim.text = non if non != "" else ("Limite technique en %d : %s" % [int(e.G.y), " · ".join(l)] if not l.is_empty() else "")
		lim.visible = lim.text != ""
		s.editable = non == ""
		s.focus_mode = Control.FOCUS_ALL if non == "" else Control.FOCUS_NONE
		(t[0] as Control).modulate.a = 1.0 if non == "" else 0.5
		montrer_range(t[0], non == "")           # un réglage sans objet (pas de turbo…) attend dans les détails
		t[1].text = ConceptionBE.libelle(it, e.S)
		t[2].text = ConceptionBE.valeur(it, float(e.S[k]), e.moteur))


## Une rangée de choix : le choix actif est enfoncé, les choix impossibles ou pas encore inventés sont grisés avec leur raison.
func _choix(o: Container, it: Dictionary, opts: Array) -> void:
	var k := str(it.k)
	var aide := MotsReglagesBE.aide(it)
	var t := _tete(o, str(it.l), aide)
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 6)
	fl.add_theme_constant_override("v_separation", 6)
	t[0].add_child(fl)
	var l := []
	for op: Array in opts:
		var v: Variant = op[0]
		var b := _bouton(str(op[1]), func() -> void: _change(k, v))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(64, 36)
		fl.add_child(b)
		var quoi := MotsReglagesBE.choix(k, v)
		var long := str(op[2]) if op.size() > 2 else ""
		l.append([v, b, long + (" : " if long != "" and quoi != "" else "") + quoi, "%s : %s" % [op[1], quoi] if quoi != "" else ""])
	_cacher.call(t[0])
	var choisi := note(t[0], "", Color(0.98, 0.86, 0.6))      # ce que veut dire le choix en cours ; les autres se lisent en passant dessus
	_cacher.call(choisi)
	if aide != "":
		_cacher.call(note(t[0], aide, GRIS))
	var ep := e.epoque()
	_maj.append(func() -> void:
		choisi.text = ""
		var possibles := 0
		for x: Array in l:
			var b: Button = x[1]
			var actif: bool = (float(e.S[k]) == float(x[0])) if x[0] is float or x[0] is int else e.S[k] == x[0]
			var non := EpoquesBE.raison(k, x[0], ep)
			if non == "":
				non = ConceptionBE.impossible(k, x[0], e.S)
			b.set_pressed_no_signal(actif)
			b.disabled = non != ""
			b.tooltip_text = non if non != "" else x[2]
			possibles += 1 if non == "" else 0
			if actif:
				choisi.text = x[3]
		montrer_range(choisi)
		montrer_range(t[0], possibles > 1))      # un seul choix possible : rien à choisir


func _bascule(o: Container, it: Dictionary) -> void:
	var k := str(it.k)
	var b := CheckButton.new()
	b.text = str(it.l)
	b.toggled.connect(func(x: bool) -> void: _change(k, x))
	o.add_child(b)
	_cacher.call(b)
	var r := note(o, "", GRIS)
	_cacher.call(r)
	var aide := MotsReglagesBE.aide(it)
	if aide != "":
		_cacher.call(note(o, aide, GRIS))
	var ep := e.epoque()
	_maj.append(func() -> void:
		var non := EpoquesBE.raison(k, true, ep)
		if non == "":
			non = ConceptionBE.impossible(k, true, e.S)
		b.set_pressed_no_signal(bool(e.S[k]))
		b.disabled = non != ""
		b.tooltip_text = non if non != "" else aide
		r.text = non
		montrer_range(r)
		montrer_range(b, non == "" or bool(e.S[k])))


func _liste(o: Container, titre_: String, aide: String) -> OptionButton:
	var t := _tete(o, titre_, "")
	var ob := OptionButton.new()
	ob.fit_to_longest_item = false
	ob.custom_minimum_size.y = 38.0
	t[0].add_child(ob)
	ob.tooltip_text = aide
	_cacher.call(note(t[0], aide, GRIS))
	return ob


func _boites(o: Container) -> void:
	var ob := _liste(o, "Boîtes de série", "Rapports relevés sur les boîtes de série, valeurs approchées. Le rapport de pont reste à régler selon le moteur.")
	ob.add_item("Étagement libre")
	ob.set_item_metadata(0, "")
	var ep := e.epoque()
	var gs: Dictionary = OutilsBE.table("GEARSETS")
	for x: Array in [["auto", "Automatiques à convertisseur"], ["dct", "Double embrayage"], ["amt", "Robotisées simple embrayage"], ["cvt", "Variation continue"]]:
		ob.add_separator(x[1])
		for k: String in gs:
			if gs[k].type == x[0]:
				ob.add_item(gs[k].n)
				ob.set_item_metadata(ob.item_count - 1, k)
				ob.set_item_disabled(ob.item_count - 1, float((OutilsBE.table("GEAR_Y") as Dictionary).get(k, 0)) > float(e.G.y) or EpoquesBE.raison("gearbox", x[0], ep) != "")
	ob.item_selected.connect(func(i: int) -> void: _change("gearSet", ob.get_item_metadata(i)))
	_maj.append(func() -> void:
		for i in ob.item_count:
			if ob.get_item_metadata(i) == e.S.gearSet:
				ob.select(i))


func _moteurs(o: Container) -> void:
	var ob := _liste(o, "Charger un moteur connu", "Architectures et cotes inspirées de moteurs de série, valeurs approchées. Chaque réglage reste modifiable ensuite.")
	ob.add_item("Choisir un moteur…")
	var ep := e.epoque()
	var base: Dictionary = OutilsBE.table("ENG_BASE")
	var groupes: Array = OutilsBE.table("ENGINES")
	for g in groupes.size():
		var titre_mis := false
		for r in (groupes[g][1] as Array).size():
			var x: Array = groupes[g][1][r]
			var s := base.duplicate()
			s.merge(x[1], true)
			if not EpoquesBE.accessible(s, ep):
				continue
			if not titre_mis:
				ob.add_separator(groupes[g][0])
				titre_mis = true
			ob.add_item(x[0])
			ob.set_item_metadata(ob.item_count - 1, [g, r])
	if ob.item_count == 1:
		ob.set_item_text(0, "Aucun moteur connu n'est accessible en %d" % int(e.G.y))
		ob.disabled = true
	ob.item_selected.connect(func(i: int) -> void:
		var m: Variant = ob.get_item_metadata(i)
		if m is Array:
			ConceptionBE.charger_moteur(e.S, m[0], m[1])
			e.moteur_neuf()
			_accepte = ""
			_prix = 0.0
			_recalculer())


## Moteurs enregistrés (js/27) : garder celui-ci, en remonter ou en supprimer un, et l'essayer au banc.
func _mes_moteurs(o: Container) -> void:
	boutons_ligne(o, [["Essayer ce moteur au banc", func() -> void: EcranBanc.ouvrir(car, e)], ["Le monter à l'atelier", func() -> void: EcranMontage.ouvrir(car, e, str(e.S.name))]])
	var l := MesMoteursBE.liste(e)
	var t := _tete(o, "Mes moteurs", "")
	(t[2] as Label).text = "%d enregistré%s" % [l.size(), "s" if l.size() > 1 else ""] if not l.is_empty() else ""
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	t[0].add_child(h)
	var nom := LineEdit.new()
	nom.max_length = 40
	nom.placeholder_text = "Nom du moteur"
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nom)
	h.add_child(_bouton("Enregistrer ce moteur", func() -> void:
		var m := MesMoteursBE.enregistrer(e, nom.text if nom.text.strip_edges() != "" else str(e.S.name))
		Interface.notifier("Moteur enregistré : %s." % m.name, "bien")
		_refaire()
		EcranMontage.ouvrir(car, e, str(m.name))))      # comme sur le web : on le voit se monter, ou l'on prend la place de l'ingénieur
	if l.is_empty():
		note(t[0], "Enregistrez ce moteur pour le réutiliser dans d'autres voitures. Il est alors monté en atelier : regardez l'ingénieur, ou prenez sa place.", GRIS)
		return
	var ob := OptionButton.new()
	ob.fit_to_longest_item = false
	ob.custom_minimum_size.y = 38.0
	for m: Dictionary in l:
		ob.add_item("%s · %s%s" % [m.name, m.sum, "" if MesMoteursBE.accessible(e, m) else " (trop moderne)"])
		ob.set_item_disabled(ob.item_count - 1, not MesMoteursBE.accessible(e, m))
	t[0].add_child(ob)
	boutons_ligne(t[0], [["Monter ce moteur", func() -> void:
		var m: Dictionary = l[ob.selected]
		if ob.is_item_disabled(ob.selected):
			return
		MesMoteursBE.monter(e, m)
		_accepte = ""
		_prix = 0.0
		Interface.notifier("%s est monté dans ce projet." % m.name, "bien")
		_tout()], ["Supprimer ce moteur", func() -> void:
		var m: Dictionary = l[ob.selected]
		confirmer("Supprimer le moteur « %s » ?" % m.name, "Supprimer", func() -> void:
			MesMoteursBE.supprimer(e, m.name)
			_refaire())]])


func _refaire() -> void:
	rafraichir()
	_tout()


func _carrosseries(o: Container) -> void:
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 8)
	o.add_child(fl)
	var l := []
	var corps_: Dictionary = OutilsBE.table("BODY")
	var ep := e.epoque()
	for k: String in corps_:
		var b := _bouton("", func() -> void: _change("body", k))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(205, 118)
		b.tooltip_text = corps_[k].d
		fl.add_child(b)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var d := DessinVoitureBE.new()
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(d)
		var t := Label.new()
		t.text = corps_[k].n
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		l.append([k, b, d])
	_maj.append(func() -> void:
		for x: Array in l:
			var non := EpoquesBE.raison("body", x[0], ep)
			x[1].set_pressed_no_signal(e.S.body == x[0])
			x[1].disabled = non != ""
			x[1].modulate.a = 1.0 if non == "" else 0.4
			if non != "":
				x[1].tooltip_text = non
			x[2].montrer({"body": x[0], "style": e.S.style, "bumper": e.S.bumper, "lights": e.S.lights, "mirrors": e.S.mirrors, "paint": e.S.paint}))


func _peintures(o: Container) -> void:
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	o.add_child(fl)
	var l := []
	for c: Array in OutilsBE.table("PAINTS"):
		var coul := str(c[0])
		var b := _bouton("", func() -> void: _change("paint", coul))
		b.custom_minimum_size = Vector2(54, 40)
		b.tooltip_text = c[1]
		fl.add_child(b)
		l.append([coul, b])
	_maj.append(func() -> void:
		for x: Array in l:
			for etat_: String in ["normal", "hover", "pressed", "focus"]:
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(x[0])
				sb.set_corner_radius_all(6)
				sb.set_border_width_all(3 if e.S.paint == x[0] or etat_ == "focus" else 1)
				sb.border_color = Color.WHITE if e.S.paint == x[0] else (ORANGE if etat_ == "focus" else Color(1, 1, 1, 0.25))
				x[1].add_theme_stylebox_override(etat_, sb))


# ═══════════ Essais et mise en vente ═══════════

func _essais(o: Container) -> void:
	_maj.clear()
	var E := e.moteur
	var C := e.vehicule
	var t := C.temps
	var s := func(k: String) -> String: return n(t[k], 1) + " s" if t.has(k) else "—"
	boutons_ligne(o, [["Essayer la voiture sur piste", func() -> void: EcranEssais.ouvrir(car, e)], ["Essai d'endurance", func() -> void: EcranEssais.ouvrir(car, e).choisir_onglet(1)], ["Fiche technique", func() -> void: EcranEssais.ouvrir(car, e).choisir_onglet(2)]])
	titre_section(o, "Performances mesurées")
	tuiles(o, [["0 à 80 km/h", s.call("t80")], ["0 à 100 km/h", s.call("t100")], ["0 à 200 km/h", s.call("t200")], ["80 à 120 km/h", n(float(t.t120) - float(t.t80), 1) + " s" if t.has("t80") and t.has("t120") else "—"], ["400 m départ arrêté", s.call("t400"), "à %s km/h" % n(t.v400) if t.has("v400") else ""], ["1 000 m départ arrêté", s.call("t1000"), "à %s km/h" % n(t.v1000) if t.has("v1000") else ""],
		["Vitesse maximale", n(C.vmax) + " km/h", "en %de" % (C.vg + 1) if not C.cvt else ""], ["Freinage 100 à 0", n(C.brake100, 1) + " m"], ["Tenue en virage", n(C.gLat, 2) + " g"], ["Rapport poids/puissance", n(C.mass / E.peakP, 1) + " kg/ch"]])
	var vus := {}
	_expliquer(o, n(C.gLat, 2) + " g", vus)
	titre_section(o, "Vitesse au départ arrêté")
	o.add_child(GrapheBE.courbes([{"nom": "Vitesse", "unite": "km/h", "couleur": BLEU, "points": C.trace.filter(func(x: Dictionary) -> bool: return x.t <= 45.0).map(func(x: Dictionary) -> Array: return [x.t, x.v])}], "secondes", 190.0))
	titre_section(o, "Notes de la voiture")
	for x: Array in [["Tenue de route", C.handling], ["Confort", C.comfort], ["Sécurité", C.safety], ["Prestige", C.prest], ["Habitabilité", C.pract], ["Franchissement", C.off], ["Fiabilité du moteur", E.rel]]:
		ligne(o, x[0], n(x[1]) + " / 100")
		jauge(o, float(x[1]) / 100.0, VERT if float(x[1]) >= 60.0 else (ORANGE if float(x[1]) >= 35.0 else ROUGE))
	titre_section(o, "Consommation et entretien")
	ligne(o, "Ville · route · autoroute · mixte", "%s · %s · %s · %s l/100 km" % [n(C.conso.urb, 1), n(C.conso.road, 1), n(C.conso.hwy, 1), n(C.conso.mix, 1)])
	ligne(o, "CO₂ · autonomie", "%s g/km · %s km" % [n(C.co2), n(C.autonomie, -1)])
	ligne(o, "Durée de vie du moteur", n(E.life) + " km")
	titre_section(o, "Contrôles")
	for k: Dictionary in C.controles:
		carte(o, k.t, "\n".join([str(k.d)] + _nouveaux("%s %s" % [k.t, k.d], vus)), [], [], VERT if k.lv == "ok" else (ORANGE if k.lv == "warn" else ROUGE))


func _vente(o: Container) -> void:
	_maj.clear()
	var y := e.date()
	var met := e.mesurer(e.moteur, e.vehicule)
	var uc := ConceptionBE.cout(e)
	var sug := ConceptionBE.prix_conseille(e)
	if _prix <= 0.0:
		_prix = sug
	var ban := EntrepriseBE.interdiction(met, float(e.G.y), true)
	var dc := e.cout_etude(met, y)
	titre_section(o, "Nom commercial")
	_nom = LineEdit.new()
	_nom.max_length = 30
	_nom.text = str(e.S.name)
	_nom.text_changed.connect(func(t: String) -> void: e.S.name = t)
	o.add_child(_nom)
	titre_section(o, "Prix de vente : %s" % e.prix(_prix))
	note(o, "Marge %s %%. Coût de fabrication estimé %s par voiture · prix conseillé %s. Prix moyen d'une voiture populaire en %d : %s." % [n((_prix - uc) / _prix * 100.0), e.prix(uc), e.prix(sug), int(e.G.y), e.argent(EntrepriseBE.prix_repere(y))])
	var bt := []
	for x: Array in [["−10 %", 0.9], ["−2 %", 0.98], ["+2 %", 1.02], ["+10 %", 1.1]]:
		bt.append([x[0], func() -> void:
			_prix = maxf(50.0, _prix * float(x[1]))
			rafraichir()])
	bt.append(["Prix conseillé", func() -> void:
		_prix = sug
		rafraichir()])
	boutons_ligne(o, bt)
	saisie_prix(o, _prix, func(x: float) -> void:
		_prix = x
		rafraichir())
	var d: Dictionary = e.demande([{"met": met, "price": _prix, "age": 1.1, "y": e.G.y}], y)[0]
	titre_section(o, "Demande estimée à ce prix : %s voitures par an" % n(d.tot, -1))
	var segs: Array = OutilsBE.table("SEGS")
	o.add_child(GrapheBE.barres(segs.map(func(s: Dictionary) -> Array: return [str(s.n).get_slice(" et ", 0), float(d.seg[s.k])]), BLEU, 160.0))
	note(o, "Estimation pour un modèle neuf face à la concurrence de %d, avec votre réputation actuelle. La capacité de l'usine (%s par an) limite ensuite les ventes." % [int(e.G.y), n(EntrepriseBE.capacite(int(e.G.fac)))])
	var pb := []
	if not met.fit:
		pb.append("Le moteur ne rentre pas dans la caisse : impossible à produire.")
	if not ban.is_empty():
		pb.append("Non homologable : %s (il faut : %s)." % [ban.n, ban.need])
	for r: Dictionary in OutilsBE.table("REGS"):
		if EntrepriseBE.conforme(r, met):
			continue
		if float(r.y) > float(e.G.y) and float(r.y) <= float(e.G.y) + 6.0:
			pb.append("%s : les nouveaux modèles devront l'avoir dès %d, et ce modèle sera retiré de la vente en %d. Il faudra : %s." % [r.n, int(r.y), int(r.ya), r.need])
	if not (met.defects as Array).is_empty():
		pb.append("Défauts techniques (%s) : frais de garantie et réputation en baisse." % ", ".join(met.defects))
	if not e.peut_payer(dc):
		pb.append("Trésorerie insuffisante : l'étude et l'outillage coûtent %s." % e.argent(dc))
	for x: String in pb:
		note(o, "• " + x, ORANGE)
	note(o, "Étude et outillage : %s · sortie dans %d trimestres." % [e.argent(dc), EntrepriseBE.duree_etude(y)], Color.WHITE)


func _lancer() -> void:
	var r := e.lancer_modele(str(e.S.name).strip_edges(), _prix)
	if r != "":
		Interface.notifier(r, "attention")
		return
	e.G.wiz = null
	Interface.notifier("Développement lancé : %s." % (e.G.models as Array)[-1].name, "bien")
	fermer()
