class_name EtapeSuivante
extends Node3D
## « Que faire maintenant ? » (js/46 hintUpdate et putRing) : un anneau vert sur le prochain geste utile de la voiture devant soi, et sa
## phrase dans la fiche de travail. Réglage `Reglages.etape_suivante` : pour les premiers travaux (moins de quatre voitures rendues, et la première panne,
## comme sur le web), toujours, jamais.
## L'avancement est celui de l'objectif (`PremierClient.phase`) : comptoir, pièces, voiture sur le pont, réparation, tout refermer, cour,
## comptoir. Pendant la réparation, la famille de gestes dit la suite (`GestesTravail.suivant()`) ; si l'outil manque, c'est la servante ;
## À deux, l'invité a la même aide, pour la seule voiture dont IL s'occupe, d'après ce que l'hôte lui envoie déjà ; ses « premiers travaux »
## sont ceux de sa propre partie. Ce qu'il ne peut pas faire là-bas (acheter un outil, commander au compte du patron) devient « demandez à … ».
## si le pont ou le capot doit bouger, sa commande. Quand il faut rouler, l'anneau est sur la voiture, puis sur le pont ou la cour (`repere`).

const PREMIERS := 4                ## premières voitures : aidées quoi qu'il arrive ; ensuite, la première fois de chaque travail (`nouveau`)
const PANNES := 2                  ## premières pannes à chercher : l'aide revient, même après les premiers travaux
const PREPARATIONS := 2            ## premières voitures à préparer (tuning) : un métier nouveau, même pour qui a déjà rendu cent voitures
const AU_GARAGE := 45.0            ## m : plus loin du comptoir, l'aide se tait

var jeu: Jeu
var outils: Outillage
var cible: Interactif              ## point montré, ou null
var repere := Vector3.INF         ## endroit montré quand il n'y a pas de point à viser (voiture à conduire, pont, cour)
var phrase := ""
var suivie := ""                  ## ordre suivi : on n'en change que s'il est fini, bloqué, ou si le joueur passe à une autre voiture
var attente := false              ## il n'y a rien à faire sur cette voiture pour l'instant (livraison, pont, inventaire plein)
var forcee := {}                  ## travail automatique : cet ordre-là, quoi qu'il arrive
var _autre := ""
var _chez_une_autre := 0.0
var imposee := false               ## le travail automatique suit ces étapes, quel que soit le réglage
var _anneau: Sprite3D
var _t := 0.0


func _ready() -> void:
	_anneau = Sprite3D.new()
	_anneau.texture = _texture()
	_anneau.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_anneau.no_depth_test = true
	_anneau.fixed_size = true
	_anneau.pixel_size = 0.0011
	_anneau.render_priority = 5
	_anneau.modulate = Color(0.45, 1.0, 0.6, 0.95)
	_anneau.visible = false
	add_child(_anneau)
	jeu.interactions.action_faite.connect(_geste_fait)
	Partie.evenement.connect(_evenement)


func active() -> bool:
	if imposee:                          # le mécanicien automatique la suit, chez l'invité aussi
		return true
	match Reglages.etape_suivante:
		1:
			return true
		2:
			return false
	return int(jeu.atelier.stats.rendues) < PREMIERS or _premiere_panne() or _premiere_preparation() or jeu.atelier.ordres.any(func(o: Dictionary) -> bool:
		return o.get("etat", "") == "travail" and _a_moi(o) and nouveau(jeu.atelier, o))


## L'aide accompagne-t-elle cette voiture ? Pas un travail déjà fait, même si une autre voiture du garage en demande un nouveau.
func aide_pour(o: Dictionary) -> bool:
	if imposee or not forcee.is_empty() or Reglages.etape_suivante != 0:
		return imposee or not forcee.is_empty() or Reglages.etape_suivante == 1
	return int(jeu.atelier.stats.rendues) < PREMIERS or o.get("symp") is Dictionary and int(jeu.atelier.stats.get("pannes", 0)) < PANNES or nouveau(jeu.atelier, o)


## Un travail que le joueur n'a encore jamais rendu ? (Panne : seulement une fois la cause trouvée, on ne la souffle pas.)
static func nouveau(a: Atelier, o: Dictionary) -> bool:
	var faits: Dictionary = a.stats.get("faits", {})
	var ids: Array = Diagnostic.a_remplacer(o) if o.get("symp") is Dictionary and Diagnostic.trouvee(o) else o.get("ordre", [])
	return ids.any(func(id: String) -> bool: return not faits.has(id))


