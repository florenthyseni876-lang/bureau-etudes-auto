// Façades des immeubles : enduit, brique, pierre, bureaux vitrés ou béton industriel ; fenêtres, appuis, volets,
// vitrines et bandeaux dessinés en procédural. Tous les immeubles d'un quartier partagent ce matériau et un maillage.
//   COLOR.rgb = teinte du mur ; COLOR.a = hauteur du bâtiment / 100 (les fenêtres s'arrêtent sous la corniche) ;
//   UV  = (abscisse le long de la façade depuis la première fenêtre, hauteur depuis le haut de la face) en mètres ;
//   UV2 = (style × 10 + option + 100 × type de fenêtres + 1000 × pas des fenêtres en décimètres, longueur utile des rangées) ;
//   styles : 0 enduit, 1 brique, 2 pierre, 3 bureaux (bandeaux vitrés), 4 béton (usines), 5 uni (socle, corniches ; option 1 :
//   lumineux la nuit), 6 vitrine de commerce (Devantures : UV en mètres depuis le bas à gauche, UV2 = (60 + 1 pour un café + genre × 100 +
//   graine × 10000, largeur)), 7 nom de commerce (UV dans la planche des noms, COLOR = encre, UV2.y = couleur du bandeau) ; option 1 des murs : rez-de-chaussée commerçant.
shader_type spatial;

#include "res://scripts/monde/salissures.gdshaderinc"

uniform bool usure = true;        // qualité Basse : sans

uniform float nuit : hint_range(0.0, 1.0) = 0.0;   // 0 = plein jour, 1 = nuit noire (fenêtres allumées)

uniform float heure = 21.0;       // 0..24 : qui est encore levé, quels commerces sont ouverts

uniform sampler2D noms : filter_linear_mipmap_anisotropic, repeat_disable;    // Devantures.planche

varying vec3 pos_monde;
varying vec3 normale_monde;
varying vec4 donnees;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	donnees = vec4(UV, UV2);
}

// Part des logements éclairés : la soirée, puis on se couche ; quelques lève-tôt.
float logements_eclaires(float h) {
	if (h < 5.0) {
		return mix(0.12, 0.04, smoothstep(0.0, 2.0, h));
	}
	if (h < 12.0) {
		return mix(0.04, 0.42, smoothstep(5.0, 7.5, h));
	}
	return mix(0.62, 0.12, smoothstep(21.0, 24.0, h));
}

// Bureaux : on part entre 18 h et 20 h 30, le ménage ensuite, presque rien la nuit.
float bureaux_eclaires(float h) {
	return h > 12.0 ? mix(mix(0.62, 0.16, smoothstep(18.0, 20.5, h)), 0.04, smoothstep(21.5, 23.0, h)) : mix(0.04, 0.5, smoothstep(6.0, 8.5, h));
}

// Un commerce ferme entre 19 h 20 et 20 h, un café entre 22 h 30 et 23 h ; ouverture vers 8 h (7 h pour un café).
bool commerce_ouvert(float h, bool cafe, float tirage) {
	return cafe ? h > 6.7 + 0.5 * tirage && h < 22.5 + 0.5 * tirage : h > 7.7 + 0.7 * tirage && h < 19.33 + 0.66 * tirage;
}

// Teinte d'un article : la couleur du magasin, du blanc cassé, du bois ou du sombre (jamais l'arc-en-ciel).
vec3 article(float id, vec3 accent) {
	return id < 0.4 ? accent * (0.7 + id) : (id < 0.65 ? vec3(0.78, 0.74, 0.64) : (id < 0.85 ? vec3(0.4, 0.24, 0.12) : vec3(0.12, 0.13, 0.16)));
}

