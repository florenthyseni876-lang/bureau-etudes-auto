class_name GestesFreins
extends GestesTravail
## Gestes des ROUES et des FREINS (portage de js/46-meca-gestes.js : buildWheels, buildBrakes, buildDrum, pédale) :
##   écrous desserrés au sol (0,55 s chacun) · pont levé · écrous retirés (0,5 s, dans le bac magnétique) · roue déposée
##   (0,8 s) · vis de l'étrier (1 s) · étrier basculé (0,6 s) · plaquettes sorties (0,5 s) · piston repoussé (1,2 s) ·
##   plaquettes neuves (0,5 s) · [disque : vis du support (1,1 s), disque déposé puis neuf (0,6 s)] · étrier remis, vis ·
##   roue reposée · écrous vissés · pont baissé · serrage au couple en étoile (0,9 s) · pédale pompée (1,6 s).
## Freins arrière à tambour : tambour déposé (0,7 s), mâchoires (1,2 s, pinces), tambour reposé.
## Pneus (×4) : chaque roue déposée passe à la machine à pneus (2,2 s) ; quand les quatre ont un pneu neuf, les pneus
## usés sont déposés et les neufs posés (js/46 tiresCheck). La bande de roulement se voit : lisse et claire si usée,
## sombre et rainurée si neuve.
## Liaison au sol (amortisseurs, rotules, roulements, cardans avant) : les vraies pièces du châssis, une par côté.
## Une pièce d'essieu (plaq_av, disq_ar…) est déposée quand les deux côtés sont démontés, posée quand les deux côtés
## sont refaits (comme doDep / doPose de js/41, ici atelier.demonter / atelier.monter : temps, inventaire, facture).
## Note (js/46 MWG.malus) : une vis ou un écrou oublié dans le bac magnétique −1 (au plus −3).
## Repère : celui de la carrosserie (+X à gauche, +Z vers l'avant) ; coins 0 AvG, 1 AvD, 2 ArG, 3 ArD.

## Liaison au sol (js/46 CHS) : une pièce par côté, roue avant déposée. [déposer, poser, maintien, rayon]
const LIAISON := {
	"amort": ["Déposer l'amortisseur et son ressort", "Monter l'amortisseur neuf", 1.4, 0.1, "l'amortisseur"],
	"rotule": ["Déposer la rotule", "Monter la rotule neuve", 1.2, 0.045, "la rotule"],
	"roulement": ["Déposer le moyeu et extraire le roulement", "Presser le roulement neuf et remonter", 1.4, 0.05, "le roulement"],
	"cardan": ["Déposer le cardan", "Monter le cardan neuf", 1.3, 0.05, "le cardan"],
}
const COINS := ["AvG", "AvD", "ArG", "ArD"]
const NOMS_COINS := ["avant gauche", "avant droite", "arrière gauche", "arrière droite"]
const ANCRES := ["hubFL", "hubFR", "hubRL", "hubRR"]
const BAC_NOMS := {"ecrou": "écrou(s) de roue", "vis_et": "vis d'étrier", "vis_br": "vis de support d'étrier"}

var e := {}
var _coins: Array = []           ## visuels par coin : {groupe, disque_u, disque_n, etrier, plaq_u, plaq_n, piston, vis_et, vis_br, ecrous, roue_sol}
var _liaison_faite := []          ## pièces de liaison au sol déjà séparées du châssis
var _pedale: Node3D
var _liaison := {}               ## pièces du châssis séparées de la voiture (Carrosserie.separer_chassis)


static func pieces_prises() -> Array:
	return ["plaq_av", "plaq_ar", "disq_av", "disq_ar", "pneus"] + LIAISON.keys()


static func etat_neuf(nb_ecrous: int = 5) -> Dictionary:
	var w := []
	var b := []
	for i in 4:
		var n := []
		for _k in nb_ecrous:
			n.append(3)
		w.append({"n": n, "o": 0, "t": 0})
		b.append({"cb": [1, 1], "tl": 0, "pd": 0, "pi": 0, "br": [1, 1], "ds": 0, "dd": 0, "dsd": 0, "amort": 0, "rotule": 0, "roulement": 0, "cardan": 0})
	return {"phase": "aucun", "w": w, "b": b, "bac": {}, "pompe": false}


func _init() -> void:
	e = etat_neuf()


# ═══════════ Ce que l'atelier appelle ═══════════

func commencer() -> void:
	name = "GestesFreins_" + str(ordre.id)
	var c := voiture.carrosserie
	var nn := int(c.modele.roues.av.get("nn", 5))
	if (e.w[0].n as Array).size() != nn:
		e = etat_neuf(nn)
	e.phase = "travail"
	for i in 4:
		_coins.append(_construire_coin(i))
		_creer_roue_sol(i)
	_interactions()
	completer()


func completer() -> void:
	var ids := LIAISON.keys().filter(func(id: String) -> bool: return demande(id) and not _liaison_faite.has(id))
	if not ids.is_empty():
		_liaison = voiture.carrosserie.separer_chassis(ids)
		_liaison_faite.append_array(ids)
		for id: String in ids:
			for i in 2:
				if _liaison.has("%s:%d" % [id, i]):
					_interactions_liaison(id, i)
	# roues déjà déposées au panneau pendant la recherche de la panne : elles sont au sol, leurs écrous dans le bac
	for i in 4:
		var w: Dictionary = e.w[i]
		if int(ordre.st[_ax(i)]) == 1 and w.o == 0 and _a_faire(i) and (w.n as Array).all(func(x: int) -> bool: return x == 3):
			_deposer_roue(i)
	_visuels()


## Roue déposée d'un coup : ses écrous vont tous dans le bac.
func _deposer_roue(i: int) -> void:
	var w: Dictionary = e.w[i]
	_bac("ecrou", (w.n as Array).filter(func(x: int) -> bool: return x != 0).size())
	w.n = (w.n as Array).map(func(_x: int) -> int: return 0)
	w.o = 1


## Reposer au panneau visse les écrous ; le serrage au couple reste à faire, pont baissé.
func regler_essieu(ax: String, deposer: bool) -> String:
	var coins := [0, 1] if ax == "av" else [2, 3]
	if not deposer:
		for i: int in coins:
			var r := _frein_pret(i)
			if r == "" and _voulu("pneus") and int(e.w[i].get("t", 0)) == 0:
				r = "Montez d'abord le pneu neuf (machine à pneus)."
			if r != "":
				return r
	for i: int in coins:
		var w: Dictionary = e.w[i]
		if deposer:
			_deposer_roue(i)
		elif w.o == 1:
			_bac("ecrou", -(w.n as Array).count(0))
			w.n = (w.n as Array).map(func(_x: int) -> int: return 2)
			w.o = 0
	_maj_essieux()
	_visuels()
	return ""


func tient_essieu(ax: String) -> bool:
	return [0, 1].any(func(k: int) -> bool: return _concerne(k + (0 if ax == "av" else 2)))


func arreter() -> void:
	e.phase = "aucun"
	atelier.jeu.interactions.retirer_par_nom("freins:%s:" % ordre.id)
	if voiture and is_instance_valid(voiture):
		var c := voiture.carrosserie
		c.reunir_chassis()
		for i in 4:
			if i < c.freins.size():
				c.freins[i].visible = true
			c.jantes[i].visible = true
			_roue_maillage(i, false)
	for k: Dictionary in _coins:
		var bande: Dictionary = k.get("bande", {})
		for n: Node in [k.groupe, k.roue_sol, bande.get("usee"), bande.get("neuve")] + (k.ecrous as Array):
			if is_instance_valid(n):
				n.queue_free()
	queue_free()


