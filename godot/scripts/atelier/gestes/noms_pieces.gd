class_name NomsPieces
extends Node
## Viser une pièce la nomme, l'explique et permet de l'inspecter (js/46 buildBayNames et inspections) : sous le capot ouvert, sous la
## voiture levée, aux roues. E dit à quoi elle sert ; si elle fait partie des pièces de l'atelier, elle est aussi inspectée (usure,
## anomalie : quatre minutes, un peu d'expérience en diagnostic). Ces points sont « secondaires » : un geste possible passe avant.
## Points `voir:<ordre>:<ancre>`, sur les voitures au travail proches du joueur.

const PRES := 8.0
## ancre de la carrosserie → [nom, à quoi elle sert, pièce de l'atelier ou "", rayon]
const BAIE := {
	"battery": ["Batterie", "stocke l'énergie : elle alimente le démarreur. Borne rouge = plus, noire = moins.", "batterie", 0.1],
	"airbox": ["Boîte à air", "contient le filtre à air : l'air aspiré y est nettoyé avant le moteur.", "filtre_air", 0.1],
	"coolant": ["Vase d'expansion", "liquide de refroidissement : niveau entre MINI et MAXI, moteur froid. Ne jamais ouvrir le bouchon à chaud.", "", 0.07],
	"washer": ["Bocal de lave-glace", "eau additionnée de produit lave-glace, à compléter au besoin.", "", 0.07],
	"brakeFluid": ["Bocal de liquide de frein", "le niveau baisse avec l'usure des plaquettes ; le liquide se change tous les deux ans.", "liquide_frein", 0.07],
	"radiator": ["Radiateur", "refroidit le liquide avec l'air de la route, ou celui du motoventilateur à l'arrêt.", "radiateur", 0.15],
	"alternator": ["Alternateur", "entraîné par la courroie, il recharge la batterie et alimente la voiture moteur tournant.", "alternateur", 0.08],
	"starter": ["Démarreur", "lance le moteur en entraînant la couronne du volant.", "demarreur", 0.08],
	"inj": ["Injecteurs", "pulvérisent le carburant, cylindre par cylindre, à la quantité calculée.", "injecteurs", 0.08],
	"egr": ["Vanne EGR", "réinjecte une partie des gaz d'échappement à l'admission pour limiter les oxydes d'azote.", "vanne_egr", 0.06],
	"turbo": ["Turbocompresseur", "l'échappement fait tourner sa turbine, qui comprime l'air admis : plus d'air, plus de puissance.", "turbo", 0.09],
	"thermo": ["Boîtier de thermostat", "envoie le liquide chaud vers le radiateur, une fois le moteur à température.", "thermostat", 0.06],
	"wpump": ["Pompe à eau", "fait circuler le liquide de refroidissement.", "pompe_eau", 0.07],
	"maf": ["Débitmètre d'air", "mesure la masse d'air aspirée : le calculateur en déduit le carburant.", "debitmetre", 0.05],
	"ckp": ["Capteur de régime vilebrequin", "lit la position du vilebrequin sur la cible du volant. Sans lui, pas de démarrage.", "capteur_pmh", 0.05],
	"cmp": ["Capteur d'arbre à cames", "repère la phase du cycle pour l'injection.", "capteur_arbre", 0.05],
	"ect": ["Sonde de température d'eau", "pilote l'enrichissement à froid et le ventilateur.", "sonde_temp", 0.05],
	"valveCover": ["Couvre-culasse", "ferme le haut du moteur, au-dessus des soupapes ; son joint retient l'huile.", "joint_cc", 0.1],
	"pulley": ["Poulie de vilebrequin", "amortit les vibrations et entraîne la courroie.", "", 0.07],
	"belt": ["Courroie d'accessoires", "entraîne alternateur, pompe à eau et climatisation.", "courroie_acc", 0.08],
	"timing": ["Carter de distribution", "protège la courroie ou la chaîne qui synchronise vilebrequin et arbres à cames.", "courroie_dist", 0.09],
}
## Dessous : pièce du châssis → [nom, à quoi elle sert].
const CHASSIS := {
	"amort": ["Amortisseur", "freine les rebonds du ressort : la roue reste au sol."],
	"rotule": ["Rotule", "articule le bras de suspension et le porte-moyeu."],
	"roulement": ["Roulement de roue", "laisse tourner le moyeu ; usé, il gronde avec la vitesse."],
	"cardan": ["Cardan", "transmet le couple de la boîte à la roue, même braquée."],
	"catalyseur": ["Catalyseur", "transforme les gaz les plus nocifs en vapeur d'eau, gaz carbonique et azote."],
	"fap": ["Filtre à particules", "retient les suies d'un diesel et les brûle en roulant."],
	"sonde_lambda": ["Sonde lambda", "mesure l'oxygène de l'échappement pour régler le mélange."],
	"pompe_carburant": ["Pompe à carburant", "envoie le carburant du réservoir au moteur."],
}

