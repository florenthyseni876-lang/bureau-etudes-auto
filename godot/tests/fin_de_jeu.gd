extends Node
## La fin du jeu jouée d'un bout à l'autre, par les vrais écrans et leurs boutons : on fonde sa marque (terrain nu, ou usine achetée), on fait ce
## que dit « À faire maintenant », trimestre après trimestre, on enregistre et reprend au milieu, puis on vit trente jours en ville.
##   outils/fin_de_jeu.sh terrain|usine1|usine2|garages [graine] [trimestres] [réputation] [patron] [attend=N]
##   outils/fin_de_jeu.sh 1900|1920|1950|1980|2000 [graine] [trimestres]      la carrière de constructeur à part, difficulté normale
##   outils/fin_de_jeu.sh partie=FICHIER                                     une partie de constructeur d'une autre version, relue puis continuée
## « garages » : fondée par un patron de garage (investisseurs moins généreux), sur le terrain ; « patron » : la même chose dans une usine ;
## « attend=N » : il laisse passer N trimestres avant sa première voiture. Relève : l'objectif à chaque étape, les trimestres sans rien à faire, l'argent, les mots de chaque page, la mémoire, et tout bouton qui manque ou refuse.

var jeu: Jeu
var car: Carriere
var e: EntrepriseBE
var fautes: Array[String] = []
var _dits: Array[String] = []
var _vides := 0                    ## trimestres de suite sans rien d'autre à faire qu'attendre
var _pire_vide := 0
var _creux := 0
var _n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Sauvegarde.fichier = "user://fin_de_jeu.json"
	_derouler.call_deferred()


func _images(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _p() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _dire(t: String) -> void:
	print(t)


func _faute(t: String) -> void:
	fautes.append(t)
	print("  ⚠ ", t)


## Mots affichés de cette fenêtre : [sur toute la page, sans faire défiler].
func _compte(o: Node) -> Array[int]:
	var page := 0
	var vus := 0
	for x: Node in o.find_children("*", "Control", true, false):
		var t := (x as RichTextLabel).get_parsed_text() if x is RichTextLabel else (str(x.get("text")) if x is Label or x is Button else "")
		var n := t.replace("\n", " ").split(" ", false).size()
		if n == 0 or not (x as Control).is_visible_in_tree():
			continue
		page += n
		var r := (x as Control).get_global_rect()
		var dedans := true
		var p: Node = x.get_parent()
		while p is Control:
			if p is ScrollContainer and not (p as Control).get_global_rect().intersects(r):
				dedans = false
			p = p.get_parent()
		vus += n if dedans else 0
	return [page, vus]


func _mots(o: Node) -> String:
	var c := _compte(o)
	return "%d (%d sans défiler)" % [c[0], c[1]]


func _bouton(debut: String) -> bool:
	var p := _p()
	if p == null:
		return false
	for b: Button in p.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(debut):
			b.pressed.emit()
			await _images(3)
			return true
	return false


func _objectif(quand: String) -> void:
	var g := car.objectif_courant()
	_dire("OBJECTIF %s : « %s » — %s → %s" % [quand, g.get("titre", "(aucun)"), str(g.get("aide", "")).replace("\n", " / "), g.get("zone", "")])
	if g.is_empty():
		_faute("aucun objectif affiché : " + quand)


func _memoire() -> String:
	return "objets %d, nœuds %d, %.0f Mo" % [Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), OS.get_static_memory_usage() / 1048576.0]


# ═══════════ Fonder ═══════════

