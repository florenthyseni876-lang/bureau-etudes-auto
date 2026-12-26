class_name EcranEssais
extends EcranBE
## Essais de la voiture en conception (portage de js/11, 17, 25 et 26) : piste d'essai en 3D (400 m et 1 000 m départ arrêté, vitesse
## stabilisée), endurance de dizaines de milliers de kilomètres en accéléré, fiche technique. Ce qui casse ici est un prototype.
##
##   EcranEssais.ouvrir(car)      (voiture de car.marque.S, ou du projet donné)

const DUREE_ENDURANCE := 9.0

var essai: EssaisBE
var piste: PisteBE
var course := {}                  ## départ arrêté en cours : {distance, t, i, k, d}
var _dernier := 0
var _hud: Label
var _liste_decor: OptionButton
var _liste_vue: OptionButton
var _barre: ProgressBar
var _message: Label
var _courbe: GrapheBE
var _bouton_rouler: Button
var _visee: HSlider
var _visee_titre: Label
var _histo: Array = []
var _suivi := 0.0
var _son: SonEssaiBE
var _distance := 300000
var _conduite := "normale"
var _entretien := "suivi"
var _endu := {}                   ## endurance en cours : {plan, t, i, dernier}
var _endu_boite: VBoxContainer
var _endu_lancer: Button
var _compteur: Label
var _avance: ProgressBar
var _usures: Array = []
var _journal: Label
var _lignes: PackedStringArray = []


static func ouvrir(p_car: Carriere, projet: EntrepriseBE = null) -> EcranEssais:
	var p := EcranEssais.new()
	p._preparer(p_car, "Essais de « %s »" % (projet if projet else p_car.marque).S.name, [["Piste d'essai", p._page_piste], ["Endurance", p._page_endurance], ["Fiche technique", p._page_fiche]], projet)
	p.essai = EssaisBE.new(p.e.S.duplicate(true), p.e.usure)
	p._son = SonEssaiBE.new(p.essai.E)
	p.add_child(p._son)
	p.bouton_pied("Lancer le 400 m", p.depart.bind(400), true)
	p.bouton_pied("Lancer le 1 000 m", p.depart.bind(1000))
	p.bouton_pied("Couper le son", func() -> void: p._son.muet = not p._son.muet)
	p.bouton_pied("Fermer", p.fermer)
	Interface.ouvrir(p)
	for i in 3:
		p.remplir(i)
	return p


# ═══════════ Piste ═══════════

func _page_piste(o: Container) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	o.add_child(h)
	var g := VBoxContainer.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("separation", 6)
	h.add_child(g)
	piste = PisteBE.new()
	piste.custom_minimum_size = Vector2(560, 420)
	g.add_child(piste)
	piste.preparer(essai.S, essai.E, essai.C)
	_hud = Label.new()
	_hud.add_theme_font_size_override("font_size", 19)
	g.add_child(_hud)
	_barre = ProgressBar.new()
	_barre.show_percentage = false
	_barre.custom_minimum_size.y = 8.0
	_barre.max_value = essai.E.limiter
	g.add_child(_barre)
	var d := VBoxContainer.new()
	d.custom_minimum_size.x = 400.0
	d.add_theme_constant_override("separation", 7)
	h.add_child(d)
	_liste_decor = _options(d, "Décor", PisteBE.DECORS, piste.decor, regler_decor)
	_liste_vue = _options(d, "Point de vue", PisteBE.VUES, piste.vue, regler_vue)
	_visee_titre = Label.new()
	d.add_child(_visee_titre)
	_visee = HSlider.new()
	_visee.min_value = 30.0
	_visee.max_value = 300.0
	_visee.step = 5.0
	_visee.value = 130.0
	_visee.focus_mode = Control.FOCUS_ALL
	_visee.custom_minimum_size.y = 24.0
	_visee.value_changed.connect(func(_v: float) -> void: _titre_visee())
	d.add_child(_visee)
	_titre_visee()
	_bouton_rouler = _bouton("Rouler à vitesse stabilisée", rouler)
	d.add_child(_bouton_rouler)
	_message = note(d, "Départ arrêté, pied au plancher, en temps réel.", Color.WHITE)
	_message.custom_minimum_size.y = 84.0
	if not essai.pannes().is_empty():
		note(d, "▲ Panne en cours, provoquée au banc : %s. Réparez-la au banc." % ", ".join(essai.pannes()).to_lower(), ORANGE)
	_courbe = GrapheBE.courbes([], "secondes", 170.0)
	d.add_child(_courbe)
	_afficher(0.0, 0.0, 0.0, 0, essai.E.idle)


