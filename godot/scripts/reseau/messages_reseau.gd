class_name MessagesReseau
extends RefCounted
## Messages échangés par deux jeux (lot 15) : du JSON, relu ici et nulle part ailleurs. Ce qui arrive du réseau n'est jamais
## cru : `lire` vérifie la taille, le type du message, qui a le droit de l'envoyer, et chaque champ (genre, bornes, longueur),
## puis rend un dictionnaire NEUF qui ne contient que les champs déclarés. Un message douteux est jeté en entier.
## JSON ne connaît que nombres, textes, listes et dictionnaires : aucun objet, aucun script ne peut en sortir.
##
## Ajouter un message = une ligne dans TYPES : `de` = "hote", "invite" ou "deux" ; `champs` = nom → règle :
##   ["d", taille] dictionnaire (taille de son texte JSON) · ["l", nombre] liste · ["n", min, max] nombre fini · ["i", min, max] entier · ["t", longueur] texte sans caractère de contrôle · ["b"] oui / non

const VERSION := 16                 ## à monter dès que les messages ou les règles à deux changent
const TAILLE_MAX := 64 * 1024
const MONDE := 6000.0               ## m : bornes des positions (Regions.MONDE et ses abords)

const TYPES := {
	"bonjour": {"de": "invite", "champs": {"v": ["i", 0, 100000], "nom": ["t", 14], "code": ["t", 8], "moi": ["t", 32]}, "facultatif": {"jeu": ["t", 60]}},
	"bienvenue": {"de": "hote", "champs": {"v": ["i", 0, 100000], "nom": ["t", 14], "moi": ["t", 32], "poste": ["t", 32]}},
	"refus": {"de": "hote", "champs": {"raison": ["t", 12]}, "facultatif": {"jeu": ["t", 60], "v": ["i", 0, 100000]}},
	# où est le joueur : t = son horloge (ms), vo = au volant ; oc = ordre dont il conduit la voiture ("" : la sienne) ; piéton x, y, z, c (cap) ; voiture vx, vz, vc, vu (m/s),
	# vb (braquage), vg (gaz), vr (tr/min), vh (hauteur imposée par un pont, −1 sinon), kl (klaxon), pp (pleins phares)
	"pos": {"de": "deux", "champs": {"t": ["i", 0, 1 << 52], "vo": ["b"],
		"x": ["n", -MONDE, MONDE], "y": ["n", -100.0, 400.0], "z": ["n", -MONDE, MONDE], "c": ["n", -7.0, 7.0],
		"vx": ["n", -MONDE, MONDE], "vz": ["n", -MONDE, MONDE], "vc": ["n", -7.0, 7.0], "vu": ["n", -150.0, 150.0],
		"vb": ["n", -2.0, 2.0], "vg": ["n", -1.0, 1.0], "oc": ["t", 24], "vr": ["n", 0.0, 20000.0], "vh": ["n", -1.0, 5.0], "kl": ["b"], "pp": ["b"]}},
	"paie": {"de": "hote", "champs": {"id": ["t", 32], "x": ["n", 0.01, 100000.0], "motif": ["t", 120]}},   # PaiesADeux
	"paie_recue": {"de": "invite", "champs": {"id": ["t", 32]}},
	# garage à deux (AssociesADeux) : proposition, réponse, apport mis de côté par l'invité, verdict de l'hôte, décisions communes
	"offre": {"de": "deux", "champs": {"garage": ["t", 24], "x": ["n", 1.0, 1e8]}},
	"offre_non": {"de": "deux", "champs": {"garage": ["t", 24]}},
	"accord": {"de": "hote", "champs": {"garage": ["t", 24], "hote": ["n", 1.0, 1e8], "invite": ["n", 1.0, 1e8]}},
	"apport": {"de": "invite", "champs": {"id": ["t", 32], "x": ["n", 1.0, 1e8], "autre": ["n", 1.0, 1e8], "garage": ["t", 24], "renvoi": ["b"]}},
	"apport_fait": {"de": "hote", "champs": {"id": ["t", 32], "r": ["t", 300], "clos": ["b"]}},     # clos : acheté puis revendu
	"societes": {"de": "hote", "champs": {"l": ["l", 20]}},
	"associe": {"de": "invite", "champs": {"n": ["i", 1, 1 << 40], "zone": ["t", 24], "k": ["t", 4], "x": ["n", 0.0, 1e8], "pour": ["t", 1], "prop": ["i", 0, 1 << 40]}},
	"dodo": {"de": "deux", "champs": {"oui": ["b"]}},          # veut dormir, ou n'attend plus
	"nuit": {"de": "hote", "champs": {}},                      # les deux dorment : la nuit passe
	"siege": {"de": "hote", "champs": {"nom": ["t", 40]}, "facultatif": {"lieu": ["t", 24], "prevu": ["t", 40], "etape": ["i", 0, 3]}},     # prevu, etape : terrain réservé par l'hôte (TerrainReserve) ; marque de l'hôte ("" : aucune) et usine achetée où elle siège (absent ou "" : le terrain) : l'invité les voit
	"mot": {"de": "deux", "champs": {"txt": ["t", 80]}},
	# atelier (AtelierADeux) : l'invité demande (n = numéro de la demande), l'hôte décide et montre le résultat
	"capacites": {"de": "invite", "champs": {"xp": ["d", 1000], "outils": ["d", 500], "faits": ["l", 200]}},      # faits : les pièces qu'il a déjà changées une fois
	"geste": {"de": "invite", "champs": {"n": ["i", 1, 1 << 40], "nom": ["t", 80], "vu": ["t", 200]}},
	"tenir": {"de": "invite", "champs": {"n": ["i", 1, 1 << 40], "nom": ["t", 80]}},
	"lacher": {"de": "invite", "champs": {}},
	"action": {"de": "invite", "champs": {"n": ["i", 1, 1 << 40], "f": ["t", 16], "o": ["t", 24], "a": ["t", 4000]}},      # `a` : un panier (JSON) pour « commander »
	"reponse": {"de": "hote", "champs": {"n": ["i", 0, 1 << 40], "f": ["t", 80], "r": ["t", 300]}},
	"note": {"de": "hote", "champs": {"txt": ["t", 400], "genre": ["t", 12]}, "facultatif": {"cle": ["t", 12]}},
	"heure": {"de": "hote", "champs": {"j": ["i", 0, 1000000], "mn": ["n", 0.0, 1440.0]}},
	"garage": {"de": "hote", "champs": {"rep": ["n", 0.0, 100.0], "zone": ["t", 24], "emploi": ["d", 2000],
		"mains": ["l", 40], "outils": ["d", 500], "xp": ["d", 1000], "faits": ["l", 200], "stock": ["d", 8000],
		"cmd": ["l", 40],              # commandes attendues par ce garage (StockAtelier.cmd)
		"depots": ["d", 30000]}},      # réserves des garages de l'hôte où des voitures déposées attendent : {garage: {pièce: nombre}}
	# copie du suivi de gestion d'un garage de l'hôte (Gestion.exporter), en morceaux
	"suivi": {"de": "hote", "champs": {"i": ["i", 0, 31], "nb": ["i", 1, 32], "t": ["t", 40000]}},
	"ordre": {"de": "hote", "champs": {"o": ["d", 40000], "g": ["d", 40000], "s": ["d", 400]}},
	"ordres": {"de": "hote", "champs": {"ids": ["l", 40]}},
	"voitures": {"de": "hote", "champs": {"l": ["l", 40]}},
	# commandes de tuning (TuningADeux) : commande, place de la voiture, gestes déjà faits de l'étape, étape ouverte à la main
	"tuning": {"de": "hote", "champs": {"o": ["d", 8000], "place": ["l", 3], "f": ["l", 200], "ouvert": ["b"]}},
	"tunings": {"de": "hote", "champs": {"ids": ["l", 20]}},
	"tuning_lieux": {"de": "hote", "champs": {"equip": ["d", 2000]}},
	"voiture": {"de": "deux", "champs": {"id": ["t", 40], "couleur": ["t", 6], "tuning": ["d", 3000]}},
}


