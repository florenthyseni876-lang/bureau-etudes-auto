extends SuiteTests
## Lot 10 — Personnalisation (scripts/tuning/) : règles identiques à la version web (js/58), rendu sur la voiture, achats,
## conduite, conformité lue par la police. Références : outils/tuning_web.js → tuning_references.json.

func tests() -> Array:
	return [
		["Règles : bilans, prix et banc identiques à la version web", _test_regles],
		["Rendu : kits complets sur les 66 modèles, puis retour à l'origine", _test_rendu],
		["Ailerons : les pieds touchent la tôle (66 modèles)", _test_pieds_aileron],
		["Achat et pose : argent, temps, prérequis, conduite plus rapide", _test_achat],
		["Voitures : chacune garde ses modifications (changement, sauvegarde)", _test_voitures],
		["Conformité : infractions lues par la police, contrôle technique", _test_conformite],
		["Menu : aperçu sans acheter, puis achat ; banc de puissance", _test_menu],
	]


func _references() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/tuning_references.json"))


## 14 modèles × 7 configurations : puissance, masse, performances, fiabilité, infractions, banc ; prix et pose de chaque pièce.
func _test_regles() -> Array:
	var ref := _references()
	var ecarts: Array[String] = []
	var pire := 0.0
	for b: Dictionary in ref.bilans:
		var cfg := ReglesTuning.nettoyer(ref.configs[int(b.i)])
		var st := ReglesTuning.bilan(b.m, cfg)
		var bc := ReglesTuning.courbes(b.m, cfg)
		var nous := {"ch": st.ch, "nm": st.nm, "mass": st.mass, "grip": st.grip, "brake": st.brake, "turn": st.turn, "rel": st.rel, "db": st.db,
			"gc": st.gc, "over": st.over, "acc": st.drv.acc}
		for k: String in nous:
			if absf(float(nous[k]) - float(b[k])) > 0.0101:
				ecarts.append("%s#%d %s %s ≠ %s" % [b.m, b.i, k, nous[k], b[k]])
		for k: String in ["t100", "t100s", "vmax", "vmax0"]:
			var e := absf(float(st[k]) - float(b[k])) / maxf(0.1, float(b[k]))
			pire = maxf(pire, e)
			if e > 0.01:
				ecarts.append("%s#%d %s %s ≠ %s" % [b.m, b.i, k, st[k], b[k]])
		var legal: Array = st.legal.map(func(x: Dictionary) -> String: return x.txt)
		if legal != b.legal:
			ecarts.append("%s#%d infractions %s ≠ %s" % [b.m, b.i, legal, b.legal])
		if [bc.pic_ch, bc.pic_ch_rpm, bc.pic_nm, bc.pic_nm_rpm] != b.banc.map(func(x: float) -> int: return int(x)):
			ecarts.append("%s#%d banc %s ≠ %s" % [b.m, b.i, [bc.pic_ch, bc.pic_ch_rpm, bc.pic_nm, bc.pic_nm_rpm], b.banc])
	var vide := ReglesTuning.config_vide()
	for p: Dictionary in ref.prix:
		for k in ref.pieces.size():
			var id: String = ref.pieces[k]
			if ReglesTuning.prix_piece(p.m, id) != float(p.pieces[k]):
				ecarts.append("%s prix %s" % [p.m, id])
			if ReglesTuning.compatible(p.m, vide, id).ok != (str(p.pose)[k] == "1"):
				ecarts.append("%s pose %s" % [p.m, id])
		if ReglesTuning.devis(p.m, vide, {"k": "paint", "f": "nacre", "c": 0x1f3a8a, "c2": 0x101114}).price != float(p.peinture):
			ecarts.append("%s peinture" % p.m)
		if ReglesTuning.devis(p.m, vide, {"k": "wrap", "t": "chrome", "c": 0}).price != float(p.film):
			ecarts.append("%s film" % p.m)
		for k in 4:
			var q := ReglesTuning.devis(p.m, vide, {"k": "wheels", "m": "grille", "i": 14 + 2 * k, "c": 0})
			if [q.price, float(q.niv), float(q.ok)] != p.jantes[k]:
				ecarts.append("%s jantes %d : %s ≠ %s" % [p.m, 14 + 2 * k, [q.price, q.niv, q.ok], p.jantes[k]])
	return [ecarts.is_empty(), "%d bilans, %d listes de prix ; pire écart de performance %.2f %% ; %d écart(s) : %s" % [ref.bilans.size(), ref.prix.size(), pire * 100.0, ecarts.size(), "aucun" if ecarts.is_empty() else ", ".join(ecarts.slice(0, 12))]]


