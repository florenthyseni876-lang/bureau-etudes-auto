class_name GuideAtelier
extends RefCounted
## Guide du mécanicien (js/50-meca-guide.js, MWGD) : les bases, puis, niveau par niveau, les travaux débloqués avec leurs
## pièces, leur compétence et leur pas à pas (GuideTravaux) ; la méthode de diagnostic ; les conseils du métier. Le chapitre du niveau
## du joueur est ouvert en premier.

const NIVEAUX := {
	1: "Les premiers travaux, confiés dès le premier jour : vidange, filtres, ampoules, balais, batterie, pneus.",
	2: "Dès 50 points dans une compétence (quelques voitures) : freins, bougies, courroie, et les premières pannes à diagnostiquer.",
	3: "Vers 200 points : disques, suspension, alternateur, démarreur. La clé dynamométrique devient indispensable.",
	4: "Vers 450 points : distribution, embrayage, injecteurs. Des travaux longs et bien payés, pour mécaniciens confirmés.",
	5: "Vers 800 points : vous savez tout faire. La différence se joue sur la carrière, l'argent et la réputation (onglet « Métier »)."}


static func ouvrir(a: Atelier) -> Panneau:
	var p := Panneau.creer("Guide du mécanicien", "Votre meilleur niveau : %d" % a.niveau_max())
	var b := p.onglet("Les bases")
	p.texte(b, "\n".join([
		"[b]Une voiture, du début à la fin[/b]",
		"1. [b]Accueillez le client au comptoir[/b] (visez-le, %s) : lisez sa demande et le devis, puis acceptez." % Reglages.nom_touche("interagir"),
		"2. [b]Prenez les pièces neuves à l'étagère[/b] : « Prendre les pièces des voitures en cours ». Le stock est réel : une pièce en rupture se commande à l'ordinateur du bureau (livraison demain à 9 h).",
		"3. [b]Montez la voiture sur le pont[/b] (%s pour monter dans la voiture du client), centrée sur le marquage jaune, descendez, puis levez le pont à sa commande." % Reglages.nom_touche("voiture"),
		"4. [b]Travaillez sur la voiture[/b] : capot (avant), dessous (pont levé), roues, habitacle (portière conducteur). Inspectez, démontez la pièce usée, montez la neuve.",
		"   La vidange se fait par les gestes : bac sous le carter, bouchon, filtre, remplissage d'huile en maintenant %s, jauge." % Reglages.nom_touche("interagir"),
		"5. [b]Refermez tout[/b] (capot, roues, pont baissé) et [b]ramenez la voiture dans la cour[/b].",
		"6. [b]Rendez la voiture au comptoir[/b] : facture, note sur 5, votre part de la main-d'œuvre, pourboire pour un travail parfait, réputation et expérience.",
		"",
		"[b]La note du client[/b] : −1,5 par travail demandé non fait, −1 par pièce changée pour rien, −0,5 par demi-heure de retard (le délai part quand vous acceptez la voiture), et les gestes mal faits (niveau d'huile).",
		"[b]L'heure[/b] : quand vous lisez une fenêtre, le temps s'arrête : ni patience, ni délai, ni livraison. À deux, il continue.",
		"[b]Travail automatique[/b] : une compétence au niveau %d le débloque pour ses travaux (touche %s près de la voiture, ou habitacle → Travail automatique) ; on gagne deux fois moins d'expérience." % [Atelier.NIVEAU_AUTO, Reglages.nom_touche("travail_auto")],
		"[b]Touches[/b] : %s ouvre ce guide (à pied), %s le travail automatique, %s le carnet (onglet Atelier), %s replie la fiche de travail." % ["guide", "travail_auto", "carnet", "fiche"].map(Reglages.nom_touche),
	]))
	var outils := Outillage.de(a.jeu)
	if outils:
		_reglages(p, p.onglet("Réglages"), a)
	var choisi := 0
	for niv in range(1, 6):
		var o := p.onglet("Niveau %d" % niv)
		var nouveaux := Catalogues.modeles_travaux().filter(func(t: Array) -> bool:
			var m := 0
			for id: String in t[2]:
				m = maxi(m, int(Catalogues.piece(id).niv))
			return m == niv)
		p.texte(o, NIVEAUX[niv])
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
				[["Pas à pas", func() -> void:
					p.fermer()
					GuideTravaux.ouvrir(a, str(t[1]), t[2], "Niveau %d" % niv)]], PanneauxAtelier.VERT if a.niveau(comp) >= niv else Color(0, 0, 0, 0))
		var trouvees := GuideTravaux.pieces_du_diagnostic(niv)
		if not trouvees.is_empty():
			p.texte(o, "[b]Pièces en cause dans une panne[/b] : aucun client ne les demande, on les trouve au diagnostic.")
		for id: String in trouvees:
			var q := Catalogues.piece(id)
			p.carte(o, str(q.nom), "%s niveau %d · %s" % [ReglesAtelier.nom_competence(str(q.comp)), niv, str(ReglesAtelier.ZONES_PIECES.get(q.zone, ""))], [],
				[["Pas à pas", func() -> void:
					p.fermer()
					GuideTravaux.ouvrir(a, str(q.nom), [id], "Niveau %d" % niv)]], PanneauxAtelier.VERT if a.niveau(str(q.comp)) >= niv else Color(0, 0, 0, 0))
		if a.niveau_max() >= niv:
			choisi = niv
	_diagnostic(p, p.onglet("Diagnostic"))
	_metier(p, p.onglet("Métier"))
	p.choisir_onglet(choisi + (1 if outils and choisi > 0 else 0))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## La méthode d'un vrai mécanicien face à un symptôme (js/50, niveau 2).
