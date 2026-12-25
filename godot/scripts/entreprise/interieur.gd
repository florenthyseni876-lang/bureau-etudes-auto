class_name Interieur
extends Node3D
## Salle posée sous la ville, à l'aplomb de son bâtiment (logements, usines) : bâtie quand on y entre, retirée quand on en
## sort. Pendant la visite, le sol du piéton est celui de la salle, tout ce qui est en surface est caché (rien ne dit au moteur
## qu'un plafond le masque : il le dessinait entier), le soleil est éteint et la lumière est celle d'un intérieur.
## Les classes filles construisent dans `_racine` et ferment avec `sortir()`.

const PROFONDEUR := -30.0       ## hauteur du sol des salles

var carriere: Carriere
var dedans := ""                ## bien visité, "" dehors
var duree_ms := 0.0             ## durée de la dernière construction
var prefixe := "salle:"         ## préfixe des interactions
var _racine: Node3D
var _murs: StaticBody3D
var _loin := 0.0
var _brume := false
var _caches: Array[Node3D] = []    ## ce qui était visible en surface à l'entrée, à remontrer en sortant


static func matiere() -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://scripts/entreprise/meuble.gdshader")
	return s


## Crée la racine de la salle à la verticale de p (repère tourné de ry).
func _installer(id: String, p: Vector2, ry: float) -> void:
	dedans = id
	_racine = Node3D.new()
	_racine.name = "Salle_" + id
	add_child(_racine)
	_racine.global_position = Vector3(p.x, PROFONDEUR, p.y)
	_racine.rotation.y = ry
	_murs = StaticBody3D.new()
	_murs.collision_layer = Outils3D.COUCHE_MURS
	_murs.collision_mask = 0
	_racine.add_child(_murs)


## Le joueur à pied passe dans la salle, au point `depart` de son repère, tourné vers `cap` (repère de la salle).
func _accueillir(depart: Vector3, cap: float) -> void:
	var jeu := carriere.jeu
	jeu.pieton.sol = func(_x: float, _z: float) -> float: return PROFONDEUR
	jeu.pieton.placer(_racine.to_global(depart), _racine.rotation.y + cap)
	_loin = jeu.camera.far
	jeu.camera.far = 70.0
	_cacher_la_surface(true)
	_brume = jeu.ciel.environnement.fog_enabled
	jeu.ciel.environnement.fog_enabled = false


## Remet le monde en place, sans déplacer le joueur.
func _quitter() -> void:
	if dedans == "":
		return
	var jeu := carriere.jeu
	jeu.interactions.retirer_par_nom(prefixe)
	dedans = ""
	jeu.pieton.sol = jeu.ville.hauteur_sol
	jeu.camera.far = _loin
	_cacher_la_surface(false)
	jeu.ciel.environnement.fog_enabled = _brume
	_racine.queue_free()
	_racine = null


## La ville, les régions, la circulation, le commissariat, les panneaux et les voitures ; pas l'autre joueur, qui peut être dans la salle.
func _cacher_la_surface(oui: bool) -> void:
	var jeu := carriere.jeu
	jeu.ciel.sous_terre = oui
	if not oui:
		for n in _caches:
			if is_instance_valid(n):
				n.visible = true
		_caches.clear()
		carriere.immo.maj_monde()      # un bien acheté pendant la visite (ou par l'associé) n'a plus son panneau
		return
	var surface: Array = [jeu.ville, jeu.garage, Regions.instance, jeu.get_node_or_null("Circulation"), jeu.get_node_or_null("Police/Commissariat"), jeu.get_node_or_null("Police/PanneauxLimite")]
	surface.append_array(jeu.voitures)
	surface.append_array(jeu.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("AVendre_")))
	for n: Node in surface:
		if n is Node3D and (n as Node3D).visible:
			(n as Node3D).visible = false
			_caches.append(n)


## Ressort devant la porte du bâtiment.
func sortir() -> void:
	if dedans == "":
		return
	var z := Monde.zone(dedans)
	_quitter()
	var p: Vector2 = z.porte
	var n: Vector2 = z.n
	var jeu := carriere.jeu
	if jeu.mode == "pieton":
		jeu.pieton.placer(Vector3(p.x, jeu.ville.hauteur_sol(p.x, p.y), p.y), atan2(-n.x, -n.y))


func _choc(centre: Vector3, taille: Vector3) -> CollisionShape3D:
	var f := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	f.shape = b
	f.position = centre
	_murs.add_child(f)
	return f


func _point(x: float, y: float, z: float) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(x, y, z)
	_racine.add_child(n)
	return n


func _ajouter(nom: String, noeud: Node3D, libelle: Variant, action: Callable, rayon := 0.5) -> void:
	var i := Interactif.creer(prefixe + nom, noeud, libelle, action)
	i.rayon = rayon
	i.portee = 3.0
	carriere.jeu.interactions.ajouter(i)


func _poser(m: Meubles, parent: Node3D, nom := "Decor") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = m.maillage()
	mi.material_override = matiere()
	parent.add_child(mi)
	return mi


## Dalle de sol rectangulaire (coins a et b), matière `genre` de sol_logement.gdshader.
func _dalle(a: Vector2, b: Vector2, y: float, genre: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for p: Vector2 in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
		st.add_vertex(Vector3(p.x, y, p.y))
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	mi.mesh = st.commit()
	var ma := ShaderMaterial.new()
	ma.shader = load("res://scripts/entreprise/sol_logement.gdshader")
	ma.set_shader_parameter("genre", genre)
	mi.material_override = ma
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_racine.add_child(mi)


func _process(_delta: float) -> void:
	if dedans != "":
		carriere.jeu.ciel.dedans = 1.0   # lumière ambiante des intérieurs (Ciel.regler_heure)
