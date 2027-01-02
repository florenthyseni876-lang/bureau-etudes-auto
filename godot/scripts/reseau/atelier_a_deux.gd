class_name AtelierADeux
extends Node
## L'atelier à deux (lot 15, étape 2 ; js/56 et js/57). L'HÔTE décide de tout : horloge, argent, clients, pièces. L'INVITÉ envoie
## des DEMANDES (« visser le bouchon », « prendre un filtre »), jamais des résultats. L'hôte rejoue la demande chez lui avec les
## mêmes fonctions et les mêmes refus que pour lui-même, mais avec les mains, les outils et l'expérience de l'invité ; puis il
## montre le nouvel état. Un geste déjà fait est donc refusé tout seul : jamais payé ni compté deux fois.
##
## Chez l'invité, l'atelier n'est qu'une image de celui de l'hôte (Atelier.mandataire, Interactions.detour), et sa propre partie
## est mise de côté : écrite sur le disque à l'arrivée, rétablie au départ avec l'expérience gagnée en plus, rien d'autre.
##
## Argent et expérience : à chacun les siens. La paie d'une voiture va à qui l'a rendue (PaiesADeux) ; le compte d'un garage reste à
## l'hôte qui en est patron.

const PORTEE := 2.5                 ## m tolérés en plus de la portée d'un point (il est montré avec un léger retard)
const PORTEE_VOITURE := 6.0
const PORTEE_COMPTOIR := 7.0
const TENIR_MAX := 30.0             ## s : au-delà, un geste continu s'arrête seul
const XP_MAX := 100000.0
const LONGUE_ATTENTE := 3.0         ## s : au-delà, l'attente du modèle d'une voiture est écrite au journal
const A_POSER_MAX := 60             ## voitures de l'hôte en attente de leur modèle
const ACTIONS := ["accepter", "rendre", "capot", "pont", "placer", "roues", "inspecter", "demonter", "monter", "remettre", "valise", "prendre",
	"besoins", "rapporter", "deposer", "reclamer", "commander", "suivi", "auto", "auto_finir", "t_accepter", "t_etape", "t_rendre"]
const GESTES := ["vidange:", "freins:", "pieces:", GestesTuning.PREFIXE]      ## points faits par l'hôte pour l'invité (familles de gestes détaillés)
const MORCEAU := 40000              ## caractères d'un message du suivi de gestion
const ETATS := ["arrivee", "accueil", "depot", "travail"]

var session: PartieADeux
var jeu: Jeu
var a: Atelier
var tuning := TuningADeux.new()
# ── hôte ──
var mains := InventaireAtelier.new()        ## ce que porte l'invité
var xp_ami := {}
var faits_ami := {}                ## travaux que l'invité a déjà faits une fois (Atelier.sans_delai)
var essai := EssaiRoute.new()               ## essai sur route de l'invité
var _derniere := 0                          ## numéro de la dernière demande traitée : une demande répétée est ignorée
var _a_annoncer: Array[String] = []        ## ce que l'invité vient de faire, dit à l'hôte après son geste
var _tenu: Interactif
var _tenu_depuis := 0.0
var _dits := {}                             ## ce que l'invité sait déjà : id → texte JSON
var _ids := ""
var _garage := ""
var _positions := {}
var _t_etat := 0.0
var _t_heure := 0.0
var _t_positions := 0.0
# ── invité ──
var _numero := 0
var _emploi := {}
var _zone := "garage1"
var _solo := {}                             ## notre propre partie, mise de côté
var _ecrire_solo := false
var _paie_a_ecrire := false                 ## une paie touchée n'est pas encore sur le disque
var _avant := {}                            ## réglages de l'atelier à rétablir
var _cibles := {}                           ## id → [x, z, cap] des voitures de clients qui bougent
var _continu := ""
var _a_poser := {}                          ## invité : id → dernier message d'une voiture dont le modèle se calcule en fond
var _aide := {}                             ## travail sur la voiture de l'hôte, reçu avant sa voiture
var _t_reponse := 0.0
var _suivi := ""                            ## copie du suivi de gestion, en cours de réception
var _morceaux := 0
# ── les deux ──
var _conduite := ""                         ## ordre dont l'autre joueur conduit la voiture
var _derniere_place := Vector2.INF
var _crue_a := 0                  ## ms : moment où cette place a été crue


func commencer() -> void:
	name = "AtelierADeux"
	a = jeu.atelier
	a.qui = "h" if session.hote() else "g"
	a.nom_ami = session.ami
	if not session.hote():
		TravailContinu.de(jeu).arreter("")
	if session.hote():
		tuning.commencer(self)
		a.joueurs = 2
		a.nom_invite = session.ami
		a.compte_ami = "p:" + session.joueur_ami
		a.mains_ami = mains
		_verser()                               # ce qu'une coupure avait laissé en attente
		essai.atelier = a
		essai.conducteur = func() -> Voiture:
			var o := a.ordre_par_id(_conduite) if _conduite != "" else {}
			return a.voiture_de(o) if not o.is_empty() else null
		Sauvegarde.apres_chargement.connect(_partie_rechargee)
		Partie.evenement.connect(_annoncer)
		jeu.interactions.action_faite.connect(_geste_hote)
	else:
		_mettre_de_cote()
		tuning.commencer(self)
		session.envoyer("capacites", {"xp": _solo.xp, "outils": _solo.outils, "faits": _solo.faits})


func finir() -> void:
	if not session.hote():
		TravailContinu.de(jeu).arreter("")
	_a_poser.clear()
	fin_conduite_ami()
	tuning.finir()
	a.qui = ""
	essai.conducteur = Callable()
	essai.free()
	if session.hote():
		Sauvegarde.apres_chargement.disconnect(_partie_rechargee)
		Partie.evenement.disconnect(_annoncer)
		jeu.interactions.action_faite.disconnect(_geste_hote)
		for o: Dictionary in a.ordres:
			o.erase("resp")
		_lacher()
		a.joueurs = 1
		a.compte_ami = ""
		a.mains_ami = null
		a.reprendre_mains(mains.objets)
		mains.objets = []
	else:
		_reprendre_solo()
	queue_free()


## L'hôte a rechargé sa partie : les pièces que l'invité portait alors sont déjà revenues à l'étagère (Atelier.lire) ; celles
## qu'il a en main n'existent plus, sinon elles compteraient deux fois.
func _partie_rechargee() -> void:
	_tenu = null
	_conduite = ""
	mains.objets.clear()
	_dits.clear()
	_garage = ""
	tuning.oublier()


## Appelée à chaque image pendant la partie à deux.
func avancer(delta: float) -> void:
	if session.hote():
		_avancer_hote(delta)
	else:
		_avancer_invite(delta)


