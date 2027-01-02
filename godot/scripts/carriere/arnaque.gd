class_name Arnaque
extends RefCounted
## Arnaques et honnêteté (portage de js/49-meca-arnaque.js, MWA). En rendant la voiture, on peut gonfler la facture : pièces de
## réemploi au prix du neuf, main-d'œuvre +35 %, pièces « fantômes » jamais changées ; ou garder une bonne pièce du client et
## lui laisser une pièce usée, ou revendre les pièces neuves de l'étagère de son employeur. Le client peut s'en apercevoir au
## comptoir (note 1, réputation −6), puis dans les jours qui suivent : remboursement du double et amende à son compte ;
## retenue sur la paie, avertissement puis licenciement chez un employeur. Chaque découverte fait monter les soupçons du
## quartier, qui rendent les suivantes plus risquées.
## État (section « carriere », clé « arn ») : {pend, susp, avert: {employeur: n}, fraudes, pris, gain, hist}.

const P_NOW := {"neuf": 0.06, "mo": 0.1, "fant": 0.12}
const P_LATER := {"neuf": 0.3, "mo": 0.2, "fant": 0.45, "vol": 0.25, "stock": 0.35}
const NOM := {"neuf": "pièces d'occasion facturées neuves", "mo": "main-d'œuvre gonflée", "fant": "pièces facturées sans être changées",
	"vol": "pièce en bon état gardée, pièce usée montée", "stock": "pièces neuves volées à l'étagère"}
const COMMENT := {
	"neuf": "Son beau-frère, mécanicien, a reconnu des pièces d'occasion facturées au prix du neuf.",
	"mo": "Il a comparé le temps facturé au barème du constructeur : presque deux fois trop.",
	"fant": "Au contrôle technique, on lui a montré que les pièces facturées n'avaient jamais été changées.",
	"vol": "Un autre garage a trouvé une pièce usée là où la sienne était presque neuve.",
	"stock": "Le patron a fait l'inventaire de l'étagère : il manque des pièces neuves, et une annonce à votre nom les vend."}
const AMENDE := 1500.0
const FANTOMES_MAX := 3

var carriere: Carriere
var s := etat_neuf()
var rnd: Callable = func() -> float: return randf()


static func etat_neuf() -> Dictionary:
	return {"pend": [], "susp": 0.0, "avert": {}, "fraudes": 0, "pris": 0, "gain": 0.0, "hist": []}


func _init(car: Carriere = null) -> void:
	carriere = car


func lire(d: Variant) -> void:
	s = etat_neuf()
	if d is Dictionary:
		s.merge((d as Dictionary).duplicate(true), true)


static func r2(x: float) -> float:
	return ReglesAtelier.r2(x)


## À son compte (patron, ou sans employeur) : tout le surplus est pour soi, les sanctions aussi (js/49 compte).
static func a_son_compte(e: Dictionary) -> bool:
	return e.is_empty() or bool(e.get("net", false)) or e.get("id", "aucun") == "aucun"


## Probabilités d'être découvert au comptoir et dans les jours qui suivent (js/49 risk).
func risque(genres: Array) -> Dictionary:
	var a := 1.0
	var b := 1.0
	for k: String in genres:
		a *= 1.0 - float(P_NOW.get(k, 0.0))
		b *= 1.0 - float(P_LATER.get(k, 0.2))
	return {"now": clampf((1.0 - a) * (1.0 + float(s.susp) / 50.0), 0.0, 0.6), "later": clampf((1.0 - b) * (1.0 + float(s.susp) / 100.0), 0.0, 0.9)}


func _rep(d: float) -> void:
	var a := carriere.jeu.atelier
	a.reputation = clampf(r2(a.reputation + d), 0.0, 100.0)


func _argent(x: float, motif: String) -> void:
	Partie.argent += x
	Partie.argent_change.emit(Partie.argent)
	Interface.notifier("%s : −%s" % [motif, Partie.euros(absf(x))], "attention")


func _noter(t: String) -> void:
	(s.hist as Array).push_front({"jour": Partie.jour, "t": t})
	while (s.hist as Array).size() > 8:
		(s.hist as Array).pop_back()


# ═══════════ Écran de rendu ═══════════

static func fraude(o: Dictionary) -> Dictionary:
	if not o.get("fraud") is Dictionary:
		o.fraud = {"neuf": false, "mo": false, "fant": []}
	return o.fraud


