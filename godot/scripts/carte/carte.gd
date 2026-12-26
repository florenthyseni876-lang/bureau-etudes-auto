class_name Carte
extends Node
## Cartes du jeu (js/40 : mini-carte, grande carte, setMarker, guidage ; js/45rm : itinéraire) :
##  · mini-carte ronde en haut à droite, centrée sur le joueur (200 m de large), avec le guidage vers le repère
##    (flèche, nom, distance par la route) ;
##  · grande carte (touche M) en Panneau : molette ou + / − pour zoomer, glisser ou flèches pour déplacer, « Centrer » ;
##  · repère d'objectif : cercle jaune sur les cartes, itinéraire jaune par les rues, faisceau jaune dans la ville.
##
## API : Carte.instance, definir_repere(cible, etiquette) — cible = id de zone (String), Vector3 / Vector2 (x, z) ou
## null pour l'effacer (MW.setMarker) ; repere_position() ; ouvrir_grande_carte() ; evenement « carte:repere ».
## Sauvegarde : section « carte » {repere, x, z, etiquette, coin_vu}.

const LARGEUR_MINI := 200.0     ## js/40 : miniSpan (m visibles sur la mini-carte)
const TAILLE_MINI := 170.0      ## pixels (1280 × 720 de base, mis à l'échelle comme l'interface)

static var instance: Carte

var jeu: Jeu
var cible: Variant = "garage1"  ## js/40 : nouvelle partie → repère sur le Garage du Coin
var etiquette := ""
var coin_vu := false            ## js/40 : flags.coinVu (le repère du Garage du Coin s'efface à la première visite)
var mini: PlanCarte
var cadre_mini: Panel
var anneau_mini: Panel
var guide: PanelContainer
var lbl_guide: Label
var fleche_guide: Control
var faisceau: MeshInstance3D
var grande: PlanCarte
var _itineraire := PackedVector2Array()
var _trajet := PackedVector2Array()      ## tel que calculé ; `_itineraire` en est le reste à faire
var _cle_itineraire := ""
var _minuterie := 0.0
var _fermee_a := -10


func _ready() -> void:
	instance = self
	_interface()
	_faisceau()
	Partie.evenement.connect(_sur_evenement)


func _exit_tree() -> void:
	if instance == self:
		instance = null


# ═══════════ API ═══════════

## Place (ou efface, avec null) le repère d'objectif : id de zone, Vector3 ou Vector2 (x, z).
func definir_repere(p_cible: Variant, p_etiquette: String = "") -> void:
	cible = p_cible
	etiquette = p_etiquette
	_cle_itineraire = ""
	Partie.emettre("carte:repere", {"cible": cible, "etiquette": etiquette})


## Position (x, z) du repère ou Vector2.INF ; pour un lieu, c'est le point devant sa porte (js/40 : markerPos).
func repere_position() -> Vector2:
	if cible is String and cible != "":
		var q := Monde.zone(cible)
		return q.porte if not q.is_empty() else Vector2.INF
	if cible is Vector3:
		return Vector2((cible as Vector3).x, (cible as Vector3).z)
	if cible is Vector2:
		return cible
	return Vector2.INF


func nom_repere() -> String:
	if etiquette != "":
		return etiquette
	if cible is String and cible != "":
		return String(Monde.zone(cible).get("court", ""))
	return "Repère"


## Le joueur est déjà dans le lieu du repère : plus de chemin à montrer.
func _sur_place(p: Vector2) -> bool:
	if not (cible is String) or cible == "":
		return false
	var z := Monde.zone(cible)
	return not z.is_empty() and absf(p.x - float(z.x)) < float(z.w) * 0.5 and absf(p.y - float(z.z)) < float(z.d) * 0.5


## Position et cap du joueur (au volant : la voiture ; à pied : le piéton).
func position_joueur() -> Vector2:
	var p: Vector3 = jeu.voiture_conduite.global_position if jeu.mode == "volant" and jeu.voiture_conduite else jeu.pieton.global_position
	return Vector2(p.x, p.z)


func cap_joueur() -> float:
	if jeu.mode == "volant" and jeu.voiture_conduite:
		return jeu.voiture_conduite.physique.ry
	var d := jeu.pieton.direction_regard()
	return atan2(d.x, d.z)


func itineraire() -> PackedVector2Array:
	return _itineraire


# ═══════════ Interface : mini-carte et guidage ═══════════

