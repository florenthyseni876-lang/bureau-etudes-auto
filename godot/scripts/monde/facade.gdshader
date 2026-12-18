// Façades des immeubles : enduit, brique, pierre, bureaux vitrés ou béton industriel ; fenêtres, appuis, volets,
// vitrines et bandeaux dessinés en procédural. Tous les immeubles d'un quartier partagent ce matériau et un maillage.
//   COLOR.rgb = teinte du mur ; COLOR.a = hauteur du bâtiment / 100 (les fenêtres s'arrêtent sous la corniche) ;
//   UV  = (abscisse le long de la façade depuis la première fenêtre, hauteur depuis le haut de la face) en mètres ;
//   UV2 = (style × 10 + vitrine au rez-de-chaussée, longueur utile des rangées de fenêtres) ;
//   styles : 0 enduit, 1 brique, 2 pierre, 3 bureaux (bandeaux vitrés), 4 béton (usines), 5 socle et corniches (uni).
shader_type spatial;

uniform float nuit : hint_range(0.0, 1.0) = 0.0;   // 0 = plein jour, 1 = nuit noire (fenêtres allumées)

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

// matière du mur (sans les ouvertures) : brique, pierre, enduit, béton
vec3 matiere(int style, vec3 teinte, float s, float h, inout float rugosite) {
	float grain = bruit(vec2(s, h) * 9.0) * 0.5 + bruit(vec2(s, h) * 31.0) * 0.5;
	if (style == 1) {
		// briques de 25 × 6,5 cm, joints clairs, rangs décalés
		float rang = floor(h / 0.075);
		vec2 b = vec2(s / 0.25 + 0.5 * mod(rang, 2.0), h / 0.075);
		vec2 f = fract(b);
		float id = hash(floor(b));
		vec3 brique = vec3(0.62, 0.30, 0.22) * (0.82 + 0.3 * id) * teinte;
		rugosite = 0.9;
		return (f.x < 0.06 || f.y < 0.14) ? vec3(0.72, 0.69, 0.64) * teinte : brique * (0.9 + 0.1 * grain);
	} else if (style == 2) {
		// pierre de taille : assises de 45 cm, blocs de 0,9 à 1,4 m
		float rang = floor(h / 0.45);
		float l = 0.9 + 0.5 * hash(vec2(rang, 3.0));
		vec2 b = vec2(s / l + 0.37 * rang, h / 0.45);
		vec2 f = fract(b);
		float id = hash(floor(b));
		rugosite = 0.85;
		vec3 pierre = vec3(0.86, 0.82, 0.74) * (0.9 + 0.12 * id) * teinte * (0.93 + 0.07 * grain);
		return (f.x < 0.015 || f.y < 0.035) ? pierre * 0.78 : pierre;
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
	// hauteur arrondie au décimètre : l'interpolation des sommets laisse de minuscules écarts que le hachage
	// amplifierait en « neige » de pixels (fenêtres qui scintillent)
	float hauteur = floor(COLOR.a * 1000.0 + 0.5) / 10.0;
	float code = floor(donnees.z + 0.5);
	int style = int(floor(code / 10.0));
	bool boutique = mod(code, 10.0) > 0.5;
	float utile = donnees.w;
	float s = donnees.x;
	float h = pos_monde.y;
	bool cote = abs(normale_monde.y) < 0.5;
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
	} else if (h > hauteur - 0.5 || h < 0.55) {
		// corniche et socle
		albedo = matiere(style == 1 ? 0 : style, teinte * (h < 0.55 ? 0.62 : 0.9), s, h, rugosite);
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
			emission = vec3(0.85, 0.92, 1.0) * 0.6 * nuit * step(0.45, id);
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
		float pas = style == 4 ? 5.0 : 3.0;
		if (h < rdc && boutique) {
			// rez-de-chaussée commerçant : vitrines, portes vitrées, bandeau d'enseigne coloré
			float m = fract(s / 6.0);
			float id = hash(vec2(floor(s / 6.0), hauteur + id_bat));
			if (h < 2.9 && dans && m > 0.06 && m < 0.94 && h > 0.6) {
				bool cadre = abs(m - 0.66) < 0.012 || h < 0.68 || h > 2.82;
				albedo = cadre ? vec3(0.16, 0.17, 0.18) : vec3(0.05, 0.07, 0.09);
				rugosite = cadre ? 0.4 : 0.06;
				metal = cadre ? 0.5 : 0.6;
				emission = cadre ? vec3(0.0) : vec3(1.0, 0.85, 0.6) * (0.25 + 0.6 * nuit) * step(0.3, id) * (0.3 + 0.7 * nuit);
			} else if (h > 3.0 && h < 3.6 && dans) {
				vec3 c1 = mix(vec3(0.62, 0.14, 0.12), vec3(0.12, 0.32, 0.5), step(0.5, id));
				albedo = mix(c1, vec3(0.16, 0.42, 0.24), step(0.8, id));
				rugosite = 0.6;
				emission = albedo * 0.5 * nuit;
			} else {
				albedo = matiere(style, teinte * 0.92, s, h, rugosite);
			}
		} else {
			// étages : fenêtres régulières, appuis, linteaux, volets
			float etage_h = 3.1;
			float y0 = boutique ? 3.9 : 0.0;
			vec2 cellule = vec2(s / pas, (h - y0) / etage_h);
			vec2 f = fract(cellule);
			float lf = style == 4 ? 0.36 : 0.24;    // largeur relative de la fenêtre (moitié)
			bool fenetre = dans && abs(f.x - 0.5) < lf && f.y > 0.3 && f.y < 0.8 && h < hauteur - 0.7;
			bool appui = dans && abs(f.x - 0.5) < lf + 0.05 && f.y > 0.26 && f.y < 0.3 && h < hauteur - 0.7;
			bool linteau = dans && abs(f.x - 0.5) < lf + 0.03 && f.y > 0.8 && f.y < 0.84 && h < hauteur - 0.7 && style != 1;
			bool volet = dans && style == 0 && abs(abs(f.x - 0.5) - lf - 0.06) < 0.055 && f.y > 0.3 && f.y < 0.8 && h < hauteur - 0.7;
			float id = hash(floor(cellule) + vec2(hauteur * 7.0, id_bat * 13.0));
			// porte d'entrée au milieu du rez-de-chaussée (immeubles sans vitrine)
			bool porte = !boutique && h < 2.4 && abs(s - utile * 0.5) < 0.6 && style != 4;
			if (porte) {
				albedo = mix(vec3(0.28, 0.18, 0.12), vec3(0.15, 0.22, 0.32), step(0.5, id_bat));
				rugosite = 0.5;
			} else if (fenetre) {
				float croisee = step(abs(f.x - 0.5), 0.012) + step(abs(f.y - 0.6), 0.012);
				albedo = croisee > 0.0 ? vec3(0.85, 0.85, 0.82) : vec3(0.07, 0.09, 0.12) + 0.05 * hash(floor(cellule) * 3.1);
				rugosite = croisee > 0.0 ? 0.6 : 0.05;
				metal = croisee > 0.0 ? 0.0 : 0.7;
				if (croisee == 0.0) {
					emission = vec3(1.0, 0.72, 0.42) * 0.5 * nuit * step(0.5, id);
				}
			} else if (appui || linteau) {
				albedo = vec3(0.86, 0.85, 0.81);
				rugosite = 0.8;
			} else if (volet && hash(vec2(hauteur, id_bat)) > 0.45) {
				vec3 c = mix(vec3(0.24, 0.36, 0.3), vec3(0.45, 0.17, 0.15), step(0.5, hash(vec2(id_bat, 2.0))));
				c = mix(c, vec3(0.18, 0.3, 0.48), step(0.75, hash(vec2(id_bat, 5.0))));
				albedo = c * (0.85 + 0.15 * step(0.5, fract(h * 9.0)));
				rugosite = 0.7;
			} else {
				albedo = matiere(style, teinte, s, h, rugosite);
			}
		}
	}
	ALBEDO = albedo;
	ROUGHNESS = rugosite;
	METALLIC = metal;
	EMISSION = emission;
}
