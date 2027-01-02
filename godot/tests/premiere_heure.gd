extends "res://tests/suite_carriere.gd"
## La première heure d'un débutant qui lit tout et ne sait rien : il suit seulement ce que l'écran lui dit (objectif, étape suivante, anneau),
## et n'agit qu'après avoir lu, à trois mots par seconde. Le journal dit ce qui a disparu avant d'être lu, les pavés de texte, les attentes
## sans rien à faire, et les objectifs qu'on ne sait pas suivre. Les trajets sont abrégés : `TRAJET` secondes sont ajoutées pour chacun.
## CONNAIT=1 : il a déjà lu cent fois ce que l'écran de jeu affiche (gestes, objectif) ; il ne lit que les fenêtres et les messages.
##   MINUTES=60 godot … res://tests/premiere_heure.tscn -- clavier

const MOTS_PAR_S := 3.0
const TRAJET := 12.0
const PAVE := 12.0                 ## s : au-delà, trop de texte d'un coup

var _phrases := {}                ## phrase sans chiffres → {t, reste, lieu, vu, lu, fin}
var _oisif := 0.0
var _pages := {}
var _clients := 0
var _noms := {}                   ## clients et voitures rencontrés, chiffres masqués
var _etat_dit := 0
var _de_memoire := {}
var _derniere := ""
var _fini := ""
var _acceptes := {}               ## ordre → minute d'ouverture où il a été accepté
var _debut := 0                   ## image où le travail en cours a été accepté


func _process(d: float) -> void:
	super(d)
	_lire_un_peu(1.0 / 60.0)


func _relever() -> void:
	pass


## Les phrases visibles, ligne par ligne, avec l'endroit où elles sont écrites.
func _visibles() -> Array:
	var l := []
	var ecran := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	for c: Node in get_tree().root.find_children("*", "Control", true, false):
		if not (c is Label or c is Button or c is RichTextLabel) or not (c as Control).is_visible_in_tree():
			continue
		var r := (c as Control).get_global_rect()
		var lieu := "écran"
		var p: Node = c.get_parent()
		while p is Control or p is CanvasLayer:
			if p is ScrollContainer:
				r = r.intersection((p as Control).get_global_rect())
			if p.name.begins_with("Notifications"):
				lieu = "message"
			elif p is Panneau:
				lieu = "fenêtre « %s »" % (p as Panneau).titre
			p = p.get_parent()
			if p == null:
				break
		if not ecran.intersects(r) or r.size.y < 8.0:
			continue
		var t := (c as RichTextLabel).get_parsed_text() if c is RichTextLabel else str(c.get("text"))
		for x: String in t.split("\n"):
			x = x.strip_edges().lstrip("✓▶○● ")
			if x.length() >= 6:
				l.append([RegEx.create_from_string("[0-9]+([.,][0-9]+)?").sub(x, "#", true), x, lieu])
	return l


func _lire_un_peu(dt: float) -> void:
	if jeu == null:
		return
	if _image % 12 == 0:
		var la := {}
		for x: Array in _visibles():
			la[x[0]] = true
			if not _phrases.has(x[0]):
				_phrases[x[0]] = {"t": x[1], "lieu": x[2], "reste": maxf(0.6, x[1].split(" ", false).size() / MOTS_PAR_S), "vu": _image, "lu": x[2] == "écran" and OS.has_environment("CONNAIT"), "la": true}
				_phrases[x[0]].total = _phrases[x[0]].reste
				if x[2] == "message":
					print("MESSAGE %5.0f s · %s · %s" % [_image / 60.0, Partie.heure_texte(), x[1]])
			if not _phrases[x[0]].la and _phrases[x[0]].lu and _image - int(_phrases[x[0]].get("fin", 0)) > 120:
				_phrases[x[0]].fois = int(_phrases[x[0]].get("fois", 1)) + 1      # le même texte revient : il ne le relit pas, on compte ce que cela pèserait
			_phrases[x[0]].la = true
		for k: String in _phrases:
			var q: Dictionary = _phrases[k]
			if q.la and not la.has(k):
				q.la = false
				q.fin = _image
				if not q.lu:
					q.lu = true
					if q.reste > 0.35 * float(q.total):
						print("PAS LU  %5.0f s · %s · %s · visible %.1f s, il en faut %.1f · %s" % [_image / 60.0, Partie.heure_texte(), q.lieu, (_image - q.vu) / 60.0, q.total, q.t])
	var q := _a_lire()
	if not q.is_empty():
		q.reste = float(q.reste) - dt
		if q.reste <= 0.0:
			q.lu = true