static func _diagnostic(p: Panneau, z: Container) -> void:
	var valise: Dictionary = ReglesAtelier.outils_catalogue().valise
	p.texte(z, "Le client décrit parfois un symptôme au lieu d'un travail. Ne changez pas une pièce au hasard : remplacée pour rien, elle n'est pas payée et fait baisser la note.")
	var l := [
		["Écoutez le client", "Quand la panne arrive (à froid, à chaud, au ralenti, en accélérant, au freinage, en virage), et ce qu'il voit ou sent : bruit, fumée et sa couleur, odeur, voyant, fuite."],
		["Faites la liste des suspects", "Plusieurs pièces donnent le même symptôme. Un liquide qui disparaît peut venir d'une durite, du radiateur, de la pompe à eau… ou du joint de culasse. La fiche de travail et le panneau de la voiture gardent ce que vous avez relevé."],
		["Inspectez", "Capot, dessous, roues, habitacle : « Inspecter » dans le panneau de la voiture. Cherchez une fuite et sa couleur, du jeu, une fissure, de la calamine. Une pièce un peu usée n'est pas forcément la coupable."],
		["Faites l'essai sur route", "Prenez le volant (%s) : à froid, accélérez, freinez, tournez, roulez à vitesse stable, puis assez longtemps pour que le moteur soit chaud. Chaque situation peut donner un indice différent." % Reglages.nom_touche("voiture")],
		["Branchez la valise", "Dans l'habitacle ; %s chez Pièces Auto Express. Elle donne de vrais codes (P0401, P0420, P0335…). Un code désigne un circuit, pas une pièce : P0420 ne veut pas toujours dire catalyseur, et certains codes sont trompeurs." % Partie.euros(float(valise.prix))],
		["Recoupez", "La bonne pièce explique tous les indices à la fois. Si deux indices se contredisent, cherchez encore."],
		["Cherchez les dégâts en chaîne", "Un thermostat bloqué fait surchauffer jusqu'au joint de culasse ; des plaquettes à ras rayent les disques ; une fuite d'huile abîme la courroie. Réparez la cause et ses dégâts, sinon le client revient."],
		["Remplacez", "Une fois la cause trouvée, les étapes de la réparation s'affichent dans la fiche de travail."]]
	for i in l.size():
		p.texte(z, "[color=#fbb83f][b]%d. %s.[/b][/color] %s" % [i + 1, l[i][0], l[i][1]])
	p.texte(z, "[b]Trois exemples[/b]")
	p.carte(z, "« Le moteur chauffe, il y a une odeur sucrée »", "D'abord les fuites : durites, radiateur, pompe à eau. Durite du haut brûlante et durite du bas froide : le thermostat. Ventilateur immobile à l'arrêt : le ventilateur. Huile laiteuse sous le bouchon : le joint de culasse.")
	p.carte(z, "« Ça manque de puissance et un voyant est allumé »", "Le code de la valise oriente vers une famille : débitmètre d'air, vanne EGR, filtre à particules, suralimentation. L'inspection tranche : calamine, suie, jeu de l'arbre du turbo.")
	p.carte(z, "« Un bruit à l'avant »", "Claquement sur les bosses : amortisseurs, rotules. Ronronnement qui change en virage : roulement de roue. Claquement en braquant sous accélération : cardan. C'est la situation qui trie les suspects.")


