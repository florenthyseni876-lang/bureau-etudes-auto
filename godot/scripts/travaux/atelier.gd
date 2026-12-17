class_name Atelier
extends Node3D
## La boucle de travail du Garage du Coin : un client arrive en voiture pour une VIDANGE, se présente au comptoir ;
## le joueur accepte, monte la voiture sur le pont, fait les gestes (comme js/46-meca-gestes.js, buildVidange), rend la
## voiture dans la cour et encaisse sa part (js/41 et js/42 : vidange = huile 35 € + filtre 12 €, 35 min de main-d'œuvre
## à 62 €/h ; mécanicien du Garage du Coin : 55 % de la main-d'œuvre, pourboire de 10 % pour un travail parfait).
##
## Gestes de la vidange (ordre libre quand c'est possible, sinon l'action dit ce qui manque) :
##   fournitures à l'étagère · bac sous le carter · dévisser le bouchon (l'huile coule ≈ 9 s) · déposer l'ancien filtre ·
##   huiler le joint et visser le filtre neuf · revisser le bouchon au couple · retirer et vider le bac · baisser le pont ·
##   ouvrir le capot et le bouchon de remplissage · verser l'huile (maintenir E, 0,55 l/s, repères MINI/MAXI) ·
##   contrôler à la jauge · refermer · ramener la voiture dans la cour · rendre la voiture au comptoir.

signal travail_rendu(resume: Dictionary)

const TEMPS_VIDANGE := 9.0         ## secondes d'écoulement (DRAIN_T de la version web)
const DEBIT_REMPLISSAGE := 0.55    ## l/s
const PRIX_HUILE := 35.0
const PRIX_FILTRE := 12.0
const MAIN_OEUVRE_MIN := 35.0      ## 25 min (huile) + 10 min (filtre)
const TAUX_HORAIRE := 62.0         ## Garage du Coin
const PART_MECANICIEN := 0.55
const ATTENTE_PROCHAIN_CLIENT := 40.0
const NOMS := ["M. Lefèvre", "Mme Garnier", "M. Petit", "Mme Roussel", "M. Morel", "Mme Fontaine", "M. Chevalier", "Mme Girard"]
const COULEURS := [Color(0.75, 0.75, 0.73), Color(0.55, 0.08, 0.1), Color(0.15, 0.17, 0.2), Color(0.85, 0.55, 0.15), Color(0.3, 0.45, 0.3)]

var jeu: Jeu
var client: Personnage
var voiture_client: Voiture
var conducteur: ConducteurAuto
var nom_client := ""
## État complet du travail (enregistré tel quel dans la sauvegarde).
var e := {}
var prochain_client := 6.0           ## secondes avant l'arrivée du prochain client
var capacite := 4.0                  ## litres d'huile du moteur

# visuels de l'atelier
var bac: Node3D
var _niveau_bac: MeshInstance3D
var _jet: MeshInstance3D
var _gouttes: CPUParticles3D
var _points := {}                    ## nom → Node3D (points d'interaction sur la voiture du client)
var _jauge_minuterie := 0.0
var _rendu_panneau: PanelContainer
var _rng := RandomNumberGenerator.new()
var _sous_carter: Node3D             ## point au sol sous le bouchon de vidange (où l'on pose le bac)
var _maj_gestes: Callable            ## ajuste les durées de maintien selon l'étape (dévisser, huiler, visser…)
var _i_remplissage: Interactif       ## l'action « verser l'huile »
var _verse_actif := false            ## E est tenu sur « verser »


static func etat_neuf() -> Dictionary:
	return {
		"phase": "aucun",            # aucun, arrivee, accueil (attend au comptoir), travail, depart
		"fournitures": false, "bac": "range",      # range, main, pose
		"bouchon": "serre", "vidange": 0.0, "coule": false,
		"filtre": "ancien", "joint": false,         # ancien, depose, neuf
		"bac_vide": false, "capot": false, "remplissage_ouvert": false,
		"verse": 0.0, "rempli": false, "trop": false, "jauge": false,
		"debut": 0.0,
	}


