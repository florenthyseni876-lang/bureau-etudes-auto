class_name Infractions
extends RefCounted
## Détection des infractions du joueur (js/62 : detecter, constater, appelTemoin, chocAvecTiers).
##
## Une infraction ne compte que si une unité la voit. Deux exceptions, comme sur le web : la mise en scène (10 % ×
## présence, au plus une fois toutes les deux minutes, une patrouille arrive derrière le joueur ; la première infraction
## comme les suivantes) et l'appel d'un témoin 4 à 7 s après un accrochage ou un piéton renversé.
## Contrôle de conformité (vitres trop teintées, échappement trop bruyant…) : seul chemin vers ces amendes. Une patrouille
## qui croise la voiture à moins de 25 m, en la voyant plus d'une seconde, peut la contrôler ; il faut ensuite que le
## joueur s'arrête. L'état de la voiture est donné par `conformite` (lot 10, tuning).
## Chaque constat est rendu à `constatee(unite, infraction, origine, options)` et émis sur le bus (« police:infraction »).
## origine : temoin | scene | appel | choc.

const TOLERANCE := 10.0            ## km/h au-dessus de la limite avant qu'on s'en aperçoive
const ALLURE_CHOC := 2.5           ## m/s : en dessous, un contact n'est pas une infraction

const CHOC_LEGER := 4.0            ## m/s de rapprochement (14 km/h) : contre une voiture de la rue, un accrochage de manœuvre, pas une affaire
const CHOC_PATROUILLE := 5.6       ## m/s (20 km/h) : contre une patrouille, un accrochage (135 €, 2 points), pas un refus d'obtempérer

var police: Police
## Voiture → {inf: [{txt, fix, g (gravité)}], ct_jours (contrôle technique encore valable)} ; non branchée : tout est conforme
var conformite := Callable()
var constatee := Callable()        ## affaire de police (étape c)
var occupee := Callable()          ## → vrai : affaire en cours ou délai de répit, on ne constate rien de plus
var scenes := true                 ## mise en scène permise
var temps := 0.0                   ## temps de jeu (s)
var derniere := {}                 ## dernier constat (tests) : {infraction, unite, origine}

var journal: Array[Dictionary] = []        ## pourquoi et où : les derniers constats

var _exces := 0.0
var _dans_carrefour := false
var _t_controle := 0.0
var _prochain_controle := 0.0
var _prochaine_scene := 0.0
var _appel := {}
var _au_contact := false           ## un piéton est déjà touché : il ne compte qu'une fois
var _choc := {}                    ## accrochage signalé par la circulation, consommé à l'étape suivante


func reinitialiser() -> void:
	_exces = 0.0
	_dans_carrefour = false
	_t_controle = 0.0
	_prochain_controle = 0.0
	_prochaine_scene = 0.0
	_appel = {}
	_choc = {}
	derniere = {}


## Choc par la faute du joueur contre une voiture de police (hors affaire) : poursuite immédiate (niveau 2).
func choc_police(u: UnitePolice, vitesse := INF) -> void:
	var v := police.jeu.voiture_conduite
	if v and manoeuvre():
		return                        # il sortait une voiture du garage au pas
	if not (occupee.is_valid() and occupee.call()):
		if vitesse < CHOC_PATROUILLE:
			_rendre(u, {"type": "accrochage"}, "choc", {})
		else:
			_rendre(u, {"type": "police"}, "choc", {"niveau": 2})


## Événement du bus : choc du joueur contre une voiture de la ville. `allure` : vitesse du joueur juste avant (m/s).
func choc_ville(d: Dictionary) -> void:
	if absf(d.get("allure", 0.0)) >= ALLURE_CHOC and d.get("faute", true) and float(d.get("vitesse", INF)) >= CHOC_LEGER:
		_choc = {"type": "accident"}


func oublier_appel() -> void:
	_appel = {}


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
	if manoeuvre():                      # au pas, devant ou dans un garage : on manœuvre
		_au_contact = touche
		_choc = {}
		return
	var inf := {"type": "pieton"} if touche and not _au_contact else _choc
	_au_contact = touche
	_choc = {}
	if not inf.is_empty():
		var u := police.temoin(p)
		if u:
			_rendre(u, inf, "temoin", {})
		elif _appel.is_empty():
			_appel = {"infraction": inf, "t": 4.0 + police.hasard() * 3.0, "p": p}
		return
	_controler(dt, v, p, kmh)


