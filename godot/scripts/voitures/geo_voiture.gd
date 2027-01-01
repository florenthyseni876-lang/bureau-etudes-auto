class_name GeoVoiture
extends RefCounted
## Géométrie en construction (positions, normales, indices, couleurs facultatives) : le noyau du générateur de voitures.
## Portage des outils de js/44b-meca-carrosserie.js (§1 : loft, nappe, tube, ellipsoïde, fusion) et des primitives de three.js
## utilisées par js/44 et js/44c (boîte, cylindre, tore, tour, hélice).
##
## Convention : comme la version web, les triangles sont décrits dans le sens trigonométrique vu de la face visible
## (normale sortante). `vers_surface` les retourne pour Godot (face avant dans le sens horaire).
## Repère de la voiture : +X vers la GAUCHE, +Y en haut, +Z vers l'avant, origine au sol au milieu de la longueur.

const PEU_DE_TRIANGLES := 50    ## en dessous, simplifier ne rapporte rien

var p := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()      ## vide, ou une couleur par sommet (châssis)
var i := PackedInt32Array()


func nb_sommets() -> int:
	return p.size()


func nb_triangles() -> int:
	return i.size() / 3


# ═══════════ Normales ═══════════

## Normales lissées pondérées par l'aire (computeVertexNormals de three.js).
func calculer_normales() -> void:
	n.resize(p.size())
	n.fill(Vector3.ZERO)
	var k := 0
	while k < i.size():
		var a := i[k]
		var b := i[k + 1]
		var d := i[k + 2]
		var f := (p[d] - p[b]).cross(p[a] - p[b])
		n[a] += f
		n[b] += f
		n[d] += f
		k += 3
	for j in n.size():
		var v := n[j]
		n[j] = v.normalized() if v.length_squared() > 1e-20 else Vector3.UP


## Retourne les triangles si la somme des normales ne regarde pas vers `vers` (orienter de js/44b).
func orienter(vers: Vector3) -> void:
	var s := 0.0
	for v in n:
		s += v.dot(vers)
	if s >= 0.0:
		return
	retourner()


## Inverse le sens de tous les triangles (et les normales).
func retourner() -> void:
	var k := 0
	while k < i.size():
		var t := i[k + 1]
		i[k + 1] = i[k + 2]
		i[k + 2] = t
		k += 3
	for j in n.size():
		n[j] = -n[j]


## Même chose vers le haut, pour enchaîner (bouchons et caches tournés du centre vers le bord).
func tete_en_haut() -> GeoVoiture:
	orienter(Vector3.UP)
	return self


# ═══════════ Transformations, couleurs, fusion ═══════════

## Applique une transformation (rotation, translation, mise à l'échelle uniforme) aux positions et aux normales.
func transformer(t: Transform3D) -> GeoVoiture:
	var base_n := t.basis.inverse().transposed()
	for j in p.size():
		p[j] = t * p[j]
	for j in n.size():
		n[j] = (base_n * n[j]).normalized()
	return self


