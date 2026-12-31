class_name Ciel
extends Node3D
## Jour et nuit : soleil (lumière directionnelle avec ombres maîtrisées), lune, ciel procédural, brouillard, ambiance.
## `regler_heure(minute)` place le soleil ; `nuit` (0..1) sert à la ville (fenêtres, lampadaires) et à l'ambiance sonore.

signal nuit_changee(n: float)

var soleil: DirectionalLight3D
var lune: DirectionalLight3D
var environnement: Environment
var ciel_mat: ShaderMaterial
var nuit := 0.0
var _qualite := 2
var _au_volant := false            ## vue intérieure : première découpe d'ombre plus courte (planche de bord nette)
var _hors_ville := 0.0
var sous_terre := false         ## salle posée sous la ville (Interieur) : ni soleil, ni lune, ni leurs ombres
var _sous_toit := 0.0          ## même chose, pour les garages autres que celui du joueur (vérifié ici)
var dedans := 0.0   ## 0 dehors, 1 dans le garage : l'ambiance ne vient plus du ciel bleu mais des néons (neutre, plus basse)

## Part de la portée des ombres couverte par la première découpe. Au volant, 0,05 (3,75 m en Haute) suffit à l'habitacle et donne une
## planche de bord nette, sans festons.
const DECOUPE := 0.18
const DECOUPE_AU_VOLANT := 0.05
## Distance (m) au-delà d'une découpe, vers le soleil, où ce qui fait de l'ombre compte encore. À 20 m, la première découpe perd l'ombre des
## immeubles, que la seconde a : pâle près de la caméra, avec un trait net sur la chaussée au raccord. Le décalage qui évite les taches
## d'ombre grandit avec ce recul : on le réduit d'autant, sinon les ombres se décollent et la lumière passe à travers la planche de bord.
const RECUL_OMBRES := 60.0
const RECUL_SOUS_UN_TOIT := 20.0
const DECALAGE_OMBRES := 0.05
const DECALAGE_OMBRES_AU_VOLANT := 0.02
const DECALAGE_SOUS_UN_TOIT := 0.1
const LEVER := 6.5 * 60.0      ## lever du soleil (minutes)
const COUCHER := 20.5 * 60.0   ## coucher du soleil
## Réglés par la mesure : à 2,0 le soleil faisait presque tout l'éclairement et l'enrobé sortait gris clair (149 sur 255,
## 85 dans la version web) ; la brume et la courbe de tons n'y changeaient rien.
const SOLEIL_MIDI := 1.25
const PART_DU_CIEL := 0.4      ## part du ciel bleu dans l'ambiance ; le reste est neutre (sinon tout bleuit à l'ombre)
const AMBIANCE_JOUR := 0.75
## La brume laisse le premier et le deuxième plan nets, et se ferme juste avant la limite d'affichage (Regions : 600 m en
## ville, 700 m en dehors). En densité constante, elle voilait déjà 30 % de l'image à 100 m.
## Dans un garage : une faible lumière neutre, et pas de reflet du ciel (il traversait le toit : les noirs sortaient à 55
## sur 255 au lieu de 25). Pas de ReflectionProbe : Godot 4.7.2 plante quand on passe d'un garage à l'autre.
const AMBIANCE_INTERIEUR := 0.3
const BRUME_DEBUT := 40.0
const BRUME_FIN := 575.0
const BRUME_FIN_CAMPAGNE := 680.0
const BRUME_FIN_BASSE := 262.0          ## réglage bas : on voit moins loin (Regions.VUE_BASSE)
const BRUME_FIN_CAMPAGNE_BASSE := 280.0