func message(m: Dictionary) -> void:
	match m.m:
		"capacites":
			_capacites(m)
		"geste":
			_repondre(m, _geste(m))
		"tenir":
			_repondre(m, _tenir(m))
		"lacher":
			_lacher()
		"action":
			_repondre(m, _action(m))
		"paie":
			_toucher(m)
		"paie_recue":
			session.paies.recu(session.joueur_ami, m.id)
		"reponse":
			_reponse(m)
		"note":
			Interface.notifier(m.txt, m.genre, str(m.get("cle", "")))
			if str(m.txt).begins_with(BilanJournee.RENDUE_CHEZ_AMI):
				BilanJournee.chez_ami(jeu.get_meta("carriere"), session.ami, 1, 0.0)
		"heure":
			Partie.jour = m.j
			Partie.minute = m.mn
		"garage":
			_lire_garage(m)
		"ordre":
			if not _attend_sa_voiture(m):
				_lire_ordre(m)
		"ordres":
			_oublier_a_poser("ordre", m.ids)
			_lire_presents(m.ids)
		"tuning":
			if not _attend_sa_voiture(m):
				tuning.lire_commande(m)
		"tunings":
			_oublier_a_poser("tuning", m.ids)
			tuning.lire_presents(m.ids)
		"tuning_lieux":
			tuning.lire_lieux(m)
		"suivi":
			_lire_suivi(m)
		"voitures":
			for l: Variant in m.l:
				if l is Array and l.size() == 4 and l[0] is String and l.slice(1).all(func(x: Variant) -> bool: return x is float and absf(x) < MessagesReseau.MONDE):
					if _a_poser.has(l[0]):
						_deplacer_a_poser(_a_poser[l[0]], l)
					elif not tuning.position(l[0], [l[1], l[2], l[3]]):
						_cibles[l[0]] = [l[1], l[2], l[3]]


# ═══════════ Hôte : faire à la place de l'invité ═══════════

func _capacites(m: Dictionary) -> void:
	if not xp_ami.is_empty() or not mains.objets.is_empty():
		return                                  # une seule fois, à l'arrivée
	for k: String in ReglesAtelier.competences() + ["preparation"]:
		var v: Variant = m.xp.get(k, 0.0)
		xp_ami[k] = clampf(v, 0.0, XP_MAX) if v is float and is_finite(v) else 0.0
	for k: String in ReglesAtelier.outils_catalogue():
		if m.outils.get(k) is float and m.outils[k] == 1.0:
			mains.outils[k] = 1
	for id: Variant in m.faits:
		if id is String and not Catalogues.piece(id).is_empty():
			faits_ami[id] = 1


## Exécute `faire` avec les mains et l'expérience de l'invité ; ses notifications lui sont envoyées, et la partie n'est
## enregistrée qu'une fois nos propres mains retrouvées.
func _a_sa_place(faire: Callable, o: Dictionary = {}) -> Variant:
	var inv := a.inventaire
	var xp := a.xp
	var faits: Dictionary = a.stats.get_or_add("faits", {})
	var notes := []
	if not Atelier.a_moi(o):                    # sur la voiture de l'hôte, on travaille avec les pièces et les outils de l'hôte
		a.inventaire = mains
	a.xp = xp_ami
	a.stats.faits = faits_ami
	a.qui = "g"
	a.nom_ami = session.prenom
	var e: Dictionary = session.presence.etat if session.presence else {}
	a.ou_je_suis = Vector3(e.x, e.y, e.z) if not e.is_empty() else Vector3.INF
	Interface.detournees = notes
	Sauvegarde.retenue = true
	var r: Variant = faire.call()
	a.inventaire = inv
	a.xp = xp
	a.stats.faits = faits
	a.qui = "h"
	a.nom_ami = session.ami
	a.ou_je_suis = Vector3.INF
	Interface.detournees = null
	Sauvegarde.relacher()
	for t: String in _a_annoncer:
		Interface.notifier(t, "info")
	_a_annoncer.clear()
	for n: Array in notes:
		session.envoyer("note", {"txt": MessagesReseau.sans_controle(str(n[0])).left(400), "genre": str(n[1]).left(12), "cle": str(n[2]).left(12)})
	return r


## Chacun apprend ce que l'autre prend en charge ou rend.
func _annoncer(nom: String, d: Dictionary) -> void:
	if nom == "atelier:annonce":            # l'accueil est à tous les deux : la file, un client qui s'impatiente ou s'en va
		session.envoyer("note", {"txt": MessagesReseau.sans_controle(d.texte).left(400), "genre": d.genre, "cle": d.cle})
		return
	var t := ""
	match nom:
		"atelier:travail_accepte":
			t = "%%s s'occupe de la %s de %s." % [a.nom_voiture(d.ordre), d.client]
		"atelier:voiture_rendue":
			t = "%%s a rendu la %s de %s : %s." % [d.voiture, d.client, "★".repeat(int(d.note))]
	if t == "":
		return
	if a.qui == "g":
		_a_annoncer.append(t % session.ami)
	else:
		session.envoyer("note", {"txt": MessagesReseau.sans_controle(t % session.prenom).left(400), "genre": "info"})


func _geste_hote(i: Interactif) -> void:
	if GESTES.any(func(g: String) -> bool: return i.nom.begins_with(g)):
		a.prendre_en_charge(_ordre_du_point(i.nom))


## L'état d'abord, la réponse ensuite : quand elle arrive, l'invité voit déjà le résultat.
func _repondre(m: Dictionary, raison: String) -> void:
	_dire_etat()
	tuning.dire()
	session.envoyer("reponse", {"n": m.n, "f": str(m.get("f", m.get("nom", ""))).left(80), "r": MessagesReseau.sans_controle(raison).left(300)})


func _nouvelle(m: Dictionary) -> bool:
	if m.n <= _derniere:
		return false
	_derniere = m.n
	return true


func _pres_de(p: Vector3, portee: float) -> bool:
	var e: Dictionary = session.presence.etat
	return not e.is_empty() and not e.vo and Vector2(float(e.x) - p.x, float(e.z) - p.z).length() <= portee


## Le point demandé, s'il existe, s'il est du ressort de l'invité, à sa portée et disponible ; sinon la raison (texte).
func _point(nom: String) -> Variant:
	if not GESTES.any(func(g: String) -> bool: return nom.begins_with(g)):
		return "À deux, l'hôte s'en occupe."
	for i: Interactif in jeu.interactions.liste:
		if i.nom == nom:
			if not i.est_visible():
				return "Trop tard : ce geste est déjà fait."
			if not _pres_de(i.position(), i.portee + PORTEE):
				return "Approchez-vous."
			var r := jeu.interactions.raison_dite(i)      # avec les mots du lieu : pont, ou chandelles dans la rue
			return i if r == "" else r
	return "Trop tard : ce geste est déjà fait."