func _derouler() -> void:
	var args := OS.get_cmdline_user_args()
	var chemin := args[0] if args.size() > 0 else "terrain"
	var graine := int(args[1]) if args.size() > 1 else 1
	var trimestres := int(args[2]) if args.size() > 2 else 40
	var rep := float(args[3]) if args.size() > 3 else 60.0
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	await _images(10)
	car = jeu.get_meta("carriere")
	(jeu.get_node("Police") as Police).active = false
	seed(graine)
	jeu.descendre()
	if chemin.is_valid_int() or chemin.begins_with("partie="):
		await _a_part(chemin, graine, trimestres)
	elif await _preparer(chemin, rep) and await _fonder(chemin):
		e = car.marque
		e.graine = graine * 7919 + 1
		_dire("DÉPART %s, graine %d : trésorerie %s, usine %d (%d voitures par an), réputation %.0f, %s" % [chemin, graine, e.argent(e.G.cash), e.G.fac, EntrepriseBE.capacite(int(e.G.fac)), e.G.rep, _memoire()])
		await _marque(trimestres)
		await _trente_jours()
	_dire("MÉMOIRE à la fin : " + _memoire())
	_dire("FIN;%s;%d;%.0f;faillite %s;caisse %.1f M;dette %.1f M;modèles %d;creux %d sur %d;plus longue attente %d trimestres" % [chemin, graine, rep, e.G.get("over", "?") if e else "?", float(e.G.get("cash", 0.0)) / 1e6 if e else 0.0,
		float(e.G.get("debt", 0.0)) / 1e6 if e else 0.0, (e.G.get("models", []) as Array).size() if e else 0, _creux, _n, _pire_vide])
	_dire("FIN DU JEU : %s" % ("rien à signaler" if fautes.is_empty() else "%d point(s)\n · %s" % [fautes.size(), "\n · ".join(fautes)]))
	Interface.fermer_tout()
	Fermeture.quitter(get_tree(), 0 if fautes.is_empty() else 1)


## Les conditions tout juste réunies : ingénieur débutant, ou patron d'un garage ; 1 000 € de plus que l'apport demandé.
func _preparer(chemin: String, rep: float) -> bool:
	for k: String in ReglesAtelier.competences():
		jeu.atelier.xp[k] = 5000.0
	jeu.atelier.reputation = rep
	car.c.stats.jobs = 300
	car.c.stats.vid = 5
	car.c.stats.paid = 50
	car.c.dipl = {"cap": 1, "bts": 1, "ing": 1}
	if chemin == "garages" or "patron" in OS.get_cmdline_user_args():
		car.c.coin = true
		car.embaucher("patron")
	else:
		car.embaucher("ing")
		car.c.grade = 1
	Partie.jour = 90
	Partie.minute = 600.0
	_objectif("avant, sans argent")
	var b := Immobilier.bien(chemin if chemin.begins_with("usine") else "usine1")
	Partie.argent = (float(b.prix) + float(b.capital) if chemin.begins_with("usine") else float((ReglesCarriere.donnees().fondation as Dictionary).capital)) + 1000.0
	await _images(5)
	_objectif("avant, l'argent réuni")
	return true


func _fonder(chemin: String) -> bool:
	if chemin.begins_with("usine"):
		var r := car.immo.acheter(chemin, "cash")
		if r != "":
			_faute("usine refusée : " + r)
			return false
		_objectif("usine achetée")
		PanneauxImmo.bureau_etudes(car, chemin)
	else:
		PanneauxImmo.terrain(car)
	await _images(3)
	_dire("MOTS fondation %s" % _mots(_p()))
	(_p().find_children("*", "LineEdit", true, false)[0] as LineEdit).text = "Automobiles Vallon"
	if not await _bouton("Fonder ma marque ici" if chemin.begins_with("usine") else "Acheter le terrain et fonder"):
		_faute("bouton de fondation absent ou grisé : %s" % [MotsBE.lu(_p()).right(700)])
		return false
	_dire("BIENVENUE %s" % MotsBE.lu(_p()).replace("\n", " / "))
	_objectif("marque fondée")
	if not await _bouton("Commencer") or not _p() is EcranMarque:
		_faute("le quartier général ne s'ouvre pas")
		return false
	return true


# ═══════════ La marque ═══════════

## Une voiture par les sept étapes ; ce que chaque étape dit, et ce qui bloque.
func _concevoir() -> void:
	var c := _p() as EcranConception
	if c == null:
		_faute("écran de conception absent")
		return
	var premiers := (e.G.models as Array).is_empty()
	var essais := 0
	while _p() == c and essais < 40:
		essais += 1
		var i := c.onglet_courant()
		var pb := ConceptionBE.problemes(e, c._id())
		if premiers:
			_dire("  étape %d « %s » : %s mots · bloque %s · attention %s" % [i + 1, c._onglets.get_tab_title(i), _mots(c), pb.bloque, pb.attention])
		if not (pb.bloque as Array).is_empty():
			if not _corriger():
				_faute("conception bloquée à l'étape %d : %s" % [i + 1, pb.bloque])
				c.fermer()
				return
			c._recalculer()
			c._refaire()
			await _images(3)
			continue
		if i == c.pages.size() - 1:
			if not await _bouton("Lancer le développement"):
				_faute("lancement impossible : %s" % c._avis.text)
				c.fermer()
			break
		c._valider()
		await _images(2)
	await _images(3)
	if essais >= 40:
		var pb := ConceptionBE.problemes(e, c._id())
		_faute("conception sans fin, étape %s : bloque %s, attention %s" % [c._id(), pb.bloque, pb.attention])
	var m: Variant = (e.G.models as Array)[-1] if not (e.G.models as Array).is_empty() else null
	if m != null:
		_dire("  MODÈLE %s · %s ch · prix %s · étude finie dans %d trimestres · défauts %s" % [m.name, roundi(m.met.P), e.argent(m.price), m.devLeft, m.met.defects])


