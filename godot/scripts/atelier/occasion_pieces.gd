class_name OccasionPieces
extends RefCounted
## Revente des pièces usagées (portage de js/48-meca-occasion.js, MWO) :
##   - FERRAILLE : valeur selon la matière (métal au poids, plomb des batteries, métaux précieux des sondes et bougies,
##     consigne des pièces d'échange) ; huile, liquides, filtres en papier, courroies et pneus : recyclage, rien.
##   - OCCASION : une pièce encore bonne se met en vente ; des particuliers l'achètent de 8 h à 20 h (prix bas : vite ;
##     prix haut : il faut attendre ; certains négocient −10 %).
##   - REMISE EN ÉTAT (établi) : disques rectifiés, batterie rechargée, alternateur, démarreur, injecteurs refaits ; un kit,
##     du temps, le niveau de la pièce ; la pièce se revend 35 % plus cher.
## État (section atelier, clé « occ ») : {ann: [{id, it, prix, niv, jour}], ventes, gain, renov, seq}.

const ANN_MAX := 6
const R := {
	"huile": {"f": 0.0, "t": "dechet"}, "filtre_huile": {"f": 0.08, "t": "fer"}, "filtre_air": {"f": 0.0, "t": "dechet"}, "filtre_hab": {"f": 0.0, "t": "dechet"},
	"bougies": {"f": 0.06, "t": "precieux"}, "plaq_av": {"f": 0.08, "t": "fer"}, "plaq_ar": {"f": 0.08, "t": "fer"},
	"disq_av": {"f": 0.14, "t": "fer", "o": 65, "d": 0.9, "r": {"min": 40, "kit": 0.04, "g": 35, "txt": "Rectification au tour : surfaces planes, épaisseur contrôlée au-dessus de la cote mini."}},
	"disq_ar": {"f": 0.14, "t": "fer", "o": 65, "d": 0.8, "r": {"min": 40, "kit": 0.04, "g": 35, "txt": "Rectification au tour : surfaces planes, épaisseur contrôlée au-dessus de la cote mini."}},
	"pneus": {"f": 0.0, "t": "pneu", "o": 55, "d": 1.4},
	"batterie": {"f": 0.12, "t": "plomb", "o": 45, "d": 1.2, "r": {"min": 30, "kit": 0.03, "g": 30, "txt": "Recharge lente et désulfatation, puis test de capacité."}},
	"courroie_acc": {"f": 0.0, "t": "dechet"}, "courroie_dist": {"f": 0.03, "t": "fer"}, "liquide_frein": {"f": 0.0, "t": "dechet"},
	"amort": {"f": 0.1, "t": "fer", "o": 50, "d": 0.8}, "embrayage": {"f": 0.1, "t": "fer"}, "ampoules": {"f": 0.0, "t": "dechet"}, "essuie": {"f": 0.0, "t": "dechet"},
	"alternateur": {"f": 0.2, "t": "consigne", "o": 70, "d": 1.1, "r": {"min": 90, "kit": 0.12, "g": 70, "txt": "Charbons, roulements et régulateur neufs, débit contrôlé au banc."}},
	"demarreur": {"f": 0.2, "t": "consigne", "o": 70, "d": 1.0, "r": {"min": 80, "kit": 0.1, "g": 70, "txt": "Lanceur, charbons et bagues neufs, essai à vide."}},
	"injecteurs": {"f": 0.18, "t": "consigne", "o": 65, "d": 1.0, "r": {"min": 60, "kit": 0.1, "g": 65, "txt": "Nettoyage aux ultrasons, joints neufs, débit et pulvérisation contrôlés au banc."}},
	"sonde_lambda": {"f": 0.2, "t": "precieux"},
	"bobines": {"f": 0.05, "t": "fer"}, "vanne_egr": {"f": 0.12, "t": "fer"}, "fap": {"f": 0.15, "t": "precieux"}, "turbo": {"f": 0.25, "t": "consigne"}, "filtre_gazole": {"f": 0.0, "t": "dechet"},
	"thermostat": {"f": 0.05, "t": "fer"}, "pompe_eau": {"f": 0.08, "t": "fer"}, "radiateur": {"f": 0.12, "t": "fer", "o": 50, "d": 0.7}, "durite": {"f": 0.0, "t": "dechet"},
	"ventilateur": {"f": 0.08, "t": "fer", "o": 60, "d": 0.6}, "joint_culasse": {"f": 0.0, "t": "dechet"}, "capteur_pmh": {"f": 0.05, "t": "fer"}, "capteur_arbre": {"f": 0.05, "t": "fer"},
	"debitmetre": {"f": 0.06, "t": "fer"}, "sonde_temp": {"f": 0.0, "t": "dechet"}, "pompe_carburant": {"f": 0.08, "t": "fer"}, "catalyseur": {"f": 0.3, "t": "precieux"},
	"joint_cc": {"f": 0.0, "t": "dechet"}, "joint_spi": {"f": 0.0, "t": "dechet"}, "rotule": {"f": 0.08, "t": "fer"}, "roulement": {"f": 0.06, "t": "fer"}, "cardan": {"f": 0.2, "t": "consigne"},
	"volant_bimasse": {"f": 0.1, "t": "fer"},
}
const MAT := {"dechet": "Déchet : recyclage gratuit, ne rapporte rien.", "pneu": "Pneus usés : recyclage gratuit, ne rapportent rien.", "fer": "Ferraille, payée au poids.",
	"plomb": "Plomb de la batterie, bien payé au recyclage.", "precieux": "Contient des métaux précieux (platine) : payé au recyclage.",
	"consigne": "Pièce d'échange standard : le magasin rembourse la consigne."}
