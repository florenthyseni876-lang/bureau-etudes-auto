class_name GestesVidange
extends GestesTravail
## Gestes de la VIDANGE (huile moteur et filtre à huile), repris du prototype (js/46-meca-gestes.js, buildVidange) :
##   pièces neuves prises à l'étagère · bac sous le carter · dévisser le bouchon (l'huile coule ≈ 9 s) · déposer l'ancien
##   filtre · huiler le joint et visser le filtre neuf · revisser le bouchon au couple · retirer et vider le bac · baisser le
##   pont · ouvrir le capot (point « capot » de l'atelier) et le bouchon de remplissage · verser l'huile (maintenir E,
##   0,55 l/s, repères MINI/MAXI, capacité réelle du moteur) · contrôler à la jauge · refermer.
## Note (js/46 MWG.malus) : niveau non contrôlé à la jauge −1 ; trop d'huile −2 ; niveau trop bas −2.
## Temps de jeu ajouté par les gestes : celui des boutons du panneau (js/41 doDep, doPose : 40 % / 60 % des minutes).

const TEMPS_VIDANGE := 9.0         ## secondes d'écoulement (DRAIN_T de la version web)
const DEBIT_REMPLISSAGE := 0.55    ## l/s

## État complet des gestes (enregistré tel quel dans la sauvegarde). `phase` vaut « travail » pendant les gestes.
var e := {}
var capacite := 4.0                ## litres d'huile du moteur (catalogue de la voiture)

var bac: Node3D
var _niveau_bac: MeshInstance3D
var _jet: MeshInstance3D
var _gouttes: CPUParticles3D
var _points := {}                  ## nom → Node3D (points d'interaction sur la voiture)
var _sous_carter: Node3D           ## point au sol sous le bouchon de vidange (où l'on pose le bac)
var _jauge_minuterie := 0.0
var _verse_actif := false
var _i_filtre: Interactif
var _i_bouchon: Interactif


static func pieces_prises() -> Array:
	return ["huile", "filtre_huile"]


static func etat_neuf() -> Dictionary:
	return {
		"phase": "aucun",
		"fournitures": false, "pris": [], "bac": "range",      # range, main, pose
		"bouchon": "serre", "vidange": 0.0, "coule": false,
		"filtre": "ancien", "joint": false,         # ancien, depose, neuf
		"bac_vide": false, "remplissage_ouvert": false, "entonnoir": false,
		"verse": 0.0, "rempli": false, "trop": false, "jauge": false,
	}


var _entonnoir: Node3D


func _init() -> void:
	e = etat_neuf()


func commencer() -> void:
	name = "GestesVidange_" + str(ordre.id)
	capacite = PiecesAuto.huile_l(str(ordre.get("mdl", "")))
	e.phase = "travail"
	_construire_bac()
	_construire_ecoulement()
	_construire_entonnoir()
	_points_voiture()
	_interactions_fixes()


## Une panne peut demander l'huile, le filtre, ou l'un puis l'autre : le bac ressert.
func completer() -> void:
	if e.bac_vide and (_reste("huile") and float(e.vidange) < 1.0 or _reste("filtre_huile") and e.filtre == "ancien"):
		e.bac_vide = false
		e.fournitures = _fournies()


## Le bac du garage à prendre pour cette voiture-ci : une seule à la fois le propose (d'abord celle qui est levée, puis celle que
## suit l'aide « étape suivante » : sinon elle demandait une vidange sans pouvoir montrer le bac), et pas les mains pleines.
func _mon_tour() -> bool:
	if e.bac != "range" or e.bac_vide:
		return false
	var premiere: GestesVidange = null
	for o: Dictionary in atelier.ordres:
		if o.zone != ordre.zone or atelier.a_ami(o) != atelier.a_ami(ordre):
			continue
		for g: GestesTravail in atelier.familles_de(o):
			if not g is GestesVidange:
				continue
			var v := g as GestesVidange
			if v.e.bac == "main":
				return false
			if v.e.bac == "range" and not v.e.bac_vide and (premiere == null or v._priorite_bac() > premiere._priorite_bac()):
				premiere = v
	return premiere == self


