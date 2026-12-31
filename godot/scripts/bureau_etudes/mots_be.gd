class_name MotsBE
extends RefCounted
## Les mots du métier au bureau d'études : on garde le vrai terme et on l'explique à l'affichage.
## Les textes d'origine (contrôles, fiches, réglages) restent ceux de la version web.

## [mot affiché, motif cherché (minuscules), explication]
const MOTS := [
	["PME", "\\bpme\\b", "pression moyenne effective, la poussée moyenne des gaz sur les pistons. Plus elle est haute, mieux le moteur est rempli."],
	["Rupteur", "rupteur", "régime où l'allumage ou l'injection se coupe, pour ne pas casser le moteur."],
	["Rendement maxi", "rendement maxi", "part de l'énergie du carburant que le moteur transforme en travail. Le reste part en chaleur."],
	["SCx", "\\bscx\\b", "surface de face multipliée par le Cx. C'est elle qui compte vraiment contre l'air : plus petite, la voiture va plus vite et consomme moins."],
	["Cx", "\\bcx\\b", "finesse de la forme face à l'air. Plus il est petit, mieux la voiture glisse."],
	["Empattement", "empattement", "distance entre les roues avant et arrière. Long : confortable et stable ; court : agile."],
	["AV/AR", "av/ar", "part du poids sur l'avant et sur l'arrière."],
	["Appui", "\\bappui\\b", "l'air plaque la voiture au sol : elle tient mieux en virage rapide."],
	["Portance", "portance", "l'air soulève un peu la voiture : elle s'allège à grande vitesse."],
	["Pont", "\\bpont\\b", "dernière réduction avant les roues. Court, il donne des reprises ; long, de la vitesse et de l'économie."],
	["Rendement", "\\brendement\\b(?! maxi)", "part de la puissance du moteur qui arrive aux roues."],
	["Traction", "\\btraction\\b", "le moteur entraîne les roues avant."],
	["Propulsion", "\\bpropulsion\\b", "le moteur entraîne les roues arrière."],
	["Survireur", "\\bsurvireur", "l'arrière glisse le premier en virage."],
	["Sous-vireur", "sous-vireur", "l'avant glisse le premier : la voiture tire tout droit en virage."],
	["g", "\\d g\\b(?!/)", "force de l'accélération ou du virage. À 1 g, elle vaut le poids de la voiture."],
	["Taux", "\\btaux (de|effectif)\\b", "taux de compression, combien de fois le mélange est comprimé avant de brûler. Trop haut, l'essence explose trop tôt : c'est le cliquetis."],
	["Segments", "\\bsegments\\b", "anneaux d'acier autour du piston, qui retiennent les gaz et l'huile."],
	["Équipage mobile", "équipage mobile", "les pièces qui bougent dans le moteur : vilebrequin, bielles et pistons."],
	["Affolement des soupapes", "affolement des soupapes", "à très haut régime, les ressorts ne referment plus les soupapes à temps."],
	["Alésage", "alésage", "diamètre du cylindre."],
	["Course", "\\b(la |raccourcissez la )course\\b", "distance que parcourt le piston, de haut en bas."],
	["Carter humide", "carter humide", "l'huile reste dans le bac sous le moteur."],
	["Carter sec", "carter sec", "l'huile est gardée dans un réservoir à part, la pompe n'aspire jamais d'air."],
	["Cartographie", "cartographi", "le programme du calculateur : combien d'essence et quand allumer."],
	["Ratés", "\\bratés\\b", "un cylindre n'allume pas à tous les tours, le moteur tousse."],
	["Coussinets", "coussinets", "bagues lisses où tournent le vilebrequin et les bielles, sur un film d'huile."],
	["Déjaugeage", "déjaugeage", "la pompe aspire de l'air au lieu de l'huile."],
	["Grade à chaud", "grade à chaud", "le second chiffre d'une huile, 40 pour une 5W-40. Plus il est grand, plus elle reste épaisse à chaud."],
	["Pignons", "pignons", "roues dentées de la boîte de vitesses."],
	["Antipatinage", "antipatinage", "aide électronique qui empêche les roues motrices de patiner."],
	["Arbre à cames", "arbres? à cames", "arbre qui ouvre les soupapes."],
	["Catalyseur", "catalyseur", "pot qui nettoie les gaz d'échappement."],
	["Suralimentation", "suralimentation", "air poussé de force dans le moteur par un turbo ou un compresseur."],
	["Consommation spécifique", "consommation spécifique", "carburant brûlé pour chaque unité de travail fournie. Plus elle est basse, plus le moteur est sobre."],
	["Charge", "charge \\(accélérateur\\)", "l'effort demandé au moteur, comme le pied sur l'accélérateur."],
	["Fatigue", "\\bfatigue\\b", "à 100 %, la pièce la plus sollicitée casse."],
	["HS", "\\bhs\\b", "hors service."],
	["Sonde lambda", "sondes? lambda", "capteur qui mesure l'oxygène des gaz brûlés, pour doser l'essence."],
	["D.A.", "\\bd\\.a\\.", "départ arrêté, la voiture part de l'arrêt complet."],
	["Vilebrequin", "vilebrequin", "arbre qui transforme le va-et-vient des pistons en rotation."],
	["Manetons", "manetons", "les parties du vilebrequin où s'accrochent les bielles."],
	["Tiercer les segments", "\\btiercez\\b", "décaler leurs coupes d'un tiers de tour, pour que les gaz ne passent pas."],
	["Crépine", "crépine", "le tamis au bout du tuyau qui aspire l'huile."],
	["Culasse", "\\bculasse\\b", "le couvercle du moteur, avec les soupapes."],
	["Goujons", "goujons", "tiges filetées vissées dans la culasse."],
	["Au couple", "au couple\\b", "serré à la force exacte, avec une clé dynamométrique."],
	["Trimestre", "\\btrim(estres?)?\\b", "trois mois. T3 est le troisième trimestre de l'année : juillet, août et septembre."],
	["kF", "\\bkf\\b", "mille francs."],
	["MF", "\\bmf\\b", "un million de francs."],
	["Trésorerie", "trésorerie", "l'argent que la société a tout de suite, comme le solde d'un compte."],
	["Chiffre d'affaires", "chiffre d'affaires", "tout l'argent des ventes, avant de payer quoi que ce soit."],
	["Résultat", "(?m)^résultat$", "ce qui reste des ventes une fois tout payé. Négatif, la société perd de l'argent."],
	["Coût unitaire", "coût unitaire", "ce que coûte la fabrication d'une seule voiture."],
	["Marge", "· marge\\b", "ce qui reste du prix de vente une fois la voiture fabriquée."],
	["Charges fixes", "charges fixes", "ce que l'usine coûte même sans rien produire : loyer, salaires, entretien."],
	["Capacité", "\\bcapacité (?!suffisante)", "le nombre de voitures que l'usine, ou le réseau, peut fournir au plus."],
	["Plafond", "\\bplafond\\b", "la dette la plus haute que la banque accepte."],
	["Notoriété", "notoriété", "combien de gens connaissent la marque."],
	["Points de vente", "points de vente", "les garages qui vendent vos voitures."],
	["Clientèle", "\\bclientèle\\b", "un groupe d'acheteurs qui cherchent le même genre de voiture."],
	["Habitabilité", "habitabilité", "la place pour les passagers et les bagages."],
	["Franchissement", "franchissement", "la facilité à passer sur les chemins, les bosses et la boue."],
	["Sobriété", "sobriété", "le fait de consommer peu."],
	["Homologation", "homologation|\\bnormes?\\b", "les règles à respecter pour avoir le droit de vendre une voiture."],
	["Engagement", "\\bengagement\\b", "le droit d'inscription à la course."],
	["Prototype", "\\bun prototype", "une voiture d'essai, qui n'est pas encore en vente."],
	["Rodage", "rodage", "premiers tours en douceur, pour que les pièces s'ajustent."],
]


## Les mots expliqués présents dans `texte`, dans l'ordre où on les lit : ["Rupteur : …", …]. `maxi` : 0 pour tous.
static func presents(texte: String, maxi := 0) -> PackedStringArray:
	var t := texte.to_lower()
	var l := []
	for m: Array in MOTS:
		var x := RegEx.create_from_string(m[1]).search(t)
		if x:
			l.append([x.get_start(), "%s : %s" % [m[0], m[2]]])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var r := PackedStringArray()
	for x: Array in l:
		if maxi == 0 or r.size() < maxi:
			r.append(x[1])
	return r


## Tout le texte affiché dans `o` (libellés et boutons), pour savoir quels mots expliquer.
static func lu(o: Node) -> String:
	var t := ""
	for x: Node in o.get_children():
		if x is Label:
			t += (x as Label).text + "\n"
		elif x is Button:
			t += (x as Button).text + "\n"
		elif x is RichTextLabel:
			t += (x as RichTextLabel).get_parsed_text() + "\n"
		t += lu(x)
	return t
