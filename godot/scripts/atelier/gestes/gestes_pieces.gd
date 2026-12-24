class_name GestesPieces
extends GestesTravail
## Gestes des autres pièces (portage de js/46-meca-gestes.js : SPECS + buildGeneric, buildPlugsBelt) :
##   pièces à fixations (filtre à air, batterie, alternateur, démarreur, injecteurs, sonde lambda, ampoules, balais
##   d'essuie-glace, filtre d'habitacle) : chaque fixation se dévisse (0,9 s) et part dans le bac magnétique ; la dernière
##   retirée libère la pièce (sinon « Déposer », 0,7 s) ; la pièce usée est posée au sol près de la voiture ; la neuve se
##   monte (0,8 s) ; les fixations se revissent.
##   pièces sous un couvercle (kit de distribution sous son carter, embrayage derrière la boîte de vitesses) : fixations,
##   couvercle déposé (0,6 s), pièce, couvercle reposé, fixations.
##   bougies : par cylindre, les étapes de js/46 (connecteur, bobine crayon, bougie, écartement des électrodes, couple) ;
##   bougies de préchauffage pour un diesel (cosse, bougie, couple).
##   courroie d'accessoires : repérer le passage, détendre et goupiller le tendeur, sortir la courroie, contrôler les
##   galets, passer la neuve, relâcher le tendeur, vérifier les gorges.
## Une pièce est déposée (atelier.demonter) quand tous ses exemplaires sont sortis, posée (atelier.monter) quand tous
## sont neufs. Note (js/46 MWG.malus) : une vis, un clip ou une cosse oubliés dans le bac −1 (au plus −3).
## Repère : celui de la carrosserie (+X à gauche, +Z vers l'avant), ancres du lot 1 (airbox, battery, alternator…) ;
## l'embrayage est sous le plancher de la baie (ancre « bellhousing ») : il se voit pont levé, par en dessous.

const BAC_NOMS := {"vis": "vis", "clip": "clip(s)", "cosse": "cosse(s) de bougie", "bouchon": "bouchon(s)"}