func _priorite_bac() -> int:
	var aide := atelier.jeu.get_node_or_null("EtapeSuivante") as EtapeSuivante
	return (2 if leve() else 0) + (1 if aide and aide.suivie == str(ordre.id) else 0)


## Place de cette vidange parmi celles du garage : leurs bacs rangés s'empilent.
func _rang() -> int:
	var n := 0
	for o: Dictionary in atelier.ordres:
		if o == ordre:
			break
		if o.zone == ordre.zone and atelier.familles_de(o).any(func(g: GestesTravail) -> bool: return g is GestesVidange):
			n += 1
	return n


func _reste(id: String) -> bool:
	return demande(id) and not ordre.done.has(id)


func _fournies() -> bool:
	return pieces_prises().all(func(id: String) -> bool: return not _reste(id) or (e.pris as Array).has(id))


func arreter() -> void:
	e.phase = "aucun"
	atelier.jeu.interactions.retirer_par_nom("vidange:%s:" % ordre.id)
	if is_instance_valid(_entonnoir):
		_entonnoir.queue_free()
	queue_free()


# ═══════════ Ce que l'atelier demande ═══════════

func manque() -> String:
	if _reste("huile") or _reste("filtre_huile"):
		if not e.fournitures:
			if not _reste("filtre_huile"):
				return "Il vous faut de l'huile neuve : prenez-la à l'étagère (pièces des voitures en cours)."
			if not _reste("huile"):
				return "Il vous faut un filtre à huile neuf : prenez-le à l'étagère (pièces des voitures en cours)."
			return "Il vous faut de l'huile neuve et un filtre : prenez-les à l'étagère (pièces des voitures en cours)."
		if _reste("huile") and float(e.vidange) < 1.0:
			return "Vidangez l'ancienne huile (bouchon sous le carter, pont levé, bac dessous)."
		if _reste("filtre_huile"):
			return "Remplacez le filtre à huile."
		if e.bouchon != "serre":
			return "Remontez le bouchon de vidange."
		if e.bac == "pose":
			return "Retirez le bac de vidange."
		if _reste("huile") and not e.rempli:
			return "Remplissez le moteur d'huile neuve (capot ouvert, pont baissé)."
	if e.entonnoir:
		return "Retirez l'entonnoir."
	if e.remplissage_ouvert:
		return "Refermez le bouchon de remplissage."
	if e.bac == "pose":
		return "Retirez le bac de vidange."
	return ""


func suivant() -> Array[String]:
	var huile := demande("huile")
	var dessous_fini: bool = (not huile or e.bouchon == "serre" and float(e.vidange) >= 1.0) and (not demande("filtre_huile") or e.filtre == "neuf")
	if dessous_fini and e.bac != "pose":
		var l: Array[String] = ["@baisser"]
		if not huile:
			return l
		if not e.rempli or e.remplissage_ouvert:
			l.append_array(["@ouvrir", "verser", "entonnoir", "remplissage"])
		elif not e.jauge or e.trop:
			l.append_array(["@ouvrir", "jauge"])
		return l
	if e.bac == "range" and not e.bac_vide:
		return ["bac_prendre"]
	if huile and e.bac == "pose" and float(e.vidange) < 1.0 and e.bouchon == "serre":
		return ["@lever", "bouchon"]
	return ["@lever", "filtre", "bouchon", "bac_poser"]


func conseil() -> bool:
	return demande("huile") and e.rempli and not e.remplissage_ouvert and (not e.jauge or e.trop)


func blocage() -> Array:
	var l := []
	if e.bouchon != "serre":
		l.append("le bouchon de vidange n'est pas remonté")
	if e.filtre == "depose":
		l.append("le filtre à huile n'est pas remonté")
	if e.entonnoir:
		l.append("l'entonnoir est resté sur le moteur")
	if e.remplissage_ouvert:
		l.append("le bouchon de remplissage est ouvert")
	if e.bac == "pose":
		l.append("le bac de vidange est sous la voiture")
	return l