## Translation puis rotation (angles d'Euler dans l'ordre YXZ, comme tf() de js/44b).
func tf(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> GeoVoiture:
	if rot == Vector3.ZERO:
		for j in p.size():
			p[j] += pos
		return self
	return transformer(Transform3D(Basis.from_euler(rot, EULER_ORDER_YXZ), pos))


func colorer(col: Color) -> GeoVoiture:
	c.resize(p.size())
	c.fill(col)
	return self


func copie() -> GeoVoiture:
	var g := GeoVoiture.new()
	g.p = p.duplicate()
	g.n = n.duplicate()
	g.c = c.duplicate()
	g.i = i.duplicate()
	return g


## Ajoute une autre géométrie à celle-ci (indices décalés).
func ajouter(g: GeoVoiture) -> void:
	if g == null or g.p.is_empty():
		return
	var base := p.size()
	if not c.is_empty() or not g.c.is_empty():
		var debut := c.size()
		if g.c.is_empty() or debut < base:
			c.resize(base + g.p.size())
			for k in range(debut, base if not g.c.is_empty() else c.size()):
				c[k] = Color.WHITE
			if not g.c.is_empty():
				c.resize(base)
		if not g.c.is_empty():
			c.append_array(g.c)
	p.append_array(g.p)
	n.append_array(g.n)
	if base == 0:
		i.append_array(g.i)
	else:
		for v in g.i:
			i.append(v + base)


static func fusionner(liste: Array) -> GeoVoiture:
	var o := GeoVoiture.new()
	for g: GeoVoiture in liste:
		o.ajouter(g)
	return o


## Copie simplifiée (simplificateur de Godot) qui s'écarte de l'original d'au plus `ecart` mètres, sans les sommets devenus inutiles.
func simplifier(ecart: float) -> GeoVoiture:
	return niveaux([ecart])[0]


## Plusieurs copies simplifiées en un seul calcul, une par écart permis (croissants).
func niveaux(ecarts: Array) -> Array[GeoVoiture]:
	var l: Array[GeoVoiture] = []
	if i.size() < 3 * PEU_DE_TRIANGLES:
		for _e in ecarts:
			l.append(self)
		return l
	# sens des triangles laissé tel quel (vers_tableaux le retourne pour le moteur) : le simplificateur n'en dépend pas
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = p
	tab[Mesh.ARRAY_NORMAL] = n
	tab[Mesh.ARRAY_INDEX] = i
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, tab)
	im.generate_lods(60.0, 25.0, [])
	var niveau := -1
	for ecart: float in ecarts:
		while niveau + 1 < im.get_surface_lod_count(0) and im.get_surface_lod_size(0, niveau + 1) <= ecart:
			niveau += 1
		l.append(self if niveau < 0 else _garder(im.get_surface_lod_indices(0, niveau)))
	return l


## Cette pièce est-elle le reflet de `g` de l'autre côté de la voiture (mêmes sommets, x opposé) ?
func reflet_de(g: GeoVoiture) -> bool:
	if p.size() != g.p.size() or i.size() != g.i.size() or p.is_empty():
		return false
	for k: int in [0, p.size() / 5, p.size() / 3, p.size() / 2, p.size() * 3 / 4, p.size() - 1]:
		if (p[k] * Vector3(-1, 1, 1)).distance_squared_to(g.p[k]) > 1e-8 or (n[k] * Vector3(-1, 1, 1)).distance_squared_to(g.n[k]) > 1e-4:
			return false
	return true


func reflet() -> GeoVoiture:
	var t := Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	var g := GeoVoiture.new()
	g.p = t * p
	g.n = t * n
	g.c = c.duplicate()
	g.i = i.duplicate()
	g.i.reverse()
	return g


## Ces triangles seulement, avec leurs sommets.
func _garder(idx: PackedInt32Array) -> GeoVoiture:
	var g := GeoVoiture.new()
	var place := PackedInt32Array()
	place.resize(p.size())
	place.fill(-1)
	var nb := 0
	for k in idx.size():
		var v := idx[k]
		if place[v] < 0:
			place[v] = nb
			nb += 1
			g.p.append(p[v])
			g.n.append(n[v])
			if not c.is_empty():
				g.c.append(c[v])
		idx[k] = place[v]
	g.i = idx
	return g


## Tableaux de surface pour Godot (triangles retournés : face avant dans le sens horaire). Sans ressource : utilisable
## depuis un fil de travail.
func vers_tableaux() -> Array:
	var tab := []
	tab.resize(Mesh.ARRAY_MAX)
	tab[Mesh.ARRAY_VERTEX] = p
	tab[Mesh.ARRAY_NORMAL] = n
	if c.size() == p.size():
		tab[Mesh.ARRAY_COLOR] = c
	var idx := i.duplicate()
	idx.reverse()              # le sens de chaque triangle s'inverse, d'un seul bloc
	tab[Mesh.ARRAY_INDEX] = idx
	return tab


## Ajoute la géométrie comme surface d'un ArrayMesh (fil principal).
func vers_surface(mesh: ArrayMesh, mat: Material, nom: String = "") -> void:
	if p.is_empty():
		return
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, vers_tableaux())
	var s := mesh.get_surface_count() - 1
	mesh.surface_set_material(s, mat)
	if nom != "":
		mesh.surface_set_name(s, nom)


func boite_englobante() -> AABB:
	if p.is_empty():
		return AABB()
	var b := AABB(p[0], Vector3.ZERO)
	for v in p:
		b = b.expand(v)
	return b


# ═══════════ Surfaces lissées (js/44b) ═══════════