## Bascule une option de facture : « neuf », « mo » ou « fant:<pièce> » (trois pièces fantômes au plus).
static func basculer(o: Dictionary, k: String) -> void:
	var f := fraude(o)
	if not k.begins_with("fant:"):
		f[k] = not bool(f[k])
		return
	var id := k.substr(5)
	if (f.fant as Array).has(id):
		(f.fant as Array).erase(id)
	elif (f.fant as Array).size() < FANTOMES_MAX:
		(f.fant as Array).append(id)


## Pièces usées non changées qu'on pourrait facturer quand même (js/49 fantCands).
static func fantomes(o: Dictionary) -> Array:
	var l := []
	for p: Dictionary in Catalogues.pieces():
		var id := str(p.id)
		if not (o.done as Dictionary).has(id) and (o.parts as Dictionary).has(id) and not o.parts[id].has("na") and float(o.parts[id].u) >= 35.0:
			l.append(id)
	return Entretien.tri_stable(l, func(id: String) -> float: return -float(o.parts[id].u)).slice(0, 4)


## Surplus qu'apporterait une option (la facture est recalculée avec).
func surplus(o: Dictionary, k: String) -> float:
	var a := carriere.jeu.atelier
	var garde := fraude(o).duplicate(true)
	var avant := float(a.evaluer(o).facture)
	basculer(o, k)
	var apres := float(a.evaluer(o).facture)
	o.fraud = garde
	return r2(apres - avant)


var _depliees := {}               ## ordre → le joueur a ouvert (vrai) ou replié (faux) les pièces non changées
var _choisi := ""                 ## dernier bouton appuyé de la carte


## Carte « Arrondir la facture… » de l'écran de rendu (js/49 invoiceHTML, crochet Atelier.facturation).
func carte_facture(p: Panneau, c: Container, o: Dictionary, ev: Dictionary, rouvrir: Callable) -> void:
	if o.has("noir") or ev.nonResolu or o.get("garantie") is Dictionary:
		return
	if int(carriere.jeu.atelier.stats.rendues) == 0 and carriere.c.emp == "apprenti":
		return                                # la toute première facture : on apprend d'abord à la lire
	var f := fraude(o)
	var fr: Dictionary = ev.fraude
	var genres: Array = fr.kinds
	var reemploi: bool = (ev.lignes as Array).any(func(l: Dictionary) -> bool: return l.get("re", false))
	var b := []
	var choisi := _choisi                     # la sélection (manette, clavier) reste où le joueur vient d'appuyer
	_choisi = ""
	var option := func(k: String, actif: bool, t: String) -> void:
		b.append([("✓ " if actif else "") + t + ("" if actif else " (+%s)" % Partie.euros(surplus(o, k))), func() -> void:
			basculer(o, k)
			_choisi = k
			rouvrir.call(), true, k == choisi])
	if reemploi:
		option.call("neuf", bool(f.neuf), "Facturer le réemploi au prix du neuf")
	option.call("mo", bool(f.mo), "Gonfler la main-d'œuvre")
	# les pièces non changées tiennent derrière un seul bouton (jusqu'à quatre longues lignes à relire à chaque voiture) ; il s'ouvre seul si l'une est cochée
	var ids := fantomes(o)
	if not ids.is_empty():
		var n := ids.filter(func(id: String) -> bool: return (f.fant as Array).has(id)).size()
		var ouvert: bool = _depliees.get(str(o.id), n > 0)
		b.append(["%s (%d cochée%s)" % ["Replier les pièces non changées" if ouvert else "Facturer des pièces non changées…", n, "s" if n > 1 else ""], func() -> void:
			_depliees[str(o.id)] = not ouvert
			_choisi = "fant"
			rouvrir.call(), true, choisi == "fant"])
		if not ouvert:
			ids = []
	for id: String in ids:
		option.call("fant:" + id, (f.fant as Array).has(id), "Facturer « %s » sans changer la pièce" % PiecesAuto.nom(str(o.mdl), id))
	var t := "Facture honnête." + (" Le quartier se méfie déjà de vous (soupçons %d / 100)." % int(ReglesAtelier.rond(float(s.susp))) if float(s.susp) >= 20.0 else "")
	if reemploi:
		t += " Une pièce de réemploi se facture moins cher que le neuf (ici −40 %) : c'est la loi."
	if not genres.is_empty():
		var a_soi := a_son_compte(carriere.employeur_de(o))
		t = "Surplus facturé : %s%s. Risque que le client s'en aperçoive au comptoir : %s ; dans les jours qui suivent : %s. S'il découvre l'arnaque : %s." % [Partie.euros(float(fr.gain)),
			" (pour vous)" if a_soi else " (pour le garage ; vous touchez votre part de main-d'œuvre)", Gestion.pct(risque(genres.filter(func(k: String) -> bool: return k != "vol")).now), Gestion.pct(risque(genres).later),
			"remboursement du double, réputation en chute, amende en cas de récidive" if a_soi else "retenue sur votre paie, avertissement, puis licenciement"]
	if not (fr.vol as Array).is_empty():
		t += "\nÉchange discret : vous gardez %s du client, en bon état, et lui laissez une pièce plus usée (non facturée)." % ", ".join((fr.vol as Array).map(func(id: String) -> String: return PiecesAuto.nom(str(o.mdl), id).to_lower()))
	PanneauxPatron._carte_boutons(p, c, "Arrondir la facture… (malhonnête)", t, [], b, Color(0.95, 0.4, 0.35) if not genres.is_empty() else Color(0, 0, 0, 0))


