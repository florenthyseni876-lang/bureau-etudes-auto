class_name Garage
extends Node3D
## Un garage de la ville (js/40 : zones garage1..7, tune1..2 ; js/45c : bâtiment et intérieur ; js/45g : équipements) :
## murs, toit, une porte sectionnelle devant chaque pont, porte piétonne près de l'accueil, enseigne, éclairage, ponts
## élévateurs (PontElevateur), établi, étagère, comptoir et équipements (GarageAmenagement), dans le style du garage.
##
## Repère local : origine au milieu de la façade (Monde.zone(id).entree), +z de la porte vers le fond, x le long de la
## façade. Les portes au sud sont tournées de π ; le repère web (Monde.loc) y est en miroir : u = su × x.
##
## Écart volontaire à la version web (plus jouable) : la version web n'a qu'une porte de 4,6 m au milieu et pose les
## voitures des clients directement sur les ponts ; ici chaque pont a sa porte, on y entre en voiture.
##
## ═══ API pour les autres domaines (atelier, carrière, employés…) ═══
##   Garage.de_zone(id) -> Garage, zone_id, pont (le premier), ponts, cour (Rect2 x/z), place_client_garee et
##   cap_client_gare, depart_client et cap_depart_client, chemin_arrivee(), chemin_depart(depuis), attente_client,
##   chemin_vers_pont(i), approche_pont(i), comptoir (point d'interaction de l'accueil), place_client, etagere,
##   etabli, rangement_bac, contient(p), regler_jour(jour, qualite, camera).

## Pont principal du Garage du Coin et cap d'une voiture posée sur un pont du Garage du Coin (elle entre vers +z).
const CENTRE_PONT := Vector3(-77.2, 0.0, 20.4)
const CAP_PONT := 0.0
const EPAISSEUR := 0.3
const PORTE_H := 3.8               ## hauteur des portes sectionnelles
const LARGEUR_PORTE := 3.6
const DISTANCE_INTERIEUR := 75.0   ## l'intérieur n'est dessiné qu'à moins de 75 m
const DISTANCE_BRAS := 32.0
const DISTANCE_INTERIEUR_BASSE := 27.0   ## même chose en réglage bas, vu du dehors
var _portee := DISTANCE_INTERIEUR
var _pleins: Array = []            ## murs et toit, qui cachent ce qui est derrière (Cachant)

## Garages présents dans la scène, par identifiant de zone.
static var par_zone := {}

var zone_id := "garage1"
var zone: Dictionary
var style: Dictionary
var largeur := 26.0                ## le long de la façade
var profondeur := 20.0             ## de la porte au fond
var hauteur := 5.4
var hx := 13.0
var su := 1.0                      ## repère web : u = su × x local

var lumieres: Array[Light3D] = []
var emprises: Array[Rect2] = []         ## meubles posés au sol, en (u, v)
var _lampe_ombre: Light3D
var jour_portes: Array[SpotLight3D] = []
var pont: PontElevateur
var ponts: Array[PontElevateur] = []
var comptoir: Node3D               ## point d'interaction du comptoir (dessus du comptoir)
var milieu_comptoir: Vector3       ## milieu du comptoir, au sol
var place_client: Vector3          ## où le client se tient devant le comptoir
var etagere: Node3D                ## étagère des pièces (point d'interaction)
var etabli: Node3D                 ## établi (point d'interaction)
var rangement_bac: Node3D          ## emplacement du bac de vidange quand on ne s'en sert pas
var horloge_h: Node3D
var horloge_m: Node3D
var interieur := Rect2()           ## zone intérieure (x, z monde) : ambiance étouffée, lumières
var cour := Rect2()
var place_client_garee := Vector3.ZERO
var cap_client_gare := 0.0
var depart_client := Vector3.ZERO
var cap_depart_client := 0.0
var attente_client := Vector3.ZERO
## Places de la cour pour les voitures des clients (même cap que cap_client_gare), la première = place_client_garee.
var places_clients: Array[Vector3] = []
var servantes: Array[Node3D] = []  ## chariots à tiroirs le long du mur (points à viser)
var entree_client: Array[Vector3] = []    ## à pied, de la rue au comptoir : par la porte piétonne
var passage_attente: Array[Vector3] = []  ## du comptoir au coin où l'on patiente : on contourne le comptoir
var place_face := []               ## [position, cap, chemin d'arrivée] : dans la cour, face à la première porte (toute première voiture)
var ordinateur: Node3D             ## poste de commande des pièces (bureau près de l'accueil)
var portes_u: Array[float] = []    ## milieu de chaque porte de pont (u web)
var porte_pietonne_u := 0.0
var mat_mur: ShaderMaterial
var mat_sol: ShaderMaterial
var mat_fenetre: StandardMaterial3D
var _dedans: Node3D                ## tout ce qui n'est visible que de près
var _ombres_interieur: Array[GeometryInstance3D] = []   ## maillages de l'intérieur : ombres seulement de près
var _ombres_actives := true
var _rue := {}                     ## route devant la porte (voir _calculer_rue)


## Construction par tranches (régions, à l'approche) : à régler avant l'ajout à la scène ; `fini` est émis à la fin.
signal fini   ## aussi émis en cas d'abandon : celui qui attend doit sortir lui aussi
var progressif := false
var construit := false


## Entre deux étapes : rend la main si la construction est progressive ; faux si la partie se ferme (abandonner).
func _souffler() -> bool:
	return not progressif or await Regions.instance.tranche()


## Fin de partie : le registre des garages ne garde pas un garage libéré.
func _exit_tree() -> void:
	if par_zone.get(zone_id) == self:
		par_zone.erase(zone_id)


func _ready() -> void:
	await _construire()
	fini.emit()


