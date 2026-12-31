class_name Batiments
extends RefCounted
## Construction des bâtiments de la ville en peu d'appels de rendu (js/45b : building, roofFlat, gable, randomBuilding).
## Les murs de tous les bâtiments d'un quartier (case de 150 m) vont dans un seul maillage au matériau de façade
## (fenêtres, vitrines et briques sont dessinées par facade.gdshader) ; les toits à deux pans dans un second maillage.
## Les détails en relief (corniches, socles, auvents, portes) partagent le même matériau (style 5 : uni).

const TAILLE_QUARTIER := 150.0
const DEBORD := 0.55             ## dépassement des toits à deux pans, tout autour des murs (m)
const ENDUIT := 0
const BRIQUE := 1
const PIERRE := 2
const BUREAUX := 3
const BETON := 4
const UNI := 5
const DEMI_PORTE := 0.92       ## encadrement compris
## Types de fenêtres, dessinés par facade.gdshader (mêmes valeurs) : [demi-largeur relative au pas, bas, haut (parts d'un étage),
## pas en mètres] — croisée, porte-fenêtre, baie moderne, fenêtre étroite.
const FENETRES := [[0.24, 0.3, 0.8, 3.0], [0.19, 0.1, 0.8, 2.8], [0.34, 0.36, 0.8, 3.7], [0.2, 0.28, 0.82, 2.3]]

## js/45b : TINTS (teintes par matière).
const TEINTES := {
	ENDUIT: [0xf0e2c4, 0xe8cfa8, 0xf2d8d0, 0xd8e4ec, 0xdde8d0, 0xf4ecd8, 0xe6c8a0, 0xefe0e8],
	BRIQUE: [0xffffff, 0xf0e0d8, 0xd8c8c0, 0xe8d0c0],
	PIERRE: [0xffffff, 0xf4eee4, 0xe6e0d4],
}

var _murs := {}      ## Vector2i (quartier) → SurfaceTool des façades
var devantures := Devantures.new()
var _cote_porte: Variant = null        ## pendant batiment() : normale du seul mur où le shader dessine la porte d'entrée (null : tous)
var devants: Array[Rect2] = []            ## deux mètres devant chaque façade d'entrée
var plats: Array[Rect2] = []              ## dalles, allées et parvis au ras du sol
var _pleins := {}    ## Vector2i → Array[AABB] : volumes opaques (Cachant)
var _toits := {}     ## Vector2i → SurfaceTool des toits à deux pans
var materiau_facade: ShaderMaterial
var materiau_tuiles: StandardMaterial3D


func _init() -> void:
	materiau_facade = ShaderMaterial.new()
	materiau_facade.shader = load("res://scripts/monde/facade.gdshader") as Shader
	materiau_facade.set_shader_parameter("noms", Devantures.planche().texture)
	materiau_tuiles = StandardMaterial3D.new()
	materiau_tuiles.vertex_color_use_as_albedo = true
	materiau_tuiles.albedo_texture = _texture_tuiles()
	materiau_tuiles.roughness = 0.85
	materiau_tuiles.cull_mode = BaseMaterial3D.CULL_DISABLED      # vu d'en bas, le débord d'un toit à deux pans a un dessous
	materiau_tuiles.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _st(table: Dictionary, x: float, z: float) -> SurfaceTool:
	var cle := Vector2i(floori(x / TAILLE_QUARTIER), floori(z / TAILLE_QUARTIER))
	if not table.has(cle):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		table[cle] = st
	return table[cle]


## Une boîte de façade alignée sur les axes : chaque face verticale reçoit ses coordonnées de fenêtres.
## `hauteur_bat` = hauteur totale du bâtiment (pour les corniches), `style`, `boutique` (vitrines au rez-de-chaussée).
## Bâtiments posés, vus de dessus.
func pleins() -> Array[Rect2]:
	var l: Array[Rect2] = []
	for cle: Vector2i in _pleins:
		for a: AABB in _pleins[cle]:
			l.append(Rect2(a.position.x, a.position.z, a.size.x, a.size.z))
	return l


