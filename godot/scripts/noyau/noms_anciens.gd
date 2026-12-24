class_name NomsAnciens
extends RefCounted
## Parties enregistrées avant les noms inspirés (24 décembre 2026) : les noms de voitures, de marques et de lieux gardés dans
## l'historique, les registres et les ordres en cours sont remplacés. `donnees/anciens_noms.json` ne contient que l'empreinte
## des anciens textes : aucun nom d'avant n'y est lisible. Ce que le joueur a écrit lui-même n'est jamais touché.

const FICHIER := "res://donnees/anciens_noms.json"
const SIGNES := 12
const MOTS := 9                     ## longueur du plus long nom, en mots
## Écrits par le joueur : sa marque et tout son bureau d'études, son adresse de partie à deux.
const DU_JOUEUR := ["founded", "design", "name", "pseudo", "recherche"]

static var _noms := {}
static var _debuts := {}


static func convertir(x: Variant) -> Variant:
	if _noms.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FICHIER))
		_noms = d.noms
		for e: String in d.debuts:
			_debuts[e] = true
	return _valeur(x, "")


static func _valeur(x: Variant, cle: String) -> Variant:
	if x is Dictionary:
		if cle == "marque":                 # l'entreprise du joueur (carrière, section marque) : ses propres noms
			return x
		var creee: bool = x.has("model") and Catalogues.voiture(str(x.model)).is_empty()
		for k: Variant in x:
			if not (str(k) in DU_JOUEUR or (creee and str(k) == "nom")):
				x[k] = _valeur(x[k], str(k))
		return x
	if x is Array:
		for i in x.size():
			x[i] = _valeur(x[i], cle)
		return x
	if x is String and (not x.is_valid_int() or cle == "modele"):          # un nombre seul n'est un nom de voiture que là
		return _texte(x)
	return x


static func _empreinte(t: String) -> String:
	return t.md5_text().left(SIGNES)


## Tout le texte, sinon les noms de plusieurs mots qu'il contient (« Voiture rendue : … »), le plus long d'abord.
static func _texte(t: String) -> String:
	if t.length() < 2 or t.length() > 400:
		return t
	var entier: Variant = _noms.get(_empreinte(t))
	if entier != null:
		return entier
	var mots := t.split(" ")
	if mots.size() < 2:
		return t
	var sortie: Array[String] = []
	var change := false
	var i := 0
	while i < mots.size():
		var pris := 0
		var debut := mots[i].lstrip("(«")
		if _debuts.has(_empreinte(debut)):
			for n in range(mini(MOTS, mots.size() - i), 1, -1):
				var brut := " ".join(mots.slice(i, i + n))
				var nu := brut.lstrip("(«").rstrip(".,;:!?)»")
				var neuf: Variant = _noms.get(_empreinte(nu))
				if neuf == null and nu != brut:          # « … 190 (B47) » : la parenthèse fait partie du nom
					nu = brut
					neuf = _noms.get(_empreinte(nu))
				if neuf != null:
					sortie.append(brut.replace(nu, neuf))
					pris = n
					change = true
					break
		if pris == 0:
			sortie.append(mots[i])
			pris = 1
		i += pris
	return " ".join(sortie) if change else t