func _ready() -> void:
	_rng.randomize()
	e = etat_neuf()
	_construire_bac()
	_construire_ecoulement()
	_interactions()
	jeu.garage.pont.bloqueurs_baisser.append(func() -> String:
		if e.bac == "pose":
			return "Retirez d'abord le bac de vidange de sous la voiture."
		if e.phase == "travail" and e.bouchon != "serre" and _voiture_sur_pont():
			return "Le bouchon de vidange n'est pas remonté."
		if e.phase == "travail" and e.filtre != "neuf" and e.filtre != "ancien" and _voiture_sur_pont():
			return "Le filtre à huile n'est pas remonté."
		return "")
	Etat.avant_sauvegarde.connect(_sauver)
	Etat.apres_chargement.connect(_charger)


# ═══════════ Client : arrivée, comptoir, départ ═══════════

func _process(delta: float) -> void:
	if e.phase == "aucun":
		prochain_client -= delta
		if prochain_client <= 0.0:
			faire_venir_client()
	_ecoulement(delta)
	if _jauge_minuterie > 0.0:
		_jauge_minuterie -= delta
		if _jauge_minuterie <= 0.0:
			jeu.hud.panneau_jauge.visible = false
	_visuels()
	jeu.hud.regler_fiche(fiche_texte())


## Un client arrive par la rue principale (voie de droite, depuis l'ouest) et se gare dans la cour du garage.
func faire_venir_client(instantane: bool = false) -> void:
	e = etat_neuf()
	e.phase = "arrivee"
	nom_client = NOMS[_rng.randi() % NOMS.size()]
	var couleur: Color = COULEURS[_rng.randi() % COULEURS.size()]
	var garee := Vector3(31.5, 0, -12.6)
	# il arrive de l'est par la voie nord (sens ouest), puis tourne à droite dans la cour
	voiture_client = jeu.ajouter_voiture(couleur, Vector3(95.0, 0, -Ville.VOIE), -PI * 0.5)
	voiture_client.name = "VoitureClient"
	voiture_client.nom_affiche = "voiture de %s" % nom_client
	voiture_client.verrouillee = true
	_points_voiture()
	if instantane:
		voiture_client.placer(garee, PI)
		_client_descend()
		return
	conducteur = ConducteurAuto.new()
	conducteur.name = "ConducteurClient"
	add_child(conducteur)
	var chemin: Array[Vector3] = [Vector3(44.0, 0, -Ville.VOIE), Vector3(36.0, 0, -3.2), Vector3(32.2, 0, -7.5), garee]
	conducteur.demarrer(voiture_client, chemin, PI)
	conducteur.termine.connect(_client_descend, CONNECT_ONE_SHOT)
	Etat.message.emit("Un client arrive au garage (par l'est).", "info")


func _client_descend() -> void:
	if conducteur:
		conducteur.queue_free()
		conducteur = null
	client = Personnage.new()
	client.name = "Client"
	client.construire(Color(0.2 + _rng.randf() * 0.5, 0.25 + _rng.randf() * 0.3, 0.35 + _rng.randf() * 0.4), Color(0.15, 0.17, 0.22))
	add_child(client)
	var b := voiture_client.global_transform.basis
	client.global_position = voiture_client.global_position + b.x * 1.3
	var g := jeu.garage
	client.aller([Vector3(31.0, 0, -15.0), Vector3(36.0, 0, -18.4), g.place_client], g.comptoir.global_position)
	e.phase = "accueil"


## Le joueur accepte le travail au comptoir.
func accepter() -> void:
	e.phase = "travail"
	e.debut = Etat.minute + Etat.jour * 1440.0
	voiture_client.verrouillee = false
	jeu.bruitages.jouer("fait")
	Etat.message.emit("%s vous confie sa voiture pour une vidange. Montez-la sur le pont." % nom_client, "info")
	# le client patiente près de la vitrine
	client.aller([Vector3(38.5, 0, -17.2)], Vector3(31.0, 1.0, -12.0))