const NIV := {"bas": {"k": 0.8, "p": 2.2, "nom": "Prix bas"}, "juste": {"k": 1.0, "p": 1.0, "nom": "Prix du marché"}, "haut": {"k": 1.25, "p": 0.45, "nom": "Prix haut"}}
const ACH := ["Un particulier", "Un étudiant bricoleur", "Un garagiste du quartier", "Un collectionneur", "Une mère de famille", "Un retraité passionné", "Un jeune conducteur"]

var etat := {"ann": [], "ventes": 0, "gain": 0.0, "renov": 0, "seq": 0}
var rnd: Callable = func() -> float: return randf()


static func rond(x: float) -> float:
	return ReglesAtelier.rond(x)


static func regle(it: Dictionary) -> Dictionary:
	return R.get(str(it.id), {"f": 0.08, "t": "fer"})


## Prix de référence de la pièce : prix du modèle à la dépose, ou prix payé pour une neuve, ou prix catalogue.
static func pv(it: Dictionary) -> float:
	if float(it.get("pv", 0.0)) > 0.0:
		return float(it.pv)
	if it.k == "neuve" and float(it.get("paye", 0.0)) > 0.0:
		return float(it.paye)
	return float(Catalogues.piece(str(it.id)).get("prix", 0.0))


## Pièce neuve du stock de l'employeur (la revendre, c'est du vol).
static func volee(it: Dictionary) -> bool:
	return it.k == "neuve" and str(it.get("src", "")) == "etagere"


static func ferraille(it: Dictionary) -> float:
	var f := float(regle(it).f)
	return maxf(1.0, rond(pv(it) * f)) if f > 0.0 else 0.0


static func texte_ferraille(it: Dictionary) -> String:
	return str(MAT.get(str(regle(it).t), MAT.fer))


static func occasion_ok(it: Dictionary) -> bool:
	if it.k == "neuve":
		return true
	var r := regle(it)
	return r.has("o") and float(it.get("u", 0)) <= float(r.o)


## Prix d'occasion « juste » (js/48 occV) : moitié du neuf comme neuve, décroît avec l'usure, +35 % remise en état.
static func valeur_occasion(it: Dictionary) -> float:
	if it.k == "neuve":
		return rond(pv(it) * 0.7)
	if not occasion_ok(it):
		return 0.0
	var k := pow(1.0 - float(it.u) / 100.0, 0.8) * 0.5 * (1.35 if it.get("ren", false) else 1.0)
	return maxf(ferraille(it) + 2.0, rond(pv(it) * k))


static func cout_kit(it: Dictionary) -> float:
	return maxf(3.0, rond(pv(it) * float(regle(it).r.kit)))


## Ce que rapporte une remise en état (js/48 renGain) ; elle n'est proposée que si elle rapporte.
static func gain_remise(it: Dictionary) -> float:
	var rg := regle(it)
	if not rg.has("r"):
		return 0.0
	var u2 := maxf(0.0, float(it.u) - float(rg.r.g))
	var v := ferraille(it)
	if rg.has("o") and u2 <= float(rg.o):
		v = maxf(ferraille(it) + 2.0, rond(pv(it) * pow(1.0 - u2 / 100.0, 0.8) * 0.5 * 1.35))
	return v - maxf(valeur_occasion(it) if occasion_ok(it) else ferraille(it), 0.0) - cout_kit(it)


static func remise_ok(it: Dictionary) -> bool:
	return regle(it).has("r") and not it.get("ren", false) and float(it.get("u", 0)) >= 20.0 and gain_remise(it) > 0.0


static func texte_valeur(it: Dictionary) -> String:
	if it.k == "neuve":
		return "Pièce neuve dans sa boîte : environ %s en vente entre particuliers.%s" % [Partie.euros(valeur_occasion(it)), " Elle appartient à votre employeur : la revendre, c'est du vol." if volee(it) else ""]
	var o := valeur_occasion(it)
	var f := ferraille(it)
	var r := regle(it)
	var t := "Ferraille : %s." % (Partie.euros(f) if f > 0.0 else "0 €")
	if o > 0.0:
		t += " Occasion : environ %s." % Partie.euros(o)
	elif r.has("o"):
		t += " Trop usée pour l'occasion (maxi %d %% d'usure)%s." % [int(r.o), " : remettez-la en état à l'établi" if remise_ok(it) else ""]
	return t


