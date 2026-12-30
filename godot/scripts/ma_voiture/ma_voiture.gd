class_name MaVoiture
extends Node
## La voiture du joueur au quotidien (portage de js/63b, MWCAR) : usure au kilomètre, niveaux, coffre, pannes en mode dégradé
## (la voiture roule toujours, moins fort), réparations sur place. Points à viser devant le capot et derrière le coffre.
##
## ═══ API (`MaVoiture.de(jeu)`) ═══
##   etat() → {km, km_huile, huile, refroid, lave, frein, pneus, plaq, ampoules, essuie, batt (%), panne} de la voiture actuelle
##   outil(id) / conso(id) / piece(id) → quantités du coffre · ranger(genre, id, n) · prendre(genre, id, n) · acheter(genre, id) → raison
##   ajouter_km(km) · regler(champs) · appoint(quoi) → {ok, msg} · reparer(id) · coup_de_cables() → {ok, msg} · ouvrir_capot(oui)
## Règle du joueur : jamais de dépannage subi. Une panne bride la voiture mais elle roule toujours assez pour rentrer ; rien n'est
## imposé (ni remorquage, ni immobilisation, ni réparation, ni changement de voiture). Test « Jamais de dépannage subi ».
## Événements : ma_voiture:panne {id}, ma_voiture:reparee {id}. Sauvegarde : section « ma_voiture ».
## Écart voulu avec le web : l'usure appartient à chaque voiture (sur le web, elle suivait le joueur d'une voiture à l'autre) ;
## le coffre et ses outils, eux, suivent le joueur.

const KM_PAR_METRE := 0.025
const PIECES_MAX := 10
const KM_GONFLES := 500.0      ## pneus gonflés au compresseur : usure moitié moindre pendant ces kilomètres
const PNEU_REGONFLE := 10.0    ## un pneu crevé regonflé tient, mais reste à changer
const AIDE_COMPRESSEUR := 0.6  ## durée des gestes de roues avec le compresseur
const PRIX_CABLES := 20.0      ## un passant prête ses câbles (gratuit avec les vôtres)
## Usure en points de pourcentage par kilomètre.
const USURE := {"huile": 1.0 / 120.0, "pneus": 1.0 / 450.0, "plaq": 1.0 / 350.0, "ampoules": 1.0 / 1200.0, "essuie": 1.0 / 260.0,
	"batt": 1.0 / 1800.0, "refroid": 1.0 / 800.0, "lave": 1.0 / 500.0, "frein": 1.0 / 1500.0}
const NEUVE := {"km": 0.0, "km_huile": 0.0, "huile": 90.0, "refroid": 100.0, "lave": 100.0, "frein": 100.0, "pneus": 100.0, "plaq": 100.0,
	"ampoules": 100.0, "essuie": 100.0, "batt": 100.0, "gonfle": 0.0}
## La vieille Noroît IV du départ : 287 400 km, vidange proche, pneus et plaquettes à mi-vie, balais fatigués.
const VIEILLE := {"km": 287400.0, "km_huile": 11800.0, "huile": 58.0, "refroid": 88.0, "lave": 35.0, "frein": 72.0, "pneus": 46.0, "plaq": 41.0,
	"ampoules": 92.0, "essuie": 28.0, "batt": 61.0, "gonfle": 0.0}
