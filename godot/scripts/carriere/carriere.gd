class_name Carriere
extends Node
## La carrière de mécanicien (portage de js/42-meca-carriere.js, MWC) : l'EMPLOI (où l'on travaille : apprenti puis
## mécanicien au Garage du Coin, Ventoux, Maison Aurèle, Scuderia Brivio, patron de son garage) et la PROPRIÉTÉ (le Garage
## du Coin repris, indépendante de l'emploi : on peut posséder un garage et travailler ailleurs). Diplômes et stages
## (centre de formation), prêts (banque), paie à la semaine, loyer du garage, promotion d'apprenti à mécanicien.
## Les compétences et la réputation sont celles de l'atelier (jeu.atelier.xp, jeu.atelier.reputation).
##
## ═══ API ═══
##   employeur() → {id, nom, lieu, zone, salaire, paie, part, sem, mois, niveauxAutorises, loyer, net, compte, rang}  (MWC.employer)
##   embaucher(id) · demissionner() · possede(zone) · garages_possedes() · reprendre_garage() → raison · revendre_garage()
##   travailler_au_coin() · profil() · objectifs() · tutoriel() · emprunter(x) → bool · rembourser(i) · du()
##   inscrire_diplome(id) → raison · inscrire_stage(comp) → raison · reussir_examen(ok) · nouveau_jour(jour)
## Événements : carriere:emploi {id}, carriere:diplome {id}, carriere:paie {montant}.

var jeu: Jeu
var c := {}            ## état enregistré (js/42 newC)
var patron: Patron     ## réglages et vie du patron de ses garages (js/66), état dans c.pat
var depots: Depots     ## voitures déposées quand on travaille ailleurs, réglage dans c.pat
var employes: Employes ## salariés de ses garages (js/60), état dans c.equipe
var arnaque: Arnaque   ## honnêteté (js/49), état dans c.arn
var immo: Immobilier   ## logements, garages, usines, voitures garées (js/52), état dans c.immo
var logis: Logements   ## intérieurs des logements (js/52a)
var usines: Usines     ## intérieurs des usines (js/52u)
var gestion: Gestion   ## registre, rentabilité, tableau de bord (js/65), état dans c.pat.gest
var marque: EntrepriseBE:  ## sa marque de voitures (js/21, lot 13), état dans c.marque ; vide tant qu'elle n'est pas fondée
	set(v):
		marque = v
		marque.cloture = _cloture_marque
var noir: Noir         ## travail au noir dans la cour du studio (js/43), état dans c.noir


static func etat_neuf() -> Dictionary:
	return {"emp": "aucun", "grade": 0, "qual": 0, "mission": null, "missions": 0, "notes": [], "hired": 0, "payFrom": 0, "dipl": {}, "loans": [], "refus": {}, "form": null,
		"stats": {"jobs": 0, "paid": 0, "vid": 0, "earn": 0.0}, "everMeca": false, "ownZone": null, "coin": false, "t": {}, "soc": {}, "pat": {"g": {}, "gest": {}}, "equipe": {"seq": 0, "g": {}},
		"car": {}, "deal": {"sold": []}, "noir": {}, "arn": {}, "immo": {}, "but": "", "soirs": SoireesLibres.etat_neuf(),
		"journee": BilanJournee.neuve(), "visites": BilanJournee.visites_neuves()}


func _init() -> void:
	c = etat_neuf()
	patron = Patron.new(self)
	patron.etat = c.pat
	gestion = Gestion.new(self)
	employes = Employes.new(self)
	employes.etat = c.equipe
	patron.effectif = employes.effectif
	depots = Depots.new(self)
	noir = Noir.new(self)
	c.noir = noir.n
	arnaque = Arnaque.new(self)
	c.arn = arnaque.s
	marque = EntrepriseBE.new()
	Sauvegarde.apres_chargement.connect(_au_chargement)
	Partie.argent_change.connect(func(_x: float) -> void: TerrainReserve.avancer(self))
	immo = Immobilier.new(self)
	logis = Logements.new()
	logis.carriere = self
	add_child(logis)
	usines = Usines.new()
	usines.carriere = self
	add_child(usines)
	c.immo = immo.s


func _atelier() -> Atelier:
	return jeu.atelier


func jour() -> int:
	return Partie.jour


func reputation() -> float:
	return _atelier().reputation if _atelier() else 0.0


func changer_reputation(dr: float) -> void:
	if _atelier():
		_atelier().reputation = clampf(ReglesAtelier.r2(reputation() + dr), 0.0, 100.0)


func niveau(comp: String) -> int:
	return _atelier().niveau(comp) if _atelier() else 1


func profil() -> Dictionary:
	return {"niveau": niveau, "rep": reputation(), "dipl": c.dipl}


# ═══════════ Emploi et propriété ═══════════

## L'emploi actuel au format de js/42 MWC.employer() (c'est le fournisseur d'employeur de l'atelier).
func employeur() -> Dictionary:
	var id: String = c.emp if not ReglesCarriere.emploi(str(c.emp)).is_empty() else "aucun"
	var e := ReglesCarriere.emploi(id)
	var nom := str(e.nom) + (" · " + str(e.lieu) if str(e.get("lieu", "")) != "" and not str(e.nom).ends_with(str(e.lieu)) else "")
	var lieu := str(e.get("lieu", ""))
	var zone: Variant = e.get("zone")
	if id == "fondateur":
		nom = "Fondateur de " + (str(c.get("founded")) if c.get("founded") else "votre marque")   # js/42 employer
	if id == "proprio":
		zone = c.ownZone
		lieu = StockAtelier.nom_lieu(str(zone)) if zone != null else ""
		nom = "Patron · " + lieu
	var sem := float(e.get("sem", 0.0))
	var rang := int(e.get("rang", 0))
	if id == "ing":                       # js/42 employer : le grade fait la paie et le rang
		var g := MissionsBE.grade(self)
		nom = str(g.n) + " · Centre technique"
		sem = float(g.sem)
		rang = 3 + int(c.get("grade", 0))
	var paie := str(e.get("paie", "tache"))
	return {"id": id, "nom": nom, "lieu": lieu, "zone": zone, "salaire": sem if paie == "mois" else float(e.get("part", 0.0)), "paie": paie,
		"part": float(e.get("part", 0.0)), "sem": sem, "mois": ReglesAtelier.rond(sem * 30.0 / ReglesCarriere.PAYDAYS),
		"niveauxAutorises": int(e.get("niv", 0)), "loyer": float(e.get("loyer", 0.0)), "net": bool(e.get("net", false)),
		"compte": bool(e.get("net", false)), "rang": rang}


## Le poste de patron de ce garage, quel que soit l'emploi actuel (voitures qu'on y dépose).
func patron_de(zone: String) -> Dictionary:
	var id := "patron" if zone == "garage1" else "proprio"
	var e := ReglesCarriere.emploi(id)
	return {"id": id, "nom": "Patron · " + StockAtelier.nom_lieu(zone), "lieu": StockAtelier.nom_lieu(zone), "zone": zone, "salaire": 1.0, "paie": "tache", "part": 1.0, "sem": 0.0, "mois": 0.0,
		"niveauxAutorises": int(e.get("niv", 10)), "loyer": 0.0, "net": true, "compte": true, "rang": int(e.get("rang", 2))}


## L'employeur pour cette voiture : soi-même si on l'a déposée à son garage.
func employeur_de(o: Dictionary) -> Dictionary:
	return _atelier().employeur_de(o) if o.has("depot") and _atelier() else employeur()


## Embauche (js/42 hire) : change de poste, la paie à la semaine repart d'aujourd'hui.
func embaucher(id: String) -> bool:
	if ReglesCarriere.emploi(id).is_empty():
		return false
	c.emp = id
	c.hired = jour()
	c.payFrom = jour()
	if id != "ing":
		c.mission = null
	if ReglesCarriere.POSTES_MECA.has(id):
		c.everMeca = true
	if id == "patron":
		c.coin = true         # travailler au Garage du Coin comme patron = en être propriétaire
	Partie.emettre("carriere:emploi", {"id": id})
	return true


func demissionner() -> void:
	c.emp = "aucun"
	c.mission = null
	Partie.emettre("carriere:emploi", {"id": "aucun"})


## Ce garage est-il à vous, quel que soit votre emploi ? (js/42 ownsZone ; garages achetés : js/52)
func possede(zone: String) -> bool:
	if zone == "garage1":
		return bool(c.coin) or c.emp == "patron"
	return immo.a(zone)


func garages_possedes() -> Array:
	var l := ["garage1"] if possede("garage1") else []
	for p: Dictionary in Immobilier.catalogue():
		if p.kind == "garage" and immo.a(p.id):
			l.append(str(p.id))
	return l


## Travailler à son compte dans un garage acheté (js/42 workAt).
func travailler_a(zone: String) -> bool:
	if not possede(zone):
		return false
	c.ownZone = zone
	return embaucher("proprio")


## Conditions pour fonder sa marque (js/42 foundLines) avec cet apport personnel : [{ok, t, now}].
func conditions_fondation(capital: float) -> Array:
	var f: Dictionary = ReglesCarriere.donnees().get("fondation", {})
	var acompte := TerrainReserve.acompte(self)
	var net := Partie.argent - du() + acompte
	var poste: bool = (c.emp == "ing" and int(c.get("grade", 0)) >= 1) or (not garages_possedes().is_empty() and niveau("moteur") >= int(f.niv.moteur))
	return [{"ok": net >= capital, "t": "Apport personnel d'au moins %s (hors prêts à rembourser)" % Partie.euros(capital), "now": "vous : " + Partie.euros(net) + (", dont %s déjà versés pour le terrain" % Partie.euros(acompte) if acompte > 0.0 else "")},
		{"ok": reputation() >= float(f.rep), "t": "Réputation : %d" % int(f.rep), "now": "vous : %d" % int(ReglesAtelier.rond(reputation()))},
		{"ok": poste, "t": "Ingénieur confirmé, ou propriétaire de garage avec moteur niveau %d" % int(f.niv.moteur), "now": "vous : " + str(employeur().nom)}]


