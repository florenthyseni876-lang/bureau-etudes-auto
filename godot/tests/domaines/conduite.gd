extends SuiteTests
## Tests du domaine « conduite » : performances mesurées dans la vraie scène, monter et descendre.


func tests() -> Array:
	return [
		["Accélération 0-100 km/h", _test_acceleration],
		["Freinage 100-0 km/h", _test_freinage],
		["Diamètre de braquage", _test_braquage],
		["Coût de la logique par image", _test_cout_logique, MESURE],
		["Descendre, marcher, remonter (F)", _test_monter_descendre],
		["Recette : 0-100, vmax, freinage, braquage à ±5 % du web", _test_recette_modeles],
		["Pannes : mode dégradé sans calage", _test_mode_degrade],
		["Boîte manuelle séquentielle (option)", _test_boite_manuelle],
		["Choc entre deux voitures", _test_choc_voitures],
		["Ressenti : roulis, crissement, traces de pneus", _test_ressenti],
		["Voiture coincée : remise en place au garage, en ville et sur les routes, jamais pendant un contrôle ni à pied", _test_coincee],
		["Vue intérieure : guidage, fiche, police et mini-carte ne touchent ni le rétroviseur, ni la route, ni les cadrans (66 modèles, trois tailles d'interface, 16:9 et 16:10)", _test_ecran_interieur],
		["Sensation de vitesse : caméra, vues (C), lignes", _test_sensation_vitesse],
	]


const MODELES_RECETTE := ["clio4", "golf7", "zoe", "bmw320d", "rs3", "huracan", "mustang", "kangoo2", "fiat500", "p911"]


## PLAN.md, lot 3 : 0-100 chronométré dans la vraie scène et vmax (équilibre puissance / traînée) de 10 modèles,
## comparés aux chiffres calculés par la version web (donnees/performances_web.json, outils/extraire_donnees.js).
## Les 66 modèles sont aussi vérifiés hors scène (même calcul que la version web).
func _test_recette_modeles() -> Array:
	var v := jeu.voiture
	var pire := 0.0
	var lignes: Array[String] = []
	var ok := true
	for id: String in MODELES_RECETTE:
		var web := Catalogues.performances_web(id)
		ok = ok and v.changer_modele(id) and not web.is_empty()
		v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
		v.commande_externe = {"gaz": 1.0, "volant": 0.0}
		var t := 0.0
		while v.vitesse_kmh() < 100.0 and t < 30.0:
			await _images(1)
			t += 1.0 / 60.0
		v.commande_externe = {"gaz": -1.0, "volant": 0.0}
		var vmax := float(v.physique.performances().vmax)
		var e1 := (t - float(web.t100)) / float(web.t100)
		var e2 := (vmax - float(web.vmax)) / float(web.vmax)
		pire = maxf(pire, maxf(absf(e1), absf(e2)))
		lignes.append("%s %.1f s/%d km/h" % [id, t, int(vmax)])
	v.commande_externe = {}
	# hors scène : les 66 modèles
	var pire_66 := 0.0
	var pire_frein := 0.0
	var pire_rayon := 0.0
	for w: Dictionary in Catalogues.donnees("performances_web").get("performances", []):
		var perf := PhysiqueVoiture.creer(Catalogues.fiche_physique(w.id)).performances()
		pire_66 = maxf(pire_66, maxf(absf(perf.t100 / float(w.t100) - 1.0), absf(perf.vmax / float(w.vmax) - 1.0)))
		var frein := PhysiqueVoiture.creer(Catalogues.fiche_physique(w.id)).simuler_freinage(100.0 / 3.6)
		var rayon := PhysiqueVoiture.creer(Catalogues.fiche_physique(w.id)).simuler_rayon(5.0 / 3.6)
		pire_frein = maxf(pire_frein, absf(frein / float(w.freinage_100) - 1.0))
		pire_rayon = maxf(pire_rayon, absf(rayon / float(w.rayon_5kmh) - 1.0))
	v.changer_modele("compacte")
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	ok = ok and pire <= 0.05 and pire_66 <= 0.05 and pire_frein <= 0.05 and pire_rayon <= 0.05
	return [ok, "pire écart en scène %.1f %% (%s) ; hors scène, sur les 66 modèles : 0-100 et vmax %.1f %%, freinage 100-0 %.1f %%, rayon à 5 km/h %.1f %%" % [
		pire * 100.0, ", ".join(lignes), pire_66 * 100.0, pire_frein * 100.0, pire_rayon * 100.0]]


