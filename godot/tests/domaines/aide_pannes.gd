extends "res://tests/domaines/aide.gd"
## Suite du domaine « aide » : les pannes à diagnostiquer. L'aide dit où chercher, jamais la réponse ; suivie à l'aveugle, elle mène au rendu.
## Toutes les pannes (environ 10 minutes) : PANNES=toutes ; sinon une par genre de travail.

const CHOIX := ["frott", "plaq_metal", "amort_pneus", "roulement", "huile_bruit", "demarre", "alt_batt", "rates_longs", "turbo", "surchauffe_grave", "claque", "joint_spi", "fap", "bimasse", "fuite_boite", "ventilo"]


func tests() -> Array:
	return [
		["Pannes : l'aide guide la recherche sans donner la réponse, et mène au rendu avec 5 étoiles (1re moitié)", _test_pannes.bind(0)],
		["Pannes : l'aide guide la recherche sans donner la réponse, et mène au rendu avec 5 étoiles (2e moitié)", _test_pannes.bind(1)],
		["Pannes sans valise de diagnostic : les inspections suffisent, l'aide ne se tait pas", _test_sans_valise],
		["Comptoir : une pièce qui manque et sa livraison sont dites avant d'accepter ; la cause d'une panne ne l'est pas", _test_comptoir],
	]


func _test_pannes(moitie: int) -> Array:
	var refs: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/pannes_references.json")) as Dictionary).essais
	if OS.get_environment("PANNES") != "toutes":
		refs = refs.filter(func(r: Dictionary) -> bool: return r.symp in CHOIX)
	return await _essais(refs.filter(func(r: Dictionary) -> bool: return refs.find(r) % 2 == moitie).map(func(r: Dictionary) -> Array: return [r.symp, {"symp": true, "expert": true, "mdl": r.mdl}]))


func _test_comptoir() -> Array:
	var a := jeu.atelier
	a.vidange_vue = true            # la toute première voiture n'a pas de délai
	var faits: Dictionary = a.stats.get("faits", {}).duplicate()
	(a.stats.get_or_add("faits", {}) as Dictionary).merge({"huile": 1, "filtre_huile": 1})      # ni un travail fait pour la première fois
	var l := []
	for cas: Array in [[{"tpl": "vidange"}, true], [{"tpl": "vidange"}, false], [{"symp": "demarre"}, true]]:
		var o := a.faire_venir_client(true, (cas[0] as Dictionary).merged({"mdl": "clio5"}), "garage1")
		for id: String in ["huile", "filtre_huile", "batterie"]:
			while a.stock.qte("garage1", id) > 0:
				a.stock.prendre("garage1", id)
			if not cas[1]:
				a.stock.ajouter("garage1", id)
		o.etat = "accueil"
		var t := PanneauxAtelier.livraison_a_prevoir(a, o)
		var p := PanneauxAtelier.comptoir(a, "garage1")
		await _images(2)
		var vu: bool = p.find_children("*", "Label", true, false).any(func(x: Label) -> bool: return "Pas en stock" in x.text)
		l.append([t, vu])
		Interface.fermer_tout()
		a._vider()
		await _images(3)
	a.stats.faits = faits
	var ok: bool = "huile moteur 5W-30" in l[0][0] and "filtre à huile" in l[0][0] and "demain" in l[0][0] and "retard" in l[0][0] and l[0][1] and l[1] == ["", false] and l[2] == ["", false]
	return [ok, "rupture : « %s » ; en stock : rien %s ; panne : rien %s" % [l[0][0], l[1][0] == "", l[2][0] == ""]]


func _test_sans_valise() -> Array:
	return await _essais(["demarre", "clic", "froid"].map(func(y: String) -> Array: return [y, {"symp": true, "expert": true, "mdl": "clio4", "sans_valise": true}]))