## Vue intérieure : en haut à droite, la mini-carte couvrirait le rétroviseur ; elle descend à gauche, devant la portière.
func placer_mini(en_bas_a_gauche: bool) -> void:
	for c: Control in [cadre_mini, anneau_mini]:
		c.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if en_bas_a_gauche else Control.PRESET_TOP_RIGHT)
		c.offset_left = 16.0 if en_bas_a_gauche else -16.0 - TAILLE_MINI
		c.offset_right = c.offset_left + TAILLE_MINI
		c.offset_top = -Hud.BAS_MINI - TAILLE_MINI if en_bas_a_gauche else 16.0
		c.offset_bottom = c.offset_top + TAILLE_MINI


func _interface() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 6
	couche.name = "CoucheCarte"
	add_child(couche)
	var racine := Control.new()
	racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(racine)
	# cadre rond : le plan est découpé par la forme du cadre (clip_children)
	cadre_mini = Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color.WHITE
	st.set_corner_radius_all(int(TAILLE_MINI * 0.5))
	cadre_mini.add_theme_stylebox_override("panel", st)
	cadre_mini.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	cadre_mini.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cadre_mini.offset_left = -16.0 - TAILLE_MINI
	cadre_mini.offset_right = -16.0
	cadre_mini.offset_top = 16.0
	cadre_mini.offset_bottom = 16.0 + TAILLE_MINI
	cadre_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(cadre_mini)
	mini = PlanCarte.new()
	mini.mini = true
	mini.taille_police = 9
	mini.set_anchors_preset(Control.PRESET_FULL_RECT)
	mini.echelle = TAILLE_MINI / LARGEUR_MINI
	cadre_mini.add_child(mini)
	# anneau autour de la mini-carte (dessiné au-dessus, hors découpe)
	var anneau := Panel.new()
	var sa := StyleBoxFlat.new()
	sa.bg_color = Color(0, 0, 0, 0)
	sa.border_color = Color(0.06, 0.12, 0.2, 0.95)
	sa.set_border_width_all(3)
	sa.set_corner_radius_all(int(TAILLE_MINI * 0.5))
	anneau.add_theme_stylebox_override("panel", sa)
	anneau.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	anneau.offset_left = cadre_mini.offset_left
	anneau.offset_right = cadre_mini.offset_right
	anneau.offset_top = cadre_mini.offset_top
	anneau.offset_bottom = cadre_mini.offset_bottom
	anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(anneau)
	anneau_mini = anneau
	# guidage sous la mini-carte : flèche, nom du repère, distance par la route (js/40 : mwGuide)
	guide = PanelContainer.new()
	guide.add_theme_stylebox_override("panel", Interface.style_panneau())
	guide.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	guide.offset_right = -16.0
	guide.offset_left = -16.0 - 260.0
	guide.offset_top = 16.0 + TAILLE_MINI + 8.0
	guide.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(guide)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 8)
	guide.add_child(hb)
	fleche_guide = Control.new()
	fleche_guide.custom_minimum_size = Vector2(22, 22)
	fleche_guide.draw.connect(_dessiner_fleche)
	hb.add_child(fleche_guide)
	lbl_guide = Label.new()
	lbl_guide.add_theme_font_size_override("font_size", 15)
	lbl_guide.add_theme_color_override("font_color", Color("ffe27a"))
	hb.add_child(lbl_guide)
	guide.visible = false


func _dessiner_fleche() -> void:
	var a := float(fleche_guide.get_meta("angle", 0.0))
	var c := fleche_guide.size * 0.5
	var f := Vector2(sin(a), -cos(a))
	var g := Vector2(-f.y, f.x)
	var t := 10.0
	fleche_guide.draw_colored_polygon(PackedVector2Array([c + f * t, c - f * t * 0.7 + g * t * 0.65, c - f * t * 0.35, c - f * t * 0.7 - g * t * 0.65]), Color("ffc820"))


func _faisceau() -> void:
	faisceau = MeshInstance3D.new()
	faisceau.name = "FaisceauRepere"
	var cm := CylinderMesh.new()
	cm.top_radius = 1.3
	cm.bottom_radius = 1.3
	cm.height = 40.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 16
	faisceau.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.78, 0.13, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	faisceau.material_override = m
	faisceau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	faisceau.visible = false
	jeu.add_child.call_deferred(faisceau)


# ═══════════ Mise à jour ═══════════