## Apport des investisseurs, proportionnel à la réputation et au grade (js/42 investors).
func investisseurs() -> float:
	var k := 0.0
	if c.emp == "ing":
		k = [1.0, 1.0, 1.5, 2.2][clampi(int(c.get("grade", 0)), 0, 3)]
	elif not garages_possedes().is_empty():
		k = 0.8
	var base := float((ReglesCarriere.donnees().fondation as Dictionary).investBase)
	return ReglesAtelier.rond(base * clampf(reputation(), 0.0, 100.0) * k / 1e5) * 1e5


## Année où commence la marque : celle du calendrier de l'ordinateur.
static func annee_fondation() -> int:
	return mini(int(Time.get_date_dict_from_system().year), 2030)


## Ce que les investisseurs ajoutent, dans la monnaie de la trésorerie : la marque compte en euros de 2020 et montre ceux de l'année. Annoncer
## 243 M€ et en montrer 272 au quartier général laissait croire à une erreur.
func investisseurs_annonces(perso: float, apport: float) -> float:
	return EntrepriseBE.monnaie(float(annee_fondation())).k * (perso + apport) - perso


func peut_fonder(capital: float) -> bool:
	return marque.G.is_empty() and conditions_fondation(capital).all(func(x: Dictionary) -> bool: return x.ok)


## Fonde la marque (js/42 foundBrand, js/52 found) dans l'usine achetée `usine`, ou sur le terrain industriel (""). L'épargne, les
## investisseurs et les dettes passent à l'entreprise ; l'usine devient son siège. Renvoie faux si les conditions manquent.
func fonder_marque(nom: String, usine := "") -> bool:
	var f: Dictionary = ReglesCarriere.donnees().fondation
	var i := Usines.info(usine) if usine != "" else {}
	if (usine != "" and not immo.a(usine)) or not peut_fonder(float(i.capital if usine != "" else f.capital)):
		return false
	nom = nom.strip_edges().left(30)
	if nom == "":
		nom = str(immo.s.get("brand", "")) if str(immo.s.get("brand", "")) != "" else "Automobiles Nouvelles"
	var perso := Partie.argent
	var acompte := TerrainReserve.acompte(self)      # déjà versé pour le terrain : il fait partie de l'apport
	c.terrain = null
	var dettes := du()
	var apport := investisseurs()
	var fac := int(i.fac if usine != "" else f.fac)
	if usine != "":
		(immo.s.owned as Dictionary).erase(usine)
		immo.s.brand = ""
		immo.maj_monde()
	Partie.prelever(perso, "Apport au capital " + OutilsBE.de(nom))
	perso += acompte
	c.loans = []
	c.emp = "fondateur"
	c.payFrom = jour()                     # premier salaire versé par sa marque au prorata (PaieFondateur)
	c.paie_marque = {}
	c.founded = nom
	c.foundedIn = {"id": usine, "usine": str(i.nom) if usine != "" else "le terrain industriel", "fac": fac, "apport": perso, "investisseurs": investisseurs_annonces(perso, apport), "day": jour()}
	marque.fonder({"co": nom, "y": annee_fondation(), "cash": perso + apport, "debt": dettes, "fac": fac, "rep": ReglesAtelier.rond(30.0 + clampf(reputation(), 0.0, 100.0) * 0.2)})
	MarcheDurBE.commencer(marque, true)
	immo.maj_monde()
	Partie.emettre("carriere:emploi", {"id": "fondateur"})
	Partie.emettre("carriere:marque", {"nom": nom, "usine": usine})
	return true


## Cette usine est-elle le siège de la marque ?
func siege(id: String) -> bool:
	return not marque.G.is_empty() and c.get("foundedIn") is Dictionary and str(c.foundedIn.get("id", "")) == id


## [nom de la marque, usine achetée où elle siège ("" : le terrain industriel)] ; ["", ""] sans marque.
func installee() -> Array:
	if marque.G.is_empty() or not c.get("foundedIn") is Dictionary:
		return ["", ""]
	return [str(marque.G.co), str(c.foundedIn.get("id", ""))]


func _cloture_marque(an: int, benefice: float) -> void:
	PaieFondateur.cloture(self, an, benefice)


## Oublie une marque en faillite.
func clore_marque() -> void:
	marque = EntrepriseBE.new()
	c.founded = null
	c.foundedIn = null
	immo.maj_monde()
	if c.emp == "fondateur":
		demissionner()


## Reprendre le fonds du Garage du Coin (js/42 counterCoin, buy) : mécanicien, conditions, prix + réserve en poche.
func raison_reprise() -> String:
	var own := ReglesCarriere.reprise()
	if c.emp != "meca":
		return "Il faut être mécanicien au Garage du Coin."
	var m := ReglesCarriere.manquants(own.get("req", {}), profil())
	if not m.is_empty():
		return "Conditions : %s." % ", ".join(m)
	if Partie.argent < float(own.prix) + float(own.reserve):
		return "Il vous faut %s (reprise) et %s pour vos premières pièces." % [Partie.euros(float(own.prix)), Partie.euros(float(own.reserve))]
	return ""


func reprendre_garage() -> String:
	var r := raison_reprise()
	if r != "":
		return r
	# js/42 + js/57 : le prix de reprise est l'apport, la réserve part sur le compte du garage (premières pièces)
	var own := ReglesCarriere.reprise()
	Partie.depenser(float(own.prix) + float(own.reserve))
	var s := Societe.creer("garage1", "Garage du Coin", jour())
	Societe.op(s, float(own.reserve), "Apport pour les premières pièces", "cap")
	c.soc["garage1"] = s
	c.coin = true
	embaucher("patron")
	return ""


## Revente du fonds (js/42 sellCoin) : 60 % du prix ; si l'on y travaillait, le nouveau patron vous garde comme mécanicien.
func revendre_garage() -> void:
	depots.rendre_toutes("garage1")
	c.coin = false
	var produit := float(ReglesCarriere.reprise().prix) * 0.6
	if (c.soc as Dictionary).has("garage1"):
		Societe.dissoudre(c.soc.garage1, produit)
		(c.soc as Dictionary).erase("garage1")
	else:
		Partie.gagner(produit)
	if c.emp == "patron":
		embaucher("meca")
	else:
		Partie.emettre("carriere:emploi", {"id": c.emp})


## Propriétaire du Garage du Coin qui travaillait ailleurs : il revient y travailler (js/42 workCoin).
func travailler_au_coin() -> bool:
	if not c.coin:
		return false
	return embaucher("patron")


## Promotion d'apprenti à mécanicien (js/42 promoCheck) : 6 voitures rendues et le niveau 3 en entretien (ReglesCarriere.promotion).
func verifier_promotion() -> bool:
	var pr := ReglesCarriere.promotion()
	if c.emp == "apprenti" and int(c.stats.jobs) >= int(pr.jobs) and niveau("entretien") >= int(pr.niv):
		embaucher("meca")
		Interface.notifier("Le patron vous nomme mécanicien : %d %% de la main-d'œuvre pour vous au lieu de %d %%, et des travaux plus délicats." % [int(float(ReglesCarriere.emploi("meca").part) * 100.0), int(float(ReglesCarriere.emploi("apprenti").part) * 100.0)], "bien")
		return true
	return false


## Partie enregistrée quand il fallait le niveau 4 : promu tout de suite, sans attendre la prochaine voiture. Pas chez l'hôte : sa partie n'est pas la nôtre.
func _au_chargement() -> void:
	if not Partie.invite:
		verifier_promotion()
	BilanJournee.reprendre(self)
	_argent = Partie.argent


## Mode administrateur (js/54) : l'argent remonte dès qu'il passe sous la moitié.
func argent_change(x: float) -> void:
	BilanJournee.depense(self, _argent - x)
	_argent = x
	if Admin.actif(self) and x < Admin.ARGENT * 0.5:
		Admin.appliquer.call_deferred(self)


## Bus d'événements de la partie.
func sur_evenement(nom: String, d: Dictionary) -> void:
	if nom == "atelier:voiture_rendue":
		voiture_rendue(d)
		var a := _atelier()
		if a == null or a.qui != "g":                  # rendue par l'ami : dans son bilan à lui
			BilanJournee.rendue(self, d)
		if a and a.qui == "g" and a.compte_ami != "" and possede(str(d.get("zone", ""))):      # rendue par l'ami : à son nom (js/65 « rec »)
			gestion.G(str(d.zone)).pers[a.compte_ami] = {"nom": a.nom_invite, "poste": "associe"}
			patron.rendue(d, a.compte_ami)
		else:
			patron.rendue(d)
		noir.rendue(d)
	elif nom == "atelier:voiture_equipe":
		# voiture rendue par un salarié (js/41 doneStaff, js/66) : la facture entre au compte du garage
		if float(d.get("facture", 0.0)) > 0.0:
			Societe.op(societe(str(d.zone)), float(d.facture), "Voiture rendue : " + str(d.voiture), "ca")
		patron.rendue(d, str(d.get("emp", "?")))
	elif nom == "tuning:rendue":
		c.stats.tune = int(c.stats.get("tune", 0)) + 1
		if _atelier() == null or _atelier().qui != "g":
			BilanJournee.preparee(self, d)
	elif nom == "carriere:operation":
		patron.operation(str(d.zone), float(d.dx), str(d.motif), str(d.cat))
	elif nom == "atelier:client_arrive":
		patron.arrivee(d.get("ordre", {}))
	elif nom == "atelier:file_perdue":
		patron.client_perdu(str(d.zone))
	elif nom == "carriere:entre_usine":
		if EssaiFluidite.en_cours == null:      # l'essai de fluidité y passe tout seul : ce n'est pas une visite
			c.stats.usine_vue = Partie.jour
	elif nom == "monde:concession_construite":
		# concession d'une région, bâtie quand on s'en approche : ses occasions arrivent une par image
		var cm := jeu.find_child("Concession_" + str(d.zone), true, false) as Node3D
		if cm != null:
			_concessions_regions[str(d.zone)] = cm
			maj_parkings(false, true)


