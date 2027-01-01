class_name Entretien
extends RefCounted
## Entretien d'embauche d'un candidat (portage de js/60 interview, stages, ivClick, ivEnd). Le web enchaîne sept échanges avant la décision ;
## ici l'essentiel d'abord (accueil, deux questions techniques, salaire), puis le joueur décide ou continue (parcours, mise en situation,
## motivation). Mêmes questions, mêmes réponses, même règle d'embauche : seul l'ordre change. Les réponses dépendent de la
## personnalité cachée du candidat et de ses vraies compétences ; ses réactions donnent des indices (notes). L'humeur
## (0 à 100) monte ou baisse à chaque réponse ; le salaire se négocie (contre-proposition, second tour).

const ESSENTIEL := ["accueil", "tech0", "tech1", "salaire"]
const SUITE := ["parcours", "situation", "motivation"]

var eq: Employes
var zid := ""
var cv: Dictionary
var rdv: Dictionary
var ordre: Array = ESSENTIEL + ["conclusion"]
var etape := 0
var humeur := 50.0
var notes: Array = []
var journal: Array = []
var annonce := 0.0
var offre := 0.0
var contre := 0.0
var second_tour := false
var noeud := {}              ## {q, ch: [{lab, f: Callable() → {txt, m, clue}, o}]}
var derniere := ""           ## dernière réplique du candidat
var fini := false


static func ouvrir(e: Employes, zone: String, r: Dictionary) -> Entretien:
	var c := e.cv_par_id(zone, str(r.cv))
	if c.is_empty() or r.etat != "arrive":
		return null
	var iv := Entretien.new()
	iv.eq = e
	iv.zid = zone
	iv.cv = c
	iv.rdv = r
	iv.humeur = 50.0 + ReglesEmployes.rond((float(c.perso.courtoisie) - 0.5) * 10.0)
	for a: Dictionary in e.G(zone).ann:
		if a.poste == c.poste:
			iv.annonce = float(a.salaire)
	r.en_cours = true
	iv.derniere = ReglesEmployes.accord(c, "Le/la candidat(e) s'assoit en face de vous, un dossier à la main.")
	iv._preparer()
	return iv


func _r() -> float:
	return float(eq.rnd.call())


func nom_etape() -> String:
	return ordre[mini(etape, ordre.size() - 1)]


## Il reste des questions que l'on n'a pas encore posées.
func peut_continuer() -> bool:
	return not fini and nom_etape() == "conclusion" and ordre.size() == ESSENTIEL.size() + 1


func continuer() -> void:
	if peut_continuer():
		ordre = ESSENTIEL + SUITE + ["conclusion"]
		_preparer()


static func humeur_texte(m: float) -> String:
	return "détendu(e)" if m >= 65.0 else ("attentif(ve)" if m >= 40.0 else ("tendu(e)" if m >= 25.0 else "crispé(e)"))


func _p(k: String) -> float:
	return float(cv.perso[k])


func _rep(txt: String, m: float, clue := "") -> Dictionary:
	return {"txt": txt, "m": m, "clue": clue}


## Domaine de la question technique i (js/60 dom).
func _dom(i: int) -> String:
	var decl: Dictionary = cv.decl
	var cl: Array = decl.keys().filter(func(k: String) -> bool: return (float(decl[k]) > 0.0 and k != "preparation") or (cv.poste == "receptionniste" and k == "accueil"))
	cl = Entretien.tri_stable(cl, func(k: String) -> float: return -float(decl[k]))
	if cl.is_empty():
		return "diagnostic"
	return cl[0] if i == 0 else (cl[1] if cl.size() > 1 else cl[0])


## Tri stable croissant selon une clé (comme Array.prototype.sort de js, qui garde l'ordre des égaux).
static func tri_stable(l: Array, cle: Callable) -> Array:
	var r := l.duplicate()
	for i in range(1, r.size()):
		var x: Variant = r[i]
		var j := i - 1
		while j >= 0 and float(cle.call(r[j])) > float(cle.call(x)):
			r[j + 1] = r[j]
			j -= 1
		r[j + 1] = x
	return r