## Loft : anneaux successifs le long de z. Anneau : {"z": float, "pts": PackedVector2Array, "ferme": bool, "saut": Array}.
## `ferme` : l'anneau se referme ; `saut` : tronçons à ne pas dessiner (fond de caisse ouvert, baies vitrées).
## `sortant` : les faces regardent vers l'extérieur de la caisse (sinon le sens de js/44b, vers l'intérieur).
static func loft(anneaux: Array, sortant: bool = true) -> GeoVoiture:
	var g := GeoVoiture.new()
	var K: int = (anneaux[0].pts as PackedVector2Array).size()
	for r: Dictionary in anneaux:
		var z: float = r.z
		for q: Vector2 in r.pts:
			g.p.append(Vector3(q.x, q.y, z))
	for a_i in anneaux.size() - 1:
		var ra: Dictionary = anneaux[a_i]
		var rb: Dictionary = anneaux[a_i + 1]
		var a := a_i * K
		var b := (a_i + 1) * K
		var ferme: bool = ra.get("ferme", false) and rb.get("ferme", false)
		var sa: Array = ra.get("saut", [])
		var sb: Array = rb.get("saut", [])
		var fin := K if ferme else K - 1
		for j in fin:
			if sa.has(j) or sb.has(j):
				continue
			var j2 := (j + 1) % K
			if sortant:
				g.i.append_array([a + j, a + j2, b + j, b + j, a + j2, b + j2])
			else:
				g.i.append_array([a + j, b + j, a + j2, b + j, b + j2, a + j2])
	g.calculer_normales()
	return g


## Normales d'une surface en grille (`rangs` rangées de K points, comme loft) d'après ses deux tangentes, prises assez loin pour que
## les faces très fines ne comptent pas : un reflet suit la tôle en bande continue au lieu de se casser en dents de scie.
func normales_de_grille(K: int, ferme: bool, ecart_z: float, ecart_j: float) -> void:
	var rangs := p.size() / K
	var sortie := PackedVector3Array()
	sortie.resize(p.size())
	for a in rangs:
		for j in K:
			var c := p[a * K + j]
			var av := a
			while av > 0 and c.distance_squared_to(p[av * K + j]) < ecart_z * ecart_z:
				av -= 1
			var ap := a
			while ap < rangs - 1 and c.distance_squared_to(p[ap * K + j]) < ecart_z * ecart_z:
				ap += 1
			var jm := j
			var jp := j
			for _k in 6:
				if c.distance_squared_to(p[a * K + jm]) < ecart_j * ecart_j:
					jm = posmod(jm - 1, K) if ferme else maxi(0, jm - 1)
				if c.distance_squared_to(p[a * K + jp]) < ecart_j * ecart_j:
					jp = posmod(jp + 1, K) if ferme else mini(K - 1, jp + 1)
			var v := (p[a * K + jp] - p[a * K + jm]).cross(p[ap * K + j] - p[av * K + j])
			var ancienne := n[a * K + j]
			if v.length() < 1e-7:
				sortie[a * K + j] = ancienne
			else:
				v = v.normalized()
				sortie[a * K + j] = v if v.dot(ancienne) >= 0.0 else -v
	n = sortie


## Nappe paramétrée (nu × nv carreaux) : fn(s, t) → Vector3 ; `vers` = direction où doivent regarder les normales.
static func nappe(nu: int, nv: int, fn: Callable, vers: Vector3 = Vector3.ZERO) -> GeoVoiture:
	var g := GeoVoiture.new()
	for a in nu + 1:
		for b in nv + 1:
			g.p.append(fn.call(float(a) / nu, float(b) / nv))
	for a in nu:
		for b in nv:
			var q := a * (nv + 1) + b
			var r := (a + 1) * (nv + 1) + b
			g.i.append_array([q, r, q + 1, r, r + 1, q + 1])
	g.calculer_normales()
	if vers != Vector3.ZERO:
		g.orienter(vers)
	return g


