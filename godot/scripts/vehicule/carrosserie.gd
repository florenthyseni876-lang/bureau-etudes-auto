class_name Carrosserie
extends Node3D
## Maillage de la compacte (générique, sans logo), construit en code par « lissage » de sections successives :
## caisse, vitrages, roues, feux, rétroviseurs, plaques sans texte, et un habitacle simple pour la vue intérieure.
## Repère local : +Z vers l'avant, +X vers la GAUCHE de la voiture, +Y en haut, origine au sol au centre des essieux.

const RAYON_ROUE := 0.31
const T_CHARNIERE := 0.735    ## position (0 = arrière, 1 = avant) de la charnière du capot, au pied du pare-brise
const T_NEZ := 0.965          ## le capot s'arrête au nez
const OUVERTURE_CAPOT := 78.0 ## angle du capot ouvert (degrés) : il dégage la vue sur le moteur
const LARGEUR_PNEU := 0.205

var couleur := Color(0.13, 0.32, 0.62)
var L := 4.255
var W := 1.799
var WB := 2.637
var voie := 1.54
## Interface avec la conduite (lot 3) : à garder dans toute carrosserie de modèle (lot 1, construire_modele).
var rayon_roue := RAYON_ROUE                     ## rayon des roues dessinées (m) : rotation des jantes
var oeil_conducteur := Vector3(0.37, 1.17, -0.36)  ## yeux du conducteur dans le repère de « suspendu » (+X = gauche, +Z = avant)

## Pivots des roues : [avant gauche, avant droite, arrière gauche, arrière droite] ; les avant braquent.
var roues: Array[Node3D] = []
var jantes: Array[Node3D] = []   ## parties qui tournent (pneu + jante)
var volant: Node3D
var aiguille_vitesse: Node3D
var aiguille_regime: Node3D
var feux_stop: MeshInstance3D
var feux_avant: MeshInstance3D
var capot: Node3D                ## pivot du capot (s'ouvre au garage)
var phares: Array[SpotLight3D] = []
var interieur: Node3D            ## planche de bord, sièges : visibles surtout en vue intérieure
var mat_caisse: StandardMaterial3D
var suspendu: Node3D             ## caisse, vitres, habitacle : tout ce qui bouge sur les suspensions
## Points utiles à l'atelier (repère de la carrosserie) : bouchon de vidange, filtre, bouchon de remplissage, jauge.
var points := {}
var bouchon_vidange: Node3D
var filtre_ancien: Node3D
var filtre_neuf: Node3D
var bouchon_remplissage: Node3D


func construire(p_couleur: Color, p_L: float = 4.255, p_W: float = 1.799, p_WB: float = 2.637) -> void:
	couleur = p_couleur
	L = p_L
	W = p_W
	WB = p_WB
	voie = W - 0.26
	oeil_conducteur = Vector3(0.37 * W / 1.799, 1.17, -0.36)
	mat_caisse = StandardMaterial3D.new()
	mat_caisse.albedo_color = couleur
	mat_caisse.metallic = 0.55
	mat_caisse.roughness = 0.32
	mat_caisse.clearcoat_enabled = true
	mat_caisse.clearcoat = 0.6
	# simple face : depuis l'habitacle, l'envers de la tôle est invisible (on voit les garnitures intérieures)
	var mat_vitre := StandardMaterial3D.new()
	mat_vitre.albedo_color = Color(0.08, 0.1, 0.12, 0.55)
	mat_vitre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_vitre.metallic = 0.8
	mat_vitre.roughness = 0.04
	mat_vitre.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mat_noir := Outils3D.materiau(Color(0.05, 0.05, 0.055), 0.7)
	_caisse(mat_caisse, mat_vitre, mat_noir)
	_details(mat_noir)
	_roues()
	_habitacle()
	# tout ce qui n'est pas une roue passe sur la partie suspendue (elle plonge au freinage et prend du roulis)
	suspendu = Node3D.new()
	suspendu.name = "Suspendu"
	add_child(suspendu)
	for c in get_children():
		if c != suspendu and not roues.has(c):
			c.reparent(suspendu, false)
	# distances d'affichage : l'habitacle ne se voit que de près, les petits détails jusqu'à 70 m
	_limiter_distance(interieur, 14.0)
	for c in suspendu.get_children():
		if c is MeshInstance3D and c.name != "Caisse" and c.name != "Vitres" and (c as MeshInstance3D).visibility_range_end == 0.0:
			(c as MeshInstance3D).visibility_range_end = 70.0
	for r in roues:
		_limiter_distance(r, 120.0)
	# pièces fixes de la caisse et de l'habitacle : un maillage par matériau ; les pièces animées ou modifiées restent à part
	Outils3D.fusionner(suspendu, [capot, volant, aiguille_vitesse, aiguille_regime, feux_stop, feux_avant, bouchon_vidange, filtre_ancien, filtre_neuf, bouchon_remplissage])


