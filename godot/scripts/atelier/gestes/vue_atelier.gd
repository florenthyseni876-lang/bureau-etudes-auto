class_name VueAtelier
extends Control
## Vue rapprochée de l'atelier (portage de js/46z-meca-zoom.js et js/46m-meca-menu-actions.js) : viser une vis de 1 cm à
## 2 m est pénible ; un clic droit devant une pièce (croix haut à la manette) approche la caméra, le joueur reste immobile
## et la souris devient un pointeur.
##   · glisser avec le clic droit : tourner autour de la zone ; molette : s'approcher ou s'éloigner ;
##   · survoler : la pièce la plus proche du pointeur est entourée, avec son nom ou ce qui empêche le geste ;
##   · cliquer : menu de l'action, seule ou « tous (N) » pour les pièces de la même famille (cinq écrous, quatre vis…) ;
##     le geste se fait tout seul, avec sa durée et son bruit ; l'ordre des séries suit les règles (serrage en étoile) ;
##   · boutons en bas : zones voisines (roues, moteur, dessous, habitacle) ;
##   · à la manette : stick gauche = curseur (ralenti sur une pièce), A = menu puis choix, B = retour, stick droit = tourner,
##     croix gauche / droite = pièce précédente ou suivante (la caméra la suit),
##     gâchettes = distance, LB / RB = zone précédente ou suivante ;
##   · moteur et dessous : la vue choisit un angle d'où le geste se voit ; enfermé entre des pièces, elle les perce autour de lui (Visibilite) ;
##   · la fiche des étapes du travail reste affichée à droite ;
##   · Échap, E ou « Retour » : retour à pied. Pendant une série, Échap l'interrompt d'abord.
## C'est un panneau de l'Interface : le jeu ignore ses commandes tant qu'il est ouvert.
## Tests : entrer(), zones(), aller(zone), cibles(), entrees(cible), lancer(cible, serie), occupe(), quitter().

const DUREE_ENTREE := 0.42
const DISTANCE_MIN := 0.26
const DISTANCE_MAX := 1.9
const RAYON_VUE := 1.5            ## m : cibles proposées autour du centre
const PIXELS := 34.0              ## rayon de capture du pointeur
const MAX_SERIE := 60
const FAMILLES := ["freins:", "pieces:", "vidange:", GestesTuning.PREFIXE]
const COINS := {"0": "Roue avant gauche", "1": "Roue avant droite", "2": "Roue arrière gauche", "3": "Roue arrière droite"}

var jeu: Jeu
var voiture: Voiture
var zone := ""
var centre := Vector3.ZERO
var azimut := 0.0
var elevation := 0.0
var distance := 1.0
var _t := 0.0                     ## 0 (vue du joueur) → 1 (cadrage atteint)
var _depart := Transform3D.IDENTITY
var _fov_depart := 72.0
var _survol: Interactif
var _geste: Interactif            ## geste automatique en cours
var _ecoule := 0.0
var _serie := {}                  ## {famille, libelle, n}
var _glisse := false
var _etiquette: RichTextLabel
var _menu: PanelContainer
var _fiche: PanelContainer
var _texte_fiche: RichTextLabel
var _t_fiche := 0.0
var _manette := false             ## le curseur est mené au stick (sinon à la souris)
var _curseur := Vector2.ZERO
var _but: Interactif              ## point pour lequel la vue est cadrée
var _percee := false              ## le point est enfermé entre d'autres pièces : on perce celles-ci (Carrosserie.percer)
var _voilee: Array = []           ## pièce des gestes rendue translucide : elle cachait sa propre vis
var _a_degager := false           ## les obstacles se calculent encore
var _vers: Interactif             ## le curseur reste sur cette pièce pendant que la caméra s'approche (manette)
var _boutons: HBoxContainer
var _lampe: OmniLight3D           ## frontale : la baie et les passages de roue sont sombres de près


