extends Node
## Longue séance à deux : l'hôte et l'invité, deux vrais jeux dans deux moteurs, chacun avec sa partie et son enregistrement automatique.
## Chacun travaille ; l'invité quitte et revient, l'hôte enregistre, ferme et rouvre, puis chaque jeu est coupé net une fois.
##   outils/longue_a_deux.sh [--jours=5] [--metier=meca|patron] [--theme=travail|garage|tuning|police] [--reseau=degrade]
##   code 1 s'il y a quelque chose à voir. « degrade » : un relais (outils/relais_degrade.py) retarde, perd et mélange les paquets.
## Les deux jeux doivent dire la même chose (heure, voitures, réserve, mains, expérience, réputation), chaque paie doit arriver une seule
## fois, rien ne doit se perdre à la fermeture ni grossir de jour en jour, et aucun message ne doit être refusé.

const ALLURE := 4.0                ## minutes de jeu par seconde
const MATIN := 480.0

var hote: Partenaire
var invite: Partenaire
var dossier := ""
var metier := "meca"
var fautes: Array[String] = []
var _vies := 0                     ## lancements, pour nommer les journaux
var _dues := {}                    ## toutes les paies dues par l'hôte
var _depart := {}                  ## argent de chacun au départ
var _releves: Array = []
var _relais := -1                  ## réseau dégradé : programme entre les deux jeux
var _accords: Array[float] = []    ## temps mis par les deux jeux pour dire la même chose, à chaque comparaison (s)
var _apports := 0.0                ## ce que l'invité a mis dans des garages communs


func _ready() -> void:
	_derouler.call_deferred()


func _option(nom: String, defaut: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % nom):
			return a.get_slice("=", 1)
	return defaut


func _dire(t: String) -> void:
	print(t)


func _faute(t: String) -> void:
	fautes.append(t)
	print("  ⚠ ", t)


func _attendre(s: float) -> void:
	await get_tree().create_timer(s).timeout


# ═══════════ Les deux jeux ═══════════

func _lancer(qui: String) -> Partenaire:
	_vies += 1
	var p := Partenaire.new()
	p.scene = "res://tests/cadre/joueur_longue.tscn"
	p.moteur = ["--log-file", dossier.path_join("%02d_%s.log" % [_vies, qui])]
	p.options.assign(["--sans-menu"] + (["--police"] if _option("theme", "") == "police" else []))
	OS.set_environment("XDG_DATA_HOME", dossier.path_join(qui))      # chacun son ordinateur : partie, réglages
	add_child(p)
	if not await p.lancer():
		_faute("%s ne démarre pas" % qui)
	for i in 100:                                # partie reprise
		if (await p.dire("photo")) is Dictionary:
			break
	await _attendre(1.0)
	return p


func _photo(p: Partenaire) -> Dictionary:
	var d: Variant = await p.dire("photo")
	if d is Dictionary:
		if p == hote:
			for id: String in d.dues:
				if _dues.get(id, 1.0) != 0.0:
					_dues[id] = d.dues[id]
		return d
	_faute("%s ne répond plus" % ("l'hôte" if p == hote else "l'invité"))
	return {}


func _reunir() -> void:
	var c: Dictionary = await hote.dire("lire")
	var acces: Dictionary
	if c.etat == "seul":
		acces = await hote.dire("heberger", ["Léa"])
		await _attendre(0.5)
		acces.code = (await hote.dire("acces")).code
	else:
		acces = await hote.dire("acces")
	await invite.dire("rejoindre", ["127.0.0.1:%d" % _relayer(int(acces.port)), acces.code, "Tom"])
	var d := await invite.attendre(func(x: Dictionary) -> bool: return x.etat == "a_deux", 20.0)
	if d.is_empty():
		_faute("l'invité n'arrive pas : %s" % [(await invite.dire("lire")).message])
	await _attendre(3.0)
	await _au_travail()


## Port où l'invité doit frapper : celui de l'hôte, ou le relais qui abîme la liaison.
func _relayer(port: int) -> int:
	if _option("reseau", "") != "degrade":
		return port
	if _relais > 0:
		OS.kill(_relais)
	var ici := 30000 + randi() % 20000
	_relais = OS.create_process("sh", ["-c", "exec python3 outils/relais_degrade.py %d %d >> '%s'" % [ici, port, dossier.path_join("relais.txt")]])
	OS.delay_msec(400)
	return ici


var _tache := "travailler"         ## ce que font les deux joueurs entre deux épreuves (ordre du pilote)