func _ready() -> void:
	_filtrer_les_ombres(_finesse(Reglages.qualite))      # avant toute matière : la donner plus tard jetterait les programmes déjà prêts
	ciel_mat = ShaderMaterial.new()
	ciel_mat.shader = preload("res://scripts/monde/ciel.gdshader")
	ciel_mat.set_shader_parameter("bruit", _bruit_des_nuages())
	var ciel := Sky.new()
	ciel.sky_material = ciel_mat
	ciel.radiance_size = Sky.RADIANCE_SIZE_64
	ciel.process_mode = Sky.PROCESS_MODE_INCREMENTAL   # le ciel change avec l'heure (mis à jour par petites touches)
	environnement = Environment.new()
	environnement.background_mode = Environment.BG_SKY
	environnement.sky = ciel
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environnement.ambient_light_sky_contribution = PART_DU_CIEL
	environnement.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environnement.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environnement.tonemap_white = 6.0
	environnement.fog_enabled = true
	environnement.fog_mode = Environment.FOG_MODE_DEPTH
	environnement.fog_density = 1.0
	environnement.fog_depth_begin = BRUME_DEBUT
	environnement.fog_depth_end = BRUME_FIN
	environnement.fog_depth_curve = 1.0
	environnement.fog_sky_affect = 0.15
	environnement.fog_aerial_perspective = 0.6
	environnement.glow_enabled = true
	environnement.glow_intensity = 0.6
	environnement.glow_bloom = 0.05
	environnement.glow_hdr_threshold = 1.2
	environnement.ssao_enabled = true
	environnement.ssao_radius = 1.2
	environnement.ssao_intensity = 1.6
	var we := WorldEnvironment.new()
	we.environment = environnement
	add_child(we)

	soleil = DirectionalLight3D.new()
	soleil.name = "Soleil"
	soleil.shadow_enabled = true
	soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	soleil.directional_shadow_max_distance = 70.0
	soleil.shadow_blur = 1.0
	soleil.light_angular_distance = 0.0          # pas de pénombre calculée : avec RECUL_OMBRES, elle crible de points clairs l'ombre des passants
	add_child(soleil)
	lune = DirectionalLight3D.new()
	lune.name = "Lune"
	lune.light_color = Color(0.55, 0.65, 0.95)
	lune.light_energy = 0.12
	lune.shadow_enabled = false
	lune.rotation_degrees = Vector3(-50, 30, 0)
	add_child(lune)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var abrite := false
	if camera:
		for g: Garage in Garage.par_zone.values():
			abrite = abrite or (is_instance_valid(g) and g.contient(camera.global_position))
	var vue := camera as CameraJeu
	var au_volant := vue != null and vue.mode == "interieur"
	if au_volant != _au_volant:
		_au_volant = au_volant
		_regler_ombres()
	_sous_toit = move_toward(_sous_toit, 1.0 if abrite else 0.0, delta * 2.0)


## Place le soleil et règle les couleurs pour cette minute du jour (0..1440).
func regler_heure(minute: float) -> void:
	# hauteur du soleil : 0 au lever et au coucher, maxi vers 13 h 30
	var t := (minute - LEVER) / (COUCHER - LEVER)
	var hauteur := sin(t * PI) * 58.0 if t > 0.0 and t < 1.0 else -12.0 - 20.0 * sin(clampf((minute - COUCHER if minute > COUCHER else minute + 1440.0 - COUCHER) / (1440.0 - (COUCHER - LEVER)), 0.0, 1.0) * PI)
	var azimut := lerpf(-100.0, 100.0, clampf(t, 0.0, 1.0))
	soleil.rotation_degrees = Vector3(-maxf(hauteur, 2.0), azimut + 180.0, 0.0)
	var jour := smoothstep(-6.0, 8.0, hauteur)
	var rasant := 1.0 - smoothstep(3.0, 25.0, hauteur)   # lumière dorée au lever et au coucher
	nuit = 1.0 - jour
	Partie.nuit = nuit            # lu par les régions (phares, garages, horizon) et la cour au noir
	var sous_toit := maxf(dedans, _sous_toit)
	var reflet := Environment.REFLECTION_SOURCE_DISABLED if sous_toit > 0.5 else Environment.REFLECTION_SOURCE_SKY
	if environnement.reflected_light_source != reflet:
		environnement.reflected_light_source = reflet
		_regler_ombres()
	soleil.visible = hauteur > -4.0 and not sous_terre
	soleil.light_energy = SOLEIL_MIDI * smoothstep(-4.0, 10.0, hauteur)
	soleil.light_color = Color(1.0, 0.97, 0.92).lerp(Color(1.0, 0.62, 0.35), rasant * 0.8)
	lune.visible = nuit > 0.3 and not sous_terre
	var horizon := Color(0.08, 0.1, 0.18).lerp(Color(0.66, 0.76, 0.88), jour).lerp(Color(0.95, 0.62, 0.42), rasant * jour * 0.7)
	ciel_mat.set_shader_parameter("haut", Color(0.03, 0.05, 0.12).lerp(Color(0.32, 0.52, 0.8), jour))
	ciel_mat.set_shader_parameter("horizon", horizon)
	ciel_mat.set_shader_parameter("sol", horizon.lerp(Color(0.04, 0.04, 0.05).lerp(Color(0.3, 0.3, 0.3), jour), 0.35))   # pas de bande sombre sous l'horizon
	ciel_mat.set_shader_parameter("nuage_clair", Color(0.1, 0.12, 0.19).lerp(Color(0.95, 0.96, 0.97), jour).lerp(Color(1.0, 0.74, 0.55), rasant * jour * 0.8))
	ciel_mat.set_shader_parameter("nuage_ombre", Color(0.06, 0.07, 0.13).lerp(Color(0.7, 0.76, 0.84), jour).lerp(Color(0.6, 0.47, 0.55), rasant * jour * 0.8))
	var s := soleil.global_basis.z if soleil.is_inside_tree() else soleil.basis.z          # vers le soleil
	ciel_mat.set_shader_parameter("vers_soleil", Vector2(s.x, s.z))
	environnement.ambient_light_sky_contribution = PART_DU_CIEL * (1.0 - sous_toit)
	environnement.ambient_light_color = Color(0.2, 0.22, 0.3).lerp(Color(0.72, 0.7, 0.66), jour).lerp(Color(0.86, 0.84, 0.8), sous_toit)
	environnement.ambient_light_energy = lerpf(lerpf(0.35, AMBIANCE_JOUR, jour), AMBIANCE_INTERIEUR, sous_toit)
	environnement.fog_light_color = horizon
	environnement.fog_light_energy = lerpf(0.3, 1.0, jour)
	nuit_changee.emit(nuit)


