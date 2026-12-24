class_name GestesTuning
extends Node3D
## Les commandes de tuning faites à la main (js/58 §8 donne les étapes ; ici chaque étape devient quelques gestes sur la voiture).
## Pour l'étape en cours de chaque commande au poste : des points à viser (E, ou la vue rapprochée), dans l'ordre des rangs ; quand
## tous sont faits, l'étape est faite (`ClientsTuning.etape` : pièce prise au stock, temps, qualité, facture : rien ne change).
## Le bouton « Faire : … » du panneau reste, et il est le seul moyen quand `atelier.gestes_detailles` est faux.
##   roues, pneus, freins, suspension : écrous, chandelles, roues, pièces, couple · échappement : colliers et ligne, dessous ·
##   turbo, admission : baie moteur, capot ouvert · cartographie : valise, sangles du banc · peinture : ponçage, apprêt, deux couches
##   au pistolet, cuisson, polissage, panneau par panneau · le reste : fixations, dépose, pose.
## L'aspect de la voiture se déduit de l'étape : on peut mélanger gestes et boutons. Les gestes faits d'une étape entamée
## sont gardés avec la commande (`faits`) : après un chargement, elle reprend où elle en était.

const PREFIXE := "prepa:"
const PRES := 15.0
const LEVEE := 0.42                 ## m, voiture sur chandelles
const COINS := ["avant gauche", "avant droite", "arrière gauche", "arrière droite"]
const MOYEUX := ["hubFL", "hubFR", "hubRL", "hubRR"]
const FAMILLES := {"susp": "susp", "brakes": "freins", "tyres": "pneus", "exh": "echap", "tips": "echap", "boost": "turbo", "adm": "admission", "inter": "admission", "ecu": "ecu"}
const SUR_CHANDELLES := ["roues", "susp", "freins", "pneus", "echap"]
const DESSOUS := ["clutch", "fly", "gear", "lsd", "arb", "neon"]
const RESSORTS := [0xd02a20, 0xb4bcc6, 0x838b95]     ## couleurs du châssis (scripts/voitures/chassis.gd) : ressorts arrière…
const AMORTISSEURS := [0x4a5664, 0xd2d6da]            ## … corps et tige des amortisseurs
const SILENCIEUX := [0x9b9a92]
const SORTIE := [0xdfe2e5]
const PARTOUT := AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
const TERNE := 0.3                   ## brillant de la peinture sèche avant le polissage
const APPRET := Color(0.52, 0.53, 0.54)

var jeu: Jeu
var travaux := {}                   ## id de commande → travail en cours
var autre_joueur: Callable          ## à deux, chez l'hôte : où est l'invité (Vector3.INF : pas à pied)
var recus := {}                     ## à deux, chez l'invité : id → {i: étape, f: gestes faits, ouvert} (TuningADeux)
var _jet: CPUParticles3D


## Famille de gestes d'une étape.
static func famille(o: Dictionary, s: Dictionary) -> String:
	var it: Dictionary = o.items[int(s.i)]
	match str(it.k):
		"wheels":
			return "roues"
		"paint":
			return "peinture"
		"wrap":
			return "film"
	return FAMILLES.get(str(ReglesTuning.piece(it.id).slot), "fixations")


func _clients() -> ClientsTuning:
	var t := Tuning.de(jeu)
	return t.clients if t else null


func _process(delta: float) -> void:
	var c := _clients()
	if c == null or jeu.atelier == null:
		return
	var vus := {}
	for o: Dictionary in c.commandes:
		if o.get("status", "") != "wip" or c.finie(o) or not jeu.atelier.gestes_detailles:
			continue
		var v := c.voiture_de(o)
		if v == null or not is_instance_valid(v):
			continue
		var w: Dictionary = travaux.get(o.id, {})
		var recu: Dictionary = recus.get(o.id, {})
		if Partie.invite and (not recu.get("ouvert", false) or int(recu.i) != int(o.step)):
			continue                        # l'hôte ne l'a pas (encore) ouverte
		var bon: bool = not w.is_empty() and is_same(w.o, o) and int(w.i) == int(o.step) and w.voiture == v
		if not bon:
			if not _quelqu_un_pres(v) or _en_route(c, o, v):
				if not w.is_empty():
					_fermer(o.id)
				continue
			if not w.is_empty():
				_fermer(o.id)
			_ouvrir(o, v)
		if Partie.invite:
			_accorder(o.id, recu.f)
		vus[o.id] = true
	for id: String in travaux.keys():
		if not vus.has(id):
			_fermer(id)
	for w: Dictionary in travaux.values():
		_animer(w, delta)
	_pistolet()


func _quelqu_un_pres(v: Voiture) -> bool:
	if jeu.mode == "pieton" and jeu.pieton.global_position.distance_to(v.global_position) <= PRES:
		return true
	return autre_joueur.is_valid() and (autre_joueur.call() as Vector3).distance_to(v.global_position) <= PRES


## Gestes faits de l'étape en cours, par numéro (à deux).
func faits(id: String) -> Array:
	var l: Array = travaux.get(id, {}).get("points", [])
	return range(l.size()).filter(func(i: int) -> bool: return l[i].fait)


## Invité : met l'étape dans l'état que montre l'hôte.
func _accorder(id: String, f: Array) -> void:
	var w: Dictionary = travaux[id]
	if range(w.points.size()).any(func(i: int) -> bool: return w.points[i].fait and not i in f):
		var o: Dictionary = w.o                 # l'hôte l'a reprise au début
		var v: Voiture = w.voiture
		_fermer(id)
		_ouvrir(o, v)
		w = travaux[id]
	for i: int in f:
		if i >= 0 and i < w.points.size() and not w.points[i].fait:
			w.points[i].fait = true
			if (w.points[i].effet as Callable).is_valid():
				w.points[i].effet.call()


## La voiture n'est pas encore à son poste : elle y roule, ou elle y sera posée à l'image suivante (chargement).
func _en_route(c: ClientsTuning, o: Dictionary, v: Voiture) -> bool:
	var l := c.postes(o.zone)
	return l.is_empty() or c.en_manoeuvre(o) or v.global_position.distance_to(l[mini(int(o.slot), l.size() - 1)].pos) > 1.0


