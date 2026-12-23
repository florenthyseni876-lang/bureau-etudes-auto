class_name MontageBE
extends RefCounted
## Règles du montage d'un moteur, sans dessin (portage de js/28-atelier.js) : ordre des étapes, inventaire de six pièces, vis à serrer dans
## l'ordre, erreurs et note. Une étape pose une pièce, sauf la culasse et ses soupapes, montées ensemble.
##
##   var m := MontageBE.new(noms des pièces)     m.saisir(étape)     m.poser()     m.serrer(vis)     → {ok, msg}

const PLACES := 6
## [rang, début ou motif du nom, consigne, outil, vis à serrer, couple]
const ORDRE := [
	[0.0, "^Bloc-cylindres|^Carters de rotor", "Le bloc est bridé sur le support de montage, plan de joint vers le haut.", "Support rotatif", 0, ""],
	[1.0, "^Vilebrequin|^Arbre excentrique", "Huilez les coussinets, posez le vilebrequin dans ses paliers puis serrez les chapeaux en partant du centre.", "Clé dynamométrique", 6, "60 Nm + 90°"],
	[2.0, "^Bielles", "Assemblez les bielles sur les manetons, coussinets huilés, chapeaux dans le bon sens.", "Clé dynamométrique", 0, "40 Nm + 90°"],
	[3.0, "^Pistons|^Rotors", "Tiercez les segments, comprimez-les avec le collier et descendez chaque piston dans son cylindre, flèche vers la distribution.", "Collier à segments", 0, ""],
	[4.0, "^Flasques latéraux", "Refermez le moteur avec les flasques latéraux et leurs joints.", "Clé dynamométrique", 6, "35 Nm"],
	[5.0, "^Carter d'huile", "Posez la pompe et la crépine, un cordon de pâte à joint, puis le carter d'huile.", "Clé à cliquet", 8, "12 Nm"],
	[6.0, "^Culasse|^Soupapes et ressorts", "Posez le joint de culasse neuf, puis la culasse avec ses soupapes. Serrez en spirale depuis le centre, en plusieurs passes.", "Clé dynamométrique", 10, "40 Nm + 90° + 90°"],
	[8.0, "^Arbres? à cames", "Huilez les paliers, posez les arbres à cames, repères de calage vers le haut.", "Clé dynamométrique", 0, "10 Nm"],
	[9.0, "^Distribution", "Calez le vilebrequin et les arbres à cames sur leurs repères, montez la distribution et tendez-la.", "Piges de calage", 0, ""],
	[10.0, "^Carter de distribution|^Carter avant", "Refermez la distribution avec son carter et un joint neuf.", "Clé à cliquet", 0, "10 Nm"],
	[11.0, "^Couvre-culasse", "Posez le couvre-culasse avec son joint.", "Clé à cliquet", 0, "9 Nm"],
	[12.0, "^Bougies|^Bobines", "Vissez les bougies à la main puis au couple, et clipsez l'allumage.", "Clé à bougie", 0, "25 Nm"],
	[13.0, "^Rampe|^Pompe haute pression|^Carburateur|^Injecteur", "Montez l'alimentation en carburant avec des joints neufs.", "Clé à cliquet", 0, "25 Nm"],
	[14.0, "^Collecteur d'admission|^Boîtier papillon|^Entrée d'air|^Vanne EGR|^Compresseur volumétrique", "Montez l'admission sur la culasse avec ses joints.", "Clé à cliquet", 0, "20 Nm"],
	[15.0, "^Collecteurs? d'échappement", "Posez le collecteur d'échappement sur ses goujons, joint neuf, écrous cuivrés.", "Clé dynamométrique", 6, "25 Nm"],
	[16.0, "^Turbocompresseur|^Tuyau d'air comprimé|^Échangeur", "Montez la suralimentation : turbo sur le collecteur, graissage, puis les tuyaux d'air.", "Clé à cliquet", 0, "30 Nm"],
	[17.0, "^Ligne d'échappement|^Catalyseur|^Sondes? lambda", "Raccordez la ligne d'échappement et ses sondes.", "Clé à cliquet", 0, "45 Nm"],
	[18.0, "^Pompe à eau|^Boîtier de thermostat", "Montez le circuit de refroidissement.", "Clé à cliquet", 0, "12 Nm"],
	[19.0, "^Poulie|^Alternateur|^Compresseur de climatisation|^Courroie d'accessoires", "Montez la poulie, les accessoires, puis passez et tendez la courroie.", "Clé à cliquet", 0, "25 Nm"],
	[20.0, "^Volant moteur|^Démarreur", "Montez le volant moteur avec des vis neuves serrées en étoile, puis le démarreur.", "Clé dynamométrique", 8, "70 Nm"],
	[21.0, "^Filtre à huile|^Jauge|^Bouchon", "Vissez le filtre à huile (joint huilé), la jauge et le bouchon.", "À la main", 0, ""],
	[22.0, "Capteur|Sonde|Débitmètre|Faisceau|Boîte à air", "Branchez les capteurs, le faisceau électrique et l'admission d'air.", "Tournevis", 0, ""],
	[23.0, "^Huile moteur", "Faites le plein d'huile jusqu'au repère maxi de la jauge.", "Bidon d'huile", 0, ""],
	[0.5, "^Coussinets de paliers", "Essuyez les portées, posez les demi-coussinets dans le bloc et huilez-les généreusement.", "Burette d'huile", 0, ""],
	[4.5, "^Pompe à huile et crépine", "Vissez la pompe à huile et sa crépine, amorcée avec un peu d'huile.", "Clé à cliquet", 0, "10 Nm"],
	[5.5, "^Joint de culasse", "Dégraissez les plans de joint et posez le joint de culasse neuf, repère « TOP » vers le haut.", "Dégraissant", 0, ""],
]

