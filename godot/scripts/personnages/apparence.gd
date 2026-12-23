class_name ApparencePersonnage
extends RefCounted
## Qui ressemble à quoi. Une apparence est le dictionnaire de ReglesEmployes.apparence (peau, cheveux, tenues, taille, barbe, lunettes) ;
## tout le reste (coiffure exacte, carrure, chaussures, vêtement de ville) se déduit de sa graine : même personne, même allure.

const TENUES_H := ["tshirt", "chemise", "pull", "veste", "chemise", "pull"]
const TENUES_F := ["tshirt", "pull", "veste", "chemise", "pull"]
const CHAUSSURES := [0x1b1816, 0x3b2719, 0xcfcac0, 0x24303f, 0x4a3426]
const IRIS := [0x3a2413, 0x4a3018, 0x35506a, 0x4b5a3a, 0x2a1a10]
const PRENOMS_F := ["Mme", "Mlle", "Madame"]


## Apparence stable tirée d'une clé (nom et plaque d'un client, rôle dans une scène…).
static func de(cle: String, fem: Variant = null) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = cle.hash()
	var f: bool = fem if fem is bool else rng.randf() < 0.45
	return ReglesEmployes.apparence(func() -> float: return rng.randf(), f)


## Client de l'atelier : sa civilité ou son prénom décide, sinon le hasard de sa graine.
static func de_client(nom: String, plaque := "") -> Dictionary:
	return de(nom + "|" + plaque, est_femme(nom))


static func est_femme(nom: String) -> Variant:
	var premier := nom.strip_edges().get_slice(" ", 0)
	if premier in PRENOMS_F or premier in ReglesEmployes.PF:
		return true
	if premier in ["M.", "Monsieur"] or premier in ReglesEmployes.PH:
		return false
	return null


static func couleur(ap: Dictionary, cle: String, defaut: int) -> Color:
	return Color.hex((int(ap.get(cle, defaut)) << 8) | 0xff)


## Les cheveux tirés au hasard s'accordent à la peau : pas de blond ni de roux sur une peau foncée, sauf une teinture sur trente.
static func cheveux_naturels(ap: Dictionary) -> int:
	var h := int(ap.get("hair", 0x3a2616))
	var clarte := couleur(ap, "skin", 0xe6b48a).get_luminance()
	var possibles := [0x16120f, 0x3a2616, 0x8a8a8a] if clarte < 0.5 else ([0x16120f, 0x3a2616, 0x6b4524, 0x8a8a8a] if clarte < 0.65 else [])
	var tirage := absi(hash([int(ap.get("seed", 0)), h]))
	if possibles.is_empty() or possibles.has(h) or tirage % 30 == 0:
		return h
	return possibles[(tirage / 31) % 2]


## Variante de maillage, couleurs (linéaires) et morphologie d'une apparence dans une tenue ("travail", "ville", "police", ou un vêtement précis).
static func detail(ap: Dictionary, tenue: String) -> Dictionary:
	var fem := bool(ap.get("fem", false))
	var graine := int(ap.get("seed", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = graine * 7919 + 13
	var hs := clampi(int(ap.get("hs", 0)), 0, 3)
	var coiffure: String
	if fem:
		coiffure = CorpsPersonnage.COIFFURES_F[hs]
	else:
		coiffure = ["court", "volume", "raie", "rase"][hs]
		if hs == 3 and rng.randf() < 0.5:
			coiffure = "degarni"
	var haut := tenue
	if tenue == "ville":
		haut = str(ap.get("habit", (TENUES_F if fem else TENUES_H)[rng.randi() % (5 if fem else 6)]))
	var coiffe := str(ap.get("coiffe", ""))
	if tenue == "police":
		coiffe = "police"
	elif tenue == "travail" and coiffe == "" and rng.randf() < 0.3:
		coiffe = "casquette"
	if coiffe != "" and coiffure in ["volume", "court_f", "raie"]:
		coiffure = "court"
	var peau := couleur(ap, "skin", 0xe6b48a)
	var cheveux := couleur({"c": cheveux_naturels(ap)}, "c", 0x3a2616)
	var dessus := couleur(ap, "work" if tenue == "travail" else "shirt", 0x1f4a8a)
	var bas := couleur(ap, "work" if tenue == "travail" else "pants", 0x20242c)
	if haut == "veste":
		dessus = dessus.lerp(Color(0.13, 0.13, 0.15), 0.6)
	var chemise := Color(0.86, 0.87, 0.88) if haut != "travail" else Color(0.32, 0.33, 0.35)
	var levres := peau.lerp(Color(0.72, 0.25, 0.25), 0.42 if fem else 0.2).darkened(0.12)
	var l: Array[Color] = [peau, cheveux, dessus, bas, couleur({"c": CHAUSSURES[rng.randi() % CHAUSSURES.size()]}, "c", 0) if tenue == "ville" else Color(0.07, 0.065, 0.06),
		Color(0.12, 0.11, 0.105) if tenue != "ville" else Color(0.75, 0.73, 0.68), Color(0.93, 0.86, 0.35), chemise, Color(0.9, 0.88, 0.86), couleur({"c": IRIS[rng.randi() % IRIS.size()]}, "c", 0),
		Color(0.025, 0.025, 0.028), levres, Color(0.09, 0.07, 0.055), Color(0.75, 0.74, 0.7), couleur(ap, "casque", 0) if ap.has("casque") else dessus.darkened(0.25)]
	var pal := PackedVector3Array()
	for c in l:
		var q := c.srgb_to_linear()
		pal.append(Vector3(q.r, q.g, q.b))
	var k := rng.randf()
	return {
		"variante": {"fem": fem, "coiffure": coiffure, "tenue": haut, "coiffe": coiffe, "lunettes": bool(ap.get("glasses", false)), "manches": haut != "tshirt" and not (haut == "police" and graine % 2 == 0)},
		"palette": pal, "barbe": 1.0 if ap.get("beard", false) else (0.0 if fem else 0.1 + 0.28 * rng.randf()),
		"taille": float(ap.get("h", 1.68 if fem else 1.76)),
		"large": lerpf(0.93, 1.13, k), "ventre": lerpf(0.92, 1.3, k * k * k + 0.1 * rng.randf()),
		"visage": Vector3(rng.randf_range(0.955, 1.045), rng.randf_range(0.97, 1.035), rng.randf_range(0.97, 1.03)), "nez": rng.randf_range(0.8, 1.3),
	}