## On lit d'abord le message qui surgit, puis la fenêtre, puis le reste ; dans chaque endroit, dans l'ordre d'apparition.
func _a_lire() -> Dictionary:
	var m := {}
	var rang := 9
	for k: String in _phrases:
		var q: Dictionary = _phrases[k]
		if q.lu or not q.la:
			continue
		var r := 0 if q.lieu == "message" else (1 if str(q.lieu).begins_with("fenêtre") else 2)
		if r < rang:
			rang = r
			m = q
	return m


## Attend d'avoir lu tout ce qui est à l'écran.
func _lire(quoi: String) -> void:
	await get_tree().process_frame
	for i in 7:
		await get_tree().process_frame
	var mots := 0
	var n := 0
	for k: String in _phrases:
		if _phrases[k].la and not _phrases[k].lu:
			mots += str(_phrases[k].t).split(" ", false).size()
			n += 1
	if mots >= 30 and OS.has_environment("MOTS"):
		for k: String in _phrases:
			if _phrases[k].la and not _phrases[k].lu:
				print("MOT   %s · %s" % [_phrases[k].lieu, _phrases[k].t])
	var t0 := _image
	if mots >= 30:
		await _photo("heure_" + quoi.validate_filename().replace(" ", "_").left(30))
	while not _a_lire().is_empty() and _image - t0 < 60 * 60:
		await get_tree().process_frame
	var s := (_image - t0) / 60.0
	if s >= PAVE:
		var p := Interface.panneau_actif() as Panneau
		dire("PAVÉ %.0f s · %d phrases, %d mots d'un coup · %s · %s" % [s, n, mots, quoi, "fenêtre « %s »" % p.titre if p else "dans le jeu"])


func _trajet() -> void:
	await _images(int(TRAJET * 60.0))


func _presser(debut: String) -> bool:
	await _lire("avant « %s »" % debut)
	return await super(debut)


func _agir(i: Interactif) -> bool:
	if i == null:
		return false
	var ok := await _viser(i)
	await _lire("devant %s" % i.nom.get_slice(":", i.nom.get_slice_count(":") - 1))
	return ok and await super(i)


func _photo(nom: String) -> void:
	if "images" in OS.get_cmdline_user_args() or OS.has_environment("IMAGES"):
		await super(nom)


# ═══════════ Suivre ce que l'écran dit ═══════════

func _partie() -> bool:
	var a := jeu.atelier
	if OS.has_environment("GRAINE"):
		seed(int(OS.get_environment("GRAINE")))
	var fin := float(OS.get_environment("MINUTES") if OS.has_environment("MINUTES") else "60") * 60.0
	_ecouter()
	await _images(60)
	await _lire("menu principal")
	if not await _presser("Nouvelle partie"):
		return false
	await _images(60)
	await _lire("arrivée en ville")
	var g := a.garages["garage1"] as GarageAtelier
	await _trajet()
	jeu.voiture.placer(Vector3(g.cour.get_center().x + 14.0, 0, Ville.VOIE), -PI * 0.5)
	await _images(40)
	await _action("voiture")
	await _trajet()
	await _boucle(func() -> bool: return _image / 60.0 >= fin)
	_retours()
	dire("BILAN %d clients rendus, jour %d, argent %s, poste %s" % [int(a.stats.rendues), Partie.jour, Partie.euros(Partie.argent), _car().employeur().nom])
	return true