var noms: Array = []
var rangs: Array = []             ## rang de chaque pièce
var etapes: Array[Dictionary] = []   ## {rang, pieces: [n° de pièce], consigne, outil, vis, couple}
var etape := 0
var inventaire: Array[int] = []   ## étapes dont les pièces sont en poche
var choisi := 0
var erreurs := 0.0
var vis_posees := 0
var serrage := false              ## les vis de l'étape sont à serrer


static func regle(nom: String) -> Array:
	var r := RegEx.new()
	for x: Array in ORDRE:
		r.compile(x[1])
		if r.search(nom):
			return x
	return ORDRE[21]      # une pièce sans règle (allumeur) se monte avec les branchements


func _init(p_noms: Array) -> void:
	noms = p_noms
	var ordre := []
	for i in noms.size():
		var x := regle(noms[i])
		rangs.append(x[0])
		ordre.append([i, x])
	OutilsBE.trier(ordre, func(a: Array, b: Array) -> float: return float(a[1][0]) - float(b[1][0]))
	var vus := {}
	for o: Array in ordre:
		var x: Array = o[1]
		if x[0] == 0.0:
			continue
		if x[0] == 6.0 and not etapes.is_empty() and etapes[-1].rang == 6.0:
			(etapes[-1].pieces as Array).append(o[0])
			continue
		etapes.append({"rang": x[0], "pieces": [o[0]], "consigne": x[2], "outil": x[3], "vis": 0 if vus.has(x[0]) else x[4], "couple": x[5]})
		vus[x[0]] = true


func fini() -> bool:
	return etape >= etapes.size()


func courante() -> Dictionary:
	return {} if fini() else etapes[etape]


func nom_etape(i: int, liaison := " et ") -> String:
	return liaison.join((etapes[i].pieces as Array).map(func(p: int) -> String: return noms[p]))


func _premier(i: int) -> String:
	return noms[etapes[i].pieces[0]]


## Étape qui pose cette pièce, ou −1 (le bloc est déjà en place).
func etape_de(piece: int) -> int:
	return etapes.find_custom(func(e: Dictionary) -> bool: return (e.pieces as Array).has(piece))


func en_main() -> int:
	return inventaire[choisi] if choisi < inventaire.size() else -1


static func _oui(msg: String) -> Dictionary:
	return {"ok": true, "msg": msg}


func _non(msg: String, faute := 0.0) -> Dictionary:
	erreurs += faute
	return {"ok": false, "msg": msg}


