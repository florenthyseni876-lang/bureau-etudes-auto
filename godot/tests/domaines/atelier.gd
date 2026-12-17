extends SuiteTests
## Tests du domaine « atelier » : pont élévateur et vidange complète, du client au paiement.


func tests() -> Array:
	return [
		["Entrer au garage et lever le pont (E)", _test_pont],
		["Vidange complète, du client au paiement", _test_vidange],
	]


## La voiture entre au garage par la grande porte (pilotée, en ligne droite), s'arrête sur le pont ;
## le joueur descend, vise la commande du pont, appuie sur E ; le pont monte ; on vérifie qu'on passe dessous.
func _test_pont() -> Array:
	var v := jeu.voiture
	var pont := jeu.garage.pont
	v.placer(Vector3(Garage.CENTRE_PONT.x, 0, -8.0), PI)
	# avance au pas, freine quand le centre de la voiture arrive au centre du pont
	v.commande_externe = {"gaz": 0.25, "volant": 0.0}
	var t := 0.0
	while v.position.z > Garage.CENTRE_PONT.z + 0.45 and t < 20.0:
		v.commande_externe.gaz = 0.25 if v.vitesse_kmh() < 8.0 else 0.0
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {"gaz": -0.5, "volant": 0.0}
	while v.vitesse_kmh() > 0.1 and t < 25.0:
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {}
	await _images(10)
	var ecart := Vector2(v.position.x - Garage.CENTRE_PONT.x, v.position.z - Garage.CENTRE_PONT.z)
	if pont.voiture_en_place() != v:
		return [false, "voiture mal placée sur le pont (écart %.2f, %.2f m)" % [ecart.x, ecart.y]]
	await _appuyer("voiture")
	# aller devant la commande et la viser
	jeu.pieton.placer(pont.commande.global_position + Vector3(0.9, -pont.commande.global_position.y, 0.6), 0.0)
	jeu.pieton.regarder(pont.commande.global_position)
	await _images(3)
	var vise := jeu.interactions.cible != null and jeu.interactions.cible.nom == "pont"
	await _appuyer("interagir")
	var t_montee := 0.0
	while not pont.est_leve() and t_montee < 12.0:
		await _images(1)
		t_montee += 1.0 / 60.0
	var hauteur_voiture := v.position.y
	# le joueur peut-il se tenir sous la voiture ?
	var bloque := jeu.pieton.test_move(Transform3D(Basis(), Vector3(v.position.x + 1.2, 0.0, v.position.z)), Vector3(-1.2, 0, 0))
	# on redescend
	await _appuyer("interagir")
	var t_descente := 0.0
	await _images(2)
	while pont.en_mouvement() and t_descente < 12.0:
		await _images(1)
		t_descente += 1.0 / 60.0
	await _images(30)   # la voiture se repose sur ses roues
	var ok := vise and pont.hauteur == 0.0 and hauteur_voiture > 1.7 and not bloque and t_montee < 7.0 and absf(v.position.y) < 0.01
	return [ok, "voiture posée à %.2f / %.2f m du centre du pont ; commande visée : %s ; montée à %.2f m en %.1f s ; passage dessous : %s ; redescendue en %.1f s" % [
		ecart.x, ecart.y, "oui" if vise else "non", hauteur_voiture, t_montee, "libre" if not bloque else "bloqué", t_descente]]


# ═══════════ Vidange complète ═══════════

## Le piéton se place près d'un point et le vise.