## Ordre d'un geste détaillé (« famille:ordre:point »).
func _ordre_du_point(nom: String) -> Dictionary:
	return a.ordre_par_id(nom.get_slice(":", 1))


func _geste(m: Dictionary) -> String:
	if not _nouvelle(m):
		return ""
	return _a_sa_place(func() -> String:
		var i: Variant = _point(m.nom)
		if i is String:
			return i
		# le point a pu changer de sens entre-temps (dévisser → revisser) : on ne fait que ce que l'invité a vu
		if (i as Interactif).continu or MessagesReseau.sans_controle((i as Interactif).texte()).left(200) != m.vu:
			return "Trop tard : ce geste est déjà fait."
		a.prendre_en_charge(_ordre_du_point(m.nom))
		(i as Interactif).action.call()
		return "", _ordre_du_point(m.nom))


func _tenir(m: Dictionary) -> String:
	if not _nouvelle(m):
		return ""
	_lacher()
	return _a_sa_place(func() -> String:
		var i: Variant = _point(m.nom)
		if i is String:
			return i
		if not (i as Interactif).continu:
			return "Trop tard : ce geste est déjà fait."
		_tenu = i
		_tenu_depuis = 0.0
		return "", _ordre_du_point(m.nom))


func _lacher() -> void:
	if _tenu == null:
		return
	var i := _tenu
	_tenu = null
	if i.relache.is_valid():
		_a_sa_place(func() -> void: i.relache.call(), _ordre_du_point(i.nom))


func _action(m: Dictionary) -> String:
	if not _nouvelle(m):
		return ""
	if not m.f in ACTIONS:
		return "Demande inconnue."
	var r := str(_a_sa_place(func() -> String: return a.mots(a.ordre_par_id(m.o), _faire(m.f, m.o, m.a)), a.ordre_par_id(m.o)))
	if m.f in ["rendre", "auto_finir", "t_rendre"]:
		_dire_etat()                            # son expérience d'abord : il l'écrit sur son disque avec la paie
		_verser()
	return r


## Hôte : envoie tout ce qui est dû à l'invité ; la dette reste notée jusqu'à son reçu.
func _verser() -> void:
	for p: Dictionary in session.paies.a_verser(session.joueur_ami):
		session.envoyer("paie", {"id": p.id, "x": p.x, "motif": p.motif})


## Invité : touche une paie. Elle est écrite dans notre partie avant le reçu.
func _toucher(m: Dictionary) -> void:
	if not m.id in session.paies.recues:
		session.paies.recues.append(m.id)
		while session.paies.recues.size() > PaiesADeux.MEMOIRE:
			session.paies.recues.pop_front()
		Partie.argent += m.x
		Partie.argent_change.emit(Partie.argent)
		Interface.notifier("%s : +%s" % [m.motif, Partie.euros(m.x)], "bien")
		if str(m.motif).begins_with("Voiture rendue") or str(m.motif).begins_with("Tuning"):
			BilanJournee.chez_ami(jeu.get_meta("carriere"), session.ami, 0, m.x)
		_paie_a_ecrire = true
	# pas de reçu tant que la partie n'est pas écrite (disque plein…) : l'hôte la renverra, et on réessaiera d'écrire
	if _paie_a_ecrire:
		if not _ecrire_notre_partie():
			return
		_paie_a_ecrire = false
	session.envoyer("paie_recue", {"id": m.id})


## Notre partie telle qu'à l'arrivée, avec l'argent et l'expérience gagnés ici.
func _notre_partie() -> Dictionary:
	var d: Dictionary = _solo.partie
	d.partie.argent = Partie.argent
	d.sections["reseau"] = session.paies.ecrire()
	var xp: Dictionary = (_solo.xp as Dictionary).duplicate()
	for k: String in a.xp:
		xp[k] = maxf(float(xp.get(k, 0.0)), float(a.xp[k]))
	if d.sections.get("atelier") is Dictionary:
		d.sections.atelier.xp = xp
		if d.sections.atelier.get("stats") is Dictionary:
			d.sections.atelier.stats["faits"] = (a.stats.get("faits", {}) as Dictionary).duplicate()
	if d.sections.get("carriere") is Dictionary:      # son bilan du jour et ses visites, rien d'autre de sa carrière
		var c: Dictionary = (jeu.get_meta("carriere") as Carriere).c
		d.sections.carriere.journee = (c.journee as Dictionary).duplicate(true)
		d.sections.carriere.visites = (c.visites as Dictionary).duplicate()
	return d


func _ecrire_notre_partie() -> bool:
	return _ecrire_solo and Sauvegarde.ecrire_fichier(Sauvegarde.fichier, JSON.stringify(_notre_partie(), "\t"))