## Chaque panne plafonne la vitesse (js/63b) sans jamais couper le moteur ; réparée, la voiture retrouve sa vitesse.
func _test_mode_degrade() -> Array:
	var v := jeu.voiture
	var lignes: Array[String] = []
	var ok := true
	for cause: String in ["huile", "surchauffe", "crevaison", "batterie"]:
		var plafond := float(Voiture.PANNES[cause].vm)
		v.regler_panne(cause)
		v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
		v.commande_externe = {"gaz": 1.0, "volant": 0.0}
		var maxi := 0.0
		var rpm_mini := 99999.0
		for i in 60 * 12:
			await _images(1)
			maxi = maxf(maxi, v.vitesse_kmh())
			if i > 30:
				rpm_mini = minf(rpm_mini, v.physique.gmp.rpm)
		var bon := maxi <= plafond + 2.0 and maxi >= plafond * 0.85 and rpm_mini > 500.0 and v.son.panne == cause
		ok = ok and bon
		lignes.append("%s %d/%d km/h, régime ≥ %d tr/min" % [cause, int(maxi), int(plafond), int(rpm_mini)])
	v.regler_panne("")
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	v.commande_externe = {"gaz": 1.0, "volant": 0.0}
	await _images(60 * 8)
	var repare := v.vitesse_kmh()
	v.commande_externe = {}
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	ok = ok and repare > 75.0 and v.degrade.is_empty()
	return [ok, "%s ; réparée : %d km/h après 8 s" % ["; ".join(lignes), int(repare)]]


## Pied au plancher sur la rue principale : chronomètre 0-100 km/h dans la vraie scène (physique, boîte, collisions).
func _test_acceleration() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	v.commande_externe = {"gaz": 1.0, "volant": 0.0}
	var t := 0.0
	var t50 := -1.0
	while v.vitesse_kmh() < 100.0 and t < 30.0:
		await _images(1)
		t += 1.0 / 60.0
		if t50 < 0.0 and v.vitesse_kmh() >= 50.0:
			t50 = t
	var ecart_voie := absf(v.position.z - Ville.VOIE)
	var ok := t > 7.0 and t < 12.0 and ecart_voie < 0.5
	return [ok, "0-50 en %.1f s, 0-100 en %.1f s (attendu 7 à 12 s ; une compacte de 125 ch fait ≈ 9 s), écart de trajectoire %.2f m" % [t50, t, ecart_voie]]


func _test_freinage() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	v.physique.u = 100.0 / 3.6
	v.commande_externe = {"gaz": -1.0, "volant": 0.0}
	var depart := v.position.x
	var t := 0.0
	while v.physique.u > 0.05 and t < 10.0:
		await _images(1)
		t += 1.0 / 60.0
	var d := v.position.x - depart
	var ok := d > 34.0 and d < 50.0
	return [ok, "100-0 km/h en %.1f m et %.1f s (attendu 34 à 50 m)" % [d, t]]


## Volant à fond à 10 km/h, au carrefour central de la ville web (espace dégagé : le cercle tient dans la chaussée) : diamètre du cercle décrit par le centre de la voiture