# ═══════════ Au comptoir ═══════════

## Le client relit la facture avant de payer (js/49 counter) ; vrai s'il découvre l'arnaque : il ne paie que le travail réel.
func au_comptoir(o: Dictionary, forcer := false) -> bool:
	o.caught = false
	if not o.get("fraud") is Dictionary:
		return false
	var genres: Array = (carriere.jeu.atelier.evaluer(o).fraude.kinds as Array).filter(func(k: String) -> bool: return P_NOW.has(k))
	if genres.is_empty() or not (float(rnd.call()) < float(risque(genres).now)) and not forcer:
		return false
	o.fraud = null
	o.caught = true
	s.pris = int(s.pris) + 1
	s.susp = clampf(float(s.susp) + 15.0, 0.0, 100.0)
	_rep(-6.0)
	var e := carriere.employeur_de(o)
	_noter("%s a relevé l'arnaque au comptoir (%s)." % [o.client, ", ".join(genres.map(func(k: String) -> String: return NOM[k]))])
	Interface.notifier("%s relit la facture et proteste : « Vous me prenez pour un pigeon ? » Le client ne paie que le travail réel et le racontera à tout le quartier (réputation −6)." % o.client, "alerte")
	Partie.emettre("carriere:arnaque_decouverte", {"client": o.client, "genres": genres, "comptoir": true})
	if not a_son_compte(e):
		s.avert[e.id] = int(s.avert.get(e.id, 0)) + 1
		_sanction(e, 0.0)
	return true


## Après le paiement (js/49 after) : l'arnaque non vue peut encore l'être dans 1 à 5 jours.
func apres(o: Dictionary, job: Dictionary, ev: Dictionary) -> void:
	if o.get("caught", false):
		return
	_depliees.erase(str(o.get("id", "")))
	var genres: Array = ev.fraude.kinds
	if genres.is_empty():
		return
	var e := carriere.employeur_de(o)
	var gain := maxf(0.0, float(ev.fraude.gain))
	s.fraudes = int(s.fraudes) + 1
	s.gain = r2(float(s.gain) + gain)
	(s.pend as Array).append({"due": Partie.jour + 1 + int(floor(float(rnd.call()) * 5.0)), "client": job.client, "voiture": job.voiture, "kinds": genres.duplicate(), "gain": gain,
		"emp": e.get("id", "aucun"), "own": a_son_compte(e)})


## Pièce neuve de l'étagère de l'employeur mise en vente (js/49 stock, crochet Atelier.vol_de_stock).
func vol_de_stock(_it: Dictionary, prix: float) -> void:
	var e := carriere.employeur()
	s.fraudes = int(s.fraudes) + 1
	s.gain = r2(float(s.gain) + prix)
	(s.pend as Array).append({"due": Partie.jour + 1 + int(floor(float(rnd.call()) * 4.0)), "client": e.get("nom", "le patron"), "voiture": "", "kinds": ["stock"], "gain": prix, "emp": e.get("id", "aucun"), "own": false})


# ═══════════ Sanctions ═══════════