func _construire() -> void:
	zone = Monde.zone(zone_id)
	if zone.is_empty():
		push_error("Garage : zone inconnue « %s »" % zone_id)
		return
	style = GarageStyles.de(zone_id)
	par_zone[zone_id] = self
	visible = not progressif       # montré une fois regroupé : d'ici là, des centaines d'objets à dessiner un par un
	largeur = float(zone.w)
	profondeur = float(zone.d)
	hauteur = float(zone.H)
	hx = largeur * 0.5
	var n: Vector2 = zone.n
	var e: Vector2 = zone.entree
	position = Vector3(e.x, 0.0, e.y)
	rotation.y = atan2(n.x, n.y)
	su = 1.0 if n.y > 0.0 else -1.0
	interieur = Monde.emprise(zone).grow(-EPAISSEUR)
	for p: Dictionary in zone.ponts:
		portes_u.append(float(p.u))
	porte_pietonne_u = hx - 1.4
	_materiaux()
	_dedans = Node3D.new()
	_dedans.name = "Interieur"
	add_child(_dedans)
	_batiment()
	if not await _souffler():
		return
	_facade()
	var cachant := Cachant.new(_pleins)
	cachant.name = "Cachant"
	add_child(cachant)
	_eclairage()
	if not await _souffler():
		return
	var amenagement := GarageAmenagement.new(self)
	await amenagement.amenager()
	if not await _souffler():
		return
	_api_positions()
	# tout ce qui est dedans n'est dessiné que de près ; puis un maillage par matériau (ponts et horloge à part)
	for mi: Node in _dedans.find_children("*", "GeometryInstance3D", true, false):
		var gi := mi as GeometryInstance3D
		if gi.visibility_range_end == 0.0 or gi.visibility_range_end >= 40.0 and gi.visibility_range_end < DISTANCE_INTERIEUR and gi is MeshInstance3D:
			gi.visibility_range_end = DISTANCE_INTERIEUR      # une seule portée : un seul maillage
	for p in ponts:
		for gi: Node in p.find_children("*", "GeometryInstance3D", true, false):
			# bras et chariots des ponts : 8 cm d'épaisseur, plus rien à voir au-delà
			(gi as GeometryInstance3D).visibility_range_end = DISTANCE_BRAS if String(p.get_path_to(gi)).begins_with("Chariot") else DISTANCE_INTERIEUR
	var garder: Array = [horloge_h, horloge_m]
	garder.append_array(ponts)
	if progressif:
		await Outils3D.fusionner_par_tranches(self, garder)
		if Regions.ferme():
			return
	else:
		Outils3D.fusionner(self, garder)
	Partie.emettre("monde:garage_construit", {"zone": zone_id})
	if not await _souffler():
		return
	for gi: Node in find_children("*", "GeometryInstance3D", true, false):
		if (gi as GeometryInstance3D).visibility_range_end == DISTANCE_INTERIEUR:
			(gi as GeometryInstance3D).visibility_range_end_margin = 6.0
			(gi as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			# un petit objet (outil, boîte) garde l'ombre de contact du SSAO, pas une ombre portée
			if (gi as GeometryInstance3D).get_aabb().size.length() > 0.7:
				_ombres_interieur.append(gi)
			else:
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_regler_ombres_interieur(false)
	visible = true
	construit = true


# ═══════════ Repère ═══════════

## Position locale d'un point du repère web (u, v), à la hauteur y.
func L(u: float, v: float, y: float = 0.0) -> Vector3:
	return Vector3(su * u, y, v)


## Position monde d'un point du repère web (u, v).
func W(u: float, v: float, y: float = 0.0) -> Vector3:
	return to_global(L(u, v, y))


## Rotation locale (y) d'un objet dont la face avant (+z) regarde : "porte" (vers −v), "fond" (+v), "u+" ou "u-".
func rot(face: String) -> float:
	match face:
		"porte":
			return PI
		"fond":
			return 0.0
		"u+":
			return su * PI * 0.5
	return -su * PI * 0.5


## Nœud posé en (u, v), tourné vers `face`, enfant de l'intérieur : on y construit un meuble dans son propre repère.
func poser(u: float, v: float, face: String, y: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = L(u, v, y)
	n.rotation.y = rot(face)
	_dedans.add_child(n)
	return n


## Boîte de collision (taille dans le repère u, v) posée dans le garage.
func collision(u: float, v: float, tu: float, tv: float, h: float = 1.2) -> void:
	emprises.append(Rect2(u - tu * 0.5, v - tv * 0.5, tu, tv))
	var murs := get_node_or_null("Collisions")
	if murs == null:
		murs = Node3D.new()
		murs.name = "Collisions"
		add_child(murs)
	Outils3D.mur(murs, Vector3(tu, h, tv), L(u, v, h * 0.5))


func dedans() -> Node3D:
	return _dedans


# ═══════════ Matériaux ═══════════

func _materiaux() -> void:
	mat_mur = ShaderMaterial.new()
	mat_mur.shader = preload("res://scripts/monde/mur_atelier.gdshader")
	mat_mur.set_shader_parameter("couleur_lambris", GarageStyles.c(style, "lambris").srgb_to_linear())
	mat_mur.set_shader_parameter("couleur_haut", GarageStyles.c(style, "haut").srgb_to_linear())
	mat_mur.set_shader_parameter("couleur_lisere", GarageStyles.c(style, "lisere").srgb_to_linear())
	mat_mur.set_shader_parameter("carrelage", bool(style.get("carrelage", false)))
	mat_mur.set_shader_parameter("salete", 1.0 if style.get("desordre", false) else 0.35)
	mat_sol = ShaderMaterial.new()
	mat_sol.shader = preload("res://scripts/monde/sol_atelier.gdshader")
	var liste: Array[Vector4] = []
	for p: Dictionary in zone.ponts:
		liste.append(Vector4(su * float(p.u), float(zone.d) * 0.42, 0, 0))
	while liste.size() < 4:
		liste.append(Vector4(0, -100, 0, 0))
	mat_sol.set_shader_parameter("ponts", liste)
	mat_sol.set_shader_parameter("nb_ponts", zone.ponts.size())
	mat_sol.set_shader_parameter("etabli", Vector2(su * (-hx + 3.6), profondeur - 1.2))
	var ts := GarageStyles.c(style, "teinte_sol").srgb_to_linear()
	mat_sol.set_shader_parameter("teinte", Vector3(ts.r, ts.g, ts.b))   # linéaire
	mat_sol.set_shader_parameter("matiere", {"beton": 0, "epoxy": 1, "carrelage": 2}.get(style.sol, 0))
	mat_sol.set_shader_parameter("salete", 1.0 if style.get("desordre", false) else 0.3)
	mat_fenetre = StandardMaterial3D.new()
	mat_fenetre.albedo_color = Color(0.75, 0.85, 0.92)
	mat_fenetre.emission_enabled = true
	mat_fenetre.emission = Color(0.8, 0.9, 1.0)
	mat_fenetre.emission_energy_multiplier = 0.8
	mat_fenetre.roughness = 0.1


## Matériau des murs extérieurs selon la matière du style (enduit, brique, pierre), texture procédurale en triplanaire.
var _mat_ext: ShaderMaterial
var _nuit := -1.0
var _usure := Reglages.qualite > 0


func _materiau_exterieur() -> ShaderMaterial:
	if _mat_ext:
		return _mat_ext
	var m := ShaderMaterial.new()
	_mat_ext = m
	m.shader = load("res://scripts/monde/mur_exterieur.gdshader") as Shader
	m.set_shader_parameter("teinte", GarageStyles.c(style, "teinte"))
	m.set_shader_parameter("matiere", GarageAmenagement.texture_matiere(int(style.mur)))
	m.set_shader_parameter("echelle", 1.0 if int(style.mur) == Batiments.BRIQUE else 0.5)
	m.set_shader_parameter("haut", hauteur)
	m.set_shader_parameter("devant", Vector2(-global_basis.z.x, -global_basis.z.z))
	m.set_shader_parameter("usure", Reglages.qualite > 0)
	var appliques: Array[Vector4] = []
	for u in portes_u:
		var p := to_global(Vector3(su * u, PORTE_H + 0.38, -0.2))
		appliques.append(Vector4(p.x, p.y, p.z, 0.0))
	var pp := to_global(Vector3(su * porte_pietonne_u, 2.6, -0.45))      # sous la marquise de l'accueil
	appliques.append(Vector4(pp.x, pp.y, pp.z, 0.0))
	m.set_shader_parameter("nb_lampes", mini(appliques.size(), 8))
	appliques.resize(8)
	m.set_shader_parameter("lampes", appliques)
	return m


# ═══════════ Bâtiment : murs, toit, plafond, sol, poutres ═══════════

func _batiment() -> void:
	var e := EPAISSEUR
	var h := hauteur
	var p := profondeur
	var mat_ext := _materiau_exterieur()
	var murs := Node3D.new()
	murs.name = "Collisions"
	add_child(murs)
	# sol intérieur (un cheveu au-dessus de la dalle de la ville)
	Outils3D.boite(self, Vector3(largeur - 2 * e, 0.02, p - 2 * e), Vector3(0, 0.01, p * 0.5), mat_sol, "SolGarage").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# fond et côtés : mur intérieur (shader), peau extérieure, collision
	var pieces := [
		[Vector3(largeur, h, e), Vector3(0, h * 0.5, p - e * 0.5), Vector3(0, 0, 1)],
		[Vector3(e, h, p), Vector3(-hx + e * 0.5, h * 0.5, p * 0.5), Vector3(-1, 0, 0)],
		[Vector3(e, h, p), Vector3(hx - e * 0.5, h * 0.5, p * 0.5), Vector3(1, 0, 0)],
	]
	for piece: Array in pieces:
		var taille: Vector3 = piece[0]
		var pos: Vector3 = piece[1]
		var nrm: Vector3 = piece[2]
		Outils3D.boite(self, taille, pos, mat_mur)
		var peau := taille * (Vector3.ONE - nrm.abs()) + nrm.abs() * 0.04 + (Vector3.ONE - nrm.abs()) * Vector3(0.08, 0, 0.08)
		Outils3D.boite(self, peau, pos + nrm * (e * 0.5 + 0.02), mat_ext)
		Outils3D.mur(murs, taille, pos)
	_pleins.append(AABB(Vector3(-hx, h, 0), Vector3(largeur, 0.25, p)))
	for piece: Array in pieces:
		_pleins.append(AABB(piece[1] - piece[0] * 0.5, piece[0]))
	# soubassement de béton autour du bâtiment et corniche
	var socle := Outils3D.materiau(Color(0.52, 0.53, 0.54), 0.9)
	var corniche := Outils3D.materiau(Color(0.85, 0.84, 0.8), 0.8)
	Outils3D.boite(self, Vector3(largeur + 0.2, 0.55, 0.06), Vector3(0, 0.275, p + 0.05), socle)
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(self, Vector3(0.06, 0.55, p + 0.2), Vector3(s * (hx + 0.05), 0.275, p * 0.5), socle)
	# toit plat à acrotère (js/45b : roofFlat) et plafond
	var mat_acrotere := Outils3D.materiau(GarageStyles.c(style, "acrotere"), 0.8)
	Outils3D.boite(self, Vector3(largeur + 0.5, 0.25, p + 0.5), Vector3(0, h + 0.12, p * 0.5), Outils3D.materiau(Color(0.26, 0.27, 0.29), 0.95), "Toit")
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(self, Vector3(largeur + 0.7, 0.55, 0.25), Vector3(0, h + 0.4, p * 0.5 + s * (p * 0.5 + 0.12)), mat_acrotere)
		Outils3D.boite(self, Vector3(0.25, 0.55, p + 0.7), Vector3(s * (hx + 0.22), h + 0.4, p * 0.5), mat_acrotere)
	Outils3D.boite(self, Vector3(largeur + 0.85, 0.07, 0.4), Vector3(0, h + 0.7, -0.1), corniche)
	# équipements sur le toit (climatiseurs, cheminée d'aération)
	var mat_cvc := Outils3D.materiau(Color(0.72, 0.74, 0.76), 0.6, 0.4)
	Outils3D.boite(self, Vector3(1.1, 0.7, 0.9), Vector3(-hx * 0.4, h + 0.6, p * 0.65), mat_cvc)
	Outils3D.boite(self, Vector3(0.9, 1.6, 0.9), Vector3(hx * 0.5, h + 1.05, p * 0.35), mat_cvc)
	Outils3D.boite(_dedans, Vector3(largeur - 2 * e, 0.05, p - 2 * e), Vector3(0, h - 0.03, p * 0.5), Outils3D.materiau(GarageStyles.c(style, "plafond"), 0.9), "Plafond")
	# poutres tous les 5 m
	var mat_poutre := Outils3D.materiau(Color(0.24, 0.24, 0.27) if style.get("luxe", false) else Color(0.4, 0.42, 0.45), 0.6, 0.5)
	var v := 5.0
	while v < p - 1.0:
		Outils3D.boite(_dedans, Vector3(largeur - 2 * e, 0.36, 0.26), Vector3(0, h - 0.24, v), mat_poutre)
		v += 5.0
	# fenêtres hautes des côtés et du fond (verre clair dehors, jour dedans)
	var verre_ext := Outils3D.materiau(Color(0.18, 0.24, 0.3), 0.08, 0.6)
	var cadre := Outils3D.materiau(Color(0.32, 0.34, 0.36), 0.4, 0.6)
	var y_fen := minf(h - 1.2, 3.4)
	for s: float in [-1.0, 1.0]:
		var z := 3.0
		while z < p - 2.5:
			var c := Vector3(s * hx, y_fen, z)
			Outils3D.boite(self, Vector3(0.06, 0.9, 1.6), c + Vector3(s * 0.04, 0, 0), verre_ext)
			Outils3D.boite(self, Vector3(0.08, 1.0, 1.7), c + Vector3(s * 0.03, 0, 0), cadre)
			Outils3D.boite(_dedans, Vector3(0.02, 0.9, 1.6), c - Vector3(s * (e + 0.01), 0, 0), mat_fenetre)
			z += 3.6
	var x := -hx + 3.0
	while x < hx - 2.0:
		var c := Vector3(x, y_fen, p)
		Outils3D.boite(self, Vector3(1.6, 0.9, 0.06), c + Vector3(0, 0, 0.04), verre_ext)
		Outils3D.boite(self, Vector3(1.7, 1.0, 0.08), c + Vector3(0, 0, 0.03), cadre)
		Outils3D.boite(_dedans, Vector3(1.6, 0.9, 0.02), c - Vector3(0, 0, e + 0.01), mat_fenetre)
		x += 3.6


# ═══════════ Façade : portes des ponts, porte piétonne, vitrage, enseigne ═══════════

func _facade() -> void:
	var e := EPAISSEUR
	var h := hauteur
	var mat_ext := _materiau_exterieur()
	var murs := get_node("Collisions")
	var vitree := bool(style.get("vitree", false))
	# ouvertures (u web) triées le long de la façade, en x local
	var ouvertures: Array = []   # [x0, x1, hauteur]
	for u in portes_u:
		ouvertures.append([su * u - LARGEUR_PORTE * 0.5, su * u + LARGEUR_PORTE * 0.5, PORTE_H])
	ouvertures.append([su * porte_pietonne_u - 0.55, su * porte_pietonne_u + 0.55, 2.25])
	ouvertures.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var x := -hx
	var segments: Array = []
	for o: Array in ouvertures:
		segments.append([x, float(o[0]), 0.0, h])
		segments.append([float(o[0]), float(o[1]), float(o[2]), h])
		x = o[1]
	segments.append([x, hx, 0.0, h])
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(0.7, 0.82, 0.9, 0.25)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.04
	verre.metallic = 0.3
	verre.cull_mode = BaseMaterial3D.CULL_DISABLED
	var meneau := Outils3D.materiau(Color(0.85, 0.87, 0.9), 0.35, 0.7)
	for s: Array in segments:
		var x0: float = s[0]
		var x1: float = s[1]
		var y0: float = s[2]
		var y1: float = s[3]
		if x1 - x0 < 0.01:
			continue
		var c := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, e * 0.5)
		var t := Vector3(x1 - x0, y1 - y0, e)
		if vitree and y0 == 0.0 and x1 - x0 > 1.5:
			# façade vitrée (js/45c : glassFront) : allège, verre transparent, bandeau haut, meneaux tous les 3 m
			Outils3D.boite(self, Vector3(t.x, 0.5, e), Vector3(c.x, 0.25, c.z), Outils3D.materiau(Color(0.9, 0.92, 0.94), 0.6))
			Outils3D.boite(self, Vector3(t.x, h - 0.6 - 0.5, 0.04), Vector3(c.x, (0.5 + h - 0.6) * 0.5, c.z), verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Outils3D.boite(self, Vector3(t.x, 0.6, e + 0.04), Vector3(c.x, h - 0.3, c.z), mat_ext)
			var nb := maxi(1, roundi(t.x / 3.0))
			for i in nb + 1:
				Outils3D.boite(self, Vector3(0.12, h - 1.1, 0.34), Vector3(x0 + t.x * i / nb, (0.5 + h - 0.6) * 0.5, c.z), meneau)
			Outils3D.boite(self, Vector3(t.x, 0.12, 0.3), Vector3(c.x, 3.55, c.z), meneau)
		else:
			Outils3D.boite(self, t, c, mat_mur)
			_pleins.append(AABB(c - t * 0.5, t))
			Outils3D.boite(self, Vector3(t.x + (0.08 if y0 == 0.0 else 0.0), t.y, 0.04), c - Vector3(0, 0, e * 0.5 + 0.02), mat_ext)
		Outils3D.mur(murs, t, c)
	# encadrements des portes de pont : montants, linteau, seuil, bande jaune et noire, porte relevée sous le plafond
	var mat_cadre := Outils3D.materiau(Color(0.23, 0.25, 0.27), 0.5, 0.4)
	var mat_jaune := Outils3D.materiau(Color(0.95, 0.72, 0.1), 0.6)
	var mat_porte := Outils3D.materiau(Color(0.86, 0.87, 0.88), 0.45, 0.4)
	var mat_rail := Outils3D.materiau(Color(0.35, 0.37, 0.4), 0.4, 0.7)
	var mat_lampe := Outils3D.materiau(Color(1.0, 0.95, 0.85), 0.3, 0.0, 2.5)
	for u in portes_u:
		var cx := su * u
		for s: float in [-1.0, 1.0]:
			Outils3D.boite(self, Vector3(0.3, PORTE_H + 0.15, 0.6), Vector3(cx + s * (LARGEUR_PORTE * 0.5 + 0.11), (PORTE_H + 0.15) * 0.5, e * 0.5), mat_cadre)
			Outils3D.boite(self, Vector3(0.12, 1.0, 0.62), Vector3(cx + s * (LARGEUR_PORTE * 0.5 + 0.02), 0.5, e * 0.5), mat_jaune)   # chasse-roue
		Outils3D.boite(self, Vector3(LARGEUR_PORTE + 0.6, 0.22, 0.6), Vector3(cx, PORTE_H + 0.1, e * 0.5), mat_cadre)
		Outils3D.boite(self, Vector3(LARGEUR_PORTE, 0.1, 0.62), Vector3(cx, PORTE_H - 0.05, e * 0.5), mat_jaune)
		Outils3D.boite(self, Vector3(LARGEUR_PORTE + 0.2, 0.03, 0.7), Vector3(cx, 0.015, e * 0.5), Outils3D.materiau(Color(0.5, 0.5, 0.5), 0.6, 0.7))
		# applique extérieure sur le linteau, sous l'enseigne qu'elle ne doit pas cacher
		Outils3D.boite(self, Vector3(0.5, 0.1, 0.35), Vector3(cx, PORTE_H + 0.17, -0.2), mat_cadre)
		Outils3D.boite(self, Vector3(0.42, 0.03, 0.27), Vector3(cx, PORTE_H + 0.11, -0.22), mat_lampe)
		_tache_au_sol(Vector3(cx, 0.15, -3.2))
		# porte sectionnelle relevée (panneaux nervurés sous le plafond) et ses rails
		for k in 8:
			var pz := 0.55 + k * 0.5
			Outils3D.boite(_dedans, Vector3(LARGEUR_PORTE - 0.15, 0.05, 0.48), Vector3(cx, PORTE_H + 0.12, pz), mat_porte)
			Outils3D.boite(_dedans, Vector3(LARGEUR_PORTE - 0.15, 0.03, 0.04), Vector3(cx, PORTE_H + 0.08, pz + 0.24), mat_rail)
		for s: float in [-1.0, 1.0]:
			Outils3D.boite(_dedans, Vector3(0.06, PORTE_H, 0.08), Vector3(cx + s * (LARGEUR_PORTE * 0.5 - 0.1), PORTE_H * 0.5, e + 0.06), mat_rail)
			Outils3D.boite(_dedans, Vector3(0.06, 0.08, 4.3), Vector3(cx + s * (LARGEUR_PORTE * 0.5 - 0.1), PORTE_H + 0.18, 2.4), mat_rail)
		Outils3D.boite(_dedans, Vector3(0.3, 0.25, 0.4), Vector3(cx, PORTE_H + 0.45, 4.6), Outils3D.materiau(Color(0.2, 0.21, 0.22), 0.6))
	# porte piétonne vitrée (accueil)
	var cp := su * porte_pietonne_u
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(self, Vector3(0.08, 2.3, e + 0.06), Vector3(cp + s * 0.6, 1.15, e * 0.5), meneau)
	Outils3D.boite(self, Vector3(1.28, 0.1, e + 0.06), Vector3(cp, 2.3, e * 0.5), meneau)
	Outils3D.boite(self, Vector3(1.6, 0.08, 1.0), Vector3(cp, 2.65, -0.45), mat_cadre)   # marquise
	Outils3D.boite(self, Vector3(1.12, 0.03, e + 0.12), Vector3(cp, 0.012, e * 0.5), mat_cadre)   # seuil : l'herbe se voyait sous la porte
	var porte := Outils3D.boite(self, Vector3(0.9, 2.15, 0.04), Vector3(cp - 0.35, 1.08, 0.05), verre)
	porte.rotation.y = su * -1.1   # entrouverte vers l'intérieur
	porte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# enseigne au-dessus des portes (js/45c : zoneSign, signDraw)
	var en: Dictionary = style.enseigne
	var eh := minf(float(en.h), hauteur - PORTE_H - 0.5)
	var enseigne := Enseigne.creer(self, en.t1, en.t2, Monde.couleur(en.fond), Monde.couleur(en.encre), float(en.w), eh)
	enseigne.position = Vector3(0, PORTE_H + 0.3 + eh * 0.5, -0.12)
	enseigne.rotation.y = PI


# ═══════════ Éclairage : néons, projecteurs sur les ponts, jour par les portes ═══════════

func _eclairage() -> void:
	var h := hauteur
	var mat_neon := Outils3D.materiau(Color(0.96, 0.97, 1.0), 0.3, 0.0, 4.0)
	var mat_boitier := Outils3D.materiau(Color(0.75, 0.76, 0.78), 0.5, 0.3)
	var luxe := bool(style.get("luxe", false))
	var nu := 3 if largeur > 30.0 else 2
	var nv := maxi(2, roundi(profondeur / 7.0))
	for i in nu:
		for j in nv:
			var u := (i - (nu - 1) * 0.5) * largeur / nu * (0.85 if nu > 2 else 0.9)
			var v := profondeur * (j + 0.7) / (nv + 0.1)
			if luxe:
				for du: float in [-0.8, 0.8]:
					Outils3D.cylindre(_dedans, 0.17, 0.05, L(u + du, v, h - 0.09), Outils3D.materiau(Color(1.0, 0.95, 0.85), 0.3, 0.0, 4.0), 12)
			else:
				Outils3D.boite(_dedans, Vector3(2.8, 0.06, 0.26), L(u, v, h - 0.55), mat_boitier)
				Outils3D.boite(_dedans, Vector3(2.6, 0.05, 0.14), L(u, v, h - 0.6), mat_neon)
				for s: float in [-1.1, 1.1]:
					Outils3D.boite(_dedans, Vector3(0.02, 0.5, 0.02), L(u + s, v, h - 0.3), mat_boitier)
	# une lumière d'ambiance par travée (sans ombre) et un projecteur au-dessus de chaque pont (ombres en qualité haute)
	for i in nu:
		var u := (i - (nu - 1) * 0.5) * largeur / nu
		for v: float in [profondeur * 0.22, profondeur * 0.78]:
			var om := OmniLight3D.new()
			om.omni_range = maxf(9.0, largeur / nu * 1.1)
			om.omni_attenuation = 1.1
			om.light_energy = 3.6
			om.light_color = Color(0.96, 0.98, 1.0) if not luxe else Color(1.0, 0.94, 0.85)
			om.shadow_enabled = false
			om.set_meta("ombre", false)
			om.position = L(u, v, h - 0.8)
			add_child(om)
			lumieres.append(om)
	for p: Dictionary in zone.ponts:
		var sp := SpotLight3D.new()
		sp.spot_range = h + 3.0
		sp.spot_angle = 62.0
		sp.spot_attenuation = 0.6
		sp.light_energy = 2.2
		sp.light_color = Color(0.96, 0.98, 1.0)
		sp.rotation_degrees = Vector3(-90, 0, 0)
		sp.position = L(float(p.u), profondeur * 0.42, h - 0.4)
		sp.set_meta("ombre", true)
		add_child(sp)
		lumieres.append(sp)
	for l in lumieres:
		l.distance_fade_enabled = true
		l.distance_fade_begin = 45.0
		l.distance_fade_length = 15.0
	# jour qui entre par les portes (une tache claire au sol devant chaque porte)
	for u in portes_u:
		var jp := SpotLight3D.new()
		jp.name = "JourPorte"
		add_child(jp)
		jp.look_at_from_position(to_global(L(u, -5.0, 6.0)), to_global(L(u, 5.0, 0.0)), Vector3.UP)
		jp.spot_range = 16.0
		jp.spot_angle = 24.0
		jp.light_color = Color(1.0, 0.96, 0.88)
		jp.light_energy = 2.5
		jp.shadow_enabled = false
		jp.distance_fade_enabled = true
		jp.distance_fade_begin = 50.0
		jp.distance_fade_length = 15.0
		jour_portes.append(jp)


## Tache de lumière d'une applique devant sa porte, la nuit seulement (halo.gdshader : pas de vraie lumière).
func _tache_au_sol(p: Vector3) -> void:
	var disque := PlaneMesh.new()
	disque.size = Vector2(9.0, 8.0)
	var mi := MeshInstance3D.new()
	mi.mesh = disque
	mi.position = p
	mi.material_override = DecorRegion.mat_seuil()
	DecorRegion.halo_de_nuit(mi)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 110.0
	add_child(mi)


## Lumière du jour par les portes (0 la nuit, 1 en plein jour) ; ombres selon la qualité, et seulement si la caméra est
## dans le garage ou devant ; au loin, toutes les lumières du garage s'éteignent (elles ne se voient plus).
func regler_jour(jour: float, qualite: int, camera: Vector3) -> void:
	if zone.is_empty():
		return
	if _mat_ext and _usure != (qualite > 0):
		_usure = qualite > 0
		_mat_ext.set_shader_parameter("usure", _usure)
	if _mat_ext and absf(1.0 - jour - _nuit) > 0.004:
		_nuit = 1.0 - jour
		_mat_ext.set_shader_parameter("nuit", _nuit)
	var r := Monde.emprise(zone)
	var proche := r.grow(6.0).has_point(Vector2(camera.x, camera.z))
	_accorder_portee(DISTANCE_INTERIEUR_BASSE if qualite == 0 and not proche else DISTANCE_INTERIEUR)
	var loin := not r.grow(40.0).has_point(Vector2(camera.x, camera.z))
	for jp in jour_portes:
		jp.light_energy = 2.5 * jour
		jp.visible = jour > 0.05 and not loin
		Outils3D.regler_ombre(jp, qualite >= 3 and proche and jp == jour_portes[0])
	if proche:
		_choisir_lampe_ombre(camera)
	for l in lumieres:
		l.visible = not loin
		Outils3D.regler_ombre(l, bool(l.get_meta("ombre", false)) and proche and (qualite >= 3 or (qualite == 2 and l == _lampe_ombre)))
	mat_fenetre.emission_energy_multiplier = lerpf(0.05, 0.9, jour)
	_regler_ombres_interieur(proche)


func _accorder_portee(voulue: float) -> void:
	if not construit or is_equal_approx(_portee, voulue):
		return
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if is_equal_approx(g.visibility_range_end, _portee):
			g.visibility_range_end = voulue
			# en réglage bas, pas de fondu : sa marge redessinerait les intérieurs six mètres plus loin
			var fondu := voulue == DISTANCE_INTERIEUR
			g.visibility_range_end_margin = 6.0 if fondu else 0.0
			g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if fondu else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	_portee = voulue


## En qualité Haute, un seul projecteur porte des ombres : celui du pont le plus proche (chacun redessine ce qu'il éclaire).
## On n'en change que si un autre est nettement plus près : les ombres ne clignotent pas entre deux ponts.
func _choisir_lampe_ombre(camera: Vector3) -> void:
	for l in lumieres:
		if bool(l.get_meta("ombre", false)) and l != _lampe_ombre and (_lampe_ombre == null
				or l.global_position.distance_to(camera) < _lampe_ombre.global_position.distance_to(camera) - 1.5):
			_lampe_ombre = l


## L'intérieur ne projette d'ombres que si la caméra est dans le garage ou devant : sous le toit, le soleil ne l'atteint
## pas, et vu de la rue ces ombres doubleraient les appels de rendu des passes d'ombre pour rien.
func _regler_ombres_interieur(actives: bool) -> void:
	if actives == _ombres_actives:
		return
	_ombres_actives = actives
	for gi in _ombres_interieur:
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if actives else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	if horloge_h:
		horloge_h.rotation.z = -TAU * fmod(Partie.minute / 720.0, 1.0)
		horloge_m.rotation.z = -TAU * fmod(Partie.minute / 60.0, 1.0)


## Le joueur (ou la caméra) est-il dans le garage ?
func contient(p: Vector3) -> bool:
	return interieur.has_point(Vector2(p.x, p.z)) and p.y < hauteur


# ═══════════ API : cour, place du client, chemins ═══════════

## Où se trouve la porte piétonne de cette zone (monde, x et z), même si le garage n'est pas encore construit.
static func porte_pietonne(q: Dictionary) -> Vector2:
	var n: Vector2 = q.n
	var u := (float(q.w) * 0.5 - 1.4) * (1.0 if n.y > 0.0 else -1.0)
	return (q.entree as Vector2) + Vector2(n.y, -n.x) * u


## Garage d'une zone ("garage1"…), ou null s'il n'est pas dans la scène.
static func de_zone(id: String) -> Garage:
	var g: Variant = par_zone.get(id)
	return g if is_instance_valid(g) else null


## Route devant la porte, en ville ou en région : {o : point de l'axe en face de la porte, t : sens de circulation du côté du garage (on roule à
## droite), c : de l'axe vers le garage, fond : de l'axe à la façade, voie : milieu de la voie, gare : file où se garent les clients, bord : début
## de la cour, amont, aval : longueur de route de part et d'autre}.
func _calculer_rue() -> void:
	var e: Vector2 = zone.entree
	var c: Vector2 = zone.n
	var t := Vector2(c.y, -c.x)
	if zone.region != "" and zone.region != "centre":
		# loin de la ville, la route passe à 20 ou 30 m : on se gare à l'entrée de la cour, qui reste libre pour aller aux ponts
		var q := Reseau.principal().plus_proche(e.x, e.y, 40.0)
		if q.has("troncon"):
			var ch := q.troncon.chemin as Chemin
			var s0 := float(q.s)
			var fond := absf((ch.point(s0) - e).dot(c))
			var suit := ch.tangente(s0).dot(t) > 0.0
			var demi := float(q.troncon.c.demi)
			_rue = {"o": e - c * fond, "t": t, "c": c, "fond": fond, "voie": absf(float(q.troncon.c.voies[0][0])), "gare": demi + 3.8, "bord": demi + 0.5,
				"amont": (s0 if suit else ch.longueur - s0) - 4.0, "aval": (ch.longueur - s0 if suit else s0) - 4.0, "chemin": ch, "s0": s0, "suit": suit}
			return
		push_warning("Garage %s : aucune route devant la porte" % zone_id)
	var axe: float = Monde.RZ.reduce(func(x: float, y: float) -> float: return y if absf(e.y - y) < absf(e.y - x) else x)
	var bout := Monde.ETENDUE_RUES - 20.0
	_rue = {"o": Vector2(e.x, axe), "t": t, "c": c, "fond": absf(e.y - axe), "voie": Ville.VOIE, "gare": Ville.STATIONNEMENT, "bord": 4.0,
		"amont": bout + e.x * t.x, "aval": bout - e.x * t.x}


## Point de la route : s le long du sens de circulation (0 en face de la porte), d de l'axe vers le garage.
func _sur_rue(s: float, d: float) -> Vector3:
	var p: Vector2 = _rue.o + _rue.t * s + _rue.c * d
	return Vector3(p.x, 0.0, p.y)


## Point au milieu de la voie, à s de la porte, en suivant les virages de la route.
func _sur_voie(s: float) -> Vector3:
	if not _rue.has("chemin"):
		return _sur_rue(s, _rue.voie)
	var ch := _rue.chemin as Chemin
	var k: float = _rue.s0 + (s if _rue.suit else -s)
	var t := ch.tangente(k) * (1.0 if _rue.suit else -1.0)
	var p := ch.point(k) + Vector2(-t.y, t.x) * float(_rue.voie)
	return Vector3(p.x, 0.0, p.y)


## Distance le long de la route (sens de circulation) d'un point du monde.
func _le_long(p: Vector3) -> float:
	return (Vector2(p.x, p.z) - (_rue.o as Vector2)).dot(_rue.t)


func _api_positions() -> void:
	_calculer_rue()
	var t: Vector2 = _rue.t
	var gare := float(_rue.gare)
	var u := hx + 4.0
	var a := _sur_rue(-u, _rue.bord)
	var b := _sur_rue(u, _rue.fond)
	cour = Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z))
	# la voiture du client se gare sur la file de stationnement, 5,5 m avant la première porte rencontrée en arrivant (rayon de braquage) ;
	# selon le côté de la rue, c'est celle du premier pont ou du dernier
	var portes := portes_u.map(func(x: float) -> float: return _le_long(W(x, 0)))
	var amont: float = portes.min()
	var aval: float = portes.max()
	var en_ville := not _rue.has("chemin")
	place_client_garee = _sur_rue(amont - 5.5 if en_ville else -8.0, gare)
	cap_client_gare = atan2(t.x, t.y)
	var loin := maxf(amont - 45.0, -float(_rue.amont))
	depart_client = _sur_voie(loin)
	var suite := _sur_voie(loin + 3.0) - depart_client
	cap_depart_client = atan2(suite.x, suite.z)
	attente_client = W(hx - 2.2, 6.0)
	entree_client = [W(porte_pietonne_u, -0.9), W(porte_pietonne_u, 1.4)]
	passage_attente = [W(porte_pietonne_u - 0.1, 1.9), W(porte_pietonne_u - 0.1, 4.4)]
	var face := W(portes_u[0], -3.5)
	var f := _le_long(face)
	place_face = [face, atan2(float(zone.n.x), float(zone.n.y)), [_sur_rue(f - 14.0, 1.2), _sur_rue(f - 3.0, 0.2),
		_sur_rue(f + 1.0, 3.6), _sur_rue(f + 0.5, 7.6), W(portes_u[0], -2.8)]]      # dépasse l'axe puis y revient : la voiture finit droite
	# dans l'ordre où on les remplit : celle d'avant la porte, celle d'après, et en dernier celle qui est derrière la première, qui la bloque en
	# ville. Elle est à 9 m et non 6 (8 au Garage du Port, `derriere`, un obstacle est juste après) : sinon la voiture de devant ne se garait pas, et celle-ci ne repartait pas, sans toucher
	places_clients = [place_client_garee]
	var derriere := [_sur_rue(amont - 11.5, gare), _sur_rue(amont - 14.5, gare)] if en_ville else [_sur_rue(-14.0, gare), _sur_rue(-8.0 - float(zone.get("derriere", 9.0)), gare)]
	var apres := _sur_rue(aval + 5.5 if en_ville else 8.0, gare)
	for p: Array in [[apres, apres], derriere]:      # [dans la cour si, place]
		if cour.grow(0.01).has_point(Vector2(p[0].x, p[0].z)):
			places_clients.append(p[1])
	for p in places_clients:                  # un conducteur s'arrête à un mètre près : la voiture reste « dans la cour »
		cour = cour.expand(Vector2(p.x, p.z) - t * 1.2).expand(Vector2(p.x, p.z) + t * 1.2)
	if comptoir:
		place_client = comptoir.global_position + (W(0, 0) - W(0, 1)).normalized() * 1.1
		place_client.y = 0.0