## Volant à fond à 10 km/h, au carrefour central de la ville web (espace dégagé : le cercle tient dans la chaussée) : diamètre du cercle décrit par le centre de la voiture
## et diamètre « entre trottoirs » (roue avant extérieure), comme sur les fiches techniques.
func _test_braquage() -> Array:
	var v := jeu.voiture
	v.changer_modele("compacte")   # la valeur attendue est celle de la compacte, pas de la voiture de départ (Noroît IV)
	v.placer(Vector3(0.0, 0, 5.0), PI * 0.5)
	v.physique.u = 10.0 / 3.6
	v.commande_externe = {"gaz": 0.0, "volant": -1.0}
	var points: Array[Vector2] = []
	var t := 0.0
	while t < 14.0:
		v.commande_externe.gaz = 0.25 if v.vitesse_kmh() < 10.0 else 0.0
		await _images(1)
		t += 1.0 / 60.0
		if t > 4.0:
			points.append(Vector2(v.position.x, v.position.z))
	var diametre := 0.0
	for i in range(0, points.size(), 4):
		for j in range(i + 1, points.size(), 4):
			diametre = maxf(diametre, points[i].distance_to(points[j]))
	# roue avant extérieure : centre de l'essieu arrière sur un rayon R_ar, roue avant à (R_ar + voie/2, empattement)
	var p := v.physique
	var r_centre := diametre * 0.5
	var r_ar := sqrt(maxf(0.0, r_centre * r_centre - p.b * p.b))
	var r_ext := Vector2(r_ar + v.carrosserie.voie * 0.5 + 0.1, p.WB).length()
	var ok := r_ext * 2.0 > 10.0 and r_ext * 2.0 < 11.8
	return [ok, "cercle du centre de la voiture : %.1f m de diamètre ; entre trottoirs (roue avant extérieure) : %.1f m (attendu 10 à 11,8 m ; constructeur ≈ 10,9 m)" % [diametre, r_ext * 2.0]]


## Temps de calcul de la logique (scripts, physique, sons synthétisés) par image, sans rendu (--headless) :


## Temps de calcul de la logique (scripts, physique, sons synthétisés) par image, sans rendu (--headless) :
## voiture conduite dans la rue, voitures garées, ambiance. Le rendu se mesure à part (captures/performances.txt).
func _test_cout_logique() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(-100.0, 0, Ville.VOIE), PI * 0.5)
	v.commande_externe = {"gaz": 0.6, "volant": 0.0}
	await _images(360)          # les abords finissent de se construire : deux fois plus cher, mais cinq secondes seulement
	# temps réel mesuré autour des images (avec --fixed-fps, les moniteurs de temps de Godot ne sont pas fiables)
	var n := 300
	var debut := Time.get_ticks_usec()
	await _images(n)
	var ms_image := (Time.get_ticks_usec() - debut) / 1000.0 / n
	var memoire := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var ok := ms_image < 8.0
	return [ok, "%.2f ms par image pour toute la logique (scripts, physique, sons synthétisés ; budget 8 ms) ; mémoire %.0f Mo ; %d objets, %d nœuds" % [
		ms_image, memoire, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]]


# ═══════════ À pied, garage, pont ═══════════

## Appuie sur une action pendant une image (comme une vraie touche).


func _test_monter_descendre() -> Array:
	var v := jeu.voiture
	v.placer(Vector3(31.0, 0, -12.0), PI)
	await _images(5)
	await _appuyer("voiture")
	if jeu.mode != "pieton":
		return [false, "F n'a pas fait descendre le joueur"]
	var sortie := jeu.pieton.global_position
	var ecart_portiere := Vector2(sortie.x - v.position.x, sortie.z - v.position.z).length()
	# marche 1 s vers l'avant (dos à la voiture : on s'éloigne), puis demi-tour et retour
	jeu.pieton.regarder(sortie + (sortie - v.position) * Vector3(1, 0, 1) + Vector3(0, 1.65, 0))
	jeu.pieton.commande_externe = {"avant": 1.0}
	await _images(60)
	jeu.pieton.commande_externe = {}
	await _images(10)
	var marche := Vector2(jeu.pieton.global_position.x - sortie.x, jeu.pieton.global_position.z - sortie.z).length()
	jeu.pieton.commande_externe = {"avant": -1.0}
	await _images(60)
	jeu.pieton.commande_externe = {}
	await _images(10)
	var proche := jeu.voiture_proche() == v
	await _appuyer("voiture")
	var remonte := jeu.mode == "volant" and jeu.voiture_conduite == v
	var ok := ecart_portiere > 1.0 and ecart_portiere < 2.0 and marche > 2.7 and marche < 3.6 and proche and remonte
	return [ok, "sortie côté conducteur à %.2f m du centre ; 1 s de marche = %.2f m (3,3 m/s attendus) ; voiture proposée : %s ; remonté : %s" % [
		ecart_portiere, marche, "oui" if proche else "non", "oui" if remonte else "non"]]


## La voiture entre au garage par la grande porte (pilotée, en ligne droite), s'arrête sur le pont ;


