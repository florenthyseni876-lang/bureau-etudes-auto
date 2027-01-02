// Collines à l'horizon, trois rangs dans la brume. Leur forme ne dépend que de la direction et, un peu, de l'endroit : crêtes de montagne au nord-est,
// dômes boisés à l'ouest, long plateau de pins au sud ; rien du côté de la mer. COLOR.r : rang (0 le plus loin, 0,5, 1 le plus proche).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 teinte : source_color = vec3(0.6, 0.7, 0.8);
uniform vec3 relief = vec3(0.0);    // vraies montagnes de la Corniche : cap, demi-largeur, force ; plus proches, elles cachent les collines de ce côté
uniform float ampleur = 1.0;        // 0 au cœur de la ville, 1 dehors

varying float v_haut;
varying float v_angle;
varying float v_rang;
varying float v_cime;

float alea(float x, float g) {
	return fract(sin(x * 127.1 + g * 311.7) * 43758.5453);
}

float onde(float x, float g) {
	float i = floor(x);
	float f = fract(x);
	return mix(alea(i, g), alea(i + 1.0, g), f * f * (3.0 - 2.0 * f));
}

// part d'une direction (radians) dans le paysage, de largeur l
float vers(float a, float cap, float l) {
	float d = abs(mod(a - cap + 3.14159, 6.28318) - 3.14159);
	return smoothstep(l, l * 0.35, d);
}

void vertex() {
	float rang = COLOR.r;
	float a = UV.x;                                        // 0 vers l'est, π/2 vers le sud
	vec2 cam = CAMERA_POSITION_WORLD.xz;
	float glisse = (cos(a) * cam.y - sin(a) * cam.x) * mix(0.00025, 0.0007, rang);      // les rangs proches défilent plus vite
	float x = a * 6.0 + glisse * 6.0;
	float est = vers(a, 0.0, 1.0);
	float nord = vers(a, -1.15, 1.3);
	float ouest = vers(a, 3.14159, 1.25);
	float sud = vers(a, 1.7, 1.2);
	// montagnes : crêtes vives ; collines : dômes ; plateau : presque plat, hérissé
	float crete = 1.0 - abs(onde(x * 1.1, 3.0 + rang) * 2.0 - 1.0);
	float mont = 0.05 + 0.105 * crete * (0.55 + 0.45 * onde(x * 0.45, 9.0)) + 0.014 * onde(x * 5.0, 5.0);
	float dome = 0.032 + 0.062 * pow(onde(x * 0.8, 21.0 + rang * 3.0), 1.3) + 0.01 * onde(x * 2.6, 23.0);
	float plat = 0.04 + 0.018 * onde(x * 0.35, 31.0 + rang) + 0.006 * onde(x * 1.9, 33.0);
	float poids = nord + ouest + sud + 0.25;
	float h = (mont * nord + dome * (ouest + 0.25) + plat * sud) / poids;
	h *= 1.4 * mix(1.0, 0.56, rang) * (1.0 - est * 0.97) * ampleur;
	float ecart = abs(mod(a - relief.x + 3.14159, 6.28318) - 3.14159);
	h *= 1.0 - relief.z * smoothstep(relief.y + 0.22, relief.y, ecart);
	v_haut = UV.y;
	v_angle = a;
	v_rang = rang;
	v_cime = h;
	VERTEX.y = UV.y > 0.5 ? h : -0.02;
}

void fragment() {
	// cimes des arbres sur les crêtes boisées des deux rangs proches
	float bois = onde(v_angle * 420.0, 41.0) * 0.6 + onde(v_angle * 1100.0, 43.0) * 0.4;
	if (v_rang > 0.2 && v_haut > 1.0 - 0.0032 * bois / max(v_cime, 0.003)) {
		discard;
	}
	float masse = onde(v_angle * 46.0 + v_haut * 3.0, 51.0) * 0.5 + onde(v_angle * 150.0 - v_haut * 7.0, 53.0) * 0.5;
	vec3 c = teinte * mix(0.8, 0.5, v_rang);
	c = mix(c, c * vec3(0.84, 0.97, 0.86), 0.9 * v_rang);           // le rang proche est vert sombre
	c *= 1.0 - 0.1 * v_rang * masse;
	// le pied se perd dans la brume
	ALBEDO = mix(teinte, c, smoothstep(-0.1, 0.45, v_haut));
}