// Pièce peinte derrière une vitre : on suit le regard jusqu'au mur, au sol ou au plafond d'une boîte (aucun maillage).
// o : point de la vitre (abscisse, hauteur) ; d : regard dans le repère de la façade (z > 0 vers l'intérieur).
vec3 boutique_interieure(vec2 o, vec3 d, float largeur, float genre, float graine, bool cafe) {
	const float PROF = 4.0;
	const float HAUT = 3.0;
	// couleur dominante du magasin (murs, meubles) et des articles : une famille de teintes par genre de commerce
	vec3 accent = 0.45 + 0.4 * cos(vec3(0.0, 2.1, 4.2) + genre * 2.4);
	if (cafe) {
		accent = vec3(0.6, 0.27, 0.1);       // cafés et restaurants : bois et cuivre
	}
	vec3 mur = mix(vec3(0.62, 0.52, 0.38), accent, 0.35) * (hash(vec2(genre, 1.0)) < 0.4 ? 0.6 : 1.0);
	d.z = max(d.z, 0.02);
	// présentoir près de la vitre : objets de couleur sur une tablette
	float tp = 0.55 / d.z;
	vec2 pp = o + d.xy * tp;
	if (pp.x > 0.15 && pp.x < largeur - 0.15) {
		float haut_objet = 0.62 + 0.55 * hash(vec2(floor(pp.x / 0.34), genre * 7.0 + graine));
		float m = abs(fract(pp.x / 0.34) - 0.5);
		if (pp.y < 0.6) {
			return mur * 0.35;
		}
		if (pp.y < haut_objet && m < 0.36 && hash(vec2(floor(pp.x / 0.34), graine + 4.0)) > 0.25) {
			vec3 objet = article(hash(vec2(floor(pp.x / 0.34), 2.0 + graine)), accent);
			return objet * (0.55 + 1.2 * (0.36 - m)) * (pp.y > haut_objet - 0.06 ? 0.6 : 1.0);
		}
	}
	// comptoir ou tables, à mi-profondeur
	float tc = 2.1 / d.z;
	vec2 pc = o + d.xy * tc;
	if (pc.y < 1.02 && pc.x > largeur * 0.3 && pc.x < largeur * 0.82) {
		return pc.y > 0.96 ? vec3(0.7, 0.66, 0.58) : mur * vec3(0.5, 0.38, 0.28);
	}
	float tz = PROF / d.z;
	float ty = d.y > 0.0 ? (HAUT - o.y) / d.y : (d.y < 0.0 ? -o.y / d.y : 1e4);
	float tx = d.x > 0.0 ? (largeur - o.x) / d.x : (d.x < 0.0 ? -o.x / d.x : 1e4);
	if (tz < ty && tz < tx) {
		// fond : rayonnages garnis
		vec2 p = o + d.xy * tz;
		vec2 c = vec2(p.x / 0.28, p.y / 0.46);
		vec2 f = fract(c);
		if (p.y > 0.45 && p.y < 2.3) {
			if (f.y < 0.09) {
				return vec3(0.4, 0.3, 0.2);
			}
			float id = hash(floor(c) + genre * 3.0 + graine);
			if (f.y < 0.35 + 0.5 * id && f.x > 0.1 && f.x < 0.9) {
				return mix(mur, article(fract(id * 7.0), accent), 0.85) * 0.8;
			}
			return mur * 0.4;
		}
		return mur * (0.45 + 0.4 * p.y / HAUT);
	}
	if (ty < tx) {
		vec3 p = vec3(o, 0.0) + d * ty;
		if (d.y > 0.0) {
			// plafond : rampes lumineuses
			return abs(fract(p.x / 1.8) - 0.5) < 0.07 && p.z > 0.6 ? vec3(2.2, 2.0, 1.7) : vec3(0.72, 0.7, 0.66);
		}
		vec2 q = floor(p.xz / 0.4);
		return mix(vec3(0.42, 0.36, 0.3), vec3(0.5, 0.45, 0.38), mod(q.x + q.y, 2.0));
	}
	return mur * (0.35 + 0.4 * (o.y + d.y * tx) / HAUT);
}

