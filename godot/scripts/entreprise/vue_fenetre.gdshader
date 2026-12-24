// Ce que l'on voit par la fenêtre d'un logement : ciel de l'heure, nuages, collines, immeubles ou maisons d'en face avec leurs
// fenêtres allumées le soir, arbres. Chaque plan est à sa vraie distance derrière la vitre : la vue glisse quand on se déplace.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float jour = 1.0;        // 1 plein jour … 0 nuit
uniform float couchant = 0.0;    // 1 au lever et au coucher
uniform float haut = 1.5;        // hauteur du milieu de la fenêtre au-dessus de la rue (m)
uniform float graine = 0.0;
uniform float decale = 0.0;      // place de la fenêtre le long de la façade : deux voisines montrent la même rue
uniform int lieu = 0;            // 0 ville, 1 pavillons, 2 campagne, 3 mer, 4 montagne
varying vec3 pos;
varying vec3 oeil;

float hash(float x) { return fract(sin(x * 127.1 + graine * 3.7) * 43758.5453); }
float hash2(vec2 q) { return fract(sin(dot(q, vec2(127.1, 311.7)) + graine) * 43758.5453); }

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) { return bruit(p) * 0.5 + bruit(p * 2.1 + 3.0) * 0.3 + bruit(p * 4.3 + 7.0) * 0.2; }

