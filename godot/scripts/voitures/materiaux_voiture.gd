class_name MateriauxVoiture
extends RefCounted
## Matériaux partagés des voitures (un exemplaire par matière, et un par couleur de peinture). Les feux (phares, feux
## arrière) changent d'intensité voiture par voiture : `feux(…)` en rend un exemplaire propre à chaque voiture.

static var _cache := {}
static var _peintures := {}


static var _verrou := Mutex.new()      ## une voiture conçue se bâtit dans un autre fil (Vue3dBE)

static func _mat(cle: String, fabrique: Callable) -> Material:
	_verrou.lock()
	if not _cache.has(cle):
		_cache[cle] = fabrique.call()
	var m: Material = _cache[cle]
	_verrou.unlock()
	return m


## Finitions de peinture : unie, métallisée, nacrée (reflet teinté en bord de forme), mate et satinée (peu ou pas de vernis).
const FINITIONS := ["brillant", "metal", "nacre", "mat", "satin"]   ## noms de donnees/tuning.json (peintures)


## Finition d'usine d'après la teinte : blancs, noirs et couleurs vives sont unis ; gris, bleus et teintes sourdes sont
## métallisés.
static func finition_usine(c: Color) -> String:
	if c.v < 0.12 or (c.s < 0.12 and c.v > 0.84) or (c.s > 0.72 and c.v > 0.6):
		return "brillant"
	return "metal"


## Réglages du shader par finition : [métal, rugosité, vernis, paillettes, nacre].
const REGLAGES_FINITION := {"brillant": [0.0, 0.5, 1.0, 0.0, 0.0], "metal": [0.7, 0.38, 1.0, 0.6, 0.0], "nacre": [0.45, 0.32, 1.0, 0.35, 0.8], "mat": [0.2, 0.8, 0.12, 0.0, 0.0], "satin": [0.35, 0.55, 0.4, 0.0, 0.0],
	"chrome": [1.0, 0.08, 1.0, 0.0, 0.0]}   ## « chrome » : film miroir de la personnalisation (ce n'est pas une peinture)


## Peinture vernie (couleur adoucie au-delà de 87 % comme softPaint de js/44 : pas de blanc brûlé). Le shader dessine le
## décor reflété (peinture.gdshader) ; il suit le jour et l'intérieur des garages par `regler_decor`.
static func peinture(c: Color, finition: String = "") -> ShaderMaterial:
	var fin := finition if REGLAGES_FINITION.has(finition) else finition_usine(c)
	var cle := "p" + c.to_html(false) + fin
	if not _peintures.has(cle):
		_declarer_decor()
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/voitures/peinture.gdshader")
		m.set_shader_parameter("teinte", adoucir(c))
		m.set_shader_parameter("miroir", 1.0 if fin == "chrome" else 0.0)
		var r: Array = REGLAGES_FINITION[fin]
		for k in 5:
			m.set_shader_parameter(["metal", "rugosite", "vernis", "paillettes", "nacre"][k], r[k])
		_peintures[cle] = m
	return _peintures[cle]


## Couleur ramenée à 87 % de clarté au plus : pas de blanc brûlé au soleil.
static func adoucir(c: Color) -> Color:
	var mx := maxf(c.r, maxf(c.g, c.b))
	var t := c * (0.87 / mx) if mx > 0.87 else c
	return Color(t.r, t.g, t.b)


static var _decor_declare := false


