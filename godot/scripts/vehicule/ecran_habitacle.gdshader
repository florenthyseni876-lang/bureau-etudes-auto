shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Écran central de l'habitacle : à gauche, les rues autour de la voiture (cap en haut) ; à droite, un bandeau où Habitacle écrit l'heure et le cap.
// Hors de la ville, une rose des vents.
uniform vec2 ou = vec2(0.0);          // position (m)
uniform float cap = 0.0;              // rad
uniform float ville = 1.0;
uniform float rapport = 2.0;          // largeur / hauteur
uniform float lumiere = 0.8;
const float CARTE = 0.64;

float trait(float d, float l, float flou) {
	return 1.0 - smoothstep(l, l + flou, abs(d));
}

void fragment() {
	vec2 p = vec2(UV.x * rapport, 1.0 - UV.y);          // 0…1 en hauteur
	float bord = CARTE * rapport;
	vec3 c = vec3(0.022, 0.03, 0.045);
	if (p.x < bord) {
		vec2 q = vec2(p.x - bord * 0.5, p.y - (ville > 0.5 ? 0.36 : 0.5));
		if (ville > 0.5) {
			vec2 m = q * 210.0;
			vec2 devant = vec2(sin(cap), cos(cap));
			vec2 w = ou + devant * m.y + vec2(-devant.y, devant.x) * m.x;
			float flou = fwidth(m.x) * 1.5;
			float dehors = step(170.0, max(abs(w.x), abs(w.y)));
			vec2 a = vec2(min(min(abs(w.x + 150.0), abs(w.x)), abs(w.x - 150.0)), min(min(abs(w.y + 150.0), abs(w.y)), abs(w.y - 150.0)));
			float grande = max(trait(w.x, 5.5, flou), trait(w.y, 5.5, flou));
			float petite = max(trait(a.x, 4.0, flou), trait(a.y, 4.0, flou)) * (1.0 - dehors);
			vec2 pate = step(vec2(12.0), a);
			c = mix(vec3(0.05, 0.085, 0.07), vec3(0.075, 0.09, 0.115), pate.x * pate.y * (1.0 - dehors));
			c = mix(c, vec3(0.34, 0.39, 0.46), petite);
			c = mix(c, vec3(0.78, 0.62, 0.3), grande);
		} else {
			float r = length(q);
			float a = atan(q.x, q.y) + cap;
			float f = fwidth(r) * 1.5;
			c = mix(c, vec3(0.3, 0.36, 0.44), trait(r - 0.27, 0.006, f));
			float cran = abs(fract(a / 0.7853982 + 0.5) - 0.5) * 0.7853982 * r;
			c = mix(c, vec3(0.6, 0.66, 0.74), trait(cran, 0.006, f) * step(0.2, r) * step(r, 0.27));
			float nord = abs(mod(a + 3.14159265, 6.2831853) - 3.14159265);
			c = mix(c, vec3(0.9, 0.25, 0.15), step(nord * r, 0.05 * (0.27 - r) / 0.14) * step(0.13, r) * step(r, 0.27));
		}
		// la voiture : une flèche
		float l = (0.075 - q.y) * 0.42;
		float creux = (0.0 - q.y) * 0.9 - 0.012;
		c = mix(c, vec3(0.35, 0.72, 1.0), step(abs(q.x), l) * step(-0.045, q.y) * (1.0 - step(abs(q.x), creux)));
	} else {
		c = mix(c, vec3(0.2, 0.24, 0.3), trait(p.x - bord, 0.004, 0.004));
		c += vec3(0.12, 0.3, 0.45) * trait(p.y - 0.2, 0.008, 0.006) * step(bord + 0.08, p.x) * step(p.x, rapport - 0.08) * 0.8;
	}
	ALBEDO = c * lumiere;
}