## Jugement d'une réponse technique (js/60 verdict).
func _verdict(d: String, diff: float) -> Dictionary:
	var t := float(cv.vrai.get(d, 0))
	var cl := float(cv.decl.get(d, 0))
	var m := t - diff * 1.3 + (_r() - 0.5) * 1.2 + (humeur - 50.0) / 60.0
	if m > 1.0:
		return {"k": "bon", "clue": "compétent", "txt": "répond avec précision et assurance, cite un cas concret."}
	if m > -0.5:
		return {"k": "moyen", "clue": "correct", "txt": "répond correctement, mais de façon un peu scolaire."}
	if cl > t + 1.0:
		return {"k": "bluff", "clue": "bluffe", "txt": "enchaîne du jargon sans vraiment répondre : il/elle bluffe."}
	if m > -2.0:
		return {"k": "hesite", "clue": "hésite", "txt": "hésite, se reprend, se contredit à mi-phrase."}
	return {"k": "faible", "clue": "faible", "txt": "bafouille : visiblement, ce n'est pas son domaine."}


func _e(x: float) -> String:
	return Partie.euros(x)


func _preparer() -> void:
	match nom_etape():
		"accueil":
			noeud = {"q": "Votre rendez-vous est là. Comment commencez-vous ?", "ch": [
				{"lab": "« Bonjour, installez-vous, merci d'être venu(e). » (aimable)", "f": func() -> Dictionary:
					return _rep("« Merci… (sourit nerveusement) Excusez-moi, je suis un peu stressé(e). »", 6, "nerveux") if _p("stress") > 0.6 else _rep("« Merci, c'est un plaisir. Votre garage est très bien tenu. »", 8)},
				{"lab": "« Bonjour. Asseyez-vous, on va droit au but. » (neutre)", "f": func() -> Dictionary: return _rep("« Très bien, allons-y. »", 2)},
				{"lab": "« Vous avez de la chance que je vous reçoive. Convainquez-moi vite. » (exigeant)", "f": func() -> Dictionary:
					if _p("stress") > 0.55:
						return _rep("(se raidit) « Euh… oui, bien sûr. »", -8, "stressé")
					if _p("courtoisie") < 0.4:
						return _rep("(hausse un sourcil) « On peut être courtois des deux côtés, non ? »", -10, "susceptible")
					return _rep("« Je suis là pour ça. Allez-y, posez vos questions. »", 1)},
				{"lab": "« Vous étiez où hier soir ? » (piège)", "f": func() -> Dictionary:
					if _p("honnete") < 0.4:
						return _rep("« Euh… chez des amis. (détourne le regard) »", -5, "esquive")
					if _p("stress") > 0.55:
						return _rep("(s'énerve) « En quoi ça vous regarde ? »", -14, "s'énerve")
					return _rep("(sourit) « Une question piège ? Chez moi, à relire votre annonce. »", 3, "rassure")}]}
		"parcours":
			var exp: Array = cv.exp
			var deuxieme: Dictionary
			if cv.trou:
				deuxieme = {"lab": "« Il y a un trou dans votre CV : que s'est-il passé ? »", "f": func() -> Dictionary:
					return _rep("« Une période difficile : un souci familial, puis une formation. Je préfère être franc(he). »", 2, "sincère") if _p("honnete") > 0.6 else _rep("« Euh… des missions, un peu de tout. C'est compliqué à expliquer. »", -6, "hésite")}
			else:
				deuxieme = {"lab": "« Pourquoi avoir quitté votre dernier poste ? »", "f": func() -> Dictionary:
					return _rep("« Pour évoluer : j'avais fait le tour du poste. »", 2) if _p("honnete") > 0.55 else _rep("« Mon patron était nul, tout le monde le disait. (hausse les épaules) »", -5, "critique")}
			noeud = {"q": "Parlons du parcours.", "ch": [
				{"lab": "« Parlez-moi de votre parcours. »", "f": func() -> Dictionary:
					if cv.enj and _p("honnete") < 0.5:
						return _rep("« J'ai géré des ateliers entiers, enfin… surtout en renfort. Disons que j'ai touché à tout. »", -2, "exagère")
					if not exp.is_empty():
						var l := ", puis ".join(exp.map(func(x: Dictionary) -> String: return "chez %s (%d an%s)" % [x.lieu, int(x.ans), "s" if int(x.ans) > 1 else ""]))
						return _rep("« J'ai travaillé %s. J'ai appris sur le tas et en formation. »" % l, 3)
					return _rep("« C'est mon premier emploi, mais j'ai fait mes stages en atelier et j'ai envie d'apprendre. »", 3)},
				deuxieme,
				{"lab": "« Montrez-moi vos diplômes. »", "f": func() -> Dictionary:
					return _rep("« Je les ai oubliés chez moi… je vous les enverrai. (tripote son stylo) »", -8, "ment") if cv.faux else _rep("« Les voici. » Les justificatifs sont en règle.", 4, "diplômes vérifiés")},
				{"lab": "« Passons au technique. »", "f": func() -> Dictionary: return _rep("« Volontiers. »", 0)}]}
		"tech0", "tech1":
			var d := _dom(0 if nom_etape() == "tech0" else 1)
			var dn := str(ReglesEmployes.CNOM.get(d, d)).to_lower()
			noeud = {"q": "Question technique : %s." % dn, "ch": [
				{"lab": "« Décrivez les étapes d'une opération courante en %s. » (facile)" % dn, "f": func() -> Dictionary:
					var v := _verdict(d, 1.0)
					return {"txt": "Le/la candidat(e) " + str(v.txt), "m": 4 if v.k == "bon" else (1 if v.k == "moyen" else -3), "clue": v.clue, "d": d, "v": v.k}},
				{"lab": "« Quelle erreur fréquente faut-il éviter en %s ? » (précise)" % dn, "f": func() -> Dictionary:
					var v := _verdict(d, 3.0)
					return {"txt": "Le/la candidat(e) " + str(v.txt), "m": 6 if v.k == "bon" else (0 if v.k == "moyen" else -4), "clue": v.clue, "d": d, "v": v.k}},
				{"lab": "« Un collègue vous conseille de sauter une étape de contrôle pour gagner du temps. Vous faites quoi ? » (piège)", "f": func() -> Dictionary:
					return _rep("« Je ne saute rien : si ça casse, c'est moi qui le paierai. »", 5, "rigoureux") if _p("honnete") > 0.55 else _rep("« Ça arrive… tant que le client ne voit rien, non ? »", -6, "bâcle")}]}
		"situation":
			noeud = {"q": "Mise en situation : un client mécontent revient, sa voiture refait le même bruit.", "ch": [
				{"lab": "« Que lui dites-vous ? »", "f": func() -> Dictionary:
					if _p("courtoisie") > 0.55 and _p("stress") < 0.6:
						return _rep("« Je reprends la voiture devant lui, je m'excuse sans me justifier et je cherche. »", 5, "rassure")
					if _p("courtoisie") < 0.4:
						return _rep("« Je lui explique que ce n'est pas forcément notre travail. »", -5, "défensif")
					return _rep("« Je… préviens quelqu'un d'autre. Je n'aime pas les conflits. »", -3, "fuit")},
				{"lab": "« Et s'il se met à crier ? » (pression)", "f": func() -> Dictionary:
					return _rep("(s'énerve) « Je ne vais pas me laisser parler comme ça ! »", -9, "s'énerve") if _p("stress") > 0.6 else _rep("« Je respire, je baisse le ton, je le laisse se vider. »", 4, "calme")},
				{"lab": "« Et si c'était vraiment votre erreur ? »", "f": func() -> Dictionary:
					return _rep("« Je l'avoue et je répare gratuitement. Ça arrive à tout le monde. »", 5, "honnête") if _p("honnete") > 0.55 else _rep("« Je chercherais d'abord une autre explication… »", -6, "esquive")}]}
		"motivation":
			noeud = {"q": "Motivation et disponibilité.", "ch": [
				{"lab": "« Pourquoi chez nous ? »", "f": func() -> Dictionary:
					return _rep("« J'aime la mécanique et votre garage est en train de grandir : je veux y évoluer. »", 5, "motivé") if _p("motiv") > 0.6 else _rep("« C'est près de chez moi, et le salaire est correct. »", -2, "peu motivé")},
				{"lab": "« Où vous voyez-vous dans trois ans ? »", "f": func() -> Dictionary:
					return _rep("« Chef d'équipe, peut-être, ou à mon compte un jour. »", 3) if _p("motiv") > 0.55 else _rep("« Honnêtement ? Je n'y ai pas pensé. »", -3, "peu motivé")},
				{"lab": "« Horaires, samedis, astreintes : vous êtes disponible ? »", "f": func() -> Dictionary:
					return _rep("« Sans problème, je m'adapte. »", 3, "flexible") if _p("ponct") > 0.55 else _rep("« Pas avant 9 h, et pas le samedi si possible. »", -4, "peu disponible")}]}
		"salaire":
			var x := float(cv.pret)
			var react := func(o: float) -> Dictionary:
				var pl := ReglesEmployes.plancher(cv, humeur)
				offre = o
				if o >= x:
					return _rep("« Parfait, ça me convient très bien. »", 5, "satisfait")
				if o >= pl:
					contre = 0.0
					return _rep("« Ce n'est pas tout à fait ce que j'espérais, mais je peux accepter. »", -1, "accepte à contrecœur")
				contre = pl
				return _rep("« Ça me paraît trop bas. Je ne descendrai pas sous %s. »" % _e(pl), -5, "contre-propose")
			var m90 := ReglesEmployes.rond(x * 0.9 / 10.0) * 10.0
			var m80 := ReglesEmployes.rond(x * 0.8 / 10.0) * 10.0
			var p105 := ReglesEmployes.rond(x * 1.05 / 10.0) * 10.0
			noeud = {"q": "Salaire : « Je pensais à %s brut par mois. » (le poste est annoncé à %s)" % [_e(x), _e(annonce if annonce > 0.0 else x)], "ch": [
				{"lab": "« D'accord pour %s. »" % _e(x), "f": react.bind(x)},
				{"lab": "« Je peux aller à %s. » (−10 %%)" % _e(m90), "f": react.bind(m90)},
				{"lab": "« Plutôt %s. » (−20 %%)" % _e(m80), "f": react.bind(m80)},
				{"lab": "« Je vous propose %s : j'attends de l'engagement. » (+5 %%)" % _e(p105), "f": func() -> Dictionary: return _rep("« Merci, je m'engage à fond. »", 8, "reconnaissant"), "o": p105}]}
		"conclusion":
			noeud = {}


