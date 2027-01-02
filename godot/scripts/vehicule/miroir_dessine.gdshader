shader_type spatial;
render_mode unshaded, shadows_disabled;
// Rétroviseur intérieur dessiné : le vrai lieu derrière la voiture et les véhicules qui suivent, sans rendre la scène une deuxième fois.
// Image d'un miroir : la droite du conducteur reste à droite. MiroirDessine remplit les uniformes.
uniform int lieu = 1;                    // 0 rues de la ville, 1 route, 2 autoroute, 3 dans un garage, 4 hors des routes
uniform vec2 ou = vec2(0.0);             // position (x, z)
uniform float cap = 0.0;
uniform float jour = 1.0;
uniform vec3 ciel_haut : source_color = vec3(0.32, 0.52, 0.8);
uniform vec3 ciel_bas : source_color = vec3(0.66, 0.76, 0.88);
uniform vec4 blocs[10];                  // immeubles : centre x, z ; demi-côtés x, z
uniform vec4 teintes_blocs[10];          // couleur ; hauteur
uniform int nb_blocs = 0;
uniform float axe[8];                    // écart de l'axe de la route, à droite dans le miroir, à 0, 12, 25, 40, 60, 90, 130 et 180 m derrière
uniform float demi = 4.4;                // demi-largeur de la route
uniform float route_s = 0.0;             // abscisse sur la route : les arbres restent à leur place
uniform vec3 herbe : source_color = vec3(0.3, 0.42, 0.2);
uniform vec4 mur = vec4(-5.0, -5.0, 5.0, 5.0);      // garage : x0, z0, x1, z1
uniform vec2 porte = vec2(0.0, 1.0);     // garage : normale sortante du mur des portes
uniform vec4 vus[6];                     // véhicules : x à droite, distance, largeur, hauteur
uniform vec4 teintes[6];                 // couleur ; 0 éteint, 1 feux, 2 gyrophares
uniform float genres[6];                 // 0 voiture, 1 camion, 2 bus ; + 10 : vu de dos
uniform int nombre = 0;
uniform vec2 taille = vec2(0.118, 0.0275);       // demi-côtés de la glace (m)
const float OEIL = 1.2;
const float F = 7.0;                     // focale, en demi-hauteurs de glace : 31° de chaque côté
const float DIST[8] = float[](0.0, 12.0, 25.0, 40.0, 60.0, 90.0, 130.0, 180.0);

varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
}