## Ce qui manque encore avant de pouvoir rendre la voiture (vide si tout est fait).
func manque() -> String:
	if not e.fournitures:
		return "Prenez le filtre neuf et l'huile à l'étagère."
	if e.vidange < 1.0:
		return "Vidangez l'ancienne huile (bouchon sous le carter, pont levé)."
	if e.filtre != "neuf":
		return "Remplacez le filtre à huile."
	if e.bouchon != "serre":
		return "Remontez le bouchon de vidange."
	if e.bac == "pose":
		return "Retirez le bac de vidange."
	if not e.rempli:
		return "Remplissez le moteur d'huile neuve."
	if e.remplissage_ouvert:
		return "Refermez le bouchon de remplissage."
	if e.capot:
		return "Fermez le capot."
	if jeu.garage.pont.hauteur > 0.0:
		return "Baissez le pont."
	if not Ville.COUR.has_point(Vector2(voiture_client.global_position.x, voiture_client.global_position.z)):
		return "Ramenez la voiture dans la cour du garage."
	if voiture_client.pilote:
		return "Descendez de la voiture du client."
	return ""


## Rend la voiture : note, facture, paie du joueur.
func rendre() -> Dictionary:
	var pieces := PRIX_HUILE + PRIX_FILTRE
	var main_oeuvre := snappedf(MAIN_OEUVRE_MIN / 60.0 * TAUX_HORAIRE, 0.01)
	var facture := pieces + main_oeuvre
	var note := 5
	var remarques: Array[String] = []
	if not e.jauge:
		note -= 1
		remarques.append("niveau non contrôlé à la jauge")
	if e.trop:
		note -= 2
		remarques.append("trop d'huile dans le moteur")
	elif float(e.verse) < capacite * 0.93:
		note -= 2
		remarques.append("niveau d'huile trop bas")
	var part := float(roundi(main_oeuvre * PART_MECANICIEN))
	var pourboire := float(maxi(2, roundi(part * 0.1))) if note == 5 else 0.0
	var resume := {
		"client": nom_client, "facture": facture, "pieces": pieces, "main_oeuvre": main_oeuvre,
		"part": part, "pourboire": pourboire, "note": note, "remarques": remarques,
	}
	Etat.gagner(part + pourboire)
	Etat.stats.vidanges = int(Etat.stats.vidanges) + 1
	jeu.bruitages.jouer("caisse")
	_afficher_facture(resume)
	# le client repart avec sa voiture
	e.phase = "depart"
	voiture_client.verrouillee = true
	client.aller([Vector3(36.0, 0, -18.4), Vector3(31.0, 0, -15.0), voiture_client.global_position + voiture_client.global_transform.basis.x * 1.2], voiture_client.global_position)
	client.arrive.connect(_client_repart, CONNECT_ONE_SHOT)
	travail_rendu.emit(resume)
	Etat.sauvegarder()
	return resume


func _client_repart() -> void:
	if client:
		client.queue_free()
		client = null
	conducteur = ConducteurAuto.new()
	conducteur.name = "ConducteurClient"
	add_child(conducteur)
	var p := voiture_client.global_position
	var chemin: Array[Vector3] = [p + Vector3(0, 0, 4.0), Vector3(p.x + 4.0, 0, -3.0), Vector3(p.x + 14.0, 0, Ville.VOIE), Vector3(155.0, 0, Ville.VOIE)]
	conducteur.vitesse_finale = 30.0
	conducteur.demarrer(voiture_client, chemin)
	conducteur.termine.connect(_fin_client, CONNECT_ONE_SHOT)


func _fin_client() -> void:
	if conducteur:
		conducteur.queue_free()
		conducteur = null
	jeu.retirer_voiture(voiture_client)
	voiture_client = null
	_points.clear()
	jeu.interactions.retirer_par_nom("voiture:")
	e = etat_neuf()
	prochain_client = ATTENTE_PROCHAIN_CLIENT


# ═══════════ Points d'interaction sur la voiture du client ═══════════

