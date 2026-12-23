class_name TransportSteam
extends Transport
## Transport par Steam (lot 15) : un salon réservé aux amis, une invitation, et les messages passent par le réseau de Steam. Ni
## adresse, ni code, ni port à ouvrir. Mêmes signaux que TransportENet : la partie à deux ne voit aucune différence.
##
## PAS ENCORE ESSAYÉ AVEC STEAM : il faut un identifiant d'application (STEAM.md). Tout passe par GodotSteam, appelé par son nom
## (`_steam.call`) : sans l'extension, ce fichier se charge et ne fait rien. Les noms ci-dessous ont été comparés au code
## source de GodotSteam (juillet 2025) ; `manques()` les contrôle avant tout usage : si la version choisie diffère, le jeu garde le réseau local.

const PREFIXE := "steam:"           ## adresse d'un salon : « steam:109775240000000000 »
const JOUEURS := 2
const CANAL := 0
const PAR_IMAGE := 100
const TAILLE_MAX := 256 * 1024
const AMIS := 1                     ## Steamworks : k_ELobbyTypeFriendsOnly
const SUR := 8                      ## k_nSteamNetworkingSend_Reliable
const LIBRE := 5                    ## k_nSteamNetworkingSend_UnreliableNoDelay
const REUSSI := 1                   ## k_EResultOK, et k_EChatRoomEnterResponseSuccess
const ENTRE := 1                    ## EChatMemberStateChange : entré
const SORTI := 2                    ## parti de lui-même (4 : coupé, 8 et 16 : exclu)
## Fonction de GodotSteam → nombre d'arguments que l'on donne.
const FONCTIONS := {"createLobby": 2, "joinLobby": 1, "leaveLobby": 1, "getLobbyOwner": 1, "activateGameOverlayInviteDialog": 1,
	"sendMessageToUser": 4, "receiveMessagesOnChannel": 2, "acceptSessionWithUser": 1, "closeSessionWithUser": 1, "run_callbacks": 0}
## Signal → nombre d'arguments reçus.
const SIGNAUX := {"lobby_created": 2, "lobby_joined": 4, "lobby_chat_update": 4, "join_requested": 2,
	"network_messages_session_request": 1, "network_messages_session_failed": 4}

static var impose: Object           ## tests : faux Steam

var _steam: Object
var _salon := 0
var _salon_vise := 0
var _hote := false
var _attend := false                ## salon demandé, réponse pas encore venue
var _pairs := {}                    ## identifiants Steam des joueurs reliés
var _renvoyes := {}                 ## refusés : encore dans le salon, mais plus écoutés


func _init(steam: Object = service()) -> void:
	_steam = steam


## L'objet Steam de GodotSteam, ou null s'il n'est pas là ou pas celui qu'on attend.
static func service() -> Object:
	if impose:
		return impose
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null


static func disponible() -> bool:
	var s := service()
	return s != null and manques(s).is_empty()


## Ce qui manque ou diffère dans cet objet Steam : à lire en premier le jour où l'identifiant existe.
static func manques(s: Object) -> Array[String]:
	var l: Array[String] = []
	for f: String in FONCTIONS:
		if not s.has_method(f):
			l.append("fonction %s absente" % f)
			continue
		var voulus: int = FONCTIONS[f]
		for m: Dictionary in s.get_method_list():
			if m.name == f and (voulus > m.args.size() or voulus < m.args.size() - m.default_args.size()):
				l.append("%s : %d argument(s) attendus, %d donnés" % [f, m.args.size(), voulus])
	for n: String in SIGNAUX:
		if not s.has_signal(n):
			l.append("signal %s absent" % n)
			continue
		for m: Dictionary in s.get_signal_list():
			if m.name == n and m.args.size() != SIGNAUX[n]:
				l.append("signal %s : %d argument(s), %d attendus" % [n, m.args.size(), SIGNAUX[n]])
	return l


func nom() -> String:
	return "steam"


## Steam a vérifié qui est en face, et seul un ami invité peut entrer : pas de code.
func authentifie() -> bool:
	return true


func peut_inviter() -> bool:
	return _hote and _salon != 0


func inviter() -> void:
	if peut_inviter():
		_steam.call("activateGameOverlayInviteDialog", _salon)


func heberger() -> void:
	fermer()
	if _steam == null:
		echec.emit("Steam ne répond pas.")
		return
	_hote = true
	_brancher()
	_attend = true
	_steam.call("createLobby", AMIS, JOUEURS)


func rejoindre(adresse: String) -> void:
	fermer()
	var id := adresse.trim_prefix(PREFIXE)
	if _steam == null or not id.is_valid_int() or int(id) <= 0:
		echec.emit("Invitation illisible.")
		return
	_salon_vise = int(id)
	_brancher()
	_attend = true
	_steam.call("joinLobby", _salon_vise)