func manque() -> String:
	for i in 4:
		if not _concerne(i):
			continue
		var w: Dictionary = e.w[i]
		var b: Dictionary = e.b[i]
		var nom: String = NOMS_COINS[i]
		var ax := _ax(i)
		if _a_faire(i) and w.o == 0:
			if (w.n as Array).has(3) and not leve():
				return "Desserrez au sol les écrous de la roue %s." % nom
			if not leve():
				return "Levez le pont."
			return "Retirez les écrous puis déposez la roue %s." % nom
		if w.o == 1:
			if _voulu("pneus") and int(w.get("t", 0)) == 0:
				return "Montez un pneu neuf sur la roue %s (machine à pneus)." % nom
			if _voulu("plaq_" + ax) and b.pd != 2:
				return ("Remplacez les mâchoires de frein %s (tambour déposé)." if _tambour(i) else "Remplacez les plaquettes %s (vis de l'étrier, étrier basculé, piston repoussé).") % nom
			if _voulu("disq_" + ax) and b.ds != 2:
				return "Remplacez le %s %s." % ["tambour" if _tambour(i) else "disque", nom]
			for id: String in LIAISON:
				if i < 2 and _voulu(id) and int(e.b[i].get(id, 0)) != 2:
					return "%s · %s." % [LIAISON[id][int(e.b[i].get(id, 0))], nom]
			var r := _frein_pret(i)
			if r != "":
				return r
			return "Reposez la roue %s." % nom
		if (w.n as Array).has(0):
			return "Vissez les écrous de la roue %s." % nom
		if (w.n as Array).has(2):
			return "Baissez le pont et serrez au couple, en étoile, les écrous de la roue %s." % nom if leve() else "Serrez au couple, en étoile, les écrous de la roue %s." % nom
	if e.pompe:
		return "Pompez la pédale de frein (pont baissé) : les plaquettes doivent revenir au contact."
	return ""


func suivant() -> Array[String]:
	var l: Array[String] = []
	var coins := range(4).filter(_concerne)
	var reste: bool = coins.any(func(i: int) -> bool: return e.w[i].o == 0 and _a_faire(i))
	for i: int in coins:
		if e.w[i].o == 0 and _a_faire(i) and (e.w[i].n as Array).has(3) and not leve():
			l.append("ecrou:%d" % i)
	if not l.is_empty():
		return l
	if reste or coins.any(func(i: int) -> bool: return e.w[i].o == 1 or (e.w[i].n as Array).has(0)):
		l.append("@lever")
	for i: int in coins:       # toutes les roues d'abord : un essieu se travaille des deux côtés
		if e.w[i].o == 0 and _a_faire(i):
			for j in (e.w[i].n as Array).size():
				if int(e.w[i].n[j]) > 0:
					l.append("ecrou:%d:%d" % [i, j])
			l.append("roue:%d" % i)
	if reste:
		return l
	for i: int in coins:
		if e.w[i].o == 1:
			l.append_array(_suivant_coin(i))
	for i: int in coins:
		if e.w[i].o == 0 and (e.w[i].n as Array).has(0):
			for j in (e.w[i].n as Array).size():
				if int(e.w[i].n[j]) == 0:
					l.append("ecrou:%d:%d" % [i, j])
	if l.size() > 1:
		return l
	if coins.any(func(i: int) -> bool: return (e.w[i].n as Array).has(2)) or e.pompe:
		l.append("@baisser")
	for i: int in coins:
		if (e.w[i].n as Array).has(2):
			l.append("ecrou:%d" % i)
	if e.pompe:
		l.append("pedale")
	return l


## Gestes d'un coin, roue déposée, dans l'ordre.
func _suivant_coin(i: int) -> Array[String]:
	var l: Array[String] = []
	var b: Dictionary = e.b[i]
	var ax := _ax(i)
	var plaq: bool = _voulu("plaq_" + ax) and b.pd != 2
	var disq: bool = _voulu("disq_" + ax) and b.ds != 2
	var vis := func(cle: String, tab: String, etat: int) -> void:
		for j in 2:
			if int(b[tab][j]) == etat:
				l.append("%s:%d:%d" % [cle, i, j])
	if _tambour(i):
		if b.ds == 0 and (plaq or disq):
			l.append("tambour:%d" % i)
		if b.ds == 1 and (plaq or b.pd == 1):
			l.append("machoires:%d" % i)
		if b.ds == 1:
			l.append("tambour:%d" % i)
	elif plaq or disq:
		if b.tl == 0:
			vis.call("vis_et", "cb", 1)
			l.append("etrier:%d" % i)
		if b.pd == 0:
			l.append("plaquettes:%d" % i)
		if disq:
			if b.ds == 0:
				vis.call("vis_br", "br", 1)
			l.append("disque:%d" % i)
		if b.ds == 1:
			return l          # le disque neuf d'abord
		if b.pi == 0:
			l.append("piston:%d" % i)
		l.append("plaquettes:%d" % i)
	if not plaq and not disq and not _tambour(i):
		vis.call("vis_br", "br", 0)
		if b.pd == 1:
			l.append_array(["piston:%d" % i, "plaquettes:%d" % i])
		if b.tl == 1:
			l.append("etrier:%d" % i)
		vis.call("vis_et", "cb", 0)
	if i < 2:
		for id: String in LIAISON:
			if _voulu(id) and int(b.get(id, 0)) != 2:
				l.append("%s:%d" % [id, i])
	if _voulu("pneus") and int(e.w[i].get("t", 0)) == 0:
		l.append("pneu:%d" % i)
	if not _a_faire(i) and _frein_pret(i) == "":
		l.append("roue:%d" % i)
	return l


func blocage() -> Array:
	var l := []
	var serres := 0
	for i in 4:
		serres += (e.w[i].n as Array).count(2)
	if serres > 0:
		l.append("des écrous de roue ne sont pas serrés au couple")
	for i in 4:
		if e.w[i].o == 1:
			l.append("la roue %s est déposée : levez le pont puis « Reposer la roue »" % NOMS_COINS[i])
			break
	if e.pompe:
		l.append("la pédale de frein n'a pas été pompée")
	return l


func raison_baisser() -> String:
	for i in 4:
		if e.w[i].o == 1:
			return "La roue %s est déposée : reposez-la avant de baisser le pont." % NOMS_COINS[i]
	return ""


func malus() -> float:
	var m := 0.0
	for k: String in e.bac:
		m += float(e.bac[k])
	return minf(3.0, m)


func remarques() -> Array:
	var l := []
	var parts := []
	for k: String in e.bac:
		if int(e.bac[k]) > 0:
			parts.append("%d %s" % [int(e.bac[k]), BAC_NOMS.get(k, k)])
	if not parts.is_empty():
		l.append("pièces oubliées dans le bac magnétique (%s)" % ", ".join(parts))
	return l


