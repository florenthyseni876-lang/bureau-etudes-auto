class_name Qcm
extends RefCounted
## Questionnaire de mécanique (js/42 quiz) : entretien d'embauche (5 questions, 4 bonnes réponses) et examens des
## diplômes (6 à 10 questions). Questions tirées au hasard dans emplois.json « qcm » (js/42 BANK), réponses mélangées.
##   Qcm.lancer(titre, n, min, intro, fin: Callable(reussi: bool, score: int, n: int, ratees: Array))
## Qcm.courant : questionnaire affiché (tests : Qcm.courant.items[Qcm.courant.i].a est l'indice de la bonne réponse).

static var courant: Qcm

var titre := ""
var intro := ""
var minimum := 0
var items: Array = []        ## [{q, opts: [4 textes], a: indice de la bonne réponse, good: texte de la bonne réponse}]
var i := 0
var score := 0
var ratees: Array = []
var fin: Callable


static func tirage(n: int, rng: RandomNumberGenerator) -> Array:
	var banque: Array = Catalogues.donnees("emplois").get("qcm", [])
	var idx := range(banque.size())
	for k in range(idx.size() - 1, 0, -1):
		var j := rng.randi() % (k + 1)
		var t: int = idx[k]
		idx[k] = idx[j]
		idx[j] = t
	var out := []
	for k in mini(n, banque.size()):
		var b: Array = banque[idx[k]]
		var ordre := [0, 1, 2, 3]
		for m in range(3, 0, -1):
			var j := rng.randi() % (m + 1)
			var t: int = ordre[m]
			ordre[m] = ordre[j]
			ordre[j] = t
		out.append({"q": str(b[0]), "opts": ordre.map(func(o: int) -> String: return str(b[1 + o])), "a": ordre.find(0), "good": str(b[1])})
	return out


static func lancer(p_titre: String, n: int, p_min: int, p_intro: String, p_fin: Callable) -> Qcm:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var q := Qcm.new()
	q.titre = p_titre
	q.intro = p_intro
	q.minimum = p_min
	q.items = tirage(n, rng)
	q.fin = p_fin
	courant = q
	q._montrer()
	return q


func _montrer() -> void:
	var it: Dictionary = items[i]
	var p := Panneau.creer(titre, "Question %d sur %d · il faut %d bonnes réponses" % [i + 1, items.size(), minimum], 820.0, 560.0)
	var c := p.corps()
	if i == 0 and intro != "":
		p.texte(c, "[color=#9aa0a8]%s[/color]" % intro)
	var choix := ""
	for j in (it.opts as Array).size():
		choix += "\n[b]%s.[/b] %s" % ["ABCD"[j], it.opts[j]]
	p.texte(c, "[b]%s[/b]\n%s" % [it.q, choix])
	var boutons := []
	for j in (it.opts as Array).size():
		var k := j
		boutons.append(["Réponse %s" % "ABCD"[j], func() -> void: repondre(k, p)])
	p.carte(c, "Votre réponse", "", [], boutons)
	p.fermeture_echap = false
	Interface.ouvrir(p)


## Répond à la question affichée (indice de la réponse choisie).
func repondre(j: int, p: Panneau = null) -> void:
	var it: Dictionary = items[i]
	if j == int(it.a):
		score += 1
	else:
		ratees.append(it)
	i += 1
	if p:
		p.fermer()
	if i < items.size():
		_montrer()
		return
	courant = null
	fin.call(score >= minimum, score, items.size(), ratees)


## Texte « À retenir » des questions ratées.
static func a_retenir(miss: Array) -> String:
	if miss.is_empty():
		return ""
	return "[color=#9aa0a8]À retenir :[/color]\n" + "\n".join(miss.map(func(m: Dictionary) -> String: return "• %s\n   [i]%s[/i]" % [m.q, m.good]))
