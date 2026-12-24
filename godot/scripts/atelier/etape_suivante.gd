class_name EtapeSuivante
extends Node3D
## « Que faire maintenant ? » (js/46 hintUpdate et putRing) : un anneau vert sur le prochain geste utile de la voiture devant soi, et sa
## phrase dans la fiche de travail. Réglage `Reglages.etape_suivante` : pour les premiers travaux (moins de quatre voitures rendues,
## comme sur le web), toujours, jamais.
## La famille de gestes dit la suite (`GestesTravail.suivant()`) ; si l'outil manque, c'est la servante ; si le pont ou le capot doit
## bouger, sa commande.

const PREMIERS := 4

var jeu: Jeu
var outils: Outillage
var cible: Interactif              ## point montré, ou null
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
	_anneau.visible = montre
	if montre:
		_anneau.global_position = cible.position()
		_anneau.scale = Vector3.ONE * (1.0 + 0.14 * sin(Time.get_ticks_msec() / 190.0))


func texte_fiche() -> String:
	return "" if phrase == "" else "[color=#7fe08a]➜ Étape suivante :[/color] %s" % phrase


func _chercher() -> void:
	cible = null
	phrase = ""
	if not active() or jeu.mode != "pieton" or outils.voiture == null or not is_instance_valid(outils.voiture):
		return
	if not outils.manquants().is_empty() and outils.chariot.visible:
		cible = _nomme("outils:servante")
		phrase = "prenez les outils à la servante, le chariot rouge."
		return
	if outils._travail.has("commande"):
		_tuning(outils._travail.commande)
	elif outils._travail.has("ordre"):
		var o: Dictionary = outils._travail.ordre
		if _encombre() and not o.has("noir"):
			cible = _nomme("atelier:%s:etabli" % o.zone)
			phrase = "votre inventaire est plein : à l'établi, jetez les pièces usagées."
			return
		var b := jeu.atelier.besoins(str(o.zone))
		if not (b[0] as Array).is_empty() and not o.has("noir"):
			cible = _nomme("atelier:%s:etagere" % o.zone)
			phrase = "prenez les pièces neuves à l'étagère."
			if cible:
				return
		_atelier(o)
		if cible == null and (o.ordre as Array).any(func(id: String) -> bool: return (b[1] as Array).has(id)):
			cible = _nomme("atelier:%s:ordinateur" % o.zone)
			phrase = "une pièce manque au stock : commandez-la à l'ordinateur du bureau."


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
			for n: String in f.suivant():      # niveau insuffisant ou outil à acheter : on dit pourquoi
				for it in jeu.interactions.liste:
					if it.nom.begins_with("%s:%s:%s" % [prefixe, o.id, n]) and it.est_visible() and (it.pourquoi_pas().begins_with("R") or "en vente" in it.pourquoi_pas()):
						phrase = it.pourquoi_pas()
						return
			return          # rien à faire pour l'instant (l'huile coule, la pièce manque) : la phrase le dit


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
	phrase = it.texte() + (" · " + outil if outil != "" else "") + "."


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