## Choix de la réponse i (js/60 ivClick) : humeur, indices, 5 minutes de jeu, échange suivant.
func choisir(i: int) -> void:
	if noeud.is_empty() or fini:
		return
	var ch: Dictionary = noeud.ch[i]
	var r: Dictionary = (ch.f as Callable).call()
	if ch.has("o"):
		offre = float(ch.o)
	humeur = clampf(humeur + float(r.get("m", 0)), 0.0, 100.0)
	var clue := str(r.get("clue", ""))
	if clue != "" and not notes.has(clue):
		notes.append(clue)
	journal.append({"q": noeud.q, "a": ch.lab, "r": r.txt})
	derniere = ReglesEmployes.accord(cv, str(r.txt))
	if eq.carriere and eq.carriere.jeu and eq.carriere.jeu.atelier:
		eq.carriere.jeu.atelier.avancer_minutes(5)
	if nom_etape() == "salaire" and contre > 0.0 and not second_tour:
		second_tour = true
		var c := contre
		noeud = {"q": "Il/elle maintient %s brut par mois." % _e(c), "ch": [
			{"lab": "« D'accord pour %s. »" % _e(c), "f": func() -> Dictionary: return _rep("« Merci. »", 3, "négocie"), "o": c},
			{"lab": "« Je maintiens %s. »" % _e(offre), "f": func() -> Dictionary:
				return _rep("« Soit. »" if offre >= ReglesEmployes.plancher(cv, humeur) else "« Dans ces conditions, je vais devoir réfléchir. »", -3)}]}
		return
	etape += 1
	_preparer()


