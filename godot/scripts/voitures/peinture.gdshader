// Peinture de carrosserie : base (unie, métallisée, nacrée ou mate) sous un vernis lisse. Le ciel du jeu est uni : seul, il ne
// donne aucun relief. Le décor reflété (sol, ligne de façades, ciel et nuages) est donc dessiné ici d'après la direction du
// reflet et la position, sans sonde ni appel de rendu de plus. Paillettes en repère de l'objet, visibles de près seulement.
shader_type spatial;

uniform vec3 teinte : source_color = vec3(0.5);
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float rugosite : hint_range(0.0, 1.0) = 0.4;
uniform float vernis : hint_range(0.0, 1.0) = 1.0;
uniform float paillettes : hint_range(0.0, 1.0) = 0.0;
uniform float nacre : hint_range(0.0, 1.0) = 0.0;
// Personnalisation (scripts/tuning/rendu_tuning.gd) : film miroir, toit d'une autre teinte ou en carbone, bandes, carbone partout.
uniform float miroir : hint_range(0.0, 1.0) = 0.0;
uniform int toit_mode = 0;             // 0 : comme la caisse, 1 : toit_teinte, 2 : carbone
uniform vec3 toit_teinte : source_color = vec3(0.02);
uniform vec4 toit_zone = vec4(0.0);    // z avant, z arrière, hauteur de la ceinture à l'avant et à l'arrière (repère du modèle)
uniform bool bandes = false;
uniform vec3 bandes_teinte : source_color = vec3(0.02);
uniform bool tout_carbone = false;
// Peinture en cours, panneau par panneau (scripts/atelier/gestes/panneaux_peinture.gd) : capot, côté gauche, arrière, côté droit,
// pavillon, avant. rgb : teinte d'avant ; a : part de la nouvelle peinture ; panneaux_vernis : brillant restant.
uniform bool par_panneau = false;
uniform int panneau_seul = -1;         // maillage d'un seul panneau (capot, dans son propre repère)
uniform vec2 panneaux_bouts = vec2(0.0);   // z où commencent l'avant et l'arrière
uniform vec4 panneaux_toit = vec4(0.0);    // comme toit_zone
uniform vec4 panneaux_avant[6] : source_color;
uniform float panneaux_vernis[6];
global uniform float voitures_jour;
global uniform float voitures_dedans;

varying vec3 v_objet;
varying vec3 v_monde;
varying vec3 v_normale;
varying float v_vernis;

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float hasard3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x), mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Décor vu dans la direction r depuis p. `flou` adoucit les bords (peinture mate, loin).
vec3 decor(vec3 r, vec3 p, float flou) {
	float az = atan(r.x, r.z) + (p.x + p.z) * 0.02;   // les façades glissent sur la carrosserie quand la voiture avance
	// dehors : ciel plus clair vers l'horizon, nuages, façades de hauteurs variées, chaussée
	float nuage = smoothstep(0.52, 0.8, bruit(r.xz / max(0.15, r.y) * 1.3 + p.xz * 0.01));
	vec3 ciel = mix(vec3(1.25, 1.32, 1.4), vec3(0.34, 0.54, 0.86), smoothstep(0.02, 0.75, r.y));
	ciel = mix(ciel, vec3(1.6), nuage * 0.65 * smoothstep(0.05, 0.3, r.y));
	float haut = 0.07 + 0.2 * hasard(vec2(floor(az * 5.0), 3.0)) + 0.05 * hasard(vec2(floor(az * 13.0), 7.0));
	vec3 facade = mix(vec3(0.045, 0.047, 0.055), vec3(0.15, 0.148, 0.15), bruit(vec2(az * 5.0, 11.0)));
	vec3 sol = mix(vec3(0.24, 0.243, 0.25), vec3(0.1, 0.1, 0.105), smoothstep(0.0, 0.8, -r.y));
	float bord = 0.03 + flou * 0.6;
	vec3 dehors = mix(mix(facade, ciel, smoothstep(haut - bord, haut + bord, r.y)), sol, smoothstep(bord, -bord, r.y));
	// garage : murs clairs, plafond sombre et rampes de néons
	float neon = smoothstep(0.045 + flou * 0.2, 0.015, abs(abs(r.x / max(0.2, r.y)) - 0.55)) * smoothstep(0.3, 0.5, r.y);
	vec3 garage = mix(vec3(0.17), mix(vec3(0.42, 0.41, 0.39), vec3(0.2), smoothstep(0.2, 0.6, r.y)), smoothstep(-bord, bord, r.y)) + vec3(1.6) * neon;
	return mix(dehors * mix(0.035, 1.0, voitures_jour), garage, voitures_dedans);
}

// Part, à ce point, du côté gauche, du pavillon, de l'arrière et de l'avant ; bords fondus sur quelques centimètres comme un raccord au pistolet.
vec4 panneau_ici(vec3 p) {
	float ceinture = mix(panneaux_toit.z, panneaux_toit.w, clamp((panneaux_toit.x - p.z) / max(0.1, panneaux_toit.x - panneaux_toit.y), 0.0, 1.0));
	return vec4(smoothstep(-0.03, 0.03, p.x), smoothstep(-0.02, 0.02, p.y - ceinture), smoothstep(0.03, -0.03, p.z - panneaux_bouts.y), smoothstep(-0.03, 0.03, p.z - panneaux_bouts.x));
}

// Tissé de carbone sergé 2 × 2, mailles de 6 mm : clarté des mèches selon leur sens ; il se fond au loin.
float carbone(vec3 p, vec3 n, float loin) {
	vec2 q = (abs(n.y) > 0.6 ? p.xz : (abs(n.x) > 0.6 ? p.zy : p.xy)) * 165.0;
	vec2 c = floor(q);
	float sens = step(2.0, mod(c.x + c.y, 4.0));
	vec2 f = fract(q) - 0.5;
	float meche = sens > 0.5 ? 1.0 - 1.6 * f.x * f.x : 0.42 - 0.5 * f.y * f.y;
	return mix(meche, 0.66, loin);
}

