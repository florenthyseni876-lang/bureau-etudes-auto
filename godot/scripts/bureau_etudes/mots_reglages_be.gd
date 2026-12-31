class_name MotsReglagesBE
extends RefCounted
## Ce que veulent dire les réglages du bureau d'études, pour quelqu'un qui n'y connaît rien : le mot du métier reste sur le bouton, l'explication
## s'ajoute à l'affichage. Les aides d'origine (`hint`, version web) sont gardées telles quelles : ici, seulement ce qu'elles n'expliquent pas.

## Groupe de réglages → ce que c'est.
const GROUPES := {
	"Architecture": "Combien de cylindres, de quelle taille, et comment ils sont rangés. Dans chaque cylindre, un piston monte et descend.",
	"Bloc et équipage mobile": "Le bloc est le corps du moteur. L'équipage mobile, ce sont les pièces qui bougent dedans : pistons, bielles et vilebrequin.",
	"Distribution": "Tout ce qui ouvre et ferme les soupapes au bon moment : elles laissent entrer l'air et sortir les gaz brûlés.",
	"Alimentation": "Comment l'air et le carburant arrivent dans les cylindres.",
	"Calculateur (ECU)": "Le petit ordinateur du moteur : il décide combien de carburant injecter et quand allumer.",
	"Suralimentation": "Pousser de l'air de force dans le moteur : plus d'air, plus de carburant brûlé, donc plus de puissance.",
	"Lubrification": "L'huile sépare les pièces qui frottent et emporte leur chaleur.",
	"Échappement": "Par où sortent les gaz brûlés. Plus ils sortent facilement, plus le moteur est puissant, et bruyant.",
	"Implantation du moteur": "Où se place le moteur dans la voiture.",
	"Structure": "Le squelette de la voiture et sa peau.",
	"Aérodynamique": "La façon dont l'air passe autour de la voiture.",
	"Boîte de vitesses": "Elle fait tourner les roues plus ou moins vite que le moteur : une petite vitesse pour démarrer, une grande pour rouler vite. L'étagement est l'écart entre ces vitesses, aussi appelées rapports.",
	"Conception de la boîte": "Les pièces de la boîte de vitesses. Elle doit supporter le couple, la force de rotation que donne le moteur.",
	"Transmission aux roues": "Quelles roues reçoivent la force du moteur, et comment elle se partage entre elles.",
	"Suspension": "Ce qui relie les roues à la voiture et absorbe les bosses."}