func _limiter_distance(n: Node, distance: float) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).visibility_range_end = distance


# ═══════════ Caisse : sections le long de la voiture ═══════════

## Profil (vue de côté) d'une berline compacte à hayon : pour une position z (0 = arrière, 1 = avant),
## renvoie [bas de caisse, ligne de ceinture, toit, demi-largeur basse, demi-largeur du toit].
func _profil(t: float) -> Array:
	var bas := 0.26
	var ceinture := 0.98
	var toit := 1.45
	var demi := W * 0.5
	# arrière : pare-chocs arrondi puis hayon presque vertical
	if t < 0.04:
		var k := t / 0.04
		bas = lerpf(0.45, 0.3, k)
		ceinture = lerpf(0.88, 0.98, k)
		toit = lerpf(0.9, 1.05, k)
		demi *= lerpf(0.86, 0.97, sqrt(k))
	elif t < 0.13:
		var k := (t - 0.04) / 0.09
		toit = lerpf(1.05, 1.43, sqrt(k))
		demi *= 0.97 + 0.03 * k
	elif t < 0.56:
		toit = 1.45
	elif t < 0.72:
		# pare-brise incliné
		var k := (t - 0.56) / 0.16
		toit = lerpf(1.45, 1.0, k * (0.6 + 0.4 * k))
	else:
		# capot plongeant puis nez arrondi
		var k := (t - 0.72) / 0.28
		toit = lerpf(1.0, 0.8, k)
		ceinture = toit
		if t > 0.96:
			var kk := (t - 0.96) / 0.04
			bas = lerpf(0.26, 0.42, kk)
			toit = lerpf(0.8, 0.66, kk * kk)
			ceinture = toit
			demi *= lerpf(1.0, 0.84, kk * kk)
	if t >= 0.72:
		ceinture = minf(ceinture, toit)
	var demi_toit := demi * 0.78 if toit > ceinture + 0.05 else demi
	return [bas, minf(ceinture, toit), toit, demi, demi_toit]


## Points du demi-profil droit (x ≥ 0), du bas vers le haut ; chaque segment a un rôle : "caisse" ou "vitre".
func _section(t: float) -> Array:
	var pr := _profil(t)
	var bas: float = pr[0]
	var ceinture: float = pr[1]
	var toit: float = pr[2]
	var demi: float = pr[3]
	var demi_toit: float = pr[4]
	var pts: Array[Vector2] = []
	pts.append(Vector2(0.0, bas))
	pts.append(Vector2(demi * 0.9, bas))
	pts.append(Vector2(demi, bas + 0.12))
	pts.append(Vector2(demi * 1.005, lerpf(bas, ceinture, 0.6)))
	pts.append(Vector2(demi * 0.985, ceinture))
	if toit > ceinture + 0.05:
		pts.append(Vector2(lerpf(demi, demi_toit, 0.9), toit - 0.07))
		pts.append(Vector2(demi_toit * 0.9, toit))
	else:
		pts.append(Vector2(demi * 0.93, toit - 0.03))
		pts.append(Vector2(demi * 0.8, toit))
	pts.append(Vector2(0.0, toit + 0.01))
	return pts


func _role_segment(i: int, t: float) -> String:
	var vitre_cote := i == 4 and t > 0.1 and t < 0.66
	var pare_brise := (i == 5 or i == 6) and t > 0.575 and t < 0.705
	var lunette := (i == 5 or i == 6) and t > 0.045 and t < 0.12
	if vitre_cote or pare_brise or lunette:
		return "vitre"
	return "caisse"


