extends Node
## Réglages du joueur (autochargé sous le nom « Reglages ») : commandes clavier et manette, affichage, qualité, volume.
## Les réglages sont enregistrés dans user://reglages.cfg.
##
## Les touches sont des touches PHYSIQUES : « Z Q S D » sur un clavier AZERTY sont les mêmes touches que « W A S D » en QWERTY.

signal commande_changee     ## clavier ↔ manette
signal change   ## émis après chaque modification (le jeu réapplique qualité, volume, etc.)

const FICHIER := "user://reglages.cfg"
## Lu par le moteur avant toute image (project.godot : config/project_settings_override).
const FICHIER_RENDU := "user://rendu.cfg"

## Résolutions proposées dans le menu (fenêtré).
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440),
]
const QUALITES := ["Basse", "Moyenne", "Haute", "Ultra"]
## Anticrénelage de chaque qualité (Viewport.MSAA), défini ici seulement. Le moteur prépare ses programmes d'avance, sur plusieurs
## cœurs, pour la valeur du projet ; si l'image en demande une autre, il les refait un par un à la première image, trois fois plus
## longue. FICHIER_RENDU lui donne donc au lancement celle du joueur ; project.godot porte celle de la qualité « Haute ».
const ANTICRENELAGE: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
## Rétroviseur de poursuite : vues par seconde ; « selon la qualité » suit RETRO_QUALITE.
const TAILLES_INTERFACE := ["Normale", "Grande (+10 %)", "Très grande (+20 %)"]
const ECHELLES := [1.0, 1.1, 1.2]
const RETROVISEURS := ["Selon la qualité", "Désactivé", "Léger (image saccadée)", "Fluide"]
## Ce que chaque niveau change à l'écran, dit simplement.
const EFFETS_QUALITE := ["Pas d'ombres, image 3D un peu moins nette. Pour les ordinateurs portables simples.",
	"Ombres au sol et contours adoucis. Pour le Steam Deck et les cartes d'entrée de gamme.",
	"Ombres plus loin dans la rue, creux assombris (sous les voitures, dans les angles), contours nets.",
	"Ombres douces jusqu'au bout de la rue, lumière qui rebondit d'un mur à l'autre, reflets, légère brume. Pour les cartes puissantes."]
const RETRO_QUALITE := [0, 4, 8, 8]
const ETAPES_SUIVANTES := ["Pour les premiers travaux", "Toujours", "Jamais"]   ## js/46 : aide « auto », « on », « off »
const DISPOSITIONS := ["Automatique (clavier détecté)", "AZERTY", "QWERTY"]
## Touches physiques (position QWERTY) dont la lettre diffère sur un clavier AZERTY.
const AZERTY := {KEY_Q: "A", KEY_W: "Z", KEY_A: "Q", KEY_Z: "W", KEY_SEMICOLON: "M", KEY_M: ","}

