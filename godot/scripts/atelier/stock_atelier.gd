class_name StockAtelier
extends RefCounted
## Réserves de pièces des garages, commandes en ligne et livraisons (portage de js/59-meca-stock.js, MWST).
##
##   qte(lieu, id) · total(lieu) · capacite(lieu) · libre(lieu)        quantités et place
##   ajouter(lieu, id, n) → nombre rangé · prendre(lieu, id, n) → bool    ranger, retirer
##   commander(lieu, {id: n}, mode, payeur) → {ok, why, ord}            mode « next » (demain 9 h) ou « express » (≈ 1 h 30, avant 17 h)
##   commander_manquantes(lieu, ids, payeur) → {ok, manque, ord}         une pièce de chaque id manquant (l'employeur commande)
##   en_commande(lieu, id) · commandes(lieu)                             commandes pas encore livrées
##   livrer(t_abs) → commandes livrées · reapprovisionner(lieu) → n       pièces courantes remises au niveau (chaque matin, salarié)
##   texte_echeance(due, t_abs)                                           « demain à 9 h », « aujourd'hui à 14 h 30 »
## Les payeurs : "emp" (l'employeur paie, livraison du lendemain seulement), "biz" (compte du garage), "perso" (votre argent).
## État enregistré : {lieux: {garageN: {p: {id: n}}}, cmd: [commandes], seq}.

const H9 := 540                 ## js/59 : livraison le lendemain à 9 h
const EXPRESS_MAX := 1020       ## js/59 H_EXP_MAX : express seulement avant 17 h
const EXPRESS_DELAI := 90       ## js/59 EXP_MIN : environ 1 h 30
const PRIX_WEB := 0.92          ## js/59 WEB : prix en ligne 8 % sous le comptoir

var lieux := {}
var cmd: Array = []
var seq := 0
## Places en plus d'une réserve (agrandissements du patron, js/66 capPlus) : Callable(lieu) → int.
var places_en_plus: Callable


## Coffre d'un logement (js/59 homeChest) : Callable(lieu) → {objets, cap}, vide si le lieu est un garage.
var coffre_de: Callable


func _coffre(lieu: String) -> Dictionary:
	return coffre_de.call(lieu) if coffre_de.is_valid() else {}


func est_maison(lieu: String) -> bool:
	return not _coffre(lieu).is_empty()


static func _capacites() -> Dictionary:
	return Catalogues.stock().get("capacites", {})


static func _niveaux() -> Dictionary:
	return Catalogues.stock().get("quantites_cibles", {})


static func frais(mode: String) -> float:
	return float(Catalogues.stock().get("frais_livraison", {}).get(mode, 6.0))


static func nom_lieu(lieu: String) -> String:
	return str(Catalogues.stock().get("lieux", {}).get(lieu, Monde.zone(lieu).get("nom", lieu)))   # régions : nom du lieu


## Le nom d'un lieu dans une phrase : « au Garage du Coin », « à l'Atelier de la Rue Basse », « chez Ventoux », « à la villa ».
static func au(nom: String) -> String:
	return _article(nom, {"le ": "au ", "la ": "à la ", "l'": "à l'", "Garage": "au Garage", "Grand": "au Grand", "Pavillon": "au Pavillon", "Atelier": "à l'Atelier"}, "chez ")


## « du Garage du Coin », « de l'Atelier de la Rue Basse », « de Ventoux », « de la villa ».
static func du(nom: String) -> String:
	return _article(nom, {"le ": "du ", "Garage": "du Garage", "Grand": "du Grand", "Pavillon": "du Pavillon", "Atelier": "de l'Atelier"}, "de ")


static func _article(nom: String, debuts: Dictionary, sinon: String) -> String:
	nom = nom.get_slice(" · ", 0)        # « Atelier Éclat · style et carrosserie »
	for d: String in debuts:
		if nom.begins_with(d):
			return str(debuts[d]) + nom.substr(d.length())
	return sinon + nom