## Tube de section polygonale suivant une ligne brisée (joints de portes, baguettes, ourlets d'aile).
static func tube(pts: PackedVector3Array, rayon: float, cotes: int = 4, vers: Vector3 = Vector3.ZERO) -> GeoVoiture:
	var g := GeoVoiture.new()
	var K := cotes
	var N := pts.size()
	for j in N:
		var a := pts[maxi(0, j - 1)]
		var b := pts[mini(N - 1, j + 1)]
		var t := (b - a).normalized()
		var u := t.cross(Vector3.RIGHT if absf(t.y) > 0.9 else Vector3.UP).normalized()
		var v := t.cross(u).normalized()
		if vers != Vector3.ZERO and u.dot(vers) < 0.0:
			u = -u
			v = -v
		for k in K:
			var an := float(k) / K * TAU
			g.p.append(pts[j] + u * cos(an) * rayon + v * sin(an) * rayon)
	for j in N - 1:
		for k in K:
			var k2 := (k + 1) % K
			var a := j * K + k
			var b := (j + 1) * K + k
			var cc := (j + 1) * K + k2
			var d := j * K + k2
			g.i.append_array([a, b, d, b, cc, d])
	g.calculer_normales()
	# le sens dépend du repère (u, v) : on vérifie que les normales s'écartent de l'axe
	var s := 0.0
	for j in N:
		for k in K:
			s += g.n[j * K + k].dot(g.p[j * K + k] - pts[j])
	if s < 0.0:
		g.retourner()
	return g


# ═══════════ Primitives (équivalents des géométries de three.js) ═══════════

## Boîte w × h × d centrée sur l'origine.
static func boite(w: float, h: float, d: float) -> GeoVoiture:
	var g := GeoVoiture.new()
	var e := Vector3(w, h, d) * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for f: Array in faces:
		var nn: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var base := g.p.size()
		var cen := nn * e
		var eu := u * e
		var ev := v * e
		g.p.append_array([cen - eu - ev, cen - eu + ev, cen + eu + ev, cen + eu - ev])
		g.n.append_array([nn, nn, nn, nn])
		# sens trigonométrique vu de l'extérieur
		if (u.cross(v)).dot(nn) > 0.0:
			g.i.append_array([base, base + 3, base + 2, base, base + 2, base + 1])
		else:
			g.i.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	return g