func _sanction(e: Dictionary, retenue: float) -> String:
	if retenue > 0.0:
		_argent(-retenue, "Retenue sur paie (arnaque découverte)")
	if int(s.avert.get(e.id, 0)) >= 2:
		carriere.embaucher("aucun")
		s.avert[e.id] = 0
		_rep(-5.0)
		_noter("Licencié pour faute grave.")
		_panneau_licencie.call_deferred()
		return "licencié"
	Interface.notifier("Avertissement de votre employeur%s : à la prochaine, c'est la porte." % (" et retenue de %s sur votre paie" % Partie.euros(retenue) if retenue > 0.0 else ""), "alerte")
	return "avertissement"


func _panneau_licencie() -> void:
	var p := Panneau.creer("Licencié", "Faute grave", 640.0, 340.0)
	p.texte(p.corps(), "Votre employeur vous convoque : « Deux fois, c'est une fois de trop. Vous rendez votre clé et vous ne remettez plus les pieds ici. »\n\nVous êtes licencié pour faute grave. Il faudra retrouver une place ailleurs… ou travailler à votre compte.")
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)


func _decouvrir(x: Dictionary) -> String:
	var genres: Array = x.kinds
	var perte := 5 + 3 * genres.size()
	var gain := float(x.gain)
	s.pris = int(s.pris) + 1
	s.susp = clampf(float(s.susp) + 20.0, 0.0, 100.0)
	_rep(-perte)
	var t := ""
	if x.own or genres.has("vol") and x.emp == "aucun":
		var r := r2(gain * 2.0)
		if r > 0.0:
			_argent(-r, "Remboursement et dédommagement : %s" % x.client)
		t = "remboursement et dédommagement de %s" % Partie.euros(r)
		if int(s.pris) >= 3 or gain >= 300.0:
			_argent(-AMENDE, "Amende de la répression des fraudes")
			t += " et amende de %s de la répression des fraudes" % Partie.euros(AMENDE)
	else:
		s.avert[x.emp] = int(s.avert.get(x.emp, 0)) + 1
		var e := carriere.employeur()
		if e.get("id") == x.emp:
			t = _sanction(e, ReglesAtelier.rond(gain))
		else:
			t = "votre ancien patron porte plainte"
			_argent(-ReglesAtelier.rond(gain), "Dédommagement à votre ancien employeur")
	_noter("%s%s : arnaque découverte, %s." % [x.client, " (%s)" % x.voiture if str(x.voiture) != "" else "", t])
	Interface.notifier("Arnaque découverte ! %s%s Conséquence : %s, réputation −%d." % ["" if genres.has("stock") else "%s revient, l'air furieux. " % x.client, " ".join(genres.map(func(k: String) -> String: return COMMENT[k])), t, perte], "alerte")
	Partie.emettre("carriere:arnaque_decouverte", {"client": x.client, "genres": genres, "comptoir": false, "sanction": t})
	return t


## Chaque jour (js/49 day) : les soupçons retombent, les arnaques à échéance sont découvertes ou oubliées. force : "pris" | "libre".
func jour_suivant(force := "") -> int:
	s.susp = clampf(float(s.susp) - 1.0, 0.0, 100.0)
	var n := 0
	for x: Dictionary in (s.pend as Array).duplicate():
		if force == "" and int(x.due) > Partie.jour:
			continue
		(s.pend as Array).erase(x)
		var pr := 1.0 if force == "pris" else (0.0 if force == "libre" else float(risque(x.kinds).later))
		if float(rnd.call()) < pr:
			_decouvrir(x)
			n += 1
		else:
			s.susp = clampf(float(s.susp) - 2.0, 0.0, 100.0)
	return n


## Section « Honnêteté » du carnet (js/49 carnetHTML, crochet Atelier.textes_carnet) ; "" tant qu'il n'y a rien à dire.
func texte_carnet() -> String:
	if int(s.fraudes) == 0 and int(s.pris) == 0:
		return ""
	var t := "[b]Honnêteté[/b]\nSoupçons dans le quartier : [b]%d / 100[/b] · %d arnaque(s), %d découverte(s) · surplus empoché %s" % [int(ReglesAtelier.rond(float(s.susp))), int(s.fraudes), int(s.pris), Partie.euros(float(s.gain))]
	if not (s.pend as Array).is_empty():
		t += " · %d client(s) qui pourraient encore s'en apercevoir" % (s.pend as Array).size()
	for h: Dictionary in (s.hist as Array).slice(0, 4):
		t += "\n[color=#c8ccd2]Jour %d : %s[/color]" % [int(h.jour), h.t]
	return t