func _exit_tree() -> void:
	for id: String in travaux.keys():
		_fermer(id)


# ═══════════ Un travail ═══════════

func _ouvrir(o: Dictionary, v: Voiture) -> void:
	var s: Dictionary = o.steps[int(o.step)]
	var fam := famille(o, s)
	var w := {"o": o, "i": int(o.step), "s": s, "fam": fam, "voiture": v, "sol": v.global_position.y, "haut": 0.0, "cible": 0.0, "capot": 0.0, "capot_cible": 0.0,
		"points": [], "noeuds": [], "roues_sol": [], "pieces": {}, "apercu": false, "groupe": Node3D.new(), "decor": Node3D.new()}
	travaux[o.id] = w
	(w.groupe as Node3D).name = "GestesTuning"
	v.carrosserie.add_child(w.groupe)
	add_child(w.decor)
	(w.decor as Node3D).global_transform = Transform3D(Basis(Vector3.UP, v.global_rotation.y), Vector3(v.global_position.x, w.sol, v.global_position.z))
	if fam in SUR_CHANDELLES:
		_chandelles(w)
	match fam:
		"roues", "pneus", "susp", "freins":
			_etape_roues(w)
		"echap":
			_etape_echappement(w)
		"turbo", "admission":
			_etape_moteur(w)
		"ecu":
			_etape_cartographie(w)
		"peinture", "film":
			_etape_peinture(w)
		_:
			_etape_fixations(w)
	_reprendre(w)
	w.haut = w.cible
	w.capot = w.capot_cible
	_appliquer(w)


## Refait d'un coup les gestes déjà faits de cette étape (partie rechargée, joueur parti puis revenu). Chez l'invité, l'hôte les dit.
func _reprendre(w: Dictionary) -> void:
	var d: Dictionary = (w.o as Dictionary).get("faits", {})
	if Partie.invite or d.is_empty() or int(d.i) != int(w.i) or (d.f as Array).size() >= (w.points as Array).size():
		return
	for x: Variant in d.f:
		var k := int(x)
		if k < (w.points as Array).size() and not w.points[k].fait:
			w.points[k].fait = true
			if (w.points[k].effet as Callable).is_valid():
				w.points[k].effet.call()


func _fermer(id: String) -> void:
	var w: Dictionary = travaux.get(id, {})
	travaux.erase(id)
	if w.is_empty():
		return
	jeu.interactions.retirer_par_nom(PREFIXE + id + ":")
	for p: Dictionary in w.points:              # leurs effets tiennent l'étape, qui les tient : sans cela, elle ne partirait jamais
		p.effet = Callable()
	for n: String in ["groupe", "decor"]:       # la partie vient peut-être d'être rechargée : ils peuvent avoir disparu avec la voiture
		if is_instance_valid(w[n]):
			(w[n] as Node).queue_free()
	var v: Variant = w.voiture
	if v == null or not is_instance_valid(v) or (v as Voiture).is_queued_for_deletion():
		return
	var voiture := v as Voiture
	voiture.hauteur_imposee = NAN
	var c := voiture.carrosserie
	c.reunir_chassis()
	c.montrer_sortie(true)
	c.regler_capot(0.0)
	for i in 4:
		c.jantes[i].visible = true
		if i < c.freins.size():
			c.freins[i].visible = true
	if w.apercu:
		RenduTuning.appliquer(c, w.o.cfg)


func _animer(w: Dictionary, delta: float) -> void:
	w.haut = move_toward(w.haut, w.cible, delta * 0.35)
	w.capot = move_toward(w.capot, w.capot_cible, delta * 1.6)
	_appliquer(w)


func _appliquer(w: Dictionary) -> void:
	var v: Voiture = w.voiture
	v.hauteur_imposee = float(w.sol) + float(w.haut) if w.haut > 0.001 else NAN
	if w.capot_cible > 0.0 or w.capot > 0.0:
		v.carrosserie.regler_capot(w.capot)
	var pieds: Variant = w.pieces.get("chandelles")
	if pieds:
		(pieds as Node3D).visible = w.haut > 0.05
		(pieds as Node3D).scale.y = maxf(0.2, float(w.haut) / LEVEE)


## Un geste : `rang` ordonne (les points d'un rang apparaissent quand le précédent est fini) ; `zone` sert à la vue rapprochée.
func _point(w: Dictionary, rang: int, zone: String, cle: String, pos: Vector3, lab: String, duree: float, son := "cliquet", outil := "", effet := Callable(), rayon := 0.09) -> void:
	var n := Node3D.new()
	(w.groupe as Node3D).add_child(n)
	n.position = pos
	var p := {"rang": rang, "fait": false, "lab": lab, "effet": effet}
	(w.points as Array).append(p)
	var numero := (w.points as Array).size() - 1
	var it := Interactif.creer("%s%s:%s:%s" % [PREFIXE, w.o.id, zone, cle], n, lab, func() -> void:
		p.fait = true
		if effet.is_valid():
			effet.call()
		_noter(w, numero)
		_avancer(w), duree)
	it.visible = func() -> bool: return not p.fait and rang == _rang(w)
	it.raison = _raison.bind(w)
	it.son = son
	it.rayon = rayon
	it.portee = 3.0
	it.set_meta("outil", outil)
	Outillage.garder(jeu, it, str(w.o.mdl))
	jeu.interactions.ajouter(it)


static func _rang(w: Dictionary) -> int:
	var r := 1 << 20
	for p: Dictionary in w.points:
		if not p.fait:
			r = mini(r, int(p.rang))
	return r


func _raison(w: Dictionary) -> String:
	if absf(float(w.haut) - float(w.cible)) > 0.01:
		return "Voiture en mouvement…"
	if w.s.has("piece") and not Partie.invite:      # chez un ami, c'est lui qui connaît le stock du lieu
		var id := Catalogues.TUNE + str(w.s.piece)
		var st := jeu.atelier.stock
		if st.qte(w.o.zone, id) < 1:
			var nom := str(ReglesTuning.piece(w.s.piece).nom)
			return "« %s » n'est pas encore livrée." % nom if st.en_commande(w.o.zone, id) > 0 else "« %s » manque au stock : commandez-la (fiche de la commande)." % nom
	return ""


