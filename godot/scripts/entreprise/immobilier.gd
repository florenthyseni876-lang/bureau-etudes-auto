class_name Immobilier
extends RefCounted
## Immobilier (portage de js/52-meca-immo.js, MWI) : logements, garages et usines à acheter, au comptant, à crédit (20 %
## d'apport) ou à louer ; charges et loyers chaque semaine, prestige, revente avec décote ; coffre des logements, garage
## privé où l'on garde ses voitures, nuits plus courtes et révisions. Un garage acheté reçoit sa société (js/57).
## Catalogue : donnees/immobilier.json (MWI.CAT, biens des régions compris).
## État (section « carriere », clé « immo ») : {owned: {id: {mode: "achat" | "loc", since, paidTo, credit}}, stock: {id: [objets]},
## cars: [voitures garées], hist: [{day, total, det}]}.
##
##   a(id) · bien(id) · valeur(id) · semaine(id) · totaux() · raison_achat(id, comment) · acheter(id, comment) → raison
##   vendre(id) → raison · places() · places_libres() · garer(voiture) · prendre(i) · garer_la_mienne() · dormir(id)
## Événement : carriere:immo {bien}.

const STUDIO_COFFRE := 4      ## js/52 STUDIO_STOCK
const REVEIL := 450           ## js/40 WAKE : 7 h 30
const NUIT_DES := 1140        ## on dort de 19 h à 6 h
const NUIT_FIN := 360
const GENRE := {"logement": "Logement", "garage": "Garage", "usine": "Usine"}

var carriere: Carriere
var s := etat_neuf()
var _panneaux := {}           ## id de bien → panneau « À VENDRE » sur la façade


static func etat_neuf() -> Dictionary:
	return {"owned": {}, "stock": {}, "cars": [], "hist": []}


func _init(car: Carriere = null) -> void:
	carriere = car


func lire(d: Variant) -> void:
	s = etat_neuf()
	if d is Dictionary:
		s.merge((d as Dictionary).duplicate(true), true)


static func catalogue() -> Array:
	return Catalogues.donnees("immobilier").get("biens", [])


static func bien(id: String) -> Dictionary:
	for p: Dictionary in catalogue():
		if p.id == id:
			return p
	return {}


static func rond(x: float) -> float:
	return ReglesAtelier.rond(x)


static func apport(p: Dictionary) -> float:
	return rond(float(p.prix) * 0.2)


## Ce que coûte chaque jour un bien acheté à crédit : remboursement et charges, salaires non compris.
static func par_jour(p: Dictionary) -> float:
	return float(ReglesCarriere.pret(float(p.prix) - apport(p), int(p.credit)).per) + float(p.charges) / 7.0


static func caution(p: Dictionary) -> float:
	return 2.0 * float(p.get("loyer", 0.0))


# ═══════════ Ce que l'on possède ═══════════

func a(id: String) -> bool:
	return (s.owned as Dictionary).has(id)


## Titre de propriété ou bail : {} si le bien n'est pas à vous.
func titre(id: String) -> Dictionary:
	return (s.owned as Dictionary).get(id, {})


func valeur(id: String) -> float:
	var p := bien(id)
	return rond(float(p.prix) * (1.0 - float(p.decote))) if not p.is_empty() and titre(id).get("mode", "") == "achat" else 0.0


func semaine(id: String) -> float:
	var p := bien(id)
	if p.is_empty() or not a(id):
		return 0.0
	return float(p.get("loyer", 0.0)) if titre(id).mode == "loc" else float(p.charges)


func totaux() -> Dictionary:
	var v := 0.0
	var c := 0.0
	var n := 0
	for p: Dictionary in catalogue():
		if a(p.id):
			v += valeur(p.id)
			c += semaine(p.id)
			n += 1
	return {"valeur": v, "charges": c, "biens": n}


func conditions_ok(p: Dictionary) -> bool:
	return ReglesCarriere.tout_ok(p.get("req", {}), carriere.profil())


# ═══════════ Achat, location, revente ═══════════

## comment : « cash », « credit » ou « rent » ; "" si l'achat est possible (js/52 buy).
func raison_achat(id: String, comment: String) -> String:
	var p := bien(id)
	if p.is_empty() or a(id):
		return "Ce bien n'est pas à vendre."
	if not conditions_ok(p):
		return "Vous ne remplissez pas encore les conditions pour ce bien."
	match comment:
		"rent":
			if float(p.get("loyer", 0.0)) <= 0.0:
				return "Ce bien ne se loue pas."
			if Partie.argent < caution(p):
				return "Pas assez d'argent pour la caution."
		"credit":
			if Partie.argent < apport(p):
				return "Pas assez d'argent pour l'apport (la part payée tout de suite)."
		_:
			if Partie.argent < float(p.prix):
				return "Pas assez d'argent."
	return ""