const OUTILS := {
	"cables": {"nom": "Câbles de démarrage", "prix": 25.0, "txt": "Faire repartir une voiture à la batterie à plat."},
	"cric": {"nom": "Cric rouleur et chandelles", "prix": 80.0, "txt": "Lever la voiture hors garage : vidange, roues, dessous. Les chandelles sont les pieds qui la tiennent en l’air : jamais dessous avec le cric seul."},
	"compresseur": {"nom": "Compresseur 12 V", "prix": 35.0, "txt": "Gonfler vos pneus : ils s’usent deux fois moins vite pendant 500 km. Regonfler un pneu crevé, le temps de rentrer. Avec sa clé à choc, les roues vont plus vite (−40 %) dans votre garage et sur votre voiture. Jamais obligatoire."},
	"triangle": {"nom": "Triangle de signalisation", "prix": 12.0, "txt": "À poser derrière la voiture d’un automobiliste que vous dépannez : rassuré, il laisse un pourboire (+10 %) et parle bien de vous. Vous le reprenez en partant. Jamais obligatoire."},
	"roue": {"nom": "Roue de secours", "prix": 60.0, "txt": "Remplacer un pneu crevé."},
	"sangle": {"nom": "Sangle de remorquage", "prix": 22.0, "txt": "Remorquer une voiture jusqu’à votre garage."},
	"bidon": {"nom": "Bidon de carburant vide", "prix": 15.0, "txt": "Se remplit avec un bidon de carburant (5 L)."},
}
const CONSOS := {
	"carb": {"nom": "Carburant (5 L)", "prix": 12.0, "txt": "Dépanner une panne sèche (il faut un bidon)."},
	"huile": {"nom": "Huile moteur (1 L)", "prix": 9.0, "txt": "Appoint d’huile : 1 L remonte le niveau de 25 %."},
	"refroid": {"nom": "Liquide de refroidissement (1 L)", "prix": 8.0, "txt": "Compléter le niveau dans le vase d’expansion, le réservoir transparent sous le capot."},
	"lave": {"nom": "Lave-glace (1 L)", "prix": 4.0, "txt": "Appoint du réservoir de lave-glace."},
	"frein": {"nom": "Liquide de frein (0,5 L)", "prix": 10.0, "txt": "Appoint du réservoir de frein."},
}
const PIECES_ENTRETIEN := ["huile", "filtre_huile", "batterie", "ampoules", "essuie", "plaq_av", "pneus", "liquide_frein"]
const APPOINTS := {"huile": [25.0, "huile"], "refroid": [30.0, "liquide de refroidissement"], "lave": [40.0, "lave-glace"], "frein": [30.0, "liquide de frein"]}
## Textes des pannes ; la conduite dégradée est Voiture.PANNES.
const PANNES := {
	"huile": {"nom": "Plus d’huile", "voyant": "Voyant d’huile", "txt": "Le voyant d’huile est rouge : le moteur se protège (puissance réduite, 50 km/h). Descendez et visez le capot : « Contrôler les niveaux », puis l’appoint d’huile."},
	"surchauffe": {"nom": "Surchauffe", "voyant": "Température moteur", "txt": "De la vapeur sort du capot : le moteur chauffe (puissance réduite, 60 km/h). Descendez et visez le capot : « Contrôler les niveaux », puis l’appoint de liquide."},
	"crevaison": {"nom": "Pneu crevé", "voyant": "Pression des pneus", "txt": "Un pneu est à plat : roulez doucement (40 km/h). Descendez et visez le capot pour changer la roue (roue de secours et cric dans le coffre), ou allez jusqu’à un garage."},
	"batterie": {"nom": "Batterie à plat", "voyant": "Voyant de charge", "txt": "La batterie est vide : la voiture roule en secours (70 km/h). Descendez et visez le capot : un passant vous aide avec des câbles."},
}
## [jauge, panne, seuil] ; [jauge, seuil, avertissement]
const SEUILS := [["huile", "huile", 4.0], ["refroid", "surchauffe", 4.0], ["pneus", "crevaison", 3.0], ["batt", "batterie", 2.0]]
const AVERTIR := [["huile", 25.0, "Le niveau d’huile est bas : pensez à contrôler la jauge (capot)."],
	["refroid", 25.0, "Le liquide de refroidissement baisse : regardez le vase d’expansion, le réservoir transparent sous le capot."],
	["plaq", 15.0, "Les plaquettes de frein sont presque usées : le freinage s’en ressent."],
	["pneus", 20.0, "Vos pneus sont très usés : une crevaison est possible."],
	["batt", 20.0, "La batterie faiblit : pensez à la remplacer."]]
const REMISE := {"huile": ["huile", 60.0], "surchauffe": ["refroid", 80.0], "crevaison": ["pneus", 70.0], "batterie": ["batt", 60.0]}
## Travaux du joueur sur sa voiture, avec les vrais gestes (js/63b TRAVAUX ; « pneus » ajouté : le web ne les changeait pas).
const TRAVAUX := {
	"vidange": {"nom": "Vidange et filtre à huile", "ids": ["huile", "filtre_huile"], "cric": true, "jauge": "huile"},
	"plaquettes": {"nom": "Plaquettes avant", "ids": ["plaq_av"], "cric": true, "jauge": "plaq"},
	"pneus": {"nom": "Pneus", "ids": ["pneus"], "cric": true, "jauge": "pneus"},
	"batterie": {"nom": "Remplacer la batterie", "ids": ["batterie"], "cric": false, "jauge": "batt"},
	"freins": {"nom": "Liquide de frein : purge et remplacement", "ids": ["liquide_frein"], "cric": false, "jauge": "frein"},
	"ampoules": {"nom": "Ampoules", "ids": ["ampoules"], "cric": false, "jauge": "ampoules"},
	"essuie": {"nom": "Essuie-glaces", "ids": ["essuie"], "cric": false, "jauge": "essuie"},
}
## Pièce posée → jauge remise à neuf, et panne réparée par la même occasion.
const NEUF := {"huile": ["huile", "huile"], "plaq_av": ["plaq", ""], "pneus": ["pneus", "crevaison"], "batterie": ["batt", "batterie"],
	"liquide_frein": ["frein", ""], "ampoules": ["ampoules", ""], "essuie": ["essuie", ""]}
