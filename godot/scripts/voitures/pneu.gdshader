shader_type spatial;
// Pneu vu de près : sculptures de la bande de roulement, nervures et marquage du flanc (dimension vraie, lue dans la couleur des sommets ; aucun nom).
// Axe de la roue : X du maillage, face extérieure vers ±X. Le détail s'efface quand il devient plus fin qu'un pixel.
// COLOR : r = largeur (mm) − 100, g = hauteur de flanc (%), b = jante (pouces × 10), sur 255 ; a < 0,75 : un vrai pneu, sinon gomme unie.

varying vec3 v_p;
varying flat vec4 v_c;

const int CHIFFRES[10] = int[](31599, 11415, 29671, 29647, 23497, 31183, 31215, 29257, 31727, 31695);
// TUBELESS
const int MOT[8] = int[](29842, 23407, 27566, 31143, 18727, 31143, 31183, 31183);

void vertex() {
	v_p = VERTEX;
	v_c = COLOR;
}

float allume(int motif, float col, float rang) {
	if (col < 0.0 || col >= 3.0 || rang < 0.0 || rang >= 5.0) {
		return 0.0;
	}
	int bit = 14 - (int(rang) * 3 + int(col));
	return float((motif >> bit) & 1);
}

// « 205/55 R16 »
int dimension(int k, int l, int f, int j) {
	if (k == 0) return CHIFFRES[l / 100];
	if (k == 1) return CHIFFRES[(l / 10) % 10];
	if (k == 2) return CHIFFRES[l % 10];
	if (k == 3) return 4772;
	if (k == 4) return CHIFFRES[f / 10];
	if (k == 5) return CHIFFRES[f % 10];
	if (k == 7) return 27565;
	if (k == 8) return CHIFFRES[j / 10];
	if (k == 9) return CHIFFRES[j % 10];
	return 0;
}

vec3 bosse(vec3 n, vec3 pos, float h) {
	vec3 dx = dFdx(pos);
	vec3 dy = dFdy(pos);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	return normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}

void fragment() {
	vec3 gomme = vec3(0.045, 0.045, 0.05);
	float rugosite = 0.88;
	if (v_c.a < 0.75) {
		float largeur = (floor(v_c.r * 255.0 + 0.5) + 100.0) * 0.001;
		float flanc = floor(v_c.g * 255.0 + 0.5) * 0.01;
		float pouces = floor(v_c.b * 255.0 + 0.5) * 0.1;
		float rj = pouces * 0.0127;
		float rt = rj + largeur * flanc;
		float sw = rt - rj;
		float r = length(v_p.yz);
		float th = atan(-v_p.z * sign(v_p.x), v_p.y);          // dans le sens des aiguilles d'une montre vu de dehors
		float x = v_p.x / largeur;
		float h = 0.0;
		if (r > rt - 0.019 && abs(x) < 0.47) {
			// bande de roulement : rainures droites, lamelles en biais, blocs d'épaule
			float n = floor(rt * 6.2831853 / 0.031);
			float u = th * sign(v_p.x) / 6.2831853 * n;
			float fin = clamp(1.6 - fwidth(u * 1.0) * 5.0, 0.0, 1.0) * step(fwidth(u), 2.0);
			float ax = abs(x);
			float epaule = smoothstep(0.285, 0.295, ax);
			float biais = mix(u + x * 2.6, u * 0.5 + ax * 0.55, epaule);
			float f = abs(fract(biais) - 0.5) * 2.0;
			float l = mix(0.11, 0.17, epaule);
			float lamelle = (1.0 - smoothstep(l * 0.7, l, 1.0 - f)) * mix(smoothstep(0.045, 0.06, ax) * 0.8, 1.0, epaule);
			float droite = 1.0 - smoothstep(0.014, 0.02, abs(ax - 0.285));
			float creux = max(lamelle * fin, droite);
			creux = max(creux, (1.0 - smoothstep(0.016, 0.022, abs(ax - 0.08))) * 0.8);
			h = -creux * 0.0035;
			gomme = mix(vec3(0.052, 0.052, 0.056), vec3(0.008), creux);
			// la gomme touchée par la route est un peu plus claire et poussiéreuse
			gomme += vec3(0.02, 0.019, 0.017) * (1.0 - creux) * (1.0 - smoothstep(0.3, 0.42, ax));
			rugosite = 0.93;
		} else if (r > rj) {
			float t = (r - rj) / sw;
			// cordon de protection de la jante, filets
			float px = fwidth(r);
			float cordon = smoothstep(0.1, 0.13, t) * (1.0 - smoothstep(0.17, 0.2, t));
			float filets = (0.5 + 0.5 * cos(r * 3141.6)) * step(0.22, t) * step(t, 0.28) * clamp(1.5 - px * 900.0, 0.0, 1.0);
			float haut = (0.5 + 0.5 * cos(th * 180.0)) * step(0.83, t) * step(t, 0.93) * clamp(1.5 - fwidth(th * 180.0) * 0.5, 0.0, 1.0);
			h = cordon * 0.0016 + filets * 0.0005 + haut * 0.0007;
			// marquage
			float H = min(0.0165, sw * 0.27);
			float pas = H / 5.0;
			float rc = rj + sw * 0.56;
			float rang = (rc + H * 0.5 - r) / pas;
			float net = clamp(1.7 - px / pas * 1.6, 0.0, 1.0);
			float encre = 0.0;
			if (net > 0.0 && rang > 0.0 && rang < 5.0) {
				float q = th / 1.5707963;
				float quart = floor(q + 0.5);
				float s = (q - quart) * 1.5707963 * rc / pas;
				bool taille = mod(quart, 2.0) < 0.5;
				float c = s + (taille ? 20.0 : 16.0);
				int k = int(floor(c / 4.0));
				if (c >= 0.0 && k < (taille ? 10 : 8)) {
					int motif = taille ? dimension(k, int(largeur * 1000.0 + 0.5), int(flanc * 100.0 + 0.5), int(pouces + 0.5)) : MOT[k];
					encre = allume(motif, c - float(k) * 4.0, floor(rang)) * net;
				}
			}
			h += encre * 0.0007;
			gomme = mix(gomme * 0.9, vec3(0.115, 0.115, 0.12), encre);
			gomme *= 1.0 - 0.25 * smoothstep(0.0, 0.1, 0.1 - t) ;
			rugosite = mix(0.78, 0.62, encre);
		}
		NORMAL = bosse(NORMAL, VERTEX, h);
	}
	ALBEDO = gomme;
	ROUGHNESS = rugosite;
}