func _au_travail() -> void:
	if _tache != "travailler":
		for p: Partenaire in [hote, invite]:
			if _tache != "":
				await p.dire(_tache, [true])
		return
	for p: Partenaire in [hote, invite]:
		var r: Variant = await p.dire("travailler", [true])
		if r != "":
			_faute("%s ne peut pas travailler : %s" % ["l'hôte" if p == hote else "l'invité", r])


## Laisse vivre jusqu'à cette heure.
func _jusqu_a(minute: float) -> void:
	var fin := Time.get_ticks_msec() + 400000
	while Time.get_ticks_msec() < fin:
		var d := await _photo(hote)
		if d.is_empty() or d.minute >= minute:
			return
		await _attendre(0.5)
	_faute("l'heure n'avance plus")


# ═══════════ Comparer ═══════════

## Ce qui diffère entre les deux jeux. Ils vivent : un écart ne compte que s'il dure.
func _ecarts(h: Dictionary, g: Dictionary) -> Array[String]:
	var l: Array[String] = []
	if h.jour != g.jour or absf(h.minute - g.minute) > ALLURE * (1.5 if _relais < 0 else 3.0):
		l.append("heure : j%d %.0f / j%d %.0f" % [h.jour, h.minute, g.jour, g.minute])
	for id: String in h.ordres:
		if not g.ordres.has(id):
			l.append("voiture %s (%s) absente chez l'invité" % [id, h.ordres[id].etat])
			continue
		for k: String in h.ordres[id]:
			if k == "place":
				var p: Array = h.ordres[id].place
				var q: Array = g.ordres[id].place
				if p.size() != q.size() or not p.is_empty() and Vector2(p[0], p[1]).distance_to(Vector2(q[0], q[1])) > 1.5:
					l.append("voiture %s, place : %s / %s" % [id, p, q])
			elif h.ordres[id][k] != g.ordres[id][k]:
				l.append("voiture %s, %s : %s / %s" % [id, k, h.ordres[id][k], g.ordres[id][k]])
	for id: String in g.ordres:
		if not h.ordres.has(id):
			l.append("voiture %s (%s) seulement chez l'invité" % [id, g.ordres[id].etat])
	for quoi: String in ["tuning", "societes"]:
		for id: String in h[quoi]:
			if not g[quoi].has(id):
				l.append("%s %s absent chez l'invité" % [quoi, id])
				continue
			for k: String in h[quoi][id]:
				if JSON.stringify(h[quoi][id][k], "", true) != JSON.stringify(g[quoi][id].get(k), "", true):
					l.append("%s %s, %s : %s / %s" % [quoi, id, k, h[quoi][id][k], g[quoi][id].get(k)])
		for id: String in g[quoi]:
			if not h[quoi].has(id):
				l.append("%s %s seulement chez l'invité" % [quoi, id])
	for k: String in ["zone", "stock", "cmd", "mains"]:
		if h[k] != g[k]:
			l.append("%s : %s / %s" % [k, h[k], g[k]])
	for k: String in ["rep", "xp"]:
		if absf(h[k] - g[k]) > 0.02:
			l.append("%s : %.2f / %.2f" % [k, h[k], g[k]])
	return l


func _comparer(quand: String) -> void:
	var l: Array[String] = []
	var h := {}
	var g := {}
	var durent := {}
	var t0 := Time.get_ticks_msec()
	for i in 24:
		h = await _photo(hote)
		g = await _photo(invite)
		if h.is_empty() or g.is_empty():
			return
		l = _ecarts(h, g)
		for x in l:
			durent[x] = int(durent.get(x, 0)) + 1
		if l.is_empty():
			_accords.append((Time.get_ticks_msec() - t0) / 1000.0)
			break
		await _attendre(0.25)
	var tenaces := l.filter(func(x: String) -> bool: return durent[x] >= 20)
	if not tenaces.is_empty():
		_faute("%s : les deux jeux diffèrent : %s" % [quand, " | ".join(tenaces)])
	await _comptes(quand, h, g)
	_dire("%s · j%d %02d:%02d · %d voitures · rendues %s · hôte %.2f € (garage %.0f €), invité %.2f € · réputation %.1f · hôte « %s », invité « %s »" % [quand, h.jour, int(h.minute) / 60, int(h.minute) % 60, h.ordres.size(),
		h.rendues, h.argent, h.jeu.compte, g.argent, h.rep, h.texte, g.texte])