func _faire(f: String, cible: String, arg: String) -> String:
	# ── réserve et établi : `cible` est le garage ──
	if f in ["prendre", "besoins", "rapporter", "deposer"]:
		var g := a.garages.get(cible) as GarageAtelier
		if g == null or cible != a.zone_travail() and not _lieux_des_depots().has(cible):
			return "Ce n'est pas votre garage."
		var meuble := g.etabli if f == "deposer" else g.etagere
		if meuble == null or not _pres_de(meuble.global_position, PORTEE_VOITURE):
			return "Approchez-vous."
		match f:
			"prendre":
				return a.prendre_etagere(cible, arg) if not Catalogues.piece(arg).is_empty() else "Pièce inconnue."
			"besoins":
				a.dire_prises(cible, a.prendre_besoins(cible))
			"rapporter":
				Interface.notifier("%d pièce(s) rapportée(s) au stock." % a.rapporter_neuves(cible), "info")
			"deposer":
				return _deposer_usagees()
		return ""
	if f == "commander":
		return _commander(cible, arg)
	if f == "suivi":
		return _montrer_suivi(cible)
	if f.begins_with("t_"):
		return tuning.faire(f, cible, arg)
	# ── ordre de travail ──
	var o := a.ordre_par_id(cible)
	if o.is_empty() or o.has("staff") or (o.has("noir") and not Atelier.a_moi(o)) or not o.get("etat", "") in ETATS:
		return "Cette voiture n'est plus là."
	if Atelier.a_moi(o) and f in ["accepter", "rendre"]:
		return "C'est la voiture de %s : rien à rendre ni à payer." % session.prenom
	var v := a.voiture_de(o)
	var g := a.garage_de(o)
	if f in ["accepter", "rendre"]:
		if not _pres_de(g.comptoir.global_position, PORTEE_COMPTOIR) and not (v and _pres_de(v.global_position, PORTEE_VOITURE)):
			return "Approchez-vous du comptoir."
		if f == "accepter":
			if not o.etat in ["accueil", "depot"]:
				return "Trop tard : ce travail est déjà pris."
			if o.etat == "depot" and a._scene.get(o.id, {}).get("conducteur"):
				return "La voiture se gare encore."
			a.accepter(o)
			return ""
		var r := a.pret_a_rendre(o)
		if r != "":
			return r
		a.payer_ami = _payer_ami.bind(o)
		var job := a.rendre(o)
		a.payer_ami = Callable()
		if job.is_empty():
			return "Impossible de rendre cette voiture."
		Interface.notifier("Voiture rendue : %s %s." % ["★".repeat(int(job.note)), job.client], "bien")
		return ""
	if f in ["auto", "auto_finir"]:
		return _auto(f, o, v, arg)
	if o.etat != "travail":
		return "Le travail n'a pas commencé."
	if v == null or not _pres_de(v.global_position, PORTEE_VOITURE):
		return "Approchez-vous."
	# bascules : `arg` dit l'état voulu ; s'il y est déjà, l'autre joueur vient de le faire
	match f:
		"capot":
			return a.basculer_capot(o) if str(int(o.st.capot)) != arg else ""
		"pont":
			var p := a.pont_de(v)
			return a.basculer_pont(o) if p == null or ("1" if p.cible > 0.01 else "0") != arg else ""
		"placer":
			return PlacementPont.placer(a, o)
		"roues":
			var ax := arg.left(2)
			if not ax in ["av", "ar"]:
				return "Demande inconnue."
			return a.basculer_roues(o, ax) if str(int(o.st[ax])) != arg.substr(2) else ""
		"valise":
			return a.lire_valise(o)
		"reclamer":
			return a.prendre_en_charge(o, true)
	if not o.parts.has(arg) or Catalogues.piece(arg).is_empty():
		return "Pièce inconnue."
	if f != "inspecter" and a.pieces_par_gestes(o).has(arg):
		return "Cette pièce se change à la main, sur la voiture."
	match f:
		"inspecter":
			return a.inspecter(o, arg)
		"demonter":
			return a.demonter(o, arg) if not o.parts[arg].has("na") else "Pièce inconnue."
		"monter":
			return a.monter(o, arg)
		"remettre":
			return a.remettre_ancienne(o, arg)
	return "Demande inconnue."


## Paie de l'invité pour une voiture rendue. La dette est notée avant l'enregistrement de la partie (Atelier.rendre), envoyée après :
## voir PaiesADeux.
func _payer_ami(j: Dictionary, em: Dictionary, o: Dictionary) -> float:
	var soc: Variant = (jeu.get_meta("carriere") as Carriere).c.soc.get(o.zone)
	if em.get("net", false) and soc is Dictionary and Associes.a_deux(soc) and soc.associe.pid == session.joueur_ami:
		return 0.0                      # chez lui aussi : la facture entre au compte commun, il touche salaire et dividendes
	var x := PaiesADeux.part(j, em)
	session.paies.devoir(session.joueur_ami, x, "Voiture rendue : %s" % j.voiture)
	return x


## L'invité commande à l'ordinateur du bureau (js/59 « order », payeur « emp ») : seulement si l'employeur paie, livraison du lendemain.
func _commander(zone: String, texte: String) -> String:
	var g := a.garages.get(zone) as GarageAtelier
	if g == null or g.ordinateur == null or zone != a.zone_travail():
		return "Ce n'est pas votre garage."
	if not _pres_de(g.ordinateur.global_position, PORTEE_VOITURE):
		return "Approchez-vous."
	if a.payeur(zone) != "emp":
		return "Le compte du garage paie ces pièces : c'est %s qui commande." % session.prenom
	var json := JSON.new()
	if json.parse(texte) != OK or not json.data is Dictionary:
		return "Commande illisible."
	var panier := {}
	for id: String in json.data:
		var n: Variant = json.data[id]
		if Catalogues.piece(id).is_empty() or not n is float or n != floorf(n) or n < 1.0 or n > 99.0:
			return "Commande illisible."
		panier[id] = int(n)
	var r := a.stock.commander(zone, panier, "next", "emp", a.t_abs())
	if not r.ok:
		return str(r.why)
	var quoi := ", ".join(panier.keys().map(func(id: String) -> String: return "%d × %s" % [panier[id], str(Catalogues.piece(id).nom).to_lower()]))
	Interface.notifier("Commande passée : livraison %s." % StockAtelier.texte_echeance(int(r.ord.due), a.t_abs()), "bien")
	_a_annoncer.append("%s a commandé : %s." % [session.ami, quoi])
	return ""


## L'invité consulte à l'ordinateur les comptes d'un garage de l'hôte : une copie, qu'il ne peut que lire (js/65 « req » / « mir »).
func _montrer_suivi(zone: String) -> String:
	var g := a.garages.get(zone) as GarageAtelier
	var car := jeu.get_meta("carriere") as Carriere
	if g == null or g.ordinateur == null or not car.possede(zone):
		return "Ce garage n'est pas à %s." % session.prenom
	if not _pres_de(g.ordinateur.global_position, PORTEE_VOITURE):
		return "Approchez-vous."
	var texte := car.gestion.exporter(zone, session.prenom, a.compte_ami)
	var nb := ceili(texte.length() / float(MORCEAU))
	if nb > 32:
		return "Les comptes de ce garage sont trop longs pour être envoyés."
	for i in nb:
		session.envoyer("suivi", {"i": i, "nb": nb, "t": texte.substr(i * MORCEAU, MORCEAU)})
	return ""


## Invité : un morceau du suivi ; au dernier, le panneau s'ouvre.
func _lire_suivi(m: Dictionary) -> void:
	if m.i == 0:
		_suivi = ""
		_morceaux = 0
	if m.i != _morceaux:
		return
	_suivi += m.t
	_morceaux += 1
	if _morceaux < m.nb:
		return
	var car := jeu.get_meta("carriere") as Carriere
	if car.gestion.importer(_suivi) and jeu.mode == "pieton":
		PanneauxGestion.vue.f = {"per": "tout", "tri": "date"}
		Interface.fermer_tout()
		PanneauxGestion.ouvrir(car, str(car.gestion.copie.z))
	_suivi = ""


