class_name LotsVrais
extends RefCounted
## Dessine avec leur vrai modèle (CorpsVille) les voitures proches d'une caméra : un lot par modèle et par finesse, un lot de roues par
## finesse. Servent la ville (Circulation), les voitures garées des régions (GareesRegions) et leur trafic (TraficRegions).
## Une voiture : {x, z, ry, couleur (linéaire), modele.id} et, si besoin, {y, roule, frein} ; `corps` y est tenu à jour (0 : caisse simple,
## 1 à 3 : finesse), et `attend` : vue de près avant que son modèle soit prêt, elle garde sa caisse tant qu'on la regarde.

## Halo des feux la nuit : rayon (m), éclat au centre ; il s'éteint au carré vers le bord. Un lot, deux triangles par feu.
const APPEL := 0.9                ## s : durée des deux appels de phares
## Rond des phares au sol, la nuit : dans le même lot que les halos, sans vraie lumière. Largeur et longueur (m), éclat, distance où il s'efface.
const ROND := Vector2(8.5, 15.0)
const ROND_ECLAT := 0.28
const ROND_PORTEE := Vector2(42.0, 60.0)
const RONDS := 12                 ## au plus par lot
const RONDS_PAR_FILE := 2         ## au-delà, ils se superposeraient : lumière brûlée et pixels peints plusieurs fois
const HALOS := {"phare": [0.3, 2.0], "feu": [0.28, 1.0], "stop": [0.4, 2.4]}
const SHADER_HALO := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Disque tourné vers la caméra, un peu devant le feu ; jamais plus petit que 2 pixels de rayon environ ; éteint pour qui n'est pas devant.
// INSTANCE_CUSTOM : couleur × éclat, rayon. Rayon négatif : rond des phares, carré posé au sol (x à gauche, y vers l'avant), tel que l'instance le place.
uniform float nuit = 0.0;
varying vec3 v_eclat;
varying float v_sol;
void vertex() {
	v_sol = INSTANCE_CUSTOM.a < 0.0 ? 1.0 : 0.0;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 vers = CAMERA_POSITION_WORLD - o;
	float d = length(vers);
	float rayon = INSTANCE_CUSTOM.a * max(1.0, d * 0.014);
	v_eclat = INSTANCE_CUSTOM.rgb * nuit * smoothstep(0.02, 0.45, dot(normalize(MODEL_MATRIX[2].xyz), vers / d));
	vec4 vue = VIEW_MATRIX * vec4(o + vers / d * min(0.3, d * 0.4), 1.0);
	vue.xy += VERTEX.xy * rayon;
	POSITION = PROJECTION_MATRIX * vue;
	if (v_sol > 0.5) {
		v_eclat = INSTANCE_CUSTOM.rgb * nuit;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0);
	}
}
void fragment() {
	float k = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	if (v_sol > 0.5) {
		// du pare-chocs (v = 0) au bout : il s'élargit, et s'éteint en douceur de tous les côtés
		float v = 1.0 - UV.y;
		float cote = abs(UV.x * 2.0 - 1.0) / mix(0.5, 1.0, v);
		k = exp(-3.0 * cote * cote) * (1.0 - smoothstep(0.35, 1.0, cote));      // en cloche : aucun flanc net
		k *= smoothstep(0.0, 0.25, v) * (1.0 - v) * (1.0 - v) * 1.9;
	}
	ALBEDO = v_eclat * k * k;
}"

var ronds := 0                   ## ronds de phares posés à cette image
var vraies := [0, 0, 0]          ## voitures dessinées à cette image dans chaque finesse
var lots := {}                   ## « finesse|id » → MultiMeshInstance3D
var _parent: Node3D
var _materiau: Material
var _roues: Array[MultiMeshInstance3D] = []      ## fines, légères
var _halos: MultiMeshInstance3D  ## null : voitures aux feux éteints
var _mat_halo: ShaderMaterial
var _nuit := 0.0


func _init(parent: Node3D, materiau: Material, mat_roue: Material, feux := true, lourds := false) -> void:
	_parent = parent
	_materiau = materiau
	var l: Array = CorpsVille.NOMBRES[3]
	var par := 6 if lourds else 4      # roues par véhicule, au plus
	_roues.append(_lot(CorpsLourds.roue() if lourds else CorpsVille.roue(), (int(l[0][0]) + int(l[1][0])) * par, mat_roue, "RouesVraies", false))
	_roues.append(_lot(CorpsLourds.roue_legere() if lourds else CorpsVille.roue_legere(), int(l[2][0]) * par, mat_roue, "RouesLegeres", false))
	if feux:
		_mat_halo = ShaderMaterial.new()
		_mat_halo.shader = Shader.new()
		_mat_halo.shader.code = SHADER_HALO
		var carre := QuadMesh.new()
		carre.size = Vector2(2, 2)
		_halos = _lot(carre, (int(l[0][0]) + int(l[1][0]) + int(l[2][0])) * 4 + RONDS, _mat_halo, "Halos", true)


