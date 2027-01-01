extends PlansCaptures
## Vues du lot 15 : fenêtre « Jouer à deux », l'autre joueur à pied et au volant, sur la carte. L'autre joueur est imité ici :
## on donne à PresenceAmi les positions que le réseau apporterait.


func plans() -> Dictionary:
	return {"deux_menu": [15.0 * 60, _plan_menu], "deux_code": [15.0 * 60, _plan_code], "deux_ami": [15.0 * 60, _plan_ami],
		"invite_garage": [15.0 * 60, _plan_invite], "invite_comptoir": [15.0 * 60, _plan_invite_comptoir], "invite_etagere": [15.0 * 60, _plan_invite_etagere],
		"invite_voiture": [15.0 * 60, _plan_invite_voiture], "invite_uni": [15.0 * 60, _plan_invite_uni], "invite_perdu": [15.0 * 60, _plan_invite_perdu],
		"deux_achat": [15.0 * 60, _plan_achat], "deux_compte": [15.0 * 60, _plan_compte],
		"deux_message": [15.0 * 60, _plan_message], "deux_voiture": [15.0 * 60, _plan_voiture]}


func _s() -> PartieADeux:
	return jeu.get_node("PartieADeux") as PartieADeux


func _plan_menu() -> void:
	PanneauxReseau.ouvrir(_s())
	await _attendre(8)


func _plan_code() -> void:
	_s().heberger("Léa")
	_s().code = "TKBR"
	PanneauxReseau.ouvrir(_s())
	await _attendre(8)


func _ami(champs: Dictionary) -> void:
	jeu.voiture.placer(Vector3(-52, 0, 1.9), PI * 0.5)
	jeu.descendre()
	jeu.pieton.placer(Vector3(-60, 0.12, 8.6), PI * 0.62)
	var p := PresenceAmi.new()
	p.jeu = jeu
	p.nom_ami = "Tom"
	jeu.add_child(p)
	p.choisir_voiture("clio4", "b02020")
	var e := {"vo": false, "oc": "", "x": -55.0, "y": 0.12, "z": 8.2, "c": -1.2, "vx": -46.0, "vz": 1.9, "vc": PI * 0.5, "vu": 0.0, "vb": 0.0, "vg": 0.0, "vr": 0.0, "vh": -1.0, "kl": false, "pp": false}
	e.merge(champs, true)
	for i in 24:
		e.t = i * 50
		if champs.is_empty():
			e.x = -54.0 - i * 0.05
		p.suivi.ajouter(e, i * 0.05)
		p.maintenant = i * 0.05
		await _attendre(1)


func _plan_ami() -> void:
	await _ami({})


func _plan_voiture() -> void:
	await _ami({"vo": true, "vx": -44.0, "vb": 0.4, "vr": 900.0})


func _plan_message() -> void:
	_s().ami = "Tom"
	PanneauxReseau.ecrire(_s())
	Interface.notifier("Tom : J'arrive !", "bien")
	await _attendre(8)


# ═══════════ Vraie partie à deux : un deuxième moteur héberge, nous sommes l'invité ═══════════

var _hote: Partenaire
var _ordre := ""


func _rejoindre() -> void:
	Interface.fermer_tout()
	if _s().a_deux():
		return                          # plusieurs vues à la suite : on y est déjà
	RenderingServer.render_loop_enabled = false      # rien à dessiner pendant la mise en place (rendu logiciel : 1 s par image)
	_hote = Partenaire.new()
	add_child(_hote)
	await _hote.lancer()
	await _hote.dire("a_pied", [-66.0, 9.0, -PI * 0.5])
	await _hote.dire("client", ["plaq_av", false])
	_ordre = await _hote.dire("client", ["vidange", true])
	var h: Dictionary = await _hote.dire("heberger", ["Léa"])
	_s().rejoindre("127.0.0.1:%d" % h.port, h.code, "Tom")
	var fin := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < fin and jeu.atelier.ordres.size() < 2:
		await _attendre(1)
	await _attendre(120)
	_s().set_process(false)         # figé : une image logicielle peut durer plus que le délai de coupure
	RenderingServer.render_loop_enabled = true
	await _attendre(2)


func _plan_invite() -> void:
	await _rejoindre()


func _plan_invite_comptoir() -> void:
	await _rejoindre()
	PanneauxAtelier.comptoir(jeu.atelier, "garage1")
	await _attendre(5)


func _plan_invite_etagere() -> void:
	await _rejoindre()
	PanneauxAtelier.etagere(jeu.atelier, "garage1")
	await _attendre(5)


func _plan_invite_voiture() -> void:
	await _rejoindre()
	PanneauxAtelier.point(jeu.atelier, jeu.atelier.ordre_par_id(_ordre), "cabine")
	await _attendre(5)


func _plan_invite_uni() -> void:
	await _rejoindre()
	PanneauxReseau.ouvrir(_s())
	await _attendre(5)


func _plan_invite_perdu() -> void:
	await _rejoindre()
	RenderingServer.render_loop_enabled = false
	_s().set_process(true)
	await _hote.dire("quitter_a_deux")
	await _attendre(60)
	RenderingServer.render_loop_enabled = true
	PanneauxReseau.ouvrir(_s())
	await _attendre(5)


func _plan_achat() -> void:
	Partie.argent = 24000.0
	_s().ami = "Léa"
	PanneauxReseau.repondre_achat(_s(), "garage5", 12000.0)
	await _attendre(8)


func _plan_compte() -> void:
	Partie.argent = 24000.0
	_s().prenom = "Léa"
	var s := Societe.creer("garage5", "Atelier de la Rue Basse", 1, {"x": 18000.0, "n": 240})
	Associes.fonder(s, "tom", "Tom", 12000.0, 8000.0)
	Societe.op(s, 9400.0, "Voiture rendue : Montbel 38 II", "ca")
	Societe.op(s, -640.0, "Pièces : plaquettes, filtres", "ch")
	Societe.fixer_salaire(s, 1000.0)
	Associes.demander(s, {"k": "div", "x": 2000.0}, "g", "Léa")
	(jeu.get_meta("carriere") as Carriere).c.soc["garage5"] = s
	PanneauxCarriere.compte_garage(jeu.get_meta("carriere"), "garage5")
	await _attendre(8)
