class_name TravailContinu
extends Node
## Le travail automatique sous les yeux du joueur (js/55-meca-auto.js, MWAUTO).
##   · une voiture (`voiture(o, rendre)`) : ses gestes l'un après l'autre, sur le pont ;
##   · mode continu (`continu()`) : chaque voiture du garage, de la plus ancienne à la plus récente, puis les clients suivants, jusqu'à
##     une nouvelle pression sur J. Pièces prises au stock (commandées s'il en manque : la voiture attend sa livraison), panne
##     diagnostiquée, voiture rendue, pièces usagées à la ferraille. Celles qui ne sont pas débloquées restent au joueur.
## Les gestes sont ceux que montre l'aide « étape suivante » (EtapeSuivante) ; ce qu'elle ne sait pas faire (outil à acheter, geste d'un
## niveau trop élevé) est fini par `Atelier.travail_auto`, qui vérifie aussi que tout est refermé.

const PAS := 0.28                  ## secondes entre deux gestes (js/55 PAS)
const PAUSE := 0.6                 ## entre deux voitures
const GUET := 1.0                  ## entre deux coups d'œil à la cour
const REPETE := 4                  ## même geste resté sans effet : la suite se fait d'un coup
const ATTENTE_HOTE := 20.0         ## s : au-delà, l'hôte ne répond plus
const PLACE := 0.8                 ## s : chez l'invité, la voiture rejoint son pont avant le premier geste
const ATTENTE := 45.0              ## s : au-delà, on n'attend plus l'huile ni le pont

var jeu: Jeu
var rythme := PAS                  ## les tests vont plus vite
var service := false               ## mode continu
var ordre := {}                    ## voiture en cours
var rendues := 0
var gain := 0.0
var points := 0.0
var gestes := 0                    ## faits sur cette voiture
var laissees := {}                 ## id d'ordre → vrai
var _rendre := false
var _t := 0.0
var _attend := 0.0
var _dernier := ""
var _meme := 0
var _verse: Interactif             ## remplissage en cours
var _texte := ""
var _demande := ""                 ## à deux, chez l'invité : demande envoyée à l'hôte (« auto », « auto_finir »), ou « place »
var _argent0 := 0.0
var _xp0 := 0.0


static func de(p_jeu: Jeu) -> TravailContinu:
	return p_jeu.get_node_or_null("TravailContinu") as TravailContinu


func en_cours() -> bool:
	return service or not ordre.is_empty()


# ═══════════ Commandes ═══════════

## Fait le travail de cette voiture, et la rend si `rendre_aussi`. Renvoie "" ou ce qui l'empêche.
func voiture(o: Dictionary, rendre_aussi: bool) -> String:
	arreter("")
	return _commencer(o, rendre_aussi)


## Mode continu. Renvoie "" ou ce qui l'empêche.
func continu() -> String:
	arreter("")
	var r := empeche()
	if r != "":
		return r
	service = true
	rendues = 0
	gain = 0.0
	points = 0.0
	laissees.clear()
	_t = 0.0
	_dire("en attente du prochain client")
	Interface.notifier("Mode automatique continu : le mécanicien s'occupe de toutes les voitures qui arrivent. %s pour arrêter." % _touche(), "bien")
	return ""


## Pourquoi le mode continu n'est pas possible ("" : il l'est).
func empeche() -> String:
	var a := jeu.atelier
	if a.zone_emploi() == "" or not a.garages.has(a.zone_emploi()):
		return "Il faut un emploi dans un garage (ou être à son compte)."
	if not ReglesAtelier.competences().any(func(k: String) -> bool: return a.niveau(k) >= Atelier.NIVEAU_AUTO):
		return "Atteignez le niveau %d dans une compétence pour le débloquer." % Atelier.NIVEAU_AUTO
	return ""


## Arrête tout. Sans message donné, le bilan du mode continu.
func arreter(message := "Travail automatique arrêté.") -> void:
	if not en_cours():
		return
	_lacher()
	if service and rendues > 0:
		message = "Mode automatique arrêté : %s, %s gagnés, %d points d'expérience." % [_voitures(rendues), Partie.euros(gain), int(points)]
	service = false
	ordre = {}
	_demande = ""
	_dire("")
	_montrer_aide(false)
	if message != "":
		Interface.notifier(message, "info")