## Ce que demande la norme refusée, comme le dit l'écran.
func _corriger() -> bool:
	for x: Array in [["passive", "std"], ["fuelSys", "mpi"], ["cat", "tri"], ["cat", "gpf"], ["abs", true], ["esp", true]]:
		if EntrepriseBE.interdiction(e.mesurer(e.moteur, e.vehicule), float(e.G.y), true).is_empty():
			return true
		e.S[x[0]] = x[1]
		e.calculer()
	return EntrepriseBE.interdiction(e.mesurer(e.moteur, e.vehicule), float(e.G.y), true).is_empty()


## Ferme les fenêtres qui attendent une réponse : lancement, course, décision.
func _fenetres(q: EcranMarque) -> void:
	for k in 20:
		await _images(3)
		var p := _p()
		if p == q or p == null:
			return
		var d := MarketingBE.decision(e)
		if not d.is_empty() and p.titre == str(d.t):
			_dire("  DÉCISION « %s » : %s mots, choisi « %s »" % [d.t, _mots(p), d.opts[int(d.get("def", 0))].l])
			await _bouton("Choisir : " + str(d.opts[int(d.get("def", 0))].l))
		else:
			if not p.titre in _dits:
				_dits.append(p.titre)
				_dire("  FENÊTRE « %s » : %s mots" % [p.titre, _mots(p)])
			p.fermer()


## Fait ce que demande la liste, une fois par ligne ; rend ce qui a été fait.
func _obeir(q: EcranMarque) -> Array:
	var faits := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("attend=") and _n <= int(a.get_slice("=", 1)):
			return []
	for x: Dictionary in q.a_faire():
		var t := str(x.t)
		if not t in _dits and not (" : le " in t or "ouvre ce trimestre" in t):
			_dits.append(t)
			_dire("  À FAIRE « %s » — %s%s" % [t, x.d, " [%s]" % x.b[0] if x.has("b") else ""])
		if t.begins_with("Concevoir votre première") or t.begins_with("Terminer la conception"):
			q.choisir_onglet(0)
			await _images(3)
			if not await _bouton(x.b[0]):
				_faute("bouton « %s » introuvable" % x.b[0])
			await _concevoir()
			faits.append("voiture")
		elif t.begins_with("Votre usine tourne"):
			if e.G.build == null and float(e.G.cash) > EntrepriseBE.cout_usine(mini(int(e.G.fac) + 1, 5), e.date()) * 1.2:
				q.choisir_onglet(3)
				await _images(3)
				if await _bouton("Agrandir l'usine") or await _bouton("Construire"):
					faits.append("usine")
				else:
					_dire("  (usine : boutons %s)" % [q.boutons().map(func(b: Button) -> String: return b.text).slice(0, 14)])
			if not "usine" in faits and e.G.build == null:
				for m: Dictionary in e.en_vente():
					if m.last != null and m.last.lim:
						m.price = OutilsBE.rond(float(m.price) * 1.05)
				faits.append("prix +5 %")
		elif t.begins_with("Aucune vente"):
			for m: Dictionary in e.en_vente():
				m.price = OutilsBE.rond(float(m.price) * 0.9)
			faits.append("prix −10 %")
		elif "recherche" in t or "laboratoire" in t:
			if float(e.G.cash) > 4.0 * _recherche_la_moins_chere():
				q.choisir_onglet(2)
				await _images(3)
				if await _bouton("Rechercher · "):
					faits.append("recherche")
		elif t.begins_with("Votre réseau"):
			if float(e.G.cash) > MarketingBE.cout_reseau(e, e.date()) * 1.5 and MarketingBE.agrandir_reseau(e) == "":
				faits.append("réseau")
	if e.en_vente().all(func(m: Dictionary) -> bool: return e.age(m) >= 5.0) and not (e.G.models as Array).is_empty() and not (e.G.models as Array).any(func(m: Dictionary) -> bool: return m.st == "dev"):
		q.choisir_onglet(0)
		await _images(3)
		if await _bouton("Nouvelle voiture"):
			await _concevoir()
			faits.append("nouvelle voiture")
		else:
			_faute("bouton « Nouvelle voiture » introuvable")
	return faits


