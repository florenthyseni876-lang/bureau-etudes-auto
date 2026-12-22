class_name Limitations
extends Node3D
## Limitations de vitesse : Limitations.en(p) (km/h) et panneaux de la ville (js/62 : LIMITES, limiteAt, placerPanneaux).
## Hors de la ville : limite des routes des régions (Reseau.limite).

const RUES := {
	"Rue des Ateliers": 30, "Rue du Commerce": 30, "Rue Principale": 50, "Avenue Centrale": 50, "Avenue du Vallon": 50,
	"Avenue de l'Esplanade": 70,
}
const DEFAUT := 50
const RAYON := 0.34


static func en(p: Vector2) -> int:
	var r := rue(p, 9.0)
	if not r.is_empty():
		return RUES.get(r.nom, DEFAUT)
	var l := Reseau.principal().limite(p.x, p.y)
	return l if l > 0 else DEFAUT


## Rue de la ville dont l'axe est à moins de `marge` : {nom, o (0 est-ouest, 1 nord-sud)} ou {}.
static func rue(p: Vector2, marge: float) -> Dictionary:
	var meilleure := {}
	var dmin := marge
	for o in 2:
		var axes: Array[float] = Monde.RZ if o == 0 else Monde.RX
		var noms: Array = Monde.RUES.ew if o == 0 else Monde.RUES.ns
		var travers := p.y if o == 0 else p.x
		var long := p.x if o == 0 else p.y
		for i in axes.size():
			var d := absf(travers - axes[i])
			if absf(long) <= Monde.DEMI_MONDE and (d < dmin or (d == dmin and meilleure.is_empty())):
				dmin = d
				meilleure = {"nom": noms[i], "o": o}
	return meilleure


## Un panneau après chaque carrefour, à droite de la voie, dans chaque sens.
static func emplacements() -> Dictionary:
	var par_limite := {}         ## limite → [Transform3D]
	for o in 2:
		var lignes: Array[float] = Monde.RZ if o == 0 else Monde.RX
		var croisements: Array[float] = Monde.RX if o == 0 else Monde.RZ
		var noms: Array = Monde.RUES.ew if o == 0 else Monde.RUES.ns
		for i in lignes.size():
			var l: int = RUES.get(noms[i], DEFAUT)
			for k in croisements:
				for dir: int in [1, -1]:
					var long := k + dir * 13.0
					# à droite du sens de marche ; la face regarde les voitures qui arrivent
					if o == 0:
						par_limite.get_or_add(l, []).append(Transform3D(Basis(Vector3.UP, -dir * PI * 0.5), Vector3(long, 0, lignes[i] + dir * 9.2)))
					else:
						par_limite.get_or_add(l, []).append(Transform3D(Basis(Vector3.UP, PI if dir > 0 else 0.0), Vector3(lignes[i] - dir * 9.2, 0, long)))
	return par_limite


func _ready() -> void:
	name = "PanneauxLimite"
	var par_limite := emplacements()
	for l: int in par_limite:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _maillage(l)
		mm.instance_count = par_limite[l].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, par_limite[l][i])
		var n := MultiMeshInstance3D.new()
		n.name = "Limite%d" % l
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)


## Poteau, disque blanc cerclé de rouge et chiffres noirs, face vers +Z.
static func _maillage(limite: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Outils3D.st_boite(st, Vector3(0, 1.32, -0.04), Vector3(0.07, 2.64, 0.05), Color("6a7076").srgb_to_linear())
	_disque(st, RAYON, 0.0, Color("c4161c").srgb_to_linear())
	_disque(st, RAYON * 0.76, 0.006, Color.WHITE)
	_disque(st, RAYON, -0.012, Color("8a8f95").srgb_to_linear(), true)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.6
	st.set_material(m)
	var am := st.commit()
	var t := TextMesh.new()
	t.text = str(limite)
	t.font_size = 32
	t.pixel_size = 0.0088
	t.depth = 0.0
	var chiffres := SurfaceTool.new()
	chiffres.append_from(t, 0, Transform3D(Basis(), Vector3(0, 2.35, 0.012)))
	var noir := StandardMaterial3D.new()
	noir.albedo_color = Color(0.02, 0.02, 0.02)
	chiffres.set_material(noir)
	return chiffres.commit(am)


static func _disque(st: SurfaceTool, r: float, z: float, c: Color, dos := false) -> void:
	const N := 24
	st.set_color(c)
	st.set_normal(Vector3(0, 0, -1 if dos else 1))
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		var pa := Vector3(cos(a) * r, 2.35 + sin(a) * r, z)
		var pb := Vector3(cos(b) * r, 2.35 + sin(b) * r, z)
		st.add_vertex(Vector3(0, 2.35, z))
		st.add_vertex(pa if dos else pb)
		st.add_vertex(pb if dos else pa)
