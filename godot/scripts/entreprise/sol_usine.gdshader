// Sol des usines : dalle de béton ciré à joints, taches et traces de roues, zones peintes usées par le passage. Repère de la salle, en mètres.
shader_type spatial;

const int MAX = 16;
uniform int nb = 0;
uniform vec4 zones[16];       // x0, z0, x1, z1
uniform vec4 teintes[16];     // couleur sRGB ; alpha : 0 aplat, 0.4 hachures jaunes et noires, 0.8 cadre seul
varying vec2 p;

float hash(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453); }

float bruit(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 q) { return bruit(q) * 0.5 + bruit(q * 2.1) * 0.3 + bruit(q * 4.3) * 0.2; }

void vertex() { p = VERTEX.xz; }

void fragment() {
	float fw = max(fwidth(p.x), fwidth(p.y));
	float grain = fbm(p * 2.6);
	vec3 c = vec3(0.235, 0.24, 0.24) * (0.84 + 0.3 * grain);
	float r = 0.42 + 0.25 * grain;
	// panneaux de dalle de 5 m, un peu différents les uns des autres
	c *= 0.95 + 0.09 * hash(floor(p / 5.0));
	// auréoles sombres
	c *= 1.0 - 0.32 * smoothstep(0.62, 0.78, fbm(p * 0.55 + 31.0));
	float usure = smoothstep(0.62, 0.72, fbm(p * 6.5 + 7.0)) * smoothstep(0.4, 0.62, fbm(p * 0.8 + 3.0)) * 0.7;      // la peinture s'écaille par endroits
	for (int i = 0; i < nb; i++) {
		vec4 z = zones[i];
		vec2 d = min(p - z.xy, z.zw - p);
		float dedans = min(d.x, d.y);
		float a = smoothstep(0.0, fw + 0.001, dedans);
		if (a <= 0.0) { continue; }
		vec3 t = pow(teintes[i].rgb, vec3(2.2));
		float genre = teintes[i].a;
		float bord = 1.0 - smoothstep(0.1, 0.1 + fw, dedans);
		vec3 ligne = vec3(0.80, 0.56, 0.05);
		if (genre > 0.3 && genre < 0.6) {
			float h = (p.x + p.y) / 0.5;
			float s = abs(fract(h) - 0.5) * 2.0;
			t = mix(vec3(0.03), ligne, smoothstep(0.5 - fw * 4.0, 0.5 + fw * 4.0, s));
			bord = 0.0;
		} else if (genre >= 0.6) {
			a *= bord;
		}
		t = mix(t, ligne, bord);
		c = mix(c, t * (0.85 + 0.25 * grain), a * (1.0 - usure));
		r = mix(r, 0.4, a * 0.6);
	}
	// joints de dilatation
	vec2 j = min(fract(p / 5.0), 1.0 - fract(p / 5.0)) * 5.0;
	c *= 1.0 - 0.6 * (1.0 - smoothstep(0.012, 0.012 + fw * 1.5, min(j.x, j.y))) * clamp(1.4 - fw * 30.0, 0.2, 1.0);
	// traces de pneus : deux bandes sinueuses le long de x et de z
	float tr = 0.0;
	for (int k = 0; k < 3; k++) {
		float f = float(k);
		float v = p.y - (5.6 + f * 3.4) - sin(p.x * 0.16 + f * 2.0) * 1.1;
		tr += (1.0 - smoothstep(0.07, 0.13, abs(abs(v) - 0.5))) * smoothstep(0.35, 0.7, bruit(vec2(p.x * 0.35, f * 9.0)));
	}
	c *= 1.0 - 0.28 * min(tr, 1.0);
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = 0.45;
}
