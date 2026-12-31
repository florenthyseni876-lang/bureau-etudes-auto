class_name JournalBE
extends EcranBE
## Journal qui essaie un nouveau modèle (portage de js/22 showJournal, longReview), en double page : à gauche l'essai exclusif, à droite la
## fiche technique, les autres critiques, le verdict et son effet sur les ventes.

const ENCRE := Color(0.13, 0.12, 0.11)
const ENCRE_2 := Color(0.36, 0.34, 0.31)
const PAPIER := Color(0.955, 0.935, 0.885)

var modele := {}
var _lecteur: AudioStreamPlayer
var _tache := -1
var _son: AudioStreamWAV


static func ouvrir(ecran: EcranBE, m: Dictionary) -> JournalBE:
	var p := JournalBE.new()
	p.car = ecran.car
	p.e = ecran.e
	p.modele = m
	p._construire("%s %d · essai exclusif" % [EntrepriseBE.TRIMESTRES[int(m.press.q)], int(m.press.y)], 1180.0, 700.0)
	p._lbl_titre.text = titre_de(m)
	p._pages()
	p.bouton_pied("Refermer le journal", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func titre_de(m: Dictionary) -> String:
	var x := float(m.press.list[0].note)
	return "%s : %s" % [m.name, "la nouvelle référence" if x >= 16.0 else ("une belle réussite" if x >= 13.0 else ("peut mieux faire" if x >= 10.0 else "la déception"))]


static func _suite_de(l: Array) -> String:
	return str(l[0]) if l.size() == 1 else ", ".join(l.slice(0, -1)) + ", et " + str(l[-1])


## Article d'un journal, en paragraphes (js/22 longReview).
static func article(e: EntrepriseBE, r: Dictionary, m: Dictionary, premier: bool) -> Array[String]:
	var a: Array[String] = []
	a.append("%s lance la %s : %s de %s ch, au prix de %s. Nous l'avons essayée sur nos routes habituelles." % [e.G.co, m.name, OutilsBE.table("ART")[m.met.body], OutilsBE.nombre(float(m.met.P)), e.argent(m.price)] if premier
		else "Nous avons pris le volant de la nouvelle %s." % m.name)
	var pour: Array = r.pros
	var contre: Array = r.cons
	if not pour.is_empty():
		a.append("Côté qualités, on retient %s." % _suite_de(pour))
	if not contre.is_empty():
		a.append(("En revanche, " if contre.size() > 1 else "Seul regret : ") + _suite_de(contre) + ".")
	if float(m.met.get("dw", 0.0)) > 0.0:
		a.append("Plus ennuyeux, notre voiture d'essai a connu des pannes (%s)." % ", ".join(m.met.defects).to_lower())
	var x := float(r.note)
	a.append("Notre verdict : une référence, à acheter les yeux fermés." if x >= 16.0 else ("Notre verdict : un bon achat." if x >= 13.0 else ("Notre verdict : correcte, sans plus." if x >= 10.0 else "Notre verdict : à éviter.")))
	return a


## Prix du numéro, à la monnaie de l'année.
static func prix_numero(y: float) -> String:
	return EntrepriseBE.montant(OutilsBE.interp([[1900, 2.5], [1950, 3], [2000, 4], [2020, 5.5]], y), y)


func _pages() -> void:
	var pr: Dictionary = modele.press
	var mt: Dictionary = modele.met
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	corps().add_child(h)
	var g := _page(h)
	var tete: Dictionary = pr.list[0]
	_dire(g, tete.mag, 34, ENCRE, true)
	_dire(g, "N° %d    ·    %s %d    ·    %s" % [1000 + (int(str(modele.id).to_int()) * 137 + int(pr.y)) % 8000, EntrepriseBE.TRIMESTRES[int(pr.q)], int(pr.y), prix_numero(float(pr.y))], 13, ENCRE_2, true)
	_filet(g)
	_dire(g, titre_de(modele), 25, ENCRE)
	_dire(g, "La nouveauté %s : %s. Est-elle à la hauteur des attentes de %d ?" % [OutilsBE.de(str(e.G.co)), OutilsBE.table("ART")[mt.body], int(pr.y)], 16, ENCRE_2)
	var d := DessinVoitureBE.new()
	d.custom_minimum_size = Vector2(0, 170)
	d.montrer(modele.snap)
	g.add_child(d)
	_dire(g, "La %s lors de notre essai.   Note : %s/20" % [modele.name, n(tete.note, 1)], 14, _teinte(float(tete.note)))
	for t in article(e, tete, modele, true):
		_dire(g, t, 16, ENCRE)
	var dr := _page(h)
	_dire(dr, "Ce qu'en pense la presse", 22, ENCRE)
	_filet(dr)
	var f := GridContainer.new()
	f.columns = 4
	f.add_theme_constant_override("h_separation", 14)
	dr.add_child(f)
	for x: Array in [["Moteur", "%s %s l" % [mt.cfg, n(mt.L, 1)]], ["Puissance", n(mt.P) + " ch"], ["Vitesse maxi", n(mt.v) + " km/h"], ["0 à 100 km/h", n(mt.t100, 1) + " s" if mt.get("t100") else "—"],
			["Consommation", n(mt.mix, 1) + " l/100 km"], ["Masse", n(mt.mass) + " kg"], ["Prix", e.argent(modele.price)]]:
		_dire(f, x[0], 14, ENCRE_2).autowrap_mode = TextServer.AUTOWRAP_OFF
		_dire(f, x[1], 14, ENCRE).autowrap_mode = TextServer.AUTOWRAP_OFF
	for r: Dictionary in (pr.list as Array).slice(1):
		_filet(dr)
		_dire(dr, "%s   %s/20" % [r.mag, n(r.note, 1)], 18, _teinte(float(r.note)))
		_dire(dr, " ".join(article(e, r, modele, false)), 15, ENCRE)
	_filet(dr)
	_dire(dr, "Le verdict", 18, ENCRE)
	_dire(dr, "   ·   ".join((pr.list as Array).map(func(r: Dictionary) -> String: return "%s %s" % [r.mag, n(r.note, 1)])), 14, ENCRE_2)
	var eff := int(OutilsBE.rond(clampf((float(pr.avg) - 12.0) / 8.0, -1.0, 1.0) * 25.0))
	_dire(dr, "Moyenne : %s/20, jugée comme une voiture %s." % [n(pr.avg, 1), str(pr.seg).to_lower()], 16, _teinte(float(pr.avg)))
	_dire(dr, "Cette presse va attirer des clients : environ +%d %% d'intérêt pour la %s pendant les premières années." % [eff, modele.name] if eff >= 0
		else "Ces critiques vont freiner les ventes : environ %d %% d'intérêt pour la %s pendant les premières années." % [eff, modele.name], 15, ENCRE)
	_lecteur = AudioStreamPlayer.new()
	add_child(_lecteur)
	if DisplayServer.get_name() != "headless":
		_tache = WorkerThreadPool.add_task(func() -> void: _son = SonsLancementBE.new(5).papier(), false, "Papier")


static func _teinte(x: float) -> Color:
	return Color(0.1, 0.42, 0.17) if x >= 14.0 else (Color(0.62, 0.38, 0.02) if x >= 10.0 else Color(0.68, 0.13, 0.1))


func _page(o: Container) -> VBoxContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.0
	p.custom_minimum_size.x = 300.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPIER
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	o.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	p.add_child(v)
	return v


func _dire(o: Container, t: String, taille: int, c: Color, centre := false) -> Label:
	var l := note(o, t, c)
	l.add_theme_font_size_override("font_size", taille)
	if centre:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _filet(o: Container) -> void:
	var r := ColorRect.new()
	r.color = Color(ENCRE, 0.35)
	r.custom_minimum_size.y = 1.0
	o.add_child(r)


func _process(delta: float) -> void:
	super(delta)
	if _tache >= 0 and WorkerThreadPool.is_task_completed(_tache):
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_lecteur.stream = _son
		_lecteur.play()


func _exit_tree() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
	super()