func _ecouter() -> void:
	var a := jeu.atelier
	Partie.evenement.connect(func(nom: String, d: Dictionary) -> void:
		if nom == "atelier:client_arrive":
			for n: String in [str(d.ordre.client), a.nom_voiture(d.ordre)]:
				_noms[RegEx.create_from_string("[0-9]+([.,][0-9]+)?").sub(n, "#", true)] = true
		if nom == "atelier:travail_accepte":
			_acceptes[d.ordre.id] = a.t_ouvert()
		if nom == "atelier:voiture_rendue":
			_fini = "%s, note %s" % [", ".join((d.travaux as Array).map(func(x: Variant) -> String: return str(x))), d.note])


## Suit ce que l'écran demande, jusqu'à `fini`.
func _boucle(fini: Callable) -> void:
	var a := jeu.atelier
	var dernier := ""
	var depuis := _image
	while not fini.call():
		var o: Dictionary = (jeu.get_meta("carriere") as Carriere).objectif_courant()
		var t := str(o.get("titre", ""))
		if t != dernier:
			dernier = t
			depuis = _image
			_oisif = 0.0
			dire("OBJECTIF %s" % _objectif())
		if _image - _etat_dit > 60 * 45:           # pour comprendre une partie qui n'avance plus
			_etat_dit = _image
			dire("ÉTAT %s · %s · étape « %s » · %s" % [t, jeu.mode, (jeu.get_node("EtapeSuivante") as EtapeSuivante).phrase, a.ordres.map(func(x: Dictionary) -> String: return "%s:%s" % [x.etat, x.nom])])
			if not a.stock.cmd.is_empty():
				dire("COMMANDES EN COURS %s" % [a.stock.cmd])
		var agi := await _suivre(t, o)
		if agi:
			_oisif = 0.0
			var ici := (jeu.get_node("EtapeSuivante") as EtapeSuivante).phrase + _objectif()
			if ici != _derniere:
				_derniere = ici
				depuis = _image
			if _image - depuis > 60 * 180:
				dire("BLOQUÉ plus de 3 min sur « %s » ; étape « %s »" % [t, (jeu.get_node("EtapeSuivante") as EtapeSuivante).phrase])
				await _debloquer()
				depuis = _image
			continue
		await _images(30)
		_oisif += 0.5
		if not _a_lire().is_empty():
			_oisif = 0.0
		for s: float in [20.0, 60.0, 120.0]:
			if absf(_oisif - s) < 0.01:
				dire("ATTENTE de %.0f s sans rien à faire ni à lire · %s" % [s, _objectif()])
		if _oisif > 150.0:
			await _debloquer()
			_oisif = 0.0


func _debloquer() -> void:
	var a := jeu.atelier
	Interface.fermer_tout()
	for o: Dictionary in a.ordres.duplicate():
		if o.etat == "travail":
			dire("DÉBLOQUÉ par le script : travail fini d'un coup (%s) : %s" % [o.nom, a.travail_auto(o, false)])
			return


## Les textes qui reviennent, mot pour mot ou au client, à la voiture et aux chiffres près : fois × secondes de lecture.
func _retours() -> void:
	var l := {}
	for k: String in _phrases:
		var q: Dictionary = _phrases[k]
		var cle := k
		for n: String in _noms:
			cle = cle.replace(n, "…")
		var d: Dictionary = l.get_or_add(cle, {"n": 0, "s": 0.0, "identiques": 0, "lieu": q.lieu})
		d.n += int(q.get("fois", 1))
		d.s += float(q.total) * int(q.get("fois", 1))
		d.identiques = maxi(d.identiques, int(q.get("fois", 1)))
	var t := l.keys()
	t.sort_custom(func(a: String, b: String) -> bool: return l[a].s > l[b].s)
	for k: String in t.slice(0, 60):
		if l[k].n > 1:
			print("RETOUR;%d;%.0f;%d;%s;%s" % [l[k].n, l[k].s, l[k].identiques, l[k].lieu, k])


