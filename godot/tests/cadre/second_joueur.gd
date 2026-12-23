extends Node
## Deuxième joueur des tests à deux : un vrai jeu dans un moteur à part (scène second_joueur.tscn), piloté ligne par ligne par
## la suite de tests (voir Partenaire) : chaque ordre est une liste JSON [méthode, arguments…], chaque réponse une ligne JSON.
##   godot … res://tests/cadre/second_joueur.tscn -- --pilote=<port>

var jeu: Jeu
var fil := StreamPeerTCP.new()
var _recu := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Partie.temps_fige = true
	Sauvegarde.fichier = "user://tests_second_joueur.json"
	Partie.depuis_dictionnaire({"argent": 777.0, "jour": 1, "minute": 600.0})
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	jeu.atelier.prochain_client = INF
	var circ := jeu.get_node("Circulation") as Circulation
	circ.imposer_densite(0, 0)
	circ.vider()
	(jeu.get_node("Police") as Police).active = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pilote="):
			fil.connect_to_host("127.0.0.1", int(a.get_slice("=", 1)))


func _process(_delta: float) -> void:
	fil.poll()
	if fil.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		return
	if fil.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		Fermeture.quitter(get_tree())        # la suite de tests a disparu : on ne reste pas seul
		return
	var n := fil.get_available_bytes()
	if n > 0:
		_recu += fil.get_utf8_string(n)
	while _recu.contains("\n"):
		var ligne := _recu.get_slice("\n", 0)
		_recu = _recu.substr(ligne.length() + 1)
		var o: Array = JSON.parse_string(ligne)
		var r: Variant = callv(o[0], o.slice(1))
		fil.put_data((JSON.stringify(r) + "\n").to_utf8_buffer())


func _s() -> PartieADeux:
	return jeu.get_node("PartieADeux") as PartieADeux


# ═══════════ Ordres ═══════════

func rejoindre(adresse: String, code: String, prenom: String) -> bool:
	_s().rejoindre(adresse, code, prenom)
	return true


func heberger(prenom: String) -> Dictionary:
	_s().heberger(prenom)
	return {"code": _s().code, "port": (_s().transport as TransportENet).port}


func quitter_a_deux() -> bool:
	_s().quitter()
	return true


## Tout ce que la suite veut savoir, d'un coup.
func lire() -> Dictionary:
	var s := _s()
	var d := {"etat": s.etat, "ami": s.ami, "hote": s.hote(), "message": s.message, "argent": Partie.argent, "jour": Partie.jour,
		"minute": Partie.minute, "a_deux": Partie.a_deux, "pause": get_tree().paused, "mode": jeu.mode, "voitures": jeu.voitures.size(), "notes": Interface.notifications_visibles(),
		"x": jeu.pieton.position.x, "z": jeu.pieton.position.z, "vx": jeu.voiture.position.x, "vz": jeu.voiture.position.z}
	if s.presence and not s.presence.etat.is_empty():
		var p := s.presence
		d.vu = {"vo": p.etat.vo, "x": p.position_ami().x, "z": p.position_ami().y, "silhouette": p.silhouette.visible, "allure": p.silhouette.allure,
			"texte": jeu.hud.lbl_ami.text if jeu.hud.lbl_ami else "", "modele": p.voiture.modele_id if p.voiture else "",
			"couleur": p.voiture.couleur.to_html(false) if p.voiture else ""}
	return d


func a_pied(x: float, z: float, cap: float) -> bool:
	if jeu.mode == "volant":
		jeu.voiture.placer(jeu.voiture.position, jeu.voiture.physique.ry)
		jeu.descendre()
	jeu.pieton.placer(Vector3(x, jeu.ville.hauteur_sol(x, z), z), cap)
	return true


func marcher(avant: float) -> bool:
	jeu.pieton.commande_externe = {"avant": avant} if avant != 0.0 else {}
	return true


func conduire(gaz: float) -> bool:
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.voiture.commande_externe = {"gaz": gaz, "volant": 0.0, "frein": false} if gaz != 0.0 else {}
	return true


func ecrire_mot(texte: String) -> bool:
	return _s().dire(texte)


func menu(ouvrir: bool) -> bool:
	if ouvrir:
		jeu.menu.ouvrir()
	else:
		jeu.menu.fermer()
	return true


## Envoie n'importe quoi au jeu d'en face (invité modifié).
func brut(texte: String, fois: int) -> bool:
	var s := _s()
	for i in fois:
		if s.transport:
			s.transport.envoyer(s._lien, texte.to_utf8_buffer(), true)
	return true


## Vraie fermeture du jeu, comme « Quitter » ou la croix de la fenêtre.
func quitter_jeu() -> bool:
	Fermeture.quitter.call_deferred(get_tree())
	return true