## Chaque paie due est arrivée, une seule fois.
func _comptes(quand: String, h: Dictionary, g: Dictionary) -> void:
	for i in 12:
		if (h.en_attente as Dictionary).is_empty() or h.etat != "a_deux":
			break
		await _attendre(0.5)
		h = await _photo(hote)
		g = await _photo(invite)
	var du := 0.0
	for id: String in _dues:
		if not id in g.recues:
			_faute("%s : paie de %.2f € jamais arrivée" % [quand, _dues[id]])
		du += _dues[id]
	var eu: float = g.argent - _depart.invite + _apports
	if absf(eu - du) > 0.02:
		_faute("%s : l'invité a touché %.2f € pour %.2f € dus" % [quand, eu, du])
	if absf(g.disque.argent - g.argent) > 0.02:
		_faute("%s : argent de l'invité sur le disque %.2f €, en main %.2f €" % [quand, g.disque.argent, g.argent])


func _releve(nom: String) -> void:
	for p: Partenaire in [hote, invite]:
		var d := await _photo(p)
		if d.is_empty():
			continue
		d.qui = "hôte" if p == hote else "invité"
		d.vie = p.pid
		_releves.append(d)
		_dire("  %-8s %-7s objets %6d · nœuds %5d (orphelins %d) · %6.1f Mo · pire image %4.0f ms · messages refusés %d" % [nom, d.qui, d.objets, d.noeuds, d.orphelins, d.memoire, d.pire, d.refuses])
		if d.attentes[0] > 0:
			_dire("  réponses de l'hôte : %d demandes, %.2f s en moyenne, %.2f au plus (3 : restée sans réponse)" % [d.attentes[0], d.attentes[2], d.attentes[1]])
		if d.refuses > 0:
			_faute("%s : %d message(s) refusé(s) chez %s" % [nom, d.refuses, d.qui])


func _nuit(_numero: int) -> void:
	var j := int((await _photo(hote)).jour)
	await _jusqu_a(1141.0)
	await invite.attendre(func(x: Dictionary) -> bool: return float(x.minute) >= 1141.0, 5.0)      # un gros travail avance l'heure d'un coup : l'invité l'apprend un peu après
	await invite.dire("se_coucher")
	await hote.dire("se_coucher")
	var d := await invite.attendre(func(x: Dictionary) -> bool: return int(x.jour) == j + 1, 20.0)
	if d.is_empty():
		_faute("la nuit %d ne passe pas" % j)
	await _attendre(2.0)
	await _au_travail()


# ═══════════ Les coupures ═══════════

## Ce que l'on retrouve après un nouveau lancement, comparé à ce que l'on avait.
## L'hôte qui ferme emporte les pièces que l'invité avait en main : elles reviennent à l'étagère. Un client qui se garait est à l'accueil.
func _retrouve(quand: String, avant: Dictionary, apres: Dictionary, minutes := 6.0) -> void:
	for m: String in avant.mains:
		if m.begins_with("neuve:"):
			avant.stock[m.get_slice(":", 1)] = int(avant.stock.get(m.get_slice(":", 1), 0)) + 1
	for o: Dictionary in avant.ordres.values() + apres.ordres.values():
		if o.etat == "arrivee":
			o.etat = "accueil"
	if absf(apres.argent - avant.argent) > 0.02:
		_faute("%s : argent %.2f € avant, %.2f € après" % [quand, avant.argent, apres.argent])
	if absf(apres.xp_moi - avant.xp_moi) > 0.5:
		_faute("%s : expérience %.1f avant, %.1f après" % [quand, avant.xp_moi, apres.xp_moi])
	if apres.jour != avant.jour or absf(apres.minute - avant.minute) > minutes + ALLURE * 3.0:
		_faute("%s : j%d %.0f avant, j%d %.0f après" % [quand, avant.jour, avant.minute, apres.jour, apres.minute])
	if str(avant.ordres.keys()) != str(apres.ordres.keys()):
		_faute("%s : voitures %s avant, %s après" % [quand, avant.ordres.keys(), apres.ordres.keys()])
	elif str(avant.ordres.values().map(func(o: Dictionary) -> Array: return [o.etat, o.done])) != str(apres.ordres.values().map(func(o: Dictionary) -> Array: return [o.etat, o.done])):
		_faute("%s : travaux %s avant, %s après" % [quand, avant.ordres, apres.ordres])
	if avant.stock.hash() != apres.stock.hash() and avant.stock.keys().any(func(k: String) -> bool: return int(avant.stock[k]) != int(apres.stock.get(k, 0))):
		_faute("%s : réserve %s avant, %s après" % [quand, avant.stock, apres.stock])


