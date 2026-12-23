class_name Transport
extends RefCounted
## Interface neutre entre deux jeux (lot 15), sur le modèle de Plateforme : la partie à deux ne connaît que cette classe.
## Un transport déplace des octets entre deux machines, rien de plus : il ne lit pas les messages et ne connaît aucune règle.
## TransportENet : réseau local ou adresse directe. TransportSteam : invitation d'un ami, prêt mais jamais essayé avec Steam
## (STEAM.md). Choix dans `choisir()`.
##
## Rien n'est ouvert tant que `heberger` ou `rejoindre` n'a pas été appelé. Un correspondant est désigné par un entier.

signal pret                                        ## hôte : on peut nous rejoindre
signal arrive(qui: int)                            ## liaison établie (hôte : quelqu'un frappe ; invité : l'hôte est joint)
signal recu(qui: int, octets: PackedByteArray)
signal parti(qui: int, voulu: bool)                ## liaison rompue ; voulu : l'autre est parti, sinon coupure
signal echec(raison: String)                       ## impossible d'héberger ou de rejoindre (texte pour le joueur)


func nom() -> String:
	return "aucun"


## Vrai si le transport garantit déjà qui est en face (invitation d'un ami) : pas de code à saisir.
func authentifie() -> bool:
	return false


func heberger() -> void:
	echec.emit("Jeu à deux indisponible.")


func rejoindre(_adresse: String) -> void:
	echec.emit("Jeu à deux indisponible.")


## Adresses à donner à l'autre joueur (hôte).
func adresses() -> Array[String]:
	return []


## `sur` : le message arrive forcément, et dans l'ordre ; sinon il peut se perdre (positions).
func envoyer(_qui: int, _octets: PackedByteArray, _sur: bool) -> void:
	pass


func renvoyer(_qui: int) -> void:
	pass


## Appelée à chaque image, seulement pendant une partie à deux.
func avancer() -> void:
	pass


## Ferme tout, tout de suite, en prévenant les autres.
func fermer() -> void:
	pass


## Hôte : peut-il inviter un ami par la boutique ? (`inviter` ouvre la liste d'amis)
func peut_inviter() -> bool:
	return false


func inviter() -> void:
	pass


## Transport pour cette adresse : une invitation Steam, sinon une adresse de réseau. "" : héberger sur le réseau local ;
## TransportSteam.PREFIXE seul : héberger par Steam.
static func choisir(adresse := "") -> Transport:
	if adresse.begins_with(TransportSteam.PREFIXE) and TransportSteam.disponible():
		return TransportSteam.new()
	return TransportENet.new()