# ═══════════ Déroulement ═══════════

func _process(delta: float) -> void:
	if not en_cours() or jeu.atelier == null:
		return
	if jeu.mode != "pieton":
		arreter("Travail automatique arrêté : vous êtes au volant.")
		return
	if _demande != "":
		_suivre_demande(delta)
		return
	if _verse != null:
		_verser(delta)
		return
	if Partie.attente_hote:                # chaque geste de l'invité attend la décision de l'hôte
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = rythme
	if ordre.is_empty():
		_guetter()
	else:
		_geste()


## Entre deux voitures : la suivante, ou l'attente du prochain client.
func _guetter() -> void:
	var a := jeu.atelier
	var r := empeche()
	if r != "":
		arreter("Mode automatique arrêté. " + r)
		return
	var z := a.zone_emploi()
	var l := a.ordres_de(z).filter(_a_faire)
	if l.is_empty():
		var n := a.ordres_de(z).filter(func(o: Dictionary) -> bool: return o.get("etat", "") == "travail" and not o.has("noir") and not o.has("staff") and not a.a_ami(o)).size()
		_dire(("%s · " % _pour_vous(n) if n > 0 else "") + "en attente du prochain client")
		_t = GUET
		return
	var o: Dictionary = l[0]               # l'atelier garde les ordres du plus ancien au plus récent
	var manque := a.auto_manque(o)
	if not manque.is_empty():
		laissees[o.id] = true
		Interface.notifier("%s laissée pour vous : travail automatique débloqué au niveau %d en %s." % [a.nom_voiture(o), Atelier.NIVEAU_AUTO,
			", ".join(manque.map(func(k: String) -> String: return ReglesAtelier.nom_competence(k).to_lower()))], "attention")
		return
	r = _commencer(o, true)
	if r != "":
		_laisser(o, r)


func _a_faire(o: Dictionary) -> bool:
	var a := jeu.atelier
	return o.get("etat", "") in ["travail", "accueil"] and not o.has("noir") and not o.has("staff") and not laissees.has(o.id) and not a.a_ami(o) \
		and float(o.get("attendLivraison", 0.0)) <= a.t_abs()


## Une voiture que le mécanicien n'a pas pu finir reste au joueur, sauf si elle n'attend qu'une livraison.
func _laisser(o: Dictionary, raison: String) -> void:
	if float(o.get("attendLivraison", 0.0)) <= jeu.atelier.t_abs():
		laissees[o.id] = true
	Interface.notifier("%s laissée pour vous. %s" % [jeu.atelier.nom_voiture(o), raison], "attention")


func _commencer(o: Dictionary, rendre_aussi: bool) -> String:
	var a := jeu.atelier
	if a.a_ami(o):
		return "%s s'occupe de cette voiture." % a.nom_ami
	if a.mandataire.is_valid():
		a.mandataire.call("auto", str(o.id), "")
		_demande = "auto"
	else:
		var r := a.auto_preparer(o)
		if r != "":
			return r
		a.prendre_en_charge(o)
	ordre = o
	_rendre = rendre_aussi
	gestes = 0
	_dernier = ""
	_meme = 0
	_attend = 0.0
	_t = rythme
	_dire("préparation")
	if _demande == "":
		mettre_sur_pont(ordre)
		_installer()
	return ""


## À deux, chez l'invité : la réponse de l'hôte à « auto » (voiture prête, sur son pont) ou à « auto_finir » (voiture finie, rendue).
func _suivre_demande(delta: float) -> void:
	var a := jeu.atelier
	_attend += delta
	if _demande == "place":
		if _attend >= PLACE:
			_demande = ""
			_attend = 0.0
			_t = PAUSE                     # l'hôte apprend où nous sommes avant le premier geste
			_installer()
		return
	if not a.reponses.has(_demande):
		if _attend > ATTENTE_HOTE:
			arreter("Travail automatique arrêté : %s ne répond pas." % a.nom_ami)
		return
	var r := str(a.reponses[_demande])
	var finie := _demande == "auto_finir"
	_demande = ""
	_attend = 0.0
	if finie:
		if r == "" and _rendre:
			rendues += 1
			gain += Partie.argent - _argent0
			points += _xp() - _xp0
		_fini(r)
	elif r == "":
		_demande = "place"
	else:
		var o := ordre
		ordre = {}
		_t = PAUSE
		if service and a.a_ami(o):         # l'autre l'a prise entre-temps : rien à signaler
			_dire("en attente du prochain client")
		elif service:
			_laisser(o, r)
		else:
			_dire("")
			Interface.notifier(r, "attention")