## Option « boîte manuelle » : le joueur au volant reste sur le rapport choisi (limiteur), monte avec rapport_plus ;
## un rétrogradage qui ferait dépasser la zone rouge est refusé ; l'électrique n'a qu'un rapport.
func _test_boite_manuelle() -> Array:
	var v := jeu.voiture
	if jeu.mode != "volant" or jeu.voiture_conduite != v:
		return [false, "le joueur doit être au volant (lancer avec le test « Descendre, marcher, remonter »)"]
	var avant := Reglages.boite_manuelle
	Reglages.boite_manuelle = true
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	await _images(2)
	Input.action_press("avancer")
	await _images(60 * 4)
	var g := v.physique.gmp
	var reste_en_1 := g.rapport == 1 and g.rpm > g.rouge * 0.95
	var texte := v.rapport_texte()
	await _appuyer("rapport_plus")
	await _images(30)
	var en_2 := g.rapport == 2
	await _images(60 * 2)
	var regime_2 := g.rpm
	await _appuyer("rapport_moins")
	await _images(30)
	var refuse := g.rapport == 2
	Input.action_release("avancer")
	v.commande_externe = {"gaz": -1.0, "volant": 0.0}
	await _images(60 * 3)
	v.commande_externe = {}
	Reglages.boite_manuelle = avant
	await _images(2)
	var auto_revenu := not g.manuel
	var zoe := PhysiqueVoiture.creer(Catalogues.fiche_physique("zoe"))
	zoe.gmp.manuel = true
	var ev_refuse := not zoe.gmp.demander(1)
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	var ok := reste_en_1 and texte == "M1" and en_2 and refuse and auto_revenu and ev_refuse
	return [ok, "reste en 1re au limiteur : %s (affiché « %s ») ; %s : 2e : %s ; %s à %d tr/min : refusé : %s ; retour en automatique : %s ; électrique : passage refusé : %s" % [
		reste_en_1, texte, Reglages.nom_touche("rapport_plus"), en_2, Reglages.nom_touche("rapport_moins"), int(regime_2), refuse, auto_revenu, ev_refuse]]


## Une compacte lancée à 30 km/h percute l'arrière d'une Piccola arrêtée, décalée de 0,8 m : la quantité de mouvement
## est conservée au choc, la petite voiture est poussée, et le choc décentré fait tourner les deux.
func _test_choc_voitures() -> Array:
	var v := jeu.voiture
	var cible := jeu.ajouter_voiture(Color(0.8, 0.2, 0.2), Vector3(-100.0, 0, Ville.VOIE + 0.8), PI * 0.5)
	cible.changer_modele("fiat500")
	cible.placer(Vector3(-100.0, 0, Ville.VOIE + 0.8), PI * 0.5)
	v.placer(Vector3(-125.0, 0, Ville.VOIE), PI * 0.5)
	await _images(3)
	v.physique.u = 30.0 / 3.6
	v.commande_externe = {"gaz": 0.0, "volant": 0.0}
	var mesure := {}
	var p1 := v.physique.m * v.physique.u
	var sur_choc := func(vitesse: float) -> void:
		if mesure.is_empty():
			mesure.merge({"vitesse": vitesse, "u1": v.physique.u, "w1": v.physique.w, "r1": v.physique.r,
				"u2": cible.physique.u, "w2": cible.physique.w, "r2": cible.physique.r})   # merge : la lambda partage le dictionnaire
	v.choc.connect(sur_choc)
	var depart := cible.position.x
	var t := 0.0
	while mesure.is_empty() and t < 6.0:
		p1 = v.physique.m * v.physique.u + cible.physique.m * cible.physique.u   # juste avant l'image du choc
		await _images(1)
		t += 1.0 / 60.0
	await _images(60)
	v.choc.disconnect(sur_choc)
	v.commande_externe = {}
	var pousse := cible.position.x - depart
	var ok := false
	var detail := "pas de choc"
	if not mesure.is_empty():
		# composantes le long de l'axe de la rue (les deux voitures ont le cap +x : u est la vitesse le long de x)
		var p_apres: float = v.physique.m * float(mesure.u1) + cible.physique.m * float(mesure.u2)
		var ecart := absf(p_apres - p1) / p1
		ok = ecart < 0.08 and float(mesure.u2) > float(mesure.u1) and pousse > 0.5 and absf(float(mesure.r1)) > 0.02 \
			and absf(float(mesure.r2)) > 0.02
		detail = "choc à %.1f km/h ; quantité de mouvement conservée à %.1f %% ; après : compacte %.1f km/h, Piccola %.1f km/h ; lacet %.2f / %.2f rad/s ; Piccola poussée de %.1f m" % [
			float(mesure.vitesse) * 3.6, ecart * 100.0, float(mesure.u1) * 3.6, float(mesure.u2) * 3.6, float(mesure.r1), float(mesure.r2), pousse]
	jeu.retirer_voiture(cible)
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	await _images(2)
	return [ok, detail]


