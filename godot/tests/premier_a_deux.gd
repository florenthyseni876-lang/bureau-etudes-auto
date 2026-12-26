extends "res://tests/suite_carriere.gd"
## La première heure à deux, jouée par deux vrais jeux qui se parlent : l'hôte et l'invité, chacun dans son moteur, chaque texte montré relevé.
##   outils/premier_a_deux.sh      → captures/quart/deux_hote_… et deux_invite_… , et les deux journaux dans la console
## Les deux jeux s'attendent par des signes : de petits fichiers dans un dossier commun.

var dossier := ""
var role := ""


func _partie() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dossier="):
			dossier = a.get_slice("=", 1)
		elif a in ["hote", "invite"]:
			role = a
	prefixe = "deux_" + role
	await _images(60)
	var ok := false
	if role == "hote":
		ok = await _hote()
	else:
		ok = await _invite()
	_signe(role + "_fini")
	return ok


func _s() -> PartieADeux:
	return jeu.get_node("PartieADeux") as PartieADeux


func _signe(nom: String, texte := "") -> void:
	var f := FileAccess.open(dossier.path_join(nom + ".tmp"), FileAccess.WRITE)
	f.store_string(texte)
	f.close()
	DirAccess.rename_absolute(dossier.path_join(nom + ".tmp"), dossier.path_join(nom))


## Attend le signe de l'autre jeu ; rend son texte. L'autre s'est arrêté : on n'attend plus.
func _attendre_signe(nom: String, secondes := 240.0) -> String:
	var autre := "invite_fini" if role == "hote" else "hote_fini"
	await _attendre(func() -> bool: return FileAccess.file_exists(dossier.path_join(nom)) or FileAccess.file_exists(dossier.path_join(autre)), secondes, "signe « %s »" % nom)
	return FileAccess.get_file_as_string(dossier.path_join(nom)) if FileAccess.file_exists(dossier.path_join(nom)) else ""


func _saisir(place: String, t: String) -> void:
	for l: LineEdit in get_tree().root.find_children("*", "LineEdit", true, false):
		if l.is_visible_in_tree() and l.placeholder_text == place:
			l.text = t
			l.text_changed.emit(t)
			return
	dire("   CHAMP ABSENT « %s »" % place)


func _menu_a_deux() -> bool:
	jeu.menu.ouvrir()
	await _vu("menu_pause")
	var ok := await _presser("Jouer à deux")
	await _vu("fenetre_a_deux")
	return ok


func _fermer() -> void:
	Interface.fermer_tout()
	if jeu.menu.ouvert:
		jeu.menu.fermer()
	await _images(10)


func _essayer(nom: String, zone: String) -> void:
	await _comptoir(zone)
	await _vu(nom)
	await _fermer()


# ═══════════ L'hôte ═══════════

func _hote() -> bool:
	var car := _car()
	var a := jeu.atelier
	if not await _presser("Nouvelle partie"):
		return false
	await _images(60)
	a.arrivees_automatiques = false
	jeu.voiture.placer(Vector3(-50.0, 0, Ville.VOIE), -PI * 0.5)
	await _images(5)
	jeu.descendre()
	await _comptoir()
	await _images(20)
	if not await _presser("Devenir apprenti"):
		return false
	await _fermer()
	if not await _menu_a_deux():
		return false
	_saisir("Prénom", "Léa")
	if not await _presser("Ouvrir ma partie"):
		return false
	await _attendre(func() -> bool: return _s().etat == "attente", 20.0, "partie ouverte")
	await _vu("partie_ouverte")
	_signe("code", _s().code)
	await _attendre(func() -> bool: return _s().a_deux(), 200.0, "l'invité arrive")
	await _vu("ami_arrive")
	await _fermer()
	await _vu("a_deux_en_ville")
	await _attendre_signe("bonjour")
	await _images(30)
	await _vu("mot_recu")
	_s().dire("Rejoins-moi au garage.")
	await _images(60)
	# deux clients : un pour l'invité, un pour nous
	var o1 := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _au_comptoir(o1)
	_signe("client1", str(o1.id))
	await _attendre_signe("client1_pris")
	await _vu("client_pris_par_l_ami")
	await _comptoir()
	await _vu("comptoir_client_de_l_ami")
	await _fermer()
	var o2 := a.faire_venir_client(true, {"travaux": ["batterie"], "nom": "Batterie", "rend": false})
	await _au_comptoir(o2)
	await _comptoir()
	await _images(15)
	if await _presser("Accepter le travail"):
		await _images(10)
		await _fermer()
		_signe("client2", str(o2.id))
		a.xp.electricite = 60.0
		dire("   travail fait d'un coup : « %s »" % a.travail_auto(o2, false))
	await _attendre_signe("client1_rendu", 400.0)
	await _vu("ami_a_rendu")
	await _comptoir()
	await _images(15)
	if _trouver("Rendre la voiture") and await _presser("Rendre la voiture"):
		await _images(10)
		await _presser("Rendre les clés")
		await _vu("ma_facture")
	await _fermer()
	_signe("clients_finis")
	# garage à deux : la proposition vient de l'invité
	await _attendre_signe("invite_visite", 400.0)
	Partie.argent = 30000.0
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 900.0
	a.reputation = 60.0
	for d: String in ReglesCarriere.donnees().diplomes:
		car.c.dipl[d] = 1
	_signe("riche")
	await _attendre_signe("proposition")
	await _images(60)
	await _vu("proposition_recue")
	if _trouver("Accepter"):
		await _presser("Accepter")
	else:
		dire("   BOUTONS : %s" % [_boutons_vus()])
	await _vu("garage_achete")
	await _fermer()
	_signe("achete")
	await _images(120)
	for zone: String in car.c.soc:
		PanneauxCarriere.compte_garage(car, zone)
		await _vu("compte_commun")
		await _fermer()
	await _attendre_signe("demande")
	await _images(60)
	await _vu("demande_recue")
	for zone: String in car.c.soc:
		PanneauxCarriere.compte_garage(car, zone)
		await _vu("compte_demande")
		if _trouver("Accepter"):
			await _presser("Accepter")
			await _vu("compte_accepte")
		await _fermer()
	_signe("accepte")
	# la nuit
	Partie.minute = 19.5 * 60.0
	await _attendre_signe("couche")
	await _images(60)
	await _vu("ami_veut_dormir")
	PanneauxImmo.studio(car)
	await _vu("studio")
	await _presser("Dormir")
	await _images(120)
	await _vu("nuit_a_deux")
	await _fermer()
	_signe("nuit")
	await _attendre_signe("parti")
	await _images(120)
	await _vu("ami_parti")
	await _menu_a_deux()
	await _presser("Fermer la partie")
	await _vu("partie_fermee")
	await _fermer()
	return true