## Actions du jeu : nom → [libellé, touches physiques par défaut, boutons manette, axes manette ([axe, sens]),
## facultatif : touches logiques (la lettre, quelle que soit sa place sur le clavier : M sur AZERTY comme sur QWERTY),
## facultatif : boutons de la souris (remplacés par la touche que le joueur choisit)].
const ACTIONS := {
	"avancer": ["Avancer / accélérer", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]]],
	"reculer": ["Reculer / freiner", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]]],
	"gauche": ["Gauche", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]]],
	"droite": ["Droite", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]]],
	"accelerer": ["Accélérateur (manette)", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	"freiner": ["Frein (manette)", [], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]]],
	"frein_main": ["Frein à main", [KEY_SPACE], [JOY_BUTTON_X], []],
	"interagir": ["Agir", [KEY_E], [JOY_BUTTON_A], []],
	"voiture": ["Monter / descendre", [KEY_F], [JOY_BUTTON_Y], []],
	"vue": ["Changer de vue", [KEY_C], [JOY_BUTTON_B], []],
	"courir": ["Courir", [KEY_SHIFT], [JOY_BUTTON_LEFT_STICK], []],
	"accroupir": ["Se baisser / se relever (à pied)", [KEY_X], [JOY_BUTTON_X], []],
	"klaxon": ["Klaxon", [KEY_H], [JOY_BUTTON_RIGHT_STICK], []],
	"pleins_phares": ["Pleins phares (la nuit, au volant)", [KEY_L], [JOY_BUTTON_DPAD_UP], []],
	"travail_auto": ["Faire le travail automatiquement (atelier)", [KEY_J], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"guide": ["Guide de l'atelier", [KEY_H], [JOY_BUTTON_LEFT_SHOULDER], []],
	"rapport_plus": ["Vitesse supérieure (si on les change soi-même)", [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"rapport_moins": ["Vitesse inférieure (si on les change soi-même)", [KEY_CTRL], [JOY_BUTTON_LEFT_SHOULDER], []],
	"menu": ["Menu", [KEY_ESCAPE], [JOY_BUTTON_START], []],
	"performances": ["Afficher les performances", [KEY_F3], [], []],
	"carnet": ["Carnet (argent, voitures, pièces)", [KEY_TAB], [JOY_BUTTON_BACK], []],
	"carte": ["Carte de la ville", [], [JOY_BUTTON_DPAD_DOWN], [], [KEY_M]],
	"carriere": ["Ma carrière (à pied)", [KEY_C], [JOY_BUTTON_B], []],
	"vue_atelier": ["Vue rapprochée d'une pièce (atelier)", [], [JOY_BUTTON_DPAD_UP], [], [], [MOUSE_BUTTON_RIGHT]],
	"noir": ["Travail au noir (à pied)", [KEY_N], [JOY_BUTTON_DPAD_LEFT], []],
	"biens": ["Mes biens (à pied)", [KEY_B], [JOY_BUTTON_DPAD_RIGHT], []],
	"message": ["Message à l'autre joueur (jeu à deux)", [KEY_T], [], []],
	"fiche": ["Replier ou déplier la fiche de travail", [KEY_I], [], []],
	"onglet_suivant": ["Onglet suivant", [KEY_PAGEDOWN], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"onglet_precedent": ["Onglet précédent", [KEY_PAGEUP], [JOY_BUTTON_LEFT_SHOULDER], []],
}
const BOUTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Select", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "clic stick G", JOY_BUTTON_RIGHT_STICK: "clic stick D", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "croix ↑", JOY_BUTTON_DPAD_DOWN: "croix ↓", JOY_BUTTON_DPAD_LEFT: "croix ←",
	JOY_BUTTON_DPAD_RIGHT: "croix →",
}
const AXES := {
	[JOY_AXIS_LEFT_Y, -1.0]: "stick G ↑", [JOY_AXIS_LEFT_Y, 1.0]: "stick G ↓", [JOY_AXIS_LEFT_X, -1.0]: "stick G ←",
	[JOY_AXIS_LEFT_X, 1.0]: "stick G →", [JOY_AXIS_TRIGGER_RIGHT, 1.0]: "RT", [JOY_AXIS_TRIGGER_LEFT, 1.0]: "LT",
}
## Contexte de chaque action : « volant » (au volant), « pieton » (à pied), « jeu » (au volant ou à pied, pas dans un
## panneau), « panneau » (panneau ouvert) ; absente = partout.
## Deux actions peuvent partager une touche si leurs contextes ne se recouvrent pas (H : klaxon au volant, guide à pied ;
## Maj : courir à pied, monter un rapport au volant) : le menu ne signale alors pas de conflit.
const CONTEXTES := {
	"accelerer": "volant", "freiner": "volant", "frein_main": "volant", "vue": "volant", "klaxon": "volant", "pleins_phares": "volant",
	"rapport_plus": "volant", "rapport_moins": "volant",
	"courir": "pieton", "accroupir": "pieton", "guide": "pieton", "travail_auto": "pieton",
	"carte": "jeu", "carriere": "pieton", "vue_atelier": "pieton", "noir": "pieton", "biens": "pieton", "message": "jeu", "fiche": "jeu",
	"onglet_suivant": "panneau", "onglet_precedent": "panneau",
}
## Actions que le joueur peut réattribuer dans le menu (touche principale).
const ACTIONS_MODIFIABLES := ["avancer", "reculer", "gauche", "droite", "frein_main", "interagir", "voiture", "vue", "courir", "accroupir", "klaxon", "pleins_phares", "rapport_plus", "rapport_moins", "travail_auto", "guide", "carnet", "carte", "carriere", "vue_atelier", "noir", "biens", "message", "fiche"]

var resolution := 0
var plein_ecran := false
var qualite := 2
var taille_interface := 0     ## indice dans TAILLES_INTERFACE
var retroviseur := 0          ## indice dans RETROVISEURS
var volume := 0.7
var sensibilite := 1.0
var stick_precis := true      ## manette : une petite poussée du stick droit tourne le regard lentement (courbe_stick) ; la souris n'en dépend pas
var aides := true
var ambiance := 0.8           ## volume de l'ambiance de la ville (js/40x : bea.meca.ambiance), lu par jeu.ambiance
var boite_manuelle := false   ## passages au choix du joueur (rapport_plus / rapport_moins) ; sinon boîte automatique comme le web
var afficher_performances := false   ## compteur d'images par seconde (F3)
var fiche_repliee := false         ## atelier : la fiche de travail ne montre que la prochaine étape (js/61, touche I)
var touches_toutes := false         ## la ligne des touches reste entière (LigneTouches)
var touches_sues := PackedStringArray()      ## touches dont le joueur s'est déjà servi : « pieton:carte »
var outils_soi_meme := true        ## atelier : les outils se prennent à la servante ; sinon on les a toujours sur soi
var gestes_detailles := true       ## atelier et tuning : chaque pièce se fait à la main ; sinon les boutons des panneaux suffisent
var etape_suivante := 0            ## indice dans ETAPES_SUIVANTES
var disposition := 0   ## lettres affichées : 0 = celles du clavier détecté, 1 = AZERTY, 2 = QWERTY
var manette_active := false   ## le joueur se sert de la manette : les aides à l'écran donnent ses boutons
var prenom := ""              ## nom montré à l'autre joueur (jeu à deux)
var derniere_adresse := ""    ## dernière partie rejointe
var poste := ""               ## identifiant de ce jeu installé, tiré au hasard : l'autre joueur nous reconnaît même après une nouvelle partie
var prenoms_connus: Array[String] = []   ## les siens et ceux des joueurs rencontrés : retirés des copies de « Signaler un problème »
var touches := {}   ## action → physical_keycode choisi par le joueur (remplace la 1re touche par défaut)


func _ready() -> void:
	charger()
	accorder_le_rendu()
	appliquer_touches()
	appliquer_affichage()
	appliquer_volume()


## La dernière commande utilisée (clavier et souris, ou manette) décide des noms affichés.
func _input(ev: InputEvent) -> void:
	var avant := manette_active
	if ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf((ev as InputEventJoypadMotion).axis_value) > 0.5):
		manette_active = true
	elif ev is InputEventKey or ev is InputEventMouseButton or (ev is InputEventMouseMotion and (ev as InputEventMouseMotion).relative.length() > 3.0):
		manette_active = false
	if avant != manette_active:
		commande_changee.emit()


func charger() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FICHIER) != OK:
		_premier_lancement(OS.get_environment("SteamDeck") == "1")
		return
	taille_interface = clampi(int(cfg.get_value("affichage", "taille_interface", taille_interface)), 0, ECHELLES.size() - 1)
	resolution = clampi(int(cfg.get_value("affichage", "resolution", resolution)), 0, RESOLUTIONS.size() - 1)
	plein_ecran = bool(cfg.get_value("affichage", "plein_ecran", plein_ecran))
	qualite = clampi(int(cfg.get_value("affichage", "qualite", qualite)), 0, QUALITES.size() - 1)
	retroviseur = clampi(int(cfg.get_value("affichage", "retroviseur", retroviseur)), 0, RETROVISEURS.size() - 1)
	afficher_performances = bool(cfg.get_value("affichage", "performances", afficher_performances))
	volume = clampf(float(cfg.get_value("son", "volume", volume)), 0.0, 1.0)
	ambiance = clampf(float(cfg.get_value("son", "ambiance", ambiance)), 0.0, 1.0)
	sensibilite = clampf(float(cfg.get_value("commandes", "sensibilite", sensibilite)), 0.2, 3.0)
	stick_precis = bool(cfg.get_value("commandes", "stick_precis", stick_precis))
	aides = bool(cfg.get_value("commandes", "aides", aides))
	boite_manuelle = bool(cfg.get_value("commandes", "boite_manuelle", boite_manuelle))
	disposition = clampi(int(cfg.get_value("commandes", "disposition", disposition)), 0, 2)
	fiche_repliee = bool(cfg.get_value("atelier", "fiche_repliee", fiche_repliee))
	touches_toutes = bool(cfg.get_value("affichage", "touches_toutes", touches_toutes))
	touches_sues = PackedStringArray(Array(cfg.get_value("affichage", "touches_sues", touches_sues)).filter(func(t: Variant) -> bool: return t is String))
	outils_soi_meme = bool(cfg.get_value("atelier", "outils_soi_meme", outils_soi_meme))
	gestes_detailles = bool(cfg.get_value("atelier", "gestes_detailles", gestes_detailles))
	etape_suivante = clampi(int(cfg.get_value("atelier", "etape_suivante", etape_suivante)), 0, ETAPES_SUIVANTES.size() - 1)
	prenom = str(cfg.get_value("reseau", "prenom", prenom)).left(14)
	derniere_adresse = str(cfg.get_value("reseau", "derniere_adresse", derniere_adresse)).left(60)
	poste = str(cfg.get_value("reseau", "poste", poste)).left(32)
	prenoms_connus.assign((cfg.get_value("reseau", "prenoms_connus", []) as Array).map(func(n: Variant) -> String: return str(n).left(14)))
	var t: Variant = cfg.get_value("commandes", "touches", {})
	touches = t if t is Dictionary else {}


