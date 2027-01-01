// L'herbe rase de la ville, partagée par le sol (sol.gdshader) et les sentiers (regions/route.gdshader) : leurs bords s'y fondent.
// À inclure après bruit().

// Deux verts mêlés, touffes plus sombres, terre par endroits.
vec3 pelouse(vec2 p, float grain) {
	vec3 c = mix(vec3(0.13, 0.25, 0.05), vec3(0.20, 0.33, 0.08), bruit(p * 0.35));
	c *= 0.85 + 0.25 * bruit(p * 2.3);
	c = mix(c, vec3(0.25, 0.21, 0.12), smoothstep(0.78, 0.92, bruit(p * 0.6 + 17.0)) * 0.5);
	return c * (0.9 + 0.1 * grain);
}