func boite(centre: Vector3, taille: Vector3, teinte: Color, hauteur_bat: float, style: int, boutique: bool = false, pas: float = 3.0, fenetres: int = 0) -> void:
	var st := _st(_murs, centre.x, centre.z)
	if style != UNI and taille.x > 3.0 and taille.y > 2.5 and taille.z > 3.0:
		var cle := Vector2i(floori(centre.x / TAILLE_QUARTIER), floori(centre.z / TAILLE_QUARTIER))
		if not _pleins.has(cle):
			_pleins[cle] = []
		_pleins[cle].append(AABB(centre - taille * 0.5, taille))
	elif style == UNI and taille.y <= 0.12 and centre.y < 0.3 and minf(taille.x, taille.z) > 1.0:
		plats.append(Rect2(centre.x - taille.x * 0.5, centre.z - taille.z * 0.5, taille.x, taille.z))
	var c := teinte
	c.a = hauteur_bat / 100.0
	var code := float(style * 10 + (1 if boutique else 0) + fenetres * 100 + roundi(pas * 10.0) * 1000)
	var h := taille * 0.5
	# faces : normale, axe u (le long de la façade), axe v (vertical)
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
	]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var tu: Vector3 = f[1]
		var tv: Vector3 = f[2]
		var cf := centre + n * (h * n.abs()).length()
		var du := tu * (h * tu.abs()).length()
		var dv := tv * (h * tv.abs()).length()
		var lu := du.length() * 2.0
		var lv := dv.length() * 2.0
		var nb := maxi(1, floori((lu - 1.4) / pas))
		var utile := nb * pas
		var decalage := (lu - utile) * 0.5
		var p := [cf - du - dv, cf + du - dv, cf + du + dv, cf - du + dv]
		var uv := [Vector2(-decalage, lv), Vector2(lu - decalage, lv), Vector2(lu - decalage, 0), Vector2(-decalage, 0)]
		for i: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(c)
			st.set_normal(n)
			st.set_uv(uv[i])
			st.set_uv2(Vector2(code, utile if _cote_porte == null or _cote_porte == n else -utile))      # négatif : mur sans porte
			st.add_vertex(p[i])


## Volume dont la façade avant est ouverte au rez-de-chaussée sur `hall` mètres de large, HallVitre.HAUT de haut et
## HallVitre.PROFONDEUR de profond : corps arrière, deux jambages, étage au-dessus.
func _boite_ouverte(o: Dictionary, teinte: Color, hh: float, style: int, pas: float, fenetres: int) -> void:
	var n := _normale(o.devant)
	var t := Vector3(absf(n.z), 0, absf(n.x))
	var c := Vector3(o.x, 0, o.z)
	var long: float = Vector3(o.w, 0, o.d).dot(t)
	var prof: float = Vector3(o.w, 0, o.d).dot(n.abs())
	var ouvert: float = o.hall
	var ph := HallVitre.PROFONDEUR
	var hb := HallVitre.HAUT
	var pose := func(u: float, l: float, v: float, p: float, y0: float, y1: float) -> void:
		boite(c + t * u + n * v + Vector3(0, (y0 + y1) * 0.5, 0), t * l + n.abs() * p + Vector3(0, y1 - y0, 0), teinte, hh, style, false, pas, fenetres)
	pose.call(0.0, long, -ph * 0.5, prof - ph, 0.0, hh)
	var jamb := (long - ouvert) * 0.5
	for s: float in [-1.0, 1.0]:
		pose.call(s * (ouvert + jamb) * 0.5, jamb, (prof - ph) * 0.5, ph, 0.0, hb)
	# l'étage d'un seul tenant : ses fenêtres tombent en face de leurs appuis (_reliefs)
	pose.call(0.0, long, (prof - ph) * 0.5, ph, hb, hh)


