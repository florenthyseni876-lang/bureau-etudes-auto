class_name EtapeSuivante
extends Node3D
## « Que faire maintenant ? » (js/46 hintUpdate et putRing) : un anneau vert sur le prochain geste utile de la voiture devant soi, et sa
## phrase dans la fiche de travail. Réglage `Reglages.etape_suivante` : pour les premiers travaux (moins de quatre voitures rendues,
## comme sur le web), toujours, jamais.
## L'avancement est celui de l'objectif (`PremierClient.phase`) : comptoir, pièces, voiture sur le pont, réparation, tout refermer, cour,
## comptoir. Pendant la réparation, la famille de gestes dit la suite (`GestesTravail.suivant()`) ; si l'outil manque, c'est la servante ;
## si le pont ou le capot doit bouger, sa commande. Quand il faut rouler, l'anneau est sur la voiture, puis sur le pont ou la cour (`repere`).

const PREMIERS := 4
const AU_GARAGE := 45.0            ## m : plus loin du comptoir, l'aide se tait

var jeu: Jeu
var outils: Outillage
var cible: Interactif              ## point montré, ou null
var repere := Vector3.INF         ## endroit montré quand il n'y a pas de point à viser (voiture à conduire, pont, cour)
var phrase := ""
var imposee := false               ## le travail automatique suit ces étapes, quel que soit le réglage
var _anneau: Sprite3D
var _t := 0.0


func _ready() -> void:
	_anneau = Sprite3D.new()
	_anneau.texture = _texture()
	_anneau.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_anneau.no_depth_test = true
	_anneau.fixed_size = true
	_anneau.pixel_size = 0.0011
	_anneau.render_priority = 5
	_anneau.modulate = Color(0.45, 1.0, 0.6, 0.95)
	_anneau.visible = false
	add_child(_anneau)


func active() -> bool:
	if Partie.invite:
		return false
	if imposee:
		return true
	match Reglages.etape_suivante:
		1:
			return true
		2:
			return false
	return int(jeu.atelier.stats.rendues) < PREMIERS


func _process(delta: float) -> void:
	if jeu.atelier == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.3
		_chercher()
	var montre := cible != null and cible.est_visible() and not get_tree().paused and cible != jeu.interactions.cible
	_anneau.visible = montre or repere.is_finite() and not get_tree().paused
	if _anneau.visible and not montre:
		_anneau.global_position = repere
	elif montre:
		_anneau.global_position = cible.position()
		_anneau.scale = Vector3.ONE * (1.0 + 0.14 * sin(Time.get_ticks_msec() / 190.0))


func texte_fiche() -> String:
	return "" if phrase == "" else "[color=#7fe08a]➜ Étape suivante :[/color] %s" % phrase


func _chercher() -> void:
	cible = null
	repere = Vector3.INF
	phrase = ""
	if not active():
		return
	var suivi := _suivi()
	if not suivi.is_empty() and _hors_reparation(suivi):
		return
	if jeu.mode != "pieton":
		return
	if outils.voiture == null or not is_instance_valid(outils.voiture):
		var v := jeu.atelier.voiture_de(suivi) if not suivi.is_empty() else null
		if v:                                # à l'autre bout du garage
			repere = v.global_position + Vector3(0, 1.0, 0)
			phrase = "retournez à la voiture pour continuer."
		return
	if not outils.manquants().is_empty() and outils.chariot.visible:
		cible = _nomme("outils:servante")
		phrase = "prenez les outils à la servante, le chariot rouge."
		return
	if outils._travail.has("commande"):
		_tuning(outils._travail.commande)
	elif outils._travail.has("ordre"):
		_atelier(outils._travail.ordre)
		if cible == null and not outils._travail.ordre.has("noir") and not phrase.begins_with("Attendez"):
			_livraison(outils._travail.ordre)


## Plus rien à faire sans une pièce commandée : laquelle, et quand elle arrive.
func _livraison(o: Dictionary) -> void:
	var a := jeu.atelier
	var ids: Array = PremierClient.pieces(a, o).rupture
	var due := -1
	for c: Dictionary in a.stock.commandes(str(o.zone)):
		if ids.any(func(id: String) -> bool: return (c.items as Dictionary).has(id)):
			due = int(c.due) if due < 0 else mini(due, int(c.due))
	if due >= 0:
		phrase = "attendez la livraison : %s, %s." % [PremierClient._noms(o, ids), StockAtelier.texte_echeance(due, a.t_abs())]