func acheter(id: String, comment: String) -> String:
	var r := raison_achat(id, comment)
	if r != "":
		return r
	var p := bien(id)
	var credit := comment == "credit"
	var pret := float(p.prix) - apport(p)
	if comment == "rent":
		Partie.depenser(caution(p))
	elif p.kind == "garage":
		# js/52 buyGarage : le prix (ou l'apport) sort de votre poche, le reste est un prêt de la société du garage
		Partie.depenser(apport(p) if credit else float(p.prix))
		carriere.c.soc[id] = Societe.creer(id, str(p.nom), Partie.jour, {"x": pret, "n": int(p.credit)} if credit else {})
	else:
		if credit and not carriere.emprunter(pret, int(p.credit), true):
			return "La banque refuse le crédit."
		Partie.depenser(float(p.prix))
	s.owned[id] = {"mode": "loc" if comment == "rent" else "achat", "since": Partie.jour, "paidTo": Partie.jour, "credit": credit}
	Interface.notifier("%s est à vous." % p.nom if p.kind == "logement" else ("%s est à vous ! Ce garage a son propre compte, à 0 € pour l'instant." % p.nom if p.kind == "garage" else "%s est à vous !" % p.nom), "bien")
	_change(id)
	return ""


## Achat à deux, chez l'hôte (js/52 buyCo) : deux apports, le reste emprunté par la société commune. L'apport de l'associé est déjà
## sorti de SA partie (AssociesADeux). Renvoie la raison du refus, ou "" (partie enregistrée).
func acheter_a_deux(id: String, apport_hote: float, apport_associe: float, pid: String, nom: String) -> String:
	var p := bien(id)
	if p.is_empty() or p.kind != "garage" or a(id):
		return "Ce garage n'est pas à vendre."
	if not conditions_ok(p):
		return "Achat impossible pour l'instant. Il manque à l'hôte (celui qui a ouvert la partie) : %s." % ", ".join(ReglesCarriere.manquants(p.get("req", {}), carriere.profil()))
	if apport_hote <= 0.0 or apport_associe <= 0.0:
		return "Chacun doit apporter une somme."
	if apport_hote + apport_associe > float(p.prix):
		return "Les apports dépassent le prix du garage."
	if apport_hote + apport_associe < apport(p):
		return "Les apports réunis doivent atteindre 20 %% du prix (%s)." % Partie.euros(apport(p))
	if not Partie.depenser(apport_hote):
		return "L'hôte (celui qui a ouvert la partie) n'a pas assez d'argent pour son apport."
	var pret := float(p.prix) - apport_hote - apport_associe
	var soc := Societe.creer(id, str(p.nom), Partie.jour, {"x": pret, "n": int(p.credit)} if pret > 0.0 else {})
	Associes.fonder(soc, pid, nom, apport_hote, apport_associe)
	carriere.c.soc[id] = soc
	s.owned[id] = {"mode": "achat", "since": Partie.jour, "paidTo": Partie.jour, "credit": pret > 0.0}
	Interface.notifier("%s acheté à deux avec %s : vos parts suivent vos apports." % [p.nom, nom], "bien")
	_change(id)
	return ""


func vendre(id: String) -> String:
	var p := bien(id)
	if p.is_empty() or not a(id):
		return "Ce bien n'est pas à vous."
	if not (s.stock.get(id, []) as Array).is_empty():
		return "Videz d'abord le coffre de ce logement."
	var loue: bool = titre(id).mode == "loc"
	if p.kind == "logement" and not loue and (s.cars as Array).size() > maxi(0, places() - int(p.get("parking", 0))):
		return "Reprenez d'abord vos voitures garées ici."
	var v := valeur(id)
	if p.kind == "garage" and carriere.c.emp == "proprio" and str(carriere.c.ownZone) == id:
		carriere.demissionner()
	if p.kind == "garage":
		carriere.depots.rendre_toutes(id)
	(s.owned as Dictionary).erase(id)
	(s.stock as Dictionary).erase(id)
	if loue:
		Partie.gagner(caution(p), "Caution rendue : %s" % p.nom)
	elif p.kind == "garage" and (carriere.c.soc as Dictionary).has(id):
		Societe.dissoudre(carriere.c.soc[id], v)
		(carriere.c.soc as Dictionary).erase(id)
		Interface.notifier("Garage revendu : prêt soldé, le reste du compte vous revient.", "bien")
	else:
		Partie.gagner(v, "Revente : %s" % p.nom)
	_change(id)
	return ""