## Détail en relief, couleur unie (corniche, socle, auvent, cadre de porte, bandeau) ; `lumineux` : éclairé la nuit.
func uni(centre: Vector3, taille: Vector3, couleur: Color, lumineux: bool = false) -> void:
	boite(centre, taille, couleur, 100.0, UNI, lumineux)


## Toit à deux pans (js/45b : gable) : faîtage le long de x si `faitage_x`, pignons triangulaires.
func toit_deux_pans(cx: float, cz: float, w: float, d: float, hh: float, faitage_x: bool, teinte_toit: Color, teinte_mur: Color, rh: float = -1.0) -> void:
	var st := _st(_toits, cx, cz)
	var a := w if faitage_x else d       # longueur le long du faîtage
	var b := d if faitage_x else w       # largeur en travers
	var debord := DEBORD
	if rh < 0.0:
		rh = minf(a, b) * 0.3
	var hb := b * 0.5 + debord
	var ww := a * 0.5 + debord
	var P := func(u: float, y: float, v: float) -> Vector3:
		return Vector3(cx + u, y, cz + v) if faitage_x else Vector3(cx + v, y, cz + u)
	for s: float in [-1.0, 1.0]:
		var q := [P.call(-ww, hh - 0.12, s * hb), P.call(ww, hh - 0.12, s * hb), P.call(ww, hh + rh, 0.0), P.call(-ww, hh + rh, 0.0)]
		var n := ((q[1] - q[0]) as Vector3).cross((q[3] - q[0]) as Vector3).normalized()
		if n.y < 0.0:
			n = -n
		var pente := Vector2(hb, rh).length()
		var uv := [Vector2(0, pente), Vector2(a + 2 * debord, pente), Vector2(a + 2 * debord, 0), Vector2(0, 0)]
		var ordre: Array = [0, 2, 1, 0, 3, 2]
		if ((q[1] - q[0]) as Vector3).cross((q[2] - q[0]) as Vector3).dot(n) < 0.0:
			ordre = [0, 1, 2, 0, 2, 3]
		for i: int in ordre:
			st.set_color(teinte_toit)
			st.set_normal(n)
			st.set_uv(uv[i] * 0.5)
			st.add_vertex(q[i])
	# pignons (dans le matériau des façades, couleur unie du mur)
	var hpig := rh * (b * 0.5) / hb
	for s: float in [-1.0, 1.0]:
		var p0: Vector3 = P.call(s * a * 0.5, hh, -b * 0.5)
		var p1: Vector3 = P.call(s * a * 0.5, hh, b * 0.5)
		var p2: Vector3 = P.call(s * a * 0.5, hh + hpig, 0.0)
		var n: Vector3 = (Vector3(s, 0, 0) if faitage_x else Vector3(0, 0, s))
		var stm := _st(_murs, cx, cz)
		var c := teinte_mur
		c.a = 1.0
		# face avant : sens horaire vu de l'extérieur (produit vectoriel opposé à la normale), comme Outils3D.st_boite
		var tri := [p0, p2, p1] if ((p1 - p0).cross(p2 - p0)).dot(n) > 0.0 else [p0, p1, p2]
		for p: Vector3 in tri:
			stm.set_color(c)
			stm.set_normal(n)
			stm.set_uv(Vector2.ZERO)
			stm.set_uv2(Vector2(UNI * 10, 1.0))
			stm.add_vertex(p)
	# faîtage
	var rg := Vector3(a + debord * 2.0 + 0.1, 0.16, 0.3) if faitage_x else Vector3(0.3, 0.16, a + debord * 2.0 + 0.1)
	uni(Vector3(cx, hh + rh + 0.04, cz), rg, teinte_toit * 0.75)


