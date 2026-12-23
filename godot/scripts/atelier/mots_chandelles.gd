class_name MotsChandelles
extends RefCounted
## Les gestes parlent du pont et de l'étagère d'un garage. Dans la rue (ou la cour), la voiture est sur chandelles et les pièces
## viennent de la boutique ou du coffre : les textes sont traduits ici, au moment de l'affichage.

## [texte du garage, texte sur chandelles], du plus long au plus court.
const MOTS := [
	["Prendre filtre et huile à l'étagère", "Acheter filtre et huile chez Pièces Auto Express, ou les prendre dans le coffre"],
	["Monter la voiture sur le pont et lever", "Lever la voiture sur chandelles"],
	["Amenez d'abord la voiture sur un pont élévateur", "Garez d'abord la voiture à sa place"],
	["doit être sur le pont", "doit être sur chandelles"],
	["la fin du mouvement du pont", "la fin du mouvement"],
	["le pont est levé", "la voiture est levée"],
	["Levez d'abord le pont", "Levez d'abord la voiture sur chandelles"],
	["Levez le pont", "Levez la voiture sur chandelles"],
	["levez le pont", "levez la voiture sur chandelles"],
	["Lever le pont", "Lever sur chandelles"],
	["Baissez d'abord le pont", "Redescendez d'abord la voiture"],
	["Baissez le pont", "Redescendez la voiture"],
	["baissez le pont", "redescendez la voiture"],
	["Baisser le pont", "Redescendre la voiture"],
	["baisser le pont", "redescendre la voiture"],
	["Pont en mouvement", "Voiture en mouvement"],
	["pont levé", "voiture levée"],
	["pont baissé", "voiture redescendue"],
	["pont bas", "voiture au sol"],
	["étagère ou magasin", "coffre ou magasin"],
]


static func dire(texte: String) -> String:
	var i := texte.find(" : prenez-l")      # « … : prenez-la à l'étagère ou commandez-la. »
	if i >= 0 and texte.contains("à l'étagère"):
		return texte.left(i) + " : achetez chez Pièces Auto Express, ou prenez dans le coffre de votre voiture."
	for m: Array in MOTS:
		texte = texte.replace(m[0], m[1])
	return texte