## Pièces génériques : ancre, décalage, maillage (kind), fixations (décalages), libellés et durées de js/46 SPECS.
const SPECS := {
	"filtre_air": {"kind": "air", "ancre": "airbox", "dec": Vector3(0, 0.07, 0), "fix": [Vector3(-0.13, 0.03, -0.09), Vector3(0.13, 0.03, -0.09), Vector3(-0.13, 0.03, 0.09), Vector3(0.13, 0.03, 0.09)],
		"fix_outil": "tournevis", "fix_nom": "Clip du couvercle", "fix_lab": "Déclipser le couvercle", "fix_re": "Reclipser le couvercle", "bac": "clip",
		"dep_lab": "Sortir le filtre à air", "pose_lab": "Poser le filtre à air neuf"},
	"batterie": {"kind": "bat", "ancre": "battery", "dec": Vector3(0, -0.1, 0), "fix": [Vector3(0.08, 0.115, -0.04), Vector3(-0.08, 0.115, -0.04), Vector3(0.125, 0.0, 0.0)],
		"fix_nom": "Cosse ou bride de batterie", "fix_lab": "Desserrer la cosse / la bride", "fix_re": "Resserrer la cosse / la bride",
		"dep_lab": "Sortir la batterie", "pose_lab": "Poser la batterie neuve", "rayon": 0.12},
	"alternateur": {"kind": "alt", "ancre": "alternator", "fix": [Vector3(0.0, 0.07, 0.045), Vector3(0.0, 0.07, -0.045), Vector3(0.0, -0.06, 0.0)],
		"fix_nom": "Fixation de l'alternateur", "dep_lab": "Déposer l'alternateur", "pose_lab": "Monter l'alternateur neuf", "rayon": 0.1},
	"demarreur": {"kind": "start", "ancre": "starter", "fix": [Vector3(0.0, 0.05, 0.05), Vector3(0.0, 0.05, -0.05), Vector3(0.0, -0.04, 0.05)],
		"fix_nom": "Fixation du démarreur", "dep_lab": "Déposer le démarreur", "pose_lab": "Monter le démarreur neuf", "rayon": 0.1},
	"injecteurs": {"kind": "rail", "ancre": "inj", "fix": [Vector3(0.12, 0.02, 0.0), Vector3(-0.12, 0.02, 0.0)],
		"fix_nom": "Fixation de la rampe", "dep_lab": "Sortir la rampe et les injecteurs", "pose_lab": "Monter les injecteurs neufs", "rayon": 0.12},
	"courroie_dist": {"kind": "timing", "ancre": "timing", "fix": [Vector3(0.02, 0.09, 0.07), Vector3(0.02, 0.09, -0.07), Vector3(0.02, -0.09, 0.07), Vector3(0.02, -0.09, -0.07)],
		"fix_nom": "Vis du carter de distribution", "cover": {"nom": "Carter de distribution", "taille": Vector3(0.03, 0.24, 0.2)},
		"dep_lab": "Déposer la courroie, le galet et la pompe", "pose_lab": "Poser le kit de distribution neuf", "pose_hold": 0.8, "rayon": 0.12},
	"embrayage": {"kind": "clutch", "ancre": "bellhousing", "fix": [Vector3(0.0, -0.115, 0.12), Vector3(0.1, -0.115, 0.12), Vector3(0.0, -0.115, -0.12), Vector3(0.1, -0.115, -0.12), Vector3(-0.1, -0.115, 0.0)],
		"fix_nom": "Câbles, support, cardan et vis de cloche de la boîte", "fix_lab": "Déposer ou dévisser", "cover": {"nom": "Boîte de vitesses", "taille": Vector3(0.3, 0.22, 0.34)},
		"dep_lab": "Déposer l'embrayage", "pose_lab": "Poser l'embrayage neuf (centrage)", "rayon": 0.16},
	"sonde_lambda": {"kind": "chassis", "ancre": "", "fix": [Vector3(0.0, 0.07, 0.0)], "fix_outil": "pinces", "fix_nom": "Connecteur de la sonde",
		"fix_lab": "Débrancher le connecteur", "fix_re": "Rebrancher le connecteur", "dep_outil": "cliquet",
		"dep_lab": "Dévisser la sonde lambda", "pose_lab": "Visser la sonde neuve", "rayon": 0.06},
	"ampoules": {"kind": "bulb", "ancre": "headL", "dec": Vector3(0, 0, -0.1), "fix": [Vector3(0.05, 0.06, -0.03), Vector3(-0.05, 0.06, -0.03)], "fix_outil": "tournevis",
		"fix_nom": "Clip du cache de phare", "fix_lab": "Déclipser le cache", "fix_re": "Reclipser le cache", "bac": "clip",
		"dep_lab": "Sortir l'ampoule grillée", "pose_lab": "Monter l'ampoule neuve", "rayon": 0.1},
	"essuie": {"kind": "wiper", "ancre": "wiperD", "dec": Vector3(0, 0.02, 0), "fix": [Vector3(0.0, 0.03, 0.0)], "fix_outil": "main", "fix_nom": "Bras d'essuie-glace",
		"fix_lab": "Relever le bras", "fix_re": "Rabaisser le bras", "dep_lab": "Déclipser et sortir le balai", "pose_lab": "Clipser le balai neuf", "rayon": 0.2},
	"filtre_hab": {"kind": "cab", "ancre": "cabin", "boite_a_gants": true, "fix": [Vector3(0.15, 0.0, -0.09), Vector3(-0.15, 0.0, -0.09)], "fix_outil": "main",
		"fix_nom": "Butée de la trappe de la boîte à gants", "fix_lab": "Libérer la butée : la trappe s'abaisse", "fix_re": "Remettre la butée : la trappe se referme",
		"dep_lab": "Sortir le filtre d'habitacle", "pose_lab": "Poser le filtre d'habitacle neuf", "rayon": 0.12},
	# ── circuits ──
	"liquide_frein": {"kind": "fluid", "ancre": "brakeFluid", "fix": [Vector3(0.0, 0.02, 0.0)], "fix_nom": "Bouchon du bocal", "dep_lab": "Aspirer l'ancien liquide", "pose_lab": "Remplir de liquide neuf et purger", "fix_outil": "main", "fix_lab": "Dévisser le bouchon du bocal", "fix_re": "Revisser le bouchon", "dep_outil": "seringue", "bac": "bouchon", "recipient": true, "pose_hold": 1.8, "rayon": 0.09},
	"thermostat": {"kind": "thermo", "ancre": "thermo", "fix": [Vector3(0.045, 0.0, 0.0), Vector3(-0.03, 0.0, 0.035), Vector3(-0.03, 0.0, -0.035)], "fix_nom": "Vis du boîtier de thermostat", "dep_lab": "Déposer le boîtier et le thermostat", "pose_lab": "Monter le thermostat neuf et son joint"},
	"pompe_eau": {"kind": "pump", "ancre": "wpump", "fix": [Vector3(0.06, 0.04, 0.04), Vector3(0.06, 0.04, -0.04), Vector3(0.06, -0.04, 0.04), Vector3(0.06, -0.04, -0.04)], "fix_nom": "Vis de la pompe à eau", "dep_lab": "Déposer la pompe à eau", "pose_lab": "Monter la pompe à eau neuve", "rayon": 0.12},
	"radiateur": {"kind": "radiator", "ancre": "radTop", "fix": [Vector3(0.07, 0.07, 0.0), Vector3(-0.07, 0.07, 0.0)], "fix_nom": "Collier de durite du radiateur", "dep_lab": "Déposer le radiateur", "pose_lab": "Monter le radiateur neuf", "rayon": 0.2, "fix_outil": "pinces", "fix_lab": "Desserrer le collier", "fix_re": "Resserrer le collier", "dep_outil": "pinces"},
	"durite": {"kind": "hose", "ancre": "coolHose", "fix": [Vector3(0.09, 0.02, 0.0), Vector3(-0.09, 0.02, 0.0)], "fix_nom": "Collier de durite", "dep_lab": "Retirer la durite fendue", "pose_lab": "Monter la durite neuve", "fix_outil": "pinces", "fix_lab": "Desserrer le collier", "fix_re": "Resserrer le collier", "dep_outil": "pinces"},
	"ventilateur": {"kind": "fan", "ancre": "fan", "fix": [Vector3(0.15, 0.1, 0.0), Vector3(-0.15, 0.1, 0.0)], "fix_nom": "Vis du motoventilateur", "dep_lab": "Déposer le motoventilateur", "pose_lab": "Monter le motoventilateur neuf", "rayon": 0.18},
	"sonde_temp": {"kind": "sensor", "ancre": "ect", "fix": [Vector3(0.0, 0.05, 0.0)], "fix_nom": "Connecteur de la sonde de température", "dep_lab": "Dévisser la sonde de température", "pose_lab": "Visser la sonde neuve", "rayon": 0.08, "fix_outil": "pinces", "fix_lab": "Débrancher le connecteur", "fix_re": "Rebrancher le connecteur", "dep_outil": "cliquet"},
	# ── moteur ──
	"bobines": {"kind": "coil", "ancre": "coils", "fix": [Vector3(0.03, 0.03, 0.0), Vector3(-0.03, 0.03, 0.0)], "fix_nom": "Vis de la bobine", "dep_lab": "Déposer les bobines usées", "pose_lab": "Monter les bobines neuves"},
	"vanne_egr": {"kind": "egr", "ancre": "egr", "fix": [Vector3(0.045, 0.0, 0.02), Vector3(-0.045, 0.0, 0.02)], "fix_nom": "Vis de la vanne EGR", "dep_lab": "Déposer la vanne EGR encrassée", "pose_lab": "Monter la vanne EGR neuve"},
	"turbo": {"kind": "turbo", "ancre": "turbo", "fix": [Vector3(0.06, 0.05, 0.0), Vector3(-0.05, 0.05, 0.04), Vector3(-0.05, 0.05, -0.04)], "fix_nom": "Écrou du turbo", "dep_lab": "Déposer le turbocompresseur", "pose_lab": "Monter le turbo neuf", "rayon": 0.13},
	"filtre_gazole": {"kind": "fuelf", "ancre": "fuelFilter", "fix": [], "fix_nom": "Filtre à gazole", "dep_lab": "Dévisser le filtre à gazole usé", "pose_lab": "Visser le filtre à gazole neuf", "dep_outil": "cle_filtre"},
	"joint_culasse": {"kind": "gasket", "ancre": "valveCover", "fix": [Vector3(0.13, 0.03, 0.06), Vector3(0.0, 0.03, 0.065), Vector3(-0.13, 0.03, 0.06), Vector3(0.13, 0.03, -0.06), Vector3(0.0, 0.03, -0.065), Vector3(-0.13, 0.03, -0.06)], "fix_nom": "Vis de culasse", "dep_lab": "Déposer la culasse et son joint percé", "pose_lab": "Poser la culasse avec un joint neuf", "fix_lab": "Desserrer la vis de culasse", "fix_re": "Resserrer la vis de culasse (au couple)", "cover": {"nom": "Couvre-culasse", "taille": Vector3(0.32, 0.05, 0.16)}, "dep_hold": 1.6, "pose_hold": 1.6, "rayon": 0.15},
	"joint_cc": {"kind": "gasket", "ancre": "valveCover", "fix": [Vector3(0.13, 0.03, 0.05), Vector3(-0.13, 0.03, 0.05), Vector3(0.13, 0.03, -0.05), Vector3(-0.13, 0.03, -0.05)], "fix_nom": "Vis du cache-culbuteurs", "dep_lab": "Déposer le cache-culbuteurs et son joint", "pose_lab": "Poser le joint neuf et refermer", "cover": {"nom": "Couvre-culasse", "taille": Vector3(0.32, 0.05, 0.16)}, "rayon": 0.12},
	"capteur_pmh": {"kind": "sensor", "ancre": "ckp", "fix": [Vector3(0.0, 0.05, 0.0)], "fix_nom": "Connecteur du capteur de vilebrequin", "dep_lab": "Dévisser le capteur de vilebrequin", "pose_lab": "Visser le capteur neuf", "rayon": 0.08, "fix_outil": "pinces", "fix_lab": "Débrancher le connecteur", "fix_re": "Rebrancher le connecteur", "dep_outil": "cliquet"},
	"capteur_arbre": {"kind": "sensor", "ancre": "cmp", "fix": [Vector3(0.0, 0.05, 0.0)], "fix_nom": "Connecteur du capteur d'arbre à cames", "dep_lab": "Dévisser le capteur d'arbre à cames", "pose_lab": "Visser le capteur neuf", "rayon": 0.08, "fix_outil": "pinces", "fix_lab": "Débrancher le connecteur", "fix_re": "Rebrancher le connecteur", "dep_outil": "cliquet"},
	"debitmetre": {"kind": "sensor", "ancre": "maf", "fix": [Vector3(0.03, 0.02, 0.0), Vector3(-0.03, 0.02, 0.0)], "fix_nom": "Vis du débitmètre", "dep_lab": "Sortir le débitmètre d'air", "pose_lab": "Monter le débitmètre neuf", "fix_outil": "tournevis", "fix_lab": "Dévisser les vis", "fix_re": "Revisser les vis", "rayon": 0.09},
	"joint_spi": {"kind": "gasket_r", "ancre": "pulley", "fix": [Vector3(0.03, 0.04, 0.0), Vector3(0.03, -0.025, 0.035), Vector3(0.03, -0.025, -0.035)], "fix_nom": "Boulon de poulie", "dep_lab": "Extraire l'ancien joint spi", "pose_lab": "Monter le joint spi neuf", "dep_outil": "pinces"},
	# ── échappement et réservoir (vraies pièces du châssis) ──
	"catalyseur": {"kind": "chassis", "ancre": "", "fix": [Vector3(0.0, 0.045, 0.166), Vector3(-0.03915, -0.0225, 0.166), Vector3(0.03915, -0.0225, 0.166)], "fix_nom": "Bride d'échappement", "dep_lab": "Déposer le catalyseur", "pose_lab": "Monter le catalyseur neuf", "rayon": 0.09},
	"fap": {"kind": "chassis", "ancre": "", "fix": [Vector3(0.0, 0.07, 0.206), Vector3(-0.0609, -0.035, 0.206), Vector3(0.0609, -0.035, 0.206)], "fix_nom": "Bride d'échappement", "dep_lab": "Déposer le filtre à particules", "pose_lab": "Monter le filtre à particules neuf"},
	"pompe_carburant": {"kind": "chassis", "ancre": "", "fix": [Vector3(0.06, -0.02, 0.06), Vector3(-0.06, -0.02, 0.06), Vector3(0.06, -0.02, -0.06), Vector3(-0.06, -0.02, -0.06)], "fix_nom": "Vis de la bride de pompe", "dep_lab": "Déposer la pompe à carburant", "pose_lab": "Monter la pompe neuve", "rayon": 0.08},
	# ── boîte de vitesses, par en dessous ──
	"huile_boite": {"kind": "gboil", "ancre": "gbVidange", "fix": [Vector3(0.1, 0.03, 0.1), Vector3(0.0, -0.02, 0.0)], "fix_nom": "Bouchon de remplissage et de vidange de la boîte", "dep_lab": "Laisser couler l'huile usagée", "pose_lab": "Remplir d'huile neuve par l'orifice de remplissage, jusqu'au débord", "fix_lab": "Dévisser le bouchon", "fix_re": "Revisser le bouchon", "bac": "bouchon", "recipient": true, "pose_hold": 1.8, "rayon": 0.07},
	"filtre_boite": {"kind": "gbfilt", "ancre": "gbVidange", "fix": [Vector3(-0.1, -0.03, 0.09), Vector3(-0.1, -0.03, -0.09), Vector3(0.0, -0.03, 0.09), Vector3(0.0, -0.03, -0.09), Vector3(0.1, -0.03, 0.09), Vector3(0.1, -0.03, -0.09)], "fix_nom": "Vis du carter-pan de la boîte", "dep_lab": "Sortir le filtre et son joint", "pose_lab": "Poser le filtre et le joint neufs", "cover": {"nom": "Carter-pan de la boîte", "taille": Vector3(0.26, 0.03, 0.22)}},
	"support_boite": {"kind": "gbmount", "ancre": "gbSupport", "fix": [Vector3(0.05, -0.045, 0.03), Vector3(-0.05, -0.045, 0.03), Vector3(0.0, -0.045, -0.03)], "fix_nom": "Vis du support de boîte", "dep_lab": "Déposer le support de boîte", "pose_lab": "Monter le support neuf", "rayon": 0.09},
	"cables_boite": {"kind": "gbcable", "ancre": "gbCables", "fix": [Vector3(0.06, -0.02, 0.0), Vector3(-0.06, -0.02, 0.0)], "fix_nom": "Rotule ou support de câble de boîte", "dep_lab": "Sortir les câbles de commande", "pose_lab": "Passer et clipser les câbles neufs", "fix_outil": "pinces", "fix_lab": "Déclipser", "fix_re": "Reclipser", "dep_outil": "main", "rayon": 0.08},
	"joint_spi_boite": {"kind": "gasket_r", "ancre": "gbJoint", "fix": [Vector3(0.04, -0.04, 0.02), Vector3(-0.04, -0.04, 0.02)], "fix_nom": "Vis de bride du cardan", "dep_lab": "Extraire le joint spi usé", "pose_lab": "Monter le joint spi neuf", "dep_outil": "pinces", "rayon": 0.08},
	"soufflet_cardan": {"kind": "gbboot", "ancre": "gbSortie", "fix": [Vector3(0.05, -0.04, 0.0), Vector3(-0.05, -0.04, 0.0)], "fix_nom": "Collier du soufflet", "dep_lab": "Déposer le soufflet fendu", "pose_lab": "Monter le soufflet neuf et le regraisser", "rayon": 0.09, "fix_outil": "pinces", "fix_lab": "Desserrer le collier", "fix_re": "Resserrer le collier", "dep_outil": "pinces"},
	"volant_bimasse": {"kind": "clutch", "ancre": "bellhousing", "fix": [Vector3(0.0, -0.1, 0.12), Vector3(0.0, -0.1, -0.12), Vector3(0.05, -0.13, 0.05), Vector3(0.05, -0.13, -0.05)], "fix_nom": "Vis du volant moteur", "dep_lab": "Déposer le volant moteur bimasse", "pose_lab": "Monter le volant neuf", "dep_hold": 1.5, "pose_hold": 1.5, "rayon": 0.14},
}