func _brancher() -> void:
	for l: Array in _liens():
		_steam.connect(l[0], l[1])


func _liens() -> Array:
	return [["lobby_created", _salon_ouvert], ["lobby_joined", _salon_rejoint], ["lobby_chat_update", _mouvement],
		["network_messages_session_request", _demande], ["network_messages_session_failed", _rompu]]


func _salon_ouvert(resultat: int, salon: int) -> void:
	if not _hote or not _attend:
		return
	_attend = false
	if resultat != REUSSI:
		echec.emit("Steam n'a pas pu ouvrir la partie. Êtes-vous connecté ?")
		return
	_salon = salon
	pret.emit()


func _salon_rejoint(salon: int, _droits: int, _verrouille: bool, reponse: int) -> void:
	if _hote or not _attend or salon != _salon_vise:
		return
	_attend = false
	if reponse != REUSSI:
		echec.emit("Cette partie n'est plus ouverte, ou elle a déjà deux joueurs.")
		return
	_salon = salon
	var hote: int = _steam.call("getLobbyOwner", salon)
	_pairs[hote] = true
	arrive.emit(hote)


## Quelqu'un entre dans le salon ou en sort.
func _mouvement(salon: int, qui: int, _auteur: int, etat: int) -> void:
	if salon != _salon or _salon == 0:
		return
	if etat == ENTRE:
		if _hote and not _pairs.has(qui):
			_renvoyes.erase(qui)
			_pairs[qui] = true
			arrive.emit(qui)
	else:
		_renvoyes.erase(qui)
		if _pairs.erase(qui):
			parti.emit(qui, etat == SORTI)


## Un joueur veut nous écrire : seulement s'il est dans notre salon.
func _demande(qui: int) -> void:
	if _pairs.has(qui):
		_steam.call("acceptSessionWithUser", qui)


func _rompu(_raison: int, qui: int, _etat: int, _texte: String) -> void:
	if _pairs.erase(qui):
		parti.emit(qui, false)


func envoyer(qui: int, octets: PackedByteArray, sur: bool) -> void:
	if _pairs.has(qui) or _renvoyes.has(qui):
		_steam.call("sendMessageToUser", qui, octets, SUR if sur else LIBRE, CANAL)


## Steam ne permet pas de faire sortir quelqu'un du salon : on ne l'écoute plus. Le dernier message (le refus) part quand même :
## la session n'est fermée qu'avec la partie.
func renvoyer(qui: int) -> void:
	if _pairs.erase(qui):
		_renvoyes[qui] = true


func avancer() -> void:
	if _steam == null:
		return
	_steam.call("run_callbacks")
	if _salon == 0:
		return                          # un rappel vient de tout fermer, ou le salon n'est pas encore ouvert
	for m: Variant in _steam.call("receiveMessagesOnChannel", CANAL, PAR_IMAGE):
		if _salon == 0:
			return
		var qui := _expediteur(m)
		if not _pairs.has(qui) or not m.get("payload") is PackedByteArray:
			continue
		if (m.payload as PackedByteArray).size() > TAILLE_MAX:
			_pairs.erase(qui)
			_steam.call("closeSessionWithUser", qui)
			parti.emit(qui, false)
		else:
			recu.emit(qui, m.payload)


## Expéditeur d'un message : « identity » (entier) en juillet 2025, d'autres noms acceptés par prudence.
static func _expediteur(m: Variant) -> int:
	if m is Dictionary:
		for cle: String in ["identity", "remote_steam_id", "identity_steam_id"]:
			var v: Variant = m.get(cle)
			if v is int:
				return v
			if v is String and v.trim_prefix("steamid:").is_valid_int():
				return int(v.trim_prefix("steamid:"))
	return 0


func fermer() -> void:
	if _steam:
		for l: Array in _liens():
			if _steam.is_connected(l[0], l[1]):
				_steam.disconnect(l[0], l[1])
		if _salon != 0:
			_steam.call("leaveLobby", _salon)      # l'autre joueur en est prévenu par Steam : départ voulu
		for qui: int in _pairs.keys() + _renvoyes.keys():
			_steam.call("closeSessionWithUser", qui)
	_pairs.clear()
	_renvoyes.clear()
	_salon = 0
	_salon_vise = 0
	_attend = false
	_hote = false


# ═══════════ Invitations ═══════════

## Salon à rejoindre donné à Steam par « Rejoindre la partie » quand le jeu était fermé : « +connect_lobby <salon> ».
static func invitation_au_lancement(arguments: PackedStringArray) -> String:
	var i := arguments.find("+connect_lobby")
	if i < 0 or i + 1 >= arguments.size() or not arguments[i + 1].is_valid_int():
		return ""
	return PREFIXE + arguments[i + 1]