const GAIN_MIN := 15.0           ## min : en dessous, aller au magasin ne vaut pas le détour
## Garages des régions : le web n'a prévu ni leur place ni leur stock (40 places, pleines dès l'achat : aucune commande possible). Ils ont
## deux ponts, comme l'Atelier de la Rue Basse : même réserve, même stock de départ.
const COMME := "garage5"

const MAGASINS := ["pieces", "pieces2", "pieces3", "casse"]      ## ceux qui vendent les pièces d'atelier, en ville et dans les régions

## Le magasin le plus vite atteint depuis ce garage, et la durée de l'aller-retour en minutes de jeu (une seconde réelle chacune), achat compris :
## en courant, ou en voiture quand c'est loin. Mesuré en jeu par un robot qui n'hésite jamais : Garage du Coin 33 s en courant et 101 s en voiture
## (rejoindre la voiture, feux), Ventoux 45 s en courant ; on compte un quart à une moitié de plus. {id, nom, minutes}.
static func magasin_proche(lieu: String) -> Dictionary:
	var ici := Monde.zone(lieu)
	var mieux := {}
	for id: String in MAGASINS:
		var m := Monde.zone(id)
		if ici.is_empty() or m.is_empty():
			continue
		var dx := absf(float(ici.x) - float(m.x))
		var dz := absf(float(ici.z) - float(m.z))
		var a_pied := (Vector2(dx, dz).length() + 15.0) * 1.2 / Pieton.COURSE      # 15 m dans les bâtiments
		var minutes := 2.0 * minf(a_pied, 35.0 + (dx + dz) / 9.0) + 8.0
		if mieux.is_empty() or minutes < float(mieux.minutes):
			mieux = {"id": id, "nom": str(m.nom), "minutes": minutes}
	return mieux


## « 1 h », « 1 h 10 » : une durée arrondie à dix minutes, jamais en dessous.
static func duree(minutes: float) -> String:
	var m := ceili(minutes / 10.0) * 10
	return "%d min" % m if m < 60 else ("%d h" % (m / 60) + ("" if m % 60 == 0 else " %02d" % (m % 60)))


## Pièce « courante » : réapprovisionnée chaque matin pour un salarié (js/59 common).
static func courante(id: String) -> bool:
	var p := Catalogues.piece(id)
	if p.is_empty() or p.has("tune"):
		return false
	return ReglesAtelier.STOCK_COURANT.has(id) or (int(p.niv) <= 2 and float(p.prix) <= 80.0)


## Prix d'une pièce sur le site de commande (8 % sous le comptoir).
static func prix_web(id: String) -> float:
	return maxf(1.0, round(float(Catalogues.piece(id).get("prix", 0.0)) * PRIX_WEB * 100.0) / 100.0)


func capacite(lieu: String) -> int:
	if est_maison(lieu):
		return int(_coffre(lieu).cap)
	return int(_capacites().get(lieu, _capacites()[COMME])) + (int(places_en_plus.call(lieu)) if places_en_plus.is_valid() else 0)


## Réserve d'un lieu, créée à la première visite avec un stock de départ raisonnable (js/59 init).
func _lieu(lieu: String) -> Dictionary:
	if not lieux.has(lieu):
		var l := {"p": {}}
		lieux[lieu] = l
		var cap := capacite(lieu)
		var n := int(_niveaux().get(lieu, _niveaux()[COMME]))
		var ids := Catalogues.pieces().filter(func(p: Dictionary) -> bool: return courante(p.id)).map(func(p: Dictionary) -> Array: return [p.id, n])
		if lieu == "garage2" or lieu == "garage3" or lieu == "garage4":
			ids.append_array(Catalogues.pieces().filter(func(p: Dictionary) -> bool: return not courante(p.id)).map(func(p: Dictionary) -> Array: return [p.id, 1]))
		var t := 0
		for x: Array in ids:                 # jamais plus que la place : au-delà, plus aucune commande ne passait
			var m := mini(x[1], cap - t)
			if m > 0:
				l.p[x[0]] = m
				t += m
	return lieux[lieu]