func etapes() -> Array:
	var l := []
	for ax: String in ["av", "ar"]:
		var coins := [0, 1] if ax == "av" else [2, 3]
		var nom := "avant" if ax == "av" else "arrière"
		if not (_voulu("plaq_" + ax) or _voulu("disq_" + ax) or _fait("plaq_" + ax) or _fait("disq_" + ax)):
			continue
		l.append(["Roues %s déposées (écrous desserrés au sol, pont levé)" % nom, coins.all(func(i: int) -> bool: return e.w[i].o == 1) or _fait("plaq_" + ax) or _fait("disq_" + ax)])
		if _voulu("plaq_" + ax) or _fait("plaq_" + ax):
			l.append(["Plaquettes %s neuves (étrier, piston)" % nom if not _tambour(coins[0]) else "Mâchoires %s neuves" % nom, _fait("plaq_" + ax)])
		if _voulu("disq_" + ax) or _fait("disq_" + ax):
			l.append(["%s %s neufs" % ["Disques" if not _tambour(coins[0]) else "Tambours", nom], _fait("disq_" + ax)])
		l.append(["Roues %s reposées, serrées au couple en étoile pont baissé" % nom, coins.all(func(i: int) -> bool: return (e.w[i].n as Array).all(func(x: int) -> bool: return x == 3) and e.w[i].o == 0) and (_fait("plaq_" + ax) or _fait("disq_" + ax))])
	var liaison := LIAISON.keys().filter(func(id: String) -> bool: return _voulu(id) or _fait(id))
	if not liaison.is_empty():
		var av := [0, 1]
		var fini := liaison.all(func(id: String) -> bool: return _fait(id))
		l.append(["Roues avant déposées (écrous desserrés au sol, pont levé)", fini or av.all(func(i: int) -> bool: return e.w[i].o == 1)])
		for id: String in liaison:
			l.append(["%s (gauche et droite)" % LIAISON[id][1], _fait(id)])
		l.append(["Roues avant reposées, serrées au couple en étoile pont baissé", fini and av.all(func(i: int) -> bool: return e.w[i].o == 0 and (e.w[i].n as Array).all(func(x: int) -> bool: return x == 3))])
	if _voulu("pneus") or _fait("pneus"):
		var tous := [0, 1, 2, 3]
		l.append(["Roues déposées (écrous desserrés au sol, pont levé)", tous.all(func(i: int) -> bool: return e.w[i].o == 1 or int(e.w[i].get("t", 0)) == 1)])
		l.append(["Pneus neufs à la machine (%d/4)" % tous.filter(func(i: int) -> bool: return int(e.w[i].get("t", 0)) == 1).size(), _fait("pneus")])
		l.append(["Roues reposées, serrées au couple en étoile pont baissé", tous.all(func(i: int) -> bool: return e.w[i].o == 0 and (e.w[i].n as Array).all(func(x: int) -> bool: return x == 3)) and _fait("pneus")])
	var freins := ["plaq_av", "plaq_ar", "disq_av", "disq_ar"]
	if freins.any(func(id: String) -> bool: return _voulu(id) or _fait(id)):
		l.append(["Pomper la pédale de frein", not e.pompe and freins.any(func(id: String) -> bool: return _fait(id))])
	return l


## Travail automatique (js/55) : tout est fait proprement, d'un coup.
## Travail automatique : gestes finis. Les pièces, elles, sont échangées par Atelier.travail_auto (inventaire, temps, avance).
func faire_tout() -> void:
	for i in 4:
		var n: Array = e.w[i].n
		for k in n.size():
			n[k] = 3
		e.w[i].o = 0
		e.w[i].t = 1 if _voulu("pneus") or _fait("pneus") else int(e.w[i].get("t", 0))
		e.b[i] = {"cb": [1, 1], "tl": 0, "pd": 2, "pi": 1, "br": [1, 1], "ds": 2, "dd": 1, "dsd": 1}
		for id: String in LIAISON:
			e.b[i][id] = 2 if demande(id) else 0
	e.bac = {}
	e.pompe = false
	_maj_essieux()
	_visuels()


func ecrire() -> Dictionary:
	return e.duplicate(true)


func lire(d: Dictionary) -> void:
	if d.has("w"):
		reprendre(e, d)


# ═══════════ Règles ═══════════

func _ax(i: int) -> String:
	return "av" if i < 2 else "ar"


func _cote(i: int) -> float:
	return 1.0 if i % 2 == 0 else -1.0


func _voulu(id: String) -> bool:
	return demande(id) and not ordre.done.has(id)


func _fait(id: String) -> bool:
	return demande(id) and ordre.done.has(id)


func _tambour(i: int) -> bool:
	return i >= 2 and str(voiture.carrosserie.modele.car.get("brk", {}).get("r", "")) == "drum"


## La roue de ce coin doit être déposée pour une pièce encore à faire.
func _a_faire(i: int) -> bool:
	var ax := _ax(i)
	return _voulu("plaq_" + ax) or _voulu("disq_" + ax) or (_voulu("pneus") and int(e.w[i].get("t", 0)) == 0) \
		or (i < 2 and LIAISON.keys().any(func(id: String) -> bool: return _voulu(id)))


## Le coin participe au travail (pièce à faire ou déjà touchée).
func _concerne(i: int) -> bool:
	var ax := _ax(i)
	var w: Dictionary = e.w[i]
	return _a_faire(i) or w.o == 1 or (w.n as Array).any(func(x: int) -> bool: return x != 3) or _fait("plaq_" + ax) or _fait("disq_" + ax) \
		or demande("pneus") or (i < 2 and LIAISON.keys().any(func(id: String) -> bool: return _fait(id)))


func _ordre_etoile(n: int) -> Array:
	return [0, 2, 1, 3] if n == 4 else [0, 2, 4, 1, 3]


## Ce qui empêche de reposer la roue (js/46 brakeReady).
func _frein_pret(i: int) -> String:
	var b: Dictionary = e.b[i]
	var t := _tambour(i)
	for id: String in LIAISON:
		if int(b.get(id, 0)) == 1:
			return "Remontez d'abord %s." % LIAISON[id][4]
	if b.tl == 1:
		return "L'étrier est démonté : remettez-le en place avant de reposer la roue."
	if b.pd == 1:
		return "Il manque les mâchoires (garnitures) : posez-les avant de remettre le tambour." if t else "Il manque les plaquettes."
	if b.ds == 1:
		return "Le tambour est démonté : remettez-le en place." if t else "Il manque le disque."
	if (b.cb as Array).has(0) or (b.br as Array).has(0):
		return "Des vis de frein sont encore dans le bac magnétique."
	return ""


func _bac(k: String, n: int) -> void:
	e.bac[k] = maxi(0, int(e.bac.get(k, 0)) + n)
	if int(e.bac[k]) == 0:
		e.bac.erase(k)


## Roues déposées : l'essieu passe « roues déposées » pour l'atelier quand ses deux roues sont au sol (js/46 wheelsLogic).
func _maj_essieux() -> void:
	for x: Array in [["av", 0], ["ar", 2]]:
		if tient_essieu(x[0]):
			ordre.st[x[0]] = 1 if e.w[x[1]].o == 1 and e.w[x[1] + 1].o == 1 else 0


func _neuve_dispo(id: String) -> bool:
	return atelier.inventaire.trouver_a_monter(ordre, id, atelier.ordres) >= 0


## Les deux côtés de l'essieu sont démontés : l'ancienne pièce part dans l'inventaire (doDep).
func _deposer_si_essieu(i: int, id: String, cle: String) -> void:
	var autre := i ^ 1
	if int(e.b[i][cle]) == 1 and int(e.b[autre][cle]) == 1 and _voulu(id) and not ordre.rem.has(id):
		_maj_essieux()
		var r := atelier.demonter(ordre, id)
		if r != "":
			Interface.notifier(r, "attention")


## Les deux côtés de l'essieu sont refaits : la pièce neuve est posée (doPose) ; la pédale sera à pomper.
func _poser_si_essieu(i: int, id: String, cle: String, valeur: int) -> void:
	var autre := i ^ 1
	if int(e.b[i][cle]) == valeur and int(e.b[autre][cle]) == valeur and ordre.rem.has(id):
		_maj_essieux()
		var r := atelier.monter(ordre, id)
		if r != "":
			Interface.notifier(r, "attention")
		else:
			e.pompe = true


