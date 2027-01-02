// L'herbe rase de la ville, partagée par le sol (sol.gdshader) et les sentiers (regions/route.gdshader) : leurs bords s'y fondent.
// À inclure après bruit().

// Deux verts mêlés, touffes plus sombres, terre par endroits.
vec3 pelouse(vec2 p, float grain) {
	vec3 c = mix(vec3(0.13, 0.25, 0.05), vec3(0.20, 0.33, 0.08), bruit(p * 0.35));
	c *= 0.85 + 0.25 * bruit(p * 2.3);
	c = mix(c, vec3(0.25, 0.21, 0.12), smoothstep(0.78, 0.92, bruit(p * 0.6 + 17.0)) * 0.5);
	// de près : brins couchés par plaques, trèfle et pâquerettes ; tout se fond dans la moyenne avant de scintiller
	vec2 f = fwidth(p);
	float pixel = max(f.x, f.y);
	float pres = 1.0 - smoothstep(0.012, 0.05, pixel);
	if (pres > 0.0) {
		float sens = bruit(p * 0.9) * 6.2832;
		vec2 q = vec2(p.x * cos(sens) - p.y * sin(sens), p.x * sin(sens) + p.y * cos(sens));
		float brins = bruit(vec2(q.x * 16.0, q.y * 70.0)) * 0.6 + bruit(vec2(p.x * 34.0, p.y * 31.0)) * 0.4;
		c *= 1.0 + (brins - 0.5) * 0.62 * pres;
		float coin = bruit(p * 0.23 + 51.0);
		if (coin > 0.55) {
			vec2 k = floor(p * 4.0);
			vec2 o = fract(p * 4.0) - 0.5 - 0.6 * (vec2(hash(k + 3.0), hash(k + 11.0)) - 0.5);
			float fleur = step(0.62, hash(k)) * smoothstep(0.55, 0.7, coin) * pres * smoothstep(0.085 + pixel * 4.0, 0.05, length(o));
			c = mix(c, length(o) < 0.022 ? vec3(0.7, 0.5, 0.06) : vec3(0.72, 0.72, 0.66), fleur);
		}
	}
	return c * (0.9 + 0.1 * grain);
}