func raison_baisser() -> String:
	if e.bac == "pose":
		return "Retirez d'abord le bac de vidange de sous la voiture."
	if e.bouchon != "serre":
		return "Le bouchon de vidange n'est pas remonté."
	if e.filtre == "depose":
		return "Le filtre à huile n'est pas remonté."
	return ""


func malus() -> float:
	if not ordre.done.has("huile"):
		return 0.0
	var m := 0.0
	if not e.jauge:
		m += 1.0
	if e.trop:
		m += 2.0
	elif float(e.verse) < capacite * 0.93:
		m += 2.0
	return m


func remarques() -> Array:
	var r := []
	if not ordre.done.has("huile"):
		return r
	if not e.jauge:
		r.append("niveau non contrôlé à la jauge")
	if e.trop:
		r.append("trop d'huile dans le moteur")
	elif float(e.verse) < capacite * 0.93:
		r.append("niveau d'huile trop bas")
	return r


func etapes() -> Array:
	var huile := demande("huile")
	var filtre := demande("filtre_huile")
	var l := [
		["Prendre %s à l'étagère" % ("filtre et huile" if huile and filtre else ("l'huile" if huile else "le filtre à huile")), e.fournitures],
		["Monter la voiture sur le pont et lever", leve() or float(e.vidange) > 0.0 or e.filtre != "ancien"],
		["Bac de vidange sous le moteur", e.bac == "pose" or e.bac_vide]]
	if huile:
		l.append(["Dévisser le bouchon, vidanger (%d %%)" % int(float(e.vidange) * 100.0), float(e.vidange) >= 1.0])
	if filtre:
		l.append(["Remplacer le filtre à huile", e.filtre == "neuf"])
	if huile:
		l.append(["Revisser le bouchon à la bonne force", e.bouchon == "serre" and float(e.vidange) >= 1.0])
	l.append(["Retirer et vider le bac", e.bac_vide])
	if not huile:
		return l
	return l + [
		["Baisser le pont, ouvrir le capot", int(ordre.st.capot) == 1 or e.rempli],
		["Verser l'huile (%s / %s l)" % [_l(e.verse), _l(capacite)], e.rempli],
		["Trop d'huile (%s / %s l) : aspirer l'excédent à la jauge" % [_l(e.verse), _l(capacite)] if e.trop else "Contrôler à la jauge", e.jauge and not e.trop],
		["Refermer le bouchon et le capot", e.rempli and not e.remplissage_ouvert and int(ordre.st.capot) == 0],
	]


## Travail automatique (js/55) : la vidange est faite proprement, d'un coup.
## Travail automatique : gestes finis. Les pièces, elles, sont échangées par Atelier.travail_auto (inventaire, temps, avance).
func faire_tout() -> void:
	e.fournitures = true
	e.pris = pieces_prises()
	e.vidange = 1.0
	e.coule = false
	e.bouchon = "serre"
	e.filtre = "neuf" if demande("filtre_huile") else "ancien"
	e.joint = true
	e.bac = "range"
	e.bac_vide = true
	e.verse = capacite
	e.rempli = true
	e.trop = false
	e.jauge = true
	e.remplissage_ouvert = false
	e.entonnoir = false


func pieces_fournies() -> Array:
	return e.pris


func ecrire() -> Dictionary:
	return e.duplicate()


func lire(d: Dictionary) -> void:
	e.merge(d, true)
	if e.fournitures and not d.has("pris"):        # sauvegarde d'avant : huile et filtre ensemble
		e.pris = pieces_prises()
	e.coule = e.bouchon == "retire" and float(e.vidange) < 1.0   # l'écoulement reprend s'il restait de l'huile


# ═══════════ Déroulement ═══════════

func _process(delta: float) -> void:
	if voiture == null or not is_instance_valid(voiture):
		return
	_prendre_fournitures()
	_ecoulement(delta)
	if _jauge_minuterie > 0.0:
		_jauge_minuterie -= delta
		if _jauge_minuterie <= 0.0:
			atelier.jeu.hud.panneau_jauge.visible = false
	_visuels()