## La première voiture que l'aide n'accompagne plus : on le dit, une seule fois, et où la remettre.
func _evenement(nom: String, d: Dictionary) -> void:
	if nom != "atelier:travail_accepte" or Reglages.etape_suivante != 0 or Partie.invite or jeu.atelier.stats.has("aide_dite"):
		return
	var o: Dictionary = d.get("ordre", {})
	if o.is_empty() or not _a_moi(o) or aide_pour(o):
		return
	jeu.atelier.stats.aide_dite = true
	Interface.notifier("Vous avez déjà fait ce travail : l'anneau vert ne vous guide plus. Il reviendra pour un travail nouveau. Pour l'avoir toujours : %s, onglet « Réglages »." % Reglages.nom_touche("guide"), "bien")


## Les premières pannes à diagnostiquer sont un travail nouveau : l'aide des débuts revient le temps de celles-là.
func _premiere_panne() -> bool:
	return int(jeu.atelier.stats.get("pannes", 0)) < PANNES and jeu.atelier.ordres.any(func(o: Dictionary) -> bool:
		return o.get("symp") is Dictionary and o.get("etat", "") == "travail" and not o.has("noir") and not o.has("staff") and _a_moi(o))


## Les premières commandes de tuning, devant la voiture à préparer.
func _premiere_preparation() -> bool:
	return outils._travail.has("commande") and int(Tuning.de(jeu).etat.stats.done) < PREPARATIONS


func _process(delta: float) -> void:
	if jeu.atelier == null:
		return
	_voisinage(delta)
	_t -= delta
	if _t <= 0.0:
		_t = 0.3
		_chercher()
	var montre := cible != null and cible.est_visible() and not get_tree().paused and cible != jeu.interactions.cible
	_anneau.visible = montre or repere.is_finite() and not get_tree().paused
	if _anneau.visible and not montre:
		_anneau.global_position = repere
	elif montre:
		_anneau.global_position = cible.position()
		_anneau.scale = Vector3.ONE * (1.0 + 0.14 * sin(Time.get_ticks_msec() / 190.0))


func texte_fiche() -> String:
	if phrase == "":
		return ""
	var a := jeu.atelier      # plusieurs voitures en travail : on dit laquelle
	var laquelle := ""
	if not a.ordre_par_id(suivie).is_empty() and a.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") == "travail" and _a_moi(o) and not a.depot_loin(o)).size() > 1:
		laquelle = a.nom_voiture(a.ordre_par_id(suivie)) + " · "
	var car: Carriere = jeu.get_meta("carriere")
	var but := car.tutoriel() if not Partie.invite else {}      # chez l'hôte, notre carrière attend
	if but.has("premier") and not str(but.premier) in ["reparer", "refermer", "ramener"]:
		return ""                 # l'objectif du premier client dit déjà la même chose, juste dessous
	return "[color=#7fe08a]➜ Étape suivante :[/color] %s%s%s" % [_ailleurs(), laquelle, phrase]


## « Atelier Ventoux Automobiles · » quand on est dans un autre garage que celui de la voiture suivie : son comptoir et ses ponts ne sont pas ceux
## d'à côté (son propre garage est juste en face).
func _ailleurs() -> String:
	var o := jeu.atelier.ordre_par_id(suivie)
	var z := str(o.get("zone", ""))
	var p := jeu.pieton.global_position
	if z == "" or jeu.mode != "pieton":
		return ""
	for id: String in Garage.par_zone:
		var g: Garage = Garage.par_zone[id]
		if id != z and is_instance_valid(g) and g.interieur.has_point(Vector2(p.x, p.z)):
			return StockAtelier.nom_lieu(z) + " · "
	return ""