## Ouvre la vue sur l'élément visé par le joueur à pied ; null si ce n'est pas une pièce de voiture.
static func entrer(p_jeu: Jeu, it: Interactif) -> VueAtelier:
	if it == null or Interface.bloque_le_jeu() or p_jeu.mode != "pieton" or not _est_piece(it):
		return null
	var v := _voiture_de(p_jeu.atelier, it)
	if v == null:
		return null
	var vue := VueAtelier.new()
	vue.name = "VueAtelier"
	vue.jeu = p_jeu
	vue.voiture = v
	vue._depart = p_jeu.camera.global_transform
	vue._fov_depart = p_jeu.camera.fov
	Interface.ouvrir(vue)
	p_jeu.camera.changer_mode("libre")
	vue._lampe = OmniLight3D.new()
	vue._lampe.light_energy = 0.0
	vue._lampe.omni_range = 2.4
	vue._lampe.light_specular = 0.3
	vue._lampe.position = Vector3(0.12, 0.18, 0.0)
	p_jeu.camera.add_child(vue._lampe)
	vue.zone = vue._zone_de(it)
	vue._cadrer(it)
	if Reglages.manette_active:
		vue._prendre_manette()
		vue._vers = it
	vue._maj_boutons()
	return vue


static func _est_piece(it: Interactif) -> bool:
	return FAMILLES.any(func(f: String) -> bool: return it.nom.begins_with(f))


static func _voiture_de(a: Atelier, it: Interactif) -> Voiture:
	if it.nom.begins_with(GestesTuning.PREFIXE):
		var gt := GestesTuning.de(a.jeu)
		return gt.voiture_du_point(it.nom) if gt else null
	var id := it.nom.get_slice(":", 1)
	for o: Dictionary in a.ordres:
		if str(o.id) == id:
			return a.voiture_de(o)
	return null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_etiquette = RichTextLabel.new()
	_etiquette.bbcode_enabled = true
	_etiquette.fit_content = true
	_etiquette.autowrap_mode = TextServer.AUTOWRAP_OFF
	_etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etiquette.add_theme_stylebox_override("normal", Interface.style_panneau(0.85))
	add_child(_etiquette)
	_fiche = PanelContainer.new()
	_fiche.add_theme_stylebox_override("panel", Interface.style_panneau(0.72))
	_fiche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texte_fiche = RichTextLabel.new()
	_texte_fiche.bbcode_enabled = true
	_texte_fiche.fit_content = true
	_texte_fiche.scroll_active = false
	_texte_fiche.custom_minimum_size = Vector2(280, 0)
	_texte_fiche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texte_fiche.add_theme_font_size_override("normal_font_size", 14)
	_texte_fiche.add_theme_font_size_override("bold_font_size", 15)
	_fiche.add_child(_texte_fiche)
	add_child(_fiche)
	_boutons = HBoxContainer.new()
	_boutons.add_theme_constant_override("separation", 8)
	add_child(_boutons)


func _exit_tree() -> void:
	if _lampe and is_instance_valid(_lampe):
		_lampe.queue_free()
	if jeu == null or not is_instance_valid(jeu) or not jeu.is_inside_tree():
		return
	_couper_geste()
	_refermer_percee()
	if jeu.mode == "pieton":
		jeu.camera.changer_mode("pieton")


func quitter() -> void:
	if Interface.panneau_actif() == self:
		Interface.fermer(self)


# ═══════════ Zones et cibles ═══════════

## roue:0..3, moteur, dessous ou habitacle : d'après le nom du point (freins:<ordre>:ecrou:<coin>:…) ou la pièce.
func _zone_de(it: Interactif) -> String:
	var p := it.nom.split(":")
	if p[0] + ":" == GestesTuning.PREFIXE:
		return "roue:" + p[2].right(1) if p[2].begins_with("roue") else p[2]
	if p[0] == "freins":
		return "habitacle" if p[2] == "pedale" else "roue:" + (p[3] if p.size() > 3 else "0")
	if p[0] == "vidange":
		return "moteur" if p[2] in ["remplissage", "verser", "jauge", "entonnoir"] else "dessous"
	if p[2] == "portiere":
		return "habitacle"
	if p[2].begins_with("protection"):
		return "dessous"
	if p[2] in ["bougie", "courroie"]:
		return "moteur"
	match str(Catalogues.piece(p[3]).zone):
		"dessous":
			return "dessous"
		"cabine":
			return "habitacle"
	return "moteur"


static func nom_zone(z: String) -> String:
	if z.begins_with("roue:"):
		return COINS[z.get_slice(":", 1)]
	return {"moteur": "Moteur", "dessous": "Dessous", "habitacle": "Habitacle", "carrosserie": "Carrosserie"}.get(z, z)