## Les pièces neuves de la vidange sont dans l'inventaire : on les pose sur le chariot du travail.
func _prendre_fournitures() -> void:
	if e.fournitures or e.phase != "travail" or atelier.mandataire.is_valid() or atelier.a_ami(ordre):
		return
	var inv := atelier.inventaire
	var ids := pieces_prises().filter(func(id: String) -> bool: return _reste(id) and not (e.pris as Array).has(id))
	if ids.is_empty() or ids.any(func(id: String) -> bool: return inv.trouver("neuve", id) < 0):
		e.fournitures = ids.is_empty()
		return
	for id: String in ids:
		var it := inv.retirer(inv.trouver("neuve", id))
		if str(it.get("src", "")) == "achat":
			ordre.avance = ReglesAtelier.r2(float(ordre.avance) + float(it.get("paye", 0.0)))
	e.pris = (e.pris as Array) + ids
	e.fournitures = true
	Interface.notifier("%s pour la vidange de la %s." % ["Huile neuve et filtre prêts" if ids.size() == 2 else ("Huile neuve prête" if ids[0] == "huile" else "Filtre à huile neuf prêt"), atelier.nom_voiture(ordre)], "info")


## Écoulement de l'huile : le débit baisse au fil de la vidange ; le niveau monte dans le bac.
func _ecoulement(delta: float) -> void:
	if e.coule and e.bac == "pose":
		e.vidange = minf(1.0, float(e.vidange) + delta / TEMPS_VIDANGE)
		if float(e.vidange) >= 1.0:
			e.coule = false
			Interface.notifier("Huile vidangée : %s l récupérés dans le bac." % _l(capacite), "info")


## Verser : appelé à chaque image tant que E est maintenu sur le bouchon de remplissage ouvert.
func verser(dt: float) -> void:
	_verse_actif = true
	e.verse = float(e.verse) + DEBIT_REMPLISSAGE * dt
	if float(e.verse) >= capacite * 0.93 and not e.rempli:
		e.rempli = true
	e.trop = float(e.verse) > capacite * 1.12


func _fin_versement() -> void:
	_verse_actif = false
	var v := float(e.verse)
	if v < capacite * 0.93:
		Interface.notifier("Il en faut encore : %s l au total." % _l(capacite), "info")
	elif v > capacite * 1.12:
		Interface.notifier("Trop d'huile : le niveau dépasse le repère MAXI (aspirez l'excédent à la jauge).", "attention")
	else:
		Interface.notifier("Niveau entre MINI et MAXI : contrôlez à la jauge, puis refermez.", "bien")
	if e.rempli and not ordre.done.has("huile"):
		atelier.avancer_minutes(maxf(4.0, ReglesAtelier.rond(float(Catalogues.piece("huile").mo) * 0.6)))
		poser("huile")


func _peut_verser() -> bool:
	return e.remplissage_ouvert and (float(e.verse) < capacite * 0.93 or _verse_actif)


func _l(v: Variant) -> String:
	return String.num(float(v), 1).replace(".", ",")


func _montrer_jauge(titre: String) -> void:
	var lv := float(e.verse) / capacite
	var verdict := "Niveau bas : complétez." if lv < 0.9 else ("Trop haut : aspirez l'excédent." if lv > 1.1 else "Niveau correct.")
	(atelier.jeu.hud.jauge as JaugeHuile).regler(titre, e.verse, capacite, verdict)
	atelier.jeu.hud.panneau_jauge.visible = true
	_jauge_minuterie = 4.5


# ═══════════ Points d'interaction ═══════════

func _nom(n: String) -> String:
	return "vidange:%s:%s" % [ordre.id, n]


