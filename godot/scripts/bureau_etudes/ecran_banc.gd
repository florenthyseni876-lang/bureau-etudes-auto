class_name EcranBanc
extends EcranBE
## Le banc d'essai du moteur en conception (portage de js/08, 12 et 14) : régime et charge, accélération à fond, températures, pannes
## provoquées, son du moteur en direct ; résistance de chaque organe, durée de vie et entretien. Rien de ce qui casse ici ne coûte à la
## marque : c'est un prototype.
##
##   EcranBanc.ouvrir(car)      (moteur de car.marque.S, ou du projet donné)

const NIVEAUX := {"ok": ["Correct", VERT], "warn": ["À la limite", ORANGE], "crit": ["Usure rapide", Color(1.0, 0.55, 0.2)], "break": ["Casse à fond", ROUGE]}

var banc: BancBE
var _regime: HSlider
var _gaz: HSlider
var _compteur: Control
var _tuiles: Label
var _alerte: Label
var _barres := {}
var _chips := {}
var _pannes: Label
var _reparer: Button
var _contact: Button
var _fond: Button
var _suivi := 0.0
var _en_maj := false
var _son: SonEssaiBE
var _vue: VueMoteurBE
var _cycle: CycleBE
var _cycle_boutons: Array[Button] = []
var _cycle_texte: Label
var _tour := 0.0                  ## angle affiché du vilebrequin, ralenti pour rester lisible


static func ouvrir(p_car: Carriere, projet: EntrepriseBE = null) -> EcranBanc:
	var p := EcranBanc.new()
	p._preparer(p_car, "Banc d'essai", [["Banc", p._page_banc], ["Quatre temps", p._page_cycle], ["Résistance", p._page_resistance], ["Durée de vie et entretien", p._page_vie]], projet)
	p.banc = BancBE.new(p.e.S.duplicate(true), p.e.usure)
	var E := p.banc.E
	p._lbl_sous_titre.text = "%s · %s l · %s ch à %s tr/min · %s Nm à %s tr/min" % [E.c.full, p.n(E.L, 1), p.n(E.peakP), p.n(E.peakPrpm), p.n(E.peakT), p.n(E.peakTrpm)]
	p._lbl_sous_titre.visible = true
	p._contact = p.bouton_pied("Couper le moteur", p._demarrer)
	p._fond = p.bouton_pied("Accélération à fond", p._accelerer, true)
	p.bouton_pied("Couper le son", func() -> void: p._son.muet = not p._son.muet)
	p.bouton_pied("Fermer", p.fermer)
	p._son = SonEssaiBE.new(p.banc.E)
	p.add_child(p._son)
	Interface.ouvrir(p)
	for i in 4:
		p.remplir(i)
	p._afficher()
	return p


# ═══════════ Son ═══════════

func _jouer() -> void:
	_son.regler(banc.marche, banc.rpm, banc.charge / 100.0, not banc.montee.is_empty() and bool(banc.montee.cut), banc.en_panne("misfire") or banc.E.mism == "lean")


# ═══════════ Déroulement ═══════════

func _process(delta: float) -> void:
	if banc == null or not visible:
		return
	var avant := banc.casse.is_empty()
	banc.avancer(minf(delta, 0.05))
	_jouer()
	if avant and not banc.casse.is_empty():
		_casse()
	if _vue and _vue.is_visible_in_tree():
		if banc.marche:
			_tour += delta * TAU * (0.3 + banc.rpm / 2000.0)
			_vue.tourner(_tour)
		if _vue.modele and not banc.T.is_empty():
			_vue.modele.chauffer(banc.T, _vue.thermique, [] if banc.casse.is_empty() else OutilsBE.t("FAILS", banc.casse.k).part)
	if _cycle and _cycle.is_visible_in_tree():
		_afficher_cycle()
	_suivi -= delta
	if _compteur:
		_compteur.queue_redraw()
	if _suivi <= 0.0:
		_suivi = 0.12
		_afficher()


