class_name MenuTuning
extends RefCounted
## Menu de personnalisation (js/58 §6) : aperçu 3D et statistiques à gauche, onglets à droite. « Voir » essaie une pièce sur
## l'aperçu sans rien acheter ; le prix pose la pièce sur la vraie voiture.

const ONGLETS := ["Performances", "Style", "Peinture", "Jantes", "Bilan"]

var t: Tuning
var zone := ""
var p: Panneau
var apercu: ApercuVoiture
var essai := {}                 ## élément essayé sur l'aperçu, {} = aucun
var peinture := {"k": "paint", "f": "brillant", "c": 0x1f3a8a, "c2": null}
var film := {"k": "wrap", "t": "satin", "c": 0x101114}
var jantes := {"k": "wheels", "m": "etoile5", "i": 16, "c": 0xc4c8ce}
var _stats: VBoxContainer
var _message: Label
var _zones := {}
var _demande := {}              ## configuration dont le bilan se calcule


func ouvrir(p_t: Tuning, p_zone: String) -> Panneau:
	t = p_t
	zone = p_zone
	var cp := t.capacites(zone)
	p = Panneau.creer("Personnalisation · %s" % Catalogues.voiture(t.modele()).get("nom_complet", ""), "", 1180.0, 660.0)
	p.set_meta("menu", self)
	if t.cfg().wheels:
		jantes.merge(t.cfg().wheels, true)
	else:
		jantes.i = mini(ReglesTuning.jante_max(t.modele()), int(ReglesTuning.base(t.modele()).inch) + 1)
	for o: String in ONGLETS:
		_zones[o] = p.onglet(o)
	# l'aperçu prend place à gauche des onglets
	var boite := HBoxContainer.new()
	boite.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boite.add_theme_constant_override("separation", 16)
	var colonne := p._onglets.get_parent()
	colonne.add_child(boite)
	colonne.move_child(boite, p._onglets.get_index())
	var gauche := VBoxContainer.new()
	gauche.custom_minimum_size.x = 440
	boite.add_child(gauche)
	p._onglets.reparent(boite)
	p._onglets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	apercu = ApercuVoiture.creer(t.modele(), t.jeu.voiture.couleur)
	gauche.add_child(apercu)
	var vues := HBoxContainer.new()
	gauche.add_child(vues)
	for v: String in ApercuVoiture.VUES:
		var b := _petit(v, func() -> void: apercu.regarder(v))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vues.add_child(b)
	# message, statistiques et avertissements défilent si la fenêtre est basse
	var defil := ScrollContainer.new()
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defil.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauche.add_child(defil)
	var bas := VBoxContainer.new()
	bas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defil.add_child(bas)
	_message = Label.new()
	_message.visible = false
	_message.add_theme_color_override("font_color", Color("ffd466"))
	_message.add_theme_font_size_override("font_size", 15)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bas.add_child(_message)
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 0)
	bas.add_child(_stats)
	p.bouton_pied("Fermer", p.fermer)
	p.choisir_onglet(0 if cp.sport else 1)
	p._onglets.tab_changed.connect(func(_i: int) -> void:
		if not essai.is_empty():
			essai = {}
			rafraichir())
	Interface.ouvrir(p)
	rafraichir()
	(func() -> void:
		if is_instance_valid(p):
			p.focus_contenu()).call_deferred()
	return p


