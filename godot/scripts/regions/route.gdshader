// Chaussées des régions (rubans fabriqués par RouteMaillage) : COLOR.rgb = teinte ; COLOR.a = 1 pour l'enrobé (grain fin,
// usure au milieu des voies, nuances lentes, comme le sol de la ville), 0 pour une matière unie (marquages, herbe du
// terre-plein, béton). Projection monde : les morceaux voisins se raccordent sans couture.
shader_type spatial;

varying vec3 pos_monde;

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
}

void fragment() {
	vec2 p = pos_monde.xz;
	float grain = bruit(p * 6.0) * 0.5 + bruit(p * 23.0) * 0.5;
	vec3 c = COLOR.rgb;
	float r = 0.85;
	if (COLOR.a > 0.5) {
		c *= (0.9 + 0.12 * grain) * (0.92 + 0.12 * bruit(p * 0.15));
		r = 0.92;
	} else {
		c *= 0.92 + 0.08 * grain;
		r = 0.7;
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.45;
}