func _caisse(mat_caisse_p: Material, mat_vitre: Material, mat_noir: Material) -> void:
	var n_stations := 48
	var sections: Array = []
	var zs: Array[float] = []
	for k in n_stations + 1:
		var t := float(k) / n_stations
		# stations resserrées aux extrémités (arrondis)
		var tt := 0.5 - 0.5 * cos(t * PI)
		tt = lerpf(t, tt, 0.35)
		sections.append(_section(tt))
		zs.append(lerpf(-L * 0.5, L * 0.5, tt))
	var st_caisse := SurfaceTool.new()
	st_caisse.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_vitre := SurfaceTool.new()
	st_vitre.begin(Mesh.PRIMITIVE_TRIANGLES)
	# capot : la partie haute de la caisse entre le pare-brise et le nez, sur sa propre charnière (il s'ouvre)
	var st_capot := SurfaceTool.new()
	st_capot.begin(Mesh.PRIMITIVE_TRIANGLES)
	var charniere := Vector3(0, _profil(T_CHARNIERE)[2], lerpf(-L * 0.5, L * 0.5, T_CHARNIERE) + 0.06)
	var decalage_z := 0.06   # porte-à-faux avant un peu plus long que l'arrière : la caisse avance de 6 cm sur les essieux
	for k in n_stations:
		var t := (float(k) + 0.5) / n_stations
		var tt := lerpf(t, 0.5 - 0.5 * cos(t * PI), 0.35)
		var a: Array = sections[k]
		var b: Array = sections[k + 1]
		var za: float = zs[k] + decalage_z
		var zb: float = zs[k + 1] + decalage_z
		for i in a.size() - 1:
			var st := st_vitre if _role_segment(i, tt) == "vitre" else st_caisse
			var sur_capot := i >= 4 and tt > T_CHARNIERE and tt < T_NEZ
			var origine := Vector3.ZERO
			if sur_capot:
				st = st_capot
				origine = charniere
			for cote: float in [1.0, -1.0]:
				var p0 := Vector3(a[i].x * cote, a[i].y, za) - origine
				var p1 := Vector3(a[i + 1].x * cote, a[i + 1].y, za) - origine
				var p2 := Vector3(b[i + 1].x * cote, b[i + 1].y, zb) - origine
				var p3 := Vector3(b[i].x * cote, b[i].y, zb) - origine
				if cote > 0:
					_quad(st, p0, p3, p2, p1)
				else:
					_quad(st, p0, p1, p2, p3)
	# fermetures avant et arrière (éventails)
	for bout: int in [0, n_stations]:
		var s: Array = sections[bout]
		var z: float = zs[bout] + decalage_z
		var centre := Vector3(0, 0.62, z)
		for i in s.size() - 1:
			for cote: float in [1.0, -1.0]:
				var p0 := Vector3(s[i].x * cote, s[i].y, z)
				var p1 := Vector3(s[i + 1].x * cote, s[i + 1].y, z)
				var avant := bout == n_stations
				if (cote > 0) == avant:
					_tri(st_caisse, centre, p1, p0)
				else:
					_tri(st_caisse, centre, p0, p1)
	st_caisse.generate_normals()
	st_vitre.generate_normals()
	var caisse := MeshInstance3D.new()
	caisse.name = "Caisse"
	caisse.mesh = st_caisse.commit()
	caisse.material_override = mat_caisse_p
	add_child(caisse)
	var vitres := MeshInstance3D.new()
	vitres.name = "Vitres"
	vitres.mesh = st_vitre.commit()
	vitres.material_override = mat_vitre
	vitres.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vitres)
	st_capot.generate_normals()
	capot = Node3D.new()
	capot.name = "CapotPivot"
	capot.position = charniere
	add_child(capot)
	var tole := MeshInstance3D.new()
	tole.name = "Capot"
	tole.mesh = st_capot.commit()
	tole.material_override = mat_caisse_p
	capot.add_child(tole)
	# baie moteur et dessous de caisse : ne se voient que de près (capot ouvert, pont levé) ; pas d'ombre portée
	var avant_pieces := get_child_count()
	_baie_moteur(charniere)
	_dessous()
	for k in range(avant_pieces, get_child_count()):
		var g := get_child(k) as GeometryInstance3D
		if g:
			g.visibility_range_end = 12.0
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# bas de caisse et passages de roue sombres (donnent l'impression d'ailes découpées)
	for z: float in [WB * 0.5, -WB * 0.5]:
		for cote: float in [1.0, -1.0]:
			var arc := Outils3D.boite(self, Vector3(0.05, 0.36, 0.78), Vector3(cote * (W * 0.5 - 0.005), 0.46, z), mat_noir)
			arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Outils3D.boite(self, Vector3(W * 0.92, 0.06, L * 0.86), Vector3(0, 0.27, 0.06), mat_noir)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


