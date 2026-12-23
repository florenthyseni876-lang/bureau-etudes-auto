class_name Outillage
extends Node3D
## Les outils de l'atelier (js/41 servante, js/46 TOOLS et checkAct, js/47 mains) : ils ne sont pas dans les poches du joueur, on les prend
## à la servante, le chariot rouge posé à côté de la voiture en cours. Le geste prend ensuite tout seul le bon outil et la bonne
## douille parmi ceux qu'on a sur soi, et on le voit dans ses mains.
## Jamais bloquant : le geste nomme l'outil qui manque, la servante est signalée, et une seule pression y prend tout ce qu'il faut
## pour le travail. Hors d'un garage (sa voiture sur chandelles, dans la rue), pas de servante : les outils sont dans la voiture. Réglages (guide du mécanicien, onglet « Réglages ») : `a_la_servante`, `Atelier.gestes_detailles`.

const NOMS := {"cliquet": "Cliquet et douilles", "cle_filtre": "Clé à filtre", "tournevis": "Tournevis", "boulonneuse": "Boulonneuse", "cle_dyn": "Clé dynamométrique",
	"bidon": "Bidon d'atelier", "entonnoir": "Entonnoir", "pinces": "Pinces", "presse": "Repousse-piston", "seringue": "Seringue d'aspiration"}
const PRES := 9.0                  ## m : au-delà, ni mains ni servante
## Places essayées pour la servante, dans le repère de la voiture (x à gauche, z vers l'avant).
const PLACES := [Vector2(2.75, -1.0), Vector2(-2.75, -1.0), Vector2(2.75, 1.4), Vector2(-2.75, 1.4), Vector2(2.3, -2.9), Vector2(-2.3, -2.9), Vector2(1.9, 3.2), Vector2(-1.9, 3.2)]

var jeu: Jeu
var a_la_servante := true
var pris: Array[String] = []        ## outils sur soi
var mains: MainsOutil
var chariot: Node3D
var voiture: Voiture                ## voiture en cours de travail la plus proche
var _travail := {}                  ## {ordre} ou {commande} de cette voiture
var _signal: Label3D
var _t := 0.0


static func de(p_jeu: Jeu) -> Outillage:
	return p_jeu.get_node_or_null("Outillage") as Outillage


## Branche un geste : il refuse, en le nommant, tant que l'outil n'est pas sur soi.
static func garder(p_jeu: Jeu, it: Interactif, mdl: String) -> void:
	var avant := it.raison
	var faible: WeakRef = weakref(it)        # le point ne se retient pas lui-même
	it.raison = func() -> String:
		var r := str(avant.call()) if avant.is_valid() else ""
		if r != "":
			return r
		var o := de(p_jeu)
		var i: Interactif = faible.get_ref()
		return o.manque(OutilsGeste.demande(i, mdl)) if o and i else ""


## Pourquoi on ne peut pas faire un geste qui demande [outil, douille…] ("" si on a ce qu'il faut). À deux, l'invité a toujours ses outils :
## ses gestes, joués ici à sa place (`qui` = « g »), ne dépendent pas de ce que l'hôte a sur lui.
## Sans servante à portée, rien ne bloque.
func manque(demande: Array) -> String:
	if not a_la_servante or not _servante_ici() or Partie.invite or jeu.atelier.qui == "g" or demande.is_empty() or not NOMS.has(demande[0]) or pris.has(demande[0]):
		return ""
	return "Il vous faut : %s. À prendre à la servante, le chariot rouge près de la voiture." % OutilsGeste.dire(demande)


## La voiture en cours est-elle dans un garage, où une servante l'attend ?
func _servante_ici() -> bool:
	if not is_instance_valid(voiture):
		return false
	return _travail.has("commande") or jeu.atelier.garages.keys().any(func(z: String) -> bool:
		var g := Garage.de_zone(z)
		return g != null and g.contient(voiture.global_position))


func _ready() -> void:
	name = "Outillage"
	chariot = _batir()
	chariot.visible = false
	_signal = Label3D.new()
	_signal.text = "▼ Outils"
	_signal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_signal.no_depth_test = true
	_signal.pixel_size = 0.0035
	_signal.font_size = 64
	_signal.outline_size = 16
	_signal.modulate = Color("fbb83f")
	_signal.position = Vector3(0, 1.35, 0)
	chariot.add_child(_signal)
	mains = MainsOutil.new()
	jeu.camera.add_child(mains)
	var i := Interactif.creer("outils:servante", chariot, func() -> String:
		var l := manquants()
		return "Prendre les outils de ce travail : %s" % _liste(l) if not l.is_empty() else "Servante à outils : prendre ou ranger", func() -> void:
			if manquants().is_empty():
				ouvrir()
			else:
				prendre_tout())
	i.decalage = Vector3(0, 0.85, 0)
	i.rayon = 0.35
	i.portee = 3.0
	i.visible = func() -> bool: return chariot.visible
	jeu.interactions.ajouter(i)
	jeu.interactions.action_faite.connect(func(it: Interactif) -> void:
		if it.nom.get_slice(":", 0) in ["freins", "pieces", "vidange", "prepa"]:
			mains.coup())