## Les quatre roues ont un pneu neuf : pneus usés déposés, pneus neufs posés (js/46 tiresCheck). L'accès « quatre
## roues déposées » de l'atelier est vérifié roue par roue par la machine : on le lève le temps de l'écriture.
func _pneus_si_tous() -> void:
	if not _voulu("pneus") or not range(4).all(func(i: int) -> bool: return int(e.w[i].get("t", 0)) == 1):
		return
	var st: Dictionary = (ordre.st as Dictionary).duplicate()
	ordre.st.av = 1
	ordre.st.ar = 1
	var r := ""
	if not ordre.rem.has("pneus"):
		r = atelier.demonter(ordre, "pneus")
	if r == "":
		r = atelier.monter(ordre, "pneus")
	ordre.st.av = st.av
	ordre.st.ar = st.ar
	if r != "":
		Interface.notifier(r, "attention")


# ═══════════ Visuels ═══════════

func _mat(c: Color, rug := 0.5, metal := 0.0) -> StandardMaterial3D:
	return MateriauxVoiture.uni(c, rug, metal)


func _cyl_x(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, seg := 20) -> MeshInstance3D:
	var mi := Outils3D.cylindre(parent, r, h, pos, mat, seg)
	mi.rotation.z = PI * 0.5
	return mi


func _construire_coin(i: int) -> Dictionary:
	var c := voiture.carrosserie
	var s := _cote(i)
	var car: Dictionary = c.modele.car
	var brk: Dictionary = car.get("brk", {"fd": 280, "rd": 260})
	var d_r := float(brk.fd if i < 2 else brk.rd) / 2000.0
	var g := Node3D.new()
	g.name = "Freins" + COINS[i]
	g.position = c.ancre(ANCRES[i])
	c.add_child(g)
	var k := {"groupe": g, "ecrous": [], "roue_sol": null, "d_r": d_r}
	var acier := _mat(Color(0.8, 0.82, 0.85), 0.3, 0.9)
	var fonte := _mat(Color(0.36, 0.37, 0.4), 0.7, 0.4)
	var rouille := _mat(Color(0.48, 0.36, 0.28), 0.85, 0.3)
	if _tambour(i):
		k.disque_u = _cyl_x(g, d_r, 0.07, Vector3(-s * 0.062, 0, 0), rouille, 28)
		k.disque_n = _cyl_x(g, d_r, 0.07, Vector3(-s * 0.062, 0, 0), _mat(Color(0.64, 0.66, 0.68), 0.4, 0.7), 28)
		_cyl_x(g, d_r * 0.99, 0.007, Vector3(-s * 0.1, 0, 0), _mat(Color(0.19, 0.2, 0.23), 0.6), 28)
		k.plaq_u = _machoires(g, d_r, s, true)
		k.plaq_n = _machoires(g, d_r, s, false)
		k.etrier = Node3D.new()
		g.add_child(k.etrier)
		k.piston = Node3D.new()
		g.add_child(k.piston)
		k.vis_et = []
		k.vis_br = []
		k.cy0 = 0.0
		return k
	var cy0 := d_r * 0.78
	k.cy0 = cy0
	k.disque_u = _cyl_x(g, d_r, 0.024, Vector3(-s * 0.05, 0, 0), rouille, 32)
	k.disque_n = _cyl_x(g, d_r, 0.024, Vector3(-s * 0.05, 0, 0), _mat(Color(0.82, 0.84, 0.86), 0.25, 0.95), 32)
	# étrier (pivote vers le haut) avec ses deux vis de glissière, piston ; support fixé par deux vis
	var cal := Node3D.new()
	cal.name = "Etrier"
	cal.position = Vector3(-s * 0.05, cy0 + 0.055, 0)
	g.add_child(cal)
	var rouge := str(car.get("cat", "")) == "sport" and i < 2
	var c_et := _mat(Color(0.75, 0.12, 0.1) if rouge else Color(0.23, 0.25, 0.28), 0.45, 0.3)
	Outils3D.boite(cal, Vector3(0.03, 0.115, 0.15), Vector3(s * 0.036, -0.06, 0), c_et)
	Outils3D.boite(cal, Vector3(0.04, 0.115, 0.15), Vector3(-s * 0.04, -0.06, 0), c_et)
	Outils3D.boite(cal, Vector3(0.11, 0.03, 0.15), Vector3(0, -0.005, 0), c_et)
	k.piston = _cyl_x(cal, 0.03, 0.03, Vector3(-s * 0.02, -0.06, 0), _mat(Color(0.72, 0.74, 0.77), 0.3, 0.8), 16)
	k.vis_et = []
	for z: float in [-0.056, 0.056]:
		k.vis_et.append(_cyl_x(cal, 0.011, 0.018, Vector3(s * 0.059, -0.02, z), acier, 6))
	k.etrier = cal
	var support := Node3D.new()
	g.add_child(support)
	Outils3D.boite(support, Vector3(0.05, 0.15, 0.2), Vector3(-s * 0.075, cy0 - 0.01, 0), fonte)
	k.support = support
	k.vis_br = []
	for z: float in [-0.1, 0.1]:
		k.vis_br.append(_cyl_x(support, 0.013, 0.016, Vector3(s * 0.003, cy0 - 0.03, z), acier, 6))
	# plaquettes (de part et d'autre du disque), usées ou neuves
	k.plaq_u = _plaquettes(g, cy0, s, int(ordre.parts.get("plaq_" + _ax(i), {}).get("u", 60)))
	k.plaq_n = _plaquettes(g, cy0, s, 0)
	return k


func _plaquettes(g: Node3D, cy0: float, s: float, usure: int) -> Node3D:
	var p := Node3D.new()
	p.position = Vector3(0, cy0 - 0.02, 0)
	g.add_child(p)
	var ep := maxf(0.0015, 0.012 * (1.0 - usure / 100.0))
	var garniture := _mat(Color(0.29, 0.24, 0.2) if usure > 0 else Color(0.16, 0.15, 0.14), 0.9)
	for cote: float in [1.0, -1.0]:
		var x := -s * 0.05 + cote * 0.024
		Outils3D.boite(p, Vector3(0.005, 0.1, 0.066), Vector3(x + cote * 0.004, 0, 0), _mat(Color(0.6, 0.62, 0.65), 0.4, 0.7))
		Outils3D.boite(p, Vector3(ep, 0.094, 0.06), Vector3(x - cote * (ep * 0.5), 0, 0), garniture)
	return p