void vertex() {
	pos = VERTEX;
	oeil = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

// point vu à la distance d derrière la vitre : x le long de la façade, y au-dessus de la rue
vec2 plan(vec3 dir, float d) { return vec2(pos.x + decale, pos.y + haut) + dir.xy * d / max(-dir.z, 0.02); }

// immeubles de `large` m à la distance d ; renvoie la couleur, alpha 1 si touché
vec4 immeubles(vec3 dir, float d, float large, float bas, float ecart, float decal, float brume) {
	vec2 p = plan(dir, d);
	float k = floor(p.x / large + decal);
	float u = fract(p.x / large + decal) * large;
	float h = bas + floor(hash(k + decal * 17.0) * ecart) * 3.0;
	bool maison = lieu == 1;
	float toit = maison ? (1.0 - abs(u / large - 0.5) * 2.0) * 2.6 : 0.0;
	float marge = maison ? large * 0.14 : 0.0;
	float f = max(fwidth(p.x), fwidth(p.y));
	if (p.y > h + toit || u < marge || u > large - marge) { return vec4(0.0); }
	float t = hash(k * 1.7 + decal);
	vec3 mur = mix(mix(vec3(0.62, 0.50, 0.38), vec3(0.52, 0.27, 0.20), step(0.45, t)), vec3(0.66, 0.63, 0.57), step(0.72, t));
	if (p.y > h) { mur = vec3(0.36, 0.16, 0.11); }
	else if (!maison && p.y > h - 0.45) { mur *= 0.72; }
	vec3 c = mur * (0.045 + 0.8 * jour) * mix(vec3(1.0), vec3(1.15, 0.86, 0.66), couchant * 0.7);
	// fenêtres : deux mètres soixante d'axe en axe, trois mètres par étage
	vec2 q = vec2(p.x / 2.6, p.y / 3.0);
	vec2 g = fract(q);
	float lisse = 1.0 - smoothstep(0.25, 1.1, f);
	if (p.y < h - 0.5 && p.y > 0.4) {
		float cadre = step(0.26, g.x) * step(g.x, 0.74) * step(0.24, g.y) * step(g.y, 0.80);
		float vitre = step(0.30, g.x) * step(g.x, 0.70) * step(0.27, g.y) * step(g.y, 0.77) * step(0.02, abs(g.x - 0.5));
		float allume = step(0.58, hash2(floor(q) + decal * 31.0)) * smoothstep(0.55, 0.2, jour);
		vec3 bois = vec3(0.75, 0.74, 0.70) * (0.05 + 0.85 * jour);
		vec3 verre = mix(vec3(0.02, 0.03, 0.05) + vec3(0.12, 0.19, 0.27) * jour, mix(vec3(1.0, 0.68, 0.30), vec3(0.9, 0.82, 0.62), hash2(floor(q) + 5.0)), allume);
		c = mix(c, bois, cadre * lisse);
		c = mix(c, verre, vitre * mix(0.45, 1.0, lisse));
	}
	return vec4(mix(c, vec3(0.40, 0.55, 0.72) * (0.03 + 0.95 * jour), brume), 1.0);
}

// rangée d'arbres ronds, un tous les `pas` m
vec4 arbres(vec3 dir, float d, float pas, float taille, float decal) {
	vec2 p = plan(dir, d);
	float k = floor(p.x / pas + decal);
	float u = (fract(p.x / pas + decal) - 0.5) * pas + (hash(k) - 0.5) * pas * 0.4;
	float t = taille * (0.8 + 0.4 * hash(k + 9.0));
	float bosse = (fbm(p * 2.2 / taille * 2.5) - 0.5) * 0.55;
	float r = length(vec2(u, (p.y - t * 1.05) * 0.85)) / (t * 0.62) + bosse;
	vec3 c = vec3(0.0);
	float a = 0.0;
	if (r < 1.0) {
		float relief = clamp(0.55 + (p.y - t) / t * 0.55 + bosse, 0.2, 1.1);
		c = mix(vec3(0.05, 0.13, 0.03), vec3(0.18, 0.32, 0.08), relief);
		a = 1.0;
	} else if (abs(u) < 0.09 * t * 0.5 + 0.05 && p.y < t) {
		c = vec3(0.10, 0.07, 0.05);
		a = 1.0;
	}
	return vec4(c * (0.05 + 0.95 * jour), a);
}

void fragment() {
	vec3 dir = normalize(pos - oeil);
	float el = dir.y;
	float az = atan(dir.x, max(-dir.z, 0.001)) + graine;
	// ciel
	vec3 zenith = mix(vec3(0.004, 0.007, 0.022), vec3(0.13, 0.33, 0.70), jour);
	vec3 bas = mix(vec3(0.030, 0.030, 0.055), vec3(0.60, 0.77, 0.90), jour);
	bas = mix(bas, vec3(0.95, 0.46, 0.18) * (0.25 + 0.75 * jour), couchant * 0.85);
	zenith = mix(zenith, vec3(0.16, 0.18, 0.40) * (0.2 + 0.8 * jour), couchant * 0.5);
	vec3 c = mix(bas, zenith, smoothstep(-0.02, 0.55, el));
	if (el > 0.0) {
		vec2 n = dir.xz / (el + 0.12) * 0.9 + graine;
		float nu = smoothstep(0.52, 0.78, fbm(n)) * smoothstep(0.0, 0.12, el);
		c = mix(c, mix(vec3(0.02, 0.022, 0.035), vec3(0.93, 0.94, 0.95), jour) * mix(vec3(1.0), vec3(1.0, 0.72, 0.55), couchant), nu * 0.75);
		vec2 e = vec2(az, el) * 90.0;
		c += (1.0 - smoothstep(0.0, 0.06, length(fract(e) - 0.5) - 0.01)) * step(0.975, hash2(floor(e))) * (1.0 - jour) * (1.0 - nu) * 0.9;
	}
	// lointains : collines, montagnes ou mer
	float crete = lieu == 4 ? 0.10 + 0.16 * fbm(vec2(az * 3.0, 1.0)) + 0.04 * fbm(vec2(az * 13.0, 4.0)) : 0.015 + 0.05 * fbm(vec2(az * 2.4, 1.0));
	vec3 loin = mix(vec3(0.20, 0.30, 0.22), vec3(0.42, 0.55, 0.68), lieu == 4 ? 0.55 : 0.35);
	if (lieu == 4 && el > crete - 0.05 - 0.05 * fbm(vec2(az * 20.0, 9.0))) { loin = vec3(0.86, 0.90, 0.95); }
	if (el < crete) { c = loin * (0.025 + 0.9 * jour) * mix(vec3(1.0), vec3(1.1, 0.8, 0.65), couchant); }
	if (lieu == 3 && el < 0.0) {
		vec2 p = vec2(az * 60.0, 1.0 / max(-el, 0.004));
		c = mix(vec3(0.05, 0.16, 0.24), vec3(0.20, 0.42, 0.52), smoothstep(-0.25, 0.0, el)) * (0.05 + 0.95 * jour) + bas * 0.25 * smoothstep(0.62, 0.8, bruit(p));
	}
	// sol : champs ou rue et trottoirs
	if (dir.y < 0.0 && lieu != 3) {
		float d = haut / -dir.y * -dir.z;      // distance du point du sol à la façade
		float x = pos.x + decale + dir.x * haut / -dir.y;
		vec3 herbe = mix(vec3(0.12, 0.23, 0.06), vec3(0.26, 0.31, 0.10), fbm(vec2(x, d) * 0.35));
		vec3 sol = lieu == 2 || lieu == 4 ? (d > 60.0 ? mix(herbe, vec3(0.42, 0.36, 0.14), step(0.5, hash(floor(d / 40.0) + floor(x / 70.0) * 7.0))) : herbe)
			: (d > 9.0 && d < 16.0 ? vec3(0.09, 0.09, 0.10) + step(abs(d - 12.5), 0.08) * step(0.5, fract(x / 6.0)) * 0.5 : vec3(0.36, 0.35, 0.33));
		if (lieu == 1 && (d <= 7.0 || d >= 18.0)) { sol = herbe; }
		if (d < 400.0) { c = mix(sol * (0.035 + 0.9 * jour), c, smoothstep(120.0, 400.0, d)); }
	}
	// plans successifs, du plus lointain au plus proche
	vec4 e;
	if (lieu <= 1) {
		e = immeubles(dir, 85.0, 15.0, lieu == 0 ? 12.0 : 4.5, lieu == 0 ? 6.0 : 1.5, 0.3, 0.42);
		c = mix(c, e.rgb, e.a);
		e = arbres(dir, 48.0, 13.0, 4.6, 0.2);
		c = mix(c, e.rgb, e.a);
		e = immeubles(dir, 24.0, lieu == 0 ? 13.0 : 14.0, lieu == 0 ? 6.4 : 3.4, lieu == 0 ? 4.0 : 1.0, 0.0, 0.05);
		c = mix(c, e.rgb, e.a);
	} else if (lieu != 3) {
		e = arbres(dir, 120.0, 14.0, 9.0, 0.4);
		c = mix(c, mix(e.rgb, vec3(0.40, 0.55, 0.62) * (0.03 + 0.95 * jour), 0.3), e.a);
		e = arbres(dir, 45.0, 26.0, 8.0, 0.1);
		c = mix(c, e.rgb, e.a);
	}
	e = arbres(dir, lieu <= 1 ? 17.5 : 14.0, lieu <= 1 ? 15.0 : 19.0, lieu == 0 ? 3.1 : (lieu == 1 ? 2.7 : 5.5), 0.63);
	c = mix(c, e.rgb, e.a);
	// réverbères de la rue, la nuit
	if (lieu <= 1) {
		vec2 p = plan(dir, 16.6);
		float u = (fract(p.x / 24.0 + 0.2) - 0.5) * 24.0;
		if (abs(u) < 0.05 && p.y < 5.0) { c = vec3(0.05, 0.055, 0.06) * (0.3 + jour); }
		float l = length(vec2(u, p.y - 5.1));
		c += vec3(1.0, 0.72, 0.38) * (exp(-l * 1.4) * 0.8 + step(l, 0.22)) * (1.0 - smoothstep(0.15, 0.5, jour));
	}
	// reflet pâle du verre, plus fort en biais
	float biais = 1.0 - clamp(-dir.z, 0.0, 1.0);
	c = mix(c, vec3(0.55, 0.62, 0.68) * (0.04 + 0.7 * jour), 0.04 + 0.25 * biais * biais * biais);
	ALBEDO = c;
}