## Usine à nous où la marque n'est pas encore fondée (la plus grande), ou "".
func usine_achetee() -> String:
	var l := catalogue().filter(func(p: Dictionary) -> bool: return p.kind == "usine" and a(p.id))
	l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x.fac) > int(y.fac))
	return str(l[0].id) if not l.is_empty() else ""


func _change(id: String) -> void:
	maj_monde()
	Partie.emettre("carriere:immo", {"bien": id})
	Sauvegarde.sauvegarder()


# ═══════════ Garage privé ═══════════

## Places dans les garages privés des logements achetés (js/52 parkCap ; un logement loué n'en donne pas).
func places() -> int:
	var n := 0
	for p: Dictionary in catalogue():
		if p.kind == "logement" and titre(p.id).get("mode", "") == "achat":
			n += int(p.get("parking", 0))
	return n


func places_libres() -> int:
	return maxi(0, places() - (s.cars as Array).size())


## Indices des voitures garées dans CE logement : les places se remplissent dans l'ordre du catalogue (js/52 garageOf).
func garage_de(id: String) -> Array:
	var k := 0
	for p: Dictionary in catalogue():
		if p.kind != "logement" or titre(p.id).get("mode", "") != "achat":
			continue
		var n := int(p.get("parking", 0))
		if p.id == id:
			return range(k, k + n)
		k += n
	return []


func garer(v: Dictionary) -> bool:
	if v.is_empty() or places_libres() <= 0:
		return false
	(s.cars as Array).append(v.duplicate(true))
	return true


## Prend la voiture garée n° i : la vôtre prend sa place dans le garage (js/52 takeCar).
func prendre(i: int) -> bool:
	if i < 0 or i >= (s.cars as Array).size() or not carriere.essai.is_empty():
		return false
	var v: Dictionary = s.cars[i]
	s.cars[i] = carriere.voiture_joueur().duplicate(true)
	carriere.changer_voiture(v)
	Partie.emettre("carriere:immo", {"bien": "cars"})
	Sauvegarde.sauvegarder()
	return true


## Gare votre voiture et reprend la vieille Noroît IV du début (js/52 parkCurrent).
func garer_la_mienne() -> bool:
	if carriere.voiture_joueur().id == "vieille" or not carriere.essai.is_empty() or not garer(carriere.voiture_joueur()):
		return false
	carriere.changer_voiture(Concessions.VIEILLE)
	Partie.emettre("carriere:immo", {"bien": "cars"})
	Sauvegarde.sauvegarder()
	return true


# ═══════════ Coffre ═══════════

func capacite_coffre(id: String) -> int:
	if id == "appart":
		return STUDIO_COFFRE
	if not a(id):
		return 0
	var n := int(bien(id).get("stock", 0))
	return n / 2 if titre(id).mode == "loc" else n


func coffre(id: String) -> Array:
	if not (s.stock as Dictionary).has(id):
		s.stock[id] = []
	return s.stock[id]


func ranger(id: String, i: int) -> bool:
	var inv := carriere.jeu.atelier.inventaire
	if i < 0 or i >= inv.objets.size() or coffre(id).size() >= capacite_coffre(id):
		return false
	coffre(id).append(inv.objets[i])
	inv.retirer(i)
	return true


## Coffre d'un logement vu par la réserve de pièces (js/59 homeChest) : {} si ce lieu n'est pas un logement.
func reserve(lieu: String) -> Dictionary:
	if lieu != "appart" and bien(lieu).get("kind", "") != "logement":
		return {}
	return {"objets": coffre(lieu), "cap": capacite_coffre(lieu)}


func reprendre(id: String, i: int) -> bool:
	var inv := carriere.jeu.atelier.inventaire
	if i < 0 or i >= coffre(id).size() or inv.plein():
		return false
	inv.ajouter(coffre(id).pop_at(i))
	return true


# ═══════════ Nuits ═══════════

static func fait_nuit() -> bool:
	return Partie.minute >= NUIT_DES or Partie.minute < NUIT_FIN