static func _liste(l: Array) -> String:
	return ", ".join(l.map(func(id: String) -> String: return str(NOMS[id]).to_lower()))


# ═══════════ Quels outils ═══════════

## Outils du travail en cours qu'on n'a pas encore sur soi.
func manquants() -> Array[String]:
	var l: Array[String] = []
	if a_la_servante and _servante_ici():
		for id in necessaires():
			if not pris.has(id):
				l.append(id)
	return l


func necessaires() -> Array[String]:
	var l: Array[String] = []
	var ajouter := func(ids: Array) -> void:
		for id: String in ids:
			if NOMS.has(id) and not l.has(id):
				l.append(id)
	if _travail.has("ordre"):
		var o: Dictionary = _travail.ordre
		var gestes := jeu.atelier.pieces_par_gestes(o)
		for id: String in Diagnostic.a_remplacer(o):       # demandées, ou en cause dans la panne trouvée
			if gestes.has(id) and not o.done.has(id):
				ajouter.call(OutilsGeste.pour_piece(id))
	elif _travail.has("commande"):
		var o: Dictionary = _travail.commande
		for i in range(int(o.step), (o.steps as Array).size()):
			ajouter.call(OutilsGeste.TUNING[GestesTuning.famille(o, o.steps[i])])
	# et ce que demandent les gestes proposés maintenant (remonter une roue quand tout est fait)
	if voiture:
		for it in jeu.interactions.liste:
			if it.nom.get_slice(":", 0) in ["freins", "pieces", "vidange", "prepa"] and it.est_visible() and it.position().distance_to(voiture.global_position) < 5.0:
				var d := OutilsGeste.demande(it, voiture.carrosserie.modele_id)
				if not d.is_empty():
					ajouter.call([d[0]])
	return l


func prendre_tout() -> void:
	var l := manquants()
	pris.append_array(l)
	if not l.is_empty():
		Interface.notifier("Outils pris : %s." % _liste(l), "bien")


func ranger_tout() -> void:
	pris.clear()
	mains.prendre("main")


## La servante : tous les outils, à prendre ou à ranger.
func ouvrir() -> Panneau:
	var p := Panneau.creer("Servante à outils", "%d outil%s sur vous" % [pris.size(), "s" if pris.size() > 1 else ""], 760.0)
	var z := p.corps()
	p.texte(z, "Prenez les outils du travail en cours : le bon outil et la bonne douille viennent ensuite tout seuls dans vos mains.")
	for id: String in NOMS:
		var a_moi := pris.has(id)
		p.carte(z, NOMS[id], "Sur vous" if a_moi else "", [], [["Ranger" if a_moi else "Prendre", func() -> void:
			if pris.has(id):
				pris.erase(id)
			else:
				pris.append(id)
			p.fermer()
			ouvrir()]], Color("4aa86a") if a_moi else Color(0, 0, 0, 0))
	if not manquants().is_empty():
		p.bouton_pied("Prendre les outils de ce travail", func() -> void:
			prendre_tout()
			p.fermer(), true)
	if not pris.is_empty():
		p.bouton_pied("Tout ranger", func() -> void:
			ranger_tout()
			p.fermer())
	p.bouton_pied("Fermer", p.fermer)
	Interface.ouvrir(p)
	return p


func texte_fiche() -> String:
	var l := manquants() if chariot.visible else ([] as Array[String])
	return "" if l.is_empty() else "[color=#fbb83f]▶ Prendre les outils à la servante[/color] (%d, chariot rouge près de la voiture)" % l.size()


# ═══════════ Suivre le travail ═══════════

func _process(delta: float) -> void:
	if jeu.atelier == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		_chercher()
	var a_pied: bool = jeu.mode == "pieton" and voiture != null and not get_tree().paused and not Interface.bloque_le_jeu()
	mains.montrer(a_pied)
	if a_pied:
		var it := jeu.interactions.cible
		var d := OutilsGeste.demande(it, voiture.carrosserie.modele_id) if it else []
		if not d.is_empty() and (not NOMS.has(d[0]) or not a_la_servante or pris.has(d[0])):
			mains.prendre(d[0])
		mains.travail = it != null and (jeu.interactions._maintenu > 0.0 or jeu.interactions._en_continu)
	if chariot.visible:
		var l := manquants() if _t == 0.4 or _signal.visible else ([] as Array[String])
		_signal.visible = not l.is_empty()
		if _signal.visible:
			_signal.position.y = 1.35 + 0.06 * sin(Time.get_ticks_msec() / 260.0)