func _recherche_la_moins_chere() -> float:
	var c := INF
	for t: Array in OutilsBE.table("TECHS"):
		if float(t[3]) <= float(e.G.y) and not e.a_tech(t[0]):
			c = minf(c, EntrepriseBE.cout_recherche(OutilsBE.t("TECH", t[0]), e.date()))
	return c


func _pages(q: EcranMarque, quand: String) -> void:
	var l := []
	for i in 7:
		q.choisir_onglet(i)
		await _images(3)
		l.append("%s %s" % [q._onglets.get_tab_title(i), _mots(q)])
	q.choisir_onglet(0)
	await _images(2)
	_dire("MOTS %s : %s" % [quand, ", ".join(l)])


func _marque(trimestres: int) -> void:
	var q := _p() as EcranMarque
	await _pages(q, "au départ")
	for t in trimestres:
		_n = t + 1
		q = _p() as EcranMarque
		if q == null:
			_faute("trimestre %d : quartier général fermé" % _n)
			return
		var faits: Array = await _obeir(q)
		await _fenetres(q)
		var rien := faits.is_empty()
		_vides = _vides + 1 if rien else 0
		_creux += 1 if rien else 0
		_pire_vide = maxi(_pire_vide, _vides)
		var texte := ", ".join(q.a_faire().map(func(x: Dictionary) -> String: return str(x.t)))
		q.choisir_onglet(0)
		if not await _bouton("Trimestre suivant"):
			_faute("trimestre %d : « Trimestre suivant » absent" % _n)
			return
		await _fenetres(q)
		var d: Dictionary = e.G.get("lastQ", {})
		_dire("TRIM %d %s %d · %d vendues · résultat %s · caisse %s · dette %s · rép. %.0f · notoriété %.0f · FAIT %s · restait : %s" % [_n, EntrepriseBE.TRIMESTRES[int(e.G.q)], e.G.y, d.get("units", 0), e.argent(float(d.get("profit", 0.0))), e.argent(e.G.cash), e.argent(e.G.debt),
			e.G.rep, float(MarketingBE.etat(e).N), ", ".join(faits) if not rien else "rien", texte])
		if e.G.over:
			_faute("faillite au trimestre %d" % _n)
			_objectif("en faillite")
			return
		if _n == 12:
			await _reprendre()
			await _pages(_p() as EcranMarque, "après trois ans")
	await _pages(_p() as EcranMarque, "à la fin")
	_p().fermer()
	await _images(5)


## Enregistre, ferme, recharge : la marque est la même, et son quartier général se rouvre.
func _reprendre() -> void:
	_p().fermer()
	await _images(5)
	if e.a_part():
		_relire_a_part()
		await _images(3)
		return
	var avant := JSON.stringify(e.ecrire(), "", true)
	var argent := Partie.argent
	if not Sauvegarde.sauvegarder() or not Sauvegarde.charger():
		_faute("enregistrer puis recharger : échec")
	await _images(20)
	e = car.marque
	if JSON.stringify(JSON.parse_string(avant), "", true) != JSON.stringify(JSON.parse_string(JSON.stringify(e.ecrire())), "", true) or Partie.argent != argent:
		_faute("la marque rechargée n'est pas la même")
	_objectif("partie rechargée")
	_dire("REPRISE au trimestre %d : partie de %.0f Ko, %s" % [_n, FileAccess.get_file_as_bytes(Sauvegarde.fichier).size() / 1024.0, _memoire()])
	PanneauxImmo.siege(car, str(car.c.foundedIn.id)) if str(car.c.foundedIn.id) != "" else PanneauxImmo.terrain(car)
	await _images(3)
	if not _p() is EcranMarque and not await _bouton("Ouvrir le quartier général"):
		_faute("quartier général introuvable après la reprise")
	await _images(3)