const COMPLET := {"p": {"spoiler": "sp3", "front": "fr2", "skirt": "sk2", "rear": "rr2", "arch": "ar2", "hood": "hd1", "tips": "tp4", "tint": "tn2",
	"hlights": "hl2", "tlights": "tl2", "brakes": "brk2", "susp": "sus2", "neon": "nn1"}, "paint": {"c": 0x1f3a8a, "f": "nacre", "c2": 0x101114},
	"wheels": {"m": "grille", "i": 17, "c": 0xc8a030}, "h": -4.0}


## Toutes les pièces se posent sur chaque modèle, contre la voiture (rien ne flotte, rien sous la route) ; `retirer` rend
## l'état d'origine.
func _test_rendu() -> Array:
	var fautes: Array[String] = []
	var pire := 0.0
	var n := 0
	for v: Dictionary in Catalogues.voitures():
		var c := Carrosserie.new()
		jeu.add_child(c)
		c.construire_modele(v.id, Color.RED)
		var roue := (c.jantes[0].find_child("Roue", true, false) as MeshInstance3D).mesh
		var S: FormeCaisse = c.modele.S
		for variante in 2:
			var cfg := ReglesTuning.nettoyer(COMPLET)
			if variante == 1:
				cfg.p.merge({"spoiler": "sp4" if n % 2 else "sp1", "front": "fr1", "skirt": "sk1", "rear": "rr1", "arch": "ar1", "tips": "tp2"}, true)
				cfg.wrap = {"t": ["satin", "chrome", "carbone", "bandes"][n % 4], "c": 0x101114}
			var t0 := Time.get_ticks_usec()
			RenduTuning.appliquer(c, cfg)
			pire = maxf(pire, (Time.get_ticks_usec() - t0) / 1000.0)
			var kit := c.find_child("Kit", true, false) as MeshInstance3D
			if kit == null or c.find_child("Ouies", true, false) == null or c.find_child("Halo", true, false) == null:
				fautes.append("%s : pièces absentes" % v.id)
				continue
			var b := kit.mesh.get_aabb()
			if b.position.y < 0.05 or b.end.x > S.hw + 0.17 or b.position.z < S.zr - 0.4 or b.end.z > S.zf + 0.2 or b.end.y > S.H + 0.45:
				fautes.append("%s : pièce hors de la voiture %s" % [v.id, b])
		RenduTuning.retirer(c)
		if c.find_child("Kit", true, false) or (c.jantes[0].find_child("Roue", true, false) as MeshInstance3D).mesh != roue or absf(c.suspendu.position.y) > 0.0001 \
				or c.roues[0].position != c.ancres.hubFL or c.caisse.get_surface_override_material(c.modele.surfaces.verre) != null:
			fautes.append("%s : pas revenu à l'origine" % v.id)
		c.free()
		n += 1
	return [fautes.is_empty() and n == 66, "%d modèles, pose la plus longue %.0f ms ; %s" % [n, pire, "aucune faute" if fautes.is_empty() else ", ".join(fautes.slice(0, 8))]]


## Hauteur de la tôle sous (x, z), lue sur les triangles réellement dessinés (coque et habitacle).
func _tole(geos: Array, x: float, z: float) -> float:
	var haut := -INF
	var p := Vector2(x, z)
	for g: GeoVoiture in geos:
		var k := 0
		while k < g.i.size():
			var a := g.p[g.i[k]]
			var b := g.p[g.i[k + 1]]
			var c := g.p[g.i[k + 2]]
			k += 3
			if maxf(a.x, maxf(b.x, c.x)) < x or minf(a.x, minf(b.x, c.x)) > x or maxf(a.z, maxf(b.z, c.z)) < z or minf(a.z, minf(b.z, c.z)) > z:
				continue
			var a2 := Vector2(a.x, a.z)
			var b2 := Vector2(b.x, b.z)
			var c2 := Vector2(c.x, c.z)
			var aire := (b2 - a2).cross(c2 - a2)
			if absf(aire) < 1e-9:
				continue
			var u := (b2 - p).cross(c2 - p) / aire
			var v := (c2 - p).cross(a2 - p) / aire
			if u >= -0.001 and v >= -0.001 and u + v <= 1.001:
				haut = maxf(haut, a.y * u + b.y * v + c.y * (1.0 - u - v))
	return haut


