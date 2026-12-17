// Murs intérieurs de l'atelier : carrelage blanc cassé en bas (joints gris, quelques carreaux tachés), liseré, peinture au-dessus
// avec un léger voile de saleté qui monte du sol. Procédural, en coordonnées du monde (les murs sont alignés sur les axes).
shader_type spatial;

uniform float haut_carrelage = 1.25;

varying vec3 pos_monde;
varying vec3 normale_monde;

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
}

void fragment() {
	float s = abs(normale_monde.x) > 0.5 ? pos_monde.z : pos_monde.x;
	float h = pos_monde.y;
	vec3 couleur;
	float rugosite;
	if (abs(normale_monde.y) > 0.5) {
		couleur = vec3(0.68, 0.68, 0.66);
		rugosite = 0.9;
	} else if (h < haut_carrelage) {
		// carreaux de 20 × 20 cm
		vec2 c = vec2(s, h) / 0.2;
		vec2 f = fract(c);
		float joint = 1.0 - smoothstep(0.03, 0.06, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
		float id = hash(floor(c));
		couleur = mix(vec3(0.76, 0.76, 0.73), vec3(0.69, 0.69, 0.66), id);
		couleur = mix(couleur, couleur * vec3(0.8, 0.75, 0.68), step(0.93, id) * 0.6);   // quelques carreaux tachés
		couleur = mix(couleur, vec3(0.45, 0.45, 0.44), joint);
		rugosite = mix(0.15, 0.8, joint);
		// salissure en bas
		couleur *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.35, h)) * (0.6 + 0.4 * bruit(vec2(s * 3.0, h)));
	} else if (h < haut_carrelage + 0.06) {
		couleur = vec3(0.16, 0.3, 0.52);   // liseré bleu
		rugosite = 0.4;
	} else {
		float n = bruit(vec2(s * 0.8, h * 0.8)) * 0.6 + bruit(vec2(s * 4.0, h * 4.0)) * 0.4;
		couleur = vec3(0.7, 0.68, 0.62) * (0.92 + 0.1 * n);
		couleur *= 1.0 - 0.08 * (1.0 - smoothstep(haut_carrelage, 2.6, h));
		rugosite = 0.92;
	}
	ALBEDO = couleur;
	ROUGHNESS = rugosite;
}
