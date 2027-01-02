class_name ChantierMarque
extends SiegeMarque
## Terrain réservé pour une marque à venir (TerrainReserve) : 1, « Ici bientôt » à la place d'« À vendre » ; 2, clôture, pelleteuse et
## fondations ; 3, charpente du hall et des bureaux. Même repère, mêmes volumes que l'usine qui viendra (SiegeMarque). Le devant reste libre.

const CLOTURE := 13.0                              ## v : le chantier est derrière
const BETON := Color(0.62, 0.61, 0.58)
const ENGIN := Color(0.9, 0.62, 0.08)

var etape := 1


static func dresser(jeu: Jeu, p_marque: String, p_etape: int) -> ChantierMarque:
	var s := ChantierMarque.new()
	s.name = "ChantierMarque"
	s.marque = p_marque
	s.etape = p_etape
	s._jeu = jeu
	s._ville = jeu.ville
	s._zone = Monde.zone("terrain")
	jeu.add_child(s)
	s._construire()
	if p_etape >= 2:
		s._degager(jeu)
	return s


func _construire() -> void:
	_murs = Node3D.new()
	_murs.name = "Collisions"
	add_child(_murs)
	var portique := Enseigne.creer(self, "ICI BIENTÔT", marque.to_upper(), FOND, Color.WHITE, 9.0, 1.7, true)
	portique.name = "Portique"
	_ville._poser_sur_facade(portique, _zone, float(_zone.H) + 1.6, 0.3)
	Outils3D.fusionner(portique)
	if etape < 2:
		return
	var b := Batiments.new()
	b.materiau_facade = _ville.batiments.materiau_facade
	_cloturer(b)
	_fondations(b)
	if etape >= 3:
		_charpente(b, HALL, H_HALL, 5.5, [H_HALL])
		_charpente(b, BUREAUX, H_BUREAUX, 6.0, [3.5, 7.0, H_BUREAUX])
		for i in 8:                        # pannes du toit du hall
			b.uni(_p(HALL.get_center().x, HALL.position.y + 1.5 + i * 3.0, H_HALL + 0.2), _t(HALL.size.x, 0.16, 0.14), ACIER)
	b.terminer(self)
	_pelleteuse()


## Panneaux pleins d'un bord à l'autre du terrain : on regarde, on n'entre pas.
func _cloturer(b: Batiments) -> void:
	for i in 12:
		var u := -16.5 + i * 3.0
		b.uni(_p(u, CLOTURE, 0.95), _t(2.9, 1.5, 0.06), Color(0.86, 0.87, 0.88) if i % 2 else FOND)
		b.uni(_p(u - 1.5, CLOTURE, 1.0), _t(0.1, 2.0, 0.1), ACIER)
	Outils3D.mur(_murs, _t(36.0, 2.4, 0.3), _p(0.0, CLOTURE, 1.2))


func _fondations(b: Batiments) -> void:
	for r: Rect2 in [HALL, BUREAUX]:
		var c := r.get_center()
		b.uni(_p(c.x, c.y + 0.6, 0.15), _t(r.size.x - 0.4, 0.3, r.size.y - 1.6), BETON)
		if etape >= 3:
			continue
		for i in 4:                        # fers en attente, le long du bord
			for v: float in [r.position.y + 1.6, c.y, r.end.y - 0.6]:
				b.uni(_p(r.position.x + 1.5 + i * (r.size.x - 3.0) / 3.0, v, 0.85), _t(0.28, 1.2, 0.28), Color(0.42, 0.22, 0.13))


## Poteaux sur le pourtour et poutres à chaque hauteur donnée.
func _charpente(b: Batiments, r: Rect2, h: float, pas: float, niveaux: Array) -> void:
	var nu := ceili(r.size.x / pas)
	var nv := ceili(r.size.y / pas)
	for i in nu + 1:
		for k in nv + 1:
			if i in [0, nu] or k in [0, nv]:
				b.uni(_p(r.position.x + 0.3 + i * (r.size.x - 0.6) / nu, r.position.y + 1.0 + k * (r.size.y - 1.4) / nv, h * 0.5), _t(0.3, h, 0.3), ACIER)
	for y: float in niveaux:
		for i in nu + 1:
			b.uni(_p(r.position.x + 0.3 + i * (r.size.x - 0.6) / nu, r.get_center().y + 0.3, y), _t(0.22, 0.34, r.size.y - 1.4), ACIER)
		for k: int in [0, nv]:
			b.uni(_p(r.get_center().x, r.position.y + 1.0 + k * (r.size.y - 1.4) / nv, y), _t(r.size.x - 0.6, 0.34, 0.22), ACIER)


## Devant les fondations, à gauche de l'entrée : chenilles, tourelle, bras replié, et son tas de terre.
func _pelleteuse() -> void:
	var n := Node3D.new()
	n.name = "Pelleteuse"
	add_child(n)
	n.position = _p(-12.5, 8.0)
	n.rotation.y = (PI * 0.5 if _t(1, 0, 0).z > 0.5 else 0.0) + 0.35
	var jaune := Outils3D.materiau(ENGIN, 0.6)
	var noir := Outils3D.materiau(Color(0.07, 0.07, 0.08), 0.9)
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(n, Vector3(3.4, 0.75, 0.55), Vector3(0, 0.38, s * 1.0), noir)
	Outils3D.boite(n, Vector3(2.7, 0.95, 2.1), Vector3(-0.3, 1.35, 0), jaune)
	Outils3D.boite(n, Vector3(1.1, 1.25, 0.95), Vector3(0.6, 2.3, -0.5), Outils3D.materiau(Color(0.16, 0.2, 0.24), 0.25, 0.2))
	Outils3D.boite(n, Vector3(1.2, 0.1, 1.05), Vector3(0.6, 2.97, -0.5), jaune)
	var fleche := Outils3D.boite(n, Vector3(3.6, 0.4, 0.34), Vector3(2.4, 2.9, 0.4), jaune)
	fleche.rotation.z = 0.62
	var bras := Outils3D.boite(n, Vector3(2.7, 0.3, 0.28), Vector3(4.45, 2.85, 0.4), jaune)
	bras.rotation.z = -1.15
	var godet := Outils3D.boite(n, Vector3(0.8, 0.75, 1.0), Vector3(4.95, 1.25, 0.4), noir)
	godet.rotation.z = -0.4
	Outils3D.fusionner(n)
	Outils3D.mur(_murs, Vector3(4.0, 3.0, 3.0), n.position + Vector3(0, 1.5, 0), n.rotation.y)
	var tas := Outils3D.cylindre(self, 2.0, 1.3, _p(-6.5, 10.4, 0.65), Outils3D.materiau(Color(0.34, 0.25, 0.17), 1.0), 14)
	(tas.mesh as CylinderMesh).top_radius = 0.25
	Outils3D.mur(_murs, Vector3(2.4, 1.3, 2.4), tas.position)


## Rien de la cour d'une usine : ni voitures garées, ni lampadaires.
func _process(_delta: float) -> void:
	pass


## Seul l'arrière du terrain est pris.
func _dedans(p: Vector3) -> bool:
	var r := Monde.emprise(_zone)
	var n: Vector2 = _zone.n
	var fond := (Vector2(p.x, p.z) - Vector2(_p(0, CLOTURE - 2.0).x, _p(0, CLOTURE - 2.0).z)).dot(n) < 0.0
	return r.has_point(Vector2(p.x, p.z)) and p.y < H_BUREAUX and (fond or Vector2(p.x, p.z).distance_to(Vector2(_p(-12.5, 8.0).x, _p(-12.5, 8.0).z)) < 5.0)