const USE := 95.0              ## au-dessous, un garage remet à neuf
const PORTEE_GARAGE := 45.0    ## distance aux murs d'un garage pour lui confier la voiture (m)
const GENRES := {"outil": "outils", "conso": "conso", "piece": "pieces"}

var jeu: Jeu
var carriere: Carriere
var voitures := {}             ## id de voiture → état
var coffre := coffre_vide()
var capot := false
var _avert := {}
var _derniere := Vector3.INF
var _ouverture := 0.0
var _degrade_cle := ""
var _voyant: PanelContainer
var _texte_voyant: Label
var _route: GarageAtelier      ## « garage » du bord de route : le cric et les chandelles du coffre, là où est la voiture
var _chandelles: Chandelles
var _bac: Node3D
var _point_capot: Node3D
var _point_coffre: Node3D


static func coffre_vide() -> Dictionary:
	return {"outils": {}, "conso": {}, "pieces": {}}


static func de(p_jeu: Jeu) -> MaVoiture:
	return p_jeu.get_node_or_null("MaVoiture") as MaVoiture


func _ready() -> void:
	_construire_voyant()
	_construire_route()
	_points()
	Partie.evenement.connect(_sur_evenement)


func _exit_tree() -> void:
	Partie.evenement.disconnect(_sur_evenement)


func _sur_evenement(nom: String, d: Dictionary) -> void:
	if nom == "atelier:piece_posee" and Atelier.a_moi(d.ordre):
		remettre_a_neuf(str(d.piece))
	elif nom == "joueur:monte" and d.get("voiture") == jeu.voiture:
		arreter_travail()       # au volant, le travail est interrompu : la voiture est remontée telle quelle
	if nom == "conduite:modele" and d.get("voiture") == jeu.voiture:
		capot = false
		_ouverture = 0.0
		_degrade_cle = "?"      # l'autre voiture a son propre état
		_avert.clear()
		_placer_points.call_deferred()


# ═══════════ État ═══════════

func cle() -> String:
	return str(carriere.voiture_joueur().get("id", "vieille"))


func etat() -> Dictionary:
	var k := cle()
	if not voitures.has(k):
		voitures[k] = (VIEILLE if k == "vieille" else NEUVE).duplicate()
		voitures[k].panne = ""
	return voitures[k]


## Change des champs (atelier, tests) puis vérifie les seuils.
func regler(champs: Dictionary) -> void:
	etat().merge(champs, true)
	verifier()


# ═══════════ Coffre ═══════════

func quantite(genre: String, id: String) -> int:
	return int(coffre[GENRES[genre]].get(id, 0))


func outil(id: String) -> int:
	return quantite("outil", id)


func conso(id: String) -> int:
	return quantite("conso", id)


func piece(id: String) -> int:
	return quantite("piece", id)


func nb_pieces() -> int:
	var n := 0
	for id: String in coffre.pieces:
		n += int(coffre.pieces[id])
	return n


func ranger(genre: String, id: String, n: int = 1) -> bool:
	if genre == "piece" and nb_pieces() + n > PIECES_MAX:
		return false
	if genre == "outil" and id != "bidon" and outil(id) >= 1:
		return false
	coffre[GENRES[genre]][id] = quantite(genre, id) + n
	return true


func prendre(genre: String, id: String, n: int = 1) -> bool:
	var q := quantite(genre, id)
	if q < n:
		return false
	if q == n:
		coffre[GENRES[genre]].erase(id)
	else:
		coffre[GENRES[genre]][id] = q - n
	return true


## Garage où l'on est chez soi ou au travail, dont la réserve peut remplir le coffre (js/63b lieuStock), ou "".
func lieu_stock() -> String:
	var p := jeu.pieton.global_position
	for z: String in jeu.atelier.garages:
		var q := Monde.zone(z)
		if q.is_empty() or (jeu.atelier.payeur(z) == "" and not carriere.possede(z)):
			continue
		if (q.porte as Vector2).distance_to(Vector2(p.x, p.z)) < 14.0 or (jeu.atelier.garages[z] as GarageAtelier).dans_la_cour(p):
			return z
	return ""