# ═══════════ L'invité ═══════════

func _invite() -> bool:
	var a := jeu.atelier
	await _presser("Jouer à deux")
	await _vu("fenetre_a_deux")
	var code := await _attendre_signe("code")
	_saisir("Prénom", "Tom")
	_saisir("192.168.1.20", "127.0.0.1")
	_saisir("4 lettres", "BBBB" if code != "BBBB" else "CCCC")
	await _presser("Rejoindre")
	await _images(90)
	await _vu("mauvais_code")
	_saisir("Prénom", "Tom")
	_saisir("192.168.1.20", "127.0.0.1")
	_saisir("4 lettres", code)
	await _presser("Rejoindre")
	await _attendre(func() -> bool: return _s().a_deux(), 60.0, "à deux")
	await _vu("arrive")
	await _fermer()
	if jeu.mode == "volant":
		jeu.descendre()
	await _images(60)
	await _vu("en_ville")
	await _action("message")
	await _vu("ecrire")
	await _presser("J'arrive !")
	await _images(10)
	await _fermer()
	_signe("bonjour")
	await _action("carriere")
	await _vu("ma_carriere")
	await _fermer()
	await _action("carnet")
	await _vu("carnet")
	await _fermer()
	var id := await _attendre_signe("client1")
	await _comptoir("garage1")
	await _vu("comptoir")
	if not await _presser("Accepter le travail"):
		return false
	await _images(30)
	await _vu("travail_accepte")
	await _fermer()
	_signe("client1_pris")
	var o := a.ordre_par_id(id)
	# l'aide « étape suivante » est coupée chez l'invité ; le scénario s'en sert pour viser les gestes, comme le travail automatique
	var etape := jeu.get_node("EtapeSuivante") as EtapeSuivante
	etape.imposee = true
	var ok := not o.is_empty() and await _reparer(o)
	etape.imposee = false
	dire("   réparé par l'invité : %s" % ok)
	if not ok:
		dire("   fait d'un coup : « %s »" % a.travail_auto(o, false))
	await _fermer()
	await _comptoir("garage1")
	await _vu("a_rendre")
	if await _presser("Rendre la voiture"):
		await _images(10)
		if _trouver("Rendre les clés"):
			await _presser("Rendre les clés")
		await _images(60)
		await _vu("rendue")
	await _fermer()
	_signe("client1_rendu")
	await _attendre_signe("clients_finis")
	# ce qui est réservé à l'hôte, et ce qui ne l'est pas : chaque porte de la ville
	for i: Interactif in jeu.interactions.liste.duplicate():
		if i.nom.begins_with("monde:porte:") and i.est_visible() and not i.continu:
			if await _viser(i):
				await _images(12)
				dire("   PORTE %s : « %s »" % [i.nom, str(i.libelle.call())])
				await _action("interagir", i.maintien + 0.15 if i.maintien > 0.0 else 0.0)
				await _vu("porte_" + i.nom.get_slice(":", 2))
				if (jeu.get_meta("carriere") as Carriere).logis.dedans != "":
					(jeu.get_meta("carriere") as Carriere).logis.sortir()
				await _fermer()
	for nom: String in ["ordinateur", "etagere"]:
		var i := _point("atelier:garage1:" + nom)
		if i:
			await _agir(i)
			await _vu(nom)
			await _fermer()
	_signe("invite_visite")
	await _attendre_signe("riche")
	Partie.argent = 30000.0
	PanneauxReseau.garage(_s(), "garage5")
	await _vu("proposer")
	dire("   BOUTONS : %s" % [_boutons_vus()])
	await _presser("Proposer à")
	await _images(30)
	await _vu("propose")
	await _fermer()
	_signe("proposition")
	await _attendre_signe("achete")
	await _images(90)
	await _vu("achete")
	PanneauxReseau.ouvrir(_s())
	await _vu("fenetre_associes")
	await _presser("Compte du garage")
	await _vu("compte_commun")
	await _presser("1\u00a0000")
	await _images(30)
	await _fermer()
	_signe("demande")
	await _attendre_signe("accepte")
	await _images(60)
	await _vu("demande_acceptee")
	_s().sommeil.vouloir()
	await _images(20)
	await _vu("couche")
	_signe("couche")
	await _attendre_signe("nuit")
	await _images(60)
	await _vu("reveil")
	await _fermer()
	await _menu_a_deux()
	await _presser("Quitter la partie à deux")
	await _images(60)
	await _vu("chez_moi")
	_signe("parti")
	return true