## Pièces du compartiment moteur (CompartimentMoteur) que celles des gestes remplacent, quand elles n'ont pas le même nom.
const ORIGINE := {"bobines": ["bougies"], "joint_culasse": ["joint_cc", "bougies", "injecteurs"], "joint_spi": [], "volant_bimasse": [], "liquide_frein": [], "batterie": ["batterie", "batterie_cables"]}
## Pièces que les gestes montrent telles qu'elles sont dans le compartiment détaillé, dès qu'il est calculé.
const VRAIES := ["batterie", "alternateur", "demarreur", "turbo", "vanne_egr", "thermostat", "pompe_eau", "filtre_gazole", "debitmetre"]

## Bougies d'allumage (js/46 PLUG_E) et de préchauffage (PLUG_D) : étapes par cylindre.
const BOUGIES_E := [
	{"lab": "Débrancher le connecteur de la bobine", "hold": 0.5, "ph": "dep"},
	{"lab": "Dévisser la vis de la bobine et extraire la bobine crayon", "hold": 1.2, "ph": "dep", "bac": 1},
	{"lab": "Dévisser la bougie usée (douille à bougie et rallonge)", "hold": 1.3, "ph": "dep", "sortie": true},
	{"lab": "Visser la bougie neuve et la serrer au couple (25 N·m)", "hold": 1.6, "ph": "pose", "neuve": true, "ecart": true},
	{"lab": "Remettre la bobine et revisser sa vis", "hold": 1.0, "ph": "pose", "bac": -1},
	{"lab": "Rebrancher le connecteur (clic)", "hold": 0.4, "ph": "pose"},
]
const BOUGIES_D := [
	{"lab": "Dévisser l'écrou de la cosse et retirer la cosse d'alimentation", "hold": 1.0, "ph": "dep", "bac": 1, "bk": "cosse"},
	{"lab": "Dévisser la bougie de préchauffage (doucement : elle casse facilement)", "hold": 1.7, "ph": "dep", "sortie": true},
	{"lab": "Visser la bougie de préchauffage neuve et la serrer au couple (15 N·m)", "hold": 1.6, "ph": "pose", "neuve": true},
	{"lab": "Remettre la cosse et revisser son écrou", "hold": 1.0, "ph": "pose", "bac": -1, "bk": "cosse"},
]

var e := {}
var _v := {}            ## visuels par pièce : {base, usee, neuve, fix: [], cover}
var _bougies: Array = []
var _courroie := {}
var _portiere: PortierePassager   ## travail dans l'habitacle : filtre derrière la boîte à gants
var _au_sol := 0        ## nombre de pièces usées posées au sol (rangée près de la voiture)


static func pieces_prises() -> Array:
	return SPECS.keys() + ["bougies", "courroie_acc"]


func _init() -> void:
	e = {"phase": "aucun", "s": {}, "bp": {}, "cr": {}, "sk": {}, "bac": {}, "pdoor": false}


# ═══════════ Ce que l'atelier appelle ═══════════

func commencer() -> void:
	name = "GestesPieces_" + str(ordre.id)
	e.phase = "travail"
	completer()


## Pièces à changer pas encore montrées : au début du travail, puis chaque fois que la panne en révèle une.
func completer() -> void:
	for id: String in SPECS:
		if _concerne(id) and not _v.has(id):
			_construire(id)
	if _v.has("filtre_hab") and _portiere == null:
		_construire_portiere()
	if _concerne("bougies") and _bougies.is_empty():
		_construire_bougies()
	if _concerne("courroie_acc") and _courroie.is_empty():
		_construire_courroie()
	if _baladeuse == null and _v.keys().any(func(id: String) -> bool: return str(Catalogues.piece(id).zone) == "dessous"):
		_construire_baladeuse()
		_construire_protection()
	# les pièces d'origine du compartiment moteur s'effacent : celles des gestes les remplacent (la boîte reste jusqu'à sa dépose)
	for id: String in _v.keys() + (["bougies"] if not _bougies.is_empty() else []) + (["courroie_acc"] if not _courroie.is_empty() else []):
		if id != "embrayage":
			for q: String in ORIGINE.get(id, [id]):
				voiture.carrosserie.montrer_piece_baie(q, false)
	_visuels()


func prend(id: String) -> bool:
	return not demande(id) or _concerne(id)


func arreter() -> void:
	e.phase = "aucun"
	atelier.jeu.interactions.retirer_par_nom("pieces:%s:" % ordre.id)
	if voiture and is_instance_valid(voiture):
		if is_instance_valid(_portiere):
			_portiere.liberer()
		voiture.carrosserie.reunir_baie()
		voiture.carrosserie.reunir_chassis()
	for id: String in _v:
		var v: Dictionary = _v[id]
		for n: Variant in [v.base, v.usee, v.get("cover")]:
			if n != null and is_instance_valid(n):
				(n as Node).queue_free()
	for u: Dictionary in _bougies:
		if is_instance_valid(u.base):
			(u.base as Node).queue_free()
		if is_instance_valid(u.usee):
			(u.usee as Node).queue_free()
	if _baladeuse and is_instance_valid(_baladeuse):
		_baladeuse.queue_free()
	if _protection and is_instance_valid(_protection):
		_protection.queue_free()
	for k: String in ["courroie", "tendeur", "usee"]:
		if _courroie.get(k) != null and is_instance_valid(_courroie[k]):
			(_courroie[k] as Node).queue_free()
	queue_free()


func manque() -> String:
	for id: String in SPECS:
		if not _concerne(id):
			continue
		var s: Dictionary = _etat(id)
		var sp: Dictionary = SPECS[id]
		var nom := _nom_piece(id)
		var r := atelier.acces(ordre, id)
		if _voulu(id) and int(s.x) == 0:
			if r != "":
				return "%s : %s" % [nom, r]
			if (s.f as Array).has(1):
				return "%s : %s." % [nom, str(sp.get("fix_lab", "Dévisser")).to_lower() if sp.has("fix_lab") else "dévissez les fixations"]
			if sp.has("cover") and int(s.cv) == 1:
				return "%s : déposez %s." % [nom, str(sp.cover.nom).to_lower()]
			return "%s : %s." % [nom, str(sp.dep_lab).to_lower()]
		if int(s.x) == 1:
			return "%s : %s." % [nom, str(sp.pose_lab).to_lower()]
		if sp.has("cover") and int(s.cv) == 0:
			return "%s : reposez %s." % [nom, str(sp.cover.nom).to_lower()]
		if (s.f as Array).has(0):
			return "%s : %s." % [nom, str(sp.get("fix_re", "revissez les fixations")).to_lower()]
	if _concerne("bougies"):
		var pas := _pas_bougies()
		for i in (e.bp.st as Array).size():
			var k := int(e.bp.st[i])
			if k < pas.size() and (_voulu("bougies") or k > 0):
				return "Bougie %d/%d : %s." % [i + 1, (e.bp.st as Array).size(), str(pas[k].lab).to_lower()]
	if _concerne("courroie_acc"):
		var k := int(e.cr.k)
		if k < 7 and (_voulu("courroie_acc") or k > 0):
			return "Courroie d'accessoires : %s." % _texte_courroie(k).to_lower()
	if e.pdoor:
		return "Refermez la portière passager."
	return ""


func suivant() -> Array[String]:
	for id: String in SPECS:
		if not _concerne(id):
			continue
		var s: Dictionary = _etat(id)
		var sp: Dictionary = SPECS[id]
		var cache := sp.has("cover")
		var a_faire := _voulu(id) and int(s.x) != 2
		if not (a_faire or int(s.x) == 1 or (cache and int(s.cv) == 0) or (s.f as Array).has(0)):
			continue
		var l := _acces(id)
		if a_faire and int(s.x) == 0:
			for i in (s.f as Array).size():
				if int(s.f[i]) == 1:
					l.append("fix:%s:%d" % [id, i])
			if cache and int(s.cv) == 1:
				l.append("cv:" + id)
			l.append("piece:" + id)
		elif int(s.x) == 1:
			l.append("piece:" + id)
		else:
			if cache and int(s.cv) == 0:
				l.append("cv:" + id)
			for i in (s.f as Array).size():
				if int(s.f[i]) == 0:
					l.append("fix:%s:%d" % [id, i])
		return l
	if _concerne("bougies"):
		var fin := _pas_bougies().size()
		# le cylindre le moins avancé d'abord : le jeu usé sort en entier avant la première bougie neuve
		var cyl := range((e.bp.st as Array).size()).filter(func(i: int) -> bool: return int(e.bp.st[i]) < fin and (_voulu("bougies") or int(e.bp.st[i]) > 0))
		cyl.sort_custom(func(a: int, b: int) -> bool: return int(e.bp.st[a]) * 100 + a < int(e.bp.st[b]) * 100 + b)
		if not cyl.is_empty():
			var l := _acces("bougies")
			for i: int in cyl:
				l.append("bougie:%d" % i)
			return l
	if _concerne("courroie_acc") and int(e.cr.k) < 7 and (_voulu("courroie_acc") or int(e.cr.k) > 0):
		var l := _acces("courroie_acc")
		l.append("courroie:")
		return l
	if e.pdoor:
		return ["portiere"]
	if not e.sk.is_empty() and (int(e.sk.on) == 0 or (e.sk.f as Array).has(0)):
		return ["@lever", "protection_vis"] if int(e.sk.on) == 1 else ["@lever", "protection"]
	return []


## Capot ou pont à ouvrir d'abord pour atteindre cette pièce.
func _acces(id: String) -> Array[String]:
	match str(Catalogues.piece(id).zone):
		"capot":
			return ["@baisser", "@ouvrir"]
		"cabine":
			if id == "filtre_hab" and not e.pdoor:
				return ["portiere"]
			return []
	return ["@lever"]


