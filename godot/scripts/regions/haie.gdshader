// Corps d'une haie taillée (DecorRegion.haie) : un pavé dont les faces ont des feuilles, des creux sombres et un pied moins fourni.
// De près, Verdure y ajoute de vraies feuilles qui dépassent ; au loin, il reste seul. COLOR = teinte de la haie (instance, sRGB).
shader_type spatial;

varying vec3 v_monde;
varying vec3 v_face;
varying vec3 v_teinte;
varying float v_bas;        // 0 au pied … 1 en haut

vec3 lineaire(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float alea(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1131));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(alea(i), alea(i + vec2(1.0, 0.0)), f.x), mix(alea(i + vec2(0.0, 1.0)), alea(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_teinte = lineaire(COLOR.rgb);
	v_bas = VERTEX.y + 0.5;
}

void fragment() {
	vec3 a = abs(v_face);
	vec2 p = a.y > 0.5 ? v_monde.xz : (a.x > 0.5 ? v_monde.zy : v_monde.xy);
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	// le détail s'efface avant de scintiller
	float fin = 1.0 - smoothstep(0.012, 0.04, pixel);
	float moyen = 1.0 - smoothstep(0.05, 0.16, pixel);
	float feuille = mix(0.5, bruit(p * vec2(30.0, 34.0)), fin);
	float touffe = mix(0.5, bruit(p * 9.0 + 7.0), moyen);
	float masse = bruit(p * 1.3 + 3.0);
	float creux = smoothstep(0.12, 0.55, feuille * 0.55 + touffe * 0.45);
	float clair = mix(0.32, 1.0, creux) * mix(0.8, 1.16, masse) * mix(0.9, 1.18, feuille);
	clair *= a.y > 0.5 ? 1.05 : mix(0.5, 1.0, smoothstep(0.0, 0.45, v_bas));
	ALBEDO = v_teinte * clair;
	// chaque touffe regarde un peu ailleurs
	vec3 ecart = vec3(touffe - 0.5, feuille - 0.5, bruit(p * 11.0 + 31.0) - 0.5) * vec3(1.0, 0.8, 1.0) * moyen;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_face + ecart * 1.1), 0.0)).xyz);
	BACKLIGHT = v_teinte * 0.12;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
