class_name RenduTuning
extends RefCounted
## Dessine une configuration de personnalisation (ReglesTuning) sur une Carrosserie (js/58 §3 : MWTUNE.apply et clear).
## `appliquer` remet d'abord la voiture d'origine : on peut l'appeler à chaque aperçu. Rien n'est gardé en statique ici, sauf
## des maillages (roues et kits déjà calculés).

const NOM := "Personnalisation"
## Dessin de jante du catalogue → RouesVoiture.JANTES.
const STYLES := {"etoile5": "etoile5", "multi10": "multi10", "turbine": "turbine", "grille": "grille", "rally": "rally", "concave": "concave"}
const MAX_MAILLAGES := 60

static var _maillages := {}


static func _memo(cle: String, fabrique: Callable) -> ArrayMesh:
	if not _maillages.has(cle):
		if _maillages.size() >= MAX_MAILLAGES:
			_maillages.clear()
		_maillages[cle] = fabrique.call()
	return _maillages[cle]


static func couleur(c: int) -> Color:
	return Color.hex((c << 8) | 0xff)


## Remet la voiture dans son état d'origine.
static func retirer(c: Carrosserie) -> void:
	for n in c.find_children(NOM, "Node3D", true, false):
		n.get_parent().remove_child(n)
		n.queue_free()
	c.regler_peintures(MateriauxVoiture.peinture(c.couleur), null)
	var s: Dictionary = c.modele.surfaces
	if s.has("verre"):
		c.caisse.set_surface_override_material(s.verre, null)
	if s.has("toit"):
		c.caisse.set_surface_override_material(s.toit, null)
	MateriauxVoiture.regler_feux(c.mat_phares, false)
	MateriauxVoiture.regler_feux(c.mat_feux, true)
	for p in c.phares:
		p.light_color = Color(1.0, 0.96, 0.86)
	c.regler_hauteur(0.0)
	var hubs := ["hubFL", "hubFR", "hubRL", "hubRR"]
	for i in 4:
		c.roues[i].position = c.ancres[hubs[i]]
		var r: Dictionary = c.modele.roues.av if i < 2 else c.modele.roues.ar
		var roue := _maille(c.jantes[i], "Roue")
		if roue:
			roue.mesh = r.roue
			roue.set_surface_override_material(1, null)
		var loin := _maille(c.jantes[i], "RoueLointaine")
		if loin:
			loin.set_surface_override_material(1, null)
		var disque := _maille(c.freins[i], "Disque")
		if disque:
			disque.mesh = r.frein
			for k in disque.get_surface_override_material_count():
				disque.set_surface_override_material(k, null)


static func _maille(parent: Node, nom: String) -> MeshInstance3D:
	return parent.find_child(nom, true, false) as MeshInstance3D


static func appliquer(c: Carrosserie, cfg: Dictionary) -> void:
	if c == null or c.modele.is_empty():
		return
	retirer(c)
	if ReglesTuning.est_origine(cfg):
		return
	var fx := ReglesTuning.effets(cfg)
	var corps := c.suspendu.get_node("Modele") as Node3D
	c.regler_hauteur(fx.gc / 100.0)
	var mat_corps := _peinture(c, cfg, fx)
	_vitres_et_feux(c, cfg, fx)
	_roues(c, cfg, fx)
	_kits(c, corps, cfg, fx, mat_corps)


# ═══════════ Peinture, films, carbone ═══════════

## Peint la caisse et le capot ; renvoie la matière des pièces ajoutées de la couleur de la caisse.
static func _peinture(c: Carrosserie, cfg: Dictionary, fx: Dictionary) -> ShaderMaterial:
	var S: FormeCaisse = c.modele.S
	var teinte := c.couleur
	var fin := ""
	if cfg.paint:
		teinte = couleur(cfg.paint.c)
		fin = cfg.paint.f
	var film := str(cfg.wrap.t) if cfg.wrap else ""
	if film == "satin":
		teinte = couleur(cfg.wrap.c)
		fin = "satin"
	elif film == "chrome":
		teinte = Color(0.84, 0.855, 0.88)
		fin = "chrome"
	var base := MateriauxVoiture.peinture(teinte, fin)
	var carbone_capot: bool = film == "carbone" or cfg.p.get("hood", "") == "hd1" or cfg.p.get("light", "") == "lt3"
	var bicolore: bool = cfg.paint and cfg.paint.c2 != null and film != "chrome" and film != "satin"
	if film in ["", "satin", "chrome"] and not carbone_capot and not bicolore:
		c.regler_peintures(base, base)
		return base
	var mc := base.duplicate() as ShaderMaterial
	var mk := base.duplicate() as ShaderMaterial
	if bicolore or film == "carbone":
		# toit : tout ce qui est au-dessus de la ceinture, entre la lunette et le pare-brise (montants compris)
		mc.set_shader_parameter("toit_mode", 2 if film == "carbone" else 1)
		mc.set_shader_parameter("toit_zone", Vector4(S.zc + 0.01, S.zrb - 0.005, S.ybw_z(S.zS) + 0.004, S.ybw_z(S.zE) + 0.004))
		if bicolore:
			mc.set_shader_parameter("toit_teinte", MateriauxVoiture.adoucir(couleur(cfg.paint.c2)))
		if c.modele.surfaces.has("toit"):
			var mt := MateriauxVoiture.peinture(couleur(cfg.paint.c2) if bicolore else Color(0.05, 0.05, 0.055), "brillant").duplicate() as ShaderMaterial
			mt.set_shader_parameter("tout_carbone", film == "carbone")
			c.caisse.set_surface_override_material(c.modele.surfaces.toit, mt)
	if film == "bandes":
		for m: ShaderMaterial in [mc, mk]:
			m.set_shader_parameter("bandes", true)
			m.set_shader_parameter("bandes_teinte", MateriauxVoiture.adoucir(couleur(cfg.wrap.c)))
	mk.set_shader_parameter("tout_carbone", carbone_capot)
	c.regler_peintures(mc, mk)
	return base


