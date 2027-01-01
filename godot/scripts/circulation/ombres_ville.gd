class_name OmbresVille
extends RefCounted
## Ce qui pose au sol les voitures de la ville : une tache sombre et douce sous chacune (un lot, deux triangles par voiture), et l'ombre
## du soleil pour les plus proches (un lot de caisses simples, à peine 200 triangles, invisibles sauf pour l'ombre).

const PORTEE := 90.0
## Voitures à vraie ombre portée selon la qualité, et jusqu'où (m).
const PORTEES_SOLEIL := [[0, 0.0], [0, 0.0], [4, 30.0], [8, 45.0]]
const RETRAIT := 0.94            ## la caisse qui porte l'ombre reste sous la tôle : elle n'y fait pas de grain
const PLACES_BOITES := 12
const DEBORD := 0.55             ## m : la tache dépasse la caisse de chaque côté
const SHADER := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Tache allongée comme la caisse : pleine dessous, fondue sur DEBORD ; INSTANCE_CUSTOM : demi-largeur, demi-longueur, force.
uniform float force = 0.62;
varying vec3 v_forme;
varying vec2 v_place;
void vertex() {
	v_forme = INSTANCE_CUSTOM.rgb;
	v_place = VERTEX.xz * 2.0 * (v_forme.xy + vec2(0.55));
	VERTEX.xz = v_place;
}
void fragment() {
	vec2 q = abs(v_place) - v_forme.xy + vec2(0.35);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
	ALBEDO = vec3(0.0);
	ALPHA = force * v_forme.z * (1.0 - smoothstep(-0.25, 0.85, d));
}"

var montrees := 0                ## taches à la dernière image (essais)
var au_soleil := 0
var boites := 0
var _taches: MultiMesh
var _noeud_taches: MultiMeshInstance3D
var _boites: MultiMesh           ## camions : des boîtes (CorpsLourds.boites_ombre)
var _noeud_boites: MultiMeshInstance3D
var _caisses: MultiMesh
var _noeud_caisses: MultiMeshInstance3D
var _matiere := ShaderMaterial.new()
var _gabarit: Dictionary
var _ou := Vector3.INF


func _init(parent: Node3D, places: int) -> void:
	_matiere.shader = Shader.new()
	_matiere.shader.code = SHADER
	_matiere.render_priority = -1
	var plan := PlaneMesh.new()
	plan.size = Vector2.ONE
	_taches = _lot(plan, places)
	_noeud_taches = _poser(parent, _taches, "TachesAuSol", GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_noeud_taches.material_override = _matiere
	_noeud_taches.custom_aabb = AABB(Vector3(-1e4, -10, -1e4), Vector3(2e4, 500, 2e4))      # partout, régions comprises
	_gabarit = CarrosseriesVille.gabarit(Catalogues.voiture("golf7"))
	_caisses = _lot(CarrosseriesVille.maillage(_gabarit), int(PORTEES_SOLEIL[3][0]))
	_noeud_caisses = _poser(parent, _caisses, "OmbresAuSoleil", GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


## Une boîte par volume : invisible, elle ne fait que l'ombre. Créé au premier camion proche.
func _ombre_de_camion(c: Dictionary, pose: Transform3D, n: int) -> int:
	if _boites == null:
		_boites = _lot(BoxMesh.new(), PLACES_BOITES)
		_noeud_boites = _poser(_noeud_taches.get_parent(), _boites, "BoitesAuSoleil", GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for b: AABB in CorpsLourds.boites_ombre(c.modele.id):
		if n < PLACES_BOITES:
			_boites.set_instance_transform(n, pose * Transform3D(Basis().scaled(b.size), b.get_center()))
			n += 1
	var ou := Vector3(snappedf(c.x, 100.0), 0.0, snappedf(c.z, 100.0))
	_noeud_boites.custom_aabb = AABB(ou - Vector3(200, 10, 200), Vector3(400, 40, 400))
	return n


static func _lot(mesh: Mesh, places: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = places
	mm.visible_instance_count = 0
	return mm


static func _poser(parent: Node3D, mm: MultiMesh, nom: String, ombre: GeometryInstance3D.ShadowCastingSetting) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.name = nom
	n.multimesh = mm
	n.cast_shadow = ombre
	n.custom_aabb = AABB(Vector3(-400, -10, -400), Vector3(800, 40, 800))
	n.visible = false
	parent.add_child(n)
	return n


## La nuit, la tache reste, plus légère : l'éclairage public vient de partout.
func regler_nuit(n: float) -> void:
	_matiere.set_shader_parameter("force", lerpf(0.62, 0.4, clampf(n, 0.0, 1.0)))


static func pose_tache(c: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, c.ry), Vector3(c.x, 0.025 + float(c.get("y", 0.0)), c.z))


## `vues` : [distance, voiture], de la plus proche à la plus lointaine.
func ecrire(vues: Array, qualite: int, nuit: float) -> void:
	montrees = 0
	au_soleil = 0
	boites = 0
	var soleil: Array = PORTEES_SOLEIL[qualite] if nuit < 0.5 else PORTEES_SOLEIL[0]
	for q: Array in vues:
		var d: float = q[0]
		if d > PORTEE or montrees >= _taches.instance_count:
			break
		var c: Dictionary = q[1]
		var pose := pose_tache(c)
		_taches.set_instance_transform(montrees, pose)
		_taches.set_instance_custom_data(montrees, Color(float(c.W) * 0.5, float(c.L) * 0.5, 1.0 - smoothstep(PORTEE * 0.7, PORTEE, d), 0.0))
		montrees += 1
		if c.get("lourd", false):
			if d < float(soleil[1]) + 15.0:
				boites = _ombre_de_camion(c, pose, boites)
			continue
		if au_soleil < int(soleil[0]) and d < float(soleil[1]):
			if au_soleil == 0:      # la boîte du lot suit les voitures, jusque dans les régions
				var ou := Vector3(snappedf(c.x, 100.0), 0.0, snappedf(c.z, 100.0))
				if ou != _ou:
					_ou = ou
					_noeud_caisses.custom_aabb = AABB(ou - Vector3(200, 10, 200), Vector3(400, 40, 400))
			_caisses.set_instance_transform(au_soleil, Transform3D(pose.basis.scaled_local(Vector3(float(c.W) / _gabarit.W, float(c.modele.H) / _gabarit.H, float(c.L) / _gabarit.L) * RETRAIT), Vector3(c.x, 0.0, c.z)))
			au_soleil += 1
	_taches.visible_instance_count = montrees
	_noeud_taches.visible = montrees > 0
	_caisses.visible_instance_count = au_soleil
	_noeud_caisses.visible = au_soleil > 0
	if _boites:
		_boites.visible_instance_count = boites
		_noeud_boites.visible = boites > 0