## js/40s : en virage serré à 70 km/h sans aides, la caisse prend du roulis vers l'extérieur, les pneus crissent
## (glissement > 0,72) et laissent des traces au sol.
func _test_ressenti() -> Array:
	var v := jeu.voiture
	var module := jeu.get_node("ModuleConduite")
	var traces: TracesPneus = module.traces
	var avant := traces.posees
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	await _images(2)
	v.physique.u = 70.0 / 3.6
	v.commande_externe = {"gaz": 1.0, "volant": 1.0, "aides": false}
	var roulis_max := 0.0
	var crisse_max := 0.0
	var glisse_max := 0.0
	for i in 90:
		await _images(1)
		roulis_max = maxf(roulis_max, absf(v.carrosserie.suspendu.rotation.z))
		crisse_max = maxf(crisse_max, v.son.crissement)
		glisse_max = maxf(glisse_max, v.physique.slip)
	v.commande_externe = {"gaz": -1.0, "volant": 0.0}
	await _images(120)
	v.commande_externe = {}
	var nb := traces.posees - avant
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	var ok := roulis_max > 0.01 and glisse_max > 0.9 and crisse_max > 0.05 and nb > 4
	return [ok, "roulis maxi %.1f° ; glissement maxi %.2f ; crissement %.2f ; %d traces posées" % [
		rad_to_deg(roulis_max), glisse_max, crisse_max, nb]]


## js/40v : à 200 km/h la caméra de poursuite recule, s'abaisse, élargit le champ (64° → ≈ 80°), tremble ; les lignes de
## vitesse apparaissent ; C passe poursuite → capot → intérieur → poursuite.
func _test_sensation_vitesse() -> Array:
	var v := jeu.voiture
	var cam := jeu.camera
	cam.changer_mode("poursuite")
	v.placer(Vector3(-150.0, 0, Ville.VOIE), PI * 0.5)
	await _images(60)
	var fov_arret := cam.fov
	var h_arret := cam.global_position.y
	var module := jeu.get_node("ModuleConduite")
	for i in 90:
		v.physique.u = 200.0 / 3.6
		v.physique.placer(-150.0 + i * 0.1, Ville.VOIE, PI * 0.5)
		v.physique.u = 200.0 / 3.6
		await _images(1)
	var fov_vite := cam.fov
	var h_vite := cam.global_position.y - v.global_position.y
	var tremble := cam.tremblement
	var lignes: float = module.lignes.intensite
	v.physique.u = 0.0
	var vues: Array[String] = []
	for i in 3:
		await _appuyer("vue")
		vues.append(cam.mode)
	var ok := fov_arret < 66.0 and fov_vite > 76.0 and h_vite < h_arret - 0.3 and tremble > 0.005 and lignes > 0.5 \
		and vues == ["capot", "interieur", "poursuite"]
	return [ok, "champ %d° à l'arrêt, %d° à 200 km/h ; hauteur %.2f → %.2f m ; tremblement %.3f m ; lignes %.2f ; vues : %s" % [
		int(fov_arret), int(fov_vite), h_arret, h_vite, tremble, lignes, " → ".join(vues)]]