func regler_nuit(n: float) -> void:
	_nuit = clampf((n - 0.3) / 0.5, 0.0, 1.0)
	if _mat_halo:
		_mat_halo.set_shader_parameter("nuit", _nuit)


func _lot(mesh: Mesh, places: int, mat: Material, nom: String, teinte: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = teinte
	mm.mesh = mesh
	mm.instance_count = places
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.layers = Carrosserie.COUCHE_VOITURES
	mi.multimesh = mm
	mi.material_override = mat
	mi.name = nom
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e4, -50, -1e4), Vector3(2e4, 500, 2e4))      # le tri par la vue est déjà fait, voiture par voiture
	mi.visible = false
	_parent.add_child(mi)
	return mi


## Distance qui compte pour choisir la finesse de `c`, vue à `d` mètres ; -1 : elle reste en caisse simple.
static func retenue(c: Dictionary, d: float, limites: Array) -> float:
	# un corps déjà pris se garde un peu plus loin : pas d'aller-retour à la limite
	var dv := d * (0.9 if int(c.get("corps", 0)) > 0 else 1.0)
	if dv >= float(limites[2][1]):
		c.attend = false
		return -1.0
	if not CorpsVille.pret(c.modele.id):
		c.attend = true
	return -1.0 if c.get("attend", false) else dv


## `proches` : [distance retenue, voiture] ; renvoie les voitures en trop, à dessiner en caisse simple.
func ecrire(proches: Array, limites: Array) -> Array:
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var reste := []
	var rangs := {}
	var roues := [0, 0]
	vraies = [0, 0, 0]
	for q: Array in proches:
		var c: Dictionary = q[1]
		var f := 0
		while f < 3 and (float(q[0]) >= float(limites[f][1]) or vraies[f] >= int(limites[f][0])):
			f += 1
		c.corps = 0 if f == 3 else f + 1
		if f == 3:
			reste.append(c)
			continue
		var cle: String = CorpsVille.FINESSES[f] + "|" + str(c.modele.id)
		if not lots.has(cle):
			lots[cle] = _lot(CorpsVille.corps(c.modele.id)[CorpsVille.FINESSES[f]], int(CorpsVille.NOMBRES[3][f][0]), _materiau, "Vraies_" + cle.replace("|", "_"), true)
		var rang: int = rangs.get(cle, 0)
		var sorte := 0 if f < 2 else 1
		roues[sorte] = _poser(c, (lots[cle] as MultiMeshInstance3D).multimesh, rang, _roues[sorte].multimesh, roues[sorte])
		if _halos and _nuit > 0.0:
			_poser_halos(c, (int(vraies[0]) + int(vraies[1]) + int(vraies[2])) * 4)
		rangs[cle] = rang + 1
		vraies[f] += 1
	for cle: String in lots:
		_montrer(lots[cle], rangs.get(cle, 0))
	_montrer(_roues[0], roues[0])
	_montrer(_roues[1], roues[1])
	if _halos:
		var n := (int(vraies[0]) + int(vraies[1]) + int(vraies[2])) * 4
		ronds = _poser_ronds(proches, n) if _nuit > 0.0 else 0
		_montrer(_halos, n + ronds if _nuit > 0.0 else 0)
	return reste


func _poser_halos(c: Dictionary, rang: int) -> void:
	var b := Basis(Vector3.UP, c.ry)
	var o := Vector3(c.x, c.get("y", 0.0), c.z)
	var places: Array = CorpsVille.corps(c.modele.id).halos
	for k in 2:
		var h: Array = HALOS["phare" if k == 0 else ("stop" if c.get("frein", false) else "feu")]
		var teinte := (Color(1.0, 0.95, 0.82) if k == 0 else Color(1.0, 0.03, 0.02)) * float(h[1])
		var force := 2.4 if k == 0 and fmod(float(c.get("appel", 0.0)), APPEL * 0.5) > APPEL * 0.25 else 1.0      # appel de phares
		for s in 2:
			var p: Vector3 = places[k]
			if p == Vector3.INF:      # pas de feu à ce bout (tracteur, remorque)
				_halos.multimesh.set_instance_custom_data(rang + k * 2 + s, Color(0, 0, 0, 0))
				continue
			p.x *= 1.0 if s == 0 else -1.0
			_halos.multimesh.set_instance_transform(rang + k * 2 + s, Transform3D(b * Basis(Vector3.UP, 0.0 if k == 0 else PI), o + b * p))
			_halos.multimesh.set_instance_custom_data(rang + k * 2 + s, Color(teinte.r, teinte.g, teinte.b, float(h[0]) * force))