## Une voiture rendue (événement de l'atelier) : statistiques, promotion (js/42 jobDone).
func voiture_rendue(job: Dictionary) -> void:
	if job.get("noir", false):
		return   # js/42 : un travail au noir ne compte ni pour le tutoriel ni pour les promotions
	c.stats.jobs = int(c.stats.jobs) + 1
	if (job.get("travaux", []) as Array).has("huile"):
		c.stats.vid = int(c.stats.vid) + 1
	if job.get("depot", false):
		c.stats.depots = int(c.stats.get("depots", 0)) + 1
	var p := float(job.get("part", 0.0))
	if p > 0.0:
		c.stats.paid = int(c.stats.paid) + 1
		c.stats.earn = float(c.stats.earn) + p
	if verifier_promotion():
		job.promotion = "Mécanicien au Garage du Coin : %d %% de la main-d'œuvre dès la prochaine voiture, et des travaux plus délicats." % int(float(ReglesCarriere.emploi("meca").part) * 100.0)


# ═══════════ Société du garage (js/57) ═══════════

## Société d'un garage possédé (créée au besoin, compte à 0, comme js/57 ensure).
func societe(zone: String) -> Dictionary:
	if not (c.soc as Dictionary).has(zone):
		c.soc[zone] = Societe.creer(zone, StockAtelier.nom_lieu(zone), jour())
	return c.soc[zone]


## Zone de la société où l'on travaille (patron dans son garage), ou "" (js/57 active).
func societe_active() -> String:
	var e := employeur()
	if (e.id == "patron" or e.id == "proprio") and e.zone != null and possede(str(e.zone)):
		return str(e.zone)
	return ""


## Mouvement professionnel (js/57 biz) : compte du garage si l'on travaille dans son garage, sinon votre argent.
## `zone` : le garage à soi concerné, même si l'on travaille ailleurs (voitures déposées, pièces de son garage).
func mouvement(dx: float, motif: String, zone := "") -> void:
	var z := zone if zone != "" and possede(zone) else societe_active()
	if z == "":
		if dx > 0.0:
			Partie.gagner(dx)
		else:
			Partie.argent += dx
			Partie.argent_change.emit(Partie.argent)
		return
	Societe.op(societe(z), dx, motif, "ca" if dx > 0.0 else "ch")


func disponible(zone := "") -> float:
	var z := zone if zone != "" and possede(zone) else societe_active()
	return float(societe(z).compte) if z != "" else Partie.argent


## Apport de votre argent au compte du garage (js/57 dep).
func apporter(zone: String, x: float) -> bool:
	if x <= 0.0 or not Partie.depenser(x):
		return false
	Societe.op(societe(zone), x, "Argent apporté par vous", "cap")
	return true


# ═══════════ Banque ═══════════

func du() -> float:
	var t := 0.0
	for l: Dictionary in c.loans:
		t += float(l.rest)
	return t


func pret_max() -> float:
	return ReglesCarriere.pret_max(reputation(), int(employeur().rang))


## Le plus petit prêt proposé par la banque qui couvre `manque`, dans la limite du plafond ; 0 s'il n'y en a pas.
func pret_utile(manque: float) -> float:
	for x: float in ReglesCarriere.donnees().get("prets", []):
		if x >= manque:
			return x if x <= pret_max() - du() else 0.0
	return 0.0


func emprunter(x: float, jours: int = 0, force: bool = false) -> bool:
	var place := maxf(0.0, pret_max() - du())
	if x <= 0.0 or (not force and x > place + 1.0):
		return false
	(c.loans as Array).append(ReglesCarriere.pret(x, jours))
	Partie.gagner(x)
	return true


func rembourser(i: int) -> bool:
	if i < 0 or i >= (c.loans as Array).size():
		return false
	var l: Dictionary = c.loans[i]
	if not Partie.depenser(float(l.rest)):
		return false
	(c.loans as Array).remove_at(i)
	return true


# ═══════════ Formation ═══════════

func inscrire_diplome(id: String) -> String:
	var d := ReglesCarriere.diplome(id)
	if d.is_empty() or (c.dipl as Dictionary).has(id):
		return "Diplôme déjà obtenu."
	if c.form != null:
		return "Une formation est déjà en cours."
	if not ReglesCarriere.tout_ok(d.get("req", {}), profil()):
		return "Conditions non remplies."
	if not Partie.depenser(float(d.cout)):
		return "Il vous faut %s." % Partie.euros(float(d.cout))
	c.form = {"type": "dipl", "id": id, "fin": jour() + int(d.jours)}
	return ""


func inscrire_stage(comp: String) -> String:
	if c.form != null:
		return "Une formation est déjà en cours."
	if not Partie.depenser(float(ReglesCarriere.STAGE.cout)):
		return "Il vous faut %s." % Partie.euros(float(ReglesCarriere.STAGE.cout))
	c.form = {"type": "stage", "id": "stage_" + comp, "comp": comp, "xp": ReglesCarriere.STAGE.xp, "fin": jour() + int(ReglesCarriere.STAGE.jours)}
	return ""


func examen_ouvert() -> bool:
	return c.form is Dictionary and c.form.type == "dipl" and jour() >= int(c.form.fin)


## Résultat de l'examen (js/42 exam) : diplôme et +2 de réputation, ou nouvel essai demain.
func resultat_examen(reussi: bool) -> void:
	if not (c.form is Dictionary) or c.form.type != "dipl":
		return
	var id := str(c.form.id)
	if reussi:
		c.dipl[id] = jour()
		c.form = null
		if _atelier():
			_atelier().reputation = minf(100.0, reputation() + 2.0)
		Partie.emettre("carriere:diplome", {"id": id})
	else:
		c.form.fin = jour() + 1


# ═══════════ Jour après jour (js/42 'day') ═══════════

func nouveau_jour(d: int) -> void:
	var e := employeur()
	# loyer du Garage du Coin, où que l'on travaille : payé par le compte du garage (js/42 + js/57 charge)
	if c.coin:
		Societe.op(societe("garage1"), -float(ReglesCarriere.emploi("patron").get("loyer", 120.0)), "Loyer du garage", "ch")
	for z: String in c.soc:
		Societe.jour_suivant(c.soc[z], d)
	# prêts
	for l: Dictionary in (c.loans as Array).duplicate():
		var p := minf(float(l.per), float(l.rest))
		Partie.argent -= p
		Partie.argent_change.emit(Partie.argent)
		l.rest = ReglesAtelier.r2(float(l.rest) - p)
		if float(l.rest) <= 0.5:
			(c.loans as Array).erase(l)
	# paie à la semaine
	if e.paie == "mois":
		var montant := ReglesCarriere.paie_semaine(d, float(e.sem), int(c.payFrom))
		if montant > 0.0:
			Partie.gagner(montant)
			c.stats.paid = int(c.stats.paid) + 1
			Interface.notifier("Paie à la semaine : %s." % Partie.euros(montant), "bien")
			Partie.emettre("carriere:paie", {"montant": montant})
	PaieFondateur.semaine(self, d)
	if (d - 1) % ReglesCarriere.PAYDAYS == 0:
		c.payFrom = d
	# formations
	var f: Variant = c.form
	if f is Dictionary and d >= int(f.fin):
		if f.type == "stage":
			if _atelier():
				_atelier().xp[f.comp] = float(_atelier().xp.get(f.comp, 0.0)) + float(f.xp)
			c.form = null
			Interface.notifier("Stage terminé : vous avez gagné de l'expérience.", "bien")
		elif not (c.t as Dictionary).has("exam%s%d" % [f.id, int(f.fin)]):
			c.t["exam%s%d" % [f.id, int(f.fin)]] = 1
			Interface.notifier("Votre examen est ouvert : passez au centre de formation.", "bien")
	immo.nouveau_jour(d)
	verifier_promotion()
	maj_parkings()
	arnaque.jour_suivant()
	employes.jour_suivant(d)
	gestion.jour_suivant(d)
	patron.nouveau_jour(d)
	depots.nouveau_jour(d)
	Admin.appliquer(self)


# ═══════════ Objectifs (js/42 tutorial, longGoals) ═══════════

func tutoriel() -> Dictionary:
	if c.emp == "aucun" and not c.everMeca and int(c.stats.jobs) == 0:
		if jeu.mode == "pieton" and jeu.garage.contient(jeu.pieton.global_position):
			return {"titre": "Présentez-vous au comptoir du Garage du Coin", "aide": "Visez le comptoir d'accueil et appuyez sur %s : on vous prendra comme apprenti." % Reglages.nom_touche("interagir"), "zone": "garage1"}
		return {"titre": "Présentez-vous au comptoir du Garage du Coin", "aide": "Roulez jusqu'au faisceau jaune, %s pour descendre, puis au comptoir d'accueil, %s : on vous prendra comme apprenti." % [Reglages.nom_touche("voiture"), Reglages.nom_touche("interagir")], "zone": "garage1"}
	var tune := int(c.stats.get("tune", 0))      # voitures préparées rendues (js/58)
	if Tuning.EMPLOIS.has(c.emp):
		if tune > 0:
			return {}
		return {"titre": "Rendez votre première voiture préparée", "aide": "Un client se gare devant l'atelier : parlez-lui, puis suivez les étapes au poste de travail.", "zone": Tuning.EMPLOIS[c.emp]}
	if int(c.stats.jobs) + tune < 1:
		return PremierClient.etape(jeu.atelier)
	if int(c.stats.vid) < 1:
		return {"titre": "Faites votre première vidange", "aide": "Vidange : huile et filtre à huile, au pont du garage.", "zone": "garage1"}
	if int(c.stats.paid) + tune < 1:
		return {"titre": "Touchez votre première paie", "aide": "Rendez une voiture réparée : votre part de la main-d'œuvre vous est versée.", "zone": ""}
	return {}