func _options(o: Container, nom: String, l: Array, actuel: String, action: Callable) -> OptionButton:
	var h := HBoxContainer.new()
	o.add_child(h)
	var t := Label.new()
	t.text = nom
	t.custom_minimum_size.x = 120.0
	h.add_child(t)
	var ob := OptionButton.new()
	ob.custom_minimum_size.y = 36.0
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for x: Array in l:
		ob.add_item(x[1])
		ob.set_item_metadata(ob.item_count - 1, x[0])
		if x[0] == actuel:
			ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(i: int) -> void: action.call(ob.get_item_metadata(i)))
	h.add_child(ob)
	return ob


## Décor et point de vue : la piste et sa liste changent toujours ensemble.
func regler_decor(k: String) -> void:
	piste.choisir_decor(k)
	_accorder(_liste_decor, k)


func regler_vue(k: String) -> void:
	piste.choisir_vue(k)
	_accorder(_liste_vue, k)


static func _accorder(ob: OptionButton, k: String) -> void:
	for i in ob.item_count:
		if ob.get_item_metadata(i) == k:
			ob.select(i)


func _titre_visee() -> void:
	_visee_titre.text = "Vitesse visée : %d km/h" % int(_visee.value)


func _afficher(t: float, v: float, x: float, g: int, rpm: float) -> void:
	_hud.text = "%s s   ·   %s km/h   ·   %s   ·   %s tr/min   ·   %s" % [n(t, 2 if t < 100.0 else 0), n(v), "CVT" if essai.C.cvt else "rapport %d" % (g + 1), n(rpm, -2), n(x) + " m" if x < 10000.0 else n(x / 1000.0, 1) + " km"]
	_barre.value = rpm


func _refuser_casse() -> bool:
	if essai.casse.is_empty():
		return false
	_annoncer()
	return true


## Départ arrêté sur 400 ou 1 000 m : l'essai est déjà calculé, il est rejoué en temps réel.
func depart(distance: int) -> void:
	if _refuser_casse():
		return
	choisir_onglet(0)
	_arreter_roulage()
	course = essai.depart_arrete(distance)
	course.distance = distance
	course.t = 0.0
	_message.text = "Essai en cours…"


func rouler() -> void:
	if not essai.r.is_empty():
		_arreter_roulage()
		_message.text = "Roulage arrêté."
		return
	if _refuser_casse():
		return
	course = {}
	essai.rouler()
	_histo = [[0.0, 0.0]]
	_bouton_rouler.text = "Arrêter le roulage"


func _arreter_roulage() -> void:
	essai.r = {}
	_bouton_rouler.text = "Rouler à vitesse stabilisée"


func _process(delta: float) -> void:
	if essai == null or not visible or piste == null:
		return
	var dt := minf(delta, 0.05)
	if not _endu.is_empty():
		_avancer_endurance(delta)
	if not course.is_empty():
		_avancer_depart(delta)
	elif not essai.r.is_empty():
		_avancer_roulage(dt)
	else:
		_son.regler(essai.casse.is_empty(), essai.E.idle, 0.0)