## Aucun réglage enregistré : valeurs adaptées à la machine. Steam annonce le Steam Deck par la variable SteamDeck=1 : petit
## écran de 1280 × 800, manette intégrée, processeur graphique modeste.
func _premier_lancement(steam_deck: bool) -> void:
	qualite = CarteGraphique.conseillee()
	if OS.has_feature("template"):       # le jeu installé : tout l'écran ; depuis l'éditeur, une fenêtre
		plein_ecran = true
	if steam_deck:
		plein_ecran = true
		qualite = 1
		taille_interface = 1
		manette_active = true


func enregistrer() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("affichage", "resolution", resolution)
	cfg.set_value("affichage", "plein_ecran", plein_ecran)
	cfg.set_value("affichage", "qualite", qualite)
	cfg.set_value("affichage", "taille_interface", taille_interface)
	cfg.set_value("affichage", "retroviseur", retroviseur)
	cfg.set_value("affichage", "performances", afficher_performances)
	cfg.set_value("son", "volume", volume)
	cfg.set_value("son", "ambiance", ambiance)
	cfg.set_value("commandes", "sensibilite", sensibilite)
	cfg.set_value("commandes", "stick_precis", stick_precis)
	cfg.set_value("commandes", "aides", aides)
	cfg.set_value("commandes", "boite_manuelle", boite_manuelle)
	cfg.set_value("commandes", "disposition", disposition)
	cfg.set_value("commandes", "touches", touches)
	cfg.set_value("atelier", "fiche_repliee", fiche_repliee)
	cfg.set_value("affichage", "touches_toutes", touches_toutes)
	cfg.set_value("affichage", "touches_sues", touches_sues)
	cfg.set_value("atelier", "outils_soi_meme", outils_soi_meme)
	cfg.set_value("atelier", "gestes_detailles", gestes_detailles)
	cfg.set_value("atelier", "etape_suivante", etape_suivante)
	cfg.set_value("reseau", "prenom", prenom)
	cfg.set_value("reseau", "derniere_adresse", derniere_adresse)
	cfg.set_value("reseau", "poste", poste)
	cfg.set_value("reseau", "prenoms_connus", prenoms_connus)
	cfg.save(FICHIER)
	accorder_le_rendu()