func _point(nom: String, local: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Point_" + nom
	n.position = local
	voiture_client.carrosserie.suspendu.add_child(n)
	_points[nom] = n
	return n


func _voiture_sur_pont() -> bool:
	return voiture_client != null and jeu.garage.pont.voiture == voiture_client


func _leve() -> bool:
	return _voiture_sur_pont() and jeu.garage.pont.hauteur > PontElevateur.HAUT - 0.05


func _pont_bas() -> bool:
	return jeu.garage.pont.hauteur <= 0.0


func _points_voiture() -> void:
	var c := voiture_client.carrosserie
	var pv := _point("vidange", c.points.vidange)
	var pf := _point("filtre", c.points.filtre)
	var pc := _point("capot", c.points.capot)
	var pr := _point("remplissage", c.points.remplissage)
	var pj := _point("jauge", c.points.jauge)
	var inter := jeu.interactions
	var en_travail := func() -> bool: return e.phase == "travail"
	# ── bouchon de vidange ──
	var i_bouchon := Interactif.creer("voiture:bouchon", pv, func() -> String:
		return "Dévisser le bouchon de vidange : l'huile s'écoule" if e.bouchon == "serre" else "Revisser le bouchon (joint neuf) et le serrer au couple", func() -> void:
		if e.bouchon == "serre":
			e.bouchon = "retire"
			e.coule = true
		else:
			e.bouchon = "serre"
			jeu.bruitages.jouer("clic"), 2.0)
	i_bouchon.visible = func() -> bool: return en_travail.call() and _leve() and not (e.bouchon == "serre" and e.vidange >= 1.0)
	i_bouchon.raison = func() -> String:
		if e.bouchon == "serre" and e.bac != "pose":
			return "Placez d'abord le bac de vidange sous le carter."
		if e.bouchon == "retire" and e.coule:
			return "Attendez : l'huile s'écoule encore (%d %%)." % int(e.vidange * 100.0)
		return ""
	i_bouchon.son = "cliquet"
	i_bouchon.rayon = 0.12
	inter.ajouter(i_bouchon)
	# ── filtre à huile ──
	var i_filtre := Interactif.creer("voiture:filtre", pf, func() -> String:
		match e.filtre:
			"ancien":
				return "Dévisser l'ancien filtre à huile"
			"depose":
				return "Huiler le joint du filtre neuf" if not e.joint else "Visser le filtre neuf (serrage à la main)"
		return "", func() -> void:
		if e.filtre == "ancien":
			e.filtre = "depose"
		elif not e.joint:
			e.joint = true
		else:
			e.filtre = "neuf", 1.8)
	i_filtre.visible = func() -> bool: return en_travail.call() and _leve() and e.filtre != "neuf"
	i_filtre.raison = func() -> String:
		if e.filtre == "ancien" and e.bac != "pose":
			return "Placez d'abord le bac de vidange sous le carter."
		if e.filtre == "depose" and not e.fournitures:
			return "Prenez d'abord un filtre neuf à l'étagère."
		return ""
	i_filtre.son = "cliquet"
	i_filtre.rayon = 0.14
	inter.ajouter(i_filtre)
	# durée variable selon le geste (dévisser 1,8 s ; huiler 0,7 s ; visser 1,3 s)
	var maj_filtre := func() -> void:
		i_filtre.maintien = 1.8 if e.filtre == "ancien" else (0.7 if not e.joint else 1.3)
		i_filtre.son = "cliquet" if e.filtre == "ancien" else ("verse" if not e.joint else "vis")
		i_bouchon.maintien = 2.0 if e.bouchon == "serre" else 1.6
	_maj_gestes = maj_filtre
	# ── capot ──
	var i_capot := Interactif.creer("voiture:capot", pc, func() -> String:
		return "Fermer le capot" if e.capot else "Ouvrir le capot", func() -> void:
		e.capot = not e.capot)
	i_capot.visible = func() -> bool: return en_travail.call() and _pont_bas() and not voiture_client.pilote
	i_capot.raison = func() -> String:
		return "Refermez d'abord le bouchon de remplissage." if e.capot and e.remplissage_ouvert else ""
	i_capot.rayon = 0.4
	inter.ajouter(i_capot)
	# ── bouchon de remplissage : ouvrir, refermer ──
	var i_remp := Interactif.creer("voiture:remplissage", pr, func() -> String:
		return "Refermer le bouchon de remplissage" if e.remplissage_ouvert else "Ouvrir le bouchon de remplissage d'huile", func() -> void:
		e.remplissage_ouvert = not e.remplissage_ouvert)
	i_remp.visible = func() -> bool: return en_travail.call() and e.capot and _pont_bas() and not _peut_verser()
	i_remp.raison = func() -> String:
		if not e.remplissage_ouvert:
			if e.bouchon != "serre":
				return "Remontez et serrez d'abord le bouchon de vidange."
			if e.filtre != "neuf":
				return "Remontez d'abord le filtre à huile."
			if float(e.vidange) < 1.0:
				return "Vidangez d'abord l'ancienne huile."
		return ""
	i_remp.son = "vis"
	i_remp.maintien = 0.5
	i_remp.rayon = 0.1
	inter.ajouter(i_remp)
	# ── verser l'huile neuve : maintenir E, la jauge monte en direct ──
	var i_verser := Interactif.creer("voiture:verser", pr, func() -> String:
		return "Verser l'huile neuve 5W-30 (%s l / %s l)" % [_l(e.verse), _l(capacite)], verser)
	i_verser.continu = true
	i_verser.visible = func() -> bool: return en_travail.call() and e.capot and _pont_bas() and _peut_verser()
	i_verser.raison = func() -> String: return "" if e.fournitures else "Prenez d'abord l'huile neuve à l'étagère."
	i_verser.relache = _fin_versement
	i_verser.progression = func() -> float: return clampf(float(e.verse) / capacite, 0.0, 1.0)
	i_verser.son = "verse"
	i_verser.rayon = 0.1
	inter.ajouter(i_verser)
	_i_remplissage = i_verser
	# ── jauge ──
	var i_jauge := Interactif.creer("voiture:jauge", pj, func() -> String:
		return "Aspirer l'excédent d'huile" if e.trop and e.jauge else "Retirer et lire la jauge à huile", func() -> void:
		if e.trop and e.jauge:
			e.verse = capacite
			e.trop = false
			Etat.message.emit("Excédent aspiré : le niveau est au repère MAXI.", "bien")
		else:
			e.jauge = true
			_montrer_jauge("Contrôle à la jauge"))
	i_jauge.visible = func() -> bool: return en_travail.call() and e.capot and e.rempli and _pont_bas()
	i_jauge.rayon = 0.1
	inter.ajouter(i_jauge)


## On peut verser tant que le niveau n'a pas atteint le repère MINI, ou tant qu'on tient E (on vise alors le MAXI).
func _peut_verser() -> bool:
	return e.remplissage_ouvert and (float(e.verse) < capacite * 0.93 or _verse_actif)


func _fin_versement() -> void:
	_verse_actif = false
	var v := float(e.verse)
	if v < capacite * 0.93:
		Etat.message.emit("Il en faut encore : %s l au total." % _l(capacite), "info")
	elif v > capacite * 1.12:
		Etat.message.emit("Trop d'huile : le niveau dépasse le repère MAXI (aspirez l'excédent à la jauge).", "attention")
	else:
		Etat.message.emit("Niveau entre MINI et MAXI : contrôlez à la jauge, puis refermez.", "bien")


func _l(v: float) -> String:
	return String.num(v, 1).replace(".", ",")


func _montrer_jauge(titre: String) -> void:
	var lv := float(e.verse) / capacite
	var verdict := "Niveau bas : complétez." if lv < 0.9 else ("Trop haut : aspirez l'excédent." if lv > 1.1 else "Niveau correct.")
	(jeu.hud.jauge as JaugeHuile).regler(titre, e.verse, capacite, verdict)
	jeu.hud.panneau_jauge.visible = true
	_jauge_minuterie = 4.5


# ═══════════ Interactions fixes : comptoir, étagère, bac ═══════════

func _interactions() -> void:
	var g := jeu.garage
	var inter := jeu.interactions
	var i_comptoir := Interactif.creer("comptoir", g.comptoir, func() -> String:
		match e.phase:
			"accueil":
				return "Accueillir %s : vidange et filtre (devis %s)" % [nom_client, Etat.euros(PRIX_HUILE + PRIX_FILTRE + MAIN_OEUVRE_MIN / 60.0 * TAUX_HORAIRE)]
			"travail":
				return "Rendre la voiture à %s et encaisser" % nom_client
			"arrivee":
				return "Comptoir : un client arrive…"
		return "Comptoir : pas de client pour le moment", func() -> void:
		if e.phase == "accueil":
			accepter()
		elif e.phase == "travail":
			rendre())
	i_comptoir.raison = func() -> String:
		match e.phase:
			"accueil":
				return "" if client and not client.en_marche() else "Le client arrive au comptoir…"
			"travail":
				return manque()
		return "Revenez plus tard."
	i_comptoir.rayon = 0.6
	i_comptoir.portee = 3.0
	inter.ajouter(i_comptoir)
	var i_etagere := Interactif.creer("etagere", g.etagere, "Prendre un filtre à huile neuf et 4 l d'huile 5W-30", func() -> void:
		e.fournitures = true)
	i_etagere.visible = func() -> bool: return e.phase == "travail" and not e.fournitures
	i_etagere.rayon = 0.7
	inter.ajouter(i_etagere)
	# bac de vidange : le prendre au rangement, le poser sous le carter, le retirer et le vider
	var i_prendre := Interactif.creer("bac:prendre", g.rangement_bac, "Prendre le bac de vidange", func() -> void:
		e.bac = "main")
	i_prendre.decalage = Vector3(0, 0.15, 0)
	i_prendre.visible = func() -> bool: return e.phase == "travail" and e.bac == "range" and not e.bac_vide
	i_prendre.rayon = 0.35
	inter.ajouter(i_prendre)
	var sous_carter := Node3D.new()
	sous_carter.name = "SousCarter"
	add_child(sous_carter)
	_sous_carter = sous_carter
	var i_bac := Interactif.creer("bac:poser", sous_carter, func() -> String:
		return "Placer le bac sous le carter" if e.bac == "main" else "Retirer le bac et le vider dans le fût d'huile usagée", func() -> void:
		if e.bac == "main":
			e.bac = "pose"
		else:
			e.bac = "range"
			e.bac_vide = true
			Etat.message.emit("%s l d'huile usagée versés dans le fût." % _l(capacite), "info"), 0.0)
	i_bac.visible = func() -> bool: return e.phase == "travail" and _leve() and (e.bac == "main" or e.bac == "pose")
	i_bac.raison = func() -> String:
		if e.bac == "pose" and e.bouchon != "serre":
			return "Le bouchon est ouvert : l'huile coulerait par terre."
		if e.bac == "pose" and e.filtre == "depose":
			return "Remontez d'abord le filtre (il goutte encore)."
		if e.bac == "pose" and e.vidange < 1.0:
			return "Videz d'abord l'ancienne huile."
		return ""
	i_bac.rayon = 0.4
	i_bac.portee = 3.2
	inter.ajouter(i_bac)


# ═══════════ Visuels : bac, écoulement, filtre, capot ═══════════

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


## Écoulement de l'huile : le débit baisse au fil de la vidange ; le niveau monte dans le bac.
func _ecoulement(delta: float) -> void:
	if e.coule and e.bac == "pose":
		e.vidange = minf(1.0, float(e.vidange) + delta / TEMPS_VIDANGE)
		if e.vidange >= 1.0:
			e.coule = false
			Etat.message.emit("Huile vidangée : %s l récupérés dans le bac." % _l(capacite), "info")


func _visuels() -> void:
	if _maj_gestes.is_valid():
		_maj_gestes.call()
	var v := voiture_client
	var c := v.carrosserie if v else null
	if c:
		c.bouchon_vidange.visible = e.bouchon == "serre"
		c.filtre_ancien.visible = e.filtre == "ancien"
		c.filtre_neuf.visible = e.filtre == "neuf"
		c.bouchon_remplissage.visible = not e.remplissage_ouvert
		var ouverture := move_toward(c.capot.rotation.x / -deg_to_rad(Carrosserie.OUVERTURE_CAPOT), 1.0 if e.capot else 0.0, get_process_delta_time() * 1.8)
		c.regler_capot(ouverture)
		# le point « sous le carter » est au sol, à l'aplomb du bouchon
		var p := (_points["vidange"] as Node3D).global_position
		_sous_carter.global_position = Vector3(p.x, 0.12, p.z)
	# bac : au rangement, sous la voiture, ou « en main » (caché)
	if e.bac == "pose" and c:
		bac.visible = true
		bac.global_position = Vector3(_sous_carter.global_position.x - 0.1, 0.0, _sous_carter.global_position.z)
		bac.rotation.y = v.physique.ry
	elif e.bac == "range":
		bac.visible = true
		bac.global_position = jeu.garage.rangement_bac.global_position
		bac.rotation.y = 0.0
	else:
		bac.visible = false
	var plein := float(e.vidange) if (e.bac == "pose" or not e.bac_vide) else 0.0
	_niveau_bac.visible = plein > 0.01 and bac.visible and not e.bac_vide
	_niveau_bac.position.y = 0.015 + plein * 0.07
	# jet d'huile : du bouchon au bac, de plus en plus fin
	var debit := pow(1.0 - float(e.vidange), 0.6) if (e.coule and e.bac == "pose") else 0.0
	_jet.visible = debit > 0.02 and c != null
	_gouttes.emitting = _jet.visible
	if _jet.visible:
		var haut := (_points["vidange"] as Node3D).global_position + Vector3(0, -0.02, 0)
		var bas := Vector3(haut.x, 0.02 + float(e.vidange) * 0.07, haut.z)
		var h := haut.y - bas.y
		var r := (0.005 + 0.011 * debit) * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.03))
		_jet.global_position = (haut + bas) * 0.5
		_jet.scale = Vector3(r, h, r)
		_gouttes.global_position = bas
	# la jauge s'affiche pendant le remplissage
	var verse_en_cours := _verse_actif
	if verse_en_cours:
		(jeu.hud.jauge as JaugeHuile).regler("Remplissage", e.verse, capacite, "Repère MAXI : relâchez E" if float(e.verse) >= capacite * 0.98 else "")
		jeu.hud.panneau_jauge.visible = true
		_jauge_minuterie = 1.5


