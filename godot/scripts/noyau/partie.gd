extends Node
## État de la partie (autochargé sous le nom « Partie ») : argent, temps (jour, minute), nuit, statistiques,
## et un bus d'événements pour que les domaines se parlent sans se connaître.
##
## Règle : un domaine ne lit pas les variables d'un autre domaine ; il écoute `Partie.evenement` ou appelle l'API de
## l'autre domaine documentée dans ARCHITECTURE.md. Les noms d'événements sont des chaînes « domaine:quoi »
## (ex. « atelier:voiture_rendue », « conduite:choc », « carriere:promotion »).

signal argent_change(montant: float)
signal nouveau_jour(jour: int)
signal reponse_hote                                   ## invité : l'hôte a répondu à la dernière demande
signal evenement(nom: String, donnees: Dictionary)   ## bus commun (voir ARCHITECTURE.md, « Événements »)

## Vitesse du temps : 1 seconde réelle = 1 minute de jeu (une journée dure 24 minutes).
const MINUTES_PAR_SECONDE := 1.0
const ARGENT_DEPART := 300.0      ## js/40 newState

var argent := ARGENT_DEPART
var jour := 1
var minute := 8.0 * 60.0      ## minute du jour (0..1440)
var nuit := 0.0               ## 0 = plein jour, 1 = nuit noire (réglé par le ciel, lu par tous)
var temps_fige := false       ## tests et captures : l'heure ne bouge pas
var a_deux := false           ## on joue à deux (PartieADeux) : ni menu ni panneau n'arrête l'horloge
var invite := false           ## on joue chez l'autre : l'heure vient de l'hôte, notre argent ne se dépense pas ici
var attente_hote := false     ## invité : une demande attend sa réponse (les panneaux se redessinent après)
var _arrets := {}             ## qui arrête l'horloge (id d'objet → vrai) : grande carte, panneaux « hors du temps »
var stats := {"vidanges": 0, "gains": 0.0, "km": 0.0}


func _process(delta: float) -> void:
	if invite or get_tree().paused or horloge_arretee():
		return
	minute += delta * MINUTES_PAR_SECONDE
	if minute >= 1440.0:
		minute -= 1440.0
		jour += 1
		nouveau_jour.emit(jour)


## Arrête l'horloge de la partie (l'heure ne tourne plus) sans mettre le moteur en pause : la physique, les sons et les
## tests continuent. Plusieurs demandeurs peuvent l'arrêter en même temps ; elle repart quand tous l'ont relâchée.
func arreter_horloge(qui: Object) -> void:
	_arrets[qui.get_instance_id()] = true


func reprendre_horloge(qui: Object) -> void:
	_arrets.erase(qui.get_instance_id())


func horloge_arretee() -> bool:
	return temps_fige or (not a_deux and not _arrets.is_empty())


## Émet un événement sur le bus commun.
func emettre(nom: String, donnees: Dictionary = {}) -> void:
	evenement.emit(nom, donnees)


func heure_texte() -> String:
	var m := int(minute)
	return "%02d:%02d" % [m / 60, m % 60]


func gagner(montant: float, raison: String = "") -> void:
	if invite:
		return
	argent += montant
	stats.gains = float(stats.gains) + montant
	argent_change.emit(argent)
	if raison != "":
		Interface.notifier("%s : +%s" % [raison, euros(montant)], "bien")


func depenser(montant: float) -> bool:
	if invite:
		Interface.notifier("Vous êtes chez l'autre joueur : gardez votre argent, vos achats se font dans votre propre partie.", "attention")
		return false
	if montant > argent:
		return false
	argent -= montant
	argent_change.emit(argent)
	return true


## Retire un montant dû (amende…) même s'il manque de l'argent : le solde peut devenir négatif (js/40 : MW.money).
func prelever(montant: float, raison: String = "") -> void:
	if invite:
		return
	argent -= montant
	argent_change.emit(argent)
	if raison != "":
		Interface.notifier("%s : −%s" % [raison, euros(montant)], "attention")


## Montant en euros à la française : « 1 234,50 € ».
static func euros(v: float) -> String:
	var entier := int(floor(absf(v)))
	var cents := int(round((absf(v) - entier) * 100.0))
	if cents == 100:
		entier += 1
		cents = 0
	var s := str(entier)
	var groupes := ""
	while s.length() > 3:
		groupes = "\u202f" + s.substr(s.length() - 3) + groupes
		s = s.substr(0, s.length() - 3)
	return "%s%s%s,%02d €" % ["−" if v < 0 else "", s, groupes, cents]


## Nouvelle partie : valeurs de départ.
func reinitialiser() -> void:
	argent = ARGENT_DEPART
	jour = 1
	minute = 8.0 * 60.0
	stats = {"vidanges": 0, "gains": 0.0, "km": 0.0}
	argent_change.emit(argent)


func vers_dictionnaire() -> Dictionary:
	return {"argent": argent, "jour": jour, "minute": minute, "stats": stats.duplicate()}


func depuis_dictionnaire(d: Dictionary) -> void:
	argent = float(d.get("argent", ARGENT_DEPART))
	jour = int(d.get("jour", 1))
	minute = float(d.get("minute", 480.0))
	stats = {"vidanges": 0, "gains": 0.0, "km": 0.0}
	var s: Variant = d.get("stats", {})
	if s is Dictionary:
		stats.merge(s, true)
	argent_change.emit(argent)


## Joue chaque minute pleine passée entre deux instants absolus, dans l'ordre et à son heure, comme le web (js/40 addMin) : pendant
## l'appel, `jour` et `minute` disent la minute jouée. Un jour au plus. Rend l'instant à garder pour l'appel suivant.
func rejouer(avant: float, apres: float, chaque: Callable) -> float:
	var derniere := int(floorf(apres))
	var premiere := maxi(int(floorf(avant)) + 1, derniere - 1439)
	if premiere > derniere:
		return apres
	var j := jour
	var m := minute
	for t in range(premiere, derniere + 1):
		jour = mini(j, floori(t / 1440.0))      # minuit franchi mais pas encore compté (horloge arrêtée) : comme pour les autres, on reste au même jour
		minute = float(t - jour * 1440)
		chaque.call()
	jour = j
	minute = m
	return apres


## Heures pleines passées entre deux instants absolus (jour × 1440 + minute), dans l'ordre : [20, 21, 22, 23, 0, 1…]. Une nuit ou un long
## travail avance l'horloge d'un coup ; le web, lui, joue chaque minute (js/40 addMin). Deux jours au plus.
static func heures_passees(avant: float, apres: float) -> Array[int]:
	var l: Array[int] = []
	var derniere := int(floorf(apres / 60.0))
	for h in range(maxi(int(floorf(avant / 60.0)) + 1, derniere - 47), derniere + 1):
		l.append(posmod(h, 24))
	return l
