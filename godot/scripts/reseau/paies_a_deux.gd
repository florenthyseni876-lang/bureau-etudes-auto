class_name PaiesADeux
extends RefCounted
## Paies versées par l'hôte à l'autre joueur (js/56 message « pay », js/57 payTo et flushDue). Chacun a son argent, dans sa propre
## partie. L'hôte calcule la somme, la note comme due DANS SA SAUVEGARDE, puis l'envoie ; l'invité l'écrit tout de suite dans la
## sienne et répond par un reçu, qui efface la dette. Chaque paie a son identifiant : une coupure à n'importe quel moment ne la
## perd pas (elle est renvoyée à la prochaine rencontre) et ne la double pas (déjà reçue : seulement un nouveau reçu).
##
## Section « reseau » de la sauvegarde : {moi, dues: {joueur → [{id, x, motif}]}, recues: [id…]}.

const MAXIMUM := 100000.0           ## € par paie : au-delà, le message est jeté (la plus grosse facture est très loin de là)
const MEMOIRE := 300                ## derniers reçus gardés
const PART_CHEZ_PATRON := "meca"    ## hôte patron : l'invité est payé comme un mécanicien (part de la main-d'œuvre)

var moi := ""                       ## identifiant de cette partie, tiré au hasard : l'hôte y rattache ce qu'il doit
var dues := {}
var recues: Array = []
var engages: Array = []             ## invité : apports versés à un hôte (AssociesADeux) [{id, x, autre, garage, hote, poste, fait}] ; fait : garage acheté
var traites := {}                   ## hôte : apports déjà jugés, identifiant → "" (acheté) ou raison du refus


static func identifiant() -> String:
	return Crypto.new().generate_random_bytes(12).hex_encode()


func ecrire() -> Dictionary:
	return {"moi": moi, "dues": dues.duplicate(true), "recues": recues.duplicate(), "engages": engages.duplicate(true), "traites": traites.duplicate()}


func lire(d: Dictionary) -> void:
	moi = str(d.get("moi", ""))
	dues = (d.get("dues", {}) as Dictionary).duplicate(true)
	recues = (d.get("recues", []) as Array).duplicate()
	engages = (d.get("engages", []) as Array).duplicate(true)
	traites = (d.get("traites", {}) as Dictionary).duplicate()


## Hôte : ce qui revient à l'invité pour une voiture qu'il a rendue. Salarié : la paie du poste, comme pour l'hôte. Patron : la
## facture entre au compte du garage, qui lui paie sa part de la main-d'œuvre (sur le web, un invité non associé n'avait rien).
static func part(job: Dictionary, employeur: Dictionary) -> float:
	if not employeur.get("net", false):
		return clampf(float(job.pay), 0.0, MAXIMUM)
	return clampf(ReglesAtelier.r2(maxf(0.0, float(job.mainOeuvre)) * float(Catalogues.emploi(PART_CHEZ_PATRON).get("part", 0.55))), 0.0, MAXIMUM)


func devoir(joueur: String, x: float, motif: String) -> void:
	if x < 0.01 or joueur == "":
		return
	if not dues.has(joueur):
		dues[joueur] = []
	while x >= 0.01:                    # une grosse somme part en plusieurs paies : chacune tient dans la borne du message
		var y := ReglesAtelier.r2(minf(x, MAXIMUM))
		(dues[joueur] as Array).append({"id": identifiant(), "x": y, "motif": MessagesReseau.sans_controle(motif).left(120)})
		x = ReglesAtelier.r2(x - y)


func a_verser(joueur: String) -> Array:
	return dues.get(joueur, [])


func recu(joueur: String, id: String) -> void:
	var l: Array = dues.get(joueur, [])
	dues[joueur] = l.filter(func(p: Dictionary) -> bool: return p.id != id)
	if dues[joueur].is_empty():
		dues.erase(joueur)
