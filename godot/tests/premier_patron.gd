extends "res://tests/premiere_heure.gd"
## Les deux premiers jours d'un patron qui lit tout et ne suit que l'écran : il reprend le Garage du Coin un matin, avec tout juste l'argent
## qu'il faut, sert ses clients, recrute, reçoit les CV, fait passer l'entretien, commande. Même lecteur et même journal que la première heure.
##   GRAINE=21 MOTS=1 outils/premier_quart.sh clavier premier_patron
## Lignes de plus : COMPTE (chaque mouvement du compte du garage), FENÊTRE;mots visibles;mots en tout;fois;titre, et ce que le joueur n'a jamais lu.

const JOURS := 2                   ## jours pleins après celui de l'achat

var _depart := 0
var _fenetres := {}               ## titre → {vus, tout, fois}
var _ouverte: Panneau
var _ops := 0
var _essais := {}                 ## objectif → fois de suite sans effet


func _process(d: float) -> void:
	super(d)
	if jeu == null or _image % 20 != 0:
		return
	var p := Interface.panneau_actif() as Panneau
	if p != null:
		var t := RegEx.create_from_string("[0-9]+([.,][0-9]+)?").sub(p.titre, "#", true)
		var q: Dictionary = _fenetres.get_or_add(t, {"vus": 0, "tout": 0, "fois": 0})
		if p != _ouverte:
			q.fois += 1
		var ecran := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
		var vus := 0
		var tout := 0
		for c: Node in p.find_children("*", "Control", true, false):
			if not (c is Label or c is Button or c is RichTextLabel) or not (c as Control).is_visible_in_tree():
				continue
			var n := ((c as RichTextLabel).get_parsed_text() if c is RichTextLabel else str(c.get("text"))).split(" ", false).size()
			tout += n
			var r := (c as Control).get_global_rect()
			var s: Node = c.get_parent()
			while s is Control:
				if s is ScrollContainer:
					r = r.intersection((s as Control).get_global_rect())
				s = s.get_parent()
			if ecran.intersects(r) and r.size.y >= 8.0:
				vus += n
		q.vus = maxi(q.vus, vus)
		q.tout = maxi(q.tout, tout)
	_ouverte = p
	var car := jeu.get_meta("carriere") as Carriere if jeu.has_meta("carriere") else null
	if car and car.c.coin:
		var ops: Array = car.societe("garage1").ops
		for op: Dictionary in ops.slice(_ops):
			print("COMPTE %5.0f s · jour %d %s · %+.2f · %s → %.2f" % [_image / 60.0, int(op.jour), op.heure, float(op.dx), op.motif, float(car.societe("garage1").compte)])
		_ops = ops.size()


func _partie() -> bool:
	var a := jeu.atelier
	var graine := int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 21
	_ecouter()
	await _images(60)
	if not await _presser("Nouvelle partie"):
		return false
	await _images(60)
	var car := _car()
	seed(graine)
	a._rng.seed = graine
	car.employes.rng.seed = graine
	car.patron.rng.seed = graine
	car.embaucher("meca")
	car.c.stats.merge({"jobs": 20, "vid": 6, "paid": 20}, true)
	a.stats.rendues = 20
	a.stats.note = 92
	a.stats.pannes = 3
	a.reputation = 45.0
	a.vidange_vue = true
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 460.0
	a.stats.faits = {}
	for id: String in ["huile", "filtre_huile", "filtre_air", "filtre_hab", "batterie", "essuie", "ampoules", "pneus", "plaq_av", "disq_av", "bougies"]:
		a.stats.faits[id] = 1
	a.stats.aide_dite = true
	car.c.dipl["cap"] = 1
	var own := ReglesCarriere.reprise()
	Partie.argent = float(own.prix) + float(own.reserve) + 400.0
	Partie.jour = 8
	Partie.minute = 490.0
	_depart = Partie.jour
	jeu.voiture.placer(Vector3(-37.5, 0, Ville.STATIONNEMENT), -PI * 0.5)      # au bord, pas au milieu de la voie
	await _images(10)
	if jeu.mode == "volant":
		jeu.descendre()
	dire("PRÉPARÉ : mécanicien au Garage du Coin, 20 voitures, réputation 45, CAP, niveau %d partout, %s en poche (reprise %s + %s), réserve du garage : %d pièces" % [a.niveau("entretien"), Partie.euros(Partie.argent),
		Partie.euros(float(own.prix)), Partie.euros(float(own.reserve)), a.stock.total("garage1")])
	await _images(30)
	await _lire("avant la reprise")
	await _agir(_point("atelier:garage1:comptoir"))
	await _images(20)
	if not await _presser("Reprendre le garage"):
		dire("REPRISE IMPOSSIBLE : %s" % car.raison_reprise())
		return false
	await _images(20)
	await _lire("garage repris")
	Interface.fermer_tout()
	await _images(20)
	await _lire("patron, fenêtre fermée")
	dire("REPRIS · %s en poche, compte %s, %d pièces en réserve" % [Partie.euros(Partie.argent), Partie.euros(float(car.societe("garage1").compte)), a.stock.total("garage1")])
	await _boucle(func() -> bool: return Partie.jour > _depart + JOURS or _image > 60 * 5400)
	_retours()
	for t: String in _fenetres:
		print("FENÊTRE;%d;%d;%d;%s" % [_fenetres[t].vus, _fenetres[t].tout, _fenetres[t].fois, t])
	var s := car.societe("garage1")
	dire("BILAN %d voitures rendues par lui, équipe %s, jour %d, poche %s, compte %s, réserve %d pièces, commande du soir %s" % [_clients, car.employes.staff("garage1").map(func(e: Dictionary) -> String: return "%s (%d voitures)" % [e.nom, int(e.stats.voitures)]), Partie.jour,
		Partie.euros(Partie.argent), Partie.euros(float(s.compte)), a.stock.total("garage1"), "oui" if car.patron.G("garage1").auto.on else "non"])
	return true


