class_name Concession
extends Node3D
## Concession « vitrine » du centre-ville (js/45k : vitrine) : hall vitré au fond avec ses voitures neuves, atelier des
## occasions à côté, parking d'exposition devant (voitures neuves face à la rue), places des occasions marquées, place
## de livraison, drapeaux et totem au bord de la rue. Aucun logo : les noms des marques en lettres (js/42d).
##
## Repère local (Monde.local_concession) : origine au milieu du bord de rue, +z vers le fond, x le long de la rue.
## API : zone_id, places_occasions (Array de {position, cap}, monde), places_neuves, livraison (Vector3), vendeur (Vector3), hall.

var zone_id := ""
var zone: Dictionary
var c: Dictionary
var plan: Dictionary
var places_occasions: Array[Dictionary] = []
var places_neuves := {"hall": [], "expo": []}   ## {pos, cap} dans le repère de la concession
var livraison := Vector3.ZERO
var vendeur := Vector3.ZERO
var conseiller := Vector3.INF     ## siège du conseiller au bureau de vente (INF : pas de bureau)
var vers_clients := Vector3.ZERO  ## du conseiller vers les sièges des clients


## Construction par tranches (régions, à l'approche) : à régler avant l'ajout à la scène ; `fini` est émis à la fin.
signal fini   ## aussi émis en cas d'abandon : celui qui attend doit sortir lui aussi
var progressif := false
var construit := false


## Entre deux étapes : rend la main si la construction est progressive ; faux si la partie se ferme (abandonner).
func _souffler() -> bool:
	return not progressif or await Regions.instance.tranche()


func _ready() -> void:
	await _construire()
	fini.emit()
	if construit:
		Partie.emettre("monde:concession_construite", {"zone": zone_id})


func _construire() -> void:
	add_to_group("concessions")
	visible = not progressif       # montrée une fois regroupée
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
	if c.get("style", "") == "campagne":
		_campagne(murs)
		if not await _souffler():
			return
	else:
		_sol()
		await _hall(murs)
		if not await _souffler():
			return
		_atelier(murs)
		if not await _souffler():
			return
		_parking(murs)
		if not await _souffler():
			return
		_rue(murs)
		if not await _souffler():
			return
	if progressif:
		await Outils3D.fusionner_par_tranches(self)
		if Regions.ferme():
			return
	else:
		Outils3D.fusionner(self)
	visible = true
	construit = true


func _l(x: float, z: float, y: float = 0.0) -> Vector3:
	return Vector3(x, y, z)


func M(col: Color, r: float = 0.7, m: float = 0.0, e: float = 0.0) -> StandardMaterial3D:
	return Outils3D.materiau(col, r, m, e)