func anticrenelage() -> Viewport.MSAA:
	return ANTICRENELAGE[qualite]


## Met FICHIER_RENDU d'accord avec la qualité choisie ; n'écrit que s'il dit autre chose. Dossier interdit d'écriture : on s'en
## passe, seul le prochain démarrage sera plus long. Renvoie vrai s'il a été écrit.
func accorder_le_rendu(chemin := FICHIER_RENDU) -> bool:
	var voulu := "[rendering]\n\nanti_aliasing/quality/msaa_3d=%d\n" % anticrenelage()
	if FileAccess.file_exists(chemin) and FileAccess.get_file_as_bytes(chemin) == voulu.to_utf8_buffer():
		return false
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(voulu)
	f.close()
	return true


## Crée (ou recrée) toutes les actions du jeu dans l'InputMap.
func appliquer_touches() -> void:
	for action: String in ACTIONS:
		var def: Array = ACTIONS[action]
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.2)
		var cles: Array = def[1].duplicate()
		if touches.has(action):
			if cles.is_empty():
				cles.append(int(touches[action]))       # action sans touche physique par défaut (carte, vue de l'atelier)
			else:
				cles[0] = int(touches[action])
		for k: int in cles:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		# touches logiques (lettre) tant que le joueur n'a pas choisi une touche physique
		if def.size() > 4 and not touches.has(action):
			for kl: int in def[4]:
				var evl := InputEventKey.new()
				evl.keycode = kl
				InputMap.action_add_event(action, evl)
		if def.size() > 5 and not touches.has(action):
			for bs: int in def[5]:
				var evs := InputEventMouseButton.new()
				evs.button_index = bs
				InputMap.action_add_event(action, evs)
		for bouton: int in def[2]:
			var evb := InputEventJoypadButton.new()
			evb.button_index = bouton
			evb.device = -1             # n'importe quelle manette (Steam Deck posé sur son socle, manette ajoutée)
			InputMap.action_add_event(action, evb)
		for axe: Array in def[3]:
			var eva := InputEventJoypadMotion.new()
			eva.axis = axe[0]
			eva.axis_value = axe[1]
			eva.device = -1
			InputMap.action_add_event(action, eva)


	# Godot ne relie pas ces deux boutons aux fenêtres : sans cela, A ne valide rien et B ne ferme rien
	for paire: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var ui := InputEventJoypadButton.new()
		ui.button_index = paire[1]
		ui.device = -1
		if not InputMap.action_has_event(paire[0], ui):
			InputMap.action_add_event(paire[0], ui)


