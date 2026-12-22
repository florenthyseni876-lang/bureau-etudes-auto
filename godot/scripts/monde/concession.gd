class_name Concession
extends Node3D
## Concession « vitrine » du centre-ville (js/45k : vitrine) : hall vitré au fond avec ses voitures neuves, atelier des
## occasions à côté, parking d'exposition devant (voitures neuves face à la rue), places des occasions marquées, place
## de livraison, drapeaux et totem au bord de la rue. Aucun logo : les noms des marques en lettres (js/42d).
##
## Repère local (Monde.local_concession) : origine au milieu du bord de rue, +z vers le fond, x le long de la rue.
## API : zone_id, places_occasions (Array de {position, cap}, monde), livraison (Vector3), vendeur (Vector3), hall.

var zone_id := ""
var zone: Dictionary
var c: Dictionary
var plan: Dictionary
var places_occasions: Array[Dictionary] = []
var livraison := Vector3.ZERO
var vendeur := Vector3.ZERO


## Construction par tranches (régions, à l'approche) : à régler avant l'ajout à la scène ; `fini` est émis à la fin.
signal fini
var progressif := false
var construit := false


## Entre deux étapes : rend la main si la construction est progressive.
func _souffler() -> void:
	if progressif:
		await Regions.instance.tranche()


func _ready() -> void:
	zone = Monde.zone(zone_id)
	c = zone.concession
	plan = Monde.plan_concession(c)
	var n: Vector2 = Monde.COTES[c.cote]
	position = Monde.local_concession(c, 0, 0)
	rotation.y = atan2(n.x, n.y)
	livraison = to_global(_l(plan.livraison.x, plan.livraison.y))
	vendeur = to_global(_l(plan.vendeur.x, plan.vendeur.y))
	var murs := Node3D.new()
	murs.name = "Collisions"
	add_child(murs)
	_sol()
	_hall(murs)
	await _souffler()
	_atelier(murs)
	await _souffler()
	_parking(murs)
	await _souffler()
	_rue(murs)
	await _souffler()
	if progressif:
		await Outils3D.fusionner_par_tranches(self)
	else:
		Outils3D.fusionner(self)
	construit = true
	fini.emit()


func _l(x: float, z: float, y: float = 0.0) -> Vector3:
	return Vector3(x, y, z)


func M(col: Color, r: float = 0.7, m: float = 0.0, e: float = 0.0) -> StandardMaterial3D:
	return Outils3D.materiau(col, r, m, e)