## Mâchoires d'un frein à tambour, vues roue déposée : flasque, deux mâchoires en arc (garniture usée claire et
## fine, ou neuve sombre et épaisse) sur leur âme d'acier, cylindre de roue en haut, butée en bas, deux ressorts.
func _machoires(g: Node3D, d_r: float, s: float, usee: bool) -> Node3D:
	var p := Node3D.new()
	g.add_child(p)
	var x := -s * 0.062
	var garniture := _mat(Color(0.55, 0.46, 0.36) if usee else Color(0.25, 0.22, 0.19), 0.95)
	var ame := _mat(Color(0.42, 0.44, 0.47), 0.5, 0.6)
	var ep := 0.006 if usee else 0.014
	var r_ame := d_r * 0.86
	for cote: float in [1.0, -1.0]:
		# arc de 125° centré vers l'avant (z+) ou l'arrière (z-) de la voiture
		var n := 9
		for k in n:
			var ang := deg_to_rad(-62.5 + 125.0 * (k + 0.5) / n)
			var dir := Vector3(0, sin(ang), cos(ang) * cote)
			var long := r_ame * deg_to_rad(125.0) / n * 1.04
			var piece := Node3D.new()
			piece.position = Vector3(x, 0, 0) + dir * r_ame
			piece.rotation = Vector3(-ang * cote, 0, 0)
			p.add_child(piece)
			Outils3D.boite(piece, Vector3(0.036, long, 0.004), Vector3(0, 0, -cote * 0.002), ame)
			Outils3D.boite(piece, Vector3(0.032, long * 0.98, ep), Vector3(0, 0, cote * ep * 0.5), garniture)
		# âme radiale (nervure) de la mâchoire
		Outils3D.boite(p, Vector3(0.006, r_ame * 1.5, r_ame * 0.12), Vector3(x - s * 0.012, 0, cote * r_ame * 0.86), ame)
	var acier := _mat(Color(0.72, 0.74, 0.77), 0.3, 0.8)
	# cylindre de roue en haut, butée en bas
	_cyl_x(p, 0.0135, d_r * 0.45, Vector3(x - s * 0.01, r_ame * 0.9, 0), acier, 12).rotation = Vector3(PI * 0.5, 0, 0)
	Outils3D.boite(p, Vector3(0.03, 0.025, d_r * 0.35), Vector3(x - s * 0.01, -r_ame * 0.9, 0), _mat(Color(0.3, 0.31, 0.33), 0.6, 0.4))
	# ressorts de rappel
	var ressort := _mat(Color(0.12, 0.35, 0.62), 0.5, 0.5)
	for y: float in [r_ame * 0.62, -r_ame * 0.62]:
		_cyl_x(p, 0.005, r_ame * 1.25, Vector3(x + s * 0.008, y, 0), ressort, 8).rotation = Vector3(PI * 0.5, 0, 0)
	return p


## Roue avec ou sans ses écrous dessinés (pendant les gestes, les écrous sont des pièces à part).
func _roue_maillage(i: int, nue: bool) -> void:
	var c := voiture.carrosserie
	var tourne := c.jantes[i]
	if tourne.get_child_count() == 0:
		return
	var roue := tourne.get_child(0).get_node_or_null("Roue") as MeshInstance3D
	if roue:
		var r: Dictionary = c.modele.roues.av if i < 2 else c.modele.roues.ar
		roue.mesh = r.roue_nue if nue else r.roue


func _ecrous(i: int) -> Array:
	var k: Dictionary = _coins[i]
	if not (k.ecrous as Array).is_empty():
		return k.ecrous
	var c := voiture.carrosserie
	var r: Dictionary = c.modele.roues.av if i < 2 else c.modele.roues.ar
	var face := float(r.get("rw", 0.17)) / 2.0 - 0.03 + 0.038
	var cote := c.jantes[i].get_child(0) as Node3D
	var n := (e.w[i].n as Array).size()
	for j in n:
		var a := float(j) / n * TAU + 0.31
		# repère de la roue : face extérieure vers +X (le nœud « côté » retourne la roue droite)
		var m := _cyl_x(cote, 0.0145, 0.026, Vector3(face, sin(a) * 0.056, cos(a) * 0.056), _mat(Color(0.81, 0.83, 0.85), 0.3, 0.9), 6)
		m.name = "Ecrou%d" % j
		k.ecrous.append(m)
	_roue_maillage(i, true)
	return k.ecrous


func _visuels() -> void:
	if voiture == null or not is_instance_valid(voiture):
		return
	_visuels_liaison()
	var c := voiture.carrosserie
	for i in 4:
		var k: Dictionary = _coins[i]
		var w: Dictionary = e.w[i]
		var b: Dictionary = e.b[i]
		var s := _cote(i)
		var actif := _concerne(i)
		(k.groupe as Node3D).visible = actif
		if i < c.freins.size():
			c.freins[i].visible = not actif
		if actif:
			var ecrous := _ecrous(i)
			for j in ecrous.size():
				var st: int = w.n[j]
				var m := ecrous[j] as Node3D
				m.visible = st > 0
				m.position.x = float(m.position.x) if st != 1 else m.position.x
				m.scale = Vector3.ONE * (1.0 if st != 1 else 1.05)
			c.jantes[i].visible = w.o == 0
			_roue_au_sol(i, w.o == 1)
			var pneus := demande("pneus")
			var neuf := int(w.get("t", 0)) == 1 or _fait("pneus")
			if pneus and k.get("bande") == null and c.jantes[i].get_child_count() > 0:
				k.bande = _bande(c.jantes[i].get_child(0) as Node3D, c.modele.roues.av if i < 2 else c.modele.roues.ar, false)
			_maj_bande(k.get("bande"), pneus, neuf)
			_maj_bande(k.get("bande_sol"), pneus, neuf)
		var t := _tambour(i)
		(k.disque_u as Node3D).visible = b.ds == 0
		(k.disque_n as Node3D).visible = b.ds == 2
		if not t:
			var cal := k.etrier as Node3D
			cal.rotation.z = s * 0.95 if b.tl == 1 else 0.0
			cal.position = Vector3(-s * 0.05 + (s * 0.05 if b.tl == 1 else 0.0), float(k.cy0) + 0.055 + (0.04 if b.tl == 1 else 0.0), 0)
			(k.piston as Node3D).position.x = -s * 0.02 + (-s * 0.012 if b.pi == 1 else s * 0.01)
			for j in 2:
				(k.vis_et[j] as Node3D).visible = int(b.cb[j]) == 1
				(k.vis_br[j] as Node3D).visible = int(b.br[j]) == 1
			(k.support as Node3D).position.x = s * 0.16 if (b.br as Array).all(func(x: int) -> bool: return x == 0) else 0.0
		(k.plaq_u as Node3D).visible = b.pd == 0
		(k.plaq_n as Node3D).visible = b.pd == 2


## Roue déposée : posée debout contre la voiture, au sol (repère du monde : le pont peut être levé). Le nœud existe
## dès le début (la machine à pneus s'y accroche) ; il est replacé chaque fois que la roue est déposée.
func _creer_roue_sol(i: int) -> void:
	var k: Dictionary = _coins[i]
	var r: Dictionary = voiture.carrosserie.modele.roues.av if i < 2 else voiture.carrosserie.modele.roues.ar
	var mi := MeshInstance3D.new()
	mi.name = "RoueDeposee" + COINS[i]
	mi.mesh = r.roue
	mi.visible = false
	atelier.add_child(mi)
	k.roue_sol = mi
	k.bande_sol = _bande(mi, r, false)


func _roue_au_sol(i: int, au_sol: bool) -> void:
	var k: Dictionary = _coins[i]
	var mi := k.roue_sol as MeshInstance3D
	if mi == null or not is_instance_valid(mi):
		return
	if au_sol and not mi.visible:
		var r: Dictionary = voiture.carrosserie.modele.roues.av if i < 2 else voiture.carrosserie.modele.roues.ar
		var hub := (k.groupe as Node3D).global_transform
		var dehors := hub.basis.x.normalized() * _cote(i)
		var p := hub.origin + dehors * 0.95
		p.y = float(atelier.jeu.ville.hauteur_sol(p.x, p.z)) + float(r.rt) + 0.01
		mi.global_transform = Transform3D(hub.basis.orthonormalized() * (Basis.IDENTITY if _cote(i) > 0 else Basis(Vector3.UP, PI)), p)
		mi.rotate_object_local(Vector3.FORWARD, 0.07 * _cote(i))
	mi.visible = au_sol