## Voiture en cours de travail la plus proche du joueur, et servante à côté d'elle.
func _chercher() -> void:
	var a := jeu.atelier
	var ici := jeu.pieton.global_position
	var meilleure: Voiture = null
	var travail := {}
	var d := PRES
	if jeu.mode == "pieton" and a.gestes_detailles and not Partie.invite:
		for o: Dictionary in a.ordres:
			var v := a.voiture_de(o)
			if v and o.get("etat", "") == "travail" and not a.familles_de(o).is_empty() and v.global_position.distance_to(ici) < d and (a.pont_de(v) != null or v.global_position.distance_to(ici) < 3.0):
				d = v.global_position.distance_to(ici)
				meilleure = v
				travail = {"ordre": o}
		var gt := GestesTuning.de(jeu)
		if gt:
			for w: Dictionary in gt.travaux.values():
				var v: Voiture = w.voiture
				if is_instance_valid(v) and v.global_position.distance_to(ici) < d:
					d = v.global_position.distance_to(ici)
					meilleure = v
					travail = {"commande": w.o}
	var bouge := meilleure != voiture or (meilleure != null and chariot.visible and (chariot.get_meta("voiture_en", Vector3.INF) as Vector3).distance_to(meilleure.global_position * Vector3(1, 0, 1)) > 0.3)
	voiture = meilleure
	_travail = travail
	if not a_la_servante or not _servante_ici():
		chariot.visible = false
	elif bouge or not chariot.visible:
		_placer(meilleure)


func _placer(v: Voiture) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.0, 1.2, 0.7)
	q.shape = b
	q.collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
	var rep := Transform3D(Basis(Vector3.UP, v.global_rotation.y), v.global_position * Vector3(1, 0, 1))
	var sol := func(p: Vector3) -> float: return float(jeu.ville.hauteur_sol(p.x, p.z))
	var garage := Garage.de_zone(str((_travail.get("ordre", _travail.get("commande", {})) as Dictionary).get("zone", "")))
	var choix := Vector3.INF
	for c: Vector2 in PLACES:
		var p := rep * Vector3(c.x, 0, c.y)
		p.y = sol.call(p)
		if not choix.is_finite():
			choix = p
		if garage and garage.contient(v.global_position) and not garage.contient(p):
			continue
		q.transform = Transform3D(rep.basis, p + Vector3(0, 0.8, 0))
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			choix = p
			break
	chariot.global_transform = Transform3D(rep.basis * Basis(Vector3.UP, PI * 0.5), choix)
	chariot.set_meta("voiture_en", v.global_position * Vector3(1, 0, 1))
	chariot.visible = true


## Chariot rouge à tiroirs, plateau et bac magnétique.
func _batir() -> Node3D:
	var n := Node3D.new()
	n.name = "Servante"
	add_child(n)
	var rouge := Outils3D.materiau(Color(0.72, 0.1, 0.08), 0.35, 0.3)
	var acier := Outils3D.materiau(Color(0.22, 0.23, 0.25), 0.5, 0.5)
	var alu := Outils3D.materiau(Color(0.78, 0.8, 0.83), 0.3, 0.85)
	Outils3D.boite(n, Vector3(0.78, 0.62, 0.44), Vector3(0, 0.46, 0), rouge)
	Outils3D.boite(n, Vector3(0.82, 0.03, 0.48), Vector3(0, 0.785, 0), acier)
	for k in 4:
		Outils3D.boite(n, Vector3(0.7, 0.012, 0.012), Vector3(0, 0.28 + k * 0.14, 0.223), acier)
		Outils3D.boite(n, Vector3(0.34, 0.02, 0.022), Vector3(0, 0.34 + k * 0.14, 0.23), alu)
	for sx: float in [-0.34, 0.34]:
		for sz: float in [-0.17, 0.17]:
			Outils3D.cylindre(n, 0.05, 0.04, Vector3(sx, 0.07, sz), acier, 12).rotation.z = PI * 0.5
	Outils3D.cylindre(n, 0.13, 0.03, Vector3(-0.02, 0.81, 0), Outils3D.materiau(Color(0.85, 0.4, 0.1), 0.5), 20)
	Outils3D.boite(n, Vector3(0.03, 0.025, 0.24), Vector3(0.27, 0.812, 0.0), Outils3D.materiau(Color(0.9, 0.7, 0.1), 0.6))
	Outils3D.boite(n, Vector3(0.02, 0.02, 0.26), Vector3(0.33, 0.81, 0.02), alu)
	Outils3D.cylindre(n, 0.028, 0.05, Vector3(-0.27, 0.825, 0.08), alu, 14)
	Outils3D.cylindre(n, 0.022, 0.05, Vector3(-0.27, 0.825, 0.0), alu, 14)
	Outils3D.cylindre(n, 0.018, 0.05, Vector3(-0.27, 0.825, -0.07), alu, 14)
	Outils3D.fusionner(n, [])
	return n


# ═══════════ Sauvegarde ═══════════

func ecrire() -> Dictionary:
	return {"pris": pris.duplicate(), "servante": a_la_servante, "gestes": jeu.atelier.gestes_detailles}


func lire(d: Dictionary) -> void:
	pris.clear()
	for id: Variant in d.get("pris", []):
		if NOMS.has(id):
			pris.append(str(id))
	a_la_servante = bool(d.get("servante", true))
	jeu.atelier.gestes_detailles = bool(d.get("gestes", true))
	_t = 0.0


func _exit_tree() -> void:
	if is_instance_valid(mains):
		mains.queue_free()