func _demarrer() -> void:
	if not banc.casse.is_empty():
		_casse()
		return
	banc.marche = not banc.marche
	banc.montee = {}
	banc.charge = 0.0
	banc.rpm = banc.E.idle
	_afficher()


func _accelerer() -> void:
	if not banc.casse.is_empty():
		_casse()
	elif banc.montee.is_empty():
		banc.accelerer()
	else:
		banc.montee = {}
	_afficher()


func _casse() -> void:
	var f := OutilsBE.t("FAILS", banc.casse.k)
	if _vue.coupe.visible:           # la pièce cassée se voit en 3D
		_vue.montrer_coupe(false)
	if OutilsBE.vrai(f, "inner"):
		_vue.ecorcher(true)
	annoncer_casse(banc.casse.k, ("pendant l'essai, à %s km/h et %s tr/min" % [n(banc.casse.v), n(banc.casse.rpm, -1)]) if banc.casse.has("v") else "au banc, à %s tr/min" % n(banc.casse.rpm, -1),
		EssaisBE.prix_casse(banc.casse.k, banc.E, e.vehicule), banc.reconstruire)


## Ce qui a cassé, pourquoi, comment l'éviter ; `refaire` remet le prototype en état.
static func annoncer_casse(k: String, ou: String, prix: float, refaire: Callable) -> void:
	var x := OutilsBE.t("FAILS", k)
	var boite := k == "gearbox"
	var p := Panneau.creer("%s : %s" % ["Transmission cassée" if boite else "Moteur cassé", str(x.n).to_lower()], ou, 760.0, 380.0)
	p.texte(p.corps(), str(x.cons))
	p.texte(p.corps(), "[b]Pour que ça ne recommence pas :[/b] %s" % x.fix)
	p.texte(p.corps(), "[color=#9aa0a8]Chez un client, la réparation coûterait %s €. Ici, c'est un prototype.[/color]" % OutilsBE.nombre(prix))
	p.bouton_pied("Réparer la boîte" if boite else "Reconstruire le moteur", func() -> void:
		refaire.call()
		p.fermer(), true)
	Interface.ouvrir(p)


# ═══════════ Pages ═══════════

func _curseur(o: Container, nom: String, action: Callable) -> HSlider:
	var l := Label.new()
	l.text = nom
	o.add_child(l)
	var s := HSlider.new()
	s.custom_minimum_size.y = 24.0
	s.focus_mode = Control.FOCUS_ALL
	s.value_changed.connect(action)
	s.set_meta("titre", l)
	o.add_child(s)
	return s