// Part d'un pixel couverte par les joints d'un mur : rainures de largeur w (0..1) au début de chaque case, vues par une fenêtre
// large de l cases. Au-delà d'une case par pixel, c'est la moyenne : ni moirage ni scintillement, même en rasant.
float joints(float x, float w, float l) {
	float a = x - l * 0.5;
	float b = x + l * 0.5;
	float part = (floor(b) * w + min(fract(b), w) - floor(a) * w - min(fract(a), w)) / max(l, 0.0001);
	return mix(part, w, smoothstep(0.6, 1.0, l));
}

// Part d'un pixel (large de l) couverte par une barre de demi-largeur w, à x de son milieu : plus fine qu'un pixel, elle pâlit au lieu de
// clignoter d'une image à l'autre.
float barre(float x, float w, float l) {
	return clamp(min(x + l * 0.5, w) - max(x - l * 0.5, -w), 0.0, l) / max(l, 0.00001);
}

// matière du mur (sans les ouvertures) : brique, pierre, enduit, béton
vec3 matiere(int style, vec3 teinte, float s, float h, inout float rugosite) {
	float grain = bruit(vec2(s, h) * 9.0) * 0.5 + bruit(vec2(s, h) * 31.0) * 0.5;
	if (style == 1) {
		// briques de 25 × 6,5 cm, joints clairs, rangs décalés
		float rang = floor(h / 0.075);
		vec2 b = vec2(s / 0.25 + 0.5 * mod(rang, 2.0), h / 0.075);
		vec2 lisse = fwidth(vec2(s / 0.25, h / 0.075));
		float id = mix(hash(floor(b)), 0.5, smoothstep(0.2, 0.7, max(lisse.x, lisse.y)));      // de loin, toutes de la teinte moyenne
		vec3 brique = vec3(0.45, 0.17, 0.11) * (0.82 + 0.3 * id) * teinte;
		rugosite = 0.9;
		float debout = mix(joints(b.x, 0.06, lisse.x), 0.06, smoothstep(0.2, 0.6, lisse.y));   // les rangs décalés se mêlent
		float joint = 1.0 - (1.0 - debout) * (1.0 - joints(b.y, 0.14, lisse.y));
		return mix(brique * (0.9 + 0.1 * grain), vec3(0.52, 0.49, 0.44) * teinte, joint);
	} else if (style == 2) {
		// pierre de taille : assises de 45 cm, blocs de 0,9 à 1,4 m
		float rang = floor(h / 0.45);
		float l = 0.9 + 0.5 * hash(vec2(rang, 3.0));
		vec2 b = vec2(s / l + 0.37 * rang, h / 0.45);
		vec2 f = fract(b);
		float id = hash(floor(b));
		rugosite = 0.85;
		vec3 pierre = vec3(0.72, 0.66, 0.55) * (0.9 + 0.12 * id) * teinte * (0.93 + 0.07 * grain);
		float lisse = max(fwidth(s) / l, fwidth(h) / 0.45);
		return (f.x < 0.015 || f.y < 0.035) ? pierre * mix(0.78, 0.97, smoothstep(0.03, 0.15, lisse)) : pierre;
	} else if (style == 4) {
		// béton banché : panneaux de 2,5 m et trous de banche
		vec2 f = fract(vec2(s / 2.5, h / 1.25));
		rugosite = 0.92;
		vec3 beton = teinte * (0.82 + 0.1 * grain + 0.06 * bruit(vec2(s, h) * 0.7));
		return (f.x < 0.008 || f.y < 0.012) ? beton * 0.8 : beton;
	}
	// enduit : légères salissures en bas et sous les appuis
	rugosite = 0.94;
	float sale = smoothstep(1.2, 0.0, h) * 0.12;
	return teinte * (0.9 + 0.08 * grain - sale);
}