## Le travail à suivre : la voiture devant soi, celle du client qu'on conduit, sinon celle du garage où l'on est.
func _suivi() -> Dictionary:
	var a := jeu.atelier
	if jeu.mode == "volant":
		for o: Dictionary in a.ordres:
			if a.voiture_de(o) == jeu.voiture_conduite and o.get("etat", "") == "travail" and not o.has("noir") and not o.has("staff"):
				return o
		return {}
	if jeu.mode != "pieton":
		return {}
	if outils._travail.has("commande"):
		return {}
	if outils._travail.has("ordre") and outils._travail.ordre.has("noir"):
		return {}
	var o := PremierClient._voiture(a)
	if o.is_empty() or a.a_ami(o):
		return {}
	var g := a.garage_de(o)
	return o if g and g.comptoir and g.comptoir.global_position.distance_to(jeu.pieton.global_position) < AU_GARAGE else {}


## Tout ce qui n'est pas la réparation elle-même. Vrai si c'est ce qu'il faut faire maintenant.
func _hors_reparation(o: Dictionary) -> bool:
	var a := jeu.atelier
	var v := a.voiture_de(o)
	var g := a.garage_de(o)
	var conduit: bool = jeu.mode == "volant"
	if o.etat == "arrivee":
		phrase = "un client arrive : attendez-le au comptoir d'accueil."
		return true
	if o.etat == "accueil":
		cible = _nomme("atelier:%s:comptoir" % o.zone)
		phrase = "accueillez le client au comptoir."
		return true
	var p := PremierClient.phase(a, o)
	if conduit and not p in ["monter", "ramener"]:
		if p == "reparer":
			phrase = "la voiture est sur le pont : arrêtez-vous et descendez (%s)." % Reglages.nom_touche("voiture")
		return true
	if not conduit and _encombre():
		cible = _nomme("atelier:%s:etabli" % o.zone)
		phrase = "votre inventaire est plein : à l'établi, jetez les pièces usagées."
		return true
	match p:
		"commander":
			cible = _nomme("atelier:%s:ordinateur" % o.zone)
			phrase = "une pièce manque au stock : commandez-la à l'ordinateur du bureau."
		"prendre":
			cible = _nomme("atelier:%s:etagere" % o.zone)
			phrase = "prenez les pièces neuves à l'étagère."
		"monter":
			var libres := a.ponts_libres(str(o.zone))
			if g.ponts.is_empty() or (libres.is_empty() and not conduit):
				return false                       # rien où la monter : les gestes possibles au sol
			var ici := v.global_position
			var pont := g.ponts[int(libres[0])] if not libres.is_empty() else g.ponts[0]
			for i: int in libres:
				if g.ponts[i].global_position.distance_to(ici) < pont.global_position.distance_to(ici):
					pont = g.ponts[i]
			repere = pont.global_position + Vector3(0, 0.6, 0) if conduit else ici + Vector3(0, 1.0, 0)
			phrase = "montez la voiture sur le pont : arrêtez-la sur le marquage jaune, puis descendez (%s)." % Reglages.nom_touche("voiture") if conduit \
				else "montez la voiture sur le pont : %s pour prendre le volant." % Reglages.nom_touche("voiture")
		"refermer":
			_refermer(o)
		"ramener":
			if conduit:
				var place := g.place_libre(jeu.voitures.filter(func(x: Voiture) -> bool: return x != v))
				var la := g.cour.get_center()
				repere = (g.places[place][0] as Vector3 if place >= 0 and g.dans_la_cour(g.places[place][0]) else Vector3(la.x, float(jeu.ville.hauteur_sol(la.x, la.y)), la.y)) + Vector3(0, 0.6, 0)
				phrase = "garez la voiture dans la cour, puis descendez (%s)." % Reglages.nom_touche("voiture") if not g.dans_la_cour(v.global_position) \
					else "la voiture est dans la cour : descendez (%s)." % Reglages.nom_touche("voiture")
			else:
				repere = v.global_position + Vector3(0, 1.0, 0)
				phrase = "ramenez la voiture dans la cour : %s pour prendre le volant." % Reglages.nom_touche("voiture")
		"rendre":
			cible = _nomme("atelier:%s:comptoir" % o.zone)
			phrase = "rendez la voiture au client, au comptoir."
		_:
			return false
	return true