func _test_coincee() -> Array:
	var v := jeu.voiture
	if jeu.mode != "volant":
		jeu.monter(v)
	var bilan: Array[String] = []
	var bon := true
	var reseau := Regions.instance.reseau
	var essais: Array = [["contre le mur du Garage du Coin", Vector3(-67.2, 0, 13.4)], ["dans un pâté de maisons", Vector3(60.0, 0, 60.0)]]
	for id: String in ["RN1", "RN3", "RN5"]:
		for e: Dictionary in reseau.troncons:
			if str(e.get("nom", "")) == id:
				var c := (e.chemin as Chemin)
				var q := c.pos(c.longueur * 0.5, 30.0)
				essais.append(["champ au bord de la %s" % id, Vector3(q.x, 0, q.y)])
				break
	for x: Array in essais:
		v.placer(x[1], 0.7)
		await _images(3)
		var non := VoitureCoincee.remettre(jeu)
		await _images(30)
		var p := v.global_position
		var ok := non == ""
		var g := jeu.atelier.garages["garage1"] as GarageAtelier
		var sur_route: bool = g.dans_la_cour(p) or Itineraire.en_ville(Vector2(p.x, p.z)) and Itineraire.sur_rue(Vector2(p.x, p.z)).distance_to(Vector2(p.x, p.z)) < 3.0 \
			or not reseau.plus_proche(p.x, p.z).is_empty()
		# elle repart : personne ne la bloque
		v.commande_externe = {"gaz": 0.6, "volant": 0.0, "frein": false}
		await _images(90)
		var fait := v.global_position.distance_to(p)
		v.commande_externe = {}
		ok = ok and sur_route and fait > 3.0
		bon = bon and ok
		bilan.append("%s : %s, repart de %.0f m%s" % [x[0], "sur la route" if sur_route else "HORS ROUTE", fait, "" if ok else " (FAUX) %s %s" % [p, non]])
	# à pied, ou pendant un contrôle : non
	var police := jeu.get_node("Police") as Police
	v.placer(Vector3(0.0, 0, Ville.VOIE), PI * 0.5)
	await _images(5)
	police.lancer_affaire(police.envoyer(Vector2(0, Ville.VOIE), true), {"type": "feu"}, "patrouille")
	var controle := "police" in VoitureCoincee.remettre(jeu)
	police.finir_affaire()
	jeu.descendre()
	var a_pied := VoitureCoincee.remettre(jeu) != ""
	bilan.append("pendant un contrôle : %s ; à pied : %s" % ["refusé" if controle else "ACCEPTÉ", "refusé" if a_pied else "ACCEPTÉ"])
	bon = bon and controle and a_pied
	return [bon, " ; ".join(bilan)]