## Bâtiment complet (js/45b : building) : murs, socle, corniche, acrotère ou toit à deux pans, porte et auvent.
## o : {x, z, w, d, H, devant ("N", "S", "E", "W"), style, teinte, boutique, commerces ("ville", ou une clé de Devantures.LIEUX : noms sur les devantures), fenetres, toit ("plat" ou "pans"), teinte_toit, rh, pas}
## Les couleurs de `o` sont en sRGB (celles du web) ; les sommets les portent en linéaire.
func batiment(options: Dictionary, souffler := Callable()) -> void:
	var o := options.duplicate()
	for cle: String in o:
		if o[cle] is Color:
			o[cle] = (o[cle] as Color).srgb_to_linear()
	var cx := float(o.x)
	var cz := float(o.z)
	var w := float(o.w)
	var d := float(o.d)
	var hh := float(o.H)
	var style := int(o.get("style", ENDUIT))
	var teinte: Color = o.get("teinte", Color(0.9, 0.86, 0.78))
	var boutique := bool(o.get("boutique", false))
	# fenêtres : un type par immeuble, sauf si le lieu impose son pas
	var fenetres := 0
	if not o.has("pas") and style != BETON and style != BUREAUX:
		fenetres = int(o.get("fenetres", posmod(roundi(cx * 0.37) + roundi(cz * 0.53) * 3 + roundi(w * 10.0), 4)))
	var pas := float(o.get("pas", 5.0 if style == BETON else float(FENETRES[fenetres][3])))
	if o.has("devant"):
		_cote_porte = Vector3.ZERO if o.has("hall") else _normale(o.devant)
		var n := _normale(o.devant)
		var emprise := Rect2(cx - w * 0.5, cz - d * 0.5, w, d)
		devants.append(emprise.merge(Rect2(emprise.position + Vector2(n.x, n.z) * 2.0, emprise.size)))
	if o.has("hall"):
		_boite_ouverte(o, teinte, hh, style, pas, fenetres)
	else:
		boite(Vector3(cx, hh * 0.5, cz), Vector3(w, hh, d), teinte, hh, style, boutique, pas, fenetres)
	_cote_porte = null
	await _reliefs(o, cx, cz, w, d, hh, style, boutique, pas, teinte, fenetres, souffler)
	if souffler.is_valid() and not await souffler.call():
		return
	# socle et corniche en relief
	if not o.has("hall"):
		uni(Vector3(cx, 0.3, cz), Vector3(w + 0.14, 0.6, d + 0.14), o.get("socle", Color(0.55, 0.54, 0.52)))
	var corniche: Color = o.get("corniche", Color(0.86, 0.84, 0.8))
	if o.get("toit", "plat") == "pans":
		uni(Vector3(cx, hh - 0.11, cz), Vector3(w + 0.3, 0.22, d + 0.3), corniche)
		toit_deux_pans(cx, cz, w, d, hh, bool(o.get("faitage_x", w >= d)), o.get("teinte_toit", Color(0.47, 0.11, 0.06)), teinte, float(o.get("rh", -1.0)))
	else:
		var ac: Color = o.get("acrotere", teinte * 0.9)
		for s: float in [-1.0, 1.0]:
			uni(Vector3(cx, hh + 0.25, cz + s * (d * 0.5 - 0.02)), Vector3(w + 0.2, 0.5, 0.24), ac)
			uni(Vector3(cx + s * (w * 0.5 - 0.02), hh + 0.25, cz), Vector3(0.24, 0.5, d - 0.2), ac)
		uni(Vector3(cx, hh + 0.53, cz), Vector3(w + 0.34, 0.07, d + 0.34), corniche)
	# porte : encadrement et auvent sur la façade avant (les vitrines ont leur propre devanture)
	if o.has("devant") and not boutique and bool(o.get("porte", true)):
		var n := _normale(o.devant)
		var f := Vector3(cx, 0, cz) + n * (absf(n.x) * w * 0.5 + absf(n.z) * d * 0.5)
		var t := Vector3(absf(n.z), 0, absf(n.x))
		var porte: Color = o.get("couleur_porte", Color(0.3, 0.22, 0.16))
		uni(f + n * 0.05 + Vector3(0, 1.2, 0), t * 1.5 + Vector3(0, 2.4, 0) + n.abs() * 0.1, porte)
		uni(f + n * 0.06 + Vector3(0, 2.5, 0), t * 1.8 + Vector3(0, 0.16, 0) + n.abs() * 0.14, Color(0.85, 0.84, 0.8))
		uni(f + n * 0.5 + Vector3(0, 2.75, 0), t * 2.2 + Vector3(0, 0.1, 0) + n.abs() * 1.0, o.get("auvent", Color(0.3, 0.32, 0.34)))
		uni(f + n * 0.3 + Vector3(0, 0.08, 0), t * 2.0 + Vector3(0, 0.16, 0) + n.abs() * 0.6, Color(0.7, 0.69, 0.66))
	elif o.has("devant") and boutique:
		# devantures : piliers, vitrines, bandeau, store et nom de chaque commerce
		var n := _normale(o.devant)
		var f := Vector3(cx, 0, cz) + n * (absf(n.x) * w * 0.5 + absf(n.z) * d * 0.5)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(absf(cx * 31.0 + cz * 17.0))
		devantures.poser(self, f, n, w if absf(n.z) > 0.5 else d, str(o.get("commerces", "")), o.get("auvent", Color(0.55, 0.16, 0.12)), rng)