## Points de cette voiture proposés maintenant (zone donnée, ou toutes).
func cibles(z: String = "") -> Array[Interactif]:
	var l: Array[Interactif] = []
	for it in jeu.interactions.liste:
		if _est_piece(it) and it.est_visible() and _voiture_de(jeu.atelier, it) == voiture and (z == "" or _zone_de(it) == z):
			l.append(it)
	return l


func zones() -> Array[String]:
	var l: Array[String] = []
	for it in cibles():
		var z := _zone_de(it)
		if not l.has(z):
			l.append(z)
	l.sort()
	return l


func aller(z: String) -> void:
	var c := cibles(z)
	if c.is_empty():
		return
	zone = z
	_approcher(null)
	if _manette:
		_vers = _premiere()


## La caméra part d'où elle est et va cadrer cette pièce (ou la zone).
func _approcher(it: Interactif) -> void:
	_fermer_menu()
	_depart = jeu.camera.global_transform
	_fov_depart = jeu.camera.fov
	_cadrer(it)


## La pièce de la zone la plus proche du centre de l'image, de préférence une dont le geste est possible.
func _premiere() -> Interactif:
	var mieux: Interactif = null
	var score := INF
	for it in cibles(zone):
		var d := it.position().distance_to(centre) + (0.0 if it.pourquoi_pas() == "" else 10.0)
		if d < score:
			score = d
			mieux = it
	return mieux


func _prendre_manette() -> void:
	if _manette:
		return
	_manette = true
	_curseur = size * 0.5
	if is_node_ready():
		_maj_boutons()


## Pièce précédente (−1) ou suivante (+1) de la zone : le curseur s'y pose ; hors de vue (l'autre côté de la voiture), la caméra y va.
func piece_suivante(sens: int) -> void:
	var l := cibles(zone)
	if l.is_empty() or occupe():
		return
	_prendre_manette()
	var ici := _vers if _vers else _survol
	var it := l[posmod(l.find(ici) + sens, l.size())] if l.has(ici) else _premiere()
	var e := _ecran(it)
	if it.position().distance_to(centre) > RAYON_VUE * 0.6 or e == Vector2.INF or not Rect2(Vector2.ZERO, size).grow(-60.0).has_point(e) or not se_voit(it):
		_approcher(it)
	_vers = it


## Centre, distance et angles : la roue de face, le moteur par-dessus, le dessous par en dessous.
func _cadrer(it: Interactif) -> void:
	var pts: Array[Vector3] = []
	if it == null and zone == "carrosserie":      # des panneaux tout autour de la voiture : on va au plus proche
		for c in cibles(zone):
			if it == null or c.position().distance_to(_depart.origin) < it.position().distance_to(_depart.origin):
				it = c
	for c in cibles(zone):
		if it == null or c.position().distance_to(it.position()) < 0.45:
			pts.append(c.position())
	if pts.is_empty():
		pts.append(it.position() if it else voiture.global_position)
	if _manette and it != null:
		_vers = it
	centre = Vector3.ZERO
	for p in pts:
		centre += p / pts.size()
	var r := 0.12
	for p in pts:
		r = maxf(r, p.distance_to(centre))
	if zone.begins_with("roue:"):
		r = maxf(r, 0.24)
	elif it != null and it.nom.begins_with(GestesTuning.PREFIXE):      # une pièce entière à poser : on la voit dans son entourage
		r = maxf(r, 0.34)
	distance = distance_pour(r)
	var b := voiture.global_transform.basis
	var a := angle_de_depart(zone, centre - voiture.global_position, b.x, b.z)
	azimut = a.x
	elevation = a.y
	_t = 0.0
	_but = it if it else _premiere()
	_degager(pts)


static func distance_pour(rayon_points: float) -> float:
	return clampf(minf(rayon_points, 0.6) * 1.3 / tan(deg_to_rad(27.5)) + 0.12, DISTANCE_MIN, DISTANCE_MAX)


## Angle habituel d'une zone (azimut, élévation) : `d` = du milieu de la voiture au point, `gauche` et `avant` = ses axes.
static func angle_de_depart(z: String, d: Vector3, gauche: Vector3, avant: Vector3) -> Vector2:
	var dehors := gauche * (1.0 if d.dot(gauche) >= 0.0 else -1.0)
	var bout := avant * (1.0 if d.dot(avant) >= 0.0 else -1.0)
	var h := dehors + bout * 0.35
	var el := 0.12
	match z:
		"moteur":
			h = bout + dehors * 0.35
			el = 0.95
		"dessous":
			h = bout * 0.5 + dehors
			el = -0.8
		"habitacle":
			h = dehors
			el = 0.35
	return Vector2(atan2(h.x, h.z), el)


