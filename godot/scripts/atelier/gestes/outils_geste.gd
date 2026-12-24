class_name OutilsGeste
extends RefCounted
## Outil et douille d'un geste, pour la vue rapprochée (js/46 TOOLS, sockOf) : même taille de douille que la version web
## pour un modèle donné. Le geste prend l'outil tout seul ; le texte sert à lire ce que le mécanicien a en main.

const NOMS := {"main": "à la main", "cliquet": "cliquet", "cle_filtre": "clé à filtre", "tournevis": "tournevis", "boulonneuse": "boulonneuse",
	"cle_dyn": "clé dynamométrique", "bidon": "bidon de liquide", "pinces": "pinces", "presse": "repousse-piston", "seringue": "seringue d'aspiration",
	"machine": "machine à pneus", "entonnoir": "entonnoir", "pistolet": "pistolet à peinture", "ponceuse": "ponceuse", "valise": "valise de diagnostic"}
const A_DOUILLE := ["cliquet", "boulonneuse", "cle_dyn"]
const DOUILLES := {"bolt": [10, 12, 13, 14], "brk": [17, 19, 19], "nut": [17, 19, 19, 21], "bat": [10, 13], "alt": [13, 15], "start": [13, 15],
	"plugs": [14, 16], "plug": [14, 17, 19, 21, 22], "glow": [8, 10, 12], "clip": [8, 10], "top": [13, 15], "inj": [8, 10], "gear": [13, 15, 17], "arm": [13, 15], "tens": [13, 15, 17], "sonde": [22]}
## Douille des fixations par pièce (js/46 SPECS : sock) ; « bolt » sinon.
const PIECES := {"batterie": "bat", "alternateur": "alt", "demarreur": "start", "injecteurs": "inj", "vanne_egr": "inj", "courroie_dist": "clip", "thermostat": "clip",
	"ventilateur": "clip", "bobines": "clip", "joint_cc": "clip", "joint_spi": "clip", "embrayage": "gear", "volant_bimasse": "gear", "support_boite": "gear",
	"filtre_boite": "gear", "joint_spi_boite": "gear", "huile_boite": "plugs", "sonde_lambda": "sonde", "capteur_pmh": "clip", "capteur_arbre": "clip", "sonde_temp": "clip"}
const LIAISON := {"amort": "top", "rotule": "arm", "roulement": "bolt", "cardan": "nut"}
const POSE_DYN := ["courroie_dist", "turbo", "joint_culasse", "support_boite", "volant_bimasse"]


## js/46 hashN : somme de contrôle sur 32 bits signés, valeur absolue.
static func _hash(s: String) -> int:
	var h := 0
	for i in s.length():
		h = (h * 31 + s.unicode_at(i)) & 0xffffffff
	if h >= 0x80000000:
		h -= 0x100000000
	return absi(h)


static func douille(mdl: String, famille: String) -> int:
	var l: Array = DOUILLES.get(famille, [13])
	return int(l[_hash(mdl + famille) % l.size()])


## « clé dynamométrique (douille de 17), environ 110 N·m »
static func dire(d: Array) -> String:
	if d.is_empty():
		return ""
	var nom := str(NOMS.get(d[0], d[0]))
	if d.size() > 3 and str(d[3]) != "":
		nom = d[3]          # nom propre au geste (tuning)
	return nom + (" (douille de %d)" % int(d[1]) if int(d[1]) > 0 and d[0] in A_DOUILLE else "") + (str(d[2]) if d.size() > 2 else "")


static func _dire(outil: String, mdl: String, famille: String = "") -> Array:
	return [outil, douille(mdl, famille) if outil in A_DOUILLE and famille != "" else 0]


## Outil du geste que propose ce point maintenant, en toutes lettres ("" si aucun outil à montrer).
static func pour(it: Interactif, mdl: String) -> String:
	return dire(demande(it, mdl))


## Outils des gestes de tuning, par famille.
const TUNING := {"roues": ["boulonneuse", "cle_dyn"], "pneus": ["boulonneuse", "cle_dyn"], "freins": ["boulonneuse", "cliquet", "cle_dyn"], "susp": ["boulonneuse", "cliquet", "cle_dyn"],
	"echap": ["cliquet", "cle_dyn"], "turbo": ["tournevis", "cliquet", "cle_dyn", "seringue"], "admission": ["tournevis", "cliquet", "cle_dyn"], "ecu": ["cliquet"], "peinture": [], "film": [],
	"fixations": ["cliquet", "cle_dyn"]}
const TUNING_NOMS := [["boulonneuse", "boulonneuse"], ["clé dynamo", "cle_dyn"], ["cliquet", "cliquet"], ["tournevis", "tournevis"], ["seringue", "seringue"], ["pistolet", "pistolet"], ["ponceuse", "ponceuse"],
	["polisseuse", "ponceuse"], ["valise", "valise"], ["raclette", "main"]]


