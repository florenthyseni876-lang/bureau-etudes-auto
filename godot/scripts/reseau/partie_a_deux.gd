class_name PartieADeux
extends Node
## Jouer à deux (lot 15 ; portage de js/56). L'un ouvre sa partie, l'autre la rejoint avec une adresse et un code.
## L'HÔTE fait autorité ; l'INVITÉ envoie des demandes. Ce fichier tient la liaison (accueil, code, version, coupure) et la
## présence de l'autre ; le transport est neutre (Transport), les messages sont vérifiés par MessagesReseau.
##
## Seul, on ne paie rien : aucun port ouvert, aucun nœud en plus, `_process` arrêté.
##
## API : heberger(prenom) ; rejoindre(adresse, code, prenom) ; quitter() ; etat ("seul", "ouverture", "attente", "appel",
## "a_deux") ; hote() ; ami (prénom de l'autre) ; code ; adresses() ; envoyer(type, champs, sur) ; signal `change`.
## Partie.a_deux est vrai pendant qu'on joue à deux : le menu et les panneaux n'arrêtent alors plus le monde.

signal change                       ## état, prénom ou message : le panneau se redessine

const LETTRES := "BCDFGHJKLMNPQRSTVWXZ"     ## js/56 ALPHA : sans voyelle, pas de mot par hasard
const LONGUEUR_CODE := 4
const ENVOI := 0.05                 ## s entre deux positions (web : 0,1)
const SILENCE := 12.0               ## s sans nouvelle : liaison perdue (js/56 TIMEOUT)
const POLITESSE := 5.0              ## s pour se présenter après avoir frappé
const LONGUE_IMAGE := 2.0           ## s : au-delà, l'image figée est écrite au journal
const APPEL := 15.0                 ## s pour obtenir une réponse
const MESSAGES_PAR_S := 200.0       ## au-delà, l'autre jeu est fautif : on coupe
const REFUS_MAX := 20               ## messages illisibles tolérés
const CODES_FAUX := 5               ## essais avant une pause de PAUSE_CODES secondes
const PAUSE_CODES := 30.0
const REPOS_MOT := 0.8              ## s entre deux messages écrits (js/56)
const REFUS := {
	"code": "Ce n'est pas le bon code : demandez-le à l'autre joueur.",
	"complet": "Cette partie a déjà deux joueurs.",
	"version": "Vous et l'autre joueur n'avez pas la même version du jeu. Installez tous les deux la dernière version, puis réessayez.",
	"patience": "Trop d'essais avec un mauvais code : attendez une demi-minute.",
}

var jeu: Jeu
var transport: Transport
var etat := "seul"
var code := ""
var ami := ""                       ## prénom de l'autre joueur, quand on est à deux
var message := ""                   ## dernière erreur ou nouvelle, pour le panneau
var sommeil := SommeilADeux.new()
var paies := PaiesADeux.new()       ## section « reseau » de la sauvegarde
var associes := AssociesADeux.new()
var joueur_ami := ""                ## identifiant de la partie de l'autre (paies dues, garages communs)
var poste_ami := ""                 ## invité : identifiant du jeu de l'hôte, le même après une nouvelle partie
var presence: PresenceAmi           ## l'autre joueur dans le monde
var atelier: AtelierADeux           ## les clients et les gestes, à deux
var prenom := ""
var _hote := false
var _lien := 0                      ## correspondant accepté (hôte) ou hôte joint (invité)
var _salle := {}                    ## hôte : ceux qui ont frappé sans s'être encore présentés → heure d'arrivée
var _code_donne := ""
var _debut := 0                     ## heure de l'ordinateur au début de la session (ms)
var _t := 0.0                       ## horloge de la session (s) : temps réel, ni pause ni ralenti
var _nouvelles := 0.0               ## dernière fois qu'on a reçu quelque chose de l'autre
var _t_envoi := 0.0
var _credit := MESSAGES_PAR_S
var _illisibles := 0
var _codes_faux := 0
var _reprise_codes := 0.0
var _version_dite := 0.0            ## pas deux fois le même avertissement de version en 30 s
var _voiture_dite := []
var _siege_dit := []             ## hôte : marque et lieu annoncés à l'invité (vide : rien encore)
var _mot_dit := -10.0
var _mot_recu := -10.0