## Repère du modèle de la voiture, où sont les obstacles.
func _repere() -> Transform3D:
	return (voiture.carrosserie.suspendu.get_node("Modele") as Node3D).global_transform


## Ce qui peut cacher ce point : la voiture, et la pièce que montrent les gestes. Vide tant que le compartiment se calcule.
func _obstacles(it: Interactif) -> Array:
	var o := voiture.carrosserie.obstacles()
	if o.is_empty():
		return []
	var p := _piece_de(it)
	var piece := Visibilite.de_la_piece(p, _repere().affine_inverse() * (p.get_parent() as Node3D).global_transform) if p else null
	return o + [piece] if piece else o


## Pièce des gestes que tient cette fixation (null pour le reste : une pièce ne se cache pas elle-même, seulement ses vis).
func _piece_de(it: Interactif) -> Node3D:
	var p: Node = it.noeud if str(it.noeud.name).begins_with("Fixation") else null
	while p and p != voiture.carrosserie and not str(p.name).begins_with("Piece_"):
		p = p.get_parent()
	return p as Node3D if p != voiture.carrosserie else null


## Moteur et dessous : si une autre pièce cache le point qu'on vient voir, on prend l'angle le plus proche d'où il se voit ; si aucun ne le
## montre, on perce la mécanique autour de lui (la tôle, elle, reste pleine).
func _degager(pts: Array[Vector3]) -> void:
	_a_degager = false
	_refermer_percee()
	if not zone in ["moteur", "dessous"] or _but == null:
		return
	var o := _obstacles(_but)
	if o.is_empty():                     # le compartiment se calcule encore : on y reviendra
		_a_degager = true
		return
	var rep := _repere()
	var inv := rep.affine_inverse()
	var lacet := rep.basis.get_euler().y
	var c := inv * centre
	var points := pts.map(func(p: Vector3) -> Vector3: return inv * p)
	var sol := float(jeu.ville.hauteur_sol(centre.x, centre.z)) + 0.2 - rep.origin.y
	var r := Visibilite.cadrer(o, inv * _but.position(), points, c, azimut - lacet, elevation, distance, sol, DISTANCE_MIN)
	if not r.but_vu:
		_percee = true
		r = Visibilite.cadrer([o[1]], inv * _but.position(), points, inv * _but.position(), azimut - lacet, elevation, distance, sol, DISTANCE_MIN, o)
		voiture.carrosserie.percer(_but.position())
		var piece := _piece_de(_but)
		if piece:
			_voilee = piece.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return not str(n.get_parent().name).begins_with("Fixation") and not str(n.name).begins_with("Fixation"))
			for n: MeshInstance3D in _voilee:
				if n.has_meta("geo"):                  # vraie pièce du compartiment : percée comme le reste
					n.material_override = MateriauxVoiture.percee()
				else:
					n.transparency = 0.7
	azimut = float(r.azimut) + lacet
	elevation = r.elevation
	distance = r.distance
	centre = rep * (r.centre as Vector3)


func _refermer_percee() -> void:
	if not _percee:
		return
	_percee = false
	if is_instance_valid(voiture):
		voiture.carrosserie.percer(null)
	for n: Variant in _voilee:
		if is_instance_valid(n):
			(n as MeshInstance3D).transparency = 0.0
			if (n as MeshInstance3D).has_meta("geo"):
				(n as MeshInstance3D).material_override = null
	_voilee = []


## Cette pièce se voit-elle de l'endroit où va la caméra ?
func se_voit(it: Interactif) -> bool:
	var o := _obstacles(it)
	if o.is_empty() or not zone in ["moteur", "dessous"]:
		return true
	var inv := _repere().affine_inverse()
	return (_percee and it == _but) or Visibilite.vu(o, inv * _pose().origin, inv * it.position())


func _pose() -> Transform3D:
	var dir := Vector3(sin(azimut) * cos(elevation), sin(elevation), cos(azimut) * cos(elevation))
	var p := centre + dir * distance
	p.y = maxf(p.y, float(jeu.ville.hauteur_sol(p.x, p.z)) + 0.2)
	return Transform3D(Basis.IDENTITY, p).looking_at(centre, Vector3.UP)


