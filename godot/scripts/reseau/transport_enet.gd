class_name TransportENet
extends Transport
## Transport par ENet (UDP) : même réseau local, ou adresse directe si l'hôte a ouvert son port. On se sert d'ENetConnection
## seul, sans l'API multijoueur de Godot : aucun appel de fonction ni objet ne peut arriver du réseau, seulement des octets.

const PORT := 24870
const PORTS_ESSAYES := 5            ## si le port est déjà pris (deux jeux sur le même ordinateur)
const LIAISONS_MAX := 4             ## l'ami, et de quoi répondre « complet » à un troisième
const TAILLE_MAX := 256 * 1024      ## au-delà, la liaison est coupée
const EVENEMENTS_PAR_IMAGE := 200
const DEPART := 1                   ## joint à une déconnexion voulue (une coupure donne 0)
const COUPURE_MS := 12000           ## js/56 : TIMEOUT

var port := 0
var _hote: ENetConnection
var _pairs := {}                    ## numéro → ENetPacketPeer
var _suivant := 1
var _resolution := -1               ## recherche d'un nom de machine en cours
var _port_vise := 0


func nom() -> String:
	return "direct"


func heberger() -> void:
	fermer()
	for i in PORTS_ESSAYES:
		var h := ENetConnection.new()
		if h.create_host_bound("*", PORT + i, LIAISONS_MAX, 2) == OK:
			_hote = h
			port = PORT + i
			pret.emit()
			return
	echec.emit("Impossible d'ouvrir la partie : le port %d est déjà pris ou bloqué par le pare-feu." % PORT)


func rejoindre(adresse: String) -> void:
	fermer()
	var a := decouper(adresse)
	if a.is_empty():
		echec.emit("Adresse incomplète. Exemple : 192.168.1.20")
		return
	_port_vise = a.port
	if str(a.ip).is_valid_ip_address():
		_appeler(a.ip)
	else:
		_resolution = IP.resolve_hostname_queue_item(a.ip)      # sans bloquer le jeu
		if _resolution == IP.RESOLVER_INVALID_ID:
			echec.emit("Adresse introuvable.")


## « 192.168.1.20 », « 192.168.1.20:24871 », « [::1]:24870 », « maison.exemple.fr » → {ip, port}, ou {} si c'est illisible.
static func decouper(adresse: String) -> Dictionary:
	var a := adresse.strip_edges()
	var p := PORT
	if a.begins_with("["):
		var fin := a.find("]")
		if fin < 0:
			return {}
		var reste := a.substr(fin + 1)
		a = a.substr(1, fin - 1)
		if reste != "":
			if not reste.begins_with(":") or not reste.substr(1).is_valid_int():
				return {}
			p = int(reste.substr(1))
	elif a.count(":") == 1:
		if not a.get_slice(":", 1).is_valid_int():
			return {}
		p = int(a.get_slice(":", 1))
		a = a.get_slice(":", 0)
	if a == "" or a.length() > 253 or a.contains(" ") or p < 1 or p > 65535:
		return {}
	return {"ip": a, "port": p}


func _appeler(ip: String) -> void:
	var h := ENetConnection.new()
	if h.create_host(1, 2) != OK:
		echec.emit("Connexion impossible : le réseau de cet ordinateur ne répond pas.")
		return
	_hote = h
	if h.connect_to_host(ip, _port_vise, 2) == null:
		fermer()
		echec.emit("Connexion impossible à cette adresse.")


## Adresses de cet ordinateur sur le réseau local (IPv4 privées), avec le port s'il n'est pas celui d'habitude.
func adresses() -> Array[String]:
	var l: Array[String] = []
	for a: String in IP.get_local_addresses():
		var o := a.split(".")
		if o.size() == 4 and (a.begins_with("192.168.") or a.begins_with("10.") or (o[0] == "172" and int(o[1]) in range(16, 32))):
			l.append(a if port == PORT else "%s:%d" % [a, port])
	# la plus probable d'abord : celle de la box, puis les réseaux d'entreprise et les cartes virtuelles (WSL, VirtualBox…)
	var rang := func(a: String) -> int: return 2 if a.begins_with("172.") or a.begins_with("192.168.56.") else (0 if a.begins_with("192.168.") else 1)
	l.sort_custom(func(a: String, b: String) -> bool: return rang.call(a) < rang.call(b) if rang.call(a) != rang.call(b) else a < b)
	return l


func envoyer(qui: int, octets: PackedByteArray, sur: bool) -> void:
	var p := _pairs.get(qui) as ENetPacketPeer
	if p and p.get_state() == ENetPacketPeer.STATE_CONNECTED:
		p.send(0 if sur else 1, octets, ENetPacketPeer.FLAG_RELIABLE if sur else 0)


## Coupe une liaison ; ce qui lui a été envoyé juste avant arrive d'abord.
func renvoyer(qui: int) -> void:
	var p := _pairs.get(qui) as ENetPacketPeer
	if p:
		_pairs.erase(qui)
		p.peer_disconnect_later(DEPART)


func avancer() -> void:
	if _resolution >= 0:
		_suivre_resolution()
	for i in EVENEMENTS_PAR_IMAGE:
		if _hote == null:
			return                      # une réponse à l'événement précédent a fermé le transport
		var e := _hote.service()
		match int(e[0]):
			ENetConnection.EVENT_CONNECT:
				var p := e[1] as ENetPacketPeer
				# même patience au plus court et au plus long : avec 5 s au plus court, un ordinateur lent figé 6 s perdait la partie
				p.set_timeout(32, COUPURE_MS, COUPURE_MS)
				var n := _suivant
				_suivant += 1
				_pairs[n] = p
				arrive.emit(n)
			ENetConnection.EVENT_RECEIVE:
				var p := e[1] as ENetPacketPeer
				var n: Variant = _pairs.find_key(p)
				var octets := p.get_packet()
				if n != null:
					if octets.size() > TAILLE_MAX:
						_pairs.erase(n)
						p.reset()
						parti.emit(n, false)
					else:
						recu.emit(n, octets)
			ENetConnection.EVENT_DISCONNECT:
				var n: Variant = _pairs.find_key(e[1])
				if n != null:
					_pairs.erase(n)
					parti.emit(n, int(e[2]) == DEPART)
				elif _port_vise > 0 and _pairs.is_empty() and _suivant == 1:
					fermer()
					echec.emit("Pas de réponse à cette adresse. L'autre joueur a-t-il ouvert sa partie ?")
			_:
				return


func _suivre_resolution() -> void:
	match IP.get_resolve_item_status(_resolution):
		IP.RESOLVER_STATUS_WAITING:
			return
		IP.RESOLVER_STATUS_DONE:
			var ip := IP.get_resolve_item_address(_resolution)
			_oublier_resolution()
			if ip != "":
				_appeler(ip)
				return
		_:
			_oublier_resolution()
	echec.emit("Adresse introuvable.")


func _oublier_resolution() -> void:
	if _resolution >= 0:
		IP.erase_resolve_item(_resolution)
		_resolution = -1


func fermer() -> void:
	_oublier_resolution()
	if _hote:
		for p: ENetPacketPeer in _pairs.values():
			if p.is_active():
				p.peer_disconnect_now(DEPART)
		_hote.flush()
		_hote.destroy()
	_hote = null
	_pairs.clear()
	_suivant = 1
	_port_vise = 0
	port = 0