func _chercher() -> void:
	cible = null
	repere = Vector3.INF
	phrase = ""
	if not active():
		return
	attente = false
	var suivi := _suivi()
	if not suivi.is_empty() and not aide_pour(suivi):
		suivie = str(suivi.id)
		return
	if Partie.invite and forcee.is_empty():
		suivie = str(suivi.get("id", ""))
		if not suivi.is_empty():
			_pour(suivi)
			if attente and jeu.mode == "pieton":
				_avancer_une_autre(suivi)
			_chez_l_hote(jeu.atelier.ordre_par_id(suivie))
		elif jeu.mode == "pieton":
			var c := _ma_preparation()
			if not c.is_empty():
				_preparer(c)
				_chez_l_hote({})
		return
	if not suivi.is_empty():
		suivie = str(suivi.id)
		_pour(suivi)
		if attente and jeu.mode == "pieton" and forcee.is_empty():
			_avancer_une_autre(suivi)
		return
	suivie = ""
	if jeu.mode != "pieton" or outils.voiture == null or not is_instance_valid(outils.voiture):
		return
	var pas_livree := Tuning.de(jeu).clients.livraison(outils._travail.commande) >= 0 if outils._travail.has("commande") else false
	if not pas_livree and not outils.manquants().is_empty() and outils.chariot.visible:
		cible = _nomme("outils:servante")
		phrase = "prenez les outils au chariot rouge, juste à côté de la voiture."
	elif outils._travail.has("commande"):
		if jeu.atelier.a_ami(outils._travail.commande):
			return                        # à deux : l'ami s'en occupe
		_tuning(outils._travail.commande)
	elif outils._travail.has("ordre"):
		_reparer(outils._travail.ordre)


## Invité : un outil à acheter ou une pièce à commander au compte du patron, c'est l'affaire de l'hôte.
func _chez_l_hote(o: Dictionary) -> void:
	if "Pièces Auto Express" in phrase or ("commandez" in phrase and not _peut_commander(o)):
		cible = null
		repere = Vector3.INF
		phrase = "il vous manque une pièce ou un outil pour cette étape : demandez à %s." % jeu.atelier.nom_ami


## L'invité commande à l'ordinateur seulement si l'employeur paie (même règle qu'AtelierADeux).
func _peut_commander(o: Dictionary) -> bool:
	return not Partie.invite or (o.has("zone") and str(o.zone) == jeu.atelier.zone_travail() and jeu.atelier.payeur(str(o.zone)) == "emp")


## Invité : la voiture à préparer dont il s'occupe, s'il est sur place ; {} sinon.
func _ma_preparation() -> Dictionary:
	var c := Tuning.de(jeu).clients
	for o: Dictionary in c.commandes:
		var v := c.voiture_de(o)
		if o.status == "wip" and str(o.get("resp", "")) == "g" and v and v.global_position.distance_to(jeu.pieton.global_position) < AU_GARAGE:
			return o
	return {}


## Préparation : rejoindre la voiture, le prochain geste de l'étape, puis la rendre. Le réglage fin au banc et le refus d'une commande sont à
## l'hôte : on n'en parle pas.
func _preparer(o: Dictionary) -> void:
	var c := Tuning.de(jeu).clients
	var v := c.voiture_de(o)
	if c.finie(o):
		cible = _nomme("tuning:%s" % o.id)
		phrase = "la voiture est prête : %s à son poste, puis « Rendre la voiture »." % Reglages.nom_touche("interagir")
		return
	_tuning(o)
	if cible or phrase != "":
		return
	if v.global_position.distance_to(jeu.pieton.global_position) > 5.0:
		repere = v.global_position + Vector3(0, 1.0, 0)
		phrase = "rejoignez la %s à son poste de travail." % o.nom


## Ce qu'il faut faire maintenant sur cette voiture.
func _pour(o: Dictionary) -> void:
	if _hors_reparation(o) or jeu.mode != "pieton":
		return
	var v := jeu.atelier.voiture_de(o)
	var pres: bool = v != null and v.global_position.distance_to(jeu.pieton.global_position) <= Outillage.PRES
	if pres and outils._travail.get("ordre", {}).get("id", "") == o.id and not outils.manquants().is_empty() and outils.chariot.visible:
		cible = _nomme("outils:servante")
		phrase = "prenez les outils au chariot rouge, juste à côté de la voiture."
		return
	_reparer(o)
	if cible == null and not attente and v and jeu.atelier.pont_de(v) == null and PremierClient.phase(jeu.atelier, o) == "monter":
		phrase = "tous les ponts sont pris : cette voiture attend qu'un pont se libère."
		attente = true
	if v and not pres and not attente:       # à l'autre bout du garage
		# ce qu'il faut prendre est lui-même loin de la voiture (bac resté près de l'autre pont) : dire « retournez » ferait tourner en rond
		if cible != null and cible.position().distance_to(v.global_position) > Outillage.PRES:
			return
		cible = null
		repere = v.global_position + Vector3(0, 1.0, 0)
		phrase = "retournez à la voiture pour continuer."