## Verser : appelé à chaque image tant que E est maintenu sur le bouchon de remplissage ouvert.
func verser(dt: float) -> void:
	_verse_actif = true
	e.verse = float(e.verse) + DEBIT_REMPLISSAGE * dt
	if float(e.verse) >= capacite * 0.93:
		e.rempli = true
	e.trop = float(e.verse) > capacite * 1.12


# ═══════════ Fiche de travail (à droite de l'écran) ═══════════

func fiche_texte() -> String:
	if e.phase == "aucun":
		return ""
	if e.phase == "arrivee" or e.phase == "accueil":
		return "[b]Garage du Coin[/b]\n[color=#fbb83f]●[/color] %s arrive pour une [b]vidange[/b].\nAllez l'accueillir au comptoir." % ("Un client" if e.phase == "arrivee" else nom_client)
	if e.phase == "depart":
		return ""
	var pont := jeu.garage.pont
	var etapes := [
		["Prendre filtre et huile à l'étagère", e.fournitures],
		["Monter la voiture sur le pont et lever", _leve() or float(e.vidange) > 0.0],
		["Bac de vidange sous le carter", e.bac == "pose" or e.bac_vide],
		["Dévisser le bouchon, vidanger (%d %%)" % int(float(e.vidange) * 100.0), float(e.vidange) >= 1.0],
		["Remplacer le filtre à huile", e.filtre == "neuf"],
		["Revisser le bouchon au couple", e.bouchon == "serre" and float(e.vidange) >= 1.0],
		["Retirer et vider le bac", e.bac_vide],
		["Baisser le pont, ouvrir le capot", e.capot or e.rempli],
		["Verser l'huile (%s / %s l)" % [_l(e.verse), _l(capacite)], e.rempli and not e.trop],
		["Contrôler à la jauge", e.jauge],
		["Refermer bouchon et capot", e.rempli and not e.remplissage_ouvert and not e.capot],
		["Rendre la voiture (cour, comptoir)", false],
	]
	var lignes: Array[String] = ["[b]Vidange · voiture de %s[/b]" % nom_client]
	var courante := true
	for et: Array in etapes:
		if et[1]:
			lignes.append("[color=#7fe08a]✓[/color] [color=#9aa0a8]%s[/color]" % et[0])
		elif courante:
			lignes.append("[color=#fbb83f]▶ %s[/color]" % et[0])
			courante = false
		else:
			lignes.append("[color=#c8ccd2]○ %s[/color]" % et[0])
	if pont.en_mouvement():
		lignes.append("[i]Pont en mouvement…[/i]")
	if e.bac == "main":
		lignes.append("[color=#8fb8ff]En main : bac de vidange[/color]")
	return "\n".join(lignes)