static func heure(m: int) -> String:
	return "%d h%s" % [m / 60, " %02d" % (m % 60) if m % 60 > 0 else ""]


func reveil(id: String) -> int:
	return int(bien(id).get("reveil", REVEIL)) if a(id) else REVEIL


## Passe la nuit (js/40 sleep, js/52 sleepIn) : réveil selon le logement, révisions pour la compétence la moins avancée.
func dormir(id: String) -> bool:
	if not fait_nuit() or (id != "appart" and not a(id)):
		return false
	var w := reveil(id)
	var bilan := BilanJournee.texte(carriere)      # avant minuit : ce que la nuit apporte (stage fini, paie) est pour demain
	BilanJournee.recommencer(carriere, true)
	if Partie.minute >= w:
		Partie.minute = 0.0
		Partie.jour += 1
		Partie.nouveau_jour.emit(Partie.jour)
	Partie.minute = float(w)
	carriere.jeu.atelier.avancer()             # la nuit est jouée avant d'être enregistrée : la recharger ne l'efface pas
	carriere.employes.avancer()
	carriere.noir.avancer()
	Partie.emettre("immobilier:nuit", {})
	Sauvegarde.sauvegarder()
	Interface.notifier("Une bonne nuit de sommeil. Jour %d, %s." % [Partie.jour, heure(w)], "bien")
	if bilan != "":
		Interface.notifier(bilan, "info")
	var poche := PremiersPasPatron.ou_est_l_argent(carriere)
	if poche != "":
		Interface.notifier(poche, "bien")
	var ou := carriere.patron.conseil_des_prix()
	if ou != "":
		Interface.notifier("%s : des clients repartent faute de place et vos notes sont bonnes. Vous pouvez monter vos prix : ordinateur du bureau, « Changer mes prix »." % StockAtelier.nom_lieu(ou), "bien")
	var p := bien(id)
	var n := int(p.get("repos", 0)) if a(id) else 0
	if n > 0 and titre(id).mode == "loc":
		n = n / 2
	if n > 0:
		var xp: Dictionary = carriere.jeu.atelier.xp
		var ks := ReglesCarriere.competences().map(func(k: Array) -> String: return str(k[0]))
		var k: String = Entretien.tri_stable(ks, func(x: String) -> float: return float(xp.get(x, 0.0)))[0]
		xp[k] = float(xp.get(k, 0.0)) + n
		Interface.notifier("Bien reposé : +%d d'expérience en %s." % [n, ReglesCarriere.nom_competence(k).to_lower()], "bien")
	return true


# ═══════════ Chaque jour ═══════════

## Charges et loyers des semaines échues, prestige (js/52 « day »). Un garage paie les siennes sur son compte.
func nouveau_jour(d: int) -> void:
	var total := 0.0
	var det := []
	for id: String in s.owned:
		var p := bien(id)
		var w: Dictionary = s.owned[id]
		if p.is_empty():
			continue
		while d - int(w.paidTo) >= 7:
			w.paidTo = int(w.paidTo) + 7
			var c := semaine(id)
			if p.kind == "garage" and w.mode == "achat":
				Societe.op(carriere.societe(id), -c, "Charges du garage : %s" % p.nom, "ch")
			else:
				total += c
			det.append([p.nom, c])
			var at := carriere.jeu.atelier
			if w.mode == "achat" and int(p.get("prestige", 0)) > 0 and at.reputation < 80.0:
				at.reputation = minf(80.0, ReglesAtelier.r2(at.reputation + float(p.prestige)))
	if total <= 0.0:
		return
	Partie.argent -= total
	Partie.argent_change.emit(Partie.argent)
	(s.hist as Array).append({"day": d, "total": total, "det": det})
	while (s.hist as Array).size() > 8:
		(s.hist as Array).pop_front()
	Interface.notifier("Charges de vos biens : −%s%s" % [Partie.euros(total), ". Votre compte est à découvert : elles pèsent lourd." if Partie.argent < 0.0 else ""], "alerte" if Partie.argent < 0.0 else "attention")


# ═══════════ En ville ═══════════