func _point(nom: String, local: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Point_" + nom
	n.position = local
	voiture.carrosserie.suspendu.add_child(n)
	_points[nom] = n
	return n


func _en_travail() -> bool:
	return e.phase == "travail"


func _points_voiture() -> void:
	var c := voiture.carrosserie
	var pv := _point("vidange", c.points.vidange)
	var pf := _point("filtre", c.points.filtre)
	var pr := _point("remplissage", c.points.remplissage)
	var pj := _point("jauge", c.points.jauge)
	var inter := atelier.jeu.interactions
	# ── bouchon de vidange ──
	_i_bouchon = Interactif.creer(_nom("bouchon"), pv, func() -> String:
		return "Dévisser le bouchon de vidange : l'huile s'écoule" if e.bouchon == "serre" else "Revisser le bouchon (joint neuf) et le serrer au couple", func() -> void:
		if e.bouchon == "serre":
			e.bouchon = "retire"
			e.coule = true
			atelier.avancer_minutes(maxf(4.0, ReglesAtelier.rond(float(Catalogues.piece("huile").mo) * 0.4)))
		else:
			e.bouchon = "serre"
			atelier.jeu.bruitages.jouer("clic"), 2.0)
	_i_bouchon.visible = func() -> bool: return _en_travail() and leve() and demande("huile") and not (e.bouchon == "serre" and float(e.vidange) >= 1.0)
	_i_bouchon.raison = func() -> String:
		if e.bouchon == "serre" and e.bac != "pose":
			return "Placez d'abord le bac de vidange sous le carter."
		if e.bouchon == "retire" and e.coule:
			return "Attendez : l'huile s'écoule encore (%d %%)." % int(float(e.vidange) * 100.0)
		return ""
	_i_bouchon.son = "cliquet"
	_i_bouchon.rayon = 0.12
	Outillage.garder(atelier.jeu, _i_bouchon, str(ordre.mdl))
	inter.ajouter(_i_bouchon)
	# ── filtre à huile : dévisser (1,8 s), huiler le joint (0,7 s), visser le neuf (1,3 s) ──
	_i_filtre = Interactif.creer(_nom("filtre"), pf, func() -> String:
		match e.filtre:
			"ancien":
				return "Dévisser l'ancien filtre à huile"
			"depose":
				return "Huiler le joint du filtre neuf" if not e.joint else "Visser le filtre neuf (serrage à la main)"
		return "", _geste_filtre, 1.8)
	_i_filtre.visible = func() -> bool: return _en_travail() and leve() and demande("filtre_huile") and e.filtre != "neuf"
	_i_filtre.raison = func() -> String:
		if e.filtre == "ancien" and e.bac != "pose":
			return "Placez d'abord le bac de vidange sous le carter."
		if e.filtre == "depose" and not e.fournitures:
			return "Il vous faut un filtre neuf : prenez-le à l'étagère."
		return ""
	_i_filtre.son = "cliquet"
	_i_filtre.rayon = 0.14
	Outillage.garder(atelier.jeu, _i_filtre, str(ordre.mdl))
	inter.ajouter(_i_filtre)
	# ── bouchon de remplissage : ouvrir, refermer (capot ouvert, pont baissé) ──
	var capot_ouvert := func() -> bool: return int(ordre.st.capot) == 1
	var i_remp := Interactif.creer(_nom("remplissage"), pr, func() -> String:
		return "Refermer le bouchon de remplissage" if e.remplissage_ouvert else "Ouvrir le bouchon de remplissage d'huile", func() -> void:
		e.remplissage_ouvert = not e.remplissage_ouvert)
	i_remp.visible = func() -> bool: return _en_travail() and demande("huile") and capot_ouvert.call() and pont_bas() and not _peut_verser() and not e.entonnoir
	i_remp.raison = func() -> String:
		if not e.remplissage_ouvert:
			if e.bouchon != "serre":
				return "Remontez et serrez d'abord le bouchon de vidange."
			if e.filtre == "depose" or _reste("filtre_huile"):
				return "Remontez d'abord le filtre à huile."
			if float(e.vidange) < 1.0:
				return "Vidangez d'abord l'ancienne huile."
		return ""
	i_remp.son = "vis"
	i_remp.maintien = 0.5
	i_remp.rayon = 0.1
	inter.ajouter(i_remp)
	# ── verser l'huile neuve : maintenir E, la jauge monte en direct ──
	var i_verser := Interactif.creer(_nom("verser"), pr, func() -> String:
		return "Verser l'huile neuve %s (%s l / %s l)" % [Catalogues.voiture(str(ordre.mdl)).get("eng", {}).get("visc", "5W-30"), _l(e.verse), _l(capacite)], verser)
	i_verser.continu = true
	i_verser.visible = func() -> bool: return _en_travail() and capot_ouvert.call() and pont_bas() and _peut_verser() and e.entonnoir
	i_verser.raison = func() -> String: return "" if e.fournitures else "Il vous faut de l'huile neuve : prenez-la à l'étagère."
	i_verser.relache = _fin_versement
	i_verser.progression = func() -> float: return clampf(float(e.verse) / capacite, 0.0, 1.0)
	i_verser.son = "verse"
	i_verser.rayon = 0.1
	Outillage.garder(atelier.jeu, i_verser, str(ordre.mdl))
	inter.ajouter(i_verser)
	# ── entonnoir : posé dans l'orifice pour verser, retiré avant de refermer (js/46) ──
	var i_ent := Interactif.creer(_nom("entonnoir"), pr, func() -> String:
		return "Retirer l'entonnoir" if e.entonnoir else "Placer l'entonnoir dans l'orifice de remplissage", func() -> void:
		e.entonnoir = not e.entonnoir, 0.4)
	i_ent.visible = func() -> bool: return _en_travail() and capot_ouvert.call() and pont_bas() and (e.entonnoir != _peut_verser()) and (e.remplissage_ouvert or e.entonnoir)
	i_ent.son = "vis"
	i_ent.rayon = 0.1
	Outillage.garder(atelier.jeu, i_ent, str(ordre.mdl))
	inter.ajouter(i_ent)
	# ── jauge ──
	var i_jauge := Interactif.creer(_nom("jauge"), pj, func() -> String:
		return "Aspirer l'excédent d'huile" if e.trop and e.jauge else "Retirer et lire la jauge à huile", func() -> void:
		if e.trop and e.jauge:
			e.verse = capacite
			e.trop = false
			Interface.notifier("Excédent aspiré : le niveau est au repère MAXI.", "bien")
		else:
			e.jauge = true
			_montrer_jauge("Contrôle à la jauge"))
	i_jauge.visible = func() -> bool: return _en_travail() and capot_ouvert.call() and e.rempli and pont_bas()
	i_jauge.rayon = 0.1
	inter.ajouter(i_jauge)


func _geste_filtre() -> void:
	if e.filtre == "ancien":
		e.filtre = "depose"
		atelier.avancer_minutes(maxf(4.0, ReglesAtelier.rond(float(Catalogues.piece("filtre_huile").mo) * 0.4)))
		atelier.deposer_usagee(ordre, "filtre_huile")
	elif not e.joint:
		e.joint = true
	else:
		e.filtre = "neuf"
		atelier.avancer_minutes(maxf(4.0, ReglesAtelier.rond(float(Catalogues.piece("filtre_huile").mo) * 0.6)))
		poser("filtre_huile")


## Le bac de vidange : le prendre au rangement, le poser sous le carter, le retirer et le vider.
func _interactions_fixes() -> void:
	var g := atelier.garage_de(ordre)
	var inter := atelier.jeu.interactions
	if g.rangement_bac:
		var i_prendre := Interactif.creer(_nom("bac_prendre"), g.rangement_bac, func() -> String:
			return "Prendre le bac de vidange" + (" (%s)" % atelier.nom_voiture(ordre) if atelier.ordres.size() > 1 else ""), func() -> void:
			e.bac = "main")
		i_prendre.decalage = Vector3(0, 0.15, 0)
		i_prendre.visible = func() -> bool: return _en_travail() and _mon_tour()
		i_prendre.rayon = 0.35
		inter.ajouter(i_prendre)
	_sous_carter = Node3D.new()
	_sous_carter.name = "SousCarter"
	add_child(_sous_carter)
	var i_bac := Interactif.creer(_nom("bac_poser"), _sous_carter, func() -> String:
		return "Placer le bac sous le carter" if e.bac == "main" else "Retirer le bac et le vider dans le fût d'huile usagée", func() -> void:
		if e.bac == "main":
			e.bac = "pose"
		else:
			e.bac = "range"
			e.bac_vide = true
			if float(e.vidange) > 0.0:
				Interface.notifier("%s l d'huile usagée versés dans le fût." % _l(capacite), "info"), 0.0)
	i_bac.visible = func() -> bool: return _en_travail() and leve() and (e.bac == "main" or e.bac == "pose")
	i_bac.raison = func() -> String:
		if e.bac == "pose" and e.bouchon != "serre":
			return "Le bouchon est ouvert : l'huile coulerait par terre."
		if e.bac == "pose" and e.filtre == "depose":
			return "Remontez d'abord le filtre (il goutte encore)."
		if e.bac == "pose" and _reste("huile") and float(e.vidange) < 1.0:
			return "Videz d'abord l'ancienne huile."
		if e.bac == "pose" and _reste("filtre_huile"):
			return "Changez d'abord le filtre à huile."
		return ""
	i_bac.rayon = 0.4
	i_bac.portee = 3.2
	inter.ajouter(i_bac)


## Points de la vidange (tests, captures) : vidange, filtre, remplissage, jauge, sous_carter.
func point(nom: String) -> Node3D:
	return _sous_carter if nom == "sous_carter" else _points.get(nom)


# ═══════════ Visuels : bac, écoulement, filtre ═══════════

func _construire_bac() -> void:
	bac = Node3D.new()
	bac.name = "BacVidange"
	add_child(bac)
	var bleu := Outils3D.materiau(Color(0.12, 0.3, 0.62), 0.5)
	Outils3D.boite(bac, Vector3(0.6, 0.012, 0.45), Vector3(0, 0.006, 0), bleu)
	for c: Array in [[Vector3(0.6, 0.12, 0.012), Vector3(0, 0.06, 0.22)], [Vector3(0.6, 0.12, 0.012), Vector3(0, 0.06, -0.22)],
			[Vector3(0.012, 0.12, 0.45), Vector3(0.3, 0.06, 0)], [Vector3(0.012, 0.12, 0.45), Vector3(-0.3, 0.06, 0)]]:
		Outils3D.boite(bac, c[0], c[1], bleu)
	_niveau_bac = Outils3D.boite(bac, Vector3(0.57, 0.01, 0.42), Vector3(0, 0.015, 0), Outils3D.materiau(Color(0.12, 0.08, 0.03), 0.15, 0.3))
	_niveau_bac.visible = false


func _construire_entonnoir() -> void:
	_entonnoir = Node3D.new()
	_entonnoir.name = "Entonnoir"
	var c := voiture.carrosserie
	c.suspendu.add_child(_entonnoir)
	_entonnoir.position = c.suspendu.to_local(c.to_global(c.points.remplissage))
	var jaune := Outils3D.materiau(Color(0.91, 0.72, 0.13), 0.55)
	var cone := Outils3D.cylindre(_entonnoir, 0.064, 0.1, Vector3(0, 0.075, 0), jaune, 22)
	(cone.mesh as CylinderMesh).bottom_radius = 0.013
	Outils3D.cylindre(_entonnoir, 0.066, 0.008, Vector3(0, 0.126, 0), jaune, 22)
	Outils3D.cylindre(_entonnoir, 0.058, 0.002, Vector3(0, 0.1305, 0), Outils3D.materiau(Color(0.08, 0.07, 0.05), 0.9), 22)
	Outils3D.cylindre(_entonnoir, 0.011, 0.05, Vector3(0, 0.01, 0), jaune, 12)
	_entonnoir.visible = false


func _construire_ecoulement() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.13, 0.03)   # huile usagée : brun foncé, brillante
	m.roughness = 0.05
	m.metallic = 0.2
	m.emission_enabled = true
	m.emission = Color(0.25, 0.14, 0.03)
	m.emission_energy_multiplier = 0.25
	_jet = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 0.8
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	_jet.mesh = cyl
	_jet.material_override = m
	_jet.visible = false
	add_child(_jet)
	_gouttes = CPUParticles3D.new()
	_gouttes.emitting = false
	_gouttes.amount = 24
	_gouttes.lifetime = 0.35
	_gouttes.direction = Vector3.UP
	_gouttes.spread = 60.0
	_gouttes.initial_velocity_min = 0.4
	_gouttes.initial_velocity_max = 1.0
	_gouttes.gravity = Vector3(0, -9.8, 0)
	_gouttes.scale_amount_min = 0.6
	_gouttes.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.008
	sm.height = 0.016
	sm.radial_segments = 6
	sm.rings = 3
	_gouttes.mesh = sm
	_gouttes.material_override = m
	add_child(_gouttes)