float hasard(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

float trait(float x, float l, float f) {
	return 1.0 - smoothstep(l, l + f, abs(x));
}

float axe_a(float d) {
	for (int i = 0; i < 7; i++) {
		if (d < DIST[i + 1]) {
			return mix(axe[i], axe[i + 1], (d - DIST[i]) / (DIST[i + 1] - DIST[i]));
		}
	}
	return axe[7] + (axe[7] - axe[6]) * (d - 180.0) / 50.0;
}

void fragment() {
	vec2 p = vec2(-v_p.x, v_p.y) / taille.y;
	float px = p.x / F;                     // pente du rayon, à droite
	float py = (p.y + 0.1) / F;             // et vers le haut
	vec2 arriere = -vec2(sin(cap), cos(cap));
	vec2 droite = vec2(-cos(cap), sin(cap));
	vec2 dir = arriere + droite * px;
	vec3 c = mix(ciel_bas, ciel_haut, clamp(py * 4.5, 0.0, 1.0));
	float clarte = mix(0.11, 1.0, jour);
	float d_sol = py < -0.0005 ? OEIL / -py : 1e6;
	vec2 w = ou + dir * d_sol;
	float fond = 1e5;                       // distance du décor plein : il cache ce qui roule derrière lui

	// ── collines au loin, puis le sol ──
	if (lieu != 3) {
		float colline = 0.012 + 0.014 * sin(atan(dir.x, dir.y) * 5.0) + 0.008 * sin(atan(dir.x, dir.y) * 13.0 + 1.0);
		vec3 lointain = mix(herbe * clarte, ciel_bas, 0.55);
		c = mix(c, lointain, step(py, colline) * (lieu == 0 ? 0.0 : 1.0));
		if (d_sol < 400.0) {
			float f = fwidth(w.x) + fwidth(w.y) + 0.02;
			vec3 sol;
			if (lieu == 0) {
				vec2 a = vec2(min(min(abs(w.x + 150.0), abs(w.x)), abs(w.x - 150.0)), min(min(abs(w.y + 150.0), abs(w.y)), abs(w.y - 150.0)));
				float b = min(a.x, a.y);
				sol = mix(herbe, vec3(0.4, 0.385, 0.36), 1.0 - smoothstep(12.5, 12.5 + f, b));
				sol = mix(sol, vec3(0.125, 0.125, 0.13), 1.0 - smoothstep(7.0, 7.0 + f, b));
				float long_ = a.x < a.y ? w.y : w.x;
				float croise = step(8.0, max(a.x, a.y));
				sol = mix(sol, vec3(0.8), (trait(b, 0.08, f) * step(0.5, fract(long_ / 8.0)) + trait(b - 6.7, 0.07, f)) * croise * 0.8);
			} else {
				float x = px * d_sol - axe_a(d_sol);
				float g = fwidth(x) + 0.02;
				float s = route_s - d_sol;
				vec2 champ = vec2(s / 70.0, sign(x) * floor(abs(x) / 45.0));
				sol = mix(herbe, vec3(0.62, 0.55, 0.28), step(0.6, hasard(champ + 3.0)) * step(demi + 9.0, abs(x)));
				sol *= 0.92 + 0.08 * step(0.5, fract(x / 3.0));
				if (lieu != 4) {
					sol = mix(sol, vec3(0.135, 0.135, 0.14), 1.0 - smoothstep(demi, demi + g, abs(x)));
					float traits = trait(abs(x) - demi + 0.25, 0.08, g);
					if (lieu == 2) {
						sol = mix(sol, herbe * 0.9, 1.0 - smoothstep(1.3, 1.3 + g, abs(x)));
						traits = trait(abs(x) - demi + 2.7, 0.1, g) + trait(abs(x) - 2.5, 0.1, g) + trait(abs(x) - 6.1, 0.08, g) * step(0.66, fract(s / 13.0));
					} else {
						traits += trait(x, 0.07, g) * step(0.5, fract(s / 9.0));
					}
					sol = mix(sol, vec3(0.82), clamp(traits, 0.0, 1.0) * 0.8);
				}
			}
			c = mix(sol * clarte, c, smoothstep(120.0, 400.0, d_sol));
		}
	}

	// ── dans un garage : murs, sol de béton, portes ──
	if (lieu == 3) {
		vec2 t = (mix(mur.xy, mur.zw, step(vec2(0.0), dir)) - ou) / dir;
		float d = min(t.x, t.y);
		vec2 n = t.x < t.y ? vec2(sign(dir.x), 0.0) : vec2(0.0, sign(dir.y));
		vec2 m = ou + dir * d;
		float y = OEIL + py * d;
		float u = t.x < t.y ? m.y : m.x;
		vec3 paroi = mix(vec3(0.5, 0.5, 0.48), vec3(0.78, 0.77, 0.73), step(1.1, y)) * (t.x < t.y ? 0.9 : 1.0);
		if (dot(n, porte) > 0.9) {
			paroi = vec3(0.47, 0.49, 0.51) * (0.86 + 0.14 * step(0.08, fract(y / 0.55)));
			paroi = mix(paroi, vec3(0.3), step(abs(fract(u / 5.0) - 0.5), 0.02));
		}
		c = y < 0.0 ? vec3(0.42, 0.42, 0.41) * (0.95 + 0.05 * step(0.02, fract((ou + dir * d_sol).x / 3.0))) : paroi;
		fond = d;
	}

	// ── immeubles : leurs vrais volumes ──
	for (int i = 0; i < nb_blocs; i++) {
		vec2 o = ou - blocs[i].xy;
		vec2 a = (-blocs[i].zw * sign(dir) - o) / dir;
		vec2 b = (blocs[i].zw * sign(dir) - o) / dir;
		float t = max(a.x, a.y);
		if (t > 0.5 && t < min(b.x, b.y) && t < fond) {
			float y = OEIL + py * t;
			if (y > 0.0 && y < teintes_blocs[i].w) {
				fond = t;
				vec2 m = ou + dir * t;
				float u = a.x > a.y ? m.y : m.x;
				float ombre = a.x > a.y ? mix(0.82, 0.68, jour) : 1.0;
				vec3 k = teintes_blocs[i].rgb;
				k = max(mix(vec3(dot(k, vec3(0.3, 0.6, 0.1))), k, 1.0 + 0.7 * jour), vec3(0.02)) * ombre * (1.0 - 0.12 * jour);      // plus de couleur en plein jour
				k *= 1.0 - 0.25 * jour * step(y, 0.9);      // soubassement
				vec2 q = vec2(u / 2.8, y / 3.1);
				vec2 z = fract(q);
				float fen = step(0.28, z.x) * step(z.x, 0.72) * step(0.3, z.y) * step(z.y, 0.82) * step(y, teintes_blocs[i].w - 0.5);
				float flou = clamp(1.4 - fwidth(q.x) * 2.0, 0.0, 1.0);
				k *= clarte * mix(vec3(1.5, 1.2, 0.85), vec3(1.0), jour);      // la nuit, l'éclairage public
				float allumee = step(0.55, hasard(q + blocs[i].xy)) * (1.0 - jour);
				k = mix(k, mix(mix(vec3(0.24, 0.29, 0.35), vec3(0.1, 0.14, 0.2), jour) * clarte, vec3(0.95, 0.78, 0.45), allumee), fen * flou * 0.9);
				c = mix(k, ciel_bas, clamp(t / 700.0, 0.0, 0.35));
			}
		}
	}

	// ── arbres et haies des routes, glissières de l'autoroute ──
	if (lieu == 1) {
		for (int i = 0; i < 24; i++) {
			float rang = floor(route_s / 15.0) - float(i / 2);
			float d = route_s - rang * 15.0;
			float cote = (i % 2 == 0) ? 1.0 : -1.0;
			float h = hasard(vec2(rang, cote * 7.0));
			if (d > 4.0 && d < fond && h > 0.25) {
				vec2 q = vec2(px * d - axe_a(d) - cote * (demi + 5.0 + h * 4.0), OEIL + py * d);
				float r = 1.9 + h * 1.5;
				vec2 e = (q - vec2(0.0, 2.2 + r)) / vec2(r, r * 1.15);
				float feuilles = step(length(e) + 0.12 * sin(atan(e.y, e.x) * 7.0 + h * 9.0), 1.0);
				float tronc = step(abs(q.x), 0.17) * step(0.0, q.y) * step(q.y, 3.0);
				vec3 vert = mix(vec3(0.16, 0.27, 0.11), vec3(0.3, 0.42, 0.18), 0.5 + 0.5 * e.y);
				c = mix(c, mix(vec3(0.24, 0.18, 0.13), vert, feuilles) * clarte, max(feuilles, tronc));
			}
		}
	} else if (lieu == 2) {
		for (int i = 0; i < 4; i++) {
			float x = (i < 2 ? 0.95 : demi + 0.7) * (i % 2 == 0 ? 1.0 : -1.0);
			float d = 30.0;
			for (int k = 0; k < 4; k++) {
				d = clamp((x + axe_a(d)) / (abs(px) < 1e-4 ? 1e-4 : px), 0.0, 900.0);
			}
			float y = OEIL + py * d;
			if (d > 2.0 && d < fond && y > 0.0 && y < 0.8) {
				float rail = step(0.48, y);
				float poteau = step(fract((route_s - d) / 4.0), 0.04);
				c = mix(c, vec3(0.6, 0.62, 0.64) * (0.8 + 0.2 * step(0.64, y)) * clarte, max(rail, poteau) * step(d, 300.0));
			}
		}
	}

	// ── véhicules, du plus loin au plus proche ──
	for (int i = nombre - 1; i >= 0; i--) {
		vec4 v = vus[i];
		if (v.y > fond) {
			continue;
		}
		vec2 q = vec2(px * v.y - v.x, OEIL + py * v.y);      // m, dans le plan de sa face
		vec2 t = q / vec2(v.z * 0.5, v.w);
		bool dos = genres[i] > 9.0;
		int genre = int(mod(genres[i], 10.0) + 0.5);
		float feu = teintes[i].a;
		if (abs(t.x) < 1.25 && t.y > -0.05 && t.y < 1.1) {
			vec3 peinture = teintes[i].rgb * mix(0.13, 0.9, jour);
			float f = fwidth(t.x) + 0.01;
			float large = genre == 0 ? (t.y < 0.56 ? 1.0 : mix(0.94, 0.73, (t.y - 0.56) / 0.44)) : 1.0;
			float bas = genre == 0 ? 0.14 : 0.12;
			float corps = (1.0 - smoothstep(large - f, large, abs(t.x))) * step(bas, t.y) * step(t.y, 1.0);
			vec3 k = peinture * mix(0.62, 1.0, smoothstep(bas, 0.34, t.y));
			vec3 vitre = mix(vec3(0.03, 0.035, 0.04), vec3(0.2, 0.25, 0.3), jour);
			float y0 = 0.58, y1 = 0.93, retrait = 0.1;
			if (genre == 1) {                     // camion : cabine, bâche claire au-dessus et autour
				y0 = 0.4; y1 = 0.66; retrait = 0.12;
				k = mix(k, vec3(0.72, 0.72, 0.7) * mix(0.13, 0.9, jour), step(0.76, t.y));
				k = dos ? vec3(0.66, 0.66, 0.64) * mix(0.13, 0.9, jour) * (1.0 - 0.5 * trait(t.x, 0.012, f)) : k;
			} else if (genre == 2) {              // bus : grand pare-brise éclairé, girouette
				y0 = 0.34; y1 = 0.8; retrait = 0.05;
				vitre = mix(vec3(0.62, 0.56, 0.42), vec3(0.22, 0.27, 0.31), jour);
				k = mix(k, vec3(0.75, 0.73, 0.66) * mix(0.13, 0.9, jour), step(0.2, t.y) * step(t.y, 0.34));
			}
			if (!(genre == 1 && dos)) {
				k = mix(k, vitre, step(y0, t.y) * step(t.y, y1) * step(abs(t.x), large - retrait));
			}
			if (genre == 2) {
				k = mix(k, vec3(1.0, 0.6, 0.12), step(abs(t.y - 0.885), 0.03) * step(abs(t.x), 0.6) * step(0.3, fract(t.x * 9.0)));
			}
			if (genre == 0 && !dos) {
				k = mix(k, vec3(0.025), step(abs(t.x), 0.5) * step(0.3, t.y) * step(t.y, 0.42));
			}
			k = mix(k, vec3(0.85) * mix(0.2, 0.95, jour), step(abs(t.x), 0.16) * step(abs(t.y - 0.235 * (genre == 0 ? 1.0 : 0.6)), 0.035 * (genre == 0 ? 1.0 : 0.5)));
			c = mix(c, k, corps);
			c = mix(c, vec3(0.012), step(abs(abs(t.x) - 0.8), 0.13) * step(t.y, bas + 0.02) * step(0.0, t.y));
			float y_feu = genre == 0 ? 0.45 : 0.24;
			vec2 l = vec2((abs(t.x) - 0.77) / 0.16, (t.y - y_feu) / (genre == 0 ? 0.055 : 0.03));
			vec3 lampe = dos ? mix(vec3(0.45, 0.03, 0.03), vec3(1.0, 0.1, 0.07), step(0.5, feu)) : mix(vec3(0.72), vec3(1.0, 0.98, 0.9), step(0.5, feu));
			c = mix(c, lampe, corps * step(length(l), 1.0));
		}
		if (feu > 0.5) {
			vec2 l = vec2(abs(q.x) - v.z * 0.385, q.y - v.w * (genre == 0 ? 0.45 : 0.24));
			vec3 lueur = dos ? vec3(0.9, 0.05, 0.03) * 0.35 : vec3(1.0, 0.95, 0.82);
			float r = dot(l, l) * 900.0 / (v.y * v.y + 60.0);
			c += lueur * mix(1.0, 0.2, jour) * 0.35 / (r * 6.0 + 0.35) * step(r, 4.0) * (1.0 - r / 4.0);
		}
		if (feu > 1.5) {
			float s = step(0.5, fract(TIME * 2.2));
			vec2 l = vec2(q.x - (s - 0.5) * 0.8, q.y - v.w - 0.06);
			float r = dot(l, l) * 900.0 / (v.y * v.y + 60.0);
			float halo = step(r, 5.0) * (1.0 - r / 5.0) / (r * 5.0 + 0.7);
			c = mix(c + vec3(0.12, 0.3, 1.0) * 1.3 * halo, vec3(0.05, 0.16, 1.0), jour * min(halo, 0.8));      // en plein jour, le bleu teinte le ciel clair au lieu de s'y noyer
			c = mix(c, vec3(0.02, 0.05, 0.3), step(abs(q.x), 0.66) * step(abs(l.y), 0.08));
			c = mix(c, mix(vec3(0.7, 0.85, 1.0), vec3(0.1, 0.3, 1.0), jour), step(abs(l.x), 0.26) * step(abs(l.y), 0.08));
		}
	}
	ALBEDO = min(c, vec3(1.0)) * vec3(0.93, 0.95, 0.96);
}