## Conditions qui manquent, avec où l'on en est : « Réputation : 35 (vous : 12) ». Ce qui demande un stage vient en premier.
func _manque(req: Dictionary) -> Array:
	var stages := []
	for k: String in req.get("niv", {}):
		if niveau(k) < int(req.niv[k]) and stage_obligatoire(k):
			var suite := "le premier niveau s'apprend en stage, au centre de formation (%s, %d jours)" % [Partie.euros(float(ReglesCarriere.STAGE.cout)), int(ReglesCarriere.STAGE.jours)]
			if c.form is Dictionary:
				suite = ("stage en cours, fini au jour %d" if str(c.form.get("comp", "")) == k else "un stage est nécessaire, après la formation en cours (jour %d)") % int(c.form.fin)
			stages.append("%s : niveau %d (vous : 1) — %s" % [ReglesCarriere.nom_competence(k), int(req.niv[k]), suite])
	return stages + ReglesCarriere.conditions(req, profil()).filter(func(x: Dictionary) -> bool:
		return not x.ok and not stages.any(func(s: String) -> bool: return s.begins_with(str(x.t) + " "))).map(func(x: Dictionary) -> String: return "%s (%s)" % [x.t, x.now])


## Compétence encore au niveau 1 dont même la réparation la plus simple demande le niveau 2 (freinage, moteur, transmission) : aucun client
## n'en confie à un débutant, seul un stage la fait démarrer.
func stage_obligatoire(comp: String) -> bool:
	var siennes: Array = Catalogues.pieces().filter(func(p: Dictionary) -> bool: return p.comp == comp and not p.has("tune"))
	return niveau(comp) < 2 and not siennes.is_empty() and siennes.all(func(p: Dictionary) -> bool: return int(p.niv) > 1)


## Où mener le joueur : au centre de formation si un stage est la prochaine chose à faire et qu'il peut le payer, sinon à `zone`.
func _zone_du_but(req: Dictionary, zone: String) -> String:
	var stage: bool = (req.get("niv", {}) as Dictionary).keys().any(func(k: String) -> bool: return niveau(k) < int(req.niv[k]) and stage_obligatoire(k))
	return "ecole" if stage and c.form == null and Partie.argent >= float(ReglesCarriere.STAGE.cout) else zone


func _but_emploi(id: String, nom: String, zone: String) -> Dictionary:
	var m := _manque(ReglesCarriere.emploi(id).get("req", {}))
	var attente := int(c.refus.get(id, 0)) - Partie.jour
	if m.is_empty() and attente > 0:
		m.append("Nouvelle candidature possible dans %d jour%s" % [attente, "s" if attente > 1 else ""])
	var ou := _zone_du_but(ReglesCarriere.emploi(id).get("req", {}), zone)
	return {"id": "emploi:" + id, "titre": "Être embauché chez " + nom, "manque": m, "zone": ou, "faisable": ou != zone, "pret": "Tout est prêt : demandez un entretien d'embauche à l'accueil."}


func _but_diplome(id: String, titre: String) -> Dictionary:
	var d := ReglesCarriere.diplome(id)
	var m := _manque(d.get("req", {}))
	var pret := "Tout est prêt : inscrivez-vous au centre de formation (%s, %d jours)." % [Partie.euros(float(d.cout)), int(d.jours)]
	if m.is_empty() and c.form is Dictionary:
		if c.form.id != id:
			m.append("Finir d'abord la formation en cours (jour %d)" % int(c.form.fin))
		elif examen_ouvert():
			pret = "La formation est finie : passez l'examen au centre de formation."
		else:
			m.append("Formation en cours, examen à partir du jour %d" % int(c.form.fin))
	elif m.is_empty() and Partie.argent < float(d.cout):
		var emprunt := pret_utile(float(d.cout) - Partie.argent)
		m.append("Inscription : %s (vous : %s)%s" % [Partie.euros(float(d.cout)), Partie.euros(Partie.argent), " — la banque peut vous prêter %s" % Partie.euros(emprunt) if emprunt > 0.0 else ""])
	return {"id": "dipl:" + id, "titre": titre, "manque": m, "zone": "ecole", "pret": pret}


## Le prochain objectif de ce garage (Patron.OBJECTIFS), avec où il en est ; {} s'ils sont tous atteints.
func _but_grandir(z: String) -> Dictionary:
	var suite := patron.suivant(z)
	if suite.is_empty():
		return {}
	if str(suite.id) == "equipe2" and employes.manque_de_ponts(z, "mecanicien") != "":      # le jeu le déconseille ici : il passe après les autres, et n'est jamais le seul but
		suite = {}
		for x: Dictionary in patron.objectifs(z):
			if not x.fait and x.id != "equipe2":
				suite = x
				break
		if suite.is_empty():
			return {}
	var quoi := "Recrutez un premier salarié : au comptoir, ou à l'ordinateur du bureau"
	if employes.effectif(z) > 0:
		quoi = "Prochain but : %s%s (« Mon garage », au comptoir)" % [str(suite.but).left(1).to_lower() + str(suite.but).substr(1), " — %s pour l'instant" % suite.ou if str(suite.ou) != "" else ""]
	return {"id": "patron:" + z, "titre": "Faire grandir votre garage", "manque": [quoi], "zone": z}


## Le garage suivant d'un patron : le moins cher de ceux qui ne sont pas à lui, en ville d'abord, puis dans les régions ; {} s'il les a tous.
func _but_garage() -> Dictionary:
	var a_vendre: Array = Immobilier.catalogue().filter(func(p: Dictionary) -> bool: return p.kind == "garage" and not immo.a(p.id))
	if a_vendre.is_empty():
		return {}
	var en_ville: Array = Monde.zones_ville().map(func(z: Dictionary) -> String: return str(z.id))
	var proches := a_vendre.filter(func(p: Dictionary) -> bool: return en_ville.has(p.id))
	var p: Dictionary = (a_vendre if proches.is_empty() else proches).reduce(func(x: Dictionary, y: Dictionary) -> Dictionary: return y if float(y.prix) < float(x.prix) else x)
	var m := _manque(p.get("req", {}))
	var apport := Immobilier.apport(p)
	if Partie.argent < apport:
		var comptes := 0.0
		for z: String in garages_possedes():
			if not Associes.a_deux(societe(z)):
				comptes += maxf(0.0, float(Societe.distribuable(societe(z)).payable))
		var assez := Partie.argent + comptes * (1.0 - float(Societe.TAX.pfu)) >= apport
		m.append("Avoir l'apport : %s sur %s, le reste à crédit (vous : %s)%s" % [Partie.euros(apport), Partie.euros(float(p.prix)), Partie.euros(Partie.argent),
			(" — vous l'avez déjà en vous versant l'argent de votre garage : dividendes, dans « Compte du garage »" if assez else
			" — l'argent de votre garage se verse en dividendes, dans « Compte du garage »") if comptes >= 100.0 else ""])
	var n := garages_possedes().size()
	var ou := _zone_du_but(p.get("req", {}), str(p.id))
	return {"id": "garage:" + str(p.id), "titre": "Acheter un %s garage" % ("deuxième" if n == 1 else "autre"), "manque": m, "zone": ou, "faisable": ou != str(p.id),
		"pret": "Tout est prêt : %s est à vendre, à crédit avec %s d'apport. Voyez sa porte." % [p.nom, Partie.euros(apport)]}


## Le fondateur : ce que sa marque attend de lui, et où (son siège). Le temps de la marque ne passe qu'à cet écran. [] ou [{id, titre, manque, zone}].
func _but_marque() -> Array:
	var G := marque.G
	if G.is_empty():
		return []
	var lieu := str((c.foundedIn as Dictionary).get("id", "")) if c.get("foundedIn") is Dictionary else ""
	var ou := "au siège %s (%s)" % [OutilsBE.de(str(G.co)), "terrain industriel" if lieu == "" else str(c.foundedIn.usine)]
	var modeles: Array = G.models
	var titre := "Diriger %s" % G.co
	var quoi := "Ventes, usine, recherche et nouveaux modèles : %s. Le temps de la marque ne passe que là-bas." % ou
	if bool(G.over):
		titre = "%s a fait faillite" % G.co
		quoi = "Tournez la page %s : vous pourrez reprendre un emploi, et fonder une autre marque plus tard." % ou
	elif G.get("wiz") != null:
		titre = "Terminer la conception de « %s »" % marque.S.name
		quoi = "Reprenez-la %s." % ou
	elif modeles.is_empty():
		titre = "Concevoir votre première voiture"
		quoi = "Le bureau d'études vous attend %s." % ou
	elif not modeles.any(func(m: Dictionary) -> bool: return m.st == "prod" or m.st == "dev"):
		titre = "Concevoir une nouvelle voiture"
		quoi = "Plus aucun modèle en vente : préparez le suivant %s." % ou
	return [{"id": "marque", "titre": titre, "manque": [quoi], "zone": lieu if lieu != "" else "terrain", "faisable": true}]