var jeu: Jeu
var _poses := {}                 ## id d'ordre → {voiture, noeuds}
var _t := 0.0


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or jeu.atelier == null:
		return
	_t = 0.5
	var a := jeu.atelier
	var vus := {}
	if jeu.mode == "pieton":
		for o: Dictionary in a.ordres:
			var v := a.voiture_de(o)
			if o.get("etat", "") == "travail" and v and v.global_position.distance_to(jeu.pieton.global_position) < PRES:
				vus[o.id] = true
				if not _poses.has(o.id) or _poses[o.id].voiture != v:
					_retirer(o.id)
					_poser(o, v)
	for id: String in _poses.keys():
		if not vus.has(id):
			_retirer(id)


func _exit_tree() -> void:
	for id: String in _poses.keys():
		_retirer(id)


func _retirer(id: String) -> void:
	if not _poses.has(id):
		return
	jeu.interactions.retirer_par_nom("voir:%s:" % id)
	for n: Variant in _poses[id].noeuds:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_poses.erase(id)


func _poser(o: Dictionary, v: Voiture) -> void:
	var c := v.carrosserie
	var l := []
	_poses[o.id] = {"voiture": v, "noeuds": l}
	var a := jeu.atelier
	var point := func(cle: String, p: Vector3, nom: String, role: String, piece: String, rayon: float, visible: Callable) -> void:
		var n := Node3D.new()
		c.suspendu.add_child(n)
		n.position = p
		l.append(n)
		var id := piece if piece != "" and (o.parts as Dictionary).has(piece) and not o.parts[piece].has("na") else ""
		var it := Interactif.creer("voir:%s:%s" % [o.id, cle], n, ("Inspecter · %s" if id != "" else "Observer · %s") % nom, func() -> void:
			var texte := "%s : %s" % [nom, role]
			if id != "":
				var r := a.inspecter(o, id)
				if r == "":
					texte += "\n%s." % a.texte_inspection(o, id).trim_suffix(".")
			Interface.notifier(texte, "attention" if id != "" and float(o.parts[id].get("u", 0)) >= 75.0 and not bool(Catalogues.piece(id).get("hid", false)) else "info"))
		it.visible = func() -> bool: return bool(visible.call()) and not (id != "" and (o.rem as Dictionary).has(id))
		it.secondaire = true
		it.rayon = rayon
		jeu.interactions.ajouter(it)
	var capot := func() -> bool: return int(o.st.capot) == 1
	for k: String in BAIE:
		var p := c.ancre(k)
		if k == "turbo" and not str((c.modele.car.get("eng", {}) as Dictionary).get("asp", "")).contains("turbo"):
			continue                     # moteur atmosphérique
		if p != Vector3.INF:
			point.call(k, p + Vector3(0, 0.03, 0), BAIE[k][0], BAIE[k][1], BAIE[k][2], BAIE[k][3], capot)
	var leve := func() -> bool: return a.leve(o)
	for pc: Dictionary in (c.modele.get("chassis", {}) as Dictionary).get("pieces", []):
		if CHASSIS.has(pc.id):
			point.call("%s%d" % [pc.id, int(pc.i)], (pc.piv as Vector3) + (c.suspendu.get_node("Modele") as Node3D).position, CHASSIS[pc.id][0], CHASSIS[pc.id][1], pc.id, 0.08, leve)
	for i in 4:
		var m := c.ancre(["hubFL", "hubFR", "hubRL", "hubRR"][i])
		var rt := float((c.modele.roues.av if i < 2 else c.modele.roues.ar).rt)
		var ax := "av" if i < 2 else "ar"
		var s := 1.0 if i % 2 == 0 else -1.0
		point.call("pneu%d" % i, m + Vector3(s * 0.08, rt * 0.86, 0), "Pneu", "sa gomme fait toute l'adhérence : la limite légale est de 1,6 mm de rainure.", "pneus", 0.07, func() -> bool: return c.jantes[i].visible)
		var nue := func() -> bool: return not c.jantes[i].visible
		point.call("disque%d" % i, m + Vector3(0, -0.07, 0), "Disque de frein", "les plaquettes le pincent pour ralentir la roue.", "disq_" + ax, 0.07, nue)
		point.call("plaq%d" % i, m + Vector3(0, 0.12, 0.05), "Plaquettes de frein", "leur garniture s'use à la place du disque.", "plaq_" + ax, 0.06, nue)
