extends SuiteTests
## Tests des gestes de tuning (scripts/atelier/gestes/gestes_tuning.gd) : les étapes des commandes faites à la main.


func tests() -> Array:
	return [
		["Chaque élément du catalogue se monte par gestes, voiture rendue intacte", _test_catalogue],
		["Au clavier : viser, maintenir E ; suspension du début à la fin", _test_clavier],
		["La voiture roule jusqu'au poste : les gestes attendent qu'elle soit garée", _test_en_route],
		["Pièce pas livrée : les gestes attendent ; gestes et boutons se mélangent", _test_melange],
		["Gestes détaillés coupés : aucun point, le bouton fait l'étape", _test_bouton],
		["Vue rapprochée : zones, série « tous », outil affiché", _test_vue],
		["Commande abandonnée ou rechargée en plein travail : rien ne reste", _test_abandon],
		["Étape entamée puis partie rechargée : elle reprend ; les pièces déposées ont quitté le châssis ; peinture panneau par panneau", _test_reprise],
		["Sorties d'échappement : aucune ne flotte, d'origine ou embouts, à chaque étape ; remises à la fin", _test_sorties],
	]


func _preparer(emploi := "prepa") -> ClientsTuning:
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())      # la servante a ses propres tests (outillage)
	var t := Tuning.de(jeu)
	t.hasard = false
	t.clients.hasard = false
	Partie.argent = 400000.0
	Partie.minute = 600.0
	jeu.atelier.arrivees_automatiques = false
	jeu.atelier.reputation = 80.0
	jeu.atelier.xp = {"preparation": 900.0, "moteur": 900.0, "liaison": 900.0, "entretien": 900.0}
	if jeu.mode == "volant":
		jeu.descendre()
	t.carriere.embaucher(emploi)
	return t.clients


## Commande au poste, avec ces éléments ; le joueur est à côté et les pièces sont en stock.
func _commande(c: ClientsTuning, zone: String, tpl: String, elements := [], stock := true) -> Dictionary:
	var o := c.creer({"zone": zone, "tpl": tpl, "model": "golfgti", "instantane": true})
	if o.is_empty():
		return o
	if not elements.is_empty():
		o.items = elements
	c.accepter(o)
	if stock:
		for s: Dictionary in o.steps:
			if s.has("piece"):
				jeu.atelier.stock.ajouter(zone, Catalogues.TUNE + str(s.piece))
	await _pres(c, o)
	return o


func _pres(c: ClientsTuning, o: Dictionary) -> void:
	var v := c.voiture_de(o)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.75 + Vector3(0, 0.02, 0), 0.0)
	await _images(3)


func _gestes() -> GestesTuning:
	return GestesTuning.de(jeu)


func _points() -> Array[Interactif]:
	return jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with(GestesTuning.PREFIXE) and i.est_visible())


## Fait tous les gestes de l'étape en cours ; renvoie leur nombre, ou −1 si l'étape se bloque.
var _temoins: Array[WeakRef] = []        ## un par étape ouverte : il doit disparaître avec elle


func _etape_a_la_main(o: Dictionary) -> int:
	if _gestes().travaux.has(o.id):
		var temoin := RefCounted.new()
		_gestes().travaux[o.id].temoin = temoin
		_temoins.append(weakref(temoin))
	var i := int(o.step)
	var n := 0
	for k in 60:
		var l := _points()
		if l.is_empty():
			return -1
		for p in l:
			for attente in 200:
				if p.pourquoi_pas() == "":
					break
				await _images(1)
			if p.pourquoi_pas() != "":
				return -1
			jeu.interactions.agir(p)
			n += 1
		if int(o.step) != i:
			if Interface.panneau_actif():
				Interface.fermer_tout()
			await _images(2)
			return n
	return -1