# ═══════════ Menu d'actions et séries (js/46m) ═══════════

## « freins:o1:ecrou:0:3 » → « freins:o1:ecrou:0: » ; les libellés se comparent sans leurs numéros.
static func famille(nom: String) -> String:
	return nom.rstrip("0123456789")


static func _sans_numero(t: String) -> String:
	var s := ""
	for ch in t:
		if not ch.is_valid_int():
			s += ch
	return s


## Prochaine pièce de la famille qui propose la même action, possible maintenant (ou null).
func _suivante(fam: String, lab: String) -> Interactif:
	for it in cibles():
		if famille(it.nom) == fam and not it.continu and _sans_numero(it.texte()) == lab and it.pourquoi_pas() == "":
			return it
	return null


## Lignes du menu : [{lab, possible, raison, serie, n}].
func entrees(it: Interactif) -> Array:
	var r := jeu.interactions.raison_dite(it)
	var l := [{"lab": it.texte(), "possible": r == "", "raison": r, "serie": false, "n": 1}]
	var fam := famille(it.nom)
	var lab := _sans_numero(it.texte())
	var memes := cibles().filter(func(c: Interactif) -> bool: return famille(c.nom) == fam and _sans_numero(c.texte()) == lab)
	if memes.size() > 1 and not it.continu and not " les écrous " in it.texte():      # ce geste-là les fait déjà tous (GestesFreins)
		l.append({"lab": "%s — tous (%d)" % [_court(it.texte()), memes.size()], "possible": _suivante(fam, lab) != null, "raison": r, "serie": true, "n": memes.size()})
	return l


static func _court(t: String) -> String:
	return t.split(" (")[0].split(" :")[0]


func lancer(it: Interactif, en_serie: bool = false) -> bool:
	_fermer_menu()
	if occupe():
		return false
	if en_serie:
		_serie = {"famille": famille(it.nom), "lab": _sans_numero(it.texte()), "n": 0}
		it = _suivante(_serie.famille, _serie.lab)
	if it == null or it.pourquoi_pas() != "":
		_serie = {}
		return false
	_geste = it
	_ecoule = 0.0
	_montrer_geste()
	return true


## Le geste qui commence se voit : sinon la caméra tourne jusqu'à lui.
func _montrer_geste() -> void:
	if _geste and not se_voit(_geste):
		_approcher(_geste)


func occupe() -> bool:
	return _geste != null


func _couper_geste() -> void:
	if _geste != null and _geste.continu:
		jeu.interactions.relacher(_geste)
	_geste = null
	_serie = {}
	if jeu.interactions.bruitages:
		jeu.interactions.bruitages.continu("")


func _avancer_geste(delta: float) -> void:
	if _geste == null:
		return
	if not _geste.est_visible() or _geste.pourquoi_pas() != "":
		_couper_geste()
		return
	if jeu.interactions.bruitages:
		jeu.interactions.bruitages.continu(_geste.son)
	if _geste.continu:   # verser l'huile : tant que le bouton de la souris est tenu
		jeu.interactions.agir_continu(_geste, delta)
		return
	_ecoule += delta
	if _ecoule < _geste.maintien:
		return
	var fait := _geste
	_geste = null
	if jeu.interactions.bruitages:
		jeu.interactions.bruitages.continu("")
		jeu.interactions.bruitages.jouer("fait")
	jeu.interactions.agir(fait)
	if not _serie.is_empty():
		_serie.n += 1
		_geste = _suivante(_serie.famille, _serie.lab) if int(_serie.n) < MAX_SERIE else null
		_ecoule = 0.0
		if _geste == null:
			_serie = {}
	if _geste == null:
		_apres_geste()
	else:
		_montrer_geste()
	_maj_boutons()


## Plus rien à faire dans l'image, mais encore dans la zone (les panneaux autour de la voiture) : la caméra va à la pièce la plus proche.
func _apres_geste() -> void:
	var l := cibles(zone)
	if l.is_empty() or l.any(func(it: Interactif) -> bool: return it.position().distance_to(centre) <= RAYON_VUE and se_voit(it)):
		return
	var pres := l[0]
	for it in l:
		if it.position().distance_to(centre) < pres.position().distance_to(centre):
			pres = it
	_approcher(pres)