## Outils à prendre à la servante pour une pièce (js/41 TOOLS_FOR), d'après les gestes qu'elle demande ici.
static func pour_piece(id: String) -> Array[String]:
	var l: Array[String] = []
	var ajouter := func(ids: Array) -> void:
		for x: String in ids:
			if x != "main" and not l.has(x):
				l.append(x)
	match id:
		"huile":
			ajouter.call(["cliquet", "entonnoir", "bidon"])
		"filtre_huile":
			ajouter.call(["cle_filtre"])
		"plaq_av", "plaq_ar", "disq_av", "disq_ar":
			ajouter.call(["boulonneuse", "cliquet", "presse", "pinces", "cle_dyn"])
		"pneus":
			ajouter.call(["boulonneuse", "cle_dyn"])
		"bougies":
			ajouter.call(["cliquet", "cle_dyn"])
		"courroie_acc":
			ajouter.call(["cliquet", "pinces"])
		_:
			if LIAISON.has(id):
				ajouter.call(["boulonneuse", "cliquet", "cle_dyn"])
			elif GestesPieces.SPECS.has(id):
				var sp: Dictionary = GestesPieces.SPECS[id]
				if not (sp.get("fix", []) as Array).is_empty():
					ajouter.call([str(sp.get("fix_outil", "cliquet"))])
				ajouter.call([str(sp.get("dep_outil", "main"))])
				if bool(sp.get("recipient", false)):
					ajouter.call(["bidon"])
				if id in POSE_DYN:
					ajouter.call(["cle_dyn"])
	return l


## [outil, taille de douille ou 0, précision, nom propre au geste] ; [] si ce point n'est pas un geste.
static func demande(it: Interactif, mdl: String) -> Array:
	var p := it.nom.split(":")
	var t := it.texte()
	if p[0] + ":" == GestesTuning.PREFIXE:
		var nom := str(it.get_meta("outil", ""))
		for n: Array in TUNING_NOMS:
			if nom.begins_with(n[0]):
				return [n[1], 0, "", nom]
		return ["main", 0, "", nom] if nom != "" else ["main", 0]
	if p[0] == "freins":
		match p[2]:
			"ecrou":
				if t.begins_with("Serrer"):
					# couple usuel d'une roue de tourisme (la version web n'en donne pas)
					return _dire("cle_dyn", mdl, "nut") + [", environ 110 N·m"]
				return _dire("boulonneuse", mdl, "nut")
			"vis_et", "vis_br":
				return _dire("cliquet", mdl, "brk")
			"piston":
				return _dire("presse", mdl)
			"machoires":
				return _dire("pinces", mdl)
			"pneu":
				return _dire("machine", mdl)
			"pedale":
				return []
		return _dire("cliquet", mdl, LIAISON[p[2]]) if LIAISON.has(p[2]) else _dire("main", mdl)
	if p[0] == "vidange":
		match p[2]:
			"bouchon":
				return _dire("cliquet", mdl, "plug")
			"filtre":
				return _dire("cle_filtre", mdl) if not t.begins_with("Visser") and not t.begins_with("Poser") and not t.begins_with("Monter") else _dire("main", mdl)
			"entonnoir":
				return _dire("entonnoir" if t.begins_with("Placer") else "main", mdl)
			"verser":
				return _dire("bidon", mdl)
		return _dire("main", mdl)
	if p[0] != "pieces":
		return []
	match p[2]:
		"bougie":
			if t.contains("N·m"):
				return _dire("cle_dyn", mdl, "glow" if t.contains("préchauffage") else "plugs")
			if t.contains("connecteur") or t.contains("écartement"):
				return _dire("main", mdl)
			if t.contains("Dévisser la bougie"):
				return _dire("cliquet", mdl, "glow" if t.contains("préchauffage") else "plugs")
			return _dire("cliquet", mdl, "clip")
		"courroie":
			if t.contains("goupille") and t.begins_with("Bloquer"):
				return _dire("pinces", mdl)
			return _dire("cliquet", mdl, "tens") if p[3] == "tendeur" else _dire("main", mdl)
		"protection_vis":
			return _dire("cliquet", mdl, "clip")
		"fix":
			return _dire(str(GestesPieces.SPECS[p[3]].get("fix_outil", "cliquet")), mdl, PIECES.get(p[3], "bolt"))
		"piece":
			var sp: Dictionary = GestesPieces.SPECS[p[3]]
			var pose := t.begins_with(str(sp.pose_lab))
			if pose and bool(sp.get("recipient", false)):
				return _dire("bidon", mdl)
			if pose and p[3] in POSE_DYN:
				return _dire("cle_dyn", mdl, PIECES.get(p[3], "bolt"))
			var outil := str(sp.get("dep_outil", "main"))
			return _dire(outil if not pose or outil == "cliquet" else "main", mdl, PIECES.get(p[3], "bolt"))
	return _dire("main", mdl)
