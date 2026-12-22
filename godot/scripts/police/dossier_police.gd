class_name DossierPolice
extends RefCounted
## Dossier du conducteur (js/62 : S.police), section « police » de la sauvegarde : points du permis, avis de contravention,
## avis à recevoir par courrier (dettes), nombre d'affaires.

var points := BaremePolice.POINTS_MAX
var avis: Array = []        ## [{no, jour, heure, motifs, montant, points, lieu, statut}], le plus récent d'abord
var dettes: Array = []      ## [{montant, motifs, points, jour}]
var derniere := 1           ## jour de la dernière sanction (un point revient après 7 jours sans infraction)
var seq := 0                ## numéro du dernier avis
var scenes := 0             ## affaires déjà lancées


func ecrire() -> Dictionary:
	return {"points": points, "avis": avis.duplicate(true), "dettes": dettes.duplicate(true), "derniere": derniere, "seq": seq, "scenes": scenes}


func lire(d: Dictionary) -> void:
	points = clampi(int(d.get("points", BaremePolice.POINTS_MAX)), 0, BaremePolice.POINTS_MAX)
	var a: Variant = d.get("avis", [])
	avis = a if a is Array else []
	var e: Variant = d.get("dettes", [])
	dettes = e if e is Array else []
	derniere = int(d.get("derniere", Partie.jour))
	seq = int(d.get("seq", 0))
	scenes = int(d.get("scenes", 0))



## Courrier du matin (js/62 : courrier) : les avis dus arrivent et sont prélevés ; un point revient après sept jours sans
## infraction. Renvoie {total, points, recupere}.
func courrier(jour: int) -> Dictionary:
	var total := 0.0
	var retrait := 0
	for d: Dictionary in dettes:
		var a := sanctionner(d.motifs, d.montant, int(d.points), "avis reçu par courrier", "payée")
		a.jour = jour
		total += a.montant
		retrait += int(d.points)
	dettes.clear()
	if total > 0.0:
		derniere = jour
	var recupere := jour - derniere >= 7 and points < BaremePolice.POINTS_MAX
	if recupere:
		points += 1
		derniere = jour
	return {"total": total, "points": retrait, "recupere": recupere}


## Inscrit un avis de contravention numéroté et retire les points ; renvoie l'avis.
func sanctionner(motifs: Array, montant: float, retrait: int, lieu: String, statut: String) -> Dictionary:
	seq += 1
	points = maxi(0, points - retrait)
	if montant > 0.0 or retrait > 0:
		derniere = Partie.jour
	var a := {"no": "PV-%04d" % seq, "jour": Partie.jour, "heure": Partie.heure_texte(), "motifs": motifs, "montant": montant,
		"points": retrait, "lieu": lieu, "statut": statut}
	avis.push_front(a)
	if avis.size() > 30:
		avis.pop_back()
	return a