func _ouvrir_menu(it: Interactif, pos: Vector2) -> void:
	_fermer_menu()
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", Interface.style_panneau(0.95))
	var v := VBoxContainer.new()
	_menu.add_child(v)
	var outil := OutilsGeste.pour(it, voiture.modele_id)
	if outil != "":
		var lb := Label.new()
		lb.text = "Outil : " + outil
		lb.add_theme_color_override("font_color", Color(0.98, 0.72, 0.25))
		v.add_child(lb)
	for l: Dictionary in entrees(it):
		var bt := Button.new()
		bt.text = str(l.lab) if l.possible else "%s\n%s" % [l.lab, l.raison]
		bt.disabled = not l.possible
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.pressed.connect(lancer.bind(it, l.serie))
		v.add_child(bt)
	add_child(_menu)
	if _manette:   # la croix et le stick choisissent la ligne, A la lance
		for bt: Button in v.find_children("*", "Button", true, false):
			if not bt.disabled:
				bt.grab_focus()
				break
	_menu.reset_size()
	_menu.position = pos.clamp(Vector2(8, 8), (size - _menu.get_combined_minimum_size() - Vector2(8, 8)).max(Vector2(8, 8)))


func _fermer_menu() -> void:
	if _menu and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null


func _maj_boutons() -> void:
	for n in _boutons.get_children():
		_boutons.remove_child(n)
		n.queue_free()
	var ajouter := func(t: String, f: Callable, actif: bool) -> void:
		var bt := Button.new()
		bt.text = t
		bt.disabled = actif
		bt.focus_mode = Control.FOCUS_NONE
		bt.pressed.connect(f)
		_boutons.add_child(bt)
	ajouter.call("Retour (%s)" % ("B" if _manette else Reglages.nom_touche("menu")), quitter, false)
	for z in zones():
		ajouter.call(nom_zone(z), aller.bind(z), z == zone)


# ═══════════ Image et souris ═══════════

func _process(delta: float) -> void:
	if voiture == null or not is_instance_valid(voiture) or jeu.mode != "pieton":
		quitter()
		return
	if _a_degager and not voiture.carrosserie.obstacles().is_empty():
		if _but and _but.est_visible():
			_approcher(_but)
		_a_degager = false
	_t = minf(1.0, _t + delta / DUREE_ENTREE)
	var k := _t * _t * (3.0 - 2.0 * _t)
	jeu.camera.global_transform = _depart.interpolate_with(_pose(), k)
	jeu.camera.fov = lerpf(_fov_depart, 55.0, k)
	_lampe.light_energy = 0.9 * k
	_avancer_geste(delta)
	_lire_manette(delta)
	_maj_fiche(delta)
	if _vers:       # le curseur suit sa pièce jusqu'à l'arrivée de la caméra
		if _vers.est_visible() and _ecran(_vers) != Vector2.INF:
			_curseur = _ecran(_vers).clamp(Vector2.ZERO, size)
		if _t >= 1.0:
			_vers = null
	if _menu == null and not _glisse and _geste == null:
		_survol = _sous(pointeur())
	_boutons.position = Vector2(16, size.y - _boutons.size.y - 44)
	_maj_etiquette()
	queue_redraw()


func pointeur() -> Vector2:
	return _curseur if _manette else get_local_mouse_position()


## Fiche des étapes du travail (même texte que la fiche du jeu, sans l'objectif général), quatre fois par seconde.
func _maj_fiche(delta: float) -> void:
	_t_fiche -= delta
	if _t_fiche > 0.0:
		return
	_t_fiche = 0.25
	var gt := GestesTuning.de(jeu)
	var tuning := gt.texte_fiche() if gt and gt.travaux.values().any(func(w: Dictionary) -> bool: return w.voiture == voiture) else ""
	_texte_fiche.text = tuning if tuning != "" else PanneauxAtelier._fiche_ordres(jeu.atelier)
	_fiche.visible = _texte_fiche.text != ""
	_fiche.reset_size()
	_fiche.position = Vector2(size.x - _fiche.size.x - 16, 16)


func _axe(a: JoyAxis) -> float:
	var x := Reglages.axe(a)
	return 0.0 if absf(x) < 0.18 else x


func _lire_manette(delta: float) -> void:
	piloter(Vector2(_axe(JOY_AXIS_LEFT_X), _axe(JOY_AXIS_LEFT_Y)), Vector2(_axe(JOY_AXIS_RIGHT_X), _axe(JOY_AXIS_RIGHT_Y)),
		_axe(JOY_AXIS_TRIGGER_RIGHT) - _axe(JOY_AXIS_TRIGGER_LEFT), delta)