func _visuels() -> void:
	# durées de maintien selon le geste (dévisser 1,8 s ; huiler 0,7 s ; visser 1,3 s ; bouchon 2 s / 1,6 s)
	_i_filtre.maintien = 1.8 if e.filtre == "ancien" else (0.7 if not e.joint else 1.3)
	_i_filtre.son = "cliquet" if e.filtre == "ancien" else ("verse" if not e.joint else "vis")
	_i_bouchon.maintien = 2.0 if e.bouchon == "serre" else 1.6
	var c := voiture.carrosserie
	c.bouchon_vidange.visible = e.bouchon == "serre"
	c.filtre_ancien.visible = e.filtre == "ancien"
	c.filtre_neuf.visible = e.filtre == "neuf"
	c.bouchon_remplissage.visible = not e.remplissage_ouvert
	_entonnoir.visible = bool(e.entonnoir)
	# le point « sous le carter » est au sol, à l'aplomb du bouchon
	var p := (_points["vidange"] as Node3D).global_position
	_sous_carter.global_position = Vector3(p.x, 0.12, p.z)
	var g := atelier.garage_de(ordre)
	if e.bac == "pose":
		bac.visible = true
		bac.global_position = Vector3(_sous_carter.global_position.x - 0.1, 0.0, _sous_carter.global_position.z)
		bac.rotation.y = voiture.physique.ry
	elif e.bac == "range" and g.rangement_bac:
		bac.visible = true
		bac.global_position = g.rangement_bac.global_position + Vector3(0, 0.03 * _rang(), 0)
		bac.rotation.y = 0.0
	else:
		bac.visible = false
	var plein := float(e.vidange) if (e.bac == "pose" or not e.bac_vide) else 0.0
	_niveau_bac.visible = plein > 0.01 and bac.visible and not e.bac_vide
	_niveau_bac.position.y = 0.015 + plein * 0.07
	# jet d'huile : du bouchon au bac, de plus en plus fin
	var debit := pow(1.0 - float(e.vidange), 0.6) if (e.coule and e.bac == "pose") else 0.0
	_jet.visible = debit > 0.02
	_gouttes.emitting = _jet.visible
	if _jet.visible:
		var haut := p + Vector3(0, -0.02, 0)
		var bas := Vector3(haut.x, 0.02 + float(e.vidange) * 0.07, haut.z)
		var h := haut.y - bas.y
		var r := (0.005 + 0.011 * debit) * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.03))
		_jet.global_position = (haut + bas) * 0.5
		_jet.scale = Vector3(r, h, r)
		_gouttes.global_position = bas
	# la jauge s'affiche pendant le remplissage
	if _verse_actif:
		(atelier.jeu.hud.jauge as JaugeHuile).regler("Remplissage", e.verse, capacite, "Repère MAXI : relâchez E" if float(e.verse) >= capacite * 0.98 else "")
		atelier.jeu.hud.panneau_jauge.visible = true
		_jauge_minuterie = 1.5