func _sol() -> void:
	# enrobé du parking (léger relief sur la pelouse) et bordures
	var W: float = c.W
	var Dp: float = c.Dp
	Outils3D.boite(self, Vector3(W, 0.04, Dp - 1.0), _l(0, 0.5 + (Dp - 1.0) * 0.5, 0.02), M(Color(0.2, 0.2, 0.21), 0.9)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_entree(M(Color(0.2, 0.2, 0.21), 0.9))
	for s: float in [-1.0, 1.0]:
		Outils3D.boite(self, Vector3(0.25, 0.14, Dp), _l(s * W * 0.5, Dp * 0.5, 0.07), M(Color(0.78, 0.77, 0.74), 0.8))


## Hors de la ville, le terrain est en retrait de la route : une entrée de 7 m la rejoint (js/45k).
func _entree(mat: Material) -> void:
	if c.get("region", "centre") == "centre":
		return
	var x: float = plan.livraison.x if c.get("style", "") != "campagne" else 4.0
	var k := 0.0
	while k < 24.0:
		var q := Monde.local_concession(c, x, -k)
		if not Regions.instance.reseau.plus_proche(q.x, q.z).is_empty():
			break
		k += 0.5
	if k > 0.5 and k < 24.0:
		Outils3D.boite(self, Vector3(7, 0.04, k + 0.4), _l(x, -k * 0.5 + 0.2, 0.018), mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	Outils3D.boite(self, Vector3(x1 - x0, 0.06, z1 - z0), _l(cx, cz, 0.03), M(Color(0.86, 0.86, 0.84), 0.25, 0.0, 0.1)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var use := Outils3D.mur_exterieur(blanc.albedo_color, hh, blanc.roughness)
	Outils3D.boite(self, Vector3(x1 - x0, hh, 0.3), _l(cx, z1, hh * 0.5), use)
	Outils3D.boite(self, Vector3(0.3, hh, z1 - z0), _l(x0, cz, hh * 0.5), use)
	# fond du hall un peu lumineux : la vitrine reste éclairée la nuit, même vue de loin
	Outils3D.boite(self, Vector3(x1 - x0 - 0.3, hh - 0.6, 0.02), _l(cx, z1 - 0.17, hh * 0.5), M(Color(1.0, 0.95, 0.86), 0.7, 0.0, 0.22))
	Outils3D.boite(self, Vector3(0.02, hh - 0.6, z1 - z0 - 0.3), _l(x0 + 0.17, cz, hh * 0.5), M(Color(1.0, 0.95, 0.86), 0.7, 0.0, 0.22))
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
	# filets lumineux au-dessus et au-dessous du bandeau, discrets le jour
	for y: float in [hh + 0.12, hh - 1.34]:
		Outils3D.boite(self, Vector3(x1 - x0 + 0.42, 0.07, 0.06), _l(cx, z0 - 0.22, y), M(Color(0.96, 0.97, 1.0), 0.4, 0.0, 0.85)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Outils3D.boite(self, Vector3(x1 - x0 + 0.6, 0.3, z1 - z0 + 0.6), _l(cx, cz, hh + 0.15), M(Color(0.23, 0.24, 0.26), 0.9))
	Outils3D.boite(self, Vector3(4.0, 0.14, 2.0), _l(porte.x, z0 - 1.0, 3.0), M(Monde.couleur(c.bande), 0.5))
	# éclairage du hall (dalles lumineuses) et voitures neuves sur des estrades
	for i in 3:
		Outils3D.boite(self, Vector3(1.2, 0.04, 1.2), _l(x0 + (x1 - x0) * (i + 0.5) / 3.0, cz, hh - 0.04), M(Color(1, 0.98, 0.94), 0.3, 0.0, 3.0))
	var couleurs: Array = c.hall
	for i in couleurs.size():
		var px := x0 + (x1 - x0) * (i + 0.5) / couleurs.size()
		Outils3D.cylindre(self, 2.3, 0.1, _l(px, cz + 0.6, 0.11), M(Color(0.82, 0.82, 0.86), 0.25, 0.3), 28)
		_place_neuve("hall", px, cz + 0.6, 0.16, PI + 0.6 - 0.6 * i, murs)
	# bureau de vente à droite de l'entrée, tourné vers la porte
	var bv := Node3D.new()
	bv.position = _l(porte.x + 4.3, z0 + 1.5, 0.06)
	bv.rotation.y = -PI * 0.5
	add_child(bv)
	PosteAccueil.bureau_de_vente(bv, Monde.couleur(c.fond))
	conseiller = to_global(bv.transform * Vector3(0, 0, -0.68))
	vers_clients = global_basis * (bv.basis * Vector3(0, 0, 2.0))
	Outils3D.mur(murs, Vector3(0.9, 1.1, 1.7), _l(porte.x + 4.3, z0 + 1.5, 0.6))
	if not await _souffler():
		return
	var deja := get_child_count()
	await SalonConcession.meubler(self, plan, c, murs, Vitrines.neuves(zone_id, "hall"), _souffler)
	Outils3D.limiter_la_portee(self, deja, HallVitre.PORTEE_MEUBLES)
	var l := OmniLight3D.new()
	l.position = _l(cx, cz, hh - 0.8)
	l.omni_range = 19.0
	l.light_energy = 3.2
	l.distance_fade_enabled = true
	l.distance_fade_begin = 120.0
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
	var bardage := Outils3D.mur_exterieur(Color(0.58, 0.6, 0.63), hh, 0.5, 0.4)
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
		_place_neuve("expo", x, 4.5, 0.04, PI, murs)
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


## Place d'une voiture neuve exposée (`ou` : hall ou expo) ; la voiture est posée par Vitrines (scripts/carriere/vitrines.gd).
func _place_neuve(ou: String, x: float, z: float, y: float, cap: float, murs: Node3D) -> void:
	places_neuves[ou].append({"pos": _l(x, z, y), "cap": cap})
	Outils3D.mur(murs, Vector3(1.9, 1.4, 4.4), _l(x, z, y + 0.7)).rotation.y = cap


## Garage d'occasions de campagne (js/45k) : maison de village, cour de gravier, ardoise des prix, fanions.
func _campagne(murs: Node3D) -> void:
	var W: float = c.W
	var Dp: float = c.Dp
	var gravier := M(Color(0.62, 0.58, 0.5), 0.98)
	Outils3D.boite(self, Vector3(W, 0.05, Dp - 0.6), _l(0, Dp * 0.5, 0.02), gravier).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_entree(gravier)
	var cx: float = (plan.bx0 + plan.bx1) * 0.5
	var cz: float = (plan.zb0 + plan.zb1) * 0.5
	var mur := M(Color("eadcc0"), 0.9)
	var vert := M(Color("2f6a32"), 0.6)
	var tuile := M(Color("a85a40"), 0.9)
	Outils3D.boite(self, Vector3(12, 4.4, 9), _l(cx, cz, 2.2), mur)
	Outils3D.boite(self, Vector3(12.1, 0.6, 9.1), _l(cx, cz, 0.3), M(Color(0.6, 0.56, 0.5), 0.95))
	Outils3D.mur(murs, Vector3(12, 4.4, 9), _l(cx, cz, 2.2))
	for s: float in [-1.0, 1.0]:
		var pan := Outils3D.boite(self, Vector3(13.0, 0.18, 5.7), _l(cx, cz + s * 2.5, 5.35), tuile)
		pan.rotation.x = s * 0.4
	# pignons en gradins fins : le triangle sous le toit
	for k in 8:
		Outils3D.boite(self, Vector3(12, 0.26, 9.0 - k * 1.1), _l(cx, cz, 4.5 + k * 0.24), mur)
	Outils3D.boite(self, Vector3(1.1, 2.2, 0.08), _l(cx, plan.zb0 - 0.03, 1.1), vert)
	for x: float in [-3.8, 3.8]:
		Outils3D.boite(self, Vector3(1.3, 1.3, 0.06), _l(cx + x, plan.zb0 - 0.03, 1.7), M(Color(0.15, 0.2, 0.26), 0.2))
		for s: float in [-0.95, 0.95]:
			Outils3D.boite(self, Vector3(0.5, 1.4, 0.07), _l(cx + x + s, plan.zb0 - 0.05, 1.7), vert)
	var e := Enseigne.creer(self, "OCCASIONS DE VALCOMBE", "Garage Bonnet · achat · vente · reprise", Monde.couleur(c.fond), Monde.couleur(c.texte), 9.0, 1.3)
	e.position = _l(cx, plan.zb0 - 0.12, 3.5)
	e.rotation.y = PI
	var bois := M(Color("5a4a3a"), 0.9)
	Outils3D.boite(self, Vector3(0.08, 1.2, 0.08), _l(W * 0.5 - 2.6, 1.6, 0.6), bois)
	var a := Enseigne.creer(self, "PRIX CHOC", "dès 1 500 €", Color(0.13, 0.17, 0.15), Color(0.95, 0.95, 0.9), 1.6, 1.0, false, 60.0)
	a.position = _l(W * 0.5 - 2.6, 1.5, 1.6)
	a.rotation.y = PI
	for s: float in [-1.0, 1.0]:
		Outils3D.cylindre(self, 0.05, 4.0, _l(s * (W * 0.5 - 0.6), 0.8, 2.0), bois, 8)
	Outils3D.boite(self, Vector3(W - 1.2, 0.03, 0.03), _l(0, 0.8, 3.9), M(Color(0.2, 0.2, 0.2), 0.8))
	var fanions: Array[Color] = [Color("c02a2a"), Color("f2c600"), Color("2a5db0"), Color.WHITE, Color("2a7a3a")]
	for i in 18:
		var f := Outils3D.boite(self, Vector3(0.36, 0.36, 0.02), _l(-W * 0.5 + 1.6 + i * (W - 3.2) / 17.0, 0.8, 3.66), M(fanions[i % 5], 0.9))
		f.rotation.z = PI * 0.25
	for i in 7:
		places_occasions.append({"position": to_global(_l(-W * 0.5 + 3.0 + i * 3.0, 8.0)), "cap": rotation.y})