# ═══════════ Feux, calandre, rétroviseurs, plaques ═══════════

func _details(mat_noir: Material) -> void:
	var avant := L * 0.5 + 0.06
	var arriere := -L * 0.5 + 0.06
	# calandre et prise d'air (sans logo)
	Outils3D.boite(self, Vector3(0.9, 0.12, 0.05), Vector3(0, 0.66, avant - 0.03), mat_noir)
	Outils3D.boite(self, Vector3(1.2, 0.16, 0.05), Vector3(0, 0.4, avant - 0.01), mat_noir)
	# phares (blancs, émissifs) et feux arrière (rouges)
	var mat_phare := StandardMaterial3D.new()
	mat_phare.albedo_color = Color(0.95, 0.95, 0.92)
	mat_phare.emission_enabled = true
	mat_phare.emission = Color(1.0, 0.97, 0.88)
	mat_phare.emission_energy_multiplier = 0.4
	mat_phare.roughness = 0.1
	feux_avant = MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cote: float in [1.0, -1.0]:
		Outils3D.st_boite(st, Vector3(cote * 0.62, 0.7, avant - 0.05), Vector3(0.36, 0.1, 0.06))
	feux_avant.mesh = st.commit()
	feux_avant.material_override = mat_phare
	add_child(feux_avant)
	var mat_stop := StandardMaterial3D.new()
	mat_stop.albedo_color = Color(0.55, 0.04, 0.04)
	mat_stop.emission_enabled = true
	mat_stop.emission = Color(1.0, 0.08, 0.05)
	mat_stop.emission_energy_multiplier = 0.3
	mat_stop.roughness = 0.2
	feux_stop = MeshInstance3D.new()
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cote: float in [1.0, -1.0]:
		Outils3D.st_boite(st2, Vector3(cote * 0.66, 0.92, arriere - 0.03), Vector3(0.3, 0.12, 0.06))
	feux_stop.mesh = st2.commit()
	feux_stop.material_override = mat_stop
	add_child(feux_stop)
	# plaques (blanches, sans inscription)
	var mat_plaque := Outils3D.materiau(Color(0.92, 0.92, 0.9), 0.5)
	Outils3D.boite(self, Vector3(0.52, 0.11, 0.02), Vector3(0, 0.5, avant), mat_plaque)
	Outils3D.boite(self, Vector3(0.52, 0.11, 0.02), Vector3(0, 0.62, arriere - 0.02), mat_plaque)
	# rétroviseurs
	for cote: float in [1.0, -1.0]:
		var r := Outils3D.boite(self, Vector3(0.15, 0.09, 0.07), Vector3(cote * (W * 0.5 + 0.07), 1.0, 0.72), mat_caisse)
		r.rotation.y = cote * 0.25
		Outils3D.boite(self, Vector3(0.05, 0.03, 0.04), Vector3(cote * (W * 0.5 + 0.01), 0.99, 0.74), Outils3D.materiau(Color(0.06, 0.06, 0.065), 0.8))
	# poignées
	for z: float in [0.25, -0.65]:
		for cote: float in [1.0, -1.0]:
			Outils3D.boite(self, Vector3(0.03, 0.03, 0.16), Vector3(cote * (W * 0.5 + 0.005), 0.93, z), mat_noir)
	# phares réels (projecteurs) : allumés la nuit
	for cote: float in [1.0, -1.0]:
		var sp := SpotLight3D.new()
		sp.position = Vector3(cote * 0.62, 0.7, avant + 0.05)
		sp.rotation_degrees = Vector3(-4, 180, 0)   # le projecteur éclaire vers son −Z : on le retourne vers l'avant
		sp.spot_range = 38.0
		sp.spot_angle = 26.0
		sp.light_energy = 3.0
		sp.light_color = Color(1.0, 0.96, 0.86)
		sp.shadow_enabled = false
		sp.visible = false
		add_child(sp)
		phares.append(sp)


# ═══════════ Roues ═══════════