## L'invité vient de rendre une voiture (ou l'heure est passée) : le moment où une coupure fait le plus de dégâts.
func _jusqu_a_sa_voiture(limite: float) -> void:
	await hote.dire("travailler", [false])      # les clients suivants sont pour lui
	var avant: float = (await _photo(hote)).rendues.g
	while true:
		var d := await _photo(hote)
		if d.is_empty() or d.minute >= limite or d.rendues.g > avant:
			_dire("  coupure à %02d:%02d, %s" % [int(d.get("minute", 0)) / 60, int(d.get("minute", 0)) % 60, "l'invité vient de rendre une voiture" if d.get("rendues", {}).get("g", 0) > avant else "rien de particulier"])
			return


func _absence(j: int, de: float, a: float) -> void:
	await _jusqu_a(de)
	var avant := await _photo(invite)
	await invite.dire("quitter_a_deux")
	await _attendre(1.5)
	var chez_lui := await _photo(invite)
	_dire("  l'invité rentre chez lui : j%d, %.2f €, expérience %.1f → %.1f" % [chez_lui.jour, chez_lui.argent, avant.xp_moi, chez_lui.xp_moi])
	if absf(chez_lui.argent - avant.argent) > 0.02 or absf(chez_lui.xp_moi - avant.xp_moi) > 1.0:
		await _comptes("jour %d, invité parti" % j, await _photo(hote), chez_lui)
	await _jusqu_a(a)
	await _reunir()
	await _comparer("jour %d, invité revenu" % j)


func _fin(p: Partenaire, brutal: bool) -> void:
	if brutal:
		p.tuer()
	else:
		await p.dire("quitter_jeu")
	for i in 200:
		if not p.vivant():
			break
		await _attendre(0.1)
	if p.vivant():
		_faute("un jeu ne se ferme pas")
		p.tuer()
	remove_child(p)
	p.queue_free()


func _derouler() -> void:
	dossier = _option("dossier", "")
	metier = _option("metier", "meca")
	var jours := int(_option("jours", "5"))
	hote = await _lancer("hote")
	invite = await _lancer("invite")
	if _option("theme", "") == "reprise":
		await _reprise(jours)
		await _terminer()
		return
	await hote.dire("s_installer", [metier, 2000.0])
	await invite.dire("s_installer", ["", 777.0])
	_depart = {"hote": 2000.0, "invite": 777.0}
	await hote.dire("regler_allure", [ALLURE])
	match _option("theme", "travail"):
		"garage": await _garage(jours)
		"tuning": await _tuning(jours)
		"police": await _police(jours)
		_: await _travail(jours)
	await _terminer()


func _terminer() -> void:
	for p: Partenaire in [hote, invite]:
		var d := await _photo(p)
		_dire("mouvements d'argent de %s : %s" % ["l'hôte" if p == hote else "l'invité", d.mouvements])
		_dire("  dits : %s" % [(await p.dire("dits")).slice(-60)])
	for p: Partenaire in [hote, invite]:
		await p.dire("enregistrer")
		await _fin(p, false)
	if _relais > 0:
		OS.kill(_relais)
	_dire("accord des deux jeux, à chaque comparaison : %.1f s en moyenne, %.1f au plus ; sur %d" % [_accords.reduce(func(t: float, x: float) -> float: return t + x, 0.0) / maxi(1, _accords.size()), _accords.max() if not _accords.is_empty() else 0.0, _accords.size()])
	_dire("LONGUE SÉANCE À DEUX : %s" % ("rien à signaler" if fautes.is_empty() else "%d point(s)\n · %s" % [fautes.size(), "\n · ".join(fautes)]))
	get_tree().quit(0 if fautes.is_empty() else 1)