func blocage() -> Array:
	var l := []
	if e.pdoor:
		l.append("la portière passager est ouverte")
	for id: String in SPECS:
		if not e.s.has(id):
			continue
		var s: Dictionary = e.s[id]
		if int(s.x) == 1 or (s.f as Array).has(0) or int(s.get("cv", 1)) == 0:
			l.append("%s : pièce ou fixations à remonter" % _nom_piece(id).to_lower())
	if not e.sk.is_empty() and (int(e.sk.on) == 0 or (e.sk.f as Array).has(0)):
		l.append("remontez la protection sous le moteur et ses quatre vis")
	if not e.bp.is_empty():
		var fin := _pas_bougies().size()
		if (e.bp.st as Array).any(func(x: int) -> bool: return x > 0 and x < fin):
			l.append("remontez toutes les bougies, bobines et connecteurs")
	if not e.cr.is_empty() and int(e.cr.k) > 0 and int(e.cr.k) < 7:
		l.append("remontez et tendez la courroie d'accessoires")
	return l


func raison_baisser() -> String:
	if not e.sk.is_empty() and (int(e.sk.on) == 0 or (e.sk.f as Array).has(0)):
		return "Remontez la protection sous le moteur et ses quatre vis avant de baisser le pont."
	if e.s.has("embrayage"):
		var s: Dictionary = e.s.embrayage
		if int(s.cv) == 0 or int(s.x) == 1:
			return "La boîte de vitesses est déposée : remontez-la avant de baisser le pont."
	return ""


func malus() -> float:
	var m := 0.0
	for k: String in e.bac:
		m += float(e.bac[k])
	return minf(3.0, m)


func remarques() -> Array:
	var parts := []
	for k: String in e.bac:
		if int(e.bac[k]) > 0:
			parts.append("%d %s" % [int(e.bac[k]), BAC_NOMS.get(k, k)])
	return ["pièces oubliées dans le bac magnétique (%s)" % ", ".join(parts)] if not parts.is_empty() else []


func etapes() -> Array:
	var l := []
	for id: String in SPECS:
		if not (_voulu(id) or _fait(id)):
			continue
		var sp: Dictionary = SPECS[id]
		var s: Dictionary = _etat(id)
		var nom := _nom_piece(id)
		var zone := str(Catalogues.piece(id).zone)
		if zone == "capot" and not l.any(func(x: Array) -> bool: return x[0] == "Ouvrir le capot"):
			l.append(["Ouvrir le capot", int(ordre.st.capot) == 1 or _fait(id)])
		elif zone == "dessous":
			l.append(["Lever le pont", atelier.leve(ordre) or _fait(id)])
		l.append(["%s : pièce usée sortie (%s%s)" % [nom, str(sp.get("fix_nom", "fixations")).to_lower(), ", " + str(sp.cover.nom).to_lower() if sp.has("cover") else ""], int(s.x) >= 1 or _fait(id)])
		l.append(["%s, puis remonter et revisser" % str(sp.pose_lab), _fait(id) and not (s.f as Array).has(0) and int(s.get("cv", 1)) == 1])
	if _voulu("bougies") or _fait("bougies"):
		var n := (e.bp.get("st", []) as Array).size()
		if not l.any(func(x: Array) -> bool: return x[0] == "Ouvrir le capot"):
			l.append(["Ouvrir le capot", int(ordre.st.capot) == 1 or _fait("bougies")])
		l.append(["Bougies neuves (%d cylindres)" % n, _fait("bougies")])
	if _voulu("courroie_acc") or _fait("courroie_acc"):
		l.append(["Repérer le passage de la courroie", bool(e.cr.get("sch", false))])
		l.append(["Détendre et bloquer le tendeur", int(e.cr.get("k", 0)) >= 2])
		l.append(["Courroie neuve en place, tendeur relâché", _fait("courroie_acc")])
	var sous_capot := pieces_prises().any(func(id: String) -> bool: return (_voulu(id) or _fait(id)) and str(Catalogues.piece(id).zone) == "capot")
	if sous_capot:
		l.append(["Refermer le capot", int(ordre.st.capot) == 0])
	return l


## Travail automatique (js/55) : tout est fait proprement, d'un coup.
## Travail automatique : gestes finis. Les pièces, elles, sont échangées par Atelier.travail_auto (inventaire, temps, avance).
func faire_tout() -> void:
	for id: String in e.s:
		var s: Dictionary = e.s[id]
		s.f = (s.f as Array).map(func(_x: int) -> int: return 1)
		s.cv = 1
		s.x = 2 if _voulu(id) or _fait(id) else 0
	if not e.bp.is_empty():
		e.bp.st = (e.bp.st as Array).map(func(_x: int) -> int: return _pas_bougies().size())
	if not e.cr.is_empty():
		e.cr.k = 7
	if not e.sk.is_empty():
		e.sk = {"on": 1, "f": [1, 1, 1, 1]}
	e.bac = {}
	e.pdoor = false
	_visuels()


func ecrire() -> Dictionary:
	return e.duplicate(true)


func lire(d: Dictionary) -> void:
	if d.has("s"):
		reprendre(e, d)


# ═══════════ Règles ═══════════

func _voulu(id: String) -> bool:
	return demande(id) and not ordre.done.has(id)


func _fait(id: String) -> bool:
	return demande(id) and ordre.done.has(id)


## La pièce est dans l'ordre, ou déjà touchée (js/46 relevant).
func _concerne(id: String) -> bool:
	if not demande(id) and not e.s.has(id):
		return false
	if not ordre.parts.has(id) or ordre.parts[id].has("na"):
		return false
	var c := voiture.carrosserie
	match id:
		"bougies":
			return not bool(c.modele.car.get("ev", false)) and c.ancres.get("coils") is Array
		"courroie_acc":
			return not bool(c.modele.car.get("ev", false)) and c.ancres.has("belt")
	if str(SPECS[id].kind) == "chassis":
		return (c.modele.chassis.pieces as Array).any(func(pc: Dictionary) -> bool: return pc.id == id)
	if id == "bobines":
		return c.ancres.get("coils") is Array
	return c.ancre(str(SPECS[id].ancre)) != Vector3.INF


func _nom_piece(id: String) -> String:
	return PiecesAuto.nom(str(ordre.mdl), id).split(" (")[0]


func _etat(id: String) -> Dictionary:
	if not e.s.has(id):
		var sp: Dictionary = SPECS[id]
		e.s[id] = {"f": (sp.fix as Array).map(func(_p: Vector3) -> int: return 1), "cv": 1, "x": 0}
	return e.s[id]


func _bac(k: String, n: int) -> void:
	e.bac[k] = maxi(0, int(e.bac.get(k, 0)) + n)
	if int(e.bac[k]) == 0:
		e.bac.erase(k)


func _neuve_dispo(id: String) -> bool:
	return atelier.inventaire.trouver_a_monter(ordre, id, atelier.ordres) >= 0


## Accès, niveau et outil (js/46 need / levelOK / toolGate).
func _porte(id: String) -> String:
	return atelier.raison_geste(ordre, id)


## La zone de la pièce se voit : capot ouvert, pont levé (dessous), ou tout de suite (cabine, phares, essuie-glace).
func _zone_visible(id: String) -> bool:
	match str(Catalogues.piece(id).zone):
		"capot":
			return id in ["ampoules", "essuie"] or int(ordre.st.capot) == 1
		"cabine":
			return id != "filtre_hab" or bool(e.pdoor)      # portière passager ouverte
	return atelier.leve(ordre)


func _deposer(id: String) -> bool:
	if ordre.rem.has(id) or ordre.done.has(id):
		return true
	var r := atelier.demonter(ordre, id)
	if r != "":
		Interface.notifier(r, "attention")
		return false
	return true


func _poser(id: String) -> bool:
	if ordre.done.has(id):
		return true
	var r := atelier.monter(ordre, id)
	if r != "":
		Interface.notifier(r, "attention")
		return false
	return true


func _pas_bougies() -> Array:
	return BOUGIES_D if str(voiture.carrosserie.modele.car.get("eng", {}).get("fuel", "")) == "diesel" else BOUGIES_E


# ═══════════ Visuels ═══════════

func _mat(c: Color, rug := 0.5, metal := 0.0) -> StandardMaterial3D:
	return MateriauxVoiture.uni(c, rug, metal)


func _boite(p: Node3D, t: Vector3, pos: Vector3, c: Color, rug := 0.6, metal := 0.0) -> MeshInstance3D:
	return Outils3D.boite(p, t, pos, _mat(c, rug, metal))


func _cyl(p: Node3D, r: float, h: float, pos: Vector3, c: Color, axe := "y", seg := 16, rug := 0.5, metal := 0.0) -> MeshInstance3D:
	var mi := Outils3D.cylindre(p, r, h, pos, _mat(c, rug, metal), seg)
	if axe == "x":
		mi.rotation.z = PI * 0.5
	elif axe == "z":
		mi.rotation.x = PI * 0.5
	return mi


func _vis(p: Node3D, pos: Vector3) -> MeshInstance3D:
	return _cyl(p, 0.012, 0.016, pos, Color(0.81, 0.83, 0.85), "y", 6, 0.3, 0.9)