func _sol() -> void:
	# enrobé du parking (léger relief sur la pelouse) et bordures
	var W: float = c.W
	var Dp: float = c.Dp
	Outils3D.boite(self, Vector3(W, 0.04, Dp - 1.0), _l(0, 0.5 + (Dp - 1.0) * 0.5, 0.02), M(Color(0.2, 0.2, 0.21), 0.9)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(self, Vector3(0.25, 0.14, Dp), _l(s * W * 0.5, Dp * 0.5, 0.07), M(Color(0.78, 0.77, 0.74), 0.8))


func _hall(murs: Node3D) -> void:
	var x0: float = plan.sx0
	var x1: float = plan.sx1
	var z0: float = plan.zb0
	var z1: float = plan.zb1
	var hh: float = plan.Hs
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var blanc := M(Color(0.92, 0.92, 0.9), 0.6)
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(0.55, 0.7, 0.8, 0.3)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.04
	verre.metallic = 0.4
	# sol carrelé clair, fond et côtés pleins, façade entièrement vitrée avec meneaux
	Outils3D.boite(self, Vector3(x1 - x0, 0.06, z1 - z0), _l(cx, cz, 0.03), M(Color(0.86, 0.86, 0.84), 0.25)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Outils3D.boite(self, Vector3(x1 - x0, hh, 0.3), _l(cx, z1, hh * 0.5), blanc)
	Outils3D.boite(self, Vector3(0.3, hh, z1 - z0), _l(x0, cz, hh * 0.5), blanc)
	Outils3D.mur(murs, Vector3(x1 - x0, hh, 0.3), _l(cx, z1, hh * 0.5))
	Outils3D.mur(murs, Vector3(0.3, hh, z1 - z0), _l(x0, cz, hh * 0.5))
	var porte: Vector2 = plan.porte
	var v := Outils3D.boite(self, Vector3(x1 - x0, hh - 1.4, 0.04), _l(cx, z0, (hh - 1.4) * 0.5 + 0.1), verre)
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# vitrage : un mur de collision de chaque côté de la porte d'entrée
	var g := porte.x - 1.2 - x0
	Outils3D.mur(murs, Vector3(g, hh, 0.2), _l(x0 + g * 0.5, z0, hh * 0.5))
	Outils3D.mur(murs, Vector3(x1 - porte.x - 1.2, hh, 0.2), _l((porte.x + 1.2 + x1) * 0.5, z0, hh * 0.5))
	var alu := M(Color(0.8, 0.82, 0.85), 0.35, 0.8)
	var nb := int((x1 - x0) / 2.6)
	for i in nb + 1:
		var x := x0 + (x1 - x0) * i / nb
		if absf(x - porte.x) < 1.2:
			continue
		Outils3D.boite(self, Vector3(0.1, hh - 1.4, 0.12), _l(x, z0, (hh - 1.4) * 0.5 + 0.1), alu)
	for s: float in [-1.2, 1.2]:
		Outils3D.boite(self, Vector3(0.12, 2.6, 0.14), _l(porte.x + s, z0, 1.3), alu)
	Outils3D.boite(self, Vector3(2.5, 0.12, 0.14), _l(porte.x, z0, 2.6), alu)
	# bandeau d'enseigne au nom des marques (sur toute la largeur), toit, auvent de l'entrée
	var bande := Outils3D.boite(self, Vector3(x1 - x0 + 0.4, 1.4, 0.4), _l(cx, z0, hh - 0.6), M(Monde.couleur(c.bande), 0.5))
	bande.name = "Bandeau"
	# le bandeau est bas : les marques seules (le nom de la maison est sur le totem)
	var e := Enseigne.creer(self, String(c.marques), "", Monde.couleur(c.fond), Monde.couleur(c.texte), minf(x1 - x0 - 2.0, 16.0), 1.15)
	e.position = _l(cx, z0 - 0.22, hh - 0.6)
	e.rotation.y = PI
	Outils3D.boite(self, Vector3(x1 - x0 + 0.6, 0.3, z1 - z0 + 0.6), _l(cx, cz, hh + 0.15), M(Color(0.23, 0.24, 0.26), 0.9))
	Outils3D.boite(self, Vector3(4.0, 0.14, 2.0), _l(porte.x, z0 - 1.0, 3.0), M(Monde.couleur(c.bande), 0.5))
	# éclairage du hall (dalles lumineuses) et voitures neuves sur des estrades
	for i in 3:
		Outils3D.boite(self, Vector3(1.2, 0.04, 1.2), _l(x0 + (x1 - x0) * (i + 0.5) / 3.0, cz, hh - 0.04), M(Color(1, 0.98, 0.94), 0.3, 0.0, 3.0))
	var couleurs: Array = c.hall
	for i in couleurs.size():
		var px := x0 + (x1 - x0) * (i + 0.5) / couleurs.size()
		Outils3D.cylindre(self, 2.3, 0.1, _l(px, cz + 0.6, 0.11), M(Color(0.82, 0.82, 0.86), 0.25, 0.3), 28)
		_voiture(px, cz + 0.6, 0.12, 0.6 - 0.6 * i, Monde.couleur(couleurs[i]), murs)
	var l := OmniLight3D.new()
	l.position = _l(cx, cz, hh - 0.8)
	l.omni_range = 14.0
	l.light_energy = 1.4
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	add_child(l)


func _atelier(murs: Node3D) -> void:
	var x0: float = plan.ax0
	var x1: float = plan.ax1
	var z0: float = plan.zb0
	var z1: float = plan.zb1
	var hh: float = plan.Ha
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var bardage := M(Color(0.58, 0.6, 0.63), 0.5, 0.4)
	Outils3D.boite(self, Vector3(x1 - x0, hh, z1 - z0), _l(cx, cz, hh * 0.5), bardage)
	Outils3D.mur(murs, Vector3(x1 - x0, hh, z1 - z0), _l(cx, cz, hh * 0.5))
	Outils3D.boite(self, Vector3(x1 - x0 + 0.3, 0.25, z1 - z0 + 0.3), _l(cx, cz, hh + 0.12), M(Color(0.23, 0.24, 0.26), 0.9))
	# porte sectionnelle fermée (nervures) et enseigne « Atelier · Occasions »
	var pw := minf(4.2, x1 - x0 - 2.0)
	Outils3D.boite(self, Vector3(pw, 3.6, 0.06), _l(cx, z0 - 0.04, 1.8), M(Color(0.86, 0.87, 0.88), 0.45, 0.4))
	for k in 6:
		Outils3D.boite(self, Vector3(pw, 0.04, 0.08), _l(cx, z0 - 0.06, 0.3 + k * 0.6), M(Color(0.6, 0.62, 0.65), 0.4, 0.6))
	var e := Enseigne.creer(self, "ATELIER · OCCASIONS", "", Monde.couleur(c.bande), Color.WHITE, pw + 1.0, 0.6, true, 80.0)
	e.position = _l(cx, z0 - 0.1, 4.25)
	e.rotation.y = PI


## Parking : voitures neuves face à la rue, places des occasions (lignes), place de livraison.
func _parking(murs: Node3D) -> void:
	var blanc := M(Color(0.9, 0.9, 0.86), 0.7)
	var couleurs: Array = c.expo
	var W: float = c.W
	# exposition : rangée face à la rue, 4 voitures
	for i in couleurs.size():
		var x := -W * 0.5 + 4.0 + i * 4.2
		_voiture(x, 4.5, 0.0, PI, Monde.couleur(couleurs[i]), murs)
	# occasions : 8 places en épi le long du hall et de l'atelier
	for i in 8:
		var x := -W * 0.5 + 3.0 + i * 3.0
		var z: float = plan.zb0 - 6.0
		Outils3D.boite(self, Vector3(0.12, 0.012, 5.0), _l(x - 1.5, z, 0.045), blanc).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		places_occasions.append({"position": to_global(_l(x, z)), "cap": rotation.y})
	Outils3D.boite(self, Vector3(0.12, 0.012, 5.0), _l(-W * 0.5 + 3.0 + 8 * 3.0 - 1.5, plan.zb0 - 6.0, 0.045), blanc)
	# place de livraison (cadre jaune)
	var jaune := M(Color(0.95, 0.75, 0.1), 0.6)
	var lv: Vector2 = plan.livraison
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(self, Vector3(0.14, 0.012, 5.2), _l(lv.x + s * 1.35, lv.y, 0.046), jaune)
		Outils3D.boite(self, Vector3(2.84, 0.012, 0.14), _l(lv.x, lv.y + s * 2.6, 0.046), jaune)
	var t := Enseigne.texte(self, "LIVRAISON", Color(0.95, 0.75, 0.1), 0.35, 2.4, 40.0)
	t.position = _l(lv.x, lv.y - 1.6, 0.06)
	t.rotation = Vector3(-PI * 0.5, PI, 0)


## Bord de rue : totem aux noms des marques, mâts à drapeaux.
func _rue(murs: Node3D) -> void:
	var W: float = c.W
	var totem := Node3D.new()
	totem.position = _l(W * 0.5 - 2.0, 1.2)
	totem.rotation.y = PI
	add_child(totem)
	Outils3D.boite(totem, Vector3(1.6, 5.0, 0.5), Vector3(0, 2.5, 0), M(Monde.couleur(c.bande), 0.5))
	var marques: PackedStringArray = String(c.marques).split(" · ")
	for i in marques.size():
		var p := Enseigne.creer(totem, marques[i], "", Monde.couleur(c.fond), Monde.couleur(c.texte), 1.4, 0.6, true, 120.0)
		p.position = Vector3(0, 4.2 - i * 0.8, 0.27)
	var nom := Enseigne.creer(totem, String(c.nom).get_slice(" · ", 0), "", Monde.couleur(c.bande), Color(0.92, 0.92, 0.9), 1.4, 0.5, true, 120.0)
	nom.position = Vector3(0, 4.2 - marques.size() * 0.8, 0.27)
	Outils3D.poteau(murs, 0.8, 5.0, totem.position + Vector3(0, 2.5, 0))
	for i in 4:
		var f := Node3D.new()
		f.position = _l(-W * 0.5 + 2.0 + i * 3.5, 1.0)
		add_child(f)
		Outils3D.cylindre(f, 0.05, 7.0, Vector3(0, 3.5, 0), M(Color(0.8, 0.82, 0.85), 0.3, 0.8), 6)
		Outils3D.boite(f, Vector3(0.9, 1.6, 0.02), Vector3(0.48, 5.9, 0), M(Monde.couleur(c.fond) if i % 2 == 0 else Monde.couleur(c.bande), 0.6))


## Voiture d'exposition : la carrosserie du prototype (les modèles du lot 1 la remplaceront), sans physique.
func _voiture(x: float, z: float, y: float, cap: float, couleur: Color, murs: Node3D) -> void:
	var car := Carrosserie.new()
	car.position = _l(x, z, y)
	car.rotation.y = cap
	add_child(car)
	car.construire(couleur)
	for ph in car.phares:
		ph.visible = false
	# les versions proche et lointaine de la carrosserie gardent leurs distances ; rien au-delà de 110 m
	for n: Node in car.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		gi.visibility_range_end = minf(gi.visibility_range_end, 110.0) if gi.visibility_range_end > 0.0 else 110.0
		if String(car.get_path_to(gi)).begins_with("Roue"):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # celle de la caisse suffit
	Outils3D.mur(murs, Vector3(1.9, 1.4, 4.4), car.position + Vector3(0, 0.7, 0)).rotation.y = cap
