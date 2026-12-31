// Arbres et buissons (Arbres) : feuilles découpées dans un dessin partagé, écorce calculée, balancement au vent.
//   UV  = place dans le dessin ; écorce : UV.y = 2, UV.x = 0 (brun sombre) … 1 (bouleau), 2 (cœur sombre d'une haie) ;
//   UV2 = (souplesse au vent, ombre propre) ; COLOR = teinte du feuillage (instance, sRGB).
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform sampler2D feuilles : filter_linear_mipmap, repeat_disable;
uniform float vent = 1.0;
uniform float portee = 0.0;     // Verdure : au-delà, la plante rentre dans le sol (0 : jamais)

varying vec3 v_teinte;
varying vec2 v_donnees;     // x : écorce (−1 : feuillage), y : ombre propre
varying vec3 v_local;
varying float v_fleur;      // 1 : les têtes de la touffe d'herbe sont des fleurs de la teinte de l'instance

vec3 lineaire(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	vec3 pied = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
	bool bois = UV.y > 1.5;
	// rafales lentes qui traversent la ville, puis frémissement propre à chaque touffe
	float rafale = sin(TIME * 0.9 + pied.x * 0.07 + pied.z * 0.05) * 0.6 + sin(TIME * 1.7 + pied.x * 0.19) * 0.4;
	vec2 pousse = vec2(0.8, 0.45) * (0.45 + rafale) * UV2.x * vent;
	if (!bois) {
		float ph = dot(p, vec3(2.1, 1.7, 2.6));
		pousse += vec2(sin(TIME * 3.1 + ph), cos(TIME * 2.6 + ph)) * 0.022 * vent;
	}
	p.xz += pousse;
	if (portee > 0.0) {
		float loin = distance(pied.xz, CAMERA_POSITION_WORLD.xz);
		p.y = mix(p.y, -0.6, smoothstep(portee * 0.82, portee, loin));
	}
	VERTEX = p;
	v_teinte = lineaire(COLOR.rgb);
	v_fleur = 1.0 - COLOR.a;
	v_donnees = vec2(bois ? UV.x : -1.0, UV2.y);
	v_local = p - pied;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;       // la normale suit la couronne, pas le côté de la carte
	}
	if (v_donnees.x > -0.5) {
		float strie = sin(v_local.y * 9.0 + sin(v_local.x * 40.0) * 2.0) * 0.5 + 0.5;
		vec3 brun = mix(vec3(0.075, 0.05, 0.032), vec3(0.19, 0.15, 0.11), clamp(v_donnees.x * 1.6, 0.0, 1.0));
		vec3 ecorce = v_donnees.x > 0.9 ? mix(vec3(0.62, 0.6, 0.55), vec3(0.08), step(0.9, strie)) : brun * (0.8 + 0.35 * strie);
		ALBEDO = v_donnees.x > 1.5 ? v_teinte * 0.3 : ecorce;
		ROUGHNESS = 0.95;
		SPECULAR = 0.2;
		ALPHA = 1.0;
	} else {
		vec4 f = texture(feuilles, UV);
		// les réductions du dessin diluent les feuilles : on rend au loin l'opacité perdue
		vec2 dx = dFdx(UV) * vec2(384.0, 128.0);
		vec2 dy = dFdy(UV) * vec2(384.0, 128.0);
		float reduction = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
		ALPHA = clamp(f.a * (1.0 + reduction * 0.3), 0.0, 1.0);
		// herbes : têtes (bleu nul dans le dessin) à la couleur de la fleur, tiges vertes ; sans fleur, épis paille
		float tete = UV.x > 0.667 ? clamp((f.r - f.b) * 1.6, 0.0, 1.0) : 0.0;
		vec3 vert = mix(v_teinte, vec3(0.12, 0.2, 0.04), v_fleur);
		vec3 ton = mix(vert, mix(v_teinte * 1.35, v_teinte, v_fleur), tete);
		ALBEDO = ton * f.r * v_donnees.y;
		if (OUTPUT_IS_SRGB) {
			ALBEDO *= 1.5;         // rendu Compatibilité : ombres plus dures, le feuillage virait au noir
		}
		BACKLIGHT = (UV.x > 0.667 ? 0.35 : 1.0) * ton * vec3(0.5, 0.55, 0.2) * v_donnees.y;
		ROUGHNESS = 0.85;
		SPECULAR = 0.25;
	}
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