## Cinq jours de réparations, départs, fermeture et coupures.
func _travail(jours: int) -> void:
	await _reunir()
	for j in range(int(_option("premier", "1")), jours + 1):
		_dire("── Jour %d" % j)
		await _jusqu_a(600.0)
		await _comparer("jour %d, matin" % j)
		if j == 2:
			await _absence(j, 640.0, 760.0)
		elif j == 3:
			await _absence(j, 820.0, 900.0)
		elif j == 4:
			await _jusqu_a(700.0)
			await hote.dire("travailler", [false])
			await invite.dire("travailler", [false])
			await hote.dire("enregistrer")
			var avant := await _photo(hote)
			await _fin(hote, false)
			hote = await _lancer("hote")
			_retrouve("hôte rouvert", avant, await _photo(hote))
			var seul := await invite.attendre(func(x: Dictionary) -> bool: return x.etat == "seul", 20.0)
			_dire("  l'hôte ferme et rouvre ; dit à l'invité : « %s »" % seul.get("message", "?"))
			await hote.dire("regler_allure", [ALLURE])
			await _reunir()
			await _comparer("jour %d, hôte rouvert" % j)
		elif j == 5:
			await _jusqu_a_sa_voiture(840.0)
			var avant := await _photo(invite)
			await _fin(invite, true)
			invite = await _lancer("invite")
			var apres := await _photo(invite)
			_dire("  l'invité est coupé net : %.2f € avant, %.2f € après ; expérience %.1f → %.1f" % [avant.argent, apres.argent, avant.xp_moi, apres.xp_moi])
			if apres.xp_moi < avant.xp_moi - 1.0:
				_faute("invité coupé net : %.1f points d'expérience perdus" % (avant.xp_moi - apres.xp_moi))
			var h := await hote.attendre(func(x: Dictionary) -> bool: return x.etat == "attente", 30.0)
			if h.is_empty():
				_faute("l'hôte n'a pas vu partir l'invité")
			await _reunir()
			await _comparer("jour %d, invité coupé puis revenu" % j)
			await _jusqu_a_sa_voiture(1120.0)
			avant = await _photo(hote)
			await _fin(hote, true)
			hote = await _lancer("hote")
			apres = await _photo(hote)
			_dire("  l'hôte est coupé net : j%d %.0f, %.2f €, rép. %.1f, %d voitures → j%d %.0f, %.2f €, rép. %.1f, %d voitures" % [avant.jour, avant.minute, avant.argent, avant.rep, avant.ordres.size(),
				apres.jour, apres.minute, apres.argent, apres.rep, apres.ordres.size()])
			await invite.attendre(func(x: Dictionary) -> bool: return x.etat == "seul", 30.0)
			await hote.dire("regler_allure", [ALLURE])
			await _reunir()
			await _comparer("jour %d, hôte coupé puis revenu" % j)
		await _jusqu_a(1020.0)
		await _comparer("jour %d, soir" % j)
		await _releve("jour %d" % j)
		await _nuit(j)


# ═══════════ Tuning ═══════════

func _tuning(jours: int) -> void:
	_tache = "preparer"
	await hote.dire("s_installer_tuning")
	await _reunir()
	var creees := 0
	for j in range(int(_option("premier", "1")), jours + 1):
		_dire("── Jour %d" % j)
		for etape: Array in [[560.0, "matin"], [780.0, "midi"], [900.0, "après-midi"], [1020.0, "soir"]]:
			var d := await _photo(hote)
			for i in maxi(0, 3 - d.tuning.size()):
				creees += 1 if str(await hote.dire("client_tuning")) != "" else 0
			await _jusqu_a(etape[0])
			await _comparer("jour %d, %s" % [j, etape[1]])
			d = await _photo(hote)
			_dire("    commandes %s · créées %d" % [d.tuning.values().map(func(o: Dictionary) -> String: return "%s étape %d (%s)" % [o.status, o.step, o.resp]), creees])
			if j == 2 and etape[1] == "midi":
				await _absence(j, 800.0, 840.0)
			elif j == 3 and etape[1] == "midi":
				var avant := await _photo(invite)
				await _fin(invite, true)
				invite = await _lancer("invite")
				var apres := await _photo(invite)
				_dire("  l'invité est coupé net : %.2f € → %.2f €, expérience %.1f → %.1f" % [avant.argent, apres.argent, avant.xp_moi, apres.xp_moi])
				await hote.attendre(func(x: Dictionary) -> bool: return x.etat == "attente", 30.0)
				await _reunir()
				await _comparer("jour 3, invité coupé puis revenu")
		await _releve("jour %d" % j)
		await _nuit(j)


# ═══════════ Garage en commun ═══════════

const G := "garage5"

func _societe(p: Partenaire) -> Dictionary:
	return (await _photo(p)).get("societes", {}).get(G, {})


## Attend une condition sur la société vue par les deux.
func _quand(quoi: String, condition: Callable) -> bool:
	for i in 40:
		var h := await _societe(hote)
		var g := await _societe(invite)
		if condition.call(h) and condition.call(g):
			return true
		await _attendre(0.25)
	_faute("garage commun : %s (hôte %s ; invité %s)" % [quoi, await _societe(hote), await _societe(invite)])
	return false