## Maillage d'une pièce, usée (sale, foncée) ou neuve (js/46 mkProxy).
func _maillage(kind: String, usee: bool) -> Node3D:
	var g := Node3D.new()
	var acier := Color(0.78, 0.8, 0.83)
	match kind:
		"air":
			_boite(g, Vector3(0.26, 0.04, 0.18), Vector3.ZERO, Color(0.17, 0.16, 0.15) if usee else Color(0.91, 0.9, 0.85), 0.95)
			for i in range(-5, 6):
				_boite(g, Vector3(0.006, 0.045, 0.18), Vector3(i * 0.022, 0, 0), Color(0.09, 0.08, 0.07) if usee else Color(0.78, 0.77, 0.71), 0.95)
		"cab":
			_boite(g, Vector3(0.2, 0.03, 0.16), Vector3.ZERO, Color(0.29, 0.29, 0.27) if usee else Color(0.91, 0.9, 0.85), 0.95)
			for i in range(-4, 5):
				_boite(g, Vector3(0.005, 0.034, 0.16), Vector3(i * 0.02, 0, 0), Color(0.18, 0.18, 0.16) if usee else Color(0.78, 0.77, 0.71), 0.95)
		"bat":
			_boite(g, Vector3(0.25, 0.19, 0.175), Vector3(0, 0.0, 0), Color(0.1, 0.11, 0.12), 0.7)
			_boite(g, Vector3(0.25, 0.012, 0.175), Vector3(0, 0.1, 0), Color(0.16, 0.17, 0.19) if not usee else Color(0.42, 0.42, 0.36), 0.7)
			_cyl(g, 0.012, 0.025, Vector3(0.08, 0.115, -0.04), Color(0.75, 0.12, 0.1))
			_cyl(g, 0.012, 0.025, Vector3(-0.08, 0.115, -0.04), Color(0.1, 0.1, 0.1))
			if usee:   # sulfatation blanche sur les bornes
				_cyl(g, 0.017, 0.008, Vector3(0.08, 0.108, -0.04), Color(0.86, 0.88, 0.8), "y", 10, 1.0)
		"alt":
			_cyl(g, 0.065, 0.1, Vector3.ZERO, Color(0.42, 0.4, 0.37) if usee else Color(0.78, 0.8, 0.82), "x", 18, 0.5, 0.6)
			_cyl(g, 0.03, 0.03, Vector3(0.07, 0, 0), acier, "x", 12, 0.3, 0.9)
			for i in 6:
				_boite(g, Vector3(0.1, 0.006, 0.02), Vector3(0, cos(i * PI / 3.0) * 0.06, sin(i * PI / 3.0) * 0.06), Color(0.25, 0.25, 0.25))
		"start":
			_cyl(g, 0.045, 0.14, Vector3.ZERO, Color(0.23, 0.22, 0.2) if usee else Color(0.18, 0.19, 0.21), "x", 16, 0.6, 0.4)
			_cyl(g, 0.025, 0.1, Vector3(0.0, 0.06, 0), Color(0.35, 0.33, 0.3) if usee else acier, "x", 12, 0.4, 0.7)
		"rail":
			_cyl(g, 0.012, 0.3, Vector3.ZERO, acier, "x", 10, 0.3, 0.9)
			for i in 4:
				_cyl(g, 0.009, 0.07, Vector3(-0.105 + i * 0.07, -0.045, 0), Color(0.23, 0.19, 0.16) if usee else Color(0.7, 0.72, 0.75), "y", 10, 0.4, 0.6)
		"timing":
			_cyl(g, 0.07, 0.022, Vector3(0, 0.06, 0.03), Color(0.12, 0.12, 0.12), "x", 20)
			_cyl(g, 0.045, 0.022, Vector3(0, -0.07, -0.04), Color(0.12, 0.12, 0.12), "x", 20)
			_boite(g, Vector3(0.024, 0.15, 0.012), Vector3(0, 0.0, 0.085), Color(0.29, 0.27, 0.26) if usee else Color(0.05, 0.05, 0.05))
			_boite(g, Vector3(0.024, 0.15, 0.012), Vector3(0, -0.005, -0.075), Color(0.29, 0.27, 0.26) if usee else Color(0.05, 0.05, 0.05))
			_cyl(g, 0.025, 0.03, Vector3(0.01, 0.0, -0.01), acier if not usee else Color(0.45, 0.42, 0.38), "x", 12, 0.3, 0.8)
		"clutch":
			_cyl(g, 0.12, 0.02, Vector3.ZERO, Color(0.35, 0.29, 0.23) if usee else Color(0.54, 0.42, 0.23), "x", 24, 0.9)
			_cyl(g, 0.14, 0.03, Vector3(0.03, 0, 0), Color(0.3, 0.31, 0.33), "x", 24, 0.5, 0.6)
			_cyl(g, 0.03, 0.045, Vector3(0.0, 0, 0), acier, "x", 12, 0.3, 0.8)
		"bulb":
			var verre := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.022
			sp.height = 0.044
			verre.mesh = sp
			verre.material_override = _mat(Color(0.23, 0.19, 0.13) if usee else Color(1.0, 0.95, 0.69), 0.2)
			g.add_child(verre)
			_cyl(g, 0.018, 0.03, Vector3(0, -0.03, 0), acier, "y", 12, 0.3, 0.9)
		"wiper":
			_boite(g, Vector3(0.5, 0.012, 0.02), Vector3.ZERO, Color(0.23, 0.23, 0.23) if usee else Color(0.05, 0.05, 0.05))
			_boite(g, Vector3(0.5, 0.008, 0.008), Vector3(0, 0.012, 0), acier, 0.3, 0.8)
			if usee:
				_boite(g, Vector3(0.12, 0.014, 0.022), Vector3(0.1, 0, 0), Color(0.54, 0.48, 0.42))
		"coil":
			_cyl(g, 0.014, 0.09, Vector3(0, 0.03, 0), Color(0.29, 0.23, 0.16) if usee else Color(0.12, 0.13, 0.15))
			_boite(g, Vector3(0.035, 0.024, 0.03), Vector3(0, 0.085, 0), Color(0.35, 0.28, 0.2) if usee else Color(0.48, 0.17, 0.13))
		"egr":
			_cyl(g, 0.032, 0.07, Vector3.ZERO, Color(0.16, 0.14, 0.12) if usee else acier, "x", 16, 0.4, 0.6)
			_cyl(g, 0.018, 0.09, Vector3(0, 0.05, 0), Color(0.12, 0.12, 0.13) if not usee else Color(0.2, 0.17, 0.14))
		"turbo":
			_cyl(g, 0.065, 0.06, Vector3(-0.05, 0, 0), Color(0.42, 0.3, 0.2) if usee else Color(0.4, 0.4, 0.42), "x", 20, 0.7, 0.5)
			_cyl(g, 0.03, 0.06, Vector3.ZERO, Color(0.35, 0.33, 0.31), "x", 14, 0.5, 0.6)
			_cyl(g, 0.06, 0.05, Vector3(0.05, 0, 0), acier, "x", 20, 0.35, 0.8)
		"thermo":
			_cyl(g, 0.042, 0.03, Vector3.ZERO, acier if not usee else Color(0.55, 0.52, 0.47), "y", 18, 0.4, 0.7)
			_cyl(g, 0.02, 0.08, Vector3(0.0, 0.03, 0.03), Color(0.45, 0.36, 0.28) if usee else acier, "z", 12, 0.5, 0.5)
		"pump":
			_cyl(g, 0.055, 0.05, Vector3.ZERO, Color(0.4, 0.37, 0.33) if usee else acier, "x", 20, 0.45, 0.6)
			_cyl(g, 0.04, 0.025, Vector3(0.045, 0, 0), Color(0.3, 0.31, 0.33), "x", 18, 0.4, 0.7)
		"radiator":
			_boite(g, Vector3(0.46, 0.3, 0.035), Vector3(0.15, -0.14, 0.02), Color(0.32, 0.3, 0.26) if usee else Color(0.62, 0.64, 0.66), 0.7, 0.4)
			for i in 9:
				_boite(g, Vector3(0.46, 0.004, 0.04), Vector3(0.15, -0.27 + i * 0.032, 0.02), Color(0.2, 0.19, 0.17) if usee else Color(0.4, 0.42, 0.44), 0.7, 0.4)
			_boite(g, Vector3(0.5, 0.035, 0.05), Vector3(0.15, 0.02, 0.02), Color(0.07, 0.07, 0.08))
		"hose":
			_cyl(g, 0.02, 0.22, Vector3.ZERO, Color(0.24, 0.21, 0.18) if usee else Color(0.05, 0.05, 0.06), "x", 14, 0.85)
			if usee:   # fente et traces de liquide séché
				_boite(g, Vector3(0.07, 0.003, 0.008), Vector3(0.02, 0.02, 0), Color(0.75, 0.55, 0.6))
		"fan":
			_cyl(g, 0.14, 0.012, Vector3.ZERO, Color(0.17, 0.16, 0.15) if usee else Color(0.08, 0.08, 0.09), "z", 28)
			for i in 7:
				_boite(g, Vector3(0.028, 0.11, 0.014), Vector3(sin(i * TAU / 7.0) * 0.075, cos(i * TAU / 7.0) * 0.075, -0.012), Color(0.3, 0.29, 0.27) if usee else Color(0.22, 0.22, 0.24)).rotation = Vector3(0, 0, -i * TAU / 7.0)
			_cyl(g, 0.04, 0.04, Vector3(0, 0, -0.015), Color(0.25, 0.25, 0.27), "z", 16)
		"sensor":
			_cyl(g, 0.009, 0.06, Vector3.ZERO, Color(0.13, 0.13, 0.13))
			_cyl(g, 0.014, 0.014, Vector3(0, -0.02, 0), acier, "y", 6, 0.3, 0.9)
			_boite(g, Vector3(0.022, 0.02, 0.022), Vector3(0, 0.035, 0), Color(0.3, 0.25, 0.2) if usee else Color(0.1, 0.25, 0.5))
		"fuelf":
			_cyl(g, 0.04, 0.12, Vector3.ZERO, Color(0.23, 0.18, 0.15) if usee else Color(0.75, 0.77, 0.8), "y", 18, 0.4, 0.5)
		"gasket":
			for z: float in [-0.055, 0.055]:
				_boite(g, Vector3(0.3, 0.008, 0.016), Vector3(0, 0, z), Color(0.23, 0.19, 0.16) if usee else Color(0.1, 0.32, 0.55))
			for x: float in [-0.14, -0.047, 0.047, 0.14]:
				_boite(g, Vector3(0.018, 0.008, 0.11), Vector3(x, 0, 0), Color(0.23, 0.19, 0.16) if usee else Color(0.1, 0.32, 0.55))
		"gasket_r":
			var tj := TorusMesh.new()
			tj.inner_radius = 0.026
			tj.outer_radius = 0.038
			var mj := MeshInstance3D.new()
			mj.mesh = tj
			mj.material_override = _mat(Color(0.23, 0.19, 0.16) if usee else Color(0.55, 0.2, 0.12), 0.8)
			mj.rotation.z = PI * 0.5
			g.add_child(mj)
		"fluid":
			_cyl(g, 0.045, 0.14, Vector3(0, 0.03, 0), Color(0.3, 0.18, 0.08) if usee else Color(0.9, 0.8, 0.45), "y", 16, 0.3)
			_cyl(g, 0.018, 0.03, Vector3(0, 0.115, 0), Color(0.08, 0.08, 0.09), "y", 12)
		"gboil":
			_boite(g, Vector3(0.3, 0.1, 0.24), Vector3(0, 0.0, 0), Color(0.12, 0.12, 0.14))
			_boite(g, Vector3(0.27, 0.01, 0.21), Vector3(0, 0.047, 0), Color(0.23, 0.15, 0.06), 0.15)
		"gbfilt":
			_boite(g, Vector3(0.2, 0.02, 0.16), Vector3.ZERO, Color(0.23, 0.2, 0.17) if usee else Color(0.81, 0.79, 0.72), 0.9)
		"gbmount":
			_boite(g, Vector3(0.07, 0.06, 0.07), Vector3.ZERO, Color(0.23, 0.18, 0.15) if usee else Color(0.08, 0.08, 0.09), 0.9)
			_boite(g, Vector3(0.14, 0.014, 0.08), Vector3(0, -0.035, 0), Color(0.45, 0.46, 0.48), 0.5, 0.6)
		"gbcable":
			for z: float in [-0.012, 0.012]:
				_cyl(g, 0.007, 0.22, Vector3(0, 0, z), Color(0.35, 0.32, 0.29) if usee else Color(0.07, 0.07, 0.08), "x", 10)
			_cyl(g, 0.013, 0.02, Vector3(0.11, 0, 0), acier, "y", 10, 0.3, 0.9)
		"gbboot":
			for i in 5:
				_cyl(g, 0.045 - i * 0.005, 0.016, Vector3(-0.04 + i * 0.02, 0, 0), Color(0.35, 0.29, 0.22) if usee else Color(0.07, 0.07, 0.08), "x", 16, 0.8)
		"plug":
			_cyl(g, 0.007, 0.03, Vector3(0, -0.005, 0), Color(0.91, 0.9, 0.85) if usee else Color(0.98, 0.98, 0.98))
			_cyl(g, 0.011, 0.012, Vector3(0, -0.025, 0), Color(0.42, 0.35, 0.29) if usee else Color(0.85, 0.87, 0.9), "y", 6, 0.3, 0.9)
		"belt":
			var t := TorusMesh.new()
			t.inner_radius = 0.12
			t.outer_radius = 0.135
			t.rings = 32
			var mt := MeshInstance3D.new()
			mt.mesh = t
			mt.material_override = _mat(Color(0.29, 0.27, 0.26) if usee else Color(0.04, 0.04, 0.04), 0.9)
			mt.rotation.z = PI * 0.5
			mt.scale = Vector3(1.0, 1.0, 1.25)
			g.add_child(mt)
		_:
			_boite(g, Vector3(0.1, 0.06, 0.1), Vector3.ZERO, acier)
	return g