## Buts à long terme, dans l'ordre : {id, titre, manque: ce qui reste à remplir, zone, pret: quoi faire quand rien ne manque}.
func objectifs() -> Array:
	var g := []
	if c.emp == "fondateur":
		return _but_marque()
	var e := employeur()
	var pr := ReglesCarriere.promotion()
	var occupe := func(ids: Array) -> bool: return ids.has(c.emp)
	if c.emp == "patron" or c.emp == "proprio":
		var suite := _but_grandir(str(e.zone))
		var achat := _but_garage()
		# qui préfère rester seul (PremiersPasPatron) n'a pas « recrutez » pour seul but jusqu'à la fin
		var seul := not PremiersPasPatron.a_recruter(self, str(e.zone))
		g = ([achat, suite] if seul else [suite, achat]).filter(func(x: Dictionary) -> bool: return not x.is_empty())
	if e.id == "aucun" and not c.everMeca:
		g.append({"id": "apprenti", "titre": "Se faire embaucher au Garage du Coin", "manque": ["Présentez-vous au comptoir d'accueil"], "zone": "garage1"})
	if c.emp == "apprenti":
		var m := []
		if int(c.stats.jobs) < int(pr.jobs):
			var n := int(pr.jobs) - int(c.stats.jobs)
			m.append("Rendre %d voiture%s de plus" % [n, "s" if n > 1 else ""])
		if niveau("entretien") < int(pr.niv):
			m.append("Entretien : niveau %d (vous : %d) — vidanges et filtres le font monter" % [int(pr.niv), niveau("entretien")])
		g.append({"id": "meca", "titre": "Devenir mécanicien au Garage du Coin", "manque": m, "zone": "garage1"})
	if not (c.dipl as Dictionary).has("cap"):
		g.append(_but_diplome("cap", "Passer le CAP de maintenance"))
	if c.emp == "meca" and not c.coin:
		var own := ReglesCarriere.reprise()
		var prix := float(own.prix) + float(own.reserve)
		var m := _manque(own.get("req", {}))
		var zone := _zone_du_but(own.get("req", {}), "garage1")
		if Partie.argent < prix:
			var pret := pret_utile(prix - Partie.argent)
			if m.is_empty() and pret > 0.0:
				zone = "banque"
			m.append("Avoir %s (vous : %s)%s" % [Partie.euros(prix), Partie.euros(Partie.argent), " — la banque peut vous prêter %s" % Partie.euros(pret) if pret > 0.0 else ""])
		g.append({"id": "reprise", "titre": "Reprendre le Garage du Coin", "manque": m, "zone": zone, "faisable": zone != "garage1", "pret": "Tout est prêt : parlez-en au comptoir (%s)." % Partie.euros(prix)})
	if not occupe.call(["ventoux", "aurele", "brivio", "ing"]):
		g.append(_but_emploi("ventoux", "Ventoux Automobiles", "garage2"))
	if not (c.dipl as Dictionary).has("bts"):
		g.append(_but_diplome("bts", "Obtenir le BTS de maintenance"))
	if not occupe.call(["aurele", "brivio", "ing"]):      # « ing » oublié dans le web : l'ingénieur n'y voyait que des places de mécanicien
		g.append(_but_emploi("aurele", "Maison Aurèle", "garage3"))
	if not occupe.call(["brivio", "ing"]):
		g.append(_but_emploi("brivio", "Scuderia Brivio", "garage4"))
	if c.coin or not garages_possedes().is_empty():      # employé et patron à la fois : ses garages ont aussi leurs buts
		if not c.emp in ["patron", "proprio"]:
			for x: Dictionary in [_but_garage(), _but_grandir(garages_possedes()[0])]:
				if not x.is_empty():
					g.append(x)
	if not (c.dipl as Dictionary).has("ing"):
		g.append(_but_diplome("ing", "Obtenir le diplôme d'ingénieur"))
	elif c.emp != "ing":
		g.append({"id": "emploi:ing", "titre": "Rejoindre le centre technique comme ingénieur", "manque": _manque(ReglesCarriere.donnees().ingenieur_requis), "zone": "bureau", "pret": "Tout est prêt : présentez-vous au centre technique."})
	if c.emp == "ing" and int(c.grade) < 3:
		g.append({"id": "grade", "titre": "Devenir %s" % str(ReglesCarriere.donnees().grades_ingenieur[int(c.grade) + 1].n).to_lower(), "manque": MissionsBE.manque_promotion(self), "zone": "bureau", "pret": "Tout est prêt : le centre technique vous attend pour votre promotion."})
	if not marque.G.is_empty():                # redevenu salarié : sa marque l'attend toujours à son siège
		return g + _but_marque()
	var usine := immo.usine_achetee()
	var capital := float(Usines.info(usine).capital if usine != "" else ReglesCarriere.donnees().fondation.capital)
	var manque := conditions_fondation(capital).filter(func(x: Dictionary) -> bool: return not x.ok).map(func(x: Dictionary) -> String: return str(x.t))
	var fonder := {"id": "marque", "titre": "Fonder votre marque", "manque": manque, "zone": "terrain", "pret": "Tout est prêt : rendez-vous au terrain à bâtir."}
	if usine != "":                            # l'usine est payée : c'est là, et c'est la suite
		fonder.zone = usine
		fonder.pret = "Votre usine vous attend : %s. Au bureau d'études, donnez un nom à votre marque et fondez-la." % Immobilier.bien(usine).nom
		return [fonder] + g
	var etapes := _etapes_epargne()
	# une étape prête passe d'abord, quelques jours ; laissée de côté, elle attend dans la liste sans cacher la suite
	g = etapes.filter(func(x: Dictionary) -> bool: return not _etape_lassee(x)) + g + etapes.filter(_etape_lassee)
	g.append(fonder)
	return g


## Pendant qu'on épargne pour sa marque ou pour un autre garage, ce qu'on peut déjà faire : à 25, 50 et 75 % de l'apport de la marque, à la moitié
## de celui du garage suivant. Rien n'est exigé : ni les prix ni les conditions n'en dépendent. Toujours prêtes ; faites, elles disparaissent.
func _etapes_epargne() -> Array:
	var l := []
	if marque.G.is_empty() and (c.emp == "ing" or not garages_possedes().is_empty()):
		var part := TerrainReserve.part(self)
		if part >= 0.25 and str(immo.s.get("brand", "")) == "":
			l.append({"id": "etape:nom", "titre": "Choisir le nom de votre marque", "zone": "terrain",
				"pret": "Vous avez %s de l'apport. Au terrain industriel à vendre, écrivez déjà son nom : il est gardé. Vous pouvez aussi réserver le terrain." % _pour_cent(part)})
		if part >= 0.5 and not c.stats.has("usine_vue"):
			l.append({"id": "etape:usine", "titre": "Visiter l'usine à vendre", "zone": "usine1",
				"pret": "Vous avez %s de l'apport pour votre marque. L'usine se visite à pied, sans rien acheter : chaîne en marche, bureau d'études, quai." % _pour_cent(part)})
		if part >= 0.75 and not voiture_dessinee():
			l.append({"id": "etape:voiture", "titre": "Dessiner une première idée de voiture", "zone": "bureau",
				"pret": "Vous avez %s de l'apport pour votre marque. Le bureau d'études libre du centre technique est gratuit et ouvert à tous. Votre marque pourra partir de ce dessin." % _pour_cent(part)})
	var achat := _but_garage() if not garages_possedes().is_empty() else {}
	if not achat.is_empty():
		var p := Immobilier.bien(str(achat.id).trim_prefix("garage:"))
		if immo.conditions_ok(p) and Partie.argent >= Immobilier.apport(p) * 0.5 and Partie.argent < Immobilier.apport(p) and not c.stats.has("vu_" + str(p.id)):
			l.append({"id": "etape:" + str(p.id), "titre": "Voir le garage à vendre : %s" % p.nom, "zone": str(p.id),
				"pret": "Vous avez %s de l'apport. À sa porte, la fiche dit ses ponts, son prix et ce qu'il coûte par jour." % _pour_cent(Partie.argent / Immobilier.apport(p))})
	for x: Dictionary in l:
		x.manque = []
	return l


static func _pour_cent(part: float) -> String:
	return "%d %%" % mini(100, int(part * 100.0))


func _etape_lassee(x: Dictionary) -> bool:
	return Partie.jour - int((c.get("etapes", {}) as Dictionary).get(x.id, Partie.jour)) >= BUT_LASSE


## Le joueur a-t-il changé quelque chose à la voiture du bureau d'études libre ? L'ouvrir ne suffit pas.
func voiture_dessinee() -> bool:
	var l: Variant = c.get("libre")
	return l is Dictionary and l.get("S") is Dictionary and JSON.stringify(l.S) != JSON.stringify(LibreBE.new({}).S)


## Acheter sa première voiture : proposé dans « Ma carrière » après le CAP, dès qu'on peut en payer une (comptant ou l'apport d'un crédit).
## Affiché en jeu seulement si le joueur le choisit : rien n'y oblige. [] ou [{id, titre, manque, zone, pret}].
func but_voiture() -> Array:
	if not (c.car as Dictionary).is_empty() or not essai.is_empty() or not (c.dipl as Dictionary).has("cap"):
		return []
	var rep := Concessions.reprise(voiture_joueur())
	var mieux := {}
	for co: Dictionary in Concessions.CONC:
		for o: Dictionary in Concessions.stock(str(co.id), Partie.jour, c.deal.sold):
			if mieux.is_empty() or float(o.prix) < float(mieux.prix):
				mieux = o
	if mieux.is_empty():
		return []
	var net := maxf(0.0, float(mieux.prix) - rep)
	var apport := Concessions.rond(net * 0.2)
	if Partie.argent < apport:
		return []
	return [{"id": "voiture", "titre": "Acheter votre première voiture (si vous voulez)", "manque": [], "zone": str(mieux.conc),
		"pret": "%s : %s, %s, votre vieille voiture reprise. Sur la carte (%s) : « Concessions… »." % [Concessions.conc(str(mieux.conc)).nom, Concessions.nom_offre(mieux),
			("%s comptant" % Partie.euros(net)) if Partie.argent >= net else "%s maintenant puis à crédit" % Partie.euros(apport), Reglages.nom_touche("carte")]}]


