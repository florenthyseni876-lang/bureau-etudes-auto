extends Node
## Longue séance à deux : l'hôte et l'invité, deux vrais jeux dans deux moteurs, chacun avec sa partie et son enregistrement automatique.
## Chacun travaille ; l'invité quitte et revient, l'hôte enregistre, ferme et rouvre, puis chaque jeu est coupé net une fois.
##   outils/longue_a_deux.sh [--jours=5] [--metier=meca|patron]       code 1 s'il y a quelque chose à voir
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
	p.options = ["--sans-menu"]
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
			_dues.merge(d.dues, true)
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
	await invite.dire("rejoindre", ["127.0.0.1:%d" % acces.port, acces.code, "Tom"])
	var d := await invite.attendre(func(x: Dictionary) -> bool: return x.etat == "a_deux", 20.0)
	if d.is_empty():
		_faute("l'invité n'arrive pas : %s" % [(await invite.dire("lire")).message])
	await _attendre(3.0)
	await _au_travail()


func _au_travail() -> void:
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
	if h.jour != g.jour or absf(h.minute - g.minute) > ALLURE * 1.5:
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
	for i in 24:
		h = await _photo(hote)
		g = await _photo(invite)
		if h.is_empty() or g.is_empty():
			return
		l = _ecarts(h, g)
		for x in l:
			durent[x] = int(durent.get(x, 0)) + 1
		if l.is_empty():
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
	var eu: float = g.argent - _depart.invite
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
		if d.refuses > 0:
			_faute("%s : %d message(s) refusé(s) chez %s" % [nom, d.refuses, d.qui])


func _nuit(j: int) -> void:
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
	await hote.dire("s_installer", [metier, 2000.0])
	await invite.dire("s_installer", ["", 777.0])
	_depart = {"hote": 2000.0, "invite": 777.0}
	await hote.dire("regler_allure", [ALLURE])
	await _reunir()
	for j in range(1, jours + 1):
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
	for p: Partenaire in [hote, invite]:
		var d := await _photo(p)
		_dire("mouvements d'argent de %s : %s" % ["l'hôte" if p == hote else "l'invité", d.mouvements])
		_dire("  dits : %s" % [(await p.dire("dits")).slice(-60)])
	for p: Partenaire in [hote, invite]:
		await p.dire("enregistrer")
		await _fin(p, false)
	_dire("LONGUE SÉANCE À DEUX : %s" % ("rien à signaler" if fautes.is_empty() else "%d point(s)\n · %s" % [fautes.size(), "\n · ".join(fautes)]))
	get_tree().quit(0 if fautes.is_empty() else 1)