func _intacte(v: Voiture) -> String:
	var c := v.carrosserie
	if not is_nan(v.hauteur_imposee):
		return "encore levée"
	for i in 4:
		if not c.jantes[i].visible or not c.freins[i].visible:
			return "roue ou frein manquant"
	if not c._pieces_chassis.is_empty() or absf(c.capot.rotation.x) > 0.001 or c.get_node_or_null("GestesTuning") != null:
		return "châssis, capot ou gestes non remis"
	return ""


func _test_catalogue() -> Array:
	var c := _preparer("style")
	Partie.argent = 400000.0
	var fautes := []
	var familles := {}
	var etapes := 0
	var gestes := 0
	var elements := []
	for p: Dictionary in Catalogues.tuning().pieces:
		elements.append({"k": "part", "id": p.id})
	elements.append({"k": "wheels", "m": "etoile5", "i": 18, "c": 0x3a3d44})
	elements.append({"k": "paint", "f": "brillant", "c": 0xc4281c, "c2": null})
	elements.append({"k": "wrap", "t": "bandes", "c": 0x101114})
	var o := await _commande(c, "tune2", "nacre")
	if o.is_empty():
		return [false, "aucune commande"]
	var v := c.voiture_de(o)
	for e: Dictionary in elements:
		o.items = [e]
		o.steps = ClientsTuning.etapes_de(o)
		o.step = 0
		o.q = []
		o.ot0 = jeu.atelier.t_ouvert()
		o.cfg = ReglesTuning.config_vide()
		if e.k == "part":
			jeu.atelier.stock.ajouter("tune2", Catalogues.TUNE + str(e.id))
		await _images(2)
		while not c.finie(o):
			var s: Dictionary = o.steps[int(o.step)]
			familles[GestesTuning.famille(o, s)] = true
			var n := await _etape_a_la_main(o)
			if n < 1:
				fautes.append("%s, « %s »" % [e.get("id", e.k), s.txt])
				break
			etapes += 1
			gestes += n
		await _images(2)
		var r := _intacte(v)
		if r != "":
			fautes.append("%s : %s" % [e.get("id", e.k), r])
		if fautes.size() > 3:
			break
	_gestes()._fermer(o.id)
	await _images(3)
	var retenues := _temoins.filter(func(w: WeakRef) -> bool: return w.get_ref() != null).size()
	if retenues > 0 or _temoins.is_empty():
		fautes.append("%d étapes finies sur %d restent en mémoire" % [retenues, _temoins.size()])
	return [fautes.is_empty() and familles.size() == 11, "%d éléments, %d étapes, %d gestes, %d familles%s" % [elements.size(), etapes, gestes, familles.size(), "" if fautes.is_empty() else " ; " + str(fautes)]]


func _test_clavier() -> Array:
	var c := _preparer()
	var o := await _commande(c, "tune1", "rabarb")
	var v := c.voiture_de(o)
	var t0 := Partie.minute
	var vus := []
	# les quatre roues : on tourne autour de la voiture et on tient E
	for i in 4:
		var m := v.carrosserie.to_global(GestesTuning._cote(i) * Vector3(1.9, 0, 0) + Vector3(0, 0, v.carrosserie.ancre(GestesTuning.MOYEUX[i]).z))
		jeu.pieton.placer(m, 0.0)
		await _images(2)
		var p: Interactif = null
		for q in _points():
			if q.nom.contains(":roue%d:" % i):
				p = q
		if p == null:
			return [false, "aucun point à la roue %d" % i]
		jeu.pieton.regarder(p.position())
		await _images(3)
		vus.append(jeu.interactions.cible == p)
		await _maintenir("interagir", 1.1)
		await _images(2)
	var desserrees: bool = _points().all(func(q: Interactif) -> bool: return q.nom.ends_with("cric"))
	var n := 0
	while not c.finie(o):
		var k := await _etape_a_la_main(o)
		if k < 0:
			return [false, "bloqué à « %s »" % o.steps[int(o.step)].txt]
		n += k
	var basse := v.carrosserie.hauteur_caisse < -0.005
	var facture := c.rendre(o)
	return [vus.all(func(x: bool) -> bool: return x) and desserrees and basse and Partie.minute != t0 and float(facture.facture) > 0.0, "4 roues desserrées au clavier (visées %s), puis %d gestes ; caisse abaissée de %.0f mm ; facture %s" % [vus, n, -v.carrosserie.hauteur_caisse * 1000.0, Partie.euros(facture.facture)]]


