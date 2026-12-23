class_name AssociesADeux
extends RefCounted
## Acheter un garage ensemble, puis décider à deux (js/52 offer2, buyCo ; js/57 en partie à deux). Règles : Associes.
##
## L'argent de l'apport est chez l'invité, le garage chez l'hôte : l'achat se fait en trois temps, sûrs à toute coupure.
##   1. L'invité met son apport de côté DANS SA PARTIE (`engages`, écrit sur le disque), puis l'annonce avec un identifiant.
##   2. L'hôte achète, note l'identifiant et enregistre sa partie d'un seul bloc (`traites`) ; alors seulement il répond.
##   3. Refusé : l'invité reprend son apport. Accepté : il est dépensé, mais l'invité en garde la trace (`fait`).
## À chaque rencontre, l'invité redemande pour tous ses apports : l'hôte répond la même chose, sans racheter. S'il ne connaît pas
## l'apport (annonce perdue, partie reprise d'avant l'achat, nouvelle partie), il refuse et l'invité reprend son argent, une seule fois.
## La trace s'efface quand le garage est revendu (`clos`) : chacun a eu sa part.

const APPORT_MAX := 1e8

var session: PartieADeux
var societes := {}                  ## invité : image des garages dont il est associé (Associes.image)
var _offre := {}                    ## la proposition en cours : {garage, moi, lui (−1 : pas encore dit), de_moi}
var _dit := ""
var _t := 0.0
var _numero := 0
var _dernier := 0
var _reponses: Array[String] = []   ## hôte : apports jugés, à répondre dès que la partie est sur le disque


func commencer(s: PartieADeux) -> void:
	finir()
	session = s
	if not s.hote():
		for e: Dictionary in s.paies.engages:
			if _chez_lui(e):
				_annoncer(e, true)


func finir() -> void:
	session = null
	societes.clear()
	_offre = {}
	_dit = ""
	_numero = 0
	_dernier = 0
	_reponses.clear()


func _immo() -> Immobilier:
	return (session.jeu.get_meta("carriere") as Carriere).immo


# ═══════════ Proposer, répondre ═══════════

func proposer(garage: String, apport: float) -> String:
	apport = ReglesAtelier.rond(apport)
	if apport <= 0.0 or apport > Partie.argent:
		return "Apport impossible : vous n'avez pas cette somme."
	_offre = {"garage": garage, "moi": apport, "lui": -1.0, "de_moi": true}
	session.envoyer("offre", {"garage": garage, "x": apport})
	Interface.notifier("Proposition envoyée à %s : apport de %s." % [session.ami, Partie.euros(apport)], "bien")
	return ""


## Réponse à la proposition de l'autre : notre apport (0 : refus).
func repondre(garage: String, apport: float) -> String:
	if _offre.is_empty() or _offre.garage != garage or _offre.de_moi:
		return "Cette proposition n'est plus là."
	apport = ReglesAtelier.rond(apport)
	if apport <= 0.0:
		_offre = {}
		session.envoyer("offre_non", {"garage": garage})
		return ""
	if apport > Partie.argent:
		return "Apport impossible : vous n'avez pas cette somme."
	_offre.moi = apport
	if session.hote():
		session.envoyer("accord", {"garage": garage, "hote": apport, "invite": _offre.lui})      # à lui d'engager son apport
	else:
		_engager()
	return ""


func message(m: Dictionary) -> void:
	match m.m:
		"offre":
			if Immobilier.bien(m.garage).get("kind") == "garage":
				_offre = {"garage": m.garage, "moi": 0.0, "lui": m.x, "de_moi": false}
				PanneauxReseau.repondre_achat(session, m.garage, m.x)
		"offre_non":
			if _offre.get("garage") == m.garage and _offre.de_moi:
				_offre = {}
				Interface.notifier("%s refuse l'achat à deux." % session.ami, "attention")
		"accord":
			# l'hôte a dit oui à NOTRE proposition : le même garage et la somme que nous avions dite, rien d'autre
			if _offre.get("garage") == m.garage and _offre.de_moi and _offre.moi == m.invite:
				_offre.lui = m.hote
				_engager()
		"apport":
			_recevoir_apport(m)
		"apport_fait":
			_apport_fait(m)
		"societes":
			_lire_societes(m.l)
		"associe":
			if m.n > _dernier:
				_dernier = m.n
				_demande(m)


# ═══════════ Invité : engager son apport ═══════════

func _engager() -> void:
	var e := {"id": PaiesADeux.identifiant(), "x": _offre.moi, "autre": _offre.lui, "garage": _offre.garage, "hote": session.joueur_ami, "poste": session.poste_ami, "fait": false}
	_offre = {}
	if e.x > Partie.argent:
		Interface.notifier("Vous n'avez plus cette somme.", "attention")
		return
	Partie.argent -= e.x
	session.paies.engages.append(e)
	if not session.atelier._ecrire_notre_partie():
		Partie.argent += e.x
		session.paies.engages.erase(e)
		Interface.notifier("Achat impossible : votre partie ne peut pas être enregistrée.", "attention")
		return
	Partie.argent_change.emit(Partie.argent)
	_annoncer(e, false)


## Apport versé à l'hôte présent : même partie, ou même jeu après une nouvelle partie.
func _chez_lui(e: Dictionary) -> bool:
	return e.hote == session.joueur_ami or (session.poste_ami != "" and e.get("poste", "") == session.poste_ami)


func _annoncer(e: Dictionary, renvoi: bool) -> void:
	session.envoyer("apport", {"id": e.id, "x": e.x, "autre": e.autre, "garage": e.garage, "renvoi": renvoi})