## Contrôle de conformité (js/62 : controleConformite) : 80 % des cas, 25 % avec un contrôle technique valable ; une même
## patrouille ne contrôle qu'une fois, et au plus un contrôle toutes les quatre minutes.
func _controler(dt: float, v: Voiture, p: Vector2, kmh: float) -> void:
	var proche: UnitePolice = null
	if conformite.is_valid() and temps >= _prochain_controle and kmh <= 90.0:
		for u in police.unites:
			if u.etat in ["patrouille", "radar", "repart"] and not u.controle and Vector2(u.x, u.z).distance_to(p) < 25.0 and police.voit(u, p):
				proche = u
				break
	if proche == null:
		_t_controle = 0.0
		return
	_t_controle += dt
	if _t_controle < 1.0:
		return
	_t_controle = 0.0
	proche.controle = true
	var c: Dictionary = conformite.call(v)
	var liste: Array = c.get("inf", [])
	if liste.is_empty():
		return
	_prochain_controle = temps + 240.0
	var ct: bool = c.get("ct_jours", 0) > 0
	if police.hasard() > (0.25 if ct else 0.8):
		return
	var gravite := 0
	for l: Dictionary in liste:
		gravite += int(l.get("g", 1))
	_rendre(proche, {"type": "modifie", "ct": ct, "grave": gravite >= 4 and not ct,
		"motifs": liste.map(func(l: Dictionary) -> String: return l.txt),
		"conseils": liste.map(func(l: Dictionary) -> String: return l.get("fix", "")).filter(func(t: String) -> bool: return t != "")}, "controle", {})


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


## Le joueur entre ou sort une voiture du garage, au pas : un contact n'est ni une infraction ni, pendant une affaire, un refus.
func manoeuvre() -> bool:
	var v := police.jeu.voiture_conduite
	return v != null and absf(v.physique.u) * 3.6 < 25.0 and au_garage(Vector2(v.physique.x, v.physique.z))


## Dans un garage ou devant ses portes (la cour et le trottoir, jusqu'à la chaussée).
static func au_garage(p: Vector2) -> bool:
	return Garage.par_zone.values().any(func(g: Garage) -> bool: return is_instance_valid(g) and g.interieur.grow(4.5).has_point(p))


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
	# écart voulu avec le web, où la toute première amenait une patrouille à coup sûr : trop de police dès le début
	_prochaine_scene = temps + 120.0
	if police.hasard() > 0.1 * police.presence(p):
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
	if police.jeu.mode == "pieton" and au_garage(Vector2(police.jeu.pieton.global_position.x, police.jeu.pieton.global_position.z)):
		return                        # à pied dans un garage, au travail : jamais d'étoile
	var u := police.envoyer(a.p, false)
	if u == null:
		return
	var quoi := "un piéton renversé" if a.infraction.type == "pieton" else "un accrochage"
	Interface.notifier("Un témoin a appelé la police (%s) : une patrouille arrive." % quoi, "attention")
	_rendre(u, a.infraction, "appel", {"recherche": {"p": a.p, "r": 90.0}, "message": "Un témoin a signalé %s." % quoi})


func _rendre(u: UnitePolice, inf: Dictionary, origine: String, options: Dictionary) -> bool:
	derniere = {"unite": u, "infraction": inf, "origine": origine}
	var v := police.jeu.voiture_conduite
	var ou := v.global_position if police.jeu.mode == "volant" and v else police.jeu.pieton.global_position
	journal.append({"jour": Partie.jour, "heure": Partie.heure_texte(), "raison": inf.type, "origine": origine, "lieu": police.lieu(Vector2(ou.x, ou.z)),
		"x": snappedf(ou.x, 0.1), "z": snappedf(ou.z, 0.1), "mode": police.jeu.mode, "kmh": roundi(absf(v.physique.u) * 3.6) if v else 0})
	if journal.size() > 40:
		journal.pop_front()
	print_verbose("Police : ", journal[-1])
	Partie.emettre("police:infraction", derniere)
	if constatee.is_valid():
		constatee.call(u, inf, origine, options)
	return true