## La fenêtre liste les pièces : il inspecte la première qui le propose, puis la suivante, jusqu'à ce que l'étape change.
func _inspecter(etape: EtapeSuivante) -> void:
	var avant := etape.phrase
	var vues := {}
	for i in 16:
		var b: Button = null
		var haut := INF
		for x: Button in get_tree().root.find_children("*", "Button", true, false):
			if x.text == "Inspecter" and x.is_visible_in_tree() and not x.disabled and x.global_position.y < haut:
				haut = x.global_position.y
				b = x
		if b == null:
			break
		await _cliquer(b)
		await _images(40)
		await _lire("après « Inspecter »")
		vues[i] = true
		if etape.phrase != avant:
			break
	dire("INSPECTÉ %d fois : « %s » → « %s »" % [vues.size(), avant, etape.phrase])


## À côté de la voiture, face à elle.
func _se_poster(v: Voiture) -> void:
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.6, 0.0)
	jeu.pieton.regarder(v.global_position + Vector3(0, 0.9, 0))


## Tout droit en arrière, jusque dans la cour.
func _reculer(v: Voiture, cour: Rect2) -> void:
	v.commande_externe = {"gaz": -0.5, "volant": 0.0}
	for i in 1200:
		if cour.grow(-0.8).has_point(Vector2(v.position.x, v.position.z)):
			break
		await get_tree().physics_frame
	v.commande_externe = {"gaz": 0.6, "volant": 0.0}
	await _images(40)
	v.commande_externe = {}


