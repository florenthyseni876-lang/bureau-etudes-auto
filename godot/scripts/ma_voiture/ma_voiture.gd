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
const PRIX_CABLES := 20.0      ## un passant prête ses câbles (gratuit avec les vôtres)
## Usure en points de pourcentage par kilomètre.
const USURE := {"huile": 1.0 / 120.0, "pneus": 1.0 / 450.0, "plaq": 1.0 / 350.0, "ampoules": 1.0 / 1200.0, "essuie": 1.0 / 260.0,
	"batt": 1.0 / 1800.0, "refroid": 1.0 / 800.0, "lave": 1.0 / 500.0, "frein": 1.0 / 1500.0}
const NEUVE := {"km": 0.0, "km_huile": 0.0, "huile": 90.0, "refroid": 100.0, "lave": 100.0, "frein": 100.0, "pneus": 100.0, "plaq": 100.0,
	"ampoules": 100.0, "essuie": 100.0, "batt": 100.0}
## La vieille Golf IV du départ : 287 400 km, vidange proche, pneus et plaquettes à mi-vie, balais fatigués.
const VIEILLE := {"km": 287400.0, "km_huile": 11800.0, "huile": 58.0, "refroid": 88.0, "lave": 35.0, "frein": 72.0, "pneus": 46.0, "plaq": 41.0,
	"ampoules": 92.0, "essuie": 28.0, "batt": 61.0}
const OUTILS := {
	"cables": {"nom": "Câbles de démarrage", "prix": 25.0, "txt": "Faire repartir une voiture à la batterie à plat."},
	"cric": {"nom": "Cric rouleur et chandelles", "prix": 80.0, "txt": "Lever la voiture hors garage : vidange, roues, dessous."},
	"compresseur": {"nom": "Compresseur 12 V", "prix": 35.0, "txt": "Regonfler un pneu."},
	"triangle": {"nom": "Triangle de signalisation", "prix": 12.0, "txt": "Signaler une voiture arrêtée (et la vôtre)."},
	"roue": {"nom": "Roue de secours", "prix": 60.0, "txt": "Remplacer un pneu crevé."},
	"sangle": {"nom": "Sangle de remorquage", "prix": 22.0, "txt": "Remorquer une voiture jusqu’à votre garage."},
	"bidon": {"nom": "Bidon de carburant vide", "prix": 15.0, "txt": "Se remplit avec un bidon de carburant (5 L)."},
}
const CONSOS := {
	"carb": {"nom": "Carburant (5 L)", "prix": 12.0, "txt": "Dépanner une panne sèche (il faut un bidon)."},
	"huile": {"nom": "Huile moteur (1 L)", "prix": 9.0, "txt": "Appoint d’huile : 1 L remonte le niveau de 25 %."},
	"refroid": {"nom": "Liquide de refroidissement (1 L)", "prix": 8.0, "txt": "Appoint du vase d’expansion."},
	"lave": {"nom": "Lave-glace (1 L)", "prix": 4.0, "txt": "Appoint du réservoir de lave-glace."},
	"frein": {"nom": "Liquide de frein (0,5 L)", "prix": 10.0, "txt": "Appoint du réservoir de frein."},
}
const APPOINTS := {"huile": [25.0, "huile"], "refroid": [30.0, "liquide de refroidissement"], "lave": [40.0, "lave-glace"], "frein": [30.0, "liquide de frein"]}
## Textes des pannes ; la conduite dégradée est Voiture.PANNES.
const PANNES := {
	"huile": {"nom": "Plus d’huile", "voyant": "Voyant d’huile", "txt": "Le voyant d’huile est rouge : le moteur se protège (puissance réduite, 50 km/h). Faites l’appoint d’huile (capot)."},
	"surchauffe": {"nom": "Surchauffe", "voyant": "Température moteur", "txt": "De la vapeur sort du capot : le moteur chauffe (puissance réduite, 60 km/h). Refaites le niveau de liquide de refroidissement."},
	"crevaison": {"nom": "Pneu crevé", "voyant": "Pression des pneus", "txt": "Un pneu est à plat : roulez doucement (40 km/h). Changez la roue (roue de secours et cric)."},
	"batterie": {"nom": "Batterie à plat", "voyant": "Voyant de charge", "txt": "La batterie est vide : la voiture roule en secours (70 km/h). Démarrage aux câbles sur place."},
}
## [jauge, panne, seuil] ; [jauge, seuil, avertissement]
const SEUILS := [["huile", "huile", 4.0], ["refroid", "surchauffe", 4.0], ["pneus", "crevaison", 3.0], ["batt", "batterie", 2.0]]
const AVERTIR := [["huile", 25.0, "Le niveau d’huile est bas : pensez à contrôler la jauge (capot)."],
	["refroid", 25.0, "Le liquide de refroidissement baisse : pensez à vérifier le vase d’expansion."],
	["plaq", 15.0, "Les plaquettes de frein sont presque usées : le freinage s’en ressent."],
	["pneus", 20.0, "Vos pneus sont très usés : une crevaison est possible."],
	["batt", 20.0, "La batterie faiblit : pensez à la remplacer."]]