## Objectif courant (js/42 currentGoal) : la voiture à rejoindre ou à l'essai, la fin de journée, le tutoriel, le but choisi dans « Ma carrière », les premiers pas
## du patron, sinon le premier but à long terme. Un but dont tout est rempli passe devant les autres : sans cela, la reprise du garage n'était
## jamais proposée. Un patron ne se voit jamais proposer un emploi. {titre, aide, zone, voiture?}.
func objectif_courant() -> Dictionary:
	for t: Dictionary in [_voiture_a_rejoindre(), fin_de_journee(), client_employeur(), attente_piece(), tutoriel()]:
		if not t.is_empty():
			t.tuto = true
			return t
	if but() == AUCUN_BUT:
		return {}
	var g := objectifs()
	for x: Dictionary in (but_voiture() if but() == "voiture" else []) + g:
		if x.id == but():
			return _affiche(x)
	var pas := PremiersPasPatron.etape(self) if c.emp != "fondateur" else {}      # sa marque passe avant les garages qu'il a gardés
	if not pas.is_empty():
		pas.tuto = true
		return pas
	var patron_ici: bool = c.emp == "patron" or c.emp == "proprio"
	if patron_ici:                                        # son garage d'abord, dans l'ordre
		g = g.filter(func(x: Dictionary) -> bool: return not str(x.id).begins_with("emploi:"))
	if g.is_empty():
		return {}
	var o: Dictionary = g[0]
	if not patron_ici:
		for x: Dictionary in g:
			if (x.manque as Array).is_empty():
				o = x
				break
	return _affiche(o)


## Un but tel qu'on l'affiche : ce qu'il faut faire, et où.
func _affiche(o: Dictionary) -> Dictionary:
	if (o.manque as Array).is_empty():
		var vu: Dictionary = c.get("but_vu", {})
		var autre := ""
		if str(vu.get("titre", "")) == str(o.titre) and Partie.jour - int(vu.jour) >= BUT_LASSE:
			autre = "\nPas envie ? Choisissez un autre but dans « Ma carrière » (%s)." % Reglages.nom_touche("carriere")
		return {"titre": o.titre, "aide": str(o.get("pret", "")) + autre, "zone": o.zone, "id": o.id}
	if o.get("faisable", false):              # il manque encore quelque chose, mais on peut s'en occuper tout de suite : un stage, un prêt
		return {"titre": o.titre, "aide": str((o.manque as Array)[0]), "zone": o.zone}
	# pas encore prêt : c'est au travail que l'on gagne argent, niveaux et réputation ; le lieu du but ne sert à rien pour l'instant
	var lieu: Variant = employeur().zone
	if c.emp in ["patron", "proprio", "ing"] or lieu == null:
		return {"titre": o.titre, "aide": str((o.manque as Array)[0]), "zone": o.zone}
	if c.emp == "apprenti":              # « Rendre 2 voitures de plus » le dit déjà
		return {"titre": o.titre, "aide": "\n".join(o.manque), "zone": str(lieu)}
	return {"titre": o.titre, "aide": "%s\nEn attendant, réparez des voitures : vous y gagnez argent et expérience." % (o.manque as Array)[0], "zone": str(lieu)}


const AUCUN_BUT := "aucun"
const BUT_LASSE := 5            ## jours : un but prêt que le joueur laisse de côté ; on rappelle qu'il peut en choisir un autre


## Le but que le joueur a choisi de suivre (id d'un de ses objectifs), AUCUN_BUT, ou "" : le but conseillé. Un but atteint, ou qui n'est plus
## possible, n'est plus dans la liste : le but conseillé revient.
func but() -> String:
	return str(c.get("but", ""))


func choisir_but(id: String) -> void:
	c.but = id


## Voiture livrée ou prêtée par une concession : où elle est, comment y monter, ce qu'il reste de l'essai.
func _voiture_a_rejoindre() -> Dictionary:
	if jeu == null or jeu.voiture == null or (essai.is_empty() and (not livree or jeu.mode == "volant")):
		return {}
	var a_pied := jeu.mode == "pieton"
	if not essai.is_empty():
		var s := int(ceilf(float(essai.reste)))
		var reste := "Essai : encore %d min %02d" % [s / 60, s % 60]
		if a_pied:
			return {"titre": reste, "aide": "La voiture est au repère jaune : %s pour prendre le volant." % Reglages.nom_touche("voiture"), "zone": "", "voiture": true}
		return {"titre": reste, "aide": "Roulez où vous voulez. À la fin, votre voiture vous est rendue là où vous êtes. Pour l'acheter, revenez voir le vendeur.", "zone": str(essai.get("conc", ""))}
	return {"titre": "Prenez le volant de votre voiture", "aide": "Elle est au repère jaune : %s pour monter." % Reglages.nom_touche("voiture"), "zone": "", "voiture": true}


## Garage fermé et plus rien en cours : on va dormir. Sans cela, la fiche ne disait rien et l'on attendait 8 h, onze minutes durant.
## Pour un salarié seulement : un patron a son bureau et ses soirées. Rien non plus pour qui a choisi de ne pas être guidé.
func fin_de_journee() -> Dictionary:
	if jeu == null or jeu.atelier == null or not Immobilier.fait_nuit() or c.emp in ["aucun", "ing", "fondateur"] or but() == AUCUN_BUT or jeu.atelier.zone_emploi() == "" and not Tuning.EMPLOIS.has(c.emp):
		return {}
	if _preparation_a_faire():
		return {}
	if jeu.atelier.ordres.any(func(o: Dictionary) -> bool: return o.get("etat", "") in ["arrivee", "accueil", "travail"] and not o.has("staff") and not _attend_livraison(o)):
		return {}
	var z := _garage_a_faire("")
	return {"titre": "Fin de journée : allez dormir", "aide": "%s à la porte de chez vous, puis « Dormir » : le garage rouvre à 8 h.\nOu %s%s." % [Reglages.nom_touche("interagir"),
		"profitez de la ville" if z == "" else "réparez la voiture déposée à votre garage (%s)" % StockAtelier.nom_lieu(z),
		" : petites annonces devant Pièces Auto Express" if z == "" and noir and noir.n.unlocked else ""], "zone": "appart"}


## Préparateur, carrossier : une commande de son atelier à accepter, à continuer ou à rendre.
func _preparation_a_faire() -> bool:
	var t := Tuning.de(jeu) if Tuning.EMPLOIS.has(c.emp) else null
	return t != null and t.clients.de_zone(Tuning.EMPLOIS[c.emp]).any(func(o: Dictionary) -> bool: return t.clients.livraison(o) < 0)


## … et toutes attendent une pièce : ce qu'on peut faire d'ici là. {} sinon.
func _attente_preparation() -> Dictionary:
	var t := Tuning.de(jeu)
	if t == null or _preparation_a_faire():
		return {}
	var zone: String = Tuning.EMPLOIS[c.emp]
	var l := t.clients.de_zone(zone)
	if l.is_empty():
		return {}
	var due: int = l.map(func(o: Dictionary) -> int: return t.clients.livraison(o)).min()
	var place: bool = l.size() < t.clients.postes(zone).size()
	return {"titre": "Pièces livrées %s" % StockAtelier.texte_echeance(due, jeu.atelier.t_abs()), "zone": zone,
		"aide": "Rien à faire sur %s d'ici là. %s" % ["cette voiture" if l.size() == 1 else "ces voitures",
			"Un autre client peut encore arriver." if place else "Tous les postes sont pris : aucun client ne viendra avant, votre temps est libre."]}


## Tout ce qu'il reste à monter sur cette voiture est commandé : rien à y faire avant la livraison, donc rien qui empêche d'aller dormir.
func _attend_livraison(o: Dictionary) -> bool:
	if o.etat == "travail" and _attend_en_auto(o):
		return true
	if o.etat != "travail" or not Diagnostic.trouvee(o):
		return false
	var reste := Diagnostic.a_remplacer(o).filter(func(id: String) -> bool: return not o.done.has(id))
	var rupture: Array = PremierClient.pieces(jeu.atelier, o).rupture
	return not reste.is_empty() and reste.all(func(id: String) -> bool: return rupture.has(id))


## Le travail automatique a déjà nommé et commandé les pièces, celle de la panne comprise, même si le joueur ne l'a pas cherchée lui-même.
func _attend_en_auto(o: Dictionary) -> bool:
	return float(o.get("attendLivraison", 0.0)) > jeu.atelier.t_abs() and not jeu.atelier.auto_absentes(o).is_empty()


## Un garage à soi, autre que `sauf`, où une voiture déposée peut être réparée tout de suite ; "" sinon.
func _garage_a_faire(sauf: String) -> String:
	for z: String in garages_possedes():
		if z != sauf and jeu.atelier.ordres_de(z).any(func(o: Dictionary) -> bool: return o.has("depot") and not o.has("staff") and (o.etat == "depot" or o.etat == "travail" and not _attend_livraison(o))):
			return z
	return ""


## Employé et patron à la fois, pendant les heures de travail : un client attend au comptoir de l'employeur, l'objectif et le repère y mènent, et
## les buts de patron reviennent quand il n'y a plus personne. Pas si le joueur a déjà un travail en cours, où que ce soit : voiture commencée
## qui peut avancer, pièces neuves en main ou voiture d'un client au volant. {} sinon.
func client_employeur() -> Dictionary:
	if jeu == null or jeu.atelier == null or Partie.invite or but() == AUCUN_BUT or garages_possedes().is_empty() or not jeu.atelier.ouvert():
		return {}
	var a := jeu.atelier
	var zone := a.zone_emploi()
	if zone == "" or possede(zone):
		return {}
	var l := a.ordres.filter(func(o: Dictionary) -> bool: return str(o.zone) == zone and o.get("etat", "") == "accueil" and not a.a_ami(o))
	if l.is_empty() or a.inventaire.objets.any(func(it: Dictionary) -> bool: return it.k == "neuve"):
		return {}
	if a.ordres.any(func(o: Dictionary) -> bool: return o.get("etat", "") == "travail" and not o.has("staff") and not a.a_ami(o) and _commencee(o)):
		return {}
	return {"titre": "Un client vous attend %s" % StockAtelier.au(StockAtelier.nom_lieu(zone)), "zone": zone,
		"aide": "%s, au comptoir%s." % [l[0].client, "" if l.size() == 1 else ", et %d autre%s" % [l.size() - 1, "s" if l.size() > 2 else ""]]}