## Texture dont le ciel tire ses nuages (raccordée bord à bord) ; le moteur la calcule en arrière-plan : le chargement n'attend pas.
static func _bruit_des_nuages() -> NoiseTexture2D:
	var b := FastNoiseLite.new()
	b.seed = 7
	b.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	b.frequency = 0.012
	b.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 512
	t.seamless = true
	t.generate_mipmaps = true
	t.noise = b
	return t


## `hors_ville` : 0 en ville, 1 en pleine campagne (réglé par Regions, qui change aussi la portée de la caméra).
func regler_brume(hors_ville: float) -> void:
	_hors_ville = hors_ville
	environnement.fog_depth_end = lerpf(BRUME_FIN_BASSE, BRUME_FIN_CAMPAGNE_BASSE, hors_ville) if _qualite == 0 else lerpf(BRUME_FIN, BRUME_FIN_CAMPAGNE, hors_ville)


## Part de brume à d mètres de la caméra (0..1), comme le moteur la calcule.
func brume_a(d: float) -> float:
	return pow(smoothstep(environnement.fog_depth_begin, environnement.fog_depth_end, d), environnement.fog_depth_curve) * environnement.fog_density


## Chaque découpe d'ombre redessine toute la scène : quatre seulement en Ultra (deux, dont une de 16 m, suffisent en Haute), et
## une seule sous un toit, où le soleil n'éclaire que le devant des portes.
func _regler_ombres() -> void:
	var abri := environnement.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED
	if abri:
		soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	else:
		soleil.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if _qualite >= 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	soleil.directional_shadow_max_distance = 45.0 if abri else float([45.0, 45.0, 75.0, 140.0][_qualite])
	var pres := _au_volant and not abri and _qualite < 3          # l'Ultra a déjà quatre découpes fines
	soleil.directional_shadow_split_1 = 0.1 if _qualite >= 3 else (DECOUPE_AU_VOLANT if pres else DECOUPE)
	soleil.directional_shadow_pancake_size = RECUL_SOUS_UN_TOIT if abri else RECUL_OMBRES
	soleil.shadow_bias = DECALAGE_SOUS_UN_TOIT if abri else (DECALAGE_OMBRES_AU_VOLANT if pres else DECALAGE_OMBRES)


static var _filtre := -1          ## finesse des ombres déjà demandée au moteur, qui la garde d'une partie à l'autre


## Le moteur recompile tous ses programmes dès qu'on lui donne cette finesse, même inchangée : l'image se fige à chaque nouvelle
## partie, à chaque réglage touché et à chaque changement de taille de la fenêtre. On ne la donne que si elle change ; renvoie vrai si donnée.
static func _filtrer_les_ombres(finesse: RenderingServer.ShadowQuality) -> bool:
	if _filtre == finesse:
		return false
	_filtre = finesse
	RenderingServer.directional_soft_shadow_filter_set_quality(finesse)
	return true


static func _finesse(q: int) -> RenderingServer.ShadowQuality:
	return RenderingServer.SHADOW_QUALITY_SOFT_HIGH if q >= 3 else RenderingServer.SHADOW_QUALITY_SOFT_LOW


## Qualité : 0 basse (ombres coupées, sans SSAO ni halo), 1 moyenne, 2 haute, 3 ultra (ombres fines et lointaines,
## SSAO et SSIL, reflets d'écran, brouillard volumétrique léger). Les effets propres au rendu Forward+ sont ignorés en
## mode Compatibility.
func regler_qualite(q: int) -> void:
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	soleil.shadow_enabled = q >= 1
	_qualite = q
	regler_brume(_hors_ville)
	_regler_ombres()
	soleil.shadow_blur = 1.5 if q >= 3 else 1.0
	RenderingServer.directional_shadow_atlas_set_size(4096 if q >= 3 else 2048, true)
	_filtrer_les_ombres(_finesse(q))
	environnement.ssao_enabled = q >= 2
	environnement.glow_enabled = q >= 1
	environnement.fog_aerial_perspective = 0.6 if q >= 1 else 0.0
	environnement.ssil_enabled = forward and q >= 3
	environnement.ssr_enabled = forward and q >= 3
	environnement.ssr_max_steps = 48
	environnement.volumetric_fog_enabled = forward and q >= 3
	environnement.volumetric_fog_density = 0.0018
	environnement.volumetric_fog_length = 80.0
	environnement.volumetric_fog_ambient_inject = 0.0
