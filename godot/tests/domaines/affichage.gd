extends SuiteTests
## Ce qui ne se passe qu'avec un écran : la voiture et le moteur du bureau d'études sont alors fabriqués dans un autre fil (sans écran,
## Godot ne supporte pas les maillages créés hors du fil principal, et tout se fait dans l'image). `outils/tests.sh` lance ce domaine dans un
## écran virtuel (Xvfb) quand il existe ; sans écran, ces tests disent qu'ils n'ont rien vérifié.


func tests() -> Array:
	return [
		["Moteur en 3D fabriqué dans un autre fil : dix réglages de suite, fenêtre fermée et partie quittée en pleine fabrication", _test_moteur_en_fond],
		["Banc d'essai ouvert et refermé aussitôt, moteur pas encore prêt", _test_banc_en_fond],
		["Montage : le moteur du premier démarrage est prêt d'avance ; quitter avant la fin ne laisse rien", _test_montage_en_fond],
	]


func _sans_ecran() -> bool:
	return DisplayServer.get_name() == "headless"


## Voitures et moteurs fabriqués puis oubliés : hors de l'arbre, jamais libérés. (Les autres nœuds hors de l'arbre varient avec le
## préchauffage des voitures de la ville : on ne compte que ce que ces écrans fabriquent, et leurs morceaux.)
func _orphelins() -> Array:
	var l := []
	for id: int in Node.get_orphan_node_ids():
		var n := instance_from_id(id) as Node
		if n == null:
			continue
		var r := n
		while r.get_parent():
			r = r.get_parent()
		if r is Moteur3dBE or r is Vue3dBE or r is EcranConception or r is EcranBanc or r.has_meta("cotes") or r.name.begins_with("Moteur"):
			l.append("%s %s" % [r.get_class(), r.name])
	return l


## Attend que la vue ait fini tout ce qu'on lui a demandé ; faux au bout de 20 s.
func _fini(v: Vue3dBE) -> bool:
	var debut := Time.get_ticks_msec()
	while v._tache >= 0 or v._voulu.is_valid():
		if Time.get_ticks_msec() - debut > 20000:
			return false
		await get_tree().process_frame
	await get_tree().process_frame
	return true


func _moteurs(v: Vue3dBE) -> Array:
	return v._plateau.get_children().filter(func(n: Node) -> bool: return n is Moteur3dBE and not n.is_queued_for_deletion())


func _ouvrir() -> EcranConception:
	var car: Carriere = jeu.get_meta("carriere")
	var ec := EcranConception.ouvrir_libre(car)
	ec.choisir_onglet(0)
	return ec


func _test_moteur_en_fond() -> Array:
	if _sans_ecran():
		return [true, "sans écran : rien à vérifier"]
	Panneau.immediat = false
	var r := {}
	var ec := _ouvrir()
	var vm := ec._vue_moteur
	r.ailleurs = vm.vue._tache >= 0 and vm.modele == null          # demandé, pas fabriqué dans l'image
	r.arrive = await _fini(vm.vue) and vm.modele != null and vm._liste.item_count > 5
	# dix réglages de suite, chacun demandé pendant la fabrication du précédent
	var premier := vm.modele
	var chevauche := 0
	for i in 10:
		ec._change("bore", 80.0 + i)
		if i == 9:
			ec._change("config", "V6")
		vm.montrer(ec.e.moteur, true)
		chevauche += int(vm.vue._voulu.is_valid())
		if i % 3 == 0:
			await get_tree().process_frame
	r.chevauche = chevauche >= 5
	r.pas_encore = is_instance_valid(vm.modele)          # l'ancien moteur reste affiché en attendant
	r.dernier = await _fini(vm.vue) and vm.modele != premier and float(vm.modele.S.bore) == 89.0 and str(vm.modele.S.config) == "V6"
	var temoin := Moteur3dBE.creer(ec.e.moteur)
	r.juste = temoin.pieces.size() == vm.modele.pieces.size() and is_equal_approx(temoin.rayon, vm.modele.rayon)
	temoin.free()
	r.seul = _moteurs(vm.vue).size() == 1
	# le réglage change encore pendant que le fil travaille : il a sa copie
	ec._change("bore", 70.0)
	vm.montrer(ec.e.moteur, true)
	ec.e.S.bore = 60.0
	r.copie = await _fini(vm.vue) and float(vm.modele.S.bore) == 70.0
	# fermer la fenêtre en pleine fabrication
	ec._change("bore", 95.0)
	vm.montrer(ec.e.moteur, true)
	r.fermee_pendant = vm.vue._tache >= 0
	var debut := Time.get_ticks_msec()
	ec.fermer()
	for i in 5:
		await get_tree().process_frame
	r.fermee = Interface.panneau_actif() == null and Time.get_ticks_msec() - debut < 5000
	var apres_fermeture := _orphelins()
	r.sans_orphelin = apres_fermeture.is_empty()
	# quitter la partie en pleine fabrication
	ec = _ouvrir()
	vm = ec._vue_moteur
	r.quittee_pendant = vm.vue._tache >= 0
	await _nouveau_jeu()
	for i in 5:
		await get_tree().process_frame
	r.quittee = Interface.panneau_actif() == null and _orphelins().is_empty()
	Panneau.immediat = true
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; demandes en attente : %d sur 10 ; moteurs oubliés : %s après la fermeture, %s après avoir quitté" % [
		r, chevauche, apres_fermeture, _orphelins()]]


func _test_banc_en_fond() -> Array:
	if _sans_ecran():
		return [true, "sans écran : rien à vérifier"]
	Panneau.immediat = false
	var r := {}
	var e := LibreBE.new({})
	e.calculer()
	var b := EcranBanc.ouvrir(jeu.get_meta("carriere"), e)
	r.attend = b._vue.modele == null and b._vue.vue._tache >= 0
	# le banc tourne et chauffe avant que le moteur soit là
	b.banc.marche = true
	b._process(0.016)
	b._vue.tourner(1.0)
	b._vue.montrer_coupe(true)
	b._vue.montrer_coupe(false)
	r.arrive = await _fini(b._vue.vue) and b._vue.modele != null
	b._process(0.016)
	b.fermer()
	await get_tree().process_frame
	b = EcranBanc.ouvrir(jeu.get_meta("carriere"), e)
	b.fermer()
	for i in 5:
		await get_tree().process_frame
	r.referme = Interface.panneau_actif() == null and _orphelins().is_empty()
	Panneau.immediat = true
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; moteurs oubliés : %s" % [r, _orphelins()]]


func _test_montage_en_fond() -> Array:
	if _sans_ecran():
		return [true, "sans écran : rien à vérifier"]
	Panneau.immediat = false
	var r := {}
	var e := LibreBE.new({})
	e.calculer()
	var a := AtelierMontageBE.new(e.moteur, "Essai")
	Interface.add_child(a)
	r.en_fond = a._tache_fini >= 0
	for i in 60:
		await get_tree().process_frame
	var avant := a._m3d
	a._terminer()
	r.remplace = a._m3d != avant and a._m3d.pieces.size() > 5 and a._tache_fini < 0
	a.queue_free()
	# quitté tout de suite, le moteur pas encore prêt
	a = AtelierMontageBE.new(e.moteur, "Essai")
	Interface.add_child(a)
	a.queue_free()
	for i in 5:
		await get_tree().process_frame
	r.rien_oublie = _orphelins().is_empty()
	Panneau.immediat = true
	return [r.values().all(func(x: bool) -> bool: return x), "%s ; moteurs oubliés : %s" % [r, _orphelins()]]