## Travail automatique de l'invité (js/55). « auto » : pièces, diagnostic, voiture sur le pont ; ses gestes sont ensuite des demandes comme
## les autres. « auto_finir » : ce que les gestes n'ont pas fait, puis la voiture rendue si `arg` vaut « 1 ». Tout refus est celui de l'hôte.
func _auto(f: String, o: Dictionary, v: Voiture, arg: String) -> String:
	if v == null or v == jeu.voiture_conduite or str(o.id) == _conduite or o.etat == "arrivee" or a._scene.get(o.id, {}).get("conducteur"):
		return "Cette voiture roule."
	if Atelier.a_moi(o):
		return "C'est la voiture de %s." % session.prenom
	if f == "auto":
		var r := a.auto_preparer(o)
		if r != "":
			return r
		a.prendre_en_charge(o)
		TravailContinu.de(jeu).mettre_sur_pont(o)
		return ""
	if o.etat != "travail":
		return "Le travail n'a pas commencé."
	if not _pres_de(v.global_position, PORTEE_VOITURE):
		return "Approchez-vous."
	var avant := int(a.stats.rendues)
	a.payer_ami = _payer_ami.bind(o)
	var fait := a.travail_auto(o, arg == "1")
	a.payer_ami = Callable()
	if int(a.stats.rendues) > avant:
		Interface.notifier("Voiture rendue : %s %s." % ["★".repeat(int(a.hist[0].note)), o.client], "bien")
	return fait


## L'invité pose ses pièces usagées à l'établi : elles passent dans l'inventaire de l'hôte, qui les revend ou les rend au client.
func _deposer_usagees() -> String:
	var n := 0
	for i in range(mains.objets.size() - 1, -1, -1):
		if mains.objets[i].k == "usagee" and _hote_inventaire().size() < ReglesAtelier.INV_MAX:
			_hote_inventaire().append(mains.retirer(i))
			n += 1
	Interface.notifier("%d pièce(s) usagée(s) laissée(s) à %s." % [n, session.prenom], "info")
	return "" if n > 0 or mains.nombre("usagee") == 0 else "L'inventaire de %s est plein." % session.prenom


var _inventaire_hote: InventaireAtelier

func _hote_inventaire() -> Array:
	return _inventaire_hote.objets


func _avancer_hote(delta: float) -> void:
	_inventaire_hote = a.inventaire
	tuning.avancer_hote(delta)
	if _tenu:
		_tenu_depuis += delta
		var i := _tenu
		var possible := _tenu_depuis < TENIR_MAX and i.est_visible() and _pres_de(i.position(), i.portee + PORTEE) \
			and str(_a_sa_place(func() -> String: return i.pourquoi_pas(), _ordre_du_point(i.nom))) == ""      # ses outils, pas ceux de l'hôte
		if possible:
			_a_sa_place(func() -> void: i.action.call(minf(delta, 0.1)), _ordre_du_point(i.nom))
		else:
			_lacher()
	_t_heure -= delta
	if _t_heure <= 0.0:
		_t_heure = 0.5
		session.envoyer("heure", {"j": Partie.jour, "mn": clampf(Partie.minute, 0.0, 1440.0)})
	if _conduite != "" or not essai.ess.is_empty():
		_a_sa_place(func() -> void: essai._physics_process(delta))
	_t_positions -= delta
	if _t_positions <= 0.0:
		_t_positions = 0.1
		_dire_positions()
	_t_etat -= delta
	if _t_etat <= 0.0:
		_t_etat = 0.2
		# l'huile et le filtre d'une vidange passent des mains au chariot dès qu'on les a (GestesVidange)
		if not mains.objets.is_empty():
			_a_sa_place(func() -> void:
				for o: Dictionary in a.ordres:
					for g: GestesTravail in a.familles_de(o):
						if g is GestesVidange and not Atelier.a_moi(o):
							(g as GestesVidange)._prendre_fournitures())
		_dire_etat()


# ═══════════ Hôte : montrer l'état ═══════════

func _partages() -> Array:
	return a.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") in ETATS and not o.has("staff") and (not o.has("noir") or Atelier.a_moi(o)) and a.voiture_de(o) != null)


## Garages de l'hôte où des voitures déposées attendent : son ami peut y travailler, même si l'hôte est employé ailleurs.
func _lieux_des_depots() -> Array:
	var l := []
	for o: Dictionary in a.ordres:
		if o.has("depot") and o.get("etat", "") in ETATS and not l.has(str(o.zone)):
			l.append(str(o.zone))
	return l


func _dire_etat() -> void:
	var l := _partages()
	for o: Dictionary in l:
		var v := a.voiture_de(o)
		var p := a.pont_de(v)
		var gestes := {}
		for g: GestesTravail in a.familles_de(o):
			gestes[(g.get_script() as GDScript).get_global_name()] = g.ecrire()
		var d := {"o": o, "g": gestes, "s": {"x": snappedf(v.physique.x, 0.01), "z": snappedf(v.physique.z, 0.01), "ry": snappedf(wrapf(v.physique.ry, -PI, PI), 0.001),
			"haut": p != null and p.voiture == v and p.cible > 0.01, "h": p.hauteur if p and p.voiture == v else 0.0}}
		# la hauteur seule ne vaut pas un envoi (le pont de l'invité monte tout seul), ni la position (voir _dire_positions)
		var cle := JSON.stringify([o, gestes, d.s.haut])
		if _dits.get(o.id, "") != cle:
			_dits[o.id] = cle
			session.envoyer("ordre", d)
	var ids := l.map(func(o: Dictionary) -> String: return o.id)
	if str(ids) != _ids:
		_ids = str(ids)
		session.envoyer("ordres", {"ids": ids})
		for id: String in _dits.keys():
			if not id in ids:
				_dits.erase(id)
	if xp_ami.is_empty():
		return                                  # il n'a pas encore dit son expérience : on lui en renverrait une vide
	var zone := a.zone_travail()
	var g := {"rep": a.reputation, "zone": zone, "emploi": a.employeur(), "mains": mains.objets, "outils": mains.outils,
		"xp": xp_ami, "faits": faits_ami.keys(), "stock": a.stock._lieu(zone).p, "cmd": a.stock.commandes(zone).slice(0, 40), "depots": {}}
	for z: String in _lieux_des_depots():
		if z != zone:
			g.depots[z] = a.stock._lieu(z).p
	var texte := JSON.stringify(g)
	if texte != _garage:
		_garage = texte
		session.envoyer("garage", g)


## Voitures de clients qui ont bougé (arrivée, départ, poussée, conduite par l'hôte).
func _dire_positions() -> void:
	var l := []
	for o: Dictionary in _partages():
		if o.id == _conduite or Atelier.a_moi(o):
			continue
		var p := a.voiture_de(o).physique
		var place := [o.id, snappedf(p.x, 0.01), snappedf(p.z, 0.01), snappedf(wrapf(p.ry, -PI, PI), 0.001)]
		if _positions.get(o.id) != place:
			_positions[o.id] = place
			l.append(place)
	if not l.is_empty():
		session.envoyer("voitures", {"l": l.slice(0, 40)})


# ═══════════ Voiture d'un client conduite par l'autre joueur ═══════════