func qte(lieu: String, id: String) -> int:
	if est_maison(lieu):
		return (_coffre(lieu).objets as Array).filter(func(it: Dictionary) -> bool: return it.k == "neuve" and it.id == id).size()
	return int(_lieu(lieu).p.get(id, 0))


func total(lieu: String) -> int:
	if est_maison(lieu):
		return (_coffre(lieu).objets as Array).size()
	var t := 0
	for k: String in _lieu(lieu).p:
		t += int(_lieu(lieu).p[k])
	return t


func libre(lieu: String) -> int:
	return maxi(0, capacite(lieu) - total(lieu))


func en_commande(lieu: String, id: String) -> int:
	var n := 0
	for c: Dictionary in cmd:
		if c.lieu == lieu:
			n += int(c.items.get(id, 0))
	return n


func _en_commande_total(lieu: String) -> int:
	var n := 0
	for c: Dictionary in cmd:
		if c.lieu == lieu:
			for id: String in c.items:
				n += int(c.items[id])
	return n


func commandes(lieu: String = "") -> Array:
	return cmd.filter(func(c: Dictionary) -> bool: return lieu == "" or c.lieu == lieu)


## Range n pièces (dans la limite de la place) ; renvoie le nombre rangé.
func ajouter(lieu: String, id: String, n: int = 1) -> int:
	if Catalogues.piece(id).is_empty() or (est_maison(lieu) and Catalogues.piece(id).has("tune")):
		return 0
	var m := mini(n, libre(lieu))
	if m <= 0:
		return 0
	if est_maison(lieu):
		for i in m:
			(_coffre(lieu).objets as Array).append({"k": "neuve", "id": id, "src": "achat", "paye": prix_web(id)})
		return m
	var l := _lieu(lieu)
	l.p[id] = int(l.p.get(id, 0)) + m
	return m


## Retire n pièces ; faux (et rien n'est retiré) s'il n'y en a pas assez.
func prendre(lieu: String, id: String, n: int = 1) -> bool:
	if qte(lieu, id) < n:
		return false
	var l := _lieu(lieu)
	l.p[id] = int(l.p[id]) - n
	if int(l.p[id]) <= 0:
		l.p.erase(id)
	return true


## Jour « effectif » (la journée de travail va jusqu'à 6 h du matin, comme js/40) et matin suivant, en minutes absolues
## (jour × 1440 + minute).
static func _jour_effectif(t_abs: float) -> int:
	var d := int(t_abs) / 1440
	return d - 1 if int(t_abs) % 1440 < 360 else d


static func _matin_suivant(t_abs: float) -> int:
	return (_jour_effectif(t_abs) + 1) * 1440 + H9


static func express_possible(t_abs: float, payeur: String) -> bool:
	return payeur != "emp" and int(t_abs) % 1440 <= EXPRESS_MAX


static func echeance(mode: String, t_abs: float) -> int:
	if mode == "express" and int(t_abs) % 1440 <= EXPRESS_MAX:
		return int(t_abs) + EXPRESS_DELAI
	return _matin_suivant(t_abs)


static func texte_echeance(due: int, t_abs: float) -> String:
	var d := due / 1440
	var m := due % 1440
	var hh := "%d h" % (m / 60) + (" %02d" % (m % 60) if m % 60 != 0 else "")
	var jour := _jour_effectif(t_abs)
	var quand := "aujourd'hui" if d == jour else ("demain" if d == jour + 1 else "jour %d" % d)
	return "%s à %s" % [quand, hh]