func _colonne(h: Container, part: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = part
	v.add_theme_constant_override("separation", 6)
	h.add_child(v)
	return v


func _page_banc(o: Container) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	o.add_child(h)
	var g := _colonne(h, 1.0)
	_compteur = Control.new()
	_compteur.custom_minimum_size = Vector2(240, 190)
	_compteur.draw.connect(_dessiner)
	g.add_child(_compteur)
	_regime = _curseur(g, "Régime", func(x: float) -> void:
		if not _en_maj:
			banc.regler(x, banc.charge))
	_regime.step = 50.0
	_gaz = _curseur(g, "Charge (accélérateur)", func(x: float) -> void:
		if not _en_maj:
			banc.regler(banc.rpm, x))
	_gaz.max_value = 100.0
	boutons_ligne(g, [["Ralenti", banc.point.bind("idle")], ["Couple maxi", banc.point.bind("tq")], ["Puissance maxi", banc.point.bind("pw")], ["Rupteur", banc.point.bind("lim")]])
	_alerte = note(g, "", ORANGE)
	_alerte.custom_minimum_size.y = 62.0
	var c := _colonne(h, 1.35)
	_vue = VueMoteurBE.new(300.0, true)
	c.add_child(_vue)
	_vue.montrer(banc.E, true)
	var d := _colonne(h, 1.0)
	_tuiles = Label.new()
	_tuiles.add_theme_font_size_override("font_size", 14 if serre() else 16)
	_tuiles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_child(_tuiles)
	var E := banc.E
	_barres.clear()
	for x: Array in [["man", "Collecteur d'échappement"], ["turbo", "Turbo"], ["cat", "Catalyseur"], ["pipe", "Ligne d'échappement"], ["head", "Culasse"], ["oil", "Huile"], ["water", "Liquide de refroidissement"], ["charge", "Air de suralimentation"]]:
		if (x[0] == "turbo" and not E.turbo) or (x[0] == "cat" and banc.S.cat == "none") or (x[0] == "charge" and not E.boosted):
			continue
		var l := ligne(d, x[1], "")
		var b := ProgressBar.new()
		b.max_value = 1.0
		b.show_percentage = false
		b.custom_minimum_size.y = 7.0
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(3)
		b.add_theme_stylebox_override("fill", sb)
		d.add_child(b)
		_barres[x[0]] = [l.get_child(1), b, sb]
	for m in MotsBE.presents("consommation spécifique, fatigue" + (", suralimentation" if E.boosted else "")):
		note(d, m, GRIS)
	titre_section(o, "Provoquer une panne")
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 6)
	o.add_child(fl)
	_chips.clear()
	for k: String in BancBE.PANNES:
		var b := _bouton(BancBE.nom_panne(k, E), func() -> void:
			banc.provoquer(k, not OutilsBE.vrai(banc.pannes, k))
			_afficher())
		b.toggle_mode = true
		b.disabled = not BancBE.panne_possible(k, E)
		fl.add_child(b)
		_chips[k] = b
	_reparer = _bouton("Tout réparer", func() -> void:
		banc.tout_reparer()
		_afficher())
	fl.add_child(_reparer)
	_pannes = note(o, "")
	mots_expliques(o)


## Couleur d'une température : du sombre au rouge, à l'orange et au blanc (js/08 RAMP).
static func couleur(t: float) -> Color:
	var u := sqrt(clampf((t - 20.0) / 980.0, 0.0, 1.0))
	var r := [[0.0, Color8(60, 80, 150)], [0.25, Color8(120, 60, 170)], [0.5, Color8(207, 65, 94)], [0.75, Color8(249, 140, 10)], [1.0, Color8(252, 255, 164)]]
	for i in range(1, r.size()):
		if u <= float(r[i][0]):
			return (r[i - 1][1] as Color).lerp(r[i][1], (u - float(r[i - 1][0])) / (float(r[i][0]) - float(r[i - 1][0])))
	return r[-1][1]