func _init() -> void:
	name = "PartieADeux"
	process_mode = Node.PROCESS_MODE_ALWAYS     # le menu ne coupe pas la liaison


func _ready() -> void:
	set_process(false)
	add_to_group(Fermeture.EN_PREMIER)
	Partie.evenement.connect(_sur_evenement)


## Ce qui revient à un associé, présent ou non (Associes) : dû dans notre partie, envoyé s'il est là.
func _sur_evenement(nom: String, d: Dictionary) -> void:
	if nom == "carriere:associe_paye":
		paies.devoir(d.joueur, d.x, d.motif)
		if a_deux() and _hote and d.joueur == joueur_ami:
			atelier._verser()
	elif nom == "carriere:associe_dit" and a_deux() and _hote and d.joueur == joueur_ami:
		envoyer("note", {"txt": MessagesReseau.sans_controle(d.txt).left(400), "genre": "info"})


func _exit_tree() -> void:
	Partie.evenement.disconnect(_sur_evenement)
	quitter()                           # nouvelle partie, fermeture du jeu (Fermeture.quitter libère la scène)


func hote() -> bool:
	return _hote


func a_deux() -> bool:
	return etat == "a_deux"


func adresses() -> Array[String]:
	return transport.adresses() if transport else ([] as Array[String])


# ═══════════ Ouvrir, rejoindre, quitter ═══════════

## `steam` : ouvrir par Steam (invitation d'un ami), sinon sur le réseau local.
func heberger(p_prenom: String, steam := false) -> void:
	_preparer(p_prenom, true, "ouverture", TransportSteam.PREFIXE if steam else "")
	if paies.moi == "":
		paies.moi = PaiesADeux.identifiant()
	if Reglages.poste == "":
		Reglages.poste = PaiesADeux.identifiant()
		Reglages.enregistrer()
	code = "" if transport.authentifie() else _nouveau_code()
	transport.heberger()


func rejoindre(adresse: String, p_code: String, p_prenom: String) -> void:
	_preparer(p_prenom, false, "appel", adresse)
	if paies.moi == "":
		paies.moi = PaiesADeux.identifiant()
	_code_donne = p_code.strip_edges().to_upper().left(8)
	transport.rejoindre(adresse)


func _preparer(p_prenom: String, p_hote: bool, p_etat: String, adresse: String) -> void:
	quitter()
	prenom = MessagesReseau.nom_propre(p_prenom)
	_hote = p_hote
	etat = p_etat
	message = ""
	_debut = Time.get_ticks_msec()
	_t = 0.0
	_nouvelles = 0.0
	_codes_faux = 0
	_reprise_codes = 0.0
	_mot_dit = -10.0
	_mot_recu = -10.0
	transport = Transport.choisir(adresse)
	transport.pret.connect(_pret)
	transport.arrive.connect(_arrive)
	transport.recu.connect(_recu)
	transport.parti.connect(_parti)
	transport.echec.connect(_echec)
	set_process(true)
	change.emit()


## Quitte la partie à deux (ou ferme la partie ouverte) en prévenant l'autre ; sans effet si on joue seul.
func quitter() -> void:
	if transport == null:
		return
	_separer()
	_couper()
	message = ""
	change.emit()


func _couper() -> void:
	for s: Signal in [transport.pret, transport.arrive, transport.recu, transport.parti, transport.echec]:
		for c in s.get_connections():
			s.disconnect(c.callable)
	transport.fermer()
	transport = null
	_lien = 0
	_salle.clear()
	_hote = false
	etat = "seul"
	code = ""
	set_process(false)


static func _nouveau_code() -> String:
	var s := ""
	for i in LONGUEUR_CODE:
		s += LETTRES[randi() % LETTRES.length()]
	return s


## Invitation Steam acceptée, en jeu ou au lancement.
func suivre_invitation(adresse: String) -> void:
	if adresse == "" or a_deux():
		return
	rejoindre(adresse, "", Reglages.prenom)
	PanneauxReseau.ouvrir(self)


# ═══════════ Liaison ═══════════

func _pret() -> void:
	etat = "attente"
	change.emit()


func _echec(raison: String) -> void:
	_couper()
	message = raison
	change.emit()


