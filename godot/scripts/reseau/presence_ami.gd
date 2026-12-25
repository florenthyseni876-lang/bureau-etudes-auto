class_name PresenceAmi
extends Node3D
## L'autre joueur dans notre monde : sa silhouette quand il est à pied, sa voiture, son prénom au-dessus, son point sur la
## carte et une ligne qui dit où il est (js/56 : buildAvatar, avatarFrame, whereText, mapExtra). Créé quand on se réunit,
## retiré quand on se sépare.

const VERT := Color("3cd36a")
const REPOS_VOITURE := 1.0          ## s au moins entre deux changements de voiture : construire une carrosserie coûte

var jeu: Jeu
var atelier: AtelierADeux
var nom_ami := ""
var suivi := SuiviAmi.new()
var maintenant := 0.0               ## horloge de la session, tenue par PartieADeux
var silhouette: Personnage
var etiquette: Label3D
var voiture: VoitureAmi
var etat := {}                      ## dernier état montré
var _voulue := []                   ## [modèle, couleur, configuration de personnalisation] demandés
var _t_voiture := 0.0
var _avant := Vector3.INF
var _t_texte := 0.0


func _ready() -> void:
	name = "PresenceAmi"
	add_to_group("dessins_carte")
	silhouette = Personnage.new()
	var ap := ApparencePersonnage.de("ami|" + nom_ami)
	ap.work = 0xb98a2c           # ocre : on le distingue des salariés
	silhouette.habiller(ap, "travail")
	silhouette.allure = 0.0
	silhouette.visible = false
	add_child(silhouette)
	etiquette = Label3D.new()
	etiquette.text = nom_ami
	etiquette.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	etiquette.no_depth_test = true
	etiquette.fixed_size = false
	etiquette.pixel_size = 0.006
	etiquette.font_size = 48
	etiquette.outline_size = 14
	etiquette.modulate = Color("8dffb0")
	etiquette.outline_modulate = Color(0.04, 0.08, 0.14, 0.9)
	etiquette.visible = false
	add_child(etiquette)


## Voiture que montre l'autre jeu. Un modèle inconnu de notre catalogue devient la compacte générique.
func choisir_voiture(id: String, couleur: String, tuning := {}) -> void:
	if not Color.html_is_valid(couleur):
		couleur = "808080"
	if id != "compacte" and Catalogues.fiche_physique(id).is_empty():
		id = "compacte"
	_voulue = [id, couleur, ReglesTuning.nettoyer(tuning)]      # ce qui est inconnu ou mal formé disparaît


func _physics_process(delta: float) -> void:
	_t_voiture -= delta
	if not _voulue.is_empty() and _t_voiture <= 0.0 and not etat.is_empty() and FabriqueVoitures.demander(_voulue[0]):
		_batir_voiture(_voulue[0], Color.html(_voulue[1]), _voulue[2])
		_voulue = []
		_t_voiture = REPOS_VOITURE
	etat = suivi.a(maintenant)
	if etat.is_empty():
		return
	if etat.oc != "":
		if atelier:
			atelier.conduite_ami(etat, delta)       # il conduit la voiture d'un client ; la sienne reste où il l'a laissée
	else:
		if atelier:
			atelier.fin_conduite_ami()
		if voiture:
			voiture.cible = etat
	silhouette.visible = not etat.vo
	etiquette.visible = true
	if etat.vo:
		_avant = Vector3.INF
		etiquette.position = Vector3(etat.vx, (voiture.position.y if voiture else 0.0) + 2.3, etat.vz)
	else:
		var p := Vector3(etat.x, etat.y, etat.z)
		silhouette.position = p
		silhouette.rotation.y = etat.c
		var allure := 0.0 if _avant == Vector3.INF else minf(Vector2(p.x - _avant.x, p.z - _avant.z).length() / delta, 8.0)
		silhouette.allure = lerpf(silhouette.allure, allure, minf(1.0, delta * 8.0))
		_avant = p
		etiquette.position = p + Vector3(0, 2.15, 0)
	_t_texte -= delta
	if _t_texte <= 0.0:
		_t_texte = 0.5
		jeu.hud.regler_ami("%s · %s" % [nom_ami, ou()])


func _batir_voiture(id: String, couleur: Color, cfg: Dictionary) -> void:
	if voiture:
		if atelier:
			atelier.fermer_aides()          # un travail en cours sur l'ancienne voiture n'a plus d'objet
		jeu.retirer_voiture(voiture)
	voiture = VoitureAmi.new()
	voiture.name = "VoitureAmi"
	voiture.modele_id = id
	voiture.couleur = couleur
	voiture.sol = jeu.ville.hauteur_sol
	voiture.verrouillee = true              # on n'y monte pas : elle est conduite par l'autre jeu
	voiture.cible = etat
	jeu.add_child(voiture)
	voiture.placer(Vector3(etat.vx, jeu.ville.hauteur_sol(etat.vx, etat.vz), etat.vz), etat.vc)
	voiture.nom_affiche = "voiture de " + nom_ami
	if id != "compacte" and not ReglesTuning.est_origine(cfg):
		RenduTuning.appliquer(voiture.carrosserie, cfg)
		voiture.son.sport = clampf(ReglesTuning.effets(cfg).snd, 0.0, 1.0)
	jeu.voitures.append(voiture)            # la circulation, la police et les ponts en tiennent compte


## Position au sol de l'autre joueur.
func position_ami() -> Vector2:
	if etat.is_empty():
		return Vector2.INF
	return Vector2(etat.vx, etat.vz) if etat.vo else Vector2(etat.x, etat.z)


## Où il est, en quelques mots (js/56 : whereText).
func ou() -> String:
	var p := position_ami()
	var q := Monde.zone_en(p.x, p.y)
	if not q.is_empty():
		return ("en voiture, " if etat.vo else "") + str(q.court)
	var regions := jeu.get_node_or_null("Regions") as Regions
	var r: Dictionary = regions.region_en(p.x, p.y) if regions else {}
	var lieu := str(r.get("court", "Centre-ville"))
	if lieu == "En route":
		return "en route" if etat.vo else "au bord de la route"
	return ("en voiture, " if etat.vo else "à pied, ") + lieu


## Appelé par PlanCarte (groupe « dessins_carte ») : point vert avec l'initiale, prénom sur la grande carte.
func dessiner_carte(plan: PlanCarte) -> void:
	if etat.is_empty():
		return
	var c := plan.vers_ecran(position_ami())
	var r := 4.5 if plan.mini else 7.0
	plan.draw_circle(c, r + 1.6, Color("0b2a16"))
	plan.draw_circle(c, r, VERT)
	if not plan.mini:
		plan._texte(nom_ami, c - Vector2(0, r + 9.0), 14, Color("8dffb0"))


func partir() -> void:
	if is_instance_valid(voiture) and not voiture.is_queued_for_deletion():
		jeu.retirer_voiture(voiture)
	voiture = null
	if is_instance_valid(jeu.hud):
		jeu.hud.regler_ami("")
	queue_free()