## Bande de roulement par-dessus le pneu (axe X de la roue) : usée = lisse et grise ; neuve = noire, quatre nervures
## séparées par des rainures. Renvoie {usee, neuve}.
func _bande(roue: Node3D, r: Dictionary, _neuve: bool) -> Dictionary:
	var rt := float(r.rt) + 0.002
	var larg := float(r.get("rw", 0.2)) * 0.62
	var usee := Node3D.new()
	roue.add_child(usee)
	var mu := MeshInstance3D.new()
	var cu := CylinderMesh.new()
	cu.top_radius = rt
	cu.bottom_radius = rt
	cu.height = larg
	cu.radial_segments = 40
	cu.cap_top = false
	cu.cap_bottom = false
	mu.mesh = cu
	mu.material_override = _mat(Color(0.25, 0.24, 0.23), 0.45)
	mu.rotation.z = PI * 0.5
	usee.add_child(mu)
	var neuve := Node3D.new()
	roue.add_child(neuve)
	var gomme := _mat(Color(0.05, 0.05, 0.055), 0.95)
	var rainure := _mat(Color(0.015, 0.015, 0.015), 1.0)
	for q in 4:
		var mn := MeshInstance3D.new()
		var cn := CylinderMesh.new()
		cn.top_radius = rt + 0.004
		cn.bottom_radius = rt + 0.004
		cn.height = larg / 4.0 - 0.012
		cn.radial_segments = 40
		cn.cap_top = false
		cn.cap_bottom = false
		mn.mesh = cn
		mn.material_override = gomme
		mn.rotation.z = PI * 0.5
		mn.position.x = (q - 1.5) * larg / 4.0
		neuve.add_child(mn)
	var mr := MeshInstance3D.new()
	var cr := CylinderMesh.new()
	cr.top_radius = rt - 0.001
	cr.bottom_radius = rt - 0.001
	cr.height = larg
	cr.radial_segments = 40
	cr.cap_top = false
	cr.cap_bottom = false
	mr.mesh = cr
	mr.material_override = rainure
	mr.rotation.z = PI * 0.5
	neuve.add_child(mr)
	usee.visible = false
	neuve.visible = false
	return {"usee": usee, "neuve": neuve}


func _maj_bande(bande: Variant, montrer: bool, neuve: bool) -> void:
	if bande == null:
		return
	var d: Dictionary = bande
	if not is_instance_valid(d.usee):
		return
	(d.usee as Node3D).visible = montrer and not neuve
	(d.neuve as Node3D).visible = montrer and neuve


func _process(_delta: float) -> void:
	if e.phase == "travail":
		_visuels()


# ═══════════ Points d'interaction ═══════════

func _nom(n: String) -> String:
	return "freins:%s:%s" % [ordre.id, n]


func _ajouter(nom: String, noeud: Node3D, decalage: Vector3, libelle: Callable, action: Callable, maintien: Variant,
		visible: Callable, raison: Callable, rayon: float = 0.04, son: String = "cliquet") -> void:
	var it := Interactif.creer(_nom(nom), noeud, libelle, action, 0.0)
	it.decalage = decalage
	it.visible = func() -> bool: return e.phase == "travail" and bool(visible.call())
	it.raison = raison
	it.rayon = rayon
	it.son = son
	# durée de maintien propre à l'état (js/46 : hold), réglée à chaque visée ; écrous, roues et pneus vont plus vite au compresseur
	var roue := nom.get_slice(":", 0) in ["ecrou", "roue", "pneu"]
	if maintien is Callable or roue:
		it.maintien = 0.6
		var m := func() -> float:
			return (float(maintien.call()) if maintien is Callable else float(maintien)) * (atelier.facteur_roues(ordre) if roue else 1.0)
		var vis_avant: Callable = it.visible
		var faible: WeakRef = weakref(it)
		it.visible = func() -> bool:
			var i: Interactif = faible.get_ref()
			if i:
				i.maintien = float(m.call())
			return bool(vis_avant.call())
	else:
		it.maintien = float(maintien)
	Outillage.garder(atelier.jeu, it, str(ordre.mdl))
	atelier.jeu.interactions.ajouter(it)


func _interactions() -> void:
	for i in 4:
		_interactions_roue(i)
		if _tambour(i):
			_interactions_tambour(i)
		else:
			_interactions_disque(i)
	_interactions_pedale()


## Écrou de roue : 3 serré · 1 desserré (au sol) · 0 retiré (dans le bac) · 2 vissé, pas encore au couple.
## La première roue se fait écrou par écrou ; sur les suivantes de la même voiture, un geste fait d'un coup tous ceux qui en sont au même
## point, dans le temps d'un seul (écart voulu avec js/46, accepté par le joueur : 80 gestes identiques sur 97 pour quatre pneus. PARITE.md).
func _geste_ecrou(i: int, j: int) -> void:
	var w: Dictionary = e.w[i]
	var st := int(w.n[j])
	if not e.has("premiere"):
		e.premiere = i
	if not _d_un_coup(i):
		_un_ecrou(w, j)
		return
	for q in (w.n as Array).size():
		if int(w.n[q]) == st:
			_un_ecrou(w, q)


## Cette roue se fait-elle par gestes groupés ? Pas la première touchée.
func _d_un_coup(i: int) -> bool:
	return e.has("premiere") and int(e.premiere) != i


func _un_ecrou(w: Dictionary, j: int) -> void:
	var st := int(w.n[j])
	if st == 3:
		w.n[j] = 1
	elif st == 1:
		w.n[j] = 0
		_bac("ecrou", 1)
	elif st == 0:
		w.n[j] = 2
		_bac("ecrou", -1)
	else:
		w.n[j] = 3


func _texte_ecrou(i: int, j: int, n: int, nom: String, etoile: Array) -> String:
	var st := int(e.w[i].n[j])
	if _d_un_coup(i):
		return ["Visser les écrous (%s)", "Retirer les écrous (%s)", "Serrer les écrous au couple, en étoile (%s)", "Retirer les écrous (%s)" if leve() else "Desserrer les écrous au sol (%s)"][st] % nom
	if st == 3:
		return ("Retirer l'écrou (%d/%d · %s)" if leve() else "Desserrer l'écrou au sol (%d/%d · %s)") % [j + 1, n, nom]
	if st == 1:
		return "Retirer l'écrou (%d/%d · %s)" % [j + 1, n, nom]
	if st == 0:
		return "Visser l'écrou (%d/%d · %s)" % [j + 1, n, nom]
	return "Serrer au couple en étoile : écrou %d sur %d · %s" % [etoile.find(j) + 1, n, nom]