func _arrive(qui: int) -> void:
	if _hote:
		_salle[qui] = _t
	else:
		_lien = qui
		_nouvelles = _t
		envoyer("bonjour", {"v": MessagesReseau.VERSION, "nom": prenom, "code": _code_donne, "moi": paies.moi, "jeu": VersionJeu.texte()})


func _parti(qui: int, voulu: bool) -> void:
	_salle.erase(qui)
	if qui == _lien:
		if not a_deux():
			_perdu("L'autre jeu a coupé la connexion.")
		else:
			_perdu(("%s a quitté la partie." if voulu else "Connexion perdue avec %s.") % ami)


## L'autre n'est plus là. L'hôte garde sa partie ouverte ; l'invité se retrouve seul.
func _perdu(raison: String) -> void:
	var a_prevenir := a_deux()
	print("À deux, %s : %s (sans nouvelles depuis %.1f s)" % ["hôte" if _hote else "invité", raison, _t - _nouvelles])
	_separer()
	if _hote:
		if _lien > 0:
			transport.renvoyer(_lien)
		_lien = 0
		etat = "attente"
		raison += " Votre partie reste ouverte."
	else:
		_couper()
	message = raison
	if a_prevenir:
		Interface.notifier(raison, "attention")
	change.emit()


func envoyer(type: String, champs: Dictionary = {}, sur := true) -> void:
	if transport and _lien > 0:
		transport.envoyer(_lien, MessagesReseau.ecrire(type, champs), sur)


func _recu(qui: int, octets: PackedByteArray) -> void:
	if _hote and _salle.has(qui):
		_accueillir(qui, MessagesReseau.lire(octets, "invite"))
		return
	if qui != _lien:
		return
	_credit -= 1.0
	var m := MessagesReseau.lire(octets, "invite" if _hote else "hote")
	if m.is_empty():
		_illisibles += 1
	if _credit < 0.0 or _illisibles > REFUS_MAX:
		transport.renvoyer(qui)
		_perdu("L'autre jeu envoie des messages incompréhensibles : liaison coupée.")
		return
	if m.is_empty():
		return
	_nouvelles = _t
	match m.m:
		"bienvenue":
			if etat == "appel":
				if m.v != MessagesReseau.VERSION:
					_echec(_a_mettre_a_jour(int(m.v)))
				else:
					joueur_ami = m.moi
					poste_ami = m.poste
					_reunir(m.nom)
		"refus":
			if etat == "appel":
				_echec(_a_mettre_a_jour(int(m.get("v", 0))) + _versions(m) if m.raison == "version" else str(REFUS.get(m.raison, "L'autre joueur ne peut pas vous recevoir.")))
		_:
			if a_deux():
				_message(m)


## Lequel des deux jeux mettre à jour ; `v` : version du réseau de l'autre, 0 s'il est trop ancien pour la dire.
func _a_mettre_a_jour(v: int) -> String:
	if v == 0:
		return REFUS.version
	return "Vous n'avez pas la même version du jeu. %s" % ("Le vôtre est plus ancien : fermez-le, mettez-le à jour, puis réessayez." if v > MessagesReseau.VERSION
		else "Celui de l'autre joueur est plus ancien : il doit le fermer et le mettre à jour, puis rouvrir sa partie.")


## Les deux versions, quand l'autre a dit la sienne.
static func _versions(m: Dictionary) -> String:
	return "\nVotre version : %s. La sienne : %s." % [VersionJeu.texte(), MessagesReseau.version_propre(str(m.jeu)) if m.has("jeu") else "trop ancienne pour le dire"]