func _test_pieds_aileron() -> Array:
	var fautes: Array[String] = []
	var pire := 0.0
	var n := 0
	for v: Dictionary in Catalogues.voitures():
		var m := FabriqueVoitures.modele(v.id)
		var S: FormeCaisse = m.S
		var ap := PiecesTuning.appui(S)
		var x := float(ap.demi) * 0.55
		for dz: float in [0.055, -0.045]:
			var z: float = float(ap.z) + dz
			var tole := _tole([m.geo_coque, m.geo_habitacle], x, z)
			var pied: float = minf((ap.y as Callable).call(x, ap.z), (ap.y as Callable).call(x, float(ap.z) - 0.05)) - 0.015 if dz < 0.0 else float((ap.y as Callable).call(x, ap.z)) - 0.01
			var jour := pied - tole   # > 0 : le pied flotte
			pire = maxf(pire, jour)
			if jour > 0.004 or tole == -INF:
				fautes.append("%s %.0f mm" % [v.id, jour * 1000.0])
		n += 1
	return [fautes.is_empty(), "%d modèles ; plus grand jour sous un pied : %.1f mm ; %s" % [n, pire * 1000.0, "aucune faute" if fautes.is_empty() else ", ".join(fautes)]]


func _tuning(modele: String = "golfgti", zone: String = "tune1") -> Tuning:
	var t := Tuning.de(jeu)
	Partie.argent = 400000.0
	t.carriere.changer_voiture({"id": "essai_" + modele, "nom": modele, "kind": "sport", "color": 0x2244aa, "model": modele})
	var z := Monde.zone(zone)
	jeu.voiture.placer(Vector3(z.x, 0, float(z.z) + float(z.d)), 0.0)
	return t


## Temps (s) pour atteindre v m/s pied au plancher, sur la physique de la voiture du joueur.
func _chrono(v: float) -> float:
	var p := jeu.voiture.physique
	p.placer(0, 0, 0)
	var s := 0.0
	while p.u < v and s < 20.0:
		p.pas({"gaz": 1.0, "volant": 0.0}, 0.01)
		s += 0.01
	return s


func _test_achat() -> Array:
	var t := _tuning()
	await _images(2)
	var t0 := _chrono(27.0)
	jeu.voiture.placer(Vector3(-60, 0, -100), 0.0)
	var o := t.offre({"k": "part", "id": "ecu1"}, "tune1")
	var argent := Partie.argent
	var minute := Partie.minute
	var r := t.poser({"k": "part", "id": "ecu1"}, "tune1")
	var ok: bool = r.ok and absf(argent - Partie.argent - o.total) < 0.01 and Partie.minute - minute >= 85.0 and o.labor > 0.0
	# prérequis, lieu, distance
	var refus := [t.poser({"k": "part", "id": "ecu2"}, "tune1").ok, t.poser({"k": "part", "id": "ecu3"}, "tune1").ok, t.poser({"k": "part", "id": "cmp"}, "tune1").ok,
		t.poser({"k": "part", "id": "sp2"}, "tune1").ok, t.poser({"k": "part", "id": "adm1"}, "garage3").ok]
	jeu.voiture.placer(Vector3(400, 0, 400), 0.0)
	refus.append(t.poser({"k": "part", "id": "adm1"}, "tune1").ok)
	jeu.voiture.placer(Vector3(-60, 0, -100), 0.0)
	ok = ok and not true in refus
	for id: String in ["adm2", "exh2", "ecu2", "tyr2", "lt2", "clt1", "brk2"]:
		ok = ok and t.poser({"k": "part", "id": id}, "tune1").ok
	var t1 := _chrono(27.0)
	jeu.voiture.placer(Vector3(-60, 0, -100), 0.0)
	var ref := ReglesTuning.bilan("golfgti", t.cfg())
	ok = ok and t1 < t0 * 0.9 and absf(jeu.voiture.physique.m - ref.mass) < 1.0 and jeu.voiture.son.sport > 0.5
	# dépose : la reprogrammation part avec l'admission dont elle dépend
	var parties := t.deposer("adm")
	ok = ok and parties == ["adm2", "ecu2"] and not t.cfg().p.has("ecu")
	return [ok, "stage 1 : %s, %d min ; refus %s ; 0 à 97 km/h : %.2f s → %.2f s ; déposer l'admission retire %s" % [Partie.euros(o.total), int(o.time), refus, t0, t1, parties]]