func _roues() -> void:
	var pneu := CylinderMesh.new()
	pneu.top_radius = RAYON_ROUE
	pneu.bottom_radius = RAYON_ROUE
	pneu.height = LARGEUR_PNEU
	pneu.radial_segments = 20
	pneu.rings = 1
	var jante := CylinderMesh.new()
	jante.top_radius = 0.2
	jante.bottom_radius = 0.2
	jante.height = LARGEUR_PNEU + 0.012
	jante.radial_segments = 14
	jante.rings = 1
	var mat_pneu := Outils3D.materiau(Color(0.06, 0.06, 0.065), 0.9)
	var mat_jante := Outils3D.materiau(Color(0.7, 0.72, 0.75), 0.3, 0.8)
	var rayon_m := BoxMesh.new()
	rayon_m.size = Vector3(LARGEUR_PNEU + 0.02, 0.36, 0.05)
	for i in 4:
		var avant := i < 2
		var gauche := i % 2 == 0
		var pivot := Node3D.new()
		pivot.name = ["RoueAvG", "RoueAvD", "RoueArG", "RoueArD"][i]
		pivot.position = Vector3((1.0 if gauche else -1.0) * voie * 0.5, RAYON_ROUE, (WB * 0.5 if avant else -WB * 0.5) + 0.0)
		add_child(pivot)
		var tourne := Node3D.new()
		pivot.add_child(tourne)
		var mp := MeshInstance3D.new()
		mp.mesh = pneu
		mp.material_override = mat_pneu
		mp.rotation.z = PI * 0.5
		tourne.add_child(mp)
		var mj := MeshInstance3D.new()
		mj.mesh = jante
		mj.material_override = mat_jante
		mj.rotation.z = PI * 0.5
		tourne.add_child(mj)
		# deux bâtons croisés : on voit la roue tourner
		for a in 2:
			var b := MeshInstance3D.new()
			b.mesh = rayon_m
			b.material_override = Outils3D.materiau(Color(0.45, 0.47, 0.5), 0.4, 0.8)
			b.rotation.x = a * PI * 0.5
			tourne.add_child(b)
		roues.append(pivot)
		jantes.append(tourne)


# ═══════════ Habitacle (vue intérieure) ═══════════