## Hôte : quelqu'un se présente. Tant qu'il n'est pas accepté, rien d'autre que « bonjour » n'est écouté.
func _accueillir(qui: int, m: Dictionary) -> void:
	_salle.erase(qui)
	var refus := ""
	if m.get("m", "") != "bonjour":
		transport.renvoyer(qui)
		return
	if m.v != MessagesReseau.VERSION:
		refus = "version"
		if _t >= _version_dite:                # l'hôte aussi doit savoir : c'est peut-être son jeu qui est à mettre à jour
			_version_dite = _t + 30.0
			Interface.notifier("%s n'a pas pu vous rejoindre : %s%s" % [MessagesReseau.nom_propre(str(m.nom)),
				"votre version du jeu est plus ancienne que la sienne. Fermez votre jeu et mettez-le à jour." if int(m.v) > MessagesReseau.VERSION else "sa version du jeu est plus ancienne que la vôtre. C'est à lui de mettre son jeu à jour.", _versions(m)], "attention")
	elif _lien > 0:
		refus = "complet"
	elif _t < _reprise_codes:
		refus = "patience"
	elif code != "" and m.code != code:
		refus = "code"
		_codes_faux += 1
		if _codes_faux >= CODES_FAUX:
			_codes_faux = 0
			_reprise_codes = _t + PAUSE_CODES
	if refus != "":
		transport.envoyer(qui, MessagesReseau.ecrire("refus", {"raison": refus, "jeu": VersionJeu.texte(), "v": MessagesReseau.VERSION}), true)
		transport.renvoyer(qui)
		return
	_lien = qui
	joueur_ami = m.moi
	_codes_faux = 0
	envoyer("bienvenue", {"v": MessagesReseau.VERSION, "nom": prenom, "moi": paies.moi, "poste": Reglages.poste})
	_reunir(m.nom)


# ═══════════ À deux ═══════════

func _reunir(nom_ami: String) -> void:
	ami = MessagesReseau.nom_propre(nom_ami)
	if ami == prenom:
		ami = ami.left(10) + " (2)"
	etat = "a_deux"
	message = ""
	_nouvelles = _t
	_credit = MESSAGES_PAR_S
	_illisibles = 0
	_voiture_dite = []
	_siege_dit = []
	_t_envoi = 0.0
	Partie.a_deux = true
	get_tree().paused = false           # le menu n'arrête plus que nos commandes
	presence = PresenceAmi.new()
	presence.jeu = jeu
	presence.nom_ami = ami
	jeu.add_child(presence)
	atelier = AtelierADeux.new()
	atelier.session = self
	atelier.jeu = jeu
	presence.atelier = atelier
	jeu.add_child(atelier)
	atelier.commencer()
	sommeil.commencer(self)
	associes.commencer(self)
	Interface.notifier(("%s a rejoint votre partie." if _hote else "Vous avez rejoint la partie de %s.") % ami + " %s : lui écrire." % Reglages.nom_clavier("message"), "bien")
	change.emit()


func _separer() -> void:
	if not a_deux():
		return
	if is_instance_valid(atelier):
		atelier.finir()
	atelier = null
	sommeil.finir()
	associes.finir()
	_siege_hote("")
	Partie.a_deux = false
	if is_instance_valid(presence):
		presence.partir()
	presence = null
	ami = ""
	if jeu.is_inside_tree() and Interface.pause_demandee():
		get_tree().paused = true


func _message(m: Dictionary) -> void:
	match m.m:
		"pos":
			presence.suivi.ajouter(m, _t)
		"capacites", "paie", "paie_recue", "geste", "tenir", "lacher", "action", "reponse", "note", "heure", "garage", "suivi", "ordre", "ordres", "voitures", "tuning", "tunings", "tuning_lieux":
			atelier.message(m)
		"offre", "offre_non", "accord", "apport", "apport_fait", "societes", "associe":
			associes.message(m)
		"dodo", "nuit":
			sommeil.message(m)
		"voiture":
			presence.choisir_voiture(m.id, m.couleur, m.tuning)
		"siege":
			_siege_hote(str(m.nom).strip_edges(), str(m.get("lieu", "")), [str(m.get("prevu", "")).strip_edges(), int(m.get("etape", 0))])
		"mot":
			if _t - _mot_recu > REPOS_MOT * 0.5 and str(m.txt).strip_edges() != "":
				_mot_recu = _t
				Interface.notifier("%s : %s" % [ami, m.txt], "bien")


## Invité : marque de l'hôte et usine où elle siège ("" : aucune) ; en rentrant, la nôtre revient.
func _siege_hote(nom: String, lieu := "", prevu := ["", 0]) -> void:
	var car := jeu.get_meta("carriere") as Carriere if jeu.has_meta("carriere") else null
	if car == null:
		return
	car.immo.marque_hote = nom
	car.immo.lieu_hote = lieu
	car.immo.chantier_hote = prevu if prevu[0] != "" else ["", 0]
	if jeu.is_inside_tree():
		car.immo.maj_monde()