## Pièces d'entretien de sa propre voiture que cette réserve contient.
func pieces_du_stock(zone: String) -> Array:
	return PIECES_ENTRETIEN.filter(func(id: String) -> bool: return zone != "" and jeu.atelier.stock.qte(zone, id) > 0)


## Passe une pièce de la réserve au coffre.
func prendre_au_stock(zone: String, id: String) -> bool:
	if not pieces_du_stock(zone).has(id) or nb_pieces() >= PIECES_MAX or not jeu.atelier.stock.prendre(zone, id):
		return false
	return ranger("piece", id)


## Achète au magasin ; renvoie la raison du refus, ou "".
func acheter(genre: String, id: String) -> String:
	var art: Dictionary = (OUTILS if genre == "outil" else CONSOS).get(id, {})
	if art.is_empty():
		return "Article inconnu."
	if Partie.argent < float(art.prix):
		return "Pas assez d’argent."
	if not ranger(genre, id):
		return "Vous avez déjà cet outil dans le coffre."
	Partie.depenser(float(art.prix))
	return ""


# ═══════════ Usure et pannes ═══════════

func ajouter_km(km: float) -> void:
	if km <= 0.0:
		return
	var m := etat()
	m.km = float(m.km) + km
	m.km_huile = float(m.km_huile) + km
	var electrique := not PiecesAuto.applique(str(carriere.voiture_joueur().get("model", "")), "huile")
	for k: String in USURE:
		if k == "huile" and electrique:
			continue            # pas d'huile moteur dans une électrique
		var parcourus := km
		if k == "pneus":        # pneus bien gonflés : la moitié de l'usure sur ces kilomètres-là
			parcourus -= 0.5 * minf(km, float(m.get("gonfle", 0.0)))
		m[k] = clampf(float(m[k]) - parcourus * float(USURE[k]), 0.0, 100.0)
	if float(m.get("gonfle", 0.0)) > 0.0:
		m.gonfle = maxf(0.0, float(m.gonfle) - km)
	verifier()


func verifier() -> void:
	var m := etat()
	if str(m.panne) != "":
		return
	for s: Array in SEUILS:
		if float(m[s[0]]) <= float(s[2]):
			declarer(s[1])
			return
	for a: Array in AVERTIR:
		if float(m[a[0]]) <= float(a[1]):
			if not _avert.has(a[0]):
				_avert[a[0]] = true
				Interface.notifier(a[2], "attention")
		elif float(m[a[0]]) > float(a[1]) + 10.0:
			_avert.erase(a[0])


func declarer(id: String) -> void:
	etat().panne = id
	Interface.notifier("Panne : %s. %s" % [PANNES[id].nom, PANNES[id].txt], "alerte")
	Partie.emettre("ma_voiture:panne", {"id": id})


## Remet la voiture en route après cette panne ("" = celle en cours).
func reparer(id: String = "") -> bool:
	var m := etat()
	var p := str(m.panne)
	if p == "" or (id != "" and id != p):
		return false
	var r: Array = REMISE[p]
	m[r[0]] = maxf(float(m[r[0]]), r[1])
	m.panne = ""
	Interface.notifier("Réparé : la voiture retrouve toute sa puissance.", "bien")
	Partie.emettre("ma_voiture:reparee", {"id": p})
	verifier()
	return true


func appoint(quoi: String) -> Dictionary:
	var m := etat()
	var a: Array = APPOINTS.get(quoi, [])
	if a.is_empty():
		return {"ok": false, "msg": "Appoint inconnu."}
	if not capot:
		return {"ok": false, "msg": "Ouvrez d’abord le capot."}
	if conso(quoi) < 1:
		return {"ok": false, "msg": "Il n’y a pas de %s dans le coffre : achetez-en chez Pièces Auto Express." % a[1]}
	if float(m[quoi]) >= 98.0:
		return {"ok": false, "msg": "Le niveau est déjà au maximum : n’en rajoutez pas."}
	prendre("conso", quoi)
	var avant := float(m[quoi])
	m[quoi] = minf(100.0, avant + float(a[0]))
	var apres := float(m[quoi])
	jeu.atelier.avancer_minutes(2)
	if quoi == "huile":
		reparer("huile")
	elif quoi == "refroid" and str(m.panne) == "surchauffe":
		jeu.atelier.avancer_minutes(30)     # le moteur refroidit
		reparer("surchauffe")
	return {"ok": true, "msg": "Appoint de %s : %d %% → %d %%." % [a[1], roundi(avant), roundi(apres)]}