## Réglage → explication qui manque à son aide d'origine.
const REGLAGES := {
	"bore": "Alésage : le diamètre du cylindre.",
	"stroke": "Course : la distance que parcourt le piston, de haut en bas.",
	"headMat": "La culasse est le couvercle du moteur, avec les soupapes. En aluminium, elle est plus légère et évacue mieux la chaleur.",
	"cam": "L'arbre à cames ouvre les soupapes. Le profil est la forme de ses bosses, les cames.",
	"camOverlap": "Croisement : le court moment où les deux soupapes, entrée et sortie, sont ouvertes ensemble.",
	"camF": "Les poussoirs sont les pièces entre la came et la soupape.",
	"limiter": "Rupteur : régime où le moteur se coupe pour se protéger.",
	"vvt": "Le moteur change tout seul le moment où s'ouvrent les soupapes.",
	"vvl": "Le moteur change tout seul la hauteur d'ouverture des soupapes.",
	"cr": "Combien de fois le mélange est comprimé avant de brûler. Cliquetis : l'essence explose trop tôt, et cela abîme le moteur.",
	"lambda": "Richesse : la part de carburant dans le mélange. À 1, le dosage est exact ; en dessous, il y a plus d'essence.",
	"ecuAdv": "Avance : allumer un peu avant que le piston soit en haut, car le mélange met du temps à brûler.",
	"ecuVmax": "Le calculateur coupe la puissance à cette vitesse. À couper si l'on vise plus.",
	"boost": "À quel point l'air est comprimé avant d'entrer. Plus haut : plus de puissance, mais plus de chaleur et d'usure.",
	"intercooler": "L'air comprimé chauffe et prend de la place. Refroidi, il en entre davantage.",
	"turboBearing": "Ce qui porte l'axe du turbo. Les billes frottent moins : le turbo répond plus vite, mais il coûte plus cher.",
	"turboType": "Wastegate : une soupape qui laisse filer les gaz en trop pour que le turbo ne souffle pas trop fort.",
	"manifold": "Les tuyaux qui rassemblent les gaz à la sortie des cylindres.",
	"cat": "Le catalyseur nettoie les gaz d'échappement. Il freine un peu le moteur, mais les normes finissent par l'exiger.",
	"splitter": "Une lame sous le pare-chocs avant : l'air appuie sur l'avant de la voiture.",
	"flatFloor": "Le dessous de la voiture est lisse, et relevé à l'arrière : l'air y file vite et la plaque au sol.",
	"final": "Le pont est la dernière réduction avant les roues.",
	"first": "Plus le chiffre est grand, plus la voiture démarre fort, mais moins elle va vite sur cette vitesse.",
	"top": "Plus le chiffre est petit, moins le moteur tourne vite sur autoroute, et moins il consomme.",
	"gears": "Plus il y a de vitesses, plus le moteur reste au bon régime ; la boîte est aussi plus lourde et plus chère.",
	"gSync": "Les synchroniseurs mettent les pignons à la même vitesse avant de les engager.",
	"clutch": "L'embrayage relie le moteur à la boîte, et les sépare pendant un changement de vitesse.",
	"stiff": "Tarage : la dureté. Dur : la voiture tient mieux la route ; souple : elle est plus confortable.",
	"gc": "La hauteur entre la route et le dessous de la voiture. Basse : meilleure tenue de route ; haute : elle passe sur les chemins.",
	"arbF": "Une barre antiroulis relie la roue gauche à la roue droite : la voiture penche moins en virage. Sous-vireur : l'avant glisse le premier.",
	"arbR": "Survireur : l'arrière glisse le premier.",
	"rim": "Une grande jante laisse la place à de plus grands freins, mais pèse plus lourd.",
	"tireW": "Des pneus larges accrochent mieux ; ils freinent aussi davantage la voiture, qui consomme plus.",
	"profile": "Le flanc est le côté du pneu, entre la jante et la route.",
	"stagger": "Des pneus plus larges à l'arrière qu'à l'avant : utile quand les roues arrière reçoivent beaucoup de puissance.",
	"brakeFd": "Un grand disque freine plus fort et chauffe moins, mais il lui faut une grande jante.",
	"abs": "Empêche les roues de se bloquer au freinage : la voiture reste dirigeable.",
	"tc": "Empêche les roues motrices de patiner quand on accélère.",
	"esp": "Freine une roue tout seul pour remettre la voiture dans sa trajectoire si elle dérape."}