static func matiere_carbone() -> ShaderMaterial:
	var m := MateriauxVoiture.peinture(Color(0.05, 0.05, 0.055), "brillant").duplicate() as ShaderMaterial
	m.set_shader_parameter("tout_carbone", true)
	return m


# ═══════════ Vitres et feux ═══════════

static func _vitres_et_feux(c: Carrosserie, cfg: Dictionary, fx: Dictionary) -> void:
	var s: Dictionary = c.modele.surfaces
	if cfg.p.has("tint") and s.has("verre"):
		var t: float = fx.tint   # part de lumière qui passe
		c.caisse.set_surface_override_material(s.verre, MateriauxVoiture.vitre(Color(0.012, 0.014, 0.018, clampf(1.0 - t * 0.62, 0.7, 0.965))))
	match str(cfg.p.get("hlights", "")):
		"hl1":   # xénon
			c.mat_phares.emission = Color(0.72, 0.84, 1.0)
			c.mat_phares.albedo_color = Color(0.8, 0.88, 1.0)
			for p in c.phares:
				p.light_color = Color(0.82, 0.9, 1.0)
		"hl2":
			c.mat_phares.emission = Color(0.9, 0.95, 1.0)
			for p in c.phares:
				p.light_color = Color(0.93, 0.96, 1.0)
	if cfg.p.get("tlights", "") == "tl1":
		c.mat_feux.albedo_color = Color(0.09, 0.012, 0.016)


# ═══════════ Roues et freins ═══════════

static func _roues(c: Carrosserie, cfg: Dictionary, fx: Dictionary) -> void:
	var car: Dictionary = c.modele.car
	var S: FormeCaisse = c.modele.S
	var frein := str(cfg.p.get("brakes", ""))
	for i in 4:
		var avant := i < 2
		var pneu: Dictionary = S.tF if avant else S.tR
		if fx.wide > 0.0:
			c.roues[i].position.x += signf(c.roues[i].position.x) * fx.wide
		var rim_r: float = pneu.rimR
		if cfg.wheels:
			# le pneu garde son diamètre extérieur : flanc plus bas avec une grande jante ; l'arrière garde son écart de taille
			var pouces := float(cfg.wheels.i) + (float(pneu.rim) - float(S.tF.rim) if not avant else 0.0)
			rim_r = minf(pouces * 0.0254 / 2.0, float(pneu.rt) - 0.036)
			var t := {"w": pneu.w, "a": "%s de %s" % [pneu.a, pneu.rim], "rim": pouces, "rimR": rim_r, "rt": pneu.rt}
			var nn := int((c.modele.roues.av if avant else c.modele.roues.ar).nn)
			var style: String = STYLES.get(cfg.wheels.m, "etoile5")
			var cle := "roue|%s|%s|%s|%s|%d" % [t.w, t.a, pouces, style, nn]
			var mat := MateriauxVoiture.jante_teintee(couleur(cfg.wheels.c))
			var roue := _maille(c.jantes[i], "Roue")
			roue.mesh = _memo(cle, func() -> ArrayMesh:
				var g := RouesVoiture.roue(t, style, nn, 40)
				var m := ArrayMesh.new()
				(g.pneu as GeoVoiture).vers_surface(m, MateriauxVoiture.pneu(), "pneu")
				(g.jante as GeoVoiture).vers_surface(m, MateriauxVoiture.jante("alu"), "jante")
				return m)
			roue.set_surface_override_material(1, mat)
			_maille(c.jantes[i], "RoueLointaine").set_surface_override_material(1, mat)
		var disque := _maille(c.freins[i], "Disque")
		if frein == "" or disque == null:
			continue
		if frein == "brk2":
			# disques ventilés de très grand diamètre (dans la limite de la jante)
			var fr := car.duplicate()
			var d_max := (rim_r - 0.035) * 2000.0
			var d := minf(d_max, maxf(330.0, float(car.get("brk", {}).get("fd", 280)) * 1.2))
			fr.brk = {"f": "vent", "fd": d, "r": "vent", "rd": minf(d_max, d * 0.94)}
			disque.mesh = _memo("frein|%d|%s" % [int(fr.brk.fd if avant else fr.brk.rd), car.get("cat", "")], func() -> ArrayMesh:
				var g := RouesVoiture.frein(fr, avant)
				var m := ArrayMesh.new()
				(g.disque as GeoVoiture).vers_surface(m, MateriauxVoiture.disque(false), "disque")
				(g.etrier as GeoVoiture).vers_surface(m, MateriauxVoiture.etrier("sport"), "etrier")
				return m)
		if disque.mesh.get_surface_count() > 1:
			disque.set_surface_override_material(1, MateriauxVoiture.uni(Color(0.95, 0.72, 0.04) if frein == "brk2" else Color(0.72, 0.09, 0.08), 0.35, 0.2))