func _test_en_route() -> Array:
	var c := _preparer()
	var o := c.creer({"zone": "tune1", "tpl": "rabarb", "model": "golfgti", "instantane": true})
	var v := c.voiture_de(o)
	c._scene[o.id].direct = false
	c.accepter(o)
	var roule := c.en_manoeuvre(o)
	var trop_tot := 0
	var n := 0
	while c.en_manoeuvre(o) and n < 3600:
		jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 3.0, 0.0)
		await _images(1)
		if c.en_manoeuvre(o) and not _gestes().travaux.is_empty():
			trop_tot += 1
		n += 1
	await _pres(c, o)
	var gare: bool = not _points().is_empty() and v.global_position.distance_to(c.postes("tune1")[int(o.slot)].pos) < 0.5
	return [roule and trop_tot == 0 and gare, "%.0f s de manœuvre, %d image avec un geste avant l'arrivée, gestes prêts une fois garée %s" % [n / 60.0, trop_tot, gare]]


func _test_melange() -> Array:
	var c := _preparer()
	var o := await _commande(c, "tune1", "frpn", [], false)
	await _etape_a_la_main(o)
	var bloque: bool = int(o.step) == 1 and not _points().is_empty() and _points().all(func(q: Interactif) -> bool: return q.pourquoi_pas() != "")
	var dit := _points()[0].pourquoi_pas() if not _points().is_empty() else ""
	var v := c.voiture_de(o)
	var levee: bool = not v.carrosserie.jantes[0].visible and v.hauteur_imposee > v.carrosserie.global_position.y - 1.0
	jeu.atelier.stock.ajouter("tune1", "tune:brk1")
	jeu.atelier.stock.ajouter("tune1", "tune:tyr1")
	# le bouton fait l'étape entamée à la main ; les gestes reprennent à la suivante
	jeu.interactions.agir(_points()[0])
	var r := c.etape(o, 1)
	await _images(3)
	var suite := v.carrosserie.jantes[0].visible and int(o.step) == 2 and not _points().is_empty()
	var n := await _etape_a_la_main(o)
	return [bloque and levee and r.ok and suite and n > 0 and int(o.step) == 3, "sans la pièce : « %s » ; voiture sur chandelles %s ; bouton au milieu des gestes : roues remontées %s ; étape suivante en %d gestes" % [dit, levee, suite, n]]


func _test_bouton() -> Array:
	var c := _preparer()
	jeu.atelier.gestes_detailles = false
	var o := await _commande(c, "tune1", "stage1x")
	var aucun := _points().is_empty() and _gestes().travaux.is_empty()
	PanneauxClientsTuning.poste(c, o)
	await _images(2)
	var p := Interface.panneau_actif() as Panneau
	var fait := p != null and p.appuyer("Faire : " + str(o.steps[0].txt)) and int(o.step) == 1
	Interface.fermer_tout()
	jeu.atelier.gestes_detailles = true
	await _images(3)
	var revenus := not _points().is_empty()
	return [aucun and fait and revenus, "aucun point %s, étape faite au bouton %s, points de retour quand on les rallume %s" % [aucun, fait, revenus]]


func _test_vue() -> Array:
	var c := _preparer()
	var o := await _commande(c, "tune1", "admexh")
	var v := c.voiture_de(o)
	var vue := VueAtelier.entrer(jeu, _points()[0])
	if vue == null:
		return [false, "la vue ne s'ouvre pas"]
	var zone := vue.zone
	await _images(3)
	for k in 200:
		if v.carrosserie.capot.rotation.x < -0.5:
			break
		await _images(1)
	var avant := int(vue.cibles().size())
	var outil := OutilsGeste.pour(vue.cibles()[0], str(o.mdl))
	var serie := vue.lancer(vue.cibles()[0], true)
	for k in 400:
		if not vue.occupe():
			break
		await _images(1)
	var apres := _points()
	vue.quitter()
	await _images(2)
	return [zone == "moteur" and avant == 2 and serie and apres.size() == 4 and outil != "", "zone « %s », outil « %s », série de %d gestes, puis %d écrous" % [zone, outil, avant, apres.size()]]


