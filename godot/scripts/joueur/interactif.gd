class_name Interactif
extends RefCounted
## Un point d'interaction du monde (comptoir, commande du pont, bouchon de vidange…).
## Le joueur à pied le vise, voit son libellé, puis appuie sur E (ou le maintient s'il faut du temps).
##
##  · `noeud` : nœud 3D dont la position est le point à viser ;
##  · `libelle` : Callable → String, ce que fait l'action (« Lever le pont ») ;
##  · `raison` : Callable → String, vide si l'action est possible, sinon pourquoi pas (« Placez d'abord le bac ») ;
##  · `visible` : Callable → bool, faux si le point ne doit même pas être proposé ;
##  · `maintien` : durée (s) pendant laquelle il faut tenir E (0 = un simple appui) ;
##  · `action` : Callable appelé quand l'action aboutit ;
##  · `continu` : si vrai, l'action est appelée à chaque image tant que E est tenu (avec dt), et `relache` à la fin
##    (remplissage d'huile) ;
##  · `son` : bruit joué pendant le maintien ("cliquet", "vis", "verse", "") ;
##  · `portee` : distance maxi (m) depuis les yeux du joueur.

var nom := ""
var retire := false           ## enlevé de la scène (voiture partie) : qui le tient encore ne doit plus rien lui demander, ses fonctions peuvent viser un geste libéré
var noeud: Node3D
var decalage := Vector3.ZERO
var libelle: Callable
var raison: Callable
var visible: Callable
var maintien := 0.0
var action: Callable
var continu := false
var relache: Callable
var progression: Callable     ## facultatif : Callable → float (0..1) pour une barre pendant une action continue
var son := ""
var portee := 2.6
var geste := false            ## geste sur une voiture (posé par Interactions.ajouter) : il gagne sur la fenêtre de l'endroit
var fenetre: Callable         ## facultatif : Callable → bool, l'action ouvre la fenêtre d'un endroit de la voiture (roues, dessous, capot ouvert)
var secondaire := false       ## « observer », « inspecter » : ne prend jamais la visée d'un point où l'on peut agir
var rayon := 0.25             ## taille apparente de la cible (m) : plus elle est grande, plus elle est facile à viser


static func creer(p_nom: String, p_noeud: Node3D, p_libelle: Variant, p_action: Callable, p_maintien: float = 0.0) -> Interactif:
	var i := Interactif.new()
	i.nom = p_nom
	i.noeud = p_noeud
	i.libelle = p_libelle if p_libelle is Callable else func() -> String: return str(p_libelle)
	i.action = p_action
	i.maintien = p_maintien
	return i


func position() -> Vector3:
	return noeud.global_position + decalage


func est_visible() -> bool:
	if retire or noeud == null or not is_instance_valid(noeud) or not noeud.is_inside_tree():
		return false
	return visible.call() if visible.is_valid() else true


func est_une_fenetre() -> bool:
	return fenetre.is_valid() and bool(fenetre.call())


func pourquoi_pas() -> String:
	return str(raison.call()) if raison.is_valid() else ""


func texte() -> String:
	return str(libelle.call())