## Ordre de la voiture que NOUS conduisons ("" si ce n'est pas celle d'un client).
func ordre_conduit() -> String:
	var o := a.ordre_de_voiture(jeu.voiture_conduite)
	return str(o.get("id", ""))


func conduite_ami(etat: Dictionary) -> void:
	var o := a.ordre_par_id(etat.oc)
	var v := a.voiture_de(o) if not o.is_empty() else null
	if v == null:
		return
	var place := Vector2(etat.vx, etat.vz)
	if _conduite != etat.oc:
		if session.hote():
			# il monte : la voiture est confiée, au sol, libre, et il est à côté
			if o.etat != "travail" or v == jeu.voiture_conduite or not is_nan(v.hauteur_imposee) or place.distance_to(Vector2(v.position.x, v.position.z)) > 5.0:
				return
		elif v == jeu.voiture_conduite:
			v.physique.placer(v.physique.x, v.physique.z, v.physique.ry)
			jeu.descendre()                     # monté en même temps que l'hôte : il garde le volant
			Interface.notifier("%s conduit déjà cette voiture." % session.ami, "attention")
		fin_conduite_ami()
		_conduite = etat.oc
		_derniere_place = place
		_crue_a = Time.get_ticks_msec()
		v.verrouillee = true
	# plus vite que toute voiture : on n'y croit pas. Le temps compte depuis la dernière place crue, pas depuis
	# l'image d'avant : sinon un seul à-coup chez l'ami (image longue, réseau) faisait tout refuser jusqu'au bout
	var ecoule := (Time.get_ticks_msec() - _crue_a) / 1000.0
	if session.hote() and place.distance_to(_derniere_place) > 90.0 * ecoule + 3.0:
		return
	_derniere_place = place
	_crue_a = Time.get_ticks_msec()
	_cibles.erase(_conduite)
	essai.vitesse_ami = etat.vu
	v.placer(Vector3(place.x, v.position.y, place.y), etat.vc)


func fin_conduite_ami() -> void:
	if _conduite == "":
		return
	var o := a.ordre_par_id(_conduite)
	var v := a.voiture_de(o) if not o.is_empty() else null
	if v and o.get("etat", "") == "travail":
		v.verrouillee = false
	_conduite = ""


# ═══════════ Invité : sa partie de côté, celle de l'hôte à l'écran ═══════════

func _mettre_de_cote() -> void:
	_ecrire_solo = Sauvegarde.sauvegarder()
	_paie_a_ecrire = not _ecrire_solo
	_solo = {"partie": Sauvegarde.vers_dictionnaire(), "xp": a.xp.duplicate(), "outils": a.inventaire.outils.duplicate(),
		"faits": (a.stats.get("faits", {}) as Dictionary).keys()}
	if jeu.mode == "volant":
		jeu.voiture_conduite.placer(jeu.voiture_conduite.position, jeu.voiture_conduite.physique.ry)
		jeu.descendre()
	Partie.invite = true
	a._vider()
	a.file.clear()
	a.inventaire.lire({"objets": [], "outils": _solo.outils})
	_avant = {"employeur": a.fournisseur_employeur, "arrivees": a.arrivees_automatiques}
	a.arrivees_automatiques = false
	a.fournisseur_employeur = func() -> Variant: return _emploi if not _emploi.is_empty() else null
	a.mandataire = _mander
	a.essai.set_physics_process(false)          # c'est l'hôte qui suit notre essai sur route
	jeu.interactions.detour = _detour
	for n in _carriere():
		n.set_process(false)                    # salariés, noir, rendez-vous, usure, dépannages : c'est la carrière de l'hôte qui vit


func _carriere() -> Array[Node]:
	var l: Array[Node] = []
	if jeu.has_meta("carriere"):
		l.append(jeu.get_meta("carriere") as Node)
	for m in jeu.modules:
		if m.name == "ModuleCarriere":
			l.append(m)
	for nom in ["MaVoiture", "Depannage", "Tuning", "Tuning/Clients"]:      # usure de notre voiture, automobilistes en panne, clients de tuning
		l.append(jeu.get_node(nom))
	return l


func _reprendre_solo() -> void:
	Partie.invite = false
	(jeu.get_meta("carriere") as Carriere).gestion.copie = {}
	_repondu()
	a.mandataire = Callable()
	a.essai.set_physics_process(true)
	fermer_aides()
	jeu.interactions.detour = Callable()
	a.fournisseur_employeur = _avant.employeur
	a.arrivees_automatiques = _avant.arrivees
	for n in _carriere():
		n.set_process(true)
	_ecrire_notre_partie()                      # d'abord sur le disque, même si le jeu se ferme
	var d := _notre_partie()
	if not Fermeture.en_cours and jeu.is_inside_tree() and not jeu.is_queued_for_deletion():
		Sauvegarde.appliquer(JSON.parse_string(JSON.stringify(d)))


## Atelier.mandataire : une action de l'atelier devient une demande.
func _mander(action: String, cible: String, arg: String) -> void:
	_numero += 1
	_attendre_reponse()
	a.reponses.erase(action)
	session.envoyer("action", {"n": _numero, "f": action, "o": cible, "a": arg})


func _attendre_reponse() -> void:
	Partie.attente_hote = true
	_t_reponse = 3.0


func _repondu() -> void:
	if Partie.attente_hote:
		Partie.attente_hote = false
		Partie.reponse_hote.emit()


## Interactions.detour : vrai si le point est l'affaire de l'hôte.
func _detour(i: Interactif, phase: String) -> bool:
	if GESTES.any(func(g: String) -> bool: return i.nom.begins_with(g)):
		match phase:
			"fait":
				_numero += 1
				_attendre_reponse()
				session.envoyer("geste", {"n": _numero, "nom": i.nom.left(80), "vu": MessagesReseau.sans_controle(i.texte()).left(200)})
			"tenir":
				if _continu != i.nom:
					_numero += 1
					_continu = i.nom
					session.envoyer("tenir", {"n": _numero, "nom": i.nom.left(80)})
			"lacher":
				if _continu != "":
					_continu = ""
					session.envoyer("lacher")
		return true
	if i.nom == "pont" or i.nom.begins_with("monde:pont:"):
		for o: Dictionary in a.ordres:
			var q := PontElevateur.proche(a.voiture_de(o)) if a.voiture_de(o) else null
			if q and q.commande == i.noeud and PlacementPont.a_placer(a, q) == o:
				PlacementPont.placer(a, o)
				return true
			var p := a.pont_de(a.voiture_de(o))
			if p and p.commande == i.noeud:
				var r := a.basculer_pont(o)
				if r != "":
					Interface.notifier(r, "attention")
				return true
		Interface.notifier("Il faut la voiture d'un client sur ce pont.", "attention")
		return true
	if i.nom.begins_with("monde:porte:") and Immobilier.bien(i.nom.get_slice(":", 2)).get("kind", "") == "garage":
		PanneauxReseau.garage(session, i.nom.get_slice(":", 2))
		return true
	if i.nom == "monde:porte:appart":
		session.sommeil.vouloir()
		return true
	if i.nom.begins_with("atelier:") and i.nom.ends_with(":etabli"):
		_mander("deposer", i.nom.get_slice(":", 1), "")
		return true
	if i.nom.begins_with("atelier:") and i.nom.ends_with(":ordinateur"):
		var z := i.nom.get_slice(":", 1)
		if z == a.zone_travail() and a.payeur(z) == "emp":
			return false                        # l'employeur paie : l'invité commande aussi (js/59)
		_mander("suivi", z, "")                 # garage de l'hôte : ses comptes, en lecture
		return true
	if i.nom.begins_with("tuning:") or i.nom.begins_with("atelier:") and not i.nom.ends_with(":ordinateur"):
		return false                            # panneaux du comptoir, de l'étagère, de la voiture : leurs boutons demandent à l'hôte
	Interface.notifier("Chez %s, seul l'hôte (qui a ouvert la partie) peut faire cela." % session.ami, "attention")
	return true