func saisir(i: int) -> Dictionary:
	if inventaire.size() >= PLACES:
		return _non("Inventaire plein (%d pièces) : posez ou reposez une pièce d'abord." % PLACES)
	inventaire.append(i)
	choisi = inventaire.size() - 1
	return _oui("« %s » saisie. Visez la zone jaune du moteur pour la poser." % _premier(i) if i == etape else "« %s » rangée dans l'inventaire. Elle servira plus tard : il faut d'abord « %s »." % [_premier(i), _premier(etape)])


func choisir(k: int) -> Dictionary:
	if k < 0 or k >= inventaire.size():
		return _non("")
	choisi = k
	var i := inventaire[k]
	return _oui("« %s » en main : visez la zone jaune du moteur." % _premier(i) if i == etape else "« %s » en main. Ce n'est pas encore son tour : il faut d'abord « %s »." % [_premier(i), _premier(etape)])


## Repose la pièce en main sur son établi ; renvoie l'étape reposée dans `etape`.
func reposer() -> Dictionary:
	var i := en_main()
	if i < 0:
		return _non("Aucune pièce en main.")
	inventaire.remove_at(choisi)
	choisi = maxi(0, mini(choisi, inventaire.size() - 1))
	return {"ok": true, "msg": "« %s » reposée." % _premier(i), "etape": i}


func poser() -> Dictionary:
	var i := en_main()
	if i < 0:
		return _non("Aucune pièce en main : saisissez-en une, ou choisissez une case de l'inventaire.")
	if i != etape:
		return _non("Pas encore « %s » : il faut d'abord monter « %s »." % [_premier(i), _premier(etape)], 1.0)
	inventaire.remove_at(choisi)
	choisi = maxi(0, mini(choisi, inventaire.size() - 1))
	return _oui("")


## La pièce est en place : reste-t-il des vis ? Sinon, étape suivante.
func en_place() -> Dictionary:
	vis_posees = 0
	if int(etapes[etape].vis) > 0:
		serrage = true
		return _oui("Serrez les %d vis dans l'ordre des numéros, à %s." % [int(etapes[etape].vis), etapes[etape].couple])
	return suivante()


func serrer(k: int) -> Dictionary:
	if not serrage:
		return _non("")
	if k != vis_posees:
		return _non("Respectez l'ordre de serrage : vis n° %d d'abord, sinon la pièce se déforme." % (vis_posees + 1), 1.0)
	vis_posees += 1
	return suivante() if vis_posees >= int(etapes[etape].vis) else _oui("")


func suivante() -> Dictionary:
	serrage = false
	etape += 1
	if fini():
		return _oui("Le moteur tourne au banc de rodage.")
	var k := inventaire.find(etape)
	if k >= 0:
		choisi = k
		return _oui("Suivante : « %s », déjà dans votre inventaire." % _premier(etape))
	return _oui("")


func indice() -> Dictionary:
	if fini() or serrage:
		return _non("")
	erreurs += 0.5
	var k := inventaire.find(etape)
	if k >= 0:
		choisi = k
		return {"ok": true, "msg": "« %s » est dans votre inventaire, case %d : visez le moteur." % [_premier(etape), k + 1], "balise": false}
	return {"ok": true, "msg": "La pièce à saisir est sous le faisceau jaune : « %s »." % _premier(etape), "balise": true}


## L'ingénieur reprend la main : les pièces en poche retournent à leur place.
func rendre() -> Array[int]:
	var l := inventaire.duplicate()
	inventaire.clear()
	choisi = 0
	return l


func note(secondes: float) -> int:
	return clampi(int(OutilsBE.rond(20.0 - erreurs * 1.2 - maxf(0.0, secondes - etapes.size() * 14.0) / 30.0)), 4, 20)


## Ordre de serrage de vis posées en `pts` : en étoile pour une couronne, en spirale depuis le centre sinon.
static func ordre_serrage(pts: Array, centre: Vector3, couronne: bool) -> Array:
	var n := pts.size()
	var l := []
	if couronne:
		for i in n:
			var k := i * int(n / 2.0 + 1.0) % n
			if not l.has(k):
				l.append(k)
		for i in n:
			if not l.has(i):
				l.append(i)
		return l
	l = range(n)
	return OutilsBE.trier(l, func(a: int, b: int) -> float: return (pts[a] as Vector3).distance_to(centre) - (pts[b] as Vector3).distance_to(centre))