func _apport_fait(m: Dictionary) -> void:
	for e: Dictionary in session.paies.engages.duplicate():
		if e.id == m.id and _chez_lui(e):
			var fait: bool = e.get("fait", false)
			if m.r != "" or m.clos:
				session.paies.engages.erase(e)
			elif fait:
				return                          # toujours associés : rien n'a changé
			e.fait = true
			if m.r != "":
				Partie.argent += e.x
				Partie.argent_change.emit(Partie.argent)
				var raison := "%s a repris sa partie avant l'achat de %s." % [session.ami, Immobilier.bien(e.garage).get("nom", "votre garage")] if fait else str(m.r)
				Interface.notifier("%s Votre apport de %s vous est rendu." % [raison, Partie.euros(e.x)], "attention")
			elif not fait:
				Interface.notifier("%s est acheté à deux : %s d'apport. Voir « Jouer à deux »." % [Immobilier.bien(e.garage).get("nom", "Le garage"), Partie.euros(e.x)], "bien")
			session.atelier._ecrire_notre_partie()


# ═══════════ Hôte : acheter ═══════════

func _recevoir_apport(m: Dictionary) -> void:
	var traites: Dictionary = session.paies.traites
	if not traites.has(m.id):
		var r := ""
		if m.renvoi or _offre.get("garage") != m.garage or _offre.moi != m.autre or (_offre.lui >= 0.0 and _offre.lui != m.x):
			r = "La proposition n'est plus valable."
		else:
			traites[m.id] = ""              # noté avant l'achat : `acheter_a_deux` enregistre la partie, avec les deux
			var ici := session
			r = _immo().acheter_a_deux(m.garage, _offre.moi, m.x, session.joueur_ami, session.ami)
			traites[m.id] = r
			if session != ici:
				return                          # séparés pendant l'achat : l'invité redemandera
			_offre = {}
		traites[m.id] = r
		if traites.size() > PaiesADeux.MEMOIRE:      # on oublie d'abord un refus : un achat oublié serait remboursé à tort
			var refus := traites.keys().filter(func(id: String) -> bool: return traites[id] != "")
			traites.erase(refus[0] if not refus.is_empty() else traites.keys()[0])
		if r != "" and not m.renvoi:
			Interface.notifier(r, "attention")
	_reponses.append(m.id + "|" + m.garage)


## La réponse n'est dite qu'une fois la partie sur le disque : ni un garage ni un refus ne peuvent être défaits en relançant le jeu.
## Sinon l'invité redemandera à la prochaine rencontre.
func _repondre() -> void:
	if _reponses.is_empty() or Sauvegarde.retenue:
		return
	var l := _reponses.duplicate()
	_reponses.clear()
	if not Sauvegarde.sauvegarder():
		return
	var communs := _communes().map(func(s: Dictionary) -> String: return s.zid)
	for t: String in l:
		var r: Variant = session.paies.traites.get(t.get_slice("|", 0))
		if r != null:
			session.envoyer("apport_fait", {"id": t.get_slice("|", 0), "r": str(r).left(300), "clos": r == "" and not t.get_slice("|", 1) in communs})


# ═══════════ Décider à deux ═══════════

## Hôte : sociétés dont l'invité présent est associé.
func _communes() -> Array:
	var soc: Dictionary = (session.jeu.get_meta("carriere") as Carriere).c.soc
	return soc.values().filter(func(s: Dictionary) -> bool: return Associes.a_deux(s) and s.associe.pid == session.joueur_ami)


func avancer(delta: float) -> void:
	if session == null or not session.hote():
		return
	_repondre()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var l := _communes().map(func(s: Dictionary) -> Dictionary: return Associes.image(s, session.prenom))
	var texte := JSON.stringify(l)
	if texte != _dit and (not l.is_empty() or _dit != ""):
		_dit = texte
		session.envoyer("societes", {"l": l.slice(0, 20)})


## Invité : demande sur un garage commun (Associes.demander).
func demander(zone: String, k: String, x := 0.0, pour := "", prop := 0) -> void:
	_numero += 1
	session.envoyer("associe", {"n": _numero, "zone": zone, "k": k, "x": x, "pour": pour, "prop": prop})


func _demande(m: Dictionary) -> void:
	var r := "Vous n'êtes pas associé de ce garage."
	for s: Dictionary in _communes():
		if s.zid == m.zone:
			r = Associes.demander(s, m, "g", session.prenom)
	if r != "":
		session.envoyer("note", {"txt": MessagesReseau.sans_controle(r).left(400), "genre": "attention"})
	_t = 0.0


static func lisible(s: Variant) -> bool:
	return s is Dictionary and ["zid", "nom", "hote"].all(func(k: String) -> bool: return s.get(k) is String) \
		and ["compte", "pct", "sal_h", "sal_g", "pret"].all(func(k: String) -> bool: return s.get(k) is float) \
		and s.get("dist") is Dictionary and ["benefice", "is", "deja", "dist", "payable"].all(func(k: String) -> bool: return s.dist.get(k) is float) \
		and s.get("prop") is Dictionary and (s.prop.is_empty() or (s.prop.get("n") is float and s.prop.get("par") is String and s.prop.get("txt") is String)) \
		and s.get("ops") is Array and s.ops.all(func(o: Variant) -> bool: return o is Dictionary and o.get("jour") is float and o.get("motif") is String and o.get("dx") is float)


func _lire_societes(l: Array) -> void:
	societes.clear()
	for s: Variant in l:
		if lisible(s):
			societes[s.zid] = s
	for e: Dictionary in session.paies.engages:      # un garage commun a disparu (revendu, partie rechargée) : l'hôte dira pourquoi
		if e.get("fait", false) and _chez_lui(e) and not societes.has(e.garage):
			_annoncer(e, true)
	session.change.emit()