## Axe d'une manette, quelle que soit celle dont on se sert (la plus poussée).
static func axe(a: JoyAxis) -> float:
	var v := Input.get_joy_axis(0, a)
	for m in Input.get_connected_joypads():
		var x := Input.get_joy_axis(m, a)
		if absf(x) > absf(v):
			v = x
	return v


const COURBE_STICK := 1.7

## Poussée d'un stick qui tourne le regard : rien dans la zone morte, puis une vitesse qui part de zéro à son bord et monte doucement jusqu'à
## la même vitesse qu'avant à fond. Sur la longueur de la poussée, pas axe par axe : la direction ne change jamais.
static func courbe_stick(s: Vector2, morte: float) -> Vector2:
	var l := s.length()
	if l <= morte:
		return Vector2.ZERO
	if l >= 1.0:
		return s
	return s / l * pow((l - morte) / (1.0 - morte), COURBE_STICK)


## Stick droit pour le regard, à pied et au volant (jamais la direction, les pédales ni les menus). Réglage « Stick précis » éteint : tel quel.
func stick_regard(morte: float) -> Vector2:
	var s := Vector2(axe(JOY_AXIS_RIGHT_X), axe(JOY_AXIS_RIGHT_Y))
	if stick_precis:
		return courbe_stick(s, morte)
	return s if s.length() > morte else Vector2.ZERO


## Nom lisible de la commande d'une action pour les aides à l'écran : bouton de la manette si le joueur s'en sert, sinon touche.
func nom_touche(action: String) -> String:
	if manette_active:
		var bouton := nom_bouton(action)
		if bouton != "":
			return bouton
	return nom_clavier(action)


## Bouton de manette d'une action (disposition Xbox et Steam Deck) ; "" si elle n'en a pas.
func nom_bouton(action: String) -> String:
	var def: Array = ACTIONS.get(action, [])
	if def.is_empty():
		return ""
	if not def[2].is_empty():
		return str(BOUTONS.get(def[2][0], ""))
	if not def[3].is_empty():
		return str(AXES.get([def[3][0][0], signf(def[3][0][1])], ""))
	return ""