## Réglage → choix → explication.
const CHOIX := {
	"config": {
		"I3": "le plus court et le moins cher. Il vibre un peu.",
		"I4": "le plus courant : simple, bon marché, facile à loger.",
		"I5": "entre le quatre et le six cylindres, avec un son particulier.",
		"I6": "très doux, car ses vibrations s'annulent. Mais il est long.",
		"V6": "deux rangées de trois cylindres : bien plus court qu'un six cylindres en ligne.",
		"V8": "deux rangées de quatre : beaucoup de force, une consommation élevée.",
		"V10": "deux rangées de cinq : pour les sportives, il tourne vite.",
		"V12": "deux rangées de six : très doux et puissant, long, lourd et très cher.",
		"F4": "les cylindres sont couchés, face à face : moteur large et bas, la voiture tient mieux la route.",
		"F6": "les cylindres sont couchés, face à face : doux, large et bas.",
		"W8": "huit cylindres serrés sur la longueur d'un petit moteur. Compliqué et cher.",
		"W12": "douze cylindres serrés sur la longueur d'un petit moteur. Compliqué et cher.",
		"W16": "seize cylindres : le plus gros de tous, pour des voitures hors norme.",
		"R2": "pas de piston : deux rotors triangulaires tournent dans leur chambre. Petit, léger, tourne vite, mais boit beaucoup.",
		"R3": "comme le birotor, avec trois rotors triangulaires.",
		"R4": "comme le birotor, avec quatre rotors triangulaires."},
	"blockMat": {
		"iron": "solide et bon marché, mais lourde.",
		"cgi": "plus solide que la fonte ordinaire, donc le bloc peut être plus fin.",
		"alu": "bien plus léger que la fonte, et plus cher.",
		"mg": "le plus léger, mais cher et moins rigide."},
	"liner": {
		"cast": "un tube de fonte glissé dans chaque cylindre. Simple et durable.",
		"alusil": "la paroi est traitée dans la masse, sans tube : plus léger.",
		"nikasil": "une couche très dure et très lisse, posée sur l'aluminium.",
		"plasma": "du métal fondu projeté sur la paroi : très fin, très peu de frottements."},
	"sump": {
		"wet": "l'huile reste dans le bac sous le moteur. Simple et bon marché.",
		"dry": "l'huile est gardée dans un réservoir à part : la pompe n'aspire jamais d'air, même en virage serré. C'est cela, éviter le déjaugeage."},
	"internals": {
		"cast": "pièces coulées dans un moule : bon marché, pour un moteur tranquille.",
		"forged": "pièces écrasées à chaud sous une presse : bien plus solides, pour un moteur puissant.",
		"ti": "aussi solides que l'acier et plus légères : le moteur peut tourner plus vite. Très cher."},
	"valvetrain": {
		"ohv": "l'arbre à cames est en bas et pousse les soupapes par de longues tiges. Simple et compact, mais il ne tourne pas vite.",
		"sohc": "un arbre à cames en tête (ACT), juste au-dessus des soupapes : le moteur peut tourner plus vite.",
		"dohc4": "deux arbres à cames en tête et quatre soupapes par cylindre : l'air passe beaucoup mieux, la puissance monte.",
		"dohc5": "une soupape de plus par cylindre : un peu plus d'air encore, mais c'est compliqué."},
	"fuel": {
		"sp95": "l'essence ordinaire.",
		"sp98": "une essence qui résiste mieux au cliquetis : on peut comprimer davantage.",
		"e85": "surtout de l'alcool végétal (éthanol). Il résiste bien au cliquetis, mais il en faut plus.",
		"diesel": "le carburant des moteurs diesel."},
	"fuelSys": {
		"carb": "l'air aspire l'essence en passant : simple et sans électronique, mais peu précis.",
		"mono": "un seul injecteur pour tous les cylindres.",
		"mpi": "un injecteur devant chaque cylindre : bien plus précis.",
		"di": "l'essence est injectée dans le cylindre même : plus de puissance pour moins de carburant.",
		"dual": "deux injecteurs par cylindre, un dedans et un devant : le meilleur des deux, et le plus cher.",
		"idi": "le gazole brûle d'abord dans une petite chambre à part : moteur doux, mais il consomme plus.",
		"pd": "chaque injecteur a sa propre pompe : très forte pression, mais bruyant.",
		"cr": "un tuyau commun garde le gazole sous très forte pression, et l'électronique ouvre chaque injecteur."},
	"intake": {
		"std": "un tuyau simple par cylindre.",
		"vario": "les tuyaux changent de longueur selon le régime.",
		"itb": "un volet d'air par cylindre au lieu d'un seul pour tous."},
	"camF": {
		"mech": "simples et solides ; il faut les régler de temps en temps.",
		"hyd": "l'huile rattrape le jeu toute seule.",
		"roller": "un petit rouleau roule sur la came au lieu de frotter.",
		"finger": "un petit levier avec un rouleau pousse la soupape."},
	"aspiration": {
		"na": "le moteur aspire l'air tout seul : réponse immédiate, sans rien ajouter.",
		"turbo": "les gaz d'échappement font tourner une turbine, qui pousse de l'air dans le moteur.",
		"biturbo": "deux turbos.",
		"tri": "trois turbos.",
		"quad": "quatre turbos.",
		"sc": "une pompe à air entraînée par le moteur : elle souffle tout de suite, mais lui prend un peu de puissance."},
	"intercooler": {
		"none": "l'air entre chaud : simple, mais le moteur donne moins.",
		"air": "un radiateur traversé par le vent. Simple et léger.",
		"water": "l'air est refroidi par de l'eau : plus petit et plus régulier, mais plus lourd et plus cher."},
	"scType": {
		"roots": "deux rotors poussent l'air. Le plus simple, il le chauffe beaucoup.",
		"screw": "deux vis compriment l'air entre elles : il chauffe moins.",
		"centri": "une roue à ailettes, comme celle d'un turbo, mais entraînée par le moteur."},
	"manifold": {
		"cast": "bon marché et solide, mais les gaz y passent moins bien.",
		"tub": "des tubes d'acier de même longueur : les gaz sortent mieux.",
		"race": "les tubes les plus libres : le plus de puissance, et le plus cher."},
	"cat": {
		"none": "les gaz sortent sans être nettoyés.",
		"tri": "nettoie les trois principaux polluants à la fois.",
		"gpf": "retient aussi les particules, la suie très fine.",
		"sport": "nettoie un peu moins, mais freine moins les gaz."},
	"muffler": {
		"free": "presque rien pour retenir le bruit : puissant et très bruyant.",
		"sport": "un son présent, un peu de puissance en plus.",
		"std": "le compromis habituel.",
		"comf": "le plus discret, il freine un peu les gaz.",
		"valve": "des volets s'ouvrent à haut régime : discret en ville, sonore à fond."},
	"lights": {
		"acet": "une flamme de gaz : on voit très peu.",
		"elec": "une ampoule, alimentée par la voiture.",
		"rond": "les phares sont pris dans les ailes.",
		"escam": "cachés dans la carrosserie, ils se lèvent pour éclairer.",
		"halo": "des ampoules au gaz halogène, plus lumineuses.",
		"xenon": "un arc électrique dans un gaz : lumière blanche et puissante.",
		"led": "de petites lampes électroniques : puissantes, elles consomment peu.",
		"laser": "le faisceau va très loin et se découpe tout seul pour ne pas éblouir."},
	"enginePos": {
		"FT": "devant, en travers : il laisse beaucoup de place aux passagers.",
		"FL": "devant, dans le sens de la marche : il accepte de longs moteurs.",
		"MR": "derrière les sièges, devant les roues arrière : très agile, mais peu de place.",
		"RR": "tout au fond, derrière les roues arrière : les roues arrière accrochent bien au démarrage, mais l'arrière est lourd en virage."},
	"chassis": {
		"ladder": "deux longues poutres reliées par des barreaux, la carrosserie posée dessus. Solide et lourd.",
		"steel": "la carrosserie est elle-même le squelette (monocoque) : plus légère et plus rigide.",
		"alu": "comme la monocoque acier, en aluminium : plus légère et plus chère.",
		"tube": "une cage de tubes soudés : légère et rigide, longue à fabriquer.",
		"carbon": "une coque en fibre de carbone : la plus légère et la plus rigide, hors de prix."},
	"panels": {
		"steel": "bon marché et facile à réparer, mais lourd.",
		"alu": "plus léger, plus cher.",
		"grp": "de la fibre de verre dans de la résine : léger, il ne rouille pas.",
		"carbon": "le plus léger, et de loin le plus cher."},
	"wing": {
		"none": "rien : l'air glisse mieux.",
		"lip": "une petite lèvre au bord du coffre : un peu d'appui, presque pas de frein.",
		"wing": "une aile dressée au-dessus du coffre : beaucoup d'appui, mais elle freine la voiture."},
	"gearbox": {
		"man": "le conducteur change les vitesses lui-même. Légère et bon marché.",
		"auto": "les vitesses changent toutes seules ; une pièce remplie d'huile, le convertisseur, remplace l'embrayage.",
		"amt": "une boîte manuelle dont un robot actionne l'embrayage et le levier.",
		"cvt": "une courroie entre deux poulies qui s'écartent : pas de vitesses, un réglage continu.",
		"dct": "la vitesse suivante est déjà prête sur un second embrayage : le passage est presque instantané.",
		"seq": "une boîte de course : les vitesses passent dans l'ordre, très vite et sans douceur."},
	"drive": {
		"fwd": "le moteur entraîne les roues avant : simple, léger, sûr.",
		"rwd": "le moteur entraîne les roues arrière : l'avant ne fait que diriger, mieux pour beaucoup de puissance.",
		"awd": "le moteur entraîne les quatre roues : la voiture accroche partout, mais elle est plus lourde et consomme plus."},
	"diff": {
		"open": "simple ; si une roue patine, l'autre ne pousse plus.",
		"lsd": "si une roue patine, une part de la force passe à l'autre.",
		"active": "l'électronique choisit à chaque instant la force de chaque roue."},
	"susp": {
		"leaf": "des lames d'acier empilées qui plient.",
		"rigid": "les deux roues sont sur la même barre : une bosse sous l'une secoue l'autre. Solide.",
		"mac": "un seul bras en bas, l'amortisseur tient le haut : simple, petit, bon marché. Le plus courant.",
		"dw": "deux bras par roue, l'un au-dessus de l'autre : la roue reste bien à plat sur la route.",
		"multi": "plusieurs petits bras par roue : confortable et précis à la fois, plus cher.",
		"push": "une tige pousse un ressort caché dans la caisse, comme en course : très précis, peu confortable.",
		"hydro": "un gaz et de l'huile remplacent les ressorts : très confortable.",
		"air": "des coussins d'air réglés par l'électronique : confortable, la hauteur se règle.",
		"magneto": "l'huile des amortisseurs durcit sous l'effet d'un aimant.",
		"dedion": "une barre relie les roues, mais le pont, lourd, est fixé à la caisse : plus légère qu'un essieu rigide.",
		"torsion": "une traverse qui se tord relie les deux roues : simple, petit, bon marché.",
		"semi": "un bras en biais tient chaque roue : elles bougent séparément."},
	"compound": {
		"eco": "roule facilement et consomme moins, mais accroche moins.",
		"road": "le compromis habituel.",
		"sport": "accroche mieux, s'use plus vite.",
		"semi": "presque un pneu de course : accroche très fort sur le sec, peu sur le mouillé.",
		"at": "gros dessins pour la terre et les chemins, moins bon sur la route."},
	"rimType": {
		"steel": "en acier : lourdes et bon marché.",
		"alloy": "en aluminium coulé : plus légères.",
		"forged": "en aluminium pressé à chaud : les plus légères et les plus solides, chères."},
	"brake": {
		"drum": "des patins poussent dans un cylindre fermé : bon marché, mais ils chauffent et freinent alors moins.",
		"disc": "des plaquettes pincent un disque à l'air libre : il refroidit mieux.",
		"vent": "le disque est creux, l'air passe dedans : il tient les freinages répétés.",
		"ccm": "très léger, il ne faiblit jamais à chaud. Très cher."},
	"passive": {
		"min": "presque rien pour protéger les passagers.",
		"std": "des ceintures, et un avant qui s'écrase à la place des passagers.",
		"adv": "des coussins gonflables en plus, et une carrosserie étudiée par des essais de choc."},
	"steering": {
		"mech": "sans aide : légère et directe, mais dure à l'arrêt.",
		"hyd": "une pompe à huile aide à tourner le volant ; le moteur l'entraîne sans arrêt.",
		"elec": "un petit moteur électrique aide à tourner, seulement quand il le faut : la voiture consomme moins."},
	"trim": {
		"race": "presque rien : on a tout enlevé pour gagner du poids.",
		"basic": "le strict nécessaire, bon marché.",
		"std": "l'équipement habituel.",
		"prem": "de belles matières, mieux isolé du bruit.",
		"lux": "ce qui se fait de mieux, lourd et cher."}}
const MEMES := {"suspF": "susp", "suspR": "susp", "brakeF": "brake", "brakeR": "brake"}


## Aide complète d'un réglage : l'explication du mot, puis l'aide d'origine.
static func aide(it: Dictionary) -> String:
	return (str(REGLAGES.get(str(it.get("k", "")), "")) + " " + str(it.get("hint", ""))).strip_edges()


## Ce que veut dire ce choix, ou "".
static func choix(k: String, v: Variant) -> String:
	return str((CHOIX.get(str(MEMES.get(k, k)), {}) as Dictionary).get(str(v), ""))


## Ce que débloque une technologie, expliqué ; "" si rien n'est à expliquer. Un même choix n'est dit qu'une fois (trains avant et arrière).
static func debloque(u: Array) -> String:
	var l: Array[String] = []
	for x: Array in u:
		var d := choix(str(x[0]), x[1]) if not x[1] is bool else str(REGLAGES.get(str(x[0]), ""))
		if d != "" and not l.has(OutilsBE.majuscule(d)):
			l.append(OutilsBE.majuscule(d))
	return " ".join(l)