func _habitacle() -> void:
	interieur = Node3D.new()
	interieur.name = "Habitacle"
	add_child(interieur)
	var noir := Outils3D.materiau(Color(0.06, 0.06, 0.065), 0.8)
	var planche := Outils3D.materiau(Color(0.13, 0.13, 0.14), 0.75)
	var garniture := Outils3D.materiau(Color(0.24, 0.24, 0.25), 0.9)
	var tissu := Outils3D.materiau(Color(0.2, 0.21, 0.24), 0.97)
	var tissu_clair := Outils3D.materiau(Color(0.32, 0.33, 0.37), 0.97)
	var ciel := Outils3D.materiau(Color(0.62, 0.6, 0.56), 0.95)
	var moquette := Outils3D.materiau(Color(0.08, 0.08, 0.09), 1.0)
	var alu := Outils3D.materiau(Color(0.6, 0.62, 0.65), 0.35, 0.8)
	var b := interieur
	# plancher, tablier (côté moteur), tunnel
	Outils3D.boite(b, Vector3(W - 0.16, 0.04, 2.7), Vector3(0, 0.3, -0.3), moquette)
	Outils3D.boite(b, Vector3(W - 0.2, 0.55, 0.05), Vector3(0, 0.57, 1.22), moquette)
	Outils3D.boite(b, Vector3(0.2, 0.16, 1.4), Vector3(0, 0.38, 0.35), moquette)
	# garnitures de portes jusqu'à la ceinture de caisse, accoudoirs, poignées
	for cote: float in [1.0, -1.0]:
		var x := cote * (W * 0.5 - 0.075)
		Outils3D.boite(b, Vector3(0.05, 0.68, 2.45), Vector3(x, 0.66, -0.27), garniture)
		Outils3D.boite(b, Vector3(0.1, 0.05, 0.6), Vector3(x - cote * 0.05, 0.78, -0.05), tissu_clair)
		Outils3D.boite(b, Vector3(0.03, 0.03, 0.12), Vector3(x - cote * 0.04, 0.9, 0.3), alu)
		# montants : A (le long du pare-brise, fin), B (entre les portes), custode arrière
		_barre(b, Vector3(cote * 0.79, 1.0, 1.0), Vector3(cote * 0.66, 1.41, 0.33), 0.055, planche)
		_barre(b, Vector3(cote * 0.84, 1.0, -0.58), Vector3(cote * 0.7, 1.41, -0.58), 0.09, garniture)
		Outils3D.boite(b, Vector3(0.05, 0.42, 0.55), Vector3(cote * 0.78, 1.2, -1.55), garniture)
	# pavillon (ciel de toit) et pare-soleils
	Outils3D.boite(b, Vector3(1.36, 0.03, 2.0), Vector3(0, 1.425, -0.65), ciel)
	for x: float in [0.37, -0.37]:
		var ps := Outils3D.boite(b, Vector3(0.36, 0.015, 0.16), Vector3(x, 1.39, 0.27), ciel)
		ps.rotation.x = 0.25
	# rétroviseur intérieur
	Outils3D.boite(b, Vector3(0.02, 0.07, 0.02), Vector3(0, 1.37, 0.4), noir)
	Outils3D.boite(b, Vector3(0.24, 0.065, 0.03), Vector3(0, 1.32, 0.39), noir)
	Outils3D.boite(b, Vector3(0.22, 0.05, 0.005), Vector3(0, 1.32, 0.374), Outils3D.materiau(Color(0.55, 0.6, 0.65), 0.05, 0.9))
	# planche de bord : corps, dessus rembourré, aérateurs, écran central, console
	Outils3D.boite(b, Vector3(W - 0.18, 0.26, 0.48), Vector3(0, 0.82, 1.02), planche)
	var dessus := Outils3D.boite(b, Vector3(W - 0.2, 0.05, 0.5), Vector3(0, 0.96, 1.07), noir)
	dessus.rotation.x = -0.12
	for x: float in [0.68, 0.12, -0.12, -0.68]:
		Outils3D.boite(b, Vector3(0.12, 0.05, 0.02), Vector3(x, 0.88, 0.775), noir)
	Outils3D.boite(b, Vector3(0.24, 0.14, 0.02), Vector3(0, 0.99, 0.8), noir)
	Outils3D.boite(b, Vector3(0.22, 0.12, 0.005), Vector3(0, 0.99, 0.789), Outils3D.materiau(Color(0.25, 0.4, 0.55), 0.3, 0.0, 0.7))
	Outils3D.boite(b, Vector3(0.22, 0.3, 0.55), Vector3(0, 0.55, 0.55), planche)
	Outils3D.boite(b, Vector3(0.05, 0.1, 0.05), Vector3(0, 0.75, 0.38), alu)   # levier de vitesses
	# bloc compteurs face au conducteur (gauche = +X) : visière, deux cadrans avec aiguilles
	Outils3D.boite(b, Vector3(0.4, 0.05, 0.18), Vector3(0.37, 1.04, 0.86), noir)
	Outils3D.boite(b, Vector3(0.38, 0.13, 0.02), Vector3(0.37, 0.96, 0.82), noir)
	var cadran := Outils3D.materiau(Color(0.82, 0.84, 0.86), 0.5, 0.0, 0.25)
	var rouge := Outils3D.materiau(Color(1.0, 0.25, 0.1), 0.4, 0.0, 1.5)
	for i in 2:
		var centre := Vector3(0.37 + (0.085 if i == 0 else -0.085), 0.96, 0.81)
		var disque := Outils3D.cylindre(b, 0.055, 0.004, centre, cadran, 20)
		disque.rotation.x = PI * 0.5
		var pivot := Node3D.new()
		pivot.position = centre + Vector3(0, 0, -0.004)
		b.add_child(pivot)
		Outils3D.boite(pivot, Vector3(0.004, 0.045, 0.002), Vector3(0, 0.02, 0), rouge)
		if i == 0:
			aiguille_vitesse = pivot
		else:
			aiguille_regime = pivot
	# sièges avant (assise, dossier à joues, appui-tête), banquette, plage arrière
	for x: float in [0.37, -0.37]:
		Outils3D.boite(b, Vector3(0.5, 0.13, 0.5), Vector3(x, 0.5, -0.05), tissu)
		var dos := Node3D.new()
		dos.position = Vector3(x, 0.55, -0.3)
		dos.rotation.x = -0.2
		b.add_child(dos)
		Outils3D.boite(dos, Vector3(0.46, 0.66, 0.1), Vector3(0, 0.33, 0), tissu)
		for jx: float in [0.22, -0.22]:
			Outils3D.boite(dos, Vector3(0.07, 0.5, 0.16), Vector3(jx, 0.28, 0.03), tissu_clair)
		Outils3D.boite(dos, Vector3(0.26, 0.18, 0.1), Vector3(0, 0.78, -0.01), tissu)
	Outils3D.boite(b, Vector3(W - 0.22, 0.15, 0.48), Vector3(0, 0.52, -1.0), tissu)
	var dos_ar := Outils3D.boite(b, Vector3(W - 0.22, 0.55, 0.1), Vector3(0, 0.85, -1.26), tissu)
	dos_ar.rotation.x = -0.15
	Outils3D.boite(b, Vector3(W - 0.2, 0.02, 0.5), Vector3(0, 1.0, -1.65), noir)
	# volant
	volant = Node3D.new()
	volant.name = "Volant"
	volant.position = Vector3(0.37, 0.98, 0.6)
	volant.rotation.x = deg_to_rad(-62)   # colonne inclinée
	b.add_child(volant)
	var couronne := MeshInstance3D.new()
	var tore := TorusMesh.new()
	tore.inner_radius = 0.165
	tore.outer_radius = 0.19
	tore.rings = 32
	tore.ring_segments = 10
	couronne.mesh = tore
	couronne.material_override = noir
	volant.add_child(couronne)
	Outils3D.boite(volant, Vector3(0.34, 0.02, 0.04), Vector3.ZERO, noir).name = "Branche"
	Outils3D.boite(volant, Vector3(0.04, 0.02, 0.17), Vector3(0, 0, 0.085), noir)
	Outils3D.cylindre(volant, 0.065, 0.05, Vector3(0, -0.01, 0), planche, 16)
	Outils3D.cylindre(b, 0.03, 0.3, Vector3(0.37, 0.9, 0.75), noir, 8).rotation.x = deg_to_rad(28)


