// Sols des logements (js/52a ftex) : 0 stratifié, 1 parquet, 2 carrelage, 3 béton, 4 moquette, 5 marbre. Repère du logement, en mètres.
shader_type spatial;

uniform int genre = 0;
varying vec2 p;

float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }

float bruit(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 q) { return bruit(q) * 0.5 + bruit(q * 2.1) * 0.3 + bruit(q * 4.3) * 0.2; }

// joint entre des carreaux de côté `l` : 1 sur le joint ; s'efface au loin au lieu de scintiller
float joint(vec2 q, vec2 l, float e) {
	vec2 d = min(fract(q / l), 1.0 - fract(q / l)) * l;
	vec2 fw = fwidth(q);
	vec2 j = 1.0 - smoothstep(vec2(e), vec2(e) + fw * 1.5, d);
	return max(j.x, j.y) * clamp(1.5 - max(fw.x, fw.y) * 60.0, 0.15, 1.0);
}

void vertex() { p = VERTEX.xz; }

void fragment() {
	vec3 c;
	float r = 0.5;
	if (genre <= 1) {
		vec2 q = p;
		float rang = floor(q.y / 0.14);
		q.x += hash(vec2(rang, 3.0)) * 1.2;
		float lame = hash(vec2(rang, floor(q.x / 1.2)));
		float veine = bruit(vec2(q.x * 4.0 + lame * 30.0, q.y * 60.0)) * 0.6 + bruit(vec2(q.x * 12.0, q.y * 170.0)) * 0.4;
		vec3 base = genre == 0 ? vec3(0.56, 0.40, 0.22) : vec3(0.36, 0.17, 0.065);
		c = base * (0.82 + 0.3 * lame) * mix(0.82, 1.12, veine);
		c *= 1.0 - 0.6 * joint(q, vec2(1.2, 0.14), 0.0015);
		r = genre == 0 ? 0.45 : 0.32 + 0.12 * veine;
	} else if (genre == 2 || genre == 5) {
		float l = genre == 2 ? 0.45 : 0.8;
		float v = hash(floor(p / l));
		if (genre == 2) {
			c = vec3(0.74, 0.77, 0.78) * (0.95 + 0.07 * v);
		} else {
			float t = fbm(p * 1.7 + v * 9.0);
			float filet = 1.0 - smoothstep(0.0, 0.05, abs(fbm(p * 1.1 + t * 1.6 + v * 5.0) - 0.5));
			c = mix(vec3(0.82, 0.78, 0.70), vec3(0.50, 0.46, 0.40), filet * 0.45) * (0.95 + 0.08 * t);
		}
		c = mix(c, vec3(0.32), joint(p, vec2(l), genre == 2 ? 0.003 : 0.0015) * 0.7);
		r = genre == 2 ? 0.22 : 0.12;
	} else if (genre == 3) {
		c = vec3(0.30, 0.305, 0.31) * (0.8 + 0.35 * fbm(p * 3.0)) * (0.94 + 0.1 * bruit(p * 60.0));
		r = 0.75;
	} else {
		c = vec3(0.20, 0.23, 0.31) * (0.85 + 0.3 * bruit(p * 130.0)) * (0.92 + 0.14 * bruit(p * 6.0));
		r = 1.0;
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = genre == 4 ? 0.1 : 0.45;
}