func _repere(id: String) -> Vector3:
	var sp: Dictionary = SPECS[id]
	var c := voiture.carrosserie
	var p := c.ancre(str(sp.ancre))
	if id == "bobines":
		p = c.ancres.coils[0]
	if bool(sp.get("boite_a_gants", false)):
		# derrière la boîte à gants, côté passager (l'ancre « cabin » est le siège conducteur)
		p = Vector3(-p.x, p.y - 0.3, p.z + 0.62)
	return p + (sp.get("dec", Vector3.ZERO) as Vector3)


func _construire(id: String) -> void:
	var sp: Dictionary = SPECS[id]
	var c := voiture.carrosserie
	var s := _etat(id)
	var base := Node3D.new()
	base.name = "Piece_" + id
	c.add_child(base)
	var vraie := {}
	if str(sp.kind) == "chassis":
		vraie = c.separer_chassis([id])["%s:0" % id]
		base.position = (vraie.pivot as Node3D).position
	else:
		base.position = _repere(id)
	var u := int(ordre.parts[id].get("u0", ordre.parts[id].get("u", 50)))
	var usee: Node3D
	var neuve: Node3D
	if vraie.is_empty():
		usee = _maillage(str(sp.kind), u > 60 or _voulu(id))
		neuve = _maillage(str(sp.kind), false)
		if id == "bobines":                 # une par cylindre, posées et déposées ensemble
			for i in range(1, (c.ancres.coils as Array).size()):
				for x: Array in [[usee, true], [neuve, false]]:
					var autre := _maillage(str(sp.kind), x[1] and (u > 60 or _voulu(id)))
					autre.position = (c.ancres.coils[i] as Vector3) - (c.ancres.coils[0] as Vector3)
					(x[0] as Node3D).add_child(autre)
		base.add_child(usee)
		base.add_child(neuve)
	else:
		usee = vraie.usee
		neuve = vraie.neuve
		usee.reparent(base)
		neuve.reparent(base)
	var fix := []
	for p: Vector3 in sp.fix:
		var m := _vis(base, p)
		m.name = "Fixation"
		fix.append(m)
	var cover: Node3D = null
	if sp.has("cover"):
		cover = Node3D.new()
		cover.name = "Couvercle_" + id
		base.add_child(cover)
		_boite(cover, sp.cover.taille, Vector3(0.0, 0.0, 0.0) if id == "embrayage" else Vector3(0.02, 0, 0), Color(0.46, 0.48, 0.5) if id == "embrayage" else Color(0.12, 0.12, 0.13), 0.5, 0.3)
	_v[id] = {"base": base, "usee": usee, "neuve": neuve, "fix": fix, "cover": cover, "sol": false, "recipient": bool(sp.get("recipient", false))}
	_interactions_piece(id)


## Remplace la silhouette provisoire par la pièce du compartiment détaillé. Faux tant qu'il n'est pas prêt.
func _prendre_la_vraie(id: String, v: Dictionary) -> bool:
	var u := int(ordre.parts[id].get("u0", ordre.parts[id].get("u", 50)))
	for k: String in ["usee", "neuve"]:
		var m := voiture.carrosserie.piece_baie(id, _repere(id), k == "usee" and (u > 60 or _voulu(id)))
		if m == null:
			return false
		for n: Node in (v[k] as Node).get_children():
			n.queue_free()
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.set_meta("geo", voiture.carrosserie.geo_piece_baie(id, _repere(id)))      # Visibilite : elle peut cacher ses propres vis
		(v[k] as Node).add_child(mi)
	return true


## Pièce usée posée au sol, à côté de la voiture (repère du monde : le pont peut être levé) — js/46 floorSpot.
func _poser_au_sol(n: Node3D) -> void:
	var c := voiture.carrosserie
	var hw := float(c.modele.car.get("W", 1.75)) / 2.0
	var i := _au_sol
	_au_sol += 1
	var local := Vector3(-(hw + 0.6 + 0.45 * (i % 3)), 0, 1.2 - 0.45 * floori(i / 3.0))
	var p := c.global_transform * local
	p.y = float(atelier.jeu.ville.hauteur_sol(p.x, p.z)) + 0.05
	var t := n.global_transform
	n.get_parent().remove_child(n)
	atelier.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP, c.global_rotation.y), p)
	n.scale = t.basis.get_scale()


func _visuels() -> void:
	if is_instance_valid(_portiere) and _portiere.ouverte != bool(e.pdoor):
		_portiere.ouvrir(bool(e.pdoor))
	if voiture == null or not is_instance_valid(voiture):
		return
	for id: String in _v:
		var v: Dictionary = _v[id]
		if VRAIES.has(id) and not v.get("vraie", false):
			v.vraie = _prendre_la_vraie(id, v)
		var s: Dictionary = e.s[id]
		var zone := _zone_visible(id)
		(v.base as Node3D).visible = zone or str(Catalogues.piece(id).zone) == "dessous"
		var x := int(s.x)
		var cv := int(s.cv) == 1
		for i in (v.fix as Array).size():
			(v.fix[i] as Node3D).visible = int(s.f[i]) == 1
		if v.cover != null:
			(v.cover as Node3D).visible = cv
		if id == "embrayage":
			voiture.carrosserie.montrer_piece_baie("boite", cv)
		if x >= 1 and not v.sol:
			v.sol = true
			_poser_au_sol(v.usee)
		(v.usee as Node3D).visible = x >= 1 or not (v.cover != null and cv)
		(v.neuve as Node3D).visible = x == 2 and not (v.cover != null and cv)
		if x == 0 and v.cover != null:
			(v.usee as Node3D).visible = not cv
		if v.recipient:   # liquide : le bidon de liquide usagé n'apparaît qu'au sol, le neuf est dans le circuit
			(v.usee as Node3D).visible = x >= 1
			(v.neuve as Node3D).visible = false
	for i in _bougies.size():
		var u: Dictionary = _bougies[i]
		var k := int(e.bp.st[i])
		var pas := _pas_bougies()
		var sortie := pas.find_custom(func(q: Dictionary) -> bool: return q.get("sortie", false)) + 1
		var coil: Array = [2, 5] if pas == BOUGIES_E else [1, 3]
		(u.base as Node3D).visible = int(ordre.st.capot) == 1
		var dehors: bool = k >= int(coil[0]) and k < int(coil[1])
		(u.bobine as Node3D).position = Vector3(0.07, 0.1, 0) if dehors else Vector3.ZERO
		(u.bobine as Node3D).rotation.z = 0.6 if dehors else 0.0
		(u.neuve as Node3D).visible = k >= sortie + 1
		if k >= sortie and not u.sol:
			u.sol = true
			_poser_au_sol(u.usee)
		(u.usee as Node3D).visible = true
	if not _courroie.is_empty():
		var k := int(e.cr.k)
		(_courroie.courroie as Node3D).visible = int(ordre.st.capot) == 1
		(_courroie.tendeur as Node3D).visible = int(ordre.st.capot) == 1
		(_courroie.neuve as Node3D).visible = k >= 5
		if k >= 3 and not _courroie.sol:
			_courroie.sol = true
			_poser_au_sol(_courroie.usee)
		(_courroie.usee as Node3D).visible = true
		(_courroie.bras as Node3D).rotation.x = 0.5 if k >= 1 and k < 6 else 0.0
		(_courroie.goupille as Node3D).visible = k >= 2 and k < 6


func _process(_delta: float) -> void:
	if e.phase == "travail":
		_visuels()
		if _baladeuse:
			var dessous := _v.keys().any(func(id: String) -> bool: return str(Catalogues.piece(id).zone) == "dessous" and (_voulu(id) or int(e.s[id].x) == 1 or int(e.s[id].get("cv", 1)) == 0))
			_baladeuse.visible = atelier.leve(ordre) and dessous


## Baladeuse accrochée sous la caisse (travail par en dessous, pont levé) : cage, ampoule, lumière chaude vers le haut.
var _baladeuse: Node3D