## Compresseur : pneus à la bonne pression (l'usure ralentit), ou pneu crevé qui tient de nouveau. Un plus, jamais un besoin.
func gonfler() -> Dictionary:
	var m := etat()
	if outil("compresseur") < 1:
		return {"ok": false, "msg": "Il n’y a pas de compresseur dans le coffre."}
	var creve := str(m.panne) == "crevaison"
	if not creve and float(m.get("gonfle", 0.0)) > KM_GONFLES * 0.9:
		return {"ok": false, "msg": "Vos pneus sont déjà à la bonne pression."}
	jeu.atelier.avancer_minutes(6)
	m.gonfle = KM_GONFLES
	if creve:
		reparer("crevaison")
		m.pneus = PNEU_REGONFLE        # après la réparation, qui compte une roue de secours
		return {"ok": true, "msg": "Pneu regonflé : il tient, mais il reste très usé. Changez-le quand vous voudrez."}
	return {"ok": true, "msg": "Pneus gonflés : ils s’useront deux fois moins vite pendant %d km." % int(KM_GONFLES)}


## Gestes de roues plus rapides avec le compresseur : chez soi (garage à soi, cour) et sur sa voiture.
func facteur_roues(o: Dictionary) -> float:
	return AIDE_COMPRESSEUR if outil("compresseur") > 0 and (o.has("noir") or carriere.possede(str(o.get("zone", "")))) else 1.0


func coup_de_cables() -> Dictionary:
	if str(etat().panne) != "batterie":
		return {"ok": false, "msg": "La batterie n’est pas à plat."}
	var prix := 0.0 if outil("cables") > 0 else PRIX_CABLES
	if not Partie.depenser(prix):
		return {"ok": false, "msg": "Un passant demande %s pour ses câbles : vous n’avez pas assez." % Partie.euros(prix)}
	jeu.atelier.avancer_minutes(10)
	reparer("batterie")
	return {"ok": true, "msg": "Un passant vous dépanne avec ses câbles (%s)." % Partie.euros(prix) if prix > 0.0 else "Un passant prête sa batterie : vos câbles font le reste."}


# ═══════════ Remettre à neuf : par soi-même (vrais gestes) ═══════════

## Une pièce neuve vient d'être posée.
func remettre_a_neuf(id: String) -> void:
	if not NEUF.has(id):
		return
	var m := etat()
	m[NEUF[id][0]] = 100.0
	if id == "huile":
		m.km_huile = 0.0
	if NEUF[id][1] != "" and str(m.panne) == NEUF[id][1]:
		reparer(NEUF[id][1])


func _construire_route() -> void:
	_chandelles = Chandelles.new()
	_chandelles.name = "ChandellesRoute"
	_chandelles.position = LOIN
	reprendre_chandelles()
	add_child(_chandelles)
	_bac = Node3D.new()
	_bac.position = LOIN
	add_child(_bac)
	_route = GarageAtelier.new()
	_route.id = "route"
	_route.nom = "Ma voiture"
	_route.ponts.assign([_chandelles])
	_route.rangement_bac = _bac
	_route.places = [[LOIN, 0.0]]
	jeu.atelier.enregistrer_garage(_route, false)


const LOIN := Vector3(9000, 0, 9000)


func travail() -> Dictionary:
	for o: Dictionary in jeu.atelier.ordres:
		if Atelier.a_moi(o):
			return o
	return {}


## Pièces neuves qu'il faudra pour ce travail et que l'on n'a ni sur soi ni dans le coffre.
func pieces_a_acheter(quoi: String) -> Array:
	return (TRAVAUX[quoi].ids as Array).filter(func(id: String) -> bool: return piece(id) < 1 and jeu.atelier.inventaire.trouver("neuve", id) < 0)


## Ce travail existe-t-il sur ce modèle (pas de vidange sur une électrique) ?
func concerne(quoi: String) -> bool:
	return PiecesAuto.applique(str(carriere.voiture_joueur().get("model", "")), TRAVAUX[quoi].ids[0])


## Garage ou rue où est la voiture : un garage à soi (son étagère, ses ponts), sinon le bord de route.
func _zone_de_travail() -> String:
	var p := jeu.atelier.pont_de(jeu.voiture)
	for z: String in jeu.atelier.garages:
		if z != "route" and p != null and (jeu.atelier.garages[z] as GarageAtelier).ponts.has(p) and carriere.possede(z):
			return z
	return "route"


func raison_levage() -> String:
	if jeu.atelier.pont_de(jeu.voiture) != _chandelles or outil("cric") > 0:
		return ""
	return "Pas de pont ici : il faut le cric et les chandelles dans le coffre (Pièces Auto Express, équipement de dépannage)."