## Reliefs de façade (js/45b : winRow sill/lintel/shut, balcony, roofFlat clutter) : appuis et linteaux des fenêtres de la
## façade sur rue, bandeau au-dessus du rez-de-chaussée, balcons, édicules et climatiseurs sur les toits-terrasses.
## Les positions des fenêtres sont celles que dessine facade.gdshader (pas, rangées centrées, étages de 3,1 m).
func _reliefs(o: Dictionary, cx: float, cz: float, w: float, d: float, hh: float, style: int, boutique: bool, pas: float, teinte: Color, fenetres: int, souffler: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(cx * 13.0 + cz * 7.0 + hh * 3.0))
	var pierre := Color(0.87, 0.86, 0.82)
	if o.has("devant") and style != BUREAUX and style != BETON and style != UNI:
		var n := _normale(o.devant)
		var t := Vector3(absf(n.z), 0, absf(n.x))
		var long := w if absf(n.z) > 0.5 else d
		var f := Vector3(cx, 0, cz) + n * (absf(n.x) * w * 0.5 + absf(n.z) * d * 0.5)
		var nb := maxi(1, floori((long - 1.4) / pas))
		var y0 := 3.9 if boutique else 0.0
		var forme: Array = FENETRES[fenetres]
		var lf := 2.0 * float(forme[0]) * pas
		# chaînes d'angle claires et descente d'eau pluviale
		if style != PIERRE and rng.randf() < 0.45:
			for s: float in [-1.0, 1.0]:
				uni(f + t * s * (long * 0.5 - 0.2) + n * 0.03 + Vector3(0, (hh + y0) * 0.5, 0), t * 0.44 + Vector3(0, hh - y0 - 0.4, 0) + n.abs() * 0.08, pierre * 0.95)
		uni(f + t * (long * 0.5 - 0.55) * (1.0 if rng.randf() < 0.5 else -1.0) + n * 0.12 + Vector3(0, (hh + y0) * 0.5, 0), t * 0.09 + Vector3(0, hh - y0 - 0.3, 0) + n.abs() * 0.09, Color(0.42, 0.43, 0.44))
		# bandeau entre le rez-de-chaussée et les étages
		uni(f + n * 0.06 + Vector3(0, (3.9 if boutique else 3.1) + 0.06, 0), t * (long + 0.1) + Vector3(0, 0.14, 0) + n.abs() * 0.12, teinte * 0.86)
		var balcons := hh > 6.5 and rng.randf() < 0.6
		var etage := 0
		while true:
			var bas := y0 + etage * 3.1 + float(forme[1]) * 3.1
			var haut := y0 + etage * 3.1 + float(forme[2]) * 3.1
			if haut > hh - 0.7:
				break
			var milieux: Array[float] = []
			if o.has("hall") and bas < HallVitre.HAUT:
				# de chaque côté du vitrage, le mur a ses propres fenêtres, centrées sur lui (_boite_ouverte)
				var jamb := (long - float(o.hall)) * 0.5
				var nbj := maxi(1, floori((jamb - 1.4) / pas))
				for s: float in [-1.0, 1.0]:
					for k in nbj:
						milieux.append(s * (float(o.hall) + jamb) * 0.5 - nbj * pas * 0.5 + (k + 0.5) * pas)
			else:
				for k in nb:
					milieux.append(-nb * pas * 0.5 + (k + 0.5) * pas)
			for k in milieux.size():
				if souffler.is_valid() and not await souffler.call():
					return
				var u := milieux[k]
				if not boutique and etage == 0 and absf(u) < 0.9:
					continue   # porte d'entrée
				var c := f + t * u
				var ferme := not boutique and etage == 0 and bool(o.get("porte", true))
				var pose := func(large: float, y: float, haut_piece: float, sortie: float, teinte_piece: Color) -> void:
					# à côté de la porte d'entrée, l'appui et le linteau s'arrêtent à son encadrement
					var g := u - large * 0.5
					var dr := u + large * 0.5
					if ferme and u > 0.0:
						g = maxf(g, DEMI_PORTE)
					elif ferme:
						dr = minf(dr, -DEMI_PORTE)
					if dr - g > 0.1:
						uni(f + t * (g + dr) * 0.5 + n * sortie * 0.5 + Vector3(0, y, 0), t * (dr - g) + Vector3(0, haut_piece, 0) + n.abs() * sortie, teinte_piece)
				pose.call(lf + 0.3, bas - 0.05, 0.09, 0.26, pierre)
				if style != BRIQUE:
					pose.call(lf + 0.2, haut + 0.07, 0.12, 0.1, pierre * 0.96)
				else:
					pose.call(lf + 0.16, haut + 0.06, 0.12, 0.08, Color(0.55, 0.3, 0.24))
				# garde-corps des portes-fenêtres
				var balcon := balcons and etage >= 1 and k % 2 == 1
				if fenetres == 1 and (etage > 0 or boutique) and not balcon:
					var noir := Color(0.03, 0.03, 0.035)
					uni(c + n * 0.12 + Vector3(0, bas + 0.95, 0), t * (lf + 0.1) + Vector3(0, 0.05, 0) + n.abs() * 0.05, noir)
					uni(c + n * 0.12 + Vector3(0, bas + 0.12, 0), t * (lf + 0.1) + Vector3(0, 0.04, 0) + n.abs() * 0.04, noir)
					for b in 5:
						uni(c + n * 0.12 + t * (b - 2) * lf * 0.24 + Vector3(0, bas + 0.52, 0), t * 0.03 + Vector3(0, 0.84, 0) + n.abs() * 0.03, noir)
				# balcons aux étages, une fenêtre sur deux
				if balcons and etage >= 1 and k % 2 == 1:
					uni(c + n * 0.5 + Vector3(0, bas - 0.12, 0), t * (lf + 0.5) + Vector3(0, 0.12, 0) + n.abs() * 0.95, pierre * 0.9)
					var fer := Color(0.16, 0.17, 0.18)
					uni(c + n * 0.95 + Vector3(0, bas + 0.45, 0), t * (lf + 0.5) + Vector3(0, 0.05, 0) + n.abs() * 0.05, fer)
					uni(c + n * 0.95 + Vector3(0, bas + 0.2, 0), t * (lf + 0.46) + Vector3(0, 0.42, 0) + n.abs() * 0.02, fer * 1.4)
					for sgn: float in [-1.0, 1.0]:
						uni(c + n * 0.52 + t * sgn * (lf * 0.5 + 0.24) + Vector3(0, bas + 0.25, 0), t * 0.04 + Vector3(0, 0.5, 0) + n.abs() * 0.9, fer)
			etage += 1
	# toit-terrasse : édicule d'escalier, climatiseurs, conduits (js/45b : roofFlat clutter)
	if o.get("toit", "plat") != "pans" and w > 6.0 and d > 6.0:
		for i in rng.randi_range(1, 3):
			var ux := (rng.randf() - 0.5) * (w - 4.0)
			var uz := (rng.randf() - 0.5) * (d - 4.0)
			var p := Vector3(cx + ux, hh, cz + uz)
			if rng.randf() < 0.5:
				uni(p + Vector3(0, 0.35, 0), Vector3(1.1, 0.7, 0.9), Color(0.72, 0.74, 0.75))
				uni(p + Vector3(0, 0.72, 0), Vector3(0.7, 0.05, 0.7), Color(0.33, 0.35, 0.37))
			else:
				uni(p + Vector3(0, 1.1, 0), Vector3(2.2, 2.2, 2.0), teinte * 0.85)
				uni(p + Vector3(0, 2.25, 0), Vector3(2.4, 0.1, 2.2), Color(0.45, 0.46, 0.48))
		if rng.randf() < 0.5:
			uni(Vector3(cx + (rng.randf() - 0.5) * w * 0.5, hh + 1.2, cz), Vector3(0.12, 2.4, 0.12), Color(0.2, 0.21, 0.23))