## Message court à l'autre joueur (js/56 sendChat) ; faux s'il est vide, trop rapproché ou si l'on joue seul.
func dire(texte: String) -> bool:
	texte = " ".join(texte.split(" ", false)).left(80)
	if not a_deux() or texte == "" or _t - _mot_dit < REPOS_MOT:
		return false
	_mot_dit = _t
	envoyer("mot", {"txt": texte})
	Interface.notifier("Vous : " + texte, "info")
	return true


func _process(_delta: float) -> void:
	var delta := (Time.get_ticks_msec() - _debut) / 1000.0 - _t
	_t += delta
	if delta > LONGUE_IMAGE:
		print("À deux : image de %.1f s chez %s" % [delta, "l'hôte" if _hote else "l'invité"])
	_credit = minf(_credit + MESSAGES_PAR_S * delta, MESSAGES_PAR_S)
	transport.avancer()
	if transport == null:
		return                          # la liaison vient de se fermer
	for qui: int in _salle.keys():
		if _t - float(_salle[qui]) > POLITESSE:
			_salle.erase(qui)
			transport.renvoyer(qui)
	if etat == "appel" and _t > APPEL:
		_echec("Pas de réponse. L'adresse est-elle la bonne, et l'autre joueur a-t-il ouvert sa partie ?")
	elif a_deux():
		if _t - _nouvelles > SILENCE:
			_perdu("Connexion perdue : %s ne répond plus." % ami)
			return
		presence.maintenant = _t
		if Input.is_action_just_pressed("message") and not Interface.bloque_le_jeu():
			PanneauxReseau.ecrire(self)
		_t_envoi -= delta
		if _t_envoi <= 0.0:
			_t_envoi = ENVOI if _t_envoi < -ENVOI else _t_envoi + ENVOI
			_dire_ou_je_suis()
		atelier.avancer(delta)
		sommeil.avancer(delta)
		associes.avancer(delta)


func _dire_ou_je_suis() -> void:
	var vo := jeu.mode == "volant" and jeu.voiture_conduite != null
	var v := jeu.voiture_conduite if vo else jeu.voiture
	var oc := atelier.ordre_conduit() if vo and v != jeu.voiture else ""
	var dite := [jeu.voiture.modele_id, jeu.voiture.couleur.to_html(false), Tuning.de(jeu).cfg()]
	if dite != _voiture_dite:
		_voiture_dite = dite
		envoyer("voiture", {"id": dite[0], "couleur": dite[1], "tuning": dite[2]})
	var car := jeu.get_meta("carriere") as Carriere if jeu.has_meta("carriere") else null
	var siege: Array = car.installee() + TerrainReserve.chantier(car) if car else ["", "", "", 0]
	if _hote and siege != _siege_dit:
		_siege_dit = siege
		envoyer("siege", {"nom": str(siege[0]).left(40), "lieu": siege[1], "prevu": str(siege[2]).left(40), "etape": siege[3]})
	var p := v.physique
	var pos := v.global_position if vo else jeu.pieton.global_position
	envoyer("pos", {"t": int(_t * 1000.0), "vo": vo, "oc": oc,
		"x": snappedf(pos.x, 0.01), "y": snappedf(pos.y, 0.01), "z": snappedf(pos.z, 0.01),
		"c": snappedf(wrapf(jeu.pieton.rotation.y - PI, -PI, PI), 0.01),
		"vx": snappedf(v.global_position.x, 0.01), "vz": snappedf(v.global_position.z, 0.01), "vc": snappedf(wrapf(p.ry, -PI, PI), 0.001),
		"vu": snappedf(p.u, 0.01), "vb": snappedf(clampf(p.steer, -2.0, 2.0), 0.01), "vg": snappedf(clampf(float(v._entree().get("gaz", 0.0)), -1.0, 1.0), 0.01) if vo else 0.0,
		"vr": roundf(clampf(p.gmp.rpm, 0.0, 20000.0)) if vo else 0.0, "vh": -1.0 if is_nan(v.hauteur_imposee) else clampf(v.hauteur_imposee, 0.0, 5.0),
		"kl": vo and v.son.klaxon, "pp": vo and v.pleins_phares}, false)