## Commence un travail sur sa voiture ; renvoie la raison du refus, ou "".
func travailler(quoi: String) -> String:
	var t: Dictionary = TRAVAUX.get(quoi, {})
	var v := jeu.voiture
	if t.is_empty() or not concerne(quoi):
		return "Sans objet sur cette voiture."
	if jeu.mode != "pieton":
		return "Descendez de la voiture pour travailler dessus."
	if not travail().is_empty():
		return "Un travail est déjà en cours sur votre voiture."
	if not carriere.essai.is_empty():
		return "Cette voiture est à l’essai : elle n’est pas à vous."
	if jeu.atelier.ordres.any(Atelier.sur_route):
		return "Terminez d’abord le dépannage en cours."
	var sur_pont := jeu.atelier.pont_de(v) != null
	if t.cric and not sur_pont:
		if outil("cric") < 1:
			return "Ce travail passe sous la voiture : il faut un pont, ou le cric et les chandelles (Pièces Auto Express, équipement de dépannage)."
		if absf(v.global_position.y) > 0.3:
			return "Trouvez un endroit plat pour lever la voiture en sécurité."
	if not sur_pont:
		var cap := v.physique.ry
		_chandelles.global_position = Vector3(v.global_position.x, 0.0, v.global_position.z)
		_chandelles.rotation.y = cap
		_chandelles.equipe = outil("cric") > 0
		_chandelles.regler_hauteur(0.0, null)
	_bac.global_position = v.global_position * Vector3(1, 0, 1) + v.global_transform.basis.x * (v.carrosserie.W * 0.5 + 0.9) - v.global_transform.basis.z * 0.6
	var o := jeu.atelier.ouvrir_a_moi(_zone_de_travail(), (t.ids as Array).duplicate(), t.nom, str(carriere.voiture_joueur().model), maxf(500.0, float(etat().km)))
	if o.is_empty():
		_ranger_cric()
		return "Travail impossible sur ce modèle."
	o.st.capot = 1 if capot else 0
	for id: String in t.ids:
		if piece(id) > 0 and jeu.atelier.inventaire.trouver("neuve", id) < 0 and jeu.atelier.inventaire.ajouter({"k": "neuve", "id": id, "src": "coffre"}):
			prendre("piece", id)
	return ""


## Fin demandée par le joueur : tout doit être remonté, la voiture au sol.
func terminer(o: Dictionary) -> String:
	var b := jeu.atelier.blocage(o)
	if not b.is_empty():
		return "Avant de terminer : %s." % " ; ".join(b)
	arreter_travail()
	Interface.notifier("Travail terminé : votre voiture est prête.", "bien")
	return ""


func arreter_travail() -> void:
	var o := travail()
	if o.is_empty():
		return
	capot = false
	_ouverture = clampf(float(jeu.voiture.carrosserie.capot.rotation.x) / -deg_to_rad(Carrosserie.OUVERTURE_CAPOT), 0.0, 1.0)
	jeu.atelier.fermer_a_moi(o)
	_ranger_cric()


## Elles portent notre voiture. Appelée aussi au retour d'une aide à deux : la fonction doit être à nous, pas à la liaison, détruite au départ
## (sinon une erreur à chaque image, et plus aucune réparation possible dans la rue).
func reprendre_chandelles() -> void:
	_chandelles.voitures = func() -> Array: return [jeu.voiture]


func _ranger_cric() -> void:
	_chandelles.regler_hauteur(0.0, null)
	_chandelles.equipe = false
	_chandelles.global_position = LOIN
	_chandelles._appliquer()
	_bac.global_position = LOIN


# ═══════════ Remettre à neuf : payer un garage ═══════════

## La voiture est-elle devant ce garage ?
func a_portee(zone: String) -> bool:
	var z := Monde.zone(zone)
	if z.is_empty() or str(z.get("type", "")) != "garage":
		return false
	var p := jeu.voiture.global_position
	return Vector2(p.x - float(z.x), p.z - float(z.z)).length() < float(z.w) / 2.0 + float(z.d) / 2.0 + PORTEE_GARAGE


## Garage devant lequel est la voiture (le plus proche par sa porte : deux garages se font face), ou "".
func garage_proche() -> String:
	var p := jeu.voiture.global_position
	var mieux := ""
	var dmin := INF
	for z: Dictionary in Monde.zones():
		if a_portee(str(z.id)):
			var porte: Vector2 = z.get("porte", Vector2(z.x, z.z))
			var d := porte.distance_to(Vector2(p.x, p.z))
			if d < dmin:
				dmin = d
				mieux = str(z.id)
	return mieux


