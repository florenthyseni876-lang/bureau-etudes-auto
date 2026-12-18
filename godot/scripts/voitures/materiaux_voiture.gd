class_name MateriauxVoiture
extends RefCounted
## Matériaux partagés des voitures (un exemplaire par matière, et un par couleur de peinture). Les feux (phares, feux
## arrière) changent d'intensité voiture par voiture : `feux(…)` en rend un exemplaire propre à chaque voiture.

static var _cache := {}


static func _mat(cle: String, fabrique: Callable) -> StandardMaterial3D:
	if not _cache.has(cle):
		_cache[cle] = fabrique.call()
	return _cache[cle]


## Peinture métallisée vernie (couleur adoucie au-delà de 87 % comme softPaint de js/44 : pas de blanc brûlé).
static func peinture(c: Color) -> StandardMaterial3D:
	return _mat("p" + c.to_html(false), func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		var mx := maxf(c.r, maxf(c.g, c.b))
		m.albedo_color = c * (0.87 / mx) if mx > 0.87 else c
		m.albedo_color.a = 1.0
		m.metallic = 0.35
		m.roughness = 0.4
		m.clearcoat_enabled = true
		m.clearcoat = 0.55
		m.clearcoat_roughness = 0.12
		return m)


## Plastiques sombres et garnitures (couleurs par sommet : noir mat des joints, gris anthracite des boucliers).
static func garniture() -> StandardMaterial3D:
	return _mat("garniture", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.62
		return m)


static func chrome() -> StandardMaterial3D:
	return _mat("chrome", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.78, 0.8, 0.83)
		m.metallic = 1.0
		m.roughness = 0.14
		return m)


static func verre() -> StandardMaterial3D:
	return _mat("verre", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.03, 0.045, 0.06, 0.62)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.6
		m.roughness = 0.04
		return m)


## Verre des optiques (par-dessus les réflecteurs) : plus clair et plus transparent.
static func verre_optique() -> StandardMaterial3D:
	return _mat("verre_optique", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.8, 0.85, 0.22)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic = 0.2
		m.roughness = 0.03
		return m)


static func miroir() -> StandardMaterial3D:
	return _mat("miroir", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.33, 0.36)
		m.metallic = 0.8
		m.roughness = 0.12
		return m)


static func orange() -> StandardMaterial3D:
	return _mat("orange", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.85, 0.5, 0.06)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.6, 0.0)
		m.emission_energy_multiplier = 0.15
		m.roughness = 0.2
		return m)


## Phares (blancs) ou feux arrière (rouges), propres à une voiture (leur intensité suit les phares et le freinage).
static func feux(arriere: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if arriere:
		m.albedo_color = Color(0.6, 0.05, 0.06)
		m.emission = Color(1.0, 0.08, 0.05)
		m.emission_energy_multiplier = 0.15
	else:
		m.albedo_color = Color(0.9, 0.92, 0.95)
		m.emission = Color(1.0, 0.96, 0.85)
		m.emission_energy_multiplier = 0.06
	m.emission_enabled = true
	m.roughness = 0.15
	return m


static func dessous_capot() -> StandardMaterial3D:
	return _mat("dessous_capot", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.29, 0.31, 0.34)
		m.roughness = 0.85
		return m)


static func pneu() -> StandardMaterial3D:
	return _mat("pneu", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.045, 0.045, 0.05)
		m.roughness = 0.88
		return m)


## Jante : « steel » (tôle peinte), « graph » (graphite), sinon aluminium.
static func jante(genre: String) -> StandardMaterial3D:
	return _mat("jante" + genre, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if genre == "steel":
			m.albedo_color = Color(0.55, 0.57, 0.6)
			m.metallic = 0.6
			m.roughness = 0.4
		elif genre == "graph":
			m.albedo_color = Color(0.25, 0.26, 0.28)
			m.metallic = 0.8
			m.roughness = 0.3
		else:
			m.albedo_color = Color(0.72, 0.74, 0.77)
			m.metallic = 0.9
			m.roughness = 0.22
		return m)


static func disque(tambour: bool) -> StandardMaterial3D:
	return _mat("disque%s" % tambour, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.37, 0.33) if tambour else Color(0.62, 0.64, 0.67)
		m.metallic = 0.3 if tambour else 0.85
		m.roughness = 0.6 if tambour else 0.35
		return m)


## Étrier : rouge (sportives), noir (premium), gris (les autres).
static func etrier(cat: String) -> StandardMaterial3D:
	return _mat("etrier" + cat, func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.1, 0.08) if cat == "sport" else (Color(0.12, 0.12, 0.13) if cat == "prem" else Color(0.33, 0.35, 0.37))
		m.roughness = 0.45
		m.metallic = 0.3
		return m)


## Pièces colorées par sommet (habitacle, dessous, compartiment moteur), visibles des deux côtés.
static func couleurs_sommets() -> StandardMaterial3D:
	return _mat("vc", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.75
		m.metallic = 0.1
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


static func uni(c: Color, rugosite: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	return _mat("u%s|%s|%s" % [c.to_html(), rugosite, metal], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rugosite
		m.metallic = metal
		return m)