func _process(delta: float) -> void:
	var p := position_joueur()
	var cap := cap_joueur()
	var r := repere_position()
	# itinéraire recalculé quand on change de case de 15 m (js/45rm : cache) ou toutes les 4 s
	_minuterie -= delta
	var cle := "%d,%d>%d,%d" % [roundi(p.x / 15.0), roundi(p.y / 15.0), roundi(r.x if r.x != INF else 0.0), roundi(r.y if r.x != INF else 0.0)]
	if r.x == INF:
		_itineraire = PackedVector2Array()
	elif _sur_place(p):
		_itineraire = PackedVector2Array()
		_cle_itineraire = ""
	elif jeu.mode == "pieton" and p.distance_to(r) < (60.0 if cible is Vector3 else 30.0):   # une voiture ou une porte toute proche : à pied, droit dessus
		_itineraire = PackedVector2Array()
		_cle_itineraire = ""
	elif cle != _cle_itineraire or _minuterie <= 0.0:
		_cle_itineraire = cle
		_minuterie = 4.0
		_trajet = Itineraire.calculer(p, r)
		_itineraire = _trajet
	elif p != _itineraire[0]:                # entre deux calculs, ce qui est déjà parcouru ne compte plus : la flèche regarderait en arrière
		_itineraire = Itineraire.reste(_trajet, p)
	var voiture := Vector2(jeu.voiture.global_position.x, jeu.voiture.global_position.z)
	for plan: Variant in [mini, grande]:
		if plan == null or not is_instance_valid(plan):
			continue
		plan.joueur = p
		plan.cap_joueur = cap
		plan.voiture = voiture
		plan.repere = r
		plan.id_repere = cible if cible is String else ""
		plan.itineraire = _itineraire
	mini.centre = p
	# la mini-carte et le guidage se cachent sous un panneau ouvert
	var visible_hud := not Interface.bloque_le_jeu()
	cadre_mini.get_parent().visible = visible_hud
	# guidage : flèche relative au cap du joueur, vers le prochain point de l'itinéraire à plus de 8 m
	guide.visible = r.x != INF
	if guide.visible:
		var vers := r
		for q in _itineraire:
			if q.distance_to(p) > 8.0:
				vers = q
				break
		var dir := vers - p
		fleche_guide.set_meta("angle", -wrapf(atan2(dir.x, dir.y) - cap, -PI, PI))   # 0 : tout droit (flèche vers le haut)
		fleche_guide.queue_redraw()
		fleche_guide.visible = not _sur_place(p)
		var d := Itineraire.longueur(_itineraire) if _itineraire.size() > 1 else p.distance_to(r)
		lbl_guide.text = "%s · vous y êtes" % nom_repere() if _sur_place(p) else "%s · %s" % [nom_repere(), ("%d m" % (roundi(d / 5.0) * 5)) if d < 1000.0 else ("%s km" % String.num(d / 1000.0, 1).replace(".", ","))]
	# faisceau 3D au repère (caché tout près)
	if faisceau.is_inside_tree():
		faisceau.visible = r.x != INF and p.distance_to(r) > 12.0
		if faisceau.visible:
			faisceau.global_position = Vector3(r.x, 20.0, r.y)
	# touche M : grande carte
	# (pas dans l'image où la touche vient de la refermer)
	if InputMap.has_action("carte") and Input.is_action_just_pressed("carte") and not get_tree().paused and not Interface.bloque_le_jeu() \
			and Engine.get_process_frames() - _fermee_a > 2:
		ouvrir_grande_carte()


func _sur_evenement(nom: String, d: Dictionary) -> void:
	# js/40 : à la première visite du Garage du Coin, son repère s'efface
	if nom == "monde:entre_zone" and d.get("zone", "") == "garage1" and not coin_vu:
		coin_vu = true
		if cible is String and cible == "garage1":
			definir_repere(null)
			Interface.notifier("Vous voilà au Garage du Coin. Approchez-vous du comptoir d'accueil et appuyez sur %s." % Reglages.nom_touche("interagir"), "bien")


# ═══════════ Grande carte ═══════════

func ouvrir_grande_carte() -> Panneau:
	var p := Panneau.creer("Carte", _aide_carte())
	var aide := func() -> void: p._lbl_sous_titre.text = _aide_carte()
	Reglages.commande_changee.connect(aide)
	p.tree_exiting.connect(func() -> void: Reglages.commande_changee.disconnect(aide))
	p.touche_fermeture = "carte" if InputMap.has_action("carte") else ""
	p.arrete_horloge = true      # comme la version web : l'heure s'arrête pendant qu'on lit la carte (le moteur tourne)
	grande = PlanCarte.new()
	grande.interactif = true
	grande.taille_police = 13
	grande.custom_minimum_size = Vector2(900, 470)
	grande.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grande.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pos := position_joueur()
	grande.centre = pos
	grande.echelle = 900.0 / 520.0 * 0.5
	p.corps().add_child(grande)
	grande.clique.connect(func(q: Vector2) -> void: guider_vers(lieu_proche(q, 16.0 / grande.echelle)))
	p.bouton_pied("Concessions…", choisir_concession)
	p.bouton_pied("Zoom +", func() -> void: grande.zoomer(1.0 / 1.3))
	p.bouton_pied("Zoom −", func() -> void: grande.zoomer(1.3))
	p.bouton_pied("Centrer", func() -> void:
		grande.centre = position_joueur()
		grande.vue_changee.emit())
	p.bouton_pied("Ville entière", func() -> void:
		grande.centre = Vector2.ZERO
		grande.echelle = vue_ville(grande.size))
	p.bouton_pied("Monde entier", func() -> void:
		grande.centre = Regions.MONDE.get_center()
		grande.echelle = vue_monde(grande.size))
	p.bouton_pied("Fermer", p.fermer, true)
	p.ferme.connect(func() -> void: _fermee_a = Engine.get_process_frames())
	Interface.ouvrir(p)
	_process(0.0)
	grande.grab_focus.call_deferred()
	return p