func _construire_baladeuse() -> void:
	var c := voiture.carrosserie
	var p := c.ancre("bellhousing")
	if p == Vector3.INF:
		p = c.ancre("under")
	var b := Node3D.new()
	b.name = "Baladeuse"
	b.position = Vector3(p.x * 0.3 - 0.25, float(c.modele.car.get("gc", 0.14)) - 0.3, p.z - 0.35)
	c.add_child(b)
	_cyl(b, 0.03, 0.16, Vector3.ZERO, Color(1.0, 0.95, 0.8), "x", 12, 0.2)
	var verre := b.get_child(0) as MeshInstance3D
	var m := StandardMaterial3D.new()   # matériau propre : ceux de MateriauxVoiture.uni sont partagés
	m.albedo_color = Color(1.0, 0.95, 0.8)
	verre.material_override = m
	m.emission_enabled = true
	m.emission = Color(1.0, 0.9, 0.7)
	m.emission_energy_multiplier = 3.0
	for k in 4:
		_boite(b, Vector3(0.18, 0.006, 0.006), Vector3(0, cos(k * PI / 2.0) * 0.036, sin(k * PI / 2.0) * 0.036), Color(0.9, 0.55, 0.1))
	_cyl(b, 0.004, 0.32, Vector3(0.09, 0.16, 0), Color(0.08, 0.08, 0.08))   # câble jusqu'à la caisse
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.88, 0.7)
	l.light_energy = 2.2
	l.omni_range = 2.6
	l.shadow_enabled = false
	l.position = Vector3(0, -0.05, 0)
	b.add_child(l)
	b.visible = false
	_baladeuse = b


# ═══════════ Points d'interaction ═══════════

func _nom(n: String) -> String:
	return "pieces:%s:%s" % [ordre.id, n]


func _ajouter(nom: String, noeud: Node3D, libelle: Callable, action: Callable, maintien: float,
		visible: Callable, raison: Callable, rayon: float = 0.04, son: String = "cliquet") -> void:
	var it := Interactif.creer(_nom(nom), noeud, libelle, action, maintien)
	it.visible = func() -> bool: return e.phase == "travail" and bool(visible.call())
	it.raison = raison
	it.rayon = rayon
	it.son = son
	Outillage.garder(atelier.jeu, it, str(ordre.mdl))
	atelier.jeu.interactions.ajouter(it)


## Durée de maintien réglée à la visée, selon l'étape. Le point est suivi de loin (WeakRef) : une fonction du point qui le nommerait le
## retiendrait pour toujours, avec les gestes et la voiture.
func _maintien_selon(nom: String, duree: Callable) -> void:
	for it: Interactif in atelier.jeu.interactions.liste:
		if it.nom == _nom(nom):
			var vis_avant: Callable = it.visible
			var faible: WeakRef = weakref(it)
			it.visible = func() -> bool:
				var i: Interactif = faible.get_ref()
				if i:
					i.maintien = duree.call()
				return bool(vis_avant.call())


func _interactions_piece(id: String) -> void:
	var sp: Dictionary = SPECS[id]
	var s: Dictionary = e.s[id]
	var v: Dictionary = _v[id]
	var nom := _nom_piece(id)
	var cover := sp.has("cover")
	var outil_fix := str(sp.get("fix_outil", "cliquet"))
	var auto := not cover and (sp.fix as Array).size() > 0 and str(sp.get("dep_outil", outil_fix)) in ["main", outil_fix]
	var bac := str(sp.get("bac", "vis"))
	var voir := func() -> bool: return _zone_visible(id)
	var deposer := func() -> void:
		s.x = 1
		if not _deposer(id):
			s.x = 0
	# fixations
	for i in (sp.fix as Array).size():
		_ajouter("fix:%s:%d" % [id, i], v.fix[i],
			func() -> String: return "%s · %s" % [str(sp.get("fix_lab", "Dévisser")) if int(s.f[i]) == 1 else str(sp.get("fix_re", "Revisser")), str(sp.get("fix_nom", "Vis"))],
			func() -> void:
				if int(s.f[i]) == 1:
					s.f[i] = 0
					_bac(bac, 1)
					if auto and (s.f as Array).all(func(q: int) -> bool: return q == 0) and int(s.x) == 0:
						deposer.call()
				else:
					s.f[i] = 1
					_bac(bac, -1),
			0.9,
			func() -> bool: return voir.call() and (int(s.f[i]) == 0 or _voulu(id) or int(s.x) != 0),
			func() -> String:
				if int(s.f[i]) == 1:
					return _porte(id) if _voulu(id) else "Rien à faire sur cette pièce."
				if cover and int(s.cv) == 0:
					return "Remettez d'abord %s." % str(sp.cover.nom).to_lower()
				if int(s.x) == 1:
					return "Posez d'abord la pièce neuve."
				return "",
			0.035, "vis" if outil_fix in ["tournevis", "main"] else "cliquet")
	# couvercle
	if cover:
		_ajouter("cv:%s" % id, v.cover,
			func() -> String: return ("Déposer %s" if int(s.cv) == 1 else "Reposer %s") % str(sp.cover.nom).to_lower(),
			func() -> void: s.cv = 0 if int(s.cv) == 1 else 1,
			0.6,
			func() -> bool: return voir.call() and (_voulu(id) or int(s.cv) == 0),
			func() -> String:
				if int(s.cv) == 1:
					if (s.f as Array).has(1):
						return "Retirez d'abord les fixations."
					return _porte(id)
				if int(s.x) == 1:
					return "Posez d'abord la pièce neuve."
				if _voulu(id) and int(s.x) == 0:
					return "Changez d'abord la pièce avant de remonter."
				return "",
			float(sp.get("rayon", 0.1)), "vis")
	# la pièce
	_ajouter("piece:%s" % id, v.base,
		func() -> String: return "%s · %s" % [str(sp.dep_lab) if int(s.x) == 0 else str(sp.pose_lab), nom],
		func() -> void:
			if int(s.x) == 0:
				deposer.call()
			else:
				s.x = 2
				if not _poser(id):
					s.x = 1,
		float(sp.get("dep_hold", 0.7)),
		func() -> bool: return voir.call() and int(s.x) != 2 and (_voulu(id) or int(s.x) == 1) and (not cover or int(s.cv) == 0) and not (auto and int(s.x) == 0),
		func() -> String:
			var r := _porte(id)
			if r != "":
				return r
			if int(s.x) == 0:
				return "Retirez d'abord les fixations." if (s.f as Array).has(1) else ""
			return "" if _neuve_dispo(id) else "Il vous faut la pièce neuve : prenez-la à l'étagère ou commandez-la.",
		float(sp.get("rayon", 0.1)), "vis")
	# durée de pose propre (js/46 poseHold 0,8 s) : réglée à la visée
	_maintien_selon("piece:%s" % id, func() -> float: return float(sp.get("pose_hold", 0.8)) if int(s.x) == 1 else float(sp.get("dep_hold", 0.7)))


# ── portière passager (js/44h) : à ouvrir pour le filtre d'habitacle, à refermer ensuite ──

func _construire_portiere() -> void:
	_portiere = PortierePassager.creer(voiture)
	_ajouter("portiere", _portiere.poignee,
		func() -> String: return "Refermer la portière passager" if e.pdoor else "Ouvrir la portière passager (travail dans l'habitacle)",
		func() -> void:
			e.pdoor = not e.pdoor
			atelier.jeu.bruitages.jouer("portiere"),
		0.4,
		func() -> bool: return e.pdoor or _voulu("filtre_hab") or int(e.s.filtre_hab.x) == 1,
		func() -> String:
			if e.pdoor and (int(e.s.filtre_hab.x) == 1 or (e.s.filtre_hab.f as Array).has(0)):
				return "Remettez d'abord le filtre d'habitacle et la trappe."
			return "Baissez d'abord le pont." if not pont_bas() else "",
		0.2, "vis")


# ── protection sous moteur (js/46u, forme js/44u MWUD.plaque) : tôle boulonnée, facultative ──

var _protection: Node3D


## Emplacement (x0, x1, z0, z1) : devant ou derrière le moteur, à 12 cm au moins du bouchon de vidange et du filtre.
func _place_protection() -> Rect2:
	var m: Dictionary = voiture.carrosserie.modele
	var bb: AABB = m.bloc_moteur
	var dec := voiture.carrosserie.ancre("oilPlug") - Vector3(m.ancres.oilPlug)
	var points := [voiture.carrosserie.ancre("oilPlug") - dec, voiture.carrosserie.ancre("oilFilter") - dec]
	# les pièces à démonter par en dessous ne sont pas cachées non plus
	for id: String in _v:
		if str(Catalogues.piece(id).zone) == "dessous":
			points.append((_v[id].base as Node3D).position - dec)
	var cx := bb.get_center().x
	var demi := minf(0.26, bb.size.x / 2.0 - 0.04)
	for larg: float in [demi, minf(demi, 0.18)]:
		for avant: bool in [true, false]:
			for part: float in [0.34, 0.26, 0.2, 0.15]:
				var prof := maxf(0.14, bb.size.z * part)
				var r := Rect2(cx - larg, (bb.end.z - prof) if avant else bb.position.z, larg * 2.0, prof)
				if points.all(func(p: Vector3) -> bool: return not r.grow(0.12).has_point(Vector2(p.x, p.z))):
					return Rect2(r.position + Vector2(dec.x, dec.z), r.size)
	return Rect2(bb.end.x - 0.2 + dec.x, bb.position.z + 0.02 + dec.z, 0.18, 0.16)