func _afficher() -> void:
	if _tuiles == null:
		return
	var E := banc.E
	var b := banc.etat
	var on := banc.marche
	_en_maj = true
	_regime.min_value = E.idle
	_regime.max_value = E.limiter
	_regime.set_value_no_signal(b.rpm)
	_gaz.set_value_no_signal(banc.charge)
	_en_maj = false
	_regime.editable = on
	_gaz.editable = on
	(_regime.get_meta("titre") as Label).text = "Régime : %s" % (n(b.rpm, -1) + " tr/min" if on else "à l'arrêt")
	(_gaz.get_meta("titre") as Label).text = "Charge (accélérateur) : %d %%" % int(banc.charge)
	_contact.text = "Couper le moteur" if on else "Démarrer le moteur"
	_fond.text = "Arrêter la montée" if not banc.montee.is_empty() else "Accélération à fond"
	var f := banc.fatigue()
	var l := ["Couple %s Nm  ·  puissance %s ch" % [n(b.tq if on else 0.0), n(float(b.pw) * 1.3596 if on else 0.0)]]
	if E.boosted:
		l.append("Suralimentation %s bar" % n(float(b.pr) - 1.0 if on else 0.0, 2))
	l.append("Pression d'huile %s bar  ·  gaz d'échappement %s °C" % [n(b.pOil, 1), n((banc.T if not banc.T.is_empty() else b.T).egt, -1)])
	l.append("Carburant %s l/h%s" % [n(b.lh if on else 0.0, 1), "  ·  injecteurs ouverts à %s %%" % n(minf(100.0, float(b.duty) * 100.0) if on else 0.0) if banc.S.fuelSys != "carb" else ""])
	l.append("Consommation spécifique %s g/kWh" % (n(b.bsfc, -1) if on and b.bsfc != null else "—"))
	l.append("Fatigue %s %%%s" % [n(minf(1.0, float(f[1])) * 100.0), " · " + str(OutilsBE.t("FAILS", f[0]).n).to_lower() if float(f[1]) > 0.005 else ""])
	_tuiles.text = "\n".join(l)
	for k: String in _barres:
		var t := float((banc.T if not banc.T.is_empty() else b.T)[k])
		(_barres[k][0] as Label).text = n(t, -1) + " °C"
		(_barres[k][1] as ProgressBar).value = sqrt(clampf((t - 20.0) / 980.0, 0.0, 1.0))
		(_barres[k][2] as StyleBoxFlat).bg_color = couleur(t)
	var a := banc.alerte()
	_alerte.text = "▲ " + a if a != "" else ("Moteur cassé : reconstruisez-le pour repartir." if not banc.casse.is_empty() else "")
	var actives := BancBE.PANNES.filter(banc.en_panne)
	for k: String in _chips:
		(_chips[k] as Button).set_pressed_no_signal(banc.en_panne(k))
	_reparer.disabled = actives.is_empty()
	_pannes.text = "\n".join(actives.map(func(k: String) -> String: return "%s : %s" % [BancBE.nom_panne(k, E), BancBE.texte_panne(k, E)])) if not actives.is_empty() else "Aucune panne active. Provoquez-en une pour voir et entendre ce qu'elle change : puissance, températures, pression d'huile."
	if not actives.is_empty():
		_pannes.text += "\nPuissance maximale avec cette panne : %s ch au lieu de %s." % [n(E.peakP), n(e.moteur.peakP)]


## Compte-tours : graduation, zone rouge, aiguille.
func _dessiner() -> void:
	var c := Vector2(_compteur.size.x * 0.5, _compteur.size.y * 0.62)
	var r := minf(_compteur.size.x * 0.45, _compteur.size.y * 0.58)
	var haut := ceilf(banc.E.limiter / 1000.0 + 0.4) * 1000.0
	var angle := func(x: float) -> float: return PI * 0.82 + x / haut * PI * 1.36
	_compteur.draw_circle(c, r + 8.0, Color(0.05, 0.055, 0.07))
	_compteur.draw_arc(c, r, angle.call(0.0), angle.call(haut), 64, Color(1, 1, 1, 0.35), 3.0, true)
	_compteur.draw_arc(c, r - 2.0, angle.call(banc.E.limiter), angle.call(haut), 24, ROUGE, 7.0, true)
	var police := get_theme_default_font()
	for i in int(haut / 1000.0) + 1:
		var d := Vector2.from_angle(angle.call(i * 1000.0))
		_compteur.draw_line(c + d * (r - 10.0), c + d * r, Color.WHITE, 2.0, true)
		_compteur.draw_string(police, c + d * (r - 24.0) + Vector2(-5, 5), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.85))
	var x := banc.rpm if banc.marche else 0.0
	var v := Vector2.from_angle(angle.call(x))
	_compteur.draw_line(c - v * 14.0, c + v * (r - 14.0), Color(1.0, 0.55, 0.2), 4.0, true)
	_compteur.draw_circle(c, 9.0, Color(0.25, 0.26, 0.3))
	_compteur.draw_string(police, c + Vector2(-60, r * 0.62), "%s tr/min" % n(x, -1), HORIZONTAL_ALIGNMENT_CENTER, 120, 17, Color.WHITE)