## Sticks et gâchettes : curseur, rotation, distance.
func piloter(gauche: Vector2, droite: Vector2, zoom: float, delta: float) -> void:
	if droite != Vector2.ZERO:
		tourner(-droite.x * 2.2 * delta, droite.y * 1.6 * delta)
	if zoom != 0.0:
		distance = clampf(distance * (1.0 - zoom * delta), DISTANCE_MIN, DISTANCE_MAX)
	if gauche == Vector2.ZERO or _menu != null:
		return
	_prendre_manette()
	_vers = null
	# plus lent quand une pièce est sous le curseur : on s'y arrête sans la dépasser
	var vitesse := size.y * (0.35 if _survol else 0.85)
	_curseur = (_curseur + gauche * gauche.length() * vitesse * delta).clamp(Vector2.ZERO, size)


## Zone voisine dans l'ordre des boutons (−1 ou +1).
func zone_suivante(sens: int) -> void:
	var z := zones()
	if not z.is_empty() and z != [zone]:       # la zone affichée peut être finie : elle n'est plus dans la liste
		aller(z[posmod(z.find(zone) + sens, z.size())] if z.has(zone) else z[0 if sens > 0 else -1])
		_maj_boutons()


## Validation (clic gauche ou A) : ouvre le menu de la pièce, ou verse tant que c'est tenu.
func _valider(presse: bool, pos: Vector2) -> void:
	if not presse:
		if _geste and _geste.continu:
			_couper_geste()
	elif _menu:
		_fermer_menu()
	elif _geste == null and _survol:
		if _survol.continu:
			lancer(_survol)
		else:
			_ouvrir_menu(_survol, pos + Vector2(14, 0))


func _ecran(it: Interactif) -> Vector2:
	var p := it.position()
	return Vector2.INF if jeu.camera.is_position_behind(p) else jeu.camera.unproject_position(p)


## Cible la plus proche du pointeur ; à écart égal, celle qui est devant.
func _sous(pos: Vector2) -> Interactif:
	var mieux: Interactif = null
	var score := INF
	for it in cibles():
		if it.position().distance_to(centre) > RAYON_VUE:
			continue
		var e := _ecran(it)
		if e == Vector2.INF:
			continue
		var prof := jeu.camera.global_position.distance_to(it.position())
		var rayon_px := maxf(PIXELS, it.rayon / prof * size.y * 0.7)
		var d := e.distance_to(pos)
		if d < rayon_px and d + prof * 8.0 < score:
			score = d + prof * 8.0
			mieux = it
	return mieux


func _maj_etiquette() -> void:
	var it := _geste if _geste else _survol
	_etiquette.visible = it != null and _menu == null
	if it == null:
		return
	var r := jeu.interactions.raison_dite(it)
	var outil := OutilsGeste.pour(it, voiture.modele_id)
	_etiquette.text = "[b]%s[/b]" % it.texte() + ("\n[color=#fbb83f]%s[/color]" % outil if outil != "" else "") + ("\n[color=#a8acb4]%s[/color]" % r if r != "" else "")
	_etiquette.reset_size()
	var e := _ecran(it)
	if e != Vector2.INF:
		var bas := 32.0
		if _percee:                      # sous l'ouverture, pour ne pas la recouvrir
			var c := _ecran(_but)
			var trou := MateriauxVoiture.OUVERTURE * 1.06 * size.y * 0.5 / tan(deg_to_rad(jeu.camera.fov * 0.5)) / maxf(0.1, jeu.camera.global_position.distance_to(_but.position()))
			if c != Vector2.INF and absf(e.x - c.x) < trou + _etiquette.size.x * 0.5 and e.y + bas < c.y + trou:
				bas = c.y + trou + 10.0 - e.y
		_etiquette.position = (e + Vector2(-_etiquette.size.x * 0.5, bas)).clamp(Vector2(8, 8), (size - _etiquette.size - Vector2(8, 8)).max(Vector2(8, 8)))


