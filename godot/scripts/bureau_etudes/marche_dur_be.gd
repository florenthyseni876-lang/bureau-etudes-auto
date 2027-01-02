class_name MarcheDurBE
extends RefCounted
## La marque née de la carrière s'enrichit moins vite que dans le web (règle voulue par le joueur ; PARITE.md). Trois effets :
## ses concurrents réagissent quand elle grossit, les modèles de tout le marché vieillissent plus vite, et ses coûts montent avec sa taille.
## Jamais dans le mode Constructeur à part : parti de 1900, 1920 ou 1950, un joueur moyen y ferait faillite (tests/reglages_marque.gd).
## État dans G.dur : {t0: trimestre absolu du début, neuve} ; absent : règles du web. Une marque d'avant cette règle la reçoit peu à peu.

const SEUIL := 0.004                    ## part du marché mondial où les concurrents commencent à réagir (une marque énorme en fait 2 %)
const REACTION := 0.5
const NEUF := 2.0                       ## ans : jusque-là, un modèle vieillit comme dans le web
const VIEILLIR := 2.0
const SURSIS := 12                      ## trimestres avant les coûts en plus ; durée de la montée pour une marque d'avant
const CHARGES := 2.5                    ## charges fixes des usines jusqu'à PETITE
const PETITE := 3
const FRAIS := 0.05                     ## du chiffre d'affaires : siège, ventes, service après-vente


static func commencer(e: EntrepriseBE, neuve: bool) -> void:
	if not e.G.is_empty() and not e.G.get("dur") is Dictionary:
		e.G.dur = {"t0": e.trimestre_absolu(), "neuve": neuve}


## Force de la réaction et du vieillissement, de 0 à 1.
static func force(e: EntrepriseBE) -> float:
	var d: Variant = e.G.get("dur")
	if not d is Dictionary:
		return 0.0
	return 1.0 if d.neuve else clampf((e.trimestre_absolu() - int(d.t0)) / float(SURSIS), 0.0, 1.0)


## Force des coûts en plus, de 0 à 1 : rien pendant trois ans pour une marque neuve.
static func force_couts(e: EntrepriseBE) -> float:
	var d: Variant = e.G.get("dur")
	if not d is Dictionary:
		return 0.0
	var t := e.trimestre_absolu() - int(d.t0)
	return (1.0 if t >= SURSIS else 0.0) if d.neuve else clampf(t / float(SURSIS), 0.0, 1.0)


## Âge d'un modèle aux yeux des clients.
static func age(e: EntrepriseBE, a: float) -> float:
	var f := force(e)
	return a if f <= 0.0 or a <= NEUF else NEUF + (a - NEUF) * (1.0 + (VIEILLIR - 1.0) * f)


## Ce qu'il reste de la demande quand la marque pèse `part` du marché mondial.
static func reste(e: EntrepriseBE, part: float) -> float:
	return 1.0 / (1.0 + REACTION * force(e) * maxf(0.0, part - SEUIL) / SEUIL)


static func demande(e: EntrepriseBE, out: Array, y: float) -> Array:
	if force(e) <= 0.0:
		return out
	var total := 0.0
	for x: Dictionary in out:
		total += float(x.tot)
	var k := reste(e, total / EntrepriseBE.volume(y))
	if out.size() > 0 and k < 1.0:
		for x: Dictionary in out:
			x.tot = float(x.tot) * k
			for s: String in x.seg:
				x.seg[s] = float(x.seg[s]) * k
	return out


static func charges(e: EntrepriseBE, l: int, y: float) -> float:
	return EntrepriseBE.charges_usine(l, y) * (1.0 + (CHARGES - 1.0) * force_couts(e) if l >= 1 and l <= PETITE else 1.0)


static func frais(e: EntrepriseBE, ventes: float) -> float:
	return ventes * FRAIS * force_couts(e)


## Prévient le joueur : coûts qui commencent, concurrents qui réagissent. Une fois chacun.
static func prevenir(e: EntrepriseBE) -> void:
	var d: Variant = e.G.get("dur")
	if not d is Dictionary:
		return
	var t := e.trimestre_absolu() - int(d.t0)
	if not d.has("dit_couts") and (t >= SURSIS - 4 if d.neuve else t >= 1):
		d.dit_couts = 1
		e.nouvelle_presse("Votre marque grandit, ses frais aussi", ("Dans un an" if d.neuve else "Peu à peu, sur trois ans") + ", le siège, les ventes et le service après-vente coûteront %d %% de votre chiffre d'affaires, et les charges fixes d'une usine de taille petite ou moyenne monteront. Gardez une gamme récente : les modèles de plus de deux ans se démodent vite." % int(FRAIS * 100.0), "warn")
	var q: Dictionary = e.G.get("lastQ", {})
	if not d.has("dit_part") and not q.is_empty() and float(q.units) * 4.0 > EntrepriseBE.volume(e.date()) * SEUIL:
		d.dit_part = 1
		e.nouvelle_presse("Vos concurrents réagissent", "Votre marque pèse lourd sur le marché : les autres constructeurs baissent leurs prix et soignent leurs modèles. Plus vous grossissez, plus chaque client est dur à gagner.", "warn")