func _acheter(par_l_hote: bool) -> void:
	var avant_h := await _photo(hote)
	var avant_g := await _photo(invite)
	if par_l_hote:
		await hote.dire("associe", ["proposer", G, 14000.0])
		await invite.attendre(func(_x: Dictionary) -> bool: return true)
		for i in 40:
			if (await invite.dire("associe", ["lire"])).offre.get("lui", 0.0) == 14000.0:
				break
			await _attendre(0.1)
		await invite.dire("associe", ["repondre", G, 9000.0])
	else:
		await invite.dire("associe", ["proposer", G, 9000.0])
		for i in 40:
			if (await hote.dire("associe", ["lire"])).offre.get("lui", 0.0) == 9000.0:
				break
			await _attendre(0.1)
		await hote.dire("associe", ["repondre", G, 14000.0])
	await _quand("acheté", func(s: Dictionary) -> bool: return not s.is_empty())
	await _attendre(1.0)
	var h := await _photo(hote)
	var g := await _photo(invite)
	_apports += 9000.0
	if absf(avant_h.argent - h.argent - 14000.0) > 0.02 or absf(avant_g.argent - g.argent - 9000.0) > 0.02:
		_faute("achat : hôte %.2f → %.2f, invité %.2f → %.2f" % [avant_h.argent, h.argent, avant_g.argent, g.argent])
	_ops_avant = float(h.operations.get(G, 0.0)) - float(h.societes.get(G, {}).get("compte", 0.0))
	_dire("  garage acheté à deux, proposé par %s" % ("l'hôte" if par_l_hote else "l'invité"))


var _ops_avant := 0.0

## Le solde du garage est la somme de ses mouvements : rien ne s'ajoute ni ne se perd.
func _solde(quand: String) -> void:
	var h := await _photo(hote)
	if h.societes.has(G) and absf(float(h.operations.get(G, 0.0)) - _ops_avant - float(h.societes[G].compte)) > 0.05:
		_faute("%s : solde %.2f €, mouvements %.2f €" % [quand, h.societes[G].compte, float(h.operations.get(G, 0.0)) - _ops_avant])


## Les deux proposent au même instant : une seule proposition vaut, la même chez les deux. Puis celui qui doit accepte.
func _proposer_ensemble(quoi: String, h: Array, g: Array) -> void:
	hote.dire("gerer", h)
	await invite.dire("associe", g)
	if await _quand("%s, deux propositions au même instant" % quoi, func(s: Dictionary) -> bool: return not s.get("prop", {}).is_empty()):
		var p: Dictionary = (await _societe(hote)).prop
		_dire("  %s proposé par les deux à la fois : retenu « %s »" % [quoi, p.txt])
		if p.par == "h":
			await invite.dire("associe", ["acc", G, 0.0, "", p.n])
		else:
			await hote.dire("gerer", ["acc", G, 0.0, "", p.n])
		await _quand("%s accepté" % quoi, func(s: Dictionary) -> bool: return s.get("prop", {}).is_empty())