## Carte (pastilles « à vendre ») et panneaux des façades : seulement pour ce qui n'est pas encore à vous (js/52 refreshWorld).
func maj_monde() -> void:
	for p: Dictionary in catalogue():
		var z := Monde.zone(str(p.id))
		if z.is_empty():
			continue
		z.immo = not a(p.id) and not carriere.siege(p.id) and not p.has("nosign")
		if _panneaux.has(p.id) and is_instance_valid(_panneaux[p.id]):
			(_panneaux[p.id] as Node3D).visible = z.immo
		elif z.immo:
			_panneaux[p.id] = _panneau(p, z)
	var ou := [marque_hote, lieu_hote] if Partie.invite else carriere.installee()
	var nom: String = ou[0]
	var lieu: String = ou[1]
	var prevu: Array = chantier_hote if Partie.invite else TerrainReserve.chantier(carriere)
	_terrain(nom if lieu == "" else "", prevu if nom == "" else ["", 0])
	_facade(nom if lieu != "" else "", lieu)


var usine: SiegeMarque              ## bâtiment posé sur le terrain industriel, ou null
var marque_hote := ""               ## en visite : marque de l'hôte installée sur ce terrain ("" : aucune)
var lieu_hote := ""                 ## en visite : usine achetée où elle siège ("" : le terrain)
var chantier_hote := ["", 0]        ## en visite : terrain réservé par l'hôte, [nom, étape]
var chantier: ChantierMarque        ## terrain réservé, ou null
var enseigne: Node3D                ## nom de la marque sur une usine achetée, ou null
const TERRAIN := ["Terrain industriel à vendre", "Terrain à vendre"]


## Le terrain industriel une fois la marque installée : il n'est plus à vendre, ni sur la carte, ni sur sa porte, et son usine y est.
## En visite, c'est le monde de l'hôte : on y voit la sienne ou le terrain nu, la nôtre attend chez nous.
func _terrain(marque: String, prevu := ["", 0]) -> void:
	var z := Monde.zone("terrain")
	z.nom = "Siège " + OutilsBE.de(marque) if marque != "" else ("Terrain réservé : %s" % prevu[0] if prevu[1] > 0 else TERRAIN[0])
	z.court = marque if marque != "" else ("Terrain réservé" if prevu[1] > 0 else TERRAIN[1])
	if carriere.jeu == null or carriere.jeu.ville == null:
		return
	if not (is_instance_valid(chantier) and chantier.marque == prevu[0] and chantier.etape == prevu[1]):
		if is_instance_valid(chantier):
			chantier.queue_free()
		chantier = null
		if prevu[1] > 0:
			chantier = ChantierMarque.dresser(carriere.jeu, str(prevu[0]), int(prevu[1]))
	if is_instance_valid(usine):
		if usine.marque == marque:
			return
		usine.queue_free()
	usine = null
	SiegeMarque.chantier(carriere.jeu.ville, marque == "" and prevu[1] == 0, marque == "" and prevu[1] < 2)
	if marque != "":
		usine = SiegeMarque.poser(carriere.jeu, marque)


## Marque installée dans une usine achetée : son nom sur la façade.
func _facade(nom: String, lieu: String) -> void:
	if is_instance_valid(enseigne):
		enseigne.queue_free()
	enseigne = null
	if nom != "" and carriere.jeu and carriere.jeu.ville and not Monde.zone(lieu).is_empty():
		enseigne = SiegeMarque.enseigner(carriere.jeu, lieu, nom)


func _panneau(p: Dictionary, z: Dictionary) -> Node3D:
	var e: Vector2 = z.entree
	var n: Vector2 = z.n
	var ry := atan2(-n.x, -n.y)
	var t := Vector2(cos(ry), -sin(ry))
	var u := float(p.signU)
	if p.kind == "garage":   # sur le mur, entre deux baies (js/52 le met devant une baie ouverte)
		u = -float(z.w) * 0.14 if int(z.np) == 3 else 0.0
	var q := e - n * 0.42 + t * u
	var y := Regions.instance.hauteur_sol(q.x, q.y) if Regions.instance else 0.0
	var l := float(p.signW)
	var pan := Enseigne.creer(carriere.jeu, "À VENDRE", "Agence du Quartier", Color("c4281c"), Color.WHITE, l, l * 0.5, true, 90.0)
	pan.name = "AVendre_" + str(p.id)
	pan.position = Vector3(q.x, float(p.signY) + y, q.y)
	pan.rotation.y = ry
	return pan


## Fin de partie : la carte des zones est partagée entre les parties, on lui rend ses biens à vendre.
func oublier() -> void:
	var terrain := Monde.zone("terrain")
	terrain.nom = TERRAIN[0]
	terrain.court = TERRAIN[1]
	for p: Dictionary in catalogue():
		var z := Monde.zone(str(p.id))
		if not z.is_empty():
			z.immo = not p.has("nosign")