# ═══════════ La carrière de constructeur à part ═══════════

func _a_part(quoi: String, graine: int, trimestres: int) -> void:
	ConstructeurBE.fichier = "user://fin_de_jeu_constructeur.json"
	if quoi.begins_with("partie="):
		DirAccess.copy_absolute(quoi.get_slice("=", 1), ProjectSettings.globalize_path(ConstructeurBE.fichier))
		if not _relire_a_part():
			return
	else:
		e = ConstructeurBE.fonder_a_part({"y": int(quoi), "diff": "nor", "co": "Automobiles Vallon"})
		EcranMarque.ouvrir(car, 0, e)
	e.graine = graine * 7919 + 1
	await _images(3)
	_dire("DÉPART %s, graine %d : trésorerie %s, usine %d (%d voitures par an)" % [e.G.y, graine, e.argent(e.G.cash), e.G.fac, EntrepriseBE.capacite(int(e.G.fac))])
	await _marque(trimestres)


## La partie du disque relue puis réécrite : rien ne change. Ouvre son quartier général.
func _relire_a_part() -> bool:
	var avant: Variant = Sauvegarde.lire_fichier(ConstructeurBE.fichier).get("G")
	var lu := ConstructeurBE.reprendre()
	if lu == null:
		_faute("partie de constructeur illisible")
		return false
	var l: Array[String] = []
	(load("res://tests/cadre/joueur_longue.gd") as GDScript)._differences(avant, JSON.parse_string(JSON.stringify(lu.ecrire())), "", l)
	_dire("REPRISE à part : %s ; %d différence(s) %s" % [lu.resume(), l.size(), l.slice(0, 8)])
	if l.any(func(x: String) -> bool: return not " nouveau " in x):
		_faute("partie de constructeur changée en la relisant : %s" % [l.slice(0, 5)])
	e = lu
	EcranMarque.ouvrir(car, 0, e)
	return true


# ═══════════ Trente jours en ville ═══════════

func _trente_jours() -> void:
	Interface.fermer_tout()
	await _images(5)
	_objectif("de retour en ville")
	_dire("EN VILLE jour %d : %s en poche, emploi %s" % [Partie.jour, Partie.euros(Partie.argent), car.c.emp])
	var vues := {}
	for j in 30:
		if j == 10:
			var r := car.embaucher("meca")
			_dire("  jour %d : il reprend un poste de mécanicien (%s)" % [Partie.jour, r])
			_objectif("fondateur redevenu mécanicien")
		if j == 20:
			PanneauxImmo.siege(car, str(car.c.foundedIn.id)) if str(car.c.foundedIn.id) != "" else PanneauxImmo.terrain(car)
			await _images(3)
			if not _p() is EcranMarque and not await _bouton("Ouvrir le quartier général"):
				_faute("mécanicien, il ne peut plus entrer à son quartier général")
			elif not await _bouton("Trimestre suivant"):
				_faute("mécanicien, il ne peut plus diriger sa marque")
			await _fenetres(_p() as EcranMarque if _p() is EcranMarque else null)
			Interface.fermer_tout()
			_dire("  jour %d : un trimestre de plus au siège, objectif « %s »" % [Partie.jour, car.objectif_courant().get("titre", "")])
		Partie.minute = 1150.0
		await _images(30)
		var avant := Partie.argent
		if not car.immo.dormir("appart"):
			_faute("jour %d : impossible de dormir" % Partie.jour)
			return
		await _images(20)
		for x: String in Interface.notifications_visibles():
			var cle := RegEx.create_from_string("[0-9]+").sub(x, "#", true)
			if not vues.has(cle):
				vues[cle] = true
				_dire("  jour %d : « %s »" % [Partie.jour, x.replace("\n", " / ")])
		if absf(Partie.argent - avant) > 0.01:
			_dire("  jour %d : %+.2f €" % [Partie.jour, Partie.argent - avant])
		Interface.effacer_notifications()
	_objectif("trente jours après")
	_dire("EN VILLE jour %d : %s en poche, dettes %s, emploi %s" % [Partie.jour, Partie.euros(Partie.argent), Partie.euros(car.du()), car.c.emp])
