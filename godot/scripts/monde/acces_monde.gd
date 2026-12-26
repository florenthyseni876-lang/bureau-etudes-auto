class_name AccesMonde
extends Node
## Accès aux lieux de la ville (js/40 : regZoneInteract, defaultDoor, setDoor ; enterZone / leaveZone) :
##  · une interaction devant la porte de chaque lieu (ou au comptoir d'accueil des garages autres que le Garage du Coin,
##    dont le comptoir appartient à l'atelier) ; action par défaut : panneau du lieu « bientôt » de la version web ;
##    un autre domaine la remplace par AccesMonde.definir_porte(id, fonction(zone)) ;
##  · la commande de chaque pont élévateur de chaque garage (le pont principal du Garage du Coin est branché par jeu.gd) ;
##  · événements Partie : « monde:entre_zone » et « monde:quitte_zone » ({"zone": id}) quand le joueur (à pied ou en
##    voiture) entre dans un lieu ou en sort (Monde.zone_en).

const DESCRIPTIONS := {
	"garage": "Garage ouvert de 8 h à 19 h.", "magasin": "Pièces détachées et outillage.",
	"ecole": "Formations et examens de mécanique.", "bureau": "Bureau d'études d'un constructeur.",
	"banque": "Emprunter de l'argent, voir ses prêts.", "terrain": "Un terrain pour bâtir votre propre usine.",
	"occasion": "Voitures d'occasion.", "usine": "Une usine à vendre.", "logement": "Un logement.",
}

const MEME_PORTE := {"pieces2": "pieces", "pieces3": "pieces", "casse": "pieces"}

static var _portes := {}     ## id de zone → Callable(zone: Dictionary), vidé à la fin de la partie

var jeu: Jeu
var zone_courante := ""
var _minuterie := 0.0
var _astuce_dite := false        ## « se baisser » : dite une fois, à la première voiture levée (js/47)
var _ponts_branches := {}       ## garages dont les ponts ont leur commande


## Remplace l'action de la porte d'un lieu (js/40 : MW.setDoor) ; une fonction vide rétablit le panneau par défaut.
static func definir_porte(id: String, fonction: Callable) -> void:
	if fonction.is_valid():
		_portes[id] = fonction
	else:
		_portes.erase(id)


func _ready() -> void:
	_portes_des_lieux()
	_commandes_des_ponts()
	# garages construits plus tard (régions, chargement progressif)
	Partie.evenement.connect(func(nom: String, d: Dictionary) -> void:
		if nom == "monde:garage_construit":
			_commandes_des_ponts())


## Les portes appartiennent à la partie : gardées dans la variable statique jusqu'à l'arrêt du moteur, leurs fonctions
## anonymes seraient libérées après leurs scripts (mémoire corrompue à la fermeture du jeu).
func _exit_tree() -> void:
	_portes.clear()


func _portes_des_lieux() -> void:
	for q in Monde.zones():
		if q.id == "garage1":
			continue   # le comptoir du Garage du Coin est géré par l'atelier
		var point := Node3D.new()
		point.name = "Porte_" + String(q.id)
		var g := Garage.de_zone(q.id)
		if g and g.comptoir:
			point.position = g.comptoir.global_position
		else:
			var p: Vector2 = q.porte
			point.position = Vector3(p.x, 1.3, p.y)
		add_child(point)
		var z := q
		var i := Interactif.creer("monde:porte:" + String(q.id), point, func() -> String:
			if z.id == "appart":
				return "Chez vous : votre studio"
			return ("Accueil · " if z.type == "garage" else "Entrer · ") + String(z.nom), func() -> void: ouvrir(z))
		i.rayon = 0.6
		i.portee = 3.2
		jeu.interactions.ajouter(i)


## Action de la porte d'un lieu : celle d'un domaine (definir_porte), sinon le panneau par défaut.
func ouvrir(z: Dictionary) -> void:
	# js/45ra : les magasins des régions ouvrent le même comptoir que celui de la ville
	var id: String = z.id if _portes.has(z.id) else MEME_PORTE.get(z.id, z.id)
	var f: Callable = _portes.get(id, Callable())
	if f.is_valid():
		f.call(z)
		return
	var p := Panneau.creer(String(z.nom), String(z.court))
	p.texte(p.corps(), "%s\n\n[i]Bientôt : cet endroit ouvrira ses portes dans une prochaine mise à jour.[/i]" % DESCRIPTIONS.get(z.type, ""))
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)


func _commandes_des_ponts() -> void:
	for id: String in Garage.par_zone:
		var g := Garage.de_zone(id)
		if g == null or _ponts_branches.has(id):
			continue
		_ponts_branches[id] = true
		for k in g.servantes.size():
			var murale := Interactif.creer("outils:murale:%s:%d" % [id, k], g.servantes[k], func() -> String: return Outillage.de(jeu).texte_servante(),
				func() -> void: Outillage.de(jeu).servir())
			murale.rayon = 0.6
			murale.visible = func() -> bool:
				var o := Outillage.de(jeu)
				return o != null and o.a_la_servante and not Partie.invite
			jeu.interactions.ajouter(murale)
		for k in g.ponts.size():
			var pont := g.ponts[k]
			pont.voitures = func() -> Array[Voiture]: return jeu.voitures
			pont.mouvement_fini.connect(_astuce_dessous)
			if pont == jeu.garage.pont:
				continue
			if pont.son == null:
				pont.son = jeu.garage.pont.son
			var cmd := Interactif.creer("monde:pont:%s:%d" % [id, k], pont.commande, func() -> String:
				if pont.en_mouvement():
					return "Pont en mouvement…"
				return "Baisser le pont élévateur" if pont.hauteur > 0.01 else "Lever le pont élévateur", func() -> void:
				if pont.hauteur > 0.01:
					pont.baisser()
				else:
					pont.lever())
			cmd.raison = func() -> String:
				if pont.en_mouvement():
					return "Attendez la fin du mouvement."
				return pont.raison_baisser() if pont.hauteur > 0.01 else pont.raison_lever()
			cmd.rayon = 0.3
			jeu.interactions.ajouter(cmd)


func _astuce_dessous(hauteur: float) -> void:
	if _astuce_dite or hauteur < 0.5 or jeu.mode != "pieton":
		return
	_astuce_dite = true
	Interface.notifier("Astuce : %s pour vous baisser et regarder le dessous de la voiture." % Reglages.nom_touche("accroupir"), "info")


func _process(delta: float) -> void:
	_minuterie -= delta
	if _minuterie > 0.0:
		return
	_minuterie = 0.25
	var p: Vector3 = jeu.voiture_conduite.global_position if jeu.mode == "volant" and jeu.voiture_conduite else jeu.pieton.global_position
	var z := Monde.zone_en(p.x, p.z)
	var id: String = z.get("id", "")
	if id != zone_courante:
		if zone_courante != "":
			Partie.emettre("monde:quitte_zone", {"zone": zone_courante})
		zone_courante = id
		if id != "":
			Partie.emettre("monde:entre_zone", {"zone": id})