func _construire_protection() -> void:
	if bool(voiture.carrosserie.modele.car.get("ev", false)):
		return
	if e.sk.is_empty():
		e.sk = {"on": 1, "f": [1, 1, 1, 1]}
	var sk: Dictionary = e.sk
	var r := _place_protection()
	var base := Node3D.new()
	base.name = "Protection"
	voiture.carrosserie.add_child(base)
	base.position = Vector3(r.get_center().x, float(voiture.carrosserie.modele.S.gc) + 0.04, r.get_center().y)
	var tole := _boite(base, Vector3(r.size.x, 0.012, r.size.y), Vector3.ZERO, Color(0.23, 0.24, 0.27), 0.6, 0.4)
	_protection = base
	var vis := []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			vis.append(_vis(base, Vector3(sx * (r.size.x / 2.0 - 0.03), -0.01, sz * (r.size.y / 2.0 - 0.03))))
	var maj := func() -> void:
		tole.visible = int(sk.on) == 1
		for i in 4:
			(vis[i] as Node3D).visible = int(sk.f[i]) == 1
	maj.call()
	var voir := func() -> bool: return atelier.leve(ordre)
	_ajouter("protection", base,
		func() -> String: return "%s la protection sous moteur" % ("Déposer" if int(sk.on) == 1 else "Reposer"),
		func() -> void:
			sk.on = 1 - int(sk.on)
			maj.call(),
		0.7, voir,
		func() -> String: return "Dévissez d'abord les quatre vis de la protection." if int(sk.on) == 1 and (sk.f as Array).has(1) else "",
		0.07, "vis")
	for i in 4:
		_ajouter("protection_vis:%d" % i, vis[i],
			func() -> String: return "%s la vis de la protection" % ("Dévisser" if int(sk.f[i]) == 1 else "Revisser"),
			func() -> void:
				sk.f[i] = 1 - int(sk.f[i])
				_bac("vis", 1 if int(sk.f[i]) == 0 else -1)
				maj.call(),
			0.8, voir,
			func() -> String: return "Reposez d'abord la protection." if int(sk.on) == 0 else "",
			0.025, "cliquet")


# ── bougies : étapes par cylindre (js/46 buildPlugsBelt) ──

func _construire_bougies() -> void:
	var c := voiture.carrosserie
	var pts: Array = c.ancres.coils
	var n := mini(pts.size(), 8)
	if e.bp.is_empty() or (e.bp.st as Array).size() != n:
		e.bp = {"st": [], "ecart": false}
		for i in n:
			e.bp.st.append(0)
	var diesel := _pas_bougies() == BOUGIES_D
	for i in n:
		var base := Node3D.new()
		base.name = "Bougie%d" % i
		base.position = pts[i]
		c.add_child(base)
		var bobine := Node3D.new()
		base.add_child(bobine)
		if diesel:
			_cyl(bobine, 0.009, 0.012, Vector3(0, 0.012, 0), Color(0.81, 0.83, 0.85), "y", 6, 0.3, 0.9)
			_cyl(bobine, 0.003, 0.05, Vector3(0.025, 0.014, 0), Color(0.75, 0.12, 0.1), "x")
		else:
			_cyl(bobine, 0.014, 0.09, Vector3(0, 0.03, 0), Color(0.12, 0.13, 0.15))
			_boite(bobine, Vector3(0.03, 0.022, 0.026), Vector3(0, 0.085, 0), Color(0.19, 0.2, 0.23))
			_boite(bobine, Vector3(0.012, 0.012, 0.03), Vector3(0, 0.09, 0.02), Color(0.9, 0.5, 0.1))
		var usee := _maillage("plug", true)
		var neuve := _maillage("plug", false)
		base.add_child(usee)
		base.add_child(neuve)
		var u := {"base": base, "bobine": bobine, "usee": usee, "neuve": neuve, "sol": false}
		_bougies.append(u)
		_interactions_bougie(i, n, diesel)


func _interactions_bougie(i: int, n: int, diesel: bool) -> void:
	var pas := _pas_bougies()
	var u: Dictionary = _bougies[i]
	var fin := pas.size()
	var sortie := pas.find_custom(func(q: Dictionary) -> bool: return q.get("sortie", false)) + 1
	var nom := "%s %d/%d" % ["Bougie de préchauffage" if diesel else "Bougie et bobine", i + 1, n]
	var pas_courant := func() -> Dictionary: return pas[mini(int(e.bp.st[i]), fin - 1)]
	var ecart_requis := func() -> bool: return bool((pas_courant.call() as Dictionary).get("ecart", false)) and not bool(e.bp.ecart)
	_ajouter("bougie:%d" % i, u.base,
		func() -> String:
			if ecart_requis.call():
				return "Contrôler l'écartement des électrodes de la bougie neuve (cale : 0,8 mm) · %s" % nom
			return "%s · %s" % [str((pas_courant.call() as Dictionary).lab), nom],
		func() -> void:
			if ecart_requis.call():
				e.bp.ecart = true
				Interface.notifier("Écartement contrôlé : 0,8 mm, conforme.", "info")
				return
			var k := int(e.bp.st[i])
			var q: Dictionary = pas[k]
			e.bp.st[i] = k + 1
			if int(q.get("bac", 0)) != 0:
				_bac(str(q.get("bk", "vis")), int(q.bac))
			if k + 1 == sortie and (e.bp.st as Array).all(func(x: int) -> bool: return x >= sortie) and not _deposer("bougies"):
				e.bp.st[i] = k   # inventaire plein : la bougie reste en place
			if k + 1 == fin and (e.bp.st as Array).all(func(x: int) -> bool: return x >= fin):
				_poser("bougies"),
		0.5,
		func() -> bool: return int(ordre.st.capot) == 1 and int(e.bp.st[i]) < fin and (_voulu("bougies") or int(e.bp.st[i]) > 0),
		func() -> String:
			var r := _porte("bougies")
			if r != "":
				return r
			var q: Dictionary = pas_courant.call()
			if bool(q.get("neuve", false)) and not _neuve_dispo("bougies") and not ordre.done.has("bougies"):
				return "Il vous faut des bougies neuves : prenez-les à l'étagère ou commandez-les."
			if bool(q.get("neuve", false)) and not ordre.rem.has("bougies"):
				return "Sortez d'abord toutes les bougies usées."
			return "",
		0.045, "cliquet")
	# durée de maintien de l'étape (js/46 hold)
	_maintien_selon("bougie:%d" % i, func() -> float: return 0.6 if ecart_requis.call() else float((pas_courant.call() as Dictionary).hold))


# ── courroie d'accessoires (js/46 buildPlugsBelt, F.cr) ──

const COURROIE := [
	# [cible, libellé, maintien, depuis, vers]
	["tendeur", "Faire pivoter le tendeur pour détendre la courroie", 1.2, 0, 1],
	["tendeur", "Bloquer le tendeur avec une goupille", 0.6, 1, 2],
	["courroie", "Sortir la courroie usée des poulies", 0.9, 2, 3],
	["courroie", "Contrôler les galets et les poulies (rotation, jeu, bruit)", 0.8, 3, 4],
	["courroie", "Passer la courroie neuve, poulie de vilebrequin en premier", 1.2, 4, 5],
	["tendeur", "Reprendre le tendeur, retirer la goupille et le relâcher", 1.0, 5, 6],
	["courroie", "Vérifier que la courroie est bien dans toutes les gorges", 0.6, 6, 7],
]


func _texte_courroie(k: int) -> String:
	if k == 0 and not bool(e.cr.get("sch", false)):
		return "Repérer le passage de la courroie (schéma sous le capot)"
	return str(COURROIE[mini(k, 6)][1])


func _construire_courroie() -> void:
	var c := voiture.carrosserie
	if e.cr.is_empty():
		e.cr = {"k": 0, "sch": false}
	var courroie := Node3D.new()
	courroie.name = "CourroieAccessoires"
	courroie.position = c.ancre("belt")
	c.add_child(courroie)
	var u := int(ordre.parts.courroie_acc.get("u0", 60))
	var usee := _maillage("belt", u > 60 or _voulu("courroie_acc"))
	var neuve := _maillage("belt", false)
	courroie.add_child(usee)
	courroie.add_child(neuve)
	var tendeur := Node3D.new()
	tendeur.name = "Tendeur"
	tendeur.position = c.ancre("tens")
	c.add_child(tendeur)
	var bras := Node3D.new()
	tendeur.add_child(bras)
	_cyl(bras, 0.03, 0.025, Vector3.ZERO, Color(0.78, 0.8, 0.83), "x", 16, 0.3, 0.8)
	_cyl(bras, 0.013, 0.016, Vector3(0.015, 0, 0), Color(0.81, 0.83, 0.85), "x", 6, 0.3, 0.9)
	var goupille := _cyl(tendeur, 0.003, 0.05, Vector3(0.02, 0.02, 0), Color(0.95, 0.8, 0.1), "y")
	_courroie = {"courroie": courroie, "usee": usee, "neuve": neuve, "tendeur": tendeur, "bras": bras, "goupille": goupille, "sol": false}
	var faire := func(k: int) -> void:
		if k == 0 and not bool(e.cr.sch):
			e.cr.sch = true
			Interface.notifier("Passage repéré : vilebrequin, alternateur, pompe à eau, compresseur de climatisation, puis le galet tendeur.", "info")
			return
		var vers := int(COURROIE[k][4])
		e.cr.k = vers
		if vers == 3 and not _deposer("courroie_acc"):
			e.cr.k = k
		if vers == 7 and not _poser("courroie_acc"):
			e.cr.k = k
	var raison := func(cible: String) -> String:
		var r := _porte("courroie_acc")
		if r != "":
			return r
		var k := int(e.cr.k)
		if cible == "tendeur" and k == 0 and not bool(e.cr.sch):
			return "Repérez d'abord le passage de la courroie : sans schéma, impossible de la remonter."
		if k == 4 and not _neuve_dispo("courroie_acc"):
			return "Il vous faut une courroie neuve : prenez-la à l'étagère ou commandez-la."
		return ""
	for cible: String in ["courroie", "tendeur"]:
		var it_nom := "courroie:%s" % cible
		_ajouter(it_nom, courroie if cible == "courroie" else tendeur,
			func() -> String:
				var k := int(e.cr.k)
				if cible == "courroie" and k == 0:
					return _texte_courroie(0)
				return str(COURROIE[mini(k, 6)][1]),
			func() -> void: faire.call(int(e.cr.k)),
			0.6,
			func() -> bool:
				var k := int(e.cr.k)
				if int(ordre.st.capot) != 1 or k >= 7 or not (_voulu("courroie_acc") or k > 0):
					return false
				if k == 0 and not bool(e.cr.sch):
					return cible == "courroie"
				return str(COURROIE[k][0]) == cible,
			func() -> String: return raison.call(cible),
			0.14 if cible == "courroie" else 0.05, "cliquet" if cible == "tendeur" else "vis")
		_maintien_selon(it_nom, func() -> float:
			var k := int(e.cr.k)
			return 0.6 if k == 0 and not bool(e.cr.sch) else float(COURROIE[mini(k, 6)][2]))