## Travail fini : pont à baisser, capot à refermer ; le reste se lit dans ce qui empêche de rendre la voiture.
func _refermer(o: Dictionary) -> void:
	for n: String in ["@baisser", "@fermer"]:
		var it := _commande(o, n)
		if it:
			_montrer(it)
			if it.pourquoi_pas() != "":
				phrase = it.pourquoi_pas()
			return
	phrase = jeu.atelier.mots(o, "à refermer : %s." % " ; ".join(jeu.atelier.blocage(o)))


## Plus une place pour une pièce, alors que des pièces usagées peuvent partir.
func _encombre() -> bool:
	var inv := jeu.atelier.inventaire
	return inv.plein() and inv.objets.any(func(it: Dictionary) -> bool: return it.k == "usagee" and not InventaireAtelier.bloquee(it, jeu.atelier.ordres))


func _tuning(o: Dictionary) -> void:
	for it in jeu.interactions.liste:
		if it.nom.begins_with("%s%s:" % [GestesTuning.PREFIXE, o.id]) and it.est_visible() and it.pourquoi_pas() == "":
			_montrer(it)
			return


func _atelier(o: Dictionary) -> void:
	phrase = jeu.atelier.manque(o)
	for f: GestesTravail in jeu.atelier.familles_de(o):
		if f.manque() == "" and f.blocage().is_empty() and not f.conseil():
			continue
		var prefixe: String = {"GestesFreins": "freins", "GestesPieces": "pieces", "GestesVidange": "vidange"}.get((f.get_script() as GDScript).get_global_name(), "")
		for n: String in f.suivant():
			var it := _commande(o, n) if n.begins_with("@") else _geste("%s:%s:%s" % [prefixe, o.id, n])
			if it:
				_montrer(it)
				return
		if not f.suivant().is_empty():
			for n: String in f.suivant():      # huile qui coule, niveau ou outil à acheter : on dit pourquoi
				for it in jeu.interactions.liste:
					if it.nom.begins_with("%s:%s:%s" % [prefixe, o.id, n]) and it.est_visible() and it.pourquoi_pas() != "":
						phrase = it.pourquoi_pas()
						return
			return          # rien à faire pour l'instant (l'huile coule, la pièce manque) : la phrase le dit
	if o.has("noir") and Diagnostic.trouvee(o) and Diagnostic.a_remplacer(o).all(func(id: String) -> bool: return o.done.has(id)) and not jeu.atelier.blocage(o).is_empty():
		_refermer(o)


## Premier point possible dont le nom commence ainsi.
func _geste(debut: String) -> Interactif:
	for it in jeu.interactions.liste:
		if (it.nom == debut or it.nom.begins_with(debut if debut.ends_with(":") else debut + ":")) and it.est_visible() and it.pourquoi_pas() == "":
			return it
	return null


## Pont ou capot, seulement s'il faut encore y toucher.
func _commande(o: Dictionary, n: String) -> Interactif:
	var pont := jeu.atelier.pont_de(jeu.atelier.voiture_de(o))
	match n:
		"@lever", "@baisser":
			if pont and (pont.hauteur <= 0.0) == (n == "@lever"):
				return _pres(pont.commande)
		"@ouvrir", "@fermer":
			if (int(o.st.capot) == 0) == (n == "@ouvrir"):
				return _nomme("atelier:%s:capot" % o.id)
	return null


func _montrer(it: Interactif) -> void:
	cible = it
	var outil := OutilsGeste.dire(OutilsGeste.demande(it, outils.voiture.carrosserie.modele_id))
	phrase = jeu.atelier.mots_du_point(it.nom, it.texte()) + (" · " + outil if outil != "" else "") + "."


func _nomme(nom: String) -> Interactif:
	for it in jeu.interactions.liste:
		if it.nom == nom and it.est_visible():
			return it
	return null


## Point d'interaction posé sur ce nœud.
func _pres(n: Node3D) -> Interactif:
	for it in jeu.interactions.liste:
		if it.noeud == n and it.est_visible():
			return it
	return null


func _texture() -> ImageTexture:
	const N := 96
	var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(x - N * 0.5 + 0.5, y - N * 0.5 + 0.5).length() / (N * 0.5)
			var a := clampf(1.0 - absf(d - 0.82) / 0.1, 0.0, 1.0)
			im.set_pixel(x, y, Color(1, 1, 1, minf(1.0, a * 1.8)))
	return ImageTexture.create_from_image(im)