const REMISE := {"huile": ["huile", 60.0], "surchauffe": ["refroid", 80.0], "crevaison": ["pneus", 70.0], "batterie": ["batt", 60.0]}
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
var _point_capot: Node3D
var _point_coffre: Node3D


static func coffre_vide() -> Dictionary:
	return {"outils": {}, "conso": {}, "pieces": {}}


static func de(p_jeu: Jeu) -> MaVoiture:
	return p_jeu.get_node_or_null("MaVoiture") as MaVoiture


func _ready() -> void:
	_construire_voyant()
	_points()
	Partie.evenement.connect(_sur_evenement)


func _exit_tree() -> void:
	Partie.evenement.disconnect(_sur_evenement)


func _sur_evenement(nom: String, d: Dictionary) -> void:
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
	for k: String in USURE:
		m[k] = clampf(float(m[k]) - km * float(USURE[k]), 0.0, 100.0)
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


func coup_de_cables() -> Dictionary:
	if str(etat().panne) != "batterie":
		return {"ok": false, "msg": "La batterie n’est pas à plat."}
	var prix := 0.0 if outil("cables") > 0 else PRIX_CABLES
	if not Partie.depenser(prix):
		return {"ok": false, "msg": "Un passant demande %s pour ses câbles : vous n’avez pas assez." % Partie.euros(prix)}
	jeu.atelier.avancer_minutes(10)
	reparer("batterie")
	return {"ok": true, "msg": "Un passant vous dépanne avec ses câbles (%s)." % Partie.euros(prix) if prix > 0.0 else "Un passant prête sa batterie : vos câbles font le reste."}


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
	if _ouverture != but:
		_ouverture = move_toward(_ouverture, but, delta * 2.2)
		v.carrosserie.regler_capot(_ouverture)
	_appliquer_conduite(v)


## La panne et des plaquettes très usées donnent le mode dégradé de la conduite ; les réglages de base ne changent pas.
func _appliquer_conduite(v: Voiture) -> void:
	var m := etat()
	var panne := str(m.panne)
	var brk := 0.55 + float(m.plaq) / 30.0 if float(m.plaq) < 12.0 else 1.0
	var k := "%s|%.2f" % [panne, brk]
	if k != _degrade_cle:
		_degrade_cle = k
		var d := {}
		if panne != "" or brk < 1.0:
			d = (Voiture.PANNES.get(panne, {"eng": 1.0, "vm": 0.0, "grip": 1.0}) as Dictionary).duplicate()
			d.brk = brk
			d.cle = panne if panne != "" else "plaquettes"
		v.regler_degrade(d)
	_voyant.visible = panne != "" and jeu.mode == "volant" and not Interface.bloque_le_jeu()
	if _voyant.visible:
		_texte_voyant.text = "⚠ %s\nMode dégradé : %d km/h maxi" % [PANNES[panne].voyant, int(Voiture.PANNES[panne].vm)]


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
	for x: Interactif in [i, j]:
		x.visible = libre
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
	voitures = {}
	coffre = coffre_vide()
	_avert.clear()
	_derniere = Vector3.INF
	_degrade_cle = "?"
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