static func _petit(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(action)
	return b


## Configuration montrée par l'aperçu : la voiture, plus l'élément essayé.
func config_apercu() -> Dictionary:
	return t.cfg() if essai.is_empty() else ReglesTuning.appliquer(t.cfg(), essai)


func essayer(it: Dictionary) -> void:
	essai = {} if it == essai else it.duplicate()
	rafraichir()


func acheter(it: Dictionary) -> void:
	var r := t.poser(it, zone)
	essai = {}
	_message.text = r.msg
	rafraichir()


func deposer(sl: String) -> void:
	t.deposer(sl)
	essai = {}
	_message.text = "%s : retour à l’origine." % PanneauxTuning.nom_emplacement(sl)
	rafraichir()


func rafraichir() -> void:
	p._lbl_sous_titre.visible = true
	p._lbl_sous_titre.text = "%s · %s/h · préparation niveau %d · %s" % [t.capacites(zone).nom, Partie.euros(t.capacites(zone).taux), t.carriere.niveau("preparation"), Partie.euros(Partie.argent)]
	_message.visible = _message.text != ""
	apercu.montrer(config_apercu())
	_remplir_stats()
	for o: String in ONGLETS:
		var z: VBoxContainer = _zones[o]
		var focus := p.get_viewport().gui_get_focus_owner() if p.is_inside_tree() else null
		var rang := z.find_children("*", "Button", true, false).find(focus) if focus is Button and z.is_ancestor_of(focus) else -1
		for b in z.find_children("*", "Button", true, false):
			p._boutons.erase(b)   # la liste du panneau ne doit pas garder de boutons libérés
		for c in z.get_children():
			z.remove_child(c)
			c.queue_free()
		p.plus_tard(z, _remplir_onglet.bind(o, z))
		if rang >= 0:   # manette et clavier : le choix reste au même endroit après un achat, un essai ou une couleur
			_rendre_focus(z, rang)


func _remplir_onglet(o: String, z: VBoxContainer) -> void:
	match o:
		"Performances":
			_onglet_pieces(z, ReglesTuning.ORDRE_PERF)
		"Style":
			_onglet_pieces(z, ReglesTuning.ORDRE_STYLE)
		"Peinture":
			_onglet_peinture(z)
		"Jantes":
			_onglet_jantes(z)
		"Bilan":
			_onglet_bilan(z)


## Le bouton de même rang (les textes se répètent : « Voir », pastilles sans texte), ou le plus proche encore actif.
func _rendre_focus(z: Control, rang: int) -> void:
	p.terminer_boutons(z, rang + 1)
	var tous := z.find_children("*", "Button", true, false)
	for ecart in tous.size() + 1:
		for i: int in [rang - ecart, rang + ecart]:
			if i >= 0 and i < tous.size() and not (tous[i] as Button).disabled:
				(tous[i] as Button).grab_focus()
				return


# ═══════════ Statistiques ═══════════

## Les chiffres d'une pièce essayée se calculent dans un autre fil : les précédents restent affichés en attendant.
func _remplir_stats() -> void:
	if not Panneau.immediat and not ReglesTuning.connu(t.modele(), config_apercu()) and _demande != config_apercu():
		_demande = config_apercu().duplicate(true)
		ReglesTuning.prevoir(t.modele(), _demande, func() -> void:
			if is_instance_valid(p) and p.is_inside_tree():
				_remplir_stats())
		return
	for c in _stats.get_children():
		c.queue_free()
	var a := t.bilan()
	var b := ReglesTuning.bilan(t.modele(), config_apercu())
	for l: Array in [["Puissance", a.ch, b.ch, "ch", true, 350.0], ["Couple", a.nm, b.nm, "N·m", true, 450.0], ["Poids", a.mass, b.mass, "kg", false, 2000.0],
			["0 à 100", a.t100, b.t100, "s", false, 16.0], ["Vitesse maxi", a.vmax, b.vmax, "km/h", true, 330.0], ["Freinage", a.brake * 100.0, b.brake * 100.0, "%", true, 220.0],
			["Tenue", a.turn * 100.0, b.turn * 100.0, "%", true, 175.0], ["Fiabilité", a.rel, b.rel, "%", true, 100.0], ["Bruit", a.db, b.db, "dB", false, 120.0]]:
		_stats.add_child(_ligne_stat(l))
	if not b.legal.is_empty():
		var n := Label.new()
		n.text = "⚠ " + " · ".join(b.legal.map(func(x: Dictionary) -> String: return x.txt))
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.add_theme_font_size_override("font_size", 13)
		n.add_theme_color_override("font_color", Color(PanneauxTuning.ORANGE))
		_stats.add_child(n)


func _ligne_stat(l: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	var nom := Label.new()
	nom.text = l[0]
	nom.custom_minimum_size.x = 100
	nom.add_theme_font_size_override("font_size", 13)
	h.add_child(nom)
	var avant := float(l[1])
	var apres := float(l[2])
	var haut := maxf(float(l[5]), maxf(avant, apres) * 1.05)
	var mieux: bool = (apres > avant) == bool(l[4])
	var barre := Control.new()
	barre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barre.custom_minimum_size.y = 8
	barre.draw.connect(func() -> void:
		var y := barre.size.y * 0.5 - 4.0
		barre.draw_rect(Rect2(0, y, barre.size.x, 8), Color(1, 1, 1, 0.1))
		barre.draw_rect(Rect2(0, y, barre.size.x * minf(avant, apres) / haut, 8), Color(0.23, 0.54, 1.0))
		barre.draw_rect(Rect2(barre.size.x * minf(avant, apres) / haut, y, barre.size.x * absf(apres - avant) / haut, 8), Color(PanneauxTuning.VERT if mieux else PanneauxTuning.ORANGE)))
	h.add_child(barre)
	var v := Label.new()
	var dec := 1 if l[3] == "s" else 0
	var d := apres - avant
	v.text = "%s %s%s" % [PanneauxTuning.virgule(apres, dec), l[3], "" if absf(d) < 0.05 else "  (%s%s)" % ["+" if d > 0.0 else "−", PanneauxTuning.virgule(absf(d), dec)]]
	v.custom_minimum_size.x = 130
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 13)
	if absf(d) >= 0.05:
		v.add_theme_color_override("font_color", Color(PanneauxTuning.VERT if mieux else PanneauxTuning.ORANGE))
	h.add_child(v)
	return h


# ═══════════ Onglets ═══════════

func _titre(z: Container, texte: String) -> void:
	var l := Label.new()
	l.text = texte
	l.add_theme_color_override("font_color", Color("ffd466"))
	l.add_theme_font_size_override("font_size", 17)
	z.add_child(l)


func _detail(o: Dictionary) -> String:
	if o.stock:
		return "pièce dans le stock de l’atelier · %d min · niveau %d%s" % [o.time, o.niv, "\n" + str(o.why[0]) if not o.ok and not o.why.is_empty() else ""]
	return "%s %s%s · %d min · niveau %d%s" % ["pièce" if o.lieu != "style" or not (o.booth or str(o.nom).begins_with("Covering")) else "fournitures", Partie.euros(o.part), " + pose " + Partie.euros(o.labor) if o.labor > 0.0 else " · pose par vos soins", o.time, o.niv,
		"\n" + str(o.why[0]) if not o.ok and not o.why.is_empty() else ""]


func _boutons_achat(it: Dictionary, o: Dictionary) -> Array:
	var commande := []
	if it.k == "part" and t.capacites(zone).diy and t.clients.payeur(zone) != "" and not o.stock:
		var n := t.jeu.atelier.stock.en_commande(zone, Catalogues.TUNE + str(it.id))
		commande = [["En commande" if n > 0 else "Commander", func() -> void:
			_message.text = t.commander(it.id, zone)
			rafraichir(), n == 0 and o.ok]]
	return commande + [["Masquer" if essai == it else "Voir", essayer.bind(it)], ["Acheter · " + Partie.euros(o.total), acheter.bind(it), o.ok and Partie.argent >= o.total]]


func _onglet_pieces(z: Container, ordre: Array) -> void:
	var ev: bool = ReglesTuning.base(t.modele()).ev
	for sl: String in ordre:
		var liste := ReglesTuning.pieces_de(sl).filter(func(x: Dictionary) -> bool: return not (ev and x.ice))
		if liste.is_empty():
			continue
		_titre(z, PanneauxTuning.nom_emplacement(sl))
		for x: Dictionary in liste:
			if t.cfg().p.get(sl, "") == x.id:
				p.carte(z, MotsTuning.nom(x), MotsTuning.texte(x), [], [["Déposer", deposer.bind(sl)]], Color(PanneauxTuning.VERT))
			else:
				var it := {"k": "part", "id": x.id}
				var o := t.offre(it, zone)
				p.carte(z, MotsTuning.nom(x), MotsTuning.texte(x) + "\n" + _detail(o), [], _boutons_achat(it, o), Color("ffb800") if essai == it else Color(0, 0, 0, 0))
		if sl == "susp" and t.cfg().p.get("susp", "") == "sus2":
			_reglage_chassis(z)
		if sl == "neon" and t.cfg().p.has("neon"):
			_pastilles(z, Catalogues.tuning().couleurs, t.cfg().neon, func(c: int) -> void:
				t.regler_neon(c)
				rafraichir())


func _reglage_chassis(z: Container) -> void:
	for r: Array in [["Hauteur de caisse", "h", -6.0, 1.0, 1.0], ["Dureté", "stiff", 0.0, 1.0, 0.05]]:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.custom_minimum_size.x = 260
		var dire := func(v: float) -> void:
			l.text = "%s : %s" % [r[0], "%+d cm" % int(v) if r[1] == "h" else "%d %%" % int(roundf(v * 100.0))]
		dire.call(float(t.cfg()[r[1]]))
		h.add_child(l)
		var s := HSlider.new()
		s.min_value = r[2]
		s.max_value = r[3]
		s.step = r[4]
		s.value = t.cfg()[r[1]]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.value_changed.connect(func(v: float) -> void:
			dire.call(v)
			t.regler_chassis(v if r[1] == "h" else float(t.cfg().h), v if r[1] == "stiff" else float(t.cfg().stiff))
			apercu.montrer(config_apercu())
			_remplir_stats())
		h.add_child(s)
		z.add_child(h)


## Pastilles de couleur : [[nom, 0xRRGGBB]…].
func _pastilles(z: Container, liste: Array, actuelle: Variant, choisir: Callable) -> void:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	z.add_child(g)
	for x: Array in liste:
		var c := int(x[1])
		var b := Button.new()
		b.custom_minimum_size = Vector2(34, 34)
		b.tooltip_text = x[0]
		b.set_meta("couleur", c)
		for e: String in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = RenduTuning.couleur(c)
			sb.set_corner_radius_all(17)
			sb.set_border_width_all(3 if e != "normal" or (actuelle != null and int(actuelle) == c) else 1)
			sb.border_color = Color("ffb800") if actuelle != null and int(actuelle) == c else (Color.WHITE if e != "normal" else Color(1, 1, 1, 0.35))
			sb.draw_center = e != "focus"
			b.add_theme_stylebox_override(e, sb)
		b.pressed.connect(func() -> void: choisir.call(c))
		g.add_child(b)


## Rangée de choix exclusifs : [[texte, valeur]…].
func _choix(z: Container, liste: Array, actuel: Variant, choisir: Callable) -> void:
	var g := HFlowContainer.new()
	z.add_child(g)
	for x: Array in liste:
		var b := _petit(x[0], func() -> void: choisir.call(x[1]))
		if x[1] == actuel:
			b.add_theme_color_override("font_color", Color("ffb800"))
		g.add_child(b)


func _onglet_peinture(z: Container) -> void:
	var tt := Catalogues.tuning()
	var maj := func() -> void:
		essai = peinture.duplicate()
		rafraichir()
	_titre(z, "Finition")
	_choix(z, tt.peintures.keys().map(func(f: String) -> Array: return [tt.peintures[f].nom, f]), peinture.f, func(f: String) -> void:
		peinture.f = f
		maj.call())
	_titre(z, "Couleur")
	_pastilles(z, tt.couleurs, peinture.c, func(c: int) -> void:
		peinture.c = c
		maj.call())
	_titre(z, "Toit")
	_choix(z, [["Comme la caisse", false], ["D’une autre couleur", true]], peinture.c2 != null, func(oui: bool) -> void:
		peinture.c2 = 0x101114 if oui else null
		maj.call())
	if peinture.c2 != null:
		_pastilles(z, tt.couleurs, peinture.c2, func(c: int) -> void:
			peinture.c2 = c
			maj.call())
	var o := t.offre(peinture, zone)
	p.carte(z, o.nom, _detail(o) + " · cabine de peinture", [], ([["Retirer", deposer.bind("paint")]] if t.cfg().paint else []) + _boutons_achat(peinture, o), Color("ffb800"))
	_titre(z, "Film adhésif")
	_pastilles(z, tt.couleurs, film.c, func(c: int) -> void:
		film.c = c
		if essai.get("k", "") == "wrap":
			essai.c = c
		rafraichir())
	for w: String in tt.films:
		var it := {"k": "wrap", "t": w, "c": film.c}
		var of := t.offre(it, zone)
		var pose: bool = t.cfg().wrap != null and t.cfg().wrap.t == w
		p.carte(z, tt.films[w].nom, _detail(of), [], ([["Retirer", deposer.bind("wrap")]] if pose else []) + _boutons_achat(it, of), Color(PanneauxTuning.VERT) if pose else Color(0, 0, 0, 0))


func _onglet_jantes(z: Container) -> void:
	var tt := Catalogues.tuning()
	var maj := func() -> void:
		essai = jantes.duplicate()
		apercu.regarder("Roue")
		rafraichir()
	var origine := int(ReglesTuning.base(t.modele()).inch)
	_titre(z, "Modèle")
	_choix(z, tt.jantes.keys().map(func(m: String) -> Array: return [tt.jantes[m].nom, m]), jantes.m, func(m: String) -> void:
		jantes.m = m
		maj.call())
	_titre(z, "Taille (d’origine %d pouces)" % origine)
	_choix(z, PanneauxTuning.TAILLES.filter(func(i: int) -> bool: return i <= ReglesTuning.jante_max(t.modele()) and i >= maxi(14, origine - 2)).map(func(i: int) -> Array: return ["%d″" % i, i]), jantes.i, func(i: int) -> void:
		jantes.i = i
		maj.call())
	_titre(z, "Couleur")
	_pastilles(z, ReglesTuning.COULEURS_JANTES, jantes.c, func(c: int) -> void:
		jantes.c = c
		maj.call())
	var o := t.offre(jantes, zone)
	p.carte(z, o.nom, _detail(o), [], ([["Retirer", deposer.bind("wheels")]] if t.cfg().wheels else []) + _boutons_achat(jantes, o), Color("ffb800"))
	p.texte(z, "[color=#c8ccd2]Plus les jantes sont grandes, plus le pneu est bas : la tenue de route gagne un peu, le poids aussi.[/color]")


func _onglet_bilan(z: Container) -> void:
	p.carte(z, "Mesures et contrôles", "", [["Contrôle technique", "valable encore %d jours" % t.jours_ct() if t.jours_ct() > 0 else "non passé"]], [
		["Banc de puissance", func() -> void: PanneauxTuning.banc(t), t.capacites(zone).bench],
		["Contrôle technique · " + Partie.euros(Tuning.PRIX_CT), func() -> void:
			_message.text = t.controle_technique().msg
			rafraichir()]])
	for x: Dictionary in t.bilan().legal:
		p.texte(z, "[color=%s]%s[/color]\n%s" % [PanneauxTuning.ORANGE, x.txt, x.fix])
	var l := PanneauxTuning.lignes_montees(t.cfg())
	_titre(z, "Pièces montées (%d)" % l.size())
	if l.is_empty():
		p.texte(z, "Votre voiture est d’origine.")
	for x: Array in l:
		p.carte(z, x[1], PanneauxTuning.nom_emplacement(x[0]), [], [["Déposer", deposer.bind(x[0])]])