func _garage(jours: int) -> void:
	await hote.dire("riche", [60000.0])
	await invite.dire("riche", [30000.0])
	_depart = {"hote": 60000.0, "invite": 30000.0}
	await _reunir()
	for p: Partenaire in [hote, invite]:
		await p.dire("travailler", [false])
	await _acheter(true)
	if not await hote.dire("gerer", ["ouvrir", G]):
		_faute("l'hôte ne peut pas travailler au garage commun")
	await hote.dire("gerer", ["recette", G, 20000.0])
	await _proposer_ensemble("salaire", ["sal", G, 900.0, "h"], ["demander", G, 1100.0, "g"])
	await _proposer_ensemble("salaire", ["sal", G, 900.0, "h"], ["demander", G, 1100.0, "g"])
	await hote.dire("gerer", ["sal", G, 900.0, "h"])
	var s := await _societe(hote)
	if not s.prop.is_empty():
		await invite.dire("associe", ["acc", G, 0.0, "", s.prop.n])
	await invite.dire("associe", ["demander", G, 1100.0, "g"])
	await _attendre(1.0)
	s = await _societe(hote)
	if not s.prop.is_empty():
		await hote.dire("gerer", ["acc", G, 0.0, "", s.prop.n])
	await _quand("deux salaires", func(x: Dictionary) -> bool: return x.get("sal_h", 0.0) == 900.0 and x.get("sal_g", 0.0) == 1100.0)
	await _au_travail()
	for j in range(int(_option("premier", "1")), jours + 1):
		_dire("── Jour %d" % j)
		await _jusqu_a(660.0)
		await _comparer("jour %d, matin" % j)
		if j == 2:
			await _proposer_ensemble("dividendes", ["div", G, 1000.0], ["demander", G, 1500.0])
			# l'un retire sa proposition pendant que l'autre l'accepte : elle vaut, ou non, mais pareil pour les deux
			await hote.dire("gerer", ["div", G, 500.0])
			await _quand("proposée", func(x: Dictionary) -> bool: return not x.get("prop", {}).is_empty())
			var n: int = int((await _societe(hote)).get("prop", {}).get("n", 0))
			invite.dire("associe", ["acc", G, 0.0, "", n])
			await hote.dire("gerer", ["ref", G, 0.0, "", n])
			await _quand("retirée ou acceptée", func(x: Dictionary) -> bool: return x.get("prop", {}).is_empty())
			await _comparer("jour 2, dividendes")
		if j == 3:
			await hote.dire("travailler", [false])
			await invite.dire("travailler", [false])
			var avant := await _photo(invite)
			var r: Variant = await hote.dire("gerer", ["vendre", G])
			if r != "":
				_faute("vente refusée : %s" % r)
			await _quand("vendu", func(x: Dictionary) -> bool: return x.is_empty())
			await _attendre(1.0)
			_dire("  garage revendu par l'hôte : l'invité touche %.2f €" % ((await _photo(invite)).argent - avant.argent))
			await _comparer("jour 3, garage vendu")
			await _acheter(false)
			await hote.dire("gerer", ["ouvrir", G])
			await _attendre(1.0)
			await _au_travail()
			await _jusqu_a(840.0)
			await _comparer("jour 3, second garage")
			# l'hôte revend pendant que l'invité est coupé : sa part l'attend
			avant = await _photo(invite)
			await _fin(invite, true)
			await hote.dire("travailler", [false])
			await hote.dire("gerer", ["recette", G, 3000.0])
			await hote.dire("gerer", ["vendre", G])
			invite = await _lancer("invite")
			await hote.attendre(func(x: Dictionary) -> bool: return x.etat == "attente", 30.0)
			await _reunir()
			await _attendre(1.0)
			_dire("  revendu pendant qu'il était coupé : l'invité touche %.2f €" % ((await _photo(invite)).argent - avant.argent))
		await _solde("jour %d" % j)
		await _jusqu_a(1020.0)
		await _comparer("jour %d, soir" % j)
		await _releve("jour %d" % j)
		if j < 3:
			await hote.dire("gerer", ["echeance", G])
		if j == 2:                                  # le salaire de l'invité tombe pendant son absence
			await invite.dire("quitter_a_deux")
			await _jusqu_a(1141.0)
			await hote.dire("se_coucher")
			await _attendre(3.0)
			await _reunir()
		else:
			await _nuit(j)
		await _comparer("nuit %d passée" % j)
		await _solde("nuit %d" % j)


# ═══════════ Police ═══════════

func _phase(p: Partenaire, phases: Array, secondes := 60.0) -> Dictionary:
	var fin := Time.get_ticks_msec() + int(secondes * 1000.0)
	var d := {}
	while Time.get_ticks_msec() < fin:
		d = await _photo(p)
		if d.is_empty() or d.police.phase in phases:
			return d
		await _attendre(0.2)
	_faute("police : jamais %s (%s)" % [phases, d.get("police", {})])
	return d


func _sans_affaire(p: Partenaire, quand: String) -> void:
	var d := await _photo(p)
	if d.police.affaire:
		_faute("%s : la police cherche encore %s (%s)" % [quand, "l'hôte" if p == hote else "l'invité", d.police])


## Se laisse arrêter et paie ; rend [argent avant, après, avis].
func _amende(p: Partenaire) -> Array:
	var avant := await _photo(p)
	await p.dire("rouler", [0.0])
	await _phase(p, ["dialogue"], 90.0)
	var r: Dictionary = await p.dire("repondre_police", ["cooperer"])
	await _attendre(1.0)
	await p.dire("lacher_volant")
	var apres := await _photo(p)
	_dire("  amende de %s : %s, argent %.2f → %.2f, points %d → %d" % ["l'hôte" if p == hote else "l'invité", r.get("montant", "?"), avant.argent, apres.argent, avant.police.points, apres.police.points])
	return [avant.argent, apres.argent, r]