## Le joueur a mis la main sur cette voiture (au volant, sur un pont, capot ouvert, pièce ôtée ou montée) et peut continuer.
func _commencee(o: Dictionary) -> bool:
	var a := jeu.atelier
	var v := a.voiture_de(o)
	if v and jeu.mode == "volant" and jeu.voiture_conduite == v:
		return true
	return (not (o.done as Dictionary).is_empty() or not (o.rem as Dictionary).is_empty() or int(o.st.capot) == 1 or v and a.pont_de(v) != null) and not _attend_livraison(o)


## En journée, toutes les voitures du garage attendent une livraison : tant que la place est prise, aucun autre client n'est servi. La pièce
## s'achète aussi au magasin, remboursée à la facture : c'est ici qu'on le dit. Sans assez d'argent, ce qu'on peut faire en attendant.
## {} sinon. Patron dans son garage : seulement si la livraison est pour un autre jour (l'express arrive dans l'heure et demie).
func attente_piece() -> Dictionary:
	if jeu == null or jeu.atelier == null or Partie.invite or Immobilier.fait_nuit() or but() == AUCUN_BUT:
		return {}
	if Tuning.EMPLOIS.has(c.emp):
		return _attente_preparation()
	var a := jeu.atelier
	var zone := a.zone_travail()
	if a.zone_emploi() == "" or not a.payeur(zone) in ["emp", "biz"]:
		return {}
	var a_son_compte := a.payeur(zone) == "biz"
	var l := a.ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") in ["arrivee", "accueil", "travail"] and not o.has("staff") and not (o.has("depot") and str(o.zone) != zone))      # son autre garage n'empêche pas celui-ci d'être bloqué
	if l.is_empty() or not l.all(func(o: Dictionary) -> bool: return not o.has("noir") and str(o.zone) == zone and not a.a_ami(o) and _attend_livraison(o)):
		return {}
	var magasin := StockAtelier.magasin_proche(zone)      # une livraison plus proche que l'aller-retour s'attend sur place
	var trajet := float(magasin.get("minutes", 90.0))
	# la voiture la moins chère à débloquer
	var choix := {}
	for o: Dictionary in l:
		var ids: Array = a.auto_absentes(o) if _attend_en_auto(o) else PremierClient.pieces(a, o).rupture
		var due := PremierClient.livraison(a, o, ids)
		if due < 0 or not _attend_en_auto(o) and not (PremierClient.pieces(a, o).commander as Array).is_empty() or due - a.t_abs() < trajet + StockAtelier.GAIN_MIN or a_son_compte and due < (Partie.jour + 1) * 1440:
			return {}                        # une pièce reste à commander, ou arrive bientôt : l'aide habituelle
		var prix := 0.0
		for id: String in ids:
			prix += float(Catalogues.piece(id).prix)
		if choix.is_empty() or prix < float(choix.prix):
			choix = {"prix": prix, "o": o, "ids": ids, "due": due}
	var quand := StockAtelier.texte_echeance(int(choix.due), a.t_abs())
	var autre := _garage_a_faire(zone)     # patron employé ailleurs : ses voitures déposées, à réparer quand il veut
	var a_moi := "" if autre == "" else "\nUne voiture vous attend aussi à votre garage (%s)." % StockAtelier.nom_lieu(autre)
	var n := (choix.ids as Array).size()
	var usagees := a.inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "usagee" and not InventaireAtelier.bloquee(it, a.ordres)).size()
	var trop := a.inventaire.objets.size() + n - ReglesAtelier.INV_MAX      # le magasin reprend les pièces usagées : la place s'y fait
	if not magasin.is_empty() and a.disponible() >= float(choix.prix) and trop <= usagees:
		return {"attente": str(choix.o.id), "titre": "Pièce en attente : allez la chercher", "zone": str(magasin.id),
			"aide": "%s : %s, %s, %s. Aller-retour : environ %s.\n%s livraison %s." % [str(magasin.nom), PremierClient._noms(choix.o, choix.ids), Partie.euros(float(choix.prix)),
				"payé par le compte du garage (la pièce commandée ira au stock)" if a_son_compte else "remboursé à la facture", StockAtelier.duree(trajet),
				"Inventaire plein : vendez-y d'abord vos pièces usagées. Sinon," if trop > 0 else "Sinon,", quand] + a_moi}
	var aider := SoireesLibres._phrase_depannage(self).trim_prefix("Soirée libre ? ")
	return {"attente": str(choix.o.id), "titre": "Pièce en attente : profitez de la ville", "zone": "",
		"aide": "Livraison %s : rien d'autre à faire au garage d'ici là.\n%s" % [quand, "Un essai chez un concessionnaire est gratuit : trois minutes au volant, sans rien acheter." if not c.soirs.essai else
			(aider if aider != "" else "La voiture vous attend.")] + a_moi}


var _attente_dite := ""        ## voiture dont l'attente a déjà été annoncée (non enregistré)
var _argent := 0.0             ## argent à l'image d'avant : une baisse d'un coup est une dépense (BilanJournee)
var _repere := "?"
var _minuterie := 0.0


## Repère de l'objectif sur la carte (js/42 refresh → MW.setMarker), vérifié deux fois par seconde.
func _process(delta: float) -> void:
	_argent = Partie.argent
	employes.avancer()
	employes.animer()
	noir.avancer()
	if not _a_exposer.is_empty():
		var f: Callable = _a_exposer.pop_front()
		var x: Array = f.get_bound_arguments()                   # [parking, place, annonce]
		if is_instance_valid(x[0]):                              # le parking a pu être refait entre-temps
			if FabriqueVoitures.est_en_cache(str(x[2].model)):
				f.call()
			else:                                                # calculé ici, le modèle bloquerait l'image une demi-seconde
				FabriqueVoitures.preparer(str(x[2].model))
				_a_exposer.append(f)
	if not essai.is_empty() and not get_tree().paused and not Interface.bloque_le_jeu():
		essai.reste = float(essai.reste) - delta
		if float(essai.reste) <= 0.0:
			rendre_essai()
	_minuterie -= delta
	if _minuterie > 0.0:
		return
	_minuterie = 0.5
	SoireesLibres.avancer(self)
	SoireesLibres.noter_region(self)
	if livree and jeu.mode == "volant":
		livree = false
	patron.surveiller_heure()
	depots.avancer()
	var g := objectif_courant()
	if g.has("attente") and str(g.attente) != _attente_dite and not Interface.panneau_actif():
		_attente_dite = str(g.attente)
		Interface.notifier("%s. %s" % [g.titre, str(g.aide).get_slice("\n", 0)], "info")
	if not g.is_empty() and not g.has("tuto") and str((c.get("but_vu", {}) as Dictionary).get("titre", "")) != str(g.titre):
		c.but_vu = {"titre": str(g.titre), "jour": Partie.jour}
	if str(g.get("id", "")).begins_with("etape:"):
		if not c.get("etapes") is Dictionary:
			c.etapes = {}
		if not (c.etapes as Dictionary).has(g.id):
			c.etapes[g.id] = Partie.jour
	var zone := str(g.get("zone", ""))
	if Carte.instance == null:
		return
	if g.has("voiture"):                      # une voiture à rejoindre : le repère est sur elle
		if _repere != "voiture":
			_repere = "voiture"
			Carte.instance.definir_repere(jeu.voiture.global_position, "Votre voiture" if essai.is_empty() else "Voiture d'essai")
		return
	if zone == _repere:
		return
	_repere = zone
	Carte.instance.definir_repere(zone if zone != "" else null)   # le guidage affiche le nom du lieu (js/40 setMarker)


## Ligne de la fiche à l'écran : l'objectif de carrière.
func texte_fiche() -> String:
	if Partie.invite:
		return ""                   # nos objectifs nous attendent dans notre partie
	var g := objectif_courant()
	if g.is_empty():
		return ""
	var occupe := not g.has("tuto") and essai.is_empty() and not livree and jeu.atelier.ordres.any(func(o: Dictionary) -> bool: return o.get("etat", "") == "travail" and not o.has("staff") and not o.has("noir"))
	if occupe:              # une réparation en cours : ses étapes d'abord, l'objectif lointain tient en une ligne
		return "[color=#fbb83f]Objectif :[/color] %s" % g.titre
	return "[color=#fbb83f]Objectif :[/color] [b]%s[/b]%s" % [g.titre, "\n[color=#c8ccd2]%s[/color]" % g.aide if str(g.get("aide", "")) != "" else ""]


# ═══════════ Voiture du joueur et concessions (js/42 getCar/setCar, js/42d buy, testDrive) ═══════════

var essai := {}        ## essai en cours {avant, reste (s), conc} (non enregistré)
var livree := false    ## voiture achetée qui attend sur la place de livraison, tant qu'on n'y est pas monté (non enregistré)
var _concessions_regions := {}   ## id de zone → Concession bâtie par une région
var _a_exposer: Array[Callable] = []   ## voitures à poser, une par image (concessions des régions)
var parkings := {}     ## id de concession → Node3D des occasions exposées


## La voiture du joueur au format de js/42 getCar (la vieille Noroît IV tant qu'on n'en a pas acheté).
func voiture_joueur() -> Dictionary:
	return (c.car as Dictionary) if not (c.car as Dictionary).is_empty() else Concessions.VIEILLE


func changer_voiture(v: Dictionary) -> void:
	c.car = v.duplicate()
	appliquer_voiture()