## Points à suivre (ConducteurAuto) de `depart_client` jusqu'à `place_client_garee` (dernier point compris).
func chemin_arrivee() -> Array[Vector3]:
	var s := _le_long(place_client_garee)
	var voie := float(_rue.voie)
	var ecart := float(_rue.gare) - voie
	if ecart < 4.0:
		return [_sur_rue(s - 16.0, voie), _sur_rue(s - 8.0, 3.0), _sur_rue(s - 3.5, 5.3), place_client_garee]      # dépasse la voiture de derrière avant de se ranger
	# cour en retrait de la route
	var l: Array[Vector3] = []
	if s - 18.0 > _le_long(depart_client) + 3.0:
		l.append(_sur_voie(s - 18.0))
	l.append_array([_sur_rue(s - 9.0, voie + ecart * 0.42), _sur_rue(s - 3.5, voie + ecart * 0.92), place_client_garee])
	return l


## Points pour quitter le garage depuis `depuis` (voiture dans la cour) jusqu'au bout de la rue.
func chemin_depart(depuis: Vector3) -> Array[Vector3]:
	var s := _le_long(depuis)
	var voie := float(_rue.voie)
	var ecart := float(_rue.gare) - voie
	var fin := minf(s + 60.0, float(_rue.aval))
	if ecart < 4.0:
		return [_sur_rue(s + 8.0, voie + 0.6), _sur_rue(s + 16.0, voie), _sur_rue(fin, voie)]
	var l: Array[Vector3] = []
	for x: Array in [[s + 5.0, voie + ecart * 0.75], [s + 11.0, voie + ecart * 0.3], [s + 18.0, voie + 0.2]]:
		if x[0] < fin - 3.0:
			l.append(_sur_rue(x[0], x[1]))
	for x: float in [s + 34.0, s + 47.0]:
		if x < fin - 3.0:
			l.append(_sur_voie(x))
	l.append(_sur_voie(fin))
	return l


## Points pour amener une voiture garée dans la cour sur le pont i : virage vers la porte, puis tout droit.
func chemin_vers_pont(i: int = 0) -> Array[Vector3]:
	var c := ponts[i].global_position
	var porte := W(portes_u[i], 0)
	var dedans_dir := (W(0, 1) - W(0, 0)).normalized()
	var t: Vector2 = _rue.t
	return [porte - dedans_dir * 5.0 - Vector3(t.x, 0, t.y) * 1.6, porte - dedans_dir * 1.1, c - dedans_dir * 3.0, c + dedans_dir * 0.1]


## Point dans la rue aligné sur le pont i : on y entre en ligne droite (cap du pont).
func approche_pont(i: int = 0) -> Vector3:
	return W(portes_u[i], -6.0)


## Cap d'une voiture posée sur les ponts de ce garage (elle entre nez vers le fond).
func cap_pont() -> float:
	return float(zone.ry)