# ═══════════ Pièces ajoutées à la caisse ═══════════

static func _kits(c: Carrosserie, corps: Node3D, cfg: Dictionary, fx: Dictionary, mat_corps: ShaderMaterial) -> void:
	var S: FormeCaisse = c.modele.S
	var p: Dictionary = cfg.p
	var groupe := Node3D.new()
	groupe.name = NOM
	corps.add_child(groupe)
	var mats := {"corps": mat_corps, "carbone": matiere_carbone(), "noir": MateriauxVoiture.uni(Color(0.04, 0.041, 0.045), 0.55),
		"metal": _metal(str(p.get("tips", ""))), "blanc": _diode(Color(0.92, 0.96, 1.0)), "rouge": _diode(Color(1.0, 0.05, 0.03))}
	# les pièces d'une même matière font un seul maillage : quatre appels de rendu au plus pour un kit complet
	var choix := {}
	for sl: String in ["spoiler", "front", "skirt", "rear", "arch", "hlights", "tlights"]:
		if p.has(sl):
			choix[sl] = p[sl]
	if not choix.is_empty():
		var o := PiecesTuning.sorties()
		if p.has("spoiler"):
			PiecesTuning.aileron(S, p.spoiler, o)
		if p.has("front"):
			PiecesTuning.bouclier_avant(S, p.front, o)
		if p.has("skirt"):
			PiecesTuning.jupes(S, p.skirt, o)
		if p.has("rear"):
			PiecesTuning.diffuseur(S, p.rear, o, PiecesTuning.haut_d_insert(c.modele))
		if p.has("arch"):
			PiecesTuning.ailes(S, p.arch, fx.wide, o, PiecesTuning.boites_de_feux(c.modele))
		if p.get("hlights", "") == "hl2":
			PiecesTuning.diodes_avant(S, c.modele.phare, o, PiecesTuning.boite_du_phare(c.modele))
		if p.get("tlights", "") == "tl2":
			PiecesTuning.diodes_arriere(S, o, PiecesTuning.boites_de_feux(c.modele))
		_instance(groupe, o, mats, "Kit")
	if p.has("tips"):      # à part : ils partent avec la ligne d'échappement (Carrosserie.montrer_sortie)
		var o := PiecesTuning.sorties()
		PiecesTuning.embouts(S, p.tips, o)
		_instance(groupe, o, mats, "Embouts")
	if p.has("hood"):
		var o := PiecesTuning.sorties()
		PiecesTuning.ouies(S, o)
		var g := Node3D.new()
		g.name = NOM
		g.position = -(c.modele.capot_pivot as Vector3)
		c.capot.add_child(g)
		_instance(g, o, mats, "Ouies")
	if p.has("neon"):
		_neon(c, couleur(int(cfg.neon)))


static func _instance(parent: Node3D, o: Dictionary, mats: Dictionary, nom: String) -> void:
	var mesh := ArrayMesh.new()
	for k: String in o:
		var g := GeoVoiture.fusionner(o[k])
		if g.nb_sommets() > 0:
			g.vers_surface(mesh, mats[k], k)
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = mesh
	mi.visibility_range_end = 70.0
	parent.add_child(mi)


static func _metal(id: String) -> StandardMaterial3D:
	match id:
		"tp3":
			return MateriauxVoiture.uni(Color(0.42, 0.44, 0.78), 0.18, 0.95)   # titane bleui
		"tp4":
			return MateriauxVoiture.uni(Color(0.05, 0.05, 0.055), 0.3, 0.7)
	return MateriauxVoiture.chrome()


static func _diode(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 1.6
	return m


## Éclairage de plancher : halo au sol (additif) et une petite lumière sans ombre, sous la voiture.
static func _neon(c: Carrosserie, teinte: Color) -> void:
	var g := Node3D.new()
	g.name = NOM
	c.add_child(g)
	var deg := Gradient.new()
	deg.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	deg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.55, 0.55, 0.55, 1), Color(0, 0, 0, 1)])
	var tex := GradientTexture2D.new()
	tex.gradient = deg
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = teinte * 0.8
	var plan := PlaneMesh.new()
	plan.size = Vector2(c.W * 1.5, c.L * 1.2)
	var mi := MeshInstance3D.new()
	mi.name = "Halo"
	mi.mesh = plan
	mi.material_override = m
	mi.position.y = 0.02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = teinte
	l.omni_range = 2.6
	l.light_energy = 1.4
	l.position.y = 0.14
	g.add_child(l)