## Donne à la voiture du joueur son modèle et sa couleur (au départ : la vieille Noroît IV de js/42).
func appliquer_voiture() -> void:
	if jeu == null or jeu.voiture == null:
		return
	var car := voiture_joueur()
	var v := jeu.voiture
	v.couleur = Color.hex((int(car.get("color", 0xd8d8d4)) << 8) | 0xff)
	v.changer_modele(str(car.model))
	v.nom_affiche = "Votre vieille Noroît IV" if car.id == "vieille" else str(car.get("nom", v.nom_affiche))


func _concession_monde(cid: String) -> Node3D:
	if jeu == null or jeu.get("ville") == null:
		return null
	if is_instance_valid(_concessions_regions.get(cid)):
		return _concessions_regions[cid]
	var cs: Dictionary = jeu.ville.get("concessions") if jeu.ville.get("concessions") is Dictionary else {}
	return cs.get(cid)


## La voiture achetée (ou d'essai) attend le joueur sur la place de livraison, s'il est à pied (js/42d livrer).
func livrer(cid: String) -> bool:
	if jeu.mode != "pieton":
		return false
	var cm := _concession_monde(cid)
	if cm == null:
		return _livrer_dans_la_rue(cid)
	jeu.voiture.placer(cm.get("livraison"), cm.rotation.y + PI)
	return true


## Occasions du Marché : une boutique sans parking. La voiture attend le long du trottoir, à la place libre la plus proche de la porte.
func _livrer_dans_la_rue(cid: String) -> bool:
	var z := Monde.zone(cid)
	var dep := Depannage.de(jeu)
	if z.is_empty() or dep == null or not str(z.get("cote", "")) in ["N", "S"]:
		return false
	var porte: Vector2 = z.porte
	var axe: float = Monde.RZ[0]
	for r: float in Monde.RZ:
		if absf(r - porte.y) < absf(axe - porte.y):
			axe = r
	var sens := 1.0 if porte.y > axe else -1.0
	for dx: float in [0.0, 6.0, -6.0, 12.0, -12.0, 18.0, -18.0, 24.0, -24.0]:
		var p := Vector3(porte.x + dx, 0.0, axe + sens * Ville.STATIONNEMENT)
		if dep._libre(p, PI * 0.5 * sens):
			jeu.voiture.placer(p, PI * 0.5 * sens)
			return true
	return false


## Achat d'une offre (js/42d buy) : comptant, ou à crédit (20 % d'apport, prêt auto de 540 jours hors plafond). `garder` :
## l'ancienne voiture va dans un garage privé au lieu d'être reprise, on paie alors le prix entier.
func acheter(o: Dictionary, mode: String, garder := false) -> Dictionary:
	if not essai.is_empty():
		rendre_essai()
	if garder and immo.places_libres() <= 0:
		return {"ok": false, "raison": "Aucune place dans vos garages"}
	var prix := float(o.prix) if garder else maxf(0.0, float(o.prix) - Concessions.reprise(voiture_joueur()))
	if mode == "credit":
		var apport := Concessions.rond(prix * 0.2)
		if Partie.argent < apport:
			return {"ok": false, "raison": "Apport insuffisant"}
		if not emprunter(prix - apport, Concessions.CREDIT_JOURS, true):
			return {"ok": false, "raison": "La banque refuse ce prêt"}
	elif Partie.argent < prix:
		return {"ok": false, "raison": "Pas assez d'argent"}
	Partie.argent -= prix
	Partie.argent_change.emit(Partie.argent)
	if garder:
		immo.garer(voiture_joueur())
	var car := Catalogues.voiture(str(o.model))
	changer_voiture({"id": "achat:" + str(o.id), "nom": Concessions.nom_offre(o), "kind": car.get("kind", "berline"), "color": int(o.get("color", 0xd8d8d4)), "model": o.model,
		"annee": int(o.get("year", Concessions.ANNEE)), "km": float(o.get("km", 0.0))})
	if o.kind == "occ":
		(c.deal.sold as Array).append(str(o.id))
		maj_parkings(true)
	var liv := livrer(str(o.conc))
	livree = liv
	Partie.emettre("carriere:voiture_achetee", {"offre": o})
	return {"ok": true, "livraison": liv}


## Essai (js/42d testDrive) : la voiture est prêtée 3 minutes, puis l'ancienne revient.
func essayer(o: Dictionary) -> bool:
	if not essai.is_empty():
		return false
	essai = {"avant": (c.car as Dictionary).duplicate(), "reste": Concessions.ESSAI_S, "conc": str(o.conc)}
	livree = false
	c.soirs.essai = true
	var car := Catalogues.voiture(str(o.model))
	c.car = {"id": "essai", "nom": "Essai : " + Concessions.nom_offre(o), "kind": car.get("kind", "berline"), "color": int(o.get("color", 0xd8d8d4)), "model": o.model}
	appliquer_voiture()
	livrer(str(o.conc))
	Interface.notifier("Essai de la voiture : 3 minutes, bon trajet ! Elle vous attend dehors, au repère jaune : %s pour monter." % Reglages.nom_touche("voiture"), "info")
	return true


func rendre_essai() -> void:
	if essai.is_empty():
		return
	c.car = essai.avant
	essai = {}
	appliquer_voiture()
	Interface.notifier("Essai terminé, vous rendez les clés : votre voiture est de retour.", "info")


## Les occasions du jour exposées sur le parking des concessions dessinées par le monde (js/45k), sans physique.
func maj_parkings(forcer := false, une_par_image := false) -> void:
	for co: Dictionary in Concessions.CONC:
		var cm := _concession_monde(str(co.id))
		if cm == null:
			continue
		var cle := "%d:%d" % [Partie.jour, (c.deal.sold as Array).size()]
		var n: Node3D = parkings.get(co.id)
		if n != null and is_instance_valid(n) and n.get_meta("cle", "") == cle and not forcer:
			continue
		if n != null and is_instance_valid(n):
			n.queue_free()
		n = Node3D.new()
		n.name = "OccasionsExposees"
		n.set_meta("cle", cle)
		cm.add_child(n)
		parkings[co.id] = n
		var places: Array = cm.get("places_occasions")
		var annonces := Concessions.parking(str(co.id), Partie.jour, c.deal.sold)
		for i in mini(places.size(), annonces.size()):
			var a: Dictionary = annonces[i]
			if a.is_empty():
				continue
			if une_par_image or not FabriqueVoitures.est_en_cache(str(a.model)):          # jamais calculée dans l'image
				_a_exposer.append(_exposer.bind(n, places[i], a))
			else:
				_exposer(n, places[i], a)


func _exposer(parent: Node3D, place: Dictionary, a: Dictionary) -> void:
	var car := Carrosserie.new()
	parent.add_child(car)
	car.global_position = place.position
	car.global_rotation.y = float(place.cap) + PI
	car.construire_modele(str(a.model), Color.hex((int(a.color) << 8) | 0xff))
	for ph in car.phares:
		ph.visible = false
	car.ombre_simplifiee(true)
	for gi: Node in car.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D   # garde les portées plus courtes de la voiture (habitacle, dessous)
		g.visibility_range_end = minf(g.visibility_range_end, 110.0) if g.visibility_range_end > 0.0 else 110.0


# ═══════════ Sauvegarde ═══════════

func _rentrer(id: String) -> void:
	if jeu.mode == "pieton":
		logis.entrer(id)


func ecrire() -> Dictionary:
	var d: Dictionary = Sauvegarde.copie(c)
	d.marque = marque.ecrire()
	if not essai.is_empty():
		d.car = (essai.avant as Dictionary).duplicate(true)      # voiture prêtée par une concession : la nôtre reste la nôtre
	return d


func lire(d: Dictionary) -> void:
	c = etat_neuf()
	c.merge(d.duplicate(true), true)
	marque = EntrepriseBE.new()
	if c.get("marque") is Dictionary:
		marque.lire(c.marque)
		MarcheDurBE.commencer(marque, false)      # marque fondée avant cette règle : elle vient peu à peu
	c.erase("marque")
	if c.coin == null:
		c.coin = c.emp == "patron"
	var st := {"jobs": 0, "paid": 0, "vid": 0, "earn": 0.0, "tune": 0}
	st.merge(c.stats, true)
	c.stats = st
	patron.lire(c.get("pat"))
	c.pat = patron.etat
	employes.lire(c.get("equipe"))
	c.equipe = employes.etat
	if not (c.get("car") is Dictionary):
		c.car = {}
	if not (c.get("deal") is Dictionary) or not (c.deal as Dictionary).has("sold"):
		c.deal = {"sold": []}
	var soirs := SoireesLibres.etat_neuf()
	if c.get("soirs") is Dictionary:
		soirs.merge(c.soirs, true)
	c.soirs = soirs
	for nom: String in ["journee", "visites"]:
		var neuf := BilanJournee.neuve() if nom == "journee" else BilanJournee.visites_neuves()
		if c.get(nom) is Dictionary:
			neuf.merge(c[nom], true)
		c[nom] = neuf
	noir.lire(c.get("noir"))
	c.noir = noir.n
	arnaque.lire(c.get("arn"))
	c.arn = arnaque.s
	logis._quitter()
	usines._quitter()
	immo.lire(c.get("immo"))
	var chez := str(immo.s.get("dedans", ""))
	immo.s.erase("dedans")
	if chez != "":
		_rentrer.call_deferred(chez)   # partie enregistrée à l'intérieur, une fois le joueur replacé
	c.immo = immo.s
	if c.emp == "proprio" and not possede(str(c.ownZone)):
		c.emp = "aucun"   # js/52 : un garage qui n'est plus à vous n'est plus votre lieu de travail
	immo.maj_monde()
	if noir.cour:
		noir.cour.maj()
	essai = {}
	livree = false
	appliquer_voiture()
	maj_parkings(true)