## La voiture suivie ne peut plus avancer (livraison, pont) : une autre du même garage, la plus ancienne d'abord, si elle a de quoi faire.
## On y reste ensuite jusqu'à ce qu'elle soit finie, ou bloquée à son tour.
func _avancer_une_autre(o: Dictionary) -> void:
	var a := jeu.atelier
	var garde := [cible, repere, phrase]
	for etat: String in ["travail", "accueil"]:
		for x: Dictionary in a.ordres:
			if x == o or x.get("etat", "") != etat or str(x.zone) != str(o.zone) or not _a_moi(x):
				continue
			cible = null
			repere = Vector3.INF
			phrase = ""
			attente = false
			_pour(x)
			if not attente and (cible != null or repere.is_finite()):
				suivie = str(x.id)
				return
	cible = garde[0]
	repere = garde[1]
	phrase = garde[2]
	attente = true


## Aucune pièce de cette voiture n'est là, et une autre peut être finie tout de suite : on lui laisse le pont.
func _pont_pour_une_autre(o: Dictionary) -> bool:
	var a := jeu.atelier
	var reste := Diagnostic.a_remplacer(o).filter(func(id: String) -> bool: return not o.done.has(id))
	var rupture: Array = PremierClient.pieces(a, o).rupture
	if reste.is_empty() or not reste.all(func(id: String) -> bool: return rupture.has(id)):
		return false
	return a.ordres.any(func(x: Dictionary) -> bool: return x != o and x.get("etat", "") in ["travail", "accueil"] and str(x.zone) == str(o.zone) and _a_moi(x) and (PremierClient.pieces(a, x).rupture as Array).is_empty())


func _a_moi(o: Dictionary) -> bool:
	if Partie.invite and str(o.get("resp", "")) != "g":
		return false                      # l'invité n'est guidé que sur la voiture dont il s'occupe
	return not o.has("noir") and not o.has("staff") and not jeu.atelier.a_ami(o)


## Le joueur s'occupe d'une autre voiture (un geste dessus, ou plusieurs secondes tout près) : l'aide la suit.
func _geste_fait(it: Interactif) -> void:
	var p := it.nom.split(":")
	if p.size() > 2 and p[0] in ["freins", "pieces", "vidange", "atelier"] and forcee.is_empty():
		var o := jeu.atelier.ordre_par_id(p[1])
		if not o.is_empty() and _a_moi(o):
			suivie = p[1]


func _voisinage(delta: float) -> void:
	var a := jeu.atelier
	if suivie == "" or jeu.mode != "pieton" or not forcee.is_empty() or Interface.bloque_le_jeu():
		_chez_une_autre = 0.0
		return
	var ici := jeu.pieton.global_position
	var v := a.voiture_de(a.ordre_par_id(suivie))
	var autre := ""
	if v and v.global_position.distance_to(ici) > 4.5:
		for o: Dictionary in a.ordres:
			var w := a.voiture_de(o)
			if str(o.id) != suivie and o.get("etat", "") == "travail" and _a_moi(o) and w and w.global_position.distance_to(ici) < 2.6:
				autre = str(o.id)
	_chez_une_autre = _chez_une_autre + delta if autre != "" and autre == _autre else 0.0
	_autre = autre
	if _chez_une_autre > 3.0:
		suivie = autre
		_chez_une_autre = 0.0


func _reparer(o: Dictionary) -> void:
	if _diagnostic(o):
		return
	_atelier(o)
	var coule := jeu.atelier.familles_de(o).any(func(f: GestesTravail) -> bool: return f is GestesVidange and bool((f as GestesVidange).e.coule))
	if cible == null and not o.has("noir") and not coule:
		_livraison(o)