## Paramètres globaux du shader, ajoutés une fois (les relire est lent : réservé à l'éditeur).
static func _declarer_decor() -> void:
	if _decor_declare:
		return
	_decor_declare = true
	RenderingServer.global_shader_parameter_add("voitures_jour", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	RenderingServer.global_shader_parameter_add("voitures_dedans", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	RenderingServer.global_shader_parameter_add("voitures_reflets", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)


## Décor des reflets : jour (0 nuit → 1 jour), dedans (1 : la caméra est dans un garage). Appelé par modules/voitures.gd.
static func regler_decor(jour: float, dedans: float) -> void:
	_declarer_decor()
	RenderingServer.global_shader_parameter_set("voitures_jour", jour)
	RenderingServer.global_shader_parameter_set("voitures_dedans", dedans)


## Le décor se reflète-t-il dans les vitres ? (pas en réglage bas)
static func regler_reflets(oui: bool) -> void:
	_declarer_decor()
	RenderingServer.global_shader_parameter_set("voitures_reflets", 1.0 if oui else 0.0)


## Plastiques sombres et garnitures (couleurs par sommet : noir mat des joints, gris anthracite des boucliers).
static func garniture() -> StandardMaterial3D:
	return _mat("garniture", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.62
		return m)


## Vitres, optiques et garnitures du niveau lointain (une couleur par sommet).
static func lointain() -> StandardMaterial3D:
	return _mat("lointain", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.5
		m.metallic_specular = 0.12     # un pare-brise opaque blanchirait au soleil
		return m)


static func chrome() -> StandardMaterial3D:
	return _mat("chrome", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.78, 0.8, 0.83)
		m.metallic = 1.0
		m.roughness = 0.14
		return m)


static func _shader(nom: String, params: Dictionary) -> ShaderMaterial:
	_declarer_decor()
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/voitures/%s.gdshader" % nom)
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## Chromes et cuvettes de phares des voitures du jeu : miroir du décor dessiné.
static func brillant() -> ShaderMaterial:
	return _mat("brillant", func() -> ShaderMaterial: return _shader("reflet", {"teinte": Color(0.9, 0.91, 0.93), "voile": 0.0, "reflet": 0.92}))


static func verre() -> ShaderMaterial:
	return _mat("verre", func() -> ShaderMaterial: return vitre(Color(0.022, 0.034, 0.033, 0.4)))


## Vitre de la teinte voulue (alpha : opacité de face).
static func vitre(c: Color) -> ShaderMaterial:
	return _shader("verre", {"teinte": c, "force": 0.05})


## Glace des optiques, bombée par-dessus les cuvettes : incolore, visible par ses reflets.
static func verre_optique() -> ShaderMaterial:
	return _mat("verre_optique", func() -> ShaderMaterial: return _shader("verre", {"teinte": Color(0.1, 0.105, 0.11, 0.03), "force": 0.035, "vitrage": false}))


static func miroir() -> ShaderMaterial:
	return _mat("miroir", func() -> ShaderMaterial: return _shader("reflet", {"teinte": Color(0.5, 0.54, 0.58), "voile": 0.0, "reflet": 0.9}))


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
	regler_feux(m, arriere)
	m.emission_enabled = true
	m.roughness = 0.15
	return m


## Teintes d'origine des phares ou des feux (la personnalisation les change, puis les remet).
static func regler_feux(m: StandardMaterial3D, arriere: bool) -> void:
	if arriere:
		m.albedo_color = Color(0.6, 0.05, 0.06)
		m.emission = Color(1.0, 0.08, 0.05)
		m.emission_energy_multiplier = 0.15
	else:
		m.albedo_color = Color(0.9, 0.92, 0.95)
		m.emission = Color(1.0, 0.96, 0.85)
		m.emission_energy_multiplier = 0.06


static func dessous_capot() -> StandardMaterial3D:
	return _mat("dessous_capot", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.29, 0.31, 0.34)
		m.roughness = 0.85
		return m)


## Gomme : sculptures, nervures et dimension du flanc dessinées par le shader ; un pneu lointain, sans couleur de sommet, reste uni.
static func pneu() -> ShaderMaterial:
	return _mat("pneu", func() -> ShaderMaterial: return _shader("pneu", {}))


## Jante : « steel » (enjoliveur peint), « graph » (graphite), sinon aluminium verni.
static func jante(genre: String) -> ShaderMaterial:
	return _mat("jante" + genre, func() -> ShaderMaterial:
		if genre == "steel":
			return _shader("reflet", {"teinte": Color(0.62, 0.64, 0.67), "voile": 0.85, "reflet": 0.3})
		return jante_teintee(Color(0.3, 0.31, 0.34) if genre == "graph" else Color(0.74, 0.75, 0.78)))


static func jante_teintee(c: Color) -> ShaderMaterial:
	return _shader("reflet", {"teinte": c, "voile": 0.5, "reflet": 0.5})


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


## Compartiment moteur : couleur et matière par sommet (alpha : CompartimentMoteur.PLAST, ALU, ACIER, LISSE, CAOUT).
static func baie() -> ShaderMaterial:
	return _mat("baie", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying flat float matiere;
void vertex() {
	matiere = COLOR.a;
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	int k = int(matiere * 5.0 + 0.5);
	ROUGHNESS = k == 5 ? 0.78 : (k == 4 ? 0.5 : (k == 3 ? 0.3 : (k == 2 ? 0.34 : 0.95)));
	METALLIC = k == 4 ? 0.45 : (k == 3 ? 0.75 : 0.0);
	SPECULAR = k == 1 ? 0.2 : 0.5;
}
"""
		return m)


const OUVERTURE := 0.085           ## m : rayon du trou à hauteur du geste (percee)


## Même matière, percée d'un trou net entre l'œil et le point `but` (Carrosserie.percer) : un cône, de la taille du geste à son bout.
static func percee() -> ShaderMaterial:
	return _mat("percee", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = baie().shader.code.replace("void fragment() {", """uniform vec3 but;
uniform float rayon = 0.085;
void fragment() {
	vec3 b = (VIEW_MATRIX * vec4(but, 1.0)).xyz;
	float part = dot(VERTEX, b) / dot(b, b);
	float bord = length(VERTEX - b * part) / max(0.0001, rayon * part);
	if (part < 0.965 && bord < 1.0) {
		discard;
	}""").replace("	SPECULAR =", """	if (part < 0.965 && bord < 1.06) {
		ALBEDO = vec3(0.9, 0.55, 0.12);
	}
	SPECULAR =""")
		return m)


static func uni(c: Color, rugosite: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	return _mat("u%s|%s|%s" % [c.to_html(), rugosite, metal], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rugosite
		m.metallic = metal
		return m)