func _test_abandon() -> Array:
	var c := _preparer()
	var o := await _commande(c, "tune1", "frpn")
	await _etape_a_la_main(o)
	var v := c.voiture_de(o)
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.ecrire()))
	c.lire(d)
	await _images(6)
	var o2: Dictionary = c.commandes[0]
	await _pres(c, o2)
	await _images(3)
	var repris: bool = int(o2.step) == 1 and not _points().is_empty() and _gestes().travaux.size() == 1
	var v2 := c.voiture_de(o2)
	c._partir(o2)
	await _images(3)
	var net := _intacte(v2)
	return [not is_instance_valid(v) and repris and net == "" and _points().is_empty() and _gestes().get_child_count() == 0, "rechargée à l'étape 2 : gestes repris %s ; partie : %s" % [repris, "voiture intacte" if net == "" else net]]


## Fait `n` gestes de l'étape en cours, un par un.
func _gestes_un_a_un(n: int) -> void:
	for k in n:
		var l := _points()
		for attente in 200:
			if l[0].pourquoi_pas() == "":
				break
			await _images(1)
		jeu.interactions.agir(l[0])
		await _images(1)


func _triangles(c: Carrosserie) -> int:
	return (c._dessous.mesh as ArrayMesh).surface_get_array_index_len(0) / 3


func _recharger(c: ClientsTuning) -> Dictionary:
	c.lire(JSON.parse_string(JSON.stringify(c.ecrire())))
	await _images(6)
	await _pres(c, c.commandes[0])
	await _images(3)
	return _gestes().travaux[c.commandes[0].id]


func _test_reprise() -> Array:
	var c := _preparer()
	# suspension : les 4 roues et 4 combinés, sauf un, déposés ; puis partie rechargée
	var o := await _commande(c, "tune1", "frpn", [{"k": "part", "id": "sus2"}])
	var caisse := c.voiture_de(o).carrosserie
	var plein := _triangles(caisse)
	await _gestes_un_a_un(4 + 1 + 4 + 4)
	var avec := _triangles(caisse)
	await _gestes_un_a_un(3)
	var sans := _triangles(caisse)
	var w := await _recharger(c)
	var caisse2: Carrosserie = (w.voiture as Voiture).carrosserie
	var faits: int = _gestes().faits(c.commandes[0].id).size()
	var susp: bool = faits == 16 and _points().size() == 1 and absf(float(w.haut) - GestesTuning.LEVEE) < 0.01 and not caisse2.jantes[3].visible and _triangles(caisse2) == sans and sans < avec and avec == plein
	await _gestes_un_a_un(1)
	var suite: bool = int(c.commandes[0].step) == 1 and not (c.commandes[0] as Dictionary).has("faits")
	c._partir(c.commandes[0])
	await _images(3)
	# échappement : le silencieux part avec le dernier geste de la dépose, et ne revient pas à la pose
	o = await _commande(c, "tune1", "frpn", [{"k": "part", "id": "exh2"}])
	caisse = c.voiture_de(o).carrosserie
	await _gestes_un_a_un(4)
	var pot := _triangles(caisse)
	await _etape_a_la_main(o)
	var depose := _triangles(caisse)
	await _etape_a_la_main(o)
	await _etape_a_la_main(o)
	await _images(3)
	var echap: bool = depose < pot and _triangles(caisse) == pot
	c._partir(o)
	await _images(3)
	# peinture : deuxième étape, trois panneaux à la première couche, rechargée ; un panneau n'avance pas les autres
	c = _preparer("style")
	o = await _commande(c, "tune2", "nacre", [{"k": "paint", "f": "nacre", "c": 2046602, "c2": null}])
	await _etape_a_la_main(o)
	await _gestes_un_a_un(3)
	await _recharger(c)
	var m: ShaderMaterial = (_gestes().travaux[c.commandes[0].id].voiture as Voiture).carrosserie.mat_caisse
	var parts: PackedColorArray = m.get_shader_parameter("panneaux_avant")
	var peint: bool = m.get_shader_parameter("par_panneau") and range(6).all(func(j: int) -> bool: return (parts[j].a > 0.5) == (j < 3))
	for k in 3:
		await _etape_a_la_main(c.commandes[0])
	await _images(3)
	var fini: ShaderMaterial = c.voiture_de(c.commandes[0]).carrosserie.mat_caisse
	var propre: bool = c.finie(c.commandes[0]) and not fini.get_shader_parameter("par_panneau")
	return [susp and suite and echap and peint and propre, "suspension : %d gestes repris (%s), châssis %d → %d → %d triangles, suite %s ; silencieux %d → %d (%s) ; panneaux peints %s, à la fin peinture normale %s" % [faits, susp, plein, avec, sans, suite, pot, depose, echap, peint, propre]]