## Boîte allongée entre deux points (montants de pavillon).
func _barre(parent: Node3D, a: Vector3, b2: Vector3, epaisseur: float, mat: Material) -> void:
	var mi := Outils3D.boite(parent, Vector3(epaisseur, epaisseur, a.distance_to(b2)), (a + b2) * 0.5, mat)
	mi.look_at_from_position((a + b2) * 0.5, b2, Vector3.UP if absf((b2 - a).normalized().y) < 0.95 else Vector3.FORWARD)


## Aiguilles des compteurs (vue intérieure) : vitesse sur 0-240 km/h, régime sur 0-7 000 tr/min, 240° de course.
func regler_compteurs(kmh: float, rpm: float) -> void:
	if aiguille_vitesse:
		aiguille_vitesse.rotation.z = deg_to_rad(120.0 - 240.0 * clampf(kmh / 240.0, 0.0, 1.0))
		aiguille_regime.rotation.z = deg_to_rad(120.0 - 240.0 * clampf(rpm / 7000.0, 0.0, 1.0))


# ═══════════ Compartiment moteur (sous le capot) et dessous de caisse ═══════════

func _baie_moteur(charniere: Vector3) -> void:
	var avant := L * 0.5 + 0.06
	var long := avant - charniere.z - 0.12
	var cz := charniere.z + long * 0.5 + 0.02
	# bac sombre de la baie, bloc moteur, couvre-culasse, batterie, vase d'expansion
	Outils3D.boite(self, Vector3(W - 0.16, 0.05, long), Vector3(0, 0.5, cz), Outils3D.materiau(Color(0.05, 0.05, 0.06), 0.9))
	Outils3D.boite(self, Vector3(0.62, 0.34, 0.42), Vector3(0.05, 0.68, cz + 0.02), Outils3D.materiau(Color(0.42, 0.43, 0.45), 0.5, 0.6))
	Outils3D.boite(self, Vector3(0.58, 0.08, 0.36), Vector3(0.05, 0.89, cz + 0.02), Outils3D.materiau(Color(0.1, 0.1, 0.11), 0.4))
	Outils3D.boite(self, Vector3(0.24, 0.2, 0.17), Vector3(-0.55, 0.72, cz - 0.05), Outils3D.materiau(Color(0.12, 0.12, 0.13), 0.6))
	Outils3D.cylindre(self, 0.07, 0.14, Vector3(0.55, 0.8, cz + 0.1), Outils3D.materiau(Color(0.85, 0.85, 0.8), 0.5), 12)
	# bouchon de remplissage d'huile (jaune) sur le couvre-culasse, jauge (anneau jaune) à côté
	bouchon_remplissage = Outils3D.cylindre(self, 0.04, 0.035, Vector3(0.2, 0.95, cz + 0.08), Outils3D.materiau(Color(0.95, 0.75, 0.1), 0.4), 14)
	bouchon_remplissage.name = "BouchonRemplissage"
	var jauge := Outils3D.cylindre(self, 0.025, 0.12, Vector3(-0.22, 0.92, cz - 0.12), Outils3D.materiau(Color(0.95, 0.75, 0.1), 0.4), 10)
	jauge.name = "Jauge"
	points["remplissage"] = Vector3(0.2, 0.98, cz + 0.08)
	points["jauge"] = Vector3(-0.22, 0.98, cz - 0.12)
	points["capot"] = Vector3(0, 0.82, avant - 0.05)