func _test_voitures() -> Array:
	var t := _tuning("golfgti", "tune2")
	await _images(2)
	var ok: bool = t.poser({"k": "part", "id": "sp2"}, "tune2").ok and t.poser({"k": "wheels", "m": "turbine", "i": 18, "c": 0x3a3d44}, "tune2").ok \
		and t.poser({"k": "paint", "f": "nacre", "c": 0x1f3a8a, "c2": 0x101114}, "tune2").ok
	var dessine := func() -> bool: return jeu.voiture.carrosserie.find_child("Kit", true, false) != null
	ok = ok and dessine.call()
	t.carriere.changer_voiture({"id": "autre", "nom": "Noroît", "kind": "berline", "color": 0x6a6f78, "model": "golf7"})
	await _images(3)
	var neuve: bool = not dessine.call() and jeu.voiture.reglages.is_empty()
	t.carriere.changer_voiture({"id": "essai_golfgti", "nom": "GTI", "kind": "sport", "color": 0x2244aa, "model": "golfgti"})
	await _images(3)
	var retrouvee: bool = dessine.call() and not jeu.voiture.reglages.is_empty()
	# aller et retour par le JSON de la sauvegarde
	var avant := t.cfg().duplicate(true)
	var json: Dictionary = JSON.parse_string(JSON.stringify(t.ecrire()))
	t.lire({})
	var vide := ReglesTuning.est_origine(t.cfg())
	t.lire(json)
	await _images(2)
	var relue: bool = t.cfg() == avant and dessine.call()
	return [ok and neuve and retrouvee and vide and relue, "posé %s, autre voiture d'origine %s, retrouvée %s, partie vide %s, relue %s" % [ok, neuve, retrouvee, vide, relue]]


func _test_conformite() -> Array:
	var t := _tuning("golfgti", "tune2")
	await _images(2)
	var police := jeu.get_node("Police") as Police
	var lire := func() -> Array: return police.infractions.conformite.call(jeu.voiture).inf.map(func(x: Dictionary) -> String: return x.id)
	var origine: Array = lire.call()
	t.poser({"k": "part", "id": "tn2"}, "tune2")
	var toleree: Array = lire.call()
	var ct := t.controle_technique()
	t.poser({"k": "part", "id": "tn3"}, "tune2")
	t.poser({"k": "part", "id": "nn1"}, "tune2")
	var teintee: Array = lire.call()
	jeu.voiture.placer(Vector3(-60, 0, -100), 0.0)
	t.poser({"k": "part", "id": "exh3"}, "tune1")
	t.poser({"k": "part", "id": "adm2"}, "tune1")
	var bruyante: Array = lire.call()
	var jours: int = police.infractions.conformite.call(jeu.voiture).ct_jours
	var ct2 := t.controle_technique()
	var ok: bool = origine.is_empty() and toleree.is_empty() and ct.ok and teintee == ["vitres", "neon"] and bruyante == ["bruit", "vitres", "neon"] and jours == 30 and not ct2.ok
	return [ok, "origine %s ; vitres à 20 %% %s ; vitres noires et néons %s ; ligne racing %s (%d dB) ; contrôle technique %s puis « %s »" % [origine, toleree, teintee, bruyante, t.bilan().db, ct.ok, ct2.msg]]


func _test_menu() -> Array:
	var t := _tuning("golfgti", "tune2")
	await _images(2)
	var p := PanneauxTuning.menu(t, "tune2")
	await _images(3)
	var m: MenuTuning = p.get_meta("menu")
	var argent := Partie.argent
	m.essayer({"k": "part", "id": "sp3"})
	await _images(2)
	var vu: bool = m.apercu.carrosserie.find_child("Kit", true, false) != null and jeu.voiture.carrosserie.find_child("Kit", true, false) == null and Partie.argent == argent
	for i in p.nombre_onglets():
		p.choisir_onglet(i)
		await _images(1)
	p.montrer_onglet("Style")
	await _images(1)
	var prix := t.offre({"k": "part", "id": "sp1"}, "tune2")
	var appuye := p.appuyer("Acheter · " + Partie.euros(prix.total))
	await _images(2)
	var achete: bool = t.cfg().p.get("spoiler", "") == "sp1" and absf(argent - prix.total - Partie.argent) < 0.01
	p.fermer()
	await _images(2)
	var b := PanneauxTuning.banc(t)
	await _images(2)
	var ouvert := Interface.panneau_actif() == b
	b.fermer()
	var accueil := jeu.atelier.accueil_garage.call("tune1") as bool
	await _images(2)
	Interface.fermer()
	return [vu and appuye and achete and ouvert and accueil, "aperçu sans achat %s, bouton d'achat %s, posée %s, banc %s, accueil de Prépa Vallon %s" % [vu, appuye, achete, ouvert, accueil]]