## Panne : où chercher, jamais quoi trouver (les moyens de la fiche, FichePanne.moyens). La valise d'abord si on sait la lire, puis les
## endroits à inspecter, en bougeant le moins possible la voiture ; la cause connue, les pièces voisines qu'elle a pu abîmer.
func _diagnostic(o: Dictionary) -> bool:
	var a := jeu.atelier
	var cherche := not Diagnostic.trouvee(o)
	if cherche and not o.get("codes") is Array and a.outil_ok("valise", o) and a.niveau("electricite") >= 2:
		cible = _nomme("atelier:%s:habitacle" % o.id)
		phrase = "lisez la valise de diagnostic, dans l'habitacle."
		return true
	var ids: Array = Diagnostic.suspects(o).filter(func(id: String) -> bool: return not o.insp.has(id)) if cherche else Diagnostic.a_controler(o)
	if ids.is_empty():
		return false
	var par_lieu := {}
	for id: String in ids:
		var p := Catalogues.piece(id)
		var k := str(p.ax if p.zone == "roue" else p.zone)
		par_lieu[k] = int(par_lieu.get(k, 0)) + 1
	var pont := a.pont_de(a.voiture_de(o))
	var haut: bool = pont != null and pont.hauteur > 0.0
	for lieu: String in (["dessous", "av", "ar", "*", "cabine", "capot"] if haut else ["capot", "cabine", "av", "ar", "*", "dessous"]):
		if not par_lieu.has(lieu):
			continue
		var but := "%s : %d pièce%s à %s" % [{"capot": "sous le capot", "cabine": "dans l'habitacle", "av": "aux roues avant", "ar": "aux roues arrière", "*": "aux quatre roues", "dessous": "sous la voiture"}[lieu],
			par_lieu[lieu], "s" if int(par_lieu[lieu]) > 1 else "", "inspecter" if cherche else "inspecter, la panne a pu l'abîmer" if int(par_lieu[lieu]) == 1 else "inspecter, la panne a pu les abîmer"]
		if lieu != "cabine":
			var acces := _commande(o, "@baisser" if lieu == "capot" else "@lever")
			if acces == null and lieu == "capot":
				acces = _commande(o, "@ouvrir")
			if acces:
				_montrer(acces)
				if acces.pourquoi_pas() != "" and not _roues_a_reposer(o):
					phrase = acces.pourquoi_pas()
				return true
		if lieu in ["av", "ar", "*"]:
			for ax: String in ["av", "ar"]:
				if lieu in [ax, "*"] and int(o.st[ax]) == 0:
					cible = _nomme("atelier:%s:roue_%s" % [o.id, ax])
					phrase = "déposez les roues %s (E sur une roue), pour voir ce qu'il y a derrière." % ("avant" if ax == "av" else "arrière")
					return true
		cible = _nomme("atelier:%s:%s" % [o.id, {"cabine": "habitacle", "av": "roue_av", "ar": "roue_ar", "*": "roue_av"}.get(lieu, lieu)])
		phrase = but + "."
		return true
	return false


## Des roues déposées empêchent de baisser le pont ou de rendre la voiture : les reposer d'abord.
func _roues_a_reposer(o: Dictionary) -> bool:
	for ax: String in ["av", "ar"]:
		if int(o.st[ax]) == 1:
			var it := _commande(o, "@lever")
			if it:
				_montrer(it)
				return true
			cible = _nomme("atelier:%s:roue_%s" % [o.id, ax])
			phrase = "reposez les roues %s (E sur une roue)." % ("avant" if ax == "av" else "arrière")
			return cible != null
	return false


## Pièce sans gestes détaillés : la fenêtre de son endroit la démonte et la remonte.
func _aux_boutons(o: Dictionary) -> void:
	var a := jeu.atelier
	var gestes := a.pieces_par_gestes(o)
	for id: String in Diagnostic.a_remplacer(o):
		if o.done.has(id) or gestes.has(id):
			continue
		var p := Catalogues.piece(id)
		var it: Interactif = null
		if p.zone != "cabine":
			it = _commande(o, "@baisser" if p.zone == "capot" else "@lever")
			if it == null and p.zone == "capot":
				it = _commande(o, "@ouvrir")
		if it:
			_montrer(it)
			return
		var ax := "ar" if str(p.ax) == "ar" or (str(p.ax) == "*" and int(o.st.av) == 1) else "av"
		cible = _nomme("atelier:%s:%s" % [o.id, {"cabine": "habitacle", "roue": "roue_" + ax}.get(str(p.zone), str(p.zone))])
		if p.zone == "roue" and int(o.st[ax]) == 0:
			phrase = "déposez les roues %s (E sur une roue)." % ("avant" if ax == "av" else "arrière")
		else:
			phrase = "%s : %s (E, puis « %s »)." % [FichePanne._nom(o, id).to_lower(), "montez la pièce neuve" if o.rem.has(id) else "démontez l'ancienne pièce", "Monter la pièce neuve" if o.rem.has(id) else "Démonter"]
		return