func _noter(w: Dictionary, numero: int) -> void:
	var o: Dictionary = w.o
	if int((o.get("faits", {}) as Dictionary).get("i", -1)) != int(w.i):
		o["faits"] = {"i": int(w.i), "f": []}
	(o.faits.f as Array).append(numero)


func _avancer(w: Dictionary) -> void:
	if (w.points as Array).any(func(p: Dictionary) -> bool: return not p.fait):
		return
	var c := _clients()
	var o: Dictionary = w.o
	o.erase("faits")
	var r := c.etape(o, int(w.i))
	if not r.ok:       # ne devrait pas arriver : la pièce est vérifiée avant le premier geste
		Interface.notifier(str(r.msg), "attention")
		_fermer(o.id)
		return
	w.apercu = w.fam in ["peinture", "film"] and w.s.kind != "prep"      # l'apprêt reste ; sinon la vraie peinture revient à la fermeture
	if r.get("banc", false) and jeu.atelier.qui != "g":      # fait par l'invité : pas de fenêtre chez l'hôte
		var vue := Interface.panneau_actif()
		if vue is VueAtelier:
			(vue as VueAtelier).quitter()
		PanneauxClientsTuning.cartographie(c, o)
	elif c.finie(o):
		Interface.notifier("La %s de %s est prête : rendez-la depuis son poste de travail." % [o.nom, o.client], "bien")
	else:
		Interface.notifier("%s : fait. Ensuite : %s." % [w.s.txt, str(o.steps[int(o.step)].txt).to_lower()], "bien")


## La modification de l'étape se voit dès qu'elle est en place, sans attendre la fin.
func _apercu(w: Dictionary) -> void:
	w.apercu = true
	RenduTuning.appliquer((w.voiture as Voiture).carrosserie, ReglesTuning.appliquer(w.o.cfg, w.o.items[int(w.s.i)]))


## Ligne de la fiche de travail : gestes restants de l'étape la plus proche.
func texte_fiche() -> String:
	var l: Array[String] = []
	for w: Dictionary in travaux.values():
		var faits := (w.points as Array).filter(func(p: Dictionary) -> bool: return p.fait).size()
		var suivant := ""
		var rang := _rang(w)
		for p: Dictionary in w.points:
			if not p.fait and int(p.rang) == rang:
				suivant = p.lab
				break
		l.append("[color=#fbb83f]▶ %s[/color] (%d/%d)\n   %s" % [w.s.txt, faits, (w.points as Array).size(), suivant])
	return "\n".join(l)


## Voiture dont un point de gestes dépend (vue rapprochée).
func voiture_du_point(nom: String) -> Voiture:
	var w: Dictionary = travaux.get(nom.get_slice(":", 1), {})
	return w.voiture if not w.is_empty() and is_instance_valid(w.voiture) else null


static func de(p_jeu: Jeu) -> GestesTuning:
	return p_jeu.get_node_or_null("GestesTuning") as GestesTuning


# ═══════════ Roues, pneus, freins, suspension ═══════════

func _chandelles(w: Dictionary) -> void:
	var g := Node3D.new()
	(w.decor as Node3D).add_child(g)
	var c := (w.voiture as Voiture).carrosserie
	var acier := Outils3D.materiau(Color(0.75, 0.12, 0.1), 0.5, 0.4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-0.27, 0.27]:
			var p := Vector3(sx * c.W * 0.36, 0, sz * c.WB)
			Outils3D.boite(g, Vector3(0.26, 0.04, 0.26), p + Vector3(0, 0.02, 0), acier)
			Outils3D.cylindre(g, 0.035, 0.5, p + Vector3(0, 0.27, 0), acier, 8)
			Outils3D.boite(g, Vector3(0.12, 0.05, 0.12), p + Vector3(0, 0.53, 0), Outils3D.materiau(Color(0.2, 0.2, 0.22), 0.6, 0.6))
	g.visible = false
	w.pieces["chandelles"] = g


static func _cote(i: int) -> float:
	return 1.0 if i % 2 == 0 else -1.0


func _moyeu(w: Dictionary, i: int, dehors := 0.12) -> Vector3:
	return (w.voiture as Voiture).carrosserie.ancre(MOYEUX[i]) + Vector3(_cote(i) * dehors, 0, 0)


func _lever(w: Dictionary, rang: int) -> void:
	var c := (w.voiture as Voiture).carrosserie
	_point(w, rang, "dessous", "cric", Vector3(c.W * 0.46, 0.25, -c.WB * 0.12), "Lever la voiture sur chandelles", 1.4, "pont", "cric", func() -> void: w.cible = LEVEE, 0.2)


func _redescendre(w: Dictionary, rang: int) -> void:
	var c := (w.voiture as Voiture).carrosserie
	_point(w, rang, "dessous", "cric", Vector3(c.W * 0.46, 0.25, -c.WB * 0.12), "Redescendre la voiture", 1.2, "pont", "cric", func() -> void: w.cible = 0.0, 0.2)


## Roue posée au sol à côté de la voiture ; elle prend l'aspect de la roue de la voiture (jante d'origine ou neuve).
func _roue_sol(w: Dictionary, i: int) -> MeshInstance3D:
	var c := (w.voiture as Voiture).carrosserie
	while (w.roues_sol as Array).size() < 4:
		var m := MeshInstance3D.new()
		m.visible = false
		(w.decor as Node3D).add_child(m)
		(w.roues_sol as Array).append(m)
	var mi: MeshInstance3D = w.roues_sol[i]
	var modele := c.jantes[i].find_child("Roue", true, false) as MeshInstance3D
	if modele:
		mi.mesh = modele.mesh
		mi.set_surface_override_material(1, modele.get_surface_override_material(1))
	var p := _moyeu(w, i, 0.85)
	mi.position = Vector3(p.x, float((c.modele.roues.av if i < 2 else c.modele.roues.ar).rt) + 0.01, p.z)
	mi.rotation = Vector3(0, 0.0 if _cote(i) > 0.0 else PI, 0)
	mi.rotate_object_local(Vector3.FORWARD, 0.07)
	return mi


func _roue_posee(w: Dictionary, i: int, posee: bool) -> void:
	(w.voiture as Voiture).carrosserie.jantes[i].visible = posee
	_roue_sol(w, i).visible = not posee