## Une voiture que l'on n'a pas encore et dont le modèle n'est pas calculé : la calculer ici figerait l'image (et, sur un petit
## processeur, l'autre joueur nous croirait parti). On garde le message ; le suivant pour cette voiture le remplace.
func _attend_sa_voiture(m: Dictionary) -> bool:
	var o: Dictionary = m.o
	if not o.get("id") is String or not o.get("mdl") is String or o.has("noir"):
		return false                            # illisible (refusé plus loin), ou voiture de l'hôte, déjà là
	var ici: Dictionary = a.ordre_par_id(o.id) if m.m == "ordre" else tuning._clients().par_id(o.id)
	if not ici.is_empty() or FabriqueVoitures.demander(o.mdl):
		_a_poser.erase(o.id)
		return false
	if _a_poser.size() < A_POSER_MAX or _a_poser.has(o.id):
		m.depuis = _a_poser[o.id].depuis if _a_poser.has(o.id) else Time.get_ticks_msec()
		_a_poser[o.id] = m
	return true


## L'hôte n'a plus ces voitures-là.
func _oublier_a_poser(genre: String, ids: Array) -> void:
	for id: String in _a_poser.keys():
		if _a_poser[id].m == genre and not id in ids:
			_a_poser.erase(id)


## Elle a bougé pendant l'attente : elle paraîtra à sa nouvelle place ([id, x, z, cap]).
func _deplacer_a_poser(m: Dictionary, l: Array) -> void:
	if m.m == "tuning":
		m.place = l.slice(1)
	else:
		m.s.merge({"x": l[1], "z": l[2], "ry": l[3]}, true)


## Une voiture prête par image au plus.
func _poser_les_pretes() -> void:
	for id: String in _a_poser.keys():
		if FabriqueVoitures.demander(_a_poser[id].o.mdl):
			var m: Dictionary = _a_poser[id]
			_a_poser.erase(id)
			message(m)
			var attente := (Time.get_ticks_msec() - int(m.depuis)) / 1000.0
			if attente > LONGUE_ATTENTE:
				print("À deux, invité : voiture d'un client (%s) attendue %.1f s" % [m.o.mdl, attente])
			return


func _avancer_invite(delta: float) -> void:
	_poser_les_pretes()
	tuning.avancer_invite(delta)
	if Partie.attente_hote:
		_t_reponse -= delta
		if _t_reponse <= 0.0:
			_repondu()
	if not _aide.is_empty() and session.presence.voiture:
		var m := _aide
		_aide = {}
		_lire_ordre(m)
	for id: String in _cibles.keys():
		var o := a.ordre_par_id(id)
		var v := a.voiture_de(o) if not o.is_empty() else null
		if v == null or v == jeu.voiture_conduite or o.get("etat", "") == "depart":
			_cibles.erase(id)
			continue
		var c: Array = _cibles[id]
		var k := 1.0 - exp(-10.0 * delta)
		var ici := Vector2(v.position.x, v.position.z)
		var la := Vector2(c[0], c[1])
		if ici.distance_to(la) > 15.0 or ici.distance_to(la) < 0.01:
			ici = la
			_cibles.erase(id)
		var q := ici.lerp(la, k)
		v.placer(Vector3(q.x, v.position.y, q.y), lerp_angle(v.physique.ry, c[2], k if _cibles.has(id) else 1.0))


func _reponse(m: Dictionary) -> void:
	a.reponses[m.f] = m.r
	if m.n == _numero:
		_repondu()
	if m.f in ["auto", "auto_finir"]:
		return                                  # TravailContinu le dit
	if m.r != "":
		_continu = ""
		Interface.notifier(m.r, "attention")
	elif m.f.begins_with("vidange:") and m.f.ends_with(":jauge"):
		for g: GestesTravail in a.familles_de(a.ordre_par_id(m.f.get_slice(":", 1))):
			if g is GestesVidange:
				(g as GestesVidange)._montrer_jauge("Contrôle à la jauge")


func _lire_garage(m: Dictionary) -> void:
	a.reputation = m.rep
	var nouvelle: bool = _emploi.is_empty()
	_emploi = m.emploi
	if a.garages.has(m.zone):
		# la carte mène au garage de l'hôte : notre propre but attend (il revient avec notre partie). Un lieu choisi pendant la visite reste.
		if (nouvelle or _zone != m.zone) and is_instance_valid(Carte.instance):
			Carte.instance.definir_repere(m.zone)
		_zone = m.zone
	a.xp = m.xp
	for id: Variant in m.faits:
		if id is String:
			(a.stats.get_or_add("faits", {}) as Dictionary)[id] = 1
	a.inventaire.lire({"objets": m.mains.filter(func(it: Variant) -> bool: return it is Dictionary and it.get("k") is String and it.get("id") is String), "outils": m.outils})
	a.stock._lieu(_zone).p = m.stock
	a.stock.cmd = m.cmd.filter(_commande_lisible)
	for z: String in m.depots:
		if a.garages.has(z) and m.depots[z] is Dictionary:
			a.stock._lieu(z).p = m.depots[z]
	if nouvelle:
		_rejoindre_le_garage()