static func ecrire(type: String, champs: Dictionary = {}) -> PackedByteArray:
	var d := champs.duplicate()
	d["m"] = type
	return JSON.stringify(d).to_utf8_buffer()


## Message vérifié (champs + « m » : son type), ou {} s'il faut le jeter. `emetteur` : "hote" ou "invite".
static func lire(octets: PackedByteArray, emetteur: String) -> Dictionary:
	if octets.is_empty() or octets.size() > TAILLE_MAX:
		return {}
	var json := JSON.new()
	if json.parse(octets.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	var d: Dictionary = json.data
	var type: Variant = d.get("m")
	if not type is String or not TYPES.has(type):
		return {}
	var regle: Dictionary = TYPES[type]
	if regle.de != "deux" and regle.de != emetteur:
		return {}
	var propre := {"m": type}
	for nom: String in regle.champs:
		var v: Variant = _verifier(d.get(nom), regle.champs[nom])
		if v == null:
			return {}
		propre[nom] = v
	for nom: String in regle.get("facultatif", {}):      # absent d'une version plus ancienne : le message reste lisible
		var v: Variant = _verifier(d.get(nom), regle.facultatif[nom])
		if v != null:
			propre[nom] = v
	return propre


## Valeur vérifiée, ou null si elle ne respecte pas la règle.
static func _verifier(v: Variant, regle: Array) -> Variant:
	match regle[0]:
		"b":
			return v if v is bool else null
		"n", "i":
			if not (v is float or v is int) or not is_finite(v) or v < regle[1] or v > regle[2]:
				return null
			if regle[0] == "n":
				return float(v)
			return int(v) if float(v) == floorf(v) else null
		"d":
			return v if v is Dictionary and JSON.stringify(v).length() <= int(regle[1]) else null
		"l":
			return v if v is Array and v.size() <= int(regle[1]) else null
		"t":
			return v if v is String and v.length() <= int(regle[1]) and not _controle(v) else null
	return null


static func _controle(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c < 32 or (c >= 127 and c < 160) or (c >= 0x200b and c <= 0x200f) or (c >= 0x202a and c <= 0x202e):
			return true
	return false


## Texte sans caractère de contrôle (retours à la ligne compris), prêt à être envoyé.
static func sans_controle(s: String) -> String:
	if not _controle(s):
		return s
	var r := ""
	for i in s.length():
		r += " " if _controle(s[i]) else s[i]
	return r


## Prénom affichable (js/56 cleanName) : lettres, chiffres, espace, apostrophe, tiret ; 14 caractères ; « Mécano » sinon.
## Version du jeu de l'autre, telle qu'il la dit : chiffres, lettres, points, barres et « · » seulement.
static func version_propre(s: String) -> String:
	return RegEx.create_from_string("[^0-9A-Za-zéè./· -]").sub(s.left(60), "", true)


static func nom_propre(s: String) -> String:
	var r := ""
	for i in mini(s.length(), 60):
		var c := s.unicode_at(i)
		if (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 0xc0 and c <= 0x17f) or c in [32, 39, 45]:
			r += s[i]
	r = r.strip_edges().left(14).strip_edges()
	return r if r != "" else "Mécano"