func _draw() -> void:
	# aide propre à la vue, à la place de celle de la marche à pied
	draw_rect(Rect2(0, size.y - 38, size.x, 38), Color(0.06, 0.07, 0.09, 0.94))
	var aide := "A : choisir un geste · croix ← → : pièce suivante · stick gauche : curseur · stick droit : tourner · gâchettes : distance · LB / RB : zone · B : retour" if _manette else \
		"Clic : choisir un geste · clic droit glissé : tourner · molette : distance · %s ou %s : retour" % [Reglages.nom_touche("interagir"), Reglages.nom_touche("menu")]
	if _percee:
		aide = "Pièces percées pour voir le geste · " + aide
	draw_string(get_theme_default_font(), Vector2(16, size.y - 14), aide, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 15, Color(0.88, 0.89, 0.91))
	if _manette and _menu == null:
		draw_arc(_curseur, 9.0, 0.0, TAU, 28, Color(0, 0, 0, 0.6), 4.0, true)
		draw_arc(_curseur, 9.0, 0.0, TAU, 28, Color.WHITE, 2.0, true)
		draw_circle(_curseur, 2.0, Color.WHITE)
	for it in cibles():
		if it.position().distance_to(centre) > RAYON_VUE:
			continue
		var e := _ecran(it)
		if e == Vector2.INF:
			continue
		var possible := it.pourquoi_pas() == ""
		if it == _geste:
			draw_arc(e, 22.0, 0.0, TAU, 40, Color(0, 0, 0, 0.5), 7.0, true)
			var f := float(it.progression.call()) if it.continu and it.progression.is_valid() else _ecoule / maxf(0.01, it.maintien)
			draw_arc(e, 22.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(f, 0.0, 1.0), 40, Color(1.0, 0.74, 0.25), 5.0, true)
		elif it == _survol:
			draw_arc(e, 18.0, 0.0, TAU, 40, Color(1.0, 0.74, 0.25) if possible else Color(0.75, 0.75, 0.78), 3.0, true)
		else:
			draw_circle(e, 4.5, Color(0, 0, 0, 0.45))
			draw_circle(e, 3.2, Color(1.0, 0.8, 0.3, 0.95) if possible else Color(0.75, 0.75, 0.78, 0.7))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_RIGHT:
				_glisse = mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(DISTANCE_MIN, distance * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(DISTANCE_MAX, distance * 1.1)
			MOUSE_BUTTON_LEFT:
				_valider(mb.pressed, mb.position)
		accept_event()
	elif ev is InputEventMouseMotion and not _glisse:
		if (ev as InputEventMouseMotion).relative.length() > 1.0 and _manette:
			_manette = false
			_vers = null
			_maj_boutons()
	elif ev is InputEventMouseMotion and _glisse:
		var mm := ev as InputEventMouseMotion
		tourner(-mm.relative.x * 0.006, mm.relative.y * 0.005)
		accept_event()


func tourner(az: float, el: float) -> void:
	azimut += az
	elevation = clampf(elevation + el, -1.45, 1.45)


func _input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton:
		_bouton_manette(ev as InputEventJoypadButton)
		return
	if ev.is_echo() or not (ev.is_action_pressed("menu") or ev.is_action_pressed("interagir")):
		return
	get_viewport().set_input_as_handled()
	_reculer()


## Ferme le menu, sinon interrompt le geste ou la série, sinon revient à pied.
func _reculer() -> void:
	if _menu:
		_fermer_menu()
	elif _geste or not _serie.is_empty():
		_couper_geste()
	else:
		quitter.call_deferred()


## A : menu, puis ligne choisie ; B : retour ; LB / RB : zones. La croix reste à la navigation du menu.
func _bouton_manette(b: InputEventJoypadButton) -> void:
	var croix := b.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	if croix and _menu:
		return
	get_viewport().set_input_as_handled()
	match b.button_index:
		JOY_BUTTON_A:
			if b.pressed and _menu:
				var choisi := get_viewport().gui_get_focus_owner() as Button
				if choisi and _menu.is_ancestor_of(choisi):
					choisi.pressed.emit()
				else:
					_fermer_menu()
			else:
				if b.pressed and not _manette:
					_prendre_manette()
					_survol = _sous(_curseur)
				_valider(b.pressed, _curseur)
		JOY_BUTTON_B, JOY_BUTTON_START:
			if b.pressed:
				_reculer()
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			if b.pressed:
				piece_suivante(1 if b.button_index == JOY_BUTTON_DPAD_RIGHT else -1)
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if b.pressed and _geste == null:
				zone_suivante(1 if b.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