## Commande en ligne. `argent` : Callable() → float disponible ; `payer` : Callable(montant, motif).
## Renvoie {ok, why, ord}. L'employeur paie tout (rien n'est débité), mais livre seulement le lendemain.
func commander(lieu: String, items: Dictionary, mode: String, payeur: String, t_abs: float, argent := Callable(), payer := Callable()) -> Dictionary:
	if payeur == "":
		return {"ok": false, "why": "Cet ordinateur est réservé au personnel du garage."}
	if mode != "express" or payeur == "emp":
		mode = "next"
	var ids: Array = items.keys().filter(func(id: String) -> bool: return not Catalogues.piece(id).is_empty() and int(items[id]) > 0)
	if ids.is_empty():
		return {"ok": false, "why": "Le panier est vide."}
	var n := 0
	for id: String in ids:
		n += int(items[id])
	var place := libre(lieu) - _en_commande_total(lieu)
	if n > place:
		return {"ok": false, "why": "Pas assez de place dans le stock %s : %d place(s) libre(s) pour %d pièce(s)." % [du(nom_lieu(lieu)), maxi(0, place), n]}
	var cout := 0.0
	if payeur != "emp":
		for id: String in ids:
			cout += prix_web(id) * int(items[id])
		cout = round((cout + frais(mode)) * 100.0) / 100.0
		var dispo: float = argent.call() if argent.is_valid() else 0.0
		if dispo < cout:
			return {"ok": false, "why": "Il manque %s (%s)." % [Partie.euros(cout - dispo), "compte du garage" if payeur == "biz" else "votre argent"]}
		if payer.is_valid():
			payer.call(cout, "Pièces Auto Express : commande en ligne")
	seq += 1
	var it := {}
	for id: String in ids:
		it[id] = int(items[id])
	var ordre := {"id": "c%d" % seq, "lieu": lieu, "items": it, "due": echeance(mode, t_abs), "mode": mode, "cout": cout, "payer": payeur}
	cmd.append(ordre)
	return {"ok": true, "ord": ordre}


## Une pièce de chaque id qui n'est ni en stock ni déjà commandée (js/59 orderFor) : l'employeur commande pour un client.
func commander_manquantes(lieu: String, ids: Array, payeur: String, t_abs: float) -> Dictionary:
	var need := {}
	for id: String in ids:
		if qte(lieu, id) + en_commande(lieu, id) < 1 + int(need.get(id, 0)):
			need[id] = 1
	if need.is_empty():
		return {"ok": true, "manque": [], "ord": null}
	var r := commander(lieu, need, "next", payeur, t_abs)
	r["manque"] = need.keys()
	return r


## Livre les commandes arrivées à échéance ; renvoie la liste des commandes livrées.
func livrer(t_abs: float) -> Array:
	var faites := []
	for c: Dictionary in cmd.duplicate():
		if float(c.due) <= t_abs:
			cmd.erase(c)
			for id: String in c.items:
				ajouter(str(c.lieu), id, int(c.items[id]))
			faites.append(c)
	return faites


## Réapprovisionnement du matin : pièces courantes remises au niveau cible (js/59 restock).
func reapprovisionner(lieu: String) -> int:
	var n := 0
	var cible := int(_niveaux().get(lieu, 3))
	for p: Dictionary in Catalogues.pieces():
		if not courante(p.id):
			continue
		var m := mini(cible - qte(lieu, p.id), libre(lieu) - _en_commande_total(lieu))
		if m > 0:
			n += ajouter(lieu, p.id, m)
	return n


func ecrire() -> Dictionary:
	return {"lieux": lieux.duplicate(true), "cmd": cmd.duplicate(true), "seq": seq}


func lire(d: Dictionary) -> void:
	lieux = (d.get("lieux", {}) as Dictionary).duplicate(true)
	cmd = (d.get("cmd", []) as Array).duplicate(true)
	seq = int(d.get("seq", 0))
	# JSON : les quantités reviennent en flottants
	for l: String in lieux:
		for id: String in lieux[l].get("p", {}):
			lieux[l].p[id] = int(lieux[l].p[id])