func _police(jours: int) -> void:
	await _reunir()
	for j in range(int(_option("premier", "1")), jours + 1):
		_dire("── Jour %d" % j)
		await _jusqu_a(560.0)
		await _comparer("jour %d, matin" % j)
		if j == 1:
			# l'invité recherché, pas l'hôte ; il s'enfuit, puis quitte la partie
			await invite.dire("se_faire_remarquer", [-40.0])
			await _attendre(1.0)
			await _sans_affaire(hote, "invité recherché")
			await invite.dire("rouler", [1.0])
			await _phase(invite, ["poursuite"], 40.0)
			var avant := await _photo(invite)
			await invite.dire("quitter_a_deux")
			await _attendre(2.0)
			await _sans_affaire(invite, "invité rentré chez lui en pleine poursuite")
			await invite.dire("lacher_volant")
			await _attendre(8.0)
			var chez_lui := await _photo(invite)
			if absf(chez_lui.argent - avant.argent) > 0.02 or chez_lui.police.points != 12 or chez_lui.police.dettes != 0:
				_faute("rentré chez lui : argent %.2f → %.2f, police %s" % [avant.argent, chez_lui.argent, chez_lui.police])
			await _reunir()
			await _comparer("jour 1, invité revenu")
		elif j == 2:
			# l'hôte arrêté et verbalisé, pas l'invité
			var g := await _photo(invite)
			await hote.dire("se_faire_remarquer", [-40.0])
			await _attendre(1.0)
			await _sans_affaire(invite, "hôte recherché")
			var l := await _amende(hote)
			if absf(l[0] - l[1] - float(l[2].get("montant", -1.0))) > 0.02:
				_faute("amende de l'hôte : %.2f € pour %s" % [l[0] - l[1], l[2].get("montant", "?")])
			if absf((await _photo(invite)).argent - g.argent) > 0.02:
				_faute("l'amende de l'hôte a touché l'invité")
			# puis l'invité : chez l'hôte, son argent et ses points restent dans sa partie
			await invite.dire("se_faire_remarquer", [-40.0])
			l = await _amende(invite)
			if absf(l[0] - l[1]) > 0.02:
				_faute("amende de l'invité prise chez l'hôte : %.2f €" % (l[0] - l[1]))
			await invite.dire("quitter_a_deux")
			await _attendre(2.0)
			var chez_lui := await _photo(invite)
			_dire("  chez lui ensuite : %s" % [chez_lui.police])
			await _reunir()
			await _comparer("jour 2, après les amendes")
		elif j == 3:
			# tous les deux à la fois ; l'hôte ferme sa partie pendant que l'invité est poursuivi
			await hote.dire("se_faire_remarquer", [-40.0])
			await invite.dire("se_faire_remarquer", [60.0])
			await invite.dire("rouler", [1.0])
			await hote.dire("rouler", [1.0])
			await _phase(invite, ["poursuite"], 40.0)
			await _phase(hote, ["poursuite"], 40.0)
			await hote.dire("quitter_a_deux")
			await invite.attendre(func(x: Dictionary) -> bool: return x.etat == "seul", 20.0)
			await _attendre(1.0)
			await _sans_affaire(invite, "hôte parti pendant que l'invité était poursuivi")
			if not (await _photo(hote)).police.affaire:
				_dire("  (l'hôte n'est plus recherché)")
			for p: Partenaire in [hote, invite]:
				await p.dire("rouler", [0.0])
			await _phase(hote, ["dialogue", ""], 120.0)
			await hote.dire("repondre_police", ["cooperer"])
			for p: Partenaire in [hote, invite]:
				await p.dire("lacher_volant")
			await _reunir()
			await _comparer("jour 3, après la double poursuite")
		await _au_travail()
		await _jusqu_a(1020.0)
		await _comparer("jour %d, soir" % j)
		await _releve("jour %d" % j)
		await _nuit(j)


# ═══════════ Parties d'une version précédente ═══════════

## Les deux parties données (--parties=dossier qui contient hote/ et invite/) : relues seules sans rien perdre, puis reprises à deux.
func _reprise(jours: int) -> void:
	for p: Partenaire in [hote, invite]:
		var l: Variant = await p.dire("relire")
		_dire("  partie de %s relue et réécrite : %d différence(s)" % ["l'hôte" if p == hote else "l'invité", (l as Array).size()])
		for x: String in l:
			_dire("    " + x)
	_depart = {"invite": (await _photo(invite)).argent}
	for id: String in (await _photo(invite)).recues:
		_dues[id] = 0.0                          # déjà touchées dans la partie d'avant
	await hote.dire("regler_allure", [ALLURE])
	await _reunir()
	for j in range(1, jours + 1):
		for heure: float in [700.0, 1020.0]:
			await _jusqu_a(heure)
			await _comparer("jour %d" % j)
		await _nuit(j)
