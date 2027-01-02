class_name Interactions
extends Node3D
## Gestion des interactions à pied : trouve le point visé (le plus proche du centre de l'écran, à portée),
## l'entoure d'un repère, affiche l'action (ou la raison qui l'empêche), gère l'appui et le maintien de E.

## Un geste sur la voiture (écrou, vis, bouchon) est petit ; la fenêtre de l'endroit (« Roues avant », « Dessous ») est grande et juste devant.
##  · un geste qu'on peut faire gagne sur une fenêtre jusqu'à 8 degrés du regard (au-delà, on vise le pneu ou le reste : la fenêtre reste
##    accessible), et sur tout le reste (commande du pont derrière) jusqu'à 4,5 ;
##  · un geste qu'on ne peut pas encore faire aussi, jusqu'à 4,5 degrés : il dit ce qui manque (« Il vous faut : boulonneuse ») ;
##  · « Inspecter », « Observer » (secondaire) gagne sur la fenêtre s'il est mieux visé qu'elle et à moins de 2,6 degrés, et sur un geste à plus de 8 ;
##  · la cible garde un léger avantage : elle ne saute pas de l'un à l'autre quand on ne bouge presque pas.
const GESTES := ["freins", "pieces", "vidange", "prepa"]
const PRES_FENETRE := 0.14
const PRES := 0.08
const PRES_VOIR := 0.045
const GARDE := 0.05             ## (un quart de degré sur un écrou : on passe quand même à son voisin) avantage de la cible actuelle, sur la note et sur les angles
const IMPOSSIBLE := 0.5         ## recul d'un point impossible : il ne cache plus un point faisable visé presque aussi bien

signal action_faite(inter: Interactif)

var liste: Array[Interactif] = []
var cible: Interactif
var _maintenu := 0.0
var _en_continu := false
var _repere: Sprite3D
var _attente_relache := false   ## E était déjà tenu quand la cible a changé : il faut le relâcher avant d'agir
var bruitages: Bruitages
## Jeu à deux, chez l'invité : detour.call(interactif, "fait" | "tenir" | "lacher") → vrai s'il s'en charge (demande à l'hôte).
var detour: Callable
var traduire: Callable          ## facultatif : Callable(nom du point, texte) → texte dit avec les mots du lieu


func _ready() -> void:
	_repere = Sprite3D.new()
	_repere.texture = _texture_anneau()
	_repere.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_repere.no_depth_test = true
	_repere.fixed_size = true
	_repere.pixel_size = 0.0009
	_repere.modulate = Color(1.0, 0.8, 0.3, 0.95)
	_repere.render_priority = 10
	_repere.visible = false
	add_child(_repere)


## Ce qui empêche l'action, comme on le montre au joueur.
func raison_dite(i: Interactif) -> String:
	var r := i.pourquoi_pas()
	return str(traduire.call(i.nom, r)) if r != "" and traduire.is_valid() else r


func ajouter(i: Interactif) -> Interactif:
	i.retire = false
	i.geste = i.nom.get_slice(":", 0) in GESTES
	liste.append(i)
	return i


func retirer_par_nom(prefixe: String) -> void:
	liste = liste.filter(func(i: Interactif) -> bool:
		i.retire = i.nom.begins_with(prefixe)
		return not i.retire)