# ═══════════ Facture ═══════════

func _afficher_facture(r: Dictionary) -> void:
	if _rendu_panneau:
		_rendu_panneau.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Hud.style_panneau(0.92))
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.offset_left = -260
	p.offset_right = 260
	p.offset_top = -150
	p.offset_bottom = 150
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.scroll_active = false
	t.custom_minimum_size = Vector2(490, 0)
	t.add_theme_font_size_override("normal_font_size", 17)
	t.add_theme_font_size_override("bold_font_size", 19)
	var etoiles := "★".repeat(r.note) + "☆".repeat(5 - r.note)
	var humeur := "est ravi(e) !" if r.note >= 4 else ("repart satisfait(e)." if r.note == 3 else "n'est pas content(e).")
	var txt := "[center][b]Voiture rendue[/b]\n[color=#fbb83f]%s[/color]\n%s %s[/center]\n\n" % [etoiles, r.client, humeur]
	txt += "Huile moteur 5W-30 et filtre : %s\nMain-d'œuvre (35 min à 62 €/h) : %s\n[b]Facture client : %s[/b]\n\n" % [Etat.euros(r.pieces), Etat.euros(r.main_oeuvre), Etat.euros(r.facture)]
	txt += "[color=#7fe08a][b]Votre part (55 %% de la main-d'œuvre) : %s[/b][/color]" % Etat.euros(r.part)
	if r.pourboire > 0.0:
		txt += "\n[color=#7fe08a]Pourboire : %s[/color]" % Etat.euros(r.pourboire)
	if not (r.remarques as Array).is_empty():
		txt += "\n[color=#f0a050]Remarques : %s[/color]" % ", ".join(r.remarques)
	t.text = txt
	p.add_child(t)
	jeu.hud.add_child(p)
	_rendu_panneau = p
	var tw := p.create_tween()
	tw.tween_interval(7.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


# ═══════════ Sauvegarde ═══════════

func _sauver() -> void:
	var d := {"e": e.duplicate(), "nom": nom_client, "prochain": prochain_client}
	if voiture_client and (e.phase == "travail" or e.phase == "accueil"):
		var p := voiture_client.physique
		d["voiture"] = {"x": p.x, "z": p.z, "ry": p.ry, "couleur": voiture_client.couleur.to_html(), "pont": jeu.garage.pont.hauteur if _voiture_sur_pont() else -1.0}
	Etat.extra["atelier"] = d


func _charger() -> void:
	# on repart d'un atelier vide, puis on reconstruit le travail enregistré
	if conducteur:
		conducteur.queue_free()
		conducteur = null
	if client:
		client.queue_free()
		client = null
	if voiture_client:
		if jeu.garage.pont.voiture == voiture_client:
			jeu.garage.pont.regler_hauteur(0.0, null)
		jeu.retirer_voiture(voiture_client)
		voiture_client = null
	jeu.interactions.retirer_par_nom("voiture:")
	_points.clear()
	e = etat_neuf()
	var d: Variant = Etat.extra.get("atelier", {})
	if not d is Dictionary or d.is_empty():
		prochain_client = 6.0
		return
	prochain_client = float(d.get("prochain", 6.0))
	var sauve: Dictionary = d.get("e", {})
	if not d.has("voiture") or not (sauve.get("phase", "") in ["travail", "accueil"]):
		return
	var vd: Dictionary = d.voiture
	nom_client = str(d.get("nom", NOMS[0]))
	voiture_client = jeu.ajouter_voiture(Color.html(str(vd.couleur)), Vector3(float(vd.x), 0, float(vd.z)), float(vd.ry))
	voiture_client.name = "VoitureClient"
	voiture_client.nom_affiche = "voiture de %s" % nom_client
	_points_voiture()
	e.merge(sauve, true)
	e.coule = false   # l'écoulement reprend s'il restait de l'huile
	if e.bouchon == "retire" and float(e.vidange) < 1.0:
		e.coule = true
	voiture_client.verrouillee = e.phase != "travail"
	if float(vd.pont) > 0.0:
		jeu.garage.pont.regler_hauteur(float(vd.pont), voiture_client)
	client = Personnage.new()
	client.name = "Client"
	client.construire(Color(0.35, 0.4, 0.55), Color(0.15, 0.17, 0.22))
	add_child(client)
	client.global_position = jeu.garage.place_client if e.phase == "accueil" else Vector3(38.5, 0, -17.2)
	client.regard = jeu.garage.comptoir.global_position
