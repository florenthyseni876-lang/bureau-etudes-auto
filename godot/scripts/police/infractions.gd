class_name Infractions
extends RefCounted
## Détection des infractions du joueur (js/62 : detecter, constater, appelTemoin, chocAvecTiers).
##
## Une infraction ne compte que si une unité la voit. Deux exceptions, comme sur le web : la mise en scène (la toute
## première infraction, puis 10 % × présence, au plus une fois toutes les deux minutes, une patrouille arrive derrière le
## joueur) et l'appel d'un témoin 4 à 7 s après un accrochage ou un piéton renversé.
## Chaque constat est rendu à `constatee(unite, infraction, origine, options)` et émis sur le bus (« police:infraction »).
## origine : temoin | scene | appel | choc.

const TOLERANCE := 10.0            ## km/h au-dessus de la limite avant qu'on s'en aperçoive
const ALLURE_CHOC := 2.5           ## m/s : en dessous, un contact n'est pas une infraction

var police: Police
var constatee := Callable()        ## affaire de police (étape c)
var occupee := Callable()          ## → vrai : affaire en cours ou délai de répit, on ne constate rien de plus
var scenes := true                 ## mise en scène permise
var temps := 0.0                   ## temps de jeu (s)
var derniere := {}                 ## dernier constat (tests) : {infraction, unite, origine}

var _exces := 0.0
var _dans_carrefour := false
var _prochaine_scene := 0.0
var _appel := {}
var _au_contact := false           ## un piéton est déjà touché : il ne compte qu'une fois
var _choc := {}                    ## accrochage signalé par la circulation, consommé à l'étape suivante


func reinitialiser() -> void:
	_exces = 0.0
	_dans_carrefour = false
	_prochaine_scene = 0.0
	_appel = {}
	_choc = {}
	derniere = {}


## Choc par la faute du joueur contre une voiture de police (hors affaire) : poursuite immédiate (niveau 2).
func choc_police(u: UnitePolice) -> void:
	if not (occupee.is_valid() and occupee.call()):
		_rendre(u, {"type": "police"}, "choc", {"niveau": 2})


## Événement du bus : choc du joueur contre une voiture de la ville. `allure` : vitesse du joueur juste avant (m/s).
func choc_ville(d: Dictionary) -> void:
	if absf(d.get("allure", 0.0)) >= ALLURE_CHOC:
		_choc = {"type": "accident"}


func etape(dt: float) -> void:
	temps += dt
	_appel_temoin(dt)
	var v := police.jeu.voiture_conduite
	if police.jeu.mode != "volant" or v == null or (occupee.is_valid() and occupee.call()):
		_exces = 0.0
		_choc = {}
		return
	var ph := v.physique
	var p := Vector2(ph.x, ph.z)
	var allure := absf(ph.u)
	var kmh := allure * 3.6
	# excès de vitesse tenu plus d'une seconde
	var limite := Limitations.en(p)
	_exces = _exces + dt if kmh > limite + TOLERANCE else maxf(0.0, _exces - dt)
	if _exces > 1.0:
		_exces = 0.0
		if _constater({"type": "vitesse", "exces": kmh - limite, "limite": limite, "vitesse": kmh}, p):
			return
	# feu rouge grillé : on entre dans le carrefour pendant que le feu de sa rue est rouge
	var dedans := _carrefour(p)
	var entre := dedans and not _dans_carrefour and allure > ALLURE_CHOC
	_dans_carrefour = dedans
	if entre:
		var o := 0 if absf(sin(ph.ry)) > absf(cos(ph.ry)) else 1
		if police.circulation.feux.etat(o) == FeuxVille.ROUGE and _constater({"type": "feu"}, p):
			return
	# accrochage ou piéton renversé : une unité le voit, sinon un témoin appelle
	var touche := pieton_touche()
	var inf := {"type": "pieton"} if touche and not _au_contact else _choc
	_au_contact = touche
	_choc = {}
	if not inf.is_empty():
		var u := police.temoin(p)
		if u:
			_rendre(u, inf, "temoin", {})
		elif _appel.is_empty():
			_appel = {"infraction": inf, "t": 4.0 + police.hasard() * 3.0, "p": p}


## La voiture du joueur touche-t-elle un piéton, à plus de 2,5 m/s ?
func pieton_touche() -> bool:
	var v := police.jeu.voiture_conduite
	if v == null or absf(v.physique.u) < ALLURE_CHOC:
		return false
	var ph := v.physique
	var avant := Vector2(sin(ph.ry), cos(ph.ry))
	for q in police.circulation.pietons:
		if not q.on or absf(q.x - ph.x) > 4.0 or absf(q.z - ph.z) > 4.0:
			continue
		var rel := Vector2(q.x - ph.x, q.z - ph.z)
		var d := Vector2(maxf(0.0, absf(rel.dot(avant)) - ph.L * 0.5), maxf(0.0, absf(rel.cross(avant)) - ph.W * 0.5))
		if d.length() < 0.42:
			return true
	return false


static func _carrefour(p: Vector2) -> bool:
	return Monde.RX.any(func(a: float) -> bool: return absf(p.x - a) < 7.0) and Monde.RZ.any(func(b: float) -> bool: return absf(p.y - b) < 7.0)


func _constater(inf: Dictionary, p: Vector2) -> bool:
	var u := police.temoin(p)
	if u:
		if u.etat == "radar":
			police.hud.flasher()
		return _rendre(u, inf, "temoin", {})
	if not scenes or temps < _prochaine_scene:
		return false
	# seule la toute première infraction est mise en scène à coup sûr : la police ne doit pas être partout
	var premiere := police.dossier.scenes < 1
	_prochaine_scene = temps + (6.0 if premiere else 120.0)
	if not premiere and police.hasard() > 0.1 * police.presence(p):
		return false
	u = police.envoyer(p, true)
	return u != null and _rendre(u, inf, "scene", {})


func _appel_temoin(dt: float) -> void:
	if _appel.is_empty():
		return
	_appel.t -= dt
	if _appel.t > 0.0:
		return
	var a := _appel
	_appel = {}
	var u := police.envoyer(a.p, false)
	if u == null:
		return
	var quoi := "un piéton renversé" if a.infraction.type == "pieton" else "un accrochage"
	Interface.notifier("Un témoin a appelé la police (%s) : une patrouille arrive." % quoi, "attention")
	_rendre(u, a.infraction, "appel", {"recherche": {"p": a.p, "r": 90.0}, "message": "Un témoin a signalé %s." % quoi})


func _rendre(u: UnitePolice, inf: Dictionary, origine: String, options: Dictionary) -> bool:
	derniere = {"unite": u, "infraction": inf, "origine": origine}
	Partie.emettre("police:infraction", derniere)
	if constatee.is_valid():
		constatee.call(u, inf, origine, options)
	return true