## Devis pour tout remettre à neuf dans ce garage : {lignes: [[nom, prix]], pieces, main_oeuvre, minutes, total}. Prix de l'atelier
## (pièce du modèle × 1,3, taux horaire du lieu) ; dans un garage à soi, les pièces au prix d'achat et vos mécaniciens.
func devis_garage(zone: String) -> Dictionary:
	var m := etat()
	var car := carriere.voiture_joueur()
	var a_soi: bool = carriere.possede(zone)
	var marge := 1.0 if a_soi else 1.3 * ReglesAtelier.facteur_type(str(car.get("kind", "berline")))
	var q := {"lignes": [], "pieces": 0.0, "minutes": 0, "main_oeuvre": 0.0, "total": 0.0}
	for quoi: String in TRAVAUX:
		var t: Dictionary = TRAVAUX[quoi]
		var use: bool = float(m[t.jauge]) < USE or (quoi == "vidange" and float(m.km_huile) > 7500.0)
		if not use or not concerne(quoi):
			continue
		var prix := 0.0
		for id: String in t.ids:
			prix += PiecesAuto.prix(str(car.model), id) * marge
			q.minutes += int(Catalogues.piece(id).mo)
		q.lignes.append([t.nom, ReglesAtelier.r2(prix)])
	for k: String in ["refroid", "lave"]:
		if float(m[k]) < USE:
			var n := ceilf((100.0 - float(m[k])) / float(APPOINTS[k][0]))
			q.lignes.append(["Niveau : " + str(APPOINTS[k][1]), ReglesAtelier.r2(n * float(CONSOS[k].prix) * marge)])
			q.minutes += 5
	for l: Array in q.lignes:
		q.pieces += float(l[1])
	q.pieces = ReglesAtelier.r2(q.pieces)
	q.main_oeuvre = 0.0 if a_soi else ReglesAtelier.r2(q.minutes / 60.0 * Catalogues.taux_horaire(zone))
	q.total = ReglesAtelier.r2(q.pieces + q.main_oeuvre)
	return q


## Paie le garage ; la voiture ressort comme neuve. Renvoie la raison du refus, ou "".
func confier(zone: String) -> String:
	if not a_portee(zone):
		return "Amenez votre voiture devant le garage."
	if not travail().is_empty():
		return "Terminez d’abord votre propre travail sur la voiture."
	if not carriere.essai.is_empty():
		return "Cette voiture est à l’essai : elle n’est pas à vous."
	var q := devis_garage(zone)
	if (q.lignes as Array).is_empty():
		return "Votre voiture n’a besoin de rien."
	if not Partie.depenser(q.total):
		return "Il vous faut %s." % Partie.euros(q.total)
	jeu.atelier.avancer_minutes(q.minutes)
	var m := etat()
	var panne := str(m.panne)
	for k: String in USURE:
		m[k] = 100.0
	m.km_huile = 0.0
	if panne != "":
		reparer(panne)
	_avert.clear()
	Interface.notifier("Votre voiture est remise à neuf : %s." % Partie.euros(q.total), "bien")
	return ""


# ═══════════ Chaque image ═══════════

func ouvrir_capot(oui: bool) -> void:
	capot = oui and jeu.mode == "pieton"


func _process(delta: float) -> void:
	var v := jeu.voiture
	if v == null or not is_instance_valid(v) or v.carrosserie == null:
		return
	var p := v.global_position
	if jeu.mode == "volant" and v.pilote:
		capot = false
		if _derniere != Vector3.INF:
			var d := Vector2(p.x - _derniere.x, p.z - _derniere.z).length()
			if d > 0.0 and d < 40.0:      # au-delà : téléportation
				ajouter_km(d * KM_PAR_METRE)
	_derniere = p
	var but := 1.0 if capot else 0.0
	if _ouverture != but and travail().is_empty():      # pendant un travail, l'atelier commande le capot
		_ouverture = move_toward(_ouverture, but, delta * 2.2)
		v.carrosserie.regler_capot(_ouverture)
	_appliquer_conduite(v)


## La panne et des plaquettes très usées donnent le mode dégradé de la conduite ; les réglages de base ne changent pas.
func _appliquer_conduite(v: Voiture) -> void:
	var m := etat()
	var panne := str(m.panne)
	var brk := 0.55 + float(m.plaq) / 30.0 if float(m.plaq) < 12.0 else 1.0
	var t := Tuning.de(jeu)
	var moteur := t != null and panne == "" and not t.panne().is_empty()     # panne d'un moteur préparé (js/58)
	var k := "%s|%.2f|%s" % [panne, brk, moteur]
	if k != _degrade_cle:
		_degrade_cle = k
		var d := {}
		if panne != "" or brk < 1.0:
			d = (Voiture.PANNES.get(panne, {"eng": 1.0, "vm": 0.0, "grip": 1.0}) as Dictionary).duplicate()
			d.brk = brk
			d.cle = panne if panne != "" else "plaquettes"
		if moteur:
			d = Tuning.FATIGUE.merged({"brk": brk, "cle": "preparation"})
		v.regler_degrade(d)
	_voyant.visible = panne != "" and jeu.mode == "volant" and not Interface.bloque_le_jeu()
	if _voyant.visible:
		_texte_voyant.text = "⚠ %s\nMode dégradé (voiture bridée) : %d km/h maxi" % [PANNES[panne].voyant, int(Voiture.PANNES[panne].vm)]