static func _normale(cote: String) -> Vector3:
	match cote:
		"N":
			return Vector3(0, 0, -1)
		"S":
			return Vector3(0, 0, 1)
		"W":
			return Vector3(-1, 0, 0)
	return Vector3(1, 0, 0)


## Ajoute les maillages (un par quartier et par matériau) sous `parent` ; renvoie le nombre de maillages.
func terminer(parent: Node3D) -> int:
	var liste := a_poser()
	for g in liste:
		poser(parent, g)
	return liste.size()


## Groupes à poser un par un (constructions des régions, étalées sur plusieurs images) : [nom, SurfaceTool, matériau].
func a_poser() -> Array:
	var liste: Array = []
	for cle: Vector2i in _murs:
		liste.append(["Facades_%d_%d" % [cle.x, cle.y], _murs[cle], materiau_facade])
	for cle: Vector2i in _toits:
		liste.append(["Toits_%d_%d" % [cle.x, cle.y], _toits[cle], materiau_tuiles])
	for cle: Vector2i in _pleins:
		liste.append(["Cachant_%d_%d" % [cle.x, cle.y], _pleins[cle], null])
	_murs.clear()
	_toits.clear()
	_pleins.clear()
	return liste


func poser(parent: Node3D, groupe: Array) -> void:
	if groupe[1] is Array:
		var c := Cachant.new(groupe[1])
		c.name = groupe[0]
		parent.add_child(c)
		return
	var mi := MeshInstance3D.new()
	mi.name = groupe[0]
	mi.mesh = (groupe[1] as SurfaceTool).commit()
	mi.material_override = groupe[2]
	parent.add_child(mi)


## Petite texture de tuiles mécaniques (rangs ondulés), générée en code.
static func _texture_tuiles() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for y in n:
		for x in n:
			var rang := y / 16
			var fy := float(y % 16) / 16.0
			var fx := fmod(float(x) / 10.67 + (0.5 if rang % 2 == 1 else 0.0), 1.0)
			var v := 0.78 + 0.12 * sin(fx * PI) - 0.25 * fy + rng.randf() * 0.06
			if fy > 0.88:
				v *= 0.55
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