void fragment() {
	vec3 teinte = COLOR.rgb;
	vec2 uv_dx = dFdx(donnees.xy);      // hors des branches : ailleurs, les écarts entre pixels ne sont pas définis
	vec2 uv_dy = dFdy(donnees.xy);
	// hauteur arrondie au décimètre : l'interpolation des sommets laisse de minuscules écarts que le hachage
	// amplifierait en « neige » de pixels (fenêtres qui scintillent)
	float hauteur = floor(COLOR.a * 1000.0 + 0.5) / 10.0;
	float code = floor(donnees.z + 0.5);
	int style = int(floor(mod(code, 100.0) / 10.0));
	int type_fenetre = int(floor(mod(code, 1000.0) / 100.0));
	float pas = floor(code / 1000.0) / 10.0;
	bool boutique = mod(code, 10.0) > 0.5;
	float utile = abs(donnees.w);            // négative : mur sans porte d'entrée
	float s = donnees.x;
	float h = pos_monde.y;
	bool cote = abs(normale_monde.y) < 0.5;
	vec2 taille_pixel = fwidth(vec2(s, h));
	float pixel = max(taille_pixel.x, taille_pixel.y);
	bool mur = false;
	bool aveugle = false;          // pas une fenêtre sur toute la face
	vec3 albedo = teinte;
	float rugosite = 0.92;
	float metal = 0.0;
	vec3 emission = vec3(0.0);
	// identifiant du bâtiment : teinte arrondie au 1/255 (l'interpolation des sommets laisse de minuscules écarts)
	vec3 t8 = floor(teinte * 255.0 + 0.5);
	float id_bat = hash(vec2(hauteur * 10.0 + t8.b, t8.r * 3.0 + t8.g * 0.37));
	if (!cote) {
		// toit-terrasse : gravier sombre (le dessous des corniches reste uni)
		albedo = normale_monde.y > 0.0 ? vec3(0.25, 0.25, 0.27) + 0.05 * hash(floor(pos_monde.xz * 4.0)) : teinte * 0.7;
		rugosite = 0.96;
	} else if (style == 5) {
		albedo = teinte * (0.92 + 0.08 * bruit(pos_monde.xz * 3.0 + h * 5.0));
		rugosite = 0.88;
		if (boutique) {
			emission = teinte * 1.2 * nuit;
		}
	} else if (style == 7) {
		float encre = textureGrad(noms, donnees.xy, uv_dx, uv_dy).r;
		// de près, un pixel de la planche couvre plusieurs pixels de l'écran : bord redressé, lettres nettes
		float finesse = clamp(max(length(uv_dx * vec2(textureSize(noms, 0))), length(uv_dy * vec2(textureSize(noms, 0)))), 0.05, 1.0);
		encre = clamp((encre - 0.5) / finesse + 0.5, 0.0, 1.0);
		float f = floor(donnees.w + 0.5);
		vec3 fond = vec3(floor(f / 65536.0), mod(floor(f / 256.0), 256.0), mod(f, 256.0)) / 255.0;
		albedo = mix(fond, teinte, encre) * (0.92 + 0.08 * bruit(pos_monde.xz * 3.0 + h * 5.0));
		rugosite = 0.88;
		emission = teinte * encre * 1.2 * nuit * ((heure > 23.0 || heure < 6.5) ? 0.12 : 1.0);      // enseignes coupées à 23 h
	} else if (style == 6) {
		// commerce : menuiserie peinte, porte vitrée, vitrine et intérieur vu à travers
		float graine = floor(code / 10000.0);
		float genre = floor(mod(code, 10000.0) / 100.0);
		float l = donnees.w;
		vec2 v = donnees.xy;
		float place = mod(graine, 3.0);
		float x_porte = place < 0.5 ? 0.75 : (place < 1.5 ? l - 0.75 : l * 0.5);
		float dp = abs(v.x - x_porte);
		bool porte = dp < 0.55 && v.y < 2.3;
		bool cadre = v.y > 2.86 || v.x < 0.07 || v.x > l - 0.07 || (dp > 0.5 && dp < 0.58 && v.y < 2.34) || abs(v.y - 2.32) < 0.035;
		if (porte) {
			cadre = cadre || dp > 0.46 || v.y < 0.16 || (abs(v.y - 1.05) < 0.03 && dp < 0.4 && mod(graine, 2.0) < 0.5);
		} else {
			float montant = l > 5.0 ? 1.7 : 1.35;
			cadre = cadre || v.y < 0.5 || (v.y < 2.3 && abs(fract((v.x - x_porte) / montant) - 0.5) > 0.5 - 0.022);
		}
		if (cadre) {
			albedo = teinte * (0.9 + 0.1 * bruit(v * 6.0));
			// panneaux moulurés du soubassement
			if (!porte && v.y < 0.44 && v.y > 0.1 && abs(fract(v.x / 0.9) - 0.5) < 0.42) {
				albedo *= 0.8;
			}
			rugosite = 0.45;
		} else {
			vec3 n = normalize(normale_monde);
			vec3 droite = vec3(n.z, 0.0, -n.x);
			vec3 vue = normalize(pos_monde - CAMERA_POSITION_WORLD);
			vec3 dedans = boutique_interieure(v, vec3(dot(vue, droite), vue.y, -dot(vue, n)), l, genre, graine, boutique);
			float tirage = hash(vec2(genre, graine));
			bool ouvert = commerce_ouvert(heure, boutique, tirage);
			if (!ouvert && !boutique && hash(vec2(graine + 3.0, genre)) < 0.55) {
				// rideau métallique baissé : lames de 11 cm, barre de seuil
				float lame = fract(v.y / 0.11);
				float net = 1.0 - smoothstep(0.15, 0.6, pixel / 0.11);
				albedo = mix(vec3(0.34, 0.35, 0.36), teinte * 0.6 + 0.1, 0.25) * mix(0.87, 0.72 + 0.3 * smoothstep(0.0, 0.5, lame) - 0.3 * step(0.9, lame), net);
				rugosite = 0.5;
				metal = 0.3;
			} else {
				// fermé : la vitrine reste éclairée doucement jusqu'à 23 h, puis une veilleuse
				albedo = dedans * 0.12;
				emission = dedans * mix(vec3(0.26), vec3(1.0, 0.84, 0.62) * 0.9, nuit) * (ouvert ? 1.0 : mix(0.45, heure > 12.0 && heure < 23.0 ? 0.3 : 0.07, nuit));
				rugosite = 0.05;
				metal = 0.12;
			}
		}
	} else if (h > hauteur - 0.5 || h < 0.55) {
		// corniche et socle
		albedo = matiere(style == 1 ? 0 : style, teinte * (h < 0.55 ? 0.62 : 0.9), s, h, rugosite);
		mur = h < 0.55;
	} else if (style == 3) {
		// bureaux : bandeaux vitrés continus et allèges
		float etage = floor((h - 0.55) / 3.1);
		float y = fract((h - 0.55) / 3.1);
		bool vitre = y > 0.28 && y < 0.92;
		float meneau = fract(s / 1.55);
		float id = hash(vec2(floor(s / 3.1), etage + hauteur));
		if (vitre && meneau > 0.04) {
			albedo = vec3(0.10, 0.16, 0.22);
			rugosite = 0.05;
			metal = 0.75;
			emission = mix(vec3(0.85, 0.92, 1.0), vec3(1.0, 0.9, 0.74), step(0.7, hash(vec2(id, 4.0)))) * (0.4 + 0.3 * hash(vec2(id, 7.0))) * nuit * step(1.0 - bureaux_eclaires(heure), id);
		} else if (vitre) {
			albedo = vec3(0.55, 0.58, 0.6);
			metal = 0.6;
			rugosite = 0.35;
		} else {
			albedo = matiere(0, teinte, s, h, rugosite);
		}
	} else {
		float rdc = boutique ? 3.9 : 3.1;
		bool dans = s > 0.25 && s < utile - 0.25;
		if (h < rdc && boutique) {
			// rez-de-chaussée commerçant : le mur nu, la devanture est posée devant (Devantures)
			albedo = matiere(style, teinte * 0.92, s, h, rugosite);
		} else {
			// étages : fenêtres régulières, appuis, linteaux, volets
			float etage_h = 3.1;
			float y0 = boutique ? 3.9 : 0.0;
			vec2 cellule = vec2(s / pas, (h - y0) / etage_h);
			vec2 f = fract(cellule);
			// Batiments.FENETRES : demi-largeur relative, bas et haut de l'ouverture
			vec3 forme = type_fenetre == 1 ? vec3(0.19, 0.1, 0.8) : (type_fenetre == 2 ? vec3(0.34, 0.36, 0.8) : (type_fenetre == 3 ? vec3(0.2, 0.28, 0.82) : vec3(0.24, 0.3, 0.8)));
			float lf = style == 4 ? 0.36 : forme.x;    // largeur relative de la fenêtre (moitié)
			float yb = forme.y;
			float yh = forme.z;
			// pas de fenêtre là où il n'en resterait qu'un bout sous la corniche : ni vitre, ni appui
			dans = dans && (floor(cellule.y) + yb) * etage_h + y0 < hauteur - 1.6;
			aveugle = !boutique && yb * etage_h >= hauteur - 1.6;
			bool fenetre = dans && abs(f.x - 0.5) < lf && f.y > yb && f.y < yh && h < hauteur - 0.7;
			bool appui = dans && abs(f.x - 0.5) < lf + 0.05 && f.y > yb - 0.04 && f.y < yb && h < hauteur - 0.7;
			bool linteau = dans && abs(f.x - 0.5) < lf + 0.03 && f.y > yh && f.y < yh + 0.04 && h < hauteur - 0.7 && style != 1;
			bool volet = dans && style != 4 && type_fenetre != 2 && abs(abs(f.x - 0.5) - lf - 0.06) < 0.055 && f.y > yb && f.y < yh && h < hauteur - 0.7;
			float id = hash(floor(cellule) + vec2(hauteur * 7.0, id_bat * 13.0));
			// porte d'entrée au milieu du rez-de-chaussée (immeubles sans vitrine)
			bool porte = !boutique && donnees.w > 0.0 && h < 2.4 && abs(s - utile * 0.5) < 0.6 && style != 4;
			if (porte) {
				albedo = mix(vec3(0.28, 0.18, 0.12), vec3(0.15, 0.22, 0.32), step(0.5, id_bat));
				rugosite = 0.5;
			} else if (fenetre) {
				float traverse = type_fenetre == 0 ? 0.6 : (type_fenetre == 2 ? -1.0 : yb + (yh - yb) * 0.72);
				vec2 lp = taille_pixel / vec2(pas, etage_h);
				float fx = abs(f.x - 0.5);
				float croisee = 1.0 - (1.0 - barre(fx, 0.036 / pas, lp.x)) * (1.0 - barre(f.y - traverse, 0.012, lp.y))
					* (1.0 - barre(fx - lf + 0.025 / pas, 0.025 / pas, lp.x)) * (1.0 - barre(f.y - yb - 0.008, 0.008, lp.y)) * (1.0 - barre(f.y - yh + 0.008, 0.008, lp.y));      // et le dormant
				vec3 bois = type_fenetre == 2 ? vec3(0.12, 0.13, 0.14) : (hash(vec2(id_bat, 9.0)) < 0.25 ? vec3(0.3, 0.2, 0.13) : vec3(0.85, 0.85, 0.82));
				vec3 fond = vec3(0.07, 0.09, 0.12) + 0.05 * hash(floor(cellule) * 3.1);
				// voilages : ouverts, tirés d'un côté ou baissés selon le logement
				float rideau = hash(floor(cellule) * 1.7 + id_bat * 5.0);
				float bord = (abs(f.x - 0.5)) / lf;
				if (rideau > 0.72 || (rideau > 0.4 && bord > 0.55 + 0.2 * rideau) || (rideau < 0.12 && f.y > yb + (yh - yb) * (0.35 + 3.0 * rideau))) {
					fond = mix(vec3(0.42, 0.41, 0.38), vec3(0.4, 0.34, 0.27), hash(floor(cellule) + 8.0)) * (0.82 + 0.18 * sin(f.x * pas * 42.0));
				}
				albedo = mix(fond, bois, croisee);
				rugosite = mix(0.05, 0.6, croisee);
				metal = mix(fond.r > 0.2 ? 0.25 : 0.7, 0.0, croisee);
				{
					// chacun sa lampe et son heure : on allume l'un après l'autre à la tombée du jour, on éteint l'un après l'autre
					float lampe = hash(floor(cellule) * 2.3 + id_bat * 17.0);
					float allume = step(1.0 - logements_eclaires(heure), id) * smoothstep(0.55 * lampe, 0.55 * lampe + 0.15, nuit);
					vec3 ton = lampe > 0.94 ? vec3(0.26, 0.38, 0.62) : mix(vec3(1.0, 0.62, 0.3), vec3(1.0, 0.84, 0.62), fract(lampe * 7.0));      // un téléviseur de temps en temps
					float clarte = (0.3 + 0.4 * fract(lampe * 13.0)) * (0.7 + 0.5 * smoothstep(yb, yh, f.y));
					emission = ton * clarte * allume * nuit * (1.0 - croisee) * (fond.r > 0.2 ? fond * 2.2 : vec3(1.0));       // derrière un rideau, plus doux
				}
			} else if (appui || linteau) {
				albedo = vec3(0.86, 0.85, 0.81);
				rugosite = 0.8;
			} else if (volet && hash(vec2(hauteur, id_bat)) > 0.45) {
				vec3 c = mix(vec3(0.07, 0.15, 0.1), vec3(0.2, 0.035, 0.025), step(0.5, hash(vec2(id_bat, 2.0))));
				c = mix(c, vec3(0.08, 0.15, 0.26), step(0.75, hash(vec2(id_bat, 5.0))));
				albedo = c * (0.85 + 0.15 * step(0.5, fract(h * 9.0)));
				rugosite = 0.7;
			} else {
				albedo = matiere(style, teinte, s, h, rugosite);
				mur = true;
			}
		}
	}
	if (mur && usure) {
		float graine = floor(id_bat * 97.0) + 13.0 * floor(normale_monde.x * 2.0 + 2.5) + 5.0 * floor(normale_monde.z * 2.0 + 2.5);
		albedo = user_salir(albedo, s, h, hauteur - 0.5, graine);
		if (aveugle && donnees.w < 0.0) {
			albedo = user_equiper(albedo, s, h, hauteur - 0.5, pixel, graine, rugosite, metal);
		}
	}
	if (nuit > 0.01 && cote) {
		// la rue éclaire le pied des façades qui la bordent (les vraies lumières ne suivent que les lampadaires proches)
		vec2 q = pos_monde.xz + normalize(normale_monde).xz * 9.0;
		bool en_ville = max(abs(q.x), abs(q.y)) < 300.0;
		float rue = min(min(abs(q.x), abs(abs(q.x) - 150.0)), min(abs(q.y), abs(abs(q.y) - 150.0)));
		float lueur = en_ville ? mix(0.12, 1.0, smoothstep(16.0, 8.0, rue)) : 0.5;
		lueur *= exp(-max(h, 0.0) * 0.17) * (0.7 + 0.3 * bruit(pos_monde.xz * 0.11));
		emission += albedo * vec3(1.0, 0.72, 0.44) * 0.27 * lueur * nuit;
	}
	ALBEDO = albedo;
	ROUGHNESS = rugosite;
	METALLIC = metal;
	EMISSION = emission;
}