func _interactions_roue(i: int) -> void:
	var w: Dictionary = e.w[i]
	var k: Dictionary = _coins[i]
	var nom: String = NOMS_COINS[i]
	var n := (w.n as Array).size()
	var etoile := _ordre_etoile(n)
	var ecrous := _ecrous(i)
	for j in n:
		var ecrou := ecrous[j] as Node3D
		_ajouter("ecrou:%d:%d" % [i, j], ecrou, Vector3.ZERO,
			func() -> String: return _texte_ecrou(i, j, n, nom, etoile),
			func() -> void: _geste_ecrou(i, j),
			func() -> float: return 0.9 if int(w.n[j]) == 2 else (0.55 if int(w.n[j]) == 3 else 0.5),
			func() -> bool: return w.o == 0 and _concerne(i),
			func() -> String:
				var st := int(w.n[j])
				if st == 3 and leve():
					return "Desserrez les écrous au sol avant de lever la voiture : la roue tourne dans le vide."
				if st == 3 and not _a_faire(i):
					return "Rien à faire sur cette roue."
				if st == 1 and not leve():
					return "Levez le pont."
				if st == 2:
					if leve():
						return "Serrez les roues au sol : baissez le pont."
					if _d_un_coup(i):
						return ""
					var suivant := -1
					for q: int in etoile:
						if int(w.n[q]) == 2:
							suivant = q
							break
					if suivant != j:
						return "Serrez en étoile (en diagonale) : un autre écrou d'abord."
				return "",
			0.03, "cliquet")
	# la roue : déposer / reposer
	_ajouter("roue:%d" % i, k.groupe, Vector3(_cote(i) * 0.12, 0, 0),
		func() -> String: return "Reposer la roue %s" % nom if w.o == 1 else "Déposer la roue %s" % nom,
		func() -> void:
			w.o = 0 if w.o == 1 else 1
			_maj_essieux(),
		0.8,
		func() -> bool: return _concerne(i),
		func() -> String:
			if w.o == 0:
				var reste := (w.n as Array).filter(func(x: int) -> bool: return x > 0).size()
				if reste > 0:
					return "Il reste %d écrou(s) à retirer." % reste
				return "" if leve() else "Levez le pont."
			var r := _frein_pret(i)
			if r != "":
				return r
			if _voulu("pneus") and int(w.get("t", 0)) == 0:
				return "Montez d'abord le pneu neuf (machine à pneus)."
			return "" if leve() else "La voiture doit être sur le pont pour reposer la roue.",
		0.3, "vis")
	# la roue déposée passe à la machine à pneus (js/46 : « Monter un pneu neuf », 2,2 s)
	_ajouter("pneu:%d" % i, k.roue_sol, Vector3.ZERO,
		func() -> String: return "Monter un pneu neuf (machine à pneus) · roue %s" % nom,
		func() -> void:
			w.t = 1
			_pneus_si_tous(),
		2.2,
		func() -> bool: return w.o == 1 and _voulu("pneus") and int(w.get("t", 0)) == 0,
		func() -> String:
			var r := atelier.raison_geste(ordre, "pneus") if leve() else "Levez le pont."
			if r.begins_with("Déposez"):
				r = ""   # la machine prend les roues une à une
			if r == "" and not _neuve_dispo("pneus"):
				return "Il vous faut des pneus neufs : prenez-les à l'étagère ou commandez-les."
			return r,
		0.35, "vis")


## Amortisseur, rotule, roulement, cardan : déposer la pièce usée (posée au sol), monter la neuve ; la pièce compte
## comme déposée puis posée quand les deux côtés sont faits (js/46 : units 2).
func _interactions_liaison(id: String, i: int) -> void:
	var t: Array = LIAISON[id]
	var b: Dictionary = e.b[i]
	var d: Dictionary = _liaison["%s:%d" % [id, i]]
	_ajouter("%s:%d" % [id, i], d.pivot, Vector3.ZERO,
		func() -> String: return "%s · %s" % [t[mini(int(b.get(id, 0)), 1)], NOMS_COINS[i]],
		func() -> void:
			var avant := int(b.get(id, 0))
			b[id] = avant + 1
			var tous := [0, 1].all(func(k: int) -> bool: return int(e.b[k].get(id, 0)) >= avant + 1)
			var r := ""
			if tous and avant == 0 and not ordre.rem.has(id):
				r = atelier.demonter(ordre, id)
			elif tous and avant == 1:
				r = atelier.monter(ordre, id)
			if r != "":
				b[id] = avant
				Interface.notifier(r, "attention"),
		float(t[2]),
		func() -> bool: return e.w[i].o == 1 and int(b.get(id, 0)) < 2 and (_voulu(id) or int(b.get(id, 0)) == 1),
		func() -> String:
			var r := atelier.raison_geste(ordre, id)
			if r != "":
				return r
			if int(b.get(id, 0)) == 1:
				if not ordre.rem.has(id):
					return "Déposez d'abord la pièce de l'autre côté."
				if not _neuve_dispo(id):
					return "Il vous faut la pièce neuve : prenez-la à l'étagère ou commandez-la."
			return "",
		float(t[3]), "cliquet")


## Pièce de liaison usée : au sol, devant la roue déposée, l'amortisseur couché.
func _visuels_liaison() -> void:
	for cle: String in _liaison:
		var id := cle.get_slice(":", 0)
		var i := int(cle.get_slice(":", 1))
		if not LIAISON.has(id):
			continue
		var d: Dictionary = _liaison[cle]
		var st := int(e.b[i].get(id, 0))
		(d.neuve as Node3D).visible = st == 2
		var u := d.usee as Node3D
		if st >= 1 and u.get_parent() == d.pivot:
			var hub := (_coins[i].groupe as Node3D).global_transform
			var p := hub.origin + hub.basis.x.normalized() * _cote(i) * 1.05 + hub.basis.z.normalized() * (0.55 + 0.22 * LIAISON.keys().find(id))
			p.y = float(atelier.jeu.ville.hauteur_sol(p.x, p.z)) + 0.07
			u.get_parent().remove_child(u)
			atelier.add_child(u)
			u.global_transform = Transform3D(hub.basis.orthonormalized() * (Basis(Vector3.BACK, PI * 0.5) if id == "amort" else Basis.IDENTITY), p)
		elif st == 0 and u.get_parent() != d.pivot:
			u.get_parent().remove_child(u)
			(d.pivot as Node3D).add_child(u)
			u.transform = Transform3D.IDENTITY