func _avancer_depart(delta: float) -> void:
	course.t += delta
	var i := mini(int(course.i), int(float(course.t) / 0.05))
	var p: Dictionary = essai.C.trace[i]
	var q: Dictionary = essai.C.trace[mini(int(course.i), i + 1)]
	var f := clampf(float(course.t) / 0.05 - i, 0.0, 1.0)      # la trace est au vingtième de seconde : interpolée pour l'image
	piste.avancer(lerpf(p.x, q.x, f), lerpf(p.v, q.v, f), p.rpm, delta)
	_son.regler(true, p.rpm, 1.0)
	_afficher(p.t, p.v, p.x, p.g, p.rpm)
	_suivi -= delta
	if _suivi <= 0.0 or i >= int(course.i):
		_suivi = 0.1
		_tracer(essai.C.trace.slice(0, i + 1).map(func(z: Dictionary) -> Array: return [z.t, z.v]))
	if i < int(course.i):
		return
	var c := course
	course = {}
	essai.dmg = c.d
	if c.k != "":
		_message.text = "Casse à %s km/h et %s tr/min, après %s s et %s m." % [n(p.v), n(p.rpm, -1), n(p.t, 1), n(p.x)]
		essai.casser(c.k, p.rpm, p.v)
		_annoncer()
		return
	var t := essai.C.temps
	var k := str(c.distance)
	_message.text = "%s m en %s s, à %s km/h au passage de la ligne." % [n(c.distance), n(t["t" + k], 2), n(t["v" + k])] if t.has("t" + k) else "Le véhicule n'a pas bouclé les %s m en une minute." % n(c.distance)
	var pire := ""
	for x: String in essai.dmg:
		if pire == "" or float(essai.dmg[x]) > float(essai.dmg[pire]):
			pire = x
	if pire != "" and float(essai.dmg[pire]) > 0.02:
		_message.text += " Fatigue accumulée : %s %% (%s)." % [n(float(essai.dmg[pire]) * 100.0), str(OutilsBE.t("FAILS", pire).n).to_lower()]


func _avancer_roulage(dt: float) -> void:
	var x0 := float(essai.r.x)
	essai.avancer(dt, _visee.value)
	var r := essai.r
	if r.is_empty():
		_message.text = "Casse à %s km/h, à %s tr/min." % [n(essai.casse.v), n(essai.casse.rpm, -1)]
		_bouton_rouler.text = "Rouler à vitesse stabilisée"
		_annoncer()
		return
	var v := float(r.v) * 3.6
	piste.avancer(r.x, v, r.rpm, dt)
	_son.regler(true, r.rpm, r.charge)
	_afficher(r.t, v, r.x, r.g, r.rpm)
	_suivi -= dt
	if _suivi > 0.0 or float(r.x) == x0 and float(r.t) > 1.0:
		return
	_suivi = 0.3
	_histo.append([r.t, v])
	if _histo.size() > 200:
		_histo.pop_front()
	_tracer(_histo.map(func(z: Array) -> Array: return [float(z[0]) - float(_histo[0][0]), z[1]]))
	var vt := minf(_visee.value, essai.C.vmax)
	match int(r.mode):
		0:
			_message.text = "Accélération vers %s km/h%s…" % [n(vt), " (vitesse maximale du véhicule)" if _visee.value > essai.C.vmax else ""]
		2:
			_message.text = "Ralentissement vers %s km/h…" % n(vt)
		_:
			_message.text = "Stabilisé à %s km/h%s · charge du moteur %s %% · %s l/100 km. Le roulage continue jusqu'à ce que vous l'arrêtiez." % [n(v), "" if essai.C.cvt else " en %d%s" % [int(r.g) + 1, "e" if int(r.g) > 0 else "re"], n(float(r.charge) * 100.0), n(essai.consommation(), 1)]


func _tracer(points: Array) -> void:
	_courbe.montrer_courbes([{"nom": "Vitesse", "unite": "km/h", "couleur": BLEU, "points": points}], "secondes")