## Arrivée : dans la cour du garage où l'hôte travaille, sauf si l'on y est déjà.
func _rejoindre_le_garage() -> void:
	var g: GarageAtelier = a.garages[Tuning.EMPLOIS.get(str(_emploi.get("id", "")), _zone)]      # préparateur, carrossier : là où il travaille
	var c := Vector3(g.cour.get_center().x, 0.0, g.cour.get_center().y)
	# il était chez lui ou dans son usine : il en sort d'abord, sinon il serait posé sous le garage, la ville toujours cachée
	var car := jeu.get_meta("carriere") as Carriere
	car.logis.sortir()
	car.usines.sortir()
	if jeu.pieton.position.distance_to(c) > 40.0:
		var d := g.comptoir.global_position - c
		jeu.pieton.placer(Vector3(c.x, jeu.ville.hauteur_sol(c.x, c.z), c.z), atan2(d.x, d.z))


static func _commande_lisible(c: Variant) -> bool:
	if not (c is Dictionary and c.get("lieu") is String and c.get("items") is Dictionary and c.get("due") is float):
		return false
	return c.items.keys().all(func(id: String) -> bool: return not Catalogues.piece(id).is_empty() and c.items[id] is float)


## Un ordre de l'hôte est-il lisible ? (un hôte abîmé ne doit pas planter l'invité non plus)
static func ordre_lisible(o: Dictionary) -> bool:
	for k: String in ["id", "zone", "client", "etat", "mdl", "plaque", "type", "nom"]:
		if not o.get(k) is String:
			return false
	if (o.has("depot") or o.etat == "depot") and not (o.get("depot") is Dictionary and o.depot.get("jour") is float):
		return false
	for k: String in ["st", "rem", "done", "insp", "parts", "comp", "reemp"]:
		if not o.get(k) is Dictionary:
			return false
	for k: String in ["couleur", "km", "ot0", "promis", "taux", "avance", "ni"]:
		if not o.get(k) is float:
			return false
	if not o.ordre is Array or not o.ordre.all(func(id: Variant) -> bool: return id is String and o.parts.get(id) is Dictionary):
		return false
	if not o.parts.keys().all(func(id: String) -> bool: return not Catalogues.piece(id).is_empty() and o.parts[id] is Dictionary):
		return false
	return ["capot", "av", "ar"].all(func(k: String) -> bool: return o.st.get(k) is float) and o.etat in ETATS


func _lire_ordre(m: Dictionary) -> void:
	var o: Dictionary = m.o
	if not ordre_lisible(o) or not a.garages.has(o.zone) or not ["x", "z", "ry", "h"].all(func(k: String) -> bool: return m.s.get(k) is float):
		return
	var ici := a.ordre_par_id(o.id)
	if o.get("noir") is Dictionary:
		o.noir = {"ext": "ami", "zone": o.zone, "prix": 0.0}      # la voiture de l'autre : ni « à moi », ni payée
		if ici.is_empty():
			_ouvrir_aide(o, m)
			return
	if ici.is_empty():
		m.s.pont = m.s.h if m.s.get("haut") == true else -1.0
		a._restaurer(o, m.s, m.g)
		if o.etat == "arrivee":                 # encore au volant : il descendra à son arrivée
			var s: Dictionary = a._scene[o.id]
			s.client.queue_free()
			s.client = null
			Interface.notifier("%s arrive %s : %s" % [o.client, StockAtelier.au(a.garages[o.zone].nom), a.demande_dite(o)], "info", Atelier.cle_client(o.client))
		return
	# même dictionnaire (les points et les gestes le tiennent) : on remplace son contenu
	var avant: String = ici.etat
	ici.clear()
	ici.merge(o)
	if avant == "arrivee" and o.etat != "arrivee":
		a._client_descend(ici)
	if avant != "travail" and o.etat == "travail":
		a.confier(ici)
	ici.etat = o.etat
	if o.etat == "travail" and o.get("symp") is Dictionary:
		a._brancher_gestes(ici)             # la cause vient peut-être d'être trouvée
	for g: GestesTravail in a.familles_de(ici):
		var d: Variant = m.g.get((g.get_script() as GDScript).get_global_name())
		if d is Dictionary:
			g.lire(d)
	var v := a.voiture_de(ici)
	var p := a.pont_de(v)
	if p and (p.cible > 0.01) != (m.s.get("haut") == true):
		if m.s.get("haut") == true:
			p.voiture = v
			p.cible = float(p.get_meta("haut", PontElevateur.HAUT))      # pont, ou chandelles
		else:
			p.cible = 0.0


## Ordres que l'hôte a encore ; les autres clients repartent avec leur voiture.
func _lire_presents(ids: Array) -> void:
	for o: Dictionary in a.ordres.duplicate():
		if o.get("etat", "") != "depart" and not o.id in ids:
			if a.voiture_de(o) == jeu.voiture_conduite:
				jeu.voiture_conduite.placer(jeu.voiture_conduite.position, jeu.voiture_conduite.physique.ry)
				jeu.descendre()
			if o.has("noir"):
				_fermer_aide(o)
			else:
				a._faire_partir(o)


## L'hôte travaille sur sa propre voiture (MaVoiture) : on peut l'aider. Sa voiture est celle que montre PresenceAmi.
func _ouvrir_aide(o: Dictionary, m: Dictionary) -> void:
	var v := session.presence.voiture
	if v == null:
		_aide = m
		return
	var mv := MaVoiture.de(jeu)
	if o.zone == "route" and mv:                # ses chandelles et son bac, au bord de la route
		mv._chandelles.global_position = Vector3(m.s.x, 0.0, m.s.z)
		mv._chandelles.rotation.y = m.s.ry
		mv._chandelles.equipe = true
		mv._chandelles.voitures = func() -> Array: return [v] if is_instance_valid(v) else []
		mv._chandelles.regler_hauteur(m.s.h, v if m.s.h > 0.01 else null)
		var b := Basis(Vector3.UP, m.s.ry)
		mv._bac.global_position = Vector3(m.s.x, 0, m.s.z) + b.x * (v.carrosserie.W * 0.5 + 0.9) - b.z * 0.6
	a.ordres.append(o)
	a._scene[o.id] = {"voiture": v, "client": null, "conducteur": null}
	PointsAtelier.points_de_voiture(a, o, v)
	a._brancher_gestes(o)
	for g: GestesTravail in a.familles_de(o):
		var d: Variant = m.g.get((g.get_script() as GDScript).get_global_name())
		if d is Dictionary:
			g.lire(d)
	Interface.notifier("%s travaille sur sa voiture (%s) : vous pouvez l'aider." % [session.ami, o.nom], "info")


## Invité : plus aucun travail sur la voiture de l'hôte.
func fermer_aides() -> void:
	if session.hote():
		return
	for o: Dictionary in a.ordres.duplicate():
		if o.has("noir"):
			_fermer_aide(o)


func _fermer_aide(o: Dictionary) -> void:
	a.fermer_a_moi(o, session.presence.voiture if session.presence else null)
	var mv := MaVoiture.de(jeu)
	if mv and mv.travail().is_empty():
		mv._ranger_cric()
		mv.reprendre_chandelles()
