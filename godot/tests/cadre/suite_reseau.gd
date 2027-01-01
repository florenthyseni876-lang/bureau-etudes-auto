class_name SuiteReseau
extends SuiteTests
## Outils communs aux tests à deux. Le jeu testé est l'hôte ; l'invité est un vrai deuxième jeu, dans un moteur à part
## (Partenaire), ou un faux client sans jeu (Client).


## Attentes restées sans réponse pendant l'essai en cours : elles le font échouer, au lieu de laisser la suite mesurer autre chose.
var _expirees: Array[String] = []


func _bilan(r: Dictionary) -> Array:
	for x in _expirees:
		r[x] = false
	_expirees.clear()
	return [r.values().all(func(b: Variant) -> bool: return b == true), str(r)]


func _s() -> PartieADeux:
	return jeu.get_node("PartieADeux") as PartieADeux


## Attend en temps réel (le réseau ne suit pas les images accélérées des tests).
func _jusqua(condition: Callable, secondes := 20.0) -> bool:
	var patience := Partenaire.patience(secondes)
	while patience.call():
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


func _pos(champs: Dictionary = {}) -> Dictionary:
	var p := {"t": 1000, "vo": false, "oc": "", "x": 1.0, "y": 0.0, "z": 2.0, "c": 0.0, "vx": 5.0, "vz": 5.0, "vc": 0.0, "vu": 0.0, "vb": 0.0, "vg": 0.0, "vr": 0.0, "vh": -1.0, "kl": false, "pp": false}
	p.merge(champs, true)
	return p


## Le jeu testé ouvre sa partie, un deuxième moteur la rejoint.
func _a_deux(b: Partenaire) -> bool:
	_s().heberger("Léa")
	await b.dire("rejoindre", [_adresse(), _s().code, "Tom"])
	return await _jusqua(func() -> bool: return _s().a_deux()) and not (await b.attendre(func(d: Dictionary) -> bool: return d.etat == "a_deux")).is_empty()


func _adresse() -> String:
	return "127.0.0.1:%d" % (_s().transport as TransportENet).port


## Faux client, sans jeu : seulement un transport.
class Client extends RefCounted:
	var t := TransportENet.new()
	var recus: Array[Dictionary] = []
	var parti := false
	var bonjour := {}

	func _init(port: int, p_bonjour: Dictionary) -> void:
		bonjour = p_bonjour
		t.arrive.connect(func(qui: int) -> void:
			if not bonjour.is_empty():
				t.envoyer(qui, MessagesReseau.ecrire("bonjour", bonjour), true))
		t.recu.connect(func(_qui: int, o: PackedByteArray) -> void: recus.append(MessagesReseau.lire(o, "hote")))
		t.parti.connect(func(_qui: int, _voulu: bool) -> void: parti = true)
		t.rejoindre("127.0.0.1:%d" % port)

	func fini() -> bool:
		t.avancer()
		return parti

	func fermer() -> void:
		t.fermer()
		for s: Signal in [t.arrive, t.recu, t.parti]:
			for c in s.get_connections():
				s.disconnect(c.callable)


func _debut(b: Partenaire) -> bool:
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")
	add_child(b)
	if not await b.lancer():
		return false
	for k: String in ReglesAtelier.competences():
		jeu.atelier.xp[k] = 900.0
		await b.dire("agir", ["xp", "", k])
	for k: String in ReglesAtelier.outils_catalogue():
		jeu.atelier.inventaire.outils[k] = 1
		await b.dire("agir", ["outil", "", k])
	return await _a_deux(b)


func _pied(b: Partenaire, p: Vector3) -> void:
	# en rejoignant, l'invité est placé devant le garage : si cela arrive après notre demande, on la refait
	for essai in 4:
		await b.dire("a_pied", [p.x, p.z, 0.0])
		if await _jusqua(func() -> bool:
			var e: Dictionary = _s().presence.etat
			return not e.is_empty() and not e.vo and Vector2(e.x - p.x, e.z - p.z).length() < 0.3, 2.0):
			return


func _vu(b: Partenaire, condition: Callable, secondes := 12.0) -> Dictionary:
	var patience := Partenaire.patience(secondes)
	while patience.call():
		var d: Variant = await b.dire("atelier")
		if d is Dictionary and condition.call(d):
			return d
	await _expire(b)
	return {}


## Une attente a expiré : où, et ce que chacun croit de la liaison.
func _expire(b: Partenaire) -> void:
	var d: Variant = await b.dire("lire")
	var ou: Array = get_stack().filter(func(x: Dictionary) -> bool: return not str(x.source).ends_with("suite_reseau.gd"))
	_expirees.append("attente expirée%s (hôte « %s », invité « %s »)" % [" ligne %d" % ou[0].line if not ou.is_empty() else "", _s().etat, "%s %s" % [d.etat, d.message] if d is Dictionary else "muet"])


## Si une étape a échoué : ce que le jeu a répondu à l'invité, pour le bilan.
func _refus(b: Partenaire, r: Dictionary) -> String:
	if not r.values().has(false):
		return ""
	var d: Variant = await b.dire("atelier")
	return " · dit à l'invité : %s" % [d.dits] if d is Dictionary else " · l'invité ne répond plus"


func _a_cote(o: Dictionary) -> Vector3:
	return jeu.atelier.voiture_de(o).global_position + Vector3(2.0, 0, 0)


## Attend que ce modèle soit calculé, comme le jeu avant chaque arrivée : le calculer sur place fige l'hôte (plus de 20 s sur une
## machine très chargée) et l'invité, sans nouvelles pendant 12 s, s'en va.
func _modele_pret(mdl: String) -> void:
	if not FabriqueVoitures.est_en_cache(mdl):
		(jeu.get_node("ModuleVoitures/Prechauffage") as PrechauffageVoitures).prioriser(mdl)
	while not FabriqueVoitures.est_en_cache(mdl):
		await get_tree().process_frame


## Fait venir un client ; sans modèle demandé, une citadine.
func _client(options: Dictionary) -> Dictionary:
	options.merge({"mdl": "p208"})
	await _modele_pret(options.mdl)
	return jeu.atelier.faire_venir_client(true, options)


## Voiture d'un client, prise en charge, posée sur le premier pont.
func _voiture_sur_pont(options: Dictionary) -> Dictionary:
	var a := jeu.atelier
	var o := await _client(options)
	a.accepter(o)
	var p: PontElevateur = a.garage_de(o).ponts[0]
	a.voiture_de(o).placer(p.global_position, p.global_rotation.y)
	return o


## Voiture prête à rendre, pour l'invité qui est au comptoir.
func _prete(b: Partenaire) -> Dictionary:
	var a := jeu.atelier
	var o := await _client({"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	a.accepter(o)
	for id: String in o.ordre:
		o.done[id] = 1
		o.parts[id].u = 0
	await _vu(b, func(x: Dictionary) -> bool: return x.ordres.has(o.id) and x.ordres[o.id].etat == "travail" and x.ordres[o.id].done == ["batterie"])
	return o