## La voiture sur un pont libre, si elle n'y est pas.
func mettre_sur_pont(o: Dictionary) -> void:
	var a := jeu.atelier
	var v := a.voiture_de(o)
	if v and a.pont_de(v) == null:
		var libres := a.ponts_libres(str(o.zone))
		if not libres.is_empty():
			var p := a.garage_de(o).ponts[int(libres[0])]
			v.placer(p.global_position, p.global_rotation.y)


## Le joueur à côté de la voiture, l'aide sur ses gestes.
func _installer() -> void:
	_montrer_aide(true)
	var v := jeu.atelier.voiture_de(ordre)
	if v == null:
		return
	if service or v.global_position.distance_to(jeu.pieton.global_position) > 6.0:
		_rapprocher(v)


## Debout à l'angle avant de la voiture, du côté dégagé (les colonnes du pont sont au milieu), tourné vers elle.
func _rapprocher(v: Voiture) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var corps := CapsuleShape3D.new()
	corps.radius = 0.35
	corps.height = 1.6
	q.shape = corps
	q.collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
	var ou := Vector3.INF
	for c: Vector2 in [Vector2(2.4, 2.6), Vector2(-2.4, 2.6), Vector2(2.2, 1.8), Vector2(-2.2, 1.8), Vector2(2.4, -2.4), Vector2(-2.4, -2.4), Vector2(2.2, 0.0), Vector2(-2.2, 0.0)]:
		var p := v.global_position + Basis(Vector3.UP, v.global_rotation.y) * Vector3(c.x, 0, c.y)
		p.y = jeu.ville.hauteur_sol(p.x, p.z)
		if not ou.is_finite():
			ou = p
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.0, 0))
		if v.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			ou = p
			break
	jeu.pieton.placer(ou, 0.0)
	jeu.pieton.regarder(v.global_position * Vector3(1, 0, 1) + Vector3(0, 1.1, 0) + v.global_transform.basis.z * 0.6)


func _geste() -> void:
	var a := jeu.atelier
	if not a.ordres.has(ordre) or ordre.get("etat", "") != "travail":
		_fini("La voiture est partie.")
		return
	if a.a_ami(ordre):
		_fini("%s a pris cette voiture." % a.nom_ami)
		return
	var v := a.voiture_de(ordre)
	var e := jeu.get_node_or_null("EtapeSuivante") as EtapeSuivante
	var s := Outillage.de(jeu)
	if v == null or a.pont_de(v) == null or a.familles_de(ordre).is_empty() or e == null or s == null:
		_finir()                           # pas de gestes à montrer : sa voiture, un dépannage, le réglage « boutons »
		return
	if v.global_position.distance_to(jeu.pieton.global_position) > Outillage.PRES - 1.0:
		if not service:
			arreter("Travail automatique interrompu : vous vous êtes éloigné de la voiture.")
			return
		_rapprocher(v)
	s._chercher()
	if s.voiture != v:                     # une autre voiture en travail est plus près
		_rapprocher(v)
		s._chercher()
		if s.voiture != v:
			_finir()
			return
	s.pris.append_array(s.manquants())
	if a.pont_de(v).en_mouvement() or a.familles_de(ordre).any(func(f: GestesTravail) -> bool: return f is GestesVidange and bool((f as GestesVidange).e.coule)):
		_attend += maxf(rythme, get_process_delta_time())
		if _attend < ATTENTE:
			return
	_attend = 0.0
	e._chercher()
	var it := e.cible
	if it == null or it.nom.begins_with("atelier:%s:" % ordre.zone) or it.nom.begins_with("outils:") or it.pourquoi_pas() != "":
		_finir()
		return
	var cle := it.nom + "|" + it.texte()
	_meme = _meme + 1 if cle == _dernier else 0
	_dernier = cle
	if _meme >= REPETE:
		_finir()
		return
	gestes += 1
	_dire("geste %d : %s" % [gestes, it.texte()])
	if it.continu:
		_verse = it
		return
	jeu.interactions.agir(it)
	if jeu.bruitages:
		jeu.bruitages.jouer("fait")
	if Interface.panneau_actif():          # un geste qui ouvre une fenêtre : le mécanicien n'en a pas besoin
		Interface.fermer_tout()