void vertex() {
	v_objet = VERTEX;
	v_normale = NORMAL;
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	float pres = smoothstep(9.0, 2.0, length(VERTEX));
	// paillettes : grains de 2 mm plus ou moins inclinés, qui s'allument selon l'angle
	float grain = hasard3(floor(v_objet * 500.0));
	float eclat = paillettes * pres * smoothstep(0.86, 1.0, grain) * pow(nv, 2.0);
	vec3 base = teinte * (1.0 + 0.9 * eclat);
	float fibre = tout_carbone ? 1.0 : 0.0;
	if (toit_mode > 0 && v_objet.z < toit_zone.x && v_objet.z > toit_zone.y
			&& v_objet.y > mix(toit_zone.z, toit_zone.w, (toit_zone.x - v_objet.z) / max(0.1, toit_zone.x - toit_zone.y))) {
		base = toit_teinte;
		fibre = toit_mode == 2 ? 1.0 : 0.0;
	}
	if (bandes && v_normale.y > 0.3) {
		float bx = abs(abs(v_objet.x) - 0.13);
		float lisse = max(fwidth(v_objet.x), 0.0005);
		base = mix(base, bandes_teinte, smoothstep(0.085 + lisse, 0.085 - lisse, bx));
	}
	float nacre_ici = nacre * (1.0 - fibre);
	float metal_ici = metal;
	if (fibre > 0.5) {
		base = vec3(0.028, 0.029, 0.032) * (0.35 + carbone(v_objet, abs(v_normale), smoothstep(2.0, 7.0, length(VERTEX))) * 1.9);
		metal_ici = 0.3;
	}
	base = mix(base, mix(base, vec3(0.95, 0.85, 1.0) * max(max(base.r, base.g), max(base.b, 0.25)), 0.75), nacre_ici * pow(1.0 - nv, 1.5));
	float miroir_ici = miroir;
	float vernis_ici = vernis;
	float rugosite_ici = rugosite;
	if (par_panneau) {
		vec4 avant;
		float reste;
		if (panneau_seul >= 0) {
			avant = panneaux_avant[panneau_seul];
			reste = panneaux_vernis[panneau_seul];
		} else {
			vec4 q = panneau_ici(v_objet);
			avant = mix(mix(mix(mix(panneaux_avant[3], panneaux_avant[1], q.x), panneaux_avant[4], q.y), panneaux_avant[2], q.z), panneaux_avant[5], q.w);
			reste = mix(mix(mix(mix(panneaux_vernis[3], panneaux_vernis[1], q.x), panneaux_vernis[4], q.y), panneaux_vernis[2], q.z), panneaux_vernis[5], q.w);
		}
		base = mix(avant.rgb, base, avant.a);
		metal_ici *= avant.a;
		miroir_ici *= avant.a;
		vernis_ici = mix(1.0, vernis, avant.a) * reste;
		rugosite_ici = mix(0.8, mix(0.5, rugosite, avant.a), reste);
	}
	ALBEDO = base * (1.0 - 0.85 * miroir_ici) * (1.0 - 0.35 * vernis_ici * pow(1.0 - nv, 4.6));   // ce que le vernis reflète n'atteint pas la base
	METALLIC = metal_ici * 0.45;   // le reste du métal est l'éclat large ci-dessous : la teinte reste la même au soleil et à l'ombre
	ROUGHNESS = rugosite_ici;
	CLEARCOAT = 0.0;
	SPECULAR = 0.5;
	// reflet net du vernis (Fresnel) + reflet large et teinté de la base métallisée
	// (deux fois plus fort que la physique, 4 % de face : la scène n'a pas l'écart de lumière d'un vrai ciel)
	float f = mix(0.075, 0.8, pow(1.0 - nv, 4.6)) * vernis_ici;
	vec3 net = decor(r, v_monde, 0.0);
	// éclat de la base (métal, film) : lumière de tout l'horizon, du sol éclairé au ciel, sans coupure à la ceinture de caisse
	vec3 doux = mix(vec3(0.5, 0.5, 0.51), vec3(0.8, 0.86, 0.95), smoothstep(-0.9, 0.9, r.y));
	doux = mix(doux * mix(0.035, 1.0, voitures_jour), vec3(0.36, 0.355, 0.35), voitures_dedans);
	vec3 large = mix(doux, decor(r, v_monde, 0.6), 0.22);
	EMISSION = net * f + large * base * metal_ici * 0.5 * (1.0 - miroir_ici) + mix(doux, decor(r, v_monde, 0.12), 0.6) * base * miroir_ici * 0.8 + large * (1.0 - vernis_ici) * 0.05;
	v_vernis = vernis_ici;
	RADIANCE = vec4(0.0, 0.0, 0.0, 1.0);   // le décor remplace le ciel uni
}

void light() {
	// diffus de la base, éclat large de la base et éclat serré du vernis
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	vec3 lum = LIGHT_COLOR * ATTENUATION;
	DIFFUSE_LIGHT += lum * nl / PI * (1.0 - METALLIC * 0.45);
	float large = pow(nh, mix(90.0, 6.0, ROUGHNESS)) * nl;
	float serre = pow(nh, 900.0) * nl * v_vernis;
	SPECULAR_LIGHT += lum / PI * (large * mix(vec3(0.06), ALBEDO, METALLIC) * 1.6 + vec3(serre) * 5.0) * SPECULAR_AMOUNT;
}