func _annoncer() -> void:
	var c := essai.casse
	EcranBanc.annoncer_casse(str(c.k), ("pendant l'essai, à %s km/h et %s tr/min" % [n(c.v), n(c.rpm, -1)]) if c.has("v") else "au banc, à %s tr/min" % n(c.rpm, -1), essai.prix_reparation(), func() -> void:
		essai.reparer()
		_message.text = "Remise en état terminée : la voiture peut repartir.")


# ═══════════ Endurance ═══════════

func _page_endurance(o: Container) -> void:
	note(o, "Faites rouler la voiture très longtemps, en accéléré, pour vérifier la durée de vie du moteur (annoncée à %s km) et le coût réel de l'entretien." % n(essai.E.life))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	o.add_child(h)
	for x: Array in [["Distance", EssaisBE.DISTANCES.map(func(k: int) -> Array: return [str(k), n(k) + " km"]), str(_distance), func(k: String) -> void: _distance = int(k)],
			["Conduite", EssaisBE.CONDUITES.keys().map(func(k: String) -> Array: return [k, "%s : %s" % [EssaisBE.CONDUITES[k][0], str(EssaisBE.CONDUITES[k][2]).to_lower()]]), _conduite, func(k: String) -> void: _conduite = k],
			["Entretien", EssaisBE.ENTRETIENS.keys().map(func(k: String) -> Array: return [k, "%s : %s" % [EssaisBE.ENTRETIENS[k][0], str(EssaisBE.ENTRETIENS[k][1]).to_lower()]]), _entretien, func(k: String) -> void: _entretien = k]]:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		_options(v, x[0], x[1], x[2], x[3])
	for v: Node in h.get_children():      # libellé au-dessus de la liste : trois colonnes tiennent sans couper les textes
		var li := v.get_child(0)
		var t := li.get_child(0)
		li.remove_child(t)
		v.add_child(t)
		v.move_child(t, 0)
		(li.get_child(0) as OptionButton).fit_to_longest_item = false
		(li.get_child(0) as OptionButton).clip_text = true
	_endu_lancer = _bouton("Lancer l'endurance", lancer_endurance)
	_endu_lancer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	o.add_child(_endu_lancer)
	_endu_boite = VBoxContainer.new()
	_endu_boite.add_theme_constant_override("separation", 8)
	o.add_child(_endu_boite)


func lancer_endurance() -> void:
	if _refuser_casse() or not _endu.is_empty():
		return
	course = {}
	_arreter_roulage()
	_endu = {"plan": essai.endurance(_distance, _conduite, _entretien, randf), "t": 0.0, "i": 0, "dernier": 0.0}
	_lignes = []
	_endu_lancer.disabled = true
	_endu_lancer.text = "Endurance en cours, en accéléré…"
	for x in _endu_boite.get_children():
		x.queue_free()
	_compteur = Label.new()
	_compteur.add_theme_font_size_override("font_size", 34)
	_endu_boite.add_child(_compteur)
	_avance = ProgressBar.new()
	_avance.max_value = 1.0
	_avance.show_percentage = false
	_avance.custom_minimum_size.y = 8.0
	_endu_boite.add_child(_avance)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	_endu_boite.add_child(h)
	var g := VBoxContainer.new()
	g.custom_minimum_size.x = 420.0
	h.add_child(g)
	titre_section(g, "Usure des organes")
	_usures.clear()
	for org: Dictionary in (_endu.plan.organes as Array).slice(0, 7):
		var l := ligne(g, org.n, "")
		jauge(g, 0.0, VERT)
		_usures.append([org, l.get_child(1), g.get_child(-1)])
	var d := VBoxContainer.new()
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(d)
	titre_section(d, "Journal de bord")
	_journal = note(d, "")


