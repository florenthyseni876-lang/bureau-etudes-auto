class_name PaieFondateur
extends RefCounted
## Ce que la marque verse à celui qui l'a fondée (règle voulue par le joueur : dans le web, il restait à 0 € en ville ; PARITE.md) :
## un salaire chaque semaine de ville, et une part du bénéfice à la clôture de chaque année de la marque. L'argent sort de sa trésorerie.
## Elle paie tant qu'elle vit, même s'il travaille aussi ailleurs ou garde ses garages. Jamais si cela la laissait sans de quoi payer
## un trimestre d'usine : la paie ne peut pas causer une faillite.
## État dans c.paie_marque : {an, benefice, net} de la dernière clôture, {refus: jour} si la dernière paie n'a pas pu être versée.

const SEMAINE := 4000.0                 ## € nets
const PART := 0.01                      ## du bénéfice de l'année
const PLAFOND := 150000.0               ## part brute au plus : 105 000 € nets
const PRELEVEMENT := 0.3


static func versee(car: Carriere) -> bool:
	return not car.marque.G.is_empty() and not bool(car.marque.G.over) and not Partie.invite


## Part brute et nette d'un bénéfice : [brut, net].
static func part(benefice: float) -> Array:
	var brut := clampf(benefice * PART, 0.0, PLAFOND)
	return [brut, ReglesAtelier.r2(brut * (1.0 - PRELEVEMENT))]


## Ce que la marque peut verser sans se mettre en danger : il lui reste de quoi payer un trimestre d'usine et d'intérêts.
static func disponible(e: EntrepriseBE) -> float:
	if int(e.G.negQ) > 0:
		return 0.0
	return maxf(0.0, float(e.G.cash) - EntrepriseBE.charges_usine(int(e.G.fac), e.date()) / 4.0 - float(e.G.debt) * 0.06 / 4.0)


static func _etat(car: Carriere) -> Dictionary:
	if not car.c.get("paie_marque") is Dictionary:
		car.c.paie_marque = {}
	return car.c.paie_marque


## Le salaire du jour `d` (tous les 7 jours, au prorata la première semaine), appelé par Carriere.nouveau_jour.
static func semaine(car: Carriere, d: int) -> void:
	if not versee(car):
		return
	var montant := ReglesCarriere.paie_semaine(d, SEMAINE, int(car.c.payFrom))
	if montant <= 0.0:
		return
	var s := _etat(car)
	var nom := str(car.marque.G.co)
	if disponible(car.marque) < montant:
		s.refus = d
		Interface.notifier("%s n'a pas de quoi vous payer cette semaine : sa trésorerie est trop basse." % nom, "attention")
		return
	s.erase("refus")
	car.marque.G.cash = float(car.marque.G.cash) - montant
	Partie.gagner(montant)
	Interface.notifier("Paie de fondateur : %s, versés par %s." % [Partie.euros(montant), nom], "bien")
	Partie.emettre("carriere:paie", {"montant": montant})


## Clôture de l'année `an` de la marque (EntrepriseBE.cloture).
static func cloture(car: Carriere, an: int, benefice: float) -> void:
	if not versee(car):
		return
	var e := car.marque
	var voulu: float = part(benefice)[0]
	var brut := minf(voulu, disponible(e))
	var net := ReglesAtelier.r2(brut * (1.0 - PRELEVEMENT))
	var s := _etat(car)
	s.merge({"an": an, "benefice": benefice, "net": net}, true)
	if voulu <= 0.0:
		return                            # année de perte : rien, et la page du siège le dit
	if net < 1.0:
		e.nouvelle_presse("Pas de part des bénéfices", "L'année %d est bénéficiaire, mais la trésorerie est trop basse pour vous verser votre part." % an, "warn")
		return
	e.G.cash = float(e.G.cash) - brut
	Partie.gagner(net)
	e.nouvelle_presse("Votre part des bénéfices de %d" % an, "%s sont arrivés sur votre compte personnel." % Partie.euros(net), "good")
	Interface.notifier("Votre part des bénéfices de %d : %s, sur votre compte personnel." % [an, Partie.euros(net)], "bien")


## Lignes [libellé, valeur] pour « Ma carrière » et le siège de la marque ; [] sans marque.
static func lignes(car: Carriere) -> Array:
	if not versee(car):
		return []
	var s := _etat(car)
	var l := [["Salaire", "%s par semaine en ville" % Partie.euros(SEMAINE)],
		["Prochaine paie", ("jour %d" % ReglesCarriere.prochaine_paie(Partie.jour)) + (" (la dernière n'a pas pu être versée)" if s.has("refus") else "")],
		["Part des bénéfices", "1 %% chaque année, au plus %s nets" % Partie.euros(PLAFOND * (1.0 - PRELEVEMENT))]]
	if s.has("an"):
		l.append(["Reçu pour %d" % int(s.an), Partie.euros(float(s.net)) + (" (année de perte)" if float(s.benefice) <= 0.0 else "")])
	l.append(["Votre argent", Partie.euros(Partie.argent)])
	return l