func _bureau(bouton: String) -> bool:
	if not await _agir(_point("atelier:garage1:ordinateur")):
		return false
	await _images(15)
	return await _presser(bouton)


## Les objectifs du patron, tels que l'écran les dit ; le reste comme un mécanicien.
func _suivre(t: String, but: Dictionary) -> bool:
	if jeu.mode != "volant":
		var fait := await _pas_du_patron(t)
		if fait:
			if _essais.get(t, 0) >= 3:
				dire("SANS EFFET trois fois : « %s » — %s" % [t, but.get("aide", "")])
				_essais[t] = -1000
			_essais[t] = int(_essais.get(t, 0)) + 1
			return true
		var pas := (jeu.get_node("EtapeSuivante") as EtapeSuivante).phrase
		if "commandez-la" in pas or t.begins_with("Pièce en rupture"):
			return await _commander()
		if pas.begins_with("accueillez le client"):
			return await super("Accueillez", but)
	return await super(t, but)


func _pas_du_patron(t: String) -> bool:
	if int(_essais.get(t, 0)) < 0 or not jeu.atelier.ouvert():
		return false
	if t.begins_with("Recrutez votre premier salarié"):
		if not await _bureau("Recruter"):
			return false
		await _images(15)
		await _presser("Publier l'annonce")
		await _images(20)
		await _lire("annonce publiée")
		Interface.fermer_tout()
		return true
	if t.begins_with("Convoquez un candidat"):
		if not await _bureau("CV reçus"):
			return false
		await _images(15)
		await _presser("Ouvrir le CV")
		await _images(15)
		await _presser("Dans 2 heures" if _trouver("Dans 2 heures") else "Demain à 9 h")
		await _images(20)
		await _lire("rendez-vous pris")
		Interface.fermer_tout()
		return true
	if t.contains("attend pour son entretien"):
		if not await _bureau("Commencer l'entretien"):
			return false
		await _images(15)
		for k in 14:
			var p := Interface.panneau_actif() as Panneau
			if p == null or _trouver("« Je vous embauche"):
				break
			var choix := p.boutons().filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.text != "✕" and b.text != "Interrompre")
			if choix.is_empty() or not await _presser((choix[0] as Button).text):
				break
			await _images(10)
		await _presser("« Je vous embauche")
		await _images(20)
		await _lire("après l'entretien")
		dire("ENTRETIEN FINI · équipe : %s" % [_car().employes.staff("garage1").map(func(e: Dictionary) -> String: return "%s, %s par mois" % [e.nom, Partie.euros(float(e.salaire))])])
		Interface.fermer_tout()
		return true
	if t.begins_with("Renflouez"):
		if not await _bureau("Compte du garage"):
			return false
		await _images(15)
		var ok := await _presser("Apporter 500 €")
		await _images(15)
		Interface.fermer_tout()
		return ok
	return false


## La fenêtre de commande : ce que le panier propose, avec l'apport s'il en demande un.
func _commander() -> bool:
	var z := jeu.atelier.zone_travail()
	await _agir(_point("atelier:%s:ordinateur" % (z if z != "" else "garage1")))
	await _images(20)
	if _trouver("Commander des pièces"):
		await _presser("Commander des pièces")
		await _images(20)
	await _lire("fenêtre de commande")
	dire("COMMANDE : %s" % [_boutons_vus().slice(0, 12)])
	if _trouver("Apporter"):
		await _presser("Apporter")
		await _images(20)
	if _trouver("Express") and not _trouver("Express").disabled:
		await _presser("Express")
		await _images(20)
	var ok := await _presser("Commander ·" if jeu.atelier.payeur(jeu.atelier.zone_travail()) != "emp" else "Commander")
	await _images(20)
	await _lire("commande passée")
	Interface.fermer_tout()
	return ok