## Touche du clavier (ou bouton de la souris) d'une action.
func nom_clavier(action: String) -> String:
	var def: Array = ACTIONS.get(action, [])
	if def.is_empty():
		return "?"
	if def.size() > 4 and not touches.has(action) and not def[4].is_empty():
		return OS.get_keycode_string(def[4][0])
	if def[1].is_empty() and not touches.has(action):
		return "clic droit" if def.size() > 5 and MOUSE_BUTTON_RIGHT in def[5] else "?"
	var k: int = int(touches.get(action, def[1][0]))
	return nom_touche_physique(k)


## Lettre d'une touche physique selon le clavier du joueur : « Z » sur un AZERTY pour la touche physique W.
func nom_touche_physique(k: int) -> String:
	var nom := ""
	if disposition == 1 and AZERTY.has(k):
		nom = AZERTY[k]
	elif disposition == 0 and DisplayServer.get_name() != "headless":
		nom = OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(k))
	if nom == "":
		nom = OS.get_keycode_string(k)
	return {"Space": "Espace", "Shift": "Maj", "Escape": "Échap", "Tab": "Tab", "Up": "↑", "Down": "↓", "Left": "←", "Right": "→"}.get(nom, nom)


## Vues par seconde du rétroviseur de poursuite (0 : pas de rétroviseur).
func vues_retroviseur() -> int:
	return RETRO_QUALITE[qualite] if retroviseur == 0 else [0, 4, 8][retroviseur - 1]


func changer_touche(action: String, physical_keycode: int) -> void:
	touches[action] = physical_keycode
	appliquer_touches()
	enregistrer()
	change.emit()


## Touche physique principale d'une action (celle du joueur, sinon celle par défaut ; 0 si aucune).
func touche(action: String) -> int:
	var def: Array = ACTIONS.get(action, [])
	if def.is_empty():
		return 0
	if touches.has(action):
		return int(touches[action])
	if def[1].is_empty():
		# touche logique : sa place sur un clavier QWERTY (pour comparer avec les touches physiques)
		return int(def[4][0]) if def.size() > 4 and not def[4].is_empty() else 0
	return int(def[1][0])


## Contexte d'une action (« volant », « pieton », « panneau » ou « partout »).
func contexte(action: String) -> String:
	return str(CONTEXTES.get(action, "partout"))


## Vrai si l'action peut servir dans ce contexte (« volant », « pieton » ou « panneau »).
func active_en(action: String, ctx: String) -> bool:
	var c := contexte(action)
	return c == "partout" or c == ctx or (c == "jeu" and ctx != "panneau")


## Actions qui partagent la touche principale de `action` dans un contexte commun (vrais conflits).
func conflits(action: String) -> Array[String]:
	var res: Array[String] = []
	var k := touche(action)
	if k == 0:
		return res
	var c := contexte(action)
	for autre: String in ACTIONS:
		if autre == action or touche(autre) != k:
			continue
		if _recouvrent(c, contexte(autre)):
			res.append(autre)
	return res


static func _recouvrent(a: String, b: String) -> bool:
	if a == "partout" or b == "partout" or a == b:
		return true
	var jeu := ["jeu", "volant", "pieton"]
	return (a == "jeu" and b in jeu) or (b == "jeu" and a in jeu)


func reinitialiser_touches() -> void:
	touches = {}
	appliquer_touches()
	enregistrer()
	change.emit()


func appliquer_affichage() -> void:
	get_window().content_scale_factor = ECHELLES[taille_interface]
	if DisplayServer.get_name() == "headless":
		return
	if plein_ecran:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(RESOLUTIONS[resolution])


func appliquer_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(bus, volume <= 0.001)


func modifier(cle: String, valeur: Variant) -> void:
	set(cle, valeur)
	match cle:
		"resolution", "plein_ecran", "taille_interface":
			appliquer_affichage()
		"volume":
			appliquer_volume()
	enregistrer()
	change.emit()


func retenir_prenoms(l: Array) -> void:
	var avant := prenoms_connus.size()
	for n: String in l:
		if n != "" and not n in prenoms_connus:
			prenoms_connus.append(n)
	if prenoms_connus.size() != avant:
		enregistrer()