## Plus rien à faire sans une pièce commandée : laquelle, et quand elle arrive.
func _livraison(o: Dictionary) -> void:
	var a := jeu.atelier
	var ids: Array = PremierClient.pieces(a, o).rupture
	var due := PremierClient.livraison(a, o, ids)
	if due >= 0:
		attente = true
		phrase = "attendez la livraison : %s, %s." % [PremierClient._noms(o, ids), StockAtelier.texte_echeance(due, a.t_abs())]


## Le travail à suivre : la voiture devant soi, celle du client qu'on conduit, sinon celle du garage où l'on est.
func _suivi() -> Dictionary:
	var a := jeu.atelier
	if jeu.mode == "volant":
		for o: Dictionary in a.ordres:
			if a.voiture_de(o) == jeu.voiture_conduite and o.get("etat", "") == "travail" and not o.has("noir") and not o.has("staff") and (not Partie.invite or not forcee.is_empty() or _a_moi(o)):
				return o
		return {}
	if jeu.mode != "pieton":
		return {}
	if outils._travail.has("commande"):
		return {}
	if outils._travail.has("ordre") and outils._travail.ordre.has("noir"):
		return {}
	if not forcee.is_empty():
		return forcee
	var o := a.ordre_par_id(suivie) if suivie != "" else {}
	if o.is_empty() or not o.get("etat", "") in ["travail", "accueil", "arrivee"] or not _a_moi(o) or a.depot_loin(o) or _autre_garage(o) or (o.etat != "travail" and a.ordres.any(func(x: Dictionary) -> bool: return x.get("etat", "") == "travail" and x.zone == o.zone and _a_moi(x))):
		o = PremierClient.premiere(a) if not Partie.invite else _la_mienne()
	if o.is_empty() or a.a_ami(o) or a.depot_loin(o):
		return {}
	var g := a.garage_de(o)
	return o if g and g.comptoir and g.comptoir.global_position.distance_to(jeu.pieton.global_position) < AU_GARAGE else {}


## Invité : la première voiture dont il s'occupe, ou {}.
func _la_mienne() -> Dictionary:
	for o: Dictionary in jeu.atelier.ordres:
		if o.get("etat", "") == "travail" and _a_moi(o):
			return o
	return {}


## Patron employé ailleurs, arrivé à l'autre garage : une voiture l'y attend en travail, on suit celle-là.
func _autre_garage(o: Dictionary) -> bool:
	var a := jeu.atelier
	if not a.ordres.any(func(x: Dictionary) -> bool: return x.has("depot") and x.etat == "travail"):
		return false
	var ici := a.garage_ici()
	return ici != "" and str(o.zone) != ici and a.ordres.any(func(x: Dictionary) -> bool: return x.get("etat", "") == "travail" and str(x.zone) == ici and _a_moi(x))


