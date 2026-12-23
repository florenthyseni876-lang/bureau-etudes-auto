class_name OutilsGeste
extends RefCounted
## Outil et douille d'un geste, pour la vue rapprochée (js/46 TOOLS, sockOf) : même taille de douille que la version web
## pour un modèle donné. Le geste prend l'outil tout seul ; le texte sert à lire ce que le mécanicien a en main.

const NOMS := {"main": "à la main", "cliquet": "cliquet", "cle_filtre": "clé à filtre", "tournevis": "tournevis", "boulonneuse": "boulonneuse",
	"cle_dyn": "clé dynamométrique", "bidon": "bidon de liquide", "pinces": "pinces", "presse": "repousse-piston", "seringue": "seringue d'aspiration",
	"machine": "machine à pneus"}
const A_DOUILLE := ["cliquet", "boulonneuse", "cle_dyn"]
const DOUILLES := {"bolt": [10, 12, 13, 14], "brk": [17, 19, 19], "nut": [17, 19, 19, 21], "bat": [10, 13], "alt": [13, 15], "start": [13, 15],
	"plugs": [14, 16], "glow": [8, 10, 12], "clip": [8, 10], "top": [13, 15], "inj": [8, 10], "gear": [13, 15, 17], "arm": [13, 15], "tens": [13, 15, 17], "sonde": [22]}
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


static func _dire(outil: String, mdl: String, famille: String = "") -> String:
	return "%s (douille de %d)" % [NOMS[outil], douille(mdl, famille)] if outil in A_DOUILLE and famille != "" else str(NOMS[outil])


## Outil du geste que propose ce point maintenant ("" si aucun outil à montrer).
static func pour(it: Interactif, mdl: String) -> String:
	var p := it.nom.split(":")
	var t := it.texte()
	if p[0] + ":" == GestesTuning.PREFIXE:
		return str(it.get_meta("outil", ""))
	if p[0] == "freins":
		match p[2]:
			"ecrou":
				if t.begins_with("Serrer"):
					# couple usuel d'une roue de tourisme (la version web n'en donne pas)
					return "%s, environ 110 N·m" % _dire("cle_dyn", mdl, "nut")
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
				return ""
		return _dire("cliquet", mdl, LIAISON[p[2]]) if LIAISON.has(p[2]) else _dire("main", mdl)
	if p[0] != "pieces":
		return ""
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