func _dessous() -> void:
	var mat_metal := Outils3D.materiau(Color(0.25, 0.26, 0.28), 0.5, 0.6)
	var zc := WB * 0.5 - 0.3   # carter d'huile, juste derrière l'essieu avant
	Outils3D.boite(self, Vector3(0.5, 0.12, 0.4), Vector3(0.05, 0.2, zc), Outils3D.materiau(Color(0.32, 0.33, 0.35), 0.45, 0.7)).name = "Carter"
	bouchon_vidange = Outils3D.cylindre(self, 0.018, 0.025, Vector3(0.05, 0.13, zc - 0.12), Outils3D.materiau(Color(0.72, 0.74, 0.77), 0.3, 0.9), 6)
	bouchon_vidange.name = "BouchonVidange"
	points["vidange"] = Vector3(0.05, 0.13, zc - 0.12)
	# filtre à huile vissé sous le bloc, côté droit (−X)
	filtre_ancien = Outils3D.cylindre(self, 0.045, 0.11, Vector3(-0.3, 0.2, zc + 0.05), Outils3D.materiau(Color(0.16, 0.14, 0.12), 0.6), 14)
	filtre_ancien.name = "FiltreAncien"
	filtre_neuf = Outils3D.cylindre(self, 0.045, 0.11, Vector3(-0.3, 0.2, zc + 0.05), Outils3D.materiau(Color(0.15, 0.35, 0.75), 0.4), 14)
	filtre_neuf.name = "FiltreNeuf"
	filtre_neuf.visible = false
	points["filtre"] = Vector3(-0.3, 0.17, zc + 0.05)
	# ligne d'échappement et silencieux, réservoir, traverses
	var tube := Outils3D.cylindre(self, 0.03, L * 0.72, Vector3(0.38, 0.18, -0.35), mat_metal, 8)
	tube.rotation.x = PI * 0.5
	Outils3D.boite(self, Vector3(0.36, 0.2, 0.55), Vector3(0.38, 0.22, -L * 0.5 + 0.55), mat_metal)
	Outils3D.boite(self, Vector3(0.9, 0.18, 0.6), Vector3(-0.15, 0.3, -WB * 0.5 + 0.55), Outils3D.materiau(Color(0.1, 0.1, 0.11), 0.7))
	for z: float in [WB * 0.5, -WB * 0.5]:
		Outils3D.boite(self, Vector3(voie - 0.2, 0.08, 0.1), Vector3(0, 0.3, z), mat_metal)


## Ouvre (1) ou ferme (0) le capot : angle de la charnière.
func regler_capot(ouverture: float) -> void:
	capot.rotation.x = -deg_to_rad(OUVERTURE_CAPOT) * ouverture


## Met à jour roues, volant et feux d'après l'état de la physique.
func animer(braquage: float, rotation_roues: float, volant_pos: float, freine: bool, phares_allumes: bool) -> void:
	for i in 4:
		if i < 2:
			roues[i].rotation.y = braquage
		jantes[i].rotation.x = rotation_roues
	# le volant tourne autour de son axe (Y local, car il est couché par rotation.x) ; ≈ 1,5 tour de butée à butée
	volant.transform.basis = Basis(Vector3.RIGHT, deg_to_rad(-62)) * Basis(Vector3.UP, volant_pos * 1.5 * PI * 0.5)
	(feux_stop.material_override as StandardMaterial3D).emission_energy_multiplier = 3.5 if freine else (1.0 if phares_allumes else 0.25)
	(feux_avant.material_override as StandardMaterial3D).emission_energy_multiplier = 4.0 if phares_allumes else 0.4
	for p in phares:
		p.visible = phares_allumes