func _interactions_disque(i: int) -> void:
	var b: Dictionary = e.b[i]
	var w: Dictionary = e.w[i]
	var k: Dictionary = _coins[i]
	var nom: String = NOMS_COINS[i]
	var ax := _ax(i)
	var plaq := "plaq_" + ax
	var disq := "disq_" + ax
	var roue_deposee := func() -> bool: return w.o == 1
	var porte := func(id: String) -> String: return atelier.raison_geste(ordre, id)
	for j in 2:
		_ajouter("vis_et:%d:%d" % [i, j], k.vis_et[j], Vector3.ZERO,
			func() -> String: return ("Dévisser la vis de l'étrier · %s" if int(b.cb[j]) == 1 else "Revisser la vis de l'étrier · %s") % nom,
			func() -> void:
				b.cb[j] = 1 - int(b.cb[j])
				_bac("vis_et", 1 if int(b.cb[j]) == 0 else -1),
			1.0, roue_deposee,
			func() -> String:
				if b.tl == 1:
					return "Remettez d'abord l'étrier en place." if int(b.cb[j]) == 0 else "Étrier déjà basculé."
				if int(b.cb[j]) == 1:
					if not (_voulu(plaq) or _voulu(disq)):
						return "Rien à faire sur ce frein."
					return porte.call(plaq if _voulu(plaq) else disq)
				return "")
		_ajouter("vis_br:%d:%d" % [i, j], k.vis_br[j], Vector3.ZERO,
			func() -> String: return ("Dévisser la vis du support d'étrier · %s" if int(b.br[j]) == 1 else "Revisser la vis du support d'étrier · %s") % nom,
			func() -> void:
				b.br[j] = 1 - int(b.br[j])
				_bac("vis_br", 1 if int(b.br[j]) == 0 else -1),
			1.1,
			func() -> bool: return w.o == 1 and b.tl == 1 and (_voulu(disq) or int(b.br[j]) == 0),
			func() -> String:
				if int(b.br[j]) == 1:
					if b.pd != 1:
						return "Sortez les plaquettes avant."
					return porte.call(disq)
				return "Posez d'abord le disque." if b.ds == 1 else "")
	_ajouter("etrier:%d" % i, k.etrier, Vector3(0, -0.06, 0),
		func() -> String: return ("Remettre l'étrier en place · %s" if b.tl == 1 else "Basculer l'étrier · %s") % nom,
		func() -> void: b.tl = 1 - int(b.tl),
		0.6, roue_deposee,
		func() -> String:
			if b.tl == 0:
				return "Retirez d'abord les deux vis de l'étrier." if (b.cb as Array).has(1) else ""
			if b.pd == 1:
				return "Il faut remettre des plaquettes avant de refermer."
			if (b.br as Array).has(0):
				return "Remontez d'abord les vis du support d'étrier."
			return "Il manque le disque." if b.ds == 1 else "",
		0.07, "vis")
	_ajouter("plaquettes:%d" % i, k.groupe, Vector3(0, float(k.cy0) - 0.02, 0),
		func() -> String:
			if b.pd == 1:
				return ("Poser les plaquettes neuves · %s" if _voulu(plaq) else "Remettre les plaquettes · %s") % nom
			return "Sortir les plaquettes · %s" % nom,
		func() -> void:
			if b.pd == 0:
				b.pd = 1
				b.dd = 1
				_deposer_si_essieu(i, plaq, "dd")
			elif _voulu(plaq) or ordre.rem.has(plaq):
				b.pd = 2
				_poser_si_essieu(i, plaq, "pd", 2)
			else:
				b.pd = 0,
		0.5,
		func() -> bool: return w.o == 1 and b.tl == 1 and b.pd != 2,
		func() -> String:
			if b.pd == 1 and (_voulu(plaq) or ordre.rem.has(plaq)):
				if b.pi == 0:
					return "Repoussez d'abord le piston (presse) : les plaquettes neuves sont plus épaisses."
				if not _neuve_dispo(plaq):
					return "Il vous faut des plaquettes neuves : prenez-les à l'étagère ou commandez-les."
			return "",
		0.06, "vis")
	_ajouter("piston:%d" % i, k.piston, Vector3.ZERO,
		func() -> String: return "Repousser le piston · %s" % nom,
		func() -> void: b.pi = 1,
		1.2,
		func() -> bool: return w.o == 1 and b.tl == 1 and b.pi == 0 and _voulu(plaq),
		func() -> String: return "Sortez d'abord les plaquettes." if b.pd != 1 else "",
		0.04, "vis")
	_ajouter("disque:%d" % i, k.groupe, Vector3(-_cote(i) * 0.05, -float(k.d_r) * 0.5, 0),
		func() -> String: return ("Poser le disque neuf · %s" if b.ds == 1 else "Déposer le disque · %s") % nom,
		func() -> void:
			if b.ds == 0:
				b.ds = 1
				b.dsd = 1
				_deposer_si_essieu(i, disq, "dsd")
			else:
				b.ds = 2
				_poser_si_essieu(i, disq, "ds", 2),
		0.6,
		func() -> bool: return w.o == 1 and b.ds != 2 and (_voulu(disq) or b.ds == 1) and (b.br as Array).all(func(x: int) -> bool: return x == 0) or (w.o == 1 and b.ds == 1),
		func() -> String:
			if b.ds == 1 and not _neuve_dispo(disq):
				return "Il vous faut un disque neuf : prenez-le à l'étagère ou commandez-le."
			return "",
		0.1, "vis")


func _interactions_tambour(i: int) -> void:
	var b: Dictionary = e.b[i]
	var w: Dictionary = e.w[i]
	var k: Dictionary = _coins[i]
	var nom: String = NOMS_COINS[i]
	var plaq := "plaq_ar"
	var disq := "disq_ar"
	b.pi = 1   # pas de piston à repousser : le cylindre de roue se rattrape à la molette (non simulé, comme js/46)
	_ajouter("tambour:%d" % i, k.groupe, Vector3(_cote(i) * 0.02, 0, 0),
		func() -> String:
			if b.ds == 1:
				return ("Poser le tambour neuf · %s" if _voulu(disq) or ordre.rem.has(disq) else "Remettre le tambour · %s") % nom
			return "Déposer le tambour · %s" % nom,
		func() -> void:
			if b.ds == 0:
				b.ds = 1
				b.dsd = 1
				_deposer_si_essieu(i, disq, "dsd")
			elif _voulu(disq) or ordre.rem.has(disq):
				b.ds = 2
				_poser_si_essieu(i, disq, "ds", 2)
			else:
				b.ds = 0
				b.dsd = 0,
		func() -> float: return 0.7 if b.ds == 0 else 0.6,
		func() -> bool: return w.o == 1 and b.ds != 2,
		func() -> String:
			if b.ds == 0:
				if not (_voulu(plaq) or _voulu(disq)):
					return "Rien à faire sur ce frein."
				return atelier.raison_geste(ordre, plaq if _voulu(plaq) else disq)
			if b.pd == 1:
				return "Posez d'abord les mâchoires."
			if (_voulu(disq) or ordre.rem.has(disq)) and not _neuve_dispo(disq):
				return "Il vous faut un tambour neuf : prenez-le à l'étagère ou commandez-le."
			return "",
		0.13, "vis")
	_ajouter("machoires:%d" % i, k.groupe, Vector3(-_cote(i) * 0.062, 0, 0),
		func() -> String:
			if b.pd == 1:
				return ("Monter les mâchoires neuves et accrocher les ressorts · %s" if _voulu(plaq) or ordre.rem.has(plaq) else "Remettre les mâchoires · %s") % nom
			return "Décrocher les ressorts et sortir les mâchoires · %s" % nom,
		func() -> void:
			if b.pd == 0:
				b.pd = 1
				b.dd = 1
				_deposer_si_essieu(i, plaq, "dd")
			elif _voulu(plaq) or ordre.rem.has(plaq):
				b.pd = 2
				_poser_si_essieu(i, plaq, "pd", 2)
			else:
				b.pd = 0,
		1.2,
		func() -> bool: return w.o == 1 and b.ds == 1 and b.pd != 2,
		func() -> String:
			if b.pd == 0 and not _voulu(plaq):
				return "Les mâchoires ne sont pas à changer."
			if b.pd == 1 and (_voulu(plaq) or ordre.rem.has(plaq)) and not _neuve_dispo(plaq):
				return "Il vous faut des mâchoires neuves : prenez-les à l'étagère ou commandez-les."
			return "",
		0.11, "vis")


## Pédale de frein (par la vitre ouverte) : à pomper après un travail sur les freins.
func _interactions_pedale() -> void:
	var c := voiture.carrosserie
	_pedale = Node3D.new()
	_pedale.name = "PedaleFrein"
	var cab := c.ancre("cabin")
	_pedale.position = Vector3(cab.x, 0.35, cab.z + 0.5)
	c.suspendu.add_child(_pedale)
	_ajouter("pedale", _pedale, Vector3.ZERO,
		func() -> String: return "Pomper la pédale de frein",
		func() -> void:
			e.pompe = false
			Interface.notifier("La pédale est ferme : les plaquettes sont en contact avec les disques.", "bien"),
		1.6,
		func() -> bool: return e.pompe,
		func() -> String: return "Baissez d'abord le pont." if not pont_bas() else "",
		0.14, "")