## Sorties visibles à l'arrière : « origine », « embouts », les deux séparées par +, ou « rien ».
func _sorties(c: Carrosserie) -> String:
	var l: Array[String] = []
	if c._sans_sortie == null and not (c.modele.S as FormeCaisse).reperes.get("sorties", []).is_empty():
		l.append("origine")
	var e := c.suspendu.find_child("Embouts", true, false) as Node3D
	if e and e.visible:
		l.append("embouts")
	return "+".join(l) if not l.is_empty() else "rien"


func _test_sorties() -> Array:
	var c := _preparer()
	var faux: Array[String] = []
	var n := 0
	# embout puis ligne sur la même voiture : à la ligne, les embouts neufs sont déjà posés
	for mdl: String in ["golfgti", "clio4"]:
		var o := c.creer({"zone": "tune1", "tpl": "frpn", "model": mdl, "instantane": true})
		o.items = [{"k": "part", "id": "tp1"}, {"k": "part", "id": "exh2"}]
		c.accepter(o)
		for s: Dictionary in o.steps:
			if s.has("piece"):
				jeu.atelier.stock.ajouter("tune1", Catalogues.TUNE + str(s.piece))
		await _pres(c, o)
		var ca := c.voiture_de(o).carrosserie
		for etape in 6:
			var genre: String = o.steps[etape].kind
			var sorties_la := {"dep": true, "pose": false, "reg": true}[genre] as bool
			for x in 40:
				if int(o.step) != etape:
					break
				for attente in 60:
					if not _points().is_empty():
						break
					await _images(1)
				var p := _points()[0]
				n += 1
				if (_sorties(ca) != "rien") != sorties_la:
					faux.append("%s, étape %d (%s), avant « %s » : %s" % [mdl, etape, genre, p.nom, _sorties(ca)])
				var nom := p.nom
				await _gestes_un_a_un(1)
				if nom.ends_with(":ligne"):
					sorties_la = genre == "pose"
					if int(o.step) == etape and (_sorties(ca) != "rien") != sorties_la:
						faux.append("%s, étape %d (%s), après la ligne : %s" % [mdl, etape, genre, _sorties(ca)])
		await _images(3)
		if not c.finie(o) or not _sorties(ca).contains("embouts") or ca._sans_sortie != null or ca.caisse.get_surface_override_material(ca.modele.surfaces.chrome) != null:
			faux.append("%s, à la fin : %s" % [mdl, _sorties(ca)])
		c._partir(o)
		await _images(3)
	return [faux.is_empty() and n > 20, "%d états vus ; écarts : %s" % [n, "aucun" if faux.is_empty() else " | ".join(faux)]]