func _etape_roues(w: Dictionary) -> void:
	var c := (w.voiture as Voiture).carrosserie
	var fam: String = w.fam
	var kind: String = w.s.kind
	if fam == "susp":
		w.pieces["chassis"] = c.separer_chassis(["amort"])
		for i in 4:
			w.pieces["neuf%d" % i] = _combine(w, i)
	match kind:
		"dep":
			_etat_corner(w, "vieux")
			for i in 4:
				_point(w, 0, "roue%d" % i, "desserrer", _moyeu(w, i), "Desserrer les écrous de la roue %s" % COINS[i], 1.0, "cliquet", "boulonneuse", Callable(), 0.16)
			_lever(w, 1)
			for i in 4:
				_point(w, 2, "roue%d" % i, "deposer", _moyeu(w, i), "Déposer la roue %s" % COINS[i], 0.9, "vis", "à la main", _roue_posee.bind(w, i, false), 0.22)
				if fam == "susp":
					_point(w, 3, "roue%d" % i, "fixation", _moyeu(w, i, -0.12) + Vector3(0, 0.12, 0), "Dévisser les fixations du combiné %s" % COINS[i], 0.9, "cliquet", "cliquet")
					_point(w, 4, "roue%d" % i, "combine", _moyeu(w, i, -0.12) + Vector3(0, 0.25, 0), "Déposer le combiné %s (ressort comprimé)" % COINS[i], 1.2, "vis", "compresseur de ressort", _corner.bind(w, i, ""))
				elif fam == "freins":
					_point(w, 3, "roue%d" % i, "vis", _moyeu(w, i, -0.05) + Vector3(0, 0.12, 0), "Dévisser l'étrier %s" % COINS[i], 0.9, "cliquet", "cliquet")
					_point(w, 4, "roue%d" % i, "disque", _moyeu(w, i, 0.0), "Déposer l'étrier et le disque %s" % COINS[i], 1.0, "vis", "à la main", _corner.bind(w, i, ""))
		"pose":
			w.cible = LEVEE
			if fam != "susp":
				_apercu(w)
			_etat_corner(w, "")
			for i in 4:
				_roue_posee(w, i, false)
				if fam == "susp":
					_point(w, 0, "roue%d" % i, "combine", _moyeu(w, i, -0.12) + Vector3(0, 0.25, 0), "Monter le combiné neuf %s" % COINS[i], 1.3, "vis", "à la main", _corner.bind(w, i, "neuf"))
					_point(w, 1, "roue%d" % i, "fixation", _moyeu(w, i, -0.12) + Vector3(0, 0.12, 0), "Visser les fixations du combiné %s" % COINS[i], 0.9, "cliquet", "clé dynamométrique")
				elif fam == "freins":
					_point(w, 0, "roue%d" % i, "disque", _moyeu(w, i, 0.0), "Monter le disque et l'étrier neufs %s" % COINS[i], 1.2, "vis", "à la main", _corner.bind(w, i, "neuf"))
					_point(w, 1, "roue%d" % i, "vis", _moyeu(w, i, -0.05) + Vector3(0, 0.12, 0), "Visser l'étrier %s" % COINS[i], 0.9, "cliquet", "clé dynamométrique")
				else:
					var sol := (w.roues_sol[i] as Node3D).position
					_point(w, 0, "roue%d" % i, "pneu", sol - Vector3(0, LEVEE, 0), "Monter le pneu sur la jante %s" % COINS[i] if fam == "roues" else "Monter le pneu sport %s" % COINS[i], 1.6, "vis", "machine à pneus", Callable(), 0.3)
				_point(w, 2, "roue%d" % i, "reposer", _moyeu(w, i), "Reposer la roue %s" % COINS[i], 0.9, "vis", "à la main", _roue_posee.bind(w, i, true), 0.22)
		"reg":
			w.cible = LEVEE
			_etat_corner(w, "neuf")
			for i in 4:
				if fam == "susp":
					_point(w, 0, "roue%d" % i, "regler", _moyeu(w, i, -0.1) + Vector3(0, 0.2, 0), "Contrôler et régler le combiné %s" % COINS[i], 0.8, "cliquet", "clé à ergot")
				elif fam in ["roues", "pneus"]:
					_point(w, 0, "roue%d" % i, "equilibrer", _moyeu(w, i), "Équilibrer la roue %s" % COINS[i], 0.8, "vis", "masses et équilibreuse", Callable(), 0.18)
			_redescendre(w, 1)
			for i in 4:
				_point(w, 2, "roue%d" % i, "couple", _moyeu(w, i), "Serrer la roue %s au couple, en étoile" % COINS[i], 1.1, "cliquet", "clé dynamométrique", Callable(), 0.16)
			if fam == "freins":
				_point(w, 3, "habitacle", "pedale", c.ancre("cabin") + Vector3(0, -0.45, 0.6), "Pomper la pédale de frein", 1.6, "vis", "au pied", Callable(), 0.15)


## Ce qu'on voit derrière les quatre roues : pièces d'origine, rien, ou pièces neuves.
func _etat_corner(w: Dictionary, etat: String) -> void:
	for i in 4:
		_corner(w, i, etat)


func _corner(w: Dictionary, i: int, etat: String) -> void:
	var c := (w.voiture as Voiture).carrosserie
	if w.fam == "freins" and i < c.freins.size():
		c.freins[i].visible = etat != ""
	if w.fam != "susp":
		return
	if i >= 2 and etat != "vieux" and not w.pieces.has("sans%d" % i):       # à l'arrière, ressort et amortisseur font partie du châssis
		w.pieces["sans%d" % i] = true
		var m := _moyeu(w, i, 0.0)
		c.retirer_du_chassis("suspension_ar:%d" % i, RESSORTS + AMORTISSEURS, AABB(Vector3(m.x - _cote(i) * 0.13 - 0.17, m.y - 0.12, m.z - 0.22), Vector3(0.34, 0.6, 0.45)))
	(w.pieces["neuf%d" % i] as Node3D).visible = etat == "neuf"
	var d: Dictionary = (w.pieces.chassis as Dictionary).get("amort:%d" % i, {})
	if not d.is_empty():
		(d.usee as Node3D).visible = etat == "vieux"
		(d.neuve as Node3D).visible = false