## Quand on est bloqué, et ce qui fait un bon métier (js/50, niveaux 0 et 5).
static func _metier(p: Panneau, z: Container) -> void:
	p.texte(z, "\n".join([
		"[b]Si vous êtes bloqué[/b]",
		"• Visez l'élément : le message dit exactement ce qui manque (« Levez le pont », « Prenez la pièce neuve »…).",
		"• L'anneau vert montre le geste suivant. Il se règle dans l'onglet « Réglages », avec les gestes détaillés et les outils.",
		"• Un geste vous ennuie ? %s : le mécanicien fait le travail sous vos yeux, ou s'occupe de toutes les voitures à la suite." % Reglages.nom_touche("travail_auto"),
		"",
		"[b]Anciennes pièces[/b] (à l'établi)",
		"• [b]Ferraille[/b] : métal au poids, plomb des batteries, métaux précieux des catalyseurs, consigne des alternateurs, démarreurs et injecteurs.",
		"• [b]Occasion[/b] : une pièce encore bonne se vend à des particuliers, de 8 h à 20 h. Prix bas : vite ; prix haut : il faut attendre.",
		"• [b]Remise en état[/b] : disques rectifiés, batterie rechargée, alternateur, démarreur et injecteurs refaits, revendus plus cher.",
		"• [b]Réemploi[/b] : une pièce durable en bon état peut être montée sur la voiture d'un autre client, facturée 40 % moins cher.",
		"• Certains clients veulent récupérer leurs anciennes pièces : gardez-les jusqu'au rendu.",
		"",
		"[b]Carrière[/b]",
		"• Les garages prestigieux embauchent les mécaniciens expérimentés et diplômés, et paient mieux (%s)." % Reglages.nom_touche("carriere"),
		"• À votre compte, vous payez les pièces, mais toute la facture est pour vous.",
		"",
		"[b]Honnêteté[/b]",
		"• Au moment de rendre la voiture, on peut gonfler la facture : réemploi au prix du neuf, main-d'œuvre gonflée, pièces jamais changées.",
		"• Le client peut s'en apercevoir au comptoir, ou des jours plus tard : remboursement du double, amende, avertissement puis licenciement. Chaque découverte rend le quartier plus méfiant.",
	]))


## Façon de travailler (Reglages, section « Atelier » du menu).
static func _reglages(p: Panneau, z: Container, a: Atelier) -> void:
	p.texte(z, "Ces choix valent tout de suite. On les retrouve dans le menu, section « Atelier ».")
	var choix := func(titre: String, aide: String, actuel: bool, changer: Callable) -> void:
		p.carte(z, "%s : %s" % [titre, "oui" if actuel else "non"], aide, [], [["Passer à « non »" if actuel else "Passer à « oui »", func() -> void:
			changer.call(not actuel)
			p.fermer()
			var q := ouvrir(a)
			q.montrer_onglet("Réglages")]], PanneauxAtelier.VERT if actuel else Color(0, 0, 0, 0))
	choix.call("Réparer à la main, pièce par pièce", "Oui : on dévisse, on dépose et on pose chaque pièce sur la voiture. Non : tout se fait par les boutons des panneaux.",
		Reglages.gestes_detailles, func(v: bool) -> void: Reglages.modifier("gestes_detailles", v))
	p.carte(z, "Montrer l'étape suivante : %s" % Reglages.ETAPES_SUIVANTES[Reglages.etape_suivante].to_lower(),
		"Un anneau vert sur la voiture montre quoi faire maintenant. « Premiers travaux » : jusqu'à la %de voiture rendue, puis la première fois de chaque travail, et pour vos %d premières pannes à chercher." % [EtapeSuivante.PREMIERS, EtapeSuivante.PANNES], [], [["Changer", func() -> void:
			Reglages.modifier("etape_suivante", (Reglages.etape_suivante + 1) % Reglages.ETAPES_SUIVANTES.size())
			p.fermer()
			ouvrir(a).montrer_onglet("Réglages")]], PanneauxAtelier.VERT if Reglages.etape_suivante < 2 else Color(0, 0, 0, 0))
	if PanneauxAtelier.fiche_debutant(a):      # la touche de la fiche n'existe pas à la manette
		choix.call("Montrer toutes les étapes du travail", "Pour vos %d premières voitures, la fiche ne montre que l'étape en cours et la suivante." % EtapeSuivante.PREMIERS,
			a.fiche_entiere, func(v: bool) -> void: a.fiche_entiere = v)
	choix.call("Aller chercher ses outils au chariot rouge", "Oui : les outils se prennent au chariot rouge, près de la voiture ; une pression prend tous ceux du travail. Non : vous les avez toujours sur vous.",
		Reglages.outils_soi_meme, func(v: bool) -> void: Reglages.modifier("outils_soi_meme", v))