func _test_vidange() -> Array:
	var a := jeu.atelier
	var g := jeu.garage
	var j: Array[String] = []
	var argent0 := Partie.argent
	# 1. le client arrive en voiture (pilote automatique), se gare, va au comptoir
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	await _appuyer("voiture")   # le joueur descend de sa propre voiture
	a.prochain_client = 0.0
	var t := 0.0
	while a.e.phase != "accueil" and t < 60.0:
		await _images(1)
		t += 1.0 / 60.0
	var vc := a.voiture_client
	if a.e.phase != "accueil":
		return [false, "le client n'est pas arrivé (phase %s)" % a.e.phase]
	var arrivee := "client garé dans la cour en %.0f s" % t
	while a.client.en_marche() and t < 90.0:
		await _images(1)
		t += 1.0 / 60.0
	# 2. comptoir : accepter
	if not await _geste(g.comptoir, "comptoir", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "comptoir : " + "; ".join(j)]
	if a.e.phase != "travail":
		return [false, "le travail n'a pas été accepté"]
	# 3. fournitures à l'étagère
	if not await _geste(g.etagere, "etagere", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "étagère : " + "; ".join(j)]
	# 4. monter dans la voiture du client et la conduire sur le pont
	jeu.pieton.placer(vc.global_position + vc.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	if jeu.voiture_conduite != vc:
		return [false, "impossible de monter dans la voiture du client"]
	var c := Garage.CENTRE_PONT
	await _conduire(vc, [Vector3(c.x + 1.2, 0, -17.0), Vector3(c.x, 0, c.z + 3.0), Vector3(c.x, 0, c.z + 0.1)])
	await _images(20)
	if g.pont.voiture_en_place() != vc:
		return [false, "voiture du client mal placée sur le pont (%.2f, %.2f)" % [vc.position.x - c.x, vc.position.z - c.z]]
	await _appuyer("voiture")
	# 5. lever le pont
	if not await _geste(g.pont.commande, "pont", 0.0, j, Vector3(1, 0, 0.6)):
		return [false, "pont : " + "; ".join(j)]
	await _images(int(6.0 * 60))
	if not g.pont.est_leve():
		return [false, "le pont n'est pas monté"]
	# 6. bac : le prendre, le poser sous le carter
	if not await _geste(g.rangement_bac, "bac:prendre", 0.0, j, Vector3(1, 0, 0)):
		return [false, "bac : " + "; ".join(j)]
	var sous: Node3D = a._sous_carter
	if not await _geste(sous, "bac:poser", 0.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bac : " + "; ".join(j)]
	# 7. bouchon de vidange (2 s au cliquet), l'huile coule 9 s
	var pv: Node3D = a._points["vidange"]
	var pf: Node3D = a._points["filtre"]
	if not await _geste(pv, "voiture:bouchon", 2.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bouchon : " + "; ".join(j)]
	if not a.e.coule:
		return [false, "l'huile ne coule pas après le bouchon"]
	# 8. pendant que ça coule : le filtre (dévisser 1,8 s, huiler 0,7 s, visser 1,3 s)
	for geste: float in [1.8, 0.7, 1.3]:
		if not await _geste(pf, "voiture:filtre", geste, j, Vector3(-1, 0, 0.3), 1.0):
			return [false, "filtre : " + "; ".join(j)]
	if a.e.filtre != "neuf":
		return [false, "filtre non remplacé (%s)" % a.e.filtre]
	t = 0.0
	while a.e.coule and t < 15.0:
		await _images(1)
		t += 1.0 / 60.0
	# 9. revisser le bouchon au couple, retirer et vider le bac
	if not await _geste(pv, "voiture:bouchon", 1.6, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bouchon (remontage) : " + "; ".join(j)]
	if not await _geste(sous, "bac:poser", 0.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "retrait du bac : " + "; ".join(j)]
	# 10. baisser le pont
	if not await _geste(g.pont.commande, "pont", 0.0, j, Vector3(1, 0, 0.6)):
		return [false, "pont (baisser) : " + "; ".join(j)]
	await _images(int(6.0 * 60))
	if g.pont.hauteur > 0.0:
		return [false, "le pont n'est pas redescendu"]
	# 11. capot, bouchon de remplissage, verser ≈ 4 l en maintenant E, jauge, refermer
	var pc: Node3D = a._points["capot"]
	var pr: Node3D = a._points["remplissage"]
	var pj: Node3D = a._points["jauge"]
	if not await _geste(pc, "voiture:capot", 0.0, j, Vector3(0, 0, -1), 1.4):
		return [false, "capot : " + "; ".join(j)]
	await _images(60)
	if not await _geste(pr, "voiture:remplissage", 0.5, j, Vector3(0.3, 0, -1), 0.9):
		return [false, "bouchon de remplissage : " + "; ".join(j)]
	await _viser(pr, 0.9, Vector3(0.3, 0, -1))
	if _nom_cible() != "voiture:verser":
		return [false, "on ne peut pas verser (cible %s)" % _nom_cible()]
	Input.action_press("interagir")
	t = 0.0
	while float(a.e.verse) < a.capacite and t < 15.0:
		await _images(1)
		t += 1.0 / 60.0
	Input.action_release("interagir")
	await _images(3)
	var verse := float(a.e.verse)
	if not await _geste(pj, "voiture:jauge", 0.0, j, Vector3(-0.3, 0, -1), 0.9):
		return [false, "jauge : " + "; ".join(j)]
	if not await _geste(pr, "voiture:remplissage", 0.5, j, Vector3(0.3, 0, -1), 0.9):
		return [false, "refermer le remplissage : " + "; ".join(j)]
	if not await _geste(pc, "voiture:capot", 0.0, j, Vector3(0, 0, -1), 1.4):
		return [false, "fermer le capot : " + "; ".join(j)]
	# 12. ramener la voiture dans la cour (marche arrière), descendre
	jeu.pieton.placer(vc.global_position + vc.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	vc.commande_externe = {"gaz": -0.5, "volant": 0.0}
	t = 0.0
	while vc.position.z < -12.5 and t < 20.0:
		await _images(1)
		t += 1.0 / 60.0
	vc.commande_externe = {"gaz": 0.6, "volant": 0.0}   # freine (en marche arrière, l'avant freine)
	await _images(40)
	vc.commande_externe = {}
	await _images(20)
	await _appuyer("voiture")
	# 13. rendre la voiture au comptoir et encaisser
	var manque := a.manque()
	if not await _geste(g.comptoir, "comptoir", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "rendre : " + "; ".join(j) + " (manque : %s)" % manque]
	var gain := Partie.argent - argent0
	var ok: bool = gain > 19.0 and a.e.phase == "depart"
	return [ok, "%s ; travail accepté au comptoir ; pont levé ; vidange, filtre, bouchon ; %s l versés ; jauge lue ; voiture rendue dans la cour : +%s (part 55 %% de 36,17 € + pourboire)" % [
		arrivee, String.num(verse, 2), Partie.euros(gain)]]