## Boîte placée et tournée (bxg de js/44b).
static func bxg(w: float, h: float, d: float, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> GeoVoiture:
	return boite(w, h, d).tf(pos, rot)


## Cylindre d'axe Y (rayon haut, rayon bas, hauteur), avec ses fonds (CylinderGeometry).
static func cylindre(r_haut: float, r_bas: float, h: float, seg: int = 12, fonds: bool = true) -> GeoVoiture:
	var g := GeoVoiture.new()
	var pente := (r_bas - r_haut) / maxf(h, 1e-6)
	for k in seg:
		var th := float(k) / seg * TAU
		var s := sin(th)
		var co := cos(th)
		var nn := Vector3(s, pente, co).normalized()
		g.p.append(Vector3(r_haut * s, h * 0.5, r_haut * co))
		g.p.append(Vector3(r_bas * s, -h * 0.5, r_bas * co))
		g.n.append(nn)
		g.n.append(nn)
	for k in seg:
		var a := k * 2
		var b := ((k + 1) % seg) * 2
		g.i.append_array([a, a + 1, b + 1, a, b + 1, b])
	if fonds:
		for haut: bool in [true, false]:
			var r := r_haut if haut else r_bas
			if r <= 0.0:
				continue
			var y := h * 0.5 if haut else -h * 0.5
			var nn := Vector3.UP if haut else Vector3.DOWN
			var centre := g.p.size()
			g.p.append(Vector3(0, y, 0))
			g.n.append(nn)
			for k in seg:
				var th := float(k) / seg * TAU
				g.p.append(Vector3(r * sin(th), y, r * cos(th)))
				g.n.append(nn)
			for k in seg:
				var a := centre + 1 + k
				var b := centre + 1 + (k + 1) % seg
				if haut:
					g.i.append_array([centre, a, b])
				else:
					g.i.append_array([centre, b, a])
	return g


## cyg de js/44b : cylindre placé et tourné.
static func cyg(r1: float, r2: float, h: float, seg: int, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> GeoVoiture:
	return cylindre(r1, r2, h, seg).tf(pos, rot)


static func cyx(r: float, h: float, seg: int, pos: Vector3) -> GeoVoiture:
	return cylindre(r, r, h, seg).tf(pos, Vector3(0, 0, PI * 0.5))


static func cyz(r: float, h: float, seg: int, pos: Vector3) -> GeoVoiture:
	return cylindre(r, r, h, seg).tf(pos, Vector3(PI * 0.5, 0, 0))


## Ellipsoïde de rayons (rx, ry, rz), centré en `pos`, tourné de `lacet` autour de y.
static func ellipsoide(rx: float, ry: float, rz: float, pos: Vector3, lacet: float = 0.0, seg: int = 12) -> GeoVoiture:
	var g := GeoVoiture.new()
	var anneaux := maxi(6, roundi(seg * 0.7))
	for a in anneaux + 1:
		var phi := float(a) / anneaux * PI
		for b in seg:
			var th := float(b) / seg * TAU
			var u := Vector3(-cos(th) * sin(phi), cos(phi), sin(th) * sin(phi))
			g.p.append(Vector3(u.x * rx, u.y * ry, u.z * rz))
			g.n.append(Vector3(u.x / rx, u.y / ry, u.z / rz).normalized())
	for a in anneaux:
		for b in seg:
			var b2 := (b + 1) % seg
			var q := a * seg + b
			var r := a * seg + b2
			var s := (a + 1) * seg + b
			var t := (a + 1) * seg + b2
			g.i.append_array([q, s, r, r, s, t])
	_corriger_sens(g)
	return g.tf(pos, Vector3(0, lacet, 0))


## Tore de grand rayon R et de petit rayon r, dans le plan XY (axe Z), comme TorusGeometry.
static func tore(R: float, r: float, seg_r: int = 6, seg_t: int = 16) -> GeoVoiture:
	var g := GeoVoiture.new()
	for a in seg_r:
		var v := float(a) / seg_r * TAU
		for b in seg_t:
			var u := float(b) / seg_t * TAU
			var centre := Vector3(R * cos(u), R * sin(u), 0)
			var q := Vector3((R + r * cos(v)) * cos(u), (R + r * cos(v)) * sin(u), r * sin(v))
			g.p.append(q)
			g.n.append((q - centre).normalized())
	for a in seg_r:
		for b in seg_t:
			var a2 := (a + 1) % seg_r
			var b2 := (b + 1) % seg_t
			var q := a * seg_t + b
			var r2 := a2 * seg_t + b
			var s := a2 * seg_t + b2
			var t := a * seg_t + b2
			g.i.append_array([q, r2, t, r2, s, t])
	_corriger_sens(g)
	return g


## Solide de révolution autour de Y : profil [(rayon, y)…] (LatheGeometry), sans couture.
static func tour(profil: PackedVector2Array, seg: int = 12) -> GeoVoiture:
	var g := GeoVoiture.new()
	var np := profil.size()
	for k in seg:
		var phi := float(k) / seg * TAU
		var s := sin(phi)
		var co := cos(phi)
		for q in profil:
			g.p.append(Vector3(q.x * s, q.y, q.x * co))
	for k in seg:
		var k2 := (k + 1) % seg
		for j in np - 1:
			var a := k * np + j
			var b := k2 * np + j
			g.i.append_array([a, b, a + 1, b, b + 1, a + 1])
	g.calculer_normales()
	return g


## Hélice (ressort) d'axe Y : R rayon d'enroulement, r rayon du fil.
static func helice(R: float, r: float, tours: float, longueur: float, seg: int = 7) -> GeoVoiture:
	var ns := maxi(8, roundi(tours * seg))
	var pts := PackedVector3Array()
	for k in ns + 1:
		var t := float(k) / ns
		var an := t * tours * TAU
		pts.append(Vector3(cos(an) * R, t * longueur, sin(an) * R))
	return tube(pts, r, 4)


## Oriente une primitive fermée et centrée : les normales doivent s'écarter de son centre.
static func _corriger_sens(g: GeoVoiture) -> void:
	var k := 0
	var s := 0.0
	while k < g.i.size():
		var a := g.p[g.i[k]]
		var b := g.p[g.i[k + 1]]
		var d := g.p[g.i[k + 2]]
		s += (b - a).cross(d - a).dot((a + b + d) / 3.0)
		k += 3
	if s < 0.0:
		k = 0
		while k < g.i.size():
			var t := g.i[k + 1]
			g.i[k + 1] = g.i[k + 2]
			g.i[k + 2] = t
			k += 3


## Oriente une géométrie pour que l'axe Y local suive la direction `dir`, puis la place en `pos`.
func aligner(pos: Vector3, dir: Vector3) -> GeoVoiture:
	var d := dir.normalized()
	var q := Quaternion(Vector3.UP, d) if d.dot(Vector3.UP) > -0.9999 else Quaternion(Vector3.RIGHT, PI)
	return transformer(Transform3D(Basis(q), pos))