## Décision finale (js/60 ivEnd) : "hire", "keep" ou "no". Renvoie {embauche: bool, txt}.
func conclure(dec: String) -> Dictionary:
	fini = true
	cv.notes = notes.map(func(n: String) -> String: return "• " + n)
	eq.fin_rdv(zid, rdv)
	if dec == "hire":
		var pl := ReglesEmployes.plancher(cv, humeur)
		var off := offre if offre > 0.0 else float(cv.pret)
		var ailleurs := _r() < float(eq.cfg.ailleurs)
		if off >= pl * 0.98 and humeur >= 25.0 and not ailleurs:
			eq.embaucher(zid, str(cv.id), off)
			return {"embauche": true, "txt": ReglesEmployes.accord(cv, "%s est embauché(e) comme %s à %s brut par mois. Il/elle commence tout de suite.") % [cv.nom, str(ReglesEmployes.poste(str(cv.poste)).nom).to_lower(), _e(off)]}
		cv.statut = "refuse"
		var why := "a trouvé un autre poste entre-temps" if ailleurs else ("juge le salaire insuffisant" if off < pl * 0.98 else "n'a pas aimé l'entretien")
		return {"embauche": false, "txt": "%s décline l'offre : %s." % [cv.nom, why]}
	if dec == "keep":
		cv.statut = "garde"
		return {"embauche": false, "txt": ReglesEmployes.accord(cv, "%s est mis(e) de côté.") % cv.nom}
	cv.statut = "rejete"
	return {"embauche": false, "txt": "Candidature de %s refusée." % cv.nom}


## Entretien interrompu (panneau fermé) : le candidat est mis de côté (js/60 ivAbort).
func interrompre() -> void:
	if fini:
		return
	fini = true
	cv.statut = "garde"
	cv.notes = notes.map(func(n: String) -> String: return "• " + n)
	eq.fin_rdv(zid, rdv)
	Interface.notifier("Entretien interrompu : le candidat est mis de côté.", "info")