## Met en vente la pièce n° i de l'inventaire (js/48 list) → "" ou la raison.
func mettre_en_vente(a: Atelier, i: int, niv: String) -> String:
	if i < 0 or i >= a.inventaire.objets.size():
		return "Pièce introuvable."
	var it: Dictionary = a.inventaire.objets[i]
	if it.k != "usagee" and it.k != "neuve":
		return "Pièce introuvable."
	if InventaireAtelier.bloquee(it, a.ordres):
		return "Ce client veut récupérer cette pièce : vous ne pouvez pas la vendre."
	if not occasion_ok(it):
		return "Pièce trop usée pour l'occasion : vendez-la à la ferraille."
	if (etat.ann as Array).size() >= ANN_MAX:
		return "Vous avez déjà %d annonces en cours." % ANN_MAX
	var n: Dictionary = NIV.get(niv, NIV.juste)
	var prix := rond(valeur_occasion(it) * float(n.k))
	a.inventaire.retirer(i)
	etat.seq = int(etat.seq) + 1
	(etat.ann as Array).append({"id": "a%d" % int(etat.seq), "it": it, "prix": prix, "niv": niv if NIV.has(niv) else "juste", "jour": Partie.jour})
	if volee(it) and a.vol_de_stock.is_valid():
		a.vol_de_stock.call(it, prix)   # le patron finira peut-être par s'en apercevoir (js/49)
	return ""


func retirer_annonce(a: Atelier, id: String) -> String:
	for an: Dictionary in etat.ann:
		if an.id == id:
			if a.inventaire.plein():
				return "Inventaire plein : impossible de reprendre la pièce."
			(etat.ann as Array).erase(an)
			a.inventaire.ajouter(an.it)
			return ""
	return ""


## Remet en état la pièce n° i (js/48 renov) : kit payé, temps passé, expérience, usure diminuée.
func remettre_en_etat(a: Atelier, i: int) -> String:
	if i < 0 or i >= a.inventaire.objets.size():
		return "Pièce introuvable."
	var it: Dictionary = a.inventaire.objets[i]
	if it.k != "usagee":
		return "Pièce introuvable."
	var p := Catalogues.piece(str(it.id))
	if InventaireAtelier.bloquee(it, a.ordres):
		return "Ce client veut récupérer cette pièce telle quelle."
	if not remise_ok(it):
		return "Cette pièce ne se remet pas en état."
	if a.niveau(str(p.comp)) < int(p.niv):
		return "Il faut %s niveau %d pour remettre cette pièce en état." % [ReglesAtelier.nom_competence(str(p.comp)).to_lower(), int(p.niv)]
	var c := cout_kit(it)
	if not Partie.depenser(c):
		return "Pas assez d'argent pour le kit de remise en état."
	var r: Dictionary = regle(it).r
	a.avancer_minutes(float(r.min))
	it.u = maxi(5, int(it.u) - int(r.g))
	it.ren = 1
	etat.renov = int(etat.renov) + 1
	a.ajouter_xp(str(p.comp), rond(float(r.min) * 0.25))
	Interface.notifier("%s remis(e) en état (%d min) : usure %d %%, revendable environ %s." % [p.nom, int(r.min), int(it.u), Partie.euros(valeur_occasion(it))], "bien")
	return ""


## Une heure de marché (js/48 tick) : chaque annonce a une chance de trouver preneur, plus à prix bas.
func heure_de_marche(reputation: float, forcer := false) -> int:
	if (etat.ann as Array).is_empty():
		return 0
	if not forcer and (Partie.minute < 8 * 60 or Partie.minute >= 20 * 60):
		return 0
	var rep := 1.0 + reputation / 200.0
	var nb := 0
	for an: Dictionary in (etat.ann as Array).duplicate():
		var age := maxi(0, Partie.jour - int(an.jour))
		var p := 0.05 * float(NIV[an.niv].p) * float(regle(an.it).get("d", 1.0)) * rep * (1.0 + minf(0.5, age * 0.08))
		if not forcer and float(rnd.call()) >= p:
			continue
		var neg := not forcer and float(rnd.call()) < 0.3
		var prix := rond(float(an.prix) * 0.9) if neg else float(an.prix)
		(etat.ann as Array).erase(an)
		etat.ventes = int(etat.ventes) + 1
		etat.gain = ReglesAtelier.r2(float(etat.gain) + prix)
		nb += 1
		Partie.gagner(prix)
		Interface.notifier("%s a acheté %s d'occasion : %s%s." % [ACH[int(floor(float(rnd.call()) * ACH.size()))], str(Catalogues.piece(str(an.it.id)).nom).to_lower(), Partie.euros(prix), " (après négociation)" if neg else ""], "bien")
		Partie.emettre("atelier:occasion_vendue", {"annonce": an, "prix": prix})
	return nb


func ecrire() -> Dictionary:
	return etat.duplicate(true)


func lire(d: Variant) -> void:
	etat = {"ann": [], "ventes": 0, "gain": 0.0, "renov": 0, "seq": 0}
	if d is Dictionary:
		etat.merge((d as Dictionary).duplicate(true), true)