## Ronds des phares, après les halos : les véhicules les plus proches d'abord, RONDS_PAR_FILE au plus dans une même file. Chacun entre et sort en fondu.
func _poser_ronds(proches: Array, debut: int) -> int:
	var poses: Array[Dictionary] = []
	var n := 0
	var pas := _parent.get_process_delta_time() * 2.5
	for q: Array in proches:
		var c: Dictionary = q[1]
		var h := Vector2(sin(c.ry), cos(c.ry))
		var voulu := 0.0
		if int(c.corps) > 0 and CorpsVille.corps(c.modele.id).halos[0] != Vector3.INF and poses.size() < RONDS:
			var dans_la_file := 0
			for o in poses:
				var rel := Vector2(o.x - c.x, o.z - c.z)
				if Vector2(sin(o.ry), cos(o.ry)).dot(h) > 0.9 and absf(rel.dot(h.orthogonal())) < 2.0 and absf(rel.dot(h)) < 45.0:
					dans_la_file += 1
			if dans_la_file < RONDS_PAR_FILE:
				voulu = 1.0 - smoothstep(ROND_PORTEE.x, ROND_PORTEE.y, float(q[0]))
		c.rond = move_toward(float(c.get("rond", 0.0)), voulu, pas)
		if voulu > 0.0:
			poses.append(c)
		if c.rond <= 0.004 or n >= RONDS:
			continue
		var avant: Vector3 = CorpsVille.corps(c.modele.id).halos[0]
		var b := Basis(Vector3.UP, c.ry)
		# repère du carré : x à gauche, y vers l'avant, z en l'air ; toutes les routes où passe la circulation sont plates, même à la Corniche
		var o := Vector3(c.x, float(c.get("y", 0.0)) + 0.05, c.z) + b * Vector3(0, 0, avant.z + ROND.y * 0.5 - 0.3)
		_halos.multimesh.set_instance_transform(debut + n, Transform3D(Basis(b.x * ROND.x * 0.5, b.z * ROND.y * 0.5, b.y), o))
		var e: float = ROND_ECLAT * float(c.rond)
		_halos.multimesh.set_instance_custom_data(debut + n, Color(e, e * 0.9, e * 0.7, -1.0))
		n += 1
	return n


## Ce qu'une paire de halos ajoute, vue de face (m² × éclat) : ∫ (1 − r)² sur le disque = π/6.
static func lumiere_halos(nom: String) -> float:
	return 2.0 * PI / 6.0 * float(HALOS[nom][0]) * float(HALOS[nom][0]) * float(HALOS[nom][1])


## Une voiture d'en face éblouie par les pleins phares de `joueur` répond par deux appels de phares, une fois par croisement.
static func eblouir(c: Dictionary, joueur: Voiture, dt: float) -> void:
	c.appel = maxf(0.0, float(c.get("appel", 0.0)) - dt)
	var rel := Vector2(c.x - joueur.global_position.x, c.z - joueur.global_position.z)
	var devant := Vector2(joueur.global_basis.z.x, joueur.global_basis.z.z)
	var d := rel.length()
	if not joueur.pleins_phares or d > 75.0 or rel.dot(devant) < 0.0:
		c.ebloui = false
	elif not c.get("ebloui", false) and d > 12.0 and d < 55.0 and rel.dot(devant) > d * 0.94 and Vector2(sin(c.ry), cos(c.ry)).dot(devant) < -0.9:
		c.ebloui = true
		c.appel = APPEL


static func _montrer(mi: MultiMeshInstance3D, n: int) -> void:
	mi.multimesh.visible_instance_count = n
	mi.visible = n > 0


## Quatrième valeur d'instance de voiture_ville.gdshader : 1, elle freine ; négative, autobus à l'arrêt, portes ouvertes d'autant.
static func etat(c: Dictionary) -> float:
	if c.get("ouverture", 0.0) > 0.0:
		return -float(c.ouverture)
	return 1.0 if c.get("frein", false) else 0.0


## Rend la place de la prochaine roue.
static func _poser(c: Dictionary, mm: MultiMesh, rang: int, roues: MultiMesh, roue: int) -> int:
	var b := Basis(Vector3.UP, c.ry)
	var o := Vector3(c.x, c.get("y", 0.0), c.z)
	mm.set_instance_transform(rang, Transform3D(b, o))
	var col: Color = c.couleur
	mm.set_instance_custom_data(rang, Color(col.r, col.g, col.b, etat(c)))
	var tourne := b * Basis(Vector3.RIGHT, fmod(c.get("roule", 0.0), TAU))
	var j := 0
	for e: Array in CorpsVille.corps(c.modele.id).essieux:
		var r: float = e[2]
		for sx: float in [-1.0, 1.0]:
			roues.set_instance_transform(roue + j, Transform3D(tourne.scaled_local(Vector3(r, r, r)), o + b * Vector3(sx * float(e[1]), r, e[0])))
			j += 1
	return roue + j
