class_name GarageStyles
extends RefCounted
## Style de chaque garage (js/45c : ST) : façade, sol, lambris, liseré, plafond, couleur des ponts, enseigne.
## Matières de façade : celles de Batiments (ENDUIT, BRIQUE, PIERRE). Sols : "beton", "epoxy", "carrelage".

const STYLES := {
	"garage1": {"mur": 0, "teinte": 0xa9b2ba, "acrotere": 0x6a727a, "sol": "beton", "teinte_sol": 0xa8a8a8, "lambris": 0x56697c, "haut": 0xdcd8ca, "lisere": 0xe86a1c,
		"plafond": 0xcfcfc8, "pont": 0x4f5c68, "servante": 0x7a1a14, "vitree": false, "carrelage": true, "desordre": true,
		"enseigne": {"fond": 0xe86a1c, "encre": 0xffffff, "t1": "GARAGE DU COIN", "t2": "Entretien · Réparation · Pneus", "w": 9.0, "h": 1.7}},
	"garage2": {"mur": 0, "teinte": 0xf4f6f8, "acrotere": 0x2a5db0, "sol": "epoxy", "teinte_sol": 0xe4e8ee, "lambris": 0xf2f4f6, "haut": 0xf6f8fa, "lisere": 0x2a5db0,
		"plafond": 0xf2f4f6, "pont": 0x2a5db0, "servante": 0x2a3f70, "vitree": true, "exposition": 2,
		"enseigne": {"fond": 0x2a5db0, "encre": 0xffffff, "t1": "VENTOUX", "t2": "AUTOMOBILES", "w": 11.0, "h": 2.0}},
	"garage3": {"mur": 2, "teinte": 0xffffff, "acrotere": 0x2a2a30, "sol": "carrelage", "teinte_sol": 0xdcd6c8, "lambris": 0x7a5a46, "haut": 0xf2ead8, "lisere": 0xc8a050,
		"plafond": 0xf6f0e2, "pont": 0x1c1c22, "servante": 0x1c1c22, "vitree": false, "exposition": 2, "luxe": true,
		"enseigne": {"fond": 0x15151b, "encre": 0xe6c46a, "t1": "MAISON AURÈLE", "t2": "AUTOMOBILES DE PRESTIGE", "w": 10.0, "h": 2.0}},
	"garage4": {"mur": 1, "teinte": 0xb87870, "acrotere": 0x2a2a2a, "sol": "epoxy", "teinte_sol": 0x5e5e66, "lambris": 0x232326, "haut": 0x4a4a50, "lisere": 0xc01818,
		"plafond": 0x6a6a70, "pont": 0xc01818, "servante": 0xc01818, "vitree": false, "exposition": 1, "course": true,
		"enseigne": {"fond": 0xc01818, "encre": 0xffffff, "t1": "SCUDERIA BRIVIO", "t2": "CORSE · COMPETIZIONE", "w": 10.0, "h": 2.0}},
	"tune1": {"mur": 1, "teinte": 0x8a8c94, "acrotere": 0x1a1c20, "sol": "epoxy", "teinte_sol": 0x4a4c52, "lambris": 0x202226, "haut": 0x3a3d44, "lisere": 0xe8a020,
		"plafond": 0x5a5c62, "pont": 0xe8a020, "servante": 0x2a2c30, "vitree": false, "desordre": true,
		"enseigne": {"fond": 0x15161a, "encre": 0xe8a020, "t1": "PRÉPA VALLON", "t2": "Sport · Rallye · Banc de puissance", "w": 10.0, "h": 2.0}},
	"tune2": {"mur": 0, "teinte": 0xf2eef8, "acrotere": 0x4a2a70, "sol": "epoxy", "teinte_sol": 0xe6e4ee, "lambris": 0xf4f2f8, "haut": 0xf8f6fc, "lisere": 0x8a2ad0,
		"plafond": 0xf6f4fa, "pont": 0x8a2ad0, "servante": 0x6a4a98, "vitree": true,
		"enseigne": {"fond": 0x4a2a70, "encre": 0xffffff, "t1": "ATELIER ÉCLAT", "t2": "Peinture · Jantes · Carrosserie", "w": 10.5, "h": 2.0}},
	"garage5": {"mur": 0, "teinte": 0xbcc8bc, "acrotere": 0x3a5a40, "sol": "beton", "teinte_sol": 0xa0a29c, "lambris": 0x3f6a4a, "haut": 0xe4e4d8, "lisere": 0x2f8a4a,
		"plafond": 0xd4d4cc, "pont": 0x3a6a4a, "servante": 0x7a1a14, "vitree": false, "desordre": true,
		"enseigne": {"fond": 0x2f8a4a, "encre": 0xffffff, "t1": "ATELIER RUE BASSE", "t2": "Entretien · Réparation", "w": 9.0, "h": 1.7}},
	"garage6": {"mur": 0, "teinte": 0xe4dccc, "acrotere": 0x6a4a2a, "sol": "epoxy", "teinte_sol": 0xd0ccc0, "lambris": 0xc8a070, "haut": 0xf0ebe0, "lisere": 0xd8841a,
		"plafond": 0xf0eee6, "pont": 0xd8841a, "servante": 0x7a1a14, "vitree": false,
		"enseigne": {"fond": 0xd8841a, "encre": 0xffffff, "t1": "GARAGE DELMAS", "t2": "& FILS · MÉCANIQUE GÉNÉRALE", "w": 10.0, "h": 1.9}},
	"garage7": {"mur": 0, "teinte": 0xeceff2, "acrotere": 0x1a6a9a, "sol": "epoxy", "teinte_sol": 0xe0e4ea, "lambris": 0xf0f4f8, "haut": 0xf6f8fa, "lisere": 0x1a6a9a,
		"plafond": 0xf2f4f6, "pont": 0x1a6a9a, "servante": 0x2a4a70, "vitree": true,
		"enseigne": {"fond": 0x1a6a9a, "encre": 0xffffff, "t1": "GRAND GARAGE", "t2": "DE L'ESPLANADE", "w": 12.0, "h": 2.1}},
	"garage8": {"mur": 0, "teinte": 0xdcd8c8, "acrotere": 0x3a5a40, "sol": "beton", "teinte_sol": 0xa0a29c, "lambris": 0x3f6a4a, "haut": 0xe4e4d8, "lisere": 0x2f8a4a,
		"plafond": 0xd4d4cc, "pont": 0x3a6a4a, "servante": 0x7a1a14, "vitree": false, "desordre": true,
		"enseigne": {"fond": 0x2f8a4a, "encre": 0xffffff, "t1": "GARAGE DES PINS", "t2": "Entretien · Pneus · Vidange", "w": 9.0, "h": 1.7}},
	"garage9": {"mur": 0, "teinte": 0xdfdfd8, "acrotere": 0x1a6a9a, "sol": "epoxy", "teinte_sol": 0xd0ccc0, "lambris": 0xc8c8c0, "haut": 0xf0efe8, "lisere": 0x1a6a9a,
		"plafond": 0xf0eee6, "pont": 0x1a6a9a, "servante": 0x2a4a70, "vitree": false,
		"enseigne": {"fond": 0x1a6a9a, "encre": 0xffffff, "t1": "GARAGE DU PORT", "t2": "Poids lourds · Utilitaires", "w": 10.0, "h": 1.9}},
	"garage10": {"mur": 0, "teinte": 0xdcd0b8, "acrotere": 0x6a3a2a, "sol": "beton", "teinte_sol": 0xa0a29c, "lambris": 0x6a4a3a, "haut": 0xe8dcc4, "lisere": 0xb03a2a,
		"plafond": 0xd4d4cc, "pont": 0x8a3a2a, "servante": 0x7a1a14, "vitree": false, "desordre": true,
		"enseigne": {"fond": 0xb03a2a, "encre": 0xffffff, "t1": "GARAGE DE VALCOMBE", "t2": "Mécanique · Agricole · Auto", "w": 9.5, "h": 1.8}},
	"garage11": {"mur": 2, "teinte": 0xf0ece2, "acrotere": 0x2a3a4a, "sol": "epoxy", "teinte_sol": 0xd0ccc0, "lambris": 0xc8c8c0, "haut": 0xf0efe8, "lisere": 0x2a6a9a,
		"plafond": 0xf0eee6, "pont": 0x2a6a9a, "servante": 0x2a4a70, "vitree": false, "desordre": true,
		"enseigne": {"fond": 0x2a6a9a, "encre": 0xffffff, "t1": "GARAGE DU COL", "t2": "Montagne · 4x4 · Pneus neige", "w": 9.0, "h": 1.8}},
}


## Style d'un garage (un style neutre pour un garage inconnu, p. ex. ajouté par une région).
static func de(id: String) -> Dictionary:
	return STYLES.get(id, STYLES.garage5)


static func c(style: Dictionary, cle: String) -> Color:
	return Monde.couleur(int(style[cle]))