func _avancer_endurance(delta: float) -> void:
	var p: Dictionary = _endu.plan
	_endu.t += delta
	var f := clampf(float(_endu.t) / DUREE_ENDURANCE, 0.0, 1.0)
	var km := float(p.cible) * (2.0 * f * f if f < 0.5 else 1.0 - pow(-2.0 * f + 2.0, 2.0) / 2.0)
	_compteur.text = n(km, -2) + " km"
	_avance.value = f
	var ev: Array = p.ev
	while int(_endu.i) < ev.size() and float(ev[_endu.i].km) <= km:
		var x: Dictionary = ev[_endu.i]
		_endu.i += 1
		if x.t == "death":
			_endu.dernier = x.km
		var nom := str(x.n).to_lower()
		if x.t != "maint" or nom.contains("distribution") or nom.contains("turbo") or nom.contains("chaîne"):   # les vidanges ne sont pas notées
			_lignes.insert(0, "%s km · %s · %s" % [n(x.km, -2), x.n, _argent(x.c)])
	_journal.text = "\n".join(_lignes.slice(0, 12)) if not _lignes.is_empty() else "Rien à signaler."
	for u: Array in _usures:
		var org: Dictionary = u[0]
		var depuis := km - float(_endu.dernier)
		var w := clampf((depuis if org.fatal else fmod(depuis, maxf(1.0, float(org.life)))) / maxf(1.0, float(org.life)), 0.0, 1.0)
		(u[1] as Label).text = n(w * 100.0) + " %"
		(u[2] as ProgressBar).value = w
		((u[2] as ProgressBar).get_theme_stylebox("fill") as StyleBoxFlat).bg_color = ROUGE if w > 0.85 else (ORANGE if w > 0.6 else VERT)
	if f < 1.0:
		return
	_endu = {}
	_endu_lancer.disabled = false
	_endu_lancer.text = "Relancer l'endurance"
	var v := essai.verdict(p)
	var bilan := VBoxContainer.new()
	bilan.add_theme_constant_override("separation", 8)
	_endu_boite.add_child(bilan)
	_endu_boite.move_child(bilan, 0)
	carte(bilan, v[0], v[1], [], [], VERT if v[2] else ORANGE)
	var total := float(p.entretien) + float(p.reparations)
	var ent := ev.filter(func(x: Dictionary) -> bool: return x.t == "maint").size()
	tuiles(bilan, [["Entretien courant", _argent(p.entretien), "%d opération%s" % [ent, "s" if ent > 1 else ""]], ["Réparations", _argent(p.reparations), "%d panne%s" % [ev.size() - ent, "s" if ev.size() - ent > 1 else ""]], ["Coût total", _argent(total)], ["Aux 1 000 km", _argent(total / float(p.cible) * 1000.0), "hors carburant"]])


func _argent(x: float) -> String:
	return e.argent_brut(x)


# ═══════════ Fiche ═══════════

func _page_fiche(o: Container) -> void:
	var C := essai.C
	var f := RichTextLabel.new()
	f.fit_content = true
	f.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var l := essai.fiche().split("\n")
	f.text = l[0] + "\n" + "\n".join(Array(l.slice(1)).map(func(t: String) -> String: return "%s : %s" % [t.left(14).strip_edges(), t.substr(14)]))
	o.add_child(f)
	boutons_ligne(o, [["Copier la fiche", func() -> void:
		DisplayServer.clipboard_set(essai.fiche())
		Interface.notifier("Fiche technique copiée.", "bien")]])
	titre_section(o, "À quel usage convient-elle ?")
	note(o, "Cette voiture se place le mieux en %s, avec %s points sur 100." % [str(C.best[0]).to_lower(), n(C.best[1])])
	for k: String in C.seg:
		ligne(o, k, n(C.seg[k]) + " / 100")
		jauge(o, float(C.seg[k]) / 100.0, VERT if k == C.best[0] else BLEU)
	titre_section(o, "Prix de revient")
	for k: String in C.costs:
		ligne(o, k, _argent(C.costs[k]))
	ligne(o, "Total de fabrication", _argent(C.cost))
	mots_expliques(o)