static func _aide_carte() -> String:
	if Reglages.manette_active:
		return "Stick G : déplacer · RT / LT : zoom · A : itinéraire vers le lieu visé · croix : boutons · B : fermer"
	return "Molette ou + / − : zoom · glisser ou flèches : déplacer · clic sur un lieu : itinéraire · %s ou Échap : fermer" % touche_carte()


## Lieu dont la porte ou le milieu est à moins de `rayon` mètres de ce point, ou "".
static func lieu_proche(q: Vector2, rayon: float) -> String:
	var mieux := ""
	var d0 := rayon
	for z: Dictionary in Monde.zones():
		var d := minf(q.distance_to(z.porte), q.distance_to(Vector2(float(z.x), float(z.z))))
		if d < d0 and str(z.get("court", "")) != "":
			d0 = d
			mieux = str(z.id)
	return mieux


## Pose le repère sur ce lieu, comme un clic sur la carte.
func guider_vers(id: String) -> void:
	if id == "":
		return
	definir_repere(id)
	Interface.notifier("Repère posé : %s. Suivez l’itinéraire jaune." % Monde.zone(id).nom, "info")


## Liste des concessions (js/45k §6) : le choix pose le repère.
func choisir_concession() -> Panneau:
	var p := Panneau.creer("Concessions", "De la plus proche à la plus lointaine · vous avez %s. L’itinéraire jaune vous y mène." % Partie.euros(Partie.argent), 640.0)
	var ici := position_joueur()
	var l := Vitrines.liste()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ici.distance_to(Monde.zone(a.id).porte) < ici.distance_to(Monde.zone(b.id).porte))
	for c: Dictionary in l:
		var d := ici.distance_to(Monde.zone(c.id).porte)
		var loin: String = ("%d m" % (roundi(d / 10.0) * 10)) if d < 1000.0 else ("%s km" % String.num(d / 1000.0, 1).replace(".", ","))
		p.carte(p.corps(), c.nom, "à %s en ligne droite · %s" % [loin, Vitrines.prix_mini(c.id, jeu.get_meta("carriere") as Carriere)], [], [["Y aller", func() -> void:
			p.fermer()
			guider_vers(c.id)]])
	p.bouton_pied("Fermer", p.fermer)
	Interface.ouvrir(p)
	p.focus_contenu.call_deferred()
	return p


## Échelle (px/m) qui montre toute la ville (zones comprises) dans un cadre de cette taille.
static func vue_ville(taille: Vector2) -> float:
	return minf(taille.x / 620.0, taille.y / 420.0)


## Échelle (px/m) qui montre toutes les régions.
static func vue_monde(taille: Vector2) -> float:
	return minf(taille.x / (Regions.MONDE.size.x + 100.0), taille.y / (Regions.MONDE.size.y + 100.0))


## Nom de la touche de la carte (action « carte » du noyau si elle existe, sinon la lettre M ajoutée par le module).
static func touche_carte() -> String:
	return Reglages.nom_touche("carte") if Reglages.ACTIONS.has("carte") else "M"


# ═══════════ Sauvegarde ═══════════

func ecrire() -> Dictionary:
	var d := {"etiquette": etiquette, "coin_vu": coin_vu, "repere": ""}
	if cible is String:
		d.repere = cible
	elif cible is Vector3 or cible is Vector2:
		var r := repere_position()
		d.repere = "point"
		d.x = r.x
		d.z = r.y
	return d


func lire(d: Dictionary) -> void:
	if d.is_empty():
		cible = "garage1"
		etiquette = ""
		coin_vu = false
		return
	coin_vu = bool(d.get("coin_vu", false))
	etiquette = String(d.get("etiquette", ""))
	var r := String(d.get("repere", ""))
	if r == "point":
		cible = Vector2(float(d.get("x", 0.0)), float(d.get("z", 0.0)))
	elif r == "":
		cible = null
	else:
		cible = r
	_cle_itineraire = ""
