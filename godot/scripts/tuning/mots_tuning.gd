class_name MotsTuning
extends RefCounted
## Mots du métier de la personnalisation, gardés et expliqués à l'affichage. Les données (donnees/tuning.json) viennent telles quelles du web
## et y sont comparées : on n'y touche pas.

const NOMS := {
	"ecu1": "Réglage du moteur, niveau 1 (stage 1)", "ecu2": "Réglage du moteur, niveau 2 (stage 2)", "ecu3": "Réglage du moteur, niveau 3 (stage 3)",
	"exh1": "Silencieux sport, ligne arrière (cat-back)", "inter": "Refroidisseur d’air du turbo (intercooler)",
	"tyr2": "Pneus presque lisses (semi-slicks)", "sp4": "Bec de canard (ducktail)", "ar2": "Kit large (widebody)",
}
const TEXTES := {
	"ecu1": "L’ordinateur du moteur est reprogrammé : un peu plus de puissance, et de couple dès les bas régimes.",
	"ecu2": "Reprogrammation poussée : demande une admission (l’entrée d’air) et un échappement sport.",
	"ecu3": "Reprogrammation de compétition : turbo ou compresseur, intercooler et embrayage renforcé obligatoires.",
	"exh2": "Les gaz sortent mieux (moins de contre-pression), son rauque en accélération.",
	"cmp": "Pour un moteur atmosphérique (sans turbo) : une pompe à air entraînée par le moteur, de la poussée dès les bas régimes.",
	"trbk": "Pour un moteur atmosphérique (sans turbo) : transforme le moteur. Stage 2 minimum.",
	"inter": "L’air du turbo arrive plus frais : moins de contraintes sur le moteur.",
	"clt1": "Transmet le couple supplémentaire sans patiner.",
	"clt2": "Garnitures en métal pour les gros couples : brutal à l’usage, bruyant au ralenti.",
	"fly": "Une masse tournante plus légère : le moteur monte plus vite en régime.",
	"lsd": "Empêche une roue de patiner seule : la puissance passe au sol, la voiture sort mieux des virages.",
	"tyr2": "Presque des pneus de course : adhérence énorme. Non homologués : interdits sur la route, amende possible.",
	"sus2": "Hauteur et dureté réglables à la clé : vous choisissez de −6 cm à +1 cm.",
	"arb1": "Moins de roulis : la voiture penche moins en virage et y entre plus précisément.",
	"arb2": "Moins de roulis (la voiture penche moins), à l’avant comme à l’arrière.",
	"ar2": "Ailes très larges. Impressionnant, mais pas homologué partout : amende possible.",
}


static func nom(p: Dictionary) -> String:
	return str(NOMS.get(p.id, p.nom))


static func texte(p: Dictionary) -> String:
	return str(TEXTES.get(p.id, p.txt))