## Un cylindre au ralenti, temps par temps, au régime et à la charge du banc.
func _page_cycle(o: Container) -> void:
	_cycle = CycleBE.new()
	_cycle.banc = banc
	_cycle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.add_child(_cycle)
	_cycle_boutons.clear()
	var h := boutons_ligne(o, [])
	if banc.E.rot <= 0.0:
		for i in 4:
			var b := _bouton(CycleBE.TEMPS[i], _cycle.aller.bind(i))
			b.toggle_mode = true
			h.add_child(b)
			_cycle_boutons.append(b)
	var pause := _bouton("Pause", func() -> void: _cycle.lecture = not _cycle.lecture)
	h.add_child(pause)
	_cycle_boutons.append(pause)
	_cycle_texte = note(o, "", Color.WHITE)
	_cycle_texte.custom_minimum_size.y = 46.0


func _afficher_cycle() -> void:
	var ph := _cycle.temps()
	for i in _cycle_boutons.size() - 1:
		_cycle_boutons[i].set_pressed_no_signal(i == ph)
	_cycle_boutons[-1].text = "Pause" if _cycle.lecture else "Lecture"
	_cycle_texte.text = CycleBE.description(banc.E, ph)


func _page_resistance(o: Container) -> void:
	note(o, "100 % = limite de la pièce, à pleine charge et moteur chaud. Au-delà, elle s'use très vite ; plus loin encore, elle casse pendant un essai à fond. La fatigue s'accumule jusqu'à la reconstruction du moteur.")
	for x: Dictionary in BancBE.resistance(e.moteur, e.vehicule):
		var f := OutilsBE.t("FAILS", x.k)
		var nv: Array = NIVEAUX[x.lv]
		var txt := ""
		if x.lv != "ok":
			txt = ("%s Nm pour une boîte prévue pour %s Nm. " % [n(e.moteur.peakT), n(e.vehicule.gbxCap)] if x.k == "gearbox" else ("À pleine charge. " if x.k == "lean" else "Pire cas vers %s tr/min. " % n(x.rpm, -2))) \
				+ ("Cassera lors d'un essai à fond. " if x.lv == "break" else "") + "%s Remède : %s" % [f.cons, f.fix]
		var c := carte_prete(o, "%s · %s %% · %s" % [f.n, n(float(x.r) * 100.0), nv[0]], txt, [], [], nv[1])
		jauge(c.get_child(0) as Container, minf(1.0, float(x.r) / 1.5), nv[1])
	if not e.moteur.notes.is_empty():
		titre_section(o, "Points d'attention")
		for t: String in e.moteur.notes:
			note(o, "• " + t)


func _page_vie(o: Container) -> void:
	var E := e.moteur
	tuiles(o, [["Durée de vie estimée", n(E.life) + " km", "soit environ %s ans" % n(E.life / E.kmY)], ["Entretien par an", n(OutilsBE.rond(E.mYear / 10.0) * 10.0) + " €", "%s centimes au kilomètre" % n(E.mYear / E.kmY * 100.0, 1)],
		["Entretien sur sa vie", n(OutilsBE.rond(E.mLife / 100.0) * 100.0) + " €"], ["Reconstruction", n(E.rebuild) + " €", "en fin de vie"], ["Vidange", "tous les %s km" % n(E.oilInt), "conseillé : %s km" % n(E.oilRec)]])
	if not E.lifeF.is_empty():
		note(o, "Ce qui joue sur sa durée de vie : " + " · ".join(E.lifeF.slice(0, 6).map(func(x: Array) -> String: return "%s %s%s %%" % [x[0], "−" if float(x[1]) < 1.0 else "+", n(absf(1.0 - float(x[1])) * 100.0)])))
	titre_section(o, "Plan d'entretien")
	tableau(o, ["Opération", "Tous les", "Coût", "Par an"], E.maint.map(func(m: Dictionary) -> Array:
		return [str(m.n) + (" (%s)" % m.note if str(m.get("note", "")) != "" else ""), n(m.every) + " km", n(m.price) + " €", n(float(m.price) * E.kmY / float(m.every)) + " €" if m.get("inLife", true) else "après sa fin de vie"]))
	note(o, "Estimations pour un usage normal, prix d'un atelier indépendant, en euros d'aujourd'hui. L'intervalle de vidange et le kilométrage annuel se règlent dans « Entretien ».")