func _test_ecran_interieur() -> Array:
	var hud := jeu.hud
	var carte := Carte.instance
	var police := jeu.get_node("Police") as Police
	var defauts: Array[String] = []
	if jeu.mode != "volant":
		jeu.monter(jeu.voiture)
	jeu.voiture.placer(Vector3(-16.0, 0.0, -Ville.VOIE), -PI * 0.5)
	carte.definir_repere("garage1")
	jeu.camera.changer_mode("poursuite")
	await _images(4)
	var avant := [carte.guide.get_global_rect(), hud.panneau_fiche.get_global_rect()]
	jeu.camera.changer_mode("interieur")
	police.hud.ligne.visible = true
	police.set_process(false)            # la ligne est tenue par l'essai
	police.hud.resserrer(true)
	police.hud._etat.text = "[b]Police[/b]  ★★★★★  hors de vue : quittez la zone de recherche"
	police.hud.ligne.reset_size()
	var longue := "[b]Réparation, en cause : bobines d'allumage · Rivancel Morgane III 1.5 diesel 110[/b]\n[color=#fbb83f]▶ Commander à l'ordinateur du bureau (pas en stock) : bobines d'allumage[/color]\n\n[color=#7fe08a]➜ Étape suivante :[/color] montez la voiture sur le pont : arrêtez-la sur le marquage jaune, puis descendez (F).\n\n[color=#fbb83f]Objectif :[/color] [b]Devenir mécanicien au Garage du Coin[/b]\n[color=#c8ccd2]Rendre 5 voitures de plus\nEntretien : niveau 4 (vous : 1) — vidanges et filtres le font monter[/color]"
	var simple := "[color=#fbb83f]Objectif :[/color] [b]Présentez-vous au comptoir du Garage du Coin[/b]\n[color=#c8ccd2]Roulez jusqu'au faisceau jaune, F pour descendre.[/color]"
	# à chaque taille d'interface, le plus encombré : police, repère au nom long, travail en cours ; bord droit en points d'écran (1280 de large)
	var bords := {}
	var taille := Reglages.taille_interface
	for e in Reglages.ECHELLES.size():
		Reglages.modifier("taille_interface", e)
		await _images(3)
		var ecran := hud.panneau_fiche.get_viewport_rect().size
		for cas: Array in [["arrêt", 0.0, longue], ["route", 40.0, longue], ["simple arrêt", 0.0, simple], ["simple route", 40.0, simple]]:
			police.hud.ligne.visible = true
			carte.lbl_guide.text = "Pièces Auto Express · 1,2 km"
			for k in 2:
				hud.ranger(true, cas[1], 5.0, carte.guide)
				hud.regler_fiche(cas[2])
			var texte := hud.lbl_fiche.text
			if (cas[2] == simple) and ("Roulez" in texte) != (cas[1] == 0.0) or cas[2] == longue and not ("Devenir mécanicien" in texte and "Étape suivante" in texte):
				defauts.append("texte (%s, taille %d) : « %s »" % [cas[0], e, texte])
			var cadres := {"guidage": carte.guide.get_global_rect(), "fiche": hud.panneau_fiche.get_global_rect(), "police": police.hud.ligne.get_global_rect(),
				"mini-carte": carte.cadre_mini.get_global_rect(), "aide": Rect2(hud.lbl_aide.global_position, Vector2(300, 20))}
			var noms := cadres.keys()
			for i in noms.size():
				var c1: Rect2 = cadres[noms[i]]
				if noms[i] != "aide":
					bords[noms[i]] = maxf(bords.get(noms[i], 0.0), c1.end.x / ecran.x)
				for j in i:
					if c1.intersects(cadres[noms[j]]):
						defauts.append("%s sur %s (%s, taille %d) %s %s" % [noms[i], noms[j], cas[0], e, c1, cadres[noms[j]]])
	Reglages.modifier("taille_interface", taille)
	# le rétroviseur projeté comme la caméra le voit, 5 mm de plus tout autour : sa gauche, en part de la largeur
	var gauche := INF
	var h := tan(deg_to_rad(36.0))
	for id: String in Catalogues.voitures().map(func(v: Dictionary) -> String: return str(v.id)):
		var c := Carrosserie.new()
		add_child(c)
		c.construire_modele(id, Color.GRAY)
		c.detailler_habitacle(true)
		var hab := c.interieur as Habitacle
		var tete := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.09), c.oeil_conducteur).affine_inverse()
		for rapport: float in [16.0 / 9.0, 16.0 / 10.0]:
			for sy: float in [-0.5, 0.5]:
				for sx: float in [-0.5, 0.5]:
					var q := tete * (hab.miroir + Basis.from_euler(Vector3(0.05, 0.12, 0)) * Vector3(sx * (Habitacle.MIROIR.x + 0.01), sy * (Habitacle.MIROIR.y + 0.01), -0.016))
					gauche = minf(gauche, 0.5 + q.x / -q.z / (h * rapport) * 0.5)
		c.free()
	# la route et les cadrans commencent au montant et au volant : au-delà de 34 % de la largeur
	for n: String in bords:
		if bords[n] > minf(gauche, 0.34):
			defauts.append("%s jusqu'à %.0f %% de la largeur" % [n, bords[n] * 100.0])
	police.hud.ligne.visible = false
	police.hud.resserrer(false)
	police.set_process(true)
	# les autres vues ne changent pas
	jeu.camera.changer_mode("poursuite")
	await _images(4)
	var apres := [carte.guide.get_global_rect(), hud.panneau_fiche.get_global_rect()]
	for i in 2:
		if absf(apres[i].end.x - avant[i].end.x) > 1.0 or absf(apres[i].position.y - avant[i].position.y) > 1.0:
			defauts.append("vue de poursuite : %s au lieu de %s" % [apres[i], avant[i]])
	return [defauts.is_empty(), "rétroviseur le plus à gauche : %.0f %% de la largeur ; bords droits des cadres : %s ; %d défaut(s) : %s" % [gauche * 100.0, bords, defauts.size(), " | ".join(defauts.slice(0, 12))]]
