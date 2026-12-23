class_name MesMoteursBE
extends RefCounted
## Moteurs enregistrés par le joueur (portage de js/27-mes-moteurs.js) : tous les réglages de l'étape Moteur, à remonter dans n'importe quelle
## voiture. La liste est rangée avec la partie : `e.G.moteurs`, 60 au plus, le plus récent d'abord.

const MAX := 60


## Réglages gardés : ceux de l'étape Moteur, sauf l'entretien.
static func cles() -> Array:
	var def: Dictionary = OutilsBE.table("DEF")
	var l := []
	for g: Dictionary in OutilsBE.table("UI").moteur:
		for it: Dictionary in g.items:
			if def.has(it.k) and it.k != "oilInt" and it.k != "kmYear" and not l.has(it.k):
				l.append(it.k)
	return l


static func liste(e: EntrepriseBE) -> Array:
	return e.G.get_or_add("moteurs", [])


static func enregistrer(e: EntrepriseBE, nom: String) -> Dictionary:
	var l := liste(e)
	nom = nom.strip_edges().left(40)
	if nom == "":
		nom = "Moteur %d" % (l.size() + 1)
	var s := {}
	for k: String in cles():
		s[k] = e.S[k]
	var E := e.moteur
	var m := {"name": nom, "sum": "%s %s l · %s ch" % [E.c.lab, OutilsBE.nombre(E.L, 1), OutilsBE.nombre(E.peakP)], "y": e.G.y, "s": s}
	for i in l.size():
		if l[i].name == nom:
			l[i] = m
			return m
	l.push_front(m)
	if l.size() > MAX:
		l.resize(MAX)
	return m


static func accessible(e: EntrepriseBE, m: Dictionary) -> bool:
	return EpoquesBE.accessible(m.s, e.epoque())


static func monter(e: EntrepriseBE, m: Dictionary) -> void:
	e.moteur_neuf()
	var def: Dictionary = OutilsBE.table("DEF")
	for k: String in cles():
		var v: Variant = (m.s as Dictionary).get(k)
		if v != null and (typeof(v) == typeof(def[k]) or ((v is int or v is float) and (def[k] is int or def[k] is float))):
			e.S[k] = v
	e.S.injSize = m.s.get("injSize", 0.0)
	e.S.ecuIdle = m.s.get("ecuIdle", 0.0)
	e.S.oilInt = 0.0
	e.calculer()


static func supprimer(e: EntrepriseBE, nom: String) -> void:
	e.G.moteurs = liste(e).filter(func(m: Dictionary) -> bool: return m.name != nom)