## Remplissage : tenu jusqu'au bon niveau.
func _verser(delta: float) -> void:
	_attend += delta
	var plein := not _verse.est_visible() or _verse.pourquoi_pas() != "" or (_verse.progression.is_valid() and float(_verse.progression.call()) >= 0.98)
	if plein or _attend > ATTENTE:
		_lacher()
		_attend = 0.0
		return
	jeu.interactions.agir_continu(_verse, delta)


func _lacher() -> void:
	if _verse != null:
		jeu.interactions.relacher(_verse)
	_verse = null


## Ce que les gestes n'ont pas fait, puis la voiture rendue.
func _finir() -> void:
	var a := jeu.atelier
	var o := ordre
	if a.mandataire.is_valid():
		_argent0 = Partie.argent
		_xp0 = _xp()
		_attend = 0.0
		_demande = "auto_finir"
		a.mandataire.call("auto_finir", str(o.id), "1" if _rendre else "0")
		return
	var avant := int(a.stats.rendues)
	var xp0 := _xp()
	var r := a.travail_auto(o, _rendre)
	if r == "" and int(a.stats.rendues) > avant:
		var h: Dictionary = a.hist[0]
		rendues += 1
		gain += float(h.pay)
		points += _xp() - xp0
		Interface.notifier("Voiture rendue : %s · %s%s · %s · +%d points d'expérience (moitié : travail automatique)." % [h.voiture,
			"★".repeat(int(h.note)), "☆".repeat(5 - int(h.note)), Partie.euros(float(h.pay)), int(_xp() - xp0)], "bien")
	_fini(r)


## `r` : "" si tout est fait, sinon ce qui a arrêté le travail.
func _fini(r: String) -> void:
	var o := ordre
	ordre = {}
	_t = PAUSE
	if service:
		_dire("en attente du prochain client")
		_montrer_aide(false)
		if r != "" and jeu.atelier.ordres.has(o) and o.get("etat", "") == "travail":
			_laisser(o, r)
		return
	_dire("")
	_montrer_aide(false)
	if r != "":
		Interface.notifier("Travail automatique arrêté : " + r, "attention")
	elif not _rendre:
		Interface.notifier("Travail terminé en %d gestes : ramenez la voiture dans la cour et rendez-la au comptoir." % gestes, "bien")


# ═══════════ Affichage ═══════════

func texte_fiche() -> String:
	if not en_cours():
		return ""
	return "[color=#fbb83f][b]%s[/b][/color] · %s%s · %s : arrêter" % ["Mode automatique continu" if service else "Travail automatique",
		jeu.atelier.nom_voiture(ordre) + " · " if not ordre.is_empty() else "", _texte, _touche()]


func _dire(t: String) -> void:
	_texte = t


## L'anneau vert suit les gestes du mécanicien, même si le joueur a coupé l'aide.
func _montrer_aide(oui: bool) -> void:
	var e := jeu.get_node_or_null("EtapeSuivante") as EtapeSuivante
	if e:
		e.imposee = oui
		e.forcee = ordre if oui else {}


func _xp() -> float:
	var t := 0.0
	for k: String in jeu.atelier.xp:
		t += float(jeu.atelier.xp[k])
	return t


static func _touche() -> String:
	return Reglages.nom_touche("travail_auto")


static func _voitures(n: int) -> String:
	return "%d voiture rendue" % n if n == 1 else "%d voitures rendues" % n


static func _pour_vous(n: int) -> String:
	return "1 voiture laissée pour vous" if n == 1 else "%d voitures laissées pour vous" % n