func _suivre(t: String, but: Dictionary) -> bool:
	var a := jeu.atelier
	var z := a.zone_travail() if a.zone_travail() != "" else "garage1"
	var comptoir := _point("atelier:%s:comptoir" % z)
	if comptoir == null:                       # les autres garages : l'accueil du lieu
		comptoir = _point("monde:porte:" + z)
	var etape := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var pas := etape.phrase.to_lower()
	var monter := t.begins_with("Montez la voiture") or pas.begins_with("montez la voiture") or pas.contains("marquage jaune")
	var au_travail := a.ordres.filter(func(o: Dictionary) -> bool: return o.etat == "travail" and str(o.zone) == z)
	var au_comptoir := a.ordres.any(func(o: Dictionary) -> bool: return o.etat == "accueil") and not (a.client and a.client.en_marche())
	if jeu.mode == "volant":
		if monter:
			var v := jeu.voiture_conduite
			var ch: Array[Vector3] = []
			var n := 0                     # le pont que l'anneau montre : l'équipe peut occuper l'autre
			var g: Garage = Garage.par_zone.get(z, jeu.garage)
			for i in g.ponts.size():
				if etape.repere.is_finite() and g.ponts[i].global_position.distance_to(etape.repere) < g.ponts[n].global_position.distance_to(etape.repere):
					n = i
			ch.assign(g.chemin_vers_pont(n))
			await _lire("au volant")
			await _conduire(v, ch)
		await _lire("au volant")
		await _action("voiture")
		await _images(30)
		return true
	if t.begins_with("Présentez-vous"):
		await _agir(comptoir)
		await _images(20)
		var ok := await _presser("Devenir apprenti")
		await _images(30)
		return ok
	if "finissez demain" in jeu.hud.lbl_fiche.text and Partie.minute >= 1200.0 and jeu.mode == "pieton" and au_travail.size() > 0:
		dire("DORT ET FINIRA DEMAIN : %s" % au_travail[0].nom)
		t = "allez dormir"
	if t.contains("allez dormir"):
		await _lire("le soir")
		await _trajet()
		var porte := _porte("appart")
		if porte == null or not await _agir(porte):
			dire("OBJECTIF IMPOSSIBLE À SUIVRE : porte du logement introuvable")
			Partie.minute = 1439.0
			await _images(200)
			return true
		await _images(20)
		if not await _presser("Dormir jusqu'à"):
			Interface.fermer_tout()
			return false
		await _images(300)
		await _lire("au réveil")
		await _trajet()
		return true
	var en_attente := au_travail.all(func(o: Dictionary) -> bool: return (jeu.get_meta("carriere") as Carriere)._attend_livraison(o))      # il prend un autre client pendant ce temps
	if t.begins_with("Accueillez") or (au_comptoir and en_attente):
		if not au_comptoir:
			return false
		await _agir(comptoir)
		await _images(15)
		var fait := await _presser("Accepter le travail")
		_debut = _image
		await _images(15)
		Interface.fermer_tout()
		return fait
	if t.begins_with("Rendez la voiture") or pas.begins_with("rendez"):
		for x: Dictionary in au_travail:
			if a.pret_a_rendre(x) == "" and _acceptes.has(x.id):
				var ev := a.evaluer(x)
				dire("NOTE %d · %s · attente à l'accueil %d min · travail %d min · retard %d min%s · fautes %.1f · manque %d · inutiles %d · %s" % [int(ev.note), x.nom, int(_acceptes[x.id] - float(x.ot0)), int(a.t_ouvert() - _acceptes[x.id]),
					int(maxf(0.0, a.t_ouvert() - float(x.promis))), " (première fois)" if x.has("premiere") else "", a.familles_de(x).reduce(func(s: float, g: GestesTravail) -> float: return s + g.malus(), 0.0), (ev.manque as Array).size(), (ev.inut as Array).size(), " ; ".join(ev.remarques)])
		await _agir(comptoir)
		await _images(15)
		if not await _presser("Rendre la voiture"):
			Interface.fermer_tout()
			return false
		await _images(15)
		if _trouver("Rendre les clés"):
			await _presser("Rendre les clés")
			await _images(15)
		await _lire("facture")
		Interface.fermer_tout()
		_clients += 1
		etape.forcee = {}
		etape.imposee = false
		dire("RENDUE n° %d · %.0f s depuis l'accueil · %s" % [_clients, (_image - _debut) / 60.0, _fini])
		await _images(60)
		return true
	if au_travail.is_empty():
		return false
	var o: Dictionary = au_travail[0]
	for x: Dictionary in au_travail:
		if x.id == etape.suivie:
			o = x
	var v := a.voiture_de(o)
	if t.begins_with("Prenez les pièces") or pas.begins_with("prenez les pièces"):
		await _agir(_point("atelier:%s:etagere" % z))
		await _images(15)
		var pris := await _presser("Prendre les pièces des voitures en cours")
		Interface.fermer_tout()
		await _images(40)
		return pris
	if pas.contains("faites-la placer"):
		await _lire("de travers")
		for i: Interactif in jeu.interactions.liste:
			if i.est_visible() and i.texte() == "Faire placer la voiture":
				dire("FAIT PLACER la voiture sur le pont (cap %.2f)" % v.physique.ry)
				await _agir(i)
				await _images(40)
				return true
		dire("« FAIRE PLACER » INTROUVABLE")
		return false
	if pas.contains("pas au milieu du pont"):      # il ne sait pas braquer : il reprend le volant, ne fait pas mieux et redescend
		dire("DE TRAVERS sur le pont (cap %.2f)" % v.physique.ry)
		await _lire("de travers")
		jeu.monter(v)
		await _images(300)
		await _action("voiture")
		await _images(30)
		return true
	if pas.contains("prendre le volant") or monter:
		await _se_poster(v)
		await _images(10)
		await _lire("devant la voiture")
		await _action("voiture")
		await _images(20)
		if jeu.mode != "volant":
			var pres := jeu.voiture_proche()
			dire("NE PEUT PAS PRENDRE LE VOLANT · étape « %s » · verrouillée %s, commandée %s, levée %s, à %.1f m, la plus proche %s, touches %s, pause %s" % [etape.phrase, v.verrouillee, v.commande_externe, v.hauteur_imposee,
				v.global_position.distance_to(jeu.pieton.global_position), pres.name if pres else "aucune", Interface.touches_libres(), get_tree().paused])
			return false
		if not monter:
			var cour: Rect2 = a.garages[z].cour
			var d0 := Vector2(v.position.x, v.position.z)
			await _reculer(v, cour)
			var d1 := Vector2(v.position.x, v.position.z)
			if OS.has_environment("MOTS"):
				dire("RECUL de %s à %s, cap %.2f, vitesse %.1f, cour %s ; voitures proches : %s" % [d0, Vector2(v.position.x, v.position.z), v.physique.ry, v.physique.u, cour,
					jeu.voitures.filter(func(x: Voiture) -> bool: return is_instance_valid(x) and x != v and x.global_position.distance_to(v.global_position) < 12.0).map(func(x: Voiture) -> String: return "%s %s" % [x.name, x.global_position])])
			if not cour.has_point(Vector2(v.position.x, v.position.z)):      # il recule tout droit, sans savoir corriger : on l'y pose
				var place := (a.garages[z] as GarageAtelier).place_libre(jeu.voitures.filter(func(x: Voiture) -> bool: return x != v))
				if place >= 0:
					v.placer(a.garages[z].places[place][0], a.garages[z].places[place][1])
					_blocage("voiture replacée dans la cour par le script")
					dire("   sortie de %s à %s, cour %s" % [d0, d1, cour])
		return true
	if etape.attente and not etape.forcee.is_empty():      # il suivait celle-là de mémoire et elle n'avance plus (pont, livraison) : une autre
		var autres := au_travail.filter(func(x: Dictionary) -> bool: return x != etape.forcee)
		_de_memoire.erase(etape.forcee.id)
		etape.forcee = {}
		etape.imposee = false
		if not autres.is_empty():
			dire("PASSE À UNE AUTRE : %s" % autres[0].nom)
			etape.forcee = autres[0]
			etape.imposee = true
			await _images(40)
			if not etape.attente:
				return true
			etape.forcee = {}
			etape.imposee = false
		await _images(120)
		return false
	await _images(30)                      # l'anneau se déplace jusqu'au geste suivant
	if etape.phrase == "" and not etape.aide_pour(o):      # un travail déjà fait : il le refait de mémoire, comme l'aide le lui montrait
		if not _de_memoire.has(o.id):
			_de_memoire[o.id] = true
			dire("SANS AIDE, déjà fait : %s (%d voitures rendues)" % [o.nom, int(a.stats.rendues)])
			etape.forcee = o
			etape.imposee = true
		return true
	if etape.cible:
		var avant := etape.cible
		await _agir(avant)
		if avant.geste and Interface.panneau_actif() and avant.est_visible():
			dire("FENÊTRE AU LIEU DU GESTE %s à %s · joueur %s, œil %s, regard %s · voiture %s cap %.2f · refus « %s » · visé maintenant %s · fenêtre « %s »" % [avant.nom, avant.position(), jeu.pieton.global_position, jeu.pieton.tete.global_position, jeu.pieton.direction_regard(),
				v.global_position, v.physique.ry, avant.pourquoi_pas(), jeu.interactions.cible.nom if jeu.interactions.cible else "rien", (Interface.panneau_actif() as Panneau).titre])
		if Interface.panneau_actif():
			await _lire("fenêtre ouverte par l'étape")
			dire("FENÊTRE de l'étape « %s » : %s" % [etape.phrase, _boutons_vus()])
			if _trouver("Prendre les pièces des voitures en cours"):
				await _presser("Prendre les pièces des voitures en cours")
			elif _trouver("Jeter les"):
				await _presser("Jeter les")
			elif "déposez les roues" in etape.phrase:
				for debut: String in ["Déposer", "Démonter les roues", "Retirer les roues"]:
					if _trouver(debut):
						await _presser(debut)
						break
			elif "valise" in etape.phrase and _trouver("Valise de diagnostic"):
				await _presser("Valise de diagnostic")
				await _images(20)
				await _lire("valise de diagnostic")
			elif "inspecter" in etape.phrase or "contrôler" in etape.phrase:
				await _inspecter(etape)
			Interface.fermer_tout()
		return true
	if etape.repere.is_finite() and etape.phrase != "":      # « retournez à la voiture » : l'anneau est sur elle
		await _lire("loin de la voiture")
		await _se_poster(v)
		await _images(40)
		return true
	return false