## Ressort hélicoïdal et amortisseur neufs d'un coin.
func _combine(w: Dictionary, i: int) -> Node3D:
	var n := Node3D.new()
	(w.groupe as Node3D).add_child(n)
	n.position = _moyeu(w, i, -0.13) + Vector3(0, 0.05, 0)
	n.rotation.z = _cote(i) * 0.13
	n.visible = false
	var corps := Outils3D.materiau(Color(0.85, 0.65, 0.1), 0.4, 0.5)
	var tige := Outils3D.materiau(Color(0.85, 0.86, 0.88), 0.2, 0.9)
	Outils3D.cylindre(n, 0.027, 0.24, Vector3(0, 0.1, 0), corps, 14)
	Outils3D.cylindre(n, 0.012, 0.2, Vector3(0, 0.3, 0), tige, 10)
	for y: float in [0.1, 0.375]:
		Outils3D.cylindre(n, 0.066, 0.012, Vector3(0, y, 0), corps, 18)
	var m := MeshInstance3D.new()
	m.mesh = _helice(0.055, 0.0075, 0.26, 6.0)
	m.material_override = Outils3D.materiau(Color(0.75, 0.09, 0.07), 0.4, 0.3)
	m.position.y = 0.108
	n.add_child(m)
	return n


static func _helice(r: float, fil: float, h: float, tours: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(tours * 16.0)
	const K := 6
	for j in n + 1:
		var a := TAU * tours * j / n
		var dehors := Vector3(cos(a), 0, sin(a))
		var p := dehors * r + Vector3(0, h * j / n, 0)
		for k in K:
			var b := TAU * k / K
			var no := dehors * cos(b) + Vector3.UP * sin(b)
			st.set_normal(no)
			st.add_vertex(p + no * fil)
	for j in n:
		for k in K:
			var q := j * K + k
			var q2 := j * K + (k + 1) % K
			for x: int in [q, q + K, q2, q2, q + K, q2 + K]:
				st.add_index(x)
	return st.commit()


# ═══════════ Échappement ═══════════

func _etape_echappement(w: Dictionary) -> void:
	var c := (w.voiture as Voiture).carrosserie
	var ex := c.ancre("exhaust")
	var y := 0.2
	var fix: Array[Vector3] = [Vector3(ex.x, y, ex.z + 0.62), Vector3(ex.x * 0.7, y, ex.z + 1.2), Vector3(ex.x * 0.7, y, ex.z + 1.9)]
	var embouts: bool = str(w.o.items[int(w.s.i)].id).begins_with("tp")
	var nom := "l'embout" if embouts else "la ligne"
	if embouts:
		fix = [ex + Vector3(0.05, 0.02, 0.12), ex + Vector3(-0.05, 0.02, 0.12)]
	else:
		w.pieces["ligne"] = _ligne(w, ex, fix)
	var deposer := func() -> void:       # un embout part seul ; le silencieux emporte son tube et ses sorties
		if not embouts:
			c.retirer_du_chassis("silencieux", SILENCIEUX + SORTIE, PARTOUT)
		c.montrer_sortie(false)
	if w.s.kind != "dep":
		deposer.call()
	match str(w.s.kind):
		"dep":
			_lever(w, 0)
			for j in fix.size():
				_point(w, 1, "dessous", "collier:%d" % j, fix[j], "Dévisser le collier d'échappement (%d/%d)" % [j + 1, fix.size()], 0.8, "cliquet", "cliquet et dégrippant")
			_point(w, 2, "dessous", "ligne", ex + Vector3(0, 0.05, 0.4), "Déposer l'ancien %s" % ("embout" if embouts else "silencieux"), 1.2, "vis", "à la main", deposer, 0.2)
		"pose":
			w.cible = LEVEE
			_point(w, 0, "dessous", "ligne", ex + Vector3(0, 0.05, 0.4), "Présenter %s neu%s" % [nom, "f" if embouts else "ve"], 1.3, "vis", "à la main", func() -> void:
				_apercu(w)
				c.montrer_sortie(true)
				if w.pieces.has("ligne"):
					(w.pieces.ligne as Node3D).visible = true, 0.2)
			for j in fix.size():
				_point(w, 1, "dessous", "collier:%d" % j, fix[j], "Serrer le collier d'échappement (%d/%d)" % [j + 1, fix.size()], 0.8, "cliquet", "clé dynamométrique")
		"reg":
			w.cible = LEVEE
			c.montrer_sortie(true)
			if w.pieces.has("ligne"):
				(w.pieces.ligne as Node3D).visible = true
			for j in fix.size():
				_point(w, 0, "dessous", "fuite:%d" % j, fix[j], "Chercher une fuite au collier (%d/%d)" % [j + 1, fix.size()], 0.7, "vis", "spray de contrôle")
			_point(w, 1, "dessous", "sortie", ex, "Écouter la sortie, moteur tournant", 1.4, "vis", "à l'oreille", Callable(), 0.15)
			_redescendre(w, 2)


## Ligne inox : tubes, silencieux ovale poli, colliers.
func _ligne(w: Dictionary, ex: Vector3, fix: Array[Vector3]) -> Node3D:
	var n := Node3D.new()
	n.visible = false
	(w.groupe as Node3D).add_child(n)
	var inox := Outils3D.materiau(Color(0.78, 0.77, 0.74), 0.22, 0.95)
	var pts: Array[Vector3] = [ex + Vector3(0, 0.05, 0.02), ex + Vector3(0, 0.06, 0.1), fix[0], fix[1], fix[2]]
	for k in range(2, 4):
		var d := pts[k + 1] - pts[k]
		var t := Outils3D.cylindre(n, 0.032, d.length(), (pts[k] + pts[k + 1]) * 0.5, inox, 14)
		t.basis = Basis(Quaternion(Vector3.UP, d.normalized()))
	var pot := Outils3D.cylindre(n, 0.1, 0.42, ex + Vector3(0, 0.06, 0.34), inox, 24)
	pot.rotation.x = PI * 0.5
	pot.scale = Vector3(1.35, 1.0, 0.8)
	Outils3D.cylindre(n, 0.036, 0.2, ex + Vector3(0, 0.05, 0.06), inox, 16).rotation.x = PI * 0.5
	for f in fix:
		Outils3D.cylindre(n, 0.041, 0.035, f, Outils3D.materiau(Color(0.35, 0.36, 0.38), 0.4, 0.8), 14).rotation.x = PI * 0.5
	return n


# ═══════════ Turbo, admission ═══════════

func _etape_moteur(w: Dictionary) -> void:
	var c := (w.voiture as Voiture).carrosserie
	w.capot_cible = 1.0
	var turbo: bool = w.fam == "turbo"
	var id := str(w.o.items[int(w.s.i)].id)
	var o := c.ancre("turbo") if turbo else (c.ancre("radiator") + Vector3(0, 0.12, 0) if id == "inter" else c.ancre("airbox"))
	if o == Vector3.INF:
		o = c.ancre("bay") + Vector3(0.1, 0.5, 0)
	var nom: String = "le compresseur" if id == "cmp" else ("le turbo" if turbo else ("l'intercooler" if id == "inter" else "la boîte à air"))
	var piece := _turbo(w, o) if turbo else _boite_air(w, o, id == "inter")
	var fix: Array[Vector3] = [o + Vector3(-0.07, 0.05, 0.05), o + Vector3(0.07, 0.05, 0.05), o + Vector3(-0.07, 0.05, -0.05), o + Vector3(0.07, 0.05, -0.05)]
	var durites: Array[Vector3] = [o + Vector3(0.15, 0.07, 0), o + Vector3(-0.15, 0.07, 0)]
	match str(w.s.kind):
		"dep":
			for j in 2:
				_point(w, 0, "moteur", "durite:%d" % j, durites[j], "Desserrer le collier de durite (%d/2)" % (j + 1), 0.7, "cliquet", "tournevis", Callable(), 0.05)
			for j in 4:
				_point(w, 1, "moteur", "ecrou:%d" % j, fix[j], "Dévisser l'écrou de fixation (%d/4)" % (j + 1), 0.6, "cliquet", "cliquet", Callable(), 0.04)
			_point(w, 2, "moteur", "piece", o + Vector3(0, 0.05, 0), "Déposer l'ancien collecteur" if turbo else "Déposer l'ancienne admission", 1.3, "vis", "à la main", Callable(), 0.12)
		"pose":
			_point(w, 0, "moteur", "piece", o + Vector3(0, 0.05, 0), "Présenter %s" % nom, 1.4, "vis", "à la main", func() -> void: piece.visible = true, 0.12)
			for j in 4:
				_point(w, 1, "moteur", "ecrou:%d" % j, fix[j], "Visser l'écrou de fixation (%d/4)" % (j + 1), 0.6, "cliquet", "clé dynamométrique", Callable(), 0.04)
			for j in 2:
				_point(w, 2, "moteur", "durite:%d" % j, durites[j], "Serrer le collier de durite (%d/2)" % (j + 1), 0.7, "cliquet", "tournevis", Callable(), 0.05)
			if turbo:
				_point(w, 3, "moteur", "huile", o + Vector3(0, 0.13, 0), "Raccorder l'arrivée d'huile", 0.9, "cliquet", "clé plate", Callable(), 0.05)
		"reg":
			piece.visible = true
			if turbo:
				_point(w, 0, "moteur", "huile", o + Vector3(0, 0.13, 0), "Amorcer le circuit d'huile", 1.4, "verse", "seringue d'huile", Callable(), 0.06)
			for j in 2:
				_point(w, 1, "moteur", "fuite:%d" % j, durites[j], "Chercher une fuite à la durite (%d/2)" % (j + 1), 0.7, "vis", "spray de contrôle", Callable(), 0.05)
			_point(w, 2, "moteur", "piece", o + Vector3(0, 0.05, 0), "Contrôler la pression de suralimentation" if turbo or id == "inter" else "Contrôler le débit d'air", 1.4, "vis", "valise de diagnostic", Callable(), 0.12)


## Turbocompresseur : volute froide en aluminium, volute chaude en fonte, corps central, sorties.
func _turbo(w: Dictionary, o: Vector3) -> Node3D:
	var n := Node3D.new()
	(w.groupe as Node3D).add_child(n)
	n.position = o + Vector3(0, 0.06, 0)
	n.visible = false
	var alu := Outils3D.materiau(Color(0.8, 0.81, 0.83), 0.3, 0.85)
	var fonte := Outils3D.materiau(Color(0.33, 0.27, 0.23), 0.75, 0.5)
	for c: Array in [[-0.055, alu], [0.055, fonte]]:
		var t := MeshInstance3D.new()
		var tore := TorusMesh.new()
		tore.inner_radius = 0.026
		tore.outer_radius = 0.078
		tore.rings = 28
		tore.ring_segments = 14
		t.mesh = tore
		t.material_override = c[1]
		t.position.x = c[0]
		t.rotation.z = PI * 0.5
		n.add_child(t)
		var signe := signf(c[0])
		var cone := Outils3D.cylindre(n, 0.034, 0.07, Vector3(signe * 0.105, 0, 0), c[1], 18)
		cone.rotation.z = PI * 0.5
		Outils3D.cylindre(n, 0.024, 0.1, Vector3(float(c[0]), 0.0, 0.085), c[1], 14).rotation.x = PI * 0.5
	Outils3D.cylindre(n, 0.034, 0.08, Vector3.ZERO, fonte, 16).rotation.z = PI * 0.5
	Outils3D.cylindre(n, 0.007, 0.09, Vector3(0, 0.07, 0), Outils3D.materiau(Color(0.75, 0.2, 0.15), 0.4, 0.6), 8)
	return n


func _boite_air(w: Dictionary, o: Vector3, echangeur: bool) -> Node3D:
	var n := Node3D.new()
	(w.groupe as Node3D).add_child(n)
	n.position = o + Vector3(0, 0.05, 0)
	n.visible = false
	var alu := Outils3D.materiau(Color(0.78, 0.8, 0.82), 0.35, 0.8)
	if echangeur:
		Outils3D.boite(n, Vector3(0.52, 0.14, 0.07), Vector3.ZERO, alu)
		for k in 9:
			Outils3D.boite(n, Vector3(0.5, 0.004, 0.078), Vector3(0, -0.06 + k * 0.015, 0), Outils3D.materiau(Color(0.3, 0.31, 0.33), 0.5, 0.6))
	else:
		var cone := Outils3D.cylindre(n, 0.075, 0.16, Vector3(0, 0.02, 0), Outils3D.materiau(Color(0.7, 0.1, 0.08), 0.85), 22)
		cone.rotation.x = PI * 0.5
		(cone.mesh as CylinderMesh).top_radius = 0.045
		Outils3D.cylindre(n, 0.04, 0.12, Vector3(0, 0.02, -0.13), alu, 18).rotation.x = PI * 0.5
	return n


# ═══════════ Cartographie ═══════════

func _etape_cartographie(w: Dictionary) -> void:
	var c := (w.voiture as Voiture).carrosserie
	var prise := c.ancre("cabin") + Vector3(0, -0.25, 0.5)
	match str(w.s.kind):
		"dep":
			_point(w, 0, "habitacle", "prise", prise, "Brancher la valise sur la prise diagnostic", 1.0, "vis", "valise de diagnostic", Callable(), 0.16)
			_point(w, 1, "habitacle", "lire", prise, "Lire et sauvegarder la cartographie d'origine", 2.0, "", "valise de diagnostic", Callable(), 0.16)
		"pose":
			_point(w, 0, "habitacle", "ecrire", prise, "Écrire la nouvelle cartographie", 2.6, "", "valise de diagnostic", Callable(), 0.16)
			_point(w, 1, "habitacle", "contact", prise, "Couper puis remettre le contact", 0.8, "vis", "clé de contact", Callable(), 0.16)
		_:
			for i in 4:
				_point(w, 0, "roue%d" % i, "sangle", _moyeu(w, i, 0.15) + Vector3(0, -0.1, 0), "Tendre la sangle du banc, côté %s" % COINS[i], 0.7, "cliquet", "sangle à cliquet", _sangle.bind(w, i), 0.18)
			_point(w, 1, "habitacle", "essai", prise, "Lancer la voiture sur les rouleaux", 1.2, "", "au volant", Callable(), 0.2)


func _sangle(w: Dictionary, i: int) -> void:
	var a := _moyeu(w, i, 0.02) + Vector3(0, -0.12, 0)
	var b := Vector3(a.x + _cote(i) * 0.45, 0.02, a.z + (0.75 if i < 2 else -0.75))
	var m := Outils3D.boite(w.groupe, Vector3(0.05, 0.008, a.distance_to(b)), (a + b) * 0.5, Outils3D.materiau(Color(0.9, 0.45, 0.05), 0.8))
	m.look_at_from_position(m.global_position, (w.groupe as Node3D).to_global(b), Vector3.UP)


# ═══════════ Peinture en cabine, film ═══════════

## Panneaux de la caisse : [nom, position].
func _panneaux(c: Carrosserie) -> Array:
	var h := float(c.modele.car.get("H", 1.45))
	var avant := c.capot_bord
	return [["le capot", Vector3(0, avant.y + 0.05, avant.z - 0.35)], ["l'aile et les portes gauches", Vector3(c.W * 0.49, 0.72, 0.1)], ["l'arrière", Vector3(0, 0.75, -c.L * 0.47)],
		["l'aile et les portes droites", Vector3(-c.W * 0.49, 0.72, 0.1)], ["le pavillon", Vector3(0, h - 0.05, -0.25)], ["le bouclier avant", Vector3(0, 0.5, c.L * 0.47)]]


func _etape_peinture(w: Dictionary) -> void:
	var c := (w.voiture as Voiture).carrosserie
	var pan := _panneaux(c)
	var film: bool = w.fam == "film"
	var avant: Color = c.mat_caisse.get_shader_parameter("teinte")
	var n := pan.size()
	var serie := func(rang: int, cle: String, verbe: String, duree: float, son: String, outil: String, effet: Callable) -> void:
		for j in n:
			_point(w, rang, "carrosserie", "%s:%d" % [cle, j], pan[j][1], "%s %s" % [verbe, pan[j][0]], duree, son, outil, effet.bind(j) if effet.is_valid() else Callable(), 0.3)
	var peinte := PanneauxPeinture.new(c)
	var apres := func(l: Array[ShaderMaterial]) -> void:       # la voiture prend sa nouvelle peinture, cachée sous ce qu'il reste de l'ancienne
		w.apercu = true
		peinte.commencer(l)
	var finale := func() -> void:
		_apercu(w)
		apres.call([c.mat_caisse, c.mat_capot] as Array[ShaderMaterial])
	var passer := func(j: int, teinte: Color, part: float, vernis: float) -> void: peinte.passer(j, teinte, part, vernis)
	match str(w.s.kind):
		"prep":
			if film:
				serie.call(0, "degraisser", "Dégraisser", 0.8, "vis", "chiffon et dégraissant", Callable())
			else:
				apres.call([MateriauxVoiture.peinture(APPRET, "mat"), MateriauxVoiture.peinture(APPRET, "mat")] as Array[ShaderMaterial])
				peinte.tout(avant, 0.0, 1.0)
				serie.call(0, "poncer", "Poncer", 1.1, "vis", "ponceuse orbitale", func(j: int) -> void: passer.call(j, avant.lerp(Color(0.6, 0.6, 0.6), 0.25), 0.0, 0.04))
				serie.call(1, "appret", "Passer l'apprêt sur", 0.9, "verse", "pistolet", func(j: int) -> void: passer.call(j, APPRET, 1.0, 1.0))
		"paint":
			if film:
				finale.call()
				peinte.tout(avant, 0.0, 1.0)
				serie.call(0, "film", "Poser et maroufler le film sur", 1.3, "vis", "raclette et décapeur thermique", func(j: int) -> void: passer.call(j, avant, 1.0, 1.0))
			else:
				finale.call()
				peinte.tout(APPRET, 0.0, 0.12)
				serie.call(0, "couche1", "Première couche sur", 1.0, "verse", "pistolet", func(j: int) -> void: passer.call(j, APPRET, 0.6, 0.2))
				serie.call(1, "couche2", "Seconde couche sur", 1.0, "verse", "pistolet", func(j: int) -> void: passer.call(j, APPRET, 1.0, TERNE))
		"dry":
			finale.call()
			peinte.tout(APPRET, 1.0, TERNE)
			var mur := Vector3(c.W * 0.5 + 0.7, 1.2, -c.L * 0.3)
			_point(w, 0, "carrosserie", "lampes", mur, "Allumer les lampes de cuisson", 0.8, "vis", "commande de la cabine", func() -> void: _lampes(w), 0.2)
			_point(w, 1, "carrosserie", "cuire", mur, "Cuire la peinture à 60 °C", 2.6, "", "commande de la cabine", Callable(), 0.2)
			_point(w, 2, "carrosserie", "doigt", Vector3(c.W * 0.49, 0.72, 0.1), "Vérifier que la peinture est sèche", 0.8, "", "au toucher", Callable(), 0.3)
		"reg":
			finale.call()
			peinte.tout(APPRET, 1.0, TERNE)
			serie.call(0, "polir", "Polir", 1.0, "vis", "polisseuse", func(j: int) -> void: passer.call(j, APPRET, 1.0, 1.0))


func _lampes(w: Dictionary) -> void:
	for sx: float in [-1.0, 1.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.45, 0.2)
		l.light_energy = 1.6
		l.omni_range = 3.5
		l.position = Vector3(sx * 1.6, 1.6, 0)
		(w.decor as Node3D).add_child(l)


## Brouillard du pistolet pendant qu'on peint.
func _pistolet() -> void:
	var it: Interactif = null
	var vue := Interface.panneau_actif()
	if vue is VueAtelier:
		it = (vue as VueAtelier)._geste
	elif jeu.interactions._maintenu > 0.0:
		it = jeu.interactions.cible
	var actif := it != null and it.nom.begins_with(PREFIXE) and str(it.get_meta("outil", "")) == "pistolet"
	if actif and _jet == null:
		_jet = CPUParticles3D.new()
		_jet.amount = 60
		_jet.lifetime = 0.45
		_jet.spread = 14.0
		_jet.gravity = Vector3(0, -0.3, 0)
		_jet.initial_velocity_min = 1.6
		_jet.initial_velocity_max = 2.2
		_jet.scale_amount_min = 0.5
		_jet.scale_amount_max = 1.6
		var q := QuadMesh.new()
		q.size = Vector2(0.11, 0.11)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		var deg := Gradient.new()
		deg.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		var rond := GradientTexture2D.new()
		rond.gradient = deg
		rond.fill = GradientTexture2D.FILL_RADIAL
		rond.fill_from = Vector2(0.5, 0.5)
		rond.fill_to = Vector2(1.0, 0.5)
		m.albedo_texture = rond
		q.material = m
		_jet.mesh = q
		add_child(_jet)
	if _jet == null:
		return
	_jet.emitting = actif
	if actif:
		var w: Dictionary = travaux.get(it.nom.get_slice(":", 1), {})
		var teinte := APPRET
		if not w.is_empty() and w.s.kind == "paint":
			teinte = RenduTuning.couleur(int(w.o.items[int(w.s.i)].c))
		_jet.color = Color(teinte, 0.35)
		var cam := jeu.get_viewport().get_camera_3d()
		var vers := it.position() - cam.global_position
		_jet.global_position = it.position() - vers.normalized() * minf(0.6, vers.length() * 0.5)
		_jet.direction = vers.normalized()
		_jet.global_basis = Basis.IDENTITY


# ═══════════ Le reste : carrosserie, transmission, feux… ═══════════

func _etape_fixations(w: Dictionary) -> void:
	var c := (w.voiture as Voiture).carrosserie
	var sl := str(ReglesTuning.piece(w.o.items[int(w.s.i)].id).slot)
	var h := float(c.modele.car.get("H", 1.45))
	var ar := -c.L * 0.47
	var av := c.L * 0.47
	var zone := "carrosserie"
	var o := Vector3(0, 0.8, 0)
	var ecart := Vector3(0.35, 0, 0)
	match sl:
		"spoiler":
			o = Vector3(0, h * 0.72, ar + 0.1)
		"front":
			o = Vector3(0, 0.3, av)
		"rear":
			o = Vector3(0, 0.3, ar)
		"skirt", "arch":
			o = Vector3(c.W * 0.49, 0.32, 0)
			ecart = Vector3(0, 0, 0.6)
		"hood":
			o = _panneaux(c)[0][1]
		"tint":
			o = Vector3(c.W * 0.45, h * 0.78, 0)
			ecart = Vector3(0, 0, 0.5)
		"hlights":
			o = Vector3(0, 0.62, av - 0.08)
			ecart = Vector3(c.W * 0.36, 0, 0)
		"tlights":
			o = Vector3(0, 0.75, ar + 0.05)
			ecart = Vector3(c.W * 0.36, 0, 0)
		"light":
			zone = "habitacle"
			o = c.ancre("cabin") + Vector3(0, 0, -0.7)
		_:
			if sl in DESSOUS:
				zone = "dessous"
				o = c.ancre("bellhousing") if sl in ["clutch", "fly", "gear"] else Vector3(0, 0.2, -c.WB * 0.4)
				if o == Vector3.INF:
					o = Vector3(0, 0.2, c.WB * 0.3)
				ecart = Vector3(0.12, 0, 0)
	var nom := str(ReglesTuning.piece(w.o.items[int(w.s.i)].id).nom).to_lower()
	var coince := func(rang: int, verbe: String, outil: String) -> void:
		for j in 4:
			_point(w, rang, zone, "vis:%d" % j, o + ecart * ([-1.0, -0.4, 0.4, 1.0] as Array)[j], "%s (%d/4)" % [verbe, j + 1], 0.6, "cliquet", outil, Callable(), 0.07)
	match str(w.s.kind):
		"dep":
			coince.call(0, "Dévisser la fixation d'origine", "cliquet")
			_point(w, 1, zone, "piece", o, "Déposer l'équipement d'origine", 1.1, "vis", "à la main", Callable(), 0.25)
		"pose":
			_point(w, 0, zone, "piece", o, "Présenter et ajuster : %s" % nom, 1.3, "vis", "à la main", _apercu.bind(w), 0.25)
			coince.call(1, "Visser la fixation", "clé dynamométrique")
		_:
			_point(w, 0, zone, "piece", o, "Contrôler le montage : %s" % nom, 1.3, "vis", "à l'œil et à la main", Callable(), 0.25)