## Appelé à chaque image par le piéton : `oeil` = position des yeux, `regard` = direction (unitaire).
## Renvoie {texte (BBCode), progression (−1 sans barre)} pour l'interface.
func mettre_a_jour(oeil: Vector3, regard: Vector3, delta: float, actif: bool) -> Dictionary:
	if not actif:
		_repere.visible = false
		_annuler()
		cible = null
		return {"texte": "", "progression": -1.0}
	# choix de la cible : petit angle entre le regard et la direction du point, pondéré par sa taille apparente
	var meilleure: Interactif = null
	var meilleur_score := INF
	# (un point de la voiture qui n'ouvre pas de fenêtre maintenant, le capot à refermer, est lui aussi un geste : au mieux visé)
	var angle_meilleure := INF
	var geste: Interactif = null              # le geste faisable le mieux visé
	var score_geste := INF
	var angle_geste := INF
	var refus: Interactif = null              # le geste impossible le mieux visé
	var angle_refus := PRES
	var voir: Interactif = null               # ce qu'on peut inspecter ou observer
	var angle_voir := PRES_VOIR
	for i in liste:
		# la distance d'abord : il y a deux cents points dans la ville, et savoir si l'un est visible peut coûter cher
		if i.noeud == null or not is_instance_valid(i.noeud) or not i.noeud.is_inside_tree():
			continue
		var d := i.position() - oeil
		var dist := d.length()
		if dist > i.portee or dist < 0.05 or not i.est_visible():
			continue
		var angle := regard.angle_to(d / dist)
		var tolerance := atan2(i.rayon, dist) + 0.07
		if angle > tolerance * 2.2:
			continue
		var score := angle / tolerance + dist * 0.05 + (2.5 if i.secondaire else 0.0)
		if i == cible:
			score -= GARDE
			angle *= 1.0 - GARDE
		var utile := i.geste and (score < score_geste and angle < PRES_FENETRE or angle < angle_refus) or i.secondaire and angle < angle_voir
		if not utile and score >= meilleur_score or derriere_un_mur(oeil, oeil + d):
			continue
		var possible := i.pourquoi_pas() == ""
		if i.geste and possible and score < score_geste and angle < PRES_FENETRE:
			geste = i
			score_geste = score
			angle_geste = angle
		elif i.geste and not possible and angle < angle_refus:
			refus = i
			angle_refus = angle
		elif i.secondaire and angle < angle_voir:
			voir = i
			angle_voir = angle
		if not possible:      # deux points au même endroit : celui qu'on peut faire d'abord
			score += IMPOSSIBLE
		if score < meilleur_score:
			meilleur_score = score
			meilleure = i
			angle_meilleure = angle
	if meilleure != null and not meilleure.geste:
		var fenetre := meilleure.est_une_fenetre()
		if geste != null and (fenetre or angle_geste < PRES and not meilleure.fenetre.is_valid()):
			meilleure = geste
		elif fenetre and refus != null:
			meilleure = refus
		elif fenetre and voir != null and angle_voir < angle_meilleure:
			meilleure = voir
	elif meilleure != null and voir != null and angle_meilleure > PRES_FENETRE:
		meilleure = voir
	if meilleure != cible:
		_annuler()
		cible = meilleure
		_attente_relache = Input.is_action_pressed("interagir")
	if _attente_relache and not Input.is_action_pressed("interagir"):
		_attente_relache = false
	if cible == null:
		_repere.visible = false
		return {"texte": "", "progression": -1.0}
	_repere.visible = true
	_repere.global_position = cible.position()
	var touche := "[b][color=#fbb83f]%s[/color][/b]" % Reglages.nom_touche("interagir")
	var empeche := raison_dite(cible)
	if empeche != "":
		_repere.modulate = Color(0.75, 0.75, 0.78, 0.8)
		_annuler()
		return {"texte": "%s\n[color=#a8acb4]%s[/color]" % [cible.texte(), empeche], "progression": -1.0}
	_repere.modulate = Color(1.0, 0.8, 0.3, 0.95)
	var progression := -1.0
	var appuye := Input.is_action_pressed("interagir") and not _attente_relache
	if cible.continu:
		if appuye:
			if not _en_continu:
				_en_continu = true
			agir_continu(cible, delta)
			_bruit(cible.son, true)
			if cible.progression.is_valid():
				progression = cible.progression.call()
		elif _en_continu:
			_en_continu = false
			_bruit("", false)
			relacher(cible)
		return {"texte": "%s maintenir · %s" % [touche, cible.texte()], "progression": progression}
	if cible.maintien <= 0.0:
		if Input.is_action_just_pressed("interagir") and not _attente_relache:
			_executer(cible)
		return {"texte": "%s %s" % [touche, cible.texte()], "progression": -1.0}
	# action à maintenir
	if appuye:
		_maintenu += delta
		_bruit(cible.son, true)
		if _maintenu >= cible.maintien:
			_maintenu = 0.0
			_bruit("", false)
			_executer(cible)
			return {"texte": "", "progression": -1.0}
		progression = _maintenu / cible.maintien
	else:
		_maintenu = 0.0
		_bruit("", false)
	return {"texte": "%s maintenir · %s" % [touche, cible.texte()], "progression": progression}


## Le mur d'un garage est-il entre l'œil et ce point ? Regardé seulement si l'un est dedans et l'autre dehors : à l'intérieur, étagères et
## comptoirs, qui sont aussi des obstacles, cacheraient leurs propres points.
func derriere_un_mur(oeil: Vector3, p: Vector3) -> bool:
	for g: Variant in Garage.par_zone.values():
		if is_instance_valid(g) and (g as Garage).interieur.has_point(Vector2(oeil.x, oeil.z)) != (g as Garage).interieur.has_point(Vector2(p.x, p.z)):
			var q := PhysicsRayQueryParameters3D.create(oeil, p, Outils3D.COUCHE_MURS)
			return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return false


func _executer(i: Interactif) -> void:
	if bruitages:
		bruitages.jouer("fait")
	agir(i)


## Fait l'action d'un point (ou la demande à l'hôte, chez l'invité).
func agir(i: Interactif) -> void:
	if detour.is_valid() and detour.call(i, "fait"):
		return
	i.action.call()
	action_faite.emit(i)


func agir_continu(i: Interactif, delta: float) -> void:
	if not (detour.is_valid() and detour.call(i, "tenir")):
		i.action.call(delta)


func relacher(i: Interactif) -> void:
	if i.relache.is_valid() and not (detour.is_valid() and detour.call(i, "lacher")):
		i.relache.call()


func _annuler() -> void:
	_maintenu = 0.0
	if _en_continu and cible:
		relacher(cible)
	_en_continu = false
	_bruit("", false)


func _bruit(nom: String, actif: bool) -> void:
	if bruitages:
		bruitages.continu(nom if actif else "")


func _texture_anneau() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf(1.0 - absf(d - 24.0) / 3.0, 0.0, 1.0)
			if d < 3.5:
				a = 1.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)