## Tout ce qui n'est pas la réparation elle-même. Vrai si c'est ce qu'il faut faire maintenant.
func _hors_reparation(o: Dictionary) -> bool:
	var a := jeu.atelier
	var v := a.voiture_de(o)
	var g := a.garage_de(o)
	var conduit: bool = jeu.mode == "volant"
	if v == null or not is_instance_valid(v):      # rendue à l'instant : sa voiture n'est plus là
		return true
	if o.etat == "arrivee":
		phrase = "un client arrive : attendez-le au comptoir d'accueil."
		return true
	if o.etat == "accueil":
		cible = _comptoir(str(o.zone))
		phrase = "accueillez le client au comptoir."
		return true
	var p := PremierClient.phase(a, o)
	if conduit and not p in ["monter", "ramener"]:
		if p == "reparer":
			phrase = "la voiture est sur le pont : arrêtez-vous et descendez (%s)." % Reglages.nom_touche("voiture")
		return true
	if not conduit and _encombre():
		cible = _nomme("atelier:%s:etabli" % o.zone)
		phrase = "votre inventaire est plein : %s les pièces usagées à l'établi." % ("laissez" if Partie.invite else "jetez")
		return true
	match p:
		"commander":
			if not _peut_commander(o):
				phrase = "une pièce manque au stock : demandez à %s de la commander." % a.nom_ami
				return true
			cible = _nomme("atelier:%s:ordinateur" % o.zone)
			phrase = "une pièce manque au stock : commandez-la à l'ordinateur du bureau."
		"prendre":
			if a.inventaire.plein():
				phrase = "votre inventaire est plein : montez d'abord les pièces que vous portez, ou rendez une voiture."
				attente = true
				return true
			cible = _nomme("atelier:%s:etagere" % o.zone)
			phrase = "prenez les pièces neuves à l'étagère."
		"monter":
			if not conduit and _pont_pour_une_autre(o):
				_livraison(o)
				if attente:
					return true
			var libres := a.ponts_libres(str(o.zone))
			if g.ponts.is_empty() or (libres.is_empty() and not conduit):
				return false                       # rien où la monter : les gestes possibles au sol
			var ici := v.global_position
			var pont := g.ponts[int(libres[0])] if not libres.is_empty() else g.ponts[0]
			for i: int in libres:
				if g.ponts[i].global_position.distance_to(ici) < pont.global_position.distance_to(ici):
					pont = g.ponts[i]
			repere = pont.global_position + Vector3(0, 0.6, 0) if conduit else ici + Vector3(0, 1.0, 0)
			var mal := PontElevateur.proche(v) if not conduit else null
			if mal and not mal.conseils(v).is_empty():                             # descendu trop tôt ou trop loin : la voiture semble sur le pont mais ne peut pas être levée
				phrase = "la voiture n'est pas au milieu du pont : %s pour reprendre le volant, puis %s%s" % [Reglages.nom_touche("voiture"), " et ".join(mal.conseils(v)), PlacementPont.suite(a, mal)]
				return true
			phrase = "montez la voiture sur le pont : arrêtez-la sur le marquage jaune, puis descendez (%s)." % Reglages.nom_touche("voiture") if conduit \
				else "montez la voiture sur le pont : %s pour prendre le volant." % Reglages.nom_touche("voiture")
		"refermer":
			_refermer(o)
		"ramener":
			if conduit:
				var place := g.place_libre(jeu.voitures.filter(func(x: Voiture) -> bool: return x != v))
				var la := g.cour.get_center()
				repere = (g.places[place][0] as Vector3 if place >= 0 and g.dans_la_cour(g.places[place][0]) else Vector3(la.x, float(jeu.ville.hauteur_sol(la.x, la.y)), la.y)) + Vector3(0, 0.6, 0)
				phrase = "garez la voiture dans la cour, puis descendez (%s)." % Reglages.nom_touche("voiture") if not g.dans_la_cour(v.global_position) \
					else "la voiture est dans la cour : descendez (%s)." % Reglages.nom_touche("voiture")
			else:
				repere = v.global_position + Vector3(0, 1.0, 0)
				phrase = "ramenez la voiture dans la cour : %s pour prendre le volant." % Reglages.nom_touche("voiture")
		"rendre":
			cible = _comptoir(str(o.zone))
			phrase = "rendez la voiture au client, au comptoir."
		_:
			return false
	return true


## Travail fini : pont à baisser, capot à refermer ; le reste se lit dans ce qui empêche de rendre la voiture.
func _refermer(o: Dictionary) -> void:
	if _roues_a_reposer(o):
		return
	for n: String in ["@baisser", "@fermer"]:
		var it := _commande(o, n)
		if it:
			_montrer(it)
			if it.pourquoi_pas() != "":
				phrase = it.pourquoi_pas()
			return
	phrase = jeu.atelier.mots(o, "à refermer : %s." % " ; ".join(jeu.atelier.blocage(o)))


## Plus une place pour une pièce, alors que des pièces usagées peuvent partir.
func _encombre() -> bool:
	var inv := jeu.atelier.inventaire
	return inv.plein() and inv.objets.any(func(it: Dictionary) -> bool: return it.k == "usagee" and not InventaireAtelier.bloquee(it, jeu.atelier.ordres))