func _construire_voyant() -> void:
	var c := CanvasLayer.new()
	c.name = "Voyant"
	c.layer = 6
	add_child(c)
	_voyant = PanelContainer.new()
	_voyant.add_theme_stylebox_override("panel", Hud.style_panneau(0.85))
	_voyant.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_voyant.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_voyant.offset_top = 16
	_voyant.visible = false
	c.add_child(_voyant)
	_texte_voyant = Label.new()
	_texte_voyant.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texte_voyant.add_theme_font_size_override("font_size", 18)
	_texte_voyant.add_theme_color_override("font_color", Color("ff8a4a"))
	_voyant.add_child(_texte_voyant)


# ═══════════ Points à viser ═══════════

func _points() -> void:
	_point_capot = Node3D.new()
	_point_coffre = Node3D.new()
	add_child(_point_capot)
	add_child(_point_coffre)
	_placer_points()
	var libre := func() -> bool: return jeu.mode == "pieton" and is_nan(jeu.voiture.hauteur_imposee) and absf(jeu.voiture.physique.u) < 0.5
	var i := Interactif.creer("ma_voiture:capot", _point_capot, "Ma voiture : capot et niveaux", func() -> void: PanneauxMaVoiture.menu(self))
	var j := Interactif.creer("ma_voiture:coffre", _point_coffre, "Coffre de ma voiture", func() -> void: PanneauxMaVoiture.coffre(self))
	i.visible = func() -> bool: return libre.call() and travail().is_empty()
	j.visible = libre
	for x: Interactif in [i, j]:
		x.rayon = 0.45
		jeu.interactions.ajouter(x)
	var z := Monde.zone("pieces")
	if z.has("porte"):
		var b := Node3D.new()
		b.position = Vector3((z.porte as Vector2).x - 3.6, 1.2, (z.porte as Vector2).y)
		add_child(b)
		var k := Interactif.creer("ma_voiture:boutique", b, "Équipement de dépannage (coffre)", func() -> void: PanneauxMaVoiture.boutique(self))
		k.rayon = 0.5
		k.portee = 3.2
		jeu.interactions.ajouter(k)


## Les points suivent la voiture : ils sont attachés à elle, devant le capot et derrière le coffre.
func _placer_points() -> void:
	var v := jeu.voiture
	if v == null or not is_instance_valid(v) or v.carrosserie == null:
		return
	for n: Node3D in [_point_capot, _point_coffre]:
		if n.get_parent() != v:
			n.reparent(v, false)
	var l := v.carrosserie.L * 0.5
	_point_capot.position = Vector3(0, 0.85, l - 0.1)
	_point_coffre.position = Vector3(0, 0.95, -l + 0.05)


# ═══════════ Sauvegarde ═══════════

func ecrire() -> Dictionary:
	return {"v": 1, "voitures": voitures.duplicate(true), "coffre": coffre.duplicate(true)}


func lire(d: Dictionary) -> void:
	arreter_travail()
	voitures = {}
	coffre = coffre_vide()
	_avert.clear()
	_derniere = Vector3.INF
	_degrade_cle = "?"
	if not d.has("v"):
		# partie enregistrée avant l'usure : les voitures déjà possédées repartent presque neuves, jamais en panne
		voitures.vieille = NEUVE.merged({"km": VIEILLE.km, "panne": ""}, true)
	if d.get("voitures") is Dictionary:
		for k: String in d.voitures:
			var m := NEUVE.duplicate()
			for c: String in NEUVE:
				m[c] = float((d.voitures[k] as Dictionary).get(c, NEUVE[c]))
			var p := str(d.voitures[k].get("panne", ""))
			m.panne = p if PANNES.has(p) else ""
			voitures[k] = m
	if d.get("coffre") is Dictionary:
		for g: String in coffre:
			if d.coffre.get(g) is Dictionary:
				for id: String in d.coffre[g]:
					coffre[g][id] = int(d.coffre[g][id])
