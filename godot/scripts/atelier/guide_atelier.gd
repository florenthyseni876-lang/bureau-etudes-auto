class_name GuideAtelier
extends RefCounted
## Guide du mécanicien (js/50-meca-guide.js, MWGD) : les bases, puis, niveau par niveau, les travaux débloqués avec leurs
## pièces, leur compétence et les étapes. Le chapitre du niveau du joueur est ouvert en premier.


static func ouvrir(a: Atelier) -> Panneau:
	var p := Panneau.creer("Guide du mécanicien", "Votre meilleur niveau : %d" % a.niveau_max())
	var b := p.onglet("Les bases")
	p.texte(b, "\n".join([
		"[b]Une voiture, du début à la fin[/b]",
		"1. [b]Accueillez le client au comptoir[/b] (visez-le, %s) : lisez sa demande et le devis, puis acceptez." % Reglages.nom_touche("interagir"),
		"2. [b]Prenez les pièces neuves à l'étagère[/b] : « Prendre les pièces des ordres en cours ». Le stock est réel : une pièce en rupture se commande à l'ordinateur du bureau (livraison demain à 9 h).",
		"3. [b]Montez la voiture sur le pont[/b] (%s pour monter dans la voiture du client), centrée sur le marquage jaune, descendez, puis levez le pont à sa commande." % Reglages.nom_touche("voiture"),
		"4. [b]Travaillez sur la voiture[/b] : capot (avant), dessous (pont levé), roues, habitacle (portière conducteur). Inspectez, démontez la pièce usée, montez la neuve.",
		"   La vidange se fait par les gestes : bac sous le carter, bouchon, filtre, remplissage d'huile en maintenant %s, jauge." % Reglages.nom_touche("interagir"),
		"5. [b]Refermez tout[/b] (capot, roues, pont baissé) et [b]ramenez la voiture dans la cour[/b].",
		"6. [b]Rendez la voiture au comptoir[/b] : facture, note sur 5, votre part de la main-d'œuvre, pourboire pour un travail parfait, réputation et expérience.",
		"",
		"[b]La note du client[/b] : −1,5 par travail demandé non fait, −1 par pièce changée pour rien, −0,5 par demi-heure de retard, et les gestes mal faits (niveau d'huile).",
		"[b]Travail automatique[/b] : une compétence au niveau %d le débloque pour ses travaux (touche %s près de la voiture, ou habitacle → Travail automatique) ; on gagne deux fois moins d'expérience." % [Atelier.NIVEAU_AUTO, Reglages.nom_touche("travail_auto")],
		"[b]Touches[/b] : %s ouvre ce guide (à pied), %s le travail automatique, %s le carnet (onglet Atelier)." % [Reglages.nom_touche("guide"), Reglages.nom_touche("travail_auto"), Reglages.nom_touche("carnet")],
	]))
	var choisi := 0
	for niv in range(1, 6):
		var o := p.onglet("Niveau %d" % niv)
		var nouveaux := Catalogues.modeles_travaux().filter(func(t: Array) -> bool:
			var m := 0
			for id: String in t[2]:
				m = maxi(m, int(Catalogues.piece(id).niv))
			return m == niv)
		if nouveaux.is_empty():
			p.texte(o, "Pas de nouveau travail à ce niveau : les pannes à diagnostiquer deviennent plus difficiles.")
		for t: Array in nouveaux:
			var pieces: Array = (t[2] as Array).map(func(id: String) -> String: return str(Catalogues.piece(id).nom))
			var comp := ReglesAtelier.competence_de(str(t[0]))
			var zones: Array = []
			for id: String in t[2]:
				var z := str(ReglesAtelier.ZONES_PIECES.get(Catalogues.piece(id).zone, ""))
				if not zones.has(z):
					zones.append(z)
			var d := ReglesAtelier.devis(t[2], "citadine", Catalogues.taux_horaire("garage1"))
			p.carte(o, str(t[1]), "%s niveau %d · %s" % [ReglesAtelier.nom_competence(comp), niv, ", ".join(zones)],
				[["Pièces", ", ".join(pieces)], ["Main-d'œuvre", "%d min" % int(d.mo)], ["Devis (citadine, Garage du Coin)", Partie.euros(d.facture)]],
				[], PanneauxAtelier.VERT if a.niveau(comp) >= niv else Color(0, 0, 0, 0))
		if a.niveau_max() >= niv:
			choisi = niv
	p.choisir_onglet(choisi)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