func _tuning(o: Dictionary) -> void:
	for it in jeu.interactions.liste:
		if it.nom.begins_with("%s%s:" % [GestesTuning.PREFIXE, o.id]) and it.est_visible() and it.pourquoi_pas() == "":
			_montrer(it)
			return
	var points := jeu.interactions.liste.filter(func(i: Interactif) -> bool: return i.nom.begins_with("%s%s:" % [GestesTuning.PREFIXE, o.id]) and i.est_visible())
	if not points.is_empty():
		phrase = (points[0] as Interactif).pourquoi_pas()      # pièce pas encore livrée, voiture en mouvement


func _atelier(o: Dictionary) -> void:
	phrase = jeu.atelier.manque(o)
	for f: GestesTravail in jeu.atelier.familles_de(o):
		if f.manque() == "" and f.blocage().is_empty() and not f.conseil():
			continue
		var prefixe: String = {"GestesFreins": "freins", "GestesPieces": "pieces", "GestesVidange": "vidange"}.get((f.get_script() as GDScript).get_global_name(), "")
		for n: String in f.suivant():
			var it := _commande(o, n) if n.begins_with("@") else _geste("%s:%s:%s" % [prefixe, o.id, n])
			if it:
				_montrer(it)
				return
		if not f.suivant().is_empty():
			for n: String in f.suivant():      # huile qui coule, niveau ou outil à acheter : on dit pourquoi
				for it in jeu.interactions.liste:
					if it.nom.begins_with("%s:%s:%s" % [prefixe, o.id, n]) and it.est_visible() and it.pourquoi_pas() != "":
						phrase = it.pourquoi_pas()
						return
			return          # rien à faire pour l'instant (l'huile coule, la pièce manque) : la phrase le dit
	_aux_boutons(o)
	if cible:
		return
	if o.has("noir") and Diagnostic.trouvee(o) and Diagnostic.a_remplacer(o).all(func(id: String) -> bool: return o.done.has(id)) and not jeu.atelier.blocage(o).is_empty():
		_refermer(o)


## Premier point possible dont le nom commence ainsi.
func _geste(debut: String) -> Interactif:
	for it in jeu.interactions.liste:
		if (it.nom == debut or it.nom.begins_with(debut if debut.ends_with(":") else debut + ":")) and it.est_visible() and it.pourquoi_pas() == "":
			return it
	return null


## Pont ou capot, seulement s'il faut encore y toucher.
func _commande(o: Dictionary, n: String) -> Interactif:
	var pont := jeu.atelier.pont_de(jeu.atelier.voiture_de(o))
	match n:
		"@lever", "@baisser":
			if pont and (pont.hauteur <= 0.0) == (n == "@lever"):
				return _pres(pont.commande)
		"@ouvrir", "@fermer":
			if (int(o.st.capot) == 0) == (n == "@ouvrir"):
				return _nomme("atelier:%s:capot" % o.id)
	return null


func _montrer(it: Interactif) -> void:
	cible = it
	var outil := OutilsGeste.dire(OutilsGeste.demande(it, outils.voiture.carrosserie.modele_id) if outils.voiture else [])
	phrase = (jeu.atelier.mots_du_point(it.nom, it.texte()) + (" · " + outil if outil != "" else "")).trim_suffix("…") + "."


## Le comptoir d'un garage : celui du Garage du Coin est un point de l'atelier, les autres celui du lieu (AccesMonde).
func _comptoir(zone: String) -> Interactif:
	var it := _nomme("atelier:%s:comptoir" % zone)
	return it if it else _nomme("monde:porte:" + zone)


func _nomme(nom: String) -> Interactif:
	for it in jeu.interactions.liste:
		if it.nom == nom and it.est_visible():
			return it
	return null


## Point d'interaction posé sur ce nœud.
func _pres(n: Node3D) -> Interactif:
	for it in jeu.interactions.liste:
		if it.noeud == n and it.est_visible():
			return it
	return null


func _texture() -> ImageTexture:
	const N := 96
	var im := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := Vector2(x - N * 0.5 + 0.5, y - N * 0.5 + 0.5).length() / (N * 0.5)
			var a := clampf(1.0 - absf(d - 0.82) / 0.1, 0.0, 1.0)
			im.set_pixel(x, y, Color(1, 1, 1, minf(1.0, a * 1.8)))
	return ImageTexture.create_from_image(im)
